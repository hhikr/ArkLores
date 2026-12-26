import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_importers.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/features/evidence_board/evidence_board_page.dart';
import 'package:arklores/features/evidence_board/evidence_boards_page.dart';
import 'package:arklores/features/evidence_board/evidence_node_card.dart';
import 'package:arklores/features/evidence_board/evidence_painters.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/shared/l10n/l10n.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:arklores/shared/theme/ark_theme_tokens.dart';
import 'package:arklores/shared/theme/endfield_theme_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';

Widget _wrapApp({
  required MemoryUserStore store,
  required Widget home,
  bool dark = false,
}) {
  return ProviderScope(
    key: ValueKey('scope-${dark ? 'dark' : 'light'}-${identityHashCode(store)}'),
    overrides: [
      userDataStoreProvider.overrideWith((ref) async => store),
      themeProvider.overrideWith(
        (ref) => ThemeNotifier(
          dark ? ArkThemeTokens() : EndfieldThemeTokens(),
          choice: dark ? AppTheme.ark : AppTheme.endfield,
        ),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

EvidenceBoardSnapshot _buildRichBoard({
  String boardId = 'eb_test_rich',
  bool includeUnplaced = false,
  bool includeTemporalConflict = false,
}) {
  final now = DateTime(2026, 12, 25, 10);
  final clusterA = EvidenceCluster(
    id: 'ec_a',
    boardId: boardId,
    title: '主线档案组',
    subtitle: 'PRIMARY SECTOR',
    patternIndex: 0,
    hexQ: 0,
    hexR: 0,
    updatedAt: now,
  );
  final clusterB = EvidenceCluster(
    id: 'ec_b',
    boardId: boardId,
    title: '对照支线组',
    subtitle: 'AUDIT SECTOR',
    patternIndex: 2,
    hexQ: 2,
    hexR: 0,
    updatedAt: now,
  );

  final nQuote = EvidenceNode(
    id: 'en_quote',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.quote,
    title: '关键台词摘录',
    subtitle: 'MAIN 14-01',
    speaker: '记录者',
    snippet: '原石回路的读数在当晚出现了异常抬升。',
    ref: 'story:obt/main/level_main_01_beg.txt',
    lineStart: 12,
    lineEnd: 15,
    yearFrom: includeTemporalConflict ? 1099 : 1094,
    yearTo: includeTemporalConflict ? 1099 : 1094,
    hexQ: 0,
    hexR: 0,
    createdAt: now,
  );
  final nChar = EvidenceNode(
    id: 'en_char',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.character,
    title: '行动干员甲',
    subtitle: 'OPERATOR ALPHA',
    body: '负责外勤采样与现场核验。',
    hexQ: 0,
    hexR: 2,
    createdAt: now.add(const Duration(seconds: 1)),
  );
  final nCg = EvidenceNode(
    id: 'en_cg',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.cg,
    title: '观测站外景',
    subtitle: 'SCENE 01',
    artCategory: 'background',
    hexQ: -2,
    hexR: 1,
    createdAt: now.add(const Duration(seconds: 2)),
  );
  final nTimeline = EvidenceNode(
    id: 'en_time',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.timeline,
    title: '早期观测事件',
    subtitle: 'ERA MARKER',
    yearFrom: 1095,
    yearTo: 1096,
    isParallel: true,
    hexQ: 2,
    hexR: -1,
    createdAt: now.add(const Duration(seconds: 3)),
  );
  final nHyp = EvidenceNode(
    id: 'en_hyp',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.hypothesis,
    title: '待证实回路假说',
    subtitle: 'HYPOTHESIS',
    body: '是否与同一处地下遗迹相连。',
    verdict: EvidenceVerdict.unverified,
    requiredClues: 2,
    hexQ: 2,
    hexR: 1,
    createdAt: now.add(const Duration(seconds: 4)),
  );
  final nConc = EvidenceNode(
    id: 'en_conc',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.conclusion,
    title: '阶段性互证结论',
    subtitle: 'VERDICT',
    body: '两处记录在时间线上存在先后因果。',
    verdict: EvidenceVerdict.verified,
    hexQ: 4,
    hexR: 0,
    createdAt: now.add(const Duration(seconds: 5)),
  );

  final unplaced = EvidenceNode(
    id: 'en_unplaced',
    boardId: boardId,
    kind: EvidenceNodeKind.quote,
    title: '待布证新摘录',
    snippet: '刚从阅读器钉选的新台词。',
    ref: 'story:obt/main/level_main_02_beg.txt',
    isPlaced: false,
    createdAt: now.add(const Duration(seconds: 6)),
  );

  final edges = <EvidenceEdge>[
    EvidenceEdge(
      id: 'ee_1',
      boardId: boardId,
      fromNodeId: nQuote.id,
      toNodeId: nConc.id,
      kind: EvidenceEdgeKind.supports,
      isGrounded: true,
      createdAt: now,
    ),
    if (includeTemporalConflict)
      EvidenceEdge(
        id: 'ee_conflict',
        boardId: boardId,
        fromNodeId: nQuote.id,
        toNodeId: nTimeline.id,
        kind: EvidenceEdgeKind.timeline,
        createdAt: now,
      ),
  ];

  return EvidenceBoardSnapshot(
    board: EvidenceBoard(
      id: boardId,
      title: '测试考据工作台',
      subtitle: 'TEST WORKBENCH',
      createdAt: now,
      updatedAt: now,
    ),
    clusters: [clusterA, clusterB],
    nodes: [
      nQuote,
      nChar,
      nCg,
      nTimeline,
      nHyp,
      nConc,
      if (includeUnplaced) unplaced,
    ],
    edges: edges,
  );
}

void main() {
  testWidgets(
      'EvidenceBoardsPage Hub creates board from starter template and imports .arkboard.json',
      (tester) async {
    tester.view.physicalSize = const Size(820, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    await tester.pumpWidget(_wrapApp(store: store, home: const EvidenceBoardsPage()));
    await tester.pumpAndSettle();

    // Empty state displays all 4 generic starter templates
    expect(find.text('空白考据板'), findsOneWidget);
    expect(find.text('多源互证骨架'), findsOneWidget);
    expect(find.text('时间线冲突排查'), findsOneWidget);
    expect(find.text('人物与档案比对'), findsOneWidget);

    // Create a board using the corroboration template
    await tester.tap(find.byKey(const ValueKey('hub-template-corroboration')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('create-board-title-input')),
      '多源互证演练板',
    );
    await tester.tap(find.byKey(const ValueKey('create-board-confirm')));
    await tester.pumpAndSettle();

    // Navigated into the newly created EvidenceBoardPage
    expect(find.text('多源互证演练板'), findsOneWidget);

    // Pop back to Hub and verify real tabular counts
    await tester.tap(find.byKey(const ValueKey('board-back-btn')));
    await tester.pumpAndSettle();

    expect(find.text('多源互证演练板'), findsOneWidget);
    expect(find.text('4 节点'), findsOneWidget);
    expect(find.text('3 连线'), findsOneWidget);

    // Import a .arkboard.json package from Hub
    final exported = exportBoardToArkboardJson(
      buildStarterTemplate('identity_compare', title: '导入身份对照板'),
    );
    await tester.tap(find.byKey(const ValueKey('hub-import-btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('import-arkboard-input')),
      exported,
    );
    await tester.tap(find.byKey(const ValueKey('import-arkboard-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('导入身份对照板'), findsOneWidget);
  });

  testWidgets(
      'EvidenceBoardPage renders all 6 node archetypes cleanly in BOTH Light and Dark themes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    for (final dark in const [false, true]) {
      final store = MemoryUserStore();
      final snap = _buildRichBoard(boardId: dark ? 'eb_dark' : 'eb_light');
      await store.saveEvidenceBoardSnapshot(snap);

      final camera = HexGraphCameraController();
      addTearDown(camera.dispose);

      await tester.pumpWidget(
        _wrapApp(
          store: store,
          dark: dark,
          home: EvidenceBoardPage(
            boardId: snap.board.id,
            cameraController: camera,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Frame at LOD 1 (scale 0.85) centered on board content so all 6 archetypes render
      final metrics = EvidenceWorldMetrics.fromSnapshot(snap);
      camera.jumpTo(
        metrics.contentBounds.center,
        const Size(1280, 900),
        scale: 0.85,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('node-card-en_quote')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-card-en_char')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-card-en_cg')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-card-en_time')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-card-en_hyp')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-card-en_conc')), findsOneWidget);
      expect(find.text('???'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('LOD 0/1/2 scale transitions unmount cards at <0.55 and expand at >=1.35',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(boardId: 'eb_lod');
    await store.saveEvidenceBoardSnapshot(snap);
    final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);

    await tester.pumpWidget(
      _wrapApp(
        store: store,
        home: EvidenceBoardPage(
          boardId: snap.board.id,
          cameraController: camera,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // LOD 0 (< 0.55): individual EvidenceNodeCard widgets completely unmounted;
    // Cluster nameplates remain rendered.
    camera.jumpTo(
      metrics.contentBounds.center,
      const Size(1200, 900),
      scale: 0.42,
    );
    await tester.pumpAndSettle();
    expect(find.byType(EvidenceNodeCard), findsNothing);
    expect(find.byType(EvidenceClusterNameplateCard), findsWidgets);

    // LOD 1 (0.55..1.35): cards mounted with lod == 1
    camera.jumpTo(
      metrics.contentBounds.center,
      const Size(1200, 900),
      scale: 0.95,
    );
    await tester.pumpAndSettle();
    final lod1Cards =
        tester.widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard));
    expect(lod1Cards, isNotEmpty);
    expect(lod1Cards.every((c) => c.lod == 1), isTrue);

    // LOD 2 (>= 1.35): cards expanded with lod == 2 & inline quick actions
    camera.jumpTo(
      metrics.contentBounds.center,
      const Size(1200, 900),
      scale: 1.50,
    );
    await tester.pumpAndSettle();
    final lod2Cards =
        tester.widgetList<EvidenceNodeCard>(find.byType(EvidenceNodeCard));
    expect(lod2Cards, isNotEmpty);
    expect(lod2Cards.every((c) => c.lod == 2), isTrue);
    expect(find.text('回原文'), findsWidgets);
  });

  testWidgets('Two-Tap Linking flow creates an edge and supports Undo/Redo',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(boardId: 'eb_link');
    await store.saveEvidenceBoardSnapshot(snap);
    final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);

    await tester.pumpWidget(
      _wrapApp(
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

    // 1. Tap Node A (en_quote)
    await tester.tap(find.byKey(const ValueKey('node-card-en_quote')));
    await tester.pumpAndSettle();

    // 2. Tap Link button in contextual dock (automatically closes right drawer)
    await tester.tap(find.byKey(const ValueKey('node-dock-link')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('board-link-banner')), findsOneWidget);

    // 3. Tap Target Node B (en_hyp)
    await tester.tap(find.byKey(const ValueKey('node-card-en_hyp')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('board-link-relation-picker')),
      findsOneWidget,
    );

    // 4. Pick relation kind 'supports'
    await tester.tap(find.byKey(const ValueKey('link-kind-supports')));
    await tester.pumpAndSettle();

    var persisted = await store.loadEvidenceBoard(snap.board.id);
    expect(persisted!.edges.length, 2);

    // Clear selection & wait for confirmation toast to dismiss before tapping Undo
    await tester.tap(find.byTooltip('取消选中'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // 5. Undo reverts the new edge
    await tester.tap(find.byKey(const ValueKey('dock-undo')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    persisted = await store.loadEvidenceBoard(snap.board.id);
    expect(persisted!.edges.length, 1);

    // 6. Redo restores the edge
    await tester.tap(find.byKey(const ValueKey('dock-redo')));
    await tester.pumpAndSettle();
    persisted = await store.loadEvidenceBoard(snap.board.id);
    expect(persisted!.edges.length, 2);
  });

  testWidgets('Unplaced Evidence Tray deploys waiting clues onto the hex grid',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(boardId: 'eb_tray', includeUnplaced: true);
    await store.saveEvidenceBoardSnapshot(snap);

    await tester.pumpWidget(
      _wrapApp(
        store: store,
        home: EvidenceBoardPage(boardId: snap.board.id),
      ),
    );
    await tester.pumpAndSettle();

    // Unplaced count badge '1' is shown on the tray button
    final trayBtn = find.byKey(const ValueKey('dock-unplaced-tray'));
    expect(trayBtn, findsOneWidget);
    await tester.tap(trayBtn);
    await tester.pumpAndSettle();

    expect(find.text('待布证新摘录'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tray-auto-place-all')));
    await tester.pumpAndSettle();

    final persisted = await store.loadEvidenceBoard(snap.board.id);
    expect(persisted!.unplacedNodes, isEmpty);
    expect(persisted.placedNodes.length, 7);
  });

  testWidgets(
      'Tri-View switches Canvas <-> Outline <-> Timeline with Contradiction Sentinel',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(
      boardId: 'eb_triview',
      includeTemporalConflict: true,
    );
    await store.saveEvidenceBoardSnapshot(snap);

    await tester.pumpWidget(
      _wrapApp(
        store: store,
        home: EvidenceBoardPage(boardId: snap.board.id),
      ),
    );
    await tester.pumpAndSettle();

    final triSwitch = find.byKey(const ValueKey('board-triview-switch'));

    // Switch to Outline view
    await tester.tap(
      find.descendant(of: triSwitch, matching: find.text('大纲')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-outline-list')), findsOneWidget);
    expect(find.text('主线档案组'), findsOneWidget);
    expect(find.text('关键台词摘录'), findsOneWidget);

    // Switch to Timeline view -> shows Contradiction Sentinel & PRTS disclaimer
    await tester.tap(
      find.descendant(of: triSwitch, matching: find.text('年表')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-timeline-list')), findsOneWidget);
    expect(find.text('时间倒置'), findsOneWidget);
    expect(find.textContaining(terraTimelineDisclaimer), findsWidgets);
    expect(find.text('平行世界'), findsWidgets);

    // Switch back to Canvas
    await tester.tap(
      find.descendant(of: triSwitch, matching: find.text('画布')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-timeline-list')), findsNothing);
  });

  testWidgets('Multi-Facet Filter, Spotlight dimming, and Hex Tidy work cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(
      boardId: 'eb_filter',
      includeTemporalConflict: true,
    );
    await store.saveEvidenceBoardSnapshot(snap);
    final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);

    await tester.pumpWidget(
      _wrapApp(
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

    // Open Multi-Facet Search & toggle '仅看冲突'
    await tester.tap(find.byKey(const ValueKey('board-search-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-conflicts-only')));
    await tester.pumpAndSettle();

    final quoteCard = tester.widget<EvidenceNodeCard>(
      find.byKey(const ValueKey('node-card-en_quote')),
    );
    final charCard = tester.widget<EvidenceNodeCard>(
      find.byKey(const ValueKey('node-card-en_char')),
    );
    expect(quoteCard.dimmed, isFalse);
    expect(charCard.dimmed, isTrue);

    // Clear filter and close search
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关闭搜索栏'));
    await tester.pumpAndSettle();

    // Activate Subgraph Spotlight on en_quote
    await tester.tap(find.byKey(const ValueKey('node-card-en_quote')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-dock-spotlight')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('board-spotlight-banner')), findsOneWidget);

    final unlinkedChar = tester.widget<EvidenceNodeCard>(
      find.byKey(const ValueKey('node-card-en_char')),
    );
    expect(unlinkedChar.dimmed, isTrue);

    // Close selection & run Hex Tidy (Causal Flow)
    await tester.tap(find.byTooltip('取消选中'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dock-hex-tidy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tidy-causal-flow')));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Verify Undo becomes available after Hex Tidy
    final undoFinder = find.byKey(const ValueKey('dock-undo'));
    expect(undoFinder, findsOneWidget);
    await tester.tap(undoFinder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Mobile 390px portrait layout renders Hub, Canvas, Outline, and Timeline with zero overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(
      boardId: 'eb_mobile',
      includeUnplaced: true,
      includeTemporalConflict: true,
    );
    await store.saveEvidenceBoardSnapshot(snap);

    // 1. EvidenceBoardsPage Hub at 390px
    await tester.pumpWidget(_wrapApp(store: store, home: const EvidenceBoardsPage()));
    await tester.pumpAndSettle();
    expect(find.text('测试考据工作台'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 2. EvidenceBoardPage at 390px across all 3 views + search panel
    await tester.pumpWidget(
      _wrapApp(
        store: store,
        home: EvidenceBoardPage(boardId: snap.board.id),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('board-default-dock')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('board-search-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('board-search-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final triSwitch = find.byKey(const ValueKey('board-triview-switch'));
    await tester.tap(find.descendant(of: triSwitch, matching: find.text('大纲')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-outline-list')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.descendant(of: triSwitch, matching: find.text('年表')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-timeline-list')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Multi-select mode, Minimap toggle, and M3 playbackOverlayBuilder hook work cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final store = MemoryUserStore();
    final snap = _buildRichBoard(boardId: 'eb_hooks');
    await store.saveEvidenceBoardSnapshot(snap);
    final metrics = EvidenceWorldMetrics.fromSnapshot(snap);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);

    await tester.pumpWidget(
      _wrapApp(
        store: store,
        home: EvidenceBoardPage(
          boardId: snap.board.id,
          cameraController: camera,
          playbackOverlayBuilder: (
            context,
            boardState,
            cam,
            m,
            onExit,
            onVisualChanged,
          ) =>
              Align(
            key: const ValueKey('m3-playback-overlay-stub'),
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              key: const ValueKey('m3-playback-exit'),
              behavior: HitTestBehavior.opaque,
              onTap: onExit,
              child: const SizedBox(width: 120, height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    camera.jumpTo(
      metrics.contentBounds.center,
      const Size(1200, 900),
      scale: 0.85,
    );
    await tester.pumpAndSettle();

    // 1. Multi-select two nodes without popping open single-node drawer
    await tester.tap(find.byKey(const ValueKey('dock-multiselect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-card-en_quote')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('node-card-en_hyp')));
    await tester.pumpAndSettle();
    expect(find.text('已选 2'), findsOneWidget);

    await tester.tap(find.byTooltip('取消选中'));
    await tester.pumpAndSettle();

    // 2. Toggle tactile minimap from Board Manage sheet
    await tester.tap(find.byKey(const ValueKey('board-title-plate')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('显示左下角战术缩略图'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evidence-minimap')), findsOneWidget);

    // 3. Trigger M3 playback overlay hook & cleanly exit back to canvas
    await tester.tap(find.byKey(const ValueKey('dock-play-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('m3-playback-overlay-stub')), findsOneWidget);
    expect(find.byKey(const ValueKey('board-default-dock')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('m3-playback-exit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('m3-playback-overlay-stub')), findsNothing);
    expect(find.byKey(const ValueKey('board-default-dock')), findsOneWidget);
  });
}
