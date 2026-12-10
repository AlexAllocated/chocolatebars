"""Bake the decorative row and its printed-paper field from the existing device renders."""
from io import BytesIO
from math import cos, pi, sin
from random import Random
import subprocess
from PIL import Image, ImageDraw, ImageOps
from bar_edges import ROOT, MEDIA, NAMES, SCALE, catalog, load, px
from wrapper_stamps import wrapper_inks

# Each pair of rows holds the keyboard header and the contoured Tartarus header.
# The lower pair exposes the chocolate beneath the paper at the open ends.
W, H = 1024, 128
LEFT, END = 96, 896
RESAMPLE = Image.Resampling.LANCZOS


def shade(color, factor):
    return tuple(max(0, min(255, round(c*factor))) for c in color[:3]) + (255,)


def luminance(color):
    srgb = [c/255 for c in color[:3]]
    linear = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in srgb]
    return sum(v*w for v,w in zip(linear,(.2126,.7152,.0722)))


def print_field(paper, ink):
    # Adjust the paper beneath the print just enough for small lettering. Allow
    # for the slight variation in brightness across the metallic wrapper texture.
    ink_light = luminance(ink)+.05
    light_ink = ink_light>.5
    for step in range(100):
        factor = 1 + (-step if light_ink else step)/100
        stock = luminance(shade(paper,factor*(1.015 if light_ink else .985)))+.05
        if (ink_light/stock if light_ink else stock/ink_light) >= 4.65:
            return factor
    raise ValueError("No legible paper tone for the chosen wrapper ink")


def torn_edge(distance, edge):
    # Distance runs inward from the exposed end in key units. The foil exits
    # the top before the outer gutter, leaving the corner of the mold visible.
    profile = ((.16,-.18),(.25,.0),(.31,.23),(.36,.25),(.39,.40),(.45,.38),
               (.50,.56),(.57,.61),(.63,.75),(.67,.72),(.76,.87),(.85,.92),(1,1))
    if distance <= profile[0][0]:
        return -H
    for (a, low), (b, high) in zip(profile, profile[1:]):
        if distance <= b:
            t = (distance-a)/(b-a)
            return round(edge*(low+(high-low)*t))
    return edge


def keyboard_header(bare, sleeve, seam, first_y, count, columns, ends, ink):
    # Take the whole number row including its molded gutter. The new row has
    # no legends. Only its bottom bevels peek out from under the silver lining.
    row = bare.crop((px(seam), px(first_y-.0325), px(seam)+count*SCALE, px(first_y+.9675)))
    end = LEFT+px(columns)
    strip = Image.new("RGBA", (end, H))
    cells = row.resize((count*SCALE, H), RESAMPLE)
    strip.paste(cells, (LEFT, 0))
    strip.paste(cells.crop((0,0,px(columns-count),H)), (LEFT+count*SCALE,0))
    torn = strip.copy()
    # The keypad samples a sliver of chocolate outside the first square.
    margin = bare.crop((px(seam)-12,px(first_y-.0325),px(seam),px(first_y+.9675)))
    torn.paste(margin.resize((12,H),RESAMPLE),(LEFT-12,0))
    paper = sleeve.getpixel((px(.19), px(1.75)))
    sheen = -.006 if ink[0]>128 else .042
    field = print_field(paper,ink)
    rng = Random(2431)
    # A half keyboard uses five cells from this strip. Finish each half on
    # the same fold so the neighboring flavor and either flap line up.
    knots = [rng.uniform(-.035,.035) for _ in range(32)]
    draw = ImageDraw.Draw(strip)
    for x in range(end):
        u = (x-LEFT)/SCALE
        phase = (u%5)/5
        n,t = divmod(phase*len(knots),1)
        n = int(n)
        noise = knots[n]*(1-t) + knots[(n+1)%len(knots)]*t
        # Expose roughly a quarter of each molded square. Outside the real
        # row the paper turns down to meet the existing side sleeve.
        cuff = min(1,max(0,-u))
        tear = .045*cos(2*pi*phase)+.035*sin(6*pi*phase)+noise
        # Each supported keyboard end meets the same mirrored tear without a step.
        blend = min(1,min(abs(u-edge) for edge in ends)/.18)
        edge = round(H*(.73+blend*tear+(1-blend)*(.045+knots[0])+.26*cuff))
        foil = round(H*(.033 + .027*(1+sin(2*pi*phase*15))/2))
        if x<LEFT:
            draw.line((x,0,x,H-1),fill=shade(paper,.94))
            # The continuation is paper down to the colored end, behind the tear.
            edge=round(edge+(H-edge)*cuff)
        edge=min(H-1, edge)
        for y in range(edge+1):
            # Pressed upper fold and fine ridges, with a quiet field for the ink.
            light = 1+sheen*(1-y/H)+.009*sin(x*.029+y*.007)
            # Blend back to the original paper at the crimp and torn foil.
            light *= 1+(field-1)*min(1,y/19,max(0,(edge-y)/12))
            if y<2: light*=.75
            elif y<5: light*=1.15
            elif y<10: light*=.97+.035*cos((x+y)*pi/4)
            elif y==10: light*=.94
            elif y>=edge-1: light*=.80
            draw.point((x,y),fill=shade(paper,light))
        if cuff<.98:
            for dy in range(1,foil+1):
                # Alternating light and shadow planes keep the foil legible at HUD size.
                glint=sin(x*.089+dy*.41)+.65*cos(x*.24-dy*.51)
                value=round(202+24*glint) if dy<foil else 126
                draw.point((x,edge+dy),fill=(max(0,value-8),value,min(255,value+5),255))
        # Only the terminal cells of a five- or twelve-key run sample this
        # version. Copy the existing foil lip onto the rising paper edge.
        distance = min(u, abs(5-u), abs(count-u))
        tip = torn_edge(distance, edge)
        if tip >= edge:
            torn.paste(strip.crop((x,0,x+1,H)),(x,0))
        elif tip + foil >= 0:
            if tip > 1:
                torn.paste(strip.crop((x,0,x+1,tip-1)),(x,0))
            lip = strip.crop((x,edge-1,x+1,edge+foil+1))
            torn.paste(lip,(x,tip-1))
    return strip, torn


def keyboard_atlas(strip):
    atlas=Image.new("RGBA",(W,H))
    cuff=strip.crop((0,0,LEFT,H))
    atlas.paste(cuff)
    atlas.paste(strip.crop((LEFT,0,strip.width,H)).resize((END-LEFT,H),RESAMPLE),(LEFT,0))
    atlas.paste(ImageOps.mirror(cuff).resize((W-END,H),RESAMPLE),(END,0))
    return atlas


def pad_header(strip, pad):
    # The keypad's roof slopes down on the left. Follow the original silhouette
    # to the first opaque pixels so the decorative row joins the molded housing.
    size=(pad.width,px(1.68))
    result=Image.new("RGBA",size)
    alpha=pad.getchannel("A")
    start,end=px(.18),px(5.68)
    source=strip.crop((LEFT-12,0,LEFT+5*SCALE+12,H))
    for x in range(start,end):
        bounds=alpha.crop((x,0,x+1,pad.height)).point(lambda v: 255 if v>190 else 0).getbbox()
        if not bounds or bounds[1]>px(.68):
            continue
        t=(x-start)/(end-start)
        inset=round(px(.10)*max(0,1-min(t,1-t)*32)**2)
        bottom=px(.90)+bounds[1]+2
        sx=min(source.width-1,round(t*(source.width-1)))
        column=source.crop((sx,0,sx+1,H)).resize((1,bottom-inset),RESAMPLE)
        result.paste(column,(x,inset))
    return result.resize((W,H),RESAMPLE)


def bake():
    flavors,layouts=catalog()
    inks=wrapper_inks()
    w,h,wrap_width,keys=layouts["ansi"]
    pw,ph,_,_=layouts["tartarus"]
    lw,lh,_,_=layouts["left"]
    seam=keys[0][0]-.0325
    count=sum(1 for _,y,_,_ in keys if y==keys[0][1])
    columns=wrap_width-2*seam
    stagger=max(min(x for x,ky,_,_ in keys if ky==y) for y in {k[1] for k in keys})-keys[0][0]
    ends={5,count}
    for device in ("ansi","left","right"):
        ends.add(layouts[device][2]-2*seam-stagger)
    for flavor,bare in flavors.items():
        body=load(bare,NAMES["ansi"],(px(w),px(h)))
        sleeve=load(flavor,NAMES["left"],(px(lw),px(lh)))
        normal,torn=keyboard_header(body,sleeve,seam,keys[0][1],count,columns,ends,inks[flavor])
        pad=load(bare,NAMES["tartarus"],(px(pw),px(ph)))
        atlas=Image.new("RGBA",(W,4*H))
        for i,strip in enumerate((normal,torn)):
            atlas.paste(keyboard_atlas(strip),(0,2*i*H))
            atlas.paste(pad_header(strip,pad),(0,(2*i+1)*H))
        atlas.save(MEDIA/(flavor+"WrapperHeaderEnds.tga"))
    # The upper roll shows spiral faces. The lower roll shows the curved sheet alone.
    svg = ROOT / "scripts" / "art" / "foil-roll.svg"
    png = subprocess.check_output(["rsvg-convert", "-z", "4", str(svg)])
    Image.open(BytesIO(png)).convert("RGBA").resize((512,128),RESAMPLE).save(MEDIA/"FoilRollEnds.tga")
    # A small ink seal surrounds the functional lock. Its center is transparent.
    seal=Image.new("RGBA",(64,64)); draw=ImageDraw.Draw(seal)
    draw.ellipse((5,5,58,58),outline=(255,255,255,255),width=3)
    seal.save(MEDIA/"WrapperSeal.tga")
    print(f"Baked wrapper headers for {len(flavors)} flavors.")


if __name__=="__main__":
    bake()
