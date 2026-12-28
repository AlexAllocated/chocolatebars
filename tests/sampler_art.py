"""Check the sampler BLPs the HUD loads, including each playable piece at HUD scale."""
from hashlib import sha256
from math import cos, pi, sin
from pathlib import Path
import sys
from PIL import Image, ImageChops

root = Path(__file__).resolve().parents[1]
media = root / "Media"
sys.path.insert(0, str(root / "scripts"))
from bar_edges import catalog
from tartarus_sampler import sampler_geometry, fold_profile, px

flavors, layouts = catalog(legacy=False)
w, h, _, _ = layouts["tartarus"]
finger_width, cuff, insets, keys = sampler_geometry()
assert len(keys) == 32
wheel = [keys[id] for id in ("WU","WC","WD")]
for i, (x,y,kw,kh) in enumerate(wheel):
    assert (kw,kh)==keys["K1"][2:] and x+kw<finger_width
    assert x>max(keys["K"+str(n)][0]+keys["K"+str(n)][2] for n in range(1,20))
    if i: assert x==wheel[i-1][0] and y>=wheel[i-1][1]+wheel[i-1][3]


def texture(path, size, alpha=(0,255)):
    with Image.open(path) as src:
        assert src.format == "BLP" and src.size == size, path
        if alpha is not None:
            assert src.getchannel("A").getextrema() == alpha, path
        return src.convert("RGBA")


# The shared header samples the tear at the five-column seam.
_, _, wrap, caps = layouts["ansi"]
column_px = 800 / (wrap - 2 * (caps[0][0] - .0325))
tear = round(96 + 5 * column_px)
distinct_lids = set()
for flavor, bare in flavors.items():
    lid = texture(media / (flavor + "SamplerLid.blp"), (512,512),(255,255))
    texture(media / (flavor + "SamplerStock.blp"), (1024,512),(255,255))
    distinct_lids.add(sha256(lid.tobytes()).digest())
    ends = texture(media / (flavor + "SamplerEnds.blp"), (512,1024))
    seal = texture(media / (flavor+"SamplerHeaderSeal.blp"),(1024,256))
    # Normal parts, including both cuffs, have paper over the complete seam.
    assert seal.crop((0,69,1024,128)).getchannel("A").getextrema()==(255,255)
    # On an already open end, the exposed tip meets the opening in the body.
    assert seal.getpixel((96,243))[3]<32 and seal.getpixel((125,243))[3]>220
    assert seal.getpixel((tear,243))[3]<32 and seal.getpixel((tear-round(.9*column_px),243))[3]>220
    smooth = texture(media / (flavor+"SamplerThumbHeader.blp"),(1024,256))
    thumb = texture(media / (flavor+"SamplerThumbEnd.blp"),(256,512),(255,255))
    # The printed band exposes the continuous casting all the way to
    # the thumb. Test the shoulder above its first button on both models.
    crown=texture(media / (flavor+"TabletCrown.blp"),(1024,512))
    assert smooth.getpixel((180,125))[3]<16
    for index,(width,x) in enumerate(((9.825,7.42),(11.805,7.83)),1):
        sx=round(1024*(x+.03)/width)
        sy=index*168+round(168*.95/2.0675)
        rgba=crown.getpixel((sx,sy))
        assert min(rgba[:3])>10 and rgba[3]==255,(flavor,"thumb mold",index,rgba)
        # The divider continues up into the exposed stock above the keys.
        groove=6.548 if index==1 else 7.058
        cx=round(1024*(groove+.03)/width)
        cy=168*index+72
        tone=lambda x: sum(crown.getpixel((x,cy))[:3])
        assert min(map(tone,range(cx-5,cx+5)))+8<tone(cx+10),(flavor,"thumb groove",index)
    for offset in (0,256):
        assert min(thumb.getpixel((126,offset+12))[:3])>12
        # Sample below the engraved diamonds on the Pro's side extension.
        face=thumb.getpixel((129,offset+232))
        # Thin bases continue through row 246. The carton has a printed
        # fold before its cut edge, the cracker has a deeper lower wall.
        wall_y={"IceCream":254,"Smores":252,"PeanutCups":254}.get(flavor,246)
        wall=thumb.getpixel((129,offset+wall_y))
        if flavor=="IceCream":
            # Cream should catch the light between the two dark biscuits.
            filling=thumb.getpixel((129,offset+249))
            assert sum(filling[:3]) > sum(face[:3])+140 and filling[3]==255,(offset,"missing ice cream")
        if flavor=="PeanutCups":
            fold=[thumb.getpixel((129,offset+i)) for i in range(246,251)]
            assert any(r>g+80 and g>b+30 and a==255 for r,g,b,a in fold),(flavor,offset,"missing orange fold")
        assert sum(face[:3])>sum(wall[:3])>30,(flavor,offset,"missing thumb wall")
    # Sample the playable mold and its continuation at the join. A gutter
    # between rows must have the same color on both sides (up to BC3 error).
    up=texture(media/(flavor+"Sampler.blp"),(1024,512))
    for row in (1,2,3):
        y=round((keys["K1"][1]+row-.035)/h*512)
        for side in range(2):
            core_x=insets[0] if side==0 else finger_width-insets[1]
            core=up.getpixel((round(core_x/w*1024),y))
            extra=ends.getpixel((252 if side==0 else 259,y))
            assert min(core[3],extra[3])>240 and max(abs(a-b) for a,b in zip(core[:3],extra[:3]))<=10,(flavor,side,row,core,extra)
    # The moving wing and permanent cuff meet at the curve the game uses for
    # the roll. Allow only the small intentional overlap across the silver lip.
    height=px(h)
    profiles=fold_profile(height)
    for side,depths in enumerate(profiles):
        assert max(depths)-cuff < .075, (flavor,side,"thumb gutter")
        for row in range(14,500,17):
            scan=round(row*(height-1)/511)
            local=depths[scan-4:scan+5]
            for x in range(4,253,9):
                depth=(255-x if side else x)/255*cuff
                alpha=ends.getpixel((side*256+x,512+row))[3]
                if depth < min(local)-.060: assert alpha<32,(flavor,side,row,x,"wing over sleeve")
                if depth > max(local)+.025: assert alpha>220,(flavor,side,row,x,"wing gap")
    # Only the narrow tip exposes fake chocolate. The wide end fully covers
    # the last decorative row on either side, including the right smooth thumb.
    alpha=ends.getchannel("A")
    for side,row in ((0,441),(1,66)):
        assert alpha.crop((256*side,512+row,256*(side+1),513+row)).getextrema()==(0,0)
    assert ends.getpixel((220,512+40))[3]>220 and ends.getpixel((290,512+472))[3]>220
    for suffix in ("", "Down"):
        texture(media / (flavor + "SamplerWafer" + suffix + ".blp"), (128,128))
    for prefix in (flavor, bare):
        up = texture(media / (prefix + "Sampler.blp"), (1024,512))
        down = texture(media / (prefix + "SamplerDown.blp"), (1024,512))
        for key, (x,y,kw,kh) in keys.items():
            rect = tuple(round(n * factor) for n,factor in zip(
                (x+.12*kw, y+.12*kh, x+.88*kw, y+.88*kh), (up.width/w,up.height/h)*2))
            face = up.crop(rect)
            assert face.getchannel("A").getextrema()[0] >= 200, (prefix,key,"missing cap")
            pressed = down.crop(rect)
            assert pressed.getchannel("A").getextrema()[0] >= 200, (prefix,key,"missing press")
            assert ImageChops.difference(face.convert("RGB"), pressed.convert("RGB")).getbbox(), (prefix,key)
assert len(distinct_lids) == len(flavors)
print(f"Verified {len(flavors)} flavor covers, wafer bites, snap ends and all {len(keys)} pressed targets.")

def check_stick(path):
    # Clockwise from north. The recessed face must reach from the center
    # button to the rim, leaving the button and the adjoining slices clear.
    alpha = texture(path, (256,128)).getchannel("A")
    for i in range(8):
        x, y = i%4*64, i//4*64
        a = i*pi/4
        def opacity(r, turn=0):
            dx = r*sin(a+turn)-.871*sin(a)
            dy = .871*cos(a)-r*cos(a+turn)
            return alpha.getpixel((x+int(32+dx*64/1.25), y+int(32+dy*64/1.25)))
        for r in (.56, .85, 1.16):
            for turn in (-.23, 0, .23):
                assert opacity(r, turn) > 220, (path, i, r, turn)
        assert max(opacity(.36), opacity(1.39), opacity(.85, -.5), opacity(.85, .5)) < 16, (path, i)


# V2 Pro uses a full-width backing and separate beveled keys for each cut.
from tartarus_v2_pro import geometry, mold_styles
w,h,fingers,_,_,keys,cuts,rows = geometry()
assert len(keys)==39 and cuts=={"K23":"Shoulder","K27":"Slope"}
styles=mold_styles()
for flavor in flavors:
    stem = flavor+"SamplerV2Pro"
    check_stick(media / (stem+"StickDown.blp"))
    body = texture(media / (stem+".blp"),(1024,512))
    down = texture(media / (stem+"Down.blp"),(1024,512))
    backing = texture(media / (stem+"Backing.blp"),(512,256))
    # The card tray has a softer cut than molded chocolate. Only the
    # antialiased outer edges may let the background show through.
    ends = texture(media / (stem+"Ends.blp"),(256,512),alpha=None).getchannel("A")
    assert ends.crop((0,4,256,508)).getextrema()==(255,255), (flavor,"sleeve gap")
    for row in (0,511):
        lo,hi=ends.crop((0,row,256,row+1)).getextrema()
        assert lo<128 and hi==255, (flavor,row,"sleeve cut")
    for key,(x,y,kw,kh) in keys.items():
        box = (round(x*1024/w),round(y*512/h),round((x+kw)*1024/w),round((y+kh)*512/h))
        a,b=body.crop(box),down.crop(box)
        assert a.getchannel("A").getextrema()[0]>240,(flavor,key,"missing cap")
        assert ImageChops.difference(a.convert("RGB"), b.convert("RGB")).getbbox(),(flavor,key,"missing travel")
        assert backing.getpixel((round((x+kw/2)*512/w),round((y+kh/2)*256/h)))[3]>240
    outline=("Chocolate" if flavor in styles else flavor)+"SamplerV2Pro"
    for cut in cuts.values():
        texture(media / (outline+cut+"KeyRims.blp"),(1024,128))
        for pose in ("","Down"):
            texture(media / (stem+cut+"Keycap"+pose+".blp"),(256,128))
            mask=texture(media / (outline+cut+"SlotMask"+pose+".blp"),(256,128)).getchannel("A")
            assert mask.getpixel((60,64))>230 and mask.getpixel((221,108))<20
print(f"Verified all {len(keys)} V2 Pro controls, angled keycaps, masks, rims and backing in {len(flavors)} flavors.")
