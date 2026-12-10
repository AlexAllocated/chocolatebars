"""Bake the decorative row and its printed-paper field from the existing device renders."""
from math import cos, pi, sin
from random import Random
import subprocess
from PIL import Image, ImageDraw
from bar_edges import ROOT, MEDIA, NAMES, SCALE, catalog, load, px

# Upper atlas strip: left cuff | ten keyboard squares | right cuff.
# Lower strip: a single contoured Tartarus header, in the device coordinate system.
W, H = 1024, 128
LEFT, END = 96, 896
RESAMPLE = Image.Resampling.LANCZOS


def shade(color, factor):
    return tuple(max(0, min(255, round(c*factor))) for c in color[:3]) + (255,)


def keyboard_header(bare, sleeve, seam, first_y, light_ink):
    # Take the whole number row including its molded gutter. The new row has
    # no legends. Only its bottom bevels peek out from under the silver lining.
    row = bare.crop((px(seam), px(first_y-.0325), px(seam)+10*SCALE, px(first_y+.9675)))
    strip = Image.new("RGBA", (W, H))
    strip.paste(row.resize((10*SCALE, H), RESAMPLE), (LEFT, 0))
    paper = sleeve.getpixel((px(.19), px(1.75)))
    sheen = -.006 if light_ink else .042
    rng = Random(2431)
    # A half keyboard uses five cells from this strip. Finish each half on
    # the same fold so the neighboring flavor and either flap line up.
    knots = [rng.uniform(-.035,.035) for _ in range(32)]
    draw = ImageDraw.Draw(strip)
    for x in range(W):
        u = (x-LEFT)/SCALE
        phase = (u%5)/5
        n,t = divmod(phase*len(knots),1)
        n = int(n)
        noise = knots[n]*(1-t) + knots[(n+1)%len(knots)]*t
        # Expose roughly a quarter of each molded square. Outside the real
        # row the paper turns down to meet the existing side sleeve.
        cuff = min(1,max(0,-u, u-10))
        edge = round(H*(.73+.045*cos(2*pi*phase)+.035*sin(6*pi*phase)+noise+.26*cuff))
        foil = round(H*(.033 + .027*(1+sin(2*pi*phase*15))/2))
        if x<LEFT or x>=END:
            draw.line((x,0,x,H-1),fill=shade(paper,.94))
            # The continuation is paper down to the colored end, behind the tear.
            edge=round(edge+(H-edge)*cuff)
        edge=min(H-1, edge)
        for y in range(edge+1):
            # Pressed upper fold and fine ridges, with a quiet field for the ink.
            light = 1+sheen*(1-y/H)+.009*sin(x*.029+y*.007)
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
    return strip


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
    lua = """local h={}; assert(loadfile('Palettes.lua'))('chocolatebars',h)
        for _,p in ipairs(h.ui.themeOrder) do if p.wrapperInk[1]>.5 then print(p.artwork) end end"""
    light_ink = set(subprocess.check_output(["lua5.1","-"],input=lua,text=True,cwd=ROOT).splitlines())
    w,h,keys=layouts["ansi"]
    pw,ph,_=layouts["tartarus"]
    lw,lh,_=layouts["left"]
    for flavor,bare in flavors.items():
        body=load(bare,NAMES["ansi"],(px(w),px(h)))
        sleeve=load(flavor,NAMES["left"],(px(lw),px(lh)))
        strip=keyboard_header(body,sleeve,keys[0][0]-.0325,keys[0][1],flavor in light_ink)
        pad=load(bare,NAMES["tartarus"],(px(pw),px(ph)))
        atlas=Image.new("RGBA",(W,2*H))
        atlas.paste(strip,(0,0)); atlas.paste(pad_header(strip,pad),(0,H))
        atlas.save(MEDIA/(flavor+"WrapperHeader.tga"))
    # A small ink seal surrounds the functional lock. Its center is transparent.
    seal=Image.new("RGBA",(64,64)); draw=ImageDraw.Draw(seal)
    draw.ellipse((5,5,58,58),outline=(255,255,255,215),width=3)
    seal.save(MEDIA/"WrapperSeal.tga")
    print(f"Baked wrapper headers for {len(flavors)} flavors.")


if __name__=="__main__":
    bake()
