# -*- coding: utf-8 -*-
"""Bewegungen der natuerlichen Fuchsmagierin: die Clips aus fuchs_clips.py, dazu der Unterkiefer.

maul(0) = geschlossen, keine Zaehne zu sehen; maul(1) = offen (so ist der Kopf gebaut)."""
import bewegung as B
import fuchs_clips as F
from bewegung import X, pose, clip

KIEFER_ZU = -20.8            # knapp ueber die 20 Grad des Baus hinaus: die Lippen liegen satt an


def maul(offen):
    return {'jaw': [(X, KIEFER_ZU * (1.0 - offen))]}


def stand():
    return pose(B.stand('fuchsmagierin'), maul(0.0))


def _kurve(keys, t):
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if t <= b:
            u = max(0.0, (t - a) / (b - a))
            return x + (y - x) * u * u * (3 - 2 * u)
    return keys[-1][1]


# Maul je Clip: nur bei Zauber, Angriff und Not offen, nie gefletscht
_HIEB = lambda i, n: _kurve([(0.0, 0.0), (0.22, 0.2), (0.38, 0.8), (0.50, 0.7), (0.80, 0.0)], i / 10.0)  # noqa: E731
MAUL = {
    'cast': lambda i, n: _kurve([(0, 0.05), (2, 0.25), (4, 0.9), (5, 0.8), (8, 0.05)], i * 8.0 / n),
    'punch': _HIEB, 'kick': _HIEB, 'shove': _HIEB,
    'drown': lambda i, n: 0.9,
    'airborne': lambda i, n: 0.7,
    'dead_back': lambda i, n: 0.2,
    'dead_front': lambda i, n: 0.2,
}


def _mit_maul(name, fn):
    def aus(fig, e, i, n):
        p = fn(fig, e, i, n)
        for k, v in maul(MAUL[name](i, n) if name in MAUL else 0.0).items():
            p.L[k] = B.q(v)
        return p
    return aus


CLIPS = [clip(c['name'], _mit_maul(c['name'], c['fn']), c['n'], c['fps'], c['art'], c['zeigen']) for c in F.CLIPS]
