import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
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
}
