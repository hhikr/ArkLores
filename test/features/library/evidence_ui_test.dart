import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/userdata/library_ref.dart';
import 'package:arklores/features/ai/bookmarks_page.dart';
import 'package:arklores/features/library/evidence_source.dart';
import 'package:arklores/features/library/library_pages.dart';
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_user_store.dart';
import 'library_ui_test.dart' as fixtures;

void main() {
  late MemoryUserStore store;
  const id = 'operator:char_x';
  const data = '## 档案资料\n甲段内容\n乙段内容\n丙段内容\n## 语音记录\n问候：你好，管理员。\n闲聊：今天晴朗。';
  Future<void> pump(WidgetTester tester, Widget home,
      {String body = data,}) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...fixtures.overrides(store,
            entryTexts: [EntryTextBlock(title: '档案', content: body)],),
        profileSectionsOpenProvider.overrideWith((_) => true),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),);
    await tester.pumpAndSettle();
  }

  setUp(() {
    store = MemoryUserStore();
  });
  Future<void> press(WidgetTester t, String key) async {
    final button = find.byKey(ValueKey(key));
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
  }

  testWidgets(
      'select two profile paragraphs, annotate, file twice, return to changed source',
      (t) async {
    final folder = await store.createBookmarkFolder('证据');
    await pump(t, const OperatorPage(entryId: id));
    await t.longPress(find.text('甲段内容'));
    await t.pumpAndSettle();
    await t.tap(find.text('乙段内容'));
    await t.pumpAndSettle();
    await press(t, 'line-action-note');
    await t.enterText(find.byKey(const ValueKey('bookmark-note')), '笔记');
    await t.tap(find.text('证据'));
    await t.pumpAndSettle();
    await press(t, 'bookmark-create-folder');
    await t.enterText(
        find.byKey(const ValueKey('bookmark-folder-name')), '待核查',);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    await press(t, 'bookmark-save');
    final entry = (await store.allBookmarks()).single;
    expect(entry.note, '笔记');
    expect(entry.folderIds, contains(folder.id));
    expect(entry.folderIds, hasLength(2));
    expect(entry.quote, '甲段内容\n乙段内容');
    expect(entry.sourceKind, 'operator');
    await pump(t, const BookmarksPage(),
        body: data.replaceFirst('甲段', '新增段落\n甲段'),);
    await press(t, 'bookmark-tile-${entry.id}');
    expect(find.byType(OperatorPage), findsOneWidget);
    expect(find.byType(SavedExcerpt), findsNothing);
    expect(find.text('新增段落'), findsOneWidget);
    await pump(t, const BookmarksPage(),
        body: data.replaceFirst('档案资料', '替换后的分节'),);
    await press(t, 'bookmark-tile-${entry.id}');
    expect(find.byType(SavedExcerpt), findsOneWidget);
  });
  testWidgets('voice uses its title, returns without losing the excerpt',
      (t) async {
    await pump(t, const OperatorPage(entryId: id));
    await t.ensureVisible(find.text('你好，管理员。'));
    await t.longPress(find.text('你好，管理员。'));
    await t.pumpAndSettle();
    await press(t, 'line-action-bookmark');
    await press(t, 'bookmark-save');
    final e = (await store.allBookmarks()).single;
    expect(e.sourceKind, 'voice');
    expect(e.quote, contains('问候'));
    expect(e.quote, contains('你好，管理员。'));
    expect(LibraryRef.tryParse(e.ref)!.kind, LibraryRefKind.document);
    await pump(t, const BookmarksPage(),
        body: data.replaceFirst('你好，管理员。', '改写后的语音'),);
    await press(t, 'bookmark-tile-${e.id}');
    expect(find.byType(SavedExcerpt), findsOneWidget);
  });
}
