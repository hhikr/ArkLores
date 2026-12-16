import 'package:sqflite_common/sqlite_api.dart';

import 'story_catalog.dart' show storyCatalogTable;
import 'terra_timeline.dart';

/// Deterministic, zero-guessing resolver that binds a PRTS Terra Timeline
/// source (`label` + optional `target`) to local knowledge-base stories,
/// entries, collections, bundled Terra Lore (`大地巡旅`), inline PRTS wiki
/// pages, or external URLs.
///
/// Shared between build-time [writeTerraTimeline] and client-side runtime
/// fallback for older databases whose `terra_timeline_sources` table lacks the
/// extended `link_*` columns.
class TerraTimelineSourceResolver {
  TerraTimelineSourceResolver._({
    required List<_StoryRow> stories,
    required List<_CollectionRow> collections,
    required List<_EntryRow> entries,
    required this.belongsTo,
  })  : _stories = stories,
        _collections = collections,
        _entries = entries;

  final List<_StoryRow> _stories;
  final List<_CollectionRow> _collections;
  final List<_EntryRow> _entries;

  /// `src entry_id -> dst entry_id` (e.g. `module:* -> operator:*`).
  final Map<String, Set<String>> belongsTo;

  static Future<bool> _hasTable(DatabaseExecutor db, String name) async =>
      (await db.rawQuery(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
        [name],
      ))
          .isNotEmpty;

  static Future<TerraTimelineSourceResolver> load(DatabaseExecutor db) async {
    final stories = <_StoryRow>[];
    if (await _hasTable(db, storyCatalogTable)) {
      for (final r in await db.rawQuery(
        'SELECT story_id, collection_id, collection_name, collection_type, '
        'story_code, story_name, avg_tag FROM $storyCatalogTable',
      )) {
        stories.add(
          _StoryRow(
            id: '${r['story_id']}',
            collectionId: r['collection_id'] as String?,
            collectionName: r['collection_name'] as String?,
            collectionType: r['collection_type'] as String?,
            code: r['story_code'] as String?,
            name: r['story_name'] as String?,
            tag: r['avg_tag'] as String?,
          ),
        );
      }
    }

    final collections = <_CollectionRow>[];
    if (await _hasTable(db, 'collections')) {
      for (final r in await db.rawQuery(
        'SELECT id, kind, name FROM collections',
      )) {
        collections.add(
          _CollectionRow(
            id: '${r['id']}',
            kind: '${r['kind']}',
            name: (r['name'] as String?) ?? '',
          ),
        );
      }
    }

    final entries = <_EntryRow>[];
    if (await _hasTable(db, 'entries')) {
      for (final r in await db.rawQuery(
        'SELECT id, type, name, code, collection_id, group_name FROM entries',
      )) {
        entries.add(
          _EntryRow(
            id: '${r['id']}',
            type: '${r['type']}',
            name: (r['name'] as String?) ?? '',
            code: r['code'] as String?,
            collectionId: r['collection_id'] as String?,
            groupName: r['group_name'] as String?,
          ),
        );
      }
    }

    final belongsTo = <String, Set<String>>{};
    if (await _hasTable(db, 'entry_links')) {
      for (final r in await db.rawQuery(
        "SELECT src, dst FROM entry_links WHERE relation = 'belongs_to'",
      )) {
        belongsTo.putIfAbsent('${r['src']}', () => <String>{}).add('${r['dst']}');
      }
    }

    return TerraTimelineSourceResolver._(
      stories: stories,
      collections: collections,
      entries: entries,
      belongsTo: belongsTo,
    );
  }

  /// Resolves a single source deterministically. Returns `null` only when the
  /// source carries neither a matchable local reference nor a linkable target.
  ResolvedTimelineLink? resolve(String label, String? target) {
    final trimmedLabel = label.trim();
    final trimmedTarget = target?.trim();

    // 0. External HTTP(S) URL (e.g. official Bilibili lore PVs).
    if (trimmedTarget != null &&
        RegExp(r'^https?://', caseSensitive: false).hasMatch(trimmedTarget)) {
      return ResolvedTimelineLink(
        kind: TimelineLinkKind.url,
        id: trimmedTarget,
      );
    }

    // 1. Bundled Terra Lore (`大地巡旅`) — matched by client MaterialStore.
    final material = _matchMaterial(trimmedLabel, trimmedTarget);
    if (material != null) return material;

    // 2. Story links (standard `<code> <name>/BEG|END|NBT`, secondary suffix
    //    like `15-17 “她”/END/SP2`, operator memory `/干员密录/`, and
    //    roguelike/sandbox story codes).
    final story = _matchStory(trimmedLabel, trimmedTarget);
    if (story != null) return story;

    // 3. Operator profile / module / paradox simulation entries.
    final opEntry = _matchOperatorRelated(trimmedLabel, trimmedTarget);
    if (opEntry != null) return opEntry;

    // 4. Roguelike & Sandbox entries (endings, items/relics, scenes, acts).
    final rogueEntry = _matchRoguelikeOrSandbox(trimmedLabel, trimmedTarget);
    if (rogueEntry != null) return rogueEntry;

    // 5. Intelligence Archive (`情报处理室#<collection>`) & activity/skin/worldview entries.
    final archiveOrActivity =
        _matchArchiveOrActivity(trimmedLabel, trimmedTarget);
    if (archiveOrActivity != null) return archiveOrActivity;

    // 6. Fallback to inline PRTS Wiki page when a wiki target exists.
    if (trimmedTarget != null && trimmedTarget.isNotEmpty) {
      final hashIdx = trimmedTarget.indexOf('#');
      final page =
          hashIdx < 0 ? trimmedTarget : trimmedTarget.substring(0, hashIdx);
      final anchor = hashIdx < 0 ? null : trimmedTarget.substring(hashIdx + 1);
      if (page.isNotEmpty) {
        return ResolvedTimelineLink(
          kind: TimelineLinkKind.wiki,
          id: trimmedTarget,
          anchor: anchor?.isEmpty ?? true ? null : anchor,
        );
      }
    }
    return null;
  }

  ResolvedTimelineLink? _matchMaterial(String label, String? target) {
    final isTerra = (target != null && target.startsWith('大地巡旅')) ||
        label.startsWith('大地巡旅：') ||
        label.startsWith('大地巡旅:');
    if (!isTerra) return null;

    var rest = label;
    final colon = _firstColon(rest);
    if (colon >= 0 && rest.substring(0, colon).contains('大地巡旅')) {
      rest = rest.substring(colon + 1).trim();
    } else if (target != null && target.contains('#')) {
      rest = target.substring(target.indexOf('#') + 1).trim();
    }
    // If multiple chapters are separated by `、`, take the first as primary.
    if (rest.contains('、')) {
      rest = rest.split('、').first.trim();
    }
    if (rest.isEmpty) {
      return const ResolvedTimelineLink(
        kind: TimelineLinkKind.material,
        id: '大地巡旅',
      );
    }
    final secIdx = rest.indexOf('§');
    if (secIdx >= 0) {
      final chapter = rest.substring(0, secIdx).trim();
      final section = rest.substring(secIdx + 1).trim();
      return ResolvedTimelineLink(
        kind: TimelineLinkKind.material,
        id: chapter.isEmpty ? rest : chapter,
        anchor: section.isEmpty ? null : section,
      );
    }
    return ResolvedTimelineLink(
      kind: TimelineLinkKind.material,
      id: rest,
    );
  }

  ResolvedTimelineLink? _matchStory(String label, String? target) {
    if (target != null && target.isNotEmpty) {
      // Standard 2-segment or secondary-suffix 3-segment (`15-17 “她”/END/SP2`)
      final cleanTarget = target.split('#').first.trim();
      final parts = cleanTarget.split('/');
      if (parts.length >= 2) {
        final tag = switch (parts[1].trim()) {
          'BEG' => '行动前',
          'END' => '行动后',
          'NBT' => '幕间',
          _ => null,
        };
        if (tag != null && (parts.length == 2 || parts.length == 3)) {
          final head = parts[0].replaceAll('_', ' ').trim();
          final space = head.indexOf(' ');
          final code = space < 0 ? head : head.substring(0, space);
          final name = space < 0 ? null : head.substring(space + 1).trim();
          final hits = [
            for (final r in _stories)
              if (r.code == code &&
                  r.tag == tag &&
                  (name == null ||
                      name.isEmpty ||
                      r.name == name ||
                      _norm(r.name ?? '') == _norm(name)))
                r.id,
          ];
          if (hits.length == 1) {
            return ResolvedTimelineLink(
              kind: TimelineLinkKind.story,
              id: hits.single,
            );
          }
        }
      }

      // Operator memory: `<operator>/干员密录/<index>`
      if (cleanTarget.contains('/干员密录/') || label.contains('干员密录')) {
        final opName = cleanTarget.contains('/干员密录/')
            ? cleanTarget.split('/干员密录/').first.trim()
            : _prefixBeforeColon(label);
        final storyTitle = _extractAfterLastColon(
          label.replaceAll('干员密录：', '').replaceAll('干员密录:', ''),
        );
        if (storyTitle.isNotEmpty) {
          final normTitle = _norm(storyTitle);
          final hits = [
            for (final r in _stories)
              if ((r.collectionType == 'MEMORY' ||
                      r.tag == '干员密录' ||
                      _collectionKindOf(r.collectionId) == 'memory') &&
                  _norm(r.name ?? '') == normTitle &&
                  (opName == null ||
                      opName.isEmpty ||
                      _norm(r.collectionName ?? '') == _norm(opName) ||
                      (r.collectionName?.contains(opName) ?? false)))
                r.id,
          ];
          if (hits.length == 1) {
            return ResolvedTimelineLink(
              kind: TimelineLinkKind.story,
              id: hits.single,
            );
          }
        }
      }
    }
    return null;
  }

  ResolvedTimelineLink? _matchOperatorRelated(String label, String? target) {
    final hashIdx = target?.indexOf('#') ?? -1;
    final page = (target == null || target.isEmpty)
        ? null
        : (hashIdx < 0 ? target : target.substring(0, hashIdx)).trim();
    final anchor = hashIdx < 0 ? null : target!.substring(hashIdx + 1).trim();
    final candidateOp = (page != null && !page.contains('/'))
        ? page
        : _prefixBeforeColon(label);
    if (candidateOp == null || candidateOp.isEmpty) return null;

    final opEntries = [
      for (final e in _entries)
        if (e.type == 'operator' && _norm(e.name) == _norm(candidateOp)) e,
    ];
    if (opEntries.length != 1) return null;
    final op = opEntries.single;

    // 1. Module (`模组【...】` or `#<moduleName>`)
    final isModule = label.contains('模组') ||
        (anchor != null &&
            anchor.isNotEmpty &&
            !anchor.contains('干员档案') &&
            !anchor.contains('档案') &&
            !anchor.contains('语音') &&
            !anchor.contains('悖论模拟'));
    if (isModule) {
      final modNames = <String>{};
      final bracket = RegExp(r'模组[【\[]([^】\]]+)[】\]]').firstMatch(label);
      if (bracket != null) modNames.add(_norm(bracket.group(1)!));
      if (anchor != null && anchor.isNotEmpty) modNames.add(_norm(anchor));
      if (modNames.isNotEmpty) {
        final modHits = [
          for (final e in _entries)
            if (e.type == 'module' &&
                modNames.contains(_norm(e.name)) &&
                (belongsTo[e.id]?.contains(op.id) ?? false))
              e.id,
        ];
        if (modHits.length == 1) {
          return ResolvedTimelineLink(
            kind: TimelineLinkKind.entry,
            id: modHits.single,
            anchor: anchor,
          );
        }
      }
    }

    // 2. Paradox simulation (`悖论模拟`)
    if (label.contains('悖论模拟') || (anchor?.contains('悖论模拟') ?? false)) {
      final stageHits = [
        for (final e in _entries)
          if (e.type == 'operator_stage' &&
              (belongsTo[e.id]?.contains(op.id) ?? false))
            e.id,
      ];
      if (stageHits.length == 1) {
        return ResolvedTimelineLink(
          kind: TimelineLinkKind.entry,
          id: stageHits.single,
        );
      }
    }

    // 3. Operator profile / archive / voice (`#干员档案`, `#档案`, `#语音`)
    final isProfile = (anchor != null &&
            (anchor.contains('干员档案') ||
                anchor.contains('档案') ||
                anchor.contains('语音'))) ||
        label.contains('档案资料') ||
        label.contains('基础档案') ||
        label.contains('晋升记录') ||
        label.contains('干员档案');
    if (isProfile) {
      final section = _extractProfileSection(label) ?? anchor;
      return ResolvedTimelineLink(
        kind: TimelineLinkKind.entry,
        id: op.id,
        anchor: section,
      );
    }

    return null;
  }

  ResolvedTimelineLink? _matchRoguelikeOrSandbox(String label, String? target) {
    final topic = _findTopicCollection(label, target, const {'roguelike', 'sandbox'});
    if (topic == null) return null;

    final candidates = _extractItemCandidates(label, target);
    if (candidates.isEmpty) return null;

    const types = {
      'roguelike_ending',
      'roguelike_item',
      'roguelike_scene',
      'roguelike_tip',
      'roguelike_squad',
      'roguelike_topic',
      'sandbox_act',
      'sandbox_event',
      'sandbox_item',
      'sandbox_text',
    };

    for (final cand in candidates) {
      final normCand = _norm(cand);
      if (normCand.isEmpty) continue;
      final hits = [
        for (final e in _entries)
          if (e.collectionId == topic.id &&
              types.contains(e.type) &&
              _norm(e.name) == normCand)
            e.id,
      ];
      if (hits.length == 1) {
        return ResolvedTimelineLink(
          kind: TimelineLinkKind.entry,
          id: hits.single,
        );
      }
    }
    return null;
  }

  ResolvedTimelineLink? _matchArchiveOrActivity(String label, String? target) {
    // Intelligence archive (`情报处理室#<collectionName>`)
    if (target != null && target.startsWith('情报处理室#')) {
      final colName = target.substring('情报处理室#'.length).trim();
      final hits = [
        for (final c in _collections)
          if (_norm(c.name) == _norm(colName)) c.id,
      ];
      if (hits.length == 1) {
        return ResolvedTimelineLink(
          kind: TimelineLinkKind.collection,
          id: hits.single,
        );
      }
    }

    // Activity text / archive / skin / worldview entries
    final col = _findTopicCollection(
      label,
      target,
      const {'main', 'sidestory', 'ministory', 'activity'},
    );
    final candidates = _extractItemCandidates(label, target);
    const entryTypes = {
      'activity_text',
      'archive_file',
      'archive_log',
      'archive_book',
      'archive_news',
      'archive_avg',
      'skin',
      'skin_brand',
      'item',
      'worldview',
    };
    if (col != null) {
      for (final cand in candidates) {
        final normCand = _norm(cand);
        if (normCand.isEmpty) continue;
        final hits = [
          for (final e in _entries)
            if (e.collectionId == col.id &&
                entryTypes.contains(e.type) &&
                _norm(e.name) == normCand)
              e.id,
        ];
        if (hits.length == 1) {
          return ResolvedTimelineLink(
            kind: TimelineLinkKind.entry,
            id: hits.single,
          );
        }
      }
    } else if (target != null && target.startsWith('时装回廊/')) {
      final brand = target.substring('时装回廊/'.length).split('#').first.trim();
      final hits = [
        for (final e in _entries)
          if ((e.type == 'skin_brand' || e.type == 'skin') &&
              _norm(e.name) == _norm(brand))
            e.id,
      ];
      if (hits.length == 1) {
        return ResolvedTimelineLink(
          kind: TimelineLinkKind.entry,
          id: hits.single,
        );
      }
    }
    return null;
  }

  String? _collectionKindOf(String? id) {
    if (id == null) return null;
    for (final c in _collections) {
      if (c.id == id) return c.kind;
    }
    return null;
  }

  _CollectionRow? _findTopicCollection(
    String label,
    String? target,
    Set<String> allowedKinds,
  ) {
    final probes = <String>[];
    final prefix = _prefixBeforeColon(label);
    if (prefix != null && prefix.isNotEmpty) probes.add(prefix);
    if (target != null && target.isNotEmpty) {
      final head = target.split('#').first.split('/').first.trim();
      if (head.isNotEmpty) probes.add(head);
    }
    for (final probe in probes) {
      final normProbe = _norm(probe);
      if (normProbe.isEmpty) continue;
      final exact = [
        for (final c in _collections)
          if (allowedKinds.contains(c.kind) && _norm(c.name) == normProbe) c,
      ];
      if (exact.length == 1) return exact.single;
      // Handle prefixes like `集成战略 #4「探索者的银凇止境」`
      final bracket = RegExp(r'[「《]([^」》]+)[」》]').firstMatch(probe);
      if (bracket != null) {
        final inner = _norm(bracket.group(1)!);
        final byInner = [
          for (final c in _collections)
            if (allowedKinds.contains(c.kind) && _norm(c.name) == inner) c,
        ];
        if (byInner.length == 1) return byInner.single;
      }
    }
    return null;
  }

  List<String> _extractItemCandidates(String label, String? target) {
    final out = <String>[];
    void add(String s) {
      final cleaned = s
          .replaceFirst(RegExp(r'^(收藏品|珍藏|干员密录|边缘历史集|巫仪档案库|见字图册)\s*[：:/]\s*'), '')
          .replaceFirst(RegExp(r'\s*-\s*(背景介绍|描述|简介|说明).*$'), '')
          .replaceFirst(RegExp(r'\s*及?附加文本.*$'), '')
          .trim();
      if (cleaned.isNotEmpty && !out.contains(cleaned)) {
        out.add(cleaned);
      }
    }

    if (target != null && target.contains('#')) {
      final anchor = target.substring(target.indexOf('#') + 1).trim();
      if (!RegExp(r'^\d+$').hasMatch(anchor)) {
        add(anchor);
      }
    }
    final colon = _firstColon(label);
    final rest = colon >= 0 ? label.substring(colon + 1).trim() : label;
    add(rest);
    if (rest.contains('：')) {
      for (final seg in rest.split('：')) {
        add(seg);
      }
    }
    // Extract trailing name after `结局X - <name>` or `结局【<name>】`
    final dashEnd = RegExp(r'结局[一二三四五六七八九十\d]+\s*[-—：:]\s*(.+)$').firstMatch(rest);
    if (dashEnd != null) add(dashEnd.group(1)!);
    final bracketEnd = RegExp(r'【([^】]+)】').firstMatch(rest);
    if (bracketEnd != null) add(bracketEnd.group(1)!);
    return out;
  }

  static String? _extractProfileSection(String label) {
    final m = RegExp(
      r'(基础档案|综合体检测试|客观履历|临床诊断分析|档案资料[一二三四五六七八九十\d]+|晋升记录)',
    ).firstMatch(label);
    return m?.group(1);
  }

  static int _firstColon(String s) {
    final zh = s.indexOf('：');
    final en = s.indexOf(':');
    if (zh < 0) return en;
    if (en < 0) return zh;
    return zh < en ? zh : en;
  }

  static String? _prefixBeforeColon(String s) {
    final idx = _firstColon(s);
    if (idx <= 0) return null;
    return s.substring(0, idx).trim();
  }

  static String _extractAfterLastColon(String s) {
    final zh = s.lastIndexOf('：');
    final en = s.lastIndexOf(':');
    final idx = zh > en ? zh : en;
    return idx < 0 ? s.trim() : s.substring(idx + 1).trim();
  }

  static String _norm(String s) => s
      .trim()
      .replaceAll(RegExp(r'[【】《》「」“”"\x27\s]'), '')
      .toLowerCase();
}

class _StoryRow {
  const _StoryRow({
    required this.id,
    this.collectionId,
    this.collectionName,
    this.collectionType,
    this.code,
    this.name,
    this.tag,
  });
  final String id;
  final String? collectionId;
  final String? collectionName;
  final String? collectionType;
  final String? code;
  final String? name;
  final String? tag;
}

class _CollectionRow {
  const _CollectionRow({
    required this.id,
    required this.kind,
    required this.name,
  });
  final String id;
  final String kind;
  final String name;
}

class _EntryRow {
  const _EntryRow({
    required this.id,
    required this.type,
    required this.name,
    this.code,
    this.collectionId,
    this.groupName,
  });
  final String id;
  final String type;
  final String name;
  final String? code;
  final String? collectionId;
  final String? groupName;
}
