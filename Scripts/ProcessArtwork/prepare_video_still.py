"""Crops an approved 1024 x 1536 still to 9:16 for Google Vids (x 80-944, scaled to 1080 x 1920),
so Vids does not add black bars. Phones later show about x 158-866 of the original still.

    python3 Scripts/ProcessArtwork/prepare_video_still.py Artwork/Approved/03_dancing_peacock/peacock_still.png
"""
import pathlib, sys
from PIL import Image

src = pathlib.Path(sys.argv[1])
im = Image.open(src).convert("RGB")
if im.size != (1024, 1536):
    im = im.resize((1024, 1536), Image.LANCZOS)
out = src.with_name(src.stem.replace("_still", "").replace("_concept", "") + "_for_video_9x16.png")
im.crop((80, 0, 944, 1536)).resize((1080, 1920), Image.LANCZOS).save(out, optimize=True)
print(out)
