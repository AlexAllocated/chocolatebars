"""Bake the two moving chocolate silhouettes for each keyboard from its bare mold."""
from math import sin
from PIL import Image, ImageDraw
from bar_edges import catalog, MEDIA, NAMES


def bake(device, layout, plain):
    body, height, width, _ = layout
    with Image.open(MEDIA/(plain+NAMES[device]+'.tga')) as source:
        alpha = source.getchannel('A').point(lambda value: 255 if value >= 128 else 0)
    rows = [alpha.crop((0,y,alpha.width,y+1)).getbbox() for y in range(alpha.height)]
    first = next(i for i,row in enumerate(rows) if row)
    last = max(i for i,row in enumerate(rows) if row)
    for side in ('Left','Right'):
        # The native left plane covers the first half of the body. The right
        # end tile extends from the midpoint through the outer wrapped edge.
        origin,span = (0,body/2) if side=='Left' else (body/2,width-body/2)
        mask = Image.new('L',(512,512))
        draw = ImageDraw.Draw(mask)
        for y in range(mask.height):
            sample = min(last,max(first,int((y+.5)*alpha.height/mask.height)))
            row = rows[sample]
            # Break in the narrow chassis rim before the first playable cap.
            grain = .018*sin(y*.66)+.010*sin(y*.19)
            x = row[0]*body/alpha.width+.075+grain if side=='Left' else row[2]*body/alpha.width-.075+grain
            split = round((x-origin)/span*mask.width)
            endpoints = (0,split) if side=='Left' else (split,mask.width)
            draw.line((endpoints[0],y,endpoints[1],y),fill=255)
        image = Image.new('RGBA',mask.size,'white')
        image.putalpha(mask)
        image.save(MEDIA/('Unwrap'+device.capitalize()+side+'Mask.tga'))


if __name__=='__main__':
    flavors,layouts=catalog()
    for device in ('ansi','left','right'):
        bake(device,layouts[device],flavors['Chocolate'])
