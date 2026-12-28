"""Bake localized wrapper plates. Requires Pillow, librsvg, Lua 5.1 and ispc_texcomp for PeanutCups.
See label_lettering.py for the build-only display fonts and shaping libraries. Set NOTO_CJK_DIR to a local fonts-noto-cjk extraction.
Run from the repository root, optionally with --flavor Chocolate --locale frFR.
"""
import argparse
from functools import lru_cache
import json
from multiprocessing import Pool
import os
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw, ImageFilter, ImageFont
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
loadfile("Localization.lua")("",H)
if arg[1]~="enUS" then assert(loadfile("Locales/"..arg[1]..".lua"))("",H) end
loadfile("UI/Themes/Palettes.lua")("",H);loadfile("UI/Themes/WrapperBrands.lua")("",H)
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
    assert set(cells)==set(SIZES) and set(flavors)==set(compact.DESIGNS)
    if locale != "enUS":
        assert set(flavors)==set(BRANDS[locale])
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


def lettering(text, locale, style, fill, max_em):
    face=font(locale,style,72)
    lines=wrap(text,face,max_em,locale)
    w=round(max(face.getlength(line) for line in lines))+48
    tile=Image.new("RGBA",(w,90*len(lines)+44))
    draw=ImageDraw.Draw(tile)
    for i,line in enumerate(lines):
        x,y=w/2,24+i*90
        draw.text((x,y),line,font=face,anchor="mt",fill=fill)
    return tile.crop(tile.getbbox())


def art_for(flavor):
    design=compact.DESIGNS[flavor]
    root=ET.parse(covers.SOURCE/f"{flavor}.svg").getroot()
    die=compact.vector_source(compact.ART)
    backgrounds={}
    for edition,cut in (("Half","left"),("Right","right"),("Refill","refill"),("Kit","kit"),("Thumb","thumb")):
        backgrounds[edition]=compact.backing(die,flavor,design,*SIZES[edition],cut)
    logo=ET.parse(stamps.SOURCE).getroot()
    plate=logo.find(f"{compact.NS}g[@id='{flavor}']")
    solo=ET.Element(logo.tag,logo.attrib)
    solo.append(plate)
    mascot=stamps.raster(solo,350,350)
    mascot=mascot.crop(mascot.getbbox())
    return (backgrounds,root,compact.vignette(flavor,"a"),compact.vignette(flavor,"b"),
            mascot)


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


def layout(edition, design, scene, obverse, reverse, logo, tagline):
    if edition in ("Half","Right","Refill"):
        hand={"Half":"left","Right":"right","Refill":"refill"}[edition]
        return zip((logo,obverse if edition=="Right" else scene,tagline),getattr(design,hand))
    if edition=="Thumb":
        return [(logo,(50,27,86,32)),(reverse,(50,66,76,41))]
    if edition=="Kit":
        # Reserve the thumb controller's end of the ticket for its own vignette.
        if design.refill[0][0]<50:
            name_slot,scene_slot=(24,39,39,55),(57,51,26,70)
        else:
            name_slot,scene_slot=(51,39,38,55),(18,51,28,70)
        return [(scene,scene_slot),(logo,name_slot),(tagline,(name_slot[0],81,36,18)),
                (reverse,(83,52,21,50))]
    raise KeyError(edition)


def bake(work):
    # Authoring dependencies are deliberately optional for the proof/package tools.
    from regional_prints import native_source, stamp_word
    flavor,locales=work
    # Keep the fine gold-on-cocoa lettering as sharp as the English plate.
    # The original DDS encoder is part of the approved legacy prints.
    if flavor=="PeanutCups":
        from confectionery.cast import blp
    else:
        from blp import blp
    backgrounds,original,obverse,reverse,mascot=art_for(flavor)
    design=compact.DESIGNS[flavor]
    field=covers.soften_field(covers.separation(original,{"field"}))
    for locale in locales:
        flavors,cells=game_data(locale)
        native=native_source(original,locale,flavor,flavors[flavor][0],BRANDS[locale][flavor],SIGNS[locale])
        brand=covers.separation(native,{"brand"})
        full=field.copy()
        full.alpha_composite(covers.separation(native,{"brand","scene","caption"}))
        long_prints={"Full":full, "Panorama":covers.panoramic(native,field,brand)}
        left,_,right,_=brand.getbbox()
        long_prints.update(compact.long_editions(flavor,full,field,(left+right)/2,covers.WIDE_WIDTH,pictorial=True))
        scene=covers.separation(native,{"scene"},compact=True)
        scene=scene.crop(scene.getbbox())
        if flavor=="Macadamia":
            # Its compact edition is a buff evidence tag. Print the lettering
            # in the forensic bureau's dark green ink on that stock.
            from copy import deepcopy
            from regional_prints import HREF
            pocket=deepcopy(native)
            for el in pocket.iter():
                if el.get(HREF)=="#mac" and not el.get("transform"):
                    el.set("fill","#315d55")
                    el.set("stroke","#f1deb0")
                if el.get("data-inscription") in ("WHITE CHOCOLATE","MACADAMIA COOKIE"):
                    el.set("fill","#355d51")
            brand=covers.separation(pocket,{"brand"})
        logo=brand.crop(brand.getbbox())
        caption=BRANDS[locale][flavor]["tagline"]
        tag=lettering(caption,locale,design.face,design.colors[3],18)
        # A short column beside the saucer leaves room for one more line.
        pocket=lettering(caption,locale,design.face,design.colors[3],8) if flavor=="PeanutCups" else tag
        atlas=Image.new("RGBA",(1024,1024))
        for edition,(x,y,right,bottom) in cells.items():
            if edition in long_prints:
                board=long_prints[edition]
            else:
                board=backgrounds[edition].copy()
                tagline=pocket if edition in ("Half","Right") else tag
                for ink,slot in layout(edition,design,scene,obverse,reverse,logo,tagline):
                    compact.place(board,ink,slot)
            atlas.paste(board.resize((right-x,bottom-y),R),(x,y))
        folder=ROOT/"Media/Brands"/locale
        folder.mkdir(parents=True,exist_ok=True)
        blp(folder/f"{flavor}.blp",atlas)
        blp(folder/f"{flavor}Stamp.blp",sleeve_stamp(mascot,stamp_word(native,flavor,locale)))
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
