"""Bake the actual runtime artwork. BLENDER may point at a portable Linux executable."""
import json
import os
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from finish_media import main as finish_media
from binding_icons import bake as bake_binding_icons

root=Path(__file__).resolve().parents[1]
assets={"tartarus":("TartarusV2",(1024,1024)),"ansi":("TypingKeysFull",(1024,512)),
        "left":("TypingKeysLeft",(1024,512)),"right":("TypingKeysRight",(1024,512)),"Palm":("TartarusPalm",(512,512)),
        "ansiDown":("TypingKeysFullDown",(1024,512)),"leftDown":("TypingKeysLeftDown",(512,256)),
        "rightDown":("TypingKeysRightDown",(512,256)),"tartarusDown":("TartarusV2Down",(512,512))}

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

with tempfile.TemporaryDirectory(prefix="handcaster-render-") as folder:
    subprocess.run([os.environ.get("BLENDER","blender"),"-b","-t","12","--python-exit-code","1",
                    "--python",str(root/"scripts/render_hardware.py"),"--",folder],check=True)
    layouts=json.loads((Path(folder)/"layouts.json").read_text())
    for name,(target,size) in assets.items():
        image=Image.open(Path(folder)/(name+".png")).convert("RGBA")
        image=image.resize(size,Image.Resampling.LANCZOS)
        if name.endswith("Down"):
            feather_cells(image,layouts[name.removesuffix("Down")])
        image.save(root/"Media"/(target+".tga"))
finish_media()
bake_binding_icons()
