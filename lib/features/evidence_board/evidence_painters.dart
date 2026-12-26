/// Endfield UI v2.0 × ArkLores Hex Evidence Board painters, axial coordinate
/// metrics, procedural geological contour topography, dynamic fused hex
/// territories, 5 typed `0°/±60°` axial edges, and Manim playback visual hooks.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_consistency.dart';
import '../../core/evidence_board/evidence_hex_layout.dart';
import '../../shared/theme/app_theme.dart';
import '../library/hex_graph/hex_geometry.dart';

/// Endfield UI v2.0 primary deceleration curve (`cubic-bezier(0.22, 1, 0.36, 1)`).
const Curve kEndfieldDecel = Cubic(0.22, 1.0, 0.36, 1.0);

/// Endfield UI v2.0 mechanical snap curve (`cubic-bezier(0.35, 0, 0.25, 1)`).
const Curve kEndfieldSnap = Cubic(0.35, 0.0, 0.25, 1.0);

/// Flat-top axial hex radius in world logical pixels.
///
/// Adjacent cell centers sit `sqrt(3) * r ~= 228.6 px` apart so `192×140` LOD 1
/// cards fit inside a single cell with clean axial routing channels.
const double kEvidenceHexRadius = 132.0;

/// Scale threshold below which LOD 0 (macro fused clusters only) activates.
const double kEvidenceLod0MaxScale = 0.55;

/// Scale threshold at or above which LOD 2 (expanded quote workbench) activates.
const double kEvidenceLod2MinScale = 1.35;

/// Minimum and maximum interactive camera scales for the Evidence Board.
const double kEvidenceMinScale = 0.25;
const double kEvidenceMaxScale = 2.20;

/// Card footprint in world logical pixels for LOD 1 and LOD 2.
Size evidenceCardSizeForLod(int lod) =>
    lod >= 2 ? const Size(242, 212) : const Size(192, 140);

/// WCAG 2.1 AA calibrated yellow-ink accent on Concrete Light (`#6E5600`) and
/// Arknights cyan on Charcoal Dark (`theme.accentPrimary`).
Color evidenceAccentInk(AppThemeTokens theme) =>
    theme.isDark ? theme.accentPrimary : const Color(0xFF6E5600);

/// High-contrast `concreteStudio` dark industrial nameplate surface.
Color evidenceNameplateBg(AppThemeTokens theme) =>
    theme.isDark ? const Color(0xFF0E0F12) : const Color(0xFF161616);

/// Foreground ink drawn on [evidenceNameplateBg].
Color evidenceNameplateFg(AppThemeTokens theme) =>
    theme.isDark ? const Color(0xFFEDEDED) : const Color(0xFFFFFFFF);

/// Shared Manim playback visual overlay state driven by M3's playback engine
/// without coupling M2 painters to playback controller internals.
class EvidencePlaybackVisualState {
  const EvidencePlaybackVisualState({
    this.isActive = false,
    this.visibleNodeIds,
    this.visibleEdgeIds,
    this.activeNodeIds = const {},
    this.activeEdgeIds = const {},
    this.edgeDrawProgress = 1.0,
    this.focusScanProgress = 0.0,
    this.nodeAppearProgress = const {},
    this.transformNodeId,
    this.transformProgress = 0.0,
    this.isRefuteTransform = false,
    this.dimmedOpacity = 0.24,
  });

  final bool isActive;

  /// When non-null during playback, only nodes in this set are visible.
  final Set<String>? visibleNodeIds;

  /// When non-null during playback, only edges in this set are visible.
  final Set<String>? visibleEdgeIds;

  /// Nodes currently emphasized (`FocusOn` / `Circumscribe` / `Create`).
  final Set<String> activeNodeIds;

  /// Edges currently drawing (`Create` via `PathMetrics`) or emphasized.
  final Set<String> activeEdgeIds;

  /// `0..1` progressive draw ratio for [activeEdgeIds].
  final double edgeDrawProgress;

  /// `0..1` clockwise perimeter scan progress for [activeNodeIds].
  final double focusScanProgress;

  /// Per-node `0..1` appear progress for `LaggedStart`.
  final Map<String, double> nodeAppearProgress;

  /// Node undergoing `ReplacementTransform` vertical shutter swap or refute.
  final String? transformNodeId;

  /// `0..1` progress of [transformNodeId] shutter / refute strike.
  final double transformProgress;

  /// True when [transformNodeId] is being refuted (draws diagonal strike path).
  final bool isRefuteTransform;

  /// Opacity applied to non-active elements during focused playback steps.
  final double dimmedOpacity;

  bool isNodeVisible(String nodeId) =>
      !isActive || visibleNodeIds == null || visibleNodeIds!.contains(nodeId);

  bool isEdgeVisible(String edgeId) =>
      !isActive || visibleEdgeIds == null || visibleEdgeIds!.contains(edgeId);
}

/// World-space bounding metrics computed from the board's placed hex cells.
class EvidenceWorldMetrics {
  const EvidenceWorldMetrics({
    required this.worldSize,
    required this.origin,
    required this.contentBounds,
    this.hexRadius = kEvidenceHexRadius,
  });

  factory EvidenceWorldMetrics.fromSnapshot(
    EvidenceBoardSnapshot snapshot, {
    double hexRadius = kEvidenceHexRadius,
  }) {
    final coords = <HexCoord>[
      for (final n in snapshot.placedNodes) HexCoord(n.hexQ, n.hexR),
      for (final c in snapshot.clusters) HexCoord(c.hexQ, c.hexR),
    ];
    if (coords.isEmpty) {
      coords.add(const HexCoord(0, 0));
    }

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (final h in coords) {
      final p = hexCenter(h, hexRadius, Offset.zero);
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }

    const padX = 960.0;
    const padY = 760.0;
    final origin = Offset(-minX + padX, -minY + padY);
    final width = math.max(2200.0, (maxX - minX) + padX * 2);
    final height = math.max(1700.0, (maxY - minY) + padY * 2);

    final contentRect = Rect.fromLTRB(
      minX + origin.dx - hexRadius * 1.3,
      minY + origin.dy - hexRadius * 1.3,
      maxX + origin.dx + hexRadius * 1.3,
      maxY + origin.dy + hexRadius * 1.3,
    );

    return EvidenceWorldMetrics(
      worldSize: Size(width, height),
      origin: origin,
      contentBounds: contentRect,
      hexRadius: hexRadius,
    );
  }

  final Size worldSize;
  final Offset origin;
  final Rect contentBounds;
  final double hexRadius;

  Offset centerOf(HexCoord coord) => hexCenter(coord, hexRadius, origin);

  HexCoord nearestHex(Offset worldPos) =>
      worldToNearestHex(worldPos, hexRadius, origin);
}

/// Converts a world-space point into the nearest flat-top axial [HexCoord]
/// using exact cube-coordinate rounding.
HexCoord worldToNearestHex(Offset worldPos, double radius, Offset origin) {
  final px = worldPos.dx - origin.dx;
  final py = worldPos.dy - origin.dy;
  final qf = (2.0 / 3.0 * px) / radius;
  final rf = (-1.0 / 3.0 * px + math.sqrt(3) / 3.0 * py) / radius;
  final sf = -qf - rf;

  var rq = qf.round();
  var rr = rf.round();
  final rs = sf.round();

  final dq = (rq - qf).abs();
  final dr = (rr - rf).abs();
  final ds = (rs - sf).abs();

  if (dq > dr && dq > ds) {
    rq = -rr - rs;
  } else if (dr > ds) {
    rr = -rq - rs;
  }
  return HexCoord(rq, rr);
}

/// Computes a strict `0° / ±60°` axial polyline connecting two node centers
/// [fromCenter] and [toCenter], clipped cleanly to the rectangular card borders.
List<Offset> computeEvidenceEdgePolyline(
  Offset fromCenter,
  Offset toCenter, {
  Size cardSize = const Size(192, 140),
  int parallelIndex = 0,
}) {
  final delta = toCenter - fromCenter;
  if (delta.distance < 1.0) return [fromCenter, toCenter];

  final halfW = cardSize.width * 0.5;
  final halfH = cardSize.height * 0.5;

  // Slight perpendicular channel offset when multiple edges share endpoints.
  final perpOffset = parallelIndex == 0
      ? 0.0
      : ((parallelIndex.isOdd ? 1 : -1) * ((parallelIndex + 1) ~/ 2) * 14.0);

  final startPort = _rectBorderPort(fromCenter, toCenter, halfW, halfH);
  final endPort = _rectBorderPort(toCenter, fromCenter, halfW, halfH);

  final dx = endPort.dx - startPort.dx;
  final dy = endPort.dy - startPort.dy;
  const tan60 = 1.7320508075688772; // sqrt(3)

  final pts = <Offset>[startPort];

  if (dy.abs() < 6.0) {
    if (perpOffset.abs() > 0.1) {
      final stepX = (perpOffset.abs() / tan60).clamp(8.0, dx.abs() * 0.25);
      final signX = dx >= 0 ? 1.0 : -1.0;
      pts
        ..add(Offset(startPort.dx + signX * stepX, startPort.dy + perpOffset))
        ..add(Offset(endPort.dx - signX * stepX, endPort.dy + perpOffset));
    }
  } else if (dx.abs() >= dy.abs() / tan60) {
    // Horizontal-dominant: exit at 0°, transition along ±60°, enter at 0°.
    final diagRunX = dy.abs() / tan60;
    final straightRun = (dx.abs() - diagRunX).clamp(0.0, double.infinity);
    final signX = dx >= 0 ? 1.0 : -1.0;
    final bendStart = (straightRun * 0.5 + perpOffset).clamp(
      math.min(12.0, straightRun),
      math.max(12.0, straightRun),
    );
    final p1 = Offset(startPort.dx + signX * bendStart, startPort.dy);
    final p2 = Offset(p1.dx + signX * diagRunX, endPort.dy);
    if ((p1 - startPort).distance > 2.0) pts.add(p1);
    if ((p2 - p1).distance > 2.0 && (p2 - endPort).distance > 2.0) pts.add(p2);
  } else {
    // Steep vertical-dominant: strictly composed of +60° and -60° axial legs.
    final signY = dy >= 0 ? 1.0 : -1.0;
    final requiredDy = dx.abs() * tan60;
    final extraDy = (dy.abs() - requiredDy) * 0.5;
    final apexX = (startPort.dx + endPort.dx) * 0.5 +
        (dx >= 0 ? 1 : -1) * (extraDy / tan60) +
        perpOffset;
    final p1 = Offset(
      apexX,
      startPort.dy + signY * (apexX - startPort.dx).abs() * tan60,
    );
    if ((p1 - startPort).distance > 2.0 && (p1 - endPort).distance > 2.0) {
      pts.add(p1);
    }
  }

  pts.add(endPort);
  return pts;
}

Offset _rectBorderPort(Offset center, Offset toward, double halfW, double halfH) {
  final dx = toward.dx - center.dx;
  final dy = toward.dy - center.dy;
  if (dx.abs() < 1e-3 && dy.abs() < 1e-3) return center;
  final sx = dx.abs() < 1e-3 ? double.infinity : halfW / dx.abs();
  final sy = dy.abs() < 1e-3 ? double.infinity : halfH / dy.abs();
  final t = math.min(sx, sy);
  return Offset(center.dx + dx * t, center.dy + dy * t);
}

/// Shortest Euclidean distance from [point] to polyline [pts] (for edge taps).
double distanceToPolyline(Offset point, List<Offset> pts) {
  var best = double.infinity;
  for (var i = 0; i < pts.length - 1; i++) {
    final d = _distanceToSegment(point, pts[i], pts[i + 1]);
    if (d < best) best = d;
  }
  return best;
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lenSq < 1e-6) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
      .clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distance;
}

/// Deterministic Dart port of Endfield UI v2.0 `terrain-engine.js`
/// (ridged-fBm + 2-stage domain-warped Marching Squares geological contours).
///
/// Computed once and cached in normalized `[0, 1]×[0, 1]` coordinates so Layer 1
/// paints organic ridges, saddles, and closed peaks with zero per-frame noise
/// overhead.
class EndfieldTerrainContours {
  EndfieldTerrainContours._({
    required this.minorChains,
    required this.majorChains,
  });

  static EndfieldTerrainContours? _cached;

  static EndfieldTerrainContours instance() =>
      _cached ??= _generate(seed: 2026, cols: 44, rows: 30, levels: 9);

  final List<({List<Offset> points, bool closed})> minorChains;
  final List<({List<Offset> points, bool closed})> majorChains;

  static EndfieldTerrainContours _generate({
    required int seed,
    required int cols,
    required int rows,
    required int levels,
  }) {
    var state = seed & 0xFFFFFFFF;
    double rand() {
      state = (state + 0x6D2B79F5) & 0xFFFFFFFF;
      var t = state;
      t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF;
      t = (t ^ (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF))) & 0xFFFFFFFF;
      return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0;
    }

    final p = List<int>.generate(256, (i) => i);
    for (var i = 255; i > 0; i--) {
      final j = (rand() * (i + 1)).floor();
      final tmp = p[i];
      p[i] = p[j];
      p[j] = tmp;
    }
    final perm = Uint8List(512);
    for (var i = 0; i < 512; i++) {
      perm[i] = p[i & 255];
    }

    const dirs = [
      (1.0, 0.0),
      (-1.0, 0.0),
      (0.0, 1.0),
      (0.0, -1.0),
      (0.7071, 0.7071),
      (-0.7071, 0.7071),
      (0.7071, -0.7071),
      (-0.7071, -0.7071),
    ];

    double fade(double t) => t * t * t * (t * (t * 6 - 15) + 10);
    double lerp(double a, double b, double t) => a + t * (b - a);

    double noise(double x, double y) {
      final xi = x.floor();
      final yi = y.floor();
      final xf = x - xi;
      final yf = y - yi;
      final X = xi & 255;
      final Y = yi & 255;
      final g00 = dirs[perm[perm[X] + Y] & 7];
      final g10 = dirs[perm[perm[X + 1] + Y] & 7];
      final g01 = dirs[perm[perm[X] + Y + 1] & 7];
      final g11 = dirs[perm[perm[X + 1] + Y + 1] & 7];
      final u = fade(xf);
      final v = fade(yf);
      return lerp(
        lerp(g00.$1 * xf + g00.$2 * yf, g10.$1 * (xf - 1) + g10.$2 * yf, u),
        lerp(
          g01.$1 * xf + g01.$2 * (yf - 1),
          g11.$1 * (xf - 1) + g11.$2 * (yf - 1),
          u,
        ),
        v,
      );
    }

    double fbm(double x, double y, int octaves) {
      var val = 0.0;
      var amp = 0.5;
      var freq = 1.0;
      var norm = 0.0;
      for (var i = 0; i < octaves; i++) {
        val += amp * noise(x * freq, y * freq);
        norm += amp;
        freq *= 2.05;
        amp *= 0.5;
      }
      return (val / norm) * 0.5 + 0.5;
    }

    double ridged(double x, double y, int octaves) {
      var val = 0.0;
      var amp = 0.55;
      var freq = 1.0;
      var norm = 0.0;
      for (var i = 0; i < octaves; i++) {
        final n = 1.0 - (noise(x * freq, y * freq) * 1.45).abs();
        val += amp * math.pow(math.max(0.0, n), 1.8);
        norm += amp;
        freq *= 2.12;
        amp *= 0.48;
      }
      return val / norm;
    }

    double sample(double wx, double wy) {
      final qx = fbm(wx + 0.4, wy + 2.7, 3);
      final qy = fbm(wx + 5.2, wy + 1.3, 3);
      final rx = fbm(wx + 1.35 * qx + 1.7, wy + 1.35 * qy + 9.2, 2);
      final ry = fbm(wx + 1.35 * qx + 8.3, wy + 1.35 * qy + 2.8, 2);
      final macro = fbm(wx + 1.15 * rx, wy + 1.15 * ry, 3);
      final ridge = ridged(wx * 1.15 + 0.85 * qx, wy * 1.15 + 0.85 * qy, 3);
      return 0.55 * macro + 0.45 * ridge;
    }

    final field = Float32List((cols + 1) * (rows + 1));
    var minV = double.infinity;
    var maxV = double.negativeInfinity;
    const cropX = 2.4;
    const cropY = 1.8;
    const zoom = 2.1;

    for (var j = 0; j <= rows; j++) {
      final wy = cropY + (j / rows) * zoom * 0.72;
      for (var i = 0; i <= cols; i++) {
        final wx = cropX + (i / cols) * zoom;
        final v = sample(wx, wy);
        field[j * (cols + 1) + i] = v;
        if (v < minV) minV = v;
        if (v > maxV) maxV = v;
      }
    }

    double at(int i, int j) => field[j * (cols + 1) + i];
    final minorChains = <({List<Offset> points, bool closed})>[];
    final majorChains = <({List<Offset> points, bool closed})>[];

    for (var lv = 1; lv <= levels; lv++) {
      final iso = minV + ((maxV - minV) * lv) / (levels + 1);
      final isMajor = lv % 4 == 0;
      final pts = <String, Offset>{};
      final adj = <String, List<String>>{};

      double interp(double a, double b) {
        final d = b - a;
        if (d.abs() < 1e-9) return 0.5;
        return ((iso - a) / d).clamp(0.01, 0.99);
      }

      String edgeKey(String kind, int i, int j) {
        final key = '$kind:$i,$j';
        pts.putIfAbsent(key, () {
          if (kind == 'h') {
            return Offset((i + interp(at(i, j), at(i + 1, j))) / cols, j / rows);
          }
          return Offset(i / cols, (j + interp(at(i, j), at(i, j + 1))) / rows);
        });
        return key;
      }

      void link(String a, String b) {
        if (a == b) return;
        (adj[a] ??= []).add(b);
        (adj[b] ??= []).add(a);
      }

      for (var j = 0; j < rows; j++) {
        for (var i = 0; i < cols; i++) {
          final tl = at(i, j);
          final tr = at(i + 1, j);
          final br = at(i + 1, j + 1);
          final bl = at(i, j + 1);
          final mask = (tl > iso ? 8 : 0) |
              (tr > iso ? 4 : 0) |
              (br > iso ? 2 : 0) |
              (bl > iso ? 1 : 0);
          if (mask == 0 || mask == 15) continue;
          String top() => edgeKey('h', i, j);
          String bottom() => edgeKey('h', i, j + 1);
          String left() => edgeKey('v', i, j);
          String right() => edgeKey('v', i + 1, j);
          final mid = (tl + tr + br + bl) * 0.25 > iso;
          switch (mask) {
            case 1:
            case 14:
              link(left(), bottom());
            case 2:
            case 13:
              link(bottom(), right());
            case 3:
            case 12:
              link(left(), right());
            case 4:
            case 11:
              link(top(), right());
            case 5:
              if (mid) {
                link(top(), left());
                link(bottom(), right());
              } else {
                link(top(), right());
                link(left(), bottom());
              }
            case 6:
            case 9:
              link(top(), bottom());
            case 7:
            case 8:
              link(top(), left());
            case 10:
              if (mid) {
                link(top(), right());
                link(left(), bottom());
              } else {
                link(top(), left());
                link(bottom(), right());
              }
          }
        }
      }

      final used = <String>{};
      String eid(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

      List<String> trace(String start) {
        final chain = [start];
        var cur = start;
        while (true) {
          final nexts = adj[cur] ?? const <String>[];
          String? picked;
          for (final n in nexts) {
            final id = eid(cur, n);
            if (used.add(id)) {
              picked = n;
              break;
            }
          }
          if (picked == null) break;
          chain.add(picked);
          cur = picked;
          if (cur == start) break;
        }
        return chain;
      }

      void emit(List<String> chain) {
        if (chain.length < 5) return;
        final closed = chain.first == chain.last;
        final coords = [
          for (var k = 0; k < (closed ? chain.length - 1 : chain.length); k++)
            pts[chain[k]]!,
        ];
        if (coords.length < 3) return;
        (isMajor ? majorChains : minorChains)
            .add((points: coords, closed: closed));
      }

      final keys = adj.keys.toList();
      for (final s in keys.where((k) => (adj[k]?.length ?? 0) == 1)) {
        emit(trace(s));
      }
      for (final k in keys) {
        for (final n in adj[k] ?? const <String>[]) {
          if (!used.contains(eid(k, n))) {
            emit(trace(k));
          }
        }
      }
    }

    return EndfieldTerrainContours._(
      minorChains: minorChains,
      majorChains: majorChains,
    );
  }

  void paint(
    Canvas canvas,
    Size size, {
    required Color minorColor,
    required Color majorColor,
    Offset parallaxOffset = Offset.zero,
  }) {
    final padX = size.width * 0.14;
    final padY = size.height * 0.14;
    final w = size.width + padX * 2;
    final h = size.height + padY * 2;
    final ox = -padX + (parallaxOffset.dx % padX);
    final oy = -padY + (parallaxOffset.dy % padY);

    void drawGroup(
      List<({List<Offset> points, bool closed})> chains,
      Paint paint,
    ) {
      for (final chain in chains) {
        final pts = chain.points;
        final path = Path();
        Offset mapPt(Offset p) => Offset(ox + p.dx * w, oy + p.dy * h);
        if (chain.closed) {
          final last = mapPt(pts.last);
          final first = mapPt(pts.first);
          path.moveTo((last.dx + first.dx) * 0.5, (last.dy + first.dy) * 0.5);
          for (var i = 0; i < pts.length; i++) {
            final p0 = mapPt(pts[i]);
            final p1 = mapPt(pts[(i + 1) % pts.length]);
            path.quadraticBezierTo(
              p0.dx,
              p0.dy,
              (p0.dx + p1.dx) * 0.5,
              (p0.dy + p1.dy) * 0.5,
            );
          }
          path.close();
        } else {
          final p0 = mapPt(pts.first);
          path.moveTo(p0.dx, p0.dy);
          for (var i = 1; i < pts.length - 1; i++) {
            final cur = mapPt(pts[i]);
            final next = mapPt(pts[i + 1]);
            path.quadraticBezierTo(
              cur.dx,
              cur.dy,
              (cur.dx + next.dx) * 0.5,
              (cur.dy + next.dy) * 0.5,
            );
          }
          final tail = mapPt(pts.last);
          path.lineTo(tail.dx, tail.dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    drawGroup(
      minorChains,
      Paint()
        ..color = minorColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
    drawGroup(
      majorChains,
      Paint()
        ..color = majorColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
  }
}

/// Layer 1: Dual-theme flat Concrete Light / Charcoal Dark drafting sheet,
/// cached geological contour topography, `2×2` hex-vertex micro-dots
/// (`scale >= 0.75`), and subtle `aicSchematic` fiducial crosshairs.
class EvidenceBackdropPainter extends CustomPainter {
  const EvidenceBackdropPainter({
    required this.theme,
    required this.scale,
    required this.hexRadius,
    required this.screenOrigin,
    required this.translation,
    this.showHexGuides = false,
  });

  final AppThemeTokens theme;
  final double scale;
  final double hexRadius;
  final Offset screenOrigin;
  final Offset translation;
  final bool showHexGuides;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Pure flat Concrete Light / Charcoal Dark paper (zero gradients).
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = theme.bgPrimary,
    );

    // 2. Endfield v2.0 procedural geological terrain contours (low opacity).
    final minorAlpha = theme.isDark ? 0.055 : 0.065;
    final majorAlpha = theme.isDark ? 0.11 : 0.12;
    EndfieldTerrainContours.instance().paint(
      canvas,
      size,
      minorColor: theme.textPrimary.withValues(alpha: minorAlpha),
      majorColor: theme.textPrimary.withValues(alpha: majorAlpha),
      parallaxOffset: Offset(translation.dx * 0.12, translation.dy * 0.12),
    );

    // 3. 2×2 hex-vertex micro-dots + sparse fiducial marks when zoomed in.
    final scaledR = hexRadius * scale;
    if (scale >= 0.75 && scaledR >= 44.0) {
      final dotAlpha = ((scale - 0.75) / 0.35).clamp(0.35, 1.0) *
          (theme.isDark ? 0.16 : 0.17);
      final dotPaint = Paint()
        ..color = theme.textPrimary.withValues(alpha: dotAlpha);
      final guidePaint = Paint()
        ..color = theme.cardBorder.withValues(alpha: showHexGuides ? 0.24 : 0.0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      final fiducialPaint = Paint()
        ..color = theme.textPrimary.withValues(alpha: theme.isDark ? 0.12 : 0.11)
        ..strokeWidth = 1.0;

      final stepX = scaledR * 1.5;
      final stepY = scaledR * math.sqrt(3);
      final minCol = ((-screenOrigin.dx) / stepX).floor() - 1;
      final maxCol = ((size.width - screenOrigin.dx) / stepX).ceil() + 1;
      final minRow = ((-screenOrigin.dy) / stepY).floor() - 1;
      final maxRow = ((size.height - screenOrigin.dy) / stepY).ceil() + 1;

      final drawnDots = <int>{};
      for (var col = minCol; col <= maxCol; col++) {
        for (var row = minRow; row <= maxRow; row++) {
          final h = HexCoord.offset(col, row);
          final c = hexCenter(h, scaledR, screenOrigin);
          if (c.dx < -scaledR ||
              c.dx > size.width + scaledR ||
              c.dy < -scaledR ||
              c.dy > size.height + scaledR) {
            continue;
          }

          if (showHexGuides) {
            final verts = hexVertices(c, scaledR);
            final hexPath = Path()..moveTo(verts.first.dx, verts.first.dy);
            for (var i = 1; i < 6; i++) {
              hexPath.lineTo(verts[i].dx, verts[i].dy);
            }
            hexPath.close();
            canvas.drawPath(hexPath, guidePaint);
          }

          for (final v in hexVertices(c, scaledR)) {
            final key = (v.dx.round() << 16) ^ (v.dy.round() & 0xFFFF);
            if (drawnDots.add(key)) {
              canvas.drawRect(
                Rect.fromLTWH(v.dx - 1.0, v.dy - 1.0, 2.0, 2.0),
                dotPaint,
              );
            }
          }

          // Sparse aicSchematic fiducial `+` at every 3rd lattice cell.
          if ((col % 3 == 0) && (row % 3 == 0)) {
            canvas.drawLine(
              Offset(c.dx - 4.5, c.dy),
              Offset(c.dx + 4.5, c.dy),
              fiducialPaint,
            );
            canvas.drawLine(
              Offset(c.dx, c.dy - 4.5),
              Offset(c.dx, c.dy + 4.5),
              fiducialPaint,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(EvidenceBackdropPainter old) =>
      old.theme.isDark != theme.isDark ||
      old.scale != scale ||
      old.hexRadius != hexRadius ||
      old.screenOrigin != screenOrigin ||
      old.translation != translation ||
      old.showHexGuides != showHexGuides;
}

/// Layer 2: World-space Dynamic Fused Hex Territories, 5 Typed Axial Edges
/// ("No source, no solid line"), Canon Radar warning flags, Hex Snap Ghost
/// Cell, and Manim `Create` / `FocusOn` overlay primitives.
class EvidenceWorldPainter extends CustomPainter {
  const EvidenceWorldPainter({
    required this.theme,
    required this.snapshot,
    required this.metrics,
    required this.scale,
    required this.selectedNodeIds,
    required this.selectedEdgeId,
    required this.conflictingEdgeIds,
    required this.contradictionsByEdgeId,
    required this.dimmedNodeIds,
    this.linkSourceNodeId,
    this.ghostHex,
    this.ghostHexLabel,
    this.playback,
  });

  final AppThemeTokens theme;
  final EvidenceBoardSnapshot snapshot;
  final EvidenceWorldMetrics metrics;
  final double scale;
  final Set<String> selectedNodeIds;
  final String? selectedEdgeId;
  final Set<String> conflictingEdgeIds;
  final Map<String, EvidenceContradiction> contradictionsByEdgeId;
  final Set<String> dimmedNodeIds;
  final String? linkSourceNodeId;
  final HexCoord? ghostHex;
  final String? ghostHexLabel;
  final EvidencePlaybackVisualState? playback;

  int get _lod => scale < kEvidenceLod0MaxScale
      ? 0
      : (scale >= kEvidenceLod2MinScale ? 2 : 1);

  @override
  void paint(Canvas canvas, Size size) {
    final nodesById = snapshot.nodesById;
    final collapsedClusterIds = {
      for (final c in snapshot.clusters)
        if (c.isCollapsed) c.id,
    };

    // 1. Dynamic Fused Hex Territories for every cluster.
    _paintClusters(canvas);

    // 2. Hex Snap Ghost Cell (when dragging or picking empty hex in Link Mode).
    if (ghostHex != null) {
      _paintGhostHex(canvas, ghostHex!, ghostHexLabel);
    }

    // 3. 5 Typed Axial Edges.
    _paintEdges(canvas, nodesById, collapsedClusterIds);

    // 4. Manim FocusOn / Circumscribe perimeter scan overlays.
    final pb = playback;
    if (pb != null && pb.isActive && pb.activeNodeIds.isNotEmpty) {
      _paintFocusCircumscribe(canvas, nodesById, pb);
    }
  }

  void _paintClusters(Canvas canvas) {
    final territoryFill = theme.isDark
        ? theme.cardSurface.withValues(alpha: 0.78)
        : theme.bgSecondary.withValues(alpha: 0.78);

    for (final cluster in snapshot.clusters) {
      final members = [
        for (final n in snapshot.placedNodes)
          if (n.clusterId == cluster.id) n,
      ];
      final cells = <HexCoord>{
        if (members.isEmpty) HexCoord(cluster.hexQ, cluster.hexR),
        for (final m in members) HexCoord(m.hexQ, m.hexR),
      };

      final loops = computeClusterHullLoops(
        cells,
        metrics.hexRadius,
        origin: metrics.origin,
        includeOneRingPadding: !cluster.isCollapsed && members.isNotEmpty,
      );
      if (loops.isEmpty) continue;

      final hullPath = Path();
      for (final loop in loops) {
        hullPath.moveTo(loop.first.dx, loop.first.dy);
        for (var i = 1; i < loop.length; i++) {
          hullPath.lineTo(loop[i].dx, loop[i].dy);
        }
        hullPath.close();
      }

      final hasSelectedMember =
          members.any((m) => selectedNodeIds.contains(m.id));
      final borderColor = hasSelectedMember
          ? theme.trace
          : (theme.isDark
              ? theme.cardBorder.withValues(alpha: 0.9)
              : theme.textPrimary.withValues(alpha: 0.85));

      // Fill fused hex hull.
      canvas.drawPath(hullPath, Paint()..color = territoryFill);

      // 4 distinct structural patterns (patternIndex 0..3, zero rainbow colors).
      final bounds = hullPath.getBounds();
      canvas.save();
      canvas.clipPath(hullPath);
      final pattern = cluster.patternIndex.abs() % 4;
      switch (pattern) {
        case 0:
          // Pattern 0: Clean solid blueprint interior with corner registration marks.
          _paintClusterCornerTicks(canvas, bounds);
        case 1:
          // Pattern 1: Double-hairline architectural interior band + faint grid ticks.
          canvas.drawPath(
            hullPath,
            Paint()
              ..color = borderColor.withValues(alpha: 0.25)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7.0,
          );
          canvas.drawPath(
            hullPath,
            Paint()
              ..color = territoryFill
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.2,
          );
        case 2:
          // Pattern 2: Sparse halftone square dot matrix.
          _paintDotMatrix(canvas, bounds, spacing: 22.0, alpha: 0.14);
        case 3:
          // Pattern 3: Dense halftone dot matrix + subtle flush -45° top stripe.
          _paintDotMatrix(canvas, bounds, spacing: 13.0, alpha: 0.16);
          _paintClusterTopHatch(canvas, bounds);
      }

      // LOD 0 monochrome geometric faction watermark centered on territory.
      if (_lod == 0 || cluster.isCollapsed) {
        _paintClusterWatermark(canvas, bounds.center, pattern);
      }
      canvas.restore();

      // Crisp 1.5px outer fused perimeter stroke.
      canvas.drawPath(
        hullPath,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = hasSelectedMember ? 2.2 : 1.5
          ..strokeJoin = StrokeJoin.miter,
      );
    }
  }

  void _paintClusterCornerTicks(Canvas canvas, Rect bounds) {
    final p = Paint()
      ..color = theme.textPrimary.withValues(alpha: 0.14)
      ..strokeWidth = 1.0;
    const step = 48.0;
    for (var x = bounds.left + 24; x < bounds.right; x += step) {
      for (var y = bounds.top + 24; y < bounds.bottom; y += step) {
        canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), p);
        canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), p);
      }
    }
  }

  void _paintDotMatrix(
    Canvas canvas,
    Rect bounds, {
    required double spacing,
    required double alpha,
  }) {
    final p = Paint()..color = theme.textPrimary.withValues(alpha: alpha);
    for (var x = bounds.left; x <= bounds.right; x += spacing) {
      for (var y = bounds.top; y <= bounds.bottom; y += spacing) {
        canvas.drawRect(Rect.fromLTWH(x, y, 2.0, 2.0), p);
      }
    }
  }

  void _paintClusterTopHatch(Canvas canvas, Rect bounds) {
    final band = Rect.fromLTWH(bounds.left, bounds.top, bounds.width, 28);
    canvas.save();
    canvas.clipRect(band);
    final p = Paint()
      ..color = theme.textPrimary.withValues(alpha: 0.12)
      ..strokeWidth = 1.4;
    for (var x = band.left - 32; x < band.right + 32; x += 9.2) {
      canvas.drawLine(Offset(x, band.bottom), Offset(x + 28, band.top), p);
    }
    canvas.restore();
  }

  void _paintClusterWatermark(Canvas canvas, Offset center, int pattern) {
    final p = Paint()
      ..color = theme.textPrimary.withValues(alpha: theme.isDark ? 0.08 : 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final outer = hexVertices(center, 54);
    final path = Path()..moveTo(outer.first.dx, outer.first.dy);
    for (var i = 1; i < 6; i++) {
      path.lineTo(outer[i].dx, outer[i].dy);
    }
    path.close();
    canvas.drawPath(path, p);

    final inner = hexVertices(center, 26);
    final innerPath = Path()..moveTo(inner.first.dx, inner.first.dy);
    for (var i = 1; i < 6; i++) {
      innerPath.lineTo(inner[i].dx, inner[i].dy);
    }
    innerPath.close();
    canvas.drawPath(innerPath, p);

    if (pattern.isOdd) {
      canvas.drawLine(outer[0], outer[3], p);
      canvas.drawLine(outer[1], outer[4], p);
    } else {
      canvas.drawLine(outer[2], outer[5], p);
    }
  }

  void _paintGhostHex(Canvas canvas, HexCoord coord, String? label) {
    final center = metrics.centerOf(coord);
    final verts = hexVertices(center, metrics.hexRadius * 0.94);
    final ring = [...verts, verts.first];

    final fillPath = Path()..moveTo(verts.first.dx, verts.first.dy);
    for (var i = 1; i < 6; i++) {
      fillPath.lineTo(verts[i].dx, verts[i].dy);
    }
    fillPath.close();
    canvas.drawPath(
      fillPath,
      Paint()..color = theme.accentPrimary.withValues(alpha: 0.14),
    );

    drawDashedPolyline(
      canvas,
      ring,
      Paint()
        ..color = theme.trace
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke,
      dash: 7.0,
      gap: 4.5,
    );

    // Crisp corner brackets inside ghost cell.
    final bracketPaint = Paint()
      ..color = theme.trace
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    const bx = 28.0;
    const by = 20.0;
    const arm = 8.0;
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        final corner = Offset(center.dx + sx * bx, center.dy + sy * by);
        canvas.drawLine(corner, Offset(corner.dx - sx * arm, corner.dy), bracketPaint);
        canvas.drawLine(corner, Offset(corner.dx, corner.dy - sy * arm), bracketPaint);
      }
    }

    _drawBadge(
      canvas,
      center,
      label ?? '(${coord.q}, ${coord.r})',
      bg: theme.accentPrimary,
      fg: theme.onAccent,
      borderColor: theme.trace,
    );
  }

  void _paintEdges(
    Canvas canvas,
    Map<String, EvidenceNode> nodesById,
    Set<String> collapsedClusterIds,
  ) {
    final cardSize =
        _lod == 0 ? const Size(128, 48) : evidenceCardSizeForLod(_lod);
    final pairCounts = <String, int>{};
    final pb = playback;

    for (final edge in snapshot.edges) {
      if (pb != null && !pb.isEdgeVisible(edge.id)) continue;

      final fromNode = nodesById[edge.fromNodeId];
      final toNode = nodesById[edge.toNodeId];
      if (fromNode == null || toNode == null) continue;
      if (!fromNode.isPlaced || !toNode.isPlaced) continue;

      // Collapse intra-cluster edges when a cluster is folded.
      if (fromNode.clusterId != null &&
          fromNode.clusterId == toNode.clusterId &&
          collapsedClusterIds.contains(fromNode.clusterId)) {
        continue;
      }

      final fromCenter = _effectiveEndpointCenter(
        fromNode,
        collapsedClusterIds,
      );
      final toCenter = _effectiveEndpointCenter(
        toNode,
        collapsedClusterIds,
      );

      final pairKey = edge.fromNodeId.compareTo(edge.toNodeId) < 0
          ? '${edge.fromNodeId}|${edge.toNodeId}'
          : '${edge.toNodeId}|${edge.fromNodeId}';
      final parallelIdx = pairCounts[pairKey] ?? 0;
      pairCounts[pairKey] = parallelIdx + 1;

      final pts = computeEvidenceEdgePolyline(
        fromCenter,
        toCenter,
        cardSize: cardSize,
        parallelIndex: parallelIdx,
      );
      if (pts.length < 2) continue;

      final isSelected = edge.id == selectedEdgeId;
      final isIncidentToSelection = selectedNodeIds.contains(edge.fromNodeId) ||
          selectedNodeIds.contains(edge.toNodeId);
      final isPlaybackActive = pb != null &&
          pb.isActive &&
          pb.activeEdgeIds.contains(edge.id);
      final isPlaybackDimmed = pb != null &&
          pb.isActive &&
          pb.activeNodeIds.isNotEmpty &&
          !isPlaybackActive &&
          !(pb.activeNodeIds.contains(edge.fromNodeId) &&
              pb.activeNodeIds.contains(edge.toNodeId));
      final isDimmed = isPlaybackDimmed ||
          (dimmedNodeIds.contains(edge.fromNodeId) &&
              dimmedNodeIds.contains(edge.toNodeId) &&
              !isSelected);

      final opacity = isDimmed ? (pb?.dimmedOpacity ?? 0.22) : 1.0;
      final grounded = edge.effectiveGrounded(fromNode);
      final hasRadarConflict = conflictingEdgeIds.contains(edge.id);
      final radarWarning = contradictionsByEdgeId[edge.id];

      final fullPath = polylinePath(pts);
      final drawProgress =
          isPlaybackActive ? pb.edgeDrawProgress.clamp(0.0, 1.0) : 1.0;
      final effectivePath = drawProgress >= 0.999
          ? fullPath
          : _extractProgressPath(fullPath, drawProgress);

      final Color strokeColor;
      var strokeWidth = 1.5;
      switch (edge.kind) {
        case EvidenceEdgeKind.supports:
          strokeColor = (isSelected || isIncidentToSelection || isPlaybackActive)
              ? theme.trace
              : (grounded
                  ? theme.trace.withValues(alpha: 0.88)
                  : theme.textSecondary);
          strokeWidth = isSelected ? 2.5 : (grounded ? 1.6 : 1.4);
        case EvidenceEdgeKind.timeline:
          strokeColor = isSelected ? theme.trace : theme.textSecondary;
          strokeWidth = isSelected ? 2.3 : 1.25;
        case EvidenceEdgeKind.contradicts:
          strokeColor = theme.textPrimary;
          strokeWidth = isSelected ? 2.4 : 1.8;
        case EvidenceEdgeKind.identity:
          strokeColor = isSelected ? theme.trace : theme.trace.withValues(alpha: 0.85);
          strokeWidth = isSelected ? 2.4 : 1.55;
        case EvidenceEdgeKind.hypothesis:
          strokeColor = isSelected ? theme.trace : theme.cardBorder;
          strokeWidth = isSelected ? 2.2 : 1.4;
      }

      final paint = Paint()
        ..color = strokeColor.withValues(alpha: strokeColor.a * opacity)
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.miter;

      if (edge.kind == EvidenceEdgeKind.contradicts) {
        _drawDoubleTrackDashed(canvas, pts, paint, drawProgress);
      } else if (edge.kind == EvidenceEdgeKind.identity) {
        _drawDashDotPath(canvas, effectivePath, paint);
      } else if (!grounded || edge.kind == EvidenceEdgeKind.hypothesis) {
        // "No source, no solid line" epistemic grammar.
        _drawDashedPath(canvas, effectivePath, paint, dash: 6.5, gap: 4.5);
      } else {
        canvas.drawPath(effectivePath, paint);
      }

      // Endpoint 3×3 solder ticks (`aicSchematic` precision).
      final tickPaint = Paint()
        ..color = strokeColor.withValues(alpha: opacity);
      canvas.drawRect(
        Rect.fromCenter(center: pts.first, width: 4.0, height: 4.0),
        tickPaint,
      );
      if (drawProgress >= 0.98) {
        canvas.drawRect(
          Rect.fromCenter(center: pts.last, width: 4.0, height: 4.0),
          tickPaint,
        );
      }

      // Directional chevron near target endpoint.
      if (drawProgress >= 0.82 && edge.kind != EvidenceEdgeKind.identity) {
        final filledChevron = grounded &&
            edge.kind != EvidenceEdgeKind.hypothesis &&
            edge.kind != EvidenceEdgeKind.contradicts;
        _drawArrowHead(
          canvas,
          pts,
          t: 0.88,
          color: strokeColor.withValues(alpha: opacity),
          filled: filledChevron,
          size: isSelected ? 7.5 : 6.2,
        );
      }

      // Midpoint semantic badge / symbol.
      if (drawProgress >= 0.55) {
        final mid = _polylinePointAt(pts, 0.5);
        if (edge.kind == EvidenceEdgeKind.identity) {
          _drawDiamond(
            canvas,
            mid,
            size: isSelected ? 6.5 : 5.5,
            color: strokeColor.withValues(alpha: opacity),
          );
          if (edge.label.trim().isNotEmpty && _lod >= 1) {
            _drawBadge(
              canvas,
              mid + const Offset(0, -16),
              edge.label.trim(),
              bg: theme.cardSurface,
              fg: theme.textPrimary,
              borderColor: theme.cardBorder,
              opacity: opacity,
            );
          }
        } else if (edge.kind == EvidenceEdgeKind.contradicts) {
          final text = edge.label.trim().isEmpty ? '冲突' : edge.label.trim();
          _drawBadge(
            canvas,
            mid,
            text,
            bg: theme.accentPrimary,
            fg: theme.onAccent,
            borderColor: theme.trace,
            opacity: opacity,
          );
        } else if (hasRadarConflict && radarWarning != null) {
          // Offline Canon Radar warning flag (accentPrimary + onAccent, never red!).
          final flagText =
              radarWarning.kind == EvidenceContradictionKind.temporalInversion
                  ? '时间倒置'
                  : '平行世界';
          _drawBadge(
            canvas,
            mid,
            flagText,
            bg: theme.accentPrimary,
            fg: theme.onAccent,
            borderColor: theme.trace,
            opacity: opacity,
          );
        } else if (edge.kind == EvidenceEdgeKind.timeline) {
          final deltaLabel = _timelineEdgeLabel(edge, fromNode, toNode);
          if (deltaLabel.isNotEmpty && _lod >= 1) {
            _drawBadge(
              canvas,
              mid,
              deltaLabel,
              bg: theme.cardSurface,
              fg: evidenceAccentInk(theme),
              borderColor: theme.cardBorder,
              opacity: opacity,
            );
          }
        } else if (edge.label.trim().isNotEmpty && _lod >= 1) {
          _drawBadge(
            canvas,
            mid,
            edge.label.trim(),
            bg: theme.cardSurface,
            fg: theme.textPrimary,
            borderColor: isSelected ? theme.trace : theme.cardBorder,
            opacity: opacity,
          );
        }
      }
    }
  }

  void _paintFocusCircumscribe(
    Canvas canvas,
    Map<String, EvidenceNode> nodesById,
    EvidencePlaybackVisualState pb,
  ) {
    final cardSize = evidenceCardSizeForLod(_lod == 0 ? 1 : _lod);
    final scanT = pb.focusScanProgress.clamp(0.0, 1.0);
    for (final nodeId in pb.activeNodeIds) {
      final node = nodesById[nodeId];
      if (node == null || !node.isPlaced) continue;
      final center = metrics.centerOf(HexCoord(node.hexQ, node.hexR));
      final rect = Rect.fromCenter(
        center: center,
        width: cardSize.width + 14,
        height: cardSize.height + 14,
      );
      final perim = Path()..addRect(rect);
      final partial = scanT <= 0.01
          ? perim
          : _extractProgressPath(perim, scanT);
      canvas.drawPath(
        partial,
        Paint()
          ..color = theme.trace
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );

      // Four corner reticle ticks.
      final tickPaint = Paint()
        ..color = theme.accentPrimary
        ..strokeWidth = 2.2;
      const arm = 10.0;
      for (final corner in [
        (rect.topLeft, 1.0, 1.0),
        (rect.topRight, -1.0, 1.0),
        (rect.bottomRight, -1.0, -1.0),
        (rect.bottomLeft, 1.0, -1.0),
      ]) {
        final c = corner.$1;
        canvas.drawLine(c, Offset(c.dx + corner.$2 * arm, c.dy), tickPaint);
        canvas.drawLine(c, Offset(c.dx, c.dy + corner.$3 * arm), tickPaint);
      }
    }
  }

  Offset _effectiveEndpointCenter(
    EvidenceNode node,
    Set<String> collapsedClusterIds,
  ) {
    if (node.clusterId != null && collapsedClusterIds.contains(node.clusterId)) {
      final cluster = snapshot.clusterById(node.clusterId!);
      if (cluster != null) {
        return _clusterAnchorWorld(snapshot, cluster, metrics);
      }
    }
    return metrics.centerOf(HexCoord(node.hexQ, node.hexR));
  }

  String _timelineEdgeLabel(
    EvidenceEdge edge,
    EvidenceNode from,
    EvidenceNode to,
  ) {
    if (edge.label.trim().isNotEmpty) return edge.label.trim();
    final a = from.effectiveYearStart;
    final b = to.effectiveYearStart;
    if (a != null && b != null) {
      final diff = b - a;
      if (diff == 0) return '同年';
      return diff > 0 ? '+$diff 年' : '$diff 年';
    }
    return '';
  }

  Path _extractProgressPath(Path source, double t) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      final len = metric.length * t;
      if (len > 0) {
        out.addPath(metric.extractPath(0, len), Offset.zero);
      }
    }
    return out;
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    double dash = 6.0,
    double gap = 4.0,
  }) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = math.min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  void _drawDashDotPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      var isDash = true;
      while (d < metric.length) {
        final seg = isDash ? 8.0 : 2.2;
        final end = math.min(d + seg, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += seg + 3.6;
        isDash = !isDash;
      }
    }
  }

  void _drawDoubleTrackDashed(
    Canvas canvas,
    List<Offset> pts,
    Paint paint,
    double progress,
  ) {
    for (final side in const [-2.2, 2.2]) {
      final shifted = <Offset>[];
      for (var i = 0; i < pts.length; i++) {
        final prev = i > 0 ? pts[i - 1] : pts[i];
        final next = i < pts.length - 1 ? pts[i + 1] : pts[i];
        final dir = next - prev;
        final len = dir.distance;
        final normal = len < 1e-3
            ? Offset.zero
            : Offset(-dir.dy / len * side, dir.dx / len * side);
        shifted.add(pts[i] + normal);
      }
      final path = progress >= 0.999
          ? polylinePath(shifted)
          : _extractProgressPath(polylinePath(shifted), progress);
      _drawDashedPath(canvas, path, paint, dash: 7.0, gap: 4.0);
    }
  }

  void _drawArrowHead(
    Canvas canvas,
    List<Offset> pts, {
    required double t,
    required Color color,
    required bool filled,
    double size = 6.5,
  }) {
    final posAndAngle = _polylinePointAndAngleAt(pts, t);
    final tip = posAndAngle.$1;
    final angle = posAndAngle.$2;
    final p1 = Offset(
      tip.dx - size * math.cos(angle - 0.52),
      tip.dy - size * math.sin(angle - 0.52),
    );
    final p2 = Offset(
      tip.dx - size * math.cos(angle + 0.52),
      tip.dy - size * math.sin(angle + 0.52),
    );
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    if (filled) {
      canvas.drawPath(path, Paint()..color = color);
    } else {
      canvas.drawPath(
        path,
        Paint()..color = theme.bgPrimary,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  void _drawDiamond(
    Canvas canvas,
    Offset center, {
    required double size,
    required Color color,
  }) {
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..lineTo(center.dx + size, center.dy)
      ..lineTo(center.dx, center.dy + size)
      ..lineTo(center.dx - size, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawBadge(
    Canvas canvas,
    Offset center,
    String text, {
    required Color bg,
    required Color fg,
    required Color borderColor,
    double opacity = 1.0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: sairaStyle(
          size: 12,
          weight: 700,
          width: 112,
          tabular: true,
          color: fg.withValues(alpha: opacity),
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 160);

    final rect = Rect.fromCenter(
      center: center,
      width: tp.width + 12,
      height: tp.height + 6,
    );
    canvas.drawRect(
      rect,
      Paint()..color = bg.withValues(alpha: opacity),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = borderColor.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    tp.paint(
      canvas,
      Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
    );
  }

  Offset _polylinePointAt(List<Offset> pts, double t) =>
      _polylinePointAndAngleAt(pts, t).$1;

  (Offset, double) _polylinePointAndAngleAt(List<Offset> pts, double t) {
    var total = 0.0;
    final segLens = <double>[];
    for (var i = 0; i < pts.length - 1; i++) {
      final l = (pts[i + 1] - pts[i]).distance;
      segLens.add(l);
      total += l;
    }
    if (total < 1e-3) return (pts.first, 0.0);
    var target = total * t.clamp(0.0, 1.0);
    for (var i = 0; i < segLens.length; i++) {
      if (target <= segLens[i] || i == segLens.length - 1) {
        final a = pts[i];
        final b = pts[i + 1];
        final frac =
            segLens[i] == 0 ? 0.0 : (target / segLens[i]).clamp(0.0, 1.0);
        return (Offset.lerp(a, b, frac)!, math.atan2(b.dy - a.dy, b.dx - a.dx));
      }
      target -= segLens[i];
    }
    return (pts.last, 0.0);
  }

  @override
  bool shouldRepaint(EvidenceWorldPainter old) =>
      old.theme.isDark != theme.isDark ||
      old.snapshot != snapshot ||
      old.scale != scale ||
      old.selectedNodeIds != selectedNodeIds ||
      old.selectedEdgeId != selectedEdgeId ||
      old.conflictingEdgeIds != conflictingEdgeIds ||
      old.dimmedNodeIds != dimmedNodeIds ||
      old.linkSourceNodeId != linkSourceNodeId ||
      old.ghostHex != ghostHex ||
      old.ghostHexLabel != ghostHexLabel ||
      old.playback != playback;
}

/// Computes the world-space anchor center for a cluster's straddling nameplate.
Offset _clusterAnchorWorld(
  EvidenceBoardSnapshot snapshot,
  EvidenceCluster cluster,
  EvidenceWorldMetrics metrics,
) {
  final members = [
    for (final n in snapshot.placedNodes)
      if (n.clusterId == cluster.id) n,
  ];
  if (members.isEmpty) {
    return metrics.centerOf(HexCoord(cluster.hexQ, cluster.hexR));
  }
  return hexClusterCenter(
    [for (final m in members) HexCoord(m.hexQ, m.hexR)],
    metrics.hexRadius,
    metrics.origin,
  );
}

/// Public helper returning a cluster's world-space centroid (for LOD 0
/// nameplates, camera jumps, and drag gestures).
Offset evidenceClusterWorldCenter(
  EvidenceBoardSnapshot snapshot,
  EvidenceCluster cluster,
  EvidenceWorldMetrics metrics,
) =>
    _clusterAnchorWorld(snapshot, cluster, metrics);

/// Public helper returning a cluster's top-edge nameplate world coordinate in
/// LOD 1/2 so straddling headers sit cleanly along the upper fused hull ridge.
Offset evidenceClusterHeaderWorldPos(
  EvidenceBoardSnapshot snapshot,
  EvidenceCluster cluster,
  EvidenceWorldMetrics metrics,
) {
  final members = [
    for (final n in snapshot.placedNodes)
      if (n.clusterId == cluster.id) n,
  ];
  if (members.isEmpty || cluster.isCollapsed) {
    return _clusterAnchorWorld(snapshot, cluster, metrics);
  }
  var sumX = 0.0;
  var minY = double.infinity;
  for (final m in members) {
    final c = metrics.centerOf(HexCoord(m.hexQ, m.hexR));
    sumX += c.dx;
    if (c.dy < minY) minY = c.dy;
  }
  return Offset(sumX / members.length, minY - metrics.hexRadius * 1.18);
}
