"""Check that shipped client locales can render every translated message and format."""
import json
from pathlib import Path
import re
from collections import Counter

root = Path(__file__).resolve().parents[1]
locales = {"deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"}
toc = (root / "chocolatebars.toc").read_text().splitlines()
assert {Path(name).stem for name in toc if name.startswith("Locales/")} == locales
literal = r'"(?:\\.|[^"\\])*"'
used = set()
for file in (root/name for name in toc if name.endswith(".lua") and not name.startswith(("Libs/","Locales/"))):
    for quoted in re.findall(r"\b(?:L|H\.F)\((" + literal + r")", file.read_text()):
        used.add(json.loads(quoted))

catalog_keys = None
for locale in sorted(locales):
    path = f"Locales/{locale}.lua"
    assert toc.index("Localization.lua") < toc.index(path) < toc.index("Features/Devices/Layouts.lua")
    entries = re.findall(r"^    \[(" + literal + r")\]=(" + literal + r"),$", (root / path).read_text(), re.M)
    strings = {json.loads(key): json.loads(value) for key, value in entries}
    assert len(strings) == len(entries), (locale, "duplicate")
    assert used <= strings.keys(), (locale, used - strings.keys())
    if catalog_keys is None:
        catalog_keys = set(strings)
    assert strings.keys() == catalog_keys, (locale, "catalog drift")
    for key, value in strings.items():
        assert value.strip(), (locale, key, "empty")
        assert Counter(re.findall(r"\{\d+\}", key)) == Counter(re.findall(r"\{\d+\}", value)), (locale, key, "insertion")
        assert re.findall(r"%[0-9.]*[dfs%]", key) == re.findall(r"%[0-9.]*[dfs%]", value), (locale, key, "printf")
        assert re.findall(r"/chocolatebars(?: (?:arrange|notes|diag))?", key) == re.findall(r"/chocolatebars(?: (?:arrange|notes|diag))?", value), (locale, key, "command")
        assert not re.search(r"7891\d", value), (locale, key, "damaged placeholder")
print(f"Verified {len(catalog_keys)} UI messages in {len(locales)} translated catalogs.")
