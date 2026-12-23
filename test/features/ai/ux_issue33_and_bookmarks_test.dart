import 'dart:io';

import 'package:arklores/app.dart';
import 'package:arklores/core/gamedata/story_coverage_models.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/library/portrait_provider.dart';
import 'package:arklores/core/library/portrait_queries.dart';
import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/ai/story_labels_provider.dart';
import 'package:arklores/features/ai/story_reader_page.dart';
import 'package:arklores/features/ai/widgets/name_linked_text.dart';
import 'package:arklores/features/library/story_archives_page.dart';
import 'package:arklores/main.dart' show buildAppTheme;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:arklores/shared/widgets/ef_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/fake_webview.dart';
import '../../support/memory_user_store.dart';
import '../../support/screenshot.dart';
import '../library/library_ui_test.dart' as fixtures;

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    if (shotDir == null) return;
    for (final font in {
      'Roboto': 'assets/fonts/NotoSansSC.ttf',
      'Saira': 'assets/fonts/Saira.ttf',
      'NotoSansSC': 'assets/fonts/NotoSansSC.ttf',
      'EndfieldCipher': 'assets/fonts/EndfieldByButan.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
  });

  Widget wrap(
    Widget home, {
    required List<Override> overrides,
  }) {
    return ProviderScope(
      overrides: overrides,
      child: Consumer(
        builder: (_, ref, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh'),
          theme: buildAppTheme(ref.watch(themeProvider)),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => Shot(child: child!),
          home: home,
        ),
      ),
    );
  }

  testWidgets('toast closes manually and undo expires across routes', (tester) async {
    await tester.pumpWidget(wrap(const Scaffold(body: EmptyState(text: 'empty')), overrides: []));
    final context = tester.element(find.byType(EmptyState));
    expect(find.byType(Hatch), findsNothing);
    showToast(context, 'first');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('first'), findsNothing);
    showToast(context, 'removed', action: SnackBarAction(label: 'undo', onPressed: () {}));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1500));
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    expect(find.text('removed'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.text('removed'), findsNothing);
  });

  void setPhoneSize(WidgetTester tester) {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('SQLite queries & v5 bookmarks store', () {
    test('contextualSpeakerSprite prefers story, then collection, else null',
        () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      addTearDown(db.close);
      await db.execute(
        'CREATE TABLE story_catalog (story_id TEXT, collection_id TEXT)',
      );
      await db.execute(
        'CREATE TABLE story_lines (story_id TEXT, line_index INTEGER, speaker TEXT)',
      );
      await db.execute(
        'CREATE TABLE story_line_portraits (story_id TEXT, line_index INTEGER, sprite TEXT)',
      );
      await db.execute(
        'CREATE TABLE portrait_sprites (sprite TEXT, group_id TEXT)',
      );
      await db.execute(
        'CREATE TABLE portrait_groups (group_id TEXT, operator_entry_id TEXT, lines INTEGER, sprites INTEGER, top_sprite TEXT, speakers INTEGER)',
      );
      await db.execute(
        'CREATE TABLE speaker_names (speaker TEXT, lines INTEGER, top_group TEXT, top_sprite TEXT, highlight INTEGER)',
      );
      await db.execute(
        'CREATE TABLE speaker_portraits (speaker TEXT, group_id TEXT, lines INTEGER, stories INTEGER, top_sprite TEXT)',
      );

      // Two collections both have a speaker called "学生" with different sprites.
      await db.insert('story_catalog', {'story_id': 's1', 'collection_id': 'c1'});
      await db.insert('story_catalog', {'story_id': 's2', 'collection_id': 'c1'});
      await db.insert('story_catalog', {'story_id': 's3', 'collection_id': 'c2'});

      await db.insert('story_lines', {'story_id': 's1', 'line_index': 0, 'speaker': '学生'});
      await db.insert('story_line_portraits', {'story_id': 's1', 'line_index': 0, 'sprite': 'avg_npc_100_1#1'});
      await db.insert('portrait_sprites', {'sprite': 'avg_npc_100_1#1', 'group_id': 'avg_npc_100_1'});

      await db.insert('story_lines', {'story_id': 's3', 'line_index': 0, 'speaker': '学生'});
      await db.insert('story_line_portraits', {'story_id': 's3', 'line_index': 0, 'sprite': 'avg_npc_200_1#1'});
      await db.insert('portrait_sprites', {'sprite': 'avg_npc_200_1#1', 'group_id': 'avg_npc_200_1'});

      // Mark "学生" as ambiguous (3 non-passing non-operator portrait groups).
      await db.insert('portrait_groups', {'group_id': 'g1', 'operator_entry_id': null, 'lines': 20, 'sprites': 1, 'top_sprite': 'g1#1', 'speakers': 1});
      await db.insert('portrait_groups', {'group_id': 'g2', 'operator_entry_id': null, 'lines': 20, 'sprites': 1, 'top_sprite': 'g2#1', 'speakers': 1});
      await db.insert('portrait_groups', {'group_id': 'g3', 'operator_entry_id': null, 'lines': 20, 'sprites': 1, 'top_sprite': 'g3#1', 'speakers': 1});
      await db.insert('speaker_names', {'speaker': '学生', 'lines': 60, 'top_group': 'g1', 'top_sprite': 'g1#1', 'highlight': 1});
      for (final g in ['g1', 'g2', 'g3']) {
        await db.insert('speaker_portraits', {'speaker': '学生', 'group_id': g, 'lines': 20, 'stories': 2, 'top_sprite': '$g#1'});
      }

      // Direct story hit.
      final inS1 = await contextualSpeakerSprite(db, '学生', storyId: 's1');
      expect(inS1?.sprite, 'avg_npc_100_1#1');
      expect(inS1?.scope, PortraitMatchScope.story);

      // Collection fallback from s2 -> c1 -> s1's sprite.
      final inS2 = await contextualSpeakerSprite(db, '学生', storyId: 's2');
      expect(inS2?.sprite, 'avg_npc_100_1#1');
      expect(inS2?.scope, PortraitMatchScope.collection);

      // Different collection gets its own sprite.
      final inS3 = await contextualSpeakerSprite(db, '学生', storyId: 's3');
      expect(inS3?.sprite, 'avg_npc_200_1#1');
      expect(inS3?.scope, PortraitMatchScope.story);

      // Ambiguous detection & local speaker detection.
      expect(await ambiguousHighlightNames(db), contains('学生'));
      expect(await localPortraitSpeakers(db, storyId: 's2'), contains('学生'));
      expect(await localPortraitSpeakers(db, storyId: 'other'), isEmpty);
    });

    test('UserDataStore v5 bookmarks CRUD, search, undo restore and clear',
        () async {
      final dir = await Directory.systemTemp.createTemp('arklores_bm_');
      addTearDown(() => dir.delete(recursive: true));
      final store = UserDataStore(
        factory: databaseFactoryFfi,
        path: p.join(dir.path, userDataFileName),
      );
      addTearDown(store.close);

      const ref = LibraryRef.story('activities/act1/story.txt');
      final saved = await store.saveBookmark(
        item: ref,
        title: '覆潮之下 · 潮汐',
        lineIndex: 12,
        speaker: '斯卡蒂',
        snippet: '海风吹过盐风城的码头。',
        note: '海嗣伏笔',
      );
      expect(await store.bookmarkCount(), 1);
      expect((await store.bookmarksFor(ref)).single.note, '海嗣伏笔');

      // Upsert on same (ref, line_index) preserves note when note is null.
      final updated = await store.saveBookmark(
        item: ref,
        title: '覆潮之下 · 潮汐',
        lineIndex: 12,
        speaker: '斯卡蒂',
        snippet: '海风吹过盐风城的码头。',
      );
      expect(updated.id, saved.id);
      expect(updated.note, '海嗣伏笔');

      // Search matches note or snippet.
      expect((await store.allBookmarks(query: '伏笔')).length, 1);
      expect((await store.allBookmarks(query: '不存在')).isEmpty, isTrue);

      // Delete & restore (undo).
      await store.deleteBookmark(saved.id);
      expect(await store.bookmarkCount(), 0);
      await store.restoreBookmark(saved);
      expect(await store.bookmarkCount(), 1);

      await store.clearBookmarks();
      expect(await store.bookmarkCount(), 0);
    });
  });

  testWidgets('Issue 33.1 (Plan B): SideStory shelf merges Intermezzi and offers Storyline view',
      (tester) async {
    setPhoneSize(tester);
    final sideStories = <LibraryCollection>[
      const LibraryCollection(
        id: 'act_a',
        kind: 'sidestory',
        name: '叙拉古人',
        stories: 18,
        others: 0,
        startTime: 1667260800,
      ),
      const LibraryCollection(
        id: 'act_b',
        kind: 'sidestory',
        name: '生于黑夜',
        stories: 14,
        others: 0,
        startTime: 1587427200,
      ),
      const LibraryCollection(
        id: 'act_c',
        kind: 'sidestory',
        name: '遗尘漫步',
        stories: 16,
        others: 0,
        startTime: 1618444800,
      ),
    ];
    final storylines = <StorylineGroup>[
      StorylineGroup(
        id: 'ssLine_1',
        name: '方舟',
        type: 'CONTINUE',
        sortOrder: 1,
        nodes: [
          StorylineNode(
            locationId: 'loc_1',
            collection: sideStories[1],
            nodeType: 'STORY_SET',
            storySetType: 'SS',
            sortOrder: 10,
          ),
          StorylineNode(
            locationId: 'loc_2',
            collection: sideStories[2],
            nodeType: 'STORY_SET',
            storySetType: 'SS',
            sortOrder: 20,
          ),
        ],
      ),
    ];
    await tester.pumpWidget(
      wrap(
        const StoryArchivesPage(),
        overrides: [
          ...fixtures.overrides(MemoryUserStore()),
          archiveCollectionsProvider.overrideWith((ref) async => sideStories),
          allStorylinesProvider.overrideWith((ref) async => storylines),
          collectionsOfKindProvider('sidestory')
              .overrideWith((ref) async => sideStories),
          sideStoryStorylinesProvider.overrideWith((ref) async => storylines),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Story Archives shows both SideStory & Intermezzi in flat list + Movements.
    expect(find.text('叙拉古人'), findsOneWidget);
    expect(find.text('生于黑夜'), findsOneWidget);
    expect(find.byKey(const ValueKey('archives-movements')), findsOneWidget);

    // Movements opens the map. Switch to the portrait list for drill-down.
    await tester.tap(find.byKey(const ValueKey('archives-movements')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storylines-map')), findsOneWidget);
    await tester.tap(find.byTooltip('切换竖屏列表'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storyline-group-ssLine_1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('storyline-group-ssLine_1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storyline-detail-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('storyline-node-loc_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('storyline-node-loc_2')), findsOneWidget);
  });

  testWidgets('Issue 33.2: double back shows exit toast then pops app',
      (tester) async {
    setPhoneSize(tester);
    InAppWebViewPlatform.instance = FakeWebViewPlatform();
    var popped = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') popped = true;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      wrap(
        const MainShell(),
        overrides: [
          ...fixtures.overrides(MemoryUserStore()),
          initialApiConfigProvider.overrideWithValue(const LLMConfig()),
          initialMainTabIndexProvider.overrideWithValue(2),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // First back press shows toast and does not exit.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isFalse);
    expect(find.text('再按一次退出 ArkLores'), findsOneWidget);
    await shoot(tester, '02_double_back_exit_toast');

    // Second back press within 2 seconds exits.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
  });

  testWidgets(
      'Issue 33.3: reader filters absent ambiguous nouns and resolves local portrait',
      (tester) async {
    setPhoneSize(tester);
    const lines = [
      StoryLineEntry(
        lineIndex: 0,
        speaker: '凯尔希',
        content: '那位学生和他的父亲早已离开乌萨斯，只有阿米娅还记得这段往事。',
      ),
      StoryLineEntry(
        lineIndex: 1,
        speaker: '学生',
        content: '老师，我还在这里。',
      ),
    ];
    await tester.pumpWidget(
      wrap(
        const StoryReaderPage(storyId: 'activities/act_school/st_01.txt'),
        overrides: [
          ...fixtures.overrides(MemoryUserStore()),
          hasPortraitIndexProvider.overrideWith((ref) async => true),
          storyHighlightNamesProvider(
            (storyId: 'activities/act_school/st_01.txt', collectionId: null),
          ).overrideWith((ref) async => const ['学生', '阿米娅']),
          contextualPortraitProvider(
            (
              speaker: '学生',
              storyId: 'activities/act_school/st_01.txt',
              collectionId: null,
            ),
          ).overrideWith(
            (ref) async => const ContextualPortrait(
              sprite: 'avg_npc_100_1#1\$1',
              scope: PortraitMatchScope.story,
              localGroups: 1,
            ),
          ),
          speakerPortraitsProvider('学生').overrideWith(
            (ref) async => const SpeakerPortraits(
              speaker: '学生',
              lines: 42,
              topSprite: 'avg_npc_999_1#1\$1',
              highlight: true,
              groups: [],
            ),
          ),
          storyFullLinesProvider.overrideWith((ref, id) async => lines),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // "父亲" is not underlined, while "学生" and "阿米娅" are.
    final underlinedWords = <String>[];
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(NameLinkedText),
        matching: find.byType(Text),
      ),
    )) {
      text.textSpan?.visitChildren((span) {
        if (span is TextSpan &&
            span.style?.decoration == TextDecoration.underline &&
            span.text != null) {
          underlinedWords.add(span.text!);
        }
        return true;
      });
    }
    expect(underlinedWords, ['学生', '阿米娅']);

    // Tap "学生" in the first line to open the contextual portrait preview card.
    final firstLine = find.byType(NameLinkedText).first;
    final topLeft = tester.getTopLeft(firstLine);
    await tester.tapAt(topLeft + const Offset(48, 12));
    await tester.pumpAndSettle();
    expect(find.text('本篇立绘'), findsOneWidget);
    await shoot(tester, '03_context_portrait_disambiguation');
  });

  testWidgets('Bookmarks: long-press action card, inline note, and story sheet',
      (tester) async {
    setPhoneSize(tester);
    final store = MemoryUserStore();
    const storyId = 'activities/act_tides/st_01.txt';
    await store.saveBookmark(
      item: const LibraryRef.story(storyId),
      title: '覆潮之下 · 潮汐',
      lineIndex: 1,
      speaker: '斯卡蒂',
      snippet: '大海正在呼唤它的血亲，盐风城的夜晚不会平静。',
      note: '关键伏笔：与后续愚人号伊比利亚线呼应',
    );
    const lines = [
      StoryLineEntry(
        lineIndex: 0,
        speaker: '歌蕾蒂娅',
        content: '这座城镇已经腐朽得太久了，但我们仍需查明真相。',
      ),
      StoryLineEntry(
        lineIndex: 1,
        speaker: '斯卡蒂',
        content: '大海正在呼唤它的血亲，盐风城的夜晚不会平静。',
      ),
      StoryLineEntry(
        lineIndex: 2,
        speaker: '幽灵鲨',
        content: '听啊，那歌声是从深海之下传来的。',
      ),
    ];

    await tester.pumpWidget(
      wrap(
        const StoryReaderPage(storyId: storyId),
        overrides: [
          ...fixtures.overrides(store),
          storyFullLinesProvider.overrideWith((ref, id) async => lines),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Existing bookmark mark and inline note are visible.
    expect(find.byKey(const ValueKey('line-bookmark-mark-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-bookmark-note-1')), findsOneWidget);

    final third = find.textContaining('那歌声是从深海之下传来的');
    await tester.tap(third);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-copy')), findsNothing);
    await tester.tap(third);
    await tester.pumpAndSettle();
    await tester.longPress(third);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('story-line-selected-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-action-bookmark')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-action-note')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-action-copy')), findsOneWidget);
    await shoot(tester, '04_reader_line_action_card');
    await tester.tap(find.textContaining('查明真相'));
    await tester.pumpAndSettle();
    await shoot(tester, 'selection_range');
    for (var i = 1; i <= 2; i++) {
      final prior = find.byKey(ValueKey('story-line-selected-${i - 1}'));
      final next = find.byKey(ValueKey('story-line-selected-$i'));
      expect(tester.getBottomLeft(prior).dy, closeTo(tester.getTopLeft(next).dy, 0.01));
    }
    await tester.tap(find.byKey(const ValueKey('line-action-bookmark')));
    await tester.pumpAndSettle();
    await shoot(tester, 'selection_sheet');
    expect(find.byKey(const ValueKey('quote-start')), findsNothing);
    expect(find.byKey(const ValueKey('line-action-close')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bookmark-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('story-line-selected-2')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('line-action-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('story-line-selected-2')), findsNothing);
    expect(find.byKey(const ValueKey('line-bookmark-mark-2')), findsOneWidget);
    final multi = store.bookmarks.values.singleWhere((b) => b.lineIndex == 0);
    expect(multi.endLineIndex, 2);
    expect(multi.quote, contains(lines[1].content));

    // Dismiss toast before tapping bottom-right dock tool button.
    ScaffoldMessenger.of(
      tester.element(find.byType(StoryReaderPage)),
    ).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    // Open tool tray -> open story bookmarks sheet.
    await tester.tap(find.byKey(const ValueKey('story-reader-tools')));
    await tester.pumpAndSettle();
    expect(find.text('本篇书签（2）'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-reader-bookmarks')));
    await tester.pumpAndSettle();
    for (final id in store.bookmarks.keys) {
      expect(find.byKey(ValueKey('story-bookmark-$id')), findsOneWidget);
    }
    await shoot(tester, '05_story_bookmarks_sheet');
    Navigator.of(tester.element(find.text('本篇书签'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('line-bookmark-mark-1')));
    await tester.pumpAndSettle();
    for (final id in store.bookmarks.keys) {
      expect(find.byKey(ValueKey('story-bookmark-$id')), findsOneWidget);
    }
    await tester.tap(find.byKey(ValueKey('story-bookmark-${multi.id}')));
    await tester.pumpAndSettle();
    for (final line in lines) {
      expect(find.byKey(ValueKey('story-line-target-${line.lineIndex}')), findsOneWidget);
    }

    // A note creates a second bookmark starting at the same line. Dismissing
    // the editor leaves the selection intact, without writing anything.
    await tester.longPress(find.textContaining('查明真相'));
    await tester.pumpAndSettle();
    final annotate = find.byKey(const ValueKey('line-action-note'));
    final note = find.byKey(const ValueKey('bookmark-note'));
    await tester.tap(annotate);
    await tester.pumpAndSettle();
    await tester.enterText(note, '临时批注');
    Navigator.of(tester.element(note)).pop();
    await tester.pumpAndSettle();
    expect(store.bookmarks, hasLength(2));
    await tester.tap(annotate);
    await tester.pumpAndSettle();
    await tester.enterText(note, '另一条线索');
    await tester.tap(find.byKey(const ValueKey('bookmark-save')));
    await tester.pumpAndSettle();
    expect(store.bookmarks, hasLength(3));
    expect(store.bookmarks[multi.id]!.note, isEmpty);
    expect(find.text('另一条线索'), findsOneWidget);
    final scope = ProviderScope.containerOf(tester.element(find.text('另一条线索')), listen: false);
    scope.read(nicknameProvider.notifier).state = 'Test';
    await tester.pumpAndSettle();
    expect(find.text('Dr.Test 批注'), findsWidgets);
  });

  testWidgets('BookmarksPage: search, game filter, undo delete, and export',
      (tester) async {
    setPhoneSize(tester);
    final store = MemoryUserStore();
    await store.saveBookmark(
      item: const LibraryRef.story('activities/act_tides/st_01.txt'),
      title: '覆潮之下 · 潮汐',
      lineIndex: 14,
      speaker: '斯卡蒂',
      snippet: '大海正在呼唤它的血亲，盐风城的夜晚不会平静。',
      note: '海嗣主线重要伏笔',
    );
    await store.saveBookmark(
      item: const LibraryRef.story('ef/missions/c17m2.txt'),
      title: '终末地 · 角色纪事',
      lineIndex: 28,
      speaker: '佩丽卡',
      snippet: '协议核心的读数出现异常波动，请立即确认塔卫二地表信号。',
      note: '协议技术与源石机制对照',
    );
    await store.saveBookmark(
      item: const LibraryRef.story('main/14/st_10.txt'),
      title: '慈悲灯塔 · 终章',
      lineIndex: 82,
      speaker: '特蕾西娅',
      snippet: '愿这片大地上的每一个人，都能拥有选择明天的权利。',
    );

    await tester.pumpWidget(
      wrap(
        const BookmarksPage(),
        overrides: fixtures.overrides(store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('bookmarks-game-filter')), findsOneWidget);
    expect(find.text('覆潮之下 · 潮汐'), findsOneWidget);
    expect(find.text('终末地 · 角色纪事'), findsOneWidget);
    await shoot(tester, '06_bookmarks_page');

    // Export to My Materials.
    await tester.tap(find.byKey(const ValueKey('bookmarks-export')));
    await tester.pumpAndSettle();
    expect((await store.materials()).length, 1);

    // Search filters list.
    await tester.enterText(
      find.byKey(const ValueKey('bookmarks-search')),
      '佩丽卡',
    );
    await tester.pumpAndSettle();
    expect(find.text('终末地 · 角色纪事'), findsOneWidget);
    expect(find.text('覆潮之下 · 潮汐'), findsNothing);
  });
}
