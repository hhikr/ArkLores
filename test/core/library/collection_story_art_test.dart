import 'dart:io';
import 'dart:typed_data';

import 'package:arklores/core/agent/agent_provider.dart';
import 'package:arklores/core/gamedata/build/story_art_index.dart';
import 'package:arklores/core/gamedata/gamedata_installer.dart';
import 'package:arklores/core/gamedata/gamedata_knowledge_store.dart';
import 'package:arklores/core/gamedata/gamedata_provider.dart';
import 'package:arklores/core/gamedata/story_art_pack.dart';
import 'package:arklores/core/gamedata/story_art_pack_provider.dart';
import 'package:arklores/core/library/collection_story_art.dart';
import 'package:arklores/core/library/library_provider.dart';
import 'package:arklores/core/library/library_queries.dart';
import 'package:arklores/core/library/story_art.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/gamedata_fixture.dart';
import '../../support/sqlite.dart';
import '../../support/temp_dir.dart';

class _Absent extends StoryArtPack {
  _Absent() : super('absent');
  @override
  Future<bool> get installed async => false;
}

class _Present extends _Absent {
  @override
  Future<StoryArtImage?> artImage(String imageId, String kind) async =>
      StoryArtImage(Uint8List.fromList(imageId.codeUnits), 160, 90, kind, false);
  @override
  Future<PortraitLayers?> layers(String sprite) async =>
      PortraitLayers(base: Uint8List.fromList(sprite.codeUnits));
  @override
  Future<bool> get installed async => true;
  @override
  Future<Map<(String, String), StoryArtInfo>> artInfo(
          Iterable<(String, String)> keys,) async =>
      {
        for (final key in keys) key: StoryArtInfo(160, 90, 'background', false),
      };
}

void main() {
  setUpAll(useSqfliteFfi);
  test('provider reads production events across stories in collection order',
      () async {
    final dir = await Directory.systemTemp.createTemp('collection-art-data');
    final db = await createGameDataDb('${dir.path}/kb.db');
    await ensureStoryArtTable(db);
    for (final id in ['a', 'b']) {
      await db.insert('story_art_events', {
        'story_id': id,
        'seq': 0,
        'at_line': 4,
        'kind': 'background',
        'image': id,
      });
    }
    await db.execute('CREATE TABLE speaker_portraits (speaker TEXT, group_id TEXT, lines INTEGER, top_sprite TEXT)');
    await db.execute("INSERT INTO speaker_portraits VALUES ('阿米娅', 'amiya', 42, 'sprite')");
    final store = GameDataKnowledgeStore(dbPath: db.path);
    final c = ProviderContainer(
      overrides: [
        sharedGameDataStoreProvider.overrideWithValue(store),
        gameDataInstalledProvider.overrideWith((ref) async =>
            GameDataInstallStatus(
                installed: true,
                dbPath: db.path,
                bytes: 1,
                manifest: const {},),),
        collectionStoriesProvider.overrideWith(
          (ref, _) async => const [
            LibraryEntry(id: 'story:b', rawId: 'b', type: 'story', name: 'B'),
            LibraryEntry(id: 'story:a', rawId: 'a', type: 'story', name: 'A'),
          ],
        ),
        storyArtPackProvider.overrideWith((ref) async => _Present()),
      ],
    );
    try {
      final result =
          await c.read(collectionStoryArtProvider('collection').future);
      expect(result.map((a) => a.storyId), ['b', 'a']);
      expect(result.every((a) => a.shot.at == 4 && !a.shot.missing), true);
      expect(await readStoryArtEvents(db, []), isEmpty);
      final scene = await c.read(timelineEventThumbProvider((storyId: 'a', speaker: null)).future);
      expect(scene?.bytes, 'a'.codeUnits);
      final portrait = await c.read(timelineEventThumbProvider((storyId: null, speaker: '阿米娅')).future);
      expect(portrait?.isPortrait, isTrue);
      expect(portrait?.bytes, 'sprite'.codeUnits);
    } finally {
      c.dispose();
      await store.close();
      await db.close();
      await deleteTempDir(dir);
    }
  });
  test('old knowledge bases work and updated covers are keyed by collection', () async {
    final dir = await Directory.systemTemp.createTemp('archive-posters');
    final db = await createGameDataDb('${dir.path}/kb.db');
    final store = GameDataKnowledgeStore(dbPath: db.path);
    final c = ProviderContainer(overrides: [
      sharedGameDataStoreProvider.overrideWithValue(store),
      gameDataInstalledProvider.overrideWith((ref) async => GameDataInstallStatus(
        installed: true, dbPath: db.path, bytes: 1, manifest: const {},
      ),),
    ],);
    try {
      expect(await c.read(archivePostersProvider.future), isEmpty);
      await db.execute('CREATE TABLE IF NOT EXISTS collections(id TEXT PRIMARY KEY, name TEXT, kind TEXT)');
      await db.execute("INSERT INTO collections(id,name,kind) VALUES ('cover01','test','main')");
      await db.execute('CREATE TABLE story_covers(collection_id TEXT PRIMARY KEY, name TEXT, source TEXT, webp BLOB)');
      await db.execute("INSERT INTO story_covers VALUES ('cover01','test','source',X'0102')");
      c.invalidate(archivePostersProvider);
      final posters = await c.read(archivePostersProvider.future);
      expect(posters['cover01'], [1, 2]);
    } finally {
      c.dispose();
      await store.close();
      await db.close();
      await deleteTempDir(dir);
    }
  });

  const stories = [
    LibraryEntry(id: 'story:b', rawId: 'b', type: 'story', name: 'Second'),
    LibraryEntry(id: 'story:a', rawId: 'a', type: 'story', name: 'First'),
  ];
  test(
      'collection order, cross-story deduplication, moved layers count once',
      () {
    final art = groupCollectionArt(
      stories,
      const [
        StoryArtEvent(
            storyId: 'a', seq: 0, at: 0, kind: 'background', image: 'shared',),
        StoryArtEvent(storyId: 'a', seq: 1, at: 1, kind: 'cg', image: 'unique'),
        StoryArtEvent(
            storyId: 'b', seq: 0, at: 0, kind: 'background', image: 'shared',),
        StoryArtEvent(
            storyId: 'b', seq: 1, at: 1, kind: 'item', image: 'layer',),
        StoryArtEvent(
            storyId: 'b', seq: 2, at: 2, kind: 'item', image: 'layer', x: 20,),
      ],
      (_, __) => false,
    );
    expect(art.map((a) => a.storyId), ['b', 'b', 'a']);
    expect(art.last.shot.image, 'unique');
    expect(art[1].shot.layers.single.x, 0);
  });
  test('missing pack and Endfield need no database', () async {
    final c = ProviderContainer(overrides: [
      storyArtPackProvider.overrideWith((ref) async => _Absent()),
    ],);
    addTearDown(c.dispose);
    expect(
        await c.read(collectionStoryArtProvider('collection').future), isEmpty,);
    expect(await c.read(collectionStoryArtProvider('ef/collection').future),
        isEmpty,);
  });
}
