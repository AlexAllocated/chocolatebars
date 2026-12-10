"""Check lettering against the rendered chocolate itself at the HUD's native key size."""
import subprocess
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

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
            print("key",id,key.id,H.ui.keyBand(key.id) or "Cocoa",key.x,key.y,key.w,key.h)
        end
    end
end
for _,palette in ipairs(H.ui.themeOrder) do
    print("wrapper",palette.artwork,palette.bare)
    if palette.plainPrint then
        local roles={"keyInk","keyAccent","keySecondary"}
        if palette.bandedKeys then roles={"keyInk","keyAccent","keySecondary","lightKeyInk","lightKeyAccent","lightKeySecondary"} end
        for _,role in ipairs(roles) do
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

def check_espresso_press():
    # The front crema crescent stays above the housing and widens on press.
    for cap in ("Keycap", "PadKey"):
        widths = []
        for state in ("", "Down"):
            with Image.open(ROOT/"Media"/("Espresso"+cap+state+".tga")) as im:
                band = im.crop((3*im.width//8, im.height//2, 5*im.width//8, im.height-1))
                crema = 0
                for y in range(band.height):
                    for x in range(band.width):
                        r,g,b,a = band.getpixel((x,y))
                        if a>240 and r>115 and r-g>17 and g-b>14:
                            crema += 1
                widths.append(crema/band.width)
        assert widths[0]>=3 and widths[1]>1.5*widths[0], f"Espresso crema hidden on {cap}"

def check_neapolitan_color(image,center,band,label):
    # Contrast alone cannot distinguish the two light fillings.
    r,g,b = image.getpixel(tuple(round(v) for v in center))
    if band=="Strawberry":
        assert r>g+18 and b>g+2, f"{label} lost its strawberry band"
    elif band=="Vanilla":
        assert g>147 and r>b+4, f"{label} lost its vanilla band"
    else:
        assert g<145 and r>=b, f"{label} lost its cocoa band"

def check_keyboard_wrapper(flavors,dimensions,keys):
    # Sample the gutter beside the first key of all four rows at native HUD size.
    # Both variants use the same coordinates. A corner flap or straight narrow
    # stripe would expose chocolate at one or more of these points.
    for layout in ("ansi","left","right"):
        first_by_row={}
        for _,_,x,y,_,_ in keys[layout]:
            first_by_row[y]=min(x,first_by_row.get(y,x))
        width,height=dimensions[layout]
        size=(round(36*width),round(36*height))
        assert .60<=first_by_row[min(first_by_row)]<=.75, f"{layout} sleeve allowance"
        for flavor,bare in flavors:
            with Image.open(ROOT/"Media"/(flavor+layouts[layout]+".tga")) as raw:
                wrapped=raw.convert("RGBA").resize(size,Image.Resampling.LANCZOS)
            with Image.open(ROOT/"Media"/(bare+layouts[layout]+".tga")) as raw:
                chocolate=raw.convert("RGB").resize(size,Image.Resampling.LANCZOS)
            with Image.open(ROOT/"Media"/(flavor+layouts[layout]+"Down.tga")) as raw:
                press_mask=raw.getchannel("A").resize(size,Image.Resampling.LANCZOS)
            difference=ImageChops.difference(wrapped.convert("RGB"),chocolate)
            for y,x in first_by_row.items():
                px,py=round(36*(x-.43)),round(36*(y+.63))
                patch=(px-1,py-1,px+2,py+2)
                assert wrapped.getchannel("A").crop(patch).getextrema()[0]>=250, f"{flavor}/{layout} detached wrapper"
                assert max(ImageStat.Stat(difference.crop(patch)).mean)>10, f"{flavor}/{layout} missing wrapper beside row {y}"
                # The exposed decorative square must never enter the active key's press overlay.
                tip_x=round(36*(x-.15))
                assert press_mask.crop((tip_x-1,py-1,tip_x+2,py+2)).getextrema()[1]<=5, f"{flavor}/{layout} decorative key presses"

def check():
    dimensions, keys, flavors = {}, {}, {}
    wrappers = []
    catalog = subprocess.check_output(["lua5.1", "-"], input=source, cwd=ROOT, text=True)
    for line in catalog.splitlines():
        kind, name, *rest = line.split()
        if kind == "layout":
            dimensions[name] = tuple(float(n) for n in rest)
        elif kind == "wrapper":
            wrappers.append((name,rest[0]))
        elif kind == "key":
            keys.setdefault(name, []).append((rest[0], rest[1], *(float(n) for n in rest[2:])))
        else:
            bare, role, *color = rest
            flavors.setdefault((name, bare), {})[role] = luminance(tuple(round(float(c)*255) for c in color))
    assert {"WhiteChocolate","CookiesCream","PeanutButter","MintChocolate","ChocolateOrange","ChocolateCherry",
            "Smores","Honeycomb","Ruby","Pistachio","Wafer","BirthdayCake","RedVelvet","Ube","Pretzel","Neapolitan","Espresso","PeppermintBark","Coconut"} <= {name for name,_ in flavors}
    for (flavor, bare), inks in flavors.items():
        base_inks = {role: ink for role, ink in inks.items() if not role.startswith("light")}
        light_band_inks = {role: ink for role, ink in inks.items() if role.startswith("light")} or base_inks
        for prefix in (flavor, bare):
            for layout, basename in layouts.items():
                width, height = dimensions[layout]
                rows=sorted({k[3] for k in keys[layout]}) if layout!="tartarus" else None
                for pressed in ("", "Down"):
                    name = prefix + basename + pressed
                    with Image.open(ROOT/"Media"/(name+".tga")) as raw:
                        image = raw.convert("RGB").resize((round(36*width), round(36*height)), Image.Resampling.LANCZOS)
                    for key, band, x, y, w, h in keys[layout]:
                        travel = min(w, h)*.068 if pressed else 0
                        center = (36*(x+w/2), 36*(y+h/2+travel)-1)
                        if flavor=="Neapolitan":
                            if rows is not None: row=rows.index(y)
                            elif key=="THUMB": row=1
                            else: row=(int(key[1:])-1)//5
                            expected=("Strawberry","Vanilla","Vanilla","Cocoa")[row]
                            assert band==expected, f"{layout}/{key} has {band} print on {expected} chocolate"
                            check_neapolitan_color(image,center,expected,f"{name}/{key}")
                        check_face(image, center, (36*w,36*h), base_inks if band=="Cocoa" else light_band_inks, f"{name}/{key}")
        caps = ["Keycap","PadKey"]
        if flavor=="Neapolitan": caps.extend(["StrawberryKeycap","VanillaKeycap"])
        for basename in caps:
            for pressed in ("", "Down"):
                name = flavor + basename + pressed
                with Image.open(ROOT/"Media"/(name+".tga")) as raw:
                    image = raw.convert("RGB").resize((36,36), Image.Resampling.LANCZOS)
                if flavor=="Neapolitan":
                    band={"StrawberryKeycap":"Strawberry","VanillaKeycap":"Vanilla"}.get(basename,"Cocoa")
                    check_neapolitan_color(image,(18,19 if pressed else 17),band,name)
                check_face(image, (18,19 if pressed else 17), (36,36), light_band_inks if basename in ("StrawberryKeycap","VanillaKeycap") else base_inks, name)
    check_keyboard_wrapper(wrappers,dimensions,keys)
    check_marshmallow_press()
    check_espresso_press()
    print("Verified the continuous wrapper silhouette, clear legend fields, pressed-state contrast, Neapolitan bands, S'mores compression and Espresso crema.")

if __name__ == "__main__":
    check()
