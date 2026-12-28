"""Bake the eight physical plates using Blender 4.5 and the keyboard recipes."""
import ast, hashlib, json, os, re, subprocess, sys
from pathlib import Path
from PIL import Image, ImageColor
here=Path(__file__).resolve().parent
root=here.parents[1]
sys.path.insert(0,str(here.parent))
from blp import blp as encode
import ispc_texcomp as ispc


def compress(image):
    # Fit the BC3 endpoints to the color of the chocolate and the fine rim.
    # The basic DDS encoder breaks high contrast outlines into 4x4 squares.
    return ispc.compress_blocks_bc3(ispc.RGBASurface(image.tobytes(),*image.size))


def blp(path,image):
    encode(path,image,encoder=compress)

src=(here.parent/'render_hardware.py').read_text()
recipes=ast.literal_eval(src[src.index('recipes=')+8:src.index('# Each ring')].strip())
foils={flavor:ImageColor.getrgb('#'+metal) for flavor,metal in
       re.findall(r'artwork="(\w+)", foil="([a-f0-9]{6})"',(root/'UI/Themes/Palettes.lua').read_text())}
assert foils.keys()==recipes.keys()
cache=root/'.local/cast'
cache.mkdir(parents=True,exist_ok=True)
out=root/'Media'
def run(script,shape,f):
    name='gold' if shape=='tray' else f'mouse-{f}-{shape}'
    png=cache/(name+'.png')
    stamp=png.with_suffix('.sha256')
    # The plate data and casting tools are shared with the playable keys.
    sources=[here/script,here/'mold.py',here/'caps.py',here/'recipes.py',
             here.parent/'render_hardware.py']
    plate=b''.join(row for row in (cache/'plates.tsv').read_bytes().splitlines(True)
                   if row.split()[0]==shape.encode())
    digest=hashlib.sha256(b''.join(p.read_bytes() for p in sources)+plate).hexdigest()
    if not png.exists() or not stamp.exists() or stamp.read_text()!=digest:
        with (cache/(name+'.log')).open('w') as log:
            subprocess.run([os.environ.get('BLENDER','blender'),'-b','-t','12','--factory-startup','--python-exit-code','1','-P',str(here/script),'--',shape,f,'896','20'],check=True,stdout=log,stderr=log,cwd=cache)
        stamp.write_text(digest)
    return Image.open(png).convert('RGBA').resize((512,256),Image.Resampling.LANCZOS)
if __name__=='__main__':
    (cache/'recipes.json').write_text(json.dumps(recipes))
    (cache/'plates.tsv').write_bytes(subprocess.check_output(['lua5.1',str(here/'mouse_layout.lua')],cwd=root))
    tray=run('bake.py','tray','Chocolate')
    tray=Image.merge('RGBA',(tray.getchannel('R'),)*3+(tray.getchannel('A'),))
    blp(out/'MouseTray.blp',tray)
    for f in sys.argv[1:] or recipes.keys():
        for i in ['12','6','2','3','4','9','ring','hex']:
            blp(out/f'{f}Mouse{i}.blp',run('mold.py',i,f))
        print(f,flush=True)
