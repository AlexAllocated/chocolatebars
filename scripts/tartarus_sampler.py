"""Bake the Tartarus tasting box from the flavor's actual molds, stock and approved inks."""
from functools import lru_cache
import math
from pathlib import Path
import subprocess

from PIL import Image, ImageChops, ImageDraw, ImageFilter
from bar_edges import catalog
from blp import blp

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Media"
UNIT = 100
LANCZOS = Image.Resampling.LANCZOS


def px(value):
    return round(value * UNIT)


def read(name):
    with Image.open(MEDIA / name) as image:
        return image.convert("RGBA")


def put(canvas, image, x, y, w, h):
    canvas.alpha_composite(image.resize((px(w), px(h)), LANCZOS), (px(x), px(y)))


def blend(a, b, t):
    return tuple(round(x + (y-x)*t) for x, y in zip(a[:3], b[:3]))


def swatch(canvas, point):
    return canvas.getpixel(tuple(px(v) for v in point))[:3]


def sampler_cocoa(bare):
    return swatch(read(bare+"TypingKeysLeft.tga").resize((620,435),LANCZOS),(.73,1.11))


def wrapper_stock(flavor):
    # The upper-left quarter is the loose sheet for an unsnapped bar.
    img = read(flavor+"PeelStockLeft.tga")
    return img.crop((0, 0, img.width//2, img.height//2))


def wafer(face, down):
    # Keep the flavor's cap at its native scale: the HUD masks spells against
    # this exact face. Only the thin exposed foot below it is wafer.
    size = 128
    img = Image.new("RGBA", (size,size))
    d = ImageDraw.Draw(img)
    cocoa = face.getpixel((face.width//2, face.height//2))[:3]
    crust = blend((145,89,44),cocoa,.27)
    edge = blend(crust,(247,215,158),.62)
    y = 107 if down else 108
    d.rounded_rectangle((15,y,112,123),radius=6,fill=blend(crust,(44,26,16),.48))
    d.rounded_rectangle((17,y,110,121),radius=5,fill=crust)
    for dy in (5,10):
        d.line((21,y+dy,106,y+dy),fill=edge,width=2)
    img.alpha_composite(face.resize((size,size),LANCZOS))
    return img


def wheel_channel(board, bounds, cocoa):
    x,y,w,_ = bounds["WU"]
    bottom = bounds["WD"][1]+bounds["WD"][3]
    d = ImageDraw.Draw(board)
    left,right = px(x-.085),px(x+w+.085)
    edge = blend(cocoa,(32,16,12),.52)
    d.rounded_rectangle((left,px(.09),right,px(bottom+.29)),radius=px(.14),
                        fill=blend(cocoa,(51,29,21),.31),outline=edge,width=2)


def bonbon_cup(cx, cy, radius, paper, chocolate):
    """Pleats alternate light and shadow around a scalloped confectioner's cup."""
    side = 2*px(radius)+1
    c = (side-1)/2
    img = Image.new("RGBA", (side,side))
    d = ImageDraw.Draw(img)
    def ring(angle, ratio):
        # A squarish paper cup gives each diagonal piece room for its spell.
        x,y = math.cos(angle),math.sin(angle)
        stretch = (abs(x)**2.25+abs(y)**2.25)**(-1/2.25)
        return c+c*ratio*x*stretch, c+c*ratio*y*stretch
    for i in range(96):
        a,b = i*math.tau/96,(i+1)*math.tau/96
        peak,trough = (.995,.958) if i%2==0 else (.958,.995)
        light = .70 if i%2==0 else .31
        d.polygon([ring(a,.80),ring(a,peak),ring(b,trough),ring(b,.80)],
                  fill=blend(paper,(255,233,189),light))
        d.line([ring(a,peak),ring(b,trough)], fill=blend(paper,(255,232,183),.78), width=2)
    d.polygon([ring(i*math.tau/96,.87) for i in range(96)],fill=blend(chocolate,(38,16,9),.68))
    # A scored truffle dome, divided into eight petals under the molded faces.
    for i in range(8):
        a=i*math.tau/8-math.pi/8
        for radius_step in range(98,25,-3):
            r=.88*radius_step/100
            angles=[a+.027+j*(math.pi/4-.054)/15 for j in range(16)]
            points=[ring(t,r) for t in angles]+[ring(t,.215) for t in reversed(angles)]
            glaze=.035+.16*(1-r)**.7+.035*math.cos(a+2.1)
            d.polygon(points,fill=blend(chocolate,(251,206,144),glaze))
    # The rosette's central pip is decorative, with a spiral of piped chocolate.
    pip=px(.24)
    d.ellipse((c-pip,c-pip,c+pip,c+pip),fill=blend(chocolate,(252,202,124),.45))
    d.ellipse((c-pip+3,c-pip+3,c+pip-3,c+pip-3),fill=chocolate)
    swirl=[]
    for n in range(100):
        a=n*.075; r=pip*(.77-.0065*n)
        swirl.append((c+r*math.cos(a),c+r*math.sin(a)))
    d.line(swirl,fill=blend(chocolate,(254,212,161),.7),width=3)
    return img, (px(cx)-round(c), px(cy)-round(c))


def sampler_geometry():
    lua = """local H={}; assert(loadfile('Features/Devices/Layouts.lua'))('chocolatebars',H)
print(H.refill.width,H.samplerCuff,unpack(H.samplerInset))
for _,k in ipairs(H.layouts.tartarus.keys) do print(k.id,k.x,k.y,k.w,k.h) end"""
    keys = {}
    width,*lines = subprocess.check_output(["lua5.1","-"], cwd=ROOT, input=lua, text=True).splitlines()
    for line in lines:
        key, *bounds = line.split()
        keys[key] = tuple(map(float,bounds))
    finger_width,cuff,*insets=map(float,width.split())
    return finger_width,cuff,insets,keys


def pack_body(board, start, end, height, cocoa):
    d = ImageDraw.Draw(board)
    box = (px(start+.018), 1, px(end-.018), px(height)-2)
    d.rounded_rectangle(box, radius=8, fill=blend(cocoa,(34,19,14),.53))
    d.rounded_rectangle((box[0]+3,3,box[2]-3,box[3]-7),radius=5,fill=cocoa)
    d.line((box[0]+4,5,box[2]-4,5),fill=blend(cocoa,(245,211,172),.38),width=2)
    for i in range(3):
        y=box[3]-6+i*2
        d.line((box[0]+6,y,box[2]-6,y),fill=blend(cocoa,(229,173,103),.36 if i==1 else .12))


@lru_cache(maxsize=None)
def fold_profile(rows):
    # Sample the same curve WoW uses to place the two ends of the foil roll.
    code = f"""local H={{}}; assert(loadfile('Features/Devices/Layouts.lua'))('chocolatebars',H)
for i=0,{rows-1} do
    local y=i/{rows-1}
    print(H.samplerFoldDepth(false,y),H.samplerFoldDepth(true,y))
end"""
    lines = subprocess.check_output(["lua5.1","-"],cwd=ROOT,input=code,text=True).splitlines()
    return list(zip(*(map(float,line.split()) for line in lines)))


def sampler_ends(flavor, stock, cocoa, cuff, insets, height, keys, finger_width, *, rows=4, name="Sampler", stock_edges=None):
    """Upper atlas cells are permanent cuffs; lower cells complete the closed paper along the same tear."""
    w,h=px(cuff),px(height)
    face=read(flavor+"Keycap.tga")
    atlas=Image.new("RGBA",(512,1024))
    for right in (False,True):
        # The region reaches into the empty gutter of the playable deck.
        # Crop from one continuous mold so there is no second perimeter at
        # the join, and put the extra cap exactly one key pitch away.
        inset=insets[int(right)]
        mold=Image.new("RGBA",(px(cuff+inset),h))
        if stock_edges:
            mold.paste(stock_edges[int(right)].resize(mold.size,LANCZOS))
        else:
            pack_body(mold,-1 if right else 0,cuff+inset+(0 if right else 1),height,cocoa)
        if right: thumb_end=mold.copy()
        first=keys["K1"]
        last=keys.get("WU") or keys["K6"]
        x=max(.01,last[0]+1-finger_width+inset) if right else cuff+first[0]-1
        for row in range(rows):
            # The broad folded end covers this decorative square. Do not print
            # a fragment of its bevel in the tiny gutter past the foil.
            if row == (0 if right else rows-1): continue
            cap=face
            if flavor=="Neapolitan" and row<3:
                cap=read(flavor+("Strawberry" if row==0 else "Vanilla")+"Keycap.tga")
            put(mold,cap,x,first[1]+row,first[3],first[3])
        full_width=finger_width+2*cuff
        # The seal can extend a little past the decorative column into the
        # empty gutter. Give the permanent paper that space in the upper atlas.
        pixels = mold.width
        span = stock.width*(cuff+inset)/full_width
        origin = stock.width-span if right else 0
        material = stock.resize((pixels,h),LANCZOS,box=(origin,0,origin+span,stock.height))
        depths = fold_profile(h)[int(right)]
        outer = pixels-1 if right else 0
        edge = [(outer-px(depth) if right else px(depth),y) for y,depth in enumerate(depths)]
        mask = Image.new("L",(pixels,h))
        ImageDraw.Draw(mask).polygon([(outer,0),*edge,(outer,h-1)],fill=255)
        wing = material.copy()
        draw=ImageDraw.Draw(material)
        draw.line(edge,fill=(117,111,109),width=px(.092))
        draw.line(edge,fill=(241,236,224),width=px(.056))
        material.putalpha(mask)
        mold.alpha_composite(material)
        if right:
            thumb_end.alpha_composite(material)
            if name=="Sampler":
                blp(MEDIA/(flavor+"SamplerThumbEnd.blp"),thumb_end.resize((256,512),LANCZOS))
        x=256 if right else 0
        atlas.alpha_composite(mold.resize((256,512),LANCZOS),(x,0))
        # The closed paper overlaps the thin silver lip until it is peeled.
        wing.putalpha(ImageChops.invert(mask.filter(ImageFilter.MinFilter(9))))
        # The moving center sheet covers the grid. Its wings span only the
        # overhanging cuff. The fixed and moving masks meet on the same tear.
        start = pixels-w if right else 0
        wing = wing.crop((start,0,start+w,h))
        atlas.alpha_composite(wing.resize((256,512),LANCZOS),(x,512))
    if name!="Sampler":
        # Same paper and tear as the four-row sampler. Only the upper cells
        # (the decorative keys) change. Moving wings use the shared stock.
        atlas=atlas.crop((0,0,512,512)).resize((256,512),LANCZOS)
    blp(MEDIA/(flavor+name+"Ends.blp"),atlas)


def bake_tear_masks(width):
    # Stationary clipping silhouettes leave the broken chocolate visible at an open end.
    # Snapped seams and cuffed ends both reach the edge of the control grid.
    for left,right in ((True,False),(False,True),(True,True)):
        w,h=512,512
        image=Image.new("RGBA",(w,h))
        def inset(y,reverse):
            t=1-y if reverse else y
            return round((.055+.32*t+.05*math.sin(53*t)+.027*math.sin(103*t))*w/width)
        lines=[(inset(y/(h-1),False) if left else 0,y) for y in range(h)]
        lines+= [(w-1-(inset(y/(h-1),True) if right else 0),y) for y in reversed(range(h))]
        ImageDraw.Draw(image).polygon(lines,fill="white")
        suffix=("Left" if left else "")+("Right" if right else "")
        blp(MEDIA/("SamplerTear"+suffix+".blp"),image)


def bake_flavor(flavor, bare, layout, finger_width, cuff, insets, keys):
    width,height,_,_=layout
    stock=wrapper_stock(flavor)
    cocoa=sampler_cocoa(bare)
    paper=stock.getpixel((stock.width//2,stock.height//2))[:3]
    for down in (False,True):
        suffix="Down" if down else ""
        face=read(flavor+"Keycap"+suffix+".tga")
        wheel=wafer(face,down)
        blp(MEDIA/(flavor+"SamplerWafer"+suffix+".blp"),wheel)
        molded=Image.new("RGBA",(px(width),px(height)))
        pack_body(molded,0,finger_width,height,cocoa)
        pack_body(molded,finger_width,width,height,cocoa)
        wheel_channel(molded,keys,cocoa)
        n,w=keys["PADN"],keys["PADW"]
        cup,at=bonbon_cup(n[0]+n[2]/2,w[1]+w[3]/2,1.22,paper,cocoa)
        molded.alpha_composite(cup,at)
        faces={"":face}
        for key,bounds in keys.items():
            band=""
            if flavor=="Neapolitan":
                index=int(key[1:]) if key.startswith("K") else 20
                band="Strawberry" if index<=5 else "Vanilla" if index<=15 or key=="THUMB" else ""
            if band not in faces: faces[band]=read(flavor+band+"Keycap"+suffix+".tga")
            put(molded,wheel if key in ("WU","WC","WD") else faces[band],*bounds)
        body=molded.resize((1024,512),LANCZOS)
        for prefix in (flavor,bare):
            blp(MEDIA/(prefix+"Sampler"+suffix+".blp"),body)
    bake_paper(flavor,stock,cocoa,cuff,insets,height,keys,finger_width)


def bake_paper(flavor,stock,cocoa,cuff,insets,height,keys,finger_width,*,stock_edges=None):
    sampler_ends(flavor,stock,cocoa,cuff,insets,height,keys,finger_width,stock_edges=stock_edges)
    # The single-refill lid carries its compact illustration. Snapped refills
    # sample adjacent sections of a continuous sheet and draw one full print.
    for joined in (False,True):
        width=finger_width*(2 if joined else 1)
        # Right up to the snap seams. The runtime clips exposed ends and
        # supplies the complementary paper wings outside the playable grid.
        margin=stock.width*cuff/(finger_width+2*cuff)
        lid=stock.resize((px(width),px(height)),LANCZOS,box=(margin,0,stock.width-margin,stock.height))
        if joined:
            blp(MEDIA/(flavor+"SamplerStock.blp"),lid.resize((1024,512),LANCZOS))
        else:
            print_height=min(height*.83,(width-.5)/1.5)
            print_width=print_height*1.5
            put(lid,read(flavor+"CoverRefill.blp"),(width-print_width)/2,height*.52-print_height/2,print_width,print_height)
            blp(MEDIA/(flavor+"SamplerLid.blp"),lid.resize((512,512),LANCZOS))



def bake():
    flavors,layouts=catalog(legacy=False)
    finger_width,cuff,insets,keys=sampler_geometry()
    bake_tear_masks(finger_width)
    for name,bare in flavors.items():
        bake_flavor(name,bare,layouts["tartarus"],finger_width,cuff,insets,keys)
    print(f"Baked finger refills, thumb bars and covers for {len(flavors)} flavors.")


if __name__=="__main__":
    bake()
