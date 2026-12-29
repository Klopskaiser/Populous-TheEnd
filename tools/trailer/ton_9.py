"""Stillwinkel, 25 Sekunden. Aufruf: python ton_9.py ziel.wav [stimme/09.wav]"""
import sys
from ton_5_6 import satz
from ton_8 import heller_ton, PEGEL_HELL
import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter, sosfilt

rate = 48000
rng = np.random.default_rng(954)
mix = np.zeros((25 * rate, 2))


def clock(duration):
    return np.arange(round(duration * rate)) / rate


def noise(t, low, high):
    filt = butter(3, (low, high), fs=rate, btype="bandpass", output="sos")
    n = sosfilt(filt, rng.standard_normal(len(t)))
    return n / n.std()


def add(start, samples, pan=0):
    i = round(start * rate)
    n = min(len(samples), len(mix) - i)
    mix[i:i+n] += samples[:n, None] * np.sqrt([1-pan, 1+pan])


def wave(hz, t):
    return np.sin(2*np.pi*hz*t)


t = clock(25)
for p in [-.84, .84]:
    surf = .019 + .008*wave(.21, t+p) + .008*wave(.11, t)
    add(0, surf*(noise(t, 125, 920)+.38*noise(t, 750, 5100)), p)
    add(0, .016*noise(t, 45, 205)*(1+.4*wave(.37, t+p)), p)
    motor = (.022*wave(51+p, t)+.011*wave(102+2*p, t)+.014*noise(t, 38, 72))
    add(0, motor*(1+.33*wave(4.5, t))*np.clip((t-15)/5, 0, 1), p)

for start in np.arange(-6.96, 17.9, np.pi/6):
    if 6.55 < start < 9.91:
        continue
    t = clock(.38)
    level = np.interp(max(0,start), [0, 3, 6, 10, 12, 16], [.13,.054,.03,.075,.034,.022])
    swish = noise(t, 180, 680)+.27*noise(t, 1800, 5100)
    add(start+7, level*swish*np.sin(np.pi*t/.38)**3, -.21)

for start in np.arange(1.7, 11., .207):
    t = clock(.17)
    add(start+7+rng.uniform(-.04,.04), .042*(noise(t,65,215)+.26*noise(t,600,3000))
        *np.exp(-27*t)*np.minimum(1,t*240), rng.uniform(-.5,.5))

for start in [3.98,4.35,4.68,5.04,5.2,6.97,7.36,8.12,8.36,8.49,8.61,8.77,8.95,9.21,9.52,10.06,10.43,11.46,12.12]:
    t = clock(.46)
    hit = noise(t, 68, 283)*.48+wave(rng.uniform(111,157),t)+.38*wave(354,t)
    add(start+7, (.21 if start in (5.2,8.36) else .087)*hit*np.exp(-18*t)*np.minimum(t*370,1), .26)
    add(start+7, .032*noise(t,720,4180)*np.exp(-34*t), .26)

for start in [4.57,5.47,6.48,7.57,8.72,9.48,11.26]:
    t = clock(.62)
    phase = 2*np.pi*np.cumsum(235+67*wave(1.28,t)+12*wave(13,t)+noise(t,9,40)*10)/rate
    add(start+7, .046*(np.sin(phase)+.31*np.sin(phase*2)+noise(t,185,470)*.5)
        *np.sin(np.pi*t/.62)**2, .22)

# Fernes Signalhorn, zum Schnitt in die Hütte näher.
t = clock(1.17)
phase = 2*np.pi*np.cumsum(143-13*np.exp(-19*t)+1.2*wave(4,t))/rate
horn = sum(np.sin(k*phase)/k**.94 for k in range(1,9))
add(23.83, (.078+.135*t**3)*horn*(1-np.exp(-14*t)), -.17)
add(24.06, .045*horn*(1-np.exp(-8*t)), .73)
# Blätter beim Vorbeiflug, kurze Rufe und Dampf an den Wagen
for start in [.36,1.3,1.62,2.95,4.32,5.1]:
    t=clock(.66)
    add(start,.029*noise(t,800,5400)*np.sin(np.pi*t/.66)**3,rng.uniform(-.72,.72))
for start in [3.16,3.33,3.59]:
    t=clock(.14)
    chirp=np.cumsum(640+450*np.sin(np.pi*t/.14)+noise(t,30,170)*54)/rate
    add(start,.052*(wave(1,chirp)+.38*wave(2,chirp))*np.sin(np.pi*t/.14)**2,.52)
for start in np.arange(10.3,20.5,.51):
    t=clock(.38)
    add(start,.028*noise(t,700,3900)*np.sin(np.pi*t/.38)**2,.39)
# Regen prasselt zuerst auf das Blätterdach, über dem offenen Land werden die Böen lauter.
t = clock(25)
for side in [-.82,.82]:
    rain = noise(t, 1900, 9600) + .36*noise(t, 490, 1700)
    add(0, rain*np.interp(t, [0, 3, 5, 9, 17, 24], [.004,.011,.014,.019,.016,.018]), side)
    for _ in range(225):
        q = clock(.082)
        drop = noise(q, 900, 6000)*np.exp(-q*85)*np.minimum(q*1400,1)
        add(rng.uniform(.25, 24.), drop*rng.uniform(.005,.057), side)
# Die Lichtimpulse liegen bei 7.54, 12.41 und 19.36 s. Donner kommt zeitversetzt.
for start,level,side in [(8.51,.114,.26),(13.85,.13,-.39),(20.51,.090,.32)]:
    q = clock(4.2)
    crack = noise(q, 95, 1550)*np.exp(-q*8.6)
    roll = noise(q, 35, 122)+.41*noise(q, 80, 340)
    rumble = (.68+.21*wave(1.54,q)+.15*wave(3.2,q))*np.exp(-q*.88)
    add(start, level*(crack*.7+rumble*roll)*np.minimum(q*73,1), side)
mix[:4800] *= np.linspace(0, 1, 4800)[:,None]
mix *= .70
# Heller Ton aus dem Auge der Fuchsmagierin.
q = clock(2)
add(0, heller_ton(15+q)*PEGEL_HELL*np.exp(-2*q))
if len(sys.argv)>2:
    mix *= np.interp(t,[0,19.65,20,23.42,23.85],[1,1,.43,.43,1])[:,None]
    add(20.06, satz(sys.argv[2]))
mix[-1440:] *= np.linspace(1, 0, 1440)[:,None]
mix = np.tanh(mix)
write(sys.argv[1], rate, (mix * 32767).astype('<i2'))
