"""Bake the borders and badges that identify combat states on a whole key."""
from io import BytesIO
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw, ImageFilter

MEDIA = Path(__file__).resolve().parents[1] / "Media"
INK = "#080808"  # Dark keyline under the neutral art that WoW tints per layer.


def mold_silhouette(faces, size):
    mask = Image.new("L", (size, size))
    draw = ImageDraw.Draw(mask)
    for face in faces:
        draw.polygon([(round(x*(size-1)), round(y*(size-1))) for x,y in face], fill=255)
    return mask


def slot_mask(faces):
    # Whole-key coordinates retain the cap's bevel and exclude the surrounding deck.
    alpha = mold_silhouette(faces, 384).resize((128, 128), Image.Resampling.LANCZOS)
    image = Image.new("RGBA", alpha.size, "white")
    image.putalpha(alpha.point(lambda a: 0 if a < 4 else a))
    return image


def rim_atlas(poses):
    # Two rows (released and held), with five cells per row in
    # use. All cues use the same measured silhouette in key coordinates.
    cell = 64
    size = cell * 3
    atlas = Image.new("RGBA", (8 * cell, 2 * cell))
    for row, faces in enumerate(poses):
        mask = mold_silhouette(faces, size)
        # Pad the cell before measuring distance so a flat side touching a
        # cell boundary gets precisely the same stroke as a diagonal bevel.
        stride = size + 2
        distance = [0] * (stride * stride)
        inside = mask.load()
        for y in range(size):
            for x in range(size):
                if inside[x,y]:
                    distance[(y+1)*stride+x+1] = size*2
        diagonal = 2 ** .5
        for step in (1,-1):
            scan = range(1,size+1) if step==1 else range(size,0,-1)
            for y in scan:
                for x in scan:
                    i = y*stride+x
                    j = i-step*stride
                    distance[i] = min(distance[i], distance[i-step]+1, distance[j]+1,
                                      distance[j-step]+diagonal, distance[j+step]+diagonal)
        left,top,right,bottom = mask.getbbox()
        tiles = [Image.new("RGBA",(size,size)) for _ in range(5)]
        pens = [ImageDraw.Draw(tile) for tile in tiles]
        for y in range(top,bottom):
            ny = 2*(y-top)/(bottom-top)-1
            for x in range(left,right):
                # Widths are specified in the original 128-unit indicator design.
                depth = distance[(y+1)*stride+x+1]*128/size
                if not 1 < depth <= 22:
                    continue
                nx = 2*(x-left)/(right-left)-1
                pens[0].point((x,y), fill="white" if 3 < depth <= 11 else INK)
                if depth <= 12:
                    pens[4].point((x,y), fill="white" if 3 < depth <= 8 else INK)
                # Partial strokes follow the local curve. They occupy the inner
                # side of the bright queue ring when multiple states coincide.
                if 10 < depth <= 20:
                    if abs(abs(nx)-abs(ny)) < .34:
                        pens[1].point((x,y), fill="white" if 12 < depth <= 17 else INK)
                    if abs(ny) < .30 and abs(nx) > .5:
                        pens[2].point((x,y), fill="white" if 12 < depth <= 17 else INK)
                    if ny > .40 and abs(nx) < .37:
                        pens[3].point((x,y), fill="white" if 12 < depth <= 17 else INK)
        for i, tile in enumerate(tiles):
            tile = tile.resize((cell,cell),Image.Resampling.LANCZOS)
            # Discard the faint ringing from downsampling around transparent art.
            tile.putalpha(tile.getchannel("A").point(lambda a: 0 if a < 4 else a))
            atlas.paste(tile,(i*cell,row*cell))
    return atlas


def marks():
    # Render above delivery size to keep fractional coverage around the rings
    # and inside the glyphs. All eight cells keep their original runtime UVs.
    source = Path(__file__).parent / "art" / "combat-marks.svg"
    png = subprocess.check_output(["rsvg-convert", "-z", "4", str(source)])
    with Image.open(BytesIO(png)) as image:
        # The HUD samples each 32px cell at about 12px. Prefilter the tiny
        # strokes in premultiplied alpha so tint cannot leave a dark fringe.
        ink = image.convert("RGBa").filter(ImageFilter.GaussianBlur(2))
        return ink.resize((256,32), Image.Resampling.LANCZOS).convert("RGBA")


def bar_glow():
    # One soft quadrant. The perimeter renderer samples its axes for straight
    # edges and mirrors the quadrant at outward-facing corners.
    size = 32
    tile = Image.new("RGBA", (size, size), "white")
    for y in range(size):
        for x in range(size):
            radius = (max(x-1, 0)**2 + max(y-1, 0)**2)**.5 / (size-2)
            alpha = max(0, 1-radius)**2 * (1 + radius*.5)
            tile.putpixel((x, y), (255, 255, 255, round(255*alpha)))
    return tile


def bake(outlines):
    bar_glow().save(MEDIA / "BarGlow.tga")
    for flavor, poses in outlines.items():
        rim_atlas(poses).save(MEDIA / (flavor + "KeyRims.tga"))
        for pose, faces in zip(("", "Down"), poses):
            slot_mask(faces).save(MEDIA / (flavor + "SlotMask" + pose + ".tga"))
    marks().save(MEDIA / "CombatMarks.tga")
