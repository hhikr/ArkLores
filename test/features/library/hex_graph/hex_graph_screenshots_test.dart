import 'dart:io';

import 'package:arklores/core/gamedata/story_art_pack_provider.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/library/collection_story_art.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/library/portrait_provider.dart';
import 'package:arklores/features/library/collection_page.dart';
import 'package:arklores/features/library/entry_page.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:arklores/features/library/operator_page.dart';
import 'package:arklores/features/library/story_archives_page.dart';
import 'package:arklores/features/library/story_cover.dart';
import 'package:arklores/features/library/terra_timeline_page.dart';
import 'package:arklores/main.dart' show appRouteObserver, buildAppTheme;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_user_store.dart';
import '../../../support/screenshot.dart';
import '../library_ui_test.dart' as fixtures;

Future<void> _loadRealFonts() async {
  if (shotDir == null) return;
  for (final entry in const {
    'Saira': 'assets/fonts/Saira.ttf',
    'NotoSansSC': 'assets/fonts/NotoSansSC.ttf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key)
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final icons = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await loader.load();
    }
  }
}

void main() {
  const cDarknights = LibraryCollection(
    id: 'act11d0',
    kind: 'sidestory',
    name: '生于黑夜',
    stories: 13,
    others: 4,
    startTime: 1587441600,
  );
  const cMain0 = LibraryCollection(
    id: 'main_0',
    kind: 'main',
    name: '黑暗时代·上',
    stories: 12,
    others: 2,
  );
  const cMain7 = LibraryCollection(
    id: 'main_7',
    kind: 'main',
    name: '苦难摇篮',
    stories: 20,
    others: 5,
  );
  const cWalk = LibraryCollection(
    id: 'act18d0',
    kind: 'sidestory',
    name: '遗尘漫步',
    stories: 14,
    others: 6,
    startTime: 1618459200,
  );
  const cLone = LibraryCollection(
    id: 'act25side',
    kind: 'sidestory',
    name: '孤星',
    stories: 22,
    others: 8,
    startTime: 1682908800,
  );
  const cBreak = LibraryCollection(
    id: 'act15side',
    kind: 'sidestory',
    name: '风雪过境',
    stories: 16,
    others: 4,
    startTime: 1639987200,
  );
  const cSui = LibraryCollection(
    id: 'act16side',
    kind: 'sidestory',
    name: '将进酒',
    stories: 18,
    others: 4,
    startTime: 1643097600,
  );
  const cSummer = LibraryCollection(
    id: 'act3d0',
    kind: 'sidestory',
    name: '火蓝之心',
    stories: 14,
    others: 3,
    startTime: 1566892800,
  );

  final storylines = <StorylineGroup>[
    StorylineGroup(
      id: 'main_line',
      name: '为了明日',
      type: 'CONTINUE',
      sortOrder: 1,
      nodes: [
        const StorylineNode(
          locationId: 'm0',
          collection: cMain0,
          nodeType: 'STORY_SET',
          storySetType: 'MAINLINE',
          sortOrder: 1,
        ),
        for (final (index, title) in const [
          '黑暗时代·下', '异卵同生', '二次呼吸', '急性衰竭', '靶向药物', '局部坏死',
        ].indexed)
          StorylineNode(
            locationId: 'm${index + 1}',
            collection: LibraryCollection(
              id: 'main_${index + 1}',
              kind: 'main',
              name: title,
              stories: 12,
              others: 0,
            ),
            nodeType: 'STORY_SET',
            storySetType: 'MAINLINE',
            sortOrder: index + 2,
          ),
        const StorylineNode(
          locationId: 'm_b1',
          collection: cDarknights,
          nodeType: 'BEFORE',
          storySetType: 'SS',
          sortOrder: 8,
        ),
        const StorylineNode(
          locationId: 'm7',
          collection: cMain7,
          nodeType: 'STORY_SET',
          storySetType: 'MAINLINE',
          sortOrder: 9,
        ),
      ],
    ),
    const StorylineGroup(
      id: 'ssLine_1',
      name: '方舟',
      type: 'CONTINUE',
      sortOrder: 2,
      nodes: [
        StorylineNode(
          locationId: 'a0',
          collection: cMain0,
          nodeType: 'BEFORE',
          storySetType: 'MAINLINE',
          sortOrder: 1,
        ),
        StorylineNode(
          locationId: 'a1',
          collection: cDarknights,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 2,
        ),
        StorylineNode(
          locationId: 'a1_after',
          collection: cMain7,
          nodeType: 'AFTER',
          storySetType: 'MAINLINE',
          sortOrder: 3,
        ),
        StorylineNode(
          locationId: 'a2',
          collection: cWalk,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 4,
        ),
      ],
    ),
    const StorylineGroup(
      id: 'rhine',
      name: '摘取未来',
      type: 'CONTINUE',
      sortOrder: 3,
      nodes: [
        StorylineNode(
          locationId: 'r1',
          collection: cLone,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 1,
        ),
        StorylineNode(
          locationId: 'r_after',
          collection: cMain7,
          nodeType: 'AFTER',
          storySetType: 'MAINLINE',
          sortOrder: 2,
        ),
      ],
    ),
    const StorylineGroup(
      id: 'kjerag',
      name: '山雪银铁',
      type: 'CONTINUE',
      sortOrder: 4,
      nodes: [
        StorylineNode(
          locationId: 'k_pre',
          collection: cLone,
          nodeType: 'BEFORE',
          storySetType: 'SS',
          sortOrder: 1,
        ),
        StorylineNode(
          locationId: 'k1',
          collection: cBreak,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 2,
        ),
      ],
    ),
    const StorylineGroup(
      id: 'sui',
      name: '岁岁今朝',
      type: 'CONTINUE',
      sortOrder: 5,
      nodes: [
        StorylineNode(
          locationId: 's1',
          collection: cSui,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 1,
        ),
      ],
    ),
    const StorylineGroup(
      id: 'summer',
      name: '夏日律动',
      type: 'DISCRETE',
      sortOrder: 6,
      nodes: [
        StorylineNode(
          locationId: 'sum1',
          collection: cSummer,
          nodeType: 'STORY_SET',
          storySetType: 'SS',
          sortOrder: 1,
        ),
      ],
    ),
  ];

  final richTimeline = TerraTimeline(
    revision: '99',
    events: const [
      TimelineEvent(
        id: 'timeline/pre1',
        sort: 0,
        era: '结晶纪元之前',
        heading: '远古纪元',
        timeLabel: '远古',
        content: '源石计划与前文明遗迹在泰拉大地埋下火种。',
      ),
      TimelineEvent(
        id: 'timeline/1080_1',
        sort: 1,
        era: '结晶纪元',
        heading: '1080 年',
        yearFrom: 1080,
        timeLabel: '1086 年',
        content: '巴别塔在卡兹戴尔内战中成立，特蕾西娅与凯尔希推进和平计划。',
        sources: [
          TimelineSource(
            label: '生于黑夜：DM-8',
            linkKind: TimelineLinkKind.collection,
            linkId: 'act11d0',
          ),
        ],
      ),
      TimelineEvent(
        id: 'timeline/1096_1',
        sort: 2,
        era: '结晶纪元',
        heading: '1096 年',
        yearFrom: 1096,
        timeLabel: '12 月 23 日',
        content: '整合运动在切尔诺伯格暗中集结，博士被转移至石棺设施。',
        sources: [
          TimelineSource(
            label: '生于黑夜：DM-MO-1',
            linkKind: TimelineLinkKind.collection,
            linkId: 'act11d0',
          ),
        ],
      ),
      TimelineEvent(
        id: 'timeline/1097_1',
        sort: 3,
        era: '结晶纪元',
        heading: '1097 年',
        yearFrom: 1097,
        timeLabel: '1 月 2 日',
        content: '阿米娅率领罗德岛营救小队潜入切尔诺伯格核心区，唤醒石棺中的博士。',
        sources: [
          TimelineSource(
            label: '序章：0-1 行动前',
            storyId: 'obt/main/0-1_beg.txt',
            linkKind: TimelineLinkKind.story,
            linkId: 'obt/main/0-1_beg.txt',
          ),
          TimelineSource(
            label: '阿米娅：档案资料四',
            linkKind: TimelineLinkKind.entry,
            linkId: 'operator:char_002_amiya',
            linkAnchor: '档案资料四',
          ),
          TimelineSource(
            label: '《明日方舟官方设定集：大地巡旅》P.142',
            linkKind: TimelineLinkKind.material,
            linkId: 'terra/doc_1',
            linkAnchor: '切尔诺伯格',
          ),
        ],
      ),
      TimelineEvent(
        id: 'timeline/1097_2',
        sort: 4,
        era: '结晶纪元',
        heading: '1097 年',
        yearFrom: 1097,
        timeLabel: '1 月 4 日',
        content: '天灾降临切尔诺伯格，Ace 与近卫小队断后掩护罗德岛撤离。',
      ),
      TimelineEvent(
        id: 'timeline/1097_3',
        sort: 5,
        era: '结晶纪元',
        heading: '1097 年',
        yearFrom: 1097,
        timeLabel: '11 月 6 日',
        content: '切尔诺伯格核心城行动终结，塔露拉被押送回罗德岛。',
      ),
      TimelineEvent(
        id: 'timeline/1098_1',
        sort: 6,
        era: '结晶纪元',
        heading: '1098 年',
        yearFrom: 1098,
        timeLabel: '5 月',
        content: '莱茵生命在特里蒙启动孤星高空突破计划。',
        sources: [
          TimelineSource(
            label: '收藏品：破损的源石怀表',
            linkKind: TimelineLinkKind.entry,
            linkId: 'roguelike_item:relic_01',
          ),
        ],
      ),
      TimelineEvent(
        id: 'timeline/1100_1',
        sort: 7,
        era: '结晶纪元',
        heading: '1100 年',
        yearFrom: 1100,
        timeLabel: '伦蒂尼姆',
        content: '维多利亚伦蒂尼姆危机全面爆发。',
      ),
      TimelineEvent(
        id: 'timeline/1102_1',
        sort: 8,
        era: '结晶纪元',
        heading: '1102 年',
        yearFrom: 1102,
        timeLabel: '新纪元',
        content: '炎国百灶与萨米冰原的新篇章开启。',
      ),
    ],
  );

  const opAmiya = LibraryEntry(
    id: 'operator:char_002_amiya',
    type: 'operator',
    name: '阿米娅',
    code: 'R001',
    group: '罗德岛',
  );

  const relicEntry = LibraryEntry(
    id: 'roguelike_item:relic_01',
    type: 'roguelike_item',
    name: '破损的源石怀表',
    collectionId: 'rogue_1',
    collectionName: '傀影与猩红孤钻',
  );

  Widget buildApp(
    Widget home, {
    bool disableAnimations = false,
    bool profileSectionsOpen = false,
  }) {
    return Shot(
      child: ProviderScope(
        overrides: [
          ...fixtures.overrides(MemoryUserStore()),
          initialThemeProvider.overrideWithValue(AppTheme.endfield),
          profileSectionsOpenProvider.overrideWith((_) => profileSectionsOpen),
        terraTimelineProvider.overrideWith((_) async => richTimeline),
        allStorylinesProvider.overrideWith((_) async => storylines),
        highlightNamesProvider.overrideWith((_) async => const ['阿米娅', '博士', '凯尔希']),
        storyArtPackProvider.overrideWith((_) async => throw StateError('no art pack')),
        collectionProvider('act11d0').overrideWith((_) async => cDarknights),
        collectionStoriesProvider('act11d0').overrideWith((_) async => const []),
        collectionTypesProvider('act11d0').overrideWith((_) async => const []),
        collectionStoryArtProvider('act11d0').overrideWith((_) async => const []),
        collectionIntroProvider('act11d0').overrideWith((_) async => null),
        collectionInlineProvider('act11d0').overrideWith((_) async => const []),
        timelineEventsForCollectionProvider('act11d0').overrideWith(
          (_) async => const ['timeline/1080_1', 'timeline/1096_1'],
        ),
        timelineEventsForEntryProvider('operator:char_002_amiya').overrideWith(
          (_) async => const ['timeline/1097_1'],
        ),
        timelineEventsForEntryProvider('roguelike_item:relic_01').overrideWith(
          (_) async => const ['timeline/1098_1'],
        ),
        entryProvider('operator:char_002_amiya').overrideWith((_) async => opAmiya),
        operatorMemoriesProvider('operator:char_002_amiya')
            .overrideWith((_) async => const []),
        operatorOwnedProvider('operator:char_002_amiya')
            .overrideWith((_) async => const []),
        samePersonProvider('operator:char_002_amiya')
            .overrideWith((_) async => const []),
        entryTextsProvider(opAmiya).overrideWith(
          (_) async => [
            EntryTextBlock(
              title: '基础档案',
              content: [
                '## 客观履历',
                for (var i = 0; i < 16; i++) '客观履历补充记录第 $i 条：长期驻守罗德岛本舰执行外勤与指挥任务。',
                '',
                '## 档案资料一',
                for (var i = 0; i < 16; i++) '档案资料一详细记录第 $i 条：源石技艺适应性与日常训练数据稳定。',
                '',
                '## 档案资料四',
                '在切尔诺伯格营救博士时的关键记载。',
              ].join('\n'),
            ),
          ],
        ),
        entryProvider('roguelike_item:relic_01').overrideWith((_) async => relicEntry),
        entryTextsProvider(relicEntry).overrideWith(
          (_) async => const [
            EntryTextBlock(
              title: '破损的源石怀表',
              content: '指针永远停在 1098 年 5 月。',
            ),
          ],
        ),
        entryBindingsProvider('roguelike_item:relic_01')
            .overrideWith((_) async => const []),
        entryPartsProvider('roguelike_item:relic_01')
            .overrideWith((_) async => const []),
        attachedStoriesProvider('roguelike_item:relic_01')
            .overrideWith((_) async => const []),
      ],
      child: Consumer(
        builder: (_, ref, __) {
          final tokens = ref.watch(themeProvider);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(tokens),
            navigatorObservers: [appRouteObserver],
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: disableAnimations,
              ),
              child: child!,
            ),
            home: home,
          );
        },
      ),
    ),
    );
  }

  testWidgets('CollectionPage shows reverse links to Storylines and scoped Timeline',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildApp(const CollectionPage(collectionId: 'act11d0')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('collection-storyline-link')), findsOneWidget);
    expect(find.text('在曲谱中查看'), findsOneWidget);
    expect(find.byKey(const ValueKey('collection-timeline-link')), findsOneWidget);
    expect(find.text('年表事件（2 条）'), findsOneWidget);

    // Tap storyline link -> opens StoryMovementsPage focused on ssLine_1
    await tester.tap(find.byKey(const ValueKey('collection-storyline-link')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('storylines-map')),
      findsOneWidget,
    );

    // Close inspector and pop the single map.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('collection-timeline-link')));
    await tester.pumpAndSettle();
    expect(find.textContaining('生于黑夜'), findsAtLeastNWidgets(1));
  });

  testWidgets('OperatorPage focuses requested section and links back to Timeline',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildApp(
        const OperatorPage(
          entryId: 'operator:char_002_amiya',
          focusSection: '档案资料四',
        ),
        profileSectionsOpen: true,
      ),
    );
    await tester.pumpAndSettle();

    // Even when target section starts far below the initial viewport, it scrolls into view
    final targetFinder = find.textContaining('在切尔诺伯格营救博士时的关键记载');
    expect(targetFinder, findsOneWidget);
    final dy = tester.getTopLeft(targetFinder).dy;
    expect(dy, greaterThanOrEqualTo(0));
    expect(dy, lessThan(915));
  });

  testWidgets('EntryPage shows reverse timeline link when referenced',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildApp(const EntryPage(entryId: 'roguelike_item:relic_01')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('entry-timeline-link')), findsOneWidget);
    expect(find.text('年表相关事件（1 条）'), findsOneWidget);
  });

  testWidgets('Production 20:9 landscape screenshots & reduced-motion smoke',
      (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(915 * 2, 412 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // 1. Macro Timeline
    await tester.pumpWidget(buildApp(const TerraTimelinePage()));
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_timeline_macro');

    // 2. Micro Timeline (drill into 1097 年)
    await tester.tap(find.byKey(const ValueKey('macro-cluster-1097 年')));
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_timeline_micro');
    await tester.tap(find.byTooltip('调节缩放'));
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_timeline_zoom');
    await tester.tap(find.byTooltip('收起缩放条'));
    await tester.pumpAndSettle();

    // 3. Timeline Inspector Drawer (open event timeline/1097_1)
    await tester.tap(find.byKey(const ValueKey('micro-node-timeline/1097_1')));
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_timeline_drawer');

    await tester.tap(find.byTooltip('关闭详情'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换竖屏列表'));
    tester.view.physicalSize = const Size(824, 1830);
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_timeline_portrait');
    tester.view.physicalSize = const Size(1830, 824);

    // 4. Shared story rows
    await tester.pumpWidget(buildApp(const StoryMovementsPage()));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(StoryMovementsPage));
      final assets = await ProviderScope.containerOf(context, listen: false)
          .read(storyCoverAssetsProvider.future);
      for (final group in storylines) {
        for (final c in group.primaryCollections) {
          final path = storyCoverPath(c);
          expect(assets, contains(path));
          await precacheImage(
            ResizeImage.resizeIfNeeded(256, null, AssetImage(path)),
            context,
          );
        }
      }
    });
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_storylines_macro');
    final camera = tester.widget<HexGraphViewport>(
      find.byKey(const ValueKey('storylines-map')),
    ).camera;
    final original = camera.translation;
    final zoom = camera.scale;
    const viewport = Size(915, 412);
    camera.jumpTo(
      camera.screenToWorld(viewport.center(Offset.zero)), viewport, scale: 0.35,
    );
    await tester.pumpAndSettle();
    final label = tester.getRect(find.byKey(const ValueKey('story-row-ssLine_1')));
    final card = tester.getRect(find.byKey(const ValueKey('story-card-ssLine_1-act11d0')));
    expect(card.left - label.right, inInclusiveRange(0, 15));
    await shoot(tester, 'hex_storylines_35');
    camera.setTransform(translation: original, scale: zoom);
    await tester.pumpAndSettle();

    expect(find.text('生于黑夜'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-card-ssLine_1-act11d0')));
    await tester.pumpAndSettle();
    expect(find.text('前置 · 黑暗时代·上'), findsOneWidget);
    expect(find.text('后续 · 苦难摇篮'), findsOneWidget);
    double buttonY(String label) => tester.getCenter(find.text(label)).dy;
    expect(buttonY('前置 · 黑暗时代·上'), lessThan(buttonY('进入故事集')));
    expect(buttonY('后续 · 苦难摇篮'), greaterThan(buttonY('进入故事集')));
    await tester.tap(find.text('后续 · 苦难摇篮'));
    await tester.pumpAndSettle();
    expect(buttonY('前置 · 生于黑夜'), lessThan(buttonY('进入故事集')));
    expect(buttonY('前置 · 孤星'), lessThan(buttonY('进入故事集')));
    await tester.tap(find.text('前置 · 生于黑夜'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('前置 · 黑暗时代·上'));
    await tester.pumpAndSettle();
    expect(find.text('后续 · 生于黑夜'), findsOneWidget);
    expect(find.textContaining('前置 · '), findsNothing);
    expect(buttonY('后续 · 生于黑夜'), greaterThan(buttonY('进入故事集')));
    expect(tester.takeException(), isNull);

    // 5. Direct collection focus in the same graph
    await tester.pumpWidget(
      buildApp(
        const StoryMovementsPage(
          key: ValueKey('shot-storylines-micro'),
          initialStorylineId: 'ssLine_1',
          focusCollectionId: 'act11d0',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'hex_storylines_micro');

    // 6. Reduced-motion smoke on both pages
    await tester.pumpWidget(
      buildApp(
        const TerraTimelinePage(focusEventId: 'timeline/1097_1'),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      buildApp(
        const StoryMovementsPage(initialStorylineId: 'ssLine_1'),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
