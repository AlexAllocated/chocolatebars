"""Bake the actual runtime artwork. BLENDER may point at a portable Linux executable."""
import os
import subprocess
import tempfile
from pathlib import Path
from PIL import Image
from finish_media import main as finish_media

root=Path(__file__).resolve().parents[1]
assets={"tartarus":("TartarusV2",(1024,1024)),"ansi":("TypingKeysFull",(1024,512)),
        "left":("TypingKeysLeft",(1024,512)),"right":("TypingKeysRight",(1024,512)),"Palm":("TartarusPalm",(512,512))}
with tempfile.TemporaryDirectory(prefix="handcaster-render-") as folder:
    subprocess.run([os.environ.get("BLENDER","blender"),"-b","-t","12","--python-exit-code","1",
                    "--python",str(root/"scripts/render_hardware.py"),"--",folder],check=True)
    for name,(target,size) in assets.items():
        image=Image.open(Path(folder)/(name+".png")).convert("RGBA")
        image.resize(size,Image.Resampling.LANCZOS).save(root/"Media"/(target+".tga"))
finish_media()
