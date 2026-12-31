# ChocolateBars and Blizzard action bars

December 15, 2026 · Retail and Forever · Version 1.8.0

## What matters most

A player should be able to take anything they can place on a normal Blizzard action button, put it on an independent ChocolateBars key, use it with the same targeting and feedback, move it again, and get the same result after a reload. WoW shortcuts, modifier layers and stance inheritance remain additional choices.

**What changed after the audit.** All five priorities now have local implementations and offline checks. The comparison below distinguishes independent mappings, explicit links to a Blizzard slot and features that still need verification in the client.

- **Combat pets.** Direct orders use a command token. Spells use the spell ID. The current pet bar and pet spellbook provide live availability and feedback. Changing a pet or moving its buttons does not change a saved spell into a different order. Middle-click toggles autocast on spells with the A mark. Unlock Arrange and right-click to edit the key.
- **Collections and flyouts.** The journal's random pet, favorite mount and flight style buttons have dedicated mappings. Flyout children show cooldowns, charges, current state and availability. The panel opens below the anchor near the top of the screen. You can drag a spell out of a flyout outside combat.
- **Macros and opaque actions.** Account and character macros can share a name. The addon observes explicit renames and checks the current index before using it. A duplicate on one tab stays ambiguous. For an unrecognized action picked up from a known Blizzard button, the addon restores it and offers a fixed slot link. The prompt checks the source, destination, mapping scope and native binding again before committing.
- **Feedback.** Hovering spells in the spellbook highlights their matching visible keys. Newly placed actions light briefly. Pet autocast, outfit locks, Party Sync restrictions and short action names have HUD feedback. The addon uses client-specific game mode overlays and resource flashes where available.
- **Combat and targeting.** The secure release path remembers the pressed slot for empowered actions during a page or layer change. Mouseover, self and focus casting use the existing secure targeting rules. Range events complement the periodic checks. Fallback cooldown data includes recharge timers and rate changes. Held casting leaves empty linked slots alone, including links outside the current layout.

## Changes in this pass

- **Confirmed in Forever by the player.** A previously mapped Clear Current Transmogrifications key worked after reload without remapping. Dragging an individual companion from the Pet Journal and a saved transmog outfit onto two keys worked, as did activating both.
- **Verified offline.** Pet identity survives a rename. Outfit identity survives a change in its wardrobe index. Show Equipped Gear uses the same clear action for outfit zero and for the wardrobe’s Clear Current Transmogrifications spell. Existing spell mappings are corrected at login. Replacements go to the cursor. Both action types can be picked up again and moved to a simulated Blizzard bar and back. The picker searches companion nicknames and species. An entry removed between selection and assignment cannot take a key.
- **Verified offline.** Items and item macros show equipped status and profession quality where WoW supplies it. Linked item slots use WoW’s quality, equipped state and effect spell. Linked repeat attacks follow the underlying slot. Unavailable companions can show WoW’s explanation in the tooltip.
- **Verified offline.** In Arrange, a drag from empty space moves a whole group, including an attached thumb bar. Pull an attached title away to separate it. Dragging a key still moves its action. Blizzard Edit Mode keeps its own drag controls.

## What a player can put on a key

| Action | Current behavior | What still needs attention |
| --- | --- | --- |
| Learned spells and ranks | Direct drops, key and mouse activation, rank text, upgrades, overrides and a searchable picker. | Compare rank selection and temporary overrides during talent swaps on both clients. |
| Forms and stances | Uses native stance buttons when accessible. Each of the eight layers has its own defaults and per-form overrides. Explicit empty overrides are supported. | Exercise learned and removed forms during a session, including forms with temporary pages. |
| Held, empowered and assisted spells | Reuses a matching fixed slot or prepares a free, unbound secondary slot for actions requiring native execution. Cleanup tracks ownership. | A full set of secondary bars can prevent native hold behavior. Test down, release and interruption with and without space. Never evict a player action. |
| Items, toys and equipment | Item use, count, cooldown, equip action, learned toy detection, equipped check and profession quality. | Compare item-specific use restrictions and items with distinct bonuses sharing a base ID. A saved item ID cannot identify an individual copy. |
| Equipment sets | Saves the set ID, resolves its current name for the secure action and displays equipped state. | Check a partially equipped set, missing items, rename and deletion. Keep gear swaps distinct from wardrobe changes. |
| Transmog outfits | Saves the outfit ID, resolves the current wardrobe index and shows the active state, cooldown and lock. Supports Show Equipped Gear. | Check locked equipment, automatic outfit situations and wardrobe changes while in combat. |
| Pet Journal companions | Individual pet GUIDs survive renaming. The random button uses favorites if present and all pets otherwise. | Verify two pets of one species, a caged pet and switching the favorites list on each client. |
| Mounts | Specific mounts, random favorite mount and the journal flight style button are available where supported. | Verify filtered mounts and a character without a flight mode choice. |
| Combat pet spells and commands | Map by identity from the pet bar, pet spellbook or Collections. Keep numbered pet shortcuts separate. The key reflects autocast, usability, range, cooldown and active orders. | Test a real combat pet swap, commands with no spell ID, pet family changes, middle-click autocast and stance modifiers on both clients. |
| Flyouts | Secure selection in combat. Children have live timers, counts, usability and current state. Out-of-combat pickup closes the panel. | Compare very long flyouts at the screen edges, and check learning and losing a child spell in game. |
| Macros | Scoped names distinguish account and character tabs. Explicit rename events update saved mappings across forms and loadouts. Icons and conditional display targets use WoW’s macro resolution. | Same-tab duplicates and older unscoped duplicates need a unique name or an explicit new selection. Renames made while the addon is disabled cannot be inferred safely. |
| Ordinary Blizzard slots | Linked main, secondary and extra-action shortcuts follow their live contents. Mapped keys can also carry independent actions. | A slot that displays correctly can still fail conversion on pickup. Test every action as a link and again as a detached mapping. |
| Vehicles, possession and temporary objectives | Preserves native special bars and the leave button. Temporary routes can take precedence over mapped keys. | Test entering combat before the takeover, exiting while a modifier is held, vehicle exit, possession, taxi landing, zone abilities and quest extras separately. A working vehicle test covers only one route. |
| WoW shortcuts | ChocolateBars can display, assign and move bindings, including non-ability commands. Supported clicks use dedicated routes. Keyboard-only commands explain how to use the key. | Preserve native movement, active account or character scope and alternate shortcuts. Continue testing click support command by command. |
| Other or future action types | When the source is known but the action cannot be saved independently, a confirmation can create a fixed slot link. The action remains on the original Blizzard bar. | Unidentified standalone cursors have no safe link target. A confirmed link changes behavior when its slot changes. |

## Behavior beyond a successful cast

| Player expectation | Findings and acceptance test |
| --- | --- |
| Drag, replace, undo | Existing tests exercise swaps, movement protection, opaque Blizzard slot cursors, cancellation, changed sources, rollback and inherited stances. Test a copy pickup from the icon selector and a rejected native drop. No failed edit may clear an unrelated shortcut or silently consume the held action. |
| Click, keypress and targeting | Secure buttons support click edges, self/focus cast and mouseover for direct helpful or harmful spells and items. Compare party frames, world units, macros with their own conditions, ground targeting, channel interruption and release actions. |
| Cooldowns and counts | Normal, charge and loss-of-control timers, cooldown-number preference, scaling and consumption counts are covered. Compare simultaneous lockout and charge recovery, fast cooldown changes and restricted values in combat. |
| Range and resources | The addon listens for normal and combat range changes and retains periodic checks when no event arrives. Items use their effect spell for range. Check transitions to unknown range and unavailable resources. |
| Read the button | Checks, outline, repeat, proc, resource, range, assisted and casting cues now include pet autocast, outfit locks, Party Sync and client-specific overlays. Compare light, dark and shaped themes, outlined slots and icons only. |
| Find a spell | Hidden modifiers and stance mappings count as assigned. Hover a spell, pet action or flyout to locate it on visible bars. Check the two-second placement cue, clearing on hover and avoiding unrelated layers. |
| Edit and bind | Arrange protects against accidental casts, resizes and moves groups, and locks after inactivity. Blizzard uses a pickup modifier, Quick Keybind, grid display and action-bar locking. Keep Arrange and the existing modifier layers usable. Consider an optional native-style pickup gesture with explicit conflict handling. |
| Switch context | Character mappings, specialization and talent-loadout scope, device placement profiles and combat deferral exist. Verify changing a shared loadout, entering a vehicle, returning to a form and reloading without losing the incoming or outgoing layout. |

## What still depends on the client

A native slot is still required for WoW’s full held-casting behavior. The addon will not evict an existing action or use an empty slot already linked to another key. The same safety rule applies to ambiguous cursors and macros. Keep the original action available until a destination can be confirmed.

The [test guide](TESTING.md#action-bar-compatibility-checks-on-forever-and-retail) covers the client checks separately from automated tests.

### How to keep new actions consistent

Today, a new kind touches the cursor reader in `Features/Assignments/Assignment.lua`, pickup and comparison in `Features/Editor/Arrange.lua`, secure dispatch and painting in `Features/Assignments/Actions.lua`, lookup in `Features/Assignments/Collections.lua`, and the picker, tooltips and refresh events. That spread helps explain how a new Blizzard action can be overlooked.

Use one definition per kind for the parts that differ. Each definition should identify native aliases, validate a stable saved identity, convert from a cursor or slot, build secure attributes outside combat, produce a real pickup cursor, compare a confirmed drop, and describe the action for the HUD and picker. Keep the current transaction, binding safety and stance logic shared. Start with the journal actions as tests for the interface. Migrate existing kinds one at a time without rewriting saved mappings.

### Test required for each new action

1. Place the same source action on a Blizzard button and a ChocolateBars key. Compare icon, tooltip, click, keypress, modifier and active state.
2. Move the action both ways, first onto an empty button and then over another action. Place the displaced action somewhere else. Repeat with Escape, a rejected drop, a stale source and combat beginning mid-drag.
3. Change the underlying source, such as the active pet, spell rank or outfit list. Switch layers, stances and loadouts, then reload. The key must keep its meaning or clearly show why it is unavailable.
4. Check a full set of Blizzard slots and the main-bar-hidden and all-bars-hidden layouts. Inspect protected-action errors and confirm that no player slot, unrelated shortcut or alternate binding changed.

## Evidence and limits

The local build passed 46 Lua suites, both exported secure template runs, syntax checks, 690 messages in each of ten translated catalogs and verification of 2,202 files in the private ZIP.

The source review used the [Forever action button](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua) and [Retail action button](https://github.com/Gethe/wow-ui-source/blob/ff5f9e75ada8a1114ee161bf83b6ae7dcf80dd32/Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua). The exported secure templates in these snapshots are byte-identical. The action button files differ, including Retail’s additional range handling.

- [Cursor identifiers in Blizzard’s icon picker](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua#L1946-L1970), [companion command](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua#L1674-L1689) and [secure outfit dispatch](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L650-L663) establish the new action paths.
- [Pet bar](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ActionBar/Shared/PetActionBar.lua), [flyout children](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ActionBar/Shared/SpellFlyout.lua#L74-L138) and [Blizzard button interactions](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua#L1396-L1468) are separate comparisons.
- Local coverage includes `journal_actions`, `collections`, `cross_bar_drag`, `linked_slots`, `item_range`, `action_parity`, `stances`, `spellbook`, `shortcut_clicks`, `shortcut_drag`, `arrange_resize`, `snapping` and the exported secure template harness. The follow-up adds dedicated suites for pet actions, scoped macro and link identity, and discovery and feedback. The secure tests now also press an empowered action, switch pages or modifiers, and verify which slot receives the release.
- The secure tests exercise Blizzard’s Lua selection code with simulated game operations. Only the two Forever interactions called out above were confirmed in game during this pass. Cross-client rendering, combat restrictions and the remaining test cases still need live verification.
