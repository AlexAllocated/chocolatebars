"""Bake the isolated key atlas for each flavor with the tablet studio."""
from cast import here,root,blp,recipes,out
import json, os, subprocess, sys, shutil
from PIL import Image, ImageFilter

def bake(flavor):
    stage=root/'.local/pieces'/flavor
    directory=stage/'bakes'
    directory.mkdir(parents=True,exist_ok=True)
    for src in ('studio.py','ribbon-colors.json'):shutil.copyfile(here/src,stage/src)
    (stage/'pieces.tsv').write_bytes(layout)
    sheet=Image.new('RGBA',(512,512))
    for row,style in enumerate(('pieces','pushPieces')):
        name='tartarusV2Pro-'+style
        with (stage/(style+'.log')).open('w') as log:
            subprocess.run([os.environ.get('BLENDER','blender'),'-b','-t','10','--factory-startup','--python-exit-code','1','-P',str(here/'bars.py'),'--',name,'milk','128','18'],cwd=stage,check=True,env={**os.environ,'TABLET_RECIPE':flavor},stdout=log,stderr=log)
        pose=json.loads((directory/(name+'.json')).read_text())
        with Image.open(directory/(name+'.png')) as image:
            sx,sy=image.width/pose['w'],image.height/pose['h']
            for k in pose['keys']:
                x,y,w,h,i=(k[f] for f in ('x','y','w','h','cell'))
                box=x*sx,y*sy,(x+w)*sx,(y+h)*sy
                piece=image.resize((128 if w>1.3 else 64,64),Image.Resampling.LANCZOS,box=box)
                alpha=piece.getchannel('A')
                assert alpha.getextrema()[1]==255,(flavor,i)
                # BC3 endpoints at a transparent edge must retain the color of its lip.
                gutter=piece.convert('RGBa').filter(ImageFilter.BoxBlur(3)).convert('RGBA')
                piece.paste(gutter,mask=alpha.point(lambda a:255 if a<72 else 0))
                piece.putalpha(alpha)
                sheet.paste(piece,(64*(i%8),256*row+64*(i//8)))
    sheet.save(stage/'proof.png')
    blp(out/(flavor+'Pieces.blp'),sheet)
    print(flavor,flush=True)

if __name__=='__main__':
    layout=subprocess.check_output(['lua5.1','scripts/confectionery/layout.lua'],cwd=root)
    for flavor in sys.argv[1:] or recipes:bake(flavor)
