import 'dart:convert';

import 'package:arklores/core/evidence_board/evidence_auto_flow.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_hex_layout.dart';
import 'package:arklores/core/evidence_board/evidence_importers.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/features/evidence_board/evidence_board_page.dart';
import 'package:arklores/features/evidence_board/evidence_boards_page.dart';
import 'package:arklores/features/evidence_board/evidence_node_card.dart';
import 'package:arklores/features/evidence_board/evidence_painters.dart';
import 'package:arklores/features/evidence_board/playback/playback_controls.dart';
import 'package:arklores/features/evidence_board/playback/playback_engine.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';
import 'e2e_harness.dart';

void main() {
  group('Tier 2 — Boundary, Corner, Negative & Stress E2E Tests', () {
    testWidgets(
      'T2.1 Empty board & 0-step playback handle gracefully without crash or broken overlay',
      (tester) async {
        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final blank = buildStarterTemplate('blank', title: '空板边界验证');
        await store.saveEvidenceBoardSnapshot(blank);

        // Pure engine checks for 0-step board.
        expect(compileAutoFlowSteps(blank), isEmpty);
        final visual = evaluatePlaybackVisualState(
          board: blank,
          steps: const [],
          stepIndex: 0,
          progress: 0.5,
        );
        expect(visual.isActive, isFalse);

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            home: EvidenceBoardPage(boardId: blank.board.id),
          ),
        );
        await tester.pumpAndSettle();

        // Tapping Play on empty board shows toast and does NOT mount broken overlay.
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidencePlaybackOverlay), findsNothing);
        expect(find.byKey(const ValueKey('board-default-dock')), findsOneWidget);

        // Tri-View switches cleanly on empty board.
        final tri = find.byKey(const ValueKey('board-triview-switch'));
        await tester.tap(find.descendant(of: tri, matching: find.text('大纲')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('evidence-outline-list')), findsOneWidget);

        await tester.tap(find.descendant(of: tri, matching: find.text('年表')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('evidence-timeline-list')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'T2.2 Cyclic graphs (2-cycle, 3-cycle, self-loop) terminate cleanly in Kahn topo sort & causalFlow tidy',
      () {
        final ts = DateTime(2026, 12, 26);
        final nodes = [
          for (var i = 0; i < 6; i++)
            EvidenceNode(
              id: 'cyc_$i',
              boardId: 'eb_cyc',
              kind: i == 5
                  ? EvidenceNodeKind.conclusion
                  : EvidenceNodeKind.quote,
              title: '循环节点 $i',
              verdict: i == 5
                  ? EvidenceVerdict.verified
                  : EvidenceVerdict.unverified,
              hexQ: i,
              hexR: 0,
              sortOrder: i,
              createdAt: ts.add(Duration(seconds: i)),
            ),
        ];
        final edges = <EvidenceEdge>[
          // 2-cycle: 0 <-> 1
          const EvidenceEdge(
            id: 'e01',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_0',
            toNodeId: 'cyc_1',
          ),
          const EvidenceEdge(
            id: 'e10',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_1',
            toNodeId: 'cyc_0',
          ),
          // 3-cycle: 2 -> 3 -> 4 -> 2
          const EvidenceEdge(
            id: 'e23',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_2',
            toNodeId: 'cyc_3',
          ),
          const EvidenceEdge(
            id: 'e34',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_3',
            toNodeId: 'cyc_4',
          ),
          const EvidenceEdge(
            id: 'e42',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_4',
            toNodeId: 'cyc_2',
          ),
          // Self-loop on 5
          const EvidenceEdge(
            id: 'e55',
            boardId: 'eb_cyc',
            fromNodeId: 'cyc_5',
            toNodeId: 'cyc_5',
          ),
        ];
        final snap = EvidenceBoardSnapshot(
          board: EvidenceBoard(
            id: 'eb_cyc',
            title: '环图鲁棒性测试',
            createdAt: ts,
            updatedAt: ts,
          ),
          nodes: nodes,
          edges: edges,
        );

        final steps = compileAutoFlowSteps(
          snap,
          strategy: EvidenceFlowStrategy.topo,
        );
        expect(steps, isNotEmpty);
        expect(steps.last.action, EvidenceStepAction.overview);
        final covered = <String>{
          for (final s in steps) ...s.targetNodeIds,
        };
        expect(covered, {for (final n in nodes) n.id});

        final tidy = computeHexTidy(snap, HexTidyPreset.causalFlow);
        expect(tidy, hasLength(nodes.length));
        expect(tidy.values.toSet(), hasLength(nodes.length));
      },
    );

    test(
      'T2.3 Exact 50-step Undo/Redo cap & redo-stack invalidation upon new mutation',
      () async {
        final store = MemoryUserStore();
        final container = ProviderContainer(
          overrides: [userDataStoreProvider.overrideWith((ref) async => store)],
        );
        addTearDown(container.dispose);

        final board = await container
            .read(evidenceBoardsProvider.notifier)
            .createBoard(title: '初始标题');
        final boardId = board.board.id;
        final sub = container.listen(
          evidenceBoardControllerProvider(boardId),
          (_, __) {},
        );
        addTearDown(sub.close);
        await container.read(evidenceBoardControllerProvider(boardId).future);
        final ctrl = container.read(
          evidenceBoardControllerProvider(boardId).notifier,
        );

        // Perform 60 mutations (exceeds 50-step cap by 10).
        for (var i = 1; i <= 60; i++) {
          await ctrl.updateBoardMeta(title: '修订-$i');
        }

        var undone = 0;
        while (await ctrl.undo()) {
          undone++;
        }
        expect(undone, maxEvidenceUndoSteps);
        expect(
          container
              .read(evidenceBoardControllerProvider(boardId))
              .requireValue
              .snapshot
              .board
              .title,
          '修订-10',
        );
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

        // Redo 3 times -> '修订-13', then apply a new mutation -> redo stack MUST clear.
        expect(await ctrl.redo(), isTrue);
        expect(await ctrl.redo(), isTrue);
        expect(await ctrl.redo(), isTrue);
        expect(
          container
              .read(evidenceBoardControllerProvider(boardId))
              .requireValue
              .snapshot
              .board
              .title,
          '修订-13',
        );

        await ctrl.updateBoardMeta(title: '分支新修订');
        final afterBranch = container
            .read(evidenceBoardControllerProvider(boardId))
            .requireValue;
        expect(afterBranch.canRedo, isFalse);
        expect(await ctrl.redo(), isFalse);
        expect(afterBranch.snapshot.board.title, '分支新修订');

        // Undo returns directly to '修订-13', not the discarded '修订-14'.
        expect(await ctrl.undo(), isTrue);
        expect(
          container
              .read(evidenceBoardControllerProvider(boardId))
              .requireValue
              .snapshot
              .board
              .title,
          '修订-13',
        );
      },
    );

    test(
      'T2.4 Temporal boundary (yearFrom == yearTo vs >) & parallel symmetry vs edge-kind scoping',
      () {
        final ts = DateTime(2026, 12, 26);
        EvidenceBoardSnapshot buildPair({
          int? aFrom,
          int? aTo,
          bool aPar = false,
          int? bFrom,
          int? bTo,
          bool bPar = false,
          EvidenceEdgeKind kind = EvidenceEdgeKind.supports,
        }) =>
            EvidenceBoardSnapshot(
              board: EvidenceBoard(
                id: 'eb_bva',
                title: 'BVA',
                createdAt: ts,
                updatedAt: ts,
              ),
              nodes: [
                EvidenceNode(
                  id: 'a',
                  boardId: 'eb_bva',
                  kind: EvidenceNodeKind.timeline,
                  title: 'A',
                  yearFrom: aFrom,
                  yearTo: aTo,
                  isParallel: aPar,
                  createdAt: ts,
                ),
                EvidenceNode(
                  id: 'b',
                  boardId: 'eb_bva',
                  kind: EvidenceNodeKind.timeline,
                  title: 'B',
                  yearFrom: bFrom,
                  yearTo: bTo,
                  isParallel: bPar,
                  createdAt: ts,
                ),
              ],
              edges: [
                EvidenceEdge(
                  id: 'e',
                  boardId: 'eb_bva',
                  fromNodeId: 'a',
                  toNodeId: 'b',
                  kind: kind,
                ),
              ],
            );

        // Exact boundary: yearFrom == yearTo -> valid (0 warnings).
        expect(
          detectContradictions(
            buildPair(aFrom: 1096, aTo: 1096, bFrom: 1096, bTo: 1096),
          ),
          isEmpty,
        );
        // Overlapping range: aFrom (1096) <= bTo (1098) -> valid.
        expect(
          detectContradictions(
            buildPair(aFrom: 1096, aTo: 1099, bFrom: 1094, bTo: 1098),
          ),
          isEmpty,
        );
        // Boundary + 1: aFrom (1097) > bTo (1096) -> temporalInversion.
        final inv = detectContradictions(
          buildPair(aFrom: 1097, aTo: 1097, bFrom: 1095, bTo: 1096),
        );
        expect(inv, hasLength(1));
        expect(inv.single.kind, EvidenceContradictionKind.temporalInversion);

        // Single-year node (bTo == null uses effectiveYearEnd == bFrom).
        expect(
          detectContradictions(buildPair(aFrom: 1097, bFrom: 1096)),
          hasLength(1),
        );
        // Undated node -> no false positive.
        expect(
          detectContradictions(buildPair(aFrom: 1097, bFrom: null)),
          isEmpty,
        );

        // Parallel symmetry: parallel->parallel OK; main->main OK; mixed -> warning.
        expect(
          detectContradictions(
            buildPair(aFrom: 1095, bFrom: 1096, aPar: true, bPar: true),
          ),
          isEmpty,
        );
        expect(
          detectContradictions(
            buildPair(aFrom: 1095, bFrom: 1096, aPar: false, bPar: true),
          ).map((w) => w.kind),
          [EvidenceContradictionKind.parallelWorldlineMix],
        );
        expect(
          detectContradictions(
            buildPair(aFrom: 1095, bFrom: 1096, aPar: true, bPar: false),
          ).map((w) => w.kind),
          [EvidenceContradictionKind.parallelWorldlineMix],
        );

        // Non-causal/non-timeline edges (contradicts, identity, hypothesis) never fire duplicate warnings.
        for (final nonChecked in const [
          EvidenceEdgeKind.contradicts,
          EvidenceEdgeKind.identity,
          EvidenceEdgeKind.hypothesis,
        ]) {
          expect(
            detectContradictions(
              buildPair(
                aFrom: 1100,
                bFrom: 1090,
                aPar: true,
                bPar: false,
                kind: nonChecked,
              ),
            ),
            isEmpty,
          );
        }
      },
    );

    test(
      'T2.5 .arkboard.json adversarial inputs, copyright truncation, data-URI strip & dangling edges',
      () {
        // 1. Invalid JSON & unsupported schema versions rejected with FormatException.
        for (final bad in const [
          '',
          '{broken json',
          '[]',
          '{"schema_version": 0, "board": {}}',
          '{"schema_version": 2, "board": {}}',
          '{"schema_version": "1", "board": {}}',
          '{"schema_version": 1}',
          '{"schema_version": 1, "board": "not-an-object"}',
        ]) {
          expect(
            () => importBoardFromArkboardJson(bad),
            throwsFormatException,
            reason: 'Expected FormatException for payload: $bad',
          );
        }

        // 2. Oversized snippets, bundled material:terra* stricter cap, base64 data-URI strip,
        // and special/meta characters round-trip integrity.
        final ts = DateTime(2026, 12, 26);
        final adv = EvidenceBoardSnapshot(
          board: EvidenceBoard(
            id: 'adv_b',
            title: '特殊字符 "引号" \\反斜杠 [标签] <tag>',
            createdAt: ts,
            updatedAt: ts,
          ),
          nodes: [
            EvidenceNode(
              id: 'adv_terra',
              boardId: 'adv_b',
              kind: EvidenceNodeKind.quote,
              title: '受保护设定集摘录',
              ref: 'material:terra@1:1-9',
              snippet: '设' * 400,
              body:
                  '附带内联图 data:image/png;base64,iVBORw0KGgoAAAANSUhEUg== 正文保留',
              portraitId: 'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
              artId: 'data:image/webp;base64,UklGRh4AAABXRUJQ',
              createdAt: ts,
            ),
            EvidenceNode(
              id: 'adv_story',
              boardId: 'adv_b',
              kind: EvidenceNodeKind.quote,
              title: '超长剧情引文',
              ref: 'story:obt/main/level_01.txt',
              snippet: '引' * 500,
              body: '含换行\n与\t制表符和 "quotes" 的备注',
              portraitId: 'char_002_amiya_1#5\$1',
              artId: 'bg_command_room',
              createdAt: ts,
            ),
          ],
          edges: const [],
        );

        final exported = exportBoardToArkboardJson(adv);
        expect(exported, isNot(contains('data:image/png;base64')));
        expect(exported, isNot(contains('data:image/jpeg;base64')));
        expect(exported, isNot(contains('data:image/webp;base64')));

        final reimported = importBoardFromArkboardJson(exported, now: ts);
        expect(reimported.board.title, adv.board.title);
        expect(
          reimported.nodes[0].snippet.length,
          lessThanOrEqualTo(arkboardBundledMaterialSnippetLength),
        );
        expect(reimported.nodes[0].portraitId, isEmpty);
        expect(reimported.nodes[0].artId, isEmpty);
        expect(reimported.nodes[0].body, isNot(contains('data:image/')));
        expect(reimported.nodes[0].body, contains('正文保留'));

        expect(
          reimported.nodes[1].snippet.length,
          lessThanOrEqualTo(arkboardMaxSnippetLength),
        );
        expect(reimported.nodes[1].portraitId, 'char_002_amiya_1#5\$1');
        expect(reimported.nodes[1].artId, 'bg_command_room');
        expect(reimported.nodes[1].body, contains('\n'));

        // 3. Dangling edges referencing non-existent nodes are dropped safely.
        final map = jsonDecode(exported) as Map<String, Object?>;
        map['edges'] = [
          {
            'id': 'dangling_e',
            'from_node_id': 'missing_a',
            'to_node_id': 'missing_b',
            'kind': 'supports',
          },
        ];
        final withDangling = importBoardFromArkboardJson(jsonEncode(map));
        expect(withDangling.edges, isEmpty);
      },
    );

    testWidgets(
      'T2.6 Narrow 390x844 mobile portrait & 844x390 landscape render Hub, Canvas, Search, Outline, Timeline & Playback with zero overflow',
      (tester) async {
        final store = MemoryUserStore();
        final snap = buildStandardE2eBoard(
          boardId: 'eb_t2_viewport',
          includeUnplaced: true,
          includeConflicts: true,
        );
        await store.saveEvidenceBoardSnapshot(snap);

        for (final size in const [Size(390, 844), Size(844, 390)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          // Hub
          await tester.pumpWidget(
            wrapE2eApp(
              store: store,
              scopeTag: 'hub-${size.width.toInt()}',
              home: const EvidenceBoardsPage(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Workbench Canvas + Search + Outline + Timeline + Playback
          await tester.pumpWidget(
            wrapE2eApp(
              store: store,
              disableAnimations: true,
              scopeTag: 'board-${size.width.toInt()}',
              home: EvidenceBoardPage(boardId: snap.board.id),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('board-search-btn')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('board-search-panel')), findsOneWidget);
          expect(tester.takeException(), isNull);

          final tri = find.byKey(const ValueKey('board-triview-switch'));
          await tester.tap(find.descendant(of: tri, matching: find.text('大纲')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.descendant(of: tri, matching: find.text('年表')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.descendant(of: tri, matching: find.text('画布')));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
          await tester.pumpAndSettle();
          expect(find.byType(EvidencePlaybackOverlay), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.reset);
      },
    );

    testWidgets(
      'T2.7 Reduced-motion (disableAnimations: true) snaps immediately on start and every step change',
      (tester) async {
        tester.view.physicalSize = const Size(960, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = buildStandardE2eBoard(boardId: 'eb_t2_rm');
        await store.saveEvidenceBoardSnapshot(snap);

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(boardId: snap.board.id),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pump();
        final overlay = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        expect(overlay.engine.reducedMotion, isTrue);
        expect(overlay.engine.primitiveProgress, 1.0);

        await tester.tap(find.byKey(const ValueKey('playback-zone-next')));
        await tester.pump();
        expect(overlay.engine.currentStepIndex, 1);
        expect(overlay.engine.primitiveProgress, 1.0);

        await tester.tap(find.byKey(const ValueKey('playback-zone-prev')));
        await tester.pump();
        expect(overlay.engine.currentStepIndex, 0);
        expect(overlay.engine.primitiveProgress, 1.0);
      },
    );

    testWidgets(
      'T2.8 Large 48-node board viewport culling, LOD 0 total card collapse & zero-collision Hex Tidy',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final large = buildLargeE2eBoard(boardId: 'eb_t2_large', nodeCount: 48);
        await store.saveEvidenceBoardSnapshot(large);
        final metrics = EvidenceWorldMetrics.fromSnapshot(large);

        // Verify zero-collision Hex Tidy across all 3 presets on 48 nodes.
        for (final preset in HexTidyPreset.values) {
          final map = computeHexTidy(large, preset);
          expect(map, hasLength(48));
          expect(map.values.toSet(), hasLength(48));
        }

        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            home: EvidenceBoardPage(
              boardId: large.board.id,
              cameraController: camera,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Zoomed into origin at LOD 2 -> viewport culling mounts strictly fewer than 48 cards.
        camera.jumpTo(
          metrics.centerOf(const HexCoord(0, 0)),
          const Size(1000, 760),
          scale: 1.45,
        );
        await tester.pumpAndSettle();
        final mountedAtLod2 =
            tester.widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard));
        expect(mountedAtLod2.length, greaterThan(0));
        expect(mountedAtLod2.length, lessThan(48));

        // Zoomed out to LOD 0 (< 0.55) -> ALL 48 EvidenceNodeCard widgets unmounted,
        // while cluster nameplates remain visible.
        camera.jumpTo(
          metrics.contentBounds.center,
          const Size(1000, 760),
          scale: 0.38,
        );
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceNodeCard), findsNothing);
        expect(find.byType(EvidenceClusterNameplateCard), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
