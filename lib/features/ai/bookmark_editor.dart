import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_provider.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';

Future<String?> promptFolderName(BuildContext context, {String initial = ''}) =>
    showDialog<String>(
        context: context,
        builder: (context) {
          var name = initial;
          void submit() {
            if (name.trim().isNotEmpty) Navigator.pop(context, name.trim());
          }

          return AlertDialog(
            shape: const RoundedRectangleBorder(),
            title: Text(initial.isEmpty
                ? context.t.bookmarkNewFolder
                : context.t.bookmarkRenameFolder,),
            content: TextFormField(
              key: const ValueKey('bookmark-folder-name'),
              autofocus: true,
              initialValue: initial,
              maxLength: 64,
              decoration:
                  InputDecoration(labelText: context.t.bookmarkFolderName),
              onChanged: (v) => name = v,
              onFieldSubmitted: (_) => submit(),
            ),
            actions: [
              AppButton(context.t.materialsCancel,
                  onPressed: () => Navigator.pop(context),),
              AppButton(context.t.materialsSave,
                  onPressed: submit, kind: ButtonKind.go,),
            ],
          );
        },);

Future<bool> editExistingBookmark(
        BuildContext context, WidgetRef ref, BookmarkEntry entry,
        {bool annotate = false,}) =>
    editBookmark(context, ref,
        item: LibraryRef.tryParse(entry.ref) ?? LibraryRef.record(entry.ref),
        title: entry.title,
        start: entry.lineIndex,
        end: entry.endLineIndex,
        quote: entry.quote,
        existing: entry,
        annotate: annotate,);

Future<bool> editBookmark(
  BuildContext context,
  WidgetRef ref, {
  required LibraryRef item,
  required String title,
  required int start,
  required int end,
  required String quote,
  String speaker = '',
  String beforeText = '',
  String afterText = '',
  String collectionId = '',
  String collectionTitle = '',
  String sourceKind = '',
  bool annotate = false,
  BookmarkEntry? existing,
}) async {
  final t = context.t;
  try {
    final store = await ref.read(userDataStoreProvider.future);
    final old = existing ??
        (await store.bookmarksFor(item))
            .where((e) => e.lineIndex == start &&
                e.endLineIndex == end && e.quote == quote,)
            .firstOrNull;
    final folders = await store.bookmarkFolders();
    if (!context.mounted) return false;
    Future<Object?>? dismissed;
    final saved = await showAppSheet<bool>(
        context,
        (sheetContext) {
          dismissed = ModalRoute.of(sheetContext)?.completed;
          return _BookmarkSheet(
              title: title,
              quote: quote,
              annotate: annotate,
              existing: old,
              folders: folders,
              onSave: (note, ids, names) async {
                for (final name in names) {
                  ids.add((await store.createBookmarkFolder(name)).id);
                }
                if (old != null) {
                  await store.updateBookmarkNote(old.id, note, folderIds: ids);
                } else {
                  await store.saveBookmark(
                    item: item,
                    title: title,
                    lineIndex: start,
                    endLineIndex: end,
                    snippet: quote,
                    quote: quote,
                    speaker: speaker,
                    beforeText: beforeText,
                    afterText: afterText,
                    collectionId: collectionId,
                    collectionTitle: collectionTitle,
                    sourceKind: sourceKind,
                    note: note,
                    folderIds: ids,
                  );
                }
              },
            );
        },
    );
    // The pop result arrives before the sheet has finished animating out.
    await dismissed;
    if (saved != true) return false;
    if (context.mounted) {
      invalidateBookmarks(
          ref, item.kind == LibraryRefKind.story ? item.id : null,);
      showToast(context, old == null ? t.bookmarkAdded : t.materialsSave);
    }
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, t.materialsSaveFailed);
    return false;
  }
}

class _BookmarkSheet extends ConsumerStatefulWidget {
  const _BookmarkSheet(
      {required this.title,
      required this.quote,
      required this.annotate,
      required this.existing,
      required this.folders,
      required this.onSave,});
  final String title, quote;
  final bool annotate;
  final BookmarkEntry? existing;
  final List<BookmarkFolder> folders;
  final Future<void> Function(String note, Set<String> ids, Set<String> names)
      onSave;
  @override
  ConsumerState<_BookmarkSheet> createState() => _BookmarkSheetState();
}

class _BookmarkSheetState extends ConsumerState<_BookmarkSheet> {
  late final note = TextEditingController(text: widget.existing?.note);
  late final selected = {...?widget.existing?.folderIds};
  final added = <String, bool>{};
  bool busy = false, failed = false;
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> addFolder() async {
    final name = await promptFolderName(context);
    if (name == null || !mounted) return;
    final match = widget.folders.where((f) => f.name == name).firstOrNull;
    setState(() {
      if (match == null) {
        added[name] = true;
      } else {
        selected.add(match.id);
      }
    });
  }

  Future<void> save() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.onSave(note.text.trim(), {...selected},
          added.keys.where((name) => added[name]!).toSet(),);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final t = context.t;
    Widget folder(String name, bool checked, ValueChanged<bool> change) =>
        Material(type: MaterialType.transparency,child:CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(name, style: theme.text(15)),
          value: checked,
          activeColor: theme.accentPrimary,
          checkColor: theme.onAccent,
          onChanged: busy ? null : (v) => change(v == true),
        ),);
    final children = <Widget>[
      Text(widget.title,
          style: theme.ui(14), maxLines: 2, overflow: TextOverflow.ellipsis,),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
            border:
                Border(left: BorderSide(width: 3, color: theme.accentPrimary)),),
        child: Text(widget.quote,
            style: theme.text(14, color: theme.textSecondary),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,),
      ),
      TextField(
        key: const ValueKey('bookmark-note'),
        controller: note,
        autofocus: widget.annotate,
        minLines: 1,
        maxLines: 5,
        decoration: InputDecoration(
            labelText: t.bookmarkAddNote, hintText: t.bookmarkNoteHint,),
      ),
      Row(children: [
        Expanded(child: Text(t.bookmarkFolders, style: theme.ui(15))),
        IconButton(
          key: const ValueKey('bookmark-create-folder'),
          tooltip: t.bookmarkNewFolder,
          onPressed: busy ? null : addFolder,
          icon: const Icon(Icons.create_new_folder_sharp),
        ),
      ],),
      Text(t.bookmarkNoFolderNeeded,
          style: theme.text(12, color: theme.textSecondary),),
      for (final name in added.keys)
        folder(
            name, added[name]!, (value) => setState(() => added[name] = value),),
      for (final f in widget.folders)
        folder(
            f.name,
            selected.contains(f.id),
            (value) => setState(() {
                  if (value) {
                    selected.add(f.id);
                  } else {
                    selected.remove(f.id);
                  }
                }),),
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SheetFrame(
        title: widget.annotate
            ? t.bookmarkAddNote
            : widget.existing == null
                ? t.bookmarkAdd
                : t.bookmarksTitle,
        children: [
          Flexible(
              child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shrinkWrap: true,
                  children: children,),),
          if (failed)
            Text(t.materialsSaveFailed,
                style: theme.text(13, color: theme.danger),),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                AppButton(t.materialsCancel,
                    onPressed: busy ? null : () => Navigator.pop(context),),
                const SizedBox(width: 12),
                Expanded(
                    child: AppButton(t.materialsSave,
                        key: const ValueKey('bookmark-save'),
                        kind: ButtonKind.go,
                        busy: busy,
                        onPressed: busy ? null : save,),),
              ],),),
        ],
      ),
    );
  }
}

class BookmarkAnnotation extends ConsumerWidget {
  const BookmarkAnnotation({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final nickname = ref.watch(nicknameProvider).trim();
    final name = nickname.isEmpty ? context.t.profileNicknameDefault : nickname;
    final author = name.startsWith('Dr.') ? name : 'Dr.$name';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.t.bookmarkAuthor(author),
            style: theme.ui(12, weight: 600, color: theme.textPrimary),),
        const SizedBox(height: 2),
        child,
      ],
    );
  }
}
