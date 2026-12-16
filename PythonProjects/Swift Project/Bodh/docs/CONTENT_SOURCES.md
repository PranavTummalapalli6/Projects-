# Content sources

Bodh never writes or paraphrases scripture. Every quotation is copied word for word, by script,
from one of two public-domain English translations by Indian scholars, and checked again by
script and by the unit tests. (Version 2026.12.2 replaced the earlier Besant and Griffith
library; those scripts and pick lists are kept for reference only.)

## Bhagavad Gita — Kashinath Trimbak Telang (1882)

* **Work:** *The Bhagavadgîtâ, with the Sanatsugâtîya and the Anugîtâ*, translated by K. T. Telang,
  Sacred Books of the East vol. 8, ed. F. Max Müller, Clarendon Press, Oxford, 1882.
* **Rights:** Public domain. Telang died in 1893 (public domain in life+60 countries such as India,
  and in life+70 countries); published 1882 (public domain in the United States).
* **Text used:** the scan of the 1882 edition on the Internet Archive,
  https://archive.org/details/bhagavadgtwithsa00tela (downloaded to `Scripts/sources/telang_gita/`:
  the archive's OCR text and the PDF scan). The sacred-texts.com transcription was **not** used
  (it is licensed for non-commercial use only).
* **Two readings:** the archive's OCR is the main reading. Apple Vision OCR of the same scan
  (`Scripts/content/ocr_pdf_pages.swift`) is a second, independent reading; the build fails if any
  word of a Gita quote is not confirmed by it.
* **Corrections:** OCR slips in quoted passages were fixed only after checking the page image; each
  is listed with its scan page in `Content/telang_ocr_corrections.tsv`. Telang's diacritic name
  spellings, which the OCR garbles, are given plainly (Arjuna, Pritha, Dhananjaya, Brahmana);
  the mapping is in `Scripts/content/telang_text.py`.
* **Verse numbers:** Telang prints running prose without verse numbers. Each quote's verse was
  assigned by hand from the running heads of the 1882 pages ("CHAPTER II, 27.") and a comparison
  with a numbered translation (`Scripts/content/align_telang_verses.py` helps but is not trusted).
* **Sanskrit:** the Wikisource Devanagari of the cited verse (from the earlier Besant source data).
  One quote (3.42) has no Sanskrit there and is shown without it. Not yet proof-read.

## Valmiki Ramayana — Manmatha Nath Dutt (1891–1894)

* **Work:** *The Ramayana, translated into English prose from the original Sanskrit of Valmiki*,
  edited and published by Manmatha Nath Dutt, Deva Press, Calcutta, 1891–1894 (4 volumes as
  transcribed: Bala and Ayodhya; Aranya, Kishkindha and Sundara; Yuddha; Uttara).
* **Rights:** Public domain. Dutt died in 1912; published 1891–1894.
* **Text used:** Project Gutenberg eBooks #57265, #57826, #60188 and #62496, stored in
  `Scripts/sources/dutt_ramayana/`. `Scripts/content/parse_dutt_ramayana.py` splits them into
  654 numbered sections across all seven kandas. Sections whose printed numbers are out of
  sequence are flagged and never quoted.
* **Citations:** Kanda and Dutt's section number, for example *Valmiki Ramayana, Ayodhya Kanda,
  section CIX in Dutt's numbering*. His numbering can differ from the Baroda critical edition.

## Pipeline

1. Parse: `Scripts/content/parse_telang_gita.py` (both OCR readings) and
   `Scripts/content/parse_dutt_ramayana.py` write JSON to `Scripts/build/` (git-ignored).
2. A person chose the passages: `Content/telang_gita_picks.tsv` (140) and
   `Content/dutt_ramayana_picks.tsv` (226), with speaker, listener and themes. Speakers were
   checked by reading the text before each pick (`check_dutt_picks.py -v`).
3. `Scripts/content/check_telang_picks.py` and `Scripts/content/check_dutt_picks.py` check the picks.
4. `Scripts/build_quotes.py` copies the text from the parsed sources and fails on: text not found
   verbatim, a Gita word the second reading does not confirm, missing fields, duplicates,
   near-duplicates (word overlap above 80%), or length outside 6–45 words. It writes the bundled
   `quotes.json` and `Content/VERIFICATION_REPORT.md`.
5. `Scripts/build_quotes_sql.py` writes the server's list of valid quote IDs.

## Excerpts and classification

A quote that is a whole sentence is `verbatimTranslation`. A quote cut from a longer sentence is
`verbatimExcerpt` and is shown with "…" where it was cut; the detail screen shows the whole
sentence. Nothing else is changed: no words added, removed or modernised.
`originalRendering`, `modernParaphrase` and `editorialInterpretation` are reserved and unused.

## Still to do

* **Human review** of the editorial meanings (written 13 Dec 2026, one per quote, in
  `Content/meanings_gita.tsv` and `Content/meanings_ramayana.tsv`; Bodh's own words, shown under
  "Meaning (editorial)", never presented as scripture; the build requires 1–2 sentences each), of each excerpt's fairness to context, the hand-assigned Gita verse numbers,
  and the Sanskrit.
* Transliteration (IAST) is not included.
