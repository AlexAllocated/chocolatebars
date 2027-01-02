-- Generated from CHANGELOG.md by scripts/bump_version.py.
local _, H = ...
H.releaseNotes = {
    {version="1.21.5", entries={
        "New players see a short introduction before choosing a preset. Close it to skip. It won’t play automatically if you already use ChocolateBars.",
        "To watch it anytime, open More Addons by Chev in settings and select ChocolateBars in the new fullscreen view.",
        "Your global flavor now colors settings and the video player. Bar previews keep their own flavors.",
    }},
    {version="1.21.4", entries={
        "If another addon uses /cb, open settings with /chocolatebars instead.",
        "Open More Addons by Chev in settings. Gary’s off-screen reply in the QuestTogether video now leaves Fern’s mouth still.",
    }},
    {version="1.21.3", entries={
        "The active bar now glows silver to match the foil on Peanut Butter Cups.",
        "Open More Addons by Chev and press Play on the QuestTogether card to watch a 91-second introduction. You can watch without installing QuestTogether.",
    }},
    {version="1.21.2", entries={
        "Type /chocolatebars notes and click the gold Play button to watch Just a Couple Friends.",
        "See how to cast a lower rank once, pin a rank or change ranks with the mouse wheel.",
    }},
    {version="1.21.1", entries={
        "Type /chocolatebars notes and click the gold Play button above the notes.",
        "Drag the timeline to rewind or skip ahead. Click CC to toggle subtitles, or drag the lower-right corner to resize the player.",
    }},
    {version="1.21.0", entries={
        "With the bar locked, right-click a spell with multiple learned ranks. Left-click a rank to cast it once, even in combat. The star marks your current rank.",
        "For supported buffs, target a friendly player to see a suggested rank. Level ranges are estimates. Gold marks your highest learned rank.",
        "Outside combat, scroll over the spell or right-click a lower rank in the menu to pin it. Choose the highest rank to clear the pin.",
        "Auto-upgrade now saves learned upgrades on unpinned keys. Turning it off keeps those upgrades. Turn off spell rank badges under Global → Action bars to see plain numbers in tooltips.",
        "Open /chocolatebars notes and press Play above the notes to watch Just a Couple Friends.",
    }},
    {version="1.20.0", entries={
        "Right-click X on the Base layer and open Choose Mapping → Key Bindings. Pick Toggle Quest Log and confirm to replace Sit / descend. If a stance is active, select Default Base first.",
        "Accidental spell drops still leave movement intact. To undo a replacement, use Options → Restore inherited binding. WoW keeps your saved shortcuts.",
        "The Key mappings tab explains why a choice is unavailable. If a shortcut needs a physical input, use Bind input to assign one and return to your search.",
        "Shared applies to this character. Resetting a control, clearing a layer and unbinding an input now ask for confirmation. Unbind physical input affects all characters and layers.",
    }},
    {version="1.19.0", entries={
        "Select Random flavor or Random favorite, then open Global → Appearance → Reroll flavor. Leveling up is on by default. You can also choose Eat food or a 30- or 60-minute timer.",
        "Turn off Login or reload to keep your last picks between sessions. Bars and layers using the same random option share a flavor. Fixed choices stay put.",
        "Automatic rolls are at least 15 minutes apart by default. Click the die to roll immediately and restart the wait.",
        "If a change is due during combat or a loading screen, it waits until you’re back in play. Multiple pending changes roll together.",
    }},
    {version="1.18.0", entries={
        "Out of combat, unlock the padlock and drag a spell or shortcut from one device to another to move it.",
        "To keep the original, drag with the middle mouse button. You can also middle-click the action, then left-click its destination.",
        "The Change device button preserves the center and scale of your snapped bars in the current Edit Mode layout. Larger bars move inward or shrink only as needed to fit the screen.",
        "Two devices can save different actions for the same key combination. The first enabled device in the list with an action assigned to that combination takes priority.",
    }},
    {version="1.17.1", entries={
        "Drag Clear Current Transmogrifications from the transmog window onto a key. Press it to show the original appearance of your equipped gear.",
        "Existing shortcuts are fixed automatically when you log in. You can keep the same key.",
    }},
    {version="1.17.0", entries={
        "Unwrap Ice Cream Sandwich, our 26th flavor, to find vanilla ice cream between chocolate wafers. Press a key to squeeze a little filling out the sides.",
        "The three swatches beside each flavor show the chocolate, wrapper and accent colors.",
        "Open Global → Appearance → Style presets to compare all four styles. Try a device, flavor and layer in the preview without changing your bars.",
        "Keycaps shows just the chocolate keys on a transparent background. If you used Minimal, your bars keep their Actions only look and the picker shows Custom.",
        "Tartarus stick directions now show arrows without extra text. If you map a direction to a different key, its label still appears.",
    }},
    {version="1.16.0", entries={
        "New players can choose Classic, Unwrapped, Outlined or Minimal before the first unwrap. If you’re setting up QuestTogether too, its welcome window opens first.",
        "Open Global → Appearance → Style presets to compare Base, Shift and Ctrl. Outlined gives transparent slots thin borders and color-coded labels. Minimal hides empty slots during play.",
        "Updating keeps your current look. Applying a preset changes global appearance settings and keeps your flavor, mappings, bar positions and device overrides.",
    }},
    {version="1.15.1", entries={
        "Closed the small gap between the wrapper and the chocolate on both standalone and snapped bars. The foil roll now settles flush against the bottom edge as the bar unwraps.",
    }},
    {version="1.15.0", entries={
        "Give each stance or form its own shortcuts on any layer. For example, change **Shift+F** in Cat Form and keep your usual spell in every other form.",
        "With **MaxDps** and your class module enabled, recommended spells glow on your bars. A gold badge shows which modifier to hold when the spell is on a hidden layer.",
        "Choose a label color for each layer, adjust text size and outline, and change or hide key borders on minimal styles.",
        "Your bars now update individual keys when cooldowns, range or usability change. Hidden bars skip range checks.",
        "Find QuestTogether and its CurseForge link under **More Addons by Chev** in settings.",
    }},
    {version="1.14.0", entries={
        "Open **Troubleshoot** or run **/chocolatebars diagnostics**. Choose a topic or check everything, then review the findings.",
        "Copy an anonymous report if you want to share it. Nothing is sent automatically.",
    }},
    {version="1.13.0", entries={
        "Try **/chocolatebars tip** to draw from 20 tips on mapping keys, arranging bars and choosing flavors. Only you see them.",
        "Outside combat, click a gold link to open the relevant settings. For a quieter login, turn off **Startup tips** under **Global → Action bars**. You can still request tips anytime.",
    }},
    {version="1.12.1", entries={
        "Click the die beside **Random flavor** or **Random favorite** in Settings or the candy menu on your bar. The menu stays open so you can roll again.",
        "Bars and layers using the same random option share the new pick. Save at least two favorites to get a different favorite each time.",
    }},
    {version="1.12.0", entries={
        "Each **Edit Mode** layout remembers your devices, which ones are enabled, and where the bars sit. Copy a layout to start with the same setup. Your spell assignments stay with each device across layouts.",
        "If two devices send the same keys, enable the Tartarus in one layout and the keyboard in another. Under **Devices**, turn off the one you’re setting aside. Selecting a device only changes which one you’re editing.",
        "Unlock the bars to drag shortcuts, including movement commands, between keys on one device. Your saved WoW bindings stay intact. To undo a move, choose **Options → Restore inherited binding** on each affected key.",
        "If an older version removed a binding, set it again once in WoW’s **Keybindings**. Your keypad spells stay put.",
        "Snapped bars now kick away from the bitten corner and settle back together. The decorative row stays connected to the keyboard during a full unwrap.",
    }},
    {version="1.11.1", entries={
        "Standard keyboards now get a rounded bite in the upper right corner after unwrapping. If the right end stays wrapped, the bite moves to the lower left. Snapped bars share one bite. Only decorative keys lose a piece, and the unwrapped title stops just before the bite.",
        "Turn off **Take a bite** under **Global → Animation and sound** to keep every bar intact and silence the crunch. To keep the bite and mute just the sound, set **Crunch volume** to zero.",
        "Mouse devices now have a **Change device** button in **Devices**, so you can switch back to a keyboard or keypad without removing the mouse first.",
    }},
    {version="1.11.0", entries={
        "In **Devices**, turn on **Extra keys** for the full or right-hand keyboard. On QWERTY this restores minus, equals, both brackets and apostrophe. Each switch starts off. You can hide the keys again without losing your assignments. Support for wider layouts is limited, so you may see minor visual glitches.",
        "Tartarus bars now blend into the right wrapper and show their thickness when that edge is bare.",
        "With the padlock open, clicking a key keeps it raised. Pressing the physical key still gives you feedback.",
        "After the wrapper comes off, look for a bite in the exposed lower right corner of the Tartarus V2 Pro finger bar or a keyboard with **Extra keys**. The Peanut Butter Cups tray stays whole.",
        "Adjust **Crunch volume** under **Global → Animation and sound**. It starts at 80%. Set it to zero to mute just the bite. Chocolate gets a deep crunch and S’mores keeps its crisp cracker snap.",
    }},
    {version="1.10.1", entries={
        "In **Devices**, set **Mapped keys** and **Empty keys** separately. By default, Tartarus key numbers disappear when you assign an action. Keyboards and mice keep their labels. Empty keys show labels by default on every device.",
        "The glow stays steady as you switch layers. Under **Layer activity**, **Glow intensity** starts at 50% for new setups. Your saved brightness stays the same.",
        "**Keycaps only** keeps each flavor's shapes and colors, including wide and angled Tartarus keys. Pressing the V2 Pro stick in a direction now depresses the entire wedge.",
        "Snapped bars share one title strip with evenly spaced controls. Shading continues across the bottom edge, and torn wrappers cover the glow at both ends.",
        "Peanut Butter Cups now comes in deep orange with copper foil. Espresso Truffle comes in coffee-brown paper. The outline and glow now follow the flat cup tray and the thinner S'mores cracker.",
        "Dragging the top edge keeps Settings on screen. If the window gets lost, click the cog to bring it back.",
        "Outside combat, click a mapped QuestTogether shortcut to open the Party Quest Log or use any of the other six commands.",
    }},
    {version="1.10.0", entries={
        "If you used the old manual layout, open **Devices**, select **Tartarus V2 Pro** and choose **Get V2 Pro profile**. Import it in Synapse 4. Your spells stay on the same numbered buttons. The bottom row now sends F6 through F9.",
        "Synapse can skip four assignments without warning. In **Customize**, use Standard mode. Check the side buttons from top to bottom (28 = F10, 29 = F11, 30 = F12) and the stick press (31 = L). For each missing assignment, click the button, choose **Keyboard Function**, press the matching key and save. Check that the stick is set to **Rotated** with four-way arrow keys.",
        "Click the cog or type **/chocolatebars** to open **Global**. The shortcut in Blizzard Settings closes that panel as it opens ChocolateBars. Press Escape to get back to the game.",
        "Under **Layer activity**, each effect now has its controls alongside it. Adjust outline strength, glow intensity and pulse speed, or dim inactive keys to 10%. The glow runs under the keys and wrapper and keeps pulsing as you switch layers.",
        "Ability icons fit the raised keys more closely. Hidden titles stay visible until the wrapper or box opens. Press a **S'mores** key to squeeze out the marshmallow.",
    }},
    {version="1.9.7", entries={
        "The keys now have a deeper brown with the same glossy edges. That makes **Milk Chocolate** easier to tell apart from **Caramel Chocolate**, even with the wrapper off.",
    }},
    {version="1.9.6", entries={
        "Click the heart beside a flavor in Settings or the candy menu on your bar. The menu stays open so you can pick several. All your characters share the list.",
        "**Random on load** is now **Random flavor**. Mark at least one favorite to see **Random favorite** right below it. Choose it to pick from your favorites whenever you log in or reload the UI.",
    }},
    {version="1.9.5", entries={
        "Lowering **Global HUD opacity** now fades the whole bar together. Decorative keys stay hidden beneath the wrapper, even where bars snap together.",
        "Your saved opacity applies from the first frame, including while wrappers peel and mouse boxes open. Layer indicators appear once the animation finishes.",
    }},
    {version="1.9.4", entries={
        "**Matte finish** and **Opacity fade** now slide with the active layer. Use either effect on its own or pair them with the outline and glow.",
        "**Opacity fade** now dims only the keys. The title, wrapper, foil and chocolate base stay at their usual opacity. Adjust **Inactive key opacity** under **Global** in **Layer activity**.",
    }},
    {version="1.9.3", entries={
        "Each hand has four rows of five keys. On QWERTY, the right hand gains semicolon, comma, period and slash.",
        "Full bars snap together after ten keys per row. On QWERTY, the five extra keys are gone. Their assignments stay saved and inactive.",
    }},
    {version="1.9.2", entries={
        "Compared with 1.9.1, ChocolateBars is about 42% smaller to download and takes up 38% less disk space.",
        "We compressed the keyboard animations and wrapper artwork. All 25 flavors, 14 device layouts and 11 languages are still included in one download.",
    }},
    {version="1.9.1", entries={
        "Compared with 1.9.0, the download is 34% smaller and the addon takes up 23% less disk space. All 25 flavors and 11 languages are included.",
        "When you drag an action, its original key looks empty. Press Escape to put it back.",
        "When you drag a shortcut, a WoW icon replaces the pointer. The icon can differ from the symbol on the key.",
        "Pressing a key now lights up only the keycap, so even the paper tray under Peanut Butter Cups stays still.",
    }},
    {version="1.9.0", entries={
        "Open **Devices** and choose **Add device** to put a mouse or keypad beside your keyboard.",
        "Pick one of eight mouse layouts, including Naga and Basilisk. Give your side buttons distinct inputs in your mouse software so they can cast different spells from the keyboard.",
        "Your mouse and Tartarus thumb bar can each keep the same actions across layers or switch with Shift, Ctrl and Alt.",
        "Choose a flavor and wrapper for all devices. Override either setting for a device, a bar or a single layer.",
        "Unwrap a 3D chocolate bar or open a box to reveal your chocolate mouse. Try **Peanut Butter Cups**, our 25th flavor, alongside **Peanut Butter Chocolate**.",
    }},
    {version="1.8.0", entries={
        "Drag a companion from the Pet Journal or a saved transmog outfit onto a key. **Collections** also includes random pets, favorite mounts and the flight style switch where available.",
        "Map a combat pet spell or command by dragging it onto a key. The key keeps its assignment when you rearrange the pet bar. Middle-click a spell marked **A** to toggle autocast.",
        "Unlock **Arrange** and drag empty space to move a snapped group. Drag an attached bar by its title to separate it.",
        "Hover a spell in your spellbook to light up its keys. Flyouts now show cooldowns and charges. Outside combat, drag a spell out of a flyout onto its own key.",
        "Account and character macros can share a name. If an action needs to stay on a Blizzard bar, you can link a key to its slot and use whatever you put there.",
        "Keys now show equipped items, crafting quality and locked outfits. Releasing an empowered spell after switching layers or pages releases the original action.",
    }},
    {version="1.7.1", entries={
        "The spellbook now checks all eight layers and every learned stance on your current layout. Spells stay marked as mapped when you switch layers or forms.",
        "Fixed a thin gap that could appear between snapped keyboard bars at some scales. The fix covers all 24 flavors.",
    }},
    {version="1.7.0", entries={
        "Unlock **Arrange** or open **Key mappings** and drag a shortcut to another key. This changes the active WoW bindings for every character using that set. The command’s other key stays bound.",
        "The shortcut icon replaces your pointer. Drop it on another shortcut or ability to pick up what was there. Click a new key to place it or press Escape to discard it.",
        "Lock the bars and left-click a shortcut to open your bags, sheathe your weapon or use other supported commands. If a command needs the keyboard, hovering or clicking shows which key to press.",
        "Drag a bar near another in Arrange or Edit Mode. Gold guides help the edges and centers snap into line horizontally and vertically. Hold Alt to move freely.",
    }},
    {version="1.6.0", entries={
        "Choose **Tartarus V2 Pro** to see the five-row keypad and a thumb bar with three side buttons and a clickable stick. Open **Setup guide** for the Synapse 4 remaps.",
        "Tartarus V2 and Pro each remember their own bars, wheel visibility and placement, starting with a copy of your previous layout.",
        "Unlock Arrange to see every title and a gold border. Drag empty space to move a bar or drag any corner to resize the group. Hold Ctrl for 5% size steps.",
        "Choose **Global → Action bars → Arrange mode → Abilities only** to keep your layout in place while you move spells.",
        "Drag a bar near screen center to snap it there. A vertical gold guide marks the center of the whole group, including the thumb bar and wrapper ends. Hold Alt to place it freely.",
    }},
    {version="1.5.1", entries={
        "Across all 24 flavors, the translated candy names now fit the signs, ribbons and lettering styles of their original wrappers.",
        "The small logos and compact covers have also been redrawn for half keyboards, Tartarus bars and snapped bars.",
    }},
    {version="1.5.0", entries={
        "All 24 flavors have their own candy names, logos and taglines in each of the ten translated WoW locales. Your wrappers automatically follow your game language.",
        "Full and half keyboards, Tartarus bars and snapped bars show the new artwork. After the wrapper peels away, the same candy logo stays on the side.",
    }},
    {version="1.4.1", entries={
        "US Dvorak and standard Colemak are now available in Global → Appearance → Keyboard layout. Both work on the full keyboard and either half, and keep your spells on their assigned letters.",
    }},
    {version="1.4.0", entries={
        "Choose QWERTY, French AZERTY, or German QWERTZ in Global → Appearance. The full keyboard and both halves place spells on the same letters when you change layouts, including modifier and stance mappings.",
        "Settings, the mapping picker, key tooltips, and status indicators now follow your WoW language. Choose your keyboard layout independently. Tartarus V2 and Pro keep their Synapse profile inputs.",
    }},
    {version="1.3.10", entries={
        "Open patch notes and choose Join our Discord to copy the ChocolateBars invite. Bumblebee posts each release in a dedicated channel for your language.",
        "Use Older and Newer to browse release series. Each page starts with the feature release and includes the patches that followed. Earlier English-only entries remain available.",
    }},
    {version="1.3.9", entries={
        "Drag abilities between ChocolateBars and visible Blizzard action bars. Unlock ChocolateBars to drag an ability out. Dropping it on an occupied slot puts the previous ability on your cursor so you can choose where it goes.",
        "Before you drop, hover over a ChocolateBars key to see its current spell, rank, item, or linked Blizzard action. When you drag the other way, the Blizzard slot under your cursor lights up.",
        "Replace an inherited ability in a stance and you can place that ability on another key in the same stance. Your default Base mapping stays in place.",
        "Modifier layers now show movement shortcuts bound to that exact combination, including Sit/Move Down on Shift+S.",
        "New setups mark the active layer with a foil tab and a soft flavor-colored glow. The glow and optional outline slide between snapped bars when you hold a modifier. Clicking an ability on another bar keeps those cues on the layer selected by your keyboard.",
    }},
    {version="1.3.8", entries={
        "Bars now lock themselves 30 seconds after your last edit in Arrange mode, so you can click to cast again. The timer waits while you’re dragging a bar or carrying an ability. You can still click the padlock to lock immediately.",
    }},
    {version="1.3.7", entries={
        "**Keycaps only** leaves just the molded chocolate pieces. **Outlined slots** follows the same shape around spells and empty keys. Try Chocolate Cherry Float for heart-shaped slots that still show their keybindings.",
        "Pick your device at the top of Settings, then go to **Global → Appearance → Bar artwork** to choose how all your bars look. Left wrapped is the default. Right wrapped, both ends wrapped, unwrapped, and the minimal styles are all in the same menu. You can still mix flavors across bars and layers.",
        "**Key mappings** shows the bar and layer or stance you’re editing, even if you hide your HUD titles. The Tartarus thumb bar has its own label.",
        "Want a clearer cue when you hold Shift? Turn on **Bar outline** under **Global → Layer activity** to trace the active bar in its flavor’s color. The opacity and matte intensity sliders now sit directly beneath their toggles.",
        "The full chocolate bar stays visible as the paper peels. In **Keycaps only**, the backing breaks away from the keys. In **Outlined slots** and **Actions only**, the caps go with it. Use the replay arrow in the Global or Bars preview to watch the animation there and on your HUD.",
    }},
    {version="1.3.6", entries={
        "**Keycaps only**, **Outlined slots**, and **Actions only** now play the full unwrap when **Animate wrapper peels** is on. The foil peels back, the extra chocolate breaks away, and your keys settle back to the opacity you chose. Try it on reload or when switching flavors.",
    }},
    {version="1.3.5", entries={
        "Learn Rank 2 of Demoralizing Roar and your existing key will cast it. Whenever WoW retires a lower rank, ChocolateBars updates the key automatically, including on modifier layers and stance bars.",
        "Spell keys now use your highest learned rank by default. If you keep a cheaper heal on purpose, turn off **General → Auto-upgrade spell ranks**. Your key goes back to the rank you originally mapped if you can still cast it.",
    }},
    {version="1.3.4", entries={
        "On a wrapped bar, the active foil tab stays on the top wrapper even when you hide the title. On a bare bar with its title hidden, the tab points at the first key. Hold Shift to see it slide to the Shift bar in either layout.",
    }},
    {version="1.3.3", entries={
        "Wrapped bars keep their paper across the top when **Title bars** is set to **Hide always** or **Show on hover**. Only the name and buttons disappear. The foil tab still points at the first key, and your rows stay lined up when a modifier switches between wrapped and unwrapped layers.",
    }},
    {version="1.3.2", entries={
        "Want transparent action bars? In **General → Bar artwork**, choose **Outlined slots** to keep a thin border and key label on every slot, even the empty ones. **Actions only** hides empty slots until you start arranging or pick up an ability.",
        "**General → Title bars** lets you hide the titles entirely or show them on hover. Point anywhere on a snapped group to reveal its controls. With titles hidden, the foil tab points at the first key and slides along the row when you hold Shift. Use /chocolatebars arrange to unlock your bars and WoW Edit Mode to move them.",
        "Wrapper artwork covers the spell icons, cooldowns and key labels until the foil peels past them, even on snapped bars with their titles hidden.",
        "Keep your extra Blizzard bars with **General → Blizzard action bars → Hide main bar**. You can also show all Blizzard bars or hide them all.",
        "On Tartarus V2 and Pro, turn off **Show keypad wheel** under **Bars** to remove the wheel column. Snapped refills, the thumb bar and the animated wrapper all fit the narrower keypad.",
        "**Global HUD opacity** adjusts all your bars together. Unlocking Arrange pauses mouse casting, so you can move an ability without using it. Lock the bars to cast by clicking again.",
    }},
    {version="1.3.1", entries={
        "Use **General → HUD appearance → Global HUD opacity** to dim or brighten all your bars together. Each bar keeps its own opacity and inactive fade.",
        "Unlock the Arrange padlock to move abilities without casting them by accident. Close it to use abilities with the mouse again.",
    }},
    {version="1.3.0", entries={
        "Click the candy beside the gear to pick a flavor for all bars that use your shared default. Pick **Random on load** to try a different flavor each time you log in or reload. Bars and layers with their own flavor keep it.",
        "Snap four Peanut Butter bars together and the Buttercups share one big scene over Thunder Bluff. Every flavor now gets a continuous illustration when the whole row matches. Mix flavors to see the smaller covers.",
        "Hover a key to see what its indicators mean. Maul tells you when it’s queued for your next swing, and an empty stack of potions tells you it’s out. The tooltip updates while you hover.",
        "The foil tab slides between snapped bars as you hold and release a modifier. Clicking a key on an inactive bar brings its focus cues up for as long as you hold the mouse button.",
        "In **Unwrapped** mode, the top lifts up, the sides break away to the left and right, and the foil roll drops below your keys. You can now drag the chocolate all the way to the bottom of the screen and let the foil hang over the edge.",
    }},
    {version="1.2.2", entries={
        "Using a Razer Tartarus? Choose Tartarus V2 or Tartarus Pro under Bars, then use Get V2 profile or Get Pro profile for the matching Synapse 4 download and import instructions. You can also import the file included with the addon.",
        "Already set up your keypad? Choose your model and keep your existing key mappings, layers and bar positions.",
    }},
    {version="1.2.1", entries={
        "All 24 flavors now have artwork drawn for each bar shape. Try Peppermint Bark on a left-hand keyboard to see the dog walking its yo-yo, switch to the right half for a close-up of the yo-yo, or detach the Tartarus thumb bar for a little paw-print label.",
        "Snapped bars share a wrapper wherever matching flavors sit next to each other. If Base and Shift are Peppermint Bark and Ctrl is White Chocolate, Base and Shift now get one big Twirl cover.",
        "Changing devices in Settings peels the new wrapper on your HUD and in the preview. On Tartarus, the wide end of each sleeve covers the last decorative chocolate square, giving the flavor logo more room.",
    }},
    {version="1.2.0", entries={
        "**Tartarus V2 and Pro.** Import the Synapse 4 profile for your model from the addon's profiles folder, then choose Tartarus V2 / Pro under Bars. Drop a spell on piece 07 and press W to cast it. This frees W from Move Forward in WoW. If Up Arrow was also bound to Move Forward, the thumbstick still moves you.",
        "**Build a row of refills.** Give Shift its own keypad, unlock Arrange, and drag that refill to the highlighted edge of Base to snap them together. Keep the thumb bar on the right, detach it, or hide it. Its controls work the same on every layer. The keypad wheel uses F6, F7 and F8, so your mouse can keep scrolling the camera.",
        "**Pick a flavor.** All 24 flavors fit the keypad. Snap matching refills together and one wrapper peels across the whole row, thumb bar included. Keyboard players get the new Matte intensity slider too. Find it under General when Matte finish is on.",
        "**Patch notes in game.** Catch up once when a major or minor update arrives. Open Patch notes in General or type /chocolatebars notes to read them again or browse older releases.",
    }},
    {version="1.1.1", entries={
        "Choose **Unwrapped** and watch the paper peel, the spare chocolate snap off, and the foil slide away. Your keys stay put through the whole reveal.",
        "With two or more bars on screen, a small foil tab marks the active one and idle bars fade to 80% by default. In **General → Layer activity cues**, you can mix in a matte finish or a printed diamond and underline. A single bar keeps a plain title as you switch layers.",
        "The wrapper tear slider now gives you finer control over quiet sounds. Its new 50% default plays at the old 25% loudness. Your saved tear loudness carries over, and the break and snap sounds still have their own slider.",
    }},
    {version="1.1.0", entries={
        "Every flavor has its own illustrated wrapper now. Watch the Buttercups fly over Thunder Bluff or see what’s brewing on Espresso Truffle. The foil rolls down to reveal your keys. Snap bars of the same flavor together and they share one big label.",
        "Try a flavor or change which ends are wrapped in Settings to see the peel in the preview. Under General you can turn off animations or sound, or set the paper tear and the snap to different volumes.",
        "Starting with a keyboard full of empty keys? ChocolateBars now shows what’s already on your bound Blizzard action-bar slots. Drop something new on a key when you’re ready to make it yours.",
        "Queued attacks like Maul, procs, range warnings, and other combat cues now follow the shape and colors of each flavor. The gear on a single bar or a fully snapped row opens Shared defaults. If you open Settings during combat, the bar lets you know to try again afterward.",
    }},
    {version="1.0.0", entries={
        "Place spells, macros, items and WoW shortcuts on a full, left-hand or right-hand keyboard for Retail and Forever.",
        "Switch between up to eight modifier layers, group them onto bars, snap bars together and save positions per Edit Mode profile. Give stances their own Base overrides.",
        "Choose from 24 chocolate flavors. Mix flavors, wrapper styles and wrapped ends across layers.",
        "Use /chocolatebars debug for the searchable LibChev log, or /chocolatebars diag for a copyable support report.",
    }},
}
