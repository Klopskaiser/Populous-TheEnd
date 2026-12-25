# -*- coding: utf-8 -*-
"""Werwoelfin, wilde Fassung (Einheit werwoelfin_wild): Extravariante neben wolf.py, seit 2026-12-23.

Referenz des Auftraggebers ist das Bild eines fast schwarzen Wolfs mit gefletschten Zaehnen. Statur,
Arme, Beine, Haende und Pfoten kommen aus wolf.py; neu sind Kopf, Hals mit Maehne, Rute, Fellzeichnung
und der bewegliche Unterkiefer (Knochen jaw).

Der Kopf ist kein Schlauch aus Ringen, sondern eine Volumenform: Abstandsfunktionen (Schaedel, Jochbein,
Schnauze, Kiefer ...) werden weich vereinigt, Maul und Augenhoehlen abgezogen und das Ergebnis als Netz
abgetastet (feld_netz). Orte im Kopf stehen im Kopfmass K: x zur Seite, f nach vorn (Nase), z hoch,
Ursprung am Hinterhauptgelenk; welt() rechnet sie um.

Farbe und Haarlaenge stehen je Punkt im Netz (Attribute "farbe" und "haar"): die Sheets zeichnen daraus
weiche Fellzeichnung statt flacher Farbflaechen, das 3D-Modell (menue.py) uebernimmt sie direkt.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import bein_natur
import rute_menue
import wolf

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# =============================================================================
# Farben (sRGB)
# =============================================================================

FARBEN = {
    'ww_schwarz': '#17161A',    # Lidrand, Lefzen, Ohrspitzen
    'ww_dunkel': '#2B292C',     # Gliedmassen, Ruecken, Gesicht
    'ww_grau': '#57555A',       # Grundton
    'ww_silber': '#9A9A9F',     # helle Grannen: Scheitel, Ruecken, Schnauzenruecken
    'ww_braun': '#5E4D41',      # Halskrause, Brust, Flanken
    'ww_sand': '#968370',       # Brustmitte, Backen
    'ww_kinn': '#C2BAB0',       # Lefzenrand, Kinn
    'ww_maul': '#3A1520',       # Rachen
    'ww_gaumen': '#4E2530',     # Zahnfleisch
    'ww_zunge': '#6B3049',
    'ww_zahn': '#E8DDC2',
    'ww_zahnhals': '#C2A97E',
    'ww_nase': '#1B1A1D',
    'ww_kralle': '#8B7D66',
    'ww_iris': '#FFD51F',
    'ww_iris_rand': '#D9940F',
    'ww_auge': '#120D0B',       # Pupille, Augenrand
    'ww_glanz': '#FFF6E4',
}

# =============================================================================
# Masse
# =============================================================================

KOPF_ORT = V(0.0, -0.040, 1.585)        # Hinterhauptgelenk; der Hals laeuft schraeg nach vorn dorthin
KOPF_NEIGUNG = math.radians(5)          # Schnauze leicht gesenkt
KOPF_MASS = 1.09
RASTER = 0.0018

# Oberkopf ab Stirn und Schnauze: (f, Oberkante z, Lefzenrand z, halbe Breite)
SCHNAUZE = [
    (0.050, 0.086, -0.042, 0.060), (0.090, 0.077, -0.040, 0.056), (0.115, 0.067, -0.036, 0.0505),
    (0.135, 0.057, -0.031, 0.0455), (0.160, 0.052, -0.027, 0.0425), (0.190, 0.049, -0.024, 0.0410),
    (0.212, 0.047, -0.021, 0.0395), (0.230, 0.043, -0.016, 0.0355), (0.243, 0.036, -0.009, 0.0275),
    (0.252, 0.026, 0.000, 0.0165),
]
SCHNAUZE_MASS = 0.90                    # Vorgabe 2026-12-23: Oberkiefer 10 % duenner (Hoehe und Breite) als im ersten Bau
SCHNAUZE_HOEHE = 0.855                  # danach noch einmal 5 % flacher, nur die Hoehe


def _duenner(f, oben, lippe, w):
    """Vom Auge (f = 0,095) zur Schnauze hin auslaufend; der Lefzenrand bleibt, damit das Maul weiter schliesst."""
    t = min(1.0, max(0.0, (f - 0.095) / 0.040))
    return f, lippe + (oben - lippe) * (1.0 - (1.0 - SCHNAUZE_HOEHE) * t), lippe, w * (1.0 - (1.0 - SCHNAUZE_MASS) * t)


SCHNAUZE = [_duenner(*r) for r in SCHNAUZE]
NASE_TIEFER = 0.0073                    # die Nase sinkt mit dem Nasenruecken
# Unterkiefer, geschlossen gedacht: (f, Oberkante z, Unterkante z, halbe Breite)
KIEFER = [
    (0.030, -0.020, -0.070, 0.050), (0.080, -0.034, -0.076, 0.0455), (0.120, -0.034, -0.074, 0.0390),
    (0.160, -0.029, -0.067, 0.0340), (0.195, -0.024, -0.059, 0.0310), (0.218, -0.019, -0.052, 0.0265),
    (0.232, -0.019, -0.040, 0.0160),
]
LEFZE = (-0.050, -0.020)                # Drehpunkt der Oberlippe (f, z)
GELENK = (0.040, -0.016)                # Kiefergelenk (f, z)
MAUL_AUF = math.radians(21)             # so weit steht das Maul in der Ruhe offen
AUGE_X, AUGE_Z = 0.0415, 0.0595         # Augenmitte (Hoehe vor der Neigung)
AUGE_MASS = 1.15                        # Vorgabe 2026-12-23: Augen 15 % groesser
AUGE_R = 0.0150 * AUGE_MASS
AUGE_HALB = (0.0150 * AUGE_MASS, 0.0068 * AUGE_MASS)            # Lidspalte: halbe Breite, halbe Hoehe
AUGE_SCHRAEG = math.radians(24)         # aeusserer Winkel hoeher
OHR_HOCH = 0.112
OHR_FUSS_Z = 0.078                      # sitzt mit dem hoeheren Scheitel 12 mm hoeher
# Vorgabe 2026-12-23: Hinterkopf groesser (Scheitel rund 2 cm hoeher, hinten voller); Gesicht unveraendert
HIRN_ORT, HIRN_R = (0, -0.008, 0.044), (0.076, 0.076, 0.065)
# Nackenfell unter dem Hinterkopf, wie KRAUSE
NACKEN = [(0.000, -0.066, 0.044, 0.000, -0.105, -0.012, 0.022), (0.030, -0.058, 0.030, 0.036, -0.098, -0.030, 0.022),
          (0.014, -0.066, 0.004, 0.017, -0.109, -0.050, 0.022), (0.050, -0.040, 0.012, 0.060, -0.078, -0.046, 0.021)]

HALS = [(0.022, 1.375, 0.112, 0.084), (0.012, 1.430, 0.092, 0.088), (-0.006, 1.485, 0.084, 0.089),
        (-0.026, 1.540, 0.073, 0.082), (-0.036, 1.590, 0.062, 0.068)]      # (y, z, rx, ry)
BAND_MITTE, BAND_NEIGUNG = V(0, -0.002, 1.478), math.radians(15)
RUTE = [(0.085, 0.985, 0.036), (0.150, 0.975, 0.052), (0.240, 0.930, 0.072), (0.330, 0.830, 0.086),
        (0.395, 0.700, 0.088), (0.425, 0.570, 0.074), (0.432, 0.470, 0.046), (0.428, 0.395, 0.010)]

_DREH = Matrix.Rotation(KOPF_NEIGUNG, 3, 'X')


def welt(x, f, z):
    """Kopfmass K -> Welt."""
    return KOPF_ORT + _DREH @ (V(x, -f, z) * KOPF_MASS)


def welt_richtung(x, f, z):
    return (_DREH @ V(x, -f, z)).normalized()


def kopfmass(pk):
    """Welt -> K, fuer Felder (n, 3)."""
    m = np.array(_DREH.transposed())
    p = (pk - np.array(KOPF_ORT)) @ m.T / KOPF_MASS
    return p[:, 0], -p[:, 1], p[:, 2]


def kiefer_auf(x, f, z, w=MAUL_AUF):
    """Punkt am geschlossenen Unterkiefer -> Lage bei offenem Maul."""
    df, dz = f - GELENK[0], z - GELENK[1]
    return x, GELENK[0] + df * math.cos(w) + dz * math.sin(w), GELENK[1] - df * math.sin(w) + dz * math.cos(w)


def tab(t, f, k):
    return np.interp(f, [r[0] for r in t], [r[k] for r in t])


# =============================================================================
# Abstandsfunktionen
# =============================================================================

def weich_min(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def weich_max(a, b, k):
    return -weich_min(-a, -b, k)


def ei(p, c, r, dreh=None):
    q = [p[i] - c[i] for i in range(3)]
    if dreh is not None:                    # Drehmatrix: lokale Achsen als Spalten
        q = [q[0] * dreh[0][i] + q[1] * dreh[1][i] + q[2] * dreh[2][i] for i in range(3)]
    k0 = np.sqrt((q[0] / r[0]) ** 2 + (q[1] / r[1]) ** 2 + (q[2] / r[2]) ** 2) + 1e-6
    k1 = np.sqrt((q[0] / r[0] ** 2) ** 2 + (q[1] / r[1] ** 2) ** 2 + (q[2] / r[2] ** 2) ** 2) + 1e-6
    return k0 * (k0 - 1) / k1


def kegel(p, a, b, ra, rb):
    """Strecke mit laufendem Radius."""
    ab = [b[i] - a[i] for i in range(3)]
    t = np.clip(sum((p[i] - a[i]) * ab[i] for i in range(3)) / sum(c * c for c in ab), 0, 1)
    return np.sqrt(sum((p[i] - a[i] - ab[i] * t) ** 2 for i in range(3))) - (ra + (rb - ra) * t)


def schlauch(x, f, z, t, eo, eu, mitte=0.45, enger=0.0, rand=0.004):
    """Schlauch laengs f nach Tabelle (f, oben, unten, halbe Breite); eo, eu = Exponent der Rundung
    oben und unten."""
    o, u, w = tab(t, f, 1) - enger, tab(t, f, 2) + enger, tab(t, f, 3) - enger
    m = u + (o - u) * mitte
    oben = z > m
    h = np.where(oben, o - m, m - u)
    e = np.where(oben, eo, eu)
    g = ((np.abs(x) / w) ** e + (np.abs(z - m) / h) ** e + 1e-9) ** (1 / e)
    d = (g - 1) * np.minimum(w, h)
    return weich_max(d, np.maximum(t[0][0] - f, f - t[-1][0]), rand)


def rauschen(x, y, z, saat=0):
    """Glattes Rauschen -1 .. 1 (Gitter 1)."""
    i = [np.floor(c).astype(np.int64) for c in (x, y, z)]
    u = [c - j for c, j in zip((x, y, z), i)]
    u = [c * c * (3 - 2 * c) for c in u]

    def h(a, b, c):
        n = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (saat * 2654435761)
        n = (n ^ (n >> 13)) * 1274126177 & 0x7fffffff
        return ((n ^ (n >> 16)) & 0xffff) / 32767.5 - 1.0
    aus = 0.0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                g = (u[0] if a else 1 - u[0]) * (u[1] if b else 1 - u[1]) * (u[2] if c else 1 - u[2])
                aus = aus + g * h(i[0] + a, i[1] + b, i[2] + c)
    return aus


def st(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# =============================================================================
# Netz aus einem Feld (Surface Nets)
# =============================================================================

def feld_netz(d, o, h):
    """d: Abstaende auf dem Gitter (nx, ny, nz), o: Ursprung, h: Weite -> Punkte, Vierecke."""
    ecken = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]
    drin = d < 0
    zahl = sum(drin[a:d.shape[0] - 1 + a, b:d.shape[1] - 1 + b, c:d.shape[2] - 1 + c].astype(np.int8) for a, b, c in ecken)
    zellen = np.nonzero((zahl > 0) & (zahl < 8))
    n = len(zellen[0])
    werte = {e: d[zellen[0] + e[0], zellen[1] + e[1], zellen[2] + e[2]] for e in ecken}
    summe, treffer = np.zeros((n, 3)), np.zeros(n)
    for a in ecken:
        for k in range(3):
            if a[k]:
                continue
            b = tuple(1 if j == k else a[j] for j in range(3))
            va, vb = werte[a], werte[b]
            m = (va < 0) != (vb < 0)
            t = np.where(m, va / np.where(m, va - vb, 1), 0)
            for j in range(3):
                summe[:, j] += np.where(m, a[j] + (t if j == k else 0), 0)
            treffer += m
    pk = (np.stack(zellen, axis=1) + summe / treffer[:, None]) * h + np.array(o)
    nr = np.full([s - 1 for s in d.shape], -1, dtype=np.int64)
    nr[zellen] = np.arange(n)
    vier = []
    for k in range(3):
        u, v = (k + 1) % 3, (k + 2) % 3
        vor = [slice(None)] * 3
        nach = [slice(None)] * 3
        vor[k], nach[k] = slice(0, -1), slice(1, None)
        a, b = drin[tuple(vor)], drin[tuple(nach)]
        wo = np.array(np.nonzero(a != b))
        gut = (wo[u] > 0) & (wo[v] > 0) & (wo[u] < d.shape[u] - 1) & (wo[v] < d.shape[v] - 1)
        wo = wo[:, gut]
        ist = a[tuple(wo)]
        q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = wo.copy()
            c[u] -= du
            c[v] -= dv
            q.append(nr[tuple(c)])
        q = np.stack(q, axis=1)
        q[~ist] = q[~ist][:, ::-1]
        vier.append(q)
    return pk, np.concatenate(vier)


def netz_objekt(name, pk, vier, mats):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in pk], [], [tuple(int(i) for i in q) for q in vier])
    me.update()
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    for m in mats:
        me.materials.append(E.material(m))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# =============================================================================
# Farbe und Haarlaenge je Punkt
# =============================================================================

def lin(name):
    return np.array(E.farbe(name))


def mische(a, b, t):
    return a + (b - a) * np.asarray(t)[:, None]


def punkte(ob):
    n = len(ob.data.vertices)
    co, no = np.empty(n * 3, dtype=np.float32), np.empty(n * 3, dtype=np.float32)
    ob.data.vertices.foreach_get('co', co)
    ob.data.vertices.foreach_get('normal', no)
    return co.reshape(-1, 3).astype(np.float64), no.reshape(-1, 3).astype(np.float64)


def faerben(ob, rgb, haar):
    me = ob.data
    n = len(me.vertices)
    rgb = np.clip(np.broadcast_to(rgb, (n, 3)), 0, 1)
    a = me.color_attributes.new(name='farbe', type='FLOAT_COLOR', domain='POINT')
    a.data.foreach_set('color', np.concatenate([rgb, np.ones((n, 1))], axis=1).astype(np.float32).ravel())
    me.color_attributes.active_color = a
    h = me.attributes.new(name='haar', type='FLOAT', domain='POINT')
    h.data.foreach_set('value', np.broadcast_to(np.asarray(haar, dtype=np.float32), (n,)).copy())


def faerben_nach_material(ob):
    """Einfarbige Teile: die Materialfarbe je Flaechenecke, damit der Farbdurchgang sie kennt."""
    me = ob.data
    a = me.color_attributes.new(name='farbe', type='FLOAT_COLOR', domain='CORNER')
    ton = [(*E.farbe(m.name), 1.0) for m in me.materials]
    for p in me.polygons:
        for i in p.loop_indices:
            a.data[i].color = ton[p.material_index]
    me.color_attributes.active_color = a


def straehnen(pk, laengs, quer=(95.0, 34.0), saat=1):
    """Feine und grobe Straehnen -1 .. 1; laengs = Einheitsvektor des Fellstrichs."""
    l = np.array(laengs, dtype=np.float64)
    l = l / np.linalg.norm(l)
    e = np.array([1.0, 0, 0]) if abs(l[0]) < 0.7 else np.array([0, 1.0, 0])
    a = np.cross(l, e)
    a /= np.linalg.norm(a)
    b = np.cross(l, a)
    s, t, w = pk @ a, pk @ b, pk @ l
    return 0.6 * rauschen(s * quer[0], t * quer[0], w * quer[0] * 0.20, saat) + 0.6 * rauschen(s * quer[1], t * quer[1], w * quer[1] * 0.30, saat + 1)


# =============================================================================
# Kopf
# =============================================================================

def _drehung(spalten):
    return [[spalten[j][i] for j in range(3)] for i in range(3)]


def augen_achsen(s):
    """Blickrichtung, Laengsachse der Lidspalte (nach aussen), Hochachse; im Kopfmass."""
    n = V(0.68 * s, 0.72, 0.13).normalized()
    u = V(0, 0, 1).cross(n)
    u = (u if u.x * s > 0 else -u).normalized()
    v = n.cross(u)
    v = v if v.z > 0 else -v
    c, si = math.cos(AUGE_SCHRAEG), math.sin(AUGE_SCHRAEG)
    return n, u * c + v * si, v * c - u * si


def _grundform(p):
    """Schaedel und Schnauze ohne Augen, Maul und Fell."""
    x, f, z = p
    ax = np.abs(x)
    q = (ax, f, z)
    d = ei(p, (0, 0.012, 0.026), (0.074, 0.080, 0.066))                                 # Hirnschaedel
    d = weich_min(d, ei(p, HIRN_ORT, HIRN_R), 0.014)                                    # Scheitel und Hinterkopf
    d = weich_min(d, ei(p, (0, 0.054, 0.038), (0.060, 0.066, 0.054)), 0.034)             # Stirn
    d = weich_min(d, schlauch(x, f, z, SCHNAUZE, 2.3, 3.4), 0.020)
    d = weich_min(d, ei(q, (0.056, 0.056, 0.004), (0.028, 0.056, 0.024)), 0.022)         # Jochbein
    d = weich_min(d, ei(q, (0.052, 0.022, -0.030), (0.034, 0.046, 0.044)), 0.028)        # Kaumuskel
    d = weich_min(d, kegel(q, (0.022, 0.096, 0.0700), (0.050, 0.068, 0.0755), 0.0030, 0.0035), 0.022)   # Braue, nur angedeutet
    d = weich_max(d, -ei(p, (0, 0.088, 0.096), (0.007, 0.040, 0.012)), 0.016)            # Stirnfurche
    # hochgezogene Schnauze: Wuelste neben dem Nasenruecken
    for f0, z0, r in ((0.146, 0.026, 0.0070), (0.166, 0.026, 0.0066), (0.186, 0.025, 0.0060)):
        d = weich_min(d, kegel(q, (0.025 * SCHNAUZE_MASS, f0 + 0.008, z0 + 0.004), (0.0375 * SCHNAUZE_MASS, f0 - 0.006, z0 - 0.017), r * 0.7, r), 0.008)
    return d


def _oberflaeche(x, z):
    """f, bei dem die Grundform von vorn getroffen wird."""
    f = np.linspace(0.20, 0.0, 800)
    d = _grundform((np.full_like(f, x), f, np.full_like(f, z)))
    return float(f[np.nonzero(d < 0)[0][0]])


def augen_mitte(s):
    n = augen_achsen(s)[0]
    f = _oberflaeche(AUGE_X, AUGE_Z)
    return V(AUGE_X * s, f, AUGE_Z) - n * (AUGE_R - 0.0010)


def _kieferform(p):
    x, f, z = p
    d = schlauch(x, f, z, KIEFER, 3.2, 2.2, mitte=0.62)
    return weich_min(d, ei(p, (0, 0.214, -0.037), (0.022, 0.018, 0.014)), 0.010)         # Kinn


def _kiefer_zu(p):
    """Offene Lage -> geschlossen gedachter Unterkiefer."""
    x, f, z = p
    df, dz = f - GELENK[0], z - GELENK[1]
    c, s = math.cos(MAUL_AUF), math.sin(MAUL_AUF)
    return x, GELENK[0] + df * c - dz * s, GELENK[1] + df * s + dz * c


def _maulraum(p):
    """Was aus Schnauze und Kiefer herausgenommen wird."""
    x, f, z = p
    lippe, w = tab(SCHNAUZE, f, 2), tab(SCHNAUZE, f, 3)
    oben = np.maximum(np.maximum(np.abs(x) - (w - 0.0062), np.abs(z - (lippe - 0.004)) - 0.0150), np.maximum(0.078 - f, f - 0.2360))
    j = _kiefer_zu(p)
    kante, wk = tab(KIEFER, j[1], 1), tab(KIEFER, j[1], 3)
    unten = np.maximum(np.maximum(np.abs(x) - (wk - 0.0055), np.abs(j[2] - (kante + 0.004)) - 0.0140), np.maximum(0.078 - j[1], j[1] - 0.2210))
    # Keil zwischen den Kiefern, vom Mundwinkel nach vorn offen
    winkel = np.arctan2(-(z - GELENK[1]), f - GELENK[0])
    r = np.hypot(f - GELENK[0], z - GELENK[1])
    keil = np.maximum(np.maximum((-winkel + 0.03) * r, (winkel - MAUL_AUF - 0.03) * r), np.maximum(np.abs(x) - 0.030, 0.070 - f))
    d = weich_min(weich_min(oben, unten, 0.004), keil, 0.006)
    return weich_min(d, ei(p, (0, 0.070, -0.036), (0.026, 0.034, 0.018)), 0.008)         # Rachen


def _ohr(p, s):
    """Schale: Dreieck mit runder Spitze, nach vorn aussen offen. Liefert Abstand, Hoehe t, Innenseite."""
    fuss = (0.058 * s, 0.002, OHR_FUSS_Z)
    a = V(0.50 * s, -0.10, 0.86).normalized()
    n = V(0.36 * s, 0.93, 0.0)
    n = (n - a * n.dot(a)).normalized()
    w = a.cross(n)
    q = [p[i] - fuss[i] for i in range(3)]
    t = sum(q[i] * a[i] for i in range(3)) / OHR_HOCH
    u = sum(q[i] * w[i] for i in range(3))
    k = sum(q[i] * n[i] for i in range(3))
    halb = np.interp(t, (-0.30, 0.0, 0.25, 0.50, 0.72, 0.88, 0.97, 1.02), (0.034, 0.041, 0.041, 0.033, 0.0225, 0.0125, 0.0055, 0.0005))
    r = np.clip(np.abs(u) / np.maximum(halb, 1e-4), 0, 1.4)
    schale = k + halb * 0.62 * (1 - r * r)                # Mulde nach hinten
    stark = 0.0042 - 0.0016 * np.clip(t, 0, 1)
    d = weich_max(np.abs(schale) - stark, (np.abs(u) - halb) * 0.86, 0.004)
    d = np.maximum(d, (-0.30 - t) * OHR_HOCH)
    return d, t, schale


# Halskrause an den Backen: (Fuss x, f, z, Spitze x, f, z, Radius), je Seite
KRAUSE = [
    (0.058, -0.004, 0.056, 0.080, -0.040, 0.036, 0.024),
    (0.062, -0.016, 0.034, 0.080, -0.060, 0.018, 0.020), (0.064, -0.004, 0.018, 0.090, -0.050, -0.002, 0.021),
    (0.066, 0.004, 0.002, 0.096, -0.038, -0.024, 0.021), (0.066, 0.010, -0.014, 0.097, -0.028, -0.046, 0.021),
    (0.063, 0.014, -0.030, 0.092, -0.020, -0.068, 0.020), (0.057, 0.016, -0.044, 0.082, -0.014, -0.088, 0.019),
    (0.046, 0.016, -0.056, 0.066, -0.012, -0.104, 0.019), (0.032, 0.016, -0.064, 0.046, -0.012, -0.114, 0.018),
    (0.014, 0.014, -0.066, 0.020, -0.016, -0.120, 0.018),
]


def _pelzig(x, f, z):
    """0 = kurzhaarig (Schnauze, Gesicht), 1 = lang (Krause, Nacken)."""
    return st(0.085, 0.000, f) * st(0.10, 0.06, z)


def kopf_feld(p):
    x, f, z = p
    q = (np.abs(x), f, z)
    d = _grundform(p)
    j = _kiefer_zu(p)
    d = weich_min(d, _kieferform(j), 0.007)
    d = weich_min(d, ei(q, (0.042, 0.082, -0.040), (0.011, 0.026, 0.028)), 0.012)        # Backe am Mundwinkel
    d = weich_min(d, kegel(p, (0, -0.010, 0.000), (0, -0.040, -0.075), 0.066, 0.070), 0.030)     # Halsansatz
    d = weich_min(d, kegel(p, (0, -0.040, 0.034), (0, -0.056, -0.034), 0.053, 0.060), 0.030)     # Nacken
    krause = None
    for k in KRAUSE + NACKEN:
        c = kegel(q, k[:3], k[3:6], k[6], 0.003)
        krause = c if krause is None else weich_min(krause, c, 0.010)
    d = weich_min(d, krause, 0.018)
    # Fellstruktur: Straehnen laengs des Strichs (nach hinten unten)
    pk = np.stack([c.ravel() for c in (x, f, z)], axis=1)
    nah = np.abs(d.ravel()) < 0.012
    s = np.zeros(len(pk))
    s[nah] = straehnen(pk[nah], (0.0, -0.80, -0.60), (120.0, 52.0), 3)
    d = d - s.reshape(d.shape) * (0.0004 + 0.0030 * _pelzig(x, f, z))
    for seite in (1, -1):
        d = weich_min(d, _ohr(p, seite)[0], 0.007)
    # Augen: Augapfelhuelle als Lid, darin die Lidspalte
    for seite in (1, -1):
        n, u, v = augen_achsen(seite)
        m = augen_mitte(seite)
        r = [p[i] - m[i] for i in range(3)]
        tief = np.sqrt(r[0] ** 2 + r[1] ** 2 + r[2] ** 2)
        lu, lv, ln = (sum(r[i] * a[i] for i in range(3)) for a in (u, v, n))
        d = weich_min(d, tief - (AUGE_R + 0.0026), 0.007)
        # Mandel: oben flach (finster), unten gewoelbt; innen spitz auslaufend
        hu, hv = AUGE_HALB
        g = np.clip(1 - (lu / hu) ** 2, 0, None)
        spalt = np.maximum(np.maximum(lv - hv * 0.72 * g, -lv - hv * g), np.maximum(np.abs(lu) - hu, 0.004 - ln))
        d = weich_max(d, -np.maximum(spalt, tief - 0.030), 0.0012)
        d = weich_max(d, -(tief - AUGE_R + 0.0006), 0.0008)
    return weich_max(d, -_maulraum(p), 0.0030)


def kopf_bauen():
    lo, hi = np.array([-0.150, -0.150, -0.165]), np.array([0.150, 0.275, 0.200])
    achsen = [np.arange(a, b, RASTER, dtype=np.float32) for a, b in zip(lo, hi)]
    p = np.meshgrid(*achsen, indexing='ij')
    d = kopf_feld(p)
    pk, vier = feld_netz(d, lo, RASTER)
    # kleine lose Inseln weg: nur die groesste behalten
    ob = netz_objekt('Kopf', np.array([welt(*q) for q in pk]), vier[:, ::-1], ['pelz'])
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
    g = ob.modifiers.new('glatt', 'SMOOTH')
    g.factor, g.iterations = 0.4, 2
    E.anwenden(ob)
    E.log('  Kopf: %d Punkte, %d Flaechen, %d Inseln' % (len(ob.data.vertices), len(ob.data.polygons), len(inseln)))
    kopf_faerben(ob)
    kopf_gewichte(ob)
    return ob


def kopf_faerben(ob):
    pk, no = punkte(ob)
    x, f, z = kopfmass(pk)
    p = (x, f, z)
    ax = np.abs(x)
    n = len(x)
    t = {k: lin('ww_' + k) for k in ('schwarz', 'dunkel', 'grau', 'silber', 'braun', 'sand', 'kinn', 'maul', 'gaumen')}
    strich = straehnen(pk, (0.0, 0.80, -0.60), (300.0, 90.0), 5)
    fleck = rauschen(x * 26, f * 26, z * 26, 9)
    c = np.tile(t['dunkel'], (n, 1))
    # helle Grannen auf dem Scheitel, Nasenruecken grau, Backen und Krause braun
    c = mische(c, t['silber'], 0.50 * st(0.062, 0.112, z + 0.25 * np.maximum(0.03 - ax, 0)) * st(0.118, 0.040, f) * st(-0.6, 0.9, strich))
    c = mische(c, t['silber'], 0.50 * st(0.026, 0.042, z) * st(0.128, 0.160, f) * st(0.030, 0.012, ax) * st(-0.6, 0.6, strich))
    # vom Nasenruecken zwischen den Augen hindurch auf die Stirn: sonst liest sich das Grau als Kappe ueber einer Maske
    c = mische(c, t['silber'], 0.42 * st(0.030, 0.008, ax) * st(0.046, 0.060, z) * st(0.040, 0.070, f) * st(-0.7, 0.8, strich))
    c = mische(c, t['grau'], 0.45 * st(0.066, 0.078, z) * st(0.040, 0.060, f) * st(0.060, 0.040, ax) * st(-0.8, 0.8, strich))
    wange = st(0.045, 0.062, ax) * st(0.030, 0.000, z) * st(0.095, 0.050, f)
    c = mische(c, t['braun'], 0.70 * wange * st(-1.2, 0.3, strich))
    c = mische(c, t['sand'], 0.35 * wange * st(-0.2, 0.9, strich))
    kehle = st(-0.030, -0.075, z) * st(0.075, 0.030, f)
    c = mische(c, t['braun'], 0.70 * kehle)
    # Schnauze: Seiten grau, zum Lefzenrand und Kinn hell
    lippe = tab(SCHNAUZE, f, 2)
    vorn = st(0.105, 0.150, f)
    c = mische(c, t['grau'], 0.65 * vorn * st(0.034, 0.010, z - lippe * 0.0))
    c = mische(c, t['kinn'], 0.80 * vorn * st(0.020, 0.004, z - lippe) * st(-0.9, 0.4, strich))
    j = _kiefer_zu(p)
    unten = (_kieferform(j) < 0.006) & (j[1] > 0.09)
    c = mische(c, t['kinn'], np.where(unten, 0.72 * st(0.10, 0.17, j[1]), 0.0))
    c *= (1.0 + 0.30 * strich * _hell(c))[:, None]
    # Ohren: aussen dunkel, innen braungrau mit hellem Haar an der Wurzel, Rand schwarz
    haar = 0.05 + 0.13 * st(0.110, 0.040, f) + 0.42 * _pelzig(x, f, z) * st(0.040, 0.075, ax + 0.4 * np.abs(np.minimum(z, 0)))
    haar = np.where(f > 0.125, 0.045, haar)
    for s in (1, -1):
        d, hoch, schale = _ohr(p, s)
        am = (d < 0.004) & (hoch > 0.12)
        innen = am & (schale > 0) & ((no @ np.array(welt_richtung(0.36 * s, 0.93, 0.0))) > 0.0)
        ton = mische(np.tile(t['dunkel'], (n, 1)), t['schwarz'], st(0.35, 0.9, hoch))
        c = np.where(am[:, None], ton, c)
        c = np.where(innen[:, None], mische(np.tile(t['schwarz'] * 1.2, (n, 1)), t['braun'], 0.60 * st(0.80, 0.10, hoch)), c)
        haar = np.where(am, 0.10, haar)
        haar = np.where(innen, 0.06 + 0.22 * st(0.55, 0.15, hoch), haar)
    # Lidrand schwarz, Traenenstrich zur Nase
    for s in (1, -1):
        a, u, v = augen_achsen(s)
        m = augen_mitte(s)
        r = np.stack([x - m.x, f - m.y, z - m.z], axis=1)
        lu, lv, ln = r @ np.array(u), r @ np.array(v), r @ np.array(a)
        weit = np.sqrt((lu / (AUGE_HALB[0] * 1.30)) ** 2 + (lv / (AUGE_HALB[1] * 1.75)) ** 2)
        nah = (ln > 0) * st(1.35, 0.95, weit)
        c = mische(c, t['schwarz'], nah)
        c = mische(c, t['schwarz'], 0.8 * (ln > -0.004) * st(0.006, 0.002, np.abs(lv + 0.16 * (lu + AUGE_HALB[0]))) * st(-0.034, -0.026, lu) * st(-0.010, -0.016, lu))
        haar = np.where((ln > 0) & (weit < 1.9), 0.012, haar)
    # Lefzen schwarz, Maul innen
    maul = _maulraum(p)
    rand = st(0.0100, 0.0045, maul)
    c = mische(c, t['schwarz'], rand)
    haar = np.where(maul < 0.0050, 0.0, haar)
    rachen = maul < 0.0010
    c = np.where(rachen[:, None], mische(np.tile(t['gaumen'], (n, 1)), t['maul'] * 0.5, st(0.185, 0.090, f)), c)
    faerben(ob, c, haar)


def _hell(c):
    return np.clip(c.mean(axis=1) / 0.12, 0.35, 1.0)


def kopf_gewichte(ob):
    """Unterkiefer an jaw, Oberkopf an head; am Mundwinkel und an der Backe weich."""
    pk, _ = punkte(ob)
    x, f, z = kopfmass(pk)
    w = np.arctan2(-(z - GELENK[1]), f - GELENK[0])
    vorn = st(-0.004, 0.034, f - GELENK[0])
    g = st(MAUL_AUF * 0.18, MAUL_AUF * 0.88, w) * vorn
    # Oberlippe: vom Lefzenrand nach oben auslaufend, nicht an Gaumen und Nase
    rand = tab(SCHNAUZE, f, 2)
    aussen = np.maximum(st(0.62, 0.86, np.abs(x) / tab(SCHNAUZE, f, 3)), st(0.232, 0.240, f))
    l = (1 - g) * st(0.066, 0.104, f) * st(0.046, 0.012, z - rand) * aussen * (w < MAUL_AUF * 0.5)
    l = l * (1 - (0.38 + 0.18 * st(0.018, 0.006, np.abs(x))) * st(0.170, 0.235, f))            # vorn weniger: dort ist der Hebel laenger
    gk, gj, gl = (ob.vertex_groups.new(name=k) for k in ('head', 'jaw', 'lefze'))
    for i, a in enumerate(g):
        if l[i] > 0.001:
            gl.add([i], float(l[i]), 'REPLACE')
        if 1 - a - l[i] > 0.001:
            gk.add([i], float(1 - a - l[i]), 'REPLACE')
        if a > 0.001:
            gj.add([i], float(a), 'REPLACE')


# =============================================================================
# Augen, Nase, Zaehne, Zunge
# =============================================================================

def augen_bauen():
    """Augapfel aus Ringen um die Blickachse: Pupille, Iris, dunkler Rand; dazu ein Lichtpunkt."""
    mats = ['ww_auge', 'ww_iris', 'ww_iris_rand', 'ww_glanz']
    bm = bmesh.new()
    ringe = (0, 11, 13, 25, 34, 40, 60, 95)
    ton = (0, 0, 1, 1, 2, 0, 0)
    for s in (1, -1):
        n, u, v = augen_achsen(s)
        m = augen_mitte(s)
        blick = (n + V(-0.24 * s, 0.10, -0.06)).normalized()             # schaut nach vorn statt nach aussen
        a = (u - blick * u.dot(blick)).normalized()
        b = blick.cross(a)
        reihen = []
        for g in ringe:
            w = math.radians(g)
            reihen.append([bm.verts.new(welt(*(m + (blick * math.cos(w) + (a * math.cos(t) + b * math.sin(t)) * math.sin(w)) * AUGE_R)))
                           for t in (2 * math.pi * k / 20 for k in range(20))] if g else
                          [bm.verts.new(welt(*(m + blick * AUGE_R)))])
        for k in range(20):
            bm.faces.new((reihen[0][0], reihen[1][k], reihen[1][(k + 1) % 20])).material_index = 0
        for i in range(1, len(ringe) - 1):
            for k in range(20):
                bm.faces.new((reihen[i][k], reihen[i + 1][k], reihen[i + 1][(k + 1) % 20], reihen[i][(k + 1) % 20])).material_index = ton[i]
        for fl in bm.faces:
            fl.smooth = True
        E.kugel(bm, welt(*(m + blick * (AUGE_R - 0.0004) + (v * 0.0030 - a * 0.0032) * AUGE_MASS)), (0.0013 * AUGE_MASS,) * 3, seg=6, mat=3)
    return E.objekt('Augen', bm, mats)


def nase_bauen():
    """Nasenspiegel mit Nasenloechern, eigenes feines Feld."""
    h = 0.0011
    lo, hi = np.array([-0.030, 0.222, -0.006]), np.array([0.030, 0.284, 0.052])
    p = np.meshgrid(*[np.arange(a, b, h, dtype=np.float32) for a, b in zip(lo, hi)], indexing='ij')
    x, f, z = p = (p[0], p[1] + 0.0065, p[2] - 0.0050)
    q = (np.abs(x), f, z)
    d = ei(p, (0, 0.247, 0.026), (0.0215, 0.0200, 0.0155))
    d = weich_min(d, ei(q, (0.0125, 0.250, 0.0215), (0.0105, 0.0150, 0.0110)), 0.006)    # Nasenfluegel
    d = weich_min(d, kegel(p, (0, 0.258, 0.018), (0, 0.255, 0.004), 0.0060, 0.0040), 0.005)      # Steg zur Lefze
    d = weich_max(d, -ei(q, (0.0085, 0.2670, 0.0215), (0.0046, 0.0075, 0.0050)), 0.0020)
    d = weich_max(d, -kegel(q, (0.0110, 0.2640, 0.0200), (0.0210, 0.2540, 0.0155), 0.0022, 0.0014), 0.0016)
    d = weich_max(d, -kegel(p, (0, 0.2695, 0.030), (0, 0.2660, 0.000), 0.0012, 0.0012), 0.0018)
    pk, vier = feld_netz(d, lo, h)
    ob = netz_objekt('Nase', np.array([welt(k[0], k[1], k[2] - NASE_TIEFER) for k in pk]), vier[:, ::-1], ['ww_nase'])
    m = ob.modifiers.new('duenn', 'DECIMATE')
    m.ratio = 0.35
    return E.anwenden(ob)


def zahn(bm, ort, fuss, lang, breit, dick, neig_f=0.0, neig_x=0.0, ab=-1, haken=0.0, seg=8):
    """Ein Zahn: Kegel von fuss = (x, f, z) um lang nach unten (ab = -1) oder oben (+1). breit laengs f,
    dick quer; haken biegt die Spitze nach hinten. ort rechnet Kopfmass -> Welt."""
    ringe = []
    for t, r in ((-0.35, 0.86), (0.0, 1.0), (0.30, 0.86), (0.60, 0.58), (0.85, 0.27), (1.0, 0.04)):
        mx = fuss[0] + neig_x * t * lang
        mf = fuss[1] + (neig_f * t - haken * t * t) * lang
        mz = fuss[2] + ab * t * lang
        ringe.append([ort(mx + dick * r * math.cos(2 * math.pi * k / seg), mf + breit * r * math.sin(2 * math.pi * k / seg), mz) for k in range(seg)])
    E.loft(bm, ringe[:2], deckel=(True, False), mat=1)
    E.loft(bm, ringe[1:], deckel=(False, True), mat=0)


def gebiss_bauen():
    """Ober- und Unterkieferzaehne, Zahnfleisch, Zunge. Liefert (oben, unten)."""
    mats = ['ww_zahn', 'ww_zahnhals', 'ww_gaumen', 'ww_zunge']

    def oben_z(f):
        return float(tab(SCHNAUZE, f, 2)) + 0.0030

    def unten_z(f):
        return float(tab(KIEFER, f, 1)) - 0.0030

    bm = bmesh.new()
    for s in (1, -1):
        for x, f, l, b in ((0.0032, 0.2375, 0.0095, 0.0030), (0.0098, 0.2355, 0.0105, 0.0033), (0.0165, 0.2305, 0.0125, 0.0038)):
            zahn(bm, welt, (x * s, f, oben_z(f) + 0.001), l, b, 0.0033, haken=0.15)
        zahn(bm, welt, (0.0282 * s, 0.2130, oben_z(0.213) + 0.002), 0.0340, 0.0072, 0.0058, neig_f=0.16, neig_x=0.05 * s, haken=0.34, seg=10)
        for f, l, b in ((0.2020, 0.0095, 0.0050), (0.1850, 0.0125, 0.0066), (0.1665, 0.0130, 0.0078), (0.1455, 0.0150, 0.0098), (0.1240, 0.0110, 0.0080)):
            zahn(bm, welt, ((float(tab(SCHNAUZE, f, 3)) - 0.0090) * s, f, oben_z(f)), l, b, 0.0036, haken=0.12)
        bogen = [(0.0, 0.2360), (0.0105, 0.2345), (0.0180, 0.2290), (0.0230, 0.2165)] + [(float(tab(SCHNAUZE, f, 3)) - 0.0085, f) for f in (0.202, 0.175, 0.145, 0.112)]
        E.glied(bm, [welt(x * s, f, oben_z(f) + 0.0040) for x, f in bogen], [(0.0046, 0.0056)] * len(bogen), _DREH @ Z, seg=8, mat=2)
    oben = E.objekt('Zaehne_oben', bm, mats)

    def ort(x, f, z):
        return welt(*kiefer_auf(x, f, z))

    bm = bmesh.new()
    for s in (1, -1):
        for x, f, l, b in ((0.0027, 0.2215, 0.0080, 0.0026), (0.0082, 0.2205, 0.0088, 0.0029), (0.0137, 0.2175, 0.0098, 0.0032)):
            zahn(bm, ort, (x * s, f, unten_z(f) - 0.001), l, b, 0.0029, ab=1, haken=0.10)
        zahn(bm, ort, (0.0205 * s, 0.2070, unten_z(0.207) - 0.002), 0.0265, 0.0064, 0.0052, neig_f=0.10, neig_x=0.16 * s, ab=1, haken=0.36, seg=10)
        for f, l, b in ((0.1930, 0.0080, 0.0046), (0.1770, 0.0110, 0.0060), (0.1600, 0.0130, 0.0070), (0.1400, 0.0145, 0.0096), (0.1190, 0.0110, 0.0078)):
            zahn(bm, ort, ((float(tab(KIEFER, f, 3)) - 0.0080) * s, f, unten_z(f)), l, b, 0.0033, ab=1, haken=0.10)
        bogen = [(0.0, 0.2195), (0.0090, 0.2185), (0.0165, 0.2140), (0.0205, 0.2050)] + [(float(tab(KIEFER, f, 3)) - 0.0078, f) for f in (0.193, 0.165, 0.135, 0.105)]
        E.glied(bm, [ort(x * s, f, unten_z(f) - 0.0038) for x, f in bogen], [(0.0042, 0.0052)] * len(bogen), _DREH @ Z, seg=8, mat=2)
    # Zunge: liegt im Unterkiefer, vorn gerundet, Mittelfurche
    ringe = []
    for f, w, h, z in ((0.085, 0.022, 0.010, -0.040), (0.110, 0.023, 0.010, -0.034), (0.140, 0.0215, 0.008, -0.031), (0.168, 0.0190, 0.0065, -0.0270),
                       (0.188, 0.0165, 0.0052, -0.0230), (0.201, 0.0115, 0.0036, -0.0210), (0.207, 0.0040, 0.0014, -0.0205)):
        ring = []
        for k in range(16):
            a = 2 * math.pi * k / 16
            hoch = math.sin(a) * h
            if hoch > 0:
                hoch -= 0.0024 * math.exp(-(math.cos(a) / 0.28) ** 2) * min(1.0, h / 0.006)
            ring.append(ort(w * math.cos(a), f, z + hoch))
        ringe.append(ring)
    E.loft(bm, ringe, mat=3)
    return oben, E.objekt('Zaehne_unten', bm, mats)


# =============================================================================
# Rumpf, Hals, Rute
# =============================================================================

def rute_punkt(t):
    i = min(int(t), len(RUTE) - 2)
    k = t - i
    a, b = RUTE[i], RUTE[i + 1]
    c = V(0, a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
    return c, V(0, b[0] - a[0], b[1] - a[1]).normalized(), a[2] + (b[2] - a[2]) * k


def muskeln(bm):
    """Kraeftiger als die Werwoelfin (Vorgabe 2026-12-23): Schulterkappen, Bizeps, Trizeps, Unterarm, breiter
    Rueckenmuskel, Schenkel, Waden. Brust, Schulterblaetter, Rueckenstrecker und Bauch macht formen()."""
    for s in (1, -1):
        schulter, ellbogen, hand, d, f = wolf.arm_punkte(s)
        oben = V(math.sin(wolf.ARM_WINKEL) * s, 0.0, math.cos(wolf.ARM_WINKEL))
        am_arm, am_unterarm = Matrix((oben, Y, d)).transposed(), Matrix((oben, Y, f)).transposed()
        E.kugel(bm, schulter + d * 0.040 + oben * 0.014, (0.053, 0.062, 0.078), am_arm)                       # Schulterkappe
        E.kugel(bm, schulter + d * 0.150 - Y * 0.028 + oben * 0.004, (0.041, 0.042, 0.074), am_arm)           # Bizeps
        E.kugel(bm, schulter + d * 0.130 + Y * 0.030, (0.042, 0.042, 0.088), am_arm)                          # Trizeps
        E.kugel(bm, ellbogen + f * 0.066 + oben * 0.018, (0.044, 0.048, 0.074), am_unterarm)                  # Unterarm
        E.kugel(bm, ellbogen + f * 0.060 - Y * 0.014, (0.042, 0.042, 0.068), am_unterarm)
        # breiter Rueckenmuskel von der Achsel zur Taille
        E.glied(bm, [V(0.120 * s, 0.024, 1.350), V(0.112 * s, 0.026, 1.275), V(0.090 * s, 0.026, 1.190), V(0.070 * s, 0.026, 1.110)],
                [(0.036, 0.046), (0.032, 0.048), (0.027, 0.042), (0.018, 0.026)], Y, seg=12)


# Brust, Schulterblaetter, Rueckenstrecker und Bauch liegen seit 2026-12-25 als weiches Relief auf dem fertigen Netz; vorher
# waren es verschmolzene Kugeln, die mit einer Bruchkante aufsassen (Brust wie angesetzt, Ruecken wie gepolstert).
BUSEN = dict(hoch=0.054, x=0.074, z=1.300, innen=0.071, aussen=0.074, oben=0.096, unten=0.061, aus=0.16, sinken=0.03)     # Meter
SCHULTERBLATT, STRECKER, RINNE, BAUCH = 0.0105, 0.0035, 0.0045, 0.0048


def _nachbarn(ob):
    e = np.empty(len(ob.data.edges) * 2, dtype=np.int64)
    ob.data.edges.foreach_get('vertices', e)
    return e.reshape(-1, 2)


def _glaetten(pk, kanten, maske, runden, volumen=True):
    """Glaettet, wo maske > 0. volumen: jede zweite Runde wieder hinaus (Taubin), sonst fuellen sich Kerben auf."""
    n = len(pk)
    zahl = np.maximum(np.bincount(kanten.ravel(), minlength=n), 1)[:, None]
    for i in range(runden):
        for f in (0.60, -0.62) if volumen else (0.60,):
            summe = np.stack([np.bincount(kanten[:, 0], pk[kanten[:, 1], k], n) + np.bincount(kanten[:, 1], pk[kanten[:, 0], k], n) for k in range(3)], axis=1)
            pk = pk + f * maske[:, None] * (summe / zahl - pk)
    return pk


def _setzen(ob, pk):
    ob.data.vertices.foreach_set('co', pk.astype(np.float32).ravel())
    ob.data.update()


def busen_hoehe(ax, z):
    """Tropfen: vom Schluesselbein her flach auslaufend, unten voll, am Rand ohne Kante. 0 .. 1"""
    b = BUSEN
    w = (z - b['z']) / np.where(z > b['z'], b['oben'], b['unten'])
    x = b['x'] - 0.010 * np.clip(w, 0, 1)                           # nach oben hin etwas zur Mitte
    r = np.sqrt(((ax - x) / np.where(ax > x, b['aussen'], b['innen'])) ** 2 + w ** 2)
    return np.clip(1.0 - r * r, 0.0, 1.0) ** 1.30


def formen(ob):
    """Weiche Formen auf dem verschmolzenen Rumpf, vor den Gewichten."""
    import frau                         # erst hier: frau.py importiert dieses Modul
    pk, _ = punkte(ob)
    kanten = _nachbarn(ob)
    x, y, z = pk.T
    ax, s = np.abs(x), np.sign(x)
    S = wolf.SCHULTER
    rumpf = st(0.215, 0.165, ax)
    hinten, vorne = st(-0.010, 0.030, y), st(0.000, -0.030, y)
    # Uebergaenge: Ruecken, Brustkorb vorn, Ansatz des Arms, Unterkante des Gesaesses
    ruecken = rumpf * hinten * st(0.97, 1.03, z) * st(1.43, 1.38, z) * (1 - st(0.070, 0.045, ax) * st(1.27, 1.31, z))     # ohne die Nackenmaehne
    front = rumpf * vorne * st(1.00, 1.06, z) * st(1.37, 1.32, z)
    ansatz = st(0.125, 0.065, np.sqrt((ax - S.x + 0.015) ** 2 + (y - S.y) ** 2 + (z - S.z) ** 2))
    pk = _glaetten(pk, kanten, np.maximum(np.maximum(ruecken, front), ansatz), 28)
    pk = _glaetten(pk, kanten, np.maximum(ruecken, 0.35 * ansatz), 16, volumen=False)
    falte = st(0.735, 0.775, z) * st(1.060, 1.000, z) * st(-0.030, 0.020, y) * (1 - 0.65 * st(0.045, 0.030, np.abs(z - 0.905))) * (ax < 0.24)
    falte *= st(0.035, 0.065, ax)                                   # die Rutenwurzel bleibt
    leiste = st(0.79, 0.84, z) * st(0.99, 0.93, z) * vorne * (ax < 0.24)
    pk = _glaetten(pk, kanten, np.maximum(falte, 0.6 * leiste), 44, volumen=False)
    _setzen(ob, pk)

    pk, no = punkte(ob)
    x, y, z = pk.T
    ax = np.abs(x)
    hinten, vorne = st(0.10, 0.55, no[:, 1]) * rumpf, st(0.10, 0.50, -no[:, 1]) * rumpf
    glocke, strecke = frau._glocke, frau._strecke
    # Ruecken: Schulterblatt, Rueckenstrecker neben der Wirbelrinne (Vorbild frau.rumpf_feld)
    blatt = frau._dreieck(ax, z, [(0.050, 1.368), (0.066, 1.248), (0.138, 1.372)])
    hoch = SCHULTERBLATT * st(-0.024, 0.024, blatt)
    kreuz = st(1.30, 1.14, z)
    laengs = st(0.96, 1.04, z) * st(1.42, 1.34, z)
    hoch = hoch + laengs * (STRECKER * (0.35 + 0.65 * kreuz) * glocke(ax - 0.036, 0.020) - RINNE * (0.7 + 0.5 * kreuz) * glocke(ax, 0.015))
    weg = no * (hinten * hoch)[:, None]
    # Bauch: Mittellinie und Seiten, die Querrillen nur angedeutet
    hoehe = st(0.98, 1.04, z) * st(1.215, 1.165, z)
    quer = sum(glocke(z - q, 0.010) for q in (1.160, 1.106))
    weg += no * (vorne * hoehe * BAUCH * (0.7 * glocke(ax - 0.032, 0.020) - glocke(ax, 0.010) - 0.8 * glocke(ax - 0.066, 0.016) - 0.45 * quer * st(0.060, 0.040, ax)))[:, None]
    # Brust
    vorne = st(-0.15, 0.35, -no[:, 1]) * st(0.02, -0.03, y) * rumpf
    b = busen_hoehe(ax, z) * vorne * BUSEN['hoch']
    weg += np.stack([np.sign(x) * BUSEN['aus'] * b, -b, -BUSEN['sinken'] * b], axis=1)
    pk = pk + weg
    brust = st(0.0, 0.12, busen_hoehe(ax, z)) * vorne
    pk = _glaetten(pk, kanten, np.maximum(brust, 0.5 * front), 24)
    _setzen(ob, _glaetten(pk, kanten, brust, 6, volumen=False))


def rumpf_mehr(bm):
    """Zusatz zu wolf.rumpf_bauen: kraeftiger Hals, Nacken, Rute. Die Brustmaehne macht allein das laengere Fell."""
    E.loft(bm, [E.ring(V(0, y, z), X, Y, rx, ry, 24) for y, z, rx, ry in HALS])
    E.kugel(bm, V(0, 0.050, 1.425), (0.096, 0.050, 0.072), Matrix.Rotation(math.radians(24), 3, 'X'))        # Nacken
    E.kugel(bm, V(0, -0.052, 1.372), (0.088, 0.040, 0.066), Matrix.Rotation(math.radians(-10), 3, 'X'))      # Vorbrust
    for s in (1, -1):
        E.kugel(bm, V(0.078 * s, 0.012, 1.420), (0.092, 0.062, 0.044), Matrix.Rotation(math.radians(33 * s), 3, 'Y'))
        E.kugel(bm, V(0.128 * s, 0.006, 1.400), (0.070, 0.052, 0.036), Matrix.Rotation(math.radians(16 * s), 3, 'Y'))
    muskeln(bm)
    # Nackenmaehne
    for x, z, l in ((0.0, 1.455, 0.10), (0.036, 1.440, 0.085), (-0.036, 1.440, 0.085)):
        wolf.buschel(bm, V(x, 0.082 - abs(x) * 0.5, z), V(x * 1.2, 0.116 - abs(x) * 0.5, z - l), 0.030, flach=0.7, ref=Y)
    if rute_menue.AN:                   # Kampagnenmenue: eigene Rute, hier nur ihr Ansatz
        rute_menue.ansatz(bm)
        return
    # Rute: voll, viele kleine Zacken in Wuchsrichtung
    E.glied(bm, [V(0, y, z) for y, z, r in RUTE], [(r * 0.90, r * 0.90) for y, z, r in RUTE], X, seg=18)
    for i in range(44):
        t = 1.2 + 4.9 * i / 43
        w = math.radians(137.5 * i)
        c, tang, r = rute_punkt(t)
        quer = tang.cross(X)
        aus = X * math.cos(w) + quer * math.sin(w)
        wolf.buschel(bm, c + aus * r * 0.62, c + aus * (r * 1.06) + tang * 0.088, 0.021, flach=0.8, ref=X if abs(aus.x) < 0.5 else quer, seg=8)


def _arm_lage(pk, s):
    """Abstand laengs des Arms ab Schulter (0 .. 1 = Handgelenk) und ob der Punkt am Arm liegt."""
    schulter, ellbogen, hand, d, f = wolf.arm_punkte(s)
    a = np.array((hand - schulter).normalized())
    r = pk - np.array(schulter)
    return (r @ a) / (hand - schulter).length


def koerper_faerben(ob):
    """Fellzeichnung nach der Referenz: Ruecken und Gliedmassen fast schwarz, Halskrause und Flanken
    braun, Brust sandfarben gestroemt, helle Grannen auf Schulter, Ruecken und Huefte."""
    pk, no = punkte(ob)
    x, y, z = pk[:, 0], pk[:, 1], pk[:, 2]
    ax = np.abs(x)
    n = len(x)
    t = {k: lin('ww_' + k) for k in ('schwarz', 'dunkel', 'grau', 'silber', 'braun', 'sand')}
    s1 = straehnen(pk, (0, 0.15, 1.0), (230.0, 95.0), 21)
    i_r = np.interp(y - 0.9 * z, [a - 0.9 * b for a, b, r in RUTE], np.arange(len(RUTE)))      # Lage laengs der Rute
    w_r = np.arctan2(x, 1e-4 + z + 0.9 * y - np.interp(i_r, np.arange(len(RUTE)), [b + 0.9 * a for a, b, r in RUTE]))
    s_r = 0.6 * rauschen(w_r * 7, i_r * 3.2, i_r * 0, 61) + 0.6 * rauschen(w_r * 3, i_r * 1.6, i_r * 0, 62)
    s1 = np.where((y > 0.185) & ~((ax > 0.070) & (z < 0.47)), s_r, s1)
    fleck = rauschen(x * 9, y * 9, z * 6, 31)
    vorn = st(0.25, -0.75, no[:, 1])
    rute = (y > 0.185) & ~((ax > 0.070) & (z < 0.47))         # das Sprunggelenk reicht auch so weit nach hinten
    bein = st(0.90, 0.78, z) * ~rute
    t_arm = np.where(x > 0, _arm_lage(pk, 1), _arm_lage(pk, -1))
    arm = st(0.10, 0.30, t_arm) * (ax > 0.17) * (z > 0.80)
    arm = arm * ~((z < 1.02) & (ax < 0.26))                  # die breite Huefte ist kein Arm
    c = mische(np.tile(t['dunkel'], (n, 1)), t['grau'], 0.55 * st(-0.5, 0.8, s1 + 0.6 * fleck))
    # Flanken braun, Bauch und Brust sandfarben
    seite = st(0.88, 1.02, z) * (1 - arm)
    c = mische(c, t['braun'], 0.62 * seite * st(0.55, -0.3, no[:, 1]) * st(-1.0, 0.8, s1 + 0.5 * fleck))
    breite = np.interp(z, [a for a, b in wolf.BAUCH], [b for a, b in wolf.BAUCH]) + 0.012
    mitte = st(1.25, 0.35, ax / np.maximum(breite, 0.01)) * vorn * (1 - arm)
    c = mische(c, t['sand'], 0.55 * mitte * st(1.08, 1.30, z) * st(-0.9, 0.8, s1) + 0.30 * mitte * st(1.30, 1.08, z) * st(-0.6, 0.9, s1))
    hals = st(1.36, 1.43, z) * st(0.15, 0.12, ax)
    c = mische(c, t['braun'], 0.60 * hals * st(0.6, -0.4, no[:, 1]))
    # Ruecken schwarz mit silbernen Grannen
    rueck = st(0.15, 0.75, no[:, 1]) * st(0.86, 1.00, z) * (1 - arm)
    c = mische(c, t['dunkel'], 0.8 * rueck)
    c = mische(c, t['silber'], 0.30 * rueck * st(-0.4, 1.0, s1 + 0.35 * fleck))
    schulter = st(1.30, 1.40, z) * st(0.08, 0.14, ax) * st(0.42, 0.10, t_arm)
    c = mische(c, t['silber'], 0.30 * schulter * st(-0.4, 1.0, s1))
    huefte = st(0.10, 0.16, ax) * st(0.80, 0.90, z) * st(1.05, 0.95, z) * (1 - arm)
    c = mische(c, t['silber'], 0.26 * huefte * st(-0.4, 1.0, s1))
    # Gliedmassen nach unten hin schwarz
    c = mische(c, t['dunkel'], arm * st(0.25, 0.70, t_arm) * 0.85)
    c = mische(c, t['dunkel'], bein * st(0.80, 0.55, z) * 0.85)
    # heller als die Arme, sonst gehen Sprunggelenk und Sehnen im Schwarz unter
    c = mische(c, t['grau'], bein * st(0.75, 0.50, z) * 0.55 * st(-0.9, 0.7, s1 + 0.4 * fleck))
    c = mische(c, t['silber'], bein * st(0.75, 0.50, z) * 0.22 * st(0.0, 1.1, s1))
    c = mische(c, t['braun'], bein * 0.45 * st(0.55, 0.80, z) * st(0.09, 0.05, ax))
    # Rute: oben schwarz, unten braungrau, dunkle Spitze
    rz = np.interp(y, [a for a, b, r in RUTE[:6]], [b for a, b, r in RUTE[:6]])
    c = np.where(rute[:, None], mische(mische(np.tile(t['grau'], (n, 1)), t['braun'], 0.5 * st(0.02, -0.05, z - rz)), t['dunkel'], np.clip(st(-0.02, 0.04, z - rz) + st(0.55, 0.45, z), 0, 0.9)), c)
    c = mische(c, t['silber'], rute * 0.28 * st(-0.2, 1.0, s1))
    c *= (1.0 + 0.32 * s1 * _hell(c))[:, None]
    # Haarlaenge
    haar = np.full(n, 0.22)
    # vorn wird das Fell erst ueber der Brust laenger, ohne Rand: ein kurz geschorener Fleck liess sie aufgesetzt wirken
    haar = np.maximum(haar, 0.55 * st(1.22, 1.36, z - 0.055 * vorn) * st(0.18, 0.12, ax))
    haar = np.maximum(haar, 0.80 * st(1.335, 1.41, z) * st(0.12, 0.04, ax) * vorn)
    haar = np.where((z < 1.24) & (z > 0.9), np.minimum(haar, 0.16), haar)
    haar = np.where(rute, 0.62, haar)
    haar = np.where(arm > 0.5, 0.20 - 0.10 * st(0.6, 1.0, t_arm), haar)
    haar = haar + (0.10 + 0.12 * st(0.35, 0.75, z) - haar) * bein
    haar = np.where(np.abs(band_hoehe(pk)) < 0.024, 0.02, haar)
    faerben(ob, c, haar)


def band_hoehe(pk):
    """Abstand von der Ebene des Halsbands (nur am Hals sinnvoll)."""
    n = np.array(Matrix.Rotation(BAND_NEIGUNG, 3, 'X') @ Z)
    d = (pk - np.array(BAND_MITTE)) @ n
    return np.where(np.hypot(pk[:, 0], pk[:, 1]) < 0.13, d, 1.0)


def koerper_struktur(ob):
    """Fellstraehnen als leichtes Relief: kraeftig an Hals, Brust, Ruecken und Rute, kaum an den
    Gliedmassen (dort bleiben die Muskeln zu sehen)."""
    pk, no = punkte(ob)
    z, ax = pk[:, 2], np.abs(pk[:, 0])
    s = straehnen(pk, (0, 0.15, 1.0), (62.0, 30.0), 41)
    stark = 0.0008 + 0.0042 * np.maximum(st(1.24, 1.38, z) * st(0.20, 0.13, ax), ((pk[:, 1] > 0.17) & ~((ax > 0.070) & (z < 0.47))) * 1.0)
    stark = stark * (1 - 0.9 * (np.abs(band_hoehe(pk)) < 0.024))
    pk = pk + no * (s * stark)[:, None]
    ob.data.vertices.foreach_set('co', pk.astype(np.float32).ravel())
    ob.data.update()


def pranke_faerben(ob):
    pk, _ = punkte(ob)
    s = straehnen(pk, (0, 0.2, 1.0), (170.0, 60.0), 51)
    c = mische(np.tile(lin('ww_dunkel') * 0.80, (len(pk), 1)), lin('ww_grau'), 0.28 * st(-0.1, 0.9, s))
    faerben(ob, c, 0.09)


def pfote_faerben(ob):
    """Zehenruecken grau, Spalten und Sohle dunkel."""
    pk, no = punkte(ob)
    s = straehnen(pk, (0, 0.8, 0.6), (190.0, 70.0), 51)
    c = mische(np.tile(lin('ww_dunkel'), (len(pk), 1)), lin('ww_grau'), 0.75 * np.maximum(st(-0.1, 0.7, no[:, 2]), st(-0.085, -0.045, pk[:, 1])) * st(-1.0, 0.7, s))
    c = mische(c, lin('ww_silber'), 0.20 * st(0.4, 1.0, no[:, 2]) * st(0.0, 1.1, s))
    c = mische(c, lin('ww_schwarz'), st(0.016, 0.006, pk[:, 2]))
    faerben(ob, c, 0.12)


# =============================================================================
# Schmuck
# =============================================================================

def halsband_bauen():
    """Schlichtes Band am Halsansatz, vorn tiefer: dort bleibt es unter dem Kiefer zu sehen. Ohne
    Marke (Vorgabe 2026-12-23: mit Anhaenger sah es nach Hundehalsband aus)."""
    dreh = Matrix.Rotation(BAND_NEIGUNG, 3, 'X')
    u, v, n = dreh @ X, dreh @ Y, dreh @ Z
    rx, ry = 0.0935, 0.0975
    bm = bmesh.new()
    E.loft(bm, [E.ring(BAND_MITTE + n * h, u, v, rx + d, ry + d, 32) for h, d in
                ((-0.021, -0.012), (-0.016, 0.0), (0.016, -0.002), (0.021, -0.014))])
    band = E.objekt('Halsband', bm, [E.STAMMESFARBE])
    return band


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen():
    """Das der Werwoelfin; Hals und Kopf versetzt, dazu der Unterkiefer (jaw)."""
    ob = wolf.skelett_bauen(rute_punkt)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = ob.data.edit_bones
    eb['neck'].tail = KOPF_ORT
    eb['head'].head, eb['head'].tail = KOPF_ORT, KOPF_ORT + V(0, 0, 0.18)
    b = eb.new('jaw')
    b.head, b.tail, b.roll = welt(0, *GELENK), welt(*kiefer_auf(0, 0.230, -0.030)), 0.0
    b.parent = eb['head']
    b.use_connect = False
    b = eb.new('lefze')                 # Oberlippe: gebaut hochgezogen (gefletscht), + legt sie ueber die Zaehne
    b.head, b.tail, b.roll = welt(0, *LEFZE), welt(0, 0.21, LEFZE[1]), 0.0
    b.parent = eb['head']
    b.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    bein_natur.gelenke_setzen(ob)
    return ob


def bein_menue(bm, s):
    """Kampagnenmenue: ohne die Zacken hinten am Schenkel, von hinten sahen sie aus wie Tropfen (die
    Figur ist dort drehbar, und das Fell zeichnen die Schalen)."""
    bein_natur.bein(bm, s, fell=('ferse', 'lauf'))


def figur_bauen():
    wolf.E = E
    rumpf = wolf.rumpf_bauen(mit_rute=False, brustfell=False, mehr=rumpf_mehr,
                             bein=bein_menue if rute_menue.AN else bein_natur.bein, ohne=('brust', 'schulterblatt'))
    formen(rumpf)
    skelett = skelett_bauen()
    ohne = ['jaw', 'lefze']             # der Rumpf soll keine Gewichte vom Maul bekommen
    if rute_menue.AN:
        rute_menue.knochen(skelett)
        ohne += rute_menue.namen()
    bpy.ops.object.select_all(action='DESELECT')
    rumpf.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    for k in ohne:
        skelett.data.bones[k].use_deform = False
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for k in ohne:
        skelett.data.bones[k].use_deform = True
    leer = sum(1 for v in rumpf.data.vertices if not v.groups)
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    import frau                         # erst hier: frau.py importiert dieses Modul
    E.log(frau.gewichte_glaetten(rumpf, 1.000, 1.500, wolf.arm_punkte))      # hoechstens vier Knochen je Punkt, sonst Kerben an Brust und Achsel
    koerper_struktur(rumpf)
    koerper_faerben(rumpf)
    fell = [kopf_bauen()]
    if rute_menue.AN:
        fell.append(rute_menue.bauen(rute_menue.wolf_farben, skelett))
    oben, unten = gebiss_bauen()
    teile = [(augen_bauen(), 'head'), (nase_bauen(), 'head'), (oben, 'head'), (unten, 'jaw')]
    for s, e in ((1, '.L'), (-1, '.R')):
        hand, krallen = wolf.hand_bauen(s)
        pranke_faerben(hand)
        wolf._alle(hand, 'hand' + e)
        fell.append(hand)
        teile.append((krallen, 'hand' + e))
        krallen.data.materials[0] = E.material('ww_kralle')
        pfote, krallen = bein_natur.pfote_bauen(s)
        pfote_faerben(pfote)
        wolf._alle(pfote, 'toe' + e)
        fell.append(pfote)
        teile.append((krallen, 'toe' + e))
        krallen.data.materials[0] = E.material('ww_kralle')
        teile.append((wolf.armreif_bauen(s), 'forearm' + e))
    teile.append((halsband_bauen(), 'neck'))
    for ob, _ in teile:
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
    alle = [rumpf] + [ob for ob, _ in teile]
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.polygons)) for o in alle))
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, rumpf, wolf.arm_punkte, wolf.HUEFTE, wolf.KNIE, bein_natur.HOCKE, {o.name: o for o in alle})
    figur.schulterhub = E.bewegung.SCHULTERHUB
    return figur


# =============================================================================
# Bilder
# =============================================================================

def aufnehmen(pfad, linie):
    """Ersatz fuer einheit_bauen.aufnehmen_comic: die Farben je Punkt statt je Material, das Licht
    weich statt in Stufen. Linien nur um die Stammesfarbe."""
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
    # weich zwischen Schatten (0,42) und Glanz (1,45): dunkles Fell braucht mehr Glanz, damit es Form hat
    hell = np.interp(licht, (0.15, 0.55, 0.90, 1.12, 1.35), (0.42, 0.72, 1.05, 1.32, 1.50))
    zelle = max(drin.shape) == E.ZELLE_H * E.FACH
    if zelle:                               # Spielgroesse: heller, und die Iris so breit, dass ein Bildpunkt bleibt
        hell *= 1.32
        iris = (np.abs(flach[:, :, :3] - E._srgb('ww_iris')).max(axis=2) < 0.05) & drin
        iris = E.weiten(iris, 5) & drin
        aus[iris, :3] = E._srgb('ww_iris')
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
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten; oben ruhig, unten gefletscht."""
    from wolf_wild_clips import maul, stand
    reihen = []
    for offen in (0.0, 1.0):
        figur.setzen(E.bewegung.P(E.bewegung.pose(stand(), maul(offen))))
        teile = []
        for drehung in (0, 35, 90, 145):
            E.kamera_stellen(kam, drehung, 6, V(0, -0.10, 1.600), 0.56, (1200, 1200))
            a, m, g = aufnehmen(E.TMP, 3)
            gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 3, glut=g)
            teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
        reihen.append(np.concatenate(teile, axis=1))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), np.concatenate(reihen, axis=0))


def bein_bilder(name, kam, ton='blau'):
    """Beine und Pfoten gross: vorn, schraeg vorn, Seite, schraeg hinten."""
    teile = []
    for drehung in (0, 40, 90, 145):
        E.kamera_stellen(kam, drehung, 14, V(0, 0.02, 0.42), 1.02, (1200, 1800))
        a, m, g = E.aufnehmen_comic(E.TMP, 3)       # die Zeichnung der jeweiligen Figur
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 3, glut=g)
        teile.append(gross.reshape(900, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_beine.png'), np.concatenate(teile, axis=1))
