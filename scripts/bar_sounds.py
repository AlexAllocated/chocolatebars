"""Create a dry chocolate fracture and its exact time-reverse before Vorbis encoding."""
from array import array
from math import exp, pi, sin
from pathlib import Path
from random import Random
import subprocess
import sys

MEDIA = Path(__file__).resolve().parents[1] / "Media"
RATE = 48000

def fracture():
    rng = Random(417)
    samples = [0.0] * round(.205 * RATE)
    main_break = .024

    # Cluster the little fractures around the load-bearing break. Roll off their
    # upper harmonics so the pieces have texture without a train of bright clicks.
    for start, strength, decay in ((.008, .07, .0028), (.018, .13, .0035),
                                   (main_break, .90, .007), (.029, .55, .0054),
                                   (.038, .36, .0048), (.052, .18, .0040),
                                   (.067, .09, .0035)):
        offset = round(RATE * start)
        cutoff = rng.uniform(1400, 2050)
        smoothing = 1 - exp(-2 * pi * cutoff / RATE)
        low = grit = 0.0
        modes = [(rng.uniform(lo, hi), rng.uniform(0, 2*pi), gain) for lo, hi, gain in
                 ((255, 430, .32), (525, 790, .17), (900, 1350, .06))]
        for i in range(min(len(samples) - offset, round(RATE * decay * 12))):
            t = i / RATE
            noise = rng.uniform(-1, 1)
            low += smoothing * (noise - low)
            grit += smoothing * (low - grit)
            grain = (.52 * grit + .16 * low + .035 * noise) * exp(-t / decay)
            chip = sum(gain * sin(2*pi*freq*t + phase) for freq, phase, gain in modes)
            attack = min(1, t / .0006)
            samples[offset + i] += strength * attack * (grain + chip * exp(-t / (1.3 * decay)))

    # A thick bar gives once. The lowest mode carries the weight and the two
    # shorter overtones keep the fracture audible on speakers with little bass.
    offset = round(RATE * main_break)
    for i in range(len(samples) - offset):
        t = i / RATE
        attack = 1 - exp(-t / .0015)
        bass = 1.05 * sin(2*pi*83*t) * exp(-t / .027)
        low_mid = .50 * sin(2*pi*158*t) * exp(-t / .019)
        knock = .22 * sin(2*pi*289*t) * exp(-t / .012)
        release = min(1, (len(samples) - offset - 1 - i) / (.008 * RATE))
        samples[offset + i] += release * attack * (bass + low_mid + knock)
    gain = .72 * 32767 / max(map(abs, samples))
    return array("h", (round(x * gain) for x in samples))

def write(name,pcm):
    if sys.byteorder!="little": pcm.byteswap()
    subprocess.run(["ffmpeg","-v","error","-y","-f","s16le","-ar",str(RATE),"-ac","1",
                    "-i","pipe:0","-fflags","+bitexact","-c:a","libvorbis","-q:a","7",str(MEDIA/(name+".ogg"))],
                   input=pcm.tobytes(),check=True)

if __name__=="__main__":
    sound=fracture()
    # Use a new filename for each mix so an open client can request fresh audio.
    write("BarJoin-v3",sound[::-1])
    write("BarBreak-v3",sound)
