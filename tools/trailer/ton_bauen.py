"""Trailer Teil 1: aus den Aufnahmen des Nutzers die Tonspur und die Maulbewegung der Werwoelfin.

    python ton_bauen.py <ordner mit 01.wav .. 04b.wav> <ziel>     -> rede.wav (ganzer Clip, 48 kHz), rede.json (Maul je Bild, ab START)

Das Maul folgt dem Ton: Lautstaerke = Kiefer, Zischlaute und helle Vokale = Lefzen. Es geht dem Ton ein Bild voraus.
"""
import json, sys, wave
import numpy as np

FPS, START, DAUER = 24, 28.0, 53.0          # Beginn der Rede-Einstellung und Laenge des Clips (s)
# Aufnahme und wann sie anfaengt (s im Clip). Vor START spricht sie aus dem Off, danach sieht man sie.
SAETZE = (("01", 3.0), ("02", 17.0), ("03", 30.0), ("04a", 37.0), ("04b", 46.0))
PEGEL = .15                                 # alle Saetze gleich laut (Mittel der lauten Stellen)
RAUM = ((28.0, .35), (37.0, 1.0))           # im Dorf kommt der Widerhall vom Berg dazu


def lies(name):
    w = wave.open(name); a = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0
    laut = np.nonzero(np.abs(a) > .01)[0]
    return a[max(0, laut[0] - 200):laut[-1] + 1200], w.getframerate()


def glatt(a, auf, zu):
    """Folgt schnell nach oben und etwas traeger nach unten."""
    b = np.zeros_like(a)
    for i in range(1, len(a)):
        b[i] = b[i - 1] + (a[i] - b[i - 1]) * (auf if a[i] > b[i - 1] else zu)
    return b


if __name__ == "__main__":
    quelle, ordner = sys.argv[1:3]
    rate = 48000
    spur = np.zeros(int(DAUER * rate))
    fein = 4                                # Messpunkte je Bild
    n = int((DAUER - START) * FPS * fein)
    laut, zisch = np.zeros(n), np.zeros(n)
    saetze = []
    for name, t0 in SAETZE:
        a, r = lies("%s/%s.wav" % (quelle, name))
        stuecke = np.sqrt((a[:len(a) // 1000 * 1000].reshape(-1, 1000) ** 2).mean(1))
        a = a * PEGEL / np.sqrt((stuecke[stuecke > stuecke.max() * .2] ** 2).mean())
        lang = np.interp(np.arange(int(len(a) * rate / r)) * r / rate, np.arange(len(a)), a)
        i = int(t0 * rate); spur[i:i + len(lang)] += lang[:len(spur) - i]
        if t0 < START:
            continue
        saetze.append([t0, round(t0 + len(a) / r, 2)])
        fenster = int(r * .040)
        f = np.fft.rfftfreq(fenster, 1 / r)
        werte = []
        for m in range(int(len(a) / r * FPS * fein) + 1):
            c = int(m * r / (FPS * fein))
            s = np.zeros(fenster); q = a[max(0, c - fenster // 2):c + fenster // 2]; s[:len(q)] = q
            p = np.abs(np.fft.rfft(s * np.hanning(fenster))) ** 2
            werte.append((np.sqrt(p[(f > 90) & (f < 2600)].sum()), np.sqrt(p[f > 3000].sum()), np.sqrt(p[(f > 1500) & (f < 2600)].sum())))
        w = np.array(werte); w /= np.percentile(w[:, 0], 92)
        j = int((t0 - START) * FPS * fein) - fein
        laut[j:j + len(w)] = w[:, 0]; zisch[j:j + len(w)] = np.clip(w[:, 1] * 2.2 + w[:, 2] * .9, 0, 1)
    offen = glatt(np.clip(laut, 0, 1.1) ** 1.2, .60, .42)
    lefze = glatt(np.clip(zisch, 0, 1), .45, .22)
    bilder = [[round(float(offen[i * fein:(i + 1) * fein].mean()), 3), round(float(lefze[i * fein:(i + 1) * fein].mean()), 3)] for i in range(n // fein)]
    json.dump({"start": START, "fps": FPS, "saetze": saetze, "maul": bilder}, open(ordner + "/rede.json", "w"))
    # Ein wenig Raum: leise, spaete Wiederholungen vom Berg.
    raum = np.interp(np.arange(len(spur)) / rate, [p[0] for p in RAUM], [p[1] for p in RAUM]) * (np.arange(len(spur)) / rate >= START)
    hall = spur.copy()
    for spaet, staerke in ((.043, .16), (.071, .11), (.31, .07), (.52, .035)):
        d = int(spaet * rate); hall[d:] += (spur * raum)[:-d] * staerke
    hall *= .82 / np.abs(hall).max()
    w = wave.open(ordner + "/rede.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    w.writeframes((hall * 32767).astype(np.int16).tobytes()); w.close()
    print("Saetze", saetze, "Maul", len(bilder), "Bilder, weitestes", max(b[0] for b in bilder))
    print("".join(" .:-=+*#%@"[min(9, int(b[0] * 8.5))] for b in bilder))
