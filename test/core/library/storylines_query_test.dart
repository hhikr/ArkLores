import 'package:arklores/core/gamedata/build/gamedata_schema.dart';
import 'package:arklores/core/gamedata/storylines.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late Database db;

  Future<void> addCollection(
    String id,
    String kind,
    String name, {
    int? startTime,
    int sortKey = 0,
  }) async {
    await db.insert('collections', {
      'id': id,
      'kind': kind,
      'name': name,
      'start_time': startTime,
      'sort_key': sortKey,
    });
    await db.insert('entries', {
      'id': 'story:$id/01',
      'type': 'story',
      'name': '$name 第一幕',
      'collection_id': id,
      'raw_id': '$id/01',
      'sort_key': 1,
    });
  }

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await createGamedataSchema(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('legacy branchline collections merge into sidestory shelf & search',
      () async {
    await addCollection('act_ss', 'sidestory', '支线甲', startTime: 2000);
    await addCollection('act_bl', 'branchline', '旧插曲乙', startTime: 1000);
    await addCollection('act_mn', 'ministory', '短篇丙', startTime: 1500);

    final summaries = await shelfSummaries(db);
    expect(summaries.map((s) => s.kind), ['sidestory', 'ministory']);
    expect(
      summaries.firstWhere((s) => s.kind == 'sidestory').collections,
      2,
    );

    final cols = await collectionsOfKind(db, 'sidestory');
    expect(cols.map((c) => c.id), ['act_ss', 'act_bl']);

    final search = await searchLibraryIn(
      db,
      '旧插曲乙',
      scope: shelfScope('sidestory'),
    );
    expect(search.collections.map((c) => c.id), ['act_bl']);
  });

  test('sideStoryStorylines returns empty when storylines tables are absent',
      () async {
    await addCollection('act_ss', 'sidestory', '支线甲', startTime: 2000);
    expect(await sideStoryStorylines(db), isEmpty);
  });

  test('sideStoryStorylines groups arcs, keeps BEFORE/AFTER links, adds fallback',
      () async {
    await addCollection('main_7', 'main', '第七章', startTime: 100);
    await addCollection('act_1', 'branchline', '故事一', startTime: 1000);
    await addCollection('act_2', 'sidestory', '故事二', startTime: 2000);
    await addCollection('act_m1', 'ministory', '过渡短篇', startTime: 1500);
    await addCollection('act_solo_late', 'sidestory', '独立晚篇', startTime: 4000);
    await addCollection('act_solo_early', 'sidestory', '独立早篇', startTime: 3000);

    await writeStorylines(
      db,
      const ParsedStorylines(
        storylines: [
          StorylineRecord(
            id: 'mainLine',
            name: '主线曲谱',
            type: 'CONTINUE',
            sortOrder: 0,
          ),
          StorylineRecord(
            id: 'ssLine_1',
            name: '核心线',
            type: 'CONTINUE',
            sortOrder: 1,
          ),
        ],
        nodes: [
          StorylineNodeRecord(
            storylineId: 'mainLine',
            locationId: 'm_1',
            collectionId: 'main_7',
            nodeType: 'STORY_SET',
            storySetType: 'MAINLINE',
            sortOrder: 10,
          ),
          StorylineNodeRecord(
            storylineId: 'ssLine_1',
            locationId: 's_1',
            collectionId: 'act_1',
            nodeType: 'STORY_SET',
            storySetType: 'SS',
            sortOrder: 10,
          ),
          StorylineNodeRecord(
            storylineId: 'ssLine_1',
            locationId: 's_1_after',
            collectionId: 'main_7',
            nodeType: 'AFTER',
            storySetType: 'MAINLINE',
            sortOrder: 11,
          ),
          StorylineNodeRecord(
            storylineId: 'ssLine_1',
            locationId: 's_m1',
            collectionId: 'act_m1',
            nodeType: 'STORY_SET',
            storySetType: 'COLLECT',
            sortOrder: 15,
          ),
          StorylineNodeRecord(
            storylineId: 'ssLine_1',
            locationId: 's_2',
            collectionId: 'act_2',
            nodeType: 'STORY_SET',
            storySetType: 'SS',
            sortOrder: 20,
          ),
        ],
      ),
    );

    final groups = await sideStoryStorylines(db);
    // Mainline storyline is excluded; ssLine_1 + fallback bucket remain.
    expect(groups.length, 2);
    expect(groups[0].id, 'ssLine_1');
    expect(groups[0].isFallback, isFalse);
    expect(
      groups[0].nodes.map((n) => (n.collection.id, n.nodeType)),
      [
        ('act_1', 'STORY_SET'),
        ('main_7', 'AFTER'),
        ('act_m1', 'STORY_SET'),
        ('act_2', 'STORY_SET'),
      ],
    );

    // Fallback bucket holds unassigned SideStories sorted earliest -> latest.
    expect(groups[1].isFallback, isTrue);
    expect(
      groups[1].primaryCollections.map((c) => c.id),
      ['act_solo_early', 'act_solo_late'],
    );
  });
}
