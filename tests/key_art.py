"""Check the rendered chocolate, wrapper and lettering at the HUD’s native key size."""
import math
import subprocess
from pathlib import Path
from statistics import median
from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1]
layouts = {"ansi": "TypingKeysFull", "left": "TypingKeysLeft", "right": "TypingKeysRight", "tartarus": "TartarusV2"}
source = """
local H={}
assert(loadfile("Layouts.lua"))("chocolatebars",H)
assert(loadfile("Palettes.lua"))("chocolatebars",H)
for id,layout in pairs(H.layouts) do
    print("layout",id,layout.width,layout.height)
    print("wrapWidth",id,layout.wrapWidth)
    for _,key in ipairs(layout.keys) do
        if id~="tartarus" or key.id:match("^K%d+$") or key.id=="THUMB" then
            print("key",id,key.id,H.ui.keyBand(key.id) or "Cocoa",key.x,key.y,key.w,key.h)
        end
    end
end
local pad=H.layouts.tartarus
print("layout","palm",pad.width,pad.height+pad.palmHeight)
for _,palette in ipairs(H.ui.themeOrder) do
    print("wrapper",palette.artwork,palette.bare,unpack(palette.wrapperInk))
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

def bean_samples(image, center, size):
    # Sample the interiors of both tilted lobes and the paper just outside each.
    # Avoid the center crease, bevel and palm-rest grip flutes.
    cx,cy=center
    angle=math.radians(28)
    def sample(x,y):
        px=round(36*(cx+size*(x*math.cos(angle)-y*math.sin(angle)))-.5)
        py=round(36*(cy+size*(x*math.sin(angle)+y*math.cos(angle)))-.5)
        return luminance(image.getpixel((px,py)))
    for side in (-1,1):
        for y in (-.14,0,.14):
            ink=median(sample(side*x,y) for x in (.12,.15,.18))
            paper=median(sample(side*x,y) for x in (.39,.44,.49))
            yield ink,paper

def check_wrapper_stamps(flavors,dimensions):
    for flavor,_ in flavors:
        for layout in ("ansi","left","right","palm"):
            w,h=dimensions[layout]
            palm=layout=="palm"
            name=flavor+("TartarusPalm" if palm else layouts[layout])
            with Image.open(ROOT/"Media"/(name+".tga")) as raw:
                image=raw.convert("RGB").resize((round(w*36),round(h*36)),Image.Resampling.LANCZOS)
            center,size=((3.04,6.70),.84) if palm else ((.62,h-.621),.56)
            samples=list(bean_samples(image,center,size))
            if layout=="ansi":
                # Classify the actual paper in one consistent lighting setup.
                # Keyboard halves and palm rests must use the same print.
                light_paper=median(paper for _,paper in samples)>=.15
            for ink,paper in samples:
                assert (ink<paper)==light_paper, f"{name} bean has the wrong ink for its wrapper"
                minimum=3 if light_paper else 2
                contrast=ratio(ink,paper)
                assert contrast>=minimum, f"{name} bean has only {contrast:.2f}:1 local contrast"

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
                chocolate=raw.convert("RGBA").resize(size,Image.Resampling.LANCZOS)
            with Image.open(ROOT/"Media"/(flavor+layouts[layout]+"Down.tga")) as raw:
                press_mask=raw.getchannel("A").resize(size,Image.Resampling.LANCZOS)
            # Across the number row the silver tear should run in the narrow
            # gap just before the real key, covering the decorative square.
            number_y=min(first_by_row)
            first_key=first_by_row[number_y]
            for offset in (.17,.35,.53,.71,.86):
                py=round(36*(number_y+offset))
                rim=[wrapped.getpixel((px,py))[:3] for px in
                     range(round(36*(first_key-.13)),round(36*(first_key-.04))+1)]
                assert any(min(rgb)>140 and max(rgb)-min(rgb)<34 for rgb in rim), f"{flavor}/{layout} exposes the top decorative square"
            difference=ImageChops.difference(wrapped.convert("RGB"),chocolate.convert("RGB"))
            bare_alpha=chocolate.getchannel("A")
            for y,x in first_by_row.items():
                # The bare slab starts just outside the first usable key in each row.
                # Probe across the row height so even a partial decorative square fails.
                for dy in (.20,.50,.80):
                    scan=round(36*(y+dy))
                    empty=bare_alpha.crop((0,scan,round(36*(x-.24)),scan+1))
                    assert empty.getextrema()[1]<=5, f"{flavor}/{layout} extra bare chocolate on row {y}"
                    assert bare_alpha.getpixel((round(36*(x-.09)),scan))>=250, f"{flavor}/{layout} missing bare key rim"
                px,py=round(36*(x-.43)),round(36*(y+.63))
                patch=(px-1,py-1,px+2,py+2)
                assert wrapped.getchannel("A").crop(patch).getextrema()[0]>=250, f"{flavor}/{layout} detached wrapper"
                assert max(ImageStat.Stat(difference.crop(patch)).mean)>10, f"{flavor}/{layout} missing wrapper beside row {y}"
                # The decorative squares must never enter the active key’s press overlay.
                tip_x=round(36*(x-.15))
                assert press_mask.crop((tip_x-1,py-1,tip_x+2,py+2)).getextrema()[1]<=5, f"{flavor}/{layout} decorative key presses"

def check_wrapper_headers(inks,columns):
    for flavor, ink in inks.items():
        with Image.open(ROOT/"Media"/(flavor+"WrapperHeader.tga")) as image:
            assert image.size==(1024,256)
            for col in range(columns):
                x=round(96+800*(col+.5)/columns)
                # The title and lock are printed in the upper field. The
                # lower strip must expose a foil lip and actual chocolate.
                for dx in (-22,0,22):
                    for y in (24,48,65):
                        pixel=image.getpixel((x+dx,y))
                        assert pixel[3]==255 and ratio(luminance(ink),luminance(pixel[:3]))>=4.5, (flavor,"paper ink")
                strip=[image.getpixel((x,y)) for y in range(75,126)]
                assert any(min(p[:3])>145 and max(p[:3])-min(p[:3])<=15 for p in strip), (flavor,"foil")
                assert strip[-1][3]>230 and strip[-1][:3]!=image.getpixel((x,45))[:3], (flavor,"molded square")
            # The right-hand lock is printed over the added chocolate columns.
            for x in (832,849,867,886):
                for y in (28,48,62):
                    assert ratio(luminance(ink),luminance(image.getpixel((x,y))[:3]))>=4.5, (flavor,"right lock ink")
            # The Tartarus header follows the sloping keypad and stops before the thumb.
            assert image.getpixel((90,158))[3]==255 and image.getpixel((820,158))[3]==0
            for x in range(90,680,38):
                assert ratio(luminance(ink),luminance(image.getpixel((x,156))[:3]))>=4.5, (flavor,"pad ink")


def check_docking(flavors, dimensions, keys, wrap_widths):
    for flavor,bare_flavor in flavors:
        for device,name in layouts.items():
            width,height=dimensions[device]
            with Image.open(ROOT/"Media"/(flavor+name+"Ends.tga")) as atlas:
                alpha=atlas.getchannel("A")
                exterior=atlas.convert("RGB")
            cw,ch=alpha.width//2,alpha.height//2
            split=width/2
            wrap_width=wrap_widths[device]
            def sample(cell,x,y):
                if cell==0: u=x/split
                elif cell==3: u=x/wrap_width
                else: u=(x-split)/(wrap_width-split)
                return alpha.getpixel(((cell%2)*cw+int(cw*u),(cell//2)*ch+int(ch*y/height)))
            if device=="tartarus":
                assert sample(1,width+.05,height*.45)>210
                continue
            pitch=sum(k[3]==keys[device][0][3] for k in keys[device])
            with Image.open(ROOT/"Media"/(flavor+name+".tga")) as wrapped:
                original=wrapped.convert("RGB")
                if device=="left":
                    native=wrapped.resize((round(width*80),round(height*80)),Image.Resampling.LANCZOS)
                    shell=Image.new("RGBA",(round(wrap_width*80),native.height))
                    shell.paste(native.transpose(Image.Transpose.ROTATE_180),(shell.width-native.width,0))
                    opposite=shell.crop((round(native.width/2),0,shell.width,shell.height))
                    opposite=opposite.resize((cw,ch),Image.Resampling.LANCZOS).convert("RGB")
            with Image.open(ROOT/"Media"/(bare_flavor+name+".tga")) as raw:
                # Compare the same rendered key after the end atlas's two resolution changes.
                native=raw.resize((round(width*80),round(height*80)),Image.Resampling.LANCZOS)
                native_keys=native.crop((round(native.width/2),0,round(wrap_width*80),native.height))
                native_keys=native_keys.resize((cw,ch),Image.Resampling.LANCZOS).convert("RGB")
            with Image.open(ROOT/"Media"/(bare_flavor+layouts["ansi"]+".tga")) as raw:
                full_mold=raw.convert("RGB")
            full_w,full_h=dimensions["ansi"]
            def right_rgb(x,y):
                return exterior.getpixel((int(cw*(x-split)/(wrap_width-split)),ch+int(ch*y/height)))
            def original_rgb(x,y):
                return original.getpixel((int(original.width*x/width),int(original.height*y/height)))
            # The bean and broad fold sit at the upper right, opposite the lower-left stamp.
            # Compare the stamp on every device. Straight cuffs also retain the
            # original paper all the way down. The right-hand cuff steps inward.
            probes=[(.48,3.92),(.62,3.70),(.72,3.86)]
            if device!="right": probes.extend(((.20,.38),(.23,1.55),(.28,2.49)))
            for x,y in probes:
                # Average a small patch so the antialiased stamp edge survives atlas resampling.
                offsets=(-.035,0,.035)
                pairs=[(original_rgb(x+dx,y+dy),right_rgb(wrap_width-x-dx,height-y-dy))
                       for dx in offsets for dy in offsets]
                error=max(abs(sum(left[i]-right[i] for left,right in pairs))/len(pairs) for i in range(3))
                assert error<18, (flavor,device,"mirrored sleeve",x,y,error)

            row_positions=sorted({k[3] for k in keys[device]})
            for index,y in enumerate(row_positions):
                row=[k for k in keys[device] if k[3]==y]
                start=min(k[2] for k in row)-.0325
                end=start+pitch
                mid=y+.48
                assert sample(0,start-.06,mid)<20 and sample(0,start+.06,mid)>230, (flavor,device,"left join")
                assert sample(1,end-.06,mid)>230 and sample(1,end+.06,mid)<20, (flavor,device,"right join")
                actual=start+len(row)
                # The last playable key still uses its original mold. Past it,
                # visible full decorative cells repeat the actual flavor artwork.
                inset=pitch-len(row) if device=="right" else 0
                edge=wrap_width-inset
                assert sample(2,edge-.14,y+.76)>240, (flavor,device,"short wrapper row")
                if inset:
                    assert sample(2,edge+.10,y+.76)<20, (flavor,device,"space beyond wrapper",y)
                if device=="right":
                    # Less than one decorative cap separates the last key from the
                    # foil even on the short L and M rows. At this point we should
                    # see the wrapper or open space, never another chocolate square.
                    tip=actual+.82
                    ky=y+.74
                    if tip>edge:
                        assert sample(2,tip,ky)<20,(flavor,"extra chocolate past last cap",y)
                    else:
                        # At the lower part of the row the cuff has cleared the
                        # preceding cap. Sample its corresponding printed spot.
                        pairs=[(right_rgb(tip+dx,ky+dy),original_rgb(edge-tip-dx,height-ky-dy))
                               for dx in (-.025,0,.025) for dy in (-.025,0,.025)]
                        error=max(abs(sum(a[c]-b[c] for a,b in pairs))/len(pairs) for c in range(3))
                        assert error<20,(flavor,"foil too far from last key",y,error)
                if device=="left":
                    # Compare the entire decorative strip with the opposite sleeve, including
                    # the exposed bevels near the last key. Skip the resampled row boundaries.
                    x0=int(cw*(actual+.10-split)/(wrap_width-split))
                    y0=int(ch*(y+.10)/height); y1=int(ch*(y+.84)/height)
                    shown=exterior.crop((x0,ch+y0,cw,ch+y1))
                    reference=opposite.crop((x0,y0,cw,y1))
                    assert shown.tobytes()==reference.tobytes(),(flavor,"asymmetric sleeve fragments",y)
                for dx in ((.18,.47,.77,.92) if device=="right" else (.18,.47,.77)):
                    x=actual-1+dx
                    if x<split: continue  # The original left texture draws this part.
                    for ky in ((y+.08,mid,y+.86) if device=="right" else (mid,)):
                        expected=native_keys.getpixel((int(cw*(x-split)/(wrap_width-split)),int(ch*ky/height)))
                        delta=max(abs(a-b) for a,b in zip(right_rgb(x,ky),expected))
                        assert delta<=(2 if dx==.92 else 0),(flavor,device,"last playable key",ky,x,delta)
                x=actual+.47
                reverse_y=row_positions[-1-index]
                cuff_start=min(k[2] for k in keys[device] if k[3]==reverse_y)-.0325
                if x<edge-cuff_start-.05:
                    sx=start+1.47
                    expected=full_mold.getpixel((int(full_mold.width*sx/full_w),int(full_mold.height*mid/full_h)))
                    color=right_rgb(x,mid)
                    assert max(abs(a-b) for a,b in zip(color,expected))<22,(flavor,device,"decorative square",y)
                for _,_,x,_,kw,kh in row:
                    assert sample(3,x+kw/2,y+kh/2)==0, (flavor,device,"wrapper covers a key")
            for bottom,band in ((False,range(13)),(True,range(ch-13,ch))):
                end_x=edge if bottom else wrap_width
                for fraction in (.24,.47,.60):
                    col=cw+int(cw*fraction*end_x/wrap_width)
                    assert max(alpha.getpixel((col,ch+j)) for j in band)>120, (flavor,device,"hem")
                if bottom and device=="right":
                    col=cw+int(cw*(end_x+.18)/wrap_width)
                    assert max(alpha.getpixel((col,ch+j)) for j in band)<20,(flavor,device,"hem over empty space")

def check():
    dimensions, keys, flavors = {}, {}, {}
    wrap_widths = {}
    wrappers = []
    wrapper_inks = {}
    catalog = subprocess.check_output(["lua5.1", "-"], input=source, cwd=ROOT, text=True)
    for line in catalog.splitlines():
        kind, name, *rest = line.split()
        if kind == "layout":
            dimensions[name] = tuple(float(n) for n in rest)
        elif kind == "wrapWidth":
            wrap_widths[name]=float(rest[0])
        elif kind == "wrapper":
            wrappers.append((name,rest[0]))
            wrapper_inks[name] = tuple(round(255*float(v)) for v in rest[1:])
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
    check_wrapper_headers(wrapper_inks,round(wrap_widths["ansi"]-2*(keys["ansi"][0][2]-.0325)))
    check_docking(wrappers,dimensions,keys,wrap_widths)
    check_keyboard_wrapper(wrappers,dimensions,keys)
    check_wrapper_stamps(wrappers,dimensions)
    check_marshmallow_press()
    check_espresso_press()
    print("Verified printed wrapper ink, exposed decorative squares, the interlocking row seams, right cuffs, wrapper hems, trimmed bare keyboard edges, covered top square, continuous sleeve, bean contrast, clear legend fields, pressed-state contrast, Neapolitan bands, S'mores compression and Espresso crema.")

if __name__ == "__main__":
    check()
