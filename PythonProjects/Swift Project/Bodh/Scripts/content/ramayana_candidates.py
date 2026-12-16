#!/usr/bin/env python3
"""Lists short, self-contained sentences from Dutt's Ramayana that read as general teachings,
for a human to choose from. Output: Scripts/build/dutt_candidates.tsv"""
import json, pathlib, re
ROOT = pathlib.Path(__file__).resolve().parents[2]
secs = json.load(open(ROOT / "Scripts/build/dutt_ramayana.json"))
GENERAL = re.compile(r"\b(he who|he that|one who|one that|those who|they who|whoso|whoever|a man who|the man who|men who|"
    r"a king who|the wise|the good|the righteous|the virtuous|truth|virtue|righteousness|dharma|duty|anger|wrath|desire|"
    r"patience|forgiveness|time|destiny|fate|death|grief|sorrow|enemy|friend|friendship|mother|father|honour|fame|"
    r"never|always|ever|all creatures|in this world|one should|one must|a man should|is the root|is the highest|"
    r"is the best|is superior|is better|is not|are not)\b", re.I)
NAMES = re.compile(r"\b[A-Z][a-z]+")
out = []
for s in secs:
    if s.get("irregular"): continue
    for pi, p in enumerate(s["paragraphs"]):
        for sent in re.split(r"(?<=[.!?])\s+(?=[\"'A-Z(])", p):
            t = sent.strip()
            w = len(t.split())
            if not (8 <= w <= 34): continue
            hits = len(GENERAL.findall(t))
            if hits < 2: continue
            caps = [m for m in NAMES.findall(t[1:]) if m not in ("O", "Oh", "I", "Thou", "He", "She", "It")]
            if len(caps) > 2: continue
            if t.count('"') % 2: t2 = t.replace('"', '')
            else: t2 = t
            out.append((hits - 0.5*len(caps), s["kandaNumber"], s["section"], pi, t2))
out.sort(key=lambda x: -x[0])
with open(ROOT / "Scripts/build/dutt_candidates.tsv", "w") as f:
    for sc, k, sec, pi, t in out:
        f.write(f"{k}\t{sec}\t{pi}\t{sc:.1f}\t{t}\n")
print(len(out))
