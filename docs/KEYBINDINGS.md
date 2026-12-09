# Inputs and layers

Map the signal that WoW captures when you press a physical control. WoW may receive the same token from a keyboard, keypad or mouse. HandCaster catches duplicate assignments within its device family. It never reads native or other-addon bindings. Confirming an input records the mapping. Adding an action reserves that input's eight chords.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

Movement assignments claim each chord for the same native movement command. Assign the four cardinals individually. If the pad emits simultaneous cardinals for a diagonal, leave that diagonal unmapped and use its two cardinals. Capture a diagonal separately only if the device emits a distinct signal.

For a first test, use a single ordinary keyboard or numpad input you can spare. Test extended function keys individually in Capture input if your Synapse configuration exposes them. F13-F24, OS-reserved keys, Num Lock variants, left/right modifier distinctions and independent diagonals depend on the device, OS and client. This version does not ship a presumed universal mapping.

Only visible keys on the selected layout receive overrides. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD or clear the final assignment to release the input; the normal WoW binding reappears.
