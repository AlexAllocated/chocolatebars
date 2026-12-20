"""Check the distributed Synapse imports and the five-row keypad's actual WoW inputs."""
import base64
import json
from pathlib import Path
import runpy
import subprocess

root = Path(__file__).resolve().parents[1]
builder = runpy.run_path(root / "scripts/build_synapse_profiles.py")
profiles = {}
for model, product in (("V2", 555), ("Pro", 580), ("V2-Pro", 747)):
    path = root / "profiles" / f"ChocolateBars-Tartarus-{model}.synapse4"
    package = json.loads(path.read_text())
    assert package == builder["export"](model), f"Regenerate {path.name}"
    assert package["category"] == "KEYPAD" and package["productId"] == product
    assert not package["macros"]
    entry, = package["profiles"]
    profile = json.loads(base64.b64decode(entry["payload"], validate=True))
    assert profile["name"] == entry["name"] == "ChocolateBars"
    assert profile["directionMode"] == 1
    keymap, = profile["keymaps"]
    assert profile["activeKeymapId"] == keymap["guid"]
    if model == "V2-Pro":
        assert keymap["thumbstickOrientation"] == "rotated" and keymap["thumbstickOutput"] == "right"
    profiles[model] = keymap["mappings"]

# Check the outputs against the actual addon, including the four direction inputs.
layout = subprocess.check_output(["lua5.1", "-"], cwd=root, text=True, input="""
    dofile("tests/runtime.lua")
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
    end
    for _,k in ipairs(H.layouts.tartarusV2Pro.keys) do
        if k.profileInput then print(k.id,k.profileInput) end
    end
""")
expected = dict(line.split() for line in layout.splitlines())
# Factory switch IDs in physical order, independent of their reassigned keys.
rows = "TILDE 1 2 3 4 5 TAB Q W E R T CAPS_LOCK A S D F G LEFT_SHIFT Z X C V LEFT_CTRL B I SPACEBAR"
sources = {f"K{i}": "KEY_" + name for i, name in enumerate(rows.split(), 1)}
sources.update(K28="KEY_FN", K29="DKM_KEYPAD_103", K30="DKM_KEYPAD_104", K31="KEY_ID_RIGHT_STICK_BTN",
               PADN="KEY_UP_ARROW", PADE="KEY_RIGHT_ARROW", PADS="KEY_DOWN_ARROW", PADW="KEY_LEFT_ARROW")
assert sources.keys() == expected.keys()
wide = {sources[f"K{i}"] for i in (7, 13, 19, 24)}
mapping = {m["inputID"]: m for m in profiles["V2-Pro"] if not m["isHyperShift"]}
shifted = [m for m in profiles["V2-Pro"] if m["isHyperShift"]]
assert len(profiles["V2-Pro"]) == len(sources) + len(wide)
assert {m["inputID"] for m in shifted} == wide
for entry in shifted:
    first, second = entry["mapping"]
    assert first["keyboardGroup"] == {} and second["outputType"] == "defaultGroup"
assert len(set(expected.values())) == len(sources)
for control, source in sources.items():
    key = expected[control]
    target = key
    if control.startswith("PAD"):
        target += "_ARROW"
        kind, group = "KeyInput", 4
    elif control in ("K28", "K29", "K30", "K31"):
        kind, group = "DKMInput", 1 if control == "K31" else 2
    else:
        kind, group = "AnalogInput", 2 if target.startswith("F") and target[1:].isdigit() else 1
    action = mapping.pop(source)
    assert action["inputType"] == kind and action["isHyperShift"] is False
    if kind == "AnalogInput":
        action, second = action["mapping"]
        assert second["outputType"] == "defaultGroup"
        assert second["actuationPoint"] == {"0": 32760, "1": 31122}
        assert action["actuationPoint"] == ({"0": 19656, "1": 18018} if source in wide else second["actuationPoint"])
    assert action["outputType"] == "keyboardGroup"
    assert action["keyboardGroup"] == {"key": "KEY_" + target, "modifiers": [], "keyGroup": group}, control
assert not mapping
print("Checked all three Synapse profiles and all 31 V2 Pro controls plus four stick directions.")
