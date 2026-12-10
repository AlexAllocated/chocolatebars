"""Bake upright ingredient stamps from the vector printing plates and each wrapper’s shared ink."""
from io import BytesIO
from pathlib import Path
import subprocess
from xml.etree import ElementTree as ET

from PIL import Image

from bar_edges import MEDIA, ROOT

SVG = "http://www.w3.org/2000/svg"
SOURCE = Path(__file__).parent / "art" / "wrapper-stamps.svg"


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
