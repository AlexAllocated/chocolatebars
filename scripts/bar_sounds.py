"""Encode the recorded chocolate fracture and its higher-pitched join cue.

The checked-in mono master is the final snap (20.964–21.100 s) from
Finnssound's CC0 Freesound recording #660866, decoded from the HQ preview.
Only the quiet cut edges were faded. The shipped README credits the recording.
"""
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "scripts" / "audio" / "chocolate-break.wav"


if __name__ == "__main__":
    # Give a new recording its own filenames so a running client can load it.
    with wave.open(str(MASTER), "rb") as source:
        sample_rate = source.getframerate()
    join_rate = round(sample_rate * 2 ** (2 / 12))  # Two semitones above the break.
    pitch_up = ["-af", f"asetrate={join_rate},aresample={sample_rate}"]
    for name, filters in (("BarBreak-Foley01", []), ("BarJoin-Foley02", pitch_up)):
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(MASTER),
            *filters, "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis",
            "-q:a", "7", str(ROOT / "Media" / (name + ".ogg")),
        ], check=True)
