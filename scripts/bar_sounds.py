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
    samples = [0.0] * int(.185*RATE)
    main_break=.032
    # A quiet stress click, a short woody fracture, and the small pieces settling.
    for start, strength, decay in ((.006,.08,.0024),(.020,.20,.0038),(main_break,1,.006),
                                   (.036,.65,.0045),(.043,.42,.0038),(.058,.25,.004),
                                   (.073,.11,.003),(.106,.06,.0035)):
        offset=round(RATE*start)
        low=previous=0
        resonances=[(rng.uniform(lo,hi),rng.uniform(0,2*pi),gain) for lo,hi,gain in
                    ((280,510,.40),(730,1150,.24),(1500,2700,.13))]
        for i in range(min(len(samples)-offset,round(RATE*decay*12))):
            t=i/RATE
            noise=rng.uniform(-1,1)
            low+=.43*(noise-low)
            attack=min(1,t/.00035)
            crack=(low+.22*(noise-previous))*exp(-t/decay)
            body=sum(gain*sin(2*pi*freq*t+phase) for freq,phase,gain in resonances)*exp(-t/(decay*1.4))
            samples[offset+i]+=strength*attack*(crack+body)
            previous=noise
    # The whole bar resonates once at the fracture. Let the bass die away
    # under the smaller, sharper pieces that follow.
    offset=round(RATE*main_break)
    for i in range(len(samples)-offset):
        t=i/RATE
        attack=1-exp(-t/.0018)
        bass=.46*sin(2*pi*124*t)*exp(-t/.017)
        overtone=.24*sin(2*pi*206*t)*exp(-t/.011)
        samples[offset+i]+=attack*(bass+overtone)
    gain=.72*32767/max(map(abs,samples))
    return array("h",(round(x*gain) for x in samples))

def write(name,pcm):
    if sys.byteorder!="little": pcm.byteswap()
    subprocess.run(["ffmpeg","-v","error","-y","-f","s16le","-ar",str(RATE),"-ac","1",
                    "-i","pipe:0","-fflags","+bitexact","-c:a","libvorbis","-q:a","7",str(MEDIA/(name+".ogg"))],
                   input=pcm.tobytes(),check=True)

if __name__=="__main__":
    sound=fracture()
    write("BarJoin",sound[::-1])
    write("BarBreak",sound)
