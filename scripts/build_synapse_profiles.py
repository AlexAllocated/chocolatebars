"""Build the distributable Razer Synapse 4 keymaps using only the Python stdlib."""
import base64
import hashlib
import json
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

OUT = Path(__file__).resolve().parents[1] / "profiles"
MODELS = {
    "V2": (555, "Razer Tartarus V2"),
    "Pro": (580, "Tartarus Pro"),
    "V2-Pro": (747, "Tartarus V2 Pro"),
}
FINGER_INPUTS = (
    "1 2 3 4 5 TAB Q W E R CAPS_LOCK A S D F LEFT_SHIFT Z X C"
).split()
FINGER_OUTPUTS = "12345QWERTASDFGZXCV"


def compact(value, *, sorted_keys=False):
    return json.dumps(value, separators=(",", ":"), sort_keys=sorted_keys, ensure_ascii=False)


def assignment(input_id, output_key, input_type, *, v2_pro=False):
    group = 1
    if output_key.endswith("_ARROW"):
        group = 4
    elif output_key.startswith("F") and output_key[1:].isdigit():
        group = 2
    keyboard = {
        "outputType": "keyboardGroup",
        "keyboardGroup": {
            "keyGroup": group,
            "key": "KEY_" + output_key,
            "modifiers": [],
        },
    }
    entry = {"inputType": input_type, "inputID": input_id, "isHyperShift": False}
    if input_type == "AnalogInput" and v2_pro:
        # The V2 Pro stores per-key thresholds in sensor units. The profile-wide
        # value is in millimeters. Use the 1.2 mm default with no second action.
        point = {"0": 19656, "1": 18018}
        entry["mapping"] = [
            {**keyboard, "actuationPoint": point},
            {"outputType": "defaultGroup", "actuationPoint": point},
        ]
    elif input_type == "AnalogInput":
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


def original_mappings(model):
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
    return mappings


def v2_pro_mappings():
    # Only the four wide keys differ from the factory finger rows.
    mappings = [
        assignment("KEY_" + source, f"F{n}", "AnalogInput", v2_pro=True)
        for n, source in enumerate(("TAB", "CAPS_LOCK", "LEFT_SHIFT", "LEFT_CTRL"), 6)
    ]
    # Physical order from the top of the thumb bar, then the stick click.
    # Some Synapse builds discard these four DKM inputs during import.
    mappings.extend([
        assignment("KEY_FN", "F10", "DKMInput"),
        assignment("DKM_KEYPAD_103", "F11", "DKMInput"),
        assignment("DKM_KEYPAD_104", "F12", "DKMInput"),
        assignment("KEY_ID_RIGHT_STICK_BTN", "L", "DKMInput"),
    ])
    # The V2 Pro's factory joystick outputs axes even in digital mode.
    for direction in ("UP", "RIGHT", "DOWN", "LEFT"):
        key = direction + "_ARROW"
        mappings.append(assignment("KEY_" + key, key, "KeyInput"))
    return mappings


def export(model):
    product_id, device_name = MODELS[model]
    mappings = v2_pro_mappings() if model == "V2-Pro" else original_mappings(model)
    namespace = f"https://github.com/AlexAllocated/chocolatebars/profiles/{model}/"
    keymap = {"name": "ChocolateBars", "guid": str(uuid5(NAMESPACE_URL, namespace + "keymap")),
              "slot": "1", "mappings": mappings}
    profile = {
        "name": "ChocolateBars",
        "guid": str(uuid5(NAMESPACE_URL, namespace + "profile")),
        "switchOffLighting": {"isDisplayOn": False, "isIdleEnabled": False, "idleMinutes": 1},
        "brightness": {"isEnabled": True, "value": 100},
        "quickEffects": {"selectedEffectId": 3},
        "directionMode": 1,  # Four-way digital input.
        "mappings": [],
        "keymaps": [keymap],
        "activeKeymapId": keymap["guid"],
    }
    if model == "Pro":
        keymap["dpadMode"] = 1
        profile["actuationPoint"] = {"0": 105, "1": 105}
    elif model == "V2-Pro":
        keymap.update(thumbstickOutput="right", thumbstickOrientation="normal")
        profile.update(
            actuationPoint={"0": 1.2, "1": 1.2}, pollingRate=1000,
            bottomDeadzone={"value": "medium"}, continuousRapidTrigger=False,
            isEnableKeyboardKeys=True, isGamepadOverride=False,
            snapTap={"isEnabled": False, "keyList": []},
            singleKeySnapTap={"isEnabled": False, "keyList": []},
            interruptKey={"isEnabled": False, "interrupts": ["KEY_ANY"]},
            dualKeypressPriority={"isEnabled": False, "keys": []},
        )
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
