import 'package:arklores/core/library/terra_material_matcher.dart';
import 'package:arklores/core/materials/material_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final docs = <MaterialDocument>[
    MaterialDocument(
      id: 'terra/yan',
      sourceId: 'terra',
      title: '大炎纵览',
      body: '大炎纵览',
      blocks: const [
        MaterialBlock('大炎位于泰拉东部，幅员辽阔。', '大炎纵览'),
        MaterialBlock('1097 年，龙门与周边移动城市展开防务调整。', '大炎纵览 / 龙门'),
        MaterialBlock('真龙与司岁台共同应对岁兽代理人动向。', '大炎纵览 / 司岁台'),
        MaterialBlock('玉门要塞长期驻守北疆抵御天灾与外敌。', '大炎纵览 / 玉门'),
      ],
    ),
    MaterialDocument(
      id: 'terra/victoria',
      sourceId: 'terra',
      title: '维多利亚',
      body: '维多利亚',
      blocks: const [
        MaterialBlock('维多利亚曾是泰拉最庞大的帝国。', '维多利亚'),
        MaterialBlock('伦蒂尼姆是维多利亚的首都。', '维多利亚 / 伦蒂尼姆'),
        MaterialBlock('塔拉人在维多利亚境内长期处于边缘地带。', '维多利亚 / 塔拉：寻找明天，遇见昨天'),
        MaterialBlock('1072 年前后，塔拉独立运动开始在郡县扩散。', '维多利亚 / 塔拉：寻找明天，遇见昨天'),
      ],
    ),
    MaterialDocument(
      id: 'terra/chronicle',
      sourceId: 'terra',
      title: '泰拉纪年',
      body: '泰拉纪年',
      blocks: const [
        MaterialBlock('本附录记录泰拉各地历法对照。', '泰拉纪年'),
        MaterialBlock('结晶纪元以首座源石历碑为元年基准。', '泰拉纪年 / 历法与记年'),
        MaterialBlock('各国地方历法在近百年逐步向通用历靠拢。', '泰拉纪年 / 历法与记年'),
      ],
    ),
    MaterialDocument(
      id: 'terra/ursus_race',
      sourceId: 'terra',
      title: '乌萨斯',
      body: '乌萨斯种族',
      blocks: const [
        MaterialBlock('乌萨斯种族体格强壮。', '乌萨斯'),
        MaterialBlock('多分布于北方冻土。', '乌萨斯'),
      ],
    ),
    MaterialDocument(
      id: 'terra/ursus_nation',
      sourceId: 'terra',
      title: '乌萨斯',
      body: '乌萨斯帝国',
      blocks: List.generate(
        12,
        (i) => MaterialBlock(
          i == 5 ? '1072 年乌萨斯发动血峰战役并扩张领土。' : '乌萨斯帝国史第 $i 段。',
          '乌萨斯 / 帝国史',
        ),
      ),
    ),
  ];

  test('matches chapter by stripped number prefix and highlights relevant block', () {
    final m = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：5.17 大炎纵览',
      eventContent: '龙门防务调整与司岁台动向',
      eventYear: 1097,
    );
    expect(m, isNotNull);
    expect(m!.docId, 'terra/yan');
    expect(m.pageId, docs[0].pageId);
    expect(m.startBlock, lessThanOrEqualTo(1));
    expect(m.endBlock, greaterThanOrEqualTo(1));
    expect(m.endBlock - m.startBlock, lessThanOrEqualTo(2));
  });

  test('matches subsection via block headings when chapter title differs', () {
    final m = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：5.1.1 塔拉：寻找明天，遇见昨天',
      eventContent: '塔拉独立运动扩散',
      eventYear: 1072,
    );
    expect(m, isNotNull);
    expect(m!.docId, 'terra/victoria');
    expect(m.startBlock, inInclusiveRange(2, 3));
    expect(m.endBlock, inInclusiveRange(2, 3));
  });

  test('matches appendix section specified by § anchor', () {
    final m = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：附录 泰拉纪年§历法与记年',
      anchor: '历法与记年',
      eventContent: '结晶纪元通用历确立',
    );
    expect(m, isNotNull);
    expect(m!.docId, 'terra/chronicle');
    expect(m.startBlock, inInclusiveRange(1, 2));
  });

  test('disambiguates race vs nation duplicate title using chapter number prefix', () {
    final nation = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：5.3 乌萨斯',
      eventContent: '血峰战役爆发',
      eventYear: 1072,
    );
    expect(nation?.docId, 'terra/ursus_nation');
    expect(nation?.startBlock, inInclusiveRange(4, 6));

    final race = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：4.1 乌萨斯',
      eventContent: '乌萨斯种族分布于冻土',
    );
    expect(race?.docId, 'terra/ursus_race');
  });

  test('returns null when no chapter or heading matches', () {
    final m = matchTerraMaterial(
      docs,
      sourceLabel: '大地巡旅：9.99 不存在的章节',
      eventContent: '测试内容',
    );
    expect(m, isNull);
  });
}
