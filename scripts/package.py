"""Build and verify the private installable zip from the runtime TOC."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
toc = root / "HandCaster.toc"
lines = toc.read_text().splitlines()
version = next(line.split(": ", 1)[1] for line in lines if line.startswith("## Version: "))
files = [toc, *(root / line for line in lines if line and not line.startswith("#")),
         root / "Media" / "Tartarus.tga", root / "Media" / "Palm.tga", root / "README.md",
         root / "docs" / "TESTING.md", root / "docs" / "KEYBINDINGS.md"]
dest = root / "dist" / f"HandCaster-{version}.zip"
dest.parent.mkdir(exist_ok=True)
with ZipFile(dest, "w", ZIP_DEFLATED) as archive:
    for path in files:
        archive.write(path, "HandCaster/" + path.relative_to(root).as_posix())
with ZipFile(dest) as archive:
    assert not archive.testzip()
    assert len(archive.namelist()) == len(files)
    for path in files:
        name = "HandCaster/" + path.relative_to(root).as_posix()
        assert archive.read(name) == path.read_bytes()
print(f"{dest} ({len(files)} verified files)")
