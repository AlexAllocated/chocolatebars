"""Check the exact textures the game loads for all keyboard shapes and wrapper ends."""
from bisect import bisect_left
import sys
import hashlib
from io import BytesIO
from itertools import product
from pathlib import Path
import subprocess
from PIL import Image, ImageChops, ImageDraw, ImageFilter

root=Path(__file__).resolve().parents[1]
media=root/'Media'
sys.path.insert(0,str(root/'scripts'))
from bar_edges import NAMES, catalog
from peel_paper import fit_crimps

lua='local H={}; assert(loadfile("UI/Themes/Palettes.lua"))("chocolatebars",H); for _,p in ipairs(H.ui.themeOrder) do print(p.artwork) end'
flavors=subprocess.check_output(['lua5.1','-'],input=lua,text=True,cwd=root).splitlines()

def cell(alpha,i):
    w,h=alpha.width//8,alpha.height//8
    x=i%8*w;y=i//8*h
    return alpha.crop((x+1,y+1,x+w-1,y+h-1))

# Read the actual packed coordinates shipped to Lua, including the empty final pose.
dump = """
local H={}; assert(loadfile("UI/Components/PeelPaper.lua"))("chocolatebars",H)
for name,s in pairs(H.peelPaper) do
    io.write(name," ",s.width," ",s.height," ",#s,"\\n")
    for _,rectangles in ipairs(s) do
        io.write(string.char(#rectangles/4),rectangles)
    end
end
"""
stream=BytesIO(subprocess.check_output(['lua5.1','-'],input=dump.encode(),cwd=root))
geometry={}
while header:=stream.readline():
    name,width,height,count=header.decode().split()
    assert int(count)==48
    frames=[stream.read(4*stream.read(1)[0]) for _ in range(int(count))]
    geometry[name]=(int(width),int(height),frames)
assert len(geometry)==18

placements_dump = """
local H={}; assert(loadfile("UI/Components/PeelPaper.lua"))("chocolatebars",H)
for name,s in pairs(H.peelPaper) do
    if s.flavorInk then
        for flavor,box in pairs(s.flavorInk) do print(name,flavor,unpack(box)) end
    else print(name,"shared",unpack(s.ink)) end
end
"""
placements = {}
for line in subprocess.check_output(["lua5.1","-"],input=placements_dump,text=True,cwd=root).splitlines():
    name,flavor,*box = line.split()
    placements[name,flavor] = tuple(map(float,box))

seen = set()
ink_cores = {}
for flavor in flavors:
    for edition, size in (("Full",(1024,512)), ("Half",(512,512)), ("Right",(512,512)), ("Refill",(1024,512)), ("Panorama",(2048,512)), ("Wide",(2048,512)), ("Banner",(2048,512)), ("Kit",(1024,512)), ("Thumb",(256,512))):
        with Image.open(media/(flavor+"Cover"+edition+".blp")) as label:
            assert label.size==size and label.getchannel("A").getextrema()[1]==255
            assert label.getbbox() and len(label.convert("RGB").getcolors(size[0]*size[1]))>75
            if edition in ("Full", "Half", "Right"):
                core=label.getchannel("A").point(lambda v: 255 if v>=235 else 0)
                ink_cores[flavor,edition]=core.resize((256,128), Image.Resampling.BOX)
            digest=hashlib.sha256(label.tobytes()).digest()
            assert digest not in seen,(flavor,edition,"duplicate label")
            seen.add(digest)

def filtered_rgb(image, u, v):
    x = min(image.width-1, max(0, u*image.width-.5))
    y = min(image.height-1, max(0, v*image.height-.5))
    ix, iy = int(x), int(y)
    nx, ny = min(ix+1,image.width-1), min(iy+1,image.height-1)
    dx, dy = x-ix, y-iy
    corners = (image.getpixel((ix,iy)), image.getpixel((nx,iy)),
               image.getpixel((ix,ny)), image.getpixel((nx,ny)))
    return [((1-dx)*a+dx*b)*(1-dy)+((1-dx)*c+dx*d)*dy for a,b,c,d in zip(*corners)]


def check_paper(flavor, device, layout, closed):
    body_width, height, width, keys = layout
    native = NAMES[device.lower()]
    with (Image.open(media/(flavor+'PeelStock'+device+'.tga')) as stock,
          Image.open(media/(flavor+native+'.tga')) as sleeve,
          Image.open(media/(flavor+native+'Ends.tga')) as ends):
        patterned = flavor == 'PeppermintBark'
        assert stock.size == ((1024,512) if patterned else (512,256))
        assert stock.getchannel('A').getextrema() == (255,255)
        stock, sleeve, ends = (im.convert('RGB') for im in (stock,sleeve,ends))
    differences = {}
    def compare(name, a, b):
        differences.setdefault(name,[]).extend(abs(x-y) for x,y in zip(a,b))
    pitch = 10 if device=='Ansi' else 5
    for row in range(0,closed.height,2):
        v = (row+.5)/closed.height
        y = v*(height+1.37)-.90
        if not .12 <= y <= height-.12:
            continue
        # Use the boundary of the actual shipped closed cover, independently of
        # the stock generator. WoW composites the static sleeves at these UVs.
        first, _, last, _ = closed.crop((0,row,closed.width,row+1)).getbbox()
        left, right = first/closed.width, last/closed.width
        fixed_left = filtered_rgb(sleeve,left*width/body_width,y/height)
        fixed_right = filtered_rgb(ends,.5*(right*width-body_width/2)/(width-body_width/2),.5+.5*y/height)
        for joined in (0,.5):
            compare(('left',joined),fixed_left,filtered_rgb(stock,.5*left,joined+.5*v))
            compare(('right',joined),fixed_right,filtered_rgb(stock,joined+.5*right,.5*v))
        stagger = (0,.5,.75,1.25)[bisect_left((1.1675,2.1675,3.1675),y)]
        seam = keys[0][0]-.0325+stagger
        # Compare terminal-to-interior and interior-to-terminal seams of a row.
        for before, after in ((0,.5),(.5,0)):
            compare(('snap',before),filtered_rgb(stock,before+.5*(seam+pitch)/width,.5+.5*v),
                    filtered_rgb(stock,.5+.5*seam/width,after+.5*v))
    for edge,errors in differences.items():
        mean = sum(errors)/len(errors)
        assert mean < (5 if patterned else 3), (flavor,device,edge,'paper seam RGB error',round(mean,2))


def check_offcuts(device, layout, themes):
    body, height, width, keys = layout
    # The moving pieces use native art on the same two planes as the HUD.
    # No playable cap may end up in either departing piece.
    planes = ((0,body/2,'Left'),(body/2,width-body/2,'Right'))
    for origin, span, side in planes:
        with Image.open(media/f'Unwrap{device}{side}Mask.tga') as texture:
            mask = texture.getchannel('A')
            assert mask.getextrema()==(0,255)
        def on_piece(x,y):
            if not origin<=x<origin+span:
                return False
            return mask.getpixel((min(mask.width-1,int((x-origin)/span*mask.width)),
                                  min(mask.height-1,int(y/height*mask.height))))>128
        for x,y,w,h in keys:
            for fx,fy in product((.04,.96),(.06,.5,.94)):
                assert not on_piece(x+w*fx,y+h*fy),(device,side,'playable cap in broken mold')
        for name, bare in themes.items():
            with Image.open(media/(bare+NAMES[device.lower()]+'.tga')) as im:
                silhouette=im.getchannel('A')
            if name=="PeanutCups":
                # The paperboard stays whole as the staggered jacket lifts
                # away. Check the shipped jacket at each key and at the
                # free edge of the card, independently of the old mask.
                column=0 if side=="Left" else {"Ansi":1,"Left":2}[device]
                jacket_span=2.75
                start=width-jacket_span if column else 0
                with Image.open(media/(name+"Jacket.blp")) as jacket:
                    alpha=jacket.getchannel("A").crop((256*column,0,256*(column+1),256))
                for y in sorted({k[1] for k in keys}):
                    row=[k for k in keys if k[1]==y]
                    x=max(k[0]+k[2] for k in row) if column else min(k[0] for k in row)
                    for offset in (.20,.50,.80):
                        iy=round((y+offset)*255/(height+.38))
                        edge=alpha.crop((0,iy,256,iy+1)).point(lambda a:255 if a>=128 else 0).getbbox()
                        cut=start+edge[0 if column else 2]*jacket_span/256
                        assert abs(cut-x)<.085,(device,side,y,"cuff overlaps cup")
                        sy=int((y+offset)/height*silhouette.height)
                        card=silhouette.crop((0,sy,silhouette.width,sy+1)).point(lambda a:255 if a>=128 else 0).getbbox()
                        assert card[0]*body/silhouette.width<cut<card[2]*body/silhouette.width
                continue
            for y in sorted({k[1]+k[3]/2 for k in keys}):
                iy=int(y/height*silhouette.height)
                extent=silhouette.crop((0,iy,silhouette.width,iy+1)).point(lambda a: 255 if a>=128 else 0).getbbox()
                edge=extent[0 if side=='Left' else 2]*body/silhouette.width
                outward=-1 if side=='Left' else 1
                assert on_piece(edge+.1*outward,y) and not on_piece(edge-.13*outward,y),(device,side,name,'mold edge')


# The two released pieces must reconstruct one silhouette, and the break
# must go around every real control, including wheel gestures and the thumb.
bare_flavors, devices = catalog(legacy=False)
for device, (width, height, _, keys) in devices.items():
    mask_name = {"tartarus":"Sampler", "tartarusPro":"Sampler",
                 "tartarusV2Pro":"SamplerV2Pro"}.get(device,"Keyboard")
    top = Image.open(media/f"Break{mask_name}Top.tga").getchannel("A")
    bottom = Image.open(media/f"Break{mask_name}Bottom.tga").getchannel("A")
    assert ImageChops.difference(top, ImageChops.invert(bottom)).getbbox() is None
    for x,y,w,h in keys:
        # Exclude the single filtered texel at the edge of a cap.
        box = (round(x/width*top.width)+1, round(y/height*top.height)+1,
               round((x+w)/width*top.width)-1, round((y+h)/height*top.height)-1)
        low, high = top.crop(box).getextrema()
        assert low == high, (device, x, y, "fracture crosses a control")

for flavor,bare in bare_flavors.items():
    with Image.open(media/(flavor+"BreakBacking.blp")) as backing:
        assert backing.size==(1024,512)
        for i, device in ((0,"ansi"),(1,"left"),(3,"tartarus")):
            width,height,_,keys=devices[device]
            x0,y0=(i%2)*512,(i//2)*256
            plate=backing.crop((x0,y0,x0+512,y0+256)).convert("RGBA")
            source=bare+("Sampler.blp" if device=="tartarus" else NAMES[device]+".tga")
            with Image.open(media/source) as capped:
                solid=capped.convert("RGBA").resize(plate.size,Image.Resampling.LANCZOS)
            silhouette=lambda img: img.getchannel("A").point(lambda a: 255 if a>128 else 0)
            # Allow the one filtered pixel along a BC3 silhouette.
            a,b=silhouette(plate),silhouette(solid)
            for outside,inside in ((a,b),(b,a)):
                assert ImageChops.subtract(outside,inside.filter(ImageFilter.MaxFilter(3))).getbbox() is None, (flavor,device,"backing silhouette")
            for x,y,w,h in keys:
                box=(round((x+w*.18)*512/width), round((y+h*.18)*256/height),
                     round((x+w*.82)*512/width), round((y+h*.82)*256/height))
                assert plate.crop(box).getchannel("A").getextrema()[0]>240, (flavor,device,"hole beneath cap")
            if device!="tartarus":
                # The capless plate carries the flavor and lighting of the
                # gutter on each side, including the pale Neapolitan rows.
                # Average over a tenth of a key pitch on the biscuit. A
                # single pixel may fall in a dark perforation or on its rim.
                field=plate
                if flavor=="Smores":
                    field=plate.convert("RGB").filter(ImageFilter.BoxBlur(round(.10*512/width)))
                for x,y,w,h in keys:
                    def sample(x):
                        u,v=round(x*512/width),round((y+h*.5)*256/height)
                        if flavor=="CookiesCream":
                            # Compare the cream around each chip. A cookie can
                            # span the entire gutter between two keycaps.
                            rx,ry=round(.15*512/width),round(.15*256/height)
                            area=field.crop((u-rx,v-ry,u+rx,v+ry))
                            return [hi for lo,hi in area.getextrema()[:3]]
                        return field.getpixel((u,v))[:3]
                    mid=sample(x+w*.5)
                    neighbors=list(zip(sample(x-.025),sample(x+w+.025)))
                    assert max(abs(value-sum(pair)/2) for value,pair in zip(mid,neighbors))<25,(flavor,device,x,y,mid,neighbors)

bare_themes, layouts = catalog()
for device in ('Ansi','Left'):
    check_offcuts(device,layouts[device.lower()],bare_themes)
    with Image.open(media/('PeelMask'+device+'WW.blp')) as closed_atlas:
        closed = cell(closed_atlas.getchannel('A'),0).point(lambda v: 255 if v>=128 else 0)
    for flavor in flavors:
        check_paper(flavor,device,layouts[device.lower()],closed)
    for a,b in product('WOJ',repeat=2):
        shape=device+a+b
        with Image.open(media/('PeelMask'+shape+'.blp')) as mask, Image.open(media/('PeelFoil'+shape+'.blp')) as foil:
            assert mask.size==foil.size==(2048 if device=='Ansi' else 1024,1024)
            paper=mask.getchannel('A')
            area=[sum(level*n for level,n in enumerate(cell(paper,i).histogram())) for i in (0,16,29,47)]
            assert area[0]>area[1]>area[2]>area[3]==0,shape
            width,height,poses=geometry[shape]
            closed=cell(paper,0).point(lambda v:255 if v>=128 else 0)
            for flavor in flavors:
                box=placements[shape,"shared" if "J" in (a,b) else flavor]
                l,t,r,bot=(round(x*s) for x,s in zip(box,(width,height,width,height)))
                for edition in (("Full",) if device=="Ansi" else ("Half","Right")):
                    stamp=ink_cores[flavor,edition].resize((r-l,bot-t),Image.Resampling.BOX)
                    printed=Image.new("L",closed.size)
                    printed.paste(stamp,(l,t))
                    outside=ImageChops.subtract(printed,closed)
                    assert sum(outside.histogram()[128:])<=2,(shape,flavor,edition,"clipped foreground")
            for i,rectangles in enumerate(poses):
                target=cell(paper,i).point(lambda v: 255 if v>=128 else 0)
                target=fit_crimps(target,closed,a+b,layouts[device.lower()][2])
                assert target.size==(width,height)
                direct=Image.new('L',target.size)
                draw=ImageDraw.Draw(direct)
                total=0
                for left,top,right,bottom in zip(*[iter(rectangles)]*4):
                    assert 0<=left<right<=width and 0<=top<bottom<=height
                    draw.rectangle((left,top,right-1,bottom-1),fill=255)
                    total+=(right-left)*(bottom-top)
                assert direct.histogram()[255]==total, (shape,i,'overlapping pieces')
                mismatch=ImageChops.difference(direct,target).histogram()[255]
                assert mismatch <= width*height*.008, (shape,i,mismatch)
                if i==0:
                    for edge,side in ((0,a),(1,b)):
                        if side=="W":
                            m=round(.32*width/layouts[device.lower()][2])
                            x=m+1 if not edge else width-2-m
                            assert all(direct.getpixel((x,y)) for y in range(22,114)),(shape,"open crimp",x)
                    assert direct.getpixel((width//2,height//2))==255, (shape,"closed cover misses the middle keys")
                if i==47:assert total==0
            silver=foil.getchannel('A')
            for i in (20,35,47):assert cell(silver,i).getbbox(),shape
        with Image.open(media/('PeelRest'+shape+'.tga')) as finished:
            assert finished.size==(512,128)
            alpha=finished.getchannel('A')
            assert alpha.crop((64,0,448,64)).getbbox(),shape
            assert bool(alpha.crop((0,0,64,64)).getbbox())==(a!='J'),shape
            assert bool(alpha.crop((448,0,512,64)).getbbox())==(b!='J'),shape
            # Both atlas rows sample the same projection. At mid-height the
            # smooth left edge has a continuous reflection. Only the right
            # cross-section has dark windings between the bright ridges.
            for side,y,joined in (('left',96,a=='J'),('right',32,b=='J')):
                if joined:
                    continue
                start=0 if side=='left' else 448
                colors=[finished.getpixel((x,y)) for x in range(start,start+64)]
                values=[r for r,g,blue,opacity in colors if opacity>=240]
                assert values and (max(values)-min(values)>90)==(side=='right'),(shape,side)
print(f'Verified {len(seen)} illustrated covers, {2 * len(flavors)} wrapper stocks and all {len(geometry)*48} direct paper poses, foil sequences and resting spirals.')
