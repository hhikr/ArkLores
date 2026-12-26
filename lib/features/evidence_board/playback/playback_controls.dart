/// Manim Deduction Cinema playback overlay, 3 presentation modes (Manual /
/// Auto-Play / Clean Presentation), Pause-to-Source anchored inspection card
/// with exact step & camera restore, keyboard shortcuts, and Step Filmstrip
/// drawer integration.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/evidence_board/evidence_board_models.dart';
import '../../../core/evidence_board/evidence_board_provider.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/cut_border.dart';
import '../../../shared/theme/motion.dart';
import '../../../shared/widgets/ef_widgets.dart';
import '../../library/hex_graph/hex_geometry.dart';
import '../../library/hex_graph/hex_graph_viewport.dart';
import '../../library/portrait_preview.dart';
import '../../library/reading_text.dart';
import '../evidence_l10n.dart';
import '../evidence_painters.dart';
import 'playback_engine.dart';
import 'step_filmstrip.dart';

/// Fullscreen Manim playback overlay mounted atop [EvidenceCanvas].
class EvidencePlaybackOverlay extends ConsumerStatefulWidget {
  const EvidencePlaybackOverlay({
    super.key,
    required this.boardState,
    required this.camera,
    required this.metrics,
    required this.onExitPlayback,
    required this.onVisualStateChanged,
    this.onOpenSource,
    this.initialMode = EvidencePlaybackMode.manual,
    this.initialStepIndex = 0,
  });

  final EvidenceBoardState boardState;
  final HexGraphCameraController camera;
  final EvidenceWorldMetrics metrics;
  final VoidCallback onExitPlayback;
  final ValueChanged<EvidencePlaybackVisualState?> onVisualStateChanged;
  final Future<void> Function(BuildContext context, EvidenceNode node)?
      onOpenSource;
  final EvidencePlaybackMode initialMode;
  final int initialStepIndex;

  @override
  ConsumerState<EvidencePlaybackOverlay> createState() =>
      EvidencePlaybackOverlayState();
}

class EvidencePlaybackOverlayState
    extends ConsumerState<EvidencePlaybackOverlay>
    with TickerProviderStateMixin {
  late final EvidencePlaybackEngine _engine;
  final FocusNode _focusNode = FocusNode();

  bool _filmstripOpen = false;
  bool _cleanPauseMenuVisible = false;
  EvidencePlaybackMode _modeBeforeClean = EvidencePlaybackMode.manual;
  Size _lastViewportSize = Size.zero;
  bool _started = false;

  EvidencePlaybackEngine get engine => _engine;

  @override
  void initState() {
    super.initState();
    _engine = EvidencePlaybackEngine(
      vsync: this,
      board: widget.boardState.snapshot,
      steps: widget.boardState.effectiveSteps,
      initialMode: widget.initialMode,
    );
    _engine.addListener(_handleEngineChanged);
    if (widget.initialMode == EvidencePlaybackMode.clean) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _engine.setReducedMotion(Motion.reduced(context));
  }

  @override
  void didUpdateWidget(covariant EvidencePlaybackOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.boardState.snapshot, widget.boardState.snapshot)) {
      _engine.updateSource(
        board: widget.boardState.snapshot,
        steps: widget.boardState.effectiveSteps,
      );
    }
  }

  @override
  void dispose() {
    _engine.removeListener(_handleEngineChanged);
    _engine.dispose();
    _focusNode.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _notifyVisualSafe(EvidencePlaybackVisualState? state) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onVisualStateChanged(state);
      });
    } else {
      widget.onVisualStateChanged(state);
    }
  }

  void _handleEngineChanged() {
    if (!mounted) return;
    _notifyVisualSafe(_engine.visualState);
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase != SchedulerPhase.persistentCallbacks) {
      setState(() {});
    }
  }

  void _ensureStarted(Size viewport) {
    _engine.attachViewport(
      camera: widget.camera,
      metrics: widget.metrics,
      viewportSize: viewport,
    );
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_engine.stepCount == 0) {
        widget.onVisualStateChanged(null);
        return;
      }
      _engine.goToStep(
        widget.initialStepIndex,
        animateCamera: true,
        playPrimitive: true,
      );
      if (widget.initialMode != EvidencePlaybackMode.manual) {
        _engine.resume();
      }
      widget.onVisualStateChanged(_engine.visualState);
    });
  }

  void _enterCleanMode() {
    if (_engine.mode != EvidencePlaybackMode.clean) {
      _modeBeforeClean = _engine.mode;
    }
    setState(() {
      _filmstripOpen = false;
      _cleanPauseMenuVisible = false;
    });
    _engine.setMode(EvidencePlaybackMode.clean);
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  void _exitCleanMode() {
    setState(() => _cleanPauseMenuVisible = false);
    _engine.setMode(_modeBeforeClean);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  void _toggleCleanMode() {
    if (_engine.mode == EvidencePlaybackMode.clean) {
      _exitCleanMode();
    } else {
      _enterCleanMode();
    }
  }

  void _handleEscape() {
    if (_engine.mode == EvidencePlaybackMode.clean) {
      _exitCleanMode();
      return;
    }
    if (_filmstripOpen) {
      setState(() => _filmstripOpen = false);
      return;
    }
    _exitAll();
  }

  void _exitAll() {
    _engine.pause();
    widget.onVisualStateChanged(null);
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    widget.onExitPlayback();
  }

  /// Hit-tests visible/active placed nodes on screen while playback is paused
  /// so tapping a focused card opens `showAnchoredCard` for Pause-to-Source.
  EvidenceNode? _hitTestVisibleNode(Offset localPos) {
    final visual = _engine.visualState;
    final snap = widget.boardState.snapshot;
    final scale = widget.camera.scale;
    final lod = scale < kEvidenceLod0MaxScale
        ? 0
        : (scale >= kEvidenceLod2MinScale ? 2 : 1);
    final baseSize = lod == 0
        ? const Size(128, 48)
        : evidenceCardSizeForLod(lod);
    final screenW = baseSize.width * scale;
    final screenH = baseSize.height * scale;

    // Prefer active nodes first, then any other visible placed node.
    final candidates = [
      for (final n in snap.placedNodes)
        if (visual.activeNodeIds.contains(n.id)) n,
      for (final n in snap.placedNodes)
        if (!visual.activeNodeIds.contains(n.id) && visual.isNodeVisible(n.id))
          n,
    ];

    for (final node in candidates) {
      final worldCenter = widget.metrics.centerOf(
        HexCoord(node.hexQ, node.hexR),
      );
      final screenCenter = widget.camera.worldToScreen(worldCenter);
      final rect = Rect.fromCenter(
        center: screenCenter,
        width: screenW.clamp(72.0, 320.0),
        height: screenH.clamp(56.0, 260.0),
      );
      if (rect.contains(localPos)) return node;
    }
    return null;
  }

  void _openPauseInspectCard(
    BuildContext context,
    EvidenceNode node, {
    Rect? anchorRect,
  }) {
    final t = evidenceL10n(context);
    final screenCenter = widget.camera.worldToScreen(
      widget.metrics.centerOf(HexCoord(node.hexQ, node.hexR)),
    );
    final box = context.findRenderObject();
    final originOffset =
        box is RenderBox ? box.localToGlobal(Offset.zero) : Offset.zero;
    final anchor = anchorRect ??
        Rect.fromCenter(
          center: originOffset + screenCenter,
          width: 48,
          height: 32,
        );

    showAnchoredCard(
      context,
      anchor: anchor,
      width: 300,
      height: 256,
      builder: (close) => _PauseInspectCardBody(
        node: node,
        jumpLabel: t.evidencePlaybackJumpSource,
        onClose: close,
        onJumpToSource: widget.onOpenSource != null &&
                (node.hasSource ||
                    node.portraitId.isNotEmpty ||
                    node.artId.isNotEmpty)
            ? () {
                close();
                unawaited(_jumpToSourceAndRestore(node));
              }
            : null,
      ),
    );
  }

  Future<void> _jumpToSourceAndRestore(EvidenceNode node) async {
    final opener = widget.onOpenSource;
    if (opener == null) return;

    // Capture exact step, playback mode, speed, and camera transform.
    final saved = _engine.snapshotState(widget.camera);
    _engine.pause();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    if (!mounted) return;

    await opener(context, node);

    if (!mounted) return;
    _engine.restoreState(saved, widget.camera);
    _notifyVisualSafe(_engine.visualState);
    if (saved.mode == EvidencePlaybackMode.clean) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
  }

  EvidenceNode? _primarySourceNodeForCurrentStep() {
    final step = _engine.currentStep;
    if (step == null) return null;
    final nodesById = widget.boardState.snapshot.nodesById;
    for (final id in step.targetNodeIds) {
      final n = nodesById[id];
      if (n != null &&
          (n.hasSource || n.portraitId.isNotEmpty || n.artId.isNotEmpty)) {
        return n;
      }
    }
    return null;
  }

  void _handleZoneTap(
    BuildContext context,
    TapUpDetails details,
    Size viewport,
    int zone,
  ) {
    // Pause-to-Source: while paused, tapping directly on a visible node card
    // inside the center 40% zone inspects it with `showAnchoredCard`. Keep the
    // left 30% Prev (`zone == 0`) and right 30% Next (`zone == 2`) zones
    // dedicated to step navigation so visible cards never hijack Prev/Next.
    if (zone == 1 &&
        !_engine.isPlaying &&
        _engine.mode != EvidencePlaybackMode.clean) {
      final box = context.findRenderObject();
      final overlayLocal = box is RenderBox
          ? box.globalToLocal(details.globalPosition)
          : details.localPosition;
      final hit = _hitTestVisibleNode(overlayLocal);
      if (hit != null) {
        _openPauseInspectCard(
          context,
          hit,
          anchorRect: Rect.fromCenter(
            center: details.globalPosition,
            width: 32,
            height: 32,
          ),
        );
        return;
      }
    }

    if (_engine.mode == EvidencePlaybackMode.clean) {
      setState(() => _cleanPauseMenuVisible = !_cleanPauseMenuVisible);
      if (_cleanPauseMenuVisible) {
        _engine.pause();
      } else {
        _engine.resume();
      }
      return;
    }

    if (zone == 0) {
      _engine.prevStep();
    } else if (zone == 2) {
      _engine.nextStep();
    } else {
      _engine.togglePlayPause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final t = evidenceL10n(context);
    final step = _engine.currentStep;
    final isClean = _engine.mode == EvidencePlaybackMode.clean;
    final pad = MediaQuery.paddingOf(context);
    final sourceNode = _primarySourceNodeForCurrentStep();

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.space): _engine.togglePlayPause,
      const SingleActivator(LogicalKeyboardKey.arrowLeft): _engine.prevStep,
      const SingleActivator(LogicalKeyboardKey.bracketLeft): _engine.prevStep,
      const SingleActivator(LogicalKeyboardKey.arrowRight): _engine.nextStep,
      const SingleActivator(LogicalKeyboardKey.bracketRight): _engine.nextStep,
      const SingleActivator(LogicalKeyboardKey.keyC): _toggleCleanMode,
      const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleEscape();
      },
      child: CallbackShortcuts(
        bindings: shortcuts,
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewport = constraints.biggest;
              if (_lastViewportSize != viewport && !viewport.isEmpty) {
                _lastViewportSize = viewport;
                _ensureStarted(viewport);
              }

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 30% / 40% / 30% touch zones (or Clean Presentation full tap)
                  if (isClean)
                    Positioned.fill(
                      child: GestureDetector(
                        key: const ValueKey('playback-clean-gesture'),
                        behavior: HitTestBehavior.translucent,
                        onTapUp: (d) => _handleZoneTap(context, d, viewport, 1),
                        onDoubleTap: _exitCleanMode,
                      ),
                    )
                  else
                    Positioned.fill(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 30,
                            child: GestureDetector(
                              key: const ValueKey('playback-zone-prev'),
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (d) =>
                                  _handleZoneTap(context, d, viewport, 0),
                            ),
                          ),
                          Expanded(
                            flex: 40,
                            child: GestureDetector(
                              key: const ValueKey('playback-zone-center'),
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (d) =>
                                  _handleZoneTap(context, d, viewport, 1),
                            ),
                          ),
                          Expanded(
                            flex: 30,
                            child: GestureDetector(
                              key: const ValueKey('playback-zone-next'),
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (d) =>
                                  _handleZoneTap(context, d, viewport, 2),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Top HUD bar (hidden in Clean Presentation)
                  if (!isClean)
                    Positioned(
                      left: 12,
                      right: 12,
                      top: pad.top + 8,
                      child: _buildTopBar(context, theme),
                    ),

                  // Clean Presentation centered pause menu (toggled on center tap)
                  if (isClean && _cleanPauseMenuVisible)
                    Center(
                      child: Container(
                        key: const ValueKey('playback-clean-pause-overlay'),
                        padding: const EdgeInsets.all(14),
                        decoration: ShapeDecoration(
                          color: evidenceNameplateBg(theme),
                          shape: CutBorder.br(
                            8,
                            side: BorderSide(color: theme.accentPrimary),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t.evidencePlaybackCleanHint,
                              style: sairaStyle(
                                size: 12,
                                weight: 600,
                                color: evidenceNameplateFg(theme),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                AppButton(
                                  t.evidencePlaybackResume,
                                  key: const ValueKey('clean-resume-btn'),
                                  small: true,
                                  kind: ButtonKind.go,
                                  icon: Icons.play_arrow_sharp,
                                  onPressed: () {
                                    setState(
                                      () => _cleanPauseMenuVisible = false,
                                    );
                                    _engine.resume();
                                  },
                                ),
                                if (sourceNode != null &&
                                    widget.onOpenSource != null)
                                  AppButton(
                                    t.evidencePlaybackJumpSource,
                                    key: const ValueKey('clean-source-btn'),
                                    small: true,
                                    icon: Icons.menu_book_sharp,
                                    onPressed: () {
                                      setState(
                                        () => _cleanPauseMenuVisible = false,
                                      );
                                      unawaited(
                                        _jumpToSourceAndRestore(sourceNode),
                                      );
                                    },
                                  ),
                                AppButton(
                                  t.evidencePlaybackExit,
                                  key: const ValueKey('clean-exit-btn'),
                                  small: true,
                                  icon: Icons.fullscreen_exit_sharp,
                                  onPressed: _exitCleanMode,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Bottom area: Clean subtitle + 2px rail OR full HUD + Filmstrip
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: isClean
                        ? _buildCleanBottomChrome(
                            context,
                            theme,
                            step,
                            pad.bottom,
                          )
                        : _buildStandardBottomChrome(
                            context,
                            theme,
                            step,
                            sourceNode,
                            pad.bottom,
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, AppThemeTokens theme) {
    final t = evidenceL10n(context);
    final stepText = _engine.stepCount == 0
        ? '00 / 00'
        : '${(_engine.currentStepIndex + 1).toString().padLeft(2, '0')} / '
            '${_engine.stepCount.toString().padLeft(2, '0')}';

    return Row(
      children: [
        SquareIconButton(
          key: const ValueKey('playback-exit-btn'),
          tooltip: t.evidencePlaybackExit,
          icon: Icons.close_sharp,
          filled: true,
          onPressed: _exitAll,
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey('playback-step-counter'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: evidenceNameplateBg(theme),
            border: Border.all(color: theme.trace),
          ),
          child: Text(
            stepText,
            style: theme.field(
              size: 13,
              weight: 800,
              color: evidenceNameplateFg(theme),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: SegmentedChoice<EvidencePlaybackMode>(
                key: const ValueKey('playback-mode-switch'),
                value: _engine.mode,
                options: [
                  (EvidencePlaybackMode.manual, t.evidencePlaybackManual),
                  (EvidencePlaybackMode.auto, t.evidencePlaybackAuto),
                  (EvidencePlaybackMode.clean, t.evidencePlaybackClean),
                ],
                onChanged: (next) {
                  if (next == EvidencePlaybackMode.clean) {
                    _enterCleanMode();
                  } else {
                    _engine.setMode(next);
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCleanBottomChrome(
    BuildContext context,
    AppThemeTokens theme,
    EvidenceStep? step,
    double bottomInset,
  ) {
    final caption = step?.caption.trim() ?? '';
    return Column(
      key: const ValueKey('playback-clean-chrome'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                color: const Color(0xE6141518),
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: sairaStyle(
                    size: 14,
                    weight: 600,
                    color: const Color(0xFFF5F5F5),
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        // Crisp 2px bottom progress rail in `theme.trace` (or accent on dark)
        Container(
          height: 2,
          color: theme.divider,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: _engine.overallProgress.clamp(0.0, 1.0),
            child: Container(height: 2, color: theme.trace),
          ),
        ),
        if (bottomInset > 0) SizedBox(height: bottomInset),
      ],
    );
  }

  Widget _buildStandardBottomChrome(
    BuildContext context,
    AppThemeTokens theme,
    EvidenceStep? step,
    EvidenceNode? sourceNode,
    double bottomInset,
  ) {
    final t = evidenceL10n(context);
    final ctrl = ref.read(
      evidenceBoardControllerProvider(widget.boardState.snapshot.board.id)
          .notifier,
    );
    final caption = step?.caption.trim().isNotEmpty == true
        ? step!.caption.trim()
        : (step != null ? localizedStepAction(context, step.action) : '');
    final speedLabel = _engine.speedMultiplier == 1.0
        ? '1x'
        : '${_engine.speedMultiplier}x';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // High-contrast subtitle strip + paused inspect hint
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: evidenceNameplateBg(theme),
              border: Border(
                left: BorderSide(color: theme.accentPrimary, width: 4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (step != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        color: theme.accentPrimary,
                        child: Text(
                          localizedStepAction(context, step.action),
                          style: sairaStyle(
                            size: 12,
                            weight: 800,
                            color: theme.onAccent,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: sairaStyle(
                          size: 13.5,
                          weight: 600,
                          color: evidenceNameplateFg(theme),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!_engine.isPlaying)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      t.evidencePlaybackPausedInspect,
                      style: sairaStyle(
                        size: 12,
                        weight: 500,
                        color: const Color(0xFFB5B5B5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // 2px crisp progress rail
        Container(
          height: 2,
          color: theme.divider,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: _engine.overallProgress.clamp(0.0, 1.0),
            child: Container(height: 2, color: theme.trace),
          ),
        ),

        // Expandable Step Filmstrip
        if (_filmstripOpen)
          EvidenceStepFilmstrip(
            snapshot: widget.boardState.snapshot,
            steps: _engine.steps,
            currentStepIndex: _engine.currentStepIndex,
            hasCustomSteps: widget.boardState.hasCustomSteps,
            onSelectStep: (idx) => _engine.goToStep(
              idx,
              animateCamera: true,
              playPrimitive: true,
            ),
            onChangeStrategy: (strategy) {
              unawaited(ctrl.resetStepsToAutoFlow(strategy: strategy));
            },
            onSaveCustomSteps: (custom) {
              _engine.updateSource(
                board: widget.boardState.snapshot.copyWith(steps: custom),
                steps: custom,
              );
              unawaited(ctrl.saveCustomSteps(custom));
            },
            onResetAutoFlow: () {
              unawaited(ctrl.resetStepsToAutoFlow());
            },
            onClose: () => setState(() => _filmstripOpen = false),
          ),

        // Compact bottom HUD bar
        Container(
          color: theme.cardSurface,
          padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + bottomInset),
          child: Row(
            children: [
              SquareIconButton(
                key: const ValueKey('playback-prev-btn'),
                tooltip: t.evidencePlaybackPrev,
                icon: Icons.skip_previous_sharp,
                onPressed: _engine.hasPrev ? _engine.prevStep : null,
              ),
              const SizedBox(width: 6),
              SquareIconButton(
                key: const ValueKey('playback-play-pause-btn'),
                tooltip: _engine.isPlaying
                    ? t.evidencePlaybackPause
                    : t.evidencePlaybackResume,
                icon: _engine.isPlaying
                    ? Icons.pause_sharp
                    : Icons.play_arrow_sharp,
                filled: true,
                onPressed: _engine.togglePlayPause,
              ),
              const SizedBox(width: 6),
              SquareIconButton(
                key: const ValueKey('playback-next-btn'),
                tooltip: t.evidencePlaybackNext,
                icon: Icons.skip_next_sharp,
                onPressed: _engine.hasNext ? _engine.nextStep : null,
              ),
              const SizedBox(width: 8),
              if (_engine.mode == EvidencePlaybackMode.auto)
                AppButton(
                  speedLabel,
                  key: const ValueKey('playback-speed-btn'),
                  small: true,
                  tooltip: t.evidencePlaybackSpeed,
                  onPressed: _engine.cycleSpeed,
                ),
              const Spacer(),
              if (!_engine.isPlaying &&
                  sourceNode != null &&
                  widget.onOpenSource != null) ...[
                AppButton(
                  t.evidenceOpenSource,
                  key: const ValueKey('playback-pause-source-btn'),
                  small: true,
                  icon: Icons.menu_book_sharp,
                  onPressed: () => _openPauseInspectCard(context, sourceNode),
                ),
                const SizedBox(width: 6),
              ],
              SquareIconButton(
                key: const ValueKey('playback-filmstrip-toggle'),
                tooltip: t.evidencePlaybackFilmstrip,
                icon: Icons.view_carousel_sharp,
                filled: _filmstripOpen,
                onPressed: () =>
                    setState(() => _filmstripOpen = !_filmstripOpen),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PauseInspectCardBody extends ConsumerWidget {
  const _PauseInspectCardBody({
    required this.node,
    required this.jumpLabel,
    required this.onClose,
    this.onJumpToSource,
  });

  final EvidenceNode node;
  final String jumpLabel;
  final VoidCallback onClose;
  final VoidCallback? onJumpToSource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final quote = node.snippet.trim().isNotEmpty
        ? node.snippet.trim()
        : node.body.trim();

    return Container(
      key: const ValueKey('pause-inspect-anchored-card'),
      color: theme.cardSurface,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: evidenceNameplateBg(theme),
                child: Text(
                  localizedNodeKind(context, node.kind),
                  style: sairaStyle(
                    size: 12,
                    weight: 700,
                    color: evidenceNameplateFg(theme),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  node.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.heading(14),
                ),
              ),
              GestureDetector(
                onTap: onClose,
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: Icon(
                    Icons.close_sharp,
                    size: 18,
                    color: theme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (node.speaker.trim().isNotEmpty || node.hasSource) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (node.speaker.trim().isNotEmpty) node.speaker.trim(),
                if (node.hasSource)
                  '${node.ref}${node.lineRangeLabel.isEmpty ? '' : ' · ${node.lineRangeLabel}'}',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.field(size: 12, color: theme.textMuted),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: theme.trace, width: 3)),
                ),
                child: Text(
                  quote.isEmpty ? node.subtitle : quote,
                  style: readingStyle(theme, size: 13.5).copyWith(height: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (onJumpToSource != null)
                AppButton(
                  jumpLabel,
                  key: const ValueKey('pause-inspect-open-source'),
                  small: true,
                  kind: ButtonKind.go,
                  icon: Icons.open_in_new_sharp,
                  onPressed: onJumpToSource,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
