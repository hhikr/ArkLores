from pathlib import Path
from contextlib import closing
import sqlite3, tempfile, shutil, sys, unittest
from unittest.mock import patch
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_sqlite_patch import build_patch
from test_sqlite_patch import _apply_patch
import story_covers


class Covers(unittest.TestCase):
    def test_cover_backfill_and_retry_patch(self):
        with tempfile.TemporaryDirectory() as tmp:
            base, new, delta = [Path(tmp) / n for n in ('base.db','new.db','patch.gz')]
            with closing(sqlite3.connect(base)) as db, db:
                db.execute('CREATE TABLE collections(id TEXT PRIMARY KEY, kind TEXT, name TEXT)')
                db.executemany('INSERT INTO collections VALUES (?,?,?)', [
                    ('main_7','main','苦难摇篮'), ('side','sidestory','新故事')])
            shutil.copyfile(base,new)
            seed = Path(__file__).resolve().parents[2] / 'assets/story_covers'
            for i in range(2):
                with patch.object(story_covers, 'fetch_cover', return_value=(seed/'孤星.webp').read_bytes() if i else None) as fetch:
                    result = story_covers.sync(new, seed, None)
                    fetch.assert_called_once_with('文件:情报处理室 新故事.png', None)
                self.assertEqual(result, dict(added=1, pending=1-i, total=1+i))
                build_patch(base,new,delta,from_sha='a'*64,to_sha='b'*64,kind='gamedata')
                _apply_patch(base,delta)
                with closing(sqlite3.connect(base)) as db:
                    self.assertEqual(db.execute('SELECT count(*) FROM story_covers').fetchone()[0],i+1)
            self.assertEqual(story_covers.sync(new,seed,None)['added'],0)
            self.assertEqual(story_covers.title_for('main_18','','main'),'文件:章节名称 第十八章.png')


if __name__ == '__main__':
    unittest.main()
