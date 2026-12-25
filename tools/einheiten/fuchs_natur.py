# -*- coding: utf-8 -*-
"""Fuchsmagierin, natuerliche Fassung (Einheit fuchsmagierin_natur): Extravariante neben fuchs.py, seit
2026-12-23. Vorgabe des Auftraggebers: realistischer wie die wilde Werwoelfin, aber "nicht ganz so wild".

Statur, Arme und Haende kommen aus wolf.py, Beine und Pfoten aus bein_natur.py, Robe, Lage der Rute und Rutengewichte aus
fuchs.py. Neu sind Kopf mit beweglichem Unterkiefer (Knochen jaw), Hals, Rute aus einem Guss und die
Fellzeichnung je Punkt. Das Werkzeug dafuer (Abstandsfunktionen, Surface Nets, Straehnen, Farbe und
Haarlaenge je Punkt) steht in wolf_wild.py.

Orte im Kopf stehen im Kopfmass K: x zur Seite, f nach vorn (Nase), z hoch, Ursprung am
Hinterhauptgelenk; welt() rechnet sie um. Gebaut ist der Kopf mit offenem Maul; maul(0) in
fuchs_natur_clips.py schliesst es, der Unterkiefer passt dann genau an die Lefze (gleiche Hoehen in
SCHNAUZE und KIEFER).
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

import bein_natur as BN
import frau
import fuchs as F
import rute_menue
import wolf as W
import wolf_wild as WW
from wolf_wild import (_hell, ei, faerben, faerben_nach_material, feld_netz, kegel, lin, mische, netz_objekt, punkte,
                       rauschen, schlauch, st, straehnen, tab, weich_max, weich_min)

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# =============================================================================
# Farben (sRGB), alle mit fn_
# =============================================================================

FARBEN = {
    'fn_rot': '#B9572A',        # Grundton
    'fn_tief': '#7E3A20',       # Ruecken, Scheitel, dunkle Grannen
    'fn_gold': '#D98A4C',       # Flanken, Wangen, Uebergang zum Hellen
    'fn_creme': '#F1E7D8',      # Kehle, Lefzen, Backen unten, Rutenspitze
    'fn_dunkel': '#33272A',     # Unterarme, Struempfe, Ohrruecken
    'fn_strumpf': '#5E4A44',    # hellere Haare in den Struempfen, Zehenruecken
    'fn_schwarz': '#1B1517',    # Lidrand, Lefzenlinie
    'fn_nase': '#1F191B',
    'fn_kralle': '#6E5F56',
    'fn_iris': '#F0AE22',
    'fn_iris_rand': '#A9640F',
    'fn_auge': '#140D0A',
    'fn_glanz': '#FFF8EA',
}

# =============================================================================
# Masse
# =============================================================================

KOPF_ORT = V(0.0, -0.024, 1.570)
KOPF_NEIGUNG = math.radians(4)
KOPF_MASS = 1.12
RASTER = 0.0018

# Oberkopf ab Stirn und Schnauze: (f, Oberkante z, Lefzenrand z, halbe Breite). Sanfter Stirnabsatz, der Lefzenrand
# steigt zum Mundwinkel (freundlich statt grimmig). Seit 2026-12-24 (Nutzer: "zu spitz und schmal vorne") wie beim
# Rotfuchs: schmal, aber mit fast gleich breiten, vollen Lefzen bis kurz vor die Nase und stumpfem Ende
def kurz(f):
    """Schnauze um ein Siebtel kuerzer als in den Tabellen (ab der Mitte zwischen Auge und Nase)."""
    return f if f < 0.105 else 0.105 + (f - 0.105) * 0.86


def lang(f):
    return np.where(f < 0.105, f, 0.105 + (f - 0.105) / 0.86)


SCHNAUZE = [
    (0.045, 0.064, -0.026, 0.054), (0.080, 0.058, -0.0265, 0.0465), (0.105, 0.0490, -0.0285, 0.0388),
    (0.130, 0.0405, -0.0275, 0.0328), (0.155, 0.0352, -0.0245, 0.0290), (0.180, 0.0325, -0.0210, 0.0274),
    (0.200, 0.0308, -0.0180, 0.0262), (0.215, 0.0282, -0.0166, 0.0238), (0.226, 0.0228, -0.0155, 0.0188),
    (0.232, 0.0145, -0.0110, 0.0120),
]
# Unterkiefer, geschlossen: (f, Oberkante z, Unterkante z, halbe Breite)
KIEFER = [
    (0.030, -0.018, -0.060, 0.043), (0.070, -0.0255, -0.062, 0.0390), (0.105, -0.0280, -0.0580, 0.0333),
    (0.130, -0.0270, -0.0525, 0.0278), (0.155, -0.0240, -0.0478, 0.0242), (0.180, -0.0205, -0.0435, 0.0224),
    (0.200, -0.0175, -0.0395, 0.0206), (0.213, -0.0163, -0.0345, 0.0168), (0.2215, -0.0156, -0.0270, 0.0105),
]
SCHNAUZE, KIEFER = [[(kurz(r[0]),) + r[1:] for r in t] for t in (SCHNAUZE, KIEFER)]
GELENK = (0.040, -0.014)
MAUL_AUF = math.radians(20)
# Rohform beider Lippen reicht ueber den Schnitt hinaus, damit sie dort die volle Breite haben
UEBERHANG = 0.0022                      # so weit haengt die Oberlippe ueber den Unterkiefer
LEFZE = [(f, o, u - 0.026, w) for f, o, u, w in SCHNAUZE]
KIEFERWULST = [(f, o + 0.016, u, w) for f, o, u, w in KIEFER]
MUNDWINKEL = 0.092                      # so weit hinten endet das Maul
AUGE_X, AUGE_Z = 0.0350, 0.0425
AUGE_MASS = 1.15                        # Vorgabe 2026-12-23: Augen 15 % groesser
AUGE_R = 0.0155 * AUGE_MASS
AUGE_HALB = (0.0162 * AUGE_MASS, 0.0082 * AUGE_MASS)
AUGE_SCHRAEG = math.radians(8)
NASE_MASS = (1.20, 1.08, 0.0030)        # Breite, Hoehe, angehoben um
OHR_HOCH = 0.122
OHR_FUSS = (0.049, -0.006, 0.0655)      # (x, f, z)
# Scheitel und Hinterkopf (Vorgabe 2026-12-23): Mitte und Halbachsen (x, f, z)
HIRN_ORT, HIRN_R = (0, -0.013, 0.031), (0.071, 0.073, 0.059)

# Beine der Woelfin (bein_natur.py), fuer die Fuechsin schlanker: duenne Laeufe, schmale ovale Pfoten,
# kurze Krallen, glatter Lauf, Fellzacken nur am Sprunggelenk
BEIN_SCHLANK = [(0.0, 0.94), (0.8, 0.92), (1.0, 0.90), (1.5, 0.84), (2.0, 0.84), (2.4, 0.80), (2.8, 0.82), (3.0, 0.82)]
BEIN_ZOTTELN = 0.85
PFOTE_MASS = (0.72, 0.86, 0.84)         # Breite, Laenge, Hoehe
PFOTE_KRALLE = 0.55

VERDECKT_VORN = 0.83                   # vorn weiter hinab: in der tiefen Hocke kam das Fell der Leiste durch den Rock
VERDECKT = (0.87, 1.11)                 # Hoehe der Haut, die nie zu sehen ist (Huefte unter dem Rock)

# Arme (Nutzer 2026-12-24: "zu dick fuer ihre Statur"): die der Woelfin, zur Achse hin schlanker. (Weg ab dem Schultergelenk in m,
# Anteil der Dicke); Laengen und Gelenke bleiben, damit die Clips passen. Die Haende sind um das Handgelenk verkleinert.
ARM_SCHLANK = [(0.015, 1.0), (0.060, 0.90), (0.130, 0.79), (0.265, 0.80), (0.340, 0.72), (0.410, 0.74), (0.470, 0.77), (0.510, 0.78)]
HAND_MASS = 0.86

# Schultern: Gelenke 10 mm enger und 12 mm tiefer als bei der Woelfin, Brustkorb oben schmaler; (z, halbe Breite) in wolf.RUMPF
SCHULTER = V(0.152, 0.004, 1.366)
GLATT = (1.000, 1.500)           # Hoehen, zwischen denen frau.gewichte_glaetten() Rumpf und Robe glaettet (sonst gezackte Falten im Stoff)
BRUSTKORB = {1.265: 0.133, 1.325: 0.143, 1.375: 0.140, 1.412: 0.110}

HALS = [(0.018, 1.385, 0.086, 0.070), (0.010, 1.435, 0.073, 0.070), (-0.002, 1.490, 0.066, 0.070),
        (-0.014, 1.540, 0.058, 0.057), (-0.020, 1.580, 0.050, 0.049)]      # (y, z, rx, ry)

_DREH = Matrix.Rotation(KOPF_NEIGUNG, 3, 'X')


def welt(x, f, z):
    return KOPF_ORT + _DREH @ (V(x, -f, z) * KOPF_MASS)


def welt_richtung(x, f, z):
    return (_DREH @ V(x, -f, z)).normalized()


def kopfmass(pk):
    m = np.array(_DREH.transposed())
    p = (pk - np.array(KOPF_ORT)) @ m.T / KOPF_MASS
    return p[:, 0], -p[:, 1], p[:, 2]


def kiefer_auf(x, f, z, w=MAUL_AUF):
    df, dz = f - GELENK[0], z - GELENK[1]
    return x, GELENK[0] + df * math.cos(w) + dz * math.sin(w), GELENK[1] - df * math.sin(w) + dz * math.cos(w)


def _kiefer_zu(p):
    x, f, z = p
    df, dz = f - GELENK[0], z - GELENK[1]
    c, s = math.cos(MAUL_AUF), math.sin(MAUL_AUF)
    return x, GELENK[0] + df * c - dz * s, GELENK[1] + df * s + dz * c


# =============================================================================
# Kopfform
# =============================================================================

def augen_achsen(s):
    n = V(0.56 * s, 0.82, 0.13).normalized()
    u = V(0, 0, 1).cross(n)
    u = (u if u.x * s > 0 else -u).normalized()
    v = n.cross(u)
    v = v if v.z > 0 else -v
    c, si = math.cos(AUGE_SCHRAEG), math.sin(AUGE_SCHRAEG)
    return n, u * c + v * si, v * c - u * si


def _grundform(p):
    x, f, z = p
    q = (np.abs(x), f, z)
    d = ei(p, (0, 0.006, 0.020), (0.066, 0.074, 0.058))                                  # Hirnschaedel
    d = weich_min(d, ei(p, HIRN_ORT, HIRN_R), 0.014)                                     # Scheitel und Hinterkopf
    d = weich_min(d, ei(p, (0, 0.056, 0.027), (0.053, 0.063, 0.045)), 0.032)             # flache Stirn
    ober = weich_min(schlauch(x, f, z, LEFZE, 2.2, 3.0), ei(q, (0.0135, kurz(0.190), 0.0005), (0.0155, 0.0230, 0.0135)), 0.020)   # volle Lefzen neben der Nase
    ober = weich_max(ober, tab(SCHNAUZE, f, 2) - UEBERHANG - z, 0.002)     # Lefze eben geschnitten
    d = weich_min(d, ober, 0.024)
    d = weich_min(d, ei(q, (0.047, 0.056, 0.000), (0.026, 0.050, 0.023)), 0.024)         # Jochbein
    d = weich_min(d, kegel(q, (0.044, 0.066, -0.006), (0.021, 0.136, -0.004), 0.0205, 0.0105), 0.020)    # Wange laeuft flach in die Schnauze aus
    d = weich_min(d, kegel(q, (0.024, 0.092, 0.0555), (0.037, 0.081, 0.0565), 0.0036, 0.0012), 0.026)   # Braue, weich
    d = weich_max(d, -ei(p, (0, 0.086, 0.079), (0.006, 0.036, 0.009)), 0.014)            # Stirnfurche
    return d


def augen_mitte(s):
    n = augen_achsen(s)[0]
    f = np.linspace(0.18, 0.0, 800)
    d = _grundform((np.full_like(f, AUGE_X), f, np.full_like(f, AUGE_Z)))
    return V(AUGE_X * s, float(f[np.nonzero(d < 0)[0][0]]), AUGE_Z) - n * (AUGE_R - 0.0016)


def _kieferform(p):
    x, f, z = p
    d = weich_max(schlauch(x, f, z, KIEFERWULST, 3.0, 2.2, mitte=0.62), z - tab(KIEFER, f, 1), 0.002)
    return weich_min(d, ei(p, (0, kurz(0.203), -0.0300), (0.0175, 0.0165, 0.0118)), 0.008)     # Kinn


def _maulraum(p):
    x, f, z = p
    # Abstand zur Rohform = Wandstaerke; so bricht die Hoehle nirgends durch die Lippen
    lippe = tab(SCHNAUZE, f, 2)
    oben = np.maximum(np.maximum(schlauch(x, f, z, LEFZE, 2.2, 3.0) + 0.0056, np.abs(z - (lippe - 0.004)) - 0.0125), np.maximum(MUNDWINKEL - f, f - kurz(0.2090)))
    j = _kiefer_zu(p)
    kante = tab(KIEFER, j[1], 1)
    unten = np.maximum(np.maximum(schlauch(*j, KIEFERWULST, 3.0, 2.2, mitte=0.62) + 0.0048, np.abs(j[2] - (kante + 0.004)) - 0.0125), np.maximum(MUNDWINKEL - j[1], j[1] - kurz(0.1990)))
    # Luft zwischen den beiden Lippenkanten
    keil = np.maximum(np.maximum(z - (lippe - UEBERHANG), kante - j[2]), np.maximum(np.abs(x) - 0.022, MUNDWINKEL - 0.008 - f))
    d = weich_min(weich_min(oben, unten, 0.003), keil, 0.005)
    return weich_min(d, ei(p, (0, 0.080, -0.036), (0.020, 0.030, 0.014)), 0.006)


def _ohr(p, s):
    """Schale: hohes Dreieck mit runder Spitze, nach vorn aussen offen."""
    fuss = (OHR_FUSS[0] * s, OHR_FUSS[1], OHR_FUSS[2])
    a = V(0.40 * s, -0.08, 0.90).normalized()
    n = V(0.42 * s, 0.90, 0.0)
    n = (n - a * n.dot(a)).normalized()
    w = a.cross(n)
    q = [p[i] - fuss[i] for i in range(3)]
    t = sum(q[i] * a[i] for i in range(3)) / OHR_HOCH
    u = sum(q[i] * w[i] for i in range(3))
    k = sum(q[i] * n[i] for i in range(3))
    halb = np.interp(t, (-0.30, 0.0, 0.22, 0.48, 0.70, 0.86, 0.96, 1.02), (0.032, 0.040, 0.041, 0.0345, 0.0245, 0.0145, 0.0070, 0.0005))
    r = np.clip(np.abs(u) / np.maximum(halb, 1e-4), 0, 1.4)
    schale = k + halb * 0.66 * (1 - r * r)
    stark = 0.0040 - 0.0014 * np.clip(t, 0, 1)
    d = weich_max(np.abs(schale) - stark, (np.abs(u) - halb) * 0.86, 0.004)
    return np.maximum(d, (-0.30 - t) * OHR_HOCH), t, schale


# Backenbart: kurze, dicht liegende Zotteln (Fuss x, f, z, Spitze x, f, z, Radius), je Seite
BART = [
    (0.056, -0.018, 0.026, 0.072, -0.052, 0.012, 0.016), (0.059, -0.010, 0.012, 0.083, -0.045, -0.006, 0.017),
    (0.061, -0.002, -0.002, 0.092, -0.034, -0.022, 0.017), (0.061, 0.004, -0.014, 0.096, -0.023, -0.038, 0.017),
    (0.059, 0.008, -0.026, 0.092, -0.014, -0.055, 0.017), (0.054, 0.010, -0.036, 0.081, -0.008, -0.070, 0.016),
    (0.046, 0.010, -0.044, 0.067, -0.006, -0.083, 0.016), (0.034, 0.010, -0.050, 0.049, -0.006, -0.092, 0.016),
    (0.018, 0.010, -0.052, 0.026, -0.008, -0.098, 0.016),
]


def _pelzig(x, f, z):
    return st(0.075, -0.005, f) * st(0.095, 0.058, z)


def kopf_feld(p):
    x, f, z = p
    q = (np.abs(x), f, z)
    d = _grundform(p)
    d = weich_min(d, _kieferform(_kiefer_zu(p)), 0.006)
    d = weich_min(d, ei(q, (0.031, 0.080, -0.034), (0.010, 0.030, 0.024)), 0.024)        # Backe am Mundwinkel
    d = weich_min(d, ei(q, (0.050, 0.010, -0.014), (0.038, 0.040, 0.046)), 0.024)        # Fuelle unter dem Bart
    d = weich_min(d, kegel(p, (0, -0.008, 0.000), (0, -0.036, -0.100), 0.056, 0.058), 0.030)     # Halsansatz
    d = weich_min(d, kegel(p, (0, -0.030, 0.012), (0, -0.041, -0.048), 0.056, 0.051), 0.024)     # Nacken, ueber dem Hals des Rumpfs
    bart = None
    for k in BART:
        spitze = [a + (b - a) * 0.90 for a, b in zip(k[:3], k[3:6])]
        c = kegel(q, k[:3], spitze, k[6] + 0.002, 0.0048)
        bart = c if bart is None else weich_min(bart, c, 0.013)
    d = weich_min(d, bart, 0.030)
    pk = np.stack([c.ravel() for c in (x, f, z)], axis=1)
    nah = np.abs(d.ravel()) < 0.012
    s = np.zeros(len(pk))
    s[nah] = straehnen(pk[nah], (0.0, -0.80, -0.60), (120.0, 52.0), 3)
    d = d - s.reshape(d.shape) * (0.0002 + 0.0030 * _pelzig(x, f, z))
    for seite in (1, -1):
        d = weich_min(d, _ohr(p, seite)[0], 0.008)
    for seite in (1, -1):
        n, u, v = augen_achsen(seite)
        m = augen_mitte(seite)
        r = [p[i] - m[i] for i in range(3)]
        tief = np.sqrt(r[0] ** 2 + r[1] ** 2 + r[2] ** 2)
        lu, lv, ln = (sum(r[i] * a[i] for i in range(3)) for a in (u, v, n))
        d = weich_min(d, tief - (AUGE_R + 0.0022), 0.008)
        # Mandel: oben gewoelbt, unten flacher (wach, nicht finster)
        hu, hv = AUGE_HALB
        g = np.clip(1 - (lu / hu) ** 2, 0, None)
        spalt = np.maximum(np.maximum(lv - hv * g, -lv - hv * 0.70 * g), np.maximum(np.abs(lu) - hu, 0.004 - ln))
        d = weich_max(d, -np.maximum(spalt, tief - 0.030), 0.0012)
        d = weich_max(d, -(tief - AUGE_R + 0.0006), 0.0008)
    return weich_max(d, -_maulraum(p), 0.0024)


def _groesste_insel(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    offen, inseln = set(range(len(bm.verts))), []
    while offen:
        stapel, insel = [min(offen)], []
        offen.discard(stapel[0])
        while stapel:
            i = stapel.pop()
            insel.append(i)
            for e in bm.verts[i].link_edges:
                k = e.other_vert(bm.verts[i]).index
                if k in offen:
                    offen.discard(k)
                    stapel.append(k)
        inseln.append(insel)
    inseln.sort(key=len, reverse=True)
    bmesh.ops.delete(bm, geom=[bm.verts[i] for ins in inseln[1:] for i in ins], context='VERTS')
    bm.to_mesh(ob.data)
    bm.free()


def kopf_bauen():
    lo, hi = np.array([-0.130, -0.110, -0.155]), np.array([0.130, 0.250, 0.195])
    p = np.meshgrid(*[np.arange(a, b, RASTER, dtype=np.float32) for a, b in zip(lo, hi)], indexing='ij')
    pk, vier = feld_netz(kopf_feld(p), lo, RASTER)
    ob = netz_objekt('Kopf', np.array([welt(*q) for q in pk]), vier[:, ::-1], ['fx_pelz'])
    _groesste_insel(ob)
    g = ob.modifiers.new('glatt', 'SMOOTH')
    g.factor, g.iterations = 0.4, 2
    E.anwenden(ob)
    E.log('  Kopf: %d Punkte, %d Flaechen' % (len(ob.data.vertices), len(ob.data.polygons)))
    kopf_faerben(ob)
    kopf_gewichte(ob)
    return ob


def kopf_faerben(ob):
    pk, no = punkte(ob)
    p = x, f, z = kopfmass(pk)
    ax = np.abs(x)
    fl = lang(f)
    n = len(x)
    t = {k: lin('fn_' + k) for k in ('rot', 'tief', 'gold', 'creme', 'dunkel', 'schwarz')}
    strich = straehnen(pk, (0.0, 0.80, -0.60), (300.0, 90.0), 5)
    c = np.tile(t['rot'], (n, 1))
    # Scheitel und Stirn tiefer, Wangen golden
    c = mische(c, t['tief'], 0.42 * st(0.052, 0.088, z) * st(0.110, 0.050, f) * st(-0.7, 0.9, strich))
    c = mische(c, t['gold'], 0.55 * st(0.030, 0.055, ax) * st(0.040, 0.005, z) * st(-1.0, 0.6, strich))
    c = mische(c, t['gold'], 0.40 * st(0.135, 0.190, fl) * st(0.012, 0.030, z) * st(0.020, 0.006, ax))
    # hell: Lefzen, Backen unten, Kinn, Kehle; weiche Grenze, die vom Nasenfluegel zur Backe laeuft
    grenze = np.interp(fl, (-0.045, -0.020, 0.005, 0.040, 0.085, 0.120, 0.200, 0.225), (-0.200, -0.075, -0.026, -0.008, -0.004, -0.006, -0.002, 0.004))
    hell = st(0.010, -0.007, z - grenze - 0.0050 * strich)
    c = mische(c, t['gold'], 0.6 * st(0.022, 0.004, z - grenze) * (1 - hell))
    c = mische(c, t['creme'], hell)
    # dunkler Hauch zwischen Auge und Nase, typisch fuer den Rotfuchs
    c = mische(c, t['tief'], 0.55 * st(0.118, 0.140, fl) * st(0.205, 0.180, fl) * st(0.010, 0.018, ax) * st(-0.004, 0.008, z) * st(0.030, 0.020, z) * st(-1.0, 0.7, strich))
    c *= (1.0 + 0.20 * strich * _hell(c))[:, None]
    haar = 0.05 + 0.12 * st(0.100, 0.035, f) + 0.40 * _pelzig(x, f, z) * st(0.036, 0.070, ax + 0.4 * np.abs(np.minimum(z, 0)))
    haar = np.where(f > 0.115, 0.04, haar)
    # Ohren: Ruecken dunkel, innen creme behaart, zum Rand und zur Spitze dunkler
    for s in (1, -1):
        d, hoch, schale = _ohr(p, s)
        am = (d < 0.004) & (hoch > 0.10)
        innen = am & (schale > 0) & ((no @ np.array(welt_richtung(0.42 * s, 0.90, 0.0))) > 0.0)
        aussen = mische(np.tile(t['rot'], (n, 1)), t['dunkel'], st(0.22, 0.52, hoch + 0.05 * strich))
        c = np.where(am[:, None], aussen, c)
        mulde = mische(np.tile(t['dunkel'] * 1.5, (n, 1)), t['gold'], 0.55 * st(0.95, 0.30, hoch))
        mulde = mische(mulde, t['creme'], 0.80 * st(0.80, 0.25, hoch + 0.10 * strich) * st(0.0, 0.010, schale + 0.012))
        c = np.where(innen[:, None], mulde, c)
        haar = np.where(am, 0.09, haar)
        haar = np.where(innen, 0.05 + 0.20 * st(0.55, 0.15, hoch), haar)
    # Lidstrich, kurzer Traenenstrich
    for s in (1, -1):
        a, u, v = augen_achsen(s)
        m = augen_mitte(s)
        r = np.stack([x - m.x, f - m.y, z - m.z], axis=1)
        lu, lv, ln = r @ np.array(u), r @ np.array(v), r @ np.array(a)
        weit = np.sqrt((lu / (AUGE_HALB[0] * 1.18)) ** 2 + (lv / (AUGE_HALB[1] * 1.36)) ** 2)
        c = mische(c, t['creme'], 0.22 * (ln > 0) * st(1.9, 1.3, weit) * st(0.0, 0.010, lv) * st(-0.012, 0.004, lu))              # heller Bogen ueber dem Auge
        c = mische(c, t['schwarz'], (ln > 0) * st(1.16, 0.98, weit))
        c = mische(c, t['schwarz'], 0.75 * (ln > -0.004) * st(0.0045, 0.0015, np.abs(lv + 0.16 * (lu + AUGE_HALB[0]))) * st(-0.030, -0.022, lu) * st(-0.010, -0.016, lu))
        # um die Lider kurz, nach aussen weich laenger: mit fester Grenze stand an der Schlaefe eine dunkle Kerbe im Fell
        haar = np.minimum(haar, np.where(ln > -0.012, 0.012 + 0.16 * st(1.45, 3.3, weit), 1.0))
    maul = _maulraum(p)
    c = mische(c, t['schwarz'], st(0.0052, 0.0020, maul))
    haar = np.where(maul < 0.0050, 0.0, haar)
    rachen = (maul < 0.0008) & (f < 0.170)              # weiter vorn bleibt die Lippe schwarz
    c = np.where(rachen[:, None], mische(np.tile(lin('ww_gaumen'), (n, 1)), lin('ww_maul') * 0.5, st(0.170, 0.095, f)), c)
    faerben(ob, c, haar)


def kopf_gewichte(ob):
    pk, _ = punkte(ob)
    x, f, z = kopfmass(pk)
    w = np.arctan2(-(z - GELENK[1]), f - GELENK[0])
    # Grenze ist die Oberlippe, nicht ein fester Winkel: sonst wandert sie am Mundwinkel mit dem Kiefer hoch
    fk = np.maximum(f, 0.080)
    w = w - np.arctan2(GELENK[1] - tab(SCHNAUZE, fk, 2), fk - GELENK[0])
    g = st(MAUL_AUF * 0.12, MAUL_AUF * 0.88, w) * st(-0.004, 0.034, f - GELENK[0])
    gk, gj = (ob.vertex_groups.new(name=k) for k in ('head', 'jaw'))
    for i, a in enumerate(g):
        if 1 - a > 0.001:
            gk.add([i], float(1 - a), 'REPLACE')
        if a > 0.001:
            gj.add([i], float(a), 'REPLACE')


# =============================================================================
# Augen, Nase, Zaehne, Zunge
# =============================================================================

def augen_bauen():
    """Augapfel mit senkrechter Schlitzpupille: je Ring Winkel quer und hoch."""
    mats = ['fn_auge', 'fn_iris', 'fn_iris_rand', 'fn_glanz']
    ringe = ((0, 0), (12, 22), (14, 25), (32, 33), (43, 43), (49, 49), (65, 65), (95, 95))
    ton = (0, 0, 1, 1, 2, 0, 0)
    bm = bmesh.new()
    for s in (1, -1):
        n, u, v = augen_achsen(s)
        m = augen_mitte(s)
        blick = (n + V(-0.22 * s, 0.10, -0.05)).normalized()
        hoch = (Z - blick * blick.z).normalized()
        quer = hoch.cross(blick)
        reihen = [[bm.verts.new(welt(*(m + blick * AUGE_R)))]]
        for gq, gh in ringe[1:]:
            reihe = []
            for k in range(24):
                a = 2 * math.pi * k / 24
                w = math.radians(1 / math.sqrt((math.cos(a) / gq) ** 2 + (math.sin(a) / gh) ** 2))
                reihe.append(bm.verts.new(welt(*(m + (blick * math.cos(w) + (quer * math.cos(a) + hoch * math.sin(a)) * math.sin(w)) * AUGE_R))))
            reihen.append(reihe)
        for k in range(24):
            bm.faces.new((reihen[0][0], reihen[1][k], reihen[1][(k + 1) % 24])).material_index = 0
        for i in range(1, len(ringe) - 1):
            for k in range(24):
                bm.faces.new((reihen[i][k], reihen[i + 1][k], reihen[i + 1][(k + 1) % 24], reihen[i][(k + 1) % 24])).material_index = ton[i]
        for fl in bm.faces:
            fl.smooth = True
        E.kugel(bm, welt(*(m + blick * (AUGE_R - 0.0004) + (hoch * 0.0044 + quer * 0.0046) * AUGE_MASS)), (0.0015 * AUGE_MASS,) * 3, seg=6, mat=3)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return E.objekt('Augen', bm, mats)


def nase_bauen():
    h = 0.0010
    lo, hi = np.array([-0.028, 0.206, -0.012]), np.array([0.028, 0.250, 0.038])      # Tabellenmass, unten verschoben
    p = np.meshgrid(*[np.arange(a, b, h, dtype=np.float32) for a, b in zip(lo, hi)], indexing='ij')
    p = [p[0] / NASE_MASS[0], p[1], (p[2] - NASE_MASS[2]) / NASE_MASS[1]]                # breiter, oben buendig mit dem Nasenruecken
    q = (np.abs(p[0]), p[1], p[2])
    d = ei(p, (0, 0.2265, 0.0135), (0.0140, 0.0125, 0.0105))
    d = weich_min(d, ei(q, (0.0080, 0.2285, 0.0105), (0.0066, 0.0095, 0.0072)), 0.004)
    d = weich_min(d, kegel(p, (0, 0.2340, 0.0080), (0, 0.2310, -0.0020), 0.0040, 0.0026), 0.004)
    d = weich_max(d, -ei(q, (0.0056, 0.2385, 0.0105), (0.0029, 0.0050, 0.0032)), 0.0014)
    d = weich_max(d, -kegel(p, (0, 0.2400, 0.0170), (0, 0.2370, -0.0020), 0.0008, 0.0008), 0.0014)
    pk, vier = feld_netz(d, lo, h)
    ob = netz_objekt('Nase', np.array([welt(k[0], k[1] - 0.232 + kurz(0.232), k[2]) for k in pk]), vier[:, ::-1], ['fn_nase'])
    m = ob.modifiers.new('duenn', 'DECIMATE')
    m.ratio = 0.5
    return E.anwenden(ob)


def gebiss_bauen():
    """Kleine Zaehne und Zunge; bei geschlossenem Maul liegt alles innen."""
    mats = ['ww_zahn', 'ww_zahnhals', 'ww_gaumen', 'ww_zunge']

    def oben_z(f):
        return float(tab(SCHNAUZE, f, 2)) + 0.0045

    def unten_z(f):
        return float(tab(KIEFER, f, 1)) - 0.0045

    def ort(x, f, z):
        return welt(*kiefer_auf(x, f, z))

    k = kurz

    bm = bmesh.new()
    for s in (1, -1):
        for x, f in ((0.0026, k(0.2050)), (0.0078, k(0.2030))):
            WW.zahn(bm, welt, (x * s, f, oben_z(f)), 0.0070, 0.0018, 0.0019, seg=6)
        WW.zahn(bm, welt, (0.0140 * s, k(0.1960), oben_z(k(0.196))), 0.0130, 0.0034, 0.0029, neig_f=0.10, haken=0.22)
        for f, l in ((k(0.180), 0.0070), (k(0.163), 0.0078), (k(0.144), 0.0084), (k(0.124), 0.0080)):
            WW.zahn(bm, welt, ((float(tab(SCHNAUZE, f, 3)) - 0.0096 - 0.004 * (f < 0.125)) * s, f, oben_z(f)), l, 0.0048, 0.0024, seg=6)
    oben = E.objekt('Zaehne_oben', bm, mats)
    bm = bmesh.new()
    for s in (1, -1):
        for x, f in ((0.0023, k(0.1955)), (0.0068, k(0.1940))):
            WW.zahn(bm, ort, (x * s, f, unten_z(f)), 0.0062, 0.0016, 0.0017, ab=1, seg=6)
        WW.zahn(bm, ort, (0.0116 * s, k(0.1900), unten_z(k(0.190))), 0.0110, 0.0030, 0.0026, neig_f=0.08, ab=1, haken=0.22)
        for f, l in ((k(0.172), 0.0062), (k(0.154), 0.0070), (k(0.134), 0.0076), (k(0.116), 0.0074)):
            WW.zahn(bm, ort, ((float(tab(KIEFER, f, 3)) - 0.0088 - 0.004 * (f < 0.125)) * s, f, unten_z(f)), l, 0.0044, 0.0022, ab=1, seg=6)
    ringe = []
    for f, w, h, z in ((0.090, 0.016, 0.006, -0.036), (0.120, 0.0150, 0.006, -0.0325), (0.150, 0.0140, 0.0046, -0.0290),
                       (0.172, 0.0118, 0.0036, -0.0255), (0.184, 0.0084, 0.0026, -0.0240), (0.189, 0.0024, 0.0010, -0.0235)):
        ringe.append([ort(w * math.cos(a), k(f), z + h * math.sin(a)) for a in (2 * math.pi * i / 14 for i in range(14))])
    E.loft(bm, ringe, mat=3)
    return oben, E.objekt('Zaehne_unten', bm, mats)


# =============================================================================
# Hals, Rute, Koerper
# =============================================================================

def rumpf_mehr(bm):
    """Hals mit weichem Uebergang zu Schultern und Kopf, Kehlfell im Ausschnitt der Robe."""
    E.loft(bm, [E.ring(V(0, y, z), X, Y, rx, ry, 24) for y, z, rx, ry in HALS])
    E.kugel(bm, V(0, 0.040, 1.430), (0.070, 0.042, 0.060), Matrix.Rotation(math.radians(20), 3, 'X'))
    E.kugel(bm, V(0, 0.070, 1.275), (0.120, 0.036, 0.105))         # Ruecken zwischen den Schulterblaettern voll
    if rute_menue.AN:                   # von hinten zu sehen: laeuft weich zur Taille und zu den Seiten aus
        E.kugel(bm, V(0, 0.048, 1.300), (0.140, 0.064, 0.150))
    for x, z, l in ((0.0, 1.405, 0.066), (0.020, 1.414, 0.056), (-0.020, 1.414, 0.056), (0.010, 1.440, 0.060), (-0.010, 1.440, 0.060),
                    (0.034, 1.450, 0.050), (-0.034, 1.450, 0.050)):
        W.buschel(bm, V(x, -0.058, z), V(x * 1.05, -0.084, z - l), 0.022, flach=0.7, ref=Y)
    if rute_menue.AN:
        rute_menue.ansatz(bm)


def rute_bauen():
    """Buschig, aber aus einem Guss: viele kleine Zotteln in Wuchsrichtung, dazu Straehnen als Relief."""
    bm = bmesh.new()
    E.glied(bm, [V(0, y, z) for y, z, r in F.RUTE], [(r, r) for y, z, r in F.RUTE], X, seg=22)
    for i in range(110):
        t = 0.9 + 5.4 * i / 109
        w = math.radians(137.5 * i)
        c, tang, r = F.rute_punkt(t)
        quer = tang.cross(X)
        aus = X * math.cos(w) + quer * math.sin(w)
        W.buschel(bm, c + aus * r * 0.66, c + aus * (r * 0.96) + tang * 0.090, 0.024, flach=0.8, ref=X if abs(aus.x) < 0.5 else quer, seg=8)
    c, tang, r = F.rute_punkt(6.6)
    W.buschel(bm, c, c + tang * 0.080, 0.030, ref=X)
    ob = E.objekt('Rute', bm, ['fx_pelz'])
    W.netz(ob, 0.0045, 32, 0.6, 0.0050)
    # Lage laengs der Mittellinie und Winkel darum
    proben = [i * 7.0 / 400 for i in range(401)]
    mitte = [F.rute_punkt(t) for t in proben]
    kd = KDTree(len(proben))
    for i, m in enumerate(mitte):
        kd.insert(m[0], i)
    kd.balance()
    pk, no = punkte(ob)
    lage, winkel = np.empty(len(pk)), np.empty(len(pk))
    for i, v in enumerate(ob.data.vertices):
        k = kd.find(v.co)[1]
        r = v.co - mitte[k][0]
        lage[i], winkel[i] = proben[k], math.atan2(r.x, r.dot(mitte[k][1].cross(X)))
    kreis = (np.cos(winkel), np.sin(winkel))
    fein = 0.6 * rauschen(kreis[0] * 9, kreis[1] * 9, lage * 2.6, 61) + 0.6 * rauschen(kreis[0] * 4, kreis[1] * 4, lage * 1.4, 62)
    pk = pk + no * (fein * 0.0075 * st(0.3, 1.2, lage))[:, None]
    ob.data.vertices.foreach_set('co', pk.astype(np.float32).ravel())
    ob.data.update()
    oben = st(-0.4, 0.9, no[:, 1] * 0.8 + no[:, 2] * 0.6)
    c = np.tile(lin('fn_rot'), (len(pk), 1))
    c = mische(c, lin('fn_gold'), 0.55 * (1 - oben) * st(-0.8, 0.6, fein))
    c = mische(c, lin('fn_tief'), 0.55 * oben * st(-0.5, 0.9, fein))
    c = mische(c, lin('fn_dunkel'), 0.45 * st(4.0, 4.9, lage) * st(5.5, 4.9, lage) * st(-0.6, 0.8, fein))
    c = mische(c, lin('fn_creme'), st(4.95, 5.45, lage + 0.35 * fein))
    c *= (1.0 + 0.26 * fein * _hell(c))[:, None]
    faerben(ob, c, 0.60)
    E.log('  Rute: %d Punkte' % len(pk))
    return ob


def arme_schlank(ob):
    """Zieht Ober- und Unterarm nach ARM_SCHLANK zur Armachse hin; vor der Robe, damit die Aermel folgen."""
    pk, _ = punkte(ob)
    for s in (1, -1):
        schulter, ellbogen, hand, d, f = [np.array(q) for q in W.arm_punkte(s)]
        l1, l2 = W.OBERARM, W.UNTERARM
        t1, t2 = np.clip((pk - schulter) @ d, 0, l1), np.clip((pk - ellbogen) @ f, 0, l2 + 0.03)
        c1, c2 = schulter + t1[:, None] * d, ellbogen + t2[:, None] * f
        r1, r2 = np.linalg.norm(pk - c1, axis=1), np.linalg.norm(pk - c2, axis=1)
        a = st(-0.035, 0.035, (pk - ellbogen) @ ((d + f) / np.linalg.norm(d + f)))       # am Ellbogen weich von einer Achse zur anderen
        achse = c1 * (1 - a)[:, None] + c2 * a[:, None]
        weg, ab = t1 + t2, np.where(a > 0.5, r2, r1)
        mass = np.interp(weg, *zip(*ARM_SCHLANK))
        am = (pk[:, 0] * s > 0.14) & (pk[:, 2] > 0.80)
        frei = np.maximum(st(0.10, 0.13, weg), st(0.088, 0.070, ab)) * st(0.105, 0.088, ab)      # Brustseite und Huefte bleiben
        pk = np.where(am[:, None], pk + (achse - pk) * ((1 - mass) * frei)[:, None], pk)
    ob.data.vertices.foreach_set('co', pk.astype(np.float32).ravel())
    ob.data.update()


def koerper_struktur(ob):
    """Leichte Straehnen am Hals und an den Schenkeln; unter der Robe bleibt die Haut glatt."""
    pk, no = punkte(ob)
    s = straehnen(pk, (0, 0.15, 1.0), (62.0, 30.0), 41)
    frei = np.maximum(st(1.485, 1.530, pk[:, 2]), st(0.62, 0.56, pk[:, 2]) * 0.4)
    ob.data.vertices.foreach_set('co', (pk + no * (s * 0.0028 * frei)[:, None]).astype(np.float32).ravel())
    ob.data.update()


def koerper_faerben(ob):
    pk, no = punkte(ob)
    x, y, z = pk[:, 0], pk[:, 1], pk[:, 2]
    ax = np.abs(x)
    n = len(x)
    t = {k: lin('fn_' + k) for k in ('rot', 'tief', 'gold', 'creme', 'dunkel')}
    s1 = straehnen(pk, (0, 0.15, 1.0), (230.0, 95.0), 21)
    t_arm = np.where(x > 0, WW._arm_lage(pk, 1), WW._arm_lage(pk, -1))
    arm = (ax > 0.17) & (z > 0.80)
    c = np.tile(t['rot'], (n, 1))
    c = mische(c, t['tief'], 0.40 * st(0.0, 0.8, no[:, 1]) * st(-0.6, 0.9, s1))
    c = mische(c, t['gold'], 0.45 * st(0.2, -0.7, no[:, 1]) * st(-0.8, 0.8, s1))
    # Kehle und Brust creme, weich in das Rot
    kehle = st(0.066, 0.040, ax + 0.006 * s1) * st(0.030, -0.012, y) * (z > 1.25)
    c = mische(c, t['creme'], kehle * ~arm)
    # Innenseite der Schenkel heller
    bein = st(0.86, 0.78, z) * ~arm
    c = mische(c, t['gold'], 0.5 * bein * st(0.085, 0.060, ax))
    # Unterarm und Strumpf laufen weich ins Dunkle
    c = mische(c, t['dunkel'], arm * st(0.52, 0.80, t_arm + 0.05 * s1))
    # Strumpf: vorn am Schienbein hoch, hinten bleibt es bis unter das Sprunggelenk rot
    strumpf = bein * st(0.56, 0.38, z + 0.03 * s1 + 0.085 * no[:, 1])
    c = mische(c, t['dunkel'], strumpf)
    c = mische(c, lin('fn_strumpf'), 0.45 * strumpf * st(-0.6, 1.0, s1))
    c *= (1.0 + 0.24 * s1 * _hell(c))[:, None]
    haar = np.where(z > 1.40, 0.40, 0.16)
    haar = np.where(arm, 0.11 - 0.03 * st(0.6, 1.0, t_arm), haar)
    faerben(ob, c, haar)


def hand_faerben(ob):
    pk, _ = punkte(ob)
    s = straehnen(pk, (0, 0.2, 1.0), (170.0, 60.0), 51)
    c = np.tile(lin('fn_dunkel'), (len(pk), 1)) * (1.0 + 0.22 * s)[:, None]
    faerben(ob, c, 0.08)


def fuss_faerben(ob):
    """Pfote dunkel wie der Strumpf, Zehenruecken braun aufgehellt, Spalten und Sohle fast schwarz."""
    pk, no = punkte(ob)
    s = straehnen(pk, (0, 0.8, 0.6), (190.0, 70.0), 51)
    c = np.tile(lin('fn_dunkel'), (len(pk), 1))
    c = mische(c, lin('fn_strumpf'), 0.60 * np.maximum(st(0.2, 0.9, no[:, 2]), st(-0.085, -0.045, pk[:, 1])) * st(-1.0, 0.8, s))
    c = mische(c, lin('fn_schwarz'), st(0.014, 0.005, pk[:, 2]))
    faerben(ob, c, 0.10)


def krallen_kuerzen(ob, mitte, faktor=0.62):
    """Kuerzere Krallen als die Woelfin: jede zu ihrer Wurzel (naechster Punkt an der Handmitte) hin."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    frei = set(bm.verts)
    while frei:
        a = frei.pop()
        insel, stapel = [a], [a]
        while stapel:
            for e in stapel.pop().link_edges:
                for v in e.verts:
                    if v in frei:
                        frei.discard(v)
                        insel.append(v)
                        stapel.append(v)
        nah = sorted(insel, key=lambda v: (v.co - mitte).length)[:8]
        wurzel = sum((v.co for v in nah), Vector()) / len(nah)
        for v in insel:
            v.co = wurzel + (v.co - wurzel) * faktor
    bm.to_mesh(ob.data)
    bm.free()


# =============================================================================
# Robe: Schnitt aus fuchs.py, mehr Falten im Rock
# =============================================================================

def falte(phi, t):
    """Unregelmaessige Falten, zum Saum hin tiefer."""
    a = phi + 0.10 * math.sin(2 * phi + 0.7)
    return 1.0 + t * (0.062 * math.cos(9 * a) + 0.022 * math.cos(14 * phi + 1.1))


def verdeckte_haut_weg(rumpf):
    """Huefte und Leiste liegen immer unter der Robe. Beim Tritt und beim Rollen drueckte die Falte dort
    durch den Rock, deshalb entfaellt die Haut, ebenso seitlich unter der Brust. Hinten in der Mitte bleibt sie: Schlitz und Rute."""
    namen = {g.index: g.name for g in rumpf.vertex_groups}
    weg = set()
    for v in rumpf.data.vertices:
        x, y, z = v.co
        brust = 1.14 < z < 1.305 and y < 0.0 and 0.035 < abs(x) < 0.150         # hier glaettet robe_glaetten() den Stoff
        if not brust and (not (VERDECKT_VORN if y < 0.0 else VERDECKT[0]) < z < VERDECKT[1] or (y > 0 and abs(x) < 0.09)):
            continue
        if sum(g.weight for g in v.groups if namen[g.group].startswith(('hips', 'spine', 'thigh') + (('chest', 'shoulder') if brust else ()))) > 0.9:
            weg.add(v.index)
    bm = bmesh.new()
    bm.from_mesh(rumpf.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index in weg], context='VERTS')
    bm.to_mesh(rumpf.data)
    bm.free()
    E.log('  unter der Robe weggelassen: %d Punkte' % len(weg))


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen():
    ob = W.skelett_bauen(rute=F.rute_punkt)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = ob.data.edit_bones
    eb['neck'].tail = KOPF_ORT
    eb['head'].head, eb['head'].tail = KOPF_ORT, KOPF_ORT + V(0, 0, 0.18)
    b = eb.new('jaw')
    b.head, b.tail, b.roll = welt(0, *GELENK), welt(*kiefer_auf(0, 0.200, -0.028)), 0.0
    b.parent = eb['head']
    b.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    BN.gelenke_setzen(ob)
    return ob


def bein(bm, s):
    BN.bein(bm, s, BEIN_ZOTTELN, BEIN_SCHLANK, fell=('ferse',))


def spannen(co):
    """Wie fuchs.spannen (gerade von der Brust zum Guertel), aber an der Flanke und unter dem Ausschnitt weich auslaufend: dort sprang
    der Stoff und stand als Kerbe."""
    mx, my, mz, rx, ry = F.BRUST
    if co.y > -0.02 or not 1.12 < co.z < mz + 0.055:
        return co
    dx = (abs(co.x) - mx) / rx
    vorn = my - ry * math.sqrt(1 - min(1.0, max(0.0, dx)) ** 2)
    rund = E.tabelle(W.RUMPF, 1.12)
    taille = rund[2] - rund[1] * math.sqrt(max(0.0, 1 - min(1.0, abs(co.x) / rund[0]) ** 2.2))
    k = max(0.0, (mz - co.z) / (mz - 1.12))
    d = co.y - (vorn + (taille - vorn) * k ** 1.4)
    if d <= 0.0:
        return co
    ueber = (1 - st(mz, mz + 0.055, co.z)) * (1 - st(-0.7, 0.0, dx)) if co.z > mz else 1.0
    return V(co.x, co.y - d * float((1 - st(0.70, 1.10, dx)) * ueber), co.z)


def robe_glaetten(robe, weit=0.016):
    """Der Stoff spannt sich unter der Brust und an der Flanke frei ueber die Haut; dort springt der naechste Hautpunkt und die Robe
    bekam kleine Risse. Am Rumpf laufen die Gewichte darum ueber den Stoff glatt, die Aermel und der Saum unter dem Guertel
    bleiben genau bei der Haut darunter (sonst tritt der Saum in der Hocke durch den Rock)."""
    me, (co, no) = robe.data, frau.punkte(robe)
    n = len(co)
    ed = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', ed)
    a, b = ed.reshape(-1, 2).T
    grad = np.maximum(np.bincount(np.r_[a, b], minlength=n), 1)[:, None]
    # seitlich unter der Brust knickte der Stoff: Kehle auffuellen, nur nach aussen, dann kommt kein Fell durch
    ax = np.abs(co[:, 0])
    kehle = (st(1.13, 1.17, co[:, 2]) * (1 - st(1.300, 1.335, co[:, 2])) * st(0.050, 0.080, ax) * (1 - st(0.02, 0.05, co[:, 1])))[:, None]
    p = co.copy()
    for _ in range(90):
        p += 0.6 * kehle * (np.stack([np.bincount(a, p[b, c], n) + np.bincount(b, p[a, c], n) for c in range(3)], axis=1) / grad - p)
    weg = np.maximum(((p - co) * no).sum(1), 0.0)
    for _ in range(8):
        weg += 0.6 * kehle[:, 0] * ((np.bincount(a, weg[b], n) + np.bincount(b, weg[a], n)) / grad[:, 0] - weg)
    p = co + no * weg[:, None]
    for _ in range(24):                 # der Knick selbst: seine Punkte schauen zur Seite, auffuellen allein laesst einen Strich stehen
        p += 0.6 * kehle * (np.stack([np.bincount(a, p[b, c], n) + np.bincount(b, p[a, c], n) for c in range(3)], axis=1) / grad - p)
    me.vertices.foreach_set('co', p.astype(np.float32).ravel())
    me.update()
    E.log('  Robe: Kehle unter der Brust bis %.1f mm aufgefuellt' % (weg.max() * 1000))
    w = np.zeros((n, len(robe.vertex_groups)))
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    frei = (st(1.120, 1.170, co[:, 2]) * (1 - st(1.300, 1.360, co[:, 2])) * (1 - st(SCHULTER.x - 0.020, SCHULTER.x + 0.010, np.abs(co[:, 0]))))[:, None]
    for _ in range(int(round((weit / float(np.median(np.linalg.norm(co[a] - co[b], axis=1)))) ** 2 / 0.3))):
        w += 0.6 * frei * (np.stack([np.bincount(a, w[b, c], n) + np.bincount(b, w[a, c], n) for c in range(w.shape[1])], axis=1) / grad - w)
    w *= st(0.0, 0.75, 1 - np.sort(w, axis=1)[:, -5][:, None] / np.maximum(w, 1e-9))          # hoechstens vier Knochen, siehe frau.gewichte_glaetten
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for g in robe.vertex_groups:
        g.remove(np.nonzero(w[:, g.index] <= 0)[0].tolist())
        for i in np.nonzero(w[:, g.index] > 0)[0]:
            g.add([int(i)], float(w[i, g.index]), 'REPLACE')


def figur_bauen():
    W.E = F.E = WW.E = E
    W.SCHULTER = SCHULTER
    W.RUMPF = [(r[0], BRUSTKORB.get(r[0], r[1])) + r[2:] for r in W.RUMPF]
    F.falte = falte
    F.spannen = spannen
    rumpf = W.rumpf_bauen(mit_rute=False, ton=F.ton_koerper, mats=F.FELL, brustfell=False, mehr=rumpf_mehr, bein=bein)
    arme_schlank(rumpf)
    skelett = skelett_bauen()
    if rute_menue.AN:                   # Kampagnenmenue: Rute haengt herab, siehe rute_menue.py
        rute_menue.knochen(skelett)
        rute_menue.rock_anpassen(F)
    ohne = ['jaw'] + [b.name for b in skelett.data.bones if b.name.startswith('tail')]     # der Rumpf hat weder Maul noch Rute
    for k in ohne:
        skelett.data.bones[k].use_deform = False
    bpy.ops.object.select_all(action='DESELECT')
    rumpf.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for k in ohne:
        skelett.data.bones[k].use_deform = True
    leer = sum(1 for v in rumpf.data.vertices if not v.groups)
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    E.log(frau.gewichte_glaetten(rumpf, *GLATT, W.arm_punkte))
    koerper_struktur(rumpf)
    bpy.context.view_layer.update()
    haut = E.Haut(rumpf)
    robe = F.oberteil_bauen(rumpf, haut, skelett) + F.rock_bauen(rumpf, haut, skelett) + F.guertel_bauen(rumpf, haut, skelett)
    robe_glaetten(robe[0])
    koerper_faerben(rumpf)
    verdeckte_haut_weg(rumpf)
    if rute_menue.AN:
        rute = rute_menue.bauen(rute_menue.fuchs_farben, skelett)
    else:
        rute = rute_bauen()
        F.rute_gewichte(rute, skelett)
    fell = [kopf_bauen()]
    oben, unten = gebiss_bauen()
    teile = [(augen_bauen(), 'head'), (nase_bauen(), 'head'), (oben, 'head'), (unten, 'jaw')]
    for s, e in ((1, '.L'), (-1, '.R')):
        for hand, knochen in ((True, 'hand' + e), (False, 'toe' + e)):
            ob, krallen = W.hand_bauen(s) if hand else BN.pfote_bauen(s, PFOTE_KRALLE, PFOTE_MASS)
            if hand:
                gelenk = W.arm_punkte(s)[2]
                for teil in (ob, krallen):
                    for v in teil.data.vertices:
                        v.co = gelenk + (v.co - gelenk) * HAND_MASS
                hand_faerben(ob)
                krallen_kuerzen(krallen, sum((v.co for v in ob.data.vertices), Vector()) / len(ob.data.vertices))
            else:
                fuss_faerben(ob)
            W._alle(ob, knochen)
            fell.append(ob)
            krallen.data.materials[0] = E.material('fn_kralle')
            teile.append((krallen, knochen))
    for ob in robe + [o for o, _ in teile]:
        faerben_nach_material(ob)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in fell:
        ob.select_set(True)
    rumpf.select_set(True)
    bpy.context.view_layer.objects.active = rumpf
    bpy.ops.object.join()
    me = rumpf.data
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    me.color_attributes.active_color = me.color_attributes['farbe']
    leer = sum(1 for v in me.vertices if not v.groups)
    E.log('  Koerper: %d Punkte, %d Flaechen, %d ohne Gewicht' % (len(me.vertices), len(me.polygons), leer))
    for ob, knochen in teile:
        E.starr(ob, skelett, knochen)
    alle = [rumpf, rute] + robe + [ob for ob, _ in teile]
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.polygons)) for o in alle))
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, rumpf, W.arm_punkte, W.HUEFTE, W.KNIE, BN.HOCKE, {o.name: o for o in alle})
    figur.schulterhub = E.bewegung.SCHULTERHUB
    return figur


# =============================================================================
# Bilder
# =============================================================================

def aufnehmen(pfad, linie):
    """Wie wolf_wild.aufnehmen (Farbe je Punkt, weiches Licht), abgestimmt auf das helle Fell: weniger
    Aufhellung in Spielgroesse, eigene Iris."""
    sh = bpy.context.scene.display.shading
    sh.light, sh.color_type, sh.show_cavity = 'FLAT', 'VERTEX', False
    flach = E.aufnehmen(pfad)
    sh.light, sh.color_type, sh.show_cavity = 'STUDIO', 'SINGLE', True
    sh.single_color = (1.0, 1.0, 1.0)
    licht = E.aufnehmen(pfad)[:, :, :3].mean(axis=2) / E.LICHT_BEZUG
    drin = flach[:, :, 3] > 0.5
    maske = (np.abs(flach[:, :, :3] - E._srgb(E.STAMMESFARBE)).max(axis=2) < 0.03) & drin
    aus = flach.copy()
    aus[maske, :3] = E.TUCH_HELL
    hell = np.interp(licht, (0.15, 0.55, 0.90, 1.12, 1.35), (0.44, 0.74, 1.00, 1.14, 1.24))
    if max(drin.shape) == E.ZELLE_H * E.FACH:
        hell *= 1.08
        iris = (np.abs(flach[:, :, :3] - E._srgb('fn_iris')).max(axis=2) < 0.05) & drin
        iris = E.weiten(iris, 5) & drin
        rand = E.weiten(iris, 5) & drin & ~iris          # dunkler Lidrand, damit das Gelb auf dem Rot steht
        aus[rand, :3] = E._srgb('fn_schwarz')
        aus[iris, :3] = (1.0, 0.80, 0.24)
        hell[iris] = 1.1
    hell[maske] = np.clip(hell[maske], 0.5, 1.07)
    aus[:, :, :3] = np.clip(aus[:, :, :3] * hell[:, :, None], 0, 1)
    if linie:
        kante = np.zeros(drin.shape, dtype=bool)
        kante[:, 1:] |= (maske[:, 1:] != maske[:, :-1]) & drin[:, 1:] & drin[:, :-1]
        kante[1:] |= (maske[1:] != maske[:-1]) & drin[1:] & drin[:-1]
        kante = E.weiten(kante, linie - 1) & drin
        aus[kante, :3] = aus[kante, :3] * 0.4 + np.array(E.KONTUR, dtype=np.float32) * 0.6
    return aus, maske.astype(np.float32), np.zeros(drin.shape, dtype=np.float32)


def kopf_bilder(name, kam, figur, ton='blau'):
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten; oben ruhig, unten Maul offen."""
    from fuchs_natur_clips import maul, stand
    reihen = []
    for offen in (0.0, 1.0):
        figur.setzen(E.bewegung.P(E.bewegung.pose(stand(), maul(offen))))
        teile = []
        for drehung in (0, 35, 90, 145):
            E.kamera_stellen(kam, drehung, 6, V(0, -0.07, 1.595), 0.52, (1200, 1200))
            a, m, g = aufnehmen(E.TMP, 3)
            gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 3, glut=g)
            teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
        reihen.append(np.concatenate(teile, axis=1))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), np.concatenate(reihen, axis=0))
