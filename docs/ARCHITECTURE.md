# Architecture

A physical control has a stable family-scoped ID, label and dimensions in layout units. Four staggered rows of letters and top-row digits produce both keyboard halves. Each key keeps the same ID in the combined and single-hand views. Tartarus thumb controls use the manufacturer's device diagram as a positioning reference.

The account database owns input tokens, layout selection and view settings. The character database owns sparse layer assignments and movement commands. Both start at schema version 1. Initialization adds missing defaults. Unknown format versions pause the addon. Only keys in the currently selected physical view can claim bindings.

Out of combat the addon snapshots desired settings, installs one owner’s overrides, and configures secure mouse buttons. Ordinary ability inputs reserve each chord through a cast target or a shared no-action target. Base movement takes priority over stored Base and stance abilities. On movement inputs, only assigned modifier chords receive ChocolateBars ability overrides. Fixed views always use their displayed assignment. Dynamic view buttons have explicit secure attributes for each modifier prefix. Movement binds directly to native commands. No action slots are allocated. Standard Blizzard bars use addon-owned visibility parents while replaced. The main bar’s parent exposes native controls in special action-bar states. Disabling replacement restores each bar to its original parent.

Modifier events repaint icons without rewriting secure attributes. Cooldown, inventory and usability events are coalesced within a frame. One timer checks range only for visible assigned spells with a target and queries a repeated spell once per tick. Rendering uses preallocated views and control frames. Combat edits are written to desired settings, and applied at PLAYER_REGEN_ENABLED.

The editor captures input only while its modal is visible. The native Blizzard AddOns category embeds the device editor and a searchable spell picker. It accepts explicit action bar, spellbook, inventory and macro cursor payloads. An unsupported payload stays on the cursor. Saved macros are addressed by unique name. Missing, renamed or duplicate macros are inert until corrected.

The HUD installs ordinary drop targets above its secure buttons only while the player is carrying a payload outside combat. A post-hook remembers the single native PickupAction source for the lifetime of that cursor. A successful drop restores an emptied source before committing the assignment. Occupied, changed or unidentifiable sources cannot be overwritten.

Blizzard Edit Mode notifications activate native selection frames for visible views. Drag updates run only for the selected view outside combat. Position and scale use the active layout identity. Positions are stored as normalized screen coordinates. A position-only entry inherits the previous view size. No Blizzard layout or registered system is modified. The startup layout continues to use pre-existing ChocolateBars positions until the player moves a view.

Offline Blender artwork is baked from the actual Lua control geometry. The HUD draws the matching housing texture and puts live spell icons, control legends and cooldown widgets over the baked keycaps. The editor and HUD use the same art and placements.
