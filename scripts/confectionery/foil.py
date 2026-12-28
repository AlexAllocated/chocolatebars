"""Print decorations in separate dies so all translated labels keep their own type."""
from cast import root,out,recipes,blp,foils
from PIL import Image,ImageDraw,ImageColor
from math import pi,sin,cos
import random,sys

# Secondary ink, embossed motif, number of rays. Motifs repeat at a
# different pitch on each side of the illustration to avoid a tiled look.
dies={
    "Chocolate":("8c0b24","spark",26),
    "DarkChocolate":("3c174b","moon",17),
    "WhiteChocolate":("47ad99","petal",32),
    "PeanutCups":("c63d05","orbit",15),
    "PeanutButter":("9b361e","spark",11),
    "CookiesCream":("6691b8","dots",25),
    "Caramel":("b75612","drops",16),
    "MintChocolate":("006344","leaf",19),
    "ChocolateOrange":("d2490b","citrus",12),
    "ChocolateCherry":("a0103e","heart",22),
    "IceCream":("177caa","snow",16),
    "Smores":("9b3412","flame",21),
    "Honeycomb":("a85704","honey",18),
    "Ruby":("a31d55","gem",16),
    "Pistachio":("55852a","leaf",14),
    "Wafer":("0e3846","diamond",20),
    "BirthdayCake":("a44494","confetti",24),
    "RedVelvet":("600319","petal",14),
    "Ube":("50119b","gem",26),
    "Pretzel":("7d2309","knot",15),
    "Neapolitan":("ae3f5e","heart",17),
    "Espresso":("531803","drops",23),
    "PeppermintBark":("b10d2d","citrus",11),
    "Coconut":("00797d","moon",25),
    "Brownie":("702215","dots",18),
    "Macadamia":("914510","orbit",20),
}
assert set(dies)==set(recipes)

def metal(name,amount=1):
    m=ImageColor.getrgb("#"+name)
    return tuple(min(255,int(c*amount)) for c in m)

def sign(d,x,y,r,shape,fill):
    def pts(n,k,a=0):
        return [(x+r*k(j)*cos(a+2*pi*j/n),y+r*k(j)*sin(a+2*pi*j/n)) for j in range(n)]
    if shape=="heart":
        v=[i*pi/32 for i in range(64)]
        d.polygon([(x+r*sin(t)**3,y-r*(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t))/17) for t in v],fill)
    elif shape=="snow":
        for u,v in pts(6,lambda j:1):
            d.line((x,y,u,v),fill,width=2)
            for k in (-1,1):
                a,b=u-x,v-y
                d.line((x+.55*a,y+.55*b,x+.82*a-k*.26*b,y+.82*b+k*.26*a),fill,width=2)
    elif shape in ("orbit","moon","dots","citrus","knot"):
        d.ellipse((x-r,y-r,x+r,y+r),outline=fill,width=3)
        if shape=="orbit":d.ellipse((x-1.5*r,y-.3*r,x+1.5*r,y+.3*r),outline=fill,width=2)
        if shape=="moon":d.ellipse((x-.56*r,y-r,x+r,y+.59*r),fill=(0,0,0,0))
        if shape=="citrus":
            for v in pts(8,lambda j:.8):d.line([v,(x,y)],fill,width=2)
        if shape=="knot":d.ellipse((x,y-r,x+2*r,y+r),outline=fill,width=3)
        if shape=="dots":
            for a,b in pts(3,lambda j:.48):d.ellipse((a-2,b-2,a+2,b+2),fill)
    elif shape in ("leaf","drops","flame"):
        d.polygon([(x-r*.8,y+r),(x-r*.7,y-r*.35),(x+r*.9,y-r),(x+r*.6,y+r*.36)],fill)
    elif shape in ("honey","gem","diamond"):
        n={"honey":6,"gem":5,"diamond":4}[shape]
        d.polygon(pts(n,lambda j:1,-pi/2),outline=fill,width=3)
    elif shape=="confetti":
        d.line((x-r,y+r,x+r,y-r),fill,width=5)
    else:
        d.polygon(pts(8 if shape=="spark" else 10,lambda j:.22 if j%2 else 1),fill)

for flavor,(dye,shape,n) in dies.items():
    if sys.argv[1:] and flavor not in sys.argv[1:]:continue
    foil=bytes(foils[flavor]).hex()
    rng=random.Random(flavor)
    # The center of the stamp stays clear for the localized illustration.
    paper=Image.new("RGBA",(1024,512))
    draw=ImageDraw.Draw(paper)
    for side in [1,-1]:
        cx=192 if side>0 else 832
        cy=269
        for j in range(n):
            angle=2*pi*j/n
            width=1.3/n
            for k in range(14):
                a=20+k*17
                b=a+18
                points=[(cx+l*cos(t),cy+l*sin(t)) for l,t in [(a,angle),(a,angle+width),(b,angle+width),(b,angle)]]
                draw.polygon(points,(*metal(foil,1.12),int(92*(1-k/14)**1.45)))
        for j in range(19):
            x=rng.randrange(47,295)
            y=rng.randrange(45,450)
            if 110<x and 100<y<401:continue
            sign(draw,x if side>0 else 1024-x,y,rng.randrange(5,16),shape if j%3==0 else "spark",(*metal(foil,1.18),rng.randint(123,235)))
    sample=Image.open(root/".local"/"tablets"/flavor/"bakes"/"sample.png").convert("RGBA")
    # Use both margins of the clear field. Type and illustration sit in
    # front of the tasting pieces, even on the tiny, translated thumb plate.
    if flavor!="Chocolate":
        for x,y,size in [(14,314,135),(891,67,121)]:
            paper.alpha_composite(sample.resize((size,size),Image.Resampling.LANCZOS),(x,y))
    # Finishing rules and a centered candy mark.
    for signum in (-1,1):
        for j in range(2):
            draw.line((512+signum*29,476+j*7,512+signum*(414-92*j),476+j*7),(*metal(foil,1.08),190-j*70),3-j)
    sign(draw,512,479,14,shape,(*metal(foil,1.24),228))
    blp(out/(flavor+"GiltPrint.blp"),paper.resize((512,256),Image.Resampling.LANCZOS))

    # Folded side crimp, in its final orientation. Longitudinal ribbing,
    # a soft occlusion down the edge, then flush double hot-stamped rules.
    im=Image.new("RGBA",(128,1024))
    d=ImageDraw.Draw(im)
    for y in range(1024):
        sheen=.89+.16*sin(y*.019)+.11*cos(y*.046)
        lip=round(1+abs((y%22)-11)*1.14)
        d.line((lip,y,47,y),(*metal(dye,.78),240))
        d.line((lip,y,33,y),(*metal(foil,sheen*(.99+.15*cos(y*pi/11))),255))
        d.line((26,y,32,y),(*metal(foil,.52),224))
        d.line((35,y,47,y),(*metal(dye,.54),228))
        d.line((40,y,48,y),(*metal(dye,.62+.27*cos(y*pi/8)),244))
        d.line((49,y,54,y),(*metal(foil,sheen),233))
        d.line((59,y,78,y),(*metal(dye,.86),103))
        d.line((72,y,74,y),(*metal(foil,sheen),180))
        for x in range(79,128):
            d.point((x,y),(*metal(dye,1.14),int(90*(128-x)/49)))
    for y in (24,36,940):
        d.line((52,y,127,y),(*metal(foil),239),3)
    for y in (80,472,508,543,900):
        sign(d,92,y,10,"spark",(*metal(foil,1.17),219))
    blp(out/(flavor+"GiltEnd.blp"),im.resize((64,512),Image.Resampling.LANCZOS))

