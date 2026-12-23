"""Encode the chocolate fracture, its higher-pitched join and the final bite.

The checked-in mono master is the final snap (20.964–21.100 s) from
Finnssound's CC0 Freesound recording #660866, decoded from the HQ preview.
Only the quiet cut edges were faded. The shipped README credits the recording.
The mono bite master is the selected edit of qubodup's CC0 Crunch
(Freesound #816237). Keep the high, crisp original for the graham cracker.
"""
from pathlib import Path
from audio.levels import encode_levels
import wave

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "scripts" / "audio" / "chocolate-break.wav"


if __name__ == "__main__":
    # Give a new recording its own filenames so a running client can load it.
    with wave.open(str(MASTER), "rb") as source:
        sample_rate = source.getframerate()
    join_rate = round(sample_rate * 2 ** (2 / 12))  # Two semitones above the break.
    encode_levels(MASTER, "BarBreak-Foley01")
    encode_levels(MASTER, "BarJoin-Foley02", (f"asetrate={join_rate}", f"aresample={sample_rate}"))
    crunch = MASTER.with_name("chocolate-crunch.wav")
    encode_levels(crunch, "BarCrunch04", ("bass=g=18:f=450", "aresample=32000"), quality=4)
    encode_levels(crunch, "BarCrunchSmores", ("aresample=32000",), quality=4)
