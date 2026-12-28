"""Outline shaped type into the original wrapper's print separations.

Build tools only: python3-fonttools, python3-uharfbuzz, fonts-lobster,
fonts-bebas-neue, fonts-ibm-plex, fonts-urw-base35, fonts-comfortaa,
fonts-averia-serif-gwf, fonts-dejavu-core and fonts-noto-cjk.
BRAND_FONTS_DIR may point to an extracted /usr/share/fonts.
"""
from functools import lru_cache
import os
from pathlib import Path

from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
import uharfbuzz as hb

# The headline face, capitalization and arch belong to the individual product.
# The plate itself supplies the foil, shadows, gradients, ornaments and angles.
DESIGNS = {
    "Chocolate": ("BebasNeue-Bold.otf", True, .065),
    "DarkChocolate": ("P052-Bold.otf", True, .022),
    "WhiteChocolate": ("Z003-MediumItalic.otf", False, .020),
    "PeanutButter": ("IBMPlexSansCondensed-BoldItalic.ttf", True, .018),
    "PeanutCups": ("IBMPlexSansCondensed-BoldItalic.ttf", True, .018),
    "CookiesCream": ("URWBookman-Demi.otf", False, .049),
    "Caramel": ("URWBookman-DemiItalic.otf", False, .072),
    "MintChocolate": ("IBMPlexSansCondensed-Bold.ttf", True, .025),
    "ChocolateOrange": ("lobster.otf", False, .030),
    "ChocolateCherry": ("lobster.otf", False, .024),
    "Smores": ("AveriaSerifGWF-Bold.ttf", True, .020),
    "Honeycomb": ("URWBookman-Demi.otf", True, .052),
    "Ruby": ("P052-BoldItalic.otf", False, .030),
    "Pistachio": ("IBMPlexSansCondensed-BoldItalic.ttf", True, .018),
    "Wafer": ("URWBookman-Demi.otf", True, .054),
    "BirthdayCake": ("Comfortaa-Bold.ttf", False, .061),
    "RedVelvet": ("P052-Bold.otf", True, .045),
    "Ube": ("lobster.otf", False, .044),
    "Pretzel": ("IBMPlexSerif-Bold.ttf", True, .025),
    "Neapolitan": ("URWBookman-Demi.otf", True, .09),
    "Espresso": ("IBMPlexSansCondensed-BoldItalic.ttf", True, .0),
    "PeppermintBark": ("lobster.otf", False, .045),
    "Coconut": ("AveriaSerifGWF-BoldItalic.ttf", True, .041),
    "Brownie": ("IBMPlexSerif-Bold.ttf", True, .028),
    "IceCream": ("IBMPlexSansCondensed-Bold.ttf", True, .018),
    "Macadamia": ("URWBookman-Demi.otf", True, .030),
}
SERIF = ("P052", "URWBookman", "AveriaSerif", "Z003", "lobster", "IBMPlexSerif", "DejaVuSerif")
CJK = {"koKR": 1, "zhCN": 2, "zhTW": 3}


@lru_cache(None)
def font_file(name):
    roots = (Path(os.environ.get("BRAND_FONTS_DIR", "/usr/share/fonts")), Path("/usr/share/fonts"))
    for root in roots:
        path = next(root.rglob(name), None)
        if path:
            return path
    raise FileNotFoundError(f"Missing wrapper design font {name}")


@lru_cache(None)
def font_bytes(path):
    return path.read_bytes()


@lru_cache(None)
def typeface(path, index):
    tt = TTFont(path, fontNumber=index, lazy=True)
    hbfont = hb.Font(hb.Face(font_bytes(path), index))
    return tt.getGlyphSet(), tt.getGlyphOrder(), tt.getBestCmap(), hbfont


def face(locale, name, text):
    if locale in CJK:
        family = "Serif" if name.startswith(SERIF) else "Sans"
        path = Path(os.environ.get("NOTO_CJK_DIR", "/usr/share/fonts/opentype/noto")) / f"Noto{family}CJK-Bold.ttc"
        candidates = [(path, CJK[locale])]
    else:
        fallback = "DejaVuSerif-Bold.ttf" if name.startswith(SERIF) else "DejaVuSans-Bold.ttf"
        candidates = [(font_file(name), 0), (font_file(fallback), 0)]
    for path, index in candidates:
        glyphs, order, cmap, hbfont = typeface(path, index)
        if all(ord(ch) in cmap for ch in text):
            return glyphs, order, hbfont
    raise ValueError(f"Missing printable glyph in {locale}: {text}")


def paths(locale, text, name, box, arch=0, align="middle", stretch=(.76, 1.5), tracking=0):
    """Fit real ink bounds, including accents/descenders, inside the die line."""
    glyphs, order, hbfont = face(locale, name, text)
    buf = hb.Buffer()
    buf.add_str(text)
    buf.guess_segment_properties()
    buf.language = locale[:2]
    hb.shape(hbfont, buf)
    cursor = 0
    positions = []
    for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
        positions.append((order[info.codepoint], cursor+pos.x_offset, pos.y_offset))
        cursor += pos.x_advance + tracking*hbfont.face.upem
    bounds = BoundsPen(glyphs)
    positioned = []
    for glyph, x, y in positions:
        t = x/max(cursor, 1)
        lift = arch * hbfont.face.upem * (1 - (2*t-1)**2)
        matrix = Transform(1, 0, 0, -1, x, -y-lift)
        glyphs[glyph].draw(TransformPen(bounds, matrix))
        positioned.append((glyph, matrix))
    x0, y0, x1, y1 = bounds.bounds
    l,t,r,b = box
    sy = min((b-t)/(y1-y0), (r-l)/((x1-x0)*stretch[0]))
    sx = min((r-l)/(x1-x0), sy*stretch[1])
    w, h = sx*(x1-x0), sy*(y1-y0)
    left = {"middle":(l+r-w)/2, "start":l, "end":r-w}[align]
    fit = Transform(sx, 0, 0, sy, left-sx*x0, (t+b-h)/2-sy*y0)
    pen = SVGPathPen(glyphs, ntos=lambda n: f"{n:.2f}".rstrip("0").rstrip("."))
    for glyph, matrix in positioned:
        glyphs[glyph].draw(TransformPen(pen, fit.transform(matrix)))
    return pen.getCommands()
