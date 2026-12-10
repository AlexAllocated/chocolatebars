# HandCaster

HandCaster places your abilities on a rendered Tartarus V2 or ANSI keyboard. The keyboard shows the A-Z keys and the top-row digits 0-9. Choose both hands, the left hand, or the right hand. The three views share assignments.

## Assign your first spell

1. In a keyboard view, drop a spell from your spellbook onto **F** outside combat. Press **F** to cast it. To copy from a Blizzard action bar, choose **Appearance → Show Blizzard bars** first. Release any bar-unlock modifier before dropping onto the Base layer.
2. On Tartarus, right-click the assigned HUD key, choose **Bind input** in Settings and press the physical control to capture its signal. On a keyboard, use this option when you want a different input from the key shown.
3. Select **Shift** in the layer menu and assign a second ability. Hold Shift in gameplay to see that assignment. A mouse programmed to emit Shift works the same way.

**Choose spell** opens a searchable list of active, learned spells inside Blizzard Settings. This works without dragging or opening the spellbook. Spellbook spells, bag items and uniquely named macros can also be dropped on the HUD, the settings diagram or the assignment card. A reserved movement or modifier key will explain why it cannot receive an ability.

## Configure the HUD

Open the native AddOns page with **/handcaster** or **/hc** when available. **/handcaster status** reports the client build, device, mode and override count.

**Controls** selects the device, layer and physical control. Use the control type menu for native movement. **Options** contains copy, move, swap, remove and reset operations. To transfer an assignment, choose the operation, select a destination key and layer, then apply it.

**Appearance** controls the layer presentation, artwork, optional palm rest, size and opacity. To move a view, open **Esc → Edit Mode** or **Move in Edit Mode**. Select and drag anywhere on the HandCaster device, even with its ordinary header locked. Separate layer views can each be moved and scaled. Use **−** or **+** beside **Size** on the selection toolbar to resize the selected view in 5% steps, from 50% to 150%. **Undo** restores the previous move or size. Position and size follow the active Blizzard layout when available. Closing Edit Mode keeps the positions.

HandCaster hides Blizzard action bars 1–8 by default. **Show Blizzard bars** brings them back while HandCaster is running, and disabling the HUD restores Blizzard’s own visibility settings. Vehicle, possession, pet, stance, and extra-action controls remain available.

A keyboard key uses its own letter or digit when you assign an ability. A captured input takes precedence. HandCaster does not import native bindings or scan other action bars. An assigned physical input reserves its eight modifier combinations. Unassigned layers on that input are silent. Clearing its last assignment releases its temporary overrides. Device mappings are account-wide and ability assignments are character-specific.

## Development

The private Forever and Retail installs link to the Ubuntu checkout at `/home/alx/code/HandCaster`. Existing installs can load a development update with **/reload**.

Run in Ubuntu:

```sh
lua5.1 tests/test.lua
lua5.1 tests/interactions.lua
lua5.1 tests/blizzard_bars.lua
python3 scripts/package.py
```

Runtime textures ship in the addon. To rebuild the original device artwork, run `python3 scripts/art.py` with Blender, Lua 5.1 and Pillow available. Set `BLENDER` to the Linux Blender executable when using a portable install. [Live test checklist](docs/TESTING.md) · [Keybindings](docs/KEYBINDINGS.md)
