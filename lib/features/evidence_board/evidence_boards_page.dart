/// Evidence Boards Hub Page: lists all boards with real tabular metrics
/// (nodes / edges / conflicts / unplaced), search filter, 4 generic starter
/// templates, `.arkboard.json` import (paste or file_picker), rename,
/// duplicate, export, and delete (`confirmAction(danger: true)`).
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_importers.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/search_marks.dart';
import 'evidence_board_page.dart';
import 'evidence_editors.dart';
import 'evidence_l10n.dart';
import 'evidence_painters.dart';
import 'evidence_router.dart';

/// Hub listing all saved Evidence Boards with instant template creation and
/// `.arkboard.json` package import.
class EvidenceBoardsPage extends ConsumerStatefulWidget {
  const EvidenceBoardsPage({
    super.key,
    this.onOpenSource,
    this.onAskAi,
    this.onSaveMarkdownToMaterials,
    this.playbackOverlayBuilder,
  });

  final EvidenceOpenSourceCallback? onOpenSource;
  final EvidenceAskAiCallback? onAskAi;
  final EvidenceSaveMarkdownCallback? onSaveMarkdownToMaterials;
  final EvidencePlaybackOverlayBuilder? playbackOverlayBuilder;

  @override
  ConsumerState<EvidenceBoardsPage> createState() => _EvidenceBoardsPageState();
}

class _EvidenceBoardsPageState extends ConsumerState<EvidenceBoardsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openBoard(String boardId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EvidenceBoardPage(
          boardId: boardId,
          onOpenSource: widget.onOpenSource,
          onAskAi: widget.onAskAi,
          onSaveMarkdownToMaterials: widget.onSaveMarkdownToMaterials,
          playbackOverlayBuilder: widget.playbackOverlayBuilder,
        ),
      ),
    );
  }

  Future<void> _createBoardDialog({String initialTemplate = 'blank'}) async {
    final created = await showAppSheet<
        ({String title, String subtitle, String template})>(
      context,
      (_) => _CreateBoardSheet(initialTemplate: initialTemplate),
    );
    if (created == null || !mounted) return;

    final snapshot = await ref.read(evidenceBoardsProvider.notifier).createBoard(
          title: created.title,
          subtitle: created.subtitle,
          templateKey: created.template,
        );
    if (!mounted) return;
    _openBoard(snapshot.board.id);
  }

  Future<void> _importArkboardSheet() async {
    final importedJson = await showAppSheet<String>(
      context,
      (_) => const _ImportArkboardSheet(),
    );
    if (importedJson == null || !mounted) return;
    try {
      final snap = await ref
          .read(evidenceBoardsProvider.notifier)
          .importFromArkboardJson(importedJson);
      if (!mounted) return;
      showToast(context, '已导入证据板「${snap.board.title}」');
      _openBoard(snap.board.id);
    } on FormatException catch (e) {
      if (mounted) {
        showToast(context, '导入失败：${e.message}');
      }
    }
  }

  Future<void> _renameBoard(EvidenceBoardSummary summary) async {
    final res = await showAppDialog<({String title, String subtitle})>(
      context,
      (_) => _RenameBoardDialog(
        initialTitle: summary.board.title,
        initialSubtitle: summary.board.subtitle,
      ),
    );
    if (res != null && mounted) {
      await ref.read(evidenceBoardsProvider.notifier).renameBoard(
            summary.board.id,
            title: res.title,
            subtitle: res.subtitle,
          );
    }
  }

  Future<void> _openBoardMenu(EvidenceBoardSummary summary) async {
    await showAppSheet<void>(
      context,
      (ctx) => SheetFrame(
        title: summary.board.title,
        code: 'BOARD ACTIONS',
        children: [
          ActionRow(
            label: evidenceL10n(context).evidenceBoardRename,
            icon: Icons.edit_sharp,
            onTap: () {
              Navigator.of(ctx).pop();
              _renameBoard(summary);
            },
          ),
          ActionRow(
            label: evidenceL10n(context).evidenceBoardDuplicate,
            icon: Icons.content_copy_sharp,
            onTap: () async {
              Navigator.of(ctx).pop();
              final copy = await ref
                  .read(evidenceBoardsProvider.notifier)
                  .duplicateBoard(summary.board.id);
              if (copy != null && mounted) {
                showToast(
                  context,
                  '${evidenceL10n(context).evidenceBoardDuplicate}: ${copy.board.title}',
                );
              }
            },
          ),
          ActionRow(
            label: evidenceL10n(context).evidenceBoardExport,
            icon: Icons.ios_share_sharp,
            onTap: () async {
              Navigator.of(ctx).pop();
              final state = await ref.read(
                evidenceBoardControllerProvider(summary.board.id).future,
              );
              if (!mounted) return;
              await showEvidenceShareSheet(
                context,
                snapshot: state.snapshot,
                onSaveMarkdownToMaterials: widget.onSaveMarkdownToMaterials ??
                    (ctx2, snap, md) =>
                        saveEvidenceMarkdownToMaterials(ctx2, ref, snap, md),
              );
            },
          ),
          ActionRow(
            label: evidenceL10n(context).evidenceBoardDelete,
            icon: Icons.delete_sharp,
            danger: true,
            onTap: () async {
              Navigator.of(ctx).pop();
              final t = evidenceL10n(context);
              final ok = await confirmAction(
                context,
                title: t.evidenceBoardDeleteConfirm(summary.board.title),
                confirm: t.evidenceBoardDelete,
                danger: true,
              );
              if (ok && mounted) {
                await ref
                    .read(evidenceBoardsProvider.notifier)
                    .deleteBoard(summary.board.id);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final t = evidenceL10n(context);
    final asyncBoards = ref.watch(evidenceBoardsProvider);

    return PageScaffold(
      title: t.evidenceBoardsTitle,
      code: 'EVIDENCE BOARDS',
      actions: [
        SquareIconButton(
          key: const ValueKey('hub-import-btn'),
          icon: Icons.file_upload_sharp,
          tooltip: t.evidenceBoardImport,
          onPressed: _importArkboardSheet,
        ),
        SquareIconButton(
          key: const ValueKey('hub-create-btn'),
          icon: Icons.add_sharp,
          tooltip: t.evidenceBoardCreate,
          filled: true,
          onPressed: () => _createBoardDialog(),
        ),
      ],
      body: asyncBoards.when(
        loading: () => LoadingView(label: t.evidenceBoardLoading),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: NoticeBox('${t.evidenceBoardLoadFailed}: $err'),
        ),
        data: (boards) {
          final q = _query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? boards
              : [
                  for (final b in boards)
                    if (b.board.title.toLowerCase().contains(q) ||
                        b.board.subtitle.toLowerCase().contains(q))
                      b,
                ];

          final totalNodes =
              boards.fold<int>(0, (sum, b) => sum + b.nodeCount);
          final totalConflicts =
              boards.fold<int>(0, (sum, b) => sum + b.conflictCount);
          final totalUnplaced =
              boards.fold<int>(0, (sum, b) => sum + b.unplacedCount);

          return SearchMarks(
            words: searchWords(_query),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                // Real tabular overview strip
                InkPanel(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Figure(
                          '${boards.length}',
                          t.evidenceBoardMetricBoards,
                        ),
                      ),
                      Expanded(
                        child: Figure(
                          '$totalNodes',
                          t.evidenceBoardMetricNodes,
                        ),
                      ),
                      Expanded(
                        child: Figure(
                          '$totalUnplaced',
                          t.evidenceBoardMetricUnplaced,
                          alert: totalUnplaced > 0,
                        ),
                      ),
                      Expanded(
                        child: Figure(
                          '$totalConflicts',
                          t.evidenceBoardMetricConflicts,
                          alert: totalConflicts > 0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Search filter box
                Container(
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    border: Border.all(color: theme.cardBorder),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_sharp,
                        size: 18,
                        color: theme.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('hub-search-input'),
                          controller: _searchCtrl,
                          style: theme.text(14, color: theme.textPrimary),
                          decoration: InputDecoration(
                            hintText: t.evidenceBoardsSearchHint,
                            hintStyle: theme.text(13, color: theme.textMuted),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        SquareIconButton(
                          icon: Icons.close_sharp,
                          tooltip: t.evidenceCancel,
                          size: 18,
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (boards.isEmpty) ...[
                  EmptyState(
                    title: t.evidenceBoardsTitle,
                    text: t.evidenceBoardsEmpty,
                    action: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        AppButton(
                          t.evidenceBoardCreate,
                          kind: ButtonKind.go,
                          icon: Icons.add_sharp,
                          onPressed: () => _createBoardDialog(),
                        ),
                        AppButton(
                          t.evidenceBoardImport,
                          icon: Icons.file_upload_sharp,
                          onPressed: _importArkboardSheet,
                        ),
                      ],
                    ),
                  ),
                  SectionTitle(
                    title: t.evidenceBoardTemplates,
                    code: 'STARTER TEMPLATES',
                    size: 17,
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                  ),
                  for (final tpl in evidenceStarterTemplates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _buildTemplateCard(theme, tpl),
                    ),
                ] else if (filtered.isEmpty) ...[
                  EmptyState(
                    title: t.evidenceBoardsTitle,
                    text: t.evidenceBoardsSearchHint,
                  ),
                ] else ...[
                  for (final summary in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildBoardCard(theme, summary),
                    ),
                  SectionTitle(
                    title: t.evidenceBoardTemplates,
                    code: 'QUICK TEMPLATES',
                    size: 16,
                    padding: const EdgeInsets.only(top: 14, bottom: 8),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final tpl in evidenceStarterTemplates)
                        AppButton(
                          localizedTemplateCopy(context, tpl.key).title,
                          small: true,
                          icon: Icons.add_sharp,
                          onPressed: () =>
                              _createBoardDialog(initialTemplate: tpl.key),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTemplateCard(
    AppThemeTokens theme,
    EvidenceStarterTemplateInfo tpl,
  ) {
    final copy = localizedTemplateCopy(context, tpl.key);
    return GestureDetector(
      key: ValueKey('hub-template-${tpl.key}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _createBoardDialog(initialTemplate: tpl.key),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: theme.cardSurface,
          shape: CutBorder.br(8, side: BorderSide(color: theme.cardBorder)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          child: Row(
            children: [
              Container(width: 4, height: 36, color: theme.accentPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tpl.subtitle,
                      style: theme.label(size: 12, color: theme.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(copy.title, style: theme.heading(15)),
                    const SizedBox(height: 2),
                    Text(
                      copy.description,
                      style: theme.text(
                        13,
                        color: theme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_sharp,
                size: 20,
                color: theme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoardCard(AppThemeTokens theme, EvidenceBoardSummary summary) {
    final board = summary.board;
    final updated = board.updatedAt;
    final timeStr =
        '${updated.year}-${updated.month.toString().padLeft(2, '0')}-${updated.day.toString().padLeft(2, '0')}';

    return GestureDetector(
      key: ValueKey('hub-board-${board.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openBoard(board.id),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: theme.cardSurface,
          shape: CutBorder.br(
            10,
            side: BorderSide(color: theme.cardBorder, width: 1.1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dark concreteStudio industrial header strip
            Container(
              color: evidenceNameplateBg(theme),
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
              child: Row(
                children: [
                  Container(width: 4, height: 18, color: theme.accentPrimary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      board.subtitle.trim().isEmpty
                          ? 'EVIDENCE BOARD'
                          : board.subtitle.trim().toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 12,
                        weight: 700,
                        width: 125,
                        color: evidenceNameplateFg(theme).withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  Text(
                    timeStr,
                    style: theme.field(
                      size: 12,
                      color: evidenceNameplateFg(theme).withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MarkedText(
                          board.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.heading(16),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              evidenceL10n(context)
                                  .evidenceBoardNodeCount(summary.nodeCount),
                              style: theme.field(
                                size: 12.5,
                                weight: 600,
                                color: theme.textPrimary,
                              ),
                            ),
                            Text(
                              evidenceL10n(context)
                                  .evidenceBoardEdgeCount(summary.edgeCount),
                              style: theme.field(
                                size: 12.5,
                                color: theme.textSecondary,
                              ),
                            ),
                            if (summary.unplacedCount > 0)
                              IndexTag(
                                evidenceL10n(context).evidenceBoardUnplacedCount(
                                  summary.unplacedCount,
                                ),
                                current: true,
                              ),
                            if (summary.conflictCount > 0)
                              IndexTag(
                                evidenceL10n(context).evidenceBoardConflictCount(
                                  summary.conflictCount,
                                ),
                                current: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SquareIconButton(
                    icon: Icons.more_vert_sharp,
                    tooltip: evidenceL10n(context).evidenceMore,
                    onPressed: () => _openBoardMenu(summary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateBoardSheet extends ConsumerStatefulWidget {
  const _CreateBoardSheet({required this.initialTemplate});

  final String initialTemplate;

  @override
  ConsumerState<_CreateBoardSheet> createState() => _CreateBoardSheetState();
}

class _CreateBoardSheetState extends ConsumerState<_CreateBoardSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _subCtrl = TextEditingController();
  late String _selectedTemplate = widget.initialTemplate;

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
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: PlainSheet(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SectionTitle(
                  title: '新建证据板',
                  code: 'CREATE EVIDENCE BOARD',
                  size: 19,
                  padding: EdgeInsets.only(bottom: 10),
                ),
                Text('证据板标题', style: theme.label(size: 12)),
                const SizedBox(height: 4),
                TextField(
                  key: const ValueKey('create-board-title-input'),
                  controller: _titleCtrl,
                  autofocus: true,
                  style: theme.text(14, color: theme.textPrimary),
                  decoration: InputDecoration(
                    hintText: '例如：主线时间线核验 / 角色档案交叉对照',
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
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: theme.trace, width: 1.8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text('英文铭牌副标（可选）', style: theme.label(size: 12)),
                const SizedBox(height: 4),
                TextField(
                  controller: _subCtrl,
                  style: theme.text(14, color: theme.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'LORE CASE FILE',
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
                  ),
                ),
                const SizedBox(height: 12),
                Text('选择通用起步骨架（无剧透）', style: theme.label(size: 12)),
                const SizedBox(height: 6),
                for (final tpl in evidenceStarterTemplates)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: GestureDetector(
                      key: ValueKey('template-option-${tpl.key}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selectedTemplate = tpl.key),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: _selectedTemplate == tpl.key
                              ? theme.bgSecondary
                              : theme.cardSurface,
                          shape: CutBorder.br(
                            8,
                            side: BorderSide(
                              color: _selectedTemplate == tpl.key
                                  ? theme.trace
                                  : theme.divider,
                              width: _selectedTemplate == tpl.key ? 1.8 : 1.0,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 32,
                                color: _selectedTemplate == tpl.key
                                    ? theme.accentPrimary
                                    : theme.divider,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tpl.title, style: theme.heading(14.5)),
                                    const SizedBox(height: 2),
                                    Text(
                                      tpl.description,
                                      style: theme.text(
                                        12.5,
                                        color: theme.textSecondary,
                                        height: 1.35,
                                      ),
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
                const SizedBox(height: 10),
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
                        '创建并进入',
                        key: const ValueKey('create-board-confirm'),
                        kind: ButtonKind.go,
                        onPressed: () {
                          final t = _titleCtrl.text.trim().isEmpty
                              ? evidenceStarterTemplates
                                  .firstWhere(
                                    (e) => e.key == _selectedTemplate,
                                    orElse: () =>
                                        evidenceStarterTemplates.first,
                                  )
                                  .title
                              : _titleCtrl.text.trim();
                          Navigator.of(context).pop(
                            (
                              title: t,
                              subtitle: _subCtrl.text.trim(),
                              template: _selectedTemplate,
                            ),
                          );
                        },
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

class _ImportArkboardSheet extends ConsumerStatefulWidget {
  const _ImportArkboardSheet();

  @override
  ConsumerState<_ImportArkboardSheet> createState() =>
      _ImportArkboardSheetState();
}

class _ImportArkboardSheetState extends ConsumerState<_ImportArkboardSheet> {
  final TextEditingController _jsonCtrl = TextEditingController();
  String? _errorMsg;

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: PlainSheet(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SectionTitle(
                  title: '导入 .arkboard.json',
                  code: 'IMPORT BOARD PACKAGE',
                  size: 19,
                  padding: EdgeInsets.only(bottom: 10),
                ),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        '从文件选取',
                        small: true,
                        icon: Icons.folder_open_sharp,
                        onPressed: () async {
                          try {
                            final res = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['json', 'arkboard'],
                              withData: true,
                            );
                            if (res == null || res.files.isEmpty) return;
                            final file = res.files.single;
                            final bytes = file.bytes ??
                                await File(file.path!).readAsBytes();
                            if (!mounted) return;
                            _jsonCtrl.text = utf8.decode(bytes);
                            setState(() => _errorMsg = null);
                          } catch (_) {
                            if (mounted) {
                              setState(() => _errorMsg = '无法读取所选文件，请检查编码格式。');
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        '粘贴剪贴板',
                        small: true,
                        icon: Icons.content_paste_sharp,
                        onPressed: () async {
                          final data =
                              await Clipboard.getData(Clipboard.kTextPlain);
                          if (!mounted) return;
                          final text = data?.text?.trim() ?? '';
                          if (text.isEmpty) {
                            setState(() => _errorMsg = '剪贴板为空。');
                            return;
                          }
                          _jsonCtrl.text = text;
                          setState(() => _errorMsg = null);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('import-arkboard-input'),
                  controller: _jsonCtrl,
                  minLines: 4,
                  maxLines: 7,
                  style: theme.field(size: 12, color: theme.textPrimary),
                  decoration: InputDecoration(
                    hintText: '粘贴 .arkboard.json 内容…',
                    hintStyle: theme.text(13, color: theme.textMuted),
                    filled: true,
                    fillColor: theme.bgPrimary,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: theme.cardBorder),
                    ),
                  ),
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 8),
                  NoticeBox(_errorMsg!),
                ],
                const SizedBox(height: 12),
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
                        '导入并打开',
                        key: const ValueKey('import-arkboard-confirm'),
                        kind: ButtonKind.go,
                        onPressed: () {
                          final raw = _jsonCtrl.text.trim();
                          if (raw.isEmpty) {
                            setState(() => _errorMsg = '请先粘贴或选取 JSON 文件。');
                            return;
                          }
                          Navigator.of(context).pop(raw);
                        },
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

class _RenameBoardDialog extends ConsumerStatefulWidget {
  const _RenameBoardDialog({
    required this.initialTitle,
    required this.initialSubtitle,
  });

  final String initialTitle;
  final String initialSubtitle;

  @override
  ConsumerState<_RenameBoardDialog> createState() => _RenameBoardDialogState();
}

class _RenameBoardDialogState extends ConsumerState<_RenameBoardDialog> {
  late final TextEditingController _titleCtrl =
      TextEditingController(text: widget.initialTitle);
  late final TextEditingController _subCtrl =
      TextEditingController(text: widget.initialSubtitle);

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return AppDialog(
      title: '重命名证据板',
      code: 'RENAME BOARD',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            style: theme.text(14, color: theme.textPrimary),
            decoration: InputDecoration(
              hintText: '标题',
              filled: true,
              fillColor: theme.bgPrimary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.zero,
                borderSide: BorderSide(color: theme.cardBorder),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _subCtrl,
            style: theme.text(14, color: theme.textPrimary),
            decoration: InputDecoration(
              hintText: '英文副标',
              filled: true,
              fillColor: theme.bgPrimary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.zero,
                borderSide: BorderSide(color: theme.cardBorder),
              ),
            ),
          ),
        ],
      ),
      actions: [
        AppButton(
          '取消',
          small: true,
          kind: ButtonKind.quiet,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          '保存',
          small: true,
          kind: ButtonKind.go,
          onPressed: () => Navigator.of(context).pop(
            (title: _titleCtrl.text.trim(), subtitle: _subCtrl.text.trim()),
          ),
        ),
      ],
    );
  }
}
