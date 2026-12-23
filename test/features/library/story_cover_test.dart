import 'dart:convert';
import 'dart:ui' as ui;

import 'package:arklores/features/library/story_cover_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('each bundled cover decodes and has an available poster source', () async {
    const dir = 'assets/story_covers/';
    final sources = jsonDecode(
      await rootBundle.loadString('${dir}sources.json'),
    ) as Map<String, dynamic>;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final covers = manifest.listAssets().where(
          (path) => path.startsWith(dir) && path.endsWith('.webp'),
        );
    expect(covers, unorderedEquals(sources.keys.map((key) => '$dir$key.webp')));
    for (final entry in sources.entries) {
      expect(entry.value, isNot(contains('不可用')));
      final bytes = await rootBundle.load('$dir${entry.key}.webp');
      final codec = await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: entry.key);
      frame.image.dispose();
      codec.dispose();
    }
  });

  testWidgets(
      'StoryCoverTile uses uniform 1:1 bounds and centers covers without upscaling',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: StoryCoverRow(
                children: [
                  StoryCoverTile(
                    collectionId: 'main_0',
                    title: '黑暗时代·上',
                    count: 13,
                    onTap: () {},
                  ),
                  StoryCoverTile(
                    collectionId: 'act5d0',
                    title: '战地秘闻',
                    count: 1,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    final mainSize = tester.getSize(find.byType(StoryCoverTile).first);
    final eventSize = tester.getSize(find.byType(StoryCoverTile).last);
    expect(mainSize.width, greaterThan(100));
    expect(eventSize.width, closeTo(mainSize.width, 0.5));
    expect(mainSize.height, closeTo(mainSize.width, 0.5));
    expect(eventSize.height, closeTo(mainSize.height, 0.5));
    for (final img in tester.widgetList<Image>(find.byType(Image))) {
      expect(img.fit, BoxFit.scaleDown);
      expect(img.alignment, Alignment.center);
    }
  });
}
