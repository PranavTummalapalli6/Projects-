"""Fetch the openly licensed photos listed in Evaluation/public/titles.json from Wikimedia
Commons for local testing. Images are git-ignored; sources.json records author and licence."""
import json, re, time, urllib.parse, urllib.request
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent / "Evaluation/public"
UA = {"User-Agent": "WearstillEval/0.1 (local research script)"}
def get(url):
    for i in range(6):
        try: return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
        except Exception as e: err = e; time.sleep(8 * (i + 1))
    raise err
strip = lambda s: re.sub(r"<[^>]+>", "", s or "").strip()[:120]
(ROOT / "images").mkdir(exist_ok=True)
names = {t: f"{tag}_{i:02d}.jpg" for tag, ts in json.loads((ROOT / "titles.json").read_text()).items() for i, t in enumerate(ts)}
src = ROOT / "sources.json"; have = json.loads(src.read_text()) if src.exists() else {}
todo = [t for t, n in names.items() if not (ROOT / "images" / n).exists() or n not in have]
for k in range(0, len(todo), 20):
    q = {"action": "query", "format": "json", "titles": "|".join(todo[k:k + 20]), "prop": "imageinfo",
         "iiprop": "url|extmetadata", "iiurlwidth": 1280, "iiextmetadatafilter": "LicenseShortName|Artist"}
    for p in json.loads(get("https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode(q)))["query"]["pages"].values():
        if "imageinfo" not in p: print("missing", p["title"]); continue
        ii = p["imageinfo"][0]; m = ii["extmetadata"]; name = names[p["title"]]
        (ROOT / "images" / name).write_bytes(get(ii.get("thumburl") or ii["url"])); time.sleep(1.2)
        have[name] = {"title": p["title"], "licence": m.get("LicenseShortName", {}).get("value"), "author": strip(m.get("Artist", {}).get("value")), "page": ii["descriptionurl"]}
        src.write_text(json.dumps(have, indent=1, ensure_ascii=False, sort_keys=True))
print("photos:", len(have))
