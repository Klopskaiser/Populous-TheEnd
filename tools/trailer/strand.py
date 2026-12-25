# -*- coding: utf-8 -*-
"""Trailer Nr. 7: gemeinsame Masse des Strands (Drehbuch: gymnastikschuh/einheiten/TRAILER.md). Hoehe des Sands und Weg der Lamia, damit Gelaende
(strand_bauen.py), ihr Clip (einheiten/film_lamia.py) und die Szene (einstellung_7.gd) dieselben Zahlen haben.

Achsen wie in Godot, Meter, y nach oben: das Meer liegt bei -x, das Land bei +x, die Wasserlinie laeuft in z. Ruhiger Wasserspiegel = 0.
    python strand.py <karten>      schreibt lamia_weg.json: je 1/24 s [x, y, z, Drehung um y (0 = sieht nach +z), Weg in m]"""
import json
import sys

import numpy as np

FPS = 24
DAUER = 20.0
# Abstand von der Wasserlinie (Land +) -> Hoehe
_D = np.array([-400., -150, -60, -20, -8, -5.6, -4.4, -3.2, -2.1, -1.0, 0, 2, 5, 9, 15, 25, 40, 80, 400])
_H = np.array([-14., -7, -3.6, -2.6, -1.75, -1.32, -0.95, -0.56, -0.26, -0.095, 0, 0.14, 0.44, 0.86, 1.36, 2.0, 2.8, 3.6, 5.0])


def _pchip(x, y, xq):
    """Monotone kubische Kurve (Fritsch-Carlson): keine Knicke, kein Ueberschwingen."""
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros_like(y)
    w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
    gut = d[1:] * d[:-1] > 0
    m[1:-1][gut] = (w1[gut] + w2[gut]) / (w1[gut] / d[:-1][gut] + w2[gut] / d[1:][gut])
    m[0], m[-1] = d[0], d[-1]
    xq = np.clip(xq, x[0], x[-1])
    i = np.clip(np.searchsorted(x, xq) - 1, 0, len(x) - 2)
    t = (xq - x[i]) / h[i]
    return y[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1)


def ufer(z):
    """x der ruhigen Wasserlinie nahe der Buehne (|z| < 30)."""
    return 0.10 * np.sin(np.asarray(z, float) / 5.1 + 0.8) + 0.12 * np.sin(np.asarray(z, float) / 11.0)


def hoehe(x, z):
    """Hoehe des Sands. Gilt fuer die Buehne (|x| < 30, |z| < 30); die Ferne und feine Rippeln macht strand_bauen.py dazu."""
    return _pchip(_D, _H, np.asarray(x, float) - ufer(z))


# Mittellinie ihres Wegs (x, z): aus dem Wasser, am Saum entlang, am Ende dem Meer zugewandt
WEG = np.array([(-5.6, -5.0), (-4.4, -4.2), (-2.9, -3.05), (-1.45, -1.7), (-0.55, -0.2), (-0.20, 1.3), (-0.22, 2.7), (-0.45, 3.75), (-1.0, 4.75)])
# Zeit -> Anteil des Tempos (m/s); ab HALT steht sie
TEMPO = [(0.0, 2.05), (2.0, 1.35), (5.0, 1.25), (6.8, 1.15), (8.0, 0.0), (99.0, 0.0)]
ANFANG = 0.85           # so weit auf WEG (m) steht sie bei t = 0


def _linie():
    """WEG als glatte Kurve (Catmull-Rom), Punkte alle 1 cm: (Weg, x, z)."""
    p = np.vstack([2 * WEG[0] - WEG[1], WEG, 2 * WEG[-1] - WEG[-2]])
    aus = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        t = np.linspace(0, 1, 200, endpoint=False)[:, None]
        aus.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    q = np.vstack(aus + [WEG[-1:]])
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    n = np.arange(0, s[-1], 0.01)
    return n, np.interp(n, s, q[:, 0]), np.interp(n, s, q[:, 1])


LINIE = _linie()


def strecke(t):
    """Weg (m) auf LINIE zur Zeit t."""
    z = np.linspace(0, max(float(t), 1e-6), 400)
    v = np.interp(z, *zip(*TEMPO))
    return ANFANG + float(np.sum((v[1:] + v[:-1]) / 2 * np.diff(z)))


def ort(s):
    """Punkt der Mittellinie und Laufrichtung (Einheitsvektor) bei Weg s; vor dem Anfang gerade verlaengert."""
    n, x, z = LINIE
    d = 0.06
    f = lambda u: np.array([np.interp(u, n, x), np.interp(u, n, z)])  # noqa: E731
    if s < d:
        r = (f(2 * d) - f(0)) / np.linalg.norm(f(2 * d) - f(0))
        return f(d) + r * (s - d), r
    s = min(s, n[-1] - d)
    r = f(s + d) - f(s - d)
    return f(s), r / np.linalg.norm(r)


def lage(t):
    """(x, y, z, Drehung um y) der Lamia zur Zeit t; Vorderseite des Modells ist +z."""
    s = strecke(t)
    (x, z), (rx, rz) = ort(s)
    return x, float(hoehe(x, z)), z, float(np.arctan2(rx, rz)), s


if __name__ == '__main__':
    w = [[round(float(v), 5) for v in lage(i / FPS)] for i in range(int(DAUER * FPS) + 1)]
    with open(sys.argv[1] + '/lamia_weg.json', 'w') as f:
        json.dump(dict(fps=FPS, weg=w), f)
    for t in (0, 1, 2, 3, 4, 5, 6, 7, 8, 9):
        print(t, w[t * FPS])
    print('Laenge', LINIE[0][-1])
