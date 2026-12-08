import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import 'library_pages.dart';
import 'library_widgets.dart';

/// Level 2 of the SideStory Storyline view: lists the collections of one
/// storyline chronologically (earliest to latest) with visual connector rails
/// showing tight prequel/sequel links between related collections.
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
    final nodes = group.nodes;
    final primaryCount = group.primaryCollections.length;

    return LibraryScaffold(
      title: title,
      body: ListView.builder(
        key: const ValueKey('storyline-detail-list'),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: nodes.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Row(
                children: [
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
            );
          }

          final i = index - 1;
          final node = nodes[i];
          final (connectUp, connectDown) = _railConnections(nodes, i);
          return _StorylineNodeRow(
            key: ValueKey('storyline-node-${node.locationId}'),
            node: node,
            theme: theme,
            words: words[node.collection.id],
            connectUp: connectUp,
            connectDown: connectDown,
            isContinuous: group.isContinuous,
            isLast: i == nodes.length - 1,
            onTap: () => openCollectionOf(context, node.collection),
          );
        },
      ),
    );
  }

  /// Determines whether the vertical connector rail above and below node [i]
  /// should be drawn.
  ///
  /// - In a continuous storyline (`CONTINUE`), every node connects to its
  ///   predecessor and successor in chronological order.
  /// - In a discrete storyline (`DISCRETE` or fallback), unrelated primary
  ///   stories are disconnected, while explicit `BEFORE` / `AFTER` cross-link
  ///   nodes connect directly to their adjacent primary story.
  (bool up, bool down) _railConnections(List<StorylineNode> nodes, int i) {
    final n = nodes[i];
    if (group.isContinuous) {
      return (i > 0, i < nodes.length - 1);
    }
    if (n.isBefore) {
      return (i > 0 && nodes[i - 1].isBefore, i < nodes.length - 1);
    }
    if (n.isAfter) {
      return (i > 0, i < nodes.length - 1 && nodes[i + 1].isAfter);
    }
    // Primary STORY_SET in a discrete storyline: only connect to adjacent
    // BEFORE (above) or AFTER (below) cross-links.
    final up = i > 0 && nodes[i - 1].isBefore;
    final down = i < nodes.length - 1 && nodes[i + 1].isAfter;
    return (up, down);
  }
}

class _StorylineNodeRow extends StatelessWidget {
  const _StorylineNodeRow({
    super.key,
    required this.node,
    required this.theme,
    required this.words,
    required this.connectUp,
    required this.connectDown,
    required this.isContinuous,
    required this.isLast,
    required this.onTap,
  });

  final StorylineNode node;
  final AppThemeTokens theme;
  final int? words;
  final bool connectUp;
  final bool connectDown;
  final bool isContinuous;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = node.collection;
    final month = releaseMonthOf(c.startTime);
    final parts = [
      if (c.stories > 0 && words != null) wordCountLabel(context, words!),
      if (c.others > 0) context.t.libraryCountEntries(c.others),
      if (month != null) monthLabel(month),
    ];

    final isExternalShelf = c.kind != 'sidestory' && c.kind != 'branchline';
    final relationTag = node.isBefore
        ? context.t.storylinePrequel
        : node.isAfter
            ? context.t.storylineSequel
            : null;

    return CustomPaint(
      painter: _StorylineRailPainter(
        lineColor: node.isPrimary ? theme.trace : theme.cardBorder,
        branchColor: theme.trace,
        markerColor: theme.trace,
        surfaceColor: theme.bgPrimary,
        connectUp: connectUp,
        connectDown: connectDown,
        isBranch: !node.isPrimary,
        showDirectionTick: connectDown && isContinuous,
      ),
      child: Padding(
        padding: EdgeInsets.only(left: node.isPrimary ? 30 : 38),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              child: PressRow(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 12, 8, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (relationTag != null || isExternalShelf) ...[
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (relationTag != null)
                                      IndexTag(
                                        relationTag,
                                        current: true,
                                      ),
                                    if (isExternalShelf)
                                      AccentPill(
                                        shelfLabel(context, c.kind),
                                        muted: true,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                              ],
                              Text(
                                c.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: node.isPrimary
                                    ? theme.heading(16)
                                    : theme.heading(
                                        15,
                                        color: theme.textSecondary,
                                      ),
                              ),
                              if (parts.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  parts.join(' / '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.text(
                                    13,
                                    color: theme.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_sharp,
                          color: theme.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!isLast) rowDivider(theme),
          ],
        ),
      ),
    );
  }
}

/// Paints the square industrial timeline rail, prequel/sequel branch spur,
/// and directional tick for one storyline row without requiring IntrinsicHeight.
class _StorylineRailPainter extends CustomPainter {
  const _StorylineRailPainter({
    required this.lineColor,
    required this.branchColor,
    required this.markerColor,
    required this.surfaceColor,
    required this.connectUp,
    required this.connectDown,
    required this.isBranch,
    required this.showDirectionTick,
  });

  final Color lineColor;
  final Color branchColor;
  final Color markerColor;
  final Color surfaceColor;
  final bool connectUp;
  final bool connectDown;
  final bool isBranch;
  final bool showDirectionTick;

  static const double _railX = 12;
  static const double _markerY = 26;
  static const double _nodeSize = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final spinePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    if (connectUp) {
      canvas.drawLine(
        const Offset(_railX, 0),
        const Offset(_railX, _markerY),
        spinePaint,
      );
    }
    if (connectDown) {
      canvas.drawLine(
        const Offset(_railX, _markerY),
        Offset(_railX, size.height),
        spinePaint,
      );
    }

    if (showDirectionTick && size.height > _markerY + 18) {
      final tickY = size.height - 6;
      final tickPath = Path()
        ..moveTo(_railX - 3.5, tickY - 3.5)
        ..lineTo(_railX, tickY)
        ..lineTo(_railX + 3.5, tickY - 3.5);
      canvas.drawPath(tickPath, spinePaint);
    }

    if (isBranch) {
      // L-shaped horizontal spur to a hollow square marker for BEFORE / AFTER
      // cross-links.
      const branchEndX = _railX + 14;
      final branchPaint = Paint()
        ..color = branchColor
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        const Offset(_railX, _markerY),
        const Offset(branchEndX, _markerY),
        branchPaint,
      );
      final rect = Rect.fromCenter(
        center: const Offset(branchEndX + _nodeSize / 2, _markerY),
        width: _nodeSize,
        height: _nodeSize,
      );
      canvas.drawRect(rect, Paint()..color = surfaceColor);
      canvas.drawRect(rect, branchPaint);
    } else {
      // Solid square marker on the main spine for primary STORY_SET nodes.
      final rect = Rect.fromCenter(
        center: const Offset(_railX, _markerY),
        width: _nodeSize,
        height: _nodeSize,
      );
      canvas.drawRect(rect, Paint()..color = markerColor);
    }
  }

  @override
  bool shouldRepaint(_StorylineRailPainter old) =>
      lineColor != old.lineColor ||
      branchColor != old.branchColor ||
      markerColor != old.markerColor ||
      surfaceColor != old.surfaceColor ||
      connectUp != old.connectUp ||
      connectDown != old.connectDown ||
      isBranch != old.isBranch ||
      showDirectionTick != old.showDirectionTick;
}
