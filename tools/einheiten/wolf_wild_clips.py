# -*- coding: utf-8 -*-
"""Bewegungen der wilden Werwoelfin: die Clips der Werwoelfin (wolf_clips.py), dazu das Maul.

maul(0) = geschlossen, die Lefzen liegen ueber den Zaehnen; maul(1) = gefletscht (so ist der Kopf
gebaut); darueber hinaus geht der Kiefer weiter auf (1,5 = Heulen, Biss). Vorgabe des Auftraggebers
(2026-12-23): die Zaehne sind nicht die ganze Zeit zu sehen, nur bei Angriff, Zauber und Heulen."""
import math

import bewegung as B
import wolf_clips as W
from bewegung import X, Z, P, pose, clip, arm, bein, rumpf


KIEFER_ZU, LEFZE_ZU = -21.0, 6.2


def maul(offen, lefze=None):
    """offen: 0 zu .. 1 gefletscht .. 1,5 weit. lefze: 0 .. 1 hochgezogen (Vorgabe: wie offen)."""
    l = min(1.0, max(0.0, offen if lefze is None else lefze))
    return {'jaw': [(X, KIEFER_ZU * (1.0 - offen))], 'lefze': [(X, LEFZE_ZU * (1.0 - l))]}


def stand():
    return pose(B.stand('werwoelfin'), maul(0.0))


def _kurve(keys, t):
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if t <= b:
            u = max(0.0, (t - a) / (b - a))
            return x + (y - x) * u * u * (3 - 2 * u)
    return keys[-1][1]


# Maul je Clip: Funktion (Bild, Anzahl) -> offen (siehe maul)
MAUL = {
    'stand': lambda i, n: 0.0,
    'idle': lambda i, n: _kurve([(0.0, 0.0), (0.26, 0.0), (0.56, 1.35), (0.92, 1.45), (1.34, 0.0)], i / 6.0),      # Heulen
    'walk': lambda i, n: 0.42 + 0.12 * math.cos(4 * math.pi * i / n),                                              # Hecheln
    'cast': lambda i, n: _kurve([(0, 0.5), (2, 0.8), (4, 1.45), (5, 1.45), (8, 0.5)], i * 8.0 / n),
    'punch': lambda i, n: _kurve([(0.0, 0.0), (0.22, 0.8), (0.38, 1.5), (0.50, 1.4), (0.80, 0.0)], i / 10.0),
    'kick': lambda i, n: _kurve([(0.0, 0.0), (0.20, 0.6), (0.34, 1.4), (0.42, 1.4), (0.80, 0.0)], i / 10.0),
    'shove': lambda i, n: _kurve([(0.0, 0.0), (0.22, 0.6), (0.36, 1.5), (0.48, 1.4), (0.80, 0.0)], i / 10.0),
    'sit': lambda i, n: 0.0,
    'roll': lambda i, n: 0.3,
    'drown': lambda i, n: 1.0 + 0.3 * math.sin(2 * math.pi * i / n),
    'airborne': lambda i, n: 1.2,
    'dead_back': lambda i, n: 0.45,
    'dead_front': lambda i, n: 0.45,
}


def mit_maul(p, offen):
    """Legt die Maulstellung auf eine fertige Haltung."""
    for k, v in maul(offen).items():
        p.L[k] = B.q(v)
    return p


def _clip_mit_maul(name, fn):
    return lambda fig, e, i, n: mit_maul(fn(fig, e, i, n), MAUL[name](i, n))


def c_sit(fig, e, i, n):
    """Sitzt auf dem Gesaess, die Fuesse am Boden, die Knie hoch, je eine Hand auf jedem Knie.

    Eigene Fassung statt wolf_clips.c_sit: dort zeigt die Rute unter den Boden, die Figur wird
    deshalb angehoben, und die Haende erreichen den Boden nicht (sie hingen unter den Beinen).
    Hier liegt die Rute seitlich flach auf dem Boden. Die Armwinkel sind am Netz gesucht: je Hand
    2 cm Abstand zur Mitte, 5 mm ueber dem Knie, keine Durchdringung mit Bein oder Rumpf."""
    t = pose(rumpf(vor=34, becken_vor=-20, kopf_nick=-10),
             bein(1, vor=100, knie=112, ab=16), bein(-1, vor=100, knie=112, ab=16),
             *[arm(s, ab=22, vor=24, dreh=27, beuge=94, udreh=8, hand_knick=-36) for s in (1, -1)],
             {'tail1': [(X, 12), (Z, -62)], 'tail2': [(X, 42), (Z, -44)],
              'tail3': [(X, 12), (Z, -40)], 'tail4': [(X, 2), (Z, -34)]})
    for k, s in (('.L', 1), ('.R', -1)):
        t['@foot' + k] = [(X, -59), (Z, 7 * s)]
        t['@toe' + k] = [(Z, 7 * s)]
    return P(t)


def c_airborne(fig, e, i, n):
    """Wie wolf_clips.c_airborne, die Beine haengen etwas tiefer: mit den grossen Pfoten waere
    sie sonst laenger als das Querbild."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return B.liegen(-45.0 - 360.0 * i / n,
                    arm(1, ab=64 + 14 * a, dreh=-85, vor=-3, beuge=80 - 16 * a),
                    arm(-1, ab=64 - 14 * a, dreh=-85, vor=-3, beuge=80 + 16 * a),
                    rumpf(vor=-8, seit=5 * a, kopf_nick=-18, kopf_dreh=12 * b), W.hals(-8),
                    bein(1, vor=-5 * b, ab=17 + 6 * a, knie=17 - 12 * b, fuss_rel=-30),
                    bein(-1, vor=5 * b, ab=17 - 6 * a, knie=17 + 12 * b, fuss_rel=-30),
                    W.rute(hoch=-30, seit=0, wedel=14 * a, streck=-6), mitte=False)


EIGENE = {'sit': c_sit, 'airborne': c_airborne}

CLIPS = [clip(c['name'], _clip_mit_maul(c['name'], EIGENE.get(c['name'], c['fn'])), c['n'], c['fps'], c['art'], c['zeigen']) for c in W.CLIPS]
