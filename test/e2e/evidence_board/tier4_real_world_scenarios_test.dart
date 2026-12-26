import 'dart:io';

import 'package:arklores/core/agent/chat_message.dart';
import 'package:arklores/core/agent/story_answer.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/ai/quote_selection.dart';
import 'package:arklores/features/ai/widgets/chat_bubble.dart';
import 'package:arklores/features/evidence_board/evidence_board_page.dart';
import 'package:arklores/features/evidence_board/evidence_boards_page.dart';
import 'package:arklores/features/evidence_board/evidence_node_card.dart';
import 'package:arklores/features/evidence_board/evidence_painters.dart';
import 'package:arklores/features/evidence_board/evidence_router.dart';
import 'package:arklores/features/evidence_board/playback/playback_controls.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/memory_user_store.dart';
import '../../support/temp_dir.dart';
import 'e2e_harness.dart';

void main() {
  sqfliteFfiInit();

  group('Tier 4 — Real-World Lore Investigation E2E Scenarios', () {
    testWidgets(
      'Scenario 1: Multi-Chapter Field Log Corroboration (Bookmarks + Reader Pin -> Tray -> Link -> Causal Tidy -> Playback -> Save MD)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_sector_01.txt'),
          title: '前沿观测日志·一',
          lineIndex: 14,
          endLineIndex: 16,
          speaker: '观测员甲',
          snippet: '北侧天线在零时十五分接收到未登记频率。',
          quote: '北侧天线在零时十五分接收到未登记频率。',
          collectionTitle: '观测站记录',
        );
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_sector_02.txt'),
          title: '外勤巡检报告·二',
          lineIndex: 31,
          endLineIndex: 33,
          speaker: '巡检员乙',
          snippet: '巡检队在同一时段记录到备用发电机自动启动。',
          quote: '巡检队在同一时段记录到备用发电机自动启动。',
          collectionTitle: '巡检档案',
        );

        // Step 1: Generate board from BookmarksPage.
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            disableAnimations: true,
            scopeTag: 's1_bm',
            home: const BookmarksPage(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('bookmarks-to-board')));
        await tester.pumpAndSettle();

        final boardId = (await store.listEvidenceBoards()).single.board.id;

        // Step 2: Pin a third clue from Story Reader QuoteSelection into Unplaced Tray.
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 's1_quote',
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) => QuoteSelection(
                  count: 1,
                  textAt: (_) => '调度台日志显示主备电网曾短暂并网。',
                  onSave: (_, __, ___) async => true,
                  onPinToBoard: (s, e) => showPinToEvidenceBoardSheet(
                    ctx,
                    ref,
                    draftNode: EvidenceNode(
                      id: 's1_pinned_dispatch',
                      boardId: '',
                      kind: EvidenceNodeKind.quote,
                      title: '调度台并网摘录',
                      snippet: '调度台日志显示主备电网曾短暂并网。',
                      ref: 'story:obt/main/level_sector_03.txt',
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
                          child: Text('调度台日志显示主备电网曾短暂并网。'),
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
        qs.select(0, tester.element(find.text('调度台日志显示主备电网曾短暂并网。')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('line-action-pin-board')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('pin-board-option-$boardId')));
        await tester.pumpAndSettle();

        // Step 3: Return to board, deploy from Tray, add conclusion, link & Causal Tidy.
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            disableAnimations: true,
            scopeTag: 's1_work',
            home: EvidenceBoardPage(boardId: boardId, cameraController: camera),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        final ctrl = container.read(
          evidenceBoardControllerProvider(boardId).notifier,
        );
        final conc = await ctrl.addNode(
          EvidenceNode(
            id: 's1_conc',
            boardId: boardId,
            kind: EvidenceNodeKind.conclusion,
            title: '综合结论：高频信号触发了备用电网并网',
            body: '三份独立记录时间吻合，构成完整互证链。',
            verdict: EvidenceVerdict.verified,
            hexQ: 4,
            hexR: 0,
            createdAt: DateTime(2026, 12, 26, 12),
          ),
        );
        final cur = (await store.loadEvidenceBoard(boardId))!;
        for (final q in cur.nodes.where((n) => n.kind == EvidenceNodeKind.quote)) {
          await ctrl.addEdge(
            fromNodeId: q.id,
            toNodeId: conc!.id,
            kind: EvidenceEdgeKind.supports,
          );
        }
        await tester.pumpAndSettle();

        // Step 4: Hex Tidy Causal Flow.
        await tester.tap(find.byKey(const ValueKey('dock-hex-tidy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tidy-causal-flow')));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        final tidied = (await store.loadEvidenceBoard(boardId))!;
        final concNode = tidied.nodeById('s1_conc')!;
        for (final q in tidied.nodes.where((n) => n.kind == EvidenceNodeKind.quote)) {
          expect(concNode.hexQ, greaterThan(q.hexQ));
        }

        // Step 5: Present via Manim Playback (Manual + Auto), then exit and Save MD to Materials.
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('playback-zone-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('board-title-plate')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('导出与分享（Markdown / .arkboard.json）'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('share-save-to-materials')));
        await tester.pumpAndSettle();

        final mats = await store.materials();
        expect(mats, hasLength(1));
        expect(mats.single.body, contains('综合结论：高频信号触发了备用电网并网'));
        expect(mats.single.body, contains('## 关系链路'));
      },
    );

    testWidgets(
      'Scenario 2: Chronological Anomaly & Parallel Branch Audit (Timeline Pins -> Sentinel -> Fix -> Undo/Redo -> Archive)',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final base = EvidenceBoardSnapshot(
          board: EvidenceBoard(
            id: 'eb_s2_audit',
            title: '年表分歧专项排查',
            createdAt: DateTime(2026, 12, 26),
            updatedAt: DateTime(2026, 12, 26),
          ),
        );
        await store.saveEvidenceBoardSnapshot(base);

        // Pin two Terra timeline events (one main 1098, one parallel 1095).
        const evMain = TimelineEvent(
          id: 'timeline/s2_main_1098',
          sort: 20,
          era: '泰拉历',
          heading: '1098年',
          yearFrom: 1098,
          yearTo: 1098,
          timeLabel: '1098年',
          content: '主线档案记载的阵列重启年份。',
          parallel: false,
        );
        const evParallel = TimelineEvent(
          id: 'timeline/s2_par_1095',
          sort: 10,
          era: '泰拉历',
          heading: '1095年',
          yearFrom: 1095,
          yearTo: 1096,
          timeLabel: '1095年',
          content: '平行观测分支记载的早期启动。',
          parallel: true,
        );

        for (final ev in const [evMain, evParallel]) {
          await store.appendNodeToBoard(
            'eb_s2_audit',
            EvidenceNode(
              id: ev.id.replaceAll('/', '_'),
              boardId: 'eb_s2_audit',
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
          );
        }

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            home: const EvidenceBoardPage(boardId: 'eb_s2_audit'),
          ),
        );
        await tester.pumpAndSettle();

        // Deploy both timeline events & create an inverted causal edge.
        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        final ctrl = container.read(
          evidenceBoardControllerProvider('eb_s2_audit').notifier,
        );
        final edge = await ctrl.addEdge(
          fromNodeId: 'timeline_s2_main_1098',
          toNodeId: 'timeline_s2_par_1095',
          kind: EvidenceEdgeKind.timeline,
        );
        await tester.pumpAndSettle();

        // Inspect Timeline View -> both Temporal Inversion & Parallel Worldline Mix flagged.
        final tri = find.byKey(const ValueKey('board-triview-switch'));
        await tester.tap(find.descendant(of: tri, matching: find.text('年表')));
        await tester.pumpAndSettle();
        expect(find.text('时间倒置'), findsWidgets);
        expect(find.text('平行世界混连'), findsWidgets);
        expect(find.textContaining(terraTimelineDisclaimer), findsWidgets);

        // Export Markdown while warnings exist -> warning section included.
        final mdWithWarnings = exportBoardToMarkdown(
          (await store.loadEvidenceBoard('eb_s2_audit'))!,
        );
        expect(mdWithWarnings, contains('## 时间线与世界线预警'));

        // Resolve both issues: flip edge & re-classify parallel node as main-line.
        await ctrl.flipEdgeDirection(edge!.id);
        final parNode = (await store.loadEvidenceBoard('eb_s2_audit'))!
            .nodeById('timeline_s2_par_1095')!;
        await ctrl.updateNode(parNode.copyWith(isParallel: false));
        await tester.pumpAndSettle();

        expect(
          container
              .read(evidenceBoardControllerProvider('eb_s2_audit'))
              .requireValue
              .contradictions,
          isEmpty,
        );

        // Undo restores warning; Redo clears again; export clean .arkboard.json archive.
        expect(await ctrl.undo(), isTrue);
        expect(
          container
              .read(evidenceBoardControllerProvider('eb_s2_audit'))
              .requireValue
              .contradictions,
          hasLength(1),
        );
        expect(await ctrl.redo(), isTrue);
        final cleanSnap = (await store.loadEvidenceBoard('eb_s2_audit'))!;
        final archive = exportBoardToArkboardJson(cleanSnap);
        final restored = importBoardFromArkboardJson(archive);
        expect(detectContradictions(restored), isEmpty);
      },
    );

    testWidgets(
      'Scenario 3: AI-Assisted Hypothesis Verification & Reveal Cinema (AI -> Ask -> Paste-Back -> Filmstrip -> Pause-to-Source)',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final board = buildStandardE2eBoard(
          boardId: 'eb_s3_cinema',
          title: '假说核验与推演演播',
        );
        await store.saveEvidenceBoardSnapshot(board);

        const apiCfg = LLMConfig(
          chatBaseUrl: 'https://example.com/v1',
          chatApiKey: 'sk-test',
          chatModel: 'test-model',
        );
        final aiVerification = ChatMessage(
          id: 's3_ai_reply',
          role: MessageRole.assistant,
          content: '${formatStoryAnswerEnvelope(StoryAnswerStatus.answered)}\n'
              '[FACT_CHECK_VERDICT:supported]\n'
              '## 核验结论\n\n'
              '地下管廊维护日志明确记录了主备回路共用同一转换箱。'
              '[story:obt/main/level_main_07_beg.txt:42-48]\n',
          timestamp: DateTime(2026, 12, 26),
        );

        late WidgetRef refCap;
        late BuildContext ctxCap;
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 's3_chat',
            extraOverrides: [initialApiConfigProvider.overrideWithValue(apiCfg)],
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) {
                  refCap = ref;
                  ctxCap = ctx;
                  return SingleChildScrollView(
                    child: ChatBubble(message: aiVerification),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Reverse Ask AI -> Paste-Back upgrades hypothesis to verified conclusion.
        await askAiForEvidenceNodes(
          ctxCap,
          refCap,
          board,
          {'eb_s3_cinema_hyp'},
          null,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('answer-paste-back-board')));
        await tester.pumpAndSettle();

        final verifiedSnap = (await store.loadEvidenceBoard('eb_s3_cinema'))!;
        expect(
          verifiedSnap.nodeById('eb_s3_cinema_hyp')!.kind,
          EvidenceNodeKind.conclusion,
        );
        expect(
          verifiedSnap.nodeById('eb_s3_cinema_hyp')!.verdict,
          EvidenceVerdict.verified,
        );

        // Open board with custom camera & Pause-to-Source observer, edit Filmstrip, play & inspect.
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);
        final inspectedRefs = <String>[];

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            disableAnimations: true,
            scopeTag: 's3_play',
            home: EvidenceBoardPage(
              boardId: 'eb_s3_cinema',
              cameraController: camera,
              onOpenSource: (ctx, node) async {
                inspectedRefs.add(node.ref);
                camera.setTransform(
                  translation: const Offset(-777, -333),
                  scale: 0.4,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();

        // Customize Filmstrip by adding a custom step & reordering.
        await tester.tap(find.byKey(const ValueKey('playback-filmstrip-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filmstrip-move-down')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filmstrip-close')));
        await tester.pumpAndSettle();

        // Pause-to-Source jumps to original citation & restores exact step + camera on return.
        final overlay = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        final savedStep = overlay.engine.currentStepIndex;
        final savedTrans = camera.translation;
        final savedScale = camera.scale;

        await tester.tap(find.byKey(const ValueKey('playback-pause-source-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pause-inspect-open-source')));
        await tester.pumpAndSettle();

        expect(inspectedRefs, isNotEmpty);
        expect(overlay.engine.currentStepIndex, savedStep);
        expect(camera.translation, savedTrans);
        expect(camera.scale, closeTo(savedScale, 0.0001));
      },
    );

    testWidgets(
      'Scenario 4: Cross-Device Research Handoff via Real SQLite v7 + Copyright-Safe .arkboard.json + Clean Presentation',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Device A persists to real SQLite v7 and exports a copyright-safe .arkboard.json package.
        final ts = DateTime(2026, 12, 26, 14);
        final deviceABoard = EvidenceBoardSnapshot(
          board: EvidenceBoard(
            id: 'dev_a_board',
            title: '跨设备档案移交板',
            subtitle: 'HANDOFF',
            createdAt: ts,
            updatedAt: ts,
          ),
          clusters: [
            EvidenceCluster(
              id: 'dev_a_c1',
              boardId: 'dev_a_board',
              title: '移交核心区',
              patternIndex: 1,
              updatedAt: ts,
            ),
          ],
          nodes: [
            EvidenceNode(
              id: 'dev_a_n1',
              boardId: 'dev_a_board',
              clusterId: 'dev_a_c1',
              kind: EvidenceNodeKind.quote,
              title: '受限设定摘录',
              ref: 'material:terra@1:20-24',
              snippet: '档' * 360,
              portraitId: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUg==',
              hexQ: 0,
              hexR: 0,
              createdAt: ts,
            ),
            EvidenceNode(
              id: 'dev_a_n2',
              boardId: 'dev_a_board',
              clusterId: 'dev_a_c1',
              kind: EvidenceNodeKind.conclusion,
              title: '跨设备核验结论',
              verdict: EvidenceVerdict.verified,
              hexQ: 2,
              hexR: 0,
              createdAt: ts.add(const Duration(seconds: 1)),
            ),
          ],
          edges: [
            EvidenceEdge(
              id: 'dev_a_e1',
              boardId: 'dev_a_board',
              fromNodeId: 'dev_a_n1',
              toNodeId: 'dev_a_n2',
              kind: EvidenceEdgeKind.supports,
              isGrounded: true,
              createdAt: ts,
            ),
          ],
          steps: const [
            EvidenceStep(
              id: 'dev_a_s0',
              boardId: 'dev_a_board',
              stepIndex: 0,
              action: EvidenceStepAction.appear,
              targetNodeIds: ['dev_a_n1'],
              caption: '展示受限设定摘录',
            ),
            EvidenceStep(
              id: 'dev_a_s1',
              boardId: 'dev_a_board',
              stepIndex: 1,
              action: EvidenceStepAction.reveal,
              targetNodeIds: ['dev_a_n2'],
              targetEdgeIds: ['dev_a_e1'],
              caption: '揭示跨设备核验结论',
            ),
          ],
        );

        late String sharePackage;
        await tester.runAsync(() async {
          final dirA = Directory.systemTemp.createTempSync('arklores_e2e_s4_a_');
          final storeA = openSqliteTestStore(dirA);
          try {
            await storeA.saveEvidenceBoardSnapshot(deviceABoard);
            final reloadedA = (await storeA.loadEvidenceBoard('dev_a_board'))!;
            sharePackage = exportBoardToArkboardJson(reloadedA);
          } finally {
            await storeA.close();
            await deleteTempDir(dirA);
          }
        });
        expect(sharePackage, isNot(contains('data:image/png;base64')));

        // Device B imports via Hub UI, then persists & reloads from fresh real SQLite v7 store B.
        final storeB = MemoryUserStore();
        await tester.pumpWidget(
          wrapE2eApp(
            store: storeB,
            disableAnimations: true,
            home: const EvidenceBoardsPage(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('hub-import-btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('import-arkboard-input')),
          sharePackage,
        );
        await tester.tap(find.byKey(const ValueKey('import-arkboard-confirm')));
        await tester.pumpAndSettle();

        final importedSummary = (await storeB.listEvidenceBoards()).single;
        final importedBoard =
            (await storeB.loadEvidenceBoard(importedSummary.board.id))!;
        expect(importedBoard.board.id, isNot('dev_a_board'));
        expect(
          importedBoard.nodes.first.snippet.length,
          lessThanOrEqualTo(arkboardBundledMaterialSnippetLength),
        );
        expect(importedBoard.nodes.first.portraitId, isEmpty);
        expect(importedBoard.steps, hasLength(2));
        expect(
          importedBoard.steps.first.targetNodeIds,
          [importedBoard.nodes.first.id],
        );

        await tester.runAsync(() async {
          final dirB = Directory.systemTemp.createTempSync('arklores_e2e_s4_b_');
          final sqliteB = openSqliteTestStore(dirB);
          try {
            await sqliteB.saveEvidenceBoardSnapshot(importedBoard);
            final reloadedB = await sqliteB.loadEvidenceBoard(
              importedBoard.board.id,
            );
            expect(reloadedB, isNotNull);
            expect(reloadedB!.steps, hasLength(2));
            expect(reloadedB.nodes.first.portraitId, isEmpty);
          } finally {
            await sqliteB.close();
            await deleteTempDir(dirB);
          }
        });

        // Device B's '导入并打开' has already navigated straight into EvidenceBoardPage -> run Clean Presentation.
        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('纯净录屏'));
        await tester.pump();
        expect(find.byKey(const ValueKey('playback-clean-chrome')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('playback-clean-gesture')));
        await tester.pump(const Duration(milliseconds: 360));
        expect(
          find.byKey(const ValueKey('playback-clean-pause-overlay')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('clean-exit-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('dock-play-btn')), findsOneWidget);
      },
    );

    testWidgets(
      'Scenario 5: Mobile Field Investigation (390x844 Portrait + Dark Theme + EN Locale + Reduced Motion)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();

        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            dark: true,
            locale: const Locale('en'),
            disableAnimations: true,
            home: const EvidenceBoardsPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Evidence Boards'), findsWidgets);

        // Create from starter template in EN Dark mobile Hub.
        await tester.tap(find.byKey(const ValueKey('hub-template-corroboration')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('create-board-title-input')),
          'Mobile Field Dossier',
        );
        await tester.tap(find.byKey(const ValueKey('create-board-confirm')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Drop an unplaced clue and deploy via Unplaced Tray on 390px phone.
        final boardId = (await store.listEvidenceBoards()).single.board.id;
        await store.appendNodeToBoard(
          boardId,
          EvidenceNode(
            id: 's5_mobile_clue',
            boardId: boardId,
            kind: EvidenceNodeKind.quote,
            title: 'Field Note 01',
            snippet: 'Relay meter ticked twice before shutdown.',
            ref: 'story:obt/main/level_mobile_01.txt',
            isPlaced: false,
            createdAt: DateTime(2026, 12, 26),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        container.invalidate(evidenceBoardControllerProvider(boardId));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();
        expect((await store.loadEvidenceBoard(boardId))!.unplacedNodes, isEmpty);

        // Switch Tri-View (Outline -> Timeline -> Canvas) in EN locale.
        final tri = find.byKey(const ValueKey('board-triview-switch'));
        await tester.tap(find.descendant(of: tri, matching: find.text('Outline')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('evidence-outline-list')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.descendant(of: tri, matching: find.text('Timeline')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('evidence-timeline-list')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.descendant(of: tri, matching: find.text('Canvas')));
        await tester.pumpAndSettle();

        // Reduced-motion playback on 390px phone with zero overflow.
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        final overlay = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        expect(overlay.engine.reducedMotion, isTrue);
        expect(overlay.engine.primitiveProgress, 1.0);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scenario 6: Large-Scale Archive Triage & Offline Canon Radar (42 Nodes -> Radar Lead Adoption -> LOD 0/1/2 -> Cluster Tidy -> Markdown)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final large = buildLargeE2eBoard(
          boardId: 'eb_s6_archive',
          nodeCount: 42,
          clusterCount: 4,
        );
        await store.saveEvidenceBoardSnapshot(large);

        // Seed an unpinned local bookmark matching one of the archive refs so Canon Radar fires.
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_archive_1.txt'),
          title: '未钉选归档补充摘录',
          lineIndex: 120,
          endLineIndex: 123,
          speaker: '档案管理员',
          snippet: '在主目录索引之外发现的补充批次。',
          quote: '在主目录索引之外发现的补充批次。',
        );

        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);
        final metrics = EvidenceWorldMetrics.fromSnapshot(large);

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

        // Step 1: Verify Offline Canon Radar surfaces the unpinned same-ref lead & adopt it.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        final boardState = container
            .read(evidenceBoardControllerProvider(large.board.id))
            .requireValue;
        expect(boardState.canonLeads, isNotEmpty);
        final lead = boardState.canonLeads.first;
        expect(lead.bookmark.title, '未钉选归档补充摘录');

        final ctrl = container.read(
          evidenceBoardControllerProvider(large.board.id).notifier,
        );
        await ctrl.addNode(
          EvidenceNode(
            id: generateEvidenceId('en'),
            boardId: large.board.id,
            kind: EvidenceNodeKind.quote,
            title: lead.bookmark.title,
            snippet: lead.bookmark.quote,
            ref: lead.bookmark.ref,
            lineStart: lead.bookmark.lineIndex,
            lineEnd: lead.bookmark.endLineIndex,
            isPlaced: false,
            createdAt: DateTime(2026, 12, 26),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          (await store.loadEvidenceBoard(large.board.id))!.unplacedNodes,
          hasLength(1),
        );

        // Step 2: Deploy adopted lead from Unplaced Tray.
        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();
        expect(
          (await store.loadEvidenceBoard(large.board.id))!.placedNodes,
          hasLength(43),
        );

        // Step 3: LOD 0 macro overview unmounts all 43 cards while keeping 4 cluster nameplates.
        camera.jumpTo(
          metrics.contentBounds.center,
          const Size(1200, 860),
          scale: 0.36,
        );
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceNodeCard), findsNothing);
        expect(find.byType(EvidenceClusterNameplateCard), findsWidgets);

        // Step 4: Zoom to LOD 2 over origin -> viewport culling keeps mounted cards well below 43.
        camera.jumpTo(
          metrics.centerOf(const HexCoord(0, 0)),
          const Size(1200, 860),
          scale: 1.45,
        );
        await tester.pumpAndSettle();
        final mounted =
            tester.widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard));
        expect(mounted.length, greaterThan(0));
        expect(mounted.length, lessThan(43));

        // Step 5: Hex Tidy (Cluster Islands) keeps all 43 nodes collision-free, then export Markdown.
        await tester.tap(find.byKey(const ValueKey('dock-hex-tidy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tidy-cluster-islands')));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        final finalSnap = (await store.loadEvidenceBoard(large.board.id))!;
        final coords = {
          for (final n in finalSnap.placedNodes) HexCoord(n.hexQ, n.hexR),
        };
        expect(coords, hasLength(43));

        final md = exportBoardToMarkdown(finalSnap);
        expect(md, contains('# 大型档案压力测试板'));
        expect(md, contains('未钉选归档补充摘录'));
        expect(md, contains('归档分区 1'));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
