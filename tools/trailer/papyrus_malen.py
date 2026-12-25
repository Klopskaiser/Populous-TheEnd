"""Trailer Nr. 6: der Papyrus, den die Drachenmaid unterschreibt: Fasern, abgegriffene Raender, der Bauplan eines Dampfpanzers und Schriftzeichen.

    python papyrus_malen.py <ordner>        schreibt papyrus.png (1024 x 1344)

Unten bleibt Platz fuer die Unterschrift; die brennt einstellung_6.gd hinein.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from rauschen import Rauschen, stufe

B, H = 1024, 1344
R = Rauschen(31)
y, x = np.mgrid[0:H, 0:B].astype(np.float32)
quer = R.fbm(x / 260, y / 5, 4, .6, 3) + .5 * R.fbm(x / 90, y / 2.2, 2, .6, 9)
laengs = R.fbm(x / 6, y / 300, 4, .6, 20)
fleck = R.fbm(x / 210, y / 210, 5, .55, 40)
ton = np.array([196, 160, 104], np.float32) * (1 + .13 * quer + .11 * laengs + .20 * fleck)[..., None]
rand = np.minimum.reduce([x, B - x, y, H - y]) + 34 * R.fbm(x / 60, y / 60, 4, .6, 60)
ton *= (.52 + .48 * stufe(0, 120, rand))[..., None]

tinte = Image.new("L", (B, H), 0)
d = ImageDraw.Draw(tinte)
S = 5
r = np.random.default_rng(5)
# Bauplan: Dampfpanzer von der Seite, oben auf dem Blatt
X, Y = 150, 210
L = lambda *p, w=S: d.line([(X + a, Y + b) for a, b in p], fill=235, width=w, joint="curve")  # noqa: E731
K = lambda a, b, q, w=S: d.ellipse((X + a - q, Y + b - q, X + a + q, Y + b + q), outline=235, width=w)  # noqa: E731
L((60, 330), (30, 210), (150, 140), (600, 140), (690, 220), (690, 330), (60, 330))
L((210, 140), (240, 40), (440, 40), (480, 140))
L((440, 62), (730, 40), (736, 74), (462, 100))
for a in (150, 330, 510, 640):
    K(a, 350, 62); K(a, 350, 14)
    for k in range(6):
        w = k * np.pi / 3 + a
        L((a + 14 * np.cos(w), 350 + 14 * np.sin(w)), (a + 60 * np.cos(w), 350 + 60 * np.sin(w)), w=3)
for a in (70, 118):
    L((a, 160), (a - 4, -40), (a + 34, -40), (a + 32, 145))
for a in range(180, 660, 44):
    K(a, 165, 5, 3); K(a, 305, 5, 3)
for a, b, e in ((-20, 440, 720), (-20, 470, 720)):
    L((a, b), (e, b), w=3)
for a in (-20, 720):
    L((a, 425), (a, 485), w=3)
# Zeilen aus erfundenen Zeichen
for zeile in range(5):
    q, h = 110, 745 + zeile * 54
    while q < B - 150 - (260 if zeile == 4 else 0):
        art, g = r.integers(0, 6), int(r.integers(20, 32))
        o = (q, h, q + g, h + 30)
        if art == 0: d.arc(o, 40, 320, fill=225, width=S)
        elif art == 1: d.line([(q, h), (q + g, h + 30), (q + g, h)], fill=225, width=S)
        elif art == 2: d.ellipse(o, outline=225, width=S); d.line([(q + g / 2, h - 6), (q + g / 2, h + 36)], fill=225, width=S)
        elif art == 3: d.line([(q, h + 30), (q + g / 2, h), (q + g, h + 30)], fill=225, width=S)
        elif art == 4: d.line([(q, h), (q, h + 30), (q + g, h + 30)], fill=225, width=S)
        else: d.arc((q, h, q + g, h + 18), 180, 360, fill=225, width=S); d.line([(q + g / 2, h + 9), (q + g / 2, h + 32)], fill=225, width=S)
        q += g + int(r.integers(12, 20)) + (26 if r.random() < .2 else 0)
d.line([(200, 1215), (B - 180, 1215)], fill=150, width=3)          # hier wird unterschrieben
m = np.asarray(tinte.filter(ImageFilter.GaussianBlur(1.1))).astype(np.float32) / 255
m *= np.clip(.74 + .5 * R.fbm(x / 14, y / 14, 3, .6, 80), 0, 1)
ton = ton * (1 - m[..., None] * .86) + np.array([44, 26, 18], np.float32) * m[..., None] * .86
# Siegel: Zahnrad in Rot
a, b = x - 820, y - 1010
w, q = np.arctan2(b, a), np.hypot(a, b)
rad = (q < np.where(np.cos(9 * w) > 0, 74, 58)) & (q > 24)
s = np.asarray(Image.fromarray((rad * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.4))).astype(np.float32)[..., None] / 255 * .82
ton = ton * (1 - s) + np.array([140, 26, 16], np.float32) * s
Image.fromarray(np.clip(ton, 0, 255).astype(np.uint8)).save(sys.argv[1] + "/papyrus.png")
print("fertig")
