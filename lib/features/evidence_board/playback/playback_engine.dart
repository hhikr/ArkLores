/// Deterministic single-controller Manim Deduction Cinema playback engine for
/// the ArkLores Evidence Board.
///
/// Implements all five Manim choreography primitives over
/// [EvidencePlaybackVisualState] and [HexGraphCameraController]:
/// 1. `Create` — progressive axial `edgeDrawProgress` (`PathMetrics`) + card
///    `nodeAppearProgress` (`Motion.mech`, 480ms).
/// 2. `FocusOn` / `Circumscribe` — dims non-focus nodes to `0.24` opacity while
///    sweeping a clockwise perimeter reticle (`focusScanProgress`).
/// 3. `ReplacementTransform` — vertical shutter wipe (`reveal`) or diagonal
///    2px strike (`refute`) on `transformNodeId` (`Motion.shutter`, 420ms).
/// 4. `LaggedStart` — staggered `90ms` interval entrances across multi-target
///    `targetNodeIds`.
/// 5. `MoveCamera` / `Overview` — zero-bounce `Motion.ease` camera framing of
///    the active target bounding box + padding, and full-board Overview pull-back.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/evidence_board/evidence_board_models.dart';
import '../../../shared/theme/motion.dart';
import '../../library/hex_graph/hex_geometry.dart';
import '../../library/hex_graph/hex_graph_viewport.dart';
import '../evidence_painters.dart';

/// Supported Manim playback presentation modes.
enum EvidencePlaybackMode {
  /// Default touch-first manual step progression (30% / 40% / 30% tap zones).
  manual,

  /// Timed automatic progression driven by [computeStepDurationMs] and speed.
  auto,

  /// Edge-to-edge distraction-free recording mode (minimal subtitle + 2px rail).
  clean,
}

/// Supported Auto-Play speed multipliers.
const List<double> kEvidencePlaybackSpeeds = [0.75, 1.0, 1.5];

/// Stagger lag between successive nodes in a `LaggedStart` entrance step.
const int kManimLaggedStartMs = 90;

/// Base durations (in milliseconds) for each Manim primitive at `1.0x` speed.
const int kManimCreateMs = 480;
const int kManimFocusMs = 380;
const int kManimTransformMs = 420;
const int kManimOverviewMs = 560;
const int kManimCameraMoveMs = 540;

/// Immutable snapshot used by Pause-to-Source to preserve and restore exact
/// playback progress and camera transform across sub-page navigation.
class EvidencePlaybackSnapshot {
  const EvidencePlaybackSnapshot({
    required this.stepIndex,
    required this.cameraTranslation,
    required this.cameraScale,
    required this.isPlaying,
    required this.mode,
    required this.speedMultiplier,
    required this.primitiveProgress,
  });

  final int stepIndex;
  final Offset cameraTranslation;
  final double cameraScale;
  final bool isPlaying;
  final EvidencePlaybackMode mode;
  final double speedMultiplier;
  final double primitiveProgress;
}

/// Target world center and scale computed for a storyboard step's `MoveCamera`.
class EvidenceCameraFrame {
  const EvidenceCameraFrame({
    required this.worldCenter,
    required this.scale,
  });

  final Offset worldCenter;
  final double scale;
}

/// Computes the zero-bounce camera target center and zoom scale for [step].
EvidenceCameraFrame computeStepCameraFrame({
  required EvidenceStep step,
  required EvidenceBoardSnapshot board,
  required EvidenceWorldMetrics metrics,
  required Size viewport,
  double bottomReserve = 124.0,
}) {
  final safeW = math.max(180.0, viewport.width - 48.0);
  final safeH = math.max(180.0, viewport.height - bottomReserve - 72.0);

  final hasExplicitCoords =
      step.cameraTargetQ != null && step.cameraTargetR != null;
  final hasTargets =
      step.targetNodeIds.isNotEmpty || step.targetEdgeIds.isNotEmpty;

  // Overview pull-back frames the entire placed board unless an explicit
  // custom camera scale + coordinates override was authored.
  if (step.action == EvidenceStepAction.overview &&
      !(hasExplicitCoords && step.cameraScale != null)) {
    final content = metrics.contentBounds;
    final fit = math
        .min(
          safeW / math.max(1.0, content.width),
          safeH / math.max(1.0, content.height),
        )
        .clamp(kEvidenceMinScale, 1.05);
    return EvidenceCameraFrame(worldCenter: content.center, scale: fit);
  }

  // Explicit step camera override when author saved a custom scale or
  // target-less coordinates (auto-flow steps leave cameraScale null so live
  // target bounding boxes stay accurate even after dragging or Hex Tidy).
  if (hasExplicitCoords && (step.cameraScale != null || !hasTargets)) {
    final center = metrics.centerOf(
      HexCoord(step.cameraTargetQ!.round(), step.cameraTargetR!.round()),
    );
    final customScale = (step.cameraScale ?? 1.05).clamp(
      kEvidenceMinScale,
      1.75,
    );
    return EvidenceCameraFrame(worldCenter: center, scale: customScale);
  }

  if (!hasTargets) {
    final content = metrics.contentBounds;
    final fit = math
        .min(
          safeW / math.max(1.0, content.width),
          safeH / math.max(1.0, content.height),
        )
        .clamp(kEvidenceMinScale, 1.05);
    return EvidenceCameraFrame(worldCenter: content.center, scale: fit);
  }

  final nodesById = board.nodesById;
  final points = <Offset>[];
  for (final id in step.targetNodeIds) {
    final node = nodesById[id];
    if (node != null && node.isPlaced) {
      points.add(metrics.centerOf(HexCoord(node.hexQ, node.hexR)));
    }
  }
  for (final edgeId in step.targetEdgeIds) {
    final edge = board.edgeById(edgeId);
    if (edge == null) continue;
    final a = nodesById[edge.fromNodeId];
    final b = nodesById[edge.toNodeId];
    if (a != null && a.isPlaced) {
      points.add(metrics.centerOf(HexCoord(a.hexQ, a.hexR)));
    }
    if (b != null && b.isPlaced) {
      points.add(metrics.centerOf(HexCoord(b.hexQ, b.hexR)));
    }
  }

  if (points.isEmpty) {
    final content = metrics.contentBounds;
    final fit = math
        .min(
          safeW / math.max(1.0, content.width),
          safeH / math.max(1.0, content.height),
        )
        .clamp(kEvidenceMinScale, 1.05);
    return EvidenceCameraFrame(worldCenter: content.center, scale: fit);
  }

  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minY = double.infinity;
  var maxY = double.negativeInfinity;
  for (final p in points) {
    if (p.dx < minX) minX = p.dx;
    if (p.dx > maxX) maxX = p.dx;
    if (p.dy < minY) minY = p.dy;
    if (p.dy > maxY) maxY = p.dy;
  }

  // Pad around card dimensions (192x140 at LOD 1, 242x212 at LOD 2) so cards
  // and perimeter reticles always have clean breathing room.
  const padX = 180.0;
  const padY = 148.0;
  final bbox = Rect.fromLTRB(
    minX - padX,
    minY - padY,
    maxX + padX,
    maxY + padY,
  );
  final maxTargetScale = step.targetNodeIds.length == 1 ? 1.42 : 1.18;
  final fit = math
      .min(
        safeW / math.max(1.0, bbox.width),
        safeH / math.max(1.0, bbox.height),
      )
      .clamp(kEvidenceMinScale, maxTargetScale);
  return EvidenceCameraFrame(worldCenter: bbox.center, scale: fit);
}

/// Pure function computing the deterministic [EvidencePlaybackVisualState] at
/// step [stepIndex] and normalized animation progress [progress] (`0.0..1.0`).
EvidencePlaybackVisualState evaluatePlaybackVisualState({
  required EvidenceBoardSnapshot board,
  required List<EvidenceStep> steps,
  required int stepIndex,
  required double progress,
}) {
  if (steps.isEmpty) {
    return const EvidencePlaybackVisualState(isActive: false);
  }
  final clampedIdx = stepIndex.clamp(0, steps.length - 1);
  final t = progress.clamp(0.0, 1.0);
  final step = steps[clampedIdx];

  final allPlacedNodeIds = {for (final n in board.placedNodes) n.id};
  final allEdgeIds = {for (final e in board.edges) e.id};

  // Overview shows the full board cleanly without dimming.
  if (step.action == EvidenceStepAction.overview) {
    final eased = Motion.ease.transform(t);
    return EvidencePlaybackVisualState(
      isActive: true,
      visibleNodeIds: allPlacedNodeIds,
      visibleEdgeIds: allEdgeIds,
      activeNodeIds: allPlacedNodeIds,
      activeEdgeIds: allEdgeIds,
      edgeDrawProgress: 1.0,
      focusScanProgress: 0.0,
      nodeAppearProgress: {
        for (final id in allPlacedNodeIds) id: 0.85 + 0.15 * eased,
      },
      dimmedOpacity: 1.0,
    );
  }

  // Accumulate all elements revealed in prior steps `0 .. clampedIdx - 1`.
  final priorNodes = <String>{};
  final priorEdges = <String>{};
  for (var i = 0; i < clampedIdx; i++) {
    priorNodes.addAll(steps[i].targetNodeIds);
    priorEdges.addAll(steps[i].targetEdgeIds);
  }

  final stepNodes = step.targetNodeIds.where(allPlacedNodeIds.contains).toList();
  final stepNodeSet = stepNodes.toSet();
  final stepEdgeSet = step.targetEdgeIds.where(allEdgeIds.contains).toSet();

  // Include edges whose endpoints are already visible in prior steps or active.
  final visibleNodes = <String>{...priorNodes, ...stepNodeSet};
  final visibleEdges = <String>{...priorEdges, ...stepEdgeSet};

  switch (step.action) {
    case EvidenceStepAction.appear:
      final nodeAppear = <String, double>{
        for (final id in priorNodes) id: 1.0,
      };
      if (stepNodes.length <= 1) {
        final eased = Motion.mech.transform(t);
        for (final id in stepNodes) {
          nodeAppear[id] = eased;
        }
      } else {
        // LaggedStart: 90ms staggered intervals across all target nodes.
        final totalMs =
            kManimCreateMs + (stepNodes.length - 1) * kManimLaggedStartMs;
        final elapsedMs = t * totalMs;
        for (var i = 0; i < stepNodes.length; i++) {
          final startMs = i * kManimLaggedStartMs;
          final localT = ((elapsedMs - startMs) / kManimCreateMs).clamp(0.0, 1.0);
          nodeAppear[stepNodes[i]] = Motion.mech.transform(localT);
        }
      }
      final edgeProgress = Motion.mech.transform(t);
      return EvidencePlaybackVisualState(
        isActive: true,
        visibleNodeIds: visibleNodes,
        visibleEdgeIds: visibleEdges,
        activeNodeIds: stepNodeSet,
        activeEdgeIds: stepEdgeSet,
        edgeDrawProgress: edgeProgress,
        focusScanProgress: 0.0,
        nodeAppearProgress: nodeAppear,
        dimmedOpacity: 0.42,
      );

    case EvidenceStepAction.focus:
      final scan = Motion.snap.transform(t);
      return EvidencePlaybackVisualState(
        isActive: true,
        visibleNodeIds: visibleNodes.isEmpty ? allPlacedNodeIds : visibleNodes,
        visibleEdgeIds: visibleEdges,
        activeNodeIds: stepNodeSet,
        activeEdgeIds: stepEdgeSet,
        edgeDrawProgress: 1.0,
        focusScanProgress: scan,
        nodeAppearProgress: {for (final id in visibleNodes) id: 1.0},
        dimmedOpacity: 0.24,
      );

    case EvidenceStepAction.reveal:
    case EvidenceStepAction.refute:
      final isRefute = step.action == EvidenceStepAction.refute;
      final shutter = kEndfieldDecel.transform(t);
      final primaryId = stepNodes.isEmpty ? null : stepNodes.first;
      return EvidencePlaybackVisualState(
        isActive: true,
        visibleNodeIds: visibleNodes,
        visibleEdgeIds: visibleEdges,
        activeNodeIds: stepNodeSet,
        activeEdgeIds: stepEdgeSet,
        edgeDrawProgress: Motion.mech.transform(t),
        focusScanProgress: Motion.snap.transform(t),
        nodeAppearProgress: {for (final id in visibleNodes) id: 1.0},
        transformNodeId: primaryId,
        transformProgress: shutter,
        isRefuteTransform: isRefute,
        dimmedOpacity: 0.24,
      );

    case EvidenceStepAction.overview:
      return EvidencePlaybackVisualState(
        isActive: true,
        visibleNodeIds: allPlacedNodeIds,
        visibleEdgeIds: allEdgeIds,
        activeNodeIds: allPlacedNodeIds,
        activeEdgeIds: allEdgeIds,
      );
  }
}

/// Single-`AnimationController` Manim playback controller driving both
/// [EvidencePlaybackVisualState] and [HexGraphCameraController].
class EvidencePlaybackEngine extends ChangeNotifier {
  EvidencePlaybackEngine({
    required TickerProvider vsync,
    required EvidenceBoardSnapshot board,
    required List<EvidenceStep> steps,
    EvidencePlaybackMode initialMode = EvidencePlaybackMode.manual,
    double initialSpeed = 1.0,
    bool reducedMotion = false,
  })  : _vsync = vsync,
        _board = board,
        _steps = List<EvidenceStep>.unmodifiable(steps),
        _mode = initialMode,
        _speedMultiplier = initialSpeed,
        _reducedMotion = reducedMotion,
        _controller = AnimationController(
          vsync: vsync,
          duration: const Duration(milliseconds: kManimCreateMs),
        ) {
    _controller.addListener(_handleTick);
    _controller.addStatusListener(_handleStatus);
    _recomputeVisualState();
  }

  final TickerProvider _vsync;
  final AnimationController _controller;

  EvidenceBoardSnapshot _board;
  List<EvidenceStep> _steps;
  EvidencePlaybackMode _mode;
  double _speedMultiplier;
  bool _reducedMotion;

  int _currentStepIndex = 0;
  bool _isPlaying = false;
  Timer? _autoHoldTimer;
  HexGraphCameraController? _attachedCamera;
  EvidenceWorldMetrics? _attachedMetrics;
  Size _viewportSize = const Size(800, 600);
  EvidencePlaybackVisualState _visualState =
      const EvidencePlaybackVisualState(isActive: false);

  EvidenceBoardSnapshot get board => _board;
  List<EvidenceStep> get steps => _steps;
  int get stepCount => _steps.length;
  int get currentStepIndex => _currentStepIndex;
  EvidenceStep? get currentStep =>
      _steps.isEmpty ? null : _steps[_currentStepIndex.clamp(0, _steps.length - 1)];
  EvidencePlaybackMode get mode => _mode;
  double get speedMultiplier => _speedMultiplier;
  bool get isPlaying => _isPlaying;
  bool get reducedMotion => _reducedMotion;
  double get primitiveProgress => _controller.value;
  EvidencePlaybackVisualState get visualState => _visualState;

  bool get hasPrev => _currentStepIndex > 0;
  bool get hasNext => _currentStepIndex + 1 < _steps.length;
  bool get isAtEnd => _steps.isEmpty || _currentStepIndex >= _steps.length - 1;

  /// Overall 0..1 progress across all steps (for the `2px` bottom progress rail).
  double get overallProgress {
    if (_steps.isEmpty) return 0.0;
    if (_steps.length == 1) return _controller.value.clamp(0.0, 1.0);
    return ((_currentStepIndex + _controller.value) / _steps.length)
        .clamp(0.0, 1.0);
  }

  /// Attaches the live canvas camera, metrics, and viewport dimensions so each
  /// step runs `MoveCamera` smoothly.
  void attachViewport({
    required HexGraphCameraController camera,
    required EvidenceWorldMetrics metrics,
    required Size viewportSize,
  }) {
    _attachedCamera = camera;
    _attachedMetrics = metrics;
    if (!viewportSize.isEmpty) {
      _viewportSize = viewportSize;
    }
  }

  /// Updates reduced-motion flag (call from `didChangeDependencies` / `build`).
  void setReducedMotion(bool reduced) {
    if (_reducedMotion == reduced) return;
    _reducedMotion = reduced;
    if (reduced && _controller.isAnimating) {
      _controller.value = 1.0;
      _recomputeVisualState();
      notifyListeners();
    }
  }

  /// Syncs updated board/steps (e.g., after editing in Step Filmstrip).
  void updateSource({
    required EvidenceBoardSnapshot board,
    required List<EvidenceStep> steps,
  }) {
    _board = board;
    _steps = List<EvidenceStep>.unmodifiable(steps);
    if (_steps.isEmpty) {
      _currentStepIndex = 0;
      _isPlaying = false;
      _cancelAutoTimer();
      _controller.stop();
      _visualState = const EvidencePlaybackVisualState(isActive: false);
      notifyListeners();
      return;
    }
    if (_currentStepIndex >= _steps.length) {
      _currentStepIndex = _steps.length - 1;
    }
    _recomputeVisualState();
    notifyListeners();
  }

  /// Starts playback at [stepIndex] (defaults to `0`).
  void start({int stepIndex = 0, bool autoAdvance = false}) {
    if (_steps.isEmpty) return;
    if (autoAdvance && _mode == EvidencePlaybackMode.manual) {
      _mode = EvidencePlaybackMode.auto;
    }
    _isPlaying = true;
    goToStep(stepIndex, animateCamera: true, playPrimitive: true);
  }

  /// Jumps to [index], runs its Manim primitive + `MoveCamera`, and schedules
  /// auto-advance if `mode == auto` and `isPlaying`.
  void goToStep(
    int index, {
    bool animateCamera = true,
    bool playPrimitive = true,
  }) {
    if (_steps.isEmpty) return;
    _cancelAutoTimer();
    _currentStepIndex = index.clamp(0, _steps.length - 1);
    final step = _steps[_currentStepIndex];

    _moveCameraForStep(step, animate: animateCamera && !_reducedMotion);

    final primDuration = _primitiveDurationFor(step);
    _controller.duration = primDuration;

    if (!playPrimitive || _reducedMotion || primDuration == Duration.zero) {
      _controller.value = 1.0;
      _recomputeVisualState();
      notifyListeners();
      if (_isPlaying && _shouldAutoAdvance) {
        _scheduleAutoAdvance(step);
      }
      return;
    }

    _controller.forward(from: 0.0);
    _recomputeVisualState();
    notifyListeners();
  }

  void nextStep() {
    if (!hasNext) {
      pause();
      return;
    }
    goToStep(_currentStepIndex + 1, animateCamera: true, playPrimitive: true);
  }

  void prevStep() {
    if (!hasPrev) {
      goToStep(0, animateCamera: true, playPrimitive: true);
      return;
    }
    goToStep(_currentStepIndex - 1, animateCamera: true, playPrimitive: true);
  }

  void pause() {
    _cancelAutoTimer();
    if (_controller.isAnimating) {
      _controller.stop();
    }
    if (!_isPlaying) return;
    _isPlaying = false;
    notifyListeners();
  }

  void resume() {
    if (_steps.isEmpty) return;
    _isPlaying = true;
    if (_controller.value < 1.0 && !_reducedMotion) {
      _controller.forward();
    } else if (_shouldAutoAdvance) {
      if (isAtEnd) {
        goToStep(0, animateCamera: true, playPrimitive: true);
        return;
      }
      _scheduleAutoAdvance(_steps[_currentStepIndex]);
    }
    notifyListeners();
  }

  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      if (_mode == EvidencePlaybackMode.manual) {
        _mode = EvidencePlaybackMode.auto;
      }
      resume();
    }
  }

  void setMode(EvidencePlaybackMode nextMode) {
    if (_mode == nextMode) return;
    _mode = nextMode;
    _cancelAutoTimer();
    if (nextMode == EvidencePlaybackMode.auto ||
        nextMode == EvidencePlaybackMode.clean) {
      _isPlaying = true;
      if (_steps.isNotEmpty) {
        if (_controller.value >= 1.0) {
          _scheduleAutoAdvance(_steps[_currentStepIndex]);
        } else if (!_controller.isAnimating && !_reducedMotion) {
          _controller.forward();
        }
      }
    } else if (nextMode == EvidencePlaybackMode.manual) {
      _isPlaying = false;
    }
    notifyListeners();
  }

  void setSpeed(double speed) {
    if ((_speedMultiplier - speed).abs() < 0.001) return;
    _speedMultiplier = speed.clamp(0.5, 2.0);
    if (_isPlaying && _shouldAutoAdvance && _controller.value >= 1.0) {
      _cancelAutoTimer();
      final step = currentStep;
      if (step != null) _scheduleAutoAdvance(step);
    }
    notifyListeners();
  }

  void cycleSpeed() {
    final idx = kEvidencePlaybackSpeeds.indexWhere(
      (s) => (s - _speedMultiplier).abs() < 0.01,
    );
    final next = kEvidencePlaybackSpeeds[(idx + 1) % kEvidencePlaybackSpeeds.length];
    setSpeed(next);
  }

  /// Captures exact playback & camera state prior to Pause-to-Source navigation.
  EvidencePlaybackSnapshot snapshotState(HexGraphCameraController camera) {
    return EvidencePlaybackSnapshot(
      stepIndex: _currentStepIndex,
      cameraTranslation: camera.translation,
      cameraScale: camera.scale,
      isPlaying: _isPlaying,
      mode: _mode,
      speedMultiplier: _speedMultiplier,
      primitiveProgress: _controller.value,
    );
  }

  /// Restores exact playback & camera state after returning from Source page.
  void restoreState(
    EvidencePlaybackSnapshot saved,
    HexGraphCameraController camera,
  ) {
    _cancelAutoTimer();
    _mode = saved.mode;
    _speedMultiplier = saved.speedMultiplier;
    _currentStepIndex =
        _steps.isEmpty ? 0 : saved.stepIndex.clamp(0, _steps.length - 1);
    _isPlaying = saved.isPlaying;
    _controller.value = saved.primitiveProgress.clamp(0.0, 1.0);
    camera.setTransform(
      translation: saved.cameraTranslation,
      scale: saved.cameraScale,
    );
    _recomputeVisualState();
    if (_isPlaying && _shouldAutoAdvance && currentStep != null) {
      _scheduleAutoAdvance(currentStep!);
    }
    notifyListeners();
  }

  bool get _shouldAutoAdvance =>
      _mode == EvidencePlaybackMode.auto || _mode == EvidencePlaybackMode.clean;

  Duration _primitiveDurationFor(EvidenceStep step) {
    if (_reducedMotion) return Duration.zero;
    final baseMs = switch (step.action) {
      EvidenceStepAction.appear => step.targetNodeIds.length > 1
          ? kManimCreateMs +
              (step.targetNodeIds.length - 1) * kManimLaggedStartMs
          : kManimCreateMs,
      EvidenceStepAction.focus => kManimFocusMs,
      EvidenceStepAction.reveal || EvidenceStepAction.refute => kManimTransformMs,
      EvidenceStepAction.overview => kManimOverviewMs,
    };
    final scaledMs = (baseMs / _speedMultiplier).round().clamp(160, 2400);
    return Duration(milliseconds: scaledMs);
  }

  void _moveCameraForStep(EvidenceStep step, {required bool animate}) {
    final camera = _attachedCamera;
    final metrics = _attachedMetrics;
    if (camera == null || metrics == null || _viewportSize.isEmpty) return;

    final frame = computeStepCameraFrame(
      step: step,
      board: _board,
      metrics: metrics,
      viewport: _viewportSize,
      bottomReserve: _mode == EvidencePlaybackMode.clean ? 74.0 : 148.0,
    );

    if (!animate || _reducedMotion) {
      camera.jumpTo(frame.worldCenter, _viewportSize, scale: frame.scale);
      return;
    }

    final moveMs = (kManimCameraMoveMs / _speedMultiplier).round().clamp(260, 820);
    camera.animateTo(
      frame.worldCenter,
      _viewportSize,
      vsync: _vsync,
      duration: Duration(milliseconds: moveMs),
      scale: frame.scale,
      curve: Motion.ease,
    );
  }

  void _handleTick() {
    _recomputeVisualState();
    notifyListeners();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _recomputeVisualState();
      notifyListeners();
      final step = currentStep;
      if (_isPlaying && _shouldAutoAdvance && step != null) {
        _scheduleAutoAdvance(step);
      }
    }
  }

  void _scheduleAutoAdvance(EvidenceStep step) {
    _cancelAutoTimer();
    if (!hasNext) {
      _isPlaying = false;
      notifyListeners();
      return;
    }
    final totalStepMs = computeStepDurationMs(step.caption, step.durationMs);
    final scaledTotalMs = (totalStepMs / _speedMultiplier).round();
    final primMs = _primitiveDurationFor(step).inMilliseconds;
    final holdMs = math.max(250, scaledTotalMs - primMs);
    _autoHoldTimer = Timer(Duration(milliseconds: holdMs), () {
      if (!_isPlaying || !_shouldAutoAdvance) return;
      nextStep();
    });
  }

  void _recomputeVisualState() {
    _visualState = evaluatePlaybackVisualState(
      board: _board,
      steps: _steps,
      stepIndex: _currentStepIndex,
      progress: _controller.value,
    );
  }

  void _cancelAutoTimer() {
    _autoHoldTimer?.cancel();
    _autoHoldTimer = null;
  }

  @override
  void dispose() {
    _cancelAutoTimer();
    _controller.removeListener(_handleTick);
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }
}
