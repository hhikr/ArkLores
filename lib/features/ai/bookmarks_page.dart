import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/gamedata/game.dart';
import '../../core/library/library_provider.dart';
import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_provider.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/search_marks.dart';
import '../evidence_board/evidence_router.dart' show openEvidenceBoardPage;
import '../library/library_pages.dart' show gameLabel, pushLibraryPage;
import '../library/library_widgets.dart';
import '../library/story_cover_tile.dart';
import 'bookmark_editor.dart';
import 'bookmark_navigation.dart';

enum _Tab { all, folders, collections }

const _size = 30;
typedef _Filter = ({
  String query,
  Game? game,
  String? folder,
  Set<String>? ids
});
typedef _Page = ({int count, int index, List<BookmarkEntry> entries});

Future<List<BookmarkEntry>> _matching(
  UserDataStore store,
  _Filter filter,
) async {
  final entries =
      await store.allBookmarks(query: filter.query, folderId: filter.folder);
  return entries.where((e) {
    if (filter.ids != null && !filter.ids!.contains(e.id)) return false;
    final item = LibraryRef.tryParse(e.ref);
    return filter.game == null ||
        (item != null && item.isOfficial && gameOfId(item.id) == filter.game);
  }).toList();
}

final _pages =
    FutureProvider.autoDispose.family<_Page, (_Filter, int)>((ref, key) async {
  ref.watch(bookmarkCountProvider);
  final store = await ref.watch(userDataStoreProvider.future);
  final (filter, page) = key;
  final filtered = filter.game != null || filter.ids != null
      ? await _matching(store, filter)
      : null;
  final count = filtered?.length ??
      await store.bookmarkCount(query: filter.query, folderId: filter.folder);
  final index = page.clamp(0, (count - 1) ~/ _size);
  final offset = index * _size;
  final entries = filtered?.skip(offset).take(_size).toList() ??
      await store.allBookmarks(
        query: filter.query,
        folderId: filter.folder,
        limit: _size,
        offset: offset,
      );
  return (count: count, index: index, entries: entries);
});

final _folders = FutureProvider.autoDispose
    .family<List<(BookmarkFolder, int)>, String>((ref, query) async {
  final store = ref.watch(userDataStoreProvider.future);
  final folders = await ref.watch(bookmarkFoldersProvider.future);
  final db = await store;
  return Future.wait(
    folders.map(
      (f) async => (f, await db.bookmarkCount(query: query, folderId: f.id)),
    ),
  );
});

class BookmarksPage extends ConsumerStatefulWidget {
  const BookmarksPage({super.key})
      : title = null,
        query = '',
        folder = null,
        ids = null;
  const BookmarksPage._group(
    this.title, {
    this.folder,
    this.ids,
    this.query = '',
  });
  final String query;
  final String? title, folder;
  final Set<String>? ids;
  @override
  ConsumerState<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends ConsumerState<BookmarksPage> {
  _Tab _tab = _Tab.all;
  late String _query = widget.query;
  late final _search = TextEditingController(text: _query);
  Game? _game;
  int _page = 0;
  final Set<String> _removed = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final t = context.t;
    final total = ref.watch(bookmarkCountProvider).valueOrNull ?? 0;
    final filter =
        (query: _query, game: _game, folder: widget.folder, ids: widget.ids);
    final page = _tab == _Tab.all ? ref.watch(_pages((filter, _page))) : null;
    return PageScaffold(
      title: widget.title ?? t.bookmarksTitle,
      scrollUnder: true,
      actions: [
        if (widget.title == null && _tab == _Tab.all && total > 0)
          PopupMenuButton<int>(
            key: const ValueKey('bookmarks-game-filter'),
            tooltip: t.libraryFilterHint,
            icon: Icon(_game == null ? Icons.filter_list : Icons.filter_alt,
                color: _game == null ? theme.textPrimary : theme.accentText,),
            onSelected: (index) => setState(() {
              _game = index < 0 ? null : Game.values[index];
              _page = 0;
            }),
            itemBuilder: (_) => [
              CheckedPopupMenuItem<int>(
                value: -1,
                checked: _game == null,
                child: Text(t.libraryAllEntries),
              ),
              for (final game in Game.values)
                CheckedPopupMenuItem<int>(
                  value: game.index,
                  checked: _game == game,
                  child: Text(gameLabel(context, game)),
                ),
            ],
          ),
        if ((page?.valueOrNull?.count ?? 0) > 0) ...[
          SquareIconButton(
            key: const ValueKey('bookmarks-to-board'),
            tooltip: t.evidenceGenerateFromBookmarks,
            icon: Icons.hub_sharp,
            onPressed: () => _generateEvidenceBoard(filter),
          ),
          SquareIconButton(
            key: const ValueKey('bookmarks-export'),
            tooltip: t.bookmarkExportMaterial,
            icon: Icons.note_add_sharp,
            onPressed: () => _exportToMaterials(filter),
          ),
        ],
        if (total > 0 && widget.title == null && _tab == _Tab.all)
          AppButton(
            t.bookmarkClearAll,
            key: const ValueKey('bookmarks-clear'),
            small: true,
            kind: ButtonKind.quiet,
            onPressed: () => _confirmClear(total),
          ),
      ],
      body: Padding(
        padding:
            EdgeInsets.only(top: pagePadding(context, EdgeInsets.zero).top),
        child: Column(
          children: [
            if (widget.title == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedChoice<_Tab>(
                  options: [
                    (_Tab.all, t.libraryAllEntries),
                    (_Tab.folders, t.bookmarkFolders),
                    (_Tab.collections, t.libraryFigureCollections),
                  ],
                  value: _tab,
                  onChanged: (v) => setState(() {
                    _tab = v;
                    _game = null;
                    _page = 0;
                  }),
                ),
              ),
            FilterField(
              key: const ValueKey('bookmarks-search'),
              controller: _search,
              hint: t.bookmarkSearchHint,
              onChanged: (v) => setState(() {
                _query = v.trim();
                _page = 0;
              }),
            ),
            Expanded(
              child: switch (_tab) {
                _Tab.all => page!.when(
                    loading: () => const LoadingView(),
                    error: _error,
                    data: (data) => _list(theme, data, total),
                  ),
                _Tab.folders => ref.watch(_folders(_query)).when(
                      loading: () => const LoadingView(),
                      error: _error,
                      data: _folderList,
                    ),
                _Tab.collections => ref.watch(allBookmarksProvider).when(
                      loading: () => const LoadingView(),
                      error: _error,
                      data: _collections,
                    ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _error(Object e, StackTrace _) => Center(
        child: EmptyState(text: context.t.bookmarksLoadFailed(e.toString())),
      );
  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(text: context.t.libraryNoResults),
        ),
      );
  Widget _list(AppThemeTokens theme, _Page page, int total) {
    if (page.count == 0) {
      return total == 0
          ? Center(child: EmptyState(text: context.t.excerptEmpty))
          : _empty();
    }
    final entries =
        page.entries.where((e) => !_removed.contains(e.id)).toList();
    final pages = (page.count + _size - 1) ~/ _size;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.t.bookmarkCount(page.count),
                  style: theme.field(),
                ),
              ),
              if (pages > 1) ...[
                IconButton(
                  key: const ValueKey('bookmarks-prev'),
                  tooltip:
                      MaterialLocalizations.of(context).previousPageTooltip,
                  onPressed: page.index == 0
                      ? null
                      : () => setState(() => _page = page.index - 1),
                  icon: const Icon(Icons.chevron_left_sharp),
                ),
                Text('${page.index + 1} / $pages', style: theme.field()),
                IconButton(
                  key: const ValueKey('bookmarks-next'),
                  tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                  onPressed: page.index + 1 == pages
                      ? null
                      : () => setState(() => _page = page.index + 1),
                  icon: const Icon(Icons.chevron_right_sharp),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: SearchMarks(
            words: searchWords(_query),
            child: ListView.separated(
              key: ValueKey((_query, _game, page.index)),
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: entries.length,
              separatorBuilder: (_, __) => rowDivider(theme),
              itemBuilder: (context, i) => _tile(context, theme, entries[i]),
            ),
          ),
        ),
      ],
    );
  }

  void _open(BookmarksPage page) => pushLibraryPage(context, (_) => page);

  Widget _folderList(List<(BookmarkFolder, int)> folders) {
    final t = context.t;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        ListTile(
          key: const ValueKey('bookmark-create-folder'),
          leading: const Icon(Icons.create_new_folder_sharp),
          title: Text(t.bookmarkNewFolder),
          onTap: () => _nameFolder(),
        ),
        for (final (folder, count) in folders)
          ListTile(
            title: Text(
              folder.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(t.bookmarkCount(count)),
            onTap: () => _open(
              BookmarksPage._group(
                folder.name,
                folder: folder.id,
                query: _query,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: t.bookmarkRenameFolder,
                  icon: const Icon(Icons.edit_sharp),
                  onPressed: () => _nameFolder(folder),
                ),
                IconButton(
                  tooltip: t.bookmarkDeleteFolder,
                  icon: const Icon(Icons.delete_outline_sharp),
                  onPressed: () => _deleteFolder(folder),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _nameFolder([BookmarkFolder? f]) async {
    final name = await promptFolderName(context, initial: f?.name ?? '');
    if (name == null || !mounted) return;
    final store = await ref.read(userDataStoreProvider.future);
    if (f == null) {
      await store.createBookmarkFolder(name);
    } else {
      await store.renameBookmarkFolder(f.id, name);
    }
    if (mounted) ref.invalidate(bookmarkFoldersProvider);
  }

  Future<void> _deleteFolder(BookmarkFolder f) async {
    final t = context.t;
    if (!await confirmAction(
          context,
          title: t.bookmarkDeleteFolderConfirm,
          confirm: t.bookmarkDeleteFolder,
          danger: true,
        ) ||
        !mounted) {
      return;
    }
    final store = await ref.read(userDataStoreProvider.future);
    await store.deleteBookmarkFolder(f.id);
    if (mounted) invalidateBookmarks(ref);
  }

  Widget _collections(List<BookmarkEntry> all) {
    final t = context.t;
    final stories = <String, Set<String>>{};
    final names = <String, String>{};
    final others = <String, Set<String>>{};
    final query = _query.toLowerCase();
    for (final b in all) {
      final item = LibraryRef.tryParse(b.ref);
      final story =
          item?.kind == LibraryRefKind.story || b.sourceKind == 'story';
      final legacy = story && b.collectionId.isEmpty && item != null
          ? ref.watch(storyPlaceProvider(item.id)).valueOrNull?.entry
          : null;
      final id = b.collectionId.isNotEmpty
          ? b.collectionId
          : legacy?.collectionId ?? '';
      final title = b.collectionTitle.isNotEmpty
          ? b.collectionTitle
          : !story || id.isEmpty
              ? t.bookmarkOtherStories
              : legacy?.collectionName ??
                  ref.watch(collectionProvider(id)).valueOrNull?.name ??
                  id;
      final label = switch (b.sourceKind) {
        'operator' => t.libraryOperatorProfile,
        'voice' => t.bookmarkVoices,
        'entry' => t.shelfCodex,
        'timeline' => t.terraTimelineTitle,
        'material' => t.libraryTabMine,
        'endfield' => t.gameEndfield,
        'collection' => t.librarySearchCollections,
        _ => t.bookmarkOther,
      };
      if (query.isNotEmpty &&
          ![b.title, b.quote, b.note, b.speaker, story ? title : label]
              .any((v) => v.toLowerCase().contains(query))) {
        continue;
      }
      if (story) {
        names.putIfAbsent(id, () => title);
        (stories[id] ??= {}).add(b.id);
      } else {
        (others[label] ??= {}).add(b.id);
      }
    }
    if (stories.isEmpty && others.isEmpty) return _empty();
    final keys = stories.keys.toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (var i = 0; i < keys.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: StoryCoverRow(
              children: [
                for (final id in keys.skip(i).take(2))
                  StoryCoverTile(
                    collectionId: id,
                    title: names[id]!,
                    count: stories[id]!.length,
                    onTap: () => _open(
                      BookmarksPage._group(names[id], ids: stories[id]),
                    ),
                  ),
              ],
            ),
          ),
        for (final group in others.entries)
          ListTile(
            title: Text(group.key),
            trailing: Text(t.bookmarkCount(group.value.length)),
            onTap: () =>
                _open(BookmarksPage._group(group.key, ids: group.value)),
          ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    AppThemeTokens theme,
    BookmarkEntry entry,
  ) {
    final meta = [
      _time(entry.createdAt),
      context.t.readingHistoryLine(entry.lineIndex + 1) + _rangeEnd(entry),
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
        onTap: () => openBookmark(context, ref, entry),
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
                      entry.quote,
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
                          child: BookmarkAnnotation(child: MarkedText(
                            entry.note,
                            style: theme.text(13, color: theme.textSecondary),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),),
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
                    onPressed: () => editExistingBookmark(
                      context,
                      ref,
                      entry,
                      annotate: true,
                    ),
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

  Future<void> _remove(BookmarkEntry entry) async {
    setState(() => _removed.add(entry.id));
    final store = await ref.read(userDataStoreProvider.future);
    await store.deleteBookmark(entry.id);
    final item = LibraryRef.tryParse(entry.ref);
    if (!mounted) return;
    invalidateBookmarks(ref, item?.id);
    showToast(
      context,
      context.t.bookmarkRemoved,
      action: SnackBarAction(
        label: context.t.bookmarkUndo,
        onPressed: () async {
          await store.restoreBookmark(entry);
          if (!mounted) return;
          setState(() => _removed.remove(entry.id));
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
    if (!ok || !mounted) return;
    final store = await ref.read(userDataStoreProvider.future);
    await store.clearBookmarks();
    if (!mounted) return;
    setState(() => _removed.clear());
    invalidateBookmarks(ref);
  }

  String _rangeEnd(BookmarkEntry b) =>
      b.endLineIndex > b.lineIndex ? '–${b.endLineIndex + 1}' : '';

  Future<void> _exportToMaterials(_Filter filter) async {
    final titlePrefix = context.t.bookmarksTitle;
    final store = await ref.read(userDataStoreProvider.future);
    final entries = await _matching(store, filter);
    if (entries.isEmpty) return;
    final buf = StringBuffer();
    for (final b in entries) {
      buf.writeln('## ${b.title} (#${b.lineIndex + 1}${_rangeEnd(b)})');
      final who = b.speaker.isEmpty ? '' : '**${b.speaker}**：';
      buf.writeln('> $who${b.quote.replaceAll("\n", "\n> ")}');
      if (b.hasNote) {
        buf.writeln();
        buf.writeln(b.note);
      }
      buf.writeln();
    }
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

  Future<void> _generateEvidenceBoard(_Filter filter) async {
    final store = await ref.read(userDataStoreProvider.future);
    final entries = await _matching(store, filter);
    if (entries.isEmpty || !mounted) return;
    final folders = await ref.read(bookmarkFoldersProvider.future);
    if (!mounted) return;
    final folderNames = {for (final f in folders) f.id: f.name};
    final baseTitle = widget.title?.trim().isNotEmpty == true
        ? widget.title!.trim()
        : context.t.bookmarksTitle;
    final snap =
        await ref.read(evidenceBoardsProvider.notifier).createFromBookmarks(
              title: baseTitle,
              bookmarks: entries,
              folderNames: folderNames,
            );
    if (!mounted) return;
    showToast(context, context.t.evidenceGeneratedFromBookmarks(entries.length));
    await openEvidenceBoardPage(context, snap.board.id);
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
