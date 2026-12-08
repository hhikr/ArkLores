import 'dart:convert';
import 'dart:io';

import 'package:arklores/core/gamedata/build/gamedata_schema.dart';
import 'package:arklores/core/gamedata/build/storyline_importer.dart';
import 'package:arklores/core/gamedata/storylines.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('parseStorylinesTable', () {
    test('parses storylines, locations, BEFORE/AFTER links, and skips splits',
        () {
      final table = <String, dynamic>{
        'storylines': {
          'line_b': {
            'storylineId': 'line_b',
            'storylineName': '第二线',
            'storylineType': 'DISCRETE',
            'sortId': 2,
            'storylineLogoId': 'logo_b',
            'locations': {
              'loc_b_pre': {
                'locationId': 'loc_b_pre',
                'locationType': 'BEFORE',
                'sortId': 19,
                'relevantStorySetId': 'set_main_1',
              },
              'loc_b_1': {
                'locationId': 'loc_b_1',
                'locationType': 'STORY_SET',
                'sortId': 20,
                'relevantStorySetId': 'set_ss_2',
              },
            },
          },
          'line_a': {
            'storylineId': 'line_a',
            'storylineName': '第一线',
            'storylineType': 'CONTINUE',
            'sortId': 1,
            'locations': {
              'loc_split': {
                'locationId': 'loc_split',
                'locationType': 'MAINLINE_SPLIT',
                'sortId': 5,
                'relevantStorySetId': null,
              },
              'loc_a_2': {
                'locationId': 'loc_a_2',
                'locationType': 'AFTER',
                'sortId': 20,
                'relevantStorySetId': 'set_main_ep15',
              },
              'loc_a_1': {
                'locationId': 'loc_a_1',
                'locationType': 'STORY_SET',
                'sortId': 10,
                'relevantStorySetId': 'set_ss_1',
              },
            },
          },
        },
        'storylineStorySets': {
          'set_main_1': {
            'storySetId': 'set_main_1',
            'storySetType': 'MAINLINE',
            'relevantActivityId': null,
            'mainlineData': {'zoneId': 'main_1'},
          },
          'set_main_ep15': {
            'storySetId': 'set_main_ep15',
            'storySetType': 'MAINLINE',
            'relevantActivityId': 'act_ep15',
            'mainlineData': {'zoneId': null},
          },
          'set_ss_1': {
            'storySetId': 'set_ss_1',
            'storySetType': 'SS',
            'relevantActivityId': 'act_s1',
          },
          'set_ss_2': {
            'storySetId': 'set_ss_2',
            'storySetType': 'SS',
            'relevantActivityId': 'act_s2',
          },
        },
      };

      final parsed = parseStorylinesTable(
        table,
        mainlineIdByActivity: const {'act_ep15': 'main_15'},
      );

      expect(parsed.storylines.map((s) => s.id), ['line_a', 'line_b']);
      expect(parsed.storylines.first.isContinuous, isTrue);
      expect(parsed.storylines.last.isContinuous, isFalse);

      final aNodes =
          parsed.nodes.where((n) => n.storylineId == 'line_a').toList();
      expect(aNodes.map((n) => n.locationId), ['loc_a_1', 'loc_a_2']);
      expect(aNodes[0].collectionId, 'act_s1');
      expect(aNodes[0].isPrimary, isTrue);
      expect(aNodes[1].collectionId, 'main_15');
      expect(aNodes[1].isAfter, isTrue);

      final bNodes =
          parsed.nodes.where((n) => n.storylineId == 'line_b').toList();
      expect(bNodes.map((n) => n.collectionId), ['main_1', 'act_s2']);
      expect(bNodes[0].isBefore, isTrue);
    });
  });

  group('importStorylines', () {
    late Directory tmp;
    late Database db;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('arklores_storylines_test_');
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await createGamedataSchema(db);
    });

    tearDown(() async {
      await db.close();
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('imports stage_table.json and resolves mainline activity by name',
        () async {
      await db.insert('collections', {
        'id': 'main_15',
        'kind': 'main',
        'name': '测试主线章',
        'sort_key': 15,
      });
      await db.insert('collections', {
        'id': 'act_alpha',
        'kind': 'sidestory',
        'name': '测试支线甲',
        'sort_key': 1,
      });

      final excelDir = Directory(p.join(tmp.path, 'zh_CN', 'gamedata', 'excel'));
      await excelDir.create(recursive: true);
      await File(p.join(excelDir.path, 'activity_table.json')).writeAsString(
        jsonEncode({
          'basicInfo': {
            'act2mainss': {'name': '测试主线章'},
          },
        }),
      );
      await File(p.join(excelDir.path, 'stage_table.json')).writeAsString(
        jsonEncode({
          'storylines': {
            'ssLine_test': {
              'storylineId': 'ssLine_test',
              'storylineName': '测试故事线',
              'storylineType': 'CONTINUE',
              'sortId': 1,
              'locations': {
                'l1': {
                  'locationId': 'l1',
                  'locationType': 'STORY_SET',
                  'sortId': 10,
                  'relevantStorySetId': 'set_a',
                },
                'l2': {
                  'locationId': 'l2',
                  'locationType': 'AFTER',
                  'sortId': 11,
                  'relevantStorySetId': 'set_m15',
                },
              },
            },
          },
          'storylineStorySets': {
            'set_a': {
              'storySetId': 'set_a',
              'storySetType': 'SS',
              'relevantActivityId': 'act_alpha',
            },
            'set_m15': {
              'storySetId': 'set_m15',
              'storySetType': 'MAINLINE',
              'relevantActivityId': 'act2mainss',
              'mainlineData': {'zoneId': null},
            },
          },
        }),
      );

      final result = await importStorylines(db, tmp);
      expect(result, isNotNull);
      expect(result!.storylines, 1);
      expect(result.nodes, 2);
      expect(result.matchedCollections, 2);

      final nodes = await db.query(storylineNodesTable, orderBy: 'sort_order');
      expect(nodes.map((r) => r['collection_id']), ['act_alpha', 'main_15']);
    });

    test('returns null when stage_table.json has no storylines', () async {
      final result = await importStorylines(db, tmp);
      expect(result, isNull);
    });
  });
}
