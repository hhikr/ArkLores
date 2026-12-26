/// Riverpod state management for the Evidence Board Hub and active board
/// controller with a 50-step Undo/Redo command history, automatic consistency
/// sentinel recomputation, Offline Canon Radar leads, and SQLite persistence.
library;

import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/library/hex_graph/hex_geometry.dart';
import '../userdata/user_data_provider.dart';
import '../userdata/user_data_store.dart';
import 'evidence_auto_flow.dart';
import 'evidence_board_models.dart';
import 'evidence_consistency.dart';
import 'evidence_hex_layout.dart';
import 'evidence_importers.dart';
import 'evidence_share.dart';

/// Maximum number of Undo/Redo snapshots retained in memory per open board.
const int maxEvidenceUndoSteps = 50;

const Object _unsetState = Object();

/// Lists all Evidence Boards with live node, edge, conflict, and unplaced counts.
final evidenceBoardsProvider =
    AsyncNotifierProvider<EvidenceBoardsNotifier, List<EvidenceBoardSummary>>(
  EvidenceBoardsNotifier.new,
);

/// Active Evidence Board controller keyed by `boardId`.
final evidenceBoardControllerProvider = AsyncNotifierProvider.autoDispose
    .family<EvidenceBoardController, EvidenceBoardState, String>(
  EvidenceBoardController.new,
);

/// Nodes across all boards citing [ref] (for bidirectional cited-line markers).
final boardNodesByRefProvider = FutureProvider.autoDispose
    .family<List<({EvidenceBoard board, EvidenceNode node})>, String>(
        (ref, sourceRef) async {
  final store = await ref.watch(userDataStoreProvider.future);
  return store.findBoardNodesByRef(sourceRef);
});

/// Hub-level operations across all Evidence Boards.
class EvidenceBoardsNotifier extends AsyncNotifier<List<EvidenceBoardSummary>> {
  @override
  Future<List<EvidenceBoardSummary>> build() async {
    final store = await ref.watch(userDataStoreProvider.future);
    return store.listEvidenceBoards();
  }

  Future<void> refresh() async {
    final store = await ref.read(userDataStoreProvider.future);
    state = AsyncValue.data(await store.listEvidenceBoards());
  }

  /// Creates a new board from one of the generic templates (`blank`,
  /// `corroboration`, `timeline_audit`, `identity_compare`) and persists it.
  Future<EvidenceBoardSnapshot> createBoard({
    required String title,
    String subtitle = '',
    String gameScope = 'all',
    String templateKey = 'blank',
  }) async {
    final base = buildStarterTemplate(templateKey, title: title);
    final customized = base.copyWith(
      board: base.board.copyWith(
        subtitle: subtitle.trim().isEmpty ? base.board.subtitle : subtitle.trim(),
        gameScope: gameScope,
      ),
    );
    return createFromSnapshot(customized);
  }

  /// Persists a pre-built [EvidenceBoardSnapshot] and refreshes the Hub list.
  Future<EvidenceBoardSnapshot> createFromSnapshot(
    EvidenceBoardSnapshot snapshot,
  ) async {
    final store = await ref.read(userDataStoreProvider.future);
    await store.saveEvidenceBoardSnapshot(snapshot);
    await refresh();
    _invalidateRefsForNodes(snapshot.nodes);
    return snapshot;
  }

  /// Zero-token synthesis of a board directly from an AI answer markdown string.
  Future<EvidenceBoardSnapshot> createFromAiAnswer({
    required String title,
    required String renderedMarkdown,
    String? question,
  }) async {
    final snap = buildBoardFromAiAnswer(
      title: title,
      renderedMarkdown: renderedMarkdown,
      question: question,
    );
    return createFromSnapshot(snap);
  }

  /// Batch-imports bookmarks into a new grouped Evidence Board.
  Future<EvidenceBoardSnapshot> createFromBookmarks({
    required String title,
    required List<BookmarkEntry> bookmarks,
    Map<String, String>? folderNames,
  }) async {
    final snap = buildBoardFromBookmarks(
      title: title,
      bookmarks: bookmarks,
      folderNames: folderNames,
    );
    return createFromSnapshot(snap);
  }

  /// Imports a `.arkboard.json` package with freshly generated IDs.
  Future<EvidenceBoardSnapshot> importFromArkboardJson(String jsonStr) async {
    final snap = importBoardFromArkboardJson(jsonStr);
    return createFromSnapshot(snap);
  }

  /// Deep-clones an existing board with fresh IDs and saves the copy.
  Future<EvidenceBoardSnapshot?> duplicateBoard(
    String boardId, {
    String? newTitle,
  }) async {
    final store = await ref.read(userDataStoreProvider.future);
    final original = await store.loadEvidenceBoard(boardId);
    if (original == null) return null;
    final cloned = importBoardFromArkboardJson(
      exportBoardToArkboardJson(original),
    );
    final renamed = cloned.copyWith(
      board: cloned.board.copyWith(
        title: newTitle?.trim().isNotEmpty == true
            ? newTitle!.trim()
            : '${original.board.title}（副本）',
      ),
    );
    return createFromSnapshot(renamed);
  }

  /// Renames an existing board without altering its nodes or edges.
  Future<void> renameBoard(
    String boardId, {
    required String title,
    String? subtitle,
  }) async {
    final store = await ref.read(userDataStoreProvider.future);
    final existing = await store.loadEvidenceBoard(boardId);
    if (existing == null) return;
    await store.upsertEvidenceBoard(
      existing.board.copyWith(
        title: title.trim().isEmpty ? existing.board.title : title.trim(),
        subtitle: subtitle ?? existing.board.subtitle,
      ),
    );
    await refresh();
    _invalidateRefsForNodes(existing.nodes);
  }

  /// Permanently deletes a board and all its clusters/nodes/edges/steps.
  Future<void> deleteBoard(String boardId) async {
    final store = await ref.read(userDataStoreProvider.future);
    final existing = await store.loadEvidenceBoard(boardId);
    await store.deleteEvidenceBoard(boardId);
    await refresh();
    if (existing != null) {
      _invalidateRefsForNodes(existing.nodes);
    }
  }

  void _invalidateRefsForNodes(Iterable<EvidenceNode> nodes) {
    final refs = {
      for (final n in nodes)
        if (n.ref.trim().isNotEmpty) n.ref.trim(),
    };
    for (final sourceRef in refs) {
      ref.invalidate(boardNodesByRefProvider(sourceRef));
    }
  }

  /// Appends a captured node to [boardId] (typically into the Unplaced Tray
  /// with `isPlaced: false`) and invalidates live board/ref providers.
  Future<EvidenceNode> appendNodeToBoard(
    String boardId,
    EvidenceNode node,
  ) async {
    final store = await ref.read(userDataStoreProvider.future);
    final saved = await store.appendNodeToBoard(boardId, node);
    await refresh();
    ref.invalidate(evidenceBoardControllerProvider(boardId));
    if (saved.ref.trim().isNotEmpty) {
      ref.invalidate(boardNodesByRefProvider(saved.ref.trim()));
    }
    return saved;
  }
}

/// Complete reactive state of one open Evidence Board.
class EvidenceBoardState {
  const EvidenceBoardState({
    required this.snapshot,
    this.canUndo = false,
    this.canRedo = false,
    this.selectedNodeIds = const {},
    this.selectedEdgeId,
    this.linkSourceNodeId,
    this.spotlightNodeId,
    this.filter = const EvidenceFilterState(),
    this.contradictions = const [],
    this.canonLeads = const [],
    this.isMultiSelectMode = false,
  });

  final EvidenceBoardSnapshot snapshot;
  final bool canUndo;
  final bool canRedo;
  final Set<String> selectedNodeIds;
  final String? selectedEdgeId;

  /// Non-null while Two-Tap Link Mode is active.
  final String? linkSourceNodeId;

  /// Non-null while Subgraph Spotlight is isolating a node's causal neighborhood.
  final String? spotlightNodeId;
  final EvidenceFilterState filter;
  final List<EvidenceContradiction> contradictions;
  final List<EvidenceCanonLead> canonLeads;
  final bool isMultiSelectMode;

  bool get isLinkMode => linkSourceNodeId != null;

  bool get hasCustomSteps => snapshot.steps.isNotEmpty;

  /// Returns custom user steps if saved, otherwise zero-config auto-flow steps.
  List<EvidenceStep> get effectiveSteps => snapshot.steps.isNotEmpty
      ? snapshot.steps
      : compileAutoFlowSteps(snapshot);

  /// Edge IDs that either have `kind == contradicts` or triggered a local
  /// timeline/worldline warning.
  Set<String> get conflictingEdgeIds => {
        for (final e in snapshot.edges)
          if (e.kind == EvidenceEdgeKind.contradicts) e.id,
        for (final c in contradictions) c.edgeId,
      };

  /// Node IDs incident to any conflicting edge.
  Set<String> get conflictingNodeIds {
    final edgeIds = conflictingEdgeIds;
    return {
      for (final e in snapshot.edges)
        if (edgeIds.contains(e.id)) ...[e.fromNodeId, e.toNodeId],
    };
  }

  /// Active filter matches (all nodes when [filter.isActive] is false).
  Set<String> get filteredNodeIds => filter.isActive
      ? filter.matchingNodeIds(
          snapshot,
          conflictingNodeIds: conflictingNodeIds,
        )
      : {for (final n in snapshot.nodes) n.id};

  /// Nodes illuminated by Subgraph Spotlight (anchor + full upstream/downstream
  /// directed causal chain + 1-hop undirected neighbors).
  Set<String> get spotlightNodeIds {
    final anchor = spotlightNodeId;
    if (anchor == null || snapshot.nodeById(anchor) == null) return const {};

    final visited = <String>{anchor};
    final outgoing = <String, List<String>>{};
    final incoming = <String, List<String>>{};

    for (final e in snapshot.edges) {
      (outgoing[e.fromNodeId] ??= []).add(e.toNodeId);
      (incoming[e.toNodeId] ??= []).add(e.fromNodeId);
    }

    // Walk full downstream and upstream chains independently so we isolate the
    // causal corridor passing through `anchor` without leaking unrelated branches.
    void walk(Map<String, List<String>> adj) {
      final queue = Queue<String>()..add(anchor);
      final seen = <String>{anchor};
      while (queue.isNotEmpty) {
        final cur = queue.removeFirst();
        for (final next in adj[cur] ?? const <String>[]) {
          if (seen.add(next)) {
            visited.add(next);
            queue.add(next);
          }
        }
      }
    }

    walk(outgoing);
    walk(incoming);
    return visited;
  }

  /// Edges whose endpoints are both illuminated by Subgraph Spotlight.
  Set<String> get spotlightEdgeIds {
    final nodes = spotlightNodeIds;
    if (nodes.isEmpty) return const {};
    return {
      for (final e in snapshot.edges)
        if (nodes.contains(e.fromNodeId) && nodes.contains(e.toNodeId)) e.id,
    };
  }

  EvidenceBoardState copyWith({
    EvidenceBoardSnapshot? snapshot,
    bool? canUndo,
    bool? canRedo,
    Set<String>? selectedNodeIds,
    Object? selectedEdgeId = _unsetState,
    Object? linkSourceNodeId = _unsetState,
    Object? spotlightNodeId = _unsetState,
    EvidenceFilterState? filter,
    List<EvidenceContradiction>? contradictions,
    List<EvidenceCanonLead>? canonLeads,
    bool? isMultiSelectMode,
  }) =>
      EvidenceBoardState(
        snapshot: snapshot ?? this.snapshot,
        canUndo: canUndo ?? this.canUndo,
        canRedo: canRedo ?? this.canRedo,
        selectedNodeIds: selectedNodeIds ?? this.selectedNodeIds,
        selectedEdgeId: identical(selectedEdgeId, _unsetState)
            ? this.selectedEdgeId
            : selectedEdgeId as String?,
        linkSourceNodeId: identical(linkSourceNodeId, _unsetState)
            ? this.linkSourceNodeId
            : linkSourceNodeId as String?,
        spotlightNodeId: identical(spotlightNodeId, _unsetState)
            ? this.spotlightNodeId
            : spotlightNodeId as String?,
        filter: filter ?? this.filter,
        contradictions: contradictions ?? this.contradictions,
        canonLeads: canonLeads ?? this.canonLeads,
        isMultiSelectMode: isMultiSelectMode ?? this.isMultiSelectMode,
      );
}

/// Manages one open Evidence Board with a 50-step immutable Undo/Redo stack,
/// automatic contradiction & Canon Radar recomputation, and SQLite persistence.
class EvidenceBoardController
    extends AutoDisposeFamilyAsyncNotifier<EvidenceBoardState, String> {
  final List<EvidenceBoardSnapshot> _undoStack = [];
  final List<EvidenceBoardSnapshot> _redoStack = [];
  List<BookmarkEntry> _cachedBookmarks = const [];

  @override
  Future<EvidenceBoardState> build(String arg) async {
    _undoStack.clear();
    _redoStack.clear();
    final store = await ref.watch(userDataStoreProvider.future);
    final loaded = await store.loadEvidenceBoard(arg);
    if (loaded == null) {
      throw StateError('Evidence board not found: $arg');
    }
    _cachedBookmarks = await store.allBookmarks();
    return _buildState(loaded);
  }

  EvidenceBoardState _buildState(
    EvidenceBoardSnapshot snapshot, {
    EvidenceBoardState? previous,
  }) {
    final nodeIds = {for (final n in snapshot.nodes) n.id};
    final edgeIds = {for (final e in snapshot.edges) e.id};

    final keptSelection = previous == null
        ? const <String>{}
        : previous.selectedNodeIds.where(nodeIds.contains).toSet();
    final keptEdge =
        previous?.selectedEdgeId != null &&
                edgeIds.contains(previous!.selectedEdgeId)
            ? previous.selectedEdgeId
            : null;
    final keptLinkSource =
        previous?.linkSourceNodeId != null &&
                nodeIds.contains(previous!.linkSourceNodeId)
            ? previous.linkSourceNodeId
            : null;
    final keptSpotlight =
        previous?.spotlightNodeId != null &&
                nodeIds.contains(previous!.spotlightNodeId)
            ? previous.spotlightNodeId
            : null;

    return EvidenceBoardState(
      snapshot: snapshot,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      selectedNodeIds: keptSelection,
      selectedEdgeId: keptEdge,
      linkSourceNodeId: keptLinkSource,
      spotlightNodeId: keptSpotlight,
      filter: previous?.filter ?? const EvidenceFilterState(),
      contradictions: detectContradictions(snapshot),
      canonLeads: findRelatedBookmarkLeads(snapshot, _cachedBookmarks),
      isMultiSelectMode: previous?.isMultiSelectMode ?? false,
    );
  }

  Future<void> _commitMutation(
    EvidenceBoardSnapshot Function(EvidenceBoardSnapshot current) transform, {
    bool recordUndo = true,
  }) async {
    final currentState = state.valueOrNull;
    if (currentState == null) return;

    final now = DateTime.now();
    final mutated = transform(currentState.snapshot);
    final stamped = mutated.copyWith(
      board: mutated.board.copyWith(updatedAt: now),
    );

    if (recordUndo) {
      _undoStack.add(currentState.snapshot);
      if (_undoStack.length > maxEvidenceUndoSteps) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }

    state = AsyncValue.data(_buildState(stamped, previous: currentState));
    await _persistSnapshot(stamped, previous: currentState.snapshot);
  }

  Future<void> _persistSnapshot(
    EvidenceBoardSnapshot snapshot, {
    EvidenceBoardSnapshot? previous,
  }) async {
    final store = await ref.read(userDataStoreProvider.future);
    await store.saveEvidenceBoardSnapshot(snapshot);
    ref.invalidate(evidenceBoardsProvider);
    for (final sourceRef in _affectedSourceRefs(snapshot, previous)) {
      ref.invalidate(boardNodesByRefProvider(sourceRef));
    }
  }

  Set<String> _affectedSourceRefs(
    EvidenceBoardSnapshot next,
    EvidenceBoardSnapshot? previous,
  ) {
    if (previous == null || previous.board.title != next.board.title) {
      return {
        for (final n in next.nodes)
          if (n.ref.trim().isNotEmpty) n.ref.trim(),
        if (previous != null)
          for (final n in previous.nodes)
            if (n.ref.trim().isNotEmpty) n.ref.trim(),
      };
    }
    final prevById = previous.nodesById;
    final nextById = next.nodesById;
    final affected = <String>{};
    for (final n in next.nodes) {
      final old = prevById[n.id];
      if (old == null ||
          old.ref.trim() != n.ref.trim() ||
          old.title != n.title ||
          old.lineStart != n.lineStart ||
          old.lineEnd != n.lineEnd ||
          old.snippet != n.snippet ||
          old.kind != n.kind ||
          old.verdict != n.verdict) {
        if (n.ref.trim().isNotEmpty) affected.add(n.ref.trim());
        if (old != null && old.ref.trim().isNotEmpty) {
          affected.add(old.ref.trim());
        }
      }
    }
    for (final old in previous.nodes) {
      if (!nextById.containsKey(old.id) && old.ref.trim().isNotEmpty) {
        affected.add(old.ref.trim());
      }
    }
    return affected;
  }

  // ─── Undo / Redo ────────────────────────────────────────────────

  /// Reverts the last mutation (up to 50 steps) and persists immediately.
  Future<bool> undo() async {
    final currentState = state.valueOrNull;
    if (currentState == null || _undoStack.isEmpty) return false;

    final previousSnapshot = _undoStack.removeLast();
    _redoStack.add(currentState.snapshot);
    if (_redoStack.length > maxEvidenceUndoSteps) {
      _redoStack.removeAt(0);
    }

    state =
        AsyncValue.data(_buildState(previousSnapshot, previous: currentState));
    await _persistSnapshot(previousSnapshot, previous: currentState.snapshot);
    return true;
  }

  /// Re-applies the last undone mutation and persists immediately.
  Future<bool> redo() async {
    final currentState = state.valueOrNull;
    if (currentState == null || _redoStack.isEmpty) return false;

    final nextSnapshot = _redoStack.removeLast();
    _undoStack.add(currentState.snapshot);
    if (_undoStack.length > maxEvidenceUndoSteps) {
      _undoStack.removeAt(0);
    }

    state = AsyncValue.data(_buildState(nextSnapshot, previous: currentState));
    await _persistSnapshot(nextSnapshot, previous: currentState.snapshot);
    return true;
  }

  // ─── Board Metadata ─────────────────────────────────────────────

  Future<void> updateBoardMeta({
    String? title,
    String? subtitle,
    EvidenceFlowStrategy? autoFlow,
  }) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        board: snap.board.copyWith(
          title: title?.trim().isNotEmpty == true ? title!.trim() : snap.board.title,
          subtitle: subtitle ?? snap.board.subtitle,
          autoFlow: autoFlow ?? snap.board.autoFlow,
        ),
      ),
    );
  }

  // ─── Node Mutations ─────────────────────────────────────────────

  /// Adds [node] to the board; if `node.isPlaced` is true and its target cell
  /// is occupied, automatically allocates the nearest free hex cell.
  Future<EvidenceNode?> addNode(EvidenceNode node) async {
    final currentState = state.valueOrNull;
    if (currentState == null) return null;

    var prepared = node.copyWith(boardId: arg);
    if (prepared.isPlaced) {
      final occupied = _occupiedHexes(currentState.snapshot);
      final target = findNearestFreeHex(
        HexCoord(prepared.hexQ, prepared.hexR),
        occupied,
      );
      prepared = prepared.copyWith(hexQ: target.q, hexR: target.r);
    }

    await _commitMutation(
      (snap) => snap.copyWith(
        nodes: [...snap.nodes, prepared],
      ),
    );
    return prepared;
  }

  Future<void> updateNode(EvidenceNode updated) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        nodes: [
          for (final n in snap.nodes)
            n.id == updated.id
                ? updated.copyWith(boardId: arg, updatedAt: DateTime.now())
                : n,
        ],
      ),
    );
  }

  /// Snaps [nodeId] to [target] (or nearest free hex if occupied) and
  /// optionally updates its cluster membership.
  Future<void> moveNodeToHex(
    String nodeId,
    HexCoord target, {
    Object? clusterId = _unsetState,
  }) async {
    await _commitMutation((snap) {
      final occupied = _occupiedHexes(snap, excludingIds: {nodeId});
      final resolved = findNearestFreeHex(target, occupied);
      return snap.copyWith(
        nodes: [
          for (final n in snap.nodes)
            if (n.id == nodeId)
              n.copyWith(
                hexQ: resolved.q,
                hexR: resolved.r,
                isPlaced: true,
                clusterId: identical(clusterId, _unsetState)
                    ? n.clusterId
                    : clusterId as String?,
                updatedAt: DateTime.now(),
              )
            else
              n,
        ],
      );
    });
  }

  /// Translates a batch of selected placed nodes by `(dq, dr)`.
  Future<void> moveNodesByDelta(Set<String> nodeIds, int dq, int dr) async {
    if (nodeIds.isEmpty || (dq == 0 && dr == 0)) return;
    await _commitMutation((snap) {
      final occupied = _occupiedHexes(snap, excludingIds: nodeIds);
      final nextNodes = <EvidenceNode>[];
      for (final n in snap.nodes) {
        if (!nodeIds.contains(n.id) || !n.isPlaced) {
          nextNodes.add(n);
          continue;
        }
        final desired = HexCoord(n.hexQ + dq, n.hexR + dr);
        final resolved = findNearestFreeHex(desired, occupied);
        occupied.add(resolved);
        nextNodes.add(
          n.copyWith(
            hexQ: resolved.q,
            hexR: resolved.r,
            updatedAt: DateTime.now(),
          ),
        );
      }
      return snap.copyWith(nodes: nextNodes);
    });
  }

  /// Deploys a single node from the Unplaced Evidence Tray onto [target].
  Future<void> placeNodeFromTray(
    String nodeId,
    HexCoord target, {
    String? clusterId,
  }) async {
    await moveNodeToHex(
      nodeId,
      target,
      clusterId: clusterId ?? _unsetState,
    );
  }

  /// Auto-places every node currently waiting in the Unplaced Evidence Tray
  /// onto free hex cells around the board centroid.
  Future<void> autoPlaceAllUnplaced() async {
    final current = state.valueOrNull?.snapshot;
    if (current == null || current.unplacedNodes.isEmpty) return;

    await _commitMutation((snap) {
      final occupied = _occupiedHexes(snap);
      final anchor = snap.placedNodes.isEmpty
          ? const HexCoord(0, 0)
          : HexCoord(
              (snap.placedNodes.fold<int>(0, (s, n) => s + n.hexQ) /
                      snap.placedNodes.length)
                  .round(),
              (snap.placedNodes.fold<int>(0, (s, n) => s + n.hexR) /
                      snap.placedNodes.length)
                  .round(),
            );
      final nextNodes = <EvidenceNode>[];
      for (final n in snap.nodes) {
        if (n.isPlaced) {
          nextNodes.add(n);
          continue;
        }
        final chosen = findNearestFreeHex(anchor, occupied);
        occupied.add(chosen);
        nextNodes.add(
          n.copyWith(
            hexQ: chosen.q,
            hexR: chosen.r,
            isPlaced: true,
            updatedAt: DateTime.now(),
          ),
        );
      }
      return snap.copyWith(nodes: nextNodes);
    });
  }

  /// Returns a placed node back into the Unplaced Evidence Tray.
  Future<void> unplaceNode(String nodeId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        nodes: [
          for (final n in snap.nodes)
            n.id == nodeId
                ? n.copyWith(isPlaced: false, updatedAt: DateTime.now())
                : n,
        ],
      ),
    );
  }

  Future<void> deleteNode(String nodeId) => deleteNodes({nodeId});

  Future<void> deleteNodes(Set<String> nodeIds) async {
    if (nodeIds.isEmpty) return;
    await _commitMutation((snap) {
      final keptNodes = [
        for (final n in snap.nodes)
          if (!nodeIds.contains(n.id)) n,
      ];
      final keptEdges = [
        for (final e in snap.edges)
          if (!nodeIds.contains(e.fromNodeId) && !nodeIds.contains(e.toNodeId))
            e,
      ];
      final keptEdgeIds = {for (final e in keptEdges) e.id};
      final keptSteps = <EvidenceStep>[];
      for (final s in snap.steps) {
        final hadTargets =
            s.targetNodeIds.isNotEmpty || s.targetEdgeIds.isNotEmpty;
        final nextTargetNodes = [
          for (final id in s.targetNodeIds)
            if (!nodeIds.contains(id)) id,
        ];
        final nextTargetEdges = [
          for (final id in s.targetEdgeIds)
            if (keptEdgeIds.contains(id)) id,
        ];
        if (s.action != EvidenceStepAction.overview &&
            hadTargets &&
            nextTargetNodes.isEmpty &&
            nextTargetEdges.isEmpty) {
          continue;
        }
        keptSteps.add(
          s.copyWith(
            stepIndex: keptSteps.length,
            targetNodeIds: nextTargetNodes,
            targetEdgeIds: nextTargetEdges,
            transformFromId: nodeIds.contains(s.transformFromId)
                ? null
                : s.transformFromId,
            transformToId:
                nodeIds.contains(s.transformToId) ? null : s.transformToId,
          ),
        );
      }
      return snap.copyWith(
        nodes: keptNodes,
        edges: keptEdges,
        steps: keptSteps,
      );
    });
  }

  Future<void> assignNodeCluster(String nodeId, String? clusterId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        nodes: [
          for (final n in snap.nodes)
            n.id == nodeId
                ? n.copyWith(clusterId: clusterId, updatedAt: DateTime.now())
                : n,
        ],
      ),
    );
  }

  /// Transforms a node's verdict and optionally its archetype (e.g., revealing
  /// a `???` hypothesis card into a verified conclusion or character card).
  Future<void> transformNodeVerdict(
    String nodeId, {
    required EvidenceVerdict verdict,
    EvidenceNodeKind? newKind,
    String? title,
    String? body,
  }) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        nodes: [
          for (final n in snap.nodes)
            n.id == nodeId
                ? n.copyWith(
                    verdict: verdict,
                    kind: newKind ?? n.kind,
                    title: title ?? n.title,
                    body: body ?? n.body,
                    updatedAt: DateTime.now(),
                  )
                : n,
        ],
      ),
    );
  }

  // ─── Edge Mutations ─────────────────────────────────────────────

  /// Adds a directed edge between [fromNodeId] and [toNodeId]. Automatically
  /// derives `isGrounded` from the source node unless explicitly specified.
  Future<EvidenceEdge?> addEdge({
    required String fromNodeId,
    required String toNodeId,
    EvidenceEdgeKind kind = EvidenceEdgeKind.supports,
    String label = '',
    bool? isGrounded,
  }) async {
    final current = state.valueOrNull?.snapshot;
    if (current == null || fromNodeId == toNodeId) return null;
    final fromNode = current.nodeById(fromNodeId);
    final toNode = current.nodeById(toNodeId);
    if (fromNode == null || toNode == null) return null;

    final edge = EvidenceEdge(
      id: generateEvidenceId('ee'),
      boardId: arg,
      fromNodeId: fromNodeId,
      toNodeId: toNodeId,
      kind: kind,
      label: label.trim(),
      isGrounded: isGrounded ??
          (kind != EvidenceEdgeKind.hypothesis && fromNode.hasSource),
      sortOrder: current.edges.length,
      createdAt: DateTime.now(),
    );

    await _commitMutation(
      (snap) => snap.copyWith(edges: [...snap.edges, edge]),
    );
    return edge;
  }

  Future<void> updateEdge(EvidenceEdge updated) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        edges: [
          for (final e in snap.edges)
            e.id == updated.id ? updated.copyWith(boardId: arg) : e,
        ],
      ),
    );
  }

  Future<void> flipEdgeDirection(String edgeId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        edges: [
          for (final e in snap.edges)
            if (e.id == edgeId)
              e.copyWith(
                fromNodeId: e.toNodeId,
                toNodeId: e.fromNodeId,
                isGrounded: e.kind != EvidenceEdgeKind.hypothesis &&
                    (snap.nodeById(e.toNodeId)?.hasSource ?? false),
              )
            else
              e,
        ],
      ),
    );
  }

  Future<void> deleteEdge(String edgeId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        edges: [
          for (final e in snap.edges)
            if (e.id != edgeId) e,
        ],
        steps: [
          for (final s in snap.steps)
            s.copyWith(
              targetEdgeIds: [
                for (final id in s.targetEdgeIds)
                  if (id != edgeId) id,
              ],
            ),
        ],
      ),
    );
  }

  // ─── Cluster Mutations ──────────────────────────────────────────

  Future<EvidenceCluster?> addCluster({
    required String title,
    String subtitle = '',
    int? patternIndex,
    int hexQ = 0,
    int hexR = 0,
  }) async {
    final current = state.valueOrNull?.snapshot;
    if (current == null) return null;

    final cluster = EvidenceCluster(
      id: generateEvidenceId('ec'),
      boardId: arg,
      title: title.trim().isEmpty ? '新专题簇' : title.trim(),
      subtitle: subtitle.trim(),
      patternIndex: (patternIndex ?? current.clusters.length) % 4,
      hexQ: hexQ,
      hexR: hexR,
      sortOrder: current.clusters.length,
      updatedAt: DateTime.now(),
    );
    await _commitMutation(
      (snap) => snap.copyWith(clusters: [...snap.clusters, cluster]),
    );
    return cluster;
  }

  Future<void> updateCluster(EvidenceCluster updated) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        clusters: [
          for (final c in snap.clusters)
            c.id == updated.id
                ? updated.copyWith(boardId: arg, updatedAt: DateTime.now())
                : c,
        ],
      ),
    );
  }

  Future<void> toggleClusterCollapsed(String clusterId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        clusters: [
          for (final c in snap.clusters)
            c.id == clusterId
                ? c.copyWith(
                    isCollapsed: !c.isCollapsed,
                    updatedAt: DateTime.now(),
                  )
                : c,
        ],
      ),
    );
  }

  Future<void> changeClusterPattern(String clusterId, int patternIndex) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        clusters: [
          for (final c in snap.clusters)
            c.id == clusterId
                ? c.copyWith(
                    patternIndex: patternIndex % 4,
                    updatedAt: DateTime.now(),
                  )
                : c,
        ],
      ),
    );
  }

  /// Atomically shifts a cluster and all of its placed member nodes by `(dq, dr)`.
  Future<void> moveCluster(String clusterId, int dq, int dr) async {
    if (dq == 0 && dr == 0) return;
    await _commitMutation((snap) {
      final memberIds = {
        for (final n in snap.nodes)
          if (n.clusterId == clusterId && n.isPlaced) n.id,
      };
      final occupied = _occupiedHexes(snap, excludingIds: memberIds);
      final nextNodes = <EvidenceNode>[];
      for (final n in snap.nodes) {
        if (!memberIds.contains(n.id)) {
          nextNodes.add(n);
          continue;
        }
        final desired = HexCoord(n.hexQ + dq, n.hexR + dr);
        final resolved = findNearestFreeHex(desired, occupied);
        occupied.add(resolved);
        nextNodes.add(
          n.copyWith(
            hexQ: resolved.q,
            hexR: resolved.r,
            updatedAt: DateTime.now(),
          ),
        );
      }
      final nextClusters = [
        for (final c in snap.clusters)
          c.id == clusterId
              ? c.copyWith(
                  hexQ: c.hexQ + dq,
                  hexR: c.hexR + dr,
                  updatedAt: DateTime.now(),
                )
              : c,
      ];
      return snap.copyWith(clusters: nextClusters, nodes: nextNodes);
    });
  }

  /// Deletes [clusterId] and unassigns its member nodes without deleting them.
  Future<void> deleteCluster(String clusterId) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        clusters: [
          for (final c in snap.clusters)
            if (c.id != clusterId) c,
        ],
        nodes: [
          for (final n in snap.nodes)
            n.clusterId == clusterId
                ? n.copyWith(clusterId: null, updatedAt: DateTime.now())
                : n,
        ],
      ),
    );
  }

  // ─── Hex Tidy & Storyboard Steps ────────────────────────────────

  /// Reflows all placed nodes using [preset] as one Undo-able action.
  Future<void> applyHexTidy(HexTidyPreset preset) async {
    await _commitMutation((snap) {
      final coords = computeHexTidy(snap, preset);
      final nextNodes = [
        for (final n in snap.nodes)
          coords.containsKey(n.id)
              ? n.copyWith(
                  hexQ: coords[n.id]!.q,
                  hexR: coords[n.id]!.r,
                  updatedAt: DateTime.now(),
                )
              : n,
      ];
      final nextClusters = [
        for (final c in snap.clusters)
          () {
            final members = [
              for (final n in nextNodes)
                if (n.clusterId == c.id && n.isPlaced) n,
            ];
            if (members.isEmpty) return c;
            final avgQ = (members.fold<int>(0, (s, n) => s + n.hexQ) /
                    members.length)
                .round();
            final avgR = (members.fold<int>(0, (s, n) => s + n.hexR) /
                    members.length)
                .round();
            return c.copyWith(hexQ: avgQ, hexR: avgR, updatedAt: DateTime.now());
          }(),
      ];
      return snap.copyWith(clusters: nextClusters, nodes: nextNodes);
    });
  }

  /// Saves a custom user-edited storyboard sequence.
  Future<void> saveCustomSteps(List<EvidenceStep> steps) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        steps: [
          for (var i = 0; i < steps.length; i++)
            steps[i].copyWith(boardId: arg, stepIndex: i),
        ],
      ),
    );
  }

  /// Clears custom steps so playback compiles dynamically from [autoFlow].
  Future<void> resetStepsToAutoFlow({EvidenceFlowStrategy? strategy}) async {
    await _commitMutation(
      (snap) => snap.copyWith(
        board: strategy == null
            ? snap.board
            : snap.board.copyWith(autoFlow: strategy),
        steps: const [],
      ),
    );
  }

  // ─── Ephemeral HCI / Viewport Controls (No Undo Pollution) ──────

  void selectNode(String? nodeId, {bool additive = false}) {
    final current = state.valueOrNull;
    if (current == null) return;
    if (nodeId == null) {
      state = AsyncValue.data(
        current.copyWith(
          selectedNodeIds: const {},
          selectedEdgeId: null,
        ),
      );
      return;
    }
    final next = additive || current.isMultiSelectMode
        ? (current.selectedNodeIds.contains(nodeId)
            ? ({...current.selectedNodeIds}..remove(nodeId))
            : ({...current.selectedNodeIds}..add(nodeId)))
        : {nodeId};
    state = AsyncValue.data(
      current.copyWith(
        selectedNodeIds: next,
        selectedEdgeId: null,
      ),
    );
  }

  void selectNodes(Set<String> nodeIds) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selectedNodeIds: Set.unmodifiable(nodeIds),
        selectedEdgeId: null,
      ),
    );
  }

  void selectEdge(String? edgeId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selectedNodeIds: const {},
        selectedEdgeId: edgeId,
        linkSourceNodeId: null,
      ),
    );
  }

  void clearSelection() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selectedNodeIds: const {},
        selectedEdgeId: null,
        linkSourceNodeId: null,
      ),
    );
  }

  void toggleMultiSelectMode([bool? enabled]) {
    final current = state.valueOrNull;
    if (current == null) return;
    final next = enabled ?? !current.isMultiSelectMode;
    state = AsyncValue.data(
      current.copyWith(
        isMultiSelectMode: next,
        linkSourceNodeId: next ? null : current.linkSourceNodeId,
      ),
    );
  }

  void enterLinkMode(String sourceNodeId) {
    final current = state.valueOrNull;
    if (current == null) return;
    if (current.snapshot.nodeById(sourceNodeId) == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selectedNodeIds: {sourceNodeId},
        selectedEdgeId: null,
        linkSourceNodeId: sourceNodeId,
        isMultiSelectMode: false,
      ),
    );
  }

  void exitLinkMode() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(current.copyWith(linkSourceNodeId: null));
  }

  void toggleSpotlight(String? nodeId) {
    final current = state.valueOrNull;
    if (current == null) return;
    final next =
        nodeId == null || current.spotlightNodeId == nodeId ? null : nodeId;
    state = AsyncValue.data(current.copyWith(spotlightNodeId: next));
  }

  void updateFilter(EvidenceFilterState filter) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(current.copyWith(filter: filter));
  }

  void clearFilter() => updateFilter(const EvidenceFilterState());

  Future<void> refreshCanonLeads() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final store = await ref.read(userDataStoreProvider.future);
    _cachedBookmarks = await store.allBookmarks();
    state = AsyncValue.data(
      current.copyWith(
        canonLeads:
            findRelatedBookmarkLeads(current.snapshot, _cachedBookmarks),
      ),
    );
  }

  Set<HexCoord> _occupiedHexes(
    EvidenceBoardSnapshot snapshot, {
    Set<String> excludingIds = const {},
  }) =>
      {
        for (final n in snapshot.placedNodes)
          if (!excludingIds.contains(n.id)) HexCoord(n.hexQ, n.hexR),
      };
}
