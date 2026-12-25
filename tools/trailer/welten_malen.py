"""Trailer: Karten der grossen Scheibenwelten (grobe Landmassen, Gebirge, viele Wolken).

    python welten_malen.py <ordner> [welt,welt,... [groesse 0..1]]     (volle Groesse gut 1 min)

Je Welt drei PNG: _farbe (Alpha = Wasser), _form (Normale x, z, Hoehe), _wolken (tief, hoch, Dunst).
"""
import os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from rauschen import Rauschen, stufe, misch

F = lambda *c: np.array(c, np.float32)
GRUND = dict(px=1536, meer=0.02, land=1.0, berge=1.0, wolken=0.50, form=2.1,
             tief=F(.012, .055, .15), flach=F(.05, .27, .36), sand=F(.52, .45, .30), gras=F(.20, .29, .09), wald=F(.045, .115, .045),
             steppe=F(.36, .34, .17), fels=F(.27, .245, .225), schnee=F(.88, .91, .96), schneehoehe=.60, trocken=0.0, feucht=.12)
WELTEN = {
    "furtwacht": dict(px=2560, saat=11, land=1.18, wolken=.50, fluss=1),
    "perlgrund": dict(px=2048, saat=23, meer=.17, land=.75, berge=.55, form=3.6, wolken=.42, tief=F(.01, .13, .23), flach=F(.10, .52, .53), sand=F(.74, .66, .47),
                      gras=F(.22, .36, .12), wald=F(.07, .20, .07), schneehoehe=2),
    "glutpfad": dict(px=2048, saat=31, land=1.25, berge=1.25, form=2.4, wolken=.34, tief=F(.75, .10, .01), flach=F(1.0, .30, .03), sand=F(.16, .07, .05), gras=F(.075, .068, .072),
                     wald=F(.05, .045, .05), steppe=F(.12, .10, .10), fels=F(.10, .085, .085), schneehoehe=2, glut=1),
    "stillwinkel": dict(saat=47, land=1.05, berge=.6, gras=F(.26, .38, .14), wald=F(.08, .20, .08), wolken=.46),
    "kahle_hoehe": dict(saat=53, meer=-9, land=1.4, berge=1.5, gras=F(.30, .30, .29), wald=F(.21, .21, .215), steppe=F(.38, .37, .35), sand=F(.33, .32, .31),
                        fels=F(.24, .24, .26), schneehoehe=.52, wolken=.36),
    "spiegelmoor": dict(saat=61, meer=.05, land=.95, berge=.6, tief=F(.07, .035, .17), flach=F(.25, .17, .40), sand=F(.23, .18, .20), gras=F(.19, .16, .20), wald=F(.085, .065, .12),
                        steppe=F(.29, .23, .29), schneehoehe=2, wolken=.50),
    "hochhorst": dict(saat=72, land=1.0, berge=1.7, gras=F(.33, .35, .17), wald=F(.12, .19, .08), steppe=F(.47, .42, .26), fels=F(.40, .36, .31), schneehoehe=.50, wolken=.46),
    "nebeltal": dict(saat=83, land=1.12, berge=1.0, gras=F(.13, .23, .13), wald=F(.035, .10, .06), wolken=.66),
}


def weich(a, r):
    """Gauss ueber FFT."""
    h, w = a.shape
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), a.shape).astype(np.float32)


def malen(auftrag):
    ordner, name, teil = auftrag
    k = {**GRUND, **WELTEN[name]}
    n = int(k["px"] * teil); R = Rauschen(k["saat"])
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1) * 2 - 1
    r = np.hypot(x, y); f = k["form"]
    qx = R.fbm(x * 1.3, y * 1.3, 4, versatz=5); qy = R.fbm(x * 1.3, y * 1.3, 4, versatz=17)
    X, Y = x * f + qx * .6, y * f + qy * .6
    erde = R.fbm(X, Y, 9, .53, 2)
    # Zum Rand hin Meer; nur wenige Landzungen reichen bis an die Kante.
    h = erde * .62 + .26 * k["land"] - stufe(.52, 1.0, r + .16 * qx) * .62 * (1 if k["meer"] > -5 else .3)
    kette = stufe(-.12, .30, R.fbm(X * .8 + 9, Y * .8, 3, versatz=40))
    grat = R.grate(X * 2.1, Y * 2.1, 8, .55, 60)
    land = stufe(k["meer"], k["meer"] + .20, h)
    berg = grat * kette * land * k["berge"]
    hoehe = np.where(h > k["meer"], (h - max(k["meer"], -.35)).clip(0) * .30 + berg * .85, 0)
    wasser = (h <= k["meer"]).astype(np.float32)
    if k.get("fluss"):
        # Fluesse: Adern des Rauschens, nur in der Ebene.
        for sk, br, v in ((1.5, .010, 80), (2.6, .006, 95)):
            ader = np.abs(R.fbm(X * sk, Y * sk, 5, .45, v))
            bett = (1 - stufe(br * .6, br * 1.5, ader)) * (1 - stufe(.20, .34, berg)) * land
            wasser = np.maximum(wasser, bett); hoehe = hoehe * (1 - bett * .6)
    # Farben: Feuchte trennt Wald, Wiese und Steppe, Hoehe und Steilheit Fels und Schnee.
    feucht = R.fbm(X * 1.7 + 30, Y * 1.7, 7, .55, 110) + k["feucht"]
    fein = R.fbm(x * 46, y * 46, 5, .6, 130)
    farbe = misch(k["steppe"], k["gras"], stufe(-.35, .05, feucht + fein * .12))
    farbe = misch(farbe, np.broadcast_to(k["wald"], farbe.shape), stufe(.10, .24, feucht + fein * .22) * (1 - stufe(.40, .62, hoehe)))
    farbe = farbe * (1 + .30 * fein + .16 * R.fbm(X * 6, Y * 6, 4, versatz=150))[..., None]
    farbe = misch(farbe, k["fels"] * (1 + .5 * fein)[..., None], stufe(.27, .44, berg + fein * .05))
    farbe = misch(farbe, np.broadcast_to(k["schnee"], farbe.shape), stufe(k["schneehoehe"] - .10, k["schneehoehe"] + .03, hoehe + fein * .07))
    kueste = (1 - stufe(.006, .030, h - k["meer"])) * (1 - wasser)
    farbe = misch(farbe, np.broadcast_to(k["sand"], farbe.shape), kueste * .85)
    seicht = stufe(-.17, .0, h - k["meer"] + fein * .02)
    meer = misch(np.broadcast_to(k["tief"], farbe.shape), k["flach"], seicht ** 2.2)
    farbe = misch(farbe, meer, wasser)
    if k.get("glut"):
        riss = np.abs(R.fbm(X * 3.2, Y * 3.2, 5, .5, 170))
        glut = (1 - stufe(.004, .030, riss)) * land * stufe(-.1, .25, R.fbm(X, Y, 3, versatz=190))
        farbe = misch(farbe, k["flach"], glut); wasser = np.maximum(wasser, glut)
    # Normale aus der Hoehe
    gy, gx = np.gradient(hoehe * n * .5 * .115)
    lae = np.sqrt(gx * gx + gy * gy + 1)
    # Wolken: verwirbelt, mit ein paar grossen Wirbeln.
    cx, cy = x.copy(), y.copy()
    for i in range(5):
        a, ab = R.r.random() * 6.28, R.r.random() ** .5 * .8
        px, py = np.cos(a) * ab, np.sin(a) * ab
        dx, dy = cx - px, cy - py
        d = np.hypot(dx, dy); w = (3.4 if i < 2 else 1.6) * np.exp(-(d / (.20 + .14 * R.r.random())) ** 2) * (1 if R.r.random() > .3 else -1)
        cx, cy = px + dx * np.cos(w) - dy * np.sin(w), py + dx * np.sin(w) + dy * np.cos(w)
    wx, wy = R.fbm(cx * 2.2, cy * 2.2, 5, versatz=200), R.fbm(cx * 2.2, cy * 2.2, 5, versatz=210)
    dichte = R.fbm(cx * 2.6 + wx * .9, cy * 3.4 + wy * .9, 9, .57, 220) + .55 * R.fbm(cx * 1.2, cy * 1.2, 3, versatz=240)
    schwelle = np.quantile(dichte[r < 1], 1 - k["wolken"])
    tief = stufe(schwelle - .10, schwelle + .55, dichte) ** .8
    hoch = stufe(.05, .75, R.fbm(cx * 1.6 + wx * 1.6, cy * 7 + wy * 1.6, 8, .6, 260) + .1)
    rand = (1 - stufe(.90, 1.0, r + .05 * wx))
    P = lambda *kan: np.clip(np.stack(kan, -1) * 255 + .5, 0, 255).astype(np.uint8)
    srgb = lambda a: np.clip(a, 0, 1) ** (1 / 2.2)
    Image.fromarray(P(*np.moveaxis(srgb(farbe), -1, 0), wasser)).save(os.path.join(ordner, name + "_farbe.png"), compress_level=1)
    Image.fromarray(P(-gx / lae * .5 + .5, -gy / lae * .5 + .5, np.clip(hoehe, 0, 1))).save(os.path.join(ordner, name + "_form.png"), compress_level=1)
    Image.fromarray(P(tief * rand, hoch * rand, weich(tief, n * .012) * rand)).save(os.path.join(ordner, name + "_wolken.png"), compress_level=1)
    return name, float((wasser > .5)[r < 1].mean())


if __name__ == "__main__":
    ordner = sys.argv[1]; os.makedirs(ordner, exist_ok=True)
    namen = sys.argv[2].split(",") if len(sys.argv) > 2 else list(WELTEN)
    teil = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
    with Pool(8) as pool:
        for e in pool.imap_unordered(malen, [(ordner, n, teil) for n in namen]):
            print("%s Wasser %.2f" % e)
