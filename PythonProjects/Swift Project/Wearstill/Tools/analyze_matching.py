"""analyze_matching.py RUN — how well each cue separates same-garment from different-garment pairs."""
import json, sys, itertools
from pathlib import Path
import numpy as np
R = Path(__file__).resolve().parent.parent / "Evaluation"
recs = json.loads((R / f"results/renders/{sys.argv[1]}/records.json").read_text())
lab = json.loads((R / "public/identities.json").read_text())
truth = {k: g for g, ks in lab["garments"].items() for k in ks}; skip = set(lab["skip"])
slots = {}
for r in recs: slots.setdefault(r["photo"], set()).add(r["slot"])
items = []
for r in recs:
    s = r["slot"]; key = f"{r['photo']}/" + ("inner" if s == "upper" and "outer" in slots[r["photo"]] else s)
    if key in skip: continue
    d = r["descriptor"]; items.append((key, {"lower": "lower", "full": "full"}.get(s, "upper"), truth.get(key, key), {k: np.array(d[k]) for k in ("instance", "instanceMirrored", "semantics", "histogram")}, r["partial"]))
def cues(a, b):
    best = max((a[k] for k in ("instance", "instanceMirrored")), key=lambda v: v @ b["instance"])
    h = np.sqrt(a["histogram"] * b["histogram"])
    return [best[:384] @ b["instance"][:384], best[384:] @ b["instance"][384:], a["semantics"] @ b["semantics"], .35 * h[:8].sum() + .65 * h[8:].sum()]
X, y, names = [], [], []
for a, b in itertools.combinations(items, 2):
    if a[1] != b[1] or a[0].split("/")[0] == b[0].split("/")[0]: continue
    X.append(cues(a[3], b[3])); y.append(a[2] == b[2]); names.append((a[0], b[0]))
X, y = np.array(X), np.array(y)
def auc(s): p, n = s[y], s[~y]; return np.mean([(p > v).mean() + .5 * (p == v).mean() for v in n])
print(f"{len(items)} garments, {y.sum()} same pairs, {(~y).sum()} different pairs")
def top(score):
    S = {}
    for (a, b), v in zip(names, score): S.setdefault(a, []).append((v, b)); S.setdefault(b, []).append((v, a))
    t = {k: g for k, _, g, _, _ in items}; hit1 = hit3 = n = 0
    for k, vs in S.items():
        if not any(t[b] == t[k] for _, b in vs): continue
        vs.sort(reverse=True); n += 1; hit1 += t[vs[0][1]] == t[k]; hit3 += any(t[b] == t[k] for _, b in vs[:3])
    return hit1, hit3, n
rows = {"dino cls": X[:, 0], "dino patch": X[:, 1], "siglip": X[:, 2], "colour": X[:, 3]}
for w in [(.3, .3, .25, .15), (.25, .25, .25, .25), (.2, .4, .2, .2), (.35, .15, .25, .25), (0, .5, .25, .25), (.5, 0, .25, .25), (0, 0, .6, .4), (.4, .4, 0, .2)]: rows[str(w)] = X @ np.array(w)
for k, s in rows.items():
    h1, h3, n = top(s); print(f"{k:26s} AUC {auc(s):.3f}  top1 {h1}/{n} top3 {h3}/{n}  same {np.percentile(s[y],[0,10,50]).round(3)}  different max {np.sort(s[~y])[-4:].round(3)}")
s = rows["(0.25, 0.25, 0.25, 0.25)"]
print("lowest same:"); [print("  ", names[i], X[i].round(2), s[i].round(3)) for i in np.where(y)[0][np.argsort(s[y])][:6]]
print("highest different:"); [print("  ", names[i], X[i].round(2), s[i].round(3)) for i in np.where(~y)[0][np.argsort(-s[~y])][:10]]

print("\nDecision simulation: each repeated garment looked up among all other photos' garments; new ones too")
W = np.array([.35, .15, .25, .25]); s = X @ W; t = {k: g for k, _, g, _, _ in items}; S = {}
for (a, b), v in zip(names, s): S.setdefault(a, []).append((v, b)); S.setdefault(b, []).append((v, a))
for acc in (.78, .82, .84, .86, .88, .90, .93):
    for m in (0, .03):
        right = wrong = 0; elig = sum(any(t[b] == t[k] for _, b in v) for k, v in S.items())
        for k, vs in S.items():
            best = {}
            for v, b in vs: best[t[b]] = max(best.get(t[b], 0), v)
            r = sorted(((v, g) for g, v in best.items()), reverse=True)
            if r[0][0] >= acc and (len(r) < 2 or r[0][0] - r[1][0] >= m):
                if r[0][1] == t[k]: right += 1
                else: wrong += 1
        print(f"accept {acc:.2f} margin {m:.2f}: automatic {right + wrong:2d}, right {right}, wrong {wrong}, coverage of repeats {right}/{elig}")

print("\nWith the app's own thresholds (tops 0.87, bottoms 0.93, lead 0.03, ask from 0.64)")
fam = {k: f for k, f, *_ in items}
for f, acc in (("upper", .87), ("lower", .93)):
    c = dict(auto_right=0, auto_wrong=0, asked_with_right_answer=0, asked_without=0, called_new_wrongly=0, called_new_rightly=0)
    for k, vs in S.items():
        if fam[k] != f: continue
        best = {}
        for v, b in vs: best[t[b]] = max(best.get(t[b], 0), v)
        r = sorted(((v, g) for g, v in best.items()), reverse=True); known = t[k] in best
        if r[0][0] >= acc and (len(r) < 2 or r[0][0] - r[1][0] >= .03): c["auto_right" if r[0][1] == t[k] else "auto_wrong"] += 1
        elif r[0][0] >= .64: c["asked_with_right_answer" if t[k] in [g for _, g in r[:3]] else "asked_without"] += 1
        else: c["called_new_wrongly" if known else "called_new_rightly"] += 1
    print(f, c)
