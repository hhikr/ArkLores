import 'package:arklores/core/agent/chat_message.dart';
import 'package:arklores/core/agent/story_answer.dart';
import 'package:arklores/core/evidence_board/evidence_auto_flow.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_board_provider.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/core/materials/material_provider.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/ai/quote_selection.dart';
import 'package:arklores/features/ai/widgets/chat_bubble.dart';
import 'package:arklores/features/evidence_board/evidence_board_page.dart';
import 'package:arklores/features/evidence_board/evidence_boards_page.dart';
import 'package:arklores/features/evidence_board/evidence_editors.dart';
import 'package:arklores/features/evidence_board/evidence_painters.dart';
import 'package:arklores/features/evidence_board/evidence_router.dart';
import 'package:arklores/features/evidence_board/playback/playback_controls.dart';
import 'package:arklores/features/evidence_board/playback/playback_engine.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/features/library/material_pages.dart';
import 'package:arklores/shared/l10n/l10n.dart';
import 'package:arklores/shared/providers/handoff_provider.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:arklores/shared/theme/endfield_theme_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';

class _IdleMaterialLibrary extends MaterialLibraryController {
  _IdleMaterialLibrary(super.ref) : super(load: false) {
    state = const MaterialLibraryState();
  }

  @override
  Future<void> saveNote(note) async {}
}

Widget _wrapTestApp({
  required MemoryUserStore store,
  required Widget home,
  Locale locale = const Locale('zh'),
  bool disableAnimations = false,
  List<Override> extraOverrides = const [],
}) {
  return ProviderScope(
    key: ValueKey(
      'm3-${locale.languageCode}-$disableAnimations-${identityHashCode(store)}',
    ),
    overrides: [
      userDataStoreProvider.overrideWith((ref) async => store),
      themeProvider.overrideWith(
        (ref) => ThemeNotifier(
          EndfieldThemeTokens(),
          choice: AppTheme.endfield,
        ),
      ),
      materialLibraryProvider.overrideWith(_IdleMaterialLibrary.new),
      ...extraOverrides,
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        if (!disableAnimations) return child!;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        );
      },
      home: home,
    ),
  );
}

EvidenceBoardSnapshot _buildPlaybackBoard({String boardId = 'eb_m3_play'}) {
  final now = DateTime(2026, 12, 26, 9);
  final n1 = EvidenceNode(
    id: 'n1',
    boardId: boardId,
    kind: EvidenceNodeKind.quote,
    title: '第一条原文摘录',
    subtitle: 'MAIN 01-01',
    speaker: '观察员',
    snippet: '监控记录显示能量读数于零时出现第一次波动。',
    ref: 'story:obt/main/level_main_01_beg.txt',
    lineStart: 10,
    lineEnd: 12,
    yearFrom: 1094,
    hexQ: 0,
    hexR: 0,
    createdAt: now,
  );
  final n2 = EvidenceNode(
    id: 'n2',
    boardId: boardId,
    kind: EvidenceNodeKind.timeline,
    title: '泰拉年表事件',
    subtitle: '1095 年',
    snippet: '档案记载外勤队次年抵达现场复查。',
    ref: 'record:timeline/sample_ev_01',
    timelineEventId: 'timeline/sample_ev_01',
    yearFrom: 1095,
    hexQ: 2,
    hexR: 0,
    createdAt: now.add(const Duration(seconds: 1)),
  );
  final n3 = EvidenceNode(
    id: 'n3',
    boardId: boardId,
    kind: EvidenceNodeKind.hypothesis,
    title: '待证假说：信号来源',
    body: '两次波动可能源自同一套旧装置。',
    verdict: EvidenceVerdict.unverified,
    requiredClues: 2,
    hexQ: 1,
    hexR: 2,
    createdAt: now.add(const Duration(seconds: 2)),
  );
  final n4 = EvidenceNode(
    id: 'n4',
    boardId: boardId,
    kind: EvidenceNodeKind.conclusion,
    title: '阶段结论：回路已被改写',
    body: '结合原文与年表记录，装置读数曾被人工重置。',
    verdict: EvidenceVerdict.verified,
    hexQ: 3,
    hexR: 2,
    createdAt: now.add(const Duration(seconds: 3)),
  );

  final e1 = EvidenceEdge(
    id: 'e1',
    boardId: boardId,
    fromNodeId: 'n1',
    toNodeId: 'n3',
    kind: EvidenceEdgeKind.supports,
    isGrounded: true,
    createdAt: now,
  );
  final e2 = EvidenceEdge(
    id: 'e2',
    boardId: boardId,
    fromNodeId: 'n2',
    toNodeId: 'n4',
    kind: EvidenceEdgeKind.supports,
    isGrounded: true,
    createdAt: now,
  );

  return EvidenceBoardSnapshot(
    board: EvidenceBoard(
      id: boardId,
      title: '测试演播证据板',
      subtitle: 'PLAYBACK TEST',
      createdAt: now,
      updatedAt: now,
    ),
    nodes: [n1, n2, n3, n4],
    edges: [e1, e2],
  );
}

void main() {
  group('Manim Playback Engine Primitives & Reduced Motion', () {
    test('evaluates all 5 Manim primitives deterministically', () {
      final snap = _buildPlaybackBoard();
      final metrics = EvidenceWorldMetrics.fromSnapshot(snap);
      final steps = [
        const EvidenceStep(
          id: 's0',
          boardId: 'eb_m3_play',
          stepIndex: 0,
          action: EvidenceStepAction.appear,
          targetNodeIds: ['n1', 'n2', 'n3'],
          targetEdgeIds: ['e1'],
          caption: '多节点错峰入场',
        ),
        const EvidenceStep(
          id: 's1',
          boardId: 'eb_m3_play',
          stepIndex: 1,
          action: EvidenceStepAction.focus,
          targetNodeIds: ['n1'],
          caption: '聚焦核心原文',
        ),
        const EvidenceStep(
          id: 's2',
          boardId: 'eb_m3_play',
          stepIndex: 2,
          action: EvidenceStepAction.reveal,
          targetNodeIds: ['n3'],
          targetEdgeIds: ['e1'],
          caption: '揭晓假说',
        ),
        const EvidenceStep(
          id: 's3',
          boardId: 'eb_m3_play',
          stepIndex: 3,
          action: EvidenceStepAction.refute,
          targetNodeIds: ['n4'],
          targetEdgeIds: ['e2'],
          caption: '证伪反例',
        ),
        const EvidenceStep(
          id: 's4',
          boardId: 'eb_m3_play',
          stepIndex: 4,
          action: EvidenceStepAction.overview,
          caption: '总览全图',
        ),
      ];

      // 1. Create + LaggedStart (90ms stagger across n1, n2, n3)
      final lagMid = evaluatePlaybackVisualState(
        board: snap,
        steps: steps,
        stepIndex: 0,
        progress: 0.28,
      );
      expect(lagMid.isActive, isTrue);
      expect(lagMid.edgeDrawProgress, greaterThan(0.0));
      expect(lagMid.edgeDrawProgress, lessThan(1.0));
      expect(
        lagMid.nodeAppearProgress['n1']!,
        greaterThan(lagMid.nodeAppearProgress['n2']!),
      );
      expect(
        lagMid.nodeAppearProgress['n2']!,
        greaterThan(lagMid.nodeAppearProgress['n3']!),
      );

      // 2. FocusOn / Circumscribe (dim non-focus to 0.24 + clockwise scan)
      final focusMid = evaluatePlaybackVisualState(
        board: snap,
        steps: steps,
        stepIndex: 1,
        progress: 0.5,
      );
      expect(focusMid.dimmedOpacity, closeTo(0.24, 0.001));
      expect(focusMid.activeNodeIds, {'n1'});
      expect(focusMid.visibleNodeIds, containsAll(['n1', 'n2', 'n3']));
      expect(focusMid.focusScanProgress, greaterThan(0.5));

      // 3. ReplacementTransform (reveal shutter vs refute strike)
      final revealState = evaluatePlaybackVisualState(
        board: snap,
        steps: steps,
        stepIndex: 2,
        progress: 0.6,
      );
      expect(revealState.transformNodeId, 'n3');
      expect(revealState.isRefuteTransform, isFalse);
      expect(revealState.transformProgress, greaterThan(0.0));

      final refuteState = evaluatePlaybackVisualState(
        board: snap,
        steps: steps,
        stepIndex: 3,
        progress: 0.6,
      );
      expect(refuteState.transformNodeId, 'n4');
      expect(refuteState.isRefuteTransform, isTrue);
      expect(refuteState.transformProgress, greaterThan(0.0));

      // 4. Overview & MoveCamera bounding frame
      final overviewState = evaluatePlaybackVisualState(
        board: snap,
        steps: steps,
        stepIndex: 4,
        progress: 1.0,
      );
      expect(overviewState.visibleNodeIds, {'n1', 'n2', 'n3', 'n4'});
      expect(overviewState.dimmedOpacity, 1.0);

      final focusCam = computeStepCameraFrame(
        step: steps[1],
        board: snap,
        metrics: metrics,
        viewport: const Size(800, 600),
      );
      final overviewCam = computeStepCameraFrame(
        step: steps[4],
        board: snap,
        metrics: metrics,
        viewport: const Size(800, 600),
      );
      expect(focusCam.scale, greaterThan(overviewCam.scale));
      expect(overviewCam.worldCenter, metrics.contentBounds.center);
    });

    testWidgets(
      'Reduced-motion snaps instantly & Pause-to-Source preserves exact state',
      (tester) async {
        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard();
        await store.saveEvidenceBoardSnapshot(snap);
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);

        final openedNodes = <EvidenceNode>[];

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(
              boardId: snap.board.id,
              cameraController: camera,
              onOpenSource: (ctx, node) async {
                openedNodes.add(node);
                // Simulate camera disturbance while subpage is open.
                camera.setTransform(
                  translation: const Offset(-999, -999),
                  scale: 0.4,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter default M3 Manim playback overlay.
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();
        expect(find.byType(EvidencePlaybackOverlay), findsOneWidget);

        final overlayState = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        // Under disableAnimations: true, primitive snaps immediately to 1.0.
        expect(overlayState.engine.reducedMotion, isTrue);
        expect(overlayState.engine.primitiveProgress, 1.0);

        final savedStepBefore = overlayState.engine.currentStepIndex;
        final savedTranslationBefore = camera.translation;
        final savedScaleBefore = camera.scale;

        // Open Pause-to-Source anchored card and click Jump to Source.
        await tester.tap(find.byKey(const ValueKey('playback-pause-source-btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pause-inspect-anchored-card')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('pause-inspect-open-source')));
        await tester.pumpAndSettle();

        expect(openedNodes, hasLength(1));
        expect(openedNodes.first.ref, 'story:obt/main/level_main_01_beg.txt');
        // Exact step & camera transform restored after subpage pop.
        expect(overlayState.engine.currentStepIndex, savedStepBefore);
        expect(camera.translation, savedTranslationBefore);
        expect(camera.scale, closeTo(savedScaleBefore, 0.0001));
      },
    );
  });

  group('Playback Modes (Manual / Auto / Clean) & Step Filmstrip', () {
    testWidgets(
      'Manual 30/40/30 zones, Auto speed cycle, Clean mode, and Filmstrip CRUD',
      (tester) async {
        tester.view.physicalSize = const Size(900, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard();
        await store.saveEvidenceBoardSnapshot(snap);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(boardId: snap.board.id),
          ),
        );
        await tester.pumpAndSettle();

        // Start playback
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();

        final totalSteps = compileAutoFlowSteps(snap).length;
        expect(totalSteps, greaterThanOrEqualTo(3));
        expect(
          find.text('01 / ${totalSteps.toString().padLeft(2, '0')}'),
          findsOneWidget,
        );

        // Manual Right 30% zone advances step; Left 30% zone goes back.
        await tester.tap(find.byKey(const ValueKey('playback-zone-next')));
        await tester.pumpAndSettle();
        expect(
          find.text('02 / ${totalSteps.toString().padLeft(2, '0')}'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('playback-zone-prev')));
        await tester.pumpAndSettle();
        expect(
          find.text('01 / ${totalSteps.toString().padLeft(2, '0')}'),
          findsOneWidget,
        );

        // Switch to Auto-Play mode and cycle speeds: 1x -> 1.5x -> 0.75x -> 1x.
        await tester.tap(find.text('自动播放'));
        await tester.pump();
        expect(find.byKey(const ValueKey('playback-speed-btn')), findsOneWidget);
        expect(find.text('1x'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('playback-speed-btn')));
        await tester.pump();
        expect(find.text('1.5x'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('playback-speed-btn')));
        await tester.pump();
        expect(find.text('0.75x'), findsOneWidget);

        // Pause Auto-Play before opening Step Filmstrip.
        await tester.tap(find.byKey(const ValueKey('playback-play-pause-btn')));
        await tester.pump();

        // Open Step Filmstrip: switch strategy, reorder, add step, reset auto.
        await tester.tap(find.byKey(const ValueKey('playback-filmstrip-toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('playback-step-filmstrip')),
          findsOneWidget,
        );

        // Switch Auto-Flow strategy to Timeline.
        await tester.tap(find.text('泰拉编年'));
        await tester.pumpAndSettle();
        final afterStrategy = await store.loadEvidenceBoard(snap.board.id);
        expect(afterStrategy!.board.autoFlow, EvidenceFlowStrategy.timeline);

        // Reorder step 0 -> step 1 (creates custom steps).
        await tester.tap(find.byKey(const ValueKey('filmstrip-move-down')));
        await tester.pumpAndSettle();
        final afterReorder = await store.loadEvidenceBoard(snap.board.id);
        expect(afterReorder!.steps, isNotEmpty);
        expect(
          find.byKey(const ValueKey('filmstrip-reset-auto')),
          findsOneWidget,
        );

        // Reset back to Auto-Flow.
        await tester.tap(find.byKey(const ValueKey('filmstrip-reset-auto')));
        await tester.pumpAndSettle();
        final afterReset = await store.loadEvidenceBoard(snap.board.id);
        expect(afterReset!.steps, isEmpty);

        // Switch to Clean Presentation mode.
        await tester.tap(find.text('纯净录屏'));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('playback-clean-chrome')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('playback-exit-btn')), findsNothing);

        // Tap center in Clean mode toggles pause overlay; exit Clean mode.
        await tester.tap(find.byKey(const ValueKey('playback-clean-gesture')));
        await tester.pump(const Duration(milliseconds: 350));
        expect(
          find.byKey(const ValueKey('playback-clean-pause-overlay')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('clean-exit-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('playback-exit-btn')), findsOneWidget);

        // Exit playback completely back to canvas docks.
        await tester.tap(find.byKey(const ValueKey('playback-exit-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('dock-play-btn')), findsOneWidget);
      },
    );

    testWidgets(
      'Left 30% Prev navigates even over revealed node and Center Pause-to-Source uses overlay coordinates',
      (tester) async {
        tester.view.physicalSize = const Size(960, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard(boardId: 'eb_zone_regression');
        await store.saveEvidenceBoardSnapshot(snap);
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(
              boardId: snap.board.id,
              cameraController: camera,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter Manual playback mode.
        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();

        final overlayFinder = find.byType(EvidencePlaybackOverlay);
        final overlayState = tester.state<EvidencePlaybackOverlayState>(
          overlayFinder,
        );
        final overlayTopLeft = tester.getTopLeft(overlayFinder);
        final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

        // Advance from step 0 to step 1 so node n1 is previously revealed.
        await tester.tap(find.byKey(const ValueKey('playback-zone-next')));
        await tester.pumpAndSettle();
        expect(overlayState.engine.currentStepIndex, 1);

        // Position camera so previously revealed node n1 sits directly under
        // the center of the Left 30% Prev zone.
        final prevZoneCenter = tester.getCenter(
          find.byKey(const ValueKey('playback-zone-prev')),
        );
        final prevOverlayLocal = prevZoneCenter - overlayTopLeft;
        final n1World = metrics.centerOf(
          HexCoord(snap.nodes.first.hexQ, snap.nodes.first.hexR),
        );
        camera.setTransform(
          translation: prevOverlayLocal - n1World,
          scale: 1.0,
        );
        await tester.pump();
        expect(camera.worldToScreen(n1World), prevOverlayLocal);

        // Tapping Left 30% Prev directly over n1 must step back to step 0
        // (never hijacked by Pause-to-Source card).
        await tester.tapAt(prevZoneCenter);
        await tester.pumpAndSettle();
        expect(overlayState.engine.currentStepIndex, 0);
        expect(
          find.byKey(const ValueKey('pause-inspect-anchored-card')),
          findsNothing,
        );

        // Now place active visible node n1 squarely inside the Center 40% zone.
        final centerZoneRect = tester.getRect(
          find.byKey(const ValueKey('playback-zone-center')),
        );
        final centerTapGlobal = centerZoneRect.center;
        final centerOverlayLocal = centerTapGlobal - overlayTopLeft;
        camera.setTransform(
          translation: centerOverlayLocal - n1World,
          scale: 1.0,
        );
        await tester.pump();
        expect(camera.worldToScreen(n1World), centerOverlayLocal);

        // Tapping n1 in the Center 40% zone while paused in Manual mode must
        // map globalPosition -> overlay-local coordinates accurately and open
        // the Pause-to-Source inspection card for n1.
        await tester.tapAt(centerTapGlobal);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pause-inspect-anchored-card')),
          findsOneWidget,
        );
        expect(find.text(snap.nodes.first.title), findsWidgets);
      },
    );
  });

  group('All 6 App Ecosystem Integrations & Save to Materials', () {
    testWidgets(
      'SupplementalMaterialsView displays live Evidence Boards entry card and opens Hub',
      (tester) async {
        final store = MemoryUserStore();
        await store.saveEvidenceBoardSnapshot(_buildPlaybackBoard());

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: const Scaffold(body: SupplementalMaterialsView()),
          ),
        );
        await tester.pumpAndSettle();

        final card = find.byKey(const ValueKey('materials-evidence-boards-card'));
        expect(card, findsOneWidget);
        expect(find.text('1 块证据板 · 4 个节点'), findsOneWidget);

        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byType(EvidenceBoardsPage), findsOneWidget);
      },
    );

    testWidgets(
      'BookmarksPage Generate Evidence Board button creates and opens board',
      (tester) async {
        final store = MemoryUserStore();
        await store.saveBookmark(
          item: LibraryRef.story('obt/main/level_main_01_beg.txt'),
          title: '主线第一章',
          lineIndex: 4,
          endLineIndex: 6,
          snippet: '现场遗留了未熄灭的信号灯。',
          quote: '现场遗留了未熄灭的信号灯。',
          speaker: '记录者',
          note: '重要线索',
          collectionId: 'main_1',
          collectionTitle: '主线一章',
        );

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: const BookmarksPage(),
          ),
        );
        await tester.pumpAndSettle();

        final genBtn = find.byKey(const ValueKey('bookmarks-to-board'));
        expect(genBtn, findsOneWidget);
        await tester.tap(genBtn);
        await tester.pumpAndSettle();

        expect(find.byType(EvidenceBoardPage), findsOneWidget);
        final boards = await store.listEvidenceBoards();
        expect(boards, hasLength(1));
        expect(boards.first.nodeCount, 1);
      },
    );

    testWidgets(
      'QuoteSelection pin action & showPinToEvidenceBoardSheet drop node into Unplaced Tray',
      (tester) async {
        final store = MemoryUserStore();
        final existing = _buildPlaybackBoard(boardId: 'eb_pin_target');
        await store.saveEvidenceBoardSnapshot(existing);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => QuoteSelection(
                  count: 2,
                  textAt: (i) => i == 0 ? '第一行台词正文' : '第二行台词正文',
                  onSave: (_, __, ___) async => true,
                  onPinToBoard: (start, end) async {
                    final draft = EvidenceNode(
                      id: generateEvidenceId('en'),
                      boardId: '',
                      kind: EvidenceNodeKind.quote,
                      title: '测试剧情章',
                      snippet: '第一行台词正文',
                      ref: 'story:obt/main/level_main_01_beg.txt',
                      lineStart: start,
                      lineEnd: end,
                      isPlaced: false,
                      createdAt: DateTime(2026, 12, 26),
                    );
                    await showPinToEvidenceBoardSheet(
                      context,
                      ref,
                      draftNode: draft,
                    );
                  },
                  child: ListView(
                    children: const [
                      QuoteRow(
                        index: 0,
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('第一行台词正文'),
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

        // Trigger selection via state API (matching reader long-press flow).
        final rowCtx = tester.element(find.text('第一行台词正文'));
        final qs = tester.state<QuoteSelectionState>(find.byType(QuoteSelection));
        qs.select(0, rowCtx);
        await tester.pumpAndSettle();

        final pinBtn = find.byKey(const ValueKey('line-action-pin-board'));
        expect(pinBtn, findsOneWidget);
        await tester.tap(pinBtn);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('pin-board-option-eb_pin_target')),
        );
        await tester.pumpAndSettle();

        final reloaded = await store.loadEvidenceBoard('eb_pin_target');
        expect(reloaded!.unplacedNodes, hasLength(1));
        expect(reloaded.unplacedNodes.first.snippet, '第一行台词正文');
      },
    );

    testWidgets(
      'TimelineEvent pin preserves Terra year, parallel flag, and record:timeline ref',
      (tester) async {
        final store = MemoryUserStore();
        final board = _buildPlaybackBoard(boardId: 'eb_timeline_pin');
        await store.saveEvidenceBoardSnapshot(board);

        const event = TimelineEvent(
          id: 'timeline/ev_parallel_1099',
          sort: 42,
          era: '泰拉历',
          heading: '1099年',
          yearFrom: 1099,
          yearTo: 1100,
          timeLabel: '1099年',
          content: '某平行分支事件记录。',
          parallel: true,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => Center(
                  child: GestureDetector(
                    key: const ValueKey('trigger-timeline-pin'),
                    onTap: () => showPinToEvidenceBoardSheet(
                      context,
                      ref,
                      draftNode: EvidenceNode(
                        id: generateEvidenceId('en'),
                        boardId: '',
                        kind: EvidenceNodeKind.timeline,
                        title: event.where,
                        snippet: event.content,
                        ref: 'record:${event.id}',
                        timelineEventId: event.id,
                        yearFrom: event.yearFrom,
                        yearTo: event.yearTo,
                        isParallel: event.parallel,
                        isPlaced: false,
                        createdAt: DateTime(2026, 12, 26),
                      ),
                    ),
                    child: const Text('PIN'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('trigger-timeline-pin')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('pin-board-option-eb_timeline_pin')),
        );
        await tester.pumpAndSettle();

        final reloaded = await store.loadEvidenceBoard('eb_timeline_pin');
        final pinned = reloaded!.unplacedNodes.single;
        expect(pinned.kind, EvidenceNodeKind.timeline);
        expect(pinned.yearFrom, 1099);
        expect(pinned.yearTo, 1100);
        expect(pinned.isParallel, isTrue);
        expect(pinned.ref, 'record:timeline/ev_parallel_1099');
      },
    );

    testWidgets(
      'ChatBubble 0-token Convert, askAiForEvidenceNodes, and Paste-Back round-trip',
      (tester) async {
        final store = MemoryUserStore();
        final sourceBoard = _buildPlaybackBoard(boardId: 'eb_ai_loop');
        await store.saveEvidenceBoardSnapshot(sourceBoard);

        const validApi = LLMConfig(
          chatBaseUrl: 'https://example.com/v1',
          chatApiKey: 'sk-test',
          chatModel: 'test-model',
        );

        final storyMsg = ChatMessage(
          id: 'msg_story_1',
          role: MessageRole.assistant,
          content: '${formatStoryAnswerEnvelope(StoryAnswerStatus.answered)}\n'
              '[FACT_CHECK_VERDICT:supported]\n'
              '## 查证结论\n\n'
              '原文记录证实了零时波动与旧装置重置有关。'
              '[story:obt/main/level_main_02_beg.txt:5-7]\n',
          timestamp: DateTime(2026, 12, 26),
        );

        late WidgetRef capturedRef;
        late BuildContext capturedCtx;

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            extraOverrides: [
              initialApiConfigProvider.overrideWithValue(validApi),
            ],
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  capturedRef = ref;
                  capturedCtx = context;
                  return SingleChildScrollView(
                    child: ChatBubble(message: storyMsg),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. 0-token "转为证据板" button is visible on completed storyAnswer
        expect(find.byKey(const ValueKey('answer-to-board')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('answer-paste-back-board')),
          findsNothing,
        );

        // 2. Launch reverse AI verification from hypothesis node 'n3'.
        await askAiForEvidenceNodes(
          capturedCtx,
          capturedRef,
          sourceBoard,
          {'n3'},
          null,
        );
        await tester.pumpAndSettle();

        expect(capturedRef.read(mainTabRequestProvider), 1);
        expect(capturedRef.read(askDraftRequestProvider)?.text, contains('待证假说'));
        expect(
          capturedRef.read(evidenceReturnTargetProvider)?.boardId,
          'eb_ai_loop',
        );

        // 3. Now "回贴到原证据板" button appears on the ChatBubble!
        final pasteBtn = find.byKey(const ValueKey('answer-paste-back-board'));
        expect(pasteBtn, findsOneWidget);

        await tester.tap(pasteBtn);
        await tester.pumpAndSettle();

        // Return target cleared, new cited evidence appended, hypothesis 'n3'
        // upgraded to verified conclusion, and navigated to EvidenceBoardPage.
        expect(capturedRef.read(evidenceReturnTargetProvider), isNull);
        expect(find.byType(EvidenceBoardPage), findsOneWidget);

        final updated = await store.loadEvidenceBoard('eb_ai_loop');
        expect(updated!.nodes.length, greaterThan(sourceBoard.nodes.length));
        final upgraded = updated.nodeById('n3')!;
        expect(upgraded.verdict, EvidenceVerdict.verified);
        expect(upgraded.kind, EvidenceNodeKind.conclusion);
      },
    );

    testWidgets(
      'saveEvidenceMarkdownToMaterials persists Markdown into UserDataStore',
      (tester) async {
        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard();
        await store.saveEvidenceBoardSnapshot(snap);
        final md = exportBoardToMarkdown(snap);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => GestureDetector(
                  key: const ValueKey('save-md-trigger'),
                  onTap: () => saveEvidenceMarkdownToMaterials(
                    context,
                    ref,
                    snap,
                    md,
                  ),
                  child: const Text('SAVE'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('save-md-trigger')));
        await tester.pumpAndSettle();

        final materials = await store.materials();
        expect(materials, hasLength(1));
        expect(materials.first.title, snap.board.title);
        expect(materials.first.body, contains(snap.nodes.first.title));
      },
    );
  });

  group('EN & ZH Localization', () {
    testWidgets(
      'EvidenceBoardsPage and EvidenceBoardPage render cleanly in both EN and ZH',
      (tester) async {
        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard(boardId: 'eb_l10n');
        await store.saveEvidenceBoardSnapshot(snap);

        // English locale
        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            locale: const Locale('en'),
            home: const EvidenceBoardsPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Evidence Boards'), findsOneWidget);
        expect(find.text('4 nodes'), findsOneWidget);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            locale: const Locale('en'),
            home: EvidenceBoardPage(boardId: snap.board.id),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Canvas'), findsOneWidget);
        expect(find.text('Outline'), findsOneWidget);
        expect(find.text('Timeline'), findsOneWidget);
        expect(find.text('Play'), findsOneWidget);

        // Chinese locale
        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            locale: const Locale('zh'),
            home: const EvidenceBoardsPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('证据板'), findsWidgets);
        expect(find.text('4 节点'), findsOneWidget);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            locale: const Locale('zh'),
            home: EvidenceBoardPage(boardId: snap.board.id),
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

  group('Final Fix Pass Regressions', () {
    test(
      'computeStepCameraFrame frames Overview pull-back and live bounding boxes for compileAutoFlowSteps output',
      () {
        final now = DateTime(2026, 12, 26, 12);
        const boardId = 'eb_spread_cam';
        final nodes = [
          EvidenceNode(
            id: 's_a',
            boardId: boardId,
            kind: EvidenceNodeKind.quote,
            title: '左端证据',
            ref: 'story:obt/main/a.txt',
            hexQ: 0,
            hexR: 0,
            createdAt: now,
          ),
          EvidenceNode(
            id: 's_b',
            boardId: boardId,
            kind: EvidenceNodeKind.quote,
            title: '右端证据',
            ref: 'story:obt/main/b.txt',
            hexQ: 6,
            hexR: 0,
            createdAt: now.add(const Duration(seconds: 1)),
          ),
          EvidenceNode(
            id: 's_c',
            boardId: boardId,
            kind: EvidenceNodeKind.conclusion,
            title: '底部结论',
            hexQ: 3,
            hexR: 6,
            verdict: EvidenceVerdict.verified,
            createdAt: now.add(const Duration(seconds: 2)),
          ),
        ];
        final edges = [
          EvidenceEdge(
            id: 'e_ac',
            boardId: boardId,
            fromNodeId: 's_a',
            toNodeId: 's_c',
            kind: EvidenceEdgeKind.supports,
            isGrounded: true,
            createdAt: now,
          ),
          EvidenceEdge(
            id: 'e_bc',
            boardId: boardId,
            fromNodeId: 's_b',
            toNodeId: 's_c',
            kind: EvidenceEdgeKind.supports,
            isGrounded: true,
            createdAt: now,
          ),
        ];
        final spread = EvidenceBoardSnapshot(
          board: EvidenceBoard(
            id: boardId,
            title: '大跨度证据板',
            createdAt: now,
            updatedAt: now,
          ),
          nodes: nodes,
          edges: edges,
        );

        final steps = compileAutoFlowSteps(spread);
        final metrics = EvidenceWorldMetrics.fromSnapshot(spread);
        const viewport = Size(800, 600);

        // First batch contains both root nodes [s_a, s_b] with non-null cameraTargetQ/R.
        final batchStep = steps.first;
        expect(batchStep.targetNodeIds, containsAll(['s_a', 's_b']));
        expect(batchStep.cameraTargetQ, isNotNull);
        expect(batchStep.cameraScale, isNull);

        // Final step is Overview with non-null cameraTargetQ/R and null cameraScale.
        final overviewStep = steps.last;
        expect(overviewStep.action, EvidenceStepAction.overview);
        expect(overviewStep.cameraTargetQ, isNotNull);
        expect(overviewStep.cameraScale, isNull);

        final overviewFrame = computeStepCameraFrame(
          step: overviewStep,
          board: spread,
          metrics: metrics,
          viewport: viewport,
        );
        expect(overviewFrame.worldCenter, metrics.contentBounds.center);
        expect(overviewFrame.scale, lessThan(1.0));

        final batchFrame = computeStepCameraFrame(
          step: batchStep,
          board: spread,
          metrics: metrics,
          viewport: viewport,
        );
        final expectedMid = Offset(
          (metrics.centerOf(const HexCoord(0, 0)).dx +
                  metrics.centerOf(const HexCoord(6, 0)).dx) /
              2,
          (metrics.centerOf(const HexCoord(0, 0)).dy +
                  metrics.centerOf(const HexCoord(6, 0)).dy) /
              2,
        );
        expect(batchFrame.worldCenter.dx, closeTo(expectedMid.dx, 0.5));
        expect(batchFrame.worldCenter.dy, closeTo(expectedMid.dy, 0.5));
        expect(batchFrame.scale, lessThan(1.0));

        // Moving nodes after compiling steps tracks live coordinates instead of stale cameraTargetQ/R.
        final moved = spread.copyWith(
          nodes: [
            nodes[0].copyWith(hexQ: 10, hexR: 4),
            nodes[1].copyWith(hexQ: 12, hexR: 4),
            nodes[2],
          ],
        );
        final movedMetrics = EvidenceWorldMetrics.fromSnapshot(moved);
        final movedBatchFrame = computeStepCameraFrame(
          step: batchStep,
          board: moved,
          metrics: movedMetrics,
          viewport: viewport,
        );
        final staleCenter = movedMetrics.centerOf(
          HexCoord(batchStep.cameraTargetQ!.round(), batchStep.cameraTargetR!.round()),
        );
        expect(
          (movedBatchFrame.worldCenter - staleCenter).distance,
          greaterThan(400.0),
        );

        // Explicit custom cameraScale override still takes precedence when authored.
        final customOverride = batchStep.copyWith(
          cameraTargetQ: 1.0,
          cameraTargetR: 1.0,
          cameraScale: 1.5,
        );
        final overrideFrame = computeStepCameraFrame(
          step: customOverride,
          board: spread,
          metrics: metrics,
          viewport: viewport,
        );
        expect(overrideFrame.scale, closeTo(1.5, 0.001));
        expect(
          overrideFrame.worldCenter,
          metrics.centerOf(const HexCoord(1, 1)),
        );
      },
    );

    testWidgets(
      'Manual -> Clean, Auto dwelling -> Clean, and initialMode: auto all auto-advance without stalling',
      (tester) async {
        tester.view.physicalSize = const Size(960, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard(boardId: 'eb_clean_advance');
        await store.saveEvidenceBoardSnapshot(snap);

        // 1. Manual -> Clean auto-advances
        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(boardId: snap.board.id),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();

        var overlayState = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        expect(overlayState.engine.mode, EvidencePlaybackMode.manual);
        expect(overlayState.engine.currentStepIndex, 0);

        await tester.tap(find.text('纯净录屏'));
        await tester.pump();
        expect(overlayState.engine.mode, EvidencePlaybackMode.clean);
        expect(overlayState.engine.isPlaying, isTrue);

        // Advance past step 0 dwell duration; step index must advance.
        await tester.pump(const Duration(seconds: 6));
        expect(overlayState.engine.currentStepIndex, greaterThanOrEqualTo(1));

        // 2. Auto (while dwelling at controller.value == 1.0) -> Clean auto-advances
        overlayState.engine.goToStep(0, animateCamera: false, playPrimitive: false);
        overlayState.engine.setMode(EvidencePlaybackMode.auto);
        await tester.pump();
        expect(overlayState.engine.primitiveProgress, 1.0);
        expect(overlayState.engine.isPlaying, isTrue);

        overlayState.engine.setMode(EvidencePlaybackMode.clean);
        await tester.pump();
        expect(overlayState.engine.isPlaying, isTrue);
        await tester.pump(const Duration(seconds: 6));
        expect(overlayState.engine.currentStepIndex, greaterThanOrEqualTo(1));

        // 3. Launching EvidencePlaybackOverlay directly with initialMode: auto auto-advances
        final camera = HexGraphCameraController();
        addTearDown(camera.dispose);
        final metrics = EvidenceWorldMetrics.fromSnapshot(snap);
        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: Scaffold(
              body: EvidencePlaybackOverlay(
                boardState: EvidenceBoardState(snapshot: snap),
                camera: camera,
                metrics: metrics,
                initialMode: EvidencePlaybackMode.auto,
                onExitPlayback: () {},
                onVisualStateChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        overlayState = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        expect(overlayState.engine.mode, EvidencePlaybackMode.auto);
        expect(overlayState.engine.isPlaying, isTrue);
        expect(overlayState.engine.currentStepIndex, 0);

        await tester.pump(const Duration(seconds: 6));
        expect(overlayState.engine.currentStepIndex, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'showEvidenceShareSheet displays Saved to My Materials toast on outer mounted page context after sheet pops',
      (tester) async {
        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard(boardId: 'eb_share_toast');
        await store.saveEvidenceBoardSnapshot(snap);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: Scaffold(
              body: Consumer(
                builder: (pageCtx, ref, _) => Center(
                  child: GestureDetector(
                    key: const ValueKey('open-share-sheet-btn'),
                    onTap: () => showEvidenceShareSheet(
                      pageCtx,
                      snapshot: snap,
                      onSaveMarkdownToMaterials: (ctx, s, md) async {
                        // Delay past sheet close animation so popped sheet context
                        // would be unmounted if shadowed.
                        await Future<void>.delayed(
                          const Duration(milliseconds: 350),
                        );
                        if (!ctx.mounted) return;
                        await saveEvidenceMarkdownToMaterials(ctx, ref, s, md);
                      },
                    ),
                    child: const Text('OPEN SHARE'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('open-share-sheet-btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('share-save-to-materials')));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final materials = await store.materials();
        expect(materials, hasLength(1));
        expect(find.text('已保存结构化大纲到“我的资料”'), findsOneWidget);

        // Drain toast timer cleanly.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Step Filmstrip reorder and add step immediately target the moved/added step in engine',
      (tester) async {
        tester.view.physicalSize = const Size(960, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = MemoryUserStore();
        final snap = _buildPlaybackBoard(boardId: 'eb_filmstrip_sync');
        await store.saveEvidenceBoardSnapshot(snap);

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            disableAnimations: true,
            home: EvidenceBoardPage(boardId: snap.board.id),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
        await tester.pumpAndSettle();

        final overlayState = tester.state<EvidencePlaybackOverlayState>(
          find.byType(EvidencePlaybackOverlay),
        );
        final originalStep0Id = overlayState.engine.steps[0].id;
        final initialCount = overlayState.engine.stepCount;

        // Open Step Filmstrip
        await tester.tap(find.byKey(const ValueKey('playback-filmstrip-toggle')));
        await tester.pumpAndSettle();

        // Move step 0 -> step 1: engine must immediately select moved step at index 1.
        await tester.tap(find.byKey(const ValueKey('filmstrip-move-down')));
        await tester.pump();
        expect(overlayState.engine.currentStepIndex, 1);
        expect(overlayState.engine.currentStep?.id, originalStep0Id);
        await tester.pumpAndSettle();

        // Add a new step: engine must immediately include and target the new step.
        await tester.tap(find.byKey(const ValueKey('filmstrip-add-step')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('step-editor-save')));
        await tester.pump();
        expect(overlayState.engine.stepCount, initialCount + 1);
        expect(overlayState.engine.currentStepIndex, initialCount);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'openEvidenceNodeSource awaits MaterialReaderPage route pop before resolving',
      (tester) async {
        final store = MemoryUserStore();
        final matNode = EvidenceNode(
          id: 'n_mat',
          boardId: 'eb_mat',
          kind: EvidenceNodeKind.quote,
          title: '引用资料',
          ref: 'material:personal/doc_1@v1:0-1',
          lineStart: 0,
          lineEnd: 1,
          createdAt: DateTime(2026, 12, 26),
        );

        var completed = false;
        late BuildContext capturedCtx;
        late WidgetRef capturedRef;

        await tester.pumpWidget(
          _wrapTestApp(
            store: store,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  capturedCtx = context;
                  capturedRef = ref;
                  return const Center(child: Text('HOST'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final future = openEvidenceNodeSource(
          capturedCtx,
          capturedRef,
          matNode,
        ).then((_) => completed = true);

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(MaterialReaderPage), findsOneWidget);
        expect(completed, isFalse);

        Navigator.of(capturedCtx).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await future;
        expect(completed, isTrue);
      },
    );
  });
}
