"""Trailer Nr. 5: kachelbares Wolkenrauschen als 3D-Textur (128^3, zwei Kanaele: grosse Ballen, feine Ballen).

    python wolken3d_malen.py <karten>      -> wolken3d.bin (rund 15 s)
"""
import sys
import numpy as np

N = 128


def zellen(k, saat):
    """Umgekehrtes Worley-Rauschen: runde Ballen um k^3 Punkte, kachelbar, 0..1."""
    r = np.random.default_rng(saat).random((k, k, k, 3))
    x = (np.arange(N) + .5) / N * k
    i = x.astype(int)
    f = x - i
    weit = np.full((N, N, N), 9.0, np.float32)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                p = r[np.ix_((i + a) % k, (i + b) % k, (i + c) % k)]
                d = (p[..., 0] + a - f[:, None, None]) ** 2 + (p[..., 1] + b - f[None, :, None]) ** 2 + (p[..., 2] + c - f[None, None, :]) ** 2
                np.minimum(weit, d, out=weit)
    return 1 - np.clip(np.sqrt(weit), 0, 1)


def wert(k, saat):
    """Kachelbares weiches Rauschen."""
    r = np.random.default_rng(saat).random((k, k, k)).astype(np.float32)
    x = (np.arange(N) + .5) / N * k
    i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f)
    for achse in range(3):
        form = [1, 1, 1]; form[achse] = N
        r = np.take(r, i % k, achse) * (1 - f.reshape(form)) + np.take(r, (i + 1) % k, achse) * f.reshape(form)
    return r


def strecken(a):
    lo, hi = np.percentile(a, (.5, 99.5))
    return np.clip((a - lo) / (hi - lo), 0, 1)


gross = strecken(zellen(4, 1) * .50 + zellen(8, 2) * .27 + zellen(16, 3) * .13 + wert(4, 4) * .45 + wert(8, 5) * .2)
fein = strecken(zellen(8, 6) * .5 + zellen(16, 7) * .3 + zellen(32, 8) * .2)
(np.stack((gross, fein), -1) * 255 + .5).astype(np.uint8).tofile(sys.argv[1] + "/wolken3d.bin")
print("Mittel", gross.mean(), fein.mean())
