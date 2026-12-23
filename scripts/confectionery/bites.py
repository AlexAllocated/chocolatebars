"""Pack the two exposed corners. Keep snaps and wrapped ends uncut."""
import json
from PIL import Image, ImageChops, ImageFilter
from cast import blp, compress, out


def render(directory, name):
    pose = json.loads((directory / (name+'.json')).read_text())
    with Image.open(directory / (name+'.png')) as image:
        return image.convert('RGBA'), image.width/pose['w'], image.height/pose['h']


def replace(path, image, y):
    # BC3 blocks span four rows and columns in a 1024 x 512 sheet.
    data = bytearray(path.read_bytes())
    assert len(data) == 1172 + 1024*512
    blocks = compress(image)
    stride = image.width*4
    for row in range(image.height//4):
        start = 1172 + (y//4+row)*4096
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
    # starts sampling at row 61. Match the UV guards in Confectionery.lua.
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
