import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../ai/bookmark_editor.dart';
import '../ai/quote_selection.dart';
import 'evidence_range.dart';

/// A source has its own coordinate system. Neither translated titles nor
/// indices in the currently visible (possibly folded) list identify it.
class EvidenceSource {
  const EvidenceSource(this.item, this.title, this.kind,
      {this.collectionId = '', this.collectionTitle = '',});
  factory EvidenceSource.document(
          String entryId, String title, String kind, List<String> path,) =>
      EvidenceSource(
          LibraryRef.document(entryId, Uri.encodeComponent(jsonEncode(path))),
          title,
          kind,);

  final LibraryRef item;
  final String title, kind, collectionId, collectionTitle;
  List<String> get path => pathOf(item);
  static List<String> pathOf(LibraryRef ref) {
    if (ref.kind != LibraryRefKind.document) return const [];
    try {
      final data = jsonDecode(
          Uri.decodeComponent(ref.id.substring(ref.id.lastIndexOf('/') + 1)),);
      if (data is List) return data.whereType<String>().toList();
    } on FormatException {
      return const [];
    }
    return const [];
  }

  EvidenceSource part(String name, {String? sourceKind}) =>
      EvidenceSource.document(
        item.id.substring(0, item.id.lastIndexOf('/')),
        name.isEmpty ? title : '$title · $name',
        sourceKind ?? kind,
        [...path, name],
      );
  Widget wrap(List<String> rows, Widget child, {bool single = false}) =>
      _Block(source: this, rows: rows, single: single, child: child);
  Widget unit(String text, Widget child) =>
      wrap([text], EvidenceRow(index: 0, child: child), single: true);
}

class SavedExcerpt extends ConsumerWidget {
  const SavedExcerpt(this.entry, {super.key});
  final BookmarkEntry entry;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(context.t.bookmarkSourceChanged,
          style: theme.ui(14, color: theme.accentText),),
      const SizedBox(height: 12),
      Text(entry.title, style: theme.heading(18)),
      if (entry.speaker.isNotEmpty) Text(entry.speaker, style: theme.ui(14)),
      const SizedBox(height: 8),
      SelectableText(entry.quote, style: theme.text(16, height: 1.7)),
      if (entry.hasNote)
        Padding(
            padding: const EdgeInsets.only(top: 16),
            child: BookmarkAnnotation(child: SelectableText(entry.note,
                style: theme.text(15, color: theme.textSecondary),),),),
    ],);
  }
}

/// Only installed on routes opened from the bookmark browser.
class EvidenceTarget extends InheritedWidget {
  const EvidenceTarget({super.key, required this.entry, required super.child});
  final BookmarkEntry entry;
  static BookmarkEntry? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EvidenceTarget>()?.entry;
  @override
  bool updateShouldNotify(EvidenceTarget oldWidget) => entry != oldWidget.entry;
}

class _Block extends ConsumerStatefulWidget {
  const _Block(
      {required this.source,
      required this.rows,
      required this.single,
      required this.child,});
  final EvidenceSource source;
  final List<String> rows;
  final bool single;
  final Widget child;
  @override
  ConsumerState<_Block> createState() => _BlockState();
}

class _BlockState extends ConsumerState<_Block> {
  final anchor = GlobalKey();
  bool requested = false;
  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final src = widget.source;
    final target = EvidenceTarget.of(context);
    (int, int)? match;
    if (target != null && target.ref == src.item.toString()) {
      match = locateExcerpt(
        rows,
        start: target.lineIndex,
        end: target.endLineIndex,
        quote: target.quote,
        before: target.beforeText,
        after: target.afterText,
      );
      if (!requested) {
        requested = true;
        if (match != null) {
          revealEvidenceRow(anchor,()=>mounted?context:null);
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              showAppSheet<void>(
                  context, (_) => PlainSheet(child: SavedExcerpt(target)),);
            }
          });
        }
      }
    }
    return QuoteSelection(
      count: rows.length,
      textAt: (i) => rows[i],
      single: widget.single,
      onSave: (a, b, annotate) => editBookmark(
        context,
        ref,
        item: src.item,
        title: src.title,
        start: a,
        end: b,
        quote: rows.getRange(a, b + 1).join('\n'),
        beforeText: a > 0 ? rows[a - 1] : '',
        afterText: b + 1 < rows.length ? rows[b + 1] : '',
        sourceKind: src.kind,
        annotate: annotate,
        collectionId: src.collectionId,
        collectionTitle: src.collectionTitle,
      ),
      child: _Highlight(match, anchor, child: widget.child),
    );
  }
}

class _Highlight extends InheritedWidget {
  const _Highlight(this.range, this.anchor, {required super.child});
  final (int, int)? range;
  final GlobalKey anchor;
  @override
  bool updateShouldNotify(_Highlight oldWidget) => oldWidget.range != range;
}

class EvidenceRow extends ConsumerWidget {
  const EvidenceRow({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = context.dependOnInheritedWidgetOfExactType<_Highlight>();
    if (focus == null) return child;
    final range = focus.range;
    final active = range != null && range.$1 <= index && index <= range.$2;
    return QuoteRow(
        index: index,
        child: active
            ? ColoredBox(
                key: index == range.$1 ? focus.anchor : null,
                color: ref
                    .watch(themeProvider)
                    .accentPrimary
                    .withValues(alpha: .2),
                child: child,
              )
            : child,);
  }
}

/// Lazy slivers can mount a target before its true extent has been measured.
/// Recheck after layout until the target is visible or scrolling stops moving.
Future<void> revealEvidenceRow(GlobalKey anchor,BuildContext? Function() owner)async{
 double? previous;
 while(true){
  await WidgetsBinding.instance.endOfFrame;
  final context=owner();
  if(context==null||!context.mounted)return;
  final pos=Scrollable.maybeOf(context)?.position;
  if(pos==null||!pos.hasContentDimensions||pos.viewportDimension<=0||pos.isScrollingNotifier.value)return;
  if(previous==pos.pixels)return;
  previous=pos.pixels;
  final target=anchor.currentContext;
  if(target!=null && target.mounted){
    final box=target.findRenderObject() as RenderBox;
    final y=box.localToGlobal(Offset.zero).dy;
    if(y.isFinite && y>=0 && y<pos.viewportDimension-48){
      await Scrollable.ensureVisible(target,alignment:.18);
      return;
    }
    await Scrollable.ensureVisible(target,alignment:.18);
  }else{
    if(pos.extentAfter<=0)return;
    pos.jumpTo((pos.pixels+pos.viewportDimension*.8).clamp(pos.minScrollExtent,pos.maxScrollExtent));
  }
 }
}
