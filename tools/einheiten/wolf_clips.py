# -*- coding: utf-8 -*-
"""Bewegungen der Werwoelfin (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Die Werwoelfin hat Zehengaenger-Beine: in der Ruhehaltung ist das Knie schon rund 50 Grad
gebeugt und das Sprunggelenk rund 55 Grad. Die Stellgroessen von bein() gelten wie ueberall
gegen die Ruhehaltung:
    vor       Oberschenkel nach vorn (er steht in Ruhe 13 Grad vor der Senkrechten)
    knie      + beugt weiter, - streckt (-50 = Unterschenkel in Linie mit dem Oberschenkel)
    fuss      Mittelfuss in der Welt (0 = wie im Stand, + = Pfote hoch, 72 = liegt flach nach vorn)
    fuss_rel  Mittelfuss gegen den Unterschenkel (-55 = gestreckt in Linie)
    zehen     Pfote in der Welt (0 = flach am Boden)
Bei festen Fusszielen (fz, fuesse) ist das Ziel das Sprunggelenk; Mittelfuss und Pfote bleiben
stehen wie in der Ruhe.

Die Rute hat vier Knochen (tail1 .. tail4), gestellt ueber rute().
"""
import math

import bewegung as B
from bewegung import X, Y, Z, P, pose, arm, bein, rumpf, fz, fuesse, liegen, clip

E = 'werwoelfin'


def rute(hoch=0.0, seit=-24.0, wedel=0.0, streck=0.0):
    """hoch: Rute anheben (34 = waagerecht nach hinten, negativ = haengt). seit: zur Seite
    (negativ = zu ihrer Linken; die Ruhepose hat -24). wedel: zusaetzlicher Ausschlag, laeuft
    zur Spitze hin nach. streck: biegt die Rute gerade (+) oder rollt sie ein (-)."""
    return {'tail1': [(X, hoch), (Z, seit + wedel)],
            'tail2': [(X, streck), (Z, seit * 0.5 + wedel * 0.8)],
            'tail3': [(X, streck), (Z, wedel * 0.6)],
            'tail4': [(X, streck), (Z, wedel * 0.4)]}


def hals(nick=0.0, dreh=0.0):
    """Hals mitnehmen (rumpf() stellt nur den Kopf): nick + = nach unten."""
    return {'neck': [(Z, dreh), (X, nick)]}


def arme(ab=17, vor=0, beuge=18, **mehr):
    return pose(arm(1, ab=ab, vor=vor, beuge=beuge, **mehr), arm(-1, ab=ab, vor=vor, beuge=beuge, **mehr))


def st():
    return B.stand(E)


def c_stand(fig, e, i, n):
    return P(st())


def c_idle(fig, e, i, n):
    """Heult: duckt sich kurz, wirft dann Kopf und Brust zurueck, die Arme mit gespreizten Klauen
    nach unten hinten, die Rute hoch."""
    duckt = pose(st(), rumpf(vor=10, kopf_nick=16), hals(6), arme(ab=14, vor=8, beuge=34), rute(hoch=-8, seit=-18),
                 ort=(0.0, 0.0, -0.035))
    heult = pose(st(), rumpf(vor=-12, kopf_nick=-36), hals(-22), arme(ab=30, vor=-14, beuge=26, hand_knick=-20),
                 rute(hoch=64, seit=-10, streck=8))
    lang = pose(heult, rumpf(vor=-14, kopf_nick=-42), hals(-24), rute(hoch=70, seit=-6, streck=10))
    return fig.folge([(0.0, st()), (0.26, duckt), (0.56, heult, 'aus'), (0.92, lang), (1.34, st())], i / 6.0)


def laufen(ph):
    """Rennen auf der Stelle: weiter Schritt, Oberkoerper vorgebeugt, die Arme schwingen
    angewinkelt gegengleich, die Rute fliegt hinterher."""
    c, sn = math.cos(2 * math.pi * ph), math.sin(2 * math.pi * ph)
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        vor = 4.0 + 30.0 * math.cos(2 * math.pi * p)             # p = 0 vorn (Aufsetzen), 0,5 hinten (Abdruck)
        if p < 0.5:
            knie = 2.0 + 12.0 * math.sin(math.pi * p / 0.5)
        else:
            knie = 2.0 + 52.0 * math.sin(math.pi * (p - 0.5) / 0.5)
        if p < 0.12:
            fuss = 14.0 * (1.0 - p / 0.12)
        elif p < 0.30:
            fuss = 0.0
        elif p < 0.52:
            fuss = -46.0 * (p - 0.30) / 0.22
        elif p < 0.70:
            fuss = -46.0 + 26.0 * (p - 0.52) / 0.18
        else:
            fuss = -20.0 + 34.0 * (p - 0.70) / 0.30
        zehen = 0.0 if p < 0.50 else None                        # im Stand liegt die Pfote flach
        teile.append(bein(s, vor=vor, knie=knie, fuss=fuss, zehen=zehen))
    teile.append(rumpf(vor=14, dreh=10 * c, becken_dreh=-6 * c, kopf_nick=-12))
    teile.append(arm(1, ab=16, vor=-4 - 24 * c, beuge=64 + 16 * max(0.0, -c)))
    teile.append(arm(-1, ab=16, vor=-4 + 24 * c, beuge=64 + 16 * max(0.0, c)))
    teile.append(rute(hoch=10 + 5 * math.cos(4 * math.pi * ph), seit=-6, wedel=12 * sn, streck=-3))
    return pose(*teile)


def c_walk(fig, e, i, n):
    return P(laufen(i / n))


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): beide Klauen erhoben und auseinander, dann stoesst sie sie vor."""
    beine = fuesse(l_seit=0.03, r_seit=0.03, l_vor=0.04, r_vor=-0.04)
    hoch = pose(rumpf(vor=-8, kopf_nick=-12), hals(-6), arme(ab=46, vor=64, beuge=74, dreh=-10, hand_knick=-20), beine,
                rute(hoch=8, seit=-20))
    weit = pose(rumpf(vor=-4, dreh=6, kopf_nick=-8), hals(-4), arm(1, ab=58, vor=50, beuge=62, dreh=-10, hand_knick=-20),
                arm(-1, ab=40, vor=72, beuge=66, dreh=-10, hand_knick=-20), beine, rute(hoch=10, seit=-30))
    stoss = pose(rumpf(vor=10, kopf_nick=2), arme(ab=12, vor=66, beuge=62, dreh=14, hand_knick=-48), beine,
                 rute(hoch=0, seit=-26), ort=(0.0, 0.03, -0.035))
    nach = pose(stoss, rumpf(vor=12, dreh=-5, kopf_nick=4), arme(ab=16, vor=64, beuge=54, dreh=14, hand_knick=-48))
    return fig.folge([(0, hoch), (2, weit), (4, stoss, 'an'), (5, nach, 'aus'), (8, hoch)], i * 8.0 / n)


def c_punch(fig, e, i, n):
    """Klauenhieb mit rechts: die Klaue neben dem Kopf ausholen, schraeg nach unten durchziehen."""
    aus = pose(rumpf(dreh=-24, vor=-4, kopf_dreh=18), arm(-1, ab=68, vor=26, dreh=-24, beuge=96, hand_knick=-20),
               arm(1, ab=20, vor=40, dreh=20, beuge=84), fuesse(l_vor=0.10, r_vor=-0.04), rute(hoch=10, seit=-34),
               ort=(0.0, 0.03, 0.0))
    treffer = pose(rumpf(dreh=24, vor=14, kopf_dreh=-14), arm(-1, ab=22, vor=74, dreh=22, beuge=40, hand_knick=30),
                   arm(1, ab=24, vor=0, beuge=72), fuesse(l_vor=0.14, r_vor=-0.08), rute(hoch=22, seit=6),
                   ort=(0.0, -0.02, -0.04))
    durch = pose(rumpf(dreh=32, vor=20, kopf_dreh=-18), arm(-1, ab=-6, vor=40, dreh=44, beuge=46, hand_knick=40),
                 arm(1, ab=24, vor=-6, beuge=68), fuesse(l_vor=0.14, r_vor=-0.08), rute(hoch=26, seit=14),
                 ort=(0.0, -0.02, -0.055))
    return fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, st())], i / 10.0)


def c_kick(fig, e, i, n):
    """Tritt mit rechts: Knie hoch, dann schnellt die Pfote vor."""
    hebt = pose(arm(1, ab=24, vor=16, dreh=14, beuge=56), arm(-1, ab=22, vor=-14, beuge=50), rumpf(vor=-4, becken_vor=-4),
                fz(1), bein(-1, vor=62, knie=50, fuss_rel=6), rute(hoch=-4, seit=-30), ort=(0.05, 0.03, 0.0))
    tritt = pose(arm(1, ab=30, vor=20, dreh=14, beuge=48), arm(-1, ab=26, vor=-22, beuge=42), rumpf(vor=-8, becken_vor=-10),
                 fz(1), bein(-1, vor=46, knie=14, fuss_rel=-16), rute(hoch=-10, seit=-30), ort=(0.05, 0.06, 0.0))
    return fig.folge([(0.0, st()), (0.20, hebt, 'aus'), (0.34, tritt, 'an'), (0.42, tritt), (0.56, hebt), (0.80, st())], i / 10.0)


def c_shove(fig, e, i, n):
    """Stoss mit beiden Klauen: an die Brust ziehen, Schritt vor, stossen."""
    aus = pose(rumpf(vor=-6, kopf_nick=-4), arme(ab=18, vor=24, dreh=26, beuge=122), fuesse(l_vor=0.06, r_vor=-0.04),
               rute(hoch=6), ort=(0.0, 0.05, -0.01))
    stoss = pose(rumpf(vor=12, kopf_nick=-10), arme(ab=8, vor=80, dreh=8, beuge=58, hand_knick=-50),
                 fuesse(l_vor=0.15, r_vor=-0.08), rute(hoch=2, seit=-24), ort=(0.0, 0.03, -0.04))
    nach = pose(stoss, rumpf(vor=15, kopf_nick=-12), arme(ab=8, vor=78, dreh=8, beuge=48, hand_knick=-50))
    return fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.36, stoss, 'an'), (0.48, nach, 'aus'), (0.80, st())], i / 10.0)


def c_sit(fig, e, i, n):
    """Sitzt wie ein Wolf: auf dem Gesaess, die Knie hoch, der Mittelfuss liegt flach nach vorn,
    die Haende stuetzen zwischen den Knien am Boden; die Rute liegt neben ihr."""
    return P(pose(arme(ab=2, vor=34, beuge=6, hand_knick=-30), rumpf(vor=30, becken_vor=-20, kopf_nick=-14),
                  bein(1, vor=126, knie=90, ab=16, fuss=72, zehen=0), bein(-1, vor=126, knie=90, ab=16, fuss=72, zehen=0),
                  rute(hoch=24, seit=-62, streck=-6)))


def c_roll(fig, e, i, n):
    p = pose(arme(ab=14, vor=70, beuge=90), rumpf(vor=56, kopf_nick=26), hals(10),
             bein(1, vor=104, knie=70, ab=6, fuss_rel=20), bein(-1, vor=96, knie=64, ab=6, fuss_rel=20),
             rute(hoch=-50, seit=0, streck=-22))
    p['hips'] = [(X, 360.0 * i / n)]
    return P(p)


def c_drown(fig, e, i, n):
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return P(pose(arm(1, ab=30 + 12 * a, vor=70 + 14 * a, dreh=10, beuge=60 - 14 * a),
                  arm(-1, ab=30 - 12 * a, vor=70 - 14 * a, dreh=10, beuge=60 + 14 * a),
                  rumpf(vor=-6, dreh=8 * a, kopf_nick=-26, kopf_dreh=-10 * a, seit=5 * b), hals(-10),
                  bein(1, vor=6 + 12 * a, knie=10 - 14 * a, fuss_rel=-30), bein(-1, vor=6 - 12 * a, knie=10 + 14 * a, fuss_rel=-30),
                  rute(hoch=20, wedel=14 * a), boden=False))


def beine_lang(a=0.0, b=0.0):
    """Beine fuer die Bauchlage: nach hinten gestreckt, aber nicht ganz (sonst wird die Figur
    laenger als das Querbild); a, b rudern."""
    return pose(bein(1, vor=-12 - 5 * b, ab=17 + 6 * a, knie=6 - 12 * b, fuss_rel=-34),
                bein(-1, vor=-12 + 5 * b, ab=17 - 6 * a, knie=6 + 12 * b, fuss_rel=-34))


def c_airborne(fig, e, i, n):
    """Flug: waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weitergedreht;
    Arme und Beine rudern, die Rute weht hinterher."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return liegen(-45.0 - 360.0 * i / n,
                  arm(1, ab=64 + 14 * a, dreh=-85, vor=-3, beuge=80 - 16 * a),
                  arm(-1, ab=64 - 14 * a, dreh=-85, vor=-3, beuge=80 + 16 * a),
                  rumpf(vor=-8, seit=5 * a, kopf_nick=-18, kopf_dreh=12 * b), hals(-8),
                  beine_lang(a, b), rute(hoch=-30, seit=0, wedel=14 * a, streck=-6), mitte=False)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera."""
    return liegen(-70, arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=70, vor=-3, beuge=22),
                  rumpf(seit=5, kopf_dreh=58, kopf_nick=-6),
                  bein(1, vor=-14, ab=10, dreh=14, knie=-30, fuss_rel=-50), bein(-1, vor=-6, ab=26, dreh=70, knie=20, fuss_rel=-40),
                  rute(hoch=-52, seit=-26, streck=8))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, arm(1, ab=100, dreh=-85, vor=-3, beuge=70), arm(-1, ab=16, vor=-2, beuge=14),
                  rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6),
                  bein(1, vor=-6, ab=24, dreh=66, knie=16, fuss_rel=-40), bein(-1, vor=-14, ab=10, dreh=14, knie=-30, fuss_rel=-50),
                  rute(hoch=-52, seit=26, streck=8))


CLIPS = [
    clip('stand', c_stand),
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
    clip('dead_back', c_dead_back, art='liegt'),
    clip('dead_front', c_dead_front, art='liegt'),
]
