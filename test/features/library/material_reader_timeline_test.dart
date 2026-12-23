import 'package:arklores/core/materials/material_document.dart';
import 'package:arklores/core/materials/material_provider.dart';
import 'package:arklores/features/library/material_pages.dart';
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final doc = MaterialDocument(
    id: 'terra/yan',
    sourceId: 'terra',
    title: '大炎纵览',
    body: 'body',
    blocks: const [
      MaterialBlock('第一段正文内容', '大炎纵览'),
      MaterialBlock('第二段正文内容', '大炎纵览'),
      MaterialBlock('第三段引用正文', '大炎纵览'),
      MaterialBlock('第四段引用正文', '大炎纵览'),
      MaterialBlock('第五段结尾正文', '大炎纵览'),
    ],
  );

  Widget wrap(Widget child) => ProviderScope(
        overrides: [
          citedMaterialProvider(doc.pageId).overrideWith((_) async => doc),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );

  testWidgets('default MaterialReaderPage for included Terra Lore shows cited blocks only',
      (tester) async {
    await tester.pumpWidget(
      wrap(MaterialReaderPage(pageId: doc.pageId, start: 2, end: 3)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('material-P2')), findsOneWidget);
    expect(find.byKey(const ValueKey('material-P3')), findsOneWidget);
    expect(find.byKey(const ValueKey('material-P0')), findsNothing);
    expect(find.byKey(const ValueKey('material-P4')), findsNothing);
  });

  testWidgets('showFullChapter shows full chapter centered on cited run with no book TOC',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        MaterialReaderPage(
          pageId: doc.pageId,
          start: 2,
          end: 3,
          showFullChapter: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('material-P2')), findsOneWidget);
    expect(find.byKey(const ValueKey('material-P3')), findsOneWidget);
    expect(find.byKey(const ValueKey('material-P4')), findsOneWidget);
    expect(find.text('这份资料只显示问答引用的段落。'), findsNothing);
  });
}
