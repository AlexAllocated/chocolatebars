# Testing ChocolateBars

## Offline checks

From the Ubuntu checkout run the Lua suites listed in the README, parse each runtime Lua file with `luac5.1 -p`, and run `python3 scripts/package.py`. The suite loads modules in TOC order, drives initialization, editor events and a simulated combat boundary, and checks geometry, overrides, empty layers, character storage and secret-value rendering paths. The packaging script compares every archived file with its source. These checks do not establish live casting, hardware behavior or taint-free gameplay.

A second offline check runs ChocolateBars buttons through Blizzard's exported secure action dispatch. Run `lua5.1 tests/template.lua /path/to/SecureTemplates.lua` with the Forever or Retail export. Pass the matching Blizzard_ActionBar/Shared/StanceBar.lua as a second argument to exercise Blizzard’s stance click handler. Native casts and the frame API are simulated. The check covers both click edges, mouse and keyboard routes, empty combinations, named macros, items, self/focus modifiers and inactive bar clicks.

## Verify the 0.2 interaction changes

1. Reload Forever. Open **Settings → AddOns → ChocolateBars** directly from Blizzard's settings sidebar. Select a left-hand key, then a full keyboard key. The inspector should reflow and remain inside Settings.
2. In General choose **Blizzard action bars → Show all bars**, then outside combat drag a spell from a Blizzard action bar onto an empty HUD key, with the editor closed. Release the bar-unlock modifier before dropping for Base. Verify the icon appears in ChocolateBars and remains in the original bar slot. Repeat on a bar assigned Shift. A Base movement key should reject the drop with feedback. On the full keyboard, drop a spellbook spell on Base F while F has a normal WoW action-bar binding. Press F, remove its final ChocolateBars ability, and press F again. The first press should cast the dropped spell. After removal, F should be unbound in Blizzard Keybindings, including after reload. The original bar slot should still contain its spell.
3. Open **Choose Mapping**. Select a learned spell, a character macro, and a stacked bag item on different layers. On **Key Bindings**, find Autorun and assign it to a spare key. Disable ChocolateBars and check the key still toggles autorun. In Blizzard Keybindings check the exact chord and its alternate. Repeat using a command that already has two shortcuts and verify only the chosen slot changed.
4. Open **Esc → Edit Mode**, select the whole device, drag and release. Test grid snapping, arrow nudges and Undo. Move only the bar assigned Shift. Close and reopen Edit Mode, reload and switch between two Blizzard layouts. Verify independent positions and avoid moving unrelated UI.
5. Repeat on Retail. Note any blocked-action messages, exact source and destination, active modifier and the first Lua error.

Drop a different spellbook ability onto an occupied HUD key with Arrange locked. The old ability should appear on the cursor. Click a second occupied key, then an empty key, and cast all three assignments. Repeat in Key mappings with Choose Mapping. Try a protected movement key mid-swap and confirm you can still place the carried ability elsewhere.

## First five-minute Forever test

1. Enable ChocolateBars at character select and enter the world. Open `/chocolatebars`. Run `/chocolatebars status` and confirm the client reports interface 16001 and zero overrides on a fresh setup.
2. Select the full keyboard. Choose Bind input on a numbered key and confirm the detected token. Drop a known spell on Base and a different known spell on Shift. Leave Ctrl empty. Cast by key and mouse. Hold your mouse-generated Shift, then Ctrl. Expect the Shift spell followed by no cast.
3. Choose a keyboard key for native Forward. While moving, hold and release Shift, then stop. Repeat while releasing the movement key first. Repeat in combat. Expect exactly one intended cast per press, continuous movement and an immediate stop on release.
4. Open the editor in combat and change an assignment. Expect a pending message and the current action to remain active until combat ends. Type the same mapped characters into chat and a search field. Expect ordinary text entry.
5. Turn the HUD off and verify the movement command still works. Re-enable it and clear a ChocolateBars ability. Check its replaced native shortcut stays empty. Rebind it in Blizzard Keybindings and verify its icon appears. Report the status line, exact control, modifier, expected and observed result for any failure.

## Movement protection and arranging abilities

1. In the full keyboard view, check your actual Forward, Backward, Turn and Strafe keys. Hold Shift, Ctrl, Alt and combinations while moving, and release the modifiers and movement key in both orders. Verify Base shows arrows, empty modifier layers show key labels, and movement stops on key release.
2. Drop a spell onto a Base movement key. The drop should be rejected and the spell should stay on the cursor. Hold Shift and drop it on the same key. Press the Shift chord to cast, then release Shift and press the key for movement. Check an empty Ctrl layer on the same key, clear the Shift assignment and verify any explicitly replaced Shift binding is empty in WoW. Repeat on a single-layer bar.
3. Change a WoW movement binding to an already assigned visible key. Check the HUD and Settings diagram immediately. Change the binding back and verify the ability returns. Repeat on each keyboard half.
4. Click the title with Arrange locked and again with Arrange unlocked. Settings should open only when you click the gear beside the padlock. Snap two bars together and verify that the group has one gear and one padlock. Hover over the closed padlock to check its tooltip. Click it and confirm the shackle opens. With the padlock open, click a mapped spell and hold it briefly. Confirm neither pressing nor releasing casts. Repeat with Action Button Use Key Down switched to the opposite setting. Drag the same spell to an empty key and verify the drag does not cast it. Then drag onto an explicitly mapped key. Confirm the source is vacated and the replaced ability is on your cursor. Click a third key to place it. Repeat and click the original key to exchange the two. Repeat with an inherited stance destination and verify the cursor clears. Start a Base drag and hold Shift before dropping. Check that a learned spell uses the same cursor icon as dragging from the spellbook. Release over the world and press Escape. Confirm the source stays mapped. Repeat and right-click to clear it. Check that the same key on another layer still works and the cleared assignment stays empty after a reload. Also try right-clicking outside while still holding the left button and dropping onto a protected movement key. Only the off-layer right-click should remove the assignment. Click the open padlock and confirm the shackle closes, then click the moved spell to cast. In separate bars, drag between Base and Shift. Repeat on Forever and Retail.

## Mouseover casting

Enable **Mouseover Cast** in WoW’s Combat settings and choose **None** for its modifier. Target one player, hover a different friendly party frame, and press a ChocolateBars buff key. Verify the hovered player receives the buff and your selected target stays the same. Move the pointer off the frame and repeat to check normal targeting. Try a hostile spell over an enemy and a friendly unit. Repeat in combat. With Shift set as the mouseover modifier, check a spell assigned on the Shift layer. Disable Mouseover Cast and verify normal targeting resumes.

## Global and layer appearance

On a fresh install, verify Milk Chocolate and Wrapped under Bars → Shared defaults. Switch through both columns of the 22-flavor menu with the wrapper off, then switch the wrapper on while a key is held. At normal HUD scale, look for silver folds along the full left edge of the keyboard sleeve beside all four rows. The sleeve should cover the whole decorative square beside the first number key and expose a partial square beside each letter row. Hold the first number key and check that only the real key moves. Choose Unwrapped on the full keyboard and both halves. Check each left edge for a narrow rim beside the first playable key. Switch between wrapped and unwrapped layers while holding a key and verify that the key stays aligned. Check that Ube has a spiral slice of roll cake, Peppermint Bark a candy cane, and Peanut Butter Chocolate a fluted cup on the sleeve. On a keyboard wrapped at both ends, the flavor stamps should be upright on both sides. On Dark Chocolate, check the upper right cuff against the title strip. The paper should start light and shade toward the bottom, with the wide tear still at the upper right. On Peppermint Bark, check the red and cream stripes across the title and where they meet the cuffs. Switch between Left, Right, and Both. At an exposed end, the paper should tear up to the top, reveal the outer chocolate square, and leave the title and buttons on paper. Only a wrapped outer end should show a spiral below the bottom keys. Snap two wrapped keyboards together to join their rolls, then unwrap one layer. The neighboring paper should tear at the join and the exposed silver tip should curve outward with a smooth surface. Check the pressed key against the rest of the bar. Compare the HUD and Key mappings preview on both keyboard halves and the full keyboard. Check the empty legends and movement arrows on White Chocolate, Cookies & Cream, Peanut Butter Chocolate, Mint Chocolate, Chocolate Orange, and Chocolate Cherry Float. On S'mores, compare the thickness of the marshmallow seam at rest and while holding a key. Check Neapolitan on keys 1, Q, A, and Z. The rows should read strawberry, vanilla, vanilla, and cocoa, including when pressed and with Keycaps only selected. On a single Cookies & Cream bar, check for smooth vanilla keytops and clear gaps between keys. A thin biscuit seam should sit below each key face at rest and on press. On Espresso Truffle the front crema crescent should widen on press. Check the clipped corner on Honeycomb Crunch and the sprinkles on the Birthday Cake wrapper and key edges. Select Keycaps only, change flavor, and verify the loose keys update. Turn artwork back on and reload to verify both choices persist. Check legacy Chocolate and Unwrapped saves and a retired palette. Verify original spell colors in Choose Mapping and on an occupied key.

On Bars, add Bar 2, assign Shift under Layers & placement, and set its whole-bar wrap ends to Both. Choose Shift under Editing and set its flavor to Mint Chocolate. Verify the preview prints “Set here” for Flavor and “From Bar 2” for Wrap ends. Use Shown on to move Shift to the Base bar. Hold Shift on the HUD and open its gear. The layer should still be Mint and use the destination bar’s ends. Select Unwrapped, then Wrapped, and verify the previous ends return. Switch to Key mappings and check that changing the inspector did not change the mapping layer. Reload to verify persistence.


Under **Bars**, select the bar assigned Shift and change its opacity. Verify Base keeps its opacity. Switch **General → Bar artwork** between Chocolate bars, Keycaps only, Outlined slots and Actions only and check both layers, the Key mappings diagram, another device and another Edit Mode profile. Return Shift to Base and verify that it uses the Base bar’s size and opacity. Reload and check the artwork preference again.

## HUD key presses

Leave F empty in the full keyboard view. Hold F and W together, then release each separately. Check that each cap sinks while held and rises on release. The W arrow should travel with the cap, W should still move, and F should retain its WoW binding. Hold Shift and repeat with an assigned Shift+F. Watch the icon, label, and cooldown move together. With two bars a physical key should depress on the active view. Click and hold a key on an inactive visible view, drag the pointer off it, and release. Check the same gesture on an empty HUD key and in the Key mappings diagram. Hold a key on the keyboard and click its cap, then release the two inputs separately. The cap should rise after the last release. Repeat with device artwork hidden. Repeat while typing in chat, on each keyboard half and with a captured input.

## Spellbook placement highlights

Open the Blizzard spellbook with a learned spell assigned only to a hidden Blizzard bar. The spell should glow. Drop it onto a visible ChocolateBars key to clear the glow. Switch modifier layers, then assign a modifier to a second bar and remove that bar and switch keyboard halves. In each case, check the spell against the keys currently on screen. Show a Blizzard bar containing the same spell, then hide it or page away. Repeat on Forever with an older spell rank and on Retail with a passive spell.

To exercise the actual Blizzard glow code offline, run `lua5.1 tests/spellbook.lua /path/to/Blizzard_SpellBookItem.lua /path/to/ActionButtonUtilOverrides.lua` with each client's exported files.

## Action bars and Edit Mode size

On a fresh install, check that the Base bar is centered horizontally with its bottom edge 45 UI units above the screen edge. Change UI scale or resolution and check that the bottom inset holds. Move the bar in Edit Mode, reload, and check that it returns to your saved location.

On a fresh or upgraded profile, enable ChocolateBars and verify that the main player bar and enabled multibars disappear. Choose **Blizzard action bars → Show all bars** with ChocolateBars running, then choose **Hide main bar** and verify enabled extra bars are still visible. Switch to **Hide all bars** and verify the extras disappear. Disable ChocolateBars and check that previously disabled Blizzard bars stay disabled. With Blizzard bars hidden, take a multi-stop flight path. Check that Action Bar 1 stays hidden on boarding and after landing, and that the native early landing button lets you stop at the next flight point. Test a vehicle with its own abilities and exit control, then a quest extra action.

Select a ChocolateBars view in Edit Mode. Change **Size** and check the percentage, center position, and clickable keys. With two bars, resize just one. Try Undo, switch layouts, and reload to check persistence.

## Edit Mode profiles

Set different positions and sizes for Base and Shift in two Blizzard layouts. Switch between them with Edit Mode open and closed, reload, and change specialization to one that uses the other layout. Check the HUD placement, the Edit Mode percentage and the Layers & placement size slider. Copy and rename a layout and verify that its view placements follow it.

## Cooldown numbers

Put a spell or item on cooldown and toggle **Show Numbers for Cooldowns** under Blizzard’s Action Bars options. Check that the countdown responds immediately. With two bars, make Base smaller and Shift larger. The digits on each layer should follow the key size, including when switching Edit Mode layouts.

## Stance-specific Base keys

Assign different abilities to Default Base F and Bear Form F, plus a third to Shift+F. Change forms before and during combat. Check the icon, spellbook glow, keypress and mouse click in each form. In separate bars, hold Shift and click the Base bar. Choose **Remove stance override** for Bear Form and verify F shows and casts the Default Base ability. Change Default Base F and verify Bear follows it. Choose **Leave empty in this stance**, check that F is empty in Bear, then remove that override to restore inheritance again. Repeat with a remapped keyboard key and another learned stance. Reload to check persistence.

## Queued spell highlight

On a client where Maul queues for the next melee swing, assign it to a ChocolateBars key. While auto-attacking a training dummy, queue it after a swing and release the key. Check that the flavor-colored outline traces the outer edge of the chocolate and lasts until the next swing. Try Espresso Truffle, Chocolate Cherry Float, and Peanut Butter Chocolate. The curve, heart, and fluted cup should each keep their own outline when pressed and released. Give Shift its own flavor and put the same spell on both layers. Hold Shift while queued and check that its outline takes the displayed flavor’s color. The icon stays clipped to the cap. Queue it again and cancel before the swing to check that the outline clears immediately. Try a macro that WoW resolves to the same spell, and switch to an empty modifier layer while the attack is queued.

## Forms and toggled spells

Assign Bear Form once. Press the bound key to enter the form and verify the active icon. After the global cooldown, press the same key to leave the form. Repeat with HUD clicks, then change form using Blizzard’s buttons and check that the HUD follows. Test a second learned form and a different modifier layer.

## Complete playtest checklist

- Smoke-test on Forever and Retail. Record version, build, interface and active addons. Check loading, Lua errors, protected-action warnings and optionally the client's taint log.
- On full, left and right keyboards, configure and use movement and an action in combat. Assign W and P in the full keyboard. Verify W in the left view and P in the right. The omitted key should have no ChocolateBars override. Switch back to the full keyboard to use both assignments.
- In **Bars**, select **Tartarus V2** and then **Tartarus Pro**. On each, check the setup notice, copy the profile link, and verify it downloads the matching bundled file. Import and activate it in Synapse 4. Switching between models should preserve assignments and placement. Check each row in chat, then bind spells to 07 and the wheel. Hold a thumbstick diagonal while casting, release to stop, and confirm the physical mouse wheel still zooms and middle click still uses its own binding. Test both models and verify B and L on every layer, including when the thumb pack is hidden. Check settings show each piece’s fixed input and the two arrow keys for corners.
- Check a fresh install starts on Full ANSI and a saved Tartarus layout restores its actions by physical piece. With Move Forward bound to both W and Up Arrow, drop a spell onto finger 07. Check that WoW now lists only Up Arrow. Remove the spell, change layouts and reload. W should stay unbound until reassigned in WoW. Verify modifier, stance, vehicle, wheel and thumb actions in combat. Snap two refills and attach the thumb pack to their highlighted right edge. Check thumb placement and scale across Edit Mode profiles. Inspect the cup and paper at normal play size with artwork on and off.
- Check all eight exact modifier combinations, duplicate mappings and empty cells. Test key-down and key-up casting settings, modifier changes with an action already held, self-cast and focus-cast settings, and simultaneous versus sequential modifier transitions.
- Click both active and inactive bars. Confirm the shown ability fires. Add a bar, assign Shift and Ctrl, scale it, move it, adjust its opacity and return both layers to Base. Check label/icon alignment at small and large HUD scales.
- Assign a spell, bag item and uniquely named macro. Check tooltips, charges, counts, cooldowns, range and usability in and out of combat. Test a renamed or removed macro. Check duplicate macro names become inert.
- Move, copy, swap, drag within a layer, and clear across layers. Unsupported drops must leave the original cursor payload intact. Open and cancel input capture without losing keyboard input.
- Reload, log out and back in, switch character, and re-enter after a disconnect. Device mappings persist account-wide. Abilities stay character-specific.
- Repeat with another action-bar addon enabled. Test overlapping controls, chat, manual rebinding in WoW and protected-action warnings.

Record each live result as passed, failed or untested. The 0.2 drop, Settings and Edit Mode paths have offline integration coverage. A live playtest is still required for client input, taint and hardware behavior.


## Combat action parity

Run `lua5.1 tests/action_parity.lua` and `lua5.1 tests/collections.lua`. The exported secure-template check also exercises hardware press/release and temporary HUD clicks.

In the live client, start with an empowered or hold-cast spell, then enter a vehicle or possession encounter with an assigned temporary key. Verify key-down, release, mouse clicks, and recovery after exit. Open a flyout during combat and select a child spell. On Retail, switch a saved talent loadout and compare the assistant marker against Blizzard’s Assisted Highlight setting.

## Bar routing

On the Bars tab, add a second bar and select Shift and Ctrl. With no modifiers, verify Base and the dimmed secondary default are both clickable. Hold Alt and then Ctrl+Shift. Each exact combination should appear on Base until explicitly reassigned. Try drops, a stance-specific Base action, and a queued spell while the other bar is active. Set the secondary default to Ctrl, switch Edit Mode profiles, reload, then remove the bar and confirm the mappings and physical bindings still work. Move a layer in Settings during combat and check that the HUD and secure clicks both switch after combat.


## Snapping and wrapper ends

Run `lua5.1 tests/snapping.lua` and `python3 tests/key_art.py`. In Edit Mode, snap a smaller Shift bar to either end of Base, then add a third bar. Verify row alignment, exterior wrappers and the top and bottom folds. Check that only the rightmost bar has an Arrange lock. Unlock it, drag a title strip, and listen for one break or join sound per attachment change. Ctrl-drag with the Blizzard grid hidden, release, and open Edit Mode to verify the saved position against its grid. Move and resize the anchor, detach an end bar and use Undo. Check after a reload and Edit Mode profile switch. On the right-hand keyboard check the right wrapper at first use, then try Left and Both under Bars. On the full keyboard, drop spells on slash and Shift-minus, then switch to either half and back. Confirm that the punctuation mappings return and the unlabeled edge squares stay decorative. Toggle an exterior layer to Unwrapped and check that the connecting folds disappear.

## Illustrated wrapper covers

Snap four left-hand bars together and choose Peanut Butter as their shared flavor. The sealed wrapper should show the Thunder Bluff scene once across the row. Give Ctrl its own flavor, then return it to the shared flavor and check that the single panorama comes back.

On December 11, 2026, a live Forever reload showed the full Peppermint Bark cover holding on screen, the foil rolling down over the printed dog and candy, and the mapped keys appearing underneath. Both Windows addon installations were checked against the development checkout. The author subsequently signed off on the final artwork and peel in game. The sign-off did not identify individual clients.

Select **Unwrapped** on a full keyboard and both halves. On reload, a flavor change, or a preview change, watch the closed wrapper tear down to the coil. Listen for one break as the outer chocolate lets go. The title controls return to the bare style. Watch the top strip lift, the cuffs pull straight left and right, and the bottom hem fall with the roll as all four fade. The mapped keys stay in place. On snapped bars the internal joins should stay intact. Check independent tear and break volumes, muted sound, animations off, and interruption by combat. This sequence has offline coverage and is awaiting a client check.

The offline suite selects every flavor on each keyboard, waits for the label and foil to load, and checks that a joined pair plays one tear when the peel starts. To check a mixed row in game, snap Base, Shift, Ctrl and Alt in that order. Give Ctrl White Chocolate and the other three Peppermint Bark, then reload. Look for one Twirl cover across Base and Shift, one White Chocolate cover on Ctrl, and a separate Twirl on Alt. Change Alt to White Chocolate to see the right pair share a cover too. Four-bar tests cover wide and compact print selection, mixed flavors, wrapper ends, a bare neighbor, and detaching a bar on each of the three keyboards. It also tests the settings preview, switching wrapper ends, removing the wrapper, and changing a flavor on an inactive layer. Opacity checks include bare neighbors, overlapping peels, modifier changes, and combat interruption. The art test samples both sides of the closed cover against the baked sleeve colors on all three keyboards and compares the paper on either side of a snap. In game, reload four matching Peanut Butter bars wrapped at both ends and watch the contact line as the roll passes. Repeat with Peppermint Bark to check the diagonal stripe spacing. To check the recording in game, enable Sound Effects and reload a wrapped bar, or switch to a layer with another flavor outside combat.


## Layer activity cues

Give Shift its own bar beside Base. In **General → Layer activity cues**, hold and release Shift with Matte finish, Foil tab and Printed mark enabled together. Check that the tab, filled diamond and underline move to the active title and that only idle chocolate loses its shine. Repeat with the bars snapped, unwrapped and with Keycaps only selected. Mapped icons, cooldown numbers and combat borders should retain their colors. Enable Opacity fade, choose a value, then toggle it off and back on. A wrapper peel temporarily restores full color and opacity to every bar.

For Tartarus, try **Wrap ends** with Left, Right and Both. Check the boundary under the torn foil at normal HUD scale. A finger end should look like another column in the same mold. An attached thumb on the right should extend with smooth chocolate. With matching refills snapped, change the shared flavor and look for one print, one continuous roll, and a sheet spanning the attached thumb pack with no interior seam. Detach or hide the thumb and repeat on the rightmost finger refill. Try an unwrapped row to see the temporary chocolate break away. During the initial hold, check that paper meets the titles across the full group. As the roll moves, the torn top should reveal molded squares above the finger refills and smooth chocolate above Thumb. Repeat in Settings and with Thumb detached.

With two bars visible, enable **Matte finish** and move **Matte intensity** between 0%, 67% and 100%. Check the inactive wrapper and keycaps while holding Shift, watch the active bar and spell colors, and toggle Matte finish off and on to check that the slider remembers its value. During a reveal every layer cue waits until the last bar finishes.

## In-game patch notes

With an account upgrading from 1.1, enter the world on 1.2.0 and check for one ChocolateBars patch notes window. Browse older releases, close it with Escape, reload, and log in on an alt. Use General → Patch notes and `/chocolatebars notes` to reopen it. Turn off automatic notes and verify manual access still works. If logging in during combat, the popup should wait until combat ends.

Switch devices while a cover is peeling and verify that the new HUD and preview start together with the new label. Reselecting the current device should keep the current animation. With animations disabled, switching should show the controls immediately. Compare the left and right keyboard prints, then preview a Tartarus refill with its thumb attached, detached and hidden. The right pocket has a different illustration from the left. A detached thumb has a tall label, and attaching it to a single refill adds a printed panel to the right of its cover. Check the same configurations with the wrapper disabled and re-enable artwork to replay.

On a Caramel Tartarus refill, try each sleeve orientation. The lower left and upper right wide folds should completely hide their final decorative square and hold the entire Yoink logo. Check the right sleeve on an attached thumb as well. During the peel, follow each end of the foil to its resting position at the paper edge.
