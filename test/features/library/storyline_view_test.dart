import 'dart:io';

import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/features/library/story_archives_page.dart';
import 'package:arklores/features/library/storyline_detail_page.dart';
import 'package:arklores/main.dart' show buildAppTheme;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';
import '../../support/screenshot.dart';
import 'library_ui_test.dart' as fixtures;

Future<void> _loadRealFonts() async {
  if (shotDir == null) return;
  for (final entry in const {
    'Roboto': 'assets/fonts/NotoSansSC.ttf',
    'Saira': 'assets/fonts/Saira.ttf',
    'NotoSansSC': 'assets/fonts/NotoSansSC.ttf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key)
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  const col1 = LibraryCollection(
    id: 'act_1',
    kind: 'sidestory',
    name: '生于黑夜',
    stories: 13,
    others: 10,
    startTime: 1587441600,
  );
  const colMain7 = LibraryCollection(
    id: 'main_7',
    kind: 'main',
    name: '苦难摇篮',
    stories: 20,
    others: 5,
  );
  const col2 = LibraryCollection(
    id: 'act_2',
    kind: 'sidestory',
    name: '遗尘漫步',
    stories: 14,
    others: 12,
    startTime: 1618459200,
  );
  const colMini = LibraryCollection(
    id: 'act_mini',
    kind: 'ministory',
    name: '如我所见',
    stories: 8,
    others: 0,
    startTime: 1631851200,
  );
  const col3 = LibraryCollection(
    id: 'act_3',
    kind: 'sidestory',
    name: '追迹日落以西',
    stories: 22,
    others: 8,
    startTime: 1728446400,
  );
  const colSolo = LibraryCollection(
    id: 'act_solo',
    kind: 'sidestory',
    name: '源石尘行动',
    stories: 16,
    others: 6,
    startTime: 1612324800,
  );

  final sampleStorylines = [
    const StorylineGroup(
      id: 'ssLine_1',
      name: '方舟',
      type: 'CONTINUE',
      sortOrder: 1,
      nodes: [
        StorylineNode(
          locationId: 'l1',
          collection: col1,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 10,
        ),
        StorylineNode(
          locationId: 'l2',
          collection: colMain7,
          nodeType: 'AFTER',
          storySetType: 'MAINLINE',
          sortOrder: 11,
        ),
        StorylineNode(
          locationId: 'l3',
          collection: col2,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 20,
        ),
        StorylineNode(
          locationId: 'l4',
          collection: colMini,
          nodeType: 'STORY_SET',
          storySetType: 'COLLECT',
          sortOrder: 30,
        ),
        StorylineNode(
          locationId: 'l5',
          collection: col3,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 40,
        ),
      ],
    ),
    const StorylineGroup(
      id: '_other',
      name: '',
      type: 'DISCRETE',
      sortOrder: 1 << 30,
      isFallback: true,
      nodes: [
        StorylineNode(
          locationId: '_other_act_solo',
          collection: colSolo,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 0,
        ),
      ],
    ),
  ];

  Widget buildApp(Widget child) {
    return Shot(
      child: ProviderScope(
        overrides: [
          ...fixtures.overrides(MemoryUserStore()),
          collectionsOfKindProvider('sidestory').overrideWith(
            (ref) async => const [col3, col2, colSolo, col1],
          ),
          allStorylinesProvider
              .overrideWith((ref) async => sampleStorylines),
          archiveCollectionsProvider.overrideWith(
            (ref) async => const [col3, colMini, col2, colSolo, colMain7, col1],
          ),
          sideStoryStorylinesProvider
              .overrideWith((ref) async => sampleStorylines),
          collectionWordCountsProvider.overrideWith(
            (ref, _) async => const {
              'act_1': 42000,
              'main_7': 68000,
              'act_2': 51000,
              'act_mini': 28000,
              'act_3': 95000,
              'act_solo': 36000,
            },
          ),
        ],
        child: Consumer(
          builder: (_, ref, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(ref.watch(themeProvider)),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: child,
          ),
        ),
      ),
    );
  }

  testWidgets(
      'StoryArchivesPage shows search, Movements, Categories, and flat list; '
      'Movements shows story rows without drilling down', (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildApp(const StoryArchivesPage()));
    await tester.pumpAndSettle();

    // Top search, Movements ("曲谱"), Categories ("分类"), and flat list below.
    expect(find.byKey(const ValueKey('archives-filter')), findsOneWidget);
    expect(find.byKey(const ValueKey('archives-movements')), findsOneWidget);
    expect(find.byKey(const ValueKey('archives-categories')), findsOneWidget);
    expect(find.byKey(const ValueKey('archives-sort')), findsOneWidget);
    expect(find.text('曲谱'), findsOneWidget);
    expect(find.text('分类'), findsOneWidget);
    expect(find.text('追迹日落以西'), findsOneWidget);

    // Open Movements ("曲谱" defaults to landscape hex graph).
    await tester.tap(find.byKey(const ValueKey('archives-movements')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('storylines-map')), findsOneWidget);
    expect(find.text('方舟'), findsAtLeastNWidgets(1));

    expect(find.text('生于黑夜'), findsOneWidget);
    final map = tester.widget<HexGraphViewport>(
      find.byKey(const ValueKey('storylines-map')),
    );
    final previous = map.camera.translation;
    final zoom = map.camera.scale;
    map.camera.jumpTo(Offset.zero, const Size(800, 400), scale: 0.35);
    await tester.pumpAndSettle();
    expect(map.camera.translation.dx, 0);
    map.camera.setTransform(translation: const Offset(140, 0), scale: 0.35);
    expect(map.camera.translation.dx, 0);
    map.camera.setTransform(translation: previous, scale: zoom);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('story-row-ssLine_1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storylines-map')), findsOneWidget);

    // Keep the active storyline on rotation. Back returns to the full list.
    await tester.tap(find.byTooltip('切换竖屏列表'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storyline-detail-list')), findsOneWidget);
    expect(find.byTooltip('切换横屏图谱'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('storyline-group-list')), findsOneWidget);
    expect(find.text('方舟'), findsOneWidget);
    expect(find.text('其他故事'), findsOneWidget);
    await shoot(tester, 'storyline_level1_light');

    // Open Level 2 for the continuous storyline in portrait fallback.
    await tester.tap(find.byKey(const ValueKey('storyline-group-ssLine_1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('storyline-detail-list')), findsOneWidget);
    expect(find.text('按时间先后串联阅读'), findsOneWidget);
    expect(find.text('▼ 后续 · 主线'), findsOneWidget);
    expect(find.text('故事集'), findsOneWidget);

    // Earliest to latest vertical order.
    final y1 = tester.getTopLeft(find.text('生于黑夜')).dy;
    final yMain = tester.getTopLeft(find.text('苦难摇篮')).dy;
    final y2 = tester.getTopLeft(find.text('遗尘漫步')).dy;
    final y3 = tester.getTopLeft(find.text('追迹日落以西')).dy;
    expect(y1, lessThan(yMain));
    expect(yMain, lessThan(y2));
    expect(y2, lessThan(y3));

    await shoot(tester, 'storyline_level2_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'StorylineDetailPage handles leading BEFORE link and animated flow cleanly',
      (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    const groupWithBefore = StorylineGroup(
      id: 'ssLine_before_test',
      name: '示例乐章',
      type: 'CONTINUE',
      sortOrder: 2,
      nodes: [
        StorylineNode(
          locationId: 'b1',
          collection: colMain7,
          nodeType: 'BEFORE',
          storySetType: 'MAINLINE',
          sortOrder: 1,
        ),
        StorylineNode(
          locationId: 'p1',
          collection: colMini,
          nodeType: 'STORY_SET',
          storySetType: 'COLLECT',
          sortOrder: 2,
        ),
        StorylineNode(
          locationId: 'a1',
          collection: col1,
          nodeType: 'AFTER',
          storySetType: 'SS',
          sortOrder: 3,
        ),
        StorylineNode(
          locationId: 'p2',
          collection: col2,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 4,
        ),
        StorylineNode(
          locationId: 'p3',
          collection: col3,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      buildApp(const StorylineDetailPage(group: groupWithBefore)),
    );
    await tester.pumpAndSettle();

    expect(find.text('▲ 前置 · 主线'), findsOneWidget);
    expect(find.text('▼ 后续 · SideStory'), findsOneWidget);
    await shoot(tester, 'storyline_before_and_flow');
    expect(tester.takeException(), isNull);
  });
}
