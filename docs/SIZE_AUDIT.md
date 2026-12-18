# ChocolateBars size audit

December 17, 2026 · Measurements for the 1.9.1 release

**The recommended build saves 131.5 MB per download and 329.0 MB installed compared with 1.9.0.** It keeps 25 flavors, 14 device layouts, seven artwork settings, 11 languages, all animation styles, and every sound volume. The figures below describe the private build before the patch notes were added.

## Measurements

These are actual ZIP lengths and the sum of the extracted file lengths. MB is decimal. Filesystem allocation, saved variables and memory use are separate. Each experiment builds on the previous row.

| Package | Files | Download (MB) | Unpacked (MB) |
|---|---:|---:|---:|
| Published 1.9.0 artifact | 2,752 | 385.895 | 1,451.820 |
| Local build with the pending drag and press fixes | 2,705 | 385.830 | 1,451.630 |
| Exclude 154 obsolete or build-only files | 2,551 | 324.027 | 1,258.685 |
| Use stronger standard ZIP compression | 2,551 | 302.451 | 1,258.685 |
| Clear unused parts of 100 wrapper sheets | 2,551 | 260.949 | 1,258.685 |
| **Share 50 duplicates and repack the two half-keyboard trims** | **2,451** | **254.380** | **1,122.838** |

The 302.451 MB build is the conservative option. All retained files are byte-identical to the local package. The 260.949 MB build keeps the original Lua, dimensions and texture coordinates. The recommended build changes three Lua files in the private copy and repacks wrapper pixels without resampling. The pending drag changes alone account for about 65 kB of the download reduction from the public version.

## What saves space

| Change | Smaller download (MB) | Less installed (MB) | Reason |
|---|---:|---:|---|
| Leave out 75 old wrapped keyboard sheets | 57.28 | 157.29 | The offline baking tools use them. The addon draws projected tablets and jackets. Bare break sheets and pressed keys are still required. |
| Leave out 79 other obsolete files | 4.52 | 35.66 | Six generic keyboard sheets, 25 old keypad end sheets, 18 open-start animation textures, the original milk lid and 29 old borders or controls. |
| Stronger ZIP compression | 21.58 | 0 | Standard DEFLATE streams generated with libdeflate level 12. Switching only to zlib level 9 saved 3.73 MB on this same file set. |
| Clear unused wrapper areas | 41.50 | 0 | The current keyboard cuffs come from the jacket. Only the lower-right quadrant of the old end sheets supplies visible trim. Two horizontal bands of the header sheet supply the printed header. Preserve eight extra pixels around sampled regions. |
| Reuse textures and pack half-keyboard hems | 6.57 | 135.85 | The two half keyboards use thin strips of the original end sheets. Their pixels fit in unused header rows. Fifty other files already have byte-identical equivalents. |

Keep all offline sources. The package can omit them even while the artwork pipeline needs them. When artwork changes, the build should check dimensions, unused alpha, guard pixels and duplicate hashes before reusing any layout or filename.

### What stayed separate

- The Mint Chocolate, Cookies and Cream and S'mores keypad bodies differ between wrapper states. The experiment retains both variants for each.
- The smallest trial was 254.139 MB downloaded and 1,070.408 MB unpacked. It could change a faint full-keyboard edge when filtering adjacent texels at fractional scales. The recommended build spends another 0.241 MB on the download to preserve the original full-keyboard sampling area.
- Fourteen more duplicates save only 0.131 MB compressed and 2.23 MB installed. These include shared details across different flavors. Keeping those paths independent avoids coupling future artwork for very little benefit.
- All original localized wordmarks, full-resolution English plates, animations, sounds and fonts remain. No texture was downscaled, color-quantized or converted through a lossy codec. No alternate install or media download is needed.

## Where the remaining space goes

| Recommended package | Download (MB) | Unpacked (MB) |
|---|---:|---:|
| Localized wrapper names, labels and stamps | 77.97 | 266.83 |
| English cover plates | 33.04 | 134.61 |
| Keyboard presses | 49.78 | 157.29 |
| Keyboard break animations | 46.12 | 157.29 |
| Keyboard headers and hems | 2.49 | 104.86 |
| Other BLP and TGA artwork | 42.56 | 296.90 |
| Fonts, audio, code, documentation and profiles | 2.42 | 5.06 |

### If skins became optional

The shared files plus Milk Chocolate total about **14.2 MB downloaded and 78.8 MB unpacked** by filename in the recommended package. A typical additional flavor accounts for **10.1 MB downloaded and 43.0 MB unpacked**. These are inventory estimates. No standalone starter addon was built. They include all languages and all devices for the retained flavor, with generic files charged to the starter.

Evaluate smaller runtime sheets before considering separate downloads. A language pack could move localized wrapper artwork while retaining the interface translations and all 25 flavors. Optional flavor collections would change which flavors are available. That would require missing-flavor handling for saved preferences, random selection, previews, mixed bars and theme integration. Existing installs would need a migration path. Keep the all-flavor build for players who want the full collection.

## Verification and limits

- Built from the current development ZIP and compared with the archived release. The published file contains 2,752 entries. The local control build regenerated byte for byte.
- Traced media paths in an extracted package, including settings, modifier layers, stances, title changes, snapping, peels, boxes and presses. Exercised 26,950 combinations per matrix run and 448,525 simulated key presses. Also queried all wrapper editions, all supported volume steps and the settings hover art.
- Every runtime media path observed in the recommended build resolved. The only two media-directory entries outside the asset checks were the retained font licenses. No language or seldom-used device was removed based only on test frequency.
- All 57 Lua suites passed on the trimmed and guarded builds with original expectations. The recommended build passed all 57 after three private test files were updated to recognize exact aliases verified against the baseline bytes and SHA-256. Both exported secure button template checks passed. The private package passed ZIP CRC verification. All six localization and artwork suites passed on the original sources.
- Compared the original and candidate texture data and draw coordinates for 225 header regions and 150 hems. Tested the half-keyboard edge calculation at 101 scales from 50% to 150%. Both the sampled pixels and the relevant neighboring texels were preserved. These checks exercise the offline renderer model.
- The remaining live check is a side-by-side WoW comparison at fractional scales, especially snapped keyboards, half-keyboard trims, the three distinct keypad bodies, and the transition from a closed wrapper to each finish. The audit did not change live settings.

Local input SHA-256 is cbb6acc92dd36676ee1b6ecd39b19d93fb6960e933842ca0015e72743b6b6613. The private candidate SHA-256 is 299937f43f7c3d58de25a369c2e4688498740c021448b42eda79aa379d655e63.

## Smaller texture trials after 1.9.1

These were alternative estimates before the 1.9.2 trial. **1.9.1 ships the lossless artwork.** The trials used a private copy of the 2,451-file package. Each estimate replaces only the measured entries, with the same ZIP compression and the remaining files unchanged. No language or flavor pack is required.

| Trial | Download (MB) | Unpacked (MB) |
|---|---:|---:|
| 1.9.1 | 254.4 | 1,122.8 |
| Limit keyboard press and break colors to 7 bits per channel, retaining exact alpha | 221.9 | 1,122.8 |
| Limit the same colors to 6 bits per channel, retaining exact alpha | 198.5 | 1,122.8 |
| Encode the same 222 textures at full resolution in BLP2 BC3 | 175.0 | 887.2 |
| Keyboard BC3 plus the 50 header and trim textures in BC3 | 173.3 | 808.6 |
| Keyboard BC3 plus compact English wrappers, retaining original trim | 151.0 | 778.8 |
| Keyboard BC3, compressed trim and compact English wrappers | 149.3 | 700.2 |

The strongest first trial is full-resolution keyboard BC3. The existing production encoder reduced 147 pressed keyboard sheets and 75 break animation sheets from 95.90 MB to 16.48 MB compressed. Check fine edges, pressed keys and moving break pieces at large scales, especially in high contrast flavors. Use explicit BLP paths and test upgrades on clients with old TGA files present before adopting the format.

The trim trial extended colors into transparent margins before encoding. Its benefit is mostly installed space. Examine the thin foil lines and torn edges before changing those sheets. The English trial used the nine existing regional print rectangles on one 1024-square sheet per flavor. Finer lettering softened visibly in the browser comparison. A final bake would start from original artwork. Those measurements were made offline before the in-game trial.

## 1.9.2 implementation

The full trial measured 148.7 MB downloaded and 700.2 MB installed. The game reads 297 files under Media/Compact in place of 497 former package entries. All 222 keyboard sheets and 50 trim sheets retain their pixel dimensions. Twenty-five 1024-square English print sheets hold 225 designs. The other ten languages retain the same original artwork. The release package excludes offline sources.

The eight larger English MOOQUAKE layouts use the original 3D campaign renders. Its thumb label and the other flavors use the illustrated SVG sources. Each layout is sampled with a four-pixel gutter. Tests compare every decoded print, keyboard sheet and trim against its corresponding pre-compression reference.
