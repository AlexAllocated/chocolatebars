"""Bake V2 Pro molds. All physical coordinates come from the playable layout."""
import subprocess
from PIL import Image, ImageDraw
from bar_edges import catalog
from blp import blp
from peel_backing import fracture_masks
from tartarus_sampler import (ROOT, MEDIA, LANCZOS, blend, bonbon_cup, pack_body, put,
                              px, read, sampler_cocoa, sampler_ends, wrapper_stock)


def geometry():
    code = """local H={}; assert(loadfile("Features/Devices/Layouts.lua"))("chocolatebars", H)
local d=H.layouts.tartarusV2Pro
print(d.width,d.height,d.refill.width,H.samplerCuff,unpack(H.samplerInset))
for _,k in ipairs(d.keys) do print(k.id,k.cut or "-",k.row or 0,k.x,k.y,k.w,k.h) end"""
    header, *lines = subprocess.check_output(["lua5.1", "-"], input=code, cwd=ROOT, text=True).splitlines()
    width, height, fingers, cuff, *insets = map(float, header.split())
    keys, cuts, rows = {}, {}, {}
    for line in lines:
        key, cut, row, *bounds = line.split()
        keys[key] = tuple(map(float, bounds))
        rows[key] = int(row)
        if cut != "-":
            cuts[key] = cut
    return width, height, fingers, cuff, insets, keys, cuts, rows


def chamfer(image, cut, width=256, height=128):
    """Follow the two different diagonal edges, leaving the left edge square.
    The same profile is used on the face, travel, masks and status artwork.
    Preserve the rolled bevel at both ends by stretching only the middle.
    """
    start, end = {"Shoulder": (.44, .66), "Slope": (.065, .46)}[cut]
    source = image.width
    mesh = []
    for y in range(height):
        t = max(0, ((y+.5)/height-start)/(1-start))
        span = round(width*(1-t*(1-end)))
        edge = min(round(height*.28), span//3)
        sy, ey = y*image.height/height, (y+1)*image.height/height
        # Three slices preserve the thickness of highlights at any width.
        for x0,x1,u,v in ((0,edge,0,.28),(edge,span-edge,.28,.72),(span-edge,span,.72,1)):
            a,b = u*source,v*source
            mesh.append(((x0,y,x1,y+1), (a,sy,a,ey,b,ey,b,sy)))
    return image.transform((width,height), Image.Transform.MESH, mesh, Image.Resampling.BILINEAR)


# The wing belongs to the key. Give it its own bevel and inset the original
# confection on the broad end. A scallop or a heart has to retain both lobes.
def medallion(cap, mask, cut, cocoa, suffix):
    stain = cap.getpixel((64,64))[:3]
    glaze = blend(cocoa,stain,.42)
    edge = blend(glaze,(25,9,4),.6)
    light = blend(glaze,(255,222,190),.32)
    blank = read("ChocolateKeycap"+suffix+".tga")
    mold = chamfer(blank,cut)
    red = mold.getchannel('R')
    plate = Image.merge('RGBA',[
        red.point(lambda r: round(a+(b-a)*min(1,r/97))) for a,b in zip(edge,glaze)
    ]+[mold.getchannel('A')])
    # Parallel ridges in the same glaze follow the direction of the cut.
    draw=ImageDraw.Draw(plate)
    dx=28 if cut=="Shoulder" else 0
    for x in (151,171,191):
        a=x+dx
        y=35+(191-x)*.31
        draw.line((a,y,a-25,y+20),fill=light,width=4)
        draw.line((a-2,y-3,a-27,y+17),fill=edge,width=4)
    pip=cap.copy()
    pip.putalpha(mask.getchannel("A"))
    center=83 if cut=="Shoulder" else 70
    plate.alpha_composite(pip.resize((124,128),LANCZOS),(center-62,0))
    return plate


def mold_styles():
    code = """local H={}; assert(loadfile("Features/Devices/Layouts.lua"))("chocolatebars",H)
for flavor,style in pairs(H.v2ProMolds) do print(flavor,style) end"""
    lines = subprocess.check_output(["lua5.1", "-"], input=code, cwd=ROOT, text=True).splitlines()
    return dict(line.split() for line in lines)


def feedback(flavor, cut):
    source = read(flavor+"KeyRims.tga")
    sheet = Image.new("RGBA",(1024,128))
    for row in range(2):
        for cell in range(5):
            x,y = cell*64,row*64
            rim = chamfer(source.crop((x,y,x+64,y+64)),cut,128,64)
            sheet.paste(rim,(cell*128,y))
    blp(MEDIA/(flavor+"SamplerV2Pro"+cut+"KeyRims.blp"),sheet)


def bake(flavor, bare, layout, style):
    width,height,fingers,cuff,insets,keys,cuts,rows = layout
    cocoa = sampler_cocoa(bare)
    stock = wrapper_stock(flavor)
    paper = stock.getpixel((stock.width//2,stock.height//2))[:3]
    stem = flavor+"SamplerV2Pro"
    board = Image.new("RGBA",(px(width),px(height)))
    pack_body(board,0,fingers,height,cocoa)
    pack_body(board,fingers,width,height,cocoa)
    x,y,w,h = keys["K31"]
    cup,at = bonbon_cup(x+w/2,y+h/2,1.475,paper,cocoa)
    board.alpha_composite(cup,at)
    blp(MEDIA/(stem+"Backing.blp"),board.resize((512,256),LANCZOS))
    sampler_ends(flavor,stock,cocoa,cuff,insets,height,keys,fingers,rows=5,name="SamplerV2Pro")
    own_rims = style is None or flavor == "Chocolate"
    if own_rims:
        for cut in cuts.values():
            feedback(flavor,cut)
    for suffix in ("","Down"):
        full = board.copy()
        cap = read(flavor+"Keycap"+suffix+".tga")
        mask = read(flavor+"SlotMask"+suffix+".tga")
        bands = {}
        if flavor == "Neapolitan":
            bands[1] = read(flavor+"StrawberryKeycap"+suffix+".tga")
            bands[2] = bands[3] = read(flavor+"VanillaKeycap"+suffix+".tga")
        for key, bounds in keys.items():
            face = bands.get(rows[key],cap)
            if key in cuts:
                cut = cuts[key]
                if style == "inlay":
                    face = medallion(face,mask,cut,cocoa,suffix)
                else:
                    face = chamfer(face,cut)
                blp(MEDIA/(stem+cut+"Keycap"+suffix+".blp"),face)
                if own_rims:
                    blp(MEDIA/(stem+cut+"SlotMask"+suffix+".blp"),chamfer(mask,cut))
            put(full,face,*bounds)
        blp(MEDIA/(stem+suffix+".blp"),full.resize((1024,512),LANCZOS))


def bake_all():
    flavors,devices = catalog(legacy=False)
    layout = geometry()
    fracture_masks("SamplerV2Pro",devices["tartarusV2Pro"],layout[2],layout[5])
    styles = mold_styles()
    for flavor,bare in flavors.items():
        bake(flavor,bare,layout,styles.get(flavor))
    print(f"Baked V2 Pro finger and thumb bars for {len(flavors)} flavors.")


if __name__ == "__main__":
    bake_all()
