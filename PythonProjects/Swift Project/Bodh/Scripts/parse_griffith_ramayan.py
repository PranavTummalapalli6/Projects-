#!/usr/bin/env python3
"""Parse Project Gutenberg eBook #24869 (Griffith, The Ramayan of Valmiki, 1870-74)
into cantos of numbered verse lines, plus sentence-level candidates.
Line numbers count the non-blank verse lines of a canto in Griffith's text
(Griffith does not print shloka numbers).
Usage: python3 -I Scripts/parse_griffith_ramayan.py"""
import json, re, os
ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "sources", "griffith_ramayan_pg24869.txt")
OUT = os.path.join(ROOT, "build", "ramayan_cantos.json")
CAND = os.path.join(ROOT, "build", "ramayan_sentences.json")
ROMAN = {"I":1,"V":5,"X":10,"L":50,"C":100}
def roman(s):
    t=0
    for i,c in enumerate(s):
        v=ROMAN[c]; t += -v if i+1<len(s) and ROMAN[s[i+1]]>v else v
    return t
KANDA = {1:"Bala Kanda",2:"Ayodhya Kanda",3:"Aranya Kanda",4:"Kishkindha Kanda",5:"Sundara Kanda",6:"Yuddha Kanda"}
lines = open(SRC, encoding="utf-8").read().split("\n")
start = next(i for i,l in enumerate(lines) if l.startswith("BOOK I.") and i > 600)
end = next(i for i,l in enumerate(lines) if l.startswith("APPENDIX.") and i > start)
book = None; canto = None; cantos = []
for i in range(start, end):
    l = lines[i]
    m = re.match(r"^BOOK ([IVX]+)\.", l)
    if m: book = roman(m.group(1)); continue
    m = re.match(r"^Canto ([IVXLC]+)\.\s*(.*)$", l)
    if m:
        canto = {"book": book, "kanda": KANDA[book], "canto": roman(m.group(1)), "cantoRoman": m.group(1),
                 "title": re.sub(r"\(\d+\)", "", m.group(2)).strip(), "sourceLine": i+1, "lines": []}
        cantos.append(canto); continue
    if canto is None: continue
    s = re.sub(r"\(\d+\)", "", l).strip()
    if not s or re.fullmatch(r"[A-Z .]+", s): continue
    canto["lines"].append(s)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump(cantos, open(OUT,"w"), ensure_ascii=False, indent=1)
# sentence candidates: split each canto into sentences, record line span
cands = []
for c in cantos:
    buf = []; first = None
    for n, l in enumerate(c["lines"], 1):
        parts = re.split(r"(?<=[.!?;])(?=\s|[”’]|$)", l)
        for p in parts:
            if not p.strip(): continue
            if first is None: first = n
            buf.append(p.strip())
            if re.search(r"[.!?;][”’]*$", p.strip()):
                text = " ".join(buf)
                cands.append({"book": c["book"], "canto": c["canto"], "lineStart": first, "lineEnd": n, "text": text})
                buf = []; first = None
json.dump(cands, open(CAND,"w"), ensure_ascii=False, indent=1)
from collections import Counter
print("cantos:", len(cantos), dict(Counter(c["book"] for c in cantos)))
print("sentences:", len(cands))
