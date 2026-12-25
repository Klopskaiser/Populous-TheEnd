# -*- coding: utf-8 -*-
"""Werwoelfin: eine der waehlbaren Schamaninnen (wird von einheit_bauen.py geladen).

Grobvorlage war ronja.blend des Auftraggebers (Zehengaenger-Beine, buschige Rute, breite
Hueften, schmale Taille). Die Figur ist hier neu aus Code gebaut; Masse und Aufbau stehen in
LIESMICH.md, Abschnitt "Werwoelfin".

Aufbau: Rumpf, Arme, Beine und Rute sind eine Haut (Voxel-Netz, Gewichte aus Bone Heat). Kopf,
Haende und Pfoten sind feiner gebaut, haengen starr an ihrem Knochen und sind in dasselbe Objekt
gefuegt; die Naht am Handgelenk verdeckt der Armreif. Die Felltoene sind Materialien desselben
Netzes, zwischen ihnen zieht der Comic-Renderer keine Linie (einheit_bauen.PELZ).

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
PELZ3 = ['pelz', 'pelz_hell', 'pelz_dunkel']        # Materialindex 0, 1, 2

# =============================================================================
# Masse (Meter), der Kopf vor der Vergroesserung um KOPF_MASS. Danach: Scheitel 1,74, Ohrspitzen 1,85.
# =============================================================================

# Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y)
RUMPF = [
    (0.790, 0.058, 0.062, 0.012),
    (0.830, 0.128, 0.094, 0.014),
    (0.880, 0.172, 0.110, 0.018),
    (0.935, 0.188, 0.116, 0.018),
    (0.990, 0.178, 0.110, 0.012),
    (1.045, 0.150, 0.099, 0.003),
    (1.100, 0.122, 0.089, -0.005),
    (1.150, 0.113, 0.085, -0.008),
    (1.205, 0.121, 0.089, -0.008),
    (1.265, 0.137, 0.097, -0.006),
    (1.325, 0.150, 0.099, -0.002),
    (1.375, 0.152, 0.092, 0.004),
    (1.412, 0.122, 0.076, 0.008),
    (1.440, 0.070, 0.060, 0.010),
]
RUMPF_EXP = 2.2
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.162, 0.004, 1.378)
OBERARM, UNTERARM = 0.265, 0.245
HUEFTE = V(0.100, 0.012, 0.895)
KNIE = V(0.108, -0.058, 0.590)
HOCKE = V(0.114, 0.098, 0.385)          # Sprunggelenk; fuer die Bewegungen der "Knoechel"
FUSS_AUSSEN = math.radians(8)
KOPF_FUSS = V(0.0, 0.004, 1.535)
# Rute: (y, z, Radius) von der Wurzel zur Spitze
RUTE = [
    (0.085, 0.985, 0.030), (0.150, 0.975, 0.045), (0.240, 0.930, 0.066), (0.330, 0.830, 0.080),
    (0.395, 0.700, 0.082), (0.425, 0.570, 0.066), (0.430, 0.470, 0.036), (0.425, 0.410, 0.008),
]
# Kopf, von hinten nach vorn: (y, Oberkante z, Unterkante z, halbe Breite)
KOPF = [
    (0.100, 1.640, 1.610, 0.020),
    (0.090, 1.680, 1.570, 0.054),
    (0.062, 1.708, 1.548, 0.078),
    (0.025, 1.722, 1.533, 0.088),
    (-0.015, 1.724, 1.527, 0.090),
    (-0.045, 1.716, 1.527, 0.086),
    (-0.066, 1.700, 1.529, 0.078),
    (-0.080, 1.676, 1.531, 0.066),
    (-0.091, 1.650, 1.533, 0.053),
    (-0.102, 1.630, 1.535, 0.045),
    (-0.122, 1.623, 1.538, 0.042),
    (-0.144, 1.618, 1.541, 0.039),
    (-0.160, 1.612, 1.545, 0.034),
    (-0.171, 1.604, 1.552, 0.026),
    (-0.177, 1.596, 1.562, 0.015),
]
KOPF_MASS = 1.10                        # Kopf etwas groesser als natuerlich (lesbar im Sprite), um KOPF_FUSS
# helles Fell vorn (Kehle, Brust, Bauch) und dunkler Aalstrich hinten: (z, halbe Breite)
BAUCH = [(0.795, 0.0), (0.850, 0.038), (0.930, 0.070), (1.020, 0.078), (1.150, 0.064), (1.230, 0.090),
         (1.300, 0.132), (1.365, 0.108), (1.420, 0.054), (1.600, 0.046)]
RUECKEN = [(0.980, 0.0), (1.050, 0.022), (1.200, 0.032), (1.380, 0.044), (1.440, 0.036), (1.600, 0.034)]
HALSBAND_Z = (1.462, 1.507)


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def arm_punkte(s):
    d = V(math.cos(ARM_WINKEL) * s, 0.0, -math.sin(ARM_WINKEL))
    schulter = sp(SCHULTER, s)
    ellbogen = schulter + d * OBERARM
    f = (d + V(0, -0.10, 0)).normalized()       # Unterarm leicht nach vorn
    hand = ellbogen + f * UNTERARM
    return schulter, ellbogen, hand, d, f


def hand_achsen(s):
    """Unterarmrichtung, Handflaeche (zeigt zum Koerper), Daumenseite (zeigt nach vorn)."""
    f = arm_punkte(s)[4]
    innen = V(f.z, 0, -f.x).normalized() * s
    vorn = innen.cross(f).normalized() * s
    return f, innen, vorn


def fuss_lage(s):
    """Liefert L(x, y, z): Punkt im Fuss (Ursprung unter dem Sprunggelenk am Boden, -y = nach vorn)."""
    kc = sp(HOCKE, s)
    dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
    o = V(kc.x, kc.y, 0)
    return (lambda x, y, z: o + dr @ V(x, y, z)), dr


BALLEN = (0.0, -0.108, 0.058)


def zack(u):
    """Dreieckswelle 0..1 mit Periode 1: gezackte Fellgrenzen."""
    t = u % 1.0
    return abs(2 * t - 1)


def netz(ob, voxel, runden, faktor, auf):
    """Verschmilzt die Einzelteile zu einer Haut."""
    m = ob.modifiers.new('netz', 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = voxel
    m.use_smooth_shade = True
    if runden:
        g = ob.modifiers.new('glatt', 'SMOOTH')
        g.factor = faktor
        g.iterations = runden
    if auf:
        a = ob.modifiers.new('auf', 'DISPLACE')      # gleicht das Schrumpfen beim Glaetten aus
        a.strength = auf
        a.mid_level = 0.0
    E.anwenden(ob)
    ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
    return ob


def toenen(ob, fn, mats=PELZ3):
    """Felltoene nach der Lage: fn(Mittelpunkt der Flaeche) -> 0 Silbergrau, 1 hell, 2 dunkel
    (Index in mats; die Fuchsmagierin gibt ihre eigenen Felltoene, fuchs.py)."""
    me = ob.data
    me.materials.clear()
    for n in mats:
        me.materials.append(E.material(n))
    me.polygons.foreach_set('material_index', [fn(p.center) for p in me.polygons])


def buschel(bm, fuss, spitze, r, flach=1.0, ref=None, seg=10):
    """Fellzacke: spitzer Kegel von fuss nach spitze."""
    d = spitze - fuss
    if ref is None:
        ref = Z if abs(d.normalized().z) < 0.85 else Y
    pk = [fuss - d * 0.18, fuss + d * 0.22, fuss + d * 0.58, fuss + d * 0.86, spitze]
    rr = [r * 0.90, r, r * 0.74, r * 0.38, r * 0.06]
    E.glied(bm, pk, [(x, x * flach) for x in rr], ref, seg)


# =============================================================================
# Rumpf, Arme, Beine, Rute
# =============================================================================

def rute_punkt(t):
    """Mittelpunkt, Richtung und Radius der Rute; t = 0 .. len(RUTE) - 1."""
    i = min(int(t), len(RUTE) - 2)
    k = t - i
    a, b = RUTE[i], RUTE[i + 1]
    c = V(0, a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
    return c, V(0, b[0] - a[0], b[1] - a[1]).normalized(), a[2] + (b[2] - a[2]) * k


def rumpf_bauen(mit_rute=True, ton=None, mats=PELZ3, brustfell=True, mehr=None, bein=None, ohne=()):
    """Stellschrauben fuer die Fuchsmagierin (fuchs.py): ohne Rute (sie baut ihre eigene), ohne
    Brustfell (es laege unter der Robe), mit eigener Tonfunktion und eigenen Felltoenen. mehr(bm)
    fuegt vor dem Verschmelzen Teile hinzu (wolf_wild.py), bein(bm, s) ersetzt das Bein samt Muskeln
    (bein_natur.py), ohne laesst Teile weg ('brust', 'schulterblatt': wolf_wild.py formt sie selbst).
    Ohne Angaben: die Werwoelfin."""
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, rx, ry, 28, RUMPF_EXP) for z, rx, ry, cy in RUMPF])
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, r, r * 1.04, 16) for z, r, cy in
                ((1.385, 0.066, 0.010), (1.440, 0.058, 0.009), (1.500, 0.055, 0.006), (1.570, 0.055, 0.003))])
    # Brustfell: drei Zacken unter der Kehle
    if brustfell:
        buschel(bm, V(0, -0.066, 1.405), V(0, -0.124, 1.312), 0.032, flach=0.7, ref=Y)
    for s in (1, -1) if brustfell else ():
        buschel(bm, V(0.026 * s, -0.064, 1.405), V(0.040 * s, -0.112, 1.336), 0.028, flach=0.7, ref=Y)
    # Rute mit Zacken
    if mit_rute:
        E.glied(bm, [V(0, y, z) for y, z, r in RUTE], [(r, r) for y, z, r in RUTE], X, seg=18)
    for t, winkel in ((1.6, 90), (2.3, -90), (2.6, 0), (2.6, 180), (3.1, 90), (3.4, -70), (3.6, 20), (3.6, 160),
                      (4.1, 90), (4.4, -90), (4.6, 0), (4.6, 180), (5.1, 80), (5.3, -80)) if mit_rute else ():
        c, tang, r = rute_punkt(t)
        quer = tang.cross(X)
        aus = X * math.cos(math.radians(winkel)) + quer * math.sin(math.radians(winkel))
        buschel(bm, c + aus * r * 0.55, c + aus * (r * 1.22) + tang * 0.075, 0.030, ref=X if abs(aus.x) < 0.5 else quer)
    for s in (1, -1):
        e = 1 if s > 0 else -1
        if 'brust' not in ohne:
            E.kugel(bm, V(0.068 * s, -0.082, 1.300), (0.068, 0.054, 0.062))      # Brust
        E.kugel(bm, V(0.076 * s, 0.072, 0.905), (0.090, 0.084, 0.096))           # Gesaess
        if 'schulterblatt' not in ohne:
            E.kugel(bm, V(0.072 * s, 0.078, 1.300), (0.050, 0.026, 0.066))       # Schulterblatt
        # Schulterguertel: Kappenmuskel vom Hals zur Schulter, Schluesselbein, Fuellung zur Achsel.
        # Damit waechst der Arm aus dem Rumpf, statt an ihm zu kleben.
        E.kugel(bm, V(0.076 * s, 0.022, 1.404), (0.070, 0.048, 0.030), Matrix.Rotation(math.radians(22 * s), 3, 'Y'))
        E.glied(bm, [V(0.018 * s, -0.062, 1.404), V(0.080 * s, -0.050, 1.402), V(0.142 * s, -0.026, 1.394)],
                [(0.012, 0.012)] * 3, Z, seg=8)
        E.kugel(bm, V(0.120 * s, 0.006, 1.374), (0.066, 0.060, 0.046))
        # Arm mit Muskeln: Schulter, Bizeps vorn, Trizeps hinten, Unterarm am Ellbogen kraeftig
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        oben = V(math.sin(ARM_WINKEL) * s, 0.0, math.cos(ARM_WINKEL))             # quer zum Arm, nach aussen oben
        am_arm = Matrix((oben, Y, d)).transposed()
        am_unterarm = Matrix((oben, Y, f)).transposed()
        E.kugel(bm, schulter + d * 0.034 + oben * 0.004, (0.050, 0.056, 0.080), am_arm)
        E.glied(bm,
                [schulter - d * 0.03, schulter + d * 0.06, schulter + d * 0.14, schulter + d * 0.21, ellbogen,
                 ellbogen + f * 0.06, ellbogen + f * 0.13, hand - f * 0.04, hand + f * 0.012],
                [(0.050, 0.052), (0.054, 0.056), (0.052, 0.056), (0.046, 0.049), (0.042, 0.044),
                 (0.049, 0.052), (0.046, 0.049), (0.034, 0.038), (0.031, 0.036)], Y)
        E.kugel(bm, schulter + d * 0.135 - Y * 0.016, (0.040, 0.040, 0.088), am_arm)
        E.kugel(bm, schulter + d * 0.120 + Y * 0.018, (0.040, 0.038, 0.094), am_arm)
        E.kugel(bm, ellbogen + f * 0.075 + oben * 0.010, (0.044, 0.046, 0.088), am_unterarm)
        # Ellbogenfell: Zacken an der Rueckseite des Unterarms, zum Ellbogen hin
        for k in range(3):
            fuss = ellbogen + f * (0.020 + 0.046 * k) + Y * 0.030
            buschel(bm, fuss, fuss + (Y * 0.60 - f * 0.80).normalized() * (0.062 - 0.012 * k), 0.024, flach=0.6, ref=d.cross(Y) * e)
        if bein:
            bein(bm, s)
            continue
        # Bein: Oberschenkel, Unterschenkel nach hinten zum Sprunggelenk, Mittelfuss nach vorn unten
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s)
        ba = fuss_lage(s)[0](*BALLEN)
        E.glied(bm,
                [hu.lerp(kn, -0.04), hu.lerp(kn, 0.22), hu.lerp(kn, 0.52), hu.lerp(kn, 0.80), kn + V(0, -0.004, 0),
                 kn.lerp(kc, 0.28) + V(0, 0.010, 0), kn.lerp(kc, 0.62) + V(0, 0.006, 0), kc,
                 kc.lerp(ba, 0.30), kc.lerp(ba, 0.68), ba, ba + (ba - kc).normalized() * 0.02],
                [(0.092, 0.104), (0.096, 0.110), (0.086, 0.098), (0.068, 0.078), (0.057, 0.064),
                 (0.060, 0.076), (0.052, 0.065), (0.043, 0.055),
                 (0.040, 0.049), (0.039, 0.046), (0.041, 0.046), (0.039, 0.043)], Y)
        # Muskeln: Schenkelstrecker vorn, aeusserer Schenkel, Beuger hinten, Wade
        am_schenkel = Matrix.Rotation(math.radians(-13), 3, 'X')
        E.kugel(bm, hu.lerp(kn, 0.42) + V(0.004 * s, -0.044, 0), (0.064, 0.050, 0.135), am_schenkel)
        E.kugel(bm, hu.lerp(kn, 0.36) + V(0.040 * s, -0.008, 0), (0.050, 0.072, 0.130), am_schenkel)
        E.kugel(bm, hu.lerp(kn, 0.42) + V(0, 0.052, 0), (0.060, 0.046, 0.120), am_schenkel)
        E.kugel(bm, kn.lerp(kc, 0.30) + V(0, 0.032, 0.014), (0.047, 0.044, 0.088), Matrix.Rotation(math.radians(37), 3, 'X'))
        E.kugel(bm, kn + V(0, -0.044, 0.000), (0.036, 0.026, 0.042))             # Knie
        E.kugel(bm, kc + V(0, 0.026, 0.012), (0.030, 0.032, 0.044))              # Ferse am Sprunggelenk
    if mehr:
        mehr(bm)
    roh = E.objekt('Koerper', bm, ['pelz'])
    netz(roh, 0.006, 10, 0.7, 0.003)
    toenen(roh, ton or ton_koerper, mats)
    E.log('  Rumpf: %d Punkte, %d Flaechen' % (len(roh.data.vertices), len(roh.data.polygons)))
    return roh


def ton_koerper(c):
    x, y, z = abs(c.x), c.y, c.z
    s = 1 if c.x >= 0 else -1
    if x > 0.25:                                # Arm: am Handgelenk hell wie die Hand
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        return 1 if (c - hand).dot(f) > -0.030 else 0
    if y > 0.20:                                # Rute: helle Spitze, dunkler Strich obenauf
        if z < 0.585 + 0.040 * zack(math.atan2(c.x, y - 0.425) / (2 * math.pi) * 5):
            return 1
        zc = E.tabelle([(a, b) for a, b, r in RUTE[:5]], y)[0]
        return 2 if (z > zc + 0.02 and x < 0.034 and y < 0.40) else 0
    if z < 0.80:                                # Beine: helle Pfoten
        w = math.atan2(c.x - 0.115 * s, y - 0.03) / (2 * math.pi)
        return 1 if z < 0.135 + 0.040 * zack(w * 5) else 0
    rx, ry, cy = E.tabelle(RUMPF, z)
    if y < cy - 0.10 * ry and x < E.tabelle(BAUCH, z)[0] + 0.018 * zack(z / 0.052):
        return 1
    if y > cy + 0.30 * ry and z > 0.98 and x < E.tabelle(RUECKEN, z)[0] + 0.008 * zack(z / 0.05):
        return 2
    return 0


# =============================================================================
# Kopf
# =============================================================================

def kopf_s(ob):
    """Vergroessert ein Teil des Kopfes um den Halsansatz."""
    for v in ob.data.vertices:
        v.co = KOPF_FUSS + (v.co - KOPF_FUSS) * KOPF_MASS
    return ob


def kopf_bauen():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, y, (zt + zb) / 2), X, Z, rx, (zt - zb) / 2, 28, 2.15) for y, zt, zb, rx in KOPF])
    buschel(bm, V(0, -0.030, 1.714), V(0, 0.018, 1.756), 0.022, ref=X)                                   # Schopf
    # Nackenfell
    buschel(bm, V(0, 0.070, 1.610), V(0, 0.126, 1.558), 0.036, ref=X)
    for s in (1, -1):
        E.kugel(bm, V(0.058 * s, -0.048, 1.600), (0.028, 0.044, 0.028))                                  # Jochbein
        # Backenfell: drei Zacken nach hinten unten, eng am Kopf
        buschel(bm, V(0.066 * s, 0.000, 1.592), V(0.112 * s, 0.032, 1.572), 0.026, flach=0.6, ref=Y)
        buschel(bm, V(0.064 * s, 0.005, 1.574), V(0.104 * s, 0.042, 1.540), 0.026, flach=0.6, ref=Y)
        buschel(bm, V(0.056 * s, 0.010, 1.558), V(0.084 * s, 0.042, 1.512), 0.024, flach=0.6, ref=Y)
        buschel(bm, V(0.020 * s, -0.022, 1.712), V(0.030 * s, 0.022, 1.742), 0.018, ref=X)                # Schopf
        buschel(bm, V(0.035 * s, 0.060, 1.598), V(0.056 * s, 0.114, 1.540), 0.030, ref=X)
    kopf = E.objekt('Kopf', bm, ['pelz'])
    netz(kopf, 0.0035, 5, 0.5, 0.0012)
    toenen(kopf, ton_kopf)
    return kopf_s(kopf)


def ton_kopf(c):
    x, y, z = abs(c.x), c.y, c.z
    # hell: Schnauze unten, Backen, Kinn, Kehle
    if y <= -0.100:
        grenze = 1.590
    elif y <= -0.040:
        grenze = 1.590 + (y + 0.100) / 0.060 * 0.016
    elif y <= 0.030:
        grenze = 1.606 - (y + 0.040) / 0.070 * 0.012
    else:
        grenze = 1.594 - min(1.0, (y - 0.030) / 0.050) * 0.064
    if y > -0.095:
        grenze += 0.012 * zack(y / 0.030)
    if z < grenze:
        return 1
    # dunkel: Scheitel bis in den Nacken
    if z > 1.668 and y > -0.062 and x < 0.030 + 0.010 * zack(y / 0.030):
        return 2
    if y > 0.070 and x < 0.040:
        return 2
    return 0


def ohr_masse(s):
    fuss, spitze = V(0.058 * s, 0.025, 1.700), V(0.100 * s, 0.040, 1.818)
    a = spitze - fuss
    n = V(0.42 * s, -0.90, 0.10)
    n = (n - a.normalized() * n.dot(a.normalized())).normalized()        # Oeffnung nach vorn aussen
    w = a.normalized().cross(n)
    return fuss, a, n, w


OHR = [(-0.18, 0.040, 0.016), (0.00, 0.045, 0.015), (0.25, 0.044, 0.012), (0.50, 0.036, 0.010),
       (0.72, 0.024, 0.008), (0.90, 0.011, 0.005), (1.00, 0.003, 0.002)]      # (t, halbe Breite, halbe Dicke)
OHR_INNEN = [(0.06, 0.018), (0.25, 0.030), (0.50, 0.024), (0.70, 0.014), (0.82, 0.003)]


def ohren_bauen():
    """Ohren als saubere Schlaeuche (nicht verschmolzen), dunkle Spitze; dazu das Innenohr."""
    bm, innen = bmesh.new(), bmesh.new()
    for s in (1, -1):
        fuss, a, n, w = ohr_masse(s)
        ringe = [E.ring(fuss + a * t, w, n, hw, ht, 14) for t, hw, ht in OHR]
        E.loft(bm, ringe[:5], deckel=(True, False), mat=0)
        E.loft(bm, ringe[4:], deckel=(False, True), mat=2)
        dicke = [(t, ht) for t, hw, ht in OHR]
        E.loft(innen, [E.ring(fuss + a * t + n * 0.004, w, n, hw, E.tabelle(dicke, t)[0] - 0.001, 12)
                       for t, hw in OHR_INNEN])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    return kopf_s(E.objekt('Ohren', bm, PELZ3)), kopf_s(E.objekt('Innenohr', innen, ['ohr_innen']))


def gesicht_bauen(kopf):
    """Augen, Nase, Maul: liegen auf der fertigen (schon vergroesserten) Kopfform. Die Masse
    hier gelten vor der Vergroesserung; K() rechnet Orte um, KM die Groessen."""
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(kopf, dg)
    KM = KOPF_MASS

    def K(x, y, z):
        return KOPF_FUSS + (V(x, y, z) - KOPF_FUSS) * KM

    def treffer(von, richtung):
        ort, normale, _, _ = bvh.ray_cast(von, richtung)
        if ort is None:
            raise RuntimeError('Gesicht: kein Treffer von %s' % (tuple(von),))
        return ort, normale

    def von_vorn(x, z):
        p = K(x, 0, z)
        return treffer(V(p.x, -0.6, p.z), Y)

    def von_der_seite(s, y, z):
        p = K(0, y, z)
        return treffer(V(0.4 * s, p.y, p.z), -X * s)

    bm = bmesh.new()        # Materialien: 0 dunkel, 1 auge, 2 glanz, 3 nase, 4 pelz (Lid)
    for s in (1, -1):
        ort, n = von_vorn(0.040 * s, 1.660)
        n = (n + V(0.20 * s, -1.0, 0.15).normalized()).normalized()
        u = Z.cross(n).normalized()
        dreh = Matrix.Rotation(math.radians(10 * s), 3, n) @ Matrix((u, n, n.cross(u))).transposed()
        bu, bv = dreh.col[0], dreh.col[2]
        # die Scheiben liegen etwas in der Kopfform, nur ihre Mitte schaut heraus (die Form ist gewoelbt)
        E.kugel(bm, ort - n * 0.0010 + bu * 0.0015 * s, (0.0185 * KM, 0.0045, 0.0128 * KM), dreh, 16, mat=0)
        E.kugel(bm, ort - n * 0.0002, (0.0112 * KM, 0.0048, 0.0112 * KM), dreh, 16, mat=1)
        E.kugel(bm, ort + n * 0.0005, (0.0048 * KM, 0.0050, 0.0072 * KM), dreh, 12, mat=0)
        E.kugel(bm, ort + n * 0.0012 - bu * 0.0048 + bv * 0.0018, (0.0028 * KM, 0.0045, 0.0028 * KM), dreh, 8, mat=2)
        # Oberlid: Fellwulst ueber dem oberen Rand des Auges
        E.kugel(bm, ort + n * 0.0040 + bv * 0.0168 * KM, (0.0220 * KM, 0.0070, 0.0085 * KM), dreh, 16, mat=4)
    ort, _ = von_vorn(0, 1.590)
    E.kugel(bm, ort + V(0, 0.005, 0.002), (0.0190 * KM, 0.0130 * KM, 0.0140 * KM), seg=14, mat=3)
    # Maul: eine Linie von der linken Backe um die Schnauzenspitze zur rechten, in der Mitte
    # zur Nase hochgezogen
    seite = [(-0.104, 1.5640), (-0.112, 1.5610), (-0.124, 1.5595), (-0.140, 1.5595), (-0.154, 1.5605), (-0.165, 1.5625)]
    linie = []
    for s in (1, -1):
        teil = [von_der_seite(s, y, z)[0] + X * s * 0.0006 for y, z in seite]
        if s > 0:
            linie += teil + [von_vorn(x, z)[0] - Y * 0.0006 for x, z in ((0.011, 1.5645), (0.0, 1.5680), (-0.011, 1.5645))]
        else:
            linie += list(reversed(teil))
    E.glied(bm, linie, [(0.0026, 0.0026)] * len(linie), Z, seg=6, mat=0)
    oben, unten = von_vorn(0, 1.580)[0], von_vorn(0, 1.5680)[0]
    E.glied(bm, [oben - Y * 0.0006, unten - Y * 0.0006], [(0.0022, 0.0022)] * 2, X, seg=6, mat=0)
    return E.objekt('Gesicht', bm, ['dunkel', 'auge', 'glanz', 'nase', 'pelz'])


# =============================================================================
# Haende und Pfoten
# =============================================================================

def hand_bauen(s):
    """Pranke: breite Handwurzel, die den Unterarm fortsetzt, vier kraeftige, gekruemmte Finger
    und Daumen mit langen Krallen; die Handflaeche zeigt zum Koerper."""
    hand = arm_punkte(s)[2]
    f, innen, vorn = hand_achsen(s)

    def richtung(grad, spreiz):
        w = math.radians(grad)
        return (f * math.cos(w) + innen * math.sin(w) + vorn * spreiz).normalized()

    def gleich(*r):
        return [(x, x) for x in r]

    bm, kr = bmesh.new(), bmesh.new()
    # Handwurzel und Mittelhand: (Breite, Dicke); beginnt mit dem Querschnitt des Unterarms
    E.glied(bm, [hand - f * 0.035, hand - f * 0.005, hand + f * 0.030, hand + f * 0.070, hand + f * 0.106],
            [(0.036, 0.031), (0.037, 0.030), (0.046, 0.027), (0.054, 0.024), (0.047, 0.019)], innen, seg=16)
    for ab, lang, start, spreiz in ((0.0375, 0.062, 0.096, 0.22), (0.0125, 0.070, 0.107, 0.07),
                                    (-0.0125, 0.066, 0.106, -0.07), (-0.0375, 0.054, 0.094, -0.22)):
        basis = hand + f * start + vorn * ab
        r1, r2, r3, r4 = richtung(16, spreiz), richtung(46, spreiz), richtung(70, spreiz * 0.6), richtung(102, spreiz * 0.4)
        p1 = basis + r1 * lang * 0.52
        p2 = p1 + r2 * lang * 0.48
        E.glied(bm, [basis - f * 0.028, basis, p1, p2], gleich(0.0150, 0.0148, 0.0135, 0.0112), vorn, seg=10)
        k1 = p2 + r3 * 0.014
        E.glied(kr, [p2 - r2 * 0.008, k1, k1 + r4 * 0.016, k1 + r4 * 0.030], gleich(0.0095, 0.0078, 0.0048, 0.0008), vorn, seg=8)
    basis = hand + f * 0.045 + vorn * 0.044 + innen * 0.010
    r1 = (f * 0.50 + vorn * 0.75 + innen * 0.30).normalized()
    r2 = (f * 0.78 + vorn * 0.35 + innen * 0.50).normalized()
    r3 = (f * 0.60 + vorn * 0.10 + innen * 0.80).normalized()
    p1 = basis + r1 * 0.038
    p2 = p1 + r2 * 0.028
    E.glied(bm, [basis - r1 * 0.022, basis, p1, p2], gleich(0.0170, 0.0165, 0.0145, 0.0118), innen, seg=10)
    k1 = p2 + r2 * 0.012
    E.glied(kr, [p2 - r2 * 0.008, k1, k1 + r3 * 0.015, k1 + r3 * 0.028], gleich(0.0098, 0.0080, 0.0048, 0.0008), innen, seg=8)
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Hand' + e, bm, ['pelz_hell'])
    netz(ob, 0.003, 4, 0.5, 0.0010)
    ob.data.materials.clear()
    ob.data.materials.append(E.material('pelz_hell'))
    return ob, E.objekt('Krallen_Hand' + e, kr, ['kralle'])


def pfote_bauen(s):
    """Pfote: grosser Ballen, vier kraeftige Zehen, lange Krallen. Liegt flach am Boden und haengt
    am Zehenknochen."""
    L, dr = fuss_lage(s)
    bm, kr = bmesh.new(), bmesh.new()
    E.kugel(bm, L(0, -0.108, 0.058), (0.042, 0.046, 0.048), dr)
    E.kugel(bm, L(0, -0.152, 0.042), (0.062, 0.066, 0.042), dr)
    for lx, ly in ((-0.047, -0.212), (-0.016, -0.228), (0.016, -0.228), (0.047, -0.212)):
        faecher = Matrix.Rotation(lx * 3.2, 3, 'Z')
        E.kugel(bm, L(lx, ly, 0.029), (0.0185, 0.044, 0.029), dr @ faecher)
        vor = faecher @ V(0, -1, 0)
        p = V(lx, ly, 0.0) + vor * 0.030
        E.glied(kr, [L(p.x, p.y, 0.036), L(p.x + vor.x * 0.022, p.y + vor.y * 0.022, 0.030),
                     L(p.x + vor.x * 0.040, p.y + vor.y * 0.040, 0.016), L(p.x + vor.x * 0.052, p.y + vor.y * 0.052, 0.003)],
                [(0.0105, 0.0105), (0.0085, 0.0085), (0.0052, 0.0052), (0.0008, 0.0008)], dr @ X, seg=8)
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Pfote' + e, bm, ['pelz_hell'])
    netz(ob, 0.003, 4, 0.5, 0.0010)
    for v in ob.data.vertices:
        if v.co.z < 0.0:
            v.co.z = 0.0
    ob.data.materials.clear()
    ob.data.materials.append(E.material('pelz_hell'))
    return ob, E.objekt('Krallen_Pfote' + e, kr, ['kralle'])


# =============================================================================
# Schmuck: Halsband und zwei Armreife tragen die Stammesfarbe
# =============================================================================

def halsband_bauen():
    z0, z1 = HALSBAND_Z
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, 0.008, z), X, Y, r, r * 1.04, 28) for z, r in
                ((z0, 0.054), (z0 + 0.007, 0.0615), (z1 - 0.007, 0.0615), (z1, 0.054))])
    band = E.objekt('Halsband', bm, [E.STAMMESFARBE])
    bm = bmesh.new()
    y = 0.008 - 0.0615 * 1.04
    E.kugel(bm, V(0, y - 0.003, z0 + 0.002), (0.0050, 0.0050, 0.0090), seg=8)             # Oese
    E.kugel(bm, V(0, y - 0.006, z0 - 0.019), (0.0150, 0.0042, 0.0150), seg=14)            # Marke
    return band, E.objekt('Marke', bm, ['gold'])


def armreif_bauen(s):
    hand = arm_punkte(s)[2]
    f = hand_achsen(s)[0]
    a, b = hand - f * 0.086, hand - f * 0.022
    bm = bmesh.new()
    E.glied(bm, [a, a + f * 0.007, b - f * 0.007, b], [(0.040, 0.043), (0.0495, 0.0525), (0.0435, 0.0470), (0.034, 0.038)], Y, seg=24)
    return E.objekt('Armreif' + ('.L' if s > 0 else '.R'), bm, [E.STAMMESFARBE])


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen(rute=None):
    """Dieselben Knochennamen wie die Fusseinheiten (bewegung.py), dazu die Rute. foot ist der
    Mittelfuss (Sprunggelenk bis Ballen), toe die Pfote. Die Schurzknochen verformen nichts.
    rute: Funktion wie rute_punkt fuer eine andere Rute (Fuchsmagierin), sonst die der Werwoelfin."""
    rute = rute or rute_punkt
    k = [
        ('hips', None, V(0, 0.012, 0.925), V(0, 0.004, 1.050)),
        ('spine', 'hips', V(0, 0.004, 1.050), V(0, -0.006, 1.210)),
        ('chest', 'spine', V(0, -0.006, 1.210), V(0, 0.006, 1.415)),
        ('neck', 'chest', V(0, 0.009, 1.425), KOPF_FUSS.copy()),
        ('head', 'neck', KOPF_FUSS.copy(), V(0, 0.004, 1.715)),
        ('flap_front', 'hips', V(0, -0.100, 0.930), V(0, -0.100, 0.700)),
        ('flap_back', 'hips', V(0, 0.140, 0.930), V(0, 0.140, 0.700)),
    ]
    vor = 'hips'
    for i, (a, b) in enumerate(((0, 2), (2, 4), (4, 5.5), (5.5, 7))):
        k.append(('tail%d' % (i + 1), vor, rute(a)[0], rute(b)[0]))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s)
        L = fuss_lage(s)[0]
        k += [
            ('shoulder' + e, 'chest', V(0.030 * s, 0.004, 1.385), schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * 0.095),
            ('thigh' + e, 'hips', hu, kn),
            ('shin' + e, 'thigh' + e, kn, kc),
            ('foot' + e, 'shin' + e, kc, L(*BALLEN)),
            ('toe' + e, 'foot' + e, L(*BALLEN), L(0, -0.262, 0.028)),
        ]
    arm = bpy.data.armatures.new('Skelett')
    ob = bpy.data.objects.new('Skelett', arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for name, eltern, kopf, ende in k:
        b = arm.edit_bones.new(name)
        b.head, b.tail = kopf, ende
        b.roll = 0.0
        if eltern:
            b.parent = arm.edit_bones[eltern]
            b.use_connect = (arm.edit_bones[eltern].tail - kopf).length < 1e-5
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in ('flap_front', 'flap_back'):
        arm.bones[n].use_deform = False
    return ob


def _alle(ob, knochen):
    g = ob.vertex_groups.new(name=knochen)
    g.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')


def figur_bauen():
    rumpf = rumpf_bauen()
    skelett = skelett_bauen()
    bpy.ops.object.select_all(action='DESELECT')
    rumpf.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    leer = sum(1 for v in rumpf.data.vertices if not v.groups)
    E.log('  Gewichte: %d Gruppen, %d Punkte ohne Gewicht' % (len(rumpf.vertex_groups), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    # starre Teile aus Fell: Kopf, Ohren, Haende, Pfoten -> in den Koerper fuegen
    kopf = kopf_bauen()
    bpy.context.view_layer.update()
    gesicht = gesicht_bauen(kopf)
    ohren, innenohr = ohren_bauen()
    fell = [(kopf, 'head'), (ohren, 'head')]
    teile = [(gesicht, 'head'), (innenohr, 'head')]
    for s, e in ((1, '.L'), (-1, '.R')):
        hand, krallen = hand_bauen(s)
        fell.append((hand, 'hand' + e))
        teile.append((krallen, 'hand' + e))
        pfote, krallen = pfote_bauen(s)
        fell.append((pfote, 'toe' + e))
        teile.append((krallen, 'toe' + e))
        teile.append((armreif_bauen(s), 'forearm' + e))
    band, marke = halsband_bauen()
    teile += [(band, 'neck'), (marke, 'neck')]
    bpy.ops.object.select_all(action='DESELECT')
    for ob, knochen in fell:
        _alle(ob, knochen)
        ob.select_set(True)
    rumpf.select_set(True)
    bpy.context.view_layer.objects.active = rumpf
    bpy.ops.object.join()
    koerper = rumpf
    koerper.data.polygons.foreach_set('use_smooth', [True] * len(koerper.data.polygons))
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    E.log('  Koerper: %d Punkte, %d Flaechen, %d ohne Gewicht, Materialien %s' % (
        len(koerper.data.vertices), len(koerper.data.polygons), leer, [m.name for m in koerper.data.materials]))
    for ob, knochen in teile:
        E.starr(ob, skelett, knochen)
    alle = [koerper] + [ob for ob, _ in teile]
    E.log('  Teile:', ', '.join(o.name for o in alle))
    skelett.hide_render = True
    return E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, HOCKE, {o.name: o for o in alle})


def kopf_bilder(name, kam, ton='blau'):
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten."""
    teile = []
    for drehung in (0, 35, 90, 145):
        E.kamera_stellen(kam, drehung, 6, V(0, -0.03, 1.650), 0.56, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), E.np.concatenate(teile, axis=1))
