import 'package:arklores/core/evidence_board/evidence_auto_flow.dart';
import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_consistency.dart';
import 'package:arklores/core/evidence_board/evidence_hex_layout.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseTime = DateTime(2026, 12, 25, 12);

  EvidenceBoard makeBoard({
    EvidenceFlowStrategy autoFlow = EvidenceFlowStrategy.topo,
  }) =>
      EvidenceBoard(
        id: 'eb_test',
        title: '测试考据板',
        autoFlow: autoFlow,
        createdAt: baseTime,
        updatedAt: baseTime,
      );

  group('Offline Canon Radar & Contradiction Sentinel', () {
    test('detects temporal inversion and parallel-worldline mixing', () {
      final n1 = EvidenceNode(
        id: 'n1',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.timeline,
        title: '后期事件',
        yearFrom: 1099,
        yearTo: 1100,
        createdAt: baseTime,
      );
      final n2 = EvidenceNode(
        id: 'n2',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.timeline,
        title: '早期事件',
        yearFrom: 1095,
        yearTo: 1097,
        isParallel: true,
        createdAt: baseTime,
      );
      final n3 = EvidenceNode(
        id: 'n3',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.timeline,
        title: '重叠年代事件',
        yearFrom: 1098,
        yearTo: 1101,
        createdAt: baseTime,
      );
      final snap = EvidenceBoardSnapshot(
        board: makeBoard(),
        nodes: [n1, n2, n3],
        edges: [
          const EvidenceEdge(
            id: 'e_bad',
            boardId: 'eb_test',
            fromNodeId: 'n1',
            toNodeId: 'n2',
            kind: EvidenceEdgeKind.supports,
          ),
          const EvidenceEdge(
            id: 'e_ok',
            boardId: 'eb_test',
            fromNodeId: 'n1',
            toNodeId: 'n3',
            kind: EvidenceEdgeKind.timeline,
          ),
          // Contradicts edge should not generate a duplicate timeline warning.
          const EvidenceEdge(
            id: 'e_contra',
            boardId: 'eb_test',
            fromNodeId: 'n1',
            toNodeId: 'n2',
            kind: EvidenceEdgeKind.contradicts,
          ),
        ],
      );

      final warnings = detectContradictions(snap);
      expect(warnings, hasLength(2));
      expect(
        warnings.map((w) => w.kind).toSet(),
        {
          EvidenceContradictionKind.temporalInversion,
          EvidenceContradictionKind.parallelWorldlineMix,
        },
      );
      expect(warnings.every((w) => w.edgeId == 'e_bad'), isTrue);
      expect(
        warnings.every((w) => w.disclaimer == terraTimelineDisclaimer),
        isTrue,
      );
      // Distinct conflict edges: e_bad + e_contra.
      expect(countBoardConflicts(snap), 2);
    });

    test('findRelatedBookmarkLeads matches unpinned same-ref and keyword leads',
        () {
      final snap = EvidenceBoardSnapshot(
        board: makeBoard(),
        nodes: [
          EvidenceNode(
            id: 'n1',
            boardId: 'eb_test',
            kind: EvidenceNodeKind.quote,
            title: '罗德岛航行日志',
            ref: 'story:obt/main/level_01.txt',
            lineStart: 10,
            lineEnd: 12,
            speaker: '凯尔希',
            snippet: '已经钉选的片段',
            createdAt: baseTime,
          ),
        ],
      );
      final bookmarks = [
        // Already pinned -> excluded.
        BookmarkEntry(
          id: 'b_pinned',
          ref: 'story:obt/main/level_01.txt',
          title: '主线序章',
          lineIndex: 11,
          endLineIndex: 11,
          speaker: '凯尔希',
          snippet: '已经钉选的片段',
          quote: '已经钉选的片段',
          note: '',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
        // Same ref, different line -> highest score lead.
        BookmarkEntry(
          id: 'b_same_ref',
          ref: 'story:obt/main/level_01.txt',
          title: '主线序章',
          lineIndex: 55,
          endLineIndex: 58,
          speaker: '凯尔希',
          snippet: '未钉选的关键补充',
          quote: '未钉选的关键补充',
          note: '',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
        // Different ref, overlapping speaker keyword -> secondary lead.
        BookmarkEntry(
          id: 'b_keyword',
          ref: 'story:obt/main/level_09.txt',
          title: '第九章片段',
          lineIndex: 3,
          endLineIndex: 4,
          speaker: '凯尔希',
          snippet: '另一段相关台词',
          quote: '另一段相关台词',
          note: '',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
        // Completely unrelated -> excluded.
        BookmarkEntry(
          id: 'b_other',
          ref: 'story:obt/side/other.txt',
          title: '无关条目',
          lineIndex: 1,
          speaker: '路人甲',
          snippet: '天气不错',
          quote: '天气不错',
          note: '',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
      ];

      final leads = findRelatedBookmarkLeads(snap, bookmarks);
      expect(leads.map((l) => l.bookmark.id), ['b_same_ref', 'b_keyword']);
      expect(leads.first.score, greaterThan(leads.last.score));
    });
  });

  group('Hex Layout & Dynamic Fused Hull Geometry', () {
    test('findNearestFreeHex spirals outward deterministically', () {
      final occupied = <HexCoord>{
        const HexCoord(0, 0),
        for (final d in hexNeighborDirs) d,
      };
      final free = findNearestFreeHex(const HexCoord(0, 0), occupied);
      expect(occupied.contains(free), isFalse);
      // Should be on ring 2 (cube distance == 2).
      final cubeDist = ((free.q.abs() + free.r.abs() + (-free.q - free.r).abs()) /
              2)
          .round();
      expect(cubeDist, 2);
    });

    test('computeHexTidy produces zero collisions for all 3 presets', () {
      final c1 = EvidenceCluster(
        id: 'c1',
        boardId: 'eb_test',
        title: '簇 A',
        sortOrder: 0,
        updatedAt: baseTime,
      );
      final c2 = EvidenceCluster(
        id: 'c2',
        boardId: 'eb_test',
        title: '簇 B',
        sortOrder: 1,
        updatedAt: baseTime,
      );
      final nodes = [
        EvidenceNode(
          id: 'a',
          boardId: 'eb_test',
          clusterId: 'c1',
          kind: EvidenceNodeKind.quote,
          title: '前提 A',
          yearFrom: 1094,
          sortOrder: 0,
          createdAt: baseTime,
        ),
        EvidenceNode(
          id: 'b',
          boardId: 'eb_test',
          clusterId: 'c1',
          kind: EvidenceNodeKind.quote,
          title: '前提 B',
          yearFrom: 1096,
          sortOrder: 1,
          createdAt: baseTime,
        ),
        EvidenceNode(
          id: 'c',
          boardId: 'eb_test',
          clusterId: 'c2',
          kind: EvidenceNodeKind.conclusion,
          title: '结论 C',
          yearFrom: 1098,
          sortOrder: 2,
          createdAt: baseTime,
        ),
        EvidenceNode(
          id: 'd',
          boardId: 'eb_test',
          clusterId: 'c2',
          kind: EvidenceNodeKind.hypothesis,
          title: '无年份假说 D',
          sortOrder: 3,
          createdAt: baseTime,
        ),
      ];
      final snap = EvidenceBoardSnapshot(
        board: makeBoard(),
        clusters: [c1, c2],
        nodes: nodes,
        edges: const [
          EvidenceEdge(
            id: 'e1',
            boardId: 'eb_test',
            fromNodeId: 'a',
            toNodeId: 'c',
          ),
          EvidenceEdge(
            id: 'e2',
            boardId: 'eb_test',
            fromNodeId: 'b',
            toNodeId: 'c',
          ),
        ],
      );

      for (final preset in HexTidyPreset.values) {
        final coords = computeHexTidy(snap, preset);
        expect(coords, hasLength(4));
        expect(coords.values.toSet(), hasLength(4));
      }

      // Causal flow puts conclusion C strictly to the right of premises A & B.
      final causal = computeHexTidy(snap, HexTidyPreset.causalFlow);
      expect(causal['c']!.q, greaterThan(causal['a']!.q));
      expect(causal['c']!.q, greaterThan(causal['b']!.q));

      // Chronological puts dated years in ascending q, and undated D furthest right.
      final chrono = computeHexTidy(snap, HexTidyPreset.chronological);
      expect(chrono['a']!.q, lessThan(chrono['b']!.q));
      expect(chrono['b']!.q, lessThan(chrono['c']!.q));
      expect(chrono['d']!.q, greaterThan(chrono['c']!.q));
    });

    test('computeClusterHullSegments and loops fuse adjacent hex territories',
        () {
      final singleSegs = computeClusterHullSegments(
        {const HexCoord(0, 0)},
        40,
      );
      expect(singleSegs, hasLength(6));

      final pairSegs = computeClusterHullSegments(
        {const HexCoord(0, 0), const HexCoord(1, 0)},
        40,
      );
      // Two adjacent hexes share 1 internal edge -> 12 - 2 = 10 outer segments.
      expect(pairSegs, hasLength(10));

      final loops = computeClusterHullLoops(
        {const HexCoord(0, 0), const HexCoord(1, 0)},
        40,
      );
      expect(loops, hasLength(1));
      expect(loops.single, hasLength(10));

      final paddedSegs = computeClusterHullSegments(
        {const HexCoord(0, 0)},
        40,
        includeOneRingPadding: true,
      );
      // 7-hex flower perimeter has 18 outer edges.
      expect(paddedSegs, hasLength(18));
    });
  });

  group('Auto-Flow Storyboard Compiler', () {
    test('compiles topo (with cycle resilience), timeline, and created steps',
        () {
      final n1 = EvidenceNode(
        id: 'n1',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.quote,
        title: '线索一',
        yearFrom: 1098,
        sortOrder: 0,
        createdAt: baseTime.add(const Duration(minutes: 2)),
      );
      final n2 = EvidenceNode(
        id: 'n2',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.conclusion,
        title: '被证伪推论',
        verdict: EvidenceVerdict.refuted,
        yearFrom: 1095,
        sortOrder: 1,
        createdAt: baseTime,
      );
      final n3 = EvidenceNode(
        id: 'n3',
        boardId: 'eb_test',
        kind: EvidenceNodeKind.conclusion,
        title: '最终结论',
        verdict: EvidenceVerdict.verified,
        sortOrder: 2,
        createdAt: baseTime.add(const Duration(minutes: 1)),
      );

      // Introduce a cycle n2 <-> n3 plus premise n1 -> n2.
      final snap = EvidenceBoardSnapshot(
        board: makeBoard(),
        nodes: [n1, n2, n3],
        edges: const [
          EvidenceEdge(
            id: 'e1',
            boardId: 'eb_test',
            fromNodeId: 'n1',
            toNodeId: 'n2',
          ),
          EvidenceEdge(
            id: 'e2',
            boardId: 'eb_test',
            fromNodeId: 'n2',
            toNodeId: 'n3',
          ),
          EvidenceEdge(
            id: 'e3',
            boardId: 'eb_test',
            fromNodeId: 'n3',
            toNodeId: 'n2',
          ),
        ],
      );

      final topoSteps = compileAutoFlowSteps(
        snap,
        strategy: EvidenceFlowStrategy.topo,
      );
      expect(topoSteps.first.targetNodeIds, ['n1']);
      expect(topoSteps.first.action, EvidenceStepAction.appear);
      expect(
        topoSteps.any((s) => s.action == EvidenceStepAction.refute),
        isTrue,
      );
      expect(
        topoSteps.any((s) => s.action == EvidenceStepAction.reveal),
        isTrue,
      );
      expect(topoSteps.last.action, EvidenceStepAction.overview);
      expect(topoSteps.last.targetNodeIds.toSet(), {'n1', 'n2', 'n3'});

      // Timeline strategy orders 1095 -> 1098 -> undated -> overview.
      final timeSteps = compileAutoFlowSteps(
        snap,
        strategy: EvidenceFlowStrategy.timeline,
      );
      expect(
        timeSteps.take(3).map((s) => s.targetNodeIds.single).toList(),
        ['n2', 'n1', 'n3'],
      );

      // Created strategy orders n2 (t+0) -> n3 (t+1) -> n1 (t+2) -> overview.
      final createdSteps = compileAutoFlowSteps(
        snap,
        strategy: EvidenceFlowStrategy.created,
      );
      expect(
        createdSteps.take(3).map((s) => s.targetNodeIds.single).toList(),
        ['n2', 'n3', 'n1'],
      );
    });

    test('computeStepDurationMs clamps formula and respects explicit duration',
        () {
      expect(computeStepDurationMs(''), 2000);
      expect(computeStepDurationMs('一二三四五六七八九十'), 2550);
      expect(computeStepDurationMs('x' * 200), 7500);
      expect(computeStepDurationMs('短字幕', 4200), 4200);
    });
  });
}
