# -*- coding: utf-8 -*-
"""Becken und Shorts der Harpie (harpie_fein) als Abstandsfeld, seit 2026-12-25.

Vorher lag unter dem feinen Oberkoerper noch das Becken des groben Koerpers aus harpie.py: je Seite eine Kugel, daraus mit zwei
Ebenen geschnittene Shorts, die im Schritt als Zipfel herabhingen. Jetzt gehen Rumpf, Becken und Beine in einem Feld ineinander ueber
(ganz()), und die Shorts sind eine Schale um dieses Feld mit gerundeten Raendern. Alle Hoehen sind Bauhoehen (vor harpie_fein.dehnen).
"""
import bpy
import numpy as np
from mathutils.kdtree import KDTree

import frau as F
import harpie_bein as BE
from frau import _glocke, _tab, ei, kegel, st, weich_max, weich_min

E = None
# Rumpf im Becken: (z, halbe Breite, halbe Tiefe, Mitte y)
KERN = [(0.816, 0.050, 0.056, 0.006), (0.850, 0.118, 0.080, 0.008), (0.900, 0.160, 0.094, 0.010), (0.950, 0.172, 0.100, 0.012),
        (1.000, 0.154, 0.098, 0.010), (1.050, 0.139, 0.092, 0.003), (1.100, 0.120, 0.085, -0.004)]
RINNE = 0.0130              # Tiefe der Rinne unten; nach oben laeuft sie zum Kreuzbein auf ein Fuenftel aus
MULDE = 0.0035              # flache Stelle seitlich hinter dem Hueftgelenk
LEISTE, SCHENKEL = 0.0085, 0.0060      # Leistenbeuge vorn, von der Hueftspitze schraeg zum Schritt; daneben tritt der Oberschenkel vor
RUMPF_AB = (0.965, 1.035)   # darueber gilt frau.rumpf_feld
BEIN_AB = (0.700, 0.786)    # darunter gilt harpie_bein.bein_feld

# Shorts: Bund oben (hinten etwas hoeher), kurzes Bein; der Saum steigt nach aussen leicht an
BUND_OBEN, BUND_BREIT = 0.999, 0.030
SAUM, SAUM_AUSSEN, SAUM_HINTEN = 0.806, 0.062, -0.022
STOFF, BUND_DICK = 0.0036, 0.0054


def becken_feld(p, bein, stoff=False):
    """stoff: Form unter den Shorts; der Stoff spannt sich ueber Schritt und Rinne, statt ihnen zu folgen."""
    x, y, z = p
    rx, ry, cy = (_tab(KERN, z, k) for k in (1, 2, 3))
    v = y - cy
    e = 2.25
    g = ((x / rx) ** e + (np.abs(v) / ry) ** e + 1e-9) ** (1 / e)
    d = weich_max((g - 1) * np.minimum(rx, ry), KERN[0][0] - z, 0.030)
    d = weich_min(d, bein, 0.034)
    d = weich_min(d, ei(p, (0.122, 0.018, 0.940), (0.051, 0.066, 0.058)), 0.034)                    # mittlerer Gesaessmuskel
    # grosser Gesaessmuskel: flach vom Kreuzbein her, unten und etwas aussen am vollsten
    def gross(q):
        return weich_min(kegel(q, (0.040, 0.066, 0.985), (0.077, 0.070, 0.904), 0.027, 0.064), ei(q, (0.080, 0.074, 0.892), (0.075, 0.080, 0.070)), 0.030)
    d = weich_min(d, weich_min(gross(p), gross((-x, y, z)), 0.020 if stoff else 0.012), 0.036)      # beide Seiten laufen in der Mitte weich zusammen
    d = weich_min(d, kegel(p, (0.090, 0.050, 0.880), (0.098, 0.030, 0.780), 0.056, 0.050), 0.040)   # Uebergang zum Beuger
    hinten = st(0.030, 0.075, v)
    tief = 0.20 + 0.80 * (1 - st(0.875, 0.985, z))
    if stoff:
        d = weich_min(d, kegel(p, (0.0, -0.022, 0.862), (0.0, 0.045, 0.856), 0.042, 0.036), 0.040)
    d = d + (0.9 if stoff else 1.0) * RINNE * hinten * tief * (1 - st(0.995, 1.030, z)) * _glocke(x, 0.010 + 0.010 * tief)
    d = d + MULDE * _glocke(np.sqrt((y - 0.044) ** 2 + (z - 0.905) ** 2), 0.038) * st(0.10, 0.14, x)
    # Leistenbeuge: innen liegt der Bauch flacher, aussen woelbt sich der Oberschenkel vor, dazwischen ein weiches Tal
    ax, az, bx, bz = 0.134, 0.972, 0.030, 0.836
    lang = np.hypot(bx - ax, bz - az)
    ux, uz = (bx - ax) / lang, (bz - az) / lang
    t = ((x - ax) * ux + (z - az) * uz) / lang
    q = (x - ax) * -uz + (z - az) * ux                              # Abstand von der Linie, > 0 zum Oberschenkel hin
    da = st(-0.05, 0.40, t) * (1 - st(0.90, 1.25, t)) * st(-0.025, -0.065, v)
    return d + da * (LEISTE * (0.50 * _glocke(q, 0.021) + 0.50 * st(0.026, -0.022, q) * st(-0.105, -0.030, q)) - SCHENKEL * _glocke(q - 0.050, 0.036))


def ganz(p, m, nur_rumpf=None, stoff=False):
    """Haut vom Oberschenkel bis zur Taille. nur_rumpf: schon gerechnetes Feld des Rumpfs."""
    z = p[2]
    bein = BE.bein_feld(p) if float(z.min()) < 0.99 else np.full(z.shape, 9.0, dtype=np.float32)
    d = becken_feld(p, bein, stoff)
    if float(z.max()) > RUMPF_AB[0]:
        r = F.nabel_schneiden(F.rumpf_feld(p, m), p, m) if nur_rumpf is None else nur_rumpf
        w = st(*RUMPF_AB, z)
        d = d * (1 - w) + r * w
    if float(z.min()) < BEIN_AB[1]:
        w = st(*BEIN_AB, z)
        d = bein * (1 - w) + d * w
    return d


def rumpf_dazu(m):
    """Fuer frau.feld: unter dem Bund geht der Rumpf ins Becken ueber."""
    def fn(p, r):
        x, z = p[0], p[2]
        if float(z.min()) > RUMPF_AB[1]:
            return r
        w = 1 - st(0.22, 0.25, x)
        return r * (1 - w) + ganz(p, m, r) * w
    return fn


def netz(m, h=0.0030):
    pk, vier = F.netz_gespiegelt(lambda p: ganz(p, m).astype(np.float32), (0, -0.175, BE.OBEN - 0.012), (0.245, 0.185, 0.972), h)
    ob = F.netz_objekt('Becken', pk, vier, ['hp_haut'])
    F.beschneiden(ob, lambda c: (c[:, 2] > 0.957) | (c[:, 2] < BE.OBEN))
    F.farbe_setzen(ob, F.haut_ton(F.punkte(ob)[0], m))
    return ob


def saum(x, y):
    """Hoehe des Beinausschnitts: innen am tiefsten, nach aussen in weichem Bogen hoeher, hinten eine Spur tiefer."""
    return SAUM + SAUM_AUSSEN * st(0.030, 0.185, x) + SAUM_HINTEN * st(0.0, 0.09, y) * st(0.030, 0.120, x)


def bund(y):
    return BUND_OBEN + 0.10 * np.clip(y, -0.10, 0.12)


def _schale(m, name, mat, dick, rand, z, h):
    def fn(p):
        r = rand(*p)
        d = ganz(p, m, stoff=True) - dick * (0.45 + 0.55 * st(0.0, 0.011, -r))      # zum Rand hin duenner: er liegt an
        return weich_max(d, r, 0.0025).astype(np.float32)
    pk, vier = F.netz_gespiegelt(fn, (0, -0.180, z[0]), (0.215, 0.190, z[1]), h)
    ob = F.netz_objekt(name, pk, vier, [mat])

    def innen(c):
        return ganz((np.abs(c[:, 0]), c[:, 1], c[:, 2]), m) < -0.0025
    F.beschneiden(ob, innen)
    return ob               # nicht ausduennen: auf der glatten Flaeche entstehen Splitter, die in den Clips als Dellen aufgehen


def shorts(m, h=0.0029):
    """Shorts und Bund, eng anliegend. Der Bund liegt als flaches Band auf den Shorts."""
    hose = _schale(m, 'Shorts', 'hp_shorts', STOFF, lambda x, y, z: np.maximum(saum(x, y) - z, z - bund(y) + 0.006), (0.780, 1.030), h)
    band = _schale(m, 'Shorts_Bund', 'hp_bund', BUND_DICK, lambda x, y, z: np.maximum(bund(y) - BUND_BREIT - z, z - bund(y)), (0.950, 1.030), 0.0025)
    return [hose, band]


def verdeckt(c):
    """Haut, die ganz unter den Shorts liegt (c = Punkte n, 3): faellt weg, dann kann sie in keinem Clip durch den Stoff treten."""
    ax = np.abs(c[:, 0])
    return (c[:, 2] > saum(ax, c[:, 1]) + 0.004 + 0.018 * st(0.020, 0.045, ax)) & (c[:, 2] < bund(c[:, 1]) - 0.016) & (ax < 0.21)


def glaetten(ob, weit, fest=lambda co: np.zeros(len(co), dtype=bool)):
    """Gewichte laengs der Kanten des Netzes glaetten, hoechstens vier Knochen je Punkt. fest(co): diese Punkte bleiben."""
    me = ob.data
    n = len(me.vertices)
    co, _ = F.punkte(ob)
    w = np.zeros((n, len(ob.vertex_groups)), dtype=np.float64)
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    ed = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', ed)
    a, b = ed.reshape(-1, 2).T
    grad = np.maximum(np.bincount(np.r_[a, b], minlength=n), 1)[:, None]
    kante = float(np.median(np.linalg.norm(co[a] - co[b], axis=1)))
    frei = (~fest(co)).astype(np.float64)[:, None]
    vorher = np.abs(w[a] - w[b]).sum(1).max() / 2
    for _ in range(int(round((weit / kante) ** 2 / 0.3))):
        su = np.stack([np.bincount(a, w[b, c], n) + np.bincount(b, w[a, c], n) for c in range(w.shape[1])], axis=1)
        w += 0.6 * frei * (su / grad - w)
    if w.shape[1] > 4:
        w *= st(0.0, 0.75, 1 - np.sort(w, axis=1)[:, -5][:, None] / np.maximum(w, 1e-9))
    w[w < 0.004] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for g in ob.vertex_groups:
        z = w[:, g.index]
        g.remove(np.nonzero(z <= 0)[0].tolist())
        for i in np.nonzero(z > 0)[0]:
            g.add([int(i)], float(z[i]), 'REPLACE')
    return '%s: %d Punkte, Gewichtssprung je Kante %.2f -> %.2f, bis %d Knochen' % (ob.name, n, vorher, np.abs(w[a] - w[b]).sum(1).max() / 2, (w > 0).sum(1).max())


class Traeger:
    """Ein durchgehendes Netz vom Oberschenkel bis zur Taille mit geglaetteten Gewichten des groben Koerpers. Becken, Beine, Rumpf,
    Shorts und Bund lesen sie hier ab: gleicher Ort, gleiche Gewichte, darum bleibt der Stoff in den Clips auf der Haut."""
    UNTEN, OBEN = 0.690, 1.030
    WEITE = 0.015

    def __init__(self, alt, skelett, m, weit=0.034, h=0.0050):
        pk, vier = F.netz_gespiegelt(lambda p: ganz(p, m).astype(np.float32), (0, -0.175, 0.640), (0.245, 0.185, 1.080), h)
        ob = F.netz_objekt('Traeger', pk, vier, ['hp_haut'])
        F.beschneiden(ob, lambda c: (c[:, 2] < 0.647) | (c[:, 2] > 1.070))
        alt.gewichte(ob, skelett, erlaubt=['hips', 'spine', 'chest', 'thigh.L', 'thigh.R', 'shin.L', 'shin.R'])
        self.bericht = glaetten(ob, weit, lambda c: (c[:, 2] < self.UNTEN - 0.015) | (c[:, 2] > self.OBEN + 0.015))
        namen = [g.name for g in ob.vertex_groups]
        self.w = [{namen[g.group]: g.weight for g in v.groups} for v in ob.data.vertices]
        self.kd = KDTree(len(self.w))
        for v in ob.data.vertices:
            self.kd.insert(v.co, v.index)
        self.kd.balance()
        bpy.data.objects.remove(ob)

    def __call__(self, co):
        """Fuer Haut.gewichte(fest=...); ausserhalb des Beckens None."""
        if not self.UNTEN < co.z < self.OBEN or abs(co.x) > 0.25:
            return None
        w = {}
        nah = self.kd.find_range(co, self.WEITE) or [self.kd.find(co)]
        for _, i, weg in nah:                       # glatter Kern: feste Zahl von Nachbarn gaebe feine Stufen auf der Haut
            f = max(1.0 - (weg / self.WEITE) ** 2, 1e-3) ** 2
            for n, g in self.w[i].items():
                w[n] = w.get(n, 0.0) + g * f
        return w
