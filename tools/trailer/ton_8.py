"""Trailer Nr. 8, die Fuchsmagierin im Spiegelmoor: Tonspur. 08.wav laeuft ungeschnitten ab SATZ ("Und die Goettin der Anmut raunt der
Fuchsmagierin zu: Vollkommenheit ist jedes Opfer wert."). Dazu das stille Moor, Tropfen, nackte Fuesse auf dem Steg, das Summen der Ritualkammer,
je Opfer ein glaesernes Aufhauchen mit einem Ziehen zu ihr hin, der angehaltene Atem und der helle Ton ihrer Augen. Alles gerechnet, keine Samples.

    python ton_8.py <ordner mit 08.wav> <zeiten.json> <ziel.wav> <laenge in s> [spektrogramm.png] [anschluss.wav]

zeiten.json (Schritte, Kamera, Tropfen) schreibt moor_ton_zeiten.gd aus der Szene selbst; nach Aenderungen am Gang der Leute neu messen. Zeiten = Bildzeiten, siehe moor_zeit.gd. Mit jeder
Laenge kommt derselbe Ton heraus: Der helle Ton laeuft ueber 12,0 s hinaus weiter (bis HELL_AUS), damit Nr. 9 ihn uebernehmen kann.
"""
import json, sys, wave
import numpy as np
from ton_5 import RATE, band, kurve, langsam, luft
from ton_5_6 import dazu, satz
from ton_7 import klang, rausch

GANZ = 16.0                                 # so lang wird immer gerechnet
# wie in moor_zeit.gd
SATZ, SATZ1, SATZ2 = 2.0, (2.08, 5.70), (6.30, 9.42)
OPFER, AUFLOESEN, FADEN = (5.9, 6.9, 7.9, 8.9), 1.1, 1.3
LEUCHTEN, BLAU = (9.95, 10.55), (11.3, 11.95)
STILL = 9.5                                 # alles haelt den Atem an
HELL_AUS = (13.2, 15.6)                     # nach dieser Einstellung verklingt der helle Ton, wenn Nr. 9 nichts anderes will
ZWEITER = 1.50                              # der zweite Satzteil ist leiser gesprochen
# Tonart d-Moll. Jedes Ziehen gleitet zum Ton des naechsten Opfers hinauf, das letzte zur Quinte des hellen Tons.
D2, A2, D3, F3, A3 = 73.42, 110.0, 146.83, 174.61, 220.0
STUFEN = (587.33, 659.26, 698.46, 783.99, 880.0)
HELL = 1174.66
TROPFEN = (5, 7, 8, 11)                     # diese Tropfen aus moor.gd hoert man
VOGEL = .62
BLENDE = .42                                # wie das Ausblenden in ton_7.py
PEGEL_DUNST, PEGEL_MOOR, PEGEL_SCHRITT, PEGEL_SUMMEN, PEGEL_OPFER, PEGEL_HELL = 1.0, .011, .10, .030, .045, .062


def dunst(t):
    """Der leise Dunst vom Ende der Lamia (gleiche Rauschbaender wie in ton_7.py), er reisst auf und gibt die Stille frei."""
    r = np.random.default_rng(801); n = len(t)
    a = rausch(r, n, 250, 1500) * .012 + rausch(r, n, 1500, 5000) * .006 + rausch(r, n, 90, 900) * .008
    zieht = rausch(r, n, 500, 2600) * .010 * np.exp(-((t - .95) / .42) ** 2)          # ein Hauch, als er aufgeht
    return a * (1 + .25 * langsam(r, n, 1.2)) * kurve(t, (0, 1), (.7, .9), (1.7, .30), (3, .20), (STILL, .20), (GANZ, .20)) + zieht


def moorton(t):
    """Tiefer, weicher Grundton des Moors: zwei fast gleiche Toene und ein dunkles Atmen."""
    r = np.random.default_rng(802); n = len(t)
    a = sum(np.sin(2 * np.pi * f * t + p) * g for f, g, p in ((D2, 1, 0), (D2 + .31, .8, 1), (D2 * 2 + .2, .42, 2), (A2 + .15, .40, 3), (D2 * 3, .13, 4)))
    return (a + rausch(r, n, 60, 210) * .55 * (1 + .5 * langsam(r, n, .7))) * kurve(t, (0, .1), (1.4, 1), (3, .9), (7, .8), (GANZ, .8))


def tropfen(r, gross):
    """Ein Tropfen faellt in den stillen Teich: die Blase klingt hell nach oben weg."""
    n = int(.35 * RATE); u = np.arange(n) / RATE; f = r.uniform(640, 900) / gross ** .5
    v = np.clip(u - .018, 0, None)
    a = np.sin(2 * np.pi * np.cumsum(f * (1 + 6.5 * v)) / RATE) * np.exp(-v * 30) * np.clip(v / .004, 0, 1)
    return a + band(r.normal(size=n), 900, 4200) * np.exp(-u * 210) * np.clip(u / .0015, 0, 1) * .16


def brachvogel(r):
    """Ein Grosser Brachvogel, weit weg: zwei klagende, hochgezogene Pfiffe."""
    teile = []
    for d, von, bis, laut in ((.36, 1010, 1420, .8), (.42, 1040, 1590, 1.0)):
        u = np.arange(int(d * RATE)) / (d * RATE)
        ph = 2 * np.pi * np.cumsum(von + (bis - von) * np.clip((u - .35) / .5, 0, 1) ** 1.6 - 120 * np.clip((u - .9) / .1, 0, 1)) / RATE
        teile += [(np.sin(ph) + .10 * np.sin(2 * ph)) * np.sin(np.pi * u) ** .9 * laut * (1 + .06 * langsam(r, len(u), 40)), np.zeros(int(.13 * RATE))]
    return np.concatenate(teile)


def schritt(r, holz):
    """Nackter Fuss, ruhig aufgesetzt: Ferse und Ballen, darunter gibt die Bohle dumpf nach."""
    a = np.zeros(int(.42 * RATE)); schwer = r.uniform(.8, 1.15)
    for z, laut in ((0, 1.0), (r.uniform(.075, .115), r.uniform(.35, .55))):
        n = int(.16 * RATE); u = np.arange(n) / RATE; an = np.sin(np.pi / 2 * np.clip(u / .006, 0, 1)) ** 2
        haut = rausch(r, n, 260, 1500) * np.exp(-u * 75) * .30 + rausch(r, n, 1500, 4200) * np.exp(-u * 120) * .045
        dazu(a, (haut + rausch(r, n, 70, 260) * np.exp(-u * 42) * .45) * an * laut * schwer, z)
        if holz:
            bohle = klang(r, np.array((124, 251, 437, 702)) * r.uniform(.84, 1.22), 27, .28); w = np.arange(len(bohle)) / RATE
            dazu(a, bohle * np.clip(w / .004, 0, 1) * .62 * laut * schwer, z + .002)
    return a


def schritte(zeiten, n):
    """Alle Maenner auf dem Steg, jeder nach seinem eigenen Gang; nah an der Kamera hoert man sie, fern kaum."""
    r = np.random.default_rng(804); a = np.zeros(n); k = np.array(zeiten["kamera"]); laut = []
    for z, mann, _, x, y, tief in zeiten["schritte"]:
        weg = np.linalg.norm([np.interp(z, k[:, 0], k[:, 1 + i]) - o for i, o in enumerate((x, y, tief))])
        g = (3.4 / max(weg, 3.0)) ** 1.7 * r.uniform(.7, 1.1)
        s = schritt(np.random.default_rng([804, int(mann), int(round(z * 1000))]), tief > 5.6)
        dazu(a, band(s, 40, 9000 / (1 + weg / 6)) * g, max(0, z - .012)); laut.append((z, g, tief))
    return a, laut


def knarren(r, lang):
    """Eine Bohle gibt langsam nach: tiefes, zoegerndes Knarren."""
    a = np.zeros(int((lang + .2) * RATE)); z = 0.0; toene = np.array((212, 498, 905, 1480)) * r.uniform(.92, 1.08)
    while z < lang:
        dazu(a, klang(r, toene, 62, .09) * np.sin(np.pi * (.06 + .9 * z / lang)) * r.uniform(.5, 1), z)
        z += r.uniform(.75, 1.25) / (19 + 24 * np.sin(np.pi * z / lang))
    return a


def summen(t):
    """Die Ritualkammer: tiefer Akkord, jeder Ton doppelt und leicht verstimmt, waechst bis STILL und stockt."""
    r = np.random.default_rng(805); a = np.zeros(len(t))
    for i, (f, schwebt, g) in enumerate(((D2, .42, 1.0), (A2, .63, .85), (D3, .55, .70), (F3, .81, .26), (A3, .94, .40), (D3 * 2, 1.13, .22), (A3 * 2, 1.4, .09))):
        spaet = kurve(t, (2.4 + i * .55, 0), (5.2 + i * .6, 1))                          # die hoeheren Toene kommen spaeter dazu
        a += (np.sin(2 * np.pi * (f - schwebt / 2) * t + i) + .85 * np.sin(2 * np.pi * (f + schwebt / 2) * t + 2.3 * i)) * g * spaet * (1 + .15 * langsam(r, len(t), .6))
    return a * kurve(t, (2.4, 0), (4, .36), (6, .56), (8, .75), (STILL, 1), (GANZ, 1))


def opfer(k):
    """Einer wird zu Licht: glaesernes Aufhauchen, danach zieht sein Licht zu ihr. Rueckgabe: (Aufhauchen, Ziehen ab AUFLOESEN)."""
    r = np.random.default_rng(810 + k); f, hin = STUFEN[k], STUFEN[k + 1]
    n = int(3.2 * RATE); t = np.arange(n) / RATE
    kommt = np.sin(np.pi / 2 * np.clip(t / .34, 0, 1)) ** 2
    glas = sum(np.sin(2 * np.pi * f * m * (1 + v) * t + p) * g * np.exp(-np.clip(t - .34, 0, None) * d) for m, v, g, d, p in (
        (1, 0, 1, 1.9, 0), (1, .0011, .7, 2.0, 1), (2, .0004, .24, 2.6, 2), (2.756, 0, .15, 3.4, 3), (5.404, 0, .045, 5.0, 4)))
    hauch = (rausch(r, n, 1300, 4200) * .28 + rausch(r, n, 3800, 9500) * .22) * np.sin(np.pi * np.clip(t / 1.15, 0, 1)) ** 2 * (1 + .3 * langsam(r, n, 9))
    a = (glas * .8 + hauch) * kommt * np.clip((3.2 - t) / .8, 0, 1)
    for _ in range(12):                      # Lichtkoerner loesen sich
        z = r.uniform(.25, 1.25); m = int(.30 * RATE); u = np.arange(m) / RATE
        dazu(a, np.sin(2 * np.pi * f * r.choice((3, 4, 4.5, 6)) * r.uniform(.997, 1.003) * u) * np.exp(-u * 17) * np.clip(u / .006, 0, 1) * r.uniform(.02, .075), z)
    m = int((FADEN + .5) * RATE); u = np.arange(m) / RATE; v = np.clip(u / FADEN, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * (hin / f) ** (v * v * (3 - 2 * v)) * (1 + .0022 * np.sin(2 * np.pi * 5.1 * u) * v)) / RATE
    huelle = np.sin(np.pi / 2 * np.clip(u / .5, 0, 1)) ** 2 * (.45 + .55 * v) * np.cos(np.pi / 2 * np.clip((u - FADEN + .12) / .6, 0, 1)) ** 2
    faden = (np.sin(ph) + .32 * np.sin(2 * ph + 1) + .10 * np.sin(3 * ph)) * huelle * .55
    return a, faden + rausch(r, m, 2400, 5200) * huelle * .07


def heller_ton(t):
    """Ihre Augen: ein reiner Ton wie eine angestrichene Schale, blueht mit dem Leuchten auf, haelt und schwillt bis ueber das Ende hinaus.
    Haengt nur an t, Nr. 9 kann ihn mit derselben Phase weiterfuehren."""
    auf = np.sin(np.pi / 2 * np.clip((t - LEUCHTEN[0]) / (LEUCHTEN[1] - LEUCHTEN[0] + .1), 0, 1)) ** 2
    a = np.zeros(len(t))
    for f, g, schwebt, ab in ((HELL, 1.0, .55, 0), (HELL / 2, .62, .32, .1), (STUFEN[4], .20, .7, .5), (HELL * 2, .085, 1.1, .15), (HELL * 2.756, .035, 1.6, .05), (HELL / 4, .30, .25, .6), (HELL / 8, .28, .2, .7)):
        kommt = np.sin(np.pi / 2 * np.clip((t - LEUCHTEN[0] - ab) / .8, 0, 1)) ** 2
        a += g * kommt * (np.sin(2 * np.pi * f * (t - 10)) + .45 * np.sin(2 * np.pi * (f + schwebt) * (t - 10) + f)) / 1.45
    u = np.clip(t - LEUCHTEN[0] - .05, 0, None)
    a += np.sin(2 * np.pi * HELL * 2.756 * u) * np.exp(-u * 4.5) * np.clip(u / .05, 0, 1) * .10                     # feiner Anschlag am Rand der Schale
    glanz = rausch(np.random.default_rng(820), len(t), 5000, 11000) * .05 * kurve(t, (10.4, 0), (BLAU[0], .4), (BLAU[1], 1), (GANZ, 1))
    return (a * auf + glanz) * kurve(t, (9.9, .75), (10.6, .80), (11.2, .98), (12.0, 1.5), (HELL_AUS[0], 1.5), (HELL_AUS[1], 0))


def szene(quelle, zeiten):
    """Alles ueber GANZ Sekunden: (Stimme, Geraeusche, heller Ton, Einzelspuren zum Messen)."""
    n = int(GANZ * RATE); t = np.arange(n) / RATE; r = np.random.default_rng(800)
    stimme = np.zeros(n)
    w = wave.open(quelle + "/08.wav"); roh = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0; rate = w.getframerate()
    vorn = max(0, np.nonzero(np.abs(roh) > .01)[0][0] - 200) / rate                       # satz() schneidet die Stille vorn weg: hier wieder dazu
    a = satz(quelle + "/08.wav"); u = np.arange(len(a)) / RATE
    a *= np.clip(u / .004, 0, 1) * np.clip((u[-1] - u) / .02, 0, 1) * kurve(u + vorn + SATZ, (SATZ1[1] + .1, 1), (SATZ2[0] - .1, ZWEITER))
    dazu(stimme, a, SATZ + vorn)
    spur = {"Dunst": dunst(t) * PEGEL_DUNST, "Moorton": moorton(t) * PEGEL_MOOR, "Summen": summen(t) * PEGEL_SUMMEN / 2}
    k = np.array(zeiten["kamera"]); nass = np.zeros(n)
    for i in TROPFEN:
        z, x, tief, gross = zeiten["tropfen"][i]
        weg = np.hypot(np.interp(z, k[:, 0], k[:, 1]) - x, np.interp(z, k[:, 0], k[:, 3]) - tief)
        dazu(nass, tropfen(r, gross) * (.030 + .20 / (3 + weg)) * gross ** .5, z)
    dazu(nass, tropfen(r, .8) * .034, 5.74)                                               # einer noch in der Pause zwischen den Satzteilen
    spur["Tropfen"] = nass + luft(nass, 2.4, 830, 4200) * .55
    ruf = np.zeros(n); dazu(ruf, brachvogel(r), VOGEL)
    spur["Vogel"] = band(ruf, 500, 2300) * .0045 + luft(ruf, 2.2, 831, 2600) * .010
    geht, liste = schritte(zeiten, n)
    geht *= PEGEL_SCHRITT * kurve(t, (0, .25), (.9, .8), (1.6, 1), (5.8, .9), (6.6, .55), (GANZ, .55))
    spur["Schritte"] = geht + luft(geht, 1.0, 832, 2200) * .14
    holz = np.zeros(n)
    for z, lang, laut in ((1.18, .52, 1.0), (5.72, .30, .35)):
        nah = [s for s in liste if abs(s[0] - z) < .3 and s[2] > 5.6]                     # die Bohle knarrt unter dem naechsten Mann
        dazu(holz, knarren(r, lang) * .030 * laut, max(nah, key=lambda s: s[1])[0] if nah else z)
    spur["Knarren"] = holz + luft(holz, 1.0, 833, 2200) * .2
    glas, faeden = np.zeros(n), np.zeros(n)
    for i, z in enumerate(OPFER):
        a, b = opfer(i)
        dazu(glas, a * (1.55, 1.15, 1.10, 1.0)[i], z); dazu(faeden, b, z + AUFLOESEN)
    spur["Opfer"] = (glas + luft(glas, 2.2, 834, 6000) * .5) * PEGEL_OPFER
    faeden = (faeden + luft(faeden, 1.8, 835, 6000) * .45) * PEGEL_OPFER * .75
    # Solange sie spricht, treten die Geraeusche zurueck; bei STILL haelt alles den Atem an.
    weicht = np.ones(n)
    for (a, b), tief in ((SATZ1, .45), ((SATZ2[0] - .08, SATZ2[1]), .70)):                                     # im zweiten Satz ist mehr los und sie spricht leiser
        weicht *= 1 - tief * np.clip(np.minimum((t - a + .22) / .25, (b + .24 - t) / .26), 0, 1)
    atem = kurve(t, (STILL - .10, 1), (STILL + .02, .55), (STILL + .18, .10), (LEUCHTEN[0], .05), (10.6, .16), (12, .30), (GANZ, .30))
    laeuft = kurve(t, (STILL - .3, 1), (STILL + .1, 0))                                   # auch die Schritte sind dann nicht mehr da
    for name in spur:
        spur[name] = spur[name] * weicht * (laeuft if name in ("Schritte", "Knarren") else atem)
    spur["Ziehen"] = faeden * weicht * kurve(t, (STILL - .10, 1), (STILL + .15, .06), (LEUCHTEN[0], .05), (10.5, .7), (GANZ, .7))
    hell = heller_ton(t) * PEGEL_HELL
    spur["Heller Ton"] = hell + luft(hell, 2.0, 836, 6500) * .30
    return stimme, spur


def anschluss():
    """Dunst ueber dem Schnitt von Nr. 7 zu Nr. 8 (von -BLENDE bis +BLENDE): fuellt auf, was beide dort ausblenden, sonst waere 0,3 s lang nichts."""
    n = int(2 * BLENDE * RATE); r = np.random.default_rng(840); u = np.abs(np.arange(n) / RATE / BLENDE - 1)
    a = rausch(r, n, 250, 1500) * .012 + rausch(r, n, 1500, 5000) * .006 + rausch(r, n, 90, 900) * .012
    return a * 1.4 * np.sqrt(1 - np.sin(np.pi / 2 * np.clip(u, 0, 1)) ** 4)


def schreiben(a, ziel):
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((a * 32767).astype(np.int16).tobytes()); w.close()


def bild(ganz, ziel):
    """Spektrogramm bis 12 kHz (Frequenz logarithmisch ab 40 Hz), darunter die Welle; Linien je Sekunde."""
    from PIL import Image, ImageDraw
    fenster, breit, hoch = 4096, 1500, 560
    f = np.geomspace(40, 12000, hoch)[::-1]; q = np.fft.rfftfreq(fenster, 1 / RATE); z = np.zeros((hoch, breit)); a = np.pad(ganz, fenster // 2)
    for i in range(breit):
        s = int(i / breit * len(ganz))
        z[:, i] = np.interp(f, q, 20 * np.log10(np.abs(np.fft.rfft(a[s:s + fenster] * np.hanning(fenster))) / fenster * 4 + 1e-9))
    v = np.clip((z + 110) / 90, 0, 1)
    b = Image.new("RGB", (breit, hoch + 160)); b.paste(Image.fromarray((np.stack([v ** .9, v ** 2, .25 * v + .5 * v ** 4], -1) * 255).astype(np.uint8)), (0, 0))
    d = ImageDraw.Draw(b)
    for i in range(breit):
        s = ganz[int(i / breit * len(ganz)):int((i + 1) / breit * len(ganz))]
        d.line((i, hoch + 80 - s.max() * 80, i, hoch + 80 - s.min() * 80), fill=(190, 150, 230))
    for s in range(int(len(ganz) / RATE) + 1):
        x = int(s * RATE / len(ganz) * breit); d.line((x, 0, x, hoch + 160), fill=(70, 70, 90)); d.text((x + 3, hoch + 2), str(s), fill="white")
    for h in (100, 300, 1000, 3000, 10000):
        d.text((2, int(np.argmin(np.abs(f - h))) - 6), str(h), fill="white")
    b.save(ziel)


if __name__ == "__main__":
    quelle, zeiten, ziel, dauer = sys.argv[1], json.load(open(sys.argv[2])), sys.argv[3], float(sys.argv[4])
    stimme, spur = szene(quelle, zeiten)
    laerm = sum(spur.values()); t = np.arange(len(laerm)) / RATE
    ganz = (stimme + laerm) * np.sin(np.pi / 2 * np.clip(t / BLENDE, 0, 1)) ** 2          # so lang wie die Blende am Ende von Nr. 7
    ganz = np.tanh(ganz * 1.15) / 1.15
    ganz *= min(1.0, .86 / np.abs(ganz).max())
    ganz = ganz[:int(round(dauer * RATE))]
    schreiben(ganz, ziel)
    db = lambda a, x, y: 20 * np.log10(np.sqrt((a[int(x * RATE):int(y * RATE)] ** 2).mean()) + 1e-9)  # noqa: E731
    print("Laenge %.2f s, Spitze %.2f, %d Schritte" % (len(ganz) / RATE, np.abs(ganz).max(), len(zeiten["schritte"])))
    for x, y in (SATZ1, SATZ2):
        print("  Stimme %.2f bis %.2f s: %.1f dB, %.1f dB ueber den Geraeuschen" % (x, y, db(stimme, x, y), db(stimme, x, y) - db(laerm, x, y)))
    print("%-11s" % "dB ab s" + " ".join("%4.1f" % x for x in np.arange(0, dauer, .5)))
    for name, a in [("Ganz", ganz), ("Stimme", stimme), ("Geraeusche", laerm)] + list(spur.items()):
        print("%-11s" % name + " ".join("%4.0f" % max(-99, db(a, x, x + .5)) for x in np.arange(0, dauer, .5)))
    if len(sys.argv) > 5:
        bild(ganz, sys.argv[5])
    if len(sys.argv) > 6:
        schreiben(anschluss(), sys.argv[6])
