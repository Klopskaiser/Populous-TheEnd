# -*- coding: utf-8 -*-
"""Drachenmaid: Echsenfrau, eine der Schamaninnen (wird von einheit_bauen.py geladen).

Vorgaben des Auftraggebers (2026-12-19): kein Maid-Kostuem, sondern eine weibliche Echse,
schlank, hochgewachsen, elegant; die langen Beine sollen zu sehen sein; sie traegt nur einen
kurzen Poncho. Erst der Entwurf des Modells, dann die Animationen. Was darueber hinaus gewaehlt
ist, steht in LIESMICH.md, Abschnitt "Drachenmaid".

Aufbau wie bei der Werwoelfin (wolf.py), aber mit eigenen Massen: Rumpf, Arme, Beine und der
lange Schwanz sind eine Haut (Voxel-Netz, Gewichte aus Bone Heat); Kopf, Haende und Fuesse sind
feiner gebaut, haengen starr an ihrem Knochen und sind in dasselbe Objekt gefuegt. Hoerner,
Krallen und Gesicht sind eigene starre Teile. Der Poncho ist eine Schale um den Rumpf (Strahlen
auf den Koerper ohne Arme): oben liegt er auf Schultern und Brust, darunter faellt er gerade;
seitlich offen fuer die Arme, hinten kuerzer, damit der Schwanz frei bleibt.

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import fuchs as F
import wolf as W

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# =============================================================================
# Farben (sRGB). Alle Namen mit dm_, damit sie keine Farbe einer anderen Einheit ueberschreiben.
# =============================================================================

FARBEN = {
    'dm_schuppe': '#3E8A72',    # Jadegruen
    'dm_hell': '#D8E2C0',       # Kehle, Bauch, Unterkiefer
    'dm_dunkel': '#22564A',     # Scheitel, Nackenkamm, Rueckenstreif, Ringe am Schwanz
    'dm_horn': '#3A3340',       # Hoerner und Krallen
    'dm_borte': '#5A2E46',      # Borten, Streifen und Fransen des Ponchos
    'dm_maul': '#4A1820',       # Maulinneres: der Streifen an der Maullinie, der sich beim Oeffnen dehnt
}
SCHUPPEN = ['dm_schuppe', 'dm_hell', 'dm_dunkel']       # Materialindex 0, 1, 2
# zwischen den Schuppentoenen zieht der Renderer keine Linie (eingehaengt in einheit_bauen.OHNE_GRENZEN)
OHNE_GRENZEN = (('dm_dunkel', 'dm_schuppe', 'dm_hell'),)

# =============================================================================
# Masse (Meter), der Kopf vor dem Versetzen nach KOPF_FUSS (kopf_s). Form nach dem Vorlagenbild des
# Auftraggebers (2026-12-19): Sanduhr, kraeftige Oberschenkel, duenne Unterschenkel, langer Hals, kleiner Kopf.
# =============================================================================

# Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y); schlanker und laenger als die Werwoelfin
RUMPF = [
    (0.880, 0.060, 0.060, 0.012),
    (0.920, 0.130, 0.090, 0.014),
    (0.970, 0.168, 0.104, 0.018),
    (1.020, 0.176, 0.106, 0.018),
    (1.075, 0.160, 0.096, 0.012),
    (1.130, 0.122, 0.080, 0.002),
    (1.185, 0.092, 0.068, -0.004),
    (1.235, 0.088, 0.066, -0.006),
    (1.290, 0.104, 0.076, -0.006),
    (1.340, 0.128, 0.088, -0.004),
    (1.390, 0.142, 0.092, 0.000),
    (1.435, 0.140, 0.084, 0.004),
    (1.473, 0.112, 0.070, 0.008),
    (1.500, 0.062, 0.054, 0.010),
]
RUMPF_EXP = 2.2
# Hals: lang, duenn, nach oben leicht nach vorn geneigt
HALS = ((1.435, 0.060, 0.010), (1.495, 0.045, 0.004), (1.555, 0.035, -0.004), (1.615, 0.031, -0.012),
        (1.675, 0.030, -0.020), (1.715, 0.030, -0.024), (1.745, 0.030, -0.027))
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.152, 0.004, 1.430)
OBERARM, UNTERARM = 0.3135, 0.2915      # 10 % laenger als im ersten Entwurf (0,285 / 0,265)
HUEFTE = V(0.098, 0.012, 0.990)
KNIE = V(0.086, -0.066, 0.645)          # die Knie stehen enger als die Hueften
HOCKE = V(0.098, 0.088, 0.400)          # Sprunggelenk; fuer die Bewegungen der "Knoechel"
FUSS_AUSSEN = math.radians(10)
BALLEN = (0.0, -0.100, 0.045)
KOPF_BAU = V(0.0, 0.004, 1.668)        # um diesen Punkt sind KOPF und Hoerner gezeichnet
KOPF_FUSS = V(0.0, -0.026, 1.705)       # dort sitzt der Kopf: auf dem langen, duennen, vorgeneigten Hals
KOPF_MASS = 0.98                        # klein auf dem langen Hals
# Schwanz: (y, z, Radius) von der Wurzel zur Spitze; haengt hinten herab und liegt am Ende am Boden
SCHWANZ = [
    (0.070, 1.000, 0.062), (0.150, 0.955, 0.060), (0.225, 0.870, 0.052), (0.285, 0.755, 0.045),
    (0.335, 0.615, 0.038), (0.380, 0.470, 0.032), (0.420, 0.330, 0.026), (0.460, 0.200, 0.021),
    (0.500, 0.095, 0.016), (0.545, 0.040, 0.012), (0.600, 0.022, 0.009), (0.650, 0.020, 0.006),
]
SCHWANZ_KNOCHEN = ((0, 2), (2, 4.5), (4.5, 7.5), (7.5, 11))
# Kopf, von hinten nach vorn: (y, Oberkante z, Unterkante z, halbe Breite); lange, flache Schnauze
KOPF = [
    (0.085, 1.745, 1.705, 0.022),
    (0.072, 1.778, 1.672, 0.048),
    (0.048, 1.798, 1.656, 0.063),
    (0.015, 1.806, 1.650, 0.068),
    (-0.020, 1.804, 1.650, 0.066),
    (-0.048, 1.794, 1.652, 0.058),
    (-0.072, 1.778, 1.656, 0.049),
    (-0.096, 1.762, 1.660, 0.041),
    (-0.122, 1.749, 1.665, 0.035),
    (-0.146, 1.738, 1.670, 0.029),
    (-0.164, 1.728, 1.676, 0.022),
    (-0.176, 1.716, 1.684, 0.013),
    (-0.182, 1.704, 1.692, 0.005),
]
# heller Bauch vorn und dunkler Rueckenstreif: (z, halbe Breite). Der helle Bauch endet deutlich ueber
# der Hueftbeuge, sonst zeigt sich unter dem kurzen Poncho ein heller Fleck (auch beim Vorbeugen).
BAUCH = [(1.100, 0.0), (1.150, 0.036), (1.200, 0.056), (1.250, 0.058), (1.330, 0.080),
         (1.420, 0.070), (1.500, 0.040), (1.700, 0.036)]
RUECKEN = [(1.060, 0.0), (1.120, 0.014), (1.300, 0.020), (1.450, 0.026), (1.540, 0.022), (1.700, 0.018)]

# Poncho
PONCHO_OBEN = 1.513         # Halsausschnitt
PONCHO_PLUS = 0.012         # so weit ueber dem Koerper
SAUM_VORN, SAUM_HINTEN = 1.020, 1.180   # vorn spitz bis knapp unter die Taille, hinten ueber der Schwanzwurzel
SAUM_SEITE = 1.290          # an den Seiten knapp unter den Schultern: der Saum ist eine durchgehende V-Linie
FALL_AB = 1.455             # darunter zieht der Poncho nicht mehr ein (faellt gerade von Schultern und Brust)
# Seiten wie ein Cape: von der Schulter schraeg nach aussen ueber den Oberarm der Ruhepose (Arm 15 Grad ab)
CAPE_X0, CAPE_STEIG = 0.222, 0.34       # noetige Weite zur Seite: CAPE_X0 + CAPE_STEIG * (1,44 - z)
FALL_WEITE = 0.020          # so viel weiter wird er zum Saum hin
FALL_SEITE = 0.030          # die Bahnen werden zu ihren Raendern hin noch weiter (Dreieck des Ponchos)
STREIFEN = ((0.026, 0.044), (0.056, 0.063))   # dunkle Streifen ueber dem Saum (Abstand vom Saum)


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def zack(u):
    return W.zack(u)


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
    """L(x, y, z): Punkt im Fuss (Ursprung unter dem Sprunggelenk am Boden, -y = nach vorn)."""
    kc = sp(HOCKE, s)
    dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
    o = V(kc.x, kc.y, 0)
    return (lambda x, y, z: o + dr @ V(x, y, z)), dr


def schwanz_punkt(t):
    """Mittelpunkt, Richtung und Radius des Schwanzes; t = 0 .. len(SCHWANZ) - 1."""
    i = min(int(t), len(SCHWANZ) - 2)
    k = t - i
    a, b = SCHWANZ[i], SCHWANZ[i + 1]
    c = V(0, a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
    return c, V(0, b[0] - a[0], b[1] - a[1]).normalized(), a[2] + (b[2] - a[2]) * k


def toenen(ob, fn, mats=SCHUPPEN):
    me = ob.data
    me.materials.clear()
    for n in mats:
        me.materials.append(E.material(n))
    me.polygons.foreach_set('material_index', [fn(p.center) for p in me.polygons])


# =============================================================================
# Rumpf, Arme, Beine, Schwanz
# =============================================================================

def rumpf_bauen():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, rx, ry, 28, RUMPF_EXP) for z, rx, ry, cy in RUMPF])
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, r, r * 1.04, 16) for z, r, cy in HALS])
    # Schwanz
    E.glied(bm, [V(0, y, z) for y, z, r in SCHWANZ], [(r, r) for y, z, r in SCHWANZ], X, seg=18)
    # Nackenkamm: kleine Zacken hinten am Hals, nach hinten oben
    for z in (1.550, 1.600, 1.650, 1.700):
        y = E.tabelle([(a, c + r) for a, r, c in HALS], z)[0] - 0.004
        W.buschel(bm, V(0, y, z), V(0, y + 0.030, z + 0.016), 0.013, flach=0.45, ref=X)
    for s in (1, -1):
        E.kugel(bm, V(0.060 * s, -0.070, 1.365), (0.054, 0.045, 0.050))           # Brust
        E.kugel(bm, V(0.072 * s, 0.062, 0.995), (0.090, 0.080, 0.092))            # Gesaess, breite Hueften
        E.kugel(bm, V(0.064 * s, 0.064, 1.360), (0.044, 0.022, 0.058))            # Schulterblatt
        # Schulterguertel: Kappenmuskel, Schluesselbein, Fuellung zur Achsel (wie bei der Werwoelfin)
        E.kugel(bm, V(0.070 * s, 0.018, 1.461), (0.060, 0.040, 0.025), Matrix.Rotation(math.radians(22 * s), 3, 'Y'))
        E.glied(bm, [V(0.018 * s, -0.052, 1.463), V(0.075 * s, -0.044, 1.460), V(0.132 * s, -0.022, 1.451)],
                [(0.010, 0.010)] * 3, Z, seg=8)
        E.kugel(bm, V(0.112 * s, 0.006, 1.425), (0.054, 0.050, 0.040))
        # Arm: schlank, lange Unterarme
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        oben = V(math.sin(ARM_WINKEL) * s, 0.0, math.cos(ARM_WINKEL))
        am_arm = Matrix((oben, Y, d)).transposed()
        am_unterarm = Matrix((oben, Y, f)).transposed()
        E.kugel(bm, schulter + d * 0.032 + oben * 0.004, (0.040, 0.044, 0.064), am_arm)
        E.glied(bm,
                [schulter - d * 0.03, schulter + d * 0.06, schulter + d * 0.15, schulter + d * 0.23, ellbogen,
                 ellbogen + f * 0.07, ellbogen + f * 0.15, hand - f * 0.04, hand + f * 0.012],
                [(0.037, 0.039), (0.037, 0.039), (0.034, 0.037), (0.030, 0.032), (0.028, 0.030),
                 (0.031, 0.033), (0.027, 0.029), (0.022, 0.024), (0.020, 0.023)], Y)
        E.kugel(bm, ellbogen + f * 0.080 + oben * 0.006, (0.029, 0.030, 0.066), am_unterarm)
        # Bein: langer Oberschenkel, Unterschenkel nach hinten zum Sprunggelenk, langer Mittelfuss
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s)
        ba = fuss_lage(s)[0](*BALLEN)
        E.glied(bm,
                [hu.lerp(kn, -0.04), hu.lerp(kn, 0.22), hu.lerp(kn, 0.52), hu.lerp(kn, 0.80), kn + V(0, -0.004, 0),
                 kn.lerp(kc, 0.28) + V(0, 0.008, 0), kn.lerp(kc, 0.62) + V(0, 0.005, 0), kc,
                 kc.lerp(ba, 0.30), kc.lerp(ba, 0.68), ba, ba + (ba - kc).normalized() * 0.02],
                [(0.096, 0.102), (0.094, 0.100), (0.074, 0.082), (0.054, 0.061), (0.043, 0.049),
                 (0.040, 0.050), (0.034, 0.043), (0.029, 0.037),
                 (0.026, 0.031), (0.025, 0.030), (0.027, 0.030), (0.025, 0.028)], Y)
        am_schenkel = Matrix.Rotation(math.radians(-12), 3, 'X')
        E.kugel(bm, hu.lerp(kn, 0.36) + V(0.004 * s, -0.040, 0), (0.060, 0.048, 0.130), am_schenkel)
        E.kugel(bm, hu.lerp(kn, 0.30) + V(0.036 * s, -0.004, 0), (0.048, 0.062, 0.120), am_schenkel)
        E.kugel(bm, kn.lerp(kc, 0.30) + V(0, 0.024, 0.012), (0.031, 0.030, 0.066), Matrix.Rotation(math.radians(31), 3, 'X'))
        E.kugel(bm, kn + V(0, -0.036, 0.000), (0.028, 0.020, 0.034))             # Knie
        E.kugel(bm, kc + V(0, 0.020, 0.010), (0.024, 0.026, 0.034))              # Ferse am Sprunggelenk
    roh = E.objekt('Koerper', bm, ['dm_schuppe'])
    W.netz(roh, 0.006, 10, 0.7, 0.003)
    toenen(roh, ton_koerper)
    E.log('  Rumpf: %d Punkte, %d Flaechen' % (len(roh.data.vertices), len(roh.data.polygons)))
    return roh


def _schwanz_t(c):
    """Naechste Stelle t auf der Mittellinie des Schwanzes und der Abstand dorthin."""
    best = (0.0, 9.0)
    for i in range(221):
        t = i * (len(SCHWANZ) - 1) / 220
        d = (c - schwanz_punkt(t)[0]).length
        if d < best[1]:
            best = (t, d)
    return best


def ton_koerper(c):
    """0 Jade, 1 hell, 2 dunkel."""
    x, y, z = abs(c.x), c.y, c.z
    if x > 0.20 and z > 1.0:                    # Arm
        return 0
    if y > 0.16 and x < 0.09 and z < 1.06:      # Schwanz: dunkle Ringe zur Spitze hin, Unterseite hell
        t, d = _schwanz_t(c)
        if t > 2.2 and (t * 1.15) % 1.0 < 0.20:
            return 2
        mitte, tang, r = schwanz_punkt(t)
        unten = V(0, tang.z, -tang.y)           # quer zum Schwanz, zum Koerper/Boden hin
        if t > 1.0 and (c - mitte).dot(unten) > 0.55 * r:
            return 1
        return 0
    if z < 0.90:                                # Beine
        return 0
    if z > 1.435:                               # Hals: Kehle hell, Kamm dunkel
        if y < 0.0 and x < 0.036 + 0.010 * zack(z / 0.04):
            return 1
        return 2 if y > 0.040 and x < 0.020 else 0
    rx, ry, cy = E.tabelle(RUMPF, z)
    bauch = E.tabelle(BAUCH, z)[0]              # die Zacken laufen mit der Breite aus, sonst bleibt ein Strich
    if y < cy - 0.10 * ry and x < bauch + 0.012 * zack(z / 0.045) * min(1.0, bauch / 0.03):
        return 1
    if y > cy + 0.30 * ry and x < E.tabelle(RUECKEN, z)[0] + 0.008 * zack(z / 0.05):
        return 2
    return 0


# =============================================================================
# Kopf, Hoerner, Gesicht
# =============================================================================

def kopf_s(ob):
    for v in ob.data.vertices:
        v.co = KOPF_FUSS + (v.co - KOPF_BAU) * KOPF_MASS
    return ob


def maul_z(y):
    """Hoehe der Maullinie an der Seite (vor der Vergroesserung)."""
    if y < -0.020:
        return 1.672 + (-0.020 - y) / 0.160 * 0.018
    return 1.672 - (y + 0.020) * 0.45


def kopf_bauen():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, y, (zt + zb) / 2), X, Z, rx, (zt - zb) / 2, 28, 2.1) for y, zt, zb, rx in KOPF])
    for s in (1, -1):
        E.kugel(bm, V(0.042 * s, -0.050, 1.789), (0.022, 0.042, 0.009))         # Brauenwulst, flach
        E.kugel(bm, V(0.048 * s, -0.004, 1.684), (0.022, 0.040, 0.022))         # Kieferwinkel
        # Wangenzacken: zwei kleine, nach hinten unten
        W.buschel(bm, V(0.058 * s, 0.032, 1.704), V(0.090 * s, 0.084, 1.684), 0.013, flach=0.5, ref=Y)
        W.buschel(bm, V(0.052 * s, 0.048, 1.684), V(0.076 * s, 0.096, 1.654), 0.011, flach=0.5, ref=Y)
    for y, z in ((0.050, 1.792), (0.074, 1.770)):                               # Kamm am Hinterkopf
        W.buschel(bm, V(0, y, z), V(0, y + 0.030, z + 0.012), 0.012, flach=0.45, ref=X)
    kopf = E.objekt('Kopf', bm, ['dm_schuppe'])
    W.netz(kopf, 0.0035, 5, 0.5, 0.0012)
    toenen(kopf, ton_kopf)
    return kopf_s(kopf)


KIEFER_DREH = V(0.0, 0.004, 1.672)      # Drehpunkt des Unterkiefers (vor dem Versetzen, kopf_s)
KIEFER_SPITZE = V(0.0, -0.176, 1.676)


def K(v):
    """Punkt des Kopfes (wie gezeichnet) an seinen Platz auf dem Hals."""
    return KOPF_FUSS + (v - KOPF_BAU) * KOPF_MASS


def kiefer_gewichte(kopf):
    """Unter der Maullinie haengt der Kopf am Unterkiefer (jaw), darueber am Kopf; vor dem
    Kieferwinkel ist die Grenze hart. Die Flaechen, die ueber die Grenze reichen, sind ein schmaler
    Streifen an der Maullinie: sie bekommen die Farbe des Maulinneren und dehnen sich beim Oeffnen
    zum offenen Maul."""
    me = kopf.data
    w = []
    for v in me.vertices:
        b = KOPF_BAU + (v.co - KOPF_FUSS) / KOPF_MASS
        w.append(E.stufe(0.016, -0.024, b.y) if b.z < maul_z(b.y) else 0.0)
    gk, gj = kopf.vertex_groups.new(name='head'), kopf.vertex_groups.new(name='jaw')
    for i, x in enumerate(w):
        if x < 0.999:
            gk.add([i], 1.0 - x, 'REPLACE')
        if x > 0.001:
            gj.add([i], x, 'REPLACE')
    me.materials.append(E.material('dm_maul'))
    maul = len(me.materials) - 1
    n = 0
    for f in me.polygons:
        ws = [w[i] for i in f.vertices]
        if max(ws) - min(ws) > 0.5:
            f.material_index = maul
            n += 1
    E.log('  Kiefer: %d Punkte am Unterkiefer, %d Flaechen Maulstreifen' % (sum(1 for x in w if x > 0.5), n))


def ton_kopf(c):
    x, y, z = abs(c.x), c.y, c.z
    if z < maul_z(y) - 0.002:                   # Unterkiefer und Kehle hell
        return 1
    if z > 1.782 and x < 0.024 + 0.008 * zack(y / 0.028) and y > -0.15:     # Scheitelstreif
        return 2
    if y > 0.040 and z > 1.76:                  # Hinterkopf und Kamm
        return 2
    return 0


def hoerner_bauen():
    """Zwei lange Hoerner nach hinten, darunter zwei kleine."""
    bm = bmesh.new()
    for s in (1, -1):
        E.glied(bm, [V(0.030 * s, 0.006, 1.786), V(0.042 * s, 0.062, 1.810), V(0.054 * s, 0.124, 1.822),
                     V(0.063 * s, 0.182, 1.816), V(0.070 * s, 0.230, 1.798)],
                [(0.017, 0.019), (0.015, 0.016), (0.011, 0.012), (0.007, 0.007), (0.0015, 0.0015)], Z, seg=12)
        E.glied(bm, [V(0.054 * s, 0.030, 1.748), V(0.074 * s, 0.084, 1.752), V(0.088 * s, 0.130, 1.740)],
                [(0.010, 0.011), (0.006, 0.006), (0.0012, 0.0012)], Z, seg=10)
    return kopf_s(E.objekt('Hoerner', bm, ['dm_horn']))


def gesicht_bauen(kopf):
    """Augen (bernstein, Schlitzpupille, schraeg nach vorn), Nasenloecher, lange Maullinie."""
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(kopf, dg)
    KM = KOPF_MASS

    def K(x, y, z):
        return KOPF_FUSS + (V(x, y, z) - KOPF_BAU) * KM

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

    bm = bmesh.new()        # Materialien: 0 dunkel, 1 auge, 2 glanz, 3 Schuppe (Lid)
    for s in (1, -1):
        p = K(0.052 * s, -0.044, 1.770)
        ort, n = treffer(p + V(0.30 * s, -0.30, 0.0), V(-s, 1.0, 0.0).normalized())
        n = (n + V(0.55 * s, -1.0, 0.10).normalized()).normalized()
        u = Z.cross(n).normalized()
        dreh = Matrix.Rotation(math.radians(8 * s), 3, n) @ Matrix((u, n, n.cross(u))).transposed()
        bu, bv = dreh.col[0], dreh.col[2]
        E.kugel(bm, ort - n * 0.0010, (0.0170 * KM, 0.0045, 0.0110 * KM), dreh, 16, mat=0)
        E.kugel(bm, ort - n * 0.0002, (0.0128 * KM, 0.0048, 0.0090 * KM), dreh, 16, mat=1)
        E.kugel(bm, ort + n * 0.0005, (0.0022 * KM, 0.0050, 0.0080 * KM), dreh, 12, mat=0)       # Schlitzpupille
        E.kugel(bm, ort + n * 0.0012 - bu * 0.0040 * s + bv * 0.0022, (0.0024 * KM, 0.0045, 0.0024 * KM), dreh, 8, mat=2)
        E.kugel(bm, ort + n * 0.0034 + bv * 0.0118 * KM, (0.0185 * KM, 0.0060, 0.0062 * KM), dreh, 16, mat=3)
        ort, _ = von_vorn(0.010 * s, 1.706)                                           # Nasenloch
        E.kugel(bm, ort - Y * 0.0004, (0.0034 * KM, 0.0030, 0.0022 * KM), seg=10, mat=0)
    # Maul: von Kieferwinkel zu Kieferwinkel um die Schnauzenspitze
    seite = [(y, maul_z(y)) for y in (-0.010, -0.040, -0.075, -0.105, -0.135, -0.158, -0.172)]
    linie = []
    for s in (1, -1):
        teil = [von_der_seite(s, y, z)[0] + X * s * 0.0006 for y, z in seite]
        if s > 0:
            linie += teil + [von_vorn(x, z)[0] - Y * 0.0006 for x, z in ((0.006, 1.690), (-0.006, 1.690))]
        else:
            linie += list(reversed(teil))
    E.glied(bm, linie, [(0.0022, 0.0022)] * len(linie), Z, seg=6, mat=0)
    return E.objekt('Gesicht', bm, ['dunkel', 'auge', 'glanz', 'dm_schuppe'])


def dorn_bauen(s):
    """Kleiner dunkler Dorn am Ellbogen, nach hinten; haengt am Unterarm."""
    schulter, ellbogen, hand, d, f = arm_punkte(s)
    fuss = ellbogen + Y * 0.020 + f * 0.010
    r = (Y * 0.9 - f * 0.45).normalized()
    bm = bmesh.new()
    E.glied(bm, [fuss - r * 0.010, fuss + r * 0.018, fuss + r * 0.036],
            [(0.0085, 0.0085), (0.0050, 0.0050), (0.0008, 0.0008)], d, seg=8)
    return E.objekt('Dorn' + ('.L' if s > 0 else '.R'), bm, ['dm_horn'])


# =============================================================================
# Haende und Fuesse
# =============================================================================

HAND_GROESSE = 1.25         # Klauenhaende: so viel groesser als im ersten Entwurf
FUSS_GROESSE = 1.25         # Fuesse ebenso, um den Ballen


def groesser(co, hand, f):
    """Vergroessert die Hand um HAND_GROESSE, am Handgelenk weich auf 1 auslaufend (dort setzt
    der Unterarm an)."""
    t = (co - hand).dot(f)
    k = 1.0 + (HAND_GROESSE - 1.0) * E.stufe(-0.025, 0.035, t)
    achse = hand + f * t
    return hand + f * (t * k if t > 0 else t) + (co - achse) * k


def fuss_punkt(s, x, y, z):
    """Punkt des Fusses (Masse wie in fuss_lage) nach dem Vergroessern um den Ballen."""
    b = V(*BALLEN)
    return fuss_lage(s)[0](*(b + (V(x, y, z) - b) * FUSS_GROESSE))


def hand_bauen(s):
    """Schlanke Echsenhand: drei lange Finger und ein Daumen, kleine dunkle Krallen."""
    hand = arm_punkte(s)[2]
    f, innen, vorn = hand_achsen(s)

    def richtung(grad, spreiz):
        w = math.radians(grad)
        return (f * math.cos(w) + innen * math.sin(w) + vorn * spreiz).normalized()

    def gleich(*r):
        return [(x, x) for x in r]

    bm, kr = bmesh.new(), bmesh.new()
    E.glied(bm, [hand - f * 0.032, hand - f * 0.004, hand + f * 0.028, hand + f * 0.058, hand + f * 0.080],
            [(0.025, 0.023), (0.026, 0.022), (0.032, 0.019), (0.035, 0.016), (0.030, 0.013)], innen, seg=16)
    for ab, lang, start, spreiz in ((0.020, 0.074, 0.072, 0.16), (0.0, 0.084, 0.080, 0.0), (-0.020, 0.072, 0.072, -0.16)):
        basis = hand + f * start + vorn * ab
        r1, r2, r3 = richtung(8, spreiz), richtung(26, spreiz), richtung(48, spreiz * 0.6)
        p1 = basis + r1 * lang * 0.55
        p2 = p1 + r2 * lang * 0.45
        E.glied(bm, [basis - f * 0.022, basis, p1, p2], gleich(0.0105, 0.0102, 0.0090, 0.0074), vorn, seg=10)
        E.glied(kr, [p2 - r2 * 0.006, p2 + r3 * 0.014, p2 + r3 * 0.032], gleich(0.0070, 0.0046, 0.0007), vorn, seg=8)
    basis = hand + f * 0.030 + vorn * 0.028 + innen * 0.006
    r1 = (f * 0.55 + vorn * 0.70 + innen * 0.25).normalized()
    r2 = (f * 0.80 + vorn * 0.30 + innen * 0.45).normalized()
    p1 = basis + r1 * 0.034
    p2 = p1 + r2 * 0.026
    E.glied(bm, [basis - r1 * 0.018, basis, p1, p2], gleich(0.0115, 0.0110, 0.0098, 0.0080), innen, seg=10)
    E.glied(kr, [p2 - r2 * 0.006, p2 + r2 * 0.014, p2 + r2 * 0.030], gleich(0.0072, 0.0046, 0.0007), innen, seg=8)
    for teil in (bm, kr):
        for v in teil.verts:
            v.co = groesser(v.co, hand, f)
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Hand' + e, bm, ['dm_schuppe'])
    W.netz(ob, 0.0025, 4, 0.5, 0.0008)
    ob.data.materials.clear()
    ob.data.materials.append(E.material('dm_schuppe'))
    return ob, E.objekt('Krallen_Hand' + e, kr, ['dm_horn'])


def fuss_bauen(s):
    """Echsenfuss: Ballen, drei lange Zehen nach vorn, eine kleine innen; dunkle Krallen."""
    dr = fuss_lage(s)[1]
    G = FUSS_GROESSE

    def L(x, y, z):
        return fuss_punkt(s, x, y, z)
    bm, kr = bmesh.new(), bmesh.new()
    E.kugel(bm, L(*BALLEN), (0.032 * G, 0.040 * G, 0.040 * G), dr)
    E.kugel(bm, L(0, -0.128, 0.026), (0.040 * G, 0.040 * G, 0.026 * G), dr)
    for lx, ly, lang in ((-0.026 * s, -0.200, 0.070), (0.0, -0.214, 0.080), (0.026 * s, -0.200, 0.068),
                         (-0.040 * s, -0.130, 0.030)):          # die kleine Zehe innen
        a = V(lx * 0.45, -0.130, 0.030)
        b = V(lx, ly, 0.018)
        vor = (b - a).normalized()
        c = b + vor * lang * 0.35 + V(0, 0, -0.006)
        r0 = 0.0135 if lang > 0.05 else 0.009
        r0 *= G
        E.glied(bm, [L(*a), L(*b), L(*c)], [(r0, r0 * 0.9), (r0 * 0.86, r0 * 0.75), (r0 * 0.72, r0 * 0.62)], dr @ Z, seg=10)
        k1 = c + vor * 0.006
        E.glied(kr, [L(*(k1 + V(0, 0, 0.004))), L(*(k1 + vor * 0.014 + V(0, 0, 0.000))), L(*(k1 + vor * 0.026 + V(0, 0, -0.006)))],
                [(0.0060 * G, 0.0060 * G), (0.0038 * G, 0.0038 * G), (0.0006, 0.0006)], dr @ X, seg=8)
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Fuss' + e, bm, ['dm_schuppe'])
    W.netz(ob, 0.003, 4, 0.5, 0.0010)
    for v in ob.data.vertices:
        if v.co.z < 0.0:
            v.co.z = 0.0
    ob.data.materials.clear()
    ob.data.materials.append(E.material('dm_schuppe'))
    krallen = E.objekt('Krallen_Fuss' + e, kr, ['dm_horn'])
    for v in krallen.data.vertices:
        v.co.z = max(v.co.z, 0.0)
    return ob, krallen


# =============================================================================
# Poncho: Stammesfarbe, dunkle Streifen, Borte und Fransen
# =============================================================================

def saum_z(phi):
    """Hoehe des Saums je Richtung: vorn spitz und tief, zu den Seiten und nach hinten hoeher."""
    d = abs(((phi + math.pi / 2 + math.pi) % (2 * math.pi)) - math.pi)       # Winkel von vorn (-Y), 0 .. pi
    z = SAUM_VORN + (SAUM_HINTEN - SAUM_VORN) * (d / math.pi) ** 1.35
    return z + max(0.0, SAUM_SEITE - z) * abs(math.cos(phi)) ** 2.5          # zu den Armen hin hochgezogen


def koerper_bvh(koerper):
    """BVH aus Rumpf, Hals und Beinen, ohne die Arme (fuer die Schale des Ponchos)."""
    me = koerper.data
    pk = [v.co.copy() for v in me.vertices]
    flaechen = []
    for p in me.polygons:
        c = p.center
        s = 1 if c.x >= 0 else -1
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        r = c - schulter
        t = r.dot(d)
        if t > 0.13 and (r - d * t).length < 0.075 and c.z > 0.95:
            continue
        flaechen.append(list(p.vertices))
    return BVHTree.FromPolygons(pk, flaechen)


def poncho_bauen(koerper, haut, skelett):
    bvh = koerper_bvh(koerper)
    n_phi, zeilen = 112, 72

    def mitte(z):
        return V(0, E.tabelle(RUMPF, min(max(z, 0.90), 1.500))[2], z)

    def z_von(i, j):
        phi = 2 * math.pi * j / n_phi
        return PONCHO_OBEN + (saum_z(phi) - PONCHO_OBEN) * i / (zeilen - 1)

    rad = [[0.0] * n_phi for _ in range(zeilen)]
    for j in range(n_phi):
        phi = 2 * math.pi * j / n_phi
        richtung = V(math.cos(phi), math.sin(phi), 0)
        r_fall = 0.0
        for i in range(zeilen):
            z = z_von(i, j)
            ort, _, _, dist = bvh.ray_cast(mitte(z) + richtung * 0.5, -richtung, 0.5)
            r = (0.06 if ort is None else 0.5 - dist) + PONCHO_PLUS
            if z < FALL_AB:
                r = max(r, r_fall, (CAPE_X0 + CAPE_STEIG * max(0.0, 1.425 - z)) * math.cos(phi) ** 2)
            else:
                r_fall = r
            rad[i][j] = r
    for _ in range(8):                  # senkrecht glaetten: die Schulter ohne Stufe, nie nach innen
        for j in range(n_phi):
            alt = [rad[i][j] for i in range(zeilen)]
            for i in range(1, zeilen - 1):
                if 1.36 < z_von(i, j) < 1.53:
                    rad[i][j] = max(alt[i], (alt[i - 1] + 2 * alt[i] + alt[i + 1]) / 4)
    for _ in range(3):                  # entlang des Umfangs glaetten, nie nach innen
        for i in range(zeilen):
            alt = rad[i][:]
            for j in range(n_phi):
                rad[i][j] = max(alt[j], (alt[j - 1] + 2 * alt[j] + alt[(j + 1) % n_phi]) / 4)

    def punkt(i, j):
        z = z_von(i, j)
        phi = 2 * math.pi * j / n_phi
        t = E.stufe(FALL_AB, saum_z(phi), z)
        r = rad[i][j] + (FALL_WEITE + FALL_SEITE * abs(math.cos(phi)) ** 2) * t
        c = mitte(z)
        return V(c.x + r * math.cos(phi), c.y + r * math.sin(phi), z)

    def behalten(i, j):
        phi = 2 * math.pi * (j + 0.5) / n_phi
        z = (z_von(i, j) + z_von(i + 1, j + 1)) / 2
        return True                     # keine Schnitte: die Arme kommen unter dem hochgezogenen Saum heraus

    bm = bmesh.new()
    E.schale(bm, n_phi, zeilen, punkt, behalten)
    E.rand_glaetten(bm, 3)
    for f in bm.faces:                  # dunkle Streifen ueber dem Saum
        c = f.calc_center_median()
        ab = c.z - saum_z(math.atan2(c.y - mitte(c.z).y, c.x))
        if any(a < ab < b for a, b in STREIFEN):
            f.material_index = 1
    ob = E.objekt('Poncho', bm, [E.STAMMESFARBE, 'dm_borte'], innen=V(0, 0.01, 1.2))
    schleifen = F.randschleifen(ob)
    E.dicke(ob, 0.005, nach_aussen=False)
    gewichte(haut, ob, skelett)
    # Borte an allen Raendern, Fransen am Saum
    bb, fr = bmesh.new(), bmesh.new()
    n_fransen = 0
    for schleife in schleifen:
        F.borte(bb, schleife, 0.0070, 0.0035, 0.002)
        for k, (p, no) in enumerate(schleife):
            phi = math.atan2(p.y - mitte(p.z).y, p.x)
            if k % 3 or abs(p.z - saum_z(phi)) > 0.012 or p.z > 1.2:
                continue
            E.glied(fr, [p + V(0, 0, 0.002), p + V(0, 0, -0.020), p + V(0, 0, -0.036)],
                    [(0.0040, 0.0040), (0.0034, 0.0034), (0.0012, 0.0012)], Y, seg=6)
            n_fransen += 1
    borten = E.objekt('Poncho_Borte', bb, ['dm_borte'])
    gewichte(haut, borten, skelett)
    fransen = E.objekt('Poncho_Fransen', fr, ['dm_borte'])
    gewichte(haut, fransen, skelett)
    E.log('  Poncho: %d Punkte, %d Randschleifen, %d Fransen' % (len(ob.data.vertices), len(schleifen), n_fransen))
    return [ob, borten, fransen]


PONCHO_AM_KOERPER = (1.475, 1.515)       # am Halsausschnitt folgt der Poncho der Haut, sonst haengt er an der Brust
ARM_ANTEIL = 0.6        # die Cape-Seiten ueber den Oberarmen gehen so weit mit dem Oberarm (gehobene Arme heben sie an)


def gewichte(haut, ob, skelett, k=6):
    """Wo der Poncho auf Schultern und Brust liegt, die Gewichte der Haut darunter; wo er frei
    faellt, haengt er an der Brust. Dazwischen gemischt. Die Cape-Seiten ueber den Oberarmen
    folgen zum Teil dem Oberarm (ARM_ANTEIL), sonst stiesse ein gehobener Arm durch."""
    gruppen = {}
    for v in ob.data.vertices:
        a = E.stufe(PONCHO_AM_KOERPER[0], PONCHO_AM_KOERPER[1], v.co.z)
        w = {'chest': 1.0 - a}
        if a > 0:
            nah = {}
            for co, idx, dist in haut.kd.find_n(v.co, k):
                f = 1.0 / (dist + 1e-4)
                for g in haut.ob.data.vertices[idx].groups:
                    n = haut.namen[g.group]
                    nah[n] = nah.get(n, 0.0) + g.weight * f
            summe = sum(nah.values())
            for n, x in nah.items():
                w[n] = w.get(n, 0.0) + a * x / summe
        x_ = abs(v.co.x)
        f = ARM_ANTEIL * E.stufe(0.150, 0.225, x_) * E.stufe(1.445, 1.365, v.co.z)
        if f > 0:
            gesamt = sum(w.values())
            w = {n: x * (1.0 - f) for n, x in w.items()}
            arm_n = 'upper_arm.L' if v.co.x > 0 else 'upper_arm.R'
            w[arm_n] = w.get(arm_n, 0.0) + f * gesamt
        summe = sum(w.values())
        for n, x in w.items():
            if x / summe < 0.01:
                continue
            if n not in gruppen:
                gruppen[n] = ob.vertex_groups.new(name=n)
            gruppen[n].add([v.index], x / summe, 'REPLACE')
    E._binden(ob, skelett)


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen():
    """Dieselben Knochennamen wie die Werwoelfin (bewegung.py), dazu tail1..tail4 am Schwanz und
    jaw (Unterkiefer, fuer den Flammenatem)."""
    k = [
        ('hips', None, V(0, 0.010, 1.020), V(0, 0.004, 1.150)),
        ('spine', 'hips', V(0, 0.004, 1.150), V(0, -0.006, 1.310)),
        ('chest', 'spine', V(0, -0.006, 1.310), V(0, 0.006, 1.465)),
        ('neck', 'chest', V(0, 0.009, 1.473), KOPF_FUSS.copy()),
        ('head', 'neck', KOPF_FUSS.copy(), KOPF_FUSS + V(0, 0, 0.130)),
        ('jaw', 'head', K(KIEFER_DREH), K(KIEFER_SPITZE)),
        ('flap_front', 'hips', V(0, -0.090, 1.020), V(0, -0.090, 0.800)),
        ('flap_back', 'hips', V(0, 0.130, 1.020), V(0, 0.130, 0.800)),
    ]
    vor = 'hips'
    for i, (a, b) in enumerate(SCHWANZ_KNOCHEN):
        k.append(('tail%d' % (i + 1), vor, schwanz_punkt(a)[0], schwanz_punkt(b)[0]))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s)
        L = fuss_lage(s)[0]
        k += [
            ('shoulder' + e, 'chest', V(0.030 * s, 0.004, 1.435), schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * 0.090),
            ('thigh' + e, 'hips', hu, kn),
            ('shin' + e, 'thigh' + e, kn, kc),
            ('foot' + e, 'shin' + e, kc, L(*BALLEN)),
            ('toe' + e, 'foot' + e, L(*BALLEN), fuss_punkt(s, 0, -0.250, 0.020)),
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
    bpy.context.view_layer.update()
    haut = E.Haut(rumpf)
    poncho = poncho_bauen(rumpf, haut, skelett)
    kopf = kopf_bauen()
    bpy.context.view_layer.update()
    gesicht = gesicht_bauen(kopf)
    kiefer_gewichte(kopf)
    haut_teile = []
    teile = [(gesicht, 'head'), (hoerner_bauen(), 'head')]
    for s, e in ((1, '.L'), (-1, '.R')):
        hand, krallen = hand_bauen(s)
        haut_teile.append((hand, 'hand' + e))
        teile.append((krallen, 'hand' + e))
        fuss, krallen = fuss_bauen(s)
        haut_teile.append((fuss, 'toe' + e))
        teile.append((krallen, 'toe' + e))
        teile.append((dorn_bauen(s), 'forearm' + e))
    bpy.ops.object.select_all(action='DESELECT')
    kopf.select_set(True)
    for ob, knochen in haut_teile:
        W._alle(ob, knochen)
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
    atem = Atem('Atem')
    E.FLAMMEN[:] = [atem]
    alle = [koerper] + poncho + [ob for ob, _ in teile] + atem.obs
    E.log('  Teile:', ', '.join(o.name for o in alle))
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, HOCKE, {o.name: o for o in alle})
    figur.nach = [atem_stellen(atem)]
    return figur


# =============================================================================
# Flammenatem: ihr einziger Angriff (Vorgabe 2026-12-19)
# =============================================================================

# Schalen wie bei der Handflamme (einheit_bauen.FLAMME_SCHALEN): (Farbe, Radius, Laenge, Versatz zur
# Kamera, Dicke in Blickrichtung), in Anteilen. Die inneren Schalen sind kuerzer, flach und liegen
# vor der aeusseren.
ATEM_SCHALEN = (('glut_rand', 1.00, 1.00, 0.00, 1.00),
                ('glut', 0.66, 0.84, 0.80, 0.35),
                ('glut_kern', 0.38, 0.60, 1.04, 0.35))
ATEM_LAENGE = 0.34          # Laenge des vollen Strahls (fx atem = 1) ab dem Maul
ATEM_WEITE = 0.30           # Radius am Ende in Anteilen der Laenge
ATEM_MUND = (V(0.0, -0.166, 1.680), V(0.0, -0.160, 1.664))     # Oberkiefer, Unterkiefer vorn (wie gezeichnet)


class Atem:
    """Flammenzunge aus dem Maul, in Blickrichtung des Kopfes zwischen Ober- und Unterkiefer.
    Wie einheit_bauen.Flamme: stellen() legt Ort, Richtung und Laenge fest, richten() baut die
    Netze fuer eine Blickrichtung (aufnehmen_comic ruft es vor jedem Bild)."""

    def __init__(self, name):
        self.obs = []
        for farbe_n, *_ in ATEM_SCHALEN:
            bm = bmesh.new()
            E.kugel(bm, V(0, 0, -5), (0.01, 0.01, 0.01), seg=6)
            self.obs.append(E.objekt('%s_%s' % (name, farbe_n), bm, [farbe_n]))
        self.mund, self.d, self.L, self.phase = V(0, 0, 0), V(0, -1, 0), 0.0, 0.0
        self.weg = V(0, -1, 0)

    def stellen(self, mund, d, laenge, phase):
        self.mund, self.d, self.L, self.phase = mund.copy(), d.normalized(), laenge, phase
        for ob in self.obs:
            ob.hide_render = laenge < 0.03
        self.richten(self.weg)

    def richten(self, weg):
        self.weg = weg.copy()
        if self.L < 0.03:
            return
        d, L, ph = self.d, self.L, self.phase
        a = (Z - d * Z.dot(d)) if abs(d.z) < 0.95 else X.copy()
        a.normalize()
        b = d.cross(a)
        R = ATEM_WEITE * L
        for ob, (farbe_n, kr, kl, vor, dick) in zip(self.obs, ATEM_SCHALEN):
            mitte = self.mund + d * (0.5 * L * kl)

            def form(p, mitte=mitte, vor=vor, dick=dick):
                q = p - mitte
                return mitte + q - weg * (q.dot(weg) * (1.0 - dick)) + weg * (vor * R)

            bm = bmesh.new()
            ringe, seg = 14, 12
            alle = []
            for i in range(ringe + 1):
                u = i / ringe
                if u < 0.78:
                    r = 0.10 + 0.90 * (u / 0.78) ** 0.6
                else:
                    r = math.sqrt(max(0.0, 1.0 - ((u - 0.78) / 0.22) ** 2))
                r = max(R * kr * r * (1.0 + 0.10 * math.sin(3 * ph + 7 * u)), 0.0012)
                schl = 0.10 * R * u * u
                c = self.mund + d * (L * kl * u) + a * (schl * math.sin(ph + 4 * u)) + b * (schl * math.cos(ph * 2 + 3 * u))
                alle.append([form(c + a * (r * math.cos(2 * math.pi * j / seg)) + b * (r * math.sin(2 * math.pi * j / seg)))
                             for j in range(seg)])
            E.loft(bm, alle)
            # zwei Ballen am Rand des Strahls, die mit der Phase nach vorn wandern
            for k in range(2):
                lauf = (ph / (2 * math.pi) * 2 + 0.5 * k) % 1.0
                u = 0.45 + 0.45 * lauf
                w = 2.4 * k + 0.8 + ph
                rb = R * kr * 0.55 * math.sin(math.pi * min(1.0, lauf * 1.3))
                if rb < 0.004:
                    continue
                c = self.mund + d * (L * kl * u) + (a * math.cos(w) + b * math.sin(w)) * (0.55 * R * kr)
                vorher = set(bm.verts)
                E.kugel(bm, c, (rb, rb, rb), seg=10)
                for v in set(bm.verts) - vorher:            # wie der Strahl zur Kamera stauchen
                    v.co = form(v.co)
            E.netz_tauschen(ob, bm)


def atem_stellen(atem):
    """Stellt den Flammenatem nach der Haltung: fx 'atem' ist seine Laenge (1 = voll)."""
    def nach(fig, p):
        fx = dict(E.bewegung.FX)
        fx.update(p.fx)
        if fx['atem'] < 0.03:
            atem.stellen(V(0, 0, 0), V(0, -1, 0), 0.0, 0.0)
            return
        mk, mj = fig.starr('head'), fig.starr('jaw')
        oben, unten = mk @ K(ATEM_MUND[0]), mj @ K(ATEM_MUND[1])
        d = (mk.to_3x3() @ V(0, -1, 0)).normalized() + (mj.to_3x3() @ V(0, -1, 0)).normalized()
        atem.stellen((oben + unten) / 2, d, ATEM_LAENGE * fx['atem'], fx['phase'])
    return nach


def kopf_bilder(name, kam, ton='blau'):
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten."""
    teile = []
    for drehung in (0, 35, 90, 145):
        E.kamera_stellen(kam, drehung, 6, V(0, -0.02, 1.745), 0.62, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), E.np.concatenate(teile, axis=1))
