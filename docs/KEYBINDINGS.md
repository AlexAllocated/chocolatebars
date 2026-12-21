# Inputs and layers

Open **Devices**, select your keyboard in the sidebar and choose **Keyboard layout**. QWERTY is the default. The AZERTY preset follows the French letter arrangement and QWERTZ follows the German arrangement. US Dvorak and standard Colemak are also available. All five show the number row and work with the full keyboard and both halves. An ability assigned to Y stays on Y when you change layouts, including on modifier layers and in stances. By default, each hand has four rows of five keys.

The standard full keyboard combines both halves and snaps after the tenth key.

| QWERTY row | Left hand | Right hand |
| --- | --- | --- |
| Numbers | 1 2 3 4 5 | 6 7 8 9 0 |
| Top | Q W E R T | Y U I O P |
| Home | A S D F G | H J K L ; |
| Bottom | Z X C V B | N M , . / |

**Extra keys** is available separately for the full and right-hand keyboards under **Devices**. Both switches start off. Enabling it widens every bar on that device by two columns. QWERTY adds `-` and `=` after 0, `[` and `]` after P, and `'` after the semicolon. Other layouts show their own legends next to the switch. The wider layouts have limited support and may occasionally show visual glitches.

If you used these keys before 1.9.3, your saved actions return when you show the keys again. Turning them off preserves their mappings. A key still visible on another enabled keyboard can still trigger its action.

**Naga side buttons** work independently of this switch. Add **Naga / MMO 12** in **Devices**. If buttons 11 and 12 send `-` and `=`, select each button in **Key mappings** and use **Bind input** to capture it. Assign actions to the mouse buttons directly. The mouse bar defaults to numpad minus and numpad plus. If you want different actions on the mouse and keyboard, give the mouse distinct inputs in Synapse.

The layout is shared across characters and independent of the WoW interface language. For a regional punctuation key that sends a different input than the printed legend, select the key in **Key mappings → Bind input** and press it once. Tartarus follows its model’s Synapse profile.

Dropping an ability on an unconfigured keyboard key binds its letter, number or punctuation key for the current character. A saved ability from an earlier build uses the same default after reload. Capture an input to customize the key, or choose **Clear input binding** to use its abilities by mouse only. If another ChocolateBars control already owns that input, rebind or clear it before assigning the ability.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

ChocolateBars checks both primary and alternate WoW movement bindings on login and when bindings change. On a keyboard or the Tartarus thumb bar, a matching Base key shows its movement command and rejects ability drops. Directional commands show arrows. If you bind Shift+S to Sit/Move Down in WoW, S shows a down arrow on the Shift layer. Other modifier layers only show an arrow if you bind their exact shortcut too. In the changing HUD, hold the modifier combination while dropping an ability. In separate views or Settings, drop directly onto the chosen layer.

ChocolateBars leaves an empty modified chord on a movement key available to WoW. An explicitly bound WoW movement chord such as Shift+D can also take a ChocolateBars ability. Dropping the ability removes that exact Shift+D shortcut from WoW. Clearing the ability leaves Shift+D unassigned. Existing assignments on formerly protected modifier layers are available immediately after upgrading.

The **Tartarus V2 Pro** has its own mappings. Choose **Get V2 Pro profile** and [import it into Synapse 4](../profiles/README.md#tartarus-v2-pro). The five rows send 1–6, QWERTY, ASDFGH, ZXCVB and F6–F9. Previously assigned actions stay on their numbered buttons.

**Check buttons 28–31 even if the import succeeded.** Set the three side buttons from top to bottom to F10, F11 and F12 and the stick press to L. [Restore any missing assignments in Synapse](../profiles/README.md#check-the-four-thumb-buttons-after-import). Use Rotated orientation and four-way arrow keys. Enable **Thumb follows modifiers** to switch the thumb bar with the finger keys. Paired diagonals follow their two adjacent directions.

The Tartarus V2 or Pro uses the [ChocolateBars Synapse 4 profile](https://github.com/AlexAllocated/chocolatebars/tree/main/profiles). Wheel up, click and down send F6, F7 and F8. Dropping an ability on the keypad wheel replaces a shortcut on the corresponding F-key chord. Your mouse wheel and middle button keep their own WoW bindings. The small and large thumb buttons send B and L, and the joystick sends arrow keys. The physical input shown for each piece comes from the supplied profile.

To test a custom keyboard input, use an ordinary keyboard or numpad key you can spare. Extended function keys, Num Lock variants and left/right modifier distinctions depend on the keyboard, OS and client.

On Base, each form or stance WoW reports for the character can override individual keys. Untouched keys inherit Default Base. A key assigned only in a stance is an assigned ChocolateBars input and can be empty in other stances. Modifier layers and protected movement keys are shared. Stance assignments follow the form’s spell identity if learning another form changes the order on the stance bar.

Each enabled device can claim inputs. Selecting a device in Settings lets you edit it while your other devices keep working. Choose distinct signals for different physical buttons. For example, use Numpad 1 for the first MMO mouse button to leave the keyboard’s 1 free. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD to release all temporary bindings. Clearing an ordinary ability key’s final assignment also releases that input.

**Choose Mapping** saves spells, items, uniquely named macros and collection actions on the selected ChocolateBars layer and stance. The **Key Bindings** tab writes the command to the current WoW binding set. If the set is shared account-wide, other characters using that set see the change. A native Base shortcut applies across stances, so choosing it replaces the control’s Default Base ability and stance overrides. Other modifier layers keep their assignments.

**Arrange** and the **Key mappings** diagram can move a visible WoW shortcut directly. The move replaces the exact primary or alternate you picked up. For example, moving Autorun from R to Shift+F leaves its Num Lock alternate alone. While you drag, the key looks empty and a matching WoW icon replaces your pointer. This icon can differ from the symbol on the key. Press Escape to put it back. The WoW binding stays in place until you drop the shortcut or right-click off the bar. After a successful drop, a displaced shortcut can be placed on another key. Dismissing it leaves the replaced key unbound from that command.

Base movement stays protected on keyboards and the thumb bar. Tartarus finger keys and explicit modified movement shortcuts can be reassigned. A Base key with stance overrides requires **Choose Mapping** before replacing all forms. The thumb bar keeps a single binding across modifiers.

With Arrange locked, left-clicks use the shortcut on the displayed layer. Bags, maps and targeting are examples. Commands that need a held key, unknown commands and panels unavailable during combat show the required key on hover and click. Right-click still opens the mapping editor.

ChocolateBars displays the native shortcut that is currently bound, including its alternate key, without importing a character’s setup or changing bindings on login. Dropping or choosing an ability permanently removes the replaced shortcut from the active WoW binding set. This includes native movement on numbered Tartarus finger keys. For example, assigning W removes W from Move Forward and preserves its alternate Up Arrow binding. WoW saves this change across stances, even when the spell is assigned to just one stance. Clearing an ability, disabling the addon or switching device views leaves that shortcut unbound. Assign the command again in **Blizzard Keybindings** or **Choose Mapping → Key Bindings** to bring it back.
