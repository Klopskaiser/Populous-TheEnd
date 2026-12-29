"""Game SFX mix for the trailer. Run ton_10_spur.gd first, then
python -B tools/trailer/ton_10.py build/studio/v18/gesamt.wav build/studio/v18
"""
from pathlib import Path
import json
import sys
from functools import lru_cache
import numpy as np
from scipy import signal, ndimage
import soundfile as sf
from ton_5_6 import kolonne
from ton_7 import brandung, bruch, rausch
from ton_8 import schilf, schritt

RATE = 48000
BATTLE = 152.625
BANK = Path(__file__).resolve().parents[2] / "assets/audio"
FILES = {p.stem:p for p in (BANK / 'sfx').rglob("*.ogg")}
FILES.update({p.stem:p for p in BANK.glob("*.ogg")})


def low(x, hz):
    return signal.sosfilt(signal.butter(2,hz,fs=RATE,output='sos'), x)


def foley(key):
    # Reuse the project's effects in isolation, without the older voice mixes.
    kind, _, variant = key.partition('/')
    rng = np.random.default_rng(954 + int(variant or 0))
    if kind == 'kolonne': return kolonne(6.725)
    if kind == 'brandung': return brandung(19.8)
    if kind == 'schilf': return schilf(np.arange(12*RATE)/RATE)
    if kind == 'bruch': return bruch(rng, 1.25)
    if kind == 'bohle': return schritt(rng, 0)
    if kind == 'laufen':
        # Two offset gaits. Each runner has his own position and fall time.
        x = np.zeros(4*RATE)
        for i in range(12):
            step = schritt(rng, 2)
            j = round((i*.32+rng.uniform(0,.018))*RATE)
            x[j:j+len(step)] += step * rng.uniform(.72,1.)
        return x
    if kind == 'regen':
        # Independent left/right canopies based on the rain in ton_9.
        n = 25*RATE
        x = rausch(rng,n,1900,9600) + .36*rausch(rng,n,490,1700)
        for _ in range(225):
            j = rng.integers(RATE//4,24*RATE)
            t = np.arange(3936)/RATE
            drop = rausch(rng,len(t),900,6000)*np.exp(-t*85)*np.minimum(t*1400,1)
            x[j:j+len(t)] += drop*rng.uniform(.4,3.8)
        return x*np.interp(np.arange(n)/RATE,[0,3,5,9,17,24],[.24,.6,.77,1,.85,.96])
    raise KeyError(key)


@lru_cache(maxsize=80)
def sample(key, speed, offset, length, cutoff):
    if key.startswith('projekt/'):
        x, rate = foley(key.split('/',1)[1]), RATE
    else:
        x, rate = sf.read(FILES[key],always_2d=True)
        x = x.mean(axis=1)
    x = x[round(offset*rate):]
    if length: x = x[:round(length*rate)]
    x = signal.resample(x,round(len(x)*RATE/(rate*speed)))
    x = signal.sosfilt(signal.butter(2,31,'highpass',fs=RATE,output='sos'),x)
    if cutoff: x = low(x,cutoff)
    # Match the most energetic 100 ms of each recording, with a crest limit.
    window = min(len(x),RATE//10)
    power = ndimage.uniform_filter1d(x*x,window,mode='constant')
    return x/max(np.sqrt(power.max()),np.max(abs(x))/4.5,1e-6)


def loop(keys,duration,speed):
    # Alternate the game's own variants. Crossfades belong to a single emitter.
    n=round(duration*RATE)
    result=np.zeros(n)
    index=0
    i=0
    while index<n:
        part=sample(keys[i%len(keys)],speed*(1,.954,1.036,.972)[i%4],0,None,None)
        size=min(n-index,len(part))
        overlap=min(round(.25*RATE),size)
        if i:
            a=np.linspace(0,np.pi/2,overlap)
            result[index:index+overlap]*=np.cos(a)
            result[index:index+overlap]+=part[:overlap]*np.sin(a)
        else:
            result[:overlap]=part[:overlap]
        result[index+overlap:index+size]=part[overlap:size]
        if index+size>=n: break
        index+=size-round(.25*RATE)
        i+=1
    return result


class Mix:
    def __init__(self,n,folder):
        self.fx=np.zeros((n,2),dtype=np.float32)
        self.track={k:np.asarray(v) for k,v in json.loads((folder/"positionen.json").read_text()).items()}
        self.events=[]

    def cue(self,start,key,source,db,radius=6,speed=1.,offset=0,length=None,cutoff=None,
            fade=(.004,.045),duration=None,spread=0.,height=0.):
        x=(loop(key,duration,speed) if duration else sample(key,speed,offset,length,cutoff)).copy()
        for ramp,side in zip(fade,(x,x[::-1])):
            count=min(round(ramp*RATE),len(x))
            side[:count]*=np.sin(np.linspace(0,np.pi/2,count))**2
        # The camera is the listener. Track it through turns instead of
        # assigning a fixed speaker to the side where an event first appears.
        t=np.arange(0,len(x)/RATE+.65,1/120)
        if isinstance(source,(int,float)):
            pan=np.full_like(t,float(source))
            distance=np.zeros_like(t)
            rear=np.zeros_like(t)
        else:
            q=self.track
            def path(name,at):
                return np.stack([np.interp(at,q["time"],c) for c in q[name].T],axis=-1)
            clock=start-BATTLE+t
            eye=path('eye',clock)
            delay=0.
            for _ in range(2):
                emitter=path(source,clock-delay) if isinstance(source,str) else np.array(source)
                vector=emitter+[0,height,0]-eye
                distance=np.maximum(.02,np.linalg.norm(vector,axis=1))
                delay=distance/343.
            unit=vector/distance[:,None]
            pan=np.clip(np.sum(unit*path("right",clock),axis=1)*1.23,-.94,.94)*(1.-spread)
            rear=np.clip(-np.sum(unit*path("forward",clock),axis=1),0,1)
        # Match distance with travel time, level and high-frequency roll-off.
        gain=10**(db/20.)/np.sqrt(1.+(distance/radius)**2)*(1.-.24*rear)
        high=np.exp(-distance/29.)*(1.-.71*rear)
        middle=np.exp(-distance/135.)*(1.-.24*rear)
        mid=low(x,3700)
        bass=low(x,920)
        layers=(bass,mid-bass,x-mid)
        begin=round(start*RATE)
        n=min(len(self.fx)-begin,len(x)+int(RATE*(distance.max()/343+.002)))
        local=np.arange(n)/RATE
        grid=np.arange(len(x))
        for channel,sign in enumerate((-1,1)):
            # Interaural delay and head shadow are strongest on the far ear.
            opposite=np.maximum(0,-sign*pan)
            at=(local-np.interp(local,t,distance/343.+.00062*opposite))*RATE
            amp=gain*np.sqrt(.5+.5*sign*pan)
            for track,scale in zip(layers,(amp,amp*middle,amp*high*(1-.44*opposite))):
                value=np.interp(at,grid,track,left=0,right=0)*np.interp(local,t,scale)
                self.fx[begin:begin+n,channel]+=value
        a=int(distance[0]/343.*120)
        b=min(len(t)-1,round(n/RATE*120))
        self.events.append((start+distance[0]/343.,start+n/RATE,str(key),str(source),pan[a],pan[b],distance[a],distance[b],db))

    def action(self,when,*args,**kw):
        start=np.interp(when,self.track['action'],self.track['time'])
        self.cue(BATTLE+start,*args,**kw)

    def scenes(self):
        hit=self.cue
        # A few isolated accents in the character introductions.
        hit(16.79,['water_splash_2','water_splash_1','water_splash_0'],.12,-32,
            duration=3.64,speed=.68,fade=(.81,.94))
        hit(28.46,'wood_chop_loop_1',.37,-37,speed=.96,cutoff=2100)
        hit(29.08,'wood_chop_loop_0',.62,-34,speed=.88,cutoff=2300)
        hit(29.77,'wood_chop_loop_2',.78,-37,cutoff=1700)
        hit(54.65,['spell_tornado_loop_1','spell_tornado_loop_2','spell_tornado_loop_0'],
            -.15,-36,speed=1.23,duration=8.88,fade=(1.68,1.52))
        hit(63.62,'flak_reload_done',.54,-36,speed=.83,cutoff=2150,fade=(.21,.43))
        hit(69.7,'siege_burning_1',-.44,-34,speed=.86,fade=(.5,.4))
        hit(73.1,'siege_burning_0',-.53,-32,speed=.94,fade=(.4,.51))
        hit(84.39,'fireram_burst',-.29,-21,speed=.87)
        hit(85.58,'unit_land_3',.28,-26)
        hit(85.9,'projekt/kolonne',.18,-24,fade=(.38,.42))
        hit(89.69,'flak_reload',.44,-33,speed=.85,cutoff=2300,fade=(.27,.45))
        hit(92.625,'projekt/brandung',-.12,-32,fade=(.33,.95))
        hit(92.67,'water_splash_2',-.16,-24,speed=.63,fade=(.013,.32))
        hit(95.77,'throw_2',-.43,-26)
        hit(96.41,'fireball_2',.34,-27)
        hit(99.86,'water_splash_0',.18,-31)
        hit(101.82,'water_splash_1',-.23,-27)
        hit(104.15,['spell_tornado_loop_1','spell_tornado_loop_2','spell_tornado_loop_0'],.12,-24,
            duration=5.8,fade=(1.34,.5))
        hit(106.59,'spell_lightning_0',-.29,-25,cutoff=4000)
        hit(108.21,'4_Shrap01',.48,-24,speed=.79)
        hit(108.46,'projekt/bruch/1',.25,-28)
        hit(109.12,'6_Shrap03',-.23,-28,speed=.95)
        hit(110.19,'water_splash_2',.06,-22,speed=.53,fade=(.01,.35))
        hit(110.85,'water_sink_0',-.35,-30)
        hit(112.625,'projekt/schilf',-.28,-35,fade=(.44,1.3))
        hit(122.49,'spell_hypnosis',.04,-29,speed=.87,fade=(.32,.42))
        # Lightning, landing and the mechanical strain at the carriage.
        for i,side in enumerate((-.8,.8)):
            hit(127.625,f'projekt/regen/{i}',side,-39,fade=(.88,.75))
        for at,side,level,k in [(8.34,-.53,-31,0),(13.06,.31,-29,1),(20.19,.47,-35,0)]:
            hit(127.625+at,'spell_lightning_'+str(k),side,level,speed=.82,cutoff=2300,fade=(.05,.37))
        hit(141.39,'wood_chop_loop_1',-.16,-36,speed=.83,length=.19,cutoff=1700)
        hit(142.29,'flak_reload',.22,-30,speed=1.03,fade=(.24,.14))
        hit(143.08,'wood_chop_loop_0',.14,-28,speed=.71,cutoff=1900)


    def battle(self):
        hit=self.action
        # The opening line is heard through the relative quiet of the hut.
        hit(1.33,'siege_fire_0',(56.,0.,12.),-29,9,cutoff=620)
        hit(3.2,'siege_burning_1',(26.,1.,14.),-30,7,speed=.8,fade=(.38,.42))
        hit(3.86,'building_damaged_1',(14.8,2.,9.),-26,9,speed=.84,cutoff=820)
        for i,t in enumerate((3.72,3.98,4.23,4.51,4.79)):
            hit(t,f'projekt/bohle/{i}',(-1)**i*.14,-31+i*.49,cutoff=2600)
        hit(4.96,'unit_panic_2','brave0',-26,3.5,height=1.38)
        hit(4.92,'projekt/laufen/0','brave0',-28,3.6)
        hit(5.11,'projekt/laufen/1','brave1',-30,3.6)
        hit(4.68,'projekt/kolonne','tank',-24,10,speed=.88,offset=2.6,length=2.84,fade=(.7,.68))
        hit(5.32,'siege_burning_3',(27.,1.,14.),-28,8,length=1.56,fade=(.27,.39))
        hit(5.728,'siege_fire_0','tank',-14.6,14)
        hit(6.030,'siege_impact','gable',-18,9,speed=.95)
        hit(6.121,'projekt/bruch/4','gable',-24,7,speed=1.09)
        # Track the stones only during their approach. Each stops at its impact point.
        hit(6.12,'throw_2','shot_5.32',-23,13,speed=.78,fade=(.08,.12))
        hit(6.65,'siege_impact','shot_5.32',-20,12,speed=1.14)
        hit(7.43,'unit_land_3','flank0',-26,6,speed=.87)
        hit(6.67,'siege_burning_2',(21.,.7,-5.),-30,7,length=1.05,fade=(.4,.48))
        # One impact per bolt. The second victim falls before the turret turns.
        for i,(t,k,flight) in enumerate(((7.06,3,.089),(7.56,4,.061))):
            hit(t-flight,'flak_fire_'+str(k),'flak',-18.5,11,height=1.85,speed=1.16)
            hit(t,'flak_hit_'+str(1+i*3),'brave'+str(i),-20,6,height=1.1)
        hit(7.59,'unit_death_2','brave1',-24,5,height=.92)
        hit(7.35,'unit_land_3','brave0',-26,5,speed=.92)
        hit(7.97,'unit_land_3','brave1',-24,5,speed=.81)
        # Two arcs behind the bolt victims. The first release is masked by
        # the bolt, then the second throw and both impacts cross the street.
        hit(7.75,'throw_3','shot_7.75',-26,8,length=.31)
        hit(7.93,'fireball_1','shot_7.56',-25,8,length=.38)
        hit(8.07,'fireball_3','shot_7.75',-26,8,speed=1.12)
        hit(7.98,'flak_reload','flak',-29,10,offset=.9,length=.86,cutoff=5100,height=1.4)
        hit(8.13,'throw_1','shot_8.13',-24,10,speed=.75)
        hit(8.80,'siege_death_burst','flak',-15,11,height=1.3)
        hit(8.94,'6_Shrap03',(12.4,1.3,-9.6),-22,6,speed=.92)
        hit(9.26,'siege_burning_0','flak',-26,6,fade=(.18,.38))
        # Follow the defenders. Let quieter or more distant blows go unheard.
        for i,t,key,level in [(0,6.61,'punch_1',-24),(2,9.52,'punch_0',-24),
                              (3,10.06,'kick_1',-21),(4,16.53,'punch_1',-25),
                              (9,17.68,'punch_0',-22),(5,18.52,'kick_0',-23),
                              (6,19.41,'punch_0',-25),
                              (7,20.78,'punch_1',-27)]:
            hit(t,key,f'fight{i}',level,7,height=.86 if 'kick' in key else 1.28)
        for i,t in [(0,7.12),(3,10.58),(4,17.1),(9,18.19),(5,19.04)]:
            hit(t,'unit_land_3',f'fight{i}',-27,6,speed=.81+.04*i)
        hit(10.21,'siege_burning_1',(12.,.7,-21.),-31,7,fade=(.42,.65))
        hit(10.49,'preach_2','priest',-22,10,height=1.47)
        hit(11.13,'preach_1','priest',-23.5,9,height=1.48)
        hit(11.45,'throw_2','shot_11.45',-23,9)
        hit(11.71,'fireball_2','priest',-18.5,9,height=1.15)
        hit(11.79,'unit_death_4','priest',-25,8,height=.66)
        hit(11.94,'building_damaged_0',(-7.,1.,-20.),-24,9,speed=.86)
        hit(12.38,'fireram_burst','ram',-17,12,speed=.83)
        # The third soldier is still visible as the deer crosses the frame.
        # Keep the voices on the men through the camera's turn to the wall.
        hit(12.63,'318_En_Sv_Scrm02','soldier0',-27,6.5,height=1.36,speed=1.04,fade=(.04,.16))
        hit(12.70,'unit_panic_0','soldier1',-24.5,6,height=1.35)
        hit(12.77,['unit_burning_loop_2','unit_burning_loop_1'],'soldier2',-29,6,
            height=.9,duration=3.6,fade=(.23,.45))
        hit(12.92,'unit_panic_1','soldier2',-24,5,speed=.96,height=1.35,fade=(.06,.14))
        hit(13.01,['unit_burning_loop_0','unit_burning_loop_2'],'deer',-25,3.9,
            height=.32,duration=3.15,fade=(.12,.64))
        hit(13.78,'unit_land_3','deer',-27,4,speed=.89,cutoff=2300)
        hit(13.70,'unit_panic_2','soldier2',-25,5,speed=.85,height=1.35,fade=(.05,.21))
        hit(14.03,'siege_burning_1',(13.,1.,-31.),-30,6,fade=(.22,.25))
        hit(14.9,'spell_lightning_1',(13.,4.7,-29.4),-16.5,11)
        hit(15.09,'4_Shrap01',(13.,3.8,-31.),-23,8,speed=.88)
        hit(15.62,'unit_land_3',-.065,-21.5,speed=.88)
        # An audible gap after the fall, then the funnel swings past the listener.
        hit(16.55,['spell_tornado_loop_0','spell_tornado_loop_1','spell_tornado_loop_2'],
            'tornado',-19.5,32,speed=.88,duration=12.48,spread=.18,fade=(1.74,2.4))
        hit(18.14,'throw_0','shot_17.16',-21,14,speed=.72)
        # Use the same west-to-east collapse times as pasture() in einstellung_10.
        hit(18.56,'building_destroyed',(3.,3.,-78.),-19,25,fade=(.06,.7))
        hit(18.86,'siege_impact','shot_17.16',-19,14,speed=1.07)
        hit(19.64,'unit_land_3','flank1',-25,7,speed=.93)
        hit(19.09,'6_Shrap03',(8.,4.,-68.),-19,18,speed=.69)
        hit(19.39,'projekt/bruch/2',(12.,2.,-76.),-20,21)
        hit(20.31,'4_Shrap01',(23.,7.,-59.),-24,13,speed=.85)
        hit(21.24,'building_damaged_0',(32.,2.,-80.),-19,22,speed=.76)
        # A filtered mechanical tail overhead, then just the effort of the reach.
        hit(21.86,'flak_reload','ship',-32,6,speed=.69,cutoff=1450,fade=(.32,.37))
        hit(23.97,'wood_chop_loop_1','rope',-32,2,length=.16,cutoff=1050)
        hit(24.23,'36_Sv_grnt04',.045,-28.5,speed=.94,length=.85,fade=(.016,.26))
        # Earth movement builds before the eruption. The moving projectile
        # carries the sound toward the ship, then its own destruction takes over.
        hit(26.03,'spell_earthquake',(12.,2.,-83.),-16,38,speed=.64,spread=.55,fade=(.35,.42))
        hit(26.48,'building_destroyed',(18.,2.,-92.),-21,26,speed=.81,fade=(.11,.82))
        hit(26.92,'4_Shrap01',(21.,2.,-65.),-23,17,speed=.74)
        hit(27.09,'projekt/bruch/3',(3.,2.,-68.),-24,14,speed=.82)
        hit(27.74,'6_Shrap03',(5.,3.,-58.),-24,9,speed=.67)
        hit(28.42,'spell_volcano_erupt',(12.,16.,-83.),-15.5,40,speed=.92,spread=.25)
        hit(29.98,'spell_fireball','shot_29.98',-17,32,speed=.78)
        hit(30.90,'airship_death','ship',-15.5,23,spread=.12)
        hit(31.48,'6_Shrap03',(10.,9.,-60.),-27,10,speed=.8)
        # The two nearest impacts stand out through the airship blast.
        hit(32.68,'unit_land_3','crew0',-22,7,speed=.72)
        hit(32.83,'unit_land_3','crew1',-24,8,speed=.9)
        hit(33.18,'unit_land_3','crew0',-30,5,speed=1.13,cutoff=1460)
        hit(33.45,'unit_land_3','crew1',-31,5,speed=.87,cutoff=1080)
        hit(32.48,'throw_3','shot_32.48',-22,26,speed=.82)
        hit(32.54,['siege_burning_0','siege_burning_2'],(8.,1.,-65.),-25,12,
            speed=.74,duration=3.21,spread=.4,fade=(.65,.72))
        hit(33.27,'siege_burning_3',(15.,1.,-62.),-21,11,speed=.9,fade=(.54,.66))
        hit(34.20,'throw_4','shot_34.20',-23,26,speed=.76)
        hit(35.62,'106_blastexp',(15.,.8,-54.),-19.5,7,speed=.82,fade=(.012,.56))

    def export(self,voice,out):
        # Shared stereo gain, never normalize left and right independently.
        # Soft sidechain around actual syllables leaves space for the narration.
        envelope=ndimage.maximum_filter1d(abs(voice),int(.24*RATE))
        envelope=ndimage.uniform_filter1d(np.minimum(1,envelope/.13),int(.18*RATE))
        self.fx*=10**((3.2-8*envelope[:,None])/20)
        stereo=self.fx+voice[:,None]*np.float32(2**-.5)
        gain=min(1.,.844/np.max(abs(stereo)))
        stereo*=gain
        start=round(BATTLE*RATE)
        sf.write(out/'film.wav',stereo,RATE,subtype='PCM_24')
        sf.write(out/'schlacht.wav',stereo[start:],RATE,subtype='PCM_24')
        sf.write(out/'effekte.wav',self.fx,RATE,subtype='PCM_24')
        counts=np.zeros(round(len(voice)/RATE*100)+1,int)
        with (out/'tonliste.tsv').open('w') as f:
            print("Filmstart","Ende","Datei","Quelle","Pan_Start","Pan_Ende","Meter_Start","Meter_Ende","dB",sep='\t',file=f)
            for row in sorted(self.events):
                print(*(round(k,3) if isinstance(k,float) else k for k in row),sep='\t',file=f)
                counts[round(100*row[0]):round(100*row[1])]+=1
        print(len(self.events),'events, peak parallel sources',counts.max(), 'gain',gain, 'peak',np.max(abs(stereo)))
        assert counts.max()<=5, "Too many overlapping sound sources"


if __name__=="__main__":
    voice,rate=sf.read(sys.argv[1],dtype='float32')
    assert rate==RATE and voice.ndim==1 and len(voice)==round((BATTLE+59)*RATE)
    out=Path(sys.argv[2])
    session=Mix(len(voice),out)
    session.scenes()
    session.battle()
    session.export(voice,out)
