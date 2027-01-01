"""Just a Couple Friends. Original local-cable score, effects and dialogue mix.
Offline studio source. The reviewed stereo master is the only build input.
Uses the commercial studio's FluidSynth, TimGM6mb, NumPy, SciPy, SoundFile and FFmpeg.
"""
from pathlib import Path
from ctypes.util import find_library
import ctypes as C
import math
import subprocess
import numpy as np
import soundfile as sf
from scipy import signal, ndimage
from studio import STUDIO, take_path

RATE = 44100
DURATION = 52
GARY_PITCH = 1.105  # Just under two semitones, with the original delivery intact.
N = RATE*DURATION
rng = np.random.default_rng(121)
voice,fx = [np.zeros((N,2)) for _ in range(2)]
events = []
def note(t,c,k,d,v):
    for key in k if isinstance(k,(tuple,list)) else [k]:
        events.extend([(round(t*RATE),1,c,key,v),(round((t+d)*RATE),0,c,key,0)])

def band():
    """Original jingle for the spot. Pizzicato, clarinet and a tiny rhythm section."""
    # Leave a hole for the error sound and the deadpan response to the queue.
    for t,p in [(.10,79),(.35,83),(.86,86),(1.21,90)]:
        note(t,4,p,.16,78)
    note(.1,3,(55,62,71),1.47,67)
    note(1.2,2,43,.35,88)
    note(2.35,0,48,.18,62)
    for i,p in enumerate([67,69,70,71,74,78]):
        note(3.56+.22*i,1,p,.13,73+i*3)
    # Two-second phrases. Accent the offbeats and trade parts, leaving
    # the middle of the mix open for narration.
    chords=[(31,[59,62,64,67]),(35,[57,62,66,69]),(36,[55,59,64,67]),(38,[57,60,64,66]),
            (40,[55,59,62,67]),(33,[55,60,64,69]),(38,[57,60,62,66]),(31,[59,62,67,71])]
    def groove(t,index,bright):
        bass,ch=chords[index%8]
        for dt,p,vel in [(0,0,96),(.385,12,71),(.98,7,89),(1.55,12,82),(1.78,7,68)]:
            note(t+dt,5,bass+p,.18,vel)
        for dt in [.22,.72,1.35,1.72]:
            note(t+dt,1,ch,.12,68 if bright else 63)
        for dt in [0,.87,1.47]:
            note(t+dt,6,ch[:-1],.22,61)
        for n in range(8):
            note(t+.25*n,9,42 if n!=7 else 46,.078,48 if n%2 else 64)
        for dt in [0,.95,1.35]:note(t+dt,9,36,.14,84)
        for dt in [.5,1.5]:
            note(t+dt,9,37,.13,91)
            if bright:note(t+dt+.014,9,39,.05,62)
        if index%2==0:note(t,3,ch,1.3,43)
        fills=[[71,74,76],[69,66,64],[67,71,76],[74,72,69],[67,71,67],[72,71,67],[66,69,78],[71,67,62]]
        for n,p in enumerate(fills[index%8]):
            note(t+1.23+n*.22,4 if bright else 0,p,.14,64 if n!=2 else 81)
    for i in range(7):groove(4.04+2*i,i,False)
    # Each new arrival gets one less instrument.
    for i,p in enumerate([60,64,67,71,74,79]):
        t=19.14+i*.443
        note(t,1,p,.13,91)
        if i<4:note(t,2,p-24,.16,86)
        if i<2:note(t,9,37,.12,75)
    note(21.8,8,43,.25,108)
    for i in range(11):groove(24.04+2*i,i+2,True)
    # Stop on Gary, then resolve the jingle into the brand sting.
    for i,p in enumerate([62,67,71,74]):
        note(48.64+i*.134,1,p,.16,97)
    for t,c,r in [(49.18,[55,59,62,67],31),(50.13,[55,60,64,69],36),(51.03,[55,59,62,67,74],31)]:
        note(t,0,c,.46,93)
        note(t,3,c,.63,58)
        note(t,5,r,.39,94)
        note(t,4,c[-1]+12,.26,72)
        note(t,9,36,.1,94)
    note(51.03,9,49,.24,74)
def render():
    lib=C.CDLL(find_library("fluidsynth"))
    P,I=C.c_void_p,C.c_int
    def bind(name,r,*types):
        f=getattr(lib,name)
        f.restype=r
        f.argtypes=list(types)
        return f
    settings=bind("new_fluid_settings",P)()
    bind("fluid_settings_setnum",I,P,C.c_char_p,C.c_double)(settings,b"synth.sample-rate",RATE)
    s=bind("new_fluid_synth",P,P)(settings)
    try:
        font=bind("fluid_synth_sfload",I,P,C.c_char_p,I)(s,b"/usr/share/sounds/sf2/TimGM6mb.sf2",1)
        assert font>=0
        for ch,pg in enumerate([0,45,42,48,11,32,4,28,70,0]):
            assert bind("fluid_synth_program_select",I,P,I,I,I,I)(s,ch,font,128 if ch==9 else 0,pg)==0
            for p,v in [(7,108),(10,[58,60,75,64,72,64,47,82,66,64][ch]),(91,24),(93,6)]:
                bind("fluid_synth_cc",I,P,I,I,I)(s,ch,p,v)
        play=bind("fluid_synth_noteon",I,P,I,I,I)
        stop=bind("fluid_synth_noteoff",I,P,I,I)
        fill=bind("fluid_synth_write_float",I,P,I,P,I,I,P,I,I)
        out=np.zeros((N,2),np.float32)
        prev=0
        for idx,on,c,k,v in sorted(events)+[(N,0,-1,0,0)]:
            if idx>prev:
                buf=out.ctypes.data+8*prev
                assert fill(s,idx-prev,buf,0,2,buf,1,2)==0
                prev=idx
            if c>=0:
                if on:play(s,c,k,v)
                else:stop(s,c,k)
        return out
    finally:
        bind("delete_fluid_synth",None,P)(s)
        bind("delete_fluid_settings",None,P)(settings)

def add(track,t,x,g=1,pan=0):
    i=round(t*RATE)
    track[i:i+len(x)]+=np.asarray(x).reshape(-1,1)*g*np.array([1-pan,1+pan])

def filtered(x,hz,typ="lowpass"):
    return signal.sosfilt(signal.butter(2,hz,btype=typ,fs=RATE,output="sos"),x,axis=0)

def take(name,t,a,b,tempo,pitch=1):
    # Speed up Gary's tape for a smaller, brighter character. Correct tempo
    # separately so all three appearances land on the original picture cues.
    filters=f"atrim=start={a}:end={b},asetpts=PTS-STARTPTS"
    if pitch != 1:
        filters+=f",asetrate={round(RATE*pitch)},aresample={RATE},equalizer=f=1400:t=q:w=1:g=1"
    filters+=f",atempo={tempo/pitch}"
    data=subprocess.check_output(["ffmpeg","-nostdin","-v","error","-i",str(take_path(name)),
          "-af",filters,"-ar",str(RATE),"-ac","1","-f","f32le","-"])
    x=np.frombuffer(data,np.float32)
    x=filtered(x,90,"highpass")
    x+=.19*filtered(x,2100,"highpass")
    # Moving sums over silence can drift just below zero by roundoff.
    power=ndimage.uniform_filter1d(x*x,int(.05*RATE))
    rms=np.sqrt(np.maximum(power,0))
    x=np.tanh(.28*x/(.045+rms**.7))
    x[:180]*=np.linspace(0,1,180)
    x[-350:]*=np.linspace(1,0,350)
    if not np.isfinite(x).all() or not np.any(x):
        raise ValueError(f"Invalid or silent take: {name}")
    x=x*.142/np.sqrt(np.mean(x*x))
    add(voice,t,x)
    if name == "logo":
        add(voice,t+.046,filtered(x,3800),.083,-.35)
        add(voice,t+.082,filtered(x,3500),.044,.4)
    print(name,round(t,2),round(t+len(x)/RATE,2))

def dialogue():
    take("garyAll",.08,.34,1.34,1.01,GARY_PITCH)
    take("intro",1.16,.13,4,1.042)
    take("suggest",5,.1,8.39,1.058)
    take("once",12.98,0,5.10,1.056)
    take("garyAll",18.06,2.14,4.21,1,GARY_PITCH)
    take("pin",22.16,0,1.9,1)
    take("pin",24.04,3.54,9.51,1.12)
    take("keys",29.52,.11,1.56,1)
    take("keys",31.16,2.86,4,1.08)
    take("wheel",32.36,0,1.15,1.02)
    take("wheel",33.39,1.55,4.94,1.1)
    take("wheel",36.43,5.33,7.71,.99)
    take("wheel",38.89,8.28,10.29,1.04)
    take("clear",40.95,0,2.35,1.06)
    take("clear",43.21,2.54,5,1)
    take("garyAll",46.14,5.03,6.56,1.02,GARY_PITCH)
    take("logo",48.53,0,3.50,1.045)
def times(length):
    return np.arange(round(length*RATE))/RATE
def swish(t,g=.11):
    u=times(.34)
    x=filtered(rng.normal(size=len(u)),4100)
    add(fx,t,x*(np.sin(np.pi*(u/.34))**3)*g)
def chime(t,base,g):
    u=times(.65)
    add(fx,t,(np.sin(2*np.pi*base*u)+.6*np.sin(2*np.pi*base*1.503*u)+.29*np.sin(2*np.pi*base*2.6*u))*np.exp(-9*u),g)
def effects():
    def click(t,s,low):
        u=times(.095)
        x=filtered(rng.normal(size=len(u)),5200)
        add(fx,t,(x+.95*np.sin(2*np.pi*u*low))*np.exp(-116*u),s,-.12)
        add(fx,t+.066,(x+.65*np.sin(2*np.pi*u*low*2))*np.exp(-160*u),s*.6,.22)
    for t in [.62,5.39,13.36,25.48,28.58,45.95,48.17]:click(t,.102,1340)
    for t in [2.47,30.32,31.60,37.12,38.75]:click(t,.155,620)
    for t in [36.65,38.04,41.56,42.19]:click(t,.082,1050)
    for t,f in [(2.49,244),(2.63,161),(28.6,688),(28.7,1033),(42.21,1240),(42.34,1653)]:chime(t,f,.062)
    for t in [13.36,30.32,31.60,37.12,38.75]:
        swish(t,.075)
        for i,f in enumerate([784,988,1175,1568]):
            chime(t+.06+.09*i,f,.058-i*.006)
    for t in [5.34,19.41,23.57,25.4,44.08,48.13,48.96]:
        swish(t,.053)

def finish():
    band()
    music=render()
    dialogue()
    effects()
    music=.062*music/np.sqrt(np.mean(music**2))
    side=ndimage.maximum_filter1d(abs(voice[:,0]),int(RATE*.2))
    duck=ndimage.uniform_filter1d(np.clip(side*4,0,1),int(RATE*.12))
    bed=fx+music*(1-.56*duck[:,None])
    mix=voice+bed
    mix=filtered(filtered(mix,46,"highpass"),14800)
    mix=np.tanh(mix*1.18)*.89
    mix[-8000:]*=np.linspace(1,0,8000)[:,None]
    if not np.isfinite(mix).all():
        raise ValueError("Non-finite samples in master")
    sf.write(STUDIO/"mix.wav",mix,RATE)
    subprocess.run(["ffmpeg","-nostdin","-loglevel","error","-y","-i",str(STUDIO/"mix.wav"),
                    "-c:a","libvorbis","-q:a","3",str(Path(__file__).with_name("Broadcast.ogg"))],check=True)
if __name__=="__main__":
    finish()
