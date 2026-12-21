"""Schneetextur fuer das Terrain (2026-12-21): kachelbar, 512 px, wie die anderen Bodentexturen.

    python tools/texturen/schnee_bauen.py   -> assets/textures/terrain/snow.png

Weisser Altschnee mit leichtem Blaustich in den Mulden, Windgangeln quer, feines Korn und
ein paar helle Glitzerpunkte. Startwert fest, das Bild ist bei jedem Lauf gleich.
"""
import os
import numpy as np
from PIL import Image

N = 512
HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.normpath(os.path.join(HIER, '..', '..', 'assets', 'textures', 'terrain', 'snow.png'))
rng = np.random.default_rng(2126)
FX = (np.fft.fftfreq(N) * N)[None, :]
FY = (np.fft.fftfreq(N) * N)[:, None]


def rausch(fx, fy=None):
    fy = fx if fy is None else fy
    w = rng.standard_normal((N, N))
    m = np.exp(-0.5 * ((FX / fx) ** 2 + (FY / fy) ** 2))
    r = np.real(np.fft.ifft2(np.fft.fft2(w) * m))
    r -= r.mean()
    return r / (r.std() + 1e-9)


def glatt(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


hoehe = 0.6 * rausch(3) + 0.3 * rausch(9) + 0.25 * rausch(6, 22)   # Wellen, quer gestreckt
licht = np.roll(hoehe, -2, axis=0) - np.roll(hoehe, 2, axis=0)
hell = np.array([236, 240, 246], float)
schatten = np.array([204, 214, 230], float)
t = glatt(-2.2, 0.2, hoehe + 0.8 * licht)
bild = schatten * (1 - t)[..., None] + hell * t[..., None]
bild *= (1 + 0.035 * rausch(120) + 0.02 * rausch(40))[..., None]
glitzer = (rausch(200) > 3.1)
bild[glitzer] = [255, 255, 255]
Image.fromarray(np.clip(bild, 0, 255).astype(np.uint8), 'RGB').save(ZIEL)
print('geschrieben', ZIEL)
