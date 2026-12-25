# -*- coding: utf-8 -*-
"""Werwoelfin: weitere Einlagen im Kampagnenmenue (seit 2026-12-24). Bausteine kommen aus menue_clips.py.
Jeder Clip beginnt und endet in Bild 1 des Idle. menue.py haengt CLIPS an die Liste der Figur an.

itch    kratzt sich hinter dem rechten Ohr, immer schneller, der rechte Hinterlauf klopft mit; ertappt, Haltung bewahrt
swipe   wittert, federt im geduckten Stand, zwei Prankenhiebe ueber Kreuz mit je einem Schritt, haelt inne, entspannt sich
idle_c  dritter, ruhiger Teil der Ruhe: nimmt Witterung auf, ein tiefer Atemzug, der Blick sinkt zur Seite

Haende: Punkte und Richtungen stehen in der Ruhehaltung (Z oben, sie schaut nach -Y, ihre Linke ist +X) und haengen
an einem Knochen (Kopf oder Brust), Dreh und Neigung des Rumpfs nehmen sie also mit."""
import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bewegung as B
import menue_clips as M
import rute_menue as R
from menue_clips import WOLF, atmen, greifen, huelle, schritt, spur, stufe, wolf_pose

V = Vector
VORN, HINTEN = (WOLF['l_vor'], WOLF['l_seit']), (WOLF['r_vor'], WOLF['r_seit'])


def _maul(auf, lefze):
    """Maul ohne Zwang zum Zaehnefletschen: wolf_pose zieht sonst die Lefzen mit jedem Oeffnen hoch."""
    from wolf_wild_clips import maul
    return maul(auf, lefze)


def bahn(keys, t):
    """keys: [(Zeit, Zahlen)]. Laeuft ohne Halt durch die Schluessel (Hermite) und steht nur zwischen zwei gleichen."""
    if t <= keys[0][0]:
        return np.array(keys[0][1], float)
    if t >= keys[-1][0]:
        return np.array(keys[-1][1], float)
    z = [k[0] for k in keys]
    w = [np.array(k[1], float) for k in keys]
    i = max(j for j in range(len(z) - 1) if z[j] <= t)

    def steigung(j):
        if j in (0, len(z) - 1):
            return np.zeros_like(w[0])
        a, b = (w[j] - w[j - 1]) / (z[j] - z[j - 1]), (w[j + 1] - w[j]) / (z[j + 1] - z[j])
        if not a.any() or not b.any():                                                  # davor oder danach Halt
            return np.zeros_like(a)
        va, vb = z[j] - z[j - 1], z[j + 1] - z[j]
        return (a * vb + b * va) / (va + vb)
    h = z[i + 1] - z[i]
    u = (t - z[i]) / h
    return ((2 * u ** 3 - 3 * u * u + 1) * w[i] + (u ** 3 - 2 * u * u + u) * h * steigung(i)
            + (3 * u * u - 2 * u ** 3) * w[i + 1] + (u ** 3 - u * u) * h * steigung(i + 1))


# =============================================================================
# Kratzen
# =============================================================================

KRATZ = dict(
    ab=1.95, bis=5.75, langsam=1.5, schnell=4.6,        # Beginn und Ende (s), Striche je Sekunde
    ort=(-0.055, 0.035, 1.648),                         # hinter dem rechten Ohr, Ruhehaltung
    finger=(0.90, 0.30, 0.05), flaeche=(0.30, -0.90, -0.30), pol=(-0.80, -0.45, 0.20),
    weg=0.021, luft=0.0015, heben=0.006)                # Strich +/- (m), Abstand der Krallen beim Ziehen und beim Zurueckholen
KRALLE = (0.150, 0.075)                                 # Krallenspitzen vor dem Handgelenk: laengs der Finger, zur Handflaeche
_netz = {}


def _kopf_und_hand(fig):
    """Kopf als Suchbaum und Punkte der rechten Hand samt Krallen, beide in der Ruhehaltung (nur einmal)."""
    if not _netz:
        me = fig.koerper.data
        namen = [g.name for g in fig.koerper.vertex_groups]
        wer = [namen[max(v.groups, key=lambda a: a.weight).group] if v.groups else '' for v in me.vertices]
        _netz['kopf'] = BVHTree.FromPolygons([v.co for v in me.vertices],
                                             [tuple(f.vertices) for f in me.polygons if all(wer[i] in ('head', 'neck') for i in f.vertices)])
        hand = [v.co.copy() for v, w in zip(me.vertices, wer) if w == 'hand.R'][::3]
        _netz['hand'] = hand + [v.co.copy() for v in fig.objekte['Krallen_Hand.R'].data.vertices]
    return _netz['kopf'], _netz['hand']


def _phase(t):
    """Striche seit dem Beginn; wird stetig schneller und bleibt mit `bis` stehen."""
    k = KRATZ
    z, lang = min(max(t, k['ab']), k['bis']) - k['ab'], k['bis'] - k['ab']
    n = (k['langsam'] + k['schnell']) / 2 * lang
    return (k['langsam'] * z + (k['schnell'] - k['langsam']) * z * z / (2 * lang)) * (math.floor(n) + 0.5) / n


def _abstand(fig, kopf, hand):
    """Kleinster Abstand der Hand zum Kopf (m, negativ = steckt darin)."""
    m = fig.starr('head').inverted() @ fig.starr('hand.R')
    nah = 1.0
    for q in hand:
        v = m @ q
        ort, normale, _, weg = kopf.find_nearest(v, 0.06)
        if ort is not None:
            nah = min(nah, weg if (v - ort).dot(normale) >= 0 else -weg)
    return nah


def arm_anlegen(fig, p, s, anteil, ziel, pol, zeigt, flaeche, knick=24):
    """greifen() mit weicher Einblendung Gelenk fuer Gelenk: Ellbogen und Handgelenk bleiben auch auf halbem Weg heil
    (greifen blendet jeden Knochen fuer sich in der Welt ueber, dabei knickt die Hand ab)."""
    if anteil <= 0.0:
        return
    e = '.L' if s > 0 else '.R'
    kette = ['shoulder' + e] + [n + e for n in ('upper_arm', 'forearm', 'hand')]
    vor = [fig.G(p, n) for n in kette]
    greifen(fig, p, s, ziel, 1.0, pol, zeigt, flaeche, knick=knick)
    if anteil >= 1.0:
        return
    nach = [fig.G(p, n) for n in kette]
    g = nach[0]
    for i in range(1, 4):
        g = g @ (vor[i - 1].inverted() @ vor[i]).slerp(nach[i - 1].inverted() @ nach[i], anteil)
        p.W[kette[i]] = g


def _kratzen(fig, p, t):
    """Rechte Hand hinters Ohr: aussen herum hinauf, dort Strich um Strich, am Schluss ein Stueck weg und wieder hinab."""
    k = KRATZ
    hoch = huelle(t, 0.75, 1.55, 7.35, 8.55)
    if hoch <= 0.0:
        return
    kopf, hand = _kopf_und_hand(fig)
    f = V(k['finger']).normalized()
    innen = V(k['flaeche'])
    innen = (innen - f * innen.dot(f)).normalized()
    ph = _phase(t)
    an = stufe(k['ab'] - 0.35, k['ab'], t) * (1.0 - stufe(5.98, 6.30, t))           # 1 = am Fell, 0 = frei daneben
    strich = math.cos(2 * math.pi * ph)                                             # 1 = oben, -1 = unten
    zurueck = max(0.0, -math.sin(2 * math.pi * ph)) if t < k['bis'] else 0.0        # auf dem Rueckweg abgehoben
    fig._legen(p, p.ort)
    m, brust = fig.starr('head'), fig.starr('chest')
    dreh = m.to_quaternion()
    raus = V((-0.45, 0.82, 0.35)).normalized()
    ziel = V(k['ort']) + f * k['weg'] * strich - f * KRALLE[0] - innen * KRALLE[1]
    frei = brust @ V((-0.350, 0.030, 1.570))
    pol = brust.to_quaternion() @ V(k['pol'])
    fern = 0.0

    def stellen(anteil):
        ort = frei.lerp(m @ (ziel + raus * fern), an)
        arm_anlegen(fig, p, -1, anteil, ort, pol, dreh @ (f - innen * 0.10 * strich), dreh @ innen)
    if an > 0.0:                                        # so weit heran, dass die Krallen das Fell gerade beruehren
        sicher = dict(p.W)
        soll = k['luft'] + k['heben'] * zurueck
        ganz, an = an, 1.0
        for _ in range(5):
            stellen(1.0)
            fig._legen(p, p.ort)
            fehlt = soll - _abstand(fig, kopf, hand)
            fern += max(-0.03, min(0.03, fehlt))
            p.W = dict(sicher)
            if abs(fehlt) < 0.0004:
                break
        an = ganz
    stellen(hoch)


def wolf_itch(fig, t, dauer):
    """Es juckt hinter dem rechten Ohr: Gewicht auf den linken Lauf, Kopf der Hand entgegen, immer schneller, der rechte
    Lauf klopft im Takt. Ploetzlich haelt sie inne, die Pfote noch in der Luft, sieht zum Betrachter, stellt sich
    betont aufrecht hin und sieht weg, als waere nichts gewesen."""
    k0 = KRATZ
    neben = (-0.02, 0.055)
    keys = [
        # es juckt: der Kopf zuckt
        (0.25, dict(kopf_seit=0)), (0.42, dict(kopf_seit=-9)), (0.58, dict(kopf_seit=3)), (0.75, dict(kopf_seit=-7)),
        # Gewicht auf links, Rumpf neigt sich zur Hand
        (0.45, dict(x=-0.030, y=0.025)),
        (1.75, dict(x=0.068, y=-0.060, z=-0.055, becken_seit=6.5, becken_dreh=-2, seit=-9, dreh=2, vor=6, kopf_dreh=8, hals_dreh=5, kopf_nick=5, hals_nick=4, kopf_seit=-12,
                    schraeg=-5, al_ab=17, al_beuge=24, al_vor=2)),
        *schritt('r', 1.55, 2.30, HINTEN, neben, 0.06),
        (1.55, dict(r_aus=20, r_neig=0)), (2.30, dict(r_aus=15, r_neig=-14)),
        # geniesst
        (3.4, dict(kopf_seit=-15, schraeg=-6, kopf_nick=0, hals_nick=2, seit=-11, maul=0.2, z=-0.062)),
        (5.0, dict(kopf_seit=-18, schraeg=-7, kopf_nick=-9, hals_nick=-4, seit=-13, maul=0.6, z=-0.078, kopf_dreh=10, hals_dreh=6, vor=10, al_ab=20, al_beuge=34, al_knick=-6)),
        (5.75, dict(kopf_seit=-18, schraeg=-7, kopf_nick=-10, hals_nick=-4, seit=-13, maul=0.65, kopf_dreh=10, hals_dreh=6, dreh=2, vor=10)),
        # ertappt: alles steht, dann nur der Kopf
        (6.08, dict(kopf_seit=-17, schraeg=-7, kopf_nick=-9, hals_nick=-3, kopf_dreh=10, hals_dreh=6, maul=0.65, dreh=2)),
        (6.36, dict(kopf_seit=-6, schraeg=-3, kopf_nick=5, hals_nick=1, kopf_dreh=-19, hals_dreh=-9, maul=0.0, dreh=-1)),
        (7.25, dict(kopf_seit=-6, schraeg=-3, kopf_nick=5, hals_nick=1, kopf_dreh=-19, hals_dreh=-9, dreh=-1, seit=-10, vor=8, z=-0.074, al_ab=20, al_beuge=34, al_knick=-6,
                    x=0.068, y=-0.060, becken_seit=6.5, becken_dreh=-2, r_neig=-14, r_aus=15)),
        # wuerdevoll: Brust heraus, Kinn hoch, Blick zur anderen Seite
        *schritt('r', 7.35, 8.15, neben, HINTEN, 0.06), (7.35, dict(r_aus=15)), (8.15, dict(r_neig=0, r_aus=20)),
        (8.55, dict(x=-0.022, y=0.020, z=-0.012, becken_seit=-2.5, becken_dreh=-8, vor=-6, seit=2, dreh=4, kopf_seit=0, schraeg=0, kopf_nick=-9, hals_nick=-5,
                    kopf_dreh=-12, hals_dreh=-6, al_ab=14, al_beuge=14, al_knick=4)),
        (9.15, dict(kopf_dreh=16, hals_dreh=8, kopf_nick=-11, hals_nick=-6, vor=-7, z=-0.010)),
        (9.65, dict(kopf_dreh=16, hals_dreh=8, kopf_nick=-9, hals_nick=-5, vor=-6, z=-0.012)),
        # Rute: haengt, zuckt beim Kratzen, steht beim Ertapptwerden still
        (1.2, dict(rute_seit=5)), (2.2, dict(rute_seit=-6)), (3.0, dict(rute_seit=2, rute_hoch=0)), (4.9, dict(rute_hoch=14, rute_bogen=16, rute_seit=2)),
        (5.75, dict(rute_hoch=16, rute_bogen=16, rute_seit=2)), (6.4, dict(rute_hoch=16, rute_bogen=12)), (7.2, dict(rute_hoch=8, rute_bogen=10, rute_seit=2)),
        (8.1, dict(rute_seit=11, rute_hoch=0)), (8.9, dict(rute_seit=1)), (9.6, dict(rute_seit=5)),
    ]
    ruhe = dict(WOLF, schraeg=0.0)

    def stell(z):
        k = spur(keys, z, dauer, ruhe)
        k['rute_wedel'] = 7.0 * huelle(z, 3.2, 4.8, 5.7, 5.9) * math.sin(2 * math.pi * _phase(z))
        return k
    k = atmen(stell(t), t, 1.0 - 0.7 * huelle(t, 1.0, 1.8, 5.6, 5.8) - 0.3 * huelle(t, 5.6, 5.8, 6.9, 7.4))
    # der Lauf klopft im Takt der Krallen, erst zaghaft; mit dem Innehalten bleibt die Pfote oben
    takt = huelle(t, 2.6, 4.3, 7.0, 7.35)
    ph = 2 * math.pi * _phase(t)
    hub = 0.5 - 0.5 * math.cos(ph)
    k['r_hoch'] += 0.120 * takt * hub
    k['r_vor'] += 0.060 * takt * hub
    k['r_kipp'] -= 14.0 * takt * hub
    # der ganze Koerper ruckelt mit
    mit = huelle(t, 2.2, 5.0, 5.7, 5.78)
    k['kopf_seit'] += 1.8 * mit * math.cos(ph)
    k['kopf_nick'] += 1.2 * mit * math.sin(ph)
    k['z'] += 0.006 * mit * math.cos(ph)
    k['seit'] += 1.2 * mit * math.cos(ph)
    k['dreh'] += 1.2 * mit * math.cos(ph)
    p = wolf_pose(k, _maul_locker)
    p.L['neck'] = B.q([(B.Y, k['schraeg'])]) @ p.L['neck']
    R.haltung(fig, p, stell, t, dauer)
    p.L['shoulder.R'] = B.q([(B.Y, 6.0 * huelle(t, 0.8, 1.7, 7.3, 8.4))])          # Schulter hebt sich mit
    _kratzen(fig, p, t)
    return p


def _maul_locker(auf, lefze):
    """Offen vor Behagen, aber die Lefzen bleiben unten (wolf_pose reicht sie sonst mit hochgezogen durch)."""
    return _maul(auf, 0.0)


# =============================================================================
# Prankenhiebe
# =============================================================================

# Handgelenk (3), Fingerrichtung (3), Handflaeche (3), Ellbogen weicht aus nach (3): fuer die rechte Hand, an der Brust.
# Die linke Hand nimmt dieselben Werte gespiegelt.
DECKUNG = (-0.310, -0.310, 1.330,  0.12, -0.66, 0.74,  0.55, -0.45, -0.70,  -0.85, 0.10, -0.50)
HOLT_AUS = (-0.450, 0.060, 1.600,  -0.25, 0.10, 0.96,  0.35, -0.93, 0.10,  -0.70, 0.45, -0.30)
TRIFFT = (-0.200, -0.440, 1.450,  0.30, -0.90, 0.30,  0.75, 0.10, -0.65,  -0.80, 0.10, -0.45)
DURCH = (0.080, -0.360, 1.180,  0.62, -0.62, -0.48,  0.50, 0.75, -0.45,  -0.85, -0.10, 0.10)
SEITLICH = (-0.340, -0.260, 1.060,  0.00, -0.45, -0.89,  0.85, -0.45, 0.10,  -0.75, 0.60, -0.10)
HINTEN_AUS = (-0.400, 0.030, 1.130,  -0.45, -0.45, -0.77,  0.70, -0.55, -0.40,  -0.60, 0.75, 0.05)


def _spiegeln(w):
    return tuple(-x if i % 3 == 0 else x for i, x in enumerate(w))


def _pranke(fig, p, s, keys, t, anteil):
    if anteil <= 0.0:
        return
    w = bahn(keys, t)
    if s > 0:
        w = np.array(_spiegeln(w))
    fig._legen(p, p.ort)
    brust = fig.starr('chest')
    d = brust.to_quaternion()
    arm_anlegen(fig, p, s, anteil, brust @ V(w[0:3]), d @ V(w[9:12]), d @ V(w[3:6]), d @ V(w[6:9]))


HIEB1, HIEB2 = 4.05, 4.95                   # Treffer der rechten, dann der linken Pranke (s)


def wolf_swipe(fig, t, dauer):
    """Wittert etwas, duckt sich in den Kampfstand und federt; Hieb mit rechts und Schritt rechts, Hieb mit links und
    Schritt links; steht einen Augenblick knurrend in der Endpose und richtet sich langsam wieder auf."""
    a, b = HIEB1, HIEB2
    l_zurueck, r_breit = (-0.02, 0.085), (-0.14, 0.115)
    r_vorn, l_vorn = (0.10, 0.085), (0.19, 0.065)
    tief = dict(z=-0.190, y=-0.010, vor=22, becken_vor=11, kopf_nick=-14, hals_nick=-8)
    keys = [
        # wittert: Nase hoch, Kopf zum Betrachter
        (0.75, dict(kopf_nick=-15, hals_nick=-7, kopf_dreh=6, hals_dreh=2, vor=-3)),
        (1.55, dict(kopf_nick=-13, hals_nick=-7, kopf_dreh=-12, hals_dreh=-7, vor=-2, lefze=0.0, maul=0.0, z=-0.030)),
        # duckt sich, erst links zurueck, dann rechts breit
        *schritt('l', 1.55, 2.05, VORN, l_zurueck, 0.06), *schritt('r', 2.05, 2.55, HINTEN, r_breit, 0.05),
        (1.55, dict(x=-0.030, seit=3, dreh=5, becken_dreh=-9, becken_seit=-3.5, y=0.025, becken_vor=0)), (2.05, dict(r_aus=20)),
        (2.55, dict(tief, x=0.0, seit=0, dreh=0, becken_dreh=-6, becken_seit=0, r_aus=16, kopf_dreh=0, hals_dreh=-2, lefze=0.9, maul=0.45)),
        (3.40, dict(tief, x=0.0, seit=0, dreh=0, becken_dreh=-6, kopf_dreh=0, hals_dreh=-2, lefze=1.0, maul=0.5)),
        # holt rechts aus: Huefte und Schulter zurueck, Gewicht hinten
        (a - 0.27, dict(x=-0.045, y=0.030, z=-0.215, becken_dreh=-28, dreh=-24, seit=-5, vor=14, becken_vor=6, kopf_dreh=26, hals_dreh=14, maul=0.7, r_neig=0)),
        # Hieb rechts
        *schritt('r', a - 0.24, a + 0.04, r_breit, r_vorn, 0.055), (a - 0.24, dict(r_aus=16)), (a + 0.04, dict(r_aus=6)),
        (a + 0.12, dict(x=0.010, y=-0.105, z=-0.190, becken_dreh=8, dreh=20, seit=5, vor=29, becken_vor=12, kopf_dreh=-20, hals_dreh=-10, maul=1.35, l_neig=-16,
                        kopf_nick=-16, hals_nick=-9)),
        # holt links aus
        (b - 0.29, dict(x=0.025, y=-0.095, z=-0.215, becken_dreh=12, dreh=24, seit=5, vor=23, becken_vor=9, kopf_dreh=-24, hals_dreh=-13, maul=0.8, l_neig=-12)),
        # Hieb links
        *schritt('l', b - 0.25, b + 0.04, l_zurueck, l_vorn, 0.055),
        (b + 0.04, dict(l_neig=0)),
        (b + 0.13, dict(x=0.000, y=-0.140, z=-0.215, becken_dreh=-24, dreh=-28, seit=-5, vor=28, becken_vor=11, kopf_dreh=20, hals_dreh=10, maul=1.45, r_neig=-16,
                        kopf_nick=-17, hals_nick=-10)),
        # Endpose
        (b + 0.42, dict(z=-0.200, y=-0.130, becken_dreh=-19, dreh=-24, vor=26, maul=0.85, x=0.0, seit=-3, kopf_dreh=14, hals_dreh=7)),
        (6.35, dict(z=-0.192, y=-0.125, becken_dreh=-18, dreh=-23, vor=25, becken_vor=11, maul=0.75, lefze=1.0, x=0.0, seit=-3, kopf_dreh=8, hals_dreh=4, r_neig=-16,
                    kopf_nick=-16, hals_nick=-9)),
        # entspannt sich: rechts zurueck, links ein Stueck heran
        (6.75, dict(r_aus=6)), *schritt('r', 6.75, 7.50, r_vorn, HINTEN, 0.06), (6.75, dict(r_neig=-10)), (7.50, dict(r_aus=20, r_neig=0)),
        (7.20, dict(maul=0.0, lefze=0.6)), (7.80, dict(lefze=0.0)),
        *schritt('l', 7.75, 8.35, l_vorn, VORN, 0.065),
        (7.60, dict(z=-0.070, y=-0.020, x=0.010, vor=8, becken_vor=3, becken_dreh=-10, dreh=-4, seit=0, becken_seit=0, kopf_nick=4, hals_nick=2, kopf_dreh=-4, hals_dreh=-3)),
        (8.35, dict(z=-0.032, y=0.020, x=-0.036, vor=0, becken_vor=0, becken_seit=-3.5, kopf_nick=5, hals_nick=1)),
        (7.0, dict(al_ab=12)), (8.1, dict(al_ab=18)), (8.4, dict(al_ab=17)),              # die linke Hand sinkt frei am Schenkel vorbei
        # Rute: hebt sich gestreckt, schlaegt gegen die Huefte aus und haengt am Ende wieder
        (0.9, dict(rute_hoch=0, rute_bogen=10, rute_seit=5)), (2.5, dict(rute_hoch=26, rute_bogen=14, rute_seit=0)), (3.4, dict(rute_hoch=26, rute_bogen=14, rute_seit=0)),
        (a - 0.27, dict(rute_seit=14)), (a + 0.15, dict(rute_seit=-24, rute_hoch=36)), (b - 0.29, dict(rute_seit=-14, rute_hoch=32)),
        (b + 0.18, dict(rute_seit=24, rute_hoch=38)), (b + 0.55, dict(rute_seit=6)), (b + 0.9, dict(rute_seit=10)),
        (6.35, dict(rute_seit=9, rute_hoch=30, rute_bogen=14)), (7.60, dict(rute_seit=-5, rute_hoch=4, rute_bogen=10)), (8.30, dict(rute_seit=7, rute_hoch=0)),
    ]

    def stell(z):
        k = spur(keys, z, dauer, WOLF)
        feder = huelle(z, 2.35, 2.65, 3.35, 3.65)                                   # federt auf den Ballen
        k['z'] += 0.020 * feder * math.cos(2 * math.pi * (z - 2.55) / 0.42)
        k['x'] += 0.022 * feder * math.sin(2 * math.pi * (z - 2.55) / 0.84)
        return k
    k = atmen(stell(t), t, 1.0 - huelle(t, 1.2, 2.2, 6.8, 7.9), dauer / 3)
    schnuppern = huelle(t, 0.45, 0.70, 1.35, 1.60)
    k['kopf_nick'] += 2.6 * schnuppern * M.welle(t, 0.27)
    schnauben = huelle(t, b + 0.35, b + 0.6, 6.3, 6.9)                              # tiefe, schnelle Zuege in der Endpose
    k['vor'] -= 1.8 * schnauben * M.welle(t - b, 0.62)
    k['z'] += 0.004 * schnauben * M.welle(t - b, 0.62)
    k['maul'] += 0.10 * schnauben * M.welle(t - b, 0.62, 0.1)
    p = wolf_pose(k)
    R.haltung(fig, p, stell, t, dauer)
    rechts = [(2.6, DECKUNG), (a - 0.60, DECKUNG), (a - 0.24, HOLT_AUS), (a, TRIFFT), (a + 0.16, DURCH), (a + 0.34, DURCH), (b + 0.10, HINTEN_AUS), (6.4, HINTEN_AUS)]
    links = [(2.6, DECKUNG), (a - 0.10, DECKUNG), (b - 0.27, HOLT_AUS), (b, TRIFFT), (b + 0.17, DURCH), (6.4, DURCH), (7.25, SEITLICH)]
    _pranke(fig, p, -1, rechts, t, huelle(t, 1.65, 2.60, 6.45, 7.95))
    _pranke(fig, p, 1, links, t, huelle(t, 1.65, 2.60, 6.95, 8.30))
    return p


# =============================================================================
# Ruhe, dritter Teil
# =============================================================================


def wolf_idle_c(fig, t, dauer):
    """Teil 3 der Ruhe, laeuft so oft wie Teil 1 und darf nicht auffallen (Nutzerwunsch 2026-12-24): Der Kopf hebt sich mit einem
    tieferen Atemzug in den Wind, sinkt wieder, der Blick geht nach unten zur Seite. Keine Hand, kein Fuss, kein Maul."""
    keys = [
        # Witterung: Kopf und Hals heben sich mit dem Einatmen, das Gewicht geht eine Spur nach vorn
        (0.2, dict(kopf_nick=0, hals_nick=0)), (2.1, dict(kopf_nick=-9, hals_nick=-3)), (2.4, dict(hals_nick=-4)), (2.7, dict(kopf_nick=-9)),
        (1.9, dict(kopf_dreh=1, hals_dreh=-1)), (2.6, dict(kopf_dreh=1, hals_dreh=-1)),
        (2.2, dict(x=-0.026, y=0.010, z=-0.028, vor=0.0)), (2.6, dict(x=-0.026, y=0.010)),
        # ausatmen: der Blick sinkt zur Seite, das Gewicht setzt sich auf den hinteren Lauf
        (4.4, dict(kopf_nick=6, hals_nick=2, kopf_dreh=11, kopf_seit=-2)), (4.6, dict(hals_dreh=5)), (5.1, dict(kopf_nick=6, hals_nick=2, kopf_dreh=11, hals_dreh=5, kopf_seit=-2)),
        (4.7, dict(x=-0.042, y=0.028, z=-0.037, becken_seit=-4.8, seit=3.8, dreh=6.5, vor=2.0)), (5.2, dict(x=-0.042, y=0.028, z=-0.037, becken_seit=-4.8, seit=3.8, dreh=6.5)),
        # die Arme haengen und kommen eine Spur spaeter nach
        (0.6, dict(al_vor=3, ar_vor=-3)), (2.6, dict(al_vor=1.5, ar_vor=-4.5, al_beuge=15.5, ar_beuge=18.5)), (4.9, dict(al_vor=4, ar_vor=-2, al_beuge=14, ar_beuge=17)),
        # die Rute pendelt langsam aus
        (0.3, dict(rute_seit=5)), (2.0, dict(rute_seit=-3)), (3.7, dict(rute_seit=9)), (5.1, dict(rute_seit=3)), (6.0, dict(rute_seit=5)),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)
    p = wolf_pose(atmen(stell(t), t, 1.7 if t < M.ATEM else 1.0))                 # der erste Zug ist der tiefe; gewechselt wird, wenn der Atem steht
    R.haltung(fig, p, stell, t, dauer)
    return p


CLIPS = [('itch', wolf_itch, 10.5), ('swipe', wolf_swipe, 9.0), ('idle_c', wolf_idle_c, 7.0)]                  # (Name, Funktion(fig, t, dauer), Dauer in Sekunden)
