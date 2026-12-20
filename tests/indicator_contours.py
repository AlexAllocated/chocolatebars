"""Verify the actual foil atlas, including both bends and the lower clearance."""
from pathlib import Path
import sys

from PIL import Image

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts"))
from indicator_art import bar_glow, bar_glow_relief
from focus_art import layouts, mouse_layouts


for name, bake in (("BarGlow", bar_glow), ("BarGlowRelief", bar_glow_relief)):
    with Image.open(root / "Media" / (name + ".tga")) as actual:
        assert actual.tobytes() == bake().tobytes(), "Rebake " + name
        if name == "BarGlow":
            alpha = actual.getchannel("A")


def sample(column, row, x, y):
    step = (0, 0, .25, .5)[column]
    u = (x+.32) / (step+.64 if step else .72)
    v = y/.8+.5 if step else (y+.32)/.72
    return alpha.getpixel((128*column+1+round(u*125), 128*row+1+round(v*125)))


for column in (0, 1):
    # The old square corner lies outside the arc. Its diagonal hits the foil.
    assert sample(column, 0, 0, 0) == 0
    assert sample(column, 0, .055, .055) == 255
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
print("Verified continuous rounded contours, mirrored steps, static core and symmetric glow.")

# Check the shipped masks against the logical keys. The middle of every
# face blocks the moving light. The seam between caps must transmit it.
media = root / "Media"
slots = layouts()
shapes = [p.stem[len("GrooveKeys"):] for p in media.glob("GrooveKeys*.blp")]
assert len(shapes) == 19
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
for plate, keys in mouse_layouts().items():
    with Image.open(media / f"GrooveMouse{plate}.blp") as image:
        mask = image.getchannel("A")
        for x, y, w, h in keys:
            assert mask.getpixel((round(x*mask.width/9.6), round(y*mask.height/6.4))) < 5
print("Verified stationary key shadows for keyboards, keypads and mouse plates.")
