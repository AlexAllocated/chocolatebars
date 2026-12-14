"""Bake localized wrapper plates. Requires Pillow, librsvg, Lua 5.1,
DejaVu, Liberation and Noto CJK. Set NOTO_CJK_DIR to a local fonts-noto-cjk extraction.
Run from the repository root, optionally with --flavor Chocolate --locale frFR.
"""
import argparse
from base64 import b64encode
from copy import deepcopy
from io import BytesIO
from functools import lru_cache
import json
from multiprocessing import Pool
import os
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw, ImageFilter, ImageFont
from blp import blp
import compact_prints as compact
import cover_prints as covers
import wrapper_stamps as stamps

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scripts/art"
BRANDS = json.loads((ART / "localized-brands.json").read_text())
SIGNS = json.loads((ART / "localized-scene-signs.json").read_text())
CJK = {"koKR": 1, "zhCN": 2, "zhTW": 3}
R = Image.Resampling.LANCZOS
# Author on proportionate surfaces. The game's BLP UV rectangle can have a
# different aspect from the usable paper, particularly on long snapped bars.
SIZES = {"Full": (812,296), "Panorama": (1224,296), "Wide": (1224,296),
         "Banner": (1636,296), "Half": (480,480), "Right": (480,480),
         "Refill": (720,480), "Kit": (800,380), "Thumb": (300,500)}


@lru_cache(maxsize=None)
def game_data(locale):
    code = '''local H={};GetLocale=function() return arg[1] end
loadfile("Localization.lua")("",H);loadfile("Locales/"..arg[1]..".lua")("",H)
loadfile("Palettes.lua")("",H);loadfile("WrapperBrands.lua")("",H)
for _,p in ipairs(H.ui.themeOrder) do print("flavor",p.artwork,p.name,p.lettering) end
for k,v in pairs(H.brandCells) do print("cell",k,v[1]*1024,v[3]*1024,v[2]*1024,v[4]*1024) end'''
    result = subprocess.check_output(["lua5.1","-",locale], input=code, text=True, cwd=ROOT)
    flavors, cells = {}, {}
    for line in result.splitlines():
        kind,key,*values = line.split("\t")
        if kind=="cell":
            cells[key]=tuple(map(int,values))
        else:
            flavors[key]=values
    assert set(cells)==set(SIZES) and set(flavors)==set(BRANDS[locale])==set(compact.DESIGNS)
    return flavors,cells


@lru_cache(maxsize=200)
def font(locale, style, size):
    if locale in CJK:
        path = Path(os.environ.get("NOTO_CJK_DIR", "/usr/share/fonts/opentype/noto"))
        family = "Serif" if style in ("crest","swing","serif") else "Sans"
        return ImageFont.truetype(str(path/f"Noto{family}CJK-Bold.ttc"),size,index=CJK[locale])
    names = {"crest":"dejavu/DejaVuSerif-Bold", "swing":"liberation/LiberationSerif-BoldItalic",
             "punch":"liberation/LiberationSans-BoldItalic", "bounce":"dejavu/DejaVuSans-Bold",
             "serif":"liberation/LiberationSerif-BoldItalic", "mono":"dejavu/DejaVuSansMono-Bold",
             "sans":"liberation/LiberationSans-Bold", "condensed":"dejavu/DejaVuSans-Bold"}
    return ImageFont.truetype(f"/usr/share/fonts/truetype/{names[style]}.ttf",size)


def wrap(text, face, max_em, locale):
    # Keep each candy name intact where possible. Line breaks in Korean use
    # spaces. Chinese phrases can also wrap between ideographs.
    if locale in ("zhCN","zhTW") and " " not in text:
        units,join=list(text),""
    else:
        units,join=text.split()," "
    lines=[]
    current=""
    for unit in units:
        combined=current+join+unit if current else unit
        if current and face.getlength(combined)>max_em*face.size:
            lines.append(current)
            current=unit
        else:
            current=combined
    if current:
        lines.append(current)
    return lines


def lettering(text, locale, style, fill, max_em, outline=None, shadow=None):
    face=font(locale,style,72)
    lines=wrap(text,face,max_em,locale)
    w=round(max(face.getlength(line) for line in lines))+48
    tile=Image.new("RGBA",(w,90*len(lines)+44))
    draw=ImageDraw.Draw(tile)
    for i,line in enumerate(lines):
        x,y=w/2,24+i*90
        if outline:
            draw.text((x+2,y+6),line,font=face,anchor="mt",fill=shadow,stroke_width=5,stroke_fill=outline)
        draw.text((x,y),line,font=face,anchor="mt",fill=fill,
                  stroke_width=3 if outline else 0,stroke_fill=outline)
    return tile.crop(tile.getbbox())


def printed_scene(original, locale):
    root=deepcopy(original)
    for group in list(root.iter()):
        for index,child in enumerate(list(group)):
            # The ghost story is already printed as the local tagline. Retire
            # its old balloon together with the words, leaving the campfire scene.
            if child.get("data-ink")=="scene" and child.get("data-compact")=="omit" and child.find(".//"+compact.NS+"tspan") is not None:
                group.remove(child)
                continue
            if child.tag!=compact.NS+"text" or not child.text:
                continue
            source=child.text.strip()
            # The A on playing cards and the A side of a cassette are markings.
            if source not in SIGNS[locale]:
                continue
            line=SIGNS[locale][source]
            if source.isupper():
                line=line.upper()
            glyphs=lettering(line,locale,"sans",child.get("fill","#302622"),120)
            png=BytesIO()
            glyphs.save(png,format="PNG")
            em=float(child.get("font-size","14"))
            letterspace=float(child.get("letter-spacing","0"))
            maxwidth=font("enUS","sans",72).getlength(source)*em/72+letterspace*len(source)
            scale=min(em*.83/glyphs.height,maxwidth/glyphs.width)
            width,height=glyphs.width*scale,glyphs.height*scale
            x=float(child.get("x","0"))-width/2
            y=float(child.get("y","0"))-height
            picture=ET.Element(compact.NS+"image",x=str(x),y=str(y),width=str(width),height=str(height))
            picture.set("{http://www.w3.org/1999/xlink}href","data:image/png;base64,"+b64encode(png.getvalue()).decode())
            group.remove(child)
            group.insert(index,picture)
    scene=covers.separation(root,{"scene"})
    return scene.crop(scene.getbbox())


def art_for(flavor):
    design=compact.DESIGNS[flavor]
    root=ET.parse(covers.SOURCE/f"{flavor}.svg").getroot()
    old=covers.separation(root,{"brand"}).getbbox()
    field=covers.soften_field(covers.separation(root,{"field"}))
    left_text=(old[0]+old[2]) / 2 < field.width / 2
    die=compact.vector_source(compact.ART)
    backgrounds={}
    for edition,cut in (("Half","left"),("Right","right"),("Refill","refill"),("Kit","kit"),("Thumb","thumb")):
        backgrounds[edition]=compact.backing(die,flavor,design,*SIZES[edition],cut)
    for edition in ("Full","Panorama","Wide","Banner"):
        backgrounds[edition]=field.resize(SIZES[edition],R)
    logo=ET.parse(stamps.SOURCE).getroot()
    plate=logo.find(f"{compact.NS}g[@id='{flavor}']")
    solo=ET.Element(logo.tag,logo.attrib)
    solo.append(plate)
    mascot=stamps.raster(solo,350,350)
    mascot=mascot.crop(mascot.getbbox())
    return (backgrounds,root,compact.vignette(flavor,"a"),compact.vignette(flavor,"b"),
            left_text,mascot,plate)


def wordmarks(flavor,locale,flavor_text,style,plate):
    brand=BRANDS[locale][flavor]
    design=compact.DESIGNS[flavor]
    face,shadow=stamps.LETTER_INKS[plate.get("data-letter")]
    word=lettering(brand["name"],locale,style,face,11,plate.get("stroke"),shadow)
    angle=stamps.TYPEFACES[style][2]
    word=word.rotate(-angle,Image.Resampling.BICUBIC,expand=True)
    word=word.crop(word.getbbox())
    # Set the ingredient line as a second impression in the brand's ink.
    flavor_line=lettering(flavor_text,locale,"sans",design.colors[3],30)
    ribbon_width=min(620,max(335,round(500*flavor_line.width/flavor_line.height/14)))
    ribbon=Image.new("RGBA",(ribbon_width,52))
    pen=ImageDraw.Draw(ribbon)
    pen.polygon([(0,7),(ribbon_width-8,0),(ribbon_width,44),(7,52)],fill=design.colors[1])
    compact.place(ribbon,flavor_line,(50,50,92,59))
    lockup=Image.new("RGBA",(660,300))
    compact.place(lockup,word,(50,39,96,75))
    compact.place(lockup,ribbon,(50,84,85,21))
    tagline=lettering(
        brand["tagline"],locale,design.face,design.colors[3],18)
    return word,lockup.crop(lockup.getbbox()),tagline


def sleeve_stamp(mascot,word):
    # Keep the identified mascot readable after the peel. Native lettering
    # occupies a separate band and never stretches to fill the band's width.
    canvas=Image.new("RGBA",(300,300))
    compact.place(canvas,mascot,(50,40,84,71))
    compact.place(canvas,word,(50,78,91,36))
    mask=canvas.getchannel("A")
    trap=Image.new("RGBA",canvas.size,"#fff1cc")
    trap.putalpha(mask.filter(ImageFilter.MaxFilter(13)))
    keyline=Image.new("RGBA",canvas.size,"#412636")
    keyline.putalpha(mask.filter(ImageFilter.MaxFilter(7)))
    trap.alpha_composite(keyline)
    trap.alpha_composite(canvas)
    return trap.resize((128,128),R)


def layout(edition, design, left_text, scene, obverse, reverse, logo, tagline):
    if edition in ("Half","Right","Refill"):
        hand={"Half":"left","Right":"right","Refill":"refill"}[edition]
        return zip((logo,obverse if edition=="Right" else scene,tagline),getattr(design,hand))
    if edition=="Thumb":
        return [(logo,(50,27,86,32)),(reverse,(50,66,76,41))]
    if edition=="Kit":
        return [(scene,(24,51,43,80)),(logo,(68,40,57,54)),(tagline,(68,79,51,20))]
    # The panorama keeps a single central scene. Partial runs get supporting
    # spot illustrations on their longer edges, like the English editions.
    def slot(x,y,w,h):
        return (100-x if left_text else x,y,w,h)
    if edition=="Banner":
        return [(obverse,slot(10,50,15,65)),(scene,slot(36,49,31,88)),
                (logo,slot(66,38,32,57)),(tagline,slot(66,79,31,20)),(reverse,slot(90,51,14,62))]
    if edition=="Wide":
        return [(scene,slot(26,50,43,85)),(logo,slot(62,38,37,57)),
                (tagline,slot(62,79,37,20)),(obverse,slot(90,54,14,68))]
    return [(scene,slot(27,50,45,87)),(logo,slot(72,38,49,62)),(tagline,slot(72,79,43,20))]


def bake(work):
    flavor,locales=work
    backgrounds,root,obverse,reverse,left_text,mascot,plate=art_for(flavor)
    regional_signs=any(node.tag==compact.NS+"text" and (node.text or "").strip() in SIGNS[locales[0]]
                       for node in root.iter())
    shared_scene=None if regional_signs else printed_scene(root,locales[0])
    for locale in locales:
        scene=shared_scene if shared_scene is not None else printed_scene(root,locale)
        flavors,cells=game_data(locale)
        word,logo,tag=wordmarks(flavor,locale,*flavors[flavor],plate)
        atlas=Image.new("RGBA",(1024,1024))
        for edition,(x,y,right,bottom) in cells.items():
            board=backgrounds[edition].copy()
            for art,slot in layout(edition,compact.DESIGNS[flavor],left_text,scene,obverse,reverse,logo,tag):
                compact.place(board,art,slot)
            atlas.alpha_composite(board.resize((right-x,bottom-y),R),(x,y))
        folder=ROOT/"Media/Brands"/locale
        folder.mkdir(parents=True,exist_ok=True)
        blp(folder/f"{flavor}.blp",atlas)
        blp(folder/f"{flavor}Stamp.blp",sleeve_stamp(mascot,word))
    return flavor


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--flavor",choices=compact.DESIGNS,action="append")
    parser.add_argument("--locale",choices=BRANDS,action="append")
    parser.add_argument("--jobs",default=6,type=int)
    args=parser.parse_args()
    flavors=args.flavor or compact.DESIGNS
    locales=args.locale or list(BRANDS)
    with Pool(args.jobs) as pool:
        for result in pool.imap_unordered(bake,[(f,locales) for f in flavors]):
            print(result,flush=True)
