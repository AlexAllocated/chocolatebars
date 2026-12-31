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

Dropping an ability on an unconfigured keyboard key binds its letter, number or punctuation key for the current character. A saved ability from an earlier build uses the same default after reload. Capture an input to customize the key, or choose **Unbind physical input** to use its abilities by mouse only. If another ChocolateBars control already owns that input, rebind or clear it before assigning the ability.

The exact held combination selects Base, Shift, Ctrl, Ctrl+Shift, Alt, Alt+Shift, Alt+Ctrl or Alt+Ctrl+Shift. A mouse button configured by the device software to emit Shift participates exactly as a keyboard Shift event does. A captured modifier-only input is a layer indicator. Primary mouse clicks are reserved for interacting with WoW. The wheel and extra mouse buttons can be captured explicitly.

ChocolateBars checks both primary and alternate WoW movement bindings on login and when bindings change. On a keyboard or the Tartarus thumb bar, a matching Base key shows its movement command and rejects ability drops. Directional commands show arrows. If you bind Shift+S to Sit/Move Down in WoW, S shows a down arrow on the Shift layer. Other modifier layers only show an arrow if you bind their exact shortcut too. In the changing HUD, hold the modifier combination while dropping an ability. In separate views or Settings, drop directly onto the chosen layer.

ChocolateBars leaves an empty modified chord on a movement key available to WoW. An explicitly bound WoW movement chord such as Shift+D can also take a ChocolateBars ability. Dropping the ability temporarily overrides Shift+D. Clearing the ability restores the shortcut unless you moved it elsewhere. Existing assignments on formerly protected modifier layers are available immediately after upgrading.

The **Tartarus V2 Pro** has its own mappings. Choose **Get V2 Pro profile** and [import it into Synapse 4](../profiles/README.md#tartarus-v2-pro). The five rows send 1–6, QWERTY, ASDFGH, ZXCVB and F6–F9. Previously assigned actions stay on their numbered buttons.

**Check buttons 28–31 even if the import succeeded.** Set the three side buttons from top to bottom to F10, F11 and F12 and the stick press to L. [Restore any missing assignments in Synapse](../profiles/README.md#check-the-four-thumb-buttons-after-import). Use Rotated orientation and four-way arrow keys. Enable **Thumb follows modifiers** to switch the thumb bar with the finger keys. Paired diagonals follow their two adjacent directions.

The Tartarus V2 or Pro uses the [ChocolateBars Synapse 4 profile](https://github.com/AlexAllocated/chocolatebars/tree/main/profiles). Wheel up, click and down send F6, F7 and F8. Dropping an ability on the keypad wheel temporarily overrides a shortcut on the corresponding F-key chord. Your mouse wheel and middle button keep their own WoW bindings. The small and large thumb buttons send B and L, and the joystick sends arrow keys. The physical input shown for each piece comes from the supplied profile.

To test a custom keyboard input, use an ordinary keyboard or numpad key you can spare. Extended function keys, Num Lock variants and left/right modifier distinctions depend on the keyboard, OS and client.

Each learned form can override individual keys on any of the eight layers. In **Key mappings**, choose **Shift** and **Default Shift** to set what Shift+F does across forms. Choose **Cat Form** to change just Shift+F in Cat Form. An untouched key inherits that same layer’s spell, shortcut or linked WoW action slot. **Leave empty in this stance** silences just that combination. **Remove stance override** resumes inheritance. The form’s spell identity keeps assignments stable when the stance bar changes order. To remap protected keyboard movement, select **Default Base**.

Each enabled device can claim inputs. Selecting a device in Settings lets you edit it while your other devices keep working. Choose distinct signals for different physical buttons. For example, use Numpad 1 for the first MMO mouse button to leave the keyboard’s 1 free. A full keyboard assignment remains saved when switching to a half that omits the key. Switching back restores that assignment. Disable the HUD to release all temporary bindings. Resetting a control releases its assignments.

**Choose Mapping → Key Bindings** assigns commands like Autorun to the selected device and modifier layer. Shortcuts share the same character, specialization or talent loadout settings as spells. The full keyboard and its halves share their keys. The V2 Pro has its own assignments. Choose a command on a default layer to update the forms that inherit it. Choose it on a specific stance to override just that key on that layer. Existing overrides on other forms and layers stay intact.

Use **Arrange** or the **Key mappings** diagram to drag a shortcut. Hold a modifier to change the destination layer. Press Escape before dropping to cancel the move. A displaced shortcut or ability goes onto your cursor. Click another key to place it or press Escape to stop. If you drop a spell onto a shortcut and dismiss the shortcut, it returns when you remove the spell. If you move it elsewhere, the original key stays empty after you remove the spell.

- **Leave empty on this device** blocks the shortcut on the selected key and layer. Dragging a shortcut off the bar and right-clicking does the same thing.
- **Restore inherited binding** removes the local mapping on that key and layer. It follows the current WoW binding, including any changes you make later. It leaves separately mapped keys alone.
- **Blizzard Keybindings** is where you can change the actual primary and alternate shortcuts.

On a keyboard, drag a Base movement arrow onto another arrow to replace it. For example, drag **E → D** to put Turn Right on D, then press Escape to dismiss Strafe Right. E is now free for a spell. To undo this move, choose **Restore inherited binding** separately on E and D. If a WoW movement key was hiding an older Base spell, restoring the key also restores that spell beneath its movement binding.

To replace an inherited keyboard movement command directly, select **Base** and, if available, **Default Base**. Open **Choose Mapping**, select a spell or command, then review the old and new assignments. **Replace** applies the change only to this device in the current character’s mapping scope. **Cancel** returns to your search. **Restore inherited binding** undoes the replacement.

Ordinary ability drops onto inherited keyboard movement stay blocked. Thumb movement stays protected. Tartarus finger keys and explicit modified movement shortcuts can be reassigned. A Base key with stance overrides requires **Choose Mapping** before replacing all forms. The thumb bar keeps a single binding across modifiers.

With Arrange locked, left-clicks use the shortcut on the displayed layer. Bags, maps and targeting are examples. Commands that need a held key, unknown commands and panels unavailable during combat show the required key on hover and click. Unlock **Arrange** and right-click the key to open the mapping editor.

Moving an action from a linked Blizzard slot leaves the slot and its WoW shortcuts intact. The source key becomes empty on this device. Use **Copy** to keep it active. Disabling the device or switching to a layout without it releases its overrides.

## Switch devices with Edit Mode

Copy your keypad layout in **Esc → Edit Mode**. In the copy, choose **Devices → Change device → Left-hand keyboard** or use the device switches to enable the keyboard and disable the keypad. The two layouts now have independent device lists, enabled states, selections, mouse plates, sizes and placements. Character layouts keep those choices on that character. Account layouts and presets share them across characters. Device artwork, bar groups and the existing character, specialization and loadout mapping scopes still apply across layouts.

For example, button **08** on the Tartarus V2 Pro sends **W**. A spell on that button can override **Move Forward** while the keypad is active. With the keypad disabled, **W** uses your saved movement binding. Both physical devices send the same signal, so just selecting another device to edit does not switch the active inputs.

If an older version removed a shortcut, restore it once in **Blizzard Keybindings**. Check the primary and alternate keys for your preferred movement commands. Leave the keypad spell in place.
