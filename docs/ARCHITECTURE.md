# Architecture

A physical control has a stable family-scoped ID, label and dimensions in layout units. The full ANSI definition produces both halves. Their shared spacebar has independent presentation geometry and one identity. Tartarus thumb controls use the manufacturer's device diagram as a positioning reference.

The account database owns input tokens, layout selection and view settings. The character database owns sparse layer assignments and movement commands. Both start at schema version 1. Initialization adds missing defaults. Unknown format versions pause the addon. Only keys in the currently selected physical view can claim bindings.

Out of combat the addon snapshots desired settings, installs one owner’s overrides, and configures secure mouse buttons. Each claimed ability input has eight explicit chord routes. Empty chords share a secure no-action target. Fixed views always use their displayed assignment. Dynamic view buttons have explicit secure attributes for each modifier prefix. Movement binds directly to native commands. No action slots are allocated.

Modifier events repaint icons without rewriting secure attributes. Cooldown, inventory and usability events are coalesced within a frame. One timer checks range only for visible assigned spells with a target and queries a repeated spell once per tick. Rendering uses preallocated views and control frames. Combat edits are written to desired settings, and applied at PLAYER_REGEN_ENABLED.

The editor captures input only while its modal is visible. It accepts explicit spellbook, inventory and macro cursor payloads. An unsupported payload stays on the cursor. Saved macros are addressed by unique name. Missing, renamed or duplicate macros are inert until corrected.
