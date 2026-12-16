import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/game.dart';
import '../../core/gamedata/story_catalog.dart' show releaseMonthOf;
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/press_feedback.dart';
import '../../shared/widgets/search_marks.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../ai/story_reader_page.dart';
import 'hex_graph/hex_geometry.dart';
import 'hex_graph/hex_graph_chrome.dart';
import 'hex_graph/hex_graph_painters.dart';
import 'hex_graph/hex_graph_viewport.dart';
import 'hex_graph/immersive_graph_scope.dart';
import 'hex_graph/storyline_graph_layout.dart';
import 'library_pages.dart';
import 'library_widgets.dart';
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
    final storylines =
        ref.watch(allStorylinesProvider).valueOrNull ?? const <StorylineGroup>[];
    final words = ref
            .watch(collectionWordCountsProvider(Game.arknights))
            .valueOrNull ??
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

          final movementCount =
              storylines.where((g) => !g.isFallback).length;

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
                              padding: const EdgeInsets.only(top: 14, bottom: 6),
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

  String _displayKind(String kind) =>
      kind == 'branchline' ? 'sidestory' : kind;
}

/// Level 1 & 2 of "曲谱": defaults to the landscape immersive hexagonal graph
/// (Macro cross-storyline topology <-> Micro chronological zigzag chain +
/// right-side 40% collection inspector drawer), with a one-tap portrait list
/// fallback preserving the original 2-level vertical list.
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

  bool _landscapeMode = true;
  bool _hudHidden = false;
  bool _searchOpen = false;
  bool _initialApplied = false;

  String? _activeStorylineId;
  String? _selectedCollectionId;
  String _portraitFilter = '';

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _applyInitial(List<StorylineGroup> groups) {
    if (_initialApplied) return;
    _initialApplied = true;
    String? initGroup = widget.initialStorylineId;
    if (initGroup == null && widget.focusCollectionId != null) {
      for (final g in groups) {
        if (g.nodes.any(
          (n) => n.isPrimary && n.collection.id == widget.focusCollectionId,
        )) {
          initGroup = g.id;
          break;
        }
      }
    }
    if (initGroup != null && groups.any((g) => g.id == initGroup)) {
      _activeStorylineId = initGroup;
      _selectedCollectionId = widget.focusCollectionId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final g = groups.firstWhere((x) => x.id == initGroup);
        _focusMicro(
          g,
          collectionId: _selectedCollectionId,
          drawerOpen: _selectedCollectionId != null,
          animate: false,
        );
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _centerMacro(groups, animate: false);
    });
  }

  void _centerMacro(List<StorylineGroup> groups, {required bool animate}) {
    final viewport = MediaQuery.sizeOf(context);
    final layout = buildStorylineMacroLayout(groups);
    final hub = layout.clusters.where((c) => c.largeLabel).firstOrNull;
    late final Offset center;
    if (hub != null) {
      center = hexClusterCenter(hub.cells, layout.radius, layout.origin);
    } else if (layout.clusters.isNotEmpty) {
      var minX = double.infinity;
      var maxX = double.negativeInfinity;
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      for (final c in layout.clusters) {
        final pt = hexClusterCenter(c.cells, layout.radius, layout.origin);
        if (pt.dx < minX) minX = pt.dx;
        if (pt.dx > maxX) maxX = pt.dx;
        if (pt.dy < minY) minY = pt.dy;
        if (pt.dy > maxY) maxY = pt.dy;
      }
      center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    } else {
      center = Offset(
        layout.worldSize.width * 0.5,
        layout.worldSize.height * 0.5,
      );
    }
    if (animate) {
      _camera.animateTo(
        center,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.shutterOut),
        scale: 1.0,
      );
    } else {
      _camera.jumpTo(center, viewport, scale: 1.0);
    }
  }

  void _enterStoryline(
    List<StorylineGroup> groups,
    String storylineId, {
    String? selectCollectionId,
  }) {
    final g = groups.where((x) => x.id == storylineId).firstOrNull;
    if (g == null) return;
    setState(() {
      _activeStorylineId = storylineId;
      _selectedCollectionId = selectCollectionId;
      _hudHidden = false;
      _searchOpen = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusMicro(
        g,
        collectionId: selectCollectionId,
        drawerOpen: selectCollectionId != null,
        animate: true,
      );
    });
  }

  void _exitToMacro(List<StorylineGroup> groups) {
    final prevId = _activeStorylineId;
    setState(() {
      _activeStorylineId = null;
      _selectedCollectionId = null;
      _hudHidden = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final viewport = MediaQuery.sizeOf(context);
      final macro = buildStorylineMacroLayout(groups);
      final cluster = prevId == null
          ? null
          : macro.clusters.where((c) => c.id == prevId).firstOrNull;
      final center = cluster == null
          ? Offset(macro.worldSize.width * 0.48, macro.worldSize.height * 0.5)
          : hexClusterCenter(cluster.cells, macro.radius, macro.origin);
      _camera.animateTo(
        center,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.shutterOut),
        curve: Motion.mech,
        scale: 1.0,
      );
    });
  }

  void _focusMicro(
    StorylineGroup group, {
    String? collectionId,
    required bool drawerOpen,
    required bool animate,
  }) {
    final micro = buildStorylineMicroLayout(
      group,
      selectedCollectionId: collectionId,
    );
    if (micro.nodes.isEmpty) return;
    final targetNode = collectionId == null
        ? micro.nodes.first
        : micro.nodes
                .where((n) => !n.isBranchPortal && n.title.isNotEmpty)
                .where(
                  (n) => group.nodes.any(
                    (sn) =>
                        sn.locationId == n.id &&
                        sn.collection.id == collectionId,
                  ),
                )
                .firstOrNull ??
            micro.nodes.first;
    final viewport = MediaQuery.sizeOf(context);
    final leftBias = drawerOpen ? 0.30 : 0.45;
    if (animate) {
      _camera.animateTo(
        targetNode.pos,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.wipe),
        leftBiasFraction: leftBias,
      );
    } else {
      _camera.jumpTo(
        targetNode.pos,
        viewport,
        scale: 1.0,
        leftBiasFraction: leftBias,
      );
    }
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
            return _buildPortraitList(context, groups);
          }
          return ProviderScope(
            overrides: [
              themeProvider.overrideWith((_) => ThemeNotifier.of(AppTheme.ark)),
            ],
            child: _buildLandscapeGraph(groups),
          );
        },
      ),
    );
  }

  Widget _buildLandscapeGraph(List<StorylineGroup> groups) {
    final activeGroup = _activeStorylineId == null
        ? null
        : groups.where((g) => g.id == _activeStorylineId).firstOrNull;
    final inMicro = activeGroup != null;

    final selectedNode = !inMicro || _selectedCollectionId == null
        ? null
        : activeGroup.nodes
            .where((n) => n.collection.id == _selectedCollectionId)
            .firstOrNull;
    final drawerOpen = inMicro && selectedNode != null;

    final macroLayout = inMicro ? null : buildStorylineMacroLayout(groups);
    final microLayout = inMicro
        ? buildStorylineMicroLayout(
            activeGroup,
            selectedCollectionId: _selectedCollectionId,
          )
        : null;

    final groupTitle = activeGroup == null
        ? '所有故事 · 曲谱图谱'
        : (activeGroup.isFallback ? context.t.storylineOther : activeGroup.name);

    return PopScope(
      canPop: !_searchOpen && !drawerOpen && !inMicro,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searchOpen) {
          setState(() => _searchOpen = false);
        } else if (drawerOpen) {
          setState(() => _selectedCollectionId = null);
        } else if (inMicro) {
          _exitToMacro(groups);
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF868D96),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: Motion.of(context, Motion.wipe),
            switchInCurve: Motion.snap,
            switchOutCurve: Motion.mech,
            child: inMicro
                ? _buildMicroViewport(groups, activeGroup, microLayout!)
                : _buildMacroViewport(groups, macroLayout!),
          ),

          CornerHudOverlay(
            hidden: _hudHidden,
            hideRightControls: drawerOpen,
            topCenterPill: groupTitle,
            showHomeActive: !inMicro,
            bottomLeftTitle: inMicro
                ? '曲谱 · $groupTitle（${activeGroup.primaryCollections.length} 集）'
                : '曲谱真实拓扑 · ${groups.length} 组',
            bottomLeftSub: inMicro
                ? '点击故事集查看详情，点击前置/后续跨线跳转'
                : '点击曲谱区块进入连续时序图谱',
            onBack: () {
              if (drawerOpen) {
                setState(() => _selectedCollectionId = null);
              } else if (inMicro) {
                _exitToMacro(groups);
              } else {
                Navigator.of(context).pop();
              }
            },
            onHome: () {
              if (inMicro) {
                _exitToMacro(groups);
              } else {
                _centerMacro(groups, animate: true);
              }
            },
            onSearch: () => setState(() => _searchOpen = true),
            onToggleOrientation: () => setState(() => _landscapeMode = false),
          ),

          RightInspectorDrawerShell(
            open: drawerOpen,
            child: selectedNode == null
                ? const SizedBox.shrink()
                : _StorylineCollectionInspector(
                    group: activeGroup!,
                    collection: selectedNode.collection,
                    onClose: () => setState(() => _selectedCollectionId = null),
                    onStepCollection: (colId) {
                      setState(() => _selectedCollectionId = colId);
                      _focusMicro(
                        activeGroup,
                        collectionId: colId,
                        drawerOpen: true,
                        animate: true,
                      );
                    },
                    onOpenCollection: () => pushSubpageFromGraph(
                      context,
                      smoothPageRoute<void>(
                        frosted: true,
                        builder: (_) =>
                            CollectionPage(collectionId: selectedNode.collection.id),
                      ),
                    ),
                    onOpenFirstStory: selectedNode.collection.firstStory == null
                        ? null
                        : () => pushSubpageFromGraph(
                              context,
                              smoothPageRoute<void>(
                                frosted: true,
                                builder: (_) => StoryReaderPage(
                                  storyId: selectedNode.collection.firstStory!,
                                ),
                              ),
                            ),
                    onOpenTimelineEvents: (eventIds) => Navigator.of(context).push(
                      smoothPageRoute<void>(
                        builder: (_) => TerraTimelinePage(
                          scopedEventIds: eventIds,
                          scopeLabel: selectedNode.collection.name,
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
                  final gName = g.isFallback ? context.t.storylineOther : g.name;
                  if (gName.toLowerCase().contains(lower)) {
                    out.add(
                      GraphSearchResult(
                        id: 'g:${g.id}',
                        title: gName,
                        subtitle:
                            '曲谱 · ${g.primaryCollections.length} 个故事集',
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
                  _enterStoryline(groups, hit.id.substring(2));
                } else if (hit.id.startsWith('c:')) {
                  final parts = hit.id.substring(2).split('|');
                  if (parts.length == 2) {
                    _enterStoryline(
                      groups,
                      parts[0],
                      selectCollectionId: parts[1],
                    );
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

  Widget _buildMacroViewport(
    List<StorylineGroup> groups,
    HexMacroGraphData layout,
  ) {
    final itemBounds = [
      for (final c in layout.clusters)
        Rect.fromLTWH(
          c.labelPos.dx,
          c.labelPos.dy,
          c.largeLabel ? 120.0 : (c.compactLabel ? 96.0 : 106.0),
          64.0,
        ),
    ];
    return HexGraphViewport(
      key: const ValueKey('storylines-macro-viewport'),
      camera: _camera,
      worldSize: layout.worldSize,
      hexRadius: layout.radius,
      hexOrigin: layout.origin,
      minScale: 0.65,
      maxScale: 1.8,
      onTapBlank: () => setState(() => _hudHidden = !_hudHidden),
      onDoubleTapReset: () => _centerMacro(groups, animate: true),
      worldPainter: MacroCenterLinkedHexPainter(
        clusters: layout.clusters,
        edges: layout.edges,
        radius: layout.radius,
        origin: layout.origin,
      ),
      itemBounds: itemBounds,
      itemBuilder: (_, i) {
        final c = layout.clusters[i];
        return CrossEdgeNameplate(
          key: ValueKey('storyline-macro-${c.id}'),
          title: c.title,
          subtitle: c.subtitle,
          count: c.count,
          accentColor: c.strokeColor,
          badgeText: c.badgeText,
          large: c.largeLabel,
          compact: c.compactLabel,
          onTap: () => _enterStoryline(groups, c.id),
        );
      },
    );
  }

  Widget _buildMicroViewport(
    List<StorylineGroup> groups,
    StorylineGroup activeGroup,
    HexMicroGraphData layout,
  ) {
    final nodeByLoc = {for (final n in activeGroup.nodes) n.locationId: n};
    final itemBounds = [for (final n in layout.nodes) n.cardBounds];

    return HexGraphViewport(
      key: ValueKey('storylines-micro-viewport-${activeGroup.id}'),
      camera: _camera,
      worldSize: layout.worldSize,
      hexRadius: layout.radius,
      hexOrigin: layout.origin,
      minScale: 0.75,
      maxScale: 1.6,
      zoomOutThreshold: 0.78,
      onZoomOutToMacro: () => _exitToMacro(groups),
      onTapBlank: () => setState(() => _hudHidden = !_hudHidden),
      extraRightPad: _selectedCollectionId != null ? 368.0 : 0.0,
      worldPainter: MicroStrictHexEdgePainter(
        radius: layout.radius,
        origin: layout.origin,
        nodes: layout.nodes,
        edges: layout.edges,
        phaseHeaders: layout.phases,
        watermark: layout.watermark,
      ),
      itemBounds: itemBounds,
      itemBuilder: (_, i) {
        final spec = layout.nodes[i];
        final node = nodeByLoc[spec.id];
        if (node == null) return const SizedBox.shrink();
        if (spec.isBranchPortal) {
          return CompactSquareNodeTile(
            key: ValueKey('storyline-portal-${spec.id}'),
            spec: spec,
            onTap: () {
              // Jump to owning storyline in hex graph, or open collection directly.
              final owner = groups
                  .where(
                    (g) => g.nodes.any(
                      (sn) => sn.isPrimary && sn.collection.id == node.collection.id,
                    ),
                  )
                  .firstOrNull;
              if (owner != null) {
                _enterStoryline(
                  groups,
                  owner.id,
                  selectCollectionId: node.collection.id,
                );
              } else {
                pushSubpageFromGraph(
                  context,
                  smoothPageRoute<void>(
                    frosted: true,
                    builder: (_) =>
                        CollectionPage(collectionId: node.collection.id),
                  ),
                );
              }
            },
          );
        }
        return _StorylineMicroCard(
          key: ValueKey('storyline-micro-${spec.id}'),
          spec: spec,
          collection: node.collection,
          onTap: () {
            setState(() {
              _selectedCollectionId = node.collection.id;
              _hudHidden = false;
            });
            _focusMicro(
              activeGroup,
              collectionId: node.collection.id,
              drawerOpen: true,
              animate: true,
            );
          },
        );
      },
    );
  }

  Widget _buildPortraitList(BuildContext context, List<StorylineGroup> groups) {
    final theme = ref.watch(themeProvider);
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
          onPressed: () => setState(() => _landscapeMode = true),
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
                        final title = g.isFallback
                            ? context.t.storylineOther
                            : g.name;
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

class _StorylineMicroCard extends ConsumerWidget {
  const _StorylineMicroCard({
    super.key,
    required this.spec,
    required this.collection,
    required this.onTap,
  });

  final MicroNodeSpec spec;
  final LibraryCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb = ref
        .watch(
          timelineEventThumbProvider(
            (storyId: collection.firstStory, speaker: null),
          ),
        )
        .valueOrNull;
    return CompactSquareNodeTile(
      spec: spec,
      imageProvider: thumb == null ? null : MemoryImage(thumb.bytes),
      isPortrait: thumb?.isPortrait ?? false,
      onTap: onTap,
    );
  }
}

class _StorylineCollectionInspector extends ConsumerWidget {
  const _StorylineCollectionInspector({
    required this.group,
    required this.collection,
    required this.onClose,
    required this.onStepCollection,
    required this.onOpenCollection,
    required this.onOpenTimelineEvents,
    this.onOpenFirstStory,
  });

  final StorylineGroup group;
  final LibraryCollection collection;
  final VoidCallback onClose;
  final ValueChanged<String> onStepCollection;
  final VoidCallback onOpenCollection;
  final VoidCallback? onOpenFirstStory;
  final ValueChanged<List<String>> onOpenTimelineEvents;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final words = ref
            .watch(collectionWordCountsProvider(Game.arknights))
            .valueOrNull ??
        const <String, int>{};
    final timelineIds = ref
            .watch(timelineEventsForCollectionProvider(collection.id))
            .valueOrNull ??
        const <String>[];
    final thumb = ref
        .watch(
          timelineEventThumbProvider(
            (storyId: collection.firstStory, speaker: null),
          ),
        )
        .valueOrNull;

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
                  child: Image.memory(thumb.bytes, fit: BoxFit.cover),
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
                        ? withHaptic(() => onStepCollection(primaries[idx - 1].id))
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
                            color: hasPrev ? theme.textPrimary : theme.textMuted,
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
                        ? withHaptic(() => onStepCollection(primaries[idx + 1].id))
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
                            color: hasNext ? theme.textPrimary : theme.textMuted,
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
