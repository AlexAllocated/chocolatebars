"""Cut the printed sheet and its folded ends from one print run.
The cell positions use the HUD deck as origin, including the measured front wall.
No key legends or translated lettering are part of the disposable paper.
"""
from io import BytesIO
import subprocess
from bites import pack_sides
from cast import root, out, blp, compress, foils
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import sys
import wrapper_headers as headers
from bar_edges import catalog, load, NAMES, px, wrapper_dye
from wrapper_stamps import wrapper_inks
from tartarus_sampler import sampler_geometry, sampler_cocoa, bake_paper
from cuff_masks import LEFT_INSET, keyboard_rows, keyboard_lip, keypad_lip, paper_cut, write_masks

LP=Image.Resampling.LANCZOS
flavors,layouts=catalog()
inks=wrapper_inks()
finger,cuff,insets,finger_keys=sampler_geometry()
height=4.335
widths={d:sum(k[1]==layouts[d][3][0][1] for k in layouts[d][3]) for d in ('ansi','left')}

def rgba(a):
    return Image.fromarray(np.clip(a,0,255).astype('uint8')).convert('RGBA')

def silk(flavor,base):
    """The light rolls off the front of the slab into a narrow, gilt return."""
    w,h=1024,512
    y,x=np.mgrid[0:h,0:w]/np.array([h-1,w-1])[:,None,None]
    c=np.array(base[:3],dtype=float)
    c=c+(c-c.mean())*.18
    if flavor=='Chocolate':c=np.array((187.,25.,42.))
    c=np.asarray(wrapper_dye(flavor,c),dtype=float)
    # One painted fold instead of three competing stripes across the wall.
    # Reserve a flat edge at either end where the stationary cuffs join it.
    paper=c[None,None,:]*np.interp(y,
        [0,.18,.48,.74,.885,.916,.928,.935,.951,.968,.990,1],
        [1,1.03,1.07,.98,.89,.88,1.14,1.055,.77,.615,.49,.36])[...,None]
    inside=np.clip((np.minimum(x,1-x)-.185)/.14,0,1)
    inside=inside*inside*(3-2*inside)
    glow=.064*inside*np.exp(-((x-.48-y*.027)/.285)**2)
    paper=paper+glow[...,None]*[135,80,64]
    # A polished rolled shoulder, then one foil line above it.
    gloss=np.exp(-((y-.928)/.009)**2)
    paper+=gloss[...,None]*[31,21,15]
    line=np.clip((.006-np.abs(y-.902))/.003,0,1)
    paper+=line[...,None]*(np.array(foils[flavor])-paper)
    # Matte contact at the top blends into the last pixels of the header.
    fade=np.minimum(1,y/.08)[...,None]
    sheet=rgba(c[None,None,:]*(1-fade)+paper*fade)
    if flavor=="IceCream":
        # Use the same snow and cherry stripe on the moving sheet and
        # stationary ends. The fold below the stripe remains specular.
        source=root/"scripts/art/ice-cream-stock.svg"
        ink=subprocess.check_output(["rsvg-convert",str(source)])
        sheet.alpha_composite(Image.open(BytesIO(ink)))
    return sheet

def keyboard_print(stock):
    # The moving mask spans the sealed header and the overrun below the
    # molded bar. Extend the edge colors here so every strip uses ONE affine
    # texture transform, even when a strip begins halfway down the sheet.
    body=height+.38
    sheet=(body+.90)*126/115
    y=((np.arange(256)+.5)*sheet/256-.90)/body
    rows=np.clip(y*stock.height-.5,0,stock.height-1)
    data=np.asarray(stock.resize((512,stock.height),LP),dtype=float)
    a=np.floor(rows).astype(int)
    b=np.minimum(a+1,stock.height-1)
    return rgba(data[a]+(data[b]-data[a])*(rows-a)[:,None,None])

def rail(col,flavor):
    # The presentation box has a folded, straight rail, with no exposed keys.
    x=np.linspace(0,1,512)
    y=np.linspace(0,1,64)
    facing=np.interp(y,[0,.055,.14,.60,.88,.94,1],[.45,1.04,1,.89,.81,.55,.38])
    board=(facing[:,None,None]*np.array(col[:3]))*(1+.042*np.sin(x*10)[None,:,None])
    for row in (3,4,8,54,57):
        board[row]=np.array(foils[flavor])*(.9+.1*np.cos(x*12)[:,None])
    return rgba(board)

def camera(flavor):
    return Image.open(root/'.local/tablets'/flavor/'bakes/ansi-bare.png').convert('RGBA')

def sample(mold,x,y,w,h,size):
    def uv(a,b):return (a-.47)*mold.width/11.89,(b+.75)*mold.height/5.605
    return mold.transform(size,Image.Transform.EXTENT,(*uv(x,y),*uv(x+w,y+h)),Image.Resampling.BICUBIC)

def shoulder_atlas(flavor):
    # Carry the opening through the *whole* first row. A separate cut
    # across the exposed top corner used to leave a notch in the side.
    result=Image.new("RGBA",(1024,512))
    folder=root/'.local/tablets'/flavor/'bakes'
    shapes=(("ansi",.75,5.605),("tartarus",.83,5.815),("tartarusV2Pro",.79,6.605))
    for i,(shape,y0,h) in enumerate(shapes):
        with Image.open(folder/(shape+'-wrapped.png')) as raw:
            scale=raw.height/h
            strip=raw.convert("RGBA").resize((1024,168),LP,box=(0,(y0-.60)*scale,raw.width,(y0+1.4675)*scale))
            # Fade into the identical caps of the lower projection. This
            # also hides subpixel changes in the light from the camera shift.
            fade=np.interp(np.arange(168),[0,131,166],[1,1,0])
            strip.putalpha(Image.fromarray(np.rint(np.asarray(strip.getchannel('A'))*fade[:,None]).astype('uint8')))
            result.paste(strip,(0,i*168))
    blp(out/(flavor+'TabletCrown.blp'),result)

def box_tips(jacket,flavor,stock):
    # The top band of an open box peels diagonally away from the corner.
    # Leave the folded chocolate-colored board and fine foil fibers visible.
    for right in (False,True):
        sheet=rail(stock.getpixel((0,0)),flavor)
        # Sample the adjacent end of the continuous band at the join.
        sheet=sheet.crop((500 if right else 0,0,512 if right else 12,64)).resize((256,128),LP)
        y=np.linspace(0,1,128)
        seed=np.linspace(0,1,31)
        fibers=np.interp(y,seed,np.random.default_rng(782+right).uniform(-.042,.042,len(seed)))
        step=np.interp(y,[0,.14,.27,.36,.46,.62,.74,.84,1],[.74,.73,.64,.66,.56,.49,.35,.37,.11])
        cut=np.clip(step+fibers,.06,.95)*256
        if right:cut=256-cut
        base=Image.new('RGBA',sheet.size)
        # The inner foil lies beneath the printed paper, facing the opening.
        tip=torn(base,sheet,cut,not right,flavor,card=True)
        jacket.paste(tip,(512+256*right,256))
        # Store the matching offcut in the free space beside the two keypad
        # joints. Both the seal and the moving side flap use this same cut.
        scrap=torn(Image.new("RGBA",sheet.size),sheet,cut,right,flavor,card=True)
        jacket.paste(scrap.resize((192,128),LP),(640+192*right,384))

def carton_edges(keypad,width,split,insets):
    # Carry the light on each edge of the card or cracker out to its own paper tear.
    ends=[]
    for edge in (insets[0],split-insets[1]):
        col=round(edge*keypad.width/width)
        ends.append(keypad.crop((col,0,col+1,keypad.height)))
    return ends


def crown(flavor,stock):
    w,h,wrap,keys=layouts['ansi']
    seam=keys[0][0]-.0325
    # Only paper and its torn lining. Both heads are transparent over
    # the cast shoulder, including where a free end tears up to the top.
    body=Image.new('RGBA',(px(w),px(h)))
    cuts=widths
    colors=load(flavor,NAMES['left'],(px(layouts['left'][0]),px(height)))
    if flavor!='PeppermintBark':
        colors.paste(stock.getpixel((0,0)),(0,0,*colors.size))
    normal,torn,tips=headers.keyboard_header(body,colors,seam,.2,widths["ansi"],wrap-2*seam,
        set(cuts.values()),inks[flavor],cuff_starts=cuts if flavor=='PeppermintBark' else None,stagger=1.25,metal=foils[flavor],ice_trim=flavor=='IceCream')
    for suffix,options in [('SamplerHeaderSeal',dict(sealed=True)),('SamplerThumbHeader',dict(open_cuff=True))]:
        a,b,_=headers.keyboard_header(body,colors,seam,.2,widths["ansi"],wrap-2*seam,
            set(cuts.values()),inks[flavor],stagger=1.25,metal=foils[flavor],ice_trim=flavor=='IceCream',
            cuff_starts=cuts if flavor=='PeppermintBark' else None,**options)
        pair=Image.new('RGBA',(1024,256))
        for i,r in enumerate((a,b)):pair.paste(headers.keyboard_atlas(r,None),(0,128*i))
        blp(out/(flavor+suffix+'.blp'),pair)
    if flavor!='PeppermintBark':
        cocoa=sampler_cocoa(flavors[flavor])
        stock_edges=None
        if flavor in ("Smores","CookiesCream","MintChocolate","PeanutCups","IceCream"):
            # These breakaway keyboards carry a patterned base. Match the
            # return behind the paper wing to the legacy wrapped keypad.
            with Image.open(out/(flavor+"Sampler.blp")) as keypad:
                x=insets[0]/9.16
                y=(finger_keys["K1"][1]+1-.035)/4.63
                cocoa=keypad.getpixel((round(x*keypad.width),round(y*keypad.height)))[:3]
                if flavor in ("PeanutCups","Smores","IceCream"):
                    stock_edges=carton_edges(keypad,9.16,finger,insets)
        if stock_edges:
            from tartarus_v2_pro import geometry
            from tartarus_sampler import sampler_ends
            width,pro_height,split,wing,padding,pro_keys,_,_=geometry()
            with Image.open(out/(flavor+"SamplerV2Pro.blp")) as pro:
                sampler_ends(flavor,stock,cocoa,wing,padding,pro_height,pro_keys,split,rows=5,
                             name="SamplerV2Pro",stock_edges=carton_edges(pro,width,split,padding))
        bake_paper(flavor,stock,cocoa,cuff,insets,4.63,finger_keys,finger,stock_edges=stock_edges)
    # Only the two horizontal keyboard rows change. The legacy art generator
    # still owns the lower, sloped keypad cells in this source atlas.
    path=out/(flavor+'WrapperHeaderEnds.tga')
    atlas=Image.open(path).convert('RGBA')
    for i,strip in enumerate((normal,torn)):
        row=headers.keyboard_atlas(strip,tips.get('ansi'))
        atlas.paste(row,(0,256*i))
    if tips:
        atlas.paste(tips['left'],(0,256))
    atlas.save(path)

def torn(mold,field,lip,right,flavor,card=False):
    w,h=mold.size
    mask,line=paper_cut(w,h,lip,right)
    shadow=mask.filter(ImageFilter.GaussianBlur(w*.017)).point(lambda a:a*.73)
    mold.paste((33,8,3,255),(0,0,w,h),shadow)
    mold.paste(field,(0,0),mask)
    draw=ImageDraw.Draw(mold)
    metal=foils[flavor]
    shade=tuple(round(c*.42) for c in metal)
    highlight=tuple(round(c+(255-c)*.43) for c in metal)
    # The exposed cut on a folded cardboard rail is thicker than foil.
    scale=h*(.088 if card else .013)
    if card:
        draw.line(line,(103,54,28,255),width=round(scale*1.45),joint="curve")
    for mul,tone in [(1,shade),(.78,metal),(.44,highlight)]:
        draw.line(line,tone,width=max(1,round(mul*scale)),joint="curve")
    return mold

def end(mold,shoulder,stock,flavor,model=None):
    right=model is not None
    d=model or 'ansi'
    w,h,outer,keys=layouts[d]
    size=2.75
    body=h+.38
    W,H=512,920
    sleeve=Image.new('RGBA',(W,H))
    # Continue each physical row beneath the cut, right down to the wall.
    for i,(first,last) in enumerate(keyboard_rows(keys)):
        y=i+.1675 if i else 0
        start=last-outer+size if right else first
        x0=max(0,start-.022) if right else 0
        x1=size if right else start+.022
        top=round(H*y/body)
        bottom=round(H*(y+1+(0 if i else .1675))/body) if i<3 else H
        a,b=round(W*x0/size),round(W*x1/size)
        cell=sample(mold,first+4+x0-start,y,x1-x0,(bottom-top)*body/H,(b-a,bottom-top))
        if not i:
            # Continue the same extended, scored mold through the side fold.
            n=round(.295*H/body)
            cell.paste(sample(shoulder,first+4+x0-start,.30,x1-x0,.295,(b-a,n)),(0,0))
        sleeve.paste(cell,(a,top))
    lip=keyboard_lip(layouts,model,W,H)
    if flavor=='PeppermintBark':
        if right:
            field=Image.open(out/(flavor+NAMES[d]+'Ends.tga')).convert('RGBA')
            field=field.resize((W,H),LP,box=(field.width*.5*(1-size/(outer-w/2)),field.height*.5,field.width*.5,field.height))
        else:
            field=load(flavor,NAMES[d],(px(w),px(h))).resize((W,H),LP,box=(0,0,px(size),px(h)))
    else:
        span=stock.width*size/outer
        field=stock.resize((W,H),LP,box=(stock.width-span if right else 0,0,stock.width if right else span,stock.height))
    return torn(sleeve,field,lip,right,flavor).resize((256,256),LP)

def keypad_projection(pro):
    # Camera span, deck origin, projected foot, thumb end and finger end.
    if pro:return 'tartarusV2Pro',11.805,6.605,.79,5.67,11.19,7.04
    return 'tartarus',9.825,5.815,.83,4.85,9.16,6.48


def extension(flavor,pro,right,jacket,refill=False):
    # The shifted camera exposes the chocolate underneath the sleeve.
    device,width,height,y0,depth,edge,fingers=keypad_projection(pro)
    pose='-refillstock' if refill else '-stock'
    with Image.open(root/'.local/tablets'/flavor/'bakes'/(device+pose+'.png')) as raw:
        dx=raw.width/(width+2.8)
        dy=raw.height/(height+.6)
        def sample_side(a,b,top,bottom,size):
            return raw.convert('RGBA').resize(size,LP,box=((1.43+a)*dx,(y0+.30+top)*dy,(1.43+b)*dx,(y0+.30+bottom)*dy))
        if refill:
            # Include the half-texel guards sampled by samplerCuffs.
            pad=(depth+.35)/510
            return sample_side(fingers-insets[1],fingers+cuff,-.35-pad,depth+pad,(256,1024))
        if right:
            return sample_side(edge-insets[1],edge+cuff,-.35,depth,(256,1024))
        # At an inside seam the full keyboard die has a bevel at x=0.
        # The uncut die supplies that narrow strip at the top of the refill.
        join=sample_side(0,.215,-.9,1.1675,(64,128))
        jacket.paste(join,(512+64*pro,384))
        return sample_side(-cuff,LEFT_INSET,-.35,depth,(256,1024))

def keypad(stock,flavor,right,flat,pro,refill=False):
    # The entire Tartarus uses continuous unscored stock beneath the folds.
    w,h=flat.size
    width=cuff+(insets[1] if right else LEFT_INSET)
    base=flat.copy()
    # The camera catches one antialiased pixel of the lower edge. The
    # underside of the cuff extends through it, beneath the foil roll.
    # Keep the last layer of mint and the paperboard stripe on the refill.
    bleed=5 if refill else 12
    base.paste(base.crop((0,h-bleed-2,w,h-bleed-1)).resize((w,bleed)),(0,h-bleed))
    base.putalpha(255)
    lip,extra=keypad_lip(width,pro,right,w,h)
    if flavor=='PeppermintBark':
        orig=Image.open(out/(flavor+'SamplerEnds.blp')).convert('RGBA')
        field=orig.crop((256 if right else 0,0,512 if right else 256,512)).resize((w,h),LP)
    else:
        span=stock.width*width/8.44
        field=stock.resize((w,h),LP,box=(stock.width-span if right else 0,0,stock.width if right else span,stock.height))
    field=field.resize((w,h-extra),LP)
    shoulder=Image.new("RGBA",(w,h))
    shoulder.paste(field.crop((0,0,w,1)).resize((w,extra)),(0,0))
    shoulder.paste(field,(0,extra))
    field=shoulder
    field.putalpha(255)
    return torn(base,field,lip,right,flavor).resize((40 if refill else 128,256),LP)

def refill_ends(flavor,stock):
    """Free walls and right-hand sleeves share the spare 128 x 256 strip
    between the extended keyboard corners and the seven-column glow mask.
    Preserve all other BC3 blocks, including the three fracture plates.
    """
    folder=root/'.local/tablets'/flavor/'bakes'
    ends=Image.new("RGBA",(128,256))
    for pro in (False,True):
        device,width,height,y0,depth,_,edge=keypad_projection(pro)
        x=64*pro
        # Keep the top bevel when bare. A left wrapper instead reveals
        # the taller shoulder. Both join the same wall below the top row.
        for pose,top,bottom,row,rows in [('wrapped',-.90,.50,0,52),('bare',0,depth+.025,52,204)]:
            with Image.open(folder/(device+'-refill'+pose+'.png')) as raw:
                center=edge+.03
                dx,dy=raw.width/width,raw.height/height
                y=y0+(.30 if pose=='wrapped' else 0)
                # Put the endpoints at texel centers. The front wall's
                # horizontal layers must meet the full-resolution tablet.
                pad=(bottom-top)/(2*(rows-1))
                box=((center-insets[1])*dx,(y+top-pad)*dy,(center+.25)*dx,(y+bottom+pad)*dy)
                face=raw.convert('RGBA').resize((24,rows),LP,box=box)
                ends.paste(face,(x,row))
        sheet=extension(flavor,pro,True,None,refill=True)
        ends.paste(keypad(stock,flavor,True,sheet,pro,refill=True),(x+24,0))
    dest=out/(flavor+'BreakBacking.blp')
    data=bytearray(dest.read_bytes())
    assert len(data)==1172+1024*512
    blocks=compress(ends)
    for row in range(64):
        start=1172+(64+row)*4096+128*4
        data[start:start+512]=blocks[row*512:(row+1)*512]
    dest.write_bytes(data)


write_masks(out)
for f in sys.argv[1:] or flavors:
    mold=camera(f)
    shade=Image.open(out/(f+'TypingKeysLeft.tga')).convert('RGB')
    col=shade.getpixel((round(.19*shade.width/layouts['left'][0]),round(1.75*shade.height/height)))
    stock=silk(f,col)
    refill_ends(f,stock)
    shoulder_atlas(f)
    crown(f,stock)
    shoulder=Image.open(root/'.local/tablets'/f/'bakes/ansi-wrapped.png').convert('RGBA')
    jacket=Image.new('RGBA',(1024,512))
    for i,key in enumerate((None,'ansi','left')):
        jacket.paste(end(mold,shoulder,stock,f,key),(256*i,0))
    jacket.paste(keyboard_print(stock),(0,256))
    box_tips(jacket,f,stock)
    thumb=Image.new('RGBA',(256,512))
    for pro in (False,True):
        for right in (False,True):
            material=extension(f,pro,right,jacket)
            thumb.paste(keypad(stock,f,right,material,pro),(128*right,256*pro))
    blp(out/(f+'SamplerThumbEnd.blp'),thumb)
    blp(out/(f+'Jacket.blp'),jacket)
    pack_sides(f,root/'.local/tablets'/f/'bakes',False)
    blp(out/(f+'BoxRail.blp'),rail(stock.getpixel((0,0)),f))
    print(f,flush=True)
