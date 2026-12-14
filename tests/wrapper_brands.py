"""Ensure every localized wordmark and every playable print ships with the addon."""
import hashlib
import json
from pathlib import Path
import subprocess
from PIL import Image

root=Path(__file__).resolve().parents[1]
catalog=json.loads((root/"scripts/art/localized-brands.json").read_text())
flavors={p.stem for p in (root/"scripts/art/covers").glob("*.svg")}
locales={p.stem for p in (root/"Locales").glob("*.lua")}
assert len(flavors)==24 and set(catalog)==locales
signs=json.loads((root/"scripts/art/localized-scene-signs.json").read_text())
assert set(signs)==locales
for localized in signs.values():
    assert localized.keys()==signs["frFR"].keys() and all(v.strip() for v in localized.values())
lua='local H={};loadfile("WrapperBrands.lua")("",H); for k,v in pairs(H.brandCells) do print(k,unpack(v)) end'
rows=subprocess.check_output(["lua5.1","-e",lua],cwd=root,text=True)
cells={}
for row in rows.splitlines():
    edition,left,right,top,bottom=row.split()
    cells[edition]=tuple(round(float(i)*1024) for i in (left,top,right,bottom))
assert set(cells)=={"Full","Half","Right","Panorama","Wide","Banner","Refill","Kit","Thumb"}
assert {p.name for p in (root/"Media/Brands").iterdir()}==locales
for a,(l,t,r,b) in cells.items():
    assert 0<l<r<1024 and 0<t<b<1024
    for other,(x,y,xx,yy) in cells.items():
        assert a==other or min(r,xx)<=max(l,x) or min(b,yy)<=max(t,y)
for flavor in sorted(flavors):
    seen={k:set() for k in [*cells,"stamp","name"]}
    for locale in sorted(locales):
        assert set(catalog[locale])==flavors
        label=catalog[locale][flavor]
        assert label["name"].strip() and label["tagline"].strip()
        seen["name"].add(label["name"])
        directory=root/"Media/Brands"/locale
        for suffix,size in [("",1024),("Stamp",128)]:
            with Image.open(directory/f"{flavor}{suffix}.blp") as image:
                assert image.size==(size,size)
                for key,bounds in (cells.items() if not suffix else [("stamp",(0,0,size,size))]):
                    print_area=image.crop(bounds).convert("RGBA")
                    assert print_area.getbbox() and print_area.getchannel("A").getextrema()[1]==255
                    seen[key].add(hashlib.sha256(print_area.tobytes()).digest())
    for key,prints in seen.items():
        assert len(prints)==len(locales),(flavor,key,"repeated localization")
print(f"Verified {len(flavors)*len(locales)} distinct local brands, nine cover cuts per brand and all exposed logos.")
