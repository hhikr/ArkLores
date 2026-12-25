/// Deterministic zero-token importers (AI Answer & Bookmarks) and spoiler-free
/// generic starter templates for the Evidence Board.
library;

import '../../features/ai/investigation_ui.dart';
import '../agent/story_answer.dart';
import '../gamedata/story_catalog.dart' show fallbackStoryLabel;
import '../userdata/user_data_store.dart';
import 'evidence_auto_flow.dart';
import 'evidence_board_models.dart';
import 'evidence_hex_layout.dart';

/// Metadata describing one spoiler-free starter template.
class EvidenceStarterTemplateInfo {
  const EvidenceStarterTemplateInfo({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.description,
  });

  final String key;
  final String title;
  final String subtitle;
  final String description;
}

/// Available generic starter templates (strictly lore-neutral).
const List<EvidenceStarterTemplateInfo> evidenceStarterTemplates = [
  EvidenceStarterTemplateInfo(
    key: 'blank',
    title: '空白考据板',
    subtitle: 'BLANK BOARD',
    description: '从零开始自由采证与排布六边形网格。',
  ),
  EvidenceStarterTemplateInfo(
    key: 'corroboration',
    title: '多源互证骨架',
    subtitle: 'MULTI-SOURCE CORROBORATION',
    description: '3 条待填原文证据汇聚指向 1 条核心推论，适合交叉核验。',
  ),
  EvidenceStarterTemplateInfo(
    key: 'timeline_audit',
    title: '时间线冲突排查',
    subtitle: 'TIMELINE CONSISTENCY AUDIT',
    description: '对比主线脉络与待核查支线的先后顺序，快速定位时序矛盾。',
  ),
  EvidenceStarterTemplateInfo(
    key: 'identity_compare',
    title: '人物与档案比对',
    subtitle: 'IDENTITY COMPARISON',
    description: '对照两份档案线索与关联引文，验证待证实假说。',
  ),
];

final RegExp _headingStrip = RegExp(r'^\s{0,3}#{1,6}\s+');
final RegExp _bulletStrip = RegExp(r'^\s*(?:[-*+]|\d+[.)])\s+');
final RegExp _factCheckLine = RegExp(
  r'\[FACT_CHECK_VERDICT:[^\]]*\]\s*',
  caseSensitive: false,
);

/// Converts a completed AI answer markdown string into a fully laid-out,
/// playable [EvidenceBoardSnapshot] with **zero LLM tokens**.
EvidenceBoardSnapshot buildBoardFromAiAnswer({
  required String title,
  required String renderedMarkdown,
  String? question,
  DateTime? now,
}) {
  final ts = now ?? DateTime.now();
  final boardId = generateEvidenceId('eb');
  final factVerdict = parseFactCheckVerdict(renderedMarkdown);
  final mappedVerdict = _mapFactCheckVerdict(factVerdict);

  final stripped = stripStoryAnswerMarkers(
    renderedMarkdown.replaceAll(_factCheckLine, ''),
  );
  final detailed = citedPartOfAnswer(stripped).trim();
  var blocks = splitAnswerBlocks(detailed.isNotEmpty ? detailed : stripped);
  if (blocks.isEmpty && stripped.trim().isNotEmpty) {
    blocks = splitAnswerBlocks(stripped);
  }

  final clusters = <EvidenceCluster>[];
  final nodes = <EvidenceNode>[];
  final edges = <EvidenceEdge>[];
  final evidenceByKey = <String, EvidenceNode>{};
  final conclusionIds = <String>[];

  String? currentClusterId;
  var sortCounter = 0;

  EvidenceCluster ensureCluster(String headingTitle) {
    final clean = headingTitle.trim().isEmpty ? '核心论点' : headingTitle.trim();
    final cluster = EvidenceCluster(
      id: generateEvidenceId('ec'),
      boardId: boardId,
      title: clean,
      subtitle: 'SECTION ${clusters.length + 1}',
      patternIndex: clusters.length % 4,
      sortOrder: clusters.length,
      updatedAt: ts,
    );
    clusters.add(cluster);
    currentClusterId = cluster.id;
    return cluster;
  }

  EvidenceNode getOrCreateEvidence({
    required String key,
    required EvidenceNodeKind kind,
    required String nodeTitle,
    required String ref,
    String subtitle = '',
    int? lineStart,
    int? lineEnd,
    String timelineEventId = '',
  }) {
    final existing = evidenceByKey[key];
    if (existing != null) return existing;
    final node = EvidenceNode(
      id: generateEvidenceId('en'),
      boardId: boardId,
      clusterId: currentClusterId,
      kind: kind,
      title: nodeTitle,
      subtitle: subtitle,
      ref: ref,
      lineStart: lineStart,
      lineEnd: lineEnd,
      timelineEventId: timelineEventId,
      verdict: EvidenceVerdict.verified,
      sortOrder: sortCounter++,
      createdAt: ts,
      updatedAt: ts,
    );
    evidenceByKey[key] = node;
    nodes.add(node);
    return node;
  }

  for (final block in blocks) {
    final rawText = block.markdown.trim();
    if (rawText.isEmpty && !block.hasCitations) continue;

    if (_headingStrip.hasMatch(rawText) && !block.hasCitations) {
      final heading = rawText.replaceFirst(_headingStrip, '').trim();
      if (heading.isNotEmpty) {
        ensureCluster(heading);
      }
      continue;
    }

    final blockEvidenceIds = <String>[];

    for (final story in block.stories) {
      final label = fallbackStoryLabel(story.storyId);
      for (final range in story.ranges) {
        final key = 'story:${story.storyId}:${range.start}-${range.end}';
        final node = getOrCreateEvidence(
          key: key,
          kind: EvidenceNodeKind.quote,
          nodeTitle: label,
          subtitle: 'L${range.start + 1}${range.end > range.start ? '-L${range.end + 1}' : ''}',
          ref: 'story:${story.storyId}',
          lineStart: range.start,
          lineEnd: range.end,
        );
        blockEvidenceIds.add(node.id);
      }
    }

    for (final record in block.records) {
      final isTimeline = record.startsWith('timeline/');
      final ref = 'record:$record';
      final node = getOrCreateEvidence(
        key: ref,
        kind: isTimeline ? EvidenceNodeKind.timeline : EvidenceNodeKind.quote,
        nodeTitle: isTimeline ? '年表记录 · $record' : '档案记录 · $record',
        ref: ref,
        timelineEventId: isTimeline ? record : '',
      );
      blockEvidenceIds.add(node.id);
    }

    for (final wiki in block.wikis) {
      for (final range in wiki.ranges) {
        final fullRef = '${wiki.pageId}:${range.start}-${range.end}';
        final node = getOrCreateEvidence(
          key: fullRef,
          kind: EvidenceNodeKind.quote,
          nodeTitle: 'Wiki · ${wiki.parsed?.key ?? wiki.pageId}',
          subtitle: 'P${range.start + 1}${range.end > range.start ? '-P${range.end + 1}' : ''}',
          ref: fullRef,
          lineStart: range.start,
          lineEnd: range.end,
        );
        blockEvidenceIds.add(node.id);
      }
    }

    for (final mat in block.materials) {
      for (final range in mat.ranges) {
        final fullRef = '${mat.pageId}:${range.start}-${range.end}';
        final node = getOrCreateEvidence(
          key: fullRef,
          kind: EvidenceNodeKind.quote,
          nodeTitle: '资料 · ${mat.pageId.replaceFirst('material:', '')}',
          subtitle: 'P${range.start + 1}${range.end > range.start ? '-P${range.end + 1}' : ''}',
          ref: fullRef,
          lineStart: range.start,
          lineEnd: range.end,
        );
        blockEvidenceIds.add(node.id);
      }
    }

    final cleanText = rawText
        .replaceFirst(_headingStrip, '')
        .replaceFirst(_bulletStrip, '')
        .trim();

    if (cleanText.isNotEmpty) {
      final isHypothesis =
          blockEvidenceIds.isEmpty && factVerdict == FactCheckVerdict.uncertain;
      final claimNode = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: currentClusterId,
        kind: isHypothesis
            ? EvidenceNodeKind.hypothesis
            : EvidenceNodeKind.conclusion,
        title: _shortTitle(cleanText, fallback: '推论要点'),
        body: cleanText,
        verdict: mappedVerdict ??
            (blockEvidenceIds.isNotEmpty
                ? EvidenceVerdict.verified
                : EvidenceVerdict.unverified),
        sortOrder: sortCounter++,
        createdAt: ts,
        updatedAt: ts,
      );
      nodes.add(claimNode);
      conclusionIds.add(claimNode.id);

      for (final sourceId in blockEvidenceIds) {
        edges.add(
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: sourceId,
            toNodeId: claimNode.id,
            kind: EvidenceEdgeKind.supports,
            isGrounded: true,
            sortOrder: edges.length,
            createdAt: ts,
          ),
        );
      }
    }
  }

  // Add top-level summary verdict card when question or explicit verdict exists
  // and multiple sub-conclusions feed into it.
  if (factVerdict != null ||
      (question != null && question.trim().isNotEmpty && conclusionIds.length > 1)) {
    final summaryNode = EvidenceNode(
      id: generateEvidenceId('en'),
      boardId: boardId,
      kind: EvidenceNodeKind.conclusion,
      title: question != null && question.trim().isNotEmpty
          ? _shortTitle(question.trim(), fallback: '综合结论')
          : '核查结论',
      subtitle: factVerdict == null ? 'SUMMARY' : factVerdict.name.toUpperCase(),
      body: _verdictSummaryText(factVerdict, title),
      verdict: mappedVerdict ?? EvidenceVerdict.verified,
      sortOrder: sortCounter++,
      createdAt: ts,
      updatedAt: ts,
    );
    nodes.add(summaryNode);
    for (final subId in conclusionIds) {
      edges.add(
        EvidenceEdge(
          id: generateEvidenceId('ee'),
          boardId: boardId,
          fromNodeId: subId,
          toNodeId: summaryNode.id,
          kind: EvidenceEdgeKind.supports,
          isGrounded: true,
          sortOrder: edges.length,
          createdAt: ts,
        ),
      );
    }
  }

  final board = EvidenceBoard(
    id: boardId,
    title: title.trim().isEmpty ? 'AI 问答证据板' : title.trim(),
    subtitle: 'AI SYNTHESIS',
    autoFlow: EvidenceFlowStrategy.topo,
    createdAt: ts,
    updatedAt: ts,
  );

  final rawSnapshot = EvidenceBoardSnapshot(
    board: board,
    clusters: clusters,
    nodes: nodes,
    edges: edges,
  );
  return _applyTidyAndCompile(
    rawSnapshot,
    preset: HexTidyPreset.causalFlow,
    strategy: EvidenceFlowStrategy.topo,
  );
}

/// Converts a list of [BookmarkEntry] records into a grouped, laid-out
/// [EvidenceBoardSnapshot].
EvidenceBoardSnapshot buildBoardFromBookmarks({
  required String title,
  required List<BookmarkEntry> bookmarks,
  Map<String, String>? folderNames,
  DateTime? now,
}) {
  final ts = now ?? DateTime.now();
  final boardId = generateEvidenceId('eb');

  final clustersByKey = <String, EvidenceCluster>{};
  final nodes = <EvidenceNode>[];

  String groupNameFor(BookmarkEntry entry) {
    if (folderNames != null && entry.folderIds.isNotEmpty) {
      for (final folderId in entry.folderIds) {
        final name = folderNames[folderId]?.trim();
        if (name != null && name.isNotEmpty) return name;
      }
    }
    if (entry.collectionTitle.trim().isNotEmpty) {
      return entry.collectionTitle.trim();
    }
    if (entry.title.trim().isNotEmpty) {
      return entry.title.trim();
    }
    return '未分组摘录';
  }

  for (var i = 0; i < bookmarks.length; i++) {
    final bookmark = bookmarks[i];
    final groupTitle = groupNameFor(bookmark);
    final cluster = clustersByKey.putIfAbsent(
      groupTitle,
      () => EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: groupTitle,
        subtitle: 'COLLECTION ${clustersByKey.length + 1}',
        patternIndex: clustersByKey.length % 4,
        sortOrder: clustersByKey.length,
        updatedAt: ts,
      ),
    );

    final excerpt =
        bookmark.quote.trim().isNotEmpty ? bookmark.quote.trim() : bookmark.snippet.trim();
    nodes.add(
      EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cluster.id,
        kind: EvidenceNodeKind.quote,
        title: bookmark.title.trim().isEmpty ? groupTitle : bookmark.title.trim(),
        subtitle: bookmark.collectionTitle.trim(),
        body: bookmark.note.trim(),
        ref: bookmark.ref,
        lineStart: bookmark.lineIndex,
        lineEnd: bookmark.endLineIndex,
        snippet: excerpt,
        speaker: bookmark.speaker.trim(),
        verdict: EvidenceVerdict.verified,
        sortOrder: i,
        createdAt: bookmark.createdAt,
        updatedAt: ts,
      ),
    );
  }

  final board = EvidenceBoard(
    id: boardId,
    title: title.trim().isEmpty ? '书签证据板' : title.trim(),
    subtitle: 'BOOKMARK IMPORT',
    autoFlow: EvidenceFlowStrategy.created,
    createdAt: ts,
    updatedAt: ts,
  );

  final rawSnapshot = EvidenceBoardSnapshot(
    board: board,
    clusters: clustersByKey.values.toList(growable: false),
    nodes: nodes,
  );
  return _applyTidyAndCompile(
    rawSnapshot,
    preset: HexTidyPreset.clusterIslands,
    strategy: EvidenceFlowStrategy.created,
  );
}

/// Builds one of the 4 spoiler-free generic starter templates:
/// `'blank'`, `'corroboration'`, `'timeline_audit'`, `'identity_compare'`.
EvidenceBoardSnapshot buildStarterTemplate(
  String templateKey, {
  required String title,
  DateTime? now,
}) {
  final ts = now ?? DateTime.now();
  final boardId = generateEvidenceId('eb');
  final boardTitle = title.trim().isEmpty ? '新建证据板' : title.trim();

  switch (templateKey) {
    case 'corroboration':
      final c1 = EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: '多源佐证组',
        subtitle: 'CORROBORATION',
        patternIndex: 0,
        sortOrder: 0,
        updatedAt: ts,
      );
      final q1 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: c1.id,
        kind: EvidenceNodeKind.quote,
        title: '证据线索 01',
        subtitle: 'SOURCE A',
        body: '在此补充第一处原文摘录与行号出处。',
        verdict: EvidenceVerdict.unverified,
        hexQ: 0,
        hexR: -2,
        sortOrder: 0,
        createdAt: ts,
      );
      final q2 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: c1.id,
        kind: EvidenceNodeKind.quote,
        title: '证据线索 02',
        subtitle: 'SOURCE B',
        body: '在此补充第二处独立佐证文本。',
        verdict: EvidenceVerdict.unverified,
        hexQ: 0,
        hexR: 0,
        sortOrder: 1,
        createdAt: ts.add(const Duration(seconds: 1)),
      );
      final q3 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: c1.id,
        kind: EvidenceNodeKind.quote,
        title: '证据线索 03',
        subtitle: 'SOURCE C',
        body: '在此补充第三处交叉印证或档案条目。',
        verdict: EvidenceVerdict.unverified,
        hexQ: 0,
        hexR: 2,
        sortOrder: 2,
        createdAt: ts.add(const Duration(seconds: 2)),
      );
      final conclusion = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: c1.id,
        kind: EvidenceNodeKind.conclusion,
        title: '核心推论',
        subtitle: 'CONCLUSION',
        body: '汇总上方多源线索得出的阶段性结论。',
        verdict: EvidenceVerdict.disputed,
        hexQ: 2,
        hexR: -1,
        sortOrder: 3,
        createdAt: ts.add(const Duration(seconds: 3)),
      );
      final edges = [
        for (final src in [q1, q2, q3])
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: src.id,
            toNodeId: conclusion.id,
            kind: EvidenceEdgeKind.supports,
            sortOrder: 0,
            createdAt: ts,
          ),
      ];
      final raw = EvidenceBoardSnapshot(
        board: EvidenceBoard(
          id: boardId,
          title: boardTitle,
          subtitle: 'CORROBORATION',
          autoFlow: EvidenceFlowStrategy.topo,
          createdAt: ts,
          updatedAt: ts,
        ),
        clusters: [c1],
        nodes: [q1, q2, q3, conclusion],
        edges: edges,
      );
      return _applyTidyAndCompile(
        raw,
        preset: HexTidyPreset.causalFlow,
        strategy: EvidenceFlowStrategy.topo,
      );

    case 'timeline_audit':
      final cMain = EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: '主线脉络',
        subtitle: 'PRIMARY TIMELINE',
        patternIndex: 0,
        sortOrder: 0,
        updatedAt: ts,
      );
      final cAudit = EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: '待核查支线',
        subtitle: 'AUDIT BRANCH',
        patternIndex: 2,
        sortOrder: 1,
        updatedAt: ts,
      );
      final t1 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cMain.id,
        kind: EvidenceNodeKind.timeline,
        title: '早期事件节点',
        subtitle: 'ERA PHASE 1',
        body: '记录前置事件的发生年份与原文依据。',
        yearFrom: 1094,
        yearTo: 1094,
        verdict: EvidenceVerdict.verified,
        sortOrder: 0,
        createdAt: ts,
      );
      final t2 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cMain.id,
        kind: EvidenceNodeKind.timeline,
        title: '转折事件节点',
        subtitle: 'ERA PHASE 2',
        body: '记录关键转折时间点。',
        yearFrom: 1096,
        yearTo: 1097,
        verdict: EvidenceVerdict.verified,
        sortOrder: 1,
        createdAt: ts.add(const Duration(seconds: 1)),
      );
      final t3 = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cMain.id,
        kind: EvidenceNodeKind.timeline,
        title: '后续结果节点',
        subtitle: 'ERA PHASE 3',
        body: '记录后续结果与影响。',
        yearFrom: 1098,
        yearTo: 1098,
        verdict: EvidenceVerdict.verified,
        sortOrder: 2,
        createdAt: ts.add(const Duration(seconds: 2)),
      );
      final hyp = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cAudit.id,
        kind: EvidenceNodeKind.hypothesis,
        title: '时序疑点待证',
        subtitle: 'TIMELINE GAP',
        body: '核查该支线描述是否与主线年份存在冲突。',
        verdict: EvidenceVerdict.unverified,
        requiredClues: 2,
        sortOrder: 3,
        createdAt: ts.add(const Duration(seconds: 3)),
      );
      final raw = EvidenceBoardSnapshot(
        board: EvidenceBoard(
          id: boardId,
          title: boardTitle,
          subtitle: 'TIMELINE AUDIT',
          autoFlow: EvidenceFlowStrategy.timeline,
          createdAt: ts,
          updatedAt: ts,
        ),
        clusters: [cMain, cAudit],
        nodes: [t1, t2, t3, hyp],
        edges: [
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: t1.id,
            toNodeId: t2.id,
            kind: EvidenceEdgeKind.timeline,
            label: '+2 年',
            sortOrder: 0,
            createdAt: ts,
          ),
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: t2.id,
            toNodeId: t3.id,
            kind: EvidenceEdgeKind.timeline,
            label: '+1 年',
            sortOrder: 1,
            createdAt: ts,
          ),
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: hyp.id,
            toNodeId: t2.id,
            kind: EvidenceEdgeKind.contradicts,
            label: '待核查',
            sortOrder: 2,
            createdAt: ts,
          ),
        ],
      );
      return _applyTidyAndCompile(
        raw,
        preset: HexTidyPreset.chronological,
        strategy: EvidenceFlowStrategy.timeline,
      );

    case 'identity_compare':
      final cA = EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: '档案线索 A',
        subtitle: 'PROFILE A',
        patternIndex: 0,
        sortOrder: 0,
        updatedAt: ts,
      );
      final cB = EvidenceCluster(
        id: generateEvidenceId('ec'),
        boardId: boardId,
        title: '档案线索 B',
        subtitle: 'PROFILE B',
        patternIndex: 1,
        sortOrder: 1,
        updatedAt: ts,
      );
      final charA = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cA.id,
        kind: EvidenceNodeKind.character,
        title: '角色条目 A',
        subtitle: 'ENTITY A',
        body: '填入第一位对照人物或代号。',
        verdict: EvidenceVerdict.verified,
        sortOrder: 0,
        createdAt: ts,
      );
      final quoteA = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cA.id,
        kind: EvidenceNodeKind.quote,
        title: '特征引文 A',
        subtitle: 'TRAIT A',
        body: '摘录体貌、口癖或经历特征。',
        verdict: EvidenceVerdict.unverified,
        sortOrder: 1,
        createdAt: ts.add(const Duration(seconds: 1)),
      );
      final charB = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cB.id,
        kind: EvidenceNodeKind.character,
        title: '角色条目 B',
        subtitle: 'ENTITY B',
        body: '填入第二位对照人物或化名。',
        verdict: EvidenceVerdict.verified,
        sortOrder: 2,
        createdAt: ts.add(const Duration(seconds: 2)),
      );
      final quoteB = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        clusterId: cB.id,
        kind: EvidenceNodeKind.quote,
        title: '特征引文 B',
        subtitle: 'TRAIT B',
        body: '摘录对应的交叉特征片段。',
        verdict: EvidenceVerdict.unverified,
        sortOrder: 3,
        createdAt: ts.add(const Duration(seconds: 3)),
      );
      final hyp = EvidenceNode(
        id: generateEvidenceId('en'),
        boardId: boardId,
        kind: EvidenceNodeKind.hypothesis,
        title: '关联身份待证实',
        subtitle: 'IDENTITY CHECK',
        body: '补齐两处以上实证后可揭晓为确认结论。',
        verdict: EvidenceVerdict.unverified,
        requiredClues: 2,
        sortOrder: 4,
        createdAt: ts.add(const Duration(seconds: 4)),
      );
      final raw = EvidenceBoardSnapshot(
        board: EvidenceBoard(
          id: boardId,
          title: boardTitle,
          subtitle: 'IDENTITY COMPARE',
          autoFlow: EvidenceFlowStrategy.topo,
          createdAt: ts,
          updatedAt: ts,
        ),
        clusters: [cA, cB],
        nodes: [charA, quoteA, charB, quoteB, hyp],
        edges: [
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: charA.id,
            toNodeId: charB.id,
            kind: EvidenceEdgeKind.identity,
            label: '疑似关联',
            sortOrder: 0,
            createdAt: ts,
          ),
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: quoteA.id,
            toNodeId: hyp.id,
            kind: EvidenceEdgeKind.supports,
            sortOrder: 1,
            createdAt: ts,
          ),
          EvidenceEdge(
            id: generateEvidenceId('ee'),
            boardId: boardId,
            fromNodeId: quoteB.id,
            toNodeId: hyp.id,
            kind: EvidenceEdgeKind.supports,
            sortOrder: 2,
            createdAt: ts,
          ),
        ],
      );
      return _applyTidyAndCompile(
        raw,
        preset: HexTidyPreset.causalFlow,
        strategy: EvidenceFlowStrategy.topo,
      );

    case 'blank':
    default:
      return EvidenceBoardSnapshot(
        board: EvidenceBoard(
          id: boardId,
          title: boardTitle,
          subtitle: 'EVIDENCE BOARD',
          autoFlow: EvidenceFlowStrategy.topo,
          createdAt: ts,
          updatedAt: ts,
        ),
      );
  }
}

EvidenceBoardSnapshot _applyTidyAndCompile(
  EvidenceBoardSnapshot snapshot, {
  required HexTidyPreset preset,
  required EvidenceFlowStrategy strategy,
}) {
  final layout = computeHexTidy(snapshot, preset);
  final laidOutNodes = [
    for (final node in snapshot.nodes)
      layout.containsKey(node.id)
          ? node.copyWith(
              hexQ: layout[node.id]!.q,
              hexR: layout[node.id]!.r,
            )
          : node,
  ];

  // Center each cluster's stored anchor on the rounded mean of its members.
  final laidOutClusters = [
    for (final cluster in snapshot.clusters)
      _recenterCluster(cluster, laidOutNodes),
  ];

  final positioned = snapshot.copyWith(
    clusters: laidOutClusters,
    nodes: laidOutNodes,
  );
  final steps = compileAutoFlowSteps(positioned, strategy: strategy);
  return positioned.copyWith(steps: steps);
}

EvidenceCluster _recenterCluster(
  EvidenceCluster cluster,
  List<EvidenceNode> nodes,
) {
  final members = [
    for (final n in nodes)
      if (n.clusterId == cluster.id && n.isPlaced) n,
  ];
  if (members.isEmpty) return cluster;
  final avgQ =
      (members.fold<int>(0, (s, n) => s + n.hexQ) / members.length).round();
  final avgR =
      (members.fold<int>(0, (s, n) => s + n.hexR) / members.length).round();
  return cluster.copyWith(hexQ: avgQ, hexR: avgR);
}

EvidenceVerdict? _mapFactCheckVerdict(FactCheckVerdict? verdict) {
  switch (verdict) {
    case FactCheckVerdict.supported:
      return EvidenceVerdict.verified;
    case FactCheckVerdict.refuted:
      return EvidenceVerdict.refuted;
    case FactCheckVerdict.uncertain:
    case FactCheckVerdict.unavailable:
      return EvidenceVerdict.disputed;
    case null:
      return null;
  }
}

String _verdictSummaryText(FactCheckVerdict? verdict, String title) {
  switch (verdict) {
    case FactCheckVerdict.supported:
      return '核查结论：有原文证据支持（$title）。';
    case FactCheckVerdict.refuted:
      return '核查结论：与原文证据不符，已证伪（$title）。';
    case FactCheckVerdict.uncertain:
      return '核查结论：现有证据尚不足以完全定论（$title）。';
    case FactCheckVerdict.unavailable:
      return '核查结论：当前知识库中暂未检索到直接原文（$title）。';
    case null:
      return '汇总自问答条目：$title。';
  }
}

String _shortTitle(String text, {required String fallback}) {
  final firstLine = text.split('\n').first.trim();
  if (firstLine.isEmpty) return fallback;
  final cleaned = firstLine.replaceAll(RegExp(r'[*_`#]'), '').trim();
  if (cleaned.isEmpty) return fallback;
  return cleaned.length <= 28 ? cleaned : '${cleaned.substring(0, 28)}…';
}
