"""Trailer Nr. 7, die Lamia am Strand: Tonspur. 07.wav in Stuecken ("Die Goettin des Wachstums verspricht der Lamia:" - "Saee Sturm" - "und ernte
den Sieg."), dazu Welle ueber der Linse, Brandung, Moewen, Feuerbaelle und die Perlen; im zweiten Teil (ab 10,4 s) die Wasserhose, das
berstende Floss, der Wassersturz und die Stille danach. Geraeusche sind gerechnet, keine Samples.

    python ton_7.py <ordner mit 07.wav> <ziel.wav> <laenge in s>

Zeiten = Bildzeiten von einstellung_7.gd (0 = Schwarz am Ende von Nr. 6). WUERFE kommen aus strand_feuer.gd, PERLEN aus strand_sturm.gd,
BLITZE aus wasserhose.gd, HOSE_AB bis DUNST aus strand_zeit.gd. Bis TEIL1 kommt mit jeder Laenge derselbe Ton heraus.
"""
import sys, wave
import numpy as np
from ton_5 import RATE, band, kurve, langsam, luft
from ton_5_6 import aufschlag, dazu, satz

# Stueck in 07.wav (von, bis, Pause danach zum Ausblenden) und Beginn im Film
STUECKE = (((0.03, 2.98), 4.80), ((3.36, 4.72), 8.60), ((4.81, 6.62), 10.35))
WUERFE = [3.10, 3.38, 3.50, 3.68, 3.82, 4.00, 4.20, 5.42, 5.50, 5.55, 5.72, 6.08, 6.42, 6.80, 7.25, 7.45, 7.90, 8.25, 8.70, 9.05, 9.45, 9.75, 10.20, 10.70, 11.05, 11.40, 11.90]
PERLEN = (9.18, 9.26, 9.36)                 # Aufschlag auf dem Wasser
TEIL1 = 10.5                                # Laenge der abgenommenen ersten Fassung; mit ihr laufen Brandung und Wirbel bis hierher gleich
HOSE_AB, RISS, FAUST, DUNST = 11.9, 15.5, 17.1, 18.9
BLITZE = ((13.9, .6), (15.5, 1.0), (15.62, .7))
STURM_AB, STURZ = 11.4, 17.60               # erste Boe; die Wassersaeule schlaegt auf
# Holz: Zeit, Groesse (1 = Balken), Lautheit. Loesezeiten der Koerper aus strand_truemmer.gd (Schlote, Seile, Deck und Turm, Seiten, Achse, Boden),
# danach schlaegt im Wirbel noch Stueck an Stueck.
BRUECHE = ((15.56, .5, .6), (15.72, 1.0, 1.0), (15.87, .7, .7), (16.02, 1.0, .95), (16.14, .6, .7), (16.28, .9, 1.0), (16.52, .55, .65), (16.74, .8, .8), (16.96, .7, .75))
KNARRT = ((15.40, .34, .8), (16.05, .28, .5), (16.38, .34, .7))                 # Beginn, Dauer, Lautheit
RAEDER = (16.07, 16.13, 16.25, 16.41, 16.57, 16.66, 16.79, 16.90)
# Aufschlaege im Wasser (_treffer in strand_truemmer.gd, nahe zusammengefasst): Zeit, Groesse
TRUEMMER = ((18.12, .9), (18.26, .9), (18.37, 1.0), (18.44, .6), (18.52, .7), (18.65, .5), (18.72, .3), (18.82, .5), (19.01, .3))
PEGEL_STURM, PEGEL_HOLZ, PEGEL_DONNER, PEGEL_STURZ, PEGEL_TROPFEN = 1.30, .72, .40, .26, .024


def welle():
    """Welle ueber der Linse: dumpf und nah, solange das Wasser darueber steht, dann zischt der Schaum ab."""
    r = np.random.default_rng(71); n = int(4.0 * RATE); t = np.arange(n) / RATE
    unten = band(r.normal(size=n), 40, 320) * 3.0 * (1 + .5 * langsam(r, n, 13)) * kurve(t, (0, 0), (.12, .9), (.55, 1), (1.1, .25), (1.8, 0), (4, 0))
    schaum = band(r.normal(size=n), 900, 7500) * .55 * (1 + .5 * langsam(r, n, 27)) * kurve(t, (0, 0), (.25, .35), (.75, 1), (1.5, .55), (2.6, .15), (4, 0))
    a = unten + schaum
    for _ in range(46):                      # Blasen
        z, f = r.uniform(.15, 2.2), r.uniform(320, 1500); m = int(r.uniform(.03, .08) * RATE); u = np.arange(m) / RATE; i = int(z * RATE)
        a[i:i + m] += np.sin(2 * np.pi * (f * u + f * 3.0 * u * u)) * np.exp(-u * 55) * r.uniform(.05, .22)
    return np.tanh(a * .8)


def brandung(dauer):
    """Ruhige Brandung: fernes Rauschen, dazu alle rund 4 s eine kleine Welle, die am Saum auslaeuft."""
    r = np.random.default_rng(72); n = int(dauer * RATE); t = np.arange(n) / RATE
    a = band(r.normal(size=n), 90, 900) * .16 * (1 + .4 * langsam(r, n, .8))
    z = 2.1
    while z < dauer:
        u = t - z
        h = np.where(u < 0, np.exp(-(u / .55) ** 2), np.exp(-u / 1.0)) * r.uniform(.7, 1.1)
        a += (band(r.normal(size=n), 200, 2200) * .30 + band(r.normal(size=n), 2200, 8000) * .12 * np.clip(u + .3, 0, 1)) * h
        z += r.uniform(3.6, 4.4)
    return a


def moewe(r, rufe):
    """Eine Moewe in der Ferne: jauchzende, abfallende Rufe."""
    stueck = []
    for k in range(rufe):
        d = r.uniform(.22, .36); m = int(d * RATE); u = np.arange(m) / m
        f = (1150 + 500 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)) - 330 * u) * r.uniform(.93, 1.07)
        ph = 2 * np.pi * np.cumsum(f) / RATE
        s = (np.sin(ph) + .5 * np.sin(2 * ph) + .32 * np.sin(3 * ph) + .15 * np.sin(4 * ph)) * np.sin(np.pi * np.clip(u * 1.02, 0, 1)) ** .6
        stueck += [s * (.7 + .3 * np.sin(2 * np.pi * 31 * u * d)), np.zeros(int(r.uniform(.07, .15) * RATE))]
    return np.concatenate(stueck)


def wurf(r, fern):
    """Feuerball: Fauchen im Flug, dann Aufflammen der Strohpuppe."""
    n = int(1.9 * RATE); t = np.arange(n) / RATE
    flug = (band(r.normal(size=n), 160, 1300) * 1.1 + band(r.normal(size=n), 1300, 4500) * .3) * (1 + .5 * langsam(r, n, 31)) * kurve(t, (0, 0), (.06, 1), (.5, .5), (.70, .25), (.85, 0), (1.9, 0))
    auf = (band(r.normal(size=n), 60, 500) * 2.0 + band(r.normal(size=n), 700, 5000) * .4) * (1 + .7 * langsam(r, n, 23)) * kurve(t, (0, 0), (.68, 0), (.74, 1), (1.05, .4), (1.9, 0))
    return np.tanh(flug * .8 + auf) / (1 + .16 * fern)


def perle(k):
    """Tropfen und glaeserner Nachklang."""
    r = np.random.default_rng(80 + k); n = int(1.7 * RATE); t = np.arange(n) / RATE
    plopp = np.sin(2 * np.pi * np.cumsum(420 + 900 * np.clip(t / .07, 0, 1)) / RATE) * np.exp(-t * 34) * .9 + band(r.normal(size=n), 1200, 7000) * np.exp(-t * 26) * .35
    g = (784.0, 932.3, 1174.7)[k]
    return plopp + sum(np.sin(2 * np.pi * g * f * t + k) * np.exp(-t * (2.6 + 1.5 * i)) * a for i, (f, a) in enumerate(((1, .16), (2.76, .07), (5.4, .03)))) * np.clip(t / .01, 0, 1)


def wirbel(dauer):
    """Die Schaumwirbel: ziehendes Wasser, wird langsam tiefer und staerker."""
    r = np.random.default_rng(75); n = int(dauer * RATE); t = np.arange(n) / RATE
    dreh = .6 + .4 * np.sin(2 * np.pi * np.cumsum(1.3 + .7 * t) / RATE)
    return (band(r.normal(size=n), 120, 800) * .9 + band(r.normal(size=n), 800, 3600) * .25) * dreh * np.clip(t / max(dauer, 1.6), 0, 1) ** 1.2


def rausch(r, n, lo, hi):
    """Rauschband mit Effektivwert 1."""
    a = band(r.normal(size=n), lo, hi)
    return a / np.sqrt((a ** 2).mean())


def heulen(r, hoehe, breit):
    """Wandernde Resonanz: schmales Rauschen (breit Hz) um die Linie hoehe (Hz je Sample)."""
    n = len(hoehe); q = np.fft.fftfreq(n, 1 / RATE)
    z = np.fft.ifft(np.fft.fft(r.normal(size=n) + 1j * r.normal(size=n)) * np.exp(-(q / breit) ** 2))
    a = np.real(z * np.exp(2j * np.pi * np.cumsum(hoehe) / RATE))
    return a / np.sqrt((a ** 2).mean())


def sturm(t):
    """Boeen in den Palmen, dann die Wasserhose: Grollen, wandernd heulende Luft, kreisendes Wasser. Reisst bei FAUST in 0,4 s ab, das Heulen sackt weg."""
    r = np.random.default_rng(76); n = len(t)
    kraft = kurve(t, (STURM_AB, 0), (HOSE_AB, .05), (12.4, .17), (13.1, .30), (14.0, .44), (14.9, .60), (RISS, .95), (16.3, 1.05), (16.8, 1.15), (FAUST, 1.15))
    ab = kurve(t, (FAUST, 1), (FAUST + .08, .62), (FAUST + .18, .24), (FAUST + .28, .08), (FAUST + .40, 0))
    boe = np.clip(1 + .30 * langsam(r, n, 1.3) + .12 * langsam(r, n, 5), .3, 2)
    a = rausch(r, n, 32, 110) * .084 * (1 + .35 * langsam(r, n, 7)) + rausch(r, n, 100, 340) * .066 * (1 + .3 * langsam(r, n, 11))
    faellt, zug = kurve(t, (FAUST, 1), (FAUST + .4, .42)), langsam(r, n, 1.7)              # zug: Boe, die alle Stimmen zugleich hebt
    for f, breit, laut in ((225, 11, .070), (350, 14, .088), (560, 18, .070), (880, 26, .042), (1330, 40, .017)):
        hoehe = f * (.72 + .34 * kraft) * (1 + .13 * langsam(r, n, .8) + .15 * zug) * faellt
        a += heulen(r, hoehe, breit) * laut * (1 + .6 * langsam(r, n, .9)) * (1 + .4 * zug)
    kreist = 1 + .42 * np.sin(2 * np.pi * np.cumsum(1.1 + 1.5 * kraft) / RATE)          # das Wasser zieht im Kreis vorbei
    a += (rausch(r, n, 350, 2600) * .084 + rausch(r, n, 2600, 8500) * .032) * kreist * (1 + .25 * langsam(r, n, 19))
    laub = rausch(r, n, 1700, 6500) * (1 + .6 * langsam(r, n, 24)) * np.clip(.55 + .75 * langsam(r, n, 1.6), .1, 1.4) * kurve(t, (STURM_AB, 0), (12.3, .020), (14, .034), (FAUST, .036))
    return (a * kraft * boe + laub) * ab


def donner(k, laut):
    """Nah: Knall aus mehreren Schlaegen, dann rollt er in Stoessen aus."""
    r = np.random.default_rng(90 + k); n = int(2.6 * RATE); t = np.arange(n) / RATE
    a = np.zeros(n)
    for z in np.concatenate([[0], np.sort(r.uniform(.02, .26, 6))]):
        u = np.clip(t - z, 0, None)
        a += (rausch(r, n, 170, 1500) + rausch(r, n, 1500, 6500) * .45) * np.where(t < z, 0, np.clip(u / .002, 0, 1) * np.exp(-u * r.uniform(14, 34))) * r.uniform(.35, .8)
    rollt = np.clip(.55 + .75 * langsam(r, n, 6), 0, 1.4) * np.clip(t / .05, 0, 1) * np.exp(-t * 1.7) * np.clip((2.6 - t) / .5, 0, 1)
    return np.tanh((a * .7 + (rausch(r, n, 35, 150) + rausch(r, n, 120, 420) * .5) * rollt) * laut)


def klang(r, toene, daempft, lang):
    """Ein angeschlagenes Stueck Holz: Eigentoene, die schnell verklingen."""
    u = np.arange(int(lang * RATE)) / RATE
    return sum(np.sin(2 * np.pi * f * r.uniform(.96, 1.04) * u + i) * np.exp(-u * daempft * (1 + .5 * i)) / (1 + .45 * i) for i, f in enumerate(toene)) * np.clip(u / .0008, 0, 1)


def bruch(r, gross):
    """Holz bricht: ein trockener Schlag, dicht dahinter die Fasern, dann Splitter."""
    a = np.zeros(int(.75 * RATE)); f = 190 / gross
    for j, z in enumerate(np.concatenate([[0], np.sort(r.exponential(.022, 7))])):
        s = klang(r, np.array((1, 2.3, 4.1, 6.7, 10.2)) * f * r.uniform(.85, 1.3), 46 / gross, .16)
        u = np.arange(len(s)) / RATE
        s = s * .55 + rausch(r, len(s), 500, 6500) * np.exp(-u * 95) * np.clip(u / .0008, 0, 1) * .75
        dazu(a, s * (1 if j == 0 else r.uniform(.25, .6)), min(z, .12))
    for z in r.exponential(.13, 26):
        s = klang(r, (r.uniform(1300, 2600), r.uniform(2800, 5200)), r.uniform(130, 300), .04)
        dazu(a, s * r.uniform(.05, .22) * np.exp(-z * 3), .03 + min(z, .6))
    return a


def knarren(r, lang):
    """Balken unter Zug: ruckweises Reiben, das schneller wird."""
    a = np.zeros(int((lang + .15) * RATE)); z = .0
    toene = np.array((330, 760, 1350, 2150)) * r.uniform(.85, 1.2)
    while z < lang:
        dazu(a, klang(r, toene, 85, .07) * np.sin(np.pi * (.08 + .9 * z / lang)) ** .7 * r.uniform(.6, 1), z)
        z += r.uniform(.8, 1.2) / (30 + 55 * z / lang)
    return a * .45


def holz(t):
    """Die Attrappe reisst sich los (RISS) und birst im Wirbel."""
    r = np.random.default_rng(77); a = np.zeros(len(t)); ab = t[0]
    dazu(a, aufschlag() * .8, RISS - ab)
    for z, gross, laut in BRUECHE:
        dazu(a, bruch(r, gross) * laut * .9, z - ab)
    for z, lang, laut in KNARRT:
        dazu(a, knarren(r, lang) * laut, z - ab)
    for z in RAEDER:                         # hohle Schlaege der Raeder und Faesser
        dazu(a, klang(r, np.array((118, 262, 431, 690)) * r.uniform(.8, 1.25), 21, .28) * r.uniform(.4, .75), z - ab)
    return a


def sturz():
    """Die Wassersaeule faellt in sich zusammen: schwerer Schlag, breites Prasseln. Der Schlag liegt bei 0,33 s."""
    r = np.random.default_rng(78); n = int(1.7 * RATE); t = np.arange(n) / RATE; u = np.clip(t - .30, 0, None)
    a = rausch(r, n, 35, 170) * .8 * (1 + .3 * langsam(r, n, 14)) * kurve(t, (0, 0), (.20, .10), (.32, 1), (.50, .55), (.75, .10), (1.0, 0), (1.7, 0))
    a += (rausch(r, n, 170, 1500) + rausch(r, n, 1500, 7500) * .42) * (1 + .35 * langsam(r, n, 28)) * kurve(t, (0, 0), (.19, .10), (.33, 1), (.48, .58), (.70, .18), (.95, .04), (1.3, 0), (1.7, 0))
    return a + 1.6 * np.sin(2 * np.pi * np.cumsum(40 + 42 * np.exp(-u * 9)) / RATE) * np.exp(-u * 8) * np.clip((t - .30) / .012, 0, 1)


def platscher(r, gross):
    """Ein Truemmerstueck faellt ins Wasser: Aufklatschen, Blase, Nachspritzer."""
    n = int(.6 * RATE); t = np.arange(n) / RATE
    a = rausch(r, n, 220 / gross ** .5, 2600) * np.exp(-t * 17 / gross ** .5) * np.clip(t / .004, 0, 1)
    a += rausch(r, n, 2200, 7500) * .30 * np.exp(-((t - .11) / .06) ** 2)
    v = np.clip(t - .05, 0, None)
    return a + np.sin(2 * np.pi * np.cumsum((170 + 900 * v) / gross ** .5) / RATE) * np.exp(-v * 21) * np.clip(v / .01, 0, 1) * .8


def tropfen(t):
    """Nach dem Sturz prasselt es herab, erst dicht, dann einzeln."""
    r = np.random.default_rng(79); a = np.zeros(len(t)); ab = t[0]; z = STURZ - .05
    while z < 19.5:
        d = r.uniform(.010, .035); u = np.arange(int(d * 4 * RATE)) / RATE; f = r.uniform(900, 3600)
        s = np.sin(2 * np.pi * (f * u + f * r.uniform(1, 5) * u * u)) * np.exp(-u / d) * np.clip(u / .0012, 0, 1)
        dazu(a, s * r.uniform(.25, 1) ** 2 * 2.4, z - ab)
        z += r.exponential(1 / kurve(z, (STURZ, 150), (18.1, 95), (18.6, 34), (19.1, 11), (19.5, 5)))
    return a + rausch(r, len(t), 2300, 8000) * kurve(t, (STURZ, 0), (STURZ + .15, .6), (18.1, .22), (18.6, .04), (19.2, 0))


def zischen():
    """Sie zuengelt: leises, helles Zischen, das zweimal flattert."""
    r = np.random.default_rng(81); n = int(.95 * RATE); t = np.arange(n) / RATE
    huelle = kurve(t, (0, 0), (.10, .6), (.24, 1), (.46, .75), (.95, 0)) * (1 - .45 * kurve(t, (0, 1), (.4, 1), (.55, 0)) * (.5 + .5 * np.sin(2 * np.pi * 13 * t)))
    return (rausch(r, n, 4200, 7200) + rausch(r, n, 6500, 11000) * .5 + rausch(r, n, 2200, 3800) * .22) * huelle


def zweiter_teil(dauer):
    """Alles ab 10,3 s ausser Wuerfen, Moewe und Stimme; Rueckgabe: Spur ueber die ganze Laenge."""
    n = int(round(dauer * RATE)); r = np.random.default_rng(82)
    a, ab = np.zeros(n), 10.2
    t = np.arange(int((21.5 - ab) * RATE)) / RATE + ab
    # Brandung geht unter dem Sturm weiter und bleibt danach leise stehen, mit einer kleinen Welle
    see = rausch(r, len(t), 90, 900) * .030 * (1 + .3 * langsam(r, len(t), .8)) * kurve(t, (10.25, 0), (TEIL1, 1), (17.1, 1), (17.4, .13), (18.8, .13), (20, .17))
    for z, laut in ((13.0, .035), (18.95, .010)):
        see += (rausch(r, len(t), 200, 2200) + rausch(r, len(t), 2200, 8000) * .35) * laut * np.where(t < z, np.exp(-((t - z) / .5) ** 2), np.exp(-(t - z) / .8))
    # Die Wirbel ziehen hinaus: Wasser im Kreis, langsamer, tiefer und ferner
    dreh = .6 + .4 * np.sin(2 * np.pi * np.cumsum(kurve(t, (10.2, 2.0), (12.4, 1.3))) / RATE)
    zieht = (rausch(r, len(t), 110, 700) * .055 + rausch(r, len(t), 700, 3000) * .020) * dreh * kurve(t, (10.25, 0), (TEIL1, .85), (11.2, 1), (HOSE_AB, .55), (12.6, 0))
    schlag = holz(t) * PEGEL_HOLZ
    laut = np.sqrt(np.maximum(np.convolve(schlag[::48] ** 2, np.exp(-np.arange(200) / 60) / 60)[:len(schlag[::48])], 0))
    weicht = 1 - .38 * np.clip(np.interp(t, t[::48], laut) / .10, 0, 1)                       # unter den Bruechen tritt der Sturm kurz zurueck
    wetter = sturm(t) * PEGEL_STURM * weicht
    grollt = np.zeros(len(t))
    for k, (z, staerke) in enumerate(BLITZE):
        staerke = .9 if k == 0 else staerke                                  # sonst geht der erste Donner im Sturm unter
        dazu(grollt, donner(k, staerke) * PEGEL_DONNER * staerke, z + .06 - ab)
    grollt *= kurve(t, (FAUST, 1), (FAUST + .35, .06), (17.75, 0))
    faellt = np.zeros(len(t))
    dazu(faellt, sturz() * PEGEL_STURZ, STURZ - .33 - ab)
    for i, (z, gross) in enumerate(TRUEMMER):
        dazu(faellt, platscher(r, gross) * gross * {18.26: .085, 18.44: .22}.get(z, .06), z - ab)     # die Raeder fallen nah vor der Kamera
    dazu(faellt, klang(r, (240, 540, 905), 26, .3) * .035, 18.45 - ab)                        # Holz schlaegt an Holz
    dunst = (rausch(r, len(t), 250, 1500) * .012 + rausch(r, len(t), 1500, 5000) * .006) * kurve(t, (DUNST, 0), (19.6, 1), (20, 1))
    alles = see + zieht + wetter + schlag * kurve(t, (17.3, 1), (17.6, 0)) + grollt + faellt + tropfen(t) * PEGEL_TROPFEN + dunst
    dazu(alles, zischen() * .026, 18.90 - ab)
    dazu(a, alles, ab)
    return a


if __name__ == "__main__":
    quelle, ziel, dauer = sys.argv[1], sys.argv[2], float(sys.argv[3])
    STUECKE = [s for s in STUECKE if s[1] + s[0][1] - s[0][0] <= dauer + .05]      # was nicht mehr ganz hineinpasst, bleibt weg
    n = int(round(dauer * RATE)); t = np.arange(n) / RATE
    spur, laerm = np.zeros(n), np.zeros(n)
    ganz7 = satz(quelle + "/07.wav")
    for (von, bis), wann in STUECKE:
        a = ganz7[int(von * RATE):int(bis * RATE)] * (1.5 if wann > 10 else 1.0); u = np.arange(len(a)) / RATE      # der letzte Satz ist leiser gesprochen
        dazu(spur, a * np.clip(u / .012, 0, 1) * np.clip((u[-1] - u) / .10, 0, 1), wann)
    r = np.random.default_rng(73)
    dazu(laerm, welle() * .62, 0.0)
    vorn = min(dauer, TEIL1); lang = dauer > TEIL1 + .5
    hinaus = kurve(t, (TEIL1 - .25, 1), (TEIL1, 0)) if lang else 1.0        # Uebergabe an den zweiten Teil
    see = brandung(vorn); see = np.pad(see, (0, n - len(see)))
    laerm += see * kurve(t, (0, 0), (.9, .3), (2.0, 1), (4.7, .8), (max(dauer, 5), .8)) * .55 * hinaus
    for z, rufe, laut in ((1.75, 3, .050), (7.85, 2, .034), (12.6, 3, .03)):
        dazu(laerm, luft(moewe(r, rufe), 1.2, 6, 5000) * laut * 2, z)
    for i, z in enumerate(WUERFE):
        dazu(laerm, wurf(r, i % 7) * (.30 if z < 4.6 else .11), z)
    for k, z in enumerate(PERLEN):
        dazu(laerm, perle(k) * .42, z)
    if dauer > 9.3:
        zieht = np.zeros(n); dazu(zieht, wirbel(vorn - 9.3) * .5, 9.3); laerm += zieht * hinaus
    if lang:
        laerm += zweiter_teil(dauer)
        dazu(laerm, luft(moewe(np.random.default_rng(83), 2), 1.2, 6, 5000) * .026, 18.80)
    # Solange sie spricht, treten die Geraeusche zurueck.
    for (von, bis), wann in STUECKE:
        vor = .25 if wann < 10 else .10                                     # der dritte Satz faellt schon in den zweiten Teil
        laerm *= 1 - (.52 if wann < 10 else .68) * np.clip(np.minimum((t - wann + vor) / vor, (wann + bis - von + .15 - t) / .3), 0, 1)
    ganz = spur + laerm + luft(laerm, 1.4, 6, 3500) * .07
    ganz *= np.clip(t / .02, 0, 1)
    ganz *= np.sin(np.pi / 2 * np.clip((dauer - t) / .42, 0, 1)) ** 2 if lang else np.clip((dauer - t) / .25, 0, 1)
    ganz = np.tanh(ganz * 1.15) / 1.15
    ganz *= min(1.0, .86 / np.abs(ganz).max())
    w = wave.open(ziel, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((ganz * 32767).astype(np.int16).tobytes()); w.close()
    print("Laenge %.2f s, Spitze %.2f" % (len(ganz) / RATE, np.abs(ganz).max()))
    eff = lambda a, x, y: np.sqrt((a[int(x * RATE):int(y * RATE)] ** 2).mean()) + 1e-9  # noqa: E731
    for (von, bis), wann in STUECKE:
        if wann + bis - von - .1 < dauer:
            print("  Stimme %.2f bis %.2f s: %.1f dB ueber den Geraeuschen" % (wann, wann + bis - von, 20 * np.log10(eff(spur, wann, wann + bis - von) / eff(laerm, wann, wann + bis - von))))
    if lang:
        db = lambda x, y: 20 * np.log10(eff(ganz, x, y))  # noqa: E731
        print("  Salve %.1f dB, Hoehepunkt 15,5-17,0 s %.1f dB, Sturz %.1f dB, Stille 18,2-18,8 s %.1f dB" % (db(3.3, 4.7), db(15.5, 17), db(17.45, 17.8), db(18.2, 18.8)))
    print("  Welle %.3f, Saum 2,5-3,1 s %.3f, Salve %.3f, Perlen %.3f" % (eff(laerm, 0, 1.5), eff(laerm, 2.5, 3.1), eff(laerm, 3.3, 4.7), eff(laerm, 8.9, 9.6)))
