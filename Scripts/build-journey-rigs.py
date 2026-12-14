"""Run with python3, Bun and OpenRive. Source rigs stay in AdibasaLM/characters.
Set CHARACTERS_ROOT and OPENRIVE_ROOT for non-default checkout locations.
The app ships the compiled files and needs no authoring tools at build time.
"""
from copy import deepcopy
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

PROJECT = Path(__file__).resolve().parents[1]
SOURCES = Path(os.environ.get("CHARACTERS_ROOT", PROJECT.parent / "AdibasaLM/characters"))
WAVES = {
    # Pivot, outward angle, inward angle (radians). Start with each rig's open palm.
    "wulan": ("TeachForearm", -0.92, -0.32),
    "bima": ("Listening palm", 0.34, -0.28),
    "cak_rudi": ("EarCup", -0.34, 0.02),
    "sinta": ("RightArm", -2.18, -2.76),
}


def track(clip, node, prop, values):
    target = clip.find(f"KeyedObject[@objectId='{node.attrib['id']}']")
    if target is None:
        target = ET.SubElement(clip, "KeyedObject", objectId=node.attrib["id"])
    previous = target.find(f"KeyedProperty[@property='{prop}']")
    if previous is not None:
        target.remove(previous)
    keys = ET.SubElement(target, "KeyedProperty", property=prop)
    for i, value in enumerate(values):
        frame = round(int(clip.get("duration")) * i / max(1, len(values) - 1))
        ET.SubElement(keys, "KeyFrameDouble", frame=str(frame), value=str(value),
                      interpolationType="cubic", interpolatorId="0:128")


def add_poses(board, name):
    machine = board.find("StateMachine")
    layer = machine.find("StateMachineLayer[@name='BasePose']")
    machine.insert(list(machine).index(layer), ET.Element(
        "StateMachineNumber", name="journeyPose", id="0:9000", value="0"))
    idle = board.find("LinearAnimation[@name='idle']")
    states = {0: layer.find(f"AnimationState[@animationId='{idle.get('id')}']")}

    def pose(index, title, source, duration):
        clip = deepcopy(board.find(f"LinearAnimation[@name='{source}']"))
        for key in clip.iter("KeyFrameDouble"):
            key.set("frame", str(round(int(key.get("frame")) * duration / int(clip.get("duration")))))
        clip.attrib.update(name=title, id=f"0:{9010 + index}", duration=str(duration))
        board.insert(list(board).index(machine), clip)
        states[index] = ET.SubElement(layer, "AnimationState", id=f"0:{9020 + index}",
                                      animationId=clip.get("id"))
        return clip

    if name == "mascots":
        walk = pose(1, "walk", "idle", 40)
        ride = pose(2, "ride", "idle", 216)
        body = board.find(".//Node[@name='BodyGroup']")
        track(idle, body, "y", [0])
        track(walk, body, "y", [0, -7, 0, -7, 0])
        track(walk, body, "rotation", [-0.04, 0.04, -0.04])
        track(ride, body, "y", [18, 15, 18])
        track(ride, body, "scaleY", [0.96, 0.97, 0.96])
        for i, side in enumerate(["Left", "Right"]):
            arm = board.find(f".//Node[@name='{side}ArmGroup']")
            track(walk, arm, "rotation", [0.24, -0.24, 0.24])
            track(ride, arm, "rotation", [(-1 if i == 0 else 1) * 0.42])
            # Each shoe style must follow the same foot, including bare hooves.
            feet = board.findall(f".//Node[@name='{side}Foot']")
            for j, shoe in enumerate(feet):
                shoe.set("id", f"0:{9030 + i * 2 + j}")
            feet += [board.find(f".//Shape[@name='{side}{part}']") for part in ("Leg", "Hooves")]
            for part in feet:
                x, y = int(part.get("x", 0)), int(part.get("y", 0))
                track(idle, part, "x", [x])
                track(idle, part, "y", [y])
                step = 11 if i == 0 else -11
                track(walk, part, "x", [x - step, x + step, x - step])
                lift = [0, -16, 0, 7, 0] if i == 0 else [0, 7, 0, -16, 0]
                track(walk, part, "y", [y + delta for delta in lift])
                track(ride, part, "x", [x - step])
                track(ride, part, "y", [y - 24])
    else:
        pivot, start, end = WAVES[name]
        wave = pose(3, "wave", "listening", 36)
        track(wave, board.find(f".//Node[@name='{pivot}']"), "rotation", [start, end, start])

    # Keep the original chat transitions. The map sends no chat flags.
    for source, state in states.items():
        for dest, target in states.items():
            if source == dest:
                continue
            transition = ET.SubElement(state, "StateTransition", stateToId=target.get("id"),
                                       duration="120", enableEarlyExit="true")
            ET.SubElement(transition, "TransitionNumberCondition", inputId="0:9000",
                          opValue="equal", value=str(dest))


def build():
    with TemporaryDirectory() as temp:
        staging = Path(temp) / "rml"
        staging.mkdir()
        for name in ["mascots", *WAVES]:
            source = SOURCES / name / "rml"
            markup, = source.glob("*.rml")
            tree = ET.parse(markup)
            add_poses(tree.find("Artboard"), name)
            tree.write(staging / markup.name, encoding="utf-8", xml_declaration=True)
            shutil.copyfile(source / "build.ts", staging / "build.ts")
            subprocess.run(["bun", "build.ts"], cwd=staging, check=True)
            subprocess.run(["openrive", "validate", str(Path(temp) / f"{name}.riv")], check=True)
        for rig in Path(temp).glob("*.riv"):
            shutil.copyfile(rig, PROJECT / "adibasa/Resources/Rive" / rig.name)


if __name__ == "__main__":
    build()
