"""Fit ordinary textured rectangles to the animated paper silhouettes baked for each keyboard."""
from itertools import product
from pathlib import Path
import re

from bar_edges import catalog
from cover_prints import FULL_TRIM

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RUN = re.compile(b"\xff+")
FRAME_COUNT = 48


def bands(image):
    """Merge similar scanlines with at most one source texel of edge movement."""
    pixels = image.tobytes()
    width, height = image.size
    boxes = []
    first = 0
    limits = []
    for y in range(height + 1):
        row = pixels[y * width:(y + 1) * width]
        edges = [edge for match in RUN.finditer(row) for edge in match.span()]
        if y < height and len(edges) == len(limits) and all(
            max(hi, edge) - min(lo, edge) <= 1 for edge, (lo, hi, _) in zip(edges, limits)
        ):
            limits = [(min(lo, edge), max(hi, edge), total + edge)
                      for edge, (lo, hi, total) in zip(edges, limits)]
            continue
        if limits:
            span = [round(total / (y - first)) for _, _, total in limits]
            boxes.extend((x1, first, x2, y) for x1, x2 in zip(span[::2], span[1::2]) if x2 > x1)
        first = y
        limits = [(edge, edge, edge) for edge in edges]
    return boxes


def fit_crimps(alpha, closed, ends, width):
    """Meet the molded sleeve at each crimp until the fold passes that row."""
    if 'W' not in ends:
        return alpha
    # The foil simulation follows the old diagonal side tear. The new paper
    # follows each key row instead. Extend only the outside edge of paper
    # that still reaches its closed position, never across the moving roll.
    w, h = alpha.size
    margin = round(.32 * w / width)
    limit = round(2.9 * w / width)
    frame = alpha.point(lambda v: 255 if v >= 128 else 0)
    raw = frame.tobytes()
    ref = closed.tobytes()
    for y in range(h):
        row = raw[y*w:(y+1)*w]
        if not row.strip(b'\0'):
            continue
        start, end = row.find(b'\xff'), row.rfind(b'\xff') + 1
        initial = ref[y*w:(y+1)*w]
        if ends[0]=='W' and start < limit and start <= initial.find(b'\xff')+1:
            frame.paste(255, (min(margin,start),y,start,y+1))
        if ends[1]=='W' and end > w-limit and end >= initial.rfind(b'\xff'):
            frame.paste(255, (end,y,max(w-margin,end),y+1))
    if ends[0]=='W':
        frame.paste(0,(0,0,margin,h))
    if ends[1]=='W':
        frame.paste(0,(w-margin,0,w,h))
    return frame


def paper_rectangles(alpha):
    solid = alpha.point(lambda value: 255 if value >= 128 else 0)
    horizontal = bands(solid)
    vertical = [(y1, x1, y2, x2) for x1, y1, x2, y2 in bands(solid.transpose(Image.Transpose.TRANSPOSE))]
    return min((horizontal, vertical), key=len)


def foreground_footprints(edition):
    # The backdrop prints at up to 90% opacity. Only the solid inks (lettering,
    # characters and their outlines) need to stay completely inside the tear.
    suffix = f"Cover{edition}.blp"
    footprints = {}
    common = Image.new("L", (256, 128))
    for path in sorted((ROOT / "Media").glob("*" + suffix)):
        with Image.open(path) as label:
            core = label.getchannel("A").point(lambda value: 255 if value >= 235 else 0)
            core = core.resize(common.size, Image.Resampling.BOX).point(lambda v: 255 if v else 0)
        core = core.filter(ImageFilter.MaxFilter(3))
        footprints[path.name.removesuffix(suffix)] = core
        common = ImageChops.lighter(common, core)
    if not footprints:
        raise ValueError(f"No {edition} cover inks")
    return common, footprints


def ink_bounds(alpha, aspect, device, ends, footprint):
    """Fit the important ink to the paper. Its soft scenic margins may bleed to the tear."""
    w, h = alpha.size
    x1, y1, x2, y2 = FULL_TRIM
    label_aspect = (x2 - x1) / (y2 - y1) if device == "Ansi" else 1
    rows = []
    for y in range(h):
        line = alpha.crop((0, y, w, y + 1)).point(lambda value: 255 if value >= 128 else 0)
        spans = list(RUN.finditer(line.tobytes()))
        rows.append(max((m.span() for m in spans), key=lambda v: v[1]-v[0], default=(0,0)))
    for height in range(round(.84 * h), 1, -1):
        width = round(height / h * w * label_aspect / aspect)
        if width < 1:
            continue
        core = footprint.resize((width, height), Image.Resampling.BOX)
        spans = [(y, bounds[0], bounds[2]) for y in range(height)
                 if (bounds := core.crop((0, y, width, y+1)).getbbox())]
        for top in sorted(range(round(.08*h), round(.94*h)-height+1),
                          key=lambda t: abs(t + height / 2 - .52 * h)):
            # Each ink scanline imposes a range of valid horizontal offsets.
            # A one-texel gutter keeps even small text clear of the silver lip.
            low = max(rows[top+y][0] + 1 - start for y, start, end in spans)
            high = min(rows[top+y][1] - 1 - end for y, start, end in spans)
            if low <= high:
                x = (low + high) / 2
                return x / w, top / h, (x + width) / w, (top + height) / h
    raise ValueError(f"No printable area on {device}{ends}")


def snapped_ink_bounds(device, aspect, footprint):
    # One placement for compact prints anywhere in a snapped row, including
    # the consumed outer end. Intersect the closed paper at all five positions.
    common = None
    for ends in ("WJ", "OJ", "JJ", "JW", "JO"):
        with Image.open(ROOT / "Media" / f"PeelMask{device}{ends}.blp") as mask:
            closed = mask.getchannel("A").crop((1, 1, mask.width // 8 - 1, mask.height // 8 - 1))
        common = closed if common is None else ImageChops.darker(common, closed)
    return ink_bounds(common, aspect, device, "snapped", footprint)


def generate():
    lines = [
        "-- Generated by scripts/peel_paper.py from the baked wrapper tear silhouettes.",
        "-- Each four-byte rectangle stores left, top, right, bottom in the printed sheet's texels.",
        "local _, H = ...",
        "H.peelPaper = {",
    ]
    largest = 0
    layouts = catalog()[1]
    # Fit both hand-specific illustrations inside one shared tear silhouette.
    common, half = foreground_footprints("Half")
    other, right = foreground_footprints("Right")
    assert half.keys() == right.keys()
    art = {"Ansi": foreground_footprints("Full"),
           "Left": (ImageChops.lighter(common, other),
                    {f: ImageChops.lighter(half[f], right[f]) for f in half})}
    joined = {}
    for device, left, right in product(art, "WOJ", "WOJ"):
        shape = device + left + right
        with Image.open(ROOT / "Media" / ("PeelMask" + shape + ".blp")) as mask:
            alpha = mask.getchannel("A")
        cw, ch = alpha.width // 8, alpha.height // 8
        _, body_height, wrap_width, _ = layouts[device.lower()]
        aspect = wrap_width / (body_height + .90 + .47)
        common, footprints = art[device]
        if "J" in (left, right):
            if device not in joined:
                joined[device] = snapped_ink_bounds(device, aspect, common)
            bounds = joined[device]
        else:
            closed = alpha.crop((1, 1, cw-1, ch-1))
            bounds = ink_bounds(closed, aspect, device, left+right, common)
        box = ",".join(f"{n:.6f}" for n in bounds)
        lines.append(f"    {shape} = {{width={cw - 2}, height={ch - 2}, ink={{{box}}},")
        if "J" not in (left, right):
            lines.append("        flavorInk = {")
            for flavor, footprint in footprints.items():
                fitted = ink_bounds(closed, aspect, device, left+right, footprint)
                lines.append(f"            {flavor} = " + "{" + ",".join(f"{n:.6f}" for n in fitted) + "},")
            lines.append("        },")
        original = alpha.crop((1, 1, cw-1, ch-1)).point(lambda v: 255 if v>=128 else 0)
        for pose in range(FRAME_COUNT):
            x, y = pose % 8 * cw, pose // 8 * ch
            tile = alpha.crop((x + 1, y + 1, x + cw - 1, y + ch - 1))
            boxes = paper_rectangles(fit_crimps(tile, original, left+right, wrap_width))
            encoded = "".join(f"\\{edge:03d}" for box in boxes for edge in box)
            lines.append(f'        "{encoded}",')
            largest = max(largest, len(boxes))
        lines.append("    },")
    lines.append("}")
    (ROOT / "UI/Components/PeelPaper.lua").write_text("\n".join(lines) + "\n")
    print(f"Generated paper geometry for {len(art)*9} wrapper shapes, up to {largest} regions per frame.")


if __name__ == "__main__":
    generate()
