import 'dart:math' as math;
import 'dart:ui';

import '../../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../../core/library/library_queries.dart';
import 'hex_geometry.dart';
import 'hex_graph_painters.dart';

/// Real cross-storyline dependency edge derived solely from `BEFORE` / `AFTER`
/// nodes referencing another storyline's `STORY_SET` collection.
class StorylineCrossEdge {
  const StorylineCrossEdge({
    required this.fromId,
    required this.toId,
    required this.weight,
    required this.bidirectional,
  });

  final String fromId;
  final String toId;
  final int weight;
  final bool bidirectional;
}

const _storylinePalette = <(Color stroke, Color fill)>[
  (Color(0xFF0EA5E9), Color(0x4C1D6E96)),
  (Color(0xFF45877E), Color(0x423D7870)),
  (Color(0xFFA84A4A), Color(0x428A3F3F)),
  (Color(0xFFB06D3B), Color(0x408F572E)),
  (Color(0xFF8AA832), Color(0x406F8A28)),
  (Color(0xFF646C7A), Color(0x40525866)),
  (Color(0xFF4A72A8), Color(0x403C5C8A)),
  (Color(0xFF9E8A38), Color(0x407E6E2B)),
  (Color(0xFF7B5B8A), Color(0x4062476E)),
  (Color(0xFF5B6B82), Color(0x40465366)),
];

/// Extracts 100% real cross-storyline links from [groups]. Independent
/// continuous lines and discrete collections with zero cross-links produce
/// zero edges.
List<StorylineCrossEdge> extractStorylineCrossEdges(
  List<StorylineGroup> groups,
) {
  final primaryOwner = <String, String>{};
  for (final g in groups) {
    if (g.isFallback) continue;
    for (final n in g.nodes) {
      if (n.isPrimary) {
        primaryOwner[n.collection.id] = g.id;
      }
    }
  }

  // Directed counts: `(from, to) -> count` where `from` precedes `to`.
  final directed = <(String, String), int>{};
  for (final g in groups) {
    if (g.isFallback) continue;
    for (final n in g.nodes) {
      if (n.isPrimary) continue;
      final other = primaryOwner[n.collection.id];
      if (other == null || other == g.id) continue;
      final pair = n.isBefore ? (other, g.id) : (g.id, other);
      directed[pair] = (directed[pair] ?? 0) + 1;
    }
  }

  final emitted = <String>{};
  final out = <StorylineCrossEdge>[];
  for (final entry in directed.entries) {
    final (a, b) = entry.key;
    final key = a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';
    if (!emitted.add(key)) continue;
    final rev = directed[(b, a)] ?? 0;
    final fwd = entry.value;
    if (rev > 0) {
      out.add(
        StorylineCrossEdge(
          fromId: a,
          toId: b,
          weight: fwd + rev,
          bidirectional: true,
        ),
      );
    } else {
      out.add(
        StorylineCrossEdge(
          fromId: a,
          toId: b,
          weight: fwd,
          bidirectional: false,
        ),
      );
    }
  }
  return out;
}

/// Builds a dynamic Macro hexagonal topology map for all [groups], placing the
/// highest-degree hub at the center, its connected neighbors in clean spaced
/// rings, and independent/discrete groups naturally in the outer right area
/// without fake edges or dashed dividers.
HexMacroGraphData buildStorylineMacroLayout(List<StorylineGroup> groups) {
  const radius = 27.5;
  const origin = Offset(44, 206);
  if (groups.isEmpty) {
    return const HexMacroGraphData(
      clusters: [],
      edges: [],
      worldSize: Size(915, 412),
      radius: radius,
      origin: origin,
    );
  }

  final crossEdges = extractStorylineCrossEdges(groups);
  final degree = <String, int>{};
  final weightSum = <String, int>{};
  final adj = <String, Set<String>>{};
  for (final e in crossEdges) {
    degree[e.fromId] = (degree[e.fromId] ?? 0) + 1;
    degree[e.toId] = (degree[e.toId] ?? 0) + 1;
    weightSum[e.fromId] = (weightSum[e.fromId] ?? 0) + e.weight;
    weightSum[e.toId] = (weightSum[e.toId] ?? 0) + e.weight;
    (adj[e.fromId] ??= <String>{}).add(e.toId);
    (adj[e.toId] ??= <String>{}).add(e.fromId);
  }

  final connected = [
    for (final g in groups)
      if ((degree[g.id] ?? 0) > 0) g,
  ];
  final isolated = [
    for (final g in groups)
      if ((degree[g.id] ?? 0) == 0) g,
  ];

  // Candidate slot anchors `(baseCol, baseRow)` around center hub `(7, 0)`
  // preserving >= 1 empty hex corridor between every adjacent cluster.
  const hubSlots = <(int col, int row)>[
    (4, 0), // left direct
    (5, -2), // top-left
    (6, 2), // bottom-left
    (11, -2), // top-right
    (11, 1), // right
    (1, 0), // far-left
    (2, -2), // far-top-left
    (12, 3), // bottom-right
    (1, 2), // far-bottom-left
    (9, -3), // far-top
    (9, 3), // far-bottom
  ];

  const outerSlots = <(int col, int row)>[
    (16, -2),
    (18, 0),
    (15, 2),
    (18, 2),
    (15, -3),
    (21, -2),
    (21, 0),
    (21, 2),
  ];

  final occupied = <HexCoord>{};
  final placedCells = <String, List<HexCoord>>{};

  bool canPlace(List<HexCoord> cells) {
    for (final c in cells) {
      if (occupied.contains(c)) return false;
      // Keep 1-cell breathing margin around existing clusters
      for (final d in hexNeighborDirs) {
        if (occupied.contains(HexCoord(c.q + d.q, c.r + d.r))) return false;
      }
    }
    return true;
  }

  List<HexCoord> shapeFor(int col, int row, int primaryCount, {bool isHub = false}) {
    if (isHub || primaryCount >= 12) {
      return [
        HexCoord.offset(col, row - 1),
        HexCoord.offset(col, row),
        HexCoord.offset(col + 1, row - 1),
        HexCoord.offset(col + 1, row),
        HexCoord.offset(col + 1, row + 1),
        HexCoord.offset(col + 2, row - 1),
        HexCoord.offset(col + 2, row),
      ];
    }
    if (primaryCount >= 6) {
      return [
        HexCoord.offset(col, row),
        HexCoord.offset(col + 1, row),
        HexCoord.offset(col, row + 1),
      ];
    }
    return [
      HexCoord.offset(col, row),
      HexCoord.offset(col + 1, row),
    ];
  }

  List<HexCoord> allocate(
    List<(int, int)> preferredSlots,
    int primaryCount, {
    bool isHub = false,
  }) {
    for (final (c, r) in preferredSlots) {
      final candidate = shapeFor(c, r, primaryCount, isHub: isHub);
      if (canPlace(candidate)) {
        occupied.addAll(candidate);
        return candidate;
      }
    }
    // Dynamic overflow expansion rightward so arbitrarily many future
    // storylines never collide.
    for (var col = 22; col < 120; col += 3) {
      for (final row in const [-2, 0, 2]) {
        final candidate = shapeFor(col, row, primaryCount);
        if (canPlace(candidate)) {
          occupied.addAll(candidate);
          return candidate;
        }
      }
    }
    final fallback = shapeFor(24, 0, primaryCount);
    occupied.addAll(fallback);
    return fallback;
  }

  String? hubId;
  if (connected.isNotEmpty) {
    connected.sort((a, b) {
      final dw = (weightSum[b.id] ?? 0).compareTo(weightSum[a.id] ?? 0);
      if (dw != 0) return dw;
      return b.primaryCollections.length.compareTo(a.primaryCollections.length);
    });
    hubId = connected.first.id;
    placedCells[hubId] = allocate(
      const [(7, 0)],
      connected.first.primaryCollections.length,
      isHub: true,
    );

    // Place direct hub neighbors first, then 2-hop chains
    final hubNeighbors = connected
        .skip(1)
        .where((g) => adj[hubId]?.contains(g.id) ?? false)
        .toList();
    final others = connected
        .skip(1)
        .where((g) => !(adj[hubId]?.contains(g.id) ?? false))
        .toList();
    for (final g in [...hubNeighbors, ...others]) {
      placedCells[g.id] = allocate(hubSlots, g.primaryCollections.length);
    }
  }

  // Isolated continuous lines & discrete collections sit cleanly in outer corners
  final outerStart = connected.isEmpty
      ? const [(2, -1), (6, -1), (10, -1), (2, 2), (6, 2), (10, 2)]
      : outerSlots;
  for (final g in isolated) {
    placedCells[g.id] = allocate(outerStart, g.primaryCollections.length);
  }

  final clusters = <MacroClusterSpec>[];
  var maxRight = 915.0;
  var maxBottom = 412.0;

  for (var i = 0; i < groups.length; i++) {
    final g = groups[i];
    final cells = placedCells[g.id]!;
    final center = hexClusterCenter(cells, radius, origin);
    final isHub = g.id == hubId;
    final (stroke, fill) = _storylinePalette[i % _storylinePalette.length];
    final primaryCount = g.primaryCollections.length;
    final w = weightSum[g.id] ?? 0;

    final title = g.isFallback ? '其他故事' : g.name;
    final subtitle = isHub
        ? 'MAINLINE HUB'
        : (g.isContinuous ? 'STORYLINE' : 'DISCRETE');
    final badge = isHub
        ? '*核心主线'
        : (w > 0
            ? '*$w 跨线'
            : (g.isContinuous ? '*独立连续' : '*离散合集'));

    final labelPos = Offset(
      math.max(12.0, center.dx - (isHub ? 60 : 48)),
      math.max(54.0, center.dy - (isHub ? 4 : 18)),
    );

    clusters.add(
      MacroClusterSpec(
        id: g.id,
        title: title,
        subtitle: subtitle,
        count: primaryCount,
        cells: cells,
        strokeColor: isHub ? const Color(0xFF0EA5E9) : stroke,
        fillColor: isHub ? const Color(0x4C1D6E96) : fill,
        watermark: _storylineWatermark(title, isHub: isHub),
        labelPos: labelPos,
        badgeText: badge,
        isHighlighted: isHub || (adj[hubId]?.contains(g.id) ?? false),
        largeLabel: isHub,
        compactLabel: !isHub,
      ),
    );

    for (final h in cells) {
      final p = hexCenter(h, radius, origin);
      maxRight = math.max(maxRight, p.dx + radius * 3.0);
      maxBottom = math.max(maxBottom, p.dy + radius * 2.5);
    }
    maxRight = math.max(maxRight, labelPos.dx + 132);
    maxBottom = math.max(maxBottom, labelPos.dy + 76);
  }

  final edges = [
    for (final e in crossEdges)
      MacroEdgeSpec(
        fromCluster: e.fromId,
        toCluster: e.toId,
        active: e.fromId == hubId || e.toId == hubId,
        directed: !e.bidirectional,
        bidirectional: e.bidirectional,
      ),
  ];

  return HexMacroGraphData(
    clusters: clusters,
    edges: edges,
    worldSize: Size(maxRight + 40, maxBottom + 36),
    radius: radius,
    origin: origin,
  );
}

/// Builds a Micro hexagonal layout for a single [StorylineGroup].
///
/// - `CONTINUE` groups arrange primary `STORY_SET` collections along an
///   organic zigzag chain (`Δcol = 6, Δrow = ±2` -> `69.3px` vertical swing)
///   with `BEFORE` portals anchored above and `AFTER` portals anchored below,
///   with zero overlapping card bounds.
/// - `DISCRETE` groups render a clean multi-row dot-grid with zero fake chain
///   edges.
HexMicroGraphData buildStorylineMicroLayout(
  StorylineGroup group, {
  String? selectedCollectionId,
  Map<String, String> artKeys = const {},
}) {
  const radius = 20.0;
  const origin = Offset(90, 226);

  if (!group.isContinuous) {
    final primaries = [
      for (final n in group.nodes)
        if (n.isPrimary) n,
    ];
    final nodes = <MicroNodeSpec>[];
    const perRow = 5;
    var maxRight = 915.0;
    var maxBottom = 412.0;

    for (var i = 0; i < primaries.length; i++) {
      final n = primaries[i];
      final colIdx = i % perRow;
      final rowIdx = i ~/ perRow;
      final pos = hexCenter(
        HexCoord.offset(2 + colIdx * 5, -2 + rowIdx * 4),
        radius,
        origin,
      );
      nodes.add(
        MicroNodeSpec(
          id: n.locationId,
          code: _collectionCode(n, i),
          title: n.collection.name,
          pos: pos,
          artKey: artKeys[n.collection.id],
          selected: n.collection.id == selectedCollectionId,
          badge: n.collection.id == selectedCollectionId ? '*FOCUSED' : null,
        ),
      );
      maxRight = math.max(maxRight, pos.dx + 120);
      maxBottom = math.max(maxBottom, pos.dy + 110);
    }

    return HexMicroGraphData(
      nodes: nodes,
      edges: const [],
      phases: [
        PhaseHeaderSpec(
          left: 80,
          right: math.max(520, maxRight - 80),
          label: '离散合集 · ${group.isFallback ? '其他故事' : group.name}（${primaries.length} 集）',
          accent: const Color(0xFF45877E),
        ),
      ],
      worldSize: Size(maxRight, maxBottom),
      radius: radius,
      origin: origin,
      watermark: 'DISCRETE · ARCHIVE',
    );
  }

  // Group BEFORE / AFTER attachments around each primary STORY_SET node.
  final clusters = <_StorylineCluster>[];
  final pendingBefore = <StorylineNode>[];
  for (final n in group.nodes) {
    if (n.isPrimary) {
      clusters.add(
        _StorylineCluster(
          primary: n,
          before: List<StorylineNode>.of(pendingBefore),
          after: <StorylineNode>[],
        ),
      );
      pendingBefore.clear();
    } else if (n.isBefore) {
      pendingBefore.add(n);
    } else if (n.isAfter && clusters.isNotEmpty) {
      clusters.last.after.add(n);
    }
  }
  if (pendingBefore.isNotEmpty && clusters.isNotEmpty) {
    clusters.last.after.addAll(pendingBefore);
  }

  final nodes = <MicroNodeSpec>[];
  final edges = <MicroEdgeSpec>[];
  final placedRects = <Rect>[];
  var maxRight = 915.0;
  var maxBottom = 420.0;

  Offset findFreePortalPos(int prefCol, int prefRow, int stepDirY) {
    for (var tryStep = 0; tryStep < 8; tryStep++) {
      final col = prefCol + (tryStep == 0 ? 0 : (tryStep.isOdd ? tryStep * 2 : -tryStep * 2));
      final row = prefRow + (tryStep >= 4 ? stepDirY : 0);
      final pos = hexCenter(HexCoord.offset(col, row), radius, origin);
      final rect = Rect.fromCenter(center: pos, width: 120, height: 52);
      if (!placedRects.any((r) => r.overlaps(rect))) {
        placedRects.add(rect);
        return pos;
      }
    }
    final fallback = hexCenter(HexCoord.offset(prefCol, prefRow), radius, origin);
    placedRects.add(Rect.fromCenter(center: fallback, width: 120, height: 52));
    return fallback;
  }

  // First pass: place all primary cards along the crisp 69.3px zigzag main chain
  final primaryPositions = <Offset>[];
  for (var i = 0; i < clusters.length; i++) {
    final c = clusters[i];
    final col = 5 + i * 6;
    final row = i.isEven ? 1 : -1;
    final pos = hexCenter(HexCoord.offset(col, row), radius, origin);
    primaryPositions.add(pos);
    final spec = MicroNodeSpec(
      id: c.primary.locationId,
      code: _collectionCode(c.primary, i),
      title: c.primary.collection.name,
      pos: pos,
      artKey: artKeys[c.primary.collection.id],
      selected: c.primary.collection.id == selectedCollectionId,
      badge: c.primary.collection.id == selectedCollectionId
          ? '*FOCUSED'
          : (i == clusters.length - 1 ? '*最新' : null),
    );
    nodes.add(spec);
    placedRects.add(spec.cardBounds.inflate(4));
    if (i > 0) {
      edges.add(
        MicroEdgeSpec(
          clusters[i - 1].primary.locationId,
          c.primary.locationId,
          active: true,
          directed: true,
        ),
      );
    }
    maxRight = math.max(maxRight, pos.dx + 140);
    maxBottom = math.max(maxBottom, pos.dy + 130);
  }

  // Second pass: place BEFORE portals cleanly above & AFTER portals cleanly below
  for (var i = 0; i < clusters.length; i++) {
    final c = clusters[i];
    final baseCol = 5 + i * 6;
    final anchorRow = i.isEven ? 1 : -1;

    for (var bi = 0; bi < c.before.length; bi++) {
      final b = c.before[bi];
      final prefCol = baseCol - 1 + bi * 3;
      final prefRow = anchorRow - 3;
      final pos = findFreePortalPos(prefCol, prefRow, -1);
      nodes.add(
        MicroNodeSpec(
          id: b.locationId,
          code: '前置',
          branchTag: '▲ 前置 · ${_setTypeLabel(b.storySetType)}',
          title: b.collection.name,
          pos: pos,
          isBranchPortal: true,
        ),
      );
      edges.add(MicroEdgeSpec(b.locationId, c.primary.locationId, directed: true));
      maxRight = math.max(maxRight, pos.dx + 100);
    }

    for (var ai = 0; ai < c.after.length; ai++) {
      final a = c.after[ai];
      final prefCol = baseCol + 1 + ai * 3;
      final prefRow = anchorRow + 3;
      final pos = findFreePortalPos(prefCol, prefRow, 1);
      nodes.add(
        MicroNodeSpec(
          id: a.locationId,
          code: '后续',
          branchTag: '▼ 后续 · ${_setTypeLabel(a.storySetType)}',
          title: a.collection.name,
          pos: pos,
          isBranchPortal: true,
        ),
      );
      edges.add(MicroEdgeSpec(c.primary.locationId, a.locationId, directed: true));
      maxRight = math.max(maxRight, pos.dx + 100);
      maxBottom = math.max(maxBottom, pos.dy + 70);
    }
  }

  final leftBracket =
      primaryPositions.isEmpty ? 120.0 : math.max(80.0, primaryPositions.first.dx - 70);
  final rightBracket = primaryPositions.isEmpty
      ? 620.0
      : math.max(leftBracket + 240, primaryPositions.last.dx + 70);

  return HexMicroGraphData(
    nodes: nodes,
    edges: edges,
    phases: [
      PhaseHeaderSpec(
        left: leftBracket,
        right: rightBracket,
        label: '曲谱 · ${group.name}（${clusters.length} 集连续时序）',
        accent: const Color(0xFFA84A4A),
      ),
    ],
    worldSize: Size(maxRight, maxBottom),
    radius: radius,
    origin: origin,
    watermark: 'STORYLINE · ${group.name}',
  );
}

class _StorylineCluster {
  _StorylineCluster({
    required this.primary,
    required this.before,
    required this.after,
  });

  final StorylineNode primary;
  final List<StorylineNode> before;
  final List<StorylineNode> after;
}

String _collectionCode(StorylineNode n, int index) {
  final idx = (index + 1).toString().padLeft(2, '0');
  final ym = releaseMonthOf(n.collection.startTime);
  if (ym != null && ym.length >= 4) {
    return '$idx · ${ym.substring(0, 4)}';
  }
  return idx;
}

String _setTypeLabel(String storySetType) => switch (storySetType) {
      'MAINLINE' => '主线',
      'COLLECT' => '故事集',
      _ => 'SideStory',
    };

String _storylineWatermark(String title, {required bool isHub}) {
  if (isHub) return 'MAIN';
  if (title.length <= 2) return title;
  return title.substring(0, 2);
}
