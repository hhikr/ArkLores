/// Offline Canon Radar & Contradiction Sentinel for the Evidence Board.
///
/// Runs purely on local board state and bookmarks with zero network calls:
/// 1. Detects temporal inversions and parallel-worldline mixing on causal /
///    chronological edges (`supports` / `timeline`).
/// 2. Surfaces unpinned bookmarks that share source refs or overlapping
///    entity/title keywords with the active board.
library;

import '../userdata/user_data_store.dart';
import 'evidence_board_models.dart';

/// Standard disclaimer shown alongside Terra timeline warnings.
const String terraTimelineDisclaimer =
    '泰拉年表日期为 PRTS 编者推断，细节以剧情原文为准';

/// Category of locally detected logical/canon inconsistency on an edge.
enum EvidenceContradictionKind {
  temporalInversion,
  parallelWorldlineMix,
}

/// One detected consistency warning attached to a directed board edge.
class EvidenceContradiction {
  const EvidenceContradiction({
    required this.edgeId,
    required this.fromNodeId,
    required this.toNodeId,
    required this.kind,
    required this.summary,
    required this.detail,
    this.disclaimer = terraTimelineDisclaimer,
  });

  final String edgeId;
  final String fromNodeId;
  final String toNodeId;
  final EvidenceContradictionKind kind;
  final String summary;
  final String detail;
  final String disclaimer;
}

/// An unpinned local bookmark surfaced by the Offline Canon Radar.
class EvidenceCanonLead {
  const EvidenceCanonLead({
    required this.bookmark,
    required this.matchedNodeIds,
    required this.reason,
    required this.score,
  });

  final BookmarkEntry bookmark;
  final List<String> matchedNodeIds;
  final String reason;
  final int score;
}

/// Scans all `supports` and `timeline` edges of [snapshot] for temporal
/// inversions (`from.yearFrom > to.yearTo`) and parallel-worldline mixing
/// (`from.isParallel != to.isParallel`).
List<EvidenceContradiction> detectContradictions(
  EvidenceBoardSnapshot snapshot,
) {
  final nodesById = snapshot.nodesById;
  final warnings = <EvidenceContradiction>[];

  for (final edge in snapshot.edges) {
    if (edge.kind != EvidenceEdgeKind.supports &&
        edge.kind != EvidenceEdgeKind.timeline) {
      continue;
    }
    final from = nodesById[edge.fromNodeId];
    final to = nodesById[edge.toNodeId];
    if (from == null || to == null) continue;

    final fromStart = from.yearFrom;
    final toEnd = to.effectiveYearEnd;
    if (fromStart != null && toEnd != null && fromStart > toEnd) {
      warnings.add(
        EvidenceContradiction(
          edgeId: edge.id,
          fromNodeId: from.id,
          toNodeId: to.id,
          kind: EvidenceContradictionKind.temporalInversion,
          summary: '时间倒置（$fromStart → $toEnd）',
          detail: '前置节点「${from.title}」标注年份（$fromStart 年）晚于'
              '目标节点「${to.title}」结束年份（$toEnd 年）。',
        ),
      );
    }

    if (from.isParallel != to.isParallel) {
      final parallelTitle = from.isParallel ? from.title : to.title;
      final mainTitle = from.isParallel ? to.title : from.title;
      warnings.add(
        EvidenceContradiction(
          edgeId: edge.id,
          fromNodeId: from.id,
          toNodeId: to.id,
          kind: EvidenceContradictionKind.parallelWorldlineMix,
          summary: '平行世界混连',
          detail: '平行世界节点「$parallelTitle」与主时间线节点「$mainTitle」'
              '直接建立了因果或时序关联。',
        ),
      );
    }
  }

  return warnings;
}

/// Counts total distinct conflict edges on [snapshot] (explicit `contradicts`
/// edges plus locally detected timeline/worldline inconsistencies).
int countBoardConflicts(EvidenceBoardSnapshot snapshot) {
  final edgeIds = <String>{
    for (final edge in snapshot.edges)
      if (edge.kind == EvidenceEdgeKind.contradicts) edge.id,
    for (final warning in detectContradictions(snapshot)) warning.edgeId,
  };
  return edgeIds.length;
}

/// Finds unpinned [bookmarks] that are relevant to [snapshot] via shared source
/// `ref` or overlapping speaker/title/entity keywords.
List<EvidenceCanonLead> findRelatedBookmarkLeads(
  EvidenceBoardSnapshot snapshot,
  List<BookmarkEntry> bookmarks, {
  int maxResults = 20,
}) {
  if (snapshot.nodes.isEmpty || bookmarks.isEmpty) return const [];

  final nodesByRef = <String, List<EvidenceNode>>{};
  final tokenToNodes = <String, Set<String>>{};

  for (final node in snapshot.nodes) {
    final cleanRef = node.ref.trim();
    if (cleanRef.isNotEmpty) {
      (nodesByRef[cleanRef] ??= []).add(node);
    }
    final tokens = <String>{
      ..._extractKeywords(node.title),
      ..._extractKeywords(node.subtitle),
      ..._extractKeywords(node.speaker),
    };
    for (final token in tokens) {
      (tokenToNodes[token] ??= <String>{}).add(node.id);
    }
  }

  final leads = <EvidenceCanonLead>[];
  for (final bookmark in bookmarks) {
    if (_isBookmarkAlreadyPinned(bookmark, snapshot.nodes)) continue;

    final matchedNodes = <String>{};
    var score = 0;
    final reasons = <String>[];

    final sameRefNodes = nodesByRef[bookmark.ref.trim()];
    if (sameRefNodes != null && sameRefNodes.isNotEmpty) {
      score += 3;
      for (final n in sameRefNodes) {
        matchedNodes.add(n.id);
      }
      reasons.add('同出处未钉选摘录');
    }

    final bookmarkTokens = <String>{
      ..._extractKeywords(bookmark.title),
      ..._extractKeywords(bookmark.speaker),
      ..._extractKeywords(bookmark.collectionTitle),
      ..._extractKeywords(bookmark.note),
    };
    final matchedKeywords = <String>[];
    for (final token in bookmarkTokens) {
      final hits = tokenToNodes[token];
      if (hits != null && hits.isNotEmpty) {
        score += 1;
        matchedNodes.addAll(hits);
        if (matchedKeywords.length < 2) matchedKeywords.add(token);
      }
    }
    if (matchedKeywords.isNotEmpty) {
      reasons.add('关联词：${matchedKeywords.join(' / ')}');
    }

    if (score > 0 && matchedNodes.isNotEmpty) {
      leads.add(
        EvidenceCanonLead(
          bookmark: bookmark,
          matchedNodeIds: matchedNodes.toList(growable: false),
          reason: reasons.join(' · '),
          score: score,
        ),
      );
    }
  }

  leads.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return b.bookmark.createdAt.compareTo(a.bookmark.createdAt);
  });

  if (leads.length <= maxResults) return leads;
  return leads.sublist(0, maxResults);
}

bool _isBookmarkAlreadyPinned(
  BookmarkEntry bookmark,
  List<EvidenceNode> nodes,
) {
  final bRef = bookmark.ref.trim();
  final bQuote = bookmark.quote.trim();
  final bSnippet = bookmark.snippet.trim();
  for (final node in nodes) {
    if (node.ref.trim() != bRef) continue;
    final nStart = node.lineStart;
    final nEnd = node.lineEnd ?? nStart;
    if (nStart != null && nEnd != null) {
      final overlaps =
          bookmark.lineIndex <= nEnd && bookmark.endLineIndex >= nStart;
      if (overlaps) return true;
    }
    final nSnippet = node.snippet.trim();
    if (nSnippet.isNotEmpty &&
        (nSnippet == bQuote ||
            nSnippet == bSnippet ||
            (bQuote.isNotEmpty && bQuote.startsWith(nSnippet)))) {
      return true;
    }
  }
  return false;
}

final RegExp _cjkRun = RegExp(r'[\u4e00-\u9fff]{2,}');
final RegExp _latinRun = RegExp(r'[a-zA-Z0-9_]{3,}');

const Set<String> _stopTokens = {
  '主线',
  '行动',
  '剧情',
  '证据',
  '线索',
  '推论',
  '结论',
  '时间线',
  '未分组',
  'story',
  'record',
  'timeline',
  'material',
  'wiki',
  'txt',
  'obt',
  'main',
};

Set<String> _extractKeywords(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const {};
  final out = <String>{};
  for (final m in _cjkRun.allMatches(text)) {
    final token = m.group(0)!;
    if (_stopTokens.contains(token)) continue;
    if (token.length <= 6) {
      out.add(token);
    } else {
      out.add(token.substring(0, 4));
    }
  }
  for (final m in _latinRun.allMatches(text)) {
    final token = m.group(0)!.toLowerCase();
    if (_stopTokens.contains(token)) continue;
    out.add(token);
  }
  return out;
}
