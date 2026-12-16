"""Prepares ChatGPT artwork for Rive using Pillow only (free).

    python3 Scripts/ProcessArtwork/process_artwork.py 01_royal_elephant

For every PNG in Artwork/Generated/<slug>/:
  1. Checks the canvas size (1024 x 1536) and converts to RGBA.
  2. Components (not *_concept / *_background*): if the background is flat magenta #FF00FF,
     keys it out to transparency with a soft edge and removes the magenta fringe (despill).
  3. Trims transparent margins (keeping 2 px), and records the offset of the trimmed layer on
     the canvas, so Rive can place it exactly where it was in the master.
  4. Writes the processed layer to Artwork/Processed/<slug>/ plus <slug>.layers.json, and an
     edge-check sheet (<name>_edges.png) showing the layer over dark, light, brand and checker
     backgrounds for the halo review the brief asks for.
Nothing is ever written to Approved/: approval is the owner's decision.
"""
import json, pathlib, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
CANVAS = (1024, 1536)
MAGENTA = (255, 0, 255)
OPAQUE_KINDS = ("_concept", "_background", "_sky")


def is_opaque_kind(name):
    return any(k in name for k in OPAQUE_KINDS)


def magenta_fraction(img):
    rgb = img.convert("RGB")
    small = rgb.resize((128, 192))
    px = list(small.getdata())
    near = sum(1 for r, g, b in px if r > 220 and g < 60 and b > 220)
    return near / len(px)


def key_magenta(img, tolerance=90, feather=1.2):
    """Flat-magenta background to alpha, with soft edges and fringe removal."""
    rgb = img.convert("RGB")
    r, g, b = rgb.split()
    # distance from magenta: how much green there is and how far red/blue fall below 255
    dist = ImageChops.add(ImageChops.add(g, ImageChops.invert(r)), ImageChops.invert(b))
    alpha = dist.point(lambda d: 0 if d < tolerance * 0.35 else (255 if d > tolerance else int(255 * (d - tolerance * 0.35) / (tolerance * 0.65))))
    if feather:
        alpha = alpha.filter(ImageFilter.GaussianBlur(feather))
    # despill: pull red and blue down towards green where they exceed it (magenta cast on edges)
    px = rgb.load(); a = alpha.load()
    w, h = rgb.size
    for y in range(h):
        for x in range(w):
            if 0 < a[x, y] < 255:
                rr, gg, bb = px[x, y]
                m = min(rr, bb)
                if m > gg:
                    spill = m - gg
                    px[x, y] = (rr - spill, gg, bb - spill)
    out = rgb.convert("RGBA"); out.putalpha(alpha)
    return out


def trim(img, pad=2):
    bbox = img.getchannel("A").getbbox()
    if not bbox:
        return img, (0, 0)
    x0, y0, x1, y1 = bbox
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
    x1, y1 = min(img.width, x1 + pad), min(img.height, y1 + pad)
    return img.crop((x0, y0, x1, y1)), (x0, y0)


def edge_sheet(layer):
    bgs = [(24, 24, 24), (245, 234, 214), (24, 62, 54), None]
    w, h = layer.size
    scale = min(1.0, 300 / max(w, h))
    tw, th = max(1, int(w * scale)), max(1, int(h * scale))
    small = layer.resize((tw, th))
    sheet = Image.new("RGB", (tw * 4 + 30, th + 10), (128, 128, 128))
    for i, bg in enumerate(bgs):
        if bg is None:
            tile = Image.new("RGB", (tw, th), (200, 200, 200)); d = ImageDraw.Draw(tile)
            for yy in range(0, th, 16):
                for xx in range(0, tw, 16):
                    if (xx // 16 + yy // 16) % 2: d.rectangle((xx, yy, xx + 15, yy + 15), fill=(150, 150, 150))
        else:
            tile = Image.new("RGB", (tw, th), bg)
        tile.paste(small, (0, 0), small)
        sheet.paste(tile, (5 + i * (tw + 7), 5))
    return sheet


def process(slug):
    src = ROOT / "Artwork/Generated" / slug
    dst = ROOT / "Artwork/Processed" / slug
    dst.mkdir(parents=True, exist_ok=True)
    report, layers = [], {}
    for f in sorted(src.glob("*.png")):
        img = Image.open(f)
        steps = []
        if img.size != CANVAS:
            report.append(f"{f.name}: canvas {img.size}, expected {CANVAS} (re-request at {CANVAS[0]} x {CANVAS[1]})")
            continue
        img = img.convert("RGBA")
        if is_opaque_kind(f.stem):
            img.save(dst / f.name, optimize=True)
            steps.append("converted to RGBA, saved full canvas")
            layers[f.stem] = {"file": f.name, "x": 0, "y": 0, "width": img.width, "height": img.height, "steps": steps}
            continue
        alpha_min = img.getchannel("A").getextrema()[0]
        if alpha_min == 255:
            frac = magenta_fraction(img)
            if frac < 0.05:
                report.append(f"{f.name}: no transparency and no magenta background; re-request with a transparent or #FF00FF background")
                continue
            img = key_magenta(img); steps.append(f"keyed magenta background ({frac:.0%} of the canvas)")
        layer, (ox, oy) = trim(img)
        steps.append(f"trimmed to {layer.width} x {layer.height} at ({ox}, {oy})")
        layer.save(dst / f.name, optimize=True)
        edge_sheet(layer).save(dst / f"{f.stem}_edges.png")
        layers[f.stem] = {"file": f.name, "x": ox, "y": oy, "width": layer.width, "height": layer.height, "steps": steps}
    (dst / f"{slug}.layers.json").write_text(json.dumps(layers, indent=2) + "\n")
    for line in report:
        print("NEEDS ATTENTION:", line)
    print(f"processed {len(layers)} layer(s) into {dst.relative_to(ROOT)}")
    return layers, report


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    process(sys.argv[1])
