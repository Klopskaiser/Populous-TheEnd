"""Trailer Nr. 5 und Nr. 6 in einem Stueck: Tonspur. Satz und Schrei wie in ton_5.py. Ueber der Unterschrift und dem Blick zurueck die erste
Haelfte von 06.wav ("Die Goettin der Staerke lehrt die Drachenmaid:"), dann ihr Feueratem, der Aufschlag des Spaehers, zum Fingerzeig die
zweite Haelfte und darunter die anrollenden Dampfpanzer. Geraeusche sind gerechnet, keine Samples.

    python ton_5_6.py <ordner mit 05.wav und 06.wav> <ziel.wav> <laenge in s>
"""
import sys, wave
import numpy as np
from ton_5 import RATE, STIMME, FLUESTERT, LAUTER, SCHREI, band, kurve, langsam, luft, schrei
from ton_bauen import lies, PEGEL

# Szene 6 faengt bei 15,0 s an; die Zeiten dahinter sind ihre Bildzeiten.
SECHS = 15.0 + 13.7                         # Beginn von 06.wav
BIS = (2.80, 3.10)                          # Pause in 06.wav: letztes Wort bis 2,70 s, das naechste ab 3,24 s; dazwischen ausblenden
ZWEI = 3.22                                 # hier faengt in 06.wav die zweite Haelfte an
FINGER = 15.0 + 18.375                      # Fingerzeig (einheiten/film_drachenmaid.py): die zweite Haelfte
FEUER = (15.0 + 16.4, 15.0 + 17.7)          # wie atem.gd
AUFSCHLAG = 15.0 + 17.62
LEERLAUF = 15.0 + 17.9                      # die Kolonne steht unter Dampf
PANZER = (15.0 + 18.775, 15.0 + 23.325, 15.0 + 23.975)  # fahren an, sind an der Kamera, Schwarz (kolonne.gd)


def satz(name):
    """Aufnahme auf den gemeinsamen Pegel und 48 kHz."""
    a, r = lies(name)
    st = np.sqrt((a[:len(a) // 1000 * 1000].reshape(-1, 1000) ** 2).mean(1))
    a = a * PEGEL / np.sqrt((st[st > st.max() * .2] ** 2).mean())
    return np.interp(np.arange(int(len(a) * RATE / r)) * r / RATE, np.arange(len(a)), a)


def fauchen():
    """Feueratem: tiefes Tosen, Flattern und Zischen, kommt schnell und reisst ab."""
    r = np.random.default_rng(3); n = int((FEUER[1] - FEUER[0] + 1.1) * RATE); t = np.arange(n) / RATE; ende = FEUER[1] - FEUER[0]
    a = band(r.normal(size=n), 45, 260) * 2.6 + band(r.normal(size=n), 260, 1100) * .9 * (1 + .5 * langsam(r, n, 34)) + band(r.normal(size=n), 1500, 6000) * .30
    a *= (1 + .35 * langsam(r, n, 17)) * kurve(t, (0, 0), (.07, .8), (.35, 1), (ende - .15, .9), (ende + .15, .22), (ende + 1.1, 0))
    kehle = np.sin(2 * np.pi * np.cumsum(92 + 26 * kurve(t, (0, 1), (.4, .3), (ende, 0)) + 9 * langsam(r, n, 40)) / RATE)      # Grollen in der Kehle
    return np.tanh((a + .5 * np.sign(kehle) * np.abs(kehle) ** .6 * kurve(t, (0, 0), (.05, 1), (ende - .1, .7), (ende + .1, 0))) * .8)


def aufschlag():
    r = np.random.default_rng(5); n = int(.9 * RATE); t = np.arange(n) / RATE
    return np.sin(2 * np.pi * np.cumsum(48 + 60 * np.exp(-t * 30)) / RATE) * np.exp(-t * 11) + band(r.normal(size=n), 150, 1800) * np.exp(-t * 38) * 1.3 + band(r.normal(size=n), 800, 5000) * np.exp(-((t - .16) / .05) ** 2) * .14


def kolonne(dauer):
    """Mehrere Dampfmaschinen: Stoesse aus den Schloten, Rumpeln der Raeder auf dem Pflaster, Eisen; schwillt bis zum Schwarz an.
    Bis der Satz zu Ende ist, bleiben sie unter der Stimme."""
    r = np.random.default_rng(11); n = int(dauer * RATE); t = np.arange(n) / RATE
    ab = lambda x: x - LEERLAUF  # noqa: E731
    nah = kurve(t, (0, 0), (.5, .05), (ab(PANZER[0]), .06), (ab(FINGER + 1.95), .15), (ab(PANZER[1] - 1.2), .42), (ab(PANZER[1]), 1.0), (ab(PANZER[2]), .9), (dauer - .35, .22), (dauer, 0))
    a = band(r.normal(size=n), 28, 120) * 2.2 * (1 + .4 * langsam(r, n, 11)) + band(r.normal(size=n), 120, 700) * .28 * (1 + .8 * langsam(r, n, 23))
    for k, (takt, laut, hell) in enumerate(((.36, 1.0, 1500), (.43, .7, 1000), (.51, .5, 800))):
        z = .05 + k * .11
        while z < dauer - .3:
            m = int(.30 * RATE); u = np.arange(m) / RATE; i = int(z * RATE)
            a[i:i + m] += (band(r.normal(size=m), 90, hell) * 2.6 * laut * np.exp(-u * 15) * np.clip(u / .012, 0, 1))[:n - i]
            if k == 0 and int(z / takt) % 2:                # Pleuel und Bolzen
                a[i:i + m] += (sum(np.sin(2 * np.pi * f * u) for f in (610, 1430, 2270)) * .10 * np.exp(-u * 40))[:n - i]
            z += takt * (1.35 - .35 * min(1, max(0, z - ab(PANZER[0])) / 1.6))      # sie kommen erst auf Touren
    return np.tanh(a * nah * .75)


def dazu(spur, a, wann):
    i = int(wann * RATE); a = a[:max(0, len(spur) - i)]
    spur[i:i + len(a)] += a


if __name__ == "__main__":
    quelle, ziel, dauer = sys.argv[1], sys.argv[2], float(sys.argv[3])
    spur, ruf = np.zeros(int(round(dauer * RATE))), np.zeros(int(round(dauer * RATE)))
    a = satz(quelle + "/05.wav"); a *= kurve(np.arange(len(a)) / RATE, (FLUESTERT - .15, 1), (FLUESTERT + .15, LAUTER))
    dazu(spur, a, STIMME)
    ganz6 = satz(quelle + "/06.wav"); zwei = ganz6[int(ZWEI * RATE):].copy(); zwei[:480] *= np.linspace(0, 1, 480); zwei *= 1.2
    b = ganz6[:int(BIS[1] * RATE)]; b *= kurve(np.arange(len(b)) / RATE, (BIS[0], 1), (BIS[1], 0))
    dazu(spur, b, SECHS); dazu(spur, zwei, FINGER)
    laerm = np.zeros_like(spur)
    dazu(laerm, fauchen() * .66, FEUER[0]); dazu(laerm, aufschlag() * .75, AUFSCHLAG); dazu(laerm, kolonne(dauer - LEERLAUF) * 1.15, LEERLAUF)
    dazu(ruf, schrei() * .50, SCHREI)
    echo = np.zeros_like(ruf)
    for spaet, staerke in ((.62, .16), (1.18, .09), (1.9, .045)):
        d = int(spaet * RATE); echo[d:] += band(ruf, 300, 3200)[:-d] * staerke
    ganz = spur + laerm + luft(laerm, 1.6, 6, 2500) * .10 + ruf + luft(ruf, 2.6, 4, 4200) * .22 + echo
    ganz = np.tanh(ganz * 1.15) / 1.15
    ganz *= min(1.0, .86 / np.abs(ganz).max())
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((ganz * 32767).astype(np.int16).tobytes()); w.close()
    eff = lambda x, y: np.sqrt((ganz[int(x * RATE):int(y * RATE)] ** 2).mean())  # noqa: E731
    print("Laenge %.2f s, Spitze %.2f" % (len(ganz) / RATE, np.abs(ganz).max()))
    for name, x, y in (("05", STIMME, 3.5), ("Schrei", SCHREI, SCHREI + 1.2), ("06 erste Haelfte", SECHS, SECHS + 2.7), ("Feuer", *FEUER), ("06 zweite Haelfte", FINGER, FINGER + len(zwei) / RATE - .1), ("Panzer an der Kamera", PANZER[1] - .4, PANZER[2])):
        print("  %-22s %.2f bis %.2f s  %.3f" % (name, x, y, eff(x, y)))
    print("  Pause zwischen den Satzhaelften %.2f s" % (FINGER + .05 - SECHS - 2.70))
    i, j = int(FINGER * RATE), int((FINGER + 1.9) * RATE)
    print("  Stimme beim Fingerzeig %.1f dB ueber den Maschinen" % (20 * np.log10(np.sqrt((spur[i:j] ** 2).mean()) / np.sqrt((laerm[i:j] ** 2).mean()))))
