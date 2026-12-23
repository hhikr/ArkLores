import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/features/settings/settings_page.dart';
import 'package:arklores/features/settings/settings_sections.dart';
import 'package:arklores/features/settings/settings_service.dart';
import 'package:arklores/main.dart';
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AI context warning selection persists at 390px', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_testApp(locale: const Locale('zh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-category-ai')));
    await tester.pumpAndSettle();
    final warning = find.byKey(const ValueKey('settings-context-warning'));
    expect(
      find.descendant(of: warning, matching: find.text('上下文提醒值')),
      findsOneWidget,
      reason: 'the title carries no value',
    );
    final block = find.descendant(
      of: warning,
      matching: find.byWidgetPredicate((w) =>
          w is Positioned && w.child is ColoredBox && w.width != null,),
    );
    double blockLeft() => tester.getTopLeft(block).dx;
    final from = blockLeft();
    final target = tester.getTopLeft(
      find.descendant(of: warning, matching: find.text('64k')),
    );
    await tester.tap(find.descendant(of: warning, matching: find.text('64k')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final midway = blockLeft();
    expect(midway, isNot(from), reason: 'the block slides');
    expect(midway, greaterThan(target.dx), reason: 'not there yet');
    await tester.pumpAndSettle();
    expect(blockLeft(), lessThan(target.dx));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(AiSettingsPage)));
    expect(container.read(contextWarnTokensProvider), 64000);
    expect(await SettingsService().loadContextWarnTokens(), 64000);
    await tester.tap(find.text('60%'));
    await tester.pumpAndSettle();
    expect(container.read(compactPercentProvider), 60);
    expect(await SettingsService().loadCompactPercent(), 60);
    expect(tester.takeException(), isNull);
  });

  testWidgets('answer prices are typed in, checked and kept', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_testApp(locale: const Locale('zh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-category-ai')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('settings-token-prices'));
    expect(find.descendant(of: row, matching: find.text('未设置')), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('token-price-input')), '2',);
    await tester.enterText(
        find.byKey(const ValueKey('token-price-output')), '8',);
    await tester.enterText(
        find.byKey(const ValueKey('token-price-cached')), '120',);
    await tester.tap(find.byKey(const ValueKey('token-prices-save')));
    await tester.pumpAndSettle();
    // A share over 100 is said under its field and nothing is kept.
    expect(find.text('请填 0 到 100 之间的数'), findsOneWidget);
    final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('token-prices-save'))),);
    expect(container.read(tokenPricesProvider).isSet, isFalse);
    await tester.enterText(
        find.byKey(const ValueKey('token-price-cached')), '20',);
    await tester.pumpAndSettle();
    expect(find.text('请填 0 到 100 之间的数'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('token-prices-save')));
    await tester.pumpAndSettle();
    final saved = container.read(tokenPricesProvider);
    expect(
      [saved.inputPerMillion, saved.outputPerMillion, saved.cachedPercent],
      [2, 8, 20],
    );
    expect(await SettingsService().loadTokenPrices(), saved);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the categories, each with what is in it; a category opens its '
      'page, where the theme switch works', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_testApp(locale: const Locale('zh')));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    for (final key in ['appearance', 'profile', 'ai', 'knowledge', 'help']) {
      expect(
        find.byKey(ValueKey('settings-category-$key')),
        findsOneWidget,
        reason: key,
      );
    }
    // The settings themselves are a page further.
    expect(find.byKey(const ValueKey('settings-theme')), findsNothing);
    // The rows take the page's width (16 on each side).
    final list = tester.getRect(find.byKey(const ValueKey('settings-list')));
    final row = tester
        .getRect(find.byKey(const ValueKey('settings-category-appearance')));
    expect(row.left, list.left + 16);
    expect(row.right, list.right - 16);
    expect(row.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);

    await tester
        .tap(find.byKey(const ValueKey('settings-category-appearance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-theme')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-graph-timeline')), findsNothing);
    expect(find.byKey(const ValueKey('settings-graph-storylines')), findsNothing);
    await tester.tap(find.text('日间'));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(AppearanceSettingsPage));
    final container = ProviderScope.containerOf(context);
    expect(
      container.read(themeProvider.notifier).currentTheme,
      AppTheme.endfield,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile groups both independent graph mode controls', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_testApp(locale: const Locale('zh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-category-profile')));
    await tester.pumpAndSettle();
    expect(find.text('图谱默认显示方式'), findsOneWidget);
    final timeline = find.byKey(const ValueKey('settings-graph-timeline'));
    final storylines = find.byKey(const ValueKey('settings-graph-storylines'));
    expect(tester.getTopLeft(timeline).dy, lessThan(tester.getTopLeft(storylines).dy));
    for (final row in [timeline, storylines]) {
      final portrait = find.descendant(of: row, matching: find.text('竖屏列表'));
      await tester.ensureVisible(portrait);
      if (row == timeline) {
        await tester.tap(portrait);
      } else {
        final landscape = find.descendant(of: row, matching: find.text('横屏图谱'));
        await tester.drag(landscape, tester.getCenter(portrait) - tester.getCenter(landscape));
      }
      await tester.pumpAndSettle();
      expect(await SettingsService().loadGraphLandscape(GraphPage.timeline), isFalse);
      expect(await SettingsService().loadGraphLandscape(GraphPage.storylines), row == timeline);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the other categories open their settings', (tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_testApp(locale: const Locale('zh')));
    await tester.pumpAndSettle();

    for (final (key, inside) in [
      ('ai', 'settings-session-logs'),
      ('knowledge', 'settings-profile-sections'),
      ('profile', 'settings-skip-unread-opens'),
      ('help', 'settings-auto-update'),
    ]) {
      await tester.tap(find.byKey(ValueKey('settings-category-$key')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(inside)), findsOneWidget, reason: key);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('settings-category-help')));
    await tester.pumpAndSettle();
    expect(find.text('新用户导览'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('English with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(840, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _testApp(locale: const Locale('en'), textScale: 1.6),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Knowledge & Library'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester
        .tap(find.byKey(const ValueKey('settings-category-appearance')));
    await tester.pumpAndSettle();
    expect(find.text('DAY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _testApp({required Locale locale, double textScale = 1}) {
  return ProviderScope(
    overrides: [
      initialSessionLogsEnabledProvider.overrideWithValue(false),
      initialApiConfigProvider.overrideWithValue(const LLMConfig()),
    ],
    child: Consumer(
      builder: (context, ref, _) {
        final tokens = ref.watch(themeProvider);
        return MaterialApp(
          theme: buildAppTheme(tokens),
          darkTheme: buildAppTheme(tokens),
          themeMode: tokens.isDark ? ThemeMode.dark : ThemeMode.light,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: const SettingsPage(),
        );
      },
    ),
  );
}
