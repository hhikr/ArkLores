import 'dart:io';

import 'package:arklores/core/library/story_art.dart';
import 'package:arklores/core/library/timeline_art.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('timeline starts with text and keeps per-event choices until cleared',
      () async {
    final dir = await Directory.systemTemp.createTemp('timeline-art');
    addTearDown(() => dir.delete(recursive: true));
    ProviderContainer start() => ProviderContainer(overrides: [
          timelineArtFileProvider
              .overrideWith((_) async => File('${dir.path}/art.json')),
        ],);
    final first = start();
    expect(await first.read(timelineArtProvider.future), isEmpty);
    final editor = first.read(timelineArtProvider.notifier);
    await editor.assign(
        'a', const StoryArtShot(kind: 'scene', image: 'school', at: 1),);
    await editor.assign(
        'b', const StoryArtShot(kind: 'cg', image: 'sky', at: 2),);
    first.dispose();
    final next = start();
    addTearDown(next.dispose);
    final restored = await next.read(timelineArtProvider.future);
    expect(restored['a']?.image, 'school');
    expect(restored['b']?.kind, 'cg');
    await next.read(timelineArtProvider.notifier).assign('a', null);
    expect((await next.read(timelineArtProvider.future)).keys, ['b']);
  });
}
