import 'dart:io';

import 'package:arklores/core/evidence_board/evidence_board_models.dart';
import 'package:arklores/core/materials/material_document.dart';
import 'package:arklores/core/materials/material_provider.dart';
import 'package:arklores/core/userdata/user_data_provider.dart';
import 'package:arklores/core/userdata/user_data_store.dart';
import 'package:arklores/shared/l10n/l10n.dart';
import 'package:arklores/shared/providers/theme_provider.dart';
import 'package:arklores/shared/theme/ark_theme_tokens.dart';
import 'package:arklores/shared/theme/endfield_theme_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../support/gamedata_fixture.dart' show fastTestDatabaseFactory;

/// No-op [MaterialLibraryController] preventing headless E2E widget tests from
/// attempting to load bundled `terra.json.gz` assets from disk.
class IdleMaterialLibrary extends MaterialLibraryController {
  IdleMaterialLibrary(super.ref) : super(load: false) {
    state = const MaterialLibraryState();
  }

  @override
  Future<void> refresh({bool resume = false}) async {}

  @override
  Future<void> saveNote(UserMaterial note) async {}

  @override
  Future<void> remove(String id) async {}

  @override
  Future<void> select(MaterialSource source, bool enabled) async {}

  @override
  Future<void> index(String source) async {}
}

/// Opens a real SQLite FFI [UserDataStore] inside [dir] for true persistence
/// E2E verification.
UserDataStore openSqliteTestStore(
  Directory dir, {
  DateTime Function()? clock,
  String fileName = userDataFileName,
}) =>
    UserDataStore(
      factory: fastTestDatabaseFactory,
      path: p.join(dir.path, fileName),
      clock: clock,
    );

/// Wraps [home] in an isolated [ProviderScope] + [MaterialApp] with full EN/ZH
/// localization, Endfield Light / Ark Dark theme selection, and optional
/// reduced-motion (`disableAnimations: true`) simulation.
Widget wrapE2eApp({
  required UserDataStore store,
  required Widget home,
  bool dark = false,
  Locale locale = const Locale('zh'),
  bool disableAnimations = false,
  List<Override> extraOverrides = const [],
  String? scopeTag,
}) {
  return ProviderScope(
    key: ValueKey(
      'e2e-${scopeTag ?? ''}-${dark ? 'dark' : 'light'}-'
      '${locale.languageCode}-$disableAnimations-${identityHashCode(store)}',
    ),
    overrides: [
      userDataStoreProvider.overrideWith((ref) async => store),
      themeProvider.overrideWith(
        (ref) => ThemeNotifier(
          dark ? ArkThemeTokens() : EndfieldThemeTokens(),
          choice: dark ? AppTheme.ark : AppTheme.endfield,
        ),
      ),
      materialLibraryProvider.overrideWith(IdleMaterialLibrary.new),
      ...extraOverrides,
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        if (!disableAnimations) return child!;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        );
      },
      home: home,
    ),
  );
}

/// Builds a spoiler-free, multi-archetype board covering all 6 node kinds,
/// optional unplaced nodes, optional temporal/parallel conflicts, and all 5
/// axial edge kinds when [includeAllEdgeKinds] is set.
EvidenceBoardSnapshot buildStandardE2eBoard({
  String boardId = 'eb_e2e_std',
  String title = '外勤档案综合板',
  bool includeUnplaced = false,
  bool includeConflicts = false,
  bool includeAllEdgeKinds = false,
  DateTime? now,
}) {
  final ts = now ?? DateTime(2026, 12, 26, 10);
  final clusterA = EvidenceCluster(
    id: '${boardId}_c1',
    boardId: boardId,
    title: '前沿记录簇',
    subtitle: 'SECTOR ALPHA',
    patternIndex: 0,
    hexQ: 0,
    hexR: 0,
    sortOrder: 0,
    updatedAt: ts,
  );
  final clusterB = EvidenceCluster(
    id: '${boardId}_c2',
    boardId: boardId,
    title: '交叉验证簇',
    subtitle: 'SECTOR BETA',
    patternIndex: 2,
    hexQ: 2,
    hexR: 0,
    sortOrder: 1,
    updatedAt: ts,
  );

  final nQuote = EvidenceNode(
    id: '${boardId}_quote',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.quote,
    title: '中继站通信摘录',
    subtitle: 'LOG 01-A',
    speaker: '值守记录员',
    snippet: '零时前后主干线路的能耗读数出现三次阶跃。',
    ref: 'story:obt/main/level_main_01_beg.txt',
    lineStart: 12,
    lineEnd: 15,
    yearFrom: includeConflicts ? 1099 : 1094,
    yearTo: includeConflicts ? 1099 : 1094,
    hexQ: 0,
    hexR: 0,
    sortOrder: 0,
    createdAt: ts,
  );
  final nChar = EvidenceNode(
    id: '${boardId}_char',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.character,
    title: '勘测技师甲',
    subtitle: 'FIELD ENGINEER',
    speaker: '勘测技师甲',
    body: '负责外勤能源阵列维护与采样记录。',
    portraitId: 'char_002_amiya_1#1\$1',
    hexQ: 0,
    hexR: 2,
    sortOrder: 1,
    createdAt: ts.add(const Duration(seconds: 1)),
  );
  final nCg = EvidenceNode(
    id: '${boardId}_cg',
    boardId: boardId,
    clusterId: clusterA.id,
    kind: EvidenceNodeKind.cg,
    title: '观测塔外景画面',
    subtitle: 'VISUAL 01',
    artId: 'bg_command_room',
    artCategory: 'background',
    hexQ: -2,
    hexR: 1,
    sortOrder: 2,
    createdAt: ts.add(const Duration(seconds: 2)),
  );
  final nTimeline = EvidenceNode(
    id: '${boardId}_time',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.timeline,
    title: '早期阵列巡检事件',
    subtitle: 'ERA 1095',
    snippet: '巡检报告登记了次年启动的备用回路。',
    ref: 'record:timeline/sample_grid_01',
    timelineEventId: 'timeline/sample_grid_01',
    yearFrom: 1095,
    yearTo: 1096,
    isParallel: true,
    hexQ: 2,
    hexR: -1,
    sortOrder: 3,
    createdAt: ts.add(const Duration(seconds: 3)),
  );
  final nHyp = EvidenceNode(
    id: '${boardId}_hyp',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.hypothesis,
    title: '待证假说：回路共用',
    subtitle: 'OPEN HYPOTHESIS',
    body: '两次阶跃可能源自同一组地下备用线路。',
    verdict: EvidenceVerdict.unverified,
    requiredClues: 2,
    hexQ: 2,
    hexR: 1,
    sortOrder: 4,
    createdAt: ts.add(const Duration(seconds: 4)),
  );
  final nConc = EvidenceNode(
    id: '${boardId}_conc',
    boardId: boardId,
    clusterId: clusterB.id,
    kind: EvidenceNodeKind.conclusion,
    title: '阶段结论：线路已切换',
    subtitle: 'VERDICT',
    body: '结合通信记录与巡检文档可确认主备回路曾发生切换。',
    verdict: EvidenceVerdict.verified,
    yearFrom: 1097,
    yearTo: 1097,
    hexQ: 4,
    hexR: 0,
    sortOrder: 5,
    createdAt: ts.add(const Duration(seconds: 5)),
  );

  final unplaced = EvidenceNode(
    id: '${boardId}_unplaced',
    boardId: boardId,
    kind: EvidenceNodeKind.quote,
    title: '待布证补充摘录',
    snippet: '值班表底部附注提及临时断电十分钟。',
    ref: 'story:obt/main/level_main_02_beg.txt',
    lineStart: 30,
    lineEnd: 32,
    isPlaced: false,
    sortOrder: 6,
    createdAt: ts.add(const Duration(seconds: 6)),
  );

  final edges = <EvidenceEdge>[
    EvidenceEdge(
      id: '${boardId}_e_sup',
      boardId: boardId,
      fromNodeId: nQuote.id,
      toNodeId: nConc.id,
      kind: EvidenceEdgeKind.supports,
      label: '数据佐证',
      isGrounded: true,
      sortOrder: 0,
      createdAt: ts,
    ),
    if (includeConflicts)
      EvidenceEdge(
        id: '${boardId}_e_time_conflict',
        boardId: boardId,
        fromNodeId: nQuote.id,
        toNodeId: nTimeline.id,
        kind: EvidenceEdgeKind.timeline,
        label: '时序对照',
        isGrounded: true,
        sortOrder: 1,
        createdAt: ts,
      ),
    if (includeAllEdgeKinds) ...[
      if (!includeConflicts)
        EvidenceEdge(
          id: '${boardId}_e_time',
          boardId: boardId,
          fromNodeId: nQuote.id,
          toNodeId: nTimeline.id,
          kind: EvidenceEdgeKind.timeline,
          isGrounded: true,
          sortOrder: 1,
          createdAt: ts,
        ),
      EvidenceEdge(
        id: '${boardId}_e_contra',
        boardId: boardId,
        fromNodeId: nTimeline.id,
        toNodeId: nConc.id,
        kind: EvidenceEdgeKind.contradicts,
        label: '年份分歧',
        isGrounded: true,
        sortOrder: 2,
        createdAt: ts,
      ),
      EvidenceEdge(
        id: '${boardId}_e_ident',
        boardId: boardId,
        fromNodeId: nChar.id,
        toNodeId: nQuote.id,
        kind: EvidenceEdgeKind.identity,
        label: '同一记录人',
        isGrounded: false,
        sortOrder: 3,
        createdAt: ts,
      ),
      EvidenceEdge(
        id: '${boardId}_e_hyp',
        boardId: boardId,
        fromNodeId: nHyp.id,
        toNodeId: nConc.id,
        kind: EvidenceEdgeKind.hypothesis,
        label: '待补证推演',
        isGrounded: false,
        sortOrder: 4,
        createdAt: ts,
      ),
    ],
  ];

  return EvidenceBoardSnapshot(
    board: EvidenceBoard(
      id: boardId,
      title: title,
      subtitle: 'E2E BOARD',
      createdAt: ts,
      updatedAt: ts,
    ),
    clusters: [clusterA, clusterB],
    nodes: [
      nQuote,
      nChar,
      nCg,
      nTimeline,
      nHyp,
      nConc,
      if (includeUnplaced) unplaced,
    ],
    edges: edges,
  );
}

/// Builds a large multi-cluster board with [nodeCount] placed nodes on
/// non-colliding hex coordinates for LOD collapse, culling, and layout stress
/// tests.
EvidenceBoardSnapshot buildLargeE2eBoard({
  String boardId = 'eb_e2e_large',
  int nodeCount = 48,
  int clusterCount = 4,
  DateTime? now,
}) {
  final ts = now ?? DateTime(2026, 12, 26, 12);
  final clusters = [
    for (var c = 0; c < clusterCount; c++)
      EvidenceCluster(
        id: '${boardId}_c$c',
        boardId: boardId,
        title: '归档分区 ${c + 1}',
        subtitle: 'ARCHIVE SECTOR 0${c + 1}',
        patternIndex: c % 4,
        hexQ: c * 6,
        hexR: 0,
        sortOrder: c,
        updatedAt: ts,
      ),
  ];

  final nodes = <EvidenceNode>[];
  final edges = <EvidenceEdge>[];
  const colsPerCluster = 4;

  for (var i = 0; i < nodeCount; i++) {
    final cIdx = i % clusterCount;
    final localIdx = i ~/ clusterCount;
    final q = cIdx * 6 + (localIdx % colsPerCluster);
    final r = localIdx ~/ colsPerCluster;
    final kind = EvidenceNodeKind.values[i % EvidenceNodeKind.values.length];
    final node = EvidenceNode(
      id: '${boardId}_n$i',
      boardId: boardId,
      clusterId: clusters[cIdx].id,
      kind: kind,
      title: '档案条目 ${i + 1}',
      subtitle: 'ITEM ${(i + 1).toString().padLeft(2, '0')}',
      snippet: '归档线索摘要第 ${i + 1} 号记录。',
      ref: kind == EvidenceNodeKind.quote
          ? 'story:obt/main/level_archive_${(i % 5) + 1}.txt'
          : '',
      lineStart: kind == EvidenceNodeKind.quote ? i + 1 : null,
      lineEnd: kind == EvidenceNodeKind.quote ? i + 2 : null,
      yearFrom: 1090 + (i % 10),
      yearTo: 1090 + (i % 10),
      verdict: kind == EvidenceNodeKind.conclusion
          ? EvidenceVerdict.verified
          : EvidenceVerdict.unverified,
      hexQ: q,
      hexR: r,
      sortOrder: i,
      createdAt: ts.add(Duration(seconds: i)),
    );
    nodes.add(node);
    if (i > 0 && i % 3 != 0) {
      edges.add(
        EvidenceEdge(
          id: '${boardId}_e$i',
          boardId: boardId,
          fromNodeId: nodes[i - 1].id,
          toNodeId: node.id,
          kind: EvidenceEdgeKind.supports,
          isGrounded: nodes[i - 1].hasSource,
          sortOrder: edges.length,
          createdAt: ts.add(Duration(seconds: i)),
        ),
      );
    }
  }

  return EvidenceBoardSnapshot(
    board: EvidenceBoard(
      id: boardId,
      title: '大型档案压力测试板',
      subtitle: 'STRESS ARCHIVE',
      createdAt: ts,
      updatedAt: ts,
    ),
    clusters: clusters,
    nodes: nodes,
    edges: edges,
  );
}
