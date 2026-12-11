"""Separate the approved SVG inks for the full sheet and recompose the pocket edition.

data-ink on an SVG group identifies the wordmark, scene, caption or underlying
field. Full sheets retain the authored composition. Panoramas extend the scenery and
move the printed elements apart. Half keyboards stack the same plates upright.
Requires rsvg-convert and Pillow at bake time.
"""
from copy import deepcopy
from io import BytesIO
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SOURCE = Path(__file__).resolve().parent / "art" / "covers"
# The review artboards included margins for the title and stationary cuffs.
FULL_TRIM = (40, 56, 852, 352)
LANCZOS = Image.Resampling.LANCZOS


def raster(svg):
    png = subprocess.check_output(["rsvg-convert", "--zoom", "2"], input=ET.tostring(svg))
    with Image.open(BytesIO(png)) as image:
        return image.convert("RGBA")


# The wider edition allows the two halves of the original composition to
# breathe on joined keyboards. Only the landscape takes the extra stretch.
WIDE_WIDTH = 1224
TRIM_2X = tuple(value * 2 for value in FULL_TRIM)


def separation(root, inks):
    svg = deepcopy(root)
    for group in svg.iter():
        for node in list(group):
            role = node.get("data-ink")
            if role and role not in inks:
                group.remove(node)
    return raster(svg).crop(TRIM_2X)


def soften_field(field):
    # Fade *inside* the actual edge of the scenery. Blurring the colors here
    # would turn the art into a halo and leave the hard trim visible.
    alpha = field.getchannel("A")
    if not alpha.getbbox():
        return field
    small = alpha.resize((field.width // 4, field.height // 4), Image.Resampling.BOX)
    # Make one envelope for the scene so windows, stars and gaps in the ink
    # don't each acquire their own vignette. Retain their authored transparency.
    solid = small.point(lambda value: 255 if value > 40 else 0)
    # Pad the envelope so a field reaching the source trim fades just as
    # smoothly as artwork with a transparent margin.
    pad = 24
    matte = Image.new("L", (small.width + 2*pad, small.height + 2*pad))
    pen = ImageDraw.Draw(matte)
    for y in range(small.height):
        bounds = solid.crop((0, y, small.width, y+1)).getbbox()
        if bounds:
            pen.line((pad+bounds[0], pad+y, pad+bounds[2]-1, pad+y), fill=255)
    matte = matte.filter(ImageFilter.MinFilter(19)).filter(ImageFilter.GaussianBlur(8))
    matte = matte.crop((pad, pad, pad + small.width, pad + small.height)).resize(field.size, LANCZOS)
    matte = matte.point(lambda v: round(.90 * v))
    field.putalpha(ImageChops.multiply(alpha, matte))
    return field


def snug(image):
    bounds = image.getbbox()
    return image.crop(bounds) if bounds else None


def compact(plates):
    size = 640
    plate = Image.new("RGBA", (size, size))
    # Keep the transparent margins introduced by the vignette at the edges.
    field = plates["field"]
    plate.alpha_composite(field.resize(plate.size, LANCZOS))
    brand, scene, caption = (snug(plates[ink]) for ink in ("brand", "scene", "caption"))
    if brand is None or scene is None:
        raise ValueError("Missing wordmark or illustration")
    if caption is None:
        slots = [(brand, .05, .43, .86), (scene, .44, .95, .93)]
    else:
        slots = [(brand, .04, .31, .88), (scene, .32, .76, .94), (caption, .77, .96, .91)]
    for image, top, bottom, span in slots:
        scale = min(size * span / image.width, size * (bottom - top) / image.height)
        tile = image.resize((round(image.width * scale), round(image.height * scale)), LANCZOS)
        plate.alpha_composite(tile, ((size - tile.width) // 2, round((top + bottom) * size / 2 - tile.height / 2)))
    return plate.resize((512, 512), LANCZOS)


def panoramic(root, plates):
    field = plates["field"]
    width = WIDE_WIDTH * 2
    paper = field.resize((width, field.height), LANCZOS)
    # Translate related inks as a unit. The size of the characters, outlines
    # and letters remains proportional to the height of the paper.
    centers = {}
    for role in ("scene", "brand", "caption"):
        box = plates[role].getbbox()
        if box:
            centers[role] = (box[0] + box[2]) / 2
    if "caption" in centers and abs(centers["caption"] - centers["brand"]) < field.width * .18:
        centers["caption"] = centers["brand"]
    for role, center in centers.items():
        dx = round((width - field.width) * center / field.width)
        ink = plates[role]
        if role == "scene" and root.find(".//*[@data-bridge-to-field]") is not None:
            # One end attaches to the foreground mesa, the other to a mesa on
            # the expanding landscape. Stretch only the ropes between them.
            linked = deepcopy(root)
            for node in linked.iter():
                anchors = node.get("data-bridge-to-field")
                if anchors:
                    start, end = map(float, anchors.split())
                    relative_end = (end - FULL_TRIM[0]) * 2 / field.width
                    extra = ((width - field.width) * relative_end - dx) / 2
                    scale = 1 + extra / (end - start)
                    node.set("transform", f"translate({start} 0) scale({scale} 1) translate({-start} 0)")
            ink = separation(linked, {role})
        paper.alpha_composite(ink, (dx, 0))
    return paper


def generate(flavors, media, write_blp):
    files = {path.stem for path in SOURCE.glob("*.svg")}
    if files != set(flavors):
        raise ValueError(f"Cover sources differ from Palettes.lua: {files ^ set(flavors)}")
    for flavor in flavors:
        root = ET.parse(SOURCE / (flavor + ".svg")).getroot()
        plates = {ink: separation(root, {ink}) for ink in ("field", "scene", "brand", "caption")}
        plates["field"] = soften_field(plates["field"])
        full = plates["field"].copy()
        full.alpha_composite(separation(root, {"brand", "scene", "caption"}))
        write_blp(media / (flavor + "CoverFull.blp"), full.resize((1024, 512), LANCZOS))
        write_blp(media / (flavor + "CoverWide.blp"), panoramic(root, plates).resize((2048, 512), LANCZOS))
        write_blp(media / (flavor + "CoverHalf.blp"), compact(plates))
