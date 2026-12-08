/// Builds the optional `storylines` and `storyline_nodes` tables from a source
/// checkout (`zh_CN/gamedata/excel/stage_table.json`). Shared by the full
/// build, the incremental build and `tools/build_storylines.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common/sqlite_api.dart';

import '../storylines.dart';

/// Outcome of a storyline import.
class StorylineImportResult {
  const StorylineImportResult({
    required this.storylines,
    required this.nodes,
    required this.matchedCollections,
  });

  final int storylines;
  final int nodes;
  final int matchedCollections;
}

/// Imports the official storyline tables from [sourceDir] (the directory
/// holding `zh_CN/`). Returns null without touching the DB when
/// `stage_table.json` is missing or has no `storylines` section (older source
/// trees), so any existing data is preserved.
Future<StorylineImportResult?> importStorylines(
  DatabaseExecutor db,
  Directory sourceDir,
) async {
  final stageFile = File(p.join(sourceDir.path, stageTablePath));
  if (!await stageFile.exists()) return null;
  final stageTable = decodeStageTable(await stageFile.readAsString());
  if (stageTable['storylines'] is! Map ||
      (stageTable['storylines'] as Map).isEmpty) {
    return null;
  }

  final mainlineMap = await _buildMainlineActivityMap(db, sourceDir);
  final parsed = parseStorylinesTable(
    stageTable,
    mainlineIdByActivity: mainlineMap,
  );
  if (parsed.storylines.isEmpty) return null;

  await writeStorylines(db, parsed);

  final hasCollections = (await db.rawQuery(
    "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'collections'",
  ))
      .isNotEmpty;
  var matched = 0;
  if (hasCollections) {
    final rows = await db.rawQuery(
      'SELECT COUNT(DISTINCT n.collection_id) AS n '
      'FROM $storylineNodesTable n '
      'WHERE EXISTS (SELECT 1 FROM collections c WHERE c.id = n.collection_id)',
    );
    matched = (rows.first['n'] as num?)?.toInt() ?? 0;
  }

  return StorylineImportResult(
    storylines: parsed.storylines.length,
    nodes: parsed.nodes.length,
    matchedCollections: matched,
  );
}

/// Maps mainline activity ids (whose `mainlineData.zoneId` is null in newer
/// episodes) to their `main_*` collection id by matching official names
/// between `collections` (`kind = 'main'`) and `activity_table.json` /
/// `retro_table.json`.
Future<Map<String, String>> _buildMainlineActivityMap(
  DatabaseExecutor db,
  Directory sourceDir,
) async {
  final hasCollections = (await db.rawQuery(
    "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'collections'",
  ))
      .isNotEmpty;
  if (!hasCollections) return const {};

  final mainByName = <String, String>{};
  for (final r in await db.rawQuery(
    "SELECT id, name FROM collections WHERE kind = 'main' AND name IS NOT NULL",
  )) {
    final name = '${r['name']}'.trim();
    if (name.isNotEmpty) mainByName[name] = '${r['id']}';
  }
  if (mainByName.isEmpty) return const {};

  final map = <String, String>{};
  // 1. Check collections table directly (activity rows with the same name as a
  //    main chapter).
  for (final r in await db.rawQuery(
    "SELECT id, name FROM collections WHERE kind <> 'main' AND name IS NOT NULL",
  )) {
    final name = '${r['name']}'.trim();
    final mainId = mainByName[name];
    if (mainId != null) {
      map['${r['id']}'] = mainId;
    }
  }

  // 2. Check activity_table.json basicInfo for any activity not yet in
  //    collections (e.g. during build before derived rows are rebuilt).
  final actFile = File(p.join(sourceDir.path, activityTablePath));
  if (await actFile.exists()) {
    final decoded = jsonDecode(await actFile.readAsString());
    if (decoded is Map && decoded['basicInfo'] is Map) {
      for (final entry in (decoded['basicInfo'] as Map).entries) {
        final info = entry.value;
        if (info is! Map) continue;
        final name = '${info['name'] ?? ''}'.trim();
        final mainId = mainByName[name];
        if (mainId != null) {
          map.putIfAbsent('${entry.key}', () => mainId);
        }
      }
    }
  }

  // 3. Check retro_table.json retroActList linkedActId as another source.
  final retroFile = File(p.join(sourceDir.path, retroTablePath));
  if (await retroFile.exists()) {
    final decoded = jsonDecode(await retroFile.readAsString());
    if (decoded is Map && decoded['retroActList'] is Map) {
      for (final v in (decoded['retroActList'] as Map).values) {
        if (v is! Map) continue;
        final name = '${v['name'] ?? ''}'.trim();
        final mainId = mainByName[name];
        if (mainId == null) continue;
        final linked = v['linkedActId'];
        if (linked is List) {
          for (final id in linked) {
            final s = '$id'.trim();
            if (s.isNotEmpty) map.putIfAbsent(s, () => mainId);
          }
        }
      }
    }
  }

  return map;
}
