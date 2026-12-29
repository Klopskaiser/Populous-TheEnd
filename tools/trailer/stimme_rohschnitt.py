"""Render the narration stems without SFX. Arguments: stimme/ and output directory."""
import sys
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write
from ton_5_6 import satz
from ton_7 import STUECKE

source, dest = map(Path, sys.argv[1:3])
dest.mkdir(parents=True, exist_ok=True)
rate = 48000
battle_start = 152.625
battle_length = 59
end = battle_start + battle_length
film = np.zeros(round(end * rate))


def place(name, start, lo=0, hi=None):
    line = satz(str(source / (name + ".wav")))[round(lo * rate):None if hi is None else round(hi * rate)]
    line[:240] *= np.linspace(0, 1, 240)
    line[-720:] *= np.linspace(1, 0, 720)
    idx = round(start * rate)
    film[idx:idx + len(line)] += line


for name, start in [('01', 3), ('02', 17), ('03', 30), ('04a', 37), ('04b', 46), ('05', 53.45)]:
    place(name, start)
place('06', 81.7, 0, 3.04)
place('06', 86.375, 3.22)
for (lo, hi), at in STUECKE:
    place('07', 92.625 + at, lo, hi)
place('08', 116.705)
place('09', 147.685)
place('10a', battle_start + .2)
place('10b', battle_start + 55.1)
pcm = (np.tanh(film)*32767).astype('<i2')
for name, lo, hi in [('gesamt',0,end), ('fee',127.625,battle_start), ('lauf',battle_start,end)]:
    write(dest / (name+'.wav'),rate,pcm[round(lo*rate):round(hi*rate)])
