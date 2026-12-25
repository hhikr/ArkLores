/// 0.11: the user database (`userdata/arklores_user.db`).
///
/// What the user makes in the library lives here — the reading history and
/// their own notes (`materials`) — and nowhere else (the supplementary
/// materials of 0.18 have their own database, `core/materials/`). The official knowledge base stays
/// read-only and is replaced as a whole on update; the two files are never
/// `ATTACH`ed and share no foreign keys. Items are addressed with
/// [LibraryRef] strings, so a knowledge base update cannot break or delete
/// user data.
///
/// The schema evolves through [userDataMigrations] (`PRAGMA user_version`):
/// append a step, never edit a released one.
library;

import 'package:sqflite_common/sqlite_api.dart';
import 'package:uuid/uuid.dart';

import '../evidence_board/evidence_board_models.dart';
import '../evidence_board/evidence_consistency.dart';
import 'library_ref.dart';

/// File name of the user database inside its own `userdata/` directory.
const String userDataFileName = 'arklores_user.db';

/// Longest snippet kept per history entry, in characters.
const int historySnippetLength = 60;

/// Ordered schema steps; step `i` upgrades `user_version` i → i + 1.
final List<Future<void> Function(DatabaseExecutor db)> userDataMigrations = [
  // v1: reading history — one row per item: its title, one anchor line and
  // that line's text, so the place can be found again after the knowledge
  // base changed.
  (db) async {
    await db.execute('''
      CREATE TABLE reading_history (
        ref        TEXT PRIMARY KEY,
        title      TEXT NOT NULL,
        line_index INTEGER NOT NULL DEFAULT 0,
        snippet    TEXT NOT NULL DEFAULT '',
        opened_at  INTEGER NOT NULL,
        open_count INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_reading_history_opened ON reading_history(opened_at)',
    );
  },
  // v2: how far the item was read — its length and the furthest line reached
  // (the anchor is where the reader is, which can be earlier).
  (db) async {
    await db.execute(
      'ALTER TABLE reading_history '
      'ADD COLUMN total_lines INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE reading_history '
      'ADD COLUMN furthest INTEGER NOT NULL DEFAULT 0',
    );
  },
  // v3: the user's own materials (notes, pasted texts).
  (db) async {
    await db.execute('''
      CREATE TABLE materials (
        id         TEXT PRIMARY KEY,
        title      TEXT NOT NULL,
        body       TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_materials_updated ON materials(updated_at)',
    );
  },
  // v4: read-throughs. completed_count counts the passes that reached the
  // end; pass_start is the line the current pass began at and pass_done says
  // it has reached the end (see ReadingEntry.afterProgress). What v2 called
  // read to the end counts as one pass.
  (db) async {
    await db.execute(
      'ALTER TABLE reading_history '
      'ADD COLUMN completed_count INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE reading_history '
      'ADD COLUMN pass_start INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE reading_history '
      'ADD COLUMN pass_done INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'UPDATE reading_history SET completed_count = 1, pass_done = 1 '
      'WHERE total_lines > 0 AND furthest >= total_lines - 3',
    );
  },
  // v5: line-level text bookmarks with optional user notes.
  (db) async {
    await db.execute('''
      CREATE TABLE bookmarks (
        id         TEXT PRIMARY KEY,
        ref        TEXT NOT NULL,
        title      TEXT NOT NULL,
        line_index INTEGER NOT NULL,
        speaker    TEXT NOT NULL DEFAULT '',
        snippet    TEXT NOT NULL DEFAULT '',
        note       TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        UNIQUE(ref, line_index)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_bookmarks_updated ON bookmarks(updated_at)',
    );
    await db.execute(
      'CREATE INDEX idx_bookmarks_ref ON bookmarks(ref, line_index)',
    );
  },
  // v6: replace the v5 start-only constraint. The snippet is the only
  // surviving text for older bookmarks, so retain it as their snapshot.
  (db) async {
    await db.execute('ALTER TABLE bookmarks RENAME TO bookmarks_v5');
    await db.execute('''
      CREATE TABLE bookmarks (
        id TEXT PRIMARY KEY,
        ref TEXT NOT NULL,
        title TEXT NOT NULL,
        line_index INTEGER NOT NULL,
        end_line_index INTEGER NOT NULL CHECK(end_line_index >= line_index),
        speaker TEXT NOT NULL DEFAULT '',
        snippet TEXT NOT NULL DEFAULT '',
        quote TEXT NOT NULL,
        before_text TEXT NOT NULL DEFAULT '',
        after_text TEXT NOT NULL DEFAULT '',
        collection_id TEXT NOT NULL DEFAULT '',
        collection_title TEXT NOT NULL DEFAULT '',
        source_kind TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      INSERT INTO bookmarks (id, ref, title, line_index, end_line_index,
         speaker, snippet, quote, note, created_at, updated_at)
      SELECT id, ref, title, line_index, line_index,
         speaker, snippet, snippet, note, created_at, updated_at
      FROM bookmarks_v5 ORDER BY rowid
    ''');
    await db.execute('DROP TABLE bookmarks_v5');
    // Keep long excerpts out of the index. Compare the snapshot inside
    // each write transaction so changed text can reuse the same position.
    await db.execute(
      'CREATE INDEX idx_bookmarks_range ON bookmarks(ref, line_index, end_line_index)',
    );
    await db
        .execute('CREATE INDEX idx_bookmarks_created ON bookmarks(created_at)');
    await db.execute('''
      CREATE TABLE bookmark_folders (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE bookmark_memberships (
        bookmark_id TEXT NOT NULL REFERENCES bookmarks(id) ON DELETE CASCADE,
        folder_id TEXT NOT NULL REFERENCES bookmark_folders(id) ON DELETE CASCADE,
        PRIMARY KEY(bookmark_id, folder_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_memberships_folder ON bookmark_memberships(folder_id, bookmark_id)',
    );
  },
  // v7: Evidence Board tables (boards, hex clusters, evidence nodes with
  // unplaced-tray staging, directed edges with epistemic grounding, and
  // storyboard steps).
  (db) async {
    await db.execute('''
      CREATE TABLE evidence_boards (
        id         TEXT PRIMARY KEY,
        title      TEXT NOT NULL,
        subtitle   TEXT NOT NULL DEFAULT '',
        game_scope TEXT NOT NULL DEFAULT 'all',
        auto_flow  TEXT NOT NULL DEFAULT 'topo',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_evidence_boards_updated ON evidence_boards(updated_at)',
    );
    await db.execute('''
      CREATE TABLE evidence_clusters (
        id            TEXT PRIMARY KEY,
        board_id      TEXT NOT NULL REFERENCES evidence_boards(id) ON DELETE CASCADE,
        title         TEXT NOT NULL,
        subtitle      TEXT NOT NULL DEFAULT '',
        pattern_index INTEGER NOT NULL DEFAULT 0,
        hex_q         INTEGER NOT NULL DEFAULT 0,
        hex_r         INTEGER NOT NULL DEFAULT 0,
        is_collapsed  INTEGER NOT NULL DEFAULT 0,
        sort_order    INTEGER NOT NULL DEFAULT 0,
        updated_at    INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_evidence_clusters_board ON evidence_clusters(board_id, sort_order)',
    );
    await db.execute('''
      CREATE TABLE evidence_nodes (
        id                TEXT PRIMARY KEY,
        board_id          TEXT NOT NULL REFERENCES evidence_boards(id) ON DELETE CASCADE,
        cluster_id        TEXT,
        kind              TEXT NOT NULL,
        title             TEXT NOT NULL,
        subtitle          TEXT NOT NULL DEFAULT '',
        body              TEXT NOT NULL DEFAULT '',
        ref               TEXT NOT NULL DEFAULT '',
        line_start        INTEGER,
        line_end          INTEGER,
        snippet           TEXT NOT NULL DEFAULT '',
        speaker           TEXT NOT NULL DEFAULT '',
        portrait_id       TEXT NOT NULL DEFAULT '',
        art_id            TEXT NOT NULL DEFAULT '',
        art_category      TEXT NOT NULL DEFAULT '',
        timeline_event_id TEXT NOT NULL DEFAULT '',
        year_from         INTEGER,
        year_to           INTEGER,
        is_parallel       INTEGER NOT NULL DEFAULT 0,
        verdict           TEXT NOT NULL DEFAULT 'verified',
        hex_q             INTEGER NOT NULL DEFAULT 0,
        hex_r             INTEGER NOT NULL DEFAULT 0,
        is_placed         INTEGER NOT NULL DEFAULT 1,
        required_clues    INTEGER NOT NULL DEFAULT 0,
        sort_order        INTEGER NOT NULL DEFAULT 0,
        created_at        INTEGER NOT NULL,
        updated_at        INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_evidence_nodes_board ON evidence_nodes(board_id, sort_order)',
    );
    await db.execute(
      'CREATE INDEX idx_evidence_nodes_ref ON evidence_nodes(ref)',
    );
    await db.execute('''
      CREATE TABLE evidence_edges (
        id           TEXT PRIMARY KEY,
        board_id     TEXT NOT NULL REFERENCES evidence_boards(id) ON DELETE CASCADE,
        from_node_id TEXT NOT NULL,
        to_node_id   TEXT NOT NULL,
        kind         TEXT NOT NULL DEFAULT 'supports',
        label        TEXT NOT NULL DEFAULT '',
        is_grounded  INTEGER NOT NULL DEFAULT 0,
        sort_order   INTEGER NOT NULL DEFAULT 0,
        created_at   INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_evidence_edges_board ON evidence_edges(board_id, sort_order)',
    );
    await db.execute('''
      CREATE TABLE evidence_steps (
        id                   TEXT PRIMARY KEY,
        board_id             TEXT NOT NULL REFERENCES evidence_boards(id) ON DELETE CASCADE,
        step_index           INTEGER NOT NULL,
        action               TEXT NOT NULL DEFAULT 'appear',
        target_node_ids_json TEXT NOT NULL DEFAULT '[]',
        target_edge_ids_json TEXT NOT NULL DEFAULT '[]',
        caption              TEXT NOT NULL DEFAULT '',
        duration_ms          INTEGER NOT NULL DEFAULT 0,
        camera_target_q      REAL,
        camera_target_r      REAL,
        camera_scale         REAL,
        transform_from_id    TEXT,
        transform_to_id      TEXT,
        lag_ms               INTEGER NOT NULL DEFAULT 90
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_evidence_steps_board ON evidence_steps(board_id, step_index)',
    );
  },
];

/// A pass over a story counts when it began within this share of the text
/// from the top (so jumping in from a citation and scrolling down is a
/// look-up, not a read), and again after one is done when the reader is back
/// in this part.
const double readingPassStartShare = 0.15;

/// The end of a text: its last lines. Reaching it counts once the reader stays
/// for [readingEndDwell] (dragging to the bottom and leaving does not).
const int readingEndLines = 3;
const Duration readingEndDwell = Duration(seconds: 3);

/// Schema version produced by [userDataMigrations].
int get userDataSchemaVersion => userDataMigrations.length;

/// Longest snippet kept per bookmark entry, in characters.
const int bookmarkSnippetLength = 120;

class BookmarkFolder {
  const BookmarkFolder({required this.id, required this.name});

  final String id;
  final String name;
}

/// A snapshot of an inclusive range of text, independent of the source.
class BookmarkEntry {
  const BookmarkEntry({
    required this.id,
    required this.ref,
    required this.title,
    required this.lineIndex,
    required this.speaker,
    required this.snippet,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
    int? endLineIndex,
    String? quote,
    this.beforeText = '',
    this.afterText = '',
    this.collectionId = '',
    this.collectionTitle = '',
    this.sourceKind = '',
    this.folderIds = const {},
  })  : endLineIndex = endLineIndex ?? lineIndex,
        quote = quote ?? snippet;

  factory BookmarkEntry.fromRow(Map<String, Object?> row) => BookmarkEntry(
        id: row['id']! as String,
        ref: row['ref']! as String,
        title: row['title']! as String,
        lineIndex: (row['line_index']! as num).toInt(),
        endLineIndex: row['end_line_index'] as int?,
        quote: row['quote'] as String?,
        beforeText: row['before_text'] as String? ?? '',
        afterText: row['after_text'] as String? ?? '',
        collectionId: row['collection_id'] as String? ?? '',
        collectionTitle: row['collection_title'] as String? ?? '',
        sourceKind: row['source_kind'] as String? ?? '',
        folderIds: Set.unmodifiable(
          (row['folder_ids'] as String?)?.split(',') ?? const <String>[],
        ),
        speaker: (row['speaker'] as String?) ?? '',
        snippet: (row['snippet'] as String?) ?? '',
        note: (row['note'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (row['created_at']! as num).toInt(),
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at']! as num).toInt(),
        ),
      );

  final String id;

  /// Serialized [LibraryRef], e.g. `story:<story_id>`.
  final String ref;
  final String title;

  /// 0-based line index inside the item.
  final int lineIndex;
  final int endLineIndex;
  final String quote;
  final String beforeText;
  final String afterText;
  final String collectionId;
  final String collectionTitle;
  final String sourceKind;
  final Set<String> folderIds;
  final String speaker;
  final String snippet;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasNote => note.trim().isNotEmpty;
}

String _bookmarkSnippetOf(String text) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= bookmarkSnippetLength) return flat;
  return '${flat.substring(0, bookmarkSnippetLength)}…';
}

/// One item the user read: where, and what the line there said.
class ReadingEntry {
  const ReadingEntry({
    required this.ref,
    required this.title,
    required this.lineIndex,
    required this.snippet,
    required this.openedAt,
    required this.openCount,
    this.totalLines = 0,
    this.furthest = 0,
    this.completedCount = 0,
    this.passStart = 0,
    this.passDone = false,
  });

  factory ReadingEntry.fromRow(Map<String, Object?> row) => ReadingEntry(
        ref: row['ref']! as String,
        title: row['title']! as String,
        lineIndex: (row['line_index']! as num).toInt(),
        snippet: historySnippetOf(row['snippet']! as String),
        openedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['opened_at']! as num).toInt(),
        ),
        openCount: (row['open_count']! as num).toInt(),
        totalLines: (row['total_lines'] as num?)?.toInt() ?? 0,
        furthest: (row['furthest'] as num?)?.toInt() ?? 0,
        completedCount: (row['completed_count'] as num?)?.toInt() ?? 0,
        passStart: (row['pass_start'] as num?)?.toInt() ?? 0,
        passDone: ((row['pass_done'] as num?)?.toInt() ?? 0) != 0,
      );

  /// Serialized [LibraryRef]; parse with [LibraryRef.tryParse].
  final String ref;

  /// Item title as shown when it was read ("collection · chapter").
  final String title;

  /// 0-based anchor line when it was read.
  final int lineIndex;

  /// Start of the anchor line's text (up to [historySnippetLength] chars).
  final String snippet;
  final DateTime openedAt;
  final int openCount;

  /// Length of the item when last read (0 = unknown) and the furthest
  /// 0-based line reached.
  final int totalLines;
  final int furthest;

  /// 0..1 where the reader is, by the first line on screen — the same line
  /// that continue reading opens at — or null when the length is unknown.
  double? get progress =>
      totalLines <= 0 ? null : ((lineIndex + 1) / totalLines).clamp(0.0, 1.0);

  /// How many passes reached the end, the line the current pass began at, and
  /// whether the current pass has reached the end.
  final int completedCount;
  final int passStart;
  final bool passDone;

  /// The current pass reached the end.
  bool get finished => passDone;

  /// This entry was read through at least once.
  bool get hasCompleted => completedCount > 0;

  /// This entry after the reader was seen at [lineIndex] (the first line on
  /// screen) with [reached] the last one; [atEnd] says the end was in view
  /// long enough to count. Both stores use this, so they cannot disagree.
  ///
  /// A pass starts when the entry is first opened. A finished pass ends the
  /// next time the reader is back near the top, and a new one begins there.
  /// A pass that began in the middle (a citation) never counts as read.
  ReadingEntry afterProgress({
    required int lineIndex,
    required String snippet,
    required int totalLines,
    int? reached,
    bool atEnd = false,
  }) {
    final far = reached ?? lineIndex;
    final top = totalLines * readingPassStartShare;
    var done = passDone;
    var start = passStart;
    var best = furthest;
    var count = completedCount;
    if (done && lineIndex <= top) {
      done = false;
      start = lineIndex;
      best = 0;
    }
    if (far > best) best = far;
    if (atEnd && !done && start <= top) {
      done = true;
      count++;
    }
    return ReadingEntry(
      ref: ref,
      title: title,
      lineIndex: lineIndex,
      snippet: historySnippetOf(snippet),
      openedAt: openedAt,
      openCount: openCount,
      totalLines: totalLines,
      furthest: best,
      completedCount: count,
      passStart: start,
      passDone: done,
    );
  }
}

/// A text the user wrote or pasted.
class UserMaterial {
  const UserMaterial({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserMaterial.fromRow(Map<String, Object?> row) => UserMaterial(
        id: row['id']! as String,
        title: row['title']! as String,
        body: row['body']! as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (row['created_at']! as num).toInt(),
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at']! as num).toInt(),
        ),
      );

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The reference history and links use for this material.
  LibraryRef get ref => LibraryRef.user(id);
}

/// The text kept for an anchor line.
String historySnippetOf(String content) {
  // Knowledge bases before 0.11 kept the script's literal `\n` in letters
  // and notes; snippets saved from them read (and re-anchor) as the text
  // does now, with real line breaks and no leading blank lines.
  final text = content.replaceAll(r'\n', '\n').trim();
  return text.length <= historySnippetLength
      ? text
      : text.substring(0, historySnippetLength);
}

/// Finds the anchor again in the current [lines] (their texts, in order).
///
/// The knowledge base can change between two visits: a story gains or loses
/// lines. The anchor line is [lineIndex] when it still starts with [snippet];
/// otherwise the nearest line that does; otherwise [lineIndex] clamped into
/// the story (the place is approximate then, `exact` is false). Returns null
/// for an empty story.
({int index, bool exact})? reanchorLine(
  List<String> lines,
  int lineIndex,
  String snippet,
) {
  if (lines.isEmpty) return null;
  final want = snippet.trim();
  bool matches(int i) => want.isNotEmpty && lines[i].trim().startsWith(want);
  final clamped = lineIndex.clamp(0, lines.length - 1);
  if (lineIndex >= 0 && lineIndex < lines.length && matches(lineIndex)) {
    return (index: lineIndex, exact: true);
  }
  for (var d = 1; d < lines.length; d++) {
    for (final i in [clamped - d, clamped + d]) {
      if (i >= 0 && i < lines.length && matches(i)) {
        return (index: i, exact: true);
      }
    }
  }
  return (index: clamped, exact: want.isEmpty && lineIndex == clamped);
}

/// Opens, migrates and serves the user database.
class UserDataStore {
  UserDataStore({
    required this.factory,
    required this.path,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final DatabaseFactory factory;

  /// Absolute path of the database file.
  final String path;
  final DateTime Function() _clock;

  Database? _db;
  Future<Database>? _opening;

  Future<Database> get _database {
    final db = _db;
    if (db != null) return Future.value(db);
    return _opening ??= _open();
  }

  Future<Database> _open() async {
    // The version is managed here, not by sqflite: when a newer app wrote
    // this file, sqflite would stamp the older version number back on it and
    // the newer app would then re-run steps that already happened.
    final db = await factory.openDatabase(path);
    await db.execute('PRAGMA foreign_keys = ON');
    final from = await db.getVersion();
    if (from < userDataSchemaVersion) {
      await db.transaction((txn) async {
        for (var v = from; v < userDataSchemaVersion; v++) {
          await userDataMigrations[v](txn);
        }
        await txn.execute('PRAGMA user_version = $userDataSchemaVersion');
      });
    }
    // A newer file keeps its extra tables and columns; this version only
    // touches what it knows.
    _db = db;
    return db;
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    _opening = null;
    await db?.close();
  }

  // ─── Reading history ────────────────────────────────────────────

  /// Records that [ref] was read at [lineIndex] (whose text is [snippet]).
  /// Reading the same item again replaces its anchor and counts the visit.
  Future<void> recordOpen(
    LibraryRef ref, {
    required String title,
    required int lineIndex,
    required String snippet,
    int totalLines = 0,
  }) async {
    final db = await _database;
    final now = _clock().millisecondsSinceEpoch;
    final key = ref.toString();
    final cut = historySnippetOf(snippet);
    await db.transaction((txn) async {
      final changed = await txn.rawUpdate(
        'UPDATE reading_history SET title = ?, line_index = ?, snippet = ?, '
        'opened_at = ?, open_count = open_count + 1, '
        'total_lines = CASE WHEN ? > 0 THEN ? ELSE total_lines END '
        'WHERE ref = ?',
        [title, lineIndex, cut, now, totalLines, totalLines, key],
      );
      if (changed == 0) {
        await txn.insert('reading_history', {
          'ref': key,
          'title': title,
          'line_index': lineIndex,
          'snippet': cut,
          'opened_at': now,
          'total_lines': totalLines,
          'pass_start': lineIndex,
        });
      }
    });
  }

  /// Saves where the reader is now (callers throttle this): the anchor
  /// ([lineIndex], the first line on screen) moves, the furthest line
  /// ([reached], the last line on screen) only grows. A visit that was not recorded
  /// first is ignored.
  Future<void> updateProgress(
    LibraryRef ref, {
    required int lineIndex,
    required String snippet,
    required int totalLines,
    int? reached,
    bool atEnd = false,
  }) async {
    final db = await _database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'reading_history',
        where: 'ref = ?',
        whereArgs: [ref.toString()],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final next = ReadingEntry.fromRow(rows.first).afterProgress(
        lineIndex: lineIndex,
        snippet: snippet,
        totalLines: totalLines,
        reached: reached,
        atEnd: atEnd,
      );
      await txn.update(
        'reading_history',
        {
          'line_index': next.lineIndex,
          'snippet': next.snippet,
          'total_lines': next.totalLines,
          'furthest': next.furthest,
          'completed_count': next.completedCount,
          'pass_start': next.passStart,
          'pass_done': next.passDone ? 1 : 0,
        },
        where: 'ref = ?',
        whereArgs: [ref.toString()],
      );
    });
  }
  /// Every entry by reference, for progress marks on lists.
  Future<Map<String, ReadingEntry>> progressByRef() async {
    final db = await _database;
    final rows = await db.query('reading_history');
    return {
      for (final row in rows)
        row['ref']! as String: ReadingEntry.fromRow(row),
    };
  }

  /// Most recently read first.
  /// [offset] skips that many of the newest (for paging).
  Future<List<ReadingEntry>> recent({int limit = 50, int offset = 0}) async {
    final db = await _database;
    final rows = await db.query(
      'reading_history',
      orderBy: 'opened_at DESC, rowid DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(ReadingEntry.fromRow).toList();
  }

  /// How many items the history holds.
  Future<int> historyCount() async {
    final db = await _database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS n FROM reading_history');
    return (rows.first['n'] as int?) ?? 0;
  }

  /// Removes one item from the history, or all of it when [ref] is null.
  Future<void> clearHistory([LibraryRef? ref]) async {
    final db = await _database;
    await db.delete(
      'reading_history',
      where: ref == null ? null : 'ref = ?',
      whereArgs: ref == null ? null : [ref.toString()],
    );
  }

  // ─── Materials ──────────────────────────────────────────────────

  /// Most recently changed first.
  Future<List<UserMaterial>> materials() async {
    final db = await _database;
    final rows = await db.query(
      'materials',
      orderBy: 'updated_at DESC, rowid DESC',
    );
    return rows.map(UserMaterial.fromRow).toList();
  }

  Future<UserMaterial?> material(String id) async {
    final db = await _database;
    final rows = await db.query(
      'materials',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : UserMaterial.fromRow(rows.first);
  }

  /// Creates a material (when [id] is null: with a new id) or replaces the
  /// title and text of [id]. Returns the saved material.
  Future<UserMaterial> saveMaterial({
    String? id,
    required String title,
    required String body,
  }) async {
    final db = await _database;
    final now = _clock().millisecondsSinceEpoch;
    final cleanTitle = title.trim().isEmpty ? _titleFrom(body) : title.trim();
    final key = id ?? 'm${now.toRadixString(36)}${_serial++}';
    final changed = id == null
        ? 0
        : await db.update(
            'materials',
            {'title': cleanTitle, 'body': body, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [id],
          );
    if (changed == 0) {
      await db.insert('materials', {
        'id': key,
        'title': cleanTitle,
        'body': body,
        'created_at': now,
        'updated_at': now,
      });
    }
    return (await material(key))!;
  }

  Future<void> deleteMaterial(String id) async {
    final db = await _database;
    await db.delete('materials', where: 'id = ?', whereArgs: [id]);
    await clearHistory(LibraryRef.user(id));
  }

  // ─── Bookmarks ──────────────────────────────────────────────────

  /// Only an exact range updates a bookmark. Omitted notes, context and
  /// folder memberships are preserved when the range already exists.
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
    final db = await _database;
    final end = endLineIndex ?? lineIndex;
    return db.transaction((txn) async {
      final now = _clock().millisecondsSinceEpoch;
      final ref = item.toString();
      final existing = await txn.query(
        'bookmarks',
        columns: ['id'],
        where: 'ref = ? AND line_index = ? AND end_line_index = ? AND quote = ?',
        whereArgs: [ref, lineIndex, end, quote ?? snippet],
      );
      final values = {
        'title': title,
        'speaker': speaker.trim(),
        'snippet': _bookmarkSnippetOf(snippet),
        'quote': quote ?? snippet,
        if (beforeText != null) 'before_text': beforeText,
        if (afterText != null) 'after_text': afterText,
        if (collectionId != null) 'collection_id': collectionId,
        if (collectionTitle != null) 'collection_title': collectionTitle,
        if (sourceKind != null) 'source_kind': sourceKind,
        if (note != null) 'note': note.trim(),
        'updated_at': now,
      };
      final String id;
      if (existing.isEmpty) {
        id = const Uuid().v4();
        await txn.insert('bookmarks', {
          'id': id,
          'ref': ref,
          'line_index': lineIndex,
          'end_line_index': end,
          'created_at': now,
          ...values,
        });
      } else {
        id = existing.single['id']! as String;
        await txn.update('bookmarks', values, where: 'id = ?', whereArgs: [id]);
      }
      if (folderIds != null) await _setFolders(txn, id, folderIds);
      return (await _readBookmarks(txn, 'WHERE id = ?', [id])).single;
    });
  }

  /// An intervening save of the same range takes precedence over undo.
  Future<void> restoreBookmark(BookmarkEntry entry) async {
    final db = await _database;
    await db.transaction((txn) async {
      final replacement = await txn.query(
        'bookmarks',
        columns: ['id'],
        where: 'ref = ? AND line_index = ? AND end_line_index = ? AND quote = ?',
        whereArgs: [entry.ref, entry.lineIndex, entry.endLineIndex, entry.quote],
      );
      if (replacement.isNotEmpty) return;
      await txn.insert(
        'bookmarks',
        {
          'id': entry.id,
          'ref': entry.ref,
          'title': entry.title,
          'line_index': entry.lineIndex,
          'end_line_index': entry.endLineIndex,
          'speaker': entry.speaker,
          'snippet': entry.snippet,
          'quote': entry.quote,
          'before_text': entry.beforeText,
          'after_text': entry.afterText,
          'collection_id': entry.collectionId,
          'collection_title': entry.collectionTitle,
          'source_kind': entry.sourceKind,
          'note': entry.note,
          'created_at': entry.createdAt.millisecondsSinceEpoch,
          'updated_at': entry.updatedAt.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      final changes = await txn.rawQuery('SELECT changes() AS n');
      if (changes.single['n'] == 1) {
        await _setFolders(txn, entry.id, entry.folderIds);
      }
    });
  }

  Future<void> updateBookmarkNote(
    String id,
    String note, {
    Set<String>? folderIds,
  }) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.update(
        'bookmarks',
        {
          'note': note.trim(),
          'updated_at': _clock().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (folderIds != null) await _setFolders(txn, id, folderIds);
    });
  }

  Future<void> deleteBookmark(String id) async {
    final db = await _database;
    await db.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteBookmarkAt(LibraryRef item, int lineIndex) async {
    final db = await _database;
    await db.delete(
      'bookmarks',
      where: 'ref = ? AND line_index = ? AND end_line_index = line_index',
      whereArgs: [item.toString(), lineIndex],
    );
  }

  Future<void> clearBookmarks() async {
    final db = await _database;
    await db.delete('bookmarks');
  }

  Future<List<BookmarkFolder>> bookmarkFolders() async {
    final db = await _database;
    final rows = await db.query('bookmark_folders', orderBy: 'rowid');
    return [
      for (final row in rows)
        BookmarkFolder(id: row['id']! as String, name: row['name']! as String),
    ];
  }

  Future<BookmarkFolder> createBookmarkFolder(String name) async {
    final db = await _database;
    final folder = BookmarkFolder(id: const Uuid().v4(), name: name.trim());
    if (folder.name.isEmpty) throw ArgumentError.value(name, 'name');
    await db.insert('bookmark_folders', {'id': folder.id, 'name': folder.name});
    return folder;
  }

  Future<void> renameBookmarkFolder(String id, String name) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    final db = await _database;
    await db.update(
      'bookmark_folders',
      {'name': name.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteBookmarkFolder(String id) async {
    final db = await _database;
    await db.delete('bookmark_folders', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setBookmarkFolders(String id, Set<String> folderIds) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.update(
        'bookmarks',
        {'updated_at': _clock().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _setFolders(txn, id, folderIds);
    });
  }

  // A folder may have disappeared while editing or waiting to undo.
  Future<void> _setFolders(
    Transaction txn,
    String id,
    Set<String> folderIds,
  ) async {
    final batch = txn.batch();
    batch.delete(
      'bookmark_memberships',
      where: 'bookmark_id = ?',
      whereArgs: [id],
    );
    for (final folder in folderIds) {
      batch.rawInsert(
        '''
        INSERT INTO bookmark_memberships (bookmark_id, folder_id)
        SELECT b.id, f.id FROM bookmarks b, bookmark_folders f
        WHERE b.id = ? AND f.id = ?
      ''',
        [id, folder],
      );
    }
    await batch.commit(noResult: true);
  }

  // Folder IDs are UUIDs, so a comma is an unambiguous separator. The
  // subquery keeps each bookmark on one row before pagination.
  Future<List<BookmarkEntry>> _readBookmarks(
    DatabaseExecutor db,
    String clause,
    List<Object?> args,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT b.*, (SELECT group_concat(folder_id) FROM bookmark_memberships
                   WHERE bookmark_id = b.id) AS folder_ids
      FROM bookmarks b $clause
    ''',
      args,
    );
    return rows.map(BookmarkEntry.fromRow).toList();
  }

  Future<List<BookmarkEntry>> bookmarksFor(LibraryRef item) async =>
      _readBookmarks(
        await _database,
        'WHERE ref = ? ORDER BY line_index, end_line_index',
        [item.toString()],
      );

  (String, List<Object?>) _bookmarkFilter(String query, String? folderId) {
    final clauses = <String>[];
    final args = <Object?>[];
    if (folderId != null) {
      clauses.add(
        'id IN (SELECT bookmark_id FROM bookmark_memberships WHERE folder_id = ?)',
      );
      args.add(folderId);
    }
    if (query.trim().isNotEmpty) {
      const fields = [
        'title',
        'speaker',
        'snippet',
        'quote',
        'note',
        'collection_title',
      ];
      final matches = fields.map((f) => 'instr(lower($f), lower(?)) > 0');
      clauses.add('(${matches.join(' OR ')})');
      args.addAll(List.filled(fields.length, query.trim()));
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  /// Newest added first, even after editing a note or folder assignment.
  Future<List<BookmarkEntry>> allBookmarks({
    String query = '',
    String? folderId,
    int? limit,
    int offset = 0,
  }) async {
    final (where, args) = _bookmarkFilter(query, folderId);
    return _readBookmarks(
      await _database,
      '$where ORDER BY created_at DESC, rowid DESC LIMIT ? OFFSET ?',
      [...args, limit ?? -1, offset],
    );
  }

  Future<int> bookmarkCount({String query = '', String? folderId}) async {
    final db = await _database;
    final (where, args) = _bookmarkFilter(query, folderId);
    final rows =
        await db.rawQuery('SELECT COUNT(*) AS n FROM bookmarks $where', args);
    return rows.single['n']! as int;
  }

  // ─── Evidence Boards ────────────────────────────────────────────

  /// Lists all Evidence Boards ordered by most recently updated, with real
  /// node, edge, conflict, unplaced, and step counts.
  Future<List<EvidenceBoardSummary>> listEvidenceBoards() async {
    final db = await _database;
    final boardRows = await db.query(
      'evidence_boards',
      orderBy: 'updated_at DESC, rowid DESC',
    );
    if (boardRows.isEmpty) return const [];

    final nodeRows = await db.query(
      'evidence_nodes',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    final edgeRows = await db.query(
      'evidence_edges',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    final stepCountsRows = await db.rawQuery(
      'SELECT board_id, COUNT(*) AS n FROM evidence_steps GROUP BY board_id',
    );

    final nodesByBoard = <String, List<EvidenceNode>>{};
    for (final row in nodeRows) {
      final node = EvidenceNode.fromRow(row);
      (nodesByBoard[node.boardId] ??= []).add(node);
    }
    final edgesByBoard = <String, List<EvidenceEdge>>{};
    for (final row in edgeRows) {
      final edge = EvidenceEdge.fromRow(row);
      (edgesByBoard[edge.boardId] ??= []).add(edge);
    }
    final stepCounts = <String, int>{
      for (final row in stepCountsRows)
        row['board_id']! as String: (row['n']! as num).toInt(),
    };

    return [
      for (final row in boardRows)
        () {
          final board = EvidenceBoard.fromRow(row);
          final nodes = nodesByBoard[board.id] ?? const <EvidenceNode>[];
          final edges = edgesByBoard[board.id] ?? const <EvidenceEdge>[];
          final snapshot = EvidenceBoardSnapshot(
            board: board,
            nodes: nodes,
            edges: edges,
          );
          return EvidenceBoardSummary(
            board: board,
            nodeCount: nodes.length,
            edgeCount: edges.length,
            conflictCount: countBoardConflicts(snapshot),
            unplacedCount: nodes.where((n) => !n.isPlaced).length,
            stepCount: stepCounts[board.id] ?? 0,
          );
        }(),
    ];
  }

  /// Loads one complete Evidence Board aggregate, or `null` if not found.
  Future<EvidenceBoardSnapshot?> loadEvidenceBoard(String boardId) async {
    final db = await _database;
    final boardRows = await db.query(
      'evidence_boards',
      where: 'id = ?',
      whereArgs: [boardId],
      limit: 1,
    );
    if (boardRows.isEmpty) return null;

    final board = EvidenceBoard.fromRow(boardRows.first);
    final clusterRows = await db.query(
      'evidence_clusters',
      where: 'board_id = ?',
      whereArgs: [boardId],
      orderBy: 'sort_order ASC, rowid ASC',
    );
    final nodeRows = await db.query(
      'evidence_nodes',
      where: 'board_id = ?',
      whereArgs: [boardId],
      orderBy: 'sort_order ASC, created_at ASC, rowid ASC',
    );
    final edgeRows = await db.query(
      'evidence_edges',
      where: 'board_id = ?',
      whereArgs: [boardId],
      orderBy: 'sort_order ASC, created_at ASC, rowid ASC',
    );
    final stepRows = await db.query(
      'evidence_steps',
      where: 'board_id = ?',
      whereArgs: [boardId],
      orderBy: 'step_index ASC, rowid ASC',
    );

    return EvidenceBoardSnapshot(
      board: board,
      clusters: [for (final r in clusterRows) EvidenceCluster.fromRow(r)],
      nodes: [for (final r in nodeRows) EvidenceNode.fromRow(r)],
      edges: [for (final r in edgeRows) EvidenceEdge.fromRow(r)],
      steps: [for (final r in stepRows) EvidenceStep.fromRow(r)],
    );
  }

  /// Atomically persists an entire [EvidenceBoardSnapshot] (board metadata +
  /// clusters, nodes, edges, and storyboard steps).
  Future<void> saveEvidenceBoardSnapshot(EvidenceBoardSnapshot snapshot) async {
    final db = await _database;
    final now = _clock();
    final boardId = snapshot.board.id;

    await db.transaction((txn) async {
      await txn.insert(
        'evidence_boards',
        snapshot.board.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'evidence_clusters',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_nodes',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_edges',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_steps',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );

      final batch = txn.batch();
      for (final cluster in snapshot.clusters) {
        batch.insert(
          'evidence_clusters',
          cluster.copyWith(boardId: boardId).toRow(fallbackNow: now),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final node in snapshot.nodes) {
        batch.insert(
          'evidence_nodes',
          node.copyWith(boardId: boardId).toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final edge in snapshot.edges) {
        batch.insert(
          'evidence_edges',
          edge.copyWith(boardId: boardId).toRow(fallbackNow: now),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final step in snapshot.steps) {
        batch.insert(
          'evidence_steps',
          step.copyWith(boardId: boardId).toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Inserts or updates top-level board metadata without disturbing its child
  /// clusters, nodes, edges, or steps.
  Future<EvidenceBoard> upsertEvidenceBoard(EvidenceBoard board) async {
    final db = await _database;
    final now = _clock();
    final updated = board.copyWith(updatedAt: now);
    final changed = await db.update(
      'evidence_boards',
      {
        'title': updated.title,
        'subtitle': updated.subtitle,
        'game_scope': updated.gameScope,
        'auto_flow': updated.autoFlow.wireValue,
        'updated_at': updated.updatedAt.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    if (changed == 0) {
      await db.insert('evidence_boards', updated.toRow());
    }
    return updated;
  }

  /// Deletes an Evidence Board and cascades cleanly to all child records.
  Future<void> deleteEvidenceBoard(String boardId) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.delete(
        'evidence_steps',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_edges',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_nodes',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_clusters',
        where: 'board_id = ?',
        whereArgs: [boardId],
      );
      await txn.delete(
        'evidence_boards',
        where: 'id = ?',
        whereArgs: [boardId],
      );
    });
  }

  /// Appends [node] to [boardId] (dropping into the Unplaced Evidence Tray when
  /// `node.isPlaced == false`) and bumps the board's `updated_at`.
  Future<EvidenceNode> appendNodeToBoard(
    String boardId,
    EvidenceNode node,
  ) async {
    final db = await _database;
    final now = _clock();
    final saved = node.copyWith(boardId: boardId, updatedAt: now);
    await db.transaction((txn) async {
      await txn.insert(
        'evidence_nodes',
        saved.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.update(
        'evidence_boards',
        {'updated_at': now.millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [boardId],
      );
    });
    return saved;
  }

  /// Finds all Evidence Board nodes across all boards referencing [ref] (used
  /// for bidirectional cited-line markers in `StoryReaderPage`).
  Future<List<({EvidenceBoard board, EvidenceNode node})>> findBoardNodesByRef(
    String ref,
  ) async {
    final clean = ref.trim();
    if (clean.isEmpty) return const [];
    final db = await _database;
    final nodeRows = await db.query(
      'evidence_nodes',
      where: 'ref = ?',
      whereArgs: [clean],
      orderBy: 'updated_at DESC, rowid DESC',
    );
    if (nodeRows.isEmpty) return const [];

    final nodes = [for (final r in nodeRows) EvidenceNode.fromRow(r)];
    final boardIds = {for (final n in nodes) n.boardId}.toList();
    final placeholders = List.filled(boardIds.length, '?').join(', ');
    final boardRows = await db.query(
      'evidence_boards',
      where: 'id IN ($placeholders)',
      whereArgs: boardIds,
    );
    final boardsById = {
      for (final r in boardRows)
        r['id']! as String: EvidenceBoard.fromRow(r),
    };
    return [
      for (final node in nodes)
        if (boardsById.containsKey(node.boardId))
          (board: boardsById[node.boardId]!, node: node),
    ];
  }

  int _serial = 0;

  /// First non-empty line of [body], shortened, as a default title.
  static String _titleFrom(String body) {
    for (final line in body.split('\n')) {
      final t = line.trim();
      if (t.isNotEmpty) return t.length <= 24 ? t : '${t.substring(0, 24)}…';
    }
    return '';
  }
}
