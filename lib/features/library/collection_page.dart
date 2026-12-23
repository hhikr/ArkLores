import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/build/story_naming.dart' show openingStoryKind;
import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/collection_story_art.dart';
import '../../core/library/library_labels.dart';
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../core/library/placeholders.dart';
import '../../core/userdata/library_ref.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/industrial_ui.dart';
import '../../shared/widgets/page_frame.dart';
import 'collection_art_page.dart';
import 'evidence_source.dart';
import 'library_pages.dart';
import 'library_widgets.dart';
import 'story_archives_page.dart';
import 'terra_timeline_page.dart';

// ─── One collection ───────────────────────────────────────────────

/// The longest list of one kind a collection page shows in place (longer
/// ones open their own page, with a filter).
const int inlineListLimit = 12;

/// The entries of one type of a collection, listed in place under an
/// optional [heading] (several kinds on the page).
class _InlineEntries extends ConsumerWidget {
  const _InlineEntries({
    super.key,
    required this.type,
    required this.collectionId,
    this.heading,
  });

  final String type;
  final String collectionId;
  final String? heading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final list = ref
            .watch(
              entriesOfTypeProvider(
                (
                  type: type,
                  collectionId: collectionId,
                  query: '',
                  groups: groupsKey(null),
                  game: gameOfId(collectionId),
                ),
              ),
            )
            .valueOrNull ??
        const <LibraryEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading != null) GroupHeading(title: heading!),
        for (final e in list) ...[
          EntryRow(entry: e, onTap: () => openEntry(context, e)),
          rowDivider(theme),
        ],
      ],
    );
  }
}

/// A story set, activity, operator record set or roguelike topic: its
/// stories in reading order and the other texts that belong to it.
class CollectionPage extends ConsumerWidget {
  const CollectionPage({super.key, required this.collectionId});

  final String collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final collection = ref.watch(collectionProvider(collectionId));
    final stories = ref.watch(collectionStoriesProvider(collectionId));
    final types = ref.watch(collectionTypesProvider(collectionId));
    final art =
        ref.watch(collectionStoryArtProvider(collectionId)).valueOrNull ?? [];
    final cgs = art.where((a) => a.shot.kind == 'cg').length;
    final scenes = art.where((a) => a.shot.kind == 'scene').length;
    final nickname = ref.watch(nicknameProvider);
    // Special rules are named by what the game calls each kind.
    final ruleKinds = [
      for (final g in ref
              .watch(
                entryGroupsProvider(
                  (
                    type: 'roguelike_buff',
                    collectionId: collectionId,
                    game: gameOfId(collectionId),
                  ),
                ),
              )
              .valueOrNull ??
          const <({String? group, int count})>[])
        if (g.group != null) g.group!,
    ];
    final progress = ref.watch(readingProgressProvider).valueOrNull ?? const {};
    final c = collection.valueOrNull;

    final storyList = stories.valueOrNull ?? const <LibraryEntry>[];
    final intro = ref.watch(collectionIntroProvider(collectionId)).valueOrNull;
    final inline =
        ref.watch(collectionInlineProvider(collectionId)).valueOrNull ??
            const <LibraryEntry>[];
    // A topic whose endings and squads carry their own stories lists them
    // first; the stories left over and the kinds of texts follow, without
    // headings of their own.
    final ownParts = inline.isNotEmpty;
    final typeList = [
      for (final t in types.valueOrNull ?? const <({String type, int count})>[])
        if (!inlineEntryTypes.contains(t.type)) t,
    ]..sort((a, b) {
        final byRank = typeRank(a.type).compareTo(typeRank(b.type));
        return byRank != 0 ? byRank : b.count.compareTo(a.count);
      });
    // Roguelike and sandbox stories come in tens, under a heading each
    // (ending, squad, character …): one folding section per heading.
    // The story that plays on first entering a topic has a place of its own,
    // before the endings; the stories left over (tutorials, challenge
    // stories of older topics) follow the endings and squads, each kind
    // under its own folding heading.
    final opening = ownParts
        ? [
            for (final s in storyList)
              if (s.group == openingStoryKind) s,
          ]
        : const <LibraryEntry>[];
    final restStories = ownParts
        ? [
            for (final s in storyList)
              if (s.group != openingStoryKind) s,
          ]
        : storyList;
    final sections =
        _storySections(c, restStories, other: context.t.shelfOther);
    final totalWords = ref
        .watch(collectionWordCountsProvider(gameOfId(collectionId)))
        .valueOrNull?[collectionId];
    final isArknights = gameOfId(collectionId) == Game.arknights;
    final storylines = isArknights
        ? (ref.watch(allStorylinesProvider).valueOrNull ??
            const <StorylineGroup>[])
        : const <StorylineGroup>[];
    final primaryStoryline = storylines
        .where(
          (g) => g.nodes.any(
            (n) => n.isPrimary && n.collection.id == collectionId,
          ),
        )
        .firstOrNull;
    final timelineIds = isArknights
        ? (ref
                .watch(timelineEventsForCollectionProvider(collectionId))
                .valueOrNull ??
            const <String>[])
        : const <String>[];
    final read = storyList
        .where(
          (s) =>
              progress[LibraryRef.story(s.rawId ?? '').toString()]
                  ?.hasCompleted ??
              false,
        )
        .length;

    return LibraryScaffold(
      title: c?.name ?? '',
      scrollUnder: true,
      actions: [
        LibrarySearchButton(
          scope: listScope(collectionId: collectionId),
          label: c?.name,
        ),
      ],
      body: collection.isLoading && c == null
          ? const LoadingView()
          : c == null
              ? LibraryMessage(
                  icon: Icons.folder_off_sharp,
                  title: context.t.libraryEmpty,
                )
              : ListView(
                  padding: pagePadding(
                    context,
                    const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
                      child: _headerCard(context, theme, c, read, totalWords),
                    ),
                    if (primaryStoryline != null || timelineIds.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (primaryStoryline != null)
                              AppButton(
                                '在曲谱中查看',
                                key:
                                    const ValueKey('collection-storyline-link'),
                                kind: ButtonKind.quiet,
                                small: true,
                                icon: Icons.hub_sharp,
                                onPressed: () => pushLibraryPage(
                                  context,
                                  (_) => StoryMovementsPage(
                                    initialStorylineId: primaryStoryline.id,
                                    focusCollectionId: collectionId,
                                  ),
                                ),
                              ),
                            if (timelineIds.isNotEmpty)
                              AppButton(
                                '年表事件（${timelineIds.length} 条）',
                                key: const ValueKey('collection-timeline-link'),
                                kind: ButtonKind.quiet,
                                small: true,
                                icon: Icons.timeline_sharp,
                                onPressed: () => pushLibraryPage(
                                  context,
                                  (_) => TerraTimelinePage(
                                    scopedEventIds: timelineIds,
                                    scopeLabel: c.name,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (intro != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                        child: ReadingText(
                          intro,
                          key: const ValueKey('collection-intro'),
                          source: EvidenceSource(
                              LibraryRef.record('collection/$collectionId'),
                              c.name,
                              'collection',
                              collectionId: collectionId,
                              collectionTitle: c.name,),
                          size: 15.5,
                        ),
                      ),
                    ..._ownParts(
                      context,
                      theme,
                      inline,
                      notes: true,
                      nickname: nickname,
                    ),
                    if (opening.isNotEmpty) ...[
                      IndustrialSectionHeader(
                        theme: theme,
                        title: openingStoryKind,
                        code: 'opening',
                      ),
                      for (final s in opening) ...[
                        StoryRow(
                          story: s,
                          showGroup: false,
                          read: progress[
                              LibraryRef.story(s.rawId ?? '').toString()],
                        ),
                        rowDivider(theme),
                      ],
                    ],
                    ..._ownParts(
                      context,
                      theme,
                      inline,
                      notes: false,
                      nickname: nickname,
                    ),
                    if (restStories.isNotEmpty) ...[
                      if (!ownParts)
                        IndustrialSectionHeader(
                          theme: theme,
                          title: context.t.libraryStories,
                          code: 'stories',
                        ),
                      if (sections == null)
                        for (final s in restStories) ...[
                          StoryRow(
                            story: s,
                            read: progress[
                                LibraryRef.story(s.rawId ?? '').toString()],
                          ),
                          rowDivider(theme),
                        ]
                      else
                        for (final g in sections.entries) ...[
                          FoldTile(
                            key: ValueKey('story-group-${g.key}'),
                            childrenPadding: const EdgeInsets.only(left: 6),
                            title: Text(g.key, style: theme.heading(16)),
                            subtitle: Text(
                              context.t.libraryCountStories(g.value.length),
                              style: theme.field(),
                            ),
                            children: [
                              for (final s in g.value) ...[
                                StoryRow(
                                  story: s,
                                  showGroup: false,
                                  read: progress[LibraryRef.story(
                                    s.rawId ?? '',
                                  ).toString()],
                                ),
                                rowDivider(theme),
                              ],
                            ],
                          ),
                          rowDivider(theme),
                        ],
                    ],
                    if (art.isNotEmpty) ...[
                      LibraryRow(
                        key: const ValueKey('collection-art'),
                        title: context.t.collectionArtTitle,
                        subtitle: [
                          if (cgs > 0) 'CG $cgs',
                          if (scenes > 0) '${context.t.storyArtScene} $scenes',
                        ].join(' / '),
                        subtitleLines: 1,
                        trailing: Icon(
                          Icons.chevron_right_sharp,
                          color: theme.textMuted,
                        ),
                        onTap: () => _openArt(context, ref),
                      ),
                      rowDivider(theme),
                    ],
                    if (typeList.isNotEmpty) ...[
                      // Zones to medals: one heading for all of them.
                      IndustrialSectionHeader(
                        theme: theme,
                        title: context.t.libraryOtherSections,
                        code: 'related',
                      ),
                      for (final t in typeList)
                        // A short list is shown in place: no page that
                        // only holds it.
                        if (t.count <= inlineListLimit &&
                            !stageBoundTypes.contains(t.type))
                          _InlineEntries(
                            key: ValueKey('collection-inline-${t.type}'),
                            type: t.type,
                            collectionId: collectionId,
                            heading: typeList.length > 1
                                ? (t.type == 'roguelike_buff' &&
                                        ruleKinds.isNotEmpty
                                    ? ruleKinds.join('、')
                                    : entryTypeNameIn(
                                        t.type,
                                        gameOfId(collectionId),
                                      ))
                                : null,
                          )
                        else ...[
                          LibraryRow(
                            key: ValueKey('collection-type-${t.type}'),
                            title: t.type == 'roguelike_buff' &&
                                    ruleKinds.isNotEmpty
                                ? ruleKinds.join('、')
                                : entryTypeNameIn(
                                    t.type,
                                    gameOfId(collectionId),
                                  ),
                            subtitle: context.t.libraryCountEntries(t.count),
                            subtitleLines: 1,
                            trailing: Icon(
                              Icons.chevron_right_sharp,
                              color: theme.textMuted,
                            ),
                            onTap: () => pushLibraryPage(
                              context,
                              (_) => EntryListPage(
                                type: t.type,
                                collectionId: collectionId,
                                collectionName: c.name,
                              ),
                            ),
                          ),
                          rowDivider(theme),
                        ],
                    ],
                    if (storyList.isEmpty &&
                        typeList.isEmpty &&
                        !ownParts &&
                        !stories.isLoading)
                      SizedBox(
                        height: 240,
                        child: LibraryMessage(
                          icon: Icons.folder_open_sharp,
                          title: context.t.libraryEmpty,
                        ),
                      ),
                  ],
                ),
    );
  }

  /// The art page; the pictures may give the stories away, which the reader
  /// is told the first time.
  Future<void> _openArt(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsServiceProvider);
    if (!await settings.loadArtSpoilerWarned()) {
      if (!context.mounted) return;
      final go = await confirmAction(
        context,
        title: context.t.collectionArtSpoilerTitle,
        message: context.t.collectionArtSpoilerBody,
        confirm: context.t.collectionArtSpoilerGo,
        confirmKey: const ValueKey('collection-art-spoiler-go'),
      );
      if (!go) return;
      await settings.saveArtSpoilerWarned();
    }
    if (!context.mounted) return;
    pushLibraryPage(
      context,
      (_) => CollectionArtPage(collectionId: collectionId),
    );
  }

  /// The collection's own parts (endings, month squads): a heading per kind
  /// and a row per entry with its sentence; each opens its own page with the
  /// stories it holds.
  List<Widget> _ownParts(
    BuildContext context,
    AppThemeTokens theme,
    List<LibraryEntry> inline, {
    required bool notes,
    required String nickname,
  }) {
    final byType = <String, List<LibraryEntry>>{};
    for (final e in inline) {
      // The notes come before the opening story, the rest after it.
      if ((e.type == 'roguelike_tip') != notes) continue;
      (byType[e.type] ??= []).add(e);
    }
    final order = byType.keys.toList()
      ..sort((a, b) => typeRank(a).compareTo(typeRank(b)));
    if (notes) {
      // The notes are one folding row, not a section of their own.
      final list = byType['roguelike_tip'];
      if (list == null) return const [];
      return [
        FoldTile(
          key: const ValueKey('notes-group'),
          childrenPadding: const EdgeInsets.only(left: 6),
          title: Text(
            entryTypeName('roguelike_tip'),
            style: theme.heading(16),
          ),
          subtitle: Text(
            context.t.libraryCountEntries(list.length),
            style: theme.field(),
          ),
          children: [
            for (final e in list) ...[
              LibraryRow(
                key: ValueKey('part-${e.id}'),
                title: entryName(e),
                subtitle: withPlaceholders(e.synopsis ?? '', nickname),
                subtitleLines: 2,
                trailing: Icon(
                  Icons.chevron_right_sharp,
                  color: theme.textMuted,
                ),
                onTap: () => openEntry(context, e),
              ),
              rowDivider(theme),
            ],
          ],
        ),
        rowDivider(theme),
      ];
    }
    return [
      for (final type in order) ...[
        IndustrialSectionHeader(
          theme: theme,
          title: entryTypeName(type),
          code: type,
        ),
        for (final e in byType[type]!) ...[
          LibraryRow(
            key: ValueKey('part-${e.id}'),
            title: entryName(e),
            subtitle: [
              if (e.group != null) e.group!,
              if (e.synopsis != null) withPlaceholders(e.synopsis!, nickname),
            ].join('\n'),
            subtitleLines: 3,
            trailing: Icon(Icons.chevron_right_sharp, color: theme.textMuted),
            onTap: () => openEntry(context, e),
          ),
          rowDivider(theme),
        ],
      ],
    ];
  }

  /// The stories of a roguelike or sandbox collection by their group, in
  /// reading order (stories without a group under [other]); null when the
  /// stories are listed flat.
  Map<String, List<LibraryEntry>>? _storySections(
    LibraryCollection? c,
    List<LibraryEntry> stories, {
    required String other,
  }) {
    if (c == null || (c.kind != 'roguelike' && c.kind != 'sandbox')) {
      return null;
    }
    final out = <String, List<LibraryEntry>>{};
    for (final s in stories) {
      (out[s.group ?? other] ??= []).add(s);
    }
    return out.length >= 2 ? out : null;
  }

  Widget _headerCard(
    BuildContext context,
    AppThemeTokens theme,
    LibraryCollection c,
    int read,
    int? words,
  ) {
    final month = releaseMonthOf(c.startTime);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(shelfIcon(c.kind), color: theme.textSecondary, size: 18),
            const SizedBox(width: 6),
            Text(
              c.kind == operatorShelf
                  ? context.t.libraryOperatorRecords
                  : shelfLabel(context, c.kind),
              style: theme.ui(13, weight: 700, color: theme.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(c.name, style: theme.heading(24)),
        const SizedBox(height: 10),
        const TriStrip(),
        const SizedBox(height: 10),
        FactsRow([
          if (month != null) monthLabel(month),
          if (c.stories > 0 && words != null) wordCountLabel(context, words),
          if (read > 0) '${context.t.libraryFinished} $read / ${c.stories}',
        ]),
      ],
    );
  }
}
