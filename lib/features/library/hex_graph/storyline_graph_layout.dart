import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/library/library_queries.dart';
import 'hex_geometry.dart';

const _ink = [
  Color(0xFF00698C),
  Color(0xFF116959),
  Color(0xFFA94D18),
  Color(0xFF614897),
  Color(0xFF816117),
  Color(0xFF365B99),
];

/// A connected patch of flat-top cells. Only the two outer rows peek out.
class StoryPatch {
  StoryPatch(Rect card, String id) {
    final seed =
        id.codeUnits.fold<int>(17, (a, b) => (a * 31 + b) & 0x7fffffff);
    final random = math.Random(seed);
    final reveal = 10.0 + random.nextDouble() * 3;
    final radius = (card.height / 2 + reveal) / (1.5 * math.sqrt(3));
    final span =
        math.max(0, ((card.width / 2 - radius) / (1.5 * radius)).floor());
    final slack = math.max(0.0, card.width / 2 - (span * 1.5 + 1) * radius);
    final origin =
        card.center.translate((random.nextDouble() * 2 - 1) * slack, 0);
    final cells = <HexCoord>{};
    final peaks = [
      for (var i = -span; i <= span; i++)
        if (i.isEven) i,
    ];
    for (var i = -span; i <= span; i++) {
      cells.add(HexCoord.offset(i, 0));
      if (i.isOdd) cells.add(HexCoord.offset(i, -1));
    }
    for (final side in [-1, 1]) {
      peaks.shuffle(random);
      final count = 1 + random.nextInt(peaks.length);
      for (final i in peaks.take(count)) {
        cells.add(HexCoord.offset(i, side));
      }
    }
    for (final h in cells) {
      final vertices = hexVertices(hexCenter(h, radius, origin), radius);
      fill.addPolygon(vertices, true);
      for (final (i, delta) in hexNeighborDirs.indexed) {
        if (cells.contains(HexCoord(h.q + delta.q, h.r + delta.r))) continue;
        final a = vertices[i];
        final b = vertices[(i + 1) % 6];
        outline
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      }
    }
  }
  final fill = Path();
  final outline = Path();

  void paint(Canvas canvas, Color color, {bool strong = false}) {
    canvas.drawPath(
      fill,
      Paint()..color = color.withValues(alpha: strong ? 0.40 : 0.21),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strong ? 1.6 : 1.1
        ..color = color.withValues(alpha: strong ? 0.96 : 0.76),
    );
  }
}

// Low, fused silhouettes leave room for the same nameplate as timeline eras.
List<HexCoord> storyGroupCells(int row, int count) => [
      if (count >= 5 || row % 3 == 1) const HexCoord(-2, 1),
      const HexCoord(-1, 0),
      if (row % 3 != 1 || count >= 5) const HexCoord(-1, 1),
      const HexCoord(0, 0),
      const HexCoord(1, 0),
      if (row % 3 != 2 || count >= 9) const HexCoord(1, -1),
      if (count >= 9 || row % 3 == 2) const HexCoord(2, -1),
    ];

const storyRowColors = [
  Color(0xFF61D4F6),
  Color(0xFF8BDFC2),
  Color(0xFFFFBD83),
  Color(0xFFB3AAFF),
  Color(0xFFE3D585),
  Color(0xFF8FB8FA),
];

class StoryCell {
  StoryCell(this.group, this.collection, this.row, this.column);

  final StorylineGroup group;
  final LibraryCollection collection;
  final int row;
  final int column;
  static const pitch = 162.0;
  static const stagger = 21.0;
  static const imageHalfWidth = 27.0;
  static const imageOffset = -10.0;
  Color get ink => _ink[row % _ink.length];
  Color get accent => storyRowColors[row % storyRowColors.length];
  late final Offset center = Offset(
        222 + column * pitch,
        StoryRows.y(row) +
            (group.isContinuous && group.primaryCollections.length > 1
                ? (column.isEven ? -stagger : stagger)
                : 0),
      );
  Offset get posterCenter => center.translate(0, imageOffset);
  Rect get bounds => Rect.fromCenter(center: center, width: 102, height: 74);
}

typedef StoryLink = ({StoryCell from, StoryCell to});

/// All story sets share one world. Each cross-reference resolves to its
/// primary collection, never to a copy of the referenced card.
class StoryRows {
  StoryRows(this.source) : groups = _withExternalSets(source) {
    final owners = <String, StoryCell>{};
    for (final (row, group) in groups.indexed) {
      StoryCell? previous;
      for (final (column, collection) in group.primaryCollections.indexed) {
        final cell = StoryCell(group, collection, row, column);
        cells.add(cell);
        owners.putIfAbsent(collection.id, () => cell);
        if (previous != null && group.isContinuous) {
          sequence.add((from: previous, to: cell));
        }
        previous = cell;
      }
    }
    for (final group in groups) {
      final pending = <String>[];
      StoryCell? previous;
      for (final node in group.nodes) {
        final cell = owners[node.collection.id];
        if (node.isPrimary) {
          for (final id in pending) {
            _link(owners[id], cell);
          }
          pending.clear();
          previous = cell;
        } else if (node.isBefore) {
          pending.add(node.collection.id);
        } else if (node.isAfter) {
          _link(previous, cell);
        }
      }
    }
  }

  // Some older indexes reference sets that have no STORY_SET owner.
  static List<StorylineGroup> _withExternalSets(List<StorylineGroup> source) {
    final ids = {
      for (final g in source)
        for (final c in g.primaryCollections) c.id,
    };
    final extras = <StorylineNode>[];
    for (final n in source.expand((g) => g.nodes)) {
      if (!ids.add(n.collection.id)) continue;
      extras.add(
        StorylineNode(
          locationId: n.locationId,
          collection: n.collection,
          nodeType: 'STORY_SET',
          storySetType: n.storySetType,
          sortOrder: extras.length,
        ),
      );
    }
    if (extras.isEmpty) return source;
    return [
      ...source,
      StorylineGroup(
        id: '_linked_sets',
        name: '关联故事',
        type: 'DISCRETE',
        sortOrder: source.length,
        nodes: extras,
      ),
    ];
  }

  final List<StorylineGroup> source;
  final List<StorylineGroup> groups;
  final cells = <StoryCell>[];
  final sequence = <StoryLink>[];
  final links = <StoryLink>{};

  Iterable<StoryLink> directLinks(StoryCell? selected) {
    if (selected == null) return const <StoryLink>[];
    return links.where((e) => e.from == selected || e.to == selected);
  }

  void _link(StoryCell? from, StoryCell? to) {
    if (from == null || to == null || from == to) return;
    final edge = (from: from, to: to);
    if (!sequence.contains(edge)) links.add(edge);
  }

  static const rowPitch = 148.0;
  static double y(int row) => 122.0 + row * rowPitch;

  // Three equal 60-degree steps, with horizontal leads at the poster edges.
  List<Offset> sequenceRoute(StoryLink link) {
    final start = link.from.posterCenter.translate(StoryCell.imageHalfWidth, 0);
    final end = link.to.posterCenter.translate(-StoryCell.imageHalfWidth, 0);
    final dy = (end.dy - start.dy) / 3;
    final dx = dy.abs() / math.sqrt(3);
    final lead = (end.dx - start.dx - 7 * dx) / 2;
    return [
      start,
      for (var i = 0; i < 3; i++) ...[
        start.translate(lead + 3 * i * dx, i * dy),
        start.translate(lead + (3 * i + 1) * dx, (i + 1) * dy),
      ],
      end,
    ];
  }

  Size get size => Size(
        cells.fold<double>(840, (w, c) => math.max(w, c.bounds.right + 120)),
        y(groups.length) + 12,
      );

  // Parallel spans through the same column gap get separate tracks.
  late final Map<StoryLink, double> _tracks = _assignTracks();

  Map<StoryLink, double> _assignTracks() {
    final gaps = <int, List<StoryLink>>{};
    for (final e in links) {
      if (e.to.row == e.from.row + 1) continue;
      final gap =
          e.to.column >= e.from.column ? e.from.column : e.from.column - 1;
      (gaps[gap] ??= []).add(e);
    }
    final result = <StoryLink, double>{};
    for (final edges in gaps.values) {
      int start(StoryLink e) => math.min(e.from.row + 1, e.to.row);
      int end(StoryLink e) => math.max(e.from.row + 1, e.to.row);
      edges.sort((a, b) => start(a).compareTo(start(b)));
      final ends = <int>[];
      final tracks = <StoryLink, int>{};
      for (final e in edges) {
        var index = ends.indexWhere((last) => last <= start(e));
        if (index < 0) {
          index = ends.length;
          ends.add(end(e));
        } else {
          ends[index] = end(e);
        }
        tracks[e] = index;
      }
      for (final entry in tracks.entries) {
        // Leave the middle of the gap clear for the reading-order chevron.
        final slot = entry.value ~/ 2;
        final spacing = math.min(6.0, 12 / math.max(1, (ends.length - 1) ~/ 2));
        result[entry.key] = (entry.value.isEven ? -1 : 1) * (12 + slot * spacing);
      }
    }
    return result;
  }

  // Long vertical segments stay in column gaps. Horizontal segments use
  // the clear space between rows, with distinct ports at shared endpoints.
  List<Offset> route(StoryLink link) {
    final a = link.from;
    final b = link.to;
    // Reading direction is invariant even when the successor is above us.
    final adjacent = b.row == a.row + 1;
    if (adjacent && a.column == b.column) {
      return [a.bounds.bottomCenter, b.bounds.topCenter];
    }
    final exit = a.bounds.bottomCenter.translate((b.column % 5 - 2) * 9, 0);
    final entry = b.bounds.topCenter.translate((a.column % 5 - 2) * 9, 0);
    final outY = y(a.row) + rowPitch / 2 + ((b.column + a.row) % 4 - 1.5) * 5;
    final inY = y(b.row) - rowPitch / 2 + ((a.column + b.row) % 4 - 1.5) * 5;
    final x = a.center.dx +
        (b.column >= a.column ? 1 : -1) * StoryCell.pitch / 2 +
        (_tracks[link] ?? 0);
    return [
      exit,
      Offset(exit.dx, outY),
      if (!adjacent) ...[
        Offset(x, outY),
        Offset(x, inY),
        Offset(entry.dx, inY),
      ] else
        Offset(entry.dx, outY),
      entry,
    ];
  }
}

class StoryRowsPainter extends CustomPainter {
  const StoryRowsPainter(this.layout, this.selected);
  final StoryRows layout;
  final StoryCell? selected;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < layout.groups.length; i++) {
      final y = StoryRows.y(i);
      canvas.drawRect(
        Rect.fromLTWH(0, y - 60, size.width, 120),
        Paint()
          ..color = i == selected?.row
              ? const Color(0x1533C7F0)
              : const Color(0x07FFFFFF),
      );
    }
    bool active(StoryLink e) => e.from == selected || e.to == selected;
    for (final e in layout.sequence) {
      final points = layout.sequenceRoute(e);
      final color = selected == null || active(e)
          ? HexLinePalette.active
          : HexLinePalette.active.withValues(alpha: 0.25);
      final width = active(e) ? 2.4 : 1.85;
      canvas.drawPath(
        polylinePath(points),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
      final dot = Paint()..color = color;
      for (final p in points.skip(1).take(points.length - 2)) {
        canvas.drawRect(Rect.fromCenter(center: p, width: 3, height: 3), dot);
      }
      drawPolylineChevron(canvas, points, 0.5, color, strokeWidth: width);
    }
    for (final e in layout.directLinks(selected)) {
      _arrow(canvas, layout.route(e), e.from.ink, 2.6);
    }
  }

  void _arrow(Canvas canvas, List<Offset> points, Color color, double width) {
    final path = Path()..addPolygon(points, false);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width + 3
      ..color = const Color(0xFFC2C7CD);
    canvas.drawPath(path, line);
    canvas.drawPath(
      path,
      line
        ..strokeWidth = width
        ..color = color,
    );
    final tip = points.last;
    final delta = tip - points[points.length - 2];
    final dir = delta / delta.distance;
    final wing = Offset(-dir.dy, dir.dx) * 4;
    canvas.drawPath(
      Path()
        ..addPolygon([tip, tip - dir * 8 + wing, tip - dir * 8 - wing], true),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(StoryRowsPainter oldDelegate) =>
      layout != oldDelegate.layout || selected != oldDelegate.selected;
}
