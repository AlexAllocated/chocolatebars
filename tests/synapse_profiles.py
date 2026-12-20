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
# Unchanged keys pass through the physical factory layout.
rows = "TILDE 1 2 3 4 5 TAB Q W E R T CAPS_LOCK A S D F G LEFT_SHIFT Z X C V LEFT_CTRL B I SPACEBAR"
sources = {f"K{i}": "KEY_" + name for i, name in enumerate(rows.split(), 1)}
sources.update(K28="KEY_FN", K29="DKM_KEYPAD_103", K30="DKM_KEYPAD_104", K31="KEY_ID_RIGHT_STICK_BTN",
               PADN="KEY_UP_ARROW", PADE="KEY_RIGHT_ARROW", PADS="KEY_DOWN_ARROW", PADW="KEY_LEFT_ARROW")
assert sources.keys() == expected.keys()
mapping = {m["inputID"]: m for m in profiles["V2-Pro"]}
assert len(mapping) == len(profiles["V2-Pro"]) == 12
for control, source in sources.items():
    key = expected[control]
    target = {"SPACE": "SPACEBAR", chr(96): "TILDE"}.get(key, key)
    if control.startswith("PAD"):
        target += "_ARROW"
        kind, group = "KeyInput", 4
    elif control in ("K28", "K29", "K30", "K31"):
        kind, group = "DKMInput", 1 if control == "K31" else 2
    elif source == "KEY_" + target:
        assert source not in mapping
        continue
    else:
        kind, group = "AnalogInput", 2
    action = mapping.pop(source)
    assert action["inputType"] == kind and action["isHyperShift"] is False
    if kind == "AnalogInput":
        action, second = action["mapping"]
        assert second["outputType"] == "defaultGroup"
        assert action["actuationPoint"] == {"0": 19656, "1": 18018}
    assert action["outputType"] == "keyboardGroup"
    assert action["keyboardGroup"] == {"key": "KEY_" + target, "modifiers": [], "keyGroup": group}, control
assert not mapping
print("Checked all three Synapse profiles and all 31 V2 Pro controls plus four stick directions.")
