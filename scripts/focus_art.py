"""Bake the shadows cast by raised keys onto the moving foil and glow."""
from collections import defaultdict
import json
import os
from pathlib import Path
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageChops, ImageFilter

from blp import blp

root = Path(__file__).resolve().parents[1]


def profiles():
    source = root / "scripts/confectionery"
    with tempfile.TemporaryDirectory(prefix="chocolatebars-relief-") as folder:
        path = Path(folder) / "relief.json"
        subprocess.run([os.environ.get("BLENDER", "blender"), "-b", "--factory-startup",
                        "--python-exit-code", "1", "-P", str(source / "stamp.py"), "--",
                        str(path.with_name("faces.json")), "milk", "1", "1"],
                       cwd=source, env=dict(os.environ, FOCUS_MOLDS=str(path)), check=True)
        return json.loads(path.read_text())


def layouts():
    slots = defaultdict(list)
    data = subprocess.check_output(["lua5.1", "scripts/confectionery/layout.lua"], cwd=root, text=True)
    for line in data.splitlines():
        device, label, x, y, w, h, area = line.split()
        if area == "thumb" or device not in ("left", "tartarus", "tartarusV2Pro"):
            continue
        shape = "key"
        if device == "tartarusV2Pro":
            shape = {"23": "shoulder", "27": "slope"}.get(label, "wide" if float(w) > 1 else "key")
        piece = (float(x), float(y), shape)
        slots[device].append(piece)
        if device == "tartarus" and label.isdigit():
            slots["compact"].append(piece)
    # The classic keypad has a fixed lightning imprint in the unused slot.
    for d in ("tartarus", "compact"):
        slots[d].append((4.18, 3.12, "key"))
    return slots


def field(keys, shapes, width, span=7.5):
    # 7.5 x 5.75 pitches, with transparent-to-light padding on all sides.
    # Use the highest surface at each pixel, including overhanging liners.
    size = width*4, 256*4
    surface = Image.new("L", size)
    for x, y, shape in keys:
        tile = Image.new("L", size)
        draw = ImageDraw.Draw(tile)
        for z, ring in shapes[shape]:
            # A glancing reflection on the lower wall fades before the stamp.
            opacity = min(1, max(0, z/.27))**.68
            points = [(round((x+dx)*size[0]/span), round((y+dy+.25)*size[1]/5.75)) for dx, dy in ring]
            draw.polygon(points, fill=round(255*opacity))
        surface = ImageChops.lighter(surface, tile)
    alpha = ImageChops.invert(surface.filter(ImageFilter.GaussianBlur(1.7))).resize(
        (width, 256), Image.Resampling.LANCZOS)
    result = Image.new("RGBA", alpha.size, "white")
    result.putalpha(alpha)
    return result


def bake(molds, output):
    slots = layouts()
    seen = {}
    for flavor, shapes in molds.items():
        source = seen.setdefault(json.dumps(shapes), flavor)
        if source != flavor:
            print(f"{flavor} shares {source}")
            continue
        for device, suffix in (("left", "Keys"), ("tartarus", "Pad"), ("compact", "Compact"),
                               ("tartarusV2Pro", "Pro")):
            image = field(slots[device], shapes, 512 if device == "left" else 256)
            blp(output / f"Groove{suffix}{flavor}.blp", image)


def mouse_layouts():
    plates = defaultdict(list)
    data = subprocess.check_output(["lua5.1", "scripts/confectionery/mouse_layout.lua"], cwd=root, text=True)
    for line in data.splitlines():
        plate, _, x, y, w, h, _ = line.split()
        plates[plate].append((4.6+float(x), 2.4-float(y), float(w), float(h)))
    return plates


def bake_mouse(output):
    # Light the tray behind the figurine and the recesses around its keys.
    # The horizontal flip in the HUD mirrors the entire plate and silhouette.
    unit = 80
    extras = [(4.8+i*1.11, 5.515, .99, .99) for i in range(-2, 3)]
    for plate, keys in mouse_layouts().items():
        silhouette = Image.new("L", (768, 512))
        with Image.open(output / f"ChocolateMouse{plate}.blp") as cast:
            silhouette.paste(cast.getchannel("A").resize((768, 384)), (0, 0))
        # Feather the spill so an unwrapped mouse never gains a solid tray.
        rim = Image.new("L", silhouette.size, 255)
        ImageDraw.Draw(rim).rounded_rectangle((14, 14, 753, 369), 22, 18)
        halo = silhouette.filter(ImageFilter.GaussianBlur(.35*unit)).point(lambda a: 1.5*a)
        alpha = ImageChops.multiply(ImageChops.invert(silhouette),
                                    ImageChops.lighter(halo, rim.filter(ImageFilter.GaussianBlur(6))))
        spill = Image.new("L", alpha.size)
        pen = ImageDraw.Draw(spill)
        for x, y, w, h in keys:
            pen.rounded_rectangle(((x-w/2-.2)*unit, (y-h/2-.2)*unit,
                                   (x+w/2+.2)*unit, (y+h/2+.2)*unit), .32*unit, 210)
        alpha = ImageChops.lighter(alpha, spill.filter(ImageFilter.GaussianBlur(.17*unit)))
        pen = ImageDraw.Draw(alpha)
        for x, y, w, h in keys+extras:
            pen.rounded_rectangle(((x-w/2)*unit, (y-h/2)*unit,
                                   (x+w/2)*unit, (y+h/2)*unit), .21*unit, 0)
        result = Image.new("RGBA", (256, 128), "white")
        result.putalpha(alpha.filter(ImageFilter.GaussianBlur(1.6)).resize(result.size, Image.Resampling.LANCZOS))
        blp(output / f"GrooveMouse{plate}.blp", result)


if __name__ == "__main__":
    bake(profiles(), root / "Media")
    bake_mouse(root / "Media")
