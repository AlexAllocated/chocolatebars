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
    if edge: ink.rounded_rectangle((0,1,4*s,H-2),s*2,fill='white')
    if name=='Cabinet':
        ink.rounded_rectangle((4*s,4*s,W-4*s,H-4*s),r*s//2,outline='#999999',width=s)
        ink.line((6*s,56*s,W-6*s,56*s),fill='#777777',width=s)
    blp(out/('Studio'+name+'.blp'),image.resize((w,h),Image.Resampling.LANCZOS))

# Neutral relief maps. Theme.lua supplies the ink for each plate, including
# the full-brightness selection stripe and the edges of recessed fields.
for item in [
    ('Cabinet',1024,512,'#606060','#383838','white',9),
    ('Field',256,32,'#727272','#858585','white',5),
    ('Choice',256,64,'#ffffff','#eeeeee',None,6),
    ('Chosen',256,64,'#565656','#414141','#cccccc',6),
    ('Gold',128,32,'#ffffff','#ededed','white',5),
    ('Dark',128,32,'#959595','#707070','#dfdfdf',5),
    ('Active',256,64,'#525252','#414141',None,6,True),
    ('Stage',512,256,'#353535','#494949','#bbbbbb',7),
    ('Head',512,64,'#ffffff','#e5e5e5'),
    ('Panel',512,512,'#ffffff','#eeeeee'),
    ('Rail',256,512,'#ffffff','#eeeeee')]:surface(*item)
for name in ('Keyboard','Keypad','Mouse','Controls','Replay','Tick','Caret','Plus'):
    im=Image.new('RGBA',(192,192))
    d=ImageDraw.Draw(im)
    ink='white'
    def path(points,width=12):
        pts=[(int(x*8),int(y*8)) for x,y in points]
        d.line(pts,fill=ink,width=width,joint='curve')
        for x,y in pts:d.ellipse((x-width//2,y-width//2,x+width//2,y+width//2),fill=ink)
    def outline(rect,r):d.rounded_rectangle(tuple(int(v*8) for v in rect),int(8*r),outline=ink,width=12)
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
        d.ellipse((12*8,10*8,190,184),fill='#222222',outline=ink,width=12)
        outline((16,14,20,19),2)
        for y in (7,11,15):
            for x in (5,8.5,12):
                if x<12 or y==7:path([(x,y),(x+.12,y)])
    if name=='Controls':
        for y,x in [(6,8),(12,16),(18,11)]:
            path([(2,y),(x-2,y)]);path([(x+2,y),(22,y)]);outline((x-2.4,y-2.4,x+2.4,y+2.4),2.4)
    if name=='Replay':
        d.arc((16,16,176,176),-62,215,fill=ink,width=14)
        path([(2,4),(3,10),(9,8)])
    if name=='Tick':path([(3,12),(9,18),(21,5)],18)
    if name=='Caret':path([(5,9),(12,16),(19,9)],17)
    if name=='Plus':path([(3,12),(21,12)],15);path([(12,3),(12,21)],15)
    blp(out/('Studio'+name+'.blp'),im.resize((64,64),Image.Resampling.LANCZOS))

