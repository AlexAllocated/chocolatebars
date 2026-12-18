"""Bake runtime BLPs for the keyboard, wrapper trim and English printing plates."""
from io import BytesIO
from pathlib import Path
import tempfile
from PIL import Image, ImageFilter

from confectionery.cast import blp, cache
from cover_prints import generate
from localized_wrappers import game_data
from runtime_art import MEDIA, HEADER, FULL, art_manifest, runtime_bytes


def protect_edges(image):
    # Extend nearby color under low-alpha foil without changing its silhouette.
    alpha = image.getchannel("A")
    gutter = image.convert("RGBa").filter(ImageFilter.BoxBlur(3)).convert("RGBA")
    image.paste(gutter, mask=alpha.point(lambda a: 255 if a < 96 else 0))
    image.putalpha(alpha)


def bake():
    _, inputs = art_manifest()
    dest = MEDIA / "Compact"
    dest.mkdir(exist_ok=True)
    # All languages use the same nine rectangles. Draw the original English
    # illustrations before block compression to avoid compressing them twice.
    flavors, cells = game_data("enUS")
    plates = {f: Image.new("RGBA", (1024, 1024)) for f in flavors}
    slots = {}
    for flavor in flavors:
        for edition, box in cells.items():
            slots[flavor + "Cover" + edition + ".blp"] = (flavor, box)

    def place(path, image):
        flavor, box = slots.pop(path.name)
        # press.py replaces eight original Milk illustrations with the 3D
        # MOOQUAKE campaign. Its narrow thumb label still uses the SVG.
        if flavor == "Chocolate" and path.stem != "ChocolateCoverThumb":
            original = cache / (path.stem + ".png")
            if not original.is_file():
                raise FileNotFoundError(f"Run node scripts/confectionery/print.cjs to build {original}")
            with Image.open(original) as render:
                image = render.convert("RGBA")
        x, y, right, bottom = box
        plates[flavor].paste(image.resize((right - x, bottom - y), Image.Resampling.LANCZOS), (x, y))

    generate(flavors, MEDIA, place)
    if slots:
        raise ValueError(f"Missing English prints: {sorted(slots)}")
    with tempfile.TemporaryDirectory(dir=dest) as staging:
        for output, sources in inputs.items():
            if len(sources) > 1:
                image = plates[output.stem.removesuffix("Cover")]
            else:
                source = sources[0]
                image = Image.open(BytesIO(runtime_bytes(source))).convert("RGBA")
                if source.name.endswith((HEADER, FULL)):
                    protect_edges(image)
            blp(Path(staging) / output.name, image)
        for output in inputs:
            (Path(staging) / output.name).replace(output)
    print(f"Built {len(inputs)} compact textures including {len(plates)} English wrapper sheets.")


if __name__ == "__main__":
    bake()
