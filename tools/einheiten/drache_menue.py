# -*- coding: utf-8 -*-
"""Bewegungen der Drachenmaid im Kampagnenmenue (seit 2026-12-24, wird von menue.py geladen).

Nutzervorgabe 2026-12-24: In der Ruhe passiert zu wenig. Dazu kommen Krallen mustern, Drehung wie auf dem Laufsteg, Beute im
Blick, Glut im Rachen, Katzenstreckung, Schwanz ordnen und Kampftanz (kein Sonnengruss). Charakter: stolz, ehrgeizig,
Raubkatze und Taenzerin.

Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (RUHE nennt alle), weich durchlaufen wie bei der Feenkoenigin
(fee_menue.fluss). Alle Clips beginnen und enden in RUHE. Die Fuesse stehen fest: gestellt wird der Ballen (vor, seit, hoch),
roll hebt die Ferse, *_gier dreht ihn samt seinem Platz um die Koerpermitte; gier dreht den Koerper. Reicht ein Bein nicht bis zum
Fuss, sinkt der Koerper. Der Schwanz folgt spaeter, je Glied NACHLAUF Sekunden.

Fingerknochen (finger_anlegen) gibt es nur im Menuemodell: hand_f1a.L .. hand_f5b.R, f5 = Daumen."""
import math

import bpy
import numpy as np
from mathutils import Vector

import bewegung as B
import echse_anmut_clips as C
from bewegung import P, X, Y, Z, pose
from fee_menue import fluss

V = Vector
NACHLAUF = 0.10
SPREIZEN = (1.0, 0.35, -0.35, -1.0)

ANG = dict(ab=21, vor=-14, dreh=18, beuge=60, udreh=6, knick=12)       # angewinkelt, Hand vor dem Schenkel (C.ARM_L)
LANG = dict(ab=13, vor=-33, dreh=0, beuge=12, udreh=0, knick=2)        # lang, hinter dem Schenkel vorbei (C.ARM_R)
WEG = dict(ab=38, vor=-24, dreh=9, beuge=36, udreh=3, knick=7)         # dazwischen aussen um den Schenkel


def lesen(keys, t, dauer):
    """Wie fee_menue.lesen, nur bleibt eine ganze Drehung am Ende bei 360 Grad stehen (dieselbe Haltung wie 0)."""
    aus = {}
    for name, r in RUHE.items():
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
    s_hoch=5.0, s_seit=-26.0, s_bogen=-14.0, s_quer=0.0, s_roll=0.0, s_amp=12.0, s_zuck=0.0,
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


def _fuss(fig, s, k, a):
    e = '.L' if s > 0 else '.R'
    ballen = fig.sk.data.bones['toe' + e].head_local
    um = B.q([(Z, k[a + 'gier'])])
    ort = um @ (ballen + V((s * k[a + 'seit'], -k[a + 'vor'], 0.0))) + V((0.0, 0.0, k[a + 'hoch']))
    dreh = [(X, k[a + 'roll']), (Z, k[a + 'gier'])]
    return {'ziel' + e: tuple(ort + B.q(dreh) @ (fig.A0[s] - ballen) - fig.A0[s]), '@foot' + e: dreh, '@toe' + e: [(X, k[a + 'spitz']), (Z, k[a + 'gier'])]}


def _schwanz(stell, t, dauer):
    """Ruhige Welle, dazu jedes Glied mit den Werten von etwas frueher; beim Drehen bleibt die Spitze zurueck."""
    ph = max(1, round(dauer / 4.2)) * t / dauer
    gier = stell(t)['gier']
    g = [stell(max(0.0, t - NACHLAUF * i)) for i in range(4)]
    aus = {}
    for i, (seit, bogen, takt, verzug, quer) in enumerate(((1.0, 0.0, 0.7, 0.0, 0.30), (0.4, 0.6, 0.8, 0.12, 0.7), (0.0, 0.8, 1.0, 0.24, 1.0), (0.0, 1.0, 1.2, 0.36, 1.1))):
        k = g[i]
        w = k['s_amp'] * takt * math.sin(2 * math.pi * (ph - verzug)) + k['s_zuck'] * (0.0, 0.1, 0.6, 1.3)[i] * math.sin(2 * math.pi * (1.9 * t - 0.16 * i))
        zug = max(-26.0, min(26.0, 0.55 * (g[min(3, i + 1)]['gier'] - gier)))
        aus['tail%d' % (i + 1)] = [(X, (k['s_hoch'] - 15.0) if i == 0 else k['s_roll']), (Y, quer * k['s_quer'] + 0.6 * zug), (Z, k['s_seit'] * seit + k['s_bogen'] * bogen + w)]
    return aus


def stellen(fig, stell, t, dauer):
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
    p = P(pose(_fuss(fig, 1, k, 'l_'), _fuss(fig, -1, k, 'r_'), leib, C.maul(k['maul']), C.kragen(k['kragen']), _schwanz(stell, t, dauer),
               *[pose(C.arm(s, ab=k[a + 'ab'], vor=k[a + 'vor'], dreh=k[a + 'dreh'], beuge=k[a + 'beuge'], udreh=k[a + 'udreh'],
                            hand_knick=k[a + 'knick'], hand_dreh=k[a + 'hdreh'], hand_kipp=k[a + 'kipp']),
                      _finger(s, k[a + 'krumm'], k[a + 'spreiz'], k[a + 'spiel'])) for s, a in ((1, 'al_'), (-1, 'ar_'))]))
    gh = fig.G(p, 'hips', ort)
    for s in (1, -1):                               # kein Bein laenger als es ist
        d = fig.A0[s] + p.ziel[s] - V((0.0, 0.0, fig.sohle)) - (fig.h0 + ort + gh @ (fig.J0[s] - fig.h0))
        lang = 0.997 * (fig.l1 + fig.l2)
        ort.z -= max(0.0, -d.z - math.sqrt(max(0.0, lang * lang - d.x * d.x - d.y * d.y)))
    p.ort = ort
    p.boden = p.passen = False
    return p


def clip(keys, trommeln=()):
    """keys: Liste der Schluessel; liefert fn(fig, t, dauer). trommeln: (Arm 'al_' oder 'ar_', Beginn, Dauer), einmal mit den Krallen."""
    def fn(fig, t, dauer):
        def stell(z):
            k = lesen(keys, z, dauer)
            for a, von, lang in trommeln:
                if von < z < von + lang:
                    k[a + 'spiel'] = (z - von) / lang
            return k
        return stellen(fig, stell, t, dauer)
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

idle = clip([
    # hellwacher Blick zur Seite, der Kragen geht auf und zittert
    (0.7, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)), (1.05, dict(k_dreh=27, k_seit=7, kopf=-3, kragen=-6)), *zucken(1.2, 'kragen', -4, 3.5),
    (2.5, dict(k_dreh=25, k_seit=6, kopf=-2, kragen=0)),
    # Hueftwechsel, die Arme tauschen
    (2.4, dict(RECHTS, z=0.004, r_roll=0)), (3.0, dict(z=-0.022)), (3.6, dict(LINKS, z=0.006, r_roll=24)),
    (2.5, arm('l', ANG)), (3.1, arm('l', WEG)), (3.7, arm('l', LANG)), (2.7, arm('r', LANG)), (3.3, arm('r', WEG)), (3.95, arm('r', ANG)),
    (3.3, dict(k_dreh=0, k_seit=0, kragen=24)), (3.9, dict(k_dreh=-28, k_seit=-8, kopf=2)), (4.4, dict(kragen=24)), (4.6, dict(kragen=4)),
    # mustert den Betrachter, Krallen trommeln
    (4.9, dict(k_seit=-8)), (5.6, dict(k_dreh=-30, kopf=5, k_seit=6)),
    (6.3, dict(k_dreh=-26, k_seit=4, kopf=3, kragen=8)),
    (6.2, dict(LINKS, z=0.006, r_roll=24)), (6.8, dict(z=-0.022)), (7.4, dict(RECHTS, z=0.004, r_roll=0)),
    (6.2, arm('l', LANG)), (6.8, arm('l', WEG)), (7.45, arm('l', ANG)), (6.0, arm('r', ANG)), (6.6, arm('r', WEG)), (7.2, arm('r', LANG)),
    (7.6, dict(k_dreh=0, k_seit=0, kopf=0, kragen=22)),
    # der Schwanz pendelt mit der Huefte aus
    (2.4, dict(s_quer=0, s_hoch=5)), (3.2, dict(s_quer=-16, s_hoch=14)), (4.2, dict(s_quer=14, s_hoch=8)), (5.4, dict(s_quer=-4)), (6.3, dict(s_quer=0)),
    (7.0, dict(s_quer=16, s_hoch=14)), (7.9, dict(s_quer=-6, s_hoch=6)), (8.5, dict(s_quer=0, s_hoch=5))],
    [('ar_', 4.4, 0.95), ('ar_', 5.4, 0.95)])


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


# Dreht sich mit kleinen Schritten um sich selbst, haelt schraeg von hinten inne und blickt ueber die Schulter.
def _drehung():
    keys, t = [], 0.4
    folge = (('l', 0, 58), ('r', 0, 60), ('l', 58, 128), ('r', 60, 128), ('l', 128, 206), ('r', 128, 202), None,
             ('l', 206, 280), ('r', 202, 280), ('l', 280, 360), ('r', 280, 360))
    keys += [(t, dict(gier=0, z=0.004, b_seit=6.5, x=-0.034, b_dreh=-7))]
    mitte = (0, 26, 60, 94, 128, 166, 206, None, 243, 280, 322, 360)
    eng = dict(l=(0.045, 0.030), r=(0.010, 0.020))          # beim Drehen stehen die Fuesse dicht unter ihr
    for i, f in enumerate(folge):
        if f is None:
            keys += halten(t + 0.25, t + 1.75, gier=206, z=0.008, b_seit=8, x=-0.030, b_dreh=0, hohl=1.35, seit=-3)
            t += 1.95
            continue
        a, von, bis = f
        dt = 0.46
        keys += [(t, {a + '_gier': von, a + '_hoch': 0.0, a + '_roll': 0.0, a + '_spitz': 0.0}), (t + dt * 0.5, {a + '_hoch': 0.075, a + '_roll': 34.0, a + '_spitz': 22.0}),
                 (t + dt, {a + '_gier': bis, a + '_hoch': 0.0, a + '_roll': 0.0, a + '_spitz': 0.0}),
                 (t, {} if i > 1 else {a + '_vor': RUHE[a + '_vor'], a + '_seit': RUHE[a + '_seit']}),
                 (t + dt, {a + '_vor': RUHE[a + '_vor'], a + '_seit': RUHE[a + '_seit']} if bis == 360 else {a + '_vor': eng[a][0], a + '_seit': eng[a][1]})]
        t += dt
        if bis not in (202, 360) or a == 'l':
            keys += [(t, dict(gier=mitte[i + 1], z=-0.008, x=0.022 if a == 'l' else -0.026, b_seit=-6 if a == 'l' else 7, b_dreh=0, hohl=1.1))]
    keys += [(t + 0.15, dict(gier=360, z=0.004, x=-0.034, b_seit=6.5, b_dreh=-7, hohl=1.0, seit=-1.5))]
    return keys, t


_dreh_keys, DREH_ENDE = _drehung()
_halt = 0.4 + 6 * 0.46
TURN_DAUER = 8.0
turn = clip(_dreh_keys + [
    # der Kopf geht voraus
    (0.3, dict(k_dreh=0, dreh=-3)), (0.8, dict(k_dreh=36, dreh=8)), (2.4, dict(k_dreh=34, dreh=8)), (_halt + 0.35, dict(k_dreh=88, dreh=33, k_seit=-6, kopf=-4, kragen=2)),
    (_halt + 1.6, dict(k_dreh=88, dreh=33, k_seit=-6, kopf=-6, kragen=6)), (_halt + 2.4, dict(k_dreh=30, dreh=8, k_seit=0, kopf=0, kragen=24)), (DREH_ENDE - 0.3, dict(k_dreh=20, dreh=4)), (DREH_ENDE + 0.4, dict(k_dreh=0, dreh=-3, kragen=22)),
    # die Arme schwingen offen mit, im Halt liegt eine Hand locker vor der Huefte
    (0.05, arm('l', ANG)), (0.42, arm('l', ab=40, vor=-8, beuge=56, dreh=14, knick=2)), (1.0, arm('l', ab=34, vor=-20, beuge=34, dreh=10, knick=-6)), (2.6, arm('l', ab=32, vor=-22, beuge=30, dreh=10, knick=-8)), (_halt + 0.4, arm('l', ab=30, vor=-8, beuge=30, knick=-4)),
    (_halt + 1.7, arm('l', ab=30, vor=-8, beuge=30, knick=-4)), (DREH_ENDE - 0.6, arm('l', ab=34, vor=-20, beuge=40, knick=2)), (DREH_ENDE + 0.4, arm('l', ANG)),
    (0.4, arm('r', LANG)), (1.0, arm('r', ab=30, vor=-24, beuge=20, knick=-8)), (DREH_ENDE - 0.6, arm('r', ab=30, vor=-24, beuge=20, knick=-8)), (DREH_ENDE + 0.4, arm('r', LANG)),
    (0.4, dict(s_hoch=5, s_quer=0, s_bogen=-14)), (1.4, dict(s_hoch=17, s_quer=-12)), (_halt, dict(s_hoch=17, s_quer=-12)), (_halt + 0.6, dict(s_quer=16, s_hoch=10)), (_halt + 1.4, dict(s_quer=0, s_hoch=8)),
    (_halt + 2.4, dict(s_hoch=17, s_quer=-10)), (DREH_ENDE, dict(s_hoch=14, s_quer=-6)), (DREH_ENDE + 0.45, dict(s_quer=8, s_hoch=7)), (TURN_DAUER - 0.4, dict(s_quer=0, s_hoch=5))])


# Erstarrt, nur die Schwanzspitze zuckt; der Kopf ruckt herum, sie duckt sich wie vor dem Sprung und richtet sich gelassen auf.
TIEF = dict(z=-0.245, y=0.045, x=-0.010, vor=37, hohl=1.0, b_seit=1.5, b_dreh=0, dreh=4, seit=0, hals=10, kopf=0, r_roll=26, l_roll=6)
stalk = clip([
    (0.2, dict(s_amp=12, s_zuck=0, k_dreh=0, kragen=22)), (0.7, dict(s_amp=2, s_zuck=16, kragen=12)), (1.0, dict(k_dreh=0, k_seit=0)), (1.16, dict(k_dreh=24, k_seit=4)), (1.65, dict(k_dreh=24, k_seit=4)), (1.8, dict(k_dreh=33, k_seit=-7, kopf=3)),
    (2.3, dict(kragen=12, k_dreh=33, k_seit=-7)),
    (2.2, {n: RUHE[n] for n in TIEF}), (3.7, dict(TIEF, kragen=44, k_dreh=24, k_seit=0)),
    # lauert: ganz langsam vor und zurueck
    (4.5, dict(TIEF, x=0.022, dreh=9, k_dreh=20, y=0.030)), (5.3, dict(TIEF, x=-0.022, dreh=-3, k_dreh=28, y=0.020, z=-0.265)), (5.75, dict(TIEF, y=0.050, k_dreh=26, kragen=44, z=-0.265)),
    # doch nicht der Muehe wert
    (7.3, dict({n: RUHE[n] for n in TIEF}, hohl=1.25, hals=-4, kopf=-6, k_dreh=-26, k_seit=-5, kragen=6)), (8.0, dict(hohl=1.2, hals=-4, kopf=-6, k_dreh=-26, k_seit=-5, kragen=6)), (8.8, dict(hohl=1.0, hals=0, kopf=0, k_dreh=0, k_seit=0, kragen=22)),
    (2.0, arm('l', ANG)), (2.7, arm('l', ab=42, vor=8, dreh=16, beuge=80, knick=-8)), (3.7, arm('l', ab=40, vor=16, dreh=20, beuge=88, knick=-26, krumm=24, spreiz=9)), (5.75, arm('l', ab=40, vor=16, dreh=20, beuge=88, knick=-26, krumm=24, spreiz=9)), (6.6, arm('l', ab=42, vor=4, dreh=16, beuge=76, knick=0, krumm=4, spreiz=1)), (7.5, arm('l', ANG, krumm=0, spreiz=0)),
    (2.2, arm('r', LANG)), (3.0, arm('r', ab=34, vor=-26, beuge=40)), (3.8, arm('r', ab=38, vor=-40, beuge=52, knick=-22, krumm=20, spreiz=9)), (5.75, arm('r', ab=38, vor=-40, beuge=52, knick=-22, krumm=20, spreiz=9)), (7.4, arm('r', LANG, krumm=0, spreiz=0)),
    (2.2, dict(s_hoch=5, s_roll=0)), (3.7, dict(s_hoch=22, s_roll=5, s_zuck=20)), (5.75, dict(s_hoch=22, s_roll=5, s_zuck=20)), (7.2, dict(s_hoch=5, s_roll=0, s_zuck=0, s_amp=12))])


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
    (1.4, dict(s_hoch=5, s_quer=0)), (1.9, dict(s_hoch=30, s_roll=4)), (2.7, dict(s_hoch=28, s_roll=4)), (3.8, dict(s_hoch=5, s_roll=0, s_quer=0))])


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


# Holt den Schwanz links nach vorn, streicht mit der Hand darueber und wirft ihn wieder zurueck.
VORN = dict(s_hoch=60, s_seit=62, s_bogen=0, s_roll=-10, s_amp=2, s_quer=34)
_tail = clip([
    (0.2, {n: RUHE[n] for n in VORN}), (1.0, dict(s_hoch=36, s_seit=8, s_bogen=10, s_amp=6)), (2.1, VORN), (5.0, VORN), (5.45, dict(s_hoch=58, s_seit=10, s_bogen=-10, s_quer=-10)),
    (6.0, dict(s_hoch=22, s_seit=-44, s_bogen=-26, s_quer=-14)), (6.9, dict(s_hoch=8, s_seit=-18, s_bogen=-10, s_quer=8, s_amp=12)), (7.7, {n: RUHE[n] for n in VORN}),
    (0.3, dict(dreh=-3, b_dreh=-7, k_dreh=0, k_seit=0, kopf=0, hals=0, x=-0.034, b_seit=6.5, hohl=1.0)), (1.9, dict(dreh=12, b_dreh=-10, k_dreh=26, k_seit=6, kopf=12, hals=6, x=-0.050, b_seit=8)),
    (4.8, dict(dreh=14, b_dreh=-10, k_dreh=24, k_seit=8, kopf=14, hals=6, x=-0.050, b_seit=8)), (5.5, dict(dreh=-8, b_dreh=2, k_dreh=-10, k_seit=0, kopf=-4, hals=-3, x=-0.034, b_seit=7, hohl=1.2, kragen=4)),
    (6.4, dict(dreh=-6, b_dreh=-4, k_dreh=-29, k_seit=-6, kopf=-6, kragen=4)), (7.1, dict(k_dreh=-27, k_seit=-5, kopf=-5, kragen=8, hohl=1.15)), (7.9, dict(dreh=-3, b_dreh=-7, k_dreh=0, k_seit=0, kopf=0, hals=0, hohl=1.0, kragen=22, b_seit=6.5)),
    (0.3, arm('l', ANG)), (1.2, arm('l', ab=48, vor=-6, dreh=10, beuge=62, knick=0)), (2.2, arm('l', ab=40, vor=6, dreh=16, beuge=66, knick=10)), (4.9, arm('l', ab=40, vor=6, dreh=16, beuge=66, knick=10)), (5.5, arm('l', ab=54, vor=-20, dreh=4, beuge=34, knick=-24, spreiz=10)),
    (6.6, arm('l', ab=34, vor=-18, dreh=12, beuge=48, knick=4, spreiz=0)), (7.5, arm('l', ANG)),
    (0.3, arm('r', LANG)), (1.6, arm('r', ab=30, vor=-4, beuge=50, dreh=16)), (2.4, arm('r', ab=26, vor=22, beuge=74, dreh=34, krumm=-14)), (4.9, arm('r', ab=26, vor=22, beuge=74, dreh=34, krumm=-14)), (5.7, arm('r', ab=34, vor=-14, beuge=40, dreh=8, krumm=0)), (6.8, arm('r', LANG))])


def tail(fig, t, dauer):
    """Die rechte Hand liegt auf dem Schwanz und streicht zur Spitze."""
    from menue_clips import greifen, huelle, stufe
    p = _tail(fig, t, dauer)
    u = huelle(t, 2.0, 2.9, 4.65, 5.15)
    if u > 0.0:
        w = 0.36 + 0.5 * (stufe(2.9, 3.7, t) - stufe(3.7, 3.95, t) + stufe(3.95, 4.7, t))
        fig._legen(p, p.ort)
        a, b, c = (fig.lage(n).translation for n in ('tail3', 'tail4', 'tail4'))
        ende = fig.lage('tail4') @ V((0.0, fig.sk.data.bones['tail4'].length, 0.0))
        punkt = a.lerp(b, w * 2) if w < 0.5 else b.lerp(ende, w * 2 - 1)
        laengs = (b - a).normalized().lerp((ende - b).normalized(), stufe(0.36, 0.76, w)).normalized()     # um die Biegung herum
        hoch = 0.185 - 0.118 * w + 0.05 * huelle(t, 3.6, 3.75, 3.85, 4.05)
        greifen(fig, p, -1, punkt + V((0.0, 0.0, hoch)) - laengs * 0.07, u, (-0.8, 0.3, -0.5), laengs + V((0.0, 0.0, -0.12)), (0.0, 0.0, -1.0), fig.arm_punkte(-1))
    return p


# Kampftanz: Krallenbogen links im Ausfallschritt, Krallenbogen rechts, eine schnelle Drehung, tiefe Endpose, zurueck.
def _tanz():
    k = [(0.3, dict(l_vor=0.13, l_seit=0.015, l_hoch=0, l_roll=0, r_vor=-0.035, r_seit=-0.012, r_roll=0, x=-0.034, y=0.0, z=0.004, vor=0, dreh=-3, b_dreh=-7, b_seit=6.5, seit=-1.5, hohl=1.0, k_dreh=0, kopf=0, hals=0, kragen=22)),
         # laden
         (1.0, dict(x=-0.045, y=0.050, z=-0.090, vor=6, dreh=30, b_dreh=8, b_seit=3, k_dreh=-30, kragen=40, r_roll=0)),
         # Ausfallschritt links, der rechte Arm zieht den Bogen
         (0.95, dict(l_hoch=0.0, l_vor=0.13)), (1.2, dict(l_hoch=0.09)), (1.45, dict(l_vor=0.30, l_hoch=0.0, l_seit=0.03)),
         (1.5, dict(x=0.030, y=-0.120, z=-0.150, vor=22, dreh=-32, b_dreh=-12, b_seit=-2, k_dreh=28, r_roll=38, kragen=-10, maul=18)), (1.95, dict(x=0.034, y=-0.125, z=-0.155, vor=22, dreh=-40, b_dreh=-14, k_dreh=34, r_roll=40, kragen=-6, maul=6)),
         # Gegenbogen links
         (2.45, dict(x=0.010, y=-0.080, z=-0.120, vor=14, dreh=-20, k_dreh=10, r_roll=30)), (2.75, dict(x=0.020, y=-0.115, z=-0.150, vor=20, dreh=34, b_dreh=10, k_dreh=-30, kragen=-10, maul=18)), (3.2, dict(dreh=40, b_dreh=12, k_dreh=-34, vor=18, maul=5, kragen=10, y=-0.110, z=-0.145)),
         # zurueck auf den Stand
         (3.2, dict(l_vor=0.30, l_hoch=0.0, l_seit=0.03)), (3.45, dict(l_hoch=0.07)), (3.75, dict(l_vor=0.13, l_hoch=0.0, l_seit=0.015)),
         (4.0, dict(r_vor=-0.035, r_seit=-0.012)), (3.8, dict(x=-0.010, y=0.0, z=-0.030, vor=2, dreh=0, b_dreh=0, b_seit=0, seit=0, r_roll=0, k_dreh=0, kragen=30))]
    t = 3.85
    for a, von, bis, g in (('l', 0, 75, 40), ('r', 0, 80, 85), ('l', 75, 165, 130), ('r', 80, 170, 180), ('l', 165, 260, 225), ('r', 170, 265, 275), ('l', 260, 360, 325), ('r', 265, 360, 360)):
        k += [(t, {a + '_gier': von, a + '_hoch': 0.0, a + '_spitz': 0.0, a + '_roll': 0.0}), (t + 0.13, {a + '_hoch': 0.06, a + '_roll': 30.0, a + '_spitz': 18.0}), (t + 0.26, {a + '_gier': bis, a + '_hoch': 0.0, a + '_roll': 0.0, a + '_spitz': 0.0}),
              (t + 0.26, dict(gier=g)), (t + 0.26, {a + '_vor': RUHE[a + '_vor'], a + '_seit': RUHE[a + '_seit']} if bis == 360 else {a + '_vor': 0.045 if a == 'l' else 0.010, a + '_seit': 0.03})]
        t += 0.235
    e = t + 0.05
    k += [(3.8, dict(gier=0)), (4.6, dict(k_dreh=30, z=-0.020, vor=0, hohl=1.2)), (e - 0.4, dict(k_dreh=24, z=-0.030)),
          # Endpose: tief, ein Arm hoch, einer zurueck
          (e + 0.4, dict(x=-0.030, y=0.030, z=-0.175, vor=20, dreh=16, b_dreh=6, b_seit=2, k_dreh=-34, kopf=-3, hals=4, r_roll=0, l_roll=0, kragen=-12, hohl=1.0, maul=14)), (e + 1.5, dict(x=-0.034, y=0.034, z=-0.182, vor=20, dreh=18, b_dreh=6, b_seit=2, k_dreh=-32, kopf=-3, hals=4, kragen=-6, maul=5)),
          (e + 2.8, {n: RUHE[n] for n in ('x', 'y', 'z', 'vor', 'dreh', 'b_dreh', 'b_seit', 'seit', 'k_dreh', 'kopf', 'hals', 'kragen', 'hohl', 'maul')})]
    kr = dict(krumm=26, spreiz=10)
    k += [(0.3, arm('l', ANG, krumm=0, spreiz=0)), (1.0, arm('l', ab=40, vor=30, dreh=10, beuge=54, knick=-10, **kr)), (1.5, arm('l', ab=42, vor=-44, dreh=0, beuge=30, knick=-20, **kr)), (2.0, arm('l', ab=46, vor=-50, dreh=0, beuge=30, knick=-20, **kr)),
          (2.45, arm('l', ab=78, vor=0, beuge=34, knick=-24, **kr)), (2.75, arm('l', ab=62, vor=54, dreh=10, beuge=28, knick=6, **kr)), (3.2, arm('l', ab=26, vor=56, dreh=30, beuge=50, knick=22, **kr)), (3.8, arm('l', ab=36, vor=10, dreh=10, beuge=70, knick=0)),
          (4.4, arm('l', ab=66, vor=-6, dreh=0, beuge=26, knick=-20)), (e - 0.3, arm('l', ab=66, vor=-6, dreh=0, beuge=26, knick=-20)), (e + 0.4, arm('l', ab=46, vor=-54, dreh=0, beuge=16, knick=-30, **kr)), (e + 1.5, arm('l', ab=46, vor=-56, dreh=0, beuge=16, knick=-30, **kr)), (e + 2.1, arm('l', ab=42, vor=-30, dreh=9, beuge=36, krumm=6, spreiz=2)), (e + 2.9, arm('l', ANG, krumm=0, spreiz=0)),
          (0.3, arm('r', LANG, krumm=0, spreiz=0)), (0.75, arm('r', ab=50, vor=-30, beuge=40, knick=-20)), (1.05, arm('r', ab=84, vor=-14, beuge=44, knick=-26, **kr)), (1.5, arm('r', ab=60, vor=56, dreh=10, beuge=26, knick=6, **kr)), (1.95, arm('r', ab=26, vor=54, dreh=32, beuge=48, knick=22, **kr)),
          (2.45, arm('r', ab=40, vor=10, dreh=10, beuge=60, knick=0, **kr)), (2.8, arm('r', ab=44, vor=-46, dreh=0, beuge=30, knick=-20, **kr)), (3.3, arm('r', ab=46, vor=-48, dreh=0, beuge=30, knick=-20, **kr)), (3.9, arm('r', ab=56, vor=-16, beuge=30, knick=-14)),
          (4.4, arm('r', ab=66, vor=-6, beuge=26, knick=-20)), (e - 0.3, arm('r', ab=66, vor=-6, beuge=26, knick=-20)), (e + 0.4, arm('r', ab=52, vor=70, dreh=0, beuge=54, knick=-24, **kr)), (e + 1.5, arm('r', ab=52, vor=72, dreh=0, beuge=54, knick=-24, **kr)), (e + 2.2, arm('r', ab=44, vor=0, beuge=36, knick=-6, krumm=6, spreiz=2)), (e + 3.0, arm('r', LANG, krumm=0, spreiz=0)),
          (0.4, dict(s_hoch=5, s_quer=0)), (1.0, dict(s_hoch=14, s_quer=18)), (1.6, dict(s_hoch=30, s_quer=-22)), (2.2, dict(s_hoch=24, s_quer=-10)), (2.85, dict(s_hoch=30, s_quer=24)), (3.6, dict(s_hoch=18, s_quer=6)), (4.4, dict(s_hoch=30, s_quer=-14)), (e - 0.2, dict(s_hoch=30, s_quer=-14)),
          (e + 0.5, dict(s_hoch=34, s_quer=18, s_roll=6)), (e + 1.5, dict(s_hoch=30, s_quer=4, s_roll=6)), (e + 2.9, dict(s_hoch=5, s_quer=0, s_roll=0))]
    return k


dance = clip(_tanz())

# Bruellen, wie bisher (menue_clips.drache_natur_gesture), aus der neuen Ruhe heraus
gesture = clip([
    (1.5, dict(l_roll=16, r_roll=0, hohl=1.5, vor=-12, dreh=-8, b_dreh=-10, b_seit=7, hals=-20, kopf=-14, k_dreh=-6, seit=0, maul=5, s_hoch=10, s_seit=-34, s_bogen=-18, x=-0.03, y=0.05, z=-0.026, kragen=40)),
    (1.5, arm('l', ab=40, vor=-14, dreh=0, beuge=40, udreh=0, knick=-26)), (1.5, arm('r', ab=42, vor=-20, beuge=26, knick=-28)),
    (2.1, dict(l_roll=0, r_roll=30, hohl=1.1, vor=17, dreh=-10, b_dreh=2, b_seit=1, hals=16, kopf=4, k_dreh=-14, maul=34, s_hoch=16, s_seit=-40, s_bogen=-12, x=0.0, y=-0.055, z=-0.071, kragen=-14)),
    (2.1, arm('l', ab=34, vor=-34, dreh=0, beuge=24, udreh=0, knick=-30, spreiz=12)), (2.1, arm('r', ab=36, vor=18, dreh=6, beuge=48, knick=-34, spreiz=12)), *zucken(2.2, 'kragen', -12, 1.8, n=5, takt=0.10),
    (3.4, dict(l_roll=0, r_roll=30, hohl=1.1, vor=17, dreh=12, b_dreh=6, b_seit=-2, hals=17, kopf=5, k_dreh=16, maul=32, s_hoch=16, s_seit=-50, s_bogen=-18, x=0.012, y=-0.060, z=-0.076, kragen=-12)),
    (3.4, arm('l', ab=38, vor=-40, dreh=0, beuge=18, udreh=0, knick=-34, spreiz=12)), (3.4, arm('r', ab=34, vor=26, dreh=8, beuge=44, knick=-38, spreiz=12)), (4.2, arm('r', ab=36, vor=-16, beuge=30, knick=-10, spreiz=2))])

CLIPS = [('idle', idle, 9.0), ('claws', claws, 7.5), ('stalk', stalk, 9.0), ('gesture', gesture, 5.0), ('turn', turn, TURN_DAUER), ('ember', ember, 7.5), ('tail', tail, 8.25), ('dance', dance, 9.0), ('stretch', stretch, 9.75)]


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
