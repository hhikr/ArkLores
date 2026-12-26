/// Expandable bottom Step Filmstrip for the Evidence Board Manim Playback
/// Engine: switch Auto-Flow strategies (`topo` / `timeline` / `created`),
/// jump to any step, reorder steps, add/edit/delete custom steps, and reset to
/// auto-flow choreography.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/evidence_board/evidence_board_models.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/cut_border.dart';
import '../../../shared/widgets/ef_widgets.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../evidence_l10n.dart';
import '../evidence_painters.dart';

/// Expandable horizontal Step Filmstrip mounted at the bottom of the playback
/// HUD when the author wants to inspect or edit the deduction sequence.
class EvidenceStepFilmstrip extends ConsumerWidget {
  const EvidenceStepFilmstrip({
    super.key,
    required this.snapshot,
    required this.steps,
    required this.currentStepIndex,
    required this.hasCustomSteps,
    required this.onSelectStep,
    required this.onChangeStrategy,
    required this.onSaveCustomSteps,
    required this.onResetAutoFlow,
    required this.onClose,
  });

  final EvidenceBoardSnapshot snapshot;
  final List<EvidenceStep> steps;
  final int currentStepIndex;
  final bool hasCustomSteps;
  final ValueChanged<int> onSelectStep;
  final ValueChanged<EvidenceFlowStrategy> onChangeStrategy;
  final ValueChanged<List<EvidenceStep>> onSaveCustomSteps;
  final VoidCallback onResetAutoFlow;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final t = evidenceL10n(context);
    final safeIdx =
        steps.isEmpty ? 0 : currentStepIndex.clamp(0, steps.length - 1);
    final activeStep = steps.isEmpty ? null : steps[safeIdx];

    return Container(
      key: const ValueKey('playback-step-filmstrip'),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        border: Border(
          top: BorderSide(color: theme.trace, width: 2),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top control strip: strategy switcher + Add + Reset + Close
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      color: evidenceNameplateBg(theme),
                      child: Text(
                        '${t.evidencePlaybackFilmstrip} · ${steps.length}',
                        style: sairaStyle(
                          size: 12,
                          weight: 700,
                          color: evidenceNameplateFg(theme),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 244,
                      child: SegmentedChoice<EvidenceFlowStrategy>(
                        key: const ValueKey('filmstrip-flow-strategy'),
                        value: snapshot.board.autoFlow,
                        options: [
                          (EvidenceFlowStrategy.topo, t.evidenceFlowTopo),
                          (
                            EvidenceFlowStrategy.timeline,
                            t.evidenceFlowTimeline,
                          ),
                          (
                            EvidenceFlowStrategy.created,
                            t.evidenceFlowCreated,
                          ),
                        ],
                        onChanged: onChangeStrategy,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppButton(
                      t.evidencePlaybackAddStep,
                      key: const ValueKey('filmstrip-add-step'),
                      small: true,
                      icon: Icons.add_sharp,
                      onPressed: () => _openStepEditor(context, null),
                    ),
                    if (hasCustomSteps) ...[
                      const SizedBox(width: 6),
                      AppButton(
                        t.evidencePlaybackResetAuto,
                        key: const ValueKey('filmstrip-reset-auto'),
                        small: true,
                        kind: ButtonKind.quiet,
                        icon: Icons.restart_alt_sharp,
                        onPressed: onResetAutoFlow,
                      ),
                    ],
                    const SizedBox(width: 4),
                    SquareIconButton(
                      key: const ValueKey('filmstrip-close'),
                      tooltip: t.evidenceCancel,
                      icon: Icons.keyboard_arrow_down_sharp,
                      onPressed: onClose,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Active step reorder & quick edit action rail
          if (activeStep != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: theme.bgSecondary,
                border: Border.symmetric(
                  horizontal: BorderSide(color: theme.divider),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '#${(safeIdx + 1).toString().padLeft(2, '0')} · '
                    '${localizedStepAction(context, activeStep.action)}',
                    style: theme.field(
                      size: 12,
                      weight: 700,
                      color: theme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  SquareIconButton(
                    key: const ValueKey('filmstrip-move-up'),
                    tooltip: t.evidencePlaybackMoveUp,
                    icon: Icons.chevron_left_sharp,
                    onPressed: safeIdx > 0
                        ? () => _moveStep(safeIdx, safeIdx - 1)
                        : null,
                  ),
                  const SizedBox(width: 4),
                  SquareIconButton(
                    key: const ValueKey('filmstrip-move-down'),
                    tooltip: t.evidencePlaybackMoveDown,
                    icon: Icons.chevron_right_sharp,
                    onPressed: safeIdx + 1 < steps.length
                        ? () => _moveStep(safeIdx, safeIdx + 1)
                        : null,
                  ),
                  const SizedBox(width: 6),
                  AppButton(
                    t.evidenceEdit,
                    key: const ValueKey('filmstrip-edit-step'),
                    small: true,
                    icon: Icons.edit_sharp,
                    onPressed: () => _openStepEditor(context, safeIdx),
                  ),
                  if (steps.length > 1) ...[
                    const SizedBox(width: 6),
                    SquareIconButton(
                      key: const ValueKey('filmstrip-delete-step'),
                      tooltip: t.evidencePlaybackDeleteStep,
                      icon: Icons.delete_sharp,
                      onPressed: () => _deleteStep(safeIdx),
                    ),
                  ],
                ],
              ),
            ),

          // Horizontal step cards strip
          SizedBox(
            height: 102,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              itemCount: steps.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final step = steps[index];
                final active = index == safeIdx;
                final durMs = computeStepDurationMs(step.caption, step.durationMs);
                final durLabel =
                    '${(durMs / 1000.0).toStringAsFixed(1)}s';
                return _FilmstripCard(
                  key: ValueKey('filmstrip-step-$index'),
                  index: index,
                  step: step,
                  active: active,
                  durationLabel: durLabel,
                  onTap: () => onSelectStep(index),
                  onDoubleTap: () => _openStepEditor(context, index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _moveStep(int from, int to) {
    if (from < 0 ||
        from >= steps.length ||
        to < 0 ||
        to >= steps.length ||
        from == to) {
      return;
    }
    final next = List<EvidenceStep>.of(steps);
    final moved = next.removeAt(from);
    next.insert(to, moved);
    final reindexed = [
      for (var i = 0; i < next.length; i++) next[i].copyWith(stepIndex: i),
    ];
    onSaveCustomSteps(reindexed);
    onSelectStep(to);
  }

  void _deleteStep(int index) {
    if (steps.length <= 1 || index < 0 || index >= steps.length) return;
    final next = List<EvidenceStep>.of(steps)..removeAt(index);
    final reindexed = [
      for (var i = 0; i < next.length; i++) next[i].copyWith(stepIndex: i),
    ];
    onSaveCustomSteps(reindexed);
    onSelectStep(index.clamp(0, reindexed.length - 1));
  }

  Future<void> _openStepEditor(BuildContext context, int? editIndex) async {
    final existing = editIndex != null && editIndex < steps.length
        ? steps[editIndex]
        : null;
    final edited = await showAppSheet<EvidenceStep>(
      context,
      (_) => _StepEditorSheet(
        boardId: snapshot.board.id,
        nodes: snapshot.placedNodes,
        existing: existing,
        nextIndex: editIndex ?? steps.length,
      ),
    );
    if (edited == null) return;
    final next = List<EvidenceStep>.of(steps);
    if (editIndex != null && editIndex < next.length) {
      next[editIndex] = edited;
    } else {
      next.add(edited);
    }
    final reindexed = [
      for (var i = 0; i < next.length; i++) next[i].copyWith(stepIndex: i),
    ];
    onSaveCustomSteps(reindexed);
    onSelectStep(editIndex ?? reindexed.length - 1);
  }
}

class _FilmstripCard extends ConsumerWidget {
  const _FilmstripCard({
    super.key,
    required this.index,
    required this.step,
    required this.active,
    required this.durationLabel,
    required this.onTap,
    required this.onDoubleTap,
  });

  final int index;
  final EvidenceStep step;
  final bool active;
  final String durationLabel;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final actionText = localizedStepAction(context, step.action);
    final idxText = (index + 1).toString().padLeft(2, '0');

    return PressBuilder(
      builder: (_, down) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withHaptic(onTap),
        onDoubleTap: onDoubleTap,
        child: Container(
          width: 158,
          padding: const EdgeInsets.fromLTRB(8, 6, 10, 8),
          decoration: ShapeDecoration(
            color: down
                ? theme.bgSecondary
                : (active ? theme.bgPrimary : theme.cardSurface),
            shape: CutBorder.br(
              7,
              side: BorderSide(
                color: active ? theme.trace : theme.cardBorder,
                width: active ? 2 : 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    color: active
                        ? theme.accentPrimary
                        : evidenceNameplateBg(theme),
                    child: Text(
                      idxText,
                      style: theme.field(
                        size: 12,
                        weight: 800,
                        color: active
                            ? theme.onAccent
                            : evidenceNameplateFg(theme),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      actionText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sairaStyle(
                        size: 12,
                        weight: 700,
                        color: active
                            ? evidenceAccentInk(theme)
                            : theme.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    durationLabel,
                    style: theme.field(size: 12, color: theme.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  step.caption.trim().isNotEmpty
                      ? step.caption.trim()
                      : actionText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.text(
                    12,
                    color: theme.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepEditorSheet extends ConsumerStatefulWidget {
  const _StepEditorSheet({
    required this.boardId,
    required this.nodes,
    required this.nextIndex,
    this.existing,
  });

  final String boardId;
  final List<EvidenceNode> nodes;
  final int nextIndex;
  final EvidenceStep? existing;

  @override
  ConsumerState<_StepEditorSheet> createState() => _StepEditorSheetState();
}

class _StepEditorSheetState extends ConsumerState<_StepEditorSheet> {
  late EvidenceStepAction _action =
      widget.existing?.action ?? EvidenceStepAction.appear;
  late final TextEditingController _captionCtrl = TextEditingController(
    text: widget.existing?.caption ?? '',
  );
  late final TextEditingController _durationCtrl = TextEditingController(
    text: '${widget.existing?.durationMs ?? 0}',
  );
  late final Set<String> _targetNodeIds = {
    ...?widget.existing?.targetNodeIds,
  };

  @override
  void dispose() {
    _captionCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsedDur = int.tryParse(_durationCtrl.text.trim()) ?? 0;
    final step = EvidenceStep(
      id: widget.existing?.id ?? generateEvidenceId('es'),
      boardId: widget.boardId,
      stepIndex: widget.nextIndex,
      action: _action,
      targetNodeIds: _targetNodeIds.toList(growable: false),
      targetEdgeIds: widget.existing?.targetEdgeIds ?? const [],
      caption: _captionCtrl.text.trim(),
      durationMs: parsedDur < 0 ? 0 : parsedDur,
      cameraTargetQ: widget.existing?.cameraTargetQ,
      cameraTargetR: widget.existing?.cameraTargetR,
      cameraScale: widget.existing?.cameraScale,
    );
    Navigator.of(context).pop(step);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final t = evidenceL10n(context);

    return SheetFrame(
      title: widget.existing == null
          ? t.evidencePlaybackAddStep
          : t.evidencePlaybackEditStep,
      code: 'STORYBOARD STEP',
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final action in EvidenceStepAction.values)
              GestureDetector(
                onTap: () => setState(() => _action = action),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: ShapeDecoration(
                    color: _action == action
                        ? theme.accentPrimary
                        : theme.cardSurface,
                    shape: CutBorder.br(
                      6,
                      side: BorderSide(
                        color:
                            _action == action ? theme.trace : theme.cardBorder,
                      ),
                    ),
                  ),
                  child: Text(
                    localizedStepAction(context, action),
                    style: theme.text(
                      13,
                      weight: FontWeight.w700,
                      color: _action == action
                          ? theme.onAccent
                          : theme.textPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('step-editor-caption'),
          controller: _captionCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: t.evidencePlaybackCaption,
            border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('step-editor-duration'),
          controller: _durationCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: t.evidencePlaybackDurationMs,
            border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        if (_action != EvidenceStepAction.overview &&
            widget.nodes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            t.evidencePlaybackTargetNodes,
            style: theme.label(color: theme.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final node in widget.nodes)
                GestureDetector(
                  onTap: () => setState(() {
                    if (!_targetNodeIds.remove(node.id)) {
                      _targetNodeIds.add(node.id);
                    }
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _targetNodeIds.contains(node.id)
                          ? theme.accentPrimary
                          : theme.bgSecondary,
                      border: Border.all(
                        color: _targetNodeIds.contains(node.id)
                            ? theme.trace
                            : theme.cardBorder,
                      ),
                    ),
                    child: Text(
                      node.title,
                      style: theme.text(
                        12,
                        weight: FontWeight.w600,
                        color: _targetNodeIds.contains(node.id)
                            ? theme.onAccent
                            : theme.textPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AppButton(
              t.evidenceCancel,
              small: true,
              kind: ButtonKind.quiet,
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 8),
            AppButton(
              t.evidenceSave,
              key: const ValueKey('step-editor-save'),
              small: true,
              kind: ButtonKind.go,
              onPressed: _submit,
            ),
          ],
        ),
      ],
    );
  }
}
