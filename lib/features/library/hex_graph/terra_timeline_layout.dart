import 'dart:math' as math;
import 'dart:ui';

import '../../../core/gamedata/terra_timeline.dart';
import 'hex_geometry.dart';
import 'hex_graph_painters.dart';

/// Special Macro cluster ID holding all `parallel = 1` events.
const String parallelTimelineClusterId = '__parallel__';

/// The Macro era/year group key an event belongs to.
String timelineGroupKeyOf(TimelineEvent e) => e.heading ?? e.period ?? e.era;

const _eraPalette = <(Color stroke, Color fill)>[
  (Color(0xFF646C7A), Color(0x3A525866)),
  (Color(0xFFA84A4A), Color(0x428A3F3F)),
  (Color(0xFF45877E), Color(0x403D7870)),
  (Color(0xFF0EA5E9), Color(0x4A1E6B94)),
  (Color(0xFF4A72A8), Color(0x403C5C8A)),
  (Color(0xFFB06D3B), Color(0x408F572E)),
  (Color(0xFF8AA832), Color(0x406F8A28)),
  (Color(0xFF7B5B8A), Color(0x4062476E)),
];

/// Builds a dynamic, zero-overlap Macro timeline layout from real [timeline]
/// data. Normal eras alternate up/down with `Δcol = 3` open corridors so every
/// adjacent pair links via a 3-edge `0° → ±60° → 0°` center-to-center bond
/// with zero border crawl. Parallel events (`parallel = 1`) are isolated into
/// a dedicated bottom dashed cluster.
HexMacroGraphData buildTimelineMacroLayout(
  TerraTimeline timeline, {
  Set<String>? highlightedGroups,
  String? focusedGroupId,
  String? overlayLabel,
}) {
  const radius = 22.0;
  const origin = Offset(44, 188);

  final groupOrder = <String>[];
  final groupCounts = <String, int>{};
  final groupEras = <String, String>{};
  var parallelCount = 0;

  for (final e in timeline.events) {
    if (e.parallel) {
      parallelCount++;
      continue;
    }
    final key = timelineGroupKeyOf(e);
    if (!groupCounts.containsKey(key)) {
      groupOrder.add(key);
      groupEras[key] = e.era;
    }
    groupCounts[key] = (groupCounts[key] ?? 0) + 1;
  }

  final clusters = <MacroClusterSpec>[];
  final edges = <MacroEdgeSpec>[];
  final hasOverlay = highlightedGroups != null && highlightedGroups.isNotEmpty;

  var nextStartCol = 1; // start on odd col (DOWN) so index 1 sits UP (even)
  var maxRight = 915.0;
  var midAnchorCol = 6;
  String? midAnchorId;

  for (var i = 0; i < groupOrder.length; i++) {
    final id = groupOrder[i];
    final count = groupCounts[id] ?? 0;
    final isUp = i.isOdd;
    final cells = _eraClusterCells(nextStartCol, count, isUp: isUp);
    final rightFaceCol = cells.map((h) => h.q).reduce(math.max);
    final center = hexClusterCenter(cells, radius, origin);
    final cellYs = [for (final h in cells) hexCenter(h, radius, origin).dy];
    final minCellY = cellYs.reduce(math.min);
    final maxCellY = cellYs.reduce(math.max);
    final hexHalfH = radius * math.sqrt(3) / 2;
    final (stroke, fill) = _eraPalette[i % _eraPalette.length];

    final isFocused = id == focusedGroupId;
    final inOverlay = hasOverlay && highlightedGroups.contains(id);
    final isDimmed = hasOverlay && !inOverlay && !isFocused;

    final badge = isFocused
        ? '*FOCUSED'
        : (inOverlay && overlayLabel != null
            ? '*$overlayLabel'
            : (i == 0 ? '*ORIGIN' : '*ERA'));

    final labelPos = Offset(
      math.max(12.0, center.dx - (count >= 100 ? 60 : 50)),
      isUp
          ? math.max(54.0, minCellY - hexHalfH - 44)
          : maxCellY + hexHalfH - 12,
    );

    clusters.add(
      MacroClusterSpec(
        id: id,
        title: id,
        subtitle: _eraSubtitle(id, groupEras[id] ?? ''),
        count: count,
        cells: cells,
        strokeColor: isFocused ? const Color(0xFF0EA5E9) : stroke,
        fillColor: isFocused ? const Color(0x4A1E6B94) : fill,
        watermark: _eraWatermark(id),
        labelPos: labelPos,
        badgeText: badge,
        isHighlighted: isFocused || inOverlay,
        isDimmed: isDimmed,
        largeLabel: count >= 110 || isFocused,
        compactLabel: count < 50 && !isFocused,
      ),
    );

    if (i > 0) {
      final prevId = groupOrder[i - 1];
      final edgeActive = isFocused ||
          prevId == focusedGroupId ||
          (hasOverlay &&
              highlightedGroups.contains(prevId) &&
              highlightedGroups.contains(id));
      edges.add(
        MacroEdgeSpec(
          fromCluster: prevId,
          toCluster: id,
          active: edgeActive,
          dimmed: hasOverlay && !edgeActive,
          directed: true,
        ),
      );
    }

    if (i == groupOrder.length ~/ 2) {
      midAnchorCol = nextStartCol;
      midAnchorId = id;
    }

    final rightEdgeX = origin.dx + radius * 1.5 * rightFaceCol + radius * 2.5;
    if (rightEdgeX > maxRight) maxRight = rightEdgeX;
    // Δcol = 3 guarantees exact 3-edge 0° -> ±60° -> 0° center-to-center bond
    nextStartCol = rightFaceCol + 3;
  }

  var maxBottom = 412.0;
  if (parallelCount > 0 && midAnchorId != null) {
    final altCells = [
      HexCoord.offset(midAnchorCol, 3),
      HexCoord.offset(midAnchorCol + 1, 3),
    ];
    final altCenter = hexClusterCenter(altCells, radius, origin);
    final altLabel = Offset(altCenter.dx - 48, altCenter.dy + radius * 1.15);
    clusters.add(
      MacroClusterSpec(
        id: parallelTimelineClusterId,
        title: '平行世界',
        subtitle: 'ALT TIMELINE',
        count: parallelCount,
        cells: altCells,
        strokeColor: const Color(0xFF525866),
        fillColor: const Color(0x443A3E47),
        watermark: 'ALT',
        labelPos: altLabel,
        badgeText: '*BRANCH',
        isParallel: true,
        isDimmed: hasOverlay,
        compactLabel: true,
      ),
    );
    edges.add(
      MacroEdgeSpec(
        fromCluster: midAnchorId,
        toCluster: parallelTimelineClusterId,
        dashed: true,
        dimmed: hasOverlay,
        directed: true,
      ),
    );
    maxBottom = math.max(maxBottom, altLabel.dy + 86);
  }

  return HexMacroGraphData(
    clusters: clusters,
    edges: edges,
    worldSize: Size(maxRight + 100, maxBottom),
    radius: radius,
    origin: origin,
  );
}

List<HexCoord> _eraClusterCells(int startCol, int count, {required bool isUp}) {
  final baseRow = isUp ? 0 : 1;
  if (count < 50) {
    return [
      HexCoord.offset(startCol, baseRow),
      HexCoord.offset(startCol + 1, baseRow),
    ];
  }
  if (count < 110) {
    return isUp
        ? [
            HexCoord.offset(startCol, baseRow),
            HexCoord.offset(startCol + 1, baseRow - 1),
            HexCoord.offset(startCol + 1, baseRow),
            HexCoord.offset(startCol + 2, baseRow),
          ]
        : [
            HexCoord.offset(startCol, baseRow),
            HexCoord.offset(startCol + 1, baseRow),
            HexCoord.offset(startCol + 1, baseRow + 1),
            HexCoord.offset(startCol + 2, baseRow),
          ];
  }
  return isUp
      ? [
          HexCoord.offset(startCol, baseRow),
          HexCoord.offset(startCol + 1, baseRow - 1),
          HexCoord.offset(startCol + 1, baseRow),
          HexCoord.offset(startCol + 2, baseRow - 1),
          HexCoord.offset(startCol + 2, baseRow),
          HexCoord.offset(startCol + 2, baseRow + 1),
        ]
      : [
          HexCoord.offset(startCol, baseRow),
          HexCoord.offset(startCol + 1, baseRow),
          HexCoord.offset(startCol + 1, baseRow + 1),
          HexCoord.offset(startCol + 2, baseRow - 1),
          HexCoord.offset(startCol + 2, baseRow),
          HexCoord.offset(startCol + 2, baseRow + 1),
        ];
}

String _eraSubtitle(String groupId, String era) {
  final yr = RegExp(r'\d{4}(?:\s*[-–—]\s*\d{4})?').firstMatch(groupId);
  if (yr != null) return 'ERA ${yr.group(0)!.replaceAll(' ', '')}';
  if (groupId.contains('之前') || era.contains('之前')) return 'PRE-ERA';
  return 'CHRONOLOGY';
}

String _eraWatermark(String groupId) {
  final yr = RegExp(r'\d{4}').firstMatch(groupId);
  if (yr != null) return yr.group(0)!;
  if (groupId.contains('之前')) return 'PRE';
  return 'ERA';
}

/// Builds a deterministic, collision-free Micro layout for a single era/year
/// (or the aggregated parallel-world cluster).
///
/// Rules (§5.5):
/// - Preserves PRTS chronological `sort` order, grouped by `timeLabel`.
/// - When viewing a normal era, `parallel = 1` events attach as dashed lower
///   `ALT` branches to the nearest spine anchor (or form the spine when viewing
///   [parallelTimelineClusterId]).
/// - Within any non-parallel `timeLabel` bucket, each horizontal spine anchor
///   attaches at most 1 upper and 1 lower branch (preferring `storyId != null`
///   on the horizontal main chain). Overflow (`> 3` events in the same bucket)
///   promotes sequentially along the horizontal zigzag main chain (`Δcol = 5`,
///   vertical alternating swing `46.8px >= 40px`) so no vertical towers or card
///   overlaps ever occur.
HexMicroGraphData buildTimelineMicroLayout(
  String groupKey,
  List<TimelineEvent> groupEvents, {
  String? selectedEventId,
  Set<String>? scopedEventIds,
  Map<String, String> artKeys = const {},
}) {
  const radius = 18.0;
  const origin = Offset(96, 272);
  final hasScope = scopedEventIds != null && scopedEventIds.isNotEmpty;
  final isParallelView = groupKey == parallelTimelineClusterId;

  // Group events into chronological buckets by timeLabel.
  final bucketKeys = <String>[];
  final buckets = <String, List<TimelineEvent>>{};
  for (final e in groupEvents) {
    final k = (e.timeLabel ?? '').trim();
    if (!buckets.containsKey(k)) bucketKeys.add(k);
    buckets.putIfAbsent(k, () => []).add(e);
  }

  final spineSlots = <_SpineSlot>[];
  for (final bKey in bucketKeys) {
    final raw = buckets[bKey]!;
    final normals = <TimelineEvent>[];
    final parallels = <TimelineEvent>[];
    for (final e in raw) {
      if (e.parallel && !isParallelView) {
        parallels.add(e);
      } else {
        normals.add(e);
      }
    }

    // Prefer story-linked events as the horizontal spine anchors within a bucket.
    final storyFirst = [
      ...normals.where((e) => e.sources.any((s) => s.storyId != null)),
      ...normals.where((e) => !e.sources.any((s) => s.storyId != null)),
    ];

    if (storyFirst.isEmpty && parallels.isNotEmpty) {
      // Promote first parallel event to spine anchor if bucket has only parallel.
      storyFirst.add(parallels.removeAt(0));
    }

    // Chunk into groups of <= 3 (anchor + optional upper + optional lower)
    var offset = 0;
    while (offset < storyFirst.length) {
      final anchor = storyFirst[offset++];
      TimelineEvent? upper;
      TimelineEvent? lower;
      if (offset < storyFirst.length) upper = storyFirst[offset++];
      if (offset < storyFirst.length) lower = storyFirst[offset++];
      spineSlots.add(
        _SpineSlot(
          phaseKey: _phaseBucketOf(bKey),
          anchor: anchor,
          upper: upper,
          lower: lower,
          lowerIsParallel: false,
        ),
      );
    }

    // Attach parallel events as dashed lower branches (promoting to new slot if
    // the current slot already has a lower branch so zero cards ever collide).
    for (final p in parallels) {
      if (spineSlots.isNotEmpty && spineSlots.last.lower == null) {
        final prev = spineSlots.removeLast();
        spineSlots.add(
          _SpineSlot(
            phaseKey: prev.phaseKey,
            anchor: prev.anchor,
            upper: prev.upper,
            lower: p,
            lowerIsParallel: true,
          ),
        );
      } else {
        spineSlots.add(
          _SpineSlot(
            phaseKey: _phaseBucketOf(bKey),
            anchor: p,
            upper: null,
            lower: null,
            lowerIsParallel: true,
          ),
        );
      }
    }
  }

  final nodes = <MicroNodeSpec>[];
  final edges = <MicroEdgeSpec>[];
  final phaseRanges = <({String key, double left, double right, int count})>[];

  String? prevAnchorId;
  var maxRight = 915.0;

  for (var i = 0; i < spineSlots.length; i++) {
    final slot = spineSlots[i];
    final col = i * 5;
    final isLow = i.isEven;
    final anchorRow = isLow ? 1 : -1;
    final anchorPos =
        hexCenter(HexCoord.offset(col, anchorRow), radius, origin);

    final anchorHighlighted =
        !hasScope || scopedEventIds.contains(slot.anchor.id);
    nodes.add(
      MicroNodeSpec(
        id: slot.anchor.id,
        code: _shortDateCode(slot.anchor),
        title: _shortEventTitle(slot.anchor.content),
        pos: anchorPos,
        artKey: artKeys[slot.anchor.id],
        isMystery: slot.anchor.parallel,
        badge: slot.anchor.id == selectedEventId
            ? '*FOCUSED'
            : (i == 0 ? '*主链' : null),
        selected: slot.anchor.id == selectedEventId,
        highlighted: anchorHighlighted,
      ),
    );

    if (prevAnchorId != null) {
      final edgeDimmed = hasScope && !anchorHighlighted;
      edges.add(
        MicroEdgeSpec(
          prevAnchorId,
          slot.anchor.id,
          active: true,
          dimmed: edgeDimmed,
          dashed: slot.anchor.parallel && !isParallelView,
          directed: true,
        ),
      );
    }
    prevAnchorId = slot.anchor.id;

    var slotEvents = 1;
    if (slot.upper != null) {
      slotEvents++;
      final upperRow = anchorRow - 3;
      final upperPos =
          hexCenter(HexCoord.offset(col, upperRow), radius, origin);
      final hi = !hasScope || scopedEventIds.contains(slot.upper!.id);
      nodes.add(
        MicroNodeSpec(
          id: slot.upper!.id,
          code: _shortDateCode(slot.upper!),
          title: _shortEventTitle(slot.upper!.content),
          pos: upperPos,
          artKey: artKeys[slot.upper!.id],
          isMystery: slot.upper!.parallel,
          badge: slot.upper!.id == selectedEventId ? '*FOCUSED' : null,
          selected: slot.upper!.id == selectedEventId,
          highlighted: hi,
        ),
      );
      edges.add(
        MicroEdgeSpec(
          slot.upper!.id,
          slot.anchor.id,
          dimmed: hasScope && !hi,
          directed: true,
        ),
      );
    }

    if (slot.lower != null) {
      slotEvents++;
      final lowerRow = anchorRow + 3;
      final lowerPos =
          hexCenter(HexCoord.offset(col, lowerRow), radius, origin);
      final hi = !hasScope || scopedEventIds.contains(slot.lower!.id);
      nodes.add(
        MicroNodeSpec(
          id: slot.lower!.id,
          code: slot.lower!.parallel ? 'ALT' : _shortDateCode(slot.lower!),
          title: _shortEventTitle(slot.lower!.content),
          pos: lowerPos,
          artKey: artKeys[slot.lower!.id],
          isMystery: slot.lower!.parallel,
          badge: slot.lower!.id == selectedEventId ? '*FOCUSED' : null,
          selected: slot.lower!.id == selectedEventId,
          highlighted: hi,
        ),
      );
      edges.add(
        MicroEdgeSpec(
          slot.anchor.id,
          slot.lower!.id,
          dimmed: hasScope && !hi,
          dashed: slot.lowerIsParallel || slot.lower!.parallel,
          directed: true,
        ),
      );
    }

    final pKey = slot.phaseKey;
    final left = anchorPos.dx - 52;
    final right = anchorPos.dx + 52;
    // Only group adjacent columns. A second unknown-date range must not
    // extend its header across intervening months.
    if (phaseRanges.isNotEmpty && phaseRanges.last.key == pKey) {
      final prior = phaseRanges.removeLast();
      phaseRanges.add((
        key: pKey,
        left: prior.left,
        right: right,
        count: prior.count + slotEvents
      ),);
    } else {
      phaseRanges.add((key: pKey, left: left, right: right, count: slotEvents));
    }

    if (right + 120 > maxRight) maxRight = right + 120;
  }

  final phases = <PhaseHeaderSpec>[
    for (var i = 0; i < phaseRanges.length; i++)
      () {
        final r = phaseRanges[i];
        final k = r.key;
        return PhaseHeaderSpec(
          left: r.left,
          right: math.max(r.right, r.left + 108),
          label: '$k (${r.count})',
          accent: i.isEven ? const Color(0xFF0C7EA8) : const Color(0xFF45877E),
        );
      }(),
  ];

  final wm = isParallelView
      ? 'ALT · TIMELINE'
      : '${_eraWatermark(groupKey)} · CHRONOLOGY';

  return HexMicroGraphData(
    nodes: nodes,
    edges: edges,
    phases: phases,
    worldSize: Size(maxRight, 480),
    radius: radius,
    origin: origin,
    watermark: wm,
  );
}

class _SpineSlot {
  const _SpineSlot({
    required this.phaseKey,
    required this.anchor,
    this.upper,
    this.lower,
    required this.lowerIsParallel,
  });

  final String phaseKey;
  final TimelineEvent anchor;
  final TimelineEvent? upper;
  final TimelineEvent? lower;
  final bool lowerIsParallel;
}

String _phaseBucketOf(String timeLabel) {
  if (timeLabel.isEmpty || timeLabel.contains('未知')) return '时间未知';
  final m = RegExp(r'(\d{1,2})\s*月').firstMatch(timeLabel);
  if (m != null) {
    final month = int.tryParse(m.group(1)!) ?? 0;
    if (month >= 1 && month <= 12) {
      return '${month.toString().padLeft(2, '0')} 月';
    }
  }
  return timeLabel.length > 8 ? timeLabel.substring(0, 8) : timeLabel;
}

String _shortDateCode(TimelineEvent e) {
  if (e.parallel) return 'ALT';
  final label = (e.timeLabel ?? '').trim();
  final md = RegExp(r'(\d{1,2})\s*月\s*(\d{1,2})\s*日').firstMatch(label);
  if (md != null) {
    return '${md.group(1)!.padLeft(2, '0')}.${md.group(2)!.padLeft(2, '0')}';
  }
  final m = RegExp(r'(\d{1,2})\s*月').firstMatch(label);
  if (m != null) return '${m.group(1)!.padLeft(2, '0')}.??';
  if (e.yearFrom != null) return '${e.yearFrom}';
  return e.timeLabel?.trim().isNotEmpty == true ? e.timeLabel!.trim() : '时间未知';
}

String _shortEventTitle(String content) {
  final firstLine = content.split('\n').first.trim();
  final cleaned = firstLine.replaceAll(RegExp(r'[，。；、：:].*$'), '').trim();
  final pick = cleaned.length >= 4 ? cleaned : firstLine;
  if (pick.length <= 12) return pick;
  return '${pick.substring(0, 11)}…';
}
