/// Adds (or replaces) the optional `storylines` and `storyline_nodes` tables
/// of an existing GameData DB in place, and merges any legacy `branchline`
/// collections into `sidestory`, without a full rebuild (story lines, entries
/// and vectors are untouched).
///
/// The source only needs `zh_CN/gamedata/excel/stage_table.json` (and
/// optionally `activity_table.json` / `retro_table.json` for newer mainline
/// activity-to-chapter resolution).
///
/// Usage:
/// ```text
/// dart run tools/build_storylines.dart --db=<path.db> --source=<ArknightsGameData>
/// ```
library;

import 'dart:io';

import 'package:arklores/core/gamedata/build/storyline_importer.dart';
import 'package:arklores/core/gamedata/storylines.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main(List<String> args) async {
  String? dbPath;
  String? source;
  for (final arg in args) {
    if (arg.startsWith('--db=')) dbPath = arg.substring(5);
    if (arg.startsWith('--source=')) source = arg.substring(9);
    if (arg == '--help' || arg == '-h') {
      stdout.writeln(
        'dart run tools/build_storylines.dart --db=<db> --source=<ArknightsGameData>',
      );
      return;
    }
  }
  if (dbPath == null || source == null) {
    stderr.writeln('Missing --db or --source (see --help).');
    exit(64);
  }
  if (!File(dbPath).existsSync()) {
    stderr.writeln('DB not found: $dbPath');
    exit(66);
  }
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(File(dbPath).absolute.path);
  try {
    final merged = await db.rawUpdate(
      "UPDATE collections SET kind = 'sidestory' WHERE kind = 'branchline'",
    );
    final result = await db.transaction(
      (txn) => importStorylines(txn, Directory(source!)),
    );
    if (result == null) {
      stderr.writeln(
        'storylines not found in $stageTablePath under $source',
      );
      exit(66);
    }
    final head = await Process.run('git', ['-C', source, 'rev-parse', 'HEAD']);
    if (head.exitCode == 0) {
      await db.insert(
        'gamedata_manifest',
        {
          'key': manifestStorylineSourceCommit,
          'value': '${head.stdout}'.trim(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    stdout.writeln(
      'Storylines: ${result.storylines} lines, '
      '${result.nodes} nodes, '
      '${result.matchedCollections} matched collections'
      '${merged > 0 ? ' (merged $merged legacy branchline collections)' : ''}.',
    );
  } finally {
    await db.close();
  }
}
