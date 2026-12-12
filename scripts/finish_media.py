"""Bake the UI's leather, anodized-metal and enamel surfaces into WoW textures."""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFilter

MEDIA=Path(__file__).resolve().parents[1]/"Media"
rng=random.Random(249)

def material(size, base, relief=9, grain=2):
    w,h=size
    out=Image.new("RGBA",size)
    pixels=[]
    for y in range(h):
        for x in range(w):
            light=relief*(0.65-y/h)-2*(x/w-.38)**2 + grain*rng.uniform(-1,1)
            pixels.append(tuple(max(0,min(255,round(v+light))) for v in base)+(255,))
    out.putdata(pixels)
    return out

def save(im,name):
    im.save(MEDIA/(name+".tga"))

def rounded(im,xy,r,col,outline=None,width=1):
    ImageDraw.Draw(im).rounded_rectangle(xy,r,fill=col,outline=outline,width=width)

def cap():
    im=Image.new("RGBA",(128,128)); mask=Image.new("L",im.size)
    rounded(im,(2,4,125,127),14,"#101319")
    rounded(im,(2,2,125,123),13,"#42464a")
    rounded(im,(5,4,122,119),11,"#14171c")
    rounded(im,(8,6,119,111),10,"#73706a")
    rounded(mask,(10,8,117,108),9,255)
    im.paste(material(im.size,(43,45,48),19,1.6),(0,0),mask)
    ImageDraw.Draw(im).line([(17,11),(109,11)],fill="#626061",width=1)
    save(im,"Keycap")
    selection_rim()

def selection_rim():
    rim=Image.new("RGBA",(128,128))
    rounded(rim,(3,3,124,121),13,None,"#111722",12)
    rounded(rim,(6,6,121,118),10,None,"white",5)
    save(rim,"KeyRim")

def current_spell_border():
    # Leave the center clear for spell artwork and cooldown digits. Dark keylines
    # keep the tinted edge visible against both bright and dark icons.
    im=Image.new("RGBA",(128,128))
    radius=22
    rounded(im,(0,0,127,127),radius,None,(12,12,12,235),3)
    rounded(im,(3,3,124,124),radius-3,None,"white",7)
    rounded(im,(10,10,117,117),radius-10,None,(12,12,12,185),2)
    save(im.resize((64,64),Image.Resampling.LANCZOS),"CurrentSpellBorder")

def roller():
    im=Image.new("RGBA",(128,64))
    rounded(im,(2,2,125,62),10,"#17191c","#65615a",2)
    for x in range(8,121):
        glint=round(22+26*math.sin(math.pi*(x-7)/114)**1.5)
        ImageDraw.Draw(im).line((x,6,x,58),fill=(glint,glint+1,glint+4))
    for y in (10,22,34,46): ImageDraw.Draw(im).line((10,y,118,y),fill="#232529",width=2)
    save(im,"Roller")

def compass():
    im=Image.new("RGBA",(128,128))
    rounded(im,(5,5,122,122),28,"#111419","#56544e",3)
    rounded(im,(11,8,116,110),23,"#292c30","#44464a",3)
    save(im,"PadKey")

def pressed_caps():
    # With the housing hidden, draw the stationary socket and a shallow
    # key skirt. The bright lower edge and dark upper wall face opposite ways.
    for name,height,radius in [("Keycap",128,14),("PadKey",128,28),("Roller",64,10)]:
        im=Image.new("RGBA",(128,height))
        rounded(im,(2,2,125,height-2),radius,"#101317","#525457",2)
        rounded(im,(5,4,122,height-4),radius-2,"#0a0c10")
        top=14 if height==128 else 8
        rounded(im,(9,top,118,height-7),radius-4,"#525456")
        mask=Image.new("L",im.size)
        rounded(mask,(10,top+2,117,height-10),radius-5,255)
        im.paste(material(im.size,(31,34,38),9,1),(0,0),mask)
        if name=="Roller":
            for y in (15,26,37,48):
                ImageDraw.Draw(im).line((13,y,114,y),fill="#15171a",width=2)
        save(im,name+"Down")

def mark():
    im=Image.new("RGBA",(96,96))
    d=ImageDraw.Draw(im)
    d.polygon([(48,3),(85,25),(85,68),(48,91),(11,68),(11,25)],fill="#211f20",outline="#e0e0e0",width=4)
    d.line([(18,63),(18,29),(48,11),(78,29)],fill="#909090",width=2)
    for x,y in [(32,28),(50,28),(32,48),(50,48)]:
        d.rounded_rectangle((x,y,x+13,y+14),3,fill="#e9e9e9",outline="white",width=1)
    save(im.resize((128,128),Image.Resampling.LANCZOS),"Mark")

def dropdown_caret():
    im=Image.new("RGBA",(64,64))
    ImageDraw.Draw(im).polygon([(6,20),(13,13),(32,32),(51,13),(58,20),(32,46)],fill="white")
    save(im.resize((32,32),Image.Resampling.LANCZOS),"DropdownCaret")

def arrange_icon():
    # Bake each silhouette separately so its transparent edge survives atlas filtering.
    atlas=Image.new("RGBA",(64,32))
    for cell,unlocked in enumerate((False,True)):
        mask=Image.new("L",(128,128))
        draw=ImageDraw.Draw(mask)
        body_x=12 if unlocked else 20
        shackle_x=56 if unlocked else 32
        shackle_y=6 if unlocked else 10
        middle=shackle_y+32
        draw.arc((shackle_x,shackle_y,shackle_x+64,shackle_y+64),180,360,fill=255,width=16)
        draw.rectangle((shackle_x,middle,shackle_x+15,68),fill=255)
        draw.rectangle((shackle_x+49,middle,shackle_x+64,middle+4 if unlocked else 68),fill=255)

        draw.rounded_rectangle((body_x,60,body_x+88,116),radius=12,fill=255)
        center=body_x+44
        draw.ellipse((center-10,72,center+10,92),fill=0)
        draw.rectangle((center-5,84,center+5,102),fill=0)
        icon=Image.new("RGBA",(32,32),"white")
        icon.putalpha(mask.resize(icon.size,Image.Resampling.LANCZOS))
        atlas.paste(icon,(cell*32,0))
    save(atlas,"Arrange")

def settings_icon():
    mask=Image.new("L",(128,128))
    draw=ImageDraw.Draw(mask)
    teeth=[]
    for tooth in range(8):
        for fraction,radius in ((-.5,43),(-.30,43),(-.22,57),(.22,57),(.30,43)):
            angle=(tooth+fraction)*math.pi/4
            teeth.append((64+radius*math.cos(angle),64+radius*math.sin(angle)))
    draw.polygon(teeth,fill=255)
    draw.ellipse((45,45,83,83),fill=0)
    icon=Image.new("RGBA",(32,32),"white")
    icon.putalpha(mask.resize(icon.size,Image.Resampling.LANCZOS))
    save(icon,"SettingsGear")

def flavor_icon():
    # A wrapped sweet with a clear waist at either end, even on a 12px seal.
    mask=Image.new("L",(128,128))
    draw=ImageDraw.Draw(mask)
    draw.rounded_rectangle((36,36,92,92),radius=19,fill=255)
    draw.polygon([(8,35),(38,53),(38,75),(8,93),(15,65)],fill=255)
    draw.polygon([(120,35),(90,53),(90,75),(120,93),(113,65)],fill=255)
    draw.line([(70,38),(52,90)],fill=0,width=9)
    mask=mask.rotate(32,Image.Resampling.BICUBIC)
    icon=Image.new("RGBA",(64,64),"white")
    icon.putalpha(mask.resize(icon.size,Image.Resampling.LANCZOS))
    save(icon,"FlavorCandy")

def direction_arrows():
    scale=4
    mask=Image.new("L",(256*scale,128*scale))
    draw=ImageDraw.Draw(mask)
    outline=[(0,-17),(14,-2),(5,-2),(5,15),(-5,15),(-5,-2),(-14,-2)]
    for i in range(8):
        a=i*math.pi/4
        cx,cy=32+i%4*64,32+i//4*64
        draw.polygon([((cx+x*math.cos(a)-y*math.sin(a))*scale,
                       (cy+x*math.sin(a)+y*math.cos(a))*scale) for x,y in outline],fill=255)
    arrows=Image.new("RGBA",(256,128),"white")
    arrows.putalpha(mask.filter(ImageFilter.GaussianBlur(.6*scale)).resize(arrows.size,Image.Resampling.LANCZOS))
    return arrows


def controls():
    dropdown_caret()
    arrange_icon()
    settings_icon()
    flavor_icon()
    save(direction_arrows(),"Directions")
    for active in [False,True]:
        im=Image.new("RGBA",(128,64))
        d=ImageDraw.Draw(im)
        d.rounded_rectangle((3,5,125,59),27,fill="#dedede" if active else "#38383d",outline="white" if active else "#838387",width=3)
        save(im,"ToggleOn" if active else "ToggleOff")
    thumb=Image.new("RGBA",(64,64))
    ImageDraw.Draw(thumb).ellipse((1,1,62,62),fill="white")
    save(thumb,"ToggleThumb")

def main():
    cap(); current_spell_border(); roller(); compass(); mark(); controls()
    save(material((256,256),(29,28,31),12,1.5),"Panel")
    pressed_caps()

if __name__=="__main__": main()
