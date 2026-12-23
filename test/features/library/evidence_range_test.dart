import 'package:arklores/features/library/evidence_range.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('preserves every paragraph and restores moved excerpts', () {
    const rows = ['新段', '前', '甲', '乙', '后'];
    expect(locateExcerpt(rows, start: 1, end: 2, quote: '甲\n乙'), (2, 3));
    expect(locateExcerpt(rows, start: 1, end: 2, quote: '甲\n丙'), isNull);
  });
  test('repeated excerpts need unique context when moved', () {
    const rows = ['新段', '甲', '乙', '甲', '丙'];
    expect(locateExcerpt(rows, start: 0, end: 0, quote: '甲'), isNull);
    expect(
        locateExcerpt(rows,
            start: 0, end: 0, quote: '甲', before: '乙', after: '丙',),
        (3, 3),);
  });
  test('one paragraph can contain line breaks', () {
    expect(locateExcerpt(['台词\n原文', '结果'], start: 0, end: 0, quote: '台词\n原文'),
        (0, 0),);
  });
}
