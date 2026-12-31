"""Bake the borders and badges that identify combat states on a whole key."""
from io import BytesIO
from math import cos, exp, sin, tau
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw, ImageFilter, ImageFont

MEDIA = Path(__file__).resolve().parents[1] / "Media"
INK = "#080808"  # Dark keyline under the neutral art that WoW tints per layer.


def mold_silhouette(faces, size):
    if isinstance(faces, Image.Image):
        return faces.resize((size, size), Image.Resampling.LANCZOS).point(lambda a: 255 if a >= 128 else 0)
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


def rim_atlas(poses, *, slot_borders=False):
    # Released and held. The first five cells are the existing feedback art.
    # The shared dies use the last three for tintable, inward-only strokes.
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
        tiles = [Image.new("RGBA",(size,size)) for _ in range(8 if slot_borders else 5)]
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
                if slot_borders and 2 < depth <= 13:
                    pens[7].point((x,y), fill="white")
                    if depth <= 9:
                        pens[6].point((x,y), fill="white")
                    if depth <= 5.5:
                        pens[5].point((x,y), fill="white")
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
            alpha = tile.getchannel("A").point(lambda a: 0 if a < 4 else a)
            if i >= 5:
                # A constant white field keeps filtered edges tintable even
                # across transparent pixels and compresses well in the ZIP.
                tile = Image.new("RGBA", tile.size, "white")
            tile.putalpha(alpha)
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


def _row_bend(x, y, step):
    """Signed distance to two tangent quarter circles between staggered rows."""
    from math import hypot

    if x > step / 2:
        return -_row_bend(step - x, -y, step)
    radius = min(.195, step / 2)
    a, b = radius - x, y + radius
    c, d = x - (step - radius), radius - y
    # Closest of the two verticals, the short bridge and either arc.
    distance = min(hypot(x, max(0, b)), hypot(step - x, max(0, -d)),
                   hypot(max(0, a), y))
    outside = x < 0 or y >= 0
    if a >= 0 and b >= 0:
        arc = hypot(a, b) - radius
        distance = min(distance, abs(arc))
        outside = outside or arc > 0
    if c >= 0 and d >= 0:
        distance = min(distance, abs(hypot(c, d) - radius))
    return distance if outside else -distance


def bar_glow():
    """A static foil core and a soft, symmetric glow on the same contour."""
    from math import hypot

    def ramp(distance):
        t = min(1, max(0, distance))
        return (1 - t)**2 * (1 + t / 2)

    def cover(distance):
        # Soft coverage at the edge, in the HUD's 36-unit key pitch.
        return min(1, max(0, .5 + distance / .65))

    atlas = Image.new("RGBA", (512, 512), "white")
    alpha = Image.new("L", atlas.size)
    # Round and square corners, then the 1/4 and 1/2 key turns. The last
    # scanline and column of a corner extend into straight runs in Features/HUD/HUD.lua.
    for column, step in enumerate((0, 0, .25, .5)):
        for j in range(128):
            for i in range(128):
                u = min(1, max(0, (i-1)/125))
                v = min(1, max(0, (j-1)/125))
                x = u * (step + .64 if step else .72) - .32
                if step:
                    distance = _row_bend(x, (v - .5) * .8, step)
                elif column == 1:
                    # A square join carries the vertical light down to the
                    # reflection on the front wall without turning inward.
                    y = v * .72 - .32
                    distance = -min(x, y)
                else:
                    y = v * .72 - .32
                    r = .19
                    dx, dy = max(0, r - x), max(0, r - y)
                    distance = hypot(dx, dy) - r + min(0, r - min(x, y))
                d = abs(distance)
                # The constant core is twice the old foil width. Light falls
                # away equally on both sides, through the same cast shadows.
                foil = cover(1.70 - 36*d)
                # Only the light spilling outside the square join diffuses
                # radially. Keep the foil itself square through both edges.
                if column == 1 and x < 0 and y < 0:
                    d = hypot(x, y)
                glow = ramp((d - .02) / .30)
                alpha.putpixel((column*128+i, j), round(255*foil))
                alpha.putpixel((column*128+i, 128+j), round(255*glow))
                # Continue the inner falloff into a pool of light on the
                # casting. The raised key profiles occlude this whole layer.
                pool = glow if distance >= 0 else .62 + .38*glow
                alpha.putpixel((column*128+i, 256+j), round(255*pool))
    atlas.putalpha(alpha)
    return atlas


def bar_glow_relief():
    """Foil light bent around the visible faces of the molds in bars.py."""
    atlas = Image.new("RGBA", (128, 128), "white")
    alpha = Image.new("L", atlas.size)
    def shine(d, width):
        return exp(-(d / width)**2)
    def put(x, y, a):
        alpha.putpixel((x, y), round(255 * min(1, max(0, a))))

    # The first three strips run from .60 key pitches above the foot to
    # .175 below it. Only the center stretches. The two ends turn down
    # the wall at the same camera angle as the chocolate, cracker or card.
    for row, depth in enumerate((.825, .27, .095)):
        for y in range(32):
            dy = y / 40 - .60
            z = min(depth, max(0, -dy / .385))
            shift = (depth-z) * .206
            lip = dy + depth * .385
            light = .28 * shine(lip, .19) + .51 * shine(lip, .035)
            light += .36 * shine(dy + .025, .040) + .12 * shine(dy, .11)
            if lip > 0:
                light += .24 * z / depth
            for x in range(128):
                d = abs((x-63.5)/64 - shift) - .5
                # Reflected light pools at the two edges of the active slice.
                edge = (.37 * shine(d, .052) + .23 * shine(d, .14)) * min(1, max(0, -dy * 7))
                put(x, row*32+y, (light * shine(max(0, d), .11) + edge)
                    * shine(max(0, dy), .075))

        # The exposed right edge is stepped. Pin one glint to each riser,
        # feathering its top and bottom so it can meet a shorter next row.
        for y in range(32):
            for x in range(32):
                dx = x / 64 - .16
                dz = max(0, dx / .206)
                top = min(depth, dz) * .385
                light = .30 * shine(dx, .043) + .27 * shine(dx, .12)
                light += .18 * shine(dx - depth * .206, .062)
                put(row*32+x, 96+y, light * shine(max(0, top-y/31), .078)
                    * min(1, (31-y)/5))
    atlas.putalpha(alpha)
    return atlas


def rank_marks():
    """White foil on a dark center. The key's own palette supplies the tint."""
    size = 256
    atlas = Image.new("RGBA", (512, 512))
    # Keep the digits in the same texture as the outline. Both then stay
    # centered when WoW rounds a scaled key to a physical pixel.
    fonts = [ImageFont.truetype(str(MEDIA / "Fonts" / "DejaVuSans-Bold.ttf"), n) for n in (121, 87)]
    for cell in range(64):
        high = cell >= 32
        points = cell % 32 + 1
        disk = Image.new("RGBA", (size, size))
        draw = ImageDraw.Draw(disk)

        def circle(radius, color):
            draw.ellipse((128-radius, 128-radius, 127+radius, 127+radius), fill=color)

        def rays(length, base, color):
            half = min(.46, 2.8 / points)

            def point(angle, radius):
                return (128 + radius * sin(angle), 128 - radius * cos(angle))

            for i in range(points):
                angle = tau * i / points
                draw.polygon([point(angle-half, base), point(angle, length),
                              point(angle+half, base)], fill=color)

        rays(126, 92, INK)
        circle(94, INK)
        rays(115, 81, "white")
        circle(84, "white")
        if not high:
            circle(68, INK)
        font = fonts[points >= 10]
        digit = str(points)
        left, top, right, bottom = draw.textbbox((0, 0), digit, font=font)
        draw.text((128-(left+right)//2, 128-(top+bottom)//2), digit, font=font,
                  fill=INK if high else "white")
        atlas.paste(disk.resize((64, 64), Image.Resampling.LANCZOS), (64*(cell%8), 64*(cell//8)))
    return atlas


def bake(outlines):
    rank_marks().save(MEDIA / "RankMarks.tga")
    bar_glow_relief().save(MEDIA / "BarGlowRelief.tga")
    bar_glow().save(MEDIA / "BarGlow.tga")
    for flavor, poses in outlines.items():
        rim_atlas(poses).save(MEDIA / (flavor + "KeyRims.tga"))
        for pose, faces in zip(("", "Down"), poses):
            slot_mask(faces).save(MEDIA / (flavor + "SlotMask" + pose + ".tga"))
    marks().save(MEDIA / "CombatMarks.tga")
