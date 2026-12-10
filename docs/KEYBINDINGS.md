# Inputs and layers

Dropping an ability on an unconfigured keyboard key binds its letter or number for the current character. A saved ability from an earlier build uses the same default after reload. Capture an input to customize the key, or choose **Clear input binding** to use its abilities by mouse only. If another ChocolateBars control already owns that input, rebind or clear it before assigning the ability.

On Tartarus, use **Bind input** to capture the signal WoW receives from your device. ChocolateBars checks for duplicate assignments within each device family. Captured inputs follow the same movement protection as keyboard keys.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

ChocolateBars checks both primary and alternate WoW movement bindings on login and when bindings change. On Base, a matching key shows its movement command and rejects ability drops. Directional commands show arrows. The seven modifier layers show ordinary keys. In the changing HUD, hold the modifier combination while dropping an ability. In separate views or Settings, drop directly onto the chosen layer.

ChocolateBars leaves an empty modified chord on a movement key available to WoW. An explicitly bound WoW movement chord such as Shift+D can also take a ChocolateBars ability. Dropping the ability removes that exact Shift+D shortcut from WoW. Clearing the ability leaves Shift+D unassigned. Existing assignments on formerly protected modifier layers are available immediately after upgrading.

On a Tartarus, capture the signal each control actually emits. For a pad whose signals have no native movement binding, choose **Base → Choose Mapping → Key Bindings** and select the movement command for each cardinal. When the command already has two shortcuts, choose which one to replace. If the pad emits simultaneous cardinals for a diagonal, leave that diagonal unmapped and use its two cardinals. Capture a diagonal separately only if the device emits a distinct signal.

For a first test, use a single ordinary keyboard or numpad input you can spare. Test extended function keys individually in Capture input if your Synapse configuration exposes them. F13-F24, OS-reserved keys, Num Lock variants, left/right modifier distinctions and independent diagonals depend on the device, OS and client. This version does not ship a presumed universal mapping.

On Base, each form or stance WoW reports for the character can override individual keys. Untouched keys inherit Default Base. A key assigned only in a stance is an assigned ChocolateBars input and can be empty in other stances. Modifier layers and protected movement keys are shared. Stance assignments follow the form’s spell identity if learning another form changes the order on the stance bar.

Only visible keys on the selected layout receive overrides. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD to release all temporary bindings. Clearing an ordinary ability key’s final assignment also releases that input.

**Choose Mapping** saves spells, items, uniquely named macros and collection actions on the selected ChocolateBars layer and stance. The **Key Bindings** tab writes the command to the current WoW binding set. If the set is shared account-wide, other characters using that set see the change. A native Base shortcut applies across stances, so choosing it replaces the control’s Default Base ability and stance overrides. Other modifier layers keep their assignments.

ChocolateBars displays the native shortcut that is currently bound, including its alternate key, without importing a character’s setup or changing bindings on login. Dropping or choosing an ability permanently removes the replaced shortcut from the active WoW binding set. Clearing an ability, disabling the addon or switching device views leaves that shortcut unbound. Assign the command again in **Blizzard Keybindings** or **Choose Mapping → Key Bindings** to bring it back.
