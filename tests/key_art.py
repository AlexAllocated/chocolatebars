"""Check the rendered chocolate, wrapper and lettering at the HUD’s native key size."""
from io import BytesIO
import math
import re
import subprocess
import sys
from statistics import median
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps, ImageStat

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"scripts"))
from runtime_art import runtime_bytes
from wrapper_outline import PEPPERMINT_FREQUENCY, keyboard_lip, keyboard_paper_edge
layouts = {"ansi": "TypingKeysFull", "left": "TypingKeysLeft", "right": "TypingKeysLeft", "tartarus": "TartarusV2"}
source = """
local H={}
assert(loadfile("Features/Devices/Layouts.lua"))("chocolatebars",H)
assert(loadfile("scripts/legacy_tartarus.lua"))("chocolatebars",H)
assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H)
for id,layout in pairs(H.layouts) do
    print("layout",id,layout.width,layout.height)
    print("wrapWidth",id,layout.wrapWidth)
    for _,key in ipairs(layout.keys) do
        if id~="tartarus" or key.id:match("^K%d+$") or key.id=="THUMB" then
            print("key",id,key.id,H.ui.keyBand(key.id) or "Cocoa",key.x,key.y,key.w,key.h)
        end
    end
end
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

def feedback_colors():
    catalog = """
local H={}
assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H)
for _,p in ipairs(H.ui.themeOrder) do
    for _,role in ipairs({"queueInk","procInk","hudMuted","resourceInk","warningInk"}) do
        print(p.artwork,role,unpack(p[role]))
    end
end
"""
    colors = {}
    for row in subprocess.check_output(["lua5.1","-"],input=catalog,text=True,cwd=ROOT).splitlines():
        flavor,role,*rgb = row.split()
        colors.setdefault(flavor,{})[role] = tuple(round(float(channel)*255) for channel in rgb)
    return colors

def tint_feedback(sprite,rgb):
    return ImageChops.multiply(sprite,Image.new("RGBA",sprite.size,(*rgb,255)))

def check_antialiased_alpha(image, name):
    # A smooth outline has multiple levels of partial coverage, including at
    # the diagonal tips. A binary alpha mask makes the edge jump as bars scale.
    levels=image.getchannel("A").histogram()[32:224]
    assert sum(levels)>=12 and sum(n>0 for n in levels)>=8,(name,"hard pixel edges")


def check_feedback_ink(flavors):
    colors = feedback_colors()
    assert len({p["queueInk"] for p in colors.values()}) == len(flavors)
    roles = ("queueInk","procInk","procInk","procInk","hudMuted","resourceInk","warningInk","warningInk")
    with Image.open(ROOT/"Media"/"CombatMarks.tga") as tex:
        marks = [tex.crop((i*32,0,(i+1)*32,32)) for i in range(8)]
        for i,mark in enumerate(marks):
            check_antialiased_alpha(mark,("combat mark",i))
    with Image.open(ROOT/"Media/WrapperSeal.tga") as ring:
        check_antialiased_alpha(ring,"wrapper control ring")
    with Image.open(ROOT/"Media/Directions.tga") as arrows:
        for i in range(8):
            x,y=i%4*64,i//4*64
            check_antialiased_alpha(arrows.crop((x,y,x+64,y+64)),("movement arrow",i))
    outlines = {}
    for flavor, _ in flavors:
        with Image.open(ROOT/"Media"/(flavor+"KeyRims.tga")) as tex:
            assert tex.size == (512,128)
            for row, pressed in enumerate(("","Down")):
                rims = [tex.crop((i*64,row*64,(i+1)*64,(row+1)*64)) for i in range(5)]
                for rim in rims:
                    assert rim.getpixel((32,32))[3] == 0 and rim.getbbox(), (flavor,pressed,"covered or missing cue")
                if not pressed:
                    outlines[flavor] = rims[0].getchannel("A")
                with Image.open(ROOT/"Media"/(flavor+"Keycap"+pressed+".tga")) as tex_cap:
                    cap = tex_cap.convert("RGBA")
                with Image.open(ROOT/"Media"/(flavor+"SlotMask"+pressed+".tga")) as slot:
                    assert slot.size == cap.size and slot.mode == "RGBA"
                    assert slot.getextrema()[:3] == ((255,255),)*3  # WoW tints the swipe itself.
                    alpha = slot.getchannel("A")
                if flavor=="ChocolateCherry" and not pressed:
                    for pt in ((5,116),(64,9)):  # outside the heart and inside its cleft
                        assert cap.getpixel(pt)[3]>200 and alpha.getpixel(pt)<5
                    assert alpha.getpixel((38,12))==alpha.getpixel((64,64))==255
                # Every resting rim follows the boundary of the clipped chocolate.
                # Pad first to include flat edges that end exactly on a cell boundary.
                inside = alpha.resize((64,64),Image.Resampling.LANCZOS).point(lambda v: 255 if v>=128 else 0)
                padded = ImageOps.expand(inside,4).filter(ImageFilter.MinFilter(5)).crop((4,4,68,68))
                boundary = ImageChops.subtract(inside,padded)
                near_rim = rims[4].getchannel("A").filter(ImageFilter.MaxFilter(9)).point(lambda v: 255 if v>=48 else 0)
                assert not ImageChops.subtract(boundary,near_rim).getbbox(),(flavor,pressed,"slot outline")
                cap.putalpha(ImageChops.multiply(cap.getchannel("A"),alpha))
                for side in (17,34,51):
                    key = cap.resize((side,side), Image.Resampling.BILINEAR)
                    queue = tint_feedback(rims[0],colors[flavor]["queueInk"]).resize(key.size, Image.Resampling.BILINEAR)
                    result = Image.alpha_composite(key,queue)
                    for turn in range(4):
                        # Start at the actual contour, including the cleft of
                        # a heart or the recessed sides of a depressed key.
                        x = side//2
                        start = next(y for y in range(side//2) if queue.getpixel((x,y))[3]>=75)
                        line = [luminance(result.getpixel((x,y))[:3]) for y in range(start,min(side,start+max(4,side//5)))]
                        assert ratio(max(line),min(line)) >= 3, (flavor,pressed,side,turn,"indistinct queue outline")
                        result = result.transpose(Image.Transpose.ROTATE_90)
                        queue = queue.transpose(Image.Transpose.ROTATE_90)
    assert len({a.tobytes() for a in outlines.values()}) >= 14, "Flavor silhouettes collapsed to one mold"
    def span(flavor,y):
        ink = outlines[flavor]
        xs = [x for x in range(64) if ink.getpixel((x,y))>100]
        return max(xs)-min(xs)
    # Witness points on the exterior, independent of the icon masks.
    assert span("Chocolate",54)>58 and span("ChocolateCherry",54)<24
    assert outlines["ChocolateCherry"].getpixel((32,4))<12
    assert span("Espresso",4)<50 and span("Espresso",32)>58
    assert outlines["WhiteChocolate"].getpixel((60,4))<12
    for flavor,palette in colors.items():
        for side in (17,34,51):
            for sprite,role in zip(marks,roles):
                mark = tint_feedback(sprite,palette[role]).resize((round(side*.34),)*2, Image.Resampling.BILINEAR)
                for ground in ("white","#151015","#e7b579"):
                    rendered = Image.alpha_composite(Image.new("RGBA",mark.size,ground),mark)
                    pixels = [luminance(rendered.getpixel((x,y))[:3]) for x in range(mark.width)
                              for y in range(mark.height) if mark.getpixel((x,y))[3]>=225]
                    assert pixels and ratio(max(pixels),min(pixels)) >= 3, (flavor,role,side,ground,"indistinct status mark")

def check_action_masks():
    catalog="""
local H={}
assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H)
assert(loadfile("UI/Components/ActionFaces.lua"))("chocolatebars",H)
for _,p in ipairs(H.ui.themeOrder) do
    for _,suffix in ipairs({"","Down"}) do
        local shape=H.actionFaces[p.artwork..suffix] or H.actionFaces[p.artwork]
        print(p.artwork,suffix=="" and "Up" or suffix,shape.texture,shape.span,shape.x,shape.y,shape.glyphScale,shape.glyphY)
    end
end
"""
    rows=subprocess.check_output(["lua5.1","-"],input=catalog,text=True,cwd=ROOT).splitlines()
    glyphs={}
    for atlas in ("Bindings","Directions"):
        with Image.open(ROOT/"Media"/(atlas+".tga")) as tex:
            ink=tex.getchannel("A")
        glyphs[atlas]=Image.new("L",(64,64))
        for x in range(0,tex.width,64):
            for y in range(0,tex.height,64):
                glyphs[atlas]=ImageChops.lighter(glyphs[atlas],ink.crop((x,y,x+64,y+64)))
    for row in rows:
        flavor,state,name,*box=row.split()
        span,cx,cy,glyph_scale,glyph_y=map(float,box)
        assert 0.5 < span < 0.9 and max(abs(cx),abs(cy))+span/2 < 0.5, row
        with Image.open(ROOT/"Media"/(name+".tga")) as tex:
            alpha=tex.getchannel("A")
        with Image.open(ROOT/"Media"/(name+"Border.tga")) as tex:
            border=tex.getchannel("A")
        assert alpha.size==border.size==(64,64)
        assert alpha.getpixel((32,32))==255 and border.getpixel((32,32))==0
        assert border.getextrema()[1]==255 and alpha.getpixel((0,0))<12
        # No solid stroke of any shipped atlas glyph may land on the bevel.
        for atlas,ink in glyphs.items():
            side=64 if atlas=="Directions" else round(64*glyph_scale)
            top=0 if atlas=="Directions" else round((64-side)/2-64*glyph_y)
            left=(64-side)//2
            strokes=ink.resize((side,side),Image.Resampling.LANCZOS).point(lambda v: 255 if v>=72 else 0)
            usable=alpha.crop((left,top,left+side,top+side)).point(lambda v: 255 if v>=150 else 0)
            assert not ImageChops.subtract(strokes,usable).getbbox(), (flavor,atlas,"cropped glyph")
        if flavor=="WhiteChocolate":
            assert alpha.getpixel((60,4))<12 and alpha.getpixel((5,5))>220  # hand-cut corner
        elif flavor=="ChocolateCherry":
            assert alpha.getpixel((32,3))<12 and alpha.getpixel((20,7))>220  # heart cleft
        elif flavor=="Pretzel":
            assert alpha.getpixel((5,58))<12 and alpha.getpixel((6,32))>220  # toasted corner
        elif flavor=="Brownie":
            # Even a fully opaque spell must leave a visible cheesecake ribbon.
            down=state=="Down"; scale=.92 if down else 1
            side=round(36*span*scale)
            mask=Image.new("L",(36,36))
            left=round(18+cx*36*scale-side/2)
            top=round(18-cy*36*scale+(36*.068 if down else 0)-side/2)
            mask.paste(alpha.resize((side,side),Image.Resampling.LANCZOS),(left,top))
            with Image.open(ROOT/"Media"/("BrownieKeycap"+("Down" if down else "")+".tga")) as tex:
                key=tex.convert("RGB").resize((36,36),Image.Resampling.LANCZOS)
            visible=0
            for y in range(36):
                for x in range(12):
                    r,g,b=key.getpixel((x,y))
                    if mask.getpixel((x,y))<32 and r>157 and g>120 and b>84: visible+=1
            assert visible>=28, (flavor,state,"hidden cheesecake swirl",visible)

def check_ice_cream_press():
    # A quiet center alone is insufficient. Lost wafer perforations would
    # also pass the legend-contrast check, so count the vents on each row.
    for pose,rows in (("",(16,41,66,89)),("Down",(30,51,72,94))):
        with Image.open(ROOT/"Media"/f"IceCreamKeycap{pose}.tga") as image:
            for y,wanted in zip(rows,(4,2,2,4)):
                dark = "".join("x" if image.getpixel((x,y))[0]<65 else " " for x in range(12,116))
                assert len(re.findall("xxx+",dark))==wanted,(pose,y,"wafer vents")
            # The ice cream is visible below the biscuit at rest. Pressing
            # pushes some out behind the top edge as well.
            assert min(image.getpixel((64,115))[:3])>180
            assert (min(image.getpixel((64,9))[:3])>180)==bool(pose)

    # The Tartarus Pro shoulder (23) and slope (27) have their own molds.
    # Sample both the straight front and the diagonal in the Keycaps atlas.
    with Image.open(ROOT/"Media"/"IceCreamPieces.blp") as pieces:
        for key,cell in ((23,3),(27,5)):
            for pose,top in (("raised",0),("pressed",256)):
                for x in (24,60,94):
                    column = [pieces.getpixel((64*cell+x,top+y)) for y in range(26,64)]
                    cream = sum(min(r,g,b)>160 and a>200 for r,g,b,a in column)
                    assert cream>=4,(key,pose,x,"missing vanilla edge",cream)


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

    # The filling must spread at both sides of the compressed chocolate,
    # even after the HUD applies the slot mask. Check the two angled keys
    # against the actual molded silhouettes, especially the diagonal lip.
    sides=[]
    for pose in ("","Down"):
        with Image.open(ROOT/"Media"/("SmoresKeycap"+pose+".tga")) as im, \
             Image.open(ROOT/"Media"/("SmoresSlotMask"+pose+".tga")) as mask:
            sides.append([sum(im.getpixel((x,y))[2]>138 and mask.getpixel((x,y))[3]>220
                              for x in xs for y in range(37,87))
                          for xs in (range(19),range(109,128))])
        for cut in ("Shoulder","Slope"):
            base="SmoresSamplerV2Pro"+cut
            with Image.open(ROOT/"Media"/(base+"Keycap"+pose+".blp")) as cap, \
                 Image.open(ROOT/"Media"/(base+"SlotMask"+pose+".blp")) as mask:
                assert cap.getchannel("A").tobytes()==mask.getchannel("A").tobytes(),(cut,pose)
    assert all(down>up*1.6 for up,down in zip(*sides)),("marshmallow spread",sides)

def check_pretzel_press():
    # At HUD size the coating sits above the rim even on the downstroke.
    for cap in ("Keycap", "PadKey"):
        for state in ("", "Down"):
            with Image.open(ROOT/"Media"/("Pretzel"+cap+state+".tga")) as texture:
                key = texture.convert("RGB").resize((36,36),Image.Resampling.LANCZOS)
            corner = [key.getpixel((x,y)) for x in range(3,11) for y in range(26,36)]
            crust = sum(r>145 and r-g>28 and g-b>21 for r,g,b in corner)
            salt = sum(r>178 and g>157 and b>130 for r,g,b in corner)
            assert crust>=10 and salt>=1, (cap,state,"buried salted pretzel corner",crust,salt)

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

def cuff_print_areas():
    # Read the artwork rectangles from the actual HUD, including the narrower
    # keypad stock and the shared hand keyboard's staggered edge.
    probe = """
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
local function coordinates(mark,panel)
    local u1,u2,v1,v2=unpack(panel.texCoord)
    local du,dv=(u2-u1)/panel:GetWidth(),(v2-v1)/panel:GetHeight()
    local x=u1+(mark.point[4]-panel.point[4])*du
    local y=v1+(panel.point[5]-mark.point[5])*dv
    return table.concat({x,y,x+mark:GetWidth()*du,y+mark:GetHeight()*dv},",")
end
for _,id in ipairs({"ansi","left","right","tartarus","tartarusV2Pro"}) do
    H.changeDevice(id,"replace")
    for _,side in ipairs({"left","right"}) do
        H.db.barArtwork="wrapped"
        H.db.wrapSide=side
        assert(H.apply())
        local east=side=="right"
        for v in pairs(H.editMode.handles) do
            local stamp=east and v.rightStamp or v.leftStamp
            if v.root:IsShown() and stamp:IsShown() then
                local stock=east and v.endRight or (v.layout.rows and v.shell or v.cutLeft)
                local foil=v.sculpture[east and "crimpRight" or "crimpLeft"]
                print(id,side,v.layout.rows and "Jacket" or "SamplerThumbEnd",
                      stamp:GetWidth()/v.units,coordinates(stamp,stock),coordinates(stamp,foil))
            end
        end
    end
end
"""
    rows=subprocess.check_output(["lua5.1","-"],input=probe,text=True,cwd=ROOT).splitlines()
    assert len(rows)==10,rows
    return [row.split() for row in rows]


def material_sample(stock,uv,pixels):
    box=tuple(float(n)*size for n,size in zip(uv.split(","),stock.size*2))
    return stock.transform((pixels,pixels),Image.Transform.EXTENT,box,Image.Resampling.BILINEAR)


def check_wrapper_stamps(flavors,inks):
    areas=cuff_print_areas()
    silhouettes=set()
    for flavor,_ in flavors:
        with Image.open(ROOT/"Media"/(flavor+"WrapperStamp.tga")) as im:
            stamp=im.convert("RGBA")
        ink=inks[flavor]
        assert stamp.size==(128,128) and stamp.getchannel("A").getextrema()==(0,255)
        check_antialiased_alpha(stamp,(flavor,"sleeve print"))
        with Image.open(ROOT/"Media"/(flavor+"WrapperLabel.tga")) as label:
            assert label.size==(64,32)
            assert label.getpixel((48,16))==(*ink,255), (flavor,"active printer's mark")
            control_stock=label.getpixel((16,16))
            assert control_stock[3]==255 and ratio(luminance(control_stock[:3]),luminance(ink))>=7
        alpha=stamp.getchannel("A")
        silhouette=alpha.point(lambda a:255 if a>=150 else 0)
        box=silhouette.getbbox()
        assert 0<box[0]<box[2]<stamp.width and 0<box[1]<box[3]<stamp.height,(flavor,"clipped logo")
        assert box[2]-box[0]>=107 and box[3]-box[1]>=88,(flavor,"undersized logo")
        shape=silhouette.tobytes()
        assert shape not in silhouettes,(flavor,"duplicate logo")
        silhouettes.add(shape)
        # Check substantial ink colors in the actual package texture, without
        # counting nearly transparent edge pixels or anti-aliasing as colors.
        colors=stamp.getcolors(stamp.width*stamp.height)
        solid=[rgb[:3] for count,rgb in colors if count>=40 and rgb[3]==255]
        assert len(solid)>=5 and sum(max(rgb)-min(rgb)>=50 for rgb in solid)>=3,(flavor,"missing color plates")
        sheets={}
        for kind in ("Jacket","SamplerThumbEnd","GiltEnd"):
            with Image.open(ROOT/"Media"/(flavor+kind+".blp")) as sheet:
                sheets[kind]=sheet.convert("RGBA")
        for layout,end,stock,size,uv,trim in areas:
            pixels=round(float(size)*36)
            paper=material_sample(sheets[stock],uv,pixels)
            foil=material_sample(sheets["GiltEnd"],trim,pixels)
            # Keep the entire logo square clear, including alternate localizations.
            assert paper.getchannel("A").getextrema()[0]>=245,(flavor,layout,end,"tear")
            assert foil.getchannel("A").getextrema()[1]<110,(flavor,layout,end,"crimp")
            # Peppermint has diagonal stripes across the full print surface.
            if flavor!="PeppermintBark":
                assert max(hi-lo for lo,hi in paper.getextrema()[:3])<40,(flavor,layout,end,"fold")
            imprint=stamp.resize(paper.size,Image.Resampling.LANCZOS)
            printed=Image.alpha_composite(paper,imprint)
            # The light trap, dark outline and colored fills work together.
            # Count visible high-contrast ink on both light and dark cuffs.
            contrast=[ratio(luminance(printed.getpixel((x,y))[:3]),luminance(paper.getpixel((x,y))[:3]))
                      for y in range(pixels) for x in range(pixels) if imprint.getpixel((x,y))[3]>=200]
            assert sum(c>=3 for c in contrast)>=len(contrast)*.18,(flavor,layout,"logo contrast")
            assert not ImageChops.subtract(imprint.getchannel("A"),paper.getchannel("A")).point(
                lambda a:255 if a>45 else 0).getbbox(),(flavor,layout,"logo outside wrapper")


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
                # Chocolate follows the stagger. A folded card spans every row.
                start=first_key if flavor=="PeanutCups" else x
                for dy in (.20,.50,.80):
                    scan=round(36*(y+dy))
                    empty=bare_alpha.crop((0,scan,round(36*(start-.24)),scan+1))
                    assert empty.getextrema()[1]<=5, f"{flavor}/{layout} extra bare chocolate on row {y}"
                    assert bare_alpha.getpixel((round(36*(start-.09)),scan))>=250, f"{flavor}/{layout} missing bare key rim"
                    if flavor=="PeanutCups":
                        full=bare_alpha.crop((round(36*(start-.09)),scan,round(36*(width-.11)),scan+1))
                        assert full.getextrema()[0]>=250, (layout,y,"missing paperboard")
                px,py=round(36*(x-.43)),round(36*(y+.63))
                patch=(px-1,py-1,px+2,py+2)
                assert wrapped.getchannel("A").crop(patch).getextrema()[0]>=250, f"{flavor}/{layout} detached wrapper"
                assert max(ImageStat.Stat(difference.crop(patch)).mean)>10, f"{flavor}/{layout} missing wrapper beside row {y}"
                # The decorative squares must never enter the active key’s press overlay.
                tip_x=round(36*(x-.15))
                assert press_mask.crop((tip_x-1,py-1,tip_x+2,py+2)).getextrema()[1]<=5, f"{flavor}/{layout} decorative key presses"

def check_foil_roll():
    with Image.open(ROOT/"Media/FoilRollEnds.tga") as atlas:
        assert atlas.size==(512,128)
        plain=atlas.crop((0,64,512,128))
        # The middle protrudes past both shoulders of the curve at HUD size.
        alpha=plain.getchannel("A").point(lambda a: 255 if a>200 else 0)
        middle=alpha.crop((0,32,512,33)).getbbox()
        for y in (11,53):
            shoulder=alpha.crop((0,y,512,y+1)).getbbox()
            assert shoulder[0]-middle[0]>=10 and middle[2]-shoulder[2]>=10, "flat foil tip"
        # Across both tips the silver reflection continues uninterrupted.
        for x in (12,500):
            assert abs(luminance(plain.getpixel((x,32))[:3])-luminance(plain.getpixel((64,32))[:3]))<.04


def check_peppermint_header(wrap_widths,keys):
    first=keys["ansi"][0]
    seam=first[2]-.0325
    columns=wrap_widths["ansi"]-2*seam
    with Image.open(ROOT/"Media/PeppermintBarkWrapperHeaderEnds.tga") as atlas:
        def chroma(x,y):
            r,g,_,_=atlas.getpixel((x,y))
            return r-g
        def red(x,y):
            return chroma(x,y)>22
        # The candy stripe remains continuous through the names, with lighter
        # ink in the print line and full saturation along the wrapper fold.
        fold=max(chroma(x,12) for x in range(140,760))
        field=max(chroma(x,40) for x in range(140,760))
        assert 26<field<.6*fold, "peppermint lettering field"
        row=[red(x,40) for x in range(140,760)]
        assert sum(a!=b for a,b in zip(row,row[1:]))>=25, "solid peppermint header"
        # A stripe slopes left as it descends across the paper.
        aligned=sum(red(x,28)==red(x-11,61) for x in range(155,390))
        assert aligned>205, "peppermint stripe direction"
        for device,(flap_x,flap_y) in {"ansi":(896,0),"left":(0,256),"right":(0,256)}.items():
            end=10 if device=="ansi" else 5
            x=round(96+800*end/columns)-1
            matches=sum(red(x,y)==red(flap_x,flap_y+y) for y in range(12,76))
            assert matches>=50, f"broken peppermint stripe at {device} cuff"


def check_wrapper_headers(inks,columns):
    foils = {f:bytes.fromhex(tint) for f,tint in re.findall(r'artwork="(\w+)", foil="([a-f0-9]{6})"',(ROOT/"UI/Themes/Palettes.lua").read_text())}
    for flavor, ink in inks.items():
        foil=foils[flavor]
        def matches_metal(pixel):
            light=max(pixel[:3])/max(foil)
            return .63 < light < .96 and all(abs(c-light*f)<9 for c,f in zip(pixel,foil))
        with Image.open(ROOT/"Media"/(flavor+"WrapperHeaderEnds.tga")) as image:
            assert image.size==(1024,512)
            for col in range(int(columns)):
                x=round(96+800*(col+.5)/columns)
                # The title and lock are printed in the upper field. The
                # lower strip must expose a foil lip and actual chocolate.
                for dx in (-22,0,22):
                    for y in (24,48,65):
                        pixel=image.getpixel((x+dx,y))
                        assert pixel[3]==255 and ratio(luminance(ink),luminance(pixel[:3]))>=6, (flavor,"paper ink")
                strip=[image.getpixel((x,y)) for y in range(75,126)]
                assert any(matches_metal(p) for p in strip), (flavor,"foil")
                assert strip[-1][3]==0, (flavor,"paper must reveal molded shoulder")
                with Image.open(ROOT/"Media"/(flavor+"TabletCrown.blp")) as crown:
                    # Keyboard interior slices use the five central cells.
                    kx=round(1024*(.6475+3+(col%5)+.5-.47)/11.89)
                    ky=round(168*(125/128)/2.0675)
                    assert crown.getpixel((kx,ky))[3]>235, (flavor,"missing cast cell")
            # The open edge uncovers the top of the outer square. The rising
            # foil meets the original paper field one key farther in.
            for end,direction in ((0,1),(5,-1),(10,-1)):
                for distance,paper_y,bare_y in ((.12,None,8),(.52,25,70),(.9,60,None)):
                    x=round(96+800*(end+direction*distance)/columns)
                    if paper_y is not None:
                        assert image.getpixel((x,paper_y))==image.getpixel((x,256+paper_y)), (flavor,"torn paper field")
                    if bare_y is not None:
                        plain=image.getpixel((x,256+bare_y))
                        assert plain[3]==0 and image.getpixel((x,bare_y))[3]==255, (flavor,"clear view of exposed shoulder")
            # The right-hand lock is printed over the added chocolate columns.
            for x in (832,849,867,886):
                for y in (28,48,62):
                    assert ratio(luminance(ink),luminance(image.getpixel((x,y))[:3]))>=4.5, (flavor,"right lock ink")
            # The Tartarus header follows the sloping keypad and stops before the thumb.
            assert image.getpixel((90,158))[3]==255 and image.getpixel((820,158))[3]==0
            for x in range(90,680,38):
                assert ratio(luminance(ink),luminance(image.getpixel((x,156))[:3]))>=4.5, (flavor,"pad ink")


def check_join_coverage(alpha, split, wrap_width, height, pitch, flavor, device):
    # Render the facing atlas cells at the same pitch as the HUD. Inspect
    # the entire stair-step, including corners, in between physical pixels.
    cw,ch = alpha.width//2,alpha.height//2
    for scale,phase in ((22.5,.25),(36,0),(44,.5),(67.5,.75)):
        size = (round(2*scale),round((height-.4)*scale))
        def sample(origin,span,cell):
            sx,sy = cw/span,ch/height
            x,y = .25-phase/scale,.2-phase/scale
            transform = (sx/scale,0,cell*cw+(x-origin)*sx,0,sy/scale,y*sy)
            return alpha.transform(size,Image.Transform.AFFINE,transform,Image.Resampling.BILINEAR)
        left = sample(split-pitch,wrap_width-split,1)
        right = sample(0,split,0)
        exposed = ImageChops.multiply(ImageOps.invert(left),ImageOps.invert(right))
        assert exposed.getextrema()[1]==0, (flavor,device,"gap in snapped bars",scale,exposed.getbbox())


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
            check_join_coverage(alpha,split,wrap_width,height,pitch,flavor,device)
            with Image.open(ROOT/"Media"/(flavor+name+".tga")) as wrapped:
                original=wrapped.convert("RGB")
                if device in ("left","right"):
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
            # The silhouette turns half a turn, but the light still falls from
            # top to bottom. An integer print repeat compares like stock on Peppermint.
            gradients=[]
            for read in (original_rgb,lambda x,y:right_rgb(wrap_width-x,y)):
                deltas=[[],[],[]]
                for xx in range(14,42,2):
                    for yy in range(25,45,2):
                        x,y=xx/100,yy/100
                        upper,lower=read(x,y),read(x,y+4/PEPPERMINT_FREQUENCY[1])
                        for c in range(3):
                            deltas[c].append(upper[c]-lower[c])
                gradients.append([median(channel) for channel in deltas])
            assert min(gradients[1])>0 and max(abs(a-b) for a,b in zip(*gradients))<5,(flavor,device,"right paper gradient",gradients)
            if device in ("left","right"):
                # Exclude only the printed paper and its antialiased boundary
                # from the half-turn comparison of foil and broken chocolate.
                top=keys[device][0][3]-.179
                bottom=max(k[3]+k[5] for k in keys[device])+.179
                hem=keyboard_paper_edge(keyboard_lip(top,bottom,keys[device][0][2]))
                line=[(round(cw*(wrap_width-x-.07-split)/(wrap_width-split)),round(ch*(1-y/height))) for x,y in hem]
                nonpaper=Image.new("L",(cw,ch))
                ImageDraw.Draw(nonpaper).polygon([(0,0),(0,ch),(line[0][0],ch),*line,(line[-1][0],0)],fill=255)

            if device in ("left","right"):
                # Both halves use the third cuff on the shipped 3D jacket.
                # Check every outer key against the actual overlay, including
                # the semicolon and slash. Ignore only subpixel alpha noise.
                with Image.open(ROOT/"Media"/(flavor+"Jacket.blp")) as jacket:
                    cuff=jacket.getchannel("A").crop((512,0,768,256))
                for _,_,x,y,w,h in keys[device]:
                    edge=math.ceil((x+w-wrap_width+2.75)*256/2.75)
                    if edge>0:
                        top=round(y*255/(height+.38))
                        bottom=round((y+h)*255/(height+.38))
                        assert cuff.crop((0,top,edge,bottom+1)).getextrema()[1]<16, (flavor,device,"cuff overlaps key",x,y)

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
                assert sample(2,wrap_width-.12,mid)>240, (flavor,device,"short wrapper row")
                if device in ("left","right"):
                    # Compare the entire decorative strip with the opposite sleeve, including
                    # the exposed bevels near the last key. Skip the resampled row boundaries.
                    x0=int(cw*(actual+.10-split)/(wrap_width-split))
                    y0=int(ch*(y+.10)/height); y1=int(ch*(y+.84)/height)
                    shown=exterior.crop((x0,ch+y0,cw,ch+y1))
                    reference=opposite.crop((x0,y0,cw,y1))
                    mask=nonpaper.crop((x0,y0,cw,y1))
                    difference=ImageChops.difference(shown,reference)
                    error=Image.composite(difference,Image.new("RGB",shown.size),mask).getextrema()
                    # Filtering the newly lit paper into a neighboring foil texel may round a channel by one.
                    assert max(high for _,high in error)<=1,(flavor,"asymmetric foil or chocolate fragments",y,error)
                for dx in (.18,.47,.77):
                    x=actual-1+dx
                    if x<split: continue  # The original left texture draws this part.
                    expected=native_keys.getpixel((int(cw*(x-split)/(wrap_width-split)),int(ch*mid/height)))
                    assert right_rgb(x,mid)==expected,(flavor,device,"last playable key",y,x)
                x=actual+.47
                reverse_y=row_positions[-1-index]
                cuff_start=min(k[2] for k in keys[device] if k[3]==reverse_y)-.0325
                if x<wrap_width-cuff_start-.05:
                    sx=start+1.47
                    expected=full_mold.getpixel((int(full_mold.width*sx/full_w),int(full_mold.height*mid/full_h)))
                    color=right_rgb(x,mid)
                    assert max(abs(a-b) for a,b in zip(color,expected))<22,(flavor,device,"decorative square",y)
                for _,_,x,_,kw,kh in row:
                    assert sample(3,x+kw/2,y+kh/2)==0, (flavor,device,"wrapper covers a key")
            for edge in (range(13),range(ch-13,ch)):
                for u in (.24,.47,.60):
                    assert max(alpha.getpixel((cw+int(cw*u),ch+j)) for j in edge)>120, (flavor,device,"hem")

def check_release_hems():
    """Compare the packed sheets to the offline originals in decoded RGBA."""
    def check_region(original, packed, box, y):
        x, top, right, bottom = box
        assert original.crop(box).tobytes() == packed.crop((x, y, right, y + bottom - top)).tobytes(), (flavor, box, y)

    for path in (ROOT / "Media").glob("*WrapperHeaderEnds.tga"):
        flavor = path.name.removesuffix("WrapperHeaderEnds.tga")
        with Image.open(BytesIO(runtime_bytes(path))) as packed:
            with Image.open(path) as header:
                for top in (0, 248):
                    check_region(header, packed, (0, top, 1024, top + (136 if top == 0 else 144)), top)
            for hand, y in (("Left", 192),):
                with Image.open(path.with_name(flavor + "TypingKeys" + hand + "Ends.tga")) as source:
                    check_region(source, packed, (504, 252, 1024, 276), y)
                    check_region(source, packed, (504, 492, 1024, 512), y + 24)
        full = path.with_name(flavor + "TypingKeysFullEnds.tga")
        with Image.open(full) as source, Image.open(BytesIO(runtime_bytes(full))) as packed:
            check_region(source, packed, (504, 248, 1024, 512), 248)


def check():
    check_release_hems()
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
    assert {"WhiteChocolate","CookiesCream","PeanutButter","PeanutCups","MintChocolate","ChocolateOrange","ChocolateCherry",
            "Smores","Honeycomb","Ruby","Pistachio","Wafer","BirthdayCake","RedVelvet","Ube","Pretzel","Neapolitan","Espresso","PeppermintBark","Coconut","Brownie","Macadamia","IceCream"} <= {name for name,_ in flavors}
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
                if flavor=="CookiesCream":
                    # Include the corners where crumbs used to compete with binding icons.
                    travel = 2 if pressed else 0
                    values = [luminance(image.getpixel((x,y+travel))) for y in range(6,27) for x in range(7,29)]
                    assert ratio(max(values),min(values)) <= 1.25, f"{name} has a high-contrast mark on the cream face"
                if flavor=="Neapolitan":
                    band={"StrawberryKeycap":"Strawberry","VanillaKeycap":"Vanilla"}.get(basename,"Cocoa")
                    check_neapolitan_color(image,(18,19 if pressed else 17),band,name)
                check_face(image, (18,19 if pressed else 17), (36,36), light_band_inks if basename in ("StrawberryKeycap","VanillaKeycap") else base_inks, name)
    check_peppermint_header(wrap_widths,keys)
    check_wrapper_headers(wrapper_inks,(wrap_widths["ansi"]-2*(keys["ansi"][0][2]-.0325)))
    check_docking(wrappers,dimensions,keys,wrap_widths)
    check_keyboard_wrapper(wrappers,dimensions,keys)
    check_wrapper_stamps(wrappers,wrapper_inks)
    check_foil_roll()
    check_action_masks()
    check_feedback_ink(wrappers)
    check_ice_cream_press()
    check_marshmallow_press()
    check_pretzel_press()
    check_espresso_press()
    print("Verified printed wrapper ink, exposed decorative squares, the interlocking row seams, right cuffs, wrapper hems, trimmed bare keyboard edges, covered top square, continuous sleeve, illustrated candy logos and print contrast, clear legend fields, pressed-state contrast, Neapolitan bands, S'mores compression and Espresso crema.")

if __name__ == "__main__":
    check()
