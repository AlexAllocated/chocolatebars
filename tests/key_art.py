"""Check lettering against the rendered chocolate itself at the HUD's native key size."""
import subprocess
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
layouts = {"ansi": "TypingKeysFull", "left": "TypingKeysLeft", "right": "TypingKeysRight", "tartarus": "TartarusV2"}
source = """
local H={}
assert(loadfile("Layouts.lua"))("HandCaster",H)
assert(loadfile("Palettes.lua"))("HandCaster",H)
for id,layout in pairs(H.layouts) do
    print("layout",id,layout.width,layout.height)
    for _,key in ipairs(layout.keys) do
        if id~="tartarus" or key.id:match("^K%d+$") or key.id=="THUMB" then
            print("key",id,key.id,key.x,key.y,key.w,key.h)
        end
    end
end
for _,palette in ipairs(H.ui.themeOrder) do
    if palette.plainPrint then
        for _,role in ipairs({"keyInk","keyAccent","keySecondary"}) do
            print("ink",palette.artwork,palette.bare,role,unpack(palette[role]))
        end
    end
end
"""
linear = [(v / 255 / 12.92 if v / 255 <= .04045 else ((v / 255 + .055) / 1.055) ** 2.4) for v in range(256)]

def luminance(rgb):
    r, g, b = (linear[channel] for channel in rgb)
    return .2126*r + .7152*g + .0722*b

def ratio(a, b):
    return (max(a, b) + .05) / (min(a, b) + .05)

def check_face(image, center, size, inks, label):
    cx, cy = center
    w, h = size
    sample = image.crop((round(cx-.18*w), round(cy-.16*h), round(cx+.18*w), round(cy+.16*h)))
    values = sorted(luminance(sample.getpixel((x,y))) for y in range(sample.height) for x in range(sample.width))
    lower, upper = values[len(values)//20], values[-1-len(values)//20]
    assert ratio(upper, lower) <= 1.45, f"{label} has a busy letter field"
    for role, ink in inks.items():
        contrast = min(ratio(ink, lower), ratio(ink, upper)) if ink < lower or ink > upper else 1
        assert contrast >= 4.5, f"{label} has {contrast:.2f}:1 contrast for {role}"

def check_marshmallow_press():
    # Count the light toasted band across the front of each loose sandwich cap.
    for cap in ("Keycap", "PadKey"):
        bands = []
        for state in ("", "Down"):
            with Image.open(ROOT/"Media"/("Smores"+cap+state+".tga")) as im:
                middle = im.crop((3*im.width//8, im.height//2, 5*im.width//8, im.height-1))
                light = 0
                for y in range(middle.height):
                    for x in range(middle.width):
                        r,g,b,a = middle.getpixel((x,y))
                        if a > 240 and g > 155 and b > 138 and r-b < 55:
                            light += 1
                bands.append(light / middle.width)
        assert bands[0] >= 5 and bands[1] < bands[0]/2, f"S'mores filling did not compress on {cap}"

def check():
    dimensions, keys, flavors = {}, {}, {}
    catalog = subprocess.check_output(["lua5.1", "-"], input=source, cwd=ROOT, text=True)
    for line in catalog.splitlines():
        kind, name, *rest = line.split()
        if kind == "layout":
            dimensions[name] = tuple(float(n) for n in rest)
        elif kind == "key":
            keys.setdefault(name, []).append((rest[0], *(float(n) for n in rest[1:])))
        else:
            bare, role, *color = rest
            flavors.setdefault((name, bare), {})[role] = luminance(tuple(round(float(c)*255) for c in color))
    assert {"WhiteChocolate","CookiesCream","PeanutButter","MintChocolate","ChocolateOrange","ChocolateCherry",
            "Smores","Honeycomb","Ruby","Pistachio","Wafer","BirthdayCake","RedVelvet"} <= {name for name,_ in flavors}
    for (flavor, bare), inks in flavors.items():
        for prefix in (flavor, bare):
            for layout, basename in layouts.items():
                width, height = dimensions[layout]
                for pressed in ("", "Down"):
                    name = prefix + basename + pressed
                    with Image.open(ROOT/"Media"/(name+".tga")) as raw:
                        image = raw.convert("RGB").resize((round(36*width), round(36*height)), Image.Resampling.LANCZOS)
                    for key, x, y, w, h in keys[layout]:
                        travel = min(w, h)*.068 if pressed else 0
                        center = (36*(x+w/2), 36*(y+h/2+travel)-1)
                        check_face(image, center, (36*w,36*h), inks, f"{name}/{key}")
        for basename in ("Keycap", "PadKey"):
            for pressed in ("", "Down"):
                name = flavor + basename + pressed
                with Image.open(ROOT/"Media"/(name+".tga")) as raw:
                    image = raw.convert("RGB").resize((36,36), Image.Resampling.LANCZOS)
                check_face(image, (18,19 if pressed else 17), (36,36), inks, name)
    check_marshmallow_press()
    print("Verified clear legend fields, pressed-state contrast, and the compressing S'mores filling.")

if __name__ == "__main__":
    check()
