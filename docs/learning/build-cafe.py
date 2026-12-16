"""Bundle the café design study with the app's Rive files for offline viewing."""
from base64 import b64encode
from pathlib import Path
import argparse
import os

here = Path(__file__).resolve().parent
root = here.parents[1]
default = Path(os.environ.get("OPENRIVE_ROOT", root.parent / "OpenRive"))
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--runtime", type=Path, default=default / "node_modules/@rive-app/canvas-advanced")
parser.add_argument("--output", type=Path, default=root / "build/learning/cafe.html")
args = parser.parse_args()

def encode(path):
    return b64encode(path.read_bytes()).decode("ascii")

source = (here / "cafe.template.html").read_text()
runtime = (args.runtime / "canvas_advanced.mjs").read_text()
source = source.replace("/* RUNTIME */", runtime.rstrip().removesuffix("export default Rive;"))
source = source.replace("@WASM@", encode(args.runtime / "rive.wasm"))
for character in ("wulan", "bima"):
    source = source.replace(f"@{character}@", encode(root / "adibasa/Resources/Rive" / f"{character}.riv"))
args.output.parent.mkdir(parents=True, exist_ok=True)
args.output.write_text(source)
print(args.output)
