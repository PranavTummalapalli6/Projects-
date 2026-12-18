"""Video route (decided 12 Dec 2026): each reveal is one still painted in ChatGPT, then animated into a
short clip in Google Vids (Veo, image-to-video, portrait 9:16). The app scrubs the first 2 s with the
gesture, plays the rest, and holds the last frame under the native SwiftUI quote.

Budget: Vids allows 60 s of AI video per account per month, so clips are 6 s (8 s only where the extra
time is essential; none currently is). 23 reveals x 6 s = 138 s, about 2.5 months including retries.

    python3 Scripts/ProcessArtwork/generate_video_prompts.py

Writes Artwork/VideoPrompts/NN_slug.md (still prompt + video prompt) and docs/VIDEO_PROMPTS_INDEX.md.
New stills (decided 12 Dec 2026) are painted by ChatGPT at 9:16 directly and uploaded to Vids as they
are: still_prompt_916() rewrites the canvas's pixel guides as percentages of the 9:16 frame. The three
stills already made (HAVE_STILLS) were 1024 x 1536 and are cropped to 9:16 (x 80-944, scaled to 1080 x 1920) by
Scripts/ProcessArtwork/prepare_video_still.py before upload. Phones then show about the central 82%
of the video's width, i.e. the still's x ~158-866: the same action-safe column as before.
"""
import pathlib
from reveal_art_directions import REVEALS
from generate_specs import master_prompt, slug

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "Artwork/VideoPrompts"
CROP_X0, CROP_W, H = 80, 864, 1536
SECONDS = 6

# kind: (first frame / start state, 0-2 s gesture part, 2-4.5 s reveal, end state, covers_text_area)
BEATS = {
    "bananaLeaf": ("a single great banana leaf folded shut along its midrib, narrow and upright on the sandstone",
                   "the two halves of the leaf slowly open outward from the midrib like a book",
                   "the leaf lies fully open and flat; soft morning light glides across its veins and one dew drop glints",
                   "the open leaf rests still; the smooth centre of the leaf is plain and calm", False),
    "dancingPeacock": ("the peacock standing with its long tail folded and trailing behind it",
                       "the peacock lifts its tail; the feathers begin to rise",
                       "the tail opens into a full symmetrical fan, quivers once and its eyes shimmer; a few petals drift down",
                       "the open fan holds still above the peacock", False),
    "wisdomPack": ("the sealed maroon brocade packet with its gold seal band intact",
                   "the gold seal band along the top peels open from left to right",
                   "warm golden light spills from the opening and a blank ivory card rises out of the packet to face the viewer",
                   "the card rests upright and still; its ivory face is completely blank", False),
    # 05-35: written 13 Dec 2026 for the stills the owner made, so the motion starts from what is really
    # in each picture. Each one builds to a single big moment by about 4 s, then settles.
    "bloomingLotus": ("a single large lotus bud, tightly closed, rising from the night-blue pond among pads, ducks and koi",
                      "the bud trembles, its stem sways and the first outer petal peels back as a ring of ripples races out across the pond",
                      "the lotus bursts open ring after ring of pink petals, its gold centre flares warm, the two ducks turn towards it, "
                      "the koi flick their tails and the bees spiral up from the bloom; every bud around the pond opens in a wave",
                      "the great lotus rests fully open on calm water; ripples fade and the dark water above it is smooth", False),
    "flute": ("the bamboo flute with its peacock feather lying on the moonlit hillside above the stream",
              "the full moon brightens, a thin gold glow runs along the flute from mouthpiece to tip and the peacock feather lifts in a breeze",
              "flowing ribbons of soft gold light pour from each finger hole and sweep up into the night sky in a wide graceful arc; "
              "the white blossoms on the bushes open, the grass bends in a wave and moonlight shimmers down the stream",
              "the light ribbons dissolve into a faint gold haze high in the sky; the flute and feather rest still", False),
    "bengalTiger": ("the tiger crouched behind a dense curtain of patterned Gond leaves, only its eyes showing",
                    "the tiger's eyes open wide and glint; the leaves in front of it shiver",
                    "the leaf curtain sweeps apart to the left and right as the tiger rises, lifts its head proudly and gives a silent roar; "
                    "its dotted stripes ripple down its body and its tail flicks; the trees above sway",
                    "the tiger settles into a calm, watchful pose framed by the leaves; the ivory ground above is clear", True),
    "pichwaiCow": ("the white cow with its garland and red saddle-cloth standing among lotus, kadamba trees and jasmine",
                   "the cow lifts its head, its gold bells swing and glint, and the first kadamba blossoms puff open",
                   "a wave of blooming sweeps up both trees and around the frame: lotus buds open, jasmine bursts into flower and petals "
                   "drift down across the green; the cow's tail swishes and its garland sways",
                   "the blossoms frame the scene in a ring; the cow stands calm and the deep green centre is clear", False),
    "floatingDiya": ("a single unlit terracotta diya on a leaf boat floating on black water; the ghat and temple behind are almost invisible",
                     "a spark catches the wick and a small flame flickers to life, throwing a gold reflection on the water",
                     "the flame grows strong and warm light rolls out across the water in widening rings: the marigolds glow, the lotuses "
                     "open, the far ghat and temple steps light up and a row of tiny lamps flickers on along the steps",
                     "the diya burns steadily in a warm pool of light; the dark water above it is calm", True),
    "rangoli": ("the terracotta floor with only the white kolam dots and the chalk outline of a flower rangoli",
                "the brass lamp's flame flares and coloured powder starts flowing from the bowls in the corner along the outline",
                "colour races around the rangoli: saffron, pink and indigo fill the outer petals one after another in a sweeping "
                "spiral, a puff of powder dust lifts and settles, and the white dots light up like tiny lamps",
                "the finished rangoli lies still and bright with a plain terracotta centre", False),
    "palmLeafManuscript": ("the closed palm-leaf manuscript bundle tied with red cord, resting on deep green cloth",
                           "the red cord loosens, the knot slips undone and the tassels drop",
                           "the painted cover lifts and the palm leaves fan out downward one after another like a cascading deck of cards, "
                           "with a soft golden glow between them; jasmine petals drift in from the branches",
                           "the leaves lie fanned open and still; the green cloth below them is calm and plain", False),
    "monsoon": ("heavy indigo storm clouds and slanting rain over the green hill, the pavilion and the peacock",
                "rain lashes across the scene and a bright gold lightning bolt cracks across the clouds",
                "the peacock throws open its tail in a shimmering fan and dances; the cranes beat their wings and soar across the sky; "
                "the clouds roll apart, the rain thins and the pond fills with ripples and blooming lotuses",
                "the rain stops; the cleared night sky is calm above the hill; the peacock's fan rests open", True),
    "himalayanSunrise": ("layered Himalayan ridges in pre-dawn blue and violet, with mist lying in the valleys",
                         "the snow peaks catch the first pink light, one after another from left to right",
                         "the sun's glow floods over the ridges, turning the sky from violet to rose and gold; the mist rolls and lifts "
                         "out of the valleys, the deodar trees light up and the rhododendrons and blossoms open in the warm light",
                         "the sky is calm and glowing above the sunlit peaks; the mist rests low", False),
    "templeDoors": ("the pair of carved teak temple doors closed, with a thin line of gold light shining through the gap",
                    "the brass rings rattle, the line of light flares brighter and the doors begin to creak open",
                    "the doors swing wide open in one sweep and brilliant warm light pours out through the doorway; rose petals swirl "
                    "out over the threshold and the jasmine on the arch sways",
                    "the doors rest open and the doorway is filled with calm, soft golden light", True),
    "stepwell": ("the deep stepwell seen from above, its terraces and steps in cool morning shadow, the pool dark green",
                 "a beam of sunlight slides over the arch at the top and starts to fall down the terraces",
                 "the light cascades down level after level, lighting the pillars and steps in a rhythm all the way to the bottom; "
                 "the pool flashes gold and ripples spread across it, then the water turns glassy; the jasmine on the arch sways",
                 "the stepwell is warmly lit and still; the pool at the bottom is smooth, deep and dark green with no ripples, "
                 "reflections or glints on it, so light text placed over it reads clearly", False),
    "banyanTree": ("the Madhubani banyan tree with its branches curving round a plain ivory centre, the birds perched",
                   "the aerial roots unfurl downward and new leaves sprout along the branches",
                   "the birds take off together, loop in a circle around the open centre and land back on the branches; the fish "
                   "in the river at the bottom leap and the lotuses open",
                   "the tree frames a calm ivory centre; the birds sit still", False),
    "riverJourney": ("the Kalamkari river winding in an S through fields, with a small boat at the lower bend",
                     "the waves along the river curl and the river starts to flow; the little boat begins to sail",
                     "the boat glides up the whole river around both bends towards the village while the curling waves follow it; "
                     "the trees sway, flowers open along the banks and the fields ripple like wind over grain",
                     "the boat rests by the upper village; the river flows gently around the calm ivory bend", False),
    "jaliWindow": ("the carved sandstone jali window, its lattice glowing faintly with garden light behind it",
                   "sunlight brightens behind the lattice and its star-shaped light pattern sweeps across the sill",
                   "the lattice glows gold and the two halves of the jali slide apart to the sides, flooding the frame with warm "
                   "garden light; the carved vine on the right blooms into stone flowers and the jasmine sways",
                   "the screens rest at the sides; the soft-focus garden in the centre is calm and bright", True),
    "silkTextile": ("the maroon Banarasi silk folded at the top with its long drape hanging below",
                    "a breeze lifts the drape and the gold zari border catches the light",
                    "the folds at the top tumble open one after another and the silk billows and ripples down the frame in a slow "
                    "wave; the gold paisleys shimmer as the light moves over them",
                    "the drape hangs still and smooth with a plain calm maroon centre", True),
    "pottersWheel": ("the plain terracotta pot resting on the still stone wheel in a sunlit courtyard",
                     "the stone wheel starts to spin, faster and faster",
                     "as the wheel whirls, white painted patterns spiral up around the pot from base to rim like magic; dust swirls "
                     "and sunlight flickers through the jasmine, then the wheel slows to a stop",
                     "the decorated pot rests still on the wheel; the warm wall above is plain", False),
    "mangoGrove": ("dense mango branches and ripe fruit filling the frame, a narrow sunlit gap in the middle",
                   "the leaves rustle and a ripe mango swings on its stem",
                   "the branches sweep apart to the left and right, mangoes swaying and a few leaves spinning down, opening onto "
                   "a bright sunlit clearing with warm golden light pouring through",
                   "the branches frame a calm golden clearing in the centre", True),
    "conchShell": ("the white conch with its painted bands resting on calm indigo water",
                   "light spirals around the conch's whorls from the tip to the mouth",
                   "a deep pulse ripples out from the conch: gold-edged waves spread across the whole pond in widening rings and "
                   "the hibiscus and jasmine at the corners open and sway",
                   "the rings fade and the indigo water above the conch is calm", False),
    "goldenMandala": ("the gold-on-indigo mandala with its rings slightly out of line",
                      "the outer rings turn in opposite directions, catching the light",
                      "the rings click into perfect alignment with a bright gold gleam that sweeps around the circle, then the centre "
                      "petals unfold outward like a blooming flower and the corner vines grow and curl",
                      "the mandala rests still and aligned, glowing softly", False),
    "indianKite": ("the pink and saffron kite resting on the rooftop parapet next to its spool, the sky clear and pale",
                   "a gust lifts the kite off the parapet; its ribbons flutter and the spool spins",
                   "the kite soars up into the sky in a swooping climb, its ribbon tail curling in loops; a few more distant kites "
                   "rise over the city and the clouds drift",
                   "the kite floats high and steady in the upper corner; the sky below it is calm", False),
    # New reveals (13 Dec 2026): the owner's stills, not yet in the app.
    "trishul": ("the gold trishul standing on its stepped base beneath the temple arch, the indigo field dark",
                "a line of gold light runs up the shaft from the base to the three prongs and the hanging bells start to swing",
                "the three prongs blaze, a ring of gold light pulses out across the indigo, the lotuses at the base open and the "
                "painted waves roll; the floral border glows as the light passes over it",
                "the glow softens to a warm halo around the prongs; the indigo field above is calm", False),
    "shieldAndSword": ("the gold-studded shield and sheathed sword resting on red velvet under the gold arch",
                    "the sword slides a hand's width out of its scabbard with a flash along the blade",
                    "light glints across the shield's four bosses one after another and the engraved vines glow; the velvet cloth "
                    "ripples and the jewels in the arch flash in turn",
                    "the sword and shield rest still; the green field above is calm", False),
    "gada": ("the golden gada (mace) lying on red velvet under the jewelled arch",
             "the gada's lotus-petal head starts to glow and the bells in the arch swing",
             "a gold shockwave rolls out from the head of the gada across the velvet and up the dark field, the carved lotus "
             "petals catch fire with light one by one and the embroidered lotuses on the cloth open",
             "the gada rests glowing softly; the indigo field above is calm", False),
    "bowAndArrow": ("the carved bow and arrow lying on the patterned red cloth, the parchment above plain",
            "the bowstring tightens and hums, and the arrow lifts and nocks itself on the string",
            "the arrow looses and streaks across the parchment leaving a thin gold trail that curls into the floral vines, "
            "which blossom along its path; the cloth ripples",
            "the bow rests on the cloth; the vines settle and the parchment centre is plain", False),
    # Rewritten 17 Dec 2026 for the owner's v2 painting: Arjuna stands at the lower left already drawing
    # the bow, the fish hangs under a parasol at the top right, its reflection is in the bowl at the bottom.
    "fishTarget": ("Arjuna standing at the lower left, already drawing his bow with the arrow aimed up at the golden fish "
                   "that hangs under the parasol at the top right, the fish's reflection in the water of the lotus bowl below",
                   "the fish begins to turn slowly under the parasol and its reflection turns with it in the bowl; Arjuna "
                   "steadies his aim and the bowstring tightens",
                   "Arjuna looses the arrow: it flies up in a thin gold streak and strikes the fish's eye, the fish stops with a "
                   "small gold flash, the parasol's pearl fringe and tassels swing, the water in the bowl ripples and the "
                   "flowers on the pillars and the shrub on the right open",
                   "Arjuna lowers his bow and stands still, the fish hangs motionless; the plain parchment between Arjuna's "
                   "bow and the right-hand pillar is calm", False),
    "madhubaniFish": ("the orange Madhubani fish among the blue waves and lotuses at the bottom of the frame",
                      "the waves start to roll and the fish flicks its tail",
                      "the fish leaps out of the water in a joyful arc and dives back with a splash of painted spray; the lotuses "
                      "bob and open and the border vines bloom",
                      "the fish swims calmly in the waves; the ivory space above is plain", False),
    "turtle": ("the patterned turtle resting on a rock at the pond's edge under a fruiting tree",
               "the turtle's head and legs ease out of its shell and the berries above swing",
               "the turtle steps off the rock and glides into the pond, painted ripples spreading in neat dotted rings; the "
               "lotuses open, the reeds sway and the tree's leaves rustle",
               "the turtle floats calmly; the ivory ground above is plain", False),
    "veena": ("the gold-inlaid veena resting on maroon silk under the jewelled arch",
              "the veena's strings tremble one after another as if plucked by an unseen hand",
              "rings of gold sound-waves ripple out from the strings across the maroon field, the bells swing, the lotuses "
              "beside the veena open and the silk ripples in time",
              "the strings fall still and the waves fade; the maroon field above is calm", False),
    "warliVillage": ("three Warli women with pots on their heads beside the village well, the sun and huts on the hill",
              "the sun's rays start to turn and the women begin to walk",
              "the women walk in rhythm along the path, swaying, while the well's bucket rises; the trees sprout new leaves, "
              "birds lift from the branches and the sun spins its rays",
              "the women stand still in a row; the red-brown space above them is plain", False),
    "riverCrocodile": ("the dotted crocodile half under the teal river water beside lily pads and a lotus",
                  "the crocodile's eye opens and bubbles rise around its snout",
                  "the crocodile surges forward and turns in a long powerful glide, its back breaking the surface and sending "
                  "dotted ripples curling across the whole river; the reeds sway and the lotus opens",
                  "the crocodile drifts still near the bank; the open water above is calm", True),
    "spottedDeer": ("the golden spotted deer standing among ferns and flowering trees, the sky plain ivory",
             "the deer's ears twitch, it lifts its head and a breeze runs through the ferns",
             "the deer turns its head to look out, then the flowering trees burst into blossom and a gentle shower of petals "
             "swirls across the ivory sky; the ferns ripple around it",
             "the petals settle and the deer stands calm; the ivory space above is plain", False),
}


# The empty space in each still the owner made (13 Dec 2026), measured on the picture:
# (left %, right %, top %, bottom %) of the 9:16 frame. Overrides the planned text_area.
AREA = {
    "bloomingLotus": (15, 85, 12, 44), "flute": (10, 90, 12, 55), "bengalTiger": (22, 78, 8, 40),
    "pichwaiCow": (22, 78, 15, 48), "floatingDiya": (10, 90, 28, 62), "rangoli": (25, 75, 33, 64),
    "palmLeafManuscript": (12, 88, 48, 78), "monsoon": (12, 88, 22, 58), "himalayanSunrise": (12, 88, 25, 58),
    "templeDoors": (22, 78, 25, 70), "stepwell": (28, 72, 66, 84), "banyanTree": (22, 78, 18, 55),
    "riverJourney": (10, 62, 25, 60), "jaliWindow": (15, 80, 25, 75), "silkTextile": (10, 90, 32, 70),
    "pottersWheel": (10, 90, 15, 52), "mangoGrove": (30, 70, 20, 60), "conchShell": (12, 88, 18, 55),
    "goldenMandala": (22, 78, 36, 64), "indianKite": (10, 90, 10, 55),
    "trishul": (18, 82, 18, 48), "shieldAndSword": (12, 88, 20, 52), "gada": (12, 88, 25, 55), "bowAndArrow": (15, 85, 15, 50),
    "fishTarget": (55, 90, 36, 60), "madhubaniFish": (12, 88, 18, 55), "turtle": (15, 85, 28, 58),
    "veena": (10, 90, 20, 52), "warliVillage": (10, 90, 22, 58), "riverCrocodile": (10, 85, 30, 55), "spottedDeer": (15, 80, 15, 45),
}

# Reveals added 13 Dec 2026 from the owner's stills. In the app as still paintings until their clips exist.
NEW_REVEALS = [
    {"n": 25, "kind": "trishul", "title": "Trishul", "prefix": "trishul", "slug": "25_trishul", "tradition": "Pattachitra"},
    {"n": 26, "kind": "shieldAndSword", "title": "Shield and Sword", "prefix": "shield_sword", "slug": "26_shield_and_sword", "tradition": "Thanjavur gold-leaf"},
    {"n": 27, "kind": "gada", "title": "Gada", "prefix": "gada", "slug": "27_gada", "tradition": "Thanjavur gold-leaf"},
    {"n": 28, "kind": "bowAndArrow", "title": "Bow and Arrow", "prefix": "bow", "slug": "28_bow_and_arrow", "tradition": "Kalamkari"},
    {"n": 29, "kind": "fishTarget", "title": "Fish Target", "prefix": "fish_target", "slug": "29_fish_target", "tradition": "Pattachitra"},
    {"n": 30, "kind": "madhubaniFish", "title": "Madhubani Fish", "prefix": "madhubani_fish", "slug": "30_madhubani_fish", "tradition": "Madhubani"},
    {"n": 31, "kind": "turtle", "title": "Turtle", "prefix": "turtle", "slug": "31_turtle", "tradition": "Gond"},
    {"n": 32, "kind": "veena", "title": "Veena", "prefix": "veena", "slug": "32_veena", "tradition": "Thanjavur gold-leaf"},
    {"n": 33, "kind": "warliVillage", "title": "Warli Village", "prefix": "warli", "slug": "33_warli_village", "tradition": "Warli"},
    {"n": 34, "kind": "riverCrocodile", "title": "River Crocodile", "prefix": "crocodile", "slug": "34_river_crocodile", "tradition": "Gond"},
    {"n": 35, "kind": "spottedDeer", "title": "Spotted Deer", "prefix": "deer", "slug": "35_spotted_deer", "tradition": "Kalamkari"},
]

# Stills made at 9:16 by the owner (13 Dec 2026), cropped to exactly 1080 x 1920; uploaded to Vids as they are.
STILLS_916 = {"bloomingLotus", "flute", "bengalTiger", "pichwaiCow", "floatingDiya", "rangoli", "palmLeafManuscript",
              "monsoon", "himalayanSunrise", "templeDoors", "stepwell", "banyanTree", "riverJourney", "jaliWindow",
              "silkTextile", "pottersWheel", "mangoGrove", "conchShell", "goldenMandala", "indianKite"} | {r["kind"] for r in NEW_REVEALS}


def pct(r):
    if r["kind"] in AREA:
        a, b, c, d = AREA[r["kind"]]
        return a, b, c, d
    x0, y0, x1, y1 = r["text_area"]
    fx = lambda x: round(100 * max(0, min(1, (x - CROP_X0) / CROP_W)))
    return fx(x0), fx(x1), round(100 * y0 / H), round(100 * y1 / H)


def still_prompt(r, covers, start):
    p = master_prompt(r)
    p = p.replace("(it will be animated later, so keep shapes clean and separable)",
                  "(it will be used as the FIRST FRAME of a short animated video)")
    p = p.replace("PERSPECTIVE: one consistent, animation-friendly viewpoint; separate overlapping elements clearly so they can be cut out.",
                  "PERSPECTIVE: one consistent viewpoint.")
    first = f"FIRST FRAME: paint the scene at the very start, before anything happens: {start}."
    if covers:
        x0, y0, x1, y1 = r["text_area"]
        first += (f" In this first frame that may cover the area from x {x0} to {x1}, y {y0} to {y1}; "
                  "what lies behind it must be calm and low in detail, because the app places text there after the reveal.")
        p = p.replace("KEEP CLEAR: the rectangle", "KEEP CLEAR (behind the covering element): the rectangle")
    return p.replace("\n\nCOMPOSITION", f"\n\n{first}\n\nCOMPOSITION", 1)


# --- 9:16 stills (decided 12 Dec 2026): ChatGPT paints the first frame at 9:16 directly, so it goes to
# Google Vids as it is. Pixel positions written for the 1024 x 1536 canvas become percentages of the 9:16
# frame, using the same crop the old step did (x 80-944 of the canvas = 0-100% of the width).
import re


def _px(x):
    return round(100 * max(0, min(1, (int(x) - CROP_X0) / CROP_W)))


def _py(y):
    return round(100 * max(0, min(1, int(y) / H)))


def _wlen(n):   # a horizontal length (width, radius) as % of the frame width
    return round(100 * int(n) / CROP_W)


def to_percent(text):
    """Rewrites the canvas's pixel guides as percentages of a 9:16 frame."""
    t = text
    t = re.sub(r"\b(\d+) x (\d+) px", lambda m: f"{_wlen(m[1])}% of the width by {_py(m[2])}% of the height", t)
    t = re.sub(r"\((\d+),\s*(\d+)\)", lambda m: f"({_px(m[1])}%, {_py(m[2])}%)", t)
    t = re.sub(r"(?<!\d )\bx (\d+) to (\d+)", lambda m: f"x {_px(m[1])}% to {_px(m[2])}%", t)
    t = re.sub(r"\by (\d+) to (\d+)", lambda m: f"y {_py(m[1])}% to {_py(m[2])}%", t)
    t = re.sub(r"\by (\d+) to y (\d+)", lambda m: f"y {_py(m[1])}% to y {_py(m[2])}%", t)
    t = re.sub(r"(?<!\d )\bx (\d+)\s*-\s*(\d+)", lambda m: f"x {_px(m[1])}%-{_px(m[2])}%", t)
    t = re.sub(r"\by (?:about )?(\d+)\s*-\s*(\d+)", lambda m: f"y {_py(m[1])}%-{_py(m[2])}%", t)
    t = re.sub(r"(?<!\d )\bx (\d+)\b(?![%\d-])", lambda m: f"x {_px(m[1])}%", t)
    t = re.sub(r"\by (about )?(\d+)\b(?![%\d-])", lambda m: f"y {m[1] or ''}{_py(m[2])}%", t)
    t = re.sub(r"\btop (\d+) px", lambda m: f"top {_py(m[1])}% of the image height", t)
    t = re.sub(r"\b(\d+) px\b", lambda m: f"{_wlen(m[1])}% of the image width", t).replace("% of the image width wide", "% of the image width")
    t = re.sub(r"\bradius (\d+)\)", lambda m: f"radius {_wlen(m[1])}% of the width)", t)
    return t


def still_prompt_916(r, covers, start):
    p = still_prompt(r, covers, start)
    p = to_percent(p.split("\n\nCOMPOSITION", 1)[0]) + "\n\nCOMPOSITION" + p.split("\n\nCOMPOSITION", 1)[1]
    p = p.replace("Create a vertical portrait illustration exactly 1024 x 1536 pixels",
                  "Create a vertical illustration in a 9:16 portrait format (taller than 2:3; for example 1080 x 1920)")
    head, comp_rest = p.split("\n\nCOMPOSITION", 1)
    comp, rest = comp_rest.split("\n\nKEEP CLEAR", 1)
    rest = rest.split("\n\n", 1)[1]
    comp = comp.replace("(approximate guides: (x, y) means x pixels from the left edge and y pixels from the top of the 1024 x 1536 canvas)",
                        "(approximate guides: (x%, y%) means a percentage of the width from the left edge and of the height from the top)")
    a, b, c, d = pct(r)
    keep = (f"KEEP CLEAR{' (behind the covering element)' if covers else ''}: the area from {a}% to {b}% of the width and "
            f"{c}% to {d}% of the height must stay calm and low in detail (a soft continuous ground) because the app will "
            f"place text there later. Do not put any text there yourself. Keep every important element inside the central "
            f"80% of the width (10% to 90%); the outer edges may be cropped on phones, so fill them only with continuing background.")
    return f"{head}\n\nCOMPOSITION{to_percent(comp)}\n\n{keep}\n\n{rest}"


def video_prompt(r, beats):
    start, gesture, reveal, end, _ = beats
    a, b, c, d = pct(r)
    return (f"Animate this painting as a living {r['tradition']} painting. It is the first frame: keep the exact painting "
            f"in every frame — the same subject, colours, patterns, line work and brushwork. It must stay a flat hand-painted "
            f"work: not 3D, not photographic, not cartoon.\n\n"
            f"Camera completely static: no zoom, pan, tilt or cuts.\n\n"
            f"0-2 s: {gesture}. Smooth and continuous.\n"
            f"2-4.5 s: {reveal}.\n"
            f"4.5-6 s: everything settles: {end}. The last second is an almost motionless painting.\n\n"
            f"At the end, the area from about {a}% to {b}% of the width and {c}% to {d}% of the height (measured from the "
            f"top left) must be calm, plain and empty, because an app places text there. Keep the painting's layout, and any "
            f"painted border or frame, exactly where they are.\n\n"
            f"Do not add text, letters, numerals, logos, new borders, lens flares, camera shake, or people or animals that are not in the painting.")


HAVE_STILLS = {"bananaLeaf", "dancingPeacock", "wisdomPack"}   # ChatGPT stills already made (12 Dec 2026)


def clip_status(kind):
    """'in the app' once the reveal's clip is bundled (Bodh/Resources/Animations/<snake_case>.mp4)."""
    name = re.sub(r"([A-Z])", r"_\1", kind).lower() + ".mp4"
    return "in the app" if (ROOT / "Bodh/Resources/Animations" / name).exists() else "to do"


def slug_of(r):
    return r.get("slug") or slug(r)


def section(r, beats, level="##"):
    """Both prompts for one reveal: the ChatGPT still, then the Google Vids animation."""
    sub = "#" + level
    if r["kind"] in STILLS_916:
        f = f"{r['prefix']}_still.png"
        made_from = ("" if "text_area" not in r else
                     f"The prompt it was made from:\n\n```text\n{still_prompt_916(r, beats[4], beats[0])}\n```\n\n")
        return (f"{level} {r['n']:02d}. {r['title']}\n\n**Still made (9:16, 1080 x 1920):** go straight to step 2.\n\n"
                f"Files: `Artwork/Generated/{slug_of(r)}/{f}` → `{r['prefix']}_reveal.mp4`\n\n"
                f"{sub} Step 1: ChatGPT image\n\nDone. {made_from or chr(10) * 2}"
                f"{sub} Step 2: Google Vids animation\n\n"
                f"Upload `{f}`, choose Portrait 9:16 and {SECONDS} seconds, paste the prompt below, "
                f"then download the clip as `{r['prefix']}_reveal.mp4` and send it to Claude.\n\n"
                f"```text\n{video_prompt(r, beats)}\n```\n")
    made = r["kind"] in HAVE_STILLS
    upload = f"{r['prefix']}_for_video_9x16.png" if made else f"{r['prefix']}_still.png"
    have = "**Still already made:** skip to step 2 once Claude has cropped it.\n\n" if made else ""
    return (f"{level} {r['n']:02d}. {r['title']}\n\n{have}"
            f"Files: `{r['prefix']}_still.png` → "
            + (f"`{r['prefix']}_for_video_9x16.png` → " if made else "")
            + f"`{r['prefix']}_reveal.mp4`\n\n"
            f"{sub} Step 1: ChatGPT image\n\n"
            + (f"Already made at 2:3. Send `{r['prefix']}_still.png` to Claude, who crops it to 9:16 as "
               f"`{r['prefix']}_for_video_9x16.png`. The prompt it was made from:\n\n"
               f"```text\n{still_prompt(r, beats[4], beats[0])}\n```\n\n"
               if made else
               f"In ChatGPT, choose the **9:16** (portrait) aspect ratio if a picker is offered, paste the prompt, then save "
               f"the image as `{r['prefix']}_still.png`. Check it is tall and narrow like a phone screen; if it came back "
               f"2:3 or square, ask ChatGPT to redo it at 9:16. Send it to Claude for a quick check.\n\n"
               f"```text\n{still_prompt_916(r, beats[4], beats[0])}\n```\n\n")
            + f"{sub} Step 2: Google Vids animation\n\n"
            f"Upload `{upload}`, choose Portrait 9:16 and {SECONDS} seconds, paste the prompt below, "
            f"then download the clip as `{r['prefix']}_reveal.mp4` and send it to Claude.\n\n"
            f"```text\n{video_prompt(r, beats)}\n```\n")


# Clips made in Google Vids and in the app (14 Dec 2026). They drop out of the index.
CLIPS_MADE = {"bananaLeaf", "dancingPeacock", "wisdomPack", "bloomingLotus", "flute", "bengalTiger", "pichwaiCow",
              "floatingDiya", "rangoli", "palmLeafManuscript", "monsoon", "himalayanSunrise", "templeDoors", "stepwell",
              "banyanTree", "riverJourney", "jaliWindow", "silkTextile", "pottersWheel", "mangoGrove"}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    todo = [r for r in [r for r in REVEALS if r["kind"] in BEATS] + NEW_REVEALS if r["kind"] not in CLIPS_MADE]
    index = ["# Reveal prompts: ChatGPT image, then Google Vids animation\n",
             "Each reveal takes two steps:\n",
             "1. **ChatGPT** paints the first frame as a 9:16 portrait image.",
             "2. **Google Vids** animates it, as a 6 s clip at Portrait 9:16.\n",
             f"Google Vids allows 60 s of AI video a month per account, so 6 s clips mean 10 a month. "
             "\n",
             "All reveals are done: their clips are in the app (02-21 added 14 Dec 2026; 22-35 and the owner's "
             "own Full Moon and Rising Sun added 18 Dec 2026). The prompts below are kept for remaking a clip.\n",
             "**Check the Vids size is Portrait 9:16 before generating.** Four clips (peacock, wisdom pack, lotus, tiger) "
             "and the spotted deer came back as 16:9 landscape with white bars; they were cropped back to portrait, which costs some sharpness.\n",
             "Generated by `Scripts/ProcessArtwork/generate_video_prompts.py`, so edit that script instead of this file. "
             "Each reveal also has a copy of its prompts in `Artwork/VideoPrompts/`.\n",
             "## Contents\n",
             "| # | Reveal | Still | Clip |", "|---|---|---|---|"]
    for r in todo:
        anchor = f"{r['n']:02d}-{r['title'].lower()}".replace("'", "").replace(" ", "-")
        index.append(f"| {r['n']:02d} | [{r['title']}](#{anchor}) | "
                     f"{'made' if r['kind'] in HAVE_STILLS | STILLS_916 else 'to do'} | "
                     f"{clip_status(r['kind'])} |")
    index.append("")
    for r in todo:
        beats = BEATS[r["kind"]]
        index.append(section(r, beats))
        (OUT / f"{slug_of(r)}.md").write_text(section(r, beats, level="#"))
    (ROOT / "docs/VIDEO_PROMPTS_INDEX.md").write_text("\n".join(index))
    print(f"wrote {len(todo)} reveals to docs/VIDEO_PROMPTS_INDEX.md and {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
