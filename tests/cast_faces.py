"""Check printed icons against Blender's inside bevel and WoW's actual anchors."""
from pathlib import Path
import subprocess
import sys

from PIL import Image, ImageDraw, ImageChops

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "scripts"))
from art import cast_face_metrics


def check():
    catalog = (root / "ActionFaces.lua").read_text()
    flat = catalog.split("-- The cast keys")[0]
    cast, forms, mirrors = cast_face_metrics(flat)
    assert flat + cast == catalog, "Rebuild the molded face metrics"
    for name, expected in mirrors.items():
        with Image.open(root / "Media" / name) as image:
            assert image.tobytes() == expected.tobytes(), name
    # Fit the runtime shape to the inner lip, allowing for antialiasing.
    read = """
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
HandCasterDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local b=H.makeTile(UIParent,false)
for _,p in ipairs(H.ui.themeOrder) do
    H.selectTheme(p.id)
    local raised=H.castFaces[p.artwork]
    local loose=H.actionFaces[p.artwork]
    for _,id in ipairs(H.mouseOrder) do
        local layout=H.layouts[id]
        for _,plate in ipairs({layout,layout.reverse}) do
            H.placeTile(b,UIParent,plate.keys[1],36,nil,"wrapped")
            assert(b.iconShape==(plate.mirror and raised.reverse or raised))
            assert(b.cd.swipeTexture==b.actionMask.tex and b.lockout.swipeTexture==b.actionMask.tex)
            H.setKeyDepressed(b,true)
            assert(b.iconShape==(H.actionFaces[p.artwork.."Down"] or loose))
            H.setKeyDepressed(b,false)
            H.placeTile(b,UIParent,plate.expanded.keys[#plate.expanded.keys],36,nil,"wrapped")
            assert(b.iconShape==loose)
        end
    end
    for _,mode in ipairs({"keycaps","unwrapped","wrapped"}) do
        H.placeTile(b,UIParent,H.layouts.left.keys[1],36,nil,mode)
        assert(b.iconShape==(mode=="keycaps" and loose or raised))
    end
    assert(b.cd.swipeTexture==b.actionMask.tex and b.arrow.mask==b.actionMask)
    print(p.artwork,b.faceMaskName,b.icon:GetWidth()/b.keyExtent,
        b.icon.point[4]/b.keyExtent,b.icon.point[5]/b.keyExtent)
end
"""
    rows = subprocess.check_output(["lua5.1", "-"], input=read, text=True, cwd=root).splitlines()
    assert set(forms) == {row.split()[0] for row in rows}
    size = 384
    for row in rows:
        flavor, name, *metrics = row.split()
        span, dx, dy = map(float, metrics)
        surface = Image.new("L", (size, size))
        ImageDraw.Draw(surface).polygon([(round(x*(size-1)), round(y*(size-1)))
                                        for x, y in forms[flavor]], fill=255)
        side = round(span*size)
        mask = Image.new("L", surface.size)
        with Image.open(root / "Media" / (name + ".tga")) as tex:
            ink = tex.getchannel("A").resize((side, side), Image.Resampling.LANCZOS)
        mask.paste(ink.point(lambda a: 255 if a >= 120 else 0),
                   (round((size-side)/2+dx*size), round((size-side)/2-dy*size)))
        outside = ImageChops.subtract(mask, surface).histogram()[255]
        assert outside == 0, (flavor, "ink outside stamped face", outside)
        coverage = mask.histogram()[255] / surface.histogram()[255]
        assert .85 < coverage < .96, (flavor, "incorrect inset", coverage)
    print(f"Verified {len(rows)} molded faces, mirrored mouse masks, pressed keys and loose caps.")


if __name__ == "__main__":
    check()
