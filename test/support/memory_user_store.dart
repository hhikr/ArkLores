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
    String? note,
  }) async {
    final now = _now();
    final refKey = item.toString();
    BookmarkEntry? existing;
    for (final b in bookmarks.values) {
      if (b.ref == refKey && b.lineIndex == lineIndex) {
        existing = b;
        break;
      }
    }
    final id = existing?.id ?? 'b${bookmarks.length + 1}';
    final entry = BookmarkEntry(
      id: id,
      ref: refKey,
      title: title,
      lineIndex: lineIndex,
      speaker: speaker.trim(),
      snippet: snippet.trim(),
      note: note != null ? note.trim() : (existing?.note ?? ''),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    bookmarks[id] = entry;
    return entry;
  }

  @override
  Future<void> restoreBookmark(BookmarkEntry entry) async {
    bookmarks[entry.id] = entry;
  }

  @override
  Future<void> updateBookmarkNote(String id, String note) async {
    final old = bookmarks[id];
    if (old == null) return;
    bookmarks[id] = BookmarkEntry(
      id: old.id,
      ref: old.ref,
      title: old.title,
      lineIndex: old.lineIndex,
      speaker: old.speaker,
      snippet: old.snippet,
      note: note.trim(),
      createdAt: old.createdAt,
      updatedAt: _now(),
    );
  }

  @override
  Future<void> deleteBookmark(String id) async => bookmarks.remove(id);

  @override
  Future<void> deleteBookmarkAt(LibraryRef item, int lineIndex) async {
    final refKey = item.toString();
    bookmarks.removeWhere((_, b) => b.ref == refKey && b.lineIndex == lineIndex);
  }

  @override
  Future<void> clearBookmarks() async => bookmarks.clear();

  @override
  Future<List<BookmarkEntry>> bookmarksFor(LibraryRef item) async {
    final refKey = item.toString();
    return [
      for (final b in bookmarks.values)
        if (b.ref == refKey) b,
    ]..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
  }

  @override
  Future<List<BookmarkEntry>> allBookmarks({String query = ''}) async {
    final q = query.trim().toLowerCase();
    return [
      for (final b in bookmarks.values)
        if (q.isEmpty ||
            b.title.toLowerCase().contains(q) ||
            b.speaker.toLowerCase().contains(q) ||
            b.snippet.toLowerCase().contains(q) ||
            b.note.toLowerCase().contains(q))
          b,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<int> bookmarkCount() async => bookmarks.length;

  @override
  Future<void> close() async {}
}
