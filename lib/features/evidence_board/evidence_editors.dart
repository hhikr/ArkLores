/// Adaptive Inspector, Quick-Create / Edit Sheets, Unplaced Evidence Tray
/// ("待布证匣"), Hex Tidy Picker, and Markdown / `.arkboard.json` Export Sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_consistency.dart';
import '../../core/evidence_board/evidence_share.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../library/hex_graph/hex_geometry.dart';
import '../library/reading_text.dart' show readingStyle;
import 'evidence_l10n.dart';
import 'evidence_node_card.dart';
import 'evidence_painters.dart';

/// Adaptive Node Inspector content shared between Landscape's 42%
/// [RightInspectorDrawerShell] and Portrait's 2-detent [showAppSheet].
class EvidenceInspectorPanel extends ConsumerWidget {
  const EvidenceInspectorPanel({
    super.key,
    required this.node,
    required this.boardState,
    required this.onClose,
    required this.onEdit,
    required this.onStartLink,
    required this.onToggleSpotlight,
    required this.onDelete,
    required this.onUnplace,
    required this.onTransformVerdict,
    required this.onJumpToNode,
    required this.onAdoptCanonLead,
    this.onOpenSource,
    this.onAskAi,
    this.scrollController,
  });

  final EvidenceNode node;
  final EvidenceBoardState boardState;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onStartLink;
  final VoidCallback onToggleSpotlight;
  final VoidCallback onDelete;
  final VoidCallback onUnplace;
  final ValueChanged<EvidenceVerdict> onTransformVerdict;
  final ValueChanged<EvidenceNode> onJumpToNode;
  final ValueChanged<EvidenceCanonLead> onAdoptCanonLead;
  final VoidCallback? onOpenSource;
  final VoidCallback? onAskAi;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final snap = boardState.snapshot;
    final cluster =
        node.clusterId == null ? null : snap.clusterById(node.clusterId!);
    final edges = snap.edgesForNode(node.id);
    final isSpotlight = boardState.spotlightNodeId == node.id;

    // Prioritize Canon Radar leads directly matching this node; fall back to
    // top board leads so the radar remains helpful on every card.
    final directLeads = [
      for (final lead in boardState.canonLeads)
        if (lead.matchedNodeIds.contains(node.id)) lead,
    ];
    final shownLeads = directLeads.isNotEmpty
        ? directLeads.take(5).toList()
        : boardState.canonLeads.take(3).toList();

    final nodeContradictions = [
      for (final c in boardState.contradictions)
        if (c.fromNodeId == node.id || c.toNodeId == node.id) c,
    ];

    return ColoredBox(
      color: theme.cardSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header bar with industrial title + close button
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: theme.divider)),
            ),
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
                          IndexTag(evidenceNodeKindLabel(node.kind)),
                          if (node.kind == EvidenceNodeKind.conclusion ||
                              node.kind == EvidenceNodeKind.hypothesis)
                            IndexTag(
                              evidenceVerdictLabel(node.verdict),
                              current: node.verdict == EvidenceVerdict.disputed ||
                                  node.verdict == EvidenceVerdict.refuted,
                              quiet: node.verdict == EvidenceVerdict.unverified,
                            ),
                          if (cluster != null)
                            IndexTag(cluster.title, quiet: true),
                          if (node.isParallel)
                            const IndexTag('平行世界', current: true),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        node.title,
                        style: theme.heading(18),
                      ),
                      if (node.subtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          node.subtitle.trim().toUpperCase(),
                          style: theme.label(
                            size: 12,
                            color: theme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SquareIconButton(
                  icon: Icons.close_sharp,
                  tooltip: '关闭详情',
                  onPressed: onClose,
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                // Quick action strip
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    AppButton(
                      '连线',
                      small: true,
                      kind: ButtonKind.go,
                      icon: Icons.timeline_sharp,
                      onPressed: onStartLink,
                    ),
                    AppButton(
                      '编辑',
                      small: true,
                      icon: Icons.edit_sharp,
                      onPressed: onEdit,
                    ),
                    AppButton(
                      isSpotlight ? '取消聚光' : '聚光链路',
                      small: true,
                      icon: Icons.center_focus_strong_sharp,
                      onPressed: onToggleSpotlight,
                    ),
                    if (node.hasSource && onOpenSource != null)
                      AppButton(
                        '回原文',
                        small: true,
                        icon: Icons.menu_book_sharp,
                        onPressed: onOpenSource,
                      ),
                    if (onAskAi != null)
                      AppButton(
                        '问 AI',
                        small: true,
                        icon: Icons.psychology_sharp,
                        onPressed: onAskAi,
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Metadata facts row
                FactsRow([
                  if (node.speaker.trim().isNotEmpty) '说话人：${node.speaker}',
                  if (node.hasYear)
                    node.yearFrom != null &&
                            node.yearTo != null &&
                            node.yearFrom != node.yearTo
                        ? '${node.yearFrom}–${node.yearTo} 年'
                        : '${node.effectiveYearStart} 年',
                  '格位 (${node.hexQ}, ${node.hexR})',
                  '${snap.supportingCountFor(node.id)} 佐证 / ${snap.contradictingCountFor(node.id)} 冲突',
                ]),

                // Source provenance block
                if (node.hasSource) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.bgSecondary,
                      border: Border.all(color: theme.divider),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.link_sharp,
                          size: 16,
                          color: evidenceAccentInk(theme),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            node.lineRangeLabel.isEmpty
                                ? node.ref
                                : '${node.ref} · ${node.lineRangeLabel}',
                            style: theme.field(
                              size: 12,
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Full quote excerpt
                if (node.snippet.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('原文摘录', style: theme.label(size: 12)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: theme.bgPrimary,
                      border: Border(
                        left: BorderSide(color: theme.trace, width: 3),
                        top: BorderSide(color: theme.divider),
                        right: BorderSide(color: theme.divider),
                        bottom: BorderSide(color: theme.divider),
                      ),
                    ),
                    child: Text(
                      node.snippet.trim(),
                      style: readingStyle(theme, size: 14.5),
                    ),
                  ),
                ],

                // Reasoning note / body
                if (node.body.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('考据批注 / 论断', style: theme.label(size: 12)),
                  const SizedBox(height: 6),
                  Text(
                    node.body.trim(),
                    style: theme.text(14, height: 1.6),
                  ),
                ],

                // Quick verdict switch for hypothesis / conclusion
                if (node.kind == EvidenceNodeKind.hypothesis ||
                    node.kind == EvidenceNodeKind.conclusion) ...[
                  const SizedBox(height: 16),
                  Text('判定状态（可原位揭晓 / 证伪）', style: theme.label(size: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      for (final v in EvidenceVerdict.values)
                        FilterBlock(
                          label: evidenceVerdictLabel(v),
                          selected: node.verdict == v,
                          onTap: () => onTransformVerdict(v),
                        ),
                    ],
                  ),
                ],

                // Contradictions touching this node
                if (nodeContradictions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  for (final w in nodeContradictions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: NoticeBox(
                        '${w.detail}\n${w.disclaimer}',
                        title: w.summary,
                      ),
                    ),
                ],

                // Connected edges list
                if (edges.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    '关联链路（${edges.length}）',
                    style: theme.label(size: 12),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.divider),
                    ),
                    child: Column(
                      children: [
                        for (final edge in edges)
                          Builder(
                            builder: (context) {
                              final isOut = edge.fromNodeId == node.id;
                              final otherId =
                                  isOut ? edge.toNodeId : edge.fromNodeId;
                              final other = snap.nodeById(otherId);
                              if (other == null) return const SizedBox.shrink();
                              return PressRow(
                                onTap: () => onJumpToNode(other),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: theme.divider),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      IndexTag(
                                        '${isOut ? '→' : '←'} ${evidenceEdgeKindLabel(edge.kind)}',
                                        current: edge.kind ==
                                            EvidenceEdgeKind.contradicts,
                                        quiet: edge.kind !=
                                            EvidenceEdgeKind.contradicts,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          other.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.ui(14, weight: 600),
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_sharp,
                                        size: 18,
                                        color: theme.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],

                // Live Offline Canon Radar related-bookmark leads
                if (shownLeads.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.bgSecondary,
                      border: Border.all(color: theme.cardBorder),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IndexTag(
                              '发现 ${boardState.canonLeads.length} 条相关线索',
                              current: true,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'OFFLINE CANON RADAR',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.label(
                                  size: 12,
                                  color: theme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final lead in shownLeads)
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              border: Border.all(color: theme.divider),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lead.bookmark.title.isEmpty
                                      ? lead.bookmark.ref
                                      : lead.bookmark.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.heading(13.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  lead.reason,
                                  style: theme.field(
                                    size: 12,
                                    color: evidenceAccentInk(theme),
                                  ),
                                ),
                                if (lead.bookmark.quote.trim().isNotEmpty ||
                                    lead.bookmark.snippet.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    lead.bookmark.quote.trim().isNotEmpty
                                        ? lead.bookmark.quote.trim()
                                        : lead.bookmark.snippet.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.text(
                                      12.5,
                                      color: theme.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: AppButton(
                                    '收入待布证匣',
                                    small: true,
                                    icon: Icons.inbox_sharp,
                                    onPressed: () => onAdoptCanonLead(lead),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                // Footer secondary & destructive controls
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (node.isPlaced)
                      Expanded(
                        child: AppButton(
                          '收回待布证匣',
                          small: true,
                          icon: Icons.move_to_inbox_sharp,
                          onPressed: onUnplace,
                        ),
                      ),
                    if (node.isPlaced) const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        '删除节点',
                        small: true,
                        kind: ButtonKind.danger,
                        icon: Icons.delete_sharp,
                        onPressed: onDelete,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a Portrait 2-detent draggable inspector sheet (`44%` peek / `88%` full)
/// so the top canvas stays visible while inspecting quotes.
Future<void> showEvidenceNodeInspectorSheet(
  BuildContext context, {
  required EvidenceNode node,
  required EvidenceBoardState boardState,
  required VoidCallback onEdit,
  required VoidCallback onStartLink,
  required VoidCallback onToggleSpotlight,
  required VoidCallback onDelete,
  required VoidCallback onUnplace,
  required ValueChanged<EvidenceVerdict> onTransformVerdict,
  required ValueChanged<EvidenceNode> onJumpToNode,
  required ValueChanged<EvidenceCanonLead> onAdoptCanonLead,
  VoidCallback? onOpenSource,
  VoidCallback? onAskAi,
}) {
  return showAppSheet<void>(
    context,
    (sheetCtx) => DraggableScrollableSheet(
      initialChildSize: 0.48,
      minChildSize: 0.34,
      maxChildSize: 0.88,
      expand: false,
      builder: (context, scrollController) => Consumer(
        builder: (context, ref, _) {
          final theme = ref.watch(themeProvider);
          return DecoratedBox(
            decoration: ShapeDecoration(
              color: theme.cardSurface,
              shape: const CutBorder(topLeft: 24),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 18,
                  child: Hatch(
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        color: theme.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: EvidenceInspectorPanel(
                    node: node,
                    boardState: boardState,
                    scrollController: scrollController,
                    onClose: () => Navigator.of(sheetCtx).pop(),
                    onEdit: () {
                      Navigator.of(sheetCtx).pop();
                      onEdit();
                    },
                    onStartLink: () {
                      Navigator.of(sheetCtx).pop();
                      onStartLink();
                    },
                    onToggleSpotlight: () {
                      Navigator.of(sheetCtx).pop();
                      onToggleSpotlight();
                    },
                    onDelete: () {
                      Navigator.of(sheetCtx).pop();
                      onDelete();
                    },
                    onUnplace: () {
                      Navigator.of(sheetCtx).pop();
                      onUnplace();
                    },
                    onTransformVerdict: (v) {
                      Navigator.of(sheetCtx).pop();
                      onTransformVerdict(v);
                    },
                    onJumpToNode: (target) {
                      Navigator.of(sheetCtx).pop();
                      onJumpToNode(target);
                    },
                    onAdoptCanonLead: onAdoptCanonLead,
                    onOpenSource: onOpenSource == null
                        ? null
                        : () {
                            Navigator.of(sheetCtx).pop();
                            onOpenSource();
                          },
                    onAskAi: onAskAi == null
                        ? null
                        : () {
                            Navigator.of(sheetCtx).pop();
                            onAskAi();
                          },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Quick-Create or Edit sheet for one [EvidenceNode]. Returns the edited/new
/// [EvidenceNode] or `null` if cancelled.
Future<EvidenceNode?> showEvidenceNodeEditorSheet(
  BuildContext context, {
  required String boardId,
  required List<EvidenceCluster> clusters,
  EvidenceNode? existing,
  HexCoord initialHex = const HexCoord(0, 0),
  bool defaultPlaced = true,
  String? sheetTitle,
}) {
  return showAppSheet<EvidenceNode>(
    context,
    (ctx) => _EvidenceNodeEditorSheet(
      boardId: boardId,
      clusters: clusters,
      existing: existing,
      initialHex: initialHex,
      defaultPlaced: defaultPlaced,
      sheetTitle: sheetTitle,
    ),
  );
}

class _EvidenceNodeEditorSheet extends ConsumerStatefulWidget {
  const _EvidenceNodeEditorSheet({
    required this.boardId,
    required this.clusters,
    this.existing,
    required this.initialHex,
    required this.defaultPlaced,
    this.sheetTitle,
  });

  final String boardId;
  final List<EvidenceCluster> clusters;
  final EvidenceNode? existing;
  final HexCoord initialHex;
  final bool defaultPlaced;
  final String? sheetTitle;

  @override
  ConsumerState<_EvidenceNodeEditorSheet> createState() =>
      _EvidenceNodeEditorSheetState();
}

class _EvidenceNodeEditorSheetState
    extends ConsumerState<_EvidenceNodeEditorSheet> {
  late EvidenceNodeKind _kind =
      widget.existing?.kind ?? EvidenceNodeKind.quote;
  late EvidenceVerdict _verdict =
      widget.existing?.verdict ?? EvidenceVerdict.verified;
  late String? _clusterId = widget.existing?.clusterId;
  late bool _isParallel = widget.existing?.isParallel ?? false;
  late bool _isPlaced = widget.existing?.isPlaced ?? widget.defaultPlaced;
  late int _requiredClues = widget.existing?.requiredClues ?? 2;

  late final _titleCtrl =
      TextEditingController(text: widget.existing?.title ?? '');
  late final _subtitleCtrl =
      TextEditingController(text: widget.existing?.subtitle ?? '');
  late final _speakerCtrl =
      TextEditingController(text: widget.existing?.speaker ?? '');
  late final _snippetCtrl =
      TextEditingController(text: widget.existing?.snippet ?? '');
  late final _bodyCtrl =
      TextEditingController(text: widget.existing?.body ?? '');
  late final _refCtrl =
      TextEditingController(text: widget.existing?.ref ?? '');
  late final _yearFromCtrl = TextEditingController(
    text: widget.existing?.yearFrom?.toString() ?? '',
  );
  late final _yearToCtrl = TextEditingController(
    text: widget.existing?.yearTo?.toString() ?? '',
  );

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _speakerCtrl.dispose();
    _snippetCtrl.dispose();
    _bodyCtrl.dispose();
    _refCtrl.dispose();
    _yearFromCtrl.dispose();
    _yearToCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final yFrom = int.tryParse(_yearFromCtrl.text.trim());
    final yTo = int.tryParse(_yearToCtrl.text.trim());
    final now = DateTime.now();

    final base = widget.existing ??
        EvidenceNode(
          id: generateEvidenceId('en'),
          boardId: widget.boardId,
          kind: _kind,
          title: title,
          hexQ: widget.initialHex.q,
          hexR: widget.initialHex.r,
          isPlaced: _isPlaced,
          createdAt: now,
        );

    final result = base.copyWith(
      kind: _kind,
      clusterId: _clusterId,
      title: title,
      subtitle: _subtitleCtrl.text.trim(),
      speaker: _speakerCtrl.text.trim(),
      snippet: _snippetCtrl.text.trim(),
      body: _bodyCtrl.text.trim(),
      ref: _refCtrl.text.trim(),
      yearFrom: yFrom,
      yearTo: yTo,
      isParallel: _isParallel,
      verdict: _kind == EvidenceNodeKind.hypothesis &&
              widget.existing == null
          ? EvidenceVerdict.unverified
          : _verdict,
      isPlaced: _isPlaced,
      requiredClues: _kind == EvidenceNodeKind.hypothesis ? _requiredClues : 0,
      updatedAt: now,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: PlainSheet(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SectionTitle(
                  title: widget.sheetTitle ??
                      (widget.existing == null ? '新建证据节点' : '编辑证据节点'),
                  code: widget.existing == null
                      ? 'HEX (${widget.initialHex.q}, ${widget.initialHex.r})'
                      : 'NODE EDITOR',
                  size: 19,
                  padding: const EdgeInsets.only(bottom: 10),
                ),

                // Kind picker
                Text('节点类型', style: theme.label(size: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 0,
                  children: [
                    for (final k in EvidenceNodeKind.values)
                      FilterBlock(
                        label: evidenceNodeKindLabel(k),
                        selected: _kind == k,
                        onTap: () => setState(() => _kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                _editorField(
                  theme,
                  controller: _titleCtrl,
                  label: '标题（必填）',
                  hint: '例如：关键台词 / 人物条目 / 核心假说',
                  autofocus: widget.existing == null,
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _editorField(
                        theme,
                        controller: _subtitleCtrl,
                        label: '副标 / 代号',
                        hint: 'SOURCE / CODE',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _editorField(
                        theme,
                        controller: _speakerCtrl,
                        label: '说话人 / 关联角色',
                        hint: '可选',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (_kind == EvidenceNodeKind.quote ||
                    _snippetCtrl.text.isNotEmpty) ...[
                  _editorField(
                    theme,
                    controller: _snippetCtrl,
                    label: '原文摘录片段',
                    hint: '粘贴剧情台词或档案原句',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 10),
                ],

                _editorField(
                  theme,
                  controller: _bodyCtrl,
                  label: '考据批注 / 推论正文',
                  hint: '记录推理依据、疑点或结论说明',
                  maxLines: 3,
                ),
                const SizedBox(height: 10),

                _editorField(
                  theme,
                  controller: _refCtrl,
                  label: '出处引用（story: / record: / material: / wiki:）',
                  hint: '填写出处后对应佐证边将自动升级为实线',
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _editorField(
                        theme,
                        controller: _yearFromCtrl,
                        label: '起始泰拉年',
                        hint: '如 1096',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _editorField(
                        theme,
                        controller: _yearToCtrl,
                        label: '结束泰拉年',
                        hint: '可选',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Parallel worldline toggle
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '标记为平行世界 / 异世界线事件',
                        style: theme.ui(14, weight: 600),
                      ),
                    ),
                    SquareSwitch(
                      value: _isParallel,
                      semanticLabel: '平行世界事件',
                      onChanged: (v) => setState(() => _isParallel = v),
                    ),
                  ],
                ),

                // Place immediately vs Unplaced Tray
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '直接落格到画布（关闭则先收入待布证匣）',
                        style: theme.ui(14, weight: 600),
                      ),
                    ),
                    SquareSwitch(
                      value: _isPlaced,
                      semanticLabel: '直接落格到画布',
                      onChanged: (v) => setState(() => _isPlaced = v),
                    ),
                  ],
                ),

                if (_kind == EvidenceNodeKind.hypothesis) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('所需补证槽位数', style: theme.label(size: 12)),
                      const Spacer(),
                      for (final count in const [1, 2, 3, 4])
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: FilterBlock(
                            label: '$count',
                            selected: _requiredClues == count,
                            onTap: () => setState(() => _requiredClues = count),
                          ),
                        ),
                    ],
                  ),
                ],

                if (_kind == EvidenceNodeKind.conclusion ||
                    _kind == EvidenceNodeKind.hypothesis) ...[
                  const SizedBox(height: 8),
                  Text('判定状态', style: theme.label(size: 12)),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final v in EvidenceVerdict.values)
                        FilterBlock(
                          label: evidenceVerdictLabel(v),
                          selected: _verdict == v,
                          onTap: () => setState(() => _verdict = v),
                        ),
                    ],
                  ),
                ],

                if (widget.clusters.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('所属六边形簇', style: theme.label(size: 12)),
                  Wrap(
                    spacing: 6,
                    children: [
                      FilterBlock(
                        label: '未分组',
                        selected: _clusterId == null,
                        onTap: () => setState(() => _clusterId = null),
                      ),
                      for (final c in widget.clusters)
                        FilterBlock(
                          label: c.title,
                          selected: _clusterId == c.id,
                          onTap: () => setState(() => _clusterId = c.id),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        '取消',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        widget.existing == null ? '添加到证据板' : '保存修改',
                        key: const ValueKey('node-editor-submit'),
                        kind: ButtonKind.go,
                        onPressed: _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Edge editor sheet returning the updated [EvidenceEdge], or `null` on cancel.
Future<EvidenceEdge?> showEvidenceEdgeEditorSheet(
  BuildContext context, {
  required EvidenceEdge edge,
  required String fromTitle,
  required String toTitle,
  required VoidCallback onFlip,
  required VoidCallback onDelete,
}) {
  return showAppSheet<EvidenceEdge>(
    context,
    (ctx) => _EvidenceEdgeEditorSheet(
      edge: edge,
      fromTitle: fromTitle,
      toTitle: toTitle,
      onFlip: onFlip,
      onDelete: onDelete,
    ),
  );
}

class _EvidenceEdgeEditorSheet extends ConsumerStatefulWidget {
  const _EvidenceEdgeEditorSheet({
    required this.edge,
    required this.fromTitle,
    required this.toTitle,
    required this.onFlip,
    required this.onDelete,
  });

  final EvidenceEdge edge;
  final String fromTitle;
  final String toTitle;
  final VoidCallback onFlip;
  final VoidCallback onDelete;

  @override
  ConsumerState<_EvidenceEdgeEditorSheet> createState() =>
      _EvidenceEdgeEditorSheetState();
}

class _EvidenceEdgeEditorSheetState
    extends ConsumerState<_EvidenceEdgeEditorSheet> {
  late EvidenceEdgeKind _kind = widget.edge.kind;
  late bool _grounded = widget.edge.isGrounded;
  late final _labelCtrl = TextEditingController(text: widget.edge.label);

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SheetFrame(
        title: '编辑关系连线',
        code: 'AXIAL EDGE',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${widget.fromTitle}  →  ${widget.toTitle}',
                  style: theme.ui(14, weight: 700),
                ),
                const SizedBox(height: 10),
                Text('关系类型', style: theme.label(size: 12)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final k in EvidenceEdgeKind.values)
                      FilterBlock(
                        label: evidenceEdgeKindLabel(k),
                        selected: _kind == k,
                        onTap: () => setState(() => _kind = k),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _editorField(
                  theme,
                  controller: _labelCtrl,
                  label: '中点标签（如 +2 年 / 疑似同一人）',
                  hint: '留空使用默认语义标记',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '已有实证出处（实线渲染）',
                        style: theme.ui(14, weight: 600),
                      ),
                    ),
                    SquareSwitch(
                      value: _grounded,
                      semanticLabel: '已有实证出处',
                      onChanged: (v) => setState(() => _grounded = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    AppButton(
                      '反转方向',
                      small: true,
                      icon: Icons.swap_horiz_sharp,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onFlip();
                      },
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      '删除',
                      small: true,
                      kind: ButtonKind.danger,
                      icon: Icons.delete_sharp,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onDelete();
                      },
                    ),
                    const Spacer(),
                    AppButton(
                      '保存',
                      small: true,
                      kind: ButtonKind.go,
                      onPressed: () => Navigator.of(context).pop(
                        widget.edge.copyWith(
                          kind: _kind,
                          label: _labelCtrl.text.trim(),
                          isGrounded: _grounded,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Create or edit a hex territory [EvidenceCluster].
Future<({String title, String subtitle, int patternIndex, bool delete})?>
    showEvidenceClusterEditorSheet(
  BuildContext context, {
  EvidenceCluster? existing,
}) {
  return showAppSheet<
      ({String title, String subtitle, int patternIndex, bool delete})>(
    context,
    (ctx) => _ClusterEditorSheet(existing: existing),
  );
}

class _ClusterEditorSheet extends ConsumerStatefulWidget {
  const _ClusterEditorSheet({this.existing});

  final EvidenceCluster? existing;

  @override
  ConsumerState<_ClusterEditorSheet> createState() =>
      _ClusterEditorSheetState();
}

class _ClusterEditorSheetState extends ConsumerState<_ClusterEditorSheet> {
  late final _titleCtrl =
      TextEditingController(text: widget.existing?.title ?? '');
  late final _subCtrl =
      TextEditingController(text: widget.existing?.subtitle ?? '');
  late int _pattern = widget.existing?.patternIndex ?? 0;

  static const _patternLabels = ['实线蓝图', '双细线框', '稀疏点阵', '密点斜纹'];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SheetFrame(
        title: widget.existing == null ? '新建六边形专题簇' : '编辑专题簇',
        code: 'HEX CLUSTER',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _editorField(
                  theme,
                  controller: _titleCtrl,
                  label: '簇名称（阵营 / 专题）',
                  hint: '例如：主线脉络 / 关键档案组',
                  autofocus: widget.existing == null,
                ),
                const SizedBox(height: 10),
                _editorField(
                  theme,
                  controller: _subCtrl,
                  label: '英文铭牌副标',
                  hint: 'SECTOR / FACTION',
                ),
                const SizedBox(height: 10),
                Text('结构纹样（纸墨编码）', style: theme.label(size: 12)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var i = 0; i < 4; i++)
                      FilterBlock(
                        label: _patternLabels[i],
                        selected: _pattern == i,
                        onTap: () => setState(() => _pattern = i),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (widget.existing != null) ...[
                      AppButton(
                        '解散簇',
                        small: true,
                        kind: ButtonKind.danger,
                        onPressed: () => Navigator.of(context).pop(
                          (
                            title: _titleCtrl.text.trim(),
                            subtitle: _subCtrl.text.trim(),
                            patternIndex: _pattern,
                            delete: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Spacer(),
                    AppButton(
                      '取消',
                      small: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      '确定',
                      small: true,
                      kind: ButtonKind.go,
                      onPressed: () {
                        final title = _titleCtrl.text.trim();
                        if (title.isEmpty) return;
                        Navigator.of(context).pop(
                          (
                            title: title,
                            subtitle: _subCtrl.text.trim(),
                            patternIndex: _pattern,
                            delete: false,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Unplaced Evidence Tray ("待布证匣") sheet: 1-tap auto-deploy all or tap
/// individual captured clues to deploy onto the next free hex.
Future<void> showUnplacedTraySheet(
  BuildContext context, {
  required List<EvidenceNode> unplacedNodes,
  required VoidCallback onAutoPlaceAll,
  required ValueChanged<EvidenceNode> onPlaceSingle,
  required VoidCallback onAddNewToTray,
}) {
  return showAppSheet<void>(
    context,
    (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
      ),
      child: SheetFrame(
        title: '待布证匣（${unplacedNodes.length}）',
        code: 'UNPLACED EVIDENCE TRAY',
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    '全部部署到画布',
                    key: const ValueKey('tray-auto-place-all'),
                    kind: ButtonKind.go,
                    icon: Icons.grid_view_sharp,
                    onPressed: unplacedNodes.isEmpty
                        ? null
                        : () {
                            Navigator.of(ctx).pop();
                            onAutoPlaceAll();
                          },
                  ),
                ),
                const SizedBox(width: 8),
                AppButton(
                  '新采证',
                  icon: Icons.add_sharp,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onAddNewToTray();
                  },
                ),
              ],
            ),
          ),
          if (unplacedNodes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: EmptyState(
                title: '待布证匣为空',
                text: '在阅读器或年表钉选的新证据会先暂存在这里，随时一键部署到六边形格位。',
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: unplacedNodes.length,
                itemBuilder: (_, i) {
                  final node = unplacedNodes[i];
                  return ActionRow(
                    label: node.title,
                    description: node.snippet.trim().isNotEmpty
                        ? node.snippet.trim()
                        : node.body.trim(),
                    meta: evidenceNodeKindLabel(node.kind),
                    icon: Icons.add_location_alt_sharp,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      onPlaceSingle(node);
                    },
                  );
                },
              ),
            ),
        ],
      ),
    ),
  );
}

/// Hex Tidy (`整理网格`) preset picker sheet.
Future<HexTidyPreset?> showHexTidySheet(BuildContext context) {
  return showAppSheet<HexTidyPreset>(
    context,
    (ctx) => SheetFrame(
      title: '整理六边形网格',
      code: 'HEX TIDY AUTO-LAYOUT',
      children: [
        ActionRow(
          key: const ValueKey('tidy-causal-flow'),
          label: '因果流（左 → 右）',
          description: '按拓扑因果层次从左到右排列：前提在左，推论与结论在右。',
          icon: Icons.account_tree_sharp,
          onTap: () => Navigator.of(ctx).pop(HexTidyPreset.causalFlow),
        ),
        ActionRow(
          key: const ValueKey('tidy-chronological'),
          label: '泰拉编年（按年分列）',
          description: '按标注的泰拉年份纵向分列，未标注年份节点归入右侧暂存列。',
          icon: Icons.schedule_sharp,
          onTap: () => Navigator.of(ctx).pop(HexTidyPreset.chronological),
        ),
        ActionRow(
          key: const ValueKey('tidy-cluster-islands'),
          label: '阵营 / 专题簇岛',
          description: '将各个六边形簇整理为紧凑的蜂窝岛屿并保留清晰通道。',
          icon: Icons.workspaces_sharp,
          onTap: () => Navigator.of(ctx).pop(HexTidyPreset.clusterIslands),
        ),
      ],
    ),
  );
}

/// Export & Copyright-Safe Share Sheet (Markdown + `.arkboard.json` + optional
/// "保存到我的资料" callback wired by M3).
Future<void> showEvidenceShareSheet(
  BuildContext context, {
  required EvidenceBoardSnapshot snapshot,
  Future<void> Function(
    BuildContext context,
    EvidenceBoardSnapshot snapshot,
    String markdown,
  )? onSaveMarkdownToMaterials,
}) {
  return showAppSheet<void>(
    context,
    (ctx) => Consumer(
      builder: (sheetContext, ref, _) {
        final theme = ref.watch(themeProvider);
        return SheetFrame(
          title: '导出与分享证据板',
          code: 'EXPORT & SHARE',
          children: [
            ActionRow(
              label: '复制结构化 Markdown',
              description: '含簇分节、原文引文块、关系链路与完整出处索引。',
              icon: Icons.description_sharp,
              onTap: () async {
                final md = exportBoardToMarkdown(snapshot);
                await Clipboard.setData(ClipboardData(text: md));
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (context.mounted) {
                  showToast(context, '已复制结构化 Markdown 到剪贴板');
                }
              },
            ),
            if (onSaveMarkdownToMaterials != null)
              ActionRow(
                key: const ValueKey('share-save-to-materials'),
                label: evidenceL10n(sheetContext).evidenceSaveToMaterials,
                description: '沉淀为个人考据文档，可开启向量检索参与后续 AI 问答。',
                icon: Icons.library_books_sharp,
                onTap: () async {
                  final md = exportBoardToMarkdown(snapshot);
                  Navigator.of(ctx).pop();
                  if (context.mounted) {
                    await onSaveMarkdownToMaterials(context, snapshot, md);
                  }
                },
              ),
            ActionRow(
              label: '复制轻量分享包（.arkboard.json）',
              description: '仅含拓扑坐标、规范 ID 与短摘录，不含任何图片二进制或预置全文。',
              icon: Icons.code_sharp,
              onTap: () async {
                final jsonText = exportBoardToArkboardJson(snapshot);
                await Clipboard.setData(ClipboardData(text: jsonText));
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                if (context.mounted) {
                  showToast(context, '已复制 .arkboard.json 到剪贴板');
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(
                '版权边界说明：.arkboard.json 仅交换结构化拓扑与规范资源 ID，接收方导入后将结合本地知识库与剧情美术包实时还原。',
                style: theme.text(12, color: theme.textSecondary, height: 1.45),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Board settings / title management sheet.
Future<void> showBoardManageSheet(
  BuildContext context, {
  required EvidenceBoardSnapshot snapshot,
  required Future<void> Function(
    String title,
    String subtitle,
    EvidenceFlowStrategy autoFlow,
  ) onSaveMeta,
  required VoidCallback onAddCluster,
  required VoidCallback onOpenExport,
  required VoidCallback onToggleMinimap,
  required bool showMinimap,
}) {
  return showAppSheet<void>(
    context,
    (ctx) => _BoardManageSheet(
      snapshot: snapshot,
      onSaveMeta: onSaveMeta,
      onAddCluster: onAddCluster,
      onOpenExport: onOpenExport,
      onToggleMinimap: onToggleMinimap,
      showMinimap: showMinimap,
    ),
  );
}

class _BoardManageSheet extends ConsumerStatefulWidget {
  const _BoardManageSheet({
    required this.snapshot,
    required this.onSaveMeta,
    required this.onAddCluster,
    required this.onOpenExport,
    required this.onToggleMinimap,
    required this.showMinimap,
  });

  final EvidenceBoardSnapshot snapshot;
  final Future<void> Function(
    String title,
    String subtitle,
    EvidenceFlowStrategy autoFlow,
  ) onSaveMeta;
  final VoidCallback onAddCluster;
  final VoidCallback onOpenExport;
  final VoidCallback onToggleMinimap;
  final bool showMinimap;

  @override
  ConsumerState<_BoardManageSheet> createState() => _BoardManageSheetState();
}

class _BoardManageSheetState extends ConsumerState<_BoardManageSheet> {
  late final _titleCtrl =
      TextEditingController(text: widget.snapshot.board.title);
  late final _subCtrl =
      TextEditingController(text: widget.snapshot.board.subtitle);
  late EvidenceFlowStrategy _flow = widget.snapshot.board.autoFlow;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SheetFrame(
        title: '证据板设置',
        code: 'BOARD CONFIG',
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _editorField(
                  theme,
                  controller: _titleCtrl,
                  label: '证据板标题',
                  hint: '输入标题',
                ),
                const SizedBox(height: 10),
                _editorField(
                  theme,
                  controller: _subCtrl,
                  label: '英文副标',
                  hint: 'EVIDENCE BOARD',
                ),
                const SizedBox(height: 10),
                Text('默认推演分镜策略', style: theme.label(size: 12)),
                const SizedBox(height: 6),
                SegmentedChoice<EvidenceFlowStrategy>(
                  options: const [
                    (EvidenceFlowStrategy.topo, '因果拓扑'),
                    (EvidenceFlowStrategy.timeline, '泰拉时间'),
                    (EvidenceFlowStrategy.created, '创建顺序'),
                  ],
                  value: _flow,
                  onChanged: (v) => setState(() => _flow = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        '保存设置',
                        kind: ButtonKind.go,
                        onPressed: () async {
                          await widget.onSaveMeta(
                            _titleCtrl.text.trim(),
                            _subCtrl.text.trim(),
                            _flow,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          ActionRow(
            label: '新建六边形专题簇',
            icon: Icons.workspaces_sharp,
            onTap: () {
              Navigator.of(context).pop();
              widget.onAddCluster();
            },
          ),
          ActionRow(
            label: widget.showMinimap ? '隐藏左下角战术缩略图' : '显示左下角战术缩略图',
            icon: Icons.map_sharp,
            onTap: () {
              Navigator.of(context).pop();
              widget.onToggleMinimap();
            },
          ),
          ActionRow(
            label: '导出与分享（Markdown / .arkboard.json）',
            icon: Icons.ios_share_sharp,
            onTap: () {
              Navigator.of(context).pop();
              widget.onOpenExport();
            },
          ),
        ],
      ),
    );
  }
}

Widget _editorField(
  AppThemeTokens theme, {
  required TextEditingController controller,
  required String label,
  required String hint,
  int maxLines = 1,
  bool autofocus = false,
  TextInputType? keyboardType,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: theme.label(size: 12, color: theme.textSecondary)),
      const SizedBox(height: 4),
      TextField(
        controller: controller,
        autofocus: autofocus,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: theme.text(14, color: theme.textPrimary, height: 1.4),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: theme.text(13, color: theme.textMuted),
          filled: true,
          fillColor: theme.bgPrimary,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: theme.cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: theme.cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: theme.trace, width: 1.8),
          ),
        ),
      ),
    ],
  );
}
