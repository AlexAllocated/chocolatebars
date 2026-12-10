"""Bake upright ingredient stamps from the vector printing plates and the actual wrapper stock."""
from io import BytesIO
from pathlib import Path
import subprocess
from xml.etree import ElementTree as ET

from PIL import Image

from bar_edges import MEDIA, NAMES, catalog

SVG = "http://www.w3.org/2000/svg"
SOURCE = Path(__file__).parent / "art" / "wrapper-stamps.svg"
DARK = (7, 4, 3)
IVORY = (255, 248, 229)


def luminance(rgb):
    channels = [value / 255 for value in rgb[:3]]
    linear = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in channels]
    return sum(v * weight for v, weight in zip(linear, (.2126, .7152, .0722)))


def print_color(flavor, layouts):
    # Include the patterned stocks and palm lighting when choosing the ink.
    tones = []
    for layout, texture in (("ansi", NAMES["ansi"]), ("left", NAMES["left"]),
                            ("right", NAMES["right"]), ("palm", "TartarusPalm")):
        if layout == "palm":
            w, h = 8.15, 8.92
            x, y, side = 3.04, 6.70, .90
        else:
            w, h = layouts[layout][:2]
            x, y, side = .62, h-.621, .72
        with Image.open(MEDIA / f"{flavor}{texture}.tga") as paper:
            bounds = tuple(round(coord * factor) for coord, factor in zip(
                (x-side/2, y-side/2, x+side/2, y+side/2), (paper.width/w, paper.height/h)*2))
            patch = paper.crop(bounds).resize((16,16)).load()
            tones.extend(luminance(patch[x,y]) for y in range(16) for x in range(16))
    tones.sort()
    dark_contrast = (tones[len(tones)//20] + .05) / (luminance(DARK) + .05)
    light_contrast = (luminance(IVORY) + .05) / (tones[-len(tones)//20] + .05)
    return DARK if dark_contrast >= light_contrast else IVORY


def bake():
    ET.register_namespace("", SVG)
    root = ET.parse(SOURCE).getroot()
    plates = {g.attrib["id"]: g for g in root.findall(f"{{{SVG}}}g")}
    flavors, layouts = catalog()
    if plates.keys() != flavors.keys():
        raise ValueError(f"Missing or unused flavor stamp: {plates.keys() ^ flavors.keys()}")
    for flavor, plate in plates.items():
        svg = ET.Element(root.tag, root.attrib)
        svg.append(plate)
        png = subprocess.check_output(["rsvg-convert", "-w", "256", "-h", "256"], input=ET.tostring(svg))
        mask = Image.open(BytesIO(png)).convert("RGBA").getchannel("A").resize((64,64), Image.Resampling.LANCZOS)
        stamp = Image.new("RGBA", mask.size, print_color(flavor, layouts))
        stamp.putalpha(mask)
        stamp.save(MEDIA / f"{flavor}WrapperStamp.tga")
    print(f"Baked {len(plates)} flavor stamps.")


if __name__ == "__main__":
    bake()
