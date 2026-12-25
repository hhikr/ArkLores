/// Flat-top axial hex layout, free-cell allocator, Hex Tidy presets, and
/// dynamic fused-cluster hull geometry built directly on [HexCoord].
library;

import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import '../../features/library/hex_graph/hex_geometry.dart';
import 'evidence_board_models.dart';

/// One outer perimeter edge segment of a fused multi-hex cluster hull.
class ClusterHullSegment {
  const ClusterHullSegment(this.start, this.end);

  final Offset start;
  final Offset end;
}

/// Finds the nearest unoccupied axial hex cell to [preferred] via deterministic
/// outward ring expansion along [hexNeighborDirs].
HexCoord findNearestFreeHex(HexCoord preferred, Set<HexCoord> occupied) {
  if (!occupied.contains(preferred)) return preferred;

  for (var ring = 1; ring <= 128; ring++) {
    var cursor = HexCoord(
      preferred.q + hexNeighborDirs[4].q * ring,
      preferred.r + hexNeighborDirs[4].r * ring,
    );
    for (var side = 0; side < 6; side++) {
      final dir = hexNeighborDirs[side];
      for (var step = 0; step < ring; step++) {
        if (!occupied.contains(cursor)) return cursor;
        cursor = HexCoord(cursor.q + dir.q, cursor.r + dir.r);
      }
    }
  }
  // Fallback beyond ring 128: deterministic positive q scan.
  var q = preferred.q + 129;
  while (occupied.contains(HexCoord(q, preferred.r))) {
    q++;
  }
  return HexCoord(q, preferred.r);
}

/// Computes clean non-overlapping axial hex coordinates for every placed node
/// in [snapshot] according to [preset].
Map<String, HexCoord> computeHexTidy(
  EvidenceBoardSnapshot snapshot,
  HexTidyPreset preset,
) {
  final placed = snapshot.placedNodes;
  if (placed.isEmpty) return const {};

  switch (preset) {
    case HexTidyPreset.causalFlow:
      return _layoutCausalFlow(snapshot, placed);
    case HexTidyPreset.chronological:
      return _layoutChronological(snapshot, placed);
    case HexTidyPreset.clusterIslands:
      return _layoutClusterIslands(snapshot, placed);
  }
}

Map<String, HexCoord> _layoutCausalFlow(
  EvidenceBoardSnapshot snapshot,
  List<EvidenceNode> placed,
) {
  final placedById = {for (final n in placed) n.id: n};
  final clusterOrder = {
    for (var i = 0; i < snapshot.clusters.length; i++)
      snapshot.clusters[i].id: i,
  };

  final adj = <String, List<String>>{for (final n in placed) n.id: []};
  final inDegree = <String, int>{for (final n in placed) n.id: 0};

  for (final edge in snapshot.edges) {
    if (!placedById.containsKey(edge.fromNodeId) ||
        !placedById.containsKey(edge.toNodeId) ||
        edge.fromNodeId == edge.toNodeId) {
      continue;
    }
    adj[edge.fromNodeId]!.add(edge.toNodeId);
    inDegree[edge.toNodeId] = (inDegree[edge.toNodeId] ?? 0) + 1;
  }

  int compareNodes(EvidenceNode a, EvidenceNode b) {
    final ca = a.clusterId == null ? 1 << 20 : (clusterOrder[a.clusterId!] ?? 0);
    final cb = b.clusterId == null ? 1 << 20 : (clusterOrder[b.clusterId!] ?? 0);
    if (ca != cb) return ca.compareTo(cb);
    final bySort = a.sortOrder.compareTo(b.sortOrder);
    if (bySort != 0) return bySort;
    final byTime = a.createdAt.compareTo(b.createdAt);
    if (byTime != 0) return byTime;
    return a.id.compareTo(b.id);
  }

  final layers = <String, int>{};
  final remaining = <String>{for (final n in placed) n.id};
  final queue = Queue<String>();

  final roots = [
    for (final n in placed)
      if (inDegree[n.id] == 0) n,
  ]..sort(compareNodes);
  for (final r in roots) {
    layers[r.id] = 0;
    queue.add(r.id);
  }

  while (remaining.isNotEmpty) {
    if (queue.isEmpty) {
      // Deterministic cycle break: pick remaining node with minimal in-degree.
      final candidates = [for (final id in remaining) placedById[id]!]
        ..sort((a, b) {
          final byDeg = (inDegree[a.id] ?? 0).compareTo(inDegree[b.id] ?? 0);
          return byDeg != 0 ? byDeg : compareNodes(a, b);
        });
      final pick = candidates.first;
      layers[pick.id] = layers[pick.id] ?? 0;
      queue.add(pick.id);
    }

    final cur = queue.removeFirst();
    if (!remaining.remove(cur)) continue;
    final curLayer = layers[cur] ?? 0;
    for (final next in adj[cur]!) {
      if (!remaining.contains(next)) continue;
      final candidateLayer = curLayer + 1;
      if ((layers[next] ?? 0) < candidateLayer) {
        layers[next] = candidateLayer;
      }
      inDegree[next] = (inDegree[next] ?? 1) - 1;
      if (inDegree[next]! <= 0) {
        queue.add(next);
      }
    }
  }

  final byLayer = <int, List<EvidenceNode>>{};
  for (final node in placed) {
    final layer = layers[node.id] ?? 0;
    (byLayer[layer] ??= []).add(node);
  }

  final sortedLayers = byLayer.keys.toList()..sort();
  final result = <String, HexCoord>{};
  final occupied = <HexCoord>{};

  for (var colIndex = 0; colIndex < sortedLayers.length; colIndex++) {
    final nodes = byLayer[sortedLayers[colIndex]]!..sort(compareNodes);
    final col = colIndex * 2;
    final startRow = -(nodes.length - 1);
    for (var i = 0; i < nodes.length; i++) {
      final desired = HexCoord.offset(col, startRow + i * 2);
      final chosen = findNearestFreeHex(desired, occupied);
      occupied.add(chosen);
      result[nodes[i].id] = chosen;
    }
  }

  return result;
}

Map<String, HexCoord> _layoutChronological(
  EvidenceBoardSnapshot snapshot,
  List<EvidenceNode> placed,
) {
  final datedByYear = <int, List<EvidenceNode>>{};
  final undated = <EvidenceNode>[];

  for (final node in placed) {
    final year = node.effectiveYearStart;
    if (year != null) {
      (datedByYear[year] ??= []).add(node);
    } else {
      undated.add(node);
    }
  }

  int compareWithinColumn(EvidenceNode a, EvidenceNode b) {
    if (a.isParallel != b.isParallel) return a.isParallel ? 1 : -1;
    final bySort = a.sortOrder.compareTo(b.sortOrder);
    if (bySort != 0) return bySort;
    final byTime = a.createdAt.compareTo(b.createdAt);
    if (byTime != 0) return byTime;
    return a.id.compareTo(b.id);
  }

  final years = datedByYear.keys.toList()..sort();
  final result = <String, HexCoord>{};
  final occupied = <HexCoord>{};

  for (var colIndex = 0; colIndex < years.length; colIndex++) {
    final nodes = datedByYear[years[colIndex]]!..sort(compareWithinColumn);
    final col = colIndex * 2;
    final startRow = -(nodes.length - 1);
    for (var i = 0; i < nodes.length; i++) {
      final desired = HexCoord.offset(col, startRow + i * 2);
      final chosen = findNearestFreeHex(desired, occupied);
      occupied.add(chosen);
      result[nodes[i].id] = chosen;
    }
  }

  if (undated.isNotEmpty) {
    undated.sort(compareWithinColumn);
    // Dedicated right-hand staging column separated by a clean channel.
    final stagingCol = years.isEmpty ? 0 : (years.length * 2) + 2;
    final startRow = -(undated.length - 1);
    for (var i = 0; i < undated.length; i++) {
      final desired = HexCoord.offset(stagingCol, startRow + i * 2);
      final chosen = findNearestFreeHex(desired, occupied);
      occupied.add(chosen);
      result[undated[i].id] = chosen;
    }
  }

  return result;
}

Map<String, HexCoord> _layoutClusterIslands(
  EvidenceBoardSnapshot snapshot,
  List<EvidenceNode> placed,
) {
  final groups = <String?, List<EvidenceNode>>{};
  for (final cluster in snapshot.clusters) {
    groups[cluster.id] = [];
  }
  for (final node in placed) {
    final key =
        node.clusterId != null && groups.containsKey(node.clusterId)
            ? node.clusterId
            : null;
    (groups[key] ??= []).add(node);
  }

  final orderedGroups = <List<EvidenceNode>>[
    for (final cluster in snapshot.clusters)
      if ((groups[cluster.id] ?? const []).isNotEmpty) groups[cluster.id]!,
    if ((groups[null] ?? const []).isNotEmpty) groups[null]!,
  ];

  final result = <String, HexCoord>{};
  final occupied = <HexCoord>{};
  final islandsPerRow = math.max(1, math.sqrt(orderedGroups.length).ceil());

  const islandStrideCol = 8;
  const islandStrideRow = 7;

  for (var g = 0; g < orderedGroups.length; g++) {
    final members = orderedGroups[g]
      ..sort((a, b) {
        final bySort = a.sortOrder.compareTo(b.sortOrder);
        if (bySort != 0) return bySort;
        return a.id.compareTo(b.id);
      });

    final gridX = g % islandsPerRow;
    final gridY = g ~/ islandsPerRow;
    final anchorCol = gridX * islandStrideCol;
    final anchorRow = gridY * islandStrideRow;

    final localCols = math.max(1, math.sqrt(members.length).ceil());
    for (var i = 0; i < members.length; i++) {
      final lc = i % localCols;
      final lr = i ~/ localCols;
      final desired = HexCoord.offset(anchorCol + lc * 2, anchorRow + lr * 2);
      final chosen = findNearestFreeHex(desired, occupied);
      occupied.add(chosen);
      result[members[i].id] = chosen;
    }
  }

  return result;
}

/// Computes the exact outer perimeter edge segments of the fused union of flat-top
/// hexes in [cells].
///
/// When [includeOneRingPadding] is true, each cell expands by its 6 immediate
/// neighbors so the cluster hull wraps its member cards with tactical breathing
/// room.
List<ClusterHullSegment> computeClusterHullSegments(
  Set<HexCoord> cells,
  double radius, {
  Offset origin = Offset.zero,
  bool includeOneRingPadding = false,
}) {
  if (cells.isEmpty) return const [];

  final territory = <HexCoord>{...cells};
  if (includeOneRingPadding) {
    for (final cell in cells) {
      for (final dir in hexNeighborDirs) {
        territory.add(HexCoord(cell.q + dir.q, cell.r + dir.r));
      }
    }
  }

  final segments = <ClusterHullSegment>[];
  for (final cell in territory) {
    final verts = hexVertices(hexCenter(cell, radius, origin), radius);
    for (var i = 0; i < 6; i++) {
      final nb = HexCoord(
        cell.q + hexNeighborDirs[i].q,
        cell.r + hexNeighborDirs[i].r,
      );
      if (!territory.contains(nb)) {
        segments.add(ClusterHullSegment(verts[i], verts[(i + 1) % 6]));
      }
    }
  }
  return segments;
}

/// Chains [computeClusterHullSegments] into closed outer boundary polygon loops
/// suitable for `Canvas.drawPath` fill clipping and `PathMetrics` outline wipes.
List<List<Offset>> computeClusterHullLoops(
  Set<HexCoord> cells,
  double radius, {
  Offset origin = Offset.zero,
  bool includeOneRingPadding = false,
}) {
  final segments = computeClusterHullSegments(
    cells,
    radius,
    origin: origin,
    includeOneRingPadding: includeOneRingPadding,
  );
  if (segments.isEmpty) return const [];

  String keyOf(Offset p) => '${(p.dx * 10).round()}_${(p.dy * 10).round()}';

  final outgoing = <String, List<ClusterHullSegment>>{};
  for (final seg in segments) {
    (outgoing[keyOf(seg.start)] ??= []).add(seg);
  }

  final used = <ClusterHullSegment>{};
  final loops = <List<Offset>>[];

  for (final seed in segments) {
    if (used.contains(seed)) continue;
    final loop = <Offset>[];
    ClusterHullSegment? current = seed;
    final startKey = keyOf(seed.start);

    while (current != null && !used.contains(current)) {
      used.add(current);
      loop.add(current.start);
      final nextKey = keyOf(current.end);
      if (nextKey == startKey) break;
      final candidates = outgoing[nextKey];
      ClusterHullSegment? next;
      if (candidates != null) {
        for (final cand in candidates) {
          if (!used.contains(cand)) {
            next = cand;
            break;
          }
        }
      }
      current = next;
    }

    if (loop.length >= 3) {
      loops.add(loop);
    }
  }
  return loops;
}
