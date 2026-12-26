/// Localization helpers for the Evidence Board (EN & ZH via `AppLocalizations`).
library;

import 'package:flutter/widgets.dart';

import '../../core/evidence_board/evidence_board_models.dart';
import '../../shared/l10n/generated/app_localizations.dart';
import '../../shared/l10n/generated/app_localizations_zh.dart';

final AppLocalizations _fallbackZh = AppLocalizationsZh();

/// Returns active [AppLocalizations] from [context], falling back to Chinese
/// only when a minimal unit/widget harness mounts without l10n delegates.
AppLocalizations evidenceL10n(BuildContext context) =>
    AppLocalizations.of(context) ?? _fallbackZh;

String localizedNodeKind(BuildContext context, EvidenceNodeKind kind) {
  final t = evidenceL10n(context);
  return switch (kind) {
    EvidenceNodeKind.quote => t.evidenceKindQuote,
    EvidenceNodeKind.character => t.evidenceKindCharacter,
    EvidenceNodeKind.cg => t.evidenceKindCg,
    EvidenceNodeKind.timeline => t.evidenceKindTimeline,
    EvidenceNodeKind.hypothesis => t.evidenceKindHypothesis,
    EvidenceNodeKind.conclusion => t.evidenceKindConclusion,
  };
}

String localizedEdgeKind(BuildContext context, EvidenceEdgeKind kind) {
  final t = evidenceL10n(context);
  return switch (kind) {
    EvidenceEdgeKind.supports => t.evidenceEdgeSupports,
    EvidenceEdgeKind.timeline => t.evidenceEdgeTimeline,
    EvidenceEdgeKind.contradicts => t.evidenceEdgeContradicts,
    EvidenceEdgeKind.identity => t.evidenceEdgeIdentity,
    EvidenceEdgeKind.hypothesis => t.evidenceEdgeHypothesis,
  };
}

String localizedVerdict(BuildContext context, EvidenceVerdict verdict) {
  final t = evidenceL10n(context);
  return switch (verdict) {
    EvidenceVerdict.unverified => t.evidenceVerdictUnverified,
    EvidenceVerdict.verified => t.evidenceVerdictVerified,
    EvidenceVerdict.disputed => t.evidenceVerdictDisputed,
    EvidenceVerdict.refuted => t.evidenceVerdictRefuted,
  };
}

String localizedStepAction(BuildContext context, EvidenceStepAction action) {
  final t = evidenceL10n(context);
  return switch (action) {
    EvidenceStepAction.appear => t.evidenceActionAppear,
    EvidenceStepAction.focus => t.evidenceActionFocus,
    EvidenceStepAction.reveal => t.evidenceActionReveal,
    EvidenceStepAction.refute => t.evidenceActionRefute,
    EvidenceStepAction.overview => t.evidenceActionOverview,
  };
}

String localizedFlowStrategy(
  BuildContext context,
  EvidenceFlowStrategy strategy,
) {
  final t = evidenceL10n(context);
  return switch (strategy) {
    EvidenceFlowStrategy.topo => t.evidenceFlowTopo,
    EvidenceFlowStrategy.timeline => t.evidenceFlowTimeline,
    EvidenceFlowStrategy.created => t.evidenceFlowCreated,
  };
}

String localizedTidyPreset(BuildContext context, HexTidyPreset preset) {
  final t = evidenceL10n(context);
  return switch (preset) {
    HexTidyPreset.causalFlow => t.evidenceTidyCausal,
    HexTidyPreset.chronological => t.evidenceTidyChrono,
    HexTidyPreset.clusterIslands => t.evidenceTidyCluster,
  };
}

({String title, String description}) localizedTemplateCopy(
  BuildContext context,
  String key,
) {
  final t = evidenceL10n(context);
  return switch (key) {
    'corroboration' => (
        title: t.evidenceTemplateCorroborationTitle,
        description: t.evidenceTemplateCorroborationDesc,
      ),
    'timeline_audit' => (
        title: t.evidenceTemplateTimelineTitle,
        description: t.evidenceTemplateTimelineDesc,
      ),
    'identity_compare' => (
        title: t.evidenceTemplateIdentityTitle,
        description: t.evidenceTemplateIdentityDesc,
      ),
    _ => (
        title: t.evidenceTemplateBlankTitle,
        description: t.evidenceTemplateBlankDesc,
      ),
  };
}
