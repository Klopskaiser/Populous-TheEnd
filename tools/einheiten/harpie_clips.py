# -*- coding: utf-8 -*-
"""Haltungen und Clips der Harpie (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Beine: die Harpie steht auf dem Fussballen. In der Ruhehaltung ist das Knie rund 20 Grad gebeugt,
der lange Fuss (foot) laeuft vom angehobenen Sprunggelenk nach vorn unten zum Ballen, der
Krallenfuss (toe) liegt am Boden. Die Stellgroessen von bein() gelten wie ueberall gegen die
Ruhehaltung:
    vor       Oberschenkel nach vorn (er steht in Ruhe 6 Grad vor der Senkrechten)
    knie      + beugt weiter, - streckt (-20 = Unterschenkel in Linie mit dem Oberschenkel)
    fuss      langer Fuss in der Welt (0 = wie im Stand, + = Krallen hoch, 58 = liegt flach nach vorn)
    fuss_rel  langer Fuss gegen den Unterschenkel
    zehen     Krallenfuss in der Welt (0 = flach am Boden)
Bei festen Fusszielen (fz, fuesse) ist das Ziel das Sprunggelenk.

Fluegel: die Schwingen haengen an sec1..3 (Unterarm) und prim1..3 (Fluegelhand). Gebaut ist der
Fluegel offen, seine Hinterkante zeigt in der Ruhehaltung nach hinten. Gestellt wird er ueber
fl() bzw. beide():
    zu          1 = Faecher geschlossen (Federn am Unterarm entlang), 0 = offen wie gebaut
    udreh       dreht die Fluegelflaeche um den Unterarm, + = Hinterkante nach aussen
    dreh=-90    Handflaeche nach vorn: bei seitlich gehobenem Arm haengen die Schwingen nach
                unten, der Ellbogen beugt nach oben; in der Bauchlage liegt der Fluegel flach
    hand_kipp   - = Handgelenk zur Hinterkante beugen wie ein Vogel: die Handschwingen legen
                sich zurueck ueber die Armschwingen (-130 = ganz gefaltet, der Fluegel ist dann
                nur noch so lang wie der Unterarm)
In die Zelle passen um die Koerperachse 0,65 m und nach oben rund 1,98 m (im Stand reicht der
Schopf bis 1,94 m): ein offener Fluegel (0,85 m ab dem Ellbogen) passt nur nach unten oder
hinten, nie zur Seite gestreckt oder ueber den Kopf.
"""
import math

import bewegung as B
from bewegung import X, Y, Z, P, pose, arm, bein, rumpf, fz, fuesse, liegen, clip

import harpie

E = 'harpie'

# Der geschlossene Fluegel ist keine ebene Platte: die Armschwingen drehen sich um den Unterarm
# nach aussen, die Handschwingen nach innen hinter die Beine (Grad). So ist er aus keiner
# Blickrichtung nur ein Strich.
RUND = {'sec1': 14.0, 'sec2': 6.0, 'sec3': -4.0, 'prim1': -16.0, 'prim2': -28.0, 'prim3': -40.0}


def fluegel(s, zu=1.0, rund=1.0):
    """zu: 1 = Faecher geschlossen (die Federn liegen am Unterarm entlang), 0 = offen wie gebaut.
    rund: Woelbung des geschlossenen Fluegels um den Unterarm (RUND), waechst mit zu."""
    e = '.L' if s > 0 else '.R'
    achse = tuple(harpie.falt_achse(s))
    f = tuple(harpie.fluegel_achsen(s)[0])
    return {n + e: [(achse, -(harpie.offen(n) - harpie.ZU[n]) * zu), (f, RUND[n] * rund * zu * s)] for n in harpie.SCHWINGEN}


def fl(s, zu=1.0, rund=1.0, **a):
    """Arm und Fluegel einer Seite; ohne Angaben wie im Stand (ab=11, beuge=22, udreh=32)."""
    w = dict(ab=11, beuge=22, udreh=32)
    w.update(a)
    return pose(arm(s, **w), fluegel(s, zu, rund))


def beide(zu=1.0, rund=1.0, **a):
    return pose(fl(1, zu, rund, **a), fl(-1, zu, rund, **a))


def hals(nick=0.0, dreh=0.0):
    """Hals mitnehmen (rumpf() stellt nur den Kopf): nick + = nach unten."""
    return {'neck': [(Z, dreh), (X, nick)]}


def stand():
    """Arme haengen leicht ab, Fluegel geschlossen und etwas nach aussen gedreht, damit man sie
    auch von vorn und hinten sieht."""
    return pose(beide(), rumpf(), fuesse())


st = stand


def fluegel_offen():
    """Nur fuer das Entwurfsbild: Arme zur Seite, Unterarme hoch, Schwingen offen (passt nicht in die Zelle)."""
    return pose(beide(zu=0.0, ab=80, dreh=-90, beuge=42, udreh=0), rumpf(), fuesse(), passen=False)


def breit(s, zu=0.0, **a):
    """Fluegel zur Seite gebreitet, soweit die Zelle es zulaesst: der Oberarm haengt schraeg ab,
    der Unterarm zeigt waagerecht nach aussen, die Schwingen haengen als offener Faecher nach
    unten, die Handschwingen sind in der Handwurzel nach unten abgeknickt."""
    w = dict(ab=30, dreh=-90, beuge=60, udreh=0, hand_kipp=-90)
    w.update(a)
    return fl(s, zu, 1.0, **w)


def c_idle(fig, e, i, n):
    """Schuettelt das Gefieder: legt den Kopf schief, oeffnet die haengenden Fluegel zum Faecher,
    schuettelt sie einmal nach links und rechts und legt sie wieder an."""
    schief = pose(st(), rumpf(kopf_seit=14, kopf_dreh=10), beide(zu=0.9))
    auf = pose(st(), rumpf(vor=-5, kopf_nick=-8), beide(zu=0.1), ort=(0.0, 0.0, -0.02))
    links = pose(auf, rumpf(vor=-4, dreh=7, kopf_nick=-6, kopf_dreh=-8), fl(1, zu=0.0, udreh=36), fl(-1, zu=0.3, udreh=28))
    rechts = pose(auf, rumpf(vor=-4, dreh=-7, kopf_nick=-6, kopf_dreh=8), fl(-1, zu=0.0, udreh=36), fl(1, zu=0.3, udreh=28))
    return fig.folge([(0.0, st()), (0.24, schief), (0.52, auf, 'aus'), (0.68, links), (0.84, rechts), (1.00, auf),
                      (1.34, st())], i / 6.0)


def gehen(ph):
    """Gehen auf der Stelle: leichter Schritt auf den Ballen, die Fluegel liegen an und pendeln
    gegengleich. Der Abdruck ueber die Krallen ist flach gehalten: sonst hebt er die Figur im
    Doppelstand ueber den Zellrand."""
    c = math.cos(2 * math.pi * ph)
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        vor = 2.0 + 22.0 * math.cos(2 * math.pi * p)             # p = 0 vorn (Aufsetzen), 0,5 hinten (Abdruck)
        if p < 0.5:
            knie = 10.0 + 4.0 * math.sin(math.pi * p / 0.5)
        else:
            knie = 10.0 + 48.0 * math.sin(math.pi * (p - 0.5) / 0.5)
        if p < 0.12:
            fuss = 8.0 * (1.0 - p / 0.12)
        elif p < 0.30:
            fuss = 0.0
        elif p < 0.52:
            fuss = -22.0 * (p - 0.30) / 0.22
        elif p < 0.70:
            fuss = -22.0 + 10.0 * (p - 0.52) / 0.18
        else:
            fuss = -12.0 + 20.0 * (p - 0.70) / 0.30
        zehen = 0.0 if p < 0.50 else None                        # im Stand liegt der Krallenfuss flach
        teile.append(bein(s, vor=vor, knie=knie, fuss=fuss, zehen=zehen))
    teile.append(rumpf(vor=6, dreh=8 * c, becken_dreh=-5 * c, kopf_nick=-4))
    teile.append(fl(1, vor=-2 - 13 * c, beuge=26 + 6 * max(0.0, -c)))
    teile.append(fl(-1, vor=-2 + 13 * c, beuge=26 + 6 * max(0.0, c)))
    return pose(*teile)


def c_walk(fig, e, i, n):
    return P(gehen(i / n))


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): Fluegelschlag. Sie entfaltet die Faecher zur Seite, wirft Brust und Kopf
    zurueck und schlaegt die Fluegel dann vor dem Koerper zusammen. Der Schlag laeuft ueber die
    Drehung des Oberarms (dreh): bei -90 stehen die Faecher quer (von vorn und hinten zu sehen),
    bei -30 laengs vor den Hueften (von der Seite zu sehen)."""
    beine = fuesse(l_seit=0.03, r_seit=0.03, l_vor=0.04, r_vor=-0.04)
    hoch = pose(rumpf(vor=-6, kopf_nick=-8), hals(-4), breit(1, zu=0.1, ab=24, dreh=-78, beuge=42, hand_kipp=-100), breit(-1, zu=0.1, ab=24, dreh=-78, beuge=42, hand_kipp=-100),
                beine)
    weit = pose(rumpf(vor=-11, dreh=3, kopf_nick=-16), hals(-8), breit(1, dreh=-102, ab=31, beuge=56, udreh=30),
                breit(-1, dreh=-98, ab=29, beuge=60, udreh=28), beine)
    schlag = pose(rumpf(vor=10, kopf_nick=2), breit(1, zu=0.1, dreh=-30, beuge=50), breit(-1, zu=0.1, dreh=-30, beuge=50), beine,
                  ort=(0.0, 0.03, -0.035))
    nach = pose(schlag, rumpf(vor=12, dreh=-4, kopf_nick=4), breit(1, zu=0.2, dreh=-20, beuge=44), breit(-1, zu=0.2, dreh=-20, beuge=44))
    return fig.folge([(0, hoch), (2.6, weit, 'aus'), (4.4, schlag, 'an'), (5.4, nach, 'aus'), (8, hoch)], i * 8.0 / n)


def c_punch(fig, e, i, n):
    """Fluegelhieb mit rechts: den offenen Fluegel hinter sich ausholen und mit dem Handgelenk
    voran nach vorn durchziehen (so schlagen Schwaene), der Faecher haengt dabei unter dem Arm."""
    aus = pose(rumpf(dreh=-22, vor=-2, kopf_dreh=18), fl(-1, zu=0.2, ab=20, vor=-20, beuge=40, udreh=20),
               fl(1, vor=6, beuge=26), fuesse(l_vor=0.10, r_vor=-0.04), ort=(0.0, 0.02, -0.03))
    treffer = pose(rumpf(dreh=22, vor=10, kopf_dreh=-14), fl(-1, zu=0.3, ab=16, vor=55, beuge=45, udreh=10, hand_kipp=-105),
                   fl(1, zu=0.9, vor=-12, beuge=24), fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.04))
    durch = pose(rumpf(dreh=30, vor=16, kopf_dreh=-18), fl(-1, zu=0.5, ab=2, vor=38, dreh=30, beuge=50, udreh=10, hand_kipp=-110),
                 fl(1, zu=0.9, vor=-16, beuge=24), fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.055))
    return fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, st())], i / 10.0)


def c_kick(fig, e, i, n):
    """Krallentritt mit rechts: Knie hoch, dann schnellt der Krallenfuss vor; die Fluegel oeffnen
    sich haengend zum Faecher und halten das Gleichgewicht."""
    hebt = pose(fl(1, zu=0.4, vor=10), fl(-1, zu=0.4, vor=-10), rumpf(vor=-4, becken_vor=-4), fz(1),
                bein(-1, vor=66, knie=74, fuss_rel=6), ort=(0.04, 0.03, -0.02))
    tritt = pose(fl(1, zu=0.3, vor=14), fl(-1, zu=0.3, vor=-10), rumpf(vor=-6, becken_vor=-8), fz(1),
                 bein(-1, vor=52, knie=46, fuss_rel=24), ort=(0.04, 0.05, -0.05))
    return fig.folge([(0.0, st()), (0.20, hebt, 'aus'), (0.34, tritt, 'an'), (0.42, tritt), (0.56, hebt), (0.80, st())], i / 10.0)


def c_shove(fig, e, i, n):
    """Stoss mit beiden Fluegeln: die gefalteten Fluegel an die Brust ziehen, Schritt vor und
    die Handgelenke vorstossen, die Faecher stehen davor wie ein Schild."""
    aus = pose(rumpf(vor=-6, kopf_nick=-4), beide(zu=1.0, rund=0.5, ab=16, vor=10, dreh=20, beuge=110, hand_kipp=-125),
               fuesse(l_vor=0.06, r_vor=-0.04), ort=(0.0, 0.02, -0.03))
    stoss = pose(rumpf(vor=12, kopf_nick=-10), beide(zu=0.3, ab=12, vor=48, dreh=8, beuge=50, hand_kipp=-110),
                 fuesse(l_vor=0.15, r_vor=-0.08), ort=(0.0, 0.03, -0.04))
    nach = pose(stoss, rumpf(vor=15, kopf_nick=-12), beide(zu=0.3, ab=12, vor=46, dreh=8, beuge=44, hand_kipp=-110))
    # auf dem Weg von und zu der Ruhehaltung erst die Hand falten: der lange geschlossene Fluegel
    # schwenkt sonst waagerecht nach vorn durch und ragt aus der Zelle
    kurz = pose(st(), beide(zu=1.0, rund=0.7, vor=4, beuge=56, hand_kipp=-105), ort=(0.0, 0.0, -0.015))
    return fig.folge([(0.0, st()), (0.10, kurz), (0.22, aus, 'aus'), (0.36, stoss, 'an'), (0.48, nach, 'aus'), (0.62, kurz),
                      (0.80, st())], i / 10.0)


def gefaltet(**a):
    """Fluegel ganz gefaltet wie bei einem Vogel: Handgelenk gebeugt, die Handschwingen liegen
    zurueck ueber den Armschwingen."""
    w = dict(zu=1.0, rund=0.5, hand_kipp=-130)
    w.update(a)
    return beide(**w)


def c_sit(fig, e, i, n):
    """Sitzt am Boden: Knie hoch, die langen Fuesse flach nach vorn, die gefalteten Fluegel
    liegen auf den Oberschenkeln."""
    return P(pose(gefaltet(ab=8, vor=30, beuge=70, udreh=20), rumpf(vor=28, becken_vor=-18, kopf_nick=-12),
                  bein(1, vor=118, knie=106, ab=14, fuss=58, zehen=0), bein(-1, vor=118, knie=106, ab=14, fuss=58, zehen=0)))


def c_roll(fig, e, i, n):
    p = pose(gefaltet(ab=12, vor=62, beuge=96, udreh=20), rumpf(vor=56, kopf_nick=26), hals(10),
             bein(1, vor=106, knie=104, ab=6, fuss_rel=12), bein(-1, vor=98, knie=98, ab=6, fuss_rel=12))
    p['hips'] = [(X, 360.0 * i / n)]
    return P(p)


def c_drown(fig, e, i, n):
    """Ertrinken: rudert mit den gebreiteten Fluegeln abwechselnd vor und zurueck, Kopf im Nacken."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return P(pose(breit(1, zu=0.1, dreh=-60 + 32 * a, ab=28 + 4 * a, beuge=52 - 10 * a),
                  breit(-1, zu=0.1, dreh=-60 - 32 * a, ab=28 - 4 * a, beuge=52 + 10 * a),
                  rumpf(vor=-6, dreh=8 * a, kopf_nick=-24, kopf_dreh=-10 * a, seit=5 * b), hals(-8),
                  bein(1, vor=6 + 12 * a, knie=16 - 14 * a, fuss_rel=-20), bein(-1, vor=6 - 12 * a, knie=16 + 14 * a, fuss_rel=-20),
                  boden=False))


def c_airborne(fig, e, i, n):
    """Flug: waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weitergedreht.
    Die Fluegel liegen flach und halb offen, in der Handwurzel zurueckgebogen, und rudern; die
    Beine sind angewinkelt, sonst ist die Figur laenger als das Querbild."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return liegen(-45.0 - 360.0 * i / n,
                  fl(1, zu=0.35 + 0.12 * a, rund=0.0, ab=46 + 10 * a, dreh=-85, vor=-3, beuge=96 - 12 * a, udreh=0, hand_kipp=-112),
                  fl(-1, zu=0.35 - 0.12 * a, rund=0.0, ab=46 - 10 * a, dreh=-85, vor=-3, beuge=96 + 12 * a, udreh=0, hand_kipp=-112),
                  rumpf(vor=-8, seit=5 * a, kopf_nick=-18, kopf_dreh=12 * b), hals(-8),
                  bein(1, vor=-4 - 5 * b, ab=19 + 6 * a, knie=54 - 10 * b, fuss_rel=-10),
                  bein(-1, vor=-4 + 5 * b, ab=19 - 6 * a, knie=54 + 10 * b, fuss_rel=-10), mitte=False)


def c_fly(fig, e, i, n):
    """Fliegen (Schleife, Entwurf 2026-12-12): der ganze Koerper nach vorn geneigt, der Kopf
    schaut nach vorn. Die Beine sind halb nach hinten angezogen, die Krallen zeigen nach hinten
    unten (ganz nach hinten gestreckt ragen sie von der Seite aus der Zelle).
    Ein Fluegelschlag je Durchlauf: oben (Fluegel halb gefaltet steil ueber den Schultern),
    Abschlag durch die weiteste Breite, die die Zelle zulaesst, unten vor dem Koerper
    ausschwingen, gefaltet wieder hoch. Der Koerper hebt sich im Abschlag ein wenig."""
    koerper = pose(rumpf(becken_vor=26, vor=-4, kopf_nick=-24), hals(-10),
                   bein(1, vor=14, ab=5, knie=62, fuss_rel=-30), bein(-1, vor=22, ab=5, knie=54, fuss_rel=-26))
    z = -0.34
    oben = pose(koerper, fl(1, zu=0.85, rund=0.3, ab=170, dreh=-90, beuge=18, udreh=0, hand_kipp=-120),
                fl(-1, zu=0.85, rund=0.3, ab=170, dreh=-90, beuge=18, udreh=0, hand_kipp=-120),
                boden=False, ort=(0.0, 0.0, z - 0.04))
    breit_ = pose(koerper, breit(1, zu=0.0, ab=50, beuge=50), breit(-1, zu=0.0, ab=50, beuge=50),
                  boden=False, ort=(0.0, 0.0, z + 0.02))
    unten = pose(koerper, fl(1, zu=0.2, rund=0.0, ab=24, vor=34, dreh=-55, beuge=28, udreh=0, hand_kipp=-35),
                 fl(-1, zu=0.2, rund=0.0, ab=24, vor=34, dreh=-55, beuge=28, udreh=0, hand_kipp=-35),
                 boden=False, ort=(0.0, 0.0, z + 0.04))
    hoch = pose(koerper, fl(1, zu=0.95, rund=0.5, ab=62, dreh=-90, beuge=120, udreh=0, hand_kipp=-130),
                fl(-1, zu=0.95, rund=0.5, ab=62, dreh=-90, beuge=120, udreh=0, hand_kipp=-130),
                boden=False, ort=(0.0, 0.0, z))
    return fig.folge([(0.0, oben), (2.0, breit_, 'an'), (3.4, unten, 'aus'), (5.6, hoch), (8.0, oben)], i * 8.0 / n)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera. Der Fluegel auf der
    Kameraseite liegt gefaltet am Koerper, der andere halb offen flach am Boden."""
    return liegen(-70, fl(1, zu=1.0, rund=0.3, ab=12, vor=-2, beuge=14, udreh=80, hand_kipp=-125),
                  fl(-1, zu=0.35, rund=0.0, ab=66, dreh=-85, vor=-3, beuge=40, udreh=0, hand_kipp=-50),
                  rumpf(seit=5, kopf_dreh=58, kopf_nick=-6),
                  bein(1, vor=-4, ab=8, dreh=65, knie=28, fuss_rel=-14), bein(-1, vor=-4, ab=26, dreh=70, knie=52, fuss_rel=-14))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, fl(1, zu=0.35, rund=0.0, ab=80, dreh=-85, vor=-3, beuge=60, udreh=0, hand_kipp=-50),
                  fl(-1, zu=1.0, rund=0.3, ab=12, vor=-2, beuge=14, udreh=80, hand_kipp=-125),
                  rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6),
                  bein(1, vor=-4, ab=26, dreh=70, knie=52, fuss_rel=-14), bein(-1, vor=-4, ab=8, dreh=65, knie=28, fuss_rel=-14))


CLIPS = [
    clip('stand', B.c_stand),
    clip('idle', c_idle, 8, 6),
    clip('walk', c_walk, 8, 10),
    clip('cast', c_cast, 8, 8),
    clip('punch', c_punch, 8, 10),
    clip('kick', c_kick, 8, 10),
    clip('shove', c_shove, 8, 10),
    clip('sit', c_sit),
    clip('roll', c_roll, 8, 8),
    clip('drown', c_drown, 4, 6),
    clip('airborne', c_airborne, 8, 8, art='flug'),
    clip('fly', c_fly, 8, 10),
    clip('dead_back', c_dead_back, art='liegt'),
    clip('dead_front', c_dead_front, art='liegt'),
]
