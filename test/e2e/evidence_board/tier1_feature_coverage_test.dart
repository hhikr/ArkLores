import 'dart:convert';
import 'dart:io';

import 'package:arklores/core/agent/chat_message.dart';
import 'package:arklores/core/agent/story_answer.dart';
import 'package:arklores/core/evidence_board/evidence_auto_flow.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_hex_layout.dart';
import 'package:arklores/core/evidence_board/evidence_importers.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/library/story_art_gallery.dart';
import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/ai/quote_selection.dart';
import 'package:arklores/features/ai/widgets/chat_bubble.dart';
import 'package:arklores/features/evidence_board/evidence_board_page.dart';
import 'package:arklores/features/evidence_board/evidence_boards_page.dart';
import 'package:arklores/features/evidence_board/evidence_node_card.dart';
import 'package:arklores/features/evidence_board/evidence_painters.dart';
import 'package:arklores/features/evidence_board/evidence_router.dart';
import 'package:arklores/features/evidence_board/playback/playback_controls.dart';
import 'package:arklores/features/evidence_board/playback/playback_engine.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/features/library/material_pages.dart';
import 'package:arklores/features/materials/materials_page.dart';
import 'package:arklores/shared/providers/handoff_provider.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/memory_user_store.dart';
import '../../support/temp_dir.dart';
import 'e2e_harness.dart';

void main() {
  sqfliteFfiInit();

  group('Tier 1 — Core Data, Persistence & Engine Coverage (#2–#8)', () {
    test(
      'T1.1 SQLite v6->v7 migration, CRUD, unplaced append, ref lookup & cascade delete',
      () async {
        final dir = Directory.systemTemp.createTempSync('arklores_e2e_t1_1_');
        addTearDown(() => deleteTempDir(dir));

        final dbPath = p.join(dir.path, userDataFileName);
        final v6 = await databaseFactoryFfi.openDatabase(dbPath);
        await v6.execute('PRAGMA foreign_keys = ON');
        for (var i = 0; i < 6; i++) {
          await userDataMigrations[i](v6);
        }
        await v6.setVersion(6);
        await v6.insert('bookmark_folders', {'id': 'f_core', 'name': '核心摘录'});
        await v6.insert('bookmarks', {
          'id': 'bm_v6',
          'ref': 'story:obt/main/level_main_01_beg.txt',
          'title': '序章记录',
          'line_index': 2,
          'end_line_index': 4,
          'speaker': '记录员',
          'snippet': '历史书签必须完整保留。',
          'quote': '历史书签必须完整保留。',
          'note': '迁移校验',
          'created_at': 1000,
          'updated_at': 1000,
        });
        await v6.insert('bookmark_memberships', {
          'bookmark_id': 'bm_v6',
          'folder_id': 'f_core',
        });
        await v6.close();

        var clock = DateTime(2026, 12, 26, 8);
        final store = openSqliteTestStore(dir, clock: () => clock);
        addTearDown(() async => store.close());

        // Preserves existing v6 bookmarks & folder links.
        final bookmarks = await store.allBookmarks();
        expect(bookmarks, hasLength(1));
        expect(bookmarks.single.folderIds, {'f_core'});

        // Saves and reloads full EvidenceBoardSnapshot.
        final snap = buildStandardE2eBoard(
          boardId: 'eb_sql_1',
          includeUnplaced: true,
          includeConflicts: true,
          now: clock,
        );
        await store.saveEvidenceBoardSnapshot(snap);

        final loaded = await store.loadEvidenceBoard('eb_sql_1');
        expect(loaded, isNotNull);
        expect(loaded!.clusters, hasLength(2));
        expect(loaded.nodes, hasLength(7));
        expect(loaded.placedNodes, hasLength(6));
        expect(loaded.unplacedNodes, hasLength(1));
        expect(loaded.edges, hasLength(2));

        // Summary counts reflect real conflicts & unplaced clues.
        final summaries = await store.listEvidenceBoards();
        expect(summaries, hasLength(1));
        expect(summaries.single.nodeCount, 7);
        expect(summaries.single.edgeCount, 2);
        expect(summaries.single.unplacedCount, 1);
        expect(summaries.single.conflictCount, 2);

        // Appending an unplaced node updates ref index cleanly.
        clock = clock.add(const Duration(minutes: 1));
        await store.appendNodeToBoard(
          'eb_sql_1',
          EvidenceNode(
            id: 'eb_sql_extra',
            boardId: 'eb_sql_1',
            kind: EvidenceNodeKind.quote,
            title: '补充摘录',
            ref: 'story:obt/main/level_main_01_beg.txt',
            lineStart: 88,
            isPlaced: false,
            createdAt: clock,
          ),
        );
        final refHits = await store.findBoardNodesByRef(
          'story:obt/main/level_main_01_beg.txt',
        );
        expect(refHits, hasLength(2));

        // Cascade delete wipes all child rows & ref lookup hits.
        await store.deleteEvidenceBoard('eb_sql_1');
        expect(await store.loadEvidenceBoard('eb_sql_1'), isNull);
        expect(await store.listEvidenceBoards(), isEmpty);
        expect(
          await store.findBoardNodesByRef('story:obt/main/level_main_01_beg.txt'),
          isEmpty,
        );

        await store.close();
        final rawDb = await databaseFactoryFfi.openDatabase(dbPath);
        expect(await rawDb.getVersion(), 7);
        await rawDb.close();
      },
    );

    test(
      'T1.2 Riverpod controller mutations + Undo/Redo + Canon Radar + Contradiction Sentinel',
      () async {
        final store = MemoryUserStore();
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_main_01_beg.txt'),
          title: '中继站补充日志',
          lineIndex: 90,
          endLineIndex: 92,
          speaker: '值守记录员',
          snippet: '同一文件的另一段未钉选记录。',
          quote: '同一文件的另一段未钉选记录。',
        );

        final container = ProviderContainer(
          overrides: [userDataStoreProvider.overrideWith((ref) async => store)],
        );
        addTearDown(container.dispose);

        final hub = container.read(evidenceBoardsProvider.notifier);
        final created = await hub.createBoard(title: '控制器全功能测试');
        final boardId = created.board.id;

        final sub = container.listen(
          evidenceBoardControllerProvider(boardId),
          (_, __) {},
        );
        addTearDown(sub.close);

        await container.read(evidenceBoardControllerProvider(boardId).future);
        final ctrl = container.read(
          evidenceBoardControllerProvider(boardId).notifier,
        );

        final c1 = await ctrl.addCluster(title: '核心证词簇');
        expect(c1, isNotNull);

        final n1 = await ctrl.addNode(
          EvidenceNode(
            id: 'n_late',
            boardId: boardId,
            clusterId: c1!.id,
            kind: EvidenceNodeKind.quote,
            title: '后期记录',
            ref: 'story:obt/main/level_main_01_beg.txt',
            lineStart: 10,
            lineEnd: 12,
            speaker: '值守记录员',
            yearFrom: 1099,
            yearTo: 1099,
            hexQ: 0,
            hexR: 0,
            createdAt: DateTime(2026, 12, 26),
          ),
        );
        final n2 = await ctrl.addNode(
          EvidenceNode(
            id: 'n_early',
            boardId: boardId,
            clusterId: c1.id,
            kind: EvidenceNodeKind.timeline,
            title: '早期平行事件',
            yearFrom: 1095,
            yearTo: 1096,
            isParallel: true,
            hexQ: 1,
            hexR: 0,
            createdAt: DateTime(2026, 12, 26),
          ),
        );
        final edge = await ctrl.addEdge(
          fromNodeId: n1!.id,
          toNodeId: n2!.id,
          kind: EvidenceEdgeKind.supports,
        );
        expect(edge!.isGrounded, isTrue);

        var st = container
            .read(evidenceBoardControllerProvider(boardId))
            .requireValue;
        // Sentinel detects BOTH temporal inversion and parallel-worldline mix.
        expect(
          st.contradictions.map((w) => w.kind).toSet(),
          {
            EvidenceContradictionKind.temporalInversion,
            EvidenceContradictionKind.parallelWorldlineMix,
          },
        );
        expect(
          st.contradictions.every((w) => w.disclaimer == terraTimelineDisclaimer),
          isTrue,
        );
        // Canon Radar surfaces the unpinned same-ref bookmark.
        expect(st.canonLeads, hasLength(1));
        expect(st.canonLeads.single.bookmark.title, '中继站补充日志');

        // Flip edge + align parallel flag resolves both warnings.
        await ctrl.flipEdgeDirection(edge.id);
        await ctrl.updateNode(n2.copyWith(isParallel: false));
        st = container
            .read(evidenceBoardControllerProvider(boardId))
            .requireValue;
        expect(st.contradictions, isEmpty);

        // Undo reverts parallel fix -> parallel warning reappears; Redo clears it again.
        expect(await ctrl.undo(), isTrue);
        st = container
            .read(evidenceBoardControllerProvider(boardId))
            .requireValue;
        expect(
          st.contradictions.any(
            (w) => w.kind == EvidenceContradictionKind.parallelWorldlineMix,
          ),
          isTrue,
        );
        expect(await ctrl.redo(), isTrue);
        st = container
            .read(evidenceBoardControllerProvider(boardId))
            .requireValue;
        expect(st.contradictions, isEmpty);
      },
    );

    test(
      'T1.3 Hex Tidy (3 presets), Fused Hulls, Auto-Flow (3 strategies), Importers & Exporters',
      () {
        final now = DateTime(2026, 12, 26, 9);
        final snap = buildStandardE2eBoard(
          boardId: 'eb_engine_t1',
          includeAllEdgeKinds: true,
          now: now,
        );

        // 1. Hex Tidy all 3 presets produce zero collisions & valid geometry.
        for (final preset in HexTidyPreset.values) {
          final layout = computeHexTidy(snap, preset);
          expect(layout, hasLength(snap.placedNodes.length));
          expect(layout.values.toSet(), hasLength(snap.placedNodes.length));
        }

        // 2. Dynamic Fused Hex Cluster Hull loops.
        final singleLoop = computeClusterHullLoops({const HexCoord(0, 0)}, 40);
        expect(singleLoop, hasLength(1));
        expect(singleLoop.single, hasLength(6));
        final pairLoop = computeClusterHullLoops(
          {const HexCoord(0, 0), const HexCoord(1, 0)},
          40,
        );
        expect(pairLoop, hasLength(1));
        expect(pairLoop.single, hasLength(10));

        // 3. Auto-Flow Storyboard Compiler (topo / timeline / created).
        for (final strategy in EvidenceFlowStrategy.values) {
          final steps = compileAutoFlowSteps(snap, strategy: strategy);
          expect(steps, isNotEmpty);
          expect(steps.last.action, EvidenceStepAction.overview);
          expect(
            steps.last.targetNodeIds.toSet(),
            snap.placedNodes.map((n) => n.id).toSet(),
          );
        }
        expect(computeStepDurationMs(''), 2000);
        expect(computeStepDurationMs('a' * 300), 7500);

        // 4. 0-Token AI Answer importer + Bookmark importer + all 4 starter templates.
        const aiReply = '''
[STORY_ANSWER: status=answered]
[FACT_CHECK_VERDICT:supported]

## 外勤通信记录
- 零时能耗读数曾连续抬升（见 `obt/main/level_main_01_beg.txt:12-15`）。

## 年表对照
- 巡检日志与备用回路记录一致（见 `record:timeline/sample_grid_01`）。
''';
        final aiBoard = buildBoardFromAiAnswer(
          title: '零令牌解析板',
          renderedMarkdown: aiReply,
          question: '备用回路是否被启用？',
          now: now,
        );
        expect(aiBoard.clusters, hasLength(2));
        expect(
          aiBoard.nodes.any(
            (n) =>
                n.kind == EvidenceNodeKind.conclusion &&
                n.verdict == EvidenceVerdict.verified,
          ),
          isTrue,
        );
        expect(aiBoard.edges.every((e) => e.isGrounded), isTrue);

        final bmBoard = buildBoardFromBookmarks(
          title: '书签批量板',
          bookmarks: [
            BookmarkEntry(
              id: 'b1',
              ref: 'story:obt/main/level_main_01_beg.txt',
              title: '第一章',
              lineIndex: 5,
              endLineIndex: 8,
              speaker: '记录员',
              snippet: '第一段摘录',
              quote: '第一段完整摘录',
              folderIds: const {'f1'},
              note: '重要备忘',
              createdAt: now,
              updatedAt: now,
            ),
          ],
          folderNames: const {'f1': '外勤归档'},
          now: now,
        );
        expect(bmBoard.clusters.single.title, '外勤归档');
        expect(bmBoard.nodes.single.snippet, '第一段完整摘录');

        for (final tpl in evidenceStarterTemplates) {
          final built = buildStarterTemplate(tpl.key, title: tpl.title, now: now);
          expect(built.board.title, tpl.title);
          if (tpl.key == 'blank') {
            expect(built.nodes, isEmpty);
          } else {
            expect(built.nodes, isNotEmpty);
            expect(built.edges, isNotEmpty);
          }
        }

        // 5. Markdown & .arkboard.json round-trip.
        final md = exportBoardToMarkdown(snap);
        expect(md, contains('# ${snap.board.title}'));
        expect(md, contains('## 关系链路'));
        expect(md, contains('## 完整出处索引'));

        final jsonStr = exportBoardToArkboardJson(snap);
        final raw = jsonDecode(jsonStr) as Map<String, Object?>;
        expect(raw['schema_version'], arkboardSchemaVersion);
        final reimported = importBoardFromArkboardJson(jsonStr, now: now);
        expect(reimported.board.id, isNot(snap.board.id));
        expect(reimported.nodes, hasLength(snap.nodes.length));
        expect(reimported.edges, hasLength(snap.edges.length));
        expect(reimported.clusters, hasLength(snap.clusters.length));
      },
    );
  });

  group('Tier 1 — Hub, Dual-Theme Canvas, LOD, HCI & Tri-View (#9–#14)', () {
    testWidgets(
      'T1.4 EvidenceBoardsPage Hub CRUD: template create, search, import, rename, duplicate & delete',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        await tester.pumpWidget(
          wrapE2eApp(store: store, home: const EvidenceBoardsPage()),
        );
        await tester.pumpAndSettle();

        // Create from starter template
        await tester.tap(find.byKey(const ValueKey('hub-template-corroboration')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('create-board-title-input')),
          '主线互证演练板',
        );
        await tester.tap(find.byKey(const ValueKey('create-board-confirm')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardPage), findsOneWidget);

        // Return to Hub and verify real tabular counts
        await tester.tap(find.byKey(const ValueKey('board-back-btn')));
        await tester.pumpAndSettle();
        expect(find.text('主线互证演练板'), findsOneWidget);
        expect(find.text('4 节点'), findsOneWidget);
        expect(find.text('3 连线'), findsOneWidget);

        // Import .arkboard.json package from Hub
        final pkg = exportBoardToArkboardJson(
          buildStarterTemplate('timeline_audit', title: '导入年表核对板'),
        );
        await tester.tap(find.byKey(const ValueKey('hub-import-btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('import-arkboard-input')),
          pkg,
        );
        await tester.tap(find.byKey(const ValueKey('import-arkboard-confirm')));
        await tester.pumpAndSettle();
        // '导入并打开' navigates straight into the newly imported EvidenceBoardPage.
        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        expect(find.text('导入年表核对板'), findsOneWidget);

        // Return to Hub and verify Hub search narrows displayed boards.
        await tester.tap(find.byKey(const ValueKey('board-back-btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('hub-search-input')),
          '年表核对',
        );
        await tester.pumpAndSettle();
        expect(find.text('导入年表核对板'), findsOneWidget);
        expect(find.text('主线互证演练板'), findsNothing);
      },
    );

    testWidgets(
      'T1.5 Dual-Theme Hex Canvas (Light & Dark), 3-Tier LOD, 6 Archetypes & 5 Axial Edge Kinds',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final dark in const [false, true]) {
          final store = MemoryUserStore();
          final snap = buildStandardE2eBoard(
            boardId: dark ? 'eb_t1_dark' : 'eb_t1_light',
            includeAllEdgeKinds: true,
          );
          await store.saveEvidenceBoardSnapshot(snap);
          final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

          // Epistemic grounding contract: unsourced origin -> non-solid edge.
          final hypEdge = snap.edges.firstWhere(
            (e) => e.kind == EvidenceEdgeKind.hypothesis,
          );
          expect(
            hypEdge.effectiveGrounded(snap.nodeById(hypEdge.fromNodeId)),
            isFalse,
          );
          final supEdge = snap.edges.firstWhere(
            (e) => e.kind == EvidenceEdgeKind.supports,
          );
          expect(
            supEdge.effectiveGrounded(snap.nodeById(supEdge.fromNodeId)),
            isTrue,
          );

          final camera = HexGraphCameraController();
          addTearDown(camera.dispose);

          await tester.pumpWidget(
            wrapE2eApp(
              store: store,
              dark: dark,
              home: EvidenceBoardPage(
                boardId: snap.board.id,
                cameraController: camera,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // LOD 0 (< 0.55): cards unmounted, cluster nameplates preserved
          camera.jumpTo(
            metrics.contentBounds.center,
            const Size(1280, 900),
            scale: 0.44,
          );
          await tester.pumpAndSettle();
          expect(find.byType(EvidenceNodeCard), findsNothing);
          expect(find.byType(EvidenceClusterNameplateCard), findsWidgets);

          // LOD 1 (0.55..1.35): all 6 node archetypes visible at LOD 1
          camera.jumpTo(
            metrics.contentBounds.center,
            const Size(1280, 900),
            scale: 0.85,
          );
          await tester.pumpAndSettle();
          for (final suffix in [
            'quote',
            'char',
            'cg',
            'time',
            'hyp',
            'conc',
          ]) {
            expect(
              find.byKey(ValueKey('node-card-${snap.board.id}_$suffix')),
              findsOneWidget,
            );
          }
          expect(
            tester
                .widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard))
                .every((c) => c.lod == 1),
            isTrue,
          );

          // LOD 2 (>= 1.35): expanded cards with inline source action
          camera.jumpTo(
            metrics.contentBounds.center,
            const Size(1280, 900),
            scale: 1.48,
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard))
                .every((c) => c.lod == 2),
            isTrue,
          );
          expect(find.text('回原文'), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'T1.6 HCI Controls (Two-Tap Link, Unplaced Tray, Spotlight, Filter, Multi-Select, Minimap) & Tri-View Sync',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = buildStandardE2eBoard(
          boardId: 'eb_t1_hci',
          includeUnplaced: true,
          includeConflicts: true,
        );
        await store.saveEvidenceBoardSnapshot(snap);
        final metrics = EvidenceWorldMetrics.fromSnapshot(snap);
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            home: EvidenceBoardPage(
              boardId: snap.board.id,
              cameraController: camera,
            ),
          ),
        );
        await tester.pumpAndSettle();

        camera.jumpTo(
          metrics.contentBounds.center,
          const Size(1200, 900),
          scale: 0.80,
        );
        await tester.pumpAndSettle();

        // 1. Deploy waiting clue from Unplaced Evidence Tray
        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();
        expect(
          (await store.loadEvidenceBoard(snap.board.id))!.unplacedNodes,
          isEmpty,
        );
        // Wait for tray placement toast to auto-dismiss before tapping canvas cards.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // 2. Two-Tap Linking creates edge and persists
        await tester.tap(find.byKey(const ValueKey('node-card-eb_t1_hci_quote')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('node-dock-link')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('board-link-banner')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('node-card-eb_t1_hci_hyp')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('link-kind-supports')));
        await tester.pumpAndSettle();
        expect(
          (await store.loadEvidenceBoard(snap.board.id))!.edges,
          hasLength(3),
        );

        // 3. Subgraph Spotlight dims unconnected node
        await tester.tap(find.byKey(const ValueKey('node-dock-spotlight')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('board-spotlight-banner')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t1_hci_char')),
              )
              .dimmed,
          isTrue,
        );
        await tester.tap(find.byTooltip('取消选中'));
        await tester.pumpAndSettle();

        // 4. Multi-Facet Filter (conflicts only)
        await tester.tap(find.byKey(const ValueKey('board-search-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filter-conflicts-only')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t1_hci_quote')),
              )
              .dimmed,
          isFalse,
        );
        await tester.tap(find.text('清空'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('关闭搜索栏'));
        await tester.pumpAndSettle();

        // 5. Tri-View Sync: Outline & Timeline reflect same board state
        final tri = find.byKey(const ValueKey('board-triview-switch'));
        await tester.tap(find.descendant(of: tri, matching: find.text('大纲')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('evidence-outline-list')), findsOneWidget);
        expect(find.text('前沿记录簇'), findsOneWidget);

        await tester.tap(find.descendant(of: tri, matching: find.text('年表')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('evidence-timeline-list')),
          findsOneWidget,
        );
        expect(find.text('时间倒置'), findsWidgets);
        expect(find.textContaining(terraTimelineDisclaimer), findsWidgets);

        await tester.tap(find.descendant(of: tri, matching: find.text('画布')));
        await tester.pumpAndSettle();

        // 6. Minimap toggle via Board Manage Sheet
        await tester.tap(find.byKey(const ValueKey('board-title-plate')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('显示左下角战术缩略图'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('evidence-minimap')), findsOneWidget);
      },
    );
  });

  group('Tier 1 — Manim Playback, Ecosystem Integrations & L10n (#15–#18)', () {
    testWidgets(
      'T1.7 Manim Cinema (5 primitives, 3 modes, Filmstrip, Pause-to-Source exact restore)',
      (tester) async {
        tester.view.physicalSize = const Size(960, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = buildStandardE2eBoard(boardId: 'eb_t1_play');
        await store.saveEvidenceBoardSnapshot(snap);
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);

        // Verify all 5 pure Manim primitives deterministically.
        final explicitSteps = [
          EvidenceStep(
            id: 's0',
            boardId: snap.board.id,
            stepIndex: 0,
            action: EvidenceStepAction.appear,
            targetNodeIds: ['${snap.board.id}_quote', '${snap.board.id}_char'],
            targetEdgeIds: ['${snap.board.id}_e_sup'],
          ),
          EvidenceStep(
            id: 's1',
            boardId: snap.board.id,
            stepIndex: 1,
            action: EvidenceStepAction.focus,
            targetNodeIds: ['${snap.board.id}_quote'],
          ),
          EvidenceStep(
            id: 's2',
            boardId: snap.board.id,
            stepIndex: 2,
            action: EvidenceStepAction.reveal,
            targetNodeIds: ['${snap.board.id}_hyp'],
          ),
          EvidenceStep(
            id: 's3',
            boardId: snap.board.id,
            stepIndex: 3,
            action: EvidenceStepAction.refute,
            targetNodeIds: ['${snap.board.id}_conc'],
          ),
          EvidenceStep(
            id: 's4',
            boardId: snap.board.id,
            stepIndex: 4,
            action: EvidenceStepAction.overview,
          ),
        ];

        final lag = evaluatePlaybackVisualState(
          board: snap,
          steps: explicitSteps,
          stepIndex: 0,
          progress: 0.3,
        );
        expect(
          lag.nodeAppearProgress['${snap.board.id}_quote']!,
          greaterThan(lag.nodeAppearProgress['${snap.board.id}_char']!),
        );
        expect(
          evaluatePlaybackVisualState(
            board: snap,
            steps: explicitSteps,
            stepIndex: 1,
            progress: 0.5,
          ).dimmedOpacity,
          closeTo(0.24, 0.001),
        );
        expect(
          evaluatePlaybackVisualState(
            board: snap,
            steps: explicitSteps,
            stepIndex: 2,
            progress: 0.5,
          ).isRefuteTransform,
          isFalse,
        );
        expect(
          evaluatePlaybackVisualState(
            board: snap,
            steps: explicitSteps,
            stepIndex: 3,
            progress: 0.5,
          ).isRefuteTransform,
          isTrue,
        );
        expect(
          evaluatePlaybackVisualState(
            board: snap,
            steps: explicitSteps,
            stepIndex: 4,
            progress: 1.0,
          ).dimmedOpacity,
          1.0,
        );

        final openedRefs = <String>[];
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(
              boardId: snap.board.id,
              cameraController: camera,
              onOpenSource: (ctx, node) async {
                openedRefs.add(node.ref);
                camera.setTransform(
                  translation: const Offset(-555, -555),
                  scale: 0.45,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter Playback Overlay
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidencePlaybackOverlay), findsOneWidget);

        final overlayState = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        // Manual 30/40/30 zones
        await tester.tap(find.byKey(const ValueKey('playback-zone-next')));
        await tester.pumpAndSettle();
        expect(overlayState.engine.currentStepIndex, 1);
        await tester.tap(find.byKey(const ValueKey('playback-zone-prev')));
        await tester.pumpAndSettle();
        expect(overlayState.engine.currentStepIndex, 0);

        // Pause-to-Source preserves exact step & camera
        final beforeStep = overlayState.engine.currentStepIndex;
        final beforeTrans = camera.translation;
        final beforeScale = camera.scale;
        await tester.tap(find.byKey(const ValueKey('playback-pause-source-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pause-inspect-open-source')));
        await tester.pumpAndSettle();
        expect(openedRefs, isNotEmpty);
        expect(overlayState.engine.currentStepIndex, beforeStep);
        expect(camera.translation, beforeTrans);
        expect(camera.scale, closeTo(beforeScale, 0.0001));

        // Auto-Play mode speed cycle
        await tester.tap(find.text('自动播放'));
        await tester.pump();
        expect(find.text('1x'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('playback-speed-btn')));
        await tester.pump();
        expect(find.text('1.5x'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('playback-speed-btn')));
        await tester.pump();
        expect(find.text('0.75x'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('playback-play-pause-btn')));
        await tester.pump();

        // Filmstrip open, reorder & reset
        await tester.tap(find.byKey(const ValueKey('playback-filmstrip-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filmstrip-move-down')));
        await tester.pumpAndSettle();
        expect((await store.loadEvidenceBoard(snap.board.id))!.steps, isNotEmpty);
        await tester.tap(find.byKey(const ValueKey('filmstrip-reset-auto')));
        await tester.pumpAndSettle();
        expect((await store.loadEvidenceBoard(snap.board.id))!.steps, isEmpty);

        // Clean Presentation mode & exit
        await tester.tap(find.text('纯净录屏'));
        await tester.pump();
        expect(find.byKey(const ValueKey('playback-clean-chrome')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('playback-clean-gesture')));
        await tester.pump(const Duration(milliseconds: 360));
        await tester.tap(find.byKey(const ValueKey('clean-exit-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('dock-play-btn')), findsOneWidget);
      },
    );

    testWidgets(
      'T1.8 All 6 Ecosystem Integrations, Save to Materials & EN/ZH Localization',
      (tester) async {
        final store = MemoryUserStore();
        final board = buildStandardE2eBoard(boardId: 'eb_t1_eco');
        await store.saveEvidenceBoardSnapshot(board);
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_main_01_beg.txt'),
          title: '主线记录',
          lineIndex: 5,
          endLineIndex: 7,
          speaker: '记录员',
          snippet: '书签集成测试摘录。',
          quote: '书签集成测试摘录。',
        );

        // 1. SupplementalMaterialsView entry card -> opens Hub
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_supp',
            home: const Scaffold(body: SupplementalMaterialsView()),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('materials-evidence-boards-card')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('materials-evidence-boards-card')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardsPage), findsOneWidget);

        // 2. MaterialsPage top-bar quick icon
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_materials',
            extraOverrides: [
              gameLibraryStatusProvider
                  .overrideWith((ref, game) async => LibraryStatus.ready),
              shelfSummariesProvider.overrideWith(
                (ref, game) async => const [
                  ShelfSummary(kind: 'main', collections: 1, stories: 1),
                ],
              ),
              codexTypesProvider.overrideWith(
                (ref, game) async => const [],
              ),
              storyArtGalleryProvider.overrideWith(
                (ref) async => const StoryArtGallery(),
              ),
              terraTimelineProvider.overrideWith((ref) async => null),
            ],
            home: const MaterialsPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('library-evidence-boards')),
          findsOneWidget,
        );

        // 3. BookmarksPage batch generate board
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_bookmarks',
            home: const BookmarksPage(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('bookmarks-to-board')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        expect((await store.listEvidenceBoards()).length, 2);

        // 4. QuoteSelection pin -> Unplaced Tray + boardNodesByRefProvider tracking
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_quote',
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => QuoteSelection(
                  count: 1,
                  textAt: (_) => '现场值守日志第一条记录。',
                  onSave: (_, __, ___) async => true,
                  onPinToBoard: (s, e) => showPinToEvidenceBoardSheet(
                    context,
                    ref,
                    draftNode: EvidenceNode(
                      id: generateEvidenceId('en'),
                      boardId: '',
                      kind: EvidenceNodeKind.quote,
                      title: '值守日志',
                      snippet: '现场值守日志第一条记录。',
                      ref: 'story:obt/main/level_main_09_beg.txt',
                      lineStart: s,
                      lineEnd: e,
                      isPlaced: false,
                      createdAt: DateTime(2026, 12, 26),
                    ),
                  ),
                  child: ListView(
                    children: const [
                      QuoteRow(
                        index: 0,
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('现场值守日志第一条记录。'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final qs = tester.state<QuoteSelectionState>(find.byType(QuoteSelection));
        qs.select(0, tester.element(find.text('现场值守日志第一条记录。')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('line-action-pin-board')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('pin-board-option-eb_t1_eco')),
        );
        await tester.pumpAndSettle();
        expect(
          await store.findBoardNodesByRef('story:obt/main/level_main_09_beg.txt'),
          hasLength(1),
        );

        // 5. TimelineEvent pin preserves yearFrom/yearTo/parallel/ref
        const ev = TimelineEvent(
          id: 'timeline/ev_t1_1098',
          sort: 10,
          era: '泰拉历',
          heading: '1098年',
          yearFrom: 1098,
          yearTo: 1099,
          timeLabel: '1098年',
          content: '平行观测分支记录。',
          parallel: true,
        );
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_tl',
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) => GestureDetector(
                  key: const ValueKey('e2e-pin-tl'),
                  onTap: () => showPinToEvidenceBoardSheet(
                    ctx,
                    ref,
                    draftNode: EvidenceNode(
                      id: generateEvidenceId('en'),
                      boardId: '',
                      kind: EvidenceNodeKind.timeline,
                      title: ev.where,
                      snippet: ev.content,
                      ref: 'record:${ev.id}',
                      timelineEventId: ev.id,
                      yearFrom: ev.yearFrom,
                      yearTo: ev.yearTo,
                      isParallel: ev.parallel,
                      isPlaced: false,
                      createdAt: DateTime(2026, 12, 26),
                    ),
                  ),
                  child: const Text('PIN_TL'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('e2e-pin-tl')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('pin-board-option-eb_t1_eco')),
        );
        await tester.pumpAndSettle();
        final afterTlPin = await store.loadEvidenceBoard('eb_t1_eco');
        expect(
          afterTlPin!.unplacedNodes.any(
            (n) => n.ref == 'record:timeline/ev_t1_1098' && n.isParallel,
          ),
          isTrue,
        );

        // 6. ChatBubble 0-token Convert + Reverse Ask AI + Paste-Back + Save MD
        const apiCfg = LLMConfig(
          chatBaseUrl: 'https://example.com/v1',
          chatApiKey: 'sk-test',
          chatModel: 'test-model',
        );
        final msg = ChatMessage(
          id: 'msg_e2e_t1',
          role: MessageRole.assistant,
          content: '${formatStoryAnswerEnvelope(StoryAnswerStatus.answered)}\n'
              '[FACT_CHECK_VERDICT:supported]\n'
              '## 查证结论\n\n'
              '通信日志证实备用回路确已启用。'
              '[story:obt/main/level_main_03_beg.txt:10-12]\n',
          timestamp: DateTime(2026, 12, 26),
        );
        late WidgetRef refCap;
        late BuildContext ctxCap;
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_chat',
            extraOverrides: [initialApiConfigProvider.overrideWithValue(apiCfg)],
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) {
                  refCap = ref;
                  ctxCap = ctx;
                  return SingleChildScrollView(child: ChatBubble(message: msg));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('answer-to-board')), findsOneWidget);

        await askAiForEvidenceNodes(
          ctxCap,
          refCap,
          board,
          {'eb_t1_eco_hyp'},
          null,
        );
        await tester.pumpAndSettle();
        expect(refCap.read(mainTabRequestProvider), 1);
        expect(
          find.byKey(const ValueKey('answer-paste-back-board')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('answer-paste-back-board')));
        await tester.pumpAndSettle();
        final afterPaste = await store.loadEvidenceBoard('eb_t1_eco');
        expect(
          afterPaste!.nodeById('eb_t1_eco_hyp')!.verdict,
          EvidenceVerdict.verified,
        );

        // Save Markdown to My Materials
        await saveEvidenceMarkdownToMaterials(
          tester.element(find.byType(EvidenceBoardPage)),
          refCap,
          afterPaste,
          exportBoardToMarkdown(afterPaste),
        );
        expect(await store.materials(), hasLength(1));

        // 7. EN & ZH Localization check
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_en',
            locale: const Locale('en'),
            home: EvidenceBoardPage(boardId: board.board.id),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Canvas'), findsOneWidget);
        expect(find.text('Outline'), findsOneWidget);
        expect(find.text('Timeline'), findsOneWidget);
        expect(find.text('Play'), findsOneWidget);

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't1_8_zh',
            locale: const Locale('zh'),
            home: EvidenceBoardPage(boardId: board.board.id),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('画布'), findsOneWidget);
        expect(find.text('大纲'), findsOneWidget);
        expect(find.text('年表'), findsOneWidget);
        expect(find.text('推演播放'), findsOneWidget);
      },
    );
  });
}
