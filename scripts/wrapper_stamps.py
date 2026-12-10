"""Bake upright ingredient stamps from the vector printing plates and each wrapper’s shared ink."""
from io import BytesIO
from pathlib import Path
import subprocess
from xml.etree import ElementTree as ET

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Media"

SVG = "http://www.w3.org/2000/svg"
SOURCE = Path(__file__).parent / "art" / "wrapper-stamps.svg"


def shade(color, factor):
    return tuple(max(0, min(255, round(c*factor))) for c in color[:3]) + (255,)


def luminance(color):
    srgb = [c/255 for c in color[:3]]
    linear = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in srgb]
    return sum(v*w for v,w in zip(linear,(.2126,.7152,.0722)))


def print_field(paper, ink):
    # Adjust the paper beneath the print just enough for small lettering. Allow
    # for the slight variation in brightness across the metallic wrapper texture.
    ink_light = luminance(ink)+.05
    light_ink = ink_light>.5
    for step in range(100):
        factor = 1 + (-step if light_ink else step)/100
        stock = luminance(shade(paper,factor*(1.015 if light_ink else .985)))+.05
        if (ink_light/stock if light_ink else stock/ink_light) >= 4.65:
            return factor
    raise ValueError("No legible paper tone for the chosen wrapper ink")


def wrapper_inks():
    # Bake the same palette ink that the runtime uses for the title, gear and padlock.
    lua = """local h={}; assert(loadfile('Palettes.lua'))('chocolatebars',h)
        for _,p in ipairs(h.ui.themeOrder) do print(p.artwork,unpack(p.wrapperInk)) end"""
    catalog = subprocess.check_output(["lua5.1","-"],input=lua,text=True,cwd=ROOT)
    flavors = {}
    for row in catalog.splitlines():
        name, *channels = row.split()
        flavors[name] = tuple(round(255*float(c)) for c in channels)
    return flavors


def bake():
    ET.register_namespace("", SVG)
    root = ET.parse(SOURCE).getroot()
    plates = {g.attrib["id"]: g for g in root.findall(f"{{{SVG}}}g")}
    flavors = wrapper_inks()
    if plates.keys() != flavors.keys():
        raise ValueError(f"Missing or unused flavor stamp: {plates.keys() ^ flavors.keys()}")
    for flavor, plate in plates.items():
        svg = ET.Element(root.tag, root.attrib)
        svg.append(plate)
        png = subprocess.check_output(["rsvg-convert", "-w", "256", "-h", "256"], input=ET.tostring(svg))
        mask = Image.open(BytesIO(png)).convert("RGBA").getchannel("A").resize((64,64), Image.Resampling.LANCZOS)
        stamp = Image.new("RGBA", mask.size, flavors[flavor])
        stamp.putalpha(mask)
        stamp.save(MEDIA / f"{flavor}WrapperStamp.tga")
    print(f"Baked {len(plates)} flavor stamps.")


if __name__ == "__main__":
    bake()
