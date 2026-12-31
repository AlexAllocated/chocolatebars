"""Run the same offline checks in the tagged deployment snapshot."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path


def validate(root, lua):
    from bump_version import render_notes
    from check_features import check
    check(root)
    subprocess.run([sys.executable,"scripts/test_features.py"],cwd=root,check=True)
    if (root/"ReleaseNotesData.lua").read_text() != render_notes((root/"CHANGELOG.md").read_text()):
        raise ValueError("In-game patch notes differ from CHANGELOG.md")
    manifest = json.loads((root/"Libs/libchev/manifest.json").read_text())
    for name, digest in manifest["files"].items():
        if hashlib.sha256((root/"Libs/libchev"/name).read_bytes()).hexdigest() != digest:
            raise ValueError("LibChev vendor checksum mismatch: " + name)
    for pattern in ("*.lua","Core/*.lua","Features/*/*.lua","Native/*.lua","UI/*/*.lua","Libs/libchev/*.lua","Locales/*.lua","tests/*.lua"):
        for path in sorted(root.glob(pattern)):
            subprocess.run(["luac5.1","-p",path],check=True)
    for path in sorted((root/"tests").glob("*.lua")):
        if path.name not in {"runtime.lua","template.lua"}:
            subprocess.run([lua,path],cwd=root,check=True)
    for test in ("tests/discord_film.py","tests/tip_review.py","tests/synapse_profiles.py","tests/locale_catalogs.py","tests/wrapper_brands.py","tests/key_art.py","tests/peel_art.py","tests/sampler_art.py","tests/confectionery_art.py","tests/compact_art.py"):
        subprocess.run([sys.executable,test],cwd=root,check=True)


if __name__ == "__main__":
    validate(Path(__file__).resolve().parents[1],"lua5.1")
