"""Studio takes for the 1990s local cable spot. No network calls at build/deploy time.
Re-record individual performances deliberately with studio.py <take> in the private audio workspace.
"""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import os
import sys
import urllib.error
import urllib.request

STUDIO = Path(__file__).resolve().parents[1] / ".local/film-review/rank-law"
VOICES = dict(host="pNInz6obpgDQGcFmaJgB", gary="N2lVS1w4EtoT3dr4eOWO",
              burt="cjVigY5qzO86Huf0OWal", legal="onwK4e9ZLuTAKqWW03F9")
ROOT = Path(__file__).resolve().parents[1]
# Each performance is drawn from the reviewed dialogue. Only delivery tags and
# pronunciation hints live here. Changing a line also changes its local take ID.
CUES = [
    ("hook", "Announcer", "host", "[grave, dramatic]"),
    ("complaint", "Gary", "gary", "[raspy high nasal cartoon gnome voice, very theatrical] [indignant, complaining rapidly]"),
    ("burt", "Burt", "burt", "[confident, upbeat TV announcer]"),
    ("oneCast", "Burt", "burt", "[energetic, clear, brisk infomercial host]"),
    ("thanks", "Gary", "gary", "[raspy high nasal cartoon gnome voice, delighted]"),
    ("sell", "Announcer", "host", "[enthusiastic TV announcer]"),
    ("terms", "Disclaimer", "legal", "[rapid fire legal disclaimer, very fast]"),
    ("rez", "Gary", "gary", "[raspy high nasal cartoon gnome voice, very theatrical] [awkwardly, apologetic]"),
]

def lines():
    subprocess.run([sys.executable,str(ROOT/"scripts/release_film.py"),"check-script","1.21.0"],check=True)
    text = (ROOT/"release_film/script.md").read_text(encoding="utf-8")
    dialogue = re.findall(r"^\*\*(.+?)\*\* (.+)$",text,re.M)
    result = {}
    for (name,speaker,actor,direction),(who,line) in zip(CUES,dialogue,strict=True):
        if who != speaker:
            raise ValueError(f"Wrong speaker for {name}")
        line = (line.replace("ChocolateBars","Chocolate Bars")
                    .replace("He said it was too hard!", "[mocking, voice cracks with outrage] He said it was TOO HARD!")
                    .replace("significantly smaller", "significantly [emphasizes] SMALLER")
                    .replace("Full rank please.", "[pause] [in the same high-pitched squeaky voice, politely insisting] Full rank please.")
                    .replace("You have plenty of mana.", "[squeaky, smugly] You have plenty of mana.")
                    .replace("we go LOWER!", "[shouts triumphantly] we go LOWER!"))
        result[name] = (actor,direction+" "+line)
    return result

LINES = lines()

def take_path(name):
    actor,text=LINES[name]
    tag=hashlib.sha256((VOICES[actor]+text).encode()).hexdigest()[:12]
    return STUDIO/f"{name}-{tag}.mp3"

def record(name):
    actor, text = LINES[name]
    path = take_path(name)
    if path.exists():
        return
    session = Path.home() / ".local/state/chocolatebars-commercial/.env"
    assert session.is_file() and not session.is_symlink() and session.stat().st_mode & 0o077 == 0 and session.stat().st_uid == os.getuid()
    key = session.read_text().strip().split("=",1)[1]
    url = "https://api.elevenlabs.io/v1/text-to-speech/" + VOICES[actor] + "?output_format=mp3_44100_128"
    payload = dict(text=text, model_id="eleven_v3", voice_settings={"stability":.5}, seed=1994)
    request = urllib.request.Request(url, data=json.dumps(payload).encode(),
        headers={"xi-api-key":key,"Content-Type":"application/json","Accept":"audio/mpeg"})
    try:
        with urllib.request.urlopen(request,timeout=75) as reply:
            data = reply.read()
            if len(data) < 1500 or not reply.headers["Content-Type"].startswith("audio/"):
                raise ValueError("No recorded take")
            path.write_bytes(data)
            print(name, round(len(data)/16000,2),"s",flush=True)
    except urllib.error.HTTPError as e:
        raise SystemExit(f"Speech request failed for {name} ({e.code})") from None

if __name__ == "__main__":
    STUDIO.mkdir(exist_ok=True, parents=True)
    for name in sys.argv[1:]:
        record(name)
