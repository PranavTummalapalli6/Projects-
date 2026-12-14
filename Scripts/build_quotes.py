#!/usr/bin/env python3
"""Build Bodh's canonical quote dataset from the curated pick lists.

Both translations are by Indian scholars and are public domain:
  * Gita: K. T. Telang (1882). Content/telang_gita_picks.tsv, checked against
    Scripts/build/telang_gita.json (two independent OCR readings of the archive.org scan, with
    the reviewed corrections in Content/telang_ocr_corrections.tsv).
  * Ramayana: Manmatha Nath Dutt (1891-94). Content/dutt_ramayana_picks.tsv, checked against
    Scripts/build/dutt_ramayana.json (Project Gutenberg #57265, #57826, #60188, #62496).
Every quote's text is copied from the parsed source by script, never typed by hand.
Writes:
  Packages/BodhKit/Sources/BodhKit/Resources/quotes.json  (bundled with the app)
  Content/VERIFICATION_REPORT.md                           (human-reviewable)
Exits non-zero if any validation check fails.
Usage: python3 -I Scripts/build_quotes.py
"""
import json, os, re, sys, unicodedata
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Scripts", "content"))
from telang_text import normalise, vision_mismatches  # noqa: E402

B = os.path.join(ROOT, "Scripts", "build")
CONTENT_VERSION = "2026.12.2"
OUT = os.path.join(ROOT, "Packages", "BodhKit", "Sources", "BodhKit", "Resources", "quotes.json")
REPORT = os.path.join(ROOT, "Content", "VERIFICATION_REPORT.md")
MAX_WORDS_SOFT, MAX_WORDS_HARD, MIN_WORDS = 35, 45, 6

GITA_CHAPTERS = {1:"Arjuna's Despondency",2:"Sankhya Yoga",3:"Karma Yoga",4:"Jnana Karma Sannyasa Yoga",
 5:"Karma Sannyasa Yoga",6:"Dhyana Yoga",7:"Jnana Vijnana Yoga",8:"Akshara Brahma Yoga",9:"Raja Vidya Raja Guhya Yoga",
 10:"Vibhuti Yoga",11:"Vishvarupa Darshana Yoga",12:"Bhakti Yoga",13:"Kshetra Kshetrajna Vibhaga Yoga",
 14:"Gunatraya Vibhaga Yoga",15:"Purushottama Yoga",16:"Daivasura Sampad Vibhaga Yoga",17:"Shraddhatraya Vibhaga Yoga",
 18:"Moksha Sannyasa Yoga"}
TELANG_EDITION = ("The Bhagavadgîtâ, with the Sanatsugâtîya and the Anugîtâ. "
                  "Sacred Books of the East, vol. 8, ed. F. Max Müller (Clarendon Press, Oxford)")
TELANG_URL = "https://archive.org/details/bhagavadgtwithsa00tela"
TELANG_LICENSE = ("Translator died 1893 (public domain in life+60 and life+70 countries, including India); published 1882 "
                  "(public domain in the United States, published before 1931). Text taken from the archive.org scan of "
                  "the 1882 edition, read by two independent OCR passes and compared word by word.")
DUTT_EDITION = "The Ramayana, translated into English prose from the original Sanskrit of Valmiki (Deva Press, Calcutta)"
DUTT_VOLUME = {1: ("57265", 1891), 2: ("57265", 1891), 3: ("57826", 1891), 4: ("57826", 1891), 5: ("57826", 1891),
               6: ("60188", 1893), 7: ("62496", 1894)}
DUTT_LICENSE = ("Translator died 1912 (public domain in life+60 and life+70 countries, including India); published "
                "1891-1894 (public domain in the United States). Text transcribed by Project Gutenberg; only the "
                "public-domain text is used.")


def _roman(n):
    out = ""
    for v, s in [(100,"C"),(90,"XC"),(50,"L"),(40,"XL"),(10,"X"),(9,"IX"),(5,"V"),(4,"IV"),(1,"I")]:
        while n >= v: out += s; n -= v
    return out

def words(s): return re.findall(r"[A-Za-zÀ-ž’'-]+", s)
def norm(s): return re.sub(r"\s+", " ", unicodedata.normalize("NFC", s)).strip()
def unquote(t): return re.sub(r"[\"“”]", "", t)

def read_tsv(p):
    for line in open(p, encoding="utf-8"):
        if line.startswith("#") or not line.strip(): continue
        yield line.rstrip("\n").split("\t")

SENT_END = re.compile(r"(?<=[.!?])\s+(?=[(\"'“A-Z])")
def sentence_around(text, i, j):
    """The whole sentence(s) of `text` that contain text[i:j]."""
    starts = [0] + [m.end() for m in SENT_END.finditer(text)]
    s = max(x for x in starts if x <= i)
    ends = [m.start() for m in SENT_END.finditer(text)] + [len(text)]
    e = min(x for x in ends if x >= j)
    return text[s:e].strip()

errors, warnings, records = [], [], []

# ---------- Bhagavad Gita (Telang) ----------
besant = {(v["chapter"], v["verse"]): v for v in json.load(open(os.path.join(B, "gita_verses.json")))}
telang = json.load(open(os.path.join(B, "telang_gita.json")))
chapters = {int(k): norm(re.sub(r"\s*¶[A-Za-z]+:\s*", " ", normalise(v["text"]))) for k, v in telang["chapters"].items()}
for ch, vs, ve, speaker, themes, text in read_tsv(os.path.join(ROOT, "Content", "telang_gita_picks.tsv")):
    ch, vs, ve = int(ch), int(vs), int(ve)
    qid = f"BG-{ch:02d}-{vs:03d}"
    short = norm(text)
    core = short.strip("…").strip()
    chap = chapters.get(ch, "")
    i = chap.find(core)
    if i < 0 and short.startswith("…"):
        i = chap.find(core[0].lower() + core[1:])
    if i < 0:
        errors.append(f"{qid}: text is not verbatim in Telang's chapter {ch}"); continue
    mm = vision_mismatches(core, telang["vision_words"])
    if mm: errors.append(f"{qid}: the second OCR reading does not confirm {mm}")
    full = sentence_around(chap, i, i + len(core))
    is_excerpt = short.startswith("…") or short.endswith("…")
    b = besant.get((ch, vs))
    if not b: warnings.append(f"{qid}: no Sanskrit for {ch}.{vs} in the parsed Wikisource data; shown without it")
    listener = "Arjuna" if speaker == "Krishna" else ("Krishna" if speaker == "Arjuna" else None)
    verse_label = f"{vs}" if vs == ve else f"{vs}–{ve}"
    records.append({
        "id": qid, "scripture": "bhagavadGita", "shortText": short, "fullTranslation": full,
        "originalSanskrit": b["sanskrit"] if b else None, "transliteration": None,
        "chapter": ch, "chapterTitle": GITA_CHAPTERS[ch], "verseStart": vs, "verseEnd": ve,
        "kanda": None, "kandaNumber": None, "sarga": None, "sargaTitle": None, "sourceLines": None,
        "speaker": speaker, "listener": listener,
        "translator": "Kashinath Trimbak Telang", "edition": TELANG_EDITION, "publicationYear": 1882,
        "sourceURL": TELANG_URL, "licenseStatus": "publicDomain", "licenseEvidence": TELANG_LICENSE,
        "quoteClassification": "verbatimExcerpt" if is_excerpt else "verbatimTranslation",
        "themes": [t.strip() for t in themes.split(",")],
        "context": f"Bhagavad Gita, chapter {ch} ({GITA_CHAPTERS[ch]}), verse {verse_label}. {speaker} speaks"
                   + (f" to {listener}." if listener else "."),
        "editorialMeaning": None,
        "wordCount": len(words(short)),
        "verificationStatus": "approved",
        "contentVersion": CONTENT_VERSION,
    })

# ---------- Valmiki Ramayana (Dutt) ----------
sections = {(s["kandaNumber"], s["section"]): s for s in json.load(open(os.path.join(B, "dutt_ramayana.json")))}
for k, s, speaker, listener, themes, text in read_tsv(os.path.join(ROOT, "Content", "dutt_ramayana_picks.tsv")):
    k, s = int(k), int(s)
    sec = sections.get((k, s))
    short = norm(text)
    core = unquote(short.strip("…").strip())
    where = None
    if sec and not sec.get("irregular"):
        for pi, p in enumerate(sec["paragraphs"]):
            p = norm(unquote(p))
            i = p.find(core) if not short.startswith("…") else p.lower().find(core.lower())
            if i >= 0: where = (pi, p, i); break
    if not where:
        errors.append(f"VR-{k}-{s:03d}: not found verbatim in Dutt (or section irregular): {short[:50]}"); continue
    pi, p, i = where
    si = len([m for m in SENT_END.finditer(p) if m.end() <= i]) + 1
    qid = f"VR-{k}-{s:03d}-{pi+1:02d}{si:02d}"
    full = sentence_around(p, i, i + len(core))
    is_excerpt = short.startswith("…") or short.endswith("…")
    gid, year = DUTT_VOLUME[k]
    if speaker == "Narrator":
        who = "From the narration."
    else:
        who = f"{speaker} speaks" + (f" to {listener}." if listener not in ("—", "") else ".")
    records.append({
        "id": qid, "scripture": "valmikiRamayana", "shortText": short, "fullTranslation": full,
        "originalSanskrit": None, "transliteration": None,
        "chapter": None, "chapterTitle": None, "verseStart": None, "verseEnd": None,
        "kanda": sec["kanda"], "kandaNumber": k, "sarga": s, "sargaTitle": None, "sourceLines": None,
        "speaker": None if speaker == "Narrator" else speaker,
        "listener": None if listener in ("—", "") else listener,
        "translator": "Manmatha Nath Dutt", "edition": DUTT_EDITION, "publicationYear": year,
        "sourceURL": f"https://www.gutenberg.org/ebooks/{gid}",
        "licenseStatus": "publicDomain", "licenseEvidence": DUTT_LICENSE,
        "quoteClassification": "verbatimExcerpt" if is_excerpt else "verbatimTranslation",
        "themes": [t.strip() for t in themes.split(",")],
        "context": f"Valmiki Ramayana, {sec['kanda']}, section {_roman(s)} of Dutt's translation. {who}",
        "editorialMeaning": None,
        "wordCount": len(words(short)),
        "verificationStatus": "approved",
        "contentVersion": CONTENT_VERSION,
    })

# ---------- editorial meanings (Bodh's own words, labelled editorial in the app) ----------
meanings = {}
for name in ("meanings_gita.tsv", "meanings_ramayana.tsv"):
    for qid, m in read_tsv(os.path.join(ROOT, "Content", name)):
        if qid in meanings: errors.append(f"{qid}: two meanings")
        meanings[qid] = norm(m)
ids = {r["id"] for r in records}
for qid in sorted(set(meanings) - ids): errors.append(f"{qid}: meaning for a quote that does not exist")
for r in records:
    m = meanings.get(r["id"])
    if not m: errors.append(f"{r['id']}: no editorial meaning"); continue
    sentences = len(re.findall(r"[.!?](?:\s|$)", m))
    if not 1 <= sentences <= 2: errors.append(f"{r['id']}: meaning should be 1-2 sentences, has {sentences}")
    if len(words(m)) > 45: errors.append(f"{r['id']}: meaning is {len(words(m))} words (max 45)")
    if norm(r["shortText"]).lower() in m.lower(): errors.append(f"{r['id']}: meaning repeats the quote")
    r["editorialMeaning"] = m

# ---------- validation ----------
REQUIRED = ["id","scripture","shortText","fullTranslation","translator","edition","publicationYear","sourceURL",
            "licenseStatus","licenseEvidence","quoteClassification","themes","wordCount","verificationStatus","contentVersion"]
CLASSES = {"verbatimTranslation","verbatimExcerpt","originalRendering","modernParaphrase","editorialInterpretation"}
seen_ids, seen_text = set(), {}
for r in records:
    for key in REQUIRED:
        if r.get(key) in (None, "", []): errors.append(f"{r['id']}: missing {key}")
    if r["id"] in seen_ids: errors.append(f"{r['id']}: duplicate id")
    seen_ids.add(r["id"])
    if r["scripture"] not in ("bhagavadGita","valmikiRamayana"): errors.append(f"{r['id']}: invalid scripture")
    if r["quoteClassification"] not in CLASSES: errors.append(f"{r['id']}: invalid classification")
    if r["licenseStatus"] != "publicDomain": errors.append(f"{r['id']}: license not cleared")
    if r["scripture"] == "bhagavadGita":
        if not (1 <= r["chapter"] <= 18) or not (1 <= r["verseStart"] <= r["verseEnd"] <= 78):
            errors.append(f"{r['id']}: invalid chapter/verse")
    else:
        if not (1 <= r["kandaNumber"] <= 7) or not r["sarga"]: errors.append(f"{r['id']}: invalid kanda/section")
    wc = r["wordCount"]
    if wc > MAX_WORDS_HARD or wc < MIN_WORDS: errors.append(f"{r['id']}: {wc} words is outside {MIN_WORDS}-{MAX_WORDS_HARD}")
    elif wc > MAX_WORDS_SOFT: warnings.append(f"{r['id']}: {wc} words (over the {MAX_WORDS_SOFT}-word target)")
    key = norm(r["shortText"]).lower()
    if key in seen_text: errors.append(f"{r['id']}: duplicate text of {seen_text[key]}")
    seen_text[key] = r["id"]
def jacc(a, b):
    A, B2 = set(w.lower() for w in words(a)), set(w.lower() for w in words(b))
    return len(A & B2) / max(1, len(A | B2))
for i in range(len(records)):
    for j in range(i+1, len(records)):
        if jacc(records[i]["shortText"], records[j]["shortText"]) > 0.8:
            errors.append(f"near-duplicate: {records[i]['id']} ~ {records[j]['id']}")

records.sort(key=lambda r: r["id"])
os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump({"contentVersion": CONTENT_VERSION, "quotes": records}, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=1)

g = sum(r["scripture"] == "bhagavadGita" for r in records); rm = len(records) - g
with open(REPORT, "w", encoding="utf-8") as f:
    f.write(f"# Quote verification report\n\nGenerated by `Scripts/build_quotes.py`, content version {CONTENT_VERSION}.\n\n")
    f.write(f"- Quotes: **{len(records)}** (Bhagavad Gita {g}, Valmiki Ramayana {rm}). Release target: 365. Deficit: **{max(0,365-len(records))}**.\n")
    f.write(f"- Automated errors: {len(errors)}. Warnings: {len(warnings)}.\n\n")
    f.write("## Sources\n\n- Bhagavad Gita: K. T. Telang, 1882 (Sacred Books of the East, vol. 8). " + TELANG_URL + "\n"
            "- Ramayana: Manmatha Nath Dutt, 1891-94. Project Gutenberg #57265, #57826, #60188, #62496.\n\n")
    f.write("## What the automation proves, and what it does not\n\n")
    f.write("Proven by script: every quote's text is a verbatim substring of the parsed public-domain source "
            "(for Telang, after the reviewed OCR corrections in `Content/telang_ocr_corrections.tsv` and the plain name "
            "spellings in `Scripts/content/telang_text.py`), and every Gita word is confirmed by a second, independent OCR "
            "reading; every record has its citation, translator, edition, licence evidence and classification; no duplicates "
            "or near-duplicates; lengths are within limits.\n\n")
    f.write("Editorial meanings are Bodh's own plain-English readings (`Content/meanings_*.tsv`), not scripture, and the app labels them so.\n\nNeeds a human reviewer: (0) the editorial meanings; (1) that each excerpt is fair to its context; speakers and listeners were read from "
            "the surrounding text; (2) Telang prints no verse numbers, so each Gita quote's verse was assigned by hand from "
            "the running heads of the 1882 pages and a comparison with a numbered translation; (3) the Sanskrit comes from "
            "Wikisource for the cited verse; (4) Dutt's section numbers follow his own edition, not the Baroda critical "
            "edition. Proper names are given in plain spelling (Arjuna, Pritha) where Telang uses diacritics.\n\n")
    if warnings: f.write("## Warnings\n\n" + "\n".join(f"- {w}" for w in warnings) + "\n\n")
    if errors: f.write("## Errors\n\n" + "\n".join(f"- {e}" for e in errors) + "\n\n")
    f.write("## Records\n\n| ID | Citation | Speaker | Words | Classification | Text |\n|---|---|---|---|---|---|\n")
    for r in records:
        cit = (f"BG {r['chapter']}.{r['verseStart']}" + (f"–{r['verseEnd']}" if r['verseEnd'] != r['verseStart'] else "")
               if r["scripture"] == "bhagavadGita" else f"{r['kanda']}, Dutt section {r['sarga']}")
        f.write(f"| {r['id']} | {cit} | {r['speaker'] or 'Narrator'} | {r['wordCount']} | {r['quoteClassification']} | {r['shortText'].replace('|','/')} |\n")
print(f"quotes={len(records)} gita={g} ramayana={rm} errors={len(errors)} warnings={len(warnings)}")
for e in errors: print("ERROR", e)
for w in warnings: print("WARN", w)
sys.exit(1 if errors else 0)
