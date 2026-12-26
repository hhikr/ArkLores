import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/materials/material_document.dart';
import '../../core/materials/material_provider.dart';
import '../../core/userdata/library_ref.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/press_feedback.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../evidence_board/evidence_router.dart';
import 'evidence_source.dart';
import 'library_widgets.dart';
import 'my_materials.dart';
import 'reading_text.dart';

void openMaterialPage(BuildContext context, Widget page) =>
    Navigator.of(context)
        .push(smoothPageRoute<void>(frosted: true, builder: (_) => page));

/// Opens paragraphs [start]–[end] (0-based) of a material cited in an
/// answer: a personal text in full at that place, an included one (its
/// rights are the author's) with only the cited paragraphs.
void openCitedMaterial(
  BuildContext context,
  String pageId,
  int start,
  int end,
) =>
    openMaterialPage(
      context,
      MaterialReaderPage(pageId: pageId, start: start, end: end),
    );

/// Opens a single cited chapter of Terra Lore (`大地巡旅`) from a Terra Timeline
/// source, scrolled directly to paragraphs [start]–[end] with highlight rail
/// and without exposing book-wide chapter navigation or a global TOC.
void openTimelineCitedMaterial(
  BuildContext context,
  String pageId,
  int start,
  int end,
) =>
    openMaterialPage(
      context,
      MaterialReaderPage(
        pageId: pageId,
        start: start,
        end: end,
        showFullChapter: true,
      ),
    );

/// An included source (not the user's own): read only through what Ask
/// cites of it.
bool _included(MaterialDocument doc) => !doc.sourceId.startsWith('personal/');

class SupplementalMaterialsView extends ConsumerStatefulWidget {
  const SupplementalMaterialsView({super.key});
  @override
  ConsumerState<SupplementalMaterialsView> createState() =>
      _SupplementalMaterialsViewState();
}

class _SupplementalMaterialsViewState
    extends ConsumerState<SupplementalMaterialsView> {
  String? _error;
  Future<void> _import() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'txt'],
        withData: true,
      );
      if (result == null) return;
      final file = result.files.single;
      final bytes = file.bytes ?? await File(file.path!).readAsBytes();
      final text = utf8.decode(bytes);
      if (!mounted) return;
      if (text.trim().isEmpty) {
        setState(() => _error = context.t.materialsImportEmpty);
        return;
      }
      openMaterialPage(
        context,
        MaterialEditorPage(
          initialBody: text,
          initialTitle: file.name.replaceFirst(
            RegExp(r'\.(md|txt)$', caseSensitive: false),
            '',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.t.materialsImportUnreadable);
      }
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      setState(() => _error = context.t.materialsPasteEmpty);
      return;
    }
    newMaterial(context, body: text);
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(materialLibraryProvider);
    final boards = ref.watch(evidenceBoardsProvider).valueOrNull ?? const [];
    final totalNodes = boards.fold<int>(0, (sum, b) => sum + b.nodeCount);
    final theme = ref.watch(themeProvider);
    final personal = library.sources.where((s) => !s.builtin).toList();
    // The tab is already named; the page opens on what it is for and the
    // two ways to bring a text in (a new one is the top bar's +).
    return ListView(
      padding: pagePadding(context, const EdgeInsets.fromLTRB(16, 12, 16, 32)),
      children: [
        PressBuilder(
          builder: (_, down) => GestureDetector(
            key: const ValueKey('materials-evidence-boards-card'),
            behavior: HitTestBehavior.opaque,
            onTap: withHaptic(() => openEvidenceBoardsPage(context)),
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: ShapeDecoration(
                color: down ? theme.bgSecondary : theme.cardSurface,
                shape: CutBorder.br(
                  8,
                  side: BorderSide(
                    color: down ? theme.trace : theme.cardBorder,
                    width: down ? 1.5 : 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    color: theme.accentPrimary,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.hub_sharp,
                      size: 22,
                      color: theme.onAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              context.t.evidenceBoardsTitle,
                              style: theme.heading(16),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              color: theme.tagBackground,
                              child: Text(
                                '${boards.length}',
                                style: theme.field(
                                  size: 12,
                                  weight: 800,
                                  color: theme.tagForeground,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          boards.isEmpty
                              ? context.t.evidenceEntryEmpty
                              : context.t.evidenceEntrySummary(
                                  boards.length,
                                  totalNodes,
                                ),
                          style: theme.text(
                            13,
                            color: theme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_sharp,
                    size: 22,
                    color: theme.textPrimary,
                  ),
                ],
              ),
            ),
          ),
        ),
        Text(
          context.t.materialsIntro,
          style: theme.text(14, color: theme.textSecondary, height: 1.6),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            AppButton(
              context.t.materialsImportFile,
              small: true,
              icon: Icons.file_open_sharp,
              onPressed: _import,
            ),
            AppButton(
              context.t.materialsPaste,
              key: const ValueKey('materials-paste'),
              small: true,
              icon: Icons.content_paste_sharp,
              onPressed: _paste,
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: NoticeBox(_error!),
          ),
        if (library.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: NoticeBox(
              library.error!,
              action: AppButton(
                context.t.materialsRetry,
                small: true,
                onPressed: () => ref
                    .read(materialLibraryProvider.notifier)
                    .refresh(resume: true),
              ),
            ),
          ),
        SectionTitle(title: context.t.materialsIncluded, code: 'included'),
        if (library.loading && library.error == null) const LoadingView(),
        for (final s in library.sources.where((s) => s.builtin))
          _row(s, library),
        SectionTitle(title: context.t.materialsPersonal, code: 'personal'),
        for (final s in personal) _row(s, library),
        if (personal.isEmpty)
          EmptyState(
            text: context.t.materialsPersonalEmpty,
            action: AppButton(
              context.t.materialsNewMaterial,
              key: const ValueKey('materials-new'),
              small: true,
              kind: ButtonKind.go,
              icon: Icons.add_sharp,
              onPressed: () => newMaterial(context),
            ),
          ),
        const SizedBox(height: 24),
        NoticeBox(
          context.t.materialsIndexNotice,
        ),
      ],
    );
  }

  /// One source: its name and facts (what it is, whether Ask reads it, how
  /// its index stands) open it; the switch beside them chooses it for Ask;
  /// the small actions under them are what else can be done with it.
  Widget _row(MaterialSource s, MaterialLibraryState library) {
    final theme = ref.watch(themeProvider),
        controller = ref.read(materialLibraryProvider.notifier);
    final status = library.status[s.id];
    final state = s.enabled
        ? switch (status?.state) {
            'ready' => context.t.materialsStateReady,
            'indexing' => context.t.materialsStateIndexing,
            'failed' => context.t.materialsStateFailed,
            _ => context.t.materialsStatePending,
          }
        : null;
    final actions = <Widget>[
      AppButton(
        context.t.materialsPolicy,
        small: true,
        kind: ButtonKind.quiet,
        onPressed: () =>
            openMaterialPage(context, MaterialPolicyPage(source: s)),
      ),
      if (!s.builtin)
        AppButton(
          context.t.materialsEdit,
          small: true,
          kind: ButtonKind.quiet,
          onPressed: () => openMaterialPage(
            context,
            MaterialEditorPage(materialId: s.id.substring('personal/'.length)),
          ),
        ),
      if (s.enabled && status?.state != 'ready' && status?.state != 'indexing')
        AppButton(
          context.t.materialsRetryIndex,
          small: true,
          onPressed: () => controller.index(s.id),
        ),
      if (status?.state == 'indexing')
        AppButton(
          context.t.materialsCancelIndex,
          small: true,
          onPressed: () => controller.cancel(s.id),
        ),
    ];
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.title.isEmpty ? context.t.materialsUntitled : s.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.heading(16),
          ),
          const SizedBox(height: 4),
          FactsRow([
            s.kind,
            s.enabled ? context.t.materialsUsed : context.t.materialsUnused,
            if (state != null) state,
          ]),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                // An included source is not opened here (its text is the
                // author's): Ask's citations show what it quotes.
                child: s.builtin
                    ? KeyedSubtree(key: ValueKey('source-${s.id}'), child: head)
                    : PressRow(
                        key: ValueKey(
                          'material-${s.id.substring('personal/'.length)}',
                        ),
                        onTap: () => openMaterialPage(
                          context,
                          MyMaterialPage(
                            id: s.id.substring('personal/'.length),
                          ),
                        ),
                        child: head,
                      ),
              ),
              SquareSwitch(
                value: s.enabled,
                onChanged: (v) => controller.select(s, v),
                semanticLabel: context.t.materialsUseSwitch(s.title),
              ),
            ],
          ),
          if (status?.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
              child: NoticeBox(status!.error!),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 4),
            child: Wrap(spacing: 2, children: actions),
          ),
        ],
      ),
    );
  }
}

class MaterialReaderPage extends ConsumerWidget {
  const MaterialReaderPage({
    super.key,
    required this.pageId,
    this.start = 0,
    this.end,
    this.showFullChapter = false,
  });
  final String pageId;
  final int start;
  final int? end;
  final bool showFullChapter;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(citedMaterialProvider(pageId));
    return LibraryScaffold(
      title: doc.valueOrNull?.title ?? context.t.materialsReaderTitle,
      scrollUnder: true,
      hides: true,
      body: doc.when(
        loading: () => const LoadingView(),
        error: (_, __) => NoticeBox(context.t.materialsReaderFailed),
        data: (d) {
          if (d == null) return NoticeBox(context.t.materialsReaderMissing);
          final target = start.clamp(0, d.blocks.length);
          final center = ValueKey('$pageId:$target');
          final theme = ref.watch(themeProvider);
          final source = EvidenceSource(
              LibraryRef.record('material/$pageId'), d.title, 'material',);
          final rows = [for (final b in d.blocks) b.text];
          Widget block(int i) {
            final b = d.blocks[i];
            final cited = end != null && i >= start && i <= end!;
            // The gap between paragraphs is inside the marked box, so the
            // rail of a cited run is one unbroken line.
            return EvidenceRow(
              index: i,
              child: Padding(
                key: ValueKey('material-P$i'),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    cited ? 10 - traceRailWidth : 10,
                    20,
                    10,
                    20,
                  ),
                  decoration: BoxDecoration(
                    border: cited
                        ? Border(
                            left: BorderSide(
                              color: theme.trace,
                              width: traceRailWidth,
                            ),
                          )
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'P${i + 1} / ${b.kind}${b.author.isEmpty ? '' : ' / ${b.author}'}',
                        style: theme.field(),
                      ),
                      const SizedBox(height: 8),
                      MarkdownBody(
                        data: b.text,
                        selectable: false,
                        styleSheet: MarkdownStyleSheet(
                          p: readingStyle(theme),
                          h1: theme.heading(26),
                          h2: theme.heading(22),
                          h3: theme.heading(19),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          // An included text is not shown whole from Ask citations: only the
          // cited paragraphs, unless explicitly opened as a single timeline
          // source chapter ([showFullChapter]).
          if (_included(d) && !showFullChapter) {
            final last = math.min(end ?? start, d.blocks.length - 1);
            return source.wrap(
              rows,
              ListView(
                padding: pagePadding(
                  context,
                  const EdgeInsets.fromLTRB(0, 16, 0, 24),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 0, 26, 4),
                    child: Text(
                      context.t.materialsCitedOnly,
                      style: theme.text(13.5, color: theme.textSecondary),
                    ),
                  ),
                  for (var i = target; i <= last; i++) block(i),
                ],
              ),
            );
          }
          // The paragraph asked for starts just under the top bar, not
          // behind it.
          return source.wrap(
            rows,
            LayoutBuilder(
              builder: (context, box) => CustomScrollView(
                center: center,
                anchor: box.maxHeight <= 0
                    ? 0
                    : (pagePadding(context, EdgeInsets.zero).top /
                            box.maxHeight)
                        .clamp(0.0, 0.5),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.only(
                      top: pagePadding(context, EdgeInsets.zero).top,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => block(target - i - 1),
                        childCount: target,
                      ),
                    ),
                  ),
                  SliverList(
                    key: center,
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => block(target + i),
                      childCount: d.blocks.length - target,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: pagePadding(context, EdgeInsets.zero).bottom + 24,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class MaterialPolicyPage extends ConsumerStatefulWidget {
  const MaterialPolicyPage({super.key, required this.source});
  final MaterialSource source;
  @override
  ConsumerState<MaterialPolicyPage> createState() => _MaterialPolicyPageState();
}

class _MaterialPolicyPageState extends ConsumerState<MaterialPolicyPage> {
  late final _kind = TextEditingController(text: widget.source.kind);
  late final _policy = TextEditingController(text: widget.source.policy);
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _kind.dispose();
    _policy.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final data = await rootBundle.load('assets/materials/terra.json.gz');
      final package = jsonDecode(
        utf8.decode(
          gzip.decode(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          ),
        ),
      ) as Map<String, dynamic>;
      final s = MaterialSource.fromJson(
        Map<String, dynamic>.from(package['source'] as Map),
      );
      _kind.text = s.kind;
      _policy.text = s.policy;
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.t.materialsPolicyPresetFailed);
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(materialLibraryProvider.notifier)
          .policy(widget.source, _kind.text, _policy.text);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = context.t.materialsSaveFailed;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => LibraryScaffold(
        title: context.t.materialsPolicy,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AppButton(
              context.t.materialsSave,
              small: true,
              kind: ButtonKind.go,
              busy: _saving,
              onPressed: _saving ? null : _save,
            ),
          ),
        ],
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text(
              widget.source.title,
              style: ref.watch(themeProvider).heading(22),
            ),
            const SizedBox(height: 6),
            // What the notes are for: a plain sentence, not a warning.
            Text(
              context.t.materialsPolicyHint,
              style: ref.watch(themeProvider).text(
                    14,
                    color: ref.watch(themeProvider).textSecondary,
                    height: 1.6,
                  ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              NoticeBox(_error!),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _kind,
              decoration:
                  InputDecoration(labelText: context.t.materialsPolicyKind),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _policy,
              minLines: 9,
              maxLines: null,
              decoration: InputDecoration(
                labelText: context.t.materialsPolicyText,
              ),
            ),
            if (widget.source.builtin)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    context.t.materialsPolicyRestore,
                    small: true,
                    icon: Icons.restart_alt_sharp,
                    onPressed: _restore,
                  ),
                ),
              ),
          ],
        ),
      );
}
