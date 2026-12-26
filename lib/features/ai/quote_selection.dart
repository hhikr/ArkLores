import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/l10n/l10n.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';

/// Inclusive positions in the source, independent of lazy-list item numbers.
/// This widget may enclose a sliver or a complete scroll view.
class QuoteSelection extends ConsumerStatefulWidget {
  const QuoteSelection({
    super.key,
    required this.count,
    required this.textAt,
    required this.onSave,
    required this.child,
    this.onPinToBoard,
    this.controller,
    this.single = false,
  });

  final int count;
  final String Function(int index) textAt;
  final Future<bool> Function(int start, int end, bool annotate) onSave;
  final Future<void> Function(int start, int end)? onPinToBoard;
  final Widget child;
  final ScrollController? controller;
  final bool single;

  static QuoteSelectionState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()!.owner;

  /// Clears any active quote selection on [context]'s route, returning true if
  /// one was active.
  static bool dismissFor(BuildContext context) {
    final route = ModalRoute.of(context);
    final owner =
        route == null ? null : QuoteSelectionState._activeByRoute[route];
    if (owner == null || !owner.active) return false;
    owner.clear();
    return true;
  }

  @override
  ConsumerState<QuoteSelection> createState() => QuoteSelectionState();
}

class _Scope extends InheritedWidget {
  const _Scope(this.owner, this.range, {required super.child});
  final QuoteSelectionState owner;
  final (int, int)? range;

  @override
  bool updateShouldNotify(_Scope oldWidget) =>
      range != oldWidget.range || owner != oldWidget.owner;
}

class QuoteSelectionState extends ConsumerState<QuoteSelection> {
  // Only mounted rows are measured. Drag recognition stays in the overlay
  // when scrolling recycles the row on which the gesture started.
  // A profile may mount many independent sections in the same route.
  static final _activeByRoute = Expando<QuoteSelectionState>();
  ModalRoute<dynamic>? _route;
  final _rows = <_QuoteRowState>{};
  (int, int)? _range;
  bool get active => _range != null;
  OverlayEntry? _overlay;
  ScrollPosition? _position;
  Timer? _timer;
  bool? _dragStart;
  double _finger = 0;
  bool _editing = false;

  void select(int index, BuildContext row) {
    final route = ModalRoute.of(context);
    if (route != null) {
      final owner = _activeByRoute[route];
      if (owner != null && owner != this) return;
      _route = route;
      _activeByRoute[route] = this;
    }
    HapticFeedback.mediumImpact();
    _position?.removeListener(_refresh);
    _position =
        widget.controller?.position ?? Scrollable.maybeOf(row)?.position;
    _position?.addListener(_refresh);
    _set(index, index);
    if (_overlay == null) {
      _overlay = OverlayEntry(builder: _controls);
      Overlay.of(context).insert(_overlay!);
    }
  }

  void _set(int start, int end) {
    if (_range == (start, end)) return;
    setState(() => _range = (start, end));
    _overlay?.markNeedsBuild();
  }

  void _refresh() {
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _overlay?.markNeedsBuild());
  }

  void _remove() {
    final route = _route;
    if (route != null) _activeByRoute[route] = null;
    _route = null;
    _position?.removeListener(_refresh);
    _position = null;
    _timer?.cancel();
    _dragStart = null;
    _overlay
      ?..remove()
      ..dispose();
    _overlay = null;
  }

  void clear() {
    if (!active) return;
    _remove();
    setState(() => _range = null);
  }

  @override
  void dispose() {
    _remove();
    super.dispose();
  }

  @override
  void didUpdateWidget(QuoteSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (active && _range!.$2 >= widget.count) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) clear();
      });
    }
  }

  void _tap(int index, VoidCallback? normal) {
    if (!active) {
      normal?.call();
      return;
    }
    final (a, b) = _range!;
    if (a <= index && index <= b) return;
    if (widget.single) return;
    _set(math.min(a, index), math.max(b, index));
  }

  Future<void> _save(bool note) async {
    if (_editing) return;
    final (a, b) = _range!;
    _editing = true;
    _overlay?.markNeedsBuild();
    var saved = false;
    try {
      saved = await widget.onSave(a, b, note);
    } finally {
      _editing = false;
      if (saved && mounted) {
        clear();
      } else {
        _overlay?.markNeedsBuild();
      }
    }
  }

  Future<void> _pinToBoard() async {
    final pin = widget.onPinToBoard;
    if (_editing || pin == null || _range == null) return;
    final (a, b) = _range!;
    _editing = true;
    _overlay?.markNeedsBuild();
    try {
      await pin(a, b);
    } finally {
      _editing = false;
      if (mounted) clear();
    }
  }

  void _copy() {
    final (a, b) = _range!;
    final text = [for (var i = a; i <= b; i++) widget.textAt(i)].join('\n');
    Clipboard.setData(ClipboardData(text: text));
    showToast(context, context.t.bookmarkCopied);
  }

  Rect? _rect(RenderObject? box) {
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Rect get _viewport {
    final media = MediaQuery.of(context);
    final safe = media.padding.deflateRect(Offset.zero & media.size);
    final box = _position?.context.notificationContext?.findRenderObject();
    return safe.intersect(_rect(box) ?? safe);
  }

  Iterable<(int, Rect)> get _visible sync* {
    final view = _viewport;
    for (final row in _rows) {
      final rect = _rect(row.context.findRenderObject());
      if (rect != null && rect.overlaps(view)) yield (row.widget.index, rect);
    }
  }

  void _move() {
    final start = _dragStart;
    if (start == null) return;
    var distance = double.infinity;
    int? nearest;
    for (final (i, rect) in _visible) {
      final d = (_finger - _finger.clamp(rect.top, rect.bottom)).abs();
      if (d < distance) {
        distance = d;
        nearest = i;
      }
    }
    if (nearest == null) return;
    final (a, b) = _range!;
    start ? _set(math.min(nearest, b), b) : _set(a, math.max(a, nearest));
  }

  void _scrollEdge(Timer timer) {
    final position = _position;
    if (position == null || !position.hasContentDimensions) return;
    final view = _viewport;
    final delta = _finger < view.top + 44
        ? -10
        : _finger > view.bottom - 44
            ? 10
            : 0;
    if (delta == 0) return;
    final next = (position.pixels + delta)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (next == position.pixels) return;
    position.jumpTo(next);
    WidgetsBinding.instance.addPostFrameCallback((_) => _move());
  }

  void _stop() {
    _timer?.cancel();
    _dragStart = null;
    _overlay?.markNeedsBuild();
  }

  Widget _handle(bool start, Rect rect, Color color) {
    final y = start ? rect.top : rect.bottom;
    return Positioned(
      key: ValueKey(start ? 'quote-start' : 'quote-end'),
      left: rect.left,
      top: y - 20,
      width: rect.width,
      height: 40,
      child: TapRegion(
        groupId: this,
        child: GestureDetector(
          // Leave the center of short lines tappable when both handles
          // would otherwise cover their entire height.
          behavior: HitTestBehavior.deferToChild,
          onVerticalDragStart: (details) {
            _dragStart = start;
            _finger = details.globalPosition.dy;
            _timer?.cancel();
            _timer =
                Timer.periodic(const Duration(milliseconds: 16), _scrollEdge);
            _overlay?.markNeedsBuild();
          },
          onVerticalDragUpdate: (details) {
            _finger = details.globalPosition.dy;
            _move();
          },
          onVerticalDragEnd: (_) => _stop(),
          onVerticalDragCancel: _stop,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 12,
                color: Colors.transparent,
                alignment: Alignment.center,
                child: Container(height: 2, color: color),
              ),
              Align(
                alignment: Alignment.center,
                child: Container(
                  color: Colors.transparent,
                  width: 48,
                  height: 20,
                  alignment: Alignment.center,
                  child: Transform.translate(
                    offset: Offset(0, start ? -5 : 5),
                    transformHitTests: false,
                    child: CircleAvatar(
                    radius: 10,
                    backgroundColor: color,
                    child: Icon(
                      start ? Icons.arrow_upward : Icons.arrow_downward,
                      color: ThemeData.estimateBrightnessForColor(color) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                      size: 18,
                    ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext overlayContext) {
    if (!mounted || !active || _editing) return const SizedBox.shrink();
    final theme = ref.read(themeProvider);
    final view = _viewport;
    final (a, b) = _range!;
    final rows = Map.fromEntries(_visible.map((v) => MapEntry(v.$1, v.$2)));
    final first = rows[a];
    final last = rows[b];
    final bottom = view.bottom - 110;
    final above = (first?.top ?? view.top) - 74;
    final below = (last?.bottom ?? view.bottom) + 24;
    final y = below <= bottom
        ? below
        : above >= view.top
            ? above
            : math.max(view.top, bottom);
    return Stack(
      children: [
        if (!widget.single)
          for (final start in [true, false])
            if ((start ? first : last) != null || _dragStart == start)
              _handle(
                start,
                (start ? first : last) ?? view,
                theme.accentPrimary,
              ),
        if (_dragStart == null)
          Positioned(
            top: y,
            left: view.left,
            width: view.width,
            child: Center(
              child: TapRegion(
                groupId: this,
                child: Material(
                  shape: Border.all(color: theme.cardBorder),
                  color: theme.cardSurface,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const ValueKey('line-action-bookmark'),
                        tooltip: context.t.bookmarkAdd,
                        icon: const Icon(Icons.bookmark_add_sharp),
                        color: theme.accentText,
                        onPressed: () => _save(false),
                      ),
                      IconButton(
                        key: const ValueKey('line-action-note'),
                        tooltip: context.t.bookmarkAddNote,
                        icon: const Icon(Icons.edit_note_sharp),
                        color: theme.textPrimary,
                        onPressed: () => _save(true),
                      ),
                      if (widget.onPinToBoard != null)
                        IconButton(
                          key: const ValueKey('line-action-pin-board'),
                          tooltip: context.t.evidencePinToBoard,
                          icon: const Icon(Icons.push_pin_sharp),
                          color: theme.textPrimary,
                          onPressed: _pinToBoard,
                        ),
                      IconButton(
                        key: const ValueKey('line-action-copy'),
                        tooltip: context.t.bookmarkCopyLine,
                        icon: const Icon(Icons.content_copy_sharp),
                        color: theme.textPrimary,
                        onPressed: _copy,
                      ),
                      IconButton(
                        key: const ValueKey('line-action-close'),
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        icon: const Icon(Icons.close_sharp),
                        color: theme.isDark
                            ? AppThemeTokens.closeOnDark
                            : AppThemeTokens.closeOnLight,
                        onPressed: clear,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && active) clear();
        },
        child: _Scope(this, _range, child: widget.child),
      );
}

class QuoteRow extends StatefulWidget {
  const QuoteRow({
    super.key,
    required this.index,
    required this.child,
    this.onTap,
    this.leadingGap = 0,
  });
  final int index;
  final Widget child;
  final VoidCallback? onTap;
  final double leadingGap;

  @override
  State<QuoteRow> createState() => _QuoteRowState();
}

class _QuoteRowState extends State<QuoteRow> {
  QuoteSelectionState? _owner;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _owner?._rows.remove(this);
    _owner = QuoteSelection.of(context);
    _owner!._rows.add(this);
  }

  @override
  void dispose() {
    _owner?._rows.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = _owner!;
    final range = owner._range;
    final index = widget.index;
    final selected = range != null && index >= range.$1 && index <= range.$2;
    return TapRegion(
      groupId: owner,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => owner.select(index, context),
        onTap: owner.active || widget.onTap != null
            ? () => owner._tap(index, widget.onTap)
            : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (selected)
              Positioned.fill(
                top: index == range.$1 ? 0 : -widget.leadingGap,
                child: IgnorePointer(
                  child: ColoredBox(
                    key: ValueKey('story-line-selected-$index'),
                    color: owner.ref
                        .read(themeProvider)
                        .accentPrimary
                        .withValues(alpha: 0.18),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
