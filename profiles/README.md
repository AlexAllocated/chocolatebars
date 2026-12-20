# ChocolateBars for the Razer Tartarus

## Tartarus V2 Pro

[Download for Tartarus V2 Pro](https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/ChocolateBars-Tartarus-V2-Pro.synapse4)

1. Open **Tartarus V2 Pro** in Razer Synapse 4. Choose **Import** from the profile menu and select `ChocolateBars-Tartarus-V2-Pro.synapse4`. A copy is included in `Interface/AddOns/chocolatebars/profiles`.
2. Select **ChocolateBars** in Synapse. In WoW, open **Devices → Tartarus V2 Pro → Get V2 Pro profile** to see the assignments.
3. **Check the three side buttons and the stick click after import.** Some Synapse 4 versions reset these controls. Under **Customize**, select each missing assignment, choose **Keyboard Function**, press the matching key below and save. The top side button should send **F10** even if it still shows Hypershift.

For a manual setup, start with the [factory keymap](https://dl.razerzone.com/master-guides/RazerSynapse4/TARTARUSV2PRO-00000747-en.pdf) and make the following changes.

| Control | Send to WoW |
| --- | --- |
| Wide keys 7, 13, 19, 24 | F6, F7, F8, F9 respectively |
| Side buttons 28, 29, 30 from top to bottom | F10, F11, F12 respectively |
| Thumbstick press 31 | L |
| Thumbstick movement | Four-way digital mode with the matching arrow keys |

Leave the other keys at their defaults. From top to bottom, the five rows should send the following inputs.

~~~text
`   1  2  3      4  5
F6  Q  W  E      R  T
F7  A  S  D      F  G
F8  Z  X  C      V
F9  B  I  Space
~~~

The side buttons will send ordinary key presses instead of switching profiles or keymaps. Hold modifiers on your keyboard or another device to change layers. WoW sees the same signals from both devices, so check the bindings for F6 through F12, L and Space before replacing them. Keep arrow keys bound to movement if you plan to put abilities on WASD. The thumb bar stays on one layer by default. Turn on **Devices → Thumb follows modifiers** for separate assignments. Key 20 is a finger key on this model.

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
