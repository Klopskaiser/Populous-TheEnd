# -*- coding: utf-8 -*-
"""Beine der Harpie im Kampagnenmenue (seit 2026-12-23, geladen von harpie_fein.py).

Nutzervorgabe 2026-12-23 mit Vorlagenbild: Vogelbeine wie dort, drei Krallenzehen nach vorn, hinten kein
Stuetzglied; das Gewicht liegt darum immer auf dem Ballen (Haltung in menue_clips.vogelbein).

Ein Netz aus einem Abstandsfeld: schlanker Schenkel, Kniescheibe, Wade, knochiges Sprunggelenk, langer Lauf,
Ballen und drei gegliederte Zehen. Die Schuppen sind Zellen um einzelne Keimpunkte (keime()): grosse
unregelmaessige Platten am Schenkel, eine Platte auf dem Knie, Netz an der Wade, Querschilde auf Lauf und
Zehen. Jede Zelle hat eigenen Ton, eine dunkle Fuge und ist leicht gewoelbt; am Schenkel endet die Haut
zellenweise. Je Zehe zwei Knochen (zeh1a, zeh1b ..), damit sie sich in der Luft einrollt.

Alle Masse in der Bauhoehe von harpie.py (Boden bei z = GRUND)."""
import math

import bmesh
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

import frau as F
import harpie as H
from frau import V, X, Y, Z, ei, kegel, st, weich_min, weich_max

E = None
OBEN = 0.800                # darueber bleibt der alte Koerper (Becken, unter den Shorts)
SCHUPPEN_AB = 0.752         # bis hier reicht die Vogelhaut, zellenweise ausgefranst
HU, KN, KC, BA = H.HUEFTE, H.KNIE, H.HOCKE, H.fuss_lage(1)[0](*H.BALLEN)
L, _DREH = H.fuss_lage(1)
AB = Vector((0, 0, H.GRUND))

# Zehen: (Faecher in Grad, Laenge ohne Kralle, Kralle)
ZEHEN = [(-27.0, 0.154, 0.066), (0.0, 0.188, 0.074), (27.0, 0.154, 0.066)]
GLIED = (0.0, 0.40, 0.72, 1.0)          # Gelenke laengs der Zehe
FARBEN = {'grund': '#C9A263', 'hell': '#DDBB7F', 'tief': '#A87F45', 'fuge': '#5E4122', 'sohle': '#B08C5A'}

# (Lage, halbe Breite, halbe Tiefe, Versatz y): 0 Huefte, 1 Knie, 2 Sprunggelenk, 3 Ballen
FORM = [(0.00, 0.0840, 0.0960, 0.000), (0.25, 0.0850, 0.0960, 0.000), (0.45, 0.0760, 0.0850, -0.002), (0.65, 0.0640, 0.0700, -0.003),
        (0.85, 0.0510, 0.0560, -0.003), (1.00, 0.0455, 0.0510, -0.002), (1.14, 0.0455, 0.0530, 0.006), (1.32, 0.0475, 0.0570, 0.013),
        (1.52, 0.0395, 0.0470, 0.010), (1.74, 0.0285, 0.0320, 0.004), (1.90, 0.0265, 0.0300, 0.002), (2.00, 0.0290, 0.0330, 0.002),
        (2.15, 0.0265, 0.0290, 0.000), (2.45, 0.0250, 0.0265, 0.000), (2.75, 0.0300, 0.0275, 0.000), (3.00, 0.0390, 0.0300, 0.000)]


def achse(u):
    p = (HU, KN, KC, BA)
    i = min(int(max(u, 0.0)), 2)
    return p[i].lerp(p[i + 1], u - i)


def zehe_punkt(i, t):
    """Mittellinie der Zehe i, t = 0 Wurzel .. 1 Spitze: sie steigt vom Ballen leicht an und legt sich ab."""
    grad, lang, _ = ZEHEN[i]
    w = math.radians(grad)
    r = V(math.sin(w), -math.cos(w), 0)
    a = V(H.BALLEN[0] + 0.024 * math.sin(w) * 1.6, H.BALLEN[1] - 0.012, 0)
    hoch = float(np.interp(t, (0.0, 0.18, 0.40, 0.56, 0.72, 0.88, 1.0), (0.036, 0.038, 0.0325, 0.0270, 0.0250, 0.0210, 0.0185)))
    return L(*(a + r * lang * t + Z * hoch))


def zehe_dicke(t):
    """Gelenke dicker als die Glieder dazwischen."""
    r = float(np.interp(t, (0.0, 0.5, 1.0), (0.0250, 0.0215, 0.0170)))
    return r * (1.0 + 0.10 * math.cos(2 * math.pi * float(np.interp(t, GLIED, (0, 1, 2, 3)))))


def _pfad(p, punkte_):
    d = None
    for (a, ra), (b, rb) in zip(punkte_, punkte_[1:]):
        k = kegel(p, a, b, ra, rb)
        d = k if d is None else np.minimum(d, k)
    return d


def bein_feld(p):
    x, y, z = p
    us = np.linspace(0.0, 3.0, 46)
    d = np.full(x.shape, 9.0, dtype=np.float32)
    form = np.array(FORM)
    # Schlauch laengs der Knochen, Querschnitt elliptisch (Breite / Tiefe)
    for a, b in zip(us, us[1:]):
        A, B_ = achse(a), achse(b)
        rx = (np.interp(a, form[:, 0], form[:, 1]), np.interp(b, form[:, 0], form[:, 1]))
        ry = (np.interp(a, form[:, 0], form[:, 2]), np.interp(b, form[:, 0], form[:, 2]))
        A = A + V(0, np.interp(a, form[:, 0], form[:, 3]), 0)
        B_ = B_ + V(0, np.interp(b, form[:, 0], form[:, 3]), 0)
        nah = np.abs(z - (A.z + B_.z) / 2) < 0.14
        if not nah.any():
            continue
        q = [c[nah] for c in p]
        ab = B_ - A
        t = np.clip(sum((q[i] - A[i]) * ab[i] for i in range(3)) / ab.length_squared, 0, 1)
        r = [q[i] - A[i] - ab[i] * t for i in range(3)]
        bx, by = rx[0] + (rx[1] - rx[0]) * t, ry[0] + (ry[1] - ry[0]) * t
        tief2 = r[1] ** 2 + r[2] ** 2
        g = np.sqrt((r[0] / bx) ** 2 + tief2 / by ** 2) + 1e-6
        dd = d[nah]
        d[nah] = np.minimum(dd, (g - 1) * np.minimum(bx, by))
    s = 0.012
    d = weich_min(d, ei(p, HU.lerp(KN, 0.40) + V(0.004, -0.046, 0), (0.052, 0.046, 0.150)), s)          # Strecker
    d = weich_min(d, ei(p, HU.lerp(KN, 0.30) + V(0.030, 0.000, 0), (0.048, 0.066, 0.165)), 0.035)         # aussen
    d = weich_min(d, ei(p, HU.lerp(KN, 0.44) + V(0.000, 0.034, 0), (0.050, 0.044, 0.190)), 0.040)         # Beuger
    d = weich_min(d, ei(p, HU.lerp(KN, 0.80) + V(-0.022, -0.026, 0), (0.024, 0.026, 0.045)), 0.02)       # innen ueber dem Knie
    d = weich_min(d, ei(p, KN + V(0.000, -0.040, 0.004), (0.0300, 0.0215, 0.0370)), 0.010)               # Kniescheibe
    d = weich_min(d, kegel(p, KN + V(0, -0.038, -0.026), KN + V(0.002, -0.016, -0.110), 0.0140, 0.0100), 0.022)
    d = weich_min(d, ei(p, KN.lerp(KC, 0.33) + V(0.012, 0.030, 0), (0.030, 0.031, 0.100)), 0.032)        # Wade
    d = weich_min(d, ei(p, KN.lerp(KC, 0.36) + V(-0.014, 0.028, 0), (0.028, 0.029, 0.092)), 0.032)
    ferse = KC + V(0, 0.030, 0.012)
    d = weich_min(d, kegel(p, KN.lerp(KC, 0.55) + V(0, 0.040, 0), ferse, 0.0120, 0.0120), 0.016)         # Sehne
    d = weich_min(d, ei(p, ferse, (0.0190, 0.0170, 0.0230)), 0.012)                                      # Fersenecke
    for q in (1, -1):
        d = weich_min(d, ei(p, KC + V(0.0230 * q, -0.002, 0.000), (0.0110, 0.0170, 0.0170)), 0.010)      # Knoechel
    d = weich_min(d, kegel(p, ferse - Z * 0.012, KC.lerp(BA, 0.62) + V(0, 0.022, -0.004), 0.0125, 0.0110), 0.012)
    # Ballen: breites Polster unter dem Zehengrund, dahinter nichts
    d = weich_min(d, ei(p, L(0, H.BALLEN[1] - 0.002, 0.0320), (0.0465, 0.0470, 0.0350)), 0.014)
    d = weich_min(d, ei(p, L(0, H.BALLEN[1] + 0.004, 0.0170), (0.0370, 0.0360, 0.0185)), 0.008)
    zehen = None
    for i in range(3):
        ts = np.linspace(0, 1, 19)
        k = _pfad(p, [(zehe_punkt(i, t), zehe_dicke(t)) for t in ts])
        for t, r in ((0.40, 0.0185), (0.72, 0.0170), (0.95, 0.0155)):                                     # Polster unter den Gelenken
            c = zehe_punkt(i, t)
            k = weich_min(k, ei(p, V(c.x, c.y, AB.z + r * 0.80), (r * 1.12, r * 1.25, r * 0.86)), 0.005)
        zehen = k if zehen is None else weich_min(zehen, k, 0.006)
    d = weich_min(d, zehen, 0.010)
    return np.maximum(d, AB.z - z)                                                                       # flach am Boden


# =============================================================================
# Schuppen
# =============================================================================

def keime(rng):
    """Keimpunkte der Schuppen: (Ort, Groesse, Richtung nach unten, Art). Art 0 = Platte, 1 = Querschild, 2 = Sohle."""
    aus = []
    form = np.array(FORM)

    def ring(u, weite, art=0, versatz=0.0, streu=0.22, vorn=None):
        a, b = achse(max(0.0, u - 0.01)), achse(min(3.0, u + 0.01))
        t = (b - a).normalized()
        q = X.cross(t).normalized()                  # nach vorn oder hinten
        if q.y > 0:
            q = -q
        rx, ry, dy = (float(np.interp(u, form[:, 0], form[:, k])) for k in (1, 2, 3))
        c = achse(u) + V(0, dy, 0)
        umfang = 2 * math.pi * math.sqrt((rx * rx + ry * ry) / 2)
        if vorn:                                     # ein breites Schild vorn, kleine Schuppen hinten herum
            aus.append((c + q * ry, weite, t, 1))
            n = max(3, int(round((umfang * (1 - vorn)) / weite)))
            winkel = [math.pi * vorn + (2 * math.pi * (1 - vorn)) * (k + 0.5) / n for k in range(n)]
        else:
            n = max(5, int(round(umfang / weite)))
            winkel = [2 * math.pi * (k + versatz) / n for k in range(n)]
        for w in winkel:
            w += rng.uniform(-streu, streu) * weite / max(rx, ry)
            r = X * math.sin(w) * rx + q * math.cos(w) * ry + t * rng.uniform(-streu, streu) * weite
            aus.append((c + r, weite, t, 0))
    # Schenkel: grosse unregelmaessige Platten, zum Knie hin kleiner
    lang = [(KN - HU).length, (KC - KN).length, (BA - KC).length]
    u, k = 0.18, 0
    while u < 3.0:
        i = int(u)
        weite = float(np.interp(u, (0.2, 0.6, 0.86, 1.0, 1.15, 1.4, 1.75, 1.95, 2.05, 3.0),
                                (0.050, 0.043, 0.030, 0.026, 0.027, 0.030, 0.023, 0.019, 0.0165, 0.0165)))
        knie, lauf = 0.90 < u < 1.10, u > 2.06
        if u > 1.74:
            ring(u, weite, vorn=0.40, streu=0.08)
        else:
            ring(u, weite, versatz=0.5 * (k % 2) + 0.13 * math.sin(k * 2.3), streu=0.10 if knie else 0.24)
        u += weite * (0.92 if u < 1.74 else 0.80 if not lauf else 0.86) / lang[i]
        k += 1
    knie = KN + V(0, -0.0600, 0.004)                 # auf dem Knie eine grosse Platte
    aus = [a for a in aus if (a[0] - knie).length > 0.030]
    aus.append((knie, 0.050, -Z, 0))
    # Ballen und Zehen: Querschilde oben, kleine Schuppen an den Seiten, Polster unten
    for i in range(3):
        n = 11
        for j in range(n):
            t = (j + 0.2) / n
            c, r = zehe_punkt(i, t), zehe_dicke(t)
            ri = (zehe_punkt(i, min(1.0, t + 0.02)) - zehe_punkt(i, max(0.0, t - 0.02))).normalized()
            quer = V(-ri.y, ri.x, 0).normalized()
            aus.append((c + Z * r, 0.013, ri, 1))
            for s in (1, -1):
                aus.append((c + quer * (s * r * 0.95) - Z * r * 0.10 + ri * 0.005, 0.011, ri, 0))
            if j % 2 == 0:
                aus.append((c - Z * r * 0.9 + ri * 0.006, 0.020, ri, 2))
    for j in range(16):
        w = 2 * math.pi * j / 16
        aus.append((L(0.040 * math.sin(w), H.BALLEN[1] + 0.041 * math.cos(w), 0.026), 0.014, -Z, 0))
        if j % 2:
            aus.append((L(0.022 * math.sin(w), H.BALLEN[1] + 0.022 * math.cos(w), 0.0), 0.014, -Z, 2))
    return aus


def schuppen(ob):
    """Faerbt und praegt die Zellen; oberhalb von SCHUPPEN_AB bleibt Haut."""
    rng = np.random.RandomState(5)
    ks = keime(rng)
    n = len(ks)
    kd = KDTree(n)
    for i, k in enumerate(ks):
        kd.insert(k[0], i)
    kd.balance()
    ort = np.array([k[0] for k in ks])
    gross = np.array([k[1] for k in ks])
    ab = np.array([k[2] for k in ks])
    art = np.array([k[3] for k in ks])
    ton, warm = rng.uniform(-1, 1, n), rng.uniform(-1, 1, n)
    ist_haut = ort[:, 2] > SCHUPPEN_AB + rng.uniform(-0.020, 0.024, n)
    co, no = F.punkte(ob)
    q = co.copy()
    q[:, 0] = np.abs(q[:, 0])
    erste, rand = np.empty(len(co), dtype=np.int64), np.empty(len(co))
    haut_rand = np.full(len(co), 9.0)
    for i, p in enumerate(q):
        nah = kd.find_n(Vector(p), 5)
        a = nah[0][1]
        erste[i] = a
        w = 9.0
        for _, b, d in nah[1:]:
            e = (d * d - nah[0][2] ** 2) / (2 * max(1e-5, np.linalg.norm(ort[b] - ort[a])))
            if ist_haut[a] and ist_haut[b]:
                continue
            w = min(w, e)
            if ist_haut[a] != ist_haut[b]:
                haut_rand[i] = min(haut_rand[i], e)
        rand[i] = w
    haut = ist_haut[erste]
    g = gross[erste]
    laengs = np.sum((q - ort[erste]) * ab[erste], axis=1) / g            # -0,5 oben .. +0,5 unten
    f = {k: F.srgb(v) for k, v in FARBEN.items()}
    c = np.tile(f['grund'], (len(co), 1))
    c = F.mische(c, f['hell'], 0.75 * np.clip(ton[erste], 0, 1) + 0.25 * (art[erste] == 1))
    c = F.mische(c, f['tief'], 0.55 * np.clip(-ton[erste], 0, 1))
    c = F.mische(c, F.srgb(FARBEN.get('warm', '#C98A4E')), 0.20 * np.clip(warm[erste], 0, 1))
    c = F.mische(c, f['tief'], 0.50 * F.st(-0.05, -0.55, laengs))         # unter der Kante der oberen Schuppe dunkler
    c = F.mische(c, f['hell'], 0.35 * F.st(0.10, 0.45, laengs))
    c = F.mische(c, f['sohle'], 0.8 * (art[erste] == 2))
    fuge = np.clip(g * 0.055, 0.0009, 0.0021)
    c = F.mische(c, f['fuge'], 0.88 * (1 - F.st(0.35, 1.5, rand / fuge)))
    # Haut
    m = F.srgb(FARBEN.get('haut', '#E6B08A'))
    h = np.tile(m, (len(co), 1))
    h = F.mische(h, f['fuge'], 0.55 * (1 - F.st(0.0, 0.0022, haut_rand)))
    c = np.where(haut[:, None], h, c)
    woelb = np.clip(g * 0.060, 0.0006, 0.0022)
    hub = np.where(haut, 0.0, woelb * F.st(0.0, 0.24, rand / g) + 0.35 * woelb * F.st(-0.2, 0.5, laengs)) - np.where(haut, 0.0, 0.0006)
    boden = co[:, 2] <= AB.z + 0.0015
    co = co + no * np.where(boden, 0.0, hub)[:, None]
    co[:, 2] = np.maximum(co[:, 2], AB.z)
    ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    ob.data.update()
    F.farbe_setzen(ob, c)
    E.log('  Beine: %d Punkte, %d Schuppen je Bein' % (len(co), n - int(ist_haut.sum())))


def netz(alt=None, h=0.0030):
    """alt: Haut des alten Koerpers; zum Becken hin geht die Form in ihn ueber."""
    def feld(p):
        d = bein_feld(p)
        z = p[2]
        if alt is None or float(z.max()) < 0.70:
            return d
        w = st(0.700, 0.786, z)
        aus = np.array(d, dtype=np.float32)
        for i in np.argwhere((w > 0) & (np.abs(d) < 0.040)):
            i = tuple(i)
            q = Vector((float(p[0][i]), float(p[1][i]), float(z[i])))
            ort, n, _, _ = alt.bvh.find_nearest(q, 0.06)
            if ort is not None:
                g = (q - ort).length
                aus[i] = d[i] * (1 - w[i]) + w[i] * (g if (q - ort).dot(n) >= 0 else -g)
        return aus
    pk, vier = F.netz_gespiegelt(feld, (0, -0.365, AB.z - 0.006), (0.245, 0.150, OBEN + 0.012), h)
    ob = F.netz_objekt('Beine', pk, vier, ['hp_haut'])
    F.beschneiden(ob, lambda c: c[:, 2] > OBEN + 0.003)
    schuppen(ob)
    return ob


# =============================================================================
# Krallen, Knochen, Gewichte
# =============================================================================

def sp(v, s):
    return V(v.x * s, v.y, v.z)


def knochen():
    """Zwei Glieder je Zehe: die Wurzel bleibt am Zehenknochen toe."""
    aus = []
    for s, e in ((1, '.L'), (-1, '.R')):
        for i in range(3):
            a, b, c = (sp(zehe_punkt(i, t), s) for t in (0.30, 0.66, 1.0))
            aus += [('zeh%da%s' % (i + 1, e), 'toe' + e, a, b), ('zeh%db%s' % (i + 1, e), 'zeh%da%s' % (i + 1, e), b, c)]
    return aus


def gewicht(co):
    """Gewichte ab dem Sprunggelenk abwaerts nach der Lage; darueber None (von der alten Haut)."""
    s, e = (1, '.L') if co.x >= 0 else (-1, '.R')
    p = sp(co, s)
    if p.z > KC.z + 0.060:
        return None
    d1, d2 = (KC - KN).normalized(), (BA - KC).normalized()
    fuss = float(st(-0.026, 0.026, (p - KC).dot((d1 + d2).normalized())))
    vorn = _DREH @ V(0, -1, 0)
    zeh = float(st(-0.018, 0.026, (p - BA).dot((d2 + vorn).normalized()))) if p.z < BA.z + 0.05 else 0.0
    if p.z < AB.z + 0.014:                       # Unterseite des Ballens bleibt liegen
        zeh = 1.0
    w = {'shin' + e: 1 - fuss, 'foot' + e: fuss * (1 - zeh), 'toe' + e: fuss * zeh}
    beste = None
    for i in range(3):
        a, b = zehe_punkt(i, 0.0), zehe_punkt(i, 1.0)
        r, l = V(p.x - a.x, p.y - a.y, 0), V(b.x - a.x, b.y - a.y, 0)
        t = r.dot(l) / l.length_squared
        quer = (r - l * max(0.0, min(1.2, t))).length
        if beste is None or quer < beste[0]:
            beste = (quer, i, t)
    _, i, t = beste
    a, b = float(st(0.20, 0.40, t)), float(st(0.57, 0.75, t))
    rest = w['toe' + e]
    w['toe' + e] = rest * (1 - a)
    w['zeh%da%s' % (i + 1, e)] = rest * a * (1 - b)
    w['zeh%db%s' % (i + 1, e)] = rest * a * b
    return {n: x for n, x in w.items() if x > 0.001}


def krallen(skelett=None):
    """Dunkle, gebogene Krallen, die aus dem letzten Zehenglied wachsen."""
    aus = []
    for s, e in ((1, '.L'), (-1, '.R')):
        bm = bmesh.new()
        gruppen = []
        for i, (grad, _, lang) in enumerate(ZEHEN):
            c = zehe_punkt(i, 0.95) + Z * 0.0045
            r = zehe_punkt(i, 1.0) - zehe_punkt(i, 0.8)
            r = V(r.x, r.y, 0).normalized()
            pk, rr = [], []
            for t, hoch, dick in ((-0.12, 0.0, 0.0122), (0.10, 0.0040, 0.0134), (0.34, 0.0068, 0.0122), (0.58, 0.0038, 0.0096), (0.80, -0.0055, 0.0060), (1.0, None, 0.0009)):
                q = c + r * (lang * t)
                q.z = AB.z + 0.0025 if hoch is None else c.z + hoch
                pk.append(sp(q, s))
                rr.append((dick * 0.82, dick * 1.10))
            vorher = len(bm.verts)
            E.glied(bm, pk, rr, sp(V(-r.y, r.x, 0), s), seg=12)
            gruppen.append(('zeh%db%s' % (i + 1, e), vorher, len(bm.verts)))
        ob = E.objekt('Krallen_Fuss' + e, bm, ['kralle'])
        if skelett is not None:
            for n, a, b in gruppen:
                ob.vertex_groups.new(name=n).add(list(range(a, b)), 1.0, 'REPLACE')
            E._binden(ob, skelett)
        aus.append(ob)
    return aus
