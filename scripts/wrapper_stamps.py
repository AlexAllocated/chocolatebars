"""Print each flavor’s sleeve seal, layer label and control stock from its ingredient engraving."""
from io import BytesIO
from pathlib import Path
import subprocess
from xml.etree import ElementTree as ET

from PIL import Image, ImageDraw, ImageFilter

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


def print_field(paper, ink, minimum=4.65):
    # Adjust the paper beneath the print just enough for small lettering. Allow
    # for the slight variation in brightness across the metallic wrapper texture.
    ink_light = luminance(ink)+.05
    light_ink = ink_light>.5
    for step in range(100):
        factor = 1 + (-step if light_ink else step)/100
        stock = luminance(shade(paper,factor*(1.015 if light_ink else .985)))+.05
        if (ink_light/stock if light_ink else stock/ink_light) >= minimum:
            return factor
    raise ValueError("No legible paper tone for the chosen wrapper ink")


def wrapper_inks():
    # Bake the same palette ink that the runtime uses for the title, gear and padlock.
    lua = """local h={}; assert(loadfile('UI/Themes/Palettes.lua'))('chocolatebars',h)
        for _,p in ipairs(h.ui.themeOrder) do print(p.artwork,unpack(p.wrapperInk)) end"""
    catalog = subprocess.check_output(["lua5.1","-"],input=lua,text=True,cwd=ROOT)
    flavors = {}
    for row in catalog.splitlines():
        name, *channels = row.split()
        flavors[name] = tuple(round(255*float(c)) for c in channels)
    return flavors


def label_palettes():
    lua = """local h={}; assert(loadfile('UI/Themes/Palettes.lua'))('chocolatebars',h)
        for _,p in ipairs(h.ui.themeOrder) do
            io.write(p.artwork, " ", p.lettering)
            for _,role in ipairs({'wrapperColor','deep'}) do
                for _,v in ipairs(p[role]) do io.write(' ',math.floor(255*v+.5)) end
            end
            io.write('\\n')
        end"""
    rows = subprocess.check_output(["lua5.1", "-"], input=lua, text=True, cwd=ROOT)
    colors = {}
    for row in rows.splitlines():
        name, lettering, *values = row.split()
        channels = tuple(map(int, values))
        colors[name] = (lettering, (channels[:3], channels[3:6]))
    return colors


def mix(a, b, weight):
    return tuple(round(x*(1-weight) + y*weight) for x,y in zip(a[:3],b[:3]))


def wrapper_label(ink, palette):
    paper, deep = palette
    stock = mix(paper, deep, .72) if luminance(ink) > .5 else mix(paper, (255,246,222), .78)
    scale = 4
    atlas = Image.new("RGBA",(64*scale,32*scale))
    draw = ImageDraw.Draw(atlas)
    # Only the gear and lock get a solid circular ground. The small diamond
    # after the active layer is a separate printer's mark on transparent paper.
    draw.ellipse((scale,scale,31*scale,31*scale),fill=stock)
    draw.polygon([(x*scale,y*scale) for x,y in ((48,3),(59,16),(48,29),(37,16))],fill=ink)
    return atlas.resize((64,32),Image.Resampling.LANCZOS)


# Type, headline ink and second-pass shadow are chosen per fictional candy brand.
LETTER_INKS = {
    "gold": ("#ffd708", "#ee650b"),
    "lemon": ("#fff27a", "#fb7276"), "orchid": ("#f9d0ff", "#ac75df"),
    "ice": ("#f9fff3", "#5ed3dc"), "butter": ("#fff0ad", "#f69b3d"),
    "blush": ("#ffe8ed", "#fc6597"), "lime": ("#eaff99", "#53bd8d"),
}
TYPEFACES = {
    "bounce": ("DejaVu Sans", "normal", -5),
    "punch": ("DejaVu Sans", "oblique", -7),
    "crest": ("DejaVu Serif", "normal", 0),
    "swing": ("DejaVu Serif", "italic", 5),
}
PRINT_SCALE = 8


def raster(svg, width, height):
    png = subprocess.check_output(
        ["rsvg-convert", "-w", str(width), "-h", str(height)], input=ET.tostring(svg))
    return Image.open(BytesIO(png)).convert("RGBA")


def candy_logo(root, plate, sleeve_ink, lettering):
    scale = PRINT_SCALE
    size = 64 * scale
    svg = ET.Element(root.tag, root.attrib)
    svg.append(plate)
    mascot = raster(svg, size, size)

    # Fit the short headline independently of the drawing. Outlining the
    # lettering before rotation keeps counters open and curves smooth.
    family, style, angle = TYPEFACES[lettering]
    text_svg = ET.Element(root.tag, {"viewBox": "0 0 400 84"})
    headline = ET.SubElement(text_svg, f"{{{SVG}}}text", {
        "x": "4", "y": "72", "font-family": family, "font-size": "72",
        "font-weight": "bold", "font-style": style, "fill": "white",
    })
    headline.text = plate.attrib["data-name"]
    glyph = raster(text_svg, 800, 168).getchannel("A")
    glyph = glyph.crop(glyph.getbbox()).resize((52*scale, 15*scale), Image.Resampling.LANCZOS)
    word = Image.new("L", (size, 26*scale))
    word.paste(glyph, (6*scale, 4*scale))
    contour = word.filter(ImageFilter.MaxFilter(3*scale+1))
    face, shadow = LETTER_INKS[plate.attrib["data-letter"]]
    type_plate = Image.new("RGBA", word.size)
    for color, mask, offset in ((plate.attrib["stroke"], contour, (scale,2*scale)),
                                (shadow, word, (scale,2*scale)),
                                (plate.attrib["stroke"], contour, (0,0)), (face, word, (0,0))):
        ink = Image.new("RGBA", word.size, color)
        ink.putalpha(mask)
        type_plate.alpha_composite(ink, offset)
    type_plate = type_plate.rotate(-angle, Image.Resampling.BICUBIC, expand=True)
    word_center = int(plate.get("data-word-y", "47")) * scale
    mascot.alpha_composite(type_plate, ((size-type_plate.width)//2, word_center-type_plate.height//2))

    # A narrow cream trapping line keeps the silhouette readable over dark foil
    # and peppermint stripes. Transparent space between the artwork and type remains open.
    sheet = Image.new("RGBA", (size+8*scale, size+8*scale))
    sheet.alpha_composite(mascot, (4*scale,4*scale))
    mascot = sheet
    shape = mascot.getchannel("A")
    trap = Image.new("RGBA", mascot.size, "#fff2cb")
    # A dark sleeve needs a wider light outside edge. Pale sleeves need more
    # of the dark inside edge, particularly beneath the headline.
    dark_sleeve = luminance(sleeve_ink) > .5
    trap_width = 6 if dark_sleeve else 4
    line_width = 2 if dark_sleeve else 2.5
    trap.putalpha(shape.filter(ImageFilter.MaxFilter(trap_width*scale+1)))
    keyline = Image.new("RGBA", mascot.size, "#362235")
    keyline.putalpha(shape.filter(ImageFilter.MaxFilter(round(line_width*scale)+1)))
    trap.alpha_composite(keyline)
    trap.alpha_composite(mascot)
    # Keep even the tip of a wing, crown or sparkle inside the texture.
    trim = trap.crop(trap.getbbox())
    trim.thumbnail((size-4*scale, size-4*scale), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size))
    canvas.alpha_composite(trim, ((size-trim.width)//2, (size-trim.height)//2))
    return canvas.resize((128,128), Image.Resampling.LANCZOS)


def bake():
    ET.register_namespace("", SVG)
    root = ET.parse(SOURCE).getroot()
    plates = {g.attrib["id"]: g for g in root.findall(f"{{{SVG}}}g")}
    flavors = wrapper_inks()
    palettes = label_palettes()
    if plates.keys() != flavors.keys():
        raise ValueError(f"Missing or unused flavor stamp: {plates.keys() ^ flavors.keys()}")
    for flavor, plate in plates.items():
        lettering, colors = palettes[flavor]
        label = wrapper_label(flavors[flavor], colors)
        label.save(MEDIA / f"{flavor}WrapperLabel.tga")
        candy_logo(root, plate, flavors[flavor], lettering).save(MEDIA / f"{flavor}WrapperStamp.tga")
    print(f"Baked wrapper lettering and illustrated candy logos for {len(plates)} flavors.")


if __name__ == "__main__":
    bake()
