import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

/// Unified calm two-tier line palette shared across Macro and Micro hex graphs.
abstract final class HexLinePalette {
  static const Color normal = Color(0xBA323944);
  static const Color active = Color(0xE80C7EA8);
  static const Color muted = Color(0x964A5260);
}

/// Axial flat-top hexagon coordinate `(q, r)`.
class HexCoord {
  const HexCoord(this.q, this.r);

  /// Creates an axial coordinate from odd-q offset `(col, row)`.
  factory HexCoord.offset(int col, int row) => HexCoord(col, row - (col >> 1));

  final int q;
  final int r;

  @override
  bool operator ==(Object other) =>
      other is HexCoord && other.q == q && other.r == r;

  @override
  int get hashCode => Object.hash(q, r);

  @override
  String toString() => 'HexCoord($q, $r)';
}

/// Six axial neighbor directions matching flat-top hex edge indices `0..5`.
const List<HexCoord> hexNeighborDirs = [
  HexCoord(1, 0),
  HexCoord(0, 1),
  HexCoord(-1, 1),
  HexCoord(-1, 0),
  HexCoord(0, -1),
  HexCoord(1, -1),
];

/// World-space center of flat-top hexagon [h].
Offset hexCenter(HexCoord h, double radius, Offset origin) {
  final x = radius * 1.5 * h.q;
  final y = radius * math.sqrt(3) * (h.r + h.q / 2.0);
  return Offset(origin.dx + x, origin.dy + y);
}

/// Centroid of a multi-hex cluster [cells].
Offset hexClusterCenter(List<HexCoord> cells, double radius, Offset origin) {
  var sx = 0.0;
  var sy = 0.0;
  for (final h in cells) {
    final p = hexCenter(h, radius, origin);
    sx += p.dx;
    sy += p.dy;
  }
  return Offset(sx / cells.length, sy / cells.length);
}

/// Six vertices of a flat-top hexagon centered at [center] (index 0 = `0°`
/// right tip, index 3 = `180°` left tip).
List<Offset> hexVertices(Offset center, double radius) => List.generate(6, (i) {
      final angle = math.pi / 3.0 * i;
      return Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
    });

/// Canonical undirected edge key between two vertex keys.
String undirectedHexEdgeKey(String a, String b) =>
    a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

/// Exact vertex-edge graph of a regular flat-top hexagonal tessellation over
/// [bounds], supporting center-aligned outward port selection and strict
/// dot-to-dot hex-edge A* pathfinding.
class HexVertexGraph {
  HexVertexGraph({
    required this.radius,
    required this.origin,
    required Size bounds,
  }) {
    final stepX = radius * 1.5;
    final stepY = radius * math.sqrt(3);
    final minCol = ((-origin.dx) / stepX).floor() - 2;
    final maxCol = ((bounds.width - origin.dx) / stepX).ceil() + 2;
    final minRow = ((-origin.dy) / stepY).floor() - 2;
    final maxRow = ((bounds.height - origin.dy) / stepY).ceil() + 2;

    for (var col = minCol; col <= maxCol; col++) {
      for (var row = minRow; row <= maxRow; row++) {
        final h = HexCoord.offset(col, row);
        final verts = hexVertices(hexCenter(h, radius, origin), radius);
        final keys = [for (final v in verts) keyOf(v)];
        for (var i = 0; i < 6; i++) {
          final k1 = keys[i];
          final k2 = keys[(i + 1) % 6];
          positions.putIfAbsent(k1, () => verts[i]);
          positions.putIfAbsent(k2, () => verts[(i + 1) % 6]);
          (adj[k1] ??= <String>{}).add(k2);
          (adj[k2] ??= <String>{}).add(k1);
        }
      }
    }
  }

  final double radius;
  final Offset origin;
  final Map<String, Offset> positions = {};
  final Map<String, Set<String>> adj = {};

  String keyOf(Offset p) => '${(p.dx * 2).round()}_${(p.dy * 2).round()}';

  String nearestVertex(Offset target, {bool preferSameY = false}) {
    var best = positions.keys.first;
    var bestScore = double.infinity;
    final col = ((target.dx - origin.dx) / (1.5 * radius)).round();
    final row = ((target.dy - origin.dy) / (math.sqrt(3) * radius)).floor();
    final nearby = <String>{};
    for (var x = col - 1; x <= col + 1; x++) {
      for (var y = row - 1; y <= row + 1; y++) {
        final center = hexCenter(HexCoord.offset(x, y), radius, origin);
        for (final vertex in hexVertices(center, radius)) {
          final key = keyOf(vertex);
          if (positions.containsKey(key)) nearby.add(key);
        }
      }
    }
    for (final key in nearby.isEmpty ? positions.keys : nearby) {
      final vertex = positions[key]!;
      final dx = (vertex.dx - target.dx).abs();
      final dy = (vertex.dy - target.dy).abs();
      final score = preferSameY ? dx + dy * 4.0 : dx * dx + dy * dy;
      if (score < bestScore) {
        bestScore = score;
        best = key;
      }
    }
    return best;
  }

  /// Picks the hex vertex closest to [center] biased toward [target], avoiding
  /// arbitrary tie-breaks among the 6 equidistant vertices of a hex center.
  String nearestVertexTowards(Offset center, Offset target) {
    final delta = target - center;
    final dist = delta.distance;
    if (dist < 1e-3) return nearestVertex(center);
    final probe = center + (delta / dist) * (radius * 0.72);
    return nearestVertex(probe);
  }

  Set<String> interiorVerticesOf(List<HexCoord> cells) {
    final cellSet = cells.toSet();
    final allVerts = <String>{};
    final boundaryVerts = <String>{};
    for (final h in cells) {
      final verts = hexVertices(hexCenter(h, radius, origin), radius);
      for (var i = 0; i < 6; i++) {
        final k1 = keyOf(verts[i]);
        final k2 = keyOf(verts[(i + 1) % 6]);
        allVerts.add(k1);
        final nb = HexCoord(
          h.q + hexNeighborDirs[i].q,
          h.r + hexNeighborDirs[i].r,
        );
        if (!cellSet.contains(nb)) {
          boundaryVerts.add(k1);
          boundaryVerts.add(k2);
        }
      }
    }
    return allVerts.difference(boundaryVerts);
  }

  /// Every hex edge belonging to any cell in [cells] (both interior and
  /// perimeter). Passing these in `blockedEdges` guarantees connecting lines
  /// never crawl along a cluster's border.
  Set<String> allClusterEdgesOf(List<HexCoord> cells) {
    final edges = <String>{};
    for (final h in cells) {
      final verts = hexVertices(hexCenter(h, radius, origin), radius);
      for (var i = 0; i < 6; i++) {
        edges.add(undirectedHexEdgeKey(keyOf(verts[i]), keyOf(verts[(i + 1) % 6])));
      }
    }
    return edges;
  }

  Set<String> allVerticesOf(List<HexCoord> cells) {
    final out = <String>{};
    for (final h in cells) {
      for (final v in hexVertices(hexCenter(h, radius, origin), radius)) {
        out.add(keyOf(v));
      }
    }
    return out;
  }

  /// Selects an outward-facing convex outer-boundary vertex closest to the
  /// cluster's vertical center on the side facing [toward].
  String centerAlignedPort(
    List<HexCoord> cells,
    Offset clusterCenter,
    Offset toward,
    Set<String> blockedEdges,
  ) {
    final cellSet = cells.toSet();
    final candidates = <String>{};
    for (final h in cells) {
      final verts = hexVertices(hexCenter(h, radius, origin), radius);
      for (var i = 0; i < 6; i++) {
        final nb = HexCoord(
          h.q + hexNeighborDirs[i].q,
          h.r + hexNeighborDirs[i].r,
        );
        if (!cellSet.contains(nb)) {
          candidates.add(keyOf(verts[i]));
          candidates.add(keyOf(verts[(i + 1) % 6]));
        }
      }
    }

    final outward = candidates
        .where(
          (k) => (adj[k] ?? const <String>{}).any(
            (n) => !blockedEdges.contains(undirectedHexEdgeKey(k, n)),
          ),
        )
        .toList();
    final pool = outward.isNotEmpty ? outward : candidates.toList();

    final dir = toward - clusterCenter;
    final horizontalDominant = dir.dx.abs() >= dir.dy.abs() * 0.7;

    var best = pool.first;
    var bestScore = double.infinity;
    for (final k in pool) {
      final p = positions[k]!;
      final toTarget = (p - toward).distance;
      final centerAlign = horizontalDominant
          ? (p.dy - clusterCenter.dy).abs() * 2.4
          : (p.dx - clusterCenter.dx).abs() * 0.9;
      final score = toTarget * 1.2 + centerAlign;
      if (score < bestScore) {
        bestScore = score;
        best = k;
      }
    }
    return best;
  }

  /// Shortest dot-to-dot path strictly along hex edges (`0° / ±60°`).
  List<Offset> findHexEdgePath(
    String startKey,
    String goalKey, {
    Set<String> hardBlockedVerts = const {},
    Set<String> blockedEdges = const {},
    Set<String> softAvoidVerts = const {},
  }) {
    if (startKey == goalKey) return [positions[startKey]!];
    final startPos = positions[startKey]!;
    final goalPos = positions[goalKey]!;

    final dist = <String, double>{startKey: 0.0};
    final prev = <String, String>{};
    final open = SplayTreeSet<(double f, String k)>((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    open.add(((startPos - goalPos).distance, startKey));
    final closed = <String>{};

    while (open.isNotEmpty) {
      final (_, cur) = open.first;
      open.remove(open.first);
      if (cur == goalKey) break;
      if (!closed.add(cur)) continue;

      final gCur = dist[cur]!;
      for (final nb in adj[cur] ?? const <String>{}) {
        if (closed.contains(nb)) continue;
        if (blockedEdges.contains(undirectedHexEdgeKey(cur, nb))) continue;
        if (nb != goalKey && nb != startKey && hardBlockedVerts.contains(nb)) {
          continue;
        }
        final nbPos = positions[nb]!;
        var stepCost = radius;
        if (nb != goalKey && nb != startKey && softAvoidVerts.contains(nb)) {
          stepCost += radius * 4.0;
        }
        final ng = gCur + stepCost;
        if (ng < (dist[nb] ?? double.infinity)) {
          dist[nb] = ng;
          prev[nb] = cur;
          final h = (nbPos - goalPos).distance * 0.99;
          open.add((ng + h, nb));
        }
      }
    }

    if (!prev.containsKey(goalKey)) {
      if (blockedEdges.isNotEmpty) {
        return findHexEdgePath(
          startKey,
          goalKey,
          hardBlockedVerts: hardBlockedVerts,
          softAvoidVerts: softAvoidVerts,
        );
      }
      return [startPos, goalPos];
    }

    final out = <Offset>[];
    String? k = goalKey;
    while (k != null) {
      out.add(positions[k]!);
      k = prev[k];
    }
    return out.reversed.toList();
  }

  /// Routes a horizontal main-chain edge between two micro cards placed on real
  /// hex centers [a] and [b], exiting strictly horizontally via `(a.dx ± r, a.dy)
  /// -> (a.dx ± 2r, a.dy)` and entering via `(b.dx ∓ 2r, b.dy) -> (b.dx ∓ r, b.dy)`.
  List<Offset> routeHorizontalCardEdge(Offset a, Offset b) {
    final dir = b.dx >= a.dx ? 1.0 : -1.0;
    final aTip = Offset(a.dx + dir * radius, a.dy);
    final aOuter = Offset(a.dx + dir * radius * 2.0, a.dy);
    final bTip = Offset(b.dx - dir * radius, b.dy);
    final bOuter = Offset(b.dx - dir * radius * 2.0, b.dy);

    final startKey = nearestVertex(aOuter, preferSameY: true);
    final goalKey = nearestVertex(bOuter, preferSameY: true);
    final midPts = findHexEdgePath(startKey, goalKey);
    return [a, aTip, ...midPts, bTip, b];
  }
}

Path polylinePath(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    path.lineTo(pts[i].dx, pts[i].dy);
  }
  return path;
}

void drawDashedPolyline(
  Canvas canvas,
  List<Offset> pts,
  Paint paint, {
  double dash = 5.0,
  double gap = 3.5,
}) {
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    final dist = (b - a).distance;
    if (dist < 1) continue;
    final dir = (b - a) / dist;
    var cur = 0.0;
    while (cur < dist) {
      final end = math.min(cur + dash, dist);
      canvas.drawLine(a + dir * cur, a + dir * end, paint);
      cur += dash + gap;
    }
  }
}

void drawPolylineChevron(
  Canvas canvas,
  List<Offset> pts,
  double t,
  Color color, {
  double size = 4.8,
  double strokeWidth = 1.6,
  bool reversed = false,
}) {
  var total = 0.0;
  final segLens = <double>[];
  for (var i = 0; i < pts.length - 1; i++) {
    final l = (pts[i + 1] - pts[i]).distance;
    segLens.add(l);
    total += l;
  }
  if (total < 12) return;
  var target = total * t;
  for (var i = 0; i < segLens.length; i++) {
    if (target <= segLens[i] || i == segLens.length - 1) {
      final a = pts[i];
      final b = pts[i + 1];
      final frac =
          segLens[i] == 0 ? 0.0 : (target / segLens[i]).clamp(0.0, 1.0);
      final tip = Offset.lerp(a, b, frac)!;
      var angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      if (reversed) angle += math.pi;
      final path = Path()
        ..moveTo(
          tip.dx - size * math.cos(angle - 0.65),
          tip.dy - size * math.sin(angle - 0.65),
        )
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - size * math.cos(angle + 0.65),
          tip.dy - size * math.sin(angle + 0.65),
        );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke,
      );
      return;
    }
    target -= segLens[i];
  }
}
