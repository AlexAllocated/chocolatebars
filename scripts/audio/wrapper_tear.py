"""Encode the dry paper pull heard when the wrapper begins to peel.

The mono master is decoded from colorsCrimsonTears' CC0 recording "Paper tear"
(Freesound #566199). Keep the continuous rip and its natural release. The
fixed gain leaves headroom for WoW combat and UI sounds.
"""
from pathlib import Path
from levels import encode_levels

ROOT = Path(__file__).resolve().parents[2]
MASTER = ROOT / "scripts" / "audio" / "paper-tear.wav"


if __name__ == "__main__":
    encode_levels(MASTER, "WrapperTear-Paper01", (
        "atrim=start=0.335:end=1.049", "asetpts=PTS-STARTPTS",
        "afade=t=in:d=0.012", "afade=t=out:st=0.677:d=0.037", "volume=-9dB",
    ), percents=sorted([*range(5, 101, 5), 2.5, 7.5, 12.5, 17.5, 22.5]))
