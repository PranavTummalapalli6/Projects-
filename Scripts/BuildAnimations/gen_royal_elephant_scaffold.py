"""Writes Animations/RiveSource/royal_elephant/scene.rml: the Royal Elephant TECHNICAL SCAFFOLD.

Geometric placeholders stand in for approved artwork. The layout constants are the ones in
Artwork/Specifications/01_RoyalElephant.md, so swapping placeholders for the processed PNG
layers keeps every pivot and position. Canvas = the master concept's size, 1024 x 1536.
Not production artwork; never mark it approved.
"""
import pathlib
W, H = 1024, 1536
FRAME = dict(cx=512, cy=690, w=620, h=600)           # safe text area / quote frame
BODY = dict(cx=450, cy=1220, w=520, h=330)
HEAD = dict(cx=650, cy=1120, w=230, h=250)
EAR = dict(px=600, py=1080, w=120, h=170)             # pivot at the ear's front edge
TRUNK = dict(px=724, py=1170, w=64, h=250)            # pivot at the trunk root
TIP_RAISED = (812, 960)                               # where water leaves the trunk
GROUND_Y = 1400
DROPS = [(-50, -30), (0, -60), (50, -30), (-80, 10), (80, 10), (0, 30)]
FRAME_PTS = [(FRAME["cx"] + dx * FRAME["w"] / 2, FRAME["cy"] + dy * FRAME["h"] / 2)
             for dx, dy in [(-1, -1), (0, -1.03), (1, -1), (-1, 1), (0, 1.03), (1, 1)]]
EASE = '<CubicEaseInterpolator x1="0.42" y1="0" x2="0.58" y2="1"/>'

def shape(id_, name, x, y, geom, fill, stroke=None, opacity=None, extra=""):
    op = f' opacity="{opacity}"' if opacity is not None else ""
    s = f'    <Shape x="{x}" y="{y}"{op} name="{name}" id="0:{id_}">\n{extra}      {geom}\n'
    s += f'      <Fill name="Fill"><SolidColor colorValue="{fill}" name="C"/></Fill>\n'
    if stroke: s += f'      <Stroke thickness="{stroke[1]}"><SolidColor colorValue="{stroke[0]}" name="S"/></Stroke>\n'
    return s + '    </Shape>\n'

def rect(w, h, ox=0.5, oy=0.5, r=0):
    c = f' cornerRadiusTL="{r}" cornerRadiusTR="{r}" cornerRadiusBL="{r}" cornerRadiusBR="{r}"' if r else ""
    return f'<Rectangle width="{w}" height="{h}" originX="{ox}" originY="{oy}"{c} name="Path"/>'

def ell(w, h, ox=0.5, oy=0.5):
    return f'<Ellipse width="{w}" height="{h}" originX="{ox}" originY="{oy}" name="Path"/>'

def kf(obj, prop, vals):
    s = f'      <KeyedObject objectId="0:{obj}"><KeyedProperty property="{prop}">'
    for fr, v in vals:
        s += f'<KeyFrameDouble value="{round(v, 4)}" interpolationType="cubic" frame="{fr}">{EASE}</KeyFrameDouble>'
    return s + '</KeyedProperty></KeyedObject>\n'

def cond(path, val):
    return ('<TransitionViewModelCondition opValue="equal"><TransitionPropertyViewModelComparator>'
            f'<BindablePropertyBoolean><DataBindContext sourcePathIds="0:40-{path}" propertyKey="634"/>'
            '</BindablePropertyBoolean></TransitionPropertyViewModelComparator>'
            f'<TransitionValueBooleanComparator value="{val}"/></TransitionViewModelCondition>')

# Drawables front to back (the first draws on top).
d = ""
d += shape(26, "QuoteFrame", FRAME["cx"], FRAME["cy"], rect(FRAME["w"], FRAME["h"], r=40), "33F5EAD6", ("FFBFE3E8", 6), opacity=0)
for i, (dx, dy) in enumerate(DROPS):
    d += shape(30 + i, f"Drop{i}", TIP_RAISED[0] + dx, TIP_RAISED[1] + dy, ell(28, 36), "FFBFE3E8", opacity=0)
d += shape(21, "Foreground", W / 2, 1490, rect(W, 120), "FF0F2A24")
d += shape(25, "Trunk", TRUNK["px"], TRUNK["py"], rect(TRUNK["w"], TRUNK["h"], oy=0, r=30), "FF9A9893")
d += shape(27, "Ear", EAR["px"], EAR["py"], ell(EAR["w"], EAR["h"], ox=1, oy=0.2), "FF8E8C87")
d += shape(24, "Head", HEAD["cx"], HEAD["cy"], ell(HEAD["w"], HEAD["h"]), "FF9A9893")
d += shape(23, "Caparison", BODY["cx"], BODY["cy"] + 10, rect(320, 180, r=30), "FF792E35", ("FFDFC28A", 6))
d += shape(22, "Body", BODY["cx"], BODY["cy"], ell(BODY["w"], BODY["h"]), "FF8C8A86")
d += shape(20, "Background", W / 2, 700, rect(860, 1240, r=430), "FF24365E", ("FFDFC28A", 8),
           extra='      <DataBindContext sourcePathIds="0:40-0:44" propertyKey="13" converterId="0:60"/>\n')

anims = ""
def pose(name, id_, rot, drop_op, lift):
    global anims
    anims += f'    <LinearAnimation duration="1" name="{name}" id="0:{id_}">\n'
    anims += kf(25, "rotation", [(0, rot)])
    for i, (dx, dy) in enumerate(DROPS):
        anims += kf(30 + i, "opacity", [(0, drop_op)]) + kf(30 + i, "y", [(0, TIP_RAISED[1] + dy + lift)])
    anims += '    </LinearAnimation>\n'
pose("pose_000", 10, 0, 0, 220)
pose("pose_050", 11, -1.2, 0.35, 100)
pose("pose_100", 12, -2.6, 1, 0)
# Idle: breathing (body scale) and ear sway, looping, played on its own layer.
anims += '    <LinearAnimation duration="180" fps="60" loopValue="1" name="idle" id="0:15">\n'
anims += kf(22, "scaleY", [(0, 1), (90, 1.015), (180, 1)]) + kf(27, "rotation", [(0, 0), (60, 0.08), (120, -0.03), (180, 0)])
anims += '    </LinearAnimation>\n'
anims += '    <LinearAnimation duration="72" fps="60" name="reveal" id="0:13">\n'
anims += kf(25, "rotation", [(0, -2.6), (24, -2.75), (72, -2.3)])
for i, ((dx, dy), (fx, fy)) in enumerate(zip(DROPS, FRAME_PTS)):
    anims += kf(30 + i, "x", [(0, TIP_RAISED[0] + dx), (36, fx)]) + kf(30 + i, "y", [(0, TIP_RAISED[1] + dy), (36, fy)])
    anims += kf(30 + i, "opacity", [(0, 1), (40, 1), (72, 0)])
anims += kf(26, "opacity", [(0, 0), (30, 0), (60, 1)]) + kf(26, "scaleX", [(0, 0.92), (60, 1)]) + kf(26, "scaleY", [(0, 0.92), (60, 1)])
anims += '    </LinearAnimation>\n'
anims += '    <LinearAnimation duration="1" name="final" id="0:14">\n'
anims += kf(25, "rotation", [(0, -2.3)]) + kf(26, "opacity", [(0, 1)]) + kf(26, "scaleX", [(0, 1)]) + kf(26, "scaleY", [(0, 1)])
anims += "".join(kf(30 + i, "opacity", [(0, 0)]) for i in range(len(DROPS)))
anims += '    </LinearAnimation>\n'

rml = f'''<Rive version="1" kind="fragment">
  <!-- GENERATED by Scripts/BuildAnimations/gen_royal_elephant_scaffold.py. Do not hand-edit.
       Royal Elephant TECHNICAL SCAFFOLD: placeholder geometry, not artwork. Contract: docs/ANIMATION_ARCHITECTURE.md -->
  <Artboard defaultStateMachineId="0:7" viewModelId="0:40" styleId="0:5" clip="true" width="{W}" height="{H}" name="RoyalElephant" id="0:2">
    <LayoutComponentStyle name="Artboard Style" id="0:5"/>
    <Fill name="Backdrop"><SolidColor colorValue="FF183E36" name="Forest"/></Fill>
    <!-- Drawables are listed front to back: the first draws on top. -->
{d}{anims}    <StateMachine name="Reveal" id="0:7">
      <StateMachineLayer name="Main" id="0:8">
        <AnyState x="200" y="-120"/>
        <ExitState x="400" y="-120"/>
        <EntryState><StateTransition stateToId="0:70"/></EntryState>
        <BlendState1DViewModel id="0:70">
          <BindablePropertyNumber><DataBindContext sourcePathIds="0:40-0:41" propertyKey="636"/></BindablePropertyNumber>
          <BlendAnimation1D animationId="0:10" value="0"/>
          <BlendAnimation1D animationId="0:11" value="50"/>
          <BlendAnimation1D animationId="0:12" value="100"/>
          <BlendStateTransition stateToId="0:71" duration="120">{cond("0:42", "true")}{cond("0:43", "false")}</BlendStateTransition>
          <BlendStateTransition stateToId="0:72">{cond("0:42", "true")}{cond("0:43", "true")}</BlendStateTransition>
        </BlendState1DViewModel>
        <AnimationState animationId="0:13" id="0:71"/>
        <AnimationState animationId="0:14" id="0:72"/>
      </StateMachineLayer>
      <StateMachineLayer name="Idle" id="0:9">
        <AnyState x="200" y="-120"/>
        <ExitState x="400" y="-120" id="0:74"/>
        <EntryState><StateTransition stateToId="0:73"/></EntryState>
        <AnimationState animationId="0:15" id="0:73">
          <StateTransition stateToId="0:74">{cond("0:43", "true")}</StateTransition>
        </AnimationState>
      </StateMachineLayer>
    </StateMachine>
  </Artboard>
  <DataConverterRangeMapper minInput="-1" maxInput="1" minOutput="{W/2 - 24}" maxOutput="{W/2 + 24}" clampLower="true" clampUpper="true" name="TiltToBackgroundX" id="0:60"/>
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
out = pathlib.Path(__file__).resolve().parents[2] / "Animations/RiveSource/royal_elephant_scaffold/scene.rml"
out.write_text(rml)
print("wrote", out)
