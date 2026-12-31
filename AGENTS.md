# ChocolateBars development

Run repository development, builds and tests in Ubuntu-26.04 via wsl.exe. The canonical checkout is /home/alx/code/chocolatebars. Codex chat storage belongs to Windows. The installed Windows addon directories link to this checkout.

Keep control IDs stable. The ANSI keyboard and its hand views share input and character action data. Build both mouse and keyboard action selection from the same eight-layer model. Only explicit player assignments can claim inputs. Preserve native WoW movement and release all ChocolateBars overrides when disabled. Never read the player's existing HUD or binding profile to generate configuration.

Protect action attributes, overrides and HUD geometry from insecure changes during combat. Keep staged settings separate from the active snapshot. Keep artwork in the same coordinate system as the controls and retain the original offline art source.

Run the Lua checks, syntax validation and private packaging script before delivery. Record live testing separately. Do not publish releases without explicit authorization.

Maintain the user’s ChocolateBars request checklist in docs/REQUESTS.md when a request, decision, or delivery status changes. Distinguish local implementation, live client verification, and public release.

## Release film review

For each major or minor series, create a new playful short about the actual changes. Follow `docs/RELEASING.md` and canonical LibChev's `docs/RELEASE_FILMS.md`. Before producing any new art, audio, animation or video, write the complete dialogue and scene directions in `release_film/script.md` and show Chev the draft. Run `python3 scripts/release_film.py draft`. Wait for explicit approval of that script, then run `python3 scripts/release_film.py approve-script <script-id>`. Repeat for script changes. Check the approved version with `python3 scripts/release_film.py check-script X.Y.0` before production. Render with `python3 scripts/deploy.py --film-preview`, share the exact MP4 and wait for Chev to approve that cut before running `--approve-film`. Publishing permission and film approval are separate. Retain one current runtime film, keep earlier notes and carry the film forward on patches. Keep the approved MP4 in the ignored review directory for the deployment worker. For each stable X.Y.0 release, verify the approved video in every localized Discord changelog channel before posting any written notes. Never include the MP4 in the game ZIP or repost it on patches.

## Player tips before publication

Before every release, including patches and prereleases, compare the actual changes since the previous release with `Features/Editor/Tips.lua`. Look for useful shortcuts, easily missed options and advice that has gone stale. Add or revise tips where useful, preserve existing IDs, localize all eleven languages and test the rotation. Skip filler. Follow `docs/RELEASING.md` to record the review with `--tip-review updated` or `--tip-review unchanged`. Explain the decision briefly in the release handoff.

## Building reactive features

- Start with `docs/FEATURES.md`. Use `python3 scripts/new_feature.py Name --depends Owner` for a new feature. Keep its entry in `Features/Name/Feature.lua` and declare direct dependencies there. Add only the state, selector, effect or view files it actually needs. Register them in the TOC.
- Each state item has one writer. Use a private store and expose commands and read-only projections. Publish a changed topic from its owner. Subscribe to direct inputs and repaint just the affected controls. Keep configuration changes atomic. Preserve the synchronous boundaries for native input, secure actions, privacy and cancellation.
- Use the embedded LibChev runtime for subscriptions and deferred work. Use a stable job key, the earliest relevant deadline and an explicit wake when work appears. Park when inactive. Bind external resources to the feature lifetime with `Own`. Never add an independent ticker, a blanket refresh pass or a client-build gate.
- Put new native access in `Native/` and capability-check it. Update `scripts/feature_policy.json` for new owned state. Document and test any necessary new driver exception with its precise start and stop conditions. Never increase a count simply to get a check to pass.
- Run `python3 scripts/check_features.py` and `python3 scripts/test_features.py` as part of local validation. Exercise the affected feature, cancellation, isolated instances, profile changes, and a repeated-event workload. Verify packaging and keep live results separate.
- Make shared runtime changes in canonical LibChev first, test them and vendor the same immutable commit into each consumer. Keep the namespace, store, clock and callback lifetimes local to each addon.
