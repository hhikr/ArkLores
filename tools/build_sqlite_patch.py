"""Builds a row-level incremental SQLite patch (.patch.db.gz) between two SQLite
databases (knowledge bases or story-art packs).

The patch itself is a standard gzip-compressed SQLite database containing:
- `patch_meta(key, value)`: patch_version, kind, from_sha, to_sha
- `patch_tables(table_name, mode, pk_cols, create_sql)`:
    mode in ('delta', 'replace', 'drop')
- `patch_indexes(table_name, index_name, create_sql)`:
    indexes for replaced/created tables
- `del_<table>`: primary key columns of rows removed from `<table>` (delta mode)
- `put_<table>`: full rows inserted or modified in `<table>` (delta/replace mode)

All diffing runs inside SQLite via ATTACH DATABASE so memory stays low even for
800 MB HD story-art packs. Requires Python 3.12 standard library only.
"""

import argparse
from contextlib import closing
import gzip
import hashlib
import json
from pathlib import Path
import shutil
import sqlite3
import tempfile

PATCH_VERSION = '1'
DEFAULT_SKIP_TABLES = frozenset({'pack_groups'})
DEFAULT_REPLACE_TABLES = frozenset({'gamedata_manifest', 'pack_manifest'})


def _quote(ident: str) -> str:
    return '"' + ident.replace('"', '""') + '"'


def _table_info(conn: sqlite3.Connection, schema: str) -> dict[str, dict]:
    tables: dict[str, dict] = {}
    rows = conn.execute(
        f"SELECT name, sql FROM {schema}.sqlite_master "
        "WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
    ).fetchall()
    for name, create_sql in rows:
        cols = conn.execute(f"PRAGMA {schema}.table_info({_quote(name)})").fetchall()
        # PRAGMA table_info: (cid, name, type, notnull, dflt_value, pk)
        col_names = [c[1] for c in cols]
        col_types = {c[1]: (c[2] or '') for c in cols}
        pk_cols = [c[1] for c in sorted((c for c in cols if c[5] > 0), key=lambda c: c[5])]
        indexes = conn.execute(
            f"SELECT name, sql FROM {schema}.sqlite_master "
            "WHERE type = 'index' AND tbl_name = ? AND sql IS NOT NULL ORDER BY name",
            (name,),
        ).fetchall()
        tables[name] = {
            'sql': create_sql,
            'cols': col_names,
            'types': col_types,
            'pk': pk_cols,
            'indexes': indexes,
        }
    return tables


def _tables_equal(conn: sqlite3.Connection, table: str, cols: list[str]) -> bool:
    q = _quote(table)
    old_count = conn.execute(f"SELECT COUNT(*) FROM old_db.{q}").fetchone()[0]
    new_count = conn.execute(f"SELECT COUNT(*) FROM new_db.{q}").fetchone()[0]
    if old_count != new_count:
        return False
    if old_count == 0:
        return True
    col_list = ', '.join(_quote(c) for c in cols)
    diff1 = conn.execute(
        f"SELECT 1 FROM (SELECT {col_list} FROM new_db.{q} EXCEPT SELECT {col_list} FROM old_db.{q}) LIMIT 1"
    ).fetchone()
    if diff1 is not None:
        return False
    diff2 = conn.execute(
        f"SELECT 1 FROM (SELECT {col_list} FROM old_db.{q} EXCEPT SELECT {col_list} FROM new_db.{q}) LIMIT 1"
    ).fetchone()
    return diff2 is None


def build_patch(
    old_db: str | Path,
    new_db: str | Path,
    out_gz: str | Path,
    *,
    from_sha: str,
    to_sha: str,
    kind: str,
    skip_tables: set[str] | frozenset[str] = DEFAULT_SKIP_TABLES,
    replace_tables: set[str] | frozenset[str] = DEFAULT_REPLACE_TABLES,
) -> dict:
    """Creates a gzip-compressed SQLite patch from `old_db` to `new_db`."""
    old_path = Path(old_db).resolve()
    new_path = Path(new_db).resolve()
    out_path = Path(out_gz).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    stats = {
        'delta_tables': 0,
        'replace_tables': 0,
        'drop_tables': 0,
        'deleted_rows': 0,
        'upserted_rows': 0,
    }

    with tempfile.TemporaryDirectory(prefix='arklores_patch_') as tmpdir:
        patch_db = Path(tmpdir) / 'patch.db'
        with closing(sqlite3.connect(patch_db)) as conn:
            conn.execute('PRAGMA journal_mode = OFF')
            conn.execute('PRAGMA synchronous = OFF')
            conn.execute('CREATE TABLE patch_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)')
            conn.execute(
                'CREATE TABLE patch_tables ('
                'table_name TEXT PRIMARY KEY, '
                'mode TEXT NOT NULL, '
                'pk_cols TEXT NOT NULL, '
                'create_sql TEXT NOT NULL)'
            )
            conn.execute(
                'CREATE TABLE patch_indexes ('
                'table_name TEXT NOT NULL, '
                'index_name TEXT NOT NULL, '
                'create_sql TEXT NOT NULL, '
                'PRIMARY KEY (table_name, index_name))'
            )
            conn.executemany(
                'INSERT INTO patch_meta (key, value) VALUES (?, ?)',
                [
                    ('patch_version', PATCH_VERSION),
                    ('kind', kind),
                    ('from_sha', from_sha.lower()),
                    ('to_sha', to_sha.lower()),
                ],
            )

            conn.execute('ATTACH DATABASE ? AS old_db', (str(old_path),))
            conn.execute('ATTACH DATABASE ? AS new_db', (str(new_path),))

            old_tables = _table_info(conn, 'old_db')
            new_tables = _table_info(conn, 'new_db')

            # Dropped tables
            for name in sorted(old_tables.keys() - new_tables.keys()):
                if name in skip_tables:
                    continue
                conn.execute(
                    'INSERT INTO patch_tables (table_name, mode, pk_cols, create_sql) VALUES (?, ?, ?, ?)',
                    (name, 'drop', '[]', ''),
                )
                stats['drop_tables'] += 1

            # Added / modified tables
            for name in sorted(new_tables.keys()):
                if name in skip_tables:
                    continue
                new_t = new_tables[name]
                old_t = old_tables.get(name)
                q = _quote(name)
                cols = new_t['cols']
                pk = new_t['pk']

                use_replace = (
                    old_t is None
                    or name in replace_tables
                    or not pk
                    or old_t['cols'] != cols
                    or old_t['pk'] != pk
                )

                if use_replace:
                    if old_t is not None and old_t['cols'] == cols and _tables_equal(conn, name, cols):
                        continue
                    put_name = _quote(f'put_{name}')
                    conn.execute(f'CREATE TABLE {put_name} AS SELECT * FROM new_db.{q}')
                    count = conn.execute(f'SELECT COUNT(*) FROM {put_name}').fetchone()[0]
                    conn.execute(
                        'INSERT INTO patch_tables (table_name, mode, pk_cols, create_sql) VALUES (?, ?, ?, ?)',
                        (name, 'replace', json.dumps(pk), new_t['sql']),
                    )
                    for idx_name, idx_sql in new_t['indexes']:
                        conn.execute(
                            'INSERT OR REPLACE INTO patch_indexes (table_name, index_name, create_sql) VALUES (?, ?, ?)',
                            (name, idx_name, idx_sql),
                        )
                    stats['replace_tables'] += 1
                    stats['upserted_rows'] += count
                    continue

                # Delta mode: explicit PK and matching columns
                pk_join = ' AND '.join(f'old.{_quote(c)} = new.{_quote(c)}' for c in pk)
                pk_select_old = ', '.join(f'old.{_quote(c)}' for c in pk)
                del_name = _quote(f'del_{name}')
                put_name = _quote(f'put_{name}')

                conn.execute(
                    f'CREATE TABLE {del_name} AS '
                    f'SELECT {pk_select_old} FROM old_db.{q} AS old '
                    f'LEFT JOIN new_db.{q} AS new ON {pk_join} '
                    f'WHERE new.{_quote(pk[0])} IS NULL'
                )
                del_count = conn.execute(f'SELECT COUNT(*) FROM {del_name}').fetchone()[0]

                non_pk = [c for c in cols if c not in pk]
                if non_pk:
                    changed_cond = ' OR '.join(
                        f'old.{_quote(c)} IS NOT new.{_quote(c)}' for c in non_pk
                    )
                    where_put = f'old.{_quote(pk[0])} IS NULL OR ({changed_cond})'
                else:
                    where_put = f'old.{_quote(pk[0])} IS NULL'

                conn.execute(
                    f'CREATE TABLE {put_name} AS '
                    f'SELECT new.* FROM new_db.{q} AS new '
                    f'LEFT JOIN old_db.{q} AS old ON {pk_join} '
                    f'WHERE {where_put}'
                )
                put_count = conn.execute(f'SELECT COUNT(*) FROM {put_name}').fetchone()[0]

                if del_count == 0 and put_count == 0:
                    conn.execute(f'DROP TABLE {del_name}')
                    conn.execute(f'DROP TABLE {put_name}')
                    continue

                if del_count == 0:
                    conn.execute(f'DROP TABLE {del_name}')
                if put_count == 0:
                    conn.execute(f'DROP TABLE {put_name}')

                conn.execute(
                    'INSERT INTO patch_tables (table_name, mode, pk_cols, create_sql) VALUES (?, ?, ?, ?)',
                    (name, 'delta', json.dumps(pk), new_t['sql']),
                )
                stats['delta_tables'] += 1
                stats['deleted_rows'] += del_count
                stats['upserted_rows'] += put_count

            conn.commit()
            conn.execute('DETACH DATABASE old_db')
            conn.execute('DETACH DATABASE new_db')
            conn.execute('VACUUM')

        tmp_gz = out_path.with_name(out_path.name + '.tmp')
        with open(patch_db, 'rb') as src, gzip.open(tmp_gz, 'wb', compresslevel=6) as dst:
            shutil.copyfileobj(src, dst, 1 << 20)
        tmp_gz.replace(out_path)

    digest = hashlib.sha256()
    with open(out_path, 'rb') as f:
        while chunk := f.read(1 << 20):
            digest.update(chunk)
    return {
        'path': str(out_path),
        'size': out_path.stat().st_size,
        'sha256': digest.hexdigest(),
        'from_sha': from_sha.lower(),
        'to_sha': to_sha.lower(),
        'stats': stats,
    }


def main():
    parser = argparse.ArgumentParser(description='Build an incremental SQLite patch (.patch.db.gz).')
    parser.add_argument('--old', required=True, help='Path to the previous SQLite database')
    parser.add_argument('--new', required=True, help='Path to the new SQLite database')
    parser.add_argument('--out', required=True, help='Output .patch.db.gz path')
    parser.add_argument('--from-sha', required=True, help='SHA-256 of the previous official asset')
    parser.add_argument('--to-sha', required=True, help='SHA-256 of the new official asset')
    parser.add_argument('--kind', required=True, choices=('gamedata', 'story_art'))
    args = parser.parse_args()
    result = build_patch(
        args.old,
        args.new,
        args.out,
        from_sha=args.from_sha,
        to_sha=args.to_sha,
        kind=args.kind,
    )
    print(json.dumps(result, ensure_ascii=False))


if __name__ == '__main__':
    main()
