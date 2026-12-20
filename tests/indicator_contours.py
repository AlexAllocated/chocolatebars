"""Verify the actual foil atlas, including both bends and the lower clearance."""
from pathlib import Path
import sys

from PIL import Image

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts"))
from indicator_art import bar_glow, bar_glow_relief


for name, bake in (("BarGlow", bar_glow), ("BarGlowRelief", bar_glow_relief)):
    with Image.open(root / "Media" / (name + ".tga")) as actual:
        assert actual.tobytes() == bake().tobytes(), "Rebake " + name
        if name == "BarGlow":
            alpha = actual.getchannel("A")


def sample(column, row, x, y):
    step = (0, 0, .25, .5)[column]
    u = (x+.32) / (step+.64 if step else .72)
    v = y/.8+.5 if step else (y+.32)/.72
    return alpha.getpixel((128*column+1+round(u*125), 96*row+1+round(v*93)))


for column in (0, 1):
    # The old square corner lies outside the arc. Its diagonal hits the foil.
    assert sample(column, 0, 0, 0) == 0
    assert sample(column, 0, .055, .055) == 255
    assert sample(column, 1, .39, -.035) > 180
    assert sample(column, 2, .39, -.035) == 0
    assert sample(column, 2, .39, .035) > 180
# The lower return stops before the cap's projected foot.
assert sample(1, 4, .39, .057) == 0
for column, step in ((2, .25), (3, .5)):
    for y in range(1, 95):
        row = [alpha.getpixel((column*128+x, y)) for x in range(1, 127)]
        ink = [x for x, value in enumerate(row) if value > 127]
        assert ink and len(ink) == ink[-1]-ink[0]+1, "Broken or doubled turn"
    assert sample(column, 0, 0, 0) == 0
    for x, y in ((0, -.4), (step/2, 0), (step, .4)):
        assert sample(column, 0, x, y) == 255
        assert sample(column, 4, x, y) > 150
print("Verified continuous rounded contours, mirrored steps, shadow and lower glow clearance.")
