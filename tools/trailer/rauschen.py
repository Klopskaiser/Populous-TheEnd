"""Rauschen fuer die gemalten Karten des Trailers (nur numpy)."""
import numpy as np


class Rauschen:
    def __init__(self, saat):
        self.r = np.random.default_rng(saat)
        self.w = self.r.random((512, 512)).astype(np.float32) * 2 * np.pi

    def einfach(self, x, y, versatz=0):
        """Gradientenrauschen, etwa -0.7..0.7; Zellen von 1 Einheit."""
        x0, y0 = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
        fx, fy = (x - x0).astype(np.float32), (y - y0).astype(np.float32)
        u, v = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
        def ecke(i, j):
            a = self.w[(y0 + j + versatz * 37) & 511, (x0 + i + versatz * 91) & 511]
            return np.cos(a) * (fx - i) + np.sin(a) * (fy - j)
        oben = ecke(0, 0) * (1 - u) + ecke(1, 0) * u
        return oben * (1 - v) + (ecke(0, 1) * (1 - u) + ecke(1, 1) * u) * v

    def fbm(self, x, y, okt=6, rau=0.5, versatz=0):
        s, a, f = 0, 1.0, 1.0
        for o in range(okt):
            s = s + a * self.einfach(x * f, y * f, versatz + o)
            a *= rau; f *= 2.03
        return s * 1.4

    def grate(self, x, y, okt=6, rau=0.5, versatz=0):
        """Bergketten: scharfe Grate, 0..1, Einzelheiten nur dort, wo es schon hoch ist."""
        s, a, f, w, ganz = 0, 1.0, 1.0, 1.0, 0
        for o in range(okt):
            n = 1 - np.abs(self.einfach(x * f, y * f, versatz + o)) * 1.9
            n = np.clip(n, 0, 1) ** 2
            s = s + a * n * w; ganz += a
            w = np.clip(n * 1.6, 0, 1)
            a *= rau; f *= 2.07
        return s / ganz


def stufe(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def misch(a, b, t):
    return a + (b - a) * t[..., None]
