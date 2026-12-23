"""Refresh bundled story archive thumbnails from PRTS with Python 3 and FFmpeg."""
import json
from pathlib import Path
import subprocess
from urllib.parse import urlencode
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "story_covers"
DIGITS = "零一二三四五六七八九"


def chapter_name(number):
    if number == 0:
        return "序章"
    tens, units = divmod(number, 10)
    ordinal = (DIGITS[tens] if tens > 1 else "") + ("十" if tens else "")
    return "第" + ordinal + (DIGITS[units] if units else "") + "章"


CHAPTERS = {chapter_name(i): f"main_{i}" for i in range(100)}


def fetch(url):
    with urlopen(Request(url, headers={"User-Agent": "ArkLores/1.1 (story archive thumbnails)"}), timeout=25) as response:
        return response.read()


def save(key, name, url, sources):
    if key in sources or any(c in key for c in '/\\:*?"<>|'):
        raise ValueError(key)
    if not url.startswith("https://media.prts.wiki/"):
        raise ValueError(url)
    sources[key] = name
    data = fetch(url)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", "pipe:0",
                    "-vf", "scale=240:240:force_original_aspect_ratio=decrease",
                    "-frames:v", "1", "-c:v", "libwebp", "-quality", "88",
                    str(OUT / (key + ".webp"))], input=data, check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sources = {}
    # The collaboration archive images have a disabled overlay. The test
    # operation has no archive artwork. Use their official launch banners.
    banners = {f"活动预告 {n} 01.jpg": n for n in
               ("好久不见", "泡影苍霆", "泰拉饭", "落叶逐火")}
    banners["活动预告 四周年庆典 29.jpg"] = "尖灭测试作战"
    params = dict(action="query", format="json", prop="imageinfo", iiprop="url",
                  titles="|".join("文件:" + name for name in banners))
    pages = json.loads(fetch("https://prts.wiki/api.php?" + urlencode(params)))
    for page in pages["query"]["pages"].values():
        name = page["title"].split(":", 1)[1]
        save(banners[name], name.replace(" ", "_"), page["imageinfo"][0]["url"], sources)
    for prefix in ("章节名称", "情报处理室"):
        params = dict(action="query", format="json", list="allimages", aiprefix=prefix,
                      ailimit=500, aiprop="url")
        images = json.loads(fetch("https://prts.wiki/api.php?" + urlencode(params)))
        for item in images["query"]["allimages"]:
            name = item["name"]
            if not name.startswith(prefix + "_") or not name.endswith(".png"):
                continue
            title = name[len(prefix) + 1:-4]
            if prefix == "章节名称":
                if title not in CHAPTERS:
                    continue
                key = CHAPTERS[title]
            else:
                if title == "播放按钮" or title.endswith("_不可用"):
                    continue
                key = title
                if key == "理想城长夏狂欢季":
                    key = "理想城：长夏狂欢季"
            save(key, name, item["url"], sources)
    (OUT / "sources.json").write_text(json.dumps(sources, ensure_ascii=False, indent=2,
                                               sort_keys=True) + "\n", encoding="utf-8")
    print(f"{len(sources)} covers")


if __name__ == "__main__":
    main()
