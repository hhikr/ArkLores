import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_provider.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/search_marks.dart';
import '../library/library_pages.dart' show gameLabel;
import '../library/library_widgets.dart';
import 'story_bookmarks_sheet.dart';

/// All bookmarked lines across Arknights and Endfield: searchable, filterable
/// by game, editable notes, swipe-to-delete with undo, and one-tap export to
/// My Materials.
class BookmarksPage extends ConsumerStatefulWidget {
  const BookmarksPage({super.key});

  @override
  ConsumerState<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends ConsumerState<BookmarksPage> {
  String _query = '';
  Game? _gameFilter;
  final Set<String> _removed = {};

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final allAsync = ref.watch(allBookmarksProvider);
    final all = allAsync.valueOrNull ?? const <BookmarkEntry>[];
    final active = [
      for (final b in all)
        if (!_removed.contains(b.id)) b,
    ];
    final gamesPresent = {
      for (final b in active)
        if (_gameOf(b) case final g?) g,
    };
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final b in active)
        if ((_gameFilter == null || _gameOf(b) == _gameFilter) &&
            (q.isEmpty ||
                b.title.toLowerCase().contains(q) ||
                b.speaker.toLowerCase().contains(q) ||
                b.snippet.toLowerCase().contains(q) ||
                b.note.toLowerCase().contains(q)))
          b,
    ];

    return PageScaffold(
      title: context.t.bookmarksTitle,
      scrollUnder: true,
      actions: [
        if (shown.isNotEmpty)
          SquareIconButton(
            key: const ValueKey('bookmarks-export'),
            tooltip: context.t.bookmarkExportMaterial,
            icon: Icons.note_add_sharp,
            onPressed: () => _exportToMaterials(shown),
          ),
        if (active.isNotEmpty)
          AppButton(
            context.t.bookmarkClearAll,
            key: const ValueKey('bookmarks-clear'),
            small: true,
            kind: ButtonKind.quiet,
            onPressed: () => _confirmClear(active.length),
          ),
      ],
      body: allAsync.when(
        loading: () => const LoadingView(),
        error: (_, __) => _empty(context),
        data: (_) {
          if (active.isEmpty) return _empty(context);
          final divider = rowDivider(theme);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: pagePadding(context, EdgeInsets.zero).top,
                ),
                child: Column(
                  children: [
                    FilterField(
                      key: const ValueKey('bookmarks-search'),
                      hint: context.t.bookmarkSearchHint,
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    if (gamesPresent.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                        child: SegmentedChoice<Game?>(
                          key: const ValueKey('bookmarks-game-filter'),
                          options: [
                            (null, context.t.libraryAllEntries),
                            for (final g in Game.values)
                              (g, gameLabel(context, g)),
                          ],
                          value: _gameFilter,
                          onChanged: (v) => setState(() => _gameFilter = v),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: EmptyState(text: context.t.libraryNoResults),
                        ),
                      )
                    : SearchMarks(
                        words: searchWords(_query),
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            24 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            SectionTitle(
                              title: context.t.bookmarksTitle,
                              code: 'marks',
                              trailing: Text(
                                '${shown.length}',
                                style: theme.field(),
                              ),
                            ),
                            for (final b in shown) ...[
                              divider,
                              _tile(context, theme, b),
                            ],
                            divider,
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Game? _gameOf(BookmarkEntry entry) {
    final item = LibraryRef.tryParse(entry.ref);
    return item == null ? null : gameOfId(item.id);
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(text: context.t.bookmarksEmpty),
        ),
      );

  Widget _tile(
    BuildContext context,
    AppThemeTokens theme,
    BookmarkEntry entry,
  ) {
    final item = LibraryRef.tryParse(entry.ref);
    final meta = [
      _time(entry.updatedAt),
      context.t.readingHistoryLine(entry.lineIndex + 1),
      if (entry.speaker.isNotEmpty) entry.speaker,
    ].join(' / ');
    return Dismissible(
      key: ValueKey('bookmark-${entry.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: theme.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Text(
          context.t.bookmarkRemove,
          style: theme.ui(15, weight: 700, color: theme.cardSurface),
        ),
      ),
      onDismissed: (_) => _remove(entry),
      child: PressRow(
        key: ValueKey('bookmark-tile-${entry.id}'),
        onTap: item == null || item.kind != LibraryRefKind.story
            ? null
            : () => openStoryAt(
                  context,
                  item.id,
                  entry.lineIndex,
                  entry.lineIndex,
                ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkedText(
                    entry.title,
                    style: theme.heading(16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: theme.field(size: 12, color: theme.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  MarkedText(
                    entry.snippet,
                    style: theme.text(14, color: theme.textPrimary),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (entry.hasNote)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        padding: const EdgeInsets.only(left: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: theme.trace, width: 2),
                          ),
                        ),
                        child: MarkedText(
                          entry.note,
                          style: theme.text(13, color: theme.textSecondary),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SquareIconButton(
                  key: ValueKey('bookmark-edit-${entry.id}'),
                  tooltip: entry.hasNote
                      ? context.t.bookmarkEditNote
                      : context.t.bookmarkAddNote,
                  icon: Icons.edit_note_sharp,
                  onPressed: () => _editNote(entry),
                ),
                SquareIconButton(
                  key: ValueKey('bookmark-remove-${entry.id}'),
                  tooltip: context.t.bookmarkRemove,
                  icon: Icons.delete_outline_sharp,
                  color: theme.danger,
                  onPressed: () => _remove(entry),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _editNote(BookmarkEntry entry) async {
    final result = await showBookmarkNoteDialog(
      context,
      linePreview: entry.snippet,
      speaker: entry.speaker,
      initialNote: entry.note,
    );
    if (result == null) return;
    final store = await ref.read(userDataStoreProvider.future);
    await store.updateBookmarkNote(entry.id, result);
    final item = LibraryRef.tryParse(entry.ref);
    invalidateBookmarks(ref, item?.id);
    if (mounted) {
      showToast(context, context.t.bookmarkNoteSaved);
    }
  }

  Future<void> _remove(BookmarkEntry entry) async {
    setState(() => _removed.add(entry.id));
    final store = await ref.read(userDataStoreProvider.future);
    await store.deleteBookmark(entry.id);
    final item = LibraryRef.tryParse(entry.ref);
    invalidateBookmarks(ref, item?.id);
    if (!mounted) return;
    showToast(
      context,
      context.t.bookmarkRemoved,
      action: SnackBarAction(
        label: context.t.bookmarkUndo,
        onPressed: () async {
          await store.restoreBookmark(entry);
          if (mounted) setState(() => _removed.remove(entry.id));
          invalidateBookmarks(ref, item?.id);
        },
      ),
    );
  }

  Future<void> _confirmClear(int count) async {
    final ok = await confirmAction(
      context,
      title: context.t.bookmarkClearConfirm(count),
      confirm: context.t.bookmarkClearAll,
      danger: true,
    );
    if (!ok) return;
    final store = await ref.read(userDataStoreProvider.future);
    await store.clearBookmarks();
    if (mounted) setState(() => _removed.clear());
    invalidateBookmarks(ref);
  }

  Future<void> _exportToMaterials(List<BookmarkEntry> entries) async {
    final buf = StringBuffer();
    for (final b in entries) {
      buf.writeln('## ${b.title} (#${b.lineIndex + 1})');
      if (b.speaker.isNotEmpty) {
        buf.writeln('> **${b.speaker}**：${b.snippet}');
      } else {
        buf.writeln('> ${b.snippet}');
      }
      if (b.hasNote) {
        buf.writeln();
        buf.writeln(b.note);
      }
      buf.writeln();
    }
    final titlePrefix = context.t.bookmarksTitle;
    final store = await ref.read(userDataStoreProvider.future);
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await store.saveMaterial(
      title: '$titlePrefix $date',
      body: buf.toString().trim(),
    );
    if (mounted) {
      showToast(context, context.t.bookmarkExported);
    }
  }

  String _time(DateTime at) {
    final now = DateTime.now();
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    if (at.year == now.year && at.month == now.month && at.day == now.day) {
      return '$hh:$mm';
    }
    if (at.year == now.year) return '${at.month}/${at.day} $hh:$mm';
    return '${at.year}/${at.month}/${at.day}';
  }
}
