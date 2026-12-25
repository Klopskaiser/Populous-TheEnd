"""Trailer Nr. 5 und Nr. 6 in einem Stueck: Tonspur. Satz und Schrei wie in ton_5.py, dazu ueber den Fabriken die erste Haelfte von 06.wav
("Die Goettin der Staerke lehrt die Drachenmaid:"); die zweite gehoert zum Fingerzeig und kommt im naechsten Teil.

    python ton_5_6.py <ordner mit 05.wav und 06.wav> <ziel.wav> <laenge in s>
"""
import sys, wave
import numpy as np
from ton_5 import RATE, STIMME, FLUESTERT, LAUTER, SCHREI, band, kurve, luft, schrei
from ton_bauen import lies, PEGEL

SECHS = 15.0 + 4.7                          # Beginn von 06.wav: Szene 6 faengt bei 15,0 s an
BIS = (2.80, 3.10)                          # Pause in 06.wav: letztes Wort bis 2,70 s, das naechste ab 3,24 s; dazwischen ausblenden


def satz(name):
    """Aufnahme auf den gemeinsamen Pegel und 48 kHz."""
    a, r = lies(name)
    st = np.sqrt((a[:len(a) // 1000 * 1000].reshape(-1, 1000) ** 2).mean(1))
    a = a * PEGEL / np.sqrt((st[st > st.max() * .2] ** 2).mean())
    return np.interp(np.arange(int(len(a) * RATE / r)) * r / RATE, np.arange(len(a)), a)


def dazu(spur, a, wann):
    i = int(wann * RATE); a = a[:max(0, len(spur) - i)]
    spur[i:i + len(a)] += a


if __name__ == "__main__":
    quelle, ziel, dauer = sys.argv[1], sys.argv[2], float(sys.argv[3])
    spur, ruf = np.zeros(int(round(dauer * RATE))), np.zeros(int(round(dauer * RATE)))
    a = satz(quelle + "/05.wav"); a *= kurve(np.arange(len(a)) / RATE, (FLUESTERT - .15, 1), (FLUESTERT + .15, LAUTER))
    dazu(spur, a, STIMME)
    b = satz(quelle + "/06.wav")[:int(BIS[1] * RATE)]; b *= kurve(np.arange(len(b)) / RATE, (BIS[0], 1), (BIS[1], 0))
    dazu(spur, b, SECHS)
    dazu(ruf, schrei() * .50, SCHREI)
    echo = np.zeros_like(ruf)
    for spaet, staerke in ((.62, .16), (1.18, .09), (1.9, .045)):
        d = int(spaet * RATE); echo[d:] += band(ruf, 300, 3200)[:-d] * staerke
    ganz = spur + ruf + luft(ruf, 2.6, 4, 4200) * .22 + echo
    ganz = np.tanh(ganz * 1.15) / 1.15
    ganz *= min(1.0, .86 / np.abs(ganz).max())
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((ganz * 32767).astype(np.int16).tobytes()); w.close()
    eff = lambda x, y: np.sqrt((ganz[int(x * RATE):int(y * RATE)] ** 2).mean())  # noqa: E731
    print("Laenge %.2f s; 05: %.2f bis %.2f (%.3f), Schrei %.3f, 06 erste Haelfte: %.2f bis %.2f (%.3f), Rest danach %.5f" % (
        len(ganz) / RATE, STIMME, STIMME + len(a) / RATE, eff(STIMME, 3.5), eff(SCHREI, SCHREI + 1.2), SECHS, SECHS + BIS[1], eff(SECHS, SECHS + 2.7), eff(SECHS + BIS[1] + .05, dauer)))
