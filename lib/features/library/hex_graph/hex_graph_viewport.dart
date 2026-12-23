import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/theme/motion.dart';
import 'hex_graph_painters.dart';

const minGraphScale = 0.35;
const maxGraphScale = 3.5;

/// Camera controller for 2D pan/zoom over a hexagonal graph canvas.
///
/// Screen coordinates map from world coordinates as:
/// `screen = world * scale + translation`.
class HexGraphCameraController extends ChangeNotifier {
  HexGraphCameraController({
    Offset initialTranslation = Offset.zero,
    double initialScale = 1.0,
  })  : _translation = initialTranslation,
        _scale = initialScale;

  Offset _translation;
  double _scale;
  AnimationController? _anim;

  /// A pinned row header can limit rightward panning in overview mode.
  double? maxPanX;
  Offset _limitPan(Offset value) =>
      Offset(math.min(value.dx, maxPanX ?? double.infinity), value.dy);

  Offset get translation => _translation;
  double get scale => _scale;

  Matrix4 get matrix => Matrix4.identity()
    ..translateByDouble(_translation.dx, _translation.dy, 0.0, 1.0)
    ..scaleByDouble(_scale, _scale, 1.0, 1.0);

  Offset worldToScreen(Offset world) => Offset(
      world.dx * _scale + _translation.dx, world.dy * _scale + _translation.dy,);

  Offset screenToWorld(Offset screen) => Offset(
      (screen.dx - _translation.dx) / _scale,
      (screen.dy - _translation.dy) / _scale,);

  Rect visibleWorldRect(Size viewport, {double margin = 0}) {
    final tl = screenToWorld(Offset(-margin, -margin));
    final br = screenToWorld(
      Offset(viewport.width + margin, viewport.height + margin),
    );
    return Rect.fromPoints(tl, br);
  }

  void setTransform({required Offset translation, required double scale}) {
    _stopAnim();
    _translation = _limitPan(translation);
    _scale = scale;
    notifyListeners();
  }

  void jumpTo(
    Offset worldCenter,
    Size viewport, {
    double? scale,
    double leftBiasFraction = 0.5,
  }) {
    _stopAnim();
    final targetScale = scale ?? _scale;
    _scale = targetScale;
    _translation = _limitPan(Offset(
      viewport.width * leftBiasFraction - worldCenter.dx * targetScale,
      viewport.height * 0.5 - worldCenter.dy * targetScale,
    ),);
    notifyListeners();
  }

  void animateTo(
    Offset worldCenter,
    Size viewport, {
    required TickerProvider vsync,
    required Duration duration,
    double? scale,
    double leftBiasFraction = 0.5,
    Curve curve = Motion.snap,
  }) {
    final targetScale = scale ?? _scale;
    final targetTranslation = Offset(
      viewport.width * leftBiasFraction - worldCenter.dx * targetScale,
      viewport.height * 0.5 - worldCenter.dy * targetScale,
    );
    if (duration == Duration.zero) {
      jumpTo(
        worldCenter,
        viewport,
        scale: targetScale,
        leftBiasFraction: leftBiasFraction,
      );
      return;
    }
    _animateRaw(
      targetTranslation: targetTranslation,
      targetScale: targetScale,
      vsync: vsync,
      duration: duration,
      curve: curve,
    );
  }

  void animateCoast(
    Offset deltaTranslation, {
    required TickerProvider vsync,
    required Duration duration,
    required Size worldSize,
    required Size viewport,
    double extraRightPad = 0.0,
  }) {
    if (duration == Duration.zero || deltaTranslation.distance < 2.0) return;
    final rawTarget = _translation + deltaTranslation;
    final clamped = clampTranslation(
      rawTarget,
      _scale,
      worldSize,
      viewport,
      extraRightPad: extraRightPad,
    );
    _animateRaw(
      targetTranslation: _limitPan(clamped),
      targetScale: _scale,
      vsync: vsync,
      duration: duration,
      curve: Motion.snap,
    );
  }

  void _animateRaw({
    required Offset targetTranslation,
    required double targetScale,
    required TickerProvider vsync,
    required Duration duration,
    required Curve curve,
  }) {
    _stopAnim();
    final startT = _translation;
    final startS = _scale;
    final ctrl = AnimationController(vsync: vsync, duration: duration);
    final curved = CurvedAnimation(parent: ctrl, curve: curve);
    ctrl.addListener(() {
      final t = curved.value;
      _translation = Offset.lerp(startT, targetTranslation, t)!;
      _scale = startS + (targetScale - startS) * t;
      notifyListeners();
    });
    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_anim == ctrl) {
          _anim = null;
          ctrl.dispose();
        }
      }
    });
    _anim = ctrl;
    ctrl.forward();
  }

  static Offset clampTranslation(
    Offset t,
    double s,
    Size worldSize,
    Size viewport, {
    double extraRightPad = 0.0,
  }) {
    final scaledW = worldSize.width * s;
    final scaledH = worldSize.height * s;
    const padX = 140.0;
    const padY = 90.0;
    final minX =
        math.min(padX, viewport.width - extraRightPad - scaledW - padX);
    final maxX = math.max(padX, viewport.width - scaledW + padX);
    final minY = math.min(padY, viewport.height - scaledH - padY);
    final maxY = math.max(padY, viewport.height - scaledH + padY);
    return Offset(t.dx.clamp(minX, maxX), t.dy.clamp(minY, maxY));
  }

  void _stopAnim() {
    _anim?.stop();
    _anim?.dispose();
    _anim = null;
  }

  @override
  void dispose() {
    _stopAnim();
    super.dispose();
  }
}

/// Interactive pan/zoom canvas with isolated `RepaintBoundary` layers for the
/// hexagonal dot-paper backdrop and vector graph edges, plus viewport culling
/// for positioned node widgets.
class HexGraphViewport extends StatefulWidget {
  const HexGraphViewport({
    super.key,
    required this.camera,
    required this.worldSize,
    required this.hexRadius,
    required this.hexOrigin,
    required this.worldPainter,
    required this.itemBounds,
    required this.itemBuilder,
    this.minScale = minGraphScale,
    this.maxScale = maxGraphScale,
    this.foreground,
    this.revealNodes = false,
    this.onRotate,
    this.onTapBlank,
    this.onDoubleTapReset,
    this.cullMargin = 160.0,
    this.extraRightPad = 0.0,
  });

  final HexGraphCameraController camera;
  final Size worldSize;
  final double hexRadius;
  final Offset hexOrigin;
  final CustomPainter worldPainter;
  final List<Rect> itemBounds;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double minScale;
  final double maxScale;
  final Widget? foreground;
  final bool revealNodes;
  final VoidCallback? onRotate;
  final VoidCallback? onTapBlank;
  final VoidCallback? onDoubleTapReset;
  final double cullMargin;
  final double extraRightPad;

  @override
  State<HexGraphViewport> createState() => _HexGraphViewportState();
}

class _HexGraphViewportState extends State<HexGraphViewport>
    with TickerProviderStateMixin {
  Offset _startFocal = Offset.zero;
  Offset _startTranslation = Offset.zero;
  double _startScale = 1.0;
  bool _ignoreEdgeGesture = false;
  DateTime? _lastTapAt;
  Offset? _lastTapPos;

  late final _reveal = AnimationController(vsync: this);
  Size? _previousSize;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.revealNodes || Motion.reduced(context)) {
      _reveal.value = 1;
    } else if (_reveal.isDismissed) {
      _reveal.duration = Motion.shutter;
      _reveal.forward();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  Widget _node(BuildContext context, int i, Size viewport) {
    final child = widget.itemBuilder(context, i);
    if (_reveal.isCompleted) return child;
    final point = widget.camera.worldToScreen(widget.itemBounds[i].center);
    final distance = (point - viewport.center(Offset.zero)).distance;
    final delay = (distance / viewport.longestSide).clamp(0.0, 0.48);
    final progress = _reveal.drive(
      CurveTween(
        curve: Interval(delay, delay + 0.52, curve: Motion.ease),
      ),
    );
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween(begin: 0.72, end: 1.0)),
        child: child,
      ),
    );
  }

  void _handleTap(Offset pos, Size viewport) {
    final now = DateTime.now();
    final isDouble = _lastTapAt != null &&
        _lastTapPos != null &&
        now.difference(_lastTapAt!).inMilliseconds <= 280 &&
        (pos - _lastTapPos!).distance <= 28.0;
    if (isDouble) {
      _lastTapAt = null;
      _lastTapPos = null;
      // Undo the first tap's HUD toggle before resetting camera.
      widget.onTapBlank?.call();
      if (widget.onDoubleTapReset != null) {
        widget.onDoubleTapReset!();
      } else {
        widget.camera.animateTo(
          Offset(widget.worldSize.width * 0.5, widget.worldSize.height * 0.5),
          viewport,
          vsync: this,
          duration: Motion.of(context, Motion.shutterOut),
          scale: 1.0,
        );
      }
      return;
    }
    _lastTapAt = now;
    _lastTapPos = pos;
    widget.onTapBlank?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final previous = _previousSize;
        _previousSize = viewport;
        if (previous != null && previous != viewport) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _previousSize != viewport) return;
            if ((previous.aspectRatio > 1) != (viewport.aspectRatio > 1) &&
                widget.onRotate != null) {
              widget.onRotate!();
              return;
            }
            final bias = widget.extraRightPad > 0 ? 0.30 : 0.50;
            final focal = widget.camera.screenToWorld(
              Offset(previous.width * bias, previous.height * 0.5),
            );
            widget.camera.jumpTo(focal, viewport, leftBiasFraction: bias);
          });
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details.localPosition, viewport),
          onScaleStart: (details) {
            // Preserve leftmost 20px edge for Android system back gesture.
            _ignoreEdgeGesture =
                details.pointerCount == 1 && details.localFocalPoint.dx < 20.0;
            if (_ignoreEdgeGesture) return;
            _startFocal = details.localFocalPoint;
            _startTranslation = widget.camera.translation;
            _startScale = widget.camera.scale;
          },
          onScaleUpdate: (details) {
            if (_ignoreEdgeGesture) return;
            final nextScale = (_startScale * details.scale)
                .clamp(widget.minScale, widget.maxScale);
            final worldFocal = (_startFocal - _startTranslation) / _startScale;
            final rawTranslation =
                details.localFocalPoint - worldFocal * nextScale;
            final clamped = HexGraphCameraController.clampTranslation(
              rawTranslation,
              nextScale,
              widget.worldSize,
              viewport,
              extraRightPad: widget.extraRightPad,
            );
            widget.camera.setTransform(
              translation: clamped,
              scale: nextScale,
            );
          },
          onScaleEnd: (details) {
            if (_ignoreEdgeGesture) return;
            final v = details.velocity.pixelsPerSecond;
            if (v.distance > 120) {
              final coast = Offset(
                (v.dx * 0.14).clamp(-220.0, 220.0),
                (v.dy * 0.14).clamp(-140.0, 140.0),
              );
              widget.camera.animateCoast(
                coast,
                vsync: this,
                duration: Motion.of(context, Motion.shutterOut),
                worldSize: widget.worldSize,
                viewport: viewport,
                extraRightPad: widget.extraRightPad,
              );
            }
          },
          child: AnimatedBuilder(
            animation: widget.camera,
            builder: (context, _) {
              final visible = widget.camera.visibleWorldRect(
                viewport,
                margin: widget.cullMargin,
              );
              return ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Layer 1: Full-bleed hexagonal dot-grid paper synced to camera
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: HexDotPaperBackdrop(
                          scale: widget.camera.scale,
                          radius: widget.hexRadius * widget.camera.scale,
                          origin: widget.camera.worldToScreen(widget.hexOrigin),
                        ),
                      ),
                    ),
                    // Layer 2: World-space vector edges + culled node widgets
                    // Tight viewport constraints would truncate both routing and hit tests.
                    Positioned.fromRect(
                      rect: Offset.zero & widget.worldSize,
                      child: Transform(
                        transform: widget.camera.matrix,
                        alignment: Alignment.topLeft,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(
                                child:
                                    CustomPaint(painter: widget.worldPainter),
                              ),
                            ),
                            for (var i = 0; i < widget.itemBounds.length; i++)
                              if (visible.overlaps(widget.itemBounds[i]))
                                Positioned(
                                  key: ValueKey(i),
                                  left: widget.itemBounds[i].left,
                                  top: widget.itemBounds[i].top,
                                  child: _node(context, i, viewport),
                                ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.foreground != null) widget.foreground!,
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
