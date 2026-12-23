import 'dart:io';

import 'package:arklores/core/agent/lore_tools.dart';
import 'package:arklores/core/gamedata/build/terra_timeline_importer.dart';
import 'package:arklores/core/gamedata/gamedata_knowledge_store.dart';
import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/gamedata/terra_timeline_source_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/gamedata_fixture.dart';
import '../../support/sqlite.dart';
import '../../support/temp_dir.dart';

/// 2026-11-14: the Terra timeline — parsed from the wiki's markup, written
/// into a knowledge base, read back, and shown by the `timeline` tool. The
/// page below is made up in the wiki's format: the parser knows no event.
const _page = r"""
{{cbox2|lv=1|text=页首说明。}}
{| class="wikitable"
!来源||链接格式
|-
|主线
|<code><nowiki>章节名：[[剧情链接|XX-X 行动前]]</nowiki></code>
|}

==远古==
{|class="wikitable"
|-
!rowspan="2" style="width:130px"|上古时期
|{{并行折叠框|甲国建立<!--编者注释-->|* 第一章 起点：[[1-1 开端/BEG|1-1 行动前]]}}
|-
|{{并行折叠框|乙在{{ruby|远方|Far}}出生<br>后来离开|* 丙：[[丙#档案|档案资料一]]
* [https://example.com/v “一段录音”]}}
|}

==纪元==
===11世纪===
===='''1098 年'''====
{|class="wikitable"
|-
!rowspan="3"|1098 年
（时间未知）
|{{并行折叠框|甲国与丁国交战|* 某活动：[[AB-3 交锋/END|AB-3 行动后]]、[[AB-ST-1_余波/NBT|AB-ST-1]]}}
|-
|{{并行折叠框|甲国与丁国交战|* 另一个故事集：[[XY-ST1 同名/NBT|同名]]}}
|-
!7 月
|{{并行折叠框|{{popup|内容=本条为平行世界内容，与主世界线发展存在差异|mdi=eye-circle}}戊来到甲国|*[[情报处理室#某处|某处]]}}
|}

== 注释与链接 ==
{{并行折叠框|不是事件|* 无}}
""";

void main() {
  group('parseTerraTimeline', () {
    final events = parseTerraTimeline(_page);

    test(
        'takes the events under the headings, skips notes and the format '
        'table', () {
      expect(events.map((e) => e.content), [
        '甲国建立',
        '乙在远方出生\n后来离开',
        '甲国与丁国交战',
        '甲国与丁国交战',
        '戊来到甲国',
      ]);
    });

    test('keeps the era, century, year heading and row label', () {
      expect(events.first.era, '远古');
      expect(events.first.timeLabel, '上古时期');
      expect(events.first.years, isNull);
      final war = events[2];
      expect(war.era, '纪元');
      expect(war.period, '11世纪');
      expect(war.heading, '1098 年');
      // A header cell continued on the next line.
      expect(war.timeLabel, '1098 年 （时间未知）');
      expect(war.years, (from: 1098, to: 1098));
      expect(events.last.timeLabel, '7 月');
    });

    test('marks a parallel world and reads each source link', () {
      expect(events.last.parallel, isTrue);
      expect(events.first.parallel, isFalse);
      expect(events[2].sources.map((s) => (s.label, s.target)), [
        ('某活动：AB-3 行动后', 'AB-3 交锋/END'),
        ('某活动：AB-ST-1', 'AB-ST-1_余波/NBT'),
      ]);
      // A line without "<collection>：" is one source; an external link keeps
      // its label and URL target.
      expect(events[1].sources.map((s) => s.label), ['丙：档案资料一', '“一段录音”']);
      expect(events[1].sources.last.target, 'https://example.com/v');
      expect(events.last.sources.single.label, '某处');
    });

    test('ids come from the text; equal texts are numbered', () {
      final ids = timelineEventIds(events);
      expect(ids.toSet().length, ids.length);
      expect(ids[3], '${ids[2]}-2');
      expect(timelineEventIds(parseTerraTimeline(_page)), ids);
      expect(ids.every(isTerraTimelineRecord), isTrue);
    });
  });

  group('in a knowledge base', () {
    late Directory dir;
    late String path;
    late GameDataKnowledgeStore store;

    setUpAll(useSqfliteFfi);

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('arklores_timeline');
      path = p.join(dir.path, 'kb.db');
      final db = await createGameDataDb(path, catalog: true);
      Future<void> story(String id, String? code, String name, String tag) =>
          db.insert('story_catalog', {
            'story_id': id,
            'collection_id': 'c',
            'collection_name': '集',
            'collection_type': 'ACTIVITY',
            'story_code': code,
            'story_name': name,
            'avg_tag': tag,
            'story_sort': 1,
          });
      await story('s/1-1_beg.txt', '1-1', '开端', '行动前');
      await story('s/1-1_end.txt', '1-1', '开端', '行动后');
      await story('s/ab3_end.txt', 'AB-3', '交锋', '行动后');
      await story('s/abst1.txt', 'AB-ST-1', '余波', '幕间');
      // No level code in the catalog: the wiki's own code cannot be tied.
      await story('s/xy.txt', null, '同名', '幕间');
      final report = await writeTerraTimeline(
        db,
        parseTerraTimeline(_page),
        revision: '42',
      );
      expect(report.events, 5);
      expect(report.storyLinks, 4);
      expect(report.mapped, 3);
      await db.close();
      store = GameDataKnowledgeStore(dbPath: path);
    });

    tearDown(() async {
      await store.close();
      await deleteTempDir(dir);
    });

    test('legacy art keys survive typos, inserts, reorder and reimport',
        () async {
      final db = await databaseFactoryFfi.openDatabase(path);
      try {
        final old = (await loadTerraTimeline(db))!.events;
        final art = {old.first.id: 'chosen background'};
        var page = _page;
        for (final replacement in ['甲国建成', '甲国已建成', '甲国建成']) {
          page = _page.replaceFirst('甲国建立', replacement);
          final rows = parseTerraTimeline(page).reversed.toList();
          rows.insert(
              0,
              ParsedTimelineEvent(
                  era: old.first.era,
                  content: '新增事件',
                  parallel: false,
                  sources: const [],),);
          await writeTerraTimeline(db, rows);
          final updated = (await loadTerraTimeline(db))!.events;
          expect(art[updated.last.id], 'chosen background');
          expect(updated.last.sources.single.storyId, 's/1-1_beg.txt');
          expect(
              updated.skip(1).map((e) => e.id), old.reversed.map((e) => e.id),);
          final ids = updated.map((e) => e.id).toList();
          await writeTerraTimeline(db, rows);
          expect((await loadTerraTimeline(db))!.events.map((e) => e.id), ids);
        }
      } finally {
        await db.close();
      }
    });

    test(
        'ambiguous edits, unrelated replacements and changed sources get fresh IDs',
        () async {
      final old = (await store.terraTimeline())!.events.first;
      ParsedTimelineEvent row(String text, {bool keepSource = true}) =>
          ParsedTimelineEvent(
              era: old.era,
              period: old.period,
              heading: old.heading,
              timeLabel: old.timeLabel,
              parallel: old.parallel,
              content: text,
              sources: [
                if (keepSource)
                  for (final s in old.sources)
                    ParsedTimelineSource(s.label, s.target),
              ],);
      for (final rows in [
        [row('甲国建成'), row('甲国建国')],
        [row('甲国建成', keepSource: false)],
        [row('完全不同的事件')],
      ]) {
        expect(reconcileTimelineIds([old], rows), isNot(contains(old.id)));
      }
    });

    test('a source is tied to a story by code, name and before/after only',
        () async {
      final timeline = (await store.terraTimeline())!;
      expect(timeline.revision, '42');
      expect(timeline.events.first.sources.single.storyId, 's/1-1_beg.txt');
      expect(
        timeline.events[2].sources.map((s) => s.storyId),
        ['s/ab3_end.txt', 's/abst1.txt'],
      );
      expect(timeline.events[3].sources.single.storyId, isNull);
      expect(timeline.events[1].sources.first.storyId, isNull);
    });

    test('an event reads like a record', () async {
      final id = (await store.terraTimeline())!.events.first.id;
      final record = (await store.readRecord(id))!;
      expect(record.category, terraTimelineCategory);
      expect(record.title, '远古 · 上古时期');
      expect(record.content, contains('甲国建立'));
      expect(record.content, contains('s/1-1_beg.txt'));
    });

    test(
        'the tool lists the periods, then events by name or year, and '
        'registers what it shows', () async {
      final seen = SeenLines();
      final tool = TimelineTool(store, seen);
      final periods = await tool.execute({});
      expect(periods, contains('远古 · 2 件'));
      expect(periods, contains('1098 年 · 1098 · 3 件'));
      expect(seen.recordIds, isEmpty);

      final named = await tool.execute({
        'names': ['甲国'],
      });
      expect(named, contains('提到 甲国的事件 4 件'));
      expect(named.indexOf('甲国建立'), lessThan(named.indexOf('戊来到甲国')));
      expect(named, contains('（s/ab3_end.txt）'));
      expect(named, contains('[7 月，平行世界]'));
      expect(seen.recordIds.length, 4);
      expect(seen.recordIds.every(isTerraTimelineRecord), isTrue);

      final year = await tool.execute({'year_from': 1098, 'year_to': 1098});
      expect(year, contains('事件 3 件'));
      expect(year, isNot(contains('甲国建立')));

      final none = await tool.execute({
        'names': ['没有这个人'],
      });
      expect(none, contains('没有提到 没有这个人的事件'));
    });
  });

  test('a knowledge base without the timeline says so', () async {
    useSqfliteFfi();
    final dir = await Directory.systemTemp.createTemp('arklores_timeline0');
    final path = p.join(dir.path, 'kb.db');
    await (await createGameDataDb(path, catalog: true)).close();
    final store = GameDataKnowledgeStore(dbPath: path);
    try {
      expect(await store.terraTimeline(), isNull);
      expect(
        await TimelineTool(store, SeenLines()).execute({}),
        contains('没有泰拉年表'),
      );
    } finally {
      await store.close();
      await deleteTempDir(dir);
    }
  });

  group('TerraTimelineSourceResolver & extended schema', () {
    late Directory dir;
    late String path;

    setUpAll(useSqfliteFfi);

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('arklores_timeline_ext');
      path = p.join(dir.path, 'kb.db');
      final db = await createGameDataDb(path, catalog: true);
      await db.insert('collections', {
        'id': 'main_15',
        'kind': 'main',
        'name': '第十五章 离解复合',
      });
      await db.insert('collections', {
        'id': 'mem_kalts',
        'kind': 'memory',
        'name': '凯尔希',
      });
      await db.insert('collections', {
        'id': 'rogue_1',
        'kind': 'roguelike',
        'name': '傀影与猩红孤钻',
      });
      await db.insert('collections', {
        'id': 'rogue_5',
        'kind': 'roguelike',
        'name': '岁的界园志异',
      });
      await db.insert('collections', {
        'id': 'sandbox_1',
        'kind': 'sandbox',
        'name': '沙中之火',
      });
      await db.insert('collections', {
        'id': 'act3d0',
        'kind': 'sidestory',
        'name': '骑兵与猎人',
      });
      await db.insert('collections', {
        'id': 'act17side',
        'kind': 'sidestory',
        'name': '愚人号',
      });

      await db.insert('story_catalog', {
        'story_id': 'obt/main/level_main_15-17_end.txt',
        'collection_id': 'main_15',
        'collection_name': '第十五章 离解复合',
        'collection_type': 'MAINLINE',
        'story_code': '15-17',
        'story_name': '“她”',
        'avg_tag': '行动后',
        'story_sort': 1,
      });
      await db.insert('story_catalog', {
        'story_id': 'obt/memory/story_kalts_1_1.txt',
        'collection_id': 'mem_kalts',
        'collection_name': '凯尔希',
        'collection_type': 'MEMORY',
        'story_code': null,
        'story_name': '长路至此',
        'avg_tag': '干员密录',
        'story_sort': 1,
      });

      await db.insert('entries', {
        'id': 'operator:char_mon3tr',
        'type': 'operator',
        'name': 'Mon3tr',
      });
      await db.insert('entries', {
        'id': 'operator:char_002_amiya',
        'type': 'operator',
        'name': '阿米娅',
      });
      await db.insert('entries', {
        'id': 'module:uniequip_002_amiya',
        'type': 'module',
        'name': 'DWDB-221E',
      });
      await db.insert('entry_links', {
        'src': 'module:uniequip_002_amiya',
        'relation': 'belongs_to',
        'dst': 'operator:char_002_amiya',
      });
      await db.insert('entries', {
        'id': 'operator_stage:mem_amiya_1',
        'type': 'operator_stage',
        'name': '阿米娅悖论模拟',
      });
      await db.insert('entry_links', {
        'src': 'operator_stage:mem_amiya_1',
        'relation': 'belongs_to',
        'dst': 'operator:char_002_amiya',
      });
      await db.insert('entries', {
        'id': 'roguelike_item:rogue_1/item_180',
        'type': 'roguelike_item',
        'name': '高卢长袍',
        'collection_id': 'rogue_1',
      });
      await db.insert('entries', {
        'id': 'roguelike_ending:rogue_5/end_4',
        'type': 'roguelike_ending',
        'name': '无中生有',
        'collection_id': 'rogue_5',
      });
      await db.insert('entries', {
        'id': 'sandbox_act:sandbox_1/end_3',
        'type': 'sandbox_act',
        'name': '结局3',
        'collection_id': 'sandbox_1',
      });
      await db.insert('entries', {
        'id': 'activity_text:act17side/item_1',
        'type': 'activity_text',
        'name': '随身背包',
        'collection_id': 'act17side',
      });
      await db.close();
    });

    tearDown(() async {
      await deleteTempDir(dir);
    });

    test('resolves all deterministic source kinds without guessing', () async {
      final db = await databaseFactoryFfi.openDatabase(path);
      try {
        final r = await TerraTimelineSourceResolver.load(db);

        final sp2 = r.resolve('第十五章 离解复合：15-17 行动后', '15-17 “她”/END/SP2');
        expect(sp2?.kind, TimelineLinkKind.story);
        expect(sp2?.id, 'obt/main/level_main_15-17_end.txt');

        final mem = r.resolve('凯尔希：干员密录：长路至此', '凯尔希/干员密录/1');
        expect(mem?.kind, TimelineLinkKind.story);
        expect(mem?.id, 'obt/memory/story_kalts_1_1.txt');

        final arch = r.resolve('Mon3tr：档案资料四', 'Mon3tr#干员档案');
        expect(arch?.kind, TimelineLinkKind.entry);
        expect(arch?.id, 'operator:char_mon3tr');
        expect(arch?.anchor, '档案资料四');

        final mod = r.resolve('阿米娅：模组【DWDB-221E】基础信息', '阿米娅#DWDB-221E');
        expect(mod?.kind, TimelineLinkKind.entry);
        expect(mod?.id, 'module:uniequip_002_amiya');

        final paradox = r.resolve('阿米娅：悖论模拟', '阿米娅#悖论模拟');
        expect(paradox?.kind, TimelineLinkKind.entry);
        expect(paradox?.id, 'operator_stage:mem_amiya_1');

        final relic = r.resolve(
          '傀影与猩红孤钻：收藏品：高卢长袍 - 背景介绍',
          '傀影与猩红孤钻/长生者宝盒#180',
        );
        expect(relic?.kind, TimelineLinkKind.entry);
        expect(relic?.id, 'roguelike_item:rogue_1/item_180');

        final rogueEnd = r.resolve('岁的界园志异：结局四 - 无中生有', 'RO5-END-4/NBT');
        expect(rogueEnd?.kind, TimelineLinkKind.entry);
        expect(rogueEnd?.id, 'roguelike_ending:rogue_5/end_4');

        final sandboxEnd = r.resolve('沙中之火：结局3', 'RA-END-3/NBT');
        expect(sandboxEnd?.kind, TimelineLinkKind.entry);
        expect(sandboxEnd?.id, 'sandbox_act:sandbox_1/end_3');

        final intel = r.resolve('骑兵与猎人', '情报处理室#骑兵与猎人');
        expect(intel?.kind, TimelineLinkKind.collection);
        expect(intel?.id, 'act3d0');

        final actText = r.resolve('愚人号：随身背包：染血的纽扣', '愚人号/审判庭纪要#随身背包');
        expect(actText?.kind, TimelineLinkKind.entry);
        expect(actText?.id, 'activity_text:act17side/item_1');

        final dadi1 = r.resolve('大地巡旅：5.17 大炎纵览', '大地巡旅');
        expect(dadi1?.kind, TimelineLinkKind.material);
        expect(dadi1?.id, '5.17 大炎纵览');

        final dadi2 = r.resolve('大地巡旅：附录 泰拉纪年§历法与记年', '大地巡旅');
        expect(dadi2?.kind, TimelineLinkKind.material);
        expect(dadi2?.id, '附录 泰拉纪年');
        expect(dadi2?.anchor, '历法与记年');

        final url =
            r.resolve('追溯泰拉', 'https://www.bilibili.com/video/BV1rG411y7W3');
        expect(url?.kind, TimelineLinkKind.url);
        expect(url?.id, 'https://www.bilibili.com/video/BV1rG411y7W3');

        final wiki =
            r.resolve('ORACLE DATABASE：销钉', 'ORACLE_DATABASE/index/pv4');
        expect(wiki?.kind, TimelineLinkKind.wiki);
        expect(wiki?.id, 'ORACLE_DATABASE/index/pv4');
      } finally {
        await db.close();
      }
    });

    test(
        'writes extended columns, supports reverse queries, and reads legacy 5-col DBs',
        () async {
      final db = await databaseFactoryFfi.openDatabase(path);
      try {
        const sample = r'''
==结晶纪元==
====1097 年====
{|class="wikitable"
|-
!11 月
|{{并行折叠框|阿米娅检查模组并阅读情报|* 阿米娅：[[阿米娅#DWDB-221E|模组【DWDB-221E】基础信息]]
* [[情报处理室#骑兵与猎人|骑兵与猎人]]
* [[大地巡旅]]：5.17 大炎纵览
* [https://www.bilibili.com/video/BV1rG411y7W3 追溯泰拉]}}
|}
''';
        await writeTerraTimeline(db, parseTerraTimeline(sample),
            revision: '99',);
        final loaded = (await loadTerraTimeline(db))!;
        final sources = loaded.events.single.sources;
        expect(sources[0].linkKind, TimelineLinkKind.entry);
        expect(sources[0].linkId, 'module:uniequip_002_amiya');
        expect(sources[1].linkKind, TimelineLinkKind.collection);
        expect(sources[1].linkId, 'act3d0');
        expect(sources[2].linkKind, TimelineLinkKind.material);
        expect(sources[3].linkKind, TimelineLinkKind.url);

        final byEntry = await timelineEventIdsForEntry(
          db,
          'module:uniequip_002_amiya',
        );
        expect(byEntry, [loaded.events.single.id]);
        final byCollection = await timelineEventIdsForCollection(db, 'act3d0');
        expect(byCollection, [loaded.events.single.id]);

        // Legacy 5-column table without link_kind / link_id / link_anchor
        await db.execute('DROP TABLE $terraTimelineSourcesTable');
        await db.execute('''
          CREATE TABLE $terraTimelineSourcesTable (
            event_id TEXT NOT NULL,
            sort     INTEGER NOT NULL,
            label    TEXT NOT NULL,
            target   TEXT,
            story_id TEXT,
            PRIMARY KEY (event_id, sort)
          )
        ''');
        await db.insert(terraTimelineSourcesTable, {
          'event_id': loaded.events.single.id,
          'sort': 0,
          'label': 'Mon3tr：档案资料四',
          'target': 'Mon3tr#干员档案',
          'story_id': null,
        });
        final legacyLoaded = (await loadTerraTimeline(db))!;
        expect(legacyLoaded.events.single.sources.single.linkKind, isNull);
        final resolver = await TerraTimelineSourceResolver.load(db);
        final fallback = resolver.resolve(
          legacyLoaded.events.single.sources.single.label,
          legacyLoaded.events.single.sources.single.target,
        );
        expect(fallback?.kind, TimelineLinkKind.entry);
        expect(fallback?.id, 'operator:char_mon3tr');
      } finally {
        await db.close();
      }
    });
  });
}
