#!/usr/bin/env python3
"""Checks every Gita pick: the text must occur in Telang's chapter (after name normalisation and
reviewed OCR corrections) and every word must be confirmed by the second OCR reading."""
import json, pathlib, re, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from telang_text import normalise, vision_mismatches, ROOT
G = json.load(open(ROOT / "Scripts/build/telang_gita.json"))
V = G["vision_words"]
bad = 0
for line in open(ROOT / "Content/telang_gita_picks.tsv", encoding="utf-8"):
    if line.startswith("#") or not line.strip(): continue
    ch, vs, ve, spk, th, text = line.rstrip("\n").split("\t")
    core = text.strip("…").strip()
    chap = normalise(G["chapters"][ch]["text"])
    found = core in chap or (text.startswith("…") and core[0].lower() + core[1:] in chap)
    mm = vision_mismatches(core, V)
    if not found or mm:
        bad += 1
        print(f"{ch}.{vs} found={found} vision-mismatch={mm}\n   pick: {core[:120]}")
        if not found:
            w = core.split()[:4]
            i = chap.find(" ".join(w[:3]))
            print(f"   text: {chap[i:i+len(core)+20] if i>=0 else '(start not found)'}")
print("problems:", bad)
