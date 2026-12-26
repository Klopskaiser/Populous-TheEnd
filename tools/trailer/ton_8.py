"""Trailer Nr. 8, die Fuchsmagierin im Spiegelmoor: Tonspur. 08.wav laeuft ungeschnitten ab SATZ ("Und die Goettin der Anmut raunt der
Fuchsmagierin zu: Vollkommenheit ist jedes Opfer wert."). Dazu das stille Moor beim Schwenk (Schilf, Tropfen, Brachvogel, Froesche), viele nackte Fuesse
auf dem Steg, Krieger mit Schild und Schwert und der Stoss, ihr Buch, das Summen des Schreins, je Opfer ein leises glaesernes Aufhauchen (alle zusammen
eine steigende Linie), der Strom als ein durchgehendes, glitzerndes Ziehen, der angehaltene Atem und der helle Ton ihrer Augen. Alles gerechnet.

    python ton_8.py <ordner mit 08.wav> <zeiten.json> <ziel.wav> <laenge in s> [spektrogramm.png] [anschluss.wav]

zeiten.json (Schritte, Krieger, Opfer, Blaetter, Kamera, Tropfen) schreibt moor_ton_zeiten.gd aus der Szene selbst; nach Aenderungen neu messen. Zeiten =
Bildzeiten, siehe moor_zeit.gd. Mit jeder Laenge kommt derselbe Ton heraus: Der helle Ton laeuft ueber das Bildende hinaus weiter (bis HELL_AUS), damit
Nr. 9 ihn uebernehmen kann.
"""
import json, sys, wave
import numpy as np
from ton_5 import RATE, band, kurve, langsam, luft
from ton_5_6 import dazu, satz
from ton_7 import klang, rausch

GANZ = 19.0                                 # so lang wird immer gerechnet
# wie in moor_zeit.gd
DAUER, SATZ, SATZ1, SATZ2 = 15.0, 4.0, (4.08, 7.70), (8.30, 11.42)
STOSS, BLATT, STROM, DURCH = 4.3, (5.6, 6.6), (6.5, 7.9), (7.9, 9.7, 11.4)
STILL = 11.5                                # die Lider sinken, alles haelt den Atem an
AUGEN, BLAU = (12.25, 12.80), (14.35, 14.92)
HELL_AUS = (16.2, 18.6)                     # nach dieser Einstellung verklingt der helle Ton, wenn Nr. 9 nichts anderes will
ZWEITER = 1.50                              # der zweite Satzteil ist leiser gesprochen
# wie in moor_krieger.gd: Stossgruppe, Treiber, der Krieger links; Zeit und Staerke, wenn sich Schild oder Schwert ruehrt
STOSSORT, TREIBER, LINKS = (1.65, 1.3, 10.05), (1.26, 1.2, 7.95), (-1.5, 1.2, 7.7)
EISEN = [(2.88, .9, STOSSORT), (3.72, .5, STOSSORT), (STOSS - .22, .8, STOSSORT), (5.12, .55, TREIBER), (5.62, .45, STOSSORT), (6.02, .6, STOSSORT), (6.64, .4, TREIBER), (8.24, .35, TREIBER), (9.59, .3, TREIBER)] \
    + [(1.72 + 1.7 * i, .55, LINKS) for i in range(6)]
GESTOSSEN = (STOSS, STOSS + 1.0)            # so lange stolpert er
# Tonart d-Moll. Die Opfer steigen von Stufe zu Stufe bis zum hellen Ton ihrer Augen; jedes Licht gleitet zur naechsten Stufe hinauf.
D2, A2, D3, F3, A3 = 73.42, 110.0, 146.83, 174.61, 220.0
STUFEN = (587.33, 659.26, 698.46, 783.99, 880.0, 1046.5, 1174.66)
HELL = 1174.66
TROPFEN = (6, 8, 9, 11)                     # diese Tropfen aus moor.gd hoert man
VOGEL, FROESCHE = 1.05, ((2.18, 0), (2.50, 0), (2.79, 1), (3.42, 0))
BLENDE = .42                                # wie das Ausblenden in ton_7.py
PEGEL_DUNST, PEGEL_MOOR, PEGEL_SCHRITT, PEGEL_SUMMEN, PEGEL_OPFER, PEGEL_HELL = 1.0, .010, .145, .022, .023, .062
PEGEL_SCHILF, PEGEL_EISEN, PEGEL_STOSS, PEGEL_BUCH, PEGEL_STROM, PEGEL_DURCH = .019, .050, .24, .042, .040, .032


def dunst(t):
    """Der leise Dunst vom Ende der Lamia (gleiche Rauschbaender wie in ton_7.py), er reisst auf und gibt die Stille frei."""
    r = np.random.default_rng(801); n = len(t)
    a = rausch(r, n, 250, 1500) * .012 + rausch(r, n, 1500, 5000) * .006 + rausch(r, n, 90, 900) * .008
    zieht = rausch(r, n, 500, 2600) * .010 * np.exp(-((t - .95) / .42) ** 2)          # ein Hauch, als er aufgeht
    return a * (1 + .25 * langsam(r, n, 1.2)) * kurve(t, (0, 1), (.7, .9), (1.7, .28), (3, .14), (STILL, .14), (GANZ, .14)) + zieht


def moorton(t):
    """Tiefer, weicher Grundton des Moors: zwei fast gleiche Toene und ein dunkles Atmen."""
    r = np.random.default_rng(802); n = len(t)
    a = sum(np.sin(2 * np.pi * f * t + p) * g for f, g, p in ((D2, 1, 0), (D2 + .31, .8, 1), (D2 * 2 + .2, .42, 2), (A2 + .15, .40, 3), (D2 * 3, .13, 4)))
    return (a + rausch(r, n, 60, 210) * .55 * (1 + .5 * langsam(r, n, .7))) * kurve(t, (0, .1), (1.4, 1), (5, .9), (9, .8), (GANZ, .8))


def schilf(t):
    """Wind in den Halmen: kommt und geht in langen Boeen, darin reiben einzelne trockene Blaetter."""
    r = np.random.default_rng(803); n = len(t)
    boe = kurve(t, (0, 0), (.9, .25), (1.7, .8), (2.4, .45), (3.3, 1), (4.2, .5), (5.5, .25), (GANZ, .25)) * (1 + .35 * langsam(r, n, 2.2))
    a = (rausch(r, n, 1400, 4200) * .55 + rausch(r, n, 3000, 8500) * .40) * boe * (1 + .30 * langsam(r, n, 11))
    for z in np.sort(r.uniform(.8, 5.5, 46)):
        m = int(r.uniform(.03, .09) * RATE); u = np.linspace(0, 1, m)
        dazu(a, rausch(r, m, 2200, 7000) * np.sin(np.pi * u) ** 2 * (1 + .8 * langsam(r, m, 160)) * r.uniform(.2, .9) * boe[int(z * RATE)], z)
    return a


def frosch(r, tief):
    """Ein Moorfrosch, weit weg: kurzes, weiches Glucksen aus wenigen Stoessen."""
    a = np.zeros(int(.34 * RATE)); f = 350 if tief else 430
    for i in range(5):
        u = np.arange(int(.05 * RATE)) / RATE
        dazu(a, sum(np.sin(2 * np.pi * f * m * u * (1 + 1.2 * u)) * g for m, g in ((1, 1), (2, .55), (3, .18))) * np.exp(-u * 75) * np.clip(u / .004, 0, 1) * np.sin(np.pi * (i + 1) / 6.5), i * r.uniform(.036, .044))
    return a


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


def schritt(r, grund, schwer=1.0):
    """Nackter Fuss, schwer aufgesetzt: Ferse und Ballen, darunter gibt die Bohle (0) dumpf nach; Stein (1) ist trocken, Gras (2) weich und nass."""
    a = np.zeros(int(.42 * RATE)); schwer *= r.uniform(.8, 1.15)
    for z, laut in ((0, 1.0), (r.uniform(.075, .115), r.uniform(.35, .55))):
        n = int(.16 * RATE); u = np.arange(n) / RATE; an = np.sin(np.pi / 2 * np.clip(u / .006, 0, 1)) ** 2
        haut = rausch(r, n, 260, 1500) * np.exp(-u * 75) * (.30, .34, .12)[grund] + rausch(r, n, 1500, 4200) * np.exp(-u * 120) * .045
        dazu(a, (haut + rausch(r, n, 70, 260) * np.exp(-u * 42) * .50) * an * laut * schwer, z)
        if grund == 0:
            bohle = klang(r, np.array((118, 236, 415, 680)) * r.uniform(.84, 1.22), 25, .28); w = np.arange(len(bohle)) / RATE
            dazu(a, bohle * np.clip(w / .004, 0, 1) * .66 * laut * schwer, z + .002)
        if grund == 2:
            dazu(a, rausch(r, n, 500, 2600) * np.sin(np.pi * np.clip(u / .15, 0, 1)) ** 2 * .10 * laut, z + .01)
    return a


def entfernung(zeiten, z, ort):
    """Meter von der Kamera zur Zeit z."""
    k = np.array(zeiten["kamera"])
    return np.linalg.norm([np.interp(z, k[:, 0], k[:, 1 + i]) - o for i, o in enumerate(ort)])


def schritte(zeiten, n):
    """Alle auf dem Steg, jeder nach seinem eigenen Gang; nah an der Kamera hoert man sie, fern kaum. Krieger treten schwerer auf, der Gestossene stolpert."""
    r = np.random.default_rng(804); a = np.zeros(n); laut = []
    for z, mann, _, x, y, tief, grund in zeiten["schritte"]:
        weg = entfernung(zeiten, z, (x, y, tief)); stolpert = GESTOSSEN[0] < z < GESTOSSEN[1] and x > .3 and 9.4 < tief < 10.4
        g = (3.4 / max(weg, 3.0)) ** 1.5 * r.uniform(.7, 1.1) * (1.9 if stolpert else 1)
        s = schritt(np.random.default_rng([804, int(mann), int(round(z * 1000))]), 0 if stolpert else int(grund), 1.4 if mann in zeiten["krieger"] else 1.0)
        dazu(a, band(s, 40, 9000 / (1 + weg / 6)) * g, max(0, z - .012)); laut.append((z, g, tief))
    return a, laut


def klirren(r, laut):
    """Schild und Schwert ruehren sich: Leder knarzt, der Beschlag schlaegt zwei-, dreimal leise an."""
    n = int(.7 * RATE); a = np.zeros(n); m = int(.24 * RATE); u = np.arange(m) / RATE
    dazu(a, rausch(r, m, 180, 900) * np.sin(np.pi * u / u[-1]) ** 2 * (.5 + .5 * np.sign(np.sin(2 * np.pi * (38 * u + 60 * u * u)))) * .30, 0)
    for z in np.cumsum(r.uniform(.045, .12, r.integers(2, 4))):
        w = np.arange(int(.45 * RATE)) / RATE; f = r.uniform(.93, 1.07)
        dazu(a, sum(np.sin(2 * np.pi * h * f * w + i) * np.exp(-w * d) * g for i, (h, d, g) in enumerate((
            (1310, 26, .35), (2790, 17, .55), (4130, 15, .50), (5870, 19, .32), (7620, 26, .18)))) * np.clip(w / .0012, 0, 1) * r.uniform(.4, 1), z)
    return a * laut


def stoss():
    """Der Schild trifft ihn in den Ruecken: dumpfer Schlag von Holz auf Leib, der Atem bleibt ihm weg; danach scharren die Fuesse, die Haende fangen ihn."""
    r = np.random.default_rng(807); a = np.zeros(int(1.6 * RATE)); n = int(.4 * RATE); t = np.arange(n) / RATE; an = np.sin(np.pi / 2 * np.clip(t / .004, 0, 1)) ** 2
    leib = np.sin(2 * np.pi * np.cumsum(66 + 70 * np.exp(-t * 34)) / RATE) * np.exp(-t * 15) + rausch(r, n, 60, 280) * np.exp(-t * 26) * .5
    dazu(a, (leib + klang(r, (182, 341, 527), 34, .4) * .42 + rausch(r, n, 500, 1900) * np.exp(-t * 60) * .10) * an, 0)
    m = int(.26 * RATE); u = np.linspace(0, 1, m)
    dazu(a, (rausch(r, m, 420, 900) + rausch(r, m, 1300, 2300) * .5) * u ** .3 * (1 - u) ** 1.6 * .10, .03)
    for z, lang, laut in ((.17, .13, .8), (.40, .16, 1), (.66, .20, .8)):
        m = int(lang * RATE); u = np.linspace(0, 1, m)
        dazu(a, rausch(r, m, 240, 1300) * np.sin(np.pi * u) ** 1.5 * (1 + .6 * langsam(r, m, 90)) * .085 * laut, z)
    for z, laut in ((.78, .40), (.85, .30)):
        dazu(a, schritt(r, 0) * laut, z)
    return a


def blatt(r, lang, hand):
    """Ein grosses Blatt Papier wird umgeschlagen: Rand loest sich, es rauscht durch die Luft und legt sich hin."""
    n = int((lang + .15) * RATE); u = np.arange(n) / RATE / lang
    streift = rausch(r, n, 900, 4200) * np.sin(np.pi * np.clip(u, 0, 1)) ** 1.5 * (.55 + .45 * langsam(r, n, 26)) * (.45 if hand else .8)
    loest = rausch(r, n, 1800, 7500) * np.exp(-((u - .10) / .06) ** 2) * (.6 + .6 * langsam(r, n, 120)) * (.9 if hand else .25)
    legt = rausch(r, n, 350, 2600) * np.exp(-((u - .93) / .035) ** 2) * .8
    return (streift + loest + legt) * np.clip(u / .02, 0, 1) * np.clip((u[-1] - u) / .05, 0, 1)


def buch(zeiten, t):
    """Sie schlaegt ein Blatt um; dann blaettert der Wind des Schreins das Buch auf, die Raender flattern."""
    r = np.random.default_rng(808); n = len(t); a = np.zeros(n); dazu(a, blatt(r, BLATT[1] - BLATT[0], True) * 1.1, BLATT[0])
    for ab, lang in zeiten["blaetter"]:
        dazu(a, blatt(r, lang * .8, False) * r.uniform(.35, .6), ab)
    schlag = np.clip(np.sin(2 * np.pi * np.cumsum(13.5 + 3.5 * langsam(r, n, 2.5)) / RATE), 0, 1) ** 2
    return a + rausch(r, n, 700, 4800) * schlag * .55 * kurve(t, (7.8, 0), (8.5, .8), (9.7, 1), (10.6, .7), (STILL, .3), (GANZ, 0))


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
        spaet = kurve(t, (3.8 + i * .5, 0), (6.4 + i * .55, 1))                          # die hoeheren Toene kommen spaeter dazu
        a += (np.sin(2 * np.pi * (f - schwebt / 2) * t + i) + .85 * np.sin(2 * np.pi * (f + schwebt / 2) * t + 2.3 * i)) * g * spaet * (1 + .15 * langsam(r, len(t), .6))
    return a * kurve(t, (3.8, 0), (5.2, .36), (7.4, .56), (DURCH[1], .9), (STILL, .7), (GANZ, .7))


def opfer(k):
    """Einer wird zu Licht: glaesernes Aufhauchen, sein Licht zieht in die Kugel und gleitet dabei zum Ton des naechsten hinauf."""
    r = np.random.default_rng(810 + k); f, hin = STUFEN[k], STUFEN[k + 1]
    n = int(2.6 * RATE); t = np.arange(n) / RATE
    kommt = np.sin(np.pi / 2 * np.clip(t / .30, 0, 1)) ** 2
    glas = sum(np.sin(2 * np.pi * f * m * (1 + v) * t + p) * g * np.exp(-np.clip(t - .30, 0, None) * d) for m, v, g, d, p in (
        (1, 0, 1, 2.6, 0), (1, .0011, .7, 2.7, 1), (2, .0004, .24, 3.2, 2), (2.756, 0, .15, 4.0, 3), (5.404, 0, .045, 5.5, 4)))
    hauch = (rausch(r, n, 1300, 4200) * .20 + rausch(r, n, 3800, 9500) * .22) * np.sin(np.pi * np.clip(t / 1.1, 0, 1)) ** 2 * (1 + .3 * langsam(r, n, 9))
    a = (glas * .7 + hauch) * kommt * np.clip((2.6 - t) / .8, 0, 1)
    m = int(1.7 * RATE); u = np.arange(m) / RATE; v = np.clip(u / 1.1, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * (hin / f) ** (v * v * (3 - 2 * v))) / RATE
    huelle = np.sin(np.pi / 2 * np.clip(u / .5, 0, 1)) ** 2 * np.cos(np.pi / 2 * np.clip((u - 1.0) / .7, 0, 1)) ** 2
    dazu(a, (np.sin(ph) + .25 * np.sin(2 * ph + 1)) * huelle * .45, .2)
    return a


def strom(t):
    """Der Manastrom: ein einziges, durchgehendes Ziehen. Es loest sich aus der Kugel, gleitet hinauf, trifft bei STROM[1] in ihr ein, haelt und schwillt mit dem
    Durchstroemen; darueber rieselt unaufhoerlich feines Glitzern."""
    r = np.random.default_rng(815); n = len(t); a = np.zeros(n)
    v = np.clip((t - STROM[0]) / (STROM[1] - STROM[0]), 0, 1); w = np.clip((t - DURCH[1]) / (DURCH[2] - DURCH[1]), 0, 1)
    f = D3 * 2 * 1.5 ** (v * v * (3 - 2 * v)) * (4 / 3) ** (w * w * (3 - 2 * w))               # d' - a' - d''
    ph = 2 * np.pi * np.cumsum(f * (1 + .0025 * np.sin(2 * np.pi * 5.2 * t))) / RATE
    kraft = kurve(t, (STROM[0] - .35, 0), (STROM[0] + .2, .35), (STROM[1], .85), (8.6, .75), (DURCH[1], 1), (10.6, .75), (DURCH[2], .40), (STILL + .1, .25), (GANZ, 0))
    perlt = 1 + .28 * np.sin(2 * np.pi * np.cumsum(7 + 2 * langsam(r, n, 1.5)) / RATE)
    for m, g in ((1, 1), (1.0035, .8), (2, .42), (2.007, .34), (3, .13), (4.01, .10)):
        a += np.sin(ph * m + 3 * m) * g * .42
    a = a * perlt + (rausch(r, n, 2600, 5200) * .16 + rausch(r, n, 5000, 11000) * .26) * (1 + .5 * langsam(r, n, 14)) * (.5 + .5 * np.sin(np.pi / 2 * v))
    z = STROM[0]
    while z < STILL:                         # Glitzern: Toene des Akkords, hoch ueber der Stimme
        m = int(.26 * RATE); u = np.arange(m) / RATE; hoch = r.choice((2349.3, 2793.8, 3520.0, 4698.6, 5587.7, 7040.0), p=(.08, .10, .22, .26, .20, .14))
        dazu(a, np.sin(2 * np.pi * hoch * r.uniform(.998, 1.002) * u) * np.exp(-u * r.uniform(16, 34)) * np.clip(u / .002, 0, 1) * r.uniform(.15, 1) ** 2 * 1.5, z)
        z += r.exponential(1 / np.interp(z, (STROM[0], STROM[1], DURCH[1], DURCH[2]), (12, 24, 32, 12)))
    return a * kraft


def durchstroemt(t):
    """Es kommt in ihr an: ein weicher, tiefer Stoss, sie zieht den Atem ein; der Akkord oeffnet sich mit ihrer Haltung und sinkt zurueck."""
    r = np.random.default_rng(816); n = len(t); u = np.clip(t - DURCH[0], 0, None)
    a = np.sin(2 * np.pi * D2 * u) * np.sin(np.pi / 2 * np.clip(u / .09, 0, 1)) ** 2 * np.exp(-u * 1.9) * 1.6
    a += rausch(r, n, 220, 1500) * np.interp(t, (7.35, 7.80, 7.95, 8.5), (0, .45, .5, 0)) ** 1.6 * 1.1
    atmet = np.interp(t, (7.98, 8.10, 8.28, 8.38), (0, .8, 1, 0)) ** 1.5
    a += (rausch(r, n, 900, 1500) * .20 + rausch(r, n, 2100, 3600) * .24) * atmet
    huelle = kurve(t, (DURCH[0], 0), (8.6, .45), (DURCH[1], 1), (10.5, .65), (DURCH[2], .20), (STILL + .3, 0)) * (1 + .12 * np.sin(4.2 * t))
    for i, (f, g) in enumerate(((D3, 1), (A3, .8), (D3 * 2, .55), (F3 * 2, .32), (A3 * 2, .22), (D3 * 4, .10))):
        a += (np.sin(2 * np.pi * f * .9985 * t + i) + np.sin(2 * np.pi * f * 1.0015 * t + 2 * i)) * g * .34 * huelle
    return a


def heller_ton(t):
    """Ihre Augen: ein reiner Ton wie eine angestrichene Schale, blueht auf, wenn sich die Lider heben, und waechst mit der Fahrt ins Auge bis ueber das Ende
    hinaus. Haengt nur an t (Phase null beim Schnitt), Nr. 9 kann ihn genauso weiterfuehren."""
    auf = np.sin(np.pi / 2 * np.clip((t - AUGEN[0]) / (AUGEN[1] - AUGEN[0] + .1), 0, 1)) ** 2
    a = np.zeros(len(t))
    for f, g, schwebt, ab in ((HELL, 1.0, .55, 0), (HELL / 2, .62, .32, .1), (HELL * .75, .20, .7, .5), (HELL * 1.5, .16, .9, 1.0), (HELL * 2, .085, 1.1, .15),
                              (HELL * 2.756, .035, 1.6, .05), (HELL / 4, .30, .25, .6), (HELL / 8, .28, .2, .7)):
        kommt = np.sin(np.pi / 2 * np.clip((t - AUGEN[0] - ab) / .8, 0, 1)) ** 2
        a += g * kommt * (np.sin(2 * np.pi * f * (t - DAUER)) + .25 * np.sin(2 * np.pi * (f + schwebt) * (t - DAUER) + f)) / 1.25
    u = np.clip(t - AUGEN[0] - .05, 0, None)
    a += np.sin(2 * np.pi * HELL * 2.756 * u) * np.exp(-u * 4.5) * np.clip(u / .05, 0, 1) * .10                     # feiner Anschlag am Rand der Schale
    glanz = rausch(np.random.default_rng(820), len(t), 5000, 11000) * .05 * kurve(t, (12.7, 0), (BLAU[0], .4), (BLAU[1], 1), (GANZ, 1))
    return (a * auf + glanz) * kurve(t, (12.2, .50), (12.9, .52), (13.6, .74), (14.3, 1.06), (DAUER, 1.5), (HELL_AUS[0], 1.5), (HELL_AUS[1], 0))


def szene(quelle, zeiten):
    """Alles ueber GANZ Sekunden: (Stimme, Geraeusche, heller Ton, Einzelspuren zum Messen)."""
    n = int(GANZ * RATE); t = np.arange(n) / RATE; r = np.random.default_rng(800)
    stimme = np.zeros(n)
    w = wave.open(quelle + "/08.wav"); roh = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0; rate = w.getframerate()
    vorn = max(0, np.nonzero(np.abs(roh) > .01)[0][0] - 200) / rate                       # satz() schneidet die Stille vorn weg: hier wieder dazu
    a = satz(quelle + "/08.wav"); u = np.arange(len(a)) / RATE
    a *= np.clip(u / .004, 0, 1) * np.clip((u[-1] - u) / .02, 0, 1) * kurve(u + vorn + SATZ, (SATZ1[1] + .1, 1), (SATZ2[0] - .1, ZWEITER))
    dazu(stimme, a, SATZ + vorn)
    hall = lambda a, lang, saat, dunkel, wie: a + luft(a, lang, saat, dunkel) * wie  # noqa: E731
    spur = {"Dunst": dunst(t) * PEGEL_DUNST, "Moorton": moorton(t) * PEGEL_MOOR, "Schilf": schilf(t) * PEGEL_SCHILF, "Summen": summen(t) * PEGEL_SUMMEN / 2}
    nass = np.zeros(n)
    for i in TROPFEN:
        z, x, tief, gross = zeiten["tropfen"][i]
        dazu(nass, tropfen(r, gross) * (.030 + .20 / (3 + entfernung(zeiten, z, (x, 0, tief)))) * gross ** .5, z)
    dazu(nass, tropfen(r, .8) * .040, 3.62)                                               # einer noch, bevor sie spricht
    spur["Tropfen"] = hall(nass, 2.4, 830, 4200, .55)
    ruf = np.zeros(n); dazu(ruf, brachvogel(r), VOGEL)
    spur["Vogel"] = band(ruf, 500, 2300) * .0045 + luft(ruf, 2.2, 831, 2600) * .010
    quakt = np.zeros(n)
    for z, tief in FROESCHE:
        dazu(quakt, frosch(r, tief), z)
    spur["Froesche"] = band(quakt, 250, 1800) * .010 + luft(quakt, 1.8, 837, 1800) * .008
    geht, liste = schritte(zeiten, n)
    geht *= PEGEL_SCHRITT * kurve(t, (0, .3), (.9, 1), (2.2, 1.5), (3.9, 1.5), (4.4, .92), (7.0, .80), (8.4, .40), (GANZ, .35))
    spur["Schritte"] = hall(geht, 1.0, 832, 2200, .14)
    holz = np.zeros(n)
    for z, lang, laut in ((1.95, .52, 1.0), (3.35, .40, .7), (5.05, .34, .6), (7.85, .30, .35)):
        nah = [s for s in liste if abs(s[0] - z) < .3 and s[2] > 5.6]                     # die Bohle knarrt unter dem naechsten Mann
        dazu(holz, knarren(r, lang) * .024 * laut, max(nah, key=lambda s: s[1])[0] if nah else z)
    spur["Knarren"] = hall(holz, 1.0, 833, 2200, .2)
    eisen = np.zeros(n); r = np.random.default_rng(806)
    for z, laut, ort in EISEN + [(z + .05, .30, (x, y + 1, tief)) for z, mann, _, x, y, tief, _ in zeiten["schritte"] if mann in zeiten["krieger"] and z < 8]:
        dazu(eisen, klirren(r, laut) * (6 / max(entfernung(zeiten, z, ort), 4)), z)
    spur["Eisen"] = hall(eisen, .9, 838, 5000, .2) * PEGEL_EISEN
    schlag = np.zeros(n); dazu(schlag, stoss(), STOSS)
    spur["Stoss"] = hall(schlag, 1.0, 839, 1500, .15) * PEGEL_STOSS
    spur["Buch"] = buch(zeiten, t) * PEGEL_BUCH
    glas = np.zeros(n)
    for i, z in enumerate(z for z in zeiten["opfer"] if z < STILL - .3):
        dazu(glas, opfer(i) * (1.0, .9, .8, .75, .7, .6)[i], z)
    spur["Opfer"] = hall(glas, 2.2, 834, 6000, .5) * PEGEL_OPFER
    spur["Strom"] = hall(strom(t), 1.8, 835, 6500, .35) * PEGEL_STROM
    spur["Durch sie"] = hall(durchstroemt(t), 2.0, 841, 3000, .35) * PEGEL_DURCH
    # Solange sie spricht, treten die Geraeusche zurueck, am meisten dort, wo ihre Stimme liegt; bei STILL haelt alles den Atem an.
    weicht, frei = np.ones(n), np.zeros(n)
    for (a, b), tief, mitte in ((SATZ1, .50, .40), ((SATZ2[0] - .08, SATZ2[1]), .70, .50)):                    # im zweiten Satz ist mehr los und sie spricht leiser
        spricht = np.clip(np.minimum((t - a + .22) / .25, (b + .24 - t) / .26), 0, 1); weicht *= 1 - tief * spricht; frei += mitte * spricht
    atem = kurve(t, (STILL - .10, 1), (STILL + .04, .55), (STILL + .22, .10), (STILL + .45, .03), (AUGEN[0], .03), (13.0, .12), (DAUER, .25), (GANZ, .25))
    laeuft = kurve(t, (STILL - .3, 1), (STILL + .1, 0))                                   # auch die Schritte sind dann nicht mehr da
    for name in spur:
        a = spur[name] * weicht * (laeuft if name in ("Schritte", "Knarren", "Eisen", "Buch") else atem)
        spur[name] = a - band(a, 420, 3600) * frei
    hell = heller_ton(t) * PEGEL_HELL
    spur["Heller Ton"] = hall(hell, 2.0, 836, 6500, .30)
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
