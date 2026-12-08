import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/library_labels.dart';
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/search_marks.dart';
import 'library_pages.dart';
import 'library_widgets.dart';

enum _ShelfSort { time, words, storyline }

/// The collections of one shelf; the codex shelf lists its entry types.
class ShelfPage extends ConsumerStatefulWidget {
  const ShelfPage({super.key, required this.kind});

  final String kind;

  @override
  ConsumerState<ShelfPage> createState() => _ShelfPageState();
}

class _ShelfPageState extends ConsumerState<ShelfPage> {
  String _filter = '';
  _ShelfSort _sort = _ShelfSort.time;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final label = shelfLabel(context, widget.kind);
    return LibraryScaffold(
      title: label,
      actions: [
        LibrarySearchButton(scope: shelfScope(widget.kind), label: label),
      ],
      body: isCodexShelf(widget.kind) ? _codex(theme) : _collections(theme),
    );
  }

  Widget _codex(AppThemeTokens theme) {
    final game = gameOfId(widget.kind);
    final types = ref.watch(codexTypesProvider(game));
    return types.when(
      loading: () => const LoadingView(),
      error: (_, __) => LibraryMessage(
        icon: Icons.folder_off_sharp,
        title: context.t.libraryEmpty,
      ),
      data: (list) => list.isEmpty
          ? LibraryMessage(
              icon: Icons.folder_open_sharp,
              title: context.t.libraryEmpty,
            )
          : ListView.separated(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: list.length,
              separatorBuilder: (_, __) => rowDivider(theme),
              itemBuilder: (context, i) => LibraryRow(
                key: ValueKey('codex-type-${list[i].type}'),
                title: entryTypeNameIn(list[i].type, game),
                subtitle: context.t.libraryCountEntries(list[i].count),
                subtitleLines: 1,
                leading: SizedBox(
                  width: 28,
                  child: Text(
                    (i + 1).toString().padLeft(2, '0'),
                    style: theme.field(color: theme.textMuted, size: 14),
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_sharp,
                  color: theme.textMuted,
                ),
                onTap: () => pushLibraryPage(
                  context,
                  (_) => EntryListPage(type: list[i].type, game: game),
                ),
              ),
            ),
    );
  }

  Widget _collections(AppThemeTokens theme) {
    final all = ref.watch(collectionsOfKindProvider(widget.kind));
    final storylines = widget.kind == 'sidestory'
        ? (ref.watch(sideStoryStorylinesProvider).valueOrNull ??
            const <StorylineGroup>[])
        : const <StorylineGroup>[];
    final words = ref
            .watch(collectionWordCountsProvider(gameOfId(widget.kind)))
            .valueOrNull ??
        const <String, int>{};
    return all.when(
      loading: () => const LoadingView(),
      error: (_, __) => LibraryMessage(
        icon: Icons.folder_off_sharp,
        title: context.t.libraryEmpty,
      ),
      data: (list) {
        final hasStorylines =
            widget.kind == 'sidestory' && storylines.isNotEmpty;
        final activeSort =
            (!hasStorylines && _sort == _ShelfSort.storyline)
                ? _ShelfSort.time
                : _sort;
        final canSort =
            list.where((c) => c.stories > 0).length > 1 || hasStorylines;
        final q = _filter.trim().toLowerCase();

        final sortWidget = hasStorylines
            ? SegmentedChoice<_ShelfSort>(
                key: const ValueKey('shelf-sort'),
                options: [
                  (_ShelfSort.time, context.t.librarySortTime),
                  (_ShelfSort.words, context.t.librarySortWords),
                  (_ShelfSort.storyline, context.t.librarySortStoryline),
                ],
                value: activeSort,
                onChanged: (v) => setState(() => _sort = v),
              )
            : SizedBox(
                width: 128,
                child: SegmentedChoice<_ShelfSort>(
                  key: const ValueKey('shelf-sort'),
                  options: [
                    (_ShelfSort.time, context.t.librarySortTime),
                    (_ShelfSort.words, context.t.librarySortWords),
                  ],
                  value: activeSort,
                  onChanged: (v) => setState(() => _sort = v),
                ),
              );

        return Column(
          children: [
            if (list.length > 12)
              if (hasStorylines) ...[
                FilterField(
                  hint: context.t.libraryFilterHint,
                  onChanged: (v) => setState(() => _filter = v),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: sortWidget,
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: FilterField(
                        hint: context.t.libraryFilterHint,
                        onChanged: (v) => setState(() => _filter = v),
                      ),
                    ),
                    if (canSort)
                      Padding(
                        padding: const EdgeInsets.only(right: 16, top: 4),
                        child: sortWidget,
                      ),
                  ],
                )
            else if (canSort)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: hasStorylines
                    ? sortWidget
                    : Align(
                        alignment: Alignment.centerRight,
                        child: sortWidget,
                      ),
              ),
            Expanded(
              child: activeSort == _ShelfSort.storyline
                  ? _storylineList(theme, storylines, q)
                  : _flatCollectionList(
                      theme,
                      list,
                      words,
                      q,
                      byWords: activeSort == _ShelfSort.words,
                    ),
            ),
          ],
        );
      },
    );
  }

  /// Level 1 of the SideStory Storyline view: storyline groups (arcs/regions)
  /// plus the fallback bucket for unassigned SideStory collections.
  Widget _storylineList(
    AppThemeTokens theme,
    List<StorylineGroup> storylines,
    String q,
  ) {
    final shown = q.isEmpty
        ? storylines
        : [
            for (final g in storylines)
              if (_storylineMatches(g, q)) g,
          ];
    if (shown.isEmpty) {
      return LibraryMessage(
        icon: Icons.search_off_sharp,
        title: context.t.libraryNoResults,
        action: SearchFurtherButton(
          query: _filter,
          scope: shelfScope(widget.kind),
          label: shelfLabel(context, widget.kind),
        ),
      );
    }
    return SearchMarks(
      words: searchWords(_filter),
      child: ListView.separated(
        key: const ValueKey('storyline-group-list'),
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: shown.length,
        separatorBuilder: (_, __) => rowDivider(theme),
        itemBuilder: (context, i) {
          final g = shown[i];
          final title = g.isFallback ? context.t.storylineOther : g.name;
          final primary = g.primaryCollections;
          final sample = primary.take(3).map((c) => c.name).join(' / ');
          final subtitle = [
            context.t.libraryCountCollections(primary.length),
            if (sample.isNotEmpty) sample,
          ].join(' / ');
          return LibraryRow(
            key: ValueKey('storyline-group-${g.id}'),
            leading: SizedBox(
              width: 28,
              child: Text(
                (i + 1).toString().padLeft(2, '0'),
                style: theme.field(color: theme.textMuted, size: 14),
              ),
            ),
            title: title,
            subtitle: subtitle,
            subtitleLines: 1,
            trailing: Icon(
              Icons.chevron_right_sharp,
              color: theme.textMuted,
            ),
            onTap: () => pushLibraryPage(
              context,
              (_) => StorylineDetailPage(group: g),
            ),
          );
        },
      ),
    );
  }

  bool _storylineMatches(StorylineGroup g, String q) {
    final name =
        (g.isFallback ? context.t.storylineOther : g.name).toLowerCase();
    if (name.contains(q)) return true;
    for (final n in g.nodes) {
      if (n.collection.name.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  Widget _flatCollectionList(
    AppThemeTokens theme,
    List<LibraryCollection> list,
    Map<String, int> words,
    String q, {
    required bool byWords,
  }) {
    final shown = q.isEmpty
        ? list
        : [
            for (final c in list)
              if (c.name.toLowerCase().contains(q)) c,
          ];
    if (shown.isEmpty) {
      return LibraryMessage(
        icon: Icons.search_off_sharp,
        title: context.t.libraryNoResults,
        action: SearchFurtherButton(
          query: _filter,
          scope: shelfScope(widget.kind),
          label: shelfLabel(context, widget.kind),
        ),
      );
    }
    // Release-ordered shelves get a year heading. Collections that say
    // where they are (an Endfield mission's region) are listed by that
    // place, the places in the order they first come up; the others are
    // in game order and need no heading.
    // Sorted by length, it is one list: no heading says anything then.
    final byYear = !byWords && list.any((c) => c.startTime != null);
    final byGroup = !byWords && !byYear && list.any((c) => c.group != null);
    final ordered = byWords
        ? (shown.toList()
          ..sort(
            (a, b) => (words[b.id] ?? 0).compareTo(words[a.id] ?? 0),
          ))
        : byGroup
            ? _byGroup(shown)
            : shown;
    String? headingOf(LibraryCollection c) => byYear
        ? releaseMonthOf(c.startTime)?.substring(0, 4) ?? '—'
        : byGroup
            ? c.group ?? context.t.shelfOther
            : null;
    final counts = <String, int>{};
    for (final c in ordered) {
      final h = headingOf(c);
      if (h != null) counts[h] = (counts[h] ?? 0) + 1;
    }
    final rows = <Widget>[];
    String? heading;
    for (final (i, c) in ordered.indexed) {
      final h = headingOf(c);
      if (h != null && (i == 0 || h != heading)) {
        heading = h;
        rows.add(
          GroupHeading(
            title: h,
            key: ValueKey('shelf-heading-$h'),
            count: counts[h],
          ),
        );
      }
      rows
        ..add(rowDivider(theme))
        ..add(_collectionRow(theme, c, words[c.id]));
    }
    if (rows.isNotEmpty) rows.add(rowDivider(theme));
    return SearchMarks(
      words: searchWords(_filter),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: rows,
      ),
    );
  }

  /// [list] with the collections of one group together, the groups in the
  /// order they first come up (game order inside a group); collections
  /// without a group last.
  List<LibraryCollection> _byGroup(List<LibraryCollection> list) {
    final groups = <String?, List<LibraryCollection>>{};
    for (final c in list) {
      (groups[c.group] ??= []).add(c);
    }
    return [
      for (final e in groups.entries)
        if (e.key != null) ...e.value,
      ...?groups[null],
    ];
  }

  Widget _collectionRow(
    AppThemeTokens theme,
    LibraryCollection c,
    int? words,
  ) {
    final month = releaseMonthOf(c.startTime);
    final parts = [
      if (c.stories > 0 && words != null) wordCountLabel(context, words),
      if (c.others > 0) context.t.libraryCountEntries(c.others),
      if (month != null) monthLabel(month),
    ];
    // A collection that introduces itself (a mission) says what it is about.
    final intro = c.intro;
    return LibraryRow(
      key: ValueKey('collection-${c.id}'),
      title: c.name,
      subtitle: intro ?? parts.join(' / '),
      subtitleLines: intro == null ? 1 : 2,
      trailing: Icon(Icons.chevron_right_sharp, color: theme.textMuted),
      onTap: () => openCollectionOf(context, c),
    );
  }
}
