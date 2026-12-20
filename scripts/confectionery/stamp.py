"""Measure the printable face of each cast key using Blender, without rendering."""
from pathlib import Path
import re

here = Path(__file__).resolve().parent
exec((here / "studio.py").read_text())
output = Path(which)
side = .935  # one key pitch minus the gap in Layouts.lua


def pt(x, y, z):
    return x, y, z


def stamp(mesh):
    # All molds end in the same face material (index 4). Each side quad
    # joins a lower ring to the next, with the second vertex on the upper
    # ring. Follow the first complete inner rim, leaving the bevel visible.
    contour = []
    for quad in mesh.polygons:
        if quad.material_index == 4:
            x, y, _ = mesh.vertices[quad.vertices[1]].co
            contour.append((x / side, y / side))
            if len(contour) == len(mesh.polygons[-2].vertices):
                return contour
    raise ValueError("No complete stamp for " + recipe)


forms = {}
for recipe in re.findall(r'artwork="(\w+)"', (here.parents[1] / "Palettes.lua").read_text()):
    exec((here / "caps.py").read_text())
    mold = cap(0, 0, side, side, rad=.126, band="Cocoa")
    forms[recipe] = stamp(mold.data)
output.write_text(json.dumps(forms))
