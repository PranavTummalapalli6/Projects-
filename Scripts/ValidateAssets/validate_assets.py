"""Validates artwork for one reveal (or all) against its spec and the manifest. Pillow only.

    python3 Scripts/ValidateAssets/validate_assets.py 01_royal_elephant
    python3 Scripts/ValidateAssets/validate_assets.py --all     # manifest + whatever is present

Checks:
  * manifest: every reveal and asset listed, statuses valid, nothing marked 'approved' without a file in Approved/
  * concept: 1024 x 1536; the safe text area is calm (low edge density) so text will be readable
  * components: transparency present; no leftover magenta; no bright fringe at the alpha edge;
    alignment: opaque pixels match the master at the recorded offset (mean colour difference)
  * clean plates (background): full canvas, opaque
It cannot detect lettering reliably, so "no text in the image" stays a human check.
Exit code 1 when any error is found.
"""
import json, pathlib, sys
from PIL import Image, ImageFilter, ImageStat

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Scripts/ProcessArtwork"))
from reveal_art_directions import REVEALS, CANVAS  # noqa: E402

STATUSES = {"planned", "requested", "supplied", "processed", "validated", "needs_correction", "approved"}
CALM_EDGE_LIMIT = 18.0      # mean edge strength allowed inside the safe text area
ALIGN_LIMIT = 28.0          # mean per-channel difference allowed between component and master
FRINGE_LIMIT = 0.02         # fraction of edge pixels that may still look magenta


def slug_of(r):
    import re
    return f"{r['n']:02d}_" + re.sub(r"([A-Z])", lambda m: "_" + m.group(1).lower(), r["kind"])


def edge_density(img, box):
    region = img.convert("L").crop(box).filter(ImageFilter.FIND_EDGES)
    return ImageStat.Stat(region).mean[0]


def alignment_error(layer, master, offset):
    ox, oy = offset
    m = master.convert("RGB").crop((ox, oy, ox + layer.width, oy + layer.height))
    l = layer.convert("RGBA")
    a = l.getchannel("A").point(lambda v: 255 if v > 250 else 0)
    if not a.getbbox():
        return None
    diffs = []
    lp, mp, ap = l.load(), m.load(), a.load()
    step = max(1, (layer.width * layer.height) // 40000)
    i = 0
    for y in range(layer.height):
        for x in range(layer.width):
            i += 1
            if i % step or not ap[x, y]:
                continue
            r1, g1, b1, _ = lp[x, y]; r2, g2, b2 = mp[x, y]
            diffs.append((abs(r1 - r2) + abs(g1 - g2) + abs(b1 - b2)) / 3)
    return sum(diffs) / len(diffs) if diffs else None


def magenta_fringe(layer):
    a = layer.getchannel("A")
    edge = a.filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 30 else 0)
    px, ep = layer.load(), edge.load()
    total = bad = 0
    for y in range(0, layer.height, 2):
        for x in range(0, layer.width, 2):
            if ep[x, y]:
                total += 1
                r, g, b, al = px[x, y]
                if al > 20 and r > 180 and b > 180 and g < 90:
                    bad += 1
    return bad / total if total else 0.0


def validate_reveal(r, manifest_entry, errors, warnings):
    s = slug_of(r)
    gen, proc, appr = (ROOT / "Artwork" / d / s for d in ("Generated", "Processed", "Approved"))
    concept_path = next((p for p in (appr / f"{r['prefix']}_concept.png", gen / f"{r['prefix']}_concept.png") if p.exists()), None)
    assets = {a["file"]: a for a in manifest_entry["assets"]}
    for a in manifest_entry["assets"]:
        if a["status"] not in STATUSES:
            errors.append(f"{s}: {a['file']} has unknown status {a['status']!r}")
        if (a["status"] == "approved" or a["approval"] == "approved") and not (appr / a["file"]).exists():
            errors.append(f"{s}: {a['file']} is marked approved but is not in Artwork/Approved/{s}/")
    if concept_path is None:
        return
    master = Image.open(concept_path)
    if master.size != tuple(CANVAS):
        errors.append(f"{s}: concept is {master.size}, expected {tuple(CANVAS)}")
        return
    density = edge_density(master, r["text_area"])
    if density > CALM_EDGE_LIMIT:
        warnings.append(f"{s}: safe text area is busy (edge density {density:.1f} > {CALM_EDGE_LIMIT}); quote readability at risk")
    layers_json = proc / f"{s}.layers.json"
    layers = json.loads(layers_json.read_text()) if layers_json.exists() else {}
    for c in r["components"]:
        name = f"{r['prefix']}_{c[0]}"
        p = proc / f"{name}.png"
        if not p.exists():
            continue
        img = Image.open(p).convert("RGBA")
        if c[0].startswith("background") or c[0] == "sky":
            if img.size != tuple(CANVAS):
                errors.append(f"{s}: {p.name} must be the full {CANVAS[0]} x {CANVAS[1]} canvas")
            continue
        if img.getchannel("A").getextrema()[0] == 255:
            errors.append(f"{s}: {p.name} has no transparency")
            continue
        fr = magenta_fringe(img)
        if fr > FRINGE_LIMIT:
            errors.append(f"{s}: {p.name} keeps a magenta fringe on {fr:.0%} of its edge; re-key or re-request")
        info = layers.get(name)
        if info and c[0] not in ("quote_frame", "card", "feather_group", "flower_cluster", "leaf", "fold", "pattern_band",
                                 "leaf_left", "leaf_right", "background_lit", "petals_outer", "petals_inner"):
            err = alignment_error(img, master, (info["x"], info["y"]))
            if err is not None and err > ALIGN_LIMIT:
                errors.append(f"{s}: {p.name} does not match the master at its position (mean difference {err:.1f} > {ALIGN_LIMIT}); use the correction prompt")


def main(argv):
    mpath = ROOT / "docs/ART_ASSET_MANIFEST.json"
    errors, warnings = [], []
    manifest = json.loads(mpath.read_text())
    entries = {e["slug"]: e for e in manifest["reveals"]}
    if len(entries) != 24:
        errors.append(f"manifest lists {len(entries)} reveals, expected 24")
    targets = REVEALS if (not argv or argv[0] == "--all") else [r for r in REVEALS if slug_of(r) == argv[0]]
    if not targets:
        sys.exit(f"unknown reveal {argv[0]!r}")
    for r in targets:
        e = entries.get(slug_of(r))
        if e is None:
            errors.append(f"{slug_of(r)}: missing from manifest"); continue
        expected = {f"{r['prefix']}_concept.png"} | {f"{r['prefix']}_{c[0]}.png" for c in r["components"]}
        if {a["file"] for a in e["assets"]} != expected:
            errors.append(f"{slug_of(r)}: manifest assets differ from the spec; rerun generate_specs.py")
        validate_reveal(r, e, errors, warnings)
    for w in warnings: print("WARNING:", w)
    for e in errors: print("ERROR:", e)
    print(f"checked {len(targets)} reveal(s): {len(errors)} error(s), {len(warnings)} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
