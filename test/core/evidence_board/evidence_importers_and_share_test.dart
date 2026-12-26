import 'dart:convert';

import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/evidence_board/evidence_importers.dart';
import 'package:arklores/core/evidence_board/evidence_share.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:arklores/features/library/hex_graph/hex_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 25, 14);

  group('Zero-Token Importers & Starter Templates', () {
    test('buildBoardFromAiAnswer extracts clusters, citations, verdict & steps',
        () {
      const answer = '''
[STORY_ANSWER: status=answered]
[FACT_CHECK_VERDICT:refuted]

## 现场记录核对

- 行动前的记录表明小队并未进入北侧通道（出处：`obt/main/level_main_01-01_beg.txt:12-16`、`record:timeline/ab12cd`）。

## 补充资料与条目

- 档案资料明确指出该装置于次年才启用（见 `material:terra@1:4-6`、`wiki:prts:65528@430715:1-2`）。
''';

      final snap = buildBoardFromAiAnswer(
        title: '通道核查',
        renderedMarkdown: answer,
        question: '小队是否提前进入北侧通道？',
        now: now,
      );

      expect(snap.clusters, hasLength(2));
      expect(snap.clusters.map((c) => c.title), ['现场记录核对', '补充资料与条目']);

      final refs = snap.nodes.map((n) => n.ref).where((r) => r.isNotEmpty).toSet();
      expect(refs, contains('story:obt/main/level_main_01-01_beg.txt'));
      expect(refs, contains('record:timeline/ab12cd'));
      expect(refs, contains('material:terra@1:4-6'));
      expect(refs, contains('wiki:prts:65528@430715:1-2'));

      final conclusions = snap.nodes
          .where((n) => n.kind == EvidenceNodeKind.conclusion)
          .toList();
      expect(conclusions, isNotEmpty);
      expect(
        conclusions.every((c) => c.verdict == EvidenceVerdict.refuted),
        isTrue,
      );
      expect(snap.edges.every((e) => e.isGrounded), isTrue);
      expect(snap.steps, isNotEmpty);
      expect(snap.steps.last.action, EvidenceStepAction.overview);

      // No overlapping hex cells.
      final coords = {
        for (final n in snap.placedNodes) HexCoord(n.hexQ, n.hexR),
      };
      expect(coords.length, snap.placedNodes.length);
    });

    test('buildBoardFromBookmarks groups by folder or collection and keeps notes',
        () {
      final bookmarks = [
        BookmarkEntry(
          id: 'b1',
          ref: 'story:obt/main/level_01.txt',
          title: '第一章',
          lineIndex: 4,
          endLineIndex: 6,
          speaker: '阿米娅',
          snippet: '第一条引文',
          quote: '完整的第一条多行引文',
          collectionTitle: '主线集',
          folderIds: const {'f1'},
          note: '值得重点核对',
          createdAt: now,
          updatedAt: now,
        ),
        BookmarkEntry(
          id: 'b2',
          ref: 'story:obt/side/level_s1.txt',
          title: '支线一',
          lineIndex: 20,
          endLineIndex: 21,
          speaker: '博士',
          snippet: '第二条引文',
          quote: '完整的第二条引文',
          collectionTitle: '支线合集',
          note: '时间线索',
          createdAt: now.add(const Duration(minutes: 1)),
          updatedAt: now,
        ),
      ];

      final snap = buildBoardFromBookmarks(
        title: '我的书签考据',
        bookmarks: bookmarks,
        folderNames: const {'f1': '核心线索夹'},
        now: now,
      );

      expect(snap.clusters.map((c) => c.title).toSet(), {'核心线索夹', '支线合集'});
      expect(snap.nodes, hasLength(2));
      expect(snap.nodes.first.snippet, '完整的第一条多行引文');
      expect(snap.nodes.first.body, '值得重点核对');
      expect(snap.nodes.first.lineStart, 4);
      expect(snap.nodes.first.lineEnd, 6);
      expect(snap.steps, isNotEmpty);
    });

    test('all 4 generic starter templates build valid spoiler-free boards', () {
      for (final info in evidenceStarterTemplates) {
        final snap = buildStarterTemplate(
          info.key,
          title: info.title,
          now: now,
        );
        expect(snap.board.title, info.title);
        final coords = {
          for (final n in snap.placedNodes) HexCoord(n.hexQ, n.hexR),
        };
        expect(coords.length, snap.placedNodes.length);
        if (info.key == 'blank') {
          expect(snap.nodes, isEmpty);
        } else {
          expect(snap.nodes, isNotEmpty);
          expect(snap.edges, isNotEmpty);
          expect(snap.steps, isNotEmpty);
        }
      }
    });
  });

  group('Markdown & Copyright-Safe .arkboard.json Export/Import', () {
    test('exportBoardToMarkdown formats clusters, quotes, edges and warnings',
        () {
      final snap = buildStarterTemplate(
        'timeline_audit',
        title: '时间线核对报告',
        now: now,
      );
      final md = exportBoardToMarkdown(snap);
      expect(md, contains('# 时间线核对报告'));
      expect(md, contains('## 主线脉络'));
      expect(md, contains('## 关系链路'));
    });

    test('arkboard.json round-trips topology with fresh IDs and copyright safety',
        () {
      final original = EvidenceBoardSnapshot(
        board: EvidenceBoard(
          id: 'orig_board',
          title: '分享板测试',
          subtitle: 'SHARE TEST',
          createdAt: now,
          updatedAt: now,
        ),
        clusters: [
          EvidenceCluster(
            id: 'orig_c1',
            boardId: 'orig_board',
            title: '专题一',
            patternIndex: 1,
            updatedAt: now,
          ),
        ],
        nodes: [
          EvidenceNode(
            id: 'orig_n1',
            boardId: 'orig_board',
            clusterId: 'orig_c1',
            kind: EvidenceNodeKind.quote,
            title: '资料引文',
            ref: 'material:terra@1:10-12',
            lineStart: 10,
            lineEnd: 12,
            snippet: '甲' * 500,
            portraitId: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUg==',
            artId: 'bg_command_room',
            createdAt: now,
          ),
          EvidenceNode(
            id: 'orig_n2',
            boardId: 'orig_board',
            clusterId: 'orig_c1',
            kind: EvidenceNodeKind.quote,
            title: '剧情引文',
            ref: 'story:obt/main/level_01.txt',
            snippet: '乙' * 400,
            portraitId: 'char_002_amiya_1#5\$1',
            createdAt: now,
          ),
        ],
        edges: [
          EvidenceEdge(
            id: 'orig_e1',
            boardId: 'orig_board',
            fromNodeId: 'orig_n1',
            toNodeId: 'orig_n2',
            kind: EvidenceEdgeKind.supports,
            isGrounded: true,
            createdAt: now,
          ),
        ],
        steps: const [
          EvidenceStep(
            id: 'orig_s0',
            boardId: 'orig_board',
            stepIndex: 0,
            action: EvidenceStepAction.appear,
            targetNodeIds: ['orig_n1'],
            targetEdgeIds: ['orig_e1'],
            caption: '演示字幕',
          ),
        ],
      );

      final exported = exportBoardToArkboardJson(original);
      expect(exported, isNot(contains('data:image/png;base64')));

      final decoded = jsonDecode(exported) as Map<String, Object?>;
      expect(decoded['schema_version'], arkboardSchemaVersion);

      final imported = importBoardFromArkboardJson(exported, now: now);
      // Fresh IDs avoid collisions with original.
      expect(imported.board.id, isNot('orig_board'));
      expect(imported.clusters.single.id, isNot('orig_c1'));
      expect(imported.nodes.first.id, isNot('orig_n1'));
      expect(imported.edges.single.id, isNot('orig_e1'));

      // Topology & references preserved cleanly.
      expect(imported.nodes.first.clusterId, imported.clusters.single.id);
      expect(imported.edges.single.fromNodeId, imported.nodes[0].id);
      expect(imported.edges.single.toNodeId, imported.nodes[1].id);
      expect(imported.steps.single.targetNodeIds, [imported.nodes[0].id]);
      expect(imported.steps.single.targetEdgeIds, [imported.edges.single.id]);

      // Copyright snippet caps & data-URI stripping enforced.
      expect(
        imported.nodes[0].snippet.length,
        lessThanOrEqualTo(arkboardBundledMaterialSnippetLength),
      );
      expect(imported.nodes[0].portraitId, isEmpty);
      expect(imported.nodes[0].artId, 'bg_command_room');
      expect(
        imported.nodes[1].snippet.length,
        lessThanOrEqualTo(arkboardMaxSnippetLength),
      );
      expect(imported.nodes[1].portraitId, 'char_002_amiya_1#5\$1');
    });

    test('importBoardFromArkboardJson rejects malformed or unsupported schema',
        () {
      expect(
        () => importBoardFromArkboardJson('not json'),
        throwsFormatException,
      );
      expect(
        () => importBoardFromArkboardJson('{"schema_version": 99, "board": {}}'),
        throwsFormatException,
      );
      expect(
        () => importBoardFromArkboardJson('{"schema_version": 1}'),
        throwsFormatException,
      );
    });

    test(
      'importBoardFromArkboardJson throws FormatException on non-numeric schema_version and malformed field types',
      () {
        const badPayloads = <String>[
          // Non-numeric / non-integer schema_version (previously crashed with _TypeError)
          '{"schema_version": "1", "board": {}}',
          '{"schema_version": true, "board": {}}',
          '{"schema_version": {}, "board": {}}',
          '{"schema_version": [1], "board": {}}',
          '{"schema_version": 1.5, "board": {}}',
          '{"schema_version": null, "board": {}}',
          // Malformed root metadata & collection containers
          '{"schema_version": 1, "format": 123, "board": {}}',
          '{"schema_version": 1, "exported_at": {}, "board": {}}',
          '{"schema_version": 1, "board": {}, "clusters": "bad"}',
          '{"schema_version": 1, "board": {}, "nodes": {}}',
          '{"schema_version": 1, "board": {}, "edges": 42}',
          '{"schema_version": 1, "board": {}, "steps": true}',
          '{"schema_version": 1, "board": {}, "clusters": [123]}',
          '{"schema_version": 1, "board": {}, "nodes": ["bad"]}',
          '{"schema_version": 1, "board": {}, "edges": [null]}',
          '{"schema_version": 1, "board": {}, "steps": [true]}',
          // Malformed board fields
          '{"schema_version": 1, "board": {"title": 123}}',
          '{"schema_version": 1, "board": {"auto_flow": ["topo"]}}',
          '{"schema_version": 1, "board": {"created_at": []}}',
          '{"schema_version": 1, "board": {"created_at": 99999999999999999}}',
          // Malformed cluster fields
          '{"schema_version": 1, "board": {}, "clusters": [{"title": 42}]}',
          '{"schema_version": 1, "board": {}, "clusters": [{"hex_q": "0"}]}',
          '{"schema_version": 1, "board": {}, "clusters": [{"is_collapsed": "yes"}]}',
          // Malformed node fields
          '{"schema_version": 1, "board": {}, "nodes": [{"title": 99}]}',
          '{"schema_version": 1, "board": {}, "nodes": [{"hex_q": "zero"}]}',
          '{"schema_version": 1, "board": {}, "nodes": [{"line_start": true}]}',
          '{"schema_version": 1, "board": {}, "nodes": [{"is_parallel": "true"}]}',
          '{"schema_version": 1, "board": {}, "nodes": [{"created_at": {}}]}',
          // Malformed edge fields
          '{"schema_version": 1, "board": {}, "edges": [{"from_node_id": 1}]}',
          '{"schema_version": 1, "board": {}, "edges": [{"is_grounded": "yes"}]}',
          '{"schema_version": 1, "board": {}, "edges": [{"sort_order": "0"}]}',
          // Malformed step fields
          '{"schema_version": 1, "board": {}, "steps": [{"action": 5}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"step_index": "0"}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"camera_scale": "1.0"}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"target_node_ids": "n1"}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"target_node_ids": [123]}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"target_edge_ids": {"a": 1}}]}',
          // Extreme hex coordinates that could overflow axial/hull geometry
          '{"schema_version": 1, "board": {}, "nodes": [{"hex_q": 1e308, "hex_r": 0}]}',
          '{"schema_version": 1, "board": {}, "nodes": [{"hex_q": 0, "hex_r": -999999}]}',
          '{"schema_version": 1, "board": {}, "clusters": [{"hex_q": 50000, "hex_r": 0}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"camera_target_q": 1e308, "camera_target_r": 0}]}',
          '{"schema_version": 1, "board": {}, "steps": [{"camera_target_q": 0, "camera_target_r": -50000}]}',
        ];

        for (final payload in badPayloads) {
          expect(
            () => importBoardFromArkboardJson(payload),
            throwsA(isA<FormatException>()),
            reason: 'Expected FormatException for payload: $payload',
          );
        }
      },
    );
  });
}
