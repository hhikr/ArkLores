import 'dart:io';

import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/gamedata_fixture.dart' show fastTestDatabaseFactory;
import '../../support/memory_user_store.dart';
import '../../support/temp_dir.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late DateTime now;
  late UserDataStore store;

  UserDataStore open() => UserDataStore(
        factory: fastTestDatabaseFactory,
        path: p.join(dir.path, userDataFileName),
        clock: () => now,
      );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('arklores_eb_store_');
    now = DateTime(2026, 12, 25, 10);
    store = open();
  });

  tearDown(() async {
    await store.close();
    await deleteTempDir(dir);
  });

  EvidenceBoardSnapshot buildSampleSnapshot(String boardId) {
    final board = EvidenceBoard(
      id: boardId,
      title: '考据档案 01',
      subtitle: 'ARCHIVE 01',
      gameScope: 'arknights',
      autoFlow: EvidenceFlowStrategy.topo,
      createdAt: now,
      updatedAt: now,
    );
    final cluster = EvidenceCluster(
      id: '${boardId}_c1',
      boardId: boardId,
      title: '第一专题',
      subtitle: 'TOPIC A',
      patternIndex: 2,
      hexQ: 1,
      hexR: -1,
      sortOrder: 0,
      updatedAt: now,
    );
    final n1 = EvidenceNode(
      id: '${boardId}_n1',
      boardId: boardId,
      clusterId: cluster.id,
      kind: EvidenceNodeKind.quote,
      title: '引文 A',
      ref: 'story:obt/main/level_main_01_beg.txt',
      lineStart: 10,
      lineEnd: 12,
      snippet: '第一段引文内容',
      speaker: '博士',
      yearFrom: 1098,
      yearTo: 1098,
      hexQ: 0,
      hexR: 0,
      isPlaced: true,
      sortOrder: 0,
      createdAt: now,
    );
    final n2 = EvidenceNode(
      id: '${boardId}_n2',
      boardId: boardId,
      clusterId: cluster.id,
      kind: EvidenceNodeKind.conclusion,
      title: '结论 B',
      body: '基于引文得出的阶段性判断',
      yearFrom: 1096,
      yearTo: 1096,
      verdict: EvidenceVerdict.disputed,
      hexQ: 2,
      hexR: 0,
      isPlaced: true,
      sortOrder: 1,
      createdAt: now.add(const Duration(seconds: 5)),
    );
    final n3 = EvidenceNode(
      id: '${boardId}_n3',
      boardId: boardId,
      kind: EvidenceNodeKind.hypothesis,
      title: '待布证假说',
      verdict: EvidenceVerdict.unverified,
      isPlaced: false,
      requiredClues: 3,
      sortOrder: 2,
      createdAt: now.add(const Duration(seconds: 10)),
    );
    final edge = EvidenceEdge(
      id: '${boardId}_e1',
      boardId: boardId,
      fromNodeId: n1.id,
      toNodeId: n2.id,
      kind: EvidenceEdgeKind.supports,
      label: '推导出',
      isGrounded: true,
      sortOrder: 0,
      createdAt: now,
    );
    final step = EvidenceStep(
      id: '${boardId}_s0',
      boardId: boardId,
      stepIndex: 0,
      action: EvidenceStepAction.appear,
      targetNodeIds: [n1.id],
      targetEdgeIds: [edge.id],
      caption: '先展示第一段引文',
      durationMs: 2600,
      cameraTargetQ: 0,
      cameraTargetR: 0,
      cameraScale: 1.1,
    );
    return EvidenceBoardSnapshot(
      board: board,
      clusters: [cluster],
      nodes: [n1, n2, n3],
      edges: [edge],
      steps: [step],
    );
  }

  test('upgrades a v6 database to v7 while preserving bookmarks and folders',
      () async {
    final path = p.join(dir.path, userDataFileName);
    final v6 = await databaseFactoryFfi.openDatabase(path);
    await v6.execute('PRAGMA foreign_keys = ON');
    for (var i = 0; i < 6; i++) {
      await userDataMigrations[i](v6);
    }
    await v6.setVersion(6);
    await v6.insert('bookmark_folders', {'id': 'f1', 'name': '主线摘录'});
    await v6.insert('bookmarks', {
      'id': 'b1',
      'ref': 'story:obt/main/level_01.txt',
      'title': '序章',
      'line_index': 5,
      'end_line_index': 7,
      'speaker': '阿米娅',
      'snippet': '欢迎回来',
      'quote': '欢迎回来，博士。',
      'note': '重要开场',
      'created_at': 1000,
      'updated_at': 1000,
    });
    await v6.insert('bookmark_memberships', {
      'bookmark_id': 'b1',
      'folder_id': 'f1',
    });
    await v6.close();

    store = open();
    final bookmarks = await store.allBookmarks();
    expect(bookmarks, hasLength(1));
    expect(bookmarks.single.quote, '欢迎回来，博士。');
    expect(bookmarks.single.folderIds, {'f1'});

    final snap = buildSampleSnapshot('eb_migrated');
    await store.saveEvidenceBoardSnapshot(snap);
    final loaded = await store.loadEvidenceBoard('eb_migrated');
    expect(loaded, isNotNull);
    expect(loaded!.nodes, hasLength(3));

    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), 7);
    await db.close();
  });

  test('SQLite CRUD, counts, unplaced append, ref lookup, and cascade delete',
      () async {
    final snap = buildSampleSnapshot('eb_1');
    await store.saveEvidenceBoardSnapshot(snap);

    final loaded = await store.loadEvidenceBoard('eb_1');
    expect(loaded, isNotNull);
    expect(loaded!.board.title, '考据档案 01');
    expect(loaded.clusters.single.patternIndex, 2);
    expect(loaded.nodes, hasLength(3));
    expect(loaded.placedNodes, hasLength(2));
    expect(loaded.unplacedNodes.single.requiredClues, 3);
    expect(loaded.edges.single.isGrounded, isTrue);
    expect(loaded.steps.single.cameraScale, 1.1);

    final summaries = await store.listEvidenceBoards();
    expect(summaries, hasLength(1));
    expect(summaries.single.nodeCount, 3);
    expect(summaries.single.edgeCount, 1);
    // n1 (1098) -> n2 (1096) triggers 1 temporal inversion conflict.
    expect(summaries.single.conflictCount, 1);
    expect(summaries.single.unplacedCount, 1);
    expect(summaries.single.stepCount, 1);

    // Upsert metadata without wiping children.
    now = now.add(const Duration(minutes: 2));
    await store.upsertEvidenceBoard(snap.board.copyWith(title: '重命名档案'));
    final afterRename = await store.loadEvidenceBoard('eb_1');
    expect(afterRename!.board.title, '重命名档案');
    expect(afterRename.nodes, hasLength(3));

    // Append an unplaced node and query by ref.
    now = now.add(const Duration(minutes: 1));
    await store.appendNodeToBoard(
      'eb_1',
      EvidenceNode(
        id: 'eb_1_n4',
        boardId: 'eb_1',
        kind: EvidenceNodeKind.quote,
        title: '追加摘录',
        ref: 'story:obt/main/level_main_01_beg.txt',
        lineStart: 40,
        isPlaced: false,
        createdAt: now,
      ),
    );
    final refHits = await store.findBoardNodesByRef(
      'story:obt/main/level_main_01_beg.txt',
    );
    expect(refHits, hasLength(2));
    expect(refHits.first.board.title, '重命名档案');

    // Delete cascades to all child tables.
    await store.deleteEvidenceBoard('eb_1');
    expect(await store.loadEvidenceBoard('eb_1'), isNull);
    expect(await store.listEvidenceBoards(), isEmpty);
    expect(
      await store.findBoardNodesByRef('story:obt/main/level_main_01_beg.txt'),
      isEmpty,
    );
  });

  test('MemoryUserStore matches UserDataStore Evidence Board behavior',
      () async {
    final memory = MemoryUserStore();
    final snap = buildSampleSnapshot('eb_mem');
    await memory.saveEvidenceBoardSnapshot(snap);

    final list = await memory.listEvidenceBoards();
    expect(list, hasLength(1));
    expect(list.single.nodeCount, 3);
    expect(list.single.conflictCount, 1);
    expect(list.single.unplacedCount, 1);

    await memory.upsertEvidenceBoard(snap.board.copyWith(title: '内存板'));
    expect((await memory.loadEvidenceBoard('eb_mem'))!.board.title, '内存板');

    await memory.appendNodeToBoard(
      'eb_mem',
      EvidenceNode(
        id: 'eb_mem_n4',
        boardId: 'eb_mem',
        kind: EvidenceNodeKind.quote,
        title: '新节点',
        ref: const LibraryRef.story('obt/main/level_main_01_beg.txt').toString(),
        isPlaced: false,
        createdAt: now,
      ),
    );
    expect(
      await memory.findBoardNodesByRef('story:obt/main/level_main_01_beg.txt'),
      hasLength(2),
    );

    await memory.deleteEvidenceBoard('eb_mem');
    expect(await memory.listEvidenceBoards(), isEmpty);
  });
}
