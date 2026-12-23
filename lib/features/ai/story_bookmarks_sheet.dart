import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';

import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';

import 'bookmark_editor.dart';

/// Bottom sheet listing all bookmarks in the current story.
Future<void> showStoryBookmarksSheet(
  BuildContext context, {
  required String storyTitle,
  required List<BookmarkEntry> bookmarks,
  required void Function(BookmarkEntry entry) onJump,
  required Future<void> Function(BookmarkEntry entry) onEditNote,
  required Future<void> Function(BookmarkEntry entry) onDelete,
}) {
  return showAppSheet<void>(
    context,
    (sheetContext) => _StoryBookmarksSheet(
      storyTitle: storyTitle,
      initialBookmarks: bookmarks,
      onJump: (entry) {
        Navigator.of(sheetContext).pop();
        onJump(entry);
      },
      onEditNote: onEditNote,
      onDelete: onDelete,
    ),
  );
}

class _StoryBookmarksSheet extends ConsumerStatefulWidget {
  const _StoryBookmarksSheet({
    required this.storyTitle,
    required this.initialBookmarks,
    required this.onJump,
    required this.onEditNote,
    required this.onDelete,
  });

  final String storyTitle;
  final List<BookmarkEntry> initialBookmarks;
  final void Function(BookmarkEntry entry) onJump;
  final Future<void> Function(BookmarkEntry entry) onEditNote;
  final Future<void> Function(BookmarkEntry entry) onDelete;

  @override
  ConsumerState<_StoryBookmarksSheet> createState() =>
      _StoryBookmarksSheetState();
}

class _StoryBookmarksSheetState extends ConsumerState<_StoryBookmarksSheet> {
  late final List<BookmarkEntry> _items = List.of(widget.initialBookmarks);

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final maxH = MediaQuery.sizeOf(context).height * 0.65;
    return SheetFrame(
      title: context.t.bookmarksInStory,
      code: 'marks',
      children: [
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: EmptyState(text: context.t.bookmarksStoryEmpty),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              itemCount: _items.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, thickness: 1, color: theme.divider),
              itemBuilder: (context, i) {
                final entry = _items[i];
                return PressRow(
                  key: ValueKey('story-bookmark-${entry.id}'),
                  onTap: () => widget.onJump(entry),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IndexTag(
                          entry.lineIndex == entry.endLineIndex
                              ? '#${entry.lineIndex + 1}'
                              : '#${entry.lineIndex + 1}–${entry.endLineIndex + 1}',
                          current: true,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (entry.speaker.isNotEmpty)
                                Text(
                                  entry.speaker,
                                  style: theme.heading(14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              Text(
                                entry.quote,
                                style: theme.text(14, color: theme.textPrimary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (entry.hasNote)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    padding: const EdgeInsets.only(left: 8),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: theme.trace,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    child: BookmarkAnnotation(child: Text(
                                      entry.note,
                                      style: theme.text(
                                        13,
                                        color: theme.textSecondary,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SquareIconButton(
                          key: ValueKey('story-bookmark-note-${entry.id}'),
                          tooltip: entry.hasNote
                              ? context.t.bookmarkEditNote
                              : context.t.bookmarkAddNote,
                          icon: Icons.edit_note_sharp,
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await widget.onEditNote(entry);
                          },
                        ),
                        SquareIconButton(
                          key: ValueKey(
                            'story-bookmark-delete-${entry.id}',
                          ),
                          tooltip: context.t.bookmarkRemove,
                          icon: Icons.delete_outline_sharp,
                          color: theme.danger,
                          onPressed: () async {
                            setState(() => _items.removeAt(i));
                            await widget.onDelete(entry);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
