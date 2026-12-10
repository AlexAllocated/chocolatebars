"""Build and verify the installable zip from the runtime TOC."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
toc = root / "chocolatebars.toc"
lines = toc.read_text().splitlines()
version = next(line.split(": ", 1)[1] for line in lines if line.startswith("## Version: "))
# The retail/Forever build includes keyboard artwork and shared UI textures.
def keyboard_art(path):
    return "Tartarus" not in path.stem and not path.stem.endswith(("PadKey", "PadKeyDown", "Roller", "RollerDown"))

files = [toc, *(root / line for line in lines if line and not line.startswith("#")),
         *sorted(p for p in (root / "Media").glob("*.tga") if keyboard_art(p)), *sorted((root / "Media").glob("*.ogg")), root / "README.md", root / "LICENSE",
         root / "docs" / "TESTING.md", root / "docs" / "KEYBINDINGS.md"]
dest = root / "dist" / f"ChocolateBars-{version}.zip"
dest.parent.mkdir(exist_ok=True)
with ZipFile(dest, "w", ZIP_DEFLATED) as archive:
    for path in files:
        archive.write(path, (Path(toc.stem) / path.relative_to(root)).as_posix())
with ZipFile(dest) as archive:
    assert not archive.testzip()
    assert len(archive.namelist()) == len(files)
    for path in files:
        name = (Path(toc.stem) / path.relative_to(root)).as_posix()
        assert archive.read(name) == path.read_bytes()
print(f"{dest} ({len(files)} verified files)")
