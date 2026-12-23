"""Story archive covers for the Arknights knowledge base."""
from contextlib import closing
from io import BytesIO
import json
import os
from pathlib import Path
import sqlite3
import urllib.request


def title_for(key, name, kind):
    if kind != 'main':
        return '文件:情报处理室 ' + name.replace('理想城：长夏狂欢季', '理想城长夏狂欢季') + '.png'
    if not key.startswith('main_') or not key[5:].isdigit():
        return None
    n = int(key[5:])
    if n == 0:
        return '文件:章节名称 序章.png'
    if n > 99:
        return None
    digits = '零一二三四五六七八九'
    tens, units = divmod(n, 10)
    ordinal = (digits[tens] if tens > 1 else '') + ('十' if tens else '')
    return '文件:章节名称 第' + ordinal + (digits[units] if units else '') + '章.png'


def fetch_cover(title, query):
    from PIL import Image
    pages = query(dict(action='query', prop='imageinfo', titles=title, iiprop='url'))['query']['pages']
    if len(pages) != 1 or pages[0]['title'] != title or pages[0].get('missing'):
        return None
    url = pages[0]['imageinfo'][0]['url']
    if not url.startswith('https://media.prts.wiki/'):
        return None
    req = urllib.request.Request(url, headers={'User-Agent': 'ArkLores archive covers'})
    with urllib.request.urlopen(req, timeout=20) as response:
        raw = response.read(8 << 20)
    with Image.open(BytesIO(raw)) as picture:
        if picture.width * picture.height > 16000000:
            return None
        picture.thumbnail((240, 240), Image.Resampling.LANCZOS)
        buf = BytesIO()
        picture.save(buf, 'WEBP', quality=88)
        return buf.getvalue()


def sync(path, seed, query):
    """Store exact matches only. Failed downloads stay eligible on the next run."""
    seed = Path(seed)
    manifest = seed / 'sources.json'
    sources = json.loads(manifest.read_text(encoding='utf8')) if manifest.exists() else {}
    added = pending = 0
    with closing(sqlite3.connect(path)) as db, db:
        db.execute('CREATE TABLE IF NOT EXISTS story_covers (collection_id TEXT PRIMARY KEY, name TEXT NOT NULL, source TEXT NOT NULL, webp BLOB NOT NULL)')
        rows = db.execute("""SELECT c.id,c.name,c.kind FROM collections c
            LEFT JOIN story_covers p ON p.collection_id=c.id AND p.name=c.name
            WHERE c.kind IN ('main','sidestory','branchline','ministory')
            AND p.collection_id IS NULL ORDER BY c.id""").fetchall()
        catalog = db.execute("SELECT 1 FROM sqlite_master WHERE name='story_catalog'").fetchone()
        for cid, name, kind in rows:
            key = cid if kind == 'main' else name
            source = title_for(cid, name, kind)
            data = None
            try:
                # systemd may use a non-UTF-8 filesystem locale.
                filename = key + '.webp'
                if os.name == 'posix':
                    filename = os.fsdecode(filename.encode('utf-8'))
                if key in sources and (seed / filename).is_file():
                    source = '文件:' + sources[key].replace('_', ' ')
                    data = (seed / filename).read_bytes()
                elif catalog and not db.execute('SELECT 1 FROM story_catalog WHERE collection_id=? LIMIT 1', (cid,)).fetchone():
                    continue
                elif source and '|' not in source and not name.endswith('不可用'):
                    data = fetch_cover(source, query)
            except Exception as error:
                print('cover unavailable:', cid, type(error).__name__, flush=True)
            if not data or data[:4] != b'RIFF' or data[8:12] != b'WEBP':
                pending += 1
                continue
            db.execute('INSERT OR REPLACE INTO story_covers VALUES (?,?,?,?)', (cid, name, source, data))
            added += 1
        total = db.execute('SELECT count(*) FROM story_covers').fetchone()[0]
    return dict(added=added, pending=pending, total=total)
