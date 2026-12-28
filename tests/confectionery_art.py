"""Verify actual runtime carton assets across every device and flavor."""
from pathlib import Path
from statistics import median
import re
import subprocess
from PIL import Image

root = Path(__file__).resolve().parents[1]
media = root / "Media"
recipes = re.findall(r'artwork="(\w+)"', (root / "UI/Themes/Palettes.lua").read_text())
assert len(set(recipes)) == 25
plates = ["2", "3", "4", "6", "hex", "ring", "9", "12"]
checked = set()


def inspect(name):
    path = media / (name + ".blp")
    with Image.open(path) as image:
        assert image.mode == "RGBA", name
        alpha = image.getchannel("A")
        assert alpha.getbbox(), name
        if name.startswith(("BiteLeft","BiteRight")):
            assert image.size==(32,64),name
            left=name.startswith("BiteLeft")
            assert alpha.getpixel((8 if left else 23,32))==0,name
            assert alpha.getpixel((30 if left else 1,32))>245,name
        elif name.startswith("Bite"):
            assert image.size==(64,64) and alpha.getpixel((7,20))==255 and alpha.getpixel((54,45))==0,name
        elif name.endswith("BreakBacking"):
            # A tooth removes the outside corner only. The interior join
            # and the paperboard sleeve must both remain solid.
            assert alpha.getpixel((94,365))==(255 if name.startswith("PeanutCups") else 0),name
            assert alpha.getpixel((96,445))==255,name
        elif name.endswith("TabletLeft") and not name.startswith("PeanutCups"):
            # The wrapped tip ends 33 pixels into the right shoulder.
            # Leave continuous chocolate beyond it and through the real
            # number key. Only the upper outside corner loses material.
            assert image.size==(512,512)
            assert not alpha.crop((0,64,512,67)).getbbox(),name
            assert alpha.crop((288,5,296,63)).getextrema()[0]>245,name
            assert alpha.getpixel((320,20))==0 and alpha.getpixel((192,10))==255,name
            # The bite reaches the next band beyond the first row.
            assert alpha.getpixel((469,22))<10,name
            assert alpha.crop((415,5,423,60)).getextrema()[0]>245,name
            assert alpha.getpixel((20,18))==255,name
        elif name.endswith("TabletAnsi") and not name.startswith("PeanutCups"):
            assert alpha.getpixel((60,44))==alpha.getpixel((213,42))==255,name
            assert not alpha.crop((0,64,1024,67)).getbbox(),name
            for x in (272,368,464,560,718,814,910,1006):
                assert alpha.getpixel((x,30))>245,(name,x)
        elif name.endswith("TabletTartarusV2Pro") and not name.startswith("PeanutCups"):
            assert alpha.getpixel((98,10))==alpha.getpixel((155,30))==255,name
            assert alpha.getpixel((232,20))==0 and not alpha.crop((0,56,288,59)).getbbox(),name
        if name.endswith("BoxRail"):
            assert alpha.getextrema()==(255,255) and image.size==(512,64)
        else:
            assert alpha.getextrema()[0] < 20, name
        if name.endswith("SamplerThumbHeader"):
            # The inner ends of both folded tips must reveal the tablet.
            assert alpha.getpixel((92,122))<10 and alpha.getpixel((900,122))<10,name
        if name.endswith("Jacket"):
            assert image.size==(1024,512)
            assert alpha.crop((0,256,512,512)).getextrema()==(255,255)
            if not name.startswith("PeanutCups"):
                # The two alternatives lose opposite corners. Keep the
                # first and last playable keys and the far end of each
                # wall solid. The wrapped left reuses this same foot.
                for pt in ((790,227),(789,151),(1004,28),(993,84)):
                    assert alpha.getpixel(pt)<10,(name,pt)
                for pt in ((794,89),(842,209),(1001,168),(945,38)):
                    assert alpha.getpixel(pt)>240,(name,pt)
            # The mouse rail tips expose mirrored ragged edges. Measure
            # the changing extent of the paper through the cut.
            for x in (512,768):
                top=alpha.crop((x,269,x+256,270))
                foot=alpha.crop((x,363,x+256,364))
                assert top.getpixel((8,0))==(0 if x==512 else 255)
                assert top.getpixel((248,0))==(255 if x==512 else 0)
                assert sum(foot.histogram()[128:])>sum(top.histogram()[128:])+65,name
                offset=640 if x==512 else 832
                tip=alpha.crop((x,256,x+256,384))
                scrap=alpha.crop((offset,384,offset+192,512)).resize(tip.size)
                assert scrap.getextrema()==(0,255)
                assert all(max(a,b)>192 for a,b in zip(tip.tobytes(),scrap.tobytes())),name
            for i in range(3):
                strip=alpha.crop((256*i,0,256*i+256,256))
                assert strip.getextrema()==(0,255)
                # Check the common start, full end and shared hand end.
                assert strip.getpixel((240 if i else 16,249))==255, name
        # Contrast the light peanut butter caps with the brown slab.
        # Keep the bitten spares, but no half keys at the straight walls.
        if name=="PeanutButterJacket":
            for pt in ((810,144),(829,196),(959,36)):
                r,g,b,a=image.getpixel(pt)
                assert r>200 and g>175 and b>145 and a>240,(name,pt)
            for pt in ((782,36),(788,87),(1001,142)):
                r,g,b,a=image.getpixel(pt)
                assert r<190 and g<155 and a>240,(name,pt)
        if name=="PeanutButterTabletCrown":
            for center in (1.2,10.2):
                x=round((center-.47)*1024/11.89)
                assert min(image.getpixel((x,55))[:3])>125,(name,center)
        if name in ("PeanutCupsTabletAnsi","PeanutCupsTabletLeft"):
            # The turned lip and the tray share the same outer edges.
            # Allow two texture pixels for the projecting fold and bevel.
            solid=alpha.point(lambda a:255 if a>=128 else 0)
            spans=[solid.crop((0,y,image.width,y+1)).getbbox()[::2] for y in range(108,493)]
            for side in zip(*spans):
                assert max(side)-min(side)<=2,(name,"stepped sleeve")
        if name=="PeanutCupsTabletCrown":
            # The extra row must include the two decorative corner caps.
            for center in (1.2,10.2):
                x=round((center-.47)*1024/11.89)
                r,g,b,a=image.getpixel((x,55))
                assert r>g+30 and g>b and b<70 and a==255,(name,center,"cup")
                assert min(image.getpixel((x+40,55))[:3])>120,(name,center,"carton")
                assert min(sum(image.getpixel((x+i,55))[:3]) for i in range(26,37))<95,(name,center,"liner")
        if "Tablet" in name and name!="TabletWall":
            assert sum(alpha.histogram()[192:]) > image.width * image.height * .21, name
        if name.endswith("Cuff"):
            # Even at its deepest inward curve, the printed cardboard has
            # to extend over the tray. Scale by the actual in-game width.
            for y in range(30,225):
                row=alpha.crop((0,y,image.width,y+1)).point(lambda a:255 if a>240 else 0)
                assert row.getbbox()[2]/image.width*1.30 > .98,name
        if name.startswith(("CookiesCreamMouse","CookiesCreamTablet")):
            # Count chips on unobstructed cream in the compressed textures.
            # Avoid counting the keyboard legends and the mouse's ear.
            if "Mouse" in name:
                area=image.crop((219,33,325,49))
            elif name.endswith("Crown"):
                area=image.crop((30,168+52,986,168+83))
            else:
                edge=alpha.point(lambda a:255 if a>190 else 0).getbbox()[3]
                area=image.crop((int(image.width*.27),edge-18,int(image.width*.76),edge-4))
            tones=area.getchannel("G").histogram(mask=area.getchannel("A").point(lambda a:255 if a>244 else 0))
            dark=sum(tones[:105])
            assert .02*sum(tones)<dark<.35*sum(tones),(name,dark,sum(tones))
        if name.startswith(("MintChocolateMouse","MintChocolateTablet")):
            data=image.resize((256,128)).convert("RGB").tobytes()
            mint=sum(g>r+15 and g>b+6 and g>100 for r,g,b in zip(data[::3],data[1::3],data[2::3]))
            assert mint>4000,(name,mint)
            if "Tablet" in name and not name.endswith("Crown"):
                # Verify the front cut through the compressed texture.
                edge=alpha.point(lambda a:255 if a>180 else 0).getbbox()[3]
                def green(y):
                    return image.getpixel((image.width//2,edge-y))[1]
                assert green(10)>max(green(19),green(3))+45,name
        if name.startswith(("SmoresMouse","SmoresTablet")):
            # The baked cracker stays golden through BC3 compression. The
            # chocolate-only cast has far fewer toasted pixels on every mold.
            data=image.resize((256,128)).convert("RGB").tobytes()
            warm=sum(142<r<247 and 80<g<198 and r>g*1.26 and 25<b<118 and g>b*1.42
                     for r,g,b in zip(data[::3],data[1::3],data[2::3]))
            minimum=1800 if "Mouse" in name else 11000 if name.endswith("Crown") else 4200
            assert warm>minimum,(name,warm)
        if name.startswith(("PeppermintBarkMouse","PeppermintBarkTablet")):
            # The cast (including space between keys) is an ivory pour over
            # cocoa with a candy-red seam. Check the compressed art.
            data=image.resize((256,128)).convert("RGB").tobytes()
            rgb=list(zip(data[::3],data[1::3],data[2::3]))
            assert sum(g>126 and r<g*1.36 and b>110 for r,g,b in rgb)>7600,name
            # The upper shoulder has no exposed cut face.
            if not name.endswith("Crown"):
                assert sum(r>160 and r>g*2 and b<115 for r,g,b in rgb)>170,name
        if name.endswith("Box"):
            # Clear window over the chocolate, solid printed top and bottom.
            assert alpha.getpixel((256, 270)) < 140, name
            assert alpha.getpixel((256, 72)) > 180, name
        checked.add(name)


def check_milk_tone(mold, centers):
    # Measure the key faces, excluding the foil, shell and bright bevels.
    # The previous milk and caramel faces differed by only 9–11 luma levels.
    values = []
    for flavor in ("DarkChocolate", "Chocolate", "Caramel"):
        with Image.open(media / f"{flavor}{mold}.blp") as im:
            luma = im.convert("L")
            values.append(median(luma.getpixel((round(x * im.width), round(y * im.height)))
                                 for x, y in centers))
    dark, milk, caramel = values
    assert milk - dark >= 14 and caramel - milk >= 14, (mold, values)


def check_bands():
    # Sample the actual molded buttons under the HUD's hit targets, including
    # the rings, which have no simple grid relationship to their numbers.
    layout = subprocess.check_output(
        ["lua5.1", "scripts/confectionery/mouse_layout.lua"], cwd=root, text=True
    )
    centers = {}
    for line in layout.splitlines():
        plate, number, x, y, _, _, band = line.split()
        u, v = (float(x) + 4.6) / 9.6, (2.4 - float(y)) / 4.8
        centers.setdefault(plate, []).append((u, v))
        with Image.open(media / f"NeapolitanMouse{plate}.blp") as im:
            col = round(u * im.width)
            row = round(v * im.height)
            r, g, b, a = im.getpixel((col, row))
            actual = "Cocoa" if g < 120 else "Strawberry" if b >= g - 5 else "Vanilla"
            assert a > 220 and actual == band, (plate, number, actual, band)
    assert set(centers) == set(plates)
    for plate, points in centers.items():
        check_milk_tone("Mouse" + plate, points)
    check_milk_tone("TabletAnsi", [
        ((.6825 + offset + column) / 11.89, (1.42 + row) / 5.605)
        for row, offset in enumerate((0, .5, .75, 1.25)) for column in range(1, 9)
    ])

    # Each row should retain its flavor on the outer bevel and in the groove.
    with Image.open(media / "NeapolitanTabletAnsi.blp") as im:
        for row, offset in enumerate((0, .5, .75, 1.25)):
            y = round((1.42 + row) * im.height / 5.605)
            for x in (.21, 1.1775):
                r, g, b, a = im.getpixel((round((x + offset) * im.width / 11.89), y))
                assert a > 220
                if row == 0:
                    assert r > g + 25 and b >= g - 12
                elif row < 3:
                    assert g > 120 and g > b + 8
                else:
                    assert g < 115 and r > g


# Each standalone mask has a single torn edge through its entire height.
# No second shape may block the glow halfway down either side of a bar.
for stock,width in (("Jacket",256),("Sampler",128),("SamplerV2Pro",128)):
    for side in ("Left","Right"):
        name=stock+"Paper"+side
        inspect(name)
        with Image.open(media/(name+".blp")) as image:
            assert image.size==(width,256)
            alpha=image.getchannel("A")
            if side=="Right":
                alpha=alpha.transpose(Image.Transpose.ROTATE_180)
            assert alpha.crop((0,0,2,256)).getextrema()==(255,255)
            assert alpha.crop((width-2,0,width,256)).getextrema()[1]<64
            depths=[]
            for y in range(256):
                row=alpha.crop((0,y,width,y+1)).point(lambda a: 255 if a>=128 else 0)
                depth=row.getbbox()[2]
                assert row.histogram()[255]==depth,(name,y)
                depths.append(depth)
            assert depths[230]>depths[22]+width*.3,name
            assert max(abs(x-y) for x,y in zip(depths,depths[1:]))<width*.04,name


# Compare the unprinted paper across the box, jacket and exposed edges.
# Allow for the front fold, lighting and BC3 quantization.
for part,points in (
    ("SamplerThumbHeader",[(.17,.1)]),("SamplerHeaderSeal",[(.17,.1)]),
    ("Jacket",[(.04,.2),(.04,.7),(.11,.8)]),
    ("SamplerThumbEnd",[(.04,.2),(.96,.2),(.04,.7),(.96,.7)]),
    ("SamplerStock",[(.04,.2),(.52,.19)]),("SamplerLid",[(.96,.2)]),
    ("SamplerEnds",[(.04,.2),(.96,.2)]),("BoxRail",[(.04,.2)]),
    ("Cuff",[(.04,.2)]),("Box",[(.17,.1)]),
):
    with Image.open(media/("Espresso"+part+".blp")) as image:
        for x,y in points:
            rgba=image.getpixel((round(x*image.width),round(y*image.height)))
            assert rgba[3]==255 and max(abs(a-b) for a,b in zip(rgba,(121,78,50)))<=20,(part,rgba)
    with Image.open(media/("PeanutCups"+part+".blp")) as image:
        for x,y in points:
            r,g,b,a=image.getpixel((round(x*image.width),round(y*image.height)))
            # The mouse box side is shaded. Compare its hue to the orange stock.
            assert a==255 and r>=175 and abs(g-r*76/228)<12 and abs(b-r*28/228)<12,(part,r,g,b)

check_bands()
for flavor in recipes:
    inspect(flavor + "Box")
    inspect(flavor + "BoxRail")
    inspect(flavor + "Jacket")
    inspect(flavor + "TabletCrown")
    inspect(flavor + "BreakBacking")
    inspect(flavor + "SamplerThumbHeader")
    inspect(flavor + "Cuff")
    inspect(flavor + "GiltPrint")
    inspect(flavor + "GiltEnd")
    for plate in plates:
        inspect(flavor + "Mouse" + plate)
    for model in ("Ansi", "Left", "Tartarus", "TartarusV2Pro"):
        inspect(flavor + "Tablet" + model)
for side in ("Left","Right","RightCorner"):
    for depth in ("","Thin"):
        inspect("Bite"+side+depth)
for name in ["MouseTray", "TabletWall", "GiltBand", "BiteKeys", "BiteKeysThin", "BitePro", "BiteProThin"]:
    inspect(name)
print(f"Decoded {len(checked)} mouse, box, key and chocolate edge textures across {len(recipes)} flavors.")
