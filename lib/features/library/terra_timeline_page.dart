import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/gamedata/terra_timeline.dart';
import '../../core/gamedata/terra_timeline_source_resolver.dart';
import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';
import '../../core/library/portrait_provider.dart';
import '../../core/library/story_art.dart';
import '../../core/library/terra_material_matcher.dart';
import '../../core/library/timeline_art.dart';
import '../../core/materials/material_provider.dart';
import '../../core/userdata/library_ref.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/handoff_provider.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/press_feedback.dart';
import '../../shared/widgets/search_marks.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../../shared/widgets/story_art_composite.dart';
import '../ai/speaker_highlight.dart';
import '../ai/story_reader_page.dart';
import '../ai/widgets/name_linked_text.dart';
import '../evidence_board/evidence_router.dart' show showPinToEvidenceBoardSheet;
import '../wiki/inline_wiki_page.dart';
import 'collection_page.dart';
import 'entry_page.dart';
import 'evidence_source.dart';
import 'hex_graph/hex_geometry.dart';
import 'hex_graph/hex_graph_chrome.dart';
import 'hex_graph/hex_graph_painters.dart';
import 'hex_graph/hex_graph_viewport.dart';
import 'hex_graph/immersive_graph_scope.dart';
import 'hex_graph/terra_timeline_layout.dart';
import 'library_widgets.dart';
import 'material_pages.dart';
import 'operator_page.dart';
import 'portrait_preview.dart';
import 'portrait_sheet.dart';
import 'reading_text.dart' show readingStyle;
import 'story_art_gallery_page.dart';

/// The Macro group an event is listed under: its year heading, else its
/// century, else its era.
String timelineGroupOf(TimelineEvent e) => timelineGroupKeyOf(e);

/// PRTS Wiki's Terra timeline (泰拉年表):
/// - Defaults to a landscape immersive hexagonal dot-grid graph (Macro eras
///   <-> Micro chronological zigzag chain + right-side 40% inspector drawer)
///   with a fixed cool-grey + Arknights blue + dark drawer palette;
/// - Supports a portrait fallback list toggle that follows the app theme;
/// - Supports single-event focus ([focusEventId]) and cross-era scoped filter
///   mode ([scopedEventIds], [scopeLabel]) for reverse entries from
///   collections, operators, and entries.
class TerraTimelinePage extends ConsumerStatefulWidget {
  const TerraTimelinePage({
    super.key,
    this.focusEventId,
    this.scopedEventIds,
    this.scopeLabel,
  });

  final String? focusEventId;
  final List<String>? scopedEventIds;
  final String? scopeLabel;

  @override
  ConsumerState<TerraTimelinePage> createState() => _TerraTimelinePageState();
}

class _TerraTimelinePageState extends ConsumerState<TerraTimelinePage>
    with TickerProviderStateMixin {
  final HexGraphCameraController _camera = HexGraphCameraController();

  late bool _landscapeMode =
      ref.read(graphLandscapeProvider(GraphPage.timeline));
  bool _hudHidden = false;
  bool _searchOpen = false;
  bool _initialApplied = false;

  /// Null in Macro view; era/year group key (or [parallelTimelineClusterId])
  /// when drilled into Micro view.
  String? _activeGroup;

  /// Currently selected event in Micro view (opens right 40% drawer).
  String? _selectedEventId;

  /// Optional storyline overlay highlighted in Macro view.
  String? _overlayStorylineId;

  /// Active scoped filter IDs (copied from [widget.scopedEventIds] and
  /// dismissible by the user).
  List<String>? _scopedIds;
  String? _scopeLabel;

  // Portrait fallback state
  String? _portraitGroup;
  String _portraitQuery = '';
  Timer? _portraitDebounce;
  final _filterController = TextEditingController();
  final _eraKey = GlobalKey();
  String? _lastVisibleEra;

  @override
  void initState() {
    super.initState();
    if (widget.scopedEventIds != null && widget.scopedEventIds!.isNotEmpty) {
      _scopedIds = List<String>.of(widget.scopedEventIds!);
      _scopeLabel = widget.scopeLabel;
    }
  }

  @override
  void dispose() {
    _filterController.dispose();
    _camera.dispose();
    _portraitDebounce?.cancel();
    super.dispose();
  }

  void _applyInitialSelection(TerraTimeline data) {
    if (_initialApplied) return;
    _initialApplied = true;

    String? targetId = widget.focusEventId;
    if (targetId == null && _scopedIds != null && _scopedIds!.isNotEmpty) {
      targetId = _scopedIds!.first;
    }
    if (targetId != null) {
      final event = data.byId(targetId);
      if (event != null) {
        _activeGroup =
            event.parallel ? parallelTimelineClusterId : timelineGroupOf(event);
        _selectedEventId = event.id;
        _portraitGroup = timelineGroupOf(event);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _focusMicroNode(data, event.id, drawerOpen: true, animate: false);
        });
        return;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _centerMacro(data, animate: false);
    });
  }

  List<String> _normalGroupOrder(TerraTimeline data) {
    final out = <String>[];
    for (final e in data.events) {
      if (e.parallel) continue;
      final g = timelineGroupOf(e);
      if (!out.contains(g)) out.add(g);
    }
    return out;
  }

  List<TimelineEvent> _eventsForGroup(TerraTimeline data, String groupKey) {
    if (groupKey == parallelTimelineClusterId) {
      return [
        for (final e in data.events)
          if (e.parallel) e,
      ];
    }
    return [
      for (final e in data.events)
        if (timelineGroupOf(e) == groupKey) e,
    ];
  }

  void _centerMacro(TerraTimeline data, {required bool animate}) {
    final viewport = MediaQuery.sizeOf(context);
    final layout = buildTimelineMacroLayout(data);
    final focusCenter = Offset(
      viewport.width * 0.5 - MediaQuery.paddingOf(context).left,
      layout.worldSize.height * 0.5,
    );
    if (animate) {
      _camera.animateTo(
        focusCenter,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.shutterOut),
        scale: 1.0,
      );
    } else {
      _camera.jumpTo(focusCenter, viewport, scale: 1.0);
    }
  }

  void _enterGroup(TerraTimeline data, String groupKey,
      {String? selectEventId,}) {
    final events = _eventsForGroup(data, groupKey);
    if (events.isEmpty) return;
    setState(() {
      _activeGroup = groupKey;
      _selectedEventId = selectEventId;
      _hudHidden = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetId = selectEventId ?? events.first.id;
      _focusMicroNode(
        data,
        targetId,
        drawerOpen: selectEventId != null,
        animate: false,
      );
    });
  }

  void _exitToMacro(TerraTimeline data) {
    final prevGroup = _activeGroup;
    setState(() {
      _activeGroup = null;
      _selectedEventId = null;
      _hudHidden = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final viewport = MediaQuery.sizeOf(context);
      final macro = buildTimelineMacroLayout(data);
      final cluster = prevGroup == null
          ? null
          : macro.clusters.where((c) => c.id == prevGroup).firstOrNull;
      final center = cluster == null
          ? Offset(viewport.width * 0.5, macro.worldSize.height * 0.5)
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

  void _focusMicroNode(
    TerraTimeline data,
    String eventId, {
    required bool drawerOpen,
    required bool animate,
  }) {
    final groupKey = _activeGroup;
    if (groupKey == null) return;
    final events = _eventsForGroup(data, groupKey);
    final micro = buildTimelineMicroLayout(
      groupKey,
      events,
      selectedEventId: _selectedEventId,
      scopedEventIds: _scopedIds?.toSet(),
    );
    final node = micro.nodes.where((n) => n.id == eventId).firstOrNull;
    if (node == null) return;
    final viewport = MediaQuery.sizeOf(context);
    final leftBias = drawerOpen ? 0.30 : 0.50;
    final overview = !drawerOpen && !animate;
    final focus = overview
        ? Offset(
            node.pos.dx +
                ((micro.nodes.last.pos.dx - node.pos.dx) / 2)
                    .clamp(0.0, viewport.width * 0.28),
            micro.origin.dy,
          )
        : node.pos;
    if (animate) {
      _camera.animateTo(
        node.pos,
        viewport,
        vsync: this,
        duration: Motion.of(context, Motion.wipe),
        leftBiasFraction: leftBias,
      );
    } else {
      _camera.jumpTo(focus, viewport, scale: 1.0, leftBiasFraction: leftBias);
    }
  }

  void _selectEvent(TerraTimeline data, TimelineEvent event) {
    final targetGroup =
        event.parallel && _activeGroup == parallelTimelineClusterId
            ? parallelTimelineClusterId
            : timelineGroupOf(event);
    final switchingGroup = _activeGroup != targetGroup;
    setState(() {
      _activeGroup = targetGroup;
      _selectedEventId = event.id;
      _hudHidden = false;
      _searchOpen = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusMicroNode(
        data,
        event.id,
        drawerOpen: true,
        animate: !switchingGroup,
      );
    });
  }

  List<TimelineEvent> _drawerNavigationList(TerraTimeline data) {
    if (_scopedIds != null && _scopedIds!.isNotEmpty) {
      final scopedSet = _scopedIds!.toSet();
      final matched = [
        for (final e in data.events)
          if (scopedSet.contains(e.id)) e,
      ];
      if (matched.isNotEmpty) return matched;
    }
    if (_activeGroup != null) {
      return _eventsForGroup(data, _activeGroup!);
    }
    return data.events;
  }

  Future<void> _openSource(
    BuildContext context,
    TimelineEvent event,
    TimelineSource source,
    TerraTimelineSourceResolver? runtimeResolver,
  ) async {
    final resolved = source.resolvedLink ??
        runtimeResolver?.resolve(source.label, source.target);
    if (resolved == null) {
      showToast(context, '该出处暂未收录到可直达条目');
      return;
    }

    switch (resolved.kind) {
      case TimelineLinkKind.story:
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            frosted: true,
            builder: (_) => StoryReaderPage(storyId: resolved.id),
          ),
        );
      case TimelineLinkKind.entry:
        final isOperator = resolved.id.startsWith('operator:');
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            frosted: true,
            builder: (_) => isOperator
                ? OperatorPage(
                    entryId: resolved.id,
                    focusSection: resolved.anchor,
                  )
                : EntryPage(entryId: resolved.id),
          ),
        );
      case TimelineLinkKind.collection:
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            frosted: true,
            builder: (_) => CollectionPage(collectionId: resolved.id),
          ),
        );
      case TimelineLinkKind.material:
        final store = await ref.read(materialStoreProvider.future);
        final docs = await store.documents();
        if (!context.mounted) return;
        final match = matchTerraMaterial(
          docs,
          sourceLabel: source.label,
          anchor: resolved.anchor,
          eventContent: event.content,
          eventYear: event.yearFrom,
        );
        if (match == null) {
          showToast(context, '未在《大地巡旅》中定位到对应章节');
          return;
        }
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            frosted: true,
            builder: (_) => MaterialReaderPage(
              pageId: match.pageId,
              start: match.startBlock,
              end: match.endBlock,
              showFullChapter: true,
            ),
          ),
        );
      case TimelineLinkKind.wiki:
        final encoded = resolved.id
            .split('#')
            .first
            .replaceAll(' ', '_')
            .split('/')
            .map(Uri.encodeComponent)
            .join('/');
        final anchor = resolved.anchor == null || resolved.anchor!.isEmpty
            ? ''
            : '#${Uri.encodeComponent(resolved.anchor!)}';
        final uri = Uri.parse('https://prts.wiki/w/$encoded$anchor');
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            builder: (_) => InlineWikiPage(url: uri, title: source.label),
          ),
        );
      case TimelineLinkKind.url:
        final uri = Uri.tryParse(resolved.id);
        if (uri == null) return;
        await pushSubpageFromGraph(
          context,
          smoothPageRoute<void>(
            builder: (_) => InlineWikiPage(url: uri, title: source.label),
          ),
        );
    }
  }

  void _cycleOverlay(List<StorylineGroup> storylines) {
    final continuous =
        storylines.where((g) => g.isContinuous && !g.isFallback).toList();
    if (continuous.isEmpty) return;
    setState(() {
      if (_overlayStorylineId == null) {
        _overlayStorylineId = continuous.first.id;
      } else {
        final idx = continuous.indexWhere((g) => g.id == _overlayStorylineId);
        if (idx < 0 || idx + 1 >= continuous.length) {
          _overlayStorylineId = null;
        } else {
          _overlayStorylineId = continuous[idx + 1].id;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final timeline = ref.watch(terraTimelineProvider);
    return ImmersiveGraphScope(
      landscape: _landscapeMode,
      child: timeline.when(
        loading: () => LibraryScaffold(
          title: context.t.terraTimelineTitle,
          body: const LoadingView(),
        ),
        error: (_, __) => LibraryScaffold(
          title: context.t.terraTimelineTitle,
          body: LibraryMessage(
            icon: Icons.folder_off_sharp,
            title: context.t.libraryEmpty,
          ),
        ),
        data: (data) {
          if (data == null || data.isEmpty) {
            return LibraryScaffold(
              title: context.t.terraTimelineTitle,
              body: LibraryMessage(
                icon: Icons.folder_off_sharp,
                title: context.t.libraryEmpty,
              ),
            );
          }
          _applyInitialSelection(data);
          if (!_landscapeMode) {
            return _buildPortraitFallback(context, data);
          }
          // Fixed cool-grey + Arknights blue + dark drawer palette regardless
          // of app Light/Dark mode (Spec §5.0).
          return ProviderScope(
            overrides: [
              themeProvider.overrideWith((_) => ThemeNotifier.of(AppTheme.ark)),
            ],
            child: _buildLandscapeGraph(data),
          );
        },
      ),
    );
  }

  Widget _buildLandscapeGraph(TerraTimeline data) {
    final storylines = ref.watch(allStorylinesProvider).valueOrNull ??
        const <StorylineGroup>[];
    final runtimeResolver =
        ref.watch(terraTimelineResolverProvider).valueOrNull;
    final highlightNames =
        ref.watch(highlightNamesProvider).valueOrNull ?? const <String>[];
    final matcher =
        highlightNames.isEmpty ? null : SpeakerMatcher(highlightNames);

    final inMicro = _activeGroup != null;
    final selectedEvent =
        _selectedEventId == null ? null : data.byId(_selectedEventId!);
    final drawerOpen = inMicro && selectedEvent != null;

    // Resolve storyline overlay groups for Macro view
    StorylineGroup? activeOverlay;
    Set<String>? overlayGroups;
    if (!inMicro && _overlayStorylineId != null) {
      activeOverlay =
          storylines.where((g) => g.id == _overlayStorylineId).firstOrNull;
      if (activeOverlay != null) {
        final colNames = {
          for (final n in activeOverlay.nodes) n.collection.name,
        };
        overlayGroups = {
          for (final e in data.events)
            if (!e.parallel &&
                e.sources.any((s) => colNames.any((n) => s.label.contains(n))))
              timelineGroupOf(e),
        };
      }
    }

    final macroLayout = inMicro
        ? null
        : buildTimelineMacroLayout(
            data,
            highlightedGroups: overlayGroups,
            overlayLabel: activeOverlay?.name,
          );
    final microEvents = inMicro
        ? _eventsForGroup(data, _activeGroup!)
        : const <TimelineEvent>[];
    final microLayout = inMicro
        ? buildTimelineMicroLayout(
            _activeGroup!,
            microEvents,
            selectedEventId: _selectedEventId,
            scopedEventIds: _scopedIds?.toSet(),
          )
        : null;

    final normalGroups = _normalGroupOrder(data);
    final activeNormalIndex =
        inMicro ? normalGroups.indexOf(_activeGroup!) : -1;
    final prevGroupKey =
        activeNormalIndex > 0 ? normalGroups[activeNormalIndex - 1] : null;
    final nextGroupKey =
        activeNormalIndex >= 0 && activeNormalIndex + 1 < normalGroups.length
            ? normalGroups[activeNormalIndex + 1]
            : null;

    return PopScope(
      canPop: !_searchOpen && !drawerOpen && !inMicro,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searchOpen) {
          setState(() => _searchOpen = false);
        } else if (drawerOpen) {
          setState(() => _selectedEventId = null);
        } else if (inMicro) {
          _exitToMacro(data);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF868D96),
        body: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: Motion.of(context, Motion.wipe),
              transitionBuilder: graphTransition,
              switchInCurve: Motion.snap,
              switchOutCurve: Motion.mech,
              child: inMicro
                  ? _buildMicroViewport(
                      data,
                      microLayout!,
                      microEvents,
                    )
                  : _buildMacroViewport(data, macroLayout!),
            ),

            // Keep adjacent-era actions out of the main row of events.
            if (inMicro && !drawerOpen && !_hudHidden)
              Positioned(
                right: MediaQuery.paddingOf(context).right + 12,
                bottom: MediaQuery.paddingOf(context).bottom + 8,
                left: MediaQuery.paddingOf(context).left + 210,
                child: SingleChildScrollView(
                  reverse: true,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final group in [prevGroupKey, nextGroupKey].nonNulls)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: BoundaryPortalPlate(
                            label: group,
                            sub: '${_eventsForGroup(data, group).length} 事件',
                            alignRight: group == nextGroupKey,
                            onTap: () => _enterGroup(data, group),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            CornerHudOverlay(
              camera: _camera,
              hidden: _hudHidden,
              hideRightControls: drawerOpen,
              topCenterPill: inMicro
                  ? (_activeGroup == parallelTimelineClusterId
                      ? '平行世界'
                      : _activeGroup)
                  : '泰拉年表 · 宏观时序',
              showHomeActive: !inMicro,
              bottomLeftTitle: inMicro
                  ? '${_activeGroup == parallelTimelineClusterId ? '平行世界' : _activeGroup} · ${microEvents.length} 事件'
                  : (activeOverlay != null
                      ? '曲谱叠加 · ${activeOverlay.name}'
                      : '泰拉年表 · ${normalGroups.length} 年代'),
              bottomLeftSub: inMicro
                  ? '点击节点查看详情与出处'
                  : (storylines.isNotEmpty ? '点击切换曲谱叠加高亮' : '点击年代区块进入微观事件链'),
              onBack: () {
                if (drawerOpen) {
                  setState(() => _selectedEventId = null);
                } else if (inMicro) {
                  _exitToMacro(data);
                } else {
                  Navigator.of(context).pop();
                }
              },
              onHome: () {
                if (inMicro) {
                  _exitToMacro(data);
                } else {
                  _centerMacro(data, animate: true);
                }
              },
              onSearch: () => setState(() => _searchOpen = true),
              onToggleOrientation: () {
                setState(() {
                  _landscapeMode = false;
                  _portraitGroup = _activeGroup == parallelTimelineClusterId
                      ? null
                      : _activeGroup;
                });
              },
              onBottomLeftTap: !inMicro && storylines.isNotEmpty
                  ? () => _cycleOverlay(storylines)
                  : null,
              scopeBanner: _scopedIds == null
                  ? null
                  : _ScopeFilterBanner(
                      label:
                          '筛选：${_scopeLabel ?? '关联事件'}（${_scopedIds!.length} 条）',
                      onClear: () => setState(() {
                        _scopedIds = null;
                        _scopeLabel = null;
                      }),
                    ),
              bottomCenterChild: inMicro
                  ? null
                  : _MacroEraScrubber(
                      groups: normalGroups,
                      highlighted: overlayGroups,
                      onSelect: (g) => _enterGroup(data, g),
                    ),
            ),

            RightInspectorDrawerShell(
              open: drawerOpen,
              child: selectedEvent == null
                  ? const SizedBox.shrink()
                  : _TimelineEventInspector(
                      event: selectedEvent,
                      navList: _drawerNavigationList(data),
                      matcher: matcher,
                      runtimeResolver: runtimeResolver,
                      onClose: () => setState(() => _selectedEventId = null),
                      onStep: (nextEvent) => _selectEvent(data, nextEvent),
                      onOpenSource: (src) => _openSource(
                          context, selectedEvent, src, runtimeResolver,),
                      onAskAi: () =>
                          openAskWithTimelineDraft(context, ref, selectedEvent),
                      onAddToBoard: () =>
                          _pinTimelineEventToBoard(selectedEvent),
                      beforePortraitNavigate: () {
                        SystemChrome.setPreferredOrientations(const []);
                        SystemChrome.setEnabledSystemUIMode(
                          SystemUiMode.edgeToEdge,
                        );
                      },
                    ),
            ),

            if (_searchOpen)
              GraphSearchOverlay(
                hint: '搜索年表事件、年份、角色或出处…',
                onQuery: (q) {
                  final words = searchWords(q);
                  return [
                    for (final e in data.events)
                      if (words.every(
                        (w) =>
                            e.content.contains(w) ||
                            e.where.contains(w) ||
                            e.sources.any((s) => s.label.contains(w)),
                      ))
                        GraphSearchResult(
                          id: e.id,
                          title: e.content.split('\n').first,
                          subtitle: e.where,
                        ),
                  ];
                },
                onSelect: (hit) {
                  final ev = data.byId(hit.id);
                  if (ev != null) _selectEvent(data, ev);
                },
                onClose: () => setState(() => _searchOpen = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroViewport(TerraTimeline data, HexMacroGraphData layout) {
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
      key: const ValueKey('timeline-macro-viewport'),
      onRotate: () => _centerMacro(data, animate: false),
      camera: _camera,
      worldSize: layout.worldSize,
      hexRadius: layout.radius,
      hexOrigin: layout.origin,
      onTapBlank: () => setState(() => _hudHidden = !_hudHidden),
      onDoubleTapReset: () => _centerMacro(data, animate: true),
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
          key: ValueKey('macro-cluster-${c.id}'),
          title: c.title,
          subtitle: c.subtitle,
          count: c.count,
          accentColor: c.strokeColor,
          badgeText: c.badgeText,
          large: c.largeLabel,
          compact: c.compactLabel,
          dimmed: c.isDimmed,
          onTap: () => _enterGroup(data, c.id),
        );
      },
    );
  }

  Widget _buildMicroViewport(
    TerraTimeline data,
    HexMicroGraphData layout,
    List<TimelineEvent> events,
  ) {
    final byId = {for (final e in events) e.id: e};
    final itemBounds = [for (final n in layout.nodes) n.cardBounds];
    return HexGraphViewport(
      key: ValueKey('timeline-micro-viewport-${_activeGroup ?? ''}'),
      camera: _camera,
      worldSize: layout.worldSize,
      hexRadius: layout.radius,
      hexOrigin: layout.origin,
      revealNodes: true,
      onRotate: () {
        if (events.isNotEmpty) {
          _focusMicroNode(
            data,
            _selectedEventId ?? events.first.id,
            drawerOpen: _selectedEventId != null,
            animate: false,
          );
        }
      },
      onTapBlank: () => setState(() => _hudHidden = !_hudHidden),
      extraRightPad: _selectedEventId != null ? 368.0 : 0.0,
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
        final ev = byId[spec.id]!;
        return _TimelineMicroCard(
          key: ValueKey('micro-node-${spec.id}'),
          spec: spec,
          event: ev,
          onTap: () => _selectEvent(data, ev),
        );
      },
    );
  }

  /// Portrait fallback view following the user's Light/Dark app theme,
  /// upgraded with the same full hybrid source resolver links.
  Widget _buildPortraitFallback(BuildContext context, TerraTimeline data) {
    final theme = ref.watch(themeProvider);
    final runtimeResolver =
        ref.watch(terraTimelineResolverProvider).valueOrNull;
    final names = ref.watch(highlightNamesProvider).valueOrNull;
    final matcher =
        names != null && names.isNotEmpty ? SpeakerMatcher(names) : null;
    final scopedSet = _scopedIds?.toSet();
    final baseEvents = scopedSet == null
        ? data.events
        : [
            for (final e in data.events)
              if (scopedSet.contains(e.id)) e,
          ];
    final groups = <String, int>{};
    for (final e in baseEvents) {
      groups.update(timelineGroupOf(e), (n) => n + 1, ifAbsent: () => 1);
    }
    final activePortraitGroup =
        _portraitGroup != null && groups.containsKey(_portraitGroup)
            ? _portraitGroup
            : null;
    if (_lastVisibleEra != activePortraitGroup) {
      _lastVisibleEra = activePortraitGroup;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final selected = _eraKey.currentContext;
        if (selected != null) {
          Scrollable.ensureVisible(selected, alignment: 0.5);
        }
      });
    }
    final words = searchWords(_portraitQuery);
    final shown = [
      for (final e in baseEvents)
        if ((activePortraitGroup == null ||
                timelineGroupOf(e) == activePortraitGroup) &&
            words.every(
              (w) =>
                  e.content.contains(w) ||
                  e.where.contains(w) ||
                  e.sources.any((s) => s.label.contains(w)),
            ))
          e,
    ];

    final items = <Object>[];
    String? last;
    for (final e in shown) {
      final g = timelineGroupOf(e);
      if (g != last) {
        items.add(g);
        last = g;
      }
      items.add(e);
    }

    // Anchor a deep link without building every preceding variable-height row.
    final target = items
        .indexWhere((it) => it is TimelineEvent && it.id == _selectedEventId);
    final start = target > 1 && words.isEmpty ? target : 0;
    Widget eventRow(TimelineEvent event) => _PortraitEventTile(
          key: ValueKey('portrait-${event.id}'),
          event: event,
          marked: event.id == _selectedEventId,
          words: words,
          theme: theme,
          matcher: matcher,
          runtimeResolver: runtimeResolver,
          onOpenSource: (source) =>
              _openSource(context, event, source, runtimeResolver),
        );

    Widget buildItem(int i) {
      final it = items[i];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: it is String
            ? GroupHeading(title: it, count: groups[it])
            : eventRow(it as TimelineEvent),
      );
    }

    return LibraryScaffold(
      title: context.t.terraTimelineTitle,
      actions: [
        SquareIconButton(
          icon: Icons.screen_rotation_sharp,
          tooltip: '切换横屏图谱',
          onPressed: () {
            _lastVisibleEra = null;
            if (activePortraitGroup == null) {
              _exitToMacro(data);
            } else {
              final focus =
                  shown.where((e) => e.id == _selectedEventId).firstOrNull;
              _enterGroup(data, activePortraitGroup, selectEventId: focus?.id);
            }
            setState(() => _landscapeMode = true);
          },
        ),
      ],
      body: Column(
        children: [
          if (scopedSet != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '筛选：${_scopeLabel ?? '关联事件'}（${baseEvents.length} 条）',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.ui(13, weight: 700, color: theme.trace),
                    ),
                  ),
                  AppButton(
                    '显示全部',
                    small: true,
                    kind: ButtonKind.quiet,
                    onPressed: () => setState(() {
                      _scopedIds = null;
                      _scopeLabel = null;
                      _portraitGroup = null;
                    }),
                  ),
                ],
              ),
            ),
          FilterField(
            controller: _filterController,
            hint: context.t.terraTimelineFilterHint,
            onChanged: (v) {
              _portraitDebounce?.cancel();
              _portraitDebounce = Timer(
                const Duration(milliseconds: 250),
                () => setState(() => _portraitQuery = v),
              );
            },
          ),
          SizedBox(
            height: 52,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final group in <String?>[null, ...groups.keys])
                    Padding(
                      key: group == activePortraitGroup ? _eraKey : null,
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterBlock(
                        label: group ?? context.t.libraryAllEntries,
                        count:
                            group == null ? baseEvents.length : groups[group],
                        selected: activePortraitGroup == group,
                        onTap: () => setState(() => _portraitGroup = group),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? LibraryMessage(
                    icon: Icons.search_off_sharp,
                    title: context.t.libraryNoResults,
                  )
                : CustomScrollView(
                    key: ValueKey((activePortraitGroup, _portraitQuery, start)),
                    center: const ValueKey('timeline-start'),
                    slivers: [
                      if (start > 0)
                        SliverList.builder(
                          itemCount: start,
                          itemBuilder: (_, i) => buildItem(start - i - 1),
                        ),
                      SliverList.builder(
                        key: const ValueKey('timeline-start'),
                        itemCount: items.length - start,
                        itemBuilder: (_, i) => buildItem(start + i),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                            height: 24 + MediaQuery.paddingOf(context).bottom,),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _pinTimelineEventToBoard(TimelineEvent event) async {
    final draft = EvidenceNode(
      id: generateEvidenceId('en'),
      boardId: '',
      kind: EvidenceNodeKind.timeline,
      title: event.where.trim().isNotEmpty ? event.where.trim() : event.era,
      subtitle: [
        event.timeLabel ?? timelineGroupOf(event),
        if (event.parallel) context.t.terraTimelineParallel,
      ].join(' · '),
      snippet: event.content.trim(),
      ref: 'record:${event.id}',
      timelineEventId: event.id,
      yearFrom: event.yearFrom,
      yearTo: event.yearTo,
      isParallel: event.parallel,
      verdict: EvidenceVerdict.verified,
      isPlaced: false,
      createdAt: DateTime.now(),
    );
    await showPinToEvidenceBoardSheet(context, ref, draftNode: draft);
  }
}

class _TimelineArtActions extends ConsumerWidget {
  const _TimelineArtActions(this.event, {this.portrait = false});
  final TimelineEvent event;
  final bool portrait;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shot = ref.watch(timelineArtProvider).valueOrNull?[event.id];
    final preview = portrait
        ? ref.watch(visibleTimelineArtProvider(event.id)).valueOrNull
        : null;
    Future<void> save(StoryArtShot? choice) async {
      try {
        await ref.read(timelineArtProvider.notifier).assign(event.id, choice);
      } catch (_) {
        if (context.mounted) showToast(context, '图片设置保存失败，请重试');
      }
    }

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (preview != null)
          SizedBox(
            width: 44,
            height: 44,
            child: StoryArtComposite(preview, fit: BoxFit.cover),
          ),
        AppButton(
          shot == null ? '设置节点图片' : '更换节点图片',
          icon: Icons.image_sharp,
          kind: ButtonKind.quiet,
          small: true,
          onPressed: () async {
            final choice = await pushSubpageFromGraph(
              context,
              smoothPageRoute<StoryArtShot>(
                builder: (_) =>
                    const StoryArtGalleryPage(pickTimelineArt: true),
              ),
            );
            if (choice != null && context.mounted) await save(choice);
          },
        ),
        if (shot != null)
          AppButton(
            '恢复文字',
            small: true,
            kind: ButtonKind.quiet,
            onPressed: () => save(null),
          ),
      ],
    );
  }
}

class _TimelineMicroCard extends ConsumerWidget {
  const _TimelineMicroCard({
    super.key,
    required this.spec,
    required this.event,
    required this.onTap,
  });

  final MicroNodeSpec spec;
  final TimelineEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb = ref.watch(visibleTimelineArtProvider(event.id)).valueOrNull;
    return CompactSquareNodeTile(
      spec: spec,
      artwork:
          thumb == null ? null : StoryArtComposite(thumb, fit: BoxFit.cover),
      onTap: onTap,
    );
  }
}

class _TimelineEventInspector extends ConsumerWidget {
  const _TimelineEventInspector({
    required this.event,
    required this.navList,
    required this.matcher,
    required this.runtimeResolver,
    required this.onClose,
    required this.onStep,
    required this.onOpenSource,
    required this.onAskAi,
    required this.onAddToBoard,
    required this.beforePortraitNavigate,
  });

  final TimelineEvent event;
  final List<TimelineEvent> navList;
  final SpeakerMatcher? matcher;
  final TerraTimelineSourceResolver? runtimeResolver;
  final VoidCallback onClose;
  final ValueChanged<TimelineEvent> onStep;
  final ValueChanged<TimelineSource> onOpenSource;
  final VoidCallback onAskAi;
  final VoidCallback onAddToBoard;
  final VoidCallback beforePortraitNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final idx = navList.indexWhere((e) => e.id == event.id);
    final hasPrev = idx > 0;
    final hasNext = idx >= 0 && idx + 1 < navList.length;

    final thumb = ref.watch(visibleTimelineArtProvider(event.id)).valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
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
                  child: StoryArtComposite(thumb, fit: BoxFit.cover),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          color: theme.trace,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          child: Text(
                            event.timeLabel ?? timelineGroupOf(event),
                            style: sairaStyle(
                              size: 12,
                              weight: 700,
                              color: theme.onAccent,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            event.parallel ? '平行世界' : timelineGroupOf(event),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: sairaStyle(
                              size: 12,
                              weight: 600,
                              color: theme.textSecondary,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      event.where,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 13.5,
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

        // Scrollable event body & linked sources
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EvidenceSource(
                        LibraryRef.record(event.id),
                        [
                          context.t.terraTimelineTitle,
                          event.heading ?? event.era,
                          if (event.timeLabel != null) event.timeLabel!,
                        ].join(' · '),
                        'timeline',)
                    .unit(
                  event.content,
                  matcher != null
                      ? NameLinkedText(
                          event.content,
                          matcher: matcher,
                          style: readingStyle(theme, size: 13.5)
                              .copyWith(height: 1.55),
                          underline: theme.accentPrimary,
                          onName: (name, anchor) => showPortraitPreview(
                            context,
                            speaker: name,
                            origin: PortraitOrigin.materials,
                            anchor: anchor,
                            beforeNavigate: beforePortraitNavigate,
                          ),
                          onHold: null,
                        )
                      : Text(
                          event.content,
                          style: readingStyle(theme, size: 13.5)
                              .copyWith(height: 1.55),
                        ),
                ),
                _TimelineArtActions(event),
                if (event.sources.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '知识库出处（${event.sources.length} 条）',
                    style: sairaStyle(
                      size: 12,
                      weight: 700,
                      color: theme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final src in event.sources) ...[
                    _InspectorSourceRow(
                      source: src,
                      resolved: src.resolvedLink ??
                          runtimeResolver?.resolve(src.label, src.target),
                      theme: theme,
                      onTap: () => onOpenSource(src),
                    ),
                    const SizedBox(height: 5),
                  ],
                ],
              ],
            ),
          ),
        ),

        // Footer: Ask AI + Add to Evidence Board + < index/total >
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            color: const Color(0xFF111317),
            border: Border(top: BorderSide(color: theme.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppButton(
                        '问 AI',
                        small: true,
                        kind: ButtonKind.normal,
                        icon: Icons.chat_sharp,
                        onPressed: onAskAi,
                      ),
                      const SizedBox(width: 6),
                      AppButton(
                        context.t.evidenceAddToBoard,
                        key: const ValueKey('timeline-add-to-board'),
                        small: true,
                        kind: ButtonKind.normal,
                        icon: Icons.push_pin_sharp,
                        onPressed: onAddToBoard,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: '上一条事件',
                child: PressBuilder(
                  enabled: hasPrev,
                  builder: (_, pressed) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: hasPrev
                        ? withHaptic(() => onStep(navList[idx - 1]))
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
                '${idx >= 0 ? idx + 1 : 1}/${navList.length}',
                style: sairaStyle(
                  size: 12,
                  weight: 600,
                  color: theme.textSecondary,
                  tabular: true,
                ),
              ),
              Tooltip(
                message: '下一条事件',
                child: PressBuilder(
                  enabled: hasNext,
                  builder: (_, pressed) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: hasNext
                        ? withHaptic(() => onStep(navList[idx + 1]))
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

class _InspectorSourceRow extends StatelessWidget {
  const _InspectorSourceRow({
    required this.source,
    required this.resolved,
    required this.theme,
    required this.onTap,
  });

  final TimelineSource source;
  final ResolvedTimelineLink? resolved;
  final AppThemeTokens theme;
  final VoidCallback onTap;

  String get _kindBadge {
    final r = resolved;
    if (r == null) return '文本';
    return switch (r.kind) {
      TimelineLinkKind.story => source.label.contains('密录') ? '密录' : '剧情',
      TimelineLinkKind.entry => r.id.startsWith('operator:')
          ? '干员'
          : (r.id.startsWith('module:')
              ? '模组'
              : (r.id.startsWith('roguelike_')
                  ? '肉鸽'
                  : (r.id.startsWith('sandbox_') ? '生息' : '资料'))),
      TimelineLinkKind.collection => '故事集',
      TimelineLinkKind.material => '大地巡旅',
      TimelineLinkKind.wiki => 'Wiki',
      TimelineLinkKind.url => '外链',
    };
  }

  @override
  Widget build(BuildContext context) {
    final clickable = resolved != null;
    final primary = resolved?.kind == TimelineLinkKind.story ||
        resolved?.kind == TimelineLinkKind.material;

    final row = Container(
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF20242B),
        border: Border.all(
          color: primary ? theme.trace : theme.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            color: primary ? theme.trace : const Color(0xFF343A44),
            child: Text(
              _kindBadge,
              style: sairaStyle(
                size: 12,
                weight: 700,
                color: primary ? theme.onAccent : const Color(0xFFEDEDED),
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              source.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sairaStyle(
                size: 12.5,
                weight: 600,
                color: clickable ? theme.textPrimary : theme.textMuted,
                height: 1.2,
              ),
            ),
          ),
          if (clickable)
            Icon(
              resolved!.kind == TimelineLinkKind.url ||
                      resolved!.kind == TimelineLinkKind.wiki
                  ? Icons.open_in_new_sharp
                  : Icons.chevron_right_sharp,
              size: 16,
              color: theme.textMuted,
            ),
        ],
      ),
    );

    if (!clickable) return row;
    return PressBuilder(
      builder: (_, pressed) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        child: Stack(
          children: [
            row,
            if (pressed)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF).withValues(alpha: 0.08),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScopeFilterBanner extends StatelessWidget {
  const _ScopeFilterBanner({
    required this.label,
    required this.onClear,
  });

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      color: const Color(0xFF0C7EA8),
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: sairaStyle(
              size: 12,
              weight: 700,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          Tooltip(
            message: '清除筛选',
            child: PressBuilder(
              builder: (_, __) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: withHaptic(onClear),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.close_sharp,
                    size: 16,
                    color: Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroEraScrubber extends StatelessWidget {
  const _MacroEraScrubber({
    required this.groups,
    required this.highlighted,
    required this.onSelect,
  });

  final List<String> groups;
  final Set<String>? highlighted;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      color: const Color(0xFF141518).withValues(alpha: 0.86),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: groups.length,
        separatorBuilder: (_, __) => Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 1,
            height: 12,
            color: const Color(0xFF4B5563),
          ),
        ),
        itemBuilder: (_, i) {
          final g = groups[i];
          final hi = highlighted?.contains(g) ?? false;
          return PressBuilder(
            builder: (_, __) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: withHaptic(() => onSelect(g)),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                color: hi ? const Color(0xFF0BA0D0) : Colors.transparent,
                child: Text(
                  g,
                  style: sairaStyle(
                    size: 12,
                    weight: hi ? 800 : 600,
                    color:
                        hi ? const Color(0xFF0D0D0D) : const Color(0xFFD1D5DB),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PortraitEventTile extends StatelessWidget {
  const _PortraitEventTile({
    super.key,
    required this.event,
    required this.marked,
    required this.words,
    required this.theme,
    required this.matcher,
    required this.runtimeResolver,
    required this.onOpenSource,
  });

  final TimelineEvent event;
  final bool marked;
  final List<String> words;
  final AppThemeTokens theme;
  final SpeakerMatcher? matcher;
  final TerraTimelineSourceResolver? runtimeResolver;
  final ValueChanged<TimelineSource> onOpenSource;

  @override
  Widget build(BuildContext context) {
    final label = event.timeLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: theme.surfaceElevated,
            border: Border(
              left: BorderSide(
                color: marked ? theme.trace : theme.divider,
                width: marked ? 3 : 1,
              ),
            ),
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: SearchMarks(
            words: words,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((label != null && label != event.heading) || event.parallel)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (label != null && label != event.heading)
                          IndexTag(label, quiet: true),
                        if (event.parallel)
                          AccentPill(
                            context.t.terraTimelineParallel,
                            muted: true,
                          ),
                      ],
                    ),
                  ),
                EvidenceSource(
                        LibraryRef.record(event.id),
                        [
                          context.t.terraTimelineTitle,
                          event.heading ?? event.era,
                          if (event.timeLabel != null) event.timeLabel!,
                        ].join(' · '),
                        'timeline',)
                    .unit(
                  event.content,
                  matcher != null && words.isEmpty
                      ? NameLinkedText(
                          event.content,
                          matcher: matcher,
                          style: readingStyle(theme, size: 15),
                          underline: theme.accentPrimary,
                          onName: (name, anchor) => showPortraitPreview(
                            context,
                            speaker: name,
                            origin: PortraitOrigin.materials,
                            anchor: anchor,
                          ),
                          onHold: null,
                        )
                      : MarkedText(event.content,
                          style: readingStyle(theme, size: 15),),
                ),
                _TimelineArtActions(event, portrait: true),
                if (event.sources.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final s in event.sources)
                    if ((s.resolvedLink ??
                            runtimeResolver?.resolve(s.label, s.target)) !=
                        null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AppButton(
                          s.label,
                          small: true,
                          kind: ButtonKind.quiet,
                          icon: Icons.chevron_right_sharp,
                          onPressed: () => onOpenSource(s),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: MarkedText(
                          s.label,
                          style: theme.text(
                            13,
                            color: theme.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
