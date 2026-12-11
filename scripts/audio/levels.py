"""Bake 5% gain steps for addon files played on WoW's SFX channel."""
from pathlib import Path
import subprocess

MEDIA = Path(__file__).resolve().parents[2] / "Media"


def encode_levels(master, name, filters=()):
    for percent in range(5, 101, 5):
        chain = list(filters)
        suffix = ""
        if percent < 100:
            chain.append(f"volume={percent / 100:.2f}")
            suffix = f"-V{percent:02d}"
        effect = ["-af", ",".join(chain)] if chain else []
        subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-y", "-i", str(master),
            *effect, "-map_metadata", "-1", "-fflags", "+bitexact",
            "-c:a", "libvorbis", "-q:a", "7", str(MEDIA / f"{name}{suffix}.ogg"),
        ], check=True)
