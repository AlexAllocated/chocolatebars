# ChocolateBars molds, printing and sound

The playable addon reads only the finished files in Media. This offline build needs Blender 4.5, Lua 5.1, Python with Pillow, NumPy and ispc_texcomp, FFmpeg, Node with playwright-core, and Chromium. Use an absolute executable path for BLENDER and CHROME. Set FONTS to a folder containing Fraunces.ttf, Barlow.ttf and Bricolage.ttf. Keep the existing wrapper source SVGs and slot masks when rebuilding.

Run from the repository root in bash.

```bash
set -euo pipefail
root=$PWD
export BLENDER=${BLENDER:-$(command -v blender)}
export STUDIO="$root/.local/milk-studio"
mkdir -p "$STUDIO/bakes"
lua5.1 scripts/confectionery/layout.lua > "$STUDIO/pieces.tsv"
cp scripts/confectionery/{studio.py,ribbon-colors.json} "$STUDIO/"
(
    cd "$STUDIO"
    for key in ansi-bare tartarus-bare tartarusV2Pro-bare; do
        "$BLENDER" -b --factory-startup --python-exit-code 1 -P "$root/scripts/confectionery/bars.py" -- "$key" milk 150 22
    done
    for prop in bottle chunks; do
        "$BLENDER" -b --factory-startup --python-exit-code 1 -P "$root/scripts/confectionery/bonbon.py" -- "$prop" milk 1024 24
    done
)
python3 scripts/confectionery/cast.py
node scripts/confectionery/print.cjs
python3 scripts/confectionery/press.py
python3 scripts/confectionery/tablets.py
python3 scripts/confectionery/bake_pieces.py
python3 scripts/confectionery/piece_masks.py
lua5.1 tests/artwork_parity.lua
PYTHONPATH=scripts python3 -c 'from art import bake_cast_faces; bake_cast_faces()'
PYTHONPATH=scripts python3 -c 'import indicator_art as a; a.bar_glow().save(a.MEDIA / "BarGlow.tga"); a.bar_glow_relief().save(a.MEDIA / "BarGlowRelief.tga")'
python3 scripts/focus_art.py
python3 scripts/confectionery/outer_keys.py
python3 tests/cast_faces.py
python3 tests/indicator_contours.py
python3 scripts/confectionery/foil.py
python3 scripts/confectionery/jackets.py
python3 scripts/runtime_art.py
python3 scripts/compact_art.py
python3 scripts/peel_paper.py
python3 scripts/confectionery/stationery.py
python3 scripts/unbox_sound.py
python3 scripts/bar_sounds.py
lua5.1 tests/bites.lua
lua5.1 tests/projected_wrapper.lua
lua5.1 tests/tablets.lua
lua5.1 tests/studio.lua
lua5.1 tests/startup_peel.lua
lua5.1 tests/inheritance.lua
lua5.1 tests/mapping_workspace.lua
lua5.1 tests/cartons.lua
lua5.1 tests/devices.lua
python3 tests/confectionery_art.py
python3 tests/peel_art.py
python3 tests/compact_art.py
```

The active bar uses stationary masks under the moving foil and glow. Rebuild them with `python3 scripts/focus_art.py` after changing the molds, camera projection, mouse castings or key positions. The script measures the projected walls of each key in Blender. The keyboard repeats a five-column mask across both halves of ANSI. A shared mold only needs one set of masks. Keep `sharedMolds` in Features/HUD/HUD.lua in sync with the aliases the script prints. Test the moving masks with `lua5.1 tests/inactive_cues.lua` and the shipped textures with `python3 tests/indicator_contours.py`.

The mouse build reads control centers and Neapolitan color bands from `Features/Devices/Devices.lua` through `mouse_layout.lua`. Both the tablet and mouse builds use the same key geometry in `caps.py` and material definitions in `recipes.py`. The mouse build caches PNGs in `.local/cast` and checks hashes of the plate data and rendering sources before reuse. A single artwork name after cast.py limits a material test to one flavor, for example `python3 scripts/confectionery/cast.py Chocolate`. Keep the render pitch at 150 for press.py. The first pass uses the existing cover dimensions as its packing targets.

The projection build saves each flavor’s five bare castings, three upper projections (`-wrapped`), two keypad extensions (`-stock`) and tasting piece in `.local/tablets/<flavor>/bakes/`. Refresh affected cached poses when the camera, geometry, or materials change. Rebuild the original paper assets before the final jacket pass. Each TabletCrown atlas stacks three 168-pixel rows for the keyboard, Tartarus and V2 Pro. The Jacket atlas holds three keyboard cuffs and two bitten ends on top, with printed stock, mouse rail tips, their matching offcuts and inside keypad joints below. SamplerThumbEnd holds the side extensions for both keypad molds. The mouse box uses a separate rail. Peppermint retains its snap-specific striped stock. For other keyboards, `keyboard_print` extends the fold past the visible edges of the peel mask. The closed fold lands at row 115 of 126. Keep that value aligned with `UI/Components/WrapperPeel.lua` when changing the paper masks. Snapped bars sample one sheet using the physical distance between their centers.

Peanut Butter Cups uses the `PeanutCups` molds. Its keyboard tray is rectangular in every pose. The HUD cuts stepped joints only where adjacent bars snap together. The isolated pressed casts keep the liner in place and reveal the filling, including on the two angled buttons. The original `PeanutButter` molds belong to Peanut Butter Chocolate. Keep these separate when rebuilding the two matching wrappers.

The V2 Pro stick uses two more renders per flavor. Refresh the cached `tartarusV2Pro-cardinals` and `tartarusV2Pro-diagonals` poses when changing the wedge or hub, then run `scripts/confectionery/tablets.py FLAVOR` with the recipe name. Raised neighbors and the hub cast shadows in both poses. The eight cells in `SamplerV2ProStickDown.blp` run clockwise from north. Each cell spans 1.25 key pitches and centers on the molded wedge at radius 0.871. Keep the face offsets in `Features/Devices/Layouts.lua` and crop size in `Features/HUD/HUD.lua` in sync with those dimensions. The hit targets have their own radius.

S'mores uses the same chocolate stamp in both poses. The pressed cast continues the filling into the visible lower edge of the angled tablet. Refresh the isolated raised and pressed casts when changing the squeeze. The isolated casts supply the alpha masks and combat rims, including the two angled cuts. Rebuild the tablet after the legacy sampler. Run `bake_action_faces()` when changing the stamp and `scripts/focus_art.py` when changing the silhouette. Chocolate Wafer keeps its own shadow textures.

The side prints include the chocolate under the torn paper. The HUD draws only the paper and foil above the layer indicators. Each distinct tear has its own full-frame mask so the client never samples an adjacent cut. The jacket build regenerates all six masks. Run `python3 scripts/cuff_masks.py` to rebuild only the masks from the shared tear curves.

The Ice Cream Sandwich illustration lives in `scripts/art/covers/IceCream.svg`. The sleeve stamp, compact wrappers and side vignettes use the `IceCream` groups in the shared SVGs. The jacket press prints `scripts/art/ice-cream-stock.svg` on the moving sheet and both stationary ends. Keep the lower stripe clear of the logo. The wafer material follows the lid's UVs with shallow dimples under the key labels. When changing the filling or wafer, refresh the pressed and loose tablet poses, mouse molds and isolated key casts. Check the vents and the filling with `python3 tests/key_art.py`.

S'mores, Cookies & Cream, Mint Chocolate, Peanut Butter Cups and Ice Cream Sandwich also use `-intact` and `-backing` renders in the tablet cache. These are flat because the break masks are registered to the controls. Run tablets.py after any legacy keyboard or sampler builds, then jackets.py. Refresh the corresponding tablet poses when changing cracker grain, scores, cookie distribution or lighting in recipes.py. Each flavor shares its base material between mouse and tablet. Check the Cookies & Cream front wall repeat in UI/Components/Confectionery.lua after a rebake so the join stays between chunks. In bars.py the S'mores slab depth is 0.27 units against a standard depth of 0.825. The top face extends toward the roll to keep the projected footprint and mask alignment fixed. The outline and glow in `Features/HUD/HUD.lua` meet at the front bend, one projected cracker thickness (0.27 × 0.385) above the visible foot. Keep the 1.5-unit spacing of the notches and scores in sync with the repeat in UI/Components/Confectionery.lua for long snapped groups.

Rebuild the carton sound independently with `python3 scripts/unbox_sound.py`. It produces the master and gain variants without touching the recorded tear or the snap.



### Key face measurements

After changing a key mold, run the two cast face commands above with BLENDER set to the absolute path of the Blender executable. They read the geometry without rendering a new tablet. The raised key measurements and reversed mouse stencils come from the inner bevel. Loose and pressed keys share the assembled key’s face measurements in `UI/Components/ActionFaces.lua`.

The HUD uses one `<flavor>Pieces.blp` sheet per flavor, with raised casts in the top half and pressed casts below. Run `python3 scripts/confectionery/bake_pieces.py FLAVOR` for changed recipes or omit the recipe to rebuild all 25. Then run `python3 scripts/confectionery/piece_masks.py` once for the entire set. It derives the shared masks and rims from the compressed sheets and writes the index in `UI/Components/PieceMasks.lua`. Each shared rim atlas keeps five feedback cells followed by three tintable border weights in both poses. Derive all eight cells from the same die so the borders match the flavor, including wide, angled and mirrored controls. The older flat renders remain available to the offline tools and are excluded from the release ZIP.

Run `lua5.1 tests/artwork_parity.lua` to exercise all layouts and `python3 tests/artwork_pieces.py` to check the shapes in Media. Pass a private addon ZIP to the latter command to check the packaged assets.

### Wider keyboards and Tartarus ends

Run `python3 scripts/confectionery/outer_keys.py` after rebuilding BreakBacking or TabletAnsi sheets. Pass a recipe name to rebuild a single flavor. Both keyboards reuse the ANSI tablet, the existing wrappers and the shared key poses. The lower-left quadrant of each 1024 × 512 BreakBacking holds the free and joined corners in two stacked 128 × 128 cells. The seven-column glow mask uses the rightmost 256 × 256 cell. The encoder replaces only those BC3 blocks. Keep the deck coordinates in `UI/Components/Confectionery.lua` and the mask in `Features/HUD/HUD.lua` aligned with the generator.

For each keypad, `tablets.py` also renders the finger section without the thumb keys or their groove. The `refillbare`, `refillwrapped` and `refillstock` poses share the full tablet camera. Run `jackets.py` after rebuilding the backings to pack the two 64 × 256 strips between the keyboard corners and glow mask. Each uses 24 columns for the exposed wall and shoulder, and 40 for the folded sleeve. Keep these cuts aligned with `refillEndColumn` in `UI/Components/Confectionery.lua` and `samplerCuffs` in `Features/HUD/HUD.lua`.

### Finishing bite

The standard keyboards share the stagger of the five-column mold. Refresh the cached `left-sides`, `left-nibbled`, `left-shoulder` and `left-corner` projections with `tablets.py`, then run `jackets.py`. Continue the stagger only where a spare cap fits inside the intact slab. The cutting die trims these decorative caps at the tooth marks before the live keys are added. Each keyboard group samples one outside end. The fourth cell on the top row of Jacket holds the lower left and bare upper right bites. Four 96 × 64 strips per side hold the intact ends starting at column 256 of TabletAnsi. The top 64 pixels of TabletLeft hold the intact shoulders and two strips of the upper right bite with its decorative row. The intact shoulders end at one quarter of the deck height. The bitten shoulder covers the first half in two strips. The wrapped left end shares its lower corner with the bare casting. Match these cuts to `keyboardEnd` and the three shared 32 × 64 masks per thickness to `grooveMasks`.

The exposed V2 Pro finger mold uses the `tartarusV2Pro-refillbite` pose. The two bands occupy 288 × 56 pixels in the unused top margin of TabletTartarusV2Pro. The extended keyboards share the `ansi-bite` corner in BreakBacking. The intact end from `ansi-extension` spans two 128 × 64 cells above the regular TabletAnsi image. The peel holds this pose until the loose edges clear. The corner silhouettes each have a thin version for S’mores. Only Chocolate and Smores generate these shared light masks. Leave PeanutCups intact.

Run `python3 scripts/bar_sounds.py` to rebuild the twenty gain steps for each of the break, snap and crunch cues. The mono master in `scripts/audio/chocolate-crunch.wav` is the level-matched audition of [Crunch by qubodup](https://freesound.org/people/qubodup/sounds/816237/) (CC0). Both edits use the same timing and 32 kHz Vorbis encoding. S’mores preserves the original tone. The other flavors use a low shelf at 450 Hz to add body while retaining the crack. Simultaneous bites share one sound, with the cracker taking priority if a S’mores corner is bitten.
