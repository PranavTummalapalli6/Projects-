#!/usr/bin/env python3
"""Parse the Wikisource API output of Annie Besant's Bhagavad-Gita (4th ed.)
into one record per verse: chapter, verse, Sanskrit (Devanagari), English.
Usage: python3 -I Scripts/parse_besant_gita.py  (writes Scripts/build/gita_verses.json)"""
import json, re, html, os, sys
ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "sources", "besant_gita")
OUT = os.path.join(ROOT, "build", "gita_verses.json")
DEV_DIGITS = str.maketrans("०१२३४५६७८९", "0123456789")

def clean(t):
    t = re.sub(r"<style.*?</style>", "", t, flags=re.S)
    t = re.sub(r"<sup[^>]*>.*?</sup>", "", t, flags=re.S)   # footnote markers
    t = re.sub(r"<br\s*/?>", "\n", t)
    t = re.sub(r"</(p|div)>", "\n", t)
    t = html.unescape(re.sub(r"<[^>]+>", "", t))
    t = t.replace("​", "").replace("\xa0", " ")
    t = re.sub(r"\[\d+\]", "", t)
    return t

def norm(s):
    return re.sub(r"\s+", " ", s).strip()

verses = []
for ch in range(1, 19):
    raw = json.load(open(os.path.join(SRC, f"discourse_{ch}.json")))["parse"]["text"]
    text = clean(raw)
    # Sanskrit blocks end with ॥ N ॥ ; English blocks end with (N)
    skt = {}
    for m in re.finditer(r"([^॥]*?)॥\s*([०-९]+)\s*॥", text):
        n = int(m.group(2).translate(DEV_DIGITS))
        block = m.group(1)
        lines = [l.strip() for l in block.split("\n") if re.search(r"[ऀ-ॿ]", l)]
        skt[n] = "\n".join(lines[-2:]) if lines else None
    eng = {}
    pos = 0
    for m in re.finditer(r"\((\d{1,2})\)", text):
        n = int(m.group(1))
        seg = text[pos:m.start()]
        pos = m.end()
        # drop the Sanskrit and anything before the last ॥
        seg = seg.split("॥")[-1]
        seg = "\n".join(l for l in seg.split("\n") if not re.search(r"[ऀ-ॿ]", l))
        e = norm(seg)
        if e and n not in eng:
            eng[n] = e
    for n in sorted(eng):
        verses.append({"chapter": ch, "verse": n, "english": eng[n], "sanskrit": skt.get(n)})
os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump(verses, open(OUT, "w"), ensure_ascii=False, indent=1)
from collections import Counter
c = Counter(v["chapter"] for v in verses)
print("verses:", len(verses), dict(c))
print("missing sanskrit:", sum(1 for v in verses if not v["sanskrit"]))
