"""Bake the actual runtime artwork. BLENDER may point at a portable Linux executable."""
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from finish_media import main as finish_media
from binding_icons import bake as bake_binding_icons
from indicator_art import bake as bake_indicators
from bar_edges import bake as bake_bar_edges
from wrapper_headers import bake as bake_wrapper_headers
from wrapper_stamps import bake as bake_wrapper_stamps
from tartarus_sampler import bake as bake_sampler
from tartarus_v2_pro import bake_all as bake_v2_pro
from peel_backing import bake as bake_peel_backing

root=Path(__file__).resolve().parents[1]
assets={"tartarus":("TartarusV2",(1024,1024)),"ansi":("TypingKeysFull",(1024,512)),
        "left":("TypingKeysLeft",(1024,512)),
        "ansiDown":("TypingKeysFullDown",(1024,512)),"leftDown":("TypingKeysLeftDown",(512,256)),
        "tartarusDown":("TartarusV2Down",(512,512))}

def feather_cells(image,layout):
    # Only the moving part of each cell should replace the board. Feather
    # the crop at its edges so a held rocker blends into adjacent directions.
    board_w,board_h,keys=layout
    sx,sy=image.width/board_w,image.height/board_h
    mask=Image.new("L",image.size)
    draw=ImageDraw.Draw(mask)
    for key,x,y,w,h in keys:
        pad=.15 if key=="K20" else 0
        inset=.025
        draw.rectangle((round((x+inset)*sx),round((y-pad+inset)*sy),
                        round((x+w-inset)*sx),round((y+h+pad-inset)*sy)),fill=255)
    mask=mask.filter(ImageFilter.GaussianBlur(.015*min(sx,sy)))
    image.putalpha(ImageChops.multiply(image.getchannel("A"),mask))

def chocolate_keycaps(folder,layouts,flavor):
    # Export keys-only views from the same renders so highlights, relief and
    # travel match the complete device. The alpha mask removes the housing.
    loose_caps=[
            ("Keycap","ansi","V" if flavor=="Neapolitan" else "5",.075,(128,128)),
            ("PadKey","tartarus","K18" if flavor=="Neapolitan" else "K13",.17,(128,128)),
            ("Roller","tartarus","WC",.14,(128,64))]
    if flavor=="Neapolitan":
        loose_caps.extend([("StrawberryKeycap","ansi","5",.075,(128,128)),
                           ("VanillaKeycap","ansi","T",.075,(128,128))])
    for name,device,control,radius,size in loose_caps:
        w,h,keys=layouts[device]
        _,x,y,kw,kh=next(k for k in keys if k[0]==control)
        for suffix in ("","Down"):
            im=Image.open(folder/(device+suffix+".png")).convert("RGBA")
            sx,sy=im.width/w,im.height/h
            crop=im.crop((round(x*sx),round(y*sy),round((x+kw)*sx),round((y+kh)*sy)))
            mask=Image.new("L",crop.size)
            draw=ImageDraw.Draw(mask)
            draw.rounded_rectangle((1,1,crop.width-2,crop.height-2),
                                   radius=round(min(crop.size)*radius),fill=255)
            crop.putalpha(ImageChops.multiply(crop.getchannel("A"),mask))
            crop.resize(size,Image.Resampling.LANCZOS).save(root/"Media"/(flavor+name+suffix+".tga"))

def binding_ink():
    # Superimpose the native shortcut pictograms to fit even the widest strokes.
    with Image.open(root/"Media"/"Bindings.tga") as atlas:
        alpha=atlas.getchannel("A")
    ink=Image.new("L",(64,64))
    for x in range(0,alpha.width,64):
        for y in range(0,alpha.height,64):
            ink=ImageChops.lighter(ink,alpha.crop((x,y,x+64,y+64)))
    return ink

def binding_print_box(alpha,ink):
    size=ink.width
    face=alpha.resize(ink.size,Image.Resampling.LANCZOS).filter(ImageFilter.MinFilter(3))
    face=face.point(lambda value: 255 if value>=200 else 0)
    offsets=sorted(range(-size//8,size//8+1),key=abs)
    for side in range(size,0,-1):
        glyph=ink.resize((side,side),Image.Resampling.LANCZOS).point(lambda value: 255 if value>=36 else 0)
        left=(size-side)//2
        for shift in offsets:
            top=left+shift
            if ImageChops.subtract(glyph,face.crop((left,top,left+side,top+side))).getbbox() is None:
                return side/size,.5-(top+side/2)/size
    raise ValueError("Key face has no clear binding area")

def cast_forms():
    source = root / "scripts" / "confectionery"
    with tempfile.TemporaryDirectory(prefix="chocolatebars-stamps-") as folder:
        output = Path(folder) / "stamps.json"
        subprocess.run([os.environ.get("BLENDER", "blender"), "-b", "--factory-startup",
                        "--python-exit-code", "1", "-P", str(source / "stamp.py"), "--",
                        str(output), "milk", "1", "1"], cwd=source, check=True)
        return json.loads(output.read_text())


def cast_face_metrics(flat, forms=None):
    """Fit existing spell stencils to the actual faces used by the 3D molds."""
    if forms is None:
        forms = cast_forms()
    # Mirrored side plates reverse the imprint, never the spell itself.
    # WoW's cooldown swipes also use the texture path, so bake just the
    # asymmetric stencils that cannot reuse their regular mask.
    textures = dict(re.findall(r'(\w+)=\{texture="(\w+)"', flat))
    mirrors = {}
    lines = [
        "-- The cast keys have different bevels from the flat press and loose caps.",
        "local function cast(die,span,x,y,asymmetric)",
        "    local stencil=H.actionFaces[die]",
        "    local function face(texture,dx)",
        "        return {texture=texture,span=span,x=dx,y=y,glyphScale=stencil.glyphScale,glyphY=stencil.glyphY}",
        "    end",
        "    local shape=face(stencil.texture,x)",
        '    if asymmetric then shape.reverse=face(stencil.texture.."Mirror",-x) end',
        "    return shape",
        "end",
        "H.castFaces={",
    ]
    for flavor, points in forms.items():
        xs, ys = zip(*points)
        span = max(max(xs)-min(xs), max(ys)-min(ys))
        x = round((min(xs)+max(xs)-1)/2, 5) or 0
        y = round((1-min(ys)-max(ys))/2, 5) or 0
        # Both use cup_outline with the same exponent at the stamp. The
        # older mint keycap has a square, diagonally offset top instead.
        die = "PeanutButter" if flavor == "MintChocolate" else flavor
        texture = textures[die]
        with Image.open(root / "Media" / (texture + ".tga")) as mask:
            mirror = mask.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            delta = ImageChops.difference(mask.getchannel("A"), mirror.getchannel("A"))
        # Ignore subpixel rounding on the two symmetric heart lobes.
        area = sum(i*n for i, n in enumerate(delta.histogram())) / 255
        if area > 4 or x:
            mirrors[texture + "Mirror.tga"] = mirror
        flag = ",true" if texture + "Mirror.tga" in mirrors else ""
        lines.append(f'    {flavor}=cast("{die}",{span:.5f},{x:g},{y:g}{flag}),')
    return "\n".join(lines + ["}", ""]), forms, mirrors


def bake_cast_faces(flat=None, forms=None):
    path = root / "UI/Components/ActionFaces.lua"
    if flat is None:
        flat = path.read_text().split("-- The cast keys")[0]
    cast, _, mirrors = cast_face_metrics(flat, forms)
    for filename, mask in mirrors.items():
        mask.save(root / "Media" / filename)
    path.write_text(flat + cast)


def bake_action_faces():
    with tempfile.TemporaryDirectory(prefix="chocolatebars-faces-") as folder:
        subprocess.run([os.environ.get("BLENDER","blender"),"-b","--python-exit-code","1",
                        "--python",str(root/"scripts/render_hardware.py"),"--",folder,
                        "Chocolate","bare","key-faces"],check=True)
        forms=json.loads((Path(folder)/"faces.json").read_text())
        outlines=json.loads((Path(folder)/"outlines.json").read_text())
        # Soft fillings use the same cast stamp at rest and during the .92-scale
        # press. The loose casts in tablets.py supply the expanding rims.
        measured=cast_forms()
        for flavor in ("Smores","IceCream"):
            forms[flavor]=measured[flavor]
        del forms["SmoresDown"],outlines["Smores"]
        bake_indicators(outlines)

    metrics=["-- Generated from the molded keyboard tops by scripts/art.py.",
             "-- Values are the square image span and center offsets in key units.",
             "local _,H=...", "H.actionFaces={"]
    def save(texture,asset):
        texture.resize((64,64),Image.Resampling.LANCZOS).save(root/"Media"/(asset+".tga"))

    ink=binding_ink()
    seen={}
    for flavor,points in forms.items():
        xs,ys=zip(*points)
        cx,cy=(max(xs)+min(xs))/2,(max(ys)+min(ys))/2
        span=max(max(xs)-min(xs),max(ys)-min(ys))
        size=384
        path=[(round((.5+(x-cx)/span)*(size-1)),round((.5+(y-cy)/span)*(size-1))) for x,y in points]
        alpha=Image.new("L",(size,size))
        outline=ImageDraw.Draw(alpha)
        outline.polygon(path,fill=255)
        # Leave a narrow lip of the actual chocolate visible around the print.
        outline.line(path+[path[0]],fill=0,width=round(.028*size/span),joint="curve")
        fingerprint=alpha.tobytes()
        name=seen.get(fingerprint)
        if name is None:
            name=seen[fingerprint]="ActionFace"+flavor
            mask=Image.new("RGBA",alpha.size,"white"); mask.putalpha(alpha)
            save(mask,name)
            # A tinted highlight with dark keylines, drawn inside the same face.
            edge=ImageChops.subtract(alpha,alpha.filter(ImageFilter.MinFilter(33)))
            border=Image.new("RGBA",alpha.size,(20,16,14))
            stripe=ImageChops.subtract(alpha.filter(ImageFilter.MinFilter(9)),alpha.filter(ImageFilter.MinFilter(25)))
            border.paste("white",mask=stripe)
            border.putalpha(edge); save(border,name+"Border")
        x=round(cx-.5,5) or 0
        y=round(.5-cy,5) or 0
        glyph_scale,glyph_y=binding_print_box(alpha,ink)
        metrics.append(f'    {flavor}={{texture="{name}", span={span:.5f}, x={x:g}, y={y:g}, '
                       f'glyphScale={glyph_scale:.5f}, glyphY={glyph_y:.5f}}},')
    bake_cast_faces("\n".join(metrics+["}",""]),measured)

def bake_devices(flavor,wrapped):
    prefix=flavor if wrapped else ("Unwrapped" if flavor=="Chocolate" else flavor+"Bare")
    with tempfile.TemporaryDirectory(prefix="chocolatebars-render-") as tmp:
        folder=Path(tmp)
        subprocess.run([os.environ.get("BLENDER","blender"),"-b","-t","12","--python-exit-code","1",
                        "--python",str(root/"scripts/render_hardware.py"),"--",str(folder),flavor,
                        "wrapped" if wrapped else "bare"],check=True)
        layouts=json.loads((folder/"layouts.json").read_text())
        for name,(target,size) in assets.items():
            image=Image.open(folder/(name+".png")).convert("RGBA")
            image=image.resize(size,Image.Resampling.LANCZOS)
            if name.endswith("Down"):
                feather_cells(image,layouts[name.removesuffix("Down")])
            image.save(root/"Media"/(prefix+target+".tga"))
        if wrapped:
            chocolate_keycaps(folder,layouts,flavor)

if __name__=="__main__":
    catalog="""local H={}; assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H)
for _,palette in ipairs(H.ui.themeOrder) do print(palette.artwork) end"""
    bake_binding_icons()
    bake_action_faces()
    for flavor in subprocess.check_output(["lua5.1","-"],input=catalog,text=True,cwd=root).splitlines():
        for wrapped in (True,False):
            bake_devices(flavor,wrapped)
    bake_bar_edges()
    bake_wrapper_headers()
    bake_wrapper_stamps()
    finish_media()
    bake_sampler()
    bake_v2_pro()
    bake_peel_backing()
