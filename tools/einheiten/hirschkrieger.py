# -*- coding: utf-8 -*-
"""Hirschkrieger (Einheit hirschkrieger): Figur, Skelett und Gewichte. Form abgenommen 2026-12-29.

Vorgabe des Auftraggebers: Mischwesen aus Hirsch und Affe, nichts Menschliches ausser der grob humanoiden Form,
geht auf zwei Beinen, Zehengaenger erlaubt; kaempft mit Schlag und Tritt.

- Hirsch: Laeufe mit Sprunggelenk und gespaltenen Hufen, Geweih, Lauscher, Brunftmaehne, Flecken, Spiegel, Hauer.
- Affe: Gorillaschultern mit Buckel, ueberlange Arme, Affenhaende (lange Handflaeche, Hakenfinger, kurzer Daumen am Handgelenk),
  Mandrillgesicht mit Wangenwuelsten, Backenbart, Greifschwanz.
- Stammesfarbe: Wangenwuelste, Wickel an den Unterarmen, breite Wickel und Baender am Geweih (kein Lendenschurz, Vorgabe 2026-12-29).

Koerper und Kopf sind Abstandsfelder wie bei echse_natur.py, darauf Fellzotteln (Zotteln): je Zottel ein flacher,
spitzer Schlauch laengs der Haut. Gebaut wird in der Bindehaltung G (Arme 45 Grad abgespreizt, Beine gleich); die abgenommene
Haltung G_STAND ist der Clip stand in hirschkrieger_clips.py. Fell und Farben rechnen in G_STAND, damit sie wie abgenommen sitzen.
Figur schaut nach -Y, ihre linke Seite ist +X, Meter.

Aufrufe hinter -- : hirschkrieger bau [grob]             Figur bauen und nach werkbank/hirschkrieger_rig.blend sichern
                    hirschkrieger entwurf                Bilder der Standfigur
                    hirschkrieger posen <clip,clip>      Vorschau grosser Bilder je Clip
                    hirschkrieger sheets [clip,clip]     Sheets nach sheets/stag_warrior
Alle ausser bau nehmen die gesicherte Figur.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

import bewegung as B
import echse_natur as EN
import frau as F
import wolf_wild as WW
from echse_natur import kurve, mische, pfad, rohr
from wolf_wild import ei, kegel, rauschen, schlauch, st, tab, weich_max, weich_min

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

FARBEN = {
    'hk_fell': '#844629',       # rotbraunes Sommerfell
    'hk_fell_tief': '#5E3220',
    'hk_maehne': '#3A2820',     # Brunftmaehne, Buckel
    'hk_maehne_hell': '#7A5638',
    'hk_hell': '#D8BD93',       # Bauch, Kehle, Innenseiten
    'hk_fleck': '#F0E4CB',      # Kitzflecken, Spiegel
    'hk_lauf': '#2E231F',       # Laeufe, Unterarme, Haende
    'hk_haut': '#3A3134',       # Gesicht, Handflaechen
    'hk_haut_hell': '#6A5A58',
    'hk_nase': '#17130F',
    'hk_horn': '#1B1614',       # Hufe, durchgehend dunkel; Naegel
    'hk_horn_hell': '#8A7B66',
    'hk_geweih_tief': '#6B5238',
    'hk_geweih': '#BFA577',
    'hk_geweih_spitze': '#F3E8CC',
    'hk_moos': '#6F8B35',
    'hk_blatt': '#8DAA3C',
    'hk_wurzel': '#6A4A2E',
    'hk_zahn': '#EFE6CC',
    'hk_iris': '#F2A51E',
    'hk_iris_rand': '#7A3A08',
    'hk_pupille': '#0A0706',
    'hk_glanz': '#FFFFFF',
    'hk_ohr': '#C99F86',
}


def lin(name):
    return np.array(F.srgb(FARBEN['hk_' + name]), dtype=np.float64)


TUCH = np.array([0.84, 0.84, 0.84])         # traegt die Stammesfarbe (Maske 1)

# =============================================================================
# Masse und Haltung (je Seite in der Form der linken Seite, x nach aussen)
# =============================================================================

SPIELMASS = 1.30            # so viel kleiner steht er in der Zelle; im Spiel gilt sprite_scale 1,5-fach (LIESMICH.md)

RUMPF = [                   # (z, halbe Breite, halbe Tiefe, Mitte y): nach vorn gebeugt, tiefe Tonne statt Taille
    (0.930, 0.085, 0.080, 0.085), (0.985, 0.142, 0.122, 0.085), (1.060, 0.158, 0.138, 0.078), (1.140, 0.172, 0.142, 0.052),
    (1.225, 0.176, 0.150, 0.018), (1.320, 0.204, 0.172, -0.020), (1.420, 0.236, 0.194, -0.048), (1.510, 0.250, 0.196, -0.054),
    (1.590, 0.228, 0.178, -0.036), (1.660, 0.170, 0.140, -0.010), (1.720, 0.085, 0.085, 0.000)]
HALS = [(V(0, -0.020, 1.600), 0.150), (V(0, -0.160, 1.690), 0.128), (V(0, -0.275, 1.745), 0.102)]
SCHWANZ = [(V(0.000, 0.150, 1.150), 0.050), (V(0.010, 0.280, 1.105), 0.041), (V(0.035, 0.400, 1.020), 0.035), (V(0.070, 0.510, 1.000), 0.031),
           (V(0.105, 0.590, 1.080), 0.028), (V(0.115, 0.590, 1.200), 0.026), (V(0.095, 0.510, 1.285), 0.025), (V(0.060, 0.425, 1.270), 0.023),
           (V(0.045, 0.395, 1.190), 0.018)]
_c, _l = kurve([a for a, _ in SCHWANZ], 5)
SCHWANZ_FEIN = [(a, float(np.interp(l, range(len(SCHWANZ)), [k[1] for k in SCHWANZ]))) for a, l in zip(_c, _l)]

G_STAND = {                 # die abgenommene Haltung
    1: {'hu': V(0.128, 0.070, 1.020), 'kn': V(0.190, -0.150, 0.760), 'ho': V(0.190, 0.100, 0.455), 'fe': V(0.196, -0.015, 0.118), 'aus': 9.0,
        'sch': V(0.285, -0.045, 1.535), 'el': V(0.462, 0.060, 1.210), 'hg': V(0.480, -0.125, 0.870), 'hand': V(0.00, -0.28, -1.0), 'beuge': 1.0},
    -1: {'hu': V(0.128, 0.070, 1.020), 'kn': V(0.208, -0.075, 0.732), 'ho': V(0.214, 0.210, 0.452), 'fe': V(0.236, 0.120, 0.118), 'aus': 20.0,
         'sch': V(0.285, -0.045, 1.535), 'el': V(0.482, 0.045, 1.215), 'hg': V(0.448, -0.285, 1.040), 'hand': V(-0.22, -0.95, -0.05), 'beuge': 1.25},
}
_sch, _d = V(0.285, -0.045, 1.535), V(1, 0, -1).normalized()
_f = (_d + V(0, -0.10, 0)).normalized()
_el = _sch + _d * 0.3855
G = {s: {'hu': V(0.128, 0.070, 1.020), 'kn': V(0.190, -0.150, 0.760), 'ho': V(0.190, 0.100, 0.455), 'fe': V(0.196, -0.015, 0.118), 'aus': 12.0,
         'sch': _sch, 'el': _el, 'hg': _el + _f * 0.384, 'hand': _f, 'beuge': 0.9} for s in (1, -1)}       # Bindehaltung, beide Seiten gleich
# Bein: (Lage, halbe Breite, halbe Tiefe); 0 Huefte, 1 Knie, 2 Sprunggelenk, 3 Fesselkopf
BEIN = [(0.00, 0.098, 0.122), (0.25, 0.106, 0.138), (0.50, 0.098, 0.124), (0.75, 0.076, 0.092), (0.92, 0.060, 0.070), (1.00, 0.054, 0.060),
        (1.15, 0.053, 0.064), (1.40, 0.046, 0.056), (1.70, 0.033, 0.039), (1.90, 0.030, 0.036), (2.00, 0.033, 0.041), (2.15, 0.030, 0.036),
        (2.50, 0.026, 0.030), (2.80, 0.027, 0.032), (3.00, 0.034, 0.038)]
ARM = [(0.00, 0.086), (0.18, 0.082), (0.45, 0.071), (0.75, 0.060), (0.95, 0.055), (1.05, 0.060), (1.25, 0.071), (1.50, 0.066), (1.78, 0.050), (1.95, 0.044), (2.00, 0.044)]
# Affenhand: Handflaeche lang und schmal, Finger lange Haken, Daumen kurz und weit hinten am Handgelenk
FINGER = [(0.042, 0.148, 0.0148, 0.94), (0.014, 0.160, 0.0156, 1.04), (-0.014, 0.157, 0.0152, 1.00), (-0.041, 0.142, 0.0138, 0.88)]     # zur Daumenseite, Ansatz, Dicke, Laenge

KOPF_ORT = V(0.0, -0.300, 1.770)
KOPF_NEIGUNG = math.radians(17)
KOPF_MASS = 1.10
_DREH = Matrix.Rotation(KOPF_NEIGUNG, 3, 'X')
SCHNAUZE = [                # (f, oben, unten, halbe Breite)
    (0.030, 0.086, -0.046, 0.064), (0.080, 0.079, -0.050, 0.061), (0.115, 0.060, -0.051, 0.0535), (0.150, 0.047, -0.050, 0.0490),
    (0.190, 0.040, -0.048, 0.0480), (0.225, 0.035, -0.045, 0.0465), (0.250, 0.027, -0.038, 0.0400), (0.266, 0.010, -0.026, 0.0250)]
KIEFER = [
    (0.010, -0.020, -0.082, 0.054), (0.070, -0.030, -0.092, 0.0500), (0.130, -0.034, -0.090, 0.0430), (0.190, -0.034, -0.084, 0.0390),
    (0.228, -0.034, -0.074, 0.0320), (0.248, -0.036, -0.058, 0.0190)]
AUGE = V(0.0415, 0.0985, 0.0530)
AUGE_R = 0.0165
AUGE_HALB = (0.0175, 0.0105)


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def welt(x, f, z):
    return KOPF_ORT + _DREH @ (V(x, -f, z) * KOPF_MASS)


def kopfmass(p):
    m = np.array(_DREH.transposed())
    q = [(p[i] - KOPF_ORT[i]) / KOPF_MASS for i in range(3)]
    r = [m[i][0] * q[0] + m[i][1] * q[1] + m[i][2] * q[2] for i in range(3)]
    return r[0], -r[1], r[2]


def huf_lage(s):
    """Lage im Huf (x quer, y laengs, z hoch) -> Form der linken Seite."""
    g = G[s]
    dr = Matrix.Rotation(math.radians(g['aus']), 3, 'Z')
    o = V(g['fe'].x, g['fe'].y, 0)
    return lambda x, y, z: o + dr @ V(x, y, z)


def hand_achsen(s):
    """Laengs, Handflaeche (zum Koerper), Daumenseite; Form der linken Seite."""
    f = G[s]['hand'].normalized()
    innen = V(f.z, 0, -f.x).normalized()
    vorn = innen.cross(f).normalized()
    return f, innen, vorn


def finger_punkte(s):
    """Je Finger (Daumen zuletzt) Gelenkpunkte mit Radius; Form der linken Seite."""
    hand, b = G[s]['hg'], G[s]['beuge']
    f, innen, vorn = hand_achsen(s)
    aus = []
    for ab, start, r, mass in FINGER:
        p = hand + f * start + vorn * ab
        pk = [(hand + f * 0.060 + vorn * ab * 0.80, r * 1.10), (p, r * 1.06)]
        for grad, lang, dick in ((20, 0.064, 1.00), (62, 0.050, 0.94), (98, 0.036, 0.80)):
            w = math.radians(grad * b)
            p = p + (f * math.cos(w) + innen * math.sin(w) + vorn * ab * 2.6) * lang * mass      # leicht gespreizt
            pk.append((p, r * dick))
        aus.append(pk)
    p = hand + f * 0.022 + vorn * 0.026 + innen * 0.010
    r1 = (f * 0.62 + vorn * 0.72 + innen * 0.30).normalized()
    r2 = (f * 0.86 + vorn * 0.16 + innen * 0.48).normalized()
    aus.append([(p, 0.0200), (p + r1 * 0.040, 0.0165), (p + r1 * 0.040 + r2 * 0.034, 0.0130)])
    return aus


# =============================================================================
# Felder
# =============================================================================

def rumpf_feld(p):
    x, y, z = p
    rx, ry, cy = (tab(RUMPF, z, k) for k in (1, 2, 3))
    g = ((np.abs(x) / rx) ** 2.3 + (np.abs(y - cy) / ry) ** 2.3 + 1e-9) ** (1 / 2.3)
    d = (g - 1) * np.minimum(rx, ry)
    d = weich_max(d, np.maximum(RUMPF[0][0] - z, z - RUMPF[-1][0]), 0.015)
    q = (np.abs(x), y, z)
    d = weich_min(d, ei(p, (0, 0.070, 1.575), (0.205, 0.125, 0.160)), 0.055)                    # Buckel
    d = weich_min(d, ei(q, (0.108, -0.196, 1.470), (0.112, 0.060, 0.092)), 0.030)               # Brustmuskel
    d = weich_min(d, ei(q, (0.158, 0.060, 1.410), (0.100, 0.085, 0.180)), 0.045)                # breiter Rueckenmuskel
    d = weich_min(d, kegel(q, V(0.030, -0.040, 1.690), V(0.255, -0.030, 1.600), 0.080, 0.084), 0.040)   # Kapuzenmuskel
    d = weich_min(d, ei(p, (0, -0.090, 1.190), (0.130, 0.080, 0.130)), 0.040)                   # Bauch
    d = weich_min(d, ei(q, (0.076, 0.135, 0.995), (0.090, 0.086, 0.105)), 0.035)                # Keulen
    d = weich_min(d, pfad(p, HALS), 0.055)
    return d


def _lagen(p, achse, form, tief=False):
    """Schlauch um die Achse mit laufender Dicke."""
    d = None
    us = sorted(set([f[0] for f in form]))
    fein = np.unique(np.concatenate([np.linspace(a, b, 4) for a, b in zip(us, us[1:])]))

    def ort(u):
        i = min(int(u), len(achse) - 2)
        return achse[i].lerp(achse[i + 1], u - i)
    lo, hi = [float(c.min()) for c in p], [float(c.max()) for c in p]
    for a, b in zip(fein, fein[1:]):
        A, B = ort(a), ort(b)
        if any(lo[i] > max(A[i], B[i]) + 0.24 or hi[i] < min(A[i], B[i]) - 0.24 for i in range(3)):
            continue
        ab = B - A
        t = np.clip(sum((p[i] - A[i]) * ab[i] for i in range(3)) / ab.length_squared, 0, 1)
        r = [p[i] - A[i] - ab[i] * t for i in range(3)]
        bx = tab(form, a, 1) * (1 - t) + tab(form, b, 1) * t
        by = tab(form, a, 2) * (1 - t) + tab(form, b, 2) * t if tief else bx
        k = (np.sqrt((r[0] / bx) ** 2 + (r[1] ** 2 + r[2] ** 2) / by ** 2) - 1) * np.minimum(bx, by) if tief else np.sqrt(r[0] ** 2 + r[1] ** 2 + r[2] ** 2) - bx
        d = k if d is None else np.minimum(d, k)
    return np.full(p[0].shape, 9.0) if d is None else d


def bein_feld(p, s):
    g = G[s]
    hu, kn, ho, fe = g['hu'], g['kn'], g['ho'], g['fe']
    d = _lagen(p, (hu, kn, ho, fe), BEIN, True)
    kipp = Matrix.Rotation(math.atan2(kn.y - hu.y, hu.z - kn.z), 3, 'X')
    d = weich_min(d, ei(p, hu.lerp(kn, 0.42) + V(0.016, -0.052, 0.004), (0.084, 0.070, 0.165), kipp), 0.030)      # Strecker
    d = weich_min(d, ei(p, hu.lerp(kn, 0.36) + V(0.006, 0.072, -0.010), (0.080, 0.070, 0.160), kipp), 0.040)      # Beuger
    d = weich_min(d, ei(p, kn + V(0, -0.044, 0.004), (0.036, 0.026, 0.046)), 0.018)                               # Kniescheibe
    ferse = ho + V(0, 0.034, 0.030)
    d = weich_min(d, ei(p, kn.lerp(ho, 0.30) + V(0, 0.034, 0.014), (0.046, 0.044, 0.105), Matrix.Rotation(math.atan2(ho.y - kn.y, kn.z - ho.z), 3, 'X')), 0.030)
    d = weich_min(d, kegel(p, kn.lerp(ho, 0.55) + V(0, 0.040, 0.012), ferse, 0.0150, 0.0165), 0.020)              # Achillessehne
    d = weich_min(d, ei(p, ferse, (0.022, 0.022, 0.030)), 0.014)
    L = huf_lage(s)
    # Fessel und gespaltener Huf
    d = weich_min(d, kegel(p, fe, L(0, -0.036, 0.078), 0.036, 0.034), 0.016)
    huf = None
    for q in (1, -1):
        k = weich_min(kegel(p, L(0.021 * q, -0.030, 0.074), L(0.028 * q, -0.124, 0.022), 0.0270, 0.0225), ei(p, L(0.026 * q, -0.058, 0.018), (0.0290, 0.054, 0.038)), 0.012)
        huf = k if huf is None else np.minimum(huf, k)
    huf = np.maximum(huf, -p[2])
    d = weich_min(d, huf, 0.006)
    for q in (1, -1):                                                                       # Afterklauen
        d = weich_min(d, kegel(p, L(0.020 * q, 0.030, 0.118), L(0.026 * q, 0.052, 0.086), 0.0135, 0.0090), 0.006)
    return d


def arm_feld(p, s):
    g = G[s]
    sch, el, hg = g['sch'], g['el'], g['hg']
    d = _lagen(p, (sch, el, hg), ARM)
    d = weich_min(d, ei(p, sch + V(0.020, 0.0, 0.000), (0.112, 0.112, 0.120)), 0.040)                             # Deltamuskel
    ab = (el - sch).normalized()
    f = (hg - el).normalized()
    d = weich_min(d, ei(p, sch.lerp(el, 0.55) + V(-0.004, -0.036, 0), (0.050, 0.046, 0.090)), 0.028)              # Bizeps
    d = weich_min(d, ei(p, sch.lerp(el, 0.55) + V(0.010, 0.036, 0), (0.054, 0.048, 0.105)), 0.030)               # Trizeps
    d = weich_min(d, ei(p, el + V(0.004, 0.034, -0.002) - f * 0.006, (0.026, 0.026, 0.030)), 0.016)               # Ellbogen
    # Hand
    fl, innen, vorn = hand_achsen(s)
    m = [[fl[i], vorn[i], innen[i]] for i in range(3)]
    d = weich_min(d, ei(p, hg + fl * 0.082, (0.092, 0.050, 0.028), m), 0.022)
    finger = None
    for pk in finger_punkte(s):
        k = pfad(p, pk)
        finger = k if finger is None else weich_min(finger, k, 0.0015)
    return weich_min(d, finger, 0.007)


def koerper_feld(p, schwanz=True):
    d = np.full(p[0].shape, 9.0)
    lo, hi = [float(c.min()) for c in p], [float(c.max()) for c in p]
    if hi[2] > 0.80 and lo[1] < 0.36:
        d = weich_min(d, rumpf_feld(p), 0.001)
    if schwanz and hi[1] > 0.02 and lo[2] < 1.40 and hi[2] > 0.80:
        d = weich_min(d, pfad(p, SCHWANZ_FEIN), 0.030)
    for s in (1, -1):
        if s * (hi[0] if s > 0 else lo[0]) < -0.10:
            continue
        q = (p[0] * s, p[1], p[2])
        if lo[2] < 1.25:
            d = weich_min(d, bein_feld(q, s), 0.034)
        if hi[2] > 0.50:              # die haengende Hand reicht bis unters Knie
            d = weich_min(d, arm_feld(q, s), 0.034)
    return np.maximum(d, -p[2])


# --- Kopf ---

def auge_achsen():
    n = V(0.56, 0.80, 0.06).normalized()
    u = V(-n.y, n.x, 0).normalized()            # zur Nase hin
    v = u.cross(n)
    v = v if v.z > 0 else -v
    c, si = math.cos(math.radians(-14)), math.sin(math.radians(-14))      # innerer Winkel tiefer: grimmig
    return n, u * c + v * si, v * c - u * si


def lippe(f):
    return np.interp(f, (0.085, 0.120, 0.160, 0.210, 0.250), (-0.024, -0.037, -0.041, -0.037, -0.032))


def wulst_achse():
    return [(V(0.0290, 0.112, 0.0480), 0.0170), (V(0.0335, 0.150, 0.0330), 0.0185), (V(0.0320, 0.190, 0.0250), 0.0170), (V(0.0270, 0.224, 0.0200), 0.0110)]


def kopf_feld(p):
    x, f, z = kopfmass(p)
    x = np.abs(x)
    q = (x, f, z)
    d = ei(q, (0, 0.000, 0.034), (0.074, 0.088, 0.066))
    d = weich_min(d, schlauch(x, f, z, SCHNAUZE, 2.3, 3.0, mitte=0.42, rand=0.010), 0.020)
    d = weich_min(d, schlauch(x, f, z, KIEFER, 3.0, 2.3, mitte=0.62, rand=0.010), 0.010)
    d = weich_min(d, ei(q, (0.056, 0.050, 0.004), (0.028, 0.056, 0.034)), 0.022)                        # Jochbein
    d = weich_min(d, kegel(q, V(0.000, 0.108, 0.0790), V(0.058, 0.078, 0.0830), 0.0165, 0.0150), 0.014)    # Brauenwulst
    d = weich_min(d, pfad(q, [(V(0, 0.105, 0.0620), 0.0110), (V(0, 0.170, 0.0440), 0.0120), (V(0, 0.236, 0.0300), 0.0150)]), 0.010)    # Nasenruecken
    w = pfad(q, wulst_achse())
    rille = 0.0030 * np.cos((z + 0.35 * f) * 2 * math.pi / 0.0125) * st(0.012, -0.004, w)               # Rillen der Wuelste
    d = weich_min(d, w - rille, 0.0045)
    d = weich_min(d, ei(q, (0.012, 0.2520, 0.0060), (0.0300, 0.0215, 0.0250)), 0.010)                   # Nasenspiegel
    d = weich_min(d, ei(q, (0.040, 0.004, 0.092), (0.026, 0.026, 0.030)), 0.018)                        # Rosenstock
    # Auge
    n, u, v = auge_achsen()
    r = [q[i] - AUGE[i] for i in range(3)]
    lu, lv, ln = (sum(r[i] * a[i] for i in range(3)) for a in (u, v, n))
    kugel = np.sqrt(lu ** 2 + lv ** 2 + ln ** 2)
    d = weich_min(d, kugel - (AUGE_R + 0.0040), 0.008)
    spalt = (np.sqrt((lu / AUGE_HALB[0]) ** 2 + (lv / AUGE_HALB[1]) ** 2) - 1.0) * AUGE_HALB[1]
    d = weich_max(d, -np.maximum(spalt, 0.002 - ln), 0.0022)
    # Nuestern und Maulspalt
    d = weich_max(d, -ei(q, (0.0235, 0.2690, 0.0040), (0.0085, 0.0100, 0.0065)), 0.0030)
    spalt = np.maximum(np.abs(z - lippe(f)) - 0.0024 - 0.0030 * st(0.12, 0.17, f) * st(0.215, 0.185, f), 0.082 - f)
    d = weich_max(d, -np.maximum(spalt, -0.013 - d), 0.0024)
    return d * KOPF_MASS


# =============================================================================
# Netz und Farbe
# =============================================================================

def netz(name, fn, lo, hi, h):
    d = EN.feld_auswerten(fn, lo, hi, h)
    pk, vier = WW.feld_netz(d, lo, h)
    ob = WW.netz_objekt(name, pk, vier, [])
    F.groesste_insel(ob)
    E.log('  %s: %d Punkte' % (name, len(ob.data.vertices)))
    return ob


def achslage(q, pts):
    return EN._achse(q, pts)


def bereiche(co):
    """Anteile je Punkt: welches Glied, Lage laengs der Achse; alles in der Form der linken Seite."""
    n = len(co)
    aus = {k: np.zeros(n) for k in ('ua', 'ub', 'us', 'arm', 'bein', 'schwanz')}
    s = np.where(co[:, 0] >= 0, 1, -1)
    q = co.copy()
    q[:, 0] *= s
    dr, _ = achslage(co, [V(0, 0.08, 0.95), V(0, 0.03, 1.25), V(0, 0.0, 1.55), V(0, 0.02, 1.72)])
    ds, us = achslage(co, [a for a, _ in SCHWANZ])
    for seite in (1, -1):
        m = s == seite
        g = G[seite]
        da, ua = achslage(q[m], [g['sch'], g['el'], g['hg'], g['hg'] + g['hand'].normalized() * 0.20])
        db, ub = achslage(q[m], [g['hu'], g['kn'], g['ho'], g['fe'], huf_lage(seite)(0, -0.10, 0.02)])
        arm = (da < np.where(ua > 1.6, 0.17, 0.115)) & (q[m][:, 0] > 0.24) & (da < db)
        bein = (q[m][:, 2] < 1.06) & ~arm & (db < 0.20)
        aus['ua'][m], aus['ub'][m] = ua, ub
        aus['arm'][m], aus['bein'][m] = arm * st(0.05, 0.35, ua), bein * st(1.08, 0.94, q[m][:, 2])
    schwanz = (ds < 0.07) & (co[:, 1] > 0.24) & (co[:, 2] > 0.86)
    aus['schwanz'], aus['us'] = schwanz.astype(float), us
    aus['arm'][schwanz] = 0
    aus['bein'][schwanz] = 0
    aus['q'], aus['s'], aus['rumpf'] = q, s, np.clip(1 - aus['arm'] - aus['bein'] - aus['schwanz'], 0, 1)
    return aus


def stand_lage(co, no, b):
    """Orte und Normalen der Arme so gedreht, wie sie im Stand haengen; dazu die Rueckdrehung je Punkt (n, 3, 3).
    Fell und Farbe rechnen damit, sonst saesse die Maehne in der Bindehaltung falsch."""
    g, z = G[1], G_STAND[1]
    d0, d1 = (g['el'] - g['sch']).normalized(), (z['el'] - z['sch']).normalized()
    f0, f1 = (g['hg'] - g['el']).normalized(), (z['hg'] - z['el']).normalized()
    q1 = d0.rotation_difference(d1)
    q2 = (q1 @ f0).rotation_difference(f1) @ q1
    R1, R2 = np.array(q1.to_matrix()), np.array(q2.to_matrix())
    s, sp_ = b['s'], np.array(g['sch'])
    q, n = co.copy(), no.copy()
    q[:, 0] *= s
    n[:, 0] *= s
    el0 = np.array(g['el'])
    el1 = sp_ + R1 @ (el0 - sp_)
    unten = st(0.9, 1.1, b['ua'])[:, None]
    a = b['arm'][:, None]
    q = q * (1 - a) + a * ((1 - unten) * (sp_ + (q - sp_) @ R1.T) + unten * (el1 + (q - el0) @ R2.T))
    n = n * (1 - a) + a * ((1 - unten) * (n @ R1.T) + unten * (n @ R2.T))
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
    q[:, 0] *= s
    n[:, 0] *= s
    M = np.where((b['ua'] < 1.0)[:, None, None], R1.T[None], R2.T[None])
    M = np.where((b['arm'] > 0.5)[:, None, None], M, np.eye(3)[None])
    sp3 = np.ones((len(co), 3))
    sp3[:, 0] = s
    M = M * sp3[:, :, None] * sp3[:, None, :]                    # rechte Seite gespiegelt
    return q, n, M


def handrichtung(no, b):
    """Anteil der Normalen zur Handflaeche hin (1 Handflaeche, -1 Handruecken) und die Handachse je Punkt."""
    zur, achse = np.zeros(len(no)), np.zeros((len(no), 3))
    for s in (1, -1):
        f, innen, _ = hand_achsen(s)
        m = b['s'] == s
        zur[m] = no[m] @ np.array(sp(innen, s))
        achse[m] = np.array(sp(f, s))
    return zur, achse


def hoehe_maehne(co, no):
    """Anteil Maehne: Hals, Buckel, Schultern, Brust oben."""
    x, y, z = co.T
    m = st(1.44, 1.58, z + 0.28 * np.maximum(y, 0) + 0.05 * rauschen(x * 11, y * 11, z * 11, 5))
    keil = st(1.26, 1.48, z) * st(0.115, 0.045, np.abs(x) + 0.35 * (1.50 - z)) * st(0.0, -0.10, y)      # Keil bis aufs Brustbein
    return np.maximum(m, keil)


def fellfarbe(co, no, b, flecken):
    x, y, z = co.T
    n = len(co)
    q = b['q']
    rau = rauschen(x * 16, y * 16, z * 16, 2)
    fein = rauschen(x * 60, y * 60, z * 60, 9)
    c = np.tile(lin('fell'), (n, 1))
    c = mische(c, lin('fell_tief'), np.clip(0.30 + 0.35 * rau + 0.45 * st(0.0, 0.8, no[:, 1]) * b['rumpf'], 0, 1))
    # helle Unterseite: Bauch, Innenseiten der Schenkel und Oberarme
    vorn = st(-0.25, -0.75, no[:, 1]) * st(0.155, 0.095, np.abs(x)) * st(1.44, 1.36, z) * b['rumpf']
    innen = -no[:, 0] * b['s']
    c = mische(c, lin('hell'), np.clip(0.95 * vorn + b['bein'] * 0.85 * st(0.25, 0.75, innen) * st(0.95, 0.60, b['ub'])
                                       + b['arm'] * 0.55 * st(0.35, 0.85, innen) * st(0.95, 0.70, b['ua']), 0, 1))
    # Spiegel am Hinterteil
    spiegel = st(0.14, 0.20, y) * st(0.150, 0.105, np.abs(x)) * st(0.90, 0.95, z) * st(1.13, 1.07, z) * (1 - b['schwanz'])
    c = mische(c, lin('fleck'), spiegel)
    # Flecken wie beim Damhirsch
    c = mische(c, lin('fleck'), flecken * (1 - vorn) * (1 - spiegel))
    m = hoehe_maehne(co, no) * (1 - st(0.55, 0.95, b['ua']) * b['arm'])
    c = mische(c, lin('maehne'), m)
    # Unterarme und Laeufe dunkel
    c = mische(c, lin('lauf'), np.clip(b['arm'] * st(0.85, 1.35, b['ua'] + 0.10 * rau) + b['bein'] * st(1.05, 1.65, b['ub'] + 0.12 * rau), 0, 1))
    # Greifschwanz: Oberseite dunkel, Ende weiss
    c = mische(c, lin('fell_tief'), 0.6 * b['schwanz'])
    c = mische(c, lin('fleck'), b['schwanz'] * st(6.3, 7.0, b['us']))
    return c * (1.0 + 0.10 * fein)[:, None]


def flecken_orte(co, no, b):
    """Flecken in lockeren Reihen auf Flanken, Ruecken und Keulen."""
    z = co[:, 2]
    wo = (((b['rumpf'] > 0.5) & (z > 1.00) & (z < 1.52) & ((no[:, 1] > -0.1))) | ((b['bein'] > 0.5) & (b['ub'] < 0.85) & (no[:, 0] * b['s'] > 0.10)))
    wo &= ~((np.abs(co[:, 0]) < 0.12) & (co[:, 1] > 0.13) & (z < 1.12))
    i = np.nonzero(wo)[0]
    ks = EN.keime(co[i], np.full(len(i), 0.088), 21)
    ort = co[i][ks]
    gross = np.random.RandomState(5).uniform(0.017, 0.026, len(ort))
    return ort, gross


def flecken_anteil(co, orte):
    ort, gross = orte
    aus = np.zeros(len(co))
    for o, g in zip(ort, gross):
        d = np.linalg.norm(co - o, axis=1)
        aus = np.maximum(aus, st(g * 1.25, g * 0.80, d))
    return aus


# =============================================================================
# Zotteln
# =============================================================================

def zotteln(S, ort, nor, richtung, lang, dick, wurzel, spitze, hub=0.16, fall=0.22, saat=1, seg=6, ringe=6, frei=False):
    """Viele spitze Fellstraehnen auf einmal. ort, nor, richtung: (n, 3); lang, dick: (n,); Farben (n, 3)."""
    n = len(ort)
    rng = np.random.RandomState(saat)
    if frei:                                    # haengt, statt anzuliegen
        nor = np.cross(np.cross(richtung, nor + np.array([0, -0.05, 0])), richtung)
        nor = nor / np.maximum(np.linalg.norm(nor, axis=1), 1e-6)[:, None]
    t = richtung - nor * np.sum(richtung * nor, axis=1)[:, None]
    t = t / np.maximum(np.linalg.norm(t, axis=1), 1e-6)[:, None]
    quer = np.cross(nor, t)
    t = t + quer * rng.normal(0, 0.16, n)[:, None]
    t /= np.linalg.norm(t, axis=1)[:, None]
    quer = np.cross(nor, t)
    lang = lang * rng.uniform(0.78, 1.18, n)
    us = np.linspace(0, 1, ringe)
    win = 2 * math.pi * np.arange(seg) / seg
    pk = np.empty((n, ringe, seg, 3))
    rgb = np.empty((n, ringe, seg, 3))
    ton = rng.uniform(0.80, 1.18, n)
    for i, u in enumerate(us):
        c = ort - nor * (dick * 0.35)[:, None] + t * (lang * u)[:, None] + nor * (lang * hub * math.sin(math.pi * min(1.0, 0.15 + 0.75 * u)))[:, None]
        c = c - np.array([0, 0, 1.0]) * (lang * fall * u * u)[:, None]
        w = dick * (1.0 - u ** 1.7) * (0.80 + 0.45 * math.sin(math.pi * min(1.0, u * 1.3 + 0.1))) + 0.0004
        f = wurzel + (spitze - wurzel) * (u ** 1.2)
        for j, a in enumerate(win):
            h = math.sin(a)
            pk[:, i, j] = c + quer * (w * math.cos(a))[:, None] + nor * (w * 0.50 * h)[:, None]
            rgb[:, i, j] = f * (ton * (0.80 + 0.26 * max(h, -0.4) + 0.16 * u))[:, None]
    fl = []
    for i in range(ringe - 1):
        for j in range(seg):
            k = (j + 1) % seg
            fl.append((i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j))
    fl = np.array(fl)
    if np.cross(pk[0, 0, 1] - pk[0, 0, 0], pk[0, 1, 0] - pk[0, 0, 0]).dot(pk[0, 0, 0] - pk[0, 0].mean(axis=0)) < 0:
        fl = fl[:, ::-1]
    S.stapel(pk.reshape(-1, 3), (fl[None] + (np.arange(n) * ringe * seg)[:, None, None]).reshape(-1, 4), rgb.reshape(-1, 3), wurzeln=ort, je=ringe * seg)


class Sammler(EN.Sammler):
    """Wie EN.Sammler, dazu ganze Felder auf einmal. jetzt = Knochen der naechsten Teile: Name, Funktion (Punkt) -> Name oder
    Gewichte, oder None (Gewichte der Haut). Fellstraehnen nehmen ganz die Gewichte ihrer Wurzel, sonst zerren sie."""

    def __init__(self):
        super().__init__()
        self.jetzt = None

    def dazu(self, pk, flaechen, rgb, knochen=None, maske=None):
        super().dazu(pk, flaechen, rgb, knochen or self.jetzt, maske)

    def stapel(self, pk, fl, rgb, maske=0.0, wurzeln=None, je=1):
        n0 = len(self.pk)
        self.pk += [tuple(p) for p in pk]
        self.fl += [tuple(int(i) + n0 for i in f) for f in fl]
        self.rgb += [tuple(c) for c in rgb]
        self.maske += [maske] * len(pk)
        if wurzeln is None or self.jetzt:
            self.wer += [self.jetzt] * len(pk)
        else:
            for w in wurzeln:
                self.wer += [Vector(w)] * je

    def fertig(self, name, skelett, haut):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.pk, [], self.fl)
        me.update()
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        EN.attribute(ob, np.array(self.rgb), np.array(self.maske, dtype=np.float32))
        gruppen = {}

        def geben(ix, w):
            for n, x in ({w: 1.0} if isinstance(w, str) else w).items():
                if n not in gruppen:
                    gruppen[n] = ob.vertex_groups.new(name=n)
                gruppen[n].add(ix, x, 'REPLACE')
        i = 0
        while i < len(self.wer):
            k = self.wer[i]
            j = i + 1
            if isinstance(k, (str, Vector)):
                while j < len(self.wer) and self.wer[j] is k:
                    j += 1
            geben(list(range(i, j)), k if isinstance(k, str) else haut(k) if isinstance(k, Vector) else k(Vector(self.pk[i])) if k else haut(Vector(self.pk[i])))
            i = j
        E._binden(ob, skelett)
        E.log('  %s: %d Punkte' % (name, len(self.pk)))
        return ob


def fell_koerper(S, ob, orte):
    """Zotteln auf dem Koerper: Laenge und Strich nach Gegend."""
    co0, no0 = F.punkte(ob)
    b = bereiche(co0)
    co, no, zurueck = stand_lage(co0, no0, b)
    x, y, z = co.T
    m = hoehe_maehne(co, no) * (1 - st(0.45, 0.85, b['ua']) * b['arm'])
    lang = np.full(len(co), 0.040)
    lang = lang + 0.095 * m
    lang = lang + b['bein'] * 0.022 * st(0.0, 0.7, no[:, 1]) * st(1.0, 0.6, b['ub'])
    # Unterarm: lange Fransen hinten aussen wie beim Gorilla
    franse = st(-0.35, 0.55, no[:, 1] + 0.5 * no[:, 0] * b['s'])
    lang = lang + b['arm'] * (0.020 + 0.075 * franse * np.interp(b['ua'], (0.4, 0.85, 1.1, 1.38), (0.2, 1.0, 0.95, 0.35)))
    lang = np.where(b['schwanz'] > 0, np.interp(b['us'], (0, 5, 6.3, 7, 8), (0.030, 0.034, 0.055, 0.075, 0.060)), lang)
    # Bueschel am Sprunggelenk
    hacke = b['bein'] * np.exp(-((b['ub'] - 1.93) / 0.14) ** 2) * st(0.1, 0.6, no[:, 1])
    lang = lang + 0.045 * hacke
    # Handruecken: kurzes Fell bis zu den Knoecheln, Finger und Handflaeche nackt
    zur, handachse = handrichtung(no0, b)
    ruecken = b['arm'] * st(1.95, 1.97, b['ua']) * st(2.74, 2.66, b['ua']) * st(0.10, -0.15, zur)
    for s in (1, -1):                           # der Daumen bleibt nackt
        dp = finger_punkte(s)[-1]
        nah = pfad(b['q'].T, [(q_, 0.0) for q_, _ in dp[1:]]) < 0.030
        ruecken = ruecken * ~(nah & (b['s'] == s))
    lang = np.where(ruecken > 0.5, 0.036 - 0.012 * st(2.2, 2.7, b['ua']), lang)
    ohne = (b['arm'] * st(1.31, 1.35, b['ua']) * (ruecken < 0.5)) + (b['bein'] * st(1.70, 1.80, b['ub']) * (hacke < 0.15))
    dichte = np.clip(lang * 0.40, 0.0145, 0.036)
    i = np.nonzero((ohne < 0.5) & (z > 0.30))[0]
    ks = i[EN.keime(co0[i], dichte[i], 31)]
    p, n_, bb = co[ks], no[ks], {k: v[ks] for k, v in b.items()}
    # Strich: abwaerts, am Hals vom Kopf weg, am Schwanz und an den Gliedern laengs
    r = np.tile(np.array([0, 0.18, -1.0]), (len(ks), 1))
    weg = p - np.array([0, -0.33, 1.82])
    weg /= np.linalg.norm(weg, axis=1)[:, None]
    r = r + weg * (1.1 * m[ks] * st(1.46, 1.62, p[:, 2]))[:, None]
    achse = np.array([list((SCHWANZ[min(k + 1, len(SCHWANZ) - 1)][0] - SCHWANZ[min(k, len(SCHWANZ) - 2)][0]).normalized()) for k in range(len(SCHWANZ))])
    t = achse[np.minimum(bb['us'].astype(int), len(SCHWANZ) - 2)]
    r = np.where(bb['schwanz'][:, None] > 0, t, r)
    for s in (1, -1):
        g = G_STAND[1]
        fa = np.array(sp((g['hg'] - g['el']).normalized(), s)) * 0.7 + np.array([0, 0.25, -0.6])
        r = np.where(((bb['arm'] > 0.5) & (bb['ua'] > 0.9) & (bb['s'] == s))[:, None], fa, r)
    r = np.einsum('nij,nj->ni', zurueck[ks], r)                  # Strich aus dem Stand in die Bindehaltung
    r = np.where((ruecken[ks] > 0.5)[:, None], handachse[ks], r)
    fl = flecken_anteil(co0[ks], orte)
    c = fellfarbe(p, n_, bb, fl)
    mk = m[ks][:, None]
    hell = c * 1.30
    spitze = hell * (1 - mk) + (lin('maehne_hell') * 1.05) * mk
    # Moos waechst auf Buckel und Schultern
    moos = st(0.25, 0.75, rauschen(p[:, 0] * 9, p[:, 1] * 9, p[:, 2] * 9, 17)) * st(0.35, 0.75, n_[:, 2] + 0.35 * n_[:, 1]) * st(1.47, 1.56, p[:, 2])
    spitze = mische(spitze, lin('moos'), 0.90 * moos)
    c = mische(c, lin('moos') * 0.5, 0.65 * moos)
    zotteln(S, co0[ks], no0[ks], r, lang[ks], np.clip(lang[ks] * 0.19, 0.0055, 0.0165), c * 0.82, spitze, saat=3)
    E.log('    %d Zotteln am Koerper' % len(ks))
    return b


def fell_kopf(S, ob):
    """Schopf zwischen den Stangen, Backenbart, Kinnbart."""
    co, no = F.punkte(ob)
    x, f, z = kopfmass(co.T)
    a = np.abs(x)
    bart = st(0.095, 0.060, f) * st(0.050, 0.010, z) * st(0.030, 0.045, a)
    schopf = st(0.075, 0.045, f) * st(0.070, 0.090, z) * st(0.034, 0.020, a)
    kinn = st(-0.066, -0.076, z) * st(0.060, 0.100, f) * st(0.215, 0.200, f)
    nacken = st(0.030, -0.010, f)
    kurz_ = np.maximum(st(0.085, 0.060, f) * st(0.040, 0.060, z), st(0.108, 0.098, f) * st(0.078, 0.086, z))
    lang = 0.030 * kurz_ + 0.085 * bart + 0.080 * schopf + 0.075 * kinn + 0.060 * nacken
    i = np.nonzero(lang > 0.020)[0]
    ks = i[EN.keime(co[i], np.clip(lang[i] * 0.26, 0.0100, 0.0200), 33)]
    p, n_ = co[ks], no[ks]
    s = np.sign(p[:, 0])
    r = np.tile(np.array([0, 0.55, -0.80]), (len(ks), 1))
    r[:, 0] = 0.55 * s * bart[ks]
    r = np.where(schopf[ks][:, None] > 0.3, np.array([0, 1.0, 0.45]), r)
    r = np.where(kinn[ks][:, None] > 0.3, np.array([0, -0.10, -1.0]), r)
    c = np.tile(lin('maehne'), (len(ks), 1))
    c = mische(c, lin('fell'), 0.8 * kurz_[ks] * (1 - schopf[ks]))
    spitze = np.tile(lin('maehne_hell') * 1.05, (len(ks), 1))
    hell = np.clip(bart[ks] * st(-0.01, -0.05, z[ks]) + kinn[ks], 0, 1)
    c, spitze = mische(c, lin('hell') * 0.75, 0.85 * hell), mische(spitze, lin('fleck'), 0.90 * hell)
    spitze = mische(spitze, lin('fell') * 1.35, 0.8 * kurz_[ks] * (1 - schopf[ks]))
    k = kinn[ks] > 0.3
    for wo, frei in ((~k, False), (k, True)):       # der Kinnbart haengt frei
        zotteln(S, p[wo], n_[wo], r[wo], lang[ks][wo] * (1.35 if frei else 1.0), np.clip(lang[ks][wo] * 0.14, 0.0038, 0.0095), c[wo], spitze[wo],
                hub=0.05 if frei else 0.20, fall=0.12, saat=8, frei=frei)
    E.log('    %d Zotteln am Kopf' % len(ks))


def haut_faerben(ob, orte):
    co, no = F.punkte(ob)
    b = bereiche(co)
    cs, ns, _ = stand_lage(co, no, b)
    c = fellfarbe(cs, ns, b, flecken_anteil(co, orte)) * 0.80
    # Haende: dunkle Haut; Hufe und Afterklauen Horn
    hand = b['arm'] * st(1.80, 1.92, b['ua'])
    c = mische(c, lin('haut'), hand)
    c = mische(c, lin('haut_hell'), hand * 0.55 * st(0.2, 0.8, handrichtung(no, b)[0]))
    z = co[:, 2]
    huf = b['bein'] * st(0.074, 0.066, z + 0.10 * (b['ub'] < 3.0))
    c = mische(c, lin('horn'), huf)             # durchgehend dunkel, keine Zuwachsringe
    EN.attribute(ob, c)


def kopf_faerben(ob):
    co, no = F.punkte(ob)
    x, f, z = kopfmass(co.T)
    a = np.abs(x)
    q = (a, f, z)
    n = len(co)
    rau = rauschen(co[:, 0] * 40, co[:, 1] * 40, co[:, 2] * 40, 4)
    c = np.tile(lin('fell'), (n, 1))
    c = mische(c, lin('fell_tief'), np.clip(0.35 + 0.35 * rau, 0, 1))
    c = mische(c, lin('maehne'), st(0.075, 0.030, f) * 0.8)
    # Gesicht: nackte dunkle Haut um Augen und Nasenruecken
    gesicht = np.maximum(st(0.078, 0.098, f) * st(0.100, 0.078, z) * st(-0.050, -0.030, z), st(0.030, 0.022, np.sqrt((a - AUGE.x) ** 2 + (f - AUGE.y) ** 2 + (z - AUGE.z) ** 2)))
    c = mische(c, lin('haut'), gesicht)
    c = mische(c, lin('haut_hell'), 0.35 * gesicht * st(-0.2, 0.6, rau))
    # Maulrand und Kinn hell wie beim Hirsch
    maul = st(0.110, 0.150, f) * st(-0.012, -0.024, z) * st(0.262, 0.248, f)
    c = mische(c, lin('hell'), 0.95 * maul)
    c = mische(c, lin('hell'), 0.8 * st(-0.045, -0.065, z) * st(0.03, 0.09, f))
    c = mische(c, lin('nase'), st(0.232, 0.242, f + 0.25 * (z - 0.005)) * st(-0.026, -0.018, z))
    spalt = np.abs(z - lippe(f)) < 0.0030
    c = np.where((spalt & (f > 0.083))[:, None], lin('nase'), c)
    # Wangenwuelste in Stammesfarbe
    w = pfad(q, wulst_achse())
    m = st(0.0022, -0.0002, w) * st(0.0095, 0.0120, a) * (st(0.0, 0.3, z - lippe(f)) > 0)
    rille = 0.5 + 0.5 * np.cos((z + 0.35 * f) * 2 * math.pi / 0.0125)
    c = c * (1 - m)[:, None] + TUCH * (0.50 + 0.55 * rille)[:, None] * m[:, None]
    # Lidrand
    nn, u, v = auge_achsen()
    r = [q[i] - AUGE[i] for i in range(3)]
    lu, lv, ln = (sum(r[i] * k[i] for i in range(3)) for k in (u, v, nn))
    weit = np.sqrt((lu / AUGE_HALB[0]) ** 2 + (lv / AUGE_HALB[1]) ** 2)
    lid = (ln > 0) * st(1.45, 1.15, weit)
    c = mische(c, lin('pupille'), lid)
    EN.attribute(ob, c, m * (1 - lid))


# =============================================================================
# Teile: Augen, Lauscher, Geweih, Hauer, Naegel, Wickel, Guertel
# =============================================================================

def augen(S):
    n, u, v = auge_achsen()
    blick = (n + V(-0.14, 0.10, -0.02)).normalized()
    hoch = (v - blick * v.dot(blick)).normalized()
    quer = blick.cross(hoch)
    iris, rand, pup = lin('iris'), lin('iris_rand'), lin('pupille')
    for s in (1, -1):
        pk, rgb = [], []
        winkel = np.radians(np.concatenate([[0.01], np.linspace(4, 62, 20), [75, 95]]))
        seg = 36
        for w in winkel:
            for j in range(seg):
                t = 2 * math.pi * j / seg
                a, b = math.sin(w) * math.cos(t), math.sin(w) * math.sin(t)
                pk.append(sp(welt(*(AUGE + (blick * math.cos(w) + quer * a + hoch * b) * AUGE_R)), s))
                g = math.degrees(w)
                c = iris * (0.80 + 0.45 * (0.5 + 0.5 * math.sin(t * 13)) * st(10, 34, g))
                c = c + (rand - c) * float(st(34, 48, g))
                c = c + (pup - c) * float(st(52, 60, g))
                balken = max(abs(b) / 0.17, abs(a) / 0.46)              # waagerechte Pupille des Hirschs
                c = c + (pup - c) * float(st(1.12, 0.90, balken))
                rgb.append(c)
        fl = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(len(winkel) - 1) for j in range(seg)]
        w0 = [Vector(pk[i]) for i in fl[5 * seg]]
        if (w0[1] - w0[0]).cross(w0[2] - w0[0]).dot(w0[0] - sp(welt(*AUGE), s)) < 0:
            fl = [k[::-1] for k in fl]
        S.dazu(pk, fl, rgb)
        p = sp(welt(*(AUGE + (blick * 0.90 + hoch * 0.34 + quer * 0.24).normalized() * (AUGE_R + 0.0004))), s)
        kugel(S, p, 0.0033, lin('glanz'))


def kugel(S, p, r, farbe, maske=0.0, seg=10):
    r = r if isinstance(r, tuple) else (r, r, r)
    pk, fl = [], []
    for i in range(seg // 2 + 1):
        a = math.pi * i / (seg // 2)
        for j in range(seg):
            w = 2 * math.pi * j / seg
            pk.append(p + V(r[0] * math.sin(a) * math.cos(w), r[1] * math.sin(a) * math.sin(w), r[2] * math.cos(a)))
    for i in range(seg // 2):
        for j in range(seg):
            k = (j + 1) % seg
            fl.append((i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k, i * seg + k))
    S.dazu(pk, fl, [farbe] * len(pk), maske=[maske] * len(pk))


def lauscher(S):
    """Hirschohren: grosse Blattform, seitlich abstehend, Muschel nach vorn."""
    for s in (1, -1):
        fuss = welt(0.060, -0.004, 0.066)
        a = V(0.90, 0.14, 0.32).normalized()
        n = V(0.15, -1.0, 0.10)
        n = (n - a * n.dot(a)).normalized()
        w = a.cross(n)
        lang, nl, nq = 0.205, 16, 12
        for seite in (1, -1):
            pk, rgb = [], []
            for i in range(nl + 1):
                t = i / nl
                halb = float(np.interp(t, (0, 0.12, 0.35, 0.60, 0.82, 0.95, 1.0), (0.022, 0.034, 0.050, 0.047, 0.030, 0.012, 0.001)))
                mulde = halb * float(np.interp(t, (0, 0.3, 1.0), (1.05, 0.75, 0.25)))
                for j in range(nq + 1):
                    k = -1 + 2 * j / nq
                    p = fuss + a * (lang * t) + w * (halb * k) - n * (mulde * (1 - k * k)) + Z * (0.012 * t * t) + n * 0.004 * (0.5 - 0.5 * seite) * -1
                    pk.append(sp(p, s))
                    if seite > 0:
                        c = lin('ohr') + (lin('fleck') - lin('ohr')) * float(st(0.45, 0.80, abs(k)))
                        c = c * (0.62 + 0.38 * abs(k)) + 0
                        c = c + (lin('maehne') - c) * float(max(st(0.90, 0.99, abs(k)), st(0.86, 0.95, t)))
                    else:
                        c = lin('fell') + (lin('maehne') - lin('fell')) * float(max(st(0.75, 1.0, abs(k)), st(0.70, 0.95, t)))
                    rgb.append(c)
            m = nq + 1
            fl = [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(nl) for j in range(nq)]
            v0, v1, v2 = (Vector(pk[k]) for k in fl[len(fl) // 2][:3])
            if (v1 - v0).cross(v2 - v0).dot(sp(n, s)) * seite < 0:
                fl = [k[::-1] for k in fl]
            S.dazu(pk, fl, rgb)


# Stange: (x, f, z) im Kopfmass mit Dicke; Enden: (Ansatz auf der Stange, Zielrichtung, Laenge, Dicke). Oben eine Schaufel wie
# beim Damhirsch, deren fuenf Enden sich wie eine offene Affenhand spreizen
STANGE = [((0.041, 0.004, 0.102), 0.0245), ((0.082, -0.040, 0.142), 0.0225), ((0.165, -0.085, 0.186), 0.0205), ((0.255, -0.092, 0.250), 0.0190),
          ((0.312, -0.062, 0.335), 0.0170)]
ENDEN = [(0.45, (0.12, 0.90, 0.30), 0.165, 0.0135), (1.55, (0.18, 0.80, 0.66), 0.120, 0.0115)]
SCHAUFEL_D, SCHAUFEL_W = V(-0.02, 0.30, 1.0).normalized(), V(0.86, -0.50, 0.16)
FINGER_ENDEN = [(-62.0, 0.115, 0.0105, 0.020, -0.034), (-24.0, 0.150, 0.0110, 0.110, -0.034), (2.0, 0.165, 0.0110, 0.128, -0.006), (26.0, 0.145, 0.0105, 0.118, 0.022),
                (52.0, 0.115, 0.0100, 0.088, 0.044)]        # (Winkel, Laenge, Dicke, Ansatz laengs, quer)
GEBROCHEN = (-1, 3)         # rechts ist ein Finger der Schaufel abgebrochen


def stange_punkt(u):
    i = min(int(u), len(STANGE) - 2)
    a, b = V(*STANGE[i][0]), V(*STANGE[i + 1][0])
    return a.lerp(b, u - i)


def geweih(S):
    tief, mitte, spitze, moos = lin('geweih_tief'), lin('geweih'), lin('geweih_spitze'), lin('moos')

    def farbe(ab, bis):
        def fn(u, h, q):
            t = ab + (bis - ab) * u
            c = tief + (mitte - tief) * min(1.0, t * 1.9)
            c = c + (spitze - c) * float(st(0.66, 0.98, t))
            riefe = 0.80 + 0.20 * math.sin(9 * math.atan2(h, q) + 5 * u)
            c = c * (riefe if t < 0.75 else 1.0) * (0.86 + 0.20 * h)
            g = float(st(0.42, 0.10, t)) * max(0.0, h) * 0.75
            return c + (moos * (0.7 + 0.5 * riefe) - c) * g
        return fn
    for s in (1, -1):
        d = SCHAUFEL_D
        w = (SCHAUFEL_W - d * SCHAUFEL_W.dot(d)).normalized()
        a = stange_punkt(len(STANGE) - 1)
        rohr(S, [sp(welt(*p), s) for p, _ in STANGE] + [sp(welt(*(a + d * l + w * q)), s) for l, q in ((0.045, 0.003), (0.090, 0.006), (0.130, 0.006), (0.152, 0.004))],
             [(k * KOPF_MASS,) * 2 for _, k in STANGE] + [(b * KOPF_MASS, h * KOPF_MASS) for b, h in ((0.0330, 0.0145), (0.0530, 0.0115), (0.0520, 0.0095), (0.0240, 0.0050))],
             sp(welt(*w.cross(d)) - welt(0, 0, 0), s), farbe(0.0, 0.74), None, 22, 6)
        kr = [sp(welt(0.041 + 0.004 * k, 0.004 - 0.002 * k, 0.098 + 0.007 * k), s) for k in range(3)]       # Rose
        rohr(S, kr, [(0.026, 0.026), (0.034, 0.034), (0.024, 0.024)], Y, lambda u, h, q: tief * (0.75 + 0.35 * math.sin(11 * math.atan2(h, q))), None, 22, 3)
        def ende(a, r, lang, dick, stumpf, biege, ab=0.30):
            l = lang * (0.30 if stumpf else 1.0)
            pts = [a - r * 0.010, a + r * l * 0.35 + biege * 0.10 * l, a + r * l * 0.72 + biege * 0.05 * l, a + r * l - biege * 0.16 * l * (not stumpf)]
            rad = [dick * 1.15, dick * 0.95, dick * 0.68, 0.0016] if not stumpf else [dick, dick * 0.95, dick * 0.92, dick * 0.80]
            rohr(S, [sp(welt(*p), s) for p in pts], [(k * KOPF_MASS,) * 2 for k in rad], Z + Y * 0.3, farbe(ab, 1.0 if not stumpf else 0.55), None, 10, 5)
        for u, r, lang, dick in ENDEN:
            ende(stange_punkt(u), V(*r).normalized(), lang, dick, False, -Z)
        for i, (grad, lang, dick, laengs, quer) in enumerate(FINGER_ENDEN):
            g = math.radians(grad)
            r = (d * math.cos(g) + w * math.sin(g) + V(0, 0.10, 0)).normalized()
            seit = (w * math.cos(g) - d * math.sin(g)) * (1.0 if grad >= 0 else -1.0)
            ende(a + d * laengs + w * quer, r, lang, dick, (s, i) == GEBROCHEN, seit, 0.45)


def band(S, pts, breite, normal, maske=1.0, ton=1.0, falten=0.0, n=8):
    """Flacher Stoffstreifen laengs pts, beidseitig; ausgefranstes Ende."""
    c, lage = kurve(pts, n)
    m = 6
    for seite in (1, -1):
        pk, rgb = [], []
        for i, p in enumerate(c):
            t = (c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)]).normalized()
            u = i / (len(c) - 1)
            nn = (normal - t * normal.dot(t)).normalized()
            q = t.cross(nn)
            for j in range(m + 1):
                k = -1 + 2 * j / m
                zack = (0.55 * breite * abs(k) - 0.10 * breite) * u ** 6     # Schwalbenschwanz
                pk.append(p + q * (breite * 0.5 * k * (1 - 0.15 * u)) + nn * (0.0015 * seite + falten * math.sin(2.4 * k + 5 * u)) + t * zack)
                saum = 0.72 if j in (0, m) else 1.0
                rgb.append(TUCH * ton * saum * (0.90 + 0.12 * math.sin(3 * k + 7 * u)))
        w = m + 1
        fl = [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(len(c) - 1) for j in range(m)]
        S.dazu(pk, fl if seite > 0 else [k[::-1] for k in fl], rgb, maske=[maske] * len(pk))


def geweih_schmuck(S):
    """Baender in Stammesfarbe an den Stangen, dazu ein paar Blaetter."""
    for s in (1, -1):
        for ab, bis, lang, breit in ((1.75, 2.70, 0.250, 0.056), (3.00, 3.88, 0.220, 0.050)):
            # breiter Wickel: Windungen wie an den Unterarmen, dick genug fuer die Spielgroesse
            seg, reihen, pk, rgb = 18, 20, [], []
            for i in range(reihen + 1):
                u = ab + (bis - ab) * i / reihen
                m = sp(welt(*stange_punkt(u)), s)
                t = (sp(welt(*stange_punkt(min(u + 0.15, 3.99))), s) - sp(welt(*stange_punkt(u - 0.15)), s)).normalized()
                q = t.cross(Y).normalized()
                n = q.cross(t)
                r = float(np.interp(u, range(len(STANGE)), [k[1] for k in STANGE])) * KOPF_MASS
                for j in range(seg):
                    w = 2 * math.pi * j / seg
                    v = ((i / reihen) * 4.0 + j / seg) % 1.0
                    pk.append(m + (q * math.cos(w) + n * math.sin(w)) * (r + (0.0 if i in (0, reihen) else 0.008 + 0.006 * v)))
                    rgb.append(TUCH * (0.62 + 0.46 * v ** 0.6))
            fl = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(reihen) for j in range(seg)]
            v0, v1, v2 = (pk[k] for k in fl[seg][:3])
            if (v1 - v0).cross(v2 - v0).dot(v0 - sp(welt(*stange_punkt(ab)), s)) < 0:
                fl = [k[::-1] for k in fl]
            S.dazu(pk, fl, rgb, maske=[1.0] * len(pk))
            a = sp(welt(*stange_punkt((ab + bis) / 2)), s)
            for v in (0.0, 1.0):
                p = a + V(0.004 * s, 0.006 - 0.012 * v, -r * 0.8)
                band(S, [p, p + V(0.012 * s * (1 - 2 * v), 0.010, -lang * 0.35), p + V(-0.004 * s, 0.028 + 0.01 * v, -lang * 0.72), p + V(0.012 * s, 0.030, -lang * (1.0 - 0.18 * v))],
                     breit * (1 - 0.2 * v), V(0.35 * s, -1, 0), ton=1.08 - 0.12 * v, falten=0.003)
        for u, r in ((1.15, V(0.35, -0.35, 0.85)), (1.30, V(-0.55, -0.45, 0.70)), (3.05, V(0.55, -0.40, -0.55)), (3.15, V(0.80, -0.40, 0.10))):
            blatt(S, sp(welt(*stange_punkt(u)), s), sp(r.normalized(), s), 0.066)


def blatt(S, a, r, lang):
    n = V(0, -1, 0.35)
    n = (n - r * n.dot(r)).normalized()
    q = r.cross(n).normalized()
    pk, rgb = [], []
    for i in range(7):
        t = i / 6
        w = lang * 0.30 * math.sin(math.pi * min(1.0, t * 0.92 + 0.06))
        for k in (-1, 0, 1):
            pk.append(a + r * lang * t + q * w * k + n * (0.10 * lang * (abs(k) - 1.6 * t * t)))
            rgb.append(lin('blatt') * (0.70 if k == 0 else 1.0) * (0.75 + 0.35 * t))
    fl = [(i * 3 + j, i * 3 + j + 1, (i + 1) * 3 + j + 1, (i + 1) * 3 + j) for i in range(6) for j in range(2)]
    S.dazu(pk, fl, rgb)
    S.dazu([p - n * 0.0008 for p in pk], [f[::-1] for f in fl], [c * 0.7 for c in rgb])


def hauer(S):
    """Eckzaehne wie bei Moschustier und Pavian: aus der Oberlippe nach unten."""
    zahn, hals = lin('zahn'), lin('horn_hell')

    def farbe(u, h, q):
        return (hals + (zahn - hals) * min(1.0, u * 2.2)) * (0.86 + 0.16 * h)
    for s in (1, -1):
        rohr(S, [sp(welt(*p), s) for p in ((0.0385, 0.196, -0.030), (0.0435, 0.200, -0.052), (0.0445, 0.194, -0.078), (0.0420, 0.180, -0.104))],
             [(0.0085, 0.0095), (0.0075, 0.0088), (0.0052, 0.0062), (0.0006, 0.0006)], -Y, farbe, None, 10, 4)


def naegel(S):
    """Flache dunkle Naegel auf den Fingerspitzen; die Knoechel bleiben glatt."""
    d = lin('horn')
    for s in (1, -1):
        for pk in finger_punkte(s):
            (a, _), (p, r) = pk[-2:]
            t = (p - a).normalized()
            n = -hand_achsen(s)[1]
            if len(pk) > 3:                     # gekruemmter Finger: Aussenseite des Bogens
                v = (a - pk[-3][0]).normalized()
                n = v - t * v.dot(t)
            n = (n - t * n.dot(t)).normalized()
            pts = [p + n * r * 0.62 - t * r * 0.70, p + n * r * 0.82 + t * r * 0.05, p + n * r * 0.52 + t * r * 0.90]
            rohr(S, [sp(k, s) for k in pts], [(r * 0.50, r * 0.20), (r * 0.62, r * 0.26), (r * 0.44, r * 0.14)], sp(n, s), lambda u, h, q: d * (1.1 + 0.6 * max(0.0, h)), None, 10, 3)


def wickel(S):
    """Stoffwickel um die Unterarme, Stammesfarbe."""
    for s in (1, -1):
        g = G[s]
        el, hg = g['el'], g['hg']
        t = (hg - el).normalized()
        a = t.cross(Y).normalized()
        b = a.cross(t)
        seg, reihen, pk, rgb = 28, 34, [], []
        for i in range(reihen + 1):
            u = 0.44 + 0.50 * i / reihen
            for j in range(seg):
                w = 2 * math.pi * j / seg
                lage = (i / reihen) * 5.0 + j / seg + 0.15 * math.sin(2 * w)
                v = lage % 1.0
                r = float(tab(ARM, 1 + u, 1)) + 0.0050 + 0.0065 * v
                rand = i in (0, reihen)
                r = r - 0.003 * rand
                pk.append(sp(el + t * ((hg - el).length * u) + (a * math.cos(w) + b * math.sin(w)) * r, s))
                rgb.append(TUCH * (0.48 + 0.56 * v ** 0.6))
        fl = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j) for i in range(reihen) for j in range(seg)]
        v0, v1, v2 = (Vector(pk[k]) for k in fl[0][:3])
        if (v1 - v0).cross(v2 - v0).dot(v0 - sp(el + t * 0.15, s)) < 0:
            fl = [k[::-1] for k in fl]
        S.dazu(pk, fl, rgb, maske=[1.0] * len(pk))
        # loses Ende
        p = sp(el.lerp(hg, 0.62) + V(0.030, 0.062, 0), s)
        band(S, [p, p + V(0.010 * s, 0.030, -0.050), p + V(0.004 * s, 0.036, -0.110), p + V(0.016 * s, 0.050, -0.165)], 0.034, V(0.9 * s, 0.4, 0), ton=0.92, falten=0.003)


def aussen(p, r, start, bis=0.45, schritte=90):
    """Vom Punkt p in Richtung r nach aussen: wo endet der Koerper?"""
    t = np.linspace(start, bis, schritte)
    q = tuple(np.array([p[i] + r[i] * k for k in t]) for i in range(3))
    d = koerper_feld(q, False)
    i = np.nonzero(d < 0)[0]
    return float(t[i[-1]]) if len(i) else start


def guertel(S):
    """Drei verdrehte Wurzelstraenge um die Taille, vorn eine Holzscheibe."""
    n = 40
    rand = []
    for k in range(n):
        w = 2 * math.pi * k / n
        z = 1.095 + 0.016 * math.sin(w)
        r = V(math.cos(w), math.sin(w), 0)
        c = V(0, 0.066, z)
        rand.append((c, r, min(aussen(c, r, 0.05, 0.26), 0.215)))
    rr = np.array([a[2] for a in rand])
    for _ in range(3):
        rr = np.maximum(rr, (np.roll(rr, 1) + rr + np.roll(rr, -1)) / 3)
    wurzel = lin('wurzel')
    for str_ in range(3):
        pts = []
        for k in range(n + 1):
            c, r, _ = rand[k % n]
            a = 2 * math.pi * (str_ / 3 + 9 * k / n)
            pts.append(c + r * (rr[k % n] + 0.013 + 0.011 * math.cos(a)) + Z * 0.013 * math.sin(a))
        ton = 0.80 + 0.22 * str_
        rohr(S, pts, [(0.0115, 0.0115)] * len(pts), Z, lambda u, h, q, ton=ton: wurzel * ton * (0.80 + 0.30 * h), None, 8, 3)
    # Scheibe: Baumscheibe mit Ringen
    y = 0.066 - rr[3 * n // 4] - 0.030
    o = V(0, y, 1.080)
    pk, rgb = [o + V(0, -0.010, 0)], [lin('geweih') * 0.75]
    kreise = ((0.012, -0.010), (0.022, -0.010), (0.032, -0.010), (0.042, -0.009), (0.050, -0.006), (0.054, 0.004), (0.050, 0.014))
    for i, (r, yy) in enumerate(kreise):
        for j in range(28):
            w = 2 * math.pi * j / 28
            pk.append(o + V(r * math.cos(w), yy, r * math.sin(w)))
            rgb.append((lin('geweih') * (0.98 if i % 2 else 0.62)) if i < 4 else lin('geweih_tief') * (0.7 + 0.2 * math.sin(5 * w)))
    fl = [(0, 1 + (j + 1) % 28, 1 + j) for j in range(28)]
    for i in range(len(kreise) - 1):
        for j in range(28):
            k = (j + 1) % 28
            fl.append((1 + i * 28 + j, 1 + i * 28 + k, 1 + (i + 1) * 28 + k, 1 + (i + 1) * 28 + j))
    v0, v1, v2 = pk[fl[0][0]], pk[fl[0][1]], pk[fl[0][2]]
    if (v1 - v0).cross(v2 - v0).y > 0:
        fl = [k[::-1] for k in fl]
    S.dazu(pk, fl, rgb)


# =============================================================================
# Zusammenbau und Bilder
# =============================================================================

def arm_punkte(s):
    g = G[s]
    d, f = (g['el'] - g['sch']).normalized(), (g['hg'] - g['el']).normalized()
    return tuple(sp(v, s) for v in (g['sch'], g['el'], g['hg'], d, f))


def knoechel_mitte(s, k):
    """Mitte der vier Fingergelenke k (1 = Grundgelenk, 2 = Mittelgelenk ...), linke Form."""
    return sum((pk[k][0] for pk in finger_punkte(s)[:4]), V(0, 0, 0)) / 4


def skelett_bauen():
    k = [('hips', None, V(0, 0.060, 1.010), V(0, 0.045, 1.140)), ('spine', 'hips', V(0, 0.045, 1.140), V(0, 0.000, 1.330)),
         ('chest', 'spine', V(0, 0.000, 1.330), V(0, -0.030, 1.560)), ('neck', 'chest', V(0, -0.040, 1.610), KOPF_ORT.copy()),
         ('head', 'neck', KOPF_ORT.copy(), KOPF_ORT + V(0, 0, 0.14)),
         # Schurzlappen traegt er keine, aber bewegung.Figur stellt diese beiden Knochen bei jeder Einheit
         ('flap_front', 'hips', V(0, -0.110, 1.080), V(0, -0.150, 0.700)), ('flap_back', 'hips', V(0, 0.230, 1.080), V(0, 0.250, 0.720))]
    vor = 'hips'
    for i in range(4):
        k.append(('tail%d' % (i + 1), vor, SCHWANZ[2 * i][0].copy(), SCHWANZ[2 * i + 2][0].copy()))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        g = G[s]
        L = huf_lage(s)
        f = g['hand']
        g1, g2, g3 = (knoechel_mitte(s, n) for n in (1, 2, 3))
        dm = finger_punkte(s)[4]
        ohr = welt(0.060, -0.004, 0.066)
        for name, eltern, a, b in (
                ('shoulder', 'chest', V(0.060, -0.020, 1.560), g['sch']), ('upper_arm', 'shoulder', g['sch'], g['el']), ('forearm', 'upper_arm', g['el'], g['hg']),
                ('hand', 'forearm', g['hg'], g['hg'] + f * 0.10), ('fing1', 'hand', g1, g2), ('fing2', 'fing1', g2, g3), ('daumen', 'hand', dm[0][0], dm[2][0]),
                ('thigh', 'hips', g['hu'], g['kn']), ('shin', 'thigh', g['kn'], g['ho']), ('foot', 'shin', g['ho'], g['fe']), ('toe', 'foot', g['fe'], L(0, -0.140, 0.010)),
                ('ohr', 'head', ohr, ohr + V(0.18, 0.02, 0.07))):
            k.append((name + e, eltern + ('' if eltern in ('chest', 'hips', 'head') else e), sp(a, s), sp(b, s)))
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
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


class Gewichte:
    """Bone Heat auf einem groben Netz fuer Rumpf, Arme und Beine; Schwanz, Hals, Hand, Finger und Huf rechnet eine Rampe laengs der Achse."""

    def __init__(self, skelett):
        def feld(p):
            return np.minimum(koerper_feld(p, False), ei(p, tuple(welt(0, 0.05, 0.03)), (0.080, 0.110, 0.080)))
        ob = netz('Grob', feld, (-1.15, -0.60, -0.02), (1.15, 0.68, 1.98), 0.0100)
        fest = [b.name for b in skelett.data.bones if b.name.split('.')[0] in ('flap_front', 'flap_back', 'tail1', 'tail2', 'tail3', 'tail4', 'fing1', 'fing2', 'daumen', 'ohr')]
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        skelett.select_set(True)
        bpy.context.view_layer.objects.active = skelett
        for n in fest:
            skelett.data.bones[n].use_deform = False
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
        for n in fest:
            skelett.data.bones[n].use_deform = True
        namen = [g.name for g in ob.vertex_groups]
        self.w = [{namen[g.group]: g.weight for g in v.groups if g.weight > 0.004} for v in ob.data.vertices]
        leer = [i for i, w in enumerate(self.w) if not w]
        if len(leer) > 0.02 * len(self.w):
            raise RuntimeError('Bone Heat hat %d von %d Punkten ohne Gewicht gelassen' % (len(leer), len(self.w)))
        self.kd = KDTree(len(self.w) - len(leer))
        for v in ob.data.vertices:
            if self.w[v.index]:
                self.kd.insert(v.co, v.index)
        self.kd.balance()
        bpy.data.objects.remove(ob)
        self.finger = {s: finger_punkte(s) for s in (1, -1)}
        self.schwanz = [np.array(a) for a, _ in SCHWANZ]

    @staticmethod
    def _rampe(w, anteile, t):
        """t: so viel uebernehmen die anteile, der Rest bleibt."""
        summe = sum(w.values()) or 1.0
        neu = {n: x / summe * (1 - t) for n, x in w.items()}
        for n, x in anteile.items():
            neu[n] = neu.get(n, 0.0) + x * t
        return neu

    def __call__(self, p):
        w = {}
        for co, i, dist in self.kd.find_n(p, 5):
            f = 1.0 / (dist + 2e-3) ** 2
            for n, x in self.w[i].items():
                w[n] = w.get(n, 0.0) + x * f
        # Hals: zum Kopf hin ganz Kopf
        if abs(p.x) < 0.16 and p.z > 1.58 and p.y < -0.12:
            a, b = HALS[1][0], HALS[2][0]
            t = (p - a).dot(b - a) / (b - a).length_squared
            w = self._rampe(w, {'head': 1.0}, float(st(0.0, 0.85, t)))
        # Schwanz
        if p.y > 0.15 and 0.85 < p.z < 1.40 and abs(p.x) < 0.25:
            d, u = achslage(np.array([list(p)]), self.schwanz)
            if d[0] < 0.085:
                u = float(u[0])
                g = [float(st(0.2, 1.2, u)), float(st(1.5, 2.5, u)), float(st(3.5, 4.5, u)), float(st(5.5, 6.5, u))]
                w = self._rampe(w, {'tail1': g[0] - g[1], 'tail2': g[1] - g[2], 'tail3': g[2] - g[3], 'tail4': g[3]}, g[0])
        s, e = (1, '.L') if p.x > 0 else (-1, '.R')
        q = sp(p, s)
        # Hand und Finger
        hg, f = G[s]['hg'], G[s]['hand']
        t = float(st(-0.015, 0.025, (q - hg).dot(f)))
        if t > 0 and q.x > 0.70:
            w = self._rampe(w, {'hand' + e: 1.0}, t)
            best, wer, lage = 9.0, 0, 0.0
            for i, pk in enumerate(self.finger[s]):
                for k, ((a, _), (b, _)) in enumerate(zip(pk, pk[1:])):
                    u = min(1.0, max(0.0, (q - a).dot(b - a) / (b - a).length_squared))
                    d = (q - a.lerp(b, u)).length
                    if d < best:
                        best, wer, lage = d, i, k + u
            if wer == 4:
                w = self._rampe(w, {'daumen' + e: 1.0}, float(st(0.10, 0.70, lage)))
            else:
                a, b = float(st(0.80, 1.20, lage)), float(st(1.80, 2.20, lage))
                w = self._rampe(w, {'fing1' + e: 1 - b, 'fing2' + e: b}, a)
        # Huf
        if p.z < 0.20:
            w = self._rampe(w, {'foot' + e: 1.0}, 1.0)
            w = self._rampe(w, {'toe' + e: 1.0}, float(st(0.140, 0.092, p.z)) if q.y < 0.03 or p.z < 0.07 else 0.0)
        summe = sum(w.values())
        w = {n: x / summe for n, x in w.items() if x / summe > 0.012}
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


class Figur(B.Figur):
    """Wie die Grundfigur, im Liegen zaehlt aber auch der Kopf zum tiefsten Punkt (sonst stecken Geweih und Schnauze im Boden)."""

    def tief(self):
        t = super().tief()
        if getattr(self, 'mit_kopf', False):
            t = min(t, float(self._netz(self.objekte['Kopf'])[:, 2].min()))
        return t

    def setzen(self, p):
        self.mit_kopf = p.liegt
        super().setzen(p)


def massstab():
    """Die Figur steht um SPIELMASS kleiner in der Zelle als die anderen Fusseinheiten, sonst passt das Geweih nicht hinein."""
    E.PX_JE_M = 46.0 / SPIELMASS
    B.ZELL_RADIUS = (32 - 2) / E.PX_JE_M
    B.RAND_UNTEN = (E.RAND_UNTEN - 1) / E.PX_JE_M


def _figur(skelett, teile):
    massstab()
    skelett.hide_render = True
    g = G[1]
    return Figur(skelett, teile['Koerper'], arm_punkte, g['hu'], g['kn'], g['ho'], teile)


def figur_bauen():
    grob = 1.8 if 'grob' in E.ARGS else 1.0
    skelett = skelett_bauen()
    haut = Gewichte(skelett)
    koerper = netz('Koerper', koerper_feld, (-1.15, -0.60, -0.02), (1.15, 0.68, 1.86), 0.0042 * grob)
    kopf = netz('Kopf', kopf_feld, (-0.13, -0.65, 1.55), (0.13, -0.17, 1.95), 0.0019 * grob)
    co, no = F.punkte(koerper)
    orte = flecken_orte(co, no, bereiche(co))
    haut_faerben(koerper, orte)
    kopf_faerben(kopf)
    haut.binden(koerper, skelett)
    E.starr(kopf, skelett, 'head')
    fell, teile = Sammler(), Sammler()
    fell_koerper(fell, koerper, orte)
    fell.jetzt = 'head'
    fell_kopf(fell, kopf)

    def seite(name):
        return lambda p: name + ('.L' if p.x > 0 else '.R')

    for knochen, fn in (('head', augen), (seite('ohr'), lauscher), ('head', geweih), ('head', geweih_schmuck), ('head', hauer), (None, naegel), (seite('forearm'), wickel)):
        teile.jetzt = knochen
        fn(teile)
    teile.jetzt = 'hips'
    guertel(teile)
    obs = [koerper, kopf, fell.fertig('Fell', skelett, haut), teile.fertig('Teile', skelett, haut)]
    for ob in obs:
        ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
        ob.data.materials.append(F.punktfarben_material('koerper', 0.60))
    return _figur(skelett, {o.name: o for o in obs})


def rig_pfad():
    return E.os.path.join(E.BASIS, 'werkbank', 'hirschkrieger_rig.blend')


def laden():
    if not E.os.path.exists(rig_pfad()):
        raise RuntimeError('Erst bauen: hirschkrieger bau')
    bpy.ops.wm.open_mainfile(filepath=rig_pfad())
    return _figur(bpy.data.objects['Skelett'], {n: bpy.data.objects[n] for n in ('Koerper', 'Kopf', 'Fell', 'Teile')})


def posen(figur, kam, namen):
    """bilder/posen/hirschkrieger_<clip>.png: je Bild eine Spalte, Zeilen schraeg vorn, Seite, schraeg hinten."""
    E.os.makedirs(E.os.path.join(E.BILDER, 'posen'), exist_ok=True)
    ton = E.STAMM_FARBEN['blau']
    for name in namen:
        c = [k for k in B.CLIPS['hirschkrieger'] if k['name'] == name][0]
        spalten, notiz = [], []
        for i in range(c['n']):
            figur.setzen(B.bild(figur, c, 'hirschkrieger', i))
            notiz.append('%d/%d' % (round(figur.schub.x * 100), round(figur.schub.y * 100)))
            zeilen = []
            for drehung in ((0, 60) if c['art'] else (-35, -90, 145)):
                E.kamera_stellen(kam, drehung, 32 if c['art'] else 10, V(0, 0, 0.3 if c['art'] else 1.18), 2.75, (260, 330) if not c['art'] else (400, 300))
                a, m, g = EN.aufnehmen(E.TMP, 2)
                a = E.toenen(a, m, ton)
                zeilen.append(a[:, :, :3] * a[:, :, 3:] + np.array(E.GRUND, dtype=np.float32) * (1 - a[:, :, 3:]))
            spalten.append(np.concatenate(zeilen, axis=0))
        E.speichern(E.os.path.join(E.BILDER, 'posen', 'hirschkrieger_%s.png' % name), np.concatenate(spalten, axis=1))
        E.log('  Posen %s, eingepasst (cm quer/laengs) %s' % (name, ' '.join(notiz)))


def lauf(modus, args):
    """Einstieg aus einheit_bauen.main()."""
    if modus == 'bau':
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        figur_bauen()
        bpy.ops.wm.save_as_mainfile(filepath=rig_pfad())
        return
    figur = laden()
    kam = E.szene_vorbereiten()
    E.aufnehmen_comic = EN.aufnehmen            # Farbe und Stammesfarbe je Punkt
    if modus == 'entwurf':
        figur.setzen(B.P(B.stand('hirschkrieger')))
        entwurf(kam)
    elif modus == 'posen':
        posen(figur, kam, args[2].split(','))
    elif modus == 'sheets':
        E.sheets_rendern('hirschkrieger', figur, kam, args[2].split(',') if len(args) > 2 else None)
    else:
        raise RuntimeError('Modus unbekannt: ' + modus)


def entwurf(kam):
    """bilder/hirschkrieger_entwurf.png (vier Ansichten), _kopf.png, _haende.png und _spielgroesse_x5.png."""
    ton = E.STAMM_FARBEN['blau']

    def bild(drehung, hoehe, ziel, mass, px, breite=6):
        E.kamera_stellen(kam, drehung, hoehe, ziel, mass, px)
        a, m, g = EN.aufnehmen(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, ton), breite, glut=g)
        h, w = gross.shape[0] // 2, gross.shape[1] // 2
        return gross.reshape(h, 2, w, 2, 3).mean(axis=(1, 3))

    def pfad_(endung):
        return E.os.path.join(E.BILDER, 'hirschkrieger_%s.png' % endung)
    E.speichern(pfad_('entwurf'), np.concatenate([bild(d, 8, V(0, 0.03, 1.18), 2.70, (1500, 2000)) for d in (-35, 145, -90, 0)], axis=1))
    k = welt(0, 0.08, 0.10)
    E.speichern(pfad_('kopf'), np.concatenate([bild(d, 4, k, 0.86, (1300, 1300)) for d in (0, -40, -90)], axis=1))
    E.speichern(pfad_('glieder'), np.concatenate([bild(-60, 10, V(-0.42, -0.40, 1.03), 0.62, (1100, 1100)), bild(40, 8, V(0.47, -0.14, 0.76), 0.62, (1100, 1100)),
                                                  bild(-50, 14, V(-0.02, 0.0, 0.26), 0.85, (1100, 1100))], axis=1))
    zellen = []
    for drehung in E.ANSICHTEN:
        zelle, maske, rand = E.zelle_rendern(kam, drehung, E.KAMERA_HOEHE)
        zellen.append((zelle, maske))
        E.log('  Spielgroesse %4d: Figur %d px hoch, Rand oben %d, unten %d, links %d, rechts %d px' % (drehung, E.ZELLE_H - rand[0] - rand[1], *rand))
    bild_ = np.concatenate([np.concatenate([E.auf_grund(z, m, E.STAMM_FARBEN[t]) for z, m in zellen], axis=1) for t in ('blau', 'rot')], axis=0)
    E.speichern(pfad_('spielgroesse_x5'), bild_.repeat(5, axis=0).repeat(5, axis=1))
    for i, (z, m) in enumerate(zellen):             # Zellen einzeln fuer den Groessenvergleich
        if i in (0, 4, 6):
            E.png_schreiben(E.os.path.join(E.BILDER, '_tmp_hirschkrieger_zelle%d.png' % i), (np.concatenate([np.clip(E.toenen(z / 255.0, m / 255.0, ton)[:, :, :3], 0, 1), z[:, :, 3:] / 255.0], axis=2) * 255).astype(np.uint8))
