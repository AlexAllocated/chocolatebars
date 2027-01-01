# Just a Couple Friends

Chev approved the script, the rough SVG drawings and the finished [52-second cut](https://youtu.be/m4S_6eKz-hg). The in-game player uses the same cut. See approval.json for the reviewed MP4 and game asset digests.

## Offline picture

Run `python3 scripts/deploy.py --film-preview` from the ChocolateBars root. The offline build uses Lua 5.1, Python with Pillow, librsvg, fontconfig and FFmpeg. It reads the ten spell icons from the previous QuestTogether commercial workspace. Set `CB_FILM_ICONS` to the local directory of original icon JPGs if that workspace moves. Never fetch icons during deployment.

The camera, spell effects, target frames, resource bars, cursor and input diagrams are simulated. The characters and scenery are editable paths in `ink/`. The Lua replay supplies the current keyboard layout, icon masks, panel geometry, visible text, rank marks and button feedback. The renderer composes those elements from the real artwork and reuses repeated regions to fit a single atlas. The English interface is part of the recording. The player selects subtitles and messages from `captions.json`.

For review, run `lua5.1 tests/release_film.lua .local/film-review/REVIEW_ID/ReleaseFilmData.lua`. Check the star, estimate, one-shot cast, pinned V, scroll direction and restored gold badge in the MP4 too.

## Sound

Previewing uses the offline stereo master. For a deliberate retake only, use `studio.py` with the approved cue name. Gary's three lines use one take, `garyAll`. The other performances use `intro suggest once pin keys wheel clear logo`. The session stays private. Recheck trims against the dialogue timeline before rebuilding the master with the studio environment's `python release_film/mix.py`. The original score uses FluidSynth and TimGM6mb. Never spend voice credits during deployment.
