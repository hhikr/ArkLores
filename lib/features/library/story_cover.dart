import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/library/library_provider.dart';
import '../../core/library/library_queries.dart';

/// Installed posters never need a network request.
final storyCoverAssetsProvider = FutureProvider<Set<String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return manifest
      .listAssets()
      .where((s) => s.startsWith('assets/story_covers/'))
      .toSet();
});

String _key(LibraryCollection c) => c.kind == 'main' ? c.id : c.name;

String storyCoverPath(LibraryCollection c) =>
    'assets/story_covers/${_key(c)}.webp';

ImageProvider? storyCover(WidgetRef ref, LibraryCollection collection) {
  return storyCoverById(ref, collection.id, _key(collection));
}

ImageProvider? storyCoverById(WidgetRef ref, String id, String name) {
  final bytes = ref.watch(archivePostersProvider).valueOrNull?[id];
  if (bytes != null) return MemoryImage(bytes);
  final assets = ref.watch(storyCoverAssetsProvider).valueOrNull;
  if (assets == null) return null;
  for (final key in [id, name]) {
    final path = 'assets/story_covers/$key.webp';
    if (assets.contains(path)) return AssetImage(path);
  }
  return null;
}
