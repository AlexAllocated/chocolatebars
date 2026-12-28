# Releasing ChocolateBars

ChocolateBars uses QuestTogether's local deployment worker. A detached user service validates a clone of the release tag, publishes an installable GitHub release, submits the same ZIP to CurseForge for Retail and Forever, then announces it in all eleven language channels on the ChocolateBars Discord server. The worker stores per-stage receipts and logs in `.local/deployments`.

1. Write the release in `release_notes/<next-version>.json` for all eleven locales. Put the English section bullets under `## Unreleased` in CHANGELOG.md, generate the in-game copy with `python3 scripts/localized_notes.py --write`, and commit the release candidate. Run `python3 scripts/deploy.py --bump patch --check` from the Ubuntu checkout.
2. Run `python3 scripts/deploy.py --bump patch` to prepare, tag and launch the release. For an already-prepared version and tag, run `python3 scripts/deploy.py --tag v1.0.0`. Set `--channel beta` or `--channel alpha` when preparing a prerelease.
3. Use `python3 scripts/deploy.py --status` to inspect the job and log. After a recoverable failure, use `--resume` to continue the same tag. If an upload has an uncertain outcome, check the project's Files tab before retrying. The CurseForge file ID confirms submission. Its moderation status is visible in Authors.

The launcher uses authenticated GitHub CLI, the CurseForge upload token already configured for QuestTogether (or `CURSEFORGE_API_TOKEN`), and the shared Bumblebee release bot. Supply `DISCORD_BOT_TOKEN` when the workstation's Honeycomb configuration is unavailable. Install Python 3.14 or newer, libdeflate0, Pillow, Lua 5.1 and systemd user services in the Ubuntu build environment. The archive checksum and CurseForge game version IDs are verified before announcement.

After changing the wrapper headers or keyboard ends, run `python3 scripts/runtime_art.py`. Rebuild the compact textures after changing keyboard artwork, trim or English prints with `python3 scripts/compact_art.py` in the [artwork build environment](../scripts/confectionery/README.md). This step reads the original MOOQUAKE renders produced by print.cjs. Commit the updated sources and the generated sheets in Media/Compact. The release checks compare all nine English print regions per flavor and the keyboard textures against their originals. Packaging reads back the entire ZIP with Python’s standard decoder.

Keep the illustrated project copy in CURSEFORGE_DESCRIPTION.md. The published gallery sources are in docs/gallery, outside the addon ZIP. The individual full-keyboard flavor frames are in docs/gallery/flavors so players can open any flavor at full resolution.

Render gallery examples from a fresh bar configuration using the default left wrapper on each device. Use Milk Chocolate on both left-hand bars in the snapped Base and Shift example. For the flavor GIF, change only the flavor of the full keyboard.
