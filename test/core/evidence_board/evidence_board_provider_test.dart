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

  test(
    'boardNodesByRefProvider invalidates on node add, edit, delete, undo, and redo',
    () async {
      const refKey = 'story:obt/main/level_07.txt';
      final hub = container.read(evidenceBoardsProvider.notifier);
      final boardSnap = await hub.createBoard(title: '双向引用测试板');
      final boardId = boardSnap.board.id;

      final boardSub = container.listen(
        evidenceBoardControllerProvider(boardId),
        (_, __) {},
      );
      final refSub = container.listen(
        boardNodesByRefProvider(refKey),
        (_, __) {},
      );
      addTearDown(boardSub.close);
      addTearDown(refSub.close);

      await container.read(evidenceBoardControllerProvider(boardId).future);
      expect(await container.read(boardNodesByRefProvider(refKey).future), isEmpty);

      final ctrl = container.read(
        evidenceBoardControllerProvider(boardId).notifier,
      );
      final added = await ctrl.addNode(
        EvidenceNode(
          id: 'n_ref',
          boardId: boardId,
          kind: EvidenceNodeKind.quote,
          title: '初始引用',
          ref: refKey,
          lineStart: 12,
          hexQ: 0,
          hexR: 0,
          createdAt: DateTime(2026, 12, 26),
        ),
      );
      var refs = await container.read(boardNodesByRefProvider(refKey).future);
      expect(refs, hasLength(1));
      expect(refs.single.node.title, '初始引用');

      await ctrl.updateNode(added!.copyWith(title: '更新后的引用'));
      refs = await container.read(boardNodesByRefProvider(refKey).future);
      expect(refs, hasLength(1));
      expect(refs.single.node.title, '更新后的引用');

      await ctrl.deleteNode(added.id);
      refs = await container.read(boardNodesByRefProvider(refKey).future);
      expect(refs, isEmpty);

      expect(await ctrl.undo(), isTrue);
      refs = await container.read(boardNodesByRefProvider(refKey).future);
      expect(refs, hasLength(1));
      expect(refs.single.node.title, '更新后的引用');

      expect(await ctrl.redo(), isTrue);
      refs = await container.read(boardNodesByRefProvider(refKey).future);
      expect(refs, isEmpty);
    },
  );

  test(
    'flipEdgeDirection recomputes isGrounded and deleteNodes prunes custom step refs',
    () async {
      final hub = container.read(evidenceBoardsProvider.notifier);
      final boardSnap = await hub.createBoard(title: '边与分镜一致性测试');
      final boardId = boardSnap.board.id;

      final sub = container.listen(
        evidenceBoardControllerProvider(boardId),
        (_, __) {},
      );
      addTearDown(sub.close);
      await container.read(evidenceBoardControllerProvider(boardId).future);
      final ctrl = container.read(
        evidenceBoardControllerProvider(boardId).notifier,
      );

      final sourced = await ctrl.addNode(
        EvidenceNode(
          id: 'n_src',
          boardId: boardId,
          kind: EvidenceNodeKind.quote,
          title: '有出处引文',
          ref: 'story:obt/main/level_01.txt',
          hexQ: 0,
          hexR: 0,
          createdAt: DateTime(2026, 12, 26),
        ),
      );
      final unsourced = await ctrl.addNode(
        EvidenceNode(
          id: 'n_hyp',
          boardId: boardId,
          kind: EvidenceNodeKind.hypothesis,
          title: '无出处假说',
          hexQ: 2,
          hexR: 0,
          createdAt: DateTime(2026, 12, 26),
        ),
      );

      final supportEdge = await ctrl.addEdge(
        fromNodeId: sourced!.id,
        toNodeId: unsourced!.id,
        kind: EvidenceEdgeKind.supports,
      );
      expect(supportEdge!.isGrounded, isTrue);

      // Flipping from sourced->unsourced to unsourced->sourced clears isGrounded.
      await ctrl.flipEdgeDirection(supportEdge.id);
      var liveEdge = container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .snapshot
          .edgeById(supportEdge.id)!;
      expect(liveEdge.fromNodeId, unsourced.id);
      expect(liveEdge.isGrounded, isFalse);
      expect(liveEdge.effectiveGrounded(unsourced), isFalse);

      // Flipping back to sourced->unsourced restores isGrounded.
      await ctrl.flipEdgeDirection(supportEdge.id);
      liveEdge = container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .snapshot
          .edgeById(supportEdge.id)!;
      expect(liveEdge.fromNodeId, sourced.id);
      expect(liveEdge.isGrounded, isTrue);

      // Hypothesis edges remain ungrounded even when originating from a sourced node.
      final hypEdge = await ctrl.addEdge(
        fromNodeId: unsourced.id,
        toNodeId: sourced.id,
        kind: EvidenceEdgeKind.hypothesis,
      );
      await ctrl.flipEdgeDirection(hypEdge!.id);
      final flippedHyp = container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .snapshot
          .edgeById(hypEdge.id)!;
      expect(flippedHyp.fromNodeId, sourced.id);
      expect(flippedHyp.isGrounded, isFalse);

      // Custom steps referencing deleted nodes are pruned and reindexed cleanly.
      await ctrl.saveCustomSteps([
        EvidenceStep(
          id: 's_only_src',
          boardId: boardId,
          stepIndex: 0,
          action: EvidenceStepAction.reveal,
          targetNodeIds: [sourced.id],
          targetEdgeIds: [supportEdge.id],
          transformFromId: sourced.id,
          transformToId: sourced.id,
          caption: '单节点步骤',
        ),
        EvidenceStep(
          id: 's_both',
          boardId: boardId,
          stepIndex: 1,
          action: EvidenceStepAction.reveal,
          targetNodeIds: [sourced.id, unsourced.id],
          targetEdgeIds: [supportEdge.id],
          transformFromId: sourced.id,
          transformToId: unsourced.id,
          caption: '双节点步骤',
        ),
        EvidenceStep(
          id: 's_overview',
          boardId: boardId,
          stepIndex: 2,
          action: EvidenceStepAction.overview,
          targetNodeIds: [sourced.id, unsourced.id],
          caption: '全景复盘',
        ),
      ]);

      await ctrl.deleteNodes({sourced.id});
      final afterDelete = container
          .read(evidenceBoardControllerProvider(boardId))
          .requireValue
          .snapshot;
      expect(afterDelete.steps, hasLength(2));
      expect(afterDelete.steps[0].id, 's_both');
      expect(afterDelete.steps[0].stepIndex, 0);
      expect(afterDelete.steps[0].targetNodeIds, [unsourced.id]);
      expect(afterDelete.steps[0].targetEdgeIds, isEmpty);
      expect(afterDelete.steps[0].transformFromId, isNull);
      expect(afterDelete.steps[0].transformToId, unsourced.id);
      expect(afterDelete.steps[1].id, 's_overview');
      expect(afterDelete.steps[1].stepIndex, 1);
      expect(afterDelete.steps[1].targetNodeIds, [unsourced.id]);
    },
  );
}
