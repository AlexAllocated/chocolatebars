"""Use the jacket cutter to isolate just the paper above the moving HUD lights."""
import numpy as np
from PIL import Image, ImageDraw

from bar_edges import catalog, MEDIA
from blp import blp
from tartarus_sampler import fold_profile, sampler_geometry


# Reach past the free bevel, stopping before the first playable key.
LEFT_INSET=.215


def paper_cut(w,h,lip,right):
    line=[(round(x),y) for y,x in enumerate(lip)]
    outside=w if right else 0
    mask=Image.new('L',(w,h))
    ImageDraw.Draw(mask).polygon([(outside,0),*line,(outside,h)],255)
    return mask,line


def keyboard_rows(keys):
    for i,offset in enumerate((0,.5,.75,1.25)):
        first=.6475+offset
        yield first,first+sum(1 for _,ky,_,_ in keys if abs(ky-i-.2)<.01)


def keyboard_lip(layouts,model,W,H):
    right=model is not None
    d=model or 'ansi'
    _,h,outer,keys=layouts[d]
    size=2.75
    body=h+.38
    depth=[outer-last if right else first for first,last in keyboard_rows(keys)]
    # Follow the last *playable* column. Leave a small bite of the
    # neighboring impression, never a whole unassigned-looking key.
    # Step away before an extending row and in after a receding one.
    y=np.linspace(0,body,H)
    cut=np.full_like(y,depth[0]-.23)
    for i in range(1,len(depth)):
        dy=y-(i+.1675)
        delta=depth[i]-depth[i-1]
        run=.24+.14*abs(delta)
        t=np.clip(dy/run+(1 if delta<0 else 0),0,1)
        cut+=delta*t*t*(3-2*t)
    fibers=np.arange(0,body+.045,.045)
    rng=np.random.default_rng(1482 if right else 517)
    cut+=np.interp(y,fibers,rng.uniform(-.045,.045,len(fibers)))+.036*np.sin(y*12)
    # At the corner, start underneath the header flap, then open out
    # toward the first row. Otherwise the cut leaves a square step.
    cut+=.205*np.clip((.49-y)/.39,0,1)
    cut[y<.5]=np.minimum(cut[y<.5],depth[0]-.045)
    for i,gap in enumerate(depth):
        center=(y>=i+.66)&(y<i+.85)
        assert np.all((gap-cut[center]>.09)&(gap-cut[center]<.40)),(d,i)
    assert cut.max()<size-.02
    return (size-cut if right else cut)*W/size


def keypad_lip(width,pro,right,w,h):
    height=5.67 if pro else 4.85
    extra=round(h*.35/(height+.35))
    depths=fold_profile(h-extra)[int(right)]
    depth=np.pad(np.array(depths),(extra,0),mode="edge")*w/width
    return (w-depth if right else depth),extra


def write_mask(out,name,w,h,lip,right):
    mask,line=paper_cut(w,h,lip,right)
    # Include the foil drawn along the tear, stopping before its cast shadow.
    ImageDraw.Draw(mask).line(line,255,width=round(h*.013),joint="curve")
    # Match the half-texel insets of keyboardCuffs and samplerCuffs. Each
    # mask fills its own texture, even when the artwork uses an atlas cell.
    if w==512:
        box=(1,0,w-1,h*255.5/256)
    else:
        box=(w*.004,h*.002,w*.996,h*.998)
    image=Image.new("RGBA",(w//2,256),"white")
    image.putalpha(mask.resize(image.size,Image.Resampling.LANCZOS,box=box))
    blp(out/(name+".blp"),image)


def write_masks(out):
    _,layouts=catalog()
    _,cuff,insets,_=sampler_geometry()
    # Full and half keyboards end on the same stagger.
    right=keyboard_lip(layouts,"ansi",512,920)
    assert np.allclose(right,keyboard_lip(layouts,"left",512,920))
    write_mask(out,"JacketPaperLeft",512,920,keyboard_lip(layouts,None,512,920),False)
    write_mask(out,"JacketPaperRight",512,920,right,True)
    for pro,stock in ((False,"Sampler"),(True,"SamplerV2Pro")):
        for right,end in ((False,"Left"),(True,"Right")):
            width=cuff+(insets[1] if right else LEFT_INSET)
            lip,_=keypad_lip(width,pro,right,256,1024)
            write_mask(out,stock+"Paper"+end,256,1024,lip,right)


if __name__=='__main__':
    write_masks(MEDIA)
