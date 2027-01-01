"""Bake the filmed ChocolateBars HUD from the actual Lua replay, including its live colors and crops."""
from functools import cache
from pathlib import Path
import os
import re
import subprocess
from urllib.parse import unquote
from PIL import Image,ImageChops,ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parents[1]
# User's previous promo workspace. No asset downloads in a film build.
ICONS=Path(os.environ.get("CB_FILM_ICONS",ROOT.parent/"QuestTogether/.local/commercial-rescore/makers-cut/in-game-promo-v2/bar-loadout/icons"))
used=set()
Z=2
def replay():
    lines=subprocess.check_output(["lua5.1","tests/rank_demo.lua","--trace","mint"],cwd=ROOT,text=True)
    frames={}
    for row in lines.splitlines():
        kind,*args=map(unquote,row.split("\t"))
        i,*v=args
        if kind=="state":
            current=frames[i]=Frame(*v)
        elif kind in ("node","texture","label","key"):
            getattr(current,kind)[i]=v
        elif kind=="point":current.points.setdefault(i,{})[v[0]]=v[1:]
        elif kind=="line":current.lines.append(i)
        elif kind=="binding":current.binding=v
    return frames

def floats(s):return [float(x) for x in s.split(",")] if s else []
def color(c):
    v=[round(255*x) for x in floats(c)]
    return tuple((v+[255]*4)[:4])
def factor(pos):
    return (0 if "LEFT" in pos else 1 if "RIGHT" in pos else .5,
            0 if "TOP" in pos else 1 if "BOTTOM" in pos else .5)
@cache
def load(f):
    if f.startswith("Media/"):
        path=ROOT/f
        used.add(f)
    elif f.startswith("Interface\\Icons\\"):
        path=ICONS/(f.split("\\")[-1].lower()+".jpg")
    elif f.endswith("Icon_1"):
        return star
    else:raise ValueError(f)
    return Image.open(path).convert("RGBA")
def slice_art(path,w,h,uv="",tint=""):
    a=load(path)
    coords=floats(uv)
    if len(coords)==8:
        u,v,_,bottom,right,_,_,_=coords
        coords=[u,right,v,bottom]
    if coords:
        l,r,t,b=coords
        a=a.crop((round(l*a.width),round(t*a.height),round(r*a.width),round(b*a.height)))
    if tint:
        a=ImageChops.multiply(a,Image.new("RGBA",a.size,color(tint)))
    return a.resize((w,h),Image.Resampling.LANCZOS)
@cache
def face(size):
    return ImageFont.truetype(str(ROOT/"Media/Fonts/DejaVuSans-Bold.ttf"),round(size*Z))
def put(im,xy,s,size,col,anchor="lm",edge=0):
    # Replace WoW's inline rank escape with the exact texture and tint from the event.
    font=face(size)
    parts=re.split(r"(\|T.*?\|t)",s)
    dims=[int(p.split(":")[1])*Z if p.startswith("|T") else font.getlength(p) for p in parts]
    x,y=[a*Z for a in xy]
    x-=sum(dims)*{"l":0,"m":.5,"r":1}[anchor[0]]
    for p,w in zip(parts,dims):
        if p.startswith("|T"):
            vals=list(map(int,p[:-2].split(":")[1:]))
            u=",".join(str(j/512) for j in vals[6:10])
            rgb=",".join(str(j/255) for j in vals[10:])
            im.alpha_composite(slice_art("Media/RankMarks.tga",w,w,u,rgb),(round(x),round(y-w/2)))
        else:
            ImageDraw.Draw(im).text((x,y),p,font=font,anchor="l"+anchor[1],fill=col,
                stroke_width=edge,stroke_fill="#130e13")
        x+=w

class Frame:
    def __init__(self,root,menu):
        self.root,self.menu=root,menu
        self.node,self.points,self.texture,self.label,self.key={},{},{},{},{}
        self.lines=[]
    @cache
    def box(self,i):
        par,typ,level,layer,sub,w,h,scale,opacity,allto=self.node[i]
        w,h=float(w),float(h)
        if i==self.root or i==self.menu:return 0,0,w,h
        if allto:return self.box(allto)
        anchors=self.points.get(i,{})
        pairs=[{},{}]
        for p,(target,q,dx,dy) in anchors.items():
            x,y,a,b=self.box(target)
            u,v=factor(q)
            for d,r,k in zip(pairs,factor(p),(x+a*u+float(dx),y+b*v-float(dy))):d[r]=k
        if not anchors:return self.box(par)
        out=[]
        for m,length in zip(pairs,(w,h)):
            if 0 in m and 1 in m:length=m[1]-m[0]
            k=next(iter(m))
            out.append((m[k]-k*length,length))
        return out[0][0],out[1][0],out[0][1],out[1][1]

    def render(self,menu=False):
        size=(292,round(self.box(self.menu)[3])) if menu else (280,216)
        im=Image.new('RGBA',tuple(n*Z for n in size))
        def order(i):
            _,_,level,layer,sub,*_=self.node[i]
            return int(level),["BACKGROUND","BORDER","ARTWORK","","OVERLAY","HIGHLIGHT"].index(layer),int(sub),int(i)
        for i in sorted(self.texture.keys()|self.label.keys(),key=order):
            owner=i
            while owner not in (self.root,self.menu):owner=self.node[owner][0]
            if (owner==self.menu)!=menu:continue
            if self.node[i][1]=="MaskTexture":continue
            if i in self.label:
                s,size,col,outline=self.label[i]
                if not s:continue
                p=next(iter(self.points[i]))
                dest,q,dx,dy=self.points[i][p]
                x,y,w,h=self.box(dest)
                u,v=factor(q)
                anchor=("r" if "RIGHT" in p else "l" if "LEFT" in p else "m")+("t" if "TOP" in p else "b" if "BOTTOM" in p else "m")
                labelY=y+v*h-float(dy)
                if p=="BOTTOM":
                    labelY-=6
                    anchor="mm"
                put(im,(x+u*w+float(dx)+(0 if menu else 5),labelY),s,float(size or (13 if "Wild" in s or s=="Thorns" else 11.5)),color(col),anchor,2 if outline else 0)
                continue
            x,y,w,h=self.box(i)
            x+=0 if menu else 5
            sizes=(round(w*Z),round(h*Z))
            assert max(sizes)<1300 and min(sizes)>0,(i,x,y,w,h)
            f,uv,tint,solid,mask=self.texture[i]
            a=slice_art(f,*sizes,uv,tint) if f else Image.new('RGBA',sizes,color(solid))
            if mask:
                maskfile=self.texture[mask][0]
                m=slice_art(maskfile,*sizes).getchannel("A")
                a.putalpha(ImageChops.multiply(m,a.getchannel("A")))
            im.alpha_composite(a,(round(x*Z),round(y*Z)))
        return im

def tooltip(sample):
    lines=[]
    for line in sample.lines:
        while face(11).getlength(re.sub(r"\|T.*?\|t","__",line))>Z*316:
            j=line.rfind(" ",0,50)
            assert j>0
            lines.append(line[:j])
            line=line[j:].strip()
        lines.append(line)
    im=Image.new("RGBA",(340*Z,(36+len(lines)*17)*Z))
    ImageDraw.Draw(im).rounded_rectangle((0,0,im.width-1,im.height-1),9,fill="#10171e",outline="#9eacaf",width=3)
    put(im,(11,17),"Mark of the Wild",13,"#fff3c0")
    for j,line in enumerate(lines):
        put(im,(11,37+j*17),line,11,"#97efb5" if "target" in line else "#f5f3e9" if j in (0,3,4) else "#b2c7d5")
    return im

def bake(add,starArt):
    global star
    star=starArt
    samples=replay()
    ready=samples["ready"]
    v=ready.box(ready.key["V"][0])
    b=ready.box(ready.key["B"][0])
    assert [round(k,2) for k in v]==[177.48,147.6,33.66,33.66]
    assert round(b[0]-v[0])==36
    base=ready.render()
    add("bar",base)
    for name,source in (("hit4","max-press"),("hit2","pinned-press"),("hit3","rank-three-press"),
                        ("v2","pinned"),("v3","level-14")):
        frame=samples[source]
        assert frame.key["V"][-1]==("down" if name.startswith("hit") else "up")
        tile=frame.render()
        add(name,tile.crop((180*Z,145*Z,218*Z,183*Z)))
    for name,source in (("menu","menu-LeftButton"),("thorns","thorns")):
        add(name,samples[source].render(True))
    assert samples["menu-LeftButton"].render(True).tobytes()==samples["gold"].render(True).tobytes()
    assert samples["pinned"].binding==["5232","pinned"]
    assert samples["cast-once"].binding==samples["back-to-four"].binding==ready.binding
    add("selected",samples["hover-LeftButton"].render(True).crop((6*Z,86*Z,286*Z,111*Z)))
    for name,source in (("tip","hover-LeftButton"),("up","level-14"),("down","level-2"),("mid","back-to-three"),("top","back-to-four")):
        im=tooltip(samples[source])
        if name in ("tip","up","top"):
            add(name,im)
        else:
            add(name,im.crop((12,55,660,124)))
    add("mark",load(r"Interface\Icons\Spell_Nature_Regeneration"))
    add("brand",load("Media/AddonIcon.tga"))
