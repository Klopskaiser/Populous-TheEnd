# -*- coding: utf-8 -*-
"""Natuerliche Drachenmaid (Einheit drachenmaid_natur): Extravariante neben echse.py, seit 2026-12-23.

Vorlage des Auftraggebers sind sechs Bilder einer Echsenfrau aus einem Rollenspiel; er will sie so, nur in
Gruen und gern mit weniger Detail, den Kopf mit Kopfschuppen (dem gezackten Faecherkragen). Kein Poncho.

Aufbau:
- Haut (Rumpf, Hals, Arme, Haende, Beine, Fuesse, Schwanz) und Kopf sind Abstandsfelder (koerper_feld, kopf_feld,
  kiefer_feld), abgetastet nur nahe der Oberflaeche (feld_auswerten). Darauf Schuppen als Zellen um Keimpunkte.
- Panzerplatten (platte) liegen als einzelne, dachziegelartig ueberlappende Schalen auf der Haut.
- Kopfkamm, Dornen, Krallen sind Rohre (rohr), der Kragen zwei Faecher aus Rippen und Haut (kragen_bauen).
- Farbe je Punkt (Attribut "farbe"), Anteil der Stammesfarbe je Punkt (Attribut "maske"): die Haut des Kragens.

Knochennamen wie bei echse.py (dieselben Clips), dazu kragen.L / kragen.R. Die Figur schaut nach -Y, links ist +X.
Orte im Kopf stehen im Kopfmass: x zur Seite, f nach vorn, z hoch, Ursprung am Hinterhauptgelenk (welt()).
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import echse
import frau as F
import wolf_wild as WW
from wolf_wild import ei, feld_netz, kegel, rauschen, st, weich_max, weich_min

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# =============================================================================
# Farben (sRGB)
# =============================================================================

FARBEN = {
    'en_grund': '#86A84E',      # Schuppenhaut
    'en_hell': '#C9D394',       # Kehle, Halsvorderseite, Schwanzunterseite
    'en_tief': '#3E7F3A',       # Flanken, Schenkel, Fuesse
    'en_fuge': '#2C4420',       # zwischen den Schuppen
    'en_platte': '#27463A',     # Panzerplatten
    'en_kante': '#A3C09A',      # ihre Kanten
    'en_kamm': '#1F7A4C',       # Kopfkamm
    'en_kamm_tief': '#0D3524',
    'en_kamm_hell': '#B4D584',
    'en_dorn': '#20252A',       # Wangendornen, Kinnhaken
    'en_kralle': '#D9DCC0',
    'en_maul': '#5A2C55',
    'en_zunge': '#8A4C7E',
    'en_zahn': '#EDE8D2',
    'en_iris': '#2F8BFF',
    'en_iris_rand': '#0E3A9E',
    'en_pupille': '#05070C',
    'en_glanz': '#FFFFFF',
}


def lin(name):
    return np.array(F.srgb(FARBEN['en_' + name]), dtype=np.float64)


def mische(a, b, t):
    return a + (b - a) * np.clip(np.asarray(t, dtype=np.float64), 0, 1)[..., None]


# =============================================================================
# Masse
# =============================================================================

WEITE = 0.0034              # Raster der Haut
WEITE_KOPF = 0.0016
RUMPF = [                   # (z, halbe Breite, halbe Tiefe, Mitte y)
    (0.862, 0.046, 0.052, 0.012), (0.900, 0.104, 0.082, 0.014), (0.950, 0.146, 0.099, 0.016), (1.000, 0.158, 0.101, 0.016),
    (1.050, 0.145, 0.093, 0.010), (1.105, 0.114, 0.080, 0.002), (1.165, 0.091, 0.070, -0.004), (1.215, 0.087, 0.070, -0.006),
    (1.270, 0.102, 0.081, -0.008), (1.325, 0.120, 0.091, -0.008), (1.375, 0.127, 0.088, -0.004), (1.415, 0.118, 0.074, 0.002),
    (1.445, 0.088, 0.058, 0.006), (1.470, 0.056, 0.048, 0.010)]
HALS = [                    # (y, z, Radius): leichter S-Schwung
    (0.006, 1.420, 0.058), (0.018, 1.470, 0.047), (0.031, 1.530, 0.0400), (0.036, 1.590, 0.0375), (0.030, 1.645, 0.0385),
    (0.021, 1.690, 0.0370), (0.018, 1.725, 0.0330)]
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.146, 0.006, 1.408)
OBERARM, UNTERARM = 0.300, 0.268
HUEFTE = V(0.092, 0.012, 0.975)
KNIE = V(0.099, -0.102, 0.612)
HOCKE = V(0.104, 0.150, 0.382)              # Sprunggelenk
FUSS_AUSSEN = math.radians(10)
BALLEN = (0.0, -0.098, 0.044)
SCHWANZ = [                 # (y, z, Radius)
    (0.050, 1.005, 0.076), (0.135, 0.955, 0.076), (0.212, 0.870, 0.069), (0.275, 0.755, 0.061), (0.328, 0.615, 0.053),
    (0.376, 0.470, 0.045), (0.420, 0.330, 0.0375), (0.466, 0.205, 0.0300), (0.515, 0.105, 0.0225), (0.570, 0.046, 0.0160),
    (0.632, 0.020, 0.0110), (0.695, 0.012, 0.0060)]
SCHWANZ_KNOCHEN = ((0, 2), (2, 4.5), (4.5, 7.5), (7.5, 11))
# Bein: (Lage u, halbe Breite, halbe Tiefe, Versatz y); 0 Huefte, 1 Knie, 2 Sprunggelenk, 3 Ballen
BEIN = [(0.00, 0.088, 0.098, 0.000), (0.25, 0.086, 0.100, -0.004), (0.50, 0.071, 0.086, -0.008), (0.75, 0.054, 0.066, -0.006),
        (0.92, 0.0445, 0.052, -0.003), (1.00, 0.0400, 0.045, 0.000), (1.12, 0.0385, 0.044, 0.004), (1.35, 0.0370, 0.042, 0.004),
        (1.60, 0.0295, 0.034, 0.002), (1.85, 0.0250, 0.029, 0.000), (2.00, 0.0265, 0.031, 0.000), (2.20, 0.0255, 0.029, 0.000),
        (2.60, 0.0260, 0.029, 0.000), (2.85, 0.0310, 0.031, 0.000), (3.00, 0.0360, 0.032, 0.000)]
# Zehen: (Ansatz x, Faecher in Grad, Laenge, Kralle, Dicke); die letzte sitzt innen und ist klein
ZEHEN = [(-0.020, -23.0, 0.118, 0.058, 1.00), (0.0, 1.0, 0.134, 0.064, 1.06), (0.020, 25.0, 0.116, 0.058, 1.00), (-0.030, -58.0, 0.060, 0.040, 0.74)]
# Finger: (zur Daumenseite, Ansatz, Laenge, Spreizung)
FINGER = [(0.030, 0.086, 0.088, 0.17), (0.0105, 0.094, 0.099, 0.05), (-0.0095, 0.092, 0.093, -0.07), (-0.028, 0.083, 0.076, -0.19)]

KOPF_ORT = V(0.0, 0.000, 1.692)
KOPF_NEIGUNG = math.radians(13)             # Schnauze gesenkt
KOPF_MASS = 1.04
SCHNITT = 1.622                             # hier stossen Kopf- und Koerpernetz im Hals aneinander
_DREH = Matrix.Rotation(KOPF_NEIGUNG, 3, 'X')
# Oberkopf: (f, Oberkante, Lippe, halbe Breite): steile Stirn, kurze stumpfe Schnauze
SCHNAUZE = [
    (0.020, 0.090, -0.004, 0.056), (0.055, 0.097, -0.004, 0.0555), (0.088, 0.091, -0.004, 0.0495), (0.110, 0.075, -0.004, 0.0415),
    (0.128, 0.055, -0.004, 0.0340), (0.143, 0.036, -0.004, 0.0280), (0.155, 0.021, -0.004, 0.0220), (0.164, 0.010, -0.003, 0.0135)]
KIEFER = [
    (0.004, -0.004, -0.044, 0.045), (0.050, -0.0045, -0.041, 0.0430), (0.090, -0.0045, -0.036, 0.0360), (0.120, -0.0045, -0.032, 0.0285),
    (0.142, -0.0045, -0.029, 0.0215), (0.156, -0.0045, -0.021, 0.0130)]
GELENK = (0.018, -0.006)
AUGE = (0.083, 0.044)                       # f, z
AUGE_R = 0.0195
AUGE_HALB = (0.0190, 0.0118)
AUGE_SCHRAEG = math.radians(-16)            # der vordere Winkel liegt tiefer


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def tab(t, u, k):
    return np.interp(u, [r[0] for r in t], [r[k] for r in t])


def welt(x, f, z):
    return KOPF_ORT + _DREH @ (V(x, -f, z) * KOPF_MASS)


def kopfmass(p):
    m = np.array(_DREH.transposed())
    q = [(p[i] - KOPF_ORT[i]) / KOPF_MASS for i in range(3)]
    r = [m[i][0] * q[0] + m[i][1] * q[1] + m[i][2] * q[2] for i in range(3)]
    return r[0], -r[1], r[2]


def arm_punkte(s):
    d = V(math.cos(ARM_WINKEL) * s, 0.0, -math.sin(ARM_WINKEL))
    schulter = sp(SCHULTER, s)
    ellbogen = schulter + d * OBERARM
    f = (d + V(0, -0.10, 0)).normalized()
    return schulter, ellbogen, ellbogen + f * UNTERARM, d, f


def hand_achsen(s):
    """Unterarmrichtung, Handflaeche (zum Koerper), Daumenseite (nach vorn)."""
    f = arm_punkte(s)[4]
    innen = V(f.z, 0, -f.x).normalized() * s
    return f, innen, innen.cross(f).normalized() * s


def fuss_lage(s):
    kc = sp(HOCKE, s)
    dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
    o = V(kc.x, kc.y, 0)
    return (lambda x, y, z: o + dr @ V(x, y, z)), dr


def bein_achse(u):
    p = (HUEFTE, KNIE, HOCKE, fuss_lage(1)[0](*BALLEN))
    i = min(int(max(u, 0.0)), 2)
    return p[i].lerp(p[i + 1], u - i)


def schwanz_punkt(t):
    i = min(int(t), len(SCHWANZ) - 2)
    k = t - i
    a, b = SCHWANZ[i], SCHWANZ[i + 1]
    return V(0, a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k), V(0, b[0] - a[0], b[1] - a[1]).normalized(), a[2] + (b[2] - a[2]) * k


def zehe_punkt(i, t):
    """Mittellinie der Zehe: vom Ballen hoch gewoelbt, vorn am Boden."""
    x0, grad, lang, _, dick = ZEHEN[i]
    w = math.radians(grad)
    r = V(math.sin(w), -math.cos(w), 0)
    a = V(x0, BALLEN[1] - 0.010, 0)
    hoch = float(np.interp(t, (0.0, 0.25, 0.50, 0.75, 1.0), (0.036, 0.042, 0.0365, 0.0270, 0.0205))) * (0.75 + 0.25 * dick)
    return fuss_lage(1)[0](*(a + r * lang * t + Z * hoch))


def zehe_dicke(i, t):
    r = float(np.interp(t, (0.0, 0.5, 1.0), (0.0235, 0.0205, 0.0160))) * ZEHEN[i][4]
    return r * (1.0 + 0.09 * math.cos(2 * math.pi * float(np.interp(t, (0, 0.42, 0.74, 1.0), (0, 1, 2, 3)))))


def finger_punkte():
    """Je Finger (Daumen zuletzt) die Gelenkpunkte mit Radius und die Richtung der Kralle; linke Hand."""
    hand = arm_punkte(1)[2]
    f, innen, vorn = hand_achsen(1)
    aus = []
    for ab, start, lang, spreiz in FINGER:
        p = hand + f * start + vorn * ab
        pk = [(p - f * 0.030, 0.0125), (p, 0.0118)]
        for grad, teil, r in ((12, 0.42, 0.0104), (30, 0.33, 0.0094), (50, 0.25, 0.0078)):
            w = math.radians(grad)
            ri = (f * math.cos(w) + innen * math.sin(w) + vorn * spreiz).normalized()
            p = p + ri * (lang * teil)
            pk.append((p, r))
        w = math.radians(66)
        aus.append((pk, ri, (f * math.cos(w) + innen * math.sin(w) + vorn * spreiz * 0.5).normalized()))
    p = hand + f * 0.030 + vorn * 0.026 + innen * 0.004
    r1 = (f * 0.62 + vorn * 0.66 + innen * 0.28).normalized()
    r2 = (f * 0.86 + vorn * 0.34 + innen * 0.42).normalized()
    pk = [(p - r1 * 0.012, 0.0150), (p + r1 * 0.024, 0.0118), (p + r1 * 0.024 + r2 * 0.030, 0.0100)]
    pk.append((pk[-1][0] + r2 * 0.024, 0.0080))
    aus.append((pk, r2, (f * 0.80 + vorn * 0.10 + innen * 0.60).normalized()))
    return aus


# =============================================================================
# Felder
# =============================================================================

def pfad(p, punkte_):
    d = None
    for (a, ra), (b, rb) in zip(punkte_, punkte_[1:]):
        k = kegel(p, a, b, ra, rb)
        d = k if d is None else np.minimum(d, k)
    return d


def hals_feld(p):
    d = pfad(p, [(V(0, y, z), r) for y, z, r in HALS])
    # Sehnen vom Kiefer zum Brustbein: eine flache Rinne in der Mitte der Kehle
    return weich_min(d, pfad(p, [(V(0.024, -0.002, 1.640), 0.0130), (V(0.020, -0.004, 1.560), 0.0120), (V(0.012, -0.036, 1.440), 0.0090)]), 0.016)


def rumpf_feld(p):
    x, y, z = p
    rx, ry, cy = (tab(RUMPF, z, k) for k in (1, 2, 3))
    g = ((np.abs(x) / rx) ** 2.25 + (np.abs(y - cy) / ry) ** 2.25 + 1e-9) ** (1 / 2.25)
    d = (g - 1) * np.minimum(rx, ry)
    d = weich_max(d, np.maximum(RUMPF[0][0] - z, z - RUMPF[-1][0]), 0.012)
    d = weich_min(d, ei(p, (0.054, -0.060, 1.338), (0.056, 0.041, 0.056)), 0.030)            # Brust, flach
    d = weich_min(d, ei(p, (0.072, 0.056, 0.985), (0.084, 0.078, 0.092)), 0.030)             # Gesaess
    d = weich_min(d, ei(p, (0.062, 0.056, 1.345), (0.046, 0.026, 0.068)), 0.030)             # Schulterblatt
    d = weich_min(d, kegel(p, V(0, 0.016, 1.462), SCHULTER + V(-0.010, 0.002, 0.004), 0.040, 0.034), 0.030)
    d = weich_min(d, kegel(p, V(0.014, -0.046, 1.436), V(0.120, -0.016, 1.424), 0.010, 0.012), 0.022)       # Schluesselbein
    return d


def bein_feld(p):
    x, y, z = p
    us = np.linspace(0.0, 3.0, 31)
    form = np.array(BEIN)
    d = None
    for a, b in zip(us, us[1:]):
        A, B_ = bein_achse(a), bein_achse(b)
        A = A + V(0, float(np.interp(a, form[:, 0], form[:, 3])), 0)
        B_ = B_ + V(0, float(np.interp(b, form[:, 0], form[:, 3])), 0)
        if float(z.min()) > max(A.z, B_.z) + 0.20 or float(z.max()) < min(A.z, B_.z) - 0.20:
            continue
        ab = B_ - A
        t = np.clip(sum((p[i] - A[i]) * ab[i] for i in range(3)) / ab.length_squared, 0, 1)
        r = [p[i] - A[i] - ab[i] * t for i in range(3)]
        bx = np.interp(a, form[:, 0], form[:, 1]) * (1 - t) + np.interp(b, form[:, 0], form[:, 1]) * t
        by = np.interp(a, form[:, 0], form[:, 2]) * (1 - t) + np.interp(b, form[:, 0], form[:, 2]) * t
        g = np.sqrt((r[0] / bx) ** 2 + (r[1] ** 2 + r[2] ** 2) / by ** 2) + 1e-6
        k = (g - 1) * np.minimum(bx, by)
        d = k if d is None else np.minimum(d, k)
    if d is None:
        return np.full(x.shape, 9.0)
    HU, KN, KC = HUEFTE, KNIE, HOCKE
    d = weich_min(d, ei(p, HU.lerp(KN, 0.40) + V(0.006, -0.044, 0), (0.054, 0.048, 0.150)), 0.020)        # Strecker
    d = weich_min(d, ei(p, HU.lerp(KN, 0.30) + V(0.030, 0.000, 0), (0.050, 0.068, 0.160)), 0.035)          # aussen
    d = weich_min(d, ei(p, HU.lerp(KN, 0.38) + V(0.000, 0.032, 0), (0.050, 0.046, 0.190), Matrix.Rotation(math.radians(-17), 3, 'X')), 0.045)          # Beuger
    d = weich_min(d, ei(p, KN + V(0.000, -0.036, 0.002), (0.0280, 0.0200, 0.0360)), 0.014)                 # Kniescheibe
    for q, w in ((0.012, 0.33), (-0.013, 0.36)):
        d = weich_min(d, ei(p, KN.lerp(KC, w) + V(q, 0.016, -0.014), (0.0265, 0.029, 0.098), Matrix.Rotation(math.radians(47), 3, 'X')), 0.030)
    ferse = KC + V(0, 0.026, 0.012)
    d = weich_min(d, kegel(p, KN.lerp(KC, 0.55) + V(0, 0.018, -0.018), ferse, 0.0120, 0.0125), 0.018)           # Sehne
    d = weich_min(d, ei(p, ferse, (0.0195, 0.0180, 0.0240)), 0.012)
    return d


def fuss_feld(p):
    L = fuss_lage(1)[0]
    d = ei(p, L(0, BALLEN[1] - 0.004, 0.034), (0.0460, 0.0440, 0.0360))
    zehen = None
    for i in range(len(ZEHEN)):
        k = pfad(p, [(zehe_punkt(i, t), zehe_dicke(i, t)) for t in np.linspace(0, 1, 9)])
        for t in (0.45, 0.92):
            c, r = zehe_punkt(i, t), 0.0170 * ZEHEN[i][4]
            k = weich_min(k, ei(p, V(c.x, c.y, r * 0.82), (r * 1.05, r * 1.35, r * 0.88)), 0.006)
        zehen = k if zehen is None else weich_min(zehen, k, 0.006)
    return weich_min(d, zehen, 0.012)


def arm_feld(p):
    schulter, ellbogen, hand, d_, f = arm_punkte(1)
    oben = V(math.sin(ARM_WINKEL), 0.0, math.cos(ARM_WINKEL))
    d = pfad(p, [(schulter - d_ * 0.02, 0.0400), (schulter + d_ * 0.05, 0.0385), (schulter + d_ * 0.15, 0.0345), (schulter + d_ * 0.24, 0.0300),
                 (ellbogen, 0.0290), (ellbogen + f * 0.06, 0.0320), (ellbogen + f * 0.13, 0.0290), (hand - f * 0.045, 0.0225), (hand + f * 0.015, 0.0205)])
    d = weich_min(d, kegel(p, schulter + d_ * 0.00 + oben * 0.004, schulter + d_ * 0.085 + oben * 0.004, 0.0400, 0.0310), 0.020)      # Deltamuskel
    d = weich_min(d, ei(p, ellbogen + Y * 0.020 + f * 0.004, (0.017, 0.016, 0.017)), 0.012)                                          # Ellbogen
    return d


def hand_feld(p):
    hand = arm_punkte(1)[2]
    f, innen, vorn = hand_achsen(1)
    m = [[f[i], vorn[i], innen[i]] for i in range(3)]               # Spalten: laengs, quer, Dicke
    d = ei(p, hand + f * 0.058, (0.054, 0.0405, 0.0195), m)
    d = weich_min(d, kegel(p, hand - f * 0.01, hand + f * 0.036, 0.0205, 0.0215), 0.018)
    finger = None
    for pk, _, _ in finger_punkte():
        k = pfad(p, pk)
        for q, r in pk[1:-1]:                                       # Knoechel
            k = weich_min(k, ei(p, q - innen * 0.0022, (r * 1.10,) * 3), 0.004)
        finger = k if finger is None else weich_min(finger, k, 0.0035)
    return weich_min(d, finger, 0.009)


def koerper_feld(p):
    x, y, z = p
    lo = [float(c.min()) for c in p]
    hi = [float(c.max()) for c in p]
    d = np.full(x.shape, 9.0)
    if hi[2] > 0.76 and lo[0] < 0.30 and lo[1] < 0.25:
        d = weich_min(d, rumpf_feld(p), 0.001)
    if hi[2] > 1.34 and lo[0] < 0.20:
        d = weich_min(d, hals_feld(p), 0.028)
    if lo[2] < 1.15 and hi[1] > -0.05 and lo[0] < 0.20:
        d = weich_min(d, pfad(p, [(V(0, a, b), r) for a, b, r in SCHWANZ]), 0.034)
    if lo[2] < 1.14 and lo[0] < 0.30:
        d = weich_min(d, bein_feld(p), 0.026)
    if lo[2] < 0.13 and lo[0] < 0.32 and lo[1] < 0.18:
        d = weich_min(d, fuss_feld(p), 0.014)
    if hi[0] > 0.06 and hi[2] > 0.80:
        d = weich_min(d, arm_feld(p), 0.022)
    if hi[0] > 0.42 and hi[2] > 0.70:
        d = weich_min(d, hand_feld(p), 0.012)
    return np.maximum(d, -z)


# --- Kopf ---

def auge_achsen():
    """Blickrichtung, Laengsachse der Lidspalte (nach vorn), Hochachse; Kopfmass, linkes Auge."""
    n = V(0.80, 0.57, 0.16).normalized()
    u = n.cross(Z)
    u = (u if u.y > 0 else -u).normalized()
    v = n.cross(u)
    v = v if v.z > 0 else -v
    c, si = math.cos(AUGE_SCHRAEG), math.sin(AUGE_SCHRAEG)
    return n, u * c + v * si, v * c - u * si


def _grund(q):
    """Schaedel und Schnauze ohne Augen und Maul; q im Kopfmass mit x >= 0."""
    x, f, z = q
    d = ei(q, (0, 0.022, 0.046), (0.0560, 0.0640, 0.0580))
    d = weich_min(d, WW.schlauch(x, f, z, SCHNAUZE, 2.1, 3.4, mitte=0.30, rand=0.008), 0.016)
    d = weich_min(d, ei(q, (0.040, 0.030, -0.006), (0.0230, 0.0360, 0.0360)), 0.018)                     # Wange, Kieferwinkel
    return d


_auge = {}


def auge_mitte():
    if 'm' not in _auge:
        n = auge_achsen()[0]
        x = np.linspace(0.09, 0.0, 900)
        d = _grund((x, np.full_like(x, AUGE[0]), np.full_like(x, AUGE[1])))
        _auge['m'] = V(float(x[np.nonzero(d < 0)[0][0]]), *AUGE) - n * (AUGE_R - 0.0050)
    return _auge['m']


def lippe(f):
    """Unterkante des Oberkopfs; hinter dem Mundwinkel offen nach unten (Wange, Hals)."""
    return np.interp(f, (0.004, 0.020, 0.030, 0.060, 0.090, 0.125, 0.150), (-0.120, -0.024, -0.003, -0.005, -0.003, -0.0055, -0.0040))


def kopf_feld(p):
    """Oberkopf mit Halsansatz, p in der Welt (x >= 0)."""
    q = kopfmass(p)
    x, f, z = q
    d = _grund(q)
    n, u, v = auge_achsen()
    m = auge_mitte()
    r = [q[i] - m[i] for i in range(3)]
    lu, lv, ln = (sum(r[i] * a[i] for i in range(3)) for a in (u, v, n))
    # Augapfelhuelle mit Lidspalte
    d = weich_min(d, np.sqrt(lu ** 2 + lv ** 2 + ln ** 2) - (AUGE_R + 0.0032), 0.007)
    wulst = np.abs(np.sqrt((lu / (AUGE_HALB[0] + 0.0045)) ** 2 + (lv / (AUGE_HALB[1] + 0.0042)) ** 2) - 1.0) * 0.015
    d = weich_min(d, np.sqrt(wulst ** 2 + (ln - AUGE_R * 0.62) ** 2) - 0.0040, 0.005)
    spalt = (np.sqrt((lu / AUGE_HALB[0]) ** 2 + (lv / AUGE_HALB[1]) ** 2) - 1.0) * AUGE_HALB[1]
    # Leiste von der Nase ueber das Auge zum Ohrzipfel
    band = [((0.020, 0.148, 0.026), 0.0050), ((0.033, 0.122, 0.052), 0.0062), ((0.0470, 0.098, 0.0655), 0.0072), ((0.0555, 0.066, 0.0680), 0.0078),
            ((0.0570, 0.034, 0.0680), 0.0084), ((0.0560, 0.006, 0.0790), 0.0092), ((0.0530, -0.014, 0.1000), 0.0080), ((0.0480, -0.026, 0.1220), 0.0016)]
    d = weich_min(d, pfad(q, [(V(*a), b) for a, b in band]), 0.0065)
    d = weich_min(d, pfad(q, [(V(0.0500, 0.030, 0.0015), 0.0060), (V(0.0410, 0.085, 0.0010), 0.0058), (V(0.0250, 0.135, 0.0015), 0.0055), (V(0.0070, 0.158, 0.0025), 0.0050)]), 0.006)
    # Nuester: Ring und Loch
    nase = (0.0200, 0.1485, 0.0165)
    d = weich_min(d, ei(q, nase, (0.0085, 0.0110, 0.0100)), 0.005)
    d = weich_max(d, -spaltkoerper(spalt, ln), 0.0022)
    d = weich_max(d, -ei(q, (0.0265, 0.1530, 0.0160), (0.0052, 0.0048, 0.0052)), 0.0022)
    d = d * KOPF_MASS
    # Maul: unter der Lippe weg, innen eine flache Mulde
    kante = (lippe(f) - z) * KOPF_MASS
    d = weich_max(d, np.where(f > 0.0, kante, -1.0), 0.0022)
    w = tab(SCHNAUZE, f, 3)
    mulde = np.maximum(np.maximum(x - (w - 0.0075), np.abs(z - lippe(f)) - 0.010), np.maximum(0.034 - f, f - 0.150))
    return weich_min(weich_max(d, -mulde, 0.003), hals_feld(p), 0.012)


def spaltkoerper(spalt, ln):
    return np.maximum(spalt, 0.002 - ln)


def kiefer_feld(p):
    q = kopfmass(p)
    x, f, z = q
    d = WW.schlauch(x, f, z, KIEFER, 3.6, 2.3, mitte=0.70, rand=0.006)
    d = weich_min(d, pfad(q, [(V(0.0430, 0.040, -0.0125), 0.0062), (V(0.0350, 0.090, -0.0125), 0.0058), (V(0.0200, 0.138, -0.0120), 0.0055), (V(0.0, 0.1530, -0.0115), 0.0050)]), 0.006)
    d = weich_min(d, ei(q, (0, 0.143, -0.024), (0.0160, 0.0140, 0.0110)), 0.008)          # Kinn
    d = weich_max(d, z - lippe(f) - 0.0004 + np.where(f < 0.030, -0.05, 0.0), 0.002)
    w = tab(KIEFER, f, 3)
    mulde = np.maximum(np.maximum(x - (w - 0.0075), -0.0130 - z), np.maximum(0.030 - f, f - 0.1420))
    return weich_max(d, -mulde, 0.003) * KOPF_MASS


# =============================================================================
# Netz: nur nahe der Oberflaeche auswerten
# =============================================================================

def feld_auswerten(fn, lo, hi, h, block=16, sicher=1.7):
    """Tastet fn auf dem halben Gitter (x >= 0) ab, in Wuerfeln und nur dort, wo die Oberflaeche liegen kann."""
    n = [int(math.ceil((hi[i] - lo[i]) / h / block)) for i in range(3)]
    d = np.ones([k * block for k in n], dtype=np.float32)
    ij = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing='ij'), axis=-1).reshape(-1, 3)
    mitte = np.array(lo) + (ij + 0.5) * block * h
    dc = np.concatenate([fn(tuple(mitte[a:a + 4096].T)) for a in range(0, len(mitte), 4096)])
    r = block * h * math.sqrt(3) / 2 * sicher
    for i, j, k in ij[dc < -r]:
        d[i * block:(i + 1) * block, j * block:(j + 1) * block, k * block:(k + 1) * block] = -1
    nah = ij[np.abs(dc) <= r]
    nah = nah[np.lexsort((nah[:, 1], nah[:, 0] // 2, nah[:, 2]))]
    o = np.stack(np.meshgrid(*[np.arange(block)] * 3, indexing='ij'), axis=-1)
    for a in range(0, len(nah), 6):
        teil = nah[a:a + 6]
        q = np.array(lo) + (teil[:, None, None, None, :] * block + o[None]) * h
        w = fn(tuple(q[..., c] for c in range(3)))
        for m, (i, j, k) in enumerate(teil):
            d[i * block:(i + 1) * block, j * block:(j + 1) * block, k * block:(k + 1) * block] = w[m]
    return d


def netz(name, fn, lo, hi, h, weg=None):
    d = feld_auswerten(fn, (0.0, lo[1], lo[2]), hi, h)
    o = (-(d.shape[0] - 1) * h, lo[1], lo[2])
    d = np.concatenate([d[:0:-1], d], axis=0)
    pk, vier = feld_netz(d, o, h)
    ob = WW.netz_objekt(name, pk, vier, [])
    if weg is not None:
        F.beschneiden(ob, weg)
    F.groesste_insel(ob)
    E.log('  %s: %d Punkte' % (name, len(ob.data.vertices)))
    return ob


def attribute(ob, rgb, maske=0.0):
    """Farbe (linear) und Anteil der Stammesfarbe je Punkt."""
    me = ob.data
    F.farbe_setzen(ob, rgb)
    n = len(me.vertices)
    m = np.broadcast_to(np.asarray(maske, dtype=np.float32), (n,))
    a = me.color_attributes.new(name='maske', type='FLOAT_COLOR', domain='POINT')
    a.data.foreach_set('color', np.stack([m, m, m, np.ones(n)], axis=1).astype(np.float32).ravel())
    me.color_attributes.active_color = me.color_attributes['farbe']


def stammesfarbe_backen(ob, ton):
    """Fuer das 3D-Modell: die Stammesfarbe in die Farbe der Punkte rechnen, die Maske entfaellt."""
    me = ob.data
    n = len(me.vertices)
    c, m = np.empty(n * 4, dtype=np.float32), np.empty(n * 4, dtype=np.float32)
    me.color_attributes['farbe'].data.foreach_get('color', c)
    me.color_attributes['maske'].data.foreach_get('color', m)
    c, m = c.reshape(-1, 4), m.reshape(-1, 4)[:, :1]
    c[:, :3] *= 1 + (np.array(F.srgb(ton), dtype=np.float32) - 1) * m
    me.color_attributes.remove(me.color_attributes['maske'])
    me.color_attributes['farbe'].data.foreach_set('color', c.ravel())


# =============================================================================
# Schuppen: Zellen um Keimpunkte
# =============================================================================

def keime(co, gross, saat):
    """Punkte des Netzes in zufaelliger Folge, soweit sie von den bisherigen genug Abstand haben."""
    rng = np.random.RandomState(saat)
    z = float(gross.max())
    gitter = {}
    aus = []
    for i in rng.permutation(len(co)):
        p, g = co[i], gross[i]
        k = tuple(int(c // z) for c in p)
        ok = True
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                for c in (-1, 0, 1):
                    for j in gitter.get((k[0] + a, k[1] + b, k[2] + c), ()):
                        q = co[j]
                        w = 0.5 * (g + gross[j])
                        if (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2 < w * w * 0.86:
                            ok = False
                            break
                    if not ok:
                        break
                if not ok:
                    break
            if not ok:
                break
        if ok:
            gitter.setdefault(k, []).append(i)
            aus.append(i)
    return np.array(aus)


def zellen(ob, gross_fn, saat):
    """Je Punkt: Nummer der Schuppe, Abstand zum Rand der Zelle, Groesse; dazu ein Zufallston je Schuppe."""
    co, no = F.punkte(ob)
    q = co.copy()
    q[:, 0] = np.abs(q[:, 0])
    halb = np.nonzero(co[:, 0] >= -1e-6)[0]
    g = gross_fn(q)
    ks = keime(q[halb], g[halb], saat)
    ort, gr = q[halb][ks], g[halb][ks]
    kd = KDTree(len(ort))
    for i, p in enumerate(ort):
        kd.insert(p, i)
    kd.balance()
    erste, rand = np.empty(len(q), dtype=np.int64), np.empty(len(q))
    for i, p in enumerate(q):
        nah = kd.find_n(p, 4)
        a, da = nah[0][1], nah[0][2]
        w = 9.0
        for _, b, db in nah[1:]:
            w = min(w, (db * db - da * da) / (2 * max(1e-5, math.dist(ort[a], ort[b]))))
        erste[i], rand[i] = a, w
    ton = np.random.RandomState(saat + 1).uniform(-1, 1, len(ort))
    E.log('    %d Schuppen je Seite' % len(ort))
    return co, no, q, rand, gr[erste], ton[erste]


def _achse(q, pts):
    """Abstand zum Streckenzug und Lage (Nummer + Anteil)."""
    best, lage = np.full(len(q), 9.0), np.zeros(len(q))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        a, b = np.array(a), np.array(b)
        t = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        d = np.linalg.norm(q - a - t[:, None] * (b - a), axis=1)
        m = d < best
        best[m], lage[m] = d[m], i + t[m]
    return best, lage


def bereiche(q):
    """Wo am Koerper: Anteile (0 .. 1) je Punkt, dazu Lagen laengs Arm, Bein und Schwanz."""
    schulter, ellbogen, hand, d, f = arm_punkte(1)
    da, ua = _achse(q, [schulter, ellbogen, hand, hand + f * 0.22])
    db, ub = _achse(q, [HUEFTE, KNIE, HOCKE, fuss_lage(1)[0](*BALLEN), zehe_punkt(1, 1.0)])
    ds, us = _achse(q, [V(0, a, b) for a, b, _ in SCHWANZ])
    x, y, z = q.T
    arm = ((da < 0.075) & (ua > 0.12) & (x > 0.15)).astype(float)
    schwanz = ((ds < db) & (y > 0.10) & (z < 1.02)).astype(float) * (1 - arm)
    bein = st(1.00, 0.88, z) * (1 - arm) * (1 - schwanz)
    return {'arm': arm, 'ua': ua, 'bein': bein, 'ub': ub, 'schwanz': schwanz, 'us': us}


def groesse_koerper(q):
    b = bereiche(q)
    x, y, z = q.T
    g = np.full(len(q), 0.0165)
    g = np.where(z > 1.40, 0.0135, g)
    g = np.where(b['arm'] > 0, np.interp(b['ua'], (0.0, 0.8, 1.6, 2.0, 2.4, 3.0), (0.0165, 0.0150, 0.0125, 0.0095, 0.0080, 0.0070)), g)
    g = np.where(b['bein'] > 0, np.interp(b['ub'], (0.0, 0.7, 1.0, 1.5, 2.0, 3.0, 3.4, 4.0), (0.0225, 0.0205, 0.0150, 0.0135, 0.0135, 0.0125, 0.0105, 0.0090)), g)
    return np.where(b['schwanz'] > 0, np.interp(b['us'], (0, 4, 8, 11), (0.0250, 0.0220, 0.0140, 0.0085)), g)


def haut_schuppen(ob):
    """Schuppen praegen und faerben."""
    co, no, q, rand, g, ton = zellen(ob, groesse_koerper, 7)
    b = bereiche(q)
    x, y, z = q.T
    n = len(q)
    vorn = st(0.25, -0.55, no[:, 1])
    kehle = st(1.385, 1.430, z) * (1 - b['arm']) * st(0.35, -0.35, no[:, 1])
    ober = (1 - b['arm']) * (1 - b['schwanz']) * (1 - b['bein'])
    fleck = rauschen(q[:, 0] * 14, q[:, 1] * 14, q[:, 2] * 14, 3)
    c = np.tile(lin('grund'), (n, 1))
    # Flanken zwischen den Platten, Schenkel vorn und innen, Lauf und Fuesse satt gruen
    tief = 0.85 * ober * st(1.385, 1.340, z) * (0.45 + 0.55 * st(0.75, 0.05, no[:, 1]))
    tief = tief + b['bein'] * np.maximum(0.80 * st(0.85, 0.35, b['ub']) * st(0.55, -0.35, no[:, 1] + 0.75 * no[:, 0]), 0.75 * st(2.05, 3.0, b['ub']))
    tief = tief + b['bein'] * 0.45 * np.exp(-((b['ub'] - 1.0) / 0.10) ** 2)
    tief = tief + b['arm'] * (0.35 * st(1.9, 2.6, b['ua']) + 0.30 * np.exp(-((b['ua'] - 1.0) / 0.12) ** 2))
    c = mische(c, lin('tief'), np.clip(tief + 0.12 * fleck, 0, 1))
    hell = 0.95 * kehle + 0.40 * st(1.36, 1.42, z) * ober * (1 - kehle) + b['arm'] * 0.38 * st(1.9, 0.4, b['ua'])
    t = np.minimum(b['us'], len(SCHWANZ) - 1.001)
    tang = np.array([list(schwanz_punkt(k + 0.5)[1]) for k in range(len(SCHWANZ) - 1)])[t.astype(int)]
    unten = no[:, 1] * tang[:, 2] - no[:, 2] * tang[:, 1]
    hell = hell + b['schwanz'] * 0.75 * st(-0.25, 0.65, unten)
    c = mische(c, lin('hell'), np.clip(hell, 0, 1))
    glatt = np.clip(1.0 - 0.80 * kehle, 0, 1)                       # Kehle fast glatt
    c = c * (1.0 + 0.20 * ton * glatt)[:, None]
    c = c * (0.86 + 0.26 * st(0.05, 0.40, rand / g) * glatt + 0.14 * (1 - glatt))[:, None]       # Schuppen in der Mitte heller
    fuge = np.clip(g * 0.10, 0.0009, 0.0020)
    c = mische(c, lin('fuge'), 0.72 * glatt * (1 - st(0.4, 1.5, rand / fuge)))
    # Kehle: feine Querfalten
    c = c * (1.0 - 0.10 * kehle * st(0.3, 1.0, np.sin(z * 2 * math.pi / 0.021 + 6 * np.abs(x))))[:, None]
    # Fingerruecken: dunkle Binden an den Gelenken
    f, innen, vorn_ = (np.array(a) for a in hand_achsen(1))
    nq = no.copy()
    nq[:, 0] *= np.sign(co[:, 0] + 1e-9)
    ruecken = st(-0.2, 0.35, -(nq @ innen))
    for pk, _, _ in finger_punkte():
        for a, r in pk[2:]:
            weg = np.linalg.norm(q - np.array(a), axis=1)
            c = mische(c, lin('platte'), 0.92 * ruecken * st(r * 1.45, r * 1.15, weg))
    c = mische(c, lin('fuge') * 0.8, 0.8 * st(0.010, 0.003, z))
    woelb = g * np.where(b['schwanz'] > 0, 0.085, np.where(b['bein'] > 0, 0.080, 0.070)) * glatt
    hub = woelb * (st(0.0, 0.30, rand / g) - 0.6) * (1 + 0.35 * ton)
    hub = np.where(co[:, 2] < 0.002, 0.0, hub)
    co = co + no * hub[:, None]
    co[:, 2] = np.maximum(co[:, 2], 0.0)
    ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    ob.data.update()
    attribute(ob, c)


def kopf_schuppen(ob, kiefer):
    """Kleine Pflastersteine im Gesicht, nach hinten groesser und flacher."""
    def gross(q):
        k = kopfmass(q.T)
        g = np.interp(k[1], (-0.04, 0.02, 0.07, 0.15), (0.0130, 0.0095, 0.0070, 0.0055))
        return np.where(q[:, 2] < 1.655, 0.0130, g)
    co, no, q, rand, g, ton = zellen(ob, gross, 11 if kiefer else 13)
    x, f, z = kopfmass(q.T)
    n = len(q)
    m = np.array(_DREH.transposed())
    nk = no @ m.T                                                   # Normale im Kopfmass (y zeigt nach hinten)
    glatt = np.ones(n)
    c = mische(np.tile(lin('grund'), (n, 1)), lin('hell'), np.full(n, 0.22))
    c = mische(c, lin('tief'), 0.45 * st(0.060, 0.100, z) + 0.30 * st(0.02, -0.03, f) * st(0.0, 0.05, z))
    lip = lippe(f)
    if kiefer:
        c = mische(c, lin('hell'), 0.65 * st(-0.018, -0.036, z))
    else:
        kehle = st(0.35, -0.35, no[:, 1]) * st(-0.030, -0.048, z)
        c = mische(c, lin('hell'), 0.95 * kehle)
        glatt = 1 - 0.88 * kehle
        # die Leiste ueber dem Auge und der Ohrzipfel: glatt und hell
        pts = [(0.020, 0.148, 0.026), (0.033, 0.122, 0.052), (0.0470, 0.098, 0.0655), (0.0555, 0.066, 0.0680), (0.0570, 0.034, 0.0680), (0.0560, 0.006, 0.0790), (0.0530, -0.014, 0.1000), (0.0480, -0.026, 0.1220)]
        ab = _achse(np.stack([x, f, z], axis=1), [V(*a) for a in pts])[0]
        leiste = st(0.0115, 0.0085, ab)
        c = mische(c, lin('hell') * 0.92, 0.85 * leiste)
        c = mische(c, lin('tief') * 0.55, 0.65 * st(0.0085, 0.0110, ab) * st(0.0165, 0.0120, ab))
        nn, u, v = auge_achsen()
        r = np.stack([x, f, z], axis=1) - np.array(auge_mitte())
        lu, lv, ln = r @ np.array(u), r @ np.array(v), r @ np.array(nn)
        weit = np.sqrt((lu / AUGE_HALB[0]) ** 2 + (lv / AUGE_HALB[1]) ** 2)
        lid = (ln > 0) * st(1.75, 1.45, weit)
        c = mische(c, lin('hell') * 0.75, 0.6 * lid)
        c = mische(c, lin('kamm_tief') * 0.35, (ln > 0) * st(1.28, 1.06, weit))
        glatt = glatt * (1 - 0.9 * leiste) * (1 - 0.9 * lid)
        loch = st(0.0072, 0.0050, np.sqrt((x - 0.0265) ** 2 + (f - 0.153) ** 2 + (z - 0.016) ** 2))
        ring = st(0.0135, 0.0110, np.sqrt((x - 0.0200) ** 2 + (f - 0.1485) ** 2 + (z - 0.0165) ** 2))
        c = mische(c, lin('hell'), 0.55 * ring)
        c = mische(c, lin('kamm_tief') * 0.3, loch)
        glatt = glatt * (1 - 0.8 * ring)
    glatt = np.where((f > 0.025) & (np.abs(z - lip) < 0.004), glatt * 0.2, glatt)
    c = c * (1.0 + 0.18 * ton * glatt)[:, None]
    c = c * (0.80 + 0.34 * st(0.05, 0.40, rand / g) * glatt + 0.20 * (1 - glatt))[:, None]
    c = mische(c, lin('fuge'), 0.75 * glatt * (1 - st(0.4, 1.5, rand / np.clip(g * 0.11, 0.0006, 0.0014))))
    # Maulinneres und Lippensaum
    w = tab(KIEFER if kiefer else SCHNAUZE, f, 3)
    innen = (f > 0.030) & (f < 0.147) & (x < w - 0.0045) & ((nk[:, 2] > 0.2) & (z > -0.0145) if kiefer else (nk[:, 2] < -0.2) & (z < 0.012))
    saum = (f > 0.022) & (np.abs(z - lip) < 0.0022)
    c = mische(c, lin('maul'), 0.60 * saum * st(0.158, 0.145, f))
    c = np.where(innen[:, None], lin('maul') * 0.75, c)
    hub = g * 0.085 * glatt * (st(0.0, 0.30, rand / g) - 0.5) * (1 + 0.3 * ton)
    hub = np.where(innen | saum, 0.0, hub) * np.where(co[:, 2] < SCHNITT + 0.012, 0.8, 1.0)
    co = co + no * hub[:, None]
    ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    ob.data.update()
    attribute(ob, c)


# =============================================================================
# Sammler fuer Teile aus Punkten (Platten, Dornen, Kragen)
# =============================================================================

class Sammler:
    def __init__(self):
        self.pk, self.fl, self.rgb, self.maske, self.wer = [], [], [], [], []

    def dazu(self, pk, flaechen, rgb, knochen=None, maske=None):
        """knochen None: Gewichte spaeter von der Haut."""
        n0 = len(self.pk)
        self.pk += [tuple(p) for p in pk]
        self.fl += [tuple(i + n0 for i in f) for f in flaechen]
        self.rgb += [tuple(c) for c in rgb]
        self.maske += list(maske) if maske is not None else [0.0] * len(pk)
        self.wer += [knochen] * len(pk)

    def objekt(self, name, skelett, haut):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.pk, [], self.fl)
        me.update()
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        attribute(ob, np.array(self.rgb), np.array(self.maske, dtype=np.float32))
        gruppen = {}
        for i, k in enumerate(self.wer):
            for n, w in ({k: 1.0} if k else haut(Vector(self.pk[i]))).items():
                if n not in gruppen:
                    gruppen[n] = ob.vertex_groups.new(name=n)
                gruppen[n].add([i], w, 'REPLACE')
        E._binden(ob, skelett)
        return ob


def kurve(pts, n):
    """Catmull-Rom durch die Punkte, n Schritte je Stueck -> (Punkte, Lage 0 .. len-1)."""
    pts = [Vector(p) for p in pts]
    voll = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    aus, lage = [], []
    for i in range(len(pts) - 1):
        a, b, c, d = voll[i:i + 4]
        for k in range(n + (i == len(pts) - 2)):
            t = k / n
            aus.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3))
            lage.append(i + t)
    return aus, lage


def rohr(S, pts, radien, aussen, farbe, knochen, seg=12, n=4, kiel=0.0):
    """Rohr laengs pts mit elliptischem Querschnitt (quer, hoch); hoch zeigt nach aussen (Vektor oder fn(Punkt)).
    farbe(u, h): u = 0 Wurzel .. 1 Spitze, h = Hoehe im Querschnitt -1 .. 1, quer q -1 .. 1."""
    c, lage = kurve(pts, n)
    pk, rgb, fl = [], [], []
    for i, (p, l) in enumerate(zip(c, lage)):
        t = (c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)]).normalized()
        o = aussen(p) if callable(aussen) else Vector(aussen)
        a = t.cross(o).normalized()
        b = a.cross(t).normalized()
        if b.dot(o) < 0:
            b = -b
        ra, rb = (float(np.interp(l, range(len(radien)), [r[k] for r in radien])) for k in (0, 1))
        for j in range(seg):
            w = 2 * math.pi * j / seg
            q, h = math.cos(w), math.sin(w)
            pk.append(p + a * (ra * q) + b * (rb * (h + kiel * max(0.0, h) ** 5)))
            rgb.append(farbe(l / (len(pts) - 1), h, q))
    for i in range(len(c) - 1):
        for j in range(seg):
            k = (j + 1) % seg
            fl.append((i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j))
    fl.append(tuple(range(seg))[::-1])
    fl.append(tuple((len(c) - 1) * seg + j for j in range(seg)))
    v = [Vector(pk[i]) for i in fl[0]]
    if (v[1] - v[0]).cross(v[2] - v[0]).dot(v[0] - c[0]) < 0:
        fl = [f[::-1] for f in fl]
    S.dazu(pk, fl, rgb, knochen)


def horn_farbe(wurzel, spitze, ab=0.15):
    a, b = lin(wurzel), lin(spitze)

    def fn(u, h, q):
        t = min(1.0, max(0.0, (u - ab) / (0.75 - ab)))
        return (a + (b - a) * t) * (0.88 + 0.18 * h)
    return fn


# =============================================================================
# Panzerplatten
# =============================================================================

T_QUER = (-1.0, -0.92, -0.66, -0.33, 0.0, 0.33, 0.66, 0.92, 1.0)


def plattenrelief(s, t, p):
    return 0.0


def plattenfarbe(g, k_, s, t, ton, p):
    """Farbe einer Platte: s laengs (Wurzel .. Spitze), t quer (-1 .. 1)."""
    hell = max(0.75 * max(0.0, abs(t) - 0.6) / 0.4, 0.90 * max(0.0, s - 0.80) / 0.20, 0.45 * max(0.0, 1 - 6 * abs(t)))
    return (g + (k_ - g) * hell * 0.55) * ton * (0.55 + 0.60 * s)


class Panzer:
    def __init__(self, koerper, kopf):
        self.S = Sammler()
        def bvh(obs):
            pk, fl = [], []
            for o in obs:
                n0 = len(pk)
                pk += [v.co.copy() for v in o.data.vertices]
                fl += [tuple(i + n0 for i in p.vertices) for p in o.data.polygons]
            return BVHTree.FromPolygons(pk, fl)
        self.bvh = bvh([koerper, kopf])
        self.rng = np.random.RandomState(3)
        self.zahl = 0

    def strahl(self, von, richtung):
        ort, _, _, _ = self.bvh.ray_cast(von, Vector(richtung).normalized())
        if ort is None:
            raise RuntimeError('Platte: kein Treffer von %s' % (tuple(von),))
        return ort

    def haut(self, p):
        ort, n, _, _ = self.bvh.find_nearest(p)
        return ort, n

    def normale(self, p):
        """Ueber die Umgebung gemittelt, sonst zittert die Platte mit dem Raster."""
        ort, n, _, _ = self.bvh.find_nearest(p)
        summe = n.copy()
        for a in (X, -X, Y, -Y, Z, -Z):
            summe += self.bvh.find_nearest(ort + a * 0.012)[1]
        return ort, summe.normalized()

    def platte(self, bahn, breite, seite, profil, heben=(0.0015, 0.0075), quer=0.0, zunge=0.0, kiel=0.0016, ns=9, farbe='platte', kante='kante', beide=True):
        """bahn: Punkte auf der Haut von der Wurzel zur Spitze; breite: halbe Breite; profil: [(Lage, Anteil)];
        seite: Richtung von t = +1; quer: so viel hoeher liegt die Seite t = +1 (Ueberlappung quer);
        zunge: um diesen Anteil sind die Raender kuerzer als die Mitte."""
        c, lage = kurve(bahn, 6)
        s_ = np.array(lage) / (len(bahn) - 1)
        def mitte(s):
            i = min(int(np.searchsorted(s_, s, 'right')) - 1, len(c) - 2)
            k = (s - s_[i]) / (s_[i + 1] - s_[i])
            return c[i].lerp(c[i + 1], float(k))
        ss = [k / (ns - 1) for k in range(ns)]
        ss = ss[:-1] + [0.965, 1.0]
        ton = 1.0 + 0.16 * self.rng.uniform(-1, 1)
        g, k_ = lin(farbe), lin(kante)
        oben, unten, rgb = {}, {}, {}
        for i, s in enumerate(ss):
            for j, t in enumerate(T_QUER):
                se = s * (1.0 - zunge * abs(t) ** 2.2)
                p, n = self.normale(mitte(se))
                tau = mitte(min(1.0, se + 0.04)) - mitte(max(0.0, se - 0.04))
                u = tau.cross(n).normalized()
                if u.dot(seite) < 0:
                    u = -u
                w = breite * float(np.interp(s, [a for a, _ in profil], [b for _, b in profil])) * t
                for _ in range(3):                          # ueber die gewoelbte Haut zur Seite gehen
                    p, n = self.haut(p + (u - n * u.dot(n)).normalized() * (w / 3) if abs(w) > 1e-6 else p)
                p, n = self.normale(p)
                h = heben[0] + (heben[1] - heben[0]) * s + quer * (t + 1) / 2 + kiel * (1 - abs(t)) * min(1.0, 4 * s) + plattenrelief(s, t, p)
                rand = abs(t) == 1.0 or i == len(ss) - 1
                oben[i, j] = p + n * (h - (0.0010 if rand else 0.0))
                unten[i, j] = p - n * 0.0035
                rgb[i, j] = plattenfarbe(g, k_, s, t, ton, p)
        for sgn in ((1, -1) if beide else (1,)):
            self._ablegen(oben, unten, rgb, len(ss), len(T_QUER), sgn, k_)
            self.zahl += 1

    def _ablegen(self, oben, unten, rgb, ns, nt, sgn, k_):
        nr = lambda i, j: i * nt + j
        pk = [sp(oben[i, j], sgn) for i in range(ns) for j in range(nt)]
        fa = [rgb[i, j] for i in range(ns) for j in range(nt)]
        fl = [(nr(i, j), nr(i, j + 1), nr(i + 1, j + 1), nr(i + 1, j)) for i in range(ns - 1) for j in range(nt - 1)]
        n0 = len(pk)
        ring = [(0, j) for j in range(nt)] + [(i, nt - 1) for i in range(1, ns)] + [(ns - 1, j) for j in range(nt - 2, -1, -1)] + [(i, 0) for i in range(ns - 2, 0, -1)]
        for a in ring:                                      # eigene Punkte, damit die Kante scharf bleibt
            pk.append(sp(oben[a], sgn))
            pk.append(sp(unten[a], sgn))
            fa += [rgb[a] * 0.70 + k_ * 0.34, lin('platte') * 0.22]
        m = len(ring)
        fl += [(n0 + 2 * i, n0 + 2 * i + 1, n0 + 2 * ((i + 1) % m) + 1, n0 + 2 * ((i + 1) % m)) for i in range(m)]
        mitte = nr(ns // 2, nt // 2)
        a, b, c_ = pk[mitte], pk[mitte + 1], pk[mitte + nt]
        n = self.haut(a)[1]
        if (b - a).cross(c_ - a).dot(n) < 0:
            fl = [f[::-1] for f in fl]
        self.S.dazu(pk, fl, fa)


BLATT = [(0.0, 0.62), (0.12, 0.90), (0.32, 1.0), (0.55, 0.80), (0.75, 0.50), (0.92, 0.20), (1.0, 0.03)]
SCHILD = [(0.0, 0.88), (0.5, 1.0), (0.85, 0.98), (1.0, 0.88)]


def panzer_bauen(koerper, kopf):
    P = Panzer(koerper, kopf)

    def rumpf(grad, z):
        w = math.radians(grad)
        return P.strahl(V(0, float(tab(RUMPF, z, 3)), z), V(math.sin(w), -math.cos(w), 0))

    # Rippenplatten: vom Brustbein im Bogen zur Seite, spitz auslaufend
    for z0, z1, grad, br in ((1.392, 1.408, 56, 0.0190), (1.366, 1.392, 66, 0.0205), (1.334, 1.372, 76, 0.0205), (1.300, 1.348, 90, 0.0195),
                             (1.264, 1.318, 96, 0.0185), (1.229, 1.286, 92, 0.0175), (1.195, 1.252, 86, 0.0165), (1.162, 1.216, 82, 0.0160),
                             (1.128, 1.180, 82, 0.0160), (1.094, 1.142, 86, 0.0165)):
        bahn = [rumpf(2 + (grad - 2) * t, z0 + (z1 - z0) * t ** 1.25) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        P.platte(bahn, br, -Z, BLATT, heben=(0.0030, 0.0050), quer=0.0070, kiel=0.0030, ns=11)
    # Becken: vom Schritt nach aussen oben
    for z0, z1, grad, br in ((1.052, 1.104, 104, 0.0190), (1.012, 1.070, 116, 0.0225), (0.968, 1.032, 108, 0.0215), (0.930, 0.992, 78, 0.0170)):
        bahn = [rumpf(4 + (grad - 4) * t, z0 + (z1 - z0) * t ** 1.1) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        P.platte(bahn, br, -Z, BLATT, heben=(0.0030, 0.0050), quer=0.0080, kiel=0.0030, ns=11)
    # Mitte: schmal auf dem Brustbein, breit am Bauch, unten ein Blatt ueber dem Schritt
    for i, (z, br, lang) in enumerate(((1.392, 0.0100, 0.040), (1.360, 0.0110, 0.040), (1.328, 0.0125, 0.042), (1.296, 0.0150, 0.044), (1.264, 0.0200, 0.046),
                                       (1.231, 0.0260, 0.047), (1.198, 0.0300, 0.047), (1.165, 0.0320, 0.047), (1.132, 0.0335, 0.047), (1.099, 0.0350, 0.048),
                                       (1.065, 0.0360, 0.050), (1.030, 0.0350, 0.052))):
        P.platte([rumpf(0, z), rumpf(0, z - lang / 2), rumpf(0, z - lang)], br, X, SCHILD, heben=(0.0065, 0.0115), zunge=0.34, kiel=0.0022, ns=6, beide=False)
    P.platte([rumpf(0, z) for z in (0.994, 0.958, 0.922, 0.892)], 0.0330, X, [(0, 0.8), (0.2, 1.0), (0.6, 0.74), (0.9, 0.24), (1, 0.05)], heben=(0.0060, 0.0085), ns=8, beide=False)
    # Ruecken: eine Kette von Schilden vom Hinterkopf bis auf den Schwanz
    kette = [(P.strahl(V(0, y, z), V(0, 1, 0.12)), b) for y, z, b in ((0.012, 1.752, 0.022), (0.020, 1.700, 0.0265), (0.032, 1.640, 0.0285), (0.036, 1.580, 0.0290), (0.030, 1.520, 0.0310))]
    kette += [(rumpf(180, z), b) for z, b in ((1.455, 0.036), (1.390, 0.041), (1.320, 0.041), (1.250, 0.038), (1.180, 0.037), (1.110, 0.041), (1.060, 0.047))]
    for t in (1.0, 1.6, 2.2, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0):
        m, tang, r = schwanz_punkt(t)
        kette.append((P.strahl(m, V(0, -tang.z, tang.y)), min(0.052, r * 0.95)))
    pts, lage = kurve([a for a, _ in kette], 14)
    weg = np.concatenate([[0], np.cumsum([(b - a).length for a, b in zip(pts, pts[1:])])])
    br_an = np.interp(lage, range(len(kette)), [b for _, b in kette])

    def an(w):
        i = min(int(np.searchsorted(weg, w, 'right')) - 1, len(pts) - 2)
        return pts[i].lerp(pts[i + 1], float((w - weg[i]) / max(1e-6, weg[i + 1] - weg[i])))
    w = 0.0
    while w < weg[-1] - 0.03:
        b = float(np.interp(w, weg, br_an))
        schritt = 0.022 + 0.42 * b
        lang = min(schritt * 1.45, weg[-1] - w)
        P.platte([an(w), an(w + lang / 2), an(w + lang)], b, X, SCHILD, heben=(0.0015, 0.0115), zunge=0.24, kiel=0.0034, ns=6, beide=False)
        w += schritt
    # Schultern: grosses Blatt vom Halsansatz auf den Oberarm, darunter ein kleineres
    schulter, ellbogen, hand, d, f = arm_punkte(1)
    P.platte([P.haut(q)[0] for q in (V(0.040, 0.060, 1.440), V(0.085, 0.052, 1.448), V(0.130, 0.036, 1.440), V(0.176, 0.026, 1.412), schulter + d * 0.115 + V(0.02, 0.012, 0.02))],
             0.0360, -Y, [(0, 0.5), (0.25, 0.8), (0.55, 1.0), (0.78, 0.66), (0.93, 0.24), (1, 0.03)], heben=(0.0005, 0.0060), kiel=0.0030, ns=11)
    P.platte([P.haut(q)[0] for q in (V(0.034, 0.052, 1.462), V(0.066, 0.036, 1.468), V(0.100, 0.022, 1.458), V(0.140, 0.008, 1.448))],
             0.0240, -Y, BLATT, heben=(0.0010, 0.0050), kiel=0.0020, ns=9)
    # Oberschenkel: acht breite Schilde vorn aussen
    for i in range(8):
        u0, lang = 0.115 + 0.102 * i, 0.150
        w = math.radians(31 - 1.2 * i)
        r = V(math.sin(w), -math.cos(w), 0)
        bahn = [P.strahl(bein_achse(u0 + lang * t), r) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, (0.040, 0.050, 0.0545, 0.0555, 0.0545, 0.051, 0.046, 0.038)[i], X, SCHILD, heben=(0.0020, 0.0130), zunge=0.20, kiel=0.0012, ns=6)
    # Unterarm aussen
    _, innen, vorn = hand_achsen(1)
    for i in range(5):
        a = 0.030 + 0.045 * i
        bahn = [P.strahl(ellbogen + f * (a + 0.062 * t), -innen + Y * 0.35) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, (0.0200, 0.0225, 0.0220, 0.0200, 0.0175)[i], Y, SCHILD, heben=(0.0015, 0.0070), zunge=0.24, ns=6)
    # Lauf und Zehen
    for i in range(6):
        u0 = 2.40 + 0.098 * i
        bahn = [P.strahl(bein_achse(min(3.0, u0 + 0.135 * t)), V(0.10, -1, 0.10 + 0.5 * max(0, u0 - 2.6))) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, 0.0200 + 0.0016 * i, X, SCHILD, heben=(0.0010, 0.0052), zunge=0.22, kiel=0.0008, ns=5)
    for i in range(len(ZEHEN)):
        n = 5 if i < 3 else 3
        for j in range(n):
            t0 = 0.02 + 0.92 * j / n
            bahn = [P.strahl(zehe_punkt(i, min(1.0, t0 + 1.28 / n * 0.92 * t)), Z) for t in (0.0, 0.5, 1.0)]
            P.platte(bahn, zehe_dicke(i, t0) * 0.84, X, SCHILD, heben=(0.0008, 0.0042), zunge=0.25, kiel=0.0006, ns=5)
    E.log('  Panzer: %d Platten, %d Punkte' % (P.zahl, len(P.S.pk)))
    return P.S


# =============================================================================
# Kopfkamm, Dornen, Krallen, Gebiss, Augen
# =============================================================================

KNIEDORN = (1.0, 1.0)       # Laenge und Dicke des Dorns am Knie


def anbauten(S):
    """Alles Starre: fuegt dem Sammler Rohre hinzu, je mit seinem Knochen."""
    kt, k, kh = lin('kamm_tief'), lin('kamm'), lin('kamm_hell')
    herz = welt(0, 0.040, 0.035)

    def raus(p):
        return p - V(0, herz.y, herz.z)

    def kamm(u, h, q):
        c = kt + (k - kt) * min(1.0, 0.25 + 1.0 * u)
        streif = max(0.0, 1 - ((abs(q) - 0.52) / 0.20) ** 2) * (h > 0) * max(0.0, 1 - abs(2.2 * u - 0.9)) * (0.75 + 0.25 * math.sin(60 * u))
        c = c + (kh - c) * 0.62 * max(0.0, streif)
        c = c + (kh - c) * 0.35 * max(0.0, u - 0.80) / 0.20
        return c * (0.42 + 0.62 * (h * 0.5 + 0.5) ** 1.5)

    def klinge(pts, radien, knochen='head', farbe=kamm, seg=14, kiel=0.55, s=1):
        rohr(S, [sp(welt(*p), s) for p in pts], radien, raus, farbe, knochen, seg, 4, kiel)

    klinge([(0, 0.164, 0.006), (0, 0.160, 0.030), (0, 0.146, 0.060), (0, 0.118, 0.093), (0, 0.082, 0.117), (0, 0.052, 0.140)],
           [(0.0080, 0.0050), (0.0150, 0.0070), (0.0135, 0.0080), (0.0105, 0.0085), (0.0080, 0.0070), (0.0008, 0.0008)])
    for s in (1, -1):
        klinge([(0.013, 0.150, 0.040), (0.0155, 0.128, 0.074), (0.0190, 0.094, 0.103), (0.0220, 0.052, 0.120), (0.0255, 0.014, 0.138), (0.0275, -0.008, 0.166)],
               [(0.0060, 0.0050), (0.0100, 0.0080), (0.0115, 0.0105), (0.0115, 0.0110), (0.0085, 0.0085), (0.0007, 0.0007)], s=s)
        klinge([(0.0230, 0.137, 0.044), (0.0290, 0.112, 0.074), (0.0360, 0.078, 0.095), (0.0425, 0.044, 0.108), (0.0500, 0.014, 0.138)],
               [(0.0050, 0.0045), (0.0085, 0.0070), (0.0100, 0.0090), (0.0090, 0.0080), (0.0007, 0.0007)], s=s)
        klinge([(0.0340, 0.112, 0.064), (0.0410, 0.086, 0.083), (0.0500, 0.054, 0.092), (0.0620, 0.026, 0.114)],
               [(0.0045, 0.0040), (0.0078, 0.0070), (0.0080, 0.0070), (0.0006, 0.0006)], s=s)
        klinge([(0.0420, 0.108, 0.066), (0.0480, 0.092, 0.080), (0.0530, 0.078, 0.098)], [(0.0050, 0.0040), (0.0048, 0.0042), (0.0005, 0.0005)], s=s)
        dorn = horn_farbe('dorn', 'dorn')

        def grau(u, h, q):
            return dorn(u, h, q) * (1.0 + 1.6 * max(0.0, h) * (0.3 + u))
        klinge([(0.0440, 0.028, 0.038), (0.0600, 0.014, 0.042), (0.0740, -0.006, 0.048), (0.0840, -0.030, 0.062)],
               [(0.0150, 0.0150), (0.0135, 0.0130), (0.0085, 0.0080), (0.0007, 0.0007)], farbe=grau, kiel=0.15, s=s)
        klinge([(0.0520, 0.006, -0.004), (0.0640, -0.004, -0.004), (0.0740, -0.018, -0.001), (0.0810, -0.032, 0.006)],
               [(0.0095, 0.0095), (0.0085, 0.0085), (0.0052, 0.0052), (0.0006, 0.0006)], farbe=grau, kiel=0.15, s=s)
        klinge([(0.0420, 0.034, -0.030), (0.0530, 0.022, -0.033), (0.0620, 0.008, -0.034), (0.0680, -0.008, -0.031)],
               [(0.0095, 0.0095), (0.0085, 0.0085), (0.0052, 0.0052), (0.0006, 0.0006)], 'jaw', grau, kiel=0.15, s=s)
        for x, f, r in ((0.0110, 0.142, 0.0050), (0.0150, 0.120, 0.0042)):          # Kinnhaken
            rohr(S, [sp(welt(x, f, -0.026), s), sp(welt(x * 1.1, f + 0.001, -0.039), s), sp(welt(x * 1.15, f - 0.007, -0.052), s)],
                 [(r, r), (r * 0.75, r * 0.75), (0.0005, 0.0005)], Y, grau, 'jaw', 8, 3)
        zahn = horn_farbe('zahn', 'zahn')
        for f, l in ((0.058, 0.006), (0.078, 0.007), (0.098, 0.0075), (0.118, 0.008), (0.136, 0.0095)):
            x = float(tab(SCHNAUZE, f, 3)) - 0.0062
            rohr(S, [sp(welt(x, f, 0.000), s), sp(welt(x - 0.001, f, -0.005 - l), s)], [(0.0022, 0.0022), (0.0003, 0.0003)], Y, zahn, 'head', 6, 2)
        for f, l in ((0.068, 0.006), (0.088, 0.006), (0.108, 0.007), (0.128, 0.008)):
            x = float(tab(KIEFER, f, 3)) - 0.0078
            rohr(S, [sp(welt(x, f, -0.012), s), sp(welt(x - 0.001, f, -0.004 + l * 0.5), s)], [(0.0022, 0.0022), (0.0003, 0.0003)], Y, zahn, 'jaw', 6, 2)
        # Knie, Ferse, Ellbogen
        e = '.L' if s > 0 else '.R'
        kralle = horn_farbe('tief', 'kralle', 0.0)
        q = sp(KNIE, s)
        a = q + V(0.006 * s, -0.030, -0.006)
        lang, dick = KNIEDORN
        rohr(S, [a, a + V(0.005 * s, -0.034, -0.006) * lang, a + V(0.010 * s, -0.058, -0.020) * lang, a + V(0.013 * s, -0.070, -0.050) * lang],
             [(0.0250 * dick, 0.0250 * dick), (0.0165 * dick, 0.0180 * dick), (0.0098 * dick, 0.0115 * dick), (0.0006, 0.0006)], Z, kralle, 'shin' + e, 12, 4, 0.2)
        q = sp(HOCKE, s)
        rohr(S, [q + V(0, 0.022, 0.016), q + V(0, 0.046, 0.020), q + V(0, 0.066, 0.012), q + V(0, 0.080, -0.012)],
             [(0.0150, 0.0160), (0.0105, 0.0120), (0.0065, 0.0080), (0.0006, 0.0006)], Z, kralle, 'foot' + e, 12, 4, 0.2)
        # Krallen
        blass = horn_farbe('platte', 'kralle', 0.0)
        for i, (x0, grad, lang, kr, dick) in enumerate(ZEHEN):
            a, b = zehe_punkt(i, 0.80), zehe_punkt(i, 1.0)
            r = V(b.x - a.x, b.y - a.y, 0).normalized()
            pts = [b - r * 0.010 + Z * 0.002, b + r * kr * 0.22 + Z * 0.0075, b + r * kr * 0.60 + Z * 0.0045, V(b.x, b.y, 0) + r * kr + Z * 0.0020]
            rohr(S, [sp(p, s) for p in pts], [(0.0100 * dick, 0.0125 * dick), (0.0090 * dick, 0.0115 * dick), (0.0055 * dick, 0.0075 * dick), (0.0006, 0.0006)],
                 Z, blass, 'toe' + e, 10, 4, 0.25)
        innen = hand_achsen(1)[1]
        for pk, r1, r2 in finger_punkte():
            p = pk[-1][0]
            pts = [p - r1 * 0.006, p + r1 * 0.010 - innen * 0.001, p + r1 * 0.014 + r2 * 0.012, p + r1 * 0.014 + r2 * 0.032]
            rohr(S, [sp(a, s) for a in pts], [(0.0068, 0.0074), (0.0062, 0.0070), (0.0040, 0.0048), (0.0005, 0.0005)], sp(-innen, s), blass, 'hand' + e, 8, 3, 0.2)
    # Rachen und Zunge
    dunkel = lin('maul') * 0.35
    rohr(S, [welt(0, 0.012, 0.000), welt(0, 0.024, 0.000), welt(0, 0.040, 0.000), welt(0, 0.050, 0.000)],
         [(0.010, 0.004), (0.036, 0.018), (0.034, 0.016), (0.008, 0.003)], Z, lambda u, h, q: dunkel, 'head', 14, 4)
    zunge = lin('zunge')
    rohr(S, [welt(0, 0.034, -0.0125), welt(0, 0.070, -0.0095), welt(0, 0.105, -0.0100), welt(0, 0.132, -0.0105)],
         [(0.0140, 0.0030), (0.0150, 0.0040), (0.0110, 0.0034), (0.0020, 0.0012)], Z, lambda u, h, q: zunge * (0.7 + 0.3 * h), 'jaw', 12, 4)
    augen(S)


def augen(S):
    """Augapfel aus Ringen um die Blickachse; blaue Iris, senkrechter Schlitz, Lichtpunkt."""
    n, u, v = auge_achsen()
    m = auge_mitte()
    blick = (n + V(-0.16, 0.12, -0.04)).normalized()
    hoch = (v - blick * v.dot(blick)).normalized()
    quer = blick.cross(hoch)
    iris, rand, pup = lin('iris'), lin('iris_rand'), lin('pupille')
    for s in (1, -1):
        pk, rgb, fl = [], [], []
        winkel = np.radians(np.concatenate([[0.01], np.linspace(3, 60, 24), [72, 95]]))
        seg = 48
        for w in winkel:
            for j in range(seg):
                t = 2 * math.pi * j / seg
                a, b = math.sin(w) * math.cos(t), math.sin(w) * math.sin(t)      # quer, hoch
                p = m + (blick * math.cos(w) + quer * a + hoch * b) * AUGE_R
                pk.append(sp(welt(*p), s))
                g = math.degrees(w)
                strahl = 0.5 + 0.5 * math.sin(t * 17 + 3 * math.sin(t * 5))
                c = iris * (0.75 + 0.55 * strahl * st(12, 34, g)) + (np.array([0.25, 0.55, 0.9]) * 0.5) * st(0.30, -0.45, b)
                c = c + (rand - c) * float(st(36, 47, g))
                c = c + (pup - c) * float(st(52, 58, g))
                schlitz = abs(a) / (0.115 * max(0.02, 1 - (b / 0.74) ** 2)) if abs(b) < 0.74 else 9.0
                c = c + (pup - c) * float(st(1.25, 0.85, schlitz))
                rgb.append(c)
        for i in range(len(winkel) - 1):
            for j in range(seg):
                k = (j + 1) % seg
                f = (i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j)
                fl.append(f)
        w0 = [Vector(pk[i]) for i in fl[5 * seg]]
        if (w0[1] - w0[0]).cross(w0[2] - w0[0]).dot(w0[0] - sp(welt(*m), s)) < 0:
            fl = [f[::-1] for f in fl]
        S.dazu(pk, fl, rgb, 'head')
        p = m + (blick * 0.93 + hoch * 0.30 + quer * 0.20).normalized() * (AUGE_R - 0.0004)
        q = sp(welt(*p), s)
        bm = bmesh.new()
        E.kugel(bm, q, (0.0026,) * 3, seg=10)
        bm.verts.index_update()
        S.dazu([x.co.copy() for x in bm.verts], [[x.index for x in f_.verts] for f_ in bm.faces], [lin('glanz')] * len(bm.verts), 'head')
        bm.free()


# =============================================================================
# Kragen: zwei Faecher aus Rippen, dazwischen Haut in der Stammesfarbe
# =============================================================================

# Rippen von oben nach unten: (Winkel ueber der Waagerechten, Laenge, nach hinten, Wurzel x, f, z)
RIPPEN = [(60.0, 0.062, 0.74, 0.030, -0.024, 0.078), (17.0, 0.194, 0.64, 0.044, -0.022, 0.064), (-12.0, 0.222, 0.55, 0.049, -0.018, 0.044),
          (-36.0, 0.232, 0.46, 0.050, -0.012, 0.022), (-61.0, 0.226, 0.32, 0.048, -0.006, -0.004), (-81.0, 0.212, 0.16, 0.042, -0.002, -0.026)]
KRAGEN_PIVOT = (0.040, -0.014, 0.020)
SPITZEN = ((0.0, 0.17, 0.040), (0.34, 0.120, 0.024), (0.66, 0.120, 0.021), (1.0, 0.17, 0.040))       # Zacken am Rand: Lage, halbe Breite, Laenge


def rippe(i):
    """Wurzel und Richtung (Welt, linke Seite)."""
    grad, lang, hinten, x, f, z = RIPPEN[i]
    w = math.radians(grad)
    return welt(x, f, z), V(math.cos(w), hinten, math.sin(w)).normalized(), lang


def kragen_bauen(S):
    tuch = np.array([0.80, 0.80, 0.80])
    gruen, hell, spitze, fuge = lin('tief'), lin('grund'), lin('kamm_hell'), 0.30
    nr, na = 58, 24
    for s, e in ((1, '.L'), (-1, '.R')):
        for i in range(len(RIPPEN) - 1):
            (a0, r0, l0), (a1, r1, l1) = rippe(i), rippe(i + 1)
            nach_hinten = r0.cross(r1).normalized()
            if nach_hinten.y < 0:
                nach_hinten = -nach_hinten
            vorn, hinten, rgb, maske = [], [], [], []
            for j in range(na + 1):
                a = j / na
                r = (r0 * (1 - a) + r1 * a).normalized()
                fuss = a0.lerp(a1, a)
                bogen = math.sin(math.pi * a)
                lang = (l0 + (l1 - l0) * a) * (1 - 0.10 * bogen)
                zack = max(h * max(0.0, 1 - abs(a - m) / b) for m, b, h in SPITZEN)
                for k in range(nr + 1):
                    u = k / nr
                    weg = lang * u + zack * max(0.0, (u - 0.86) / 0.14)
                    p = fuss + r * weg + nach_hinten * (0.044 * (0.7 * bogen + 0.3 * bogen ** 4) * (weg / 0.21) ** 1.2) + Y * (0.030 * u * u)
                    # Schuppen wie Dachziegel, die Spitze zeigt nach aussen
                    reihe = weg / 0.0135
                    quer = (a - 0.5) * (r1 - r0).length * (weg + 0.045) / 0.0125
                    zeile = math.floor(reihe)
                    q = (quer + 0.5 * (zeile % 2)) % 1.0 - 0.5
                    v = reihe - zeile
                    bogen_s = 0.62 + 0.38 * math.sqrt(max(0.0, 1 - (2 * q) ** 2))        # Unterkante der Schuppe
                    if v > bogen_s:                                                       # schon die naechste Schuppe darunter
                        q = (q + 1.0) % 1.0 - 0.5
                        v -= 1.0
                        kante = 0.0
                    else:
                        kante = min(1.0, (bogen_s - v) / 0.16)
                    ton = 0.62 + 0.42 * max(0.0, v) if v >= 0 else 0.52
                    ton *= 0.30 + 0.70 * kante if v >= 0 else 0.9
                    saum = max(float(st(0.90, 0.985, u)), 0.0)
                    wurzel = float(st(0.52, 0.10, u))
                    m = (1 - saum) * (1 - 0.85 * wurzel)
                    c = tuch * ton * m + (gruen * (0.7 + 0.5 * ton)) * (1 - m)
                    c = c + (spitze * (0.55 + 0.5 * min(1.0, zack / 0.02)) - c) * saum
                    dick = 0.0016 + 0.0010 * (1 - u) + (0.0012 * kante * (0.4 + v) if v >= 0 else 0.0)
                    vorn.append(sp(p - nach_hinten * dick, s))
                    hinten.append(sp(p + nach_hinten * dick, s))
                    rgb.append(c)
                    maske.append(m)
            n = nr + 1
            fl = [(j * n + k, j * n + k + 1, (j + 1) * n + k + 1, (j + 1) * n + k) for j in range(na) for k in range(nr)]
            v0, v1, v2 = (Vector(vorn[x]) for x in fl[nr // 2][:3])
            if (v1 - v0).cross(v2 - v0).dot(sp(-nach_hinten, s)) < 0:
                fl = [f[::-1] for f in fl]
            S.dazu(vorn, fl, rgb, 'kragen' + e, maske)
            S.dazu(hinten, [f[::-1] for f in fl], [c * 0.80 for c in rgb], 'kragen' + e, maske)
            rand = [j * n + nr for j in range(na + 1)]
            S.dazu([vorn[x] for x in rand] + [hinten[x] for x in rand],
                   [(x, x + 1, x + na + 2, x + na + 1) for x in range(na)], [rgb[x] for x in rand] * 2, 'kragen' + e)
        for i in range(len(RIPPEN)):
            a0, r0, l0 = rippe(i)
            pts = [a0 - r0 * 0.020] + [a0 + r0 * (l0 * u) + Y * (0.030 * u * u - 0.0015) for u in (0.10, 0.35, 0.65, 0.92)] + [a0 + r0 * (l0 + 0.034) + Y * 0.032]

            def farbe(u, h, q):
                c = (hell * 0.75 + gruen * 0.25) * (0.80 + 0.20 * math.sin(u * 130))
                return (c + (spitze - c) * max(0.0, (u - 0.72) / 0.28)) * (0.70 + 0.30 * h)
            rohr(S, [sp(p, s) for p in pts], [(0.0125, 0.0120), (0.0110, 0.0100), (0.0078, 0.0070), (0.0056, 0.0052), (0.0046, 0.0046), (0.0005, 0.0005)],
                 -Y, farbe, 'kragen' + e, 10, 5, 0.25)


# =============================================================================
# Skelett und Gewichte
# =============================================================================

def skelett_bauen():
    ko = KOPF_ORT
    k = [
        ('hips', None, V(0, 0.010, 1.010), V(0, 0.004, 1.140)),
        ('spine', 'hips', V(0, 0.004, 1.140), V(0, -0.006, 1.295)),
        ('chest', 'spine', V(0, -0.006, 1.295), V(0, 0.010, 1.450)),
        ('neck', 'chest', V(0, 0.014, 1.458), ko.copy()),
        ('head', 'neck', ko.copy(), ko + V(0, 0, 0.130)),
        ('jaw', 'head', welt(0, *GELENK), welt(0, 0.150, -0.016)),
        ('kragen.L', 'head', welt(*KRAGEN_PIVOT), welt(*KRAGEN_PIVOT) + V(0.10, 0.05, 0)),
        ('kragen.R', 'head', sp(welt(*KRAGEN_PIVOT), -1), sp(welt(*KRAGEN_PIVOT) + V(0.10, 0.05, 0), -1)),
    ]
    k += [('flap_front', 'hips', V(0, -0.090, 1.010), V(0, -0.090, 0.800)), ('flap_back', 'hips', V(0, 0.130, 1.010), V(0, 0.130, 0.800))]     # erwartet bewegung.py
    vor = 'hips'
    for i, (a, b) in enumerate(SCHWANZ_KNOCHEN):
        k.append(('tail%d' % (i + 1), vor, schwanz_punkt(a)[0], schwanz_punkt(b)[0]))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s)
        L = fuss_lage(s)[0]
        k += [('shoulder' + e, 'chest', V(0.030 * s, 0.006, 1.415), schulter), ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
              ('forearm' + e, 'upper_arm' + e, ellbogen, hand), ('hand' + e, 'forearm' + e, hand, hand + f * 0.090),
              ('thigh' + e, 'hips', hu, kn), ('shin' + e, 'thigh' + e, kn, kc), ('foot' + e, 'shin' + e, kc, L(*BALLEN)),
              ('toe' + e, 'foot' + e, L(*BALLEN), L(0, -0.250, 0.020))]
    arm = bpy.data.armatures.new('Skelett')
    ob = bpy.data.objects.new('Skelett', arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for name, eltern, kopf, ende in k:
        b = arm.edit_bones.new(name)
        b.head, b.tail, b.roll = kopf, ende, 0.0
        if eltern:
            b.parent = arm.edit_bones[eltern]
            b.use_connect = (arm.edit_bones[eltern].tail - kopf).length < 1e-5
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in ('flap_front', 'flap_back'):
        arm.bones[n].use_deform = False
    return ob


class Gewichte:
    """Bone Heat auf einem groben Netz derselben Form; alle feinen Teile lesen dort ab. Am Hals eine feste Rampe,
    damit Kopf- und Koerpernetz an der Naht gleich gehen, an der Hand starr ab dem Handgelenk."""

    def __init__(self, skelett):
        def feld(p):
            return np.minimum(koerper_feld(p), ei(p, KOPF_ORT + V(0, -0.045, 0.045), (0.060, 0.080, 0.070)))
        ob = netz('Grob', feld, (0, -0.30, -0.03), (0.76, 0.74, 1.84), 0.0085)
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        skelett.select_set(True)
        bpy.context.view_layer.objects.active = skelett
        fest = ('jaw', 'kragen.L', 'kragen.R')
        for n in fest:
            skelett.data.bones[n].use_deform = False
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
        for n in fest:
            skelett.data.bones[n].use_deform = True
        namen = [g.name for g in ob.vertex_groups]
        self.w = [{namen[g.group]: g.weight for g in v.groups if g.weight > 0.004} for v in ob.data.vertices]
        leer = sum(1 for w in self.w if not w)
        if leer:
            raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
        self.kd = KDTree(len(self.w))
        for v in ob.data.vertices:
            self.kd.insert(v.co, v.index)
        self.kd.balance()
        bpy.data.objects.remove(ob)
        self.hand = {}
        for s, e in ((1, '.L'), (-1, '.R')):
            a = arm_punkte(s)
            self.hand[e] = (a[2], a[4])

    def __call__(self, p):
        w = {}
        for co, i, dist in self.kd.find_n(p, 5):
            f = 1.0 / (dist + 2e-3) ** 2
            for n, x in self.w[i].items():
                w[n] = w.get(n, 0.0) + x * f
        if abs(p.x) < 0.10 and p.z > 1.50:
            t = float(st(1.612, 1.672, p.z))
            u = float(st(1.50, 1.56, p.z))
            summe = sum(w.values())
            w = {n: x / summe * (1 - u) for n, x in w.items()}
            w['neck'] = w.get('neck', 0.0) + u * (1 - t)
            w['head'] = w.get('head', 0.0) + u * t
        e = '.L' if p.x > 0 else '.R'
        hand, f = self.hand[e]
        t = float(st(-0.012, 0.022, (p - hand).dot(f)))
        if t > 0 and abs(p.x) > 0.40:
            summe = sum(w.values())
            w = {n: x / summe * (1 - t) for n, x in w.items()}
            w['hand' + e] = w.get('hand' + e, 0.0) + t
        summe = sum(w.values())
        w = {n: x / summe for n, x in w.items() if x / summe > 0.01}
        summe = sum(w.values())
        return {n: x / summe for n, x in w.items()}

    def binden(self, ob, skelett):
        gruppen = {}
        for v in ob.data.vertices:
            for n, x in self(v.co).items():
                if n not in gruppen:
                    gruppen[n] = ob.vertex_groups.new(name=n)
                gruppen[n].add([v.index], x, 'REPLACE')
        E._binden(ob, skelett)


# =============================================================================
# Zusammenbau
# =============================================================================

def figur_bauen():
    grob = 2.0 if 'grob' in E.ARGS else 1.0         # -- drachenmaid_natur entwurf grob: schnelle Probe
    skelett = skelett_bauen()
    haut = Gewichte(skelett)
    koerper = netz('Koerper', koerper_feld, (0, -0.30, -0.03), (0.76, 0.74, SCHNITT + 0.03), WEITE * grob, lambda c: c[:, 2] > SCHNITT + 0.002)
    kopf = netz('Kopf', kopf_feld, (0, -0.22, SCHNITT - 0.02), (0.10, 0.12, 1.86), WEITE_KOPF * grob, lambda c: c[:, 2] < SCHNITT - 0.002)
    kiefer = netz('Kiefer', kiefer_feld, (0, -0.22, 1.56), (0.08, 0.06, 1.74), WEITE_KOPF * grob)
    S = panzer_bauen(koerper, kopf)
    haut_schuppen(koerper)
    kopf_schuppen(kopf, False)
    kopf_schuppen(kiefer, True)
    anbauten(S)
    kragen = Sammler()
    kragen_bauen(kragen)
    haut.binden(koerper, skelett)
    haut.binden(kopf, skelett)
    kiefer.vertex_groups.new(name='jaw').add(list(range(len(kiefer.data.vertices))), 1.0, 'REPLACE')
    E._binden(kiefer, skelett)
    teile = [koerper, kopf, kiefer, S.objekt('Panzer', skelett, haut), kragen.objekt('Kragen', skelett, haut)]
    for ob in teile:
        ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
        ob.data.materials.append(F.punktfarben_material('koerper', 0.50))
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.vertices)) for o in teile))
    atem = Atem('Atem')
    E.FLAMMEN[:] = [atem]
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, HOCKE, {o.name: o for o in teile + atem.obs})
    figur.nach = [atem_stellen(atem)]
    return figur


class Atem(echse.Atem):
    """Flammenatem der ersten Drachenmaid; hier brauchen auch die Flammen eine Farbe je Punkt."""

    def richten(self, weg):
        super().richten(weg)
        for ob, (farbe_n, *_) in zip(self.obs, echse.ATEM_SCHALEN):
            if 'maske' not in ob.data.color_attributes:
                attribute(ob, np.array(E.farbe(farbe_n)))


def atem_stellen(atem):
    def nach(fig, p):
        laenge = p.fx.get('atem', 0.0)
        if laenge < 0.03:
            atem.stellen(V(0, 0, 0), V(0, -1, 0), 0.0, 0.0)
            return
        mk, mj = fig.starr('head'), fig.starr('jaw')
        d = (mk.to_3x3() @ (_DREH @ V(0, -1, 0))).normalized() + (mj.to_3x3() @ (_DREH @ V(0, -1, 0))).normalized()
        atem.stellen((mk @ welt(0, 0.138, -0.002) + mj @ welt(0, 0.134, -0.008)) / 2, d, echse.ATEM_LAENGE * laenge, p.fx.get('phase', 0.0))
    return nach


# =============================================================================
# Bilder
# =============================================================================

def _aktiv(name):
    for ob in bpy.context.scene.objects:
        if ob.type == 'MESH' and name in ob.data.color_attributes:
            ob.data.color_attributes.active_color = ob.data.color_attributes[name]


def aufnehmen(pfad, linie):
    """Ersatz fuer einheit_bauen.aufnehmen_comic: Farbe und Stammesfarbe je Punkt, weiches Licht, keine Linien
    im Inneren. Die Haut des Kragens steht hell im Bild, die Maske sagt, wie viel Stammesfarbe darauf kommt."""
    weg = bpy.context.scene.camera.rotation_euler.to_matrix() @ V(0, 0, 1)
    for fl in E.FLAMMEN:
        fl.richten(weg)
    sh = bpy.context.scene.display.shading
    sh.light, sh.color_type, sh.show_cavity = 'FLAT', 'VERTEX', False
    _aktiv('maske')
    maske = E.aufnehmen(pfad)[:, :, 0]
    _aktiv('farbe')
    flach = E.aufnehmen(pfad)
    sh.light, sh.color_type, sh.show_cavity = 'STUDIO', 'SINGLE', True
    sh.single_color = (1.0, 1.0, 1.0)
    licht = E.aufnehmen(pfad)[:, :, :3].mean(axis=2) / E.LICHT_BEZUG
    drin = flach[:, :, 3] > 0.5
    maske = np.where(drin, np.clip(maske, 0, 1) ** 2.2, 0.0)         # das Bild ist sRGB, die Maske war linear
    glut = np.zeros(drin.shape, dtype=bool)
    for n in E.GLUT:
        glut |= np.abs(flach[:, :, :3] - E._srgb(n)).max(axis=2) < 0.03
    glut &= drin & (maske < 0.05)
    hell = np.interp(licht, (0.15, 0.55, 0.90, 1.12, 1.35), (0.42, 0.74, 1.04, 1.24, 1.38))
    if max(drin.shape) == E.ZELLE_H * E.FACH:                        # Spielgroesse
        hell = hell * 1.16
    hell[glut] = 1.0
    aus = flach.copy()
    aus[:, :, :3] = np.clip(aus[:, :, :3] * hell[:, :, None], 0, 1)
    return aus, maske.astype(np.float32), glut.astype(np.float32)


TOENE = {'gruen': (0.35, 0.85, 0.40)}


def kopf_bilder(name, kam, figur):
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten; oben ruhig, unten mit offenem Maul."""
    from echse_clips import maul, stand
    reihen = []
    for offen in (0.0, 30.0):
        figur.setzen(E.bewegung.P(E.bewegung.pose(stand(), maul(offen))))
        teile = []
        for drehung in (0, 40, 90, 150):
            E.kamera_stellen(kam, drehung, 6, V(0, -0.01, 1.70), 0.62, (1200, 1200))
            a, m, g = aufnehmen(E.TMP, 3)
            gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN['blau']), 3, glut=g)
            teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
        reihen.append(np.concatenate(teile, axis=1))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), np.concatenate(reihen, axis=0))
    figur.setzen(E.bewegung.P(stand()))
