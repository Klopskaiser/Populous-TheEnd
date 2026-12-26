# -*- coding: utf-8 -*-
"""Werwoelfin: weitere Einlagen im Kampagnenmenue (seit 2026-12-24). Bausteine kommen aus menue_clips.py.
Jeder Clip beginnt und endet in Bild 1 des Idle. menue.py haengt CLIPS an die Liste der Figur an.

itch    kratzt sich hinter dem rechten Ohr, immer schneller, der rechte Hinterlauf klopft mit; ertappt, Haltung bewahrt
swipe   wittert, federt im geduckten Stand, zwei Prankenhiebe ueber Kreuz mit je einem Schritt, haelt inne, entspannt sich
playbow Spielaufforderung: wirft sich vorn tief hin, die Rute wedelt, huepft nach links und rechts, springt vergnuegt auf
whet    wetzt in der Hocke die rechten Krallen dreimal am Fels, prueft sie vor dem Gesicht, zeigt die Zaehne
chase   Rutenjagd: erstarrt, kreiselt zweimal der eigenen Rutenspitze nach, erwischt sie, stutzt und tut, als waere nichts gewesen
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
# Spielaufforderung
# =============================================================================

# Handgelenk (Welt, x zur eigenen Seite nach aussen), Fingerrichtung, Handflaeche, Ellbogen weicht aus nach; die linke Hand als Vorlage.
PFOTE_AUF = (0.0, -0.90, -0.42,  0.0, 0.42, -0.90,  0.55, 0.60, 0.10)          # liegt vorn auf
PFOTE_LOS = (0.0, -0.62, -0.78,  0.0, 0.78, -0.62,  0.85, 0.45, 0.00)          # abgehoben, haengt locker


def _pfote(fig, p, s, keys, t, anteil, knick=24):
    """Hand an einem Punkt der Welt (nicht am Rumpf): keys [(Zeit, (x, y, z) + Richtungen wie PFOTE_AUF)]; x und die Richtungen der
    rechten Hand sind schon in der Welt, nur die Richtungen aus PFOTE_* werden gespiegelt."""
    if anteil <= 0.0:
        return
    w = bahn(keys, t)
    m = 1 if s > 0 else -1
    r = lambda a: V((m * a[0], a[1], a[2]))  # noqa: E731
    fig._legen(p, p.ort)
    arm_anlegen(fig, p, s, anteil, V(w[0:3]), r(w[9:12]), r(w[3:6]), r(w[6:9]), knick)


def _beine_im_buecken(fig, p, k):
    """Beine wie Figur.ik, aber die Knie zeigen weiter nach vorn, wenn das Becken waagerecht liegt. Figur.ik richtet sie nach dem Becken
    aus: Ab rund 70 Grad Neigung zeigt diese Richtung am Bein entlang, und die Knie kreiseln schon beim Wedeln."""
    gh = fig.G(p, 'hips')
    nick = 45.0 * math.tanh(k['becken_vor'] / 45.0)
    gr = B.q([(B.Z, k['becken_dreh']), (B.X, nick), (B.Y, k['becken_seit'])])
    for s, e in ((1, '.L'), (-1, '.R')):
        gelenk = fig.h0 + p.ort + gh @ (fig.J0[s] - fig.h0)
        d = fig.A0[s] + V(p.ziel[s]) - V((0.0, 0.0, fig.sohle)) - gelenk
        l1, l2 = fig.l1, fig.l2
        weite = min(max(d.length, abs(l1 - l2) + 1e-4), l1 + l2 - 1e-4)
        n = d.normalized()
        pol = gr @ V((0.18 * s, -1.0, 0.0))
        pol = (pol - n * pol.dot(n)).normalized()
        ca = (l1 * l1 + weite * weite - l2 * l2) / (2 * l1 * weite)
        ober = n * ca + pol * math.sqrt(max(0.0, 1.0 - ca * ca))
        unter = (n * weite - ober * l1).normalized()
        gt = (gr @ fig.a0[s]).rotation_difference(ober) @ gr
        p.W['thigh' + e], p.W['shin' + e] = gt, (gt @ fig.b0[s]).rotation_difference(unter) @ gt


HUEPF = ((3.05, 3.45, 0.085), (4.40, 4.86, -0.085), (5.80, 6.36, 0.0))           # Abdruck, Landung, Seite (x)


def wolf_playbow(fig, t, dauer):
    """Spielaufforderung wie bei einem Hund: wird munter, die Rute wedelt, dann wirft sie sich vorn tief hin, das Hinterteil bleibt oben;
    huepft nach links, wieder tief, huepft nach rechts, springt auf und federt vergnuegt aus."""
    lb, rb = (-0.10, 0.085), (-0.10, 0.085)                  # breiter Stand
    tief = dict(z=-0.215, y=0.215, becken_vor=62, vor=92, hals_nick=-50, kopf_nick=-74, seit=0, becken_seit=0, becken_dreh=0, dreh=0, l_neig=8, r_neig=8,
                l_aus=10, r_aus=10)
    bleibt = {n: tief[n] for n in ('z', 'y', 'becken_vor', 'vor', 'hals_nick', 'kopf_nick')}
    fuss = lambda x: dict(l_vor=lb[0], l_seit=lb[1] + x, r_vor=rb[0], r_seit=rb[1] - x)  # noqa: E731
    keys = [
        # wird munter
        (0.30, dict(kopf_nick=0, hals_nick=0, kopf_dreh=4, hals_dreh=0, kopf_seit=0)), (0.62, dict(kopf_nick=-9, hals_nick=-5, kopf_dreh=-14, hals_dreh=-7, kopf_seit=0, z=-0.020, vor=-2)),
        (1.00, dict(kopf_seit=13, kopf_dreh=-14, hals_dreh=-7, maul=0.25, vor=0)),
        *schritt('r', 0.72, 1.06, HINTEN, rb, 0.055), *schritt('l', 1.02, 1.34, VORN, lb, 0.055), (0.72, dict(r_aus=20)), (1.02, dict(l_aus=2)),
        (0.72, dict(x=-0.030, y=0.025, dreh=5, seit=3, becken_dreh=-9, becken_seit=-3.5, becken_vor=0)), (1.38, dict(kopf_nick=-34, hals_nick=-20)), (1.18, dict(kopf_nick=-8, hals_nick=-4)), (1.20, dict(x=0.0, y=0.085, z=-0.070, becken_vor=12, vor=10, becken_seit=0, seit=0, l_neig=0, r_neig=0)),
        # wirft sich vorn tief
        (1.68, dict(tief, x=0.0, z=-0.245, kopf_dreh=-8, hals_dreh=-4, kopf_seit=4, maul=0.55)), (1.92, dict(z=-0.210)), (2.95, dict(tief, x=0.0, maul=0.6)),
        (2.15, dict(kopf_seit=14, kopf_dreh=-10, hals_dreh=-4)), (2.55, dict(kopf_seit=14, kopf_dreh=-10)), (2.90, dict(kopf_seit=0, kopf_dreh=6, hals_dreh=0)),
    ]
    von = 0.0
    for i, (a, b, x) in enumerate(HUEPF[:2]):
        w = 1 if x > 0 else -1
        m = (a + b) / 2
        keys += [
            (a - 0.16, dict(bleibt, x=von)), (a, dict(x=von + 0.2 * x, z=-0.260, kopf_dreh=12 * w, hals_dreh=6 * w)),
            (m, dict(z=-0.110, vor=56, becken_vor=52, hals_nick=-30, kopf_nick=-56, y=0.190, dreh=5 * w, becken_dreh=8 * w, maul=0.8)),
            (b + 0.05, dict(tief, x=x, z=-0.245, becken_dreh=9 * w, dreh=7 * w, seit=0, kopf_dreh=8 * w)), (b + 0.28, dict(z=-0.210, x=x)),
            (b + 0.55, dict(kopf_seit=13 * w, kopf_dreh=-14 * w, hals_dreh=-6 * w)), (b + 0.78, dict(kopf_seit=11 * w, kopf_dreh=-14 * w, x=x, becken_dreh=7 * w, dreh=6 * w, z=-0.215, maul=0.55)),
        ]
        for f, d in (('r' if w < 0 else 'l', 0.0), ('l' if w < 0 else 'r', 0.05)):          # der Fuss auf der Seite des Sprungs zuerst
            alt, neu = fuss(von), fuss(x)
            keys += [(a + d, {f + '_seit': alt[f + '_seit'], f + '_hoch': 0.0, f + '_kipp': 0.0}), (m + d, {f + '_hoch': 0.105, f + '_kipp': -24.0}),
                     (b + d, {f + '_seit': neu[f + '_seit'], f + '_hoch': 0.0, f + '_kipp': 0.0})]
        von = x
    a, b, _ = HUEPF[2]
    keys += [
        # drueckt sich hoch, ein Satz in den Stand, federt nach
        (a - 0.14, dict(bleibt, x=von)), (a, dict(x=0.8 * von, z=-0.260, vor=74, becken_vor=56, y=0.190)),
        (a + 0.36, dict(z=0.030, vor=4, becken_vor=8, y=0.075, hals_nick=-6, kopf_nick=-12, dreh=0, becken_dreh=0, kopf_seit=0, kopf_dreh=-10, hals_dreh=-5, maul=0.9, l_neig=-8, r_neig=-8)),
        (b, dict(x=0.0, z=-0.030)), (b + 0.14, dict(z=-0.120, vor=11, becken_vor=6, y=0.080, l_neig=4, r_neig=4, kopf_nick=-4, maul=0.6)),
        (b + 0.36, dict(z=0.004, vor=0, l_neig=-7, r_neig=-7, kopf_nick=-9, kopf_seit=9)), (b + 0.58, dict(z=-0.060, vor=5, l_neig=0, r_neig=0, kopf_seit=9)),
        (b + 0.85, dict(z=-0.026, vor=0, becken_vor=0, y=0.070, x=0.0, kopf_nick=-5, hals_nick=-2, kopf_seit=-7, kopf_dreh=-9, hals_dreh=-4, maul=0.5)),
        *[(z0, {f + '_seit': w0, f + '_hoch': h, f + '_kipp': kp}) for f, d in (('r', 0.0), ('l', 0.04))
          for z0, w0, h, kp in ((a + 0.24 + d, fuss(von)[f + '_seit'], 0.0, 0.0), (a + 0.40 + d, 0.5 * (fuss(von)[f + '_seit'] + 0.085), 0.090, -26.0), (b + d, 0.085, 0.0, 0.0))],
        # zurueck in den versetzten Stand
        *schritt('l', b + 0.95, b + 1.45, lb, VORN, 0.055), (b + 0.95, dict(l_aus=10)), (b + 1.45, dict(l_aus=2)),
        (b + 1.40, dict(x=0.030, y=0.020, becken_seit=1.5)), *schritt('r', b + 1.42, b + 1.98, rb, HINTEN, 0.055), (b + 1.42, dict(r_aus=10)), (b + 1.98, dict(r_aus=20)),
        (b + 1.60, dict(maul=0.35, kopf_seit=0, kopf_nick=-3, kopf_dreh=-4)), (b + 2.20, dict(maul=0.0)),
        # die Rute steht auf und wedelt
        (0.35, dict(rute_hoch=0, rute_bogen=10, rute_seit=5)), (1.0, dict(rute_hoch=22, rute_bogen=16, rute_seit=0)), (1.75, dict(rute_hoch=62, rute_bogen=58, rute_seit=0)),
        (a - 0.1, dict(rute_hoch=62, rute_bogen=58, rute_seit=0)), (b + 0.2, dict(rute_hoch=30, rute_bogen=18)), (b + 1.0, dict(rute_hoch=20, rute_bogen=16, rute_seit=0)), (b + 2.0, dict(rute_hoch=0, rute_bogen=10, rute_seit=5)),
        # beim Hinwerfen und Aufspringen die Ellbogen heraus
        (0.7, dict(al_ab=12, ar_ab=12, al_beuge=14, ar_beuge=17)), (1.25, dict(al_ab=26, ar_ab=26, al_vor=26, ar_vor=26, al_beuge=40, ar_beuge=40)),
        (a, dict(al_ab=26, ar_ab=26, al_vor=26, ar_vor=26, al_beuge=40, ar_beuge=40)), (b + 0.3, dict(al_ab=28, ar_ab=28, al_vor=10, ar_vor=6, al_beuge=52, ar_beuge=52, al_knick=14, ar_knick=14)),
        (b + 1.0, dict(al_ab=20, ar_ab=20, al_beuge=30, ar_beuge=30)),
    ]

    def stell(z):
        k = spur(keys, z, dauer, WOLF)
        k['rute_wedel'] = (30.0 * huelle(z, 0.55, 1.6, b + 0.4, b + 2.1)) * math.sin(2 * math.pi * (z - 0.55) / 0.34)
        return k
    k = atmen(stell(t), t, 1.0 - huelle(t, 0.5, 1.2, b + 0.8, b + 1.8), dauer / 3)
    mit = huelle(t, 1.7, 2.1, a - 0.2, a)                    # das Hinterteil wedelt mit, sie hechelt
    k['becken_seit'] += 3.0 * mit * math.sin(2 * math.pi * (t - 0.50) / 0.34)
    k['maul'] += 0.14 * huelle(t, 1.8, 2.1, b + 1.0, b + 1.7) * M.welle(t, 0.30)
    k['vor'] += 0.8 * huelle(t, 1.8, 2.1, b + 1.0, b + 1.7) * M.welle(t, 0.30, 0.2)
    p = wolf_pose(k, _maul_locker)
    _beine_im_buecken(fig, p, k)
    R.haltung(fig, p, stell, t, dauer)
    for s in (1, -1):
        auf = lambda x, y=-0.265: (s * 0.165 + x, y, 0.140) + PFOTE_AUF  # noqa: E731,B023
        los = lambda x, y, z: (s * 0.165 + x, y, z) + PFOTE_LOS  # noqa: E731,B023
        d = 0.03 if s < 0 else 0.0
        h = [(1.22, los(0, -0.30, 0.86)), (1.42, los(0, -0.29, 0.56)), (1.66 + d, auf(0)), (2.95, auf(0))]
        von = 0.0
        for a_, b_, x in HUEPF[:2]:
            w = 0.0 if (x > 0) == (s > 0) else 0.05
            h += [(a_ - 0.04 + w, auf(von)), ((a_ + b_) / 2 - 0.02 + w, los((von + x) / 2, -0.25, 0.330)), (b_ - 0.02 + w, auf(x)), (b_ + 0.6, auf(x))]
            von = x
        h += [(a - 0.02, auf(von)), (a + 0.08, los(0.8 * von, -0.26, 0.31)), (a + 0.20, los(0.5 * von, -0.28, 0.66)), (a + 0.34, los(0.3 * von, -0.30, 0.90))]
        _pfote(fig, p, s, h, t, huelle(t, 1.02, 1.62, a + 0.04, a + 0.62))
    return p


# =============================================================================
# Krallen wetzen
# =============================================================================

ZUEGE = ((2.30, 0.50), (3.25, 0.50), (4.20, 0.62))           # Beginn, Dauer
HOEHE = 0.150                                               # Handgelenk, wenn die Krallen den Fels beruehren (m)
WETZT = (0.05, -0.55, -0.83,  0.0, 0.83, -0.55,  0.85, 0.45, 0.10)


def wolf_whet(fig, t, dauer):
    """Wetzt die Krallen: geht in die Hocke, der linke Unterarm auf dem Knie, zieht die rechten Krallen dreimal kraeftig ueber den Fels,
    haelt sie sich vors Gesicht, wendet sie, blaest den Staub weg und richtet sich mit einem zufriedenen Zaehnezeigen auf."""
    hocke = dict(l_neig=20, r_neig=-14, r_aus=24, x=-0.015, y=0.075, z=-0.485, becken_vor=34, becken_dreh=-4, becken_seit=0, vor=48, dreh=4, seit=-5)
    keys = [
        (0.55, dict(kopf_nick=16, kopf_dreh=-12, hals_nick=6, hals_dreh=-6)),                                        # sieht zum Fels
        (1.95, dict(hocke, hals_nick=8, kopf_nick=-2, kopf_dreh=-10, hals_dreh=-8)),
    ]
    for i, (a, lang) in enumerate(ZUEGE):                    # holt nach vorn aus, zieht mit dem ganzen Oberkoerper
        n = 1.0 + 0.25 * i
        keys += [(a, dict(vor=54 + 2 * i, dreh=11, y=0.055, x=-0.022, z=-0.490, seit=-6, hals_nick=0, kopf_nick=-8)), (a + lang, dict(vor=51 - n, dreh=-8 * n, y=0.090, x=-0.010, z=-0.492, seit=-6, hals_nick=2, kopf_nick=-5))]
    e = ZUEGE[-1][0] + ZUEGE[-1][1]
    keys += [
        (e + 0.85, dict(z=-0.330, y=0.060, x=0.0, becken_vor=16, vor=20, dreh=0, seit=0, hals_nick=6, kopf_nick=6, kopf_dreh=-9, hals_dreh=-5, l_neig=14, r_neig=-10)),
        (e + 1.60, dict(kopf_seit=9)), (e + 2.00, dict(kopf_seit=9)), (e + 2.30, dict(kopf_seit=-3, kopf_nick=3)),
        (e + 2.45, dict(vor=16, maul=0.0)), (e + 2.62, dict(vor=22, maul=0.45)), (e + 2.90, dict(vor=22, maul=0.40)), (e + 3.05, dict(vor=19, maul=0.0)),
        (e + 3.10, dict(z=-0.330, y=0.060, becken_vor=16, l_neig=14, r_neig=-10, r_aus=24, kopf_dreh=-9, hals_dreh=-5, hals_nick=6, dreh=0, becken_dreh=-4, kopf_nick=6, kopf_seit=0, lefze=0.0)),
        # auf, Blick zum Betrachter, zeigt die Zaehne
        (e + 4.05, dict(z=-0.028, y=0.022, x=-0.030, becken_vor=0, vor=-3, l_neig=0, r_neig=0, r_aus=20, kopf_dreh=-16, hals_dreh=-8, kopf_nick=-3, hals_nick=-2, lefze=0.9, maul=0.35, kopf_seit=5)),
        (e + 4.60, dict(kopf_dreh=-16, hals_dreh=-8, kopf_nick=-1, lefze=0.9, maul=0.35, kopf_seit=5)), (e + 5.15, dict(lefze=0.0, maul=0.0, vor=0)),
        (1.4, dict(al_ab=28, ar_ab=30, al_vor=10, ar_vor=14)), (e + 3.4, dict(al_ab=28, ar_ab=28, al_vor=10, ar_vor=10)),
        (0.6, dict(rute_hoch=0, rute_bogen=10, rute_seit=5)), (2.0, dict(rute_hoch=46, rute_bogen=30, rute_seit=8)),
        *[(a + lang * 0.6, dict(rute_seit=-6 if i % 2 else 18)) for i, (a, lang) in enumerate(ZUEGE)],
        (e + 0.9, dict(rute_hoch=34, rute_bogen=24, rute_seit=4)), (e + 3.1, dict(rute_hoch=34, rute_bogen=24, rute_seit=4)), (e + 3.7, dict(rute_seit=-9)), (e + 4.2, dict(rute_hoch=0, rute_bogen=10)), (e + 4.6, dict(rute_seit=8)),
    ]
    stell = lambda z: spur(keys, z, dauer, WOLF)  # noqa: E731
    k = atmen(stell(t), t, 1.0 - 0.7 * huelle(t, 0.8, 1.9, e + 3.2, e + 4.4))
    p = wolf_pose(k, _maul)
    # linker Unterarm auf dem linken Knie
    fig._legen(p, p.ort)
    knie = fig.lage('shin.L').translation
    arm_anlegen(fig, p, 1, huelle(t, 1.1, 2.0, e + 3.0, e + 3.9), knie + V((0.045, -0.125, 0.115)), V((0.9, 0.3, -0.1)), V((-0.25, -0.75, -0.62)), V((0.0, 0.62, -0.78)))
    # rechte Hand: am Fels ...
    boden = [(1.2, (-0.24, -0.30, 0.42) + WETZT), (1.95, (-0.19, -0.33, 0.230) + WETZT)]
    for i, (a, lang) in enumerate(ZUEGE):
        x = (-0.215, -0.185, -0.200)[i]
        boden += [(a - 0.05, (x, -0.330, HOEHE + 0.045) + WETZT), (a + 0.06, (x, -0.322, HOEHE + 0.022) + WETZT), (a + 0.25 * lang, (x - 0.004, -0.285, HOEHE + 0.030) + WETZT), (a + 0.60 * lang, (x - 0.010, -0.200, HOEHE + 0.034) + WETZT),
                  (a + 0.92 * lang, (x - 0.020, -0.110, HOEHE + 0.018) + WETZT), (a + lang + 0.14, (x - 0.035, -0.100, HOEHE + 0.09) + WETZT)]
        if i < 2:
            boden.append((ZUEGE[i + 1][0] - 0.20, (x, -0.300, HOEHE + 0.09) + WETZT))
    boden.append((e + 0.35, (-0.23, -0.20, 0.34) + WETZT))
    _pfote(fig, p, -1, boden, t, huelle(t, 1.05, 1.90, e + 0.12, e + 0.62))
    # ... dann vor dem Gesicht, erst die Krallen, dann der Handruecken
    brust = huelle(t, e + 0.12, e + 0.95, e + 3.05, e + 3.95)
    vor = [(e + 1.0, INNEN), (e + 1.55, INNEN), (e + 2.05, AUSSEN), (e + 3.0, AUSSEN)]
    _pranke(fig, p, -1, vor, t, brust)
    R.haltung(fig, p, stell, t, dauer)
    return p


INNEN = (-0.165, -0.365, 1.365,  0.10, -0.20, 0.97,  0.15, 0.97, 0.20,  -0.70, 0.10, -0.70)
AUSSEN = (-0.165, -0.365, 1.370,  0.20, -0.10, 0.97,  0.85, -0.45, 0.10,  -0.70, 0.10, -0.70)


# =============================================================================
# Rutenjagd
# =============================================================================

JAGD = [(2.10, 0.0), (2.45, 38.0), (2.95, 150.0), (3.50, 290.0), (4.05, 433.0), (4.55, 566.0), (4.95, 664.0), (5.30, 714.0), (5.55, 720.0)]    # Drehung nach links (Grad)
JAGD_STAND = dict(l=(0.055, 0.050, 8.0), r=(-0.045, 0.055, 10.0))                    # vor, seit, aus der Pfoten beim Kreiseln
TAKT, IN_DER_LUFT = 0.36, 0.20                                                       # je Pfote ein Schritt je TAKT
SCHNAPPT = (2.42, 3.02, 3.58, 4.12, 4.62)                                            # hier schlaegt das Maul zu


def _gier(t):
    return float(bahn([(z, (w,)) for z, w in JAGD], t)[0])


def _jagdschritte():
    """Je Pfote [(ab, auf, (vor, seit, aus, Winkel))]. Sie setzt so weit voraus auf, wie der Koerper bis zur Mitte ihres Stands dreht."""
    aus = {}
    for f, los in (('l', JAGD[0][0] + 0.06), ('r', JAGD[0][0] + 0.06 + TAKT / 2)):
        liste, z = [], los
        while z + IN_DER_LUFT < JAGD[-1][0] + 0.10:
            a = z + IN_DER_LUFT
            liste.append((z, a, JAGD_STAND[f] + (_gier(a + (TAKT - IN_DER_LUFT) / 2),)))
            z += TAKT
        liste[-1] = liste[-1][:2] + (JAGD_STAND[f] + (JAGD[-1][1],),)
        aus[f] = liste
    aus['r'].append((8.05, 8.65, HINTEN + (20.0, JAGD[-1][1])))
    aus['l'].append((8.75, 9.30, VORN + (2.0, JAGD[-1][1])))
    return aus


def _pfote_dreht(p, s, t, schritte, gier, neig):
    """Pfote, die in der Welt steht, waehrend der Koerper sich dreht: gestellt im Koerper, also um den Rest gegen `gier` gedreht."""
    import wolf
    import bein_natur
    w = np.array((VORN + (2.0, 0.0)) if s > 0 else (HINTEN + (20.0, 0.0)))
    hoch = kipp = 0.0
    for a, b, ziel in schritte:
        if t >= b:
            w = np.array(ziel)
        elif t > a:
            u = (t - a) / (b - a)
            w = w + (np.array(ziel) - w) * stufe(0.0, 1.0, u)
            hoch, kipp = 0.034 * math.sin(math.pi * u) ** 2, -7.0 * math.sin(math.pi * u) ** 2          # flach: hoeher schluege das Knie aus
            break
    vor, seit, aus, winkel = w
    e, rest = '.L' if s > 0 else '.R', winkel - gier
    ballen = wolf.fuss_lage(s)[0](*wolf.BALLEN)
    fuss = B.q([(B.X, -(neig + kipp)), (B.Z, aus * s + rest)])
    arm = wolf.sp(bein_natur.HOCKE, s) - ballen
    ort = B.q([(B.Z, rest)]) @ (ballen + V((s * seit, -vor, 0.0))) + V((0.0, 0.0, hoch)) - ballen
    p.ziel[s] = fuss @ arm - arm + ort
    p.W['foot' + e], p.W['toe' + e] = fuss, B.q([(B.X, -kipp * 0.8), (B.Z, aus * s + rest)])


def _drehen(fig, p, t):
    """Die fertige Haltung um die Senkrechte durch die Mitte der Insel. Die Rute kommt spaeter nach, ihre Spitze schwingt also nach links
    voraus ins Blickfeld."""
    gier = _gier(t)
    r = B.q([(B.Z, gier)])
    for s in (1, -1):
        p.ziel[s] = r @ (fig.A0[s] + V(p.ziel[s])) - fig.A0[s]
    p.ort = r @ (fig.h0 + p.ort) - fig.h0
    for n in list(p.W):
        g = gier
        if n.startswith('tail'):
            i = int(n[4:])
            g += 46.0 * math.tanh(0.8 * (_gier(t - 0.045 * i) - gier) / 46.0)
        p.W[n] = B.q([(B.Z, g)]) @ p.W[n]
    p.L['hips'] = r @ p.L['hips']


FASST, LAESST = (5.25, 5.75), (7.55, 8.30)            # die linke Hand am Rutenende: an, fest; ab, los


def wolf_chase(fig, t, dauer):
    """Rutenjagd: Etwas zuckt neben ihr. Sie erstarrt, schnappt danach und kreiselt zweimal hinterher, die Rutenspitze immer knapp vor der
    Schnauze. Dann hat sie sie, haelt sie triumphierend in der linken Hand, stutzt, sieht zum Betrachter, laesst los, richtet sich wuerdevoll auf und
    sieht weg."""
    an, ende = JAGD[0][0], JAGD[-1][0]
    jagt = dict(z=-0.130, x=-0.015, y=0.070, vor=40, becken_vor=17, seit=12, dreh=32, becken_dreh=-12, becken_seit=0, hals_dreh=26, kopf_dreh=30, hals_nick=6, kopf_nick=8, kopf_seit=0)
    haelt = dict(z=-0.160, x=-0.020, y=0.070, vor=34, becken_vor=14, seit=9, dreh=34, becken_dreh=-25, becken_seit=0, hals_dreh=16, hals_nick=10)
    keys = [
        # etwas zuckt: der Kopf geht hin, sieht weg, geht noch einmal hin
        (0.35, dict(kopf_dreh=4, hals_dreh=0, kopf_nick=0, hals_nick=0, dreh=5, z=-0.030, vor=1)),
        (0.80, dict(kopf_dreh=24, hals_dreh=14, kopf_nick=9, hals_nick=5, dreh=12, vor=4)),
        # erstarrt, duckt sich ganz langsam
        (1.00, dict(kopf_dreh=26, hals_dreh=16, kopf_nick=10, dreh=13, x=-0.030, y=0.025, z=-0.045, seit=3, becken_dreh=-9, becken_seit=-3.5, becken_vor=0)),
        (1.85, dict(jagt, z=-0.120, y=0.045, dreh=17, becken_dreh=-8, hals_dreh=20, kopf_dreh=24, lefze=0.5)), (an, dict(jagt, z=-0.145, dreh=15, becken_dreh=-9, hals_dreh=18, kopf_dreh=22, lefze=0.5)),
        # kreiselt
        (an + 0.40, jagt), (ende - 0.55, dict(jagt, lefze=0.5)),
        # hat sie! kommt zum Stehen, federt nach
        (ende + 0.10, dict(haelt, z=-0.185, kopf_dreh=20, kopf_nick=18)), (ende + 0.45, dict(haelt, z=-0.150, kopf_dreh=16, kopf_nick=16, lefze=0.0)),
        (6.40, dict(haelt, kopf_dreh=16, kopf_nick=17, kopf_seit=0)), (6.62, dict(kopf_seit=14, kopf_nick=18)), (6.90, dict(haelt, kopf_seit=14, kopf_dreh=16, kopf_nick=18)),
        # ertappt: nur der Kopf geht zum Betrachter
        (7.16, dict(kopf_seit=4, kopf_dreh=-26, hals_dreh=-16, kopf_nick=-16, hals_nick=-10)), (7.80, dict(haelt, kopf_seit=4, kopf_dreh=-26, hals_dreh=-16, kopf_nick=-16, hals_nick=-10, z=-0.165)),
        # wuerdevoll: Brust heraus, Kinn hoch, Blick zur anderen Seite, ein Schulterblick zurueck findet nicht statt
        (8.70, dict(x=-0.035, y=0.022, z=-0.016, vor=-6, becken_vor=0, seit=2, dreh=4, becken_dreh=-7, becken_seit=-2.5, kopf_seit=0, kopf_nick=-9, hals_nick=-5, kopf_dreh=-10, hals_dreh=-5)),
        (9.40, dict(kopf_dreh=17, hals_dreh=8, kopf_nick=-11, hals_nick=-6, vor=-7, z=-0.012)), (9.90, dict(kopf_dreh=17, hals_dreh=8, kopf_nick=-9, hals_nick=-5, vor=-6, z=-0.014)),
        # Arme: links greift nach hinten, rechts haelt das Gleichgewicht
        (1.1, dict(al_ab=12, ar_ab=12, al_vor=3, ar_vor=-3, al_beuge=14, ar_beuge=17)), (1.95, dict(al_ab=34, ar_ab=30, al_vor=6, ar_vor=16, al_beuge=52, ar_beuge=50, al_knick=6, ar_knick=8)),
        (2.7, dict(al_ab=62, al_vor=20, al_beuge=40, ar_ab=44, ar_vor=30, ar_beuge=56)), (ende - 0.4, dict(al_ab=62, al_vor=20, al_beuge=40, ar_ab=44, ar_vor=30, ar_beuge=56)),
        (ende + 0.4, dict(ar_ab=46, ar_vor=-8, ar_beuge=52, ar_knick=8, al_ab=32, al_vor=8, al_beuge=40)), (7.6, dict(ar_ab=44, ar_vor=-8, ar_beuge=50, al_ab=32, al_vor=8, al_beuge=40, al_knick=6)),
        (8.7, dict(al_ab=17, ar_ab=13, al_vor=3, ar_vor=-3, al_beuge=15, ar_beuge=16, al_knick=4, ar_knick=5)),
        # Rute: zuckt neben ihr hoch, flieht vor der Schnauze her, liegt in der Hand, faellt zurueck
        (0.15, dict(rute_seit=5, rute_hoch=0, rute_bogen=10)), (0.75, dict(rute_seit=52, rute_hoch=34, rute_bogen=30)), (1.9, dict(rute_seit=56, rute_hoch=38, rute_bogen=30)),
        (an + 0.55, dict(rute_seit=96, rute_hoch=72, rute_bogen=22)), (ende - 0.50, dict(rute_seit=104, rute_hoch=74, rute_bogen=22)), (ende + 0.10, dict(rute_seit=185, rute_hoch=80, rute_bogen=10)),
        (LAESST[0] + 0.08, dict(rute_seit=185, rute_hoch=80, rute_bogen=10)), (8.45, dict(rute_seit=10, rute_hoch=24, rute_bogen=12)), (8.95, dict(rute_seit=-9, rute_hoch=2, rute_bogen=10)), (9.6, dict(rute_seit=8, rute_hoch=0)),
    ]
    for i, z in enumerate(SCHNAPPT):                        # Maul auf, Kopf stoesst nach, zu
        keys += [(z - 0.22, dict(maul=0.35 if i else 0.2)), (z - 0.07, dict(maul=1.25)), (z, dict(maul=0.0)), (z + 0.10, dict(maul=0.0))]
    keys += [(ende - 0.15, dict(maul=0.0)), (ende + 0.35, dict(maul=0.45)), (6.45, dict(maul=0.35)), (6.70, dict(maul=0.0))]

    def stell(z):
        k = spur(keys, z, dauer, WOLF)
        k['rute_wedel'] = 13.0 * (huelle(z, 0.55, 0.80, 0.95, 1.20) + huelle(z, 1.25, 1.40, 1.55, 1.75)) * math.sin(2 * math.pi * z / 0.30)
        return k
    k = atmen(stell(t), t, 1.0 - huelle(t, 0.7, 1.3, 7.6, 8.6), dauer / 3)
    stoss = sum(huelle(t, z - 0.16, z - 0.01, z + 0.02, z + 0.24) for z in SCHNAPPT)
    k['kopf_dreh'] += 9.0 * stoss
    k['hals_dreh'] += 6.0 * stoss
    k['kopf_nick'] += 5.0 * stoss
    k['dreh'] += 5.0 * stoss
    k['z'] += 0.014 * huelle(t, an + 0.2, an + 0.6, ende - 0.7, ende - 0.2) * math.cos(4 * math.pi * (t - an) / TAKT)      # wippt mit den Schritten
    hechelt = huelle(t, ende + 0.2, ende + 0.45, 6.35, 6.65)
    k['vor'] += 1.6 * hechelt * M.welle(t, 0.42)
    k['maul'] += 0.10 * hechelt * M.welle(t, 0.42, 0.2)
    p = wolf_pose(k, _maul)
    gier = _gier(t)
    wege = _jagdschritte()
    _pfote_dreht(p, 1, t, wege['l'], gier, k['l_neig'])
    _pfote_dreht(p, -1, t, wege['r'], gier, k['r_neig'])
    R.haltung(fig, p, stell, t, dauer)
    _drehen(fig, p, t)
    u = huelle(t, *FASST, *LAESST)
    if u > 0.0:                                             # das Rutenende liegt in der linken Hand
        fig._legen(p, p.ort)
        m = fig.starr('tail7')
        b = fig.sk.data.bones['tail7']
        laengs = (m.to_quaternion() @ (b.tail_local - b.head_local)).normalized()
        aussen = V((-laengs.y, laengs.x, 0.0)).normalized()  # von der Huefte weg: die Hand haengt aussen, die Flaeche zeigt zu ihr
        ort = m @ b.head_local.lerp(b.tail_local, 0.6)
        zeigt = V((0.0, 0.0, -1.0)) + laengs * 0.35 + aussen * 0.10
        arm_anlegen(fig, p, 1, u, ort + aussen * (HALT[0] + 0.17 * stufe(LAESST[0] - 0.10, LAESST[0] + 0.25, t)) + V((0.0, 0.0, HALT[1])), fig.starr('chest').to_quaternion() @ V((0.80, 0.55, 0.10)), zeigt, -aussen)
    return p


HALT = (0.056, 0.085)                                # Handgelenk so weit aussen neben und ueber der Rutenmitte (m)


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


CLIPS = [('itch', wolf_itch, 10.5), ('swipe', wolf_swipe, 9.0), ('playbow', wolf_playbow, 9.3), ('whet', wolf_whet, 10.5), ('chase', wolf_chase, 10.8), ('idle_c', wolf_idle_c, 7.0)]                  # (Name, Funktion(fig, t, dauer), Dauer in Sekunden)
