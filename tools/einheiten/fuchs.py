# -*- coding: utf-8 -*-
"""Fuchsmagierin: eine der waehlbaren Schamaninnen (wird von einheit_bauen.py geladen).

Statur, Skelett, Haende und Pfoten kommen aus wolf.py (die abgenommene zweite Fassung der
Werwoelfin); eigen sind hier Kopf, Ohren, Rute, die Felltoene und die Robe. wolf.py bekommt dafuer
nur Stellschrauben, deren Vorgaben die Werwoelfin unveraendert bauen.

Vorgaben des Auftraggebers (2026-12-11): Statur wie die Werwoelfin, andere Felltextur; Robe, nicht
zu lang (die Beine bleiben zu sehen), kurze Aermel; kein Halsband, keine Armreife; die
Stammesfarbe liegt auf der Robe. Was darueber hinaus gewaehlt ist, steht in LIESMICH.md,
Abschnitt "Fuchsmagierin".

Aufbau: Rumpf, Arme und Beine sind die Haut der Werwoelfin ohne Rute und ohne Brustfell. Die Rute
ist ein eigenes Netz (dicker und buschiger), nach ihrer Laenge an tail1..tail4 gewichtet; ihre
Wurzel liegt unter der Robe. Kopf, Haende und Pfoten haengen starr an ihrem Knochen und sind in
das Objekt Koerper gefuegt. Oberteil und Aermel der Robe sind aus der Haut geschnitten (folgen ihr
also genau), der Rock ist eine Glocke um Huefte und Oberschenkel mit einem Schlitz hinten, durch
den die Rute kommt.

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import wolf as W

E = None            # einheit_bauen (Baukasten); von dort gesetzt


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# =============================================================================
# Farben (sRGB). Alle Namen mit fx_, damit sie keine Farbe einer anderen Einheit ueberschreiben.
# =============================================================================

FARBEN = {
    'fx_pelz': '#C9632B',       # Fuchsrot
    'fx_hell': '#F3EDE4',       # Kehle, Brust, Backen, Schnauze unten, Rutenspitze
    'fx_dunkel': '#3B2B29',     # Pfoten und Unterarme, Strumpf bis uebers Sprunggelenk, Ohrspitzen
    'fx_ohr': '#EAD2C8',        # Innenohr
    'fx_kralle': '#D9D0C2',     # helle Krallen (auf den dunklen Pfoten sichtbar)
    'fx_borte': '#4B3459',      # Borten der Robe, Guertel
}
FELL = ['fx_pelz', 'fx_hell', 'fx_dunkel']          # Materialindex 0, 1, 2
# zwischen den Felltoenen zieht der Renderer keine Linie (eingehaengt in einheit_bauen.OHNE_GRENZEN)
OHNE_GRENZEN = (('fx_dunkel', 'fx_pelz', 'fx_hell'),)

# =============================================================================
# Masse (Meter). Wo nichts steht, gelten die der Werwoelfin (wolf.py).
# =============================================================================

# Rute: (y, z, Radius) von der Wurzel zur Spitze; dicker als die der Werwoelfin
RUTE = [
    (0.085, 0.985, 0.030), (0.150, 0.968, 0.052), (0.232, 0.915, 0.082), (0.315, 0.815, 0.100),
    (0.372, 0.690, 0.106), (0.400, 0.562, 0.094), (0.406, 0.458, 0.064), (0.398, 0.378, 0.012),
]
RUTE_HELL = 0.545           # darunter ist die Spitze weiss

# Kopf, von hinten nach vorn: (y, Oberkante z, Unterkante z, halbe Breite); schmalere, spitzere
# Schnauze als die Woelfin
KOPF = [
    (0.095, 1.640, 1.612, 0.020),
    (0.085, 1.678, 1.574, 0.054),
    (0.058, 1.704, 1.552, 0.078),
    (0.022, 1.717, 1.540, 0.087),
    (-0.015, 1.718, 1.536, 0.088),
    (-0.045, 1.708, 1.538, 0.080),
    (-0.066, 1.692, 1.542, 0.068),
    (-0.082, 1.668, 1.546, 0.053),
    (-0.096, 1.643, 1.550, 0.040),
    (-0.115, 1.630, 1.553, 0.032),
    (-0.138, 1.619, 1.557, 0.025),
    (-0.160, 1.608, 1.561, 0.019),
    (-0.178, 1.598, 1.567, 0.013),
    (-0.190, 1.590, 1.574, 0.007),
]

# Ohren: groesser und breiter als bei der Woelfin; (t, halbe Breite, halbe Dicke)
OHR_FUSS, OHR_SPITZE = (0.054, 0.022, 1.692), (0.120, 0.042, 1.850)
OHR = [(-0.16, 0.050, 0.017), (0.00, 0.060, 0.016), (0.25, 0.056, 0.013), (0.45, 0.046, 0.011),
       (0.60, 0.036, 0.009), (0.78, 0.022, 0.007), (0.92, 0.010, 0.004), (1.00, 0.003, 0.002)]
OHR_DUNKEL_AB = 4           # ab diesem Ring ist das Ohr dunkel
OHR_INNEN = [(0.05, 0.022), (0.25, 0.038), (0.45, 0.032), (0.62, 0.022), (0.78, 0.010), (0.86, 0.003)]

# Robe
ROBE_PLUS = 0.0045          # Oberteil und Aermel: so weit ueber der Haut
AERMEL = 0.135              # Aermel ab der Schulter, am Oberarm entlang (Oberarm 0,265)
V_AUSSCHNITT = (1.312, 1.55)    # Spitze des Ausschnitts vorn, Steigung zur Seite
HALS_OBEN = 1.448           # bis hier reicht das Oberteil hinten und an den Seiten
OBERTEIL_UNTEN = 1.080      # unter dem Rock
ROCK_OBEN, SAUM = 1.150, 0.665
ROCK_PLUS = 0.012
ROCK_WEITE = 0.050          # so viel weiter wird der Rock unten (A-Linie)
LOCH_PLUS = 0.030           # Luft im Stoff um die Rutenwurzel
SCHLITZ = 0.032             # halbe Breite des Schlitzes hinten
GUERTEL_Z = (1.118, 1.168)
# Hals kuerzer als bei der Werwoelfin (Rueckmeldung 2026-12-11): Kopf, Kopfknochen und das obere
# Stueck des Halses sitzen so viel tiefer; der Hals wird zwischen HALS_STAUCHEN gestaucht
HALS_KUERZER = 0.035
HALS_STAUCHEN = (1.44, 1.55)


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def zack(u):
    return W.zack(u)


def toenen(ob, fn, mats):
    me = ob.data
    me.materials.clear()
    for n in mats:
        me.materials.append(E.material(n))
    me.polygons.foreach_set('material_index', [fn(p.center) for p in me.polygons])


# =============================================================================
# Felltoene am Koerper (Haut der Werwoelfin)
# =============================================================================

def ton_koerper(c):
    """0 rot, 1 hell, 2 dunkel."""
    x, y, z = abs(c.x), c.y, c.z
    s = 1 if c.x >= 0 else -1
    if x > 0.25:                                # Arm: Unterarm zur Hand hin dunkel
        hand = W.arm_punkte(s)[2]
        f, innen, vorn = W.hand_achsen(s)
        r = c - hand
        w = math.atan2(r.dot(vorn), r.dot(innen)) / (2 * math.pi)
        return 2 if r.dot(f) > -0.105 + 0.022 * zack(w * 6) else 0
    if z < 0.80:                                # Beine: dunkler Strumpf bis ueber das Sprunggelenk
        w = math.atan2(c.x - 0.115 * s, y - 0.03) / (2 * math.pi)
        return 2 if z < 0.430 + 0.036 * zack(w * 6) else 0
    if z > 1.40:                                # Hals: Kehle hell, glatte Grenze
        return 1 if y < 0.012 and x < 0.050 + 0.020 * E.stufe(1.46, 1.56, z) else 0
    rx, ry, cy = E.tabelle(W.RUMPF, z)
    if y < cy - 0.10 * ry and x < E.tabelle(W.BAUCH, z)[0] + 0.018 * zack(z / 0.052):
        return 1
    return 0


# =============================================================================
# Rute
# =============================================================================

def rute_punkt(t):
    """Mittelpunkt, Richtung und Radius der Rute; t = 0 .. len(RUTE) - 1."""
    i = min(int(t), len(RUTE) - 2)
    k = t - i
    a, b = RUTE[i], RUTE[i + 1]
    c = V(0, a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
    return c, V(0, b[0] - a[0], b[1] - a[1]).normalized(), a[2] + (b[2] - a[2]) * k


def rute_bauen():
    """Buschige Rute: dicker Schlauch, rundum Fellzacken, die zur Spitze hin zeigen."""
    bm = bmesh.new()
    E.glied(bm, [V(0, y, z) for y, z, r in RUTE], [(r, r) for y, z, r in RUTE], X, seg=20)
    n = 0
    for i in range(8):
        t = 1.3 + 5.0 * i / 7
        c, tang, r = rute_punkt(t)
        quer = tang.cross(X)
        for k in range(4):
            winkel = math.radians(90 * k + 45 * (i % 2) + 11 * i)
            aus = X * math.cos(winkel) + quer * math.sin(winkel)
            lang = 0.050 + 0.50 * r
            W.buschel(bm, c + aus * r * 0.55, c + aus * (r * 1.10) + tang * lang, 0.030 + 0.22 * r,
                      ref=X if abs(aus.x) < 0.5 else quer)
            n += 1
    c, tang, r = rute_punkt(6.6)
    W.buschel(bm, c, c + tang * 0.085, 0.030, ref=X)          # Pinsel an der Spitze
    ob = E.objekt('Rute', bm, ['fx_pelz'])
    W.netz(ob, 0.005, 10, 0.7, 0.0035)

    def ton(p):
        return 1 if p.z < RUTE_HELL + 0.035 * zack(math.atan2(p.x, p.y - 0.40) / (2 * math.pi) * 6) else 0
    toenen(ob, ton, FELL)
    E.log('  Rute: %d Punkte, %d Zacken' % (len(ob.data.vertices), n))
    return ob


# Knochen der Rute wie bei der Werwoelfin: tail1..4 ueber diese Abschnitte von RUTE
RUTE_KNOCHEN = ((0, 2), (2, 4), (4, 5.5), (5.5, 7))


def rute_gewichte(ob, skelett):
    """Nach der Laenge: jeder Punkt haengt an den zwei Knochen, zwischen deren Mitten er auf der
    Mittellinie liegt; an der Wurzel mit der Huefte gemischt."""
    proben = [i * 7.0 / 400 for i in range(401)]
    kd = KDTree(len(proben))
    for i, t in enumerate(proben):
        kd.insert(rute_punkt(t)[0], i)
    kd.balance()
    mitten = [(a + b) / 2 for a, b in RUTE_KNOCHEN]
    gruppen = {n: ob.vertex_groups.new(name=n) for n in ['hips'] + ['tail%d' % (i + 1) for i in range(4)]}
    for v in ob.data.vertices:
        t = proben[kd.find(v.co)[1]]
        w = {}
        if t <= mitten[0]:
            k = E.stufe(0.15, mitten[0], t)
            w = {'hips': 1 - k, 'tail1': k}
        elif t >= mitten[-1]:
            w = {'tail4': 1.0}
        else:
            for i in range(3):
                if mitten[i] <= t <= mitten[i + 1]:
                    k = (t - mitten[i]) / (mitten[i + 1] - mitten[i])
                    w = {'tail%d' % (i + 1): 1 - k, 'tail%d' % (i + 2): k}
        for n, x in w.items():
            if x > 0.001:
                gruppen[n].add([v.index], x, 'REPLACE')
    E._binden(ob, skelett)


# =============================================================================
# Kopf
# =============================================================================

def kopf_bauen():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, y, (zt + zb) / 2), X, Z, rx, (zt - zb) / 2, 28, 2.15) for y, zt, zb, rx in KOPF])
    W.buschel(bm, V(0, 0.070, 1.610), V(0, 0.124, 1.560), 0.034, ref=X)                         # Nacken
    for s in (1, -1):
        E.kugel(bm, V(0.056 * s, -0.050, 1.606), (0.030, 0.042, 0.026))                          # Jochbein
        # Backenbart: breite Zacken nach aussen hinten unten (der Fuchs ist von vorn ein Dreieck)
        W.buschel(bm, V(0.068 * s, -0.010, 1.596), V(0.120 * s, 0.020, 1.570), 0.027, flach=0.55, ref=Y)
        W.buschel(bm, V(0.068 * s, -0.004, 1.574), V(0.114 * s, 0.030, 1.538), 0.027, flach=0.55, ref=Y)
        W.buschel(bm, V(0.058 * s, 0.006, 1.556), V(0.094 * s, 0.036, 1.506), 0.026, flach=0.6, ref=Y)
        W.buschel(bm, V(0.035 * s, 0.060, 1.598), V(0.058 * s, 0.112, 1.542), 0.028, ref=X)
    kopf = E.objekt('Kopf', bm, ['fx_pelz'])
    W.netz(kopf, 0.0035, 5, 0.5, 0.0012)
    toenen(kopf, ton_kopf, FELL)
    return W.kopf_s(kopf)


def ton_kopf(c):
    x, y, z = abs(c.x), c.y, c.z
    # hell: Schnauze unten, Backen und Backenbart, Kinn, Kehle
    if y <= -0.100:
        grenze = 1.586 + (y + 0.100) * 0.08
    elif y <= -0.040:
        grenze = 1.586 + (y + 0.100) / 0.060 * 0.026
    elif y <= 0.030:
        grenze = 1.612 - (y + 0.040) / 0.070 * 0.010
    else:
        grenze = 1.602 - min(1.0, (y - 0.030) / 0.050) * 0.068
    if y > -0.095:
        grenze += 0.012 * zack(y / 0.028)
    if x > 0.085 and y > -0.03:                   # der Backenbart ganz
        return 1
    return 1 if z < grenze else 0


def ohr_masse(s):
    fuss, spitze = sp(V(*OHR_FUSS), s), sp(V(*OHR_SPITZE), s)
    a = spitze - fuss
    n = V(0.40 * s, -0.91, 0.10)
    n = (n - a.normalized() * n.dot(a.normalized())).normalized()        # Oeffnung nach vorn aussen
    w = a.normalized().cross(n)
    return fuss, a, n, w


def ohren_bauen():
    bm, innen = bmesh.new(), bmesh.new()
    for s in (1, -1):
        fuss, a, n, w = ohr_masse(s)
        ringe = [E.ring(fuss + a * t, w, n, hw, ht, 14) for t, hw, ht in OHR]
        E.loft(bm, ringe[:OHR_DUNKEL_AB + 1], deckel=(True, False), mat=0)
        E.loft(bm, ringe[OHR_DUNKEL_AB:], deckel=(False, True), mat=2)
        dicke = [(t, ht) for t, hw, ht in OHR]
        E.loft(innen, [E.ring(fuss + a * t + n * 0.004, w, n, hw, E.tabelle(dicke, t)[0] - 0.001, 12)
                       for t, hw in OHR_INNEN])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    return W.kopf_s(E.objekt('Ohren', bm, FELL)), W.kopf_s(E.objekt('Innenohr', innen, ['fx_ohr']))


def gesicht_bauen(kopf):
    """Augen (leicht schraeg), Nase an der Schnauzenspitze, Maullinie. Masse vor der
    Vergroesserung um KOPF_MASS, wie in wolf.gesicht_bauen."""
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(kopf, dg)
    KM = W.KOPF_MASS

    def K(x, y, z):
        return W.KOPF_FUSS + (V(x, y, z) - W.KOPF_FUSS) * KM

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

    bm = bmesh.new()        # Materialien: 0 dunkel, 1 auge, 2 glanz, 3 nase, 4 Fell (Lid)
    for s in (1, -1):
        ort, n = von_vorn(0.041 * s, 1.662)
        n = (n + V(0.24 * s, -1.0, 0.15).normalized()).normalized()
        u = Z.cross(n).normalized()
        dreh = Matrix.Rotation(math.radians(5 * s), 3, n) @ Matrix((u, n, n.cross(u))).transposed()
        bu, bv = dreh.col[0], dreh.col[2]
        E.kugel(bm, ort - n * 0.0010 + bu * 0.0015 * s, (0.0190 * KM, 0.0045, 0.0118 * KM), dreh, 16, mat=0)
        E.kugel(bm, ort - n * 0.0002, (0.0110 * KM, 0.0048, 0.0102 * KM), dreh, 16, mat=1)
        E.kugel(bm, ort + n * 0.0005, (0.0030 * KM, 0.0050, 0.0074 * KM), dreh, 12, mat=0)       # Schlitzpupille
        E.kugel(bm, ort + n * 0.0012 - bu * 0.0046 + bv * 0.0018, (0.0026 * KM, 0.0045, 0.0026 * KM), dreh, 8, mat=2)
        E.kugel(bm, ort + n * 0.0036 + bv * 0.0172 * KM, (0.0205 * KM, 0.0062, 0.0070 * KM), dreh, 16, mat=4)
    ort, _ = von_vorn(0, 1.583)
    E.kugel(bm, ort + V(0, 0.004, 0.001), (0.0150 * KM, 0.0110 * KM, 0.0110 * KM), seg=14, mat=3)
    seite = [(-0.104, 1.5700), (-0.118, 1.5682), (-0.134, 1.5684), (-0.150, 1.5700), (-0.164, 1.5725), (-0.176, 1.5758)]
    linie = []
    for s in (1, -1):
        teil = [von_der_seite(s, y, z)[0] + X * s * 0.0006 for y, z in seite]
        if s > 0:
            linie += teil + [von_vorn(x, z)[0] - Y * 0.0006 for x, z in ((0.004, 1.5790), (-0.004, 1.5790))]
        else:
            linie += list(reversed(teil))
    E.glied(bm, linie, [(0.0024, 0.0024)] * len(linie), Z, seg=6, mat=0)
    return E.objekt('Gesicht', bm, ['dunkel', 'auge', 'glanz', 'nase', 'fx_pelz'])


# =============================================================================
# Robe: Stammesfarbe (Material tuch), Borten und Guertel dunkel
# =============================================================================

def am_arm(c):
    """(Seite, Abstand von der Schulter am Arm entlang, Abstand von der Armachse)."""
    s = 1 if c.x >= 0 else -1
    schulter, ellbogen, hand, d, f = W.arm_punkte(s)
    r = c - schulter
    t = r.dot(d)
    return s, t, (r - d * t).length


BRUST = (0.068, -0.082, 1.300, 0.068, 0.054)     # wolf.rumpf_bauen: Mitte x, y, z und Radien x, y


def spannen(co):
    """Vorn zwischen Brust und Guertel liegt der Stoff nicht in der Falte unter der Brust und
    nicht zwischen den Bruesten, sondern spannt gerade von der Brust zum Guertel."""
    if co.y > -0.02 or not (1.12 < co.z < BRUST[2]):
        return co
    mx, my, mz, rx, ry = BRUST
    dx = abs(co.x) - mx
    if dx <= 0:
        vorn = my - ry
    elif dx < rx:
        vorn = my - ry * math.sqrt(1 - (dx / rx) ** 2)
    else:
        return co
    unten = E.tabelle(W.RUMPF, 1.12)
    taille = unten[2] - unten[1] * math.sqrt(max(0.0, 1 - min(1.0, abs(co.x) / unten[0]) ** 2.2))
    k = (mz - co.z) / (mz - 1.12)
    linie = vorn + (taille - vorn) * k ** 1.4
    return V(co.x, min(co.y, linie), co.z) if linie < co.y else co


def oberteil_drin(c):
    s, t, quer = am_arm(c)
    if t > 0.0 and quer < 0.088:                 # Arm
        return t < AERMEL
    if c.z < OBERTEIL_UNTEN or c.z > HALS_OBEN:
        return False
    if c.y < -0.02 and c.z > V_AUSSCHNITT[0] + abs(c.x) * V_AUSSCHNITT[1]:
        return False
    return True


def aus_haut(koerper, name, mat, drin, plus, staerke, formen=None):
    """Kleidung aus den Flaechen des Koerpers: behaelt die Flaechen mit drin(Mittelpunkt),
    rundet die Raender und versetzt um plus nach aussen. Liefert das Objekt und seine
    Randschleifen (fuer die Borten)."""
    bm = bmesh.new()
    bm.from_mesh(koerper.data)
    for lage in list(bm.verts.layers.deform.values()):
        bm.verts.layers.deform.remove(lage)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not drin(f.calc_center_median())], context='FACES')
    # kleine Inseln (Achsel) weg
    inseln = _inseln(bm)
    for insel in inseln[1:]:
        if len(insel) < 200:
            bmesh.ops.delete(bm, geom=list(insel), context='FACES')
    E.rand_glaetten(bm, 6)
    if formen:
        for v in bm.verts:
            v.co = formen(v.co)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * plus
    for f in bm.faces:
        f.material_index = 0
        f.smooth = True
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(E.material(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    schleifen = randschleifen(ob)
    E.dicke(ob, staerke, gleich=False)
    return ob, schleifen


def _inseln(bm):
    """Zusammenhaengende Flaechengruppen, die groesste zuerst."""
    frei = set(bm.faces)
    gruppen = []
    while frei:
        start = frei.pop()
        g, offen = {start}, [start]
        while offen:
            f = offen.pop()
            for e in f.edges:
                for nb in e.link_faces:
                    if nb in frei:
                        frei.discard(nb)
                        g.add(nb)
                        offen.append(nb)
        gruppen.append(g)
    return sorted(gruppen, key=len, reverse=True)


def randschleifen(ob):
    """Die Randschleifen eines Netzes (vor dem Aufdicken): Listen von (Punkt, Normale)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    rand = {e for e in bm.edges if e.is_boundary}
    schleifen = []
    while rand:
        # feste Reihenfolge (seit 2026-12-20): set.pop() zog eine Kante nach Speicheradresse, Anfang und Lauf
        # jeder Schleife wechselten von Lauf zu Lauf (die Fransen der Drachenmaid sassen jedes Mal anders)
        e = min(rand, key=lambda x: x.index)
        rand.discard(e)
        kette = [e.verts[0], e.verts[1]]
        while True:
            v = kette[-1]
            weiter = sorted((x for x in v.link_edges if x in rand), key=lambda x: x.index)
            if not weiter:
                break
            rand.discard(weiter[0])
            kette.append(weiter[0].other_vert(v))
        if kette[-1] == kette[0]:
            kette.pop()
        schleifen.append([(v.co.copy(), v.normal.copy()) for v in kette])
    bm.free()
    return schleifen


def borte(bm, schleife, breit, dick, ueber, seg=8):
    """Wulst entlang einer geschlossenen Randschleife: breit in der Stoffebene, dick nach aussen;
    ueber = wie weit die Mitte ueber dem Rand nach aussen liegt."""
    n = len(schleife)
    ringe = []
    for i, (p, no) in enumerate(schleife):
        t = (schleife[(i + 1) % n][0] - schleife[i - 1][0]).normalized()
        no = (no - t * no.dot(t)).normalized()
        b = no.cross(t)
        mitte = p + no * ueber
        ringe.append([mitte + no * (dick * math.cos(2 * math.pi * k / seg)) + b * (breit * math.sin(2 * math.pi * k / seg))
                      for k in range(seg)])
    vr = [[bm.verts.new(q) for q in r] for r in ringe]
    for i in range(n):
        a, c = vr[i], vr[(i + 1) % n]
        for k in range(seg):
            f = bm.faces.new((a[k], a[(k + 1) % seg], c[(k + 1) % seg], c[k]))
            f.smooth = True


def oberteil_bauen(koerper, haut, skelett):
    """Oberteil mit kurzen Aermeln, aus der Haut geschnitten; Borten an Ausschnitt und Aermeln
    (der untere Rand liegt unter dem Rock)."""
    oben, schleifen = aus_haut(koerper, 'Robe', E.STAMMESFARBE, oberteil_drin, ROBE_PLUS, 0.004, formen=spannen)
    haut.gewichte(oben, skelett)
    bm = bmesh.new()
    for schleife in schleifen:
        if sum(p.z for p, _ in schleife) / len(schleife) < OBERTEIL_UNTEN + 0.04:
            continue
        borte(bm, schleife, 0.0085, 0.0035, 0.004)
    borten = E.objekt('Robe_Borte', bm, ['fx_borte'])
    haut.gewichte(borten, skelett)
    return [oben, borten]


def koerper_bvh(koerper):
    """BVH nur aus Rumpf und Beinen (ohne Arme), fuer die Glocke des Rocks."""
    me = koerper.data
    pk = [v.co.copy() for v in me.vertices]
    flaechen = [list(p.vertices) for p in me.polygons if abs(p.center.x) < 0.235 or p.center.z < 0.80]
    return BVHTree.FromPolygons(pk, flaechen)


def falte(phi, t):
    """Falten des Rocks: Faktor auf den Radius, t = 0 oben .. 1 am Saum (fuchs_natur.py setzt eigene)."""
    return 1.0 + 0.035 * t * math.cos(phi * 9)


def rock_bauen(koerper, haut, skelett):
    """Glocke von der Taille bis zur Mitte der Oberschenkel: oben eng am Koerper, unter der
    breitesten Stelle der Huefte zieht sie nicht mehr ein und wird zum Saum etwas weiter.
    Hinten ein Schlitz von der Rutenwurzel bis zum Saum."""
    bvh = koerper_bvh(koerper)
    n_phi, zeilen = 72, 28
    zs = [ROCK_OBEN + (SAUM - ROCK_OBEN) * i / (zeilen - 1) for i in range(zeilen)]
    rad = [[0.0] * n_phi for _ in zs]
    for j in range(n_phi):
        phi = 2 * math.pi * j / n_phi
        r_vor = 0.0
        for i, z in enumerate(zs):
            cy = E.tabelle(W.RUMPF, max(z, 0.79))[2]
            richtung = V(math.cos(phi), math.sin(phi), 0)
            mitte = V(0, cy, z)
            ort, _, _, dist = bvh.ray_cast(mitte + richtung * 0.5, -richtung, 0.5)
            r = 0.0 if ort is None else 0.5 - dist
            r += ROCK_PLUS + 0.010 * max(0.0, math.sin(phi)) * E.stufe(1.02, 0.92, z)
            if z < 1.00:                        # unter der Huefte nicht mehr einziehen
                r = max(r, r_vor)
            rad[i][j] = r
            r_vor = r
    # entlang des Umfangs glaetten (Ausreisser der Strahlen), nie nach innen
    for _ in range(3):
        for i in range(zeilen):
            alt = rad[i][:]
            for j in range(n_phi):
                rad[i][j] = max(alt[j], (alt[j - 1] + 2 * alt[j] + alt[(j + 1) % n_phi]) / 4)

    def punkt(i, j):
        z = zs[i]
        phi = 2 * math.pi * j / n_phi
        t = E.stufe(0.96, SAUM, z)
        r = (rad[i][j] + ROCK_WEITE * t) * falte(phi, t)
        cy = E.tabelle(W.RUMPF, max(z, 0.79))[2]
        return V(r * math.cos(phi), cy + r * math.sin(phi), z)

    c_rute, _, r_rute = rute_punkt(0.0)

    def behalten(i, j):
        p = (punkt(i, j) + punkt(i + 1, (j + 1) % n_phi)) / 2
        if p.y > 0 and abs(p.x) < SCHLITZ and p.z < c_rute.z + 0.02:
            return False
        for k in range(9):                      # Loch um die Rutenwurzel
            c, _, r = rute_punkt(k * 0.25)
            if (p - c).length < r + LOCH_PLUS:
                return False
        return True

    bm = bmesh.new()
    E.schale(bm, n_phi, zeilen, punkt, behalten)
    E.rand_glaetten(bm, 3)
    rock = E.objekt('Robe_Rock', bm, [E.STAMMESFARBE], innen=V(0, 0.02, 0.9))
    schleifen = randschleifen(rock)
    E.dicke(rock, 0.006, nach_aussen=False)

    def fest(co):
        oben = E.stufe(1.04, 1.12, co.z)                   # Taille: Wirbelsaeule
        k = E.stufe(0.97, 0.84, co.z) * (1.0 if co.y < 0.02 else 0.6)
        links = E.stufe(-0.07, 0.07, co.x)
        w = {'spine': oben, 'hips': (1 - oben) * (1 - k),
             'thigh.L': (1 - oben) * k * links, 'thigh.R': (1 - oben) * k * (1 - links)}
        return {n: x for n, x in w.items() if x > 0.0}
    misch_gewichte(haut, rock, skelett, fest)
    bm = bmesh.new()
    for schleife in schleifen:
        borte(bm, schleife, 0.010, 0.0035, 0.002)
    borten = E.objekt('Rock_Borte', bm, ['fx_borte'])
    misch_gewichte(haut, borten, skelett, fest)
    return [rock, borten]


ROCK_AM_KOERPER = (0.90, 1.00)      # darueber folgt der Rock den Gewichten der Haut, darunter fest()


def misch_gewichte(haut, ob, skelett, fest, k=6):
    """Wo der Rock am Koerper anliegt (Taille, Huefte), nimmt er die Gewichte der Haut darunter
    (sonst stoesst die Huefte durch, wenn sie sich anders bewegt als der Rock); wo er frei
    haengt, die von fest(). Dazwischen gemischt."""
    gruppen = {}
    for v in ob.data.vertices:
        a = E.stufe(ROCK_AM_KOERPER[0], ROCK_AM_KOERPER[1], v.co.z)
        w = {n: x * (1 - a) for n, x in fest(v.co).items()}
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
        summe = sum(w.values())
        for n, x in w.items():
            if x / summe < 0.01:
                continue
            if n not in gruppen:
                gruppen[n] = ob.vertex_groups.new(name=n)
            gruppen[n].add([v.index], x / summe, 'REPLACE')
    E._binden(ob, skelett)


def guertel_bauen(koerper, haut, skelett):
    """Breiter Guertel in der Taille ueber dem Rock, vorn links ein Knoten mit zwei Enden."""
    bvh = koerper_bvh(koerper)
    n = 64
    zz = [GUERTEL_Z[0], (GUERTEL_Z[0] + GUERTEL_Z[1]) / 2, GUERTEL_Z[1]]

    def punkt(i, j):
        z = zz[i]
        phi = 2 * math.pi * j / n
        cy = E.tabelle(W.RUMPF, z)[2]
        richtung = V(math.cos(phi), math.sin(phi), 0)
        ort, _, _, dist = bvh.ray_cast(V(0, cy, z) + richtung * 0.5, -richtung, 0.5)
        r = 0.12 if ort is None else 0.5 - dist
        return V(0, cy, z) + richtung * (r + ROCK_PLUS + (0.010, 0.014, 0.010)[i])

    bm = bmesh.new()
    E.schale(bm, n, 3, punkt, lambda i, j: True)
    band = E.objekt('Guertel', bm, ['fx_borte'], innen=V(0, 0, 1.14))
    E.dicke(band, 0.006)
    haut.gewichte(band, skelett, erlaubt=['hips', 'spine'])
    # Knoten und Enden vorn auf ihrer linken Seite
    knoten = punkt(1, int(n * 0.70))             # phi 252 Grad: vorn, leicht links
    bm = bmesh.new()
    E.kugel(bm, knoten + V(0, -0.010, 0), (0.024, 0.016, 0.020), seg=12)
    for dx, lang, kipp in ((-0.010, 0.150, -0.10), (0.014, 0.125, 0.16)):
        a = knoten + V(dx, -0.012, -0.012)
        b = a + V(kipp * 0.25 * lang, -0.010, -lang)
        E.glied(bm, [a, a.lerp(b, 0.5), b], [(0.016, 0.004), (0.018, 0.004), (0.020, 0.004)], Y, seg=10)
    enden = E.objekt('Guertel_Knoten', bm, ['fx_borte'])
    haut.gewichte(enden, skelett, fest=lambda co: {'hips': 1.0})
    return [band, enden]


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def hals_kuerzen(rumpf, skelett):
    """Staucht den Hals des Rumpfs um HALS_KUERZER und setzt Hals- und Kopfknochen tiefer
    (vor dem Gewichten)."""
    a, b = HALS_STAUCHEN
    for v in rumpf.data.vertices:
        if v.co.z > a:
            v.co.z -= HALS_KUERZER * E.stufe(a, b, v.co.z)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    kn = skelett.data.edit_bones
    kn['neck'].tail.z -= HALS_KUERZER
    kn['head'].head.z -= HALS_KUERZER
    kn['head'].tail.z -= HALS_KUERZER
    bpy.ops.object.mode_set(mode='OBJECT')


def tiefer(ob):
    ob.data.transform(Matrix.Translation((0.0, 0.0, -HALS_KUERZER)))
    return ob


def figur_bauen():
    rumpf = W.rumpf_bauen(mit_rute=False, ton=ton_koerper, mats=FELL, brustfell=False)
    skelett = W.skelett_bauen(rute=rute_punkt)
    hals_kuerzen(rumpf, skelett)
    # der Rumpf hat keine Rute: die Rutenknochen bleiben beim Gewichten draussen
    for i in range(4):
        skelett.data.bones['tail%d' % (i + 1)].use_deform = False
    bpy.ops.object.select_all(action='DESELECT')
    rumpf.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for i in range(4):
        skelett.data.bones['tail%d' % (i + 1)].use_deform = True
    leer = sum(1 for v in rumpf.data.vertices if not v.groups)
    E.log('  Gewichte: %d Gruppen, %d Punkte ohne Gewicht' % (len(rumpf.vertex_groups), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    bpy.context.view_layer.update()
    haut = E.Haut(rumpf)
    # Robe aus der Haut, solange der Koerper nur Rumpf, Arme und Beine ist
    robe = oberteil_bauen(rumpf, haut, skelett) + rock_bauen(rumpf, haut, skelett) + guertel_bauen(rumpf, haut, skelett)
    rute = rute_bauen()
    rute_gewichte(rute, skelett)
    # starre Teile aus Fell: Kopf, Ohren, Haende, Pfoten -> in den Koerper fuegen
    kopf = kopf_bauen()
    bpy.context.view_layer.update()
    gesicht = gesicht_bauen(kopf)
    ohren, innenohr = ohren_bauen()
    for ob in (kopf, gesicht, ohren, innenohr):        # gebaut wie bei der Woelfin, dann tiefer gesetzt
        tiefer(ob)
    fell = [(kopf, 'head'), (ohren, 'head')]
    teile = [(gesicht, 'head'), (innenohr, 'head')]
    for s, e in ((1, '.L'), (-1, '.R')):
        for bau, knochen in ((W.hand_bauen, 'hand' + e), (W.pfote_bauen, 'toe' + e)):
            ob, krallen = bau(s)
            ob.data.materials.clear()
            ob.data.materials.append(E.material('fx_dunkel'))
            krallen.data.materials.clear()
            krallen.data.materials.append(E.material('fx_kralle'))
            fell.append((ob, knochen))
            teile.append((krallen, knochen))
    bpy.ops.object.select_all(action='DESELECT')
    for ob, knochen in fell:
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
    alle = [koerper, rute] + robe + [ob for ob, _ in teile]
    E.log('  Teile:', ', '.join(o.name for o in alle))
    skelett.hide_render = True
    return E.bewegung.Figur(skelett, koerper, W.arm_punkte, W.HUEFTE, W.KNIE, W.HOCKE, {o.name: o for o in alle})


def kopf_bilder(name, kam, ton='blau'):
    """Der Kopf gross: vorn, schraeg vorn, Seite, schraeg hinten."""
    teile = []
    for drehung in (0, 35, 90, 145):
        E.kamera_stellen(kam, drehung, 6, V(0, -0.03, 1.665 - HALS_KUERZER), 0.60, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), E.np.concatenate(teile, axis=1))
