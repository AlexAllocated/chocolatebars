"""Original UI plates and navigation glyphs, drawn at 3x for small HUD scales."""
from cast import out,blp
from PIL import Image,ImageDraw,ImageColor

def surface(name,w,h,top,bottom,border=None,r=0,edge=False):
    s=3
    W,H=w*s,h*s
    image=Image.new('RGBA',(W,H))
    ink=ImageDraw.Draw(image)
    a,b=map(ImageColor.getrgb,(top,bottom))
    for j in range(H):
        c=tuple(round(x+(y-x)*j/H) for x,y in zip(a,b))
        ink.line((0,j,W,j),fill=c)
    mask=Image.new('L',image.size)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,W-1,H-1),r*s,255)
    image.putalpha(mask)
    if border: ink.rounded_rectangle((0,0,W-1,H-1),r*s,outline=border,width=s)
    if edge: ink.rounded_rectangle((0,1,4*s,H-2),s*2,fill='#ffe19f')
    if name=='Cabinet':
        ink.rounded_rectangle((4*s,4*s,W-4*s,H-4*s),r*s//2,outline='#9d704a',width=s)
        ink.line((6*s,56*s,W-6*s,56*s),fill='#8a6040',width=s)
    blp(out/('Studio'+name+'.blp'),image.resize((w,h),Image.Resampling.LANCZOS))

for item in [
    ('Cabinet',1024,512,'#653f29','#321d15','#bea16a',9),
    ('Field',256,32,'#71492f','#644028','#9c6e46',5),
    ('Choice',256,64,'#3c271e','#392219','#79533a',6),
    ('Chosen',256,64,'#875631','#744525','#dbac66',6),
    ('Gold',128,32,'#ffe4a6','#eeb265','#ffd18c',5),
    ('Dark',128,32,'#422b20','#301e16','#846046',5),
    ('Active',256,64,'#865735','#734829',None,6,True),
    ('Stage',512,256,'#2a1812','#382117','#805837',7),
    ('Head',512,64,'#573c2a','#482f21'),
    ('Panel',512,512,'#513829','#4a3022'),
    ('Rail',256,512,'#39251c','#352219')]:surface(*item)
for name in ('Keyboard','Keypad','Mouse','Controls','Replay','Tick','Caret','Plus'):
    im=Image.new('RGBA',(192,192))
    d=ImageDraw.Draw(im)
    gold='#ffdb96'
    def path(points,width=12):
        pts=[(int(x*8),int(y*8)) for x,y in points]
        d.line(pts,fill=gold,width=width,joint='curve')
        for x,y in pts:d.ellipse((x-width//2,y-width//2,x+width//2,y+width//2),fill=gold)
    def outline(rect,r):d.rounded_rectangle(tuple(int(v*8) for v in rect),int(8*r),outline=gold,width=12)
    if name=='Keyboard':
        outline((.6,4.5,23.3,19.6),3)
        for y in [9,12]:
            for x in [5,8.5,12,15.5,19]:path([(x,y),(x+.2,y)])
        path([(9,16),(15,16)])
    if name=='Mouse':
        outline((4,1,20,23),8)
        path([(4,11),(20,11)]);path([(12,2),(12,7)])
    if name=='Keypad':
        outline((1,3,17,20),3)
        d.ellipse((12*8,10*8,190,184),fill='#39251c',outline=gold,width=12)
        outline((16,14,20,19),2)
        for y in (7,11,15):
            for x in (5,8.5,12):
                if x<12 or y==7:path([(x,y),(x+.12,y)])
    if name=='Controls':
        for y,x in [(6,8),(12,16),(18,11)]:
            path([(2,y),(x-2,y)]);path([(x+2,y),(22,y)]);outline((x-2.4,y-2.4,x+2.4,y+2.4),2.4)
    if name=='Replay':
        d.arc((16,16,176,176),-62,215,fill=gold,width=14)
        path([(2,4),(3,10),(9,8)])
    if name=='Tick':path([(3,12),(9,18),(21,5)],18)
    if name=='Caret':path([(5,9),(12,16),(19,9)],17)
    if name=='Plus':path([(3,12),(21,12)],15);path([(12,3),(12,21)],15)
    blp(out/('Studio'+name+'.blp'),im.resize((64,64),Image.Resampling.LANCZOS))

