"""Bake independently composable ends from the addon's original Blender renders."""
from pathlib import Path
import subprocess
from statistics import median
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps
from wrapper_stamps import label_palettes, print_field, wrapper_inks
from wrapper_outline import PEPPERMINT_FREQUENCY, keyboard_lip, keyboard_paper_edge

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Media"
SCALE = 80
CELL = (512, 256)
NAMES = {"ansi": "TypingKeysFull", "left": "TypingKeysLeft",
         "tartarus": "TartarusV2"}


def catalog(legacy=True):
    lua = """local h={}; assert(loadfile('Features/Devices/Layouts.lua'))('chocolatebars',h)
assert(loadfile("scripts/legacy_tartarus.lua"))("chocolatebars",h)
    assert(loadfile('UI/Themes/Palettes.lua'))('chocolatebars',h)
    for _,p in ipairs(h.ui.themeOrder) do print('flavor',p.artwork,p.bare) end
    for id,l in pairs(h.layouts) do print('layout',id,l.width,l.height,l.wrapWidth)
    for _,k in ipairs(l.keys) do print('key',id,k.x,k.y,k.w,k.h) end end"""
    if not legacy:
        lua = lua.replace('assert(loadfile("scripts/legacy_tartarus.lua"))("chocolatebars",h)', "")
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


def wrapper_dye(flavor, sample):
    # These wrapper colors have changed since the original renders.
    # Share the current swatch between the jacket and keyboard hems.
    if flavor in ("Espresso", "PeanutCups"):
        _, (paper, _) = label_palettes()[flavor]
        return paper
    return sample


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


def right_sleeve(wrapped, lip, header_tone):
    # Measure the broad light falloff on uninterrupted paper. Pair samples four
    # candy-stripe repeats apart so printed stripes and small sprinkles do not
    # become part of the lighting correction.
    separation=px(4/PEPPERMINT_FREQUENCY[1])
    center=(wrapped.height-1-separation)//2
    differences=[[],[],[]]
    for y in range(center-px(.10),center+px(.10)+1):
        for x in range(px(.12),px(.42)+1):
            upper,lower=wrapped.getpixel((x,y)),wrapped.getpixel((x,y+separation))
            for channel in range(3):
                differences[channel].append(upper[channel]-lower[channel])
    slopes=[median(d)/separation for d in differences]
    ramp=Image.new("RGB",(1,wrapped.height))
    ramp.putdata([tuple(round(128+offset+(2*y-wrapped.height+1)*s) for offset,s in zip(header_tone,slopes))
                  for y in range(wrapped.height)])
    # Reverse the light before turning the cuff. The mask keeps it off the
    # foil and molded squares. Grain, crimp lines and print keep their positions.
    colored=ImageChops.add(wrapped.convert("RGB"),ramp.resize(wrapped.size),offset=-128)
    colored.putalpha(wrapped.getchannel("A"))
    mask=Image.new("L",wrapped.size)
    hem=[(px(x),px(y)) for x,y in keyboard_paper_edge(lip)]
    ImageDraw.Draw(mask).polygon([(0,0),(hem[0][0],0),*hem,(hem[-1][0],wrapped.height),
                                  (0,wrapped.height)],fill=255)
    relit=Image.composite(colored,wrapped,mask.filter(ImageFilter.GaussianBlur(.7)))
    return relit.transpose(Image.Transpose.ROTATE_180)


def keyboard_ends(bare, wrapped, keys, extra, mold, match_left_sleeve, header_tone):
    rows = {}
    for x,y,w,h in keys:
        rows.setdefault(y, []).append((x,w))
    rows = [(y, sorted(keys)) for y,keys in sorted(rows.items())]
    pitch = len(rows[0][1])
    joined = Image.new("RGBA", (bare.width+extra, bare.height))
    right = joined.copy()
    right.paste(bare)
    first_y, first_row = rows[0]
    margin = .17+.009  # The chassis rim plus the Blender sleeve overhang.
    top = first_y-margin
    bottom = max(y+h for _,y,_,h in keys)+margin
    lip = keyboard_lip(top,bottom,first_row[0][0])
    sleeve = right_sleeve(wrapped,lip,header_tone)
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
        # Seal the joint with one source pixel of gutter on each side. Two
        # separately filtered edges otherwise show the world between them.
        joined.paste(section,(start,top))
        joined.paste(section.crop((0,0,1,section.height)),(start-1,top))
        joined.paste(section.crop((section.width-1,0,section.width,section.height)),(end,top))
        if i:
            # The stagger also leaves a horizontal cut between adjacent rows.
            joined.paste(joined.crop((previous_start-1,top-1,start-1,top)),(previous_start-1,top))
            joined.paste(joined.crop((previous_end+1,top,end+1,top+1)),(previous_end+1,top-1))
        previous_start,previous_end = start,end
        # Extend the real mold at its original pitch. Sampling the same
        # row preserves the flavor's face, bevel, and horizontal gutters.
        if match_left_sleeve:
            # The opposite row's first gutter lines up with this row's last gutter.
            # Copy its actual exposed chocolate fragments, all outside the last key.
            x=start+last
            span=right.width-x
            right.paste(sleeve.crop((sleeve.width-span,top,sleeve.width,bottom)),(x,top))
        else:
            padding = mold.crop((start+SCALE,top,start+6*SCALE,bottom))
            for x in range(start+last, right.width, padding.width):
                right.paste(padding,(x,top))
    right.paste(sleeve,(right.width-wrapped.width,0),
                mask.transpose(Image.Transpose.ROTATE_180))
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


def bake(only=None):
    flavors, layouts = catalog()
    if only is not None:flavors={only:flavors[only]}
    inks = wrapper_inks()
    for flavor,plain in flavors.items():
        w,h,_,_ = layouts["left"]
        sleeve = load(flavor,NAMES["left"],(px(w),px(h)))
        paper = sleeve.getpixel((px(.19),px(1.75)))
        hem = wrapper_dye(flavor, paper)
        # Carry the title strip's ink-contrast adjustment into the adjoining gradient.
        exposure=print_field(paper,inks[flavor])
        header_tone=[c*(exposure-1) for c in paper[:3]]
        full_w,full_h,_,_ = layouts["ansi"]
        mold = load(plain,NAMES["ansi"],(px(full_w),px(full_h)))
        for layout,name in NAMES.items():
            w,h,wrap_width,keys = layouts[layout]
            size = (px(w),px(h))
            bare = load(plain,name,size)
            wrapped = load(flavor,name,size)
            extra = px(wrap_width)-size[0]
            joined,right = (pad_ends(bare,sleeve,extra) if layout=="tartarus"
                            else keyboard_ends(bare,wrapped,keys,extra,mold,layout=="left",header_tone))
            split = round(size[0]/2)
            both = right.copy()
            both.paste(wrapped.crop((0,0,split,size[1])),(0,0))
            parts = [joined.crop((0,0,split,size[1])),
                     joined.crop((split,0,joined.width,size[1])),
                     right.crop((split,0,right.width,size[1])),
                     rails(both,hem)]
            atlas = Image.new("RGBA",(CELL[0]*2,CELL[1]*2))
            for i,part in enumerate(parts):
                cell = part.resize(CELL,Image.Resampling.LANCZOS)
                if i < 2 and layout != "tartarus":
                    # Keep the internal cut opaque up to the gutter. Filtering
                    # its alpha twice leaves translucent rings along the join.
                    cell.putalpha(part.getchannel("A").resize(CELL,Image.Resampling.NEAREST))
                atlas.paste(cell,((i%2)*CELL[0],(i//2)*CELL[1]))
            atlas.save(MEDIA/(flavor+name+"Ends.tga"))
    print(f"Baked independent seams, right sleeves and wrapper hems for {len(flavors)} flavors.")


if __name__ == "__main__":
    bake()
