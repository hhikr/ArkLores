/// Structured Markdown exporter and copyright-safe `.arkboard.json` v1
/// serializer/deserializer for the Evidence Board.
///
/// Strict copyright boundary:
/// - NEVER embeds portrait/CG binary bytes or `data:` image URIs (only
///   canonical IDs like `char_002_amiya_1#5$1`).
/// - NEVER embeds full bundled material (`material:terra...`) text — trims all
///   snippets to <= [arkboardMaxSnippetLength] chars (<= 120 chars for bundled
///   materials).
library;

import 'dart:convert';

import 'evidence_board_models.dart';
import 'evidence_consistency.dart';

/// Current `.arkboard.json` wire schema version.
const int arkboardSchemaVersion = 1;

/// Maximum snippet length permitted inside `.arkboard.json` exports.
const int arkboardMaxSnippetLength = 240;

/// Stricter snippet limit for bundled copyright-protected materials (`terra`).
const int arkboardBundledMaterialSnippetLength = 120;

final RegExp _dataUriPattern = RegExp(
  r'data:[a-zA-Z0-9/+.-]+;base64,[A-Za-z0-9+/=]+',
  caseSensitive: false,
);

/// Exports [snapshot] as structured Markdown suitable for clipboard sharing,
/// `.md` file export, or saving into "我的资料" (`UserDataStore.saveMaterial`).
String exportBoardToMarkdown(EvidenceBoardSnapshot snapshot) {
  final buf = StringBuffer()..writeln('# ${snapshot.board.title}');
  if (snapshot.board.subtitle.trim().isNotEmpty) {
    buf.writeln('> ${snapshot.board.subtitle.trim()}');
  }
  buf
    ..writeln()
    ..writeln(
      '- 节点：${snapshot.nodes.length} · 连线：${snapshot.edges.length} · 分镜：${snapshot.steps.length}',
    )
    ..writeln();

  final groupedIds = <String>{};

  void writeNode(EvidenceNode node) {
    final badges = <String>[
      _kindLabel(node.kind),
      if (node.kind == EvidenceNodeKind.conclusion ||
          node.kind == EvidenceNodeKind.hypothesis)
        _verdictLabel(node.verdict),
      if (node.hasYear) _yearLabel(node),
      if (node.isParallel) '平行世界',
      if (!node.isPlaced) '待布证',
    ];
    buf.writeln('### ${node.title}（${badges.join(' / ')}）');
    if (node.speaker.trim().isNotEmpty) {
      buf.writeln('- 说话人：${node.speaker.trim()}');
    }
    if (node.ref.trim().isNotEmpty) {
      final range = node.lineRangeLabel;
      final suffix = range.isEmpty ? '' : ' · $range';
      buf.writeln('- 出处：`${node.ref.trim()}`$suffix');
    }
    if (node.snippet.trim().isNotEmpty) {
      for (final line in node.snippet.trim().split('\n')) {
        buf.writeln('> $line');
      }
    }
    if (node.body.trim().isNotEmpty) {
      buf.writeln();
      buf.writeln(node.body.trim());
    }
    buf.writeln();
  }

  for (final cluster in snapshot.clusters) {
    final members = snapshot.nodesInCluster(cluster.id);
    if (members.isEmpty) continue;
    buf.writeln('## ${cluster.title}');
    if (cluster.subtitle.trim().isNotEmpty) {
      buf.writeln('*${cluster.subtitle.trim()}*');
      buf.writeln();
    }
    for (final node in members) {
      groupedIds.add(node.id);
      writeNode(node);
    }
  }

  final unclustered = [
    for (final node in snapshot.nodes)
      if (!groupedIds.contains(node.id)) node,
  ];
  if (unclustered.isNotEmpty) {
    buf.writeln(snapshot.clusters.isEmpty ? '## 证据与推论' : '## 未分组节点');
    buf.writeln();
    for (final node in unclustered) {
      writeNode(node);
    }
  }

  if (snapshot.edges.isNotEmpty) {
    final nodesById = snapshot.nodesById;
    buf
      ..writeln('## 关系链路')
      ..writeln();
    for (final edge in snapshot.edges) {
      final fromTitle = nodesById[edge.fromNodeId]?.title ?? edge.fromNodeId;
      final toTitle = nodesById[edge.toNodeId]?.title ?? edge.toNodeId;
      final labelPart =
          edge.label.trim().isEmpty ? '' : '（${edge.label.trim()}）';
      final groundedTag = edge.effectiveGrounded(nodesById[edge.fromNodeId])
          ? ''
          : ' [待补证]';
      buf.writeln(
        '- $fromTitle —[${_edgeLabel(edge.kind)}$labelPart]→ $toTitle$groundedTag',
      );
    }
    buf.writeln();
  }

  final warnings = detectContradictions(snapshot);
  if (warnings.isNotEmpty) {
    buf
      ..writeln('## 时间线与世界线预警')
      ..writeln();
    for (final w in warnings) {
      buf.writeln('- **${w.summary}**：${w.detail}');
    }
    buf
      ..writeln()
      ..writeln('> $terraTimelineDisclaimer')
      ..writeln();
  }

  final refs = <String>{
    for (final node in snapshot.nodes)
      if (node.ref.trim().isNotEmpty)
        node.lineRangeLabel.isEmpty
            ? node.ref.trim()
            : '${node.ref.trim()} (${node.lineRangeLabel})',
  };
  if (refs.isNotEmpty) {
    buf
      ..writeln('## 完整出处索引')
      ..writeln();
    for (final ref in refs) {
      buf.writeln('- `$ref`');
    }
    buf.writeln();
  }

  return buf.toString().trimRight();
}

/// Serializes [snapshot] into a lightweight, copyright-safe `.arkboard.json` v1
/// payload (topology, canonical IDs, refs, and short snippets only).
String exportBoardToArkboardJson(EvidenceBoardSnapshot snapshot) {
  final sanitizedNodes = [
    for (final node in snapshot.nodes) _sanitizeNodeForShare(node).toJson(),
  ];

  final payload = <String, Object?>{
    'schema_version': arkboardSchemaVersion,
    'format': 'arkboard',
    'exported_at': DateTime.now().toUtc().toIso8601String(),
    'board': snapshot.board.toJson(),
    'clusters': [for (final c in snapshot.clusters) c.toJson()],
    'nodes': sanitizedNodes,
    'edges': [for (final e in snapshot.edges) e.toJson()],
    'steps': [for (final s in snapshot.steps) s.toJson()],
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

/// Parses and validates a `.arkboard.json` payload, remapping all entity IDs to
/// fresh collision-free IDs while preserving full cluster/node/edge/step
/// topology.
EvidenceBoardSnapshot importBoardFromArkboardJson(
  String jsonStr, {
  DateTime? now,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonStr);
  } on FormatException catch (e) {
    throw FormatException('Invalid .arkboard.json syntax: ${e.message}');
  }

  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Root of .arkboard.json must be a JSON object.');
  }

  final rawSchemaVersion = decoded['schema_version'];
  final int? schemaVersion;
  if (rawSchemaVersion is int) {
    schemaVersion = rawSchemaVersion;
  } else if (rawSchemaVersion is num &&
      rawSchemaVersion.isFinite &&
      rawSchemaVersion == rawSchemaVersion.truncateToDouble()) {
    schemaVersion = rawSchemaVersion.toInt();
  } else {
    schemaVersion = null;
  }
  if (schemaVersion != arkboardSchemaVersion) {
    throw FormatException(
      'Unsupported .arkboard.json schema_version: $rawSchemaVersion '
      '(expected $arkboardSchemaVersion).',
    );
  }

  _expectOptionalString(decoded, 'format', 'root');
  _expectOptionalTimestamp(decoded, 'exported_at', 'root');

  final boardMap = decoded['board'];
  if (boardMap is! Map<String, Object?>) {
    throw const FormatException('Missing required "board" object.');
  }
  _validateBoardJson(boardMap);

  final ts = now ?? DateTime.now();
  final newBoardId = generateEvidenceId('eb');
  final parsedBoard = EvidenceBoard.fromJson(boardMap, now: ts).copyWith(
    id: newBoardId,
    createdAt: ts,
    updatedAt: ts,
  );

  final clusterIdMap = <String, String>{};
  final clusters = <EvidenceCluster>[];
  final rawClusters = _expectOptionalObjectList(decoded, 'clusters');
  for (var i = 0; i < rawClusters.length; i++) {
    final item = rawClusters[i];
    _validateClusterJson(item, 'clusters[$i]');
    final parsed = EvidenceCluster.fromJson(
      item,
      boardId: newBoardId,
      now: ts,
    );
    final freshId = generateEvidenceId('ec');
    clusterIdMap[parsed.id] = freshId;
    clusters.add(
      parsed.copyWith(
        id: freshId,
        boardId: newBoardId,
        sortOrder: i,
        updatedAt: ts,
      ),
    );
  }

  final nodeIdMap = <String, String>{};
  final nodes = <EvidenceNode>[];
  final rawNodes = _expectOptionalObjectList(decoded, 'nodes');
  for (var i = 0; i < rawNodes.length; i++) {
    final item = rawNodes[i];
    _validateNodeJson(item, 'nodes[$i]');
    final parsed = EvidenceNode.fromJson(
      item,
      boardId: newBoardId,
      now: ts,
    );
    final freshId = generateEvidenceId('en');
    nodeIdMap[parsed.id] = freshId;
    final remappedCluster =
        parsed.clusterId == null ? null : clusterIdMap[parsed.clusterId!];
    final sanitized = _sanitizeNodeForShare(
      parsed.copyWith(
        id: freshId,
        boardId: newBoardId,
        clusterId: remappedCluster,
        sortOrder: i,
        updatedAt: ts,
      ),
    );
    nodes.add(sanitized);
  }

  final edgeIdMap = <String, String>{};
  final edges = <EvidenceEdge>[];
  final rawEdges = _expectOptionalObjectList(decoded, 'edges');
  for (var i = 0; i < rawEdges.length; i++) {
    final item = rawEdges[i];
    _validateEdgeJson(item, 'edges[$i]');
    final parsed = EvidenceEdge.fromJson(
      item,
      boardId: newBoardId,
      now: ts,
    );
    final fromId = nodeIdMap[parsed.fromNodeId];
    final toId = nodeIdMap[parsed.toNodeId];
    if (fromId == null || toId == null) continue;
    final freshId = generateEvidenceId('ee');
    edgeIdMap[parsed.id] = freshId;
    edges.add(
      parsed.copyWith(
        id: freshId,
        boardId: newBoardId,
        fromNodeId: fromId,
        toNodeId: toId,
        sortOrder: i,
        createdAt: ts,
      ),
    );
  }

  final steps = <EvidenceStep>[];
  final rawSteps = _expectOptionalObjectList(decoded, 'steps');
  for (var i = 0; i < rawSteps.length; i++) {
    final item = rawSteps[i];
    _validateStepJson(item, 'steps[$i]');
    final parsed = EvidenceStep.fromJson(item, boardId: newBoardId);
    final mappedNodes = [
      for (final id in parsed.targetNodeIds)
        if (nodeIdMap.containsKey(id)) nodeIdMap[id]!,
    ];
    final mappedEdges = [
      for (final id in parsed.targetEdgeIds)
        if (edgeIdMap.containsKey(id)) edgeIdMap[id]!,
    ];
    final mappedFrom = parsed.transformFromId == null
        ? null
        : nodeIdMap[parsed.transformFromId!];
    final mappedTo = parsed.transformToId == null
        ? null
        : nodeIdMap[parsed.transformToId!];
    steps.add(
      parsed.copyWith(
        id: generateEvidenceId('es'),
        boardId: newBoardId,
        stepIndex: i,
        targetNodeIds: mappedNodes,
        targetEdgeIds: mappedEdges,
        transformFromId: mappedFrom,
        transformToId: mappedTo,
      ),
    );
  }

  return EvidenceBoardSnapshot(
    board: parsedBoard,
    clusters: clusters,
    nodes: nodes,
    edges: edges,
    steps: steps,
  );
}

const int _maxEpochMs = 8640000000000000;

List<Map<String, Object?>> _expectOptionalObjectList(
  Map<String, Object?> root,
  String field,
) {
  final raw = root[field];
  if (raw == null) return const [];
  if (raw is! List<Object?>) {
    throw FormatException('Field "$field" must be a JSON array.');
  }
  final result = <Map<String, Object?>>[];
  for (var i = 0; i < raw.length; i++) {
    final item = raw[i];
    if (item is! Map<String, Object?>) {
      throw FormatException('Item at "$field[$i]" must be a JSON object.');
    }
    result.add(item);
  }
  return result;
}

void _expectOptionalString(
  Map<String, Object?> map,
  String key,
  String context,
) {
  final value = map[key];
  if (value != null && value is! String) {
    throw FormatException('Field "$context.$key" must be a string.');
  }
}

void _expectOptionalNum(
  Map<String, Object?> map,
  String key,
  String context,
) {
  final value = map[key];
  if (value == null) return;
  if (value is! num || !value.isFinite) {
    throw FormatException('Field "$context.$key" must be a finite number.');
  }
}

void _expectOptionalBoolFlag(
  Map<String, Object?> map,
  String key,
  String context,
) {
  final value = map[key];
  if (value == null) return;
  if (value is! bool && value != 0 && value != 1) {
    throw FormatException('Field "$context.$key" must be a boolean.');
  }
}

void _expectOptionalTimestamp(
  Map<String, Object?> map,
  String key,
  String context,
) {
  final value = map[key];
  if (value == null) return;
  if (value is num) {
    if (!value.isFinite || value < -_maxEpochMs || value > _maxEpochMs) {
      throw FormatException('Field "$context.$key" has an out-of-range timestamp.');
    }
    return;
  }
  if (value is String) return;
  throw FormatException('Field "$context.$key" must be a timestamp string or epoch ms.');
}

void _expectOptionalStringList(
  Map<String, Object?> map,
  String key,
  String context,
) {
  final value = map[key];
  if (value == null) return;
  if (value is! List<Object?>) {
    throw FormatException('Field "$context.$key" must be a JSON array of strings.');
  }
  for (var i = 0; i < value.length; i++) {
    if (value[i] is! String) {
      throw FormatException('Item at "$context.$key[$i]" must be a string.');
    }
  }
}

const int _maxArkboardHexCoord = 10000;

void _expectOptionalHexCoord(
  Map<String, Object?> map,
  String key,
  String context,
) {
  _expectOptionalNum(map, key, context);
  final value = map[key];
  if (value is num &&
      (value < -_maxArkboardHexCoord || value > _maxArkboardHexCoord)) {
    throw FormatException(
      'Field "$context.$key" is out of allowed hex range '
      '[-$_maxArkboardHexCoord, $_maxArkboardHexCoord].',
    );
  }
}

void _validateBoardJson(Map<String, Object?> map) {
  for (final key in const ['id', 'title', 'subtitle', 'game_scope', 'auto_flow']) {
    _expectOptionalString(map, key, 'board');
  }
  _expectOptionalTimestamp(map, 'created_at', 'board');
  _expectOptionalTimestamp(map, 'updated_at', 'board');
}

void _validateClusterJson(Map<String, Object?> map, String context) {
  for (final key in const ['id', 'title', 'subtitle']) {
    _expectOptionalString(map, key, context);
  }
  for (final key in const ['pattern_index', 'sort_order']) {
    _expectOptionalNum(map, key, context);
  }
  for (final key in const ['hex_q', 'hex_r']) {
    _expectOptionalHexCoord(map, key, context);
  }
  _expectOptionalBoolFlag(map, 'is_collapsed', context);
}

void _validateNodeJson(Map<String, Object?> map, String context) {
  for (final key in const [
    'id',
    'cluster_id',
    'kind',
    'title',
    'subtitle',
    'body',
    'ref',
    'snippet',
    'speaker',
    'portrait_id',
    'art_id',
    'art_category',
    'timeline_event_id',
    'verdict',
  ]) {
    _expectOptionalString(map, key, context);
  }
  for (final key in const [
    'line_start',
    'line_end',
    'year_from',
    'year_to',
    'required_clues',
    'sort_order',
  ]) {
    _expectOptionalNum(map, key, context);
  }
  for (final key in const ['hex_q', 'hex_r']) {
    _expectOptionalHexCoord(map, key, context);
  }
  _expectOptionalBoolFlag(map, 'is_parallel', context);
  _expectOptionalBoolFlag(map, 'is_placed', context);
  _expectOptionalTimestamp(map, 'created_at', context);
  _expectOptionalTimestamp(map, 'updated_at', context);
}

void _validateEdgeJson(Map<String, Object?> map, String context) {
  for (final key in const ['id', 'from_node_id', 'to_node_id', 'kind', 'label']) {
    _expectOptionalString(map, key, context);
  }
  _expectOptionalBoolFlag(map, 'is_grounded', context);
  _expectOptionalNum(map, 'sort_order', context);
}

void _validateStepJson(Map<String, Object?> map, String context) {
  for (final key in const [
    'id',
    'action',
    'caption',
    'transform_from_id',
    'transform_to_id',
  ]) {
    _expectOptionalString(map, key, context);
  }
  for (final key in const [
    'step_index',
    'duration_ms',
    'camera_scale',
    'lag_ms',
  ]) {
    _expectOptionalNum(map, key, context);
  }
  for (final key in const ['camera_target_q', 'camera_target_r']) {
    _expectOptionalHexCoord(map, key, context);
  }
  _expectOptionalStringList(map, 'target_node_ids', context);
  _expectOptionalStringList(map, 'target_edge_ids', context);
}

EvidenceNode _sanitizeNodeForShare(EvidenceNode node) {
  final cleanRef = node.ref.trim();
  final isBundledTerra = cleanRef.toLowerCase().startsWith('material:terra');
  final snippetCap = isBundledTerra
      ? arkboardBundledMaterialSnippetLength
      : arkboardMaxSnippetLength;

  final cleanSnippet = _trimTo(_stripDataUris(node.snippet.trim()), snippetCap);
  final cleanBody = _stripDataUris(node.body);
  final cleanPortrait = _sanitizeCanonicalId(node.portraitId);
  final cleanArt = _sanitizeCanonicalId(node.artId);

  return node.copyWith(
    snippet: cleanSnippet,
    body: cleanBody,
    portraitId: cleanPortrait,
    artId: cleanArt,
  );
}

String _sanitizeCanonicalId(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '';
  if (_dataUriPattern.hasMatch(trimmed)) return '';
  if (trimmed.length > 160 || trimmed.contains('\n')) return '';
  return trimmed;
}

String _stripDataUris(String text) =>
    text.replaceAll(_dataUriPattern, '').trim();

String _trimTo(String text, int maxLen) =>
    text.length <= maxLen ? text : text.substring(0, maxLen);

String _kindLabel(EvidenceNodeKind kind) => switch (kind) {
      EvidenceNodeKind.quote => '引文',
      EvidenceNodeKind.character => '人物',
      EvidenceNodeKind.cg => 'CG/场景',
      EvidenceNodeKind.timeline => '年表',
      EvidenceNodeKind.hypothesis => '假说 ???',
      EvidenceNodeKind.conclusion => '结论',
    };

String _verdictLabel(EvidenceVerdict verdict) => switch (verdict) {
      EvidenceVerdict.unverified => '待证实',
      EvidenceVerdict.verified => '成立',
      EvidenceVerdict.disputed => '存疑',
      EvidenceVerdict.refuted => '已证伪',
    };

String _edgeLabel(EvidenceEdgeKind kind) => switch (kind) {
      EvidenceEdgeKind.supports => '佐证',
      EvidenceEdgeKind.timeline => '时序',
      EvidenceEdgeKind.contradicts => '冲突',
      EvidenceEdgeKind.identity => '同一人',
      EvidenceEdgeKind.hypothesis => '待证',
    };

String _yearLabel(EvidenceNode node) {
  if (node.yearFrom != null &&
      node.yearTo != null &&
      node.yearFrom != node.yearTo) {
    return '${node.yearFrom}–${node.yearTo} 年';
  }
  return '${node.yearFrom ?? node.yearTo} 年';
}
