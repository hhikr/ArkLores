import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../gamedata/story_art_pack_provider.dart';
import 'story_art.dart';

final timelineArtFileProvider = Provider<Future<File>>((ref) async {
  final root = await getApplicationDocumentsDirectory();
  return File('${root.path}/userdata/timeline_art.json');
});

final timelineArtProvider =
    AsyncNotifierProvider<TimelineArt, Map<String, StoryArtShot>>(
        TimelineArt.new,);

/// Gallery shots have one base image. Save only its reference, not a second
/// copy of the art pack. Keys are stable across reordered timeline imports.
class TimelineArt extends AsyncNotifier<Map<String, StoryArtShot>> {
  @override
  Future<Map<String, StoryArtShot>> build() async {
    final file = await ref.watch(timelineArtFileProvider);
    if (!await file.exists()) return {};
    final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return {
      for (final entry in data.entries)
        if (entry.value case [final String kind, final String image])
          entry.key: StoryArtShot(kind: kind, image: image, at: 0),
    };
  }

  Future<void> assign(String id, StoryArtShot? shot) async {
    final next = {...await future};
    if (shot == null) {
      next.remove(id);
    } else {
      next[id] = shot;
    }
    final file = await ref.read(timelineArtFileProvider);
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
        jsonEncode({
          for (final e in next.entries) e.key: [e.value.kind, e.value.image],
        }),
        flush: true,);
    await temp.rename(file.path);
    state = AsyncData(next);
  }
}

/// A removed pack must not leave an empty square on the timeline.
final visibleTimelineArtProvider =
    FutureProvider.autoDispose.family<StoryArtShot?, String>((ref, id) async {
  final shot = ref.watch(timelineArtProvider).valueOrNull?[id];
  if (shot == null) return null;
  final pack = await ref.watch(storyArtPackProvider.future);
  final key = (shot.image, shot.kind);
  return (await pack.artInfo([key])).containsKey(key) ? shot : null;
});
