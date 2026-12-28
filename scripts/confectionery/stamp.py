"""Measure the printable face of each cast key using Blender, without rendering."""
from pathlib import Path
import re
import os

here = Path(__file__).resolve().parent
exec((here / "studio.py").read_text())
output = Path(which)
side = .935  # one key pitch minus the gap in Features/Devices/Layouts.lua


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


def profile(mesh):
    # The mold is a stack of closed rings. Match the camera in bars.py,
    # including the downward and rightward shift at the foot of the cap.
    n = len(mesh.polygons[-2].vertices)
    rings = []
    for start in range(0, len(mesh.vertices), n):
        z = mesh.vertices[start].co.z
        if z < 0:
            continue
        dz = .331 - z
        points = [(v.co.x + dz*.206, v.co.y + dz*.385)
                  for v in mesh.vertices[start:start+n]]
        rings.append((z, points))
    return rings


relief = {}
forms = {}
for recipe in re.findall(r'artwork="(\w+)"', (here.parents[1] / "UI/Themes/Palettes.lua").read_text()):
    exec((here / "caps.py").read_text())
    mold = cap(0, 0, side, side, rad=.126, band="Cocoa")
    forms[recipe] = stamp(mold.data)
    if os.environ.get("FOCUS_MOLDS"):
        shapes = relief[recipe] = {"key": profile(mold.data)}
        for kind, w, cut in (("wide", 1.685, ""), ("shoulder", 1.935, "shoulder"),
                              ("slope", 1.935, "slope")):
            radius = .31 if cut and recipe == "PeanutCups" else .126
            shapes[kind] = profile(cap(0, 0, w, side, cut=cut, rad=radius, band="Cocoa").data)
if relief:
    Path(os.environ["FOCUS_MOLDS"]).write_text(json.dumps(relief))
output.write_text(json.dumps(forms))
