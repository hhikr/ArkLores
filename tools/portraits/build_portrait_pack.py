"""Build a base-and-patch SQLite pack. Requires standard library + Pillow 12.3.

Run with the bundled Python using -I; no other dependencies are needed.
"""

import argparse
from collections import defaultdict, deque
from concurrent.futures import ProcessPoolExecutor
from contextlib import closing
from datetime import datetime, timezone
import io
import json
from pathlib import Path
import sqlite3
import sys

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fetch_assets import Fetcher, fetch_cg_metadata, load_catalog, png_path, readonly, sprite_rows, write_index
from story_art import add_art

SCHEMA = """
CREATE TABLE portrait_bases (
  base_id TEXT PRIMARY KEY,           -- '<group_id>$<body>'，如 'avg_4137_udflow_1$1'
  width   INTEGER NOT NULL,           -- 底图像素
  height  INTEGER NOT NULL,
  sprite  TEXT NOT NULL,              -- 底图本身是哪张差分（这套里句数最多的）
  webp    BLOB NOT NULL
);
CREATE TABLE portrait_images (
  sprite  TEXT PRIMARY KEY,           -- 规范写法
  base_id TEXT,                       -- NULL = 整张存在 webp 里
  x INTEGER, y INTEGER,               -- 补丁在底图上的左上角（像素）；与底图相同时 x/y/webp 都为 NULL
  width INTEGER NOT NULL, height INTEGER NOT NULL,   -- 补丁或整张图的像素
  blank   INTEGER NOT NULL,           -- 1 = 整张透明（如 char_empty#1$1），什么都不画
  webp    BLOB
);
CREATE TABLE art_images (category TEXT NOT NULL, image_id TEXT NOT NULL, width INTEGER NOT NULL, height INTEGER NOT NULL, solid INTEGER NOT NULL, webp BLOB NOT NULL, PRIMARY KEY (category, image_id));
CREATE TABLE art_titles (image_id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL, group_key TEXT NOT NULL);
CREATE TABLE pack_manifest (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE pack_groups (
  base_id   TEXT PRIMARY KEY,         -- 一套图（立绘 + 服装），同 portrait_bases.base_id
  signature TEXT NOT NULL             -- 这套图的输入（group_signature）；没变就从上一个包原样拷过来
);
"""


# The two packs a user can choose between (developer 2026-11-12). The HD pack
# keeps the sources' size (no source is taller than 4096) and encodes at a
# higher quality: ArknightsAssets2's backgrounds and CGs are already at their
# size in the standard pack, so for them HD only means fewer compression marks.
VARIANTS = {
    'standard': {'height': 800, 'quality': 80, 'patch_quality': 85, 'file': 'arklores_story_art_zh.db'},
    'hd': {'height': 4096, 'quality': 92, 'patch_quality': 92, 'file': 'arklores_story_art_hd_zh.db'},
}


def base_of(members):
    """The base sprite of a set: the one with the most lines, ties by name."""
    return min(members, key=lambda row: (-row[3], row[0]))[0]


def group_signature(cache, members, sources, height, fetcher=None, variant='standard'):
    """Everything a set's rows depend on: its sprites, their source images
    (object key and git blob SHA or file size), which one is the base, the
    height and the variant's qualities. Equal signature, equal rows. (The
    standard pack's signatures have no variant: they stay those of the packs
    built before there were two.)"""
    def token(sprite):
        meta = sources.get(sprite, {})
        if meta.get('sha'):
            return meta['sha']
        if fetcher:
            return meta.get('size')
        return png_path(cache, sprite).stat().st_size

    return json.dumps({
        **({} if variant == 'standard' else {'variant': variant}),
        'height': height,
        'base': base_of(members),
        'members': sorted(
            [row[0], sources.get(row[0], {}).get('object_key'), token(row[0])]
            for row in members),
    }, sort_keys=True, ensure_ascii=False)


def load_group(cache, rows, height):
    images = {}
    bounds = []
    for sprite, *_ in rows:
        with Image.open(png_path(cache, sprite)) as image:
            images[sprite] = image.convert('RGBA')
        box = images[sprite].getchannel('A').getbbox()
        if box:
            bounds.append(box)
    if not bounds:
        return images, set(images)
    box = (min(b[0] for b in bounds), min(b[1] for b in bounds), max(b[2] for b in bounds), max(b[3] for b in bounds))
    blank = {s for s, image in images.items() if image.getchannel('A').getbbox() is None}
    width, old_height = box[2] - box[0], box[3] - box[1]
    size = (max(1, int(width * height / old_height + 0.5)), height) if old_height > height else (width, old_height)
    for sprite, image in images.items():
        cropped = image.crop(box)
        images[sprite] = cropped.resize(size, Image.Resampling.LANCZOS) if cropped.size != size else cropped
    return images, blank


def encode(image, quality):
    output = io.BytesIO()
    image.save(output, 'WEBP', quality=quality, method=6)
    return output.getvalue()


def difference_box(image, base):
    channels = ImageChops.difference(image, base).split()
    mask = channels[0].point(lambda v: 255 if v > 6 else 0)
    for channel in channels[1:]:
        mask = ImageChops.lighter(mask, channel.point(lambda v: 255 if v > 6 else 0))
    box = mask.getbbox()
    if box is None:
        return None
    return (max(0, box[0] - 4), max(0, box[1] - 4), min(base.width, box[2] + 4), min(base.height, box[3] + 4))


def prepare_group(cache, key, members, height, quality=80, patch_quality=85):
    group, body = key
    images, blank = load_group(cache, members, height)
    base_sprite = base_of(members)
    base = images[base_sprite]
    base_id = f'{group}${body}'
    base_row = None
    if len(blank) < len(members):
        base_row = (base_id, base.width, base.height, base_sprite, encode(base, quality))
    image_rows = []
    for sprite, *_ in members:
        image = images[sprite]
        data, x, y, link = None, None, None, base_id
        width, h = image.size
        if sprite in blank:
            kind, link, width, h = 'blank', None, 0, 0
        else:
            box = difference_box(image, base)
            if box is None:
                kind = 'same'
            elif (box[2] - box[0]) * (box[3] - box[1]) <= base.width * base.height * 0.5:
                kind = 'patches'
                x, y = box[:2]
                patch = image.crop(box)
                width, h = patch.size
                data = encode(patch, patch_quality)
            else:
                kind, link = 'full', None
                data = encode(image, quality)
        image_rows.append((kind, (sprite, link, x, y, width, h, int(kind == 'blank'), data)))
    return base_row, image_rows


def reused_group(previous, base_id, members):
    """The rows of a set copied from the previous pack, in prepare_group's shape."""
    base_row = previous.execute('SELECT * FROM portrait_bases WHERE base_id=?', (base_id,)).fetchone()
    image_rows = []
    for sprite, *_ in members:
        row = previous.execute('SELECT * FROM portrait_images WHERE sprite=?', (sprite,)).fetchone()
        kind = 'blank' if row[6] else 'full' if row[1] is None else 'same' if row[7] is None else 'patches'
        image_rows.append((kind, row))
    return base_row, image_rows


def prepared_groups(cache, grouped, height, reuse, fetcher=None, workers=4, qualities=(80, 85)):
    # Bound decoded-image memory and consume results in deterministic group order.
    # [reuse] gives a function that reads a set's rows from the previous pack
    # (called only when its turn comes), or None to encode the set. A [fetcher]
    # downloads a set's images just before it is encoded and drops them after.
    items = iter(sorted(grouped.items()))
    pending = deque()
    with ProcessPoolExecutor(max_workers=workers) as pool:
        def submit_next():
            while (item := next(items, None)) is not None:
                key, members = item
                ready = reuse(key, members)
                if ready is not None:
                    pending.append((key, ready, True, None))
                    continue
                paths = None
                if fetcher:
                    paths = [png_path(cache, row[0]) for row in members]
                    fetcher.need([(path, fetcher.sprites[row[0]]) for path, row in zip(paths, members)])
                pending.append((key, pool.submit(prepare_group, cache, key, members, height, *qualities), False, paths))
                return

        for _ in range(workers):
            submit_next()
        while pending:
            key, result, reused, paths = pending.popleft()
            prepared = result() if reused else result.result()
            if paths:
                fetcher.drop(paths)
            yield key, prepared, reused
            submit_next()


def build(kb, cache, out, groups=None, height=None, previous=None, art_cache=None, catalog=None, gamedata=None, on_demand=False, workers=4, variant='standard'):
    """Writes the pack to [out]. Sets whose signature is the same as in
    [previous] (default: the pack already at [out]) are copied, not encoded
    again; [out] is replaced only when the new pack is complete. [on_demand]
    keeps no originals (a server's small disk): the index comes from
    ArknightsAssets2's git tree alone and only the images of sets that are
    encoded are downloaded, then deleted. [variant] picks the size and
    qualities ([VARIANTS]); [height] overrides its height (tests)."""
    spec = VARIANTS[variant]
    if height is None:
        height = spec['height']
    qualities = (spec['quality'], spec['patch_quality'])
    fetcher = None
    if on_demand:
        cat = load_catalog(catalog)
        version = write_index(kb, cache, art_cache, cat)
        fetcher = Fetcher(json.loads((Path(cache) / 'index.json').read_text(encoding='utf-8'))['sprites'], version)
    if height <= 0:
        raise ValueError('height must be positive')
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    previous = Path(previous) if previous else out
    part = out.with_name(out.name + '.part')
    part.unlink(missing_ok=True)
    rows = sprite_rows(kb, groups)
    grouped = defaultdict(list)
    missing = []
    for row in rows:
        if row[0] in fetcher.sprites if fetcher else png_path(cache, row[0]).is_file():
            grouped[(row[1], row[2])].append(row)
        else:
            missing.append(row[0])
    index = json.loads((Path(cache) / 'index.json').read_text(encoding='utf-8'))
    with closing(readonly(kb)) as source:
        commit = source.execute("SELECT value FROM gamedata_manifest WHERE key='source_arknights_commit'").fetchone()[0]
    stats = {'groups': len(grouped), 'reused_groups': 0, 'bases': 0, 'base_bytes': 0, 'patches': 0, 'patch_bytes': 0, 'full': 0, 'full_bytes': 0, 'same': 0, 'blank': 0, 'missing': len(missing)}
    largest = []
    signatures = {key: group_signature(cache, members, index['sprites'], height, fetcher, variant) for key, members in grouped.items()}
    old = None
    if previous.is_file():
        old = readonly(previous)
        has_groups = old.execute("SELECT 1 FROM sqlite_master WHERE name='pack_groups'").fetchone()
        old_signatures = dict(old.execute('SELECT base_id, signature FROM pack_groups')) if has_groups else {}
    else:
        old_signatures = {}

    def reuse(key, members):
        base_id = f'{key[0]}${key[1]}'
        if old_signatures.get(base_id) != signatures[key]:
            return None
        return lambda: reused_group(old, base_id, members)

    db = sqlite3.connect(part)
    try:
        db.executescript(SCHEMA)
        for number, (key, (base_row, image_rows), reused) in enumerate(prepared_groups(cache, grouped, height, reuse, fetcher, workers, qualities), 1):
            db.execute('INSERT INTO pack_groups VALUES (?, ?)', (f'{key[0]}${key[1]}', signatures[key]))
            stats['reused_groups'] += reused
            if base_row:
                db.execute('INSERT INTO portrait_bases VALUES (?, ?, ?, ?, ?)', base_row)
                stats['bases'] += 1
                stats['base_bytes'] += len(base_row[-1])
            for kind, row in image_rows:
                sprite, *_, data = row
                db.execute('INSERT INTO portrait_images VALUES (?, ?, ?, ?, ?, ?, ?, ?)', row)
                stats[kind] += 1
                if data:
                    stats['patch_bytes' if kind == 'patches' else 'full_bytes'] += len(data)
                largest.append({'sprite': sprite, 'type': kind, 'bytes': len(data) if data else 0})
            db.commit()
            if number % 50 == 0 or number == len(grouped):
                print(f'groups={number}/{len(grouped)}', flush=True)
        art_stats = {}
        if art_cache and (Path(art_cache) / 'index.json').is_file():
            meta_source = gamedata if isinstance(gamedata, dict) else fetch_cg_metadata(Path(art_cache) / 'gamedata_meta', commit=commit, gamedata_dir=gamedata)
            art_stats = add_art(db, old, old_signatures, kb, art_cache, meta_source, encode, fetcher, workers, quality=spec['quality'], variant=variant)
        stats.update(art_stats)
        manifest = {'pack_version': 2, 'variant': variant, 'source': 'arknights_assets2', 'source_artwork_version': index['artwork_version'], 'kb_commit': commit, 'sprite_count': len(rows) - len(missing), 'missing_count': len(missing), 'max_height': height, 'built_at': datetime.now(timezone.utc).isoformat()}
        manifest.update(art_stats)
        db.executemany('INSERT INTO pack_manifest VALUES (?, ?)', [(k, str(v)) for k, v in manifest.items()])
        db.commit()
        db.execute('VACUUM')
    finally:
        db.close()
        if old is not None:
            old.close()
    part.replace(out)
    stats['file_bytes'] = out.stat().st_size
    stats['largest_images'] = sorted(largest, key=lambda row: (-row['bytes'], row['sprite']))[:10]
    stats['missing_sprites'] = missing
    Path(str(out) + '.report.json').write_text(json.dumps(stats, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(stats, ensure_ascii=False, indent=2), flush=True)
    return stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('kb', 'cache'):
        parser.add_argument('--' + name, required=True)
    parser.add_argument('--variant', choices=sorted(VARIANTS), default='standard',
                        help='standard: portraits 800 high, WebP 80; hd: sources size, WebP 92')
    parser.add_argument('--out', help="default: build/story_art/<the variant's file>")
    parser.add_argument('--art-cache', default='build/story_art_src')
    parser.add_argument('--catalog', help='pre-fetched ArknightsAssets2 catalog JSON (optional)')
    parser.add_argument('--gamedata', help='ArknightsGameData directory or excel folder for CG titles (fetched if omitted)')
    parser.add_argument('--groups')
    parser.add_argument('--height', type=int, help="default: the variant's")
    parser.add_argument('--previous', help='pack to copy unchanged sets from (default: the one at --out)')
    parser.add_argument('--on-demand', action='store_true', help='keep no originals: download what is encoded, then delete it')
    parser.add_argument('--workers', type=int, default=4)
    args = parser.parse_args()
    if args.height is not None and args.height <= 0:
        parser.error('--height must be positive')
    if args.out is None:
        args.out = 'build/story_art/' + VARIANTS[args.variant]['file']
    build(**vars(args))


if __name__ == '__main__':
    main()
