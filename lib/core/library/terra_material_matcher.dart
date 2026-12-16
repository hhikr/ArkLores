import 'dart:math' as math;

import '../materials/material_document.dart';

/// Matched bundled Terra Lore (`大地巡旅`) document and highlighted paragraph
/// range (`0`-based inclusive block indices).
class TerraMaterialMatch {
  const TerraMaterialMatch({
    required this.docId,
    required this.pageId,
    required this.startBlock,
    required this.endBlock,
  });

  final String docId;
  final String pageId;
  final int startBlock;
  final int endBlock;
}

/// Matches a Terra Timeline `大地巡旅` source label (plus optional `§` section
/// anchor) against the bundled `terra` [MaterialDocument]s and scores blocks
/// within the matched chapter/subsection using [eventYear] and [eventContent]
/// to highlight the most relevant 1–3 consecutive paragraphs.
TerraMaterialMatch? matchTerraMaterial(
  List<MaterialDocument> terraDocs, {
  required String sourceLabel,
  String? anchor,
  required String eventContent,
  int? eventYear,
}) {
  final docs = [
    for (final d in terraDocs)
      if (d.sourceId == 'terra' && d.blocks.isNotEmpty) d,
  ];
  if (docs.isEmpty) return null;

  var raw = sourceLabel.trim();
  if (raw.startsWith('大地巡旅：') || raw.startsWith('大地巡旅:')) {
    raw = raw.substring(5).trim();
  }
  if (raw.contains('、')) {
    raw = raw.split('、').first.trim();
  }

  String? sectionAnchor = anchor?.trim();
  final secIdx = raw.indexOf('§');
  if (secIdx >= 0) {
    final after = raw.substring(secIdx + 1).trim();
    if (after.isNotEmpty) sectionAnchor ??= after;
    raw = raw.substring(0, secIdx).trim();
  }

  // Extract leading chapter number (e.g. `5.3` -> major 5 = Nation/Region,
  // `4.1` -> major 4 = Race) to disambiguate duplicate titles like `乌萨斯`.
  int? majorChapter;
  final numMatch = RegExp(r'^(\d+)(?:\.\d+)*\s+').firstMatch(raw);
  if (numMatch != null) {
    majorChapter = int.tryParse(numMatch.group(1)!);
    raw = raw.substring(numMatch.end).trim();
  } else {
    raw = raw.replaceFirst(RegExp(r'^附录\s+'), '').trim();
  }
  if (raw.isEmpty) return null;

  final normChapter = _norm(raw);
  final chapterShort = raw.contains('：')
      ? _norm(raw.split('：').first)
      : (raw.contains(':') ? _norm(raw.split(':').first) : normChapter);

  // 1. Direct document title match.
  final titleMatches = [
    for (final d in docs)
      if (_norm(d.title) == normChapter || _norm(d.title) == chapterShort) d,
  ];

  MaterialDocument? matchedDoc;
  int rangeStart = 0;
  int rangeEnd = 0;

  if (titleMatches.isNotEmpty) {
    matchedDoc = _pickBestDuplicate(titleMatches, majorChapter);
    rangeStart = 0;
    rangeEnd = matchedDoc.blocks.length - 1;
    if (sectionAnchor != null && sectionAnchor.isNotEmpty) {
      final subRange = _findHeadingRange(matchedDoc, sectionAnchor);
      if (subRange != null) {
        rangeStart = subRange.$1;
        rangeEnd = subRange.$2;
      }
    }
  } else {
    // 2. Fallback: match subsection via block headings (e.g. `5.1.1 塔拉：...`
    //    living inside `维多利亚`).
    for (final d in docs) {
      final sub = _findHeadingRange(d, raw) ??
          (chapterShort != normChapter ? _findHeadingRange(d, chapterShort) : null);
      if (sub != null) {
        matchedDoc = d;
        rangeStart = sub.$1;
        rangeEnd = sub.$2;
        break;
      }
    }
  }

  if (matchedDoc == null) return null;

  final highlight = _scoreHighlightRange(
    matchedDoc.blocks,
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
    eventContent: eventContent,
    eventYear: eventYear,
  );
  return TerraMaterialMatch(
    docId: matchedDoc.id,
    pageId: matchedDoc.pageId,
    startBlock: highlight.$1,
    endBlock: highlight.$2,
  );
}

MaterialDocument _pickBestDuplicate(
  List<MaterialDocument> candidates,
  int? majorChapter,
) {
  if (candidates.length == 1) return candidates.single;
  final sorted = List<MaterialDocument>.of(candidates)
    ..sort((a, b) => a.blocks.length.compareTo(b.blocks.length));
  // Chapter 4 (`泰拉种族`) entries are concise (~8-12 blocks); Chapter 5
  // (`国家与地区`) entries are long (~60-250 blocks).
  if (majorChapter == 4) return sorted.first;
  return sorted.last;
}

(int, int)? _findHeadingRange(MaterialDocument doc, String query) {
  final normQ = _norm(query);
  if (normQ.isEmpty) return null;
  int? first;
  var last = -1;
  for (var i = 0; i < doc.blocks.length; i++) {
    final normH = _norm(doc.blocks[i].heading);
    if (normH.contains(normQ)) {
      first ??= i;
      last = i;
    }
  }
  if (first == null) return null;
  return (first, last);
}

(int, int) _scoreHighlightRange(
  List<MaterialBlock> blocks, {
  required int rangeStart,
  required int rangeEnd,
  required String eventContent,
  int? eventYear,
}) {
  if (rangeStart >= rangeEnd) return (rangeStart, rangeStart);

  final yearStr = eventYear?.toString();
  final terms = _extractTerms(eventContent);
  final scores = <int, int>{};
  var bestIdx = rangeStart;
  var bestScore = 0;

  for (var i = rangeStart; i <= rangeEnd; i++) {
    final text = blocks[i].text;
    var score = 0;
    if (yearStr != null && text.contains(yearStr)) score += 4;
    for (final t in terms) {
      if (text.contains(t)) score += 2;
    }
    scores[i] = score;
    if (score > bestScore) {
      bestScore = score;
      bestIdx = i;
    }
  }

  if (bestScore == 0) {
    return (rangeStart, rangeStart);
  }

  // Expand to include up to 2 adjacent positive-scoring paragraphs (max span 3).
  var start = bestIdx;
  var end = bestIdx;
  if (end + 1 <= rangeEnd && (scores[end + 1] ?? 0) > 0) {
    end++;
  }
  if (end - start < 2 && start - 1 >= rangeStart && (scores[start - 1] ?? 0) > 0) {
    start--;
  }
  if (end - start < 2 && end + 1 <= rangeEnd && (scores[end + 1] ?? 0) > 0) {
    end++;
  }
  return (start, math.min(end, rangeEnd));
}

Set<String> _extractTerms(String content) {
  const stop = {
    '前后', '左右', '期间', '之后', '之前', '同时', '开始', '结束', '爆发', '发生',
    '成为', '建立', '进行', '以及', '因为', '由于', '已经', '通过', '关于', '这个',
    '一个', '一些', '其中', '随后', '最终', '并且', '但是', '然而', '因此', '此时',
  };
  final out = <String>{};
  for (final m in RegExp(r'[\u4e00-\u9fff]{2,}').allMatches(content)) {
    final run = m.group(0)!;
    if (run.length <= 4) {
      if (!stop.contains(run)) out.add(run);
    } else {
      for (var i = 0; i <= run.length - 2; i += 2) {
        final chunk = run.substring(i, math.min(i + 2, run.length));
        if (chunk.length >= 2 && !stop.contains(chunk)) out.add(chunk);
        if (i + 3 <= run.length) {
          final tri = run.substring(i, i + 3);
          if (!stop.contains(tri)) out.add(tri);
        }
      }
    }
  }
  for (final m in RegExp(r'[A-Za-z0-9]{3,}').allMatches(content)) {
    out.add(m.group(0)!);
  }
  return out;
}

String _norm(String s) => s
    .trim()
    .replaceAll(RegExp(r'[\s：:·\-—/【】《》「」“”"\x27]'), '')
    .toLowerCase();
