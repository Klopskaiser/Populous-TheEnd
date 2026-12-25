# -*- coding: utf-8 -*-
"""Feiner menschlicher Oberkoerper fuer das Kampagnenmenue (Lamia, Harpie), seit 2026-12-23.

Nutzervorgabe 2026-12-23: Gesicht, Haende, Haare und Brustform der beiden waren zu grob. Hier stehen
die gemeinsamen Teile: Kopf mit Lidern, Nase, Lippen, Ohren, Unterkiefer und Augaepfeln, Rumpf mit
Schluesselbein, Schulterblaettern, natuerlicher Brust und Bauchnabel, Hand mit Gelenken und Naegeln, Haar aus vielen
duennen Straehnen. lamia_fein.py und harpie_fein.py setzen sie auf die Figuren der Sheets.

Technik wie in wolf_wild.py: Abstandsfelder, Netz aus Surface Nets, Farbe je Punkt (Attribut `farbe`).
Koerper und Kopf sind EIN Feld (feld()), das zweimal mit verschiedener Weite vernetzt wird; am Hals
ueberlappen sich die Netze deshalb ohne sichtbare Naht.

Kopfmass K: x zur Seite, f nach vorn, z hoch; Ursprung auf der Augenlinie zwischen den Ohren. Die
Augenlinie liegt in der Mitte zwischen Kinn (-0,108) und Scheitel (0,112).
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import wolf_wild as WW
from wolf_wild import ei, feld_netz, kegel, mische, netz_objekt, punkte, rauschen, st, weich_max, weich_min

E = None            # einheit_bauen (Baukasten); von dort gesetzt
HALS_SCHNITT = 1.452        # darueber gehoert die Haut zum Kopfnetz


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)


def srgb(h):
    h = h.lstrip('#')
    return np.array([E._linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)])


# =============================================================================
# Vorgaben je Figur
# =============================================================================

class Mass:
    """Masse und Farben einer Figur; die Figuren ueberschreiben, was abweicht."""
    # Kopf
    ort = (0.0, -0.004, 1.648)          # Ursprung des Kopfmasses in der Welt
    mass = 1.12
    breit = 1.0                         # Kopf zusaetzlich in die Breite
    gelenk = None                       # Kiefergelenk (f, z), sonst GELENK
    auge = (0.0318, 0.0682, 0.0)        # Mitte des Augapfels
    auge_r = 0.0136
    auge_dreh = 5.0                     # Augen zur Seite gedreht (Grad)
    iris = 1.0                          # Groesse der Iris
    blick = None                        # Blickachse gegen die Augachse zurueckgedreht (Grad), sonst fast gleichlaufend
    lid = (0.0162, 0.0074, 0.0050)      # Lidspalte: halbe Breite, nach oben, nach unten
    lid_schraeg = 7.0                   # aeusserer Winkel hoeher (Grad)
    glanz_r = 0.0016                    # Lichtpunkt im Auge; er muss unter das geschlossene Lid passen
    lid_bis = 1.25                      # so weit reicht die Schale des Oberlids nach hinten (Bogenmass)
    schlitz = False                     # Schlitzpupille
    nase_ruecken = 0.0                  # + = gebogener Nasenruecken
    nase_breit = 1.0
    kiefer_breit = 1.0
    lippen = 1.0
    ohr_spitz = False
    schaedel = ((0, -0.010, 0.030), (0.0745, 0.0945, 0.0820))       # Mitte, Halbmesser
    kopf_feld = kiefer = kopf_farbe = None      # eigener Kopf statt des Menschengesichts, siehe harpie_kopf.py
    vorn = 0.128                        # so weit reicht das Gitter des Kopfes nach vorn
    nacken = (1.482, 1.552)             # zwischen diesen Hoehen geht der Hals in den Kopf ueber (Gewichte)
    ohren = True                        # False: fuer das Feld, auf dem die Haare liegen
    # Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y)
    rumpf = None
    schulter = (0.153, 0.004, 1.374)
    brust = 1.0
    nabel_z = 1.046
    arm = None                          # fn(p) -> Feld des Arms (x >= 0), sonst Menschenarm
    # Farben (sRGB)
    haut, haut_rot, haut_tief = '#E3AC86', '#D07F66', '#B97A58'
    lippe, lid_ton, braue = '#B4524E', '#B5806A', '#2B2A40'
    haar, haar_hell, haar_tief = '#3563D6', '#6C93F2', '#1B2F86'


def kopfmass(p, m):
    return ((p[0] - m.ort[0]) / (m.mass * m.breit), -(p[1] - m.ort[1]) / m.mass, (p[2] - m.ort[2]) / m.mass)


def welt(x, f, z, m):
    return V(m.ort[0] + x * m.mass * m.breit, m.ort[1] - f * m.mass, m.ort[2] + z * m.mass)


# =============================================================================
# Kopf
# =============================================================================

def auge_lokal(q, m):
    """Punkt (Kopfmass, x >= 0) -> (u nach aussen, v nach oben, w nach vorn) um die Augapfelmitte."""
    u, w, v = q[0] - m.auge[0], q[1] - m.auge[1], q[2] - m.auge[2]
    a = math.radians(m.auge_dreh)                       # die Lidspalte folgt der Rundung des Gesichts
    u, w = u * math.cos(a) - w * math.sin(a), u * math.sin(a) + w * math.cos(a)
    b = math.radians(m.lid_schraeg)
    return u * math.cos(b) + v * math.sin(b), -u * math.sin(b) + v * math.cos(b), w


def auge_welt(u, v, w, s, m):
    b, a = math.radians(m.lid_schraeg), math.radians(m.auge_dreh)
    u, v = u * math.cos(b) - v * math.sin(b), u * math.sin(b) + v * math.cos(b)
    u, w = u * math.cos(a) + w * math.sin(a), -u * math.sin(a) + w * math.cos(a)
    return welt(s * (m.auge[0] + u), m.auge[1] + w, m.auge[2] + v, m)


def lidkante(u, m):
    """Obere und untere Kante der Lidspalte bei u."""
    t = np.clip(u / m.lid[0], -1, 1)
    t = t + 0.18 * (1 - t * t)                          # die hoechste Stelle liegt etwas zur Nase hin
    b = np.maximum(0.0, 1 - t * t)
    t2 = np.clip(u / m.lid[0], -1, 1)
    t2 = t2 - 0.18 * (1 - t2 * t2)
    return m.lid[1] * b ** 0.75, -m.lid[2] * np.maximum(0.0, 1 - t2 * t2) ** 0.8


def _glocke(x, b):
    return np.exp(-(x / b) ** 2)


MUND_Z, MUND_B = -0.0665, 0.0245


def _mundlinie(x):
    """Hoehe der Lippenspalte bei |x|: in der Mitte ein kleiner Bogen, die Winkel leicht gehoben."""
    t = np.clip(np.abs(x) / MUND_B, 0, 1.2)
    return MUND_Z - 0.0008 * _glocke(x, 0.005) + 0.0012 * _glocke(np.abs(x) - 0.009, 0.006) + 0.0016 * t ** 3


def _ohr_mensch(q):
    c = (0.0700, -0.014, -0.010)
    a, b = math.radians(28), math.radians(12)
    aussen = Vector((math.sin(a), -math.cos(a), 0.0))           # Laengsrichtung der Muschel nach hinten aussen
    hoch = Matrix.Rotation(b, 3, Vector((1, 0, 0))) @ Vector((0, 0, 1))
    n = aussen.cross(hoch).normalized()
    if n.x < 0:
        n = -n
    d = [q[i] - c[i] for i in range(3)]
    u, v, w = (sum(d[i] * e[i] for i in range(3)) for e in (aussen, hoch, n))
    r = np.sqrt(((u - 0.004) / 0.0165) ** 2 + ((v - 0.002) / (0.0300 - 0.006 * (v < 0))) ** 2 + 1e-9)
    platte = np.maximum(np.abs(w - 0.006 * r) - 0.0026, (r - 1) * 0.0165)
    rand = np.sqrt(((r - 0.93) * 0.0165) ** 2 + (w - 0.0075) ** 2) - 0.0030
    bogen = np.sqrt(((np.sqrt(((u - 0.004) / 0.0100) ** 2 + ((v + 0.000) / 0.0195) ** 2 + 1e-9) - 1) * 0.0100) ** 2 + (w - 0.0055) ** 2) - 0.0022
    bogen = np.maximum(bogen, 0.000 - u)
    o = weich_min(weich_min(platte, rand, 0.003), bogen, 0.003)
    return weich_max(o, -ei((u, v, w), (0.001, -0.004, 0.0085), (0.0060, 0.0095, 0.0060)), 0.003)


OHR_SPITZ = [(0.0, 0.016), (0.10, 0.0195), (0.28, 0.0215), (0.48, 0.0185), (0.68, 0.0125), (0.86, 0.0060), (1.0, 0.0010)]
OHR_LANG = 0.098


def _ohr_spitz_achsen():
    a = Vector((0.80, -0.42, 0.44)).normalized()                # nach aussen, hinten und oben
    n = Vector((0.35, 0.93, 0.05))
    n = (n - a * n.dot(a)).normalized()                         # die Muschel oeffnet sich nach vorn aussen
    return a, a.cross(n).normalized(), n


def _ohr_spitz_lokal(q):
    a, w, n = _ohr_spitz_achsen()
    d = [q[i] - c for i, c in enumerate((0.066, -0.010, -0.008))]
    return tuple(sum(d[i] * e[i] for i in range(3)) for e in (a, w, n))


def _ohr_spitz(q):
    t, w, n = _ohr_spitz_lokal(q)
    halb = np.interp(t / OHR_LANG, [r[0] for r in OHR_SPITZ], [r[1] for r in OHR_SPITZ])
    r = np.abs(w) / halb
    n = n - 0.0085 * np.minimum(r, 1.3) ** 2 * (1 - 0.6 * np.clip(t / OHR_LANG, 0, 1))      # Schale
    dick = 0.0024 + 0.0014 * st(0.55, 0.9, r) * (1 - 0.5 * np.clip(t / OHR_LANG, 0, 1))
    o = weich_max(np.abs(n) - dick, np.maximum((r - 1) * halb * 0.8, np.maximum(-0.012 - t, t - OHR_LANG)), 0.0030)
    leiste = np.maximum(np.sqrt((w - 0.10 * halb) ** 2 + (n - 0.0010) ** 2) - 0.0022, np.maximum(-t, t - 0.055))
    return weich_min(o, leiste, 0.004)


def auge_feld(d, q, m):
    """Augenhoehle, Lider und Platz fuer den Augapfel in das Kopffeld d einarbeiten."""
    d = weich_max(d, -ei(q, (0.0290, 0.0950, 0.0000), (0.0185, 0.0160, 0.0125)), 0.012)
    u, v, w = auge_lokal(q, m)
    r = np.sqrt(u * u + v * v + w * w)
    oben, unten = lidkante(u, m)
    vorn = w > 0
    lid = r - (m.auge_r + 0.0024 + 0.0007 * _glocke(v - oben, 0.0035))
    d = weich_min(d, lid, 0.0055)
    breit = np.abs(u) < m.lid[0] * 1.25
    d = d + np.where(vorn & breit, 0.0010 * _glocke(v - oben - 0.0046, 0.0012) * (1 - st(0.8, 1.2, np.abs(u) / m.lid[0])), 0)    # Lidfalte
    d = d + np.where(vorn, 0.0007 * _glocke(v - unten + 0.0060, 0.0018) * (1 - st(0.6, 1.1, np.abs(u) / m.lid[0])), 0)            # unter dem Auge
    spalt = np.maximum(np.maximum(v - oben, unten - v) * 0.85, -w)
    spalt = np.maximum(spalt, (np.abs(u) - m.lid[0]) * 0.6)
    d = weich_max(d, -spalt, 0.0010)
    d = np.maximum(d, -(r - m.auge_r - 0.0002))
    return d


def kopf_feld(q, m):
    """Kopf ohne Hals im Kopfmass; q[0] >= 0 (gespiegelt)."""
    x, f, z = q
    kb = m.kiefer_breit
    d = ei(q, *m.schaedel)                                                                          # Schaedel
    d = weich_min(d, ei(q, (0, 0.030, 0.036), (0.0600, 0.0580, 0.0560)), 0.020)                     # Stirn
    d = weich_min(d, ei(q, (0, 0.046, -0.034), (0.0440 * kb, 0.0390, 0.0480)), 0.022)               # Gesichtsmitte
    d = weich_min(d, ei(q, (0.0430 * kb, 0.0520, -0.0215), (0.0200, 0.0260, 0.0150)), 0.020)        # Jochbein
    d = weich_min(d, ei(q, (0.0290 * kb, 0.0500, -0.0500), (0.0225, 0.0290, 0.0310)), 0.022)        # Wange
    d = weich_min(d, ei(q, (0.0420 * kb, 0.0260, -0.0380), (0.0195, 0.0340, 0.0330)), 0.022)        # Kaumuskel, fuellt die Wange hinten
    d = weich_min(d, kegel(q, (0.0500 * kb, 0.004, -0.028), (0.0385 * kb, 0.016, -0.063), 0.0125, 0.0100), 0.026)       # Kieferast
    d = weich_min(d, kegel(q, (0.0375 * kb, 0.017, -0.064), (0.0065, 0.070, -0.0960), 0.0102, 0.0105), 0.026)           # Kieferkante
    d = weich_min(d, ei(q, (0, 0.040, -0.0680), (0.0340 * kb, 0.0440, 0.0290)), 0.020)              # Mundboden
    d = weich_min(d, ei(q, (0, 0.0750, -0.0945), (0.0125, 0.0125, 0.0120)), 0.016)                  # Kinn
    d = weich_min(d, ei(q, (0, 0.0720, -0.0640), (0.0260, 0.0200, 0.0190)), 0.014)                  # Zahnbogen
    d = weich_min(d, kegel(q, (0.012, 0.0830, 0.0165), (0.047, 0.0640, 0.0190), 0.0065, 0.0060), 0.014)                 # Brauenbogen
    d = auge_feld(d, q, m)
    # Nase
    nb = m.nase_breit
    d = weich_min(d, kegel(q, (0, 0.0740, 0.0080), (0, 0.0850, -0.0350), 0.0105 * nb, 0.0130 * nb), 0.012)            # Seitenflaechen
    d = weich_min(d, kegel(q, (0, 0.0845, 0.0120), (0, 0.0985, -0.0220), 0.0050 * nb, 0.0052 * nb), 0.010)            # Ruecken
    if m.nase_ruecken:
        d = weich_min(d, ei(q, (0, 0.0930 + m.nase_ruecken, -0.0060), (0.0058, 0.0075, 0.0150)), 0.006)
    d = weich_min(d, kegel(q, (0, 0.0985, -0.0220), (0, 0.1060, -0.0355), 0.0052 * nb, 0.0060 * nb), 0.008)
    d = weich_min(d, ei(q, (0.0026, 0.1065, -0.0372), (0.0056 * nb, 0.0062, 0.0056)), 0.005)       # Spitze
    d = weich_min(d, ei(q, (0.0100 * nb, 0.0945, -0.0398), (0.0044, 0.0092, 0.0056)), 0.0065)       # Fluegel
    d = weich_min(d, kegel(q, (0, 0.1035, -0.0415), (0, 0.0900, -0.0470), 0.0032, 0.0038), 0.0045)  # Steg
    d = d + 0.0006 * _glocke(np.sqrt((x - 0.0155 * nb) ** 2 + (z + 0.0395) ** 2 + (0.5 * (f - 0.0930)) ** 2), 0.0035)       # Furche am Fluegel
    d = weich_max(d, -ei(q, (0.0054 * nb, 0.0985, -0.0455), (0.0026, 0.0052, 0.0036)), 0.0016)      # Nasenloch
    # Mund: zwei Wuelste, dazwischen die Spalte
    ml = _mundlinie(x)
    lp = m.lippen
    d = d + 0.0013 * _glocke(x, 0.0034) * st(-0.0600, -0.0560, z) * (1 - st(-0.0500, -0.0465, z)) * (f > 0.07)      # Rinne unter der Nase
    d = weich_min(d, kegel(q, (0.0050, 0.0905, -0.0628), (0.0200, 0.0810, -0.0652), 0.0045 * lp, 0.0021), 0.0032)
    d = weich_min(d, ei(q, (0, 0.0915, -0.0638), (0.0048, 0.0046, 0.0036 * lp)), 0.0025)
    d = weich_min(d, ei(q, (0.0055, 0.0868, -0.0715), (0.0118, 0.0070, 0.0050 * lp)), 0.0035)
    d = weich_min(d, kegel(q, (0.0120, 0.0850, -0.0705), (0.0210, 0.0795, -0.0668), 0.0040 * lp, 0.0018), 0.0030)
    d = d + 0.0016 * _glocke(z + 0.0825, 0.0045) * (1 - st(0.010, 0.022, x)) * (f > 0.06)           # Falte ueber dem Kinn
    hoehe = 0.0013 * np.sqrt(np.maximum(0.0, 1 - (x / MUND_B) ** 2))
    raum = np.maximum(np.maximum(np.abs(z - ml) - hoehe, x - MUND_B), 0.060 - f)
    raum = np.minimum(raum, ei(q, (0, 0.0560, -0.0660), (0.0200, 0.0250, 0.0110)))                  # Mundhoehle
    d = weich_max(d, -raum, 0.0011)
    d = d + 0.0011 * _glocke(np.sqrt((x - 0.0262) ** 2 + (z + 0.0650) ** 2), 0.0034) * (f > 0.05)      # Mundwinkel
    if not m.ohren:
        return d
    o = _ohr_spitz(q) if m.ohr_spitz else _ohr_mensch(q)
    return weich_min(d, o, 0.005)


# =============================================================================
# Rumpf und Arme (Welt, x >= 0)
# =============================================================================

def _kapsel(p, a, b, ra, rb, k=None, flach=None):
    """Kegel; flach = (Achse, Faktor): in dieser Richtung so viel duenner."""
    if flach is None:
        return kegel(p, a, b, ra, rb)
    n, f = flach
    ab = [b[i] - a[i] for i in range(3)]
    t = np.clip(sum((p[i] - a[i]) * ab[i] for i in range(3)) / sum(c * c for c in ab), 0, 1)
    r = [p[i] - a[i] - ab[i] * t for i in range(3)]
    s = sum(r[i] * n[i] for i in range(3))
    laenge = np.sqrt(np.maximum(sum(c * c for c in r) + s * s * (1 / f ** 2 - 1), 1e-12))
    rad = ra + (rb - ra) * t
    # Abstand entlang des Strahls zur Oberflaeche der flachen Ellipse
    echt = np.sqrt(np.maximum(sum(c * c for c in r), 1e-12))
    return (laenge - rad) * echt / laenge


def _tab(tab, z, k):
    """Weiche Tabelle: Catmull-Rom ueber die Stuetzstellen."""
    xs = np.array([r[0] for r in tab])
    ys = np.array([r[k] for r in tab])
    fein = np.linspace(xs[0], xs[-1], 200)
    w = np.interp(fein, xs, ys)
    kern = np.hanning(17)
    kern /= kern.sum()
    w = np.convolve(np.pad(w, 8, mode='edge'), kern, mode='valid')
    return np.interp(z, fein, w)


def brust_feld(p, g):
    """Natuerliche Form: vom Schluesselbein her flach auslaufend, unten voll, leicht nach aussen."""
    d = ei(p, (0.0680, -0.0720, 1.2820), (0.0500 * g, 0.0470 * g, 0.0470 * g))
    d = weich_min(d, kegel(p, (0.0700, -0.0340, 1.3650), (0.0680, -0.0680, 1.2900), 0.0240 * g, 0.0440 * g), 0.030)
    return weich_min(d, kegel(p, (0.1120, -0.0300, 1.3300), (0.0800, -0.0640, 1.2880), 0.0260 * g, 0.0400 * g), 0.018)   # zur Achsel


# Schultern und Ruecken seit 2026-12-25: vorher lagen dort weich verschmolzene Kugeln, die den Ruecken wie ein Polster aufblaehten.
# Jetzt liegen Schulterblatt, Schulterblattgraete und Wirbelrinne als flaches Relief von wenigen Millimetern auf dem Brustkorb.
SCHULTERBLATT = 0.0100          # so weit steht es vor (vorher rund 0.013)
GRAETE = 0.0026
RINNE = 0.0036
STRECKER = 0.0030            # Rueckenstrecker neben der Rinne
KAPUZE = 0.0024              # unterer Zug des Kapuzenmuskels, laeuft als V zur Wirbelsaeule


def _dreieck(x, z, ecken):
    """Abstand in der Flaeche x/z zum Rand des Dreiecks, innen positiv. Ecken gegen den Uhrzeigersinn (x nach rechts, z nach oben)."""
    d = None
    for (ax, az), (bx, bz) in zip(ecken, ecken[1:] + ecken[:1]):
        l = math.hypot(bx - ax, bz - az)
        s = ((bx - ax) * (z - az) - (bz - az) * (x - ax)) / l
        d = s if d is None else -weich_max(-d, -s, 0.022)      # runde Ecken, keine Grate
    return d


def _strecke(x, z, a, b):
    ux, uz = b[0] - a[0], b[1] - a[1]
    t = np.clip(((x - a[0]) * ux + (z - a[1]) * uz) / (ux * ux + uz * uz), 0, 1)
    return np.sqrt((x - a[0] - ux * t) ** 2 + (z - a[1] - uz * t) ** 2), t


def rumpf_feld(p, m, brust=True):
    x, y, z = p
    rx, ry, cy = (_tab(m.rumpf, z, k) for k in (1, 2, 3))
    v = y - cy
    e = 2.25
    g = ((x / rx) ** e + (np.abs(v) / ry) ** e + 1e-9) ** (1 / e)
    d = (g - 1) * np.minimum(rx, ry)
    d = np.maximum(d, np.maximum(m.rumpf[0][0] - z, z - m.rumpf[-1][0]))
    sx, sy, sz = m.schulter
    k, h = sx / 0.153, sz - 1.374                       # Masse gelten fuer die Schulter der Lamia
    d = weich_min(d, ei(p, (0.050, 0.004, 1.300), (0.086, 0.082, 0.115)), 0.026)                    # Brustkorb
    d = weich_min(d, ei(p, (0.080 * k, 0.006, sz - 0.004), (0.080 * k, 0.050, 0.042)), 0.034)       # Schulterguertel
    d = weich_min(d, kegel(p, (0.020, 0.022, 1.490 + h), (sx - 0.020, 0.012, sz + 0.010), 0.024, 0.027), 0.055)       # Kapuzenmuskel oben
    # breiter Rueckenmuskel: von den Rippen unter der Achsel zum Arm, bildet die hintere Achselfalte
    d = weich_min(d, kegel(p, (0.074, 0.024, 1.160), (sx - 0.026, 0.024, sz - 0.050), 0.012, 0.034), 0.042)
    if brust:
        d = weich_min(d, brust_feld(p, m.brust), 0.022)
    d = weich_min(d, kegel(p, (0.014, -0.0500, sz + 0.026), (0.070, -0.0440, sz + 0.032), 0.0072, 0.0064), 0.016)       # Schluesselbein
    d = weich_min(d, kegel(p, (0.070, -0.0440, sz + 0.032), (sx - 0.018, -0.012, sz + 0.032), 0.0064, 0.0085), 0.018)
    # Bauch: Mittellinie, Seiten der geraden Bauchmuskeln, Rippenbogen, Leisten
    vorn = st(0.0, 0.5, -v / ry)
    hoch = st(0.965, 1.020, z) * (1 - st(1.185, 1.235, z))
    d = d + vorn * hoch * (0.0024 * _glocke(x, 0.009) + 0.0022 * _glocke(x - 0.062, 0.016) - 0.0016 * _glocke(x - 0.032, 0.018))
    rippe = 1.215 - 1.05 * np.maximum(x - 0.012, 0) ** 1.15
    d = d + 0.0013 * vorn * _glocke(z - rippe + 0.006, 0.014) * st(0.010, 0.030, x) * (1 - st(0.075, 0.105, x))
    d = weich_min(d, ei(p, (0.108, -0.052, 0.992), (0.024, 0.022, 0.030)), 0.030)                   # Beckenkamm
    # Ruecken als Relief
    hinten = st(0.10, 0.45, v / ry)
    zh = z - h
    blatt = _dreieck(x / k, zh, [(0.050, 1.360), (0.068, 1.246), (0.146, 1.372)])
    d = d - hinten * SCHULTERBLATT * st(-0.020, 0.020, blatt)
    lang, t = _strecke(x / k, zh, (0.058, 1.350), (0.140, 1.388))
    d = d - hinten * GRAETE * _glocke(lang, 0.012) * st(0.0, 0.40, t)          # laeuft innen aus, sonst Knubbel am Eck
    # Wirbelrinne: im Kreuz tiefer, zwischen den Schulterblaettern flach und breit; daneben der Rueckenstrecker
    kreuz = 1 - st(1.16, 1.30, z)
    laengs = st(0.94, 1.02, z) * (1 - st(1.36, 1.44, z))
    d = d + hinten * laengs * (RINNE * (0.75 + 0.55 * kreuz) * _glocke(x, 0.013 + 0.004 * (1 - kreuz)) - STRECKER * (0.35 + 0.65 * kreuz) * _glocke(x - 0.034, 0.017))
    zug, t = _strecke(x / k, zh, (0.056, 1.345), (0.014, 1.205))
    d = d - hinten * KAPUZE * _glocke(zug, 0.013) * st(0.0, 0.35, t) * (1.2 - 0.8 * t)
    return d


def nabel_ort(m):
    ry, cy = (float(_tab(m.rumpf, m.nabel_z, k)) for k in (2, 3))
    return (0.0, cy - ry + 0.001, m.nabel_z)


def nabel_schneiden(d, p, m):
    c = nabel_ort(m)
    d = d + 0.0030 * _glocke(np.sqrt(p[0] ** 2 + (0.8 * (p[2] - c[2])) ** 2 + (p[1] - c[1]) ** 2), 0.012)       # Mulde
    return weich_max(d, -ei(p, (0.0, c[1] - 0.001, c[2] - 0.0005), (0.0046, 0.0140, 0.0074)), 0.0035)


def schultermuskel(d, p, S, r):
    """Deltamuskel: setzt vorn am Schluesselbein, aussen am Schulterdach und hinten an der Graete an und laeuft auf halbem Oberarm
    zusammen. d = Feld des Arms, S = Schultergelenk, r = Richtung des Oberarms."""
    oben = V(math.sin(math.radians(45)), 0, math.cos(math.radians(45)))
    ansatz = S + r * 0.135 + oben * 0.006
    def ast(a, ra, rb):
        return kegel(p, tuple(a), tuple(ansatz), ra, rb)
    delta = weich_min(ast(S + oben * 0.006 + r * 0.012, 0.0400, 0.0180), ast(S + V(-0.030, 0.030, -0.002), 0.0290, 0.0170), 0.020)
    delta = weich_min(delta, ast(S + V(-0.026, -0.018, 0.002), 0.0260, 0.0160), 0.020)
    return weich_min(d, delta, 0.022)


def menschenarm(p, m, arm_punkte, nur_ober=False):
    """Schultermuskel, Bizeps, Trizeps, Ellbogen, Unterarm, Handgelenk."""
    S, L, H, d, f = arm_punkte(1)
    oben = V(math.sin(math.radians(45)), 0, math.cos(math.radians(45)))
    lo, lu = (L - S).length, (H - L).length

    def ast(a, r, lang, tab, flach, voll):
        """Ein Glied: Radius nach Tabelle (Meter ab a, Radius), quer flach (Faktor), dazu Muskeln voll =
        [(Stelle, Laenge, Hoehe, vorn +1 / hinten -1 / aussen 0)]."""
        q = [p[i] - a[i] for i in range(3)]
        t = sum(q[i] * r[i] for i in range(3))
        tk = np.clip(t, 0, lang)
        w = [q[i] - r[i] * tk for i in range(3)]
        u = sum(w[i] * oben[i] for i in range(3))
        echt = np.sqrt(sum(c * c for c in w) + 1e-12)
        v = -w[1]
        rad = _tab([(x, y) for x, y in tab], tk, 1)
        for ort, breit, hoch, wo in voll:
            rad = rad + hoch * _glocke(tk - ort, breit) * (np.clip(wo * v / echt, 0, 1) if wo else np.clip(u / echt, 0, 1))
        f = 1 + (1 / np.interp(tk, [0, lang], flach) - 1) * (u / echt) ** 2
        return echt * f - rad
    ober = ast(S, d, lo, [(0.0, 0.0390), (0.05, 0.0385), (0.12, 0.0355), (0.19, 0.0325), (lo, 0.0300)], (1.0, 1.0),
               [(0.045, 0.045, 0.0055, 0), (0.135, 0.050, 0.0055, 1), (0.125, 0.055, 0.0055, -1)])
    if nur_ober:
        return schultermuskel(ober, p, S, d)
    unter = ast(L, f, lu + 0.02, [(0.0, 0.0300), (0.05, 0.0325), (0.09, 0.0318), (0.15, 0.0275), (0.21, 0.0245), (lu + 0.02, 0.0240)], (0.98, 0.80),
                [(0.055, 0.050, 0.0030, 0), (0.0, 0.018, 0.0035, -1)])
    return schultermuskel(weich_min(ober, unter, 0.008), p, S, d)


def hals_feld(p, m):
    """Hals mit Kopfwender und Kehle."""
    x, y, z = p
    oy = m.ort[1]
    d = kegel(p, (0, 0.010, 1.385), (0, oy + 0.020, 1.600), 0.0510, 0.0445)
    d = weich_min(d, kegel(p, (0.050, oy + 0.022, 1.600), (0.013, -0.040, m.schulter[2] + 0.038), 0.0095, 0.0070), 0.014)
    d = weich_min(d, kegel(p, (0, oy - 0.022, 1.560), (0, -0.028, 1.425), 0.0150, 0.0130), 0.016)
    return d


def feld(p, m, arm, rumpf_dazu=None):
    """Alles in einem: Kopf, Hals, Rumpf, Arm. p = Welt, x >= 0. rumpf_dazu(p) -> weiteres Feld (Schwanz)."""
    z = p[2]
    kopf = hals = None
    d = np.full(z.shape, 9.0, dtype=np.float32)
    if float(z.max()) > 1.47:
        d = np.minimum(d, (m.kopf_feld or kopf_feld)(kopfmass(p, m), m) * m.mass)
    h = hals_feld(p, m)
    d = weich_min(d, h, 0.016)
    if float(z.min()) < 1.52:
        r = rumpf_feld(p, m)
        r = weich_min(r, arm(p), 0.022)
        r = nabel_schneiden(r, p, m)
        if rumpf_dazu is not None:
            r = rumpf_dazu(p, r)
        d = weich_min(d, r, 0.040)
    return d.astype(np.float32)


def gitter(lo, hi, h):
    """Gitter ab x = 0 (wird gespiegelt) -> (p, Ursprung nach dem Spiegeln)."""
    achsen = [np.arange(0.0, hi[0] + h, h, dtype=np.float32)] + [np.arange(a, b, h, dtype=np.float32) for a, b in zip(lo[1:], hi[1:])]
    return tuple(np.meshgrid(*achsen, indexing='ij')), (-float(achsen[0][-1]), lo[1], lo[2])


SCHNELL = False             # Probebilder: nur nahe der Oberflaeche fein rechnen, siehe _nah_rechnen


def _nah_rechnen(fn, p, h, s=4):
    """Erst jeder s-te Gitterpunkt, dann fein nur, wo die Oberflaeche liegen kann. Jeder Block enthaelt Punkte aus dem ganzen Gitter:
    feld() entscheidet nach der Hoehe des Blocks, ob Kopf und Rumpf mitrechnen."""
    form = p[0].shape

    def rechnen(q):
        n = max(1, q[0].size // 300000)
        aus = np.empty(q[0].size, dtype=np.float32)
        for k in range(n):
            aus[k::n] = fn(tuple(c[k::n] for c in q))
        return aus
    achsen = [np.unique(np.append(np.arange(0, n, s), n - 1)) for n in form]
    grob = rechnen(tuple(c[np.ix_(*achsen)].ravel() for c in p)).reshape([len(a) for a in achsen])
    naechster = [np.abs(np.arange(n)[:, None] - a[None]).argmin(axis=1) for n, a in zip(form, achsen)]
    d = grob[np.ix_(*naechster)]
    nah = np.abs(d) < 1.8 * s * h
    d[nah] = rechnen(tuple(c[nah] for c in p))
    return d


def netz_gespiegelt(fn, lo, hi, h):
    p, o = gitter(lo, hi, h)
    d = _nah_rechnen(fn, p, h) if SCHNELL else np.concatenate([fn(tuple(c[a:a + 24] for c in p)) for a in range(0, p[0].shape[0], 24)], axis=0)       # scheibenweise: passt in den Cache
    d = np.concatenate([d[:0:-1], d], axis=0)
    return feld_netz(d, o, h)


def beschneiden(ob, weg):
    """Flaechen loeschen, deren Mitte weg(Mittelpunkte) erfuellt, und lose Punkte."""
    me = ob.data
    c = np.empty(len(me.polygons) * 3, dtype=np.float32)
    me.polygons.foreach_get('center', c)
    raus = weg(c.reshape(-1, 3))
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(raus)[0]], context='FACES')
    bm.to_mesh(me)
    bm.free()
    return ob


def groesste_insel(ob):
    """Behaelt nur das groesste zusammenhaengende Stueck (die Mundhoehle bleibt, sie haengt an der Spalte)."""
    me = ob.data
    n = len(me.vertices)
    kanten = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', kanten)
    kanten = kanten.reshape(-1, 2)
    m = np.arange(n)
    while True:
        neu = m.copy()
        np.minimum.at(neu, kanten[:, 0], m[kanten[:, 1]])
        np.minimum.at(neu, kanten[:, 1], m[kanten[:, 0]])
        neu = neu[neu]
        if (neu == m).all():
            break
        m = neu
    wert, zahl = np.unique(m, return_counts=True)
    gut = m == wert[zahl.argmax()]
    if not gut.all():
        ecke = np.empty(len(me.polygons), dtype=np.int64)
        for p in me.polygons:
            ecke[p.index] = p.vertices[0]
        behalten = gut[ecke]
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(~gut)[0]], context='VERTS')
        bm.to_mesh(me)
        bm.free()
    return ob


def duenner(ob, ziel):
    n = len(ob.data.vertices)
    if n > ziel:
        mo = ob.modifiers.new('duenn', 'DECIMATE')
        mo.ratio = ziel / n
        E.anwenden(ob)
    ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
    return ob


ARM_KNOCHEN = ('upper_arm', 'forearm', 'hand', 'sec', 'prim', 'finger')
ACHSEL = (0.046, 0.120)         # Abstand von der Achse des Oberarms, ueber den das Armgewicht am Rumpf auslaeuft
FLANKE = 0.6                    # so viel vom Armgewicht unter der Achsel geht an die Schulter


def gewichte_glaetten(ob, z_von, z_bis, arm_punkte, weit=0.018):
    """Haut.gewichte mittelt sechs Punkte des alten groben Koerpers: das springt von Punkt zu Punkt. Hier laufen die Gewichte
    ueber die Kanten des Netzes glatt; an den Naehten zu Kopf und Becken bleiben sie, wie sie sind."""
    me = ob.data
    n = len(me.vertices)
    co, _ = punkte(ob)
    w = np.zeros((n, len(ob.vertex_groups)), dtype=np.float32)
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    ed = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', ed)
    a, b = ed.reshape(-1, 2).T
    grad = np.maximum(np.bincount(np.r_[a, b], minlength=n), 1)[:, None]
    frei = (st(z_von, z_von + 0.05, co[:, 2]) * (1 - st(z_bis - 0.03, z_bis, co[:, 2])))[:, None].astype(np.float32)
    kante = float(np.median(np.linalg.norm(co[a] - co[b], axis=1)))
    runden = int(round((weit / kante) ** 2 / 0.3))          # so oft, dass es auf rund weit Meter verlaeuft
    vorher = np.abs(w[a] - w[b]).sum(1).max() / 2
    for _ in range(runden):
        su = np.stack([np.bincount(a, w[b, c], n) + np.bincount(b, w[a, c], n) for c in range(w.shape[1])], axis=1)
        w += (0.6 * frei * (su / grad - w)).astype(np.float32)
    # Bone Heat gibt der Flanke bis 17 cm unter dem Schultergelenk Armgewicht, das dort ploetzlich endet: mit gesenktem Arm
    # stand da eine waagrechte Kante. Am Rumpf laeuft es darum rund um die Achsel aus.
    S, _, _, richtung, _ = arm_punkte(1)
    q = np.stack([np.abs(co[:, 0]) - S.x, co[:, 1] - S.y, co[:, 2] - S.z], axis=1)
    t = np.maximum(q @ np.array(richtung), 0.0)[:, None]
    ab = np.linalg.norm(q - t * np.array(richtung), axis=1)
    bleibt = np.where(q[:, 0] < 0.05, 1 - st(ACHSEL[0], ACHSEL[1], ab), 1.0)
    # Am Rumpf duerfen sich nie mehr als vier Knochen ueberlappen (siehe unten): Huefte endet, wo die Schulter anfaengt, der Hals
    # reicht nicht unter das Schultergelenk, und nur der Oberarm derselben Seite wirkt dort.
    z = co[:, 2] - S.z
    rumpf = q[:, 0] < 0.05
    for g in ob.vertex_groups:
        if g.name.startswith(ARM_KNOCHEN):
            if not g.name.startswith('upper_arm'):          # Unterarm, Hand und Schwingen am Rumpf gehen an den Oberarm
                w[rumpf, ob.vertex_groups['upper_arm' + g.name[-2:]].index] += w[rumpf, g.index]
                w[rumpf, g.index] = 0
    for g in ob.vertex_groups:
        seite = np.sign(co[:, 0]) * {'.L': 1, '.R': -1}.get(g.name[-2:], 0)
        f = np.where(seite < 0, 1 - st(0.0, 0.03, np.abs(co[:, 0])), 1.0)
        if g.name.startswith('upper_arm'):
            f = f * bleibt
        elif g.name.startswith('shoulder'):
            f = f * st(-0.165, -0.060, z)
        elif g.name.startswith(('hips', 'thigh', 'tail', 'shin')):
            f = 1 - st(-0.260, -0.165, z)
        elif g.name.startswith(('neck', 'head')):
            f = st(-0.090, 0.0, z)
        elif g.name == 'spine':
            f = 1 - st(-0.150, -0.030, z)
        else:
            continue
        w[:, g.index] *= np.where(rumpf, f, 1.0)
    # Dreht sich der Oberarm um die eigene Achse, zoege er die Flanke als Spitze mit heraus: dort uebernimmt die Schulter einen Teil.
    ab_gabe = FLANKE * st(0.040, 0.080, ab) * (1 - st(0.02, 0.05, q[:, 0]))
    for e in ('.L', '.R'):
        i, j = (ob.vertex_groups[n + e].index for n in ('upper_arm', 'shoulder'))
        teil = w[:, i] * ab_gabe
        w[:, i] -= teil
        w[:, j] += teil
    leer = w.sum(1) < 1e-4
    w[leer, ob.vertex_groups['chest'].index] = 1.0
    w /= w.sum(1, keepdims=True)
    ob_teil = rumpf & (z > -0.35) & (z < 0.02)
    fuenft = np.sort(w[ob_teil], axis=1)[:, -5]
    # GLB speichert vier Knochen je Punkt. Schneidet der Export den Rest hart ab, laeuft dort eine gezackte Falte ueber den
    # Ruecken. Darum weich: wer dem fuenftgroessten Gewicht nahe kommt,
    # laeuft bis dort auf null aus, auch ohne Knick (blosses Abziehen liess an der Flanke eine feine Linie stehen).
    w *= st(0.0, 0.75, 1 - np.sort(w, axis=1)[:, -5][:, None] / np.maximum(w, 1e-9))
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for g in ob.vertex_groups:
        z = w[:, g.index]
        g.remove(np.nonzero(z <= 0)[0].tolist())
        for i in np.nonzero(z > 0)[0]:
            g.add([int(i)], float(z[i]), 'REPLACE')
    return 'fuenfter Knochen am Rumpf ueber 0.005 bei %d Punkten, hoechstens %.3f; ' % ((fuenft > 0.005).sum(), fuenft.max()) + '%d Punkte, Kante %.1f mm, %d Runden, groesster Gewichtssprung je Kante %.2f -> %.2f' % (n, kante * 1000, runden, vorher, np.abs(w[a] - w[b]).sum(1).max() / 2)


def farbe_setzen(ob, rgb):
    """Farbe je Punkt (linear) unter dem Namen `farbe`; menue.py uebernimmt sie."""
    me = ob.data
    for a in [a.name for a in me.color_attributes]:
        me.color_attributes.remove(me.color_attributes[a])
    n = len(me.vertices)
    a = me.color_attributes.new(name='farbe', type='FLOAT_COLOR', domain='POINT')
    a.data.foreach_set('color', np.concatenate([np.clip(np.broadcast_to(rgb, (n, 3)), 0, 1), np.ones((n, 1))], axis=1).astype(np.float32).ravel())
    me.color_attributes.active_color = a


# =============================================================================
# Bauen: Kopf
# =============================================================================

def kopf_bauen(m, arm, h=0.00125, punkte_ziel=42000):
    b = 0.165 if m.ohr_spitz else 0.135            # breit genug fuer den Kapuzenmuskel an der Naht
    lo = (0, m.ort[1] - m.vorn * m.mass, HALS_SCHNITT - 0.008)
    hi = (b * m.mass * m.breit, m.ort[1] + 0.112 * m.mass, m.ort[2] + 0.120 * m.mass)
    pk, vier = netz_gespiegelt(lambda p: feld(p, m, arm), lo, hi, h)
    ob = netz_objekt('Kopf', pk, vier, ['haut_hell'])
    beschneiden(ob, lambda c: c[:, 2] < HALS_SCHNITT)
    groesste_insel(ob)
    duenner(ob, punkte_ziel)
    kopf_faerben(ob, m)
    return ob


def haut_ton(co, m, saat=3):
    """Grundton der Haut mit leichten Flecken."""
    n = len(co)
    f = 0.5 + 0.5 * rauschen(*(co[:, i] * 28 for i in range(3)), saat)
    g = 0.5 + 0.5 * rauschen(*(co[:, i] * 110 for i in range(3)), saat + 1)
    rgb = np.broadcast_to(srgb(m.haut), (n, 3)).copy()
    rgb = mische(rgb, srgb(m.haut_rot), 0.10 * f + 0.05 * g)
    return rgb


def kopf_faerben(ob, m):
    co, no = punkte(ob)
    x, f, z = kopfmass(co.T, m)
    q = (np.abs(x), f, z)
    rgb = haut_ton(co, m)
    rot, tief = srgb(m.haut_rot), srgb(m.haut_tief)
    rgb = mische(rgb, rot, 0.42 * _glocke(np.sqrt((q[0] - 0.042) ** 2 + (z + 0.034) ** 2), 0.019) * (f > 0.03))        # Wangen
    rgb = mische(rgb, rot, 0.32 * _glocke(np.sqrt(q[0] ** 2 + (z + 0.038) ** 2), 0.012) * (f > 0.095))                 # Nasenspitze
    if m.ohr_spitz:
        t, w, n = _ohr_spitz_lokal(q)
        rgb = mische(rgb, rot, 0.70 * st(0.006, 0.030, t) * (_ohr_spitz(q) < 0.0015))
    else:
        rgb = mische(rgb, rot, 0.45 * (1 - st(-0.0005, 0.0030, _ohr_mensch(q))))
    # Auge: Lidschatten, dunkler Lidrand
    u, v, w = auge_lokal(q, m)
    oben, unten = lidkante(u, m)
    r = np.sqrt(u * u + v * v + w * w)
    nah = (f > 0.04) & (np.abs(u) < 0.026)
    schatten = _glocke(v - oben - 0.003, 0.0050) * (1 - st(1.0, 1.6, np.abs(u) / m.lid[0])) * nah * (v > oben - 0.002)
    rgb = mische(rgb, srgb(m.lid_ton), 0.85 * schatten)
    rand = nah * (r < m.auge_r + 0.0036) * (np.abs(u) < m.lid[0] * 1.12)
    rgb = mische(rgb, srgb('#2A1512'), rand * (0.90 * _glocke(v - oben, 0.0013) + 0.45 * _glocke(v - unten, 0.0010)))
    rgb = mische(rgb, srgb('#8E4038'), 0.55 * nah * _glocke(np.sqrt((u + m.lid[0]) ** 2 + (v + 0.0005) ** 2), 0.0030))       # innerer Winkel
    if m.kopf_farbe:
        rgb = m.kopf_farbe(rgb, q, no, m)
        rgb = mische(rgb, tief, 0.35 * st(0.25, 0.95, -no[:, 2]) * (z < -0.07))
        farbe_setzen(ob, rgb)
        return
    # Lippen
    ml = _mundlinie(x)
    ob_r = ml + 0.0072 * m.lippen * (1 - 0.86 * np.clip(q[0] / MUND_B, 0, 1) ** 1.6) - 0.0012 * _glocke(x, 0.0025)
    un_r = ml - 0.0092 * m.lippen * np.sqrt(np.maximum(0, 1 - np.clip(q[0] / MUND_B, 0, 1) ** 2.2))
    lippe = st(un_r - 0.0006, un_r + 0.0008, z) * (1 - st(ob_r - 0.0008, ob_r + 0.0006, z)) * (q[0] < MUND_B + 0.001) * (f > 0.066)
    rgb = mische(rgb, srgb(m.lippe), 0.92 * lippe)
    rgb = mische(rgb, srgb(m.lippe) * 1.5 + 0.04, 0.35 * lippe * _glocke(z - ml + 0.0052, 0.0018) * (1 - st(0.004, 0.012, q[0])))
    innen = (np.abs(z - ml) < 0.0125) * (q[0] < 0.022) * (f < 0.0835) * (f > 0.028) * (np.abs(x) < 0.022) * (no[:, 1] * 0 + 1)
    hohl = ei((q[0], f, z), (0, 0.0560, -0.0660), (0.0212, 0.0262, 0.0122)) < 0
    rgb = np.where((hohl & (innen > 0))[:, None], srgb('#3A0F12'), rgb)
    spalte = _glocke(z - ml, 0.0010) * (q[0] < MUND_B + 0.0015) * (f > 0.066)
    rgb = mische(rgb, srgb('#4A1A1A'), 0.85 * spalte)
    # Nasenloecher, Unterseite des Kinns
    loch = ei(q, (0.0054 * m.nase_breit, 0.0985, -0.0460), (0.0028, 0.0054, 0.0038)) < 0.0004
    rgb = np.where(loch[:, None], srgb('#4A2018'), rgb)
    rgb = mische(rgb, tief, 0.35 * st(0.25, 0.95, -no[:, 2]) * (z < -0.07))
    farbe_setzen(ob, rgb)


GELENK = (0.012, -0.022)            # Kiefergelenk (f, z)


def kiefer_anteil(co, m):
    """Gewicht des Unterkiefers: unterhalb der Lippenspalte 1, darueber 0, an den Mundwinkeln fliessend."""
    x, f, z = kopfmass(co.T, m)
    ax = np.abs(x)
    vorn_z = np.where(f > 0.06, _mundlinie(x), GELENK[1] + (f - GELENK[0]) * (MUND_Z - GELENK[1]) / (0.082 - GELENK[0]))
    mund = (ax < MUND_B + 0.001) & (f > 0.030)
    # Zu den Winkeln hin treffen sich Ober- und Unterlippe in der Mitte (0,5): der Mund oeffnet sich oval
    ecke = np.where(mund, np.clip(ax / MUND_B, 0, 1) ** 2.2, 1.0)
    dz = vorn_z - z
    halb = 0.5 * ecke * (1 - st(0.0, 0.016, np.abs(dz)))
    a = np.where(dz > 0, 1 - halb, halb)
    a = a * st(0.004, 0.040, f)
    return np.where(ax > 0.062, 0, a)


def kopf_gewichte(ob, m, alt, skelett):
    """Kopf und Unterkiefer; am Hals gehen die Gewichte in die des alten Koerpers ueber."""
    co, _ = punkte(ob)
    alt.gewichte(ob, skelett, erlaubt=['neck', 'chest', 'spine'] + ['shoulder.L', 'shoulder.R'])
    vor = np.maximum(0, -(co[:, 1] - m.ort[1]) - 0.040)
    w = st(*m.nacken, co[:, 2] + 0.9 * vor)
    j = (m.kiefer or kiefer_anteil)(co, m) * w
    for g in ob.vertex_groups:
        for i in range(len(co)):
            try:
                a = g.weight(i)
            except RuntimeError:
                continue
            g.add([i], a * (1 - float(w[i])), 'REPLACE')
    gk, gj = ob.vertex_groups.new(name='head'), ob.vertex_groups.new(name='jaw')
    for i in range(len(co)):
        if w[i] - j[i] > 0.001:
            gk.add([i], float(w[i] - j[i]), 'REPLACE')
        if j[i] > 0.001:
            gj.add([i], float(j[i]), 'REPLACE')


def starr_an(ob, skelett, knochen):
    E.starr(ob, skelett, knochen)
    return ob


# --- Augen, Lider, Wimpern, Brauen, Zaehne -------------------------------------------------------

def augen_bauen(m, skelett, mats):
    """mats: (Augweiss, Iris, Irisrand, Pupille, Lichtpunkt)."""
    bm = bmesh.new()
    R = m.auge_r
    n = 40
    k = m.iris
    p = max(1.0, 0.85 * k)                              # Pupille waechst mit
    ringe = [(0, 3), (10 * p, 3), (11.5 * p, 1), (24 * k, 1), (29 * k, 2), (31 * k, 0), (min(45 * k, 66), 0), (70, 0), (100, 0)]
    for s in (1, -1):
        def ort(w, t):
            blick = math.radians(m.auge_dreh - 2.0 if m.blick is None else m.blick)      # die Blickachsen fast gleichlaufend
            u, v, k = math.sin(w) * math.cos(t), math.sin(w) * math.sin(t), math.cos(w)
            u, k = u * math.cos(blick) - k * math.sin(blick), u * math.sin(blick) + k * math.cos(blick)
            horn = 1.0 + 0.055 * max(0.0, 1 - (w / math.radians(32)) ** 2)      # Hornhaut etwas gewoelbt
            b = math.radians(m.lid_schraeg)
            u, v = u * math.cos(b) + v * math.sin(b), -u * math.sin(b) + v * math.cos(b)        # Pupille senkrecht trotz schraeger Lidspalte
            return auge_welt(u * R * horn, v * R * horn, k * R * horn, s, m)
        reihen = []
        for g, _ in ringe:
            if g == 0:
                reihen.append([bm.verts.new(ort(0, 0))])
                continue
            r = []
            for k in range(n):
                t = 2 * math.pi * k / n
                w = math.radians(g)
                if m.schlitz and g in (10 * p, 11.5 * p):               # senkrechte Schlitzpupille
                    w = math.radians(g / math.hypot(math.cos(t) / 0.26, math.sin(t) / 2.0))
                r.append(bm.verts.new(ort(w, t)))
            reihen.append(r)
        for i in range(1, len(ringe)):
            for k in range(n):
                k2 = (k + 1) % n
                if len(reihen[i - 1]) == 1:
                    fl = bm.faces.new((reihen[0][0], reihen[i][k], reihen[i][k2]))
                else:
                    fl = bm.faces.new((reihen[i - 1][k], reihen[i][k], reihen[i][k2], reihen[i - 1][k2]))
                fl.material_index = ringe[i][1] if i > 1 else 3
                fl.smooth = True
        E.kugel(bm, auge_welt(-0.0030 * s, 0.0036, R - 0.0005, s, m), (m.glanz_r * m.mass,) * 3, seg=8, mat=4)
    ob = E.objekt('Augen', bm, list(mats))
    return starr_an(ob, skelett, 'head')


LID_ZU = 1.0


def lider_bauen(m, skelett):
    """Bewegliches Oberlid: Kugelschale, die in Ruhe unter dem festen Lid steckt; der Knochen lid.* dreht
    sie um die Augenachse nach unten (blinzeln). Die Wimpern haengen daran."""
    teile = []
    for s, e in ((1, '.L'), (-1, '.R')):
        R = m.auge_r + 0.0016                               # ueber Hornhaut und Lichtpunkt
        bm = bmesh.new()
        nu, nv = 18, 10
        us = [m.lid[0] * 1.06 * (-1 + 2 * i / nu) for i in range(nu + 1)]
        gitter_v = []
        for u in us:
            oben = float(lidkante(np.array([u]), m)[0][0]) + 0.0003
            a0 = math.asin(max(-1.0, min(1.0, oben / math.sqrt(max(1e-9, R * R - u * u)))))
            r = math.sqrt(max(1e-9, R * R - u * u))
            gitter_v.append([bm.verts.new(auge_welt(u, r * math.sin(a0 + (m.lid_bis - a0) * j / nv), r * math.cos(a0 + (m.lid_bis - a0) * j / nv), s, m)) for j in range(nv + 1)])
        for i in range(nu):
            for j in range(nv):
                f = bm.faces.new((gitter_v[i][j], gitter_v[i + 1][j], gitter_v[i + 1][j + 1], gitter_v[i][j + 1]))
                f.smooth = True
        lid = E.objekt('Lid' + e, bm, ['haut_hell'])
        farbe_setzen(lid, 0.60 * srgb(m.haut) + 0.40 * srgb(m.lid_ton))
        teile.append(starr_an(lid, skelett, 'lid' + e))
        # Wimpern: ein nach aussen breiter werdendes Band, vorn duenn
        bm = bmesh.new()
        reihen = []
        n = 22
        for i in range(n + 1):
            t = -0.92 + 2.02 * i / n
            u = m.lid[0] * min(t, 1.0)
            oben = float(lidkante(np.array([u]), m)[0][0])
            r = math.sqrt(max(1e-9, (R + 0.0012) ** 2 - u * u))
            a = math.asin(max(-1.0, min(1.0, oben / r)))
            u += max(0.0, t - 1.0) * m.lid[0]
            lang = 0.0012 + 0.0042 * max(0.0, (t + 1) / 2) ** 1.5
            if t > 0.98:
                lang *= 0.6
            fuss = V(u, r * math.sin(a), r * math.cos(a))
            aus = V(0.45 * max(0.0, t), 0.55, 0.72).normalized()
            dick = 0.0007
            reihen.append([bm.verts.new(auge_welt(*(fuss - V(0, dick, 0)), s, m)), bm.verts.new(auge_welt(*(fuss + V(0, dick, 0)), s, m)),
                           bm.verts.new(auge_welt(*(fuss + aus * lang), s, m))])
        for a, b in zip(reihen, reihen[1:]):
            for j in range(3):
                bm.faces.new((a[j], b[j], b[(j + 1) % 3], a[(j + 1) % 3]))
        bm.faces.new(reihen[0])
        bm.faces.new(reversed(reihen[-1]))
        teile.append(starr_an(E.objekt('Wimpern' + e, bm, ['dunkel']), skelett, 'lid' + e))
    return teile


def auf_haut(baum, x, f, z, m, plus=0.0):
    """Punkt auf der Kopfhaut, von vorn gesehen bei (x, z) im Kopfmass."""
    p = welt(x, 0.2, z, m)
    ort, n, _, _ = baum.ray_cast(p, Y)
    return ort + n * plus, n


def brauen_bauen(m, skelett, baum, bogen):
    """Viele kurze Haare entlang des Bogens: [(x, z, Dichte)] im Kopfmass, von der Nase nach aussen."""
    bm = bmesh.new()
    rng = np.random.RandomState(5)
    for s in (1, -1):
        for i in range(64):
            t = i / 63.0
            k = t * (len(bogen) - 1)
            j = min(int(k), len(bogen) - 2)
            a, b = bogen[j], bogen[j + 1]
            x, z, d = (a[n] + (b[n] - a[n]) * (k - j) for n in range(3))
            dx, dz = b[0] - a[0], b[1] - a[1]
            l = math.hypot(dx, dz)
            dx, dz = dx / l, dz / l
            q = rng.uniform(-1, 1) * 0.0022 * d
            steil = 0.9 * (1 - t) ** 2 + 0.12 * rng.uniform(-1, 1) - 0.25 * math.copysign(1, q) * t
            lang = 0.0070 * (0.8 + 0.4 * rng.rand())
            rx, rz = dx * math.cos(steil) - dz * math.sin(steil), dx * math.sin(steil) + dz * math.cos(steil)
            pk = []
            for u in (0.0, 0.5, 1.0):
                o, n = auf_haut(baum, s * (x - dz * q + rx * lang * u), 0, z + dx * q + rz * lang * u, m, 0.0006 + 0.0004 * u)
                pk.append(o)
            E.glied(bm, pk, [(0.00075, 0.0005), (0.0007, 0.0005), (0.0001, 0.0001)], n, seg=4)
    ob = E.objekt('Brauen', bm, ['dunkel'])
    farbe_setzen(ob, srgb(m.braue))
    return starr_an(ob, skelett, 'head')


def zaehne_bauen(m, skelett, eckzahn=0.0):
    """Oberer und unterer Zahnbogen; eckzahn = Laenge der Fangzaehne."""
    teile = []
    for name, knochen, z0, ab in (('oben', 'head', -0.0570, -1), ('unten', 'jaw', -0.0740, 1)):
        bm = bmesh.new()
        for i in range(-5, 6):
            w = i * 0.215
            x, f = 0.0185 * math.sin(w), 0.0530 + 0.0175 * math.cos(w)
            hoch = 0.0062 if name == 'oben' else 0.0052
            b = 0.0024 if abs(i) > 1 else 0.0027
            mitte = welt(x, f, z0 + ab * hoch * 0.4, m)
            E.kugel(bm, mitte, (b * m.mass, 0.0017 * m.mass, hoch * 0.72 * m.mass), Matrix.Rotation(w, 3, 'Z'), seg=8)
            if name == 'oben' and abs(i) == 3 and eckzahn:
                E.glied(bm, [welt(x, f + 0.001, z0 - 0.003, m), welt(x, f + 0.002, z0 - 0.003 - eckzahn * 0.6, m), welt(x, f + 0.001, z0 - 0.003 - eckzahn, m)],
                        [(0.0021, 0.0021), (0.0014, 0.0014), (0.0002, 0.0002)], Y, seg=8)
        teile.append(starr_an(E.objekt('Zaehne_' + name, bm, ['ww_zahn']), skelett, knochen))
    return teile


def knochen_dazu(skelett, liste):
    """liste: [(Name, Eltern, Kopf, Ende)] in der Welt."""
    bpy.ops.object.select_all(action='DESELECT')
    skelett.hide_set(False)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    eb = skelett.data.edit_bones
    for name, eltern, a, b in liste:
        k = eb.new(name)
        k.head, k.tail, k.roll = a, b, 0.0
        k.parent = eb[eltern]
    bpy.ops.object.mode_set(mode='OBJECT')


def gesichtsknochen(m):
    """Unterkiefer und Lider."""
    k = [('jaw', 'head', welt(0, *(m.gelenk or GELENK), m), welt(0, 0.075, -0.090, m))]
    for s, e in ((1, '.L'), (-1, '.R')):
        c = auge_welt(0, 0, 0, s, m)
        k.append(('lid' + e, 'head', c, auge_welt(0, 0, 0.03, s, m)))
    return k


# =============================================================================
# Hand
# =============================================================================

# Finger: Ansatz (a laengs, b zur Daumenseite), Laengen der Glieder, Radius am Ansatz, Beugung je Gelenk (Grad), Spreizung
FINGER = [
    (0.0880, 0.0245, (0.0400, 0.0235, 0.0185), 0.0083, (14, 20, 12), 0.10),
    (0.0920, 0.0070, (0.0440, 0.0270, 0.0195), 0.0085, (18, 24, 14), 0.02),
    (0.0880, -0.0105, (0.0410, 0.0255, 0.0190), 0.0080, (22, 28, 16), -0.05),
    (0.0800, -0.0265, (0.0325, 0.0190, 0.0170), 0.0071, (26, 30, 16), -0.13),
]
DAUMEN = [(0.012, 0.018, 0.010), (0.046, 0.041, 0.021), (0.076, 0.052, 0.027), (0.101, 0.054, 0.028)]


def _finger_punkte(fg):
    a, b, glieder, r, beugen, spreiz = fg
    p = [np.array([a, b, 0.0])]
    w = 0.0
    richtung = []
    for lang, g in zip(glieder, beugen):
        w += math.radians(g)
        d = np.array([math.cos(w), spreiz * math.cos(w), math.sin(w)])
        d /= np.linalg.norm(d)
        richtung.append(d)
        p.append(p[-1] + d * lang)
    return p, richtung


def _naegel(nagel_lang):
    """(Mitte, Laengsachse, Aussenseite, halbe Laenge, halbe Breite) je Nagel."""
    aus = []
    for fg in FINGER:
        p, r = _finger_punkte(fg)
        d = r[-1]
        quer = np.array([-d[1], d[0], 0.0]) / math.hypot(d[0], d[1])
        n = np.cross(d, quer)
        n = -n if n[2] > 0 else n                       # nach aussen = weg von der Handflaeche (c negativ)
        rad = fg[3] * 0.80
        aus.append((p[-1] + d * (0.0005 + nagel_lang * 0.5) + n * rad * 0.70, d, n, 0.0062 + nagel_lang * 0.5, rad * 0.80))
    p = [np.array(q) for q in DAUMEN]
    d = (p[3] - p[2]) / np.linalg.norm(p[3] - p[2])
    n = np.array([-0.25, 0.80, -0.55])
    n = n - d * n.dot(d)
    n /= np.linalg.norm(n)
    aus.append((p[3] + d * (0.0005 + nagel_lang * 0.5) + n * 0.0056, d, n, 0.0070 + nagel_lang * 0.5, 0.0068))
    return aus


def hand_feld(p):
    """a laengs (vom Handgelenk zu den Fingern), b zur Daumenseite, c zur Handflaeche."""
    a, b, c = p
    d = _kapsel(p, (-0.040, 0.0, 0.0), (0.002, 0.0, 0.0), 0.0258, 0.0245, flach=((0, 0, 1), 0.78))         # Handgelenk
    hand = None
    for fg in FINGER:
        s = _kapsel(p, (0.006, fg[1] * 0.45, 0.0), (fg[0], fg[1], 0.0), 0.0135, 0.0108)
        hand = s if hand is None else weich_min(hand, s, 0.010)
    hand = weich_min(hand, ei(p, (0.046, -0.002, 0.006), (0.044, 0.030, 0.0115)), 0.010)
    hand = weich_min(hand, ei(p, (0.036, -0.023, 0.008), (0.034, 0.0125, 0.0120)), 0.008)                  # Kleinfingerballen
    t = [np.array(q) for q in DAUMEN]
    hand = weich_min(hand, kegel(p, t[0], t[1], 0.0165, 0.0125), 0.012)                                    # Daumenballen
    d = weich_min(d, hand, 0.014)
    d = d + 0.0022 * _glocke(np.sqrt(((a - 0.052) / 1.6) ** 2 + (b - 0.002) ** 2 + (c - 0.017) ** 2), 0.012)       # Handteller
    daumen = weich_min(kegel(p, t[1], t[2], 0.0116, 0.0096), kegel(p, t[2], t[3], 0.0098, 0.0074), 0.0008)
    d = weich_min(d, daumen, 0.008)
    for fg in FINGER:
        q, r = _finger_punkte(fg)
        rad = fg[3]
        k = None
        for i, (x, y) in enumerate(((1.06, 0.98), (0.97, 0.89), (0.89, 0.76))):
            s = kegel(p, q[i], q[i + 1], rad * x, rad * y)
            k = s if k is None else weich_min(k, s, 0.0006)
        d = weich_min(d, ei(p, (fg[0] - 0.002, fg[1], -0.0050), (0.0085, 0.0068, 0.0064)), 0.007)       # Knoechel
        d = weich_min(d, k, 0.0042)
        # Sehne auf dem Handruecken
        d = d - 0.0008 * _glocke(b - fg[1] * (0.35 + 0.65 * np.clip(a / fg[0], 0, 1)), 0.0030) * st(0.020, 0.040, a) * (1 - st(0.070, 0.086, a)) * (c < 0)
    return d.astype(np.float32)


def hand_bauen(s, m, arm_punkte, hand_achsen, nagel='#C9837A', nagel_lang=0.002, groesse=1.0, ziel=9000):
    hand = arm_punkte(s)[2]
    f, innen, vorn = hand_achsen(s)
    h = 0.00125
    lo, hi = np.array([-0.045, -0.052, -0.030]), np.array([0.205, 0.078, 0.090])
    p = tuple(np.meshgrid(*[np.arange(a, b, h, dtype=np.float32) for a, b in zip(lo, hi)], indexing='ij'))
    naegel = _naegel(nagel_lang)
    d = np.concatenate([hand_feld(tuple(c[a:a + 32] for c in p)) for a in range(0, p[0].shape[0], 32)], axis=0)
    pk, vier = feld_netz(d, lo, h)
    achsen = np.array([f, vorn, innen])
    welt_pk = np.array(hand) + (pk * groesse) @ achsen
    if np.linalg.det(achsen) < 0:
        vier = vier[:, ::-1]
    ob = netz_objekt('Hand' + ('.L' if s > 0 else '.R'), welt_pk, vier, ['haut_hell'])
    beschneiden(ob, lambda c: (c - np.array(hand)) @ np.array(f) < -0.036 * groesse)
    groesste_insel(ob)
    duenner(ob, ziel)
    co, no = punkte(ob)
    q = ((co - np.array(hand)) @ achsen.T / groesse).T
    rgb = haut_ton(co, m, 11)
    rot = srgb(m.haut_rot)
    for fg in FINGER:
        pg, _ = _finger_punkte(fg)
        for i, k in ((0, 0.45), (1, 0.40), (2, 0.30), (3, 0.45)):
            o = pg[i]
            rgb = mische(rgb, rot, k * _glocke(np.sqrt(sum((q[j] - o[j]) ** 2 for j in range(3))), 0.0105))
    rgb = mische(rgb, rot, 0.22 * st(0.3, 0.9, no @ np.array(innen)))
    farbe_setzen(ob, rgb)
    bm = bmesh.new()                                    # Naegel: gewoelbte Plaettchen
    for c, d, n, lang, breit in naegel:
        quer = np.cross(d, n)
        gitter_n = []
        for unten in (0, 1):
            for i in range(13):
                u = -1 + 2 * i / 12
                b = breit * (math.sqrt(max(0.0, 1 - u ** 2.4)) if u > 0 else 1 - 0.18 * u ** 4) + 0.0002
                for j in range(9):
                    v = -1 + 2 * j / 8
                    w = 0.0006 - 0.55 * (v * b) ** 2 / breit - 0.0014 * u * u * (u < 0) - 0.0012 * unten - 0.0022 * max(0, u) ** 2
                    gitter_n.append(bm.verts.new(np.array(hand) + ((c + d * u * lang + quer * v * b + n * w) * groesse) @ achsen))
        for k in (0, 117):
            for i in range(12):
                for j in range(8):
                    a = k + i * 9 + j
                    bm.faces.new([gitter_n[x] for x in (a, a + 1, a + 10, a + 9)])
        rand = [j for j in range(9)] + [9 * i + 8 for i in range(1, 13)] + [12 * 9 + j for j in range(7, -1, -1)] + [9 * i for i in range(11, 0, -1)]
        for a, b in zip(rand, rand[1:] + rand[:1]):
            bm.faces.new([gitter_n[x] for x in (a, b, b + 117, a + 117)])
    platten = E.objekt('Naegel', bm, ['haut_hell'])
    farbe_setzen(platten, srgb(nagel))
    bpy.ops.object.select_all(action='DESELECT')
    platten.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    return ob


# =============================================================================
# Haar
# =============================================================================

class Haar:
    """Straehnen, die sich auf Kopf und Koerper legen: jede laeuft Schritt fuer Schritt weiter, wird von
    Schwerkraft und Wind gelenkt und aus der Haut herausgeschoben."""

    def __init__(self, feld_fn, saat=1):
        self.feld = feld_fn                 # fn(p) -> Abstand; p = (x, y, z) mit beliebigem Vorzeichen von x
        self.rng = np.random.RandomState(saat)

    def _heraus(self, p, plus):
        for _ in range(2):
            d = self.feld(p.T)
            h = 0.003
            g = np.stack([self.feld((p + np.eye(3)[i] * h).T) - d for i in range(3)], axis=1)
            g /= np.maximum(np.linalg.norm(g, axis=1), 1e-6)[:, None]
            p = p + g * np.maximum(0.0, plus - d)[:, None]
        return p

    def zur_haut(self, p, plus, weit=0.025):
        """Zug zur Haut hin, je weiter die Straehne absteht (0 .. 1)."""
        d = self.feld(p.T)
        g = np.stack([self.feld((p + np.eye(3)[i] * 0.004).T) - d for i in range(3)], axis=1)
        g /= np.maximum(np.linalg.norm(g, axis=1), 1e-6)[:, None]
        return -g * np.clip((d - plus) / weit, 0, 1)[:, None]

    def laufen(self, p, r, lang, schritte, zug, plus, wirbel=0.0, steif=0.6, frequenz=9.0, eigen=50.0):
        """p, r: (n, 3) Anfang und Richtung; lang (n); zug(p, t) -> Richtung, in die es zieht."""
        n = len(p)
        bahn = [p.copy()]
        phase = self.rng.uniform(0, eigen, (n, 3))           # klein = benachbarte Straehnen laufen zusammen
        for i in range(schritte):
            t = (i + 1) / schritte
            z = zug(p, t)
            if wirbel:
                z = z + wirbel * np.stack([rauschen(p[:, 0] * frequenz + phase[:, k], p[:, 1] * frequenz + 7 * k, p[:, 2] * frequenz + phase[:, 0], 20 + k)
                                           for k in range(3)], axis=1)
            z = z / np.maximum(np.linalg.norm(z, axis=1), 1.0)[:, None]
            r = steif * r + (1 - steif) * z
            r /= np.maximum(np.linalg.norm(r, axis=1), 1e-6)[:, None]
            neu = self._heraus(p + r * (lang / schritte)[:, None], (plus if np.ndim(plus) else np.full(n, plus)) * min(1.0, 0.45 + 5 * t))      # am Ansatz flach
            r = neu - p
            r /= np.maximum(np.linalg.norm(r, axis=1), 1e-6)[:, None]
            p = neu
            bahn.append(p.copy())
        return np.stack(bahn, axis=1)

    def netz(self, bahnen, breit, dick, seg=6, spitz=0.55):
        """bahnen (n, k, 3) -> bmesh-freies Netz: Punkte, Flaechen, je Punkt (Straehne, Anteil der Laenge)."""
        n, k, _ = bahnen.shape
        tang = np.gradient(bahnen, axis=1)
        tang /= np.maximum(np.linalg.norm(tang, axis=2), 1e-6)[..., None]
        p = bahnen.reshape(-1, 3)
        d = self.feld(p.T)
        g = np.stack([self.feld((p + np.eye(3)[i] * 0.004).T) - d for i in range(3)], axis=1).reshape(n, k, 3)
        norm = g - tang * np.sum(g * tang, axis=2)[..., None]
        norm /= np.maximum(np.linalg.norm(norm, axis=2), 1e-6)[..., None]
        for _ in range(3):                                          # die Lage der Baender nicht springen lassen
            norm[:, 1:-1] = norm[:, :-2] + norm[:, 1:-1] * 2 + norm[:, 2:]
            norm -= tang * np.sum(norm * tang, axis=2)[..., None]
            norm /= np.maximum(np.linalg.norm(norm, axis=2), 1e-6)[..., None]
        quer = np.cross(tang, norm)
        t = np.linspace(0, 1, k)
        huelle = np.interp(t, [0, 0.12, spitz, 0.85, 1.0], [0.55, 1.0, 1.0, 0.55, 0.04])
        w = 2 * np.pi * np.arange(seg) / seg
        b = (np.asarray(breit)[:, None] * huelle)[..., None, None]
        h = (np.asarray(dick)[:, None] * huelle)[..., None, None]
        pk = bahnen[:, :, None, :] + quer[:, :, None, :] * np.cos(w)[None, None, :, None] * b + norm[:, :, None, :] * np.sin(w)[None, None, :, None] * h
        nr = np.arange(n * k * seg).reshape(n, k, seg)
        a, c = nr[:, :-1], nr[:, 1:]
        vier = np.stack([a, np.roll(a, -1, axis=2), np.roll(c, -1, axis=2), c], axis=-1).reshape(-1, 4)
        wer = np.repeat(np.arange(n), k * seg)
        anteil = np.broadcast_to(t[None, :, None], (n, k, seg)).reshape(-1)
        kante = np.broadcast_to(np.sin(w)[None, None, :], (n, k, seg)).reshape(-1)
        return pk.reshape(-1, 3), vier, wer, anteil, kante

    def objekt(self, name, teile, m, kappe=None):
        """teile: Ergebnisse von netz(). Faerbt jede Straehne etwas anders, Ansatz und Unterseite dunkler."""
        pk, vier, rgb = [], [], []
        o = 0
        for p, v, wer, t, kante in teile:
            pk.append(p)
            vier.append(v + o)
            o += len(p)
            ton = self.rng.rand(wer.max() + 1)[wer]
            c = mische(np.broadcast_to(srgb(m.haar), (len(p), 3)), srgb(m.haar_hell), 0.55 * np.clip(ton * 1.6 - 0.7, 0, 1) + 0.16 * t)
            c = mische(c, srgb(m.haar_tief), 0.60 * np.clip(0.75 - ton * 1.7, 0, 1) + 0.38 * (1 - st(0.0, 0.25, t)) + 0.30 * np.clip(-kante, 0, 1))
            rgb.append(np.clip(c, 0, 1))
        ob = netz_objekt(name, np.concatenate(pk), np.concatenate(vier), ['tuch'])
        farbe_setzen(ob, np.concatenate(rgb))
        ob.data.materials.clear()
        ob.data.materials.append(punktfarben_material('koerper_haar', 0.42))
        return ob


def punktfarben_material(name, rau):
    """Material, das die Farbe der Punkte zeigt; ShamanStage erkennt es am Anfang `koerper`."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    k = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    k.layer_name = 'Col'
    mat.node_tree.links.new(k.outputs['Color'], E.eingang(bsdf, 'Base Color'))
    E.eingang(bsdf, 'Roughness').default_value = rau
    return mat


def beidseitig(m, arm, rumpf_dazu=None):
    """feld() fuer beliebige Punkte (n,), auch x < 0."""
    def fn(p):
        q = (np.abs(p[0]).astype(np.float32), p[1].astype(np.float32), p[2].astype(np.float32))
        return feld(q, m, arm, rumpf_dazu)
    return fn


def kopfhaut(m, haaransatz, n, rng, plus=0.0):
    """n Stellen auf dem Schaedel hinter dem Haaransatz: haaransatz(psi) -> kleinste Hoehe z (Kopfmass);
    psi = 0 vorn, +-pi hinten. Liefert Orte (Welt) und Richtung nach aussen."""
    orte, aus = [], []
    gold = math.pi * (3 - math.sqrt(5))
    i = 0
    N = 6000
    wahl = []
    for i in range(N):
        zz = 1 - 2 * (i + 0.5) / N
        r = math.sqrt(1 - zz * zz)
        w = i * gold
        wahl.append((r * math.sin(w), r * math.cos(w), zz))
    wahl = np.array(wahl)
    mitte, halb = (np.array(a) for a in m.schaedel)
    p = mitte + wahl * halb
    psi = np.arctan2(p[:, 0], p[:, 1] - mitte[1])
    gut = p[:, 2] > haaransatz(psi)
    p, wahl = p[gut], wahl[gut]
    idx = np.linspace(0, len(p) - 1, min(n, len(p))).astype(int)
    p, wahl = p[idx], wahl[idx]
    nrm = wahl / halb
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    ort = np.stack([m.ort[0] + p[:, 0] * m.mass * m.breit, m.ort[1] - p[:, 1] * m.mass, m.ort[2] + p[:, 2] * m.mass], axis=1)
    nw = np.stack([nrm[:, 0], -nrm[:, 1], nrm[:, 2]], axis=1)
    return ort + nw * plus, nw


def scheitel(m, n, rng, f_von=0.066, f_bis=-0.075, weg=0.0012):
    """n Stellen laengs des Mittelscheitels, abwechselnd links und rechts."""
    f = np.linspace(f_von, f_bis, n) + rng.uniform(-0.001, 0.001, n)
    x = np.where(np.arange(n) % 2 == 0, 1, -1) * rng.uniform(0.3, 1.6, n) * weg
    z = 0.030 + 0.0820 * np.sqrt(np.clip(1 - ((f + 0.010) / 0.0945) ** 2 - (x / 0.0745) ** 2, 0, 1))
    nrm = np.stack([x / 0.0745 ** 2, (f + 0.010) / 0.0945 ** 2, (z - 0.030) / 0.0820 ** 2], axis=1)
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    ort = np.stack([m.ort[0] + x * m.mass, m.ort[1] - f * m.mass, m.ort[2] + z * m.mass], axis=1)
    nw = np.stack([nrm[:, 0], -nrm[:, 1], nrm[:, 2]], axis=1)
    return ort + nw * 0.004, nw


def oberteil_bauen(m, schnitt, stoff, borte, dick=0.0050, borte_breit=0.0085, h=0.0030, ziel=9000, name='Oberteil'):
    """Eng anliegendes Oberteil. Der Stoff spannt sich ueber die Mitte der Brust, statt ihr zu folgen.
    schnitt(x, y, z) -> Abstand zum Rand des Stoffes in Metern (innen negativ)."""
    def rumpf_hals(p):
        h = hals_feld(p, m)
        if m.kopf_feld is not None:                 # Vogelkopf: die Kehle reicht bis unter das Halsband
            h = weich_min(m.kopf_feld(kopfmass(p, m), m) * m.mass, h, 0.016)
        return weich_min(rumpf_feld(p, m), h, 0.040)

    def koerper(p):
        d = rumpf_hals(p)
        g = m.brust
        return weich_min(d, kegel(p, (0.0, -0.0690, 1.2830), (0.0660, -0.0690, 1.2830), 0.0430 * g, 0.0430 * g), 0.020)

    def fn(p):
        rand = schnitt(*p)
        d = koerper(p) - dick - 0.0012 * _glocke(rand + borte_breit * 0.5, borte_breit * 0.45)       # Borte steht etwas vor
        return weich_max(d, rand, 0.0040).astype(np.float32)
    pk, vier = netz_gespiegelt(fn, (0, -0.175, 1.10), (0.190, 0.135, 1.520), h)
    ob = netz_objekt(name, pk, vier, ['tuch'])
    co, _ = punkte(ob)
    def innen(c):
        q = (np.abs(c[:, 0]), c[:, 1], c[:, 2])
        return rumpf_hals(q) < -0.0025
    beschneiden(ob, innen)
    duenner(ob, ziel)
    co, _ = punkte(ob)
    rand = schnitt(np.abs(co[:, 0]), co[:, 1], co[:, 2])
    rgb = mische(np.broadcast_to(srgb(stoff), (len(co), 3)), srgb(borte), st(-borte_breit - 0.0006, -borte_breit + 0.0006, rand))
    rgb = rgb * (1 - 0.35 * _glocke(rand + borte_breit, 0.0016))[:, None]                    # Naht
    farbe_setzen(ob, rgb)
    return ob


def kappe_bauen(m, haaransatz, plus=0.0035, h=0.0028):
    """Dunkle Haut unter den Straehnen, damit nirgends Kopfhaut durchscheint."""
    b = 0.092
    lo = (0, m.ort[1] - 0.10 * m.mass, m.ort[2] - 0.115 * m.mass)
    hi = (b * m.mass * m.breit, m.ort[1] + 0.120 * m.mass, m.ort[2] + 0.130 * m.mass)

    def fn(p):
        x, f, z = kopfmass(p, m)
        d = ei((x, f, z), *m.schaedel)
        if m.kopf_feld is None:
            d = weich_min(d, ei((x, f, z), (0, 0.030, 0.036), (0.0600, 0.0580, 0.0560)), 0.020)
        else:
            d = weich_min(d, ei((x, f, z), (0, 0.018, 0.016), (0.0540, 0.0560, 0.0480)), 0.024)
        psi = np.arctan2(x, f + 0.010)
        d = d - plus + 0.0015 * rauschen(psi * 26, z * 4, z * 0, 9)
        return (np.maximum(d, (haaransatz(psi) - z) * 0.8) * m.mass).astype(np.float32)
    pk, vier = netz_gespiegelt(fn, lo, hi, h)
    ob = netz_objekt('Haarkappe', pk, vier, ['tuch'])
    duenner(ob, 5000)
    farbe_setzen(ob, mische(np.broadcast_to(srgb(m.haar_tief), (len(ob.data.vertices), 3)), srgb(m.haar), np.full(len(ob.data.vertices), 0.35)))
    ob.data.materials.clear()
    ob.data.materials.append(punktfarben_material('koerper_haar', 0.42))
    return ob
