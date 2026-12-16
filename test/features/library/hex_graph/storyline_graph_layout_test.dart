import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:arklores/features/library/hex_graph/storyline_graph_layout.dart';
import 'package:flutter_test/flutter_test.dart';

LibraryCollection _col(String id, String name, {String kind = 'sidestory'}) =>
    LibraryCollection(
      id: id,
      kind: kind,
      name: name,
      stories: 10,
      others: 2,
    );

StorylineNode _node(
  String loc,
  LibraryCollection c,
  String nodeType,
  int order, {
  String setType = 'SS',
}) =>
    StorylineNode(
      locationId: loc,
      collection: c,
      nodeType: nodeType,
      storySetType: setType,
      sortOrder: order,
    );

void main() {
  final cMain1 = _col('m1', '黑暗时代·下', kind: 'main');
  final cMain2 = _col('m2', '离解复合', kind: 'main');
  final cArk1 = _col('a1', '生于黑夜');
  final cBlaze1 = _col('b1', '乌萨斯的孩子们', kind: 'ministory');
  final cBlaze2 = _col('b2', '人们，我们');
  final cBlaze3 = _col('b3', '时间啊，向前！');
  final cRhine1 = _col('r1', '孤星');
  final cKjerag1 = _col('k1', '风雪过境');
  final cSui1 = _col('s1', '将进酒');
  final cSummer1 = _col('sum1', '火蓝之心');
  final cSummer2 = _col('sum2', '密林悍将归来');

  final groups = [
    StorylineGroup(
      id: 'main',
      name: '为了明日',
      type: 'CONTINUE',
      sortOrder: 1,
      nodes: [
        _node('m_1', cMain1, 'STORY_SET', 1, setType: 'MAINLINE'),
        _node('m_2', cMain2, 'STORY_SET', 2, setType: 'MAINLINE'),
        _node('m_a', cArk1, 'BEFORE', 3),
        _node('m_b', cBlaze1, 'AFTER', 4, setType: 'COLLECT'),
      ],
    ),
    StorylineGroup(
      id: 'ark',
      name: '方舟',
      type: 'CONTINUE',
      sortOrder: 2,
      nodes: [
        _node('a_1', cArk1, 'STORY_SET', 1),
        _node('a_m', cMain1, 'AFTER', 2, setType: 'MAINLINE'),
      ],
    ),
    StorylineGroup(
      id: 'blaze',
      name: '燎原',
      type: 'CONTINUE',
      sortOrder: 3,
      nodes: [
        _node('b_0', cMain1, 'BEFORE', 1, setType: 'MAINLINE'),
        _node('b_1', cBlaze1, 'STORY_SET', 2, setType: 'COLLECT'),
        _node('b_1a', cMain2, 'AFTER', 3, setType: 'MAINLINE'),
        _node('b_2', cBlaze2, 'STORY_SET', 4),
        _node('b_3', cBlaze3, 'STORY_SET', 5),
      ],
    ),
    StorylineGroup(
      id: 'rhine',
      name: '摘取未来',
      type: 'CONTINUE',
      sortOrder: 4,
      nodes: [_node('r_1', cRhine1, 'STORY_SET', 1)],
    ),
    StorylineGroup(
      id: 'kjerag',
      name: '山雪银铁',
      type: 'CONTINUE',
      sortOrder: 5,
      nodes: [
        _node('k_0', cRhine1, 'BEFORE', 1),
        _node('k_1', cKjerag1, 'STORY_SET', 2),
      ],
    ),
    StorylineGroup(
      id: 'sui',
      name: '岁岁今朝',
      type: 'CONTINUE',
      sortOrder: 6,
      nodes: [_node('s_1', cSui1, 'STORY_SET', 1)],
    ),
    StorylineGroup(
      id: 'summer',
      name: '夏日律动',
      type: 'DISCRETE',
      sortOrder: 7,
      nodes: [
        _node('sum_1', cSummer1, 'STORY_SET', 1),
        _node('sum_2', cSummer2, 'STORY_SET', 2),
      ],
    ),
  ];

  test('extractStorylineCrossEdges outputs only real cross-links with zero fake edges', () {
    final edges = extractStorylineCrossEdges(groups);
    expect(
      edges.any((e) => e.fromId == 'sui' || e.toId == 'sui'),
      isFalse,
    );
    expect(
      edges.any((e) => e.fromId == 'summer' || e.toId == 'summer'),
      isFalse,
    );
    expect(
      edges.any(
        (e) =>
            e.fromId == 'ark' &&
            e.toId == 'main' &&
            !e.bidirectional &&
            e.weight == 2,
      ),
      isTrue,
    );
    expect(
      edges.any(
        (e) =>
            (e.fromId == 'main' && e.toId == 'blaze' ||
                e.fromId == 'blaze' && e.toId == 'main') &&
            e.bidirectional,
      ),
      isTrue,
    );
    expect(
      edges.any((e) => e.fromId == 'rhine' && e.toId == 'kjerag'),
      isTrue,
    );
  });

  test('macro storyline layout has zero overlapping cells and strict hex-edge paths', () {
    final layout = buildStorylineMacroLayout(groups);
    expect(layout.clusters.length, groups.length);

    final seenCells = <HexCoord>{};
    for (final c in layout.clusters) {
      for (final h in c.cells) {
        expect(seenCells.add(h), isTrue, reason: 'Duplicate hex cell $h in ${c.id}');
      }
    }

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
    final byId = {for (final c in layout.clusters) c.id: c};
    for (final e in layout.edges) {
      final ca = byId[e.fromCluster]!;
      final cb = byId[e.toCluster]!;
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
      expect(pts.length, greaterThanOrEqualTo(2));
    }
  });

  test('micro storyline layout zigzags CONTINUE chains with BEFORE/AFTER portals and keeps DISCRETE unchained',
      () {
    final blaze = groups.firstWhere((g) => g.id == 'blaze');
    final micro = buildStorylineMicroLayout(blaze);
    expect(micro.nodes.length, blaze.nodes.length);

    // Zero pairwise bounding-box overlap and zero collision with PhaseHeaderSpec bar (y <= 101)
    for (var i = 0; i < micro.nodes.length; i++) {
      expect(
        micro.nodes[i].cardBounds.top,
        greaterThanOrEqualTo(102.0),
        reason:
            'Storyline node ${micro.nodes[i].title} top ${micro.nodes[i].cardBounds.top} collides with phase header bar',
      );
      for (var j = i + 1; j < micro.nodes.length; j++) {
        expect(
          micro.nodes[i].cardBounds.overlaps(micro.nodes[j].cardBounds),
          isFalse,
          reason:
              'Overlap between ${micro.nodes[i].title} and ${micro.nodes[j].title}',
        );
      }
    }

    // Main chain zigzags vertically (>= 50px swing)
    final mainEdges = micro.edges.where((e) => e.active).toList();
    expect(mainEdges.length, 2);
    final byId = {for (final n in micro.nodes) n.id: n};
    for (final e in mainEdges) {
      expect((byId[e.fromId]!.pos.dy - byId[e.toId]!.pos.dy).abs(), greaterThan(50));
    }

    // DISCRETE storyline has zero fake main-chain edges
    final summer = groups.firstWhere((g) => g.id == 'summer');
    final discreteMicro = buildStorylineMicroLayout(summer);
    expect(discreteMicro.nodes.length, 2);
    expect(discreteMicro.edges, isEmpty);
  });
}
