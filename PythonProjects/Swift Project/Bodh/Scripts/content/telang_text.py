"""Shared helpers for quoting Telang's Gita from the two OCR readings.

The OCR of the 1882 scan garbles the Sacred Books of the East transliteration (italic letters
for retroflex and palatal sounds), so proper names come out as "Ar^una", "Pr/tha" and so on.
`normalise` replaces those with plain spellings of the same names, and applies the reviewed
OCR corrections in Content/telang_ocr_corrections.tsv (each checked against the scan image).
`vision_mismatches` checks a quote's words against the second, independent reading.
"""
import difflib, json, pathlib, re, unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]

# Plain spellings for names as the OCR renders Telang's transliteration.
NAMES = [
    (r"\bAr\S{0,3}\s?[ui]i?na\b|\bA\s?retina\b|\bArg\s?una\b", "Arjuna"),
    (r"\bP[rnm]\S{0,3}tha\b|\blV/tha\b|\bPmha\b|\bPntha\b", "Pritha"),
    (r"\bDhana\S{1,4}aya\b", "Dhananjaya"),
    (r"\bKr\S{0,3}sh\S{0,3}a\b", "Krishna"),
    (r"\bBrahma\S{0,3}(?:z|n|w|r)a(s?)\b|\bBrahma\^a(s)\b", r"Brahmana\1\2"),
    (r"\b6Vapaka\b", "Svapaka"),
]


def corrections():
    out = []
    p = ROOT / "Content/telang_ocr_corrections.tsv"
    for line in p.read_text(encoding="utf-8").splitlines():
        if line.startswith("#") or not line.strip():
            continue
        wrong, right, page, note = (line.split("\t") + ["", ""])[:4]
        out.append((wrong, right))
    return out


def normalise(text):
    for a, b in corrections():
        text = text.replace(a, b)
    for a, b in NAMES:
        text = re.sub(a, b, text)
    return text


def words(t):
    t = unicodedata.normalize("NFKD", t.replace("œ", "oe").replace("æ", "ae"))
    t = "".join(c for c in t if not unicodedata.combining(c))
    return re.findall(r"[a-z]+", t.lower())


NAME_WORDS = {"arjuna", "pritha", "dhananjaya", "krishna", "brahmana", "brahmanas", "svapaka", "vasudeva", "kunti", "bharata"}


def _close(a, b):
    return a == b or (len(a) > 3 and difflib.SequenceMatcher(None, a, b).ratio() >= 0.8)


def vision_mismatches(quote, vision_words):
    """Words of `quote` that the second reading does not confirm (names excepted).

    A word counts as confirmed when the second reading has it at the aligned place, or a near
    variant of it (Vision's own slips: "difficuit", "disagrecable"), or has it run together with
    its neighbour ("Hesees") or followed by a stray footnote mark ("themt")."""
    q = words(quote)
    content = [w for w in q if w not in NAME_WORDS]
    if not content:
        return []
    best = None
    starts = [i for i, w in enumerate(vision_words) if w == content[0]] or range(len(vision_words))
    for s0 in starts:
        window = vision_words[s0:s0 + len(content) + 25]
        sm = difflib.SequenceMatcher(None, window, content, autojunk=False)
        n = sum(b.size for b in sm.get_matching_blocks())
        if best is None or n > best[0]:
            best = (n, window, sm)
        if n == len(content):
            break
    n, window, sm = best
    matched = set()
    for blk in sm.get_matching_blocks():
        matched.update(range(blk.b, blk.b + blk.size))
    # second pass for the unmatched words: near variants, run-together words and stray marks
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag in ("replace", "insert"):
            vis = window[i1:i2]
            joined = "".join(vis)
            for j in range(j1, j2):
                w = content[j]
                if any(_close(w, v) or v.startswith(w) and len(v) <= len(w) + 1 for v in vis) or w in joined:
                    matched.add(j)
    return [content[i] for i in range(len(content)) if i not in matched]
