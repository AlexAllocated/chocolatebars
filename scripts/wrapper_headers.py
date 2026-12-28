"""Bake the decorative row and its printed-paper field from the existing device renders."""
from io import BytesIO
from blp import blp
from tartarus_sampler import sampler_cocoa
from math import cos, pi, sin
from random import Random
import subprocess
from PIL import Image, ImageDraw, ImageFilter, ImageOps
from bar_edges import ROOT, MEDIA, NAMES, SCALE, catalog, load, px
from wrapper_stamps import luminance, mix, print_field, shade, wrapper_inks
from wrapper_outline import PEPPERMINT_FREQUENCY

# Each pair of rows holds the keyboard header and the contoured Tartarus header.
# The lower pair exposes the chocolate beneath the paper at the open ends.
W, H = 1024, 128
LEFT, END = 96, 896
RESAMPLE = Image.Resampling.LANCZOS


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


def peppermint_paper(sleeve, ink):
    # Sample a full stripe repeat from the printed side sleeve. Using the mold's
    # board-space projection carries its actual colors and stripe widths onto the top.
    sample_x, start_y = .20, 1.55
    pitch_x, pitch_y = PEPPERMINT_FREQUENCY
    colors = [sleeve.getpixel((px(sample_x),px(start_y+t/(256*pitch_y)))) for t in range(256)]
    # Leave room for the Lanczos filter at the boundary between red and white.
    colors = [shade(c,1.04*print_field(c,ink)) for c in colors]
    # Screen the red ink across the fold where the names are printed. Stripe
    # phase and full-strength ink at the crimp and tear continue into the cuffs.
    plain = max(colors,key=luminance)
    screened = []
    for y in range(H):
        t = max(0,min(1,(y-6)/21,(87-y)/19))
        amount = .64*t*t*(3-2*t)
        screened.append([mix(c,plain,amount) for c in colors])
    def paint(column, phase_at_deck, edge, foil, cuff, stock):
        for y in range(H):
            if y>edge and (not cuff or y<=edge+foil):
                continue
            world_y=(y+.5)/H-.90
            phase=phase_at_deck-pitch_x*sample_x+pitch_y*(world_y-start_y)
            color=screened[y][int((phase%1)*256)]
            light=column.getpixel((0,y))[0]/stock[0]
            column.putpixel((0,y),shade(color,light))
        return column
    return paint


def header_cycles(u,count):
    # Both a five-key half and a full number row end on a whole stripe repeat.
    return 8*min(u,5)/5+11*max(0,u-5)/(count-5)


def keyboard_header(bare, sleeve, seam, first_y, count, columns, ends, ink, cuff_starts=None, stagger=0, sealed=False, flat=None, metal=None, open_cuff=False, ice_trim=False):
    pitch_x, pitch_y = PEPPERMINT_FREQUENCY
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
    if flat is not None:
        # The thumb housing is a solid piece. Keep the same printed paper
        # and foil lighting above it as the neighboring finger refill.
        strip.paste((*flat,255),(0,0,end,H))
        torn.paste((*flat,255),(0,0,end,H))
    paper = sleeve.getpixel((px(.19), px(1.75)))
    sheen = -.006 if ink[0]>128 else .042
    field = print_field(paper,ink,6.5)
    rng = Random(2431)
    # A half keyboard uses five cells from this strip. Finish each half on
    # the same fold so the neighboring flavor and either flap line up.
    knots = [rng.uniform(-.035,.035) for _ in range(32)]
    draw = ImageDraw.Draw(strip)
    pattern = peppermint_paper(sleeve,ink) if cuff_starts else None
    right_cuffs = {device:Image.new("RGBA",(LEFT,H)) for device in cuff_starts or ()}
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
        if x<LEFT and open_cuff and not sealed:
            # Leave the underside clear over the cast shoulder. The foil
            # meets the vertical side cut without a rectangular backing.
            edge=round(H*(.73+.045+knots[0]+.27*cuff+.013*sin(27*cuff)))
        elif x<LEFT:
            draw.line((x,0,x,H-1),fill=shade(paper,.94))
            # The continuation is paper down to the colored end, behind the tear.
            edge=round(edge+(H-edge)*cuff)
        edge=H-1 if sealed else min(H-1,edge)
        for y in range(edge+1):
            # Pressed upper fold and fine ridges, with a quiet field for the ink.
            light = 1+sheen*(1-y/H)+.009*sin(x*.029+y*.007)
            # Blend back to the original paper at the crimp and torn foil.
            light *= 1+(field-1)*min(1,y/19,max(0,(edge-y)/12))
            if y<2: light*=.75
            elif y<5: light*=1.15
            elif y<10: light*=.97+.035*cos((x+y)*pi/4)
            elif y==10: light*=.94
            elif not sealed and y>=edge-1: light*=.80
            draw.point((x,y),fill=shade(paper,light))
        if ice_trim:
            # Print the rail before cutting the curved end out of the paper.
            draw.line((x,6,x,17),fill="#fffce8")
            draw.line((x,9,x,14),fill="#d62a43")
        if not sealed and cuff<.98:
            for dy in range(1,foil+1):
                # Alternating light and shadow planes keep the foil legible at HUD size.
                glint=sin(x*.089+dy*.41)+.65*cos(x*.24-dy*.51)
                value=round(202+24*glint) if dy<foil else 126
                tone=tuple(round(c*value/255) for c in metal) if metal else (max(0,value-8),value,min(255,value+5))
                draw.point((x,edge+dy),fill=(*tone,255))
        if pattern:
            column=strip.crop((x,0,x+1,H))
            if x<LEFT:
                # The outside cuffs use different widths. Turn the paper through
                # 180 degrees on the right, just like the physical side sleeve.
                frac=(x+.5)/LEFT
                world_x=.021+frac*(seam-.021)
                right_x=.021+frac*(seam+stagger-.021)
                phase=pitch_x*world_x
                for device,start in cuff_starts.items():
                    # Ease the stripe spacing across the fold so it meets the center
                    # print at the inner seam and the rotated side sleeve at the outside.
                    outer=.43-pitch_y*sleeve.height/SCALE
                    inner=outer-pitch_x*(seam+stagger)
                    shift=(pitch_x*seam+header_cycles(start,count)-inner+.5)%1-.5
                    right_phase=outer-pitch_x*right_x+frac*shift
                    right=pattern(column.copy(),right_phase,edge,foil,not open_cuff,paper)
                    right_cuffs[device].paste(right,(LEFT-1-x,0))
            else:
                phase=pitch_x*seam+header_cycles(u,count)
            # On open cuffs the area past the foil is transparent. Printing
            # a stripe there would turn zero-alpha black into an opaque wedge.
            strip.paste(pattern(column,phase,edge,foil,x<LEFT and not open_cuff,paper),(x,0))
        # Only the terminal cells of a five- or twelve-key run sample this
        # version. Copy the existing foil lip onto the rising paper edge.
        distance = min(u, abs(5-u), abs(count-u))
        if sealed:
            # A partially consumed end was already open. Continue its upper
            # cut into the corresponding open side of the closed sampler lid.
            column=strip.crop((x,0,x+1,H))
            at_deck=.055 if u<1 else .055+.32+.05*sin(53)+.027*sin(103)
            for y in range(H):
                t=max(0,min(1,(y/H-.54)/.36))
                inset=.68*(1-t)+at_deck*t
                if distance<inset: column.putpixel((0,y),(0,0,0,0))
            torn.paste(column,(x,0))
            continue
        tip = torn_edge(distance, edge)
        if tip >= edge:
            torn.paste(strip.crop((x,0,x+1,H)),(x,0))
        elif tip + foil >= 0:
            if tip > 1:
                torn.paste(strip.crop((x,0,x+1,tip-1)),(x,0))
            lip = strip.crop((x,edge-1,x+1,edge+foil+1))
            torn.paste(lip,(x,tip-1))
    return strip, torn, right_cuffs


def keyboard_atlas(strip,right_cuff):
    atlas=Image.new("RGBA",(W,H))
    cuff=strip.crop((0,0,LEFT,H))
    atlas.paste(cuff)
    atlas.paste(strip.crop((LEFT,0,strip.width,H)).resize((END-LEFT,H),RESAMPLE),(LEFT,0))
    right = right_cuff if right_cuff is not None else ImageOps.mirror(cuff)
    atlas.paste(right.resize((W-END,H),RESAMPLE),(END,0))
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


def control_ring():
    # Bake coverage into the alpha channel (the ring is tinted at runtime).
    mask=Image.new("L",(256,256))
    ImageDraw.Draw(mask).ellipse((20,20,235,235),outline=255,width=12)
    ring=Image.new("RGBA",(64,64),"white")
    ring.putalpha(mask.filter(ImageFilter.GaussianBlur(2.8)).resize(ring.size,RESAMPLE))
    return ring


def bake(sampler_only=False):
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
    cuff_starts={device:layouts[device][2]-2*seam-stagger for device in ("ansi","left")}
    ends.update(cuff_starts.values())
    for flavor,bare in flavors.items():
        body=load(bare,NAMES["ansi"],(px(w),px(h)))
        sleeve=load(flavor,NAMES["left"],(px(lw),px(lh)))
        cuffs=cuff_starts if flavor=="PeppermintBark" else None
        closed,open_tip,closed_cuffs=keyboard_header(body,sleeve,seam,keys[0][1],count,columns,ends,inks[flavor],
                                                     cuff_starts=cuffs,stagger=stagger,sealed=True)
        seal=Image.new("RGBA",(W,2*H))
        seal.paste(keyboard_atlas(closed,closed_cuffs.get("ansi")),(0,0))
        seal.paste(keyboard_atlas(open_tip,closed_cuffs.get("ansi")),(0,H))
        blp(MEDIA/(flavor+"SamplerHeaderSeal.blp"),seal)
        smooth,smooth_tip,smooth_cuffs=keyboard_header(body,sleeve,seam,keys[0][1],count,columns,ends,inks[flavor],
                                                        cuff_starts=cuffs,stagger=stagger,flat=sampler_cocoa(bare))
        thumb=Image.new("RGBA",(W,2*H))
        thumb.paste(keyboard_atlas(smooth,smooth_cuffs.get("ansi")),(0,0))
        thumb.paste(keyboard_atlas(smooth_tip,smooth_cuffs.get("ansi")),(0,H))
        blp(MEDIA/(flavor+"SamplerThumbHeader.blp"),thumb)
        if sampler_only: continue
        normal,torn,right_cuffs=keyboard_header(body,sleeve,seam,keys[0][1],count,columns,ends,inks[flavor],
                                               cuff_starts=cuff_starts if flavor=="PeppermintBark" else None,stagger=stagger)
        pad=load(bare,NAMES["tartarus"],(px(pw),px(ph)))
        atlas=Image.new("RGBA",(W,4*H))
        for i,strip in enumerate((normal,torn)):
            atlas.paste(keyboard_atlas(strip,right_cuffs.get("ansi")),(0,2*i*H))
            atlas.paste(pad_header(strip,pad),(0,(2*i+1)*H))
        if right_cuffs:
            # Open keyboard tips sample only the middle of row three. Its two
            # first spare slot holds the stripe phase for both half keyboards.
            atlas.paste(right_cuffs["left"],(0,2*H))
        atlas.save(MEDIA/(flavor+"WrapperHeaderEnds.tga"))
    if sampler_only: return
    # The upper roll shows spiral faces. The lower roll shows the curved sheet alone.
    svg = ROOT / "scripts" / "art" / "foil-roll.svg"
    png = subprocess.check_output(["rsvg-convert", "-z", "4", str(svg)])
    Image.open(BytesIO(png)).convert("RGBA").resize((512,128),RESAMPLE).save(MEDIA/"FoilRollEnds.tga")
    # A small ink seal surrounds the functional lock. Its center is transparent.
    control_ring().save(MEDIA/"WrapperSeal.tga")
    print(f"Baked wrapper headers for {len(flavors)} flavors.")


if __name__=="__main__":
    bake()
