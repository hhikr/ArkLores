/// Zero-config Auto-Flow Storyboard Compiler for Manim Deduction Cinema.
///
/// Compiles an [EvidenceBoardSnapshot] into deterministic [EvidenceStep]s using
/// one of three strategies:
/// - [EvidenceFlowStrategy.topo]: Kahn topological sort (cycle-resilient)
/// - [EvidenceFlowStrategy.timeline]: Terra year order (`yearFrom`)
/// - [EvidenceFlowStrategy.created]: Creation timestamp order (`createdAt`)
library;

import 'dart:collection';

import 'evidence_board_models.dart';

/// Compiles a zero-config playable storyboard from [snapshot].
List<EvidenceStep> compileAutoFlowSteps(
  EvidenceBoardSnapshot snapshot, {
  EvidenceFlowStrategy? strategy,
}) {
  final effectiveStrategy = strategy ?? snapshot.board.autoFlow;
  final activeNodes =
      snapshot.placedNodes.isNotEmpty ? snapshot.placedNodes : snapshot.nodes;
  if (activeNodes.isEmpty) return const [];

  final activeIds = {for (final n in activeNodes) n.id};
  final activeEdges = [
    for (final e in snapshot.edges)
      if (activeIds.contains(e.fromNodeId) && activeIds.contains(e.toNodeId)) e,
  ];

  final List<List<EvidenceNode>> batches;
  switch (effectiveStrategy) {
    case EvidenceFlowStrategy.topo:
      batches = _compileTopoBatches(activeNodes, activeEdges);
    case EvidenceFlowStrategy.timeline:
      batches = _compileTimelineBatches(activeNodes);
    case EvidenceFlowStrategy.created:
      batches = _compileCreatedBatches(activeNodes);
  }

  final steps = <EvidenceStep>[];
  final shownNodes = <String>{};
  final shownEdges = <String>{};
  var stepIndex = 0;

  for (final batch in batches) {
    final batchIds = [for (final n in batch) n.id];
    final batchIdSet = batchIds.toSet();
    final stepEdges = <String>[];
    for (final edge in activeEdges) {
      if (shownEdges.contains(edge.id)) continue;
      final touchesNew =
          batchIdSet.contains(edge.fromNodeId) ||
          batchIdSet.contains(edge.toNodeId);
      final bothVisible =
          (shownNodes.contains(edge.fromNodeId) ||
              batchIdSet.contains(edge.fromNodeId)) &&
          (shownNodes.contains(edge.toNodeId) ||
              batchIdSet.contains(edge.toNodeId));
      if (touchesNew && bothVisible) {
        stepEdges.add(edge.id);
        shownEdges.add(edge.id);
      }
    }

    final primary = batch.first;
    final action = _actionForBatch(batch, hasIncomingEdges: stepEdges.isNotEmpty);
    final caption = _captionForNode(primary, batch.length);

    steps.add(
      EvidenceStep(
        id: 'auto_${snapshot.board.id}_$stepIndex',
        boardId: snapshot.board.id,
        stepIndex: stepIndex,
        action: action,
        targetNodeIds: batchIds,
        targetEdgeIds: stepEdges,
        caption: caption,
        durationMs: 0,
        cameraTargetQ: _meanQ(batch),
        cameraTargetR: _meanR(batch),
        transformFromId:
            action == EvidenceStepAction.reveal ||
                    action == EvidenceStepAction.refute
                ? primary.id
                : null,
        transformToId:
            action == EvidenceStepAction.reveal ||
                    action == EvidenceStepAction.refute
                ? primary.id
                : null,
      ),
    );
    shownNodes.addAll(batchIds);
    stepIndex++;
  }

  // Always conclude with a full-board Overview pull-back step.
  steps.add(
    EvidenceStep(
      id: 'auto_${snapshot.board.id}_overview',
      boardId: snapshot.board.id,
      stepIndex: stepIndex,
      action: EvidenceStepAction.overview,
      targetNodeIds: [for (final n in activeNodes) n.id],
      targetEdgeIds: [for (final e in activeEdges) e.id],
      caption: '${snapshot.board.title} · 全景复盘（${activeNodes.length} 节点 / ${activeEdges.length} 连线）',
      durationMs: 0,
      cameraTargetQ: _meanQ(activeNodes),
      cameraTargetR: _meanR(activeNodes),
    ),
  );

  return steps;
}

List<List<EvidenceNode>> _compileTopoBatches(
  List<EvidenceNode> nodes,
  List<EvidenceEdge> edges,
) {
  final nodeById = {for (final n in nodes) n.id: n};
  final adj = <String, List<String>>{for (final n in nodes) n.id: []};
  final inDegree = <String, int>{for (final n in nodes) n.id: 0};

  for (final edge in edges) {
    if (edge.fromNodeId == edge.toNodeId) continue;
    adj[edge.fromNodeId]!.add(edge.toNodeId);
    inDegree[edge.toNodeId] = (inDegree[edge.toNodeId] ?? 0) + 1;
  }

  int tieBreak(EvidenceNode a, EvidenceNode b) {
    final bySort = a.sortOrder.compareTo(b.sortOrder);
    if (bySort != 0) return bySort;
    final byTime = a.createdAt.compareTo(b.createdAt);
    if (byTime != 0) return byTime;
    return a.id.compareTo(b.id);
  }

  final remaining = <String>{for (final n in nodes) n.id};
  final batches = <List<EvidenceNode>>[];

  while (remaining.isNotEmpty) {
    final ready = [
      for (final id in remaining)
        if ((inDegree[id] ?? 0) <= 0) nodeById[id]!,
    ]..sort(tieBreak);

    final List<EvidenceNode> wave;
    if (ready.isNotEmpty) {
      wave = ready;
    } else {
      // Cycle resilience: deterministically break cycle at minimal in-degree.
      final cyclic = [for (final id in remaining) nodeById[id]!]
        ..sort((a, b) {
          final byDeg = (inDegree[a.id] ?? 0).compareTo(inDegree[b.id] ?? 0);
          return byDeg != 0 ? byDeg : tieBreak(a, b);
        });
      wave = [cyclic.first];
    }

    // Group pure premise evidence in small batches of <= 3; give conclusions
    // and hypotheses dedicated dramatic beats.
    final standardBuffer = <EvidenceNode>[];
    for (final node in wave) {
      if (node.kind == EvidenceNodeKind.conclusion ||
          node.kind == EvidenceNodeKind.hypothesis) {
        if (standardBuffer.isNotEmpty) {
          batches.addAll(_chunkNodes(standardBuffer, 3));
          standardBuffer.clear();
        }
        batches.add([node]);
      } else {
        standardBuffer.add(node);
      }
    }
    if (standardBuffer.isNotEmpty) {
      batches.addAll(_chunkNodes(standardBuffer, 3));
    }

    final waveQueue = Queue<String>.from(wave.map((n) => n.id));
    while (waveQueue.isNotEmpty) {
      final id = waveQueue.removeFirst();
      if (!remaining.remove(id)) continue;
      for (final next in adj[id]!) {
        if (remaining.contains(next)) {
          inDegree[next] = (inDegree[next] ?? 1) - 1;
        }
      }
    }
  }

  return batches;
}

List<List<EvidenceNode>> _compileTimelineBatches(List<EvidenceNode> nodes) {
  final ordered = List<EvidenceNode>.of(nodes)
    ..sort((a, b) {
      final aDated = a.hasYear ? 0 : 1;
      final bDated = b.hasYear ? 0 : 1;
      if (aDated != bDated) return aDated.compareTo(bDated);
      final ay = a.effectiveYearStart ?? 0;
      final by = b.effectiveYearStart ?? 0;
      if (ay != by) return ay.compareTo(by);
      final bySort = a.sortOrder.compareTo(b.sortOrder);
      if (bySort != 0) return bySort;
      final byTime = a.createdAt.compareTo(b.createdAt);
      if (byTime != 0) return byTime;
      return a.id.compareTo(b.id);
    });
  return [for (final n in ordered) [n]];
}

List<List<EvidenceNode>> _compileCreatedBatches(List<EvidenceNode> nodes) {
  final ordered = List<EvidenceNode>.of(nodes)
    ..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      if (byTime != 0) return byTime;
      final bySort = a.sortOrder.compareTo(b.sortOrder);
      if (bySort != 0) return bySort;
      return a.id.compareTo(b.id);
    });
  return [for (final n in ordered) [n]];
}

List<List<EvidenceNode>> _chunkNodes(List<EvidenceNode> list, int size) {
  final chunks = <List<EvidenceNode>>[];
  for (var i = 0; i < list.length; i += size) {
    final end = i + size > list.length ? list.length : i + size;
    chunks.add(list.sublist(i, end));
  }
  return chunks;
}

EvidenceStepAction _actionForBatch(
  List<EvidenceNode> batch, {
  required bool hasIncomingEdges,
}) {
  if (batch.length == 1) {
    final node = batch.single;
    if (node.kind == EvidenceNodeKind.conclusion) {
      if (node.verdict == EvidenceVerdict.refuted) {
        return EvidenceStepAction.refute;
      }
      return EvidenceStepAction.reveal;
    }
    if (node.kind == EvidenceNodeKind.hypothesis) {
      if (node.verdict == EvidenceVerdict.refuted) {
        return EvidenceStepAction.refute;
      }
      if (node.verdict == EvidenceVerdict.verified) {
        return EvidenceStepAction.reveal;
      }
      return EvidenceStepAction.focus;
    }
  }
  return hasIncomingEdges ? EvidenceStepAction.focus : EvidenceStepAction.appear;
}

String _captionForNode(EvidenceNode node, int batchCount) {
  final excerpt = node.snippet.trim().isNotEmpty
      ? node.snippet.trim()
      : (node.body.trim().isNotEmpty ? node.body.trim() : node.title.trim());
  final compact = excerpt.replaceAll(RegExp(r'\s+'), ' ');
  final shortened =
      compact.length <= 72 ? compact : '${compact.substring(0, 72)}…';
  if (batchCount > 1) {
    return '${node.title} 等 $batchCount 条线索：$shortened';
  }
  if (node.title.trim().isNotEmpty && shortened != node.title.trim()) {
    return '${node.title} — $shortened';
  }
  return shortened;
}

double _meanQ(List<EvidenceNode> nodes) =>
    nodes.fold<double>(0, (sum, n) => sum + n.hexQ) / nodes.length;

double _meanR(List<EvidenceNode> nodes) =>
    nodes.fold<double>(0, (sum, n) => sum + n.hexR) / nodes.length;
