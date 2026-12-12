"""Build the distributable Razer Synapse 4 keymaps using only the Python stdlib."""
import base64
import hashlib
import json
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

OUT = Path(__file__).resolve().parents[1] / "profiles"
MODELS = {"V2": (555, "Razer Tartarus V2"), "Pro": (580, "Tartarus Pro")}
FINGER_INPUTS = (
    "1 2 3 4 5 TAB Q W E R CAPS_LOCK A S D F LEFT_SHIFT Z X C"
).split()
FINGER_OUTPUTS = "12345QWERTASDFGZXCV"


def compact(value, *, sorted_keys=False):
    return json.dumps(value, separators=(",", ":"), sort_keys=sorted_keys, ensure_ascii=False)


def assignment(input_id, output_key, input_type):
    keyboard = {
        "outputType": "keyboardGroup",
        "keyboardGroup": {
            "keyGroup": 2 if output_key in ("F6", "F7", "F8") else 1,
            "key": "KEY_" + output_key,
            "modifiers": [],
        },
    }
    entry = {"inputType": input_type, "inputID": input_id, "isHyperShift": False}
    if input_type == "AnalogInput":
        # The original Pro stores two actuation stages, even for a single keystroke.
        # The second stage has no additional assignment.
        point = {"0": 105, "1": 105}
        entry["mapping"] = [
            {**keyboard, "actuationPoint": point},
            {"outputType": "defaultGroup", "isDefault": True, "actuationPoint": point},
        ]
    else:
        entry.update(keyboard)
    return entry


def export(model):
    product_id, device_name = MODELS[model]
    finger_type = "AnalogInput" if model == "Pro" else "KeyInput"
    mappings = [
        assignment("KEY_" + source, target, finger_type)
        for source, target in zip(FINGER_INPUTS, FINGER_OUTPUTS, strict=True)
        if source != target
    ]
    mappings.extend([
        assignment("KEY_LEFT_ALT", "B", "KeyInput"),
        assignment("KEY_SPACEBAR", "L", finger_type),
        assignment("ScrollUp", "F6", "MouseInput"),
        assignment("ScrollButton", "F7", "MouseInput"),
        assignment("ScrollDown", "F8", "MouseInput"),
    ])
    namespace = f"https://github.com/AlexAllocated/chocolatebars/profiles/{model}/"
    keymap = {"name": "ChocolateBars", "guid": str(uuid5(NAMESPACE_URL, namespace + "keymap")),
              "slot": "1", "mappings": mappings}
    profile = {
        "name": "ChocolateBars",
        "guid": str(uuid5(NAMESPACE_URL, namespace + "profile")),
        "switchOffLighting": {"isDisplayOn": False, "isIdleEnabled": False, "idleMinutes": 1},
        "brightness": {"isEnabled": True, "value": 100},
        "quickEffects": {"selectedEffectId": 3},
        "directionMode": 1,  # Factory cardinal arrows, with corners composed on the D-pad.
        "mappings": [],
        "keymaps": [keymap],
        "activeKeymapId": keymap["guid"],
    }
    if model == "Pro":
        keymap["dpadMode"] = 1
        profile["actuationPoint"] = {"0": 105, "1": 105}
    payload = base64.b64encode(compact(profile).encode()).decode("ascii")
    normalized = compact(profile, sorted_keys=True).replace("<", r"\u003C")
    digest = hashlib.md5(normalized.encode(), usedforsecurity=False).hexdigest()
    return {"productId": product_id, "deviceName": device_name, "category": "KEYPAD",
            "profiles": [{"name": "ChocolateBars", "payload": payload, "hash": digest}],
            "macros": []}


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for model in MODELS:
        (OUT / f"ChocolateBars-Tartarus-{model}.synapse4").write_text(compact(export(model)) + "\n")
