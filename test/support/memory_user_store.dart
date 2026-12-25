import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A [UserDataStore] in memory. Real SQLite needs real async, which lets the
/// theme's font downloads run (and fail) inside widget tests; the real store
/// has its own tests in `user_data_store_test.dart`.
class MemoryUserStore extends UserDataStore {
  MemoryUserStore() : super(factory: databaseFactoryFfi, path: 'unused');

  final Map<String, ReadingEntry> rows = {};
  final Map<String, UserMaterial> items = {};
  final Map<String, BookmarkEntry> bookmarks = {};
  final Map<String, EvidenceBoardSnapshot> evidenceBoards = {};
  var _tick = 0;

  DateTime _now() => DateTime(2026, 10, 5).add(Duration(minutes: _tick++));

  @override
  Future<void> recordOpen(
    LibraryRef ref, {
    required String title,
    required int lineIndex,
    required String snippet,
    int totalLines = 0,
  }) async {
    final old = rows[ref.toString()];
    rows[ref.toString()] = ReadingEntry(
      ref: ref.toString(),
      title: title,
      lineIndex: lineIndex,
      snippet: historySnippetOf(snippet),
      openedAt: _now(),
      openCount: (old?.openCount ?? 0) + 1,
      totalLines: totalLines > 0 ? totalLines : old?.totalLines ?? 0,
      furthest: old?.furthest ?? 0,
      completedCount: old?.completedCount ?? 0,
      passStart: old?.passStart ?? lineIndex,
      passDone: old?.passDone ?? false,
    );
  }

  @override
  Future<void> updateProgress(
    LibraryRef ref, {
    required int lineIndex,
    required String snippet,
    required int totalLines,
    int? reached,
    bool atEnd = false,
  }) async {
    final old = rows[ref.toString()];
    if (old == null) return;
    rows[ref.toString()] = old.afterProgress(
      lineIndex: lineIndex,
      snippet: snippet,
      totalLines: totalLines,
      reached: reached,
      atEnd: atEnd,
    );
  }
  @override
  Future<Map<String, ReadingEntry>> progressByRef() async => Map.of(rows);

  @override
  Future<List<ReadingEntry>> recent({int limit = 50, int offset = 0}) async =>
      (rows.values.toList()..sort((a, b) => b.openedAt.compareTo(a.openedAt)))
          .skip(offset)
          .take(limit)
          .toList();

  @override
  Future<int> historyCount() async => rows.length;

  @override
  Future<void> clearHistory([LibraryRef? ref]) async =>
      ref == null ? rows.clear() : rows.remove(ref.toString());

  @override
  Future<List<UserMaterial>> materials() async =>
      items.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Future<UserMaterial?> material(String id) async => items[id];

  @override
  Future<UserMaterial> saveMaterial({
    String? id,
    required String title,
    required String body,
  }) async {
    final now = _now();
    final key = id ?? 'm${items.length + 1}';
    final old = items[key];
    final saved = UserMaterial(
      id: key,
      title: title.trim().isEmpty ? body.trim().split('\n').first : title.trim(),
      body: body,
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );
    items[key] = saved;
    return saved;
  }

  @override
  Future<void> deleteMaterial(String id) async {
    items.remove(id);
    rows.remove(LibraryRef.user(id).toString());
  }

  @override
  Future<BookmarkEntry> saveBookmark({
    required LibraryRef item,
    required String title,
    required int lineIndex,
    required String speaker,
    required String snippet,
    int? endLineIndex,
    String? quote,
    String? beforeText,
    String? afterText,
    String? collectionId,
    String? collectionTitle,
    String? sourceKind,
    Set<String>? folderIds,
    String? note,
  }) async {
    final now = _now();
    final refKey = item.toString();
    BookmarkEntry? existing;
    for (final b in bookmarks.values) {
      if (b.ref == refKey &&
          b.lineIndex == lineIndex &&
          b.endLineIndex == (endLineIndex ?? lineIndex) &&
          b.quote == (quote ?? snippet)) {
        existing = b;
        break;
      }
    }
    final id = existing?.id ?? 'b$_tick';
    final entry = BookmarkEntry(
      id: id,
      ref: refKey,
      title: title,
      lineIndex: lineIndex,
      endLineIndex: endLineIndex,
      quote: quote ?? snippet,
      beforeText: beforeText ?? existing?.beforeText ?? '',
      afterText: afterText ?? existing?.afterText ?? '',
      collectionId: collectionId ?? existing?.collectionId ?? '',
      collectionTitle: collectionTitle ?? existing?.collectionTitle ?? '',
      sourceKind: sourceKind ?? existing?.sourceKind ?? '',
      folderIds: _memberships(folderIds ?? existing?.folderIds ?? {}),
      speaker: speaker.trim(),
      snippet: snippet.trim(),
      note: note != null ? note.trim() : (existing?.note ?? ''),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    bookmarks[id] = entry;
    return entry;
  }

  final _folders = <String, BookmarkFolder>{};
  int _folderSerial = 0;

  Set<String> _memberships(Set<String> ids) =>
      Set.unmodifiable(ids.where(_folders.containsKey));

  @override
  Future<List<BookmarkFolder>> bookmarkFolders() async =>
      _folders.values.toList();

  @override
  Future<BookmarkFolder> createBookmarkFolder(String name) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    final id = 'f${_folderSerial++}';
    return _folders[id] = BookmarkFolder(id: id, name: name.trim());
  }

  @override
  Future<void> renameBookmarkFolder(String id, String name) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    if (_folders.containsKey(id)) {
      _folders[id] = BookmarkFolder(id: id, name: name.trim());
    }
  }

  @override
  Future<void> deleteBookmarkFolder(String id) async {
    _folders.remove(id);
    bookmarks.updateAll((_, b) => b.folderIds.contains(id) ? _copy(b) : b);
  }

  @override
  Future<void> restoreBookmark(BookmarkEntry entry) async {
    if (bookmarks.values.any(
      (b) =>
          b.id == entry.id ||
          (b.ref == entry.ref &&
              b.lineIndex == entry.lineIndex &&
              b.endLineIndex == entry.endLineIndex &&
              b.quote == entry.quote),
    )) {
      return;
    }
    bookmarks[entry.id] = _copy(entry);
  }

  @override
  Future<void> setBookmarkFolders(String id, Set<String> folderIds) async {
    final old = bookmarks[id];
    if (old != null) {
      bookmarks[id] = _copy(old, folderIds: folderIds, updated: _now());
    }
  }

  @override
  Future<void> updateBookmarkNote(
    String id,
    String note, {
    Set<String>? folderIds,
  }) async {
    final old = bookmarks[id];
    if (old != null) {
      bookmarks[id] =
          _copy(old, note: note.trim(), folderIds: folderIds, updated: _now());
    }
  }

  BookmarkEntry _copy(
    BookmarkEntry old, {
    Set<String>? folderIds,
    String? note,
    DateTime? updated,
  }) =>
      BookmarkEntry(
        id: old.id,
        ref: old.ref,
        title: old.title,
        lineIndex: old.lineIndex,
        endLineIndex: old.endLineIndex,
        speaker: old.speaker,
        snippet: old.snippet,
        quote: old.quote,
        beforeText: old.beforeText,
        afterText: old.afterText,
        sourceKind: old.sourceKind,
        collectionId: old.collectionId,
        collectionTitle: old.collectionTitle,
        folderIds: _memberships(folderIds ?? old.folderIds),
        note: note ?? old.note,
        createdAt: old.createdAt,
        updatedAt: updated ?? old.updatedAt,
      );

  @override
  Future<void> deleteBookmark(String id) async => bookmarks.remove(id);

  @override
  Future<void> deleteBookmarkAt(LibraryRef item, int lineIndex) async {
    final refKey = item.toString();
    bookmarks.removeWhere(
      (_, b) =>
          b.ref == refKey &&
          b.lineIndex == lineIndex &&
          b.endLineIndex == lineIndex,
    );
  }

  @override
  Future<void> clearBookmarks() async => bookmarks.clear();

  @override
  Future<List<BookmarkEntry>> bookmarksFor(LibraryRef item) async {
    final refKey = item.toString();
    return [
      for (final b in bookmarks.values)
        if (b.ref == refKey) b,
    ]..sort(
        (a, b) => a.lineIndex == b.lineIndex
            ? a.endLineIndex.compareTo(b.endLineIndex)
            : a.lineIndex.compareTo(b.lineIndex),
      );
  }

  @override
  Future<List<BookmarkEntry>> allBookmarks({
    String query = '',
    String? folderId,
    int? limit,
    int offset = 0,
  }) async {
    final q = query.trim().toLowerCase();
    final entries = [
      for (final b in bookmarks.values)
        if ((folderId == null || b.folderIds.contains(folderId)) &&
            [b.title, b.speaker, b.snippet, b.quote, b.note, b.collectionTitle]
                .any((text) => text.toLowerCase().contains(q)))
          b,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries.skip(offset).take(limit ?? entries.length).toList();
  }

  @override
  Future<int> bookmarkCount({String query = '', String? folderId}) async =>
      (await allBookmarks(query: query, folderId: folderId)).length;

  @override
  Future<List<EvidenceBoardSummary>> listEvidenceBoards() async {
    final snapshots = evidenceBoards.values.toList()
      ..sort((a, b) => b.board.updatedAt.compareTo(a.board.updatedAt));
    return [
      for (final snap in snapshots)
        EvidenceBoardSummary(
          board: snap.board,
          nodeCount: snap.nodes.length,
          edgeCount: snap.edges.length,
          conflictCount: countBoardConflicts(snap),
          unplacedCount: snap.unplacedNodes.length,
          stepCount: snap.steps.length,
        ),
    ];
  }

  @override
  Future<EvidenceBoardSnapshot?> loadEvidenceBoard(String boardId) async =>
      evidenceBoards[boardId];

  @override
  Future<void> saveEvidenceBoardSnapshot(EvidenceBoardSnapshot snapshot) async {
    evidenceBoards[snapshot.board.id] = snapshot;
  }

  @override
  Future<EvidenceBoard> upsertEvidenceBoard(EvidenceBoard board) async {
    final updated = board.copyWith(updatedAt: _now());
    final existing = evidenceBoards[board.id];
    if (existing == null) {
      evidenceBoards[board.id] = EvidenceBoardSnapshot(board: updated);
    } else {
      evidenceBoards[board.id] = existing.copyWith(board: updated);
    }
    return updated;
  }

  @override
  Future<void> deleteEvidenceBoard(String boardId) async {
    evidenceBoards.remove(boardId);
  }

  @override
  Future<EvidenceNode> appendNodeToBoard(
    String boardId,
    EvidenceNode node,
  ) async {
    final now = _now();
    final saved = node.copyWith(boardId: boardId, updatedAt: now);
    final existing = evidenceBoards[boardId];
    if (existing == null) {
      throw StateError('Evidence board not found: $boardId');
    }
    final nextNodes = [
      for (final n in existing.nodes)
        if (n.id != saved.id) n,
      saved,
    ];
    evidenceBoards[boardId] = existing.copyWith(
      board: existing.board.copyWith(updatedAt: now),
      nodes: nextNodes,
    );
    return saved;
  }

  @override
  Future<List<({EvidenceBoard board, EvidenceNode node})>> findBoardNodesByRef(
    String ref,
  ) async {
    final clean = ref.trim();
    if (clean.isEmpty) return const [];
    final hits = <({EvidenceBoard board, EvidenceNode node})>[];
    for (final snap in evidenceBoards.values) {
      for (final node in snap.nodes) {
        if (node.ref.trim() == clean) {
          hits.add((board: snap.board, node: node));
        }
      }
    }
    hits.sort((a, b) => b.node.updatedAt.compareTo(a.node.updatedAt));
    return hits;
  }

  @override
  Future<void> close() async {}
}
