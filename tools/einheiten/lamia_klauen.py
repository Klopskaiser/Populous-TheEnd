# -*- coding: utf-8 -*-
"""Klauenhand der Lamia (Nutzervorgabe 2026-12-24, im Modell ueber MASS.klauen = True).

Keine Finger mit langen Naegeln, sondern drei starre, fingerlange Klauen: zwei Fingerklauen und eine Daumenklaue, etwas dicker
als Finger. Groesse der Hand: GROESSE. Handmass wie in frau.hand_feld: a laengs, b zur Daumenseite, c zur Handflaeche."""
import math

import bmesh
import bpy
import numpy as np

import frau as F
from frau import ei, kegel, mische, srgb, st, weich_min

E = None

# (Ansatz, Richtung am Ansatz, Laenge, Radius am Ansatz, Kruemmung zur Handflaeche in Grad)
KLAUEN = [((0.0690, 0.0165, 0.0000), (0.98, 0.13, 0.10), 0.0920, 0.0112, 48),
          ((0.0670, -0.0150, 0.0000), (0.98, -0.11, 0.12), 0.0900, 0.0110, 50),
          ((0.0330, 0.0070, 0.0270), (0.50, 0.02, 0.86), 0.0760, 0.0108, 52)]         # Daumen: innen an der Handflaeche, den Fingerklauen gegenueber
DICKE = [(0.0, 1.0), (0.25, 0.97), (0.5, 0.80), (0.7, 0.57), (0.88, 0.27), (1.0, 0.03)]
HORN = ('#8A3A38', '#4A1A1E', '#160A0C')
GROESSE = 1.15                                                      # Nutzervorgabe 2026-12-24: Hand 20 % groesser (vorher 0.96)
GELENK = 0.96 / GROESSE                                             # das Handgelenk waechst nicht mit: Unterarm und Armreife bleiben


DAUMEN_BEUGE = (0.95, 0.0, -0.30)                                   # er kruemmt sich den Fingerklauen entgegen


def bahn(k, n=22):
    """Mittellinie einer Klaue; sie beginnt ein Stueck im Fleisch."""
    ort, r, lang, _, krumm = k
    r = np.array(r) / np.linalg.norm(r)
    beuge = np.array(DAUMEN_BEUGE if ort[2] > 0.01 else (0.0, 0.0, 1.0))
    beuge = beuge - r * beuge.dot(r)
    beuge /= np.linalg.norm(beuge)
    p = [np.array(ort) - r * 0.008]
    for i in range(1, n + 1):
        w = math.radians(krumm) * ((i - 0.5) / n) ** 1.2
        p.append(p[-1] + (r * math.cos(w) + beuge * math.sin(w)) * (lang + 0.008) / n)
    return np.array(p)


def hand_feld(p):
    d = F._kapsel(p, (-0.040, 0.0, 0.0), (0.002, 0.0, 0.0), 0.0258 * GELENK, 0.0235 * (0.35 + 0.65 * GELENK), flach=((0, 0, 1), 0.78))        # Handgelenk wie bei der Fingerhand
    hand = None
    for ort, r, _, rad, _ in KLAUEN[:2]:
        s = F._kapsel(p, (0.006, ort[1] * 0.55, 0.0), (ort[0] - 0.006, ort[1], 0.0), 0.0150, 0.0128)
        hand = s if hand is None else weich_min(hand, s, 0.010)
    hand = weich_min(hand, ei(p, (0.036, 0.000, 0.006), (0.034, 0.025, 0.0115)), 0.010)
    hand = weich_min(hand, kegel(p, (0.016, 0.008, 0.006), KLAUEN[2][0], 0.0175, 0.0125), 0.012)
    d = weich_min(d, hand, 0.014)
    for ort, r, _, rad, _ in KLAUEN:                                # fleischiger Wulst um den Ansatz
        r = np.array(r) / np.linalg.norm(r)
        d = weich_min(d, kegel(p, np.array(ort) - r * 0.010, np.array(ort) + r * 0.004, rad * 1.22, rad * 1.10), 0.006)
    return d.astype(np.float32)


def hand_bauen(s, m, arm_punkte, hand_achsen, groesse=GROESSE):
    hand = np.array(arm_punkte(s)[2])
    f, innen, vorn = hand_achsen(s)
    h = 0.00125
    lo, hi = np.array([-0.045, -0.050, -0.032]), np.array([0.090, 0.055, 0.060])
    p = tuple(np.meshgrid(*[np.arange(a, b, h, dtype=np.float32) for a, b in zip(lo, hi)], indexing='ij'))
    pk, vier = F.feld_netz(hand_feld(p), lo, h)
    achsen = np.array([f, vorn, innen])
    welt = lambda q: hand + (np.asarray(q) * groesse) @ achsen
    if np.linalg.det(achsen) < 0:
        vier = vier[:, ::-1]
    ob = F.netz_objekt('Hand' + ('.L' if s > 0 else '.R'), welt(pk), vier, ['haut_hell'])
    F.beschneiden(ob, lambda c: (c - hand) @ np.array(f) < -0.036 * 0.96)
    F.groesste_insel(ob)
    F.duenner(ob, 14000)
    co, no = F.punkte(ob)
    q = (co - hand) @ achsen.T / groesse
    rgb = F.haut_ton(co, m, 11)
    for k in KLAUEN:                                                # zum Horn hin dunkler
        weg = np.linalg.norm(q - np.array(k[0]), axis=1)
        rgb = mische(rgb, srgb(m.haut_rot), 0.65 * (1 - st(0.010, 0.026, weg)))
        rgb = mische(rgb, srgb(HORN[0]), 0.55 * (1 - st(0.010, 0.016, weg)))
    F.farbe_setzen(ob, rgb)
    bm = bmesh.new()
    for k in KLAUEN:
        b = bahn(k)
        u = np.linspace(0, 1, len(b))
        r = np.interp(u, *zip(*DICKE)) * k[3] * groesse
        E.glied(bm, [F.V(*c) for c in welt(b)], [(x * 0.90, x * 1.06) for x in r], F.V(*innen), seg=16)
    horn = E.objekt('Klauen', bm, ['haut_hell'])
    co, _ = F.punkte(horn)
    q = (co - hand) @ achsen.T / groesse
    bahnen = [bahn(k) for k in KLAUEN]
    alle = np.concatenate(bahnen)
    lage = np.concatenate([np.linspace(0, 1, len(b)) for b in bahnen])
    t = lage[np.linalg.norm(q[:, None] - alle[None], axis=2).argmin(axis=1)]
    rgb = mische(np.tile(srgb(HORN[0]), (len(t), 1)), srgb(HORN[1]), st(0.08, 0.40, t))
    F.farbe_setzen(horn, mische(rgb, srgb(HORN[2]), st(0.40, 0.90, t)))
    horn.data.polygons.foreach_set('use_smooth', [True] * len(horn.data.polygons))
    bpy.ops.object.select_all(action='DESELECT')
    horn.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    return ob
