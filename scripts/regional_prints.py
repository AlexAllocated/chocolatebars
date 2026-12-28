"""Letter native editions in the English illustrators' actual signs and ink layers."""
from copy import deepcopy
from functools import lru_cache
from pathlib import Path
import xml.etree.ElementTree as ET

from PIL import ImageFont
import cover_prints as covers
from label_lettering import DESIGNS, CJK, paths

SVG = "{http://www.w3.org/2000/svg}"
HREF = "{http://www.w3.org/1999/xlink}href"
ART = Path(__file__).parent / "art/localized-labels"
CUTS = {
    "Chocolate":"brandword", "DarkChocolate":"word", "WhiteChocolate":"bonbon",
    "PeanutButter":"display", "PeanutCups":"display", "CookiesCream":"word", "Caramel":"brand",
    "MintChocolate":"cold snap", "ChocolateOrange":"script out", "ChocolateCherry":"script",
    "Smores":"buff", "Honeycomb":"buzz", "Ruby":"gem", "Pistachio":"brand", "Wafer":"stack",
    "RedVelvet":"letters", "Ube":"script", "Espresso":"head", "PeppermintBark":"script",
    "Coconut":"aloha", "Brownie":"brand", "Macadamia":"mac", "IceCream":"freeze",
}
# These brands were drawn with a round pen. Convert the pen width to a narrow
# outer trap when printing closed native contours or the counters fill in.
PEN_BRANDS = {"ChocolateCherry", "PeppermintBark", "Ube"}
HEADER_SPLITS = {
    "deDE": ("Frost|zahn", "Voll|zeste"), "itIT": ("Brivido|menta", "Spicchio|a tavoletta"),
    "esMX": ("Frío|de mordida", "Arranca|gajos"), "frFR": ("Ça|caille !", "Plein|zeste"),
    "esES": ("Mordisco|polar", "A todo|gajo"), "ptBR": ("Menta|de arrepiar", "Pé|no gomo"),
    "ruRU": ("Морозный|зуб","Газ|до дольки"), "koKR": ("한입|한파","귤속|질주"),
    "zhCN": ("薄荷|寒潮","橙心|油门"), "zhTW": ("薄荷|冷鋒","橙速|出發"),
}
# A few short original inscriptions deliberately sit in unusually roomy signs.
SIGN_WIDTHS = {"ICE CREAM SANDWICH":300, "BROWNIE":204, "S’MORES":169, "NEAPOLITAN":180, "RED VELVET":205,
    "REVENGE OF THE":313, "PEANUT BUTTER CHOCOLATE":284,
    "RUBY CHOCOLATE":254, "CARAMEL CHOCOLATE":222, "BIRTHDAY CAKE":164,
    "ESPRESSO TRUFFLE":218, "Bench vise sold separately.":357, "Chocolate or nut?":181,
    "MILK CHOCOLATE":275, "MINT CHOCOLATE":310, "PISTACHIO PRALINE":298,
    "CHOCOLATE WAFER":232, "CHOCOLATE ORANGE":234, "CHOCOLATE CHERRY FLOAT":260,
    "Only the worthy":240, "get the corner piece.":246, "WHITE CHOCOLATE":243,
    "No eating the chips.":217, "per test subject.":197, "COUNT":159, "COOKIES & CREAM":253}


def by_id(root, key):
    return next(e for e in root.iter() if e.get("id")==key)


def replace(parent, old, new):
    i = list(parent).index(old)
    parent.remove(old)
    parent.insert(i, new)


@lru_cache(None)
def cut_bounds(flavor, key):
    original = ET.parse(covers.SOURCE / f"{flavor}.svg").getroot()
    canvas = ET.Element(SVG+"svg", viewBox="-180 -160 1200 680", width="1200", height="680")
    canvas.append(deepcopy(original.find(SVG+"defs")))
    ET.SubElement(canvas, SVG+"use", {HREF:"#"+key,"stroke":"black","fill":"black","stroke-width":"1"})
    bbox = covers.raster(canvas).getbbox()
    if not bbox:
        raise ValueError((flavor, key))
    x,y,r,b = bbox
    return (x/2-180, y/2-160, r/2-180, b/2-160)


def title_path(locale, flavor, text, box):
    face, caps, arch = DESIGNS[flavor]
    if caps:
        text = text.upper()
    # Keep ideographs close to square, including on unusually wide tickets.
    stretch = (.86,1.17) if locale in CJK else (.56,1.68)
    l,t,r,b=box
    if flavor=="Wafer":
        r-=30  # The tilted ace overlaps the original sign on the right.
    if flavor=="WhiteChocolate":
        l+=5
        r-=15  # Keep the perfume script inside the feathered label.
    two_lines = flavor=="IceCream" or (flavor in {"Smores","Honeycomb","Macadamia","Coconut","PeppermintBark","Espresso","Brownie","Wafer","RedVelvet","Ube","Neapolitan","BirthdayCake"} and len(text)>12)
    if two_lines and " " in text.strip(" !?"):
        a,c=split_line(text,locale)
        middle=(t+b)/2
        if c:
            return (paths(locale,a,face,(l,t,r,middle-2),arch,stretch=(.76,1.35))
                   +paths(locale,c,face,(l,middle+2,r,b),arch,stretch=(.76,1.35)))
    return paths(locale,text,face,(l,t,r,b),arch,stretch=stretch,tracking=.025 if caps else 0)


def decorate_headlines(root, locale, flavor, name):
    dark_title = None
    if flavor == "DarkChocolate":
        if locale.startswith("zh"):
            name,dark_title = name[:-2],name[-2:]
        elif locale == "koKR":
            name,dark_title = name.split()
        else:
            dark_title,name = name.split(" ",1)
    if flavor in ("MintChocolate", "ChocolateOrange"):
        pieces = HEADER_SPLITS[locale][flavor=="ChocolateOrange"].split("|")
    else:
        pieces = [name]

    defs = root.find(SVG+"defs")
    for key, word in zip(CUTS.get(flavor,"").split(), pieces):
        old = by_id(defs,key)
        box = cut_bounds(flavor,key)
        art = ET.Element(SVG+"path",id=key,d=title_path(locale,flavor,word,box))
        replace(defs,old,art)
        for parent in root.iter():
            uses = [e for e in parent if e.get(HREF)=="#"+key]
            if not uses:
                continue
            if flavor in PEN_BRANDS:
                for use in uses:
                    use.set("fill",use.get("stroke"))
                    use.set("stroke-width",str(min(2.4,float(use.get("stroke-width","1"))*.17)))
            # The native names often have twice as many counters as the short
            # English marks. Screen the ink more finely on those original plates.
            if len(uses)>=2:
                for use in uses:
                    if "stroke-width" in use.attrib:
                        divisor = .43 if locale in CJK or len(word)>12 else .62
                        use.set("stroke-width",str(float(use.get("stroke-width"))*divisor))
                if flavor in {"Honeycomb","Smores","Macadamia"}:
                    uses[-1].set("fill",{"Honeycomb":"#ffe399","Smores":"#ffe7ac","Macadamia":"#fff0c8"}[flavor])
                    uses[-1].set("stroke-width",".65")
                if flavor=="Coconut":
                    for part in parent:
                        if part.get("clip-path"):
                            part.set("opacity",".32")
                    uses[0].set("transform","translate(2.2 3.0)")
                    uses[1].set("transform","translate(1 1.5)")
                    uses[-1].set("stroke-width",".75")
                if flavor=="PeppermintBark":
                    # At keypad size, a broad red/green shadow breaks up dense
                    # strokes. Keep the candy red solid with one close green rim.
                    uses[0].set("transform","translate(1.2 2.25)")
                    uses[1].set("transform","translate(.55 1)")
                    uses[-1].set("fill","#ae2848")
                    uses[-1].set("stroke","#a4334b")
                    uses[-1].set("stroke-width",".55")
                if flavor=="ChocolateOrange" and key=="out":
                    uses[0].set("transform","translate(.8 2.4)")
                    uses[-1].set("stroke-width","1.15")
                    uses[-1].set("fill","#963823")
            # Highlights attached to old glyph outlines belong on the replacement
            # contours. Retain screened patterns already clipped through the word.
            if flavor in {"Brownie","MintChocolate","DarkChocolate","Smores","ChocolateOrange","Honeycomb"} and len(uses)>=2:
                for e in list(parent):
                    if e.tag in (SVG+"g",SVG+"path") and not e.get("clip-path"):
                        parent.remove(e)

    if flavor in ("BirthdayCake","Neapolitan"):
        box = (98,124,345,193) if flavor=="BirthdayCake" else (108,137,347,208)
        d = title_path(locale,flavor,name,box)
        for parent in root.iter():
            for e in list(parent):
                if e.get("data-ink")!="brand":
                    continue
                if flavor=="Neapolitan" and e.tag==SVG+"path" and e.get("d","").startswith("M0-6.3"):
                    parent.remove(e)
                if e.tag!=SVG+"g" or not len(e):
                    continue
                icing = flavor=="BirthdayCake" and e.get("fill")=="none"
                foil = flavor=="Neapolitan" and (e[0].get(HREF) or "").startswith("#letter")
                if icing or foil:
                    del e[:]
                    if icing:
                        e.set("fill",e.get("stroke"))
                        e.set("stroke-width",str(float(e.get("stroke-width"))*.19))
                    ET.SubElement(e,SVG+"path",{"d":d,"data-headline":"1"})
    return dark_title


def split_line(text, locale):
    # A sentence break beats a line beginning with punctuation. Keep Hangul
    # words whole; traditional and simplified Chinese wrap between characters.
    for sep in (". ", "。", "! ", "? "):
        if sep in text.rstrip(".。!?"):
            left,right = text.split(sep,1)
            if right.strip():
                return left+sep.rstrip(),right.strip()
    if locale.startswith("zh"):
        units,join = list(text),""
    else:
        units,join = text.split()," "
    if len(units)<2:
        return text,""
    cut = min(range(1,len(units)),key=lambda i:abs(len(join.join(units[:i]))-len(join.join(units[i:]))))
    return join.join(units[:cut]), join.join(units[cut:])


def inscription(el, parent, inherited, original, translation, locale, flavor):
    style = dict(inherited)
    style.update(el.attrib)
    em = float(style.get("font-size","16"))
    serif = "serif" in style.get("font-family","").lower() or style.get("font-style")=="italic"
    face = "IBMPlexSerif-BoldItalic.ttf" if serif else "IBMPlexSansCondensed-Bold.ttf"
    if original=="KNOTS!":
        face=DESIGNS[flavor][0]
    width_font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",96)
    width = SIGN_WIDTHS.get(original, width_font.getlength(original)*em/96
                           + (len(original)-1)*float(style.get("letter-spacing","0")))
    if flavor=="Macadamia" and original in ("WHITE CHOCOLATE","MACADAMIA COOKIE"):
        width=258
    if original=="Please rewind.":
        width=160
    x,y=(float(el.get(coord, "0")) for coord in ("x","y"))
    align=style.get("text-anchor","start")
    left=x-({"middle":.5,"end":1,"start":0}[align])*width
    # Center ink inside the original cap-height band. Accents and descenders
    # live inside the band even when the translated lettering is mixed case.
    box=(left,y-em*.77,left+width,y-em*.04)
    ink = ET.Element(SVG+"path",{k:v for k,v in el.attrib.items() if k in
                    ("fill","stroke","stroke-width","opacity","transform","data-ink","data-compact","paint-order")})
    ink.set("data-inscription",original)
    if original in ("KNOTS!","COUNT"):
        ink.set("data-headline","1")
    if translation:
        ink.set("d",paths(locale,translation,face,box,align=align,stretch=(.64,1.08),
                         tracking=.07 if original.isupper() and original!="KNOTS!" else 0))
    replace(parent,el,ink)


def native_source(original, locale, flavor, ingredient, brand, signs):
    custom = ART / f"{locale}-{flavor}.svg"
    if custom.exists():
        return ET.parse(custom).getroot()
    root=deepcopy(original)
    dark_title=decorate_headlines(root,locale,flavor,brand["name"])
    caption=brand["tagline"]
    halves=split_line(caption,locale)

    def visit(parent, style):
        for el in list(parent):
            if el.tag==SVG+"defs":
                continue
            props=dict(style)
            props.update(el.attrib)
            if el.tag != SVG+"text":
                visit(el,props)
                continue
            if len(el):  # The ghost story is printed inside the storyteller's balloon.
                children=list(el)
                for child,line in zip(children, halves, strict=True):
                    inscription(child,el,props,child.text,line,locale,flavor)
                el.tag=SVG+"g"
                continue
            text=(el.text or "").strip()
            role=props.get("data-ink")
            if text=="A" or role not in ("brand","scene","caption"):
                continue
            if text=="COUNT":
                value=dark_title
            elif text=="KNOTS!":
                value=brand["name"]
            elif text=="Please rewind.":
                value=caption
            elif text in signs:
                value=signs[text]
            elif role=="brand" or (flavor=="Pretzel" and role=="caption"):
                value=ingredient
            elif text in ("ONE SLICE","Only the worthy"):
                value=halves[0]
            elif text in ("per test subject.","get the corner piece."):
                value=halves[1]
            elif role=="caption":
                value=caption
            else:
                raise ValueError((flavor,locale,text))
            if text.isupper():
                value=value.upper()
            inscription(el,parent,style,text,value,locale,flavor)
    visit(root,{})
    # Place these straplines in the open paper margins, away from characters
    # and permanent sleeves. Existing speech bubbles and signs own their copy.
    margins = {
        "PeanutCups": (573,318,298,"#fff0a6","#341414"),
        "ChocolateOrange": (218,309,283,"#fff0c9","#355647"),
        "ChocolateCherry": (220,317,259,"#fff1d5","#913c4b"),
        "Honeycomb": (217,303,270,"#443a2c","#f8daa0"),
        "RedVelvet": (236,291,300,"#ffe7b7","#542a3b"),
        "Neapolitan": (227,288,242,"#52354a","#f5deca"),
        "Coconut": (237,280,283,"#4d493e","#f8dbab"),
        "Pretzel": (423,329,297,"#fff0cd","#4d5c52"),
        "Ruby": (235,322,284,"#fff0d9","#734455"),
    }
    if flavor in margins:
        x,y,width,fg,trap=margins[flavor]
        drawn=paths(locale,caption,"IBMPlexSerif-BoldItalic.ttf",
                    (x-width/2,y-13,x+width/2,y+1),stretch=(.71,1.13))
        group=ET.SubElement(root,SVG+"g",{"data-ink":"caption"})
        ET.SubElement(group,SVG+"path",{"d":drawn,"fill":trap,"stroke":trap,"stroke-width":"1.55","stroke-linejoin":"round"})
        ET.SubElement(group,SVG+"path",{"d":drawn,"fill":fg})
    return root


def stamp_word(root, flavor, locale):
    """Print the exposed sleeve with the very same native contours and inks."""
    if flavor=="Chocolate" and locale=="frFR":
        solo=ET.Element(SVG+"svg",viewBox="0 -28 570 150",width="570",height="150")
        solo.append(deepcopy(root.find(SVG+"defs")))
        group=ET.SubElement(solo,SVG+"g",{"stroke-linejoin":"round"})
        for x,y,fill,sw in [(2,9,"#482731",8),(1,5,"#cb8651",7),(0,0,"#ffebbe",4.1)]:
            ET.SubElement(group,SVG+"use",{HREF:"#fr-word","transform":f"translate({x} {y})",
                          "fill":fill,"stroke":"#492932","stroke-width":str(sw)})
        ink=covers.raster(solo)
    else:
        ids={"#"+k for k in CUTS.get(flavor,"").split()}
        solo=deepcopy(root)
        def keep(parent):
            for el in list(parent):
                if el.tag==SVG+"defs" or el.get(HREF) in ids or el.get("data-headline"):
                    continue
                if not keep(el):
                    parent.remove(el)
            return len(parent)>0
        keep(solo)
        ink=covers.raster(solo).crop(covers.TRIM_2X)
    if not ink.getbbox():
        raise ValueError(f"Empty sleeve name for {locale} {flavor}")
    return ink.crop(ink.getbbox())
