"""Bake the unbuttoned chocolate and the two matching sides of its fracture."""
from math import sin
from PIL import Image, ImageDraw
from bar_edges import catalog, MEDIA, NAMES
from blp import blp
from tartarus_sampler import (
    sampler_geometry, sampler_cocoa, wrapper_stock, pack_body, wheel_channel,
    bonbon_cup, px, read, LANCZOS,
)

CELL = (512, 256)
# Both hands sample the same quadrant. Preserve the sampler's existing UVs.
BACKING_CELLS = {"ansi": 0, "left": 1, "tartarus": 3}


def bare_keyboard(source, layout):
    width, height, _, keys = layout
    image = source.copy()
    sx, sy = image.width / width, image.height / height
    # Continue the actual illuminated chocolate from each key's two gutters
    # through the socket. Preserve the outer bevel, silhouette and flavor bands.
    for x, y, w, h in keys:
        left, right = round((x-.021)*sx), round((x+w+.021)*sx)
        top, bottom = round((y-.012)*sy), round((y+h+.012)*sy)
        edges = Image.new("RGB", (2, bottom-top))
        for i, column in enumerate((left, right)):
            edges.paste(source.crop((column, top, column+1, bottom)), (i, 0))
        image.paste(edges.resize((right-left, bottom-top), Image.Resampling.BILINEAR), (left, top))
    image.putalpha(source.getchannel("A"))
    return image


def bare_sampler(flavor, bare, layout, finger_width, keys):
    width, height = layout[:2]
    board = Image.new("RGBA", (px(width), px(height)))
    cocoa = sampler_cocoa(bare)
    pack_body(board, 0, finger_width, height, cocoa)
    pack_body(board, finger_width, width, height, cocoa)
    wheel_channel(board, keys, cocoa)
    stock = wrapper_stock(flavor)
    paper = stock.getpixel((stock.width//2, stock.height//2))[:3]
    n, w = keys["PADN"], keys["PADW"]
    cup, at = bonbon_cup(n[0]+n[2]/2, w[1]+w[3]/2, 1.22, paper, cocoa)
    board.alpha_composite(cup, at)
    return board


def fracture_masks(name, layout, finger_width, keys):
    width, height, _, rects = layout
    rows = sorted({y+h for _,y,_,h in rects})
    if name == "Keyboard":
        starts = sorted({y for _,y,_,_ in rects})
        key_seam = (rows[1]+starts[2])/2
    elif name == "SamplerV2Pro":
        # Between rows two and three. Cross the narrow join at the left
        # of the thumb bar, then clear both button 28 and the entire stick.
        key_seam = (keys["K7"][1]+keys["K7"][3]+keys["K13"][1])/2
        thumb_seam = (keys["K28"][1]+keys["K28"][3]+keys["PADNW"][1])/2
        stick_seam = keys["PADN"][1]-.14
    else:
        key_seam = (keys["K6"][1]+keys["K6"][3]+keys["K11"][1])/2
        wheel_seam = (keys["WU"][1]+keys["WU"][3]+keys["WC"][1])/2
        thumb_seam = (keys["PADS"][1]+keys["PADS"][3]+keys["K20"][1])/2
    # A narrow tooth fits in the keyboard score. On the keypad the break
    # steps around the wheel and under the whole stick before the thumb paddle.
    upper = Image.new("L", CELL)
    draw = ImageDraw.Draw(upper)
    for column in range(CELL[0]):
        x = (column+.5)*width/CELL[0]
        seam = key_seam
        if name == "Sampler":
            if x >= finger_width:
                seam = thumb_seam
            else:
                wheel_start = keys["WU"][0]
                t = min(1, max(0, (x-wheel_start+.13)/.12))
                seam += (wheel_seam-key_seam)*t
        if name == "SamplerV2Pro" and x >= finger_width:
            if x < keys["K28"][0]+keys["K28"][2]+.025:
                seam = thumb_seam
            else:
                seam = stick_seam
        tooth = .014*sin(19*x)+.008*sin(41*x+1)
        draw.line((column, 0, column, round((seam+tooth)*CELL[1]/height)-1), fill=255)
    for side, alpha in (("Top", upper), ("Bottom", upper.point(lambda v: 255-v))):
        image = Image.new("RGBA", CELL, "white")
        image.putalpha(alpha)
        image.save(MEDIA / f"Break{name}{side}.tga")


def bake():
    flavors, layouts = catalog(legacy=False)
    finger_width, _, _, keys = sampler_geometry()
    fracture_masks("Keyboard", layouts["ansi"], finger_width, keys)
    fracture_masks("Sampler", layouts["tartarus"], finger_width, keys)
    for flavor, bare in flavors.items():
        atlas = Image.new("RGBA", (2*CELL[0], 2*CELL[1]))
        for device, i in BACKING_CELLS.items():
            layout = layouts[device]
            if device == "tartarus":
                plate = bare_sampler(flavor, bare, layout, finger_width, keys).resize(CELL, LANCZOS)
                # Match the installed mold's antialiased outer rim after BC3 encoding.
                plate.putalpha(read(bare+"Sampler.blp").resize(CELL, LANCZOS).getchannel("A"))
            else:
                plate = bare_keyboard(read(bare+NAMES[device]+".tga"), layout).resize(CELL, LANCZOS)
            atlas.paste(plate, (i%2*CELL[0], i//2*CELL[1]))
        blp(MEDIA / (flavor+"BreakBacking.blp"), atlas)


if __name__ == "__main__":
    bake()
