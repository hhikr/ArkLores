import 'dart:io';

import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/gamedata_fixture.dart' show fastTestDatabaseFactory;
import '../../support/temp_dir.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late DateTime now;
  late UserDataStore store;

  UserDataStore open() => UserDataStore(
        factory: fastTestDatabaseFactory,
        path: p.join(dir.path, userDataFileName),
        clock: () => now,
      );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('arklores_userdata_');
    now = DateTime(2026, 10, 5, 12);
    store = open();
  });

  tearDown(() async {
    await store.close();
    await deleteTempDir(dir);
  });

  group('LibraryRef', () {
    test('round-trips every kind', () {
      final refs = [
        const LibraryRef.story('activities/act1/level_a01.txt'),
        const LibraryRef.record('rec_1'),
        LibraryRef.document('char_002', 'operator_profile_bundle'),
        LibraryRef.document('timeline/event:1', 'entry/text'),
        const LibraryRef.user('u1'),
      ];
      for (final ref in refs) {
        expect(LibraryRef.tryParse(ref.toString()), ref);
      }
      expect(refs.last.isOfficial, isFalse);
      expect(refs.first.isOfficial, isTrue);
    });

    test('unknown kinds and empty ids are skipped, not fatal', () {
      expect(LibraryRef.tryParse('video:x'), isNull);
      expect(LibraryRef.tryParse('story:'), isNull);
      expect(LibraryRef.tryParse('no-colon'), isNull);
      expect(LibraryRef.tryParse('record:a:b')!.id, 'a:b');
    });
  });

  group('reading history', () {
    const a = LibraryRef.story('s/a.txt');
    const b = LibraryRef.story('s/b.txt');

    test('one row per item: newest first, anchor replaced, visits counted',
        () async {
      await store.recordOpen(a, title: 'A', lineIndex: 3, snippet: 'first');
      now = now.add(const Duration(minutes: 1));
      await store.recordOpen(b, title: 'B', lineIndex: 0, snippet: 'b0');
      now = now.add(const Duration(minutes: 1));
      await store.recordOpen(a, title: 'A2', lineIndex: 9, snippet: 'second');

      final recent = await store.recent();
      expect(recent.map((r) => r.ref), [a.toString(), b.toString()]);
      expect(recent.first.openCount, 2);
      expect(recent.first.lineIndex, 9);
      expect(recent.first.snippet, 'second');
      expect(recent.first.title, 'A2');
      expect(recent.first.openedAt, now);
    });

    test('the snippet is cut to its limit', () async {
      await store.recordOpen(
        a,
        title: 'A',
        lineIndex: 0,
        snippet: '  ${'x' * 200}',
      );
      expect((await store.recent()).single.snippet, 'x' * historySnippetLength);
    });

    test('clearing one item or everything', () async {
      await store.recordOpen(a, title: 'A', lineIndex: 0, snippet: '');
      await store.recordOpen(b, title: 'B', lineIndex: 0, snippet: '');
      await store.clearHistory(a);
      expect((await store.recent()).map((r) => r.ref), [b.toString()]);
      await store.clearHistory();
      expect(await store.recent(), isEmpty);
    });

    test('the history has no limit and is read a page at a time', () async {
      for (var i = 0; i < 1205; i++) {
        now = now.add(const Duration(seconds: 1));
        await store.recordOpen(
          LibraryRef.story('s/$i.txt'),
          title: '$i',
          lineIndex: 0,
          snippet: '',
        );
      }
      expect(await store.historyCount(), 1205);
      final page = await store.recent(limit: 15, offset: 30);
      expect(page, hasLength(15));
      expect(page.first.title, '1174');
      final last = await store.recent(limit: 15, offset: 1200);
      expect(last.map((e) => e.title), ['4', '3', '2', '1', '0']);
    });
  });

  group('reading progress', () {
    const a = LibraryRef.story('s/a.txt');

    test('the anchor follows the reader, the furthest line only grows',
        () async {
      await store.recordOpen(
        a,
        title: 'A',
        lineIndex: 0,
        snippet: 'x',
        totalLines: 100,
      );
      await store.updateProgress(
        a,
        lineIndex: 40,
        snippet: 'line 40',
        totalLines: 100,
        reached: 55,
      );
      await store.updateProgress(
        a,
        lineIndex: 10,
        snippet: 'line 10',
        totalLines: 100,
        reached: 20,
      );
      final e = (await store.recent()).single;
      expect(e.lineIndex, 10);
      expect(e.snippet, 'line 10');
      expect(e.furthest, 55);
      // The percentage follows the first line on screen, like continue-reading.
      expect(e.progress, closeTo(0.11, 0.001));
      expect(e.finished, isFalse);
      expect((await store.progressByRef()).keys, [a.toString()]);

      await store.updateProgress(
        a,
        lineIndex: 90,
        snippet: 'end',
        totalLines: 100,
        reached: 99,
      );
      // In view, but not for long enough: the end is not reached.
      expect((await store.recent()).single.finished, isFalse);
      expect((await store.recent()).single.furthest, 99);
      await store.updateProgress(
        a,
        lineIndex: 90,
        snippet: 'end',
        totalLines: 100,
        reached: 99,
        atEnd: true,
      );
      final done = (await store.recent()).single;
      expect((done.finished, done.completedCount), (true, 1));
    });

    test('passes: each read from the top to the end counts once; look-ups '
        'do not', () async {
      Future<void> at(int first, int last, {bool end = false}) =>
          store.updateProgress(
            a,
            lineIndex: first,
            snippet: '',
            totalLines: 100,
            reached: last,
            atEnd: end,
          );
      Future<ReadingEntry> now() async => (await store.recent()).single;

      await store.recordOpen(a, title: 'A', lineIndex: 0, snippet: '');
      await at(0, 12);
      await at(40, 52);
      await at(90, 99, end: true);
      expect((await now()).completedCount, 1);
      // Staying at the end, saved again and again, is the same pass.
      await at(90, 99, end: true);
      expect((await now()).completedCount, 1);
      // Looking something up further down does not start a new pass.
      await at(60, 70);
      await at(90, 99, end: true);
      var e = await now();
      expect((e.completedCount, e.finished), (1, true));

      // Back at the top: a new pass, the old count stays.
      await at(0, 12);
      e = await now();
      expect((e.completedCount, e.finished, e.furthest), (1, false, 12));
      await at(88, 99, end: true);
      expect((await now()).completedCount, 2);

      // Many read-throughs add up (each is two writes to a file: kept few
      // enough to stay far from the test timeout on a slow disk).
      for (var i = 0; i < 300; i++) {
        await at(0, 5);
        await at(95, 99, end: true);
      }
      expect((await now()).completedCount, 302);
    });

    test('a pass that began from a citation in the middle never counts',
        () async {
      await store.recordOpen(a, title: 'A', lineIndex: 55, snippet: '');
      await store.updateProgress(
        a,
        lineIndex: 55,
        snippet: '',
        totalLines: 100,
        reached: 70,
      );
      await store.updateProgress(
        a,
        lineIndex: 90,
        snippet: '',
        totalLines: 100,
        reached: 99,
        atEnd: true,
      );
      final e = (await store.recent()).single;
      expect((e.completedCount, e.finished), (0, false));
    });

    test('reopening keeps how far it was read; progress of unknown is null',
        () async {
      await store.recordOpen(a, title: 'A', lineIndex: 0, snippet: '');
      expect((await store.recent()).single.progress, isNull);
      await store.updateProgress(
        a,
        lineIndex: 5,
        snippet: '',
        totalLines: 50,
        reached: 30,
      );
      await store.recordOpen(a, title: 'A', lineIndex: 2, snippet: '');
      final e = (await store.recent()).single;
      expect(e.furthest, 30);
      expect(e.totalLines, 50);
    });
  });

  group('materials', () {
    test('create, edit, list newest first, delete', () async {
      final a = await store.saveMaterial(title: '  ', body: '第一行标题\n正文');
      expect(a.title, '第一行标题');
      now = now.add(const Duration(minutes: 1));
      final b = await store.saveMaterial(title: 'B', body: 'text');
      expect(a.id, isNot(b.id));
      expect((await store.materials()).map((m) => m.title), ['B', '第一行标题']);

      now = now.add(const Duration(minutes: 1));
      final edited =
          await store.saveMaterial(id: a.id, title: 'A2', body: 'changed');
      expect(edited.id, a.id);
      expect(edited.createdAt, a.createdAt);
      expect(edited.updatedAt.isAfter(a.updatedAt), isTrue);
      expect((await store.materials()).first.id, a.id);
      expect((await store.material(a.id))!.body, 'changed');

      await store.deleteMaterial(a.id);
      expect(await store.material(a.id), isNull);
      expect(await store.materials(), hasLength(1));
    });

    test('a long first line becomes a short title', () async {
      final m = await store.saveMaterial(title: '', body: '字' * 80);
      expect(m.title.length, 25);
      expect(m.title.endsWith('…'), isTrue);
    });
  });

  group('reanchorLine', () {
    final lines = ['零', '一一一', '二二二', '三三三', '四四四'];

    test('keeps the anchor while the line is still there', () {
      expect(reanchorLine(lines, 2, '二二'), (index: 2, exact: true));
    });

    test('follows the line when lines were added or removed before it', () {
      final shifted = ['新', '新', ...lines];
      expect(reanchorLine(shifted, 2, '二二'), (index: 4, exact: true));
      expect(reanchorLine(lines.sublist(1), 2, '三三'), (index: 2, exact: true));
    });

    test('takes the nearest of several equal lines', () {
      final twice = ['同', 'x', 'x', 'x', '同'];
      expect(reanchorLine(twice, 3, '同'), (index: 4, exact: true));
    });

    test("a snippet saved with the old knowledge base's literal \\n reads "
        'and re-anchors as the text is now', () {
      final old = historySnippetOf(r'\n\n推演算力已突破上限。');
      expect(old, '推演算力已突破上限。');
      final fixed = ['标题', '推演算力已突破上限。', '拉特兰……爆发。'];
      expect(reanchorLine(fixed, 1, old), (index: 1, exact: true));
      expect(historySnippetOf(r'展信佳。\n恩希亚'), '展信佳。\n恩希亚');
    });

    test('falls back to the clamped position when the text is gone', () {
      expect(reanchorLine(lines, 3, '没有'), (index: 3, exact: false));
      expect(reanchorLine(lines, 99, '没有'), (index: 4, exact: false));
      expect(reanchorLine(const [], 3, '没有'), isNull);
    });
  });

  group('bookmark ranges', () {
    const ref = LibraryRef.story('a');
    Future<BookmarkEntry> save(int start, int end, {Set<String>? folders}) =>
        store.saveBookmark(
          item: ref,
          title: 'Story',
          lineIndex: start,
          endLineIndex: end,
          speaker: 'speaker',
          snippet: 'short',
          quote: '${'x' * 200}\n100% complete',
          beforeText: 'before',
          afterText: 'after',
          sourceKind: 'story',
          collectionId: 'c',
          collectionTitle: 'Chapter',
          folderIds: folders,
        );

    test('v5 preserves single lines alongside nested and overlapping ranges',
        () async {
      final old = await databaseFactoryFfi.openDatabase(store.path);
      for (final step in userDataMigrations.take(5)) {
        await step(old);
      }
      await old.insert('bookmarks', {
        'id': 'legacy',
        'ref': ref.toString(),
        'title': '旧',
        'line_index': 3,
        'snippet': '旧摘录',
        'note': '批注',
        'created_at': 200,
        'updated_at': 300,
      });
      await old.setVersion(5);
      await old.close();
      final legacy = (await store.bookmarksFor(ref)).single;
      expect(legacy.id, 'legacy');
      expect(legacy.endLineIndex, 3);
      expect(legacy.quote, '旧摘录');
      expect(legacy.note, '批注');
      expect(legacy.createdAt.millisecondsSinceEpoch, 200);
      expect(legacy.updatedAt.millisecondsSinceEpoch, 300);
      final outer = await save(3, 8);
      await save(3, 6);
      await save(5, 9);
      expect((await save(3, 8)).id, outer.id);
      expect(
        (await store.bookmarksFor(ref)).map((b) => b.endLineIndex),
        [3, 6, 8, 9],
      );
      await store.deleteBookmarkAt(ref, 3);
      expect(await store.bookmarkCount(), 3);
    });

    test('replacement text at the same coordinates preserves old evidence',
        () async {
      final first = await save(3, 6);
      await store.updateBookmarkNote(first.id, 'original');
      final next = await store.saveBookmark(
        item: ref,
        title: 'Story',
        lineIndex: 3,
        endLineIndex: 6,
        speaker: '',
        quote: 'new text',
        snippet: 'new text',
      );
      expect(next.id, isNot(first.id));
      expect((await store.bookmarksFor(ref)).singleWhere(
        (e) => e.id == first.id,
      ).note, 'original',);
      await store.deleteBookmark(first.id);
      await store.restoreBookmark(first);
      expect(await store.bookmarkCount(), 2);
    });

    test('folder filters, snapshot search and paging use creation order',
        () async {
      final a = await store.createBookmarkFolder('A');
      final b = await store.createBookmarkFolder('B');
      final first = await save(0, 2, folders: {a.id, b.id});
      now = now.add(const Duration(seconds: 1));
      final second = await save(1, 2, folders: {a.id});
      await save(2, 2, folders: {b.id});
      now = now.add(const Duration(seconds: 1));
      await store.updateBookmarkNote(first.id, 'edited');
      expect((await save(0, 2)).folderIds, {a.id, b.id});
      expect(await store.bookmarkCount(query: 'complete', folderId: a.id), 2);
      expect(await store.bookmarkCount(query: 'Chapter'), 3);
      expect(await store.bookmarkCount(query: '_'), 0);
      expect(
        (await store.allBookmarks(folderId: a.id, limit: 1)).single.id,
        second.id,
      );
      expect(
        (await store.allBookmarks(folderId: a.id, offset: 1)).single.note,
        'edited',
      );
      await store.setBookmarkFolders(first.id, {b.id});
      expect(await store.bookmarkCount(folderId: a.id), 1);
      await store.deleteBookmarkFolder(b.id);
      expect(await store.bookmarkCount(), 3);
      expect((await store.allBookmarks()).last.folderIds, isEmpty);
    });

    test('undo keeps a replacement and its newly edited folders', () async {
      final old = await save(4, 5);
      await store.deleteBookmark(old.id);
      final replacement = await save(4, 5);
      final folder = await store.createBookmarkFolder('New');
      await store.updateBookmarkNote(
        replacement.id,
        ' new note ',
        folderIds: {folder.id},
      );
      await store.restoreBookmark(old);
      final result = (await store.allBookmarks()).single;
      expect(result.id, replacement.id);
      expect(result.note, 'new note');
      expect(result.folderIds, {folder.id});
      expect(result.quote, old.quote);
    });

    test('undo across folder changes keeps surviving memberships and text',
        () async {
      final a = await store.createBookmarkFolder('A');
      final b = await store.createBookmarkFolder('B');
      final entry = await save(3, 4, folders: {a.id, b.id});
      await store.deleteBookmark(entry.id);
      await store.deleteBookmarkFolder(b.id);
      await store.renameBookmarkFolder(a.id, ' C ');
      await store.restoreBookmark(entry);
      await store.close();
      store = open();
      expect((await store.bookmarkFolders()).single.name, 'C');
      final restored = (await store.allBookmarks()).single;
      expect(restored.folderIds, {a.id});
      expect(restored.quote, '${'x' * 200}\n100% complete');
      expect(restored.beforeText, 'before');
      expect(restored.afterText, 'after');
      expect(restored.collectionId, 'c');
      expect(restored.collectionTitle, 'Chapter');
      expect(restored.sourceKind, 'story');
      expect(restored.endLineIndex, 4);
      await store.clearBookmarks();
      expect(await store.bookmarkFolders(), hasLength(1));
    });
  });

  group('migrations', () {
    test('a new file gets the current version', () async {
      await store.recent();
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(
        p.join(dir.path, userDataFileName),
      );
      expect(await db.getVersion(), userDataSchemaVersion);
      await db.close();
    });

    test('data survives reopening the file', () async {
      const ref = LibraryRef.story('s/a.txt');
      await store.recordOpen(ref, title: 'A', lineIndex: 12, snippet: 'hi');
      await store.close();
      store = open();
      expect((await store.recent()).single.lineIndex, 12);
    });

    test('an older file is upgraded step by step, data kept', () async {
      // Simulate a file written before the last step existed.
      final path = p.join(dir.path, userDataFileName);
      final old = await databaseFactoryFfi.openDatabase(path);
      await old.execute('CREATE TABLE marker (v TEXT)');
      await old.insert('marker', {'v': 'kept'});
      await old.setVersion(0);
      await old.close();

      store = open();
      await store.recordOpen(
        const LibraryRef.story('s/a.txt'),
        title: 'A',
        lineIndex: 1,
        snippet: 's',
      );
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(await db.getVersion(), userDataSchemaVersion);
      expect((await db.query('marker')).single['v'], 'kept');
      await db.close();
    });

    test('a version 3 file: a story read to the end counts as read once',
        () async {
      final path = p.join(dir.path, userDataFileName);
      final v3 = await databaseFactoryFfi.openDatabase(path);
      for (var i = 0; i < 3; i++) {
        await userDataMigrations[i](v3);
      }
      await v3.setVersion(3);
      Map<String, Object?> row(String ref, int furthest) => {
            'ref': ref,
            'title': ref,
            'line_index': 0,
            'snippet': '',
            'opened_at': 1,
            'total_lines': 100,
            'furthest': furthest,
          };
      await v3.insert('reading_history', row('story:s/done.txt', 98));
      await v3.insert('reading_history', row('story:s/half.txt', 50));
      await v3.close();

      store = open();
      final all = {for (final e in await store.recent()) e.ref: e};
      expect(
        (all['story:s/done.txt']!.completedCount, all['story:s/done.txt']!.finished),
        (1, true),
      );
      expect(
        (all['story:s/half.txt']!.completedCount, all['story:s/half.txt']!.finished),
        (0, false),
      );
    });
    test('a version 1 file (history only) gains progress and materials',
        () async {
      final path = p.join(dir.path, userDataFileName);
      final v1 = await databaseFactoryFfi.openDatabase(path);
      await userDataMigrations.first(v1);
      await v1.insert('reading_history', {
        'ref': 'story:s/a.txt',
        'title': 'A',
        'line_index': 7,
        'snippet': 'old row',
        'opened_at': 1,
      });
      await v1.setVersion(1);
      await v1.close();

      store = open();
      final kept = (await store.recent()).single;
      expect((kept.title, kept.lineIndex, kept.snippet), ('A', 7, 'old row'));
      expect((kept.totalLines, kept.furthest, kept.progress), (0, 0, null));
      final m = await store.saveMaterial(title: 'T', body: 'b');
      expect((await store.materials()).single.id, m.id);
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(await db.getVersion(), userDataSchemaVersion);
      expect(userDataSchemaVersion, 6);
      await db.close();
    });

    test('a file from a newer app is opened, not downgraded or wiped',
        () async {
      final path = p.join(dir.path, userDataFileName);
      await store.recordOpen(
        const LibraryRef.story('s/a.txt'),
        title: 'A',
        lineIndex: 1,
        snippet: 's',
      );
      await store.close();
      final future = await databaseFactoryFfi.openDatabase(path);
      await future.execute('CREATE TABLE later (v TEXT)');
      await future.setVersion(userDataSchemaVersion + 3);
      await future.close();

      store = open();
      expect((await store.recent()).single.lineIndex, 1);
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(await db.getVersion(), userDataSchemaVersion + 3);
      expect(await db.query('later'), isEmpty);
      await db.close();
    });
  });
}
