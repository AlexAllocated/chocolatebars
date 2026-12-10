# Inputs and layers

Dropping an ability on an unconfigured keyboard key binds its letter or number for the current character. A saved ability from an earlier build uses the same default after reload. Capture an input to customize the key, or choose **Clear input binding** to use its abilities by mouse only. If another HandCaster control already owns that input, rebind or clear it before assigning the ability.

On Tartarus, use **Bind input** to capture the signal WoW receives from your device. HandCaster checks for duplicate assignments within each device family. Each assigned input reserves its eight chords while that key is active.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

Movement assignments claim each chord for the same native movement command. Assign the four cardinals individually. If the pad emits simultaneous cardinals for a diagonal, leave that diagonal unmapped and use its two cardinals. Capture a diagonal separately only if the device emits a distinct signal.

For a first test, use a single ordinary keyboard or numpad input you can spare. Test extended function keys individually in Capture input if your Synapse configuration exposes them. F13-F24, OS-reserved keys, Num Lock variants, left/right modifier distinctions and independent diagonals depend on the device, OS and client. This version does not ship a presumed universal mapping.

Only visible keys on the selected layout receive overrides. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD or clear the final assignment to release the input; the normal WoW binding reappears.
