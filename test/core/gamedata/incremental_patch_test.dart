import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arklores/core/gamedata/gamedata_channel.dart';
import 'package:arklores/core/gamedata/story_art_pack.dart';
import 'package:arklores/core/gamedata/story_art_pack_installer.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('resolvePatchChain & channel parsing', () {
    test('finds shortest multi-hop chain and respects size ratio', () {
      const patches = [
        IncrementalPatch(
          fromSha: 'aaa',
          toSha: 'bbb',
          url: 'https://example.com/p1.db.gz',
          sha256: 's1',
          size: 1000,
        ),
        IncrementalPatch(
          fromSha: 'bbb',
          toSha: 'ccc',
          url: 'https://example.com/p2.db.gz',
          sha256: 's2',
          size: 1500,
        ),
      ];

      final chain = resolvePatchChain(
        fromSha: 'AAA',
        toSha: 'ccc',
        patches: patches,
        fullSize: 10000,
      );
      expect(chain, isNotNull);
      expect(chain!.map((e) => e.sha256).toList(), ['s1', 's2']);

      // Total patch bytes (2500) >= 70% of 3000 -> falls back to full asset.
      final tooLarge = resolvePatchChain(
        fromSha: 'aaa',
        toSha: 'ccc',
        patches: patches,
        fullSize: 3000,
      );
      expect(tooLarge, isNull);
    });

    test('parses patches in gamedata_channel.json and keeps legacy compatible', () {
      final parsed = GameDataChannel.parse(jsonEncode({
        'arknights': {
          'url': 'https://example.com/kb.db.gz',
          'sha256': 'to_kb',
          'size': 100000,
          'schema_version': 9,
          'patches': [
            {
              'from_sha': 'from_kb',
              'to_sha': 'to_kb',
              'url': 'https://example.com/patch-kb.db.gz',
              'sha256': 'p_kb',
              'size': 2000,
            },
          ],
        },
        'arknights_story_art': {
          'url': 'https://example.com/art.db',
          'sha256': 'to_art',
          'size': 400000,
          'pack_version': 2,
          'patches': [
            {
              'from_sha': 'from_art',
              'to_sha': 'to_art',
              'url': 'https://example.com/patch-art.db.gz',
              'sha256': 'p_art',
              'size': 5000,
            },
          ],
        },
      }),);
      expect(parsed, isNotNull);
      expect(parsed!.storyArt!.patches, hasLength(1));
      expect(
        parsed.storyArt!.patchChainFrom('from_art')?.single.url,
        'https://example.com/patch-art.db.gz',
      );
    });
  });

  group('StoryArtPackInstaller incremental update', () {
    Future<List<int>> makeArtPackDb(
      Directory dir,
      String name, {
      required String versionNote,
      required Map<String, List<int>> sprites,
    }) async {
      final file = File(p.join(dir.path, name));
      final db = await databaseFactory.openDatabase(file.path);
      try {
        await db.execute(
          'CREATE TABLE pack_manifest (key TEXT PRIMARY KEY, value TEXT)',
        );
        await db.insert('pack_manifest', {'key': 'pack_version', 'value': '2'});
        await db.insert('pack_manifest', {'key': 'variant', 'value': 'standard'});
        await db.insert('pack_manifest', {'key': 'sprite_count', 'value': '${sprites.length}'});
        await db.insert('pack_manifest', {'key': 'kb_commit', 'value': versionNote});
        await db.execute(
          'CREATE TABLE portrait_images (sprite TEXT PRIMARY KEY, webp BLOB)',
        );
        for (final entry in sprites.entries) {
          await db.insert('portrait_images', {
            'sprite': entry.key,
            'webp': Uint8List.fromList(entry.value),
          });
        }
      } finally {
        await db.close();
      }
      return file.readAsBytes();
    }

    Future<List<int>> makePatchGz(
      Directory dir, {
      required String fromSha,
      required String toSha,
      required String newCommit,
      required List<String> deletedSprites,
      required Map<String, List<int>> upsertedSprites,
      required int newSpriteCount,
    }) async {
      final patchDb = File(p.join(dir.path, 'patch.db'));
      final db = await databaseFactory.openDatabase(patchDb.path);
      try {
        await db.execute(
          'CREATE TABLE patch_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
        await db.insert('patch_meta', {'key': 'patch_version', 'value': '1'});
        await db.insert('patch_meta', {'key': 'kind', 'value': 'story_art'});
        await db.insert('patch_meta', {'key': 'from_sha', 'value': fromSha});
        await db.insert('patch_meta', {'key': 'to_sha', 'value': toSha});

        await db.execute(
          'CREATE TABLE patch_tables ('
          'table_name TEXT PRIMARY KEY, mode TEXT NOT NULL, '
          'pk_cols TEXT NOT NULL, create_sql TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE patch_indexes ('
          'table_name TEXT NOT NULL, index_name TEXT NOT NULL, '
          'create_sql TEXT NOT NULL, PRIMARY KEY (table_name, index_name))',
        );

        await db.insert('patch_tables', {
          'table_name': 'pack_manifest',
          'mode': 'replace',
          'pk_cols': '["key"]',
          'create_sql':
              'CREATE TABLE pack_manifest (key TEXT PRIMARY KEY, value TEXT)',
        });
        await db.execute(
          'CREATE TABLE put_pack_manifest (key TEXT PRIMARY KEY, value TEXT)',
        );
        await db.insert('put_pack_manifest', {'key': 'pack_version', 'value': '2'});
        await db.insert('put_pack_manifest', {'key': 'variant', 'value': 'standard'});
        await db.insert('put_pack_manifest', {'key': 'sprite_count', 'value': '$newSpriteCount'});
        await db.insert('put_pack_manifest', {'key': 'kb_commit', 'value': newCommit});

        await db.insert('patch_tables', {
          'table_name': 'portrait_images',
          'mode': 'delta',
          'pk_cols': '["sprite"]',
          'create_sql':
              'CREATE TABLE portrait_images (sprite TEXT PRIMARY KEY, webp BLOB)',
        });
        if (deletedSprites.isNotEmpty) {
          await db.execute('CREATE TABLE del_portrait_images (sprite TEXT)');
          for (final s in deletedSprites) {
            await db.insert('del_portrait_images', {'sprite': s});
          }
        }
        if (upsertedSprites.isNotEmpty) {
          await db.execute(
            'CREATE TABLE put_portrait_images (sprite TEXT PRIMARY KEY, webp BLOB)',
          );
          for (final entry in upsertedSprites.entries) {
            await db.insert('put_portrait_images', {
              'sprite': entry.key,
              'webp': Uint8List.fromList(entry.value),
            });
          }
        }
      } finally {
        await db.close();
      }
      return gzip.encode(await patchDb.readAsBytes());
    }

    test('applies incremental patch without requesting the full pack URL', () async {
      final tmp = await Directory.systemTemp.createTemp('arklores_inc_ok_');
      addTearDown(() => tmp.delete(recursive: true));

      final v1Bytes = await makeArtPackDb(
        tmp,
        'v1.db',
        versionNote: 'commit1',
        sprites: {
          'char_001#1\$1': [1, 2, 3],
          'char_002#1\$1': [4, 5, 6],
        },
      );
      final v1Sha = sha256.convert(v1Bytes).toString();
      const v2Sha = '2222222222222222222222222222222222222222222222222222222222222222';

      final patchGzBytes = await makePatchGz(
        tmp,
        fromSha: v1Sha,
        toSha: v2Sha,
        newCommit: 'commit2',
        deletedSprites: ['char_002#1\$1'],
        upsertedSprites: {
          'char_003#1\$1': [7, 8, 9],
        },
        newSpriteCount: 2,
      );
      final patchSha = sha256.convert(patchGzBytes).toString();

      final installDir = Directory(p.join(tmp.path, 'install'))..createSync();
      final installer = StoryArtPackInstaller(installDirectory: installDir);
      final packFile = File(await installer.path);
      await packFile.writeAsBytes(v1Bytes, flush: true);
      await File('${packFile.path}.asset_sha256').writeAsString(v1Sha, flush: true);

      final requested = <String>[];
      final client = MockClient.streaming((request, _) async {
        requested.add(request.url.toString());
        if (request.url.toString().endsWith('patch.db.gz')) {
          return http.StreamedResponse(
            Stream.value(patchGzBytes),
            200,
            contentLength: patchGzBytes.length,
          );
        }
        return http.StreamedResponse(const Stream.empty(), 500);
      });

      final asset = StoryArtPackAsset(
        url: 'https://example.com/full_v2.db',
        sha256: v2Sha,
        size: patchGzBytes.length * 10,
        kbCommit: 'commit2',
        patches: [
          IncrementalPatch(
            fromSha: v1Sha,
            toSha: v2Sha,
            url: 'https://example.com/patch.db.gz',
            sha256: patchSha,
            size: patchGzBytes.length,
          ),
        ],
      );

      final pack = StoryArtPack(packFile.path);
      addTearDown(pack.close);
      await installer.install(asset, pack: pack, client: client);

      // Full pack URL was never downloaded!
      expect(requested, ['https://example.com/patch.db.gz']);

      final status = await installer.status(asset: asset);
      expect(status.installed, isTrue);
      expect(status.updateAvailable, isFalse);
      expect(status.kbCommit, 'commit2');

      final db = await databaseFactory.openDatabase(packFile.path);
      try {
        final rows = await db.query('portrait_images', orderBy: 'sprite');
        expect(rows.map((r) => r['sprite']).toList(), [
          'char_001#1\$1',
          'char_003#1\$1',
        ]);
      } finally {
        await db.close();
      }
    });

    test('falls back to full pack download when patch fails (404)', () async {
      final tmp = await Directory.systemTemp.createTemp('arklores_inc_fb_');
      addTearDown(() => tmp.delete(recursive: true));

      final v1Bytes = await makeArtPackDb(
        tmp,
        'v1.db',
        versionNote: 'commit1',
        sprites: {'char_001#1\$1': [1, 2, 3]},
      );
      final v2Bytes = await makeArtPackDb(
        tmp,
        'v2.db',
        versionNote: 'commit2',
        sprites: {'char_001#1\$1': [1, 2, 3], 'char_004#1\$1': [9, 9]},
      );
      final v1Sha = sha256.convert(v1Bytes).toString();
      final v2Sha = sha256.convert(v2Bytes).toString();

      final installDir = Directory(p.join(tmp.path, 'install'))..createSync();
      final installer = StoryArtPackInstaller(installDirectory: installDir);
      final packFile = File(await installer.path);
      await packFile.writeAsBytes(v1Bytes, flush: true);
      await File('${packFile.path}.asset_sha256').writeAsString(v1Sha, flush: true);

      final requested = <String>[];
      final client = MockClient.streaming((request, _) async {
        requested.add(request.url.toString());
        if (request.url.toString().endsWith('missing.db.gz')) {
          return http.StreamedResponse(const Stream.empty(), 404);
        }
        return http.StreamedResponse(
          Stream.value(v2Bytes),
          200,
          contentLength: v2Bytes.length,
        );
      });

      final asset = StoryArtPackAsset(
        url: 'https://example.com/full_v2.db',
        sha256: v2Sha,
        size: v2Bytes.length,
        kbCommit: 'commit2',
        patches: [
          IncrementalPatch(
            fromSha: v1Sha,
            toSha: v2Sha,
            url: 'https://example.com/missing.db.gz',
            sha256: 'deadbeef',
            size: 100,
          ),
        ],
      );

      final pack = StoryArtPack(packFile.path);
      addTearDown(pack.close);
      await installer.install(
        asset,
        pack: pack,
        client: client,
        maxAttempts: 1,
        retryDelay: Duration.zero,
      );

      expect(requested, [
        'https://example.com/missing.db.gz',
        'https://example.com/full_v2.db',
      ]);
      final status = await installer.status(asset: asset);
      expect(status.updateAvailable, isFalse);
      expect(status.kbCommit, 'commit2');
    });
  });
}
