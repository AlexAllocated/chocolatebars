"""Bake gain steps for addon files played on WoW's SFX channel."""
from pathlib import Path
import subprocess

MEDIA = Path(__file__).resolve().parents[2] / "Media"


def encode_levels(master, name, filters=(), percents=range(5, 101, 5), *, quality=7):
    for percent in percents:
        chain = list(filters)
        suffix = ""
        if percent < 100:
            chain.append(f"volume={percent / 100:g}")
            suffix = f"-V{int(percent):02d}" + ("p5" if percent % 1 else "")
        effect = ["-af", ",".join(chain)] if chain else []
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(master),
            *effect, "-map_metadata", "-1", "-fflags", "+bitexact",
            "-c:a", "libvorbis", "-q:a", str(quality), str(MEDIA / f"{name}{suffix}.ogg"),
        ], check=True)
