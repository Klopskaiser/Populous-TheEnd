# -*- coding: utf-8 -*-
"""Bewegungen der Drachenmaid im Kampagnenmenue (seit 2026-12-24, wird von menue.py geladen).

Nutzervorgabe 2026-12-24: In der Ruhe passiert zu wenig. Dazu kommen Krallen mustern, Drehung wie auf dem Laufsteg, Beute im
Blick, Glut im Rachen, Katzenstreckung, Schwanz ordnen und Kampftanz (kein Sonnengruss). Charakter: stolz, ehrgeizig,
Raubkatze und Taenzerin.

Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (RUHE nennt alle), weich durchlaufen wie bei der Feenkoenigin
(fee_menue.fluss). Alle Clips beginnen und enden in RUHE. Die Fuesse stehen fest: gestellt wird der Ballen (vor, seit, hoch),
roll hebt die Ferse, *_gier dreht ihn samt seinem Platz um die Koerpermitte; gier dreht den Koerper. Reicht ein Bein nicht bis zum
Fuss, sinkt der Koerper.

Schwanz (Nutzervorgabe 2026-12-24: vorher zu starr, nur die Spitze bewegte sich): Das Menuemodell hat zwoelf statt vier Knochen
(schwanz_anlegen), die Sheets behalten vier. schwanz_stellen() gibt jedem Glied seine Richtung in der Welt; jedes folgt NACHLAUF Sekunden
spaeter als das vorige, auch der Drehung und der Huefte, und keins sinkt in den Boden. bahn() fuehrt ihn an einer Linie entlang (tail).
    s_hoch   ganzer Schwanz nach hinten hoch (Grad)         s_roll   dasselbe, zur Spitze hin zunehmend (die Spitze biegt sich auf)
    s_quer   zur Seite, zur Spitze hin zunehmend (- = ihre linke)     s_seit, s_bogen   um die Hochachse: Ansatz, zur Spitze hin zunehmend
    s_ende   zur Seite, nur das hintere gute Drittel (Vorgabe zu stalk: der vordere Teil bleibt ruhig)
    s_amp    ruhige Welle ueber die ganze Laenge            s_zuck   schnelles Zucken der hinteren zwei Drittel

Fingerknochen (finger_anlegen) gibt es nur im Menuemodell: hand_f1a.L .. hand_f5b.R, f5 = Daumen."""
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

import bewegung as B
import echse_anmut_clips as C
from bewegung import P, X, Y, Z, pose
from fee_menue import fluss

V = Vector
NACHLAUF = 0.045
GLIEDER = 12
ZUG = 8.0                       # Grad je Glied, so weit bleibt der Schwanz in einer schnellen Drehung zurueck
RUHIG = 0.8                     # in den letzten Sekunden eines Clips laeuft der Nachlauf aus (gleiche Haltung am Ende)
SPREIZEN = (1.0, 0.35, -0.35, -1.0)

ANG = dict(ab=21, vor=-14, dreh=18, beuge=60, udreh=6, knick=12)       # angewinkelt, Hand vor dem Schenkel (C.ARM_L)
LANG = dict(ab=13, vor=-33, dreh=0, beuge=12, udreh=0, knick=2)        # lang, hinter dem Schenkel vorbei (C.ARM_R)
WEG = dict(ab=38, vor=-24, dreh=9, beuge=36, udreh=3, knick=7)         # dazwischen aussen um den Schenkel


def lesen(keys, t, dauer, nur=None):
    """Wie fee_menue.lesen, nur bleibt eine ganze Drehung am Ende bei 360 Grad stehen (dieselbe Haltung wie 0)."""
    aus = {}
    for name in nur or RUHE:
        r = RUHE[name]
        punkte = sorted((z, k[name]) for z, k in keys if name in k)
        ende = punkte[-1][1] if name.endswith('gier') and punkte else r
        aus[name] = fluss([(0.0, r)] + punkte + [(dauer, ende)], t)
    return aus


def arm(wer, werte=None, **w):
    return {'a%s_%s' % (s, n): x for n, x in dict(werte or {}, **w).items() for s in wer}


RUHE = dict(
    l_vor=0.13, l_seit=0.015, l_hoch=0.0, l_roll=0.0, l_spitz=0.0, l_gier=0.0,
    r_vor=-0.035, r_seit=-0.012, r_hoch=0.0, r_roll=0.0, r_spitz=0.0, r_gier=0.0,
    x=-0.034, y=0.0, z=0.004, gier=0.0,
    hohl=1.0, vor=0.0, lende=0.0, dreh=-3.0, seit=-1.5, b_dreh=-7.0, b_seit=6.5, hals=0.0, kopf=0.0, k_dreh=0.0, k_seit=0.0,
    maul=1.5, kragen=22.0,
    s_hoch=5.0, s_seit=-8.0, s_bogen=-6.0, s_quer=0.0, s_roll=0.0, s_ende=0.0, s_amp=13.0, s_zuck=0.0,
    **arm('l', ANG), **arm('r', LANG),
    **arm('lr', hdreh=0.0, kipp=0.0, krumm=0.0, spreiz=0.0, spiel=0.0))


def _finger(s, krumm, spreiz, spiel):
    """krumm: beugen (- = strecken), spreiz: auffaechern, spiel 0 .. 1: eine Welle laeuft vom kleinen zum Zeigefinger
    (trommeln in clip)."""
    e, beuge, kipp = ('.L' if s > 0 else '.R'), B.A['beuge', s], B.A['kipp', s]
    aus = {}
    for i in range(4):
        w = (spiel * 1.75 - (3 - i) * 0.25)
        k = krumm + (42.0 * math.sin(math.pi * w) if 0.0 < w < 1.0 else 0.0)
        aus['hand_f%da%s' % (i + 1, e)] = [(beuge, 0.75 * k), (kipp, SPREIZEN[i] * spreiz)]
        aus['hand_f%db%s' % (i + 1, e)] = [(beuge, k)]
    aus['hand_f5a' + e] = [(beuge, 0.4 * krumm), (kipp, 1.1 * spreiz)]
    aus['hand_f5b' + e] = [(beuge, 0.5 * krumm)]
    return aus


# Um diesen Punkt dreht sie sich, vom Ballen (toe.L) aus: mitten unter den Zehen. Die Zehen liegen dabei ganz auf, nur die Ferse ist angehoben (Nutzervorgabe
# 2026-12-26: auf der Krallenspitze haette sie keine Balance; das Bein darf durchgedrueckt sein).
DREHPUNKT = V((0.010, -0.060, 0.0))


def _fuss(fig, s, k, a):
    e = '.L' if s > 0 else '.R'
    ballen = fig.sk.data.bones['toe' + e].head_local
    um = B.q([(Z, k[a + 'gier'])])
    ort = um @ (ballen + V((s * k[a + 'seit'], -k[a + 'vor'], 0.0))) + V((0.0, 0.0, k[a + 'hoch']))
    dreh = [(X, k[a + 'roll']), (Z, k[a + 'gier'])]
    return {'ziel' + e: tuple(ort + B.q(dreh) @ (fig.A0[s] - ballen) - fig.A0[s]), '@foot' + e: dreh, '@toe' + e: [(X, k[a + 'spitz']), (Z, k[a + 'gier'])]}


SCHWANZWERTE = ('s_hoch', 's_seit', 's_bogen', 's_quer', 's_roll', 's_ende', 's_amp', 's_zuck', 'gier', 'x', 'b_dreh')
_FORM = {}


def schwanzform():
    """Mittellinie in der Ruhelage: Gelenke, Richtung und Dicke je Glied (alle gleich lang)."""
    if not _FORM:
        import echse_anmut as D
        t = np.linspace(0.0, len(D.SCHWANZ) - 1.0, 551)
        pk = np.array([tuple(D.schwanz_punkt(min(x, len(D.SCHWANZ) - 1.0001))[0]) for x in t])
        ra = np.array([D.schwanz_punkt(min(x, len(D.SCHWANZ) - 1.0001))[2] for x in t])
        weg = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(pk, axis=0), axis=1))])
        s = np.linspace(0.0, weg[-1], GLIEDER + 1)
        g = [V([float(np.interp(x, weg, pk[:, j])) for j in range(3)]) for x in s]
        _FORM.update(punkte=pk, weg=weg, lang=float(weg[-1]), gelenke=g, dick=[float(np.interp(x, weg, ra)) for x in s],
                     richtung=[(q - p).normalized() for p, q in zip(g, g[1:])], laenge=[(q - p).length for p, q in zip(g, g[1:])])
    return _FORM


def _linie(punkte):
    """Weiche Linie (Catmull-Rom) durch die Punkte, dicht abgetastet."""
    p = [punkte[0] * 2 - punkte[1]] + list(punkte) + [punkte[-1] * 2 - punkte[-2]]
    aus = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(16):
            t = i / 16
            aus.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2)
    # am Ende geradeaus weiter: ist die Linie kuerzer als der Schwanz, zeigten die letzten Glieder sonst zurueck
    weiter = (punkte[-1] - punkte[-2]).normalized()
    return aus + [punkte[-1] + weiter * (0.05 * k) for k in range(28)]


def _abschreiten(punkte, laengen):
    """Richtung (Grad um die Hochachse, durchgezaehlt ab hinten) und Steigung je Glied entlang der Linie."""
    kurve, stelle, auf, vor, aus = _linie(punkte), 0, punkte[0], 0.0, []
    for lang in laengen:
        while stelle < len(kurve) - 1 and (kurve[stelle] - auf).length < lang:
            stelle += 1
        d = (kurve[stelle] - auf).normalized()
        auf = auf + d * lang
        w = math.degrees(math.atan2(-d.x, d.y))
        vor += (w - vor + 180.0) % 360.0 - 180.0
        aus.append((vor, math.degrees(math.asin(max(-1.0, min(1.0, d.z))))))
    return aus


def schwanz_stellen(fig, p, stell, t, dauer, bahn=None):
    """Stellt alle Glieder, sobald der Koerper steht (p.ort).
    bahn(t) -> None oder ([(Punkte im Koerperraum, Gewicht), ..], Anteil je Glied). Gemischt wird die Biegung, nicht die Punkte:
    zwischen einer Linie nach vorn und einer nach hinten hoeben sich die Punkte auf und das Glied klappte um."""
    f = schwanzform()
    dreh = lambda achse, grad: Quaternion(achse, math.radians(grad))
    ax, az = V(X), V(Z)
    huefte = fig.G(p, 'hips', p.ort)
    jetzt = stell(t, SCHWANZWERTE)
    ph = max(1, round(dauer / 4.2)) * t / dauer
    ein = max(0.0, min(1.0, t / RUHIG, (dauer - t) / RUHIG))
    ein = ein * ein * (3 - 2 * ein)
    ort = fig.h0 + p.ort + huefte @ (f['gelenke'][0] - fig.h0)
    linie = bahn(t) if bahn else None
    if linie:
        um = dreh(az, jetzt['gier'])
        wege = [(_abschreiten([ort] + [um @ V(q) + V((p.ort.x, p.ort.y, p.ort.z)) for q in punkte], f['laenge'][:GLIEDER]), w) for punkte, w in linie[0]]
        anteil, auf = linie[1], ort
    for i in range(GLIEDER):
        u = (i + 0.5) / GLIEDER
        k = stell(max(0.0, t - NACHLAUF * i * ein), SCHWANZWERTE)
        d0, lang = f['richtung'][i], f['laenge'][i]
        hoch = k['s_hoch'] * min(1.0, 0.5 + 0.2 * i) + 3.0 * k['s_roll'] * u ** 1.3
        zug = math.degrees(math.atan2(jetzt['x'] - k['x'], 0.24)) * u               # bleibt hinter der Huefte zurueck
        quer = (3.1 * k['s_quer'] * u ** 1.1 + k['s_ende'] * max(0.0, (u - 0.42) / 0.58) ** 1.2 + zug + k['s_amp'] * (0.30 + 0.90 * u) * math.sin(2 * math.pi * (ph - 0.70 * u))
                + k['s_zuck'] * max(0.0, (u - 0.25) / 0.75) ** 1.1 * math.sin(2 * math.pi * (1.6 * t - 0.75 * u)))
        gier = k['gier'] + 0.6 * k['b_dreh'] + k['s_seit'] * min(1.0, 4.0 * u) + 2.4 * k['s_bogen'] * u
        heben = dreh(ax, hoch)
        frei = dreh(az, gier)
        if i < 3:                                   # der Ansatz geht mit dem Becken
            frei = frei.slerp(huefte, (0.50, 0.28, 0.10)[i])
        g = frei @ dreh(ax.cross(heben @ d0).normalized(), quer) @ heben
        if linie:
            wohin, steig = (math.radians(sum(weg[i][j] * w for weg, w in wege)) for j in (0, 1))
            d = V((-math.sin(wohin) * math.cos(steig), math.cos(wohin) * math.cos(steig), math.sin(steig)))
            auf = auf + d * lang                    # die Linie fuer sich abschreiten, sonst knickt er beim Einblenden
            n = az.copy()                           # Rueckenplatten nach oben, an der steigenden Spitze nach aussen
            n = (n + V((auf.x - p.ort.x, auf.y - p.ort.y, 0.0)).normalized() * 0.6 * max(0.0, d.z)).normalized()
            n = (n - d * n.dot(d)).normalized()
            m0 = Matrix((ax, d0, ax.cross(d0))).transposed()
            g = g.slerp((Matrix((d.cross(n), d, n)).transposed() @ m0.transposed()).to_quaternion(), anteil[i])
        d = g @ d0
        tief = f['dick'][i + 1] + 0.010             # nicht in den Boden
        z = ort.z + d.z * lang
        weich = 0.5 * (z + tief + math.sqrt((z - tief) ** 2 + 0.03 ** 2))
        if weich - z > 1e-4:
            dz = max(-0.99, min(0.99, (weich - ort.z) / lang))
            flach = V((d.x, d.y, 0.0))
            flach = flach.normalized() if flach.length > 1e-4 else V((0.0, 1.0, 0.0))
            neu = flach * math.sqrt(1.0 - dz * dz) + az * dz
            g = d.rotation_difference(neu) @ g
            d = g @ d0
        ort = ort + d * lang
        p.W['tail%d' % (i + 1)] = g


def schwanz_ort(fig, s):
    """Punkt der Mittellinie (s = 0 Ansatz .. 1 Spitze), Richtung und Dicke in der jetzigen Haltung (nach fig._legen)."""
    f = schwanzform()
    x = min(max(s, 0.0), 0.9999) * GLIEDER
    i = int(x)
    m = fig.lage('tail%d' % (i + 1))
    d = m.to_3x3() @ V((0.0, 1.0, 0.0))
    nach = fig.lage('tail%d' % (min(GLIEDER - 1, i + 1) + 1)).to_3x3() @ V((0.0, 1.0, 0.0))
    return m.translation + d * f['laenge'][i] * (x - i), d.lerp(nach, x - i).normalized(), f['dick'][i] + (f['dick'][i + 1] - f['dick'][i]) * (x - i)


def schwung(von, lang, grad, a=1.0, b=1.7):
    """Gierkurve einer Drehung in einem Zug: null bis `von`, danach schnell an und weich aus (Tempo ~ u^a (1-u)^b), am Ende genau `grad`."""
    u = np.linspace(0.0, 1.0, 801)
    w = np.concatenate([[0.0], np.cumsum((lambda m: m ** a * (1.0 - m) ** b)(0.5 * (u[1:] + u[:-1])))])
    w *= grad / w[-1]
    return lambda t: float(np.interp((t - von) / lang, u, w))


def _kreisen(fig, p, grad, um):
    """Dreht die fertige Haltung samt Fuessen um die Senkrechte durch `um` (der Zehenballen, auf dem sie steht)."""
    r = B.q([(Z, grad)])
    for s in (1, -1):
        p.ziel[s] = r @ (fig.A0[s] + p.ziel[s] - um) + um - fig.A0[s]
    p.ort = r @ (fig.h0 + p.ort - um) + um - fig.h0
    for n in list(p.W):
        p.W[n] = r @ p.W[n]
    p.L['hips'] = r @ p.L['hips']


def stellen(fig, stell, t, dauer, bahn=None, kreis=None):
    k = dict(stell(t))
    atem = 0.5 - 0.5 * math.cos(2 * math.pi * max(1, round(dauer / 3.0)) * t / dauer)
    k['vor'] -= 2.0 * atem
    k['kopf'] -= 1.2 * atem
    k['kragen'] += 2.5 * atem
    k['maul'] += 1.5 * atem
    k['al_ab'] += 1.2 * atem
    k['ar_ab'] += 1.2 * atem
    leib = C.leib(k['hohl'], vor=k['vor'], dreh=k['dreh'], seit=k['seit'], b_dreh=k['b_dreh'], b_seit=k['b_seit'], hals=k['hals'], kopf=k['kopf'],
                  k_dreh=k['k_dreh'], k_seit=k['k_seit'])
    leib['hips'].append((Z, k['gier']))
    leib['spine'].append((X, k['lende']))
    ort = B.q([(Z, k['gier'])]) @ V((k['x'], k['y'], 0.0)) + V((0.0, 0.0, k['z']))
    p = P(pose(_fuss(fig, 1, k, 'l_'), _fuss(fig, -1, k, 'r_'), leib, C.maul(k['maul']), C.kragen(k['kragen']),
               *[pose(C.arm(s, ab=k[a + 'ab'], vor=k[a + 'vor'], dreh=k[a + 'dreh'], beuge=k[a + 'beuge'], udreh=k[a + 'udreh'],
                            hand_knick=k[a + 'knick'], hand_dreh=k[a + 'hdreh'], hand_kipp=k[a + 'kipp']),
                      _finger(s, k[a + 'krumm'], k[a + 'spreiz'], k[a + 'spiel'])) for s, a in ((1, 'al_'), (-1, 'ar_'))]))
    gh = fig.G(p, 'hips', ort)
    for s in (1, -1):                               # kein Bein laenger als es ist
        d = fig.A0[s] + p.ziel[s] - V((0.0, 0.0, fig.sohle)) - (fig.h0 + ort + gh @ (fig.J0[s] - fig.h0))
        lang = 0.997 * (fig.l1 + fig.l2)
        ort.z -= max(0.0, -d.z - math.sqrt(max(0.0, lang * lang - d.x * d.x - d.y * d.y)))
    p.ort = ort
    if kreis:
        dreht, (vor, seit) = kreis
        jetzt = dreht(t)
        _kreisen(fig, p, jetzt, fig.sk.data.bones['toe.L'].head_local + V((seit, -vor, 0.0)) + DREHPUNKT)
        ohne = stell

        def stell(z, nur=None):                     # der Schwanz zieht nach, aber jedes Glied hoechstens um ZUG gegen das vorige
            w = ohne(z, nur)
            grenze = ZUG * max(1e-6, (t - z) / NACHLAUF)
            w['gier'] += jetzt - grenze * math.tanh((jetzt - dreht(z)) / grenze)
            return w
    schwanz_stellen(fig, p, stell, t, dauer, bahn)
    p.boden = p.passen = False
    return p


def clip(keys, trommeln=(), bahn=None, kreis=None):
    """keys: Liste der Schluessel; liefert fn(fig, t, dauer). trommeln: (Arm 'al_' oder 'ar_', Beginn, Dauer), einmal mit den Krallen.
    kreis: (Gierkurve, (l_vor, l_seit)) dreht die ganze Figur auf dem Zehenballen des linken Fusses, der dort stehen muss."""
    def fn(fig, t, dauer):
        def stell(z, nur=None):
            k = lesen(keys, z, dauer, nur)
            if nur:
                return k
            for a, von, lang in trommeln:
                if von < z < von + lang:
                    k[a + 'spiel'] = (z - von) / lang
            return k
        return stellen(fig, stell, t, dauer, bahn, kreis)
    return fn


def halten(von, bis, **w):
    return [(von, w), (bis, w)]


def zucken(t, name, ruhe, weit, n=3, takt=0.11):
    """Kurzes Zittern (Kragen, Kopf)."""
    return [(t + i * takt, {name: ruhe + weit * (1 if i % 2 else -1)}) for i in range(n * 2)] + [(t + 2 * n * takt, {name: ruhe})]


# =============================================================================
# Ruhe
# =============================================================================
LINKS = dict(x=0.036, b_dreh=3.0, b_seit=-6.5, seit=1.5, dreh=2.0)      # Gewicht auf dem linken Bein
RECHTS = {n: RUHE[n] for n in LINKS}

# Teil 1: hellwacher Blick zur Seite, der Kragen geht auf und zittert; dann ein Blick von oben auf den Betrachter, die Schwanzspitze zuckt.
idle = clip([
    (0.7, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)), (1.05, dict(k_dreh=27, k_seit=7, kopf=-3, kragen=-6)), *zucken(1.2, 'kragen', -4, 3.5),
    (2.5, dict(k_dreh=25, k_seit=6, kopf=-2, kragen=0)),
    (3.1, dict(k_dreh=-24, k_seit=-6, kopf=4, kragen=20)), (4.3, dict(k_dreh=-26, k_seit=3, kopf=5, kragen=14)),
    (5.0, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)),
    (0.9, dict(s_quer=0, s_hoch=5)), (1.9, dict(s_quer=-10, s_hoch=10)), (3.0, dict(s_quer=8, s_hoch=8)), (4.2, dict(s_quer=0, s_hoch=6)), (5.0, dict(s_quer=0, s_hoch=5)),
    (2.7, dict(s_zuck=0)), (3.4, dict(s_zuck=12)), (4.1, dict(s_zuck=12)), (4.9, dict(s_zuck=0))])

# Teil 2: verlagert das Gewicht auf das andere (linke) Bein, setzt den rechten Fuss locker vor, klopft ungeduldig mit den Fusskrallen
# und mustert den Betrachter; der Schwanz peitscht einmal (Nutzerwahl 2026-12-24, vorher ein gespiegelter Hueftwechsel).
def _klopfen(*zeiten, weit=30.0):
    """Zehen hoch und wieder auf den Boden, Ballen und Ferse bleiben stehen; `zeiten` ist das Aufschlagen."""
    aus = []
    for z in zeiten:
        aus += [(z - 0.25, dict(r_spitz=0.0)), (z - 0.09, dict(r_spitz=-weit)), (z, dict(r_spitz=0.0))]
    return aus


VORGESETZT = dict(r_vor=0.105, r_seit=0.045)
idle_b = clip([
    # hinueber auf das linke Bein, der rechte Fuss kommt nach vorn
    (0.2, dict(RECHTS, z=0.004)), (1.0, dict(LINKS, z=-0.006)), (1.6, dict(LINKS, x=0.044, z=0.002, hohl=1.2, vor=-3)),
    (0.6, dict(r_vor=RUHE['r_vor'], r_seit=RUHE['r_seit'], r_hoch=0.0, r_roll=0.0, r_spitz=0.0)), (0.85, dict(r_hoch=0.055, r_roll=26.0, r_spitz=16.0)),
    (1.2, dict(VORGESETZT, r_hoch=0.0, r_roll=0.0, r_spitz=0.0)),
    (0.3, arm('l', ANG)), (0.9, arm('l', WEG)), (1.5, arm('l', LANG)), (0.5, arm('r', LANG)), (1.1, arm('r', WEG)), (1.75, arm('r', ANG)),
    # klopft, der Kopf geht schraeg zum Betrachter
    *_klopfen(2.10, 2.42, 2.74, 3.06), *_klopfen(4.02, 4.34, 4.66), *_klopfen(5.75, weit=36.0),
    (0.9, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)), (1.7, dict(k_dreh=-26, k_seit=-7, kopf=4, kragen=14)), (3.2, dict(k_dreh=-28, k_seit=-8, kopf=5, kragen=12)),
    # Atem holen, der Schwanz peitscht, der Kragen faehrt dabei auf
    (3.45, dict(hohl=1.2, vor=-3)), (3.8, dict(hohl=1.32, vor=-5)), (4.8, dict(hohl=1.2, vor=-3)),
    (4.95, dict(k_dreh=-28, k_seit=-8, kopf=5, kragen=14)), (5.25, dict(k_dreh=-24, k_seit=5, kopf=-3, kragen=-6)), (6.1, dict(k_dreh=-24, k_seit=5, kopf=-3, kragen=0)),
    (0.3, dict(s_quer=0, s_hoch=5)), (1.2, dict(s_quer=-12, s_hoch=11)), (2.3, dict(s_quer=5, s_hoch=7)), (3.8, dict(s_quer=0, s_hoch=6, s_amp=13)),
    (4.75, dict(s_quer=-24, s_hoch=20, s_amp=3)), (5.10, dict(s_quer=36, s_hoch=16)), (5.55, dict(s_quer=-9, s_hoch=9, s_amp=4)), (6.2, dict(s_quer=3, s_hoch=7)), (7.2, dict(s_quer=0, s_hoch=5, s_amp=13)),
    # zurueck: erst der Fuss, dann in einem Zug die Huefte
    (6.1, dict(LINKS, x=0.044, z=0.002, hohl=1.2, vor=-3)), (7.3, dict(RECHTS, z=0.004, hohl=1.0, vor=0)),
    (6.0, dict(VORGESETZT, r_hoch=0.0, r_roll=0.0, r_spitz=0.0)), (6.3, dict(r_hoch=0.05, r_roll=24.0, r_spitz=14.0)),
    (6.65, dict(r_vor=RUHE['r_vor'], r_seit=RUHE['r_seit'], r_hoch=0.0, r_roll=0.0, r_spitz=0.0)),
    (6.0, arm('r', ANG)), (6.6, arm('r', WEG)), (7.3, arm('r', LANG)), (5.8, arm('l', LANG)), (6.5, arm('l', WEG)), (7.2, arm('l', ANG)),
    (7.4, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22))])

# Teil 3, der ruhige (Nutzervorgabe 2026-12-24): eine Koenigin, die wartet. Drei Atemzuege im Tempo von idle (je 2,75 s), der mittlere tief; der Kragen legt
# sich dabei an und oeffnet sich beim Ausatmen, der Blick geht einmal langsam zur Seite und nach unten, der Schwanz zieht einen weiten Bogen.
# Gewicht, Fuesse und Krallen bleiben, wo sie sind; die Arme geben nur mit dem Atem nach.
idle_c = clip([
    (2.7, dict(vor=0, hohl=1.0, hals=0)), (4.15, dict(vor=-3.6, hohl=1.14, hals=-1.5)), (5.9, dict(vor=0.8, hohl=0.98, hals=0.5)), (7.4, dict(vor=0, hohl=1.0, hals=0)),
    (0.7, dict(kragen=22)), (3.5, dict(kragen=35)), (5.9, dict(kragen=13)), (7.8, dict(kragen=22)),
    (0.6, dict(k_dreh=0, k_seit=0, kopf=0)), (3.2, dict(k_dreh=14, k_seit=3, kopf=6)), (4.7, dict(k_dreh=13, k_seit=2, kopf=7)), (7.6, dict(k_dreh=0, k_seit=0, kopf=0)),
    (0.8, dict(dreh=-3, x=-0.034, b_seit=6.5)), (3.8, dict(dreh=-1, x=-0.038, b_seit=7.2)), (7.4, dict(dreh=-3, x=-0.034, b_seit=6.5)),
    (0.3, dict(s_quer=0, s_seit=-8, s_bogen=-6, s_hoch=5, s_amp=13)), (2.7, dict(s_quer=-11, s_seit=-14, s_hoch=8, s_amp=8)), (3.1, dict(s_bogen=-10)),
    (5.6, dict(s_quer=8, s_seit=-3, s_hoch=7, s_amp=8)), (6.0, dict(s_bogen=-2)), (7.6, dict(s_quer=0, s_seit=-8, s_bogen=-6, s_hoch=5, s_amp=13)),
    # die Arme bleiben senkrecht haengen, waehrend die Brust sich hebt, einen Augenblick spaeter als sie
    (2.8, arm('l', ANG)), (4.3, arm('l', ANG, vor=-17.5, beuge=59)), (6.0, arm('l', ANG, vor=-13.5)), (7.5, arm('l', ANG)),
    (2.8, arm('r', LANG)), (4.35, arm('r', LANG, vor=-39.5)), (6.1, arm('r', LANG, vor=-32.3)), (7.6, arm('r', LANG))])

# =============================================================================
# Einlagen
# =============================================================================
# Hebt die linke Hand vors Gesicht, spreizt die Finger, dreht sie, laesst sie fallen und sieht den Betrachter von oben herab an.
VORM = dict(ab=22, vor=56, dreh=30, beuge=104, udreh=10, knick=-12)
claws = clip([
    (0.3, arm('l', ANG)), (0.9, arm('l', ab=26, vor=6, dreh=24, beuge=84)), (1.6, arm('l', VORM, krumm=26, spreiz=0, hdreh=0)),
    (0.6, dict(k_dreh=0, k_seit=0, kopf=0, hals=0)), (1.6, dict(k_dreh=14, k_seit=8, kopf=6, hals=2)),
    (2.3, arm('l', VORM, krumm=-10, spreiz=13)), (2.7, dict(al_krumm=-6, al_spreiz=11)),
    (2.9, dict(al_hdreh=0, k_seit=8)), (4.3, dict(al_hdreh=-85, al_krumm=6, al_spreiz=8, k_seit=-5, k_dreh=12)), (4.8, arm('l', VORM, hdreh=-85, krumm=14)),
    # weg damit
    (5.15, arm('l', ab=40, vor=26, beuge=70, dreh=14, knick=-34, hdreh=-30, krumm=-12, spreiz=12)), (5.7, arm('l', ab=34, vor=-10, beuge=48, dreh=14, udreh=6, knick=22)),
    (6.4, arm('l', ANG, hdreh=0, krumm=0, spreiz=0)),
    (4.8, dict(k_dreh=12, kopf=6, hals=2, kragen=24)), (5.3, dict(k_dreh=-29, k_seit=-6, kopf=-9, hals=-5, kragen=2)), (6.3, dict(k_dreh=-29, k_seit=-6, kopf=-8, hals=-5, kragen=4)),
    (7.1, dict(k_dreh=0, k_seit=0, kopf=0, hals=0, kragen=22)),
    (0.6, dict(x=-0.034, hohl=1.0, b_seit=6.5, l_roll=0)), (1.7, dict(x=-0.044, hohl=1.25, b_seit=9, l_roll=16, dreh=-7)), (4.8, dict(x=-0.044, hohl=1.25, b_seit=9, l_roll=16, dreh=-7)),
    (6.3, dict(x=-0.034, hohl=1.0, b_seit=6.5, l_roll=0, dreh=-3)),
    (4.9, dict(s_quer=0, s_hoch=5)), (5.4, dict(s_quer=22, s_hoch=20)), (6.1, dict(s_quer=-10, s_hoch=8)), (6.8, dict(s_quer=0, s_hoch=5))],
    [('al_', 2.7, 1.15)])


# Dreht sich in einem Zug auf dem Zehenballen des linken Fusses (Nutzervorgabe 2026-12-26: schwungvoll statt Trippelschritte). Holt gegen die
# Drehrichtung aus, die Huefte faehrt ueber den Ballen, der Kopf haelt den Blick und schnellt herum; der Rumpf dreht ueber und bleibt im Blick ueber die Schulter.
PLATZ = (0.095, -0.050)          # (l_vor, l_seit): hier steht der linke Fuss beim Drehen, etwas weiter innen als in der Ruhe


def _blick(dreht, t0, t1, runden=1, n=36):
    """Kopf je Runde: haelt den Blick nach vorn, schnellt herum und ist vor dem Koerper wieder da."""
    folge = [(0.0, 0.0), (62.0, -58.0), (150.0, 46.0), (290.0, 52.0), (360.0, 0.0)]
    keys = []
    for i in range(1, n):
        t = t0 + (t1 - t0) * i / n
        g = dreht(t)
        keys.append((t, dict(k_dreh=fluss(folge, g - 360.0 * min(runden - 1, int(g // 360.0))))))
    return keys


TURN_DAUER = 7.0
_turn_kreis = schwung(1.28, 1.62, 360.0)
_steht = dict(l_vor=PLATZ[0], l_seit=PLATZ[1])
turn = clip([
    # der linke Fuss kommt unter sie
    (0.30, dict(l_vor=RUHE['l_vor'], l_seit=RUHE['l_seit'], l_hoch=0.0, l_spitz=0.0, l_roll=0.0)), (0.53, dict(l_hoch=0.070, l_spitz=11.0, l_roll=22.0)),
    (0.76, dict(_steht, l_hoch=0.0, l_spitz=0.0, l_roll=0.0)),
    # ausholen: tief, nach rechts aufgezogen; dann hinauf auf den Ballen
    (0.25, dict(x=-0.034, y=0.0, z=0.004, vor=0, hohl=1.0, dreh=-3, b_dreh=-7, b_seit=6.5, seit=-1.5)),
    (1.08, dict(x=-0.040, y=-0.030, z=-0.085, vor=5, hohl=1.05, dreh=-38, b_dreh=-20, b_seit=2, seit=2)),
    (1.55, dict(x=0.078, y=-0.105, z=0.075, vor=0, hohl=1.30, dreh=8, b_dreh=2, b_seit=0, seit=0)),
    (1.05, dict(l_roll=0.0, l_hoch=0.0)), (1.46, dict(l_roll=28.0, l_hoch=0.005)), (2.50, dict(l_roll=26.0, l_hoch=0.005)), (2.92, dict(l_roll=0.0, l_hoch=0.0)),
    (2.25, dict(x=0.078, y=-0.105, z=0.072, vor=0, hohl=1.30, dreh=6, b_dreh=2, b_seit=0, seit=0)),
    # rechtes Bein: stoesst ab, liegt eng an, setzt hinten auf
    (1.10, dict(r_vor=RUHE['r_vor'], r_seit=RUHE['r_seit'], r_hoch=0.0, r_roll=0.0, r_spitz=0.0)), (1.30, dict(r_roll=34.0, r_spitz=0.0, r_hoch=0.006)),
    (1.42, dict(r_vor=0.0, r_seit=0.045)),
    (1.62, dict(r_vor=0.14, r_seit=-0.015, r_hoch=0.45, r_roll=48.0, r_spitz=78.0)), (2.25, dict(r_vor=0.14, r_seit=-0.015, r_hoch=0.43, r_roll=48.0, r_spitz=78.0)),
    (2.80, dict(r_vor=RUHE['r_vor'], r_seit=RUHE['r_seit'], r_hoch=0.0, r_roll=16.0, r_spitz=0.0)), (3.05, dict(r_roll=0.0)),
    # faengt sich weich, der Rumpf dreht ueber: Blick ueber die Schulter
    (2.95, dict(x=-0.020, y=-0.040, z=-0.050, vor=0, hohl=1.15, dreh=20, b_dreh=10, b_seit=7)), (3.35, dict(x=-0.040, y=-0.010, z=-0.010, dreh=42, b_dreh=17, b_seit=9, hohl=1.35, seit=-3)),
    (3.85, dict(dreh=34, b_dreh=13)), (4.70, dict(x=-0.040, y=-0.006, z=-0.004, dreh=36, b_dreh=14, b_seit=9, hohl=1.35, seit=-3)), (6.0, {n: RUHE[n] for n in ('x', 'y', 'z', 'dreh', 'b_dreh', 'b_seit', 'hohl', 'seit')}),
    # Kopf
    (0.25, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)), (0.95, dict(k_dreh=20, k_seit=0, kopf=0, kragen=34)), (1.28, dict(k_dreh=22)), *_blick(_turn_kreis, 1.42, 2.80),
    (3.10, dict(k_dreh=-34, k_seit=0, kopf=0)), (3.50, dict(k_dreh=-72, k_seit=-5, kopf=-3, kragen=4)), *zucken(3.65, 'kragen', -2, 4.0), (4.75, dict(k_dreh=-68, k_seit=3, kopf=-4, kragen=4)),
    (6.0, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)),
    # Arme: weit auf im Ausholen, nah am Koerper in der Drehung, offen im Auslauf
    (0.25, arm('l', ANG)), (1.08, arm('l', ab=46, vor=34, dreh=14, beuge=46, knick=-14, krumm=-6, spreiz=6)), (1.58, arm('l', ab=30, vor=34, dreh=30, beuge=78, knick=8, krumm=10, spreiz=2)),
    (2.35, arm('l', ab=32, vor=32, dreh=28, beuge=74, knick=6, krumm=10, spreiz=2)), (2.95, arm('l', ab=60, vor=-10, dreh=4, beuge=30, knick=-18, krumm=-6, spreiz=8)),
    (3.60, arm('l', ab=40, vor=-20, dreh=8, beuge=40, knick=-6, krumm=0, spreiz=3)), (4.70, arm('l', ab=36, vor=-20, dreh=10, beuge=44, knick=-2)), (5.9, arm('l', ANG, krumm=0, spreiz=0)),
    (0.25, arm('r', LANG)), (0.60, arm('r', ab=36, vor=-34, beuge=26, knick=-10)), (1.08, arm('r', ab=62, vor=-40, dreh=0, beuge=24, knick=-20, krumm=-6, spreiz=6)),
    (1.58, arm('r', ab=30, vor=22, dreh=26, beuge=66, knick=4, krumm=10, spreiz=2)), (2.35, arm('r', ab=32, vor=18, dreh=24, beuge=62, knick=2, krumm=10, spreiz=2)),
    (2.95, arm('r', ab=56, vor=10, dreh=6, beuge=30, knick=-16, krumm=-6, spreiz=8)), (3.60, arm('r', ab=36, vor=-4, dreh=4, beuge=30, knick=-6, krumm=0, spreiz=3)),
    (4.70, arm('r', ab=33, vor=-10, dreh=4, beuge=28, knick=-4)), (5.35, arm('r', WEG)), (6.0, arm('r', LANG, krumm=0, spreiz=0)),
    # Schwanz: mit aufgezogen, hebt sich in der Drehung, schwingt aus
    (0.25, dict(s_hoch=5, s_quer=0, s_amp=13)), (1.05, dict(s_hoch=16, s_quer=-20, s_amp=4)), (1.65, dict(s_hoch=34, s_quer=-4, s_amp=3)), (2.35, dict(s_hoch=32, s_quer=-4)),
    (2.95, dict(s_hoch=20, s_quer=22)), (3.55, dict(s_hoch=12, s_quer=-10, s_amp=5)), (4.25, dict(s_hoch=9, s_quer=5)), (5.0, dict(s_quer=0, s_hoch=7)), (6.0, dict(s_hoch=5, s_amp=13)),
    # der linke Fuss gleitet nach vorn zurueck
    (4.75, dict(_steht, l_hoch=0.0, l_spitz=0.0)), (5.07, dict(l_hoch=0.055, l_spitz=9.0)), (5.40, dict(l_vor=RUHE['l_vor'], l_seit=RUHE['l_seit'], l_hoch=0.0, l_spitz=0.0))],
    kreis=(_turn_kreis, PLATZ))


# Erstarrt, nur die Schwanzspitze zuckt; der Kopf ruckt herum, sie duckt sich wie vor dem Sprung und richtet sich gelassen auf.
TIEF = dict(z=-0.245, y=0.045, x=-0.010, vor=37, hohl=1.0, b_seit=1.5, b_dreh=0, dreh=4, seit=0, hals=10, kopf=0, r_roll=26, l_roll=6)
stalk = clip([
    (0.2, dict(k_dreh=0, kragen=22)), (0.7, dict(kragen=12)), (1.0, dict(k_dreh=0, k_seit=0)), (1.16, dict(k_dreh=24, k_seit=4)), (1.65, dict(k_dreh=24, k_seit=4)), (1.8, dict(k_dreh=33, k_seit=-7, kopf=3)),
    (2.3, dict(kragen=12, k_dreh=33, k_seit=-7)),
    (2.2, {n: RUHE[n] for n in TIEF}), (3.7, dict(TIEF, kragen=44, k_dreh=24, k_seit=0)),
    # lauert: ganz langsam vor und zurueck
    (4.5, dict(TIEF, x=0.022, dreh=9, k_dreh=20, y=0.030)), (5.3, dict(TIEF, x=-0.022, dreh=-3, k_dreh=28, y=0.020, z=-0.265)), (5.75, dict(TIEF, y=0.050, k_dreh=26, kragen=44, z=-0.265)),
    # doch nicht der Muehe wert
    (7.3, dict({n: RUHE[n] for n in TIEF}, hohl=1.25, hals=-4, kopf=-6, k_dreh=-26, k_seit=-5, kragen=6)), (8.0, dict(hohl=1.2, hals=-4, kopf=-6, k_dreh=-26, k_seit=-5, kragen=6)), (8.8, dict(hohl=1.0, hals=0, kopf=0, k_dreh=0, k_seit=0, kragen=22)),
    (2.0, arm('l', ANG)), (2.7, arm('l', ab=42, vor=8, dreh=16, beuge=80, knick=-8)), (3.7, arm('l', ab=40, vor=16, dreh=20, beuge=88, knick=-26, krumm=24, spreiz=9)), (5.75, arm('l', ab=40, vor=16, dreh=20, beuge=88, knick=-26, krumm=24, spreiz=9)), (6.6, arm('l', ab=42, vor=4, dreh=16, beuge=76, knick=0, krumm=4, spreiz=1)), (7.5, arm('l', ANG, krumm=0, spreiz=0)),
    (2.2, arm('r', LANG)), (3.0, arm('r', ab=34, vor=-26, beuge=40)), (3.8, arm('r', ab=38, vor=-40, beuge=52, knick=-22, krumm=20, spreiz=9)), (5.75, arm('r', ab=38, vor=-40, beuge=52, knick=-22, krumm=20, spreiz=9)), (7.4, arm('r', LANG, krumm=0, spreiz=0)),
    # der Schwanz erstarrt; dann schlaegt das hintere gute Drittel deutlich hin und her, immer schneller, der vordere Teil bleibt ruhig (Vorgabe);
    # kurz vor dem Sprung haelt es still und zittert nur
    (0.2, dict(s_amp=13, s_zuck=0, s_ende=0, s_hoch=5, s_roll=0)), (0.8, dict(s_amp=3, s_zuck=0, s_ende=0, s_hoch=7, s_roll=3)), (1.15, dict(s_ende=42)), (1.55, dict(s_ende=-38)), (2.0, dict(s_ende=0)),
    (2.2, dict(s_hoch=7, s_roll=3, s_ende=0)), (2.75, dict(s_ende=-55)), (3.4, dict(s_ende=62)), (3.7, dict(s_hoch=22, s_roll=9)), (3.95, dict(s_ende=-64)), (4.4, dict(s_ende=66)), (4.8, dict(s_ende=-64)), (5.15, dict(s_ende=60)),
    (5.5, dict(s_ende=0, s_zuck=0)), (5.75, dict(s_hoch=24, s_roll=11, s_zuck=16)), (6.15, dict(s_zuck=10, s_ende=0)),
    (6.8, dict(s_ende=-34, s_zuck=0)), (7.5, dict(s_hoch=5, s_roll=0, s_ende=16)), (8.2, dict(s_ende=0, s_amp=13))])


# Holt Luft, stoesst eine kleine Flamme aus (GLUT, zeichnet ShamanStage) und wischt sich mit dem Handruecken ueber das Maul.
GLUT = (1.75, 2.75)
_ember = clip([
    (0.2, dict(vor=0, hohl=1.0, hals=0, kopf=0, k_dreh=0, maul=1.5, kragen=22, y=0, z=0.004, l_roll=0)),
    (1.45, dict(vor=-9, hohl=1.4, hals=-12, kopf=-12, k_dreh=6, maul=6, kragen=42, y=0.030, z=0.012, l_roll=22)),
    (1.80, dict(vor=16, hohl=1.05, hals=10, kopf=-3, k_dreh=20, maul=33, kragen=-12, y=-0.035, z=-0.040, l_roll=0, r_roll=22)),
    *zucken(1.9, 'kragen', -10, 2.0, n=3, takt=0.12), (2.70, dict(vor=17, hohl=1.05, hals=10, kopf=-4, k_dreh=10, maul=30, kragen=-10, y=-0.038, z=-0.042, r_roll=22)),
    (3.15, dict(maul=3, kragen=18)), (3.6, dict(vor=0, hohl=1.1, hals=2, kopf=2, k_dreh=-8, y=0, z=0.002, r_roll=0)), (4.9, dict(vor=0, hohl=1.1, hals=2, kopf=2, k_dreh=-14, k_seit=-5, maul=2.5)),
    (5.5, dict(k_dreh=-28, k_seit=-6, kopf=-6, kragen=6)), (6.1, dict(k_dreh=-28, k_seit=-6, kopf=-6, kragen=6)), (7.0, dict(k_dreh=0, k_seit=0, kopf=0, hals=0, hohl=1.0, maul=1.5, kragen=22)),
    (0.3, arm('l', ANG)), (1.45, arm('l', ab=40, vor=-26, dreh=8, beuge=44, knick=-24, spreiz=8)), (1.85, arm('l', ab=34, vor=-44, dreh=0, beuge=26, knick=-28, spreiz=10)), (2.7, arm('l', ab=34, vor=-44, dreh=0, beuge=26, knick=-28, spreiz=10)), (3.7, arm('l', ANG, spreiz=0)),
    (0.3, arm('r', LANG)), (1.45, arm('r', ab=38, vor=-30, beuge=30, knick=-24, spreiz=8)), (1.85, arm('r', ab=34, vor=-46, beuge=26, knick=-28, spreiz=10)), (2.7, arm('r', ab=34, vor=-46, beuge=26, knick=-28, spreiz=10)),
    (3.4, arm('r', ab=36, vor=10, dreh=14, beuge=86, knick=0, spreiz=0, krumm=10)), (4.9, arm('r', ab=36, vor=10, dreh=14, beuge=86, knick=0, krumm=10)), (5.6, arm('r', ab=36, vor=-12, beuge=50, dreh=6)), (6.5, arm('r', LANG, krumm=0)),
    (0.5, dict(s_quer=0)), (1.4, dict(s_hoch=5, s_quer=-9)), (1.9, dict(s_hoch=30, s_roll=4)), (2.05, dict(s_quer=11)), (2.7, dict(s_hoch=28, s_roll=4, s_quer=-9)), (3.4, dict(s_quer=6)), (3.9, dict(s_hoch=5, s_roll=0)), (4.3, dict(s_quer=0))])


def ember(fig, t, dauer):
    from menue_clips import greifen, huelle, stufe
    p = _ember(fig, t, dauer)
    u = huelle(t, 3.25, 4.05, 4.75, 5.35)
    if u > 0.0:                                     # Handruecken an der Schnauze entlang, von links nach rechts
        w = stufe(4.0, 4.75, t)
        fig._legen(p, p.ort)
        kopf = fig.starr('head')
        maul = kopf @ (V(MAUL) + V((0.045 - 0.10 * w, -0.045, 0.0)))
        dreh = kopf.to_3x3()
        greifen(fig, p, -1, maul - (dreh @ V((0.9, -0.1, 0.15))) * 0.085, u, (-0.9, 0.0, -0.6), dreh @ V((1.0, 0.0, 0.15)), dreh @ V((0.0, -1.0, 0.0)), fig.arm_punkte(-1))
    return p


# Vorn tief, die Huefte hoch, die Arme lang nach vorn; dann rollt sie sich Wirbel fuer Wirbel auf.
stretch = clip([
    (0.3, dict(vor=0, lende=0, hohl=1.0, y=0, z=0.004, hals=0, kopf=0, b_seit=6.5, b_dreh=-7, dreh=-3, x=-0.034, seit=-1.5)),
    (1.3, dict(vor=-10, hohl=1.35, hals=-10, kopf=-8, z=0.010, b_seit=3)),
    (3.0, dict(vor=50, lende=46, hohl=1.25, y=0.150, z=-0.030, hals=-4, kopf=-6, b_seit=0, b_dreh=0, dreh=0, x=-0.006, seit=0, maul=3)),
    (3.9, dict(vor=54, lende=52, y=0.170, z=-0.040, kopf=-10, maul=20, kragen=40, x=0.012)), (4.7, dict(vor=52, lende=52, y=0.165, z=-0.036, maul=16, kragen=36, x=-0.014)),
    (5.2, dict(maul=3, hals=16, kopf=30)), (6.0, dict(lende=26, vor=44, y=0.085, z=-0.04, hals=24, kopf=36, x=-0.02)), (6.9, dict(lende=0, vor=18, y=0.02, z=0.0, hals=20, kopf=26, b_seit=5, b_dreh=-5)),
    (7.8, dict(vor=-6, hohl=1.3, hals=-6, kopf=-8, z=0.010, kragen=-4, x=-0.034, b_seit=6.5, b_dreh=-7, dreh=-3, seit=-1.5)), (8.5, dict(vor=-4, hohl=1.2, hals=-4, kopf=-5, kragen=2)), (9.4, dict(vor=0, hohl=1.0, hals=0, kopf=0, kragen=22, z=0.004, maul=1.5)),
    (0.3, arm('l', ANG)), (1.3, arm('l', ab=44, vor=6, dreh=6, beuge=40, knick=-10)), (2.2, arm('l', ab=34, vor=70, dreh=0, beuge=26, knick=-16)), (3.0, arm('l', ab=22, vor=150, dreh=0, beuge=12, knick=-28, spreiz=12, krumm=-8)),
    (3.9, arm('l', ab=20, vor=166, beuge=6, knick=-34, spreiz=15, krumm=-10)), (4.7, arm('l', ab=20, vor=166, beuge=6, knick=-34, spreiz=15, krumm=-10)), (6.0, arm('l', ab=24, vor=44, beuge=20, knick=8, spreiz=0, krumm=8)), (7.0, arm('l', ab=26, vor=4, beuge=30, knick=10)), (8.4, arm('l', ANG, krumm=0, udreh=6)),
    (0.3, arm('r', LANG)), (1.3, arm('r', ab=42, vor=-6, beuge=34, knick=-10)), (2.2, arm('r', ab=34, vor=66, beuge=26, knick=-16)), (3.0, arm('r', ab=22, vor=146, beuge=12, knick=-28, spreiz=12, krumm=-8)),
    (3.9, arm('r', ab=20, vor=162, beuge=6, knick=-34, spreiz=15, krumm=-10)), (4.7, arm('r', ab=20, vor=162, beuge=6, knick=-34, spreiz=15, krumm=-10)), (6.0, arm('r', ab=28, vor=30, beuge=20, knick=8, spreiz=0, krumm=8)), (7.0, arm('r', ab=30, vor=-14, beuge=24, knick=8)), (8.4, arm('r', LANG, krumm=0)),
    (1.3, dict(s_hoch=5, s_roll=0, s_quer=0)), (3.0, dict(s_hoch=34, s_roll=12)), (3.9, dict(s_hoch=40, s_roll=14, s_quer=10)), (4.7, dict(s_hoch=40, s_roll=14, s_quer=-10)), (6.2, dict(s_hoch=22, s_roll=6, s_quer=0)), (7.6, dict(s_hoch=8, s_roll=0)), (8.8, dict(s_hoch=5))])


# Fuehrt den Schwanz in weitem Bogen um die rechte Huefte nach vorn, haelt das Ende mit der linken Hand, streicht mit der rechten
# darueber und wirft ihn wieder zurueck. Punkte im Koerperraum ab dem Ansatz.
HINTEN = [(-0.06, 0.28, 0.88), (-0.16, 0.42, 0.72), (-0.27, 0.54, 0.55), (-0.36, 0.66, 0.40), (-0.42, 0.80, 0.28), (-0.46, 0.95, 0.24)]
AUSGESTRECKT = [(-0.15, 0.29, 0.93), (-0.36, 0.34, 0.88), (-0.56, 0.27, 0.86), (-0.68, 0.09, 0.89), (-0.69, -0.12, 0.96), (-0.60, -0.29, 1.05)]
VORN = [(-0.14, 0.23, 0.91), (-0.29, 0.13, 0.87), (-0.345, -0.05, 0.91), (-0.29, -0.27, 1.00), (-0.13, -0.42, 1.07), (0.04, -0.48, 1.12), (0.13, -0.53, 1.20), (0.15, -0.56, 1.32)]
STREICHT = ((2.75, 3.65), (4.05, 4.95))         # zwei Zuege mit der rechten Hand
LOS = 5.35


def _gleich(punkte, n=12):
    """Gleich viele Punkte je Linie, damit man zwischen ihnen mischen kann."""
    p = [np.array(q) for q in punkte]
    w = np.concatenate([[0.0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(p, p[1:])])]) / 1.0
    return [V([float(np.interp(x, w, [q[j] for q in p])) for j in range(3)]) for x in np.linspace(0.0, w[-1], n)]


def _bahn_tail(t):
    from menue_clips import stufe
    if t < 0.4 or t > LOS + 1.6:
        return None
    # ein- und ausgeblendet wird nur hinter ihr: von vorn direkt in die Ruhe waere der Weg der Spitze zweideutig, sie klappt dann um
    anteil = [stufe(0.42 + 0.02 * i, 1.0 + 0.02 * i, t) * (1.0 - stufe(LOS + 0.70 + 0.02 * i, LOS + 1.30 + 0.02 * i, t)) for i in range(GLIEDER)]
    aus = stufe(0.65, 1.55, t) * (1.0 - stufe(LOS + 0.22, LOS + 0.95, t))
    vorn = stufe(1.30, 2.35, t) * (1.0 - stufe(LOS, LOS + 0.50, t))
    zieht = sum(math.sin(math.pi * min(1.0, max(0.0, (t - a) / (b - a)))) for a, b in STREICHT)
    # atmet mit und gibt unter der streichenden Hand nach, die Spitze spielt
    spiel = [q + V((0.012 * math.sin(2.1 * t - 0.5 * i), 0.0, 0.010 * math.sin(2.6 * t - 0.6 * i) - 0.014 * zieht)) * (i / 11.0) for i, q in enumerate(_gleich(VORN))]
    return [(_gleich(HINTEN), 1.0 - aus), (_gleich(AUSGESTRECKT), aus - vorn), (spiel, vorn)], anteil


_tail = clip([
    (0.2, dict(s_hoch=5, s_quer=0, s_amp=13)), (1.1, dict(s_hoch=30, s_quer=8, s_amp=5)), (LOS + 0.3, dict(s_hoch=26, s_quer=10, s_amp=5)), (LOS + 1.05, dict(s_quer=-9, s_hoch=18)),
    (LOS + 1.65, dict(s_quer=6, s_hoch=10)), (LOS + 2.25, dict(s_quer=0, s_hoch=5, s_amp=13)),
    (0.3, dict(dreh=-3, b_dreh=-7, k_dreh=0, k_seit=0, kopf=0, hals=0, x=-0.034, b_seit=6.5, hohl=1.0)), (1.2, dict(dreh=-14, k_dreh=-30, kopf=4)), (2.3, dict(dreh=-4, b_dreh=-7, k_dreh=-16, k_seit=-5, kopf=16, hals=8, x=-0.030, b_seit=7)),
    (3.6, dict(k_dreh=-6, k_seit=4, kopf=19)), (4.2, dict(k_dreh=-18, k_seit=-5, kopf=16)), (LOS - 0.25, dict(dreh=-2, k_dreh=-2, k_seit=5, kopf=19, hals=8, x=-0.030, b_seit=7)),
    (LOS + 0.35, dict(dreh=8, b_dreh=2, k_dreh=10, k_seit=0, kopf=-4, hals=-3, x=-0.034, b_seit=7, hohl=1.2, kragen=4)),
    (LOS + 1.1, dict(dreh=-6, b_dreh=-4, k_dreh=-27, k_seit=-6, kopf=-6, kragen=4)), (LOS + 1.8, dict(k_dreh=-25, k_seit=-5, kopf=-5, kragen=8, hohl=1.15)), (LOS + 2.6, dict(dreh=-3, b_dreh=-7, k_dreh=0, k_seit=0, kopf=0, hals=0, hohl=1.0, kragen=22, b_seit=6.5)),
    # links: wartet offen vor dem Bauch, bis der Schwanz kommt
    (0.4, arm('l', ANG)), (1.5, arm('l', ab=30, vor=14, dreh=16, beuge=72, knick=0)), (2.4, arm('l', ab=26, vor=26, dreh=20, beuge=80, knick=0, krumm=16)), (LOS - 0.1, arm('l', ab=26, vor=26, dreh=20, beuge=80, knick=0, krumm=16)),
    (LOS + 0.35, arm('l', ab=46, vor=16, dreh=4, beuge=44, knick=-24, krumm=-6, spreiz=10)), (LOS + 1.3, arm('l', ab=34, vor=-10, dreh=12, beuge=52, knick=4, krumm=0, spreiz=0)), (LOS + 2.1, arm('l', ANG)),
    # rechts: hebt sich ueber den Schwanz und kommt von oben darauf
    (0.15, arm('r', LANG)), (0.75, arm('r', ab=62, vor=-22, beuge=38, dreh=4)), (1.35, arm('r', ab=78, vor=10, beuge=62, dreh=8)), (2.4, arm('r', ab=52, vor=34, beuge=70, dreh=14, krumm=4)), (LOS - 0.1, arm('r', ab=52, vor=34, beuge=70, dreh=14, krumm=4)),
    (LOS + 0.30, arm('r', ab=80, vor=20, beuge=46, dreh=6, knick=-20, krumm=-6, spreiz=10)), (LOS + 0.9, arm('r', ab=60, vor=-16, beuge=34, dreh=6, krumm=0, spreiz=0)), (LOS + 1.8, arm('r', LANG))], bahn=_bahn_tail)


def tail(fig, t, dauer):
    """Links liegt das Schwanzende in der Hand, die rechte streicht von der Huefte bis dorthin."""
    from menue_clips import greifen, huelle, stufe
    p = _tail(fig, t, dauer)
    halt = huelle(t, 1.7, 2.45, LOS - 0.05, LOS + 0.25)
    if halt > 0.0:
        fig._legen(p, p.ort)
        q, d, r = schwanz_ort(fig, 0.86)
        greifen(fig, p, 1, q + V((0.080, 0.030, -r - 0.042)), halt, (0.90, 0.10, -0.45), V((-0.88, -0.42, 0.06)), (0.15, 0.0, 1.0), fig.arm_punkte(1))
    u = huelle(t, 2.0, 2.75, LOS - 0.25, LOS + 0.15)
    if u > 0.0:
        (a, b), (c, e) = STREICHT
        w = 0.40 + 0.27 * (stufe(a, b, t) - stufe(b, c, t) + stufe(c, e, t))
        hoch = 0.05 * huelle(t, b, b + 0.14, c - 0.14, c)
        fig._legen(p, p.ort)
        q, d, r = schwanz_ort(fig, w)
        d = (d + schwanz_ort(fig, w + 0.10)[1]).normalized()        # die Finger folgen der Biegung
        greifen(fig, p, -1, q + V((0.0, 0.0, r + 0.060 + hoch)) - d * 0.075, u, (-0.8, 0.45, 0.10), d + V((0.0, 0.0, 0.04)), (0.0, 0.0, -1.0), fig.arm_punkte(-1))
    return p


# Kampftanz (Nutzervorgabe 2026-12-26: kein Halt vor der Drehung): Krallenbogen links im Ausfallschritt, Krallenbogen rechts, und dessen Schwung traegt sie
# in zwei Umdrehungen auf dem Zehenballen, erst hoch aufgerichtet, dann sinkt sie, das freie Bein lang ausgestreckt, bis in die tiefe Endpose.
def _tanz():
    kr = dict(krumm=26, spreiz=10)
    aus = dict(ab=84, vor=-16, dreh=0, beuge=44, knick=-26, **kr)            # Arm holt aus, zieht durch, liegt danach quer; hinten = der andere
    hieb = dict(ab=60, vor=56, dreh=10, beuge=26, knick=6, **kr)
    durch = dict(ab=26, vor=54, dreh=32, beuge=48, knick=22, **kr)
    hinten = dict(ab=46, vor=-46, dreh=0, beuge=30, knick=-20, **kr)
    achse = dict(x=0.078, y=-0.105)
    passe = dict(r_vor=0.14, r_seit=-0.015, r_hoch=0.45, r_roll=48.0, r_spitz=78.0)
    lang = dict(r_seit=0.30, r_vor=-0.26, r_hoch=0.17, r_roll=50.0, r_spitz=52.0)
    ende = dict(r_vor=-0.31, r_seit=0.03, r_hoch=0.008, r_roll=42.0, r_spitz=0.0)
    vorn = dict(l_vor=0.27, l_seit=0.03)
    ruhe = lambda *namen: {n: RUHE[n] for n in namen}
    k = [(0.3, ruhe('x', 'y', 'z', 'vor', 'dreh', 'b_dreh', 'b_seit', 'seit', 'hohl', 'k_dreh', 'kopf', 'hals', 'kragen', 'maul')),
         # laden, linker Bogen im Ausfallschritt
         (0.95, dict(x=-0.045, y=0.045, z=-0.090, vor=5, dreh=28, b_dreh=8, b_seit=3, k_dreh=-34, kragen=40, maul=1.5)),
         (1.48, dict(x=0.030, y=-0.110, z=-0.140, vor=20, dreh=-34, b_dreh=-12, b_seit=-2, seit=0, k_dreh=16, kragen=-10, maul=18)),
         (1.85, dict(x=0.034, y=-0.118, z=-0.146, vor=19, dreh=-42, b_dreh=-15, k_dreh=20, kragen=-4, maul=6)),
         # der rechte Bogen geht in die Drehung ueber: der Rumpf zieht vor, die Huefte steigt ueber den Ballen
         (2.22, dict(x=0.034, y=-0.135, z=-0.150, vor=14, dreh=-30, b_dreh=-12, b_seit=0, k_dreh=6)),
         (2.72, dict(dreh=34, b_dreh=10, k_dreh=-34, vor=8, kragen=-10, maul=16, z=-0.020, hohl=1.15)),
         (3.02, dict(achse, z=0.075, vor=0, b_dreh=4, hohl=1.30, maul=4)), (3.20, dict(dreh=12)), (3.60, dict(achse, z=0.072, vor=0, dreh=6, b_dreh=2, hohl=1.30, seit=0, b_seit=0, kragen=6, maul=1.5)),
         (4.25, dict(x=0.095, y=-0.150, z=-0.030, vor=3, seit=7, b_seit=-5, hohl=1.25)), (4.85, dict(x=0.080, y=-0.155, z=-0.150, vor=9, seit=6, b_seit=-3, dreh=8, b_dreh=2, hohl=1.15)),
         # Endpose: tief, ein Arm hoch vor, einer zurueck; der Rumpf dreht noch nach
         (5.45, dict(x=0.040, y=-0.090, z=-0.215, vor=20, dreh=24, b_dreh=8, b_seit=1, seit=0, hohl=1.0, kopf=-3, hals=4, kragen=-12, maul=14)),
         (6.35, dict(x=0.040, y=-0.084, z=-0.222, vor=20, dreh=27, b_dreh=9, b_seit=1, seit=0, hohl=1.0, kopf=-3, hals=4, kragen=-6, maul=5)),
         (7.30, dict(x=0.000, y=-0.020, z=-0.070, vor=6, dreh=12, b_dreh=0)), (8.45, ruhe('x', 'y', 'z', 'vor', 'dreh', 'b_dreh', 'b_seit', 'seit', 'hohl', 'kopf', 'hals', 'kragen', 'maul')),
         # linker Fuss: Ausfall, zieht sich unter sie, Ballen, am Schluss zurueck
         (1.00, dict(ruhe('l_vor', 'l_seit'), l_hoch=0.0, l_spitz=0.0)), (1.21, dict(l_hoch=0.080, l_spitz=9.0)), (1.44, dict(vorn, l_hoch=0.0, l_spitz=0.0)),
         (2.20, dict(vorn, l_hoch=0.0, l_spitz=0.0)), (2.40, dict(l_hoch=0.055, l_spitz=9.0)), (2.60, dict(_steht, l_hoch=0.0, l_spitz=0.0)),
         (2.60, dict(l_roll=0.0)), (2.98, dict(l_roll=28.0, l_hoch=0.005)), (3.80, dict(l_roll=28.0, l_hoch=0.005)), (4.80, dict(l_roll=24.0, l_hoch=0.004)), (5.36, dict(l_roll=0.0, l_hoch=0.0)),
         (7.45, dict(_steht, l_hoch=0.0, l_spitz=0.0)), (7.68, dict(l_hoch=0.055, l_spitz=9.0)), (7.95, dict(ruhe('l_vor', 'l_seit'), l_hoch=0.0, l_spitz=0.0)),
         # rechtes Bein: stoesst ab, liegt an, streckt sich lang aus, landet weit hinten
         (1.10, dict(ruhe('r_vor', 'r_seit'), r_hoch=0.0, r_roll=0.0, r_spitz=0.0)), (1.55, dict(r_roll=36.0, r_hoch=0.007)), (2.35, dict(r_roll=22.0, r_hoch=0.004)), (2.70, dict(ruhe('r_vor', 'r_seit'), r_roll=38.0, r_spitz=0.0, r_hoch=0.006)),
         (2.84, dict(r_vor=0.0, r_seit=0.045)), (3.05, passe), (3.55, passe), (4.15, lang), (4.72, dict(r_seit=0.24, r_vor=-0.40, r_hoch=0.16, r_roll=56.0, r_spitz=28.0)), (5.32, ende), (6.45, ende),
         (6.62, dict(r_hoch=0.030, r_spitz=6.0)), (6.95, dict(ruhe('r_vor', 'r_seit'), r_hoch=0.0, r_roll=8.0, r_spitz=0.0)), (7.20, dict(r_roll=0.0)),
         *_blick(_tanz_kreis, 2.92, 5.05, 2), (5.45, dict(k_dreh=-46)), (6.35, dict(k_dreh=-44)), (7.4, dict(k_dreh=-22)), (8.45, dict(k_dreh=0))]
    k += [(0.3, arm('l', ANG, krumm=0, spreiz=0)), (0.65, arm('l', ab=54, vor=-18, dreh=6, beuge=50, knick=-10)), (0.98, arm('l', aus)), (1.48, arm('l', hieb)), (1.88, arm('l', durch)),
          (2.35, arm('l', ab=48, vor=20, dreh=10, beuge=44, knick=0, **kr)), (2.75, arm('l', ab=66, vor=-26, dreh=0, beuge=30, knick=-20, **kr)),
          (3.15, arm('l', ab=104, vor=6, dreh=0, beuge=46, knick=-14, krumm=8, spreiz=4)), (3.75, arm('l', ab=100, vor=6, dreh=0, beuge=42, knick=-14, krumm=6, spreiz=6)),
          (4.60, arm('l', ab=78, vor=-6, dreh=0, beuge=20, knick=-20, krumm=-4, spreiz=9)), (5.45, arm('l', ab=48, vor=-54, dreh=0, beuge=16, knick=-28, **kr)), (6.35, arm('l', ab=46, vor=-56, dreh=0, beuge=16, knick=-28, **kr)),
          (7.3, arm('l', ab=42, vor=-30, dreh=9, beuge=36, knick=-6, krumm=6, spreiz=2)), (8.4, arm('l', ANG, krumm=0, spreiz=0)),
          (0.3, arm('r', LANG, krumm=0, spreiz=0)), (0.62, arm('r', WEG)), (1.0, arm('r', ab=42, vor=24, dreh=10, beuge=54, knick=-10, **kr)), (1.5, arm('r', hinten)), (2.05, arm('r', aus)), (2.30, arm('r', aus)),
          (2.72, arm('r', hieb)), (3.10, arm('r', durch)), (3.70, arm('r', ab=30, vor=46, dreh=28, beuge=56, knick=10, krumm=10, spreiz=4)),
          (4.60, arm('r', ab=76, vor=8, dreh=0, beuge=20, knick=-20, krumm=-4, spreiz=9)), (5.45, arm('r', ab=112, vor=26, dreh=0, beuge=48, knick=-24, **kr)), (6.35, arm('r', ab=116, vor=28, dreh=0, beuge=50, knick=-26, **kr)),
          (7.05, arm('r', ab=74, vor=22, beuge=48, knick=-14, krumm=10, spreiz=5)), (7.55, arm('r', ab=44, vor=-6, beuge=34, knick=-6, krumm=6, spreiz=2)), (8.0, arm('r', WEG, krumm=2, spreiz=0)), (8.5, arm('r', LANG, krumm=0, spreiz=0)),
          (0.3, dict(s_hoch=5, s_quer=0, s_amp=13)), (0.95, dict(s_hoch=14, s_quer=18, s_amp=4)), (1.60, dict(s_hoch=26, s_quer=-20)), (2.15, dict(s_hoch=22, s_quer=-14)), (2.80, dict(s_hoch=32, s_quer=8, s_amp=3)),
          (3.70, dict(s_hoch=34, s_quer=-4)), (4.70, dict(s_hoch=30, s_quer=-4)), (5.45, dict(s_hoch=30, s_quer=20, s_roll=5)), (6.20, dict(s_hoch=27, s_quer=-6, s_roll=5, s_amp=6)), (7.0, dict(s_quer=4, s_hoch=16)),
          (8.4, dict(s_hoch=5, s_quer=0, s_roll=0, s_amp=13))]
    return k


_tanz_kreis = schwung(2.66, 2.62, 720.0, 1.0, 1.5)
dance = clip(_tanz(), kreis=(_tanz_kreis, PLATZ))

# Bruellen, wie bisher (menue_clips.drache_natur_gesture), aus der neuen Ruhe heraus
gesture = clip([
    (1.5, dict(l_roll=16, r_roll=0, hohl=1.5, vor=-12, dreh=-8, b_dreh=-10, b_seit=7, hals=-20, kopf=-14, k_dreh=-6, seit=0, maul=5, s_hoch=10, s_seit=-14, s_bogen=-10, x=-0.03, y=0.05, z=-0.026, kragen=40)),
    (0.3, dict(s_quer=0)), (1.4, dict(s_quer=-9)), (2.1, dict(s_quer=13)), (2.7, dict(s_quer=-12)), (3.4, dict(s_quer=11)), (4.3, dict(s_quer=0)),
    (1.5, arm('l', ab=40, vor=-14, dreh=0, beuge=40, udreh=0, knick=-26)), (1.5, arm('r', ab=42, vor=-20, beuge=26, knick=-28)),
    (2.1, dict(l_roll=0, r_roll=30, hohl=1.1, vor=17, dreh=-10, b_dreh=2, b_seit=1, hals=16, kopf=4, k_dreh=-14, maul=34, s_hoch=20, s_seit=-16, s_bogen=-6, s_amp=20, x=0.0, y=-0.055, z=-0.071, kragen=-14)),
    (2.1, arm('l', ab=34, vor=-34, dreh=0, beuge=24, udreh=0, knick=-30, spreiz=12)), (2.1, arm('r', ab=36, vor=18, dreh=6, beuge=48, knick=-34, spreiz=12)), *zucken(2.2, 'kragen', -12, 1.8, n=5, takt=0.10),
    (3.4, dict(l_roll=0, r_roll=30, hohl=1.1, vor=17, dreh=12, b_dreh=6, b_seit=-2, hals=17, kopf=5, k_dreh=16, maul=32, s_hoch=20, s_seit=-20, s_bogen=-10, s_amp=20, x=0.012, y=-0.060, z=-0.076, kragen=-12)),
    (3.4, arm('l', ab=38, vor=-40, dreh=0, beuge=18, udreh=0, knick=-34, spreiz=12)), (3.4, arm('r', ab=34, vor=26, dreh=8, beuge=44, knick=-38, spreiz=12)), (4.2, arm('r', ab=36, vor=-16, beuge=30, knick=-10, spreiz=2))])

CLIPS = [('idle', idle, 5.5), ('idle_b', idle_b, 8.0), ('idle_c', idle_c, 8.25), ('claws', claws, 7.5), ('stalk', stalk, 9.0), ('gesture', gesture, 5.0), ('turn', turn, TURN_DAUER), ('ember', ember, 7.5), ('tail', tail, 8.25), ('dance', dance, 9.0), ('stretch', stretch, 9.75)]


# =============================================================================
# Fingerknochen
# =============================================================================
MAUL = (0.0, 0.0, 0.0)                          # Maul in der Ruhehaltung (finger_anlegen misst es)


def finger_anlegen(sk, objekte):
    """Zwei Knochen je Finger; die Punkte der Hand gehen je nach Lage am Finger an sie ueber. Nur im Menuemodell."""
    global MAUL
    import echse_anmut as D
    kiefer = np.array([tuple(v.co) for v in objekte['Kiefer'].data.vertices])
    vorn = kiefer[kiefer[:, 1].argmin()]
    MAUL = (0.0, float(vorn[1]), float(vorn[2]))
    if 'hand_f1a.L' in sk.data.bones:
        return
    hand = D.arm_punkte(1)[2]
    ketten = []
    for i, (pk, ri, _) in enumerate(D.finger_punkte()):
        pk = [np.array(a) for a, _ in pk]
        ketten.append((pk[1], pk[2], pk[-1] + np.array(ri) * 0.03) if i < 4 else (pk[0], pk[1], pk[-1] + np.array(ri) * 0.03))
    sk.hide_viewport = False
    sk.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    sk.select_set(True)
    bpy.context.view_layer.objects.active = sk
    bpy.ops.object.mode_set(mode='EDIT')
    for s, e in ((1, '.L'), (-1, '.R')):
        sp = lambda a: V((a[0] * s, a[1], a[2]))
        for i, (a, b, c) in enumerate(ketten):
            eins, zwei = (sk.data.edit_bones.new('hand_f%d%s%s' % (i + 1, n, e)) for n in 'ab')
            eins.head, eins.tail, eins.roll = sp(a), sp(b), 0.0
            zwei.head, zwei.tail, zwei.roll = sp(b), sp(c), 0.0
            eins.parent, zwei.parent = sk.data.edit_bones['hand' + e], eins
    bpy.ops.object.mode_set(mode='OBJECT')
    for ob in objekte.values():
        for s, e in ((1, '.L'), (-1, '.R')):
            alt = ob.vertex_groups.get('hand' + e)
            if alt is None:
                continue
            neu = {}
            for v in ob.data.vertices:
                g = next((g.weight for g in v.groups if g.group == alt.index), 0.0)
                if g <= 0.0:
                    continue
                q = np.array((v.co.x * s, v.co.y, v.co.z))
                best = None
                for i, (a, b, c) in enumerate(ketten):
                    for m, n in ((a, b), (b, c)):
                        d = n - m
                        u = min(1.0, max(0.0, float((q - m) @ d / (d @ d))))
                        w = float(np.linalg.norm(q - m - u * d))
                        if best is None or w < best[0]:
                            best = (w, i)
                a, b, c = ketten[best[1]]
                st = lambda x, r: (lambda u: u * u * (3 - 2 * u))(min(1.0, max(0.0, (x + r) / (2 * r))))
                eins = st(float((q - a) @ (b - a) / np.linalg.norm(b - a)), 0.010)
                zwei = st(float((q - b) @ (c - b) / np.linalg.norm(c - b)), 0.007)
                if eins <= 0.0:
                    continue
                alt.add([v.index], g * (1 - eins), 'REPLACE')
                for n, w in (('a', eins * (1 - zwei)), ('b', eins * zwei)):
                    if w > 0.0:
                        name = 'hand_f%d%s%s' % (best[1] + 1, n, e)
                        (ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)).add([v.index], g * w, 'REPLACE')


# =============================================================================
# Schwanzknochen
# =============================================================================

def schwanz_anlegen(sk, objekte):
    """Ersetzt tail1 .. tail4 durch GLIEDER gleich lange Knochen. Wie stark ein Punkt am Schwanz haengt, bleibt; der Anteil geht an
    die zwei Glieder, zwischen deren Mitten er liegt. Nur im Menuemodell."""
    if 'tail%d' % GLIEDER in sk.data.bones:
        return
    f = schwanzform()
    sk.hide_viewport = False
    sk.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    sk.select_set(True)
    bpy.context.view_layer.objects.active = sk
    bpy.ops.object.mode_set(mode='EDIT')
    eb = sk.data.edit_bones
    for b in [b for b in eb if b.name.startswith('tail')]:
        eb.remove(b)
    vor = eb['hips']
    for i in range(GLIEDER):
        b = eb.new('tail%d' % (i + 1))
        b.head, b.tail, b.roll = f['gelenke'][i], f['gelenke'][i + 1], 0.0
        b.parent = vor
        b.use_connect = i > 0
        vor = b
    bpy.ops.object.mode_set(mode='OBJECT')
    for ob in objekte.values():
        alt = {g.index for g in ob.vertex_groups if g.name.startswith('tail')}
        if not alt:
            continue
        nr, menge = [], []
        for v in ob.data.vertices:
            w = sum(g.weight for g in v.groups if g.group in alt)
            if w > 0.0:
                nr.append(v.index)
                menge.append(w)
        for g in [g for g in ob.vertex_groups if g.name.startswith('tail')]:
            ob.vertex_groups.remove(g)
        co = np.empty(len(ob.data.vertices) * 3, dtype=np.float32)
        ob.data.vertices.foreach_get('co', co)
        co = co.reshape(-1, 3)[nr]
        s = np.concatenate([f['weg'][((c[:, None] - f['punkte'][None]) ** 2).sum(axis=2).argmin(axis=1)] for c in np.array_split(co, max(1, len(co) // 4000))])
        x = np.clip(s / f['lang'] * GLIEDER - 0.5, 0.0, GLIEDER - 1.0)
        neu = [ob.vertex_groups.new(name='tail%d' % (i + 1)) for i in range(GLIEDER)]
        for n, w, a in zip(nr, menge, x):
            i = min(int(a), GLIEDER - 2)
            for j, r in ((i, 1.0 - (a - i)), (i + 1, a - i)):
                if w * r > 0.002:
                    neu[j].add([n], float(w * r), 'REPLACE')


def schwanz_messen(fig, clips, log, fps, schritt=3):
    """Je Clip: wie tief der Schwanz in Koerper oder Armen steckt (ab dem dritten Glied), sein tiefster Punkt ueber dem Boden, wie weit
    er sich zwischen Ansatz und Spitze biegt und wie weit Mitte und Spitze sich dabei bewegen."""
    teile = []
    for n, o in fig.objekte.items():
        if n != 'Koerper':                      # nur die geschlossene Haut (mit Armen und Beinen), Platten sind offene Schalen
            continue
        schwanz = {g.index for g in o.vertex_groups if g.name.startswith('tail')}
        frei = np.array([sum(g.weight for g in v.groups if g.group in schwanz) < 0.02 for v in o.data.vertices])
        o.data.calc_loop_triangles()
        d = np.empty(len(o.data.loop_triangles) * 3, dtype=np.int64)
        o.data.loop_triangles.foreach_get('vertices', d)
        d = d.reshape(-1, 3)
        d = d[frei[d].all(axis=1)]
        if len(d):
            teile.append((n, o, d[::5]))
    namen_ = {o.name: [o.vertex_groups[max(v.groups, key=lambda g: g.weight).group].name if v.groups else '' for v in o.data.vertices] for _, o, _ in teile}
    for name, fn, dauer in clips:
        tief, unten, mitte, spitze, bogen = (0.0, 0.0, '', 0.0), 9.0, [], [], 0.0
        for i in range(0, int(round(dauer * fps)) + 1, schritt):
            p = fn(fig, i / fps, dauer)
            p.passen = False
            fig.setzen(p)
            stellen_ = [(s, *schwanz_ort(fig, s)) for s in np.linspace(0.22, 0.99, 24)]
            for n, o, d in teile:
                a = fig._netz(o)[d]
                mitte_, no = a.mean(axis=1), np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])
                for s, q, _, r in stellen_:
                    weg = np.array(q) - mitte_
                    j = int((weg ** 2).sum(axis=1).argmin())
                    ab = float(np.linalg.norm(weg[j]))
                    if ab > 0.09:               # weit weg, da sagt die Seite der naechsten Flaeche nichts
                        continue
                    ein = r - ab if weg[j] @ no[j] > 0 else r + ab
                    if ein > tief[0]:
                        tief = (ein, i / fps, namen_[o.name][d[j][0]], s)
            unten = min(unten, min(q.z - r for _, q, _, r in stellen_))
            bogen = max(bogen, math.degrees(stellen_[0][2].angle(stellen_[-1][2])))
            mitte.append(schwanz_ort(fig, 0.5)[0])
            spitze.append(schwanz_ort(fig, 0.99)[0])
        weit = lambda a: max((q - w).length for q in a for w in a) * 100
        log('  Schwanz in %s: %.0f mm in %s bei %.2f s (Lage %.2f); Unterkante %.0f mm; biegt sich bis %.0f Grad; Mitte bewegt sich %.0f cm, Spitze %.0f cm' % (
            name, tief[0] * 1000, tief[2] or '-', tief[1], tief[3], unten * 1000, bogen, weit(mitte), weit(spitze)))
