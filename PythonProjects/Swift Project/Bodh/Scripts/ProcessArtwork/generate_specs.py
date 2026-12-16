"""Generates the 24 artwork specifications, the copy-paste prompt files and the asset manifest.

    python3 Scripts/ProcessArtwork/generate_specs.py

Writes:
  Artwork/Specifications/NN_Name.md         one spec per reveal
  Artwork/GenerationPrompts/NN_slug.md       just the prompts, in the order to paste them
  docs/ART_ASSET_MANIFEST.json               provenance + status per asset (existing statuses kept)
"""
import json, pathlib, re, sys, datetime
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from reveal_art_directions import REVEALS, CANVAS, ACTION_SAFE_X

ROOT = pathlib.Path(__file__).resolve().parents[2]
W, H = CANVAS
AX0, AX1 = ACTION_SAFE_X

NEVER = ("any text, letters, numerals or script-like marks; scripture or quotations; captions; placeholder lettering; "
         "signatures; watermarks; logos; app interface elements or buttons; borders or frames around the whole image; "
         "neon colours; glitter or sparkle overlays; lens flares; photographic realism; 3D-render look; cartoon, "
         "clip-art or emoji style; generic fantasy AI aesthetics")


def resource(kind):
    return re.sub(r"([A-Z])", lambda m: "_" + m.group(1).lower(), kind)


def spec_name(r):
    title = r["title"].replace("'", "")
    return f"{r['n']:02d}_" + "".join(w[:1].upper() + w[1:] for w in re.split(r"[^A-Za-z0-9]+", title) if w)


def slug(r):
    return f"{r['n']:02d}_{resource(r['kind'])}"


def master_prompt(r):
    x0, y0, x1, y1 = r["text_area"]
    pal = ", ".join(f"{n} {h}" for n, h in r["palette"])
    comp = " ".join(r["composition"])
    avoid = "; ".join(r["avoid"])
    return (f"Create a vertical portrait illustration exactly {W} x {H} pixels for a premium meditation app's daily reveal "
            f"(it will be animated later, so keep shapes clean and separable).\n\n"
            f"STYLE: an original painting in the tradition of {r['tradition']}. {r['inspiration']} "
            f"It must look like a professionally commissioned hand-painted work with fine brushwork, deliberate composition, "
            f"sophisticated colour, natural depth and a strong focal point — not stock art.\n\n"
            f"SUBJECT: {r['direction']}\n\n"
            f"COMPOSITION (approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the {W} x {H} canvas): {comp}\n\n"
            f"KEEP CLEAR: the rectangle from x {x0} to {x1} and y {y0} to {y1} must stay calm and low in detail "
            f"(a soft continuous ground) because the app will place text there later. Do not put any text there yourself. "
            f"Keep every important element between x {AX0} and x {AX1}; the outer {AX0} px on each side may be cropped on phones, "
            f"so fill them only with continuing background.\n\n"
            f"PALETTE: {pal}. Traditional, slightly muted pigments; never oversaturated.\n"
            f"LIGHT: soft and consistent from the upper left, gentle shadows, no dramatic glow.\n"
            f"PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.\n\n"
            f"DO NOT INCLUDE: {NEVER}; {avoid}.")


def component_prompt(r, c):
    suffix, what, pivot, movement, extra = c
    fname = f"{r['prefix']}_{suffix}.png"
    if suffix == "background":
        body = (f"Using the uploaded image (the approved Bodh '{r['title']}' master concept) as the exact reference, produce the SAME image "
                f"at the same size ({W} x {H}) with these changes only: {what} {extra} Keep every other pixel identical in position, "
                f"scale, colour and brushwork. The result must look complete and natural with nothing missing.")
    else:
        body = (f"Using the uploaded image (the approved Bodh '{r['title']}' master concept) as the exact reference, produce a new image of the "
                f"same size ({W} x {H}) that contains ONLY this element: {what} Keep it in exactly the same position, scale, angle, "
                f"colours, line weight and brushwork as in the reference. {extra} Everything else must be fully transparent. "
                f"If a transparent background is not possible, fill everything else with flat pure magenta #FF00FF (no gradient, "
                f"no shadow, no texture) so it can be removed. Do not restyle, simplify, add or remove details.")
    return fname, body + f"\n\nDO NOT INCLUDE: {NEVER}."


def spec_md(r):
    s, x0y = slug(r), r["text_area"]
    x0, y0, x1, y1 = x0y
    L = [f"# {r['n']:02d} — {r['title']}", "",
         f"Identifier `{s}` · RevealKind `.{r['kind']}` · Rive file `{resource(r['kind'])}.riv`, artboard "
         f"`{r['kind'][0].upper() + r['kind'][1:]}`, view model `RevealVM`, state machine `Reveal`.", "",
         "Status lives in `docs/ANIMATION_PROGRESS.md` and `docs/ART_ASSET_MANIFEST.json`, not here.", "",
         "## Artistic tradition", "", r["tradition"], "",
         "## Historical and cultural inspiration", "", r["inspiration"], "",
         "## Creative direction", "", r["direction"], "",
         "## Colour palette", "", "| Role | Hex |", "|---|---|", *[f"| {n} | `{h}` |" for n, h in r["palette"]], "",
         "## Composition (canvas pixels)", "",
         f"Canvas {W} x {H} (portrait, 2:3). Action-safe column x {AX0}-{AX1}: phones crop the sides under cover fit.", "",
         *[f"- {c}" for c in r["composition"]], "",
         "## Safe text area", "",
         f"x {x0}-{x1}, y {y0}-{y1} ({x1 - x0} x {y1 - y0} px), centre ({(x0 + x1) // 2}, {(y0 + y1) // 2}). "
         "Calm, low-detail ground in every asset. The quote is native SwiftUI text drawn over this area after the reveal; "
         "the artwork never contains words.", "",
         "## Interaction", "", r["interaction"] + " Every reveal also has a Reveal button and Skip.", "",
         "## Intended animation behaviour", "", *[f"- {b}" for b in r["behaviour"]], "",
         "## Camera and orientation", "", "Single fixed viewpoint as in the master concept; no camera moves beyond tilt parallax of up to 24 px.", "",
         "## Assets", "",
         "Tier 1 is generated first and approved before anything else is requested. Tier 2 components are edits of the approved "
         f"master on the same {W} x {H} canvas, so they line up by construction; the processing script trims them and records "
         "their offset. Tier 3 effects are built in Rive and never requested as images.", "",
         "| File | Tier | Content | Transparency | Pivot (canvas px) | Movement |", "|---|---|---|---|---|---|",
         f"| `{r['prefix']}_concept.png` | 1 | Master concept, the full scene | Opaque | — | Reference only; not shipped |"]
    for c in r["components"]:
        suffix, what, pivot, movement, _ = c
        transp = "Opaque" if suffix.startswith("background") or suffix in ("sky",) else "Transparent"
        piv = f"({pivot[0]}, {pivot[1]})" if pivot else "—"
        L.append(f"| `{r['prefix']}_{suffix}.png` | 2 | {what} | {transp} | {piv} | {movement} |")
    L += ["", "Programmatic (Tier 3, Rive or SwiftUI): " + "; ".join(r["effects"]) + ".", "",
          "## Layer order (front to back)", "",
          *[f"{i + 1}. `{r['prefix']}_{c[0]}`" for i, c in enumerate(reversed(r["components"]))],
          "", "Programmatic effects sit between the layers they interact with.", "",
          "## Anchor points and pivots", "",
          "Pivots are listed in the asset table in canvas pixels. In Rive each component is placed at its recorded offset and its "
          "origin moved to the pivot. Movable parts include extra overlap (about 40 px) under the part they join, so no seam or "
          "hole shows at full rotation.", "",
          "## Required visual consistency", "",
          "Same scale, viewpoint, light direction, line weight, palette and decorative details as the approved master. "
          "`validate_assets.py` compares every component's pixels with the master at the same position and flags drift.", "",
          "## ChatGPT prompts", "",
          "Paste each prompt into a new ChatGPT image conversation. Save the result with the exact filename into "
          f"`Artwork/Generated/{s}/`.", "",
          f"### Step 1 — master concept → `{r['prefix']}_concept.png`", "", "No reference image. Ask for portrait orientation if offered.", "",
          "```text", master_prompt(r), "```", "",
          "Stop here. Send the image back for review; components are requested only after the master is approved.", ""]
    for i, c in enumerate(r["components"]):
        fname, p = component_prompt(r, c)
        L += [f"### Step {i + 2} — `{fname}`", "", "Upload the approved master concept with this prompt (same conversation is best).", "",
              "```text", p, "```", ""]
    L += ["## Reference image usage", "",
          f"- Steps 2 onward: upload `Artwork/Approved/{s}/{r['prefix']}_concept.png` (the approved master) as the reference.",
          "- Never upload photographs or other artists' work as references; they are not cleared for reuse.",
          "- If a component drifts from the master, use the correction prompt below in the same conversation.", "",
          "### Correction prompt (when a component does not match)", "", "```text",
          "This element does not match the uploaded reference exactly. Redo it so its outline, colours, line weight, scale and "
          f"position on the {W} x {H} canvas are identical to the same element in the reference. Keep the background transparent "
          "(or flat #FF00FF). No text, no watermark, no border.", "```", "",
          "## Acceptance criteria", "",
          f"- Master: {W} x {H} PNG; no text, letters or watermark anywhere; subject inside x {AX0}-{AX1}; safe text area calm; "
          "palette and tradition as above; reads clearly at phone size; the owner approves it.",
          "- Components: same canvas size; transparent or flat #FF00FF background; clean edges with no halo on dark and light "
          "backgrounds; mean colour difference from the master under the validator's threshold; overlap at joints present.",
          "- Clean plates: nothing missing or smeared where the moved parts were.",
          "- `python3 Scripts/ValidateAssets/validate_assets.py " + s + "` passes.", ""]
    return "\n".join(L)


def prompts_md(r):
    s = slug(r)
    L = [f"# {r['title']} — prompts in order", "", f"Save every image into `Artwork/Generated/{s}/` with the exact filename.", "",
         f"## 1. `{r['prefix']}_concept.png` (no reference image)", "", "```text", master_prompt(r), "```", "",
         "Stop and send it for review before continuing.", ""]
    for i, c in enumerate(r["components"]):
        fname, p = component_prompt(r, c)
        L += [f"## {i + 2}. `{fname}` (upload the approved concept)", "", "```text", p, "```", ""]
    return "\n".join(L)


def manifest(old):
    out = {"schema": 1, "canvas": [W, H], "action_safe_x": [AX0, AX1],
           "notes": "Provenance and approval per asset. Statuses: planned, requested, supplied, processed, validated, "
                    "needs_correction, approved. Only 'approved' assets may ship.",
           "reveals": []}
    prev = {r["slug"]: r for r in old.get("reveals", [])}
    for r in REVEALS:
        s = slug(r)
        p = prev.get(s, {})
        passets = {a["file"]: a for a in p.get("assets", [])}
        assets = []
        for suffix, tier, what in [("concept", 1, "Master concept")] + [(c[0], 2, c[1]) for c in r["components"]]:
            f = f"{r['prefix']}_{suffix}.png"
            a = passets.get(f, {})
            assets.append({
                "id": f"{s}/{r['prefix']}_{suffix}", "file": f, "tier": tier, "description": what,
                "status": a.get("status", "planned"),
                "source": a.get("source", "ChatGPT image generation (owner's account), from the prompt in the spec"),
                "generation_date": a.get("generation_date"),
                "prompt_ref": f"Artwork/Specifications/{spec_name(r)}.md",
                "reference_images": a.get("reference_images", [] if tier == 1 else [f"{r['prefix']}_concept.png (approved)"]),
                "external_licensing": a.get("external_licensing", "None: original AI-generated artwork; review OpenAI's terms for the account used."),
                "processing_steps": a.get("processing_steps", []),
                "approval": a.get("approval", "not_approved"),
            })
        out["reveals"].append({"n": r["n"], "slug": s, "kind": r["kind"], "title": r["title"], "tradition": r["tradition"],
                               "spec": f"Artwork/Specifications/{spec_name(r)}.md", "assets": assets})
    return out


def main():
    (ROOT / "Artwork/Specifications").mkdir(parents=True, exist_ok=True)
    (ROOT / "Artwork/GenerationPrompts").mkdir(parents=True, exist_ok=True)
    for r in REVEALS:
        (ROOT / f"Artwork/Specifications/{spec_name(r)}.md").write_text(spec_md(r))
        (ROOT / f"Artwork/GenerationPrompts/{slug(r)}.md").write_text(prompts_md(r))
        for sub in ("Generated", "Processed", "Approved"):
            d = ROOT / f"Artwork/{sub}/{slug(r)}"
            d.mkdir(parents=True, exist_ok=True)
            (d / ".gitkeep").touch()
    mpath = ROOT / "docs/ART_ASSET_MANIFEST.json"
    old = json.loads(mpath.read_text()) if mpath.exists() else {}
    mpath.write_text(json.dumps(manifest(old), indent=2) + "\n")
    print(f"wrote {len(REVEALS)} specs, prompt files and {mpath.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
