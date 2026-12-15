import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;

import 'gamedata_channel.dart';
import 'resumable_download.dart';

/// Downloads and applies a sequential chain of row-level SQLite patches
/// (`.patch.db.gz`, produced by `tools/build_sqlite_patch.py`) onto a copy of
/// [baseDbFile], writing the merged result to [targetDbFile].
///
/// The installed [baseDbFile] is never modified in place; callers validate
/// [targetDbFile] before swapping it in, and fall back to a full download on
/// any non-cancellation error.
Future<void> applySqlitePatchChain({
  required File baseDbFile,
  required File targetDbFile,
  required List<IncrementalPatch> chain,
  required String expectedKind,
  required Directory workDir,
  http.Client? client,
  GameDataDownloadToken? cancelToken,
  void Function(int receivedBytes, int? totalBytes)? onProgress,
  void Function(GameDataInstallPhase phase, int attempt)? onPhase,
  int maxAttempts = 6,
  Duration retryDelay = const Duration(seconds: 3),
  Duration connectTimeout = const Duration(seconds: 45),
  Duration stallTimeout = const Duration(seconds: 60),
}) async {
  if (chain.isEmpty) {
    throw StateError('Empty SQLite patch chain');
  }
  void checkCancelled() {
    if (cancelToken?.cancelled ?? false) {
      throw const GameDataDownloadCancelled();
    }
  }

  await workDir.create(recursive: true);
  final totalExpected = chain.every((e) => e.size > 0)
      ? chain.fold<int>(0, (sum, e) => sum + e.size)
      : null;

  final downloadedFiles = <File>[];
  var completedBytes = 0;

  for (final patch in chain) {
    checkCancelled();
    final gzFile = File(p.join(workDir.path, '${patch.sha256}.patch.db.gz'));
    var verified = false;
    if (await gzFile.exists()) {
      onPhase?.call(GameDataInstallPhase.verifying, 0);
      final existing = (await sha256.bind(gzFile.openRead()).first).toString();
      verified = existing.toLowerCase() == patch.sha256.toLowerCase();
      if (!verified && patch.size > 0 && await gzFile.length() >= patch.size) {
        await gzFile.delete();
      }
    }

    for (var attempt = 1; !verified; attempt++) {
      checkCancelled();
      final ownsClient = client == null;
      final httpClient = client ?? http.Client();
      cancelToken?.attachClient(httpClient);
      try {
        onPhase?.call(GameDataInstallPhase.connecting, attempt);
        await downloadResumable(
          httpClient,
          Uri.parse(patch.url),
          gzFile,
          connectTimeout: connectTimeout,
          stallTimeout: stallTimeout,
          cancelToken: cancelToken,
          onResponse: () =>
              onPhase?.call(GameDataInstallPhase.downloading, attempt),
          onProgress: (received, _) {
            onProgress?.call(completedBytes + received, totalExpected);
          },
        );
        break;
      } catch (e) {
        checkCancelled();
        if (attempt >= maxAttempts || !isTransientNetworkError(e)) rethrow;
        await Future.any([
          Future<void>.delayed(retryDelay * attempt),
          if (cancelToken != null) cancelToken.whenCancelled,
        ]);
      } finally {
        cancelToken?.attachClient(null);
        if (ownsClient) httpClient.close();
      }
    }

    checkCancelled();
    onPhase?.call(GameDataInstallPhase.verifying, 0);
    final actualSha = (await sha256.bind(gzFile.openRead()).first).toString();
    if (actualSha.toLowerCase() != patch.sha256.toLowerCase()) {
      await gzFile.delete();
      throw StateError(
        'Patch checksum mismatch: expected ${patch.sha256}, got $actualSha',
      );
    }
    completedBytes += await gzFile.length();
    onProgress?.call(completedBytes, totalExpected);
    downloadedFiles.add(gzFile);
  }

  checkCancelled();
  onPhase?.call(GameDataInstallPhase.installing, 0);
  if (await targetDbFile.exists()) {
    await targetDbFile.delete();
  }
  await baseDbFile.copy(targetDbFile.path);

  try {
    for (var i = 0; i < chain.length; i++) {
      checkCancelled();
      final patch = chain[i];
      final gzFile = downloadedFiles[i];
      final patchDb = File(p.join(workDir.path, 'apply_$i.patch.db'));
      if (await patchDb.exists()) await patchDb.delete();
      try {
        await gzFile.openRead().transform(gzip.decoder).pipe(patchDb.openWrite());
        await applySingleSqlitePatchFile(
          targetDbPath: targetDbFile.path,
          patchDbPath: patchDb.path,
          expectedKind: expectedKind,
          expectedFromSha: patch.fromSha,
          expectedToSha: patch.toSha,
        );
      } finally {
        if (await patchDb.exists()) await patchDb.delete();
      }
    }

    // Verify structural integrity of the patched database.
    sqflite.Database? checkDb;
    try {
      checkDb = await sqflite.openDatabase(
        targetDbFile.path,
        readOnly: true,
        singleInstance: false,
      );
      final rows = await checkDb.rawQuery('PRAGMA quick_check');
      final ok = rows.isNotEmpty &&
          '${rows.first.values.first}'.trim().toLowerCase() == 'ok';
      if (!ok) {
        throw StateError('Patched database failed integrity check');
      }
    } finally {
      await checkDb?.close();
    }

    for (final gz in downloadedFiles) {
      if (await gz.exists()) await gz.delete();
    }
  } catch (_) {
    if (await targetDbFile.exists()) await targetDbFile.delete();
    rethrow;
  }
}

/// Applies one uncompressed `.patch.db` file onto [targetDbPath] inside a
/// single SQLite transaction.
Future<void> applySingleSqlitePatchFile({
  required String targetDbPath,
  required String patchDbPath,
  required String expectedKind,
  String? expectedFromSha,
  String? expectedToSha,
}) async {
  String q(String ident) => '"${ident.replaceAll('"', '""')}"';

  final db = await sqflite.openDatabase(
    targetDbPath,
    singleInstance: false,
  );
  var attached = false;
  try {
    await db.execute('ATTACH DATABASE ? AS patch', [patchDbPath]);
    attached = true;

    final metaRows = await db.rawQuery('SELECT key, value FROM patch.patch_meta');
    final meta = {
      for (final row in metaRows) '${row['key']}': '${row['value']}',
    };
    if (meta['patch_version'] != '1') {
      throw StateError('Unsupported patch_version: ${meta['patch_version']}');
    }
    if (meta['kind'] != expectedKind) {
      throw StateError(
        'Patch kind mismatch: expected $expectedKind, got ${meta['kind']}',
      );
    }
    if (expectedFromSha != null &&
        meta['from_sha']?.toLowerCase() != expectedFromSha.toLowerCase()) {
      throw StateError('Patch from_sha mismatch');
    }
    if (expectedToSha != null &&
        meta['to_sha']?.toLowerCase() != expectedToSha.toLowerCase()) {
      throw StateError('Patch to_sha mismatch');
    }

    final patchMaster = await db.rawQuery(
      "SELECT name FROM patch.sqlite_master WHERE type = 'table'",
    );
    final patchTableNames = {
      for (final r in patchMaster) '${r['name']}',
    };

    final tables = await db.rawQuery(
      'SELECT table_name, mode, pk_cols, create_sql '
      'FROM patch.patch_tables ORDER BY table_name',
    );
    final indexesByTable = <String, List<String>>{};
    if (patchTableNames.contains('patch_indexes')) {
      final idxRows = await db.rawQuery(
        'SELECT table_name, create_sql FROM patch.patch_indexes '
        'ORDER BY table_name, index_name',
      );
      for (final row in idxRows) {
        (indexesByTable['${row['table_name']}'] ??= [])
            .add('${row['create_sql']}');
      }
    }

    await db.transaction((txn) async {
      for (final row in tables) {
        final name = '${row['table_name']}';
        final mode = '${row['mode']}';
        final pkJson = '${row['pk_cols']}';
        final createSql = '${row['create_sql']}';
        final qt = q(name);

        if (mode == 'drop') {
          await txn.execute('DROP TABLE IF EXISTS main.$qt');
        } else if (mode == 'replace') {
          await txn.execute('DROP TABLE IF EXISTS main.$qt');
          await txn.execute(createSql);
          final putRaw = 'put_$name';
          if (patchTableNames.contains(putRaw)) {
            await txn.execute(
              'INSERT INTO main.$qt SELECT * FROM patch.${q(putRaw)}',
            );
          }
          for (final idxSql in indexesByTable[name] ?? const <String>[]) {
            await txn.execute(idxSql);
          }
        } else if (mode == 'delta') {
          final pkCols = (jsonDecode(pkJson) as List)
              .map((e) => '$e')
              .toList(growable: false);
          final delRaw = 'del_$name';
          if (patchTableNames.contains(delRaw) && pkCols.isNotEmpty) {
            final where = pkCols
                .map((c) => 'main.$qt.${q(c)} = d.${q(c)}')
                .join(' AND ');
            await txn.execute(
              'DELETE FROM main.$qt WHERE EXISTS '
              '(SELECT 1 FROM patch.${q(delRaw)} AS d WHERE $where)',
            );
          }
          final putRaw = 'put_$name';
          if (patchTableNames.contains(putRaw)) {
            await txn.execute(
              'INSERT OR REPLACE INTO main.$qt '
              'SELECT * FROM patch.${q(putRaw)}',
            );
          }
        } else {
          throw StateError('Unknown patch table mode: $mode');
        }
      }
    });
  } finally {
    if (attached) {
      try {
        await db.execute('DETACH DATABASE patch');
      } catch (_) {}
    }
    await db.close();
  }
}
