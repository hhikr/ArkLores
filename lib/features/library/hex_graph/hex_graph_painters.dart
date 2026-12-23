import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/motion.dart';
import '../../../shared/widgets/press_feedback.dart';
import 'hex_geometry.dart';

// ─── Shared Graph Data Models ────────────────────────────────────────────────

class MacroClusterSpec {
  const MacroClusterSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.cells,
    required this.strokeColor,
    required this.fillColor,
    required this.watermark,
    this.watermarkCenter,
    required this.labelPos,
    this.badgeText = '*UPDATED',
    this.isHighlighted = false,
    this.isDimmed = false,
    this.isParallel = false,
    this.largeLabel = false,
    this.compactLabel = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final int count;
  final List<HexCoord> cells;
  final Color strokeColor;
  final Color fillColor;
  final String watermark;
  final Offset? watermarkCenter;
  final Offset labelPos;
  final String badgeText;
  final bool isHighlighted;
  final bool isDimmed;
  final bool isParallel;
  final bool largeLabel;
  final bool compactLabel;
}

class MacroEdgeSpec {
  const MacroEdgeSpec({
    required this.fromCluster,
    required this.toCluster,
    this.active = false,
    this.dimmed = false,
    this.directed = false,
    this.bidirectional = false,
    this.dashed = false,
  });

  final String fromCluster;
  final String toCluster;
  final bool active;
  final bool dimmed;
  final bool directed;
  final bool bidirectional;
  final bool dashed;
}

class HexMacroGraphData {
  const HexMacroGraphData({
    required this.clusters,
    required this.edges,
    required this.worldSize,
    required this.radius,
    required this.origin,
  });

  final List<MacroClusterSpec> clusters;
  final List<MacroEdgeSpec> edges;
  final Size worldSize;
  final double radius;
  final Offset origin;
}

class PhaseHeaderSpec {
  const PhaseHeaderSpec({
    required this.left,
    required this.right,
    required this.label,
    required this.accent,
  });

  final double left;
  final double right;
  final String label;
  final Color accent;
}

class MicroNodeSpec {
  const MicroNodeSpec({
    required this.id,
    required this.code,
    required this.title,
    required this.pos,
    this.artKey,
    this.isMystery = false,
    this.badge,
    this.selected = false,
    this.highlighted = true,
    this.isBranchPortal = false,
    this.branchTag,
  });

  final String id;
  final String code;
  final String title;
  final Offset pos;
  final String? artKey;
  final bool isMystery;
  final String? badge;
  final bool selected;
  final bool highlighted;
  final bool isBranchPortal;
  final String? branchTag;

  Rect get cardBounds {
    if (isBranchPortal) {
      return Rect.fromCenter(center: pos, width: 128, height: 48);
    }
    const stripWidth = 102.0;
    return Rect.fromLTWH(
      pos.dx - stripWidth / 2,
      pos.dy - 41,
      stripWidth,
      90,
    );
  }
}

class MicroEdgeSpec {
  const MicroEdgeSpec(
    this.fromId,
    this.toId, {
    this.active = false,
    this.dimmed = false,
    this.dashed = false,
    this.directed = false,
  });

  final String fromId;
  final String toId;
  final bool active;
  final bool dimmed;
  final bool dashed;
  final bool directed;
}

class HexMicroGraphData {
  const HexMicroGraphData({
    required this.nodes,
    required this.edges,
    required this.phases,
    required this.worldSize,
    required this.radius,
    required this.origin,
    this.watermark = '',
  });

  final List<MicroNodeSpec> nodes;
  final List<MicroEdgeSpec> edges;
  final List<PhaseHeaderSpec> phases;
  final Size worldSize;
  final double radius;
  final Offset origin;
  final String watermark;
}

// ─── Hexagonal Dot-Grid Paper Backdrop ───────────────────────────────────────

class HexDotPaperBackdrop extends CustomPainter {
  const HexDotPaperBackdrop({
    required this.scale,
    required this.radius,
    required this.origin,
  });

  final double radius;
  final Offset origin;
  final double scale;

  double get dotOpacity => ((scale - 2.0) / 0.5).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final bgShader = ui.Gradient.radial(
      Offset(size.width * 0.48, size.height * 0.48),
      size.width * 0.72,
      const [
        Color(0xFFC8CCD2),
        Color(0xFFA4AAB2),
        Color(0xFF868D96),
      ],
      const [0.0, 0.56, 1.0],
    );
    canvas.drawRect(Offset.zero & size, Paint()..shader = bgShader);

    if (dotOpacity == 0) return;

    // Two horizontal tips per cell cover every vertex once. Avoid building
    // the routing graph for the moving backdrop on every gesture frame.
    final dx = radius * 1.5;
    final dy = radius * math.sqrt(3);
    final darkDot = Paint()
      ..color = const Color(0xFF141518).withValues(alpha: 0.24 * dotOpacity)
      ..style = PaintingStyle.fill;
    final lightHighlight = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.20 * dotOpacity)
      ..style = PaintingStyle.fill;

    for (var col = ((-origin.dx - radius) / dx).floor();
        col <= ((size.width - origin.dx + radius) / dx).ceil();
        col++) {
      final x = origin.dx + col * dx;
      final y0 = (origin.dy + (col.isOdd ? dy / 2 : 0)) % dy;
      for (var y = y0 - dy; y < size.height + 2; y += dy) {
        for (final px in [x - radius, x + radius]) {
          canvas.drawRect(Rect.fromLTWH(px - 1, y - 1, 2, 2), darkDot);
          canvas.drawRect(Rect.fromLTWH(px - 1, y - 1, 1, 1), lightHighlight);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant HexDotPaperBackdrop oldDelegate) =>
      oldDelegate.dotOpacity != dotOpacity ||
      (dotOpacity > 0 && (oldDelegate.radius != radius || oldDelegate.origin != origin));
}

// ─── Macro Fused Hex Clusters & Strict Center-Exit Edge Painter ──────────────

class MacroCenterLinkedHexPainter extends CustomPainter {
  const MacroCenterLinkedHexPainter({
    required this.clusters,
    required this.edges,
    required this.radius,
    required this.origin,
  });

  final List<MacroClusterSpec> clusters;
  final List<MacroEdgeSpec> edges;
  final double radius;
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    final clusterCenters = {
      for (final c in clusters) c.id: hexClusterCenter(c.cells, radius, origin),
    };
    for (final c in clusters) {
      final alphaScale = c.isDimmed ? 0.38 : 1.0;
      final cellSet = c.cells.toSet();
      final fillPath = Path();
      for (final h in c.cells) {
        fillPath.addPolygon(
            hexVertices(hexCenter(h, radius, origin), radius), true,);
      }
      canvas.drawPath(
        fillPath,
        Paint()
          ..color = c.fillColor.withValues(alpha: c.fillColor.a * alphaScale)
          ..style = PaintingStyle.fill,
      );

      canvas.save();
      canvas.clipPath(fillPath);
      final bounds = fillPath.getBounds();
      final dotPaint = Paint()
        ..color = c.strokeColor.withValues(alpha: 0.22 * alphaScale)
        ..style = PaintingStyle.fill;
      const pitch = 5.0;
      for (var y = bounds.top; y < bounds.bottom; y += pitch) {
        for (var x = bounds.left; x < bounds.right; x += pitch) {
          canvas.drawRect(Rect.fromLTWH(x, y, 1.25, 1.25), dotPaint);
        }
      }
      if (c.isParallel) {
        final hatchPaint = Paint()
          ..color = const Color(0xFF141414).withValues(alpha: 0.24 * alphaScale)
          ..strokeWidth = 1.4;
        for (var d = bounds.left - bounds.height;
            d < bounds.right + bounds.height;
            d += 8) {
          canvas.drawLine(
            Offset(d, bounds.bottom),
            Offset(d + bounds.height, bounds.top),
            hatchPaint,
          );
        }
      }
      final center = c.watermarkCenter ?? clusterCenters[c.id]!.translate(0, -6);
      final wmPainter = TextPainter(
        text: TextSpan(
          text: c.watermark,
          style: sairaStyle(
            size: c.cells.length >= 5 ? 24 : 16,
            weight: 800,
            width: 110,
            color: const Color(0xFFFFFFFF).withValues(alpha: 0.34 * alphaScale),
            spacing: 0.08,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      wmPainter.paint(
        canvas,
        center - Offset(wmPainter.width / 2, wmPainter.height / 2),
      );
      canvas.restore();

      final outerPaint = Paint()
        ..color = c.strokeColor
            .withValues(alpha: (c.isHighlighted ? 0.94 : 0.78) * alphaScale)
        ..strokeWidth = c.isHighlighted ? 1.8 : 1.4
        ..style = PaintingStyle.stroke;

      for (final h in c.cells) {
        final verts = hexVertices(hexCenter(h, radius, origin), radius);
        for (var i = 0; i < 6; i++) {
          final nb = HexCoord(
            h.q + hexNeighborDirs[i].q,
            h.r + hexNeighborDirs[i].r,
          );
          if (!cellSet.contains(nb)) {
            canvas.drawLine(verts[i], verts[(i + 1) % 6], outerPaint);
          }
        }
      }
    }

    // Pinned storyline clusters have no edges to route.
    if (edges.isEmpty) return;
    final graph = HexVertexGraph(
      radius: radius,
      origin: origin,
      bounds: size,
    );
    final clusterMap = {for (final c in clusters) c.id: c};
    final interiorVerts = <String>{};
    final allClusterVerts = <String>{};
    final allClusterEdges = <String>{};

    for (final c in clusters) {
      interiorVerts.addAll(graph.interiorVerticesOf(c.cells));
      allClusterVerts.addAll(graph.allVerticesOf(c.cells));
      allClusterEdges.addAll(graph.allClusterEdgesOf(c.cells));
    }

    // Keep routes clear of the names, including text extending beyond small clusters.
    for (final c in clusters) {
      final label = (c.labelPos &
              Size(c.largeLabel ? 120 : (c.compactLabel ? 96 : 106), 54))
          .inflate(3);
      for (final entry in graph.positions.entries) {
        if (label.contains(entry.value)) allClusterVerts.add(entry.key);
      }
    }
    for (final e in edges) {
      final ca = clusterMap[e.fromCluster];
      final cb = clusterMap[e.toCluster];
      if (ca == null || cb == null) continue;
      final centerA = clusterCenters[e.fromCluster]!;
      final centerB = clusterCenters[e.toCluster]!;

      final startKey =
          graph.centerAlignedPort(ca.cells, centerA, centerB, allClusterEdges);
      final goalKey =
          graph.centerAlignedPort(cb.cells, centerB, centerA, allClusterEdges);

      final pts = graph.findHexEdgePath(
        startKey,
        goalKey,
        hardBlockedVerts: interiorVerts,
        blockedEdges: allClusterEdges,
        softAvoidVerts: allClusterVerts,
      );
      final path = polylinePath(pts);

      final baseColor = e.dashed
          ? HexLinePalette.muted
          : (e.active ? HexLinePalette.active : HexLinePalette.normal);
      final color = e.dimmed
          ? baseColor.withValues(alpha: baseColor.a * 0.38)
          : baseColor;
      final w = e.active ? 2.5 : 1.4;

      if (e.dashed) {
        drawDashedPolyline(
          canvas,
          pts,
          Paint()
            ..color = color
            ..strokeWidth = 1.35
            ..style = PaintingStyle.stroke,
        );
      } else {
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = w
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.miter,
        );
      }

      if (e.directed || e.bidirectional) {
        drawPolylineChevron(
          canvas,
          pts,
          e.bidirectional ? 0.62 : 0.54,
          color,
          size: e.active ? 7.0 : 4.8,
          strokeWidth: w,
        );
        if (e.bidirectional) {
          drawPolylineChevron(
            canvas,
            pts,
            0.38,
            color,
            size: e.active ? 7.0 : 4.8,
            strokeWidth: w,
            reversed: true,
          );
        }
      }

      final padFill = Paint()..color = const Color(0xFFD8DCE2);
      final padStroke = Paint()
        ..color = color
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke;
      for (final p in [pts.first, pts.last]) {
        final r = Rect.fromCenter(center: p, width: 4.6, height: 4.6);
        canvas.drawRect(r, padFill);
        canvas.drawRect(r, padStroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MacroCenterLinkedHexPainter oldDelegate) =>
      oldDelegate.clusters != clusters ||
      oldDelegate.edges != edges ||
      oldDelegate.radius != radius ||
      oldDelegate.origin != origin;
}

class CrossEdgeNameplate extends StatelessWidget {
  const CrossEdgeNameplate({
    super.key,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.accentColor,
    required this.badgeText,
    this.large = false,
    this.compact = false,
    this.dimmed = false,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final int count;
  final Color accentColor;
  final String badgeText;
  final bool large;
  final bool compact;
  final bool dimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final width = large ? 120.0 : (compact ? 96.0 : 106.0);
    final barTop = large ? 12.0 : 10.0;
    final content = AnimatedOpacity(
      opacity: dimmed ? 0.68 : 1.0,
      duration: Motion.of(context, Motion.row),
      curve: Motion.ease,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: SizedBox(
          width: width,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.only(top: barTop),
                child: Container(
                  width: width,
                  color: const Color(0xFF141518),
                  padding: EdgeInsets.fromLTRB(6, large ? 10 : 8, 6, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sairaStyle(
                          size: 12,
                          weight: 600,
                          width: 80,
                          color: const Color(0xFFE5E7EB),
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        height: 1,
                        color: const Color(0xFFFFFFFF).withValues(alpha: 0.22),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              badgeText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sairaStyle(
                                size: 12,
                                weight: 500,
                                width: 76,
                                color: const Color(0xFF9CA3AF),
                                height: 1.0,
                              ),
                            ),
                          ),
                          Container(width: 5, height: 5, color: accentColor),
                          const SizedBox(width: 3),
                          Text(
                            '$count',
                            style: sairaStyle(
                              size: 12,
                              weight: 700,
                              color: accentColor,
                              tabular: true,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 5,
                top: 0,
                child: Stack(
                  children: [
                    Text(
                      title,
                      style: sairaStyle(
                        size: large ? 16.5 : (compact ? 14 : 15),
                        weight: 900,
                        height: 1.05,
                      ).copyWith(
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 2.6
                          ..color = const Color(0xFF141518),
                      ),
                    ),
                    Text(
                      title,
                      style: sairaStyle(
                        size: large ? 16.5 : (compact ? 14 : 15),
                        weight: 900,
                        color: const Color(0xFFFFFFFF),
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return content;
    return PressBuilder(
      builder: (_, pressed) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        child: Stack(
          children: [
            content,
            if (pressed)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF).withValues(alpha: 0.10),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Micro Strict Hex-Edge Painter & Compact Square Node Tile ────────────────

class MicroStrictHexEdgePainter extends CustomPainter {
  const MicroStrictHexEdgePainter({
    required this.radius,
    required this.origin,
    required this.nodes,
    required this.edges,
    required this.phaseHeaders,
    required this.watermark,
  });

  final double radius;
  final Offset origin;
  final List<MicroNodeSpec> nodes;
  final List<MicroEdgeSpec> edges;
  final List<PhaseHeaderSpec> phaseHeaders;
  final String watermark;

  @override
  void paint(Canvas canvas, Size size) {
    final graph = HexVertexGraph(
      radius: radius,
      origin: origin,
      bounds: size,
    );

    if (watermark.isNotEmpty) {
      final wm = TextPainter(
        text: TextSpan(
          text: watermark,
          style: sairaStyle(
            size: 46,
            weight: 900,
            width: 114,
            color: const Color(0xFFFFFFFF).withValues(alpha: 0.14),
            spacing: 0.14,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      wm.paint(
        canvas,
        Offset(
          size.width * 0.48 - wm.width / 2,
          size.height * 0.52 - wm.height / 2,
        ),
      );
    }

    final minCardTop = nodes.isEmpty
        ? 140.0
        : nodes.map((n) => n.cardBounds.top).reduce(math.min);
    final bracketY = math.max(58.0, minCardTop - 16.0);
    for (final p in phaseHeaders) {
      final linePaint = Paint()
        ..color = p.accent.withValues(alpha: 0.68)
        ..strokeWidth = 1.3;
      canvas.drawLine(
          Offset(p.left, bracketY), Offset(p.right, bracketY), linePaint,);
      canvas.drawLine(
          Offset(p.left, bracketY), Offset(p.left, bracketY + 7), linePaint,);
      canvas.drawLine(
          Offset(p.right, bracketY), Offset(p.right, bracketY + 7), linePaint,);

      final tp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: sairaStyle(
            size: 12,
            weight: 700,
            color: const Color(0xFFFFFFFF),
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.max(1, p.right - p.left - 14));
      final pill = Rect.fromLTWH(p.left, bracketY - 20, tp.width + 14, 19);
      canvas.drawRect(pill, Paint()..color = const Color(0xFF141518));
      canvas.drawRect(
        Rect.fromLTWH(pill.left, pill.top, 3, pill.height),
        Paint()..color = p.accent,
      );
      tp.paint(canvas, Offset(pill.left + 8, pill.top + 3.5));
    }

    final posMap = {for (final n in nodes) n.id: n.pos};
    for (final e in edges) {
      final a = posMap[e.fromId];
      final b = posMap[e.toId];
      if (a == null || b == null) continue;

      final isHoriz = (b.dx - a.dx).abs() >= (b.dy - a.dy).abs() * 0.7;
      late final List<Offset> pts;
      late final List<Offset> fullPts;

      if (isHoriz) {
        fullPts = graph.routeHorizontalCardEdge(a, b);
        pts = fullPts.length > 4
            ? fullPts.sublist(2, fullPts.length - 2)
            : fullPts;
      } else {
        final signY = b.dy >= a.dy ? 1.0 : -1.0;
        final startAnchor = Offset(a.dx, a.dy + signY * 24.0);
        final endAnchor = Offset(b.dx, b.dy - signY * 24.0);
        final startKey = graph.nearestVertexTowards(a, b);
        final goalKey = graph.nearestVertexTowards(b, a);
        pts = graph.findHexEdgePath(startKey, goalKey);
        fullPts = [startAnchor, ...pts, endAnchor];
      }
      final path = polylinePath(fullPts);

      final baseColor = e.dashed
          ? HexLinePalette.muted
          : (e.active ? HexLinePalette.active : HexLinePalette.normal);
      final color = e.dimmed
          ? baseColor.withValues(alpha: baseColor.a * 0.38)
          : baseColor;
      final w = e.active ? 1.85 : 1.4;

      if (e.dashed) {
        drawDashedPolyline(
          canvas,
          fullPts,
          Paint()
            ..color = color
            ..strokeWidth = 1.35
            ..style = PaintingStyle.stroke,
        );
      } else {
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..strokeWidth = w
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.miter,
        );
      }

      final vFill = Paint()..color = color;
      for (final p in pts) {
        canvas.drawRect(
          Rect.fromCenter(center: p, width: 3.0, height: 3.0),
          vFill,
        );
      }

      if (e.directed) {
        drawPolylineChevron(
          canvas,
          pts,
          0.52,
          color,
          size: 4.8,
          strokeWidth: w,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant MicroStrictHexEdgePainter oldDelegate) =>
      oldDelegate.nodes != nodes ||
      oldDelegate.edges != edges ||
      oldDelegate.phaseHeaders != phaseHeaders ||
      oldDelegate.watermark != watermark ||
      oldDelegate.radius != radius ||
      oldDelegate.origin != origin;
}

class CompactSquareNodeTile extends StatelessWidget {
  const CompactSquareNodeTile({
    super.key,
    required this.spec,
    this.imageProvider,
    this.isPortrait = true,
    this.reserveBadgeSpace = true,
    this.artwork,
    this.accentColor = const Color(0xFF0BA0D0),
    this.onTap,
  });

  final MicroNodeSpec spec;
  final ImageProvider? imageProvider;
  final bool isPortrait;
  final bool reserveBadgeSpace;
  final Widget? artwork;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = spec.isBranchPortal
        ? _buildBranchPortal()
        : imageProvider == null && artwork == null
            ? _textTile()
            : _buildPortraitTile(context);
    if (onTap == null) return child;
    return PressBuilder(
      builder: (_, pressed) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        child: Stack(
          children: [
            child,
            if (pressed)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF).withValues(alpha: 0.10),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchPortal() => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 128, minHeight: 48),
        child: Container(
          width: 128,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1D22).withValues(alpha: 0.94),
            border: Border.all(
              color: const Color(0xFFFFFFFF).withValues(alpha: 0.50),
              width: 1.1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      color: const Color(0xFF333944),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      child: Text(
                        spec.branchTag ?? spec.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sairaStyle(
                          size: 12,
                          weight: 700,
                          width: 82,
                          color: const Color(0xFFD1D5DB),
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.open_in_new_sharp,
                    size: 12,
                    color: Color(0xFF0BA0D0),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                spec.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sairaStyle(
                  size: 12.5,
                  weight: 700,
                  color: const Color(0xFFFFFFFF),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildPortraitTile(BuildContext context) {
    const boxSize = 54.0;
    const stripWidth = 102.0;
    const stripHeight = 20.0;
    final opacity = spec.highlighted ? 1.0 : 0.44;
    final dur = Motion.of(context, const Duration(milliseconds: 120));

    return AnimatedOpacity(
      opacity: opacity,
      duration: dur,
      curve: Motion.ease,
      child: SizedBox(
        width: stripWidth,
        height: boxSize + stripHeight + (reserveBadgeSpace ? 16 : 0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            if (spec.badge != null)
              Positioned(
                top: 0,
                left: (stripWidth - boxSize) / 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 4, height: 4, color: accentColor),
                    const SizedBox(width: 3),
                    Text(
                      spec.badge!,
                      style: sairaStyle(
                        size: 12,
                        weight: 700,
                        width: 82,
                        color: const Color(0xFF1E2228),
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              top: reserveBadgeSpace ? 14 : 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: dur,
                    curve: Motion.ease,
                    width: boxSize,
                    height: boxSize,
                    decoration: BoxDecoration(
                      color: spec.isMystery
                          ? const Color(0xFF474B52)
                          : const Color(0xFF23272E),
                      border: Border.all(
                        color: spec.selected
                            ? accentColor
                            : const Color(0xFFE5E7EB),
                        width: spec.selected ? 2.2 : 1.4,
                      ),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (artwork != null) artwork! else if (imageProvider != null)
                          ClipRect(
                            child: Transform.scale(
                              scale: isPortrait ? 1.75 : 1.0,
                              alignment: const Alignment(0, -0.58),
                              child: Image(
                                image: ResizeImage.resizeIfNeeded(
                                    256, null, imageProvider!,),
                                fit: BoxFit.cover,
                                alignment: reserveBadgeSpace
                                    ? Alignment.topCenter
                                    : Alignment.center,
                                filterQuality: FilterQuality.medium,
                                errorBuilder: (_, __, ___) => _placeholder(),
                              ),
                            ),
                          )
                        else
                          _placeholder(),
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 50),
                            color:
                                const Color(0xFF141518).withValues(alpha: 0.88),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 1,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 3,
                                  height: 6,
                                  color: spec.selected
                                      ? accentColor
                                      : const Color(0xFFF8D439),
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    spec.code,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: sairaStyle(
                                      size: 12,
                                      weight: 700,
                                      width: 72,
                                      color: const Color(0xFFFFFFFF),
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: dur,
                    curve: Motion.ease,
                    width: stripWidth,
                    height: stripHeight,
                    color: spec.selected
                        ? const Color(0xFF0BA0D0)
                        : const Color(0xFF141518),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      spec.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 12,
                        weight: 700,
                        width: 88,
                        color: spec.selected
                            ? const Color(0xFF0D0D0D)
                            : const Color(0xFFFFFFFF),
                        height: 1.0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => const Icon(
        Icons.article_sharp,
        color: Colors.white70,
        size: 20,
      );

  Widget _textTile() => SizedBox(
        width: spec.cardBounds.width,
        height: spec.cardBounds.height,
        child: Center(
          child: Opacity(
            opacity: spec.highlighted ? 1 : 0.44,
            child: Container(
              width: spec.cardBounds.width,
              height: reserveBadgeSpace ? 68 : 74,
              padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
              decoration: BoxDecoration(
                color: spec.selected
                    ? const Color(0xFF064F68)
                    : const Color(0xFF1B2027),
                border: Border(
                  left: BorderSide(
                    width: 3,
                    color: spec.selected
                        ? accentColor
                        : spec.isMystery
                            ? const Color(0xFFB6A2D0)
                            : const Color(0xFF8ACADB),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        spec.isMystery
                            ? Icons.alt_route_sharp
                            : Icons.article_sharp,
                        size: 13,
                        color: const Color(0xFF9BD6EC),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          spec.code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sairaStyle(
                              size: 12,
                              weight: 700,
                              height: 1,
                              color: const Color(0xFF9BD6EC),),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Text(
                      spec.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                          size: 13,
                          weight: 700,
                          height: 1.25,
                          color: Colors.white,),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class BoundaryPortalPlate extends StatelessWidget {
  const BoundaryPortalPlate({
    super.key,
    required this.label,
    required this.sub,
    required this.alignRight,
    this.onTap,
  });

  final String label;
  final String sub;
  final bool alignRight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plate = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: Container(
        color: const Color(0xFF141518).withValues(alpha: 0.90),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!alignRight) ...[
              const Icon(Icons.west_sharp, size: 14, color: Color(0xFF0BA0D0)),
              const SizedBox(width: 5),
            ],
            Column(
              crossAxisAlignment: alignRight
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: sairaStyle(
                    size: 12,
                    weight: 700,
                    color: const Color(0xFFFFFFFF),
                    height: 1.1,
                  ),
                ),
                Text(
                  sub,
                  style: sairaStyle(
                    size: 12,
                    weight: 500,
                    color: const Color(0xFF9CA3AF),
                    height: 1.0,
                  ),
                ),
              ],
            ),
            if (alignRight) ...[
              const SizedBox(width: 5),
              const Icon(Icons.east_sharp, size: 14, color: Color(0xFF0BA0D0)),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return plate;
    return PressBuilder(
      builder: (_, pressed) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        child: Stack(
          children: [
            plate,
            if (pressed)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF).withValues(alpha: 0.10),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
