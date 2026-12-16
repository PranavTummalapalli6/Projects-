#!/usr/bin/env python3
"""Parses K. T. Telang's Bhagavadgita (Sacred Books of the East, vol. 8, Oxford 1882; archive.org
scan `bhagavadgtwithsa00tela`) into chapters of running text, from two independent OCR readings:

  A. archive.org's OCR text (`telang_djvu.txt`), the primary reading;
  B. Apple Vision, run on the same scan by Scripts/content/ocr_pdf_pages.swift (`vision_ocr/`).

Only mechanical clean-up is done: page heads, page numbers and footnotes are dropped, footnote
reference marks are removed, words hyphenated across lines are joined, and the scan's spaced-out
punctuation ("men ;") is closed up. The two readings are compared word by word; a quote may only
use words on which both readings agree (checked again in build_quotes.py).

Output: Scripts/build/telang_gita.json
  {"chapters": {"2": {"text": "...", "heads": [[charOffset, verse], ...]}, ...},
   "vision": {"2": "lowercased words of reading B ..."}}
`heads` are the running heads ("CHAPTER II, 27."): the verse that is current at the top of a page.
"""
import json, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "Scripts/sources/telang_gita"
OUT = ROOT / "Scripts/build/telang_gita.json"
ROMAN = {"I": 1, "V": 5, "X": 10, "L": 50}


def roman(s):
    n = 0
    for a, b in zip(s, s[1:] + " "):
        v = ROMAN[a]
        n += -v if b in ROMAN and ROMAN[b] > v else v
    return n


# The speaker lines as printed; the SBE transliteration marks are garbled by OCR, so they are
# recognised loosely and replaced by a plain marker.
SPEAKER = re.compile(r"^(The\s+\S*\s*\)?eity|Ar\S*\s*una|Arjuna|Sa\S*aya|Sañjaya|Dh\S*\s*ra\S*)\s+said\s*:?\s*$")
HEAD = re.compile(r"^\s*CHAPTER\s+([IVXL]+)\s*,\s*([0-9Il ]+)[.\-]?\s*(?:\d{2,3})?\s*$")
PAGE_NO = re.compile(r"^\s*\d{1,3}\s*$")
RUN_TITLE = re.compile(r"^\s*b\s*[hu]\s*a\s*g\s*a", re.I)   # "BHAGAVADGITA." running title, often garbled
SIGNATURE = re.compile(r"^\s*\[\d+\]")
# A footnote begins, after a blank line, with its mark (a digit 1-9, or a mark the OCR garbled)
# and then a capital: "1  The commentators...", "?'  Scil. ...". Body text never starts that way
# ("0  sinless one" is the OCR's reading of "O sinless one").
NOTE_START = re.compile(r"^\s*([1-9][0-9]?|[?'\"*e•°%^]{1,3}|fi|[1-9]['\"])\s{1,3}[A-Z(]")
MARK = re.compile(r"(?<=[A-Za-z\)\.,;:!?'])\s*(?:[0-9]{1,2}|\*)(?=[\s.,;:!?)]|$)")


def clean_line(l):
    l = re.sub(r"\s+", " ", l.strip())
    l = MARK.sub("", l)
    l = re.sub(r"(?:(?<=^)|(?<=[\s(]))0(?= [A-Za-z])", "O", l)   # the vocative "O" read as zero
    return l


def reading_a():
    lines = (SRC / "telang_djvu.txt").read_text(encoding="utf-8").splitlines()
    # The Gita runs from "Chapter I." (first, at line ~1892) to the start of the Sanatsugâtîya.
    start = next(i for i, l in enumerate(lines) if re.match(r"^\s*Chapter\s+I\.\s*$", l) and i > 1000)
    # ...and ends with Sañjaya's last words, "...fortune, victory, prosperity, and eternal justice."
    end = next(i for i, l in enumerate(lines) if i > start and re.match(r"^eternal\s+justice\.", l.strip())) + 1
    chapters, ch, buf, heads = {}, None, [], []
    pending = []   # a running head printed above a new chapter's opening belongs to that chapter
    in_note, prev_blank = False, True

    def text_len():
        return len(" ".join(buf))

    for l in lines[start:end]:
        s = l.strip()
        m = re.match(r"^Cha\w{2,3}er\s+([IVXL]+)\.\s*$", s)   # "Chatter XIII." in the OCR
        if m:
            if ch: chapters[ch] = (buf, heads)
            ch, buf, heads, in_note = roman(m.group(1)), [], [[0, v] for v in pending], False
            pending = []
            continue
        h = HEAD.match(s)
        if h:
            in_note = False
            v = int(re.sub(r"[Il]", "1", h.group(2).replace(" ", "")))
            if roman(h.group(1)) == ch: heads.append([text_len(), v])
            else: pending.append(v)
            continue
        if PAGE_NO.match(s) or RUN_TITLE.match(s) or SIGNATURE.match(s):
            in_note = False; prev_blank = True; continue
        if not s:
            prev_blank = True; continue
        if prev_blank and NOTE_START.match(l) and buf:
            in_note = True
        prev_blank = False
        if in_note: continue
        if SPEAKER.match(s):
            buf.append({"Th": "¶Krishna:", "Ar": "¶Arjuna:", "Sa": "¶Sanjaya:", "Dh": "¶Dhritarashtra:"}[s[:2]])
            continue
        buf.append(clean_line(s))
    chapters[ch] = (buf, heads)
    out = {}
    for c, (b, hs) in chapters.items():
        t = " ".join(b)
        t = re.sub(r"(\w)- (\w)", r"\1\2", t)            # words hyphenated at line ends
        t = re.sub(r"\s+([;:!?,.])", r"\1", t)          # spaced punctuation of the scan
        t = re.sub(r"\s+", " ", t).strip()
        out[str(c)] = {"text": t, "heads": hs}
    return out


def reading_b():
    """Vision reading: body lines only (drops the page head and the footnote block below the
    largest vertical gap in the lower part of the page)."""
    pages = sorted((SRC / "vision_ocr").glob("p*.tsv"))
    words = []
    for p in pages:
        rows = []
        for r in p.read_text(encoding="utf-8").splitlines():
            x, y, h, t = r.split("\t", 3)
            rows.append((float(y), float(x), t))
        rows.sort()
        body = [r for r in rows if r[0] > 0.085]
        # Footnotes sit below a wider gap and are set tighter (~0.019 of the page per line against
        # ~0.0245 for the text). A gap before a speaker line is wide too, so a gap only counts as
        # the start of the notes if the block below it is tightly set (or is one line starting
        # with a note mark). The notes begin below the last gap that passes this test.
        cut = len(body)
        for i in range(1, len(body)):
            if body[i][0] > 0.3 and body[i][0] - body[i - 1][0] > 0.034:
                block = body[i:]
                ys = sorted({round(r[0], 3) for r in block})
                gaps = [b - a for a, b in zip(ys, ys[1:]) if b - a > 0.008]
                tight = (sorted(gaps)[len(gaps) // 2] < 0.0222) if gaps else bool(re.match(r"^\W?\s*[0-9'\"*•°?≥]", block[0][2]))
                if tight:
                    cut = i      # keep looking: the notes start below the LAST such gap
        for y, x, t in body[:cut]:
            words.append(t)
    t = " ".join(words)
    t = re.sub(r"(\w)- (\w)", r"\1\2", t)
    return t


def main():
    a = reading_a()
    b = reading_b()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bw = re.findall(r"[a-z]+", b.lower())
    OUT.write_text(json.dumps({"chapters": a, "vision_words": bw, "vision_text": b}, ensure_ascii=False))
    print("chapters:", sorted(map(int, a)), "words A:", sum(len(v["text"].split()) for v in a.values()), "words B:", len(bw))


if __name__ == "__main__":
    main()
