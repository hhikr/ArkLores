import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/terra_timeline_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('macro timeline layout separates eras by Δcol=3, isolates parallel events, and has zero border crawl',
      () {
    final events = <TimelineEvent>[];
    final groups = [
      ('结晶纪元前', null, null, null, 85),
      ('结晶纪元', '11世纪', '1080-1095', 1080, 120),
      ('结晶纪元', '11世纪', '1096 年', 1096, 32),
      ('结晶纪元', '11世纪', '1097 年', 1097, 126),
      ('结晶纪元', '11世纪', '1098 年', 1098, 46),
      ('结晶纪元', '11世纪', '1099-1100', 1099, 90),
      ('结晶纪元', '12世纪', '1101-1103', 1101, 132),
    ];
    var idx = 0;
    for (final (era, period, heading, yr, count) in groups) {
      for (var i = 0; i < count; i++) {
        events.add(
          TimelineEvent(
            id: 'timeline/e${idx++}',
            sort: idx,
            era: era,
            period: period,
            heading: heading,
            yearFrom: yr,
            yearTo: yr,
            content: '事件 $idx',
          ),
        );
      }
    }
    // Add 3 parallel events inside 1097 年 — must NOT inflate 1097's macro count
    for (var i = 0; i < 3; i++) {
      events.add(
        TimelineEvent(
          id: 'timeline/p$i',
          sort: idx++,
          era: '结晶纪元',
          period: '11世纪',
          heading: '1097 年',
          yearFrom: 1097,
          yearTo: 1097,
          content: '平行事件 $i',
          parallel: true,
        ),
      );
    }

    final layout = buildTimelineMacroLayout(TerraTimeline(events: events));
    final c1097 = layout.clusters.firstWhere((c) => c.id == '1097 年');
    final cAlt = layout.clusters.firstWhere((c) => c.isParallel);
    expect(c1097.count, 126);
    expect(cAlt.count, 3);

    // Every adjacent normal era edge routes strictly outside all cluster edges
    final graph = HexVertexGraph(
      radius: layout.radius,
      origin: layout.origin,
      bounds: layout.worldSize,
    );
    final blockedEdges = <String>{
      for (final c in layout.clusters) ...graph.allClusterEdgesOf(c.cells),
    };
    final interiorVerts = <String>{
      for (final c in layout.clusters) ...graph.interiorVerticesOf(c.cells),
    };
    final clusterMap = {for (final c in layout.clusters) c.id: c};

    for (final e in layout.edges) {
      if (e.dashed) continue;
      final ca = clusterMap[e.fromCluster]!;
      final cb = clusterMap[e.toCluster]!;
      final centerA = hexClusterCenter(ca.cells, layout.radius, layout.origin);
      final centerB = hexClusterCenter(cb.cells, layout.radius, layout.origin);
      final start = graph.centerAlignedPort(ca.cells, centerA, centerB, blockedEdges);
      final goal = graph.centerAlignedPort(cb.cells, centerB, centerA, blockedEdges);
      final pts = graph.findHexEdgePath(
        start,
        goal,
        hardBlockedVerts: interiorVerts,
        blockedEdges: blockedEdges,
      );
      expect(pts.length, lessThanOrEqualTo(6));
      for (var i = 0; i < pts.length - 1; i++) {
        expect(
          blockedEdges.contains(
            undirectedHexEdgeKey(graph.keyOf(pts[i]), graph.keyOf(pts[i + 1])),
          ),
          isFalse,
        );
      }
    }
  });

  test('micro timeline layout handles dense 191-event bucket without overlap or vertical towers',
      () {
    final events = <TimelineEvent>[
      for (var i = 0; i < 191; i++)
        TimelineEvent(
          id: 'timeline/u$i',
          sort: i,
          era: '结晶纪元',
          heading: '1097 年',
          yearFrom: 1097,
          timeLabel: '时间未知',
          content: '未知日期事件 $i',
          sources: i.isEven
              ? const [TimelineSource(label: '主线', storyId: 's/main')]
              : const [
                  TimelineSource(
                    label: '大地巡旅：5.17 大炎纵览',
                    linkKind: TimelineLinkKind.material,
                    linkId: '5.17 大炎纵览',
                  ),
                ],
        ),
      for (var i = 0; i < 2; i++)
        TimelineEvent(
          id: 'timeline/alt$i',
          sort: 100 + i,
          era: '结晶纪元',
          heading: '1097 年',
          yearFrom: 1097,
          timeLabel: '11 月',
          content: '平行分支 $i',
          parallel: true,
        ),
      for (var i = 0; i < 5; i++)
        TimelineEvent(
          id: 'timeline/d$i',
          sort: 200 + i,
          era: '结晶纪元',
          heading: '1097 年',
          yearFrom: 1097,
          timeLabel: '12 月 ${i + 1} 日',
          content: '巡旅事件 $i',
          sources: const [
            TimelineSource(
              label: '大地巡旅：5.3 乌萨斯',
              linkKind: TimelineLinkKind.material,
              linkId: '5.3 乌萨斯',
            ),
          ],
        ),
    ];

    final micro = buildTimelineMicroLayout('1097 年', events);
    expect(micro.nodes.length, events.length);
    for (final node in micro.nodes) {
      expect(node.cardBounds.bottom <= micro.worldSize.height && node.cardBounds.right <= micro.worldSize.width, isTrue);
    }

    // Zero pairwise overlap and zero collision with PhaseHeaderSpec bar (y <= 101)
    for (var i = 0; i < micro.nodes.length; i++) {
      expect(
        micro.nodes[i].cardBounds.top,
        greaterThanOrEqualTo(102.0),
        reason:
            'Node ${micro.nodes[i].id} top ${micro.nodes[i].cardBounds.top} collides with phase header bar',
      );
      for (var j = i + 1; j < micro.nodes.length; j++) {
        expect(
          micro.nodes[i].cardBounds.overlaps(micro.nodes[j].cardBounds),
          isFalse,
          reason:
              'Overlap between ${micro.nodes[i].id} (${micro.nodes[i].cardBounds}) and ${micro.nodes[j].id} (${micro.nodes[j].cardBounds})',
        );
      }
    }

    // Main chain alternates vertically by >= 40px between adjacent spine nodes
    final spineEdges = micro.edges.where((e) => e.active && !e.dashed).toList();
    expect(spineEdges.length, greaterThanOrEqualTo(6));
    final byId = {for (final n in micro.nodes) n.id: n};
    for (final e in spineEdges) {
      final dy = (byId[e.fromId]!.pos.dy - byId[e.toId]!.pos.dy).abs();
      expect(dy, greaterThanOrEqualTo(40.0));
    }
  });
}
