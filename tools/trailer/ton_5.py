"""Trailer Nr. 5: Tonspur zur Harpie. Die Stimme der Werwoelfin (05.wav) aus dem Off, danach der Kampfschrei (gerechnet, kein Sample).

    python ton_5.py <ordner mit 05.wav> <ziel.wav>
"""
import sys, wave
import numpy as np
from ton_bauen import lies, PEGEL

RATE, DAUER = 48000, 16.5
STIMME = 0.45                               # Beginn des Satzes (s)
FLUESTERT, LAUTER = 3.45, 1.45              # ab hier (s in der Aufnahme) fluestert sie: etwas anheben
SCHREI = 6.00                               # wie SCHREI in einheiten/film_harpie.py
LANG = 1.62


def kurve(t, *punkte):
    return np.interp(t, [p[0] for p in punkte], [p[1] for p in punkte])


def band(a, lo, hi):
    f = np.fft.rfft(a); q = np.fft.rfftfreq(len(a), 1 / RATE)
    f *= 1 / np.sqrt(1 + (lo / np.maximum(q, 1)) ** 8) / np.sqrt(1 + (q / hi) ** 8)
    return np.fft.irfft(f, len(a))


def langsam(r, n, hz):
    """Zufaelliges Wandern mit rund hz Aenderungen je Sekunde, -1..1."""
    k = int(n / RATE * hz) + 3
    return np.interp(np.arange(n) / RATE * hz, np.arange(k), r.uniform(-1, 1, k))


def schrei():
    """Adlerschrei mit etwas Frauenstimme darunter: schnellt hoch, steht rau und bebend, bricht nach unten weg."""
    r = np.random.default_rng(8)
    n = int(LANG * RATE); t = np.arange(n) / RATE
    hoehe = kurve(t, (0, 980), (.07, 1750), (.16, 2420), (.42, 2330), (.80, 2140), (1.10, 1820), (1.38, 1240), (1.62, 860))
    bebt = 1 + .022 * np.sin(2 * np.pi * 8.5 * t) * kurve(t, (0, 0), (.25, .4), (.8, 1.3), (1.6, 2.2)) + .012 * langsam(r, n, 70) + .010 * langsam(r, n, 23)
    f0 = hoehe * bebt
    ph = 2 * np.pi * np.cumsum(f0) / RATE
    huelle = kurve(t, (0, 0), (.025, .55), (.12, 1), (.50, .92), (.95, .80), (1.25, .50), (1.5, .14), (1.62, 0))
    formant = lambda f: .25 + 1.0 * np.exp(-((f - 2500) / 800) ** 2) + .75 * np.exp(-((f - 4300) / 1100) ** 2) + .25 * np.exp(-((f - 7000) / 1800) ** 2)  # noqa: E731
    vogel = sum(formant(f0 * k) * np.sin(k * ph + k * .7) / k ** .55 for k in range(1, 7))
    # Rauheit: halbe Grundschwingung und schnelles Flattern der Lautstaerke
    rau = kurve(t, (0, .5), (.15, .25), (.6, .55), (1.1, .9), (1.6, 1))
    vogel += rau * .8 * sum(formant(f0 * (k + .5)) * np.sin((k + .5) * ph) / (k + .5) ** .6 for k in range(0, 5))
    vogel *= 1 - .38 * rau * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(68 + 16 * langsam(r, n, 12)) / RATE))
    # Stimme eine Duodezime tiefer
    f1 = f0 / 3; p1 = 2 * np.pi * np.cumsum(f1) / RATE
    kehle = lambda f: np.exp(-((f - 1050) / 330) ** 2) + .8 * np.exp(-((f - 1750) / 380) ** 2) + .5 * np.exp(-((f - 3300) / 700) ** 2) + .05  # noqa: E731
    frau = sum(kehle(f1 * k) * np.sin(k * p1 + k * k * .3) / k ** .3 for k in range(1, 15))
    hauch = r.normal(size=n)
    hauch = band(hauch, 2200, 7500) * .55 + band(hauch, 900, 2000) * .25
    laut = np.tanh((vogel * .95 + frau * .62 + hauch * (.5 + .5 * rau)) * huelle * 1.05)
    return band(laut, 420, 11000)


def luft(a, lang, saat, dunkel):
    """Nachhall im Freien: spaet, leise und dunkel."""
    r = np.random.default_rng(saat); n = int(lang * RATE); t = np.arange(n) / RATE
    h = band(r.normal(size=n), 250, dunkel) * np.exp(-t / lang * 5) * np.clip(t / .05, 0, 1)
    h /= np.sqrt((h ** 2).sum())
    m = 1 << int(np.ceil(np.log2(len(a) + n)))
    return np.fft.irfft(np.fft.rfft(a, m) * np.fft.rfft(h, m), m)[:len(a)]


if __name__ == "__main__":
    quelle, ziel = sys.argv[1:3]
    spur = np.zeros(int(DAUER * RATE))
    a, r = lies(quelle + "/05.wav")
    stuecke = np.sqrt((a[:len(a) // 1000 * 1000].reshape(-1, 1000) ** 2).mean(1))
    a = a * PEGEL / np.sqrt((stuecke[stuecke > stuecke.max() * .2] ** 2).mean())
    a = np.interp(np.arange(int(len(a) * RATE / r)) * r / RATE, np.arange(len(a)), a)
    a *= kurve(np.arange(len(a)) / RATE, (FLUESTERT - .15, 1), (FLUESTERT + .15, LAUTER))
    i = int(STIMME * RATE); spur[i:i + len(a)] += a
    ruf = np.zeros_like(spur)
    s = schrei(); i = int(SCHREI * RATE); ruf[i:i + len(s)] += s * .50
    echo = np.zeros_like(ruf)
    for spaet, staerke in ((.62, .16), (1.18, .09), (1.9, .045)):
        d = int(spaet * RATE); echo[d:] += band(ruf, 300, 3200)[:-d] * staerke
    ganz = spur + ruf + luft(ruf, 2.6, 4, 4200) * .22 + echo
    ganz = np.tanh(ganz * 1.15) / 1.15
    spitze = np.abs(ganz).max()
    ganz *= min(1.0, .86 / spitze)
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((ganz * 32767).astype(np.int16).tobytes()); w.close()
    eff = lambda x: np.sqrt((x ** 2).mean())  # noqa: E731
    print("Satz %.2f bis %.2f s, laut %.3f; Schrei %.3f; Spitze %.2f" % (STIMME, STIMME + len(a) / RATE, eff(ganz[int(.5 * RATE):int(3.5 * RATE)]), eff(ganz[int(6.05 * RATE):int(7.2 * RATE)]), spitze))
