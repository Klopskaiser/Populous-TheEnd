# -*- coding: utf-8 -*-
"""Harpie: eine der waehlbaren Schamaninnen (wird von einheit_bauen.py geladen).

Vorlage war ein Bild des Auftraggebers (Frau mit Fluegeln an den Unterarmen und Vogelbeinen).
Die Figur ist hier neu aus Code gebaut; Vorgaben, Masse und Aufbau stehen in LIESMICH.md,
Abschnitt "Harpie".

Aufbau: Rumpf, Arme (Unterarm und Fluegelhand gefiedert) und Beine sind eine Haut (Voxel-Netz,
Gewichte aus Bone Heat). Kopf und Krallenfuesse sind feiner gebaut, haengen starr an ihrem
Knochen und sind in dasselbe Objekt gefuegt. Die Schwingen sind einzelne Federn; je zwei bis
drei haengen starr an einem eigenen Knochen (sec1..3 am Unterarm, prim1..3 an der Fluegelhand),
ueber die sich der Faecher schliessen und oeffnen laesst. Gebaut ist der Fluegel offen.
Top und Shorts sind aus der Haut geschnitten (dieselben Flaechen, nach aussen versetzt).

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

E = None            # einheit_bauen (Baukasten); von dort gesetzt
FIGUR = None        # die gebaute Figur (fuer die Zusatzbilder)


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# Farben (sRGB), in einheit_bauen.FARBEN eingehaengt. Keine darf dem Tuch (#E9D7A8) auf 0,03
# nahekommen: die Maske der Stammesfarbe entsteht aus dessen Farbe.
FARBEN = {
    'hp_haut': '#E6B08A',
    'hp_feder': '#EEEBE4',          # Schwingen und Aermel, abwechselnd mit hp_feder_b
    'hp_feder_b': '#D2CEC5',
    'hp_feder_spitze': '#5F544C',   # dunkle Federspitzen
    'hp_decke': '#CBBFAE',          # Deckfedern, abwechselnd mit hp_decke_b
    'hp_decke_b': '#B8AB98',
    'hp_schuppe': '#D29E42',        # Vogelhaut der Beine: Grundton
    'hp_schuppe_b': '#EFCB78',      # Schilde vorn, abwechselnd b und c
    'hp_schuppe_c': '#E2B75E',
    'hp_schuppe_dunkel': '#8A6238',  # Band am Sprunggelenk
    'hp_top': '#40445A',
    'hp_shorts': '#80583A',
    'hp_bund': '#5A3D28',
}
# Zwischen den beiden Toenen der Schwingen und zwischen denen der Deckfedern zieht der Renderer
# keine Linie (einheit_bauen.OHNE_GRENZEN): in der Spielzelle wuerden die vielen Linien das
# Gefieder grau machen. Die Schilde der Beine behalten ihre Linien.
OHNE_GRENZEN = (('hp_feder_b', 'hp_feder'), ('hp_decke_b', 'hp_decke'))
HAUT, FEDER, SCH_A, SCH_B, SCH_C, SCH_D, FEDER_B = range(7)
MATS_KOERPER = ['hp_haut', 'hp_feder', 'hp_schuppe', 'hp_schuppe_b', 'hp_schuppe_c', 'hp_schuppe_dunkel', 'hp_feder_b']
MATS_FLUEGEL = ['hp_feder', 'hp_feder_b', 'hp_feder_spitze', 'hp_decke', 'hp_decke_b']

# =============================================================================
# Masse (Meter). Scheitel nach dem Anheben rund 1,89 (der Kopf ist wie bei den Fusseinheiten um E.KOPF_MASS vergroessert).
# =============================================================================

# Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y)
RUMPF = [
    (0.812, 0.056, 0.060, 0.012),
    (0.850, 0.124, 0.090, 0.014),
    (0.898, 0.164, 0.104, 0.016),
    (0.950, 0.176, 0.108, 0.016),
    (1.000, 0.166, 0.102, 0.010),
    (1.050, 0.142, 0.093, 0.003),
    (1.100, 0.120, 0.086, -0.004),
    (1.150, 0.113, 0.083, -0.007),
    (1.205, 0.121, 0.087, -0.008),
    (1.265, 0.137, 0.095, -0.006),
    (1.325, 0.149, 0.098, -0.002),
    (1.378, 0.152, 0.092, 0.004),
    (1.415, 0.122, 0.076, 0.008),
    (1.445, 0.070, 0.060, 0.010),
]
RUMPF_EXP = 2.2
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.165, 0.004, 1.385)
OBERARM, UNTERARM, HAND = 0.265, 0.240, 0.105        # HAND: Fluegelhand (Stummel statt einer Hand)
# Beine: seit der Rueckmeldung vom 2026-12-11 rund 10 % laenger (Ober- und Unterschenkel, der Fuss
# blieb). Gebaut wird dafuer mit dem Boden bei z = GRUND unter null; figur_bauen hebt am Ende
# alles um -GRUND an. So bleiben die Hoehen des Oberkoerpers und die Kopftabelle der
# Fusseinheiten (E.KOPF, E.haar_punkt), wie sie sind. Alle Masse hier gelten vor dem Anheben.
GRUND = -0.0915
HUEFTE = V(0.096, 0.010, 0.915)
KNIE = V(0.102, -0.034, 0.495)
HOCKE = V(0.108, 0.052, 0.1585)         # Sprunggelenk (Ferse, 25 cm ueber dem Boden); fuer die Bewegungen der "Knoechel"
FUSS_AUSSEN = math.radians(8)
BALLEN = (0.0, -0.122, 0.050)           # im Fuss (Ursprung unter dem Sprunggelenk am Boden, -y = vorn)
SCHUPPEN_AB = 0.705                     # bis hier hinauf reicht die Vogelhaut am Oberschenkel
# Kopf unterhalb der Ohren (schmaleres Kinn als die Fusseinheiten); darueber gilt E.KOPF,
# damit E.haar_punkt passt: (z, halbe Breite, halbe Tiefe, Mitte y)
KINN = [
    (1.508, 0.016, 0.018, -0.046),
    (1.520, 0.036, 0.044, -0.032),
    (1.545, 0.057, 0.072, -0.014),
    (1.580, 0.073, 0.090, -0.005),
]

# Schwingen, gebaut offen. Knochen: (Elternknochen, [(Lage, Winkel, Laenge, halbe Breite)]).
# Lage: Anteil am Unterarm (Ellbogen -> Handgelenk) bzw. an der Fluegelhand. Winkel: Grad von
# der Unterarmrichtung zur Hinterkante (90 = quer zum Arm nach hinten).
SCHWINGEN = {
    'sec1': ('forearm', [(0.04, 112, 0.300, 0.040), (0.21, 104, 0.330, 0.041)]),
    'sec2': ('forearm', [(0.38, 97, 0.355, 0.042), (0.54, 91, 0.375, 0.042)]),
    'sec3': ('forearm', [(0.70, 85, 0.395, 0.041), (0.86, 79, 0.415, 0.040)]),
    'prim1': ('hand', [(0.00, 70, 0.450, 0.038), (0.24, 60, 0.490, 0.036)]),
    'prim2': ('hand', [(0.44, 49, 0.520, 0.035), (0.62, 38, 0.540, 0.034)]),
    'prim3': ('hand', [(0.78, 27, 0.540, 0.032), (0.90, 16, 0.510, 0.030), (0.98, 6, 0.460, 0.028)]),
}
# Winkel der Knochen bei geschlossenem Faecher (Mittel ihrer Federn)
ZU = {'sec1': 32.0, 'sec2': 25.0, 'sec3': 19.0, 'prim1': 14.0, 'prim2': 9.0, 'prim3': 3.0}


def offen(knochen):
    """Mittlerer Winkel der Federn eines Knochens im offenen Fluegel."""
    federn = SCHWINGEN[knochen][1]
    return sum(f[1] for f in federn) / len(federn)


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def arm_punkte(s):
    d = V(math.cos(ARM_WINKEL) * s, 0.0, -math.sin(ARM_WINKEL))
    schulter = sp(SCHULTER, s)
    ellbogen = schulter + d * OBERARM
    f = (d + V(0, -0.10, 0)).normalized()       # Unterarm leicht nach vorn
    hand = ellbogen + f * UNTERARM
    return schulter, ellbogen, hand, d, f


def fluegel_achsen(s):
    """Unterarmrichtung f, Hinterkante h (in der Ruhehaltung nach hinten), Oberseite n (aussen oben)."""
    f = arm_punkte(s)[4]
    h = (Y - f * Y.dot(f)).normalized()
    return f, h, f.cross(h) * s


def falt_achse(s):
    """Um diese Achse (Ruhehaltung) dreht + von der Unterarmrichtung zur Hinterkante."""
    f, h, n = fluegel_achsen(s)
    return f.cross(h)


def feder_richtung(s, grad):
    f, h, n = fluegel_achsen(s)
    w = math.radians(grad)
    return f * math.cos(w) + h * math.sin(w)


def feder_wurzel(s, eltern, lage):
    schulter, ellbogen, hand, d, f = arm_punkte(s)
    return (ellbogen + f * (UNTERARM * lage)) if eltern == 'forearm' else (hand + f * (HAND * lage))


def fuss_lage(s):
    """Liefert L(x, y, z): Punkt im Fuss (Ursprung unter dem Sprunggelenk am Boden, -y = nach vorn)."""
    kc = sp(HOCKE, s)
    dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
    o = V(kc.x, kc.y, GRUND)
    return (lambda x, y, z: o + dr @ V(x, y, z)), dr


def zack(u):
    """Dreieckswelle 0..1 mit Periode 1: gezackte Grenzen."""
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


def toenen(ob, mats, fn):
    """Materialien nach der Lage: fn(Mittelpunkt, Normale der Flaeche) -> Index in mats."""
    me = ob.data
    me.materials.clear()
    for n in mats:
        me.materials.append(E.material(n))
    me.polygons.foreach_set('material_index', [fn(p.center, p.normal) for p in me.polygons])


def buschel(bm, fuss, spitze, r, flach=1.0, ref=None, seg=10, mat=0):
    """Zacke (Haarstraehne, Federbueschel): spitzer Kegel von fuss nach spitze."""
    d = spitze - fuss
    if ref is None:
        ref = Z if abs(d.normalized().z) < 0.85 else Y
    pk = [fuss - d * 0.18, fuss + d * 0.22, fuss + d * 0.58, fuss + d * 0.86, spitze]
    rr = [r * 0.90, r, r * 0.74, r * 0.38, r * 0.06]
    E.glied(bm, pk, [(x, x * flach) for x in rr], ref, seg, mat=mat)


def _alle(ob, knochen):
    g = ob.vertex_groups.new(name=knochen)
    g.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')


# =============================================================================
# Rumpf, Arme, Beine
# =============================================================================

def bein_punkte(s):
    return sp(HUEFTE, s), sp(KNIE, s), sp(HOCKE, s), fuss_lage(s)[0](*BALLEN)


def rumpf_bauen():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, rx, ry, 28, RUMPF_EXP) for z, rx, ry, cy in RUMPF])
    E.loft(bm, [E.ring(V(0, cy, z), X, Y, r, r * 1.04, 16) for z, r, cy in
                ((1.385, 0.062, 0.010), (1.440, 0.054, 0.009), (1.500, 0.050, 0.006), (1.570, 0.050, 0.003))])
    for s in (1, -1):
        E.kugel(bm, V(0.066 * s, -0.080, 1.302), (0.064, 0.050, 0.058))          # Brust
        E.kugel(bm, V(0.074 * s, 0.070, 0.928), (0.088, 0.082, 0.094))           # Gesaess
        E.kugel(bm, V(0.070 * s, 0.076, 1.305), (0.048, 0.024, 0.064))           # Schulterblatt
        # Schulterguertel wie bei der Werwoelfin: Kappenmuskel, Schluesselbein, Fuellung zur Achsel
        E.kugel(bm, V(0.076 * s, 0.022, 1.410), (0.068, 0.046, 0.028), Matrix.Rotation(math.radians(22 * s), 3, 'Y'))
        E.glied(bm, [V(0.018 * s, -0.060, 1.410), V(0.080 * s, -0.048, 1.408), V(0.144 * s, -0.024, 1.400)],
                [(0.011, 0.011)] * 3, Z, seg=8)
        E.kugel(bm, V(0.122 * s, 0.006, 1.380), (0.064, 0.058, 0.045))
        # Arm: Oberarm Haut, ab dem Ellbogen gefiedert und dicker, die Hand ein spitzer Stummel
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        oben = V(math.sin(ARM_WINKEL) * s, 0.0, math.cos(ARM_WINKEL))             # quer zum Arm, nach aussen oben
        am_arm = Matrix((oben, Y, d)).transposed()
        E.kugel(bm, schulter + d * 0.034 + oben * 0.004, (0.047, 0.053, 0.076), am_arm)
        E.glied(bm,
                [schulter - d * 0.03, schulter + d * 0.06, schulter + d * 0.14, schulter + d * 0.21, ellbogen,
                 ellbogen + f * 0.05, ellbogen + f * 0.12, hand - f * 0.04, hand + f * 0.02, hand + f * 0.065,
                 hand + f * HAND],
                [(0.046, 0.048), (0.050, 0.052), (0.048, 0.051), (0.043, 0.046), (0.042, 0.044),
                 (0.051, 0.055), (0.050, 0.054), (0.042, 0.046), (0.036, 0.039), (0.027, 0.029), (0.010, 0.010)], Y)
        E.kugel(bm, schulter + d * 0.135 - Y * 0.014, (0.036, 0.036, 0.082), am_arm)
        E.kugel(bm, schulter + d * 0.120 + Y * 0.016, (0.036, 0.035, 0.088), am_arm)
        # Federkragen am Ellbogen: Zacken zum Oberarm hin
        for k in range(6):
            w = 2 * math.pi * (k + 0.5) / 6
            aus = oben * math.cos(w) + Y * math.sin(w)
            buschel(bm, ellbogen + aus * 0.030 + d * 0.012, ellbogen - d * 0.078 + aus * 0.068, 0.024, flach=0.6, ref=aus)
        # Bein: Oberschenkel, Unterschenkel, langer Fuss vom Sprunggelenk nach vorn unten zum Ballen
        hu, kn, kc, ba = bein_punkte(s)
        E.glied(bm,
                [hu.lerp(kn, -0.04), hu.lerp(kn, 0.22), hu.lerp(kn, 0.52), hu.lerp(kn, 0.80), kn + V(0, -0.004, 0),
                 kn.lerp(kc, 0.25) + V(0, 0.008, 0), kn.lerp(kc, 0.60) + V(0, 0.004, 0), kc,
                 kc.lerp(ba, 0.30), kc.lerp(ba, 0.68), ba, ba + (ba - kc).normalized() * 0.02],
                [(0.082, 0.094), (0.084, 0.097), (0.075, 0.086), (0.060, 0.069), (0.052, 0.058),
                 (0.054, 0.066), (0.047, 0.055), (0.043, 0.050),
                 (0.045, 0.050), (0.045, 0.050), (0.048, 0.050), (0.045, 0.047)], Y)
        am_schenkel = Matrix.Rotation(math.radians(-7), 3, 'X')
        E.kugel(bm, hu.lerp(kn, 0.42) + V(0.004 * s, -0.044, 0), (0.053, 0.041, 0.155), am_schenkel)    # Strecker vorn
        E.kugel(bm, hu.lerp(kn, 0.34) + V(0.040 * s, -0.006, 0), (0.042, 0.062, 0.150), am_schenkel)    # aussen
        E.kugel(bm, hu.lerp(kn, 0.42) + V(0, 0.050, 0), (0.051, 0.039, 0.140), am_schenkel)             # Beuger hinten
        E.kugel(bm, kn.lerp(kc, 0.28) + V(0, 0.030, 0.008), (0.040, 0.037, 0.100), Matrix.Rotation(math.radians(14), 3, 'X'))  # Wade
        E.kugel(bm, kn + V(0, -0.040, 0.000), (0.032, 0.024, 0.040))             # Knie
        E.kugel(bm, kc + V(0, 0.022, 0.008), (0.028, 0.030, 0.042))              # Ferse am Sprunggelenk
    roh = E.objekt('Koerper', bm, ['hp_haut'])
    netz(roh, 0.006, 10, 0.7, 0.003)
    toenen(roh, MATS_KOERPER, ton_koerper)
    E.log('  Rumpf: %d Punkte, %d Flaechen' % (len(roh.data.vertices), len(roh.data.polygons)))
    return roh


def ton_koerper(c, normale):
    s = 1 if c.x >= 0 else -1
    if abs(c.x) > 0.24 and c.z > 0.80:          # Arm: ab dem Ellbogen Gefieder, Grenze gezackt
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        a = c - ellbogen
        laengs = a.dot(d)
        quer = a - d * laengs
        oben = V(math.sin(ARM_WINKEL) * s, 0.0, math.cos(ARM_WINKEL))
        w = math.atan2(quer.dot(Y), quer.dot(oben)) / (2 * math.pi)
        if laengs > -0.034 + 0.026 * zack(w * 6) or (quer.length > 0.0535 and laengs > -0.10):
            # Gefieder des Aermels: gezackte Federreihen in zwei Toenen
            reihe = (c - ellbogen).dot(f) / 0.044 + 0.55 * zack(w * 8)
            return FEDER if int(math.floor(reihe)) % 2 == 0 else FEDER_B
        return HAUT
    if c.z > 0.76:
        return HAUT
    return ton_bein(c, s)


def ton_bein(c, s):
    """Vogelhaut: Grundton, vorn breite Schilde in zwei Toenen, dunkles Band am Sprunggelenk."""
    hu, kn, kc, ba = bein_punkte(s)
    best, lauf0 = None, 0.0
    for a, b in ((hu, kn), (kn, kc), (kc, ba + (ba - kc).normalized() * 0.05)):
        ab = b - a
        t = max(0.0, min(1.0, (c - a).dot(ab) / ab.length_squared))
        r = c - (a + ab * t)
        if best is None or r.length < best[0]:
            best = (r.length, r, ab.normalized(), lauf0 + t * ab.length)
        lauf0 += ab.length
    _, r, achse, lauf = best
    if achse is not None and c.z > SCHUPPEN_AB - 0.030:
        w = math.atan2(r.x, r.y) / (2 * math.pi)
        if c.z > SCHUPPEN_AB + 0.022 * zack(w * 7):
            return HAUT
    if (c - kc).length < 0.054 and abs((c - kc).dot(achse)) < 0.026:
        return SCH_D
    vorn = (-Y - achse * (-Y).dot(achse)).normalized()
    if r.length > 1e-6 and r.normalized().dot(vorn) > 0.42:
        return SCH_B if int(lauf / 0.042) % 2 == 0 else SCH_C
    return SCH_A


# =============================================================================
# Kopf
# =============================================================================

def kopf_bauen():
    KM = E.KOPF_MASS
    tab = KINN + [z for z in E.KOPF if z[0] > 1.59]
    bm = bmesh.new()
    E.loft(bm, [E.ring(E.kopf_s(V(0, cy, z)), X, Y, rx * KM, ry * KM, 28) for z, rx, ry, cy in tab])
    E.kugel(bm, E.kopf_s(V(0, -0.098, 1.603)), (0.008 * KM, 0.011 * KM, 0.013 * KM),
            Matrix.Rotation(math.radians(-20), 3, 'X'))                                                 # Nase, klein
    for s in (1, -1):
        E.kugel(bm, E.kopf_s(V(0.087 * s, 0.014, 1.620)), (0.010 * KM, 0.019 * KM, 0.028 * KM))        # Ohr
    kopf = E.objekt('Kopf', bm, ['hp_haut'])
    netz(kopf, 0.0035, 6, 0.5, 0.0012)
    kopf.data.materials.clear()
    kopf.data.materials.append(E.material('hp_haut'))
    return kopf


def gesicht_bauen(kopf):
    """Augen, Brauen, Mund: liegen auf der fertigen Kopfform (Strahlen von vorn)."""
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(kopf, dg)
    KM = E.KOPF_MASS

    def von_vorn(x, z):
        p = E.kopf_s(V(x, 0, z))
        ort, normale, _, _ = bvh.ray_cast(V(p.x, -0.6, p.z), Y)
        if ort is None:
            raise RuntimeError('Gesicht: kein Treffer bei %s' % ((x, z),))
        return ort, normale

    bm = bmesh.new()        # Materialien: 0 dunkel, 1 auge, 2 glanz
    for s in (1, -1):
        ort, n = von_vorn(0.038 * s, 1.634)
        n = (n + V(0.16 * s, -1.0, 0.10).normalized()).normalized()
        u = Z.cross(n).normalized()
        dreh = Matrix((u, n, n.cross(u))).transposed()
        bu, bv = dreh.col[0], dreh.col[2]
        # die Scheiben liegen etwas in der Kopfform, nur ihre Mitte schaut heraus (die Form ist gewoelbt)
        E.kugel(bm, ort - n * 0.0012 + bv * 0.0012, (0.0185 * KM, 0.0045, 0.0150 * KM), dreh, 16, mat=0)   # Lidrand
        E.kugel(bm, ort - n * 0.0006 - bv * 0.0010, (0.0160 * KM, 0.0048, 0.0124 * KM), dreh, 16, mat=2)   # Augapfel
        E.kugel(bm, ort - n * 0.0001 - bv * 0.0006 - bu * 0.0012 * s, (0.0098 * KM, 0.0050, 0.0112 * KM), dreh, 16, mat=1)
        E.kugel(bm, ort + n * 0.0005 - bv * 0.0006 - bu * 0.0012 * s, (0.0046 * KM, 0.0051, 0.0064 * KM), dreh, 12, mat=0)
        E.kugel(bm, ort + n * 0.0011 - bu * (0.0012 * s + 0.0042) + bv * 0.0040, (0.0030 * KM, 0.0048, 0.0030 * KM), dreh, 8, mat=2)
        # Braue: duenner Bogen ueber dem Auge
        braue = [von_vorn(x * s, z)[0] - Y * 0.0012 for x, z in ((0.018, 1.6630), (0.030, 1.6690), (0.044, 1.6700), (0.058, 1.6640))]
        E.glied(bm, braue, [(0.0022, 0.0022), (0.0030, 0.0030), (0.0028, 0.0028), (0.0016, 0.0016)], Z, seg=6, mat=0)
    # Mund: kleines Laecheln
    mund = [von_vorn(x, z)[0] - Y * 0.0008 for x, z in ((-0.017, 1.5690), (-0.009, 1.5655), (0.0, 1.5645), (0.009, 1.5655), (0.017, 1.5690))]
    E.glied(bm, mund, [(0.0018, 0.0018), (0.0026, 0.0026), (0.0028, 0.0028), (0.0026, 0.0026), (0.0018, 0.0018)], Z, seg=6, mat=0)
    return E.objekt('Gesicht', bm, ['dunkel', 'auge', 'glanz'])


def haar_bauen():
    """Haar in der Stammesfarbe: zottelige Schale bis in den Nacken, Pony, Straehnen vor den
    Ohren, und ein Federschopf, der vom Scheitel nach hinten oben steht."""
    n_phi = 48
    zs = [1.440 + 0.310 * i / 26 for i in range(27)]
    tief = 0.020

    def unterkante(psi):
        a = abs(psi)
        if a < 0.55:
            return 1.690                                         # Pony
        if a < 0.85:
            return 1.690 - 0.105 * E.stufe(0.55, 0.85, a)       # vor dem Ohr
        if a < 1.50:
            return 1.585 - 0.040 * E.stufe(0.85, 1.50, a)
        return 1.545 - 0.080 * E.stufe(1.50, 2.40, a)           # hinter dem Ohr bis in den Nacken

    def psi_von(j):
        return (2 * math.pi * j / n_phi + math.pi) % (2 * math.pi) - math.pi

    def pkt(i, j):
        psi = psi_von(j)
        z = max(zs[i], unterkante(psi) - (tief if j % 2 else 0.0))
        fuelle = 0.016 + 0.020 * (1.0 - E.stufe(1.500, 1.640, z)) * (0.3 + 0.7 * E.stufe(0.6, 1.2, abs(psi)))
        if z >= 1.746:
            t = (z - 1.746) / (zs[-1] - 1.746 + 1e-6)
            rx, ry, cy = E.tabelle(E.KOPF, 1.746)
            k = math.sqrt(max(0.0, 1.0 - t * t))
            return E.kopf_s(V((rx * k + fuelle * k) * math.sin(psi), cy - (ry * k + fuelle * k) * math.cos(psi),
                              1.746 + (0.004 + fuelle) * t))
        return E.haar_punkt(psi, z, fuelle)

    def behalten(i, j):
        # Mitte der Spalte; nicht das Mittel der beiden Winkel, das springt im Nacken (pi / -pi) nach vorn
        psi = (2 * math.pi * (j + 0.5) / n_phi + math.pi) % (2 * math.pi) - math.pi
        return zs[i + 1] > unterkante(psi) - tief + 1e-4

    bm = bmesh.new()
    E.schale(bm, n_phi, len(zs), pkt, behalten)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    haar = E.objekt('Haar', bm, [E.STAMMESFARBE], innen=V(0, 0, 1.64))
    E.dicke(haar, 0.012, nach_aussen=False)

    K = E.kopf_s
    bm = bmesh.new()
    # Pony: Zacken in die Stirn
    for psi, lang, seit in ((-0.52, 0.048, -0.10), (-0.26, 0.060, -0.05), (0.02, 0.052, 0.06), (0.30, 0.064, 0.04), (0.54, 0.046, 0.10)):
        buschel(bm, E.haar_punkt(psi, 1.728, 0.014), E.haar_punkt(psi + seit, 1.728 - lang, 0.010), 0.026, flach=0.55, ref=Y)
    for s in (1, -1):
        # Straehnen vor den Ohren, bis unters Kinn
        buschel(bm, E.haar_punkt(0.80 * s, 1.675, 0.006), K(V(0.086 * s, -0.050, 1.525)), 0.022, flach=0.6, ref=X)
        buschel(bm, E.haar_punkt(1.05 * s, 1.650, 0.008), K(V(0.098 * s, -0.012, 1.500)), 0.022, flach=0.6, ref=X)
        # Nacken: Zotteln nach hinten unten
        buschel(bm, E.haar_punkt(2.25 * s, 1.580, 0.008), K(V(0.075 * s, 0.120, 1.425)), 0.024, flach=0.7, ref=Y)
        buschel(bm, E.haar_punkt(1.70 * s, 1.600, 0.008), K(V(0.104 * s, 0.070, 1.448)), 0.022, flach=0.7, ref=X)
        # Federschopf, seitliche Federn
        buschel(bm, K(V(0.032 * s, -0.010, 1.742)), K(V(0.060 * s, 0.150, 1.782)), 0.030, flach=0.40, ref=Z)
        buschel(bm, K(V(0.050 * s, 0.050, 1.715)), K(V(0.078 * s, 0.165, 1.715)), 0.026, flach=0.40, ref=Z)
    buschel(bm, E.haar_punkt(math.pi, 1.580, 0.008), K(V(0.0, 0.130, 1.410)), 0.026, flach=0.7, ref=Y)
    # Federschopf, Mitte: zwei Federn uebereinander
    buschel(bm, K(V(0, -0.030, 1.748)), K(V(0, 0.140, 1.806)), 0.032, flach=0.40, ref=Z)
    buschel(bm, K(V(0, 0.040, 1.736)), K(V(0, 0.182, 1.756)), 0.030, flach=0.40, ref=Z)
    zotteln = E.objekt('Haarzotteln', bm, [E.STAMMESFARBE])
    return [haar, zotteln]


# =============================================================================
# Schwingen
# =============================================================================

FEDER_FORM = [(0.00, 0.30), (0.10, 0.62), (0.28, 0.94), (0.50, 1.00), (0.70, 0.93), (0.86, 0.72), (0.95, 0.44), (1.00, 0.07)]


def feder(bm, wurzel, u, n, lang, breit, mat, mat_spitze=None, ab=0.70, bogen=0.0, dick=0.004, kipp=0.0, seg=8):
    """Eine Feder als flaches Blatt: von wurzel in Richtung u, n = Normale der Fluegelflaeche.
    Ab dem Anteil ab traegt sie mat_spitze. bogen biegt sie in der Flaeche, kipp (Grad) stellt
    die Fahne schraeg wie eine Jalousie."""
    v = n.cross(u).normalized()
    w = math.radians(kipp)
    quer, hoch = v * math.cos(w) + n * math.sin(w), n * math.cos(w) - v * math.sin(w)
    form = list(FEDER_FORM)
    if ab not in [t for t, k in form]:
        form = sorted(form + [(ab, E.tabelle(FEDER_FORM, ab)[0])])
    ringe = [E.ring(wurzel + u * (lang * t) + v * (bogen * lang * t * t), quer, hoch, breit * k, dick * (1.0 - 0.6 * t), seg)
             for t, k in form]
    if mat_spitze is None:
        E.loft(bm, ringe, mat=mat)
        return
    i = [t for t, k in form].index(ab)
    E.loft(bm, ringe[:i + 1], deckel=(True, False), mat=mat)
    E.loft(bm, ringe[i:], deckel=(False, True), mat=mat_spitze)


def fluegel_bauen(s, skelett):
    """Schwingen und Deckfedern einer Seite; jede Gruppe haengt starr an ihrem Knochen."""
    e = '.L' if s > 0 else '.R'
    f, h, n = fluegel_achsen(s)
    teile = []
    nr = 0
    for knochen, (eltern, federn) in SCHWINGEN.items():
        bm = bmesh.new()
        hand = eltern == 'hand'
        for lage, grad, lang, breit in federn:
            u = feder_richtung(s, grad)
            wurzel = feder_wurzel(s, eltern, lage) + h * 0.010 + n * (0.0028 * (nr - 6))
            ton = nr % 2
            feder(bm, wurzel, u, n, lang, breit, ton, 2, ab=0.72 if hand else 0.80,
                  bogen=(0.05 if hand else 0.02), kipp=9.0 * s)
            # Deckfedern: zwei Reihen auf der Oberseite, eine auf der Unterseite
            feder(bm, wurzel + n * 0.014, u, n, lang * (0.30 if hand else 0.40), breit * 0.92, 3 + ton, kipp=9.0 * s)
            feder(bm, wurzel + n * 0.026 - u * 0.010, u, n, lang * (0.17 if hand else 0.22), breit * 0.80, 3 + (1 - ton), kipp=9.0 * s)
            feder(bm, wurzel - n * 0.012, u, n, lang * (0.24 if hand else 0.32), breit * 0.90, 3 + ton, kipp=9.0 * s)
            nr += 1
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        ob = E.objekt('Schwingen_' + knochen + e, bm, MATS_FLUEGEL)
        _alle(ob, knochen + e)
        teile.append(ob)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in teile:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = teile[0]
    bpy.ops.object.join()
    fluegel = teile[0]
    fluegel.name = 'Fluegel' + e
    E._binden(fluegel, skelett)
    # Krallen der Fluegelhand: eine am Handgelenk (Daumen), eine an der Spitze
    schulter, ellbogen, hand_p, d, ff = arm_punkte(s)
    kr = bmesh.new()
    for fuss, vor, lang in ((hand_p - h * 0.026 + ff * 0.012, (ff * 0.75 - h * 0.66).normalized(), 0.040),
                            (hand_p + ff * (HAND - 0.012), (ff * 0.96 - h * 0.28).normalized(), 0.034)):
        krumm = (ff * 0.5 + h * 0.6).normalized()
        E.glied(kr, [fuss - vor * 0.010, fuss + vor * lang * 0.45, fuss + vor * lang * 0.85 + krumm * lang * 0.12,
                     fuss + vor * lang + krumm * lang * 0.36],
                [(0.0085, 0.0085), (0.0070, 0.0070), (0.0042, 0.0042), (0.0008, 0.0008)], n, seg=8)
    krallen = E.objekt('Krallen_Hand' + e, kr, ['kralle'])
    E.starr(krallen, skelett, 'hand' + e)
    return [fluegel, krallen]


# =============================================================================
# Krallenfuss
# =============================================================================

ZEHEN = [(-24.0, 0.124), (0.0, 0.148), (24.0, 0.124)]      # (Faecher in Grad, Laenge) der drei vorderen Zehen


def fuss_bauen(s):
    """Vogelfuss: Ballen, drei kraeftige Zehen nach vorn, eine nach hinten, grosse Krallen. Liegt
    am Boden und haengt am Zehenknochen."""
    L, dr = fuss_lage(s)
    bm, kr = bmesh.new(), bmesh.new()

    def zehe(wurzel, richtung, lang, r, kralle):
        """wurzel, richtung im Fuss (richtung waagerecht)."""
        q = V(-richtung.y, richtung.x, 0)                     # quer
        p0, p1, p2 = wurzel, wurzel + richtung * (lang * 0.50) + Z * 0.012, wurzel + richtung * lang - Z * (wurzel.z - r * 0.92)
        E.glied(bm, [L(*(p0 - richtung * 0.02)), L(*p0), L(*p1), L(*p2), L(*(p2 + richtung * 0.012))],
                [(r * 1.05, r * 1.05), (r * 1.08, r * 1.05), (r, r), (r * 0.92, r * 0.90), (r * 0.60, r * 0.60)], dr @ q, seg=12)
        E.kugel(bm, L(*p1), (r * 1.16, r * 1.16, r * 1.10), dr)                 # Knoechel der Zehe
        E.kugel(bm, L(*(p2 - Z * 0.002)), (r * 1.10, r * 1.20, r * 0.92), dr)   # Zehenballen
        k0 = p2 + richtung * 0.004 + Z * 0.006
        E.glied(kr, [L(*(k0 - richtung * 0.012)), L(*(k0 + richtung * kralle * 0.40 + Z * 0.004)),
                     L(*(k0 + richtung * kralle * 0.80 - Z * 0.006)), L(*(k0 + richtung * kralle - Z * (k0.z - 0.002)))],
                [(r * 0.62, r * 0.66), (r * 0.52, r * 0.56), (r * 0.32, r * 0.36), (0.0008, 0.0008)], dr @ q, seg=8)

    ball = V(*BALLEN)
    E.kugel(bm, L(ball.x, ball.y - 0.004, 0.048), (0.052, 0.054, 0.048), dr)
    for grad, lang in ZEHEN:
        w = math.radians(grad)
        richtung = V(math.sin(w), -math.cos(w), 0)
        zehe(V(ball.x + math.sin(w) * 0.022, ball.y - 0.022, 0.038), richtung, lang, 0.0235, 0.066)
    zehe(V(ball.x - 0.006 * s, ball.y + 0.028, 0.036), V(-0.20 * s, 1.0, 0).normalized(), 0.074, 0.0210, 0.054)
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Fuss' + e, bm, ['hp_schuppe'])
    netz(ob, 0.003, 4, 0.5, 0.0010)
    for v in ob.data.vertices:
        if v.co.z < GRUND:
            v.co.z = GRUND
    mitte = L(ball.x, ball.y, 0.0)

    def ton(c, normale):
        if normale.z < 0.30:
            return SCH_A
        r = V(c.x - mitte.x, c.y - mitte.y, 0).length
        if r < 0.034:
            return SCH_A
        return SCH_B if int(r / 0.024) % 2 == 0 else SCH_C
    toenen(ob, MATS_KOERPER, ton)
    return ob, E.objekt('Krallen_Fuss' + e, kr, ['kralle'])


# =============================================================================
# Kleidung: aus der Haut geschnitten
# =============================================================================

def aus_haut(koerper, name, mat, drin, ebenen, plus, staerke):
    """Kleidungsstueck aus den Flaechen des Koerpers: behaelt die Flaechen mit drin(Mittelpunkt),
    schneidet an den Ebenen (Punkt, Normale: was auf der Seite der Normale liegt, faellt weg)
    und versetzt um plus nach aussen."""
    bm = bmesh.new()
    bm.from_mesh(koerper.data)
    for lage in list(bm.verts.layers.deform.values()):
        bm.verts.layers.deform.remove(lage)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not drin(f.calc_center_median())], context='FACES')
    for co, no in ebenen:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no.normalized(),
                               clear_outer=True, clear_inner=False)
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
    E.dicke(ob, staerke, gleich=False)
    return ob


def kleidung_bauen(koerper, haut, skelett):
    # Crop-Top: Band um die Brust, vorn hoeher, an den Seiten unter der Achsel; Neckholder
    top = aus_haut(koerper, 'Top', 'hp_top',
                   lambda c: 1.18 < c.z < 1.41 and abs(c.x) < 0.19,
                   [(V(0, 0, 1.214), V(0, 0, -1)), (V(0, 0, 1.338), V(0, 0.30, 1)),
                    (V(0.160, 0, 1.300), V(0.80, 0, 0.60)), (V(-0.160, 0, 1.300), V(-0.80, 0, 0.60))],
                   0.0035, 0.005)
    haut.gewichte(top, skelett, erlaubt=['spine', 'chest'])
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, 0.008, z), X, Y, r, r * 1.04, 24) for z, r in
                ((1.444, 0.0520), (1.448, 0.0575), (1.462, 0.0565), (1.466, 0.0510))])
    for s in (1, -1):
        pk = []
        for x, z in ((0.072, 1.362), (0.062, 1.392), (0.050, 1.422)):
            ort, normale = haut.treffer(V(x * s, -0.6, z), Y)
            pk.append(ort + normale * 0.004)
        pk.append(V(0.036 * s, -0.040, 1.452))
        E.glied(bm, pk, [(0.0095, 0.0032)] * len(pk), V(0, -1, 0.35).normalized(), seg=8)
    band = E.objekt('Top_Band', bm, ['hp_top'])
    haut.gewichte(band, skelett, erlaubt=['chest', 'neck'])
    # Shorts: kurz, das Bein hoch ausgeschnitten; dunkler Bund
    shorts = aus_haut(koerper, 'Shorts', 'hp_shorts',
                      lambda c: 0.775 < c.z < 1.02 and abs(c.x) < 0.26,
                      [(V(0, 0, 0.996), V(0, -0.10, 1)), (V(0, 0, 0.800), V(0.42, 0, -0.91)), (V(0, 0, 0.800), V(-0.42, 0, -0.91))],
                      0.0035, 0.005)
    bund = aus_haut(koerper, 'Shorts_Bund', 'hp_bund',
                    lambda c: 0.94 < c.z < 1.03 and abs(c.x) < 0.26,
                    [(V(0, 0, 1.000), V(0, -0.10, 1)), (V(0, 0, 0.972), V(0, 0.10, -1))],
                    0.0060, 0.005)
    for ob in (shorts, bund):
        haut.gewichte(ob, skelett, erlaubt=['hips', 'spine', 'thigh.L', 'thigh.R'])
    return [top, band, shorts, bund]


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

def skelett_bauen():
    """Dieselben Knochennamen wie die Fusseinheiten (bewegung.py). foot ist der lange Fuss
    (Sprunggelenk bis Ballen), toe der Krallenfuss am Boden. Dazu je Seite sec1..3 (Armschwingen,
    am Unterarm) und prim1..3 (Handschwingen, an der Fluegelhand): um falt_achse gedreht,
    schliesst und oeffnet sich der Faecher. Die Schurzknochen verformen nichts."""
    k = [
        ('hips', None, V(0, 0.012, 0.940), V(0, 0.004, 1.060)),
        ('spine', 'hips', V(0, 0.004, 1.060), V(0, -0.006, 1.215)),
        ('chest', 'spine', V(0, -0.006, 1.215), V(0, 0.006, 1.420)),
        ('neck', 'chest', V(0, 0.008, 1.432), V(0, 0.004, 1.530)),
        ('head', 'neck', V(0, 0.004, 1.530), E.kopf_s(V(0, 0.004, 1.750))),
        ('flap_front', 'hips', V(0, -0.100, 0.950), V(0, -0.100, 0.720)),
        ('flap_back', 'hips', V(0, 0.140, 0.950), V(0, 0.140, 0.720)),
    ]
    starr = ['flap_front', 'flap_back']
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        hu, kn, kc, ba = bein_punkte(s)
        L = fuss_lage(s)[0]
        k += [
            ('shoulder' + e, 'chest', V(0.030 * s, 0.004, 1.392), schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * HAND),
            ('thigh' + e, 'hips', hu, kn),
            ('shin' + e, 'thigh' + e, kn, kc),
            ('foot' + e, 'shin' + e, kc, ba),
            ('toe' + e, 'foot' + e, ba, L(0, BALLEN[1] - 0.170, 0.026)),
        ]
        for knochen, (eltern, federn) in SCHWINGEN.items():
            kopf = sum((feder_wurzel(s, eltern, fd[0]) for fd in federn), V(0, 0, 0)) / len(federn)
            k.append((knochen + e, eltern + e, kopf, kopf + feder_richtung(s, offen(knochen)) * 0.25))
            starr.append(knochen + e)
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
    for n in starr:                       # nehmen an den Gewichten der Haut nicht teil
        arm.bones[n].use_deform = False
    return ob, starr


def figur_bauen():
    global FIGUR
    rumpf = rumpf_bauen()
    skelett, starr = skelett_bauen()
    bpy.ops.object.select_all(action='DESELECT')
    rumpf.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for n in starr:
        if not n.startswith('flap'):
            skelett.data.bones[n].use_deform = True
    leer = sum(1 for v in rumpf.data.vertices if not v.groups)
    E.log('  Gewichte: %d Gruppen, %d Punkte ohne Gewicht' % (len(rumpf.vertex_groups), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    bpy.context.view_layer.update()
    haut = E.Haut(rumpf)
    teile = [(ob, None) for ob in kleidung_bauen(rumpf, haut, skelett)]
    # starre Teile in der Farbe der Haut: Kopf und Fuesse -> in den Koerper fuegen
    kopf = kopf_bauen()
    bpy.context.view_layer.update()
    teile += [(gesicht_bauen(kopf), 'head')] + [(ob, 'head') for ob in haar_bauen()]
    fest = [(kopf, 'head')]
    for s, e in ((1, '.L'), (-1, '.R')):
        fuss, krallen = fuss_bauen(s)
        fest.append((fuss, 'toe' + e))
        teile.append((krallen, 'toe' + e))
        teile += [(ob, None) for ob in fluegel_bauen(s, skelett)]
    bpy.ops.object.select_all(action='DESELECT')
    for ob, knochen in fest:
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
        if knochen:
            E.starr(ob, skelett, knochen)
    alle = [koerper] + [ob for ob, _ in teile]
    E.log('  Teile:', ', '.join(o.name for o in alle))
    skelett.hide_render = True
    # alles anheben, bis die Sohle bei null liegt (siehe GRUND)
    hoch = Matrix.Translation((0.0, 0.0, -GRUND))
    for ob in alle:
        ob.data.transform(hoch)
    skelett.data.transform(hoch)
    bpy.context.view_layer.update()
    E.log('  angehoben um %.4f m, hips jetzt bei z = %.3f' % (-GRUND, skelett.data.bones['hips'].head_local.z))
    oben = V(0, 0, -GRUND)
    FIGUR = E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE + oben, KNIE + oben, HOCKE + oben, {o.name: o for o in alle})
    return FIGUR


# =============================================================================
# Zusatzbilder zum Entwurf
# =============================================================================

def kopf_bilder(name, kam, ton='blau'):
    """Der Kopf gross (vorn, schraeg vorn, Seite, schraeg hinten) und die Fluegel offen."""
    np = E.np
    teile = []
    for drehung in (0, 35, 90, 145):
        E.kamera_stellen(kam, drehung, 6, V(0, 0.0, 1.665 - GRUND), 0.62, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_kopf.png'), np.concatenate(teile, axis=1))
    teile = []
    for drehung in (25, 100, 180):
        E.kamera_stellen(kam, drehung, 14, V(0, -0.04, 0.34), 1.05, (1400, 1400))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(700, 2, 700, 2, 3).mean(axis=(1, 3)))
    E.speichern(E.os.path.join(E.BILDER, name + '_fuss.png'), np.concatenate(teile, axis=1))
    # Fluegel offen: Arme zur Seite, Unterarme hoch, die Schwingen haengen nach unten
    B = E.bewegung
    FIGUR.setzen(B.P(B.harpie_clips.fluegel_offen()))
    teile = []
    for drehung in (0, 180, 35):
        E.kamera_stellen(kam, drehung, 8, V(0, 0, 1.08), 3.0, (2000, 2000))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(1000, 2, 1000, 2, 3).mean(axis=(1, 3))[:, 110:890])
    E.speichern(E.os.path.join(E.BILDER, name + '_fluegel.png'), np.concatenate(teile, axis=1))
    FIGUR.setzen(B.P(B.stand(name)))
