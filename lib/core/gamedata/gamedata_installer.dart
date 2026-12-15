import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import 'build/gamedata_db_validator.dart';
import 'game.dart';
import 'gamedata_channel.dart';
import 'resumable_download.dart';
import 'sqlite_patch_applier.dart';

export 'resumable_download.dart';

class GameDataInstallStatus {
  const GameDataInstallStatus({
    required this.installed,
    required this.dbPath,
    required this.bytes,
    required this.manifest,
    this.installedAssetSha,
    this.releaseAssetSha,
    this.releaseAssetCommit,
    this.releaseAssetCommitDate,
    this.incrementalPatchBytes,
    this.builtLocally = false,
  });

  /// Total download size of an available incremental patch chain, or null when
  /// updating requires the full asset.
  final int? incrementalPatchBytes;

  /// The game-data commit the official asset of this app build was made
  /// from, and when that commit was made; null when the build does not say.
  final String? releaseAssetCommit;
  final DateTime? releaseAssetCommitDate;

  /// The installed DB was built or updated on this device from the game
  /// data (0.14: `<db>.local_build`), so it is not an official asset — and
  /// usually newer than the one this app points at.
  final bool builtLocally;
  final bool installed;
  final String dbPath;
  final int bytes;
  final Map<String, String> manifest;

  /// SHA-256 of the official asset the installed DB came from (null for
  /// DBs installed before v0.10.1 or built in the app).
  final String? installedAssetSha;

  /// SHA-256 of the official asset this app build points at.
  final String? releaseAssetSha;

  /// Why the official asset of this app build is worth installing over the
  /// knowledge base that is there, or null when it is not.
  ///
  /// The order (the developer's, 2026-10-11): newer game data first, and
  /// for the same game data the official asset before one updated on the
  /// device (it has every vector). So:
  ///
  /// * installed from an official asset: another asset than this build's;
  /// * updated on this device: the build's asset is of the same commit, or
  ///   of a commit made after the installed one. An update records when the
  ///   commit it took was made (`source_commit_date`), so the two commit
  ///   dates are compared and the phone's clock does not matter. A database
  ///   updated before that was recorded falls back to when the update ran:
  ///   it took the latest commit of its moment, so a commit made later is
  ///   newer. A build that does not say what its asset was made from never
  ///   replaces a knowledge base updated here.
  GameDataUpdateReason? get updateReason {
    final sha = releaseAssetSha;
    if (!installed || sha == null || sha.isEmpty) return null;
    if (!builtLocally) {
      return sha.toLowerCase() != installedAssetSha?.toLowerCase()
          ? GameDataUpdateReason.newAsset
          : null;
    }
    final commit = releaseAssetCommit;
    if (commit == null || commit.isEmpty) return null;
    if (commit == sourceCommit) return GameDataUpdateReason.sameDataOfficial;
    final made = releaseAssetCommitDate;
    final updated = sourceCommitDate ?? DateTime.tryParse(builtAt ?? '');
    return made != null && updated != null && made.isAfter(updated)
        ? GameDataUpdateReason.newerData
        : null;
  }

  /// "Update" is worth a tap ([updateReason]).
  bool get updateAvailable => updateReason != null;

  String? get sourceCommit => manifest['source_arknights_commit'];
  String? get builtAt => manifest['built_at'];

  /// When the game-data commit of the installed database was made, when an
  /// update on this device recorded it.
  DateTime? get sourceCommitDate =>
      DateTime.tryParse(manifest['source_commit_date'] ?? '');
  String? get entityCount => manifest['entity_count'];
  String? get recordCount => manifest['normalized_record_count'];
  String? get storyLineCount => manifest['story_line_count'];
}

/// Why the official asset is offered ([GameDataInstallStatus.updateReason]).
enum GameDataUpdateReason {
  /// A different official asset than the one installed.
  newAsset,

  /// Made from game data newer than the knowledge base updated on the device.
  newerData,

  /// The same game data as the knowledge base updated on the device.
  sameDataOfficial,
}

class GameDataReleaseAsset {
  const GameDataReleaseAsset({required this.url, this.sha256});
  final Uri url;
  final String? sha256;
}

class GameDataInstaller {
  const GameDataInstaller({
    this.installDirectory,
    this.releaseAssetUrl = _definedUrl,
    this.releaseAssetSha = _definedSha,
    this.releaseAssetSize = 0,
    this.releaseAssetCommit = _definedCommit,
    this.releaseAssetCommitDate = _definedCommitDate,
    this.releasePatches = const [],
    this.game = Game.arknights,
  });

  /// The installer of [game]'s knowledge base, with the asset this build
  /// points at for it.
  const GameDataInstaller.forGame(this.game, {this.installDirectory})
      : releaseAssetUrl = game == Game.endfield ? _endfieldUrl : _definedUrl,
        releaseAssetSha = game == Game.endfield ? _endfieldSha : _definedSha,
        releaseAssetSize = 0,
        // Endfield's knowledge base is not made from a repository.
        releaseAssetCommit = game == Game.endfield ? '' : _definedCommit,
        releaseAssetCommitDate =
            game == Game.endfield ? '' : _definedCommitDate,
        releasePatches = const [];

  /// Which game's database this installs (its own file).
  final Game game;

  /// Sidecar recording which official asset (gz SHA-256) was installed.
  static const _assetMarkerSuffix = '.asset_sha256';

  /// Beside a DB built or updated on the device (written by the build's
  /// swap, removed when a file is installed over it).
  static const localBuildMarkerSuffix = '.local_build';

  /// Partial download of the compressed asset (resumed across attempts).
  static const _partialSuffix = '.download.gz';
  final Directory? installDirectory;

  /// Official asset this build downloads (dart-define; injectable in tests).
  final String releaseAssetUrl;
  final String releaseAssetSha;
  final int releaseAssetSize;
  final List<IncrementalPatch> releasePatches;

  /// The game-data commit the asset was made from and that commit's date
  /// (ISO 8601), from `tools/release_gamedata.env`; '' when not given.
  final String releaseAssetCommit;
  final String releaseAssetCommitDate;

  // Development/test path before a public release exists. Example:
  // flutter run --dart-define=ARKLORES_GAMEDATA_DB_URL=http://192.168.1.2:8000/arklores_gamedata_zh.db.gz
  static const _definedUrl = String.fromEnvironment('ARKLORES_GAMEDATA_DB_URL');
  static const _definedSha =
      String.fromEnvironment('ARKLORES_GAMEDATA_DB_SHA256');
  static const _definedCommit =
      String.fromEnvironment('ARKLORES_GAMEDATA_DB_COMMIT');
  static const _definedCommitDate =
      String.fromEnvironment('ARKLORES_GAMEDATA_DB_COMMIT_DATE');
  static const _endfieldUrl =
      String.fromEnvironment('ARKLORES_ENDFIELD_DB_URL');
  static const _endfieldSha =
      String.fromEnvironment('ARKLORES_ENDFIELD_DB_SHA256');

  Future<GameDataInstallStatus> getStatus() async {
    final file = await _dbFile();
    final exists = await file.exists();
    final marker = File('${file.path}$_assetMarkerSuffix');
    final installedSha = exists && await marker.exists()
        ? (await marker.readAsString()).trim()
        : null;
    final builtLocally =
        exists && await File('${file.path}$localBuildMarkerSuffix').exists();
    final patchChain = (!exists || builtLocally)
        ? null
        : resolvePatchChain(
            fromSha: installedSha,
            toSha: releaseAssetSha,
            patches: releasePatches,
            fullSize: releaseAssetSize > 0 ? releaseAssetSize : null,
          );
    final patchBytes = patchChain?.fold<int>(0, (sum, p) => sum + p.size);
    return GameDataInstallStatus(
      installed: exists,
      dbPath: file.path,
      bytes: exists ? await file.length() : 0,
      manifest: exists ? await _readManifest(file.path) : const {},
      installedAssetSha: installedSha,
      releaseAssetSha:
          releaseAssetUrl.trim().isEmpty ? null : releaseAssetSha.trim(),
      releaseAssetCommit:
          releaseAssetCommit.trim().isEmpty ? null : releaseAssetCommit.trim(),
      releaseAssetCommitDate: DateTime.tryParse(releaseAssetCommitDate.trim()),
      incrementalPatchBytes:
          patchBytes != null && patchBytes > 0 ? patchBytes : null,
      builtLocally: builtLocally,
    );
  }

  Future<GameDataReleaseAsset?> getReleaseAsset() async {
    if (releaseAssetUrl.trim().isEmpty) return null;
    return GameDataReleaseAsset(
      url: Uri.parse(releaseAssetUrl.trim()),
      sha256: releaseAssetSha.trim().isEmpty ? null : releaseAssetSha.trim(),
    );
  }

  /// Downloads, verifies and installs the official asset.
  ///
  /// The compressed file is streamed to `<db>.download.gz` (never held in
  /// memory: the Arknights gz is ~130 MB, ~300 MB unpacked), so an
  /// interrupted download resumes with an
  /// HTTP Range request on the next attempt or the next tap. Transient
  /// network errors (TLS handshake, socket, stalled stream) are retried up
  /// to [maxAttempts] times. The gz is checked against the expected SHA-256,
  /// then decompressed by streaming into a temp file, validated and swapped
  /// in; the installed DB is untouched until then.
  ///
  /// [onPhase] reports where the installation is (the page shows it, so a
  /// server that does not answer is visible as "connecting, attempt 2 of 6"
  /// rather than a bar that never moves); [cancelToken] stops a download
  /// that waits for a server. A compressed file placed by hand at
  /// `<db>.download.gz` is used as the partial download (and checked against
  /// the SHA-256 like any other), for networks that cannot reach the server.
  Future<bool> installFromReleaseAsset({
    http.Client? client,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
    void Function(GameDataInstallPhase phase, int attempt)? onPhase,
    GameDataDownloadToken? cancelToken,
    bool overwrite = false,
    int maxAttempts = 6,
    Duration retryDelay = const Duration(seconds: 3),
    Duration connectTimeout = const Duration(seconds: 45),
    Duration stallTimeout = const Duration(seconds: 60),
  }) async {
    final asset = await getReleaseAsset();
    if (asset == null) return false;

    final dbFile = await _dbFile();
    if (!overwrite && await dbFile.exists()) return false;
    await dbFile.parent.create(recursive: true);

    // Prefer an incremental SQLite patch chain when updating an existing
    // official installation; any non-cancellation error falls back cleanly to
    // the full download below.
    if (overwrite &&
        await dbFile.exists() &&
        asset.sha256 != null &&
        asset.sha256!.isNotEmpty &&
        !await File('${dbFile.path}$localBuildMarkerSuffix').exists()) {
      final marker = File('${dbFile.path}$_assetMarkerSuffix');
      final installedSha =
          await marker.exists() ? (await marker.readAsString()).trim() : null;
      final chain = resolvePatchChain(
        fromSha: installedSha,
        toSha: asset.sha256!,
        patches: releasePatches,
        fullSize: releaseAssetSize > 0 ? releaseAssetSize : null,
      );
      if (chain != null) {
        final patched = File('${dbFile.path}.patching');
        final patchDir = Directory('${dbFile.path}.patches');
        try {
          await applySqlitePatchChain(
            baseDbFile: dbFile,
            targetDbFile: patched,
            chain: chain,
            expectedKind: 'gamedata',
            workDir: patchDir,
            client: client,
            cancelToken: cancelToken,
            onProgress: onProgress,
            onPhase: onPhase,
            maxAttempts: maxAttempts,
            retryDelay: retryDelay,
            connectTimeout: connectTimeout,
            stallTimeout: stallTimeout,
          );
          await _installTempFile(patched, dbFile);
          await File('${dbFile.path}$_assetMarkerSuffix')
              .writeAsString(asset.sha256!.toLowerCase(), flush: true);
          if (await patchDir.exists()) {
            await patchDir.delete(recursive: true);
          }
          final stalePart = File('${dbFile.path}$_partialSuffix');
          if (await stalePart.exists()) await stalePart.delete();
          final staleKey = File('${stalePart.path}.key');
          if (await staleKey.exists()) await staleKey.delete();
          return true;
        } on GameDataDownloadCancelled {
          rethrow;
        } catch (_) {
          if (await patched.exists()) await patched.delete();
          // Fall back to full asset download.
        }
      }
    }

    // A partial download only resumes for the same asset. A file without a
    // key (placed by hand) is tried: the checksum below refuses a wrong one.
    final part = File('${dbFile.path}$_partialSuffix');
    final partKey = File('${part.path}.key');
    final key = asset.sha256 ?? asset.url.toString();
    if (await part.exists() &&
        await partKey.exists() &&
        (await partKey.readAsString()) != key) {
      await part.delete();
    }
    await partKey.writeAsString(key, flush: true);

    try {
      return await _install(
        asset: asset,
        dbFile: dbFile,
        part: part,
        partKey: partKey,
        client: client,
        onProgress: onProgress,
        onPhase: onPhase,
        cancelToken: cancelToken,
        maxAttempts: maxAttempts,
        retryDelay: retryDelay,
        connectTimeout: connectTimeout,
        stallTimeout: stallTimeout,
      );
    } catch (_) {
      // The key only means something next to a partial file.
      if (!await part.exists() && await partKey.exists()) {
        await partKey.delete();
      }
      rethrow;
    }
  }

  Future<bool> _install({
    required GameDataReleaseAsset asset,
    required File dbFile,
    required File part,
    required File partKey,
    required http.Client? client,
    required void Function(int receivedBytes, int? totalBytes)? onProgress,
    required void Function(GameDataInstallPhase phase, int attempt)? onPhase,
    required GameDataDownloadToken? cancelToken,
    required int maxAttempts,
    required Duration retryDelay,
    required Duration connectTimeout,
    required Duration stallTimeout,
  }) async {
    // A complete file already at <db>.download.gz (put there by hand or by
    // an earlier download that was interrupted after the last byte) with the
    // expected checksum is installed as it is, without asking the server.
    var haveLocal = false;
    final wanted = asset.sha256;
    if (wanted != null && wanted.isNotEmpty && await part.exists()) {
      onPhase?.call(GameDataInstallPhase.verifying, 0);
      final local = (await sha256.bind(part.openRead()).first).toString();
      haveLocal = local.toLowerCase() == wanted.toLowerCase();
    }
    for (var attempt = 1; !haveLocal; attempt++) {
      final ownsClient = client == null;
      final httpClient = client ?? http.Client();
      cancelToken?.attachClient(httpClient);
      try {
        if (cancelToken?.cancelled ?? false) {
          throw const GameDataDownloadCancelled();
        }
        onPhase?.call(GameDataInstallPhase.connecting, attempt);
        await downloadResumable(
          httpClient,
          asset.url,
          part,
          onProgress: onProgress,
          onResponse: () =>
              onPhase?.call(GameDataInstallPhase.downloading, attempt),
          connectTimeout: connectTimeout,
          stallTimeout: stallTimeout,
          cancelToken: cancelToken,
        );
        break;
      } catch (e) {
        // Closing the client to cancel makes the pending request fail.
        if (cancelToken?.cancelled ?? false) {
          throw const GameDataDownloadCancelled();
        }
        if (attempt >= maxAttempts || !isTransientNetworkError(e)) rethrow;
        await Future<void>.delayed(retryDelay * attempt);
      } finally {
        if (ownsClient) httpClient.close();
        cancelToken?.attachClient(null);
      }
    }

    onPhase?.call(GameDataInstallPhase.verifying, 0);
    final actualSha = (await sha256.bind(part.openRead()).first).toString();
    final expectedSha = asset.sha256;
    if (expectedSha != null &&
        expectedSha.isNotEmpty &&
        actualSha.toLowerCase() != expectedSha.toLowerCase()) {
      // A corrupt partial must not be resumed again.
      await part.delete();
      throw StateError(
        'GameData checksum mismatch: expected $expectedSha, got $actualSha',
      );
    }

    onPhase?.call(GameDataInstallPhase.installing, 0);
    final tmp = File('${dbFile.path}.tmp');
    await part.openRead().transform(gzip.decoder).pipe(tmp.openWrite());
    await _installTempFile(tmp, dbFile);
    await File('${dbFile.path}$_assetMarkerSuffix')
        .writeAsString(actualSha, flush: true);
    await part.delete();
    if (await partKey.exists()) await partKey.delete();
    return true;
  }

  Future<void> installFromBytes(
    List<int> dbBytes, {
    bool overwrite = false,
  }) async {
    final dbFile = await _dbFile();
    if (!overwrite && await dbFile.exists()) return;

    final tmp = File('${dbFile.path}.tmp');
    await tmp.parent.create(recursive: true);
    await tmp.writeAsBytes(dbBytes, flush: true);
    await _installTempFile(tmp, dbFile);
  }

  /// Validates [tmp] and swaps it over [dbFile]; a DB that fails validation
  /// is deleted and the installed one stays.
  Future<void> _installTempFile(File tmp, File dbFile) async {
    try {
      await _validateDatabase(tmp.path);
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
    if (await dbFile.exists()) {
      await dbFile.delete();
    }
    // The marker describes the replaced file; installFromReleaseAsset writes
    // a new one for official assets.
    final marker = File('${dbFile.path}$_assetMarkerSuffix');
    if (await marker.exists()) await marker.delete();
    final local = File('${dbFile.path}$localBuildMarkerSuffix');
    if (await local.exists()) await local.delete();
    await tmp.rename(dbFile.path);
  }

  Future<File> _dbFile() async {
    final dir = await _writableDirectory();
    return File(p.join(dir.path, game.dbFileName));
  }

  Future<Directory> _writableDirectory() async {
    if (installDirectory != null) return installDirectory!;
    if (Platform.isAndroid) {
      final extDir = await getExternalStorageDirectory();
      if (extDir != null) return extDir;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<Map<String, String>> _readManifest(String dbPath) async {
    sqflite.Database? db;
    try {
      db = await sqflite.openDatabase(dbPath,
          readOnly: true, singleInstance: false,);
      final rows = await db.query('gamedata_manifest');
      return {
        for (final row in rows) '${row['key']}': '${row['value']}',
      };
    } catch (_) {
      return const {};
    } finally {
      await db?.close();
    }
  }

  Future<void> _validateDatabase(String dbPath) async {
    final file = File(dbPath);
    if (!await file.exists() || await file.length() == 0) {
      throw StateError('Downloaded GameData database is empty.');
    }

    sqflite.Database? db;
    try {
      db = await sqflite.openDatabase(dbPath,
          readOnly: true, singleInstance: false,);
      await validateGameDataDatabase(db);
    } finally {
      await db?.close();
    }
  }
}
