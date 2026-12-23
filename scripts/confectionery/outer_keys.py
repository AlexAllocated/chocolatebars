"""Bake just the two small blank corners shared by both wider keyboards.

Run after regenerating BreakBacking. Stack the corners vertically to leave
room beside them for the two keypad ends packed by jackets.py. Copy
compressed blocks directly to preserve the other surfaces.
"""
import json
import os
import shutil
import subprocess
import sys

from PIL import Image
from cast import compress, here, out, recipes, root
from bites import pack_keyboard
from focus_art import field, layouts, profiles


def pack(flavor, image, pose, relief):
    dest = out / (flavor + 'BreakBacking.blp')
    data = bytearray(dest.read_bytes())
    assert len(data) == 1172 + 1024 * 512
    sx, sy = image.width / pose['w'], image.height / pose['h']
    for i in range(2):
        # In deck units the first crop runs from (9.76,2.055) to (12.36,4.855).
        left = 9.76 - .47 - i * 3
        box = (left * sx, 2.805 * sy, (left + 2.6) * sx, image.height)
        corner = image.resize((128, 128), Image.Resampling.LANCZOS, box=box)
        blocks = compress(corner)
        for row in range(32):
            pos = 1172 + (64 + 32 * i + row) * 4096
            data[pos:pos+512] = blocks[row*512:(row+1)*512]
    # An extended hand has a single seven-column mask. ANSI pairs it
    # with the original five-column mask, so even mid-slide the light
    # never needs more than three simultaneous masks on a texture.
    blocks = compress(relief)
    for row in range(64):
        pos = 1172 + (64 + row) * 4096 + 1024
        data[pos:pos+1024] = blocks[row*1024:(row+1)*1024]
    dest.write_bytes(data)


if __name__ == '__main__':
    stage = root / '.local/keyboard-corners'
    directory = stage / 'bakes'
    directory.mkdir(parents=True, exist_ok=True)
    for name in ('studio.py', 'ribbon-colors.json'):
        shutil.copyfile(here / name, stage / name)
    (stage / 'pieces.tsv').write_bytes(subprocess.check_output(
        ['lua5.1', 'scripts/confectionery/layout.lua'], cwd=root))
    molds = profiles()
    keys = layouts()['left']
    keys += [(x + 5, y, shape) for i, (x, y, shape) in enumerate(keys) if
             i % 5 < (2, 2, 1, 0)[i // 5]]
    assert len(keys) == 25
    for flavor in sys.argv[1:] or recipes:
        with (stage / (flavor + '.log')).open('w') as log:
            for name in (('ansi-extension',) if flavor=='PeanutCups' else ('ansi-extension','ansi-bite')):
                subprocess.run([os.environ.get('BLENDER', 'blender'), '-b', '-t', '12',
                                '--factory-startup', '--python-exit-code', '1', '-P',
                                str(here / 'bars.py'), '--', name, 'milk', '130', '19'],
                               cwd=stage, check=True, env={**os.environ, 'TABLET_RECIPE': flavor},
                               stdout=log, stderr=log)
        pose = json.loads((directory / 'ansi-extension.json').read_text())
        with Image.open(directory / 'ansi-extension.png') as src:
            pack(flavor, src.convert('RGBA'), pose, field(keys, molds[flavor], 256, span=9.5))
        if flavor!="PeanutCups":pack_keyboard(flavor,directory)
        print(flavor, flush=True)
