"""Encode the recorded chocolate fracture and its sample-reversed join cue.

The checked-in mono master is the final snap (20.964–21.100 s) from
Finnssound's CC0 Freesound recording #660866, decoded from the HQ preview.
Only the quiet cut edges were faded. The shipped README credits the recording.
"""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "scripts" / "audio" / "chocolate-break.wav"


if __name__ == "__main__":
    # Give a new recording its own filenames so a running client can load it.
    for name, filters in (("BarBreak-Foley01", []), ("BarJoin-Foley01", ["-af", "areverse"])):
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(MASTER),
            *filters, "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis",
            "-q:a", "7", str(ROOT / "Media" / (name + ".ogg")),
        ], check=True)
