/// Four-layer `RepaintBoundary` Hex Evidence Board viewport built atop
/// [HexGraphCameraController] with +200px culling, 3-tier semantic LOD
/// (`<0.55` / `0.55..1.35` / `>=1.35`), Hex Magnetic Snap drag, LOD 0 cluster
/// dragging, edge hit-testing, and an optional rectangular Tactile Minimap.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/theme/motion.dart';
import '../library/hex_graph/hex_geometry.dart';
import '../library/hex_graph/hex_graph_viewport.dart';
import 'evidence_node_card.dart';
import 'evidence_painters.dart';

/// Interactive 4-layer hexagonal spatial canvas for the Evidence Board.
class EvidenceCanvas extends ConsumerStatefulWidget {
  const EvidenceCanvas({
    super.key,
    required this.boardState,
    required this.camera,
    required this.metrics,
    required this.onTapNode,
    required this.onDoubleTapNode,
    required this.onTapEdge,
    required this.onTapBlank,
    required this.onMoveNodeToHex,
    required this.onMoveCluster,
    required this.onToggleClusterCollapse,
    required this.onTapCluster,
    required this.onQuickCreateAtHex,
    required this.onEmptyHexTapInLinkMode,
    this.onOpenSource,
    this.onAskAi,
    this.onEditNode,
    this.onEditCluster,
    this.extraRightPad = 0.0,
    this.showMinimap = false,
    this.playback,
    this.foreground,
  });

  final EvidenceBoardState boardState;
  final HexGraphCameraController camera;
  final EvidenceWorldMetrics metrics;
  final ValueChanged<EvidenceNode> onTapNode;
  final ValueChanged<EvidenceNode> onDoubleTapNode;
  final ValueChanged<EvidenceEdge> onTapEdge;
  final VoidCallback onTapBlank;
  final void Function(String nodeId, HexCoord target, String? autoClusterId)
      onMoveNodeToHex;
  final void Function(String clusterId, int dq, int dr) onMoveCluster;
  final ValueChanged<String> onToggleClusterCollapse;
  final ValueChanged<EvidenceCluster> onTapCluster;
  final ValueChanged<HexCoord> onQuickCreateAtHex;
  final ValueChanged<HexCoord> onEmptyHexTapInLinkMode;
  final ValueChanged<EvidenceNode>? onOpenSource;
  final ValueChanged<EvidenceNode>? onAskAi;
  final ValueChanged<EvidenceNode>? onEditNode;
  final ValueChanged<EvidenceCluster>? onEditCluster;
  final double extraRightPad;
  final bool showMinimap;
  final EvidencePlaybackVisualState? playback;
  final Widget? foreground;

  @override
  ConsumerState<EvidenceCanvas> createState() => EvidenceCanvasState();
}

class EvidenceCanvasState extends ConsumerState<EvidenceCanvas>
    with TickerProviderStateMixin {
  Offset _startFocal = Offset.zero;
  Offset _startTranslation = Offset.zero;
  double _startScale = 1.0;
  bool _ignoreEdgeGesture = false;

  DateTime? _lastTapAt;
  Offset? _lastTapPos;

  Size? _viewportSize;
  bool _didInitialFrame = false;
  bool _overviewActive = false;

  // Live node drag state
  String? _draggingNodeId;
  HexCoord? _dragGhostHex;
  String? _dragGhostLabel;

  // Live LOD 0 cluster drag state
  String? _draggingClusterId;
  HexCoord? _clusterDragStartHex;
  HexCoord? _clusterDragCurrentHex;

  /// Smoothly frames all placed nodes (Overview Fit-All).
  void fitOverview({bool animate = true}) {
    final viewport = _viewportSize;
    if (viewport == null || viewport.isEmpty) return;
    final content = widget.metrics.contentBounds;
    final availW = math.max(160.0, viewport.width - widget.extraRightPad - 48);
    final availH = math.max(160.0, viewport.height - 140);
    final fitScale = math
        .min(
          availW / math.max(1.0, content.width),
          availH / math.max(1.0, content.height),
        )
        .clamp(kEvidenceMinScale, 1.05);
    final bias = widget.extraRightPad > 0 ? 0.30 : 0.50;
    _overviewActive = true;
    if (animate) {
      widget.camera.animateTo(
        content.center,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.shutter),
        scale: fitScale,
        leftBiasFraction: bias,
        curve: kEndfieldDecel,
      );
    } else {
      widget.camera.jumpTo(
        content.center,
        viewport,
        scale: fitScale,
        leftBiasFraction: bias,
      );
    }
  }

  /// Smoothly centers and zooms onto [worldPoint].
  void focusWorldPoint(
    Offset worldPoint, {
    double? scale,
    bool animate = true,
  }) {
    final viewport = _viewportSize;
    if (viewport == null || viewport.isEmpty) return;
    final bias = widget.extraRightPad > 0 ? 0.30 : 0.50;
    _overviewActive = false;
    if (animate) {
      widget.camera.animateTo(
        worldPoint,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.shutter),
        scale: scale,
        leftBiasFraction: bias,
        curve: kEndfieldDecel,
      );
    } else {
      widget.camera.jumpTo(
        worldPoint,
        viewport,
        scale: scale,
        leftBiasFraction: bias,
      );
    }
  }

  /// Returns the axial hex currently centered in the viewport.
  HexCoord centerHex() {
    final viewport = _viewportSize ?? const Size(400, 700);
    final worldCenter = widget.camera.screenToWorld(
      Offset(
        viewport.width * (widget.extraRightPad > 0 ? 0.30 : 0.50),
        viewport.height * 0.5,
      ),
    );
    return widget.metrics.nearestHex(worldCenter);
  }

  void _handleBlankTap(Offset localPos, Size viewport) {
    final worldPos = widget.camera.screenToWorld(localPos);

    // 1. Check Link Mode empty-hex quick-create-and-link first.
    if (widget.boardState.isLinkMode) {
      final hex = widget.metrics.nearestHex(worldPos);
      widget.onEmptyHexTapInLinkMode(hex);
      return;
    }

    // 2. Check double-tap timing.
    final now = DateTime.now();
    final isDouble = _lastTapAt != null &&
        _lastTapPos != null &&
        now.difference(_lastTapAt!).inMilliseconds <= 300 &&
        (localPos - _lastTapPos!).distance <= 28.0;

    if (isDouble) {
      _lastTapAt = null;
      _lastTapPos = null;
      final tappedHex = widget.metrics.nearestHex(worldPos);
      final placed = widget.boardState.snapshot.placedNodes;
      final occupied = {for (final n in placed) HexCoord(n.hexQ, n.hexR)};
      if (placed.isEmpty) {
        widget.onQuickCreateAtHex(tappedHex);
        return;
      }
      final isNearContent = !occupied.contains(tappedHex) &&
          widget.camera.scale >= 0.85 &&
          widget.camera.scale <= 1.25 &&
          placed.any(
            (n) =>
                (n.hexQ - tappedHex.q).abs() <= 2 &&
                (n.hexR - tappedHex.r).abs() <= 2,
          );
      if (isNearContent) {
        widget.onQuickCreateAtHex(tappedHex);
        return;
      }
      if (_overviewActive || widget.camera.scale < 0.78) {
        focusWorldPoint(worldPos, scale: 1.0);
      } else {
        fitOverview();
      }
      return;
    }

    _lastTapAt = now;
    _lastTapPos = localPos;

    // 3. Edge hit-testing on single tap.
    final hitEdge = _hitTestEdge(worldPos);
    if (hitEdge != null) {
      widget.onTapEdge(hitEdge);
      return;
    }

    widget.onTapBlank();
  }

  EvidenceEdge? _hitTestEdge(Offset worldPos) {
    final snap = widget.boardState.snapshot;
    final nodesById = snap.nodesById;
    final lod = widget.camera.scale < kEvidenceLod0MaxScale
        ? 0
        : (widget.camera.scale >= kEvidenceLod2MinScale ? 2 : 1);
    final cardSize =
        lod == 0 ? const Size(128, 48) : evidenceCardSizeForLod(lod);
    final tolerance = (16.0 / widget.camera.scale).clamp(10.0, 32.0);
    final pairCounts = <String, int>{};

    EvidenceEdge? bestEdge;
    var bestDist = tolerance;
    for (final edge in snap.edges) {
      final from = nodesById[edge.fromNodeId];
      final to = nodesById[edge.toNodeId];
      if (from == null || to == null || !from.isPlaced || !to.isPlaced) {
        continue;
      }
      final pairKey = edge.fromNodeId.compareTo(edge.toNodeId) < 0
          ? '${edge.fromNodeId}|${edge.toNodeId}'
          : '${edge.toNodeId}|${edge.fromNodeId}';
      final pIdx = pairCounts[pairKey] ?? 0;
      pairCounts[pairKey] = pIdx + 1;

      final pts = computeEvidenceEdgePolyline(
        widget.metrics.centerOf(HexCoord(from.hexQ, from.hexR)),
        widget.metrics.centerOf(HexCoord(to.hexQ, to.hexR)),
        cardSize: cardSize,
        parallelIndex: pIdx,
      );
      final d = distanceToPolyline(worldPos, pts);
      if (d < bestDist) {
        bestDist = d;
        bestEdge = edge;
      }
    }
    return bestEdge;
  }

  String? _detectClusterAtHex(HexCoord hex, String movingNodeId) {
    final snap = widget.boardState.snapshot;
    for (final cluster in snap.clusters) {
      final members = [
        for (final n in snap.placedNodes)
          if (n.clusterId == cluster.id && n.id != movingNodeId) n,
      ];
      if (members.isEmpty) {
        if ((cluster.hexQ - hex.q).abs() <= 1 &&
            (cluster.hexR - hex.r).abs() <= 1) {
          return cluster.id;
        }
        continue;
      }
      for (final m in members) {
        final dq = (m.hexQ - hex.q).abs();
        final dr = (m.hexR - hex.r).abs();
        final ds = ((m.hexQ + m.hexR) - (hex.q + hex.r)).abs();
        if (math.max(dq, math.max(dr, ds)) <= 1) {
          return cluster.id;
        }
      }
    }
    return null;
  }

  void _cancelActiveDrags() {
    if (_draggingNodeId != null || _draggingClusterId != null) {
      setState(() {
        _draggingNodeId = null;
        _dragGhostHex = null;
        _dragGhostLabel = null;
        _draggingClusterId = null;
        _clusterDragStartHex = null;
        _clusterDragCurrentHex = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final state = widget.boardState;
    final snap = state.snapshot;
    final contradictionsByEdge = {
      for (final c in state.contradictions) c.edgeId: c,
    };

    // Determine dimmed nodes from active filter or Subgraph Spotlight.
    final spotlightNodes = state.spotlightNodeIds;
    final filteredNodes = state.filteredNodeIds;
    final hasFilter = state.filter.isActive;
    final hasSpotlight = spotlightNodes.isNotEmpty;
    final dimmedNodeIds = <String>{
      for (final n in snap.nodes)
        if ((hasFilter && !filteredNodes.contains(n.id)) ||
            (hasSpotlight && !spotlightNodes.contains(n.id)))
          n.id,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final prevSize = _viewportSize;
        _viewportSize = viewport;

        if (!_didInitialFrame && viewport.width > 0 && viewport.height > 0) {
          _didInitialFrame = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) fitOverview(animate: false);
          });
        } else if (prevSize != null &&
            prevSize != viewport &&
            viewport.width > 0 &&
            viewport.height > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _viewportSize != viewport) return;
            final bias = widget.extraRightPad > 0 ? 0.30 : 0.50;
            final focal = widget.camera.screenToWorld(
              Offset(prevSize.width * bias, prevSize.height * 0.5),
            );
            widget.camera.jumpTo(focal, viewport, leftBiasFraction: bias);
          });
        }

        return Listener(
          onPointerSignal: (signal) {
            if (signal is PointerScrollEvent) {
              final factor = signal.scrollDelta.dy > 0 ? 0.90 : 1.11;
              final nextScale = (widget.camera.scale * factor)
                  .clamp(kEvidenceMinScale, kEvidenceMaxScale);
              final focal = signal.localPosition;
              final worldFocal = widget.camera.screenToWorld(focal);
              final rawT = focal - worldFocal * nextScale;
              final clamped = HexGraphCameraController.clampTranslation(
                rawT,
                nextScale,
                widget.metrics.worldSize,
                viewport,
                extraRightPad: widget.extraRightPad,
              );
              widget.camera.setTransform(
                translation: clamped,
                scale: nextScale,
              );
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _handleBlankTap(details.localPosition, viewport),
            onLongPressStart: (details) {
              if (widget.boardState.isLinkMode) return;
              final worldPos = widget.camera.screenToWorld(details.localPosition);
              final hex = widget.metrics.nearestHex(worldPos);
              final occupied = {
                for (final n in snap.placedNodes) HexCoord(n.hexQ, n.hexR),
              };
              if (!occupied.contains(hex)) {
                HapticFeedback.selectionClick();
                widget.onQuickCreateAtHex(hex);
              }
            },
            onScaleStart: (details) {
              // Preserve leftmost 20px edge for Android system back gesture.
              _ignoreEdgeGesture =
                  details.pointerCount == 1 && details.localFocalPoint.dx < 20.0;
              if (_ignoreEdgeGesture) return;
              if (details.pointerCount >= 2) {
                _cancelActiveDrags();
              }
              _startFocal = details.localFocalPoint;
              _startTranslation = widget.camera.translation;
              _startScale = widget.camera.scale;
            },
            onScaleUpdate: (details) {
              if (_ignoreEdgeGesture) return;
              if (details.pointerCount >= 2) {
                _cancelActiveDrags();
              }
              final nextScale = (_startScale * details.scale)
                  .clamp(kEvidenceMinScale, kEvidenceMaxScale);
              final worldFocal = (_startFocal - _startTranslation) / _startScale;
              final rawTranslation =
                  details.localFocalPoint - worldFocal * nextScale;
              final clamped = HexGraphCameraController.clampTranslation(
                rawTranslation,
                nextScale,
                widget.metrics.worldSize,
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
                  worldSize: widget.metrics.worldSize,
                  viewport: viewport,
                  extraRightPad: widget.extraRightPad,
                );
              }
            },
            child: AnimatedBuilder(
              animation: widget.camera,
              builder: (context, _) {
                final scale = widget.camera.scale;
                final lod = scale < kEvidenceLod0MaxScale
                    ? 0
                    : (scale >= kEvidenceLod2MinScale ? 2 : 1);
                final visibleWorld = widget.camera.visibleWorldRect(
                  viewport,
                  margin: 200.0,
                );

                return ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Layer 1: Static Concrete/Charcoal paper + geological contours + hex micro-dots
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: EvidenceBackdropPainter(
                            theme: theme,
                            scale: scale,
                            hexRadius: widget.metrics.hexRadius,
                            screenOrigin: widget.camera.worldToScreen(
                              widget.metrics.origin,
                            ),
                            translation: widget.camera.translation,
                            showHexGuides: state.isLinkMode ||
                                _draggingNodeId != null ||
                                _draggingClusterId != null,
                          ),
                        ),
                      ),

                      // Layers 2 & 3: World-space fused territories, 5 axial edges & culled cards
                      Positioned.fromRect(
                        rect: Offset.zero & widget.metrics.worldSize,
                        child: Transform(
                          transform: widget.camera.matrix,
                          alignment: Alignment.topLeft,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Layer 2: Fused Hex Territories + 5 Typed Axial Edges + Snap Ghost
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: EvidenceWorldPainter(
                                      theme: theme,
                                      snapshot: snap,
                                      metrics: widget.metrics,
                                      scale: scale,
                                      selectedNodeIds: state.selectedNodeIds,
                                      selectedEdgeId: state.selectedEdgeId,
                                      conflictingEdgeIds:
                                          state.conflictingEdgeIds,
                                      contradictionsByEdgeId:
                                          contradictionsByEdge,
                                      dimmedNodeIds: dimmedNodeIds,
                                      linkSourceNodeId: state.linkSourceNodeId,
                                      ghostHex: _dragGhostHex ??
                                          _clusterDragCurrentHex,
                                      ghostHexLabel: _dragGhostLabel,
                                      playback: widget.playback,
                                    ),
                                  ),
                                ),
                              ),

                              // Layer 3A: Cluster Nameplates (always in LOD 0 or collapsed; header ridge in LOD 1/2)
                              ..._buildClusterNameplates(
                                snap: snap,
                                state: state,
                                lod: lod,
                                visibleWorld: visibleWorld,
                              ),

                              // Layer 3B: Culled Individual Node Cards (completely unmounted in LOD 0!)
                              if (lod >= 1)
                                ..._buildNodeCards(
                                  snap: snap,
                                  state: state,
                                  lod: lod,
                                  visibleWorld: visibleWorld,
                                  dimmedNodeIds: dimmedNodeIds,
                                ),
                            ],
                          ),
                        ),
                      ),

                      // Optional crisp rectangular Tactile Minimap
                      if (widget.showMinimap)
                        Positioned(
                          left: 12,
                          bottom: 76 + MediaQuery.viewPaddingOf(context).bottom,
                          child: _EvidenceMinimap(
                            theme: theme,
                            snapshot: snap,
                            metrics: widget.metrics,
                            camera: widget.camera,
                            viewport: viewport,
                            onTeleport: (worldPt) =>
                                focusWorldPoint(worldPt, animate: false),
                          ),
                        ),

                      // Layer 4: Foreground HUD / Playback controls slot
                      if (widget.foreground != null) widget.foreground!,
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildClusterNameplates({
    required EvidenceBoardSnapshot snap,
    required EvidenceBoardState state,
    required int lod,
    required Rect visibleWorld,
  }) {
    final widgets = <Widget>[];
    final conflictingNodes = state.conflictingNodeIds;

    for (final cluster in snap.clusters) {
      final members = [
        for (final n in snap.placedNodes)
          if (n.clusterId == cluster.id) n,
      ];
      final anchor = (lod == 0 || cluster.isCollapsed)
          ? evidenceClusterWorldCenter(snap, cluster, widget.metrics)
          : evidenceClusterHeaderWorldPos(snap, cluster, widget.metrics);

      final approxRect = Rect.fromCenter(center: anchor, width: 280, height: 64);
      if (!visibleWorld.overlaps(approxRect)) continue;

      final conflictCount =
          members.where((m) => conflictingNodes.contains(m.id)).length;
      final isRecentlyUpdated = cluster.updatedAt != null &&
          DateTime.now().difference(cluster.updatedAt!).inHours < 24;

      Widget nameplate = EvidenceClusterNameplateCard(
        key: ValueKey('cluster-plate-${cluster.id}'),
        cluster: cluster,
        nodeCount: members.length,
        conflictCount: conflictCount,
        compact: lod >= 1 && !cluster.isCollapsed,
        isUpdated: isRecentlyUpdated && conflictCount == 0,
        onTap: () {
          if (lod == 0) {
            focusWorldPoint(anchor, scale: 0.95);
          } else {
            widget.onTapCluster(cluster);
          }
        },
        onToggleCollapse: () => widget.onToggleClusterCollapse(cluster.id),
        onLongPress: widget.onEditCluster == null
            ? null
            : () => widget.onEditCluster!(cluster),
      );

      // In LOD 0, allow atomic dragging of the entire cluster by its nameplate.
      if (lod == 0) {
        nameplate = GestureDetector(
          onPanStart: (details) {
            HapticFeedback.selectionClick();
            final box = context.findRenderObject() as RenderBox?;
            final local = box == null
                ? details.globalPosition
                : box.globalToLocal(details.globalPosition);
            final worldPt = widget.camera.screenToWorld(local);
            final startHex = widget.metrics.nearestHex(worldPt);
            setState(() {
              _draggingClusterId = cluster.id;
              _clusterDragStartHex = startHex;
              _clusterDragCurrentHex = startHex;
              _dragGhostLabel = '移动簇「${cluster.title}」';
            });
          },
          onPanUpdate: (details) {
            if (_draggingClusterId != cluster.id) return;
            final box = context.findRenderObject() as RenderBox?;
            final local = box == null
                ? details.globalPosition
                : box.globalToLocal(details.globalPosition);
            final worldPt = widget.camera.screenToWorld(local);
            final nextHex = widget.metrics.nearestHex(worldPt);
            if (nextHex != _clusterDragCurrentHex) {
              setState(() => _clusterDragCurrentHex = nextHex);
            }
          },
          onPanEnd: (_) {
            if (_draggingClusterId != cluster.id) return;
            final start = _clusterDragStartHex;
            final end = _clusterDragCurrentHex;
            _cancelActiveDrags();
            if (start != null && end != null && start != end) {
              widget.onMoveCluster(
                cluster.id,
                end.q - start.q,
                end.r - start.r,
              );
            }
          },
          onPanCancel: _cancelActiveDrags,
          child: nameplate,
        );
      }

      widgets.add(
        Positioned(
          key: ValueKey('cluster-pos-${cluster.id}'),
          left: anchor.dx - 116,
          top: anchor.dy - 26,
          child: nameplate,
        ),
      );
    }
    return widgets;
  }

  List<Widget> _buildNodeCards({
    required EvidenceBoardSnapshot snap,
    required EvidenceBoardState state,
    required int lod,
    required Rect visibleWorld,
    required Set<String> dimmedNodeIds,
  }) {
    final collapsedClusterIds = {
      for (final c in snap.clusters)
        if (c.isCollapsed) c.id,
    };
    final cardSize = evidenceCardSizeForLod(lod);
    final conflictingNodes = state.conflictingNodeIds;
    final pb = widget.playback;
    final widgets = <Widget>[];

    for (final node in snap.placedNodes) {
      if (node.clusterId != null &&
          collapsedClusterIds.contains(node.clusterId)) {
        continue;
      }
      if (pb != null && !pb.isNodeVisible(node.id)) continue;

      final isBeingDragged = _draggingNodeId == node.id;
      final coord = (isBeingDragged && _dragGhostHex != null)
          ? _dragGhostHex!
          : HexCoord(node.hexQ, node.hexR);
      final center = widget.metrics.centerOf(coord);
      final rect = Rect.fromCenter(
        center: center,
        width: cardSize.width,
        height: cardSize.height,
      );
      if (!visibleWorld.overlaps(rect)) continue;

      final isSelected = state.selectedNodeIds.contains(node.id);
      final isLinkSource = state.linkSourceNodeId == node.id;
      final isLinkTarget = state.isLinkMode && !isLinkSource;
      final isPbDimmed = pb != null &&
          pb.isActive &&
          pb.activeNodeIds.isNotEmpty &&
          !pb.activeNodeIds.contains(node.id);
      final isDimmed = isPbDimmed || dimmedNodeIds.contains(node.id);

      Widget card = EvidenceNodeCard(
        key: ValueKey('node-card-${node.id}'),
        node: node,
        lod: lod,
        supportingCount: snap.supportingCountFor(node.id),
        contradictingCount: snap.contradictingCountFor(node.id),
        selected: isSelected,
        hasConflict: conflictingNodes.contains(node.id),
        dimmed: isDimmed,
        isLinkSource: isLinkSource,
        isLinkTarget: isLinkTarget,
        isDragging: isBeingDragged,
        appearProgress: pb?.nodeAppearProgress[node.id] ?? 1.0,
        transformProgress: pb?.transformNodeId == node.id
            ? pb?.transformProgress
            : null,
        isRefuteTransform:
            pb?.transformNodeId == node.id && (pb?.isRefuteTransform ?? false),
        onTap: () => widget.onTapNode(node),
        onDoubleTap: () {
          focusWorldPoint(center, scale: 1.5);
          widget.onDoubleTapNode(node);
        },
        onOpenSource:
            widget.onOpenSource == null ? null : () => widget.onOpenSource!(node),
        onAskAi: widget.onAskAi == null ? null : () => widget.onAskAi!(node),
        onEdit: widget.onEditNode == null ? null : () => widget.onEditNode!(node),
      );

      // Long-press drag with Hex Magnetic Snap ghost preview.
      if (!state.isLinkMode && (pb == null || !pb.isActive)) {
        card = GestureDetector(
          onLongPressStart: (_) {
            HapticFeedback.selectionClick();
            setState(() {
              _draggingNodeId = node.id;
              _dragGhostHex = HexCoord(node.hexQ, node.hexR);
              _dragGhostLabel = '(${node.hexQ}, ${node.hexR})';
            });
          },
          onLongPressMoveUpdate: (details) {
            if (_draggingNodeId != node.id) return;
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(details.globalPosition);
            final worldPt = widget.camera.screenToWorld(local);
            final targetHex = widget.metrics.nearestHex(worldPt);
            if (targetHex != _dragGhostHex) {
              HapticFeedback.selectionClick();
              setState(() {
                _dragGhostHex = targetHex;
                _dragGhostLabel = '(${targetHex.q}, ${targetHex.r})';
              });
            }
          },
          onLongPressEnd: (_) {
            if (_draggingNodeId != node.id) return;
            final target = _dragGhostHex;
            _cancelActiveDrags();
            if (target != null &&
                (target.q != node.hexQ || target.r != node.hexR)) {
              final autoCluster = _detectClusterAtHex(target, node.id);
              widget.onMoveNodeToHex(node.id, target, autoCluster);
            }
          },
          onLongPressCancel: _cancelActiveDrags,
          child: card,
        );
      }

      widgets.add(
        Positioned(
          key: ValueKey('node-pos-${node.id}'),
          left: rect.left,
          top: rect.top,
          child: card,
        ),
      );
    }

    return widgets;
  }
}

/// Crisp rectangular Tactile Minimap (zero rounded corners) showing placed hex
/// nodes and the current viewport reticle; tap or drag inside to teleport.
class _EvidenceMinimap extends StatelessWidget {
  const _EvidenceMinimap({
    required this.theme,
    required this.snapshot,
    required this.metrics,
    required this.camera,
    required this.viewport,
    required this.onTeleport,
  });

  final AppThemeTokens theme;
  final EvidenceBoardSnapshot snapshot;
  final EvidenceWorldMetrics metrics;
  final HexGraphCameraController camera;
  final Size viewport;
  final ValueChanged<Offset> onTeleport;

  static const Size _size = Size(132, 86);

  Offset _miniToWorld(Offset local) {
    final bounds = metrics.contentBounds.inflate(metrics.hexRadius * 2);
    final fx = (local.dx / _size.width).clamp(0.0, 1.0);
    final fy = (local.dy / _size.height).clamp(0.0, 1.0);
    return Offset(
      bounds.left + bounds.width * fx,
      bounds.top + bounds.height * fy,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('evidence-minimap'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => onTeleport(_miniToWorld(d.localPosition)),
      onPanUpdate: (d) => onTeleport(_miniToWorld(d.localPosition)),
      child: Container(
        width: _size.width,
        height: _size.height,
        decoration: ShapeDecoration(
          color: theme.cardSurface.withValues(alpha: 0.92),
          shape: CutBorder.br(
            6,
            side: BorderSide(color: theme.cardBorder, width: 1.2),
          ),
        ),
        child: CustomPaint(
          painter: _MinimapPainter(
            theme: theme,
            snapshot: snapshot,
            metrics: metrics,
            visibleWorld: camera.visibleWorldRect(viewport),
          ),
        ),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  const _MinimapPainter({
    required this.theme,
    required this.snapshot,
    required this.metrics,
    required this.visibleWorld,
  });

  final AppThemeTokens theme;
  final EvidenceBoardSnapshot snapshot;
  final EvidenceWorldMetrics metrics;
  final Rect visibleWorld;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = metrics.contentBounds.inflate(metrics.hexRadius * 2);
    if (bounds.width <= 0 || bounds.height <= 0) return;

    Offset map(Offset world) => Offset(
          ((world.dx - bounds.left) / bounds.width) * size.width,
          ((world.dy - bounds.top) / bounds.height) * size.height,
        );

    final dotPaint = Paint()..color = theme.textPrimary;
    for (final n in snapshot.placedNodes) {
      final p = map(metrics.centerOf(HexCoord(n.hexQ, n.hexR)));
      canvas.drawRect(Rect.fromCenter(center: p, width: 4, height: 4), dotPaint);
    }

    final tl = map(visibleWorld.topLeft);
    final br = map(visibleWorld.bottomRight);
    final viewRect = Rect.fromPoints(tl, br).intersect(Offset.zero & size);
    canvas.drawRect(
      viewRect,
      Paint()..color = theme.accentPrimary.withValues(alpha: 0.16),
    );
    canvas.drawRect(
      viewRect,
      Paint()
        ..color = theme.trace
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter old) =>
      old.snapshot != snapshot ||
      old.visibleWorld != visibleWorld ||
      old.theme.isDark != theme.isDark;
}
