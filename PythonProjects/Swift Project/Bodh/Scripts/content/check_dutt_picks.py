#!/usr/bin/env python3
"""For each Ramayana pick, finds the text in Dutt's parsed section and prints the ~350 characters
before it, so the speaker and listener can be checked by eye. Exits 1 if any pick is not found."""
import json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parents[2]
S = {(s["kandaNumber"], s["section"]): s for s in json.load(open(ROOT / "Scripts/build/dutt_ramayana.json"))}
def core(t): return unquote(t.strip("…").strip())
def unquote(t): return re.sub(r"[\"“”]", "", t)
bad = 0
for line in open(ROOT / "Content/dutt_ramayana_picks.tsv", encoding="utf-8"):
    if line.startswith("#") or not line.strip(): continue
    k, s, spk, lis, th, text = line.rstrip("\n").split("\t")
    sec = S.get((int(k), int(s)))
    c = core(text)
    hit = None
    if sec:
        for p in sec["paragraphs"]:
            p = unquote(p)
            i = p.find(c) if c[0].isupper() and not text.startswith("…") else p.lower().find(c.lower())
            if i >= 0: hit = (p, i); break
    if not hit:
        bad += 1; print(f"NOT FOUND {k}.{s}: {text[:70]}"); continue
    if "-v" in sys.argv:
        p, i = hit
        print(f"--- {k}.{s} [{spk} → {lis}] {c[:50]}\n    …{p[max(0,i-350):i]}")
sys.exit(1 if bad else 0)
