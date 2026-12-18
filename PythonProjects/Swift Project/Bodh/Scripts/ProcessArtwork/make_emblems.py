"""Crops each reveal's painting around its main subject into a small square badge
(Packages/BodhKit/Sources/BodhKit/Resources/Emblems/emblem_<kind>.jpg). The app masks it to a circle.
Run: python3 Scripts/ProcessArtwork/make_emblems.py  (needs Pillow)
BOXES: folder -> (raw kind, x0, y0, x1, y1[, pad]): the main object's outline as fractions of the
still's width and height. The badge is the square centred on that outline, `pad` (default 1.10)
times larger, so the object sits in the middle of the round badge. If that square runs past the
painting's left or right side (a mandala that fills the width, an archer at the edge), it is filled with the
painting's own edge colour so the whole circle shows."""
import glob, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Packages/BodhKit/Sources/BodhKit/Resources/Emblems")
PX = 144  # 48 pt at 3x; the largest badge is 46 pt
PAD = 1.10
BOXES = {
    "01_royal_elephant": ("royalElephant", .02, .50, .95, .90),
    "02_banana_leaf": ("bananaLeaf", .00, .45, 1.0, .85),
    "03_dancing_peacock": ("dancingPeacock", .15, .40, .70, .85),
    "04_wisdom_pack": ("wisdomPack", .05, .20, .90, .90),
    "05_blooming_lotus": ("bloomingLotus", .37, .46, .63, .72),
    "06_flute": ("flute", .05, .56, .95, .84),
    "07_bengal_tiger": ("bengalTiger", .35, .47, .85, .66),
    "08_pichwai_cow": ("pichwaiCow", .10, .48, .40, .68, 1.25),
    "09_floating_diya": ("floatingDiya", .10, .64, .88, .80),
    "10_rangoli": ("rangoli", .00, .17, 1.0, .76, 1.04),
    "11_palm_leaf_manuscript": ("palmLeafManuscript", .02, .24, .98, .45),
    "12_monsoon": ("monsoon", .62, .48, 1.0, .72),
    "13_himalayan_sunrise": ("himalayanSunrise", .00, .55, 1.0, .80),
    "14_temple_doors": ("templeDoors", .15, .35, .85, .65),
    "15_stepwell": ("stepwell", .05, .15, .95, .90),
    "16_banyan_tree": ("banyanTree", .25, .60, .75, .98),
    "17_river_journey": ("riverJourney", .00, .55, .70, .92),
    "18_jali_window": ("jaliWindow", .05, .05, .95, .95),
    "19_silk_textile": ("silkTextile", .00, .55, 1.0, .95),
    "20_potters_wheel": ("pottersWheel", .04, .56, .96, .88),
    "21_mango_grove": ("mangoGrove", .52, .80, .78, .97),
    "22_conch_shell": ("conchShell", .20, .64, .90, .86),
    "23_golden_mandala": ("goldenMandala", .00, .19, 1.0, .75, 1.10),
    "24_indian_kite": ("indianKite", .15, .65, .98, .96),
    "25_trishul": ("trishul", .30, .48, .70, .94),
    "26_shield_and_sword": ("shieldAndSword", .00, .50, .98, .94),
    "27_gada": ("gada", .05, .50, .95, .80),
    "28_bow_and_arrow": ("bowAndArrow", .00, .49, .95, .86),
    "29_fish_target": ("fishTarget", .02, .37, .60, .68),
    "30_madhubani_fish": ("madhubaniFish", .00, .62, .85, .86),
    "31_turtle": ("turtle", .00, .58, .88, .84),
    "32_veena": ("veena", .00, .50, .98, .95),
    "33_warli_village": ("warliVillage", .00, .60, .82, .92),
    "34_river_crocodile": ("riverCrocodile", .00, .56, .98, .85),
    "35_spotted_deer": ("spottedDeer", .20, .45, .95, .80),  # 18 Dec: inside the painting, no border strip
    "36_full_moon": ("fullMoon", .28, .05, .90, .28),
    "37_rising_sun": ("risingSun", .22, .67, .80, .84),
}

# Badges cut from something other than the still (owner, 18 Dec 2026): the rangoli still is only the
# chalk outline, so its badge uses the clip's last frame, where the pattern is filled with colour.
SOURCES = {"10_rangoli": "Bodh/Resources/Assets.xcassets/Backdrop_rangoli.imageset/rangoli_backdrop.jpg"}

def source(folder):
    if folder in SOURCES: return os.path.join(ROOT, SOURCES[folder])
    stills = glob.glob(os.path.join(ROOT, "Artwork/Generated", folder, "*still*.png"))
    if stills: return stills[0]
    return glob.glob(os.path.join(ROOT, "Bodh/Resources/Assets.xcassets/Backdrop_royalElephant.imageset/*.jpg"))[0]

os.makedirs(OUT, exist_ok=True)
def edge_colour(im, box):
    """Median colour of the painting's left and right edges beside the object."""
    x0, y0, x1, y1 = box
    strips = [im.crop((0, y0, 8, y1)), im.crop((im.width - 8, y0, im.width, y1))]
    px = sorted(p for st in strips for p in st.getdata())
    return px[len(px) // 2]

for folder, (kind, bx0, by0, bx1, by1, *rest) in BOXES.items():
    im = Image.open(source(folder)).convert("RGB")
    w, h = im.size
    pad = rest[0] if rest else PAD
    cx, cy = (bx0 + bx1) / 2 * w, (by0 + by1) / 2 * h
    s = min(max((bx1 - bx0) * w, (by1 - by0) * h) * pad, h)
    if cx - s / 2 < 0 or cx + s / 2 > w:  # centred square runs past a side: extend it
        m = round(s)
        canvas = Image.new("RGB", (w + 2 * m, h), edge_colour(im, (0, max(0, round(cy - s / 2)), w, min(h, round(cy + s / 2)))))
        canvas.paste(im, (m, 0))
        im, cx, w = canvas, cx + m, canvas.width
    x0 = cx - s / 2; y0 = min(max(cy - s / 2, 0), h - s)
    im.crop((round(x0), round(y0), round(x0 + s), round(y0 + s))).resize((PX, PX), Image.LANCZOS) \
      .save(os.path.join(OUT, f"emblem_{kind}.jpg"), quality=88)
print(f"wrote {len(BOXES)} emblems to {OUT}")
