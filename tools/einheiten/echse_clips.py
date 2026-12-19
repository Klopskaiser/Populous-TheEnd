# -*- coding: utf-8 -*-
"""Bewegungen der Drachenmaid (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Skelett und Zehengaenger-Beine wie bei der Werwoelfin (Bedeutung der Stellgroessen von bein()
im Kopf von wolf_clips.py). Der Schwanz hat vier Knochen (tail1 .. tail4), der Unterkiefer einen
(jaw). Der Flammenatem ist ein freies Teil (echse.Atem), gestellt ueber fx 'atem' (Laenge,
1 = voll) und fx 'phase' (Flackern).

Vorgabe des Auftraggebers (2026-12-19): ihr einziger Angriff ist der Flammenatem, er ersetzt alle
anderen. Die drei Angriffs-Sheets zeigen deshalb drei Arten Atem statt Schlag, Tritt und Stoss:
punch = kurzer Feuerstoss, kick = fegender Atem von rechts nach links, shove = grosser Strahl mit
Schritt nach vorn. Alles Weitere ist meine Wahl (LIESMICH.md, Abschnitt "Drachenmaid").

Der Poncho haengt an der Brust, seine Cape-Seiten zum Teil an den Oberarmen: die Arme bleiben
deshalb meist unter Schulterhoehe.
"""
import math

from bewegung import X, Y, Z, P, pose, arm, bein, rumpf, fuesse, liegen, clip

E = 'drachenmaid'


def schwanz(hoch=0.0, seit=-30.0, wedel=0.0, streck=0.0, bogen=0.0):
    """hoch + = hebt den Schwanz nach hinten, seit (zu ihrer Linken negativ), wedel laeuft zur
    Spitze nach, streck + = gerader, - = eingerollt, bogen biegt ihn zur Seite in einen Bogen
    (gleiches Vorzeichen wie seit). Der Schwanz ist ueber 1 m lang: gerade nach hinten passt er
    mit Kopf, Armen oder Flamme nicht in die Zelle, deshalb liegt er in Bewegung im Bogen."""
    return {'tail1': [(X, hoch), (Z, seit + wedel)],
            'tail2': [(X, streck), (Z, seit * 0.4 + wedel * 0.8 + bogen * 0.6)],
            'tail3': [(X, streck), (Z, wedel * 0.6 + bogen * 0.8)],
            'tail4': [(X, streck), (Z, wedel * 0.4 + bogen)]}


def hals(nick=0.0, dreh=0.0, seit=0.0):
    """Hals mitnehmen (rumpf() stellt nur den Kopf): nick + = nach unten."""
    return {'neck': [(Z, dreh), (X, nick), (Y, seit)]}


def maul(grad):
    """Unterkiefer oeffnen (+ = auf)."""
    return {'jaw': [(X, grad)]}


def atem(laenge):
    return {'fx': {'atem': laenge}}


def arme(ab=15, vor=0, beuge=18, **mehr):
    return pose(arm(1, ab=ab, vor=vor, beuge=beuge, **mehr), arm(-1, ab=ab, vor=vor, beuge=beuge, **mehr))


def stand():
    """Ruhepose: Arme leicht ab und gebeugt (sie haengen neben dem Poncho), der Schwanz schwingt
    zu ihrer Linken."""
    return pose(arm(1, ab=15, beuge=18), arm(-1, ab=15, beuge=18), rumpf(), fuesse(), schwanz())


def st(**mehr):
    return pose(stand(), **mehr)


def flackern(p, i, schritt=1.7):
    """Phase der Flamme je Bild weiterdrehen (die Haltungen selbst tragen keine Phase)."""
    p.fx['phase'] = schritt * i
    return p


def c_stand(fig, e, i, n):
    return P(stand())


def c_idle(fig, e, i, n):
    """Neigt den Kopf neugierig zur Seite, schnaubt dann eine kleine Flamme; der Schwanz
    schwingt mit."""
    neig = pose(st(), rumpf(kopf_seit=16, kopf_dreh=14, kopf_nick=-6), hals(-4, dreh=6), schwanz(wedel=16),
                arm(1, ab=17, beuge=24), arm(-1, ab=15, vor=4, beuge=22))
    schnaub = pose(st(), rumpf(vor=4, kopf_nick=8, kopf_seit=4), hals(8), maul(14), atem(0.32), schwanz(wedel=-12),
                   arm(1, ab=16, vor=-4, beuge=26), arm(-1, ab=16, vor=-4, beuge=26))
    nach = pose(schnaub, maul(4), atem(0.06), rumpf(vor=2, kopf_nick=4), schwanz(wedel=-6))
    p = fig.folge([(0.0, st()), (0.34, neig), (0.62, schnaub, 'an'), (0.86, nach, 'aus'), (1.30, st())], i / 6.0)
    return flackern(p, i)


def laufen(ph):
    """Rennen auf der Stelle wie die Werwoelfin, aber aufrechter; die Arme schwingen knapp, der
    Schwanz schwingt gegen die Huefte und bleibt ueber dem Boden."""
    c, sn = math.cos(2 * math.pi * ph), math.sin(2 * math.pi * ph)
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        vor = 4.0 + 28.0 * math.cos(2 * math.pi * p)
        if p < 0.5:
            knie = 2.0 + 12.0 * math.sin(math.pi * p / 0.5)
        else:
            knie = 2.0 + 50.0 * math.sin(math.pi * (p - 0.5) / 0.5)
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
        zehen = 0.0 if p < 0.50 else None
        teile.append(bein(s, vor=vor, knie=knie, fuss=fuss, zehen=zehen))
    teile.append(rumpf(vor=8, dreh=8 * c, becken_dreh=-6 * c, kopf_nick=-6))
    teile.append(hals(-4))
    teile.append(arm(1, ab=17, vor=-2 - 13 * c, beuge=42 + 12 * max(0.0, -c)))
    teile.append(arm(-1, ab=17, vor=-2 + 13 * c, beuge=42 + 12 * max(0.0, c)))
    teile.append(schwanz(hoch=6 + 3 * math.cos(4 * math.pi * ph), seit=-34, wedel=10 * sn, streck=-3, bogen=-22))
    return pose(*teile)


def c_walk(fig, e, i, n):
    return P(laufen(i / n))


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): die Klauen vor der Brust erhoben, der Kopf zurueck, im Maul glimmt
    eine kleine Flamme; dann stoesst sie die Klauen vor."""
    beine = fuesse(l_seit=0.03, r_seit=0.03, l_vor=0.04, r_vor=-0.04)
    hoch = pose(rumpf(vor=-8, kopf_nick=-18), hals(-10), arme(ab=26, vor=34, beuge=96, dreh=-6, hand_knick=-24), beine,
                maul(12), atem(0.14), schwanz(hoch=6, seit=-46, bogen=-18))
    weit = pose(rumpf(vor=-4, dreh=6, kopf_nick=-14), hals(-8), arm(1, ab=38, vor=28, beuge=80, dreh=-8, hand_knick=-24),
                arm(-1, ab=30, vor=40, beuge=84, dreh=-8, hand_knick=-24), beine, maul(16), atem(0.18),
                schwanz(hoch=6, seit=-54, bogen=-20))
    stoss = pose(rumpf(vor=8, kopf_nick=4), hals(6), arme(ab=14, vor=44, beuge=50, dreh=12, hand_knick=-44), beine,
                 maul(6), atem(0.0), schwanz(hoch=4, seit=-50, bogen=-20), ort=(0.0, 0.03, -0.03))
    nach = pose(stoss, rumpf(vor=10, dreh=-5, kopf_nick=6), arme(ab=16, vor=42, beuge=44, dreh=12, hand_knick=-44))
    p = fig.folge([(0, hoch), (2, weit), (4, stoss, 'an'), (5, nach, 'aus'), (8, hoch)], i * 8.0 / n)
    return flackern(p, i)


def c_punch(fig, e, i, n):
    """Feuerstoss: holt mit zurueckgelegtem Kopf Luft, stoesst den Kopf vor und speit einen
    kurzen, kraeftigen Strahl."""
    hol = pose(rumpf(vor=-10, kopf_nick=-22), hals(-14), arme(ab=18, vor=-8, beuge=30), fuesse(l_vor=0.06, r_vor=-0.02),
               maul(4), schwanz(hoch=8, seit=-50), ort=(0.0, 0.02, 0.0))
    stoss = pose(rumpf(vor=12, kopf_nick=-6), hals(14), arme(ab=20, vor=-18, beuge=40), fuesse(l_vor=0.12, r_vor=-0.06),
                 maul(32), atem(1.0), schwanz(hoch=14, seit=-56, wedel=-8), ort=(0.0, -0.02, -0.03))
    halt = pose(stoss, rumpf(vor=14, kopf_nick=-4), hals(16), atem(1.0))
    ende = pose(stoss, rumpf(vor=6, kopf_nick=-2), hals(6), maul(10), atem(0.22), arme(ab=17, vor=-8, beuge=30))
    p = fig.folge([(0.0, st()), (0.16, hol, 'aus'), (0.28, stoss, 'an'), (0.46, halt), (0.58, ende, 'aus'), (0.76, st())],
                  i / 10.0)
    return flackern(p, i)


def c_kick(fig, e, i, n):
    """Fegender Atem: tief geduckt speit sie flach und schwenkt den Strahl von ihrer Rechten nach
    links."""
    beine = fuesse(l_vor=0.08, r_vor=-0.04, l_seit=0.04, r_seit=0.04)
    hol = pose(rumpf(vor=-6, dreh=-18, kopf_nick=-14, kopf_dreh=-18), hals(-8), arme(ab=20, vor=-6, beuge=34), beine,
               maul(4), schwanz(hoch=8, seit=-30, wedel=20), ort=(0.0, 0.0, -0.02))
    rechts = pose(rumpf(vor=16, dreh=-22, kopf_nick=-8, kopf_dreh=-24), hals(14), arme(ab=22, vor=-12, beuge=40), beine,
                  maul(30), atem(0.95), schwanz(hoch=8, seit=-44, wedel=12, bogen=-14), ort=(0.0, 0.0, -0.05))
    links = pose(rechts, rumpf(vor=16, dreh=22, kopf_nick=-8, kopf_dreh=24), schwanz(hoch=8, seit=-50, wedel=-24, bogen=-14), atem(1.0))
    ende = pose(links, maul(10), atem(0.2), rumpf(vor=8, dreh=12, kopf_dreh=10), hals(6))
    p = fig.folge([(0.0, st()), (0.14, hol, 'aus'), (0.26, rechts, 'an'), (0.52, links, 'linear'), (0.62, ende, 'aus'),
                   (0.76, st())], i / 10.0)
    return flackern(p, i)


def c_shove(fig, e, i, n):
    """Grosser Strahl: tiefer Atemzug mit gehobener Brust, Schritt nach vorn, langer Strahl."""
    hol = pose(rumpf(vor=-14, kopf_nick=-26), hals(-18), arme(ab=28, vor=-6, beuge=40), fuesse(l_vor=0.04, r_vor=-0.02),
               maul(6), schwanz(hoch=12, seit=-50), ort=(0.0, 0.03, 0.0))
    strahl = pose(rumpf(vor=18, kopf_nick=-8), hals(18), arme(ab=22, vor=-22, beuge=36), fuesse(l_vor=0.16, r_vor=-0.08),
                  maul(36), atem(1.1), schwanz(hoch=12, seit=-58, wedel=-8, bogen=-14), ort=(0.0, -0.03, -0.04))
    halt = pose(strahl, rumpf(vor=20, kopf_nick=-6), atem(1.15))
    ende = pose(strahl, rumpf(vor=8, kopf_nick=-2), hals(8), maul(10), atem(0.25), arme(ab=18, vor=-8, beuge=30))
    p = fig.folge([(0.0, st()), (0.16, hol, 'aus'), (0.30, strahl, 'an'), (0.50, halt), (0.62, ende, 'aus'), (0.76, st())],
                  i / 10.0)
    return flackern(p, i)


def c_sit(fig, e, i, n):
    """Sitzt wie die Werwoelfin: auf dem Gesaess, die Knie hoch, die Haende auf den Knien; der
    Schwanz liegt neben ihr."""
    return P(pose(arme(ab=10, vor=30, beuge=40, hand_knick=-10), rumpf(vor=22, becken_vor=-20, kopf_nick=-10), hals(-6),
                  bein(1, vor=126, knie=90, ab=14, fuss=72, zehen=0), bein(-1, vor=126, knie=90, ab=14, fuss=72, zehen=0),
                  schwanz(hoch=30, seit=-64, streck=-6)))


def c_roll(fig, e, i, n):
    p = pose(arme(ab=16, vor=54, beuge=96), rumpf(vor=56, kopf_nick=34), hals(30),
             bein(1, vor=104, knie=70, ab=6, fuss_rel=20), bein(-1, vor=96, knie=64, ab=6, fuss_rel=20),
             schwanz(hoch=-56, seit=-36, streck=-26, bogen=-40))
    p['hips'] = [(X, 360.0 * i / n)]
    return P(p)


def c_drown(fig, e, i, n):
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return P(pose(arm(1, ab=28 + 10 * a, vor=50 + 14 * a, dreh=10, beuge=60 - 14 * a),
                  arm(-1, ab=28 - 10 * a, vor=50 - 14 * a, dreh=10, beuge=60 + 14 * a),
                  rumpf(vor=-6, dreh=8 * a, kopf_nick=-26, kopf_dreh=-10 * a, seit=5 * b), hals(-12), maul(8 + 6 * a),
                  bein(1, vor=6 + 12 * a, knie=10 - 14 * a, fuss_rel=-30), bein(-1, vor=6 - 12 * a, knie=10 + 14 * a, fuss_rel=-30),
                  schwanz(hoch=0, seit=-50, wedel=16 * a, bogen=-24), boden=False))


def beine_lang(a=0.0, b=0.0):
    """Beine fuer den Flug: angezogen (gestreckt waere sie mit dem Schwanz laenger als das
    Querbild); a, b rudern."""
    return pose(bein(1, vor=34 - 6 * b, ab=14 + 6 * a, knie=84 - 12 * b, fuss_rel=-10),
                bein(-1, vor=34 + 6 * b, ab=14 - 6 * a, knie=84 + 12 * b, fuss_rel=-10))


def c_airborne(fig, e, i, n):
    """Flug: waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weitergedreht;
    Arme und Beine rudern, der Schwanz weht hinterher."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return liegen(-45.0 - 360.0 * i / n,
                  arm(1, ab=32 + 8 * a, dreh=-85, vor=-3, beuge=76 - 14 * a),
                  arm(-1, ab=32 - 8 * a, dreh=-85, vor=-3, beuge=76 + 14 * a),
                  rumpf(vor=8, seit=5 * a, kopf_nick=10, kopf_dreh=12 * b), hals(32), maul(10),
                  beine_lang(a, b), schwanz(hoch=16, seit=50, wedel=8 * a, streck=-4, bogen=56), mitte=False)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera."""
    return liegen(-70, arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=50, vor=-3, beuge=22),
                  rumpf(seit=5, kopf_dreh=58, kopf_nick=-6), hals(16, dreh=20), maul(8),
                  bein(1, vor=8, ab=10, dreh=14, knie=20, fuss_rel=-30), bein(-1, vor=14, ab=26, dreh=70, knie=50, fuss_rel=-30),
                  schwanz(hoch=-52, seit=34, streck=8, bogen=34))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, arm(1, ab=70, dreh=-85, vor=-3, beuge=60), arm(-1, ab=16, vor=-2, beuge=14),
                  rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6), maul(8),
                  bein(1, vor=-6, ab=24, dreh=66, knie=16, fuss_rel=-40), bein(-1, vor=-14, ab=10, dreh=14, knie=-30, fuss_rel=-50),
                  schwanz(hoch=-52, seit=26, streck=8))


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
