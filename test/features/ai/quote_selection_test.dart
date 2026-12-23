import 'package:arklores/features/ai/quote_selection.dart';
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final single in [true, false]) {
    testWidgets('short rows remain tappable in single=$single mode',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: QuoteSelection(
                count: 3,
                single: single,
                textAt: (i) => 'row $i',
                onSave: (_, __, ___) async => fail('unexpected save'),
                child: ListView(
                  children: [
                    for (var i = 0; i < 3; i++)
                      QuoteRow(
                        index: i,
                        child: SizedBox(
                          height: 24,
                          child: Center(child: Text('row $i')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('row 1'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('line-action-copy')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quote-start')),
        single ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.text('row 0'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('story-line-selected-0')),
        single ? findsNothing : findsOneWidget,
      );
      if (!single) {
        await tester.tap(find.text('row 1'));
        await tester.pumpAndSettle();
      }
      await tester.tapAt(const Offset(10, 400));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('line-action-copy')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('line-action-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('line-action-copy')), findsNothing);
    });
  }

  testWidgets('sliver selection expands by tap, shrinks by handle and cancels',
      (tester) async {
    var taps = 0;
    (int, int, bool)? saved;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                QuoteSelection(
                  count: 100,
                  textAt: (i) => 'row $i',
                  onSave: (a, b, note) async {
                    saved = (a, b, note);
                    return false;
                  },
                  child: SliverList.builder(
                    itemCount: 100,
                    itemBuilder: (_, i) => QuoteRow(
                      index: i,
                      onTap: () => taps++,
                      child: SizedBox(
                        height: 64,
                        child: Center(child: Text('row $i')),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final start = find.byKey(const ValueKey('quote-start'));
    final end = find.byKey(const ValueKey('quote-end'));
    await tester.tap(find.text('row 3'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(start, findsNothing);
    await tester.longPress(find.text('row 3'));
    await tester.pumpAndSettle();
    expect(start, findsOneWidget);
    expect(end, findsOneWidget);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final y = tester.getCenter(start).dy;
    scroll.position.jumpTo(80);
    await tester.pumpAndSettle();
    expect(tester.getCenter(start).dy, y - 80);
    scroll.position.jumpTo(1200);
    await tester.pumpAndSettle();
    expect(start, findsNothing);
    scroll.position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.getCenter(start).dy, y);
    await tester.tap(find.text('row 5'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('story-line-selected-4')), findsOneWidget);
    await tester.drag(start, const Offset(0, 75));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('line-action-note')));
    await tester.pumpAndSettle();
    expect(saved, (4, 5, true));
    expect(taps, 1);
    final drag = await tester.startGesture(tester.getCenter(end));
    await drag.moveTo(const Offset(500, 595));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await drag.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('line-action-bookmark')));
    await tester.pumpAndSettle();
    expect(saved!.$2, greaterThan(9));
    // Returning false from onSave keeps selection open; a single back gesture
    // exits selection without popping the route.
    expect(find.byKey(const ValueKey('line-action-close')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-close')), findsNothing);
    expect(end, findsNothing);
  });

  testWidgets('saving a bookmark automatically exits selection mode',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: QuoteSelection(
              count: 3,
              textAt: (i) => 'row $i',
              onSave: (_, __, ___) async => true,
              child: ListView(
                children: [
                  for (var i = 0; i < 3; i++)
                    QuoteRow(
                      index: i,
                      child: SizedBox(
                        height: 48,
                        child: Center(child: Text('row $i')),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('row 1'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-bookmark')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('line-action-bookmark')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-bookmark')), findsNothing);
    expect(find.byKey(const ValueKey('story-line-selected-1')), findsNothing);
  });

  testWidgets('outer PopScope dismisses active selection without counting back',
      (tester) async {
    var outerBackCount = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (QuoteSelection.dismissFor(context)) return;
                outerBackCount++;
              },
              child: Scaffold(
                body: QuoteSelection(
                  count: 2,
                  textAt: (i) => 'row $i',
                  onSave: (_, __, ___) async => false,
                  child: ListView(
                    children: [
                      for (var i = 0; i < 2; i++)
                        QuoteRow(
                          index: i,
                          child: SizedBox(
                            height: 48,
                            child: Center(child: Text('row $i')),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('row 0'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-close')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('line-action-close')), findsNothing);
    expect(outerBackCount, 0);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(outerBackCount, 1);
  });
}
