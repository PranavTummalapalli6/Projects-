"""Draws every reveal's round badge with its number and title on one sheet for the owner's approval
(Artwork/Badges/badges_for_approval.png). Run after make_emblems.py:
  python3 Scripts/ProcessArtwork/make_badge_sheet.py  (needs Pillow)"""
import os, re
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EMB = os.path.join(ROOT, "Packages/BodhKit/Sources/BodhKit/Resources/Emblems")
src = open(os.path.join(ROOT, "Packages/BodhKit/Sources/BodhKit/RevealKind.swift")).read()
order = re.findall(r"\bcase ([a-zA-Z, ]+?)\s*(?://.*)?\n", src[src.index("enum RevealKind"):src.index("public var title")])
kinds = [k.strip() for line in order for k in line.split(",") if k.strip()]
titles = dict(re.findall(r'case \.(\w+): return "([^"]+)"', src[src.index("public var title"):src.index("public var tradition")]))

COLS, CELL, BADGE, LABEL = 6, 220, 150, 52
rows = (len(kinds) + COLS - 1) // COLS
sheet = Image.new("RGB", (COLS * CELL, 70 + rows * (BADGE + LABEL + 30)), (250, 246, 238))
d = ImageDraw.Draw(sheet)
def font(size):
    for f in ("/System/Library/Fonts/Supplemental/Georgia.ttf", "/System/Library/Fonts/Helvetica.ttc"):
        if os.path.exists(f): return ImageFont.truetype(f, size)
    return ImageFont.load_default()
d.text((sheet.width / 2, 36), f"Bodh reveal badges ({len(kinds)})", fill=(60, 40, 20), font=font(30), anchor="mm")
mask = Image.new("L", (BADGE * 4, BADGE * 4), 0)
ImageDraw.Draw(mask).ellipse((0, 0, BADGE * 4 - 1, BADGE * 4 - 1), fill=255)
mask = mask.resize((BADGE, BADGE), Image.LANCZOS)
for i, k in enumerate(kinds):
    x, y = (i % COLS) * CELL + (CELL - BADGE) // 2, 70 + (i // COLS) * (BADGE + LABEL + 30)
    im = Image.open(os.path.join(EMB, f"emblem_{k}.jpg")).convert("RGB").resize((BADGE, BADGE), Image.LANCZOS)
    d.ellipse((x - 4, y - 4, x + BADGE + 3, y + BADGE + 3), fill=(201, 162, 74))
    sheet.paste(im, (x, y), mask)
    cx = x + BADGE / 2
    d.text((cx, y + BADGE + 18), f"{i + 1}) {titles[k]}", fill=(40, 30, 20), font=font(17), anchor="mm")
    if i >= 35: d.text((cx, y + BADGE + 40), "new", fill=(170, 90, 30), font=font(14), anchor="mm")
out = os.path.join(ROOT, "Artwork/Badges/badges_for_approval.png")
sheet.save(out)
print(f"wrote {len(kinds)} badges to {out}")
