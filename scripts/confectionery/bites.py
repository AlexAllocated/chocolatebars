"""Pack the exposed corners and keyboard ends. Keep snaps and wrapped ends uncut."""
import json
from PIL import Image, ImageChops, ImageFilter
from cast import blp, compress, out


def render(directory, name):
    pose = json.loads((directory / (name+'.json')).read_text())
    with Image.open(directory / (name+'.png')) as image:
        return image.convert('RGBA'), image.width/pose['w'], image.height/pose['h']


def replace(path, image, y, x=0, width=1024):
    # BC3 blocks span four rows and columns in the tablet sheets.
    data = bytearray(path.read_bytes())
    assert len(data) == 1172 + width*512
    blocks = compress(image)
    stride = image.width*4
    for row in range(image.height//4):
        start = 1172 + (y//4+row)*width*4 + x*4
        data[start:start+stride] = blocks[row*stride:(row+1)*stride]
    path.write_bytes(data)


def fade(size, x, y):
    """Keep the full mold at both joins and the smaller bevel on the teeth."""
    ramp = Image.linear_gradient('L').resize(size)
    across = Image.linear_gradient('L').transpose(Image.Transpose.ROTATE_90).resize(size)
    return ImageChops.darker(across.point(lambda n: n*size[0]/x),
                             ramp.point(lambda n: n*size[1]/y))


def mask(flavor, name, image, box):
    # The thinner cracker projects a different silhouette. All other
    # recipes share the milk chocolate cut, regardless of their key shape.
    if flavor not in ('Chocolate', 'Smores'):
        return
    alpha = image.getchannel('A').transform((64,64), Image.Transform.EXTENT,
                                            box, Image.Resampling.BICUBIC)
    result = Image.new('RGBA', alpha.size, 'white')
    # Feather into the surrounding halo without a rectangular cutoff.
    alpha = alpha.filter(ImageFilter.GaussianBlur(.7))
    result.putalpha(Image.composite(alpha, result.getchannel("A"), fade(alpha.size, 6, 8)))
    suffix = 'Thin' if flavor=='Smores' else ''
    blp(out/('Bite'+name+suffix+'.blp'), result)


def pack_keyboard(flavor, directory):
    # Reuse the exposed 128px corner in the optional keyboard atlas.
    image, sx, sy = render(directory, 'ansi-bite')
    box = (9.29*sx, 2.805*sy, 11.89*sx, image.height)
    intact, _, _ = render(directory, 'ansi-extension')
    corner = image.resize((128,128), Image.Resampling.LANCZOS, box=box)
    original = intact.resize(corner.size, Image.Resampling.LANCZOS, box=box)
    # The unbitten corner is visible during the peel and the break.
    # Use the empty margin above the ANSI tablet (first sampled row 68).
    # Split at the last row of keys to keep the front bevel sharp.
    whole = Image.new("RGBA", (256,64))
    for i, (top, end) in enumerate(((2.1675,3.1675), (3.1675,4.74))):
        bounds = (box[0], (top+.75)*sy, box[2], min((end+.75)*sy,image.height))
        whole.paste(intact.resize((128,64), Image.Resampling.LANCZOS, box=bounds), (128*i,0))
    replace(out/(flavor+'TabletAnsi.blp'), whole, 0)
    # Preserve the full top step and the outer bevel of the last real keys.
    blend = Image.new('L', corner.size)
    blend.paste(fade((117,112), 16, 12), (11,16))
    replace(out/(flavor+'BreakBacking.blp'), Image.composite(corner, original, blend), 256)
    mask(flavor, 'Keys', image, (9.53*sx, 3*sy, 12.03*sx, 6*sy))


def pack_keypad(flavor, directory):
    # Two contiguous bands in the unused top margin. The full tablet
    # starts sampling at row 61. Match the UV guards in UI/Components/Confectionery.lua.
    image, sx, sy = render(directory, 'tartarusV2Pro-refillbite')
    wall, _, _ = render(directory, 'tartarusV2Pro-refillbare')
    bands = Image.new('RGBA', (288,56))
    for i in range(2):
        y = 4.125 + i*.785
        dx, dy = 1.94/286, .785/110
        box = ((5.38-dx)*sx, (.79+y-dy)*sy, (7.32+dx)*sx, (.79+y+.785+dy)*sy)
        band = image.resize((144,56), Image.Resampling.LANCZOS, box=box)
        if i==0:
            # Continue the vertical bevel to the first tooth beside key 23.
            old = wall.resize(band.size, Image.Resampling.LANCZOS, box=box)
            blend = Image.new("L", band.size)
            blend.paste(fade((36,16), 8, 16).transpose(Image.Transpose.FLIP_TOP_BOTTOM), (108,0))
            band.paste(old, (0,0), blend)
        bands.paste(band, (i*144,0))
    replace(out/(flavor+'TabletTartarusV2Pro.blp'), bands, 0)
    mask(flavor, 'Pro', image, (5.28*sx, 4.89*sy, 7.78*sx, 6.89*sy))


def side_casts(flavor, directory, whole, shoulder=False):
    # The five-column mold is shared with the full keyboard. Its camera
    # widens by .6 on each end, so the left of the frame is at -.13.
    if shoulder:
        name = "left-shoulder" if whole else "left-corner"
    else:
        name = "left-sides" if whole else "left-nibbled"
    pose = json.loads((directory / (name+".json")).read_text())
    with Image.open(directory / (name+".png")) as src:
        image = src.convert("RGBA")
    sx, sy = image.width / (pose["w"] + 1.2), image.height / pose["h"]
    origin = 1.05 if shoulder else .75
    if not whole and flavor in ("Chocolate","Smores"):
        # Keep the halo inside each impression. Separate tiny textures let
        # the mask clamp to white everywhere outside the tooth marks.
        thin = "Thin" if flavor=="Smores" else ""
        boxes = (("RightCorner",7.545-1.86,-.9,1.86,3.1),) if shoulder else (
                 ("Left",0,2.28,1.95,2.46),("Right",7.545-1.86,0,1.86,2.3))
        for side,x,y,w,h in boxes:
            box=((x+.13)*sx,(y+origin)*sy,(x+.13+w)*sx,(y+origin+h)*sy)
            matte=image.getchannel('A').resize((32,64),Image.Resampling.LANCZOS,box=box)
            cut=Image.new("RGBA",matte.size,"white")
            cut.putalpha(matte)
            blp(out/("Bite"+side+thin+".blp"),cut)
    for right in (False, True):
        # The left bite is always at the foot, so only the right end
        # needs an alternate pose for the top decorative row.
        if shoulder and not whole and not right:
            continue
        if shoulder:
            length = 2.55 if right else 2.35
            top, bottom = -.9, 4.74/4 if whole else 4.74/2
            w, strips = 128, 1 if whole else 2
        else:
            length = 3.4
            top, bottom = 0, 4.74
            w, strips = (96 if whole else 128), 4
        start = 7.545-length if right else 0
        cell = image.resize((w,64*strips), Image.Resampling.LANCZOS,
            box=((start+.13)*sx,(origin+top)*sy,(start+.13+length)*sx,(origin+bottom)*sy))
        ramp = Image.linear_gradient("L").transpose(Image.Transpose.ROTATE_90).resize(cell.size)
        # Feather the inside of each band into the fixed center. The
        # shorter shoulder must reach full opacity before the last cap.
        ramp = ramp.point(lambda a: min(255, max(0, (a-5)*(5.6 if shoulder else 2.7))))
        if not right:
            ramp = ramp.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        cell.putalpha(ImageChops.multiply(cell.getchannel('A'),ramp))
        if whole or shoulder:
            for i in range(strips):
                yield cell.crop((0,i*64,w,(i+1)*64))
        else:
            yield cell


def pack_sides(flavor, directory, whole):
    # Write only unused blocks so the other poses are bit-for-bit unchanged.
    if flavor == "PeanutCups":
        return
    name, x = ("TabletAnsi",256) if whole else ("Jacket",768)
    for cell in side_casts(flavor,directory,whole):
        replace(out/(flavor+name+".blp"),cell,0,x)
        x += cell.width
    assert x == 1024


def pack_shoulders(flavor, directory):
    # One reserved band above TabletLeft holds both exposed corners.
    # First sampled row of the normal tablet is 68. Leave a BC3 guard.
    if flavor == "PeanutCups":
        return
    x = 0
    for whole in (True, False):
        for cell in side_casts(flavor, directory, whole, shoulder=True):
            replace(out/(flavor+"TabletLeft.blp"), cell, 0, x, width=512)
            x += cell.width
    assert x == 512
