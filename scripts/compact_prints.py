"""Art direction for keyboard pockets, Tartarus packs and joined wrapper sheets.

Each edition has its own type, illustration and caption positions. Positions are
(center x, center y, maximum width, maximum height) as percentages of the label.
Lettering, subjects and type retain their proportions. Small labels select separate
ink groups from the original scene and add their own screen-printed vignettes.
"""
from copy import deepcopy
from dataclasses import dataclass
from functools import lru_cache
from io import BytesIO
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageChops

ART = Path(__file__).resolve().parent / "art" / "compact_wrappers.svg"
FONTS = Path("/usr/share/fonts/truetype")
LANCZOS = Image.Resampling.LANCZOS


@dataclass(frozen=True)
class Design:
    colors: tuple  # Paper, shaded end, line ink, caption ink.
    caption: str
    left: tuple
    right: tuple
    refill: tuple
    face: str = "sans"


# Layouts are deliberately composed in the final shape. On one-hand keyboards
# the opposing shoulder leaves room for a different focal point. A refill has
# space for a second column without reducing the object or caption to fine print.
DESIGNS = {
    "Chocolate": Design(("#bc6356","#883f38","#f3c684","#fff0cc"),"Shake well.\nStand back.",
        ((53,26,85,32),(32,65,46,54),(73,67,36,23)), ((53,74,84,36),(32,33,49,49),(74,32,38,25)),
        ((67,39,58,41),(22,50,35,78),(67,71,52,22)), face="serif"),
    "DarkChocolate": Design(("#5b3b52","#352a3d","#d29f88","#ffe5c2"),"Best before sunrise.",
        ((49,26,75,31),(51,60,51,42),(50,85,77,10)), ((47,62,81,33),(57,29,49,39),(50,87,82,14)),
        ((32,42,51,59),(77,52,37,67),(34,81,54,14)),face="serif"),
    "WhiteChocolate": Design(("#f0e3b7","#c7d9bc","#658877","#285c52"),"Wear it on\nyour teeth.",
        ((52,27,78,36),(34,68,50,56),(75,64,35,28)), ((50,72,82,38),(67,29,40,40),(24,34,28,19)),
        ((67,43,59,52),(26,55,37,76),(67,79,47,23)),face="serif"),
    "PeanutButter": Design(("#492444","#241539","#efb971","#ffedbc"),"The herd strikes back!",
        ((54,23,88,32),(41,66,72,58),(79,74,29,18)), ((49,74,84,32),(62,31,65,51),(22,39,33,19)),
        ((68,45,56,55),(27,51,48,77),(69,81,42,13)),face="condensed"),
    "PeanutCups": Design(("#932905","#341414","#ffb80f","#ffe587"),"WHEN COWS\nFLY!",
        ((51,23,83,30),(41,66,72,58),(76,68,29,18)), ((50,72,81,29),(62,31,65,51),(21,41,29,19)),
        ((67,44,51,52),(27,51,48,77),(68,74,34,13)),face="condensed"),
    "CookiesCream": Design(("#365550","#253d3c","#d8b783","#fff3cb"),"Make this mug\nyour home.",
        ((51,29,87,45),(37,70,43,48),(74,70,38,25)), ((47,65,85,42),(66,28,41,44),(23,34,35,22)),
        ((36,43,55,53),(80,51,30,65),(40,82,61,13)),face="serif"),
    "Caramel": Design(("#a35330","#753823","#f4c875","#fff1b7"),"Binds when picked up.",
        ((51,30,89,27),(49,58,93,39),(49,84,83,13)), ((52,65,87,27),(51,35,94,44),(49,85,84,11)),
        ((50,27,75,28),(51,58,92,47),(50,85,74,11)),face="serif"),
    "MintChocolate": Design(("#30716e","#204848","#97d3bc","#eef7d5"),"Serve slightly\nchilled.",
        ((50,26,88,39),(32,69,52,53),(73,69,37,26)), ((52,70,87,41),(66,29,47,49),(25,33,37,25)),
        ((67,42,56,56),(25,52,40,77),(68,80,50,18)),face="condensed"),
    "ChocolateOrange": Design(("#efe0b0","#d69c58","#207562","#3d443a"),"CHOCOLATE ORANGE",
        ((46,31,76,40),(53,63,80,39),(51,87,75,8)), ((56,65,76,35),(45,30,83,44),(52,91,83,12)),
        ((31,43,55,62),(73,58,52,66),(32,82,47,14)),face="condensed"),
    "ChocolateCherry": Design(("#a63f55","#782f46","#f4bc97","#fff2cf"),"CHOCOLATE CHERRY FLOAT",
        ((51,24,76,32),(47,60,55,38),(50,85,73,9)), ((49,64,77,30),(57,28,51,39),(50,87,72,9)),
        ((68,43,51,52),(24,49,35,62),(68,78,50,11)),face="condensed"),
    "Smores": Design(("#344b52","#26373c","#ceac7b","#ffebbb"),"There were four of us.\nWe cast five shadows.",
        ((49,25,65,34),(51,57,88,40),(50,84,77,20)), ((51,58,64,33),(50,28,87,31),(50,83,78,20)),
        ((27,40,43,53),(71,53,57,66),(37,81,59,19)),face="serif"),
    "Honeycomb": Design(("#364c44","#243c36","#dfbb69","#fff0b0"),"ROYAL RESERVE",
        ((50,27,75,30),(51,60,69,37),(50,83,60,9)), ((49,70,74,34),(53,34,72,41),(50,92,68,9)),
        ((30,43,42,47),(75,52,38,57),(32,78,40,11)),face="condensed"),
    "Ruby": Design(("#925570","#673e57","#f1b5c2","#ffeddd"),"CUT · COLOR · CLARITY\nCHOCOLATE",
        ((51,25,73,29),(49,55,62,35),(50,80,69,14)), ((49,62,77,29),(56,29,63,41),(51,86,79,19)),
        ((70,36,46,44),(26,51,37,61),(70,73,44,20)),face="serif"),
    "Neapolitan": Design(("#f1d7c0","#e0b5a6","#97636f","#714345"),"NEAPOLITAN",
        ((53,24,77,26),(48,59,65,36),(50,85,67,9)), ((49,65,76,26),(55,28,68,38),(50,89,74,12)),
        ((32,43,50,42),(75,48,43,58),(36,78,47,13)),face="serif"),
    "Wafer": Design(("#295c58","#143e40","#e8bc82","#fff0c1"),"No eating the chips.",
        ((51,27,69,26),(50,58,63,31),(50,80,64,8)), ((49,62,70,24),(52,31,63,31),(50,81,66,10)),
        ((31,42,44,45),(76,47,40,48),(34,74,46,13)),face="serif"),
    "BirthdayCake": Design(("#e9bfd3","#c89db7","#775369","#55384b"),"ONE SLICE\nper test subject.",
        ((48,26,75,29),(55,55,62,41),(48,85,67,18)), ((53,67,84,28),(43,31,60,48),(62,88,58,16)),
        ((33,37,49,44),(74,52,50,72),(31,74,47,22)),face="mono"),
    "RedVelvet": Design(("#763b4d","#4d283b","#d3a377","#ffe3c7"),"RED VELVET",
        ((50,27,79,32),(49,59,68,43),(50,83,65,10)), ((48,66,82,33),(52,32,70,47),(49,89,68,11)),
        ((31,45,50,59),(72,51,49,68),(31,81,45,13)),face="serif"),
    "Coconut": Design(("#eacfac","#c89e7b","#558778","#235c51"),"TOASTED COCONUT",
        ((44,28,79,32),(55,63,80,54),(52,89,74,12)), ((56,63,75,31),(43,31,71,44),(51,87,73,12)),
        ((32,42,52,50),(72,56,46,70),(33,78,46,15)),face="condensed"),
    "Pistachio": Design(("#eddfa6","#d3c68a","#668571","#294e47"),"Bench vise\nsold separately.",
        ((55,24,83,32),(34,65,55,53),(77,70,36,25)), ((49,73,83,29),(68,31,44,45),(22,41,30,22)),
        ((67,39,55,40),(24,53,41,75),(65,74,51,25)),face="mono"),
    "Pretzel": Design(("#2e595a","#254349","#dfb981","#fbe5be"),"LUNCH",
        ((51,24,80,26),(49,55,61,44),(49,81,53,10)), ((49,69,78,25),(53,31,61,42),(50,87,65,10)),
        ((33,43,44,40),(76,50,31,55),(34,75,39,13)),face="serif"),
    "PeppermintBark": Design(("#ffebcd","#dcd8b5","#488976","#27685b"),"Walk the Dog",
        ((45,28,69,39),(52,59,85,34),(52,84,67,11)), ((59,61,72,42),(49,31,91,38),(49,88,72,14)),
        ((32,42,50,66),(72,58,53,52),(32,81,48,14)),face="serif"),
    "Ube": Design(("#635578","#403951","#d6a9bb","#ffedd6"),"Please rewind.",
        ((47,29,78,39),(53,63,79,45),(52,89,71,11)), ((54,67,78,35),(46,30,79,41),(50,89,71,11)),
        ((29,42,43,48),(75,52,42,60),(31,81,46,13)),face="mono"),
    "Espresso": Design(("#755749","#54433f","#d2a77f","#fff1cf"),'Coffee, “black”!',
        ((47,25,78,29),(51,55,85,40),(48,83,73,15)), ((54,64,77,26),(48,33,85,43),(52,85,73,15)),
        ((29,40,43,44),(74,51,42,58),(31,74,45,17)),face="serif"),
    "Brownie": Design(("#594145","#392f34","#bd926a","#f7dfb7"),"Only the worthy\nget the corner piece.",
        ((48,26,75,29),(57,56,67,37),(47,83,69,16)), ((55,64,78,29),(43,31,72,44),(51,86,77,18)),
        ((32,40,52,54),(74,53,47,70),(33,79,50,18)),face="serif"),
    "IceCream": Design(("#b8ecff","#5fa8d1","#f8fffe","#173559"),"Cold damage.\nIgnores armor.",
        ((49,27,76,31),(35,63,49,53),(75,62,32,21)), ((51,67,79,33),(64,31,49,50),(24,33,30,24)),
        ((31,38,46,46),(74,51,38,66),(31,74,43,16)),face="condensed"),
    "Macadamia": Design(("#f0e3bb","#decf9a","#739581","#355d51"),"Chocolate or nut?",
        ((47,26,72,30),(54,60,61,43),(49,86,70,11)), ((57,67,75,29),(44,33,66,49),(50,89,77,13)),
        ((31,40,44,44),(76,52,39,62),(32,78,48,16)),face="serif"),
}

NS = "{http://www.w3.org/2000/svg}"


def place(board, ink, slot):
    center_x, center_y, max_width, max_height = slot
    scale = min(max_width / 100 * board.width / ink.width,
                max_height / 100 * board.height / ink.height)
    size = (max(1, round(scale * ink.width)), max(1, round(scale * ink.height)))
    position = (round(center_x / 100 * board.width - size[0] / 2),
                round(center_y / 100 * board.height - size[1] / 2))
    board.alpha_composite(ink.resize(size, LANCZOS), position)


def caption_image(design, lettering=None):
    names={"sans":"liberation/LiberationSans-Bold.ttf","condensed":"dejavu/DejaVuSans-Bold.ttf",
           "serif":"liberation/LiberationSerif-BoldItalic.ttf","mono":"liberation/LiberationMono-Bold.ttf"}
    font=ImageFont.truetype(str(FONTS/names[design.face]),78)
    lines=(lettering or design.caption).splitlines()
    width=max(round(font.getlength(line)) for line in lines)+12
    tile=Image.new("RGBA",(width,len(lines)*88+8))
    draw=ImageDraw.Draw(tile)
    for i,line in enumerate(lines):
        draw.text((width/2,6+i*88),line,anchor="mt",font=font,fill=design.colors[3])
    return tile.crop(tile.getbbox())


def backing(source, flavor, design, width, height, edition):
    # The plates below are die lines, cartouches, corner ornaments and folds,
    # drawn for each product. Print them directly on the wrapper's paper.
    paper,shade,ink,_=design.colors
    art=source.find(f"{NS}g[@id='{flavor}']")
    svg=ET.Element(NS+"svg",width=str(width),height=str(height),viewBox="0 0 100 100",
                   preserveAspectRatio="none",fill="none")
    defs=ET.SubElement(svg,NS+"defs")
    grad=ET.SubElement(defs,NS+"linearGradient",id="paper",x2="0.30",y2="1")
    ET.SubElement(grad,NS+"stop",offset="0",attrib={"stop-color":paper})
    ET.SubElement(grad,NS+"stop",offset="1",attrib={"stop-color":shade})
    if art is None:
        raise ValueError("Missing compact die artwork for " + flavor)
    for element in art:
        applies=element.get("data-edition","").split()
        if applies and edition not in applies:
            continue
        # Reposition decorative tooling with the paper's shoulder. The
        # original illustration and wordmark are positioned separately.
        part = deepcopy(element)
        parent=svg
        if edition=="right" and element.get("data-turn")=="yes":
            parent=ET.SubElement(svg,NS+"g",transform="translate(100 0) scale(-1 1)")
        parent.append(part)
    for part in svg.iter():
        if part.get("fill") == "url(#paper)":
            part.set("fill-opacity", ".88")
    svg.set("color",ink)
    data=subprocess.check_output(["rsvg-convert"],input=ET.tostring(svg))
    with Image.open(BytesIO(data)) as image: return image.convert("RGBA")


# Two illustrations form a pair on the longest wrappers. The supporting copy
# belongs to the drawing next to it. The sign on a single thumb uses no fine print.
PRESS = {
    "Chocolate":      ("#dc8d60", "CREAMERY NO. 1", "BOTTLED IN MULGORE"),
    "DarkChocolate":  ("#ac677e", "NIGHT SHIFT", "MOONLIGHT ONLY"),
    "WhiteChocolate": ("#f4e6a5", "EAU DE BONBON", "ONE DROP"),
    "PeanutButter":   ("#ffd989", "NUT PATROL", "MULGORE"),
    "PeanutCups":     ("#e44c1c", "CUP SIGHTING", "MULGORE"),
    "CookiesCream":   ("#ac804f", "ROOM KEY", "MILK & BISCUIT INN"),
    "Caramel":        ("#c98849", "SOULBOUND", "PULL TO SHARE"),
    "MintChocolate":  ("#599e9b", "PACKED IN ICE", "DUN MOROGH"),
    "ChocolateOrange":("#efaf62", "FULL THROTTLE", "ORANGE FUEL"),
    "ChocolateCherry":("#cd6b82", "TWO CHERRIES", "SODA FOUNTAIN"),
    "Smores":         ("#d17f51", "COMMUNAL FIRE", "AFTER DARK"),
    "Honeycomb":      ("#bb9852", "ROYAL RESERVE", "UNDER LOCK"),
    "Ruby":           ("#cc7490", "CUSHION CUT", "INSPECT BY EYE"),
    "Neapolitan":     ("#e5c394", "THREE SCOOPS", "ONE SPOON"),
    "Wafer":          ("#a88355", "HOUSE ACE", "TABLE STAKES"),
    "BirthdayCake":   ("#e5a7ab", "ONE SLICE", "TEST CHAMBER"),
    "RedVelvet":      ("#bb805e", "TOP BILLING", "IN THE SPOTLIGHT"),
    "Coconut":        ("#dab986", "TOASTED", "CABIN BAGGAGE"),
    "Pistachio":      ("#c2c88b", "IN THE SHELL", "BENCH VISE"),
    "Pretzel":        ("#b78b60", "LUNCH KNOT", "CLOVE HITCH"),
    "PeppermintBark": ("#ecaaaa", "STRING TRICK", "PAW APPROVED"),
    "Ube":            ("#ab87a3", "SIDE A", "REWIND"),
    "Espresso":       ("#b19270", "COFFEE ORDER", "REPLICATOR"),
    "Brownie":        ("#a97455", "CORNER GUARD", "CORNER PIECE"),
    "IceCream":       ("#f65952", "COLD DAMAGE", "IGNORES ARMOR"),
    "Macadamia":      ("#d2b589", "EXHIBIT A", "CLOSE INSPECTION"),
}


@lru_cache(maxsize=None)
def vector_source(path):
    return ET.parse(path).getroot()


def vignette(flavor, variant):
    source = vector_source(ART.with_name("wrapper_vignettes.svg"))
    node = source.find(f"{NS}g[@id='{flavor}']/{NS}g[@data-side='{variant}']")
    if node is None:
        raise ValueError(f"Missing {flavor} illustration {variant}")
    svg = ET.Element(NS+"svg", width="600", height="450", viewBox=source.get("viewBox"),
                     fill="none", stroke=DESIGNS[flavor].colors[3])
    for prop in ("stroke-width","stroke-linecap","stroke-linejoin"):
        svg.set(prop, source.get(prop))
    art = deepcopy(node)
    for shape in art.iter():
        if shape.get("class") == "spot":
            shape.set("fill", PRESS[flavor][0])
    # Offset a darker impression behind the top ink, like the overprinted
    # shade on the original wordmarks. All the strokes remain vector-sharp.
    design_shadow = DESIGNS[flavor].colors[1]
    shadow = deepcopy(art)
    for shape in shadow.iter():
        shape.set("stroke", design_shadow)
        if shape.get("fill") and shape.get("fill") != "none":
            shape.set("fill", design_shadow)
    layer = ET.SubElement(svg,NS+"g",transform="translate(2.1 2.4)",opacity=".82")
    layer.append(shadow)
    svg.append(art)
    data = subprocess.check_output(["rsvg-convert"], input=ET.tostring(svg))
    with Image.open(BytesIO(data)) as image:
        ink = image.convert("RGBA")
        return ink.crop(ink.getbbox())


def stamp_panel(flavor, design, variant, ink, size, pictorial=False):
    # One impression directly on the larger sheet. Feather the underprint
    # around the ink; an opaque plaque would look pasted onto the panorama.
    board=Image.new("RGBA",size,design.colors[1])
    wash=Image.radial_gradient("L").resize(size,LANCZOS)
    board.putalpha(wash.point(lambda value: max(0,round(165*(1-(value/195)**2)))))
    if pictorial:
        place(board, ink, (50,50,68,64))
        return board
    place(board, ink, (50,44,56,49))
    caption = caption_image(design, PRESS[flavor][1 if variant=="a" else 2])
    place(board, caption, (50,76,64,10))
    return board


def editions(flavor, brand, scene):
    source = vector_source(ART)
    design = DESIGNS[flavor]
    brand = brand.crop(brand.getbbox())
    scene = scene.crop(scene.getbbox())
    caption = caption_image(design)
    obverse, reverse = (vignette(flavor, side) for side in ("a","b"))

    for edition in ("left","right","refill"):
        width = 960 if edition=="refill" else 640
        board = backing(source,flavor,design,width,640,edition)
        illustration = obverse if edition=="right" else scene
        for ink,slot in zip((brand,illustration,caption),getattr(design,edition)):
            place(board,ink,slot)
        yield edition,board.resize((1024 if edition=="refill" else 512,512),LANCZOS)

    # A narrow hang tag hangs vertically on a detached thumb. A single large
    # icon remains readable between the two torn shoulders; no upright scene
    # or blocks of fine print have to fit into an unusably narrow column.
    thumb = backing(source,flavor,design,360,600,"thumb")
    place(thumb,brand,(50,26,83,26))
    place(thumb,reverse,(50,62,76,42))
    yield "thumb",thumb.resize((256,512),LANCZOS)

    # The attached thumb adds a real side panel. Keep the finger-pack scene
    # together on the left and print the corresponding maker's seal on the
    # stock over the thumb controls. This is one continuous background plate.
    kit = backing(source,flavor,design,1260,600,"kit")
    if design.refill[0][0] < 50:
        brand_slot,scene_slot = (24,37,32,45),(56,49,27,61)
    else:
        brand_slot,scene_slot = (51,36,35,45),(19,50,25,61)
    place(kit,brand,brand_slot)
    place(kit,scene,scene_slot)
    caption_slot=(51,66,29,15) if flavor=="PeanutCups" else (brand_slot[0],76,36,18)
    place(kit,caption,caption_slot)
    place(kit,reverse,(81,47,19,39))
    place(kit,caption_image(design,PRESS[flavor][2]),(81,72,20,12))
    yield "kit",kit.resize((1024,512),LANCZOS)


def long_editions(flavor, full, field, brand_center, wide_width, pictorial=False):
    """Press new end-panel illustrations alongside the full-height approved scene.

    Place the first vignette on the shoulder opposite the wordmark.
    The longest sheets tell the other half of each flavor's two-drawing story.
    No scene ink, field texture or lettering is stretched to fill the extension.
    """
    design = DESIGNS[flavor]
    height = full.height
    panel_width = wide_width*2 - full.width
    panels = [stamp_panel(flavor,design,variant,vignette(flavor,variant),
                          (panel_width,height),pictorial) for variant in ("a","b")]
    # Let the scenery print nearly to the vignette. Small exterior margins
    # catch the tear at the end of a group without obscuring its interior art.
    panel_first = brand_center >= full.width/2
    # Continue only the unlettered scenery. The reflected bleed meets the
    # original field exactly at the splice, and feathers into the stock.
    wings=[]
    for right in (False,True):
        start=full.width-panel_width if right else 0
        wing=ImageOps.mirror(field.crop((start,0,start+panel_width,height)))
        alpha=wing.getchannel("A")
        fade=Image.new("L",(panel_width,1))
        fade.putdata([round(255*min(1,(x if not right else panel_width-1-x)/(panel_width*.22)))
                      for x in range(panel_width)])
        wing.putalpha(ImageChops.multiply(alpha,fade.resize(wing.size)))
        wings.append(wing)
    for edition,both in (("Wide",False),("Banner",True)):
        left=both or panel_first
        right=both or not panel_first
        width=full.width+(int(left)+int(right))*panel_width
        board=Image.new("RGBA",(width,height))
        board.alpha_composite(full,(panel_width if left else 0,0))
        if left:
            board.alpha_composite(wings[0])
            board.alpha_composite(panels[0 if panel_first else 1])
        if right:
            position=(width-panel_width,0)
            board.alpha_composite(wings[1],position)
            board.alpha_composite(panels[1 if panel_first else 0],position)
        yield edition,board.resize((2048,512),LANCZOS)
