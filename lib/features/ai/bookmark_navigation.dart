import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/library/library_provider.dart';
import '../../core/materials/material_provider.dart';
import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../library/collection_page.dart';
import '../library/entry_page.dart';
import '../library/evidence_source.dart';
import '../library/library_widgets.dart';
import '../library/material_pages.dart';
import '../library/my_materials.dart';
import '../library/operator_page.dart';
import '../library/terra_timeline_page.dart';
import 'story_reader_page.dart';

Future<void> openBookmark(
    BuildContext context, WidgetRef ref, BookmarkEntry entry,) async {
  await Navigator.of(context).push(smoothPageRoute<void>(
      frosted: true, builder: (_) => _Destination(entry),),);
}

class _Destination extends ConsumerWidget {
  const _Destination(this.entry);
  final BookmarkEntry entry;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = LibraryRef.tryParse(entry.ref);
    Widget fallback() =>
        LibraryScaffold(title: entry.title, body: SavedExcerpt(entry));
    if (item == null) return fallback();
    final id = item.id;
    Widget target(Widget child) => EvidenceTarget(entry: entry, child: child);
    Widget resolved<T>(AsyncValue<T?> value, Widget Function(T data) render) =>
        value.when(
          loading: () => const Scaffold(body: LoadingView()),
          error: (_, __) => fallback(),
          data: (data) => data == null ? fallback() : target(render(data)),
        );
    switch (item.kind) {
      case LibraryRefKind.story:
        return StoryReaderPage(storyId: id, bookmark: entry);
      case LibraryRefKind.user:
        return resolved(
            ref.watch(materialProvider(id)), (_) => MyMaterialPage(id: id),);
      case LibraryRefKind.record:
        if (id.startsWith('timeline/')) {
          return resolved(
              ref.watch(terraTimelineProvider),
              (data) => data.byId(id) == null
                  ? fallback()
                  : TerraTimelinePage(focusEventId: id),);
        }
        if (id.startsWith('material/')) {
          final page = id.substring('material/'.length);
          return resolved(
              ref.watch(citedMaterialProvider(page)),
              (doc) => entry.lineIndex >= doc.blocks.length
                  ? fallback()
                  : MaterialReaderPage(
                      pageId: page,
                      start: entry.lineIndex,
                      end: entry.endLineIndex,
                      showFullChapter: true,),);
        }
        if (id.startsWith('collection/')) {
          final key = id.substring('collection/'.length);
          return resolved(ref.watch(collectionIntroProvider(key)),
              (_) => CollectionPage(collectionId: key),);
        }
        return fallback();
      case LibraryRefKind.document:
        final cut = id.lastIndexOf('/');
        if (cut < 1) return fallback();
        final key = id.substring(0, cut);
        final path = EvidenceSource.pathOf(item);
        if (path.length < 3) return fallback();
        return resolved(
            ref.watch(entryProvider(key)),
            (e) => resolved(ref.watch(entryTextsProvider(e)), (blocks) {
                  final nickname = ref.watch(nicknameProvider);
                  if (!blocks.indexed.any((pair) => EntryPage.matchesBookmarkSource(
                    e, pair.$2, EntryPage.occurrence(blocks, pair.$1),
                    path, nickname,
                  ),)) {
                    return fallback();
                  }
                  return e.type == 'operator'
                      ? OperatorPage(entryId: key)
                      : EntryPage(entryId: key);
                }),);
    }
  }
}
