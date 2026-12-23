import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/press_feedback.dart';
import '../../shared/widgets/search_marks.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../ai/story_reader_page.dart';
import 'hex_graph/hex_graph_chrome.dart';
import 'hex_graph/hex_graph_painters.dart';
import 'hex_graph/hex_graph_viewport.dart';
import 'hex_graph/immersive_graph_scope.dart';
import 'hex_graph/storyline_graph_layout.dart';
import 'library_pages.dart';
import 'library_widgets.dart';
import 'story_cover.dart';
import 'terra_timeline_page.dart';

enum _ArchiveSort { time, words }

/// Bundled entry for all narrative shelves (Mainline, SideStory/Intermezzi,
/// Mini-Stories):
/// - Top search bar filtering all collections below;
/// - Two quick-jump entries: [StoryMovementsPage] ("曲谱") and
///   [StoryCategoriesPage] ("分类");
/// - Full list of all collections right below, sorted by release time or words.
class StoryArchivesPage extends ConsumerStatefulWidget {
  const StoryArchivesPage({super.key});

  @override
  ConsumerState<StoryArchivesPage> createState() => _StoryArchivesPageState();
}

class _StoryArchivesPageState extends ConsumerState<StoryArchivesPage> {
  String _filter = '';
  _ArchiveSort _sort = _ArchiveSort.time;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final all = ref.watch(archiveCollectionsProvider);
    final storylines = ref.watch(allStorylinesProvider).valueOrNull ??
        const <StorylineGroup>[];
    final words =
        ref.watch(collectionWordCountsProvider(Game.arknights)).valueOrNull ??
            const <String, int>{};

    return LibraryScaffold(
      title: context.t.storyArchivesTitle,
      body: all.when(
        loading: () => const LoadingView(),
        error: (e, _) => LibraryMessage(
          icon: Icons.folder_off_sharp,
          title: context.t.libraryEmpty,
          description: '$e',
        ),
        data: (list) {
          final q = _filter.trim().toLowerCase();
          final filtered = q.isEmpty
              ? List.of(list)
              : [
                  for (final c in list)
                    if (c.name.toLowerCase().contains(q) ||
                        shelfLabel(context, _displayKind(c.kind))
                            .toLowerCase()
                            .contains(q))
                      c,
                ];
          if (_sort == _ArchiveSort.words) {
            filtered.sort((a, b) {
              final wa = words[a.id] ?? -1, wb = words[b.id] ?? -1;
              if (wa != wb) return wb.compareTo(wa);
              return (b.startTime ?? 0).compareTo(a.startTime ?? 0);
            });
          }

          final movementCount = storylines.where((g) => !g.isFallback).length;

          return Column(
            children: [
              FilterField(
                key: const ValueKey('archives-filter'),
                hint: context.t.libraryFilterHint,
                onChanged: (v) => setState(() => _filter = v),
              ),
              Expanded(
                child: SearchMarks(
                  words: searchWords(_filter),
                  child: ListView.builder(
                    key: const ValueKey('archives-list'),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: filtered.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (storylines.isNotEmpty) ...[
                              rowDivider(theme),
                              LibraryRow(
                                key: const ValueKey('archives-movements'),
                                leading: Icon(
                                  Icons.account_tree_sharp,
                                  color: theme.textPrimary,
                                ),
                                title: context.t.storyArchivesMovement,
                                subtitle: context.t.storyArchivesMovementDesc(
                                  movementCount,
                                ),
                                subtitleLines: 1,
                                trailing: Icon(
                                  Icons.chevron_right_sharp,
                                  color: theme.textMuted,
                                ),
                                onTap: () => pushLibraryPage(
                                  context,
                                  (_) => const StoryMovementsPage(),
                                ),
                              ),
                            ],
                            rowDivider(theme),
                            LibraryRow(
                              key: const ValueKey('archives-categories'),
                              leading: Icon(
                                Icons.menu_book_sharp,
                                color: theme.textPrimary,
                              ),
                              title: context.t.storyArchivesCategories,
                              subtitle: context.t.storyArchivesCategoriesDesc,
                              subtitleLines: 1,
                              trailing: Icon(
                                Icons.chevron_right_sharp,
                                color: theme.textMuted,
                              ),
                              onTap: () => pushLibraryPage(
                                context,
                                (_) => const StoryCategoriesPage(),
                              ),
                            ),
                            rowDivider(theme),
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 14, bottom: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${context.t.storyArchivesAllTitle}（${filtered.length}）',
                                      style: theme.ui(
                                        14,
                                        weight: 700,
                                        color: theme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 144,
                                    child: SegmentedChoice<_ArchiveSort>(
                                      key: const ValueKey('archives-sort'),
                                      options: [
                                        (
                                          _ArchiveSort.time,
                                          context.t.librarySortTime,
                                        ),
                                        (
                                          _ArchiveSort.words,
                                          context.t.librarySortWords,
                                        ),
                                      ],
                                      value: _sort,
                                      onChanged: (v) =>
                                          setState(() => _sort = v),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            rowDivider(theme),
                          ],
                        );
                      }

                      final c = filtered[index - 1];
                      final month = releaseMonthOf(c.startTime);
                      final w = words[c.id];
                      final facts = [
                        if (c.stories > 0 && w != null)
                          wordCountLabel(context, w),
                        if (c.stories > 0)
                          context.t.libraryCountStories(c.stories),
                        if (c.others > 0)
                          context.t.libraryCountEntries(c.others),
                        if (month != null) monthLabel(month),
                      ];
                      return Column(
                        children: [
                          LibraryRow(
                            key: ValueKey('archive-collection-${c.id}'),
                            title: c.name,
                            subtitle: facts.join(' / '),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AccentPill(
                                  shelfLabel(context, _displayKind(c.kind)),
                                  muted: true,
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.chevron_right_sharp,
                                  color: theme.textMuted,
                                ),
                              ],
                            ),
                            onTap: () => openCollectionOf(context, c),
                          ),
                          rowDivider(theme),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _displayKind(String kind) => kind == 'branchline' ? 'sidestory' : kind;
}

/// One shared story map in landscape and a two-level reading list in portrait.
class StoryMovementsPage extends ConsumerStatefulWidget {
  const StoryMovementsPage({
    super.key,
    this.initialStorylineId,
    this.focusCollectionId,
  });

  final String? initialStorylineId;
  final String? focusCollectionId;

  @override
  ConsumerState<StoryMovementsPage> createState() => _StoryMovementsPageState();
}

class _StoryMovementsPageState extends ConsumerState<StoryMovementsPage>
    with TickerProviderStateMixin {
  final HexGraphCameraController _camera = HexGraphCameraController();

  late bool _landscapeMode =
      ref.read(graphLandscapeProvider(GraphPage.storylines));
  bool _hudHidden = false;
  bool _searchOpen = false;
  bool _initialApplied = false;

  String? _activeStorylineId;
  late StoryRows _rows;
  String? _selectedCollectionId;
  String _portraitFilter = '';

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _applyInitial(List<StorylineGroup> groups) {
    if (_initialApplied && identical(groups, _rows.source)) return;
    _rows = StoryRows(groups);
    if (_initialApplied) return;
    _initialApplied = true;
    final cell = _rows.cells
        .where((c) => c.collection.id == widget.focusCollectionId)
        .firstOrNull;
    _activeStorylineId = cell?.group.id ?? widget.initialStorylineId;
    _selectedCollectionId = cell?.collection.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _landscapeMode) _focus(animate: false);
    });
  }

  StoryCell? get _selected => _rows.cells
      .where(
        (c) =>
            c.group.id == _activeStorylineId &&
            c.collection.id == _selectedCollectionId,
      )
      .firstOrNull;

  void _focus({bool animate = true}) {
    final size = MediaQuery.sizeOf(context);
    final cell = _selected;
    final row = _rows.groups.indexWhere((g) => g.id == _activeStorylineId);
    final pad = MediaQuery.paddingOf(context).left;
    _camera.maxPanX = cell == null ? pad : null;
    final scale = cell == null ? 0.85 : _camera.scale.clamp(0.85, 1.25);
    final target = cell?.center ??
        Offset(
          (size.width / 2 - pad) / scale,
          row < 0 ? (size.height / 2 - 10) / scale : StoryRows.y(row),
        );
    _camera.animateTo(
      target,
      size,
      vsync: this,
      scale: scale,
      leftBiasFraction: cell == null ? 0.5 : 0.30 + pad / size.width * 0.5,
      duration: animate ? Motion.of(context, Motion.wipe) : Duration.zero,
    );
  }

  void _show(String? groupId, [String? id]) {
    setState(() {
      _activeStorylineId = groupId;
      _selectedCollectionId = id;
      _hudHidden = false;
      _searchOpen = false;
    });
    _focus();
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(allStorylinesProvider);
    return ImmersiveGraphScope(
      landscape: _landscapeMode,
      child: groupsAsync.when(
        loading: () => LibraryScaffold(
          title: context.t.storyArchivesMovement,
          body: const LoadingView(),
        ),
        error: (e, _) => LibraryScaffold(
          title: context.t.storyArchivesMovement,
          body: LibraryMessage(
            icon: Icons.folder_off_sharp,
            title: context.t.libraryEmpty,
            description: '$e',
          ),
        ),
        data: (groups) {
          if (groups.isEmpty) {
            return LibraryScaffold(
              title: context.t.storyArchivesMovement,
              body: LibraryMessage(
                icon: Icons.folder_open_sharp,
                title: context.t.libraryEmpty,
              ),
            );
          }
          _applyInitial(groups);
          if (!_landscapeMode) {
            return _buildPortraitList(context, _rows.groups);
          }
          return ProviderScope(
            overrides: [
              themeProvider.overrideWith((_) => ThemeNotifier.of(AppTheme.ark)),
            ],
            child: _buildLandscapeGraph(_rows.groups),
          );
        },
      ),
    );
  }

  Widget _buildLandscapeGraph(List<StorylineGroup> groups) {
    final selected = _selected;
    final drawerOpen = selected != null;
    return PopScope(
      canPop: !_searchOpen && !drawerOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searchOpen) {
          setState(() => _searchOpen = false);
        } else if (drawerOpen) {
          setState(() => _selectedCollectionId = null);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF10161D),
        body: Stack(
          fit: StackFit.expand,
          children: [
            _map(),
            CornerHudOverlay(
              camera: _camera,
              hidden: _hudHidden,
              hideRightControls: drawerOpen,
              topCenterPill: '曲谱 · 故事关系',
              statusOnRight: true,
              showHomeActive: true,
              bottomLeftTitle:
                  '${groups.length} 条曲谱  /  ${_rows.cells.length} 个故事集',
              bottomLeftSub: '沿蓝线阅读，点选故事查看前置与后续',
              onBack: () {
                if (drawerOpen) {
                  setState(() => _selectedCollectionId = null);
                } else {
                  Navigator.of(context).pop();
                }
              },
              onHome: () => _show(null),
              onSearch: () => setState(() => _searchOpen = true),
              onToggleOrientation: () => setState(() => _landscapeMode = false),
            ),
            RightInspectorDrawerShell(
              open: drawerOpen,
              child: selected == null
                  ? const SizedBox.shrink()
                  : _StorylineCollectionInspector(
                      group: selected.group,
                      collection: selected.collection,
                      related: [
                        for (final e in _rows.directLinks(selected))
                          if (e.from == selected)
                            (e.to, false)
                          else if (e.to == selected)
                            (e.from, true),
                      ],
                      onFollow: (cell) =>
                          _show(cell.group.id, cell.collection.id),
                      onClose: () =>
                          setState(() => _selectedCollectionId = null),
                      onStepCollection: (id) => _show(selected.group.id, id),
                      onOpenCollection: () => pushSubpageFromGraph(
                        context,
                        smoothPageRoute<void>(
                          frosted: true,
                          builder: (_) => CollectionPage(
                            collectionId: selected.collection.id,
                          ),
                        ),
                      ),
                      onOpenFirstStory: selected.collection.firstStory == null
                          ? null
                          : () => pushSubpageFromGraph(
                                context,
                                smoothPageRoute<void>(
                                  frosted: true,
                                  builder: (_) => StoryReaderPage(
                                    storyId: selected.collection.firstStory!,
                                  ),
                                ),
                              ),
                      onOpenTimelineEvents: (eventIds) =>
                          Navigator.of(context).push(
                        smoothPageRoute<void>(
                          builder: (_) => TerraTimelinePage(
                            scopedEventIds: eventIds,
                            scopeLabel: selected.collection.name,
                          ),
                        ),
                      ),
                    ),
            ),
            if (_searchOpen)
              GraphSearchOverlay(
                hint: '搜索曲谱或故事集名称…',
                onQuery: (q) {
                  final lower = q.toLowerCase();
                  final out = <GraphSearchResult>[];
                  for (final g in groups) {
                    final gName =
                        g.isFallback ? context.t.storylineOther : g.name;
                    if (gName.toLowerCase().contains(lower)) {
                      out.add(
                        GraphSearchResult(
                          id: 'g:${g.id}',
                          title: gName,
                          subtitle: '曲谱 · ${g.primaryCollections.length} 个故事集',
                        ),
                      );
                    }
                    for (final n in g.nodes) {
                      if (n.isPrimary &&
                          n.collection.name.toLowerCase().contains(lower)) {
                        out.add(
                          GraphSearchResult(
                            id: 'c:${g.id}|${n.collection.id}',
                            title: n.collection.name,
                            subtitle: '所属曲谱：$gName',
                          ),
                        );
                      }
                    }
                  }
                  return out;
                },
                onSelect: (hit) {
                  if (hit.id.startsWith('g:')) {
                    _show(hit.id.substring(2));
                  } else if (hit.id.startsWith('c:')) {
                    final parts = hit.id.substring(2).split('|');
                    if (parts.length == 2) {
                      _show(parts[0], parts[1]);
                    }
                  }
                },
                onClose: () => setState(() => _searchOpen = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _map() {
    final selected = _selected;
    _camera.maxPanX = selected == null ? MediaQuery.paddingOf(context).left : null;
    final related = <StoryCell>{
      for (final e in _rows.directLinks(selected))
        if (e.from == selected) e.to else if (e.to == selected) e.from,
    };
    return HexGraphViewport(
      key: const ValueKey('storylines-map'),
      onRotate: () => _focus(animate: false),
      camera: _camera,
      worldSize: _rows.size,
      foreground: selected == null ? _labels() : null,
      hexRadius: 18,
      hexOrigin: Offset.zero,
      revealNodes: true,
      extraRightPad:
          selected == null ? 0 : MediaQuery.sizeOf(context).width * 0.4,
      onTapBlank: () => setState(() => _hudHidden = !_hudHidden),
      onDoubleTapReset: () => _show(null),
      worldPainter: StoryRowsPainter(_rows, selected),
      itemBounds: [for (final cell in _rows.cells) cell.bounds],
      itemBuilder: (_, i) {
        final cell = _rows.cells[i];
        return _StoryCard(
          key: ValueKey('story-card-${cell.group.id}-${cell.collection.id}'),
          cell: cell,
          active: cell == selected || related.contains(cell),
          onTap: () => _show(cell.group.id, cell.collection.id),
        );
      },
    );
  }

  Widget _labels() => AnimatedBuilder(
        animation: _camera,
        builder: (context, _) {
          final pad = MediaQuery.paddingOf(context).left;
          final height = MediaQuery.sizeOf(context).height;
          final scale = _camera.scale.clamp(minGraphScale, 1.0);
          final width = 144 * scale;
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: pad + width,
                child: IgnorePointer(
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: MediaQuery.sizeOf(context).width,
                      maxWidth: MediaQuery.sizeOf(context).width,
                      child: const CustomPaint(
                        painter: HexDotPaperBackdrop(
                          scale: 1, radius: 18, origin: Offset.zero,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              for (final (index, group) in _rows.groups.indexed)
                if ((_camera.worldToScreen(Offset(0, StoryRows.y(index))).dy -
                            height / 2).abs() < height / 2 + 64)
                  Positioned(
                    left: pad,
                    top: _camera.worldToScreen(Offset(0, StoryRows.y(index))).dy -
                        60 * scale,
                    width: width,
                    height: 120 * scale,
                    child: GestureDetector(
                      key: ValueKey('story-row-${group.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _show(group.id),
                      child: FittedBox(
                        child: _categoryNode(group, index),
                      ),
                    ),
                  ),
            ],
          );
        },
      );

  Widget _categoryNode(StorylineGroup group, int index) {
    const origin = Offset(72, 35);
    final accent = storyRowColors[index % storyRowColors.length];
    final count = group.primaryCollections.length;
    final cluster = MacroClusterSpec(
      id: group.id,
      title: group.isFallback ? context.t.storylineOther : group.name,
      subtitle: group.isContinuous ? 'STORYLINE' : 'DISCRETE',
      count: count,
      cells: storyGroupCells(index, count),
      strokeColor: Color.lerp(accent, const Color(0xFF142533), 0.54)!,
      fillColor: Color.lerp(accent, const Color(0xFF142533), 0.35)!
          .withValues(alpha: 0.32),
      watermark: (index + 1).toString().padLeft(2, '0'),
      watermarkCenter: origin,
      labelPos: const Offset(19, 54),
      badgeText: group.isContinuous ? '连续故事' : '独立故事',
    );
    return SizedBox(
      width: 144,
      height: 120,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: MacroCenterLinkedHexPainter(
                clusters: [cluster],
                edges: const [],
                radius: 16,
                origin: origin,
              ),
            ),
          ),
          Positioned(
            left: cluster.labelPos.dx,
            top: cluster.labelPos.dy,
            child: CrossEdgeNameplate(
              title: cluster.title,
              subtitle: cluster.subtitle,
              badgeText: cluster.badgeText,
              count: count,
              accentColor: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortraitList(BuildContext context, List<StorylineGroup> groups) {
    final theme = ref.watch(themeProvider);
    final active = groups.where((g) => g.id == _activeStorylineId).firstOrNull;
    if (active != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) {
            setState(() {
              _activeStorylineId = null;
              _selectedCollectionId = null;
            });
          }
        },
        child: StorylineDetailPage(
          group: active,
          onShowGraph: () {
            setState(() => _landscapeMode = true);
            _show(active.id, _selectedCollectionId);
          },
        ),
      );
    }
    final q = _portraitFilter.trim().toLowerCase();
    final shown = q.isEmpty
        ? groups
        : [
            for (final g in groups)
              if (_matches(g, q)) g,
          ];
    return LibraryScaffold(
      title: context.t.storyArchivesMovement,
      actions: [
        SquareIconButton(
          icon: Icons.screen_rotation_sharp,
          tooltip: '切换横屏图谱',
          onPressed: () {
            setState(() => _landscapeMode = true);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _show(null);
            });
          },
        ),
      ],
      body: Column(
        children: [
          FilterField(
            key: const ValueKey('movements-filter'),
            hint: context.t.libraryFilterHint,
            onChanged: (v) => setState(() => _portraitFilter = v),
          ),
          Expanded(
            child: shown.isEmpty
                ? LibraryMessage(
                    icon: Icons.search_off_sharp,
                    title: context.t.libraryNoResults,
                  )
                : SearchMarks(
                    words: searchWords(_portraitFilter),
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
                        final title =
                            g.isFallback ? context.t.storylineOther : g.name;
                        final primary = g.primaryCollections;
                        final sample =
                            primary.take(3).map((c) => c.name).join(' / ');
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
                              style: theme.field(
                                color: theme.textMuted,
                                size: 13,
                              ),
                            ),
                          ),
                          title: title,
                          subtitle: subtitle,
                          subtitleLines: 2,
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
                  ),
          ),
        ],
      ),
    );
  }

  bool _matches(StorylineGroup g, String q) {
    final name =
        (g.isFallback ? context.t.storylineOther : g.name).toLowerCase();
    if (name.contains(q)) return true;
    for (final n in g.nodes) {
      if (n.collection.name.toLowerCase().contains(q)) return true;
    }
    return false;
  }
}

class _StoryCard extends ConsumerWidget {
  const _StoryCard({
    super.key,
    required this.cell,
    required this.active,
    required this.onTap,
  });
  final StoryCell cell;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = cell.collection;
    final cover = storyCover(ref, collection);
    final number = (cell.column + 1).toString().padLeft(2, '0');
    final tile = CompactSquareNodeTile(
      spec: MicroNodeSpec(
        id: collection.id,
        code: cover == null ? '$number  ·  ${collection.stories} 篇' : number,
        title: collection.name,
        pos: cell.center,
        selected: active,
      ),
      reserveBadgeSpace: false,
      imageProvider: cover,
      isPortrait: false,
      accentColor: cell.accent,
      onTap: onTap,
    );
    if (cover != null) return tile;
    return CustomPaint(
      painter: _TextStoryBackdrop(cell, active),
      child: tile,
    );
  }
}

class _TextStoryBackdrop extends CustomPainter {
  const _TextStoryBackdrop(this.cell, this.active);
  final StoryCell cell;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    StoryPatch(Offset.zero & size, cell.collection.id)
        .paint(canvas, cell.ink, strong: active);
  }

  @override
  bool shouldRepaint(_TextStoryBackdrop oldDelegate) =>
      cell != oldDelegate.cell || active != oldDelegate.active;
}

class _StorylineCollectionInspector extends ConsumerWidget {
  const _StorylineCollectionInspector({
    required this.group,
    required this.collection,
    required this.onClose,
    required this.related,
    required this.onFollow,
    required this.onStepCollection,
    required this.onOpenCollection,
    required this.onOpenTimelineEvents,
    this.onOpenFirstStory,
  });

  final StorylineGroup group;
  final LibraryCollection collection;
  final VoidCallback onClose;
  final List<(StoryCell, bool)> related;
  final ValueChanged<StoryCell> onFollow;
  final ValueChanged<String> onStepCollection;
  final VoidCallback onOpenCollection;
  final VoidCallback? onOpenFirstStory;
  final ValueChanged<List<String>> onOpenTimelineEvents;

  Iterable<Widget> _relatedButtons({required bool before}) sync* {
    for (final (cell, isBefore) in related) {
      if (isBefore != before) continue;
      yield AppButton(
        '${before ? '前置' : '后续'} · ${cell.collection.name}',
        small: true,
        kind: ButtonKind.quiet,
        icon: before ? Icons.north_west_sharp : Icons.south_east_sharp,
        onPressed: () => onFollow(cell),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final words =
        ref.watch(collectionWordCountsProvider(Game.arknights)).valueOrNull ??
            const <String, int>{};
    final timelineIds = ref
            .watch(timelineEventsForCollectionProvider(collection.id))
            .valueOrNull ??
        const <String>[];
    final thumb = storyCover(ref, collection);

    final primaries = group.primaryCollections;
    final idx = primaries.indexWhere((c) => c.id == collection.id);
    final hasPrev = idx > 0;
    final hasNext = idx >= 0 && idx + 1 < primaries.length;

    final month = releaseMonthOf(collection.startTime);
    final w = words[collection.id];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.divider)),
          ),
          child: Row(
            children: [
              if (thumb != null) ...[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF23272E),
                    border: Border.all(color: const Color(0xFFFFFFFF)),
                  ),
                  child: Tooltip(
                    message: '封面原画：鹰角网络 · 来源：PRTS Wiki',
                    child: Image(
                      image: thumb,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            color: theme.trace,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            child: Text(
                              shelfLabel(
                                context,
                                collection.kind == 'branchline'
                                    ? 'sidestory'
                                    : collection.kind,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sairaStyle(
                                size: 12,
                                weight: 700,
                                color: theme.onAccent,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                        if (month != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            monthLabel(month),
                            style: sairaStyle(
                              size: 12,
                              weight: 600,
                              color: theme.textSecondary,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      collection.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 15,
                        weight: 800,
                        color: theme.textPrimary,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: '关闭详情',
                child: PressBuilder(
                  builder: (_, __) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: withHaptic(onClose),
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.close_sharp,
                        size: 18,
                        color: Color(0xFFA3A3A3),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(collection.id),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (w != null) wordCountLabel(context, w),
                    if (collection.stories > 0)
                      context.t.libraryCountStories(collection.stories),
                    if (collection.others > 0)
                      context.t.libraryCountEntries(collection.others),
                  ].join(' / '),
                  style: sairaStyle(
                    size: 13,
                    weight: 600,
                    color: theme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                ..._relatedButtons(before: true),
                AppButton(
                  '进入故事集',
                  kind: ButtonKind.go,
                  icon: Icons.auto_stories_sharp,
                  onPressed: onOpenCollection,
                ),
                if (onOpenFirstStory != null) ...[
                  const SizedBox(height: 8),
                  AppButton(
                    '阅读首篇剧情',
                    small: true,
                    kind: ButtonKind.normal,
                    icon: Icons.play_arrow_sharp,
                    onPressed: onOpenFirstStory,
                  ),
                ],
                ..._relatedButtons(before: false),
                if (timelineIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AppButton(
                    '查看关联年表事件（${timelineIds.length} 条）',
                    small: true,
                    kind: ButtonKind.quiet,
                    icon: Icons.timeline_sharp,
                    onPressed: () => onOpenTimelineEvents(timelineIds),
                  ),
                ],
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          decoration: BoxDecoration(
            color: const Color(0xFF111317),
            border: Border(top: BorderSide(color: theme.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  group.isFallback ? context.t.storylineOther : group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sairaStyle(
                    size: 12,
                    weight: 700,
                    color: theme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: '上一集',
                child: PressBuilder(
                  enabled: hasPrev,
                  builder: (_, pressed) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: hasPrev
                        ? withHaptic(
                            () => onStepCollection(primaries[idx - 1].id),
                          )
                        : null,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          color: pressed
                              ? const Color(0xFF333944)
                              : const Color(0xFF252930),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.chevron_left_sharp,
                            size: 18,
                            color:
                                hasPrev ? theme.textPrimary : theme.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                '${idx >= 0 ? idx + 1 : 1}/${primaries.length}',
                style: sairaStyle(
                  size: 12,
                  weight: 600,
                  color: theme.textSecondary,
                  tabular: true,
                ),
              ),
              Tooltip(
                message: '下一集',
                child: PressBuilder(
                  enabled: hasNext,
                  builder: (_, pressed) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: hasNext
                        ? withHaptic(
                            () => onStepCollection(primaries[idx + 1].id),
                          )
                        : null,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: Container(
                          width: 30,
                          height: 30,
                          color: pressed
                              ? const Color(0xFF333944)
                              : const Color(0xFF252930),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.chevron_right_sharp,
                            size: 18,
                            color:
                                hasNext ? theme.textPrimary : theme.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Classic 3-category shelf chooser inside Story Archives:
/// Main Theme, SideStory, Mini-Stories.
class StoryCategoriesPage extends ConsumerWidget {
  const StoryCategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final summaries =
        ref.watch(shelfSummariesProvider(Game.arknights)).valueOrNull ??
            const <ShelfSummary>[];
    final byKind = {for (final s in summaries) s.kind: s};

    return LibraryScaffold(
      title: context.t.storyArchivesCategories,
      body: ListView(
        key: const ValueKey('archives-categories-list'),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final kind in storyArchiveShelfKinds)
            if (byKind[kind] case final s?) ...[
              LibraryRow(
                key: ValueKey('shelf-${s.kind}'),
                leading: Icon(shelfIcon(s.kind), color: theme.textSecondary),
                title: shelfLabel(context, s.kind),
                subtitle: [
                  context.t.libraryCountCollections(s.collections),
                  if (s.stories > 0) context.t.libraryCountStories(s.stories),
                ].join(' / '),
                trailing: Icon(
                  Icons.chevron_right_sharp,
                  color: theme.textMuted,
                ),
                onTap: () => openShelf(context, s.kind),
              ),
              rowDivider(theme),
            ],
        ],
      ),
    );
  }
}
