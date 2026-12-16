import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/press_feedback.dart';
import 'library_pages.dart';
import 'library_widgets.dart';

/// Level 2 of the "曲谱" (Storyline) view: displays all collections in one
/// storyline chronologically from earliest to latest, anchored on a single
/// continuous tactical timeline canvas with consistent horizontal leads and
/// prequel/sequel branch connectors.
class StorylineDetailPage extends ConsumerWidget {
  const StorylineDetailPage({super.key, required this.group});

  final StorylineGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final words = ref
            .watch(collectionWordCountsProvider(Game.arknights))
            .valueOrNull ??
        const <String, int>{};
    final title = group.isFallback ? context.t.storylineOther : group.name;
    final clusters = _buildClusters(group.nodes);
    final primaryCount = group.primaryCollections.length;

    final entries = <_TrackItemSpec>[];
    for (var ci = 0; ci < clusters.length; ci++) {
      final cluster = clusters[ci];
      for (final b in cluster.before) {
        entries.add(
          _TrackItemSpec(
            clusterIndex: ci,
            kind: _TrackItemKind.before,
            node: b,
            widget: _AttachedCard(
              key: ValueKey('storyline-node-${b.locationId}'),
              node: b,
              theme: theme,
              isBefore: true,
              onTap: () => openCollectionOf(context, b.collection),
            ),
          ),
        );
      }
      entries.add(
        _TrackItemSpec(
          clusterIndex: ci,
          kind: _TrackItemKind.primary,
          node: cluster.primary,
          widget: _PrimaryCard(
            key: ValueKey('storyline-node-${cluster.primary.locationId}'),
            orderIndex: ci + 1,
            node: cluster.primary,
            theme: theme,
            words: words[cluster.primary.collection.id],
            onTap: () => openCollectionOf(context, cluster.primary.collection),
          ),
        ),
      );
      for (final a in cluster.after) {
        entries.add(
          _TrackItemSpec(
            clusterIndex: ci,
            kind: _TrackItemKind.after,
            node: a,
            widget: _AttachedCard(
              key: ValueKey('storyline-node-${a.locationId}'),
              node: a,
              theme: theme,
              isBefore: false,
              onTap: () => openCollectionOf(context, a.collection),
            ),
          ),
        );
      }
    }

    return LibraryScaffold(
      title: title,
      body: SingleChildScrollView(
        key: const ValueKey('storyline-detail-list'),
        padding: EdgeInsets.fromLTRB(
          14,
          8,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    color: group.isContinuous
                        ? theme.trace
                        : theme.cardBorder,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.isContinuous
                          ? context.t.storylineContinuousHint
                          : context.t.storylineDiscreteHint,
                      style: theme.ui(13, color: theme.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.t.libraryCountCollections(primaryCount),
                    style: theme.field(color: theme.textMuted, size: 13),
                  ),
                ],
              ),
            ),
            if (entries.isNotEmpty)
              _StorylineTrackCanvas(
                specs: [
                  for (final e in entries)
                    _TrackSlotData(
                      clusterIndex: e.clusterIndex,
                      kind: e.kind,
                    ),
                ],
                isContinuous: group.isContinuous,
                traceColor: theme.trace,
                accentTextColor:
                    theme.isDark ? Colors.white : theme.accentPrimary,
                branchColor: theme.cardBorder,
                dividerColor: theme.divider,
                surfaceColor: theme.bgPrimary,
                children: [for (final e in entries) e.widget],
              ),
          ],
        ),
      ),
    );
  }

  /// Groups `BEFORE` (above) and `AFTER` (below) cross-link nodes onto the
  /// primary `STORY_SET` node they belong to so adjacent clusters never visually
  /// merge their external links together.
  List<_StorylineCluster> _buildClusters(List<StorylineNode> nodes) {
    final clusters = <_StorylineCluster>[];
    final pendingBefore = <StorylineNode>[];
    for (final n in nodes) {
      if (n.isBefore) {
        pendingBefore.add(n);
      } else if (n.isAfter) {
        if (clusters.isNotEmpty) {
          clusters.last.after.add(n);
        } else {
          pendingBefore.add(n);
        }
      } else {
        clusters.add(
          _StorylineCluster(
            primary: n,
            before: List.of(pendingBefore),
            after: [],
          ),
        );
        pendingBefore.clear();
      }
    }
    if (pendingBefore.isNotEmpty) {
      clusters.add(
        _StorylineCluster(
          primary: pendingBefore.first,
          before: const [],
          after: pendingBefore.skip(1).toList(),
        ),
      );
    }
    return clusters;
  }
}

class _StorylineCluster {
  const _StorylineCluster({
    required this.primary,
    required this.before,
    required this.after,
  });

  final StorylineNode primary;
  final List<StorylineNode> before;
  final List<StorylineNode> after;
}

enum _TrackItemKind { before, primary, after }

class _TrackItemSpec {
  const _TrackItemSpec({
    required this.clusterIndex,
    required this.kind,
    required this.node,
    required this.widget,
  });

  final int clusterIndex;
  final _TrackItemKind kind;
  final StorylineNode node;
  final Widget widget;
}

class _TrackSlotData {
  const _TrackSlotData({
    required this.clusterIndex,
    required this.kind,
  });

  final int clusterIndex;
  final _TrackItemKind kind;
}

class _PrimaryCard extends StatelessWidget {
  const _PrimaryCard({
    super.key,
    required this.orderIndex,
    required this.node,
    required this.theme,
    required this.words,
    required this.onTap,
  });

  final int orderIndex;
  final StorylineNode node;
  final AppThemeTokens theme;
  final int? words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = node.collection;
    final month = releaseMonthOf(c.startTime);
    final parts = [
      if (c.stories > 0 && words != null) wordCountLabel(context, words!),
      if (c.stories > 0) context.t.libraryCountStories(c.stories),
      if (c.others > 0) context.t.libraryCountEntries(c.others),
      if (month != null) monthLabel(month),
    ];
    final isExternalShelf = c.kind != 'sidestory' && c.kind != 'branchline';

    return Semantics(
      button: true,
      child: PressBuilder(
        builder: (context, pressed) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: CutBorder.br(10)),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: pressed
                    ? pressTint(theme.cardSurface, theme.accentPrimary)
                    : theme.cardSurface,
                shape: CutBorder.br(
                  10,
                  side: BorderSide(
                    color: pressed ? theme.trace : theme.cardBorder,
                  ),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 3,
                      child: ColoredBox(color: theme.trace),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(15, 12, 10, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      orderIndex.toString().padLeft(2, '0'),
                                      style: theme.field(
                                        color: theme.accentText,
                                        size: 12,
                                        weight: 700,
                                      ),
                                    ),
                                    if (isExternalShelf) ...[
                                      const SizedBox(width: 8),
                                      AccentPill(
                                        shelfLabel(context, c.kind),
                                        muted: true,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  c.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.heading(16.5),
                                ),
                                if (parts.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    parts.join(' / '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.text(
                                      12.5,
                                      color: theme.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_sharp,
                            color: theme.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachedCard extends StatelessWidget {
  const _AttachedCard({
    super.key,
    required this.node,
    required this.theme,
    required this.isBefore,
    required this.onTap,
  });

  final StorylineNode node;
  final AppThemeTokens theme;
  final bool isBefore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = node.collection;
    final relationTag =
        isBefore ? context.t.storylinePrequel : context.t.storylineSequel;
    final shelfTag = shelfLabel(context, c.kind);

    return Semantics(
      button: true,
      child: PressBuilder(
        builder: (context, pressed) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: CutBorder.br(6)),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: pressed
                    ? pressTint(theme.bgSecondary, theme.textPrimary)
                    : theme.bgSecondary.withValues(alpha: 0.65),
                shape: CutBorder.br(
                  6,
                  side: BorderSide(
                    color: pressed
                        ? theme.textSecondary
                        : theme.cardBorder.withValues(alpha: 0.75),
                  ),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: theme.cardBorder.withValues(alpha: 0.8),
                          ),
                        ),
                        child: Text(
                          '${isBefore ? '▲' : '▼'} $relationTag · $shelfTag',
                          style: theme.ui(
                            12,
                            weight: 600,
                            color: theme.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.ui(
                            13.5,
                            weight: 600,
                            color: theme.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_sharp,
                        size: 18,
                        color: theme.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays out all cards of a storyline in a single continuous coordinate space
/// so the flowing primary timeline spine, consistent horizontal primary leads,
/// and per-cluster prequel/sequel branches never misalign or leave orphaned stubs.
class _StorylineTrackCanvas extends MultiChildRenderObjectWidget {
  const _StorylineTrackCanvas({
    required this.specs,
    required this.isContinuous,
    required this.traceColor,
    required this.accentTextColor,
    required this.branchColor,
    required this.dividerColor,
    required this.surfaceColor,
    required super.children,
  });

  final List<_TrackSlotData> specs;
  final bool isContinuous;
  final Color traceColor;
  final Color accentTextColor;
  final Color branchColor;
  final Color dividerColor;
  final Color surfaceColor;

  @override
  _RenderStorylineTrack createRenderObject(BuildContext context) =>
      _RenderStorylineTrack(
        specs: specs,
        isContinuous: isContinuous,
        traceColor: traceColor,
        accentTextColor: accentTextColor,
        branchColor: branchColor,
        dividerColor: dividerColor,
        surfaceColor: surfaceColor,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStorylineTrack renderObject,
  ) {
    renderObject
      ..specs = specs
      ..isContinuous = isContinuous
      ..traceColor = traceColor
      ..accentTextColor = accentTextColor
      ..branchColor = branchColor
      ..dividerColor = dividerColor
      ..surfaceColor = surfaceColor;
  }
}

class _TrackParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderStorylineTrack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TrackParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TrackParentData> {
  _RenderStorylineTrack({
    required List<_TrackSlotData> specs,
    required bool isContinuous,
    required Color traceColor,
    required Color accentTextColor,
    required Color branchColor,
    required Color dividerColor,
    required Color surfaceColor,
  })  : _specs = specs,
        _isContinuous = isContinuous,
        _traceColor = traceColor,
        _accentTextColor = accentTextColor,
        _branchColor = branchColor,
        _dividerColor = dividerColor,
        _surfaceColor = surfaceColor;

  static const double _railX = 14;
  static const double _branchX = 28;
  static const double _primaryLeft = 36;
  static const double _attachedLeft = 48;

  List<_TrackSlotData> _specs;
  set specs(List<_TrackSlotData> v) {
    _specs = v;
    markNeedsLayout();
  }

  bool _isContinuous;
  set isContinuous(bool v) {
    if (_isContinuous == v) return;
    _isContinuous = v;
    markNeedsLayout();
  }

  Color _traceColor;
  set traceColor(Color v) {
    if (_traceColor == v) return;
    _traceColor = v;
    markNeedsPaint();
  }

  Color _accentTextColor;
  set accentTextColor(Color v) {
    if (_accentTextColor == v) return;
    _accentTextColor = v;
    markNeedsPaint();
  }

  Color _branchColor;
  set branchColor(Color v) {
    if (_branchColor == v) return;
    _branchColor = v;
    markNeedsPaint();
  }

  Color _dividerColor;
  set dividerColor(Color v) {
    if (_dividerColor == v) return;
    _dividerColor = v;
    markNeedsPaint();
  }

  Color _surfaceColor;
  set surfaceColor(Color v) {
    if (_surfaceColor == v) return;
    _surfaceColor = v;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TrackParentData) {
      child.parentData = _TrackParentData();
    }
  }

  @override
  void performLayout() {
    var y = 0.0;
    var index = 0;
    var child = firstChild;
    while (child != null && index < _specs.length) {
      final spec = _specs[index];
      final prev = index > 0 ? _specs[index - 1] : null;
      if (prev != null) {
        if (prev.clusterIndex != spec.clusterIndex) {
          y += _isContinuous ? 14.0 : 24.0;
        } else {
          y += 6.0;
        }
      }
      final left =
          spec.kind == _TrackItemKind.primary ? _primaryLeft : _attachedLeft;
      final childWidth = math.max(0.0, constraints.maxWidth - left);
      child.layout(
        BoxConstraints(minWidth: childWidth, maxWidth: childWidth),
        parentUsesSize: true,
      );
      final pd = child.parentData! as _TrackParentData;
      pd.offset = Offset(left, y);
      y += child.size.height;
      child = pd.nextSibling;
      index++;
    }
    size = Size(constraints.maxWidth, y);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final children = <RenderBox>[];
    var cur = firstChild;
    while (cur != null) {
      children.add(cur);
      cur = (cur.parentData! as _TrackParentData).nextSibling;
    }

    // Collect geometry per cluster: primary anchor center & attached nodes.
    final clusterPrimaryY = <int, double>{};
    final clusterBeforeYs = <int, List<double>>{};
    final clusterAfterYs = <int, List<double>>{};
    final clusterBounds = <int, (double top, double bottom)>{};

    for (var i = 0; i < children.length && i < _specs.length; i++) {
      final box = children[i];
      final pd = box.parentData! as _TrackParentData;
      final spec = _specs[i];
      final top = pd.offset.dy;
      final bottom = top + box.size.height;
      final centerY = top + box.size.height / 2;

      final existing = clusterBounds[spec.clusterIndex];
      clusterBounds[spec.clusterIndex] = existing == null
          ? (top, bottom)
          : (math.min(existing.$1, top), math.max(existing.$2, bottom));

      switch (spec.kind) {
        case _TrackItemKind.primary:
          clusterPrimaryY[spec.clusterIndex] = centerY;
        case _TrackItemKind.before:
          (clusterBeforeYs[spec.clusterIndex] ??= []).add(centerY);
        case _TrackItemKind.after:
          (clusterAfterYs[spec.clusterIndex] ??= []).add(centerY);
      }
    }

    final sortedClusters = clusterPrimaryY.keys.toList()..sort();

    // 1. Discrete separator lines between independent clusters.
    if (!_isContinuous && sortedClusters.length > 1) {
      final divPaint = Paint()
        ..color = _dividerColor.withValues(alpha: 0.6)
        ..strokeWidth = 1;
      for (var k = 0; k < sortedClusters.length - 1; k++) {
        final b1 = clusterBounds[sortedClusters[k]]!.$2;
        final t2 = clusterBounds[sortedClusters[k + 1]]!.$1;
        final mid = (b1 + t2) / 2;
        canvas.drawLine(
          Offset(_primaryLeft, mid),
          Offset(size.width, mid),
          divPaint,
        );
      }
    }

    // 2. Static continuous timeline spine (ONLY between primary anchors!).
    if (_isContinuous && sortedClusters.length > 1) {
      final startY = clusterPrimaryY[sortedClusters.first]!;
      final endY = clusterPrimaryY[sortedClusters.last]!;

      if (endY > startY + 1) {
        // 2a. Recessed tactical track bed & telemetry ticks.
        canvas.drawLine(
          Offset(_railX, startY),
          Offset(_railX, endY),
          Paint()
            ..color = _traceColor.withValues(alpha: 0.16)
            ..strokeWidth = 6
            ..style = PaintingStyle.stroke,
        );
        final tickPaint = Paint()
          ..color = _traceColor.withValues(alpha: 0.30)
          ..strokeWidth = 1;
        for (var ty = startY + 14; ty < endY - 10; ty += 16) {
          canvas.drawLine(
            Offset(_railX - 4, ty),
            Offset(_railX + 4, ty),
            tickPaint,
          );
        }

        // 2b. Core spine with crisp directional gradient.
        final shader = ui.Gradient.linear(
          Offset(_railX, startY),
          Offset(_railX, endY),
          [_traceColor, _accentTextColor.withValues(alpha: 0.9), _traceColor],
          const [0.0, 0.5, 1.0],
        );
        canvas.drawLine(
          Offset(_railX, startY),
          Offset(_railX, endY),
          Paint()
            ..shader = shader
            ..strokeWidth = 2.4
            ..style = PaintingStyle.stroke,
        );

        // 2c. Directional chevrons along the spine between consecutive primary nodes.
        for (var k = 0; k < sortedClusters.length - 1; k++) {
          final y1 = clusterPrimaryY[sortedClusters[k]]!;
          final y2 = clusterPrimaryY[sortedClusters[k + 1]]!;
          if (y2 - y1 < 36) continue;
          final mid = (y1 + y2) / 2;
          final chevronPaint = Paint()
            ..color = _accentTextColor
            ..strokeWidth = 1.8
            ..style = PaintingStyle.stroke;
          final path = Path()
            ..moveTo(_railX - 4, mid - 3.5)
            ..lineTo(_railX, mid + 1)
            ..lineTo(_railX + 4, mid - 3.5);
          canvas.drawPath(path, chevronPaint);
        }
      }
    }

    // 3. Per-cluster consistent Gestalt horizontal arms, anchors & branches.
    final armPaint = Paint()
      ..color = _traceColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final branchPaint = Paint()
      ..color = _branchColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final pinPaint = Paint()..color = _traceColor;

    for (var k = 0; k < sortedClusters.length; k++) {
      final cid = sortedClusters[k];
      final py = clusterPrimaryY[cid]!;
      final befores = clusterBeforeYs[cid] ?? const <double>[];
      final afters = clusterAfterYs[cid] ?? const <double>[];

      // Consistent horizontal lead from rail node straight into EVERY primary card!
      canvas.drawLine(
        Offset(_railX + 5, py),
        Offset(_primaryLeft, py),
        armPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(_primaryLeft - 1, py),
          width: 4,
          height: 4,
        ),
        pinPaint,
      );

      // Prequel branches above this primary card (rooted at _branchX on the lead).
      if (befores.isNotEmpty) {
        final topY = befores.reduce(math.min);
        canvas.drawLine(
          Offset(_branchX, topY),
          Offset(_branchX, py),
          branchPaint,
        );
        for (final by in befores) {
          canvas.drawLine(
            Offset(_branchX, by),
            Offset(_attachedLeft, by),
            branchPaint,
          );
          final dot = Rect.fromCenter(
            center: Offset(_branchX, by),
            width: 6,
            height: 6,
          );
          canvas.drawRect(dot, Paint()..color = _surfaceColor);
          canvas.drawRect(dot, branchPaint);
        }
      }

      // Sequel branches below this primary card (rooted at _branchX on the lead).
      if (afters.isNotEmpty) {
        final bottomY = afters.reduce(math.max);
        canvas.drawLine(
          Offset(_branchX, py),
          Offset(_branchX, bottomY),
          branchPaint,
        );
        for (final ay in afters) {
          canvas.drawLine(
            Offset(_branchX, ay),
            Offset(_attachedLeft, ay),
            branchPaint,
          );
          final dot = Rect.fromCenter(
            center: Offset(_branchX, ay),
            width: 6,
            height: 6,
          );
          canvas.drawRect(dot, Paint()..color = _surfaceColor);
          canvas.drawRect(dot, branchPaint);
        }
      }

      // Branch tap junction node on the primary lead when branches exist.
      if (befores.isNotEmpty || afters.isNotEmpty) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(_branchX, py),
            width: 5,
            height: 5,
          ),
          Paint()..color = _branchColor,
        );
      }

      // Dual-bezel tactical primary anchor square on _railX.
      final outer = Rect.fromCenter(
        center: Offset(_railX, py),
        width: 12,
        height: 12,
      );
      canvas.drawRect(outer, Paint()..color = _surfaceColor);
      canvas.drawRect(
        outer,
        Paint()
          ..color = _traceColor
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(_railX, py),
          width: 6,
          height: 6,
        ),
        Paint()..color = _traceColor,
      );
    }

    canvas.restore();
    defaultPaint(context, offset);
  }
}
