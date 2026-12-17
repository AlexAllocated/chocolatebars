"""Bake ChocolateBars' startup peel. Run with Python, Pillow, NumPy, Lua 5.1 and c++."""
import argparse
import ctypes
from itertools import product
from math import pi
from pathlib import Path
from random import Random
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from blp import blp
from tartarus_sampler import bake as bake_sampler
from bar_edges import ROOT, MEDIA, NAMES, catalog
from wrapper_outline import PEPPERMINT_FREQUENCY, keyboard_lip
from cover_prints import generate as generate_prints
from peel_paper import generate as generate_paper_geometry

POSES, COLUMNS, ROWS = 48, 8, 8
TOP, HEIGHT_PAD = -.90, .47
L = Image.Resampling.LANCZOS

def smooth(v):
    x=np.clip(v,0,1)
    return x*x*(3-2*x)

def flavors():
    code='local H={}; assert(loadfile("Palettes.lua"))("chocolatebars",H); for _,p in ipairs(H.ui.themeOrder) do print(p.artwork,p.name) end'
    data=subprocess.check_output(['lua5.1','-'],input=code,text=True,cwd=ROOT)
    return dict(row.split('\t') for row in data.splitlines())

def sample(raw, u, v):
    """Sample the same normalized texel centers as a clamped HUD texture."""
    h, w = raw.shape[:2]
    ax = np.clip(u*w-.5, 0, w-1)
    ay = np.clip(v*h-.5, 0, h-1)
    ix, iy = ax.astype(int), ay.astype(int)
    nx, ny = np.minimum(ix+1, w-1), np.minimum(iy+1, h-1)
    fx, fy = (ax-ix)[..., None], (ay-iy)[..., None]
    return (1-fy)*((1-fx)*raw[iy, ix]+fx*raw[iy, nx]) + fy*((1-fx)*raw[ny, ix]+fx*raw[ny, nx])


def stock(flavor, device, layout):
    """One atlas per physical keyboard. The two join flags select its quadrant."""
    body_width, height, width, keys = layout
    striped = flavor == 'PeppermintBark'
    w, h = (512, 256) if striped else (256, 128)
    xx, yy = np.meshgrid((np.arange(w)+.5)/w, (np.arange(h)+.5)/h)
    x, y = xx*width, TOP+yy*(height+HEIGHT_PAD-TOP)
    seam = keys[0][0]-.0325
    pitch = 12 if device == 'ansi' else 5
    row = np.clip(y/height, .012, .988)
    left = np.asarray(Image.open(MEDIA/(flavor+NAMES[device]+'.tga')).convert('RGB'))
    right = np.asarray(Image.open(MEDIA/(flavor+NAMES[device]+'Ends.tga')).convert('RGB'))
    hdr = np.asarray(Image.open(MEDIA/(flavor+'WrapperHeaderEnds.tga')).convert('RGB'))
    lip_x, lip_y = np.transpose(keyboard_lip(.021, height-.021, keys[0][0]))
    # Stop just inside colored paper, beyond the edge of the closed cover but
    # before the stationary silver rim. Sample the existing flipped right cuff.
    left_limit = np.interp(y, lip_y, lip_x)-.145
    right_limit = width-np.interp(height-y, lip_y, lip_x)+.145

    def left_paper(at, vertical):
        return sample(left, at/body_width, vertical)

    def right_paper(at, vertical):
        return sample(right, .5*(at-body_width/2)/(width-body_width/2), .5+.5*vertical)

    left_color = left_paper(np.minimum(x, left_limit), row)
    right_color = right_paper(np.maximum(x, right_limit), row)
    center = (left_paper(np.full_like(x,.20),row)+right_paper(np.full_like(x,width-.20),row))*.5
    # The field at any internal join must be identical one physical snap pitch
    # away. This applies to the header fold as well as the body of the sheet.
    cell = (x-seam) % pitch
    header_v = np.clip((y-TOP)*.25,.04,.155)
    header = sample(hdr, (96+800*cell/13)/1024, header_v)
    left_flap = sample(hdr, np.clip((x-.021)/(seam-.021),0,1)*96/1024, header_v)
    flap_start = width-seam-1.25
    flap_x = np.clip((x-flap_start)/(width-.021-flap_start),0,1)
    # The header atlas carries a separately phase-aligned right flap for each hand.
    if striped and device != 'ansi':
        flap_u = flap_x*96/1024 if device=='left' else (896+128*flap_x)/1024
        right_flap = sample(hdr,flap_u,.5+header_v)
    else:
        right_flap = sample(hdr,(896+128*flap_x)/1024,header_v)
    header_weight = smooth((.22-y)/.36)
    # Above the top row the contact is printed header paper. Below it the side
    # sleeve owns the color, including its highlights and fine vertical grain.
    header_at_cuff = smooth(-y/.16)
    left_weight = 1-smooth((x-left_limit)/1.3)
    right_weight = 1-smooth((right_limit-x)/1.3)

    if striped:
        px, py = PEPPERMINT_FREQUENCY
        steps = np.arange(256)
        scan = (1.55+steps/(256*py))/height
        lhs = left_paper(np.full(256,.20),scan)
        rhs = right_paper(np.full(256,width-.20),scan)
        shift = min(range(256), key=lambda k: np.abs(lhs-rhs[(steps+k)%256]).mean())
        rhs = rhs[(steps+shift)%256]
        # Exactly eight repeats across a five-key hand, nineteen across ANSI.
        # Continue the pattern from the actual outer cuff at each end.
        phase = (seam-.20)*px + 8*np.minimum(cell,5)/5 + 11*np.maximum(cell-5,0)/7 + (y-1.55)*py
        phase += np.floor((x-seam)/pitch)*(19 if device=='ansi' else 8)
        left_delta = (x-.20)*px+(y-1.55)*py-phase
        right_delta = (x-width+.20)*px+(y-1.55)*py-phase-shift/256
        # Choose one whole-stripe offset per sleeve. Rounding per pixel would
        # cut a stripe in two where its phase difference crosses half a cycle.
        left_delta -= np.rint(left_delta[0,0])
        right_delta -= np.rint(right_delta[0,-1])
        left_weight = 1-smooth((x-left_limit)/2.1)
        right_weight = 1-smooth((right_limit-x)/2.1)
        header_weight = smooth((-.19-y)/.09)
        header_at_cuff = header_weight
        on_side = smooth((y+.04)/.095)
        left_contact = (1-smooth((x-left_limit)/.12))*on_side
        right_contact = (1-smooth((right_limit-x)/.12))*on_side

    atlas = Image.new('RGBA',(2*w,2*h))
    for joined_left, joined_right in product((False,True),repeat=2):
        lw = 0 if joined_left else left_weight
        rw = 0 if joined_right else right_weight
        if striped:
            index = (((phase+lw*left_delta+rw*right_delta)%1)*256).astype(int)
            body = (lhs[index]+rhs[index])*.5
            body += (lhs[index]-body)*np.asarray(lw)[...,None] + (rhs[index]-body)*np.asarray(rw)[...,None]
            lw = 0 if joined_left else left_contact
            rw = 0 if joined_right else right_contact
        else:
            body = center
        # Native pixels at the two visible cuffs, a repeatable material at a
        # snapped seam. Never scale the photographed cuffs to the chain width.
        l, r = np.asarray(lw)[...,None], np.asarray(rw)[...,None]
        paper = body*(1-l-r) + left_color*l + right_color*r
        fold = header_weight[...,None]*(1-l-r) + header_at_cuff[...,None]*(l+r)
        printed_header = header
        if not joined_left:
            printed_header = np.where((x<seam)[...,None], left_flap, printed_header)
        if not joined_right:
            printed_header = np.where((x>=flap_start)[...,None], right_flap, printed_header)
        paper += (printed_header-paper)*fold
        tile = Image.fromarray(np.rint(np.clip(paper,0,255)).astype('uint8')).convert('RGBA')
        atlas.paste(tile,(int(joined_left)*w,int(joined_right)*h))
    # Use the sleeves' lossless texture format: with very similar neighboring
    # gradients BC3's color quantization is visible at the cut, especially in HDR.
    atlas.save(MEDIA/(flavor+'PeelStock'+device.capitalize()+'.tga'))


class Sheet:
    def __init__(self,layout,device,left,right):
        _,self.h,self.width,keys=layout
        self.a,self.b=left,right
        self.pitch=12 if device=='ansi' else 5
        self.seam=keys[0][0]-.0325
        self.last=keys[-1][0]+keys[-1][2]
        self.bottom=self.h-.02
        self.roll_x=(self.seam+1.25 if left=='J' else 1.62 if left=='W' else self.seam+1.25-.12,
                     self.seam+1.25+self.pitch if right=='J' else self.width-.64 if right=='W' else self.last+.17)
        self.cw=256 if device=='ansi' else 128
        self.ch=128
        self.u,self.v=np.meshgrid(np.linspace(0,1,129),np.linspace(0,1,145))
        lip=keyboard_lip(.021,self.h-.021,keys[0][0])
        self.lip_y=np.array([p[1] for p in lip]);self.lip_x=np.array([p[0] for p in lip])
        rng=Random(2431)
        knots=np.array([rng.uniform(-.035,.035) for _ in range(32)])
        left_edge,right_edge=self.edges(np.full_like(self.u,-.15))
        x=left_edge+self.u*(right_edge-left_edge)
        phase=((x-self.seam)%5)/5
        tear=.045*np.cos(2*pi*phase)+.035*np.sin(6*pi*phase)+np.interp(phase*32,np.arange(33),np.r_[knots,knots[0]])
        self.top=TOP+.73+tear-.070
        self.flat_y=self.top+self.v*(self.bottom-self.top)
        a,b=self.edges(self.flat_y)
        self.flat_x=a+(b-a)*self.u

    def edges(self,y):
        row=np.searchsorted([1.1675,2.1675,3.1675],y)
        join=self.seam+np.take([0,.5,.75,1.25],row)
        # A wrap conceals just the silver lining. On an open end, the existing
        # upper cut runs down the face and lands inside the shortest chocolate row.
        curl=lambda z: np.interp(z,self.lip_y,self.lip_x)-.205
        t=np.clip((y+.18)/(self.bottom+.18),0,1)
        fiber=.038*np.sin(y*29)+.020*np.sin(y*58)+.030*np.sin(y*8)
        left=self.seam+.78+.73*t+.22*(1-np.exp(-t*8))+fiber
        right=self.seam+self.pitch-.78+((self.last-.33)-(self.seam+self.pitch-.78))*t-.17*np.sin(pi*t)+fiber
        if self.a=='W':left=curl(y)
        if self.b=='W':right=self.width-curl(self.h-y)
        if self.a=='J':left=join
        if self.b=='J':right=join+self.pitch
        return left,right

    def pose(self,t,raster,scale=2):
        u,v=self.u,self.v
        pull=1-u if self.b=='W' and self.a!='W' and 'J' not in (self.a,self.b) else u
        # Shared joins advance together on both sides of the seam.
        if self.a=='J' or self.b=='J':
            lag=.10+.08*np.sin(pi*u)**2
        else:lag=.225*pull**.78+.012*np.sin(pi*pull)
        p=smooth((t-lag)/(.94-lag))
        p+=.04*np.sin(5.5*u-.55)*np.sin(pi*p)**1.7*(np.sin(pi*u) if 'J' in (self.a,self.b) else 1)
        contact=self.top+(self.bottom-self.top)*p
        contact+=(np.median(self.top)-self.top)*(1-p)*smooth((p-.012)/.19)
        freed=np.maximum(contact-self.flat_y,0)
        radius=(10.5+8.5*smooth(p/.2)+13*np.sin(pi*p)**.70+4*(1-smooth((p-.58)/.4)))/72
        minimum=radius*.35;pitch=(1.02+.38*np.sin(pi*p))/72
        bend=2.66+.12*u
        flap=np.clip(freed-radius*bend+pitch*bend**2/2,0,(38+20*u)/72*smooth(p/.15)*(1-smooth((p-.31)/.25)))
        wound=freed-flap;limit=(radius**2-minimum**2)/(2*pitch)
        spin=np.where(wound<=limit,(radius-np.sqrt(np.maximum(radius**2-2*pitch*wound,0)))/pitch,
                      (radius-minimum)/pitch+(wound-limit)/minimum)
        r=np.maximum(minimum,radius-pitch*spin);s,c=np.sin(spin),np.cos(spin)
        lift=13/72*np.sin(pi*p)**1.6
        z=np.where(freed>0,radius-r*c+lift*smooth(spin/2.6)+flap*np.sin(bend),0)
        y=np.where(freed>0,contact-r*s-flap*np.cos(bend),self.flat_y)
        # Land the whole coil on one axis. Leaving the contact edge pinned
        # after the sheet releases produces a hook at both ends of the roll.
        landed=smooth((p-.865)/.135)
        y+=.236*landed
        a,b=self.edges(contact)
        settle=smooth((p-.77)/.22)*np.maximum(landed,smooth(spin/1.7))
        a=a+(self.roll_x[0]+(0 if self.a=="J" else .075)-a)*settle
        b=b+(self.roll_x[1]-(0 if self.b=="J" else .075)-b)*settle
        x=np.where(freed>0,a+(b-a)*u,self.flat_x)
        # The camera always sees the right end of the roll. Pull direction
        # changes the timing of the tear, never the projection of the coil.
        tilt=-.38
        # A joined edge is shared with the following bar. Constrain its projection.
        projection=tilt*z
        if self.a=='J':projection*=smooth(u/.06)
        if self.b=='J':projection*=smooth((1-u)/.06)
        x+=projection; y-=.32*z
        slope=s+.09*np.cos(u*12+spin*.32)*np.sin(pi*p)*smooth(spin)
        band=.5+(-slope+.32*c)/2.10
        for mid,slant,pos,strength in ((.10,.32,.10,.12),(.19,-.41,.32,-.19),(.28,.48,.41,.15),(.44,-.61,.54,.13),(.62,.33,.72,-.13),(.75,-.66,.17,.17)):
            g=v-pos-slant*(u-mid)
            band+=strength*np.tanh(g/.009)*np.exp(-np.abs(g)/.067-((u-mid)/.19)**2)
        metal=np.interp(band,[0,.08,.22,.31,.4,.56,.78,.92,1],[.41,.70,1.07,1.23,1.06,.89,.65,.4,.66])
        glint=18*np.exp(-((band-.31)/.047)**2)
        light=np.minimum(1,.75+.25*c+.14*slope)*(1-.52*smooth(spin/2.7))
        sw,sh=self.cw*scale,self.ch*scale
        unit_x=sw/self.width;unit_y=sh/(self.h+HEIGHT_PAD-TOP)
        points=np.ascontiguousarray(np.stack((x*unit_x,(y-TOP)*unit_y,z,u,v,light,metal,glint),axis=-1),dtype='float32')
        buf=np.zeros((sh,sw,3),dtype='uint8')
        depth=np.full((sh,sw),-1000,dtype='float32')
        raster(buf.ctypes.data,depth.ctypes.data,sw,sh,points.ctypes.data,*points.shape[:2],self.a=='O',self.b=='O',.038/self.pitch)
        mask=Image.fromarray(buf[:,:,0])
        gray=buf[:,:,1].astype(float)
        foil=Image.fromarray(np.clip(np.stack((gray-3,gray+1,gray+3,buf[:,:,2]),axis=-1),0,255).astype('uint8'))
        if self.b!='J':
            hit=np.flatnonzero(freed[:,-1]>0)[::-1]
            if len(hit)>=3 and spin[hit[-1],-1]>=.50:
                # Inner turns beyond the visible lip are occluded. Drawing
                # every winding fills the dark core with a bright smudge.
                hit=hit[spin[hit,-1]<3.8*pi]
                xy=[tuple(q) for q in points[hit,-1,:2]]
                angle=spin[hit,-1]
                pen=ImageDraw.Draw(foil)
                outer=[q for q,s in zip(xy,angle) if s<2*pi]
                if len(outer)>2 and angle[-1]>2:pen.polygon(outer,fill=(57,60,64,255))
                pen.line(xy,fill=(65,68,73,255),width=round(1.35*scale))
                pen.line(xy,fill=(220,226,228,255),width=round(.52*scale))
        if t>=.94:mask=Image.new('L',mask.size)
        return mask,foil

def rest(sheet,foil,path):
    # The permanent three-slice texture is cut from the last mesh pose, including
    # the visible right-hand spiral. The animation and resting HUD sample the same bake.
    sw,sh=foil.size
    x0,x1=sheet.roll_x
    bbox=foil.getchannel('A').getbbox()
    if not bbox:raise ValueError('Empty completed coil')
    crop=foil.crop(bbox)
    length=x1-x0
    cap=.5
    left=round(crop.width*cap/length) if sheet.a!='J' else 0
    right=round(crop.width*cap/length) if sheet.b!='J' else 0
    cuts=((0,left,0,64),(left,crop.width-right,64,448),(crop.width-right,crop.width,448,512))
    atlas=Image.new('RGBA',(512,128))
    for a,b,c,d in cuts:
        if a<b:
            part=crop.crop((a,0,b,crop.height)).resize((d-c,64),L)
            for y in (0,64):atlas.paste(part,(c,y))
    atlas.save(path)

def bake(sheet,name,raster):
    size=(sheet.cw*COLUMNS,sheet.ch*ROWS)
    masks=Image.new('RGBA',size,(255,255,255,0)); foils=Image.new('RGBA',size)
    final=sheet.pose(1,raster)[1]
    rest(sheet,sheet.pose(1,raster,scale=8)[1],MEDIA/('PeelRest'+name+'.tga'))
    box=final.getchannel('A').getbbox()
    sw,sh=final.size
    target=(sheet.roll_x[0]*sw/sheet.width,(sheet.h-.16-TOP)*sh/(sheet.h+HEIGHT_PAD-TOP),
            sheet.roll_x[1]*sw/sheet.width,(sheet.h+.42-TOP)*sh/(sheet.h+HEIGHT_PAD-TOP))
    for i in range(POSES):
        t=(i/(POSES-1))**.86
        paper,foil=sheet.pose(t,raster)
        # Settle the coil into its resting bounds by moving the same rolled foil.
        mix=float(smooth((t-.84)/.10))
        if mix:
            x0,y0,x1,y1=[a+(b-a)*mix for a,b in zip(box,target)]
            sx=(box[2]-box[0])/(x1-x0);sy=(box[3]-box[1])/(y1-y0)
            foil=foil.transform(foil.size,Image.Transform.AFFINE,(sx,0,box[0]-sx*x0,0,sy,box[1]-sy*y0),Image.Resampling.BILINEAR)
        # Keep a transparent gutter between atlas cells for hardware bilinear filtering.
        tile=(sheet.cw-2,sheet.ch-2)
        alpha=paper.resize(tile,L);white=Image.new('RGBA',tile,'white');white.putalpha(alpha)
        at=((i%COLUMNS)*sheet.cw+1,(i//COLUMNS)*sheet.ch+1)
        masks.paste(white,at);foils.paste(foil.resize(tile,L),at)
    blp(MEDIA/('PeelMask'+name+'.blp'),masks)
    blp(MEDIA/('PeelFoil'+name+'.blp'),foils)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    subset=parser.add_mutually_exclusive_group()
    subset.add_argument('--rolls-only',action='store_true',help='Rebuild the projected foil, masks, resting rolls and matching paper geometry.')
    subset.add_argument('--prints-only',action='store_true',help='Rebuild the wrapper stock, illustrated editions and their placement on the existing tear shapes.')
    args=parser.parse_args()
    _,layouts=catalog()
    if not args.rolls_only:
        names=flavors()
        generate_prints(names,MEDIA,blp)
        for device in ('ansi','left','right'):
            for flavor in names:stock(flavor,device,layouts[device])
        bake_sampler()
    if args.prints_only:
        generate_paper_geometry()
        return
    with tempfile.TemporaryDirectory() as folder:
        lib=Path(folder)/'surface.so'
        subprocess.run(['c++','-std=c++17','-O2','-shared','-fPIC',Path(__file__).with_name('peel_surface.cpp'),'-o',lib],check=True)
        raster=ctypes.CDLL(str(lib)).render
        ptr=ctypes.c_void_p
        raster.argtypes=[ptr,ptr,ctypes.c_int,ctypes.c_int,ptr,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_float]
        raster.restype=None
        for device in ('ansi','left','right'):
            for a,b in product('WOJ',repeat=2):
                sheet=Sheet(layouts[device],device,a,b)
                bake(sheet,device.capitalize()+a+b,raster)
            print('Baked',device,flush=True)
    generate_paper_geometry()

if __name__=='__main__':main()
