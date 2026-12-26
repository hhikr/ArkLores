/// Main Evidence Board Workbench tying together the 4-layer Hex Canvas,
/// Synced Outline & Timeline Tri-View, Adaptive Portrait/Landscape Chrome,
/// Multi-Facet Search/Filter, Split Floating Docks, Two-Tap Linking,
/// Unplaced Evidence Tray, Keyboard Shortcuts, and M3 Playback/Router hooks.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_consistency.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/press_feedback.dart';
import '../library/hex_graph/hex_geometry.dart';
import '../library/hex_graph/hex_graph_chrome.dart';
import '../library/hex_graph/hex_graph_viewport.dart';
import '../library/hex_graph/immersive_graph_scope.dart';
import 'evidence_canvas.dart';
import 'evidence_editors.dart';
import 'evidence_l10n.dart';
import 'evidence_node_card.dart';
import 'evidence_outline_view.dart';
import 'evidence_painters.dart';
import 'evidence_router.dart';
import 'evidence_timeline_view.dart';
import 'playback/playback_controls.dart';

/// Active Tri-View projection mode sharing one [EvidenceBoardState].
enum EvidenceBoardViewMode { canvas, outline, timeline }

/// Callback signature for jumping from a node back to its canonical source.
typedef EvidenceOpenSourceCallback = Future<void> Function(
  BuildContext context,
  EvidenceNode node,
);

/// Callback signature for summoning AI verification over selected nodes/edge.
typedef EvidenceAskAiCallback = Future<void> Function(
  BuildContext context,
  EvidenceBoardSnapshot snapshot,
  Set<String> nodeIds,
  String? edgeId,
);

/// Callback signature for saving exported Markdown into "我的资料".
typedef EvidenceSaveMarkdownCallback = Future<void> Function(
  BuildContext context,
  EvidenceBoardSnapshot snapshot,
  String markdown,
);

/// Extension hook allowing M3's Manim Playback Engine to mount fullscreen
/// controls & filmstrip directly over [EvidenceCanvas] while driving
/// [EvidencePlaybackVisualState] and [HexGraphCameraController].
typedef EvidencePlaybackOverlayBuilder = Widget Function(
  BuildContext context,
  EvidenceBoardState boardState,
  HexGraphCameraController camera,
  EvidenceWorldMetrics metrics,
  VoidCallback onExitPlayback,
  ValueChanged<EvidencePlaybackVisualState?> onVisualStateChanged,
);

/// Full interactive Evidence Board workspace page.
class EvidenceBoardPage extends ConsumerStatefulWidget {
  const EvidenceBoardPage({
    super.key,
    required this.boardId,
    this.initialView = EvidenceBoardViewMode.canvas,
    this.initialLandscape = false,
    this.cameraController,
    this.onOpenSource,
    this.onAskAi,
    this.onSaveMarkdownToMaterials,
    this.onStartPlayback,
    this.playbackOverlayBuilder,
  });

  final String boardId;
  final EvidenceBoardViewMode initialView;
  final bool initialLandscape;

  /// Optional externally managed camera (useful for tests & M3 playback).
  final HexGraphCameraController? cameraController;
  final EvidenceOpenSourceCallback? onOpenSource;
  final EvidenceAskAiCallback? onAskAi;
  final EvidenceSaveMarkdownCallback? onSaveMarkdownToMaterials;
  final VoidCallback? onStartPlayback;
  final EvidencePlaybackOverlayBuilder? playbackOverlayBuilder;

  @override
  ConsumerState<EvidenceBoardPage> createState() => _EvidenceBoardPageState();
}

class _EvidenceBoardPageState extends ConsumerState<EvidenceBoardPage> {
  late HexGraphCameraController _camera;
  late bool _ownsCamera;
  final GlobalKey<EvidenceCanvasState> _canvasKey =
      GlobalKey<EvidenceCanvasState>();
  final FocusNode _shortcutFocus = FocusNode();
  final TextEditingController _searchCtrl = TextEditingController();

  late EvidenceBoardViewMode _viewMode = widget.initialView;
  late bool _landscapeMode = widget.initialLandscape;
  bool _searchOpen = false;
  int _searchHitCursor = 0;
  bool _showMinimap = false;
  bool _landscapeInspectorOpen = false;
  bool _playbackActive = false;
  EvidencePlaybackVisualState? _playbackVisual;

  // Pending Two-Tap Link confirmation target (step 2 -> step 3 relation picker)
  String? _pendingLinkTargetNodeId;
  bool _pendingLinkReversed = false;
  EvidenceEdgeKind _pendingLinkKind = EvidenceEdgeKind.supports;

  @override
  void initState() {
    super.initState();
    _ownsCamera = widget.cameraController == null;
    _camera = widget.cameraController ?? HexGraphCameraController();
  }

  @override
  void didUpdateWidget(covariant EvidenceBoardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cameraController != widget.cameraController) {
      if (_ownsCamera) _camera.dispose();
      _ownsCamera = widget.cameraController == null;
      _camera = widget.cameraController ?? HexGraphCameraController();
    }
  }

  @override
  void dispose() {
    if (_ownsCamera) _camera.dispose();
    _shortcutFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _isTextFieldFocused {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// Displays a floating ArkLores status bar lifted cleanly above the bottom
  /// dock so immediate Undo / Deselect taps are never occluded.
  void _showBoardToast(String text) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom + 72.0;
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF161616),
          elevation: 0,
          persist: false,
          showCloseIcon: true,
          closeIconColor: AppThemeTokens.closeOnDark,
          duration: Motion.toastHold,
          padding: EdgeInsets.zero,
          margin: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
          shape: const RoundedRectangleBorder(),
          content: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Consumer(
                  builder: (context, ref, _) => Container(
                    width: 6,
                    color: ref.watch(themeProvider).accentPrimary,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Text(
                      text,
                      style: sairaStyle(
                        size: 14,
                        weight: 600,
                        color: const Color(0xFFEDEDED),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  EvidenceBoardController get _ctrl =>
      ref.read(evidenceBoardControllerProvider(widget.boardId).notifier);

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final asyncState = ref.watch(evidenceBoardControllerProvider(widget.boardId));

    Widget content = asyncState.when(
      loading: () => Scaffold(
        backgroundColor: theme.bgPrimary,
        body: const LoadingView(label: '加载证据板'),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: theme.bgPrimary,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: NoticeBox(
                '无法打开证据板：$err',
                title: '加载失败',
                action: AppButton(
                  '返回',
                  small: true,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
          ),
        ),
      ),
      data: (boardState) => _buildWorkspace(context, theme, boardState),
    );

    if (_landscapeMode) {
      content = ImmersiveGraphScope(
        landscape: true,
        child: content,
      );
    }

    return content;
  }

  Widget _buildWorkspace(
    BuildContext context,
    AppThemeTokens theme,
    EvidenceBoardState state,
  ) {
    final snap = state.snapshot;
    final metrics = EvidenceWorldMetrics.fromSnapshot(snap);
    final size = MediaQuery.sizeOf(context);
    final isWide = _landscapeMode || size.width >= 760;
    final isCompactTop = size.width < 600;
    final topBarClearance = isCompactTop ? 106.0 : 64.0;
    final selectedSingleNode = state.selectedNodeIds.length == 1
        ? snap.nodeById(state.selectedNodeIds.first)
        : null;
    final selectedEdge =
        state.selectedEdgeId == null ? null : snap.edgeById(state.selectedEdgeId!);
    final showRightDrawer = isWide &&
        _landscapeInspectorOpen &&
        selectedSingleNode != null &&
        _viewMode == EvidenceBoardViewMode.canvas &&
        !_playbackActive;

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.digit0): () {
        if (!_isTextFieldFocused) _canvasKey.currentState?.fitOverview();
      },
      const SingleActivator(LogicalKeyboardKey.keyN): () {
        if (!_isTextFieldFocused) _openQuickCreate(state);
      },
      const SingleActivator(LogicalKeyboardKey.keyL): () {
        if (!_isTextFieldFocused && selectedSingleNode != null) {
          setState(() => _landscapeInspectorOpen = false);
          _ctrl.enterLinkMode(selectedSingleNode.id);
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyF): () {
        if (!_isTextFieldFocused && selectedSingleNode != null) {
          _ctrl.toggleSpotlight(selectedSingleNode.id);
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyP): () {
        if (!_isTextFieldFocused) _triggerPlayback(state);
      },
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
          _handleUndo(),
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () =>
          _handleUndo(),
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
          () => _handleRedo(),
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
          () => _handleRedo(),
      const SingleActivator(LogicalKeyboardKey.delete): () {
        if (!_isTextFieldFocused) _confirmDeleteSelection(state);
      },
      const SingleActivator(LogicalKeyboardKey.backspace): () {
        if (!_isTextFieldFocused) _confirmDeleteSelection(state);
      },
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          _handleEscape(state),
    };

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        focusNode: _shortcutFocus,
        autofocus: true,
        child: Scaffold(
          backgroundColor: theme.bgPrimary,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Main Tri-View content
              Positioned.fill(
                child: switch (_viewMode) {
                  EvidenceBoardViewMode.canvas => EvidenceCanvas(
                      key: _canvasKey,
                      boardState: state,
                      camera: _camera,
                      metrics: metrics,
                      extraRightPad: showRightDrawer
                          ? (size.width * 0.42).clamp(310.0, 368.0)
                          : 0.0,
                      showMinimap: _showMinimap && !_playbackActive,
                      playback: _playbackVisual,
                      onTapNode: (node) =>
                          _handleNodeTap(context, state, node, isWide),
                      onDoubleTapNode: (node) {
                        _ctrl.selectNode(node.id);
                      },
                      onTapEdge: (edge) {
                        setState(() {
                          _pendingLinkTargetNodeId = null;
                          _landscapeInspectorOpen = false;
                        });
                        _ctrl.selectEdge(edge.id);
                      },
                      onTapBlank: () {
                        setState(() {
                          _pendingLinkTargetNodeId = null;
                          _landscapeInspectorOpen = false;
                        });
                        _ctrl.clearSelection();
                      },
                      onMoveNodeToHex: (nodeId, target, autoClusterId) {
                        if (autoClusterId != null) {
                          _ctrl.moveNodeToHex(
                            nodeId,
                            target,
                            clusterId: autoClusterId,
                          );
                        } else {
                          _ctrl.moveNodeToHex(nodeId, target);
                        }
                      },
                      onMoveCluster: (clusterId, dq, dr) =>
                          _ctrl.moveCluster(clusterId, dq, dr),
                      onToggleClusterCollapse: (clusterId) =>
                          _ctrl.toggleClusterCollapsed(clusterId),
                      onTapCluster: (cluster) => _openClusterEditor(cluster),
                      onEditCluster: (cluster) => _openClusterEditor(cluster),
                      onQuickCreateAtHex: (hex) =>
                          _openQuickCreate(state, targetHex: hex),
                      onEmptyHexTapInLinkMode: (hex) =>
                          _quickCreateAndLink(state, hex),
                      onOpenSource: (node) => _handleOpenSource(node),
                      onAskAi: (node) => _handleAskAi(snap, {node.id}, null),
                      onEditNode: (node) => _openNodeEditor(state, existing: node),
                    ),
                  EvidenceBoardViewMode.outline => EvidenceOutlineView(
                      boardState: state,
                      topBarOffset: isCompactTop ? 114.0 : 76.0,
                      onLocateNode: (node) => _jumpToNodeOnCanvas(node, metrics),
                      onEditNode: (node) => _openNodeEditor(state, existing: node),
                      onDeleteNode: (node) => _confirmDeleteNodes({node.id}),
                      onPlaceNode: (node) => _placeSingleFromTray(node, metrics),
                      onAutoPlaceAll: () => _handleAutoPlaceAll(),
                      onAddNode: () => _openQuickCreate(state),
                      onAddCluster: () => _openClusterEditor(null),
                      onEditCluster: (cluster) => _openClusterEditor(cluster),
                    ),
                  EvidenceBoardViewMode.timeline => EvidenceTimelineView(
                      boardState: state,
                      topBarOffset: isCompactTop ? 114.0 : 76.0,
                      onJumpToNode: (node) => _jumpToNodeOnCanvas(node, metrics),
                      onEditNode: (node) => _openNodeEditor(state, existing: node),
                    ),
                },
              ),

              // Top Floating Bar (hidden during M3 playback overlay)
              if (!_playbackActive)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: _buildTopFloatingBar(
                    context,
                    theme,
                    state,
                    isWide,
                    isCompactTop,
                  ),
                ),

              // Multi-Facet Search & Filter Drawer below top bar
              if (_searchOpen && !_playbackActive)
                Positioned(
                  left: 12,
                  right: showRightDrawer
                      ? (size.width * 0.42).clamp(310.0, 368.0) + 12
                      : 12,
                  top: MediaQuery.paddingOf(context).top + topBarClearance,
                  child: _buildSearchFilterPanel(theme, state, metrics),
                ),

              // Link Mode status banner
              if (state.isLinkMode && !_playbackActive)
                Positioned(
                  left: 12,
                  right: 12,
                  top: MediaQuery.paddingOf(context).top +
                      (_searchOpen ? topBarClearance + 132 : topBarClearance),
                  child: _buildLinkModeBanner(theme, state),
                ),

              // Spotlight active indicator chip
              if (state.spotlightNodeId != null &&
                  !state.isLinkMode &&
                  !_playbackActive)
                Positioned(
                  left: 12,
                  top: MediaQuery.paddingOf(context).top +
                      (_searchOpen ? topBarClearance + 132 : topBarClearance),
                  child: _buildSpotlightBanner(theme, state),
                ),

              // Landscape Right Inspector Drawer (42% width)
              if (isWide && !_playbackActive)
                RightInspectorDrawerShell(
                  open: showRightDrawer,
                  traceColor: theme.trace,
                  child: selectedSingleNode == null
                      ? const SizedBox.shrink()
                      : EvidenceInspectorPanel(
                          node: selectedSingleNode,
                          boardState: state,
                          onClose: () =>
                              setState(() => _landscapeInspectorOpen = false),
                          onEdit: () => _openNodeEditor(
                            state,
                            existing: selectedSingleNode,
                          ),
                          onStartLink: () {
                            setState(() => _landscapeInspectorOpen = false);
                            _ctrl.enterLinkMode(selectedSingleNode.id);
                          },
                          onToggleSpotlight: () =>
                              _ctrl.toggleSpotlight(selectedSingleNode.id),
                          onDelete: () =>
                              _confirmDeleteNodes({selectedSingleNode.id}),
                          onUnplace: () async {
                            await _ctrl.unplaceNode(selectedSingleNode.id);
                            if (!mounted) return;
                            setState(() => _landscapeInspectorOpen = false);
                            _showBoardToast('已收回待布证匣');
                          },
                          onTransformVerdict: (v) =>
                              _handleTransformVerdict(selectedSingleNode, v),
                          onJumpToNode: (target) =>
                              _jumpToNodeOnCanvas(target, metrics),
                          onAdoptCanonLead: (lead) =>
                              _adoptCanonLead(lead),
                          onOpenSource: selectedSingleNode.hasSource
                              ? () => _handleOpenSource(selectedSingleNode)
                              : null,
                          onAskAi: () => _handleAskAi(
                            snap,
                            {selectedSingleNode.id},
                            null,
                          ),
                        ),
                ),

              // Bottom Floating Dock / Contextual Selection Dock / Relation Picker
              if (!_playbackActive)
                Positioned(
                  left: 12,
                  right: showRightDrawer
                      ? (size.width * 0.42).clamp(310.0, 368.0) + 12
                      : 12,
                  bottom: MediaQuery.viewPaddingOf(context).bottom + 10,
                  child: AnimatedSwitcher(
                    duration: Motion.of(context, Motion.row),
                    switchInCurve: kEndfieldSnap,
                    switchOutCurve: Motion.mech,
                    child: _pendingLinkTargetNodeId != null && state.isLinkMode
                        ? _buildLinkRelationPicker(theme, state)
                        : (selectedEdge != null
                            ? _buildEdgeSelectionDock(theme, state, selectedEdge)
                            : (state.selectedNodeIds.isNotEmpty &&
                                    !state.isLinkMode
                                ? _buildNodeSelectionDock(
                                    context,
                                    theme,
                                    state,
                                    selectedSingleNode,
                                    isWide,
                                    metrics,
                                  )
                                : _buildDefaultBottomDock(
                                    theme,
                                    state,
                                    metrics,
                                    compact: size.width < 480,
                                  ))),
                  ),
                ),

              // Manim Playback Overlay Host (default M3 overlay or custom override)
              if (_playbackActive)
                Positioned.fill(
                  child: widget.playbackOverlayBuilder != null
                      ? widget.playbackOverlayBuilder!(
                          context,
                          state,
                          _camera,
                          metrics,
                          () => setState(() {
                            _playbackActive = false;
                            _playbackVisual = null;
                          }),
                          (visual) => setState(() => _playbackVisual = visual),
                        )
                      : EvidencePlaybackOverlay(
                          boardState: state,
                          camera: _camera,
                          metrics: metrics,
                          onOpenSource: (_, node) => _handleOpenSource(node),
                          onExitPlayback: () => setState(() {
                            _playbackActive = false;
                            _playbackVisual = null;
                          }),
                          onVisualStateChanged: (visual) {
                            if (mounted) {
                              setState(() => _playbackVisual = visual);
                            }
                          },
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopFloatingBar(
    BuildContext context,
    AppThemeTokens theme,
    EvidenceBoardState state,
    bool isWide,
    bool isCompactTop,
  ) {
    final topPad = MediaQuery.paddingOf(context).top;
    final snap = state.snapshot;
    final conflictCount = state.conflictingEdgeIds.length;
    final t = evidenceL10n(context);

    final triViewSwitch = ColoredBox(
      color: theme.cardSurface,
      child: SegmentedChoice<EvidenceBoardViewMode>(
        key: const ValueKey('board-triview-switch'),
        options: [
          (EvidenceBoardViewMode.canvas, t.evidenceViewCanvas),
          (EvidenceBoardViewMode.outline, t.evidenceViewOutline),
          (EvidenceBoardViewMode.timeline, t.evidenceViewTimeline),
        ],
        value: _viewMode,
        onChanged: (mode) {
          setState(() => _viewMode = mode);
        },
      ),
    );

    final primaryRow = Row(
      children: [
        // Back plate (48×48)
        _FloatingPlateButton(
          key: const ValueKey('board-back-btn'),
          icon: Icons.arrow_back_sharp,
          tooltip: t.evidenceBack,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 6),

        // Title + real tabular counts plate
        Expanded(
          child: GestureDetector(
            key: const ValueKey('board-title-plate'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _openBoardManage(state),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: ShapeDecoration(
                color: theme.cardSurface,
                shape: CutBorder.br(
                  8,
                  side: BorderSide(color: theme.cardBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          snap.board.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.heading(14),
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${t.evidenceBoardNodeCount(snap.nodes.length)} · '
                                '${t.evidenceBoardEdgeCount(snap.edges.length)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.field(
                                  size: 12,
                                  color: theme.textSecondary,
                                ),
                              ),
                            ),
                            if (conflictCount > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                color: theme.accentPrimary,
                                child: Text(
                                  t.evidenceBoardConflictCount(conflictCount),
                                  style: theme.field(
                                    size: 12,
                                    weight: 700,
                                    color: theme.onAccent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.tune_sharp,
                    size: 16,
                    color: theme.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),

        // Tri-View SegmentedChoice inline on tablet/desktop (>=600px)
        if (!isCompactTop) ...[
          SizedBox(
            width: isWide ? 196 : 156,
            height: 48,
            child: triViewSwitch,
          ),
          const SizedBox(width: 6),
        ],

        // Search / Multi-Facet Filter toggle
        _FloatingPlateButton(
          key: const ValueKey('board-search-btn'),
          icon: Icons.search_sharp,
          tooltip: t.evidenceFilter,
          selected: _searchOpen || state.filter.isActive,
          onPressed: () => setState(() => _searchOpen = !_searchOpen),
        ),
        const SizedBox(width: 6),

        // Adaptive Portrait / Landscape tactical mode toggle
        _FloatingPlateButton(
          key: const ValueKey('board-orientation-btn'),
          icon: Icons.screen_rotation_sharp,
          tooltip: t.evidenceRotate,
          selected: _landscapeMode,
          onPressed: () => setState(() => _landscapeMode = !_landscapeMode),
        ),
      ],
    );

    if (!isCompactTop) {
      return Padding(
        padding: EdgeInsets.fromLTRB(12, topPad + 8, 12, 0),
        child: primaryRow,
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(12, topPad + 8, 12, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          primaryRow,
          const SizedBox(height: 6),
          SizedBox(height: 36, child: triViewSwitch),
        ],
      ),
    );
  }

  Widget _buildSearchFilterPanel(
    AppThemeTokens theme,
    EvidenceBoardState state,
    EvidenceWorldMetrics metrics,
  ) {
    final filter = state.filter;
    final matchingNodes = [
      for (final n in state.snapshot.nodes)
        if (state.filteredNodeIds.contains(n.id)) n,
    ];
    final hitCount = matchingNodes.length;
    final safeCursor = hitCount == 0 ? 0 : _searchHitCursor % hitCount;

    void jumpHit(int delta) {
      if (hitCount == 0) return;
      final next = (safeCursor + delta + hitCount) % hitCount;
      setState(() => _searchHitCursor = next);
      _jumpToNodeOnCanvas(matchingNodes[next], metrics);
    }

    return Container(
      key: const ValueKey('board-search-panel'),
      decoration: ShapeDecoration(
        color: theme.cardSurface,
        shape: CutBorder.br(
          10,
          side: BorderSide(color: theme.trace, width: 1.5),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.search_sharp, size: 18, color: theme.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const ValueKey('board-search-input'),
                  controller: _searchCtrl,
                  style: theme.text(14, color: theme.textPrimary, height: 1.3),
                  decoration: InputDecoration(
                    hintText: '搜索标题、引文、说话人或出处…',
                    hintStyle: theme.text(13, color: theme.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onChanged: (v) {
                    setState(() => _searchHitCursor = 0);
                    _ctrl.updateFilter(filter.copyWith(query: v));
                  },
                ),
              ),
              if (filter.isActive) ...[
                Text(
                  hitCount == 0 ? '0/0' : '${safeCursor + 1}/$hitCount',
                  style: theme.field(
                    size: 12,
                    weight: 700,
                    color: evidenceAccentInk(theme),
                  ),
                ),
                SquareIconButton(
                  icon: Icons.chevron_left_sharp,
                  tooltip: '上一个匹配',
                  size: 18,
                  onPressed: hitCount > 0 ? () => jumpHit(-1) : null,
                ),
                SquareIconButton(
                  icon: Icons.chevron_right_sharp,
                  tooltip: '下一个匹配',
                  size: 18,
                  onPressed: hitCount > 0 ? () => jumpHit(1) : null,
                ),
              ],
              SquareIconButton(
                icon: Icons.close_sharp,
                tooltip: '关闭搜索栏',
                size: 18,
                onPressed: () => setState(() => _searchOpen = false),
              ),
            ],
          ),
          Divider(height: 1, color: theme.divider),
          const SizedBox(height: 6),
          // Status facet chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterBlock(
                  key: const ValueKey('filter-conflicts-only'),
                  label: '仅看冲突',
                  selected: filter.conflictsOnly,
                  onTap: () => _ctrl.updateFilter(
                    filter.copyWith(conflictsOnly: !filter.conflictsOnly),
                  ),
                ),
                const SizedBox(width: 6),
                FilterBlock(
                  key: const ValueKey('filter-unverified-only'),
                  label: '未证实 ???',
                  selected: filter.unverifiedOnly,
                  onTap: () => _ctrl.updateFilter(
                    filter.copyWith(unverifiedOnly: !filter.unverifiedOnly),
                  ),
                ),
                const SizedBox(width: 6),
                FilterBlock(
                  label: '已证伪',
                  selected: filter.verdicts.contains(EvidenceVerdict.refuted),
                  onTap: () {
                    final next = {...filter.verdicts};
                    if (!next.remove(EvidenceVerdict.refuted)) {
                      next.add(EvidenceVerdict.refuted);
                    }
                    _ctrl.updateFilter(filter.copyWith(verdicts: next));
                  },
                ),
                const SizedBox(width: 6),
                FilterBlock(
                  label: '无出处',
                  selected: filter.unsourcedOnly,
                  onTap: () => _ctrl.updateFilter(
                    filter.copyWith(unsourcedOnly: !filter.unsourcedOnly),
                  ),
                ),
                const SizedBox(width: 6),
                for (final k in EvidenceNodeKind.values) ...[
                  FilterBlock(
                    label: evidenceNodeKindLabel(k),
                    selected: filter.kinds.contains(k),
                    onTap: () {
                      final next = {...filter.kinds};
                      if (!next.remove(k)) next.add(k);
                      _ctrl.updateFilter(filter.copyWith(kinds: next));
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (filter.isActive)
                  AppButton(
                    '清空',
                    small: true,
                    kind: ButtonKind.quiet,
                    onPressed: () {
                      _searchCtrl.clear();
                      _ctrl.clearFilter();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkModeBanner(AppThemeTokens theme, EvidenceBoardState state) {
    final src = state.linkSourceNodeId == null
        ? null
        : state.snapshot.nodeById(state.linkSourceNodeId!);
    return Container(
      key: const ValueKey('board-link-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: ShapeDecoration(
        color: evidenceNameplateBg(theme),
        shape: CutBorder.br(
          8,
          side: BorderSide(color: theme.accentPrimary, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          Container(width: 6, height: 22, color: theme.accentPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '连线模式（起点：${src?.title ?? ''}）· 点击目标节点，或点空白六边形格新建并连线',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.ui(
                13,
                weight: 600,
                color: evidenceNameplateFg(theme),
              ),
            ),
          ),
          const SizedBox(width: 8),
          AppButton(
            '取消',
            small: true,
            onPressed: () {
              setState(() => _pendingLinkTargetNodeId = null);
              _ctrl.exitLinkMode();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSpotlightBanner(AppThemeTokens theme, EvidenceBoardState state) {
    final anchor = state.spotlightNodeId == null
        ? null
        : state.snapshot.nodeById(state.spotlightNodeId!);
    return Container(
      key: const ValueKey('board-spotlight-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: theme.accentPrimary,
        shape: CutBorder.br(
          6,
          side: BorderSide(color: theme.trace, width: 1.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '聚光链路：${anchor?.title ?? ''}（${state.spotlightNodeIds.length} 节点）',
            style: theme.ui(12.5, weight: 700, color: theme.onAccent),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _ctrl.toggleSpotlight(null),
            child: Icon(Icons.close_sharp, size: 18, color: theme.onAccent),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultBottomDock(
    AppThemeTokens theme,
    EvidenceBoardState state,
    EvidenceWorldMetrics metrics, {
    bool compact = false,
  }) {
    final t = evidenceL10n(context);
    final unplacedCount = state.snapshot.unplacedNodes.length;
    final plate = compact ? 44.0 : 48.0;
    final gap = compact ? 4.0 : 6.0;
    return Row(
      key: const ValueKey('board-default-dock'),
      children: [
        // Left cluster: [+ 新建] [待布证匣] [撤销] [重做]
        _FloatingPlateButton(
          key: const ValueKey('dock-add-node'),
          icon: Icons.add_sharp,
          tooltip: t.evidenceAddNode,
          size: plate,
          onPressed: () => _openQuickCreate(state),
        ),
        SizedBox(width: gap),
        _FloatingPlateButton(
          key: const ValueKey('dock-unplaced-tray'),
          icon: Icons.inbox_sharp,
          tooltip: t.evidenceUnplacedTray,
          size: plate,
          badgeCount: unplacedCount,
          onPressed: () => _openUnplacedTray(state, metrics),
        ),
        SizedBox(width: gap),
        _FloatingPlateButton(
          key: const ValueKey('dock-undo'),
          icon: Icons.undo_sharp,
          tooltip: t.evidenceUndo,
          size: plate,
          onPressed: state.canUndo ? _handleUndo : null,
        ),
        SizedBox(width: gap),
        _FloatingPlateButton(
          key: const ValueKey('dock-redo'),
          icon: Icons.redo_sharp,
          tooltip: t.evidenceRedo,
          size: plate,
          onPressed: state.canRedo ? _handleRedo : null,
        ),

        const Spacer(),

        // Right cluster: [框选/多选] [整理网格] [▶ 推演播放]
        _FloatingPlateButton(
          key: const ValueKey('dock-multiselect'),
          icon: Icons.select_all_sharp,
          tooltip: t.evidenceMultiSelect,
          size: plate,
          selected: state.isMultiSelectMode,
          onPressed: () => _ctrl.toggleMultiSelectMode(),
        ),
        SizedBox(width: gap),
        _FloatingPlateButton(
          key: const ValueKey('dock-hex-tidy'),
          icon: Icons.auto_awesome_mosaic_sharp,
          tooltip: t.evidenceTidy,
          size: plate,
          onPressed: () => _openHexTidy(),
        ),
        SizedBox(width: gap),
        if (compact)
          _FloatingPlateButton(
            key: const ValueKey('dock-play-btn'),
            icon: Icons.play_arrow_sharp,
            tooltip: t.evidencePlay,
            size: plate,
            selected: true,
            onPressed: () => _triggerPlayback(state),
          )
        else
          AppButton(
            t.evidencePlay,
            key: const ValueKey('dock-play-btn'),
            kind: ButtonKind.go,
            icon: Icons.play_arrow_sharp,
            tooltip: t.evidencePlay,
            onPressed: () => _triggerPlayback(state),
          ),
      ],
    );
  }

  Widget _buildNodeSelectionDock(
    BuildContext context,
    AppThemeTokens theme,
    EvidenceBoardState state,
    EvidenceNode? singleNode,
    bool isWide,
    EvidenceWorldMetrics metrics,
  ) {
    final t = evidenceL10n(context);
    final snap = state.snapshot;
    return Container(
      key: const ValueKey('board-node-dock'),
      height: 52,
      decoration: ShapeDecoration(
        color: theme.cardSurface,
        shape: CutBorder.br(
          8,
          side: BorderSide(color: theme.trace, width: 1.5),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          if (state.selectedNodeIds.length > 1)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IndexTag(
                t.evidenceSelectedCount(state.selectedNodeIds.length),
                current: true,
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (singleNode != null) ...[
                    AppButton(
                      t.evidenceLink,
                      key: const ValueKey('node-dock-link'),
                      small: true,
                      kind: ButtonKind.go,
                      icon: Icons.timeline_sharp,
                      onPressed: () {
                        setState(() => _landscapeInspectorOpen = false);
                        _ctrl.enterLinkMode(singleNode.id);
                      },
                    ),
                    const SizedBox(width: 6),
                    AppButton(
                      t.evidenceInspect,
                      key: const ValueKey('node-dock-inspect'),
                      small: true,
                      icon: Icons.article_sharp,
                      onPressed: () => _openInspector(
                        context,
                        state,
                        singleNode,
                        isWide,
                        metrics,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (singleNode.hasSource ||
                        singleNode.portraitId.isNotEmpty ||
                        singleNode.artId.isNotEmpty) ...[
                      AppButton(
                        t.evidenceOpenSource,
                        small: true,
                        icon: Icons.menu_book_sharp,
                        onPressed: () => _handleOpenSource(singleNode),
                      ),
                      const SizedBox(width: 6),
                    ],
                    AppButton(
                      state.spotlightNodeId == singleNode.id
                          ? t.evidenceSpotlightExit
                          : t.evidenceSpotlight,
                      key: const ValueKey('node-dock-spotlight'),
                      small: true,
                      icon: Icons.center_focus_strong_sharp,
                      onPressed: () => _ctrl.toggleSpotlight(singleNode.id),
                    ),
                    const SizedBox(width: 6),
                  ],
                  AppButton(
                    t.evidenceAskAi,
                    small: true,
                    icon: Icons.psychology_sharp,
                    onPressed: () =>
                        _handleAskAi(snap, state.selectedNodeIds, null),
                  ),
                  const SizedBox(width: 6),
                  AppButton(
                    t.evidenceMore,
                    small: true,
                    icon: Icons.more_horiz_sharp,
                    onPressed: () => _openSelectionMoreSheet(
                      state,
                      singleNode,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SquareIconButton(
            icon: Icons.close_sharp,
            tooltip: t.evidenceClearSelection,
            size: 18,
            onPressed: () {
              setState(() => _landscapeInspectorOpen = false);
              _ctrl.clearSelection();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEdgeSelectionDock(
    AppThemeTokens theme,
    EvidenceBoardState state,
    EvidenceEdge edge,
  ) {
    final snap = state.snapshot;
    final fromTitle = snap.nodeById(edge.fromNodeId)?.title ?? '';
    final toTitle = snap.nodeById(edge.toNodeId)?.title ?? '';

    return Container(
      key: const ValueKey('board-edge-dock'),
      height: 52,
      decoration: ShapeDecoration(
        color: theme.cardSurface,
        shape: CutBorder.br(
          8,
          side: BorderSide(color: theme.trace, width: 1.5),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IndexTag(evidenceEdgeKindLabel(edge.kind), current: true),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  AppButton(
                    '换关系 / 说明',
                    small: true,
                    icon: Icons.edit_sharp,
                    onPressed: () async {
                      final updated = await showEvidenceEdgeEditorSheet(
                        context,
                        edge: edge,
                        fromTitle: fromTitle,
                        toTitle: toTitle,
                        onFlip: () => _ctrl.flipEdgeDirection(edge.id),
                        onDelete: () => _confirmDeleteEdge(edge.id),
                      );
                      if (updated != null) {
                        await _ctrl.updateEdge(updated);
                      }
                    },
                  ),
                  const SizedBox(width: 6),
                  AppButton(
                    '反转',
                    small: true,
                    icon: Icons.swap_horiz_sharp,
                    onPressed: () => _ctrl.flipEdgeDirection(edge.id),
                  ),
                  const SizedBox(width: 6),
                  AppButton(
                    '删除',
                    small: true,
                    kind: ButtonKind.danger,
                    icon: Icons.delete_sharp,
                    onPressed: () => _confirmDeleteEdge(edge.id),
                  ),
                ],
              ),
            ),
          ),
          SquareIconButton(
            icon: Icons.close_sharp,
            tooltip: '取消选中连线',
            size: 18,
            onPressed: () => _ctrl.clearSelection(),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkRelationPicker(
    AppThemeTokens theme,
    EvidenceBoardState state,
  ) {
    final snap = state.snapshot;
    final srcId = state.linkSourceNodeId!;
    final dstId = _pendingLinkTargetNodeId!;
    final effectiveFrom = _pendingLinkReversed ? dstId : srcId;
    final effectiveTo = _pendingLinkReversed ? srcId : dstId;
    final fromTitle = snap.nodeById(effectiveFrom)?.title ?? '';
    final toTitle = snap.nodeById(effectiveTo)?.title ?? '';

    return Container(
      key: const ValueKey('board-link-relation-picker'),
      decoration: ShapeDecoration(
        color: theme.cardSurface,
        shape: CutBorder.br(
          8,
          side: BorderSide(color: theme.trace, width: 1.8),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$fromTitle  →  $toTitle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.heading(13.5),
                ),
              ),
              AppButton(
                '反转',
                small: true,
                icon: Icons.swap_horiz_sharp,
                onPressed: () => setState(
                  () => _pendingLinkReversed = !_pendingLinkReversed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final k in EvidenceEdgeKind.values) ...[
                  FilterBlock(
                    key: ValueKey('link-kind-${k.wireValue}'),
                    label: evidenceEdgeKindLabel(k),
                    selected: _pendingLinkKind == k,
                    onTap: () => _commitPendingLink(state, k),
                  ),
                  const SizedBox(width: 6),
                ],
                AppButton(
                  '取消',
                  small: true,
                  kind: ButtonKind.quiet,
                  onPressed: () {
                    setState(() => _pendingLinkTargetNodeId = null);
                    _ctrl.exitLinkMode();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Actions & Interactions ─────────────────────────────────────────

  void _handleNodeTap(
    BuildContext context,
    EvidenceBoardState state,
    EvidenceNode node,
    bool isWide,
  ) {
    if (state.isLinkMode) {
      if (node.id == state.linkSourceNodeId) return;
      setState(() {
        _pendingLinkTargetNodeId = node.id;
        _pendingLinkReversed = false;
        _pendingLinkKind = EvidenceEdgeKind.supports;
      });
      return;
    }

    if (state.isMultiSelectMode) {
      setState(() => _landscapeInspectorOpen = false);
      _ctrl.selectNode(node.id);
      return;
    }

    final alreadySelected = state.selectedNodeIds.length == 1 &&
        state.selectedNodeIds.contains(node.id);
    _ctrl.selectNode(node.id);

    if (alreadySelected || isWide) {
      final metrics = EvidenceWorldMetrics.fromSnapshot(state.snapshot);
      _openInspector(context, state, node, isWide, metrics);
    }
  }

  Future<void> _commitPendingLink(
    EvidenceBoardState state,
    EvidenceEdgeKind kind,
  ) async {
    final srcId = state.linkSourceNodeId;
    final dstId = _pendingLinkTargetNodeId;
    if (srcId == null || dstId == null) return;
    final fromId = _pendingLinkReversed ? dstId : srcId;
    final toId = _pendingLinkReversed ? srcId : dstId;
    setState(() {
      _pendingLinkKind = kind;
      _pendingLinkTargetNodeId = null;
      _pendingLinkReversed = false;
    });
    await _ctrl.addEdge(fromNodeId: fromId, toNodeId: toId, kind: kind);
    _ctrl.exitLinkMode();
    if (mounted) {
      _showBoardToast('已建立「${evidenceEdgeKindLabel(kind)}」连线');
    }
  }

  Future<void> _quickCreateAndLink(
    EvidenceBoardState state,
    HexCoord targetHex,
  ) async {
    final srcId = state.linkSourceNodeId;
    if (srcId == null) return;
    final created = await showEvidenceNodeEditorSheet(
      context,
      boardId: widget.boardId,
      clusters: state.snapshot.clusters,
      initialHex: targetHex,
      sheetTitle: '新建并连线',
    );
    if (created == null) return;
    final saved = await _ctrl.addNode(created);
    if (saved == null || !mounted) return;
    setState(() {
      _pendingLinkTargetNodeId = saved.id;
      _pendingLinkReversed = false;
    });
  }

  void _openInspector(
    BuildContext context,
    EvidenceBoardState state,
    EvidenceNode node,
    bool isWide,
    EvidenceWorldMetrics metrics,
  ) {
    if (isWide) {
      setState(() => _landscapeInspectorOpen = true);
      _canvasKey.currentState?.focusWorldPoint(
        metrics.centerOf(HexCoord(node.hexQ, node.hexR)),
      );
      return;
    }

    unawaited(
      showEvidenceNodeInspectorSheet(
        context,
        node: node,
        boardState: state,
        onEdit: () => _openNodeEditor(state, existing: node),
        onStartLink: () => _ctrl.enterLinkMode(node.id),
        onToggleSpotlight: () => _ctrl.toggleSpotlight(node.id),
        onDelete: () => _confirmDeleteNodes({node.id}),
        onUnplace: () async {
          await _ctrl.unplaceNode(node.id);
          if (!mounted) return;
          _showBoardToast('已收回待布证匣');
        },
        onTransformVerdict: (v) => _handleTransformVerdict(node, v),
        onJumpToNode: (target) => _jumpToNodeOnCanvas(target, metrics),
        onAdoptCanonLead: (lead) => _adoptCanonLead(lead),
        onOpenSource:
            node.hasSource ? () => _handleOpenSource(node) : null,
        onAskAi: () => _handleAskAi(state.snapshot, {node.id}, null),
      ),
    );
  }

  Future<void> _openQuickCreate(
    EvidenceBoardState state, {
    HexCoord? targetHex,
    bool defaultPlaced = true,
  }) async {
    final hex = targetHex ?? _canvasKey.currentState?.centerHex() ?? const HexCoord(0, 0);
    final node = await showEvidenceNodeEditorSheet(
      context,
      boardId: widget.boardId,
      clusters: state.snapshot.clusters,
      initialHex: hex,
      defaultPlaced: defaultPlaced,
    );
    if (node == null) return;
    final added = await _ctrl.addNode(node);
    if (added != null && mounted) {
      _showBoardToast(
        added.isPlaced ? '已落格「${added.title}」' : '已加入待布证匣',
      );
    }
  }

  Future<void> _openNodeEditor(
    EvidenceBoardState state, {
    required EvidenceNode existing,
  }) async {
    final updated = await showEvidenceNodeEditorSheet(
      context,
      boardId: widget.boardId,
      clusters: state.snapshot.clusters,
      existing: existing,
    );
    if (updated != null) {
      await _ctrl.updateNode(updated);
    }
  }

  Future<void> _openClusterEditor(EvidenceCluster? existing) async {
    final res = await showEvidenceClusterEditorSheet(
      context,
      existing: existing,
    );
    if (res == null) return;
    if (res.delete && existing != null) {
      await _ctrl.deleteCluster(existing.id);
      if (mounted) _showBoardToast('已解散簇（成员节点已保留）');
      return;
    }
    if (existing == null) {
      final center = _canvasKey.currentState?.centerHex() ?? const HexCoord(0, 0);
      await _ctrl.addCluster(
        title: res.title,
        subtitle: res.subtitle,
        patternIndex: res.patternIndex,
        hexQ: center.q,
        hexR: center.r,
      );
    } else {
      await _ctrl.updateCluster(
        existing.copyWith(
          title: res.title,
          subtitle: res.subtitle,
          patternIndex: res.patternIndex,
        ),
      );
    }
  }

  Future<void> _openUnplacedTray(
    EvidenceBoardState state,
    EvidenceWorldMetrics metrics,
  ) async {
    await showUnplacedTraySheet(
      context,
      unplacedNodes: state.snapshot.unplacedNodes,
      onAutoPlaceAll: _handleAutoPlaceAll,
      onPlaceSingle: (node) => _placeSingleFromTray(node, metrics),
      onAddNewToTray: () => _openQuickCreate(state, defaultPlaced: false),
    );
  }

  Future<void> _handleAutoPlaceAll() async {
    await _ctrl.autoPlaceAllUnplaced();
    if (!mounted) return;
    _showBoardToast('已将待布证匣中的全部线索部署到六边形网格');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _canvasKey.currentState?.fitOverview();
    });
  }

  Future<void> _placeSingleFromTray(
    EvidenceNode node,
    EvidenceWorldMetrics metrics,
  ) async {
    final target = _canvasKey.currentState?.centerHex() ?? const HexCoord(0, 0);
    await _ctrl.placeNodeFromTray(node.id, target);
    if (!mounted) return;
    setState(() => _viewMode = EvidenceBoardViewMode.canvas);
    _showBoardToast('已部署「${node.title}」到画布');
  }

  Future<void> _openHexTidy() async {
    final preset = await showHexTidySheet(context);
    if (preset == null) return;
    await _ctrl.applyHexTidy(preset);
    if (!mounted) return;
    _showBoardToast('已整理六边形网格（可随时撤销）');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _canvasKey.currentState?.fitOverview();
    });
  }

  Future<void> _openBoardManage(EvidenceBoardState state) async {
    await showBoardManageSheet(
      context,
      snapshot: state.snapshot,
      showMinimap: _showMinimap,
      onSaveMeta: (title, subtitle, flow) => _ctrl.updateBoardMeta(
        title: title,
        subtitle: subtitle,
        autoFlow: flow,
      ),
      onAddCluster: () => _openClusterEditor(null),
      onToggleMinimap: () => setState(() => _showMinimap = !_showMinimap),
      onOpenExport: () => showEvidenceShareSheet(
        context,
        snapshot: state.snapshot,
        onSaveMarkdownToMaterials: widget.onSaveMarkdownToMaterials ??
            (ctx, snap, md) =>
                saveEvidenceMarkdownToMaterials(ctx, ref, snap, md),
      ),
    );
  }

  Future<void> _openSelectionMoreSheet(
    EvidenceBoardState state,
    EvidenceNode? singleNode,
  ) async {
    final ids = state.selectedNodeIds;
    await showAppSheet<void>(
      context,
      (ctx) => SheetFrame(
        title: singleNode != null
            ? '节点操作 · ${singleNode.title}'
            : '批量操作（${ids.length} 个节点）',
        code: 'SELECTION ACTIONS',
        children: [
          if (singleNode != null)
            ActionRow(
              label: '编辑节点内容',
              icon: Icons.edit_sharp,
              onTap: () {
                Navigator.of(ctx).pop();
                _openNodeEditor(state, existing: singleNode);
              },
            ),
          if (singleNode != null &&
              singleNode.kind == EvidenceNodeKind.hypothesis)
            ActionRow(
              label: '揭晓假说为确认结论',
              icon: Icons.verified_sharp,
              onTap: () async {
                Navigator.of(ctx).pop();
                await _ctrl.transformNodeVerdict(
                  singleNode.id,
                  verdict: EvidenceVerdict.verified,
                  newKind: EvidenceNodeKind.conclusion,
                );
                if (mounted) _showBoardToast('已揭晓为确认结论');
              },
            ),
          ActionRow(
            label: '归入或移出六边形簇',
            icon: Icons.workspaces_sharp,
            onTap: () {
              Navigator.of(ctx).pop();
              _pickClusterForSelection(state, ids);
            },
          ),
          ActionRow(
            label: '删除选中节点',
            icon: Icons.delete_sharp,
            danger: true,
            onTap: () {
              Navigator.of(ctx).pop();
              _confirmDeleteNodes(ids);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickClusterForSelection(
    EvidenceBoardState state,
    Set<String> nodeIds,
  ) async {
    await showAppSheet<void>(
      context,
      (ctx) => SheetFrame(
        title: '分配所属专题簇',
        code: 'CLUSTER ASSIGN',
        children: [
          ActionRow(
            label: '移出所有簇（未分组）',
            icon: Icons.layers_clear_sharp,
            onTap: () async {
              Navigator.of(ctx).pop();
              for (final id in nodeIds) {
                await _ctrl.assignNodeCluster(id, null);
              }
            },
          ),
          for (final c in state.snapshot.clusters)
            ActionRow(
              label: c.title,
              description: c.subtitle,
              icon: Icons.workspaces_sharp,
              onTap: () async {
                Navigator.of(ctx).pop();
                for (final id in nodeIds) {
                  await _ctrl.assignNodeCluster(id, c.id);
                }
              },
            ),
          ActionRow(
            label: '新建专题簇…',
            icon: Icons.add_sharp,
            onTap: () {
              Navigator.of(ctx).pop();
              _openClusterEditor(null);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleTransformVerdict(
    EvidenceNode node,
    EvidenceVerdict verdict,
  ) async {
    final revealKind = node.kind == EvidenceNodeKind.hypothesis &&
            verdict == EvidenceVerdict.verified
        ? EvidenceNodeKind.conclusion
        : null;
    await _ctrl.transformNodeVerdict(
      node.id,
      verdict: verdict,
      newKind: revealKind,
    );
  }

  Future<void> _adoptCanonLead(EvidenceCanonLead lead) async {
    final bm = lead.bookmark;
    final excerpt =
        bm.quote.trim().isNotEmpty ? bm.quote.trim() : bm.snippet.trim();
    await _ctrl.addNode(
      EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: widget.boardId,
        kind: EvidenceNodeKind.quote,
        title: bm.title.trim().isEmpty ? bm.ref : bm.title.trim(),
        subtitle: bm.collectionTitle.trim(),
        body: bm.note.trim(),
        ref: bm.ref,
        lineStart: bm.lineIndex,
        lineEnd: bm.endLineIndex,
        snippet: excerpt,
        speaker: bm.speaker.trim(),
        verdict: EvidenceVerdict.verified,
        isPlaced: false,
        createdAt: DateTime.now(),
      ),
    );
    if (mounted) {
      _showBoardToast('已收入待布证匣，随时部署到画布');
    }
  }

  void _jumpToNodeOnCanvas(EvidenceNode node, EvidenceWorldMetrics metrics) {
    setState(() => _viewMode = EvidenceBoardViewMode.canvas);
    _ctrl.selectNode(node.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _canvasKey.currentState?.focusWorldPoint(
        metrics.centerOf(HexCoord(node.hexQ, node.hexR)),
        scale: math.max(_camera.scale, 1.05),
      );
    });
  }

  Future<void> _handleUndo() async {
    final ok = await _ctrl.undo();
    if (ok && mounted) _showBoardToast(evidenceL10n(context).evidenceUndone);
  }

  Future<void> _handleRedo() async {
    final ok = await _ctrl.redo();
    if (ok && mounted) _showBoardToast(evidenceL10n(context).evidenceRedone);
  }

  Future<void> _confirmDeleteSelection(EvidenceBoardState state) async {
    if (state.selectedEdgeId != null) {
      await _confirmDeleteEdge(state.selectedEdgeId!);
    } else if (state.selectedNodeIds.isNotEmpty) {
      await _confirmDeleteNodes(state.selectedNodeIds);
    }
  }

  Future<void> _confirmDeleteNodes(Set<String> nodeIds) async {
    final t = evidenceL10n(context);
    final ok = await confirmAction(
      context,
      title: nodeIds.length == 1
          ? '${t.evidenceBoardDelete}?'
          : '${t.evidenceBoardDelete} (${nodeIds.length})?',
      confirm: t.evidenceBoardDelete,
      danger: true,
    );
    if (!ok) return;
    setState(() => _landscapeInspectorOpen = false);
    await _ctrl.deleteNodes(nodeIds);
  }

  Future<void> _confirmDeleteEdge(String edgeId) async {
    final t = evidenceL10n(context);
    final ok = await confirmAction(
      context,
      title: '${t.evidenceBoardDelete}?',
      confirm: t.evidenceBoardDelete,
      danger: true,
    );
    if (!ok) return;
    await _ctrl.deleteEdge(edgeId);
  }

  Future<void> _handleOpenSource(EvidenceNode node) async {
    if (widget.onOpenSource != null) {
      await widget.onOpenSource!(context, node);
    } else {
      await openEvidenceNodeSource(context, ref, node);
    }
  }

  Future<void> _handleAskAi(
    EvidenceBoardSnapshot snap,
    Set<String> nodeIds,
    String? edgeId,
  ) async {
    if (widget.onAskAi != null) {
      await widget.onAskAi!(context, snap, nodeIds, edgeId);
    } else {
      await askAiForEvidenceNodes(context, ref, snap, nodeIds, edgeId);
    }
  }

  void _triggerPlayback(EvidenceBoardState state) {
    if (widget.onStartPlayback != null) {
      widget.onStartPlayback!();
      return;
    }
    if (widget.playbackOverlayBuilder != null) {
      setState(() {
        _viewMode = EvidenceBoardViewMode.canvas;
        _playbackActive = true;
      });
      return;
    }
    final steps = state.effectiveSteps;
    if (steps.isEmpty) {
      _showBoardToast(evidenceL10n(context).evidencePlaybackNoSteps);
      return;
    }
    setState(() {
      _viewMode = EvidenceBoardViewMode.canvas;
      _searchOpen = false;
      _landscapeInspectorOpen = false;
      _playbackActive = true;
    });
  }

  void _handleEscape(EvidenceBoardState state) {
    if (_pendingLinkTargetNodeId != null) {
      setState(() => _pendingLinkTargetNodeId = null);
      return;
    }
    if (state.isLinkMode) {
      _ctrl.exitLinkMode();
      return;
    }
    if (_searchOpen) {
      setState(() => _searchOpen = false);
      return;
    }
    if (_landscapeInspectorOpen) {
      setState(() => _landscapeInspectorOpen = false);
      return;
    }
    _ctrl.clearSelection();
  }
}

/// Floating industrial tactile plate button with optional accent badge.
class _FloatingPlateButton extends ConsumerWidget {
  const _FloatingPlateButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.badgeCount = 0,
    this.size = 48.0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final int badgeCount;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final enabled = onPressed != null;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: badgeCount > 0 ? '$tooltip ($badgeCount)' : tooltip,
        child: PressBuilder(
          enabled: enabled,
          builder: (_, down) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? withHaptic(onPressed) : null,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: size,
                  height: size,
                  decoration: ShapeDecoration(
                    color: (down || selected)
                        ? theme.accentPrimary
                        : theme.cardSurface,
                    shape: CutBorder.br(
                      8,
                      side: BorderSide(
                        color: (down || selected)
                            ? theme.trace
                            : theme.cardBorder,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: size < 46 ? 19 : 21,
                    color: !enabled
                        ? theme.textMuted
                        : (down || selected)
                            ? theme.onAccent
                            : theme.textPrimary,
                  ),
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -3,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: theme.accentPrimary,
                        border: Border.all(color: theme.trace, width: 1),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: theme.field(
                          size: 12,
                          weight: 800,
                          color: theme.onAccent,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
