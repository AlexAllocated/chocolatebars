"""Verify the actual foil atlas, including both bends and the lower clearance."""
from pathlib import Path
import sys

from PIL import Image

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts"))
from indicator_art import bar_glow, bar_glow_relief, rank_marks
from focus_art import layouts, mouse_layouts


for name, bake in (("RankMarks", rank_marks), ("BarGlow", bar_glow), ("BarGlowRelief", bar_glow_relief)):
    with Image.open(root / "Media" / (name + ".tga")) as actual:
        assert actual.tobytes() == bake().tobytes(), "Rebake " + name
        if name == "BarGlow":
            alpha = actual.getchannel("A")


def sample(column, row, x, y):
    step = (0, 0, .25, .5)[column]
    u = (x+.32) / (step+.64 if step else .72)
    v = y/.8+.5 if step else (y+.32)/.72
    return alpha.getpixel((128*column+1+round(u*125), 128*row+1+round(v*125)))


# The standalone stroke turns in early. The wall join reaches the exact
# intersection of the edges in the stroke, halo and under-key light.
assert sample(0, 0, 0, 0) == 0
assert sample(0, 0, .055, .055) == 255
assert sample(1, 0, .06, .06) == 0
assert sample(1, 0, -.035, -.035) == 255
for row in (0, 1, 2):
    for p in (0, .02, .05, .11, .19, .39):
        assert sample(1, row, p, 0) == sample(1, row, 0, p) == 255
    # Each corner must still join the same straight runs without a seam.
    for p in (-.25, -.12, .06, .24):
        assert sample(0, row, p, .39) == sample(1, row, p, .39)
        assert sample(0, row, .39, p) == sample(1, row, .39, p)
for column in (0, 1):
    # The thicker core has no dark edge. The halo spreads equally
    # in both directions and keeps falling off well beyond the core.
    for side in (-1, 1):
        assert sample(column, 0, .39, side*.035) > 225
        assert sample(column, 0, .39, side*.06) == 0
        assert sample(column, 1, .39, side*.06) > sample(column, 1, .39, side*.14) > 0
    # Fully lit interiors match the flat fill tile at every join.
    assert sample(column, 2, .39, .39) == alpha.getpixel((125, 381)) == 158
    assert sample(column, 2, .39, -.30) < 5
    for distance in (.04, .11, .17, .25):
        assert abs(sample(column, 1, .39, -distance)-sample(column, 1, .39, distance)) < 10
for column, step in ((2, .25), (3, .5)):
    for y in range(1, 127):
        row = [alpha.getpixel((column*128+x, y)) for x in range(1, 127)]
        ink = [x for x, value in enumerate(row) if value > 127]
        assert ink and len(ink) == ink[-1]-ink[0]+1, "Broken or doubled turn"
    assert sample(column, 0, 0, 0) < 128
    for x, y in ((0, -.4), (step/2, 0), (step, .4)):
        assert sample(column, 0, x, y) == 255
        assert sample(column, 1, x, y) > 150
print("Verified square wall joins, rounded corners, mirrored steps, static core and symmetric glow.")

# Check the shipped masks against the logical keys. The middle of every
# face blocks the moving light. The seam between caps must transmit it.
media = root / "Media"
slots = layouts()
shapes = [p.stem[len("GrooveKeys"):] for p in media.glob("GrooveKeys*.blp")]
assert len(shapes) == 21 and {"Wafer","Smores","IceCream"} <= set(shapes)
for device, suffix in (("left", "Keys"), ("tartarus", "Pad"), ("compact", "Compact"),
                       ("tartarusV2Pro", "Pro")):
    for shape in shapes:
        path = media / f"Groove{suffix}{shape}.blp"
        with Image.open(path) as image:
            mask = image.getchannel("A")
            for x, y, _ in slots[device]:
                point = round((x+.44)*mask.width/7.5), round((y+.25+.46)*mask.height/5.75)
                assert mask.getpixel(point) < 5, (path, point)
            if device == "left":
                assert mask.getpixel((round(1.69*mask.width/7.5), round(.95*mask.height/5.75))) > 225
# The three vacant positions on the lower rows must transmit light.
backings = list(media.glob("*BreakBacking.blp"))
assert len(backings) == 26
for path in backings:
    with Image.open(path) as image:
        alpha = image.getchannel("A")
        mask = alpha.crop((256, 256, 512, 512))
        for row, width in enumerate((7, 7, 6, 5)):
            x, y, _ = slots["left"][row * 5]
            for col in range(7):
                point = round((x + col + .44)*256/9.5), round((y + .71)*256/5.75)
                assert (mask.getpixel(point) < 5 if col < width else mask.getpixel(point) > 245), (path, point)
        # The wide keyboard corners are stacked beside the keypad ends.
        for y in (256, 384):
            assert alpha.getpixel((42, y+76)) == 255, path
        for x in (128,192):
            # The shoulder and exposed wall have an outer silhouette.
            # The corresponding sleeve must be opaque to the edge.
            for y in (282,386):
                assert alpha.getpixel((x+2,y))==255 and alpha.getpixel((x+23,y))<30,path
            assert alpha.crop((x+24,256,x+64,512)).getextrema()==(255,255),path
for plate, keys in mouse_layouts().items():
    with Image.open(media / f"GrooveMouse{plate}.blp") as image:
        mask = image.getchannel("A")
        for x, y, w, h in keys:
            assert mask.getpixel((round(x*mask.width/9.6), round(y*mask.height/6.4))) < 5
print("Verified stationary key shadows for keyboards, keypads and mouse plates.")
