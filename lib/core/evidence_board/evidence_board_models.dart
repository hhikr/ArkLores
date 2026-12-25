/// Immutable data models for the Evidence Board (证据板).
///
/// Stored exclusively in the user database (`userdata/arklores_user.db`, schema
/// v7) and never coupled to read-only knowledge base row IDs.
library;

import 'dart:convert';

import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// Generates a collision-free identifier with [prefix], e.g. `eb_...`.
String generateEvidenceId(String prefix) =>
    '${prefix}_${_uuid.v4().replaceAll('-', '').substring(0, 12)}';

/// Sentinel for `copyWith` on nullable fields so callers can clear them.
const Object _unset = Object();

/// Archetype of a node card on the hex evidence canvas.
enum EvidenceNodeKind {
  quote('quote'),
  character('character'),
  cg('cg'),
  timeline('timeline'),
  hypothesis('hypothesis'),
  conclusion('conclusion');

  const EvidenceNodeKind(this.wireValue);
  final String wireValue;

  static EvidenceNodeKind fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return EvidenceNodeKind.quote;
  }
}

/// Epistemic verification state of a node (especially hypothesis & conclusion).
enum EvidenceVerdict {
  unverified('unverified'),
  verified('verified'),
  disputed('disputed'),
  refuted('refuted');

  const EvidenceVerdict(this.wireValue);
  final String wireValue;

  static EvidenceVerdict fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return EvidenceVerdict.verified;
  }
}

/// Semantic relation type of an axial hex edge.
enum EvidenceEdgeKind {
  supports('supports'),
  timeline('timeline'),
  contradicts('contradicts'),
  identity('identity'),
  hypothesis('hypothesis');

  const EvidenceEdgeKind(this.wireValue);
  final String wireValue;

  static EvidenceEdgeKind fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return EvidenceEdgeKind.supports;
  }
}

/// Manim-inspired playback animation action for one storyboard step.
enum EvidenceStepAction {
  appear('appear'),
  focus('focus'),
  reveal('reveal'),
  refute('refute'),
  overview('overview');

  const EvidenceStepAction(this.wireValue);
  final String wireValue;

  static EvidenceStepAction fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == 'create' || value == 'lagged') return EvidenceStepAction.appear;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return EvidenceStepAction.appear;
  }
}

/// Default auto-choreography strategy when a board has no custom steps.
enum EvidenceFlowStrategy {
  topo('topo'),
  timeline('timeline'),
  created('created');

  const EvidenceFlowStrategy(this.wireValue);
  final String wireValue;

  static EvidenceFlowStrategy fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return EvidenceFlowStrategy.topo;
  }
}

/// One-tap Hex Tidy layout preset.
enum HexTidyPreset {
  causalFlow('causal_flow'),
  chronological('chronological'),
  clusterIslands('cluster_islands');

  const HexTidyPreset(this.wireValue);
  final String wireValue;

  static HexTidyPreset fromWire(String? raw) {
    final value = raw?.trim().toLowerCase();
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return HexTidyPreset.causalFlow;
  }
}

/// Calculates auto-play duration for [caption] when [configuredDurationMs] is
/// zero or omitted: `clamp(1800 + chars * 75, 2000, 7500) ms`.
int computeStepDurationMs(String caption, [int configuredDurationMs = 0]) {
  if (configuredDurationMs > 0) return configuredDurationMs;
  final raw = 1800 + caption.trim().length * 75;
  return raw.clamp(2000, 7500);
}

/// Top-level Evidence Board metadata.
class EvidenceBoard {
  const EvidenceBoard({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.gameScope = 'all',
    this.autoFlow = EvidenceFlowStrategy.topo,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EvidenceBoard.fromRow(Map<String, Object?> row) => EvidenceBoard(
        id: row['id']! as String,
        title: row['title']! as String,
        subtitle: (row['subtitle'] as String?) ?? '',
        gameScope: (row['game_scope'] as String?) ?? 'all',
        autoFlow: EvidenceFlowStrategy.fromWire(row['auto_flow'] as String?),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (row['created_at']! as num).toInt(),
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['updated_at']! as num).toInt(),
        ),
      );

  factory EvidenceBoard.fromJson(Map<String, Object?> json, {DateTime? now}) {
    final fallbackNow = now ?? DateTime.now();
    return EvidenceBoard(
      id: (json['id'] as String?) ?? generateEvidenceId('eb'),
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title']! as String).trim()
          : '未命名证据板',
      subtitle: (json['subtitle'] as String?) ?? '',
      gameScope: (json['game_scope'] as String?) ?? 'all',
      autoFlow: EvidenceFlowStrategy.fromWire(json['auto_flow'] as String?),
      createdAt: _parseTimestamp(json['created_at'], fallbackNow),
      updatedAt: _parseTimestamp(json['updated_at'], fallbackNow),
    );
  }

  final String id;
  final String title;
  final String subtitle;
  final String gameScope;
  final EvidenceFlowStrategy autoFlow;
  final DateTime createdAt;
  final DateTime updatedAt;

  EvidenceBoard copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? gameScope,
    EvidenceFlowStrategy? autoFlow,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      EvidenceBoard(
        id: id ?? this.id,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        gameScope: gameScope ?? this.gameScope,
        autoFlow: autoFlow ?? this.autoFlow,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'game_scope': gameScope,
        'auto_flow': autoFlow.wireValue,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'game_scope': gameScope,
        'auto_flow': autoFlow.wireValue,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };
}

/// Summary record displayed on the Evidence Boards Hub.
class EvidenceBoardSummary {
  const EvidenceBoardSummary({
    required this.board,
    required this.nodeCount,
    required this.edgeCount,
    required this.conflictCount,
    required this.unplacedCount,
    this.stepCount = 0,
  });

  final EvidenceBoard board;
  final int nodeCount;
  final int edgeCount;
  final int conflictCount;
  final int unplacedCount;
  final int stepCount;
}

/// Hex territory cluster grouping related evidence nodes.
class EvidenceCluster {
  const EvidenceCluster({
    required this.id,
    required this.boardId,
    required this.title,
    this.subtitle = '',
    this.patternIndex = 0,
    this.hexQ = 0,
    this.hexR = 0,
    this.isCollapsed = false,
    this.sortOrder = 0,
    this.updatedAt,
  });

  factory EvidenceCluster.fromRow(Map<String, Object?> row) => EvidenceCluster(
        id: row['id']! as String,
        boardId: row['board_id']! as String,
        title: row['title']! as String,
        subtitle: (row['subtitle'] as String?) ?? '',
        patternIndex: ((row['pattern_index'] as num?) ?? 0).toInt(),
        hexQ: ((row['hex_q'] as num?) ?? 0).toInt(),
        hexR: ((row['hex_r'] as num?) ?? 0).toInt(),
        isCollapsed: ((row['is_collapsed'] as num?) ?? 0).toInt() != 0,
        sortOrder: ((row['sort_order'] as num?) ?? 0).toInt(),
        updatedAt: row['updated_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (row['updated_at']! as num).toInt(),
              ),
      );

  factory EvidenceCluster.fromJson(
    Map<String, Object?> json, {
    required String boardId,
    DateTime? now,
  }) =>
      EvidenceCluster(
        id: (json['id'] as String?) ?? generateEvidenceId('ec'),
        boardId: boardId,
        title: (json['title'] as String?) ?? '',
        subtitle: (json['subtitle'] as String?) ?? '',
        patternIndex: ((json['pattern_index'] as num?) ?? 0).toInt() % 4,
        hexQ: ((json['hex_q'] as num?) ?? 0).toInt(),
        hexR: ((json['hex_r'] as num?) ?? 0).toInt(),
        isCollapsed: json['is_collapsed'] == true || json['is_collapsed'] == 1,
        sortOrder: ((json['sort_order'] as num?) ?? 0).toInt(),
        updatedAt: now ?? DateTime.now(),
      );

  final String id;
  final String boardId;
  final String title;
  final String subtitle;

  /// Structural fill/stroke style index (`0..3`), replacing rainbow colors.
  final int patternIndex;
  final int hexQ;
  final int hexR;
  final bool isCollapsed;
  final int sortOrder;
  final DateTime? updatedAt;

  EvidenceCluster copyWith({
    String? id,
    String? boardId,
    String? title,
    String? subtitle,
    int? patternIndex,
    int? hexQ,
    int? hexR,
    bool? isCollapsed,
    int? sortOrder,
    Object? updatedAt = _unset,
  }) =>
      EvidenceCluster(
        id: id ?? this.id,
        boardId: boardId ?? this.boardId,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        patternIndex: patternIndex ?? this.patternIndex,
        hexQ: hexQ ?? this.hexQ,
        hexR: hexR ?? this.hexR,
        isCollapsed: isCollapsed ?? this.isCollapsed,
        sortOrder: sortOrder ?? this.sortOrder,
        updatedAt: identical(updatedAt, _unset)
            ? this.updatedAt
            : updatedAt as DateTime?,
      );

  Map<String, Object?> toRow({required DateTime fallbackNow}) => {
        'id': id,
        'board_id': boardId,
        'title': title,
        'subtitle': subtitle,
        'pattern_index': patternIndex,
        'hex_q': hexQ,
        'hex_r': hexR,
        'is_collapsed': isCollapsed ? 1 : 0,
        'sort_order': sortOrder,
        'updated_at': (updatedAt ?? fallbackNow).millisecondsSinceEpoch,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'pattern_index': patternIndex,
        'hex_q': hexQ,
        'hex_r': hexR,
        'is_collapsed': isCollapsed,
        'sort_order': sortOrder,
      };
}

/// One atomic evidence card on a board (placed on hex lattice or staged in the
/// Unplaced Evidence Tray when [isPlaced] is false).
class EvidenceNode {
  const EvidenceNode({
    required this.id,
    required this.boardId,
    this.clusterId,
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.body = '',
    this.ref = '',
    this.lineStart,
    this.lineEnd,
    this.snippet = '',
    this.speaker = '',
    this.portraitId = '',
    this.artId = '',
    this.artCategory = '',
    this.timelineEventId = '',
    this.yearFrom,
    this.yearTo,
    this.isParallel = false,
    this.verdict = EvidenceVerdict.verified,
    this.hexQ = 0,
    this.hexR = 0,
    this.isPlaced = true,
    this.requiredClues = 0,
    this.sortOrder = 0,
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  factory EvidenceNode.fromRow(Map<String, Object?> row) {
    final created = DateTime.fromMillisecondsSinceEpoch(
      (row['created_at']! as num).toInt(),
    );
    final updated = row['updated_at'] == null
        ? created
        : DateTime.fromMillisecondsSinceEpoch(
            (row['updated_at']! as num).toInt(),
          );
    return EvidenceNode(
      id: row['id']! as String,
      boardId: row['board_id']! as String,
      clusterId: row['cluster_id'] as String?,
      kind: EvidenceNodeKind.fromWire(row['kind'] as String?),
      title: row['title']! as String,
      subtitle: (row['subtitle'] as String?) ?? '',
      body: (row['body'] as String?) ?? '',
      ref: (row['ref'] as String?) ?? '',
      lineStart: (row['line_start'] as num?)?.toInt(),
      lineEnd: (row['line_end'] as num?)?.toInt(),
      snippet: (row['snippet'] as String?) ?? '',
      speaker: (row['speaker'] as String?) ?? '',
      portraitId: (row['portrait_id'] as String?) ?? '',
      artId: (row['art_id'] as String?) ?? '',
      artCategory: (row['art_category'] as String?) ?? '',
      timelineEventId: (row['timeline_event_id'] as String?) ?? '',
      yearFrom: (row['year_from'] as num?)?.toInt(),
      yearTo: (row['year_to'] as num?)?.toInt(),
      isParallel: ((row['is_parallel'] as num?) ?? 0).toInt() != 0,
      verdict: EvidenceVerdict.fromWire(row['verdict'] as String?),
      hexQ: ((row['hex_q'] as num?) ?? 0).toInt(),
      hexR: ((row['hex_r'] as num?) ?? 0).toInt(),
      isPlaced: ((row['is_placed'] as num?) ?? 1).toInt() != 0,
      requiredClues: ((row['required_clues'] as num?) ?? 0).toInt(),
      sortOrder: ((row['sort_order'] as num?) ?? 0).toInt(),
      createdAt: created,
      updatedAt: updated,
    );
  }

  factory EvidenceNode.fromJson(
    Map<String, Object?> json, {
    required String boardId,
    DateTime? now,
  }) {
    final fallbackNow = now ?? DateTime.now();
    return EvidenceNode(
      id: (json['id'] as String?) ?? generateEvidenceId('en'),
      boardId: boardId,
      clusterId: json['cluster_id'] as String?,
      kind: EvidenceNodeKind.fromWire(json['kind'] as String?),
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      ref: (json['ref'] as String?) ?? '',
      lineStart: (json['line_start'] as num?)?.toInt(),
      lineEnd: (json['line_end'] as num?)?.toInt(),
      snippet: (json['snippet'] as String?) ?? '',
      speaker: (json['speaker'] as String?) ?? '',
      portraitId: (json['portrait_id'] as String?) ?? '',
      artId: (json['art_id'] as String?) ?? '',
      artCategory: (json['art_category'] as String?) ?? '',
      timelineEventId: (json['timeline_event_id'] as String?) ?? '',
      yearFrom: (json['year_from'] as num?)?.toInt(),
      yearTo: (json['year_to'] as num?)?.toInt(),
      isParallel: json['is_parallel'] == true || json['is_parallel'] == 1,
      verdict: EvidenceVerdict.fromWire(json['verdict'] as String?),
      hexQ: ((json['hex_q'] as num?) ?? 0).toInt(),
      hexR: ((json['hex_r'] as num?) ?? 0).toInt(),
      isPlaced: json['is_placed'] == null
          ? true
          : (json['is_placed'] == true || json['is_placed'] == 1),
      requiredClues: ((json['required_clues'] as num?) ?? 0).toInt(),
      sortOrder: ((json['sort_order'] as num?) ?? 0).toInt(),
      createdAt: _parseTimestamp(json['created_at'], fallbackNow),
      updatedAt: _parseTimestamp(json['updated_at'], fallbackNow),
    );
  }

  final String id;
  final String boardId;
  final String? clusterId;
  final EvidenceNodeKind kind;
  final String title;
  final String subtitle;
  final String body;
  final String ref;
  final int? lineStart;
  final int? lineEnd;
  final String snippet;
  final String speaker;
  final String portraitId;
  final String artId;
  final String artCategory;
  final String timelineEventId;
  final int? yearFrom;
  final int? yearTo;
  final bool isParallel;
  final EvidenceVerdict verdict;
  final int hexQ;
  final int hexR;
  final bool isPlaced;
  final int requiredClues;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// True when anchored to a concrete source reference.
  bool get hasSource => ref.trim().isNotEmpty;

  /// True when at least one Terra year bound is set.
  bool get hasYear => yearFrom != null || yearTo != null;

  /// Effective start year for chronological sorting.
  int? get effectiveYearStart => yearFrom ?? yearTo;

  /// Effective end year for temporal inversion detection.
  int? get effectiveYearEnd => yearTo ?? yearFrom;

  /// Human-readable 1-based line range label when [lineStart] is present.
  String get lineRangeLabel {
    final start = lineStart;
    if (start == null) return '';
    final end = lineEnd ?? start;
    return end <= start ? 'L${start + 1}' : 'L${start + 1}-L${end + 1}';
  }

  EvidenceNode copyWith({
    String? id,
    String? boardId,
    Object? clusterId = _unset,
    EvidenceNodeKind? kind,
    String? title,
    String? subtitle,
    String? body,
    String? ref,
    Object? lineStart = _unset,
    Object? lineEnd = _unset,
    String? snippet,
    String? speaker,
    String? portraitId,
    String? artId,
    String? artCategory,
    String? timelineEventId,
    Object? yearFrom = _unset,
    Object? yearTo = _unset,
    bool? isParallel,
    EvidenceVerdict? verdict,
    int? hexQ,
    int? hexR,
    bool? isPlaced,
    int? requiredClues,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      EvidenceNode(
        id: id ?? this.id,
        boardId: boardId ?? this.boardId,
        clusterId: identical(clusterId, _unset)
            ? this.clusterId
            : clusterId as String?,
        kind: kind ?? this.kind,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        body: body ?? this.body,
        ref: ref ?? this.ref,
        lineStart: identical(lineStart, _unset)
            ? this.lineStart
            : lineStart as int?,
        lineEnd:
            identical(lineEnd, _unset) ? this.lineEnd : lineEnd as int?,
        snippet: snippet ?? this.snippet,
        speaker: speaker ?? this.speaker,
        portraitId: portraitId ?? this.portraitId,
        artId: artId ?? this.artId,
        artCategory: artCategory ?? this.artCategory,
        timelineEventId: timelineEventId ?? this.timelineEventId,
        yearFrom:
            identical(yearFrom, _unset) ? this.yearFrom : yearFrom as int?,
        yearTo: identical(yearTo, _unset) ? this.yearTo : yearTo as int?,
        isParallel: isParallel ?? this.isParallel,
        verdict: verdict ?? this.verdict,
        hexQ: hexQ ?? this.hexQ,
        hexR: hexR ?? this.hexR,
        isPlaced: isPlaced ?? this.isPlaced,
        requiredClues: requiredClues ?? this.requiredClues,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'board_id': boardId,
        'cluster_id': clusterId,
        'kind': kind.wireValue,
        'title': title,
        'subtitle': subtitle,
        'body': body,
        'ref': ref,
        'line_start': lineStart,
        'line_end': lineEnd,
        'snippet': snippet,
        'speaker': speaker,
        'portrait_id': portraitId,
        'art_id': artId,
        'art_category': artCategory,
        'timeline_event_id': timelineEventId,
        'year_from': yearFrom,
        'year_to': yearTo,
        'is_parallel': isParallel ? 1 : 0,
        'verdict': verdict.wireValue,
        'hex_q': hexQ,
        'hex_r': hexR,
        'is_placed': isPlaced ? 1 : 0,
        'required_clues': requiredClues,
        'sort_order': sortOrder,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        if (clusterId != null) 'cluster_id': clusterId,
        'kind': kind.wireValue,
        'title': title,
        if (subtitle.isNotEmpty) 'subtitle': subtitle,
        if (body.isNotEmpty) 'body': body,
        if (ref.isNotEmpty) 'ref': ref,
        if (lineStart != null) 'line_start': lineStart,
        if (lineEnd != null) 'line_end': lineEnd,
        if (snippet.isNotEmpty) 'snippet': snippet,
        if (speaker.isNotEmpty) 'speaker': speaker,
        if (portraitId.isNotEmpty) 'portrait_id': portraitId,
        if (artId.isNotEmpty) 'art_id': artId,
        if (artCategory.isNotEmpty) 'art_category': artCategory,
        if (timelineEventId.isNotEmpty) 'timeline_event_id': timelineEventId,
        if (yearFrom != null) 'year_from': yearFrom,
        if (yearTo != null) 'year_to': yearTo,
        if (isParallel) 'is_parallel': true,
        'verdict': verdict.wireValue,
        'hex_q': hexQ,
        'hex_r': hexR,
        'is_placed': isPlaced,
        if (requiredClues > 0) 'required_clues': requiredClues,
        'sort_order': sortOrder,
        'created_at': createdAt.millisecondsSinceEpoch,
      };
}

/// Directed semantic link between two evidence nodes.
class EvidenceEdge {
  const EvidenceEdge({
    required this.id,
    required this.boardId,
    required this.fromNodeId,
    required this.toNodeId,
    this.kind = EvidenceEdgeKind.supports,
    this.label = '',
    this.isGrounded = false,
    this.sortOrder = 0,
    this.createdAt,
  });

  factory EvidenceEdge.fromRow(Map<String, Object?> row) => EvidenceEdge(
        id: row['id']! as String,
        boardId: row['board_id']! as String,
        fromNodeId: row['from_node_id']! as String,
        toNodeId: row['to_node_id']! as String,
        kind: EvidenceEdgeKind.fromWire(row['kind'] as String?),
        label: (row['label'] as String?) ?? '',
        isGrounded: ((row['is_grounded'] as num?) ?? 0).toInt() != 0,
        sortOrder: ((row['sort_order'] as num?) ?? 0).toInt(),
        createdAt: row['created_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (row['created_at']! as num).toInt(),
              ),
      );

  factory EvidenceEdge.fromJson(
    Map<String, Object?> json, {
    required String boardId,
    DateTime? now,
  }) =>
      EvidenceEdge(
        id: (json['id'] as String?) ?? generateEvidenceId('ee'),
        boardId: boardId,
        fromNodeId: (json['from_node_id'] as String?) ?? '',
        toNodeId: (json['to_node_id'] as String?) ?? '',
        kind: EvidenceEdgeKind.fromWire(json['kind'] as String?),
        label: (json['label'] as String?) ?? '',
        isGrounded: json['is_grounded'] == true || json['is_grounded'] == 1,
        sortOrder: ((json['sort_order'] as num?) ?? 0).toInt(),
        createdAt: now ?? DateTime.now(),
      );

  final String id;
  final String boardId;
  final String fromNodeId;
  final String toNodeId;
  final EvidenceEdgeKind kind;
  final String label;

  /// Epistemic grounding flag ("No source, no solid line").
  final bool isGrounded;
  final int sortOrder;
  final DateTime? createdAt;

  /// Effective solid-line grounding: an edge is grounded when explicitly marked
  /// [isGrounded] or when a non-hypothesis link originates from a sourced node.
  bool effectiveGrounded(EvidenceNode? fromNode) {
    if (kind == EvidenceEdgeKind.hypothesis) return false;
    return isGrounded || (fromNode?.hasSource ?? false);
  }

  EvidenceEdge copyWith({
    String? id,
    String? boardId,
    String? fromNodeId,
    String? toNodeId,
    EvidenceEdgeKind? kind,
    String? label,
    bool? isGrounded,
    int? sortOrder,
    Object? createdAt = _unset,
  }) =>
      EvidenceEdge(
        id: id ?? this.id,
        boardId: boardId ?? this.boardId,
        fromNodeId: fromNodeId ?? this.fromNodeId,
        toNodeId: toNodeId ?? this.toNodeId,
        kind: kind ?? this.kind,
        label: label ?? this.label,
        isGrounded: isGrounded ?? this.isGrounded,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: identical(createdAt, _unset)
            ? this.createdAt
            : createdAt as DateTime?,
      );

  Map<String, Object?> toRow({required DateTime fallbackNow}) => {
        'id': id,
        'board_id': boardId,
        'from_node_id': fromNodeId,
        'to_node_id': toNodeId,
        'kind': kind.wireValue,
        'label': label,
        'is_grounded': isGrounded ? 1 : 0,
        'sort_order': sortOrder,
        'created_at': (createdAt ?? fallbackNow).millisecondsSinceEpoch,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        'from_node_id': fromNodeId,
        'to_node_id': toNodeId,
        'kind': kind.wireValue,
        if (label.isNotEmpty) 'label': label,
        'is_grounded': isGrounded,
        'sort_order': sortOrder,
      };
}

/// One step in a playable Manim deduction storyboard.
class EvidenceStep {
  const EvidenceStep({
    required this.id,
    required this.boardId,
    required this.stepIndex,
    required this.action,
    this.targetNodeIds = const [],
    this.targetEdgeIds = const [],
    this.caption = '',
    this.durationMs = 0,
    this.cameraTargetQ,
    this.cameraTargetR,
    this.cameraScale,
    this.transformFromId,
    this.transformToId,
    this.lagMs = 90,
  });

  factory EvidenceStep.fromRow(Map<String, Object?> row) => EvidenceStep(
        id: row['id']! as String,
        boardId: row['board_id']! as String,
        stepIndex: ((row['step_index'] as num?) ?? 0).toInt(),
        action: EvidenceStepAction.fromWire(row['action'] as String?),
        targetNodeIds: _decodeStringList(row['target_node_ids_json'] as String?),
        targetEdgeIds: _decodeStringList(row['target_edge_ids_json'] as String?),
        caption: (row['caption'] as String?) ?? '',
        durationMs: ((row['duration_ms'] as num?) ?? 0).toInt(),
        cameraTargetQ: (row['camera_target_q'] as num?)?.toDouble(),
        cameraTargetR: (row['camera_target_r'] as num?)?.toDouble(),
        cameraScale: (row['camera_scale'] as num?)?.toDouble(),
        transformFromId: row['transform_from_id'] as String?,
        transformToId: row['transform_to_id'] as String?,
        lagMs: ((row['lag_ms'] as num?) ?? 90).toInt(),
      );

  factory EvidenceStep.fromJson(
    Map<String, Object?> json, {
    required String boardId,
  }) =>
      EvidenceStep(
        id: (json['id'] as String?) ?? generateEvidenceId('es'),
        boardId: boardId,
        stepIndex: ((json['step_index'] as num?) ?? 0).toInt(),
        action: EvidenceStepAction.fromWire(json['action'] as String?),
        targetNodeIds: _castStringList(json['target_node_ids']),
        targetEdgeIds: _castStringList(json['target_edge_ids']),
        caption: (json['caption'] as String?) ?? '',
        durationMs: ((json['duration_ms'] as num?) ?? 0).toInt(),
        cameraTargetQ: (json['camera_target_q'] as num?)?.toDouble(),
        cameraTargetR: (json['camera_target_r'] as num?)?.toDouble(),
        cameraScale: (json['camera_scale'] as num?)?.toDouble(),
        transformFromId: json['transform_from_id'] as String?,
        transformToId: json['transform_to_id'] as String?,
        lagMs: ((json['lag_ms'] as num?) ?? 90).toInt(),
      );

  final String id;
  final String boardId;
  final int stepIndex;
  final EvidenceStepAction action;
  final List<String> targetNodeIds;
  final List<String> targetEdgeIds;
  final String caption;

  /// Configured dwell time in ms; `0` means auto-computed from [caption].
  final int durationMs;
  final double? cameraTargetQ;
  final double? cameraTargetR;
  final double? cameraScale;
  final String? transformFromId;
  final String? transformToId;
  final int lagMs;

  int get effectiveDurationMs => computeStepDurationMs(caption, durationMs);

  EvidenceStep copyWith({
    String? id,
    String? boardId,
    int? stepIndex,
    EvidenceStepAction? action,
    List<String>? targetNodeIds,
    List<String>? targetEdgeIds,
    String? caption,
    int? durationMs,
    Object? cameraTargetQ = _unset,
    Object? cameraTargetR = _unset,
    Object? cameraScale = _unset,
    Object? transformFromId = _unset,
    Object? transformToId = _unset,
    int? lagMs,
  }) =>
      EvidenceStep(
        id: id ?? this.id,
        boardId: boardId ?? this.boardId,
        stepIndex: stepIndex ?? this.stepIndex,
        action: action ?? this.action,
        targetNodeIds: targetNodeIds ?? this.targetNodeIds,
        targetEdgeIds: targetEdgeIds ?? this.targetEdgeIds,
        caption: caption ?? this.caption,
        durationMs: durationMs ?? this.durationMs,
        cameraTargetQ: identical(cameraTargetQ, _unset)
            ? this.cameraTargetQ
            : cameraTargetQ as double?,
        cameraTargetR: identical(cameraTargetR, _unset)
            ? this.cameraTargetR
            : cameraTargetR as double?,
        cameraScale: identical(cameraScale, _unset)
            ? this.cameraScale
            : cameraScale as double?,
        transformFromId: identical(transformFromId, _unset)
            ? this.transformFromId
            : transformFromId as String?,
        transformToId: identical(transformToId, _unset)
            ? this.transformToId
            : transformToId as String?,
        lagMs: lagMs ?? this.lagMs,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'board_id': boardId,
        'step_index': stepIndex,
        'action': action.wireValue,
        'target_node_ids_json': jsonEncode(targetNodeIds),
        'target_edge_ids_json': jsonEncode(targetEdgeIds),
        'caption': caption,
        'duration_ms': durationMs,
        'camera_target_q': cameraTargetQ,
        'camera_target_r': cameraTargetR,
        'camera_scale': cameraScale,
        'transform_from_id': transformFromId,
        'transform_to_id': transformToId,
        'lag_ms': lagMs,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        'step_index': stepIndex,
        'action': action.wireValue,
        'target_node_ids': targetNodeIds,
        'target_edge_ids': targetEdgeIds,
        if (caption.isNotEmpty) 'caption': caption,
        'duration_ms': durationMs,
        if (cameraTargetQ != null) 'camera_target_q': cameraTargetQ,
        if (cameraTargetR != null) 'camera_target_r': cameraTargetR,
        if (cameraScale != null) 'camera_scale': cameraScale,
        if (transformFromId != null) 'transform_from_id': transformFromId,
        if (transformToId != null) 'transform_to_id': transformToId,
        if (lagMs != 90) 'lag_ms': lagMs,
      };
}

/// Complete immutable aggregate of one Evidence Board for Undo/Redo, layout,
/// consistency checks, playback, and rendering.
class EvidenceBoardSnapshot {
  const EvidenceBoardSnapshot({
    required this.board,
    this.clusters = const [],
    this.nodes = const [],
    this.edges = const [],
    this.steps = const [],
  });

  final EvidenceBoard board;
  final List<EvidenceCluster> clusters;
  final List<EvidenceNode> nodes;
  final List<EvidenceEdge> edges;
  final List<EvidenceStep> steps;

  List<EvidenceNode> get placedNodes =>
      [for (final n in nodes) if (n.isPlaced) n];

  List<EvidenceNode> get unplacedNodes =>
      [for (final n in nodes) if (!n.isPlaced) n];

  Map<String, EvidenceNode> get nodesById => {for (final n in nodes) n.id: n};

  Map<String, EvidenceCluster> get clustersById =>
      {for (final c in clusters) c.id: c};

  EvidenceNode? nodeById(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  EvidenceCluster? clusterById(String id) {
    for (final c in clusters) {
      if (c.id == id) return c;
    }
    return null;
  }

  EvidenceEdge? edgeById(String id) {
    for (final e in edges) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<EvidenceNode> nodesInCluster(String? clusterId) =>
      [for (final n in nodes) if (n.clusterId == clusterId) n];

  List<EvidenceEdge> edgesForNode(String nodeId) => [
        for (final e in edges)
          if (e.fromNodeId == nodeId || e.toNodeId == nodeId) e,
      ];

  /// Count of incoming `supports` edges pointing to [nodeId].
  int supportingCountFor(String nodeId) => edges
      .where(
        (e) => e.toNodeId == nodeId && e.kind == EvidenceEdgeKind.supports,
      )
      .length;

  /// Count of `contradicts` edges touching [nodeId].
  int contradictingCountFor(String nodeId) => edges
      .where(
        (e) =>
            (e.fromNodeId == nodeId || e.toNodeId == nodeId) &&
            e.kind == EvidenceEdgeKind.contradicts,
      )
      .length;

  EvidenceBoardSnapshot copyWith({
    EvidenceBoard? board,
    List<EvidenceCluster>? clusters,
    List<EvidenceNode>? nodes,
    List<EvidenceEdge>? edges,
    List<EvidenceStep>? steps,
  }) =>
      EvidenceBoardSnapshot(
        board: board ?? this.board,
        clusters: clusters ?? this.clusters,
        nodes: nodes ?? this.nodes,
        edges: edges ?? this.edges,
        steps: steps ?? this.steps,
      );
}

/// Multi-facet search and filter state for Canvas, Outline, and Timeline views.
class EvidenceFilterState {
  const EvidenceFilterState({
    this.query = '',
    this.kinds = const {},
    this.verdicts = const {},
    this.clusterIds = const {},
    this.conflictsOnly = false,
    this.unverifiedOnly = false,
    this.unsourcedOnly = false,
  });

  final String query;
  final Set<EvidenceNodeKind> kinds;
  final Set<EvidenceVerdict> verdicts;
  final Set<String> clusterIds;
  final bool conflictsOnly;
  final bool unverifiedOnly;
  final bool unsourcedOnly;

  bool get isActive =>
      query.trim().isNotEmpty ||
      kinds.isNotEmpty ||
      verdicts.isNotEmpty ||
      clusterIds.isNotEmpty ||
      conflictsOnly ||
      unverifiedOnly ||
      unsourcedOnly;

  bool matchesNode(
    EvidenceNode node, {
    Set<String> conflictingNodeIds = const {},
  }) {
    if (kinds.isNotEmpty && !kinds.contains(node.kind)) return false;
    if (verdicts.isNotEmpty && !verdicts.contains(node.verdict)) return false;
    if (clusterIds.isNotEmpty &&
        (node.clusterId == null || !clusterIds.contains(node.clusterId))) {
      return false;
    }
    if (conflictsOnly && !conflictingNodeIds.contains(node.id)) return false;
    if (unverifiedOnly &&
        node.kind != EvidenceNodeKind.hypothesis &&
        node.verdict != EvidenceVerdict.unverified) {
      return false;
    }
    if (unsourcedOnly && node.hasSource) return false;
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final haystacks = [
        node.title,
        node.subtitle,
        node.body,
        node.snippet,
        node.speaker,
        node.ref,
      ];
      if (!haystacks.any((h) => h.toLowerCase().contains(q))) return false;
    }
    return true;
  }

  Set<String> matchingNodeIds(
    EvidenceBoardSnapshot snapshot, {
    Set<String> conflictingNodeIds = const {},
  }) =>
      {
        for (final node in snapshot.nodes)
          if (matchesNode(node, conflictingNodeIds: conflictingNodeIds))
            node.id,
      };

  EvidenceFilterState copyWith({
    String? query,
    Set<EvidenceNodeKind>? kinds,
    Set<EvidenceVerdict>? verdicts,
    Set<String>? clusterIds,
    bool? conflictsOnly,
    bool? unverifiedOnly,
    bool? unsourcedOnly,
  }) =>
      EvidenceFilterState(
        query: query ?? this.query,
        kinds: kinds ?? this.kinds,
        verdicts: verdicts ?? this.verdicts,
        clusterIds: clusterIds ?? this.clusterIds,
        conflictsOnly: conflictsOnly ?? this.conflictsOnly,
        unverifiedOnly: unverifiedOnly ?? this.unverifiedOnly,
        unsourcedOnly: unsourcedOnly ?? this.unsourcedOnly,
      );
}

DateTime _parseTimestamp(Object? value, DateTime fallback) {
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  return fallback;
}

List<String> _decodeStringList(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    return _castStringList(decoded);
  } catch (_) {
    return const [];
  }
}

List<String> _castStringList(Object? value) {
  if (value is! List<Object?>) return const [];
  return [
    for (final item in value)
      if (item is String && item.isNotEmpty) item,
  ];
}
