"""Compare each released and held key, outline and swipe in the actual game files."""
from pathlib import Path
from functools import lru_cache
from zipfile import ZipFile
from io import BytesIO
from PIL import Image, ImageChops, ImageStat
import subprocess
import sys

root=Path(__file__).resolve().parents[1]
archive=ZipFile(sys.argv[1]) if len(sys.argv)>1 else None

@lru_cache(maxsize=96)
def image(name):
    path='Media/'+name+'.blp'
    source=BytesIO(archive.read('chocolatebars/'+path)) if archive else root/path
    with Image.open(source) as file:
        return file.convert('RGBA')

catalog=subprocess.check_output(['lua5.1','-e','''
local H={}
assert(loadfile("UI/Themes/Palettes.lua"))("",H)
assert(loadfile("UI/Components/PieceMasks.lua"))("",H)
for _,p in ipairs(H.ui.themeOrder) do
    for i,mold in pairs(H.pieceMasks[p.artwork]) do print(p.artwork,i,mold) end
end
'''],cwd=root,text=True)
recipes=set()
molds=set()
poses=0
for line in catalog.splitlines():
    flavor,key,die=line.split()
    recipes.add(flavor)
    molds.add(die)
    sheet=image(flavor+'Pieces')
    assert sheet.size==(512,512)
    cell=int(key)
    variants=[cell%32]
    if flavor=='Neapolitan':
        variants.extend({0:[24,25],1:[26,28],14:[15]}.get(cell%32,[]))
    for i in variants:
        w=128 if i in (1,3,5,8,10,12,26,28) else 64
        samples=[]
        for row,suffix in enumerate(('','Down')):
            x,y=i%8*64,i//8*64+row*256
            key=sheet.crop((x,y,x+w,y+64))
            if cell==32:key=key.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            samples.append(key.convert('RGBa'))
            alpha=key.getchannel('A')
            mask=image(die+suffix).getchannel('A')
            error=ImageStat.Stat(ImageChops.difference(mask,alpha)).mean[0]
            assert error<2.5,(flavor,i,suffix,die,error)
            assert alpha.getextrema()[1]==255
            if i in (3,5):
                # The two angled keys span the entire control, even on a heart or cup theme.
                assert alpha.getpixel((117,8))>180 and alpha.getpixel((117,60))<30,(flavor,i)
            rims=image(die+'Rims').getchannel('A')
            footprint=alpha.resize((64,64)).point(lambda a:255 if a>48 else 0)
            previous=0
            for column in range(4,8):
                rim=rims.crop((column*64,row*64,(column+1)*64,row*64+64))
                assert rim.getbbox() and rim.getextrema()[1]>200
                outside=ImageChops.subtract(rim,footprint)
                area=ImageStat.Stat(rim).sum[0]
                assert ImageStat.Stat(outside).sum[0]<.045*area,(flavor,i,die,column)
                if column>=5:
                    assert area>previous,(flavor,i,die,column)
                    previous=area
            poses+=1
        assert ImageChops.difference(*samples).convert('RGB').getbbox(),(flavor,i,'missing press')
print(f'Checked {poses} poses, {len(recipes)} flavors and {len(molds)} distinct outlines and cooldown masks.')
