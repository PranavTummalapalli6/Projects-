#!/usr/bin/env python3
"""Telang prints the Gita as running prose with no verse numbers; only the running heads
("CHAPTER II, 27.") give the verse current at the top of a page. This script assigns each
of Telang's sentences a verse number so quotes can be cited as chapter.verse:

  * the sentence sequence of a chapter is aligned, in order, to the verse sequence of the
    numbered Besant translation (Scripts/build/gita_verses.json), by shared content words;
  * the running heads (the verse current at the end of each right-hand page) are hard limits.

The result is a citation aid, and is shown for human review in the verification report.
Output: Scripts/build/telang_sentences.json  [{chapter, verse, speaker, text}, ...]
"""
import json, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parents[2]
G = json.load(open(ROOT / "Scripts/build/telang_gita.json"))["chapters"]
BES = json.load(open(ROOT / "Scripts/build/gita_verses.json"))
STOP = set("""a an the and or but if of to in on at by for with from as is are was were be been being it its this that these
those which who whom whose what o i me my mine we us our you your yours he him his she her they them their there here
not no nor so than then thus also all any each every one ones such do does did done have has had will shall would should
may might can could unto upon into out up down over very even only own same other another more most less much many said
lord thou thee thy thine ye""".split())


def stems(t):
    return {w[:5] for w in re.findall(r"[a-z]+", t.lower()) if w not in STOP and len(w) > 2}


def sentences(text, speaker=None):
    """Splits a chapter into sentences; `speaker` carries over from the previous chapter, since
    some chapters (IX, XVI) open without a speaker line."""
    out = []
    for part in re.split(r"(¶\w+:)", text):
        if part.startswith("¶"):
            speaker = part[1:-1]; continue
        pos = 0
        for m in re.finditer(r"(?<=[.?])\s+(?=[A-Z(‘'])", part + " "):
            s = part[pos:m.start()].strip()
            if s: out.append((speaker, s))
            pos = m.end()
        s = part[pos:].strip()
        if s: out.append((speaker, s))
    return out


def align(ch, speaker):
    text = G[str(ch)]["text"]
    sents = sentences(text, speaker)
    # character offset of each sentence in the chapter text, for the running-head limits
    offs, pos = [], 0
    for sp, s in sents:
        i = text.find(s, pos); offs.append(i); pos = i + len(s)
    verses = sorted((v for v in BES if v["chapter"] == ch), key=lambda v: v["verse"])
    vnum = [v["verse"] for v in verses]
    vst = [stems(v["english"]) for v in verses]
    # A running head ("CHAPTER II, 27.") sits at the top of a right-hand page and names the verse
    # current at the END of that page. A page holds ~1250 characters of text, so: text before the
    # page's end is at or before that verse, and text after it is at or after.
    heads = G[str(ch)]["heads"]
    PAGE = 1250
    lo = [max([v for h, v in heads if h + PAGE + 250 <= o] or [1]) for o in offs]
    hi = [min([v for h, v in heads if h + PAGE - 250 > o] or [10 ** 6]) for o in offs]
    # Expected verse at each sentence, interpolated between the page ends (and the chapter's
    # first and last verse); the alignment is pulled towards it.
    anchors = sorted({(0, 1), (len(text), vnum[-1] + 0.99)} | {(h + PAGE, v + 0.5) for h, v in heads if h + PAGE < len(text)})
    exp = []
    for o in offs:
        (h0, v0), (h1, v1) = max((a for a in anchors if a[0] <= o), default=anchors[0]), min((a for a in anchors if a[0] > o), default=anchors[-1])
        exp.append(v0 + (v1 - v0) * ((o - h0) / max(1, h1 - h0)))
    n, m = len(sents), len(verses)
    NEG = -1e9
    sim = [[0.0] * m for _ in range(n)]
    for i, (_, s) in enumerate(sents):
        ss = stems(s)
        for j in range(m):
            ok = lo[i] <= vnum[j] <= hi[i]
            sim[i][j] = (len(ss & vst[j]) / (len(ss | vst[j]) ** 0.5 + 1) - 0.12 * abs(vnum[j] - exp[i])) if ok else NEG
    dp = [[NEG] * m for _ in range(n)]
    bk = [[0] * m for _ in range(n)]
    for j in range(m):
        dp[0][j] = sim[0][j] - 0.3 * j
    for i in range(1, n):
        for j in range(m):
            best, arg = NEG, 0
            for k in (0, 1, 2, 3):
                if j - k >= 0 and dp[i - 1][j - k] > best:
                    best, arg = dp[i - 1][j - k] - (0.15 * (k - 1) if k > 1 else 0), j - k
            dp[i][j] = sim[i][j] + best
            bk[i][j] = arg
    j = max(range(m), key=lambda j: dp[n - 1][j])
    path = [0] * n
    for i in range(n - 1, -1, -1):
        path[i] = j; j = bk[i][j]
    return [{"chapter": ch, "verse": vnum[path[i]], "speaker": sents[i][0], "text": sents[i][1]} for i in range(n)]


def main():
    out = []
    speaker = None
    for ch in range(1, 19):
        out += align(ch, speaker)
        speaker = out[-1]["speaker"]
    (ROOT / "Scripts/build/telang_sentences.json").write_text(json.dumps(out, ensure_ascii=False, indent=0))
    print(len(out), "sentences")


if __name__ == "__main__":
    main()
