"""Build and verify the installable zip from the runtime TOC."""
import argparse
import release_film
from portfolio_media import portfolio_files
from pathlib import Path
from zipfile import ZipFile

from release_zip import write_zip
from runtime_art import art_manifest

root = Path(__file__).resolve().parents[1]
toc = root / "chocolatebars.toc"
lines = toc.read_text().splitlines()
version = next(line.split(": ", 1)[1] for line in lines if line.startswith("## Version: "))
# The sampler BLPs include their playable keys and thumb cup. Keep the intermediate
# Blender keypad renders out of the installable ZIP.
def runtime_tga(path):
    # Only peppermint needs the separate stripe phases of the old stocks.
    # Other wraps take their paper and molded side cuffs from one jacket.
    if "PeelStock" in path.stem and not path.stem.startswith("PeppermintBark"):
        return False
    if path.stem.startswith("Unwrap") and path.stem.endswith("Mask"):
        return False
    return "Tartarus" not in path.stem and not path.stem.endswith(("PadKey", "PadKeyDown", "Roller", "RollerDown"))

files = [toc, *(root / line for line in lines if line and not line.startswith("#")),
         *sorted(p for p in (root / "Media").glob("*.tga") if runtime_tga(p)), *sorted(p for p in (root / "Media").glob("*.blp") if not p.stem.startswith("PeelMask")), *sorted((root / "Media").glob("*.ogg")), root / "README.md", root / "LICENSE",
         *sorted((root / "Media/Brands").glob("*/*.blp")),
         *sorted((root / "Media/Fonts").glob("*.ttf")), *sorted((root / "Media/Fonts").glob("*-LICENSE.txt")),
         root / "profiles/ChocolateBars-Tartarus-V2.synapse4", root / "profiles/ChocolateBars-Tartarus-Pro.synapse4",
         root / "profiles/ChocolateBars-Tartarus-V2-Pro.synapse4", root / "profiles/README.md",
         root / "Libs/libchev/VideoChrome.blp", root / "Libs/libchev/LICENSE", root / "Libs/libchev/manifest.json",
         root / "docs" / "TESTING.md", root / "docs" / "KEYBINDINGS.md"]
files.extend(root / name for name in release_film.media_names(lambda name: (root / name).read_bytes()))
# The evergreen More Addons film is independent of the current patch notes.
files.extend(root / name for name in portfolio_files(lambda name: (root / name).read_bytes()))
showcase = root / "Media/QuestTogether"
files.append(showcase / "Master.ogg")
files.extend(showcase / f"Join{i}.ogg" for i in range(1, 91))
files.extend(showcase / f"Scene{i}.blp" for i in range(1, 7))
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--output-dir", type=Path, default=root / "dist")
dest = parser.parse_args().output_dir / f"ChocolateBars-{version}.zip"
dest.parent.mkdir(exist_ok=True, parents=True)
omitted, compact = art_manifest()
# The legacy flat renders are still source material for the art tools.
# Standalone caps, slot masks and highlights now ship from the isolated casts.
omitted.update(p.name for p in files if p.parent == root / "Media" and p.stem.endswith((
    "Keycap", "KeycapDown", "KeyRims", "SlotMask", "SlotMaskDown", "SamplerWafer",
    "SamplerWaferDown", "SamplerDown", "SamplerV2ProDown")))
files.extend(sorted(p for p in compact if not p.stem.endswith(("TypingKeysFullDown","TypingKeysLeftDown"))))
entries = [((Path(toc.stem) / path.relative_to(root)).as_posix(), path)
           for path in files if path.parent != root / "Media" or path.name not in omitted]
names = [name for name, path in entries]
if len(set(names)) != len(names):
    raise ValueError("Duplicate paths in release package")
temporary = dest.with_suffix(".zip.tmp")
write_zip(temporary, entries, Path.read_bytes)
with ZipFile(temporary) as archive:
    if archive.namelist() != names:
        raise ValueError("Release manifest mismatch")
    for name, path in entries:
        if archive.read(name) != path.read_bytes():
            raise ValueError(f"Release file differs on readback: {name}")
    installed = sum(entry.file_size for entry in archive.infolist())
temporary.replace(dest)
print(f"{dest} ({len(entries)} verified files, {dest.stat().st_size} bytes, {installed} unpacked)")
