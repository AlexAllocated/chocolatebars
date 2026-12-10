# Inputs and layers

Dropping an ability on an unconfigured keyboard key binds its letter or number for the current character. A saved ability from an earlier build uses the same default after reload. Capture an input to customize the key, or choose **Clear input binding** to use its abilities by mouse only. If another HandCaster control already owns that input, rebind or clear it before assigning the ability.

On Tartarus, use **Bind input** to capture the signal WoW receives from your device. HandCaster checks for duplicate assignments within each device family. Captured inputs follow the same movement protection as keyboard keys.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

HandCaster checks WoW’s movement commands when you log in and when your bindings change. On a matching visible key, the arrow indicates the actual command, including a different direction explicitly bound to a modified chord. A Base movement binding carries through each modifier layer with movement enabled. If WoW binds movement only on a modified chord, that chord gets protection independently. Both primary and alternate movement bindings are recognized.

In **Settings → AddOns → HandCaster → Appearance**, choose a modifier layer. With **Modified movement keys** on, its movement keys show arrows and reject ability drops. Turn the switch off to display ordinary keys and assign abilities on that layer. An empty key follows HandCaster’s usual input rules. Turning the switch back on restores movement without deleting the layer’s saved abilities. Base movement keys always reject new abilities.

When upgrading, profiles that previously allowed modified movement assignments start with all seven modifier switches off. Profiles that protected movement start with all seven on.

On a Tartarus, capture the signal each control actually emits. For a pad whose signals have no native movement binding, choose the movement command for each cardinal in the control type menu. If the pad emits simultaneous cardinals for a diagonal, leave that diagonal unmapped and use its two cardinals. Capture a diagonal separately only if the device emits a distinct signal.

For a first test, use a single ordinary keyboard or numpad input you can spare. Test extended function keys individually in Capture input if your Synapse configuration exposes them. F13-F24, OS-reserved keys, Num Lock variants, left/right modifier distinctions and independent diagonals depend on the device, OS and client. This version does not ship a presumed universal mapping.

On Base, each form or stance WoW reports for the character can override individual keys. Untouched keys inherit Default Base. A key assigned only in a stance is an assigned HandCaster input and can be empty in other stances. Modifier layers and protected movement keys are shared. Stance assignments follow the form’s spell identity if learning another form changes the order on the stance bar.

Only visible keys on the selected layout receive overrides. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD to release all temporary bindings. Clearing an ordinary ability key’s final assignment also releases that input.
