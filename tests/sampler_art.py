"""Check the sampler BLPs the HUD loads, including each playable piece at HUD scale."""
from hashlib import sha256
from pathlib import Path
import sys
from PIL import Image, ImageChops

root = Path(__file__).resolve().parents[1]
media = root / "Media"
sys.path.insert(0, str(root / "scripts"))
from bar_edges import catalog
from tartarus_sampler import sampler_geometry, sampler_cocoa, fold_profile, px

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
        assert src.getchannel("A").getextrema() == alpha, path
        return src.convert("RGBA")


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
    assert seal.getpixel((400,243))[3]<32 and seal.getpixel((348,243))[3]>220
    smooth = texture(media / (flavor+"SamplerThumbHeader.blp"),(1024,256),(255,255))
    cocoa=sampler_cocoa(bare)
    for y in (117,125):
        band=smooth.crop((97,y,300,y+1)).convert("RGB")
        for (low,high),channel in zip(band.getextrema(),cocoa):
            assert high-low<=3 and max(abs(low-channel),abs(high-channel))<=8,(flavor,"thumb mold",y)
    thumb = texture(media / (flavor+"SamplerThumbEnd.blp"),(256,512))
    # The thumb has the identical right-hand wrapper over a flat extension.
    right_end=ends.crop((256,0,512,512))
    assert thumb.getpixel((248,55)) == right_end.getpixel((248,55))
    assert ImageChops.difference(thumb.convert("RGB"),right_end.convert("RGB")).getbbox()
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
    assert not ImageChops.difference(thumb.crop((0,42,256,95)).convert("RGB"),
                                     right_end.crop((0,42,256,95)).convert("RGB")).getbbox()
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

# V2 Pro uses a full-width backing and separate beveled keys for each cut.
from tartarus_v2_pro import geometry, mold_styles
w,h,fingers,_,_,keys,cuts,rows = geometry()
assert len(keys)==39 and cuts=={"K23":"Shoulder","K27":"Slope"}
styles=mold_styles()
for flavor in flavors:
    stem = flavor+"SamplerV2Pro"
    body = texture(media / (stem+".blp"),(1024,512))
    down = texture(media / (stem+"Down.blp"),(1024,512))
    backing = texture(media / (stem+"Backing.blp"),(512,256))
    texture(media / (stem+"Ends.blp"),(256,512))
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
