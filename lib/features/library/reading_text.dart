/// Long text as it is read in the library: in the reading font (Settings),
/// one paragraph per line of the source with room between them, `【标签】`
/// fields set off from their values, and the parts of a profile (its `##`
/// headings) as sections that fold.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/build/text_harvest.dart' show cleanRichText;
import '../../core/library/placeholders.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';

/// The style of long text: the reading font chosen in Settings (思源黑体
/// by default), a generous line height.
TextStyle readingStyle(
  AppThemeTokens theme, {
  double size = 16,
  Color? color,
}) =>
    theme.bodyFont.copyWith(
      fontFamily: theme.readingFontFamily,
      color: color ?? theme.textPrimary,
      fontSize: size,
      height: 1.85,
      letterSpacing:
          theme.readingFontFamily == ReadingFont.kai.family ? 0.2 : 0,
    );

/// A reading font's name set in that font, so the choice shows what it
/// picks (the settings and the onboarding); 黑体 in its heaviest weight.
TextStyle readingFontSample(ReadingFont font) => TextStyle(
      fontFamily: font.family,
      fontFamilyFallback: cjkSansFallback,
      fontWeight: font == ReadingFont.sans ? FontWeight.w900 : null,
      fontVariations: font == ReadingFont.sans
          ? const [FontVariation('wght', 900)]
          : const [],
    );

/// A `【标签】值` line, or a `标签：值` line of a field list.
final RegExp _bracketField = RegExp(r'^【([^】]{1,16})】\s*(.*)$');
final RegExp _colonField = RegExp(r'^([^：:\s]{1,10})[：:]\s*(.+)$');

/// Whether [text] opens with a list of facts: every line of its first block
/// (up to a blank line) a short `标签：值` field, such as an Endfield
/// operator's faction, race, expertise and hobbies (what follows them, their
/// descriptions, reads as text).
bool isFieldList(String text) {
  final lines = [
    for (final l in text.trim().split(RegExp(r'\n\s*\n')).first.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  return lines.isNotEmpty &&
      lines.length <= 16 &&
      lines.every(_colonField.hasMatch);
}

/// One paragraph of [ReadingText]: plain [text] (no [label]), a field
/// ([label] and its value as [text]), or a label alone that heads what
/// follows (empty [text]); [gap] is the room above it.
typedef ReadingParagraph = ({String? label, String text, double gap});

/// The paragraphs of [clean] (already cleaned text): every line its own
/// paragraph, a blank line a wider gap, `【标签】` lines as fields, and with
/// [fields] the `标签：值` lines of the first block as fields too.
List<ReadingParagraph> readingParagraphs(String clean, {bool fields = false}) {
  final out = <ReadingParagraph>[];
  var gap = 0.0;
  var firstBlock = true;
  for (final raw in clean.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      if (out.isNotEmpty) {
        gap = 18;
        firstBlock = false;
      }
      continue;
    }
    final bracket = _bracketField.firstMatch(line);
    final colon = fields && firstBlock ? _colonField.firstMatch(line) : null;
    final field = bracket ?? colon;
    if (field != null && field.group(2)!.trim().isEmpty) {
      out.add((label: field.group(1)!, text: '', gap: out.isEmpty ? 0 : 14));
      gap = 4;
    } else if (field != null) {
      out.add(
        (
          label: field.group(1)!,
          text: field.group(2)!.trim(),
          gap: out.isEmpty ? 0 : gap,
        ),
      );
      gap = 6;
    } else {
      out.add((label: null, text: line, gap: out.isEmpty ? 0 : gap));
      gap = 8;
    }
  }
  return out;
}

/// One [ReadingParagraph] with the room above it.
class ReadingParagraphView extends StatelessWidget {
  const ReadingParagraphView(
    this.paragraph, {
    super.key,
    required this.theme,
    this.size = 16,
  });

  final ReadingParagraph paragraph;
  final AppThemeTokens theme;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = paragraph;
    final Widget child;
    if (p.label == null) {
      child = Text(p.text, style: readingStyle(theme, size: size));
    } else if (p.text.isEmpty) {
      child = Text(p.label!, style: theme.heading(15));
    } else {
      child = Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 76),
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                p.label!,
                style: theme.ui(13, weight: 600, color: theme.textSecondary),
              ),
            ),
          ),
          Expanded(child: Text(p.text, style: readingStyle(theme, size: size))),
        ],
      );
    }
    return p.gap == 0
        ? child
        : Padding(padding: EdgeInsets.only(top: p.gap), child: child);
  }
}

/// [text] as paragraphs ([readingParagraphs]), selectable as one text.
class ReadingText extends ConsumerWidget {
  const ReadingText(
    this.text, {
    super.key,
    this.fields = false,
    this.size = 16,
  });

  final String text;
  final bool fields;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final clean =
        cleanRichText(withPlaceholders(text, ref.watch(nicknameProvider)));
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in readingParagraphs(clean, fields: fields))
            ReadingParagraphView(p, theme: theme, size: size),
        ],
      ),
    );
  }
}

/// The head of a part that folds, for a part drawn row by row (a lazy
/// list): the title, a short note (a count) and a chevron; tapping it calls
/// [onTap]. Its trace rail stays while the part is open (the rows under it
/// draw theirs, so the rail runs the length of the part). At least 48 high.
/// A part built whole uses [FoldSection].
class FoldHead extends StatelessWidget {
  const FoldHead({
    super.key,
    required this.title,
    required this.open,
    required this.onTap,
    this.trailing,
    this.plain = false,
  });

  final String title;
  final bool open;
  final VoidCallback onTap;
  final String? trailing;
  final bool plain;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: open,
        child: PressRow(
          key: ValueKey('fold-$title'),
          onTap: onTap,
          shift: false,
          marked: open,
          child: FoldHeadRow(
            title: title,
            open: open,
            trailing: trailing,
            plain: plain,
          ),
        ),
      );
}

/// What a fold's head shows: the title, a short note and a chevron that
/// turns down when the part is open. At least 48 high; room on the left for
/// the trace rail.
class FoldHeadRow extends ConsumerWidget {
  const FoldHeadRow({
    super.key,
    required this.title,
    required this.open,
    this.trailing,
    this.plain = false,
  });

  final String title;
  final bool open;
  final String? trailing;
  final bool plain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final d = Motion.of(context, Motion.wipe);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: EdgeInsets.fromLTRB(plain ? 12 : 14, 10, plain ? 0 : 10, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: theme.heading(16)),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(trailing!, style: theme.field()),
              ),
            AnimatedRotation(
              turns: open ? 0 : -0.25,
              duration: d,
              curve: Motion.mech,
              child: Icon(
                Icons.expand_more_sharp,
                color: open ? theme.textPrimary : theme.textSecondary,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A part of a page under a heading that folds: a panel with a hairline
/// frame, the head ([FoldHead]) and what it holds; tapping the head folds or
/// unfolds the body in a short, straight motion.
class FoldSection extends ConsumerStatefulWidget {
  const FoldSection({
    super.key,
    required this.title,
    required this.child,
    this.initiallyOpen = true,
    this.trailing,
    this.plain = false,
    this.onToggle,
  });

  final String title;
  final Widget child;
  final bool initiallyOpen;

  /// Called with the new state just before the part opens or folds.
  final ValueChanged<bool>? onToggle;

  /// A short note after the title (a count).
  final String? trailing;

  /// Without the panel around it (inside another panel).
  final bool plain;

  @override
  ConsumerState<FoldSection> createState() => _FoldSectionState();
}

class _FoldSectionState extends ConsumerState<FoldSection> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    // The rail on the left runs along the head while pressed, then down
    // with the body as it opens, and stays while the part is open.
    final column = Semantics(
      button: true,
      expanded: _open,
      child: FoldBlock(
        headKey: ValueKey('fold-${widget.title}'),
        open: _open,
        onTap: () {
          widget.onToggle?.call(!_open);
          setState(() => _open = !_open);
        },
        head: FoldHeadRow(
          title: widget.title,
          open: _open,
          trailing: widget.trailing,
          plain: widget.plain,
        ),
        body: () => Padding(
          padding: EdgeInsets.fromLTRB(
            widget.plain ? 12 : 14,
            0,
            widget.plain ? 0 : 14,
            14,
          ),
          child: widget.child,
        ),
      ),
    );
    if (widget.plain) return column;
    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        border: Border.all(color: theme.divider),
      ),
      child: column,
    );
  }
}

/// The parts of a profile document (`## ` headings): (heading or null,
/// body), in order.
List<({String? title, String body})> profileSections(String text) {
  final out = <({String? title, List<String> lines})>[];
  for (final line in text.split('\n')) {
    if (line.startsWith('## ')) {
      out.add((title: line.substring(3).trim(), lines: <String>[]));
    } else {
      if (out.isEmpty) out.add((title: null, lines: <String>[]));
      out.last.lines.add(line);
    }
  }
  return [
    for (final s in out)
      if (s.lines.join('\n').trim().isNotEmpty)
        (title: s.title, body: s.lines.join('\n').trim()),
  ];
}

/// A profile document (`## ` headings) in a small place (a quoted record):
/// each part a [FoldSection], open or folded as Settings say
/// ([profileSectionsOpenProvider]); the voice lines as [VoiceLines]; a list
/// of facts as fields. A page shows a whole file with [ProfileSliver].
class ProfileText extends ConsumerWidget {
  const ProfileText(this.text, {super.key});

  final String text;

  /// The parts of [text]: (heading or null, body), in order.
  static List<({String? title, String body})> sections(String text) =>
      profileSections(text);

  /// Whether a part holds voice lines (`标题：台词` per line) by its heading.
  static bool isVoice(String? title) => title != null && title.contains('语音');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(profileSectionsOpenProvider);
    final parts = sections(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, s) in parts.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          if (s.title == null)
            ReadingText(s.body, fields: isFieldList(s.body))
          else
            FoldSection(
              key: ValueKey('profile-section-${s.title}-$i'),
              title: s.title!,
              initiallyOpen: open,
              trailing: isVoice(s.title)
                  ? '${VoiceLines.parse(s.body).length}'
                  : null,
              child: isVoice(s.title)
                  ? VoiceLines(s.body)
                  : ReadingText(s.body, fields: isFieldList(s.body)),
            ),
        ],
      ],
    );
  }
}

/// A profile document (`## ` headings) as rows of a lazy list: only the
/// rows on screen are built and laid out, so a long file (an operator's
/// archives and its voice sets, thousands of lines) opens as fast as a
/// short one. Each paragraph and each voice line is a row; a part's head
/// folds it ([profileSectionsOpenProvider] says how they start); the rows of
/// a part draw its panel between them. Put it in a [CustomScrollView] (in a
/// [SelectionArea] for the text to be selectable).
class ProfileSliver extends ConsumerStatefulWidget {
  const ProfileSliver(
    this.text, {
    super.key,
    this.padding = EdgeInsets.zero,
    this.focusSection,
  });

  /// The document, cleaned ([cleanRichText], placeholders filled).
  final String text;

  /// Room left and right of the rows.
  final EdgeInsets padding;

  /// Optional section heading to auto-expand and scroll into view once.
  final String? focusSection;

  @override
  ConsumerState<ProfileSliver> createState() => _ProfileSliverState();
}

/// A part of a [ProfileSliver]: its heading (null: no panel, no fold) and its
/// rows, paragraphs or voice lines.
typedef _ProfilePart = ({
  String? title,
  List<ReadingParagraph> paragraphs,
  List<({String title, String line})> voices,
});

class _ProfileSliverState extends ConsumerState<ProfileSliver> {
  /// The parts whose state is not the setting's (tapped).
  final Set<int> _toggled = {};
  late List<_ProfilePart> _parts = _parse(widget.text);
  final GlobalKey _focusKey = GlobalKey();
  bool _scrolledToFocus = false;
  int _focusScrollAttempts = 0;

  int? _focusedIndex() {
    final target = widget.focusSection?.trim();
    if (target == null || target.isEmpty) return null;
    for (var i = 0; i < _parts.length; i++) {
      final t = _parts[i].title?.trim();
      if (t == null || t.isEmpty) continue;
      if (t == target || t.contains(target) || target.contains(t)) return i;
    }
    return null;
  }

  bool _isOpen(int i, bool openByDefault, int? focused) {
    final baseOpen = focused == i ? true : openByDefault;
    return baseOpen != _toggled.contains(i);
  }

  int _estimatedRowIndexBefore(int focused, bool openByDefault) {
    var count = 0;
    for (var i = 0; i < focused && i < _parts.length; i++) {
      final p = _parts[i];
      if (p.title != null) count++;
      if (p.title == null || _isOpen(i, openByDefault, focused)) {
        count += p.voices.isNotEmpty ? p.voices.length : p.paragraphs.length;
      }
    }
    return count;
  }

  void _scheduleFocusScroll() {
    final focused = _focusedIndex();
    if (_scrolledToFocus || focused == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scrolledToFocus) return;
      final ctx = _focusKey.currentContext;
      if (ctx != null) {
        _scrolledToFocus = true;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.15,
          duration: Motion.of(context, Motion.row),
          curve: Motion.ease,
        );
        return;
      }
      final scrollable = Scrollable.maybeOf(context);
      if (scrollable == null || _focusScrollAttempts >= 6) return;
      _focusScrollAttempts++;
      final openByDefault = ref.read(profileSectionsOpenProvider);
      final rowsBefore = _estimatedRowIndexBefore(focused, openByDefault);
      final pos = scrollable.position;
      if (pos.hasPixels && pos.hasContentDimensions) {
        final step = _focusScrollAttempts == 1
            ? (rowsBefore * 42.0)
            : (pos.pixels + pos.viewportDimension * 0.75);
        final next = step.clamp(pos.minScrollExtent, pos.maxScrollExtent);
        if ((next - pos.pixels).abs() > 1.0) {
          pos.jumpTo(next);
          _scheduleFocusScroll();
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduleFocusScroll();
  }

  static List<_ProfilePart> _parse(String text) => [
        for (final s in profileSections(text))
          (
            title: s.title,
            paragraphs: ProfileText.isVoice(s.title)
                ? const []
                : readingParagraphs(s.body, fields: isFieldList(s.body)),
            voices: ProfileText.isVoice(s.title)
                ? VoiceLines.parse(s.body)
                : const [],
          ),
      ];

  @override
  void didUpdateWidget(ProfileSliver old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _parts = _parse(widget.text);
      _toggled.clear();
      _scrolledToFocus = false;
      _focusScrollAttempts = 0;
      _scheduleFocusScroll();
    } else if (old.focusSection != widget.focusSection) {
      final focused = _focusedIndex();
      if (focused != null) _toggled.remove(focused);
      _scrolledToFocus = false;
      _focusScrollAttempts = 0;
      _scheduleFocusScroll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final openByDefault = ref.watch(profileSectionsOpenProvider);
    final focused = _focusedIndex();
    // The rows in order: (part, row in the part or -1 for the head).
    final rows = <(int, int)>[];
    for (final (i, p) in _parts.indexed) {
      final open = p.title == null || _isOpen(i, openByDefault, focused);
      if (p.title != null) rows.add((i, -1));
      if (open) {
        final n = p.voices.isNotEmpty ? p.voices.length : p.paragraphs.length;
        for (var r = 0; r < n; r++) {
          rows.add((i, r));
        }
      }
    }
    return SliverPadding(
      padding: widget.padding,
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, k) {
            final (i, r) = rows[k];
            final last = k == rows.length - 1 || rows[k + 1].$1 != i;
            return _row(theme, openByDefault, focused, i, r, last);
          },
          childCount: rows.length,
          // Each row is a paragraph: cheap to rebuild, nothing to keep.
          addAutomaticKeepAlives: false,
        ),
      ),
    );
  }

  /// Row [r] of part [i] (-1: its head); [last] closes the part's panel.
  Widget _row(
    AppThemeTokens theme,
    bool openByDefault,
    int? focused,
    int i,
    int r,
    bool last,
  ) {
    final p = _parts[i];
    final first = i == 0 && r <= 0;
    final open = _isOpen(i, openByDefault, focused);
    if (p.title == null) {
      final para = p.paragraphs[r];
      return ReadingParagraphView(para, theme: theme);
    }
    final side = BorderSide(color: theme.divider);
    final Widget child;
    if (r < 0) {
      child = FoldHead(
        key: ValueKey('profile-section-${p.title}-$i'),
        title: p.title!,
        open: open,
        trailing: p.voices.isNotEmpty ? '${p.voices.length}' : null,
        onTap: () => setState(() {
          if (!_toggled.remove(i)) _toggled.add(i);
        }),
      );
    } else if (p.voices.isNotEmpty) {
      child = Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, last ? 6 : 0),
        child: VoiceLine(p.voices[r], first: r == 0),
      );
    } else {
      child = Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, last ? 14 : 0),
        child: ReadingParagraphView(p.paragraphs[r], theme: theme),
      );
    }
    return Padding(
      key: r < 0 && focused == i ? _focusKey : null,
      padding: EdgeInsets.only(top: r < 0 && !first ? 10 : 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.cardSurface,
          border: Border(
            left: side,
            right: side,
            top: r < 0 ? side : BorderSide.none,
            bottom: last ? side : BorderSide.none,
          ),
        ),
        // The rows of an open part carry on the head's rail, so it runs the
        // length of the part (the head draws its own, which also answers
        // the finger).
        child: r < 0
            ? child
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: theme.trace,
                      width: traceRailWidth,
                    ),
                  ),
                ),
                child: child,
              ),
      ),
    );
  }
}

/// Voice lines (`标题：台词` per line) in the order given (the game's), as a
/// list like the wikis' voice tables: each line's title over it, a hairline
/// between lines.
class VoiceLines extends StatelessWidget {
  const VoiceLines(this.text, {super.key});

  final String text;

  static List<({String title, String line})> parse(String text) => [
        for (final raw in text.split('\n'))
          if (raw.trim().isNotEmpty)
            if (raw.indexOf('：') case final cut when cut > 0 && cut <= 16)
              (
                title: raw.substring(0, cut).trim(),
                line: raw.substring(cut + 1).trim()
              )
            else
              (title: '', line: raw.trim()),
      ];

  @override
  Widget build(BuildContext context) => SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, v) in parse(text).indexed)
              VoiceLine(v, key: ValueKey('voice-$i'), first: i == 0),
          ],
        ),
      );
}

/// One voice line: its title (`交谈1`) in the interface face over the line;
/// a hairline above it unless it is the [first].
class VoiceLine extends ConsumerWidget {
  const VoiceLine(this.voice, {super.key, this.first = false});

  final ({String title, String line}) voice;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final nickname = ref.watch(nicknameProvider);
    return Container(
      padding: EdgeInsets.only(top: first ? 2 : 11, bottom: 11),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: theme.divider)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (voice.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                voice.title,
                style: theme.ui(13, weight: 700, color: theme.textSecondary),
              ),
            ),
          Text(
            cleanRichText(withPlaceholders(voice.line, nickname)),
            style: readingStyle(theme, size: 15.5),
          ),
        ],
      ),
    );
  }
}
