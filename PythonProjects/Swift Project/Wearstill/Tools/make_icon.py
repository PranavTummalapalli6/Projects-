"""Draws the working app icon (The Form) from the approved direction. Not final artwork."""
from PIL import Image, ImageDraw
from pathlib import Path
import re
OUT = Path(__file__).resolve().parent.parent / "Wearstill/Resources/Assets.xcassets/AppIcon.appiconset"
def path(d):  # M L V H Q Z, absolute
    t = re.findall(r"[MLVHQZ]|-?\d+\.?\d*", d); i = 0; pts = []; cur = (0, 0); cmd = ""
    while i < len(t):
        if t[i].isalpha(): cmd = t[i]; i += 1
        if cmd == "Z": pts.append(pts[0]); continue
        n = {"M": 2, "L": 2, "V": 1, "H": 1, "Q": 4}[cmd]; a = list(map(float, t[i:i + n])); i += n
        if cmd in "ML": cur = tuple(a); pts.append(cur)
        elif cmd == "V": cur = (cur[0], a[0]); pts.append(cur)
        elif cmd == "H": cur = (a[0], cur[1]); pts.append(cur)
        else:
            p0 = cur; p1 = a[:2]; p2 = a[2:]
            for k in range(1, 25):
                u = k / 24; pts.append(tuple((1-u)**2*p0[j] + 2*u*(1-u)*p1[j] + u*u*p2[j] for j in (0, 1)))
            cur = tuple(p2)
    return pts
BODY = "M54 28 Q54 20 60 20 Q66 20 66 28 V34 L83 43 Q88 46 85 54 L77 70 L78 89 H42 L43 70 L35 54 Q32 46 37 43 L54 34 Z"
for name, bg, ink in [("icon.png", "#E9E3D7", "#333C30"), ("icon-dark.png", "#242822", "#E9E3D7")]:
    S = 4096; k = S / 120; im = Image.new("RGB", (S, S), bg); d = ImageDraw.Draw(im)
    def line(ps, w):
        q = [(x * k, y * k) for x, y in ps]; d.line(q, fill=ink, width=int(w * k), joint="curve")
        for x, y in (q[0], q[-1]): r = w * k / 2; d.ellipse([x - r, y - r, x + r, y + r], fill=ink)
    line(path(BODY), 2.6); line(path("M60 37 V88"), 2); line(path("M45 58 Q60 69 75 58"), 2); line(path("M53 90 V99 H67 V90"), 2)
    im.resize((1024, 1024), Image.LANCZOS).save(OUT / name)
