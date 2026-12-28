"""Bake the same 3D poses used in the study, at production resolution for each recipe."""
from cast import here,root,blp,recipes,out
from bites import pack_keypad, pack_sides, pack_shoulders
import json, os, subprocess, sys, shutil
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path

PRESS_MOLDS = {'Smores', 'PeanutCups', 'IceCream'}

def tablet_texture(src,dims):
    image=src.resize(dims,Image.Resampling.LANCZOS)
    # BC3 chooses a shared color range for each 4x4 block. A single
    # near-transparent white or purple pixel can discolor the opaque lip.
    # Extend the nearest edge colors into the gutter, retaining exact coverage.
    alpha=image.getchannel("A")
    gutter=image.convert("RGBa").filter(ImageFilter.BoxBlur(3)).convert("RGBA")
    image.paste(gutter,mask=alpha.point(lambda a: 255 if a<96 else 0))
    image.putalpha(alpha)
    return image

def stick_atlas(flavor,directory):
    # Two poses leave the neighboring directions raised to cast their
    # actual shadows. Each cell spans 1.25 pitches around its molded face.
    plate=Image.new("RGBA",(256,128))
    directions=("N","NE","E","SE","S","SW","W","NW")
    for parity,style in enumerate(("cardinals","diagonals")):
        source=directory/("tartarusV2Pro-"+style)
        pose=json.loads(source.with_suffix(".json").read_text())
        keys={k["name"]:k for k in pose["keys"] if k["thumb"]}
        center=keys["31"]
        pose_center=(center["x"]+center["w"]/2,center["y"]+center["h"]/2)
        with Image.open(source.with_suffix(".png")) as image:
            sx,sy=image.width/pose["w"],image.height/pose["h"]
            for i in range(parity,8,2):
                k=keys[directions[i]]
                x,y=k["x"]+k["w"]/2,k["y"]+k["h"]/2
                box=((x-.625)*sx,(y-.625)*sy,(x+.625)*sx,(y+.625)*sy)
                cell=image.resize((64,64),Image.Resampling.LANCZOS,box=box)
                # A corner may just catch the next depressed piece. Split
                # the empty space halfway between the two radial axes.
                dx,dy=x-pose_center[0],y-pose_center[1]
                origin=(32-dx*64/1.25,32-dy*64/1.25)
                a,b=origin
                pen=ImageDraw.Draw(cell)
                for u,v in ((dx-dy,dy+dx),(dx+dy,dy-dx)):
                    pen.polygon([origin,(a+u*128,b+v*128),(a-dx*256,b-dy*256)],fill=(0,0,0,0))
                plate.paste(cell,(i%4*64,i//4*64))
    blp(out/(flavor+"SamplerV2ProStickDown.blp"),tablet_texture(plate,plate.size))


def loose_caps(flavor,directory,pose):
    # Use isolated casts for Keycaps only, mouse presses and optional
    # buttons. A crop of the attached keys would carry the base in the corners.
    masks={}
    for style,suffix in (("loose",""),("push","Down")):
        with Image.open(directory/("tartarusV2Pro-"+style+".png")) as image:
            sx,sy=image.width/pose["w"],image.height/pose["h"]
            for name,keycap in (("2","Keycap"),("23","SamplerV2ProShoulderKeycap"),("27","SamplerV2ProSlopeKeycap")):
                k=next(key for key in pose["keys"] if key["name"]==name)
                x,y=k["x"],k["y"]
                box=(x*sx,y*sy,(x+k["w"])*sx,(y+k["h"])*sy)
                dims=(128 if name=="2" else 256,128)
                cap=image.convert("RGBA").transform(dims,Image.Transform.EXTENT,box,Image.Resampling.BICUBIC)
                if name=="2":
                    cap.save(out/(flavor+keycap+suffix+".tga"))
                    blp(out/(flavor+"SamplerWafer"+suffix+".blp"),cap)
                else:
                    blp(out/(flavor+keycap+suffix+".blp"),cap)
                if flavor in ("Smores","IceCream"):
                    # Follow the actual cream on both poses. A generic chamfer
                    # cuts off the cushion and reveals a second chocolate edge.
                    stem=flavor+keycap.removesuffix("Keycap")
                    alpha=cap.getchannel("A")
                    mask=Image.new("RGBA",dims,"white")
                    mask.putalpha(alpha)
                    if name=="2":mask.save(out/(stem+"SlotMask"+suffix+".tga"))
                    else:blp(out/(stem+"SlotMask"+suffix+".blp"),mask)
                    masks.setdefault(stem,[]).append(alpha)
    for stem,poses in masks.items():
        from indicator_art import rim_atlas
        rims=rim_atlas(poses)
        if stem==flavor:rims.save(out/(stem+"KeyRims.tga"))
        else:blp(out/(stem+"KeyRims.blp"),rims.resize((1024,128),Image.Resampling.LANCZOS))


def fracture_plates(flavor,directory):
    # Minimalist layouts shed their backing along masks in deck coordinates.
    # Bake the same projections into those existing slots, with and without
    # the keys. The two views must match until the instant the slab splits.
    from bar_edges import bake,catalog,NAMES
    from peel_backing import BACKING_CELLS,CELL
    bare,layouts=catalog(legacy=False)
    atlas=Image.new("RGBA",(2*CELL[0],2*CELL[1]))
    for device in (*BACKING_CELLS,"tartarusV2Pro"):
        w,h,_,keys=layouts[device]
        pro=device=="tartarusV2Pro"
        keyboard=device in ("ansi","left")
        filename=(flavor+"SamplerV2Pro.blp" if pro else
                  bare[flavor]+(NAMES[device]+".tga" if keyboard else "Sampler.blp"))
        pose=json.loads((directory/(device+"-bare.json")).read_text())
        x=pose['keys'][0]['x']-keys[0][0]
        y=pose['keys'][0]['y']-keys[0][1]
        def deck(style,size):
            with Image.open(directory/(device+"-"+style+".png")) as raw:
                scaleX,scaleY=raw.width/pose['w'],raw.height/pose['h']
                box=(x*scaleX,y*scaleY,(x+w)*scaleX,(y+h)*scaleY)
                return raw.convert("RGBA").transform(size,Image.Transform.EXTENT,box,Image.Resampling.BICUBIC)
        full=deck("intact",(1024,512))
        board=deck("backing",CELL)
        board.putalpha(full.resize(CELL,Image.Resampling.LANCZOS).getchannel("A"))
        if keyboard:full.save(out/filename)
        else:blp(out/filename,full)
        if flavor in PRESS_MOLDS:
            # The HUD samples just the pressed rectangle. Keep the tray and
            # remaining key shapes registered to the deck through the press.
            # Preserve the half-keyboard atlas budget for both hand views.
            size=(512,256) if device=="left" and flavor=="Smores" else full.size
            down=deck("pressed",size)
            if keyboard:
                from art import feather_cells
                feather_cells(down,(w,h,[(None,*key) for key in keys]))
                down.save(out/(bare[flavor]+NAMES[device]+"Down.tga"))
                down.save(out/(flavor+NAMES[device]+"Down.tga"))
            elif pro:
                blp(out/(flavor+"SamplerV2ProDown.blp"),down)
                loose_caps(flavor,directory,pose)
            else:
                blp(out/(flavor+"Sampler.blp"),full)
                for prefix in (flavor,bare[flavor]):
                    blp(out/(prefix+"SamplerDown.blp"),down)
        if pro:blp(out/(flavor+"SamplerV2ProBacking.blp"),board)
        else:
            i=BACKING_CELLS[device]
            atlas.paste(board,(i%2*CELL[0],i//2*CELL[1]))
    blp(out/(flavor+"BreakBacking.blp"),atlas)
    # The matching end sheets also sample the bare keyboards.
    bake(flavor)


work=root/'.local/tablets'
work.mkdir(parents=True,exist_ok=True)
baker=os.environ.get('BLENDER','blender')
layout=subprocess.check_output(['lua5.1','scripts/confectionery/layout.lua'],cwd=root)
for flavor in sys.argv[1:] or recipes:
    stage=work/flavor
    directory=stage/'bakes'
    directory.mkdir(parents=True,exist_ok=True)
    for src in ('studio.py','ribbon-colors.json'):shutil.copyfile(here/src,stage/src)
    (stage/'pieces.tsv').write_bytes(layout)
    if not (directory/'sample.png').exists():
        with (stage/'sample.log').open('w') as log:
            subprocess.run([baker,'-b','-t','12','--factory-startup','--python-exit-code','1','-P',str(here/'morsels.py'),'--','ansi-bare','milk','512','18'],cwd=stage,check=True,env={**os.environ,'TABLET_RECIPE':flavor},stdout=log,stderr=log)
    molds=('ansi','left','tartarus','tartarusV2Pro')
    poses=['ansi-wrapped','tartarus-wrapped','tartarusV2Pro-wrapped','tartarus-stock','tartarusV2Pro-stock']
    poses.extend(device+'-refill'+pose for device in ('tartarus','tartarusV2Pro')
                 for pose in ('bare','wrapped','stock'))
    if flavor!="PeanutCups":poses.extend(("tartarusV2Pro-refillbite","left-sides","left-nibbled","left-shoulder","left-corner"))
    poses.extend(("tartarusV2Pro-cardinals","tartarusV2Pro-diagonals"))
    match_backing=flavor in PRESS_MOLDS or flavor in ("CookiesCream","MintChocolate")
    if match_backing:
        poses.extend(device+"-"+style for device in molds for style in ("intact","backing"))
    if flavor in PRESS_MOLDS:
        poses.extend(device+"-pressed" for device in molds)
        poses.extend(("tartarusV2Pro-loose","tartarusV2Pro-push"))
    for shape in (*molds,*poses):
        name=shape+'-bare' if shape in molds else shape
        image=directory/(name+'.png')
        pose=directory/(name+'.json')
        if (not image.exists() or not pose.exists() or
                (name.startswith('ansi-') and len(json.loads(pose.read_text())['keys'])!=40)):
            with (stage/(shape+'.log')).open('w') as log:
                subprocess.run([baker,'-b','-t','12','--factory-startup','--python-exit-code','1','-P',str(here/'bars.py'),'--',name,'milk','130','19'],cwd=stage,check=True,env={**os.environ,'TABLET_RECIPE':flavor},stdout=log,stderr=log)
        if shape in poses:continue
        src=Image.open(image).convert('RGBA')
        dims=(512 if shape=='left' else 1024,512)
        blp(out/(flavor+'Tablet'+shape[0].upper()+shape[1:]+'.blp'),tablet_texture(src,dims))
    if flavor!="PeanutCups":pack_keypad(flavor,directory)
    pack_sides(flavor,directory,True)
    pack_shoulders(flavor,directory)
    stick_atlas(flavor,directory)
    if match_backing:fracture_plates(flavor,directory)
    print(flavor,flush=True)

