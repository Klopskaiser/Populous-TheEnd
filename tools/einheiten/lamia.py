# -*- coding: utf-8 -*-
"""Lamia: eine der waehlbaren Schamaninnen (wird von einheit_bauen.py geladen).

Ab der Huefte ein roter Schuppenschwanz mit rosa Unterseite, darueber ein menschlicher,
weiblicher Oberkoerper. Das lange Haar traegt die Stammesfarbe und liegt ueber der Brust, spitze
Ohren ragen darunter hervor. Keine Kleidung; das Religioese steckt im Schmuck (Stirnreif mit
Sonnenscheibe, Gebetskette mit Amulett, Armreife). Vorgaben und Masse: LIESMICH.md, Abschnitt
"Lamia".

Aufbau: Rumpf, Kopf, Arme und Schwanz sind eine Haut (Voxel-Netz; Gewichte am Oberkoerper aus
Bone Heat, am Schwanz nach seiner Laenge, siehe schwanz_gewichte). Der Schwanz hat 48 kurze
Knochen; gestellt wird er in lamia_clips.py ueber eine Mittellinie, nicht Knochen fuer Knochen. Die
Haende sind feiner gebaut, haengen starr am Handknochen und sind in dasselbe Objekt gefuegt; die
Naht am Handgelenk verdeckt der Armreif. Haut, Schuppen und Bauchschilde sind Materialien
desselben Netzes, nach der Lage der Flaeche am Schwanz vergeben.

Der Schwanz liegt am Boden als Schnecke um ihren Fuss. Damit sie in die Spielzelle passt, wird
die fertige Figur am Ende um VERSATZ verschoben.

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
HAUT5 = ['haut_hell', 'schuppe', 'schuppe_dunkel', 'bauch', 'bauch_dunkel']     # Materialindex 0 .. 4

# =============================================================================
# Masse (Meter). Kopf: Tabelle, Vergroesserung und Halsansatz der Grundfigur (E.KOPF, E.KOPF_MASS).
# =============================================================================

# Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y); unter der Huefte uebernimmt der Schwanz
RUMPF = [
    (0.900, 0.184, 0.116, 0.016),
    (0.950, 0.186, 0.116, 0.016),
    (1.000, 0.174, 0.110, 0.010),
    (1.050, 0.148, 0.099, 0.002),
    (1.100, 0.124, 0.090, -0.005),
    (1.150, 0.115, 0.086, -0.008),
    (1.205, 0.122, 0.090, -0.008),
    (1.265, 0.138, 0.098, -0.006),
    (1.325, 0.152, 0.100, -0.002),
    (1.375, 0.154, 0.093, 0.004),
    (1.412, 0.124, 0.077, 0.008),
    (1.440, 0.070, 0.060, 0.010),
]
RUMPF_EXP = 2.2
HALS = [(1.385, 0.060, 0.010), (1.430, 0.052, 0.010), (1.480, 0.047, 0.008), (1.560, 0.047, 0.004)]     # (z, Radius, Mitte y)
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.153, 0.004, 1.374)
OBERARM, UNTERARM = 0.265, 0.245
# Schwanz: Mittellinie (x, y, z), halbe Breite, halbe Hoehe. Unter der Huefte steht er in einem
# S (der Bauch woelbt sich vor, die Mitte schwingt nach rechts), dreht sich dann wie eine
# Wendeltreppe nach vorn links auf den Boden und liegt dort als Schnecke: eine volle Windung um
# ihren Fuss, die nach aussen weiter wird; die Spitze hebt sich und kringelt sich ein.
# Am Boden ist z = halbe Hoehe.
SCHNECKE_MITTE = (0.0225, -0.006)       # Mitte der Schnecke (vor dem Verschieben um VERSATZ)
SCHNECKE_R0, SCHNECKE_ZU = 0.140, 0.165     # Radius am Aufsetzpunkt, Zuwachs je Umlauf


def schnecke(grad, radius=None):
    """Punkt der Schnecke: 0 Grad = links von ihr (Aufsetzpunkt), 90 = hinter ihr, 270 = vor ihr."""
    r = SCHNECKE_R0 + SCHNECKE_ZU * grad / 360.0 if radius is None else radius
    w = math.radians(grad)
    return SCHNECKE_MITTE[0] + r * math.cos(w), SCHNECKE_MITTE[1] + r * math.sin(w)


SCHWANZ = [
    (0.000, 0.016, 0.970, 0.184, 0.114),
    (0.000, 0.012, 0.880, 0.178, 0.116),
    (-0.010, -0.004, 0.770, 0.158, 0.114),
    (-0.026, -0.028, 0.655, 0.140, 0.110),
    (-0.034, -0.056, 0.540, 0.128, 0.106),
]
# Abstieg: (Grad, Radius um die Mitte, z, halbe Breite, halbe Hoehe); enger als die Windung, die
# spaeter aussen daran vorbeilaeuft
SCHWANZ += [schnecke(g, r) + (z, ru, rv) for g, r, z, ru, rv in (
    (-120, 0.085, 0.420, 0.119, 0.102), (-90, 0.095, 0.310, 0.113, 0.098),
    (-60, 0.108, 0.215, 0.108, 0.095), (-30, 0.120, 0.140, 0.104, 0.092))]
AUFSETZEN = len(SCHWANZ)                # ab diesem Punkt liegt er am Boden
# die Windung am Boden, dabei wird der Schwanz duenner
SCHWANZ += [schnecke(g) + (0.088 - 0.052 * g / 360.0, 0.099 - 0.059 * g / 360.0, 0.088 - 0.052 * g / 360.0)
            for g in range(0, 361, 30)]
# die Spitze: hebt sich vom Boden und dreht nach innen
SCHWANZ += [schnecke(g, r) + (z, ru, rv) for g, r, z, ru, rv in (
    (380, 0.313, 0.042, 0.033, 0.030), (400, 0.318, 0.072, 0.025, 0.023),
    (418, 0.315, 0.104, 0.016, 0.015), (434, 0.304, 0.128, 0.006, 0.006))]
BAHN_TEIL = 8                           # Abtastpunkte je Abschnitt der Mittellinie
SCHUPPEN_RUND = 14                      # Schuppen um den Schwanz herum
BAUCH_W = (42.0, 58.0)                  # halbe Breite der rosa Unterseite in Grad um die Mittellinie: liegend, stehend
SCHWANZ_KNOCHEN = 48                    # kurze Knochen: der Schwanz soll sich schlaengeln koennen
SCHWANZ_S0 = 0.040                      # so weit unter dem Anfang der Mittellinie beginnt der erste Knochen
# Die Figur wird am Ende so verschoben, dass die Schnecke am Boden um die Zellachse liegt.
VERSATZ = V(-0.030, 0.010, 0.0)
# Attrappen fuer bewegung.Figur (Beine mit festen Fusszielen): die Lamia hat keine
HUEFTE, KNIE, KNOECHEL = V(0.060, 0.012, 0.900), V(0.060, 0.000, 0.600), V(0.060, 0.020, 0.300)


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


def zack(u):
    """Dreieckswelle 0..1 mit Periode 1."""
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


def treffer(haut, von, richtung):
    ort, normale = haut.treffer(von, richtung)
    if ort is None:
        raise RuntimeError('kein Treffer auf der Haut von %s' % (tuple(von),))
    return ort, normale


# =============================================================================
# Mittellinie des Schwanzes
# =============================================================================

_BAHN = None


def bahn():
    """Die Mittellinie, dicht abgetastet (Catmull-Rom durch SCHWANZ). Je Punkt: ort, tang
    (zur Spitze), bauch (Richtung der Unterseite), quer, ru (halbe Breite, entlang quer), rv
    (halbe Hoehe, entlang bauch), s (Bogenlaenge), zelle (Groesse einer Schuppe), v (Laenge in
    Schuppen), bw (halbe Breite der Unterseite als Winkel; am Boden schmaler, sonst saehe man
    an den Flanken der Schnecke viel Rosa). Die Unterseite zeigt am stehenden Teil nach vorn und am liegenden nach unten;
    dazwischen dreht sie sich mit der Biegung mit."""
    global _BAHN
    if _BAHN is not None:
        return _BAHN
    n = len(SCHWANZ)
    werte = []
    for i in range(n - 1):
        p0, p1, p2, p3 = (SCHWANZ[max(i - 1, 0)], SCHWANZ[i], SCHWANZ[i + 1], SCHWANZ[min(i + 2, n - 1)])
        for k in range(BAHN_TEIL + (1 if i == n - 2 else 0)):
            t = k / BAHN_TEIL
            werte.append([0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                          for a, b, c, d in zip(p0, p1, p2, p3)])
    orte = [V(*w[:3]) for w in werte]
    m = len(orte)
    b = {'ort': orte, 'ru': [max(w[3], 0.004) for w in werte], 'rv': [max(w[4], 0.004) for w in werte],
         'tang': [], 'bauch': [], 'quer': [], 's': [0.0], 'zelle': [], 'v': [0.0], 'bw': []}
    for i in range(m):
        t = (orte[min(i + 1, m - 1)] - orte[max(i - 1, 0)]).normalized()
        # ab dem Aufsetzpunkt zeigt die Unterseite immer nach unten, auch an der angehobenen Spitze
        a = E.stufe(0.35, 0.85, abs(t.z)) if i < AUFSETZEN * BAHN_TEIL else 0.0
        w = V(0.0, -a, -(1.0 - a))
        nb = (w - t * w.dot(t)).normalized()
        b['tang'].append(t)
        b['bauch'].append(nb)
        b['quer'].append(t.cross(nb))
        b['bw'].append(math.radians(BAUCH_W[0] + (BAUCH_W[1] - BAUCH_W[0]) * a))
        b['zelle'].append(2 * math.pi * math.sqrt((b['ru'][i] ** 2 + b['rv'][i] ** 2) / 2) / SCHUPPEN_RUND)
        if i:
            ds = (orte[i] - orte[i - 1]).length
            b['s'].append(b['s'][-1] + ds)
            b['v'].append(b['v'][-1] + ds / ((b['zelle'][i] + b['zelle'][i - 1]) / 2))
    _BAHN = b
    return b


def bahn_bei(s):
    """Ort auf der Mittellinie bei der Bogenlaenge s."""
    b = bahn()
    for i in range(1, len(b['s'])):
        if s <= b['s'][i]:
            k = (s - b['s'][i - 1]) / (b['s'][i] - b['s'][i - 1])
            return b['ort'][i - 1].lerp(b['ort'][i], k)
    return b['ort'][-1].copy()


def grenze(w):
    """Hoehe, bis zu der die Schuppen an der Huefte reichen; w = Winkel um den Schwanz (0 = vorn).
    Vorn tief unter dem Nabel, an den Hueften hoch, mit Schuppenboegen."""
    c = math.cos(w)
    return 0.962 - 0.057 * max(0.0, c) ** 1.3 - 0.022 * max(0.0, -c) + 0.012 * zack(w * SCHUPPEN_RUND / (2 * math.pi))


def zuordner():
    """Liefert fn(Punkt) -> (Index des Stuecks der Mittellinie, Winkel um den Schwanz, 0 = Unterseite)
    oder (-1, 0.0). Ein Punkt gehoert nicht zur naechsten Mittellinie (neben einer dicken Windung
    liegt die duenne Spitze naeher), sondern zu dem Stueck, auf dessen Oberflaeche er liegt."""
    b = bahn()
    kd = KDTree(len(b['ort']))
    for i, p in enumerate(b['ort']):
        kd.insert(p, i)
    kd.balance()

    def fn(c):
        i, w, gut = -1, 0.0, 0.03
        for _, k, _ in kd.find_range(c, 0.23):
            d = c - b['ort'][k]
            laengs = d.dot(b['tang'][k])
            x, y = d.dot(b['quer'][k]), d.dot(b['bauch'][k])
            wk = math.atan2(x, y)
            rand = 1.0 / math.sqrt((math.sin(wk) / b['ru'][k]) ** 2 + (math.cos(wk) / b['rv'][k]) ** 2)
            fehler = abs(math.hypot(x, y) - rand) + 0.5 * abs(laengs)
            if fehler < gut:
                i, w, gut = k, wk, fehler
        return i, w
    return fn


def ton_koerper():
    """Liefert fn(Mittelpunkt der Flaeche) -> Index in HAUT5: Haut, Schuppen (rot, mit dunklerem
    Rautenmuster) oder Bauchschilde (rosa, mit dunkleren Querlinien)."""
    b = bahn()
    wo = zuordner()
    teil = 2 * math.pi / SCHUPPEN_RUND

    def fn(c):
        if c.z > 1.0:
            return 0
        i, w = wo(c)
        if i < 0:
            return 0
        d = c - b['ort'][i]
        if c.z > 0.80 and c.z > grenze(w):
            return 0
        zelle = b['zelle'][i]
        v = b['v'][i] + d.dot(b['tang'][i]) / zelle
        if abs(w) < b['bw'][i]:
            return 4 if ((v * 2.0) % 1.0) * zelle / 2.0 < 0.0075 and zelle > 0.024 else 3
        if zelle < 0.024:
            return 1
        breit = max(0.15, 0.0078 / zelle)
        a = w / teil
        return 2 if ((a + v) % 1.0 < breit or (a - v) % 1.0 < breit) else 1
    return fn


# =============================================================================
# Rumpf, Kopf, Arme, Schwanz: eine Haut
# =============================================================================

def rumpf_bauen():
    bm = bmesh.new()
    KM = E.KOPF_MASS
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, rx, ry, 28, RUMPF_EXP) for z, rx, ry, cy in RUMPF])
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, r, r * 1.04, 16) for z, r, cy in HALS])
    E.loft(bm, [E.ring(E.kopf_s(V(0, cy, z)), X, Y, rx * KM, ry * KM, 24) for z, rx, ry, cy in E.KOPF])
    E.kugel(bm, E.kopf_s(V(0, -0.097, 1.612)), (0.012 * KM, 0.015 * KM, 0.022 * KM),
            Matrix.Rotation(math.radians(-18), 3, 'X'))                                                   # Nase
    b = bahn()
    E.loft(bm, [E.ring(b['ort'][i], b['quer'][i], b['bauch'][i], b['ru'][i], b['rv'][i], 28) for i in range(len(b['ort']))])
    for s in (1, -1):
        E.kugel(bm, V(0.068 * s, -0.082, 1.300), (0.068, 0.054, 0.062))          # Brust
        E.kugel(bm, V(0.072 * s, 0.078, 1.300), (0.050, 0.026, 0.066))           # Schulterblatt
        # Schulterguertel wie bei der Werwoelfin: Kappenmuskel vom Hals zur Schulter,
        # Schluesselbein, Fuellung zur Achsel. Damit waechst der Arm aus dem Rumpf.
        E.kugel(bm, V(0.076 * s, 0.022, 1.404), (0.070, 0.048, 0.030), Matrix.Rotation(math.radians(22 * s), 3, 'Y'))
        E.glied(bm, [V(0.018 * s, -0.062, 1.404), V(0.078 * s, -0.050, 1.400), V(0.136 * s, -0.026, 1.388)],
                [(0.012, 0.012)] * 3, Z, seg=8)
        E.kugel(bm, V(0.112 * s, 0.006, 1.368), (0.064, 0.058, 0.044))
        # Arm: Schulter, Bizeps vorn, Trizeps hinten, Unterarm am Ellbogen kraeftig
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        oben = V(math.sin(ARM_WINKEL) * s, 0.0, math.cos(ARM_WINKEL))             # quer zum Arm, nach aussen oben
        am_arm = Matrix((oben, Y, d)).transposed()
        am_unterarm = Matrix((oben, Y, f)).transposed()
        E.kugel(bm, schulter + d * 0.034 + oben * 0.002, (0.045, 0.052, 0.076), am_arm)
        E.glied(bm,
                [schulter - d * 0.03, schulter + d * 0.06, schulter + d * 0.14, schulter + d * 0.21, ellbogen,
                 ellbogen + f * 0.06, ellbogen + f * 0.13, hand - f * 0.04, hand + f * 0.012],
                [(0.046, 0.048), (0.050, 0.052), (0.048, 0.052), (0.042, 0.045), (0.038, 0.040),
                 (0.044, 0.047), (0.041, 0.044), (0.030, 0.034), (0.027, 0.031)], Y)
        E.kugel(bm, schulter + d * 0.135 - Y * 0.014, (0.036, 0.036, 0.082), am_arm)
        E.kugel(bm, schulter + d * 0.120 + Y * 0.016, (0.036, 0.034, 0.088), am_arm)
        E.kugel(bm, ellbogen + f * 0.075 + oben * 0.008, (0.040, 0.042, 0.082), am_unterarm)
    roh = E.objekt('Koerper', bm, ['haut_hell'])
    netz(roh, 0.006, 10, 0.7, 0.003)
    for v in roh.data.vertices:             # der Schwanz liegt auf dem Boden auf
        if v.co.z < 0.0:
            v.co.z = 0.0
    me = roh.data
    me.materials.clear()
    for n in HAUT5:
        me.materials.append(E.material(n))
    fn = ton_koerper()
    me.polygons.foreach_set('material_index', [fn(p.center) for p in me.polygons])
    E.log('  Rumpf: %d Punkte, %d Flaechen; Schwanz %.2f m lang' % (len(me.vertices), len(me.polygons), bahn()['s'][-1]))
    return roh


def hand_bauen(s):
    """Offene Hand: Handwurzel im Querschnitt des Unterarms, vier leicht gekruemmte Finger und
    Daumen; die Handflaeche zeigt zum Koerper."""
    hand = arm_punkte(s)[2]
    f, innen, vorn = hand_achsen(s)

    def richtung(grad, spreiz):
        w = math.radians(grad)
        return (f * math.cos(w) + innen * math.sin(w) + vorn * spreiz).normalized()

    def gleich(*r):
        return [(x, x) for x in r]

    bm = bmesh.new()
    E.glied(bm, [hand - f * 0.035, hand - f * 0.005, hand + f * 0.028, hand + f * 0.062, hand + f * 0.094],
            [(0.031, 0.027), (0.031, 0.026), (0.038, 0.021), (0.043, 0.018), (0.039, 0.015)], innen, seg=16)
    for ab, lang, start, spreiz in ((0.029, 0.060, 0.086, 0.14), (0.010, 0.070, 0.094, 0.04),
                                    (-0.010, 0.066, 0.093, -0.05), (-0.028, 0.052, 0.085, -0.14)):
        basis = hand + f * start + vorn * ab
        r1, r2 = richtung(10, spreiz), richtung(30, spreiz)
        p1 = basis + r1 * lang * 0.55
        E.glied(bm, [basis - f * 0.025, basis, p1, p1 + r2 * lang * 0.45], gleich(0.0105, 0.0102, 0.0092, 0.0078), vorn, seg=10)
    basis = hand + f * 0.040 + vorn * 0.036 + innen * 0.008
    r1 = (f * 0.62 + vorn * 0.70 + innen * 0.25).normalized()
    r2 = (f * 0.85 + vorn * 0.30 + innen * 0.40).normalized()
    p1 = basis + r1 * 0.036
    E.glied(bm, [basis - r1 * 0.020, basis, p1, p1 + r2 * 0.028], gleich(0.0135, 0.0130, 0.0115, 0.0095), innen, seg=10)
    ob = E.objekt('Hand' + ('.L' if s > 0 else '.R'), bm, ['haut_hell'])
    netz(ob, 0.003, 4, 0.5, 0.0010)
    ob.data.materials.clear()
    ob.data.materials.append(E.material('haut_hell'))
    return ob


# =============================================================================
# Gesicht und Ohren
# =============================================================================

def gesicht_bauen(haut, skelett):
    """Augen (bernsteinfarben, Schlitzpupille), Brauen, Mund, Nabel: liegen auf der fertigen Haut."""
    KM = E.KOPF_MASS
    bm = bmesh.new()        # Materialien: 0 dunkel, 1 auge, 2 glanz
    for s in (1, -1):
        ort, n = treffer(haut, E.von_vorn(0.036 * s, 1.640), Y)
        n = (n + V(0.15 * s, -1.0, 0.10).normalized()).normalized()
        u = Z.cross(n).normalized()
        dreh = Matrix.Rotation(math.radians(8 * s), 3, n) @ Matrix((u, n, n.cross(u))).transposed()
        bu, bv = dreh.col[0], dreh.col[2]
        # die Scheiben liegen etwas in der Kopfform, nur ihre Mitte schaut heraus
        E.kugel(bm, ort - n * 0.0010, (0.0180 * KM, 0.0045, 0.0128 * KM), dreh, 16, mat=0)
        E.kugel(bm, ort - n * 0.0002, (0.0112 * KM, 0.0048, 0.0112 * KM), dreh, 16, mat=1)
        E.kugel(bm, ort + n * 0.0005, (0.0030 * KM, 0.0050, 0.0096 * KM), dreh, 12, mat=0)
        E.kugel(bm, ort + n * 0.0012 - bu * 0.0045 + bv * 0.0040, (0.0026 * KM, 0.0045, 0.0026 * KM), dreh, 8, mat=2)
        ort, _ = treffer(haut, E.von_vorn(0.037 * s, 1.673), Y)
        E.quader(bm, ort + V(0, 0.001, 0), (0.036, 0.008, 0.0055), Matrix.Rotation(math.radians(5 * s), 3, 'Y'), mat=0)
    mund = [treffer(haut, E.von_vorn(x, z), Y)[0] - Y * 0.0006
            for x, z in ((-0.017, 1.5670), (-0.008, 1.5625), (0.0, 1.5610), (0.008, 1.5625), (0.017, 1.5670))]
    E.glied(bm, mund, [(0.0024, 0.0024)] * len(mund), Z, seg=6, mat=0)
    gesicht = E.objekt('Gesicht', bm, ['dunkel', 'auge', 'glanz'])
    E.starr(gesicht, skelett, 'head')
    bm = bmesh.new()
    ort, _ = treffer(haut, V(0, -0.6, 1.035), Y)
    E.kugel(bm, ort + V(0, 0.003, 0), (0.005, 0.005, 0.011), seg=8)
    nabel = E.objekt('Nabel', bm, ['dunkel'])
    haut.gewichte(nabel, skelett, erlaubt=['hips', 'spine'])
    return [gesicht, nabel]


OHR = [(-0.15, 0.026, 0.012), (0.00, 0.030, 0.011), (0.25, 0.031, 0.009), (0.50, 0.026, 0.007),
       (0.75, 0.016, 0.005), (0.92, 0.007, 0.003), (1.00, 0.002, 0.0015)]     # (t, halbe Breite, halbe Dicke)
OHR_INNEN = [(0.10, 0.012), (0.28, 0.019), (0.50, 0.016), (0.70, 0.009), (0.84, 0.002)]


def ohren_bauen(skelett):
    """Spitze Ohren: lange, flache Blaetter, die seitlich nach hinten oben aus dem Haar ragen.
    Gebaut im Mass der Kopftabelle und mit dem Kopf vergroessert."""
    bm, innen = bmesh.new(), bmesh.new()
    for s in (1, -1):
        fuss, a = V(0.080 * s, 0.022, 1.628), V(0.098 * s, 0.050, 0.066)
        n = V(0.30 * s, -0.94, 0.10)
        n = (n - a.normalized() * n.dot(a.normalized())).normalized()        # Oeffnung nach vorn aussen
        w = a.normalized().cross(n)
        E.loft(bm, [E.ring(fuss + a * t, w, n, hw, ht, 14) for t, hw, ht in OHR])
        dicke = [(t, ht) for t, hw, ht in OHR]
        E.loft(innen, [E.ring(fuss + a * t + n * 0.004, w, n, hw, E.tabelle(dicke, t)[0] - 0.001, 12) for t, hw in OHR_INNEN])
    teile = [E.objekt('Ohren', bm, ['haut_hell']), E.objekt('Innenohr', innen, ['ohr_haut'])]
    for ob in teile:
        for v in ob.data.vertices:
            v.co = E.kopf_s(v.co)
        E.starr(ob, skelett, 'head')
    return teile


# =============================================================================
# Haar: traegt die Stammesfarbe
# =============================================================================

def straehne(bm, pkte, ru, rv, ref):
    """Flache Haarstraehne entlang pkte, laeuft am Ende spitz aus."""
    n = len(pkte)
    rad = []
    for i in range(n):
        k = 0.7 if i == 0 else 0.62 if i == n - 2 else 0.10 if i == n - 1 else 1.0
        rad.append((ru * k, rv * k))
    E.glied(bm, pkte, rad, ref, seg=12)


def haar_bauen(haut, skelett):
    """Langes Haar: eine Kappe um den Schaedel mit Mittelscheitel, fuenf Straehnen ueber den
    Ruecken bis zur Huefte und je Seite zwei ueber die Schulter nach vorn, die auf der Brust
    liegen. Die Kappe haengt starr am Kopf, die Straehnen folgen Hals, Brust und Lende."""
    n_phi, oben = 44, 0.018
    zs = [1.488 + 0.258 * i / 21 for i in range(22)] + [1.746 + 0.001 * m for m in (1, 2, 3, 4)]      # die letzten vier: Kuppe

    def unterkante(psi):
        a = abs(psi)
        if a < 0.70:
            return 1.730 - 0.036 * E.stufe(0.0, 0.70, a)          # Stirn, Mittelscheitel
        if a < 1.08:
            return 1.694 - 0.206 * E.stufe(0.70, 1.08, a)         # Schlaefe: faellt vor dem Ohr bis zum Kiefer
        return 1.488

    def psi_von(j):
        return (2 * math.pi * j / n_phi + math.pi) % (2 * math.pi) - math.pi

    def pkt(i, j):
        psi = psi_von(j)
        z = max(zs[i], unterkante(psi) - (0.010 if j % 2 else 0.0))
        fuelle = oben + 0.014 * (1.0 - E.stufe(1.530, 1.585, z)) * (1.0 if abs(psi) > 1.2 else 0.3)
        if z > 1.746 + 1e-6:        # ueber der Kopftabelle: runde Kuppe in vier Stufen
            w = (z - 1.746) / 0.004 * math.pi / 2
            rx, ry, cy = E.tabelle(E.KOPF, 1.746)
            k = math.cos(w)
            return E.kopf_s(V((rx + fuelle) * k * math.sin(psi), cy - (ry + fuelle) * k * math.cos(psi),
                              1.746 + (0.008 + fuelle) * math.sin(w)))
        return E.haar_punkt(psi, z, fuelle)

    def behalten(i, j):
        psi = psi_von(j) + math.pi / n_phi          # Mitte der Zelle (nicht mitteln: am Hinterkopf springt psi)
        return zs[i + 1] > unterkante(psi) - 0.010 + 1e-4

    bm = bmesh.new()
    E.schale(bm, n_phi, len(zs), pkt, behalten)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    haar = E.objekt('Haar', bm, [E.STAMMESFARBE], innen=V(0, 0, 1.64))
    E.dicke(haar, 0.010, nach_aussen=False)

    bm = bmesh.new()
    ab = 0.022          # Mitte der Straehne ueber der Haut
    # Ruecken: haengt vom Hinterkopf ueber die Schulterblaetter; unter ihnen faellt es gerade
    for k, (x, ende) in enumerate(((-0.092, 1.06), (-0.046, 0.99), (0.0, 0.95), (0.046, 1.00), (0.092, 1.05))):
        pkte = [V(x * 0.70, 0.088, 1.660), V(x * 0.80, 0.118, 1.590), V(x * 0.92, 0.112, 1.505)]
        hoehen, z = [], 1.440
        while z > ende + 0.075:
            hoehen.append(z)
            z -= 0.070
        y = pkte[-1].y
        for z in hoehen + [ende + 0.040, ende]:
            xw = x + 0.007 * math.sin(z * 26.0 + k * 1.7)
            ort = haut.treffer(V(xw, 0.6, z), -Y)[0]        # ueber der Schulter trifft der Strahl nichts
            y = y - 0.004 if ort is None else max(ort.y + ab, y - 0.010)
            pkte.append(V(xw, y, z))
        straehne(bm, pkte, 0.038, 0.019, Y)
    # seitlich: hinter dem Ohr ueber die Schulter nach hinten, und ein kurzes Stueck auf die Schulter
    for s in (1, -1):
        pkte = [V(0.100 * s, 0.055, 1.640), V(0.114 * s, 0.070, 1.560), V(0.120 * s, 0.084, 1.490)]
        y = pkte[-1].y
        for z in (1.430, 1.370, 1.310, 1.250, 1.200):
            ort = haut.treffer(V(0.122 * s, 0.6, z), -Y)[0]
            y = y - 0.004 if ort is None else max(ort.y + ab, y - 0.010)
            pkte.append(V(0.122 * s, y, z))
        straehne(bm, pkte, 0.032, 0.017, Y)
        straehne(bm, [V(0.106 * s, 0.015, 1.635), V(0.118 * s, 0.022, 1.560), V(0.124 * s, 0.030, 1.490),
                      V(0.128 * s, 0.042, 1.440), V(0.130 * s, 0.060, 1.405)], 0.028, 0.016, Y)
    # vorn: ueber die Schulter, auf der Brust; darunter haengt es frei
    vorn = (((0.097, -0.030, 1.640), (0.101, -0.052, 1.570), (0.090, -0.072, 1.500)),
            ((0.070, 1.440), (0.056, 1.385), (0.050, 1.330), (0.049, 1.285), (0.049, 1.245), (0.048, 1.205), (0.047, 1.172)), 0.036), \
           (((0.108, -0.005, 1.630), (0.116, -0.025, 1.555), (0.112, -0.050, 1.485)),
            ((0.106, 1.430), (0.101, 1.375), (0.100, 1.325), (0.099, 1.280), (0.097, 1.240), (0.095, 1.200)), 0.036)
    for s in (1, -1):
        for kopf, brust, breit in vorn:
            pkte = [V(x * s, y, z) for x, y, z in kopf]
            y = pkte[-1].y
            for x, z in brust:
                ort = haut.treffer(V(x * s, -0.6, z), Y)[0]
                y = y + 0.004 if ort is None else min(ort.y - ab + 0.003, y + 0.012)
                pkte.append(V(x * s, y, z))
            straehne(bm, pkte, breit, 0.015, Y)
    lang = E.objekt('Haar_lang', bm, [E.STAMMESFARBE])
    bpy.ops.object.select_all(action='DESELECT')
    lang.select_set(True)
    haar.select_set(True)
    bpy.context.view_layer.objects.active = haar
    bpy.ops.object.join()
    haar.data.polygons.foreach_set('use_smooth', [True] * len(haar.data.polygons))
    haut.gewichte(haar, skelett, erlaubt=['chest', 'spine', 'neck', 'head', 'hips'],
                  fest=lambda co: {'head': 1.0} if co.z > 1.500 else None)
    return haar


# =============================================================================
# Schmuck: Stirnreif mit Sonnenscheibe, Gebetskette mit Amulett, Armreife
# =============================================================================

def diadem_bauen(skelett):
    """Goldener Reif um den Kopf, auf der Stirn unter dem Haaransatz, sonst ueber dem Haar; vorn
    eine Sonnenscheibe mit acht Strahlen."""
    KM = E.KOPF_MASS
    bm = bmesh.new()
    n = 48
    ringe = []
    for z, dp in ((1.696, -0.005), (1.700, 0.0), (1.718, 0.0), (1.722, -0.005)):
        ring = []
        for j in range(n):
            psi = 2 * math.pi * j / n - math.pi
            ring.append(E.haar_punkt(psi, z, 0.007 + 0.019 * E.stufe(0.50, 0.95, abs(psi)) + dp))
        ringe.append(ring)
    E.loft(bm, ringe, deckel=(False, False))
    mitte = E.kopf_punkt(0.0, 1.727, 0.014)
    dreh = Matrix.Rotation(math.radians(-12), 3, 'X')
    E.kugel(bm, mitte, (0.024 * KM, 0.007, 0.024 * KM), dreh, 16)
    E.kugel(bm, mitte - dreh @ Y * 0.004, (0.012 * KM, 0.006, 0.012 * KM), dreh, 12)
    for k in range(8):
        w = 2 * math.pi * k / 8
        r = dreh @ V(math.cos(w), 0.0, math.sin(w))
        E.glied(bm, [mitte + r * 0.022 * KM, mitte + r * 0.040 * KM], [(0.0062, 0.0040), (0.0010, 0.0010)], dreh @ Y, seg=6)
    ob = E.objekt('Stirnreif', bm, ['gold'])
    E.starr(ob, skelett, 'head')
    return ob


def kette_bauen(haut, skelett):
    """Gebetskette: goldene Perlen vom Hals (dort unter dem Haar) zum Brustbein, unten ein
    rundes Amulett mit rotem Stein."""
    bm = bmesh.new()        # 0 gold, 1 schuppe (Stein)
    reihe = ((0.044, 1.440), (0.038, 1.424), (0.031, 1.409), (0.024, 1.395), (0.016, 1.382), (0.008, 1.371))
    for s in (1, -1):
        for x, z in reihe:
            ort, _ = treffer(haut, V(x * s, -0.6, z), Y)
            E.kugel(bm, ort - Y * 0.004, (0.0085, 0.0085, 0.0085), seg=8)
    ort, _ = treffer(haut, V(0.0, -0.6, 1.362), Y)
    E.kugel(bm, ort - Y * 0.004, (0.0085, 0.0085, 0.0085), seg=8)
    ort, _ = treffer(haut, V(0.0, -0.6, 1.334), Y)
    E.kugel(bm, ort - Y * 0.005, (0.021, 0.006, 0.021), seg=16)
    E.kugel(bm, ort - Y * 0.010, (0.009, 0.004, 0.009), seg=10, mat=1)
    ob = E.objekt('Kette', bm, ['gold', 'schuppe'])
    haut.gewichte(ob, skelett, erlaubt=['chest', 'neck'])
    return ob


def armreife_bauen(skelett):
    """Je Arm ein goldener Reif am Handgelenk (verdeckt die Naht zur Hand) und einer am Oberarm."""
    teile = []
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        a, b = hand - f * 0.072, hand - f * 0.020
        bm = bmesh.new()
        E.glied(bm, [a, a + f * 0.006, b - f * 0.006, b], [(0.032, 0.035), (0.039, 0.042), (0.036, 0.040), (0.030, 0.034)], Y, seg=24)
        ob = E.objekt('Armreif' + e, bm, ['gold'])
        E.starr(ob, skelett, 'forearm' + e)
        teile.append(ob)
        a, b = schulter + d * 0.150, schulter + d * 0.188
        bm = bmesh.new()
        E.glied(bm, [a, a + d * 0.005, b - d * 0.005, b], [(0.049, 0.052), (0.056, 0.059), (0.055, 0.058), (0.047, 0.050)], Y, seg=24)
        ob = E.objekt('Oberarmreif' + e, bm, ['gold'])
        E.starr(ob, skelett, 'upper_arm' + e)
        teile.append(ob)
    return teile


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen():
    """Oberkoerper wie die Fusseinheiten (bewegung.py), der Schwanz als Kette tail1 .. tailN
    (N = SCHWANZ_KNOCHEN) an der Huefte. Beine gibt es nicht: thigh.L/R und die Schurzknochen sind Attrappen, die
    bewegung.Figur erwartet; sie verformen nichts."""
    k = [
        ('hips', None, V(0, 0.012, 0.930), V(0, 0.004, 1.050)),
        ('spine', 'hips', V(0, 0.004, 1.050), V(0, -0.006, 1.210)),
        ('chest', 'spine', V(0, -0.006, 1.210), V(0, 0.006, 1.430)),
        ('neck', 'chest', V(0, 0.008, 1.440), V(0, 0.004, 1.530)),
        ('head', 'neck', V(0, 0.004, 1.530), E.kopf_s(V(0, 0.004, 1.750))),
        ('flap_front', 'hips', V(0, -0.060, 0.900), V(0, -0.060, 0.700)),
        ('flap_back', 'hips', V(0, 0.060, 0.900), V(0, 0.060, 0.700)),
    ]
    attrappen = ['flap_front', 'flap_back']
    lang = bahn()['s'][-1]
    s0 = SCHWANZ_S0
    vor = 'hips'
    for i in range(SCHWANZ_KNOCHEN):
        a = s0 + (lang - s0) * i / SCHWANZ_KNOCHEN
        b = s0 + (lang - s0) * (i + 1) / SCHWANZ_KNOCHEN
        k.append(('tail%d' % (i + 1), vor, bahn_bei(a), bahn_bei(b)))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        k += [
            ('shoulder' + e, 'chest', V(0.030 * s, 0.004, 1.380), schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * 0.095),
            ('thigh' + e, 'hips', sp(HUEFTE, s), sp(KNIE, s)),
        ]
        attrappen.append('thigh' + e)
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
    for n in attrappen:
        arm.bones[n].use_deform = False
    return ob


def schwanz_gewichte(koerper):
    """Gewichte des Schwanzes nach seiner Laenge statt nach Bone Heat: jeder Punkt haengt an den
    zwei Knochen, zwischen deren Mitten er auf der Mittellinie liegt. Bone Heat rechnet mit dem
    Abstand im Raum; in der Schnecke liegen die Windungen dicht nebeneinander, und beim Entrollen
    zoege eine Windung an der anderen. Nur an der Huefte bleibt Bone Heat (Uebergang zum Rumpf)."""
    b = bahn()
    wo = zuordner()
    me = koerper.data
    n = len(me.vertices)
    lang = b['s'][-1]
    je = (lang - SCHWANZ_S0) / SCHWANZ_KNOCHEN
    s = [None] * n
    for v in me.vertices:
        if v.co.z < 1.0:
            i, _ = wo(v.co)
            if i >= 0:
                s[v.index] = b['s'][i] + (v.co - b['ort'][i]).dot(b['tang'][i])
    # Punkte ohne Zuordnung (Nahtstellen nach dem Glaetten): von den Nachbarn uebernehmen
    nachbarn = [[] for _ in range(n)]
    for e in me.edges:
        a, c = e.vertices
        nachbarn[a].append(c)
        nachbarn[c].append(a)
    offen = [v.index for v in me.vertices if s[v.index] is None and v.co.z < 0.90]
    nachgetragen = len(offen)
    for _ in range(40):
        if not offen:
            break
        neu, rest = {}, []
        for i in offen:
            w = [s[k] for k in nachbarn[i] if s[k] is not None]
            if w:
                neu[i] = sum(w) / len(w)
            else:
                rest.append(i)
        for i, w in neu.items():
            s[i] = w
        offen = rest
    # verschmolzene Windungen? Dann laege eine Kante zwischen zwei weit entfernten Stellen des Schwanzes
    quer = sum(1 for e in me.edges if s[e.vertices[0]] is not None and s[e.vertices[1]] is not None
               and abs(s[e.vertices[0]] - s[e.vertices[1]]) > 0.25)
    gruppe = {g.name: g for g in koerper.vertex_groups}
    name_von = {g.index: g.name for g in koerper.vertex_groups}
    kette = ['hips'] + ['tail%d' % (k + 1) for k in range(SCHWANZ_KNOCHEN)]
    ganz, teils = [], {}
    setzen = {k: {} for k in kette}
    for v in me.vertices:
        w = s[v.index]
        if w is None:
            continue
        f = E.stufe(SCHWANZ_S0 - 0.05, SCHWANZ_S0 + 0.07, w)
        if f <= 0.0:
            continue
        u = (w - SCHWANZ_S0) / je - 0.5
        j = int(math.floor(u))
        t = u - j
        if j < -1:
            j, t = -1, 0.0
        elif j >= SCHWANZ_KNOCHEN - 1:
            j, t = SCHWANZ_KNOCHEN - 1, 0.0
        neu = {kette[j + 1]: 1.0 - t}
        if t > 0.0:
            neu[kette[j + 2]] = t
        if f < 1.0:                         # Uebergang an der Huefte: Bone Heat anteilig behalten
            alt = {name_von[g.group]: g.weight for g in v.groups}
            summe = sum(alt.values()) or 1.0
            misch = {k: x / summe * (1.0 - f) for k, x in alt.items()}
            for k, x in neu.items():
                misch[k] = misch.get(k, 0.0) + x * f
            teils[v.index] = misch
        else:
            for k, x in neu.items():
                setzen[k].setdefault(round(x, 4), []).append(v.index)
        ganz.append(v.index)
    for g in koerper.vertex_groups:
        g.remove(ganz)
    for k, je_wert in setzen.items():
        for x, punkte in je_wert.items():
            gruppe[k].add(punkte, x, 'REPLACE')
    for i, misch in teils.items():
        for k, x in misch.items():
            if x > 1e-4:
                gruppe[k].add([i], x, 'REPLACE')
    E.log('  Schwanz: %d Knochen zu %.1f cm, %d Punkte nach der Laenge gewichtet (%d an der Huefte gemischt, '
          '%d von Nachbarn nachgetragen), %d Kanten zwischen entfernten Windungen' % (
              SCHWANZ_KNOCHEN, je * 100, len(ganz), len(teils), nachgetragen - len(offen), quer))
    if quer:
        raise RuntimeError('Windungen des Schwanzes sind verschmolzen (%d Kanten): beim Entrollen wuerde die Haut reissen' % quer)


def _alle(ob, knochen):
    g = ob.vertex_groups.new(name=knochen)
    g.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')


def figur_bauen():
    koerper = rumpf_bauen()
    skelett = skelett_bauen()
    bpy.ops.object.select_all(action='DESELECT')
    koerper.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    E.log('  Gewichte: %d Gruppen, %d Punkte ohne Gewicht' % (len(koerper.vertex_groups), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    schwanz_gewichte(koerper)
    # Haende: feiner gebaut, starr am Handknochen, in den Koerper gefuegt
    bpy.ops.object.select_all(action='DESELECT')
    for s, e in ((1, '.L'), (-1, '.R')):
        hand = hand_bauen(s)
        _alle(hand, 'hand' + e)
        hand.select_set(True)
    koerper.select_set(True)
    bpy.context.view_layer.objects.active = koerper
    bpy.ops.object.join()
    koerper.data.polygons.foreach_set('use_smooth', [True] * len(koerper.data.polygons))
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    E.log('  Koerper: %d Punkte, %d Flaechen, %d ohne Gewicht, Materialien %s' % (
        len(koerper.data.vertices), len(koerper.data.polygons), leer, [m.name for m in koerper.data.materials]))
    bpy.context.view_layer.update()
    haut = E.Haut(koerper)
    teile = [koerper] + gesicht_bauen(haut, skelett) + ohren_bauen(skelett)
    teile.append(haar_bauen(haut, skelett))
    teile.append(diadem_bauen(skelett))
    teile.append(kette_bauen(haut, skelett))
    teile += armreife_bauen(skelett)
    # alles zusammen so verschieben, dass die Schnecke am Boden um die Zellachse liegt
    schub = Matrix.Translation(VERSATZ)
    for ob in teile:
        ob.data.transform(schub)
    skelett.data.transform(schub)
    bpy.context.view_layer.update()
    E.log('  Teile:', ', '.join(o.name for o in teile))
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, KNOECHEL, {o.name: o for o in teile})
    # Grundriss: was am Boden weiter als 0,35 m von der Achse liegt, hebt die Figur in der Zelle an
    pk = figur.punkte()
    unten = pk[pk[:, 2] < 0.06]
    weit = [float((unten[:, 0] * math.sin(math.pi / 4 * i) - unten[:, 1] * math.cos(math.pi / 4 * i)).max()) for i in range(8)]
    E.log('  Grundriss am Boden: bis %.3f m von der Achse (frei bis 0,347); je Richtung ab vorn in 45-Grad-Schritten: %s' % (
        max(weit), ' '.join('%.2f' % w for w in weit)))
    return figur


def kopf_bilder(name, kam, ton='blau'):
    """Kopf und Brust gross: vorn, schraeg vorn, Seite, schraeg hinten."""
    teile = []
    for drehung in (0, 35, 90, 160):
        E.kamera_stellen(kam, drehung, 6, VERSATZ + V(0, 0.0, 1.570), 0.74, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), E.np.concatenate(teile, axis=1))
