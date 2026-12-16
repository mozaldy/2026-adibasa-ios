"""Build wulan_cafe.riv, the café lesson rig, with python3, Bun and OpenRive.

The rig starts from the Wulan source in AdibasaLM/characters and keeps the
app rig's interface: ChatStateMachine with isListening, isThinking, isTalking,
emotion and journeyPose. It adds one Bool, isSipping. Holding it true leans
Wulan in until her pursed lips rest on the straw tip and her gaze drops. False
eases her back. Both directions blend for 0.5 s and can reverse mid-way.

The straw tip sits at artboard (219, 229). That is the café SVG point
(391, 233) with the character drawn at origin (159, -10) and scale 1.06.
The app draws the glass, straw and background, so the rig has none of them.
Run Scripts/verify-cafe-rig.ts afterwards to check the landing and timing.
"""
import importlib.util
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("journey", HERE / "build-journey-rigs.py")
journey = importlib.util.module_from_spec(spec)
spec.loader.exec_module(journey)

OUTPUT = journey.PROJECT / "adibasa/Resources/Rive/wulan_cafe.riv"
BLEND_MS = 500
# The sip pose, added on top of the chat layers through wrapper nodes that no
# other layer keys. Rotations are radians. The neck offset makes the lips land
# on the straw tip while the idle breathing runs underneath.
LEAN = {"rotation": -0.15, "y": 7}        # Torso pivots at the waist (256, 350).
NECK = {"rotation": -0.07, "x": -10.8, "y": 5.9}  # Head and scarf sink toward the glass.
HEAD = {"rotation": -0.05}                # Chin tilts toward the straw.
GAZE = (-4.5, 5)                          # Irises look down toward the straw.
LIDS = 0.86                               # Open eyes narrow a little when looking down.
REACH = 0.34                              # The welcoming forearm lowers toward the glass.


def node(board, name):
    found = board.find(f".//Node[@name='{name}']")
    assert found is not None, name
    return found


def wrap(board, parent, children, name, ident, **attrs):
    """Insert a neutral Node between parent and children so a layer owns its transform."""
    parent = node(board, parent)
    moved = [child for child in parent if child.get("name") in children]
    assert len(moved) == len(children), (name, children)
    wrapper = ET.Element("Node", name=name, id=ident, x="0", y="0", **attrs)
    parent.insert(list(parent).index(moved[0]), wrapper)
    for child in moved:
        parent.remove(child)
        wrapper.append(child)
    return wrapper


def lips(smile):
    """Pursed lips, drawn in front of the regular mouths, centered on the wrapper origin."""
    group = ET.Element("Node", name="Sip", id="0:9110", x="-1", y="7", opacity="0",
                       scaleX="0.5", scaleY="0.5")
    for name, ident, w, h, fill, stroke in (
        ("SipHole", "0:9112", "5", "4.4", "462F00", None),
        ("SipLips", "0:9111", "13", "11.5", "D9785E", "544419"),
    ):
        shape = ET.SubElement(group, "Shape", name=name, id=ident, x="0", y="0", rotation="0.0")
        ET.SubElement(shape, "Ellipse", width=w, height=h)
        ET.SubElement(ET.SubElement(shape, "Fill"), "SolidColor", colorValue=fill)
        if stroke:
            line = ET.SubElement(shape, "Stroke", thickness="3.4", cap="1", join="1")
            ET.SubElement(line, "SolidColor", colorValue=stroke)
    smile.insert(0, group)


def add_sip(board):
    machine = board.find("StateMachine")
    lean = wrap(board, "Posture", ["PostureArt"], "SipLean", "0:9100")
    neck = wrap(board, "Neck", ["NeckArt"], "SipNeck", "0:9101")
    head = wrap(board, "Head", ["HeadArt"], "SipHead", "0:9102")
    looks = [wrap(board, f"{side}Blink", [f"{side}Gaze"], f"{side}Look", f"0:{9103 + i}")
             for i, side in enumerate(["Left", "Right"])]
    lids = [wrap(board, f"{side}Relax", [f"{side}Blink"], f"{side}Droop", f"0:{9105 + i}")
            for i, side in enumerate(["Left", "Right"])]
    reach = wrap(board, "TeachElbow", ["TeachForearm"], "SipReach", "0:9107")
    mouths = ["Wonder", "Query", "Laugh", "Happy", "Warm"]
    expressive = wrap(board, "Smile", mouths, "Expressive", "0:9108")
    lips(node(board, "Smile"))
    sip = node(board, "Sip")

    poses = {}
    for index, title in enumerate(["sip_rest", "sip_hold"]):
        clip = ET.Element("LinearAnimation", name=title, id=f"0:{9120 + index}", fps="60",
                          duration="60", loopValue="loop")
        board.insert(list(board).index(machine), clip)
        hold = index == 1

        def pose(target, prop, rest, value):
            journey.track(clip, target, prop, [value if hold else rest])

        for prop, value in LEAN.items():
            pose(lean, prop, 0, value)
        for prop, value in NECK.items():
            pose(neck, prop, 0, value)
        for prop, value in HEAD.items():
            pose(head, prop, 0, value)
        # The right eye is mirrored with scaleX -1, so its sideways glance flips.
        for look, sign in zip(looks, (1, -1)):
            pose(look, "x", 0, sign * GAZE[0])
            pose(look, "y", 0, GAZE[1])
        for lid in lids:
            pose(lid, "scaleY", 1, LIDS)
        pose(reach, "rotation", 0, REACH)
        pose(expressive, "opacity", 1, 0)
        pose(expressive, "x", 0, -1)
        pose(expressive, "y", 0, 5.5)
        pose(expressive, "scaleX", 1, 0.2)
        pose(expressive, "scaleY", 1, 0.25)
        pose(sip, "opacity", 0, 1)
        pose(sip, "scaleX", 0.5, 1)
        pose(sip, "scaleY", 0.5, 1)
        poses[title] = clip

    first_layer = machine.find("StateMachineLayer")
    machine.insert(list(machine).index(first_layer), ET.Element(
        "StateMachineBool", name="isSipping", id="0:9130", value="false"))
    layer = ET.SubElement(machine, "StateMachineLayer", name="Sip", id="0:9131")
    entry = ET.SubElement(layer, "EntryState")
    ET.SubElement(entry, "StateTransition", stateToId="0:9132")
    states = [ET.SubElement(layer, "AnimationState", id=f"0:{9132 + i}",
                            animationId=poses[title].get("id"))
              for i, title in enumerate(["sip_rest", "sip_hold"])]
    for source, target, flag in ((states[0], states[1], "0"), (states[1], states[0], "1")):
        # opValue 0 waits for true and 1 for false, as in the source rig.
        transition = ET.SubElement(source, "StateTransition", stateToId=target.get("id"),
                                   duration=str(BLEND_MS), enableEarlyExit="true",
                                   interpolationType="cubic", interpolatorId="0:128")
        ET.SubElement(transition, "TransitionBoolCondition", inputId="0:9130", opValue=flag)


def build():
    source = journey.SOURCES / "wulan" / "rml"
    markup, = source.glob("*.rml")
    tree = ET.parse(markup)
    board = tree.find("Artboard")
    journey.add_poses(board, "wulan")
    add_sip(board)
    with TemporaryDirectory() as temp:
        staging = Path(temp) / "rml"
        staging.mkdir()
        tree.write(staging / markup.name, encoding="utf-8", xml_declaration=True)
        shutil.copyfile(source / "build.ts", staging / "build.ts")
        subprocess.run(["bun", "build.ts"], cwd=staging, check=True)
        rig = Path(temp) / "wulan.riv"
        subprocess.run(["openrive", "validate", str(rig)], check=True)
        shutil.copyfile(rig, OUTPUT)
    print(OUTPUT)


if __name__ == "__main__":
    build()
