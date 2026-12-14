"""Writes Animations/RiveSource/royal_elephant/scene.rml from the processed Royal Elephant layers.

    python3 Scripts/ProcessArtwork/prepare_royal_elephant.py      # first
    python3 Scripts/BuildAnimations/gen_royal_elephant_scene.py

Layers (Artwork/Processed/01_royal_elephant/): the clean plate (background, JPEG), the trunk (PNG,
deformed by a 4-bone chain through an image mesh) and the tusks (PNG, drawn in front of the trunk).
Water, the quote frame and droplets are vector (Tier 3). Contract: docs/ANIMATION_ARCHITECTURE.md.

Trunk path: a 364 px trunk cannot get from hanging down to raised without passing x ~ 900-920
on the 1024 px canvas (searched; see ANIMATION_PROGRESS.md). The chosen coil-then-lift path keeps
the excursion small; the raised pose itself stays inside the phone-visible column (x < 866).
"""
import base64, json, math, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
PROC = ROOT / "Artwork/Processed/01_royal_elephant"
OUT = ROOT / "Animations/RiveSource/royal_elephant/scene.rml"
REL = "../../../Artwork/Processed/01_royal_elephant"
W, H = 1024, 1536
L = json.loads((PROC / "01_royal_elephant.layers.json").read_text())
T = L["trunk"]
# The painting is shifted left inside the artboard so the curling trunk (up to x ~930 on the plate)
# stays inside what iPhones show (artboard x ~158-866 with cover fit). 72 keeps the right edge
# covered on the widest iPhone crop (SE, artboard x 80-944). iPhone-only app.
SHIFT = 72
PX, PY = T["pivot"][0] - SHIFT, T["pivot"][1]
TW, TH = T["width"], T["height"]
BONES = 8
BL = TH / BONES                                   # bone length along the trunk
# Pose chain (root rotation relative to pointing down, then each child bone), blend weights 0/25/50/75/100.
CONTROL = [(0, 0, 0, 0), (0.4, -0.9, -1.1, -1.3), (-0.8, -1.2, -1.2, -1.2), (-1.8, -0.6, -0.6, -0.8), (-2.4, -0.3, -0.35, -0.6)]


def smooth(p4, n=BONES):
    """Spreads a 4-joint control pose over n bones: heading is interpolated between the control
    bones' midpoints, so the curl is continuous instead of four hard elbows."""
    h, a = [], 0.0
    for r in p4:
        a += r; h.append(a)

    def f(s):
        x = s * 4 - 0.5
        if x <= 0:
            return h[0]
        if x >= 3:
            return h[3]
        i = int(x); t = x - i
        return h[i] * (1 - t) + h[i + 1] * t
    hs = [f((k + 0.5) / n) for k in range(n)]
    return tuple([hs[0]] + [hs[k] - hs[k - 1] for k in range(1, n)])


POSES = [smooth(c) for c in CONTROL]
FRAME = (232, 270, 792, 670)                     # artboard coords, centred on screen; calm sky above the howdah
EASE = '<CubicEaseInterpolator x1="0.42" y1="0" x2="0.58" y2="1"/>'


def fk(p):
    x, y, a = PX, PY, math.pi / 2 + p[0]
    for k in range(BONES):
        if k:
            a += p[k]
        x += BL * math.cos(a); y += BL * math.sin(a)
    return x, y


TIP = fk(POSES[-1])


def varuint(n):
    out = bytearray()
    while True:
        b = n & 0x7F; n >>= 7
        out.append(b | (0x80 if n else 0))
        if not n:
            return bytes(out)


def mesh():
    rows = 4 * BONES + 1
    cx, cy = PX - T["pivot_in_image"][0] + TW / 2, PY + TH / 2       # image centre on the canvas
    left, right = [], []
    for i in range(rows):
        ly = -TH / 2 + TH * i / (rows - 1)
        d = ly + TH / 2                                              # distance down the trunk
        t = d / BL - 0.5
        k = max(0, min(BONES - 2, math.floor(t)))
        w = max(0.0, min(1.0, t - k))
        w = w * w * (3 - 2 * w)                                       # smoothstep across each joint
        v1 = round(255 * w); v0 = 255 - v1
        weight = f'<Weight values="{v0 | (v1 << 8)}" indices="{(k + 1) | ((k + 2) << 8)}"/>'
        left.append((-TW / 2, ly, 0, i / (rows - 1), weight))
        right.append((TW / 2, ly, 1, i / (rows - 1), weight))
    verts = left + list(reversed(right))                             # contour order
    L_ = lambda i: i
    R_ = lambda i: 2 * rows - 1 - i
    tris = []
    for i in range(rows - 1):
        tris += [L_(i), L_(i + 1), R_(i + 1), L_(i), R_(i + 1), R_(i)]
    tib = base64.b64encode(b"".join(varuint(n) for n in tris)).decode()
    s = f'    <Image x="{cx}" y="{cy}" assetId="0:91" name="Trunk" id="0:25">\n'
    s += f'      <Mesh triangleIndexBytes="{tib}" name="Mesh" id="0:26">\n'
    for n, (x, y, u, v, wt) in enumerate(verts):
        s += f'        <ContourMeshVertex x="{x:.2f}" y="{y:.2f}" u="{u}" v="{v:.4f}" name="V{n}">{wt}</ContourMeshVertex>\n'
    s += f'        <Skin tx="{cx}" ty="{cy}" name="Skin">\n'
    for k in range(BONES):
        s += f'          <Tendon boneId="0:{80 + k}" xx="0" xy="1" yx="-1" yy="0" tx="{PX}" ty="{PY + BL * k:.2f}" name="T{k}"/>\n'
    s += '        </Skin>\n      </Mesh>\n    </Image>\n'
    return s


def bones():
    s = f'    <RootBone x="{PX}" y="{PY}" length="{BL:.2f}" rotation="{math.pi / 2:.7f}" name="Trunk0" id="0:80">\n'
    close = '    </RootBone>\n'
    ind = "      "
    for k in range(1, BONES):
        s += f'{ind}<Bone length="{BL:.2f}" rotation="0" name="Trunk{k}" id="0:{80 + k}">\n'
        close = f'{ind}</Bone>\n' + close
        ind += "  "
    return s + close


def kf(obj, prop, vals):
    s = f'      <KeyedObject objectId="0:{obj}"><KeyedProperty property="{prop}">'
    for fr, v in vals:
        s += f'<KeyFrameDouble value="{round(v, 5)}" interpolationType="cubic" frame="{fr}">{EASE}</KeyFrameDouble>'
    return s + '</KeyedProperty></KeyedObject>\n'


def pose_keys(p, sway=None):
    s = ""
    for k in range(BONES):
        base = p[k] + (math.pi / 2 if k == 0 else 0)
        if sway and k == 0:
            s += kf(80, "rotation", [(0, base), (90, base + sway), (180, base)])
        elif sway and k == BONES - 1:
            s += kf(80 + k, "rotation", [(0, base), (90, base - sway * 1.5), (180, base)])
        else:
            s += kf(80 + k, "rotation", [(0, base)])
    return s


x0, y0, x1, y1 = FRAME
fcx, fcy, fw, fh = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
DROPS = [(-30, -20), (0, -40), (30, -20), (-45, 10), (20, 15), (-10, 30)]
TARGETS = [(x0 + 10, y0 + 10), (fcx, y0 - 6), (x1 - 10, y0 + 10), (x0 + 10, y1 - 10), (fcx, y1 + 6), (x1 - 10, y1 - 10)]

d = "    <!-- Drawables are listed front to back: the first draws on top. -->\n"
d += f'''    <Shape x="{fcx}" y="{fcy}" opacity="0" name="WaterFrame" id="0:27">
      <Rectangle width="{fw}" height="{fh}" originX="0.5" originY="0.5" cornerRadiusTL="56" cornerRadiusTR="56" cornerRadiusBL="56" cornerRadiusBR="56" name="Path"/>
      <Stroke thickness="5" cap="1"><SolidColor colorValue="E6BFE3E8" name="Water"/></Stroke>
    </Shape>
    <Shape x="{fcx}" y="{fcy}" opacity="0" name="WaterFrameInner" id="0:28">
      <Rectangle width="{fw - 26}" height="{fh - 26}" originX="0.5" originY="0.5" cornerRadiusTL="44" cornerRadiusTR="44" cornerRadiusBL="44" cornerRadiusBR="44" name="Path"/>
      <Stroke thickness="1.5"><SolidColor colorValue="B3DFC28A" name="Gold"/></Stroke>
    </Shape>
'''
for i, (dx, dy) in enumerate(DROPS):
    d += f'''    <Shape x="{TIP[0] + dx:.1f}" y="{TIP[1] + dy:.1f}" opacity="0" name="Drop{i}" id="0:{30 + i}">
      <Ellipse width="16" height="22" originX="0.5" originY="0.5" name="Path"/>
      <Fill name="Fill"><SolidColor colorValue="E6CDEBEE" name="Water"/></Fill>
    </Shape>
'''
tk = L["tusks"]
d += f'    <Image x="{tk["x"] - SHIFT + tk["width"] / 2}" y="{tk["y"] + tk["height"] / 2}" assetId="0:92" name="Tusks" id="0:24"/>\n'
d += mesh()
d += f'''    <Image x="{W / 2 - SHIFT}" y="{H / 2}" assetId="0:90" name="Background" id="0:20"/>
'''

anims = ""
for i, p in enumerate(POSES):
    looping = i == 0
    loop_attr = ' loopValue="1"' if looping else ""
    anims += f'    <LinearAnimation duration="{180 if looping else 1}" fps="60"{loop_attr} name="pose_{i * 25:03d}" id="0:{10 + i}">\n'
    anims += pose_keys(p, sway=0.035 if looping else None)
    for j in range(len(DROPS)):
        anims += kf(30 + j, "opacity", [(0, 0.6 if i == 4 else 0)])
    anims += '    </LinearAnimation>\n'
anims += '    <LinearAnimation duration="76" fps="60" name="reveal" id="0:15">\n'
anims += pose_keys(POSES[-1])
for j, ((dx, dy), (tx, ty)) in enumerate(zip(DROPS, TARGETS)):
    # The trunk finishes rising (0.45 s mix from wherever the swipe left it) before water flies.
    anims += kf(30 + j, "x", [(0, TIP[0] + dx), (22, TIP[0] + dx), (52, tx)]) + kf(30 + j, "y", [(0, TIP[1] + dy), (22, TIP[1] + dy), (52, ty)])
    anims += kf(30 + j, "opacity", [(0, 0), (20, 0), (26, 1), (54, 1), (72, 0)])
for obj in (27, 28):
    anims += kf(obj, "opacity", [(0, 0), (40, 0), (72, 1)]) + kf(obj, "scaleX", [(0, 0.94), (40, 0.94), (76, 1)]) + kf(obj, "scaleY", [(0, 0.94), (40, 0.94), (76, 1)])
anims += '    </LinearAnimation>\n'
anims += '    <LinearAnimation duration="1" name="final" id="0:16">\n' + pose_keys(POSES[-1])
anims += "".join(kf(obj, "opacity", [(0, 1)]) + kf(obj, "scaleX", [(0, 1)]) + kf(obj, "scaleY", [(0, 1)]) for obj in (27, 28))
anims += "".join(kf(30 + j, "opacity", [(0, 0)]) for j in range(len(DROPS)))
anims += '    </LinearAnimation>\n'


def cond(path, val):
    return ('<TransitionViewModelCondition opValue="equal"><TransitionPropertyViewModelComparator>'
            f'<BindablePropertyBoolean><DataBindContext sourcePathIds="0:40-{path}" propertyKey="634"/>'
            '</BindablePropertyBoolean></TransitionPropertyViewModelComparator>'
            f'<TransitionValueBooleanComparator value="{val}"/></TransitionViewModelCondition>')


blend = "".join(f'          <BlendAnimation1D animationId="0:{10 + i}" value="{i * 25}"/>\n' for i in range(len(POSES)))
rml = f'''<Rive version="1" kind="fragment">
  <!-- GENERATED by Scripts/BuildAnimations/gen_royal_elephant_scene.py from the approved art. Do not hand-edit. -->
  <Artboard defaultStateMachineId="0:7" viewModelId="0:40" styleId="0:5" clip="true" width="{W}" height="{H}" name="RoyalElephant" id="0:2">
    <LayoutComponentStyle name="Artboard Style" id="0:5"/>
    <Fill name="Backdrop"><SolidColor colorValue="FF183E36" name="Forest"/></Fill>
{d}{bones()}{anims}    <StateMachine name="Reveal" id="0:7">
      <StateMachineLayer name="Main" id="0:8">
        <AnyState x="200" y="-120"/>
        <ExitState x="400" y="-120"/>
        <EntryState><StateTransition stateToId="0:70"/></EntryState>
        <BlendState1DViewModel id="0:70">
          <BindablePropertyNumber><DataBindContext sourcePathIds="0:40-0:41" propertyKey="636"/></BindablePropertyNumber>
{blend}          <BlendStateTransition stateToId="0:71" duration="450">{cond("0:42", "true")}{cond("0:43", "false")}</BlendStateTransition>
          <BlendStateTransition stateToId="0:72">{cond("0:42", "true")}{cond("0:43", "true")}</BlendStateTransition>
        </BlendState1DViewModel>
        <AnimationState animationId="0:15" id="0:71"/>
        <AnimationState animationId="0:16" id="0:72"/>
      </StateMachineLayer>
    </StateMachine>
  </Artboard>
  <ImageAsset file="{REL}/elephant_background.jpg" name="background" id="0:90"/>
  <ImageAsset file="{REL}/elephant_trunk.png" name="trunk" id="0:91"/>
  <ImageAsset file="{REL}/elephant_tusks.png" name="tusks" id="0:92"/>
  <ViewModel defaultInstanceId="0:48" name="RevealVM" id="0:40">
    <ViewModelPropertyNumber name="interactionProgress" id="0:41"/>
    <ViewModelPropertyBoolean name="revealRequested" id="0:42"/>
    <ViewModelPropertyBoolean name="reducedMotion" id="0:43"/>
    <ViewModelPropertyNumber name="tiltX" id="0:44"/>
    <ViewModelPropertyNumber name="tiltY" id="0:45"/>
    <ViewModelPropertyBoolean name="quoteShouldAppear" id="0:46"/>
    <ViewModelPropertyBoolean name="revealCompleted" id="0:47"/>
    <ViewModelInstance exports="true" name="Default" id="0:48">
      <ViewModelInstanceNumber propertyValue="0" viewModelPropertyId="0:41"/>
      <ViewModelInstanceBoolean propertyValue="false" viewModelPropertyId="0:42"/>
      <ViewModelInstanceBoolean propertyValue="false" viewModelPropertyId="0:43"/>
      <ViewModelInstanceNumber propertyValue="0" viewModelPropertyId="0:44"/>
      <ViewModelInstanceNumber propertyValue="0" viewModelPropertyId="0:45"/>
      <ViewModelInstanceBoolean propertyValue="false" viewModelPropertyId="0:46"/>
      <ViewModelInstanceBoolean propertyValue="false" viewModelPropertyId="0:47"/>
    </ViewModelInstance>
  </ViewModel>
</Rive>
'''
OUT.write_text(rml)
print("wrote", OUT.relative_to(ROOT), "tip", tuple(round(v) for v in TIP))
