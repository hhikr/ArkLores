import 'dart:math' as math;
import 'dart:ui';

import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('findHexEdgePath walks strictly along real hex edges (0° / ±60°)', () {
    const radius = 22.0;
    const origin = Offset(40, 180);
    final graph = HexVertexGraph(
      radius: radius,
      origin: origin,
      bounds: const Size(915, 412),
    );
    final start = graph.nearestVertex(const Offset(100, 180));
    final goal = graph.nearestVertex(const Offset(360, 260));
    final pts = graph.findHexEdgePath(start, goal);

    expect(pts.length, greaterThan(2));
    for (var i = 0; i < pts.length - 1; i++) {
      final d = pts[i + 1] - pts[i];
      expect(d.distance, closeTo(radius, 0.6));
      final deg = (math.atan2(d.dy, d.dx) * 180 / math.pi).round();
      final mod60 = ((deg % 60) + 60) % 60;
      expect(math.min(mod60, 60 - mod60), lessThanOrEqualTo(2));
    }
  });

  test('macro clusters separated by Δcol=3 connect in 3 clean edges with zero border crawl', () {
    const radius = 22.0;
    const origin = Offset(38, 184);
    final graph = HexVertexGraph(
      radius: radius,
      origin: origin,
      bounds: const Size(915, 412),
    );

    final c1080 = [
      HexCoord.offset(4, 0),
      HexCoord.offset(5, -1),
      HexCoord.offset(5, 0),
      HexCoord.offset(6, 0),
    ];
    final c1096 = [HexCoord.offset(9, 0)];
    final blockedEdges = {
      ...graph.allClusterEdgesOf(c1080),
      ...graph.allClusterEdgesOf(c1096),
    };
    final interiorVerts = {
      ...graph.interiorVerticesOf(c1080),
      ...graph.interiorVerticesOf(c1096),
    };
    final centerA = hexClusterCenter(c1080, radius, origin);
    final centerB = hexClusterCenter(c1096, radius, origin);

    final startKey = graph.centerAlignedPort(c1080, centerA, centerB, blockedEdges);
    final goalKey = graph.centerAlignedPort(c1096, centerB, centerA, blockedEdges);
    final pts = graph.findHexEdgePath(
      startKey,
      goalKey,
      hardBlockedVerts: interiorVerts,
      blockedEdges: blockedEdges,
    );

    // 3 hex edges -> 4 vertices: 0° -> +60° -> 0°
    expect(pts.length, 4);
    expect((pts.first.dy - centerA.dy).abs(), lessThan(1.0));
    expect((pts.last.dy - centerB.dy).abs(), lessThan(1.0));
    for (var i = 0; i < pts.length - 1; i++) {
      final k1 = graph.keyOf(pts[i]);
      final k2 = graph.keyOf(pts[i + 1]);
      expect(blockedEdges.contains(undirectedHexEdgeKey(k1, k2)), isFalse);
    }
  });

  test('micro portrait cards on hex centers exit and enter strictly horizontally at vertical center', () {
    const radius = 18.0;
    const origin = Offset(98, 212);
    final graph = HexVertexGraph(
      radius: radius,
      origin: origin,
      bounds: const Size(915, 412),
    );
    final a = hexCenter(HexCoord.offset(0, 1), radius, origin);
    final b = hexCenter(HexCoord.offset(5, -1), radius, origin);

    final fullPts = graph.routeHorizontalCardEdge(a, b);
    // First visible stub exits horizontally across portrait right border (a.dx + 27) at y == a.dy
    expect(fullPts[0], a);
    expect(fullPts[1], Offset(a.dx + radius, a.dy));
    expect((fullPts[2].dx - (a.dx + radius * 2)).abs(), lessThan(1.0));
    expect((fullPts[2].dy - a.dy).abs(), lessThan(0.5));
    // Last visible stub enters horizontally across portrait left border (b.dx - 27) at y == b.dy
    expect(fullPts.last, b);
    expect(fullPts[fullPts.length - 2], Offset(b.dx - radius, b.dy));
    expect((fullPts[fullPts.length - 3].dx - (b.dx - radius * 2)).abs(), lessThan(1.0));
    expect((fullPts[fullPts.length - 3].dy - b.dy).abs(), lessThan(0.5));
  });
}
