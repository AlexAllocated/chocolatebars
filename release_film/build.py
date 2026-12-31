"""Downrank & Associates, 1990s local TV. Pack original stills and typeset
the TV graphics. ImageMagick 7, librsvg and Liberation Serif are required.
The release build is offline. It never makes speech requests.
"""
import base64
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

src = Path(__file__).resolve().parent
subprocess.run([sys.executable,str(src.parent/"scripts/release_film.py"),"check-script","1.21.0"],check=True)
out = Path(sys.argv[1])
dest = out/"Media/ReleaseFilm"
brand = src.parent/"Media"
cache = tempfile.TemporaryDirectory()
temp = Path(cache.name)
parts = ["magick","-size","2048x1024","xc:none"]
atlas = {}

def add(name,x,y,w,h,*ops):
    assert x+w<=2048 and y+h<=1024
    for key,(u,v,a,b) in atlas.items():
        assert x+w<u or u+a<x or y+h<v or v+b<y,(key,name)
    atlas[name]=[x,y,w,h]
    parts.extend(["(",*ops,"-resize",f"{w}x{h}!","+repage",")","-geometry",f"+{x}+{y}","-composite"])

# Cut only the six shots in this edit. Keep gutters so camera moves cannot
# bleed into an adjacent shot in the in-game texture atlas.
meadow = src/"painted-meadow.png"
office = src/"painted-burt.png"
shots = [
    ("meadow", meadow, "828x466+4+2"), ("client", meadow, "828x466+839+2"),
    ("won", meadow, "828x466+4+473"), ("ghost", meadow, "828x466+839+473"),
    ("attorney", office, "1172x659+5+3"), ("pinch", office, "1172x659+5+668"),
]
for i,(name,page,crop) in enumerate(shots):
    add(name,2+i%3*588,2+i//3*333,584,328,page,"-crop",crop,"+repage")
# Closeup of the cheering gnome for the one-cast demo.
add("buffed",2,670,520,292,meadow,"-crop","458x258+7+543","+repage")

def grad(name,colors):
    return f'<linearGradient id="{name}" x1="0" y1="0" x2="0" y2="1">'+''.join(
        f'<stop offset="{p}" stop-color="#{c}"/>' for p,c in colors)+'</linearGradient>'

defs=grad("g",[(0,"ffffde"),(.27,"fff8bb"),(.47,"f7cf70"),(.49,"b47a2c"),(.8,"ffea96"),(1,"ffc564")])
defs+=grad("red",[(0,"bf1d31"),(.12,"8f1320"),(.8,"500716"),(1,"20061d")])
defs+=grad("blue",[(0,"2857a0"),(.08,"163875"),(.7,"0c1953"),(1,"070d24")])
defs+='<radialGradient id="beam"><stop stop-color="#fff" /><stop offset=".18" stop-color="#fffec2" stop-opacity=".7"/><stop offset="1" stop-color="#ffda71" stop-opacity="0"/></radialGradient>'
defs+='<radialGradient id="sky"><stop stop-color="#2755a1"/><stop offset=".65" stop-color="#0e256a"/><stop offset="1" stop-color="#050d2e"/></radialGradient>'

def svg(name,x,y,w,h,content):
    tile=temp/(name+".png")
    data=f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w}" height="{h}"><defs>{defs}</defs>{content}</svg>'
    subprocess.run(["rsvg-convert","-z","2","-o",str(tile)],input=data.encode(),check=True)
    add(name,x,y,w,h,tile)

def title(text,x,y,size,color="url(#g)",italic=True):
    attrs=f'x="{x}" y="{y}" text-anchor="middle" font-weight="bold" font-size="{size}" font-family="Liberation Serif" font-style="{"italic" if italic else "normal"}"'
    return (f'<text {attrs} transform="translate(3 4)" stroke="#100715" stroke-width="4" fill="#100715">{text}</text>'
            f'<text {attrs} fill="{color}" stroke="#6f3b09" stroke-width=".4">{text}</text>')

svg("word",1178,668,578,104,title("ChocolateBars",286,81,89))
svg("burt",1178,776,409,72,title("Burt Downrank",202,55,54))
svg("gary",1592,776,160,72,title("Gary",78,51,60))
gold="url(#g)"
rays=''.join(f'<path d="M72 2L72 8" transform="rotate({a} 72 72)" stroke="#ffdf93" stroke-width="1.6"/>' for a in range(0,360,6))
seal=f'''<circle cx="72" cy="72" r="70" fill="#351a07"/><circle cx="72" cy="72" r="69" fill="url(#g)"/>
<circle cx="72" cy="72" r="61" fill="#5a3512"/>{rays}<circle cx="72" cy="72" r="59" fill="url(#g)"/>
<circle cx="72" cy="72" r="55" fill="#081341"/>
<path d="M32 48Q45 35 72 46Q97 35 112 48M72 32V106M55 106H89" fill="none" stroke="#fed574" stroke-width="5"/>
<circle cx="72" cy="30" r="5" fill="#ffdc7a"/><circle cx="72" cy="46" r="6" stroke="#805322" stroke-width="2" fill="#ffeb9c"/>'''
for x in [40,104]:
    seal+=f'<path d="M{x-17} 76L{x} 44L{x+17} 76Z" stroke="#f7cc67" stroke-width="2" fill="none"/><path d="M{x-20} 75q20 30 40 0" fill="{gold}"/>'
svg("seal",1178,852,144,144,seal)
svg("sky",1326,852,162,92,'<rect width="162" height="92" fill="url(#sky)"/>')
svg("gold",1326,950,12,62,'<rect width="12" height="62" fill="url(#g)"/>')
svg("red",1342,950,12,62,'<rect width="12" height="62" fill="url(#red)"/>')
svg("blue",1358,950,12,62,'<rect width="12" height="62" fill="url(#blue)"/>')
for i,(k,col) in enumerate([("black","030414"),("white","fffcdf"),("row","193554"),("active","285887"),("trim","ecba60"),("green","124432")]):
    svg(k,1376+i*18,950,12,12,f'<rect width="12" height="12" fill="#{col}"/>')
svg("vhs",1376,970,20,48,''.join(f'<rect y="{y}" width="20" height="2" fill="black"/>' for y in range(0,48,4)))
svg("flare",1492,852,145,145,'<circle cx="72" cy="72" r="72" fill="url(#beam)"/><path fill="#ffffed" d="M72 0 Q74 69 144 72 Q74 75 72 144 Q70 75 0 72 Q70 69 72 0"/>')
svg("arrow",1641,852,98,115,'<path stroke="#060415" stroke-width="6" fill="white" d="M9 6L88 63L59 69L79 101L56 111L38 76L11 98Z"/>')
svg("ch21",1403,971,80,48,title("CB",38,34,40,"#fffff1"))
def logo(x,y,w):
    png=subprocess.check_output(["magick",brand/"AddonIcon.tga","png:-"])
    return f'<image x="{x}" y="{y}" width="{w}" height="{w}" xlink:href="data:image/png;base64,{base64.b64encode(png).decode()}"/>'
svg("box",1768,2,275,326,f'''<path d="M8 19L52 4L267 19V304L53 322L8 304Z" fill="#130e25"/>
<path d="M9 19L52 5V320L9 302Z" fill="#47091e"/><path d="M10 22L50 11V315L10 301Z" stroke="#c78a47" stroke-width="2" fill="none"/>
<g transform="translate(40 164) rotate(-90) scale(1.12 1)">{title("ChocolateBars",0,0,28)}</g>
<g transform="matrix(1 0.064 0 1 52 4)">
<path d="M0 0L213 0V285L0 302Z" fill="url(#red)" stroke="#c99457" stroke-width="2"/>
<path d="M6 6H206V278L6 295Z" stroke="#e5a452" stroke-width="1.8" fill="none"/>
{title("ChocolateBars",106,52,29)}<path d="M18 67H194M18 213H194" stroke="#ecc579" stroke-width="1.5"/>
{logo(36,71,136)}{title("1.21",100,260,42)}
</g>''')
for i in range(4):
    add("mark"+str(i+1),1769+i*68,334,64,64,brand/"RankMarks.tga","-crop",f"64x64+{i*64}+{256 if i==3 else 0}","+repage",
        "-fill","#ffce62" if i==3 else "#ffffe0","-colorize","40%" if i==3 else "8%")
svg("spell",1769,402,130,130,'''<rect x="3" y="3" width="124" height="124" rx="14" stroke="#071918" stroke-width="5" fill="#08584a"/>
<g fill="#95ff88" stroke="#e4ffbc" stroke-width="2">
<path d="M28 91Q22 80 48 62Q65 39 83 62Q117 88 99 99Q91 106 67 96Q44 109 28 91"/>
<ellipse cx="48" cy="34" rx="10" ry="16" transform="rotate(-18 48 34)"/>
<ellipse cx="81" cy="34" rx="10" ry="16" transform="rotate(18 81 34)"/>
<ellipse cx="25" cy="56" rx="9" ry="13" transform="rotate(-24 25 56)"/>
<ellipse cx="104" cy="56" rx="9" ry="13" transform="rotate(24 104 56)"/>
</g><rect x="6" y="6" width="118" height="118" rx="12" stroke="#5abe94" stroke-width="3" fill="none"/>''')
add("key",1905,402,128,128,brand/"ChocolateKeycap.tga")
svg("mouse",1770,538,118,163,'''<rect x="7" y="5" width="105" height="152" rx="49" fill="#c2b697" stroke="#151126" stroke-width="7"/>
<rect x="7" y="5" width="101" height="144" rx="47" fill="#fbefce"/>
<path d="M58 6V73H8H110" fill="none" stroke="#544931" stroke-width="4"/><rect x="48" y="23" width="21" height="38" rx="10" fill="#302642"/>''')
svg("ring",1894,540,128,128,'<circle cx="64" cy="64" r="57" fill="none" stroke="#fff28a" stroke-width="7"/>')
svg("cd",1768,705,174,174,'''<defs><linearGradient id="disc" x1="0" y1="0" x2="1" y2=".3">
<stop stop-color="#575665"/><stop offset=".17" stop-color="#f7fbff"/><stop offset=".3" stop-color="#a6dfff"/>
<stop offset=".4" stop-color="#d6fccf"/><stop offset=".49" stop-color="#a782bc"/><stop offset=".56" stop-color="#f4dedc"/>
<stop offset=".81" stop-color="#bdb9ce"/><stop offset="1" stop-color="#f4f1ff"/></linearGradient></defs>
<circle cx="87" cy="87" r="85" fill="url(#disc)" stroke="#40374c" stroke-width="3"/>
<path d="M87 87L15 43Q25 18 52 12ZM87 87L170 78Q173 90 157 132Z" fill="#fff" opacity=".39"/>
<circle cx="87" cy="87" r="23" stroke="#9c947d" stroke-width="4" fill="#eee7df"/>
<circle cx="87" cy="87" r="11" fill="#08122f"/>''')
svg("star",1948,708,78,78,'<path d="M39 1L48 28L76 28L53 46L63 73L39 56L15 73L24 46L2 28L30 28Z" fill="url(#g)"/>')
svg("gradient",1950,852,12,154,'<defs><linearGradient id="fade" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#020111" stop-opacity="0"/><stop offset="1" stop-color="#020111"/></linearGradient></defs><rect width="12" height="154" fill="url(#fade)"/>')
add("icon",1770,885,128,128,brand/"AddonIcon.tga")
subprocess.run(parts+["-type","TrueColorAlpha","-depth","8","-compress","none",dest/"Art.tga"],check=True)
shutil.copy(src/"Broadcast.ogg",dest)
shutil.copy(src/"scene.lua",out)
captions=json.loads((src/"captions.json").read_text())
(out/"film.json").write_text(json.dumps(dict(version="1.21.0",duration=39,fps=30,atlas=atlas,
    cues=[[0,"Broadcast"]],resumable=True,hasSubtitles=True,captions=captions),ensure_ascii=False))
