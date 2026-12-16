#!/usr/bin/env python3
"""Parses Manmatha Nath Dutt's prose Ramayana (Project Gutenberg #57265, #57826, #60188, #62496)
into sections (sargas), keeping the text exactly as printed except for these mechanical clean-ups:

* line wrapping is joined back into paragraphs;
* footnote markers like ``[1]`` are removed, and footnote bodies are dropped;
* ``_italic_`` underscores (Gutenberg's italics markup) are removed, keeping the word;
* the Gutenberg header and licence are dropped.

Output: Scripts/build/dutt_ramayana.json
  [{kanda, kandaNumber, section, paragraphs: [...]}, ...]
"""
import json, pathlib, re, unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "Scripts/sources/dutt_ramayana"
OUT = ROOT / "Scripts/build/dutt_ramayana.json"

VOLUMES = ["pg57265.txt", "pg57826.txt", "pg60188.txt", "pg62496.txt"]
KANDAS = [  # heading as printed -> (display name, number)
    ("BALAKANDAM", "Bala Kanda", 1), ("AYODHYAKANDAM", "Ayodhya Kanda", 2), ("ARANYA KANDAM", "Aranya Kanda", 3),
    ("KISHKINDHA KANDAM", "Kishkindha Kanda", 4), ("SUNDARA KANDAM", "Sundara Kanda", 5),
    ("YUDDHAKANDAM", "Yuddha Kanda", 6), ("UTTARA KANDAM", "Uttara Kanda", 7),
]
ROMAN = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100}


def roman(s):
    n = 0
    for a, b in zip(s, s[1:] + " "):
        v = ROMAN[a]
        n += -v if b in ROMAN and ROMAN[b] > v else v
    return n


def body(text):
    a = text.index("*** START OF THE PROJECT GUTENBERG")
    a = text.index("\n", a) + 1
    b = text.find("*** END OF THE PROJECT GUTENBERG")
    return text[a:b if b > 0 else None]


def clean_paragraph(lines):
    t = " ".join(l.strip() for l in lines)
    t = re.sub(r"\[\d+\]", "", t)              # footnote markers
    t = re.sub(r"_([^_]+)_", r"\1", t)          # italics markup
    t = re.sub(r"(\w)- (\w)", r"\1-\2", t)       # "high- souled" (a wrapping artefact in the transcription)
    t = re.sub(r"\s+", " ", t).strip()
    return t


def main():
    sections = []
    kanda = None
    for vol in VOLUMES:
        lines = body((SRC / vol).read_text(encoding="utf-8")).splitlines()
        cur = None
        para = []
        in_note = False

        def flush_para():
            nonlocal para
            if cur is not None and para:
                p = clean_paragraph(para)
                if p and not p.startswith("END OF") and not p.startswith("THE END OF"):
                    cur["paragraphs"].append(p)
            para = []

        for raw in lines:
            line = raw.rstrip()
            stripped = line.strip()
            heading = "".join(c for c in unicodedata.normalize("NFKD", stripped.rstrip(".").upper())
                              if not unicodedata.combining(c))
            k = next((x for x in KANDAS if heading.replace(" ", "") in (x[0].replace(" ", ""), x[0].replace(" ", "").replace("KANDAM", "KANDA"))), None)
            if k and line == line.lstrip():
                flush_para(); kanda = k; continue
            m = re.fullmatch(r"SECTION ([IVXLCN]+)\.?", stripped)
            if m and kanda:
                flush_para()
                num = roman(m.group(1).replace("N", "II"))   # "XXXN" is a misprint of XXXII
                cur = {"kanda": kanda[1], "kandaNumber": kanda[2], "section": num, "printedAs": m.group(1), "paragraphs": []}
                sections.append(cur)
                in_note = False
                continue
            if re.match(r"\s+\[\d+\]", line):        # footnote body starts (indented "[1] ...")
                flush_para(); in_note = True; continue
            if in_note:
                if stripped == "":
                    in_note = False
                continue
            if stripped == "":
                flush_para()
            else:
                para.append(line)
        flush_para()
    # Sections whose printed number is out of sequence (misprints, a missing heading, a repeat).
    # Quotes are never cited from these or their neighbours, since the numbering there is uncertain.
    for prev, s in zip(sections, sections[1:]):
        if s["kanda"] == prev["kanda"] and s["section"] != prev["section"] + 1:
            prev["irregular"] = True; s["irregular"] = True
    for s in sections:
        if s["printedAs"] == "XXXN":
            s["irregular"] = True
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(sections, ensure_ascii=False, indent=0))
    from collections import Counter
    c = Counter(s["kanda"] for s in sections)
    print(f"{len(sections)} sections:", dict(c))
    print("irregular:", [(s["kanda"], s["section"]) for s in sections if s.get("irregular")])
    words = sum(len(p.split()) for s in sections for p in s["paragraphs"])
    print("words", words)


if __name__ == "__main__":
    main()
