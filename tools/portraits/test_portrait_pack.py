"""Offline portrait pipeline tests. Requires standard library + Pillow 12.3.

Run: python -I -m unittest discover -s tools/portraits -p test_portrait_pack.py
"""

import contextlib
from contextlib import closing
from concurrent.futures import ThreadPoolExecutor
import http.client
import io
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
import urllib.error
from unittest.mock import patch

from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_portrait_pack import build, difference_box
from check_portrait_pack import check, reconstruct
from fetch_assets import Downloader, asset_url, fetch, parse_character_keys, parse_ls_tree, png_path


class PortraitPackTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.cache = self.root / 'cache'
        (self.cache / 'png').mkdir(parents=True)
        (self.cache / 'index.json').write_text(json.dumps({'artwork_version': 'fixture', 'sprites': {}}))
        self.kb = self.root / 'kb.db'
        with closing(sqlite3.connect(self.kb)) as db:
            db.executescript("""
                CREATE TABLE portrait_sprites (
                  sprite TEXT PRIMARY KEY,
                  group_id TEXT NOT NULL,
                  face INTEGER NOT NULL,
                  body INTEGER NOT NULL,
                  lines INTEGER NOT NULL
                ) WITHOUT ROWID;
                CREATE INDEX portrait_sprites_group ON portrait_sprites(group_id);
                CREATE TABLE gamedata_manifest(key TEXT PRIMARY KEY, value TEXT NOT NULL);
                INSERT INTO gamedata_manifest VALUES ('source_arknights_commit', 'fixture-commit');
            """)

    def add(self, sprite, image, lines=1):
        group, suffix = sprite.split('#')
        with closing(sqlite3.connect(self.kb)) as db:
            face, body = map(int, suffix.split('$'))
            db.execute('INSERT INTO portrait_sprites VALUES (?, ?, ?, ?, ?)', (sprite, group, face, body, lines))
            db.commit()
        if image is not None:
            image.save(png_path(self.cache, sprite))

    def run_build(self, name='pack.db', **kwargs):
        out = self.root / name
        with contextlib.redirect_stdout(io.StringIO()):
            build(self.kb, self.cache, out, **kwargs)
        return out

    def test_small_patches_coordinates_and_reconstruction(self):
        base = Image.new('RGBA', (100, 100), (0, 0, 0, 255))
        self.add('unit#1$1', base, 20)
        for face, x in ((2, 20), (3, 60)):
            image = base.copy()
            ImageDraw.Draw(image).rectangle((x, 30, x + 9, 39), fill=(255, 255, 255, 255))
            self.add(f'unit#{face}$1', image)
        with closing(sqlite3.connect(self.run_build())) as db:
            self.assertEqual(db.execute('SELECT count(*) FROM portrait_bases').fetchone()[0], 1)
            self.assertEqual(db.execute("SELECT value FROM pack_manifest WHERE key='source'").fetchone()[0], 'arknights_assets2')
            rows = db.execute('SELECT * FROM portrait_images ORDER BY sprite').fetchall()
            self.assertIsNone(rows[0][7])
            for row, x in zip(rows[1:], (20, 60)):
                self.assertEqual(row[2:6], (x - 4, 26, 18, 18))
                reference = base.copy()
                ImageDraw.Draw(reference).rectangle((x, 30, x + 9, 39), fill=(255, 255, 255, 255))
                diff = ImageChops.difference(reconstruct(db, row), reference)
                self.assertLessEqual(max(high for _, high in diff.getextrema()), 3)

    def test_full_blank_tie_and_determinism(self):
        self.add('unit#2$1', Image.new('RGBA', (80, 120), 'white'))
        self.add('unit#1$1', Image.new('RGBA', (80, 120), 'black'))
        self.add('unit#3$1', Image.new('RGBA', (80, 120)))
        self.add('empty#1$1', Image.new('RGBA', (80, 120)))
        self.add('missing#1$1', None)
        outputs = [self.run_build(name, height=60) for name in ('a.db', 'b.db')]
        with closing(sqlite3.connect(outputs[0])) as a, closing(sqlite3.connect(outputs[1])) as b:
            for table in ('portrait_bases', 'portrait_images'):
                self.assertEqual(a.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall(), b.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall())
            self.assertEqual(a.execute('SELECT sprite FROM portrait_bases').fetchone()[0], 'unit#1$1')
            self.assertIsNone(a.execute("SELECT base_id FROM portrait_images WHERE sprite='unit#2$1'").fetchone()[0])
            for sprite in ('unit#3$1', 'empty#1$1'):
                row = a.execute('SELECT * FROM portrait_images WHERE sprite=?', (sprite,)).fetchone()
                self.assertEqual(row[1:], (None, None, None, 0, 0, 1, None))
            self.assertEqual(a.execute("SELECT value FROM pack_manifest WHERE key='missing_count'").fetchone()[0], '1')

    def test_unchanged_sets_are_copied_from_the_previous_pack(self):
        base = Image.new('RGBA', (60, 60), (0, 0, 0, 255))
        self.add('keep#1$1', base, 5)
        self.add('keep#2$1', Image.new('RGBA', (60, 60), (255, 0, 0, 255)))
        self.add('grow#1$1', base, 5)
        first = self.run_build('pack.db')
        with closing(sqlite3.connect(first)) as db:
            before = {t: db.execute(f'SELECT * FROM {t} ORDER BY 1').fetchall() for t in ('portrait_bases', 'portrait_images')}
        self.add('grow#2$1', Image.new('RGBA', (60, 60), (0, 0, 255, 255)))
        with patch('build_portrait_pack.prepare_group', wraps=__import__('build_portrait_pack').prepare_group) as encode:
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                with patch('build_portrait_pack.ProcessPoolExecutor', ThreadPoolExecutor):
                    stats = build(self.kb, self.cache, first)
        self.assertEqual([call.args[1] for call in encode.call_args_list], [('grow', 1)])
        self.assertEqual(stats['reused_groups'], 1)
        with closing(sqlite3.connect(first)) as db:
            for table in ('portrait_bases', 'portrait_images'):
                rows = db.execute(f"SELECT * FROM {table} WHERE {'base_id' if table == 'portrait_bases' else 'sprite'} LIKE 'keep%' ORDER BY 1").fetchall()
                self.assertEqual(rows, [r for r in before[table] if r[0].startswith('keep')])
            self.assertEqual(db.execute("SELECT count(*) FROM portrait_images WHERE sprite LIKE 'grow%'").fetchone()[0], 2)
        fresh = self.run_build('fresh.db', previous=self.root / 'none.db')
        with closing(sqlite3.connect(first)) as a, closing(sqlite3.connect(fresh)) as b:
            for table in ('portrait_bases', 'portrait_images', 'pack_groups'):
                self.assertEqual(a.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall(), b.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall())

    def test_rgb_difference_without_alpha_difference(self):
        base = Image.new('RGBA', (100, 100), (10, 10, 10, 255))
        image = base.copy()
        image.putpixel((50, 50), (17, 10, 10, 255))
        self.assertEqual(difference_box(image, base), (46, 46, 55, 55))
        image.putpixel((50, 50), (16, 10, 10, 255))
        self.assertIsNone(difference_box(image, base))

    def test_resize_width_rounds_half_up(self):
        self.add('unit#1$1', Image.new('RGBA', (5, 4), 'white'))
        with closing(sqlite3.connect(self.run_build(height=2))) as db:
            self.assertEqual(db.execute('SELECT width, height FROM portrait_bases').fetchone(), (3, 2))

    def test_hd_keeps_the_source_size_and_reuses_nothing_standard(self):
        self.add('unit#1$1', Image.new('RGBA', (900, 1000), 'white'), 3)
        standard = self.run_build('standard.db')
        with closing(sqlite3.connect(standard)) as db:
            self.assertEqual(db.execute('SELECT width, height FROM portrait_bases').fetchone(), (720, 800))
            self.assertNotIn('variant', json.loads(db.execute('SELECT signature FROM pack_groups').fetchone()[0]))
            self.assertEqual(db.execute("SELECT value FROM pack_manifest WHERE key='variant'").fetchone()[0], 'standard')
        with patch('build_portrait_pack.ProcessPoolExecutor', ThreadPoolExecutor), \
                patch('build_portrait_pack.prepare_group', wraps=__import__('build_portrait_pack').prepare_group) as encode, \
                contextlib.redirect_stdout(io.StringIO()):
            stats = build(self.kb, self.cache, self.root / 'hd.db', previous=standard, variant='hd')
        self.assertEqual(stats['reused_groups'], 0)
        self.assertEqual(encode.call_args_list[0].args[3:], (4096, 92, 92))
        with closing(sqlite3.connect(self.root / 'hd.db')) as db:
            self.assertEqual(db.execute('SELECT width, height FROM portrait_bases').fetchone(), (900, 1000))
            self.assertEqual(db.execute("SELECT value FROM pack_manifest WHERE key='variant'").fetchone()[0], 'hd')

    def test_paste_replaces_transparent_patch(self):
        from build_portrait_pack import encode
        db = sqlite3.connect(':memory:')
        self.addCleanup(db.close)
        db.execute('CREATE TABLE portrait_bases(base_id TEXT, webp BLOB)')
        db.execute('INSERT INTO portrait_bases VALUES (?, ?)', ('unit$1', encode(Image.new('RGBA', (10, 10), 'white'), 80)))
        row = ('unit#2$1', 'unit$1', 3, 4, 2, 2, 0, encode(Image.new('RGBA', (2, 2)), 85))
        self.assertEqual(reconstruct(db, row).getpixel((3, 4))[3], 0)

    def test_check_reference_uses_group_union(self):
        base = Image.new('RGBA', (100, 100))
        ImageDraw.Draw(base).rectangle((10, 10, 60, 90), fill='white')
        self.add('unit#1$1', base, 10)
        image = base.copy()
        ImageDraw.Draw(image).rectangle((80, 10, 90, 90), fill='white')
        self.add('unit#2$1', image)
        out = self.run_build(height=60)
        with contextlib.redirect_stdout(io.StringIO()):
            result = check(out, self.cache, sheet=self.root / 'sheet.png')
        self.assertEqual(result['same']['count'], 1)
        self.assertTrue((self.root / 'sheet.png').is_file())

    def test_asset_url_encodes_hash_and_dollar(self):
        self.assertEqual(
            asset_url('assets/dyn/avg/characters/avg_003_kalts_1/avg_003_kalts_1#1$1.png', 'deadbeef'),
            'https://raw.githubusercontent.com/ArknightsAssets/ArknightsAssets2/deadbeef/assets/dyn/avg/characters/avg_003_kalts_1/avg_003_kalts_1%231%241.png',
        )

    def test_parse_character_keys_handles_all_repo_naming_patterns(self):
        self.assertIn('avg_003_kalts_1#1$1', parse_character_keys('avg_003_kalts_1/avg_003_kalts_1#1$1.png'))
        self.assertIn('avg_202_demkni_1#1$1', parse_character_keys('avg_202_demkni_1$1.png'))
        self.assertIn('char_002_amiya_1#5$1', parse_character_keys('char_002_amiya_1/char_002_amiya_5.png'))
        self.assertIn('char_456_ash_1#2$1', parse_character_keys('char_456_ash_1/char_456_ash_1_2.png'))
        self.assertIn('char_017_homura_3#4$1', parse_character_keys('char_017_homura_3/char_017_homura_4.png'))
        self.assertIn('avg_4155_talr_1#10$2', parse_character_keys('avg_4155_talr_1/10$2.png.png'))
        self.assertIn('avg_npc_135#1$1', parse_character_keys('avg_npc_135/avg_npc_135_1#1.png'))
        self.assertIn('avg_npc_135_1#1$1', parse_character_keys('avg_npc_135/avg_npc_135_1#1.png'))

    def test_parse_ls_tree_builds_complete_catalog(self):
        ls_out = '\n'.join([
            '100644 blob aaa111\tassets/dyn/avg/characters/avg_003_kalts_1/avg_003_kalts_1#1$1.png',
            '100644 blob bbb222\tassets/dyn/avg/backgrounds/21_g1_room.png',
            '100644 blob ccc333\tassets/dyn/avg/images/071_mini01.png',
            '100644 blob ddd444\tassets/dyn/avg/items/cgitem_41_i12_1.png',
            '100644 blob eee555\tassets/dyn/avg/animatedkv/ignore.atlas',
        ])
        cat = parse_ls_tree(ls_out, 'commit123')
        self.assertEqual(cat['commit'], 'commit123')
        self.assertEqual(cat['characters']['avg_003_kalts_1#1$1'], {'object_key': 'assets/dyn/avg/characters/avg_003_kalts_1/avg_003_kalts_1#1$1.png', 'sha': 'aaa111'})
        self.assertEqual(cat['art']['background']['21_g1_room']['sha'], 'bbb222')
        self.assertEqual(cat['art']['illustration']['071_mini01']['sha'], 'ccc333')
        self.assertEqual(cat['art']['item']['cgitem_41_i12_1']['sha'], 'ddd444')

    def test_retry_intervals_and_global_throttle(self):
        downloader = Downloader()
        error = urllib.error.HTTPError('https://example.invalid', 503, 'busy', {}, None)
        with patch('fetch_assets.urllib.request.urlopen', side_effect=error) as request, patch('fetch_assets.time.sleep') as sleep, patch.object(downloader, 'wait'), contextlib.redirect_stdout(io.StringIO()):
            self.assertFalse(downloader.download('https://example.invalid', self.root / 'asset.png', 3))
        self.assertEqual(request.call_count, 4)
        self.assertEqual([call.args[0] for call in sleep.call_args_list], [5, 15, 45])
        self.assertGreater(downloader.paused_until, 0)
        request_headers = request.call_args.args[0].headers
        self.assertIn('ArkLores portrait pack builder', request_headers['User-agent'])

    def test_download_validates_size_and_replaces_part(self):
        downloader = Downloader()
        destination = self.root / 'asset.png'
        with patch('fetch_assets.urllib.request.urlopen', side_effect=lambda *args, **kwargs: io.BytesIO(b'png')), patch('fetch_assets.time.sleep') as sleep, contextlib.redirect_stdout(io.StringIO()):
            self.assertFalse(downloader.download('https://example.invalid', destination, 4))
            self.assertFalse(destination.exists())
            self.assertTrue(downloader.download('https://example.invalid', destination, 3))
        self.assertEqual(destination.read_bytes(), b'png')
        self.assertFalse(Path(str(destination) + '.part').exists())
        self.assertEqual(sleep.call_count, 3)

    def test_download_resumes_partial_response(self):
        destination = self.root / 'asset.png'
        Path(str(destination) + '.part').write_bytes(b'ab')
        response = io.BytesIO(b'cd')
        response.status = 206
        with patch('fetch_assets.urllib.request.urlopen', return_value=response) as request:
            self.assertTrue(Downloader().download('https://example.invalid', destination, 4))
        self.assertEqual(destination.read_bytes(), b'abcd')
        self.assertEqual(request.call_args.args[0].get_header('Range'), 'bytes=2-')

    def test_truncated_http_response_is_retried(self):
        downloader = Downloader()
        destination = self.root / 'asset.png'
        with patch('fetch_assets.urllib.request.urlopen', side_effect=[http.client.IncompleteRead(b'p', 2), io.BytesIO(b'png')]), patch('fetch_assets.time.sleep') as sleep, contextlib.redirect_stdout(io.StringIO()):
            self.assertTrue(downloader.download('https://example.invalid', destination, 3))
        sleep.assert_called_once_with(5)

    def test_fetch_resume_and_missing(self):
        self.add('unit#1$1', Image.new('RGBA', (10, 10), 'white'))
        self.add('absent#1$1', None)
        catalog = {
            'commit': 'fixture',
            'characters': {'unit#1$1': {'object_key': 'assets/dyn/avg/characters/unit/unit#1$1.png', 'sha': 'sha1'}},
            'art': {'background': {}, 'illustration': {}, 'item': {}},
        }
        (self.cache / 'index.json').write_text(json.dumps({'artwork_version': 'fixture', 'sprites': {'unit#1$1': catalog['characters']['unit#1$1']}}))
        with patch('fetch_assets.Downloader.download') as download, patch('fetch_assets.ThreadPoolExecutor', wraps=ThreadPoolExecutor) as pool, contextlib.redirect_stdout(io.StringIO()):
            result = fetch(self.kb, self.cache, catalog, workers=10)
        download.assert_not_called()
        pool.assert_called_once_with(max_workers=4)
        self.assertEqual(result['skipped'], 1)
        self.assertEqual(result['missing'], 1)
        self.assertEqual((self.cache / 'missing.txt').read_text(), 'absent#1$1\n')
        index = json.loads((self.cache / 'index.json').read_text())
        self.assertEqual(list(index['sprites']), ['unit#1$1'])

        def replacement(url, destination, expected=None):
            destination.write_bytes(b'pngdata')
            return True

        catalog['characters']['unit#1$1']['sha'] = 'sha2'
        with patch('fetch_assets.Downloader.download', side_effect=replacement) as download, contextlib.redirect_stdout(io.StringIO()):
            result = fetch(self.kb, self.cache, catalog)
        self.assertEqual(result['downloaded'], 1)
        download.assert_called_once()


class StoryArtTest(unittest.TestCase):
    def test_sizes_and_transparency(self):
        from story_art import resize_art
        for category in ('background', 'item'):
            image = resize_art(Image.new('RGBA', (2560, 1000)), category)
            self.assertEqual(image.size, (2560, 1000) if category == 'item' else (1280, 500))
            self.assertEqual(image.mode, 'RGBA')
            self.assertEqual(resize_art(Image.new('RGBA', (3, 3), 'white'), category).mode, 'RGB')
        self.assertEqual(resize_art(Image.new('RGB', (2000, 1000)), 'illustration').size, (1600, 800))
        self.assertEqual(resize_art(Image.new('RGB', (1600, 4000)), 'illustration').size, (1280, 3200))
        self.assertEqual(resize_art(Image.new('RGB', (20, 30)), 'illustration').size, (20, 30))

    def test_transparency_threshold_for_all_categories(self):
        from story_art import resize_art
        for category in ('background', 'illustration', 'item'):
            with self.subTest(category=category):
                noise = Image.new('RGBA', (100, 100), (20, 30, 40, 254))
                self.assertEqual(resize_art(noise, category).mode, 'RGB')
                corner = noise.copy()
                for i in range(99):
                    corner.putpixel((i, 0), (20, 30, 40, 0))
                self.assertEqual(resize_art(corner, category).mode, 'RGB')
                corner.putpixel((99, 0), (20, 30, 40, 0))
                self.assertEqual(resize_art(corner, category).mode, 'RGB')
                corner.putpixel((0, 1), (20, 30, 40, 249))
                self.assertEqual(resize_art(corner, category).mode, 'RGBA')
                overlay = Image.new('RGBA', (100, 100), (20, 30, 40, 0))
                self.assertEqual(resize_art(overlay, category).mode, 'RGBA')
                half = Image.new('RGBA', (100, 100), (0, 0, 0, 77))
                self.assertEqual(resize_art(half, category).mode, 'RGBA')
                threshold = Image.new('RGBA', (100, 100), (0, 0, 0, 250))
                self.assertEqual(resize_art(threshold, category).mode, 'RGB')

    def test_layouts(self):
        from story_art import compose
        images = [Image.new('RGBA', (5, 5), color) for color in ('red', 'green', 'blue', 'white')]
        self.assertEqual(compose(images[:2], 'row').size, (10, 5))
        self.assertEqual(compose(images[:2], 'column').size, (5, 10))
        grid = compose(images, 'grid2')
        self.assertEqual([grid.getpixel(p)[:3] for p in ((0, 0), (5, 0), (0, 5), (5, 5))], [(255, 0, 0), (0, 128, 0), (0, 0, 255), (255, 255, 255)])

    def test_solid(self):
        from story_art import solid
        image = Image.new('RGBA', (64, 64), (100, 100, 100, 255))
        self.assertEqual(solid(image), 1)
        image.putpixel((0, 0), (104, 100, 100, 255))
        self.assertEqual(solid(image), 1)
        ImageDraw.Draw(image).rectangle((0, 0, 31, 63), fill='black')
        self.assertEqual(solid(image), 0)

    def test_art_requests_prefers_composite_and_reports_missing(self):
        from fetch_assets import art_requests
        with tempfile.TemporaryDirectory() as temp:
            kb = Path(temp) / 'kb'
            with closing(sqlite3.connect(kb)) as db:
                db.executescript("CREATE TABLE story_art_events(image, layout, kind); INSERT INTO story_art_events(image,layout) VALUES ('a/b','row'),('c/d','column'),('c/d','row'),('c/d','row'),('absent',NULL);")
                db.execute("UPDATE story_art_events SET kind='background'")
                db.commit()
            catalog = {
                'commit': 'fixture',
                'characters': {},
                'art': {
                    'background': {
                        'a/b': {'asset_id': 'a/b', 'category': 'background', 'object_key': 'composite', 'sha': 's1'},
                        'c': {'asset_id': 'c', 'category': 'background', 'object_key': 'c', 'sha': 's2'},
                        'd': {'asset_id': 'd', 'category': 'background', 'object_key': 'd', 'sha': 's3'},
                    },
                    'illustration': {},
                    'item': {},
                },
            }
            with contextlib.redirect_stdout(io.StringIO()):
                assets, missing, layouts = art_requests(kb, catalog)
            self.assertEqual(set(assets), {'background:a/b', 'background:c', 'background:d'})
            self.assertEqual(missing, ['background:absent'])
            self.assertEqual(layouts['background:c/d']['layout'], 'row')

    def test_categories_follow_event_and_fallback(self):
        from fetch_assets import art_requests
        with tempfile.TemporaryDirectory() as temp:
            kb = Path(temp) / 'kb'
            with closing(sqlite3.connect(kb)) as db:
                db.executescript("CREATE TABLE story_art_events(image, layout, kind); INSERT INTO story_art_events VALUES ('scene',NULL,'background'),('scene',NULL,'cg'),('scene',NULL,'item'),('fallback',NULL,'cg');")
            catalog = {
                'commit': 'fixture',
                'characters': {},
                'art': {
                    'background': {'scene': {'asset_id': 'scene', 'category': 'background', 'object_key': 'bg', 'sha': 's1'}},
                    'illustration': {'scene': {'asset_id': 'scene', 'category': 'illustration', 'object_key': 'cg', 'sha': 's2'}},
                    'item': {'fallback': {'asset_id': 'fallback', 'category': 'item', 'object_key': 'item', 'sha': 's3'}},
                },
            }
            assets, missing, images = art_requests(kb, catalog)
            self.assertEqual(set(assets), {'background:scene', 'illustration:scene', 'item:fallback'})
            self.assertEqual(set(images), {'background:scene', 'illustration:scene', 'item:fallback'})
            self.assertEqual(missing, [])

    def test_art_incremental_matches_fresh(self):
        from build_portrait_pack import encode
        from fetch_assets import art_path
        from story_art import add_art
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            kb, cache = root / 'kb', root / 'cache'
            art_path(cache, 'background', 'scene').parent.mkdir(parents=True)
            Image.new('RGBA', (16, 8), 'black').save(art_path(cache, 'background', 'scene'))
            (cache / 'index.json').write_text(json.dumps({'assets': {'background:scene': {'category': 'background', 'object_key': 'x', 'sha': 's1'}}, 'images': {'background:scene': {'category': 'background', 'image_id': 'scene', 'parts': ['scene'], 'layout': None}}}), encoding='utf-8')
            with closing(sqlite3.connect(kb)) as db:
                db.execute('CREATE TABLE story_art_events(image, layout)')
                db.execute("INSERT INTO story_art_events VALUES ('scene', NULL)")
                db.commit()
            gamedata = {'stage_table': {}, 'story_review_meta_table': {}}

            def output():
                db = sqlite3.connect(':memory:')
                db.executescript('CREATE TABLE art_images(category, image_id, width, height, solid, webp); CREATE TABLE art_titles(image_id, title, description, group_key); CREATE TABLE pack_groups(base_id, signature);')
                return db

            first, incremental, fresh = output(), output(), output()
            self.addCleanup(first.close)
            self.addCleanup(incremental.close)
            self.addCleanup(fresh.close)
            add_art(first, None, {}, kb, cache, gamedata, encode)
            signatures = dict(first.execute('SELECT * FROM pack_groups'))
            with patch('story_art.resize_art', side_effect=AssertionError('should reuse')):
                add_art(incremental, first, signatures, kb, cache, gamedata, encode)
            add_art(fresh, None, {}, kb, cache, gamedata, encode)
            legacy = {key: value.replace('"spec": 5', '"spec": 4') for key, value in signatures.items()}
            self.assertNotEqual(legacy, signatures)
            changed = output()
            self.addCleanup(changed.close)
            with patch('story_art.resize_art', wraps=__import__('story_art').resize_art) as resize:
                add_art(changed, first, legacy, kb, cache, gamedata, encode)
                self.assertEqual(resize.call_count, 1)
            for table in ('art_images', 'art_titles', 'pack_groups'):
                self.assertEqual(incremental.execute(f'SELECT * FROM {table}').fetchall(), fresh.execute(f'SELECT * FROM {table}').fetchall())

    def test_two_categories_keep_distinct_images_and_alpha(self):
        from build_portrait_pack import encode
        from fetch_assets import art_path
        from story_art import add_art
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            kb, cache = root / 'kb', root / 'cache'
            assets, images = {}, {}
            for category, color in [('background', 'white'), ('illustration', (255, 0, 0, 0))]:
                path = art_path(cache, category, 'scene')
                path.parent.mkdir(parents=True, exist_ok=True)
                Image.new('RGBA', (8, 8), color).save(path)
                key = category + ':scene'
                assets[key] = {'object_key': key, 'sha': category}
                images[key] = {'category': category, 'image_id': 'scene', 'parts': ['scene'], 'layout': None}
            (cache / 'index.json').write_text(json.dumps({'assets': assets, 'images': images}), encoding='utf-8')
            with closing(sqlite3.connect(kb)) as db:
                db.execute('CREATE TABLE story_art_events(image, kind, layout)')
            gamedata = {
                'stage_table': {
                    'cgGalleryGroups': {'setId_test': {'storySetId': 'setId_test', 'displays': ['cgId_test_1']}},
                    'cgGalleryDisplays': {'cgId_test_1': {'displayId': 'cgId_test_1', 'cgList': ['scene'], 'displayName': 'title', 'displayDesc': 'desc'}},
                    'cgGalleryCgs': {'scene': {'cgId': 'scene', 'compositeList': None}},
                },
                'story_review_meta_table': {},
            }
            db = sqlite3.connect(':memory:')
            self.addCleanup(db.close)
            db.executescript('CREATE TABLE art_images(category, image_id, width, height, solid, webp, PRIMARY KEY(category,image_id)); CREATE TABLE art_titles(image_id PRIMARY KEY, title, description, group_key); CREATE TABLE pack_groups(base_id PRIMARY KEY, signature);')
            add_art(db, None, {}, kb, cache, gamedata, encode)
            rows = db.execute('SELECT category, webp FROM art_images ORDER BY category').fetchall()
            self.assertEqual([row[0] for row in rows], ['background', 'illustration'])
            with Image.open(io.BytesIO(rows[1][1])) as image:
                self.assertLess(image.convert('RGBA').getchannel('A').getextrema()[0], 255)
            self.assertEqual(db.execute('SELECT * FROM art_titles').fetchall(), [('scene', 'title', 'desc', 'setid_test/cgid_test_1')])

    def test_titles_reads_stage_table_composites_and_legacy_archive(self):
        from story_art import titles
        with tempfile.TemporaryDirectory() as temp:
            excel = Path(temp) / 'zh_CN' / 'gamedata' / 'excel'
            excel.mkdir(parents=True)
            (excel / 'stage_table.json').write_text(json.dumps({
                'cgGalleryGroups': {
                    'setId_mainline_2_6': {'storySetId': 'setId_mainline_2_6', 'displays': ['cgId_mainline_2_6_10']},
                },
                'cgGalleryDisplays': {
                    'cgId_mainline_2_6_10': {
                        'displayId': 'cgId_mainline_2_6_10',
                        'cgList': ['50_g21_1'],
                        'displayName': '拓开前路',
                        'displayDesc': '维娜知道自己该怎么做。',
                    },
                },
                'cgGalleryCgs': {
                    '50_g21_1': {
                        'cgId': '50_g21_1',
                        'compositeType': 'VERTICAL',
                        'compositeList': [{'cgId': '50_g21_1'}, {'cgId': '50_g21_2'}],
                    },
                },
            }, ensure_ascii=False), encoding='utf-8')
            (excel / 'story_review_meta_table.json').write_text(json.dumps({
                'actArchiveResData': {
                    'pics': {
                        'pic_rogue_1_34': {'id': 'pic_rogue_1_34', 'desc': '落幕', 'assetPath': '24_RL01', 'picDescription': '欢庆吧！'},
                    },
                },
                'actArchiveData': {
                    'components': {
                        'rogue_1': {'pic': {'pics': {'pic_rogue_1_34': {'picId': 'pic_rogue_1_34', 'picSortId': 38}}}},
                    },
                },
            }, ensure_ascii=False), encoding='utf-8')
            result = titles(temp)
            for key in ('50_g21_1', '50_g21_2', '50_g21_1/50_g21_2'):
                self.assertEqual(result[key], ('拓开前路', '维娜知道自己该怎么做。', 'setid_mainline_2_6/cgid_mainline_2_6_10'))
            self.assertEqual(result['24_rl01'], ('落幕', '欢庆吧！', 'rogue_1/pic_rogue_1_34'))


class StoryArtLayersTest(unittest.TestCase):
    def test_item_keeps_original_pixels_and_alpha(self):
        from story_art import resize_art
        image = Image.new('RGBA', (1851, 900), (0, 0, 0, 77))
        result = resize_art(image, 'item')
        self.assertEqual(result.size, image.size)
        self.assertEqual(result.mode, 'RGBA')
        self.assertEqual(result.getpixel((0, 0)), (0, 0, 0, 77))
        self.assertEqual(resize_art(image, 'background').width, 1280)


if __name__ == '__main__':
    unittest.main()
