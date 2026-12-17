"""A small folding carton. Friction, a yielding flap and the last bit of air escaping."""
import math, random, tempfile, wave, struct
from pathlib import Path
from audio.levels import encode_levels

def master():
    rng=random.Random(48169)
    rate=44100
    buf=[]
    lp=[0.0]*8
    rates=[1-math.exp(-math.tau*f/rate) for f in (52,132,287,541,1070,2180,3960,7450)]
    drift=breath=0
    # Independent paper fibers. No tonal oscillator or ringing resonators.
    grains=[(rng.uniform(.055,.66),rng.uniform(.002,.017),rng.uniform(.06,.34)) for _ in range(40)]
    duration=.94
    for i in range(int(rate*duration)):
        t=i/rate
        def bump(center,width):
            return math.exp(-((t-center)/width)**2)
        x=rng.uniform(-1,1)
        for j,k in enumerate(rates):lp[j]+=k*(x-lp[j])
        drift+=.003*(rng.uniform(-1,1)-drift)
        breath+=.007*(rng.uniform(-1,1)-breath)
        air,body,warm,mid,paper,high,thread,tip=lp
        fiber=(paper-mid)*.24+(high-paper)*.117+(thread-high)*.059+(tip-thread)*.012
        contact=sum(a*bump(c,w) for c,w,a in grains if abs(t-c)<w*3)
        drag=(.65*bump(.127,.066)+.38*bump(.235,.083)+.92*bump(.386,.122)+.41*bump(.528,.073))
        hiss=drag*(1+4*drift)+contact*.62
        value=hiss*(fiber+(warm-body)*.62+(mid-warm)*.31)
        # Air moves through the walls and dies quickly as the corner clears.
        value+=(body-air)*1.51*(.43*bump(.125,.077)+bump(.377,.095)+.66*bump(.56,.052))
        value+=breath*.48*bump(.475,.147)
        for c,w,level in ((.042,.019,.43),(.519,.025,.81),(.58,.019,.29),(.718,.033,.36)):
            value+=level*bump(c,w)*(1.62*(warm-air)+.37*(mid-body)+.39*fiber)
        value*=min(1,t*70,(duration-t)*14)
        buf.append(math.tanh(value*3.4))
    gain=19300/max(map(abs,buf))
    return struct.pack('<%dh'%len(buf),*(round(gain*v) for v in buf))

if __name__=='__main__':
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/'unbox.wav'
        with wave.open(str(path),'wb') as f:
            f.setparams((1,2,44100,0,'NONE','NONE'))
            f.writeframes(master())
        encode_levels(path,'Unbox-Cardboard02',filters=["lowpass=f=1230", "bass=g=4:f=155", "volume=-3dB"],percents=[2.5*i for i in range(1,10)]+list(range(25,101,5)))

