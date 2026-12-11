My wife Nikki and I used to lay out our WoW action bars like the left half of a keyboard. We'd line up the rows, bind every slot to the key that belonged there, then build a second set of bars and do all the bindings again for Shift. I really liked playing that way. I could glance at my bars and know where a spell was under my hand. I just got tired of going through the keybindings every time I wanted to change the layout.

That's why I made **ChocolateBars**. You drop a spell on F and it's bound to F. You can have a second bar for Shift like Nikki and I did, or have one bar change when you hold Shift.

Nikki came up with the name. We've been watching *Holiday Baking Championship* together while I work on the addon on the couch. She said the little keyboard looked like a chocolate bar, and I thought that was brilliant.

[![Full Milk Chocolate keyboard with the default left wrapper and spell mappings](https://media.forgecdn.net/attachments/2375/575/1-full-keyboard-jpg.jpg)](https://media.forgecdn.net/attachments/2375/575/1-full-keyboard-jpg.jpg)

## Getting started

Type **/chocolatebars** and pick the full keyboard, left half, or right half. Outside combat, drag a spell from your spellbook onto a key. Press the key or click its icon to cast. The arrows show your movement keys. Plain W stays protected, but you can put an ability on Shift+W.

If you'd rather copy spells from your Blizzard bars, turn on **General > Show Blizzard bars**. ChocolateBars hides them by default. Assigning an ability replaces the WoW shortcut on that exact key and modifier. You can restore the shortcut later in WoW Keybindings.

[![Left-hand and right-hand Milk Chocolate keyboards with their default wrapper orientations](https://media.forgecdn.net/attachments/2375/576/2-left-and-right-keyboards-jpg.jpg)](https://media.forgecdn.net/attachments/2375/576/2-left-and-right-keyboards-jpg.jpg)

## Layers and layouts

I like having Base and Shift side by side so I can see both sets of spells. To do that, add a bar in **Bars** and give it the Shift layer. If you'd rather save the space, leave Shift on the Base bar. It will switch when you hold Shift and switch back when you let go. Ctrl, Alt and their combinations work the same way, for eight layers in all.

[![Shift, Ctrl and Alt light up the bar that owns the held layer](https://media.forgecdn.net/attachments/2375/611/3-switch-and-highlight-modifier-layers-gif.gif)](https://media.forgecdn.net/attachments/2375/611/3-switch-and-highlight-modifier-layers-gif.gif)

Open the padlock to rearrange things. Drag a spell onto an occupied key and the old spell goes onto your cursor so you can put it somewhere else. If you're looking for a macro, bag item, mount, toy, equipment set, spell flyout or WoW shortcut, you can find those under **Choose Mapping** in Settings.

You can also drag bars by their titles. Bring two ends together and they'll snap into a row. Pull them apart and their wrappers come back. Blizzard Edit Mode saves bar positions and sizes for each profile.

[![Two Milk Chocolate left-hand bars snapping together and breaking apart](https://media.forgecdn.net/attachments/2375/608/1-snap-left-hand-bars-gif.gif)](https://media.forgecdn.net/attachments/2375/608/1-snap-left-hand-bars-gif.gif)

## Stances and forms

If you play a druid, you probably want a few keys to do something different when you're a bear. You only have to set up those keys. **Default Base** is what every stance or form uses for an unmodified key unless you give that particular form a different assignment.

Say you put **Rejuvenation on F** in Default Base. Bear and Cat both inherit it. Now enter Bear Form outside combat, let go of your modifiers, and drop **Maul** on F. You've changed one key in Bear Form. Cat still has Rejuvenation, and so does Default Base. Since Bear was borrowing that heal, there's nothing to pick up on the cursor.

Here's where inheritance matters. Change Default Base's F to **Regrowth**. Cat picks up the change immediately. Bear keeps Maul. If you decide you want Bear to follow Base again, select Bear's F and choose **Options > Remove stance override**. You'll get Regrowth, the spell on Base *now*. If you want F to stay blank in one form, choose **Leave empty in this stance** instead. It stays empty through later Base changes until you remove that override. You can also leave a key empty on Default Base and give it an ability only in Bear Form.

[![F in Default Base, Bear Form and Cat Form as the default spell changes and overrides are added or removed](https://media.forgecdn.net/attachments/2375/759/12-how-stance-keys-inherit-from-base-gif.gif)](https://media.forgecdn.net/attachments/2375/759/12-how-stance-keys-inherit-from-base-gif.gif)

You can set this up without shifting back and forth. In **Key mappings**, select **Base** and use the stance dropdown to edit **Default Base** or any learned form directly. **Follow current stance** edits whichever form you're in. Once set up, the keys and HUD switch with you in combat. Modified keys are shared across forms, so if you put Moonfire on **Shift+F**, that mapping stays the same in Bear and Cat. You can also keep separate mappings for specializations and talent loadouts.

## Flavors and wrappers

The default is a full Milk Chocolate keyboard wrapped on the left. There are 24 flavors, including Neapolitan, Peanut Butter Chocolate and Cookies & Cream. You can use one flavor everywhere or give a layer its own. A different color for Shift makes it easy to see which layer you're on. Wrap the left end, the right end, both ends, or leave the bar unwrapped.

[![Full keyboard with a left wrapper cycling through all 24 chocolate flavors](https://media.forgecdn.net/attachments/2375/580/6-chocolatebars-flavor-collection-gif.gif)](https://media.forgecdn.net/attachments/2375/580/6-chocolatebars-flavor-collection-gif.gif)

**ChocolateBars works on WoW Retail and WoW Forever.** The player guide has more examples, including mouseover healing, vehicle controls and combat feedback. You can see the different layouts in the gallery. [Player guide](https://github.com/AlexAllocated/chocolatebars/blob/main/docs/PLAYER_GUIDE.md) | [Gallery](https://www.curseforge.com/wow/addons/chocolatebars/gallery)

If something behaves oddly, type **/chocolatebars diag** and include the report when you [open a bug on GitHub](https://github.com/AlexAllocated/chocolatebars/issues).
