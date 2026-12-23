import 'dart:ui';

import 'package:arklores/core/library/library_queries.dart';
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
  test('hex silhouettes fit the card and stay stable for each story', () {
    for (final card in [
      const Rect.fromLTWH(22, 48, 130, 50),
      const Rect.fromLTWH(80, 30, 142, 62),
      const Rect.fromLTWH(88, 20, 210, 70),
    ]) {
      final shapes = <String>{};
      for (var i = 0; i < 20; i++) {
        final patch = StoryPatch(card, 'story-$i');
        final bounds = patch.fill.getBounds();
        expect(bounds.left, greaterThanOrEqualTo(card.left));
        expect(bounds.right, lessThanOrEqualTo(card.right));
        expect(card.top - bounds.top, inInclusiveRange(10, 13));
        expect(bounds.bottom - card.bottom, inInclusiveRange(10, 13));
        expect(
          StoryPatch(card, 'story-$i').fill.getBounds(),
          bounds,
        );
        shapes.add(bounds.toString());
      }
      expect(shapes.length, greaterThan(1));
    }
  });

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

  test('all sets appear once in their row with exact cross-story endpoints',
      () {
    final map = StoryRows(groups);
    expect(map.cells.length, groups.expand((g) => g.primaryCollections).length);
    expect(
      map.links.map((e) => (e.from.collection.id, e.to.collection.id)),
      unorderedEquals([
        ('m2', 'b1'),
        ('a1', 'm1'),
        ('m1', 'b1'),
        ('b1', 'm2'),
        ('r1', 'k1'),
      ]),
    );
    expect(map.sequence.length, 3);
    expect(map.sequence.where((e) => e.from.group.id == 'summer'), isEmpty);
    for (final row in map.cells) {
      expect(
        (row.center.dy - StoryRows.y(row.row)).abs(),
        row.group.isContinuous && row.group.primaryCollections.length > 1
            ? StoryCell.stagger
            : 0,
      );
    }
  });

  test('only the selected story exposes its own prerequisites and successors',
      () {
    final rows = StoryRows(groups);
    StoryCell cell(String id) =>
        rows.cells.singleWhere((c) => c.collection.id == id);
    expect(rows.directLinks(null), isEmpty);
    expect(
      rows
          .directLinks(cell('m1'))
          .map((e) => (e.from.collection.id, e.to.collection.id)),
      unorderedEquals([('a1', 'm1'), ('m1', 'b1')]),
    );
    expect(rows.directLinks(cell('r1')).single.to, cell('k1'));
    expect(rows.directLinks(cell('s1')), isEmpty);
    expect(rows.sequence, hasLength(3));
  });

  test('15 rows have separate cards and links never cross a card interior', () {
    final rows = StoryRows([
      ...groups,
      for (var i = groups.length; i < 15; i++)
        StorylineGroup(
          id: 'g$i',
          name: '组$i',
          type: 'CONTINUE',
          sortOrder: i,
          nodes: [
            _node('before$i', cMain1, 'BEFORE', 0),
            for (var j = 0; j < i; j++)
              _node('n$i-$j', _col('c$i-$j', '故事$j'), 'STORY_SET', j + 1),
          ],
        ),
    ]);
    for (final edge in rows.sequence) {
      final path = rows.sequenceRoute(edge);
      expect(path.first, edge.from.posterCenter.translate(27, 0));
      expect(path.last, edge.to.posterCenter.translate(-27, 0));
      expect(path.length, 8);
      for (var i = 1; i < path.length; i++) {
        final delta = path[i] - path[i - 1];
        expect(delta.dx, greaterThan(0));
        expect(
          delta.dy.abs() / delta.dx,
          closeTo(i.isOdd ? 0 : 1.732050808, 0.000001),
        );
      }
    }
    final bounds = <Rect>[];
    for (final c in rows.cells) {
      expect(bounds.any(c.bounds.overlaps), isFalse);
      expect((Offset.zero & rows.size).contains(c.bounds.bottomRight), isTrue);
      bounds.add(c.bounds.deflate(1));
    }
    for (final link in rows.links) {
      final path = rows.route(link);
      expect(path.first.dy, link.from.bounds.bottom);
      expect(path[1].dy, greaterThan(path.first.dy));
      expect(path.last.dy, link.to.bounds.top);
      expect(path[path.length - 2].dy, lessThan(path.last.dy));
      for (var i = 1; i < path.length; i++) {
        final segment = Rect.fromPoints(path[i - 1], path[i]).inflate(0.5);
        expect(bounds.any(segment.overlaps), isFalse);
      }
    }
  });
}
