"""Trailer Nr. 6: das Land der Drachenmaid (Glutpfad): schwarzer Basalt, Lavastroeme statt Fluessen, ein Vulkan, dazwischen die Fabriken.

    python glut_bauen.py <ordner>       (rund 20 s)

Alles in Metern, die Lava steht auf y = 0, der Platz der Drachenmaid ist der Ursprung, die Kamera kommt von +z.
Schreibt glut_hoehe.bin (float32, N x N), glut_maske.png (r Platz und Strasse, g Glutadern am Berg, b Naehe zur Lava), glut_steine.bin (je 6 float32:
x, y, z, Groesse, Drehung, Art; Art 0..3 Brocken, 4..6 Basaltsaeulen).
"""
import sys
import numpy as np
from PIL import Image
from rauschen import Rauschen, stufe
import land_bauen as LB
from land_bauen import abstand, glatt

N, BREIT, MZ = 2048, 2560.0, -350.0
STROEME = [np.array(a, float) for a in (
    [(-560, -800), (-430, -600), (-300, -430), (-150, -250), (-72, -130), (-52, -40), (-47, 20), (-52, 80), (-44, 128), (10, 156), (90, 168), (190, 190), (420, 260), (800, 380), (1300, 500)],
    [(330, -420), (210, -260), (96, -120), (58, -40), (49, 20), (54, 80), (74, 130), (110, 168)],
    [(-1300, 100), (-800, 60), (-420, 90), (-200, 150), (-90, 170), (-44, 140)])]
SEEN = [(300, -300, 120), (-330, -330, 80), (210, 210, 60), (-240, 170, 55)]
VULKANE = [(-560, -900, 470, 560, 62), (640, -1150, 330, 430, 44), (-1050, -350, 300, 420, 40)]     # x, z, Hoehe, Halbmesser, Krater
PLATZ = (0.0, -4.0, 25.0)

LB.MZ = MZ


def linie(p, n=420, breite=9):
    q = np.stack([np.interp(np.linspace(0, len(p) - 1, n), range(len(p)), p[:, k]) for k in (0, 1)], -1)
    return glatt(q, breite)


if __name__ == "__main__":
    ordner = sys.argv[1]
    R = Rauschen(17); w = np.random.default_rng(6)
    v, u = np.mgrid[0:N, 0:N].astype(np.float32)
    x, z = ((u + .5) / N - .5) * BREIT, ((v + .5) / N - .5) * BREIT + MZ
    df = abstand(x, z, np.concatenate([linie(s) for s in STROEME]))
    for a, b, r in SEEN:
        df = np.minimum(df, np.maximum(np.hypot(x - a, z - b) - r, 0) + 6)
    df = df + 5.5 * R.fbm(x / 38, z / 38, 4, versatz=3)
    mitte = np.hypot(x, z + 10)
    # Schollen: verschieden hohe Platten mit Kanten, dazu Grate zum Rand hin
    platte = np.floor((R.fbm(x / 70, z / 70, 3, versatz=9) + 1) * 4.5) / 4.5 - 1
    h = 3.0 + 2.6 * platte + 1.1 * R.fbm(x / 24, z / 24, 4, versatz=14)
    fern = stufe(130, 640, np.hypot(x, z * .8))
    h += fern * (10 + 95 * R.grate(x / 330 + 5, z / 330, 8, .46, 20) ** 1.4)
    ader = np.zeros_like(h)
    for i, (a, b, hoch, breit, krater) in enumerate(VULKANE):
        r = np.hypot(x - a, z - b); win = np.arctan2(z - b, x - a)
        rr = r * (1 + .10 * R.fbm(np.cos(win) * 2 + i * 9, np.sin(win) * 2, 3, versatz=30))
        kegel = hoch * (np.exp(-rr / breit * 1.9) - .045).clip(0) * 1.18            # laeuft am Fuss flach aus
        rippe = R.grate(np.cos(win) * 5 + i * 7, np.sin(win) * 5 + r / 900, 5, .5, 44)
        kegel += 34 * (rippe - .35) * np.exp(-((r - breit * .45) / (breit * .38)) ** 2)
        rand = hoch * (np.exp(-krater / breit * 1.9) - .045) * 1.18
        kegel = np.where(rr < krater, rand - (1 - (rr / krater) ** 2) * 46, kegel)
        h = np.maximum(h, 0) * stufe(.0, .55, r / breit) + kegel
        # Lava laeuft in den Rinnen herab
        lauf = 0
        for k, (wo, dick) in enumerate(((.9, 1.0), (1.9, .7), (2.5, .5), (.2, .55), (3.6, .6))):
            soll = wo + .34 * R.fbm(r / 230 + k * 5, 0 * r + i * 3, 3, .42, versatz=50 + k)
            diff = np.abs((win - soll + np.pi) % (2 * np.pi) - np.pi) * r
            lauf = np.maximum(lauf, (1 - stufe(3 * dick, 20 * dick, diff + 5 * R.fbm(x / 22, z / 22, 3, versatz=57))) * stufe(krater * .8, krater * 1.05, rr) * (1 - stufe(breit * (.55 + .3 * dick), breit * (.9 + .4 * dick), r)))
        ader = np.maximum(ader, np.maximum(lauf, (rr < krater * .82) * 1.0))
    ufer = 15 + np.clip(h - 4, 0, 50) * 1.3                 # an Haengen flache Ufer statt Waende
    h = np.where(df < ufer + 1, h + (-2.6 + np.minimum(df, 20) * .03 - h) * (1 - stufe(7, ufer, df)), h)
    # Fabrikstreifen und Platz sind eingeebnet
    streifen = (1 - stufe(30, 38, np.abs(x))) * (1 - stufe(112, 122, z)) * stufe(-92, -80, z)
    flach = np.maximum(streifen, 1 - stufe(27, 36, mitte)) * stufe(8, 14, df)
    h = h + (2.0 + .05 * R.fbm(x / 9, z / 9, 3, versatz=66) - h) * flach
    h = h.astype(np.float32); h.tofile(ordner + "/glut_hoehe.bin")
    gz, gx = np.gradient(h, BREIT / N); steil = np.hypot(gx, gz)
    strasse = np.maximum(1 - stufe(5.2, 7.0, np.abs(x) + .8 * R.fbm(x / 6, z / 6, 3, versatz=80)), 1 - stufe(PLATZ[2] - 3, PLATZ[2] + 1, np.hypot(x - PLATZ[0], z - PLATZ[1]) + 1.2 * R.fbm(x / 6, z / 6, 3, versatz=84))) * flach
    M = lambda a: (np.clip(a, 0, 1) * 255).astype(np.uint8)  # noqa: E731
    Image.fromarray(np.stack([M(strasse), M(ader), M(np.exp(-np.maximum(df - 9, 0) / 16))], -1)).save(ordner + "/glut_maske.png", compress_level=1)

    def hol(k, a, b):
        i, j = ((a / BREIT + .5) * N).astype(int).clip(0, N - 1), (((b - MZ) / BREIT + .5) * N).astype(int).clip(0, N - 1)
        return k[j, i]
    # Brocken und Saeulen: dicht am Ufer und an Kanten, nichts auf Strasse, Platz und unter den Fabriken
    a, b = np.meshgrid(np.arange(-240, 240, 3.1), np.arange(-240, 330, 3.1)); a, b = a.ravel(), b.ravel()
    a = a + w.uniform(-1.4, 1.4, len(a)); b = b + w.uniform(-1.4, 1.4, len(b))
    d, s, f = hol(df, a, b), hol(steil, a, b), hol(flach, a, b)
    p = (.34 * np.exp(-((d - 15) / 5) ** 2) + .25 * stufe(.5, 1.0, s) + .03) * (1 - f) * stufe(10, 12, d)
    gut = w.random(len(a)) < p
    a, b, s = a[gut], b[gut], s[gut]
    art = np.where(w.random(len(a)) < .38, w.integers(4, 7, len(a)), w.integers(0, 4, len(a)))
    gr = np.where(art > 3, np.exp(w.normal(.15, .35, len(a))), np.exp(w.normal(-.1, .6, len(a)))).clip(.3, 3.6)
    np.stack([a, hol(h, a, b), b, gr, w.uniform(0, 6.28, len(a)), art], -1).astype(np.float32).tofile(ordner + "/glut_steine.bin")
    print("Steine %d, Hoehe %.0f bis %.0f" % (len(a), h.min(), h.max()))
    bild = np.where(h[..., None] < 0, [255, 110, 20], 70 * np.clip(.6 + (gx * -.6 + gz * .35) * .6, .1, 1.6)[..., None])
    bild = np.where(strasse[..., None] > .5, 130, bild) + ader[..., None] * [200, 80, 0]
    Image.fromarray(np.clip(bild, 0, 255).astype(np.uint8)).resize((1024, 1024)).save(ordner + "/glut_uebersicht.png")
