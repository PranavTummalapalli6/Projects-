"""Builds contact_sheet.png from the quality-gate PNGs in a folder (Pillow only)."""
import sys, pathlib
from PIL import Image, ImageDraw
d = pathlib.Path(sys.argv[1])
order = ["progress_000","progress_025","progress_050","progress_075","progress_100",
         "reveal_moment","final","reduced_motion_final","tilt_right"]
imgs = [(n, Image.open(d/f"{n}.png").convert("RGB")) for n in order if (d/f"{n}.png").exists()]
if not imgs: sys.exit("no frames")
tw = 216; th = int(imgs[0][1].height * tw / imgs[0][1].width)
sheet = Image.new("RGB", (tw*len(imgs), th+28), (20,20,20)); dr = ImageDraw.Draw(sheet)
for i,(n,im) in enumerate(imgs):
    sheet.paste(im.resize((tw,th)), (i*tw, 28)); dr.text((i*tw+6, 8), n, fill=(230,220,200))
sheet.save(d/"contact_sheet.png"); print("wrote", d/"contact_sheet.png")
