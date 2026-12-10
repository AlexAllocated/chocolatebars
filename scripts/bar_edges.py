"""Bake independently composable ends from the addon's original Blender renders."""
from pathlib import Path
import subprocess
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps
from wrapper_outline import keyboard_lip

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Media"
SCALE = 80
CELL = (512, 256)
NAMES = {"ansi": "TypingKeysFull", "left": "TypingKeysLeft",
         "right": "TypingKeysRight", "tartarus": "TartarusV2"}


def catalog():
    lua = """local h={}; assert(loadfile('Layouts.lua'))('chocolatebars',h)
    assert(loadfile('Palettes.lua'))('chocolatebars',h)
    for _,p in ipairs(h.ui.themeOrder) do print('flavor',p.artwork,p.bare) end
    for id,l in pairs(h.layouts) do print('layout',id,l.width,l.height,l.wrapWidth)
    for _,k in ipairs(l.keys) do print('key',id,k.x,k.y,k.w,k.h) end end"""
    flavors, layouts = {}, {}
    for line in subprocess.check_output(["lua5.1", "-"], input=lua, text=True, cwd=ROOT).splitlines():
        kind, key, *values = line.split()
        if kind == "flavor":
            flavors[key] = values[0]
        elif kind == "layout":
            layouts[key] = (*map(float, values), [])
        else:
            layouts[key][3].append(tuple(map(float, values)))
    return flavors, layouts


def px(x):
    return round(x * SCALE)


def load(prefix, name, size):
    with Image.open(MEDIA / (prefix + name + ".tga")) as im:
        return im.convert("RGBA").resize(size, Image.Resampling.LANCZOS)


def rails(body, paper):
    # Trace the exposed outline and inset the fine folded hems behind the keys.
    result = Image.new("RGBA", body.size)
    draw = ImageDraw.Draw(result)
    alpha = body.getchannel("A")
    for x in range(body.width):
        bounds = alpha.crop((x, 0, x+1, body.height)).point(lambda p: 255 if p > 135 else 0).getbbox()
        if not bounds:
            continue
        for start, direction in ((bounds[1], 1), (bounds[3]-1, -1)):
            for k, light in enumerate((.72, 1.14, .98, .84)):
                color = tuple(min(255, round(c*light)) for c in paper[:3])
                draw.point((x, start+direction*k), fill=(*color, 255))
    return result


def keyboard_ends(bare, wrapped, keys, extra, mold, layout):
    rows = {}
    for x,y,w,h in keys:
        rows.setdefault(y, []).append((x,w))
    rows = [(y, sorted(keys)) for y,keys in sorted(rows.items())]
    pitch = len(rows[0][1])
    joined = Image.new("RGBA", (bare.width+extra, bare.height))
    right = joined.copy()
    right.paste(bare)
    # Turn the torn paper and bean half a turn to put the broad fold at the upper right.
    sleeve=wrapped.transpose(Image.Transpose.ROTATE_180)
    first_y, first_row = rows[0]
    margin = .17+.009  # The chassis rim plus the Blender sleeve overhang.
    top = first_y-margin
    bottom = max(y+h for _,y,_,h in keys)+margin
    lip = keyboard_lip(top,bottom,first_row[0][0])
    mask = Image.new("L",wrapped.size)
    # Keep the original foil bevel and its narrow cast shadow at the cut.
    contour = [(px(x+.027),px(y)) for x,y in lip]
    ImageDraw.Draw(mask).polygon([(0,0),(contour[0][0],0),*contour,
                                  (contour[-1][0],bare.height),(0,bare.height)], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(.7))
    for i,(y,keys) in enumerate(rows):
        top = 0 if i == 0 else px(y-(1-.935)/2)
        bottom = bare.height if i == len(rows)-1 else px(rows[i+1][0]-(1-.935)/2)
        start = px(keys[0][0]-(1-keys[0][1])/2)
        end = start + px(pitch)
        # The first and last half-gutters become interior mold seams. Extend
        # short letter rows with decorative squares, never additional buttons.
        section = bare.crop((start,top,end,bottom))
        interior = bare.crop((start+px(1),top,start+px(2),bottom))
        trim = px((1-keys[0][1])/2)
        last = px(len(keys))
        # Fill only the missing perimeter under the original active cells.
        # Retain the key faces and their flavor-specific markings at the join.
        backing = Image.new("RGBA",(last,section.height))
        for n in range(len(keys)):
            backing.paste(interior,(px(n),0))
        backing.alpha_composite(section.crop((0,0,last,section.height)))
        section.paste(backing,(0,0))
        section.paste(interior.crop((0,0,trim,interior.height)), (0,0))
        section.paste(interior.crop((interior.width-trim,0,interior.width,interior.height)), (last-trim,0))
        for n in range(len(keys),pitch):
            # These missing letters are a narrow scored chocolate bridge,
            # visually distinct from the playable keycaps.
            chocolate = interior.crop((0,0,1,interior.height)).resize(interior.size)
            section.paste(chocolate,(px(n),0))
            score = chocolate.crop((0,0,px(.025),chocolate.height))
            section.paste(ImageEnhance.Brightness(score).enhance(.82),(px(n),0))
        joined.paste(section,(start,top))
        # Extend the real mold at its original pitch. Sampling the same
        # row preserves the flavor's face, bevel, and horizontal gutters.
        if layout == "left":
            # The opposite row's first gutter lines up with this row's last gutter.
            # Copy its actual exposed chocolate fragments, all outside the last key.
            x=start+last
            span=right.width-x
            right.paste(sleeve.crop((sleeve.width-span,top,sleeve.width,bottom)),(x,top))
        else:
            padding = mold.crop((start+SCALE,top,start+6*SCALE,bottom))
            for x in range(start+last, right.width, padding.width):
                right.paste(padding,(x,top))
    mask = mask.transpose(Image.Transpose.ROTATE_180)
    if layout == "right":
        # Bring the paper in by each row's missing columns. Ease into the new
        # edge around the preceding key’s lower corner, preserving the bean and foil.
        transitions = [(y - .28, len(previous)-len(current))
                       for (_, previous), (y, current) in zip(rows, rows[1:])
                       if len(current) < len(previous)]
        for line in range(right.height):
            inset = 0
            for start, columns in transitions:
                t = min(1, max(0, (line/SCALE-start) / 1.05))
                inset += columns * t*t*(3-2*t)
            edge = right.width - px(inset)
            band = (0, line, sleeve.width, line+1)
            right.paste(sleeve.crop(band), (edge-sleeve.width, line), mask.crop(band))
            if edge < right.width:
                right.paste((0,0,0,0), (edge,line,right.width,line+1))
    else:
        right.paste(sleeve,(right.width-wrapped.width,0),mask)
    return joined,right


def pad_ends(bare, sleeve, extra):
    size = (bare.width+extra,bare.height)
    joined,right = Image.new("RGBA",size),Image.new("RGBA",size)
    joined.paste(bare); right.paste(bare)
    alpha = bare.getchannel("A").point(lambda p: 255 if p > 145 else 0)
    for y in range(bare.height):
        bounds = alpha.crop((0,y,bare.width,y+1)).getbbox()
        if not bounds:
            continue
        lo,hi = bounds[0],bounds[2]
        if .39 < y/bare.height < .62:
            # A chocolate tongue fills the gap between the two curved keypads.
            seam = px(.11) if y < .51*bare.height else 0
            draw = ImageDraw.Draw(joined)
            edge=min(y-.39*bare.height,.62*bare.height-y)
            light=.68 if edge<2 else 1.13 if edge<5 else .96
            for start,end,rim in ((seam,lo+2,lo+3),(hi-3,bare.width+seam,hi-4)):
                color=tuple(min(255,round(c*light)) for c in bare.getpixel((rim,y))[:3])
                draw.line((start,y,end,y),fill=(*color,255))
        sy = round((1-y/(bare.height-1))*(sleeve.height-1))
        # Only paper and foil, cropped before the real keyboard keys.
        first = (.68,1.18,1.43,1.93)[min(3,max(0,int(sy/SCALE-.167)))]
        strip = ImageOps.mirror(sleeve.crop((0,sy,px(first-.04),sy+1)))
        strip = strip.resize((px(.40),1),Image.Resampling.LANCZOS)
        right.alpha_composite(strip,(hi-px(.10),y))
    return joined,right


def bake():
    flavors, layouts = catalog()
    for flavor,plain in flavors.items():
        w,h,_,_ = layouts["left"]
        sleeve = load(flavor,NAMES["left"],(px(w),px(h)))
        paper = sleeve.getpixel((px(.19),px(1.75)))
        full_w,full_h,_,_ = layouts["ansi"]
        mold = load(plain,NAMES["ansi"],(px(full_w),px(full_h)))
        for layout,name in NAMES.items():
            w,h,wrap_width,keys = layouts[layout]
            size = (px(w),px(h))
            bare = load(plain,name,size)
            wrapped = load(flavor,name,size)
            extra = px(wrap_width)-size[0]
            joined,right = (pad_ends(bare,sleeve,extra) if layout=="tartarus"
                            else keyboard_ends(bare,wrapped,keys,extra,mold,layout))
            split = round(size[0]/2)
            both = right.copy()
            both.paste(wrapped.crop((0,0,split,size[1])),(0,0))
            parts = [joined.crop((0,0,split,size[1])),
                     joined.crop((split,0,joined.width,size[1])),
                     right.crop((split,0,right.width,size[1])),
                     rails(both,paper)]
            atlas = Image.new("RGBA",(CELL[0]*2,CELL[1]*2))
            for i,part in enumerate(parts):
                atlas.paste(part.resize(CELL,Image.Resampling.LANCZOS),
                            ((i%2)*CELL[0],(i//2)*CELL[1]))
            atlas.save(MEDIA/(flavor+name+"Ends.tga"))
            if layout=="tartarus":
                palm_size=(px(w),px(h+2.28))
                body=Image.new("RGBA",(both.width,palm_size[1]))
                body.paste(load(flavor,"TartarusPalm",palm_size))
                body.alpha_composite(both)
                rails(body,paper).resize((512,512),Image.Resampling.LANCZOS).save(MEDIA/(flavor+"TartarusPalmHems.tga"))
    print(f"Baked independent seams, right sleeves and wrapper hems for {len(flavors)} flavors.")


if __name__ == "__main__":
    bake()
