"""Fetch story portraits and art from ArknightsAssets/ArknightsAssets2 (cn branch)
and CG title metadata from Kengxxiao/ArknightsGameData.

Provides both local-cache fetchers (fetch, fetch_art) and on-demand indexing and
downloading (write_index, Fetcher) for small-disk server builds.
Requires Python 3.12 standard library and git only.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
from contextlib import closing
import http.client
import json
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

ASSETS_REPO = 'https://github.com/ArknightsAssets/ArknightsAssets2.git'
ASSETS_BRANCH = 'cn'
ASSETS_RAW_BASE = 'https://raw.githubusercontent.com/ArknightsAssets/ArknightsAssets2'
GAMEDATA_RAW_BASE = 'https://raw.githubusercontent.com/Kengxxiao/ArknightsGameData'
AVG_PREFIX = 'assets/dyn/avg/'
CG_META_FILES = ('stage_table.json', 'story_review_meta_table.json')
USER_AGENT = 'ArkLores portrait pack builder (https://github.com/hhikr/ArkLores)'

_FOLDER_NUM_RE = re.compile(r'^(.+_)(\d+)$')


def readonly(path):
    return sqlite3.connect(Path(path).resolve().as_uri() + '?mode=ro', uri=True)


def asset_url(key, commit):
    return f'{ASSETS_RAW_BASE}/{commit}/' + urllib.parse.quote(key, safe='/')


def png_path(cache, sprite):
    return Path(cache) / 'png' / (urllib.parse.quote(sprite, safe='') + '.png')


def art_key(category, name):
    return category + ':' + name


def art_path(cache, category, name):
    return png_path(Path(cache) / category, name)


def sprite_rows(kb, groups=None, limit=None):
    with closing(readonly(kb)) as db:
        query = 'SELECT sprite, group_id, body, lines FROM portrait_sprites'
        args = []
        if groups:
            args = groups.split(',')
            query += ' WHERE group_id IN (' + ','.join('?' for _ in args) + ')'
        query += ' ORDER BY sprite'
        if limit is not None:
            query += ' LIMIT ?'
            args.append(limit)
        return db.execute(query, args).fetchall()


def assets_head(repo=ASSETS_REPO, branch=ASSETS_BRANCH):
    output = subprocess.run(
        ['git', 'ls-remote', repo, f'refs/heads/{branch}'],
        capture_output=True, text=True, timeout=120, check=True,
    ).stdout.strip()
    if not output:
        raise RuntimeError(f'No ref refs/heads/{branch} in {repo}')
    return output.split()[0]


def parse_character_keys(rel_path):
    """Return canonical sprite names (<group>#<face>$<body>) for a file under
    assets/dyn/avg/characters/. Handles direct names, double .png extensions,
    legacy numbered folders (char_002_amiya_1/char_002_amiya_5.png), and
    folder-prefixed face files (avg_4155_talr_1/10$2.png.png)."""
    if not rel_path.lower().endswith('.png'):
        return []
    parts = rel_path.split('/')
    stem = parts[-1]
    while stem.lower().endswith('.png'):
        stem = stem[:-4]
    s = ''.join(stem.split()).lower()
    if not s:
        return []
    keys = []
    if '#' in s:
        canonical = s if '$' in s else f'{s}$1'
        keys.append(canonical)
        if len(parts) == 2:
            folder = parts[0].lower()
            if s.startswith(folder + '_1#'):
                rest = s[len(folder) + 3:]
                alt = f'{folder}#{rest}' if '$' in rest else f'{folder}#{rest}$1'
                if alt not in keys:
                    keys.append(alt)
    elif '$' in s:
        base, body = s.split('$', 1)
        if len(parts) == 2 and base.isdigit():
            keys.append(f'{parts[0].lower()}#{base}${body}')
        else:
            keys.append(f'{base}#1${body}')
    else:
        keys.append(f'{s}#1$1')
        if len(parts) == 2:
            folder = parts[0].lower()
            if s.startswith(folder + '_'):
                rest = s[len(folder) + 1:]
                if rest.isdigit():
                    keys.append(f'{folder}#{rest}$1')
            m = _FOLDER_NUM_RE.match(folder)
            if m and s.startswith(m.group(1)):
                rest = s[len(m.group(1)):]
                if rest.isdigit():
                    alt = f'{folder}#{rest}$1'
                    if alt not in keys:
                        keys.append(alt)
            if s.isdigit():
                alt = f'{folder}#{s}$1'
                if alt not in keys:
                    keys.append(alt)
    return keys


def parse_ls_tree(ls_tree_output, commit, repo=ASSETS_REPO, branch=ASSETS_BRANCH):
    """Build an asset catalog dict from `git ls-tree -r HEAD assets/dyn/avg`."""
    characters = {}
    art = {'background': {}, 'illustration': {}, 'item': {}}
    folder_to_cat = {'backgrounds': 'background', 'images': 'illustration', 'items': 'item'}

    for line in sorted(ls_tree_output.splitlines()):
        if '\t' not in line:
            continue
        meta, path = line.split('\t', 1)
        meta_parts = meta.split()
        if len(meta_parts) < 3 or meta_parts[1] != 'blob':
            continue
        sha = meta_parts[2]
        if not path.startswith(AVG_PREFIX) or not path.lower().endswith('.png'):
            continue
        rel = path[len(AVG_PREFIX):]
        if '/' not in rel:
            continue
        top, sub = rel.split('/', 1)
        entry = {'object_key': path, 'sha': sha}
        if top == 'characters':
            for key in parse_character_keys(sub):
                characters.setdefault(key, entry)
        elif top in folder_to_cat:
            cat = folder_to_cat[top]
            stem = sub.split('/')[-1]
            while stem.lower().endswith('.png'):
                stem = stem[:-4]
            name = ''.join(stem.split()).lower()
            if name:
                art[cat].setdefault(name, {'asset_id': stem, 'category': cat, 'object_key': path, 'sha': sha})
    return {
        'source': 'arknights_assets2',
        'repo': repo,
        'branch': branch,
        'commit': commit,
        'characters': characters,
        'art': art,
    }


def fetch_catalog(dest=None, repo=ASSETS_REPO, branch=ASSETS_BRANCH):
    """Index assets/dyn/avg via a treeless shallow clone (no image blobs downloaded)."""
    with tempfile.TemporaryDirectory() as tmp:
        clone_dir = Path(tmp) / 'assets'
        subprocess.run(
            ['git', 'clone', '--depth=1', '--filter=tree:0', '--no-checkout', '--branch', branch, repo, str(clone_dir)],
            check=True, capture_output=True, text=True, timeout=300,
        )
        commit = subprocess.run(
            ['git', '-C', str(clone_dir), 'rev-parse', 'HEAD'],
            check=True, capture_output=True, text=True, timeout=30,
        ).stdout.strip()
        ls_out = subprocess.run(
            ['git', '-C', str(clone_dir), 'ls-tree', '-r', 'HEAD', AVG_PREFIX.rstrip('/')],
            check=True, capture_output=True, text=True, timeout=120,
        ).stdout
    catalog = parse_ls_tree(ls_out, commit, repo, branch)
    if dest is not None:
        dest = Path(dest)
        dest.parent.mkdir(parents=True, exist_ok=True)
        part = dest.with_name(dest.name + '.part')
        part.write_text(json.dumps(catalog, ensure_ascii=False), encoding='utf-8')
        part.replace(dest)
    return catalog


def load_catalog(catalog_path=None, repo=ASSETS_REPO, branch=ASSETS_BRANCH):
    if isinstance(catalog_path, dict):
        return catalog_path
    if catalog_path is not None and Path(catalog_path).is_file():
        return json.loads(Path(catalog_path).read_text(encoding='utf-8'))
    return fetch_catalog(catalog_path, repo, branch)


def resolve_gamedata_excel(gamedata_dir):
    """Return directory containing stage_table.json if present, else None."""
    if not gamedata_dir:
        return None
    root = Path(gamedata_dir)
    for candidate in (root, root / 'zh_CN' / 'gamedata' / 'excel', root / 'gamedata' / 'excel'):
        if (candidate / 'stage_table.json').is_file():
            return candidate
    return None


def fetch_cg_metadata(dest_dir, commit='master', gamedata_dir=None):
    """Ensure stage_table.json and story_review_meta_table.json are on disk."""
    existing = resolve_gamedata_excel(gamedata_dir)
    if existing is not None:
        return existing
    dest_dir = Path(dest_dir)
    dest_dir.mkdir(parents=True, exist_ok=True)
    downloader = Downloader()
    ref = commit or 'master'
    for name in CG_META_FILES:
        target = dest_dir / name
        url = f'{GAMEDATA_RAW_BASE}/{ref}/zh_CN/gamedata/excel/{name}'
        if not downloader.download(url, target):
            if ref != 'master':
                fallback_url = f'{GAMEDATA_RAW_BASE}/master/zh_CN/gamedata/excel/{name}'
                if downloader.download(fallback_url, target):
                    continue
            raise RuntimeError(f'Could not download {name} from ArknightsGameData ({ref})')
    return dest_dir


class Downloader:
    def __init__(self):
        self.lock = threading.Lock()
        self.paused_until = 0.0

    def wait(self):
        while True:
            with self.lock:
                delay = self.paused_until - time.monotonic()
            if delay <= 0:
                return
            time.sleep(delay)

    def download(self, url, dest, size=None):
        dest = Path(dest)
        part = dest.with_name(dest.name + '.part')
        dest.parent.mkdir(parents=True, exist_ok=True)
        for attempt in range(4):
            self.wait()
            try:
                offset = part.stat().st_size if part.exists() else 0
                if size is not None and offset >= size:
                    part.unlink(missing_ok=True)
                    offset = 0
                headers = {'User-Agent': USER_AGENT}
                if offset:
                    headers['Range'] = f'bytes={offset}-'
                request = urllib.request.Request(url, headers=headers)
                with urllib.request.urlopen(request, timeout=120) as response:
                    resumed = offset and getattr(response, 'status', None) == 206
                    with part.open('ab' if resumed else 'wb') as output:
                        shutil.copyfileobj(response, output)
                if size is not None and part.stat().st_size != size:
                    raise OSError(f'Wrong size: {part.stat().st_size} != {size}')
                if part.stat().st_size == 0:
                    raise OSError('Empty download')
                part.replace(dest)
                return True
            except (OSError, urllib.error.URLError, http.client.HTTPException) as error:
                if isinstance(error, urllib.error.HTTPError) and error.code in (429, 503):
                    with self.lock:
                        self.paused_until = max(self.paused_until, time.monotonic() + 60)
                print(f'Request failed ({attempt + 1}/4): {url}: {error}', flush=True)
                if attempt < 3:
                    time.sleep((5, 15, 45)[attempt])
        return False


def fetch(kb, cache, catalog=None, workers=4, limit=None, groups=None):
    cache = Path(cache)
    cache.mkdir(parents=True, exist_ok=True)
    downloader = Downloader()
    cat = load_catalog(catalog)
    version = cat['commit']
    print(f'artwork_version={version}', flush=True)
    by_name = cat['characters']
    rows = sprite_rows(kb, groups, limit)
    assets, missing = {}, []
    for sprite, *_ in rows:
        entry = by_name.get(sprite)
        if entry is None:
            missing.append(sprite)
        else:
            assets[sprite] = dict(entry)
    index_path = cache / 'index.json'
    old = json.loads(index_path.read_text(encoding='utf-8')) if index_path.exists() else {}
    completed = dict(old.get('sprites', {}))
    failed = []
    counts = {'total': len(rows), 'downloaded': 0, 'skipped': 0, 'missing': len(missing), 'failed': 0, 'downloaded_bytes': 0}
    start = time.monotonic()

    def one(sprite, metadata):
        path = png_path(cache, sprite)
        previous = completed.get(sprite)
        if path.exists() and path.stat().st_size > 0:
            if previous and previous.get('object_key') == metadata['object_key'] and previous.get('sha') == metadata.get('sha'):
                return sprite, 'skipped', 0
            if previous is None and metadata.get('size') is not None and path.stat().st_size == metadata['size']:
                return sprite, 'skipped', 0
            path.unlink()
        if previous is not None and (previous.get('object_key') != metadata['object_key'] or previous.get('sha') != metadata.get('sha')):
            path.with_name(path.name + '.part').unlink(missing_ok=True)
        ok = downloader.download(asset_url(metadata['object_key'], version), path, metadata.get('size'))
        return sprite, ('downloaded' if ok else 'failed'), (path.stat().st_size if ok else 0)

    def save():
        temp = index_path.with_suffix('.json.part')
        temp.write_text(json.dumps({'artwork_version': version, 'sprites': dict(sorted(completed.items()))}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        temp.replace(index_path)

    try:
        with ThreadPoolExecutor(max_workers=max(1, min(4, workers))) as pool:
            futures = [pool.submit(one, sprite, metadata) for sprite, metadata in assets.items()]
            for done, future in enumerate(as_completed(futures), 1):
                sprite, result, nbytes = future.result()
                counts[result] += 1
                if result == 'failed':
                    failed.append(sprite)
                    completed.pop(sprite, None)
                else:
                    completed[sprite] = assets[sprite]
                    if result == 'downloaded':
                        counts['downloaded_bytes'] += nbytes
                if done % 200 == 0 or done == len(futures):
                    elapsed = time.monotonic() - start
                    print(f'{done}/{len(assets)} bytes={counts["downloaded_bytes"]} eta_seconds={elapsed / done * (len(assets) - done):.0f}', flush=True)
                    save()
    finally:
        save()
        for filename, values in [('missing.txt', missing), ('failed.txt', failed)]:
            (cache / filename).write_text(''.join(s + '\n' for s in sorted(values)), encoding='utf-8')
    counts['elapsed_seconds'] = time.monotonic() - start
    print(json.dumps(counts, indent=2), flush=True)
    (cache / 'fetch.report.json').write_text(json.dumps(counts, indent=2) + '\n', encoding='utf-8')
    return counts


def art_requests(kb, catalog, limit=None):
    cat = load_catalog(catalog)
    with closing(readonly(kb)) as db:
        rows = db.execute("SELECT image, kind, layout, count(*) FROM story_art_events WHERE image IS NOT NULL GROUP BY image, kind, layout ORDER BY image").fetchall()
    layouts, kinds = {}, {}
    for image, kind, layout, count in rows:
        layouts.setdefault(image, {})[layout] = layouts.setdefault(image, {}).get(layout, 0) + count
        kinds.setdefault(image, set()).add(kind)
    art_map = cat['art']
    preferences = {
        'background': ('background', 'illustration', 'item'),
        'cg': ('illustration', 'background', 'item'),
        'item': ('item', 'illustration', 'background'),
    }
    requests, missing, images = {}, [], {}
    for image in sorted(layouts)[:limit]:
        options = sorted(layouts[image].items(), key=lambda x: (-x[1], x[0] or ''))
        if len(options) > 1:
            print(f'Layout conflict: {image}: {options}', flush=True)
        layout = options[0][0]
        for kind in sorted(kinds[image]):
            if kind not in preferences:
                continue
            selected = None
            for category in preferences[kind]:
                cat_assets = art_map.get(category, {})
                parts = [image] if image in cat_assets else image.split('/')
                if all(part in cat_assets for part in parts):
                    selected = (category, parts)
                    break
            if selected is None:
                missing.append(kind + ':' + image)
                continue
            category, parts = selected
            images[art_key(category, image)] = {'category': category, 'image_id': image, 'parts': parts, 'layout': layout}
            for part in parts:
                requests[art_key(category, part)] = art_map[category][part]
    return requests, missing, images


def write_index(kb, cache, art_cache, catalog):
    """Writes the index files fetch() and fetch_art() would, from the asset
    catalog alone, for a build that keeps no originals."""
    cache, art_cache = Path(cache), Path(art_cache)
    cache.mkdir(parents=True, exist_ok=True)
    art_cache.mkdir(parents=True, exist_ok=True)
    cat = load_catalog(catalog)
    version = cat['commit']
    by_name = cat['characters']
    sprites = {}
    for sprite, *_ in sprite_rows(kb):
        if sprite in by_name:
            sprites[sprite] = dict(by_name[sprite])
    (cache / 'index.json').write_text(json.dumps({'artwork_version': version, 'sprites': sprites}, ensure_ascii=False), encoding='utf-8')
    assets, missing, images = art_requests(kb, cat)
    (art_cache / 'index.json').write_text(json.dumps({'artwork_version': version, 'assets': assets, 'images': images}, ensure_ascii=False), encoding='utf-8')
    (art_cache / 'missing.txt').write_text(''.join(s + '\n' for s in sorted(missing)), encoding='utf-8')
    return version


class Fetcher:
    """Downloads source images as they are needed and deletes them afterwards."""

    def __init__(self, sprites, commit):
        self.sprites = sprites
        self.commit = commit
        self.downloader = Downloader()

    def need(self, items):
        """[items]: (path, metadata with object_key and optional size) pairs."""
        with ThreadPoolExecutor(max_workers=4) as pool:
            done = pool.map(
                lambda item: self.downloader.download(asset_url(item[1]['object_key'], self.commit), item[0], item[1].get('size')),
                items,
            )
            if not all(list(done)):
                raise RuntimeError('Could not download every image of a set')

    def drop(self, paths):
        for path in paths:
            path.unlink(missing_ok=True)


def fetch_art(kb, cache, catalog=None, workers=4, limit=None):
    cache = Path(cache)
    cache.mkdir(parents=True, exist_ok=True)
    cat = load_catalog(catalog)
    version = cat['commit']
    assets, missing, images = art_requests(kb, cat, limit)
    index_path = cache / 'index.json'
    old = json.loads(index_path.read_text(encoding='utf-8')) if index_path.exists() else {}
    old_assets = old.get('assets', {})
    completed = {k: v for k, v in old_assets.items() if ':' in k}
    downloader = Downloader()
    counts = dict(total=len(assets), downloaded=0, skipped=0, failed=0, missing=len(missing), downloaded_bytes=0)
    failed = []
    start = time.monotonic()

    def one(item):
        key, metadata = item
        category, name = key.split(':', 1)
        path = art_path(cache, category, name)
        previous = completed.get(key)
        if path.exists() and path.stat().st_size > 0 and previous and previous.get('object_key') == metadata['object_key'] and previous.get('sha') == metadata.get('sha'):
            return key, 'skipped', 0
        if previous and (previous.get('object_key') != metadata['object_key'] or previous.get('sha') != metadata.get('sha')):
            path.with_name(path.name + '.part').unlink(missing_ok=True)
        ok = downloader.download(asset_url(metadata['object_key'], version), path, metadata.get('size'))
        return key, ('downloaded' if ok else 'failed'), (path.stat().st_size if ok else 0)

    def save():
        temp = index_path.with_suffix('.json.part')
        temp.write_text(json.dumps({'artwork_version': version, 'assets': dict(sorted(completed.items())), 'images': images}, ensure_ascii=False, indent=2), encoding='utf-8')
        temp.replace(index_path)

    try:
        with ThreadPoolExecutor(max_workers=max(1, min(4, workers))) as pool:
            futures = [pool.submit(one, item) for item in assets.items()]
            for done, future in enumerate(as_completed(futures), 1):
                key, result, nbytes = future.result()
                counts[result] += 1
                if result == 'failed':
                    failed.append(key)
                    completed.pop(key, None)
                else:
                    completed[key] = assets[key]
                    if result == 'downloaded':
                        counts['downloaded_bytes'] += nbytes
                if done % 100 == 0 or done == len(futures):
                    print(f'art={done}/{len(assets)} bytes={counts["downloaded_bytes"]}', flush=True)
                    save()
    finally:
        save()
        for filename, values in [('missing.txt', missing), ('failed.txt', failed)]:
            (cache / filename).write_text(''.join(s + '\n' for s in sorted(values)), encoding='utf-8')
    counts['elapsed_seconds'] = time.monotonic() - start
    (cache / 'fetch.report.json').write_text(json.dumps(counts, indent=2), encoding='utf-8')
    print(json.dumps(counts, indent=2), flush=True)
    return counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--kb', required=True)
    parser.add_argument('--cache', required=True)
    parser.add_argument('--catalog', help='pre-fetched asset catalog JSON (fetched from ArknightsAssets2 if absent)')
    parser.add_argument('--workers', type=int, default=4)
    parser.add_argument('--limit', type=int)
    parser.add_argument('--groups')
    parser.add_argument('--art-cache', default='build/story_art_src')
    parser.add_argument('--no-art', action='store_true', help='skip story backgrounds/CGs/items')
    args = parser.parse_args()
    if args.limit is not None and args.limit < 0:
        parser.error('--limit must be nonnegative')
    cat = load_catalog(args.catalog)
    fetch(args.kb, args.cache, cat, args.workers, args.limit, args.groups)
    if not args.no_art:
        fetch_art(args.kb, args.art_cache, cat, args.workers, args.limit)


if __name__ == '__main__':
    main()
