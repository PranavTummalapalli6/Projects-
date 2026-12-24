"""contact_sheet.py OUT COLS HEIGHT files... — labelled thumbnails for eyeballing results."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps
out, cols, h, files = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
w = int(h * 0.62); rows = -(-len(files) // cols)
S = Image.new("RGB", (cols * w, rows * (h + 14)), "#F2EFE8"); d = ImageDraw.Draw(S)
for i, f in enumerate(files):
    im = Image.open(f); im = ImageOps.exif_transpose(im).convert("RGBA"); im.thumbnail((w - 4, h))
    x, y = i % cols * w, i // cols * (h + 14)
    S.paste(im, (x, y + 13), im); d.text((x + 2, y), Path(f).stem[:26], fill="#222620")
S.save(out)
