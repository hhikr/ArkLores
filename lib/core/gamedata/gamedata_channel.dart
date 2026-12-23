import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'build/gamedata_schema.dart';
import 'game.dart';
import 'gamedata_installer.dart';
import 'story_art_pack_installer.dart' show StoryArtVariant;

/// The official knowledge bases of the moment, read from a file the developer
/// replaces with each data release (`gamedata_channel.json` on the
/// `gamedata-channel` Release, see `docs/GAMEDATA_BUILD_PIPELINE.md`).
///
/// The asset an app build points at is baked in when it is built, so a
/// knowledge base uploaded later was not seen until the next app release.
/// With the channel the knowledge-base page finds it; without one (no
/// network, no file, a file this build cannot use) the baked-in asset stays.
class GameDataChannel {
  const GameDataChannel(this.assets, {this.storyArt, this.storyArtHd});

  final StoryArtPackAsset? storyArt;

  /// The HD story-art pack (`arknights_story_art_hd`, developer 2026-11-12).
  final StoryArtPackAsset? storyArtHd;

  /// The pack of [variant] the channel offers.
  StoryArtPackAsset? storyArtOf(StoryArtVariant variant) => switch (variant) {
        StoryArtVariant.standard => storyArt,
        StoryArtVariant.hd => storyArtHd,
      };

  final Map<Game, GameDataChannelAsset> assets;

  /// The file's JSON: one object per game key (`arknights`, `endfield`).
  /// Null when it is not that shape; a game whose object lacks a URL or a
  /// SHA-256 is left out.
  static GameDataChannel? parse(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    return GameDataChannel(
      {
        for (final game in Game.values)
          if (GameDataChannelAsset.fromJson(decoded[game.key])
              case final asset?)
            game: asset,
      },
      storyArt: StoryArtPackAsset.fromJson(
        decoded[StoryArtVariant.standard.channelKey],
      ),
      storyArtHd:
          StoryArtPackAsset.fromJson(decoded[StoryArtVariant.hd.channelKey]),
    );
  }
}

/// One incremental SQLite patch (.patch.db.gz) taking an asset from [fromSha]
/// to [toSha]. Older app builds ignore the `patches` field and download the
/// full asset as before.
class IncrementalPatch {
  const IncrementalPatch({
    required this.fromSha,
    required this.toSha,
    required this.url,
    required this.sha256,
    this.size = 0,
  });

  final String fromSha;
  final String toSha;
  final String url;
  final String sha256;
  final int size;

  static IncrementalPatch? fromJson(Object? value) {
    if (value is! Map) return null;
    String text(String key) =>
        value[key] is String ? (value[key] as String).trim() : '';
    int number(String key) => switch (value[key]) {
          final int n => n,
          final String s => int.tryParse(s.trim()) ?? 0,
          _ => 0,
        };
    final from = text('from_sha').toLowerCase();
    final to = text('to_sha').toLowerCase();
    final url = text('url');
    final sha = text('sha256').toLowerCase();
    if (from.isEmpty || to.isEmpty || url.isEmpty || sha.isEmpty) return null;
    return IncrementalPatch(
      fromSha: from,
      toSha: to,
      url: url,
      sha256: sha,
      size: number('size'),
    );
  }

  static List<IncrementalPatch> parseList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (fromJson(item) case final patch?) patch,
    ];
  }
}

/// Finds the shortest patch chain from [fromSha] to [toSha] (at most
/// [maxHops] patches). Returns null when no chain exists or when the total
/// patch size is not meaningfully smaller than [fullSize].
List<IncrementalPatch>? resolvePatchChain({
  required String? fromSha,
  required String toSha,
  required List<IncrementalPatch> patches,
  int? fullSize,
  double maxRatio = 0.70,
  int maxHops = 5,
}) {
  final start = fromSha?.trim().toLowerCase() ?? '';
  final target = toSha.trim().toLowerCase();
  if (start.isEmpty || target.isEmpty || start == target || patches.isEmpty) {
    return null;
  }
  final byFrom = <String, List<IncrementalPatch>>{};
  for (final p in patches) {
    (byFrom[p.fromSha.toLowerCase()] ??= []).add(p);
  }
  final queue = <List<IncrementalPatch>>[
    for (final p in byFrom[start] ?? const <IncrementalPatch>[]) [p],
  ];
  final visited = <String>{start};
  while (queue.isNotEmpty) {
    final chain = queue.removeAt(0);
    final current = chain.last.toSha.toLowerCase();
    if (current == target) {
      if (fullSize != null && fullSize > 0) {
        final totalPatchBytes = chain.fold<int>(0, (sum, p) => sum + p.size);
        if (totalPatchBytes <= 0 || totalPatchBytes >= fullSize * maxRatio) {
          return null;
        }
      }
      return chain;
    }
    if (chain.length >= maxHops || !visited.add(current)) continue;
    for (final next in byFrom[current] ?? const <IncrementalPatch>[]) {
      if (!visited.contains(next.toSha.toLowerCase())) {
        queue.add([...chain, next]);
      }
    }
  }
  return null;
}

/// One game's official asset in the channel file.
class GameDataChannelAsset {
  const GameDataChannelAsset({
    required this.url,
    required this.sha256,
    this.size = 0,
    this.commit = '',
    this.commitDate = '',
    this.schemaVersion,
    this.minAppBuild,
    this.patches = const [],
  });

  final String url;
  final String sha256;
  final int size;

  /// The game-data commit the asset was made from and when it was made
  /// (Arknights; '' for Endfield, which is not made from a repository).
  final String commit;
  final String commitDate;

  /// The database schema the asset has; a build installs only its own.
  final int? schemaVersion;

  /// The first app build that can install the asset (the validator of an
  /// older build may ask for tables the asset no longer has).
  final int? minAppBuild;

  /// Optional sequential incremental patches published alongside the full asset.
  final List<IncrementalPatch> patches;

  static GameDataChannelAsset? fromJson(Object? json) {
    if (json is! Map) return null;
    String text(String key) =>
        json[key] is String ? (json[key] as String).trim() : '';
    int? number(String key) => switch (json[key]) {
          final int n => n,
          final String s => int.tryParse(s.trim()),
          _ => null,
        };
    final url = text('url');
    final sha = text('sha256');
    if (url.isEmpty || sha.isEmpty) return null;
    return GameDataChannelAsset(
      url: url,
      sha256: sha,
      size: number('size') ?? 0,
      commit: text('commit'),
      commitDate: text('commit_date'),
      schemaVersion: number('schema_version'),
      minAppBuild: number('min_app_build'),
      patches: IncrementalPatch.parseList(json['patches']),
    );
  }

  /// Whether a build of [appBuild] (null: not known, as in development runs)
  /// can install this asset.
  bool usableBy(int? appBuild) =>
      schemaVersion == gamedataSchemaVersion &&
      (minAppBuild == null || appBuild == null || appBuild >= minAppBuild!);
}

/// The build number of this app (`pubspec.yaml`, after the `+`), which the
/// Flutter tool passes to every build; null when it is not given.
final int? appBuildNumber =
    int.tryParse(const String.fromEnvironment('FLUTTER_BUILD_NUMBER'));

/// [base] pointed at the channel's asset for its game, when there is one
/// this build can install and it is not of older game data than the asset
/// baked in; otherwise [base] itself.
GameDataInstaller withChannel(
  GameDataInstaller base,
  GameDataChannel? channel, {
  int? appBuild,
}) {
  final asset = channel?.assets[base.game];
  if (asset == null || !asset.usableBy(appBuild ?? appBuildNumber)) return base;
  if (asset.url == base.releaseAssetUrl.trim() &&
      asset.sha256.toLowerCase() == base.releaseAssetSha.trim().toLowerCase() &&
      asset.patches.isEmpty &&
      asset.size == base.releaseAssetSize) {
    return base;
  }
  final baked = DateTime.tryParse(base.releaseAssetCommitDate.trim());
  final offered = DateTime.tryParse(asset.commitDate);
  if (baked != null && offered != null && offered.isBefore(baked)) return base;
  return GameDataInstaller(
    installDirectory: base.installDirectory,
    releaseAssetUrl: asset.url,
    releaseAssetSha: asset.sha256,
    releaseAssetSize: asset.size,
    releaseAssetCommit: asset.commit,
    releaseAssetCommitDate: asset.commitDate,
    releasePatches: asset.patches,
    game: base.game,
  );
}

/// Where the channel file is (dart-define, set from
/// `tools/release_gamedata.env` by the release build); '' reads nothing.
const String gameDataChannelUrl =
    String.fromEnvironment('ARKLORES_GAMEDATA_CHANNEL_URL');

/// Reads the channel at [url]; null when it cannot be read (no network, no
/// file yet, not the expected shape), which leaves the baked-in assets.
Future<GameDataChannel?> fetchGameDataChannel({
  String url = gameDataChannelUrl,
  http.Client? client,
  Duration timeout = const Duration(seconds: 25),
  int attempts = 2,
  Duration retryDelay = const Duration(seconds: 2),
}) async {
  if (url.trim().isEmpty) return null;
  final http.Client c = client ?? http.Client();
  // A copy cached on the way can be minutes behind a file just replaced
  // (2026-11-12: the HD pack, published, was "not released" on the phone):
  // each read asks for the file itself.
  final base = Uri.parse(url.trim());
  final uri = base.replace(
    queryParameters: {
      ...base.queryParameters,
      't': '${DateTime.now().millisecondsSinceEpoch}',
    },
  );
  try {
    // GitHub is often slow to reach from the phones this is for: a read that
    // failed is tried once more before the page says it could not.
    for (var attempt = 1;; attempt++) {
      try {
        final response = await c.get(
          uri,
          headers: const {'Cache-Control': 'no-cache', 'Pragma': 'no-cache'},
        ).timeout(timeout);
        if (response.statusCode == 200) {
          return GameDataChannel.parse(utf8.decode(response.bodyBytes));
        }
        // Not there (404): asking again changes nothing.
        if (response.statusCode < 500) return null;
      } catch (_) {
        // Timed out or the connection failed.
      }
      if (attempt >= attempts) return null;
      await Future<void>.delayed(retryDelay);
    }
  } finally {
    if (client == null) c.close();
  }
}

/// The channel, read once per app run, when the app comes back to the front,
/// when asked on the knowledge-base page, and when that page opens after a
/// read that failed ([KnowledgeBasePage]).
final gameDataChannelProvider = FutureProvider<GameDataChannel?>(
  (ref) => fetchGameDataChannel(),
);

class StoryArtPackAsset {
  const StoryArtPackAsset({
    required this.url,
    required this.sha256,
    this.size = 0,
    this.kbCommit = '',
    this.packVersion = 2,
    this.minAppBuild,
    this.patches = const [],
  });
  final String url, sha256, kbCommit;
  final int size, packVersion;
  final int? minAppBuild;
  final List<IncrementalPatch> patches;

  List<IncrementalPatch>? patchChainFrom(String? installedSha) =>
      resolvePatchChain(
        fromSha: installedSha,
        toSha: sha256,
        patches: patches,
        fullSize: size > 0 ? size : null,
      );

  static StoryArtPackAsset? fromJson(Object? value) {
    if (value is! Map) return null;
    String text(String key) =>
        value[key] is String ? (value[key] as String).trim() : '';
    int? number(String key) => int.tryParse('${value[key]}');
    if (text('url').isEmpty || text('sha256').isEmpty) return null;
    return StoryArtPackAsset(
      url: text('url'),
      sha256: text('sha256'),
      size: number('size') ?? 0,
      kbCommit: text('kb_commit'),
      packVersion: number('pack_version') ?? 1,
      minAppBuild: number('min_app_build'),
      patches: IncrementalPatch.parseList(value['patches']),
    );
  }

  /// The pack format this app reads (`pack_version`, `docs/PORTRAITS.md` §3).
  static const supportedPackVersion = 2;

  /// A pack in a format this app does not read is never offered, whatever
  /// its `min_app_build` says (it would fail the check after the download).
  bool usableBy(int? appBuild) =>
      packVersion == supportedPackVersion &&
      (minAppBuild == null || appBuild == null || appBuild >= minAppBuild!);
}
