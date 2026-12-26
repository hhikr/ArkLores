import 'dart:io';

import 'package:arklores/core/agent/chat_message.dart';
import 'package:arklores/core/agent/story_answer.dart';
import 'package:arklores/core/evidence_board/evidence_auto_flow.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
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
import 'package:arklores/features/evidence_board/playback/playback_engine.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/shared/providers/handoff_provider.dart';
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

  group('Tier 3 — Pairwise Cross-Feature E2E Workflows', () {
    testWidgets(
      'T3.1 Bookmarks -> Generate Board -> Hex Tidy -> Contradiction Sentinel -> Tri-View -> Undo/Redo',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_main_01_beg.txt'),
          title: '中继站晚间记录',
          lineIndex: 10,
          endLineIndex: 12,
          speaker: '值守员',
          snippet: '晚间能耗发生突变。',
          quote: '晚间能耗发生突变。',
          collectionTitle: '能源档案',
        );
        await store.saveBookmark(
          item: const LibraryRef.story('obt/main/level_main_02_beg.txt'),
          title: '早期维修日志',
          lineIndex: 4,
          endLineIndex: 6,
          speaker: '技师',
          snippet: '两年前曾更换过同型号稳压阀。',
          quote: '两年前曾更换过同型号稳压阀。',
          collectionTitle: '维修档案',
        );

        // 1. Open BookmarksPage and generate Evidence Board directly.
        await tester.pumpWidget(
          wrapE2eApp(store: store, home: const BookmarksPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('bookmarks-to-board')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardPage), findsOneWidget);

        final boards = await store.listEvidenceBoards();
        expect(boards, hasLength(1));
        final boardId = boards.single.board.id;

        // 2. Annotate years & add an inverted causal edge via controller to trigger Sentinel.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        final ctrl = container.read(
          evidenceBoardControllerProvider(boardId).notifier,
        );
        final snap = (await store.loadEvidenceBoard(boardId))!;
        expect(snap.nodes, hasLength(2));
        await ctrl.updateNode(snap.nodes[0].copyWith(yearFrom: 1099, yearTo: 1099));
        await ctrl.updateNode(
          snap.nodes[1].copyWith(yearFrom: 1095, yearTo: 1096, isParallel: true),
        );
        await ctrl.addEdge(
          fromNodeId: snap.nodes[0].id,
          toNodeId: snap.nodes[1].id,
          kind: EvidenceEdgeKind.supports,
        );
        await tester.pumpAndSettle();

        // Wait for BookmarksPage confirmation toast to dismiss before tapping bottom dock.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        // 3. Run Hex Tidy (Chronological) via Dock UI.
        await tester.tap(find.byKey(const ValueKey('dock-hex-tidy')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tidy-chronological')));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        final afterTidy = (await store.loadEvidenceBoard(boardId))!;
        final earlyNode = afterTidy.nodeById(snap.nodes[1].id)!;
        final lateNode = afterTidy.nodeById(snap.nodes[0].id)!;
        expect(earlyNode.hexQ, lessThan(lateNode.hexQ));

        // 4. Switch Tri-View to Timeline -> Contradiction Sentinel displays warnings + disclaimer.
        final tri = find.byKey(const ValueKey('board-triview-switch'));
        await tester.tap(find.descendant(of: tri, matching: find.text('年表')));
        await tester.pumpAndSettle();
        expect(find.text('时间倒置'), findsOneWidget);
        expect(find.textContaining(terraTimelineDisclaimer), findsWidgets);

        // 5. Switch to Outline -> both clusters and nodes synced.
        await tester.tap(find.descendant(of: tri, matching: find.text('大纲')));
        await tester.pumpAndSettle();
        expect(find.text('能源档案'), findsOneWidget);
        expect(find.text('维修档案'), findsOneWidget);

        // 6. Switch back to Canvas and verify Undo/Redo reverts & restores tidy.
        await tester.tap(find.descendant(of: tri, matching: find.text('画布')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('dock-undo')));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('dock-redo')));
        await tester.pumpAndSettle();
        final afterRedo = (await store.loadEvidenceBoard(boardId))!;
        expect(
          afterRedo.nodeById(snap.nodes[1].id)!.hexQ,
          lessThan(afterRedo.nodeById(snap.nodes[0].id)!.hexQ),
        );
      },
    );

    testWidgets(
      'T3.2 AI Answer (0-token) -> Evidence Board -> Reverse Ask AI Draft -> Paste-Back -> Hypothesis Reveal',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        const apiCfg = LLMConfig(
          chatBaseUrl: 'https://example.com/v1',
          chatApiKey: 'sk-test',
          chatModel: 'test-model',
        );

        final initialAnswer = ChatMessage(
          id: 'msg_init_ai',
          role: MessageRole.assistant,
          content: '${formatStoryAnswerEnvelope(StoryAnswerStatus.answered)}\n'
              '[FACT_CHECK_VERDICT:disputed]\n'
              '## 初步线索汇总\n\n'
              '中继站值班表记录了一次异常切换。'
              '[story:obt/main/level_main_01_beg.txt:10-12]\n',
          timestamp: DateTime(2026, 12, 26),
        );

        // 1. Convert completed AI answer to Evidence Board (0-token).
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            extraOverrides: [initialApiConfigProvider.overrideWithValue(apiCfg)],
            home: Scaffold(
              body: SingleChildScrollView(
                child: ChatBubble(message: initialAnswer),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('answer-to-board')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardPage), findsOneWidget);

        final boards = await store.listEvidenceBoards();
        expect(boards, hasLength(1));
        final boardId = boards.single.board.id;

        // 2. Add an open hypothesis node on that board.
        final boardContainer = ProviderScope.containerOf(
          tester.element(find.byType(EvidenceBoardPage)),
        );
        final ctrl = boardContainer.read(
          evidenceBoardControllerProvider(boardId).notifier,
        );
        final hyp = await ctrl.addNode(
          EvidenceNode(
            id: 'hyp_open_1',
            boardId: boardId,
            kind: EvidenceNodeKind.hypothesis,
            title: '假说：异常切换系人工指令触发',
            body: '需向 AI 查证原始操作日志。',
            verdict: EvidenceVerdict.unverified,
            requiredClues: 2,
            hexQ: 3,
            hexR: 0,
            createdAt: DateTime(2026, 12, 26),
          ),
        );
        expect(hyp, isNotNull);

        // 3. Trigger Reverse Ask AI Verification (`openAskWithEvidenceDraft`) & Paste-Back.
        final verifyReply = ChatMessage(
          id: 'msg_verify_ai',
          role: MessageRole.assistant,
          content: '${formatStoryAnswerEnvelope(StoryAnswerStatus.answered)}\n'
              '[FACT_CHECK_VERDICT:supported]\n'
              '## 原始日志核验\n\n'
              '控制台操作记录证实切换由手动口令触发。'
              '[story:obt/main/level_main_04_beg.txt:20-25]\n',
          timestamp: DateTime(2026, 12, 26, 11),
        );

        late WidgetRef chatRef;
        late BuildContext chatCtx;
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't3_2_verify',
            extraOverrides: [initialApiConfigProvider.overrideWithValue(apiCfg)],
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) {
                  chatRef = ref;
                  chatCtx = ctx;
                  return SingleChildScrollView(
                    child: ChatBubble(message: verifyReply),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final currentSnap = (await store.loadEvidenceBoard(boardId))!;
        await askAiForEvidenceNodes(
          chatCtx,
          chatRef,
          currentSnap,
          {'hyp_open_1'},
          null,
        );
        await tester.pumpAndSettle();
        expect(chatRef.read(mainTabRequestProvider), 1);
        expect(
          chatRef.read(askDraftRequestProvider)?.text,
          contains('假说：异常切换系人工指令触发'),
        );
        expect(chatRef.read(evidenceReturnTargetProvider)?.boardId, boardId);

        // 4. Tap Paste-Back -> hypothesis upgraded to verified conclusion & return target cleared.
        await tester.tap(find.byKey(const ValueKey('answer-paste-back-board')));
        await tester.pumpAndSettle();
        expect(chatRef.read(evidenceReturnTargetProvider), isNull);
        expect(find.byType(EvidenceBoardPage), findsOneWidget);

        final updated = (await store.loadEvidenceBoard(boardId))!;
        final upgraded = updated.nodeById('hyp_open_1')!;
        expect(upgraded.kind, EvidenceNodeKind.conclusion);
        expect(upgraded.verdict, EvidenceVerdict.verified);

        // 5. Auto-flow compiles a reveal step targeting the upgraded conclusion.
        final steps = compileAutoFlowSteps(updated);
        final revealStep = steps.firstWhere(
          (s) =>
              s.action == EvidenceStepAction.reveal &&
              s.targetNodeIds.contains('hyp_open_1'),
        );
        final revealVisual = evaluatePlaybackVisualState(
          board: updated,
          steps: steps,
          stepIndex: revealStep.stepIndex,
          progress: 0.65,
        );
        expect(revealVisual.transformNodeId, 'hyp_open_1');
        expect(revealVisual.isRefuteTransform, isFalse);
        expect(revealVisual.transformProgress, greaterThan(0.0));
      },
    );

    testWidgets(
      'T3.3 Reader Quote Pin -> Unplaced Tray -> Deploy to Hex -> Two-Tap Link -> Spotlight & Filter',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final board = buildStandardE2eBoard(boardId: 'eb_t3_3');
        await store.saveEvidenceBoardSnapshot(board);

        // 1. Pin quote via QuoteSelection -> showPinToEvidenceBoardSheet.
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't3_3_quote',
            home: Scaffold(
              body: Consumer(
                builder: (ctx, ref, _) => QuoteSelection(
                  count: 2,
                  textAt: (i) => i == 0 ? '备用电源的切换耗时不足两秒。' : '次日复查未见异常。',
                  onSave: (_, __, ___) async => true,
                  onPinToBoard: (s, e) => showPinToEvidenceBoardSheet(
                    ctx,
                    ref,
                    draftNode: EvidenceNode(
                      id: 'en_pinned_quote',
                      boardId: '',
                      kind: EvidenceNodeKind.quote,
                      title: '新增电源切换摘录',
                      snippet: '备用电源的切换耗时不足两秒。',
                      ref: 'story:obt/main/level_main_05_beg.txt',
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
                          child: Text('备用电源的切换耗时不足两秒。'),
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
        qs.select(0, tester.element(find.text('备用电源的切换耗时不足两秒。')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('line-action-pin-board')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('pin-board-option-eb_t3_3')),
        );
        await tester.pumpAndSettle();

        // 2. Open EvidenceBoardPage -> deploy from Unplaced Tray.
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);
        await tester.pumpWidget(
          wrapE2eApp(
            store: store,
            scopeTag: 't3_3_board',
            home: EvidenceBoardPage(
              boardId: 'eb_t3_3',
              cameraController: camera,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-unplaced-tray')));
        await tester.pumpAndSettle();
        expect(find.text('新增电源切换摘录'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
        await tester.pumpAndSettle();

        final placedSnap = (await store.loadEvidenceBoard('eb_t3_3'))!;
        expect(placedSnap.unplacedNodes, isEmpty);
        final deployedNode = placedSnap.nodes.firstWhere(
          (n) => n.title == '新增电源切换摘录',
        );

        // Frame full board at LOD 1 so both deployed node & hypothesis are tappable.
        final metrics = EvidenceWorldMetrics.fromSnapshot(placedSnap);
        camera.jumpTo(
          metrics.contentBounds.center,
          const Size(1200, 900),
          scale: 0.72,
        );
        await tester.pumpAndSettle();

        // 3. Two-Tap Link deployed quote -> open hypothesis.
        await tester.tap(find.byKey(ValueKey('node-card-${deployedNode.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('node-dock-link')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('node-card-eb_t3_3_hyp')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('link-kind-supports')));
        await tester.pumpAndSettle();

        // 4. Activate Subgraph Spotlight -> unconnected CG node dimmed, linked hypothesis bright.
        await tester.tap(find.byKey(const ValueKey('node-dock-spotlight')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t3_3_hyp')),
              )
              .dimmed,
          isFalse,
        );
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t3_3_cg')),
              )
              .dimmed,
          isTrue,
        );
        await tester.tap(find.byTooltip('取消选中'));
        await tester.pumpAndSettle();

        // 5. Multi-Facet Filter: unverified-only keeps hypothesis bright and dims verified conclusion.
        await tester.tap(find.byKey(const ValueKey('board-search-btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filter-unverified-only')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t3_3_hyp')),
              )
              .dimmed,
          isFalse,
        );
        expect(
          tester
              .widget<EvidenceNodeCard>(
                find.byKey(const ValueKey('node-card-eb_t3_3_conc')),
              )
              .dimmed,
          isTrue,
        );
      },
    );

    testWidgets(
      'T3.4 Board Authoring -> .arkboard.json Export -> Fresh SQLite Re-Import -> Manim Auto-Play & Filmstrip -> Markdown to Materials',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // 1. Author board & export .arkboard.json.
        final original = buildStandardE2eBoard(
          boardId: 'eb_t3_4_src',
          title: '可迁移演播考据板',
        );
        final exportedJson = exportBoardToArkboardJson(original);

        // 2. Import into a fresh store via EvidenceBoardsPage Hub, then mirror & verify in real SQLite v7.
        final freshStore = MemoryUserStore();

        await tester.pumpWidget(
          wrapE2eApp(
            store: freshStore,
            disableAnimations: true,
            home: const EvidenceBoardsPage(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('hub-import-btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('import-arkboard-input')),
          exportedJson,
        );
        await tester.tap(find.byKey(const ValueKey('import-arkboard-confirm')));
        await tester.pumpAndSettle();

        final importedList = await freshStore.listEvidenceBoards();
        expect(importedList, hasLength(1));
        final newBoardId = importedList.single.board.id;
        expect(newBoardId, isNot('eb_t3_4_src'));

        // 3. '导入并打开' opens the imported EvidenceBoardPage directly -> wait for import toast -> start Manim Auto-Play.
        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidencePlaybackOverlay), findsOneWidget);

        await tester.tap(find.text('自动播放'));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('playback-play-pause-btn')));
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('playback-filmstrip-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filmstrip-move-down')));
        await tester.pumpAndSettle();
        final afterFilmstrip = (await freshStore.loadEvidenceBoard(newBoardId))!;
        expect(afterFilmstrip.steps, isNotEmpty);

        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();

        // 4. Open Board Manage -> Export -> Save Markdown to My Materials.
        await tester.tap(find.byKey(const ValueKey('board-title-plate')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('导出与分享（Markdown / .arkboard.json）'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('share-save-to-materials')));
        await tester.pumpAndSettle();

        final savedMaterials = await freshStore.materials();
        expect(savedMaterials, hasLength(1));
        expect(savedMaterials.single.title, '可迁移演播考据板');
        expect(savedMaterials.single.body, contains('中继站通信摘录'));

        // 5. Verify full persistence round-trip in a real SQLite v7 database via runAsync.
        await tester.runAsync(() async {
          final dir = Directory.systemTemp.createTempSync('arklores_e2e_t3_4_');
          final sqliteStore = openSqliteTestStore(dir);
          try {
            await sqliteStore.saveEvidenceBoardSnapshot(afterFilmstrip);
            final reloaded = await sqliteStore.loadEvidenceBoard(newBoardId);
            expect(reloaded, isNotNull);
            expect(reloaded!.steps, hasLength(afterFilmstrip.steps.length));
            expect(reloaded.nodes, hasLength(afterFilmstrip.nodes.length));
          } finally {
            await sqliteStore.close();
            await deleteTempDir(dir);
          }
        });
      },
    );

    testWidgets(
      'T3.5 Dual Theme (Light Concrete / Dark Charcoal) x Dual Locale (EN / ZH) full Hub, Workbench & Playback parity',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final matrix = [
          (dark: false, locale: const Locale('zh'), title: '证据板', play: '推演播放'),
          (dark: false, locale: const Locale('en'), title: 'Evidence Boards', play: 'Play'),
          (dark: true, locale: const Locale('zh'), title: '证据板', play: '推演播放'),
          (dark: true, locale: const Locale('en'), title: 'Evidence Boards', play: 'Play'),
        ];

        for (final cell in matrix) {
          final store = MemoryUserStore();
          final snap = buildStandardE2eBoard(
            boardId: 'eb_m_${cell.dark}_${cell.locale.languageCode}',
            includeConflicts: true,
          );
          await store.saveEvidenceBoardSnapshot(snap);

          // Hub parity
          await tester.pumpWidget(
            wrapE2eApp(
              store: store,
              dark: cell.dark,
              locale: cell.locale,
              home: const EvidenceBoardsPage(),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(cell.title), findsWidgets);
          expect(tester.takeException(), isNull);

          // Workbench + Playback parity
          await tester.pumpWidget(
            wrapE2eApp(
              store: store,
              dark: cell.dark,
              locale: cell.locale,
              disableAnimations: true,
              home: EvidenceBoardPage(boardId: snap.board.id),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(cell.play), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
          await tester.pumpAndSettle();
          expect(find.byType(EvidencePlaybackOverlay), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
