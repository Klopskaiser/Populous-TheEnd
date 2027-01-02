# -*- coding: utf-8 -*-
"""Bewegungen der Schamaninnen im Kampagnenmenue (seit 2026-12-23, wird von menue.py geladen).

Nutzervorgabe 2026-12-23: Im Menue darf eine Figur anders und laenger spielen als im Sprite; die
Werwoelfin soll mit den Beinen arbeiten (versetzter Stand, strecken, hocken und Faehrte aufnehmen).

Alle Clips einer Figur beginnen und enden in derselben Haltung (Bild 1 des Idle), ShamanStage
spielt sie in beliebiger Folge hintereinander. Anders als in den Sheets gibt es keine Zelle, in
die etwas passen muss; sichtbar sind rund 1,2 m Breite und 2,2 m Hoehe.

Werwoelfin: Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (spur()). Die Fuesse stehen
fest: gestellt wird der Ballen (vor, seit, hoch), neig kippt den Mittelfuss darum, die Pfote bleibt
flach. Die Haende koennen einem Punkt folgen (greifen()).
"""
import math

from mathutils import Matrix, Quaternion, Vector

import bewegung as B
import rute_menue as R
from bewegung import X, Z, P, pose, bein, rumpf, fuesse

V = Vector


def welle(t, periode, phase=0.0):
    return math.sin(2 * math.pi * (t / periode + phase))


def stufe(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def huelle(t, an, voll, ab, aus):
    """0 bis `an`, 1 von `voll` bis `ab`, wieder 0 ab `aus`."""
    return stufe(an, voll, t) * (1.0 - stufe(ab, aus, t))


def spur(keys, t, dauer, ruhe):
    """keys: [(Zeit, {Stellgroesse: Wert})]. Jede Groesse laeuft weich zwischen den Schluesseln, die
    sie nennen, und beginnt und endet bei ihrem Wert in `ruhe`."""
    aus = {}
    for name, r in ruhe.items():
        punkte = [(0.0, r)] + sorted((z, k[name]) for z, k in keys if name in k) + [(dauer, r)]
        w = r
        for (a, x), (b, y) in zip(punkte, punkte[1:]):
            if a <= t <= b and b > a:
                w = x + (y - x) * stufe(a, b, t)
                break
        aus[name] = w
    return aus


def schritt(seite, t0, t1, von, nach, hub=0.075):
    """Schluessel fuer einen Schritt: Pfote `seite` ('l', 'r') von (vor, seit) nach (vor, seit)."""
    m = (t0 + t1) / 2
    return [(t0, {seite + '_vor': von[0], seite + '_seit': von[1], seite + '_hoch': 0.0, seite + '_kipp': 0.0}),
            (m, {seite + '_hoch': hub, seite + '_kipp': -26.0}),
            (t1, {seite + '_vor': nach[0], seite + '_seit': nach[1], seite + '_hoch': 0.0, seite + '_kipp': 0.0})]


# =============================================================================
# Werwoelfin
# =============================================================================

ATEM = 3.5              # Sekunden je Atemzug; die Clips sind ganze Vielfache davon

# Versetzter Stand: die linke Pfote vorn, die rechte hinten und nach aussen gedreht, das Gewicht hinten.
# *_vor, *_seit, *_hoch: Ballen gegen die Bauhaltung (m). *_neig: Mittelfuss (+ = flacher, - = Ferse
# hoch). *_kipp: Pfote in der Luft (- = Krallen nach unten). *_aus: Fuss nach aussen gedreht.
WOLF = dict(
    l_vor=0.15, l_seit=0.02, l_hoch=0.0, l_neig=0.0, l_kipp=0.0, l_aus=2.0,
    r_vor=-0.13, r_seit=0.05, r_hoch=0.0, r_neig=0.0, r_kipp=0.0, r_aus=20.0,
    x=-0.030, y=0.025, z=-0.030,
    vor=1.0, dreh=5.0, seit=3.0, becken_dreh=-9.0, becken_vor=0.0, becken_seit=-3.5,
    kopf_nick=0.0, kopf_dreh=4.0, kopf_seit=0.0, hals_nick=0.0, hals_dreh=0.0,
    al_ab=12.0, al_vor=3.0, al_beuge=14.0, al_dreh=0.0, al_knick=4.0,
    ar_ab=12.0, ar_vor=-3.0, ar_beuge=17.0, ar_dreh=0.0, ar_knick=5.0,
    rute_hoch=0.0, rute_bogen=10.0, rute_seit=5.0, rute_wedel=0.0,         # siehe rute_menue.py
    maul=0.0, lefze=0.0)


def _fuss(s, vor, seit, hoch, neig, kipp, aus):
    """Bein mit festem Ballen: Knoechelziel aus der Lage des Ballens und der Neigung des Mittelfusses."""
    import wolf
    import bein_natur
    e = '.L' if s > 0 else '.R'
    ballen = wolf.fuss_lage(s)[0](*wolf.BALLEN)
    fuss = B.q([(X, -(neig + kipp)), (Z, aus * s)])
    arm = wolf.sp(bein_natur.HOCKE, s) - ballen
    ziel = fuss @ arm - arm + V((s * seit, -vor, hoch))
    return {'ziel' + e: tuple(ziel), '@foot' + e: [(X, -(neig + kipp)), (Z, aus * s)], '@toe' + e: [(X, -kipp * 0.8), (Z, aus * s)]}


def wolf_pose(k, maul=None):
    from wolf_clips import hals
    if maul is None:
        from wolf_wild_clips import maul
    p = P(pose(
        _fuss(1, *(k['l_' + n] for n in ('vor', 'seit', 'hoch', 'neig', 'kipp', 'aus'))),
        _fuss(-1, *(k['r_' + n] for n in ('vor', 'seit', 'hoch', 'neig', 'kipp', 'aus'))),
        rumpf(vor=k['vor'], dreh=k['dreh'], seit=k['seit'], becken_dreh=k['becken_dreh'], becken_vor=k['becken_vor'],
              becken_seit=k['becken_seit'], kopf_dreh=k['kopf_dreh'], kopf_nick=k['kopf_nick'], kopf_seit=k['kopf_seit']),
        hals(nick=k['hals_nick'], dreh=k['hals_dreh']),
        *[B.arm(s, ab=k[a + 'ab'], vor=k[a + 'vor'], beuge=k[a + 'beuge'], dreh=k[a + 'dreh'], hand_knick=k[a + 'knick'])
          for s, a in ((1, 'al_'), (-1, 'ar_'))],
        maul(k['maul'], lefze=max(k['lefze'], min(1.0, k['maul']))),
        ort=(k['x'], k['y'], k['z'])))
    p.boden = p.passen = False          # die Pfoten stehen schon auf dem Boden
    return p


def atmen(k, t, staerke=1.0, periode=ATEM):
    """Atem, der unter jedem Clip weiterlaeuft. Die Rute ruht dabei."""
    a = staerke * (0.5 + 0.5 * welle(t, periode, -0.25))
    k['vor'] -= 2.2 * a
    k['kopf_nick'] += 1.8 * a
    k['z'] += 0.004 * a
    k['al_ab'] += 1.2 * a
    k['ar_ab'] += 1.2 * a
    return k


def greifen(fig, p, s, ziel, anteil, pol, zeigt, flaeche, punkte=None, knick=None):
    """Legt das Handgelenk der Seite s auf den Punkt `ziel` (Welt), der Ellbogen weicht nach `pol` aus.
    zeigt: Richtung der Finger, flaeche: Richtung der Handflaeche. anteil 0 .. 1 blendet ein. punkte: Arm der Figur
    (figur.arm_punkte(s)), ohne Angabe der der Werwoelfin. knick: so weit darf die Hand hoechstens vom Unterarm
    abweichen (Grad); sie dreht dann mit dem Unterarm zusammen statt allein im Handgelenk."""
    if anteil <= 0.0:
        return
    import wolf
    e = '.L' if s > 0 else '.R'
    fig._legen(p, p.ort)
    schulter, ellbogen, hand, d, f = punkte or wolf.arm_punkte(s)
    l1, l2 = (ellbogen - schulter).length, (hand - ellbogen).length
    go, gu, gh = (fig.G(p, k + e) for k in ('upper_arm', 'forearm', 'hand'))
    zo, pol0 = go, V(pol)
    for _ in range(5 if fig.schulterhub else 1):            # die Schulter geht mit dem Arm mit, ihr Gelenk haengt also vom Ergebnis ab
        n = ziel - fig.gelenk(p, s, zo)
        weite = min(max(n.length, abs(l1 - l2) + 1e-3), (l1 + l2) * 0.995)
        n.normalize()
        pol = (pol0 - n * pol0.dot(n)).normalized()
        ca = (l1 * l1 + weite * weite - l2 * l2) / (2 * l1 * weite)
        ober = n * ca + pol * math.sqrt(max(0.0, 1.0 - ca * ca))
        unter = (n * weite - ober * l1).normalized()
        r1 = (go @ d).rotation_difference(ober)
        zo = r1 @ go
    zu = (r1 @ gu @ f).rotation_difference(unter) @ r1 @ gu
    # Hand: Finger und Handflaeche ausrichten (in Ruhe zeigt die Flaeche zum Koerper)

    def achsen(finger, innen):
        finger = V(finger).normalized()
        innen = V(innen)
        innen = (innen - finger * innen.dot(finger)).normalized()
        return Matrix((finger, innen, finger.cross(innen))).transposed()
    if knick is not None:
        zeigt = V(zeigt).normalized()
        weg = math.degrees(unter.angle(zeigt))
        if weg > knick:
            zeigt = unter.slerp(zeigt, knick / weg)
    zh = (achsen(zeigt, flaeche) @ achsen(f, V((f.z, 0, -f.x)) * s).transposed()).to_quaternion()
    if knick is not None:                       # Speiche und Elle: den groessten Teil der Drehung macht der Unterarm
        r = zu.inverted() @ zh
        dreh = 2.0 * math.atan2(V((r.x, r.y, r.z)).dot(f), r.w)
        dreh = (dreh + math.pi) % (2.0 * math.pi) - math.pi
        zu = zu @ Quaternion(f, 0.65 * dreh)
    p.W['upper_arm' + e] = go.slerp(zo, anteil)
    p.W['forearm' + e] = gu.slerp(zu, anteil)
    p.W['hand' + e] = gh.slerp(zh, anteil)


def heranlegen(fig, p, s, knochen, nah, vor, u, pol, zeigt, flaeche, punkte=None, knick=None):
    """Hand auf eine Stelle am Koerper legen (Punkte in der Ruhehaltung, am Knochen mitgefuehrt): erst
    frei heraus nach `vor`, dann heran an `nah`; zurueck denselben Weg. So streift sie nichts."""
    if u > 0.0:
        fig._legen(p, p.ort)
        ziel = fig.starr(knochen) @ V(vor).lerp(V(nah), stufe(0.40, 1.0, u))
        greifen(fig, p, s, ziel, stufe(0.0, 0.55, u), pol, zeigt, flaeche, punkte, knick)


def wolf_idle(fig, t, dauer):
    """Teil 1 der Ruhe: steht versetzt, sieht sich nach beiden Seiten um und verlagert dabei das Gewicht."""
    keys = [
        (1.4, dict(kopf_dreh=17, hals_dreh=8, kopf_nick=-2)), (2.9, dict(kopf_dreh=17, hals_dreh=8, kopf_nick=-2)),
        (1.2, dict(x=-0.030, y=0.025, z=-0.030, becken_seit=-3.5, seit=3.0, dreh=5.0)),
        (3.2, dict(x=-0.004, y=0.012, z=-0.036, becken_seit=-0.5, seit=1.0, dreh=1.0)),
        (3.9, dict(kopf_dreh=-13, hals_dreh=-7, kopf_nick=3, kopf_seit=0)), (5.0, dict(kopf_dreh=-13, hals_dreh=-7, kopf_nick=2, kopf_seit=3)),
        (4.8, dict(x=-0.004, y=0.012, z=-0.036, becken_seit=-0.5, seit=1.0, dreh=1.0)),
        (1.6, dict(al_ab=12, ar_ab=12)), (3.3, dict(al_ab=16, ar_ab=15)), (4.9, dict(al_ab=16, ar_ab=15)),
        (1.8, dict(rute_seit=5)), (2.9, dict(rute_seit=-8)), (4.0, dict(rute_seit=6)), (4.9, dict(rute_seit=2)), (6.0, dict(rute_seit=5)),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)
    p = wolf_pose(atmen(stell(t), t))
    R.haltung(fig, p, stell, t, dauer)
    return p


def wolf_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe: holt den hinteren Fuss nach vorn und steht mit dem Gewicht auf der anderen Seite (der linke
    Lauf entlastet, Ferse hoch), knurrt kurz und tritt zurueck."""
    vorn, hinten = (WOLF['l_vor'], WOLF['l_seit']), (WOLF['r_vor'], WOLF['r_seit'])
    neben = (0.05, 0.09)
    keys = [
        # Gewicht nach vorn auf links, die rechte Pfote kommt nach
        (1.2, dict(x=0.045, y=-0.030, z=-0.045, becken_seit=3.0, becken_dreh=-6, seit=-1.0, kopf_dreh=2, hals_dreh=0, dreh=2)),
        *schritt('r', 0.9, 2.0, hinten, neben),
        (0.9, dict(r_aus=20)), (2.0, dict(r_aus=14)),
        # Gewicht auf rechts, der linke Lauf wird locker
        (3.0, dict(x=-0.062, y=-0.020, z=-0.022, becken_seit=-5.5, becken_dreh=5, seit=4.5, dreh=-5, l_neig=0)),
        (3.7, dict(l_neig=-17, kopf_dreh=-14, hals_dreh=-8, kopf_nick=2, vor=2)),
        (4.8, dict(lefze=0.0, maul=0.0)), (5.5, dict(lefze=1.0, maul=0.55, kopf_nick=6)), (6.5, dict(lefze=1.0, maul=0.5, kopf_nick=6)),
        (7.2, dict(lefze=0.0, maul=0.0, kopf_dreh=-14, hals_dreh=-8, kopf_nick=0)),
        (7.0, dict(l_neig=-17, x=-0.062, becken_seit=-5.5, becken_dreh=5, seit=4.5, dreh=-5)),
        (7.8, dict(l_neig=0, x=0.040, y=-0.020, z=-0.045, becken_seit=3.0, becken_dreh=-2, seit=0.0, dreh=0, kopf_dreh=0)),
        *schritt('r', 7.7, 8.9, neben, hinten), (7.7, dict(r_aus=14)), (8.9, dict(r_aus=20)),
        (1.4, dict(ar_ab=20)), (2.4, dict(ar_ab=15)), (7.5, dict(ar_ab=15)), (8.2, dict(ar_ab=20)), (0.9, dict(al_ab=22)), (2.0, dict(al_ab=16)),
        # die Rute haengt; sie pendelt nur beim Umsetzen einmal aus und hebt sich beim Knurren
        (0.7, dict(rute_seit=5)), (1.6, dict(rute_seit=-13)), (2.6, dict(rute_seit=8)), (3.5, dict(rute_seit=-3)), (4.4, dict(rute_seit=0)),
        (4.8, dict(rute_hoch=0, rute_bogen=10)), (5.7, dict(rute_hoch=20, rute_bogen=2)), (6.5, dict(rute_hoch=20, rute_bogen=2)),
        (7.5, dict(rute_hoch=0, rute_bogen=10)),
        (7.7, dict(rute_seit=0)), (8.5, dict(rute_seit=12)), (9.3, dict(rute_seit=2)), (9.9, dict(rute_seit=5)),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)
    p = wolf_pose(atmen(stell(t), t))
    R.haltung(fig, p, stell, t, dauer)
    # entlastet: die linke Hand liegt auf der Huefte
    heranlegen(fig, p, 1, 'hips', (0.242, -0.015, 1.074), (0.37, -0.09, 1.02), huelle(t, 2.2, 3.8, 6.5, 8.1), (0.9, 0.35, -0.1),
               (-0.20, -0.78, -0.58), (-1.0, 0.0, -0.15))
    return p


def wolf_track(fig, t, dauer):
    """Nimmt eine Faehrte auf: geht in die tiefe Hocke, stuetzt die linke Hand auf den Boden, wittert
    dicht am Boden von links nach rechts, hebt den Kopf, prueft die Luft und richtet sich auf."""
    hocke = dict(l_neig=20, r_neig=-8, r_aus=24, x=0.0, y=0.060, z=-0.40, becken_vor=30, becken_dreh=-4, becken_seit=0,
                 vor=44, dreh=0, seit=0, rute_hoch=50, rute_bogen=34, rute_seit=8)
    auf = {n: hocke[n] for n in ('l_neig', 'r_neig', 'r_aus', 'z', 'becken_vor', 'rute_bogen')}
    keys = [
        (0.8, dict(kopf_nick=18, kopf_dreh=10, hals_nick=8)),                       # etwas liegt in der Luft
        (2.3, {**hocke, 'hals_nick': 6, 'kopf_nick': -20, 'kopf_dreh': 12}),
        (3.4, dict(hals_dreh=18, kopf_dreh=20, hals_nick=16, kopf_nick=-12, dreh=8, x=0.02, vor=48)),
        (4.6, dict(hals_dreh=18, kopf_dreh=20, hals_nick=16, kopf_nick=-12, dreh=8, x=0.02)),
        (6.6, dict(hals_dreh=-18, kopf_dreh=-22, hals_nick=18, kopf_nick=-10, dreh=-9, x=-0.03, vor=50, y=0.045)),
        (7.8, dict(hals_dreh=-18, kopf_dreh=-22, hals_nick=18, kopf_nick=-10, dreh=-9, x=-0.03, vor=50, y=0.045, rute_hoch=50, rute_bogen=34, rute_seit=8, kopf_seit=0)),
        # hat etwas: Kopf hoch, Rute steif
        (8.3, dict(hals_dreh=-8, kopf_dreh=-10, hals_nick=-16, kopf_nick=-44, vor=43, dreh=-4, x=0.0, rute_hoch=74, rute_bogen=10, rute_seit=2, kopf_seit=-6)),
        (9.6, dict(hals_dreh=-8, kopf_dreh=-10, hals_nick=-16, kopf_nick=-46, vor=43, dreh=-4, rute_hoch=74, rute_bogen=10, rute_seit=2, kopf_seit=-6, y=0.060)),
        (10.0, dict(auf)),
        (10.2, dict(lefze=0.0)), (10.8, dict(lefze=0.8)), (11.4, dict(lefze=0.8)), (12.0, dict(lefze=0.0)),
        (11.9, dict(z=-0.05, becken_vor=2, vor=2, y=0.03, kopf_nick=-12, hals_nick=-6, hals_dreh=-4, kopf_dreh=-6, l_neig=0, r_neig=0, kopf_seit=0, rute_hoch=6)),
        # beim Schnueffeln zuckt nur die Rutenspitze
        (4.8, dict(rute_seit=8)), (5.3, dict(rute_seit=20)), (5.9, dict(rute_seit=-6)), (6.6, dict(rute_seit=8)),
        (12.6, dict(kopf_nick=-12, kopf_dreh=-6)),
        # beim Hocken und Aufstehen die Ellbogen weiter heraus, damit die Haende an den Schenkeln vorbeikommen
        (1.6, dict(al_ab=28, ar_ab=30, al_vor=10, ar_vor=14)), (10.9, dict(al_ab=28, ar_ab=30, al_vor=10, ar_vor=14)),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)
    k = stell(t)
    atmen(k, t, 1.0 - 0.6 * huelle(t, 1.0, 2.0, 10.0, 11.5))
    # Schnueffeln: kurze Stoesse am Boden, danach zwei tiefe Zuege in der Luft
    boden = huelle(t, 2.4, 2.9, 7.4, 7.9) * max(0.0, welle(t, 1.75, 0.1)) ** 0.5
    k['kopf_nick'] += 3.2 * boden * welle(t, 0.29)
    k['vor'] += 0.8 * boden * welle(t, 0.29, 0.2)
    k['kopf_nick'] -= 5.0 * huelle(t, 8.5, 8.8, 9.0, 9.3)
    p = wolf_pose(k)
    # linke Hand auf den Boden, rechter Unterarm auf das rechte Knie
    greifen(fig, p, 1, V((0.285, -0.300, 0.118)), huelle(t, 1.3, 2.4, 9.5, 10.5), (0.8, 0.5, 0.2), (0.10, -0.62, -0.78), (0.0, 0.78, -0.62))
    knie = fig.lage('shin.R').translation
    greifen(fig, p, -1, knie + V((0.010, -0.125, 0.145)), huelle(t, 1.2, 2.3, 9.3, 10.3), (-0.9, 0.3, 0.3), (0.25, -0.75, -0.62), (0.0, 0.62, -0.78))
    R.haltung(fig, p, stell, t, dauer)
    return p


def wolf_stretch(fig, t, dauer):
    """Streckt sich: Arme hoch, auf die Krallen, Ruecken durch und gaehnen; dann den rechten Lauf lang
    nach hinten; zuletzt schuettelt sie das Fell aus."""
    vorn, hinten = (WOLF['l_vor'], WOLF['l_seit']), (WOLF['r_vor'], WOLF['r_seit'])
    weit = (-0.30, 0.03)
    oben = dict(al_ab=101, ar_ab=105, al_beuge=100, ar_beuge=104, al_vor=-4, ar_vor=-4, al_knick=-14, ar_knick=-14, al_dreh=-70, ar_dreh=-70)
    keys = [
        (0.7, dict(vor=8, kopf_nick=12, z=-0.06, al_ab=26, ar_ab=26, al_beuge=60, ar_beuge=60, rute_hoch=4)),
        (2.1, dict(oben, vor=-13, kopf_nick=-16, hals_nick=-8, z=0.035, l_neig=-15, r_neig=-15, maul=1.0, rute_hoch=26, rute_bogen=30, seit=0,
                   becken_seit=0, becken_vor=6, x=0.0, y=0.0, kopf_dreh=0, dreh=0, becken_dreh=-5)),
        (2.9, dict(oben, seit=9, rute_seit=-8, maul=1.5, becken_seit=-4, kopf_seit=5)),
        (3.8, dict(oben, seit=-9, maul=1.45, becken_seit=4, kopf_seit=-5, vor=-14, z=0.035, l_neig=-15, r_neig=-15, kopf_nick=-18, hals_nick=-8, rute_hoch=28, rute_bogen=34, rute_seit=10)),
        (4.8, dict(maul=0.0, seit=0, becken_seit=1, kopf_seit=0, kopf_nick=4, hals_nick=0, vor=6, z=-0.05, l_neig=0, r_neig=0, x=0.04, y=-0.04,
                   rute_hoch=6, rute_bogen=10, rute_seit=4, becken_vor=0)),
        (4.9, dict(al_ab=24, ar_ab=26, al_beuge=30, ar_beuge=30, al_vor=6, ar_vor=0, al_dreh=0, ar_dreh=0, al_knick=6, ar_knick=8)),
        # der rechte Lauf lang nach hinten, die Arme gehen mit
        *schritt('r', 4.8, 5.7, hinten, weit),
        (4.8, dict(r_aus=20)), (5.7, dict(r_aus=6)),
        (6.3, dict(r_neig=-38, z=-0.115, y=-0.075, vor=-4, kopf_nick=-10, al_vor=-26, ar_vor=-26, al_ab=26, ar_ab=26, al_beuge=12, ar_beuge=12,
                   becken_vor=8, rute_hoch=42, rute_bogen=16, rute_seit=14)),
        (7.0, dict(r_neig=-38, z=-0.125, y=-0.085, vor=-6, kopf_nick=-12, al_vor=-28, ar_vor=-28, r_vor=weit[0], r_seit=weit[1], becken_vor=8, rute_hoch=42, rute_bogen=16, rute_seit=14)),
        (7.5, dict(r_neig=0, z=-0.06, y=-0.03, vor=8, becken_vor=0)),
        *schritt('r', 7.4, 8.2, weit, hinten), (7.4, dict(r_aus=6)), (8.2, dict(r_aus=20)),
        (8.3, dict(vor=16, kopf_nick=10, z=-0.075, x=0.0, y=0.02, al_ab=26, ar_ab=26, al_vor=4, ar_vor=0, al_beuge=34, ar_beuge=34, rute_hoch=12, rute_bogen=14, rute_seit=3)),
        (9.4, dict(vor=12, kopf_nick=8, z=-0.065, al_ab=26, ar_ab=26, rute_hoch=8)),
    ]

    def stell(z):
        k = spur(keys, z, dauer, WOLF)
        k['rute_wedel'] = 24 * huelle(z, 8.4, 8.8, 9.2, 9.9) * welle(z, 0.27, -0.45)
        return k
    k = atmen(stell(t), t, 1.0 - huelle(t, 0.5, 1.2, 9.0, 9.8))
    # Fell ausschuetteln, vom Kopf zur Rute
    sch = huelle(t, 8.2, 8.5, 9.0, 9.7)
    k['kopf_seit'] += 15 * sch * welle(t, 0.27)
    k['kopf_dreh'] += 10 * sch * welle(t, 0.27, 0.1)
    k['dreh'] += 9 * sch * welle(t, 0.27, -0.12)
    k['becken_dreh'] += 4 * sch * welle(t, 0.27, -0.3)
    p = wolf_pose(k)
    R.haltung(fig, p, stell, t, dauer)
    return p


def wolf_gesture(fig, t, dauer):
    """Heult den Himmel an: duckt sich, setzt den rechten Fuss breiter und wirft Kopf und Brust zurueck."""
    hinten, breit = (WOLF['r_vor'], WOLF['r_seit']), (-0.10, 0.12)
    heult = dict(vor=-12, kopf_nick=-33, hals_nick=-20, al_ab=32, ar_ab=34, al_vor=-15, ar_vor=-15, al_beuge=28, ar_beuge=28, al_knick=-20, ar_knick=-20,
                 rute_hoch=24, rute_bogen=22, rute_seit=3, z=-0.030, x=-0.020, l_neig=-6, r_neig=-6, kopf_dreh=0, dreh=0, maul=1.35)
    lang = dict(heult, vor=-15, kopf_nick=-40, hals_nick=-24, al_ab=36, ar_ab=38, rute_hoch=30, rute_bogen=26, z=-0.012, l_neig=-10, r_neig=-10, maul=1.45)
    keys = [
        *schritt('r', 0.2, 0.9, hinten, breit),
        (1.2, dict(vor=12, kopf_nick=16, hals_nick=6, z=-0.12, x=-0.01, al_ab=21, ar_ab=21, al_beuge=44, ar_beuge=44, al_vor=8, ar_vor=8, rute_hoch=3, maul=0.1)),
        (2.4, heult), (4.6, lang),
        (5.9, dict(vor=4, kopf_nick=6, hals_nick=2, maul=0.0, l_neig=0, r_neig=0, z=-0.05, rute_hoch=2, rute_bogen=10, x=0.03)),
        *schritt('r', 5.8, 6.6, breit, hinten),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)
    k = atmen(stell(t), t, 1.0 - huelle(t, 0.4, 1.2, 5.2, 6.4))
    k['kopf_nick'] += 1.2 * huelle(t, 2.4, 2.8, 4.4, 4.9) * welle(t, 0.45)
    p = wolf_pose(k)
    R.haltung(fig, p, stell, t, dauer)
    return p


# =============================================================================
# Fuchsmagierin (Statur und Beine der Werwoelfin)
# =============================================================================

FUCHS = dict(WOLF, l_vor=0.05, l_seit=0.012, l_aus=4.0, r_vor=-0.03, r_seit=0.018, r_aus=10.0, x=-0.012, y=0.0, z=-0.012,
             vor=0.0, dreh=2.0, seit=1.5, becken_dreh=-4.0, becken_seit=-1.5, kopf_nick=5.0, kopf_dreh=3.0,
             al_ab=15.0, al_vor=4.0, al_beuge=16.0, al_knick=4.0, ar_ab=15.0, ar_vor=0.0, ar_beuge=20.0, ar_knick=5.0,
             rute_hoch=3.0, rute_bogen=16.0, rute_seit=-6.0)


def _fuchs_maul(auf, lefze=0.0):
    from fuchs_natur_clips import maul
    return maul(auf)


def fuchs_idle(fig, t, dauer):
    """Teil 1 der Ruhe: steht ruhig, sieht sich nach beiden Seiten um und verlagert das Gewicht; die Rute haengt und pendelt aus."""
    keys = [
        (1.2, dict(kopf_dreh=14, hals_dreh=6, kopf_seit=-3)), (2.8, dict(kopf_dreh=14, hals_dreh=6, kopf_seit=-3, x=-0.012, becken_seit=-1.5)),
        (1.4, dict(seit=1.5, dreh=2, z=-0.012)), (4.0, dict(x=0.012, becken_seit=1.2, seit=-0.5, dreh=-1, z=-0.014)),
        (4.2, dict(kopf_dreh=-13, hals_dreh=-5, kopf_seit=3, kopf_nick=7)), (5.6, dict(kopf_dreh=-13, hals_dreh=-5, kopf_seit=5, kopf_nick=6)),
        (5.4, dict(x=0.012, becken_seit=1.2, seit=-0.5, dreh=-1, z=-0.014)),
        (2.6, dict(rute_seit=-6)), (3.8, dict(rute_seit=8)), (4.9, dict(rute_seit=0)), (5.7, dict(rute_seit=3)), (6.6, dict(rute_seit=-9)), (7.3, dict(rute_seit=-6)),
    ]
    stell = lambda z: spur(keys, z, dauer, FUCHS)
    p = wolf_pose(atmen(stell(t), t, periode=dauer / 2), _fuchs_maul)
    R.haltung(fig, p, stell, t, dauer)
    return p


def fuchs_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe: laesst ein Fuchsfeuer ueber der offenen rechten Hand aufgehen. Sie sieht ihm zu, es steigt etwas
    auf, erlischt, und die Hand sinkt. Die Hand bleibt frei in der Luft (Nutzervorgabe 2026-12-23: keine verschraenkten Arme)."""
    import fuchsfeuer as FF
    schaut = dict(kopf_dreh=-25, hals_dreh=-10, kopf_nick=20, hals_nick=9)
    keys = [
        # Gewicht auf links, die rechte Hand kommt nach aussen vor
        (1.9, dict(schaut, kopf_seit=0, x=0.022, becken_seit=2.5, seit=-1.5, becken_dreh=0, dreh=-4, vor=0)),
        (3.7, dict(schaut, kopf_seit=0)), (4.7, dict(schaut, kopf_seit=9)), (6.1, dict(schaut, kopf_seit=9, kopf_nick=14, hals_nick=7)),
        (7.3, dict(kopf_dreh=-10, hals_dreh=-4, kopf_seit=2, kopf_nick=8, hals_nick=FUCHS['hals_nick'])),
        (7.7, dict(x=0.022, becken_seit=2.5, seit=-1.5, becken_dreh=0, dreh=-4, vor=0)),
        (0.6, dict(rute_seit=-6)), (1.9, dict(rute_seit=10)), (2.9, dict(rute_seit=1)), (4.0, dict(rute_seit=5, rute_bogen=16)),
        (4.7, dict(rute_seit=20, rute_bogen=30)), (5.4, dict(rute_seit=-14, rute_bogen=30)), (6.2, dict(rute_seit=6, rute_bogen=18)),
        (7.1, dict(rute_seit=2, rute_bogen=16)), (7.8, dict(rute_seit=2)), (8.7, dict(rute_seit=-10)), (9.3, dict(rute_seit=-6)),
    ]
    stell = lambda z: spur(keys, z, dauer, FUCHS)
    p = wolf_pose(atmen(stell(t), t, periode=dauer / 3), _fuchs_maul)
    R.haltung(fig, p, stell, t, dauer)
    u = huelle(t, 0.6, 2.3, 6.8, 8.8)               # Handflaeche nach oben, wie eine Schale
    hub = 0.012 * welle(t + 2.9, 2.6)
    heranlegen(fig, p, -1, 'chest', (-0.385, -0.250, 1.165 + hub), (-0.385, -0.195, 1.045), u, (-0.35, 0.75, -0.55), (-0.42, -0.88, 0.16), (0.10, 0.10, 1.0))
    an = huelle(t, 2.3, 3.2, 6.3, 6.9)
    if an > 0.0:
        fig._legen(p, p.ort)
        gross, nx, ny, streck = FF.flackern(t, an)
        hand = fig.lage('hand.R')
        p.feuer = (hand @ V((0, 0.075, 0)) + V((0, 0, 0.048 + 0.040 * stufe(3.7, 6.5, t))), gross, nx, ny, streck)
    return p


def fuchs_gesture(fig, t, dauer):
    """Zaubert einmal (Haltungen aus c_cast): Kraft sammeln, heben, mit der Rechten vorstossen."""
    from fuchs_clips import c_cast, arme
    u = t / dauer
    ruhe = fuchs_idle(fig, 0.0, 8.0)
    sammeln, heben, stoss, nach = (c_cast(fig, None, i, 8) for i in (0, 2, 4, 5.5))
    sammeln = P(pose(rumpf(vor=6, kopf_nick=14), arme(ab=13, vor=36, dreh=24, beuge=92, udreh=-20)))
    for q in (sammeln, heben, stoss, nach):         # Beine und Rute bleiben die der Ruhehaltung
        for n in ('thigh', 'shin', 'foot', 'toe'):
            for e in ('.L', '.R'):
                if n + e in ruhe.W:
                    q.W[n + e] = ruhe.W[n + e]
        q.ziel = dict(ruhe.ziel)
        q.boden = q.passen = False
    p = fig.folge([(0.0, ruhe), (0.22, sammeln), (0.44, heben, 'aus'), (0.56, stoss, 'an'), (0.72, nach, 'aus'), (1.0, ruhe)], u)
    for n, v in _fuchs_maul(0.55 * stufe(0.46, 0.55, u) * (1.0 - stufe(0.68, 0.84, u))).items():
        p.L[n] = B.q(v)
    p.boden = p.passen = False

    def stell(z):                               # die Rute strafft sich mit dem Zauber und schwingt aus
        a = z / dauer
        hub = huelle(a, 0.10, 0.42, 0.58, 0.88)
        return dict(FUCHS, rute_hoch=FUCHS['rute_hoch'] + 24 * hub, rute_bogen=FUCHS['rute_bogen'] + 16 * hub,
                    rute_seit=FUCHS['rute_seit'] + 14 * huelle(a, 0.46, 0.56, 0.58, 0.72) - 6 * huelle(a, 0.62, 0.72, 0.74, 0.88))
    R.haltung(fig, p, stell, t, dauer)
    return p


# =============================================================================
# Gesicht der feinen Figuren (frau.py): blinzeln, Kiefer, Zunge
# =============================================================================

def lidachsen(m):
    """Drehachse je Lid laengs der Lidspalte, fuer Augen, die weit seitlich sitzen (m = Masse der Figur)."""
    a, b = math.radians(m.auge_dreh), math.radians(m.lid_schraeg)
    return {e: V((math.cos(b) * math.cos(a), s * math.cos(b) * math.sin(a), s * math.sin(b))) for s, e in ((1, '.L'), (-1, '.R'))}


def blinzeln(p, t, zeiten, zu=48.0, dauer=0.22, achsen=None):
    """Schliesst die Lider kurz zu den angegebenen Zeiten."""
    a = max([0.0] + [1.0 - abs(t - z) / (dauer / 2) for z in zeiten])
    a = min(1.0, 1.6 * stufe(0.0, 1.0, a))
    for e in ('.L', '.R'):
        p.L['lid' + e] = B.q([(achsen[e] if achsen else X, zu * a)])


def zuengeln(p, t, zeiten, lang=0.085, dauer=0.85, zischen=0.0):
    """Streckt zu den angegebenen Zeiten die gespaltene Zunge heraus, sie flattert auf und ab und
    verschwindet wieder. Sie kommt durch die Kerbe in der Oberlippe, das Maul bleibt zu; zischen (Grad) klappt es auf."""
    raus, u = 0.0, 0.0
    for z in zeiten:
        if z <= t <= z + dauer:
            u = (t - z) / dauer
            raus = huelle(u, 0.0, 0.24, 0.74, 1.0)
    p.L['jaw'] = B.q([(X, zischen)])
    p.L['tongue1'] = B.q([(X, -0.6 * zischen)])                       # beim Zischen liegt sie zwischen den Kiefern
    p.schub = {'tongue1': V((0.0, -lang * raus, 0.0))}
    for k in range(3, 6):                                           # bis tongue2 steckt sie in der Kerbe
        w = raus * (4.0 + 20.0 * math.sin(2 * math.pi * (3.2 * u - 0.13 * k)))
        p.L['tongue%d' % k] = B.q([(X, w)])


# =============================================================================
# Lamia: der Schwanz ist nie ganz still
# =============================================================================

def _lamia_ruhe(fig, t, dauer, zu, blick, neig, schwung, lider, zunge):
    """Wiegt sich einmal zur Seite `zu` (1 = links, -1 = rechts) und zurueck; das Schwanzende hebt sich und schwingt mit
    `schwung` Grad. Alles steht am Anfang und Ende still, nur so folgen die Teile in jeder Reihenfolge aufeinander."""
    import lamia_clips as L
    atem = 0.5 + 0.5 * welle(t, dauer / 2, -0.25)
    w = zu * (0.5 + 0.5 * welle(t, dauer, -0.25))
    dreh = B_kurve(blick, t / dauer)
    p = P(pose(L.st(), rumpf(vor=2 - 2.2 * atem, dreh=5 * w, seit=4 * w, becken_seit=-2.5 * w, kopf_nick=2 * atem, kopf_dreh=dreh, kopf_seit=-neig * dreh),
               L.hals(nick=1 - 1.2 * atem, dreh=0.4 * dreh),
               B.arm(1, ab=16 + 2 * atem, vor=9 + 4 * w, dreh=16, beuge=36 + 5 * atem, hand_knick=-8),
               B.arm(-1, ab=16 + 2 * atem, vor=9 - 4 * w, dreh=16, beuge=36 + 5 * atem, hand_knick=-8),
               ort=(0.022 * w, 0.0, 0.0)))
    aus = huelle(t, 0.0, 1.4, dauer - 1.4, dauer)
    form = L.Form().misch(L.aufgerichtet(1.92, hoch=74, dreh=zu * schwung * aus * welle(t, dauer / 2)), 0.55 + 0.22 * welle(t, dauer, -0.25))
    p = L.mit_schwanz(fig, p, form)
    if 'jaw' in fig.eltern:
        import lamia_fein
        blinzeln(p, t, lider, zu=76.0, achsen=lidachsen(lamia_fein.MASS))
        zuengeln(p, t, zunge)
    return p


def lamia_idle(fig, t, dauer):
    """Teil 1 der Ruhe: wiegt sich nach links ueber die Schnecke, sieht dorthin und zuengelt."""
    return _lamia_ruhe(fig, t, dauer, 1, [(0, 0), (0.30, 15), (0.66, 15), (1, 0)], 0.3, 15.0, (1.1, 4.9), (2.6, 3.6))


def lamia_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe: wiegt sich nach rechts, sieht hin, legt den Kopf schraeger und zuengelt zuletzt nach vorn."""
    return _lamia_ruhe(fig, t, dauer, -1, [(0, 0), (0.24, -17), (0.56, -20), (0.82, 0), (1, 0)], 0.5, 18.0, (2.0, 2.35, 5.0), (5.6,))


def lamia_gesture(fig, t, dauer):
    """Andacht: haelt die Haende wie eine Schale vor die Brust und senkt den Kopf, das Schwanzende steht auf
    wie ein Krummstab und wiegt sich; dann oeffnet sie die Arme."""
    import lamia_clips as L
    ruhe = lamia_idle(fig, 0.0, 6.5)
    andacht = P(pose(L.st(), rumpf(vor=6, kopf_nick=16), L.hals(6), L.arme(ab=20, vor=30, beuge=70, dreh=10) if 'jaw' in fig.eltern else L.beten(1.0)))
    offen = P(pose(L.st(), rumpf(vor=-7, kopf_nick=-12), L.hals(-6), L.arme(ab=28, vor=36, beuge=62, dreh=-12, hand_knick=-20)))
    for q in (ruhe, andacht, offen):                # der Schwanz kommt unten neu dazu
        for n in [n for n in q.W if n.startswith('tail')]:
            del q.W[n]
    u = t / dauer
    p = fig.folge([(0.0, ruhe), (0.22, andacht), (0.52, andacht), (0.70, offen), (0.80, offen), (1.0, ruhe)], u)
    if 'jaw' in fig.eltern:                        # die feinen Haende duerfen sich nicht durchdringen
        import lamia
        a = huelle(u, 0.02, 0.26, 0.50, 0.70)
        for s in (1, -1):
            nah, vor = (V(q) + lamia.VERSATZ for q in ((s * 0.115, -0.285, 1.215), (s * 0.17, -0.300, 1.120)))
            heranlegen(fig, p, s, 'chest', nah, vor, a, (s * 0.45, 0.30, -0.9), (-s * 0.25, -0.75, 0.62), (-s * 0.30, 0.55, 0.70),
                       fig.arm_punkte(s), knick=18.0)
    anfang = L.Form().misch(L.aufgerichtet(1.92, hoch=74), 0.33)
    steht = L.aufgerichtet(1.92, hoch=80, dreh=14 * welle(t, 1.8))
    p = L.mit_schwanz(fig, p, anfang.misch(steht, huelle(u, 0.04, 0.26, 0.74, 0.98)))
    if 'jaw' in fig.eltern:
        import lamia_fein
        blinzeln(p, t, (2.2,), zu=76.0, dauer=2.9, achsen=lidachsen(lamia_fein.MASS))              # Andacht mit geschlossenen Augen
        zuengeln(p, t, (4.15,), dauer=1.1, zischen=30.0 * huelle(t, 3.75, 4.10, 4.95, 5.45))       # mit offenen Armen faucht sie
    return p


def B_kurve(keys, u):
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if u <= b:
            return x + (y - x) * stufe(a, b, u)
    return keys[-1][1]


# =============================================================================
# Harpie: ruckt mit dem Kopf wie ein Vogel, tritt von einem Fuss auf den anderen
# =============================================================================

# Nutzervorgabe 2026-12-23: Hinten fehlt die Stuetzzehe, darum liegt das Gewicht immer auf dem Ballen. Die Fuesse
# stehen so weit hinten, dass die Ballen unter dem Schwerpunkt liegen; stand_messen() rechnet das nach.
# *_vor, *_seit, *_hoch: Ballen gegen die Bauhaltung (m). *_neig: Lauf (+ = flacher, - = steiler, Ferse hoch).
# *_kipp: Fuss in der Luft (- = Krallen nach unten). *_krall: Zehen einrollen (Grad je Glied).
HARPIE = dict(
    l_vor=-0.030, l_seit=0.002, l_hoch=0.0, l_neig=-4.0, l_kipp=0.0, l_aus=7.0, l_krall=0.0,
    r_vor=-0.105, r_seit=0.010, r_hoch=0.0, r_neig=-2.0, r_kipp=0.0, r_aus=14.0, r_krall=0.0,
    x=0.0, y=-0.027, z=-0.022,
    vor=5.0, dreh=3.0, seit=0.0, becken_dreh=-5.0, becken_vor=3.0, becken_seit=0.0,
    kopf_nick=-6.0, kopf_dreh=0.0, kopf_seit=0.0, hals_nick=0.0, hals_dreh=0.0, luft=0.0)


def vogelbein(p, k):
    """Beine der Harpie mit festem Ballen; ersetzt, was die Haltung p dort hatte."""
    import harpie
    import harpie_bein
    import harpie_fein
    for s, e, a in ((1, '.L', 'l_'), (-1, '.R', 'r_')):
        vor, seit, hoch, neig, kipp, aus, krall = (k[a + n] for n in ('vor', 'seit', 'hoch', 'neig', 'kipp', 'aus', 'krall'))
        fuss = B.q([(X, -(neig + kipp)), (Z, aus * s)])
        arm = harpie_fein.gedehnt(harpie.sp(harpie.HOCKE, s)) - harpie_fein.gedehnt(harpie.fuss_lage(s)[0](*harpie.BALLEN))
        p.ziel[s] = fuss @ arm - arm + V((s * seit, -vor, hoch))
        for n in ('thigh', 'shin'):
            p.W.pop(n + e, None)
        p.W['foot' + e] = fuss
        p.W['toe' + e] = B.q([(X, -kipp * 0.8), (Z, aus * s)])
        for i in range(3):
            r = harpie_bein.sp(harpie_bein.zehe_punkt(i, 1.0) - harpie_bein.zehe_punkt(i, 0.0), s)
            achse = tuple(V((r.x, r.y, 0.0)).normalized().cross(V((0, 0, -1))))
            p.L['zeh%da%s' % (i + 1, e)] = B.q([(achse, krall)])
            p.L['zeh%db%s' % (i + 1, e)] = B.q([(achse, 1.25 * krall)])
    p.boden = p.passen = False


def harpie_pose(k, atem=0.0):
    import harpie_clips as H
    luft = k['luft']
    p = P(pose(rumpf(vor=k['vor'] - 2 * atem, dreh=k['dreh'], seit=k['seit'], becken_dreh=k['becken_dreh'], becken_vor=k['becken_vor'],
                     becken_seit=k['becken_seit'], kopf_dreh=k['kopf_dreh'], kopf_nick=k['kopf_nick'] + 2 * atem, kopf_seit=k['kopf_seit']),
               H.hals(nick=k['hals_nick'], dreh=k['hals_dreh']),
               H.fl(1, zu=1.0 - 4 * luft, ab=13 + 60 * luft, beuge=24 + 2 * atem),
               H.fl(-1, zu=1.0 - 4 * luft, ab=13 + 60 * luft, beuge=24 + 2 * atem),
               ort=(k['x'], k['y'], k['z'] + 0.003 * atem)))
    vogelbein(p, k)
    return p


def _halt(t0, t1, dreh, seit=0.0, nick=-6.0):
    """Schluessel: der Kopf der Harpie steht von t0 bis t1 still in dieser Blickrichtung."""
    return [(z, dict(kopf_dreh=dreh, kopf_seit=seit, kopf_nick=nick, hals_dreh=0.35 * dreh)) for z in (t0, t1)]


def harpie_idle(fig, t, dauer):
    """Teil 1 der Ruhe: steht auf den Ballen, sieht sich ruckartig um wie ein Vogel und ruckt die Fluegel zurecht. Dazwischen
    haelt sie still: die Wechsel dauern nur 0,15 bis 0,45 s (Nutzervorgabe 2026-12-23: ruckartig wie ein Vogel)."""
    keys = [
        *_halt(0.9, 1.0, 0), *_halt(1.25, 2.6, 24, 0), *_halt(2.85, 3.9, 12, 13), *_halt(4.20, 5.9, -22, 0), *_halt(6.15, 6.6, 0, 0),
        (4.85, dict(luft=0)), (5.03, dict(luft=0.06)), (5.21, dict(luft=0.01)), (5.39, dict(luft=0.06)), (5.60, dict(luft=0)),
    ]
    k = spur(keys, t, dauer, HARPIE)
    p = harpie_pose(k, 0.5 + 0.5 * welle(t, dauer / 2, -0.25))
    blinzeln(p, t, (0.95, 3.3, 4.05, 6.0), dauer=0.18)
    return p


def harpie_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe: verlagert das Gewicht auf das linke Bein, zieht das rechte hoch, rollt die Krallen ein, streckt sie
    einmal und setzt den Fuss wieder ab."""
    ein = dict(x=0.125, seit=-1.0, becken_seit=3.0, becken_dreh=-2.0, dreh=1.0, y=-0.030, vor=6.0)
    luft = dict(r_hoch=0.185, r_vor=-0.060, r_seit=-0.012, r_kipp=-34.0, r_krall=34.0, r_aus=4.0)
    keys = [
        (0.65, dict(x=0.0, y=-0.027, seit=0, becken_seit=0, becken_dreh=-5, dreh=3, vor=5, luft=0)), (1.10, dict(ein, l_neig=-4)),
        (1.05, dict(r_hoch=0, r_vor=-0.105, r_seit=0.010, r_kipp=0, r_krall=0, r_aus=14)), (1.22, dict(r_hoch=0.075, r_kipp=-4, r_krall=6)), (1.50, dict(luft, luft=0.055)),
        *_halt(0.75, 2.0, 0, 0), *_halt(2.25, 3.6, -20, 0, 2.0), *_halt(3.85, 4.8, -20, -12, 6.0),
        (3.20, dict(r_krall=34)), (3.35, dict(r_krall=-6, r_kipp=-22)), (4.05, dict(r_krall=-6, r_kipp=-22)), (4.20, dict(r_krall=38, r_kipp=-34)),
        (5.70, dict(luft, luft=0.055, r_krall=38)), (5.92, dict(r_krall=2, r_hoch=0.085, r_kipp=-6)), (6.10, dict(r_hoch=0, r_vor=-0.105, r_seit=0.010, r_kipp=0, r_krall=0, r_aus=14)),
        (6.10, dict(ein, luft=0.02)), (6.55, dict(x=0.0, y=-0.027, seit=0, becken_seit=0, becken_dreh=-5, dreh=3, vor=5, luft=0)),
        *_halt(5.05, 6.2, 5, 0), *_halt(6.40, 6.8, 0, 0),
    ]
    k = spur(keys, t, dauer, HARPIE)
    p = harpie_pose(k, 0.5 + 0.5 * welle(t, dauer / 2, -0.25))
    blinzeln(p, t, (2.1, 3.7, 4.0, 5.1), dauer=0.18)
    return p


def ruck(keys, u):
    """Wie ein Vogel: haelt still und springt dann in wenigen Bildern weiter. keys: [(Zeit, Dauer des Sprungs, Haltung)];
    die Haltung steht nach Zeit + Dauer und bleibt bis zum naechsten Schluessel. Liefert Schluessel fuer Figur.folge() bzw. spur()."""
    aus = [(0.0, keys[0][2])]
    for z, d, p in keys[1:]:
        alt = aus[-1][1]
        aus += [(z, alt), (z + d, {**alt, **p} if isinstance(p, dict) else p)]
    return aus


def harpie_gesture(fig, t, dauer):
    """Droht und ruft wie ein Vogel, alles in Rucken: mustert ihr Gegenueber schief, duckt sich, reisst die Fluegel auf und
    kraechzt mit offenem Schnabel, schlaegt zweimal zu, schuettelt das Gefieder und legt die Fluegel an."""
    import harpie_clips as H
    ruhe = harpie_pose(HARPIE)
    halb = P(pose(rumpf(vor=9, dreh=3, kopf_nick=-6), H.fl(1, zu=0.75, ab=15, beuge=30), H.fl(-1, zu=0.75, ab=15, beuge=30)))
    weit, schlag, nach = (H.c_cast(fig, None, i, 8) for i in (2.6, 4.4, 5.4))
    links, rechts = (P(pose(rumpf(vor=-4, dreh=3 + 8 * w), H.fl(1, zu=0.25 if w > 0 else 0.45, ab=16, udreh=32 + 5 * w),
                            H.fl(-1, zu=0.45 if w > 0 else 0.25, ab=16, udreh=32 - 5 * w))) for w in (1, -1))
    p = fig.folge([k + ('aus',) for k in ruck([(0, 0, ruhe), (1.00, 0.13, halb), (1.38, 0.17, weit), (2.20, 0.13, schlag), (2.36, 0.10, nach), (2.60, 0.17, weit),
                                               (3.05, 0.13, schlag), (3.21, 0.10, nach), (3.45, 0.13, links), (3.60, 0.10, rechts), (3.72, 0.10, links),
                                               (3.84, 0.10, rechts), (3.98, 0.20, halb), (4.28, 0.20, ruhe)], t)], t)
    r = {n: HARPIE[n] for n in ('y', 'z', 'l_neig', 'r_neig')}
    duck, hoch, tief = (dict(z=-0.085, y=-0.022, l_neig=5, r_neig=7), dict(z=0.016, y=-0.045, l_neig=-17, r_neig=-15), dict(z=-0.050, y=-0.012, l_neig=2, r_neig=4))
    k = spur(ruck([(0, 0, r), (1.00, 0.13, duck), (1.38, 0.17, hoch), (2.20, 0.13, tief), (2.60, 0.17, hoch), (3.05, 0.13, tief), (3.45, 0.20, r)], t), t, dauer, HARPIE)
    p.ort = V((k['x'], k['y'], k['z']))
    vogelbein(p, k)
    # Kopf und Hals fuer sich: springt von Blick zu Blick, wirft sich zum Ruf zurueck
    ko = spur(ruck([(0, 0, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-6, hals_nick=0, hals_dreh=0)),
                    (0.25, 0.12, dict(kopf_dreh=8, kopf_seit=17, kopf_nick=-4, hals_dreh=4)), (0.62, 0.12, dict(kopf_dreh=-10, kopf_seit=-15, kopf_nick=-2, hals_dreh=-5)),
                    (1.00, 0.12, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-14, hals_nick=12, hals_dreh=0)),
                    (1.38, 0.15, dict(kopf_nick=-15, hals_nick=-10)), (1.58, 0.08, dict(kopf_nick=-8, hals_nick=2)), (1.80, 0.08, dict(kopf_nick=-15, hals_nick=-8)),
                    (1.94, 0.08, dict(kopf_nick=-8, hals_nick=2)), (2.20, 0.12, dict(kopf_nick=-12, hals_nick=8)), (2.60, 0.15, dict(kopf_nick=-15, hals_nick=-10)),
                    (2.78, 0.08, dict(kopf_nick=-8, hals_nick=2)), (3.05, 0.12, dict(kopf_nick=-12, hals_nick=8)), (3.45, 0.10, dict(kopf_dreh=14, kopf_nick=-4, hals_nick=0)),
                    (3.60, 0.10, dict(kopf_dreh=-14)), (3.72, 0.10, dict(kopf_dreh=14)), (3.84, 0.10, dict(kopf_dreh=-14)), (3.98, 0.12, dict(kopf_dreh=0, kopf_nick=-6)),
                    (4.30, 0.12, dict(kopf_dreh=-16, kopf_seit=9, hals_dreh=-5)), (4.70, 0.14, dict(kopf_dreh=0, kopf_seit=0, hals_dreh=0))], t), t, dauer,
              {n: HARPIE[n] for n in ('kopf_dreh', 'kopf_seit', 'kopf_nick', 'hals_nick', 'hals_dreh')})
    p.L['head'] = B.q(rumpf(kopf_dreh=ko['kopf_dreh'], kopf_seit=ko['kopf_seit'], kopf_nick=ko['kopf_nick'])['head'])
    p.L['neck'] = B.q(H.hals(nick=ko['hals_nick'], dreh=ko['hals_dreh'])['neck'])
    blinzeln(p, t, (0.31, 1.05, 3.50, 4.36), dauer=0.16)
    p.L['jaw'] = B.q([(X, 23.0 * max(huelle(t, a, a + 0.07, b, b + 0.09) for a, b in ((1.54, 1.70), (1.90, 2.10), (2.74, 2.95))))])   # drei Rufe
    return p


def _harpie_haltung(p, k, offen=0.0):
    """Rumpf, Hals, Kopf und Beine nach den Stellgroessen k auf eine Fluegelhaltung p setzen."""
    import harpie_clips as H
    d = pose(rumpf(**{n: k[n] for n in ('vor', 'dreh', 'seit', 'becken_dreh', 'becken_vor', 'becken_seit', 'kopf_dreh', 'kopf_nick', 'kopf_seit')}),
             H.hals(nick=k['hals_nick'], dreh=k['hals_dreh']))
    for n, w in d.items():
        p.L[n] = B.q(w)
    p.ort = V((k['x'], k['y'], k['z']))
    vogelbein(p, k)
    p.L['jaw'] = B.q([(X, 23.0 * offen)])
    return p


def harpie_scratch(fig, t, dauer):
    """Scharrt wie ein Huhn (Nutzervorgabe 2026-12-23): entdeckt etwas am Boden, kratzt dreimal schnell mit dem rechten Fuss nach hinten,
    beugt sich vor und sieht nach, kratzt zweimal mit dem linken und mustert die Stelle noch einmal."""
    links = dict(x=0.122, seit=-3.0, becken_seit=3.0, becken_dreh=0.0, dreh=0.0)             # Gewicht auf dem linken Ballen
    rechts = dict(x=-0.134, seit=3.0, becken_seit=-3.0, becken_dreh=0.0, dreh=0.0)
    tief = dict(vor=17.0, becken_vor=9.0, z=-0.062, luft=0.05)

    def kratzen(a, t0, bleibt=False):
        """Ein Zug mit dem Fuss a: vorn aufsetzen, mit eingeschlagenen Krallen nach hinten reissen, hinten hochschnellen."""
        n = lambda **w: {a + m: x for m, x in w.items()}
        w = 1 if a == 'l_' else -1                          # der Koerper dreht gegen das Bein
        return [(t0, n(vor=0.050, hoch=0.140, neig=-4, kipp=-12, krall=10, aus=4)), (t0 + 0.11, n(vor=0.165, hoch=0.012, neig=6, kipp=0, krall=6)),
                (t0 + 0.16, n(vor=0.165, hoch=0.050, neig=6, kipp=0, krall=16)), (t0 + 0.32, n(vor=-0.285, hoch=0.068, neig=-26, kipp=0, krall=22)),
                (t0 + 0.42, n(vor=-0.265, hoch=0.150, neig=-20, kipp=-38, krall=36, aus=4)),
                (t0 + 0.02, dict(z=-0.050, dreh=6 * w, vor=15)), (t0 + 0.16, dict(z=-0.072, dreh=6 * w, vor=15)), (t0 + 0.32, dict(z=-0.056, dreh=-7 * w, vor=20))]
    auf = lambda a, t0, vor, seit, aus: [(t0 - 0.09, {a + 'hoch': 0.075, a + 'kipp': -6.0, a + 'krall': 5.0}), (t0, {a + 'vor': vor, a + 'seit': seit, a + 'hoch': 0.0, a + 'neig': -3.0, a + 'kipp': 0.0, a + 'krall': 0.0, a + 'aus': aus})]
    boden = lambda t0, t1, dreh, seit=0.0, nick=8.0, hals=16.0: [(z, dict(kopf_dreh=dreh, kopf_seit=seit, kopf_nick=nick, hals_nick=hals, hals_dreh=0.35 * dreh)) for z in (t0, t1)]
    keys = [
        # entdeckt etwas
        (0.25, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-6, hals_nick=0, hals_dreh=0)), *boden(0.38, 0.80, -14, 14, 6, 8), *boden(0.93, 1.45, 6, -10, 8, 14),
        (0.80, dict(vor=5, becken_vor=3, z=-0.022, y=-0.027, luft=0)), (1.00, dict(tief, x=0.0, y=-0.004)),
        # rechts
        (1.15, dict(x=0.0, seit=0, becken_seit=0, becken_dreh=-5, dreh=3, luft=0.05)), (1.50, dict(links, y=0.000, luft=0.11)),
        (1.42, dict(r_vor=-0.105, r_seit=0.010, r_hoch=0, r_neig=-2, r_kipp=0, r_krall=0, r_aus=14)),
        *kratzen('r_', 1.62), *kratzen('r_', 2.16), *kratzen('r_', 2.70),
        *boden(1.58, 2.55, -4, 0, 4, 16), *boden(2.66, 3.20, 6, 0, 4, 16),
        (3.32, dict(links, y=0.000, luft=0.11)), *auf('r_', 3.32, -0.035, 0.012, 12), (3.48, dict(x=0.0, seit=0, becken_seit=0, y=0.004, luft=0.0)),
        # sieht nach
        (3.42, dict(tief, luft=0.0)), (3.58, dict(vor=27, becken_vor=15, z=-0.110, y=0.040)), *boden(3.58, 4.00, -10, 18, 2, 20), *boden(4.12, 4.60, 12, -16, 2, 20),
        (4.60, dict(vor=27, becken_vor=15, z=-0.110, y=0.040)), (4.78, dict(tief, y=0.004)),
        # links
        (4.62, dict(x=0.0, seit=0, becken_seit=0, becken_dreh=0, dreh=0, luft=0.0)), (4.98, dict(rechts, y=0.006, luft=0.11)),
        (4.90, dict(l_vor=-0.030, l_seit=0.002, l_hoch=0, l_neig=-4, l_kipp=0, l_krall=0, l_aus=7)),
        *kratzen('l_', 5.08), *kratzen('l_', 5.62), *boden(5.02, 6.10, 4, 0, 4, 16),
        (6.24, dict(rechts, y=0.006, luft=0.11)), *auf('l_', 6.24, -0.030, 0.002, 7),
        # richtet sich auf, setzt den rechten Fuss zurueck
        (6.40, dict(x=0.03, seit=0, becken_seit=0, y=-0.004, luft=0.0, **{n: tief[n] for n in ('vor', 'becken_vor', 'z')})),
        *boden(6.36, 6.85, -12, 16, 6, 14), *boden(6.97, 7.35, 10, -8, 8, 12),
        (7.30, dict(vor=17, becken_vor=9, z=-0.062, y=-0.004, x=0.03)), (7.48, dict(vor=4, becken_vor=3, z=-0.018, y=-0.030, x=0.118, dreh=0, becken_dreh=0)),
        (7.50, dict(r_vor=-0.035, r_seit=0.012, r_hoch=0, r_neig=-3, r_kipp=0, r_krall=0, r_aus=12)), *auf('r_', 7.72, -0.105, 0.010, 14),
        (7.50, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-9, hals_nick=0, hals_dreh=0)), (7.70, dict(x=0.118)), (7.98, dict(x=0.0, y=-0.027, vor=5, z=-0.022, dreh=3, becken_dreh=-5)),
    ]
    k = spur(keys, t, dauer, HARPIE)
    p = harpie_pose(k)
    blinzeln(p, t, (0.31, 1.50, 3.50, 4.06, 6.90, 7.42), dauer=0.16)
    return p


FLATTERN = dict(ab=1.30, takt=0.40, schlaege=6)            # Sprung bei `ab`, ein Schlag alle `takt` Sekunden


def harpie_flutter(fig, t, dauer):
    """Springt hoch und fliegt sechs Fluegelschlaege lang auf der Stelle, die Beine angezogen, die Krallen eingerollt (Nutzervorgabe 2026-12-23).
    Dann streckt sie die Beine, faengt sich in der Hocke, schuettelt die Fluegel und legt sie an."""
    import harpie_clips as H
    f = lambda **a: P(pose(H.fl(1, **a), H.fl(-1, **a)))
    ruhe = f(zu=1.0, ab=13, beuge=24)
    oben = f(zu=0.30, rund=0.3, ab=128, dreh=-90, beuge=16, udreh=0, hand_kipp=-55)
    mitte = f(zu=0.0, rund=0.0, ab=86, dreh=-90, beuge=8, udreh=0, hand_kipp=-25)
    unten = f(zu=0.05, rund=0.0, ab=46, dreh=-62, vor=24, beuge=20, udreh=0, hand_kipp=-45)
    zieht = f(zu=0.75, rund=0.4, ab=62, dreh=-90, beuge=88, udreh=0, hand_kipp=-110)
    halb = f(zu=0.75, ab=15, beuge=30)
    links, rechts = (P(pose(H.fl(1, zu=0.25 if w > 0 else 0.45, ab=16, udreh=32 + 5 * w), H.fl(-1, zu=0.45 if w > 0 else 0.25, ab=16, udreh=32 - 5 * w))) for w in (1, -1))
    t0, T, n = FLATTERN['ab'], FLATTERN['takt'], FLATTERN['schlaege']
    ende = t0 + n * T                                      # letzter Schlag vorbei, die Fuesse kommen auf
    keys = [(0.0, ruhe), (0.92, ruhe), (1.08, oben, 'aus'), (t0 - 0.04, oben)]
    for i in range(n):
        a = t0 - 0.04 + i * T
        keys += [(a + 0.26 * T, mitte, 'an'), (a + 0.44 * T, unten, 'aus'), (a + 0.72 * T, zieht), (a + T, oben, 'aus')]
    keys += [(ende + 0.10, mitte, 'an'), (ende + 0.34, mitte), (ende + 0.48, halb, 'aus'), (ende + 0.72, halb), (ende + 0.84, links), (ende + 0.95, rechts), (ende + 1.06, links),
             (ende + 1.17, rechts), (ende + 1.30, halb), (ende + 1.42, halb), (ende + 1.58, ruhe, 'aus')]
    p = fig.folge(keys, t)

    # Hoehe: Hocke, Absprung, Schweben (jeder Abschlag hebt sie ein Stueck), Landung in der Hocke
    flug = huelle(t, t0 + 0.06, t0 + 0.42, ende - 0.34, ende + 0.02)
    schwebt = 0.255 + 0.032 * math.sin(2 * math.pi * ((t - t0) / T - 0.38))
    z = B_kurve([(0.0, HARPIE['z']), (0.92, HARPIE['z']), (1.08, -0.135), (t0 - 0.06, -0.140), (t0 + 0.08, 0.012), (ende - 0.02, 0.012), (ende + 0.12, -0.125),
                 (ende + 0.34, -0.120), (ende + 0.50, -0.040), (ende + 1.30, -0.040), (ende + 1.50, HARPIE['z'])], t)
    z = z * (1 - flug) + schwebt * flug
    an = huelle(t, t0 + 0.10, t0 + 0.44, ende - 0.42, ende - 0.08)        # Beine angezogen
    k = spur(ruck([(0, 0, {m: HARPIE[m] for m in ('vor', 'becken_vor', 'y', 'dreh', 'becken_dreh', 'l_neig', 'r_neig', 'kopf_dreh', 'kopf_seit', 'kopf_nick', 'hals_nick', 'hals_dreh')}),
                   (0.25, 0.12, dict(kopf_nick=-24, kopf_seit=12, kopf_dreh=8, hals_nick=-6)), (0.60, 0.12, dict(kopf_seit=-10, kopf_dreh=-8)),
                   (0.92, 0.14, dict(vor=18, becken_vor=8, y=0.004, dreh=0, becken_dreh=0, l_neig=8, r_neig=10, kopf_seit=0, kopf_dreh=0, kopf_nick=-22, hals_nick=6)),
                   (t0 - 0.06, 0.14, dict(vor=2, becken_vor=2, y=-0.035, l_neig=-17, r_neig=-15, kopf_nick=-12, hals_nick=-6)),
                   (t0 + 0.20, 0.20, dict(vor=12, becken_vor=12, l_neig=14, r_neig=12, kopf_nick=-24, hals_nick=0)),
                   (t0 + 1.00, 0.10, dict(kopf_dreh=22, hals_dreh=7)), (t0 + 1.50, 0.10, dict(kopf_dreh=-20, hals_dreh=-7)), (t0 + 1.95, 0.10, dict(kopf_dreh=0, hals_dreh=0, kopf_nick=-4)),
                   (ende - 0.30, 0.22, dict(vor=6, becken_vor=2, y=-0.027, l_neig=-8, r_neig=-6)),
                   (ende, 0.12, dict(vor=17, becken_vor=8, y=0.002, l_neig=6, r_neig=8, kopf_nick=-20, hals_nick=6)),
                   (ende + 0.34, 0.14, dict(vor=7, becken_vor=3, y=-0.024, l_neig=-4, r_neig=-2, kopf_nick=-6, hals_nick=0)),
                   (ende + 0.74, 0.10, dict(kopf_dreh=14)), (ende + 0.85, 0.10, dict(kopf_dreh=-14)), (ende + 0.96, 0.10, dict(kopf_dreh=14)), (ende + 1.07, 0.10, dict(kopf_dreh=-14)),
                   (ende + 1.20, 0.12, dict(kopf_dreh=0)), (ende + 1.36, 0.16, dict(vor=5, y=-0.027, dreh=3, becken_dreh=-5)),
                   (ende + 1.75, 0.12, dict(kopf_dreh=16, kopf_seit=9, hals_dreh=5)), (ende + 2.20, 0.14, dict(kopf_dreh=0, kopf_seit=0, hals_dreh=0))], t), t, dauer, HARPIE)
    k['z'] = z
    for a, vor in (('l_', 0.020), ('r_', -0.030)):
        k[a + 'hoch'] = max(0.0, z - 0.012) + 0.60 * an + 0.045 * huelle(t, t0 + 0.05, t0 + 0.13, t0 + 0.20, t0 + 0.40)
        # Fersen im Flug zurueckziehen, damit die Knie den Schurz nicht bis zur Brust heben.
        k[a + 'vor'] += (vor - 0.148 - k[a + 'vor']) * an
        k[a + 'seit'] *= 1 - an
        k[a + 'kipp'] = -44.0 * an - 16.0 * huelle(t, t0 + 0.04, t0 + 0.14, t0 + 0.16, t0 + 0.34) * (1 - an)
        k[a + 'krall'] = 38.0 * an - 8.0 * huelle(t, ende - 0.30, ende - 0.14, ende - 0.02, ende + 0.06) * (1 - an)
    _harpie_haltung(p, k, 0.8 * huelle(t, t0 + 0.02, t0 + 0.09, t0 + 0.26, t0 + 0.36))
    blinzeln(p, t, (0.31, 0.98, ende + 0.06, ende + 0.80, ende + 1.80), dauer=0.16)
    return p


def _huelle2d(pk):
    """Konvexe Huelle (gegen den Uhrzeigersinn) von Punkten in der Ebene."""
    pk = sorted(set(pk))
    def halb(folge):
        h = []
        for q in folge:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(q)
        return h[:-1]
    return halb(pk) + halb(pk[::-1])


def stand_messen(fig, clips, log, fps=24, schritt=6):
    """Harpie: Liegt der Schwerpunkt des Koerpers (Volumen, ohne Schwingen) ueber den stehenden Ballen und Zehen?
    Schreibt je Clip den kleinsten Abstand zum Rand der Standflaeche (+ = innen) und zum Ballen nach vorn."""
    import numpy as np
    me = fig.koerper.data
    me.calc_loop_triangles()
    d = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get('vertices', d)
    d = d.reshape(-1, 3)
    for name, fn, dauer in clips:
        rand, ballen, unten = (9.0, 0.0, 0.0), [], (9.0, 0.0)
        for i in range(0, int(round(dauer * fps)) + 1, schritt):
            p = fn(fig, i / fps, dauer)
            fig.setzen(p)
            pk = fig._netz(fig.koerper).astype(np.float64)
            tz = float(pk[:, 2].min())
            unten = min(unten, (tz, i / fps))
            m = pk.mean(axis=0)
            a, b, c = (pk[d[:, j]] - m for j in range(3))
            vol = np.einsum('ij,ij->i', a, np.cross(b, c)) / 6
            s = m + (vol[:, None] * (a + b + c) / 4).sum(axis=0) / vol.sum()
            flaeche, by = [], []
            for e in ('.L', '.R'):
                b0 = fig.lage('toe' + e).translation
                if b0.z > 0.075:
                    continue
                by.append(b0.y)
                flaeche += [(b0.x + x, b0.y + 0.030) for x in (-0.03, 0.03)]
                for z in range(3):
                    q = fig.lage('zeh%db%s' % (z + 1, e))
                    q = q @ V((0, (fig.sk.data.bones['zeh%db%s' % (z + 1, e)].length), 0))
                    flaeche.append((q.x, q.y))
            if not by:
                continue
            h = _huelle2d(flaeche)
            w = min(((q[0] - o[0]) * (s[1] - o[1]) - (q[1] - o[1]) * (s[0] - o[0])) / math.hypot(q[0] - o[0], q[1] - o[1]) for o, q in zip(h, h[1:] + h[:1]))
            mx = min((fig.lage('toe' + e).translation.x - s[0] for e in ('.L', '.R') if fig.lage('toe' + e).translation.z <= 0.075), key=abs)
            rand = min(rand, (w, i / fps, mx))
            ballen.append(sum(by) / len(by) - s[1])
        log('  Stand in %s: Schwerpunkt mindestens %.0f mm innerhalb der Standflaeche (bei %.2f s, seitlich %.0f mm neben dem naechsten Ballen), %.0f bis %.0f mm vor den Ballen; tiefster Punkt %.1f mm bei %.2f s' % (
            name, rand[0] * 1000, rand[1], rand[2] * 1000, min(ballen) * 1000, max(ballen) * 1000, unten[0] * 1000, unten[1]))


# =============================================================================
# Drachenmaid
# =============================================================================

def drache_idle(fig, t, dauer):
    """Verlagert das Gewicht, legt den Kopf neugierig schief, der lange Schwanz schwingt mit."""
    import echse_clips as D
    atem = 0.5 + 0.5 * welle(t, dauer / 3, -0.25)
    w = welle(t, dauer)
    blick = B_kurve([(0, 0), (0.16, 16), (0.40, 16), (0.58, -18), (0.82, -18), (1, 0)], t / dauer)
    return P(pose(fuesse(l_vor=0.10, r_vor=-0.08, l_seit=0.02, r_seit=0.03),
                  rumpf(vor=2 - 2.2 * atem, dreh=4 * w, seit=2.6 * w, becken_seit=-2.6 * w, kopf_dreh=blick, kopf_seit=0.55 * blick, kopf_nick=2 * atem),
                  D.hals(nick=2 * w, dreh=0.6 * blick), D.maul(2 + 3 * atem),
                  B.arm(1, ab=16 + 2 * atem, vor=5 + 3 * w, beuge=32 + 3 * atem), B.arm(-1, ab=16 + 2 * atem, vor=1 - 3 * w, beuge=36 + 3 * atem),
                  D.schwanz(hoch=4 + 2 * atem, seit=-34, wedel=13 * welle(t, dauer / 2, 0.1), bogen=-14), ort=(0.026 * w, 0.0, -0.022)))


def drache_gesture(fig, t, dauer):
    """Holt mit zurueckgelegtem Kopf tief Luft und bruellt mit weit offenem Maul nach vorn."""
    import echse_clips as D
    ruhe = drache_idle(fig, 0.0, 12.0)
    beine = fuesse(l_vor=0.10, r_vor=-0.08, l_seit=0.02, r_seit=0.03)
    hol = P(pose(beine, rumpf(vor=-12, kopf_nick=-20), D.hals(-14), D.arme(ab=26, vor=-8, beuge=44), D.maul(4), D.schwanz(hoch=10, seit=-44, bogen=-14),
                 ort=(0.0, 0.03, -0.02)))
    ruf = P(pose(beine, rumpf(vor=5, kopf_nick=-8), D.hals(18), D.arme(ab=26, vor=-20, beuge=40, hand_knick=-18), D.maul(34),
                 D.schwanz(hoch=16, seit=-50, wedel=-8, bogen=-14), ort=(0.0, -0.03, -0.05)))
    halt = P(pose(beine, rumpf(vor=6, kopf_nick=-6, dreh=5, kopf_dreh=8), D.hals(20), D.arme(ab=28, vor=-22, beuge=42, hand_knick=-18), D.maul(32),
                  D.schwanz(hoch=16, seit=-50, wedel=10, bogen=-14), ort=(0.0, -0.03, -0.055)))
    return fig.folge([(0.0, ruhe), (0.30, hol), (0.42, ruf, 'an'), (0.68, halt), (1.0, ruhe)], t / dauer)


def _kragen(p, grad):
    from echse_natur_clips import kragen
    for n, d in kragen(grad).items():
        p.L[n] = B.q(d)
    return p


def _mitte(a, b, u):
    return {k: a.get(k, 0.0) * (1 - u) + b.get(k, 0.0) * u for k in set(a) | set(b)}


def _bogen(a, b, u, weit):
    """Wie _mitte, der Arm weicht unterwegs um `weit` Grad nach aussen aus (sonst streift die Hand den Schenkel)."""
    m = _mitte(a, b, u)
    m['ab'] += weit * 4 * u * (1 - u)
    return m


def drache_natur_idle(fig, t, dauer, C=None):
    """Natuerliche Drachenmaid: steht wie auf den Vorlagenbildern im Hohlkreuz, das Gewicht auf dem rechten Bein, ein Arm
    angewinkelt, einer lang. In der Mitte wechselt sie wie ein Model Standbein und Arme (die Fuesse bleiben stehen) und
    spaeter zurueck. Beim Umsehen stellt sie den Kragen kurz auf."""
    if C is None:
        import echse_natur_clips as C
    u = t / dauer
    a = 0.5 + 0.5 * welle(t, dauer / 4, -0.25)
    k = B_kurve([(0, 0), (0.40, 0), (0.53, 1), (0.84, 1), (0.97, 0), (1, 0)], u)           # 1 = Gewicht links
    kl = B_kurve([(0, 0), (0.38, 0), (0.50, 1), (0.87, 1), (0.99, 0), (1, 0)], u)          # der sinkende Arm geht voraus
    kr = B_kurve([(0, 0), (0.43, 0), (0.56, 1), (0.82, 1), (0.94, 0), (1, 0)], u)
    w = 1 - 2 * k
    blick = B_kurve([(0, 0), (0.10, 0), (0.20, 20), (0.36, 20), (0.54, -20), (0.76, -16), (0.92, 0), (1, 0)], u)
    auf = B_kurve([(0, 0), (0.12, 0), (0.18, 1), (0.36, 0.8), (0.48, 0), (0.62, 0), (0.68, 0.6), (0.80, 0.5), (0.92, 0), (1, 0)], u)
    lang, winkel = dict(C.ARM_R), dict(C.ARM_L)
    weit = getattr(C, 'AUSWEICHEN', 0.0)
    winkel['hand_knick'] += 7 * welle(t, dauer / 4, -0.05)
    winkel['beuge'] += 5 * a
    lang['ab'] += 1.5 * a
    p = P(pose(C.tatze(1, vor=0.13, seit=0.015), C.tatze(-1, vor=-0.035, seit=-0.012, roll=20 * k),
               C.leib(1.0 + 0.10 * a, vor=-1.8 * a, dreh=-3 + 5 * k + 0.12 * blick, seit=-1.5 * w, b_dreh=-7 + 9 * k, b_seit=6.5 * w,
                      k_dreh=blick, k_seit=0.30 * blick, kopf=-2 * a, hals=1.5 * welle(t, dauer / 2)),
               C.arm(1, **_bogen(winkel, lang, kl, weit)), C.arm(-1, **_bogen(lang, winkel, kr, weit)),
               C.maul(1.5 + 2.5 * a), C.rute(hoch=5 + 2 * a, seit=-26 + 10 * k, amp=12, ph=3 * u, bogen=-14),
               ort=(-0.034 * w, 0.0, -0.030 + getattr(C, 'HOCH', 0.0) - 0.022 * math.sin(math.pi * k))))
    return _kragen(p, 24 - 26 * auf + 2.0 * welle(t, dauer / 4, -0.25) + 1.2 * auf * welle(t, dauer / 28))


def drache_natur_gesture(fig, t, dauer, C=None):
    """Zieht sich wie eine Katze zurueck, hebt die Brust und oeffnet die Arme wie Schwingen; dann gleitet sie tief nach vorn
    und bruellt, der Kopf zieht einen Bogen. Der Kragen liegt beim Luftholen an und reisst beim Bruellen auf."""
    if C is None:
        import echse_natur_clips as C
    ruhe = drache_natur_idle(fig, 0.0, 14.0, C)
    links = C.tatze(1, vor=0.13, seit=0.015)
    hol = P(pose(C.tatze(1, vor=0.13, seit=0.015, roll=16), C.tatze(-1, vor=-0.035, seit=-0.012),
                 C.leib(1.5, vor=-12, dreh=-8, b_dreh=-10, b_seit=7, hals=-20, kopf=-14, k_dreh=-6),
                 C.arm(1, ab=40, vor=-14, beuge=40, hand_knick=-26), C.arm(-1, ab=42, vor=-20, beuge=26, hand_knick=-28), C.maul(5),
                 C.rute(hoch=10, seit=-34, bogen=-18), ort=(-0.03, 0.05, -0.060)))
    ruf = P(pose(links, C.tatze(-1, vor=-0.035, seit=-0.012, roll=30),
                 C.leib(1.1, vor=17, dreh=-10, b_dreh=2, b_seit=1, hals=16, kopf=4, k_dreh=-14),
                 C.arm(1, ab=34, vor=-34, beuge=24, hand_knick=-30), C.arm(-1, ab=32, vor=22, dreh=6, beuge=48, hand_knick=-34), C.maul(34),
                 C.rute(hoch=16, seit=-40, bogen=-12), ort=(0.0, -0.055, -0.105)))
    zug = P(pose(links, C.tatze(-1, vor=-0.035, seit=-0.012, roll=30),
                 C.leib(1.1, vor=17, dreh=12, b_dreh=6, b_seit=-2, hals=17, kopf=5, k_dreh=16),
                 C.arm(1, ab=38, vor=-40, beuge=18, hand_knick=-34), C.arm(-1, ab=30, vor=30, dreh=8, beuge=44, hand_knick=-38), C.maul(32),
                 C.rute(hoch=16, seit=-50, bogen=-18), ort=(0.012, -0.060, -0.110)))
    p = fig.folge([(0.0, ruhe), (0.30, hol), (0.42, ruf, 'an'), (0.68, zug), (1.0, ruhe)], t / dauer)
    u = t / dauer
    still = 24 + 2.0 * welle(0.0, 1.0, -0.25)
    k = B_kurve([(0, still), (0.28, 40), (0.41, -14), (0.68, -12), (1, still)], u)
    return _kragen(p, k + 1.6 * huelle(u, 0.38, 0.44, 0.66, 0.74) * welle(t, dauer / 45))




# =============================================================================
# Feenkoenigin
# =============================================================================

def _fee_ruhe(fig, t, dauer, blick, neig, nick, links=0.0):
    """Schwebt, die Fluegel schlagen und heben sie dabei ein wenig, Arme und Beine pendeln einmal je Teil. Anfang und Ende
    haben dieselbe Haltung und dasselbe Tempo, die Teile gehen in jeder Reihenfolge nahtlos ineinander ueber. links: diese
    Hand oeffnet sich in der Mitte des Teils (0 .. 1)."""
    import fee_clips as F
    import fee_menue as FM
    u = t / dauer
    schlaege = round(FM.SCHLAG * dauer)
    dreh = B_kurve(blick, u)
    p = F.schwebe(u % 1.0)
    p.update(F.schlag(schlaege * u + F.RUHE_PH))
    p['hoch'] += 0.005 * welle(u, 1.0 / schlaege)
    p.update(rumpf(vor=-2 + 1.5 * welle(u, 1.0), dreh=0.3 * dreh, kopf_dreh=dreh, kopf_seit=-neig * dreh, kopf_nick=-2 + 2 * welle(u, 1.0) + nick * huelle(u, 0.1, 0.4, 0.6, 0.9)))
    p = FM.ruhehand(fig, P(p), u, links * huelle(u, 0.22, 0.46, 0.56, 0.86))
    return FM.fuesse_woelben(fig, p, u)


def fee_idle(fig, t, dauer):
    """Teil 1 der Ruhe: sieht im Schweben langsam nach links."""
    return _fee_ruhe(fig, t, dauer, [(0, 0), (0.38, 14), (0.66, 14), (1, 0)], 0.3, 0.0, links=1.0)


def fee_gesture(fig, t, dauer):
    """Port de bras; die Haende folgen den Armen."""
    import fee_menue as FM
    return FM.mit_haenden(_fee_port_de_bras)(fig, t, dauer)


# Haende im Port de bras: (Anteil der Dauer, Handgelenk, Schuh) in Grad zur Sohle hin; links, rechts etwas spaeter
FEE_HAENDE = ([(0.16, 5, 12), (0.27, 14, 32), (0.37, 5, 14), (0.47, 9, 26), (0.54, 4, 12), (0.64, 3, 8), (0.75, 0, -6), (0.88, 14, 32)],
              [(0.18, 4, 14), (0.285, 13, 36), (0.39, 4, 12), (0.49, 8, 22), (0.565, 5, 14), (0.665, 2, 4), (0.77, 1, -8), (0.90, 12, 36)])


def _fee_port_de_bras(fig, t, dauer):
    """Port de bras (Haltungen aus c_cast), dabei schlagen die Fluegel weiter."""
    import fee_clips as F
    import fee_menue as FM
    u = t / dauer
    ruhe = P(F.schwebe(0.0))
    avant, haut, frei = (F.c_cast(fig, None, i, 8) for i in (2, 4, 5.5))
    p = fig.folge([(0.0, ruhe), (0.22, avant), (0.44, haut), (0.56, haut), (0.74, frei), (1.0, ruhe)], u)
    for n, d in F.schlag(round(dauer * FM.SCHLAG) * u + F.RUHE_PH).items():
        p.L[n] = B.q(d)
    weiter = 31.0 * huelle(u, 0.12, 0.30, 0.56, 0.72)        # sonst beruehren sich die Haende (im Sprite faellt es nicht auf)
    for s, e in ((1, '.L'), (-1, '.R')):
        p.W['forearm' + e] = B.q([(B.Y, s * weiter)]) @ fig.G(p, 'forearm' + e)
        beugt, woelbt = (FM.RUHE['a' + 'lr'[s < 0] + n] for n in ('_hand_beugt', '_hand_woelbt'))
        keys = [(0.0, beugt, woelbt)] + FEE_HAENDE[s < 0] + [(1.0, beugt, woelbt)]
        beugt, woelbt = (FM.fluss([(k[0], k[i]) for k in keys], u) for i in (1, 2))
        FM.hand_stellen(p, s, beugt, 0.5 * woelbt, 0.5 * woelbt)
    return FM.fuesse_woelben(fig, p)
