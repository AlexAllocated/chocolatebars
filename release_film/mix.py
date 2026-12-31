"""The Downrank spot. Original local-cable score, effects and dialogue mix.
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
DURATION = 39
GHOST_CUT = 32.98
GARY_PITCH = 1.105  # Just under two semitones, with the original delivery intact.
N = RATE*DURATION
rng = np.random.default_rng(121)
voice,fx = [np.zeros((N,2)) for _ in range(2)]
events = []
def note(t,c,k,d,v):
    for key in k if isinstance(k,(tuple,list)) else [k]:
        events.extend([(round(t*RATE),1,c,key,v),(round((t+d)*RATE),0,c,key,0)])

def band():
    # A plaintive piano under the testimonial, then the legal office fanfare.
    for start,bass,tops in [(0,38,[57,62,65,69]),(1.80,34,[58,62,65,69]),(3.12,33,[57,61,64,67]),(4.77,38,[53,57,62,65])]:
        note(start,1,bass,1.58,85)
        note(start,2,bass+12,1.2,53)
        note(start,0,tops,.95,65)
        note(start,3,tops,1.48,45)
    for t,k in [(0,77),(.74,76),(1.85,74),(2.73,72),(3.18,73),(4.75,74),(5.8,69),(6.9,65),(8.22,62)]:
        note(t,0,k,1,73)
    note(8.52,3,[50,57,65,69],1.8,46)
    note(9.57,0,[49,57,64],1.21,62)
    note(10.71,4,81,.56,60)
    note(11.42,9,48,.08,82)
    note(11.54,9,45,.1,93)
    note(11.65,9,41,.1,102)
    # The law office fanfare jumps into a major key and a bouncy 120 BPM demonstration.
    def groove(t,root,chord,i):
        note(t,9,49 if not i else 46,.24,80 if not i else 49)
        for j in range(8):
            note(t+j*.25,9,42,.081,71 if j%2==0 else 45)
        for k in [0,1,.76 if i%2 else 1.75]: note(t+k,9,36,.15,106)
        for k in [.5,1.5]:
            note(t+k,9,38,.11,107)
            note(t+k+.007,9,39,.11,70)
        for dt,v,d in [(0,0,.31),(.38,12,.09),(.74,7,.18),(1,0,.28),(1.37,12,.1),(1.75,7,.17)]:
            note(t+dt,5,root+v,d,102)
        note(t,3,chord,1.74,46)
        for dt in [0,.75,1.37,1.75]:
            note(t+dt,6,chord,.14,76)
            note(t+dt+.014,7,[x+12 for x in chord[1:]],.12,68)
    changes=[(36,(55,60,64,67)),(40,(55,59,62,67)),(41,(57,60,64,69)),
             (43,(55,59,62,65)),(41,(57,60,65,69)),(43,(55,59,62,65))]
    for i,(b,c) in enumerate(changes):
        groove(11.78+2*i,b,c,i)
    for t,k,d in [(11.78,67,.3),(12.14,72,.25),(12.52,76,.4),(13.52,74,.13),(13.77,71,.3),
                  (15.75,69,.2),(16.12,72,.19),(16.51,77,.4),(17.54,74,.16),(17.76,71,.22),
                  (19.78,67,.14),(20.05,72,.19),(20.3,76,.4),(22.54,74,.19),(22.81,79,.5)]:
        note(t,8,[k-12,k],d,75)
    note(23.51,9,49,.3,90)
    note(23.53,3,(60,64,67,72),1.12,94)
    for j,k in enumerate([60,64,67,72,76,79,84,88,91,96]):note(23.48+j*.055,4,k,.5,70)
    # The product shot modulates up a whole step.
    for i,(b,c) in enumerate([(38,(57,62,66,69)),(33,(57,61,64,67))]):
        groove(24.8+2*i,b,c,i)
    for dt,k,d in [(0,69,.2),(.24,73,.19),(.49,74,.55),(1.87,76,.22),(2.2,73,.22),
                   (2.5,69,.29),(3.2,73,.25),(3.5,76,.27),(3.77,78,.23),(4,74,1.25)]:
        note(24.8+dt,8,[k,k-12],d,89)
    note(28.81,9,49,.25,102)
    for ch in [3,6,8]:note(28.81,ch,[50,57,62,66,69],3.95,79)
    note(28.81,5,38,1.31,102)
    for j,k in enumerate([81,78,76,74,69,66,62]):note(28.82+j*.09,4,k,.3,71)
    for j,k in enumerate([66,69,74,78,81,86,90,93]):note(31.84+j*.12,4,k,.25,64)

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
        for ch,pg in enumerate([0,48,42,89,10,33,4,28,61,0]):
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
    if name in ["burt","sell","hook"]:
        add(voice,t+.046,filtered(x,3800),.083,-.35)
        add(voice,t+.082,filtered(x,3500),.044,.4)
    print(name,round(t,2),round(t+len(x)/RATE,2))

def dialogue():
    take("hook",.09,.04,5.28,1.14)
    take("complaint",4.81,.13,6.19,1.30,GARY_PITCH)
    take("complaint",9.59,6.59,9.42,1.34,GARY_PITCH)
    take("burt",11.93,.12,5.49,1.15)
    take("oneCast",16.83,.03,6.40,.98)
    take("thanks",23.58,.025,1.12,1.27,GARY_PITCH)
    take("sell",24.82,0,4.69,1.11)
    take("terms",29.15,.04,2.57,1.50)
    take("terms",30.83,2.84,5.96,1.52)
    # Keep a half beat after the question, then a short pause before the aside.
    take("rez",33.46,.15,2.51,1.16,GARY_PITCH)
    take("rez",35.75,3.53,4.95,1.10,GARY_PITCH)
    take("rez",37.16,5.27,7.26,1.18,GARY_PITCH)

def times(length):
    return np.arange(round(length*RATE))/RATE
def hammer(t,g=1):
    u=times(.45)
    hit=sum(np.sin(2*np.pi*f*u)*np.exp(-k*u) for f,k in [(117,19),(349,30),(522,45),(830,52),(1550,90)])
    hit+=filtered(rng.normal(size=len(u)),6600)*np.exp(-60*u)
    for shift,amp in [(0,.2),(.076,.052),(.149,.021)]:add(fx,t+shift,hit,g*amp)
def swish(t,g=.11):
    u=times(.34)
    x=filtered(rng.normal(size=len(u)),4100)
    add(fx,t,x*(np.sin(np.pi*(u/.34))**3)*g)
def chime(t,base,g):
    u=times(.65)
    add(fx,t,(np.sin(2*np.pi*base*u)+.6*np.sin(2*np.pi*base*1.503*u)+.29*np.sin(2*np.pi*base*2.6*u))*np.exp(-9*u),g)
def effects():
    for t in [1.37,4.43,11.5,16.48,24.51,27.95]:
        swish(t)
    for t,g in [(1.76,1),(11.78,.95),(15.32,.5),(28.77,.85)]:
        hammer(t,g)
    # Failed rank four cast, two mouse clicks, then the rank one buff.
    for t,f in [(1.77,184),(1.91,138)]:
        chime(t,f,.068)
    chime(15.59,1550,.084)
    chime(16.8,923,.116)
    for t in [17.51,19.46]: hammer(t,.4)
    for t,f in [(19.55,783),(19.68,1046),(19.81,1318),(22.17,1568)]: chime(t,f,.07)
    add(fx,0,filtered(rng.normal(size=N),6100),.0019)

def finish():
    band()
    music=render()
    dialogue()
    effects()
    # Hold the original 36-second master reference as the silent tag changes length.
    music=.075*music/np.sqrt(np.mean(music[:36*RATE]**2))
    side=ndimage.maximum_filter1d(abs(voice[:,0]),int(RATE*.2))
    duck=ndimage.uniform_filter1d(np.clip(side*4,0,1),int(RATE*.12))
    bed=fx+music*(1-.49*duck[:,None])
    # Leave Gary's last line completely dry, including a breath of silence on the cut.
    cut=round(GHOST_CUT*RATE)
    bed[cut-256:cut]*=np.linspace(1,0,256)[:,None]
    bed[cut:]=0
    mix=voice+bed
    mix=filtered(filtered(mix,46,"highpass"),14800)
    mix=np.tanh(mix*1.24)*.898
    mix[-8000:]*=np.linspace(1,0,8000)[:,None]
    if not np.isfinite(mix).all():
        raise ValueError("Non-finite samples in master")
    sf.write(STUDIO/"mix.wav",mix,RATE)
    subprocess.run(["ffmpeg","-nostdin","-loglevel","error","-y","-i",str(STUDIO/"mix.wav"),
                    "-c:a","libvorbis","-q:a","4",str(Path(__file__).with_name("Broadcast.ogg"))],check=True)
if __name__=="__main__":
    finish()
