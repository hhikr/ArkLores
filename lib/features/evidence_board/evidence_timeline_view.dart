/// Synced Chronological Terra Year View over [EvidenceBoardState]:
/// ordered dated nodes, parallel-worldline [Hatch] badges, prominent local
/// Contradiction Sentinel warnings (`accentPrimary`, zero red!) with PRTS
/// inferred-year disclaimer, undated staging list, and tap-to-jump-to-Canvas.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_consistency.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/search_marks.dart';
import 'evidence_node_card.dart';
import 'evidence_painters.dart';

/// Chronological Terra Year projection sharing [EvidenceBoardState] with Canvas
/// and Outline views.
class EvidenceTimelineView extends ConsumerWidget {
  const EvidenceTimelineView({
    super.key,
    required this.boardState,
    required this.onJumpToNode,
    required this.onEditNode,
    this.topBarOffset = 76.0,
  });

  final EvidenceBoardState boardState;
  final ValueChanged<EvidenceNode> onJumpToNode;
  final ValueChanged<EvidenceNode> onEditNode;
  final double topBarOffset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final snap = boardState.snapshot;
    final matched = boardState.filteredNodeIds;
    final words = searchWords(boardState.filter.query);
    final conflictingNodes = boardState.conflictingNodeIds;

    final visibleNodes = [
      for (final n in snap.nodes)
        if (!boardState.filter.isActive || matched.contains(n.id)) n,
    ];

    final datedByYear = <int, List<EvidenceNode>>{};
    final undated = <EvidenceNode>[];
    for (final node in visibleNodes) {
      final yr = node.effectiveYearStart;
      if (yr != null) {
        (datedByYear[yr] ??= []).add(node);
      } else {
        undated.add(node);
      }
    }

    final sortedYears = datedByYear.keys.toList()..sort();
    for (final yr in sortedYears) {
      datedByYear[yr]!.sort((a, b) {
        if (a.isParallel != b.isParallel) return a.isParallel ? 1 : -1;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    }

    return SearchMarks(
      words: words,
      child: ColoredBox(
        color: theme.bgPrimary,
        child: ListView(
          key: const ValueKey('evidence-timeline-list'),
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + topBarOffset,
            16,
            110 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Contradiction Sentinel banner cards (accentPrimary + onAccent, zero red!)
            if (boardState.contradictions.isNotEmpty) ...[
              for (final warning in boardState.contradictions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ContradictionSentinelCard(
                    warning: warning,
                    snapshot: snap,
                    onJumpToNode: onJumpToNode,
                  ),
                ),
              const SizedBox(height: 6),
            ],

            // Subtle PRTS disclaimer footer/header notice
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.bgSecondary,
                border: Border.all(color: theme.divider),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_sharp,
                    size: 16,
                    color: evidenceAccentInk(theme),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      terraTimelineDisclaimer,
                      style: theme.text(
                        12.5,
                        color: theme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (sortedYears.isEmpty && undated.isEmpty)
              const EmptyState(
                title: '年表视图暂无节点',
                text: '为节点标注泰拉年份后，将按先后顺序自动编排并检测时序矛盾。',
              ),

            // Dated year columns along crisp vertical trace rail
            for (final year in sortedYears)
              _buildYearGroup(
                theme: theme,
                year: year,
                nodes: datedByYear[year]!,
                conflictingNodes: conflictingNodes,
              ),

            // Undated staging section
            if (undated.isNotEmpty) ...[
              const SizedBox(height: 12),
              SectionTitle(
                title: '未标注年份（待补时序）',
                code: 'UNDATED STAGING',
                size: 17,
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                trailing: IndexTag('${undated.length}', quiet: true),
              ),
              Container(
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  border: Border.all(color: theme.divider),
                ),
                child: Column(
                  children: [
                    for (final node in undated)
                      PressRow(
                        onTap: () => onJumpToNode(node),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: theme.divider),
                            ),
                          ),
                          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    IndexTag(
                                      evidenceNodeKindLabel(node.kind),
                                      quiet: true,
                                    ),
                                    const SizedBox(height: 4),
                                    MarkedText(
                                      node.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.heading(14.5),
                                    ),
                                  ],
                                ),
                              ),
                              AppButton(
                                '补年份',
                                small: true,
                                onPressed: () => onEditNode(node),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildYearGroup({
    required AppThemeTokens theme,
    required int year,
    required List<EvidenceNode> nodes,
    required Set<String> conflictingNodes,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left vertical Terra year rail
            SizedBox(
              width: 74,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    color: theme.tagBackground,
                    child: Text(
                      '$year',
                      style: sairaStyle(
                        size: 14,
                        weight: 800,
                        width: 112,
                        tabular: true,
                        color: theme.tagForeground,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Container(
                        width: 2,
                        color: theme.trace.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Right year event cards
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final node in nodes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _buildTimelineNodeTile(
                        theme: theme,
                        node: node,
                        hasConflict: conflictingNodes.contains(node.id),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineNodeTile({
    required AppThemeTokens theme,
    required EvidenceNode node,
    required bool hasConflict,
  }) {
    final rangeLabel = (node.yearFrom != null &&
            node.yearTo != null &&
            node.yearFrom != node.yearTo)
        ? '${node.yearFrom}–${node.yearTo} 年'
        : '${node.effectiveYearStart} 年';
    final detail = node.snippet.trim().isNotEmpty
        ? node.snippet.trim()
        : node.body.trim();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onJumpToNode(node),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: theme.cardSurface,
          shape: CutBorder.br(
            8,
            side: BorderSide(
              color: hasConflict ? theme.trace : theme.cardBorder,
              width: hasConflict ? 1.6 : 1.0,
            ),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (node.isParallel)
                SizedBox(
                  width: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: theme.divider)),
                    ),
                    child: const Hatch(alpha: 0.30),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IndexTag(
                            evidenceNodeKindLabel(node.kind),
                            quiet: true,
                          ),
                          Text(
                            rangeLabel,
                            style: theme.field(
                              size: 12,
                              weight: 700,
                              color: evidenceAccentInk(theme),
                            ),
                          ),
                          if (node.isParallel)
                            const IndexTag('平行世界', current: true),
                          if (hasConflict)
                            const IndexTag('时序冲突', current: true),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MarkedText(
                        node.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.heading(15),
                      ),
                      if (detail.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        MarkedText(
                          detail,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.text(
                            13,
                            color: theme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Center(
                  child: Icon(
                    Icons.chevron_right_sharp,
                    size: 20,
                    color: theme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContradictionSentinelCard extends ConsumerWidget {
  const _ContradictionSentinelCard({
    required this.warning,
    required this.snapshot,
    required this.onJumpToNode,
  });

  final EvidenceContradiction warning;
  final EvidenceBoardSnapshot snapshot;
  final ValueChanged<EvidenceNode> onJumpToNode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final fromNode = snapshot.nodeById(warning.fromNodeId);
    final toNode = snapshot.nodeById(warning.toNodeId);
    final badge = warning.kind == EvidenceContradictionKind.temporalInversion
        ? '时间倒置'
        : '平行世界混连';

    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        border: Border.all(color: theme.trace, width: 1.4),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 30,
              color: theme.accentPrimary,
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '!',
                style: theme.ui(16, weight: 800, color: theme.onAccent),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IndexTag(badge, current: true),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            warning.summary,
                            style: theme.heading(14.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      warning.detail,
                      style: theme.text(
                        13,
                        color: theme.textPrimary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      warning.disclaimer,
                      style: theme.text(
                        12,
                        color: theme.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    if (fromNode != null || toNode != null) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (fromNode != null)
                            AppButton(
                              '查看：${fromNode.title}',
                              small: true,
                              onPressed: () => onJumpToNode(fromNode),
                            ),
                          if (toNode != null)
                            AppButton(
                              '查看：${toNode.title}',
                              small: true,
                              onPressed: () => onJumpToNode(toNode),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
