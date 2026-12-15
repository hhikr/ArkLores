"""Unit tests for tools/build_sqlite_patch.py (delta, replace, drop, and round-trip apply)."""

from contextlib import closing
import gzip
import json
from pathlib import Path
import shutil
import sqlite3
import tempfile
import unittest

from build_sqlite_patch import build_patch


def _apply_patch(db_path: Path, patch_gz: Path) -> None:
    """Reference applier mirroring the Dart client's SQLite patch algorithm."""
    with tempfile.TemporaryDirectory() as tmp:
        patch_db = Path(tmp) / 'patch.db'
        with gzip.open(patch_gz, 'rb') as src, open(patch_db, 'wb') as dst:
            shutil.copyfileobj(src, dst)
        with closing(sqlite3.connect(db_path)) as conn:
            conn.execute('ATTACH DATABASE ? AS patch', (str(patch_db),))
            existing_patch_tables = {
                row[0]
                for row in conn.execute("SELECT name FROM patch.sqlite_master WHERE type = 'table'").fetchall()
            }
            tables = conn.execute(
                'SELECT table_name, mode, pk_cols, create_sql FROM patch.patch_tables ORDER BY table_name'
            ).fetchall()
            with conn:
                for table_name, mode, pk_json, create_sql in tables:
                    q = '"' + table_name.replace('"', '""') + '"'
                    if mode == 'drop':
                        conn.execute(f'DROP TABLE IF EXISTS main.{q}')
                    elif mode == 'replace':
                        conn.execute(f'DROP TABLE IF EXISTS main.{q}')
                        conn.execute(create_sql)
                        put_name = '"' + f'put_{table_name}'.replace('"', '""') + '"'
                        conn.execute(f'INSERT INTO main.{q} SELECT * FROM patch.{put_name}')
                        for (idx_sql,) in conn.execute(
                            'SELECT create_sql FROM patch.patch_indexes WHERE table_name = ?',
                            (table_name,),
                        ).fetchall():
                            conn.execute(idx_sql)
                    elif mode == 'delta':
                        pk_cols = json.loads(pk_json)
                        del_raw = f'del_{table_name}'
                        if del_raw in existing_patch_tables:
                            del_q = '"' + del_raw.replace('"', '""') + '"'
                            where = ' AND '.join(
                                f'main.{q}."{c}" = d."{c}"' for c in pk_cols
                            )
                            conn.execute(
                                f'DELETE FROM main.{q} WHERE EXISTS '
                                f'(SELECT 1 FROM patch.{del_q} AS d WHERE {where})'
                            )
                        put_raw = f'put_{table_name}'
                        if put_raw in existing_patch_tables:
                            put_q = '"' + put_raw.replace('"', '""') + '"'
                            conn.execute(
                                f'INSERT OR REPLACE INTO main.{q} SELECT * FROM patch.{put_q}'
                            )
            conn.execute('DETACH DATABASE patch')


class SqlitePatchTest(unittest.TestCase):
    def test_delta_replace_drop_and_blob_roundtrip(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            old_db = tmp / 'old.db'
            new_db = tmp / 'new.db'
            work_db = tmp / 'work.db'
            patch_gz = tmp / 'v1_v2.patch.db.gz'

            # Build old DB (story art style + gamedata style tables)
            with closing(sqlite3.connect(old_db)) as conn:
                conn.execute('CREATE TABLE pack_manifest (key TEXT PRIMARY KEY, value TEXT)')
                conn.execute("INSERT INTO pack_manifest VALUES ('version', '1')")
                conn.execute('CREATE TABLE portrait_images (sprite TEXT PRIMARY KEY, x INT, webp BLOB)')
                conn.executemany(
                    'INSERT INTO portrait_images VALUES (?, ?, ?)',
                    [
                        ('char_001#1$1', 10, b'unchanged-blob'),
                        ('char_002#1$1', 20, b'old-blob'),
                        ('char_003#1$1', 30, b'removed-blob'),
                    ],
                )
                conn.execute('CREATE TABLE art_images (category TEXT, image_id TEXT, webp BLOB, PRIMARY KEY (category, image_id))')
                conn.execute("INSERT INTO art_images VALUES ('cg', 'cg_01', ?)", (b'cg1',))
                conn.execute('CREATE TABLE legacy_removed (id TEXT PRIMARY KEY)')
                conn.execute("INSERT INTO legacy_removed VALUES ('old')")
                conn.execute('CREATE TABLE pack_groups (id TEXT PRIMARY KEY, sig TEXT)')
                conn.execute("INSERT INTO pack_groups VALUES ('g1', 'oldsig')")
                conn.commit()

            # Build new DB
            with closing(sqlite3.connect(new_db)) as conn:
                conn.execute('CREATE TABLE pack_manifest (key TEXT PRIMARY KEY, value TEXT)')
                conn.execute("INSERT INTO pack_manifest VALUES ('version', '2')")
                conn.execute('CREATE TABLE portrait_images (sprite TEXT PRIMARY KEY, x INT, webp BLOB)')
                conn.executemany(
                    'INSERT INTO portrait_images VALUES (?, ?, ?)',
                    [
                        ('char_001#1$1', 10, b'unchanged-blob'),
                        ('char_002#1$1', 25, b'new-blob'),
                        ('char_004#1$1', None, b'added-blob'),
                    ],
                )
                conn.execute('CREATE TABLE art_images (category TEXT, image_id TEXT, webp BLOB, PRIMARY KEY (category, image_id))')
                conn.executemany(
                    'INSERT INTO art_images VALUES (?, ?, ?)',
                    [
                        ('cg', 'cg_01', b'cg1'),
                        ('bg', 'bg_02', b'bg2'),
                    ],
                )
                conn.execute('CREATE TABLE storylines (id TEXT PRIMARY KEY, name TEXT)')
                conn.execute('CREATE INDEX idx_storylines_name ON storylines(name)')
                conn.execute("INSERT INTO storylines VALUES ('sl_1', 'Babel')")
                conn.execute('CREATE TABLE pack_groups (id TEXT PRIMARY KEY, sig TEXT)')
                conn.execute("INSERT INTO pack_groups VALUES ('g1', 'newsig')")
                conn.commit()

            result = build_patch(
                old_db,
                new_db,
                patch_gz,
                from_sha='a' * 64,
                to_sha='b' * 64,
                kind='story_art',
            )
            self.assertEqual(result['stats']['delta_tables'], 2)  # portrait_images, art_images
            self.assertEqual(result['stats']['replace_tables'], 2)  # pack_manifest, storylines
            self.assertEqual(result['stats']['drop_tables'], 1)  # legacy_removed
            self.assertEqual(result['stats']['deleted_rows'], 1)  # char_003#1$1

            # Apply patch to a copy of old_db and verify exact equality with new_db (except skipped pack_groups)
            shutil.copy2(old_db, work_db)
            _apply_patch(work_db, patch_gz)

            with closing(sqlite3.connect(work_db)) as got, closing(sqlite3.connect(new_db)) as want:
                for table in ('pack_manifest', 'portrait_images', 'art_images', 'storylines'):
                    self.assertEqual(
                        got.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall(),
                        want.execute(f'SELECT * FROM {table} ORDER BY 1').fetchall(),
                    )
                self.assertIsNone(
                    got.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='legacy_removed'").fetchone()
                )
                self.assertIsNotNone(
                    got.execute("SELECT name FROM sqlite_master WHERE type='index' AND name='idx_storylines_name'").fetchone()
                )


if __name__ == '__main__':
    unittest.main()
