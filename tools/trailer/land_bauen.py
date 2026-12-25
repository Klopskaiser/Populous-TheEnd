"""Trailer, Einstellung 2 bis 4: das Tal der Furtwacht (Gelaende, Fluss, Wald, Dorf) und die Kamerafahrt bis vor die Werwoelfin.

    python land_bauen.py <ordner>       (gut 1 min)

Alles in Metern. Die Kamera fliegt von +z nach -z, das Dorf liegt um den Ursprung, der Wasserspiegel ist y = 0.
Schreibt land_hoehe.bin (float32, N x N), land_maske.png (Weg, Waldboden, Ufer), land_pflanzen.bin, land_gras.bin,
land_steine.bin (je 6 float32: x, y, z, Groesse, Drehung, Art) und fahrt.json (je Bild Ort und Blickziel).
"""
import json, os, sys
import numpy as np
from PIL import Image
from rauschen import Rauschen, stufe

N, BREIT, MZ = 2048, 2560.0, 250.0          # Bildpunkte, Kantenlaenge, Mitte in z (x-Mitte ist 0)
FPS, DAUER = 24, 43.0
# Zeit, Ort der Kamera
FAHRT = np.array([
    (0.0, -100, 520, 860), (2.0, -84, 372, 735), (4.0, -30, 205, 600), (5.6, 34, 98, 492), (7.0, 58, 34, 402), (8.4, 40, 10, 322),
    (10.2, -2, 7.5, 240), (12.0, -20, 9.0, 172), (13.6, -8, 7.0, 124), (15.2, 4, 5.8, 84), (16.6, 4.6, 5.2, 60), (18.0, 3.0, 5.0, 46), (20.5, 1.0, 4.75, 26),
    (23.0, 0.2, 4.45, 9), (25.5, -0.2, 4.18, -3.4), (27.8, 0.0, 4.02, -10.4), (30.2, 0.10, 3.95, -12.5), (31.6, 0.18, 3.93, -12.95),
    (33.5, 0.27, 3.91, -13.2), (36.5, 0.36, 3.90, -13.45), (40.0, 0.42, 3.89, -13.7), (43.0, 0.45, 3.88, -13.9)])
WOELFIN = np.array([0.0, 2.1, -21.0])        # Ort, wo sie steht (Boden); das Podest hebt sie um 0,45
# Zeit, Bildwinkel (Grad, senkrecht), Hoehe des Blickziels ueber ihrem Boden
BLICK = np.array([(0, 46, 2.3), (18.0, 46, 2.3), (24.0, 42, 1.85), (28.0, 26, 1.72), (32.5, 18.5, 1.80), (38.0, 13.2, 1.95), (43.0, 11.8, 1.98)])
FLUSS = np.array([(-760, 560), (-420, 480), (-190, 425), (-40, 398), (48, 362), (44, 316), (4, 268), (0, 222), (46, 176), (120, 146), (186, 96), (206, 10),
                  (180, -100), (230, -260), (420, -420), (760, -560)], float)
DORF = (0.0, -14.0)


def kurve(punkte, t):
    """Catmull-Rom ueber ungleiche Abstaende."""
    x, y = punkte[:, 0], punkte[:, 1:]
    m = np.gradient(y, x, axis=0)
    i = np.clip(np.searchsorted(x, t, "right") - 1, 0, len(x) - 2)
    h = (x[i + 1] - x[i])[:, None]; s = ((t - x[i]) / h[:, 0])[:, None]
    return ((2 * s ** 3 - 3 * s ** 2 + 1) * y[i] + (s ** 3 - 2 * s ** 2 + s) * h * m[i] + (-2 * s ** 3 + 3 * s ** 2) * y[i + 1] + (s ** 3 - s ** 2) * h * m[i + 1])


def glatt(a, breite):
    k = np.exp(-.5 * (np.arange(-3 * breite, 3 * breite + 1) / breite) ** 2); k /= k.sum()
    p = np.concatenate([2 * a[:1] - a[1:3 * breite + 1][::-1], a, 2 * a[-1:] - a[-3 * breite - 1:-1][::-1]])
    return np.stack([np.convolve(p[:, j], k, "valid") for j in range(a.shape[1])], -1)


def abstand(px, pz, linie, fein=4):
    """Abstand jedes Punkts zu einem Linienzug (grob gerechnet, bilinear vergroessert)."""
    gx, gz = px[::fein, ::fein], pz[::fein, ::fein]
    best = np.full(gx.shape, 1e9, np.float32)
    for q in linie:
        best = np.minimum(best, (gx - q[0]) ** 2 + (gz - q[1]) ** 2)
    klein = Image.fromarray(np.sqrt(best).astype(np.float32))
    return np.asarray(klein.resize(px.shape[::-1], Image.BICUBIC)).clip(0)


def hol(karte, x, z):
    u = np.clip((x / BREIT + .5) * N - .5, 0, N - 1.001); v = np.clip(((z - MZ) / BREIT + .5) * N - .5, 0, N - 1.001)
    i, j = u.astype(int), v.astype(int); fu, fv = u - i, v - j
    return (karte[j, i] * (1 - fu) + karte[j, i + 1] * fu) * (1 - fv) + (karte[j + 1, i] * (1 - fu) + karte[j + 1, i + 1] * fu) * fv


if __name__ == "__main__":
    ordner = sys.argv[1]
    R = Rauschen(4); w = np.random.default_rng(12)
    bilder = int(DAUER * FPS)
    t = np.arange(-24, bilder + 60) / FPS
    weg = glatt(kurve(FAHRT, np.clip(t, 0, DAUER)), 9)
    flug = weg[24:24 + bilder]
    v, u = np.mgrid[0:N, 0:N].astype(np.float32)
    x, z = ((u + .5) / N - .5) * BREIT, ((v + .5) / N - .5) * BREIT + MZ
    # Talachse: folgt grob dem Flug, hinter dem Dorf geht das Tal noch ein Stueck weiter.
    achse = np.interp(z, [-900, -300, -100, 40, 180, 300, 400, 520, 700, 900], [160, 60, 10, 0, 0, 20, 30, -10, -70, -100])
    d = np.abs(x - achse)
    fluss = np.stack([np.interp(np.linspace(0, len(FLUSS) - 1, 420), range(len(FLUSS)), FLUSS[:, k]) for k in (0, 1)], -1); fluss = glatt(fluss, 11)
    df = abstand(x, z, fluss) + 5 * R.fbm(x / 45, z / 45, 3, versatz=3)
    boden = 58 + 26 * R.fbm(x / 170, z / 170, 3, versatz=9) + 78 * np.exp(-((z + 10) / 105) ** 2)
    wand = stufe(0, 360, d - boden)
    kette = R.grate(x / 520 + 3, z / 520, 8, .43, 20); klein = R.fbm(x / 120, z / 120, 6, .5, 40)
    berg = wand * (75 + 235 * kette) + wand * (1 - wand) * 70 * klein
    berg += stufe(-250, -760, z) * 150 * (.15 + kette) + stufe(1100, 1350, z) * 60
    # Der Bergruecken, ueber den die Kamera ins Tal kommt.
    sattel = np.exp(-((z - 545 - 30 * R.fbm(x / 150, 0 * z, 3, versatz=70)) / 62) ** 2)
    berg += sattel * (70 + 95 * R.grate(x / 210, z / 210, 7, .55, 50) * stufe(10, 130, np.abs(x + 12)))
    h = 4.2 + 3.0 * R.fbm(x / 60, z / 60, 4, versatz=60) + berg * stufe(8, 130, df)
    platz = np.hypot(x - DORF[0], (z - DORF[1]) * .85)
    h = h + (2.1 + .35 * R.fbm(x / 14, z / 14, 3, versatz=66) - h) * (1 - stufe(62, 118, platz))
    # Flussbett
    h = np.where(df < 60, h + (-3.2 + df * .02 - h) * (1 - stufe(9, 30, df)), h)
    # Unter der Kamera bleibt Luft: 45 m in der Hoehe, unten 3 m, seitlich darf es ansteigen.
    kz = np.sort(flug[:, 2]); o = np.argsort(flug[:, 2])
    ky, kx = np.interp(z, kz, flug[o, 1]), np.interp(z, kz, flug[o, 0])
    decke = ky - np.clip(ky * .32, 2.6, 45) + np.clip(np.abs(x - kx) - 5, 0, None) * .75
    drin = (z > kz[0] - 30) & (z < kz[-1] + 40)
    tiefer = -np.logaddexp(-h / 2.5, -np.maximum(decke, 1.2) / 2.5) * 2.5
    h = np.where(drin, h + (tiefer - h) * stufe(34, 72, z), h)          # im Dorf bleibt der Boden eben
    h = h.astype(np.float32); h.tofile(ordner + "/land_hoehe.bin")
    gz, gx = np.gradient(h, BREIT / N); steil = np.hypot(gx, gz)
    # Weg vom Waldrand ins Dorf
    pfad = np.array([(8, 150), (-6, 124), (5, 88), (4, 60), (2, 40), (0, 16), (-3, -8), (3, -34), (0, -62)], float)
    pfad = np.stack([np.interp(np.linspace(0, len(pfad) - 1, 120), range(len(pfad)), pfad[:, k]) for k in (0, 1)], -1); pfad = glatt(pfad, 5)
    dp = abstand(x, z, pfad, 2) + 1.1 * R.fbm(x / 5, z / 5, 4, versatz=80)
    erde = np.maximum(1 - stufe(1.6, 3.4, dp), .85 * (1 - stufe(8, 15, np.hypot(x, z + 22) + 3 * R.fbm(x / 7, z / 7, 3, versatz=84))))
    dicht = stufe(-.22, .10, R.fbm(x / 130, z / 130, 4, versatz=90)) * (1 - stufe(.62, .95, steil)) * (1 - stufe(210, 300, h + 40 * klein)) * stufe(14, 26, df)
    lichtung = stufe(56, 70, platz + 6 * R.fbm(x / 22, z / 22, 3, versatz=95))
    # Links und rechts der Fahrt durch den Wald steht er geschlossen.
    waldstueck = stufe(66, 84, z) * (1 - stufe(178, 200, z)) * (1 - stufe(60, 120, np.abs(x)))
    dicht = np.maximum(dicht, waldstueck * stufe(13, 22, df)) * lichtung * stufe(.8, 3.0, h)
    M = lambda a: (np.clip(a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(np.stack([M(erde), M(dicht), M(1 - stufe(10, 30, df))], -1)).save(ordner + "/land_maske.png", compress_level=1)

    linie = np.concatenate([flug[:432:4], flug[432::16]]).astype(np.float32)      # im Dorf fliegt sie langsam
    def zum_flug(px, pz, py=None):
        """Waagerechter Abstand zur Fahrt; hoch ueber dem Boden zaehlt sie nicht."""
        px, pz = np.float32(px), np.float32(pz); q = np.full(len(px), 1e9, np.float32)
        for c in linie:
            zu = 0 if py is None else np.clip(c[1] - py - 22, 0, None)
            q = np.minimum(q, np.sqrt((px - c[0]) ** 2 + (pz - c[2]) ** 2 + zu ** 2 * 9))
        return q

    def streu(raster, x0, x1, z0, z1):
        a, b = np.meshgrid(np.arange(x0, x1, raster), np.arange(z0, z1, raster)); a, b = a.ravel(), b.ravel()
        return a + w.uniform(-.48, .48, len(a)) * raster, b + w.uniform(-.48, .48, len(a)) * raster

    # Baeume: 0 = Tanne, 1 = Laubbaum, 2 = Busch
    px, pz = streu(4.9, -1000, 1000, -700, 900)
    py = hol(h, px, pz); quer = zum_flug(px, pz, py)
    p = hol(dicht, px, pz) * np.where(np.abs(px) + np.abs(pz - 200) > 700, .55, .85)
    gut = (w.random(len(px)) < p) & (quer > 4.6)
    px, pz, py, quer = px[gut], pz[gut], py[gut], quer[gut]
    laubanteil = stufe(-.12, .22, R.fbm(px / 90, pz / 90, 3, versatz=99)) * (1 - stufe(70, 130, py)) * .75
    art = (w.random(len(px)) < laubanteil).astype(float)
    gr = np.where(art > 0, w.normal(11.5, 1.8, len(px)), w.normal(16, 3.2, len(px))) * (1 - .35 * stufe(140, 260, py))
    baum = np.stack([px, py - .15, pz, gr.clip(6, 25), w.uniform(0, 6.28, len(px)), art], -1)
    bx, bz = streu(4.2, -150, 150, -90, 420)
    by = hol(h, bx, bz); m = hol(dicht, bx, bz); bq = zum_flug(bx, bz, by)
    gut = (w.random(len(bx)) < .10 + .5 * m * (1 - m) * 4 * .5) & (bq > 3.6) & (by > .9) & (hol(platz, bx, bz) > 54)
    busch = np.stack([bx, by - .1, bz, w.uniform(1.3, 3.0, len(bx)), w.uniform(0, 6.28, len(bx)), np.full(len(bx), 2.0)], -1)[gut]
    np.concatenate([baum, busch]).astype(np.float32).tofile(ordner + "/land_pflanzen.bin")
    # Gras nur an der Fahrt; hinten und vorn dichter, weil die Kamera dort tief fliegt.
    qx, qz = streu(.54, -46, 46, -40, 330)
    qy = hol(h, qx, qz); q = zum_flug(qx, qz)
    dorf = 1 - stufe(36, 62, hol(platz, qx, qz))                          # im Dorf ist es niedergetreten
    gut = (w.random(len(qx)) < (1 - stufe(16, 46, q)) * np.where(qz < 70, 1, .75) * (1 - .45 * dorf)) & (hol(erde, qx, qz) < .35) & (qy > .7) & (hol(steil, qx, qz) < .8)
    gras = np.stack([qx, qy - .05, qz, w.uniform(.45, 1.0, len(qx)) * (1 - .3 * hol(dicht, qx, qz)) * (1 - .72 * dorf), w.uniform(0, 6.28, len(qx)), 0 * qx], -1)[gut]
    # Dahinter gröbere Bueschel auf allen Wiesen, die man von der Fahrt aus sieht: sonst endet das Gras an einer Kante.
    fx, fz = streu(1.05, -230, 230, -150, 640)
    fy = hol(h, fx, fz); fq = zum_flug(fx, fz)
    gut = (w.random(len(fx)) < stufe(12, 44, fq) * (1 - stufe(170, 230, np.abs(fx))) * (1 - .55 * hol(dicht, fx, fz))) & (hol(erde, fx, fz) < .35) & (fy > .8) & (hol(steil, fx, fz) < .62) & (hol(platz, fx, fz) > 50)
    fern = np.stack([fx, fy - .05, fz, w.uniform(.75, 1.25, len(fx)) * (1 - .3 * hol(dicht, fx, fz)), w.uniform(0, 6.28, len(fx)), 0 * fx], -1)[gut]
    gras = np.concatenate([gras, fern])
    gras.astype(np.float32).tofile(ordner + "/land_gras.bin")
    # Steine: am Ufer, am Hang, vereinzelt im Wald
    sx, sz = streu(5.0, -260, 260, -120, 640)
    sy = hol(h, sx, sz); sd = hol(df, sx, sz); ss = hol(steil, sx, sz)
    p = .34 * np.exp(-((sd - 17) / 6) ** 2) + .16 * stufe(.5, .9, ss) + .012
    gut = (w.random(len(sx)) < p) & (hol(platz, sx, sz) > 52) & (zum_flug(sx, sz, sy) > 3.4)
    sg = np.exp(w.normal(-.25, .55, len(sx))) * (1 + 1.3 * stufe(.6, 1.1, ss))
    np.stack([sx, sy, sz, sg.clip(.3, 4.5), w.uniform(0, 6.28, len(sx)), w.integers(0, 4, len(sx))], -1)[gut].astype(np.float32).tofile(ordner + "/land_steine.bin")

    # Blick: ein Stueck voraus auf der Bahn, am Ende ins Dorf.
    tt = np.arange(bilder) / FPS
    voraus = np.stack([np.interp(tt + 1.5, t, weg[:, k]) for k in range(3)], -1)
    ziel_dorf = np.array([-1.0, 4.4, -30.0])
    richtung = voraus - flug; richtung /= np.linalg.norm(richtung, axis=1, keepdims=True) + 1e-6
    richtung[:, 1] = np.maximum(richtung[:, 1] * .80 + .02, -.62)
    ziel = np.stack([0 * tt + WOELFIN[0], WOELFIN[1] + np.interp(tt, BLICK[:, 0], BLICK[:, 2]), 0 * tt + WOELFIN[2]], -1)
    nah = stufe(17.0, 23.5, tt)[:, None]
    zum = ziel_dorf + (glatt(ziel, 14) - ziel_dorf) * nah - flug; zum /= np.linalg.norm(zum, axis=1, keepdims=True)
    m = stufe(12.2, 16.0, tt)[:, None]
    blick = glatt(richtung * (1 - m) + zum * m, 12); blick /= np.linalg.norm(blick, axis=1, keepdims=True)
    gier = np.arctan2(blick[:, 0], -blick[:, 2]); neig = glatt((np.gradient(gier) * FPS)[:, None], 10)[:, 0] * .45
    winkel = glatt(np.interp(tt, BLICK[:, 0], BLICK[:, 1])[:, None], 16)[:, 0]
    json.dump([[*map(float, a), *map(float, b), float(c), float(d)] for a, b, c, d in zip(flug, blick, neig, winkel)], open(ordner + "/fahrt.json", "w"))
    tempo = np.linalg.norm(np.diff(flug, axis=0), axis=1) * FPS
    luft = flug[:, 1] - hol(h, flug[:, 0], flug[:, 2])
    print("Baeume %d, Buesche %d, Gras %d, Steine %d" % (len(baum), len(busch), len(gras), gut.sum()))
    for s in range(0, int(DAUER), 3):
        print("%2d s  Hoehe ueber Grund %5.1f  Tempo %5.1f m/s  Blick runter %5.1f Grad" % (s, luft[s * FPS], tempo[s * FPS], -np.degrees(np.arcsin(blick[s * FPS, 1]))))
    print("kleinster Abstand zum Boden %.1f" % luft.min(), "Hoehe max %.0f" % h.max())
    # Uebersicht
    schatten = np.clip(.55 + (gx * -.6 + gz * .35) * .6, .1, 1)[..., None]
    bild = np.where(h[..., None] < 0, [40, 90, 150], np.array([120, 140, 80]) * (1 - dicht[..., None] * .6)) * schatten
    bild = np.where((h[..., None] > 230), 225 * schatten, bild)
    for p in flug[::4]:
        i, j = int((p[0] / BREIT + .5) * N), int(((p[2] - MZ) / BREIT + .5) * N); bild[j - 2:j + 3, i - 2:i + 3] = (255, 40, 40)
    Image.fromarray(np.clip(bild, 0, 255).astype(np.uint8)).resize((1024, 1024)).save(ordner + "/land_uebersicht.png")
