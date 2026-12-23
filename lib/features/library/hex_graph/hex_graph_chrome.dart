import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/motion.dart';
import '../../../shared/widgets/ef_widgets.dart';
import '../../../shared/widgets/press_feedback.dart';
import 'hex_graph_viewport.dart';

Widget graphTransition(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: animation.drive(Tween(begin: 0.92, end: 1.0)),
      child: child,
    ),
  );
}

/// Minimal four-corner HUD overlay for landscape hex graph pages.
///
/// Slides out along screen edges when [hidden] is true (`Motion.row`,
/// `Motion.mech` out / `Motion.snap` in) so tapping blank canvas maximizes
/// the graph area. Every interactive button owns at least a `48×48` hit area
/// and an accessibility `tooltip`.
class CornerHudOverlay extends StatelessWidget {
  const CornerHudOverlay({
    super.key,
    required this.bottomLeftTitle,
    required this.bottomLeftSub,
    this.statusOnRight = false,
    required this.showHomeActive,
    required this.onBack,
    required this.onHome,
    required this.onSearch,
    required this.onToggleOrientation,
    this.camera,
    this.topCenterPill,
    this.hidden = false,
    this.hideRightControls = false,
    this.onBottomLeftTap,
    this.scopeBanner,
    this.bottomCenterChild,
  });

  final String bottomLeftTitle;
  final String bottomLeftSub;
  final bool statusOnRight;
  final bool showHomeActive;
  final HexGraphCameraController? camera;
  final String? topCenterPill;
  final bool hidden;
  final bool hideRightControls;
  final VoidCallback onBack;
  final VoidCallback onHome;
  final VoidCallback onSearch;
  final VoidCallback onToggleOrientation;
  final VoidCallback? onBottomLeftTap;
  final Widget? scopeBanner;
  final Widget? bottomCenterChild;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final dur = Motion.of(context, Motion.row);
    final curve = hidden ? Motion.mech : Motion.snap;

    return Stack(
      children: [
        // Top-left: [< | ⌂ Title] + optional scoped filter chip
        Positioned(
          left: pad.left + 12,
          top: pad.top + 8,
          child: IgnorePointer(
            ignoring: hidden,
            child: AnimatedSlide(
              offset: hidden ? const Offset(0, -1.6) : Offset.zero,
              duration: dur,
              curve: curve,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HudTouchPlate(
                    tooltip: '返回',
                    onTap: onBack,
                    child: Container(
                      height: 36,
                      width: 48,
                      color: const Color(0xFF181A1E).withValues(alpha: 0.90),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_left_sharp,
                        color: Color(0xFFFFFFFF),
                        size: 22,
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    color: const Color(0xFFFFFFFF).withValues(alpha: 0.18),
                  ),
                  _HudTouchPlate(
                    tooltip: '回到总览',
                    onTap: onHome,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      color: showHomeActive
                          ? const Color(0xFF2B3038).withValues(alpha: 0.92)
                          : const Color(0xFF181A1E).withValues(alpha: 0.86),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.home_sharp,
                            color: Color(0xFFFFFFFF),
                            size: 17,
                          ),
                          if (topCenterPill != null) ...[
                            const SizedBox(width: 7),
                            Text(
                              topCenterPill!,
                              style: sairaStyle(
                                size: 12.5,
                                weight: 700,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (scopeBanner != null) ...[
                    const SizedBox(width: 8),
                    scopeBanner!,
                  ],
                ],
              ),
            ),
          ),
        ),

        // Bottom-left compact action/status plate
        Positioned(
          left: statusOnRight ? null : pad.left + 12,
          right: statusOnRight ? pad.right + 12 : null,
          bottom: pad.bottom + 8,
          child: IgnorePointer(
            ignoring: hidden,
            child: AnimatedSlide(
              offset: hidden ? const Offset(0, 1.8) : Offset.zero,
              duration: dur,
              curve: curve,
              child: _HudTouchPlate(
                tooltip: bottomLeftTitle,
                onTap: onBottomLeftTap,
                child: Container(
                  color: const Color(0xFF141518).withValues(alpha: 0.92),
                  padding: const EdgeInsets.fromLTRB(9, 6, 12, 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 3,
                        height: 24,
                        color: const Color(0xFF0BA0D0),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            bottomLeftTitle,
                            style: sairaStyle(
                              size: 13.5,
                              weight: 800,
                              color: const Color(0xFFFFFFFF),
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            bottomLeftSub,
                            style: sairaStyle(
                              size: 12,
                              weight: 500,
                              color: const Color(0xFF0BA0D0),
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Optional bottom-center scrubber bar
        if (bottomCenterChild != null)
          Positioned(
            left: pad.left + 236,
            right: pad.right + 14,
            bottom: pad.bottom + 10,
            child: IgnorePointer(
              ignoring: hidden,
              child: AnimatedSlide(
                offset: hidden ? const Offset(0, 2.0) : Offset.zero,
                duration: dur,
                curve: curve,
                child: bottomCenterChild!,
              ),
            ),
          ),

        // Top-right: [Search | Rotate]
        if (!hideRightControls)
          Positioned(
            right: pad.right + 12,
            top: pad.top + 8,
            child: IgnorePointer(
              ignoring: hidden,
              child: AnimatedSlide(
                offset: hidden ? const Offset(0, -1.6) : Offset.zero,
                duration: dur,
                curve: curve,
                child: _GraphTools(
                  camera: camera,
                  hidden: hidden,
                  onSearch: onSearch,
                  onToggleOrientation: onToggleOrientation,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _GraphTools extends StatefulWidget {
  const _GraphTools({
    required this.camera,
    required this.hidden,
    required this.onSearch,
    required this.onToggleOrientation,
  });

  final HexGraphCameraController? camera;
  final bool hidden;
  final VoidCallback onSearch;
  final VoidCallback onToggleOrientation;

  @override
  State<_GraphTools> createState() => _GraphToolsState();
}

class _GraphToolsState extends State<_GraphTools> {
  bool _expanded = false;

  @override
  void didUpdateWidget(_GraphTools oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hidden || widget.camera != oldWidget.camera) _expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final camera = widget.camera;
    final viewport = MediaQuery.sizeOf(context);
    final available =
        viewport.width - MediaQuery.paddingOf(context).horizontal - 24;
    final showZoom = camera != null && available > 420;
    return TapRegion(
      onTapOutside: _expanded ? (_) => setState(() => _expanded = false) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showZoom)
                Tooltip(
                  message: _expanded ? '收起缩放条' : '调节缩放',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: SizedBox(
                      width: 88,
                      height: 48,
                      child: Center(
                        child: AnimatedBuilder(
                          animation: camera,
                          builder: (_, __) => Container(
                            width: 80,
                            padding: const EdgeInsets.all(8),
                            color: const Color(0xE6181A1E),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(camera.scale * 100).round()}%',
                                  style: sairaStyle(
                                      size: 12,
                                      weight: 700,
                                      color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: 3,
                                  color: Colors.white24,
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    heightFactor: 1,
                                    widthFactor:
                                        ((camera.scale - minGraphScale) /
                                                (maxGraphScale - minGraphScale))
                                            .clamp(0.0, 1.0),
                                    child: const ColoredBox(
                                      color: Color(0xFF30C8EF),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              _MiniHudIconButton(
                icon: Icons.search_sharp,
                tooltip: '搜索节点',
                onTap: widget.onSearch,
              ),
              const SizedBox(width: 4),
              _MiniHudIconButton(
                icon: Icons.screen_rotation_sharp,
                tooltip: '切换竖屏列表',
                onTap: widget.onToggleOrientation,
              ),
            ],
          ),
          AnimatedSize(
            alignment: Alignment.topRight,
            duration: Motion.of(context, Motion.row),
            curve: Motion.ease,
            child: !showZoom || !_expanded
                ? const SizedBox.shrink()
                : Container(
                    width: math.min(216.0, available),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xF2181A1E), Color(0xF2181A1E), Colors.transparent],
                        stops: [0.15, 0.15, 0.85, 0.85],
                      ),
                    ),
                    child: AnimatedBuilder(
                      animation: camera,
                      builder: (_, __) => AppSlider(
                        key: const ValueKey('graph-zoom-slider'),
                        compact: true,
                        min: minGraphScale,
                        max: maxGraphScale,
                        value: camera.scale,
                        semanticLabel: '图谱缩放',
                        semanticValue: '${(camera.scale * 100).round()}%',
                        onChanged: (scale) => camera.jumpTo(
                          camera.screenToWorld(viewport.center(Offset.zero)),
                          viewport,
                          scale: scale,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HudTouchPlate extends StatelessWidget {
  const _HudTouchPlate({
    required this.tooltip,
    required this.child,
    this.onTap,
  });

  final String tooltip;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return Tooltip(
      message: tooltip,
      child: PressBuilder(
        builder: (_, pressed) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: withHaptic(onTap),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: Stack(
                children: [
                  child,
                  if (pressed)
                    Positioned.fill(
                      child: ColoredBox(
                        color: const Color(0xFFFFFFFF).withValues(alpha: 0.12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniHudIconButton extends StatelessWidget {
  const _MiniHudIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressBuilder(
        builder: (_, pressed) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: withHaptic(onTap),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                color: pressed
                    ? const Color(0xFF2D333D)
                    : const Color(0xFF181A1E).withValues(alpha: 0.88),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: const Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Right-side ~40% slide-in inspector drawer (`280ms snap` in / `240ms mech` out)
/// with a `2px` accent trace border on its left edge.
class RightInspectorDrawerShell extends StatelessWidget {
  const RightInspectorDrawerShell({
    super.key,
    required this.open,
    required this.child,
    this.traceColor = const Color(0xFF0BA0D0),
  });

  final bool open;
  final Widget child;
  final Color traceColor;

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final rightInset = MediaQuery.paddingOf(context).right;
    final minW = math.min(310.0, screenW * 0.85);
    final drawerWidth =
        (screenW * 0.42).clamp(minW, 368.0).toDouble() + rightInset;
    final dur = Motion.of(context, open ? Motion.wipe : Motion.shutterOut);

    return Align(
      alignment: Alignment.centerRight,
      child: IgnorePointer(
        ignoring: !open,
        child: AnimatedSlide(
          offset: open ? Offset.zero : const Offset(1.05, 0),
          duration: dur,
          curve: open ? Motion.snap : Motion.mech,
          child: Container(
            width: drawerWidth,
            height: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF16181C).withValues(alpha: 0.96),
              border: Border(left: BorderSide(color: traceColor, width: 2)),
            ),
            padding: EdgeInsets.only(right: rightInset),
            child: open ? child : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Search item rendered in [GraphSearchOverlay].
class GraphSearchResult {
  const GraphSearchResult({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String title;
  final String subtitle;
}

/// Compact landscape search bar + left-aligned hit list overlay.
class GraphSearchOverlay extends StatefulWidget {
  const GraphSearchOverlay({
    super.key,
    required this.hint,
    required this.onQuery,
    required this.onSelect,
    required this.onClose,
  });

  final String hint;
  final List<GraphSearchResult> Function(String query) onQuery;
  final ValueChanged<GraphSearchResult> onSelect;
  final VoidCallback onClose;

  @override
  State<GraphSearchOverlay> createState() => _GraphSearchOverlayState();
}

class _GraphSearchOverlayState extends State<GraphSearchOverlay> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final hits = _query.trim().isEmpty
        ? const <GraphSearchResult>[]
        : widget.onQuery(_query.trim());

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onClose,
            child: ColoredBox(
              color: const Color(0xFF000000).withValues(alpha: 0.35),
            ),
          ),
        ),
        Positioned(
          left: pad.left + 16,
          top: pad.top + 10,
          width: math.min(420.0, MediaQuery.sizeOf(context).width - 32),
          child: Material(
            color: const Color(0xFF16181C),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF0BA0D0), width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.search_sharp,
                        size: 18,
                        color: Color(0xFF9CA3AF),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          autofocus: true,
                          style: sairaStyle(
                            size: 14,
                            color: const Color(0xFFFFFFFF),
                          ),
                          decoration: InputDecoration(
                            hintText: widget.hint,
                            hintStyle: sairaStyle(
                              size: 13,
                              color: const Color(0xFF9CA3AF),
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      Tooltip(
                        message: '关闭搜索',
                        child: PressBuilder(
                          builder: (_, __) => GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: withHaptic(widget.onClose),
                            child: const SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.close_sharp,
                                size: 18,
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_query.trim().isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.56,
                      ),
                      child: hits.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                '没有匹配的节点',
                                style: sairaStyle(
                                  size: 13,
                                  color: const Color(0xFF9CA3AF),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: math.min(hits.length, 30),
                              separatorBuilder: (_, __) => Container(
                                height: 1,
                                color: const Color(0xFF2A2F38),
                              ),
                              itemBuilder: (_, i) {
                                final item = hits[i];
                                return PressBuilder(
                                  builder: (_, pressed) => GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap:
                                        withHaptic(() => widget.onSelect(item)),
                                    child: Container(
                                      color: pressed
                                          ? const Color(0xFF262B34)
                                          : Colors.transparent,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: sairaStyle(
                                              size: 13.5,
                                              weight: 700,
                                              color: const Color(0xFFFFFFFF),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: sairaStyle(
                                              size: 12,
                                              color: const Color(0xFF9CA3AF),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
