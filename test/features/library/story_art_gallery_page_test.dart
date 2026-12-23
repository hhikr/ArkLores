import 'dart:io';

import 'package:arklores/core/gamedata/story_art_pack.dart';
import 'package:arklores/core/gamedata/story_art_pack_provider.dart';
import 'package:arklores/core/library/collection_story_art.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/library/story_art.dart';
import 'package:arklores/core/library/story_art_gallery.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/library/collection_art_page.dart';
import 'package:arklores/features/library/portrait_sheet.dart';
import 'package:arklores/features/library/story_art_gallery_page.dart';
import 'package:arklores/features/library/story_art_viewer.dart';
import 'package:arklores/features/library/story_cover_tile.dart';
import 'package:arklores/features/materials/materials_page.dart';
import 'package:arklores/main.dart' show buildAppTheme;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/memory_user_store.dart';
import '../../support/screenshot.dart';
import '../../support/sqlite.dart';
import '../../support/story_art_pack_fixture.dart';
import '../../support/temp_dir.dart';
import 'collection_art_test.dart' as collection;
import 'library_ui_test.dart' as fixtures;
import 'story_art_viewer_test.dart' show memoryPack;

class _Pack extends StoryArtPack {
  _Pack(this.art, this.portraits) : super('memory');
  final StoryArtPack art;
  final Map<String, PortraitLayers?> portraits;
  @override
  Future<bool> get installed async => true;
  @override
  Future<Map<(String, String), StoryArtInfo>> artInfo(
    Iterable<(String, String)> keys,
  ) =>
      art.artInfo(keys);
  @override
  Future<StoryArtImage?> artImage(String image, String kind) =>
      art.artImage(image, kind);
  @override
  Future<StoryArtTitle?> artTitle(String image) => art.artTitle(image);
  @override
  Future<PortraitLayers?> layers(String sprite) async => portraits[sprite];
}

Future<void> settle(WidgetTester tester) async {
  await collection.settle(tester);
  if (Platform.environment['T7_REAL_DATA'] == 'true') {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }
  }
}

void main() {
  final real = Platform.environment['T7_REAL_DATA'] == 'true';
  late Directory dir;
  late StoryArtPack pack;
  late StoryArtGallery gallery;
  List<ShelfSummary> realShelves = [];
  List<({String type, int count})> realCodex = [];
  setUpAll(() async {
    useSqfliteFfi();
    for (final font in {
      'Roboto': 'assets/fonts/NotoSansSC.ttf',
      'Saira': 'assets/fonts/Saira.ttf',
      'NotoSansSC': 'assets/fonts/NotoSansSC.ttf',
      'EndfieldCipher': 'assets/fonts/EndfieldByButan.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
    dir = await Directory.systemTemp.createTemp('gallery-page');
    final path = real
        ? File('build/story_art/arklores_story_art_zh.db').absolute.path
        : (await createStoryArtPack(dir)).path;
    final source = StoryArtPack(path);
    if (real) {
      final db = await databaseFactoryFfi.openDatabase(
        File('build/gamedata_portraits/arklores_gamedata_zh.db').absolute.path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      gallery = await readStoryArtGallery(db, source);
      realShelves = await shelfSummaries(db);
      realCodex = await codexTypes(db);
      await db.close();
    } else {
      gallery = StoryArtGallery(
        available: true,
        groups: [
          for (final id in ['first', 'second'])
            GalleryArtGroup(id, id, [
              for (var i = 0; i < 3; i++)
                CollectionArtShot(
                  id,
                  id,
                  StoryArtShot(kind: 'cg', image: 'cg', at: i),
                ),
              CollectionArtShot(
                id,
                id,
                const StoryArtShot(kind: 'scene', image: 'scene', at: 8),
              ),
            ]),
        ],
        portraits: const [
          GalleryPortrait('Alpha', 'same', 20),
          GalleryPortrait('Alias', 'same', 12),
          GalleryPortrait('Beta', 'whole', 10),
          GalleryPortrait('夕', 'whole', 5),
        ],
        search: const GallerySearchIndex(
          storyLabels: {'first': 'Book One first', 'second': 'Book Two second'},
          storySpeakers: {
            'first': {'Alpha', '夕'},
            'second': {'Beta'},
          },
        ),
      );
    }
    final art = await memoryPack(path, [
      for (final kind in ['cg', 'scene'])
        for (final shot in gallery.shots(kind).take(60))
          (shot.shot.image, kind),
    ]);
    pack = _Pack(art, {
      for (final p in gallery.portraits.take(20))
        p.sprite: await source.layers(p.sprite),
    });
    await source.close();
  });
  tearDownAll(() async => deleteTempDir(dir));

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    bool dark = false,
    bool empty = false,
    bool folded = true,
    MemoryUserStore? store,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...fixtures.overrides(store ?? MemoryUserStore()),
          if (real) ...[
            shelfSummariesProvider
                .overrideWith((ref, game) async => realShelves),
            codexTypesProvider.overrideWith((ref, game) async => realCodex),
          ],
          initialThemeProvider
              .overrideWithValue(dark ? AppTheme.ark : AppTheme.endfield),
          initialStoryArtFoldedProvider.overrideWithValue(folded),
          storyArtPackProvider.overrideWith((ref) async => pack),
          storyArtGalleryProvider.overrideWith(
            (ref) async => empty ? const StoryArtGallery() : gallery,
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: buildAppTheme(ref.watch(themeProvider)),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (_, child) => Shot(child: child!),
            home: home,
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.textContaining(label).first);
    await settle(tester);
  }

  testWidgets('materials keeps bookmarks beside search and on the Mine tab',
      (tester) async {
    await pump(tester, const MaterialsPage(), empty: true);
    final bookmarks = find.byKey(const ValueKey('library-bookmarks'));
    final search = find.byKey(const ValueKey('library-search'));
    expect(bookmarks, findsOneWidget);
    expect(tester.getCenter(bookmarks).dy, tester.getCenter(search).dy);
    await tester.tap(find.byKey(const ValueKey('library-tab-2')));
    await settle(tester);
    await tester.tap(bookmarks);
    await settle(tester);
    expect(find.text('收藏夹'), findsOneWidget);
    expect(find.text('故事集'), findsOneWidget);
  });

  testWidgets(
    'both gallery sections put two collection covers on one row',
    (tester) async {
      await pump(tester, const StoryArtGalleryPage());
      for (final (label, kind) in [('背景', 'scene'), ('CG', 'cg')]) {
        await tab(tester, label);
        final first =
            tester.getRect(find.byKey(ValueKey('gallery-group-$kind-first')));
        final second =
            tester.getRect(find.byKey(ValueKey('gallery-group-$kind-second')));
        expect(first.top, second.top);
        expect(first.right, lessThan(second.left));
      }
    },
    skip: real,
  );

  testWidgets('folders and source groups open only their own bookmarks',
      (tester) async {
    final store = MemoryUserStore();
    final folder = await store.createBookmarkFolder('待核实');
    await store.saveBookmark(
      item: const LibraryRef.story('main/s1'),
      title: '第一节',
      lineIndex: 1,
      speaker: '',
      snippet: '开场',
      collectionId: 's',
      collectionTitle: '序幕',
      folderIds: {folder.id},
    );
    await store.saveBookmark(
      item: const LibraryRef.record('timeline/e'),
      title: '事件',
      lineIndex: 0,
      speaker: '',
      snippet: '年表事件',
      sourceKind: 'timeline',
    );
    await pump(tester, const BookmarksPage(), store: store);
    await tab(tester, '收藏夹');
    await tab(tester, '待核实');
    expect(find.byKey(const ValueKey('bookmarks-game-filter')), findsNothing);
    expect(find.text('开场'), findsOneWidget);
    expect(find.text('年表事件'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('page-back')));
    await settle(tester);
    await tab(tester, '故事集');
    expect(find.text('序幕'), findsOneWidget);
    await tab(tester, '泰拉年表');
    expect(find.byKey(const ValueKey('bookmarks-game-filter')), findsNothing);
    expect(find.text('年表事件'), findsOneWidget);
    expect(find.text('开场'), findsNothing);
  });

  testWidgets('folder management keeps the original bookmark', (tester) async {
    final store = MemoryUserStore();
    final folder = await store.createBookmarkFolder('临时');
    await store.saveBookmark(
      item: const LibraryRef.story('a/1_end.txt'),
      title: '第一节',
      lineIndex: 0,
      speaker: '',
      snippet: '原文',
      folderIds: {folder.id},
    );
    await pump(tester, const BookmarksPage(), store: store);
    await tab(tester, '收藏夹');
    expect(find.text('1 条书签'), findsOneWidget);
    await tester.tap(find.byTooltip('重命名收藏夹'));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('bookmark-folder-name')),
      '线索',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(find.text('线索'), findsOneWidget);
    await tester.tap(find.byTooltip('删除收藏夹'));
    await settle(tester);
    await tester.tap(find.text('删除收藏夹'));
    await settle(tester);
    expect(await store.bookmarkFolders(), isEmpty);
    expect((await store.allBookmarks()).single.folderIds, isEmpty);
  });

  testWidgets('legacy stories resolve their collection and share a cover',
      (tester) async {
    final store = MemoryUserStore();
    for (final id in ['a/1_end.txt', 'a/2_beg.txt']) {
      await store.saveBookmark(
        item: LibraryRef.story(id),
        title: id,
        lineIndex: 0,
        speaker: '',
        snippet: '旧书签',
      );
    }
    await pump(tester, const BookmarksPage(), store: store, dark: true);
    await tab(tester, '故事集');
    expect(find.text('风暴瞭望'), findsOneWidget);
    await tab(tester, '风暴瞭望');
    expect(find.text('旧书签'), findsNWidgets(2));
  });

  testWidgets('export includes full quotes from every page', (tester) async {
    final store = MemoryUserStore();
    for (var i = 0; i < 32; i++) {
      await store.saveBookmark(
        item: const LibraryRef.story('s'),
        title: '节选$i',
        speaker: '',
        lineIndex: i,
        snippet: '首行',
        quote: '首行\n尾行$i。',
      );
    }
    await pump(tester, const BookmarksPage(), store: store);
    expect(find.text('节选31'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bookmarks-export')));
    await settle(tester);
    final body = (await store.materials()).single.body;
    expect(body, contains('尾行0。'));
    expect(body, contains('尾行31。'));
    await tester.tap(find.byKey(const ValueKey('bookmarks-next')).first);
    await settle(tester);
    expect(find.text('节选31'), findsNothing);
  });

  testWidgets(
    'each speaker is one entry and opens by name',
    (tester) async {
      await pump(tester, const StoryArtGalleryPage());
      expect(find.text('立绘 4'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('gallery-portrait-Alias')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('gallery-portrait-夕')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('gallery-portrait-夕')));
      await settle(tester);
      final sheet = tester.widget<PortraitSheet>(find.byType(PortraitSheet));
      expect(sheet.speaker, '夕');
      expect(sheet.origin, PortraitOrigin.materials);
      expect(tester.takeException(), isNull);
    },
    skip: real,
  );

  testWidgets(
    'blocked names and single characters stay listed',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'ask_blocked_names': '["Alpha","夕"]',
      });
      await pump(tester, const StoryArtGalleryPage());
      await tester.enterText(find.byType(TextField), '夕');
      await settle(tester);
      expect(find.text('立绘 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('gallery-portrait-夕')), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Alpha');
      await settle(tester);
      expect(
        find.byKey(const ValueKey('gallery-portrait-Alpha')),
        findsOneWidget,
      );
    },
    skip: real,
  );

  testWidgets(
    'one search for all three kinds; words open what they find',
    (tester) async {
      await pump(tester, const StoryArtGalleryPage());
      await tab(tester, 'CG');
      expect(find.byType(ArtThumbnail), findsNothing);
      await tester.enterText(find.byType(TextField), 'Book Two');
      await settle(tester);
      expect(find.text('CG 3'), findsOneWidget);
      expect(find.text('背景 1'), findsOneWidget);
      expect(find.byType(ArtThumbnail), findsNWidgets(3));
      expect(
        find.byKey(const ValueKey('gallery-group-cg-first')),
        findsNothing,
      );
      await tab(tester, '背景');
      expect(find.byType(ArtThumbnail), findsOneWidget);
      await tab(tester, '立绘');
      expect(
        find.byKey(const ValueKey('gallery-portrait-Beta')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('gallery-portrait-Alpha')),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), 'nothing at all');
      await settle(tester);
      expect(find.text('没有符合条件的图片'), findsOneWidget);
      await tester.tap(find.byTooltip('清除搜索'));
      await settle(tester);
      expect(find.text('立绘 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: real,
  );

  testWidgets(
      'timeline picker returns the full-screen choice, without portraits',
      (tester) async {
    StoryArtShot? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              picked = await Navigator.of(context).push<StoryArtShot>(
                MaterialPageRoute(
                  builder: (_) =>
                      const StoryArtGalleryPage(pickTimelineArt: true),
                ),
              );
            },
            child: const Text('pick'),
          ),
        ),
      ),
      folded: false,
    );
    await tester.tap(find.text('pick'));
    await settle(tester);
    expect(find.textContaining('立绘 '), findsNothing);
    expect(find.byType(ArtThumbnail), findsWidgets);
    if (real) await shoot(tester, 'timeline_art_gallery');
    await tab(tester, 'CG');
    await tester.tap(find.byType(ArtThumbnail).first);
    await settle(tester);
    final page =
        tester.widget<StoryArtViewer>(find.byType(StoryArtViewer)).pages.single;
    if (real) await shoot(tester, 'timeline_art_viewer');
    await tester.tap(find.text('设为年表节点图片'));
    await settle(tester);
    expect(picked?.image, page.shot!.image);
    expect(picked?.kind, 'cg');
    expect(find.byType(StoryArtGalleryPage), findsNothing);
  });

  testWidgets(
    'a group folds by the setting and opens one picture',
    (tester) async {
      await pump(tester, const StoryArtGalleryPage());
      await tab(tester, 'CG');
      await tester.tap(find.byKey(const ValueKey('gallery-group-cg-first')));
      await settle(tester);
      expect(find.byType(ArtThumbnail), findsNWidgets(3));
      await tester.tap(find.byType(ArtThumbnail).at(2));
      await settle(tester);
      final viewer = tester.widget<StoryArtViewer>(find.byType(StoryArtViewer));
      expect(viewer.pages.length, 1);
      expect(viewer.pages.single.storyId, 'first');
      expect(viewer.pages.single.shot!.number, 3);
      expect(viewer.pages.single.shot!.total, 6);
      await tester.tap(find.byTooltip('关闭'));
      await settle(tester);
      await pump(tester, const StoryArtGalleryPage(), folded: false);
      await tab(tester, 'CG');
      expect(find.byType(ArtThumbnail), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('gallery-group-cg-first')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('gallery-group-cg-first')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
    skip: real,
  );

  testWidgets(
    'gallery folds reset after leaving the page',
    (tester) async {
      await pump(tester, const StoryArtGalleryPage());
      await tab(tester, 'CG');
      await tester.tap(find.byKey(const ValueKey('gallery-group-cg-first')));
      await settle(tester);
      expect(find.byType(ArtThumbnail), findsNWidgets(3));
      await pump(tester, const StoryArtGalleryPage());
      await tab(tester, 'CG');
      expect(find.byType(ArtThumbnail), findsNothing);
    },
    skip: real,
  );

  testWidgets('empty category and missing-pack shelf', (tester) async {
    await pump(tester, const StoryArtGalleryPage(), empty: true);
    expect(find.text('没有符合条件的图片'), findsOneWidget);
    await pump(tester, const MaterialsPage(), empty: true);
    expect(find.byKey(const ValueKey('shelf-art-gallery')), findsNothing);
    await pump(tester, const MaterialsPage());
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('shelf-art-gallery')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('剧情美术'), findsOneWidget);
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('shelf-art-gallery')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('shelf-art-gallery')));
    await settle(tester);
    expect(find.byType(StoryArtGalleryPage), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets(
      'real gallery screenshots $mode',
      (tester) async {
        await pump(tester, const MaterialsPage(), dark: dark);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('shelf-art-gallery')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
        await shoot(tester, 'shelves_$mode');
        await pump(tester, const StoryArtGalleryPage(), dark: dark);
        await shoot(tester, 'portraits_$mode');
        await tester.enterText(find.byType(TextField), '夕');
        await settle(tester);
        await shoot(tester, 'search_$mode');
        await tester.enterText(find.byType(TextField), '');
        await settle(tester);
        await tab(tester, 'CG');
        await shoot(tester, 'cg_folded_$mode');
        await tester.tap(find.byType(StoryCoverTile).first);
        await settle(tester);
        await shoot(tester, 'cg_$mode');
        await tester.tap(find.byType(ArtThumbnail).first);
        await settle(tester);
        await shoot(tester, 'viewer_$mode');
        await tester.tap(find.byTooltip('关闭'));
        await settle(tester);
        await tab(tester, '背景');
        await tester.tap(find.byType(StoryCoverTile).first);
        await settle(tester);
        await shoot(tester, 'backgrounds_$mode');
        expect(tester.takeException(), isNull);
      },
      skip: !real,
    );
  }
}
