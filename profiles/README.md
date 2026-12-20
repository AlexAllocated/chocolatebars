# ChocolateBars for the Razer Tartarus

## Tartarus V2 Pro

Use this profile if ChocolateBars shows **Get V2 Pro profile**. If your addon still shows **Setup guide**, keep using the [earlier manual layout](https://github.com/AlexAllocated/chocolatebars/blob/3641e2aa7f517d154d3a0bfe3e65bc319b3e1591/profiles/README.md#tartarus-v2-pro) until you update. The finger keys changed.

[Download the Tartarus V2 Pro profile](https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/ChocolateBars-Tartarus-V2-Pro.synapse4)

1. Open **Tartarus V2 Pro** in Razer Synapse 4. In the profile menu, choose **Import** and select `ChocolateBars-Tartarus-V2-Pro.synapse4`. The addon also includes a copy in `Interface/AddOns/chocolatebars/profiles`.
2. Select the imported **ChocolateBars** profile. Open **Customize** and select **Standard** mode.

### Check the four thumb buttons after import

**Synapse can report a successful import and still skip all four of these assignments.** Compare the three side buttons and the joystick press with this table. If all four match, skip to the joystick settings.

| Button | Where to click in Synapse | Keyboard key |
| --- | --- | --- |
| **28** | Top side button, even if it says Hypershift | **F10** |
| **29** | Middle side button | **F11** |
| **30** | Bottom side button | **F12** |
| **31** | Center click of the joystick, pressed straight in | **L** (letter L) |

**To fix a missing or incorrect assignment**

1. In **Synapse → Tartarus V2 Pro → Customize**, check that **ChocolateBars** and **Standard** are still selected. For button 28, stay on Standard even if its current action is Hypershift.
2. Click the affected button on the device picture. For 31, select the stick press, leaving the four directions alone.
3. Choose **Keyboard Function** and press the key in the table on your keyboard. For example, to repair 28, press **F10**.
4. Click **Save**. Repeat for each incorrect button, then reopen **Customize** and check all four. Importing again can undo the repair. Leave your WoW keybindings as they are.

### Joystick settings and finger keys

Check **Rotated** orientation and **4-way** digital mode. Up, right, down and left should send the matching arrow keys. Keep the arrow keys bound to movement in WoW if you use WASD for abilities.

| Finger buttons | Keys sent from left to right |
| --- | --- |
| 1–6 | `1` `2` `3` `4` `5` `6` |
| 7–12 | `Q` `W` `E` `R` `T` `Y` |
| 13–18 | `A` `S` `D` `F` `G` `H` |
| 19–23 | `Z` `X` `C` `V` `B` |
| 24–27 | `F6` `F7` `F8` `F9` |

In WoW, choose **Devices → Tartarus V2 Pro**. Existing actions stay on their numbered buttons. WoW treats the matching keyboard and keypad signals as the same input. Hold modifiers on another device to change layers. The thumb bar stays on Base by default. Enable **Thumb follows modifiers** for separate thumb assignments.

## Tartarus V2 and Tartarus Pro

[Download for Tartarus V2](https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/ChocolateBars-Tartarus-V2.synapse4) · [Download for Tartarus Pro](https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/ChocolateBars-Tartarus-Pro.synapse4)

Open your Tartarus in Razer Synapse 4 and choose **Import** from the profile menu. Browse to the file for your model, import **ChocolateBars**, then select that profile. You can switch back to your previous profile from the same menu.

| Tartarus control | Sends to WoW |
| --- | --- |
| 01–05 | 1, 2, 3, 4, 5 |
| 06–10 | Q, W, E, R, T |
| 11–15 | A, S, D, F, G |
| 16–19 | Z, X, C, V |
| Wheel up / click / down | F6 / F7 / F8 |
| Thumbstick | Arrow keys using the stock four-way setting |
| Small thumb button | B (bags with WoW’s default binding) |
| Large thumb button (20) | L (quest log with WoW’s default binding) |

Move with the stick and use the finger keys for abilities. The keypad wheel shares F6–F8 with your keyboard. Your mouse keeps its own scroll and middle-click bindings. Hold Shift, Ctrl or Alt on your keyboard or another device when you want a modified action.

The profile works with ordinary WoW action bars. In **Settings → AddOns → ChocolateBars**, open **Devices → Add device** and choose **Tartarus V2** or **Tartarus Pro**. The **Get V2 profile** or **Get Pro profile** button shows the download link and bundled filename for that model. Once the profile is active in Synapse, drop an ability onto a piece. ChocolateBars already knows the inputs in this profile. For example, a spell on piece **07** casts when WoW receives **W** from either the keypad or your keyboard.
