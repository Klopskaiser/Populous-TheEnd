"""Trailer Nr. 7: der Strand von Perlgrund: Gelaende der Bucht und die Muster fuer Sand, Schaum und Kaustik. Masse der Buehne aus strand.py.

    python strand_bauen.py <karten> [spur | muster | land]       (alles rund 90 s, "spur" 3 s; ohne Angabe alles)

Achsen wie in Godot, Meter: Meer bei -x, Land bei +x, Wasserspiegel y = 0. Schreibt
  strand_buehne.bin (float32, 2048 x 2048 auf 160 m, Mitte 0,0), strand_fern.bin (dasselbe auf 2560 m),
  strand_spur.bin (float32 x 2: Abstand zur Schleifspur in m, Zeit des Aufsetzens in s; Rechteck SPUR),
  strand_schaum.png (r Netz aus Blasen, g feiner Schaum, b weiches Rauschen), strand_kaustik.png, strand_wellen.png (Steigung), strand_korn.png (r Koerner, g Rippeln, b Flecken).
"""
import json
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
import strand as S
from rauschen import Rauschen, stufe

N, NAH, FERN = 2048, 160.0, 2560.0
SPUR = (-6.0, -6.0, 8.0, 12.0, 640, 960)       # x0, z0, Breite, Tiefe, Bildpunkte
# Umriss des Lands: Kuestenlinie von vorn nach hinten, die Landzunge biegt bei z < -40 nach -x
KUESTE = [(90, 1400), (60, 600), (22, 300), (6, 120), (0, 60), (0, 20), (0, -10), (0, -34), (-3, -62), (-13, -96), (-34, -134), (-70, -168), (-112, -190), (-150, -196),
          (-176, -206), (-172, -228), (-138, -246), (-96, -268), (-66, -310), (-46, -390), (-70, -520), (-30, -700), (-60, -1300), (1400, -1300), (1400, 1400)]
# Felskegel: x, z, Hoehe, Halbmesser
KEGEL = [(-146, -214, 26, 19), (-118, -222, 34, 24), (-84, -226, 20, 24), (-40, -232, 26, 34), (26, -330, 52, 50), (92, -430, 82, 66), (150, -300, 36, 60), (190, -480, 112, 92),
         (255, -265, 50, 70), (340, -370, 104, 95), (300, -150, 38, 66), (430, -215, 92, 90), (380, -40, 40, 84), (540, -90, 112, 110), (110, -660, 135, 120), (440, 90, 70, 95)]
INSELN = [(-760, -360, 120, 74), (-640, -900, 170, 130), (-980, -560, 150, 105)]
BANK = (-74.0, -104.0, 34.0, 9.0, -0.62)       # Sandbank vor der Landzunge: x, z, halbe Laenge, halbe Breite, Drehung
TEMPEL = [(15.5, -31.0, 9.0), (36.0, -15.5, 10.0)]     # eingeebnete Plaetze: x, z, Halbmesser (Orte wie HAEUSER in strand.gd)


def umriss():
    p = np.array(KUESTE, float)
    aus = []
    q = np.vstack([p[-1:], p, p[:2]])
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        t = np.linspace(0, 1, 16, endpoint=False)[:, None]
        if np.hypot(*(c - b)) > 500:
            aus.append(b + (c - b) * t)
        else:
            aus.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(aus)


def landabstand():
    """Vorzeichenbehafteter Abstand zur Kueste (Land +) auf einem Gitter von 5 m, 2560 m breit."""
    n = 512
    g = ((np.arange(n) + .5) / n - .5) * FERN
    x, z = np.meshgrid(g, g)
    u = umriss()
    maske = Image.new("L", (n * 4, n * 4))
    ImageDraw.Draw(maske).polygon([((a / FERN + .5) * n * 4, (b / FERN + .5) * n * 4) for a, b in u], fill=1)
    innen = np.asarray(maske)[2::4, 2::4] > 0
    best = np.full(x.shape, 1e9)
    for a, b in zip(u, np.roll(u, -1, 0)):
        v = b - a
        t = np.clip(((x - a[0]) * v[0] + (z - a[1]) * v[1]) / max(v @ v, 1e-9), 0, 1)
        best = np.minimum(best, (x - a[0] - t * v[0]) ** 2 + (z - a[1] - t * v[1]) ** 2)
    return np.where(innen, 1, -1) * np.sqrt(best)


def hol(k, x, z, breit=FERN):
    n = k.shape[0]
    u, v = np.clip((x / breit + .5) * n - .5, 0, n - 1.001), np.clip((z / breit + .5) * n - .5, 0, n - 1.001)
    i, j = u.astype(int), v.astype(int)
    fu, fv = u - i, v - j
    return (k[j, i] * (1 - fu) + k[j, i + 1] * fu) * (1 - fv) + (k[j + 1, i] * (1 - fu) + k[j + 1, i + 1] * fu) * fv


def gelaende(x, z, sdf, R, fein):
    """Hoehe; auf der Buehne genau strand.hoehe() bis auf Rippeln unter 1 cm."""
    buehne = (1 - stufe(20, 30, np.abs(x))) * (1 - stufe(26, 40, np.abs(z)))
    nah_z = 1 - stufe(30, 62, np.abs(z))
    d = hol(sdf, x, z)
    rand = stufe(30, 90, np.abs(z))
    d = d + rand * (5 * R.fbm(x / 34, z / 34, 4, versatz=3) + 1.5 * R.fbm(x / 9, z / 9, 3, versatz=8))
    d = d * (1 - nah_z) + (x - S.ufer(z)) * nah_z
    h = S._pchip(S._D, S._H, d)
    frei = 1 - buehne
    # Meer: tuerkise Lagune, Sandbank, Riff, dahinter tief
    see = stufe(-14, -30, d)
    h = h + frei * see * .55 * R.fbm(x / 21, z / 21, 4, versatz=12)
    c, s = np.cos(BANK[4]), np.sin(BANK[4])
    a, b = (x - BANK[0]) * c + (z - BANK[1]) * s, -(x - BANK[0]) * s + (z - BANK[1]) * c
    b = b + 5 * np.sin(a / 19) + 2.5 * R.fbm(x / 13, z / 13, 3, versatz=31)
    h = np.maximum(h, .42 - 1.5 * ((a / BANK[2]) ** 2 + (b / BANK[3]) ** 2) ** .75 - 6 * stufe(1.5, 4, np.hypot(a / BANK[2], b / BANK[3])))
    riff = -(np.abs(d + 150 + 16 * R.fbm(x / 90, z / 90, 3, versatz=17)) / 11) ** 2
    h = np.maximum(h, np.where(d < -100, -.45 + riff * .6 + .5 * R.fbm(x / 7, z / 7, 4, versatz=19), -99))
    h = h - 16 * stufe(-168, -260, d)
    # Land: Duenen, Hain, gruene Huegel, Felskegel
    land = stufe(14, 40, d) * frei
    h = h + land * (.75 * R.fbm(x / 17, z / 17, 4, versatz=22) + .5)
    fern = stufe(55, 330, d)
    h = h + fern * (3 + 30 * R.grate(x / 260 + 4, z / 260, 7, .46, 24) ** 1.25)
    rau = R.fbm(x / 60, z / 60, 5, versatz=40)
    for i, (a, b, hoch, breit) in enumerate(KEGEL):
        w = np.arctan2(z - b, x - a)
        r = np.hypot(x - a, z - b) / breit * (1 + .22 * R.fbm(np.cos(w) * 1.7 + i * 9, np.sin(w) * 1.7, 4, versatz=50) + .16 * rau)
        h = h + hoch * np.exp(-np.abs(r) ** 2.3 * 1.25) * (1 + .22 * rau) * stufe(-6, 10, d) * frei
    for i, (a, b, breit, hoch) in enumerate(INSELN):
        w = np.arctan2(z - b, x - a)
        r = np.hypot(x - a, z - b) / breit * (1 + .3 * R.fbm(np.cos(w) * 1.6 + i * 9, np.sin(w) * 1.6, 4, versatz=60) + .2 * rau)
        h = np.maximum(h, hoch * (np.exp(-r ** 2 * 1.6) * 1.25 - .28) * (1 + .3 * rau))
    for a, b, r in TEMPEL:
        platz = (1 - stufe(r * .75, r * 1.5, np.hypot(x - a, z - b))) * frei
        h = h + (hol_eins(a, b) + .15 - h) * platz
    if fein:
        trocken = stufe(1.2, 4, d)
        wind = R.fbm(x / 1.9, z / 1.9, 3, versatz=70)
        h = h + trocken * (.0036 * np.sin((x * .35 + z) * 2 * np.pi / .34 + 3.2 * wind) + .004 * wind) + .003 * R.fbm(x / .8, z / .8, 3, versatz=75)
        h = h + frei * trocken * .10 * R.fbm(x / 4.5, z / 4.5, 4, versatz=78)
    return h


def hol_eins(a, b):
    return float(S._pchip(S._D, S._H, np.array([a]))[0]) + .5


def zellen(n, k, saat):
    """Abstand zum naechsten und zweitnaechsten Punkt, kachelbar."""
    r = np.random.default_rng(saat).random((k, k, 2))
    c = (np.arange(n) + .5) / n * k
    i = c.astype(int)
    f = c - i
    a, b = np.full((n, n), 9.), np.full((n, n), 9.)
    for q in (-1, 0, 1):
        for p in (-1, 0, 1):
            pk = r[np.ix_((i + q) % k, (i + p) % k)]
            d = np.sqrt((pk[..., 0] + p - f[None, :]) ** 2 + (pk[..., 1] + q - f[:, None]) ** 2)
            b = np.where(d < a, a, np.minimum(b, d))
            a = np.minimum(a, d)
    return a, b


def kachel(n, k, saat, okt=5, rau=.55):
    """Weiches Rauschen, kachelbar, 0..1."""
    s = 0
    for o in range(okt):
        m = k * 2 ** o
        r = np.random.default_rng(saat + o).random((m, m))
        c = (np.arange(n) + .5) / n * m
        i = c.astype(int)
        f = c - i
        f = f * f * (3 - 2 * f)
        q = r[:, i % m] * (1 - f) + r[:, (i + 1) % m] * f
        s = s + rau ** o * (q[i % m] * (1 - f[:, None]) + q[(i + 1) % m] * f[:, None])
    lo, hi = np.percentile(s, (.5, 99.5))
    return np.clip((s - lo) / (hi - lo), 0, 1)


def verzerrt(bild, saat, kraft):
    n = bild.shape[0]
    j, i = np.mgrid[0:n, 0:n]
    a, b = (kachel(n, 6, saat + q) - .5 for q in (0, 40))
    u, v = (i + a * kraft * n) % n, (j + b * kraft * n) % n
    p, q = u.astype(int), v.astype(int)
    fu, fv = u - p, v - q
    g = lambda jj, ii: bild[jj % n, ii % n]  # noqa: E731
    return (g(q, p) * (1 - fu) + g(q, p + 1) * fu) * (1 - fv) + (g(q + 1, p) * (1 - fu) + g(q + 1, p + 1) * fu) * fv


def schaum(ordner):
    n = 1024
    netz = np.zeros((n, n))
    for k, saat, kraft in ((9, 1, 1.0), (21, 2, .8), (46, 3, .6)):
        a, b = zellen(n, k, saat)
        netz = np.maximum(netz, kraft * (1 - stufe(.02, .30, b - a)))
    netz = verzerrt(netz, 11, .05)
    a, _ = zellen(n, 90, 5)
    fein = np.clip(.65 * (1 - a) + .5 * kachel(n, 12, 21) - .1, 0, 1)
    Image.fromarray((np.stack([netz, fein, kachel(n, 5, 31)], -1) * 255).astype(np.uint8)).save(ordner + "/strand_schaum.png")


def kaustik(ordner):
    """Licht faellt durch eine kachelbare Wellenflaeche und sammelt sich auf dem Grund."""
    n, m = 512, 2048
    r = np.random.default_rng(8)
    g = (np.arange(m) + .5) / m
    x, y = np.meshgrid(g, g)
    dx = dy = 0
    for _ in range(34):
        kx, ky = r.integers(-9, 10, 2)
        k = np.hypot(kx, ky)
        if k < 2.5:
            continue
        w = np.cos(2 * np.pi * (kx * x + ky * y) + r.random() * 6.28) * .030 / k ** 1.25
        dx, dy = dx + w * kx, dy + w * ky
    u, v = ((x + dx * .42) % 1 * n).astype(int) % n, ((y + dy * .42) % 1 * n).astype(int) % n
    b = np.bincount((v * n + u).ravel(), minlength=n * n).reshape(n, n) / (m / n) ** 2
    b = (b + np.roll(b, 1, 0) + np.roll(b, 1, 1) + np.roll(b, (1, 1), (0, 1))) / 4
    Image.fromarray((np.clip(b / 5, 0, 1) ** .6 * 255).astype(np.uint8)).save(ordner + "/strand_kaustik.png")


def korn(ordner):
    n = 1024
    r = np.random.default_rng(3)
    k = r.random((n, n))
    k = (k + np.roll(k, 1, 0) + np.roll(k, 1, 1) + np.roll(k, (1, 1), (0, 1))) / 4
    k = np.clip((k - .5) * 1.6 + .5 + .35 * (kachel(n, 64, 7, 3) - .5), 0, 1)
    g = (np.arange(n) + .5) / n
    x, y = np.meshgrid(g, g)
    w = kachel(n, 4, 50) - .5
    rippel = .5 + .5 * np.sin(2 * np.pi * (y * 13 + 2 * x) + w * 9)
    rippel = np.clip(rippel * (.55 + .9 * kachel(n, 5, 60)), 0, 1)
    Image.fromarray((np.stack([k, rippel, kachel(n, 6, 70)], -1) * 255).astype(np.uint8)).save(ordner + "/strand_korn.png")


def wellen(ordner):
    """Steigung kleiner Wellen (r nach x, g nach z), aus einem kachelbaren Spektrum."""
    n = 1024
    r = np.random.default_rng(41)
    kx, ky = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)
    k = np.hypot(kx, ky)
    a = np.where((k > 2.5) & (k < 160), 1 / np.maximum(k, 1) ** 2.1, 0) * (.35 + (kx / np.maximum(k, 1e-9)) ** 2)
    f = a * np.exp(2j * np.pi * r.random((n, n))) * r.rayleigh(1, (n, n))
    g = [np.real(np.fft.ifft2(f * 1j * q)) for q in (kx, ky)]
    m = np.std(g)
    Image.fromarray((np.clip(np.stack([g[0] / m, g[1] / m, 0 * g[0]], -1) / 7 + .5, 0, 1) * 255 + .5).astype(np.uint8)).save(ordner + "/strand_wellen.png")


def spur(ordner):
    """Abstand jedes Punkts zur Kurve, auf der ihr Schwanz aufliegt, und wann er dort zuletzt lag."""
    x0, z0, b, t, nx, nz = SPUR
    x, z = np.meshgrid(x0 + (np.arange(nx) + .5) / nx * b, z0 + (np.arange(nz) + .5) / nz * t)
    pfad = ordner + "/lamia_spur.json"
    punkte, zeiten = None, None
    if os.path.exists(pfad):
        punkte, zeiten = spur_lesen(json.load(open(pfad)))
    if punkte is None:
        s = np.arange(-3.4, S.strecke(9.0) - .55, .03)
        mitte, richt = zip(*[S.ort(v) for v in s])
        aus = .17 * np.sin(2 * np.pi * s / 1.15)
        punkte = np.array(mitte) + np.array([(-r[1], r[0]) for r in richt]) * aus[:, None]
        zt = np.linspace(0, 9, 217)
        zeiten = np.interp(s, [S.strecke(v) - 3.4 for v in zt], zt, left=-1, right=99)
        print("Spur: Ersatz (lamia_spur.json fehlt)")
    best, wann = np.full(x.shape, 9., np.float32), np.full(x.shape, 99., np.float32)
    for a, c, ta, tc in zip(punkte, punkte[1:], zeiten, zeiten[1:]):
        i0, i1 = sorted(((min(a[0], c[0]) - .6 - x0) / b * nx, (max(a[0], c[0]) + .6 - x0) / b * nx))
        j0, j1 = sorted(((min(a[1], c[1]) - .6 - z0) / t * nz, (max(a[1], c[1]) + .6 - z0) / t * nz))
        f = np.s_[max(int(j0), 0):max(int(j1), 0), max(int(i0), 0):max(int(i1), 0)]
        if best[f].size == 0:
            continue
        v = c - a
        u = np.clip(((x[f] - a[0]) * v[0] + (z[f] - a[1]) * v[1]) / max(v @ v, 1e-9), 0, 1)
        px, pz = x[f] - a[0] - u * v[0], z[f] - a[1] - u * v[1]
        d = np.hypot(px, pz)
        naeher = d < np.abs(best[f])
        best[f] = np.where(naeher, d * np.where(px * v[1] - pz * v[0] > 0, 1, -1), best[f])
        wann[f] = np.where(naeher, ta + (tc - ta) * u, wann[f])
    np.stack([best, wann], -1).astype(np.float32).tofile(ordner + "/strand_spur.bin")
    print("Spur", len(punkte), "Punkte, Zeiten", float(np.min(zeiten)), "bis", float(np.max(zeiten)))


def spur_lesen(d):
    """lamia_spur.json (film_lamia.py): Punkte der Schwanzlinie alle `schritt` m, je Bild die Bogenlaenge des Aufsetzpunkts."""
    p, auf = np.array(d["punkte"]), np.maximum.accumulate(np.array(d["auf"]))
    s = np.arange(len(p)) * d["schritt"]
    t = np.arange(len(auf)) / d["fps"]
    vor = (s - auf[0]) / max((auf[24] - auf[0]) / 1.0, .1)       # vor Bild 0 mit dem Tempo der ersten Sekunde
    _, i = np.unique(auf, return_index=True)
    zeit = np.where(s < auf[0], vor, np.interp(s, auf[i], t[i], right=99))
    return p, zeit


if __name__ == "__main__":
    ordner, was = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "alles"
    if was in ("spur", "alles"):
        spur(ordner)
    if was in ("muster", "alles"):
        schaum(ordner), kaustik(ordner), korn(ordner), wellen(ordner)
    if was not in ("land", "alles"):
        sys.exit()
    R = Rauschen(23)
    sdf = landabstand()
    for name, breit, fein in (("buehne", NAH, True), ("fern", FERN, False)):
        g = ((np.arange(N) + .5) / N - .5) * breit
        h = np.empty((N, N), np.float32)
        for j in range(0, N, 256):
            x, z = np.meshgrid(g, g[j:j + 256])
            h[j:j + 256] = gelaende(x, z, sdf, R, fein)
            if fein:
                innen = (np.abs(x) < 20) & (np.abs(z) < 25)
                if innen.any():
                    print("Buehne, groesste Abweichung", np.abs(h[j:j + 256] - S.hoehe(x, z))[innen].max())
        h.tofile(ordner + "/strand_%s.bin" % name)
        print(name, h.min(), h.max())
    print("fertig")
