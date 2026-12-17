"""Pack the carton, foil relief and cocoa materials into WoW's BC3 texture format."""
from pathlib import Path
import math
from PIL import Image
from cast import cache,root,blp,recipes
out=root/'Media'
resize=Image.Resampling.LANCZOS
def pack(name,source,size):
    blp(out/(name+'.blp'),source.convert('RGBA').resize(size,resize))
for flavor in recipes:
    for kind,size in [('Box',(512,512)),('Cuff',(64,256))]:
        name=flavor+kind
        pack(name,Image.open(cache/(name+'.png')),size)
for src in cache.glob('ChocolateCover*.png'):
    pack(src.stem,Image.open(src),Image.open(out/(src.stem+'.blp')).size)
def tex(name,w,h,func):
    im=Image.new('RGBA',(w,h))
    for i in range(w):
        for j in range(h):
            c=func(i/(w-1),j/(h-1))
            im.putpixel((i,j),tuple(max(0,min(255,int(v))) for v in c))
    pack(name,im,(w,h))
def lip(x,y):
    slope=min(1,x/.064,(1-x)/.064)
    v=90+80*(1-y)**1.4+84*math.exp(-((y-.14)/.09)**2)+14*math.sin(x*7)+21*math.exp(-((y-.91)/.03)**2)
    return (v,v*.95,v*.87,255*min(1,slope*6+1-y*6,slope*8))
tex('TabletWall',256,32,lip)
def foil(x,y):
    # A continuous rule, clear fields behind the legend, and two tiny lozenges.
    v=math.cos(2*math.pi*x)
    diamond=min(abs(x-.32),abs(x-.68))*8+abs(y-.42)*1.1
    if diamond<.082:return (255,255,255,210)
    if .06<y<.111 or .157<y<.18:return (235+20*v,)*3+(216*min(1,x*24,(1-x)*24),)
    return (252,252,252,0)
tex('GiltBand',512,64,foil)

