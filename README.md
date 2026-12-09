# HandCaster

Your abilities. At your fingertips.

HandCaster puts your WoW abilities where they sit on your physical keypad or keyboard. The private 0.1 development build targets WoW Forever and includes Retail loading metadata. Choose a Tartarus V2, a full 104-key US ANSI keyboard, or either keyboard half. Both halves share assignments with the full keyboard.

## Map your first ability

1. Enable HandCaster in the character-select AddOns list. Open **HandCaster** in WoW Settings or type **/handcaster**. **/hc** also works when available.
2. Select a device and click a physical control on the diagram. Choose **Capture input**, press the corresponding key without layer modifiers, then **Confirm input**. For a mouse modifier mapped through Synapse, use the modifier WoW receives.
3. Choose **Base** and drag a known spell from your spellbook onto the cell. Select **Shift** and repeat with a different spell. Items from your bags and uniquely named macros from the macro window work the same way. Assignments can also be clicked without mapping a physical input.
4. Close the editor. Hold Shift to see the second spell. Right-click a HUD key to edit it again. Typing **/handcaster status** shows the loaded build, active device, and installed override count.

An input becomes reserved when it has an action or movement command. An empty layer on a reserved ability key does nothing. Clearing the last action, clearing the input, or turning the HUD off releases its temporary bindings. HandCaster does not inspect or save your WoW keybindings.

## Movement and views

Click the **Move** selector to cycle through native movement commands. A movement control serves all eight modifier combinations. Configure both cardinal controls when a Tartarus diagonal emits two keys. A distinct diagonal signal can have its own assignment. Wheel ticks are unsuitable for sustained movement.

Use **View** to switch between a changing device and simultaneous layers. Select a layer and toggle **Layer view** to add or remove its fixed view. Size, opacity, and housing visibility apply to the selected view. Unlock **Position**, drag a HUD header, and lock again. Click a fixed-view icon to use the action it shows. Changing views preserves assignments.

Use **Copy**, **Move**, or **Swap**, select the destination control and layer, then press **Apply**. Within the same editor layer, drag one assigned cell onto another to swap them. Whole-layer clearing and control reset require a second click. Combat edits stay pending until combat ends.

## Installation and development

The Windows development links for Forever and Retail point to the same Ubuntu checkout at `/home/alx/code/HandCaster`. For a standalone install, extract the private package so the client sees `Interface/AddOns/HandCaster/HandCaster.toc`. Restart WoW if a running client does not discover the newly added folder.

Run from that checkout in Ubuntu:

```sh
lua5.1 tests/test.lua
python3 scripts/package.py
```

The textures are original and ship ready to use. Regenerate them with `python3 scripts/art.py` using Pillow. See [the live test checklist](docs/TESTING.md) and [input behavior](docs/KEYBINDINGS.md) in the source repository.
