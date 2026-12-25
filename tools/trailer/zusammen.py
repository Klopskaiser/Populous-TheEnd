"""Trailer: die fertigen Teile zu einem Film aneinanderhaengen.

    python zusammen.py <out/trailer> <ordner fuer die bilder> <ziel.wav>      danach: look_bauen.sh <ordner> <film.mp4> 3100 <ziel.wav>

TEILE = Ordner in out/trailer/roh, Tonspur in out/trailer/ton, Bilder. Die Bilder werden nur verknuepft (Ordner auf demselben Laufwerk), der Look
laeuft einmal ueber den ganzen Film. Zwischen Teil 1 und Nr. 5 ist ein harter Schnitt. Von Nr. 6 zu Nr. 7 liegt Schwarz (Bauch des Panzers, dann spuelt
eine Welle es weg): darunter verhallen die Maschinen dumpf, und die Brandung schwillt an, bis die Welle bricht (WELLE).
"""
import os, shutil, sys, wave
import numpy as np
from ton_5 import RATE, band, kurve, langsam, luft
from ton_5_6 import dazu

FPS = 24
TEILE = (("nr1_4_rohbilder", "rede", 1272), ("nr5_6_rohbilder", "harpie_maid", 951), ("nr7_rohbilder", "lamia", 480))
WELLE = 2                 # vor diesem Teil (Nummer in TEILE ab 0) schwillt die Brandung an


def lies(name):
    w = wave.open(name)
    assert (w.getnchannels(), w.getsampwidth(), w.getframerate()) == (1, 2, RATE), name
    return np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768


def anlauf():
    """Die Welle rollt heran: erst tiefes Ziehen, dann Zischen; 1,05 s vor dem Brechen bis 0,30 s danach."""
    r = np.random.default_rng(91); n = int(1.35 * RATE); t = np.arange(n) / RATE
    unten = band(r.normal(size=n), 45, 380); oben = band(r.normal(size=n), 500, 4200)
    unten, oben = (x / np.sqrt((x ** 2).mean()) for x in (unten, oben))
    a = unten * .085 * kurve(t, (0, 0), (.35, .22), (.75, .62), (1.05, 1), (1.35, 0)) + oben * .050 * kurve(t, (0, 0), (.45, .10), (.80, .42), (1.05, 1), (1.35, 0))
    return a * (1 + .25 * langsam(r, n, 6))


def hall(vorher):
    """Die Maschinen klingen nach, als waeren sie schon weit weg oder unter Wasser."""
    a = np.concatenate([vorher[-int(1.6 * RATE):], np.zeros(int(1.0 * RATE))])
    h = band(luft(a, 1.3, 12, 1400), 40, 420); t = np.arange(len(a)) / RATE - 1.6          # 0 = Teilgrenze
    return h * kurve(t, (-1.6, 0), (-.75, 0), (-.30, 1), (.15, .7), (.9, 0)) * .55


if __name__ == "__main__":
    trailer, ordner, ziel = sys.argv[1:4]
    os.makedirs(ordner, exist_ok=True)
    for alt in os.listdir(ordner):
        if alt.startswith(("roh_", "lage")):
            os.remove(os.path.join(ordner, alt))
    spur, stuecke, ab = np.zeros(sum(t[2] for t in TEILE) * RATE // FPS), [], 0
    for k, (bilder, ton, anzahl) in enumerate(TEILE):
        quelle = os.path.join(trailer, "roh", bilder)
        da = sorted(n for n in os.listdir(quelle) if n.startswith("roh_") and n.endswith(".png"))
        assert da == ["roh_%04d.png" % i for i in range(anzahl)], "%s: %d statt %d Bilder" % (bilder, len(da), anzahl)
        for i, name in enumerate(da):
            os.link(os.path.join(quelle, name), os.path.join(ordner, "roh_%04d.png" % (ab + i)))
        if os.path.exists(os.path.join(quelle, "lage.json")):       # Sonnenstand, zaehlt ab Bild 0
            assert ab == 0, "lage.json gibt es bisher nur im ersten Teil"
            shutil.copy(os.path.join(quelle, "lage.json"), ordner)
        a = lies(os.path.join(trailer, "ton", ton + ".wav"))
        assert abs(len(a) - anzahl * RATE // FPS) <= 1, "%s: %.3f s Ton, %.3f s Bild" % (ton, len(a) / RATE, anzahl / FPS)
        dazu(spur, a, ab / FPS)
        if k == WELLE:
            dazu(spur, anlauf(), ab / FPS - 1.05); dazu(spur, hall(stuecke[-1]), ab / FPS - 1.6)
        print("%-18s ab Bild %4d = %6.3f s" % (bilder, ab, ab / FPS))
        stuecke.append(a); ab += anzahl
    spitze = np.abs(spur).max()
    spur *= min(1.0, .90 / spitze)
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((spur * 32767).astype(np.int16).tobytes()); w.close()
    print("%d Bilder, %.3f s, Spitze %.2f" % (ab, ab / FPS, spitze))
