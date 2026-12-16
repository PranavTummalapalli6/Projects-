"""Prepares the Royal Elephant runtime layers from the supplied ChatGPT images (Pillow only).

    python3 Scripts/ProcessArtwork/prepare_royal_elephant.py

Inputs (Artwork/Generated/01_royal_elephant/), the original PNG if present, otherwise the chat copy:
  elephant_background.png  clean plate: the scene without the trunk (tusks kept)
  elephant_trunk.png       trunk alone, transparent

What it does, and why (measured on the supplied images, 12 Dec 2026):
  * The trunk was drawn larger and more slender than the head it joins, so it is scaled
    non-uniformly (x 0.44, y 0.33) to match the snout width (~45 px) and to end at the
    foot line, as in the approved master.
  * Its flat top edge (with a light glow) is cut off and the new top is feathered over
    22 px, so it blends into the snout with no visible seam.
  * The tusks sit in front of the trunk root, so they are copied out of the clean plate
    into their own front layer (ivory colour mask near the snout).
  * The plate's painted ear is kept: the separately generated ear is a different drawing,
    so swaying it would reveal the painted one underneath. No ear motion for now.
Outputs (Artwork/Processed/01_royal_elephant/): elephant_background.png, elephant_trunk.png,
elephant_tusks.png and 01_royal_elephant.layers.json (positions and the trunk pivot in canvas px).
"""
import json, pathlib
from PIL import Image, ImageChops, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
GEN = ROOT / "Artwork/Generated/01_royal_elephant"
OUT = ROOT / "Artwork/Processed/01_royal_elephant"
TRUNK_SCALE = (0.44, 0.33)
TRUNK_ROOT = (748, 1028)          # where the trunk's top centre meets the snout on the plate
TUSK_BOX = (700, 1030, 830, 1110)
FEATHER = 22


def pick(name):
    for n in (f"{name}.png", f"{name}_chat_copy.png"):
        if (GEN / n).exists():
            return GEN / n
    raise SystemExit(f"missing {name}.png in {GEN}")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bg_src, tr_src = pick("elephant_background"), pick("elephant_trunk")
    bg = Image.open(bg_src).convert("RGBA")
    assert bg.size == (1024, 1536), bg.size
    bg.convert("RGB").save(OUT / "elephant_background.png", optimize=True)
    bg.convert("RGB").save(OUT / "elephant_background.jpg", quality=90, optimize=True, progressive=True)  # runtime copy

    tr = Image.open(tr_src).convert("RGBA")
    a = tr.getchannel("A").point(lambda v: 0 if v < 40 else v)
    tr.putalpha(a)
    tr = tr.crop(a.getbbox())
    tr = tr.crop((0, 18, tr.width, tr.height))
    tr = tr.resize((round(tr.width * TRUNK_SCALE[0]), round(tr.height * TRUNK_SCALE[1])), Image.LANCZOS)
    row = [x for x in range(tr.width) if tr.getpixel((x, 2))[3] > 60]
    top_cx = (row[0] + row[-1]) // 2
    al = tr.getchannel("A")
    fade = Image.linear_gradient("L").resize((tr.width, FEATHER))
    al.paste(ImageChops.multiply(al.crop((0, 0, tr.width, FEATHER)), fade), (0, 0))
    tr.putalpha(al)
    tr.save(OUT / "elephant_trunk.png", optimize=True)

    mask = Image.new("L", bg.size, 0)
    bp, mp = bg.load(), mask.load()
    x0, y0, x1, y1 = TUSK_BOX
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, _ = bp[x, y]
            if r > 170 and g > 160 and b > 130 and r - b < 70:
                mp[x, y] = 255
    mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    tusks = bg.copy()
    tusks.putalpha(mask)
    box = mask.getbbox()
    tusks.crop(box).save(OUT / "elephant_tusks.png", optimize=True)

    layers = {
        "canvas": [1024, 1536],
        "sources": {"background": bg_src.name, "trunk": tr_src.name},
        "background": {"file": "elephant_background.png", "x": 0, "y": 0, "width": 1024, "height": 1536},
        "trunk": {"file": "elephant_trunk.png", "width": tr.width, "height": tr.height,
                  "pivot": list(TRUNK_ROOT), "pivot_in_image": [top_cx, 0],
                  "x": TRUNK_ROOT[0] - top_cx, "y": TRUNK_ROOT[1], "scale_applied": list(TRUNK_SCALE)},
        "tusks": {"file": "elephant_tusks.png", "x": box[0], "y": box[1], "width": box[2] - box[0], "height": box[3] - box[1]},
        "ear": "not used: the separate ear drawing does not match the plate's painted ear",
    }
    (OUT / "01_royal_elephant.layers.json").write_text(json.dumps(layers, indent=2) + "\n")
    print(json.dumps(layers, indent=2))


if __name__ == "__main__":
    main()
