/// Synced Outline View over [EvidenceBoardState]: collapsible cluster
/// [FoldBlock]s, [PressRow] items with [SearchMarks] highlighting, Unplaced
/// Evidence Tray section, conflict summary strip, and inline quick actions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_consistency.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/search_marks.dart';
import 'evidence_node_card.dart';
import 'evidence_painters.dart';

/// Outline projection sharing the exact [EvidenceBoardState] with Canvas and
/// Timeline views.
class EvidenceOutlineView extends ConsumerStatefulWidget {
  const EvidenceOutlineView({
    super.key,
    required this.boardState,
    required this.onLocateNode,
    required this.onEditNode,
    required this.onDeleteNode,
    required this.onPlaceNode,
    required this.onAutoPlaceAll,
    required this.onAddNode,
    required this.onAddCluster,
    required this.onEditCluster,
    this.topBarOffset = 76.0,
  });

  final EvidenceBoardState boardState;
  final ValueChanged<EvidenceNode> onLocateNode;
  final ValueChanged<EvidenceNode> onEditNode;
  final ValueChanged<EvidenceNode> onDeleteNode;
  final ValueChanged<EvidenceNode> onPlaceNode;
  final VoidCallback onAutoPlaceAll;
  final VoidCallback onAddNode;
  final VoidCallback onAddCluster;
  final ValueChanged<EvidenceCluster> onEditCluster;
  final double topBarOffset;

  @override
  ConsumerState<EvidenceOutlineView> createState() =>
      _EvidenceOutlineViewState();
}

class _EvidenceOutlineViewState extends ConsumerState<EvidenceOutlineView> {
  final Set<String> _collapsedSections = {};

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final state = widget.boardState;
    final snap = state.snapshot;
    final matched = state.filteredNodeIds;
    final words = searchWords(state.filter.query);
    final conflictingNodes = state.conflictingNodeIds;

    final visiblePlaced = [
      for (final n in snap.placedNodes)
        if (!state.filter.isActive || matched.contains(n.id)) n,
    ];
    final visibleUnplaced = [
      for (final n in snap.unplacedNodes)
        if (!state.filter.isActive || matched.contains(n.id)) n,
    ];

    final assignedIds = <String>{};
    final ungrouped = <EvidenceNode>[];
    for (final c in snap.clusters) {
      for (final n in visiblePlaced) {
        if (n.clusterId == c.id) assignedIds.add(n.id);
      }
    }
    for (final n in visiblePlaced) {
      if (!assignedIds.contains(n.id)) ungrouped.add(n);
    }

    return SearchMarks(
      words: words,
      child: ColoredBox(
        color: theme.bgPrimary,
        child: ListView(
          key: const ValueKey('evidence-outline-list'),
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + widget.topBarOffset,
            16,
            110 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Contradiction summary strip (zero red!)
            if (state.contradictions.isNotEmpty) ...[
              NoticeBox(
                '${state.contradictions.map((c) => c.summary).join('；')}\n$terraTimelineDisclaimer',
                title: '检测到 ${state.contradictions.length} 处时序或世界线预警',
              ),
              const SizedBox(height: 14),
            ],

            // Quick header bar
            Row(
              children: [
                Expanded(
                  child: FactsRow([
                    '${snap.placedNodes.length} 已落格',
                    '${snap.unplacedNodes.length} 待布证',
                    '${snap.edges.length} 连线',
                  ]),
                ),
                AppButton(
                  '新建簇',
                  small: true,
                  icon: Icons.workspaces_sharp,
                  onPressed: widget.onAddCluster,
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (snap.nodes.isEmpty)
              EmptyState(
                title: '证据板暂无线索',
                text: '新建原文摘录、人物或假说节点，即可在画布、大纲与年表之间同步整理。',
                action: AppButton(
                  '新建节点',
                  kind: ButtonKind.go,
                  icon: Icons.add_sharp,
                  onPressed: widget.onAddNode,
                ),
              ),

            // Unplaced Evidence Tray section
            if (visibleUnplaced.isNotEmpty) ...[
              _buildSectionFold(
                theme: theme,
                sectionKey: '_unplaced',
                title: '待布证匣',
                subtitle: 'UNPLACED TRAY',
                count: visibleUnplaced.length,
                highlight: true,
                trailing: AppButton(
                  '全部部署',
                  small: true,
                  kind: ButtonKind.go,
                  onPressed: widget.onAutoPlaceAll,
                ),
                nodes: visibleUnplaced,
                snap: snap,
                conflictingNodes: conflictingNodes,
                isUnplacedSection: true,
              ),
              const SizedBox(height: 12),
            ],

            // Cluster groups
            for (final cluster in snap.clusters) ...[
              Builder(
                builder: (context) {
                  final members = [
                    for (final n in visiblePlaced)
                      if (n.clusterId == cluster.id) n,
                  ];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildSectionFold(
                      theme: theme,
                      sectionKey: cluster.id,
                      title: cluster.title,
                      subtitle: cluster.subtitle.isEmpty
                          ? 'CLUSTER'
                          : cluster.subtitle.toUpperCase(),
                      count: members.length,
                      trailing: SquareIconButton(
                        icon: Icons.tune_sharp,
                        tooltip: '编辑簇',
                        size: 18,
                        onPressed: () => widget.onEditCluster(cluster),
                      ),
                      nodes: members,
                      snap: snap,
                      conflictingNodes: conflictingNodes,
                    ),
                  );
                },
              ),
            ],

            // Ungrouped nodes
            if (ungrouped.isNotEmpty)
              _buildSectionFold(
                theme: theme,
                sectionKey: '_ungrouped',
                title: snap.clusters.isEmpty ? '全部证据节点' : '未分组节点',
                subtitle: 'UNGROUPED',
                count: ungrouped.length,
                nodes: ungrouped,
                snap: snap,
                conflictingNodes: conflictingNodes,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionFold({
    required AppThemeTokens theme,
    required String sectionKey,
    required String title,
    required String subtitle,
    required int count,
    required List<EvidenceNode> nodes,
    required EvidenceBoardSnapshot snap,
    required Set<String> conflictingNodes,
    bool highlight = false,
    bool isUnplacedSection = false,
    Widget? trailing,
  }) {
    final open = !_collapsedSections.contains(sectionKey);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        border: Border.all(color: theme.divider),
      ),
      child: FoldBlock(
        open: open,
        onTap: () => setState(() {
          if (open) {
            _collapsedSections.add(sectionKey);
          } else {
            _collapsedSections.remove(sectionKey);
          }
        }),
        head: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subtitle,
                      style: theme.label(size: 12, color: theme.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.heading(16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IndexTag('$count', current: highlight, quiet: !highlight),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
              Icon(
                open ? Icons.expand_more_sharp : Icons.chevron_right_sharp,
                size: 22,
                color: theme.textSecondary,
              ),
            ],
          ),
        ),
        body: () => nodes.isEmpty
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Text(
                  '该分组暂无匹配节点',
                  style: theme.text(13, color: theme.textSecondary),
                ),
              )
            : Column(
                children: [
                  for (final node in nodes)
                    _buildNodeRow(
                      theme: theme,
                      node: node,
                      snap: snap,
                      hasConflict: conflictingNodes.contains(node.id),
                      isUnplaced: isUnplacedSection,
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildNodeRow({
    required AppThemeTokens theme,
    required EvidenceNode node,
    required EvidenceBoardSnapshot snap,
    required bool hasConflict,
    required bool isUnplaced,
  }) {
    final edges = snap.edgesForNode(node.id);
    final preview = node.snippet.trim().isNotEmpty
        ? node.snippet.trim()
        : node.body.trim();

    return PressRow(
      onTap: () => isUnplaced
          ? widget.onPlaceNode(node)
          : widget.onLocateNode(node),
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: theme.divider)),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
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
                        quiet: node.kind != EvidenceNodeKind.conclusion,
                      ),
                      if (node.kind == EvidenceNodeKind.conclusion ||
                          node.kind == EvidenceNodeKind.hypothesis)
                        IndexTag(
                          evidenceVerdictLabel(node.verdict),
                          current: node.verdict == EvidenceVerdict.disputed ||
                              node.verdict == EvidenceVerdict.refuted,
                          quiet: node.verdict == EvidenceVerdict.unverified,
                        ),
                      if (node.hasYear)
                        Text(
                          node.yearFrom != null &&
                                  node.yearTo != null &&
                                  node.yearFrom != node.yearTo
                              ? '${node.yearFrom}–${node.yearTo} 年'
                              : '${node.effectiveYearStart} 年',
                          style: theme.field(
                            size: 12,
                            color: evidenceAccentInk(theme),
                          ),
                        ),
                      if (hasConflict)
                        const IndexTag('冲突', current: true),
                      if (edges.isNotEmpty)
                        Text(
                          '${edges.length} 关联',
                          style: theme.field(
                            size: 12,
                            color: theme.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  MarkedText(
                    node.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.heading(15),
                  ),
                  if (preview.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    MarkedText(
                      preview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.text(
                        13.5,
                        color: theme.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (node.hasSource) ...[
                    const SizedBox(height: 4),
                    Text(
                      node.lineRangeLabel.isEmpty
                          ? node.ref
                          : '${node.ref} · ${node.lineRangeLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.field(size: 12, color: theme.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SquareIconButton(
                  icon: isUnplaced
                      ? Icons.add_location_alt_sharp
                      : Icons.my_location_sharp,
                  tooltip: isUnplaced ? '部署到画布' : '在画布定位',
                  size: 18,
                  onPressed: () => isUnplaced
                      ? widget.onPlaceNode(node)
                      : widget.onLocateNode(node),
                ),
                SquareIconButton(
                  icon: Icons.edit_sharp,
                  tooltip: '编辑节点',
                  size: 18,
                  onPressed: () => widget.onEditNode(node),
                ),
                SquareIconButton(
                  icon: Icons.delete_sharp,
                  tooltip: '删除节点',
                  size: 18,
                  color: theme.danger,
                  onPressed: () => widget.onDeleteNode(node),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
