import 'package:arklores/core/gamedata/story_art_pack_provider.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/portrait_provider.dart';
import 'package:arklores/core/materials/material_document.dart';
import 'package:arklores/core/materials/material_provider.dart';
import 'package:arklores/core/materials/material_store.dart';
import 'package:arklores/features/library/terra_timeline_page.dart';
import 'package:arklores/main.dart' show appRouteObserver;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sampleTimeline = TerraTimeline(
    revision: '42',
    events: const [
      TimelineEvent(
        id: 'timeline/e1',
        sort: 0,
        era: '结晶纪元',
        heading: '1096 年',
        yearFrom: 1096,
        timeLabel: '5 月',
        content: '切尔诺伯格前夕动向。',
      ),
      TimelineEvent(
        id: 'timeline/e2',
        sort: 1,
        era: '结晶纪元',
        heading: '1097 年',
        yearFrom: 1097,
        timeLabel: '1 月 2 日',
        content: '博士在切尔诺伯格苏醒。',
        sources: [
          TimelineSource(
            label: '序章：0-1 行动前',
            storyId: 'obt/main/0-1_beg.txt',
            linkKind: TimelineLinkKind.story,
            linkId: 'obt/main/0-1_beg.txt',
          ),
        ],
      ),
      TimelineEvent(
        id: 'timeline/e3',
        sort: 2,
        era: '结晶纪元',
        heading: '1097 年',
        yearFrom: 1097,
        timeLabel: '11 月 6 日',
        content: '霜星离世。',
      ),
      TimelineEvent(
        id: 'timeline/e4',
        sort: 3,
        era: '结晶纪元',
        heading: '1098 年',
        yearFrom: 1098,
        timeLabel: '3 月',
        content: '卡西米尔大骑士领锦标赛。',
      ),
    ],
  );

  Widget buildApp(Widget page, {AppTheme initialTheme = AppTheme.endfield}) =>
      ProviderScope(
        overrides: [
          initialThemeProvider.overrideWithValue(initialTheme),
          terraTimelineProvider.overrideWith((_) async => sampleTimeline),
          allStorylinesProvider.overrideWith((_) async => const []),
          highlightNamesProvider.overrideWith((_) async => const <String>[]),
          storyArtPackProvider.overrideWith((_) async => throw StateError('no art pack')),
        ],
        child: MaterialApp(
          navigatorObservers: [appRouteObserver],
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      );

  testWidgets('Light app theme uses dark theme inside landscape graph and restores Light on portrait fallback',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildApp(
        const TerraTimelinePage(focusEventId: 'timeline/e2'),
        initialTheme: AppTheme.endfield,
      ),
    );
    await tester.pumpAndSettle();

    // Event drawer is open and rendered cleanly even without Story Art Pack
    expect(find.textContaining('博士在切尔诺伯格苏醒'), findsOneWidget);

    // Check dark theme override inside landscape graph drawer
    final drawerCtx = tester.element(find.textContaining('博士在切尔诺伯格苏醒'));
    final container = ProviderScope.containerOf(drawerCtx);
    expect(container.read(themeProvider).isDark, isTrue);

    // Close drawer first (top-right controls hide while drawer is open), then switch to portrait fallback
    await tester.tap(find.byTooltip('关闭详情'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换竖屏列表'));
    await tester.pumpAndSettle();

    final listCtx = tester.element(find.textContaining('博士在切尔诺伯格苏醒'));
    expect(ProviderScope.containerOf(listCtx).read(themeProvider).isDark, isFalse);
  });

  testWidgets('scoped filter mode highlights matched events and pages across eras with < / >',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildApp(
        const TerraTimelinePage(
          scopedEventIds: ['timeline/e1', 'timeline/e2', 'timeline/e4'],
          scopeLabel: '阿米娅',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('筛选：阿米娅'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.textContaining('切尔诺伯格前夕动向'), findsOneWidget);

    // Step forward -> 1097 年 e2
    await tester.tap(find.byTooltip('下一条事件'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.textContaining('博士在切尔诺伯格苏醒'), findsOneWidget);

    // Step forward across year boundary -> 1098 年 e4
    await tester.tap(find.byTooltip('下一条事件'));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(find.textContaining('卡西米尔大骑士领锦标赛'), findsOneWidget);

    // System back closes drawer first, then micro -> macro, instead of popping route
    final nav = Navigator.of(tester.element(find.byType(TerraTimelinePage)));
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.byTooltip('切换竖屏列表'), findsOneWidget);

    // Switching to portrait fallback preserves scoped filter banner & filtered list
    await tester.tap(find.byTooltip('切换竖屏列表'));
    await tester.pumpAndSettle();
    expect(find.textContaining('筛选：阿米娅'), findsOneWidget);
    expect(find.textContaining('霜星离世'), findsNothing);
    expect(find.textContaining('卡西米尔大骑士领锦标赛'), findsOneWidget);
  });

  testWidgets('tapping 《大地巡旅》 source loads documents asynchronously without pre-warming materialLibraryProvider',
      (tester) async {
    final doc = MaterialDocument(
      id: 'terra/ch5_ursus',
      sourceId: 'terra',
      title: '第五章 泰拉诸国 乌萨斯',
      body: '乌萨斯帝国位于泰拉北方，切尔诺伯格为其核心移动城市之一。',
      blocks: const [
        MaterialBlock('乌萨斯帝国位于泰拉北方，切尔诺伯格为其核心移动城市之一。', '乌萨斯'),
      ],
    );
    final store = _FakeMaterialStore([doc]);

    final terraTimeline = TerraTimeline(
      revision: '1',
      events: const [
        TimelineEvent(
          id: 'timeline/m1',
          sort: 0,
          era: '结晶纪元',
          heading: '1097 年',
          yearFrom: 1097,
          timeLabel: '1 月',
          content: '乌萨斯核心城切尔诺伯格发生剧变。',
          sources: [
            TimelineSource(
              label: '《大地巡旅》5.3 乌萨斯',
              linkKind: TimelineLinkKind.material,
              linkId: '5.3 乌萨斯',
              linkAnchor: '乌萨斯',
            ),
          ],
        ),
      ],
    );

    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          terraTimelineProvider.overrideWith((_) async => terraTimeline),
          allStorylinesProvider.overrideWith((_) async => const []),
          highlightNamesProvider.overrideWith((_) async => const <String>[]),
          storyArtPackProvider.overrideWith((_) async => throw StateError('no art')),
          materialStoreProvider.overrideWith((_) async => store),
          citedMaterialProvider(doc.pageId).overrideWith((_) async => doc),
        ],
        child: MaterialApp(
          navigatorObservers: [appRouteObserver],
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TerraTimelinePage(focusEventId: 'timeline/m1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('5.3 乌萨斯'));
    await tester.pumpAndSettle();

    // Must open cited chapter content rather than failing with uninitialized docs toast
    expect(find.textContaining('乌萨斯帝国位于泰拉北方'), findsOneWidget);
  });
}

class _FakeMaterialStore implements MaterialStore {
  _FakeMaterialStore(this._docs);
  final List<MaterialDocument> _docs;

  @override
  Future<List<MaterialDocument>> documents({String? sourceId}) async => _docs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
