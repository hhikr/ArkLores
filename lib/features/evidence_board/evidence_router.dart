/// Unified Evidence Board ecosystem router: Jump-to-Source across all
/// ArkLores citation schemes, Reverse AI Verification & Paste-Back loop,
/// Save Markdown to "我的资料", and 1-tap "钉到证据板" Pin Sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/agent/story_answer.dart';
import '../../core/evidence_board/evidence_board_models.dart';
import '../../core/evidence_board/evidence_board_provider.dart';
import '../../core/evidence_board/evidence_hex_layout.dart';
import '../../core/evidence_board/evidence_importers.dart';
import '../../core/library/story_art.dart';
import '../../core/materials/material_provider.dart';
import '../../core/userdata/library_ref.dart';
import '../../core/userdata/user_data_provider.dart';
import '../../core/userdata/user_data_store.dart';
import '../../shared/providers/handoff_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/smooth_page_route.dart';
import '../ai/bookmark_navigation.dart';
import '../ai/investigation_ui.dart';
import '../ai/widgets/story_answer_body.dart';
import '../library/hex_graph/hex_geometry.dart';
import '../library/material_pages.dart';
import '../library/portrait_sheet.dart';
import '../library/story_art_viewer.dart';
import 'evidence_board_page.dart';
import 'evidence_boards_page.dart';
import 'evidence_l10n.dart';

/// Opens the Evidence Boards Hub page.
Future<void> openEvidenceBoardsPage(BuildContext context) =>
    Navigator.of(context).push(
      smoothPageRoute<void>(
        frosted: true,
        builder: (_) => const EvidenceBoardsPage(),
      ),
    );

/// Opens a specific Evidence Board workspace by [boardId].
Future<void> openEvidenceBoardPage(BuildContext context, String boardId) =>
    Navigator.of(context).push(
      smoothPageRoute<void>(
        builder: (_) => EvidenceBoardPage(boardId: boardId),
      ),
    );

({String pageId, int start, int end}) _parseRangeRef(
  String rawRef,
  int? fallbackStart,
  int? fallbackEnd,
) {
  final match = RegExp(r'^(.*):(\d+)(?:-(\d+))?$').firstMatch(rawRef.trim());
  if (match != null) {
    final s = int.tryParse(match.group(2) ?? '') ?? (fallbackStart ?? 0);
    final e = int.tryParse(match.group(3) ?? '') ?? (fallbackEnd ?? s);
    return (pageId: match.group(1)!, start: s, end: e < s ? s : e);
  }
  final s = fallbackStart ?? 0;
  final e = fallbackEnd ?? s;
  return (pageId: rawRef.trim(), start: s, end: e < s ? s : e);
}

/// Unified Jump-to-Source router for every Evidence Board node archetype &
/// ArkLores reference scheme (`story:`, `user:`, `record:`, `document:`,
/// `material:`, `wiki:`, plus `character` portrait sheets and `cg` art viewer).
Future<void> openEvidenceNodeSource(
  BuildContext context,
  WidgetRef ref,
  EvidenceNode node,
) async {
  final trimmedRef = node.ref.trim();

  // Direct portrait preview when a character node has no textual source ref.
  if (node.kind == EvidenceNodeKind.character &&
      trimmedRef.isEmpty &&
      (node.portraitId.trim().isNotEmpty || node.speaker.trim().isNotEmpty)) {
    await showPortraitSheet(
      context,
      speaker: node.speaker.trim().isNotEmpty ? node.speaker.trim() : node.title,
      sprite: node.portraitId.trim().isEmpty ? null : node.portraitId.trim(),
      origin: PortraitOrigin.materials,
    );
    return;
  }

  // Direct CG viewer when a CG node carries a story art identifier.
  if (node.kind == EvidenceNodeKind.cg && node.artId.trim().isNotEmpty) {
    final storyId = trimmedRef.startsWith('story:')
        ? trimmedRef.substring('story:'.length)
        : '';
    await openArtViewer(
      context,
      pages: [
        ArtViewerPage.story(
          storyId: storyId,
          shot: StoryArtShot(
            kind: 'cg',
            image: node.artId.trim(),
            at: node.lineStart ?? 0,
          ),
          storyTitle: node.title,
        ),
      ],
      initial: 0,
    );
    return;
  }

  // Wiki citation ref: `wiki:<site>:<page>@<ver>:<pStart>-<pEnd>`
  if (trimmedRef.startsWith('wiki:')) {
    final parsed = _parseRangeRef(trimmedRef, node.lineStart, node.lineEnd);
    await showAppSheet<void>(
      context,
      (_) => PlainSheet(
        child: WikiCitationSheet(
          pageId: parsed.pageId,
          range: CitedRange(parsed.start, parsed.end),
        ),
      ),
    );
    return;
  }

  // Material citation ref: `material:<docId>@<ver>:<pStart>-<pEnd>`
  if (trimmedRef.startsWith('material:')) {
    final parsed = _parseRangeRef(trimmedRef, node.lineStart, node.lineEnd);
    await Navigator.of(context).push(
      smoothPageRoute<void>(
        frosted: true,
        builder: (_) => MaterialReaderPage(
          pageId: parsed.pageId,
          start: parsed.start,
          end: parsed.end,
        ),
      ),
    );
    return;
  }

  // Canonical LibraryRef (`story:`, `user:`, `record:timeline/`,
  // `record:material/`, `record:collection/`, `document:`) routed via
  // `openBookmark` so `StoryReaderPage` automatically applies `reanchorLine`.
  final parsedLib = LibraryRef.tryParse(trimmedRef);
  if (parsedLib != null) {
    final isKnownRecord = parsedLib.kind != LibraryRefKind.record ||
        parsedLib.id.startsWith('timeline/') ||
        parsedLib.id.startsWith('material/') ||
        parsedLib.id.startsWith('collection/');
    if (isKnownRecord) {
      final start = node.lineStart ?? 0;
      final end = node.lineEnd ?? start;
      final quoteText =
          node.snippet.trim().isNotEmpty ? node.snippet : node.body;
      final synthetic = BookmarkEntry(
        id: 'eb_jump_${node.id}',
        ref: trimmedRef,
        title: node.title,
        lineIndex: start,
        endLineIndex: end < start ? start : end,
        snippet: quoteText,
        quote: quoteText,
        speaker: node.speaker,
        note: node.body,
        collectionTitle: node.subtitle,
        createdAt: node.createdAt,
        updatedAt: node.updatedAt,
      );
      await openBookmark(context, ref, synthetic);
      return;
    }
    // Generic record ID (e.g. operator file, enemy, medal, item)
    await showCitedRecord(context, ref, parsedLib.id);
    return;
  }

  // Secondary portrait / CG fallbacks even on non-character/cg cards.
  if (node.portraitId.trim().isNotEmpty) {
    await showPortraitSheet(
      context,
      speaker: node.speaker.trim().isNotEmpty ? node.speaker.trim() : node.title,
      sprite: node.portraitId.trim(),
      origin: PortraitOrigin.materials,
    );
    return;
  }
  if (node.artId.trim().isNotEmpty) {
    await openArtViewer(
      context,
      pages: [
        ArtViewerPage.story(
          storyId: '',
          shot: StoryArtShot(
            kind: 'cg',
            image: node.artId.trim(),
            at: node.lineStart ?? 0,
          ),
          storyTitle: node.title,
        ),
      ],
      initial: 0,
    );
    return;
  }

  if (context.mounted) {
    showToast(context, evidenceL10n(context).evidenceSourceUnavailable);
  }
}

/// Builds a clean, generic lore-investigation verification prompt from the
/// selected nodes and optional edge (no question-type special casing).
String buildEvidenceVerificationPrompt(
  EvidenceBoardSnapshot snapshot,
  Set<String> nodeIds,
  String? edgeId,
) {
  final buf = StringBuffer()
    ..writeln('请帮我依据剧情与档案原文查证以下证据板条目「${snapshot.board.title}」：');

  final nodesById = snapshot.nodesById;
  final selectedNodes = <EvidenceNode>[
    for (final id in nodeIds)
      if (nodesById[id] != null) nodesById[id]!,
  ];

  final edge = edgeId == null ? null : snapshot.edgeById(edgeId);
  if (edge != null) {
    final from = nodesById[edge.fromNodeId];
    final to = nodesById[edge.toNodeId];
    if (from != null && !selectedNodes.any((n) => n.id == from.id)) {
      selectedNodes.add(from);
    }
    if (to != null && !selectedNodes.any((n) => n.id == to.id)) {
      selectedNodes.add(to);
    }
  }

  for (var i = 0; i < selectedNodes.length; i++) {
    final n = selectedNodes[i];
    final parts = <String>[
      '${i + 1}. 【${n.title}】',
      if (n.hasSource)
        '(${n.ref}${n.lineRangeLabel.isEmpty ? '' : ' ${n.lineRangeLabel}'})',
      if (n.yearFrom != null) '[泰拉 ${n.yearFrom} 年]',
    ];
    buf.writeln(parts.join(' '));
    final text = n.snippet.trim().isNotEmpty ? n.snippet.trim() : n.body.trim();
    if (text.isNotEmpty) {
      final clipped = text.length > 160 ? '${text.substring(0, 160)}…' : text;
      buf.writeln('   摘录：$clipped');
    }
  }

  if (edge != null) {
    final fromTitle = nodesById[edge.fromNodeId]?.title ?? edge.fromNodeId;
    final toTitle = nodesById[edge.toNodeId]?.title ?? edge.toNodeId;
    buf.writeln(
      '重点核验关系：$fromTitle -> $toTitle（类型：${edge.kind.wireValue}'
      '${edge.label.trim().isNotEmpty ? '，说明：${edge.label.trim()}' : ''}）',
    );
  } else {
    final relevantEdges = [
      for (final e in snapshot.edges)
        if (nodeIds.contains(e.fromNodeId) && nodeIds.contains(e.toNodeId)) e,
    ];
    for (final e in relevantEdges.take(4)) {
      final fromTitle = nodesById[e.fromNodeId]?.title ?? e.fromNodeId;
      final toTitle = nodesById[e.toNodeId]?.title ?? e.toNodeId;
      buf.writeln('关联：$fromTitle -[${e.kind.wireValue}]-> $toTitle');
    }
  }

  buf.write('请列出支持或反驳的原文出处与行号，并说明这些条目之间是否存在时序或事实冲突。');
  return buf.toString();
}

/// Launches reverse AI verification for the selected subgraph/hypothesis/edge
/// via `openAskWithEvidenceDraft` and switches to the Ask tab.
Future<void> askAiForEvidenceNodes(
  BuildContext context,
  WidgetRef ref,
  EvidenceBoardSnapshot snapshot,
  Set<String> nodeIds,
  String? edgeId,
) async {
  final prompt = buildEvidenceVerificationPrompt(snapshot, nodeIds, edgeId);
  final primaryNodeId = nodeIds.isNotEmpty ? nodeIds.first : null;
  openAskWithEvidenceDraft(
    context,
    ref,
    boardId: snapshot.board.id,
    boardTitle: snapshot.board.title,
    prompt: prompt,
    sourceNodeId: primaryNodeId,
    sourceEdgeId: edgeId,
  );
}

/// Parses an AI verification answer (`renderedMarkdown`, zero LLM tokens),
/// appends newly discovered citations & conclusions into the active return
/// target board, upgrades the source hypothesis verdict if applicable
/// (preparing `ReplacementTransform`), clears [evidenceReturnTargetProvider],
/// and navigates back to the board.
Future<EvidenceBoardSnapshot?> pasteAiAnswerToEvidenceBoard(
  BuildContext context,
  WidgetRef ref, {
  required String renderedMarkdown,
  String? question,
  bool navigateToBoard = true,
}) async {
  final target = ref.read(evidenceReturnTargetProvider);
  if (target == null) return null;

  final store = await ref.read(userDataStoreProvider.future);
  final existing = await store.loadEvidenceBoard(target.boardId);
  if (existing == null) {
    ref.read(evidenceReturnTargetProvider.notifier).state = null;
    return null;
  }

  final now = DateTime.now();
  final parsed = buildBoardFromAiAnswer(
    title: target.boardTitle,
    renderedMarkdown: renderedMarkdown,
    question: question,
    now: now,
  );
  final factVerdict = parseFactCheckVerdict(renderedMarkdown);

  final existingRefKeys = <String>{
    for (final n in existing.nodes)
      if (n.hasSource) '${n.ref}|${n.lineStart ?? -1}|${n.lineEnd ?? -1}',
  };

  final occupied = {
    for (final n in existing.placedNodes) HexCoord(n.hexQ, n.hexR),
  };
  final sourceNode = target.sourceNodeId == null
      ? null
      : existing.nodeById(target.sourceNodeId!);
  final anchorHex = sourceNode != null && sourceNode.isPlaced
      ? HexCoord(sourceNode.hexQ + 1, sourceNode.hexR)
      : (existing.placedNodes.isEmpty
          ? const HexCoord(0, 0)
          : HexCoord(
              existing.placedNodes.last.hexQ + 1,
              existing.placedNodes.last.hexR,
            ));

  final addedNodes = <EvidenceNode>[];
  final addedEdges = <EvidenceEdge>[];
  var sortCounter = existing.nodes.length;

  for (final candidate in parsed.nodes) {
    if (candidate.hasSource) {
      final key =
          '${candidate.ref}|${candidate.lineStart ?? -1}|${candidate.lineEnd ?? -1}';
      if (!existingRefKeys.add(key)) continue;
    }
    final cell = findNearestFreeHex(anchorHex, occupied);
    occupied.add(cell);
    final placedNode = candidate.copyWith(
      id: generateEvidenceId('en'),
      boardId: existing.board.id,
      clusterId: sourceNode?.clusterId,
      hexQ: cell.q,
      hexR: cell.r,
      isPlaced: true,
      sortOrder: sortCounter++,
      createdAt: now,
      updatedAt: now,
    );
    addedNodes.add(placedNode);

    if (sourceNode != null &&
        (placedNode.kind == EvidenceNodeKind.quote ||
            placedNode.kind == EvidenceNodeKind.timeline)) {
      final edgeKind = factVerdict == FactCheckVerdict.refuted
          ? EvidenceEdgeKind.contradicts
          : EvidenceEdgeKind.supports;
      addedEdges.add(
        EvidenceEdge(
          id: generateEvidenceId('ee'),
          boardId: existing.board.id,
          fromNodeId: placedNode.id,
          toNodeId: sourceNode.id,
          kind: edgeKind,
          isGrounded: placedNode.hasSource,
          sortOrder: existing.edges.length + addedEdges.length,
          createdAt: now,
        ),
      );
    }
  }

  // Upgrade source hypothesis/conclusion verdict based on fact-check verdict.
  EvidenceVerdict? nextVerdict;
  if (factVerdict != null) {
    nextVerdict = switch (factVerdict) {
      FactCheckVerdict.supported => EvidenceVerdict.verified,
      FactCheckVerdict.refuted => EvidenceVerdict.refuted,
      FactCheckVerdict.uncertain => EvidenceVerdict.disputed,
      FactCheckVerdict.unavailable => EvidenceVerdict.unverified,
    };
  } else if (addedNodes.any((n) => n.hasSource) &&
      sourceNode != null &&
      sourceNode.kind == EvidenceNodeKind.hypothesis) {
    nextVerdict = EvidenceVerdict.verified;
  }

  final updatedNodes = [
    for (final n in existing.nodes)
      if (sourceNode != null && n.id == sourceNode.id && nextVerdict != null)
        n.copyWith(
          verdict: nextVerdict,
          kind: n.kind == EvidenceNodeKind.hypothesis &&
                  nextVerdict == EvidenceVerdict.verified
              ? EvidenceNodeKind.conclusion
              : n.kind,
          updatedAt: now,
        )
      else
        n,
    ...addedNodes,
  ];

  // If the board already had custom steps, append a reveal/refute transform step.
  final updatedSteps = List<EvidenceStep>.of(existing.steps);
  if (updatedSteps.isNotEmpty && sourceNode != null && nextVerdict != null) {
    updatedSteps.add(
      EvidenceStep(
        id: generateEvidenceId('es'),
        boardId: existing.board.id,
        stepIndex: updatedSteps.length,
        action: nextVerdict == EvidenceVerdict.refuted
            ? EvidenceStepAction.refute
            : EvidenceStepAction.reveal,
        targetNodeIds: [sourceNode.id],
        targetEdgeIds: [for (final e in addedEdges) e.id],
        caption: sourceNode.title,
      ),
    );
  }

  final updatedSnapshot = existing.copyWith(
    board: existing.board.copyWith(updatedAt: now),
    nodes: updatedNodes,
    edges: [...existing.edges, ...addedEdges],
    steps: updatedSteps,
  );

  await store.saveEvidenceBoardSnapshot(updatedSnapshot);
  ref.invalidate(evidenceBoardsProvider);
  ref.invalidate(evidenceBoardControllerProvider(existing.board.id));
  ref.read(evidenceReturnTargetProvider.notifier).state = null;

  if (context.mounted) {
    final t = evidenceL10n(context);
    showToast(
      context,
      t.evidencePastedBack(addedNodes.length, existing.board.title),
    );
    if (navigateToBoard) {
      await openEvidenceBoardPage(context, existing.board.id);
    }
  }
  return updatedSnapshot;
}

/// Saves structured Evidence Board Markdown into "我的资料" via
/// `UserDataStore.saveMaterial` and notifies `materialLibraryProvider`.
Future<UserMaterial> saveEvidenceMarkdownToMaterials(
  BuildContext context,
  WidgetRef ref,
  EvidenceBoardSnapshot snapshot,
  String markdown,
) async {
  final store = await ref.read(userDataStoreProvider.future);
  final saved = await store.saveMaterial(
    title: snapshot.board.title,
    body: markdown,
  );
  try {
    await ref.read(materialLibraryProvider.notifier).saveNote(saved);
  } catch (_) {
    // Material index DB may be unavailable in isolated headless tests;
    // UserDataStore persistence has already succeeded.
  }
  if (context.mounted) {
    showToast(context, evidenceL10n(context).evidenceSavedToMaterials);
  }
  return saved;
}

/// Fast 1-tap bottom sheet to pin [draftNode] into a board's Unplaced Evidence
/// Tray (`isPlaced: false`), defaulting to the most recently updated board
/// with an inline option to create a new board immediately.
Future<EvidenceNode?> showPinToEvidenceBoardSheet(
  BuildContext context,
  WidgetRef ref, {
  required EvidenceNode draftNode,
}) async {
  final boards = await ref.read(evidenceBoardsProvider.future);
  if (!context.mounted) return null;

  final chosenBoardId = await showAppSheet<String>(
    context,
    (ctx) => _PinToBoardSheet(
      boards: boards,
      draftNode: draftNode,
    ),
  );
  if (chosenBoardId == null || !context.mounted) return null;

  String targetBoardId = chosenBoardId;
  String targetBoardTitle = '';

  if (chosenBoardId == _kCreateNewBoardSentinel) {
    final title = draftNode.title.trim().isNotEmpty
        ? draftNode.title.trim()
        : evidenceL10n(context).evidenceBoardsTitle;
    final created = await ref.read(evidenceBoardsProvider.notifier).createBoard(
          title: title,
          templateKey: 'blank',
        );
    targetBoardId = created.board.id;
    targetBoardTitle = created.board.title;
  } else {
    targetBoardTitle = boards
            .where((b) => b.board.id == chosenBoardId)
            .firstOrNull
            ?.board
            .title ??
        '';
  }

  final saved =
      await ref.read(evidenceBoardsProvider.notifier).appendNodeToBoard(
            targetBoardId,
            draftNode.copyWith(
              boardId: targetBoardId,
              isPlaced: false,
            ),
          );

  if (context.mounted) {
    final t = evidenceL10n(context);
    showToast(
      context,
      t.evidencePinnedToBoard(
        targetBoardTitle.isEmpty ? t.evidenceBoardsTitle : targetBoardTitle,
      ),
      action: SnackBarAction(
        label: t.evidencePinGoToBoard,
        onPressed: () {
          if (context.mounted) {
            openEvidenceBoardPage(context, targetBoardId);
          }
        },
      ),
    );
  }
  return saved;
}

const String _kCreateNewBoardSentinel = '__create_new_board__';

class _PinToBoardSheet extends ConsumerWidget {
  const _PinToBoardSheet({
    required this.boards,
    required this.draftNode,
  });

  final List<EvidenceBoardSummary> boards;
  final EvidenceNode draftNode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final t = evidenceL10n(context);

    return SheetFrame(
      title: t.evidencePinPickBoard,
      code: 'PIN TO BOARD',
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: theme.bgSecondary,
            border: Border(left: BorderSide(color: theme.trace, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                draftNode.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.heading(14),
              ),
              if (draftNode.snippet.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  draftNode.snippet.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.text(13, color: theme.textSecondary),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < boards.length; i++)
          ActionRow(
            key: ValueKey('pin-board-option-${boards[i].board.id}'),
            label: boards[i].board.title,
            description:
                '${t.evidenceBoardNodeCount(boards[i].nodeCount)} · '
                '${t.evidenceBoardUnplacedCount(boards[i].unplacedCount)}',
            icon: i == 0 ? Icons.push_pin_sharp : Icons.hub_sharp,
            onTap: () => Navigator.of(context).pop(boards[i].board.id),
          ),
        ActionRow(
          key: const ValueKey('pin-board-create-new'),
          label: t.evidencePinNewBoard,
          icon: Icons.add_sharp,
          onTap: () => Navigator.of(context).pop(_kCreateNewBoardSentinel),
        ),
      ],
    );
  }
}
