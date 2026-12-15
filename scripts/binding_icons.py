"""Draw HandCaster's binding pictograms in the order used by the Lua catalog."""
import subprocess
from pathlib import Path
from PIL import Image, ImageDraw
from finish_media import direction_arrows

ROOT = Path(__file__).resolve().parents[1]
# Centerlines, solid silhouettes and circular details in a 24-unit square.
# Rounded strokes keep narrow features readable on a 20-pixel Tartarus tile.
ART = {
    "shortcut": ["L 13,17 5,17 5,7 12,7", "L 11,12 18,5", "L 13,5 18,5 18,10"],
    "run": ["D 16,5,2", "L 7,11 11,8 15,9 18,12 21,11", "L 14,9 11,14 15,17 13,21", "L 11,14 8,17 3,17", "L 3,8 6,8"],
    "stop": ["P 8,3 16,3 21,8 21,16 16,21 8,21 3,16 3,8", "C 8,11 16,11 16,13 8,13"],
    "walk": ["D 13,5,2", "L 8,12 11,9 14,9 16,13 19,13", "L 13,10 12,15 16,21", "L 12,15 8,21"],
    "follow": ["D 15,6,2", "L 11,13 13,10 16,10 19,13", "L 15,11 13,16 16,21", "L 13,16 9,20", "L 2,9 8,9 6,6", "L 8,9 6,12"],
    "sheath": ["P 8,14 17,4 21,3 20,8 11,16", "L 6,12 13,18", "L 9,15 4,21", "L 3,19 5,21"],
    "hide": ["L 3,12 7,8 11,6 15,7", "L 18,8 21,12 17,16 13,18 9,17", "D 12,12,2.6", "L 4,21 20,3"],
    "bag": ["L 5,9 19,9 20,20 4,20 5,9", "L 8,9 8,6 10,4 14,4 16,6 16,9", "L 8,14 16,14"],
    "map": ["L 3,6 9,3 15,6 21,3 21,18 15,21 9,18 3,21 3,6", "L 9,4 9,17", "L 15,7 15,20"],
    "compass": ["O 12,12,9", "P 16,7 13,15 8,17 11,9"],
    "quest": ["P 10,3 14,3 13.3,14 10.7,14", "D 12,19,2"],
    "book": ["L 12,7 8,5 3,5 3,17 8,17 12,19 16,17 21,17 21,5 16,5 12,7 12,19"],
    "talents": ["O 12,5,2.6", "O 5,18,2.6", "O 19,18,2.6", "L 12,8 12,11 5,11 5,15", "L 12,11 19,11 19,15"],
    "character": ["D 12,7,4", "P 4,20 5,15 9,12 15,12 19,15 20,20"],
    "flag": ["L 5,21 5,3", "P 6,4 13,3 19,6 17,9 20,12 13,10 6,11"],
    "coins": ["O 14,9,5", "L 5,11 4,14 5,17 8,19 11,19", "L 6,19 8,21 15,21 18,19 19,16"],
    "tools": ["L 5,20 16,8", "L 9,4 13,3 18,6 21,11 18,10 14,7", "L 4,7 8,11", "L 14,15 19,20"],
    "group": ["D 10,7,3.5", "D 18,8,2.7", "P 2,20 3,15 7,12 12,12 16,15 17,20", "P 16,13 19,13 22,16 22,19 19,19"],
    "chat": ["L 4,4 20,4 21,6 21,15 19,17 9,17 4,21 5,17 3,15 3,6 4,4", "L 7,10 17,10"],
    "reply": ["P 3,11 12,3 12,8 16,8 19,10 21,14 21,19 18,15 15,13 12,13 12,18"],
    "target": ["O 12,12,6.8", "D 12,12,2", "L 12,2 12,6", "L 12,18 12,22", "L 2,12 6,12", "L 18,12 22,12"],
    "friendly": ["O 12,12,9", "L 12,8 12,16", "L 8,12 16,12"],
    "focus": ["L 3,9 3,4 8,4", "L 16,4 21,4 21,9", "L 21,15 21,20 16,20", "L 8,20 3,20 3,15", "D 12,12,3"],
    "hand": ["P 4,13 6,12 9,15 9,5 11,3 13,5 13,10 15,9 17,10 19,10 21,12 20,18 17,21 10,21"],
    "attack": ["P 3,3 7,4 18,15 15,18 4,7", "L 13,18 18,13", "L 16,16 21,21", "P 20,3 20,7 14,12 12,10", "L 5,19 8,16"],
    "paw": ["D 5,10,2.3", "D 9,5.5,2.4", "D 15,5.5,2.4", "D 19,10,2.3", "P 5,17 8,13 10,10 14,10 16,13 19,17 18,20 14,20 12,19 9,20 6,20"],
    "plates": ["L 4,6 20,6 20,10 4,10 4,6", "L 7,15 17,15", "L 9,19 15,19"],
    "camera": ["L 3,8 7,8 9,5 15,5 17,8 21,8 21,19 3,19 3,8", "O 12,13,3.5"],
    "zoomIn": ["O 10,10,6.5", "L 15,15 21,21", "L 7,10 13,10", "L 10,7 10,13"],
    "zoomOut": ["O 10,10,6.5", "L 15,15 21,21", "L 7,10 13,10"],
    "view": ["L 2,12 6,8 12,6 18,8 22,12 18,16 12,18 6,16 2,12", "D 12,12,3"],
    "gear": ["O 12,12,6.5", "D 12,12,2.4", "L 12,3 12,6", "L 12,18 12,21", "L 3,12 6,12", "L 18,12 21,12", "L 5,5 7,7", "L 17,17 19,19", "L 5,19 7,17", "L 17,7 19,5"],
    "reload": ["L 19,9 16,5 11,4 7,6 4,11 5,16 9,19 14,20 18,17", "L 15,10 20,10 20,4"],
    "audio": ["P 3,9 7,9 12,4 12,20 7,15 3,15", "L 15,8 17,10 17,14 15,16", "L 18,5 21,9 21,15 18,19"],
    "music": ["L 8,17 8,7 19,4 19,14", "D 5.6,18,3", "D 16.5,15.5,3"],
    "mic": ["L 9,6 10,4 14,4 15,6 15,12 14,14 10,14 9,12 9,6", "L 6,11 7,15 10,17 14,17 17,15 18,11", "L 12,17 12,21", "L 9,21 15,21"],
    "trophy": ["P 7,4 17,4 16,11 14,14 10,14 8,11", "L 7,6 3,6 4,10 8,12", "L 17,6 21,6 20,10 16,12", "L 12,14 12,19", "L 8,20 16,20"],
    "collection": ["L 3,8 12,4 21,8 12,12 3,8", "L 3,12 12,16 21,12", "L 3,16 12,20 21,16"],
    "mount": ["P 4,19 7,12 13,7 14,3 16,6 19,4 18,9 21,14 19,17 15,14 13,16 13,21 4,21", "D 16,10,1", "C 15,9 17,9 17,11 15,11"],
    "exit": ["L 12,4 5,4 5,20 12,20", "L 10,12 21,12 17,8", "L 21,12 17,16"],
    "house": ["L 2,11 12,3 22,11", "L 5,9 5,20 10,20 10,15 14,15 14,20 19,20 19,9"],
    "bar": ["L 3,8 21,8 21,16 3,16 3,8", "L 9,8 9,16", "L 15,8 15,16"],
    "lock": ["L 8,10 8,7 10,4 14,4 16,7 16,10", "P 5,10 19,10 19,20 5,20", "C 11,13 13,13 13,17 11,17"],
}

def draw_icon(paths):
    scale = 8
    im = Image.new("RGBA", (24*scale, 24*scale))
    draw = ImageDraw.Draw(im)
    ink = "white"  # HandCaster applies the active theme to this atlas.
    for path in paths:
        op, *coords = path.split()
        points = [tuple(round(float(n)*scale) for n in xy.split(",")) for xy in coords]
        if op in ("O","D"):
            x,y,r = points[0]
            box = (x-r,y-r,x+r,y+r)
            draw.ellipse(box, outline=ink, width=2*scale, fill=ink if op=="D" else None)
        elif op=="L":
            draw.line(points,fill=ink,width=2*scale,joint="curve")
            for x,y in (points[0],points[-1]):
                draw.ellipse((x-scale,y-scale,x+scale,y+scale),fill=ink)
        else:
            draw.polygon(points,fill=(0,0,0,0) if op=="C" else ink)
    # A transparent gutter prevents filtering into an adjacent atlas cell.
    cell = Image.new("RGBA", (64, 64))
    cell.paste(im.resize((60, 60), Image.Resampling.LANCZOS), (2, 2))
    return cell

def cursor(glyph):
    # SetCursor has no atlas/UV support. Give the white key symbol a small
    # cocoa backing and a fine rim so it reads on both dark and pale keys.
    face = Image.new("RGBA", (128, 128))
    draw = ImageDraw.Draw(face)
    draw.rounded_rectangle((2, 2, 125, 125), 22, fill="#190d09")
    draw.rounded_rectangle((7, 7, 120, 120), 17, fill="#402319", outline="#ffda93", width=5)
    face.alpha_composite(glyph.resize((112,112), Image.Resampling.LANCZOS), (8,8))
    return face.resize((32,32), Image.Resampling.LANCZOS)


def bake():
    query = 'local h={}; assert(loadfile("BindingIcons.lua"))("chocolatebars",h); for _,r in ipairs(h.bindingGlyphs) do print(r[1]) end'
    names = subprocess.check_output(["lua5.1","-"],input=query,cwd=ROOT,text=True).splitlines()
    assert len(names)<=64 and set(names)==set(ART) and len(names)==len(ART)
    atlas = Image.new("RGBA",(512,512))
    cursors = ROOT/"Media"/"Cursors"
    cursors.mkdir(exist_ok=True)
    for i,name in enumerate(names):
        glyph = draw_icon(ART[name])
        atlas.paste(glyph, (i%8*64,i//8*64))
        cursor(glyph).save(cursors/f"{name}.tga")
    arrows = direction_arrows()
    for i in (0,2,4,6):
        x,y = i%4*64,i//4*64
        cursor(arrows.crop((x,y,x+64,y+64))).save(cursors/f"direction{i}.tga")
    atlas.save(ROOT/"Media"/"Bindings.tga")

if __name__=="__main__":
    bake()
