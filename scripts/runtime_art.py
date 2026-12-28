"""Build the half-keyboard hem atlas and select artwork used by the addon."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Media"
HEADER = "WrapperHeaderEnds.tga"
FULL = "TypingKeysFullEnds.tga"
# Match HUD.placeHems. Four pixels on either side of each sixteen-pixel strip
# protect filtered samples. The full keyboard also needs its original edge.
HEM_ROWS = {"Left": 192}
KEYBOARDS = ("Full", "Left")


def read_sheet(path):
    raw = path.read_bytes()
    # The source pipeline writes uncompressed, bottom-up BGRA, 1024 x 512.
    if (len(raw) != 18 + 1024 * 512 * 4 + 26 or raw[:3] != b"\0\0\2"
            or raw[12:18] != bytes((0, 4, 0, 2, 32, 8))):
        raise ValueError(f"Unexpected atlas format: {path}")
    return raw


def offset(x, y):
    return 18 + ((511 - y) * 1024 + x) * 4


def pack_header(path, header):
    """Copy source pixels into unused header rows, including filtering margins."""
    flavor = path.name.removesuffix(HEADER)
    result = bytearray(header)
    for hand, target in HEM_ROWS.items():
        source = path.with_name(f"{flavor}TypingKeys{hand}Ends.tga")
        sheet = read_sheet(source)
        for y in range(272, 496):
            # Include the neighboring texel at the left sampling boundary.
            if any(sheet[offset(511, y) + 3:offset(1024, y):4]):
                raise ValueError(f"Visible pixels outside the packed hems: {source} row {y}")
        for j in range(48):
            y = 252 + j if j < 24 else min(511, 492 + j - 24)
            start = offset(504, target + j)
            result[start:start + 520 * 4] = sheet[offset(504, y):offset(1024, y)]
    return bytes(result)


def runtime_bytes(path):
    """Blank only unsampled regions of the release copy. Keep source art intact."""
    if not path.name.endswith((HEADER, FULL)):
        return path.read_bytes()
    raw = read_sheet(path)
    if path.name.endswith(HEADER):
        if pack_header(path, raw) != raw:
            raise ValueError(f"Stale hems in {path}. Run python3 scripts/runtime_art.py")
        regions = [(0, 0, 136), (0, 248, 144)]
        regions.extend((504, y, 48) for y in HEM_ROWS.values())
    else:
        regions = [(504, 248, 264)]
    output = bytearray(len(raw))
    output[:18], output[-26:] = raw[:18], raw[-26:]
    for x, top, height in regions:
        for y in range(top, top + height):
            span = slice(offset(x, y), offset(1024, y))
            output[span] = raw[span]
    return bytes(output)


def art_manifest():
    """Return the offline sources to omit and the exact compact texture inputs."""
    compact = {}
    editions = ("Full", "Half", "Right", "Refill", "Kit", "Thumb", "Wide", "Banner", "Panorama")

    def replace(name, inputs):
        compact[MEDIA / "Compact" / (name + ".blp")] = [MEDIA / item for item in inputs]
        omitted.update(inputs)

    omitted = {"ChocolateSamplerLid.blp", "CurrentSpellBorder.tga", "KeyRim.tga",
               "Keycap.tga", "KeycapDown.tga", "Panel.tga", "SamplerTearLeft.blp",
               "SamplerTearRight.blp", "SamplerTearLeftRight.blp"}
    for shape in KEYBOARDS:
        omitted.update((f"TypingKeys{shape}.tga", f"TypingKeys{shape}Down.tga"))
    for path in MEDIA.iterdir():
        # The original 16-key renders remain offline. Both 20-key hands use
        # the same mold, but the independent Right cover stays in every atlas.
        if path.name.endswith(("TabletRight.blp", "PeelStockRight.tga", "TypingKeysRight.tga",
                              "TypingKeysRightDown.tga", "TypingKeysRightEnds.tga")) or path.stem.startswith(("PeelFoilRight", "PeelRestRight")):
            omitted.add(path.name)
        if re.fullmatch(r"PeelFoil(Ansi|Left)([JW]O|O[JWO])\.blp|ActionFace[A-Za-z]+Border\.tga", path.name):
            omitted.add(path.name)

    catalog = subprocess.check_output(["lua5.1", "-e", """
        local h = {}
        assert(loadfile("UI/Themes/Palettes.lua"))("", h)
        for _, p in ipairs(h.ui.themeOrder) do
            print(p.artwork, p.bare, h.ui.bareMold(p, "Sampler"), h.ui.bareMold(p, "SamplerDown"),
                  h.ui.bareMold(p, "TypingKeysFullDown"), h.ui.bareMold(p, "TypingKeysLeftDown"))
        end
    """], cwd=ROOT, text=True)
    molds = ["Sampler.blp", "SamplerDown.blp", *(f"TypingKeys{k}Down.tga" for k in KEYBOARDS)]
    for row in catalog.splitlines():
        flavor, bare, *resolved = row.split()
        for sheet in (HEADER, FULL):
            if not (MEDIA / (flavor + sheet)).is_file():
                raise FileNotFoundError(flavor + sheet)
        omitted.add(flavor + "SamplerV2ProEnds.blp")
        omitted.update(f"{flavor}TypingKeys{k}.tga" for k in KEYBOARDS)
        omitted.update(f"{flavor}TypingKeys{k}Ends.tga" for k in HEM_ROWS)
        for suffix, prefix in zip(molds, resolved, strict=True):
            if prefix != bare:
                original, shared = MEDIA / (bare + suffix), MEDIA / (prefix + suffix)
                if original.read_bytes() != shared.read_bytes():
                    raise ValueError(f"Shared art differs: {original} and {shared}. Update ui.bareMold.")
                omitted.add(original.name)
        replace(flavor + "Cover", [flavor + "Cover" + k + ".blp" for k in editions])
        for sheet in (HEADER, FULL):
            replace(flavor + Path(sheet).stem, [flavor + sheet])
        for shape, pressed in zip(KEYBOARDS, resolved[2:], strict=True):
            base = "TypingKeys" + shape
            for stem in {bare + base, flavor + base + "Down", pressed + base + "Down"}:
                replace(stem, [stem + ".tga"])
    return omitted, compact


if __name__ == "__main__":
    for path in sorted(MEDIA.glob("*" + HEADER)):
        header = read_sheet(path)
        packed = pack_header(path, header)
        if header != packed:
            path.write_bytes(packed)
            print(f"Updated {path.name}")
