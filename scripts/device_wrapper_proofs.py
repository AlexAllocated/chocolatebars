"""Render closed/open device proofs using the addon's Lua geometry and shipped art.
Run from the repository root with an output directory and optional locale codes.
"""
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
import argparse
import subprocess
import zipfile
from localized_wrappers import font as label_font
BASE=Path(__file__).parent
R=Image.Resampling.LANCZOS
S=4
LOCALES={
 'enUS':('English','English'),'frFR':('Français','French'),'deDE':('Deutsch','German'),
 'esES':('Español (España)','Spanish (Spain)'),'esMX':('Español (Latinoamérica)','Spanish (Latin America)'),
 'itIT':('Italiano','Italian'),'ptBR':('Português (Brasil)','Brazilian Portuguese'),'ruRU':('Русский','Russian'),
 'koKR':('한국어','Korean'),'zhCN':('简体中文','Simplified Chinese'),'zhTW':('繁體中文','Traditional Chinese')}
DEVICES=[('ansi','V2'),('left','V2'),('right','V2'),('tartarus','V2'),('tartarusPro','Pro'),('tartarusV2Pro','V2Pro')]
@lru_cache(None)
def font(size,locale='enUS',bold=True):
    return label_font(locale,"sans",max(1,round(size)))
@lru_cache(None)
def texture(name):
    path=Path('Media')/(name if '.' in name else name+'.tga')
    return Image.open(path).convert('RGBA')
def color(csv): return tuple(round(float(n)*255) for n in csv.split(',')[:3])
@lru_cache(768)
def image(name,uv,size,tint,alpha=1):
    src=texture(name);u,uu,v,vv=map(float,uv.split(','))
    bounds=(min(u,uu)*src.width,min(v,vv)*src.height,max(u,uu)*src.width,max(v,vv)*src.height)
    pic=src.resize(size,R,box=bounds)
    if uu<u:pic=pic.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if vv<v:pic=pic.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    if tint!=(255,255,255):pic=ImageChops.multiply(pic,Image.new('RGBA',size,(*tint,255)))
    if alpha!=1:pic.putalpha(pic.getchannel('A').point(lambda p:round(p*alpha)))
    return pic
def capture(locale,device,model,theme="chocolate",frame="closed",wrap="left"):
    rows=defaultdict(list)
    result=subprocess.check_output(['lua5.1',str(BASE/'capture_wrapper_proof.lua'),locale,device,model,theme,frame,wrap],text=True)
    for l in result.splitlines():
        name,*items=l.split('\t');rows[name].append(items)
    if device.startswith("tartarus"):
        # A missing independently anchored seal exposes the molded keys before
        # the first tear. Check coverage at both sides of the refill/thumb join.
        seal=[t for t in rows['peel'] if t[0]=='headerSeal']
        join=next(float(t[1]) for t in rows['title'] if float(t[1])>0)
        lid=next(t for t in rows['peel'] if t[0]=='lid')
        for x in (0.5,join-.5,join+.5):
            assert any(float(t[2])<=x<=float(t[2])+float(t[4]) and
                       float(t[3])+float(t[5])>=float(lid[3]) for t in seal), (locale,theme,model,wrap,frame,x)
    return rows
def position(x,y):
    return (round(float(x)*S),round(float(y)*S))
def piece(params):
    role,name,sx,sy,sw,sh,uv,tint,sa,*mask=params
    x,y,w,h=map(float,(sx,sy,sw,sh)); a,b=position(x,y); c,d=position(x+w,y+h)
    if c<=a or d<=b: return None
    im=image(name,uv,(c-a,d-b),color(tint),float(sa))
    if mask and mask[0]:
        m=image(mask[0],mask[1],im.size,(255,255,255))
        im=im.copy();im.putalpha(ImageChops.multiply(im.getchannel('A'),m.getchannel('A')))
    return a,b,im
def board(rows,locale,sealed):
    art=rows['art']
    base=[a for a in art if not (sealed and a[0] in ('rollLeft','rollBody','rollRight'))]
    pieces=[p for a in base if (p:=piece(a))]
    if sealed:
        pieces.extend(p for a in rows['peel'] if (p:=piece(a)))
        pieces.extend(p for a in art if a[0] in ('leftStamp','rightStamp') and (p:=piece(a)))
    xMin=min(x for x,y,p in pieces);yMin=min(y for x,y,p in pieces)
    out=Image.new('RGBA',(max(x+p.width for x,y,p in pieces)-xMin,max(y+p.height for x,y,p in pieces)-yMin))
    for x,y,p in pieces:out.alpha_composite(p,(x-xMin,y-yMin))
    draw=ImageDraw.Draw(out)
    def xy(x,y):a,b=position(x,y);return a-xMin,b-yMin
    def word(x,y,txt,size,ink,anchor='mm',stroke=0,maxwidth=None):
        f=font(size*S,locale)
        if maxwidth and f.getlength(txt)>maxwidth*S:
            f=font(size*S*maxwidth*S/f.getlength(txt),locale)
        draw.text(xy(x,y),txt,font=f,fill=ink,anchor=anchor,stroke_width=round(stroke*S),stroke_fill='#3c241c')
    headers={};controls={};titles={float(t[1]):t for t in rows['title']}
    for n,pos,parent,q,xx,yy,sw,sh,off,icon,uv,ink in rows['ctrl']:
        x,y,w,h,o=map(float,(xx,yy,sw,sh,off))
        if n=='header':headers[o]=(o+x,-y)
        elif n=='title':
            hx,hy=headers[o];t=titles[o];word(hx+x,hy-y,t[0],14,color(t[2]),'lm',maxwidth=float(t[-1])*36*.65)
        else:
            if n=='arrange':cx=o+x;cy=-y
            else:
                px,cy,pw=controls[(o,parent)];cx=px-pw/2+x-w/2
            controls[(o,n)]=(cx,cy,w)
            extent=15
            face=image(icon,uv,position(extent,extent),color(ink))
            out.alpha_composite(face,xy(cx-extent/2,cy-extent/2))
    if not sealed:
        for key,label,sx,sy,sw,sh,tint,arrow,symbol,wtitle,row in rows['key']:
            x,y,w,h=map(float,(sx,sy,sw,sh));ink=color(tint)
            if arrow!='-':
                i=int(arrow);u=i%4/4;v=(i//4)/2;n=9.8
                arrowpic=image('Directions',f'{u},{u+.25},{v},{v+.5}',position(n,n),ink)
                out.alpha_composite(arrowpic,xy(x-n/2,y-n/2))
            elif key in ['WU','WC','WD']:
                word(x,y,symbol,10.5,ink)
                word(x,y+h/2+4,label,7.8,ink,stroke=.5,maxwidth=w*1.1)
                if wtitle:word(x,y-h/2-4.8,wtitle,8.2,ink,stroke=.5,maxwidth=w*1.14)
            else:word(x,y-.6,label,10.5 if key!='THUMB' else 9.5,ink,maxwidth=w*.8)
    return out.crop(out.getbbox())
def page(locale,folder):
    native,english=LOCALES[locale]
    first=capture(locale,*DEVICES[0])
    im=Image.new('RGB',(1600,230+350*len(DEVICES)),'#241c1a');draw=ImageDraw.Draw(im)
    def label(x,y,text,size,style=locale,ink='#ffefd8',anchor='lm'):
        draw.text((x,y),text,font=font(size,style),fill=ink,anchor=anchor)
    emblem=Image.open('docs/discord-icon.png').convert('RGBA');emblem.thumbnail((58,58),R)
    im.paste(emblem,(48,28),emblem);label(118,56,'ChocolateBars',26,'enUS','#e2b994')
    label(1540,54,locale,22,'enUS','#d1b7a1','rm')
    label(50,128,native,54)
    label(1540,130,'  ·  '.join([first['device'][0][1], first['device'][0][2], 'QWERTY']),25,locale,'#eed2b5','rm')
    names=[];samples=[]
    for i,(device,model) in enumerate(DEVICES):
        rows=first if i==0 else capture(locale,device,model)
        names.append(rows['device'][0][0])
        top=195+350*i
        draw.rounded_rectangle((43,top,1557,top+330),radius=16,fill='#362824')
        label(68,top+32,names[-1],26)
        draw.line((800,top+63,800,top+303),fill='#544037',width=2)
        for cx,sealed in [(425,True),(1174,False)]:
            obj=board(rows,locale,sealed)
            obj.thumbnail((700,252),R)
            im.paste(obj,(cx-obj.width//2,top+64+(252-obj.height)//2),obj)
            if device in ('tartarus','tartarusPro'):samples.append(obj.tobytes())
    assert samples[0:2]==samples[2:4] and names[3:] == ['Tartarus V2','Tartarus Pro','Tartarus V2 Pro']
    filename=f'ChocolateBars-devices-{locale}.jpg'
    im.save(folder/filename,'JPEG',quality=95,subsampling=0,optimize=True)
    return folder/filename


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    parser.add_argument("locales",nargs="*",help="Defaults to every supported client locale")
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    locales=args.locales or list(LOCALES)
    with zipfile.ZipFile(args.output/"ChocolateBars-localized-device-proofs.zip","w") as archive:
        for locale in locales:
            path=page(locale,args.output)
            archive.write(path,path.name)
            image.cache_clear()
            texture.cache_clear()
    print(f"Rendered {len(locales)} language sheets with five devices each.")
