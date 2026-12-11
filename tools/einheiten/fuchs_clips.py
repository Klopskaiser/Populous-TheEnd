# -*- coding: utf-8 -*-
"""Bewegungen der Fuchsmagierin (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Statur, Skelett und Zehengaenger-Beine sind die der Werwoelfin (wolf.py): die Bedeutung der
Stellgroessen von bein() steht im Kopf von wolf_clips.py. Die Clips folgen denen der
Werwoelfin, aber
  - Ruhe und Zaubern sind die einer Magierin (Hand mit Zauberlicht betrachten; Kraft sammeln,
    heben und mit der Rechten vorstossen) statt Heulen und Klauenstoss;
  - sie geht aufrechter und ruhiger, die Arme etwas weiter ab, damit die Haende nicht am Rock
    streifen;
  - sie sitzt mit tieferen Knien und den Beinen nach vorn, damit der Rock auf den Oberschenkeln
    liegt statt unter ihnen zu verschwinden.
Die Rute hat vier Knochen (tail1 .. tail4), gestellt ueber rute() wie bei der Werwoelfin.
"""
import math

import bewegung as B
from bewegung import X, Z, P, pose, arm, bein, rumpf, fz, fuesse, liegen, clip

E = 'fuchsmagierin'


def rute(hoch=0.0, seit=-24.0, wedel=0.0, streck=0.0):
    """Wie wolf_clips.rute(): hoch (34 = waagerecht nach hinten), seit (zu ihrer Linken
    negativ), wedel (laeuft zur Spitze nach), streck (+ gerade, - eingerollt)."""
    return {'tail1': [(X, hoch), (Z, seit + wedel)],
            'tail2': [(X, streck), (Z, seit * 0.5 + wedel * 0.8)],
            'tail3': [(X, streck), (Z, wedel * 0.6)],
            'tail4': [(X, streck), (Z, wedel * 0.4)]}


def hals(nick=0.0, dreh=0.0):
    """Hals mitnehmen (rumpf() stellt nur den Kopf): nick + = nach unten."""
    return {'neck': [(Z, dreh), (X, nick)]}


def arme(ab=19, vor=0, beuge=20, **mehr):
    return pose(arm(1, ab=ab, vor=vor, beuge=beuge, **mehr), arm(-1, ab=ab, vor=vor, beuge=beuge, **mehr))


def stand():
    """Ruhepose: Arme etwas weiter ab als bei der Werwoelfin, damit die Haende neben dem Rock
    haengen; die Rute schwingt zu ihrer Linken."""
    return pose(arme(), rumpf(), fuesse(), rute())


def st():
    return B.stand(E)


def c_stand(fig, e, i, n):
    return P(st())


def c_idle(fig, e, i, n):
    """Hebt die rechte Hand mit offener Handflaeche vor die Brust und betrachtet sie mit schraeg
    gelegtem Kopf (ein Zauberlicht), die Rute schwingt; dann zurueck in die Ruhe."""
    hand = arm(-1, ab=22, vor=44, dreh=24, beuge=84, udreh=50, hand_knick=-10)
    hebt = pose(st(), hand, arm(1, ab=19, vor=4, beuge=26), rumpf(vor=2, kopf_nick=10, kopf_dreh=-8),
                hals(4), rute(hoch=4, seit=-20, wedel=-10))
    schaut = pose(hebt, rumpf(vor=4, dreh=-6, kopf_nick=18, kopf_dreh=-16, kopf_seit=-12), hals(8),
                  rute(hoch=8, seit=-24, wedel=14))
    lang = pose(schaut, rumpf(vor=4, dreh=-6, kopf_nick=16, kopf_dreh=-14, kopf_seit=-16),
                rute(hoch=6, seit=-24, wedel=-8))
    return fig.folge([(0.0, st()), (0.30, hebt, 'aus'), (0.56, schaut), (0.92, lang), (1.34, st())], i / 6.0)


def laufen(ph):
    """Gehen auf der Stelle: aufrecht und ruhiger als die Werwoelfin, kleinerer Schritt; die
    Arme schwingen etwas abgespreizt gegengleich, die Rute pendelt."""
    c, sn = math.cos(2 * math.pi * ph), math.sin(2 * math.pi * ph)
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        vor = 4.0 + 22.0 * math.cos(2 * math.pi * p)             # p = 0 vorn (Aufsetzen), 0,5 hinten (Abdruck)
        if p < 0.5:
            knie = 2.0 + 8.0 * math.sin(math.pi * p / 0.5)
        else:
            knie = 2.0 + 40.0 * math.sin(math.pi * (p - 0.5) / 0.5)
        if p < 0.12:
            fuss = 10.0 * (1.0 - p / 0.12)
        elif p < 0.30:
            fuss = 0.0
        elif p < 0.52:
            fuss = -36.0 * (p - 0.30) / 0.22
        elif p < 0.70:
            fuss = -36.0 + 20.0 * (p - 0.52) / 0.18
        else:
            fuss = -16.0 + 26.0 * (p - 0.70) / 0.30
        zehen = 0.0 if p < 0.50 else None
        teile.append(bein(s, vor=vor, knie=knie, fuss=fuss, zehen=zehen))
    teile.append(rumpf(vor=5, dreh=7 * c, becken_dreh=-5 * c, kopf_nick=-4))
    teile.append(arm(1, ab=24, vor=2 - 18 * c, beuge=32 + 14 * max(0.0, -c)))
    teile.append(arm(-1, ab=24, vor=2 + 18 * c, beuge=32 + 14 * max(0.0, c)))
    teile.append(rute(hoch=6 + 4 * math.cos(4 * math.pi * ph), seit=-14, wedel=14 * sn, streck=-2))
    return pose(*teile)


def c_walk(fig, e, i, n):
    return P(laufen(i / n))


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): sammelt die Kraft mit beiden Haenden vor der Brust, hebt sie geoeffnet
    bis vor das Gesicht und stoesst dann die Rechte mit offener Hand vor, die Linke zieht zur
    Huefte zurueck."""
    beine = fuesse(l_seit=0.03, r_seit=0.03, l_vor=0.05, r_vor=-0.04)
    sammeln = pose(rumpf(vor=6, kopf_nick=14), hals(6), arme(ab=6, vor=34, dreh=34, beuge=104, udreh=-20),
                   beine, rute(hoch=0, seit=-22, wedel=-6))
    heben = pose(rumpf(vor=-6, kopf_nick=-12), hals(-6), arme(ab=34, vor=78, dreh=-6, beuge=60, hand_knick=-24),
                 beine, rute(hoch=14, seit=-18, wedel=10))
    stoss = pose(rumpf(vor=8, dreh=20, kopf_dreh=-12),
                 arm(-1, ab=12, vor=82, dreh=12, beuge=12, hand_knick=30),
                 arm(1, ab=26, vor=-8, dreh=10, beuge=74),
                 beine, rute(hoch=4, seit=-30, wedel=-8), ort=(0.0, 0.03, -0.02))
    nach = pose(stoss, rumpf(vor=10, dreh=22, kopf_dreh=-12, kopf_nick=2),
                arm(-1, ab=12, vor=80, dreh=12, beuge=16, hand_knick=36))
    return fig.folge([(0, sammeln), (2, heben, 'aus'), (4, stoss, 'an'), (5.5, nach, 'aus'), (8, sammeln)], i * 8.0 / n)


def c_punch(fig, e, i, n):
    """Schlag mit rechts: neben dem Kopf ausholen, mit offener Hand schraeg nach unten."""
    aus = pose(rumpf(dreh=-22, vor=-4, kopf_dreh=16), arm(-1, ab=64, vor=26, dreh=-24, beuge=96, hand_knick=-20),
               arm(1, ab=24, vor=36, dreh=20, beuge=80), fuesse(l_vor=0.08, r_vor=-0.04), rute(hoch=8, seit=-34),
               ort=(0.0, 0.03, 0.0))
    treffer = pose(rumpf(dreh=22, vor=12, kopf_dreh=-12), arm(-1, ab=24, vor=72, dreh=22, beuge=40, hand_knick=30),
                   arm(1, ab=26, vor=0, beuge=70), fuesse(l_vor=0.12, r_vor=-0.07), rute(hoch=18, seit=6),
                   ort=(0.0, -0.02, -0.03))
    durch = pose(rumpf(dreh=30, vor=16, kopf_dreh=-16), arm(-1, ab=2, vor=40, dreh=44, beuge=46, hand_knick=40),
                 arm(1, ab=26, vor=-6, beuge=66), fuesse(l_vor=0.12, r_vor=-0.07), rute(hoch=22, seit=14),
                 ort=(0.0, -0.02, -0.045))
    return fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, st())], i / 10.0)


def c_kick(fig, e, i, n):
    """Tritt mit rechts: Knie hoch (der Rock geht mit), dann schnellt die Pfote vor."""
    hebt = pose(arm(1, ab=26, vor=16, dreh=14, beuge=56), arm(-1, ab=24, vor=-14, beuge=50), rumpf(vor=-4, becken_vor=-4),
                fz(1), bein(-1, vor=56, knie=46, fuss_rel=6), rute(hoch=-2, seit=-30), ort=(0.05, 0.03, 0.0))
    tritt = pose(arm(1, ab=32, vor=20, dreh=14, beuge=48), arm(-1, ab=28, vor=-22, beuge=42), rumpf(vor=-8, becken_vor=-10),
                 fz(1), bein(-1, vor=44, knie=14, fuss_rel=-16), rute(hoch=-8, seit=-30), ort=(0.05, 0.06, 0.0))
    return fig.folge([(0.0, st()), (0.20, hebt, 'aus'), (0.34, tritt, 'an'), (0.42, tritt), (0.56, hebt), (0.80, st())], i / 10.0)


def c_shove(fig, e, i, n):
    """Stoss mit beiden Haenden: an die Brust ziehen, Schritt vor, stossen."""
    aus = pose(rumpf(vor=-6, kopf_nick=-4), arme(ab=20, vor=24, dreh=26, beuge=118), fuesse(l_vor=0.06, r_vor=-0.04),
               rute(hoch=6), ort=(0.0, 0.05, -0.01))
    stoss = pose(rumpf(vor=12, kopf_nick=-10), arme(ab=10, vor=80, dreh=8, beuge=58, hand_knick=-50),
                 fuesse(l_vor=0.14, r_vor=-0.08), rute(hoch=2, seit=-24), ort=(0.0, 0.03, -0.04))
    nach = pose(stoss, rumpf(vor=15, kopf_nick=-12), arme(ab=10, vor=78, dreh=8, beuge=48, hand_knick=-50))
    return fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.36, stoss, 'an'), (0.48, nach, 'aus'), (0.80, st())], i / 10.0)


def c_sit(fig, e, i, n):
    """Kniet und sitzt auf den Unterschenkeln (Fersensitz), die Haende auf den Oberschenkeln,
    die Rute liegt neben ihr. Anders als der Wolfssitz der Werwoelfin (Knie hoch): dabei stiessen
    die Oberschenkel durch den Rock, beim Knien faellt er ueber sie nach vorn."""
    return P(pose(arme(ab=12, vor=20, dreh=14, beuge=32, hand_knick=-10), rumpf(vor=4, kopf_nick=-4),
                  bein(1, vor=30, knie=100, ab=8, fuss_rel=-40), bein(-1, vor=30, knie=100, ab=8, fuss_rel=-40),
                  rute(hoch=20, seit=-64, streck=-6)))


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
    """Beine fuer die Bauchlage: nach hinten gestreckt, aber nicht ganz; a, b rudern."""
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
