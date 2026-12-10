# HandCaster

HandCaster places your abilities on a rendered Tartarus V2 or ANSI keyboard. The keyboard shows the A-Z keys and the top-row digits 0-9. Choose both hands, the left hand, or the right hand. The three views share assignments.

## Assign your first spell

1. Outside combat, pick up a spell from a Blizzard action bar and drop it directly on a HandCaster key. If you used Shift to unlock the source bar, release Shift before dropping to assign the Base layer. The highlight and tooltip identify the receiving control and layer. The spell should remain on the original bar.
2. Right-click that HUD key to open **Settings → AddOns → HandCaster**. Select **Bind input**, press the physical key or wheel direction, and confirm the detected input. The HUD icon can also be clicked without a physical binding.
3. Select **Shift** in the layer menu and assign a second ability. Hold Shift in gameplay to see that assignment. A mouse programmed to emit Shift works the same way.

**Choose spell** opens a searchable list of active, learned spells inside Blizzard Settings. This works without dragging or opening the spellbook. Spellbook spells, bag items and uniquely named macros can also be dropped on the HUD, the settings diagram or the assignment card. A reserved movement or modifier key will explain why it cannot receive an ability.

## Configure the HUD

Open the native AddOns page with **/handcaster** or **/hc** when available. **/handcaster status** reports the client build, device, mode and override count.

**Controls** selects the device, layer and physical control. Use the control type menu for native movement. **Options** contains copy, move, swap, remove and reset operations. To transfer an assignment, choose the operation, select a destination key and layer, then apply it.

**Appearance** controls the layer presentation, artwork, optional palm rest, size and opacity. To move a view, open **Esc → Edit Mode** or **Move in Edit Mode**. Select and drag anywhere on the HandCaster device, even with its ordinary header locked. Separate layer views can each be moved. The selection toolbar provides one-unit nudges and Undo. Positions are kept for the active Blizzard layout when available. Closing Edit Mode keeps the positions.

The player chooses all hardware mappings and assignments. HandCaster does not import native bindings or scan other action bars. An assigned physical input reserves its eight modifier combinations. Unassigned layers on that input are silent. Clearing its last assignment releases its temporary overrides. Device mappings are account-wide and ability assignments are character-specific.

## Development

The private Forever and Retail installs link to the Ubuntu checkout at `/home/alx/code/HandCaster`. Existing installs can load a development update with **/reload**.

Run in Ubuntu:

```sh
lua5.1 tests/test.lua
lua5.1 tests/interactions.lua
python3 scripts/package.py
```

Runtime textures ship in the addon. To rebuild the original device artwork, run `python3 scripts/art.py` with Blender, Lua 5.1 and Pillow available. Set `BLENDER` to the Linux Blender executable when using a portable install. [Live test checklist](docs/TESTING.md) · [Keybindings](docs/KEYBINDINGS.md)
