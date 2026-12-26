/// Endfield UI v2.0 × ArkLores Evidence Node Cards (LOD 1 & LOD 2) for all 6
/// archetypes plus Straddling Industrial Cluster Nameplates (LOD 0 / collapsed).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/theme/motion.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/portrait_image.dart';
import '../../shared/widgets/press_feedback.dart';
import '../../shared/widgets/story_art_image.dart';
import '../library/reading_text.dart' show readingStyle;
import 'evidence_painters.dart';

/// Renders one Evidence Board node card in LOD 1 (`192×140`) or LOD 2
/// (`242×212`) across all 6 archetypes: `quote`, `character`, `cg`, `timeline`,
/// `hypothesis` (`???`), and `conclusion`.
class EvidenceNodeCard extends ConsumerStatefulWidget {
  const EvidenceNodeCard({
    super.key,
    required this.node,
    required this.lod,
    required this.supportingCount,
    required this.contradictingCount,
    this.selected = false,
    this.hasConflict = false,
    this.dimmed = false,
    this.isLinkSource = false,
    this.isLinkTarget = false,
    this.isDragging = false,
    this.appearProgress = 1.0,
    this.transformProgress,
    this.isRefuteTransform = false,
    this.onTap,
    this.onDoubleTap,
    this.onOpenSource,
    this.onAskAi,
    this.onEdit,
  });

  final EvidenceNode node;
  final int lod;
  final int supportingCount;
  final int contradictingCount;
  final bool selected;
  final bool hasConflict;
  final bool dimmed;
  final bool isLinkSource;
  final bool isLinkTarget;
  final bool isDragging;
  final double appearProgress;
  final double? transformProgress;
  final bool isRefuteTransform;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onOpenSource;
  final VoidCallback? onAskAi;
  final VoidCallback? onEdit;

  @override
  ConsumerState<EvidenceNodeCard> createState() => _EvidenceNodeCardState();
}

class _EvidenceNodeCardState extends ConsumerState<EvidenceNodeCard> {
  DateTime? _lastTapAt;

  void _handleTap() {
    final now = DateTime.now();
    final isDouble = _lastTapAt != null &&
        now.difference(_lastTapAt!).inMilliseconds <= 280;
    if (isDouble && widget.onDoubleTap != null) {
      _lastTapAt = null;
      widget.onDoubleTap!();
      return;
    }
    _lastTapAt = now;
    widget.onTap?.call();
  }

  EvidenceNode get node => widget.node;
  int get lod => widget.lod;
  int get supportingCount => widget.supportingCount;
  int get contradictingCount => widget.contradictingCount;
  bool get selected => widget.selected;
  bool get hasConflict => widget.hasConflict;
  bool get dimmed => widget.dimmed;
  bool get isLinkSource => widget.isLinkSource;
  bool get isLinkTarget => widget.isLinkTarget;
  bool get isDragging => widget.isDragging;
  double get appearProgress => widget.appearProgress;
  double? get transformProgress => widget.transformProgress;
  bool get isRefuteTransform => widget.isRefuteTransform;
  VoidCallback? get onOpenSource => widget.onOpenSource;
  VoidCallback? get onAskAi => widget.onAskAi;
  VoidCallback? get onEdit => widget.onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final size = evidenceCardSizeForLod(lod);
    final isHyp = node.kind == EvidenceNodeKind.hypothesis;
    final isDisputed = node.kind == EvidenceNodeKind.conclusion &&
        node.verdict == EvidenceVerdict.disputed;
    final isRefuted = node.kind == EvidenceNodeKind.conclusion &&
        node.verdict == EvidenceVerdict.refuted;

    final borderColor = (selected || isLinkSource || isDragging)
        ? theme.trace
        : (isLinkTarget
            ? evidenceAccentInk(theme)
            : (node.kind == EvidenceNodeKind.conclusion &&
                    node.verdict == EvidenceVerdict.verified
                ? theme.textPrimary
                : theme.cardBorder));
    final borderWidth = (selected || isLinkSource || isDragging)
        ? 2.2
        : (node.kind == EvidenceNodeKind.conclusion &&
                node.verdict == EvidenceVerdict.verified
            ? 1.6
            : 1.1);

    final body = SizedBox(
      width: size.width,
      height: size.height,
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: CutBorder.br(8)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Card base surface
            ColoredBox(color: theme.cardSurface),

            // Flush interior -45° hatch for hypothesis cards
            if (isHyp)
              const Positioned.fill(
                child: Hatch(alpha: 0.13),
              ),

            // Archetype content with cut-clearance padding (bottom-right >= 10px)
            _buildArchetypeBody(context, theme),

            // Double hairline frame for disputed conclusions
            if (isDisputed)
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.textPrimary.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Diagonal 2px strike path for refuted conclusions or active refute transform
            if (isRefuted || (isRefuteTransform && (transformProgress ?? 0) > 0))
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RefuteStrikePainter(
                      color: theme.trace,
                      progress: isRefuted ? 1.0 : (transformProgress ?? 0.0),
                    ),
                  ),
                ),
              ),

            // Vertical shutter scan bar during ReplacementTransform reveal
            if (!isRefuteTransform &&
                transformProgress != null &&
                transformProgress! > 0 &&
                transformProgress! < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ShutterWipePainter(
                      color: theme.accentPrimary,
                      traceColor: theme.trace,
                      progress: transformProgress!,
                    ),
                  ),
                ),
              ),

            // Outer frame (dashed for hypothesis / unverified, crisp CutBorder otherwise)
            Positioned.fill(
              child: IgnorePointer(
                child: isHyp
                    ? CustomPaint(
                        painter: _DashedCutBorderPainter(
                          color: borderColor,
                          strokeWidth: selected ? 2.2 : 1.5,
                          cut: 8,
                        ),
                      )
                    : DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: CutBorder.br(
                            8,
                            side: BorderSide(
                              color: borderColor,
                              width: borderWidth,
                            ),
                          ),
                        ),
                      ),
              ),
            ),

            // Selected / Link-Source top-left active accent tag (yellow = fill on light)
            if (selected || isLinkSource)
              Positioned(
                left: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  color: theme.accentPrimary,
                  child: Text(
                    isLinkSource ? '起点' : '已选',
                    style: theme.field(
                      size: 12,
                      weight: 700,
                      color: theme.onAccent,
                    ),
                  ),
                ),
              ),

            // Conflict warning flag (accentPrimary + onAccent, never red!)
            if (hasConflict)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  color: theme.accentPrimary,
                  child: Text(
                    '冲突',
                    style: theme.field(
                      size: 12,
                      weight: 700,
                      color: theme.onAccent,
                    ),
                  ),
                ),
              ),

            // Two-Tap Link Mode target port cue
            if (isLinkTarget)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: ShapeDecoration(
                    color: theme.accentPrimary,
                    shape: CutBorder.br(
                      5,
                      side: BorderSide(color: theme.trace, width: 1.2),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.add_sharp,
                    size: 16,
                    color: theme.onAccent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    Widget interactive = PressBuilder(
      builder: (_, pressed) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: Stack(
          children: [
            body,
            if (pressed)
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipPath(
                    clipper: const ShapeBorderClipper(shape: CutBorder.br(8)),
                    child: ColoredBox(
                      color: theme.textPrimary.withValues(alpha: 0.06),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (appearProgress < 0.999) {
      interactive = Opacity(
        opacity: appearProgress.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.90 + 0.10 * appearProgress.clamp(0.0, 1.0),
          child: interactive,
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: '${evidenceNodeKindLabel(node.kind)} ${node.title}',
      child: AnimatedOpacity(
        opacity: dimmed ? 0.22 : 1.0,
        duration: Motion.of(context, Motion.row),
        curve: kEndfieldDecel,
        child: interactive,
      ),
    );
  }

  Widget _buildArchetypeBody(BuildContext context, AppThemeTokens theme) {
    switch (node.kind) {
      case EvidenceNodeKind.quote:
        return _buildQuoteCard(theme);
      case EvidenceNodeKind.character:
        return _buildCharacterCard(theme);
      case EvidenceNodeKind.cg:
        return _buildCgCard(theme);
      case EvidenceNodeKind.timeline:
        return _buildTimelineCard(theme);
      case EvidenceNodeKind.hypothesis:
        return _buildHypothesisCard(theme);
      case EvidenceNodeKind.conclusion:
        return _buildConclusionCard(theme);
    }
  }

  Widget _buildQuoteCard(AppThemeTokens theme) {
    final tagText = node.lineRangeLabel.isNotEmpty
        ? '${_shortRefCode(node.ref)} · ${node.lineRangeLabel}'
        : (node.subtitle.trim().isNotEmpty
            ? node.subtitle.trim()
            : '原文证据');
    final quoteBody = node.snippet.trim().isNotEmpty
        ? node.snippet.trim()
        : (node.body.trim().isNotEmpty ? node.body.trim() : node.title);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(child: IndexTag(tagText, quiet: !node.hasSource)),
              if (node.hasYear) ...[
                const SizedBox(width: 6),
                Text(
                  _yearTag(node),
                  style: theme.field(size: 12, color: evidenceAccentInk(theme)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 3,
                  color: node.hasSource ? theme.trace : theme.cardBorder,
                ),
                const SizedBox(width: 7),
                if (node.portraitId.trim().isNotEmpty) ...[
                  SizedBox(
                    width: lod >= 2 ? 40 : 32,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: theme.divider),
                      ),
                      child: PortraitImage(
                        sprite: node.portraitId.trim(),
                        semanticLabel: node.speaker,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (node.speaker.trim().isNotEmpty)
                        Text(
                          node.speaker.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.heading(12),
                        ),
                      Expanded(
                        child: Text(
                          quoteBody,
                          maxLines: lod >= 2 ? 6 : 3,
                          overflow: TextOverflow.ellipsis,
                          style: lod >= 2
                              ? readingStyle(theme, size: 12.5)
                                  .copyWith(height: 1.4)
                              : theme.text(12, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (lod >= 2)
            _buildLod2ActionRow(theme)
          else
            Text(
              node.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.field(size: 12, color: theme.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _buildCharacterCard(AppThemeTokens theme) {
    final plateBg = evidenceNameplateBg(theme);
    final plateFg = evidenceNameplateFg(theme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (node.portraitId.trim().isNotEmpty)
                PortraitImage(
                  sprite: node.portraitId.trim(),
                  semanticLabel: node.title,
                )
              else
                Hatch(
                  alpha: 0.16,
                  child: Center(
                    child: Icon(
                      Icons.person_sharp,
                      size: lod >= 2 ? 42 : 34,
                      color: theme.textSecondary,
                    ),
                  ),
                ),
              Positioned(
                left: 8,
                top: 6,
                child: IndexTag(
                  node.subtitle.trim().isEmpty ? 'CHARACTER' : node.subtitle,
                  quiet: true,
                ),
              ),
            ],
          ),
        ),
        Container(
          color: plateBg,
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                node.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.heading(14, color: plateFg),
              ),
              if (lod >= 2 && node.body.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  node.body.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.text(
                    12,
                    color: plateFg.withValues(alpha: 0.8),
                    height: 1.3,
                  ),
                ),
              ],
              if (lod >= 2) ...[
                const SizedBox(height: 4),
                _buildLod2ActionRow(theme, onDark: true),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCgCard(AppThemeTokens theme) {
    final plateBg = evidenceNameplateBg(theme);
    final plateFg = evidenceNameplateFg(theme);
    final category =
        node.artCategory.trim().isEmpty ? 'illustration' : node.artCategory.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (node.artId.trim().isNotEmpty)
                StoryArtImage(
                  imageId: node.artId.trim(),
                  kind: category,
                  fit: BoxFit.cover,
                )
              else
                Hatch(
                  alpha: 0.16,
                  child: Center(
                    child: Icon(
                      Icons.image_sharp,
                      size: 32,
                      color: theme.textSecondary,
                    ),
                  ),
                ),
              Positioned(
                left: 8,
                top: 6,
                child: IndexTag(
                  category == 'background' ? 'SCENE' : 'CG',
                ),
              ),
            ],
          ),
        ),
        Container(
          color: plateBg,
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                node.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.heading(13, color: plateFg),
              ),
              if (lod >= 2) ...[
                const SizedBox(height: 4),
                _buildLod2ActionRow(theme, onDark: true),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineCard(AppThemeTokens theme) {
    final yearText = node.hasYear ? _yearTag(node) : '年代待定';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (node.isParallel)
          SizedBox(
            width: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: theme.divider)),
              ),
              child: const Hatch(alpha: 0.30),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      color: theme.tagBackground,
                      child: Text(
                        yearText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.field(
                          size: 12,
                          weight: 700,
                          color: theme.tagForeground,
                        ),
                      ),
                    ),
                    if (node.isParallel)
                      const IndexTag('平行世界', current: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  node.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.heading(13.5),
                ),
                if (node.body.trim().isNotEmpty || node.snippet.trim().isNotEmpty)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        node.body.trim().isNotEmpty
                            ? node.body.trim()
                            : node.snippet.trim(),
                        maxLines: lod >= 2 ? 5 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.text(
                          12,
                          color: theme.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (lod >= 2) _buildLod2ActionRow(theme),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHypothesisCard(AppThemeTokens theme) {
    final needed = node.requiredClues > 0 ? node.requiredClues : 2;
    final filled = supportingCount.clamp(0, needed);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IndexTag('假说', quiet: true),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '待补证 $supportingCount/$needed',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: theme.field(
                    size: 12,
                    weight: 700,
                    color: evidenceAccentInk(theme),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '???',
                  style: theme.heading(22, color: theme.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  node.title,
                  maxLines: lod >= 2 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.heading(13),
                ),
                if (lod >= 2 && node.body.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    node.body.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.text(
                      12,
                      color: theme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Real Evidence Slots segmented progress bar
          Row(
            children: [
              for (var i = 0; i < needed.clamp(1, 6); i++)
                Expanded(
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(
                      right: i == needed.clamp(1, 6) - 1 ? 0 : 3,
                    ),
                    color: i < filled ? theme.accentPrimary : theme.divider,
                  ),
                ),
            ],
          ),
          if (lod >= 2) ...[
            const SizedBox(height: 6),
            _buildLod2ActionRow(theme),
          ],
        ],
      ),
    );
  }

  Widget _buildConclusionCard(AppThemeTokens theme) {
    final stampLabel = evidenceVerdictLabel(node.verdict);
    final isRefuted = node.verdict == EvidenceVerdict.refuted;
    final isDisputed = node.verdict == EvidenceVerdict.disputed;
    final stampBg = (isRefuted || isDisputed)
        ? theme.accentPrimary
        : theme.tagBackground;
    final stampFg = (isRefuted || isDisputed)
        ? theme.onAccent
        : theme.tagForeground;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                color: stampBg,
                child: Text(
                  stampLabel,
                  style: theme.field(size: 12, weight: 700, color: stampFg),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.subtitle.trim().isEmpty ? 'CONCLUSION' : node.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.label(size: 12, color: theme.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            node.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.heading(14),
          ),
          if (node.body.trim().isNotEmpty)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  node.body.trim(),
                  maxLines: lod >= 2 ? 5 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.text(
                    12,
                    color: theme.textSecondary,
                    height: 1.35,
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(height: 4),
          // Real Evidence Ledger footer
          Container(
            padding: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: theme.divider)),
            ),
            child: Row(
              children: [
                Text(
                  '$supportingCount 佐证',
                  style: theme.field(
                    size: 12,
                    weight: 700,
                    color: theme.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$contradictingCount 冲突',
                  style: theme.field(
                    size: 12,
                    weight: contradictingCount > 0 ? 700 : 500,
                    color: contradictingCount > 0
                        ? evidenceAccentInk(theme)
                        : theme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (lod >= 2) ...[
            const SizedBox(height: 4),
            _buildLod2ActionRow(theme),
          ],
        ],
      ),
    );
  }

  Widget _buildLod2ActionRow(AppThemeTokens theme, {bool onDark = false}) {
    final fg = onDark ? evidenceNameplateFg(theme) : theme.textPrimary;
    final bg = onDark
        ? const Color(0xFFFFFFFF).withValues(alpha: 0.12)
        : theme.surfaceElevated;
    Widget chip(String label, VoidCallback? callback) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: callback,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: ShapeDecoration(
              color: bg,
              shape: const CutBorder.br(4),
            ),
            child: Text(
              label,
              style: theme.ui(12, weight: 700, color: fg),
            ),
          ),
        );

    return Row(
      children: [
        if (node.hasSource && onOpenSource != null) ...[
          chip('回原文', onOpenSource),
          const SizedBox(width: 4),
        ],
        if (onAskAi != null) ...[
          chip('问 AI', onAskAi),
          const SizedBox(width: 4),
        ],
        if (onEdit != null) chip('编辑', onEdit),
      ],
    );
  }

  String _shortRefCode(String ref) {
    final clean = ref.trim();
    if (clean.isEmpty) return '摘录';
    final seg = clean.split('/').last;
    return seg.length > 14 ? seg.substring(0, 14) : seg;
  }

  String _yearTag(EvidenceNode n) {
    if (n.yearFrom != null && n.yearTo != null && n.yearFrom != n.yearTo) {
      return '${n.yearFrom}–${n.yearTo}';
    }
    return '${n.yearFrom ?? n.yearTo} 年';
  }
}

/// High-contrast `concreteStudio` straddling industrial nameplate for hex
/// clusters (rendered in LOD 0 macro view, collapsed state, and expanded headers).
class EvidenceClusterNameplateCard extends ConsumerWidget {
  const EvidenceClusterNameplateCard({
    super.key,
    required this.cluster,
    required this.nodeCount,
    required this.conflictCount,
    this.compact = false,
    this.isUpdated = false,
    this.onTap,
    this.onToggleCollapse,
    this.onLongPress,
  });

  final EvidenceCluster cluster;
  final int nodeCount;
  final int conflictCount;
  final bool compact;
  final bool isUpdated;
  final VoidCallback? onTap;
  final VoidCallback? onToggleCollapse;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final bg = evidenceNameplateBg(theme);
    final fg = evidenceNameplateFg(theme);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(
          minWidth: compact ? 156 : 196,
          maxWidth: compact ? 240 : 284,
        ),
        decoration: ShapeDecoration(
          color: bg,
          shape: CutBorder.br(
            8,
            side: BorderSide(
              color: theme.isDark ? theme.trace : theme.textPrimary,
              width: 1.4,
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          10,
          compact ? 6 : 8,
          12,
          compact ? 6 : 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 3,
              height: compact ? 26 : 32,
              color: theme.accentPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (cluster.subtitle.trim().isNotEmpty)
                    Text(
                      cluster.subtitle.trim().toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 12,
                        weight: 700,
                        width: 125,
                        color: fg.withValues(alpha: 0.7),
                        height: 1.1,
                      ),
                    ),
                  Text(
                    cluster.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.heading(compact ? 14 : 15, color: fg),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Real tabular node count + optional conflict / updated badge
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$nodeCount',
                  style: sairaStyle(
                    size: 14,
                    weight: 800,
                    width: 112,
                    tabular: true,
                    color: fg,
                    height: 1.0,
                  ),
                ),
                if (conflictCount > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    color: theme.accentPrimary,
                    child: Text(
                      '!$conflictCount',
                      style: theme.field(
                        size: 12,
                        weight: 800,
                        color: theme.onAccent,
                      ),
                    ),
                  )
                else if (isUpdated)
                  Text(
                    '*UPDATED',
                    style: sairaStyle(
                      size: 12,
                      weight: 700,
                      width: 112,
                      color: theme.accentPrimary,
                      height: 1.0,
                    ),
                  ),
              ],
            ),
            if (onToggleCollapse != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggleCollapse,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    cluster.isCollapsed
                        ? Icons.unfold_more_sharp
                        : Icons.unfold_less_sharp,
                    size: 18,
                    color: fg,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashedCutBorderPainter extends CustomPainter {
  const _DashedCutBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.cut,
  });

  final Color color;
  final double strokeWidth;
  final double cut;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth * 0.5;
    final path = Path()
      ..moveTo(inset, inset)
      ..lineTo(size.width - inset, inset)
      ..lineTo(size.width - inset, size.height - cut - inset)
      ..lineTo(size.width - cut - inset, size.height - inset)
      ..lineTo(inset, size.height - inset)
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = (d + 6.5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += 10.5;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCutBorderPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth || old.cut != cut;
}

class _RefuteStrikePainter extends CustomPainter {
  const _RefuteStrikePainter({
    required this.color,
    required this.progress,
  });

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    if (t <= 0) return;
    final start = Offset(10, size.height - 14);
    final end = Offset(size.width - 14, 10);
    final cur = Offset.lerp(start, end, t)!;
    canvas.drawLine(
      start,
      cur,
      Paint()
        ..color = color
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(_RefuteStrikePainter old) =>
      old.color != color || old.progress != progress;
}

class _ShutterWipePainter extends CustomPainter {
  const _ShutterWipePainter({
    required this.color,
    required this.traceColor,
    required this.progress,
  });

  final Color color;
  final Color traceColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * progress.clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(0, y, size.width, size.height - y),
      Paint()..color = color.withValues(alpha: 0.22),
    );
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = traceColor
        ..strokeWidth = 2.4,
    );
  }

  @override
  bool shouldRepaint(_ShutterWipePainter old) =>
      old.progress != progress || old.color != color;
}

/// Shared Chinese display label for each [EvidenceNodeKind].
String evidenceNodeKindLabel(EvidenceNodeKind kind) => switch (kind) {
      EvidenceNodeKind.quote => '引文',
      EvidenceNodeKind.character => '人物',
      EvidenceNodeKind.cg => 'CG/场景',
      EvidenceNodeKind.timeline => '年表',
      EvidenceNodeKind.hypothesis => '假说 ???',
      EvidenceNodeKind.conclusion => '结论',
    };

/// Shared Chinese display label for each [EvidenceVerdict].
String evidenceVerdictLabel(EvidenceVerdict verdict) => switch (verdict) {
      EvidenceVerdict.unverified => '待证实',
      EvidenceVerdict.verified => '成立',
      EvidenceVerdict.disputed => '存疑',
      EvidenceVerdict.refuted => '已证伪',
    };

/// Shared Chinese display label for each [EvidenceEdgeKind].
String evidenceEdgeKindLabel(EvidenceEdgeKind kind) => switch (kind) {
      EvidenceEdgeKind.supports => '佐证',
      EvidenceEdgeKind.timeline => '时序',
      EvidenceEdgeKind.contradicts => '矛盾',
      EvidenceEdgeKind.identity => '同一人',
      EvidenceEdgeKind.hypothesis => '待证',
    };
