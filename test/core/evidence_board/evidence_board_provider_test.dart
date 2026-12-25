import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';

void main() {
  late MemoryUserStore memoryStore;
  late ProviderContainer container;

  setUp(() {
    memoryStore = MemoryUserStore();
    container = ProviderContainer(
      overrides: [
        userDataStoreProvider.overrideWith((ref) async => memoryStore),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  test('evidenceBoardsProvider creates, renames, duplicates, and deletes boards',
      () async {
    final notifier = container.read(evidenceBoardsProvider.notifier);
    final created = await notifier.createBoard(
      title: '首块证据板',
      templateKey: 'corroboration',
    );
    var list = await container.read(evidenceBoardsProvider.future);
    expect(list, hasLength(1));
    expect(list.single.board.title, '首块证据板');
    expect(list.single.nodeCount, 4);
    expect(list.single.edgeCount, 3);

    await notifier.renameBoard(created.board.id, title: '改名证据板');
    list = await container.read(evidenceBoardsProvider.future);
    expect(list.single.board.title, '改名证据板');

    final copy = await notifier.duplicateBoard(created.board.id);
    expect(copy, isNotNull);
    list = await container.read(evidenceBoardsProvider.future);
    expect(list, hasLength(2));

    await notifier.deleteBoard(created.board.id);
    list = await container.read(evidenceBoardsProvider.future);
    expect(list, hasLength(1));
    expect(list.single.board.id, copy!.board.id);
  });

  test('EvidenceBoardController manages 50-step Undo/Redo and all mutations',
      () async {
    // Seed a bookmark so Offline Canon Radar surfaces a lead.
    await memoryStore.saveBookmark(
      item: const LibraryRef.story('obt/main/level_02.txt'),
      title: '第二章',
      lineIndex: 88,
      speaker: '阿米娅',
      snippet: '未钉选的关联线索',
    );

    final hub = container.read(evidenceBoardsProvider.notifier);
    final boardSnap = await hub.createBoard(title: '交互测试板');
    final boardId = boardSnap.board.id;

    // Keep autoDispose provider alive during test.
    final sub = container.listen(
      evidenceBoardControllerProvider(boardId),
      (_, __) {},
    );
    addTearDown(sub.close);

    final initial =
        await container.read(evidenceBoardControllerProvider(boardId).future);
    expect(initial.canUndo, isFalse);
    expect(initial.canRedo, isFalse);

    final ctrl = container.read(
      evidenceBoardControllerProvider(boardId).notifier,
    );

    // Add cluster + two nodes + edge with temporal inversion.
    final cluster = await ctrl.addCluster(title: '专题簇 A');
    expect(cluster, isNotNull);

    final n1 = await ctrl.addNode(
      EvidenceNode(
        id: 'n1',
        boardId: boardId,
        clusterId: cluster!.id,
        kind: EvidenceNodeKind.quote,
        title: '引文 1',
        ref: 'story:obt/main/level_02.txt',
        lineStart: 5,
        yearFrom: 1099,
        hexQ: 0,
        hexR: 0,
        createdAt: DateTime(2026, 12, 25),
      ),
    );
    final n2 = await ctrl.addNode(
      EvidenceNode(
        id: 'n2',
        boardId: boardId,
        clusterId: cluster.id,
        kind: EvidenceNodeKind.hypothesis,
        title: '假说 2',
        yearFrom: 1095,
        yearTo: 1096,
        hexQ: 0,
        hexR: 0, // Collides with n1 -> auto-snaps to nearest free hex!
        verdict: EvidenceVerdict.unverified,
        createdAt: DateTime(2026, 12, 25),
      ),
    );
    expect(HexCoord(n2!.hexQ, n2.hexR), isNot(const HexCoord(0, 0)));

    final edge = await ctrl.addEdge(
      fromNodeId: n1!.id,
      toNodeId: n2.id,
      kind: EvidenceEdgeKind.supports,
    );
    expect(edge, isNotNull);
    expect(edge!.isGrounded, isTrue);

    var state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    // Contradiction sentinel automatically detected 1099 -> 1096 inversion.
    expect(state.contradictions, hasLength(1));
    // Canon Radar surfaced the unpinned bookmark in the same story.
    expect(state.canonLeads, hasLength(1));

    // Flip edge direction -> 1095 -> 1099 resolves the temporal inversion!
    await ctrl.flipEdgeDirection(edge.id);
    state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    expect(state.contradictions, isEmpty);

    // Move entire cluster by (+2, +1).
    final beforeQ = state.snapshot.nodeById('n1')!.hexQ;
    await ctrl.moveCluster(cluster.id, 2, 1);
    state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    expect(state.snapshot.nodeById('n1')!.hexQ, beforeQ + 2);

    // Unplace -> auto-place from Unplaced Tray.
    await ctrl.unplaceNode('n2');
    state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    expect(state.snapshot.unplacedNodes, hasLength(1));
    await ctrl.autoPlaceAllUnplaced();
    state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    expect(state.snapshot.unplacedNodes, isEmpty);

    // Transform hypothesis into verified conclusion.
    await ctrl.transformNodeVerdict(
      'n2',
      verdict: EvidenceVerdict.verified,
      newKind: EvidenceNodeKind.conclusion,
    );
    state = container.read(evidenceBoardControllerProvider(boardId)).requireValue;
    expect(state.snapshot.nodeById('n2')!.kind, EvidenceNodeKind.conclusion);
    expect(state.snapshot.nodeById('n2')!.verdict, EvidenceVerdict.verified);

    // Ephemeral HCI controls: Link mode, Spotlight, Filter.
    ctrl.enterLinkMode('n1');
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .isLinkMode,
      isTrue,
    );
    ctrl.exitLinkMode();

    ctrl.toggleSpotlight('n1');
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .spotlightNodeIds,
      {'n1', 'n2'},
    );
    ctrl.toggleSpotlight(null);

    ctrl.updateFilter(
      const EvidenceFilterState(kinds: {EvidenceNodeKind.conclusion}),
    );
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .filteredNodeIds,
      {'n2'},
    );
    ctrl.clearFilter();

    // Verify 50-step Undo/Redo cap.
    for (var i = 0; i < 55; i++) {
      await ctrl.updateBoardMeta(title: '步骤 $i');
    }
    var undoCount = 0;
    while (await ctrl.undo()) {
      undoCount++;
    }
    expect(undoCount, maxEvidenceUndoSteps);
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .canUndo,
      isFalse,
    );
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .canRedo,
      isTrue,
    );

    expect(await ctrl.redo(), isTrue);
    expect(
      container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .snapshot
          .board
          .title,
      '步骤 5',
    );
    // Persisted in store matches live controller state.
    final persisted = await memoryStore.loadEvidenceBoard(boardId);
    expect(persisted!.board.title, '步骤 5');
  });
}
