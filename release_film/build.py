"""Bake the approved doodles and the rehearsed addon state into the shared film player."""
from pathlib import Path
from io import BytesIO
import json,math,shutil,subprocess,sys
from PIL import Image
import hud

src=Path(__file__).resolve().parent
out=Path(sys.argv[1])
dest=out/"Media/ReleaseFilm"
dest.mkdir(exist_ok=True,parents=True)
subprocess.run([sys.executable,str(src.parent/"scripts/release_film.py"),"check-script","1.21.0"],check=True)
pics={}
def add(name,im,w=0):
    assert name not in pics
    if w:
        im=im.resize((w,round(w*im.height/im.width)),Image.Resampling.LANCZOS)
    pics[name]=im.convert("RGBA")
def vector(svg,w):
    p=subprocess.check_output(["rsvg-convert","-w",str(w)],input=svg.encode())
    return Image.open(BytesIO(p)).convert("RGBA")
def art(name,w,h,body,mul=1.5):
    code=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}">{body}</svg>'
    add(name,vector(code,round(mul*w)))
def sketch(name,w):
    add(name,vector((src/"ink"/(name+".svg")).read_text(),round(w*.79)))
def joint(name,w,steps,x,y):
    data=(src/"ink"/(name+".svg")).read_text()
    head,body=data.split("</defs>")
    for i,angle in enumerate(steps):
        add(name+str(i),vector(head+f'</defs><g transform="rotate({angle} {x} {y})">'+body.replace('</svg>','</g></svg>'),round(w*.8)))

art("star",28,28,'<path d="M14 1L18 10 27 11 20 17 22 26 14 21 5 26 8 16 1 10 10 10Z" fill="#ffdc35" stroke="#ffc900"/><path d="M14 2L14 15 3 11 11 11Z" fill="#fff2b2"/>')
def panel(name,im):
    width={"bar":505,"menu":461,"thorns":411,"selected":442,"tip":512,"up":465,"down":443,"mid":443,"top":465}
    add(name,im,width.get(name,0))
hud.bake(panel,pics.pop('star'))
for name,w in dict(sky=925,inn=232,pine=145,druid=316,gary=219,leaf=50,please=315,
                   friends=390,blink=87,look=87,garyBlink=64,thorns=327,friend1=199,friend2=163,friend3=159,
                   friend4=134,friend5=109,friend6=107).items():
    if name=="thorns":pics["bMenu"]=pics.pop("thorns")
    sketch(name,w)
joint("arm",107,[-20,0,23],150,76)
joint("staff",163,[0,10],338,236)
art("ground",336,26,'<path transform="translate(7 3) scale(1 .78)" d="M79 5Q148-3 246 3L220 9 319 13 75 24 95 17 0 14 156 8" fill="none" stroke-width="12" stroke-linejoin="round" stroke-linecap="round" stroke="#b9d6da"/>',.7)
art("cursor",34,43,'<path d="M3 3L31 23 19 25 25 37 18 40 12 28 3 36Z" stroke="#12141b" stroke-linejoin="round" stroke-width="4" fill="#fff"/><path d="M7 13L9 27 14 21 22 22Z" fill="#bcdfdc"/>',2)
art("aim",160,36,'<ellipse cx="80" cy="18" rx="76" ry="14" stroke="#286847" stroke-width="5" fill="#b0f856" fill-opacity=".25"/><ellipse cx="80" cy="18" rx="76" ry="14" stroke="#95f043" stroke-width="3" fill="none"/>')
art("halo",90,90,'<rect x="5" y="5" width="80" height="80" fill="none" rx="12" stroke="#3f241b" stroke-width="8"/><rect x="5" y="5" width="80" height="80" fill="none" rx="12" stroke="#ffdd67" stroke-width="5"/>')
art("pulse",80,80,'<circle cx="40" cy="40" r="37" fill="none" stroke="#ffb11d" stroke-width="4"/>')
art("spark",24,30,'<path d="M12 0L15 12 24 14 15 18 12 30 8 18 0 15 9 11Z" fill="#fcf740" stroke="#83ad1b" stroke-width="1.5"/>')
# The editor circles the things the narrator points out with the same pen.
for i,stroke in enumerate(["M64 13C30-2 2 29 13 50", "M64 13C30-2 2 29 13 50S68 68 74 43Q79 20 48 12"]):
    art("circle"+str(i),86,78,f'<g stroke-linecap="round" fill="none"><path d="{stroke}" stroke="#3b240e" stroke-width="6.5"/><path d="{stroke}" stroke="#ffcf45" stroke-width="3.6"/></g>',1)
art("flake",8,8,'<circle cx="4" cy="4" r="3.4" fill="#fff"/>')
art("swoop",122,57,'<path d="M40 2Q149 31 106 41Q76 58 4 48" fill="none" stroke="#73b734" stroke-width="4" stroke-linecap="round"/><path d="M54 3Q168 27 68 54" stroke="#a1d44c" stroke-width="3" fill="none"/>')
art("shade",6,6,'<rect width="6" height="6" fill="#142929"/>')
art("paper",6,6,'<rect width="6" height="6" fill="#fffdf5"/>')
art("mint",6,6,'<rect width="6" height="6" fill="#aef9d5"/>')
art("vkey",60,60,'<rect x="2" y="2" width="56" height="56" rx="11" fill="#ffe17a" stroke="#372118" stroke-width="3"/><path d="M17 15L28 45H32L44 15" fill="none" stroke-linejoin="round" stroke-width="7" stroke="#301c14"/>')
for i in range(5):
    left,right=["#f8fff6"]*2
    if i==1:left="#ffc942"
    if i==2:right="#ffc942"
    arrow=""
    if i>=3:
        d="M30 29V7M23 14L30 7 37 14" if i==3 else "M30 9V31M23 24L30 31 37 24"
        arrow=f'<path d="{d}" fill="none" stroke="#ffca32" stroke-width="4" stroke-linecap="round"/>'
    art("mouse"+str(i),60,82,f'<rect x="3" y="2" width="54" height="77" rx="25" fill="#def4eb" stroke="#122f29" stroke-width="4"/><path d="M5 35V27Q5 4 30 4V35Z" fill="{left}"/><path d="M55 35V27Q55 4 30 4V35Z" fill="{right}"/><path d="M30 4V35M4 35H56" stroke="#122f29" stroke-width="3"/><rect x="{25 if i<3 else 19}" y="5" width="{10 if i<3 else 22}" height="29" rx="6" fill="#132d25"/>{arrow}')
for i in range(1,9):
    a=i*math.pi/4
    art("cd"+str(i),40,40,f'<path fill="#050813" fill-opacity=".72" d="M20 20V0A20 20 0 {int(i>4)} 1 {20+19.99*math.sin(a-.001)} {20-19.99*math.cos(a-.001)}Z"/>',1)
# Target and mouse are simulations. The bar, rank marks, panel and press poses come from CB.
art("target",236,78,'''<g stroke="#19211f" stroke-width="5"><rect x="34" y="9" width="197" height="55" rx="8" fill="#212825"/></g>
<rect x="37" y="9" width="194" height="56" rx="7" fill="none" stroke="#d8bb78" stroke-width="2"/>
<rect x="50" y="34" width="176" height="14" fill="#378e42"/><rect x="53" y="34" width="172" height="4" fill="#6bca54"/>
<rect x="51" y="51" width="175" height="9" fill="#317ac7"/><rect x="52" y="51" width="173" height="3" fill="#68bdff"/>
<circle cx="39" cy="38" r="35" fill="#fff8e6" stroke="#241a14" stroke-width="6"/><circle cx="39" cy="38" r="34" fill="none" stroke="#dcc08a" stroke-width="3"/>''')
art("level",28,28,'<circle cx="14" cy="14" r="13" fill="#2b241f" stroke="#d6b376" stroke-width="2"/>')
art("error",300,39,'<rect x="1" y="2" width="298" height="35" rx="6" fill="#3b1319" stroke="#c15e42" stroke-width="2"/>')
art("word",568,94,'''<g font-family="DejaVu Serif" font-weight="bold" font-style="italic" font-size="65" text-anchor="middle">
<text x="284" y="74" stroke-width="6" stroke="#4c271a" fill="#492a1f">ChocolateBars</text>
<text x="284" y="68" fill="#dcfff2" stroke-width="1.6" stroke="#321d18">ChocolateBars</text></g>''',1.0)

# Small rectangular areas on the one power-of-two texture. Transparent gutters
# keep neighboring sprites separate under linear filtering at smaller scales.
def pack(images):
    dims=2048,1024
    atlas=Image.new("RGBA",dims)
    free=[(0,0,*dims)]
    rects={}
    for name,item in sorted(images.items(),key=lambda pair:-max(pair[1].size)):
        w,h=item.width+4,item.height+4
        fits=[r for r in free if r[2]>=w and r[3]>=h]
        if not fits:
            raise ValueError(f"Atlas overflow at {name} {w}x{h}, total pixels {sum((im.width+4)*(im.height+4) for im in images.values())}")
        x,y,_,_=min(fits,key=lambda r:(min(r[2]-w,r[3]-h),r[1],r[0]))
        atlas.paste(item,(x+2,y+2))
        rects[name]=[x+2,y+2,w-4,h-4]
        new=set()
        for a,b,c,d in free:
            if x+w<=a or x>=a+c or y+h<=b or y>=b+d:
                new.add((a,b,c,d))
                continue
            if x>a:new.add((a,b,x-a,d))
            if y>b:new.add((a,b,c,y-b))
            if x+w<a+c:new.add((x+w,b,a+c-x-w,d))
            if y+h<b+d:new.add((a,y+h,c,b+d-y-h))
        free=[r for r in sorted(new) if not any(s!=r and s[0]<=r[0] and s[1]<=r[1]
            and r[0]+r[2]<=s[0]+s[2] and r[1]+r[3]<=s[1]+s[3] for s in new)]
    return atlas,rects

def compile_art():
    # First frame doubles as the clickable poster, with the play button
    # over open snow between the two characters and the keyboard.
    poster=Image.new('RGBA',(384,216),'#fffdf5')
    for key,cx,cy,width in [('sky',480,150,960),('inn',396,245,192),('pine',811,157,111),
                          ('gary',151,370,177),('arm1',117,415,92),
                          ('druid',703,304,311),('staff0',594,336,199),
                          ('word',384,94,542),('brand',131,177,80),('bar',474,435,208)]:
        im=pics[key]
        w=round(.4*width)
        h=round(w*im.height/im.width)
        poster.alpha_composite(im.resize((w,h),Image.Resampling.LANCZOS),(round(.4*cx-w/2),round(.4*cy-h/2)))
    add("poster",poster)
    atlas,rects=pack(pics)
    atlas.save(dest/"Art.tga")
    shutil.copy(src/"Broadcast.ogg",dest)
    shutil.copy(src/"scene.lua",out)
    captions=json.loads((src/"captions.json").read_text())
    (out/"film.json").write_text(json.dumps(dict(version="1.21.0",duration=52,fps=30,atlas=rects,
        cues=[[0,"Broadcast"]],resumable=True,hasSubtitles=True,captions=captions),ensure_ascii=False))
    (out/"hud-files.txt").write_text("\n".join(sorted(hud.used))+"\n")

compile_art()
