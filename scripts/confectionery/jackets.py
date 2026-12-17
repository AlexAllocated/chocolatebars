"""Cut the printed sheet and its folded ends from one print run.
The cell positions use the HUD deck as origin, including the measured front wall.
No key legends or translated lettering are part of the disposable paper.
"""
from cast import root, out, blp, foils
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
import sys
import wrapper_headers as headers
from bar_edges import catalog, load, NAMES, px
from wrapper_stamps import wrapper_inks
from tartarus_sampler import fold_profile, sampler_geometry, sampler_cocoa, bake_paper

LP=Image.Resampling.LANCZOS
flavors,layouts=catalog()
inks=wrapper_inks()
finger,cuff,insets,finger_keys=sampler_geometry()
# Reach past the external bevel. The first key starts at the next groove.
left_inset=.215
height=4.335
widths={'ansi':12,'left':5,'right':5}

def rgba(a):
    return Image.fromarray(np.clip(a,0,255).astype('uint8')).convert('RGBA')

def silk(flavor,base):
    """The light rolls off the front of the slab into a narrow, gilt return."""
    w,h=1024,512
    y,x=np.mgrid[0:h,0:w]/np.array([h-1,w-1])[:,None,None]
    c=np.array(base[:3],dtype=float)
    c=c+(c-c.mean())*.18
    if flavor=='Chocolate':c=np.array((187.,25.,42.))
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
    return rgba(c[None,None,:]*(1-fade)+paper*fade)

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
    def uv(a,b):return (a-.47)*mold.width/13.14,(b+.75)*mold.height/5.605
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
    # Carry the light on each edge of the card out to its own paper tear.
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
    normal,torn,tips=headers.keyboard_header(body,colors,seam,.2,12,wrap-2*seam,
        {5,12,*cuts.values()},inks[flavor],cuff_starts=cuts if flavor=='PeppermintBark' else None,stagger=1.25,metal=foils[flavor])
    for suffix,options in [('SamplerHeaderSeal',dict(sealed=True)),('SamplerThumbHeader',dict(open_cuff=True))]:
        a,b,_=headers.keyboard_header(body,colors,seam,.2,12,wrap-2*seam,
            {5,12,*cuts.values()},inks[flavor],stagger=1.25,metal=foils[flavor],
            cuff_starts=cuts if flavor=='PeppermintBark' else None,**options)
        pair=Image.new('RGBA',(1024,256))
        for i,r in enumerate((a,b)):pair.paste(headers.keyboard_atlas(r,None),(0,128*i))
        blp(out/(flavor+suffix+'.blp'),pair)
    if flavor!='PeppermintBark':
        cocoa=sampler_cocoa(flavors[flavor])
        stock_edges=None
        if flavor in ("Smores","CookiesCream","MintChocolate","PeanutCups"):
            # These breakaway keyboards carry a patterned base. Match the
            # return behind the paper wing to the legacy wrapped keypad.
            with Image.open(out/(flavor+"Sampler.blp")) as keypad:
                x=insets[0]/9.16
                y=(finger_keys["K1"][1]+1-.035)/4.63
                cocoa=keypad.getpixel((round(x*keypad.width),round(y*keypad.height)))[:3]
                if flavor=="PeanutCups":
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
        atlas.paste(tips['right'].resize((128,128),LP),(896,256))
    atlas.save(path)

def torn(mold,field,lip,right,flavor,card=False):
    w,h=mold.size
    line=[(round(x),y) for y,x in enumerate(lip)]
    outside=w if right else 0
    mask=Image.new('L',(w,h))
    ImageDraw.Draw(mask).polygon([(outside,0),*line,(outside,h)],255)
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
    # The last row of the QWERTY right hand contains just N and M.
    size=3.65 if model=='right' else 2.75
    depth=[]
    body=h+.38
    W,H=512,920
    sleeve=Image.new('RGBA',(W,H))
    # Continue each physical row beneath the cut, right down to the wall.
    for i,y in enumerate((0,1.1675,2.1675,3.1675)):
        first=.6475+[0,.5,.75,1.25][i]
        last=first+sum(1 for _,ky,_,_ in keys if abs(ky-i-.2)<.01)
        depth.append(outer-last if right else first)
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
    # Follow the last *playable* column. Leave a small bite of the
    # neighboring impression, never a whole unassigned-looking key.
    # Step away before an extending row and in after a receding one.
    y=np.linspace(0,body,H)
    cut=np.full_like(y,depth[0]-.23)
    for i in range(1,len(depth)):
        dy=y-(i+.1675)
        delta=depth[i]-depth[i-1]
        run=.24+.14*abs(delta)
        t=np.clip(dy/run+(1 if delta<0 else 0),0,1)
        cut+=delta*t*t*(3-2*t)
    fibers=np.arange(0,body+.045,.045)
    rng=np.random.default_rng(1482 if right else 517)
    cut+=np.interp(y,fibers,rng.uniform(-.045,.045,len(fibers)))+.036*np.sin(y*12)
    # At the corner, start underneath the header flap, then open out
    # toward the first row. Otherwise the cut leaves a square step.
    cut+=.205*np.clip((.49-y)/.39,0,1)
    cut[y<.5]=np.minimum(cut[y<.5],depth[0]-.045)
    for i,gap in enumerate(depth):
        center=(y>=i+.66)&(y<i+.85)
        assert np.all((gap-cut[center]>.09)&(gap-cut[center]<.40)),(d,i)
    assert cut.max()<size-.02
    if flavor=='PeppermintBark':
        if right:
            field=Image.open(out/(flavor+NAMES[d]+'Ends.tga')).convert('RGBA')
            field=field.resize((W,H),LP,box=(field.width*.5*(1-size/(outer-w/2)),field.height*.5,field.width*.5,field.height))
        else:
            field=load(flavor,NAMES[d],(px(w),px(h))).resize((W,H),LP,box=(0,0,px(size),px(h)))
    else:
        span=stock.width*size/outer
        field=stock.resize((W,H),LP,box=(stock.width-span if right else 0,0,stock.width if right else span,stock.height))
    return torn(sleeve,field,(size-cut if right else cut)*W/size,right,flavor).resize((256,256),LP)

def extension(flavor,pro,right,jacket):
    # Cast each side extension in place, with all finger and thumb controls
    # present. The shifted camera exposes the chocolate hidden by the sleeve.
    device='tartarusV2Pro' if pro else 'tartarus'
    width,height,y0,depth,edge=(11.805,6.605,.79,5.67,11.19) if pro else (9.825,5.815,.83,4.85,9.16)
    with Image.open(root/'.local/tablets'/flavor/'bakes'/(device+'-stock.png')) as raw:
        dx=raw.width/(width+2.8)
        dy=raw.height/(height+.6)
        def sample_side(a,b,top,bottom,size):
            return raw.convert('RGBA').resize(size,LP,box=((1.43+a)*dx,(y0+.30+top)*dy,(1.43+b)*dx,(y0+.30+bottom)*dy))
        if right:
            return sample_side(edge-insets[1],edge+cuff,-.35,depth,(256,1024))
        # At an inside seam the full keyboard die has a bevel at x=0.
        # The uncut die supplies that narrow strip at the top of the refill.
        join=sample_side(0,.215,-.9,1.1675,(64,128))
        jacket.paste(join,(512+64*pro,384))
        return sample_side(-cuff,left_inset,-.35,depth,(256,1024))

def keypad(stock,flavor,right,flat,pro):
    # The entire Tartarus uses continuous unscored stock beneath the folds.
    w,h=flat.size
    width=cuff+(insets[1] if right else left_inset)
    base=flat.copy()
    # The camera catches one antialiased pixel of the lower edge. The
    # underside of the cuff extends through it, beneath the foil roll.
    base.paste(base.crop((0,h-14,w,h-13)).resize((w,12)),(0,h-12))
    base.putalpha(255)
    height=5.67 if pro else 4.85
    extra=round(h*.35/(height+.35))
    depths=fold_profile(h-extra)[int(right)]
    depth=np.pad(np.array(depths),(extra,0),mode="edge")*w/width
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
    return torn(base,field,w-depth if right else depth,right,flavor).resize((128,256),LP)

for f in sys.argv[1:] or flavors:
    mold=camera(f)
    shade=Image.open(out/(f+'TypingKeysLeft.tga')).convert('RGB')
    col=shade.getpixel((round(.19*shade.width/layouts['left'][0]),round(1.75*shade.height/height)))
    stock=silk(f,col)
    shoulder_atlas(f)
    crown(f,stock)
    shoulder=Image.open(root/'.local/tablets'/f/'bakes/ansi-wrapped.png').convert('RGBA')
    jacket=Image.new('RGBA',(1024,512))
    for i,key in enumerate((None,'ansi','left','right')):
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
    blp(out/(f+'BoxRail.blp'),rail(stock.getpixel((0,0)),f))
    print(f,flush=True)
