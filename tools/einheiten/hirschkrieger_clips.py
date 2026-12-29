# -*- coding: utf-8 -*-
"""Bewegungen des Hirschkriegers (seit 2026-12-29): halb Hirsch, halb Affe.

Von unten Hirsch: er federt auf den Hufen, scharrt, laeuft in Spruengen mit Flugphase und stoesst mit dem Huf. Von oben Affe:
lange schwere Arme, die im Lauf weit pendeln, ein Hammerschlag mit der Faust, im Sitzen stuetzt er sich auf die Knoechel.

Die Beine stehen in der Bindehaltung schon gebeugt (Oberschenkel rund 40 Grad vorn), bein() rechnet also ab dort. Stehende Hufe
stellt huf(): Bezugspunkt ist die Hufspitze, die beim Abrollen am Boden bleibt."""
import math

from mathutils import Vector

import bewegung as B
from bewegung import P, X, Y, Z, arm, bein, clip, liegen, pose

SPRUNG = (0.115, 0.337)         # Sprunggelenk ueber dem Fesselkopf (nach hinten, hoch), hirschkrieger.G
FESSEL = (0.145, 0.118)         # Fesselkopf ueber der Hufspitze


# =============================================================================
# Bausteine
# =============================================================================

def leib(vor=0.0, dreh=0.0, seit=0.0, b_vor=0.0, b_dreh=0.0, b_seit=0.0, k_nick=0.0, k_dreh=0.0, k_seit=0.0):
    """Oberkoerper (vor/dreh/seit), Becken (b_*) und Kopf (k_*) je in der Welt: der Kopf bleibt waagerecht, wenn der Rumpf sich
    beugt. k_nick + = Kopf senken."""
    return {'hips': [(Z, b_dreh), (X, b_vor), (Y, b_seit)],
            'spine': [(Z, (dreh - b_dreh) * 0.5), (X, (vor - b_vor) * 0.45), (Y, (seit - b_seit) * 0.5)],
            'chest': [(Z, (dreh - b_dreh) * 0.5), (X, (vor - b_vor) * 0.55), (Y, (seit - b_seit) * 0.5)],
            'neck': [(Z, (k_dreh - dreh) * 0.4), (X, (k_nick - vor) * 0.5), (Y, (k_seit - seit) * 0.4)],
            'head': [(Z, (k_dreh - dreh) * 0.6), (X, (k_nick - vor) * 0.5), (Y, (k_seit - seit) * 0.6)]}


def _dreh(p, grad):
    a = math.radians(grad)
    return p[0] * math.cos(a) - p[1] * math.sin(a), p[0] * math.sin(a) + p[1] * math.cos(a)


def huf(s, vor=0.0, seit=0.0, hoch=0.0, roll=0.0, kipp=0.0, aus=0.0):
    """Huf mit festem Ziel. vor/seit/hoch = Versatz der Hufspitze, roll = der Huf rollt ueber die Spitze ab (Grad),
    kipp = der Lauf neigt sich oben nach vorn (+, Abstossen) oder nach hinten (-, Aufsetzen), aus = Huf nach aussen."""
    e = '.L' if s > 0 else '.R'
    a, b = _dreh(FESSEL, roll), _dreh(SPRUNG, kipp)
    y, z = a[0] + b[0] - FESSEL[0] - SPRUNG[0], a[1] + b[1] - FESSEL[1] - SPRUNG[1]
    return {'ziel' + e: (s * seit, -vor + y, hoch + z), '@foot' + e: [(X, kipp), (Z, s * aus)], '@toe' + e: [(X, roll), (Z, s * aus)]}


def sprung(s, vor, hoch, kipp, roll, seit=0.0):
    """Bein in der Luft: vor/hoch = Versatz des Sprunggelenks, kipp = Lauf, roll = Huf (beide in der Welt)."""
    e = '.L' if s > 0 else '.R'
    return {'ziel' + e: (s * seit, -vor, hoch), '@foot' + e: [(X, kipp)], '@toe' + e: [(X, roll)]}


def faust(s, zu=0.0):
    """zu: 0 = hakenfoermig wie gebaut, 1 = geballt, unter 0 = gestreckt."""
    import hirschkrieger as H
    e = '.L' if s > 0 else '.R'
    f, innen, vorn = (H.sp(v, s) for v in H.hand_achsen(s))
    return {'fing1' + e: [(f.cross(innen), 52.0 * zu)], 'fing2' + e: [(f.cross(innen), 58.0 * zu)], 'daumen' + e: [(vorn.cross(innen), 34.0 * zu)]}


def ohren(links=0.0, rechts=0.0):
    """Grad; + = nach hinten angelegt, - = nach vorn gestellt."""
    return {'ohr.L': [(Z, links)], 'ohr.R': [(Z, -rechts)]}


def schwanz(hoch=0.0, seit=0.0, wedel=0.0, ph=0.0, streck=0.0):
    """Schwanz als Welle: jedes Glied schwingt spaeter als das davor (ph in Umdrehungen). hoch + = hebt sich."""
    w = [wedel * k * math.sin(2 * math.pi * (ph - v)) for k, v in ((0.7, 0.0), (0.9, 0.13), (1.1, 0.26), (1.3, 0.39))]
    return {'tail1': [(X, hoch), (Z, seit + w[0])], 'tail2': [(X, streck), (Z, seit * 0.3 + w[1])], 'tail3': [(X, streck), (Z, w[2])], 'tail4': [(X, streck), (Z, w[3])]}


def fest(spec):
    """Haltung mit Fusszielen: die Hufe geben die Hoehe vor, beim Einpassen wandern sie mit."""
    p = P(spec)
    p.boden = False
    p.mitziehen = True
    return p


def zurueck(p, m):
    """Figur samt Hufen um m Meter nach hinten: gleichmaessig versetzt, damit das Einpassen nicht von Bild zu Bild ruckt."""
    v = Vector((0.0, m, 0.0))
    p.ort = p.ort + v
    p.ziel = {s: z + v for s, z in p.ziel.items()}
    return p


def ablauf(fig, keys, t):
    p = fig.folge([(k[0], fest(k[1])) + tuple(k[2:]) for k in keys], t)
    p.boden = False
    p.mitziehen = True
    return p


# =============================================================================
# Stehen
# =============================================================================

ARM_L = dict(ab=27.4, vor=-17.9, dreh=20.9, beuge=45.1, udreh=-43.5, hand_dreh=-10.0, hand_kipp=-2.1, hand_knick=-11.1)
ARM_R = dict(ab=30.6, vor=-15.7, dreh=10.8, beuge=76.5, udreh=-12.0, hand_dreh=-25.3, hand_kipp=13.3, hand_knick=12.6)
HUF_L, HUF_R = dict(aus=-3.0), dict(vor=-0.135, seit=0.040, kipp=3.7, aus=8.0)


def stand():
    """Die abgenommene Haltung: linker Huf vorn, rechter hinten, die rechte Faust angehoben."""
    return pose(huf(1, **HUF_L), huf(-1, **HUF_R), leib(), arm(1, **ARM_L), arm(-1, **ARM_R), faust(1, 0.08), faust(-1, 0.30), ohren(), schwanz())


def c_stand(fig, e, i, n):
    return fest(stand())


def c_idle(fig, e, i, n):
    """Wittert: hebt den Kopf und lauscht zur Seite, ein Ohr zuckt, dann scharrt er mit dem Vorderhuf."""
    ph = i / n
    atmen = 0.5 - 0.5 * math.cos(2 * math.pi * ph)
    blick = (0, 12, 24, 24, 10, -6, -8, -3)[i % 8]
    scharr = (dict(), dict(), dict(vor=0.05, hoch=0.09, roll=18, kipp=10), dict(vor=0.13, hoch=0.05, roll=4, kipp=-8), dict(vor=0.03, roll=14, kipp=6),
              dict(vor=-0.09, roll=34, kipp=22), dict(vor=-0.02, hoch=0.06, roll=26, kipp=14), dict())[i % 8]
    senken = (0, -4, -8, -6, 2, 8, 6, 2)[i % 8]
    zuck = (0, 0, -16, 14, -10, 0, 0, 0)[i % 8]
    last = 0.022 * atmen
    s = pose(stand(), huf(1, **dict(HUF_L, **scharr)), leib(vor=2.5 * atmen, dreh=0.25 * blick, seit=-1.5 * atmen, k_nick=senken, k_dreh=blick, k_seit=0.2 * blick),
             arm(1, **dict(ARM_L, ab=27.4 + 3 * atmen, beuge=45 + 6 * atmen)), arm(-1, **dict(ARM_R, beuge=76.5 - 7 * atmen, ab=30.6 + 2 * atmen)),
             faust(-1, 0.30 + 0.35 * atmen), ohren(-0.5 * blick + zuck, 0.8 * blick), schwanz(hoch=4 * atmen, wedel=13, ph=ph), ort=(-last, 0.0, -0.012 * atmen))
    return fest(s)


# =============================================================================
# Lauf
# =============================================================================

BODEN = 0.40                    # Anteil, den ein Huf am Boden ist (unter 0,5: Flugphase)
AUFSATZ, ABSTOSS = 0.34, -0.50  # Hufspitze gegen die Bindehaltung


def lauf(ph):
    """Ein Doppelschritt; ph 0 = der linke Huf setzt vorn auf."""
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        if p < BODEN:
            u = p / BODEN
            ab_ = max(0.0, (u - 0.45) / 0.55) ** 1.3
            teile.append(huf(s, vor=AUFSATZ + (ABSTOSS - AUFSATZ) * u, seit=-0.030, roll=44 * ab_, kipp=-12 * (1 - u) + 44 * ab_))
        else:
            u = (p - BODEN) / (1 - BODEN)
            w = u * u * (3 - 2 * u)
            vor = ABSTOSS + (AUFSATZ + 0.06 - ABSTOSS) * w
            hoch = 0.38 * math.sin(math.pi * u ** 0.85)
            falten = math.sin(math.pi * min(1.0, u * 1.02)) ** 0.8
            kipp = 44 * (1 - u) ** 1.5 + 46 * falten * (1 - 0.6 * u) - 12 * u ** 2
            teile.append(huf(s, vor=vor, seit=-0.030 + 0.03 * falten, hoch=hoch, roll=kipp + 26 * falten * (1 - u), kipp=kipp))
    v = math.cos(2 * math.pi * (ph - 0.02))             # +1: linkes Bein vorn, der linke Arm hinten
    m = math.sin(2 * math.pi * (ph + 0.05))             # +1: Stand links
    teile.append(leib(vor=17, dreh=11 * v, seit=1.5 * m, b_vor=7, b_dreh=-10 * v, b_seit=-3 * m, k_nick=1 + 3 * math.cos(4 * math.pi * (ph - 0.2))))
    teile.append(arm(1, ab=27, vor=2 - 46 * v, dreh=12, beuge=44 - 22 * v, hand_knick=8))
    teile.append(arm(-1, ab=27, vor=2 + 46 * v, dreh=12, beuge=44 + 22 * v, hand_knick=8))
    teile += [faust(1, 0.45), faust(-1, 0.45), ohren(24, 24), schwanz(hoch=14, wedel=12, ph=ph + 0.1, streck=-5)]
    # tiefster Punkt in der Mitte des Standes, hoechster in der Flugphase
    return pose(*teile, ort=(0.0, 0.0, -0.012 - 0.048 * math.cos(4 * math.pi * (ph - BODEN / 2))))


def c_walk(fig, e, i, n):
    return zurueck(fest(lauf(i / n)), 0.13)


# =============================================================================
# Kampf: nur Schlag und Tritt
# =============================================================================

def c_punch(fig, e, i, n):
    """Hammerschlag: die rechte Faust geht hinter das Geweih hoch, mit einem Schritt faellt der ganze Leib in den Schlag."""
    aus = pose(huf(1, vor=0.05, hoch=0.07, roll=10), huf(-1, vor=-0.16, seit=0.05, kipp=-4, aus=8), leib(vor=-13, dreh=-26, seit=-6, b_dreh=-10, k_nick=-2, k_dreh=-6),
               arm(-1, ab=36, vor=150, dreh=-10, beuge=70, hand_knick=10), arm(1, ab=30, vor=34, dreh=26, beuge=62), faust(-1, 1.0), faust(1, 0.2), ohren(30, 30),
               schwanz(hoch=10, seit=30), ort=(-0.02, 0.05, 0.0))
    treffer = pose(huf(1, vor=0.18, aus=-3), huf(-1, vor=-0.24, seit=0.05, roll=26, kipp=24, aus=8), leib(vor=27, dreh=22, seit=5, b_vor=12, b_dreh=12, k_nick=14, k_dreh=6),
                   arm(-1, ab=18, vor=80, dreh=14, beuge=44, hand_knick=8), arm(1, ab=34, vor=-34, dreh=10, beuge=54), faust(-1, 1.0), faust(1, 0.5), ohren(34, 34),
                   schwanz(hoch=-4, seit=62, streck=-8), ort=(0.0, 0.03, -0.085))
    durch = pose(treffer, leib(vor=33, dreh=27, seit=6, b_vor=14, b_dreh=14, k_nick=18, k_dreh=8), arm(-1, ab=10, vor=52, dreh=20, beuge=26, hand_knick=8),
                 ort=(0.0, 0.03, -0.105))
    return ablauf(fig, [(0.0, stand()), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, stand())], i / 10.0)


def c_kick(fig, e, i, n):
    """Tritt wie ein ausschlagender Hirsch: Knie an die Brust, dann stoesst der Huf gerade nach vorn, der Leib lehnt sich zurueck."""
    arme1 = pose(arm(1, ab=44, vor=16, dreh=14, beuge=66), arm(-1, ab=40, vor=-18, dreh=8, beuge=62))
    arme2 = pose(arm(1, ab=48, vor=26, dreh=10, beuge=52), arm(-1, ab=43, vor=-34, dreh=8, beuge=46))
    steht = huf(1, vor=-0.06, seit=-0.05, aus=6)
    hebt = pose(steht, sprung(-1, vor=0.36, hoch=0.36, kipp=26, roll=40, seit=-0.05), arme1, leib(vor=-4, b_vor=-10, dreh=-6, k_nick=4), faust(1, 0.5), faust(-1, 0.5),
                ohren(30, 30), schwanz(hoch=-4, seit=36), ort=(0.05, 0.02, -0.02))
    tritt = pose(steht, sprung(-1, vor=0.61, hoch=0.55, kipp=-72, roll=-60, seit=-0.06), arme2, leib(vor=-24, b_vor=-22, dreh=8, k_nick=2), faust(1, 0.8), faust(-1, 0.8),
                 ohren(34, 34), schwanz(hoch=-12, seit=60, streck=-8), ort=(0.05, 0.02, -0.035))
    return ablauf(fig, [(0.0, stand()), (0.20, hebt, 'aus'), (0.34, tritt, 'an'), (0.42, tritt), (0.56, hebt), (0.80, stand())], i / 10.0)


# =============================================================================
# Sitzen, Rollen, Wasser, Flug, Leichen
# =============================================================================

def c_sit(fig, e, i, n):
    """Hockt wie ein Affe: Gesaess am Boden, die Knie hoch, die langen Arme auf die Knoechel gestuetzt."""
    p = P(pose(huf(1, vor=0.40, seit=0.10, kipp=-58, aus=12), huf(-1, vor=0.36, seit=0.12, kipp=-58, aus=16), leib(vor=20, b_vor=-14, k_nick=4),
               arm(1, ab=9, vor=30, dreh=8, beuge=16), arm(-1, ab=9, vor=36, dreh=8, beuge=24), faust(1, 0.7), faust(-1, 0.7), ohren(6, 14),
               schwanz(hoch=26, seit=-24), ort=(0.0, 0.10, -0.68)))
    p.mitziehen = True
    p.mitheben = True
    return p


def c_roll(fig, e, i, n):
    """Kugelt: Kinn auf der Brust, das Geweih liegt im Bogen des Rueckens, Arme um die Knie."""
    p = pose(leib(vor=62, k_nick=104), arm(1, ab=16, vor=74, dreh=16, beuge=78), arm(-1, ab=16, vor=74, dreh=16, beuge=78), faust(1, 0.6), faust(-1, 0.6), ohren(40, 40),
             bein(1, vor=76, knie=52, ab=6, fuss_rel=48), bein(-1, vor=68, knie=48, ab=6, fuss_rel=44), schwanz(hoch=-72, streck=-34))
    w = 2 * math.pi * i / n
    p['hips'] = [(X, 360.0 * i / n)]
    p['ort'] = (0.0, 0.26 * math.cos(w) + 0.20 * math.sin(w), 0.0)         # die Mitte der Kugel bleibt stehen, nicht die Huefte
    return P(p)


def c_drown(fig, e, i, n):
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return P(pose(leib(vor=-5, dreh=8 * a, seit=5 * b, k_nick=-20, k_dreh=-8 * a), arm(1, ab=40 + 10 * a, vor=70 + 14 * a, dreh=10, beuge=60 - 14 * a),
                  arm(-1, ab=40 - 10 * a, vor=70 - 14 * a, dreh=10, beuge=60 + 14 * a), faust(1, -0.25), faust(-1, -0.25), ohren(26, 26),
                  bein(1, vor=-12 + 16 * a, knie=-24 - 14 * a, fuss_rel=-24), bein(-1, vor=-12 - 16 * a, knie=-24 + 14 * a, fuss_rel=-24),
                  schwanz(hoch=-10, wedel=16, ph=i / n), boden=False))


def c_airborne(fig, e, i, n):
    """Flug: waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weitergedreht; Arme und Beine rudern."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    lage = -45.0 - 360.0 * i / n
    r = math.radians(lage)
    p = liegen(lage, leib(vor=-6, seit=5 * a, k_nick=-56, k_dreh=12 * b), arm(1, ab=70 + 14 * a, dreh=-85, vor=-3, beuge=74 - 16 * a),
                  arm(-1, ab=70 - 14 * a, dreh=-85, vor=-3, beuge=74 + 16 * a), faust(1, -0.2), faust(-1, -0.2), ohren(24, 24),
                  bein(1, vor=-6 - 8 * b, ab=14 + 6 * a, knie=-8 - 12 * b, fuss_rel=-22), bein(-1, vor=-6 + 8 * b, ab=14 - 6 * a, knie=-8 + 12 * b, fuss_rel=-22),
                  schwanz(hoch=10, seit=20, wedel=10, ph=i / n), mitte=False)
    p.ort = Vector((-math.sin(r), math.cos(r), 0.0)) * 0.24        # das Geweih ragt weit vor: gedreht wird um die Brust, nicht um die Huefte
    return p


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera; der Kopf liegt auf der Seite, das Geweih flach."""
    return liegen(-70, leib(seit=5, k_nick=-60, k_dreh=20), arm(1, ab=20, vor=-2, beuge=20), arm(-1, ab=84, dreh=-85, vor=-3, beuge=84), faust(1, 0.1), faust(-1, 0.1),
                  ohren(20, 20), bein(1, vor=-24, ab=12, knie=-24, fuss_rel=-34), bein(-1, vor=-6, ab=30, dreh=40, knie=0, fuss_rel=-34), schwanz(hoch=-30, seit=30, streck=10))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, leib(seit=-5, k_nick=-60, k_dreh=-20), arm(1, ab=100, dreh=-85, vor=-3, beuge=60), arm(-1, ab=20, vor=-2, beuge=16), faust(1, 0.1), faust(-1, 0.1),
                  ohren(20, 20), bein(1, vor=-6, ab=30, dreh=40, knie=0, fuss_rel=-34), bein(-1, vor=-34, ab=8, knie=-44, fuss_rel=-44), schwanz(hoch=-30, seit=-30, streck=10))


CLIPS = [
    clip('stand', c_stand),
    clip('idle', c_idle, 8, 6),
    clip('walk', c_walk, 8, 12),
    clip('punch', c_punch, 8, 10),
    clip('kick', c_kick, 8, 10),
    clip('sit', c_sit),
    clip('roll', c_roll, 8, 8),
    clip('drown', c_drown, 4, 6),
    clip('airborne', c_airborne, 8, 8, art='flug'),
    clip('dead_back', c_dead_back, art='liegt'),
    clip('dead_front', c_dead_front, art='liegt'),
]
