# Ways to play with ChocolateBars

On your first login, choose **Classic**, **Unwrapped**, **Keycaps** or **Outlined**. The welcome screen starts with **Full ANSI keyboard** and **Milk Chocolate**. Try a different **Preview device** or **Preview flavor**, then switch between **Base**, **Shift** and **Ctrl** to compare all four styles. These controls only change the samples. **Details** shows what each preset will change. Choose **Apply preset** when you're ready. **Keep defaults** or Escape starts you with Classic.

Compare the [default welcome screen](gallery/style-presets.png) with [Mint Chocolate on the Shift layer](gallery/style-presets-shift.png). These previews use the addon’s artwork and sample actions.

You can return to **Global → Appearance → Style presets** anytime. Classic plays the wrapper animation. Unwrapped keeps the chocolate without the paper. Keycaps keeps the individual chocolate keys on a transparent background. Outlined gives each key a thin border and color-codes the modifier layers. Both transparent styles show titles on hover.

If you used Minimal, your bars keep their **Actions only** artwork and the preset picker shows **Custom**. You can still choose **Actions only** under **Global → Appearance → Bar artwork**.

Presets set global artwork, titles, automatic unwrapping, key labels and borders. They keep your flavor, sound preferences, devices, mappings, bar positions and individual overrides. If your settings no longer match a preset, the button reads **Custom**. When you reopen the chooser, **Cancel** or Escape leaves your settings alone.

Your existing action-bar shortcuts work right away. For example, if WoW binds 1 to the first main-bar slot, ChocolateBars shows whatever you put there. The icon follows the active page, even with Blizzard's bars hidden.

If you usually remember a spell as "the thing on F," start there. Type **/chocolatebars**, choose your keyboard in the sidebar, then drop a spell on F outside combat. Press F or click its keycap. You can build out the rest a key at a time.

The circular arrow in the lower-right corner of the settings preview replays the wrapper. On **Global** you’ll see the preview and every visible HUD bar open together. On **Devices** it opens that device. On **Bars** it opens the selected bar and any snapped neighbors that share its cover. You can replay manually with automatic peels turned off.

**Want a shortcut?** Type **/chocolatebars tip**. Click the gold link at the end of a tip outside combat to open the relevant settings. Under **Global → Action bars** you can turn off **Startup tips** and still request one whenever you like.

## Pick a device and decide where your layers live

| What you want to do | Try this |
| --- | --- |
| Add a mouse alongside your keyboard | Choose **Devices → Add device**, then pick the matching side buttons. For a 12-button MMO mouse, use Numpad 1–9, 0, minus and plus in your mouse software. Check the [mouse setup table](../README.md#mouse-setup) for other layouts. |
| Use a Razer Tartarus | Choose **Devices → Add device**, select **Tartarus V2** or **Tartarus Pro** and choose **Get V2 profile** or **Get Pro profile**. Import the matching profile in Razer Synapse 4 and select **ChocolateBars**. The two models share key mappings and save layouts separately. |
| Keep your thumb controls the same while holding Shift | Select the mouse or the Tartarus thumb bar in the sidebar. Choose **Stay on Base** for one set of actions or **Follow modifiers** to give Shift its own assignments. |
| Use a Tartarus V2 Pro | Choose **Get V2 Pro profile** and [import it into Synapse 4](../profiles/README.md#tartarus-v2-pro). Check **Rotated** and four-way arrows. Synapse can silently skip 28 (F10), 29 (F11), 30 (F12) and the stick press (L). [Repair those four buttons](../profiles/README.md#check-the-four-thumb-buttons-after-import) in **Customize → Standard**. |
| See the whole keyboard | Start with the default full Milk Chocolate keyboard, wrapped on the left at 100%, centered near the bottom of the screen. The four rows of ten match the left and right halves. On QWERTY you get A through Z, the digits, semicolon, comma, period and slash. |
| Keep just one hand on screen | Choose **Left-hand keyboard** or **Right-hand keyboard** from the device dropdown. Each half has [four rows of five keys](gallery/keyboard-layouts.jpg) and starts with a left wrapper. Shared keys keep their assignments when you change keyboards. Each keyboard remembers its own bar arrangement. |
| Save space with one bar | Leave the layers on Base. Hold Shift, Ctrl, Alt, any pair, or all three to see the corresponding spells. Release them to return to Base. |
| See several layers at once | Choose **Add bar**, then assign layers to it. For example, let Base also show Alt and give a second bar Shift and Ctrl. Set its **Resting layer** to the one you want to see while another bar is active. You can click a spell on that resting layer. |
| Keep your bars in different places | Give movement and combat the center of the screen and park a utility layer off to the side. Each device has its own bars. Choose how to mark the active layer in **Global → Layer activity**. Each bar also has its own opacity. |
| Make a row, or a row plus a spare bar | Open the padlock and drag the title strip or an empty area to either free end of a neighbor. The touching ends unwrap and the group shares a gear and padlock. If there is just one gear on screen, it opens Global. With multiple groups, each gear opens its own bar settings. Add more bars at the ends, or leave some free. Drag empty space on any bar, including an attached thumb bar, to move the whole row. Pull an attached bar away by its title to restore its wrapper and independent size. Snapping and breaking have different pitches in game. |
| Swap devices in place | Choose **Devices → Change device**. The replacement keeps the center and scale of the snapped group in this Edit Mode profile. It shifts inward at the screen edge and shrinks only if moving it cannot make it fit. **Add device** gives the new device a separate position. |
| Switch between a keypad and keyboard | Copy your keypad layout in Blizzard **Edit Mode**. In the copy, choose **Devices → Change device → Left-hand keyboard**. If both devices are listed, enable only the one you want. Switching layouts will now switch devices and restore their positions. |
| Set up a different screen for raiding | In Blizzard **Edit Mode**, drag anywhere on the bar. Use the size controls to scale from 50% to 150% in 5% steps. Ctrl-drag snaps to the global grid. Alt-drag allows free placement near another bar. Undo restores the previous placement. Reset positions separates the bars in the current profile. Switching profiles restores the placement, scale and joins saved in each. |

Compare the [three keyboard sizes](gallery/1.9.3/keyboard-layouts.jpg), [five key layouts](gallery/1.9.3/key-layouts.jpg), [Tartarus models](gallery/1.9.0/tartarus-layouts.jpg) and [eight mouse layouts](gallery/1.9.0/mouse-layouts.jpg). See [all three device families together in WoW Forever](gallery/1.9.3/game-devices.jpg).

## Choose what a key does

Open **Key mappings**, pick a layer and key, then open **Choose Mapping**. The search looks in the selected category. For a shortcut, unlock **Arrange** and right-click a HUD key to open its settings.

| Mapping | One way to use it |
| --- | --- |
| Spell | Put a heal on F or an interrupt on Shift+F. Drag from the spellbook, choose a learned spell, or move a spell from a visible Blizzard bar. Hover the key to see the spell and its rank when the client supplies one. |
| Macro | Select an account or character macro. Matching names work across the two WoW tabs. Rename duplicates within the same tab first. |
| Bag item | Put a potion or Hearthstone somewhere you can reach. The key follows the item and can show its count. A check marks equipped gear. Crafted items and reagents can show their quality badge. |
| Mount or toy | Give a utility layer a favorite mount or toy. **Collections** lists owned entries. The toy list follows your Toy Box filters. |
| Combat pet | Drag a pet spell or order onto a key, or choose it under **Collections**. Middle-click a spell marked **A** to switch autocast on or off. Hover it to check the current state. Unlock **Arrange** to edit the key with a right-click. |
| Companion pet | Drag an individual companion from the Pet Journal or search **Collections** by its nickname or species. Renaming it keeps your shortcut. Choose the random pet action to use favorites when you have them. |
| Transmog outfit | Drag a saved outfit onto a key to toggle it. Map **Show Equipped Gear** to return to your gear’s appearance. **Collections** also lists your outfits. |
| Spell flyout | Put a learned flyout on one key, then open it to choose a spell. Check cooldowns before casting or drag a spell out onto its own key outside combat. |
| Equipment set | Put an existing set on a key so you can equip your fishing or combat gear. |
| WoW key binding | Assign Autorun, Sheathe/Unsheathe, Toggle UI, bags, maps or another command using **Key Bindings**. The command follows the device’s spell mappings. WoW keeps its own bindings. A key bound to an occupied WoW action slot shows and uses that slot. Empty slots and paging shortcuts leave the cap clear. |
| Movement | Drag keyboard movement commands between Base keys. To replace one directly, use **Choose Mapping** and confirm the change. If a form is active, select **Default Base** first. Tartarus thumb movement stays protected. A spell on a Tartarus finger key can override movement while that device is enabled. Shift+W can hold a spell while plain W still moves forward. An empty modified movement combination stays available to WoW. |
| A different physical input | Choose **Bind input** to capture another key, the wheel or an extra mouse button. A mouse button programmed to emit Shift switches layers like keyboard Shift. Physical inputs are account-wide. Character abilities are saved separately. |

**Watch the demonstration.** Out of combat, open `/chocolatebars notes` and press Play on the poster above the latest notes.

**Need a lower rank just once?** With Arrange locked, right-click the spell on your bar. The menu lists the ranks you know, highest first. The star marks your current mapping. Hover for a tooltip and left-click to cast once, even in combat. Right-click the key again to close the menu.

**Want to keep a cheaper heal?** Outside combat, scroll down over the spell to pin a lower rank to that key. Scroll up to the highest rank to remove the pin. You can also right-click a lower rank in the menu to pin it, right-click the pinned rank to release it, or drag a rank to another key. Inherited stance mappings share the original key. Existing stance overrides stay separate.

**Buffing a lower-level player?** Select them and hover over the spell. For helpful spells with suitable data, ChocolateBars suggests a rank. A label like **Rank 3 (~Lv 10–19)** estimates the levels where that rank is a good choice. At 20 the next rank may be preferable. Lower ranks can still work on higher-level targets. The estimate cannot account for every spell or server rule.

**Prefer a cleaner bar?** Under **Global → Action bars**, turn off **Show spell rank badges**. The number and points on each badge show the rank, and a solid gold badge marks the highest learned rank. Spell tooltips and the rank menu use the same badges. Turning them off restores plain numbers and keeps all rank controls available.

**Auto-upgrade spell ranks** saves learned upgrades across your unpinned keys, layers, stances and loadouts. It applies to each character as you play them. Turning it off keeps previous upgrades. If WoW retires a rank, ChocolateBars still tries to cast the highest rank you know.

**Want X to open your quest log?** Unlock **Arrange**, right-click X on the keyboard and select **Base**. If you see a stance menu, select **Default Base**. Open **Choose Mapping → Key Bindings** and pick **Toggle Quest Log**. If X currently inherits **Sit / descend**, review the change and select **Replace**. WoW keeps the original bindings for X and L. **Options → Restore inherited binding** brings back movement on X.

**Which pet action should I pick?** Choose Follow to keep that order wherever it sits on the pet bar. Choose a specific pet spell to keep that spell when you rearrange the pet bar. If a different pet lacks the spell, the key dims until it becomes available again. Choose a numbered pet button in **Key Bindings** if you want the key to follow a particular slot.

**What does linking a slot mean?** Some actions only work on a Blizzard action bar. If ChocolateBars can identify the source slot, it offers to keep the action there and link your key to it. Accepting replaces the key mapping. Moving something else into that slot changes what the key does. Cancel to leave the key alone.

**Finding your spells.** Hover a spell or flyout in the spellbook to see its matching keys light up on visible bars. Mappings on other layers still count as assigned. A new placement lights briefly on the destination key.

[See a full keyboard with spells and WoW shortcuts in Cat Form.](gallery/1.9.3/game-full.jpg)

## Move, swap and clear assignments

- **Replace a spell.** Drop it on an occupied key. Its previous ability goes onto your cursor, including a spell inherited from Base. Click any destination to put it there, including the original source key if you want an exchange.
- **Move between keys, layers or bars.** Open the Arrange padlock and left-drag the spell. Change modifiers during the drag to reveal the destination layer. Bars lock automatically 30 seconds after your last edit. A spell on your cursor or a bar you’re dragging keeps them unlocked until you finish. Close the padlock to resume mouse casting immediately.
- **Copy without moving.** Unlock Arrange and drag a mapped button with the middle mouse button. You can also middle-click once, then left-click the destination. The original stays in place. You can change modifier layers or copy to another device. Press Escape to cancel. With Arrange locked, middle-click on a pet spell still toggles autocast.
- **Move between devices.** With both devices added, unlock Arrange and drag a spell or shortcut from one device to the other. For example, drag a spell from your keyboard to a mouse button. A mouse or thumb button with modifier following turned off always uses Base.
- **Use the same key on two devices.** You can put different actions on keyboard **Alt+S** and Tartarus V2 Pro **Alt+14**. Both send **Alt+S**, so the first enabled device in the list with a mapping for that combination gets the keypress. Disable that device or switch Edit Mode layouts to use the other mapping. Both stay saved.
- **Clear or cancel.** Drag a spell off the bar and right-click to clear it. Escape before a drop keeps the original assignment. Escape after a successful replacement discards the spell still on the cursor.
- **Edit without dragging.** The Settings diagram accepts drops too. **Options** provides copy, move, swap, remove and reset operations. To move a spell between devices, choose **Options → Move assignment** in **Key mappings**, switch **Input device**, select an empty key and click **Apply move**.
- **Move the turn keys.** If Q and E turn and A and D strafe, drag **Q → A** and press Escape, then drag **E → D** and press Escape. Each Escape dismisses the displaced strafe shortcut. You can use Q and E for spells. Choose **Options → Restore inherited binding** on all four keys to undo the moves.
- **Move a shortcut.** Drop a spell onto a visible shortcut and click another key to place the displaced command there. Removing that spell now leaves the old key empty. Pressing Escape before placing the shortcut keeps it under the spell.
- **Restore a native command.** Unlock **Arrange**, right-click the key, select its layer and choose **Options → Restore inherited binding**. To silence the shortcut on this device instead, choose **Leave empty on this device**. If an older version already removed the shortcut, restore it once in **Blizzard Keybindings**. Your Tartarus spells stay mapped.
- **Keep abilities clickable only.** **Options → Unbind physical input** disconnects the input for this device family across characters and layers. To use shortcuts again, select **Bind input**, press the key and confirm. The picker returns to your search.
- **Reset a key.** **Options → Reset this control** clears that control’s assignments for all layers and stances in the selected scope. It also restores the default physical input across characters. Review the confirmation before proceeding.

## Change abilities with your character

- **Stances and forms.** In **Key mappings**, choose **Shift → Default Shift** and give **F** an ability. Now choose **Cat Form** and give the same key another ability. Shift+F changes in Cat Form while Bear Form keeps the default. Plain F has its own assignments. **Remove stance override** restores the latest default on that layer. **Leave empty in this stance** keeps that one key blank in the selected form. This works on Base and all seven modifier combinations. [See Bear Form, Shift, Ctrl and Alt on four separate bars.](gallery/1.9.0/game-separate.jpg)
- **Specializations and talents.** Under **Key mappings → Mappings**, choose **Shared (this character)** to use one set on the character, **Per specialization** to give each spec its own, or **Per talent loadout** for build-specific keys. Each new specialization starts from shared mappings, and a new talent loadout starts from its specialization. **Follow WoW loadouts** honors WoW's setting for talent loadouts that share their action bars. The available options depend on the client and character.
- **Keep your hands in the same place.** A healer and a tank can put different abilities on the same physical F. To change which devices are active or where their bars sit, switch Edit Mode profiles. To change what F does, switch mapping scope, layer or stance.

## Cast and read your keys

Hover a key to learn its indicators as you play. For example, a slashed circle means the action is unavailable, and a zero on a potion means no uses remain. If Maul is queued and also has a proc, its tooltip explains both the outline and the star. The tooltip updates while you hover.

| During play | What to look for |
| --- | --- |
| Keyboard or mouse casting | A pressed cap sinks and rises on release, even when empty. Several keys can be held together. With Arrange locked, a click uses the layer shown on that bar. Keyboard input uses the exact held modifier combination. |
| Healing or buffing a party member | With WoW's mouseover casting enabled, hover a valid friendly unit or party frame and press the spell key. If you configured a mouseover modifier in WoW, hold it and put the spell on that ChocolateBars layer. Harmful spells use eligible hostile mouseover units. |
| Cooldowns, charges and resources | Cooldown and recharge swipes, spell uses and item counts appear on the key. Blizzard's **Show Numbers for Cooldowns** controls countdown digits, which scale with the bar. A drop means insufficient resources, an exclamation mark means out of range when WoW supplies that check, and a dimmed icon with a slash means unusable. |
| Queues, procs and repeating attacks | An outline in the current flavor’s primary color means an attack such as Maul is queued for the next swing. Corners and a star in its second color mark a proc. A check means an ability is toggled on. Pulsing side lights and double arrows mark a repeating attack. A padlock and tinted swipe show a loss-of-control lockout. |
| Casts, channels and ground targeting | Look for **Cast**, **Ch** or **Emp** and the progress indicator where the client supplies timing. An **X** marks an interruption or failure. **+** means the spell is waiting for you to place its target on the ground. |
| Hold-to-cast, empowered spells and Assisted Combat | Supported held casts use native press and release behavior. ChocolateBars can reuse a matching fixed secondary slot or fill an empty one. If those slots are full, the tooltip explains the direct-cast fallback. On clients with Assisted Combat, the suggestion follows Blizzard's highlight setting and the assistant key shows the recommended spell. |

Hover a key to read its current status. [See the icons on a snapped keyboard.](gallery/1.9.0/game-cups.jpg)

## Play alongside Blizzard's UI

- **Use ChocolateBars as your action bars.** By default it hides Blizzard bars 1 through 8. Choose **Global → Action bars → Blizzard action bars → Hide main bar** to keep your extra bars, or **Show all bars** to include Action Bar 1. Turning off the ChocolateBars HUD restores Blizzard's own visibility settings.
- **Move abilities between bars.** Outside combat, unlock the ChocolateBars padlock and drag an ability onto a visible Blizzard slot. To move one back, drag it from Blizzard onto a ChocolateBars key. If your Blizzard bar is locked, hold its pickup modifier (usually Shift) to start the drag, then release it to land on Base. A successful move empties the source. If you replace a mapped ability or an occupied Blizzard slot, click another slot to place the action on your cursor.
- **Find unmapped spells.** The spellbook checks every layer and learned stance on your current layout. A spell on Shift+F stays mapped while you use Base. Visible Blizzard buttons count too. A hidden Blizzard slot counts only when linked to a ChocolateBars key.
- **Use quest vehicles and possession abilities.** On a temporary action page, the number row follows the usual slot order and qualifying replacement keys dispatch the temporary actions. For a custom key, use **Key mappings → Options → Vehicle / possession slot** to choose its slot. Your regular mappings return when the temporary page ends. A flight path with only an exit button keeps your normal mappings. Pet, stance and extra-action controls remain available.

## Give the bars their own look

The **Flavor** dropdown shows the effective flavor and where it comes from. Choose **Inherit from** to follow future changes there. Choosing a named flavor keeps it on that bar or layer, even when its parent changes.

Click the candy beside the settings gear to change the shared flavor. The three swatches beside a flavor show its chocolate, wrapper and accent colors, in that order. The same swatches appear in Settings and the preset previews. Click the heart beside a flavor here or in Settings to add or remove it from your favorites. The picker stays open so you can choose several. All your characters and devices share the list.

**Random flavor** picks from all 26 flavors. Save at least one favorite and **Random favorite** appears right below it. Bars and layers using the same option share one pick. A bar pinned to Espresso stays Espresso.

Choose **Global → Appearance → Reroll flavor** when either random option is in use. These choices apply to both pools. Click as many entries as you like, then click outside the list.

- **Login or reload** starts each session with new picks. Turn this off to keep your last picks, including across characters.
- Entering a rested area, entering a dungeon or raid, leveling up and returning from AFK are on by default. You can also select leaving a dungeon or raid, using a Hearthstone, finishing a flight path, switching specializations or eating.
- For regular changes, choose **Every 30 minutes** or **Every 60 minutes**. The timer starts when enabled and restarts after a roll. Clear every entry for **Manual only**.
- **Minimum time between rerolls** defaults to 15 minutes. Events during that wait are skipped. A longer minimum also extends the timer. Set it to **Off** to allow every trigger. Eligible changes during combat or loading happen together once you’re back in play. Your animation and bite preferences still apply.

Click the die beside either random option to roll immediately without closing the menu. This restarts the wait. The new pick applies to every bar and layer using that option. You need at least two favorites to roll a different favorite.

Remove the current pick from your favorites and ChocolateBars picks another favorite. Remove the last heart and anything set to **Random favorite** keeps that flavor as a fixed choice.

Choose **Global → Appearance → Bar artwork** to change all bars that inherit the global style. **Left wrapped** is the default for every device. Choose **Right wrapped** to move the paper to the right, or **Both ends wrapped** to keep it on both sides. On a snapped row, the selected paper stays on the outside ends. **Unwrapped** keeps the chocolate and themed keys. **Keycaps only** leaves individual molded pieces on a transparent bar. **Outlined slots** traces the same flavor shape around spells and empty slots. Tartarus stick directions use arrows alone when bound to arrow keys. Other key bindings can still show their labels. **Actions only** shows mapped icons on a transparent bar. Empty slots reappear while you arrange or place an ability.

Under **Global → Button appearance**, scale the key labels from 75% to 150%, choose a label color and set the text outline to **Automatic**, **Off**, **Regular** or **Thick**. For bright spell icons, try a thick outline at 125%. Long key combinations can use a smaller size to stay on the key. The cooldown and stack numbers keep their usual size.

In **Minimal styles**, set the border thickness to **Off**, **Thin**, **Regular** or **Thick** and choose its color. Only **Outlined slots** starts with borders. To add borders to **Keycaps only** or **Actions only**, move the slider above **Off**. Empty keys in **Actions only** still stay hidden during play. Each border follows the key shape, including when you press it.

Next to **Label color**, pick **Default** for a shared color or choose one of the eight layers. The swatches in the menu show each layer’s current color. For example, use white for **Base**, yellow for **Shift** and cyan for **Ctrl**. Each modifier combination has its own choice. **Ctrl+Shift** uses the default until you give it a color.

Each bar uses the color of its displayed layer. A separate Shift bar keeps its color while you hold Ctrl. Shift in Cat Form and Shift in Bear Form share the same color, even when their abilities differ.

To change one device, open **Devices**, select it and click **Button appearance** beside **Mapped keys**. A device’s own layer color takes priority, followed by its **Default** color, the Global color for that layer, then the Global default. The reset arrow clears only the selected override. To restore the flavor’s original colors, clear any layer overrides and reset the default. Canceling the color picker restores your previous choice.

Use **Global → Appearance → Default flavor** to choose the chocolate. To give Shift a different flavor, select its bar, choose **Shift layer** under **Editing**, then pick a flavor. Choose **Inherit from** in the same menu to follow that bar again.

In **Global → Appearance → Title bars**, choose **Show on hover** to reveal the layer names and buttons when you point at any part of a snapped group. **Hide always** hides the layer name and controls during play. Wrapped bars keep their top strip of paper, including during the peel. You can still open Settings with `/chocolatebars`, switch Arrange on or off with `/chocolatebars arrange`, and move bars in WoW Edit Mode.

When you unlock Arrange, titles appear and a gold border outlines each group. By default, you can move both bars and abilities. Choose **Global → Action bars → Arrange mode → Abilities only** to keep bar sizes and positions fixed while you move spells.

With **Bars and abilities**, drag near screen center to snap the group to a vertical gold guide. Hold Alt for free placement. Changing the size in Settings keeps the group centered where you placed it. The same applies when you change the wrapper, toggle the keypad wheel or attach the thumb bar. Drag a corner to resize from the opposite corner, or hold Ctrl for 5% steps. Drag the title or empty space to move a bar. Hold Ctrl as you move to align the whole group’s center to the grid, including the thumb bar and visible wrapper ends.

Use **Global → Appearance → Global HUD opacity** to dim all your bars together. For example, 50% global opacity makes a bar set to 80% appear at 40%. This setting applies across characters and devices. Global opacity applies as soon as the bars appear. While a wrapper peels or a mouse box opens, only global opacity applies. Individual bar opacity and layer indicators take effect when the reveal ends.

Under **Global → Layer activity**, choose any combination that helps you find the bar you're playing. These cues appear when two or more bars are visible, including bars snapped together. A single bar keeps its ordinary finish and title as you switch layers. By default, **Foil tab** marks the active bar and **Animated bar glow** traces its keys with a gently pulsing halo in the active bar’s foil color. With the title hidden, the tab stays on the top wrapper of a wrapped bar and points at the first key of a bare bar. Snap Base and Shift together and hold Shift to slide both cues to the Shift bar. Release Shift to bring them back to Base. To dim just the inactive keys, enable **Opacity fade**. The **Inactive key opacity** slider starts at 80% and remembers the value you choose. The title, wrapper, foil and chocolate base keep their usual opacity. You can also enable **Matte finish** to soften the idle chocolate and paper while preserving the colors of spells and combat indicators. Both effects slide across snapped bars, even when the foil tab, outline and glow are off. **Bar outline** traces the active key rows in the active bar’s foil color. Its top edge sits just above the first row, even with titles hidden or only actions showing. **Printed mark** underlines the active title and gives it a solid diamond. Idle titles get a hollow diamond. Hold or release Shift, Ctrl, or Alt to see the cues move between your bars. Clicking an ability on another bar depresses its key while the cues stay on your modifier layer.

Set the default flavor and wrapper in **Global → Appearance**. Each device inherits those choices. You can override either setting on a device, on a bar or on one of its layers. Choose **Inherit** to follow the level above again. For example, set a keyboard to Mint Chocolate and give just its Shift layer a different flavor. Changing Global later will leave both choices in place.

With **Unwrapped** selected, the full wrapper peels open, the extra chocolate breaks off, and the pieces fade as they pull away. The top strip lifts, the cuffs slide to either side, and the foil roll drops. Your keys stay under your fingers. Turn off **Global → Animation and sound → Animate wrapper peels** to skip the reveal. **Wrapper tear volume** starts at 50% and gives finer adjustments at quiet levels. **Break and snap volume** controls the chocolate separately.

Compare [all four wrapper styles](gallery/1.9.0/wraps.jpg), [outlined keys](gallery/1.9.0/game-outline.jpg) and [the two peanut butter flavors](gallery/1.9.3/peanut-butter.jpg). See [Ice Cream Sandwich before and after the unwrap](gallery/ice-cream-sandwich.png). Browse [the original 25 flavors](gallery/1.9.0/flavors.jpg) or watch the tour on a [full keyboard](gallery/ChocolateBars%20flavor%20collection.gif) or a [left-hand bar](gallery/1.9.0/flavor-tour.gif). The [wrapper language](gallery/1.9.3/languages.jpg) follows your WoW client.

## Check a setup that feels wrong

Open the gear to inspect the bar and layer in question. Hover a control for its tooltip. **/chocolatebars status** shows the device and override count. **/chocolatebars debug** opens a searchable log, and **/chocolatebars diag** prepares a report you can copy. Use **Run Tests** for the built-in checks or attach the report when you [open an issue](https://github.com/AlexAllocated/chocolatebars/issues).

[Explore the screenshot gallery](gallery/1.9.3/) for eleven full-resolution examples taken in WoW Forever.
