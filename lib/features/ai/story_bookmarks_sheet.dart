import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/userdata/user_data_store.dart';
import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../library/portrait_preview.dart';

/// Compact anchored action card shown when tapping or long-pressing a story
/// line: bookmark / remove, add or edit note, and copy line.
void showLineActionCard(
  BuildContext context, {
  required Rect anchor,
  required bool bookmarked,
  required bool hasNote,
  required VoidCallback onToggleBookmark,
  required VoidCallback onEditNote,
  required VoidCallback onCopy,
  VoidCallback? onClose,
}) =>
    showAnchoredCard(
      context,
      anchor: anchor,
      width: 216,
      height: 152,
      onClose: onClose,
      builder: (close) => _LineActionCard(
        bookmarked: bookmarked,
        hasNote: hasNote,
        onToggleBookmark: () {
          close();
          onToggleBookmark();
        },
        onEditNote: () {
          close();
          onEditNote();
        },
        onCopy: () {
          close();
          onCopy();
        },
      ),
    );

class _LineActionCard extends ConsumerWidget {
  const _LineActionCard({
    required this.bookmarked,
    required this.hasNote,
    required this.onToggleBookmark,
    required this.onEditNote,
    required this.onCopy,
  });

  final bool bookmarked;
  final bool hasNote;
  final VoidCallback onToggleBookmark;
  final VoidCallback onEditNote;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActionItem(
          key: const ValueKey('line-action-bookmark'),
          theme: theme,
          icon: bookmarked ? Icons.bookmark_remove_sharp : Icons.bookmark_add_sharp,
          label: bookmarked ? context.t.bookmarkRemove : context.t.bookmarkAdd,
          accent: !bookmarked,
          onTap: onToggleBookmark,
        ),
        Divider(height: 1, thickness: 1, color: theme.divider),
        _ActionItem(
          key: const ValueKey('line-action-note'),
          theme: theme,
          icon: Icons.edit_note_sharp,
          label: hasNote ? context.t.bookmarkEditNote : context.t.bookmarkAddNote,
          onTap: onEditNote,
        ),
        Divider(height: 1, thickness: 1, color: theme.divider),
        _ActionItem(
          key: const ValueKey('line-action-copy'),
          theme: theme,
          icon: Icons.content_copy_sharp,
          label: context.t.bookmarkCopyLine,
          onTap: onCopy,
        ),
      ],
    );
  }
}

class _ActionItem extends StatelessWidget {
  const _ActionItem({
    super.key,
    required this.theme,
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final AppThemeTokens theme;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return PressRow(
      onTap: onTap,
      shift: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: accent ? theme.accentText : theme.textPrimary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: theme.ui(14, weight: 700, color: theme.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog for writing or editing a note attached to a bookmarked line.
/// Returns the trimmed note text when saved, or null when cancelled.
Future<String?> showBookmarkNoteDialog(
  BuildContext context, {
  required String linePreview,
  String speaker = '',
  String initialNote = '',
}) {
  return showAppDialog<String>(
    context,
    (_) => _BookmarkNoteDialog(
      linePreview: linePreview,
      speaker: speaker,
      initialNote: initialNote,
    ),
  );
}

class _BookmarkNoteDialog extends ConsumerStatefulWidget {
  const _BookmarkNoteDialog({
    required this.linePreview,
    required this.speaker,
    required this.initialNote,
  });

  final String linePreview;
  final String speaker;
  final String initialNote;

  @override
  ConsumerState<_BookmarkNoteDialog> createState() =>
      _BookmarkNoteDialogState();
}

class _BookmarkNoteDialogState extends ConsumerState<_BookmarkNoteDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialNote);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final editing = widget.initialNote.trim().isNotEmpty;
    return AppDialog(
      title: editing ? context.t.bookmarkEditNote : context.t.bookmarkAddNote,
      code: 'note',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: theme.bgSecondary,
              border: Border(
                left: BorderSide(color: theme.trace, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.speaker.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      widget.speaker,
                      style: theme.ui(12, weight: 700, color: theme.textSecondary),
                    ),
                  ),
                Text(
                  widget.linePreview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.text(13, color: theme.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('bookmark-note-field'),
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            style: theme.text(15),
            decoration: InputDecoration(
              hintText: context.t.bookmarkNoteHint,
            ),
          ),
        ],
      ),
      actions: [
        AppButton(
          context.t.materialsCancel,
          small: true,
          kind: ButtonKind.quiet,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          context.t.materialsSave,
          key: const ValueKey('bookmark-note-save'),
          small: true,
          kind: ButtonKind.go,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}

/// Bottom sheet listing all bookmarks in the current story.
Future<void> showStoryBookmarksSheet(
  BuildContext context, {
  required String storyTitle,
  required List<BookmarkEntry> bookmarks,
  required void Function(int lineIndex) onJump,
  required Future<void> Function(BookmarkEntry entry) onEditNote,
  required Future<void> Function(BookmarkEntry entry) onDelete,
}) {
  return showAppSheet<void>(
    context,
    (sheetContext) => _StoryBookmarksSheet(
      storyTitle: storyTitle,
      initialBookmarks: bookmarks,
      onJump: (lineIndex) {
        Navigator.of(sheetContext).pop();
        onJump(lineIndex);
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
  final void Function(int lineIndex) onJump;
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
                  key: ValueKey('story-bookmark-${entry.lineIndex}'),
                  onTap: () => widget.onJump(entry.lineIndex),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IndexTag(
                          '#${entry.lineIndex + 1}',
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
                              entry.snippet,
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
                                  child: Text(
                                    entry.note,
                                    style: theme.text(
                                      13,
                                      color: theme.textSecondary,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SquareIconButton(
                        key: ValueKey('story-bookmark-note-${entry.lineIndex}'),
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
                          'story-bookmark-delete-${entry.lineIndex}',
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
