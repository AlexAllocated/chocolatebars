"""Compare decoded release art with all the original keyboard and cover sheets."""
from io import BytesIO
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from brand_proofs import plate
from localized_wrappers import game_data
from runtime_art import MEDIA, art_manifest, runtime_bytes


def compare(image, reference, source, rgb_limit, alpha_limit):
    # Compare visible ink, ignoring color in transparent pixels. Bound alpha
    # separately to catch missing edges and detect obsolete cover designs.
    assert image.size == reference.size, source
    difference = ImageChops.difference(image.convert("RGBa"), reference.convert("RGBa"))
    rms = ImageStat.Stat(difference).rms
    assert max(rms[:3]) < rgb_limit and rms[3] < alpha_limit, (source, rms)


omitted, outputs = art_manifest()
flavors, cells = game_data("enUS")
assert {p for p in (MEDIA / "Compact").glob("*.blp")} == set(outputs)
assert len(cells) == 9
edited = set()
for path, sources in outputs.items():
    image = plate(path)
    assert all(source.name in omitted for source in sources), path
    if len(sources) == 1:
        with Image.open(BytesIO(runtime_bytes(sources[0]))) as reference:
            compare(image, reference, sources[0], 9, 4)
        continue

    flavor = path.stem.removesuffix("Cover")
    edited.add(flavor)
    assert image.size == (1024, 1024)
    assert {src.name for src in sources} == {flavor + "Cover" + key + ".blp" for key in cells}
    unused = image.getchannel("A")
    for key, box in cells.items():
        printed = image.crop(box)
        source = MEDIA / (flavor + "Cover" + key + ".blp")
        reference = plate(source).resize(printed.size, Image.Resampling.LANCZOS)
        compare(printed, reference, source, 15, 9)
        unused.paste(0, box)
    assert not unused.getbbox(), f"Print spilled into a filtering margin: {path}"

assert edited == set(flavors)
print(f"Verified {len(outputs)} compact textures including {len(edited)*len(cells)} English print regions.")
