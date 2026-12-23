/// Official Arknights storylines (曲谱 / 乐章) extracted from
/// `zh_CN/gamedata/excel/stage_table.json` (`storylines`,
/// `storylineStorySets`).
///
/// Stored as two optional SQLite tables (`storylines`, `storyline_nodes`):
/// - Older databases without these tables remain valid schema-5 databases;
/// - Older app versions ignore these tables;
/// - Recomputing vectors/embeddings is never required.
///
/// Pure Dart (`sqflite_common`) so the app, the in-app builder and desktop
/// tools share it.
library;

import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

const String storylinesTable = 'storylines';
const String storylineNodesTable = 'storyline_nodes';
const String manifestStorylineCount = 'storyline_count';
const String manifestStorylineSourceCommit = 'storyline_source_commit';

/// Repo-relative source paths.
const String stageTablePath = 'zh_CN/gamedata/excel/stage_table.json';
const String activityTablePath = 'zh_CN/gamedata/excel/activity_table.json';
const String retroTablePath = 'zh_CN/gamedata/excel/retro_table.json';

const String storylinesDdl = '''
  CREATE TABLE IF NOT EXISTS $storylinesTable (
    id         TEXT PRIMARY KEY,
    name       TEXT NOT NULL,
    type       TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    logo_id    TEXT
  )
''';

const String storylineNodesDdl = '''
  CREATE TABLE IF NOT EXISTS $storylineNodesTable (
    storyline_id   TEXT NOT NULL,
    location_id    TEXT NOT NULL,
    collection_id  TEXT NOT NULL,
    node_type      TEXT NOT NULL,
    story_set_type TEXT NOT NULL,
    sort_order     INTEGER NOT NULL,
    PRIMARY KEY (storyline_id, location_id)
  )
''';

const List<String> storylineIndexes = [
  'CREATE INDEX IF NOT EXISTS idx_storyline_nodes_line '
      'ON $storylineNodesTable(storyline_id, sort_order)',
  'CREATE INDEX IF NOT EXISTS idx_storyline_nodes_collection '
      'ON $storylineNodesTable(collection_id)',
];

/// One official storyline group (乐章).
class StorylineRecord {
  const StorylineRecord({
    required this.id,
    required this.name,
    required this.type,
    required this.sortOrder,
    this.logoId,
  });

  factory StorylineRecord.fromRow(Map<String, Object?> row) => StorylineRecord(
        id: '${row['id']}',
        name: '${row['name']}',
        type: '${row['type']}',
        sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
        logoId: row['logo_id'] as String?,
      );

  final String id;
  final String name;

  /// `CONTINUE` (tight chronological sequence) or `DISCRETE` (standalone
  /// stories grouped by theme).
  final String type;
  final int sortOrder;
  final String? logoId;

  bool get isContinuous => type == 'CONTINUE';

  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'type': type,
        'sort_order': sortOrder,
        'logo_id': logoId,
      };
}

/// One node inside a storyline, referencing a collection in `collections`.
class StorylineNodeRecord {
  const StorylineNodeRecord({
    required this.storylineId,
    required this.locationId,
    required this.collectionId,
    required this.nodeType,
    required this.storySetType,
    required this.sortOrder,
  });

  factory StorylineNodeRecord.fromRow(Map<String, Object?> row) =>
      StorylineNodeRecord(
        storylineId: '${row['storyline_id']}',
        locationId: '${row['location_id']}',
        collectionId: '${row['collection_id']}',
        nodeType: '${row['node_type']}',
        storySetType: '${row['story_set_type']}',
        sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
      );

  final String storylineId;
  final String locationId;
  final String collectionId;

  /// `STORY_SET` (belongs to this storyline), `BEFORE` (external prequel),
  /// or `AFTER` (external sequel).
  final String nodeType;

  /// `MAINLINE`, `SS`, or `COLLECT`.
  final String storySetType;
  final int sortOrder;

  bool get isPrimary => nodeType == 'STORY_SET';
  bool get isBefore => nodeType == 'BEFORE';
  bool get isAfter => nodeType == 'AFTER';

  Map<String, Object?> toRow() => {
        'storyline_id': storylineId,
        'location_id': locationId,
        'collection_id': collectionId,
        'node_type': nodeType,
        'story_set_type': storySetType,
        'sort_order': sortOrder,
      };
}

/// Parsed result from `stage_table.json`.
class ParsedStorylines {
  const ParsedStorylines({
    required this.storylines,
    required this.nodes,
  });

  final List<StorylineRecord> storylines;
  final List<StorylineNodeRecord> nodes;
}

Map<String, dynamic> _asMap(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};

String _str(Object? v) => v == null ? '' : '$v'.trim();

int _intVal(Object? v, [int fallback = 0]) =>
    v is num ? v.toInt() : (int.tryParse('$v') ?? fallback);

/// Decodes `stage_table.json` text into a JSON map.
Map<String, dynamic> decodeStageTable(String rawJson) =>
    _asMap(jsonDecode(rawJson));

/// Parses `storylines` and `storylineStorySets` from a decoded
/// `stage_table.json` map.
///
/// [mainlineIdByActivity] optionally maps a mainline activity id (whose
/// `mainlineData.zoneId` is null in newer episodes) to its `main_*` collection
/// id in `collections`.
ParsedStorylines parseStorylinesTable(
  Map<String, dynamic> stageTable, {
  Map<String, String> mainlineIdByActivity = const {},
}) {
  final rawLines = _asMap(stageTable['storylines']);
  final rawSets = _asMap(stageTable['storylineStorySets']);
  if (rawLines.isEmpty || rawSets.isEmpty) {
    return const ParsedStorylines(storylines: [], nodes: []);
  }

  final storylines = <StorylineRecord>[];
  final nodes = <StorylineNodeRecord>[];

  final sortedLines = rawLines.entries.toList()
    ..sort(
      (a, b) => _intVal(_asMap(a.value)['sortId'])
          .compareTo(_intVal(_asMap(b.value)['sortId'])),
    );

  for (final entry in sortedLines) {
    final sl = _asMap(entry.value);
    final id = _str(sl['storylineId']).isEmpty
        ? entry.key
        : _str(sl['storylineId']);
    final name = _str(sl['storylineName']);
    if (id.isEmpty || name.isEmpty) continue;
    final type = _str(sl['storylineType']).isEmpty
        ? 'CONTINUE'
        : _str(sl['storylineType']);
    final sortOrder = _intVal(sl['sortId']);
    final logoId = _str(sl['storylineLogoId']);

    storylines.add(
      StorylineRecord(
        id: id,
        name: name,
        type: type,
        sortOrder: sortOrder,
        logoId: logoId.isEmpty ? null : logoId,
      ),
    );

    final rawLocs = _asMap(sl['locations']);
    final sortedLocs = rawLocs.entries.toList()
      ..sort(
        (a, b) => _intVal(_asMap(a.value)['sortId'])
            .compareTo(_intVal(_asMap(b.value)['sortId'])),
      );

    for (final locEntry in sortedLocs) {
      final loc = _asMap(locEntry.value);
      final locationType = _str(loc['locationType']);
      if (locationType != 'STORY_SET' &&
          locationType != 'BEFORE' &&
          locationType != 'AFTER') {
        continue;
      }
      final setId = _str(loc['relevantStorySetId']);
      if (setId.isEmpty) continue;
      final storySet = _asMap(rawSets[setId]);
      if (storySet.isEmpty) continue;

      final setType = _str(storySet['storySetType']);
      final collectionId = _resolveCollectionId(
        storySet,
        setType,
        mainlineIdByActivity,
      );
      if (collectionId == null || collectionId.isEmpty) continue;

      final locationId = _str(loc['locationId']).isEmpty
          ? locEntry.key
          : _str(loc['locationId']);
      nodes.add(
        StorylineNodeRecord(
          storylineId: id,
          locationId: locationId,
          collectionId: collectionId,
          nodeType: locationType,
          storySetType: setType.isEmpty ? 'SS' : setType,
          sortOrder: _intVal(loc['sortId']),
        ),
      );
    }
  }

  return ParsedStorylines(storylines: storylines, nodes: nodes);
}

String? _resolveCollectionId(
  Map<String, dynamic> storySet,
  String setType,
  Map<String, String> mainlineIdByActivity,
) {
  final actId = _str(storySet['relevantActivityId']);
  if (setType == 'MAINLINE') {
    final md = _asMap(storySet['mainlineData']);
    final zoneId = _str(md['zoneId']);
    if (zoneId.isNotEmpty) return zoneId;
    if (actId.isNotEmpty) {
      return mainlineIdByActivity[actId] ?? actId;
    }
    return null;
  }
  return actId.isEmpty ? null : actId;
}

/// Replaces `storylines` and `storyline_nodes` in [db] with [parsed].
Future<void> writeStorylines(
  DatabaseExecutor db,
  ParsedStorylines parsed,
) async {
  await db.execute(storylinesDdl);
  await db.execute(storylineNodesDdl);
  for (final sql in storylineIndexes) {
    await db.execute(sql);
  }
  await db.delete(storylineNodesTable);
  await db.delete(storylinesTable);

  final batch = db.batch();
  for (final sl in parsed.storylines) {
    batch.insert(
      storylinesTable,
      sl.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  for (final node in parsed.nodes) {
    batch.insert(
      storylineNodesTable,
      node.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  await batch.commit(noResult: true);

  await db.insert(
    'gamedata_manifest',
    {
      'key': manifestStorylineCount,
      'value': '${parsed.storylines.length}',
    },
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}
