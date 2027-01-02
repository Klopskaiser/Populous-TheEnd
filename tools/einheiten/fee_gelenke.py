# -*- coding: utf-8 -*-
"""Hilfsknochen fuer Knoechel und Huefte der Feenkoenigin im Menuemodell (seit 2026-12-26, wird von menue.laden() eingesetzt).

Nutzervorgabe 2026-12-26: Beim Strecken blieb am Knoechel ein dicker, starrer Buckel stehen, und im Sitz des Purzelbaums waren die
Oberschenkel an der Huefte extrem duenn.

Knoechel: Das Ende des Schienbeins samt Knoechel drehte starr mit, der Uebergang zum Fuss war kurz. Gestreckt rueckt der Fersenrand
aber bis auf 4 cm unter die Wade, waehrend die Haut dazwischen 10 cm lang ist. Zwei Streckknochen (ankle_front, ankle_back) verbinden
darum in jeder Haltung einen Punkt am Schienbein geradlinig mit einem am Schuhrand, vorn am Spann und hinten an der Achillessehne,
und stauchen oder dehnen die Haut dazwischen (Skalierung laengs). Die Haut liegt je nach Tiefe zwischen beiden. Der modellierte
Knoechel wird dazu geglaettet, die Baender folgen der Haut.

Huefte: Vom Becken zum Oberschenkel sind es im Sitz rund 160 Grad, davon ein grosser Teil Drehung um die Laengsachse des Beins; in
einem Schritt gemischt faellt der Querschnitt zusammen (gemessen 337 -> 78 cm2). hip_half beugt halb mit, thigh_a und thigh_b beugen
ganz, drehen aber nur zu DREHT um die Laengsachse: die Verdrehung verteilt sich ueber den Oberschenkel wie in echt.

Alle Lagen folgen allein aus Becken, Oberschenkel, Schienbein und Fuss (lagen()); in einem Clip stellt man sie nie selbst.
"""
import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree

V = Vector
ANKER = {'ankle_front': ((0.000, 0.072), (0.005, 0.205)),      # (y, z) in der Ruhehaltung: unten am Fuss, oben am Schienbein
         'ankle_back': ((0.081, 0.058), (0.074, 0.205))}
UNTEN, OBEN = (0.046, 0.080), (0.125, 0.260)                   # z: Fuss -> Streckknochen, Streckknochen -> Schienbein
GLATT = dict(z=(0.058, 0.078, 0.135, 0.165), sigma=0.017)      # Haut am Knoechel: Bereich (weich an, voll, voll, weich aus), Umkreis
DREHT = {'thigh_a': 0.12, 'thigh_b': 0.55}                     # Anteil an der Drehung um die Laengsachse
STUFEN = (0.10, 0.42, 0.78)                                    # Anteil der Laenge: hier gelten thigh_a, thigh_b, thigh allein
AUSWEICHEN = 0.024                                             # m
NAMEN = tuple(n + e for e in ('.L', '.R') for n in ('ankle_front', 'ankle_back', 'hip_half', 'thigh_a', 'thigh_b'))


def st(a, b, x):
    u = np.clip((x - a) / (b - a), 0.0, 1.0)
    return u * u * (3 - 2 * u)


# =============================================================================
# Einsetzen
# =============================================================================

def _glaetten(koerper):
    """Nimmt der Haut den modellierten Knoechel: an jeden Punkt legt sich eine gewoelbte Flaeche durch die Haut im Umkreis, und er
    rueckt senkrecht auf sie. Das Netz ist oben grob und unten fein, darum zaehlen gleichmaessig gestreute Punkte und nicht die
    Nachbarn. Die Beinbaender gehen mit der Haut mit."""
    me = koerper.data
    namen = [m.name.split('.')[0] for m in me.materials]
    co = np.array([v.co for v in me.vertices])
    (z0, z1, z2, z3), sigma = GLATT['z'], GLATT['sigma']
    haut = [tuple(p.vertices) for p in me.polygons if namen[p.material_index] in ('Haut', 'fk_haut') and all(0.03 < co[v][2] < z3 + 0.12 for v in p.vertices)]
    flaechen = [(f[0], f[k], f[k + 1]) for f in haut for k in range(1, len(f) - 1)]
    punkte, normalen = [], []
    for f in flaechen:                                      # alle 2 mm ein Punkt
        a, b, c = co[list(f)]
        n = np.cross(b - a, c - a)
        if np.linalg.norm(n) < 1e-10:
            continue
        m = max(1, int(np.ceil(max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / 0.002)))
        i, j = np.meshgrid(np.arange(m), np.arange(m))
        w = i + j < m
        u, v = (i[w] + 1 / 3) / m, (j[w] + 1 / 3) / m
        punkte.append(a + u[:, None] * (b - a) + v[:, None] * (c - a))
        normalen.append(np.repeat((n / np.linalg.norm(n))[None], len(u), 0))
    punkte, normalen = np.concatenate(punkte), np.concatenate(normalen)
    ziel = co.copy()
    schon = {}
    for i in {v for f in flaechen for v in f}:
        maske = float(st(z0, z1, co[i][2]) * (1 - st(z2, z3, co[i][2])))
        if maske <= 0.0:
            continue
        key = tuple(np.round(co[i], 5))                     # Punkte an einer Naht gehen denselben Weg
        if key not in schon:
            d = punkte - co[i]
            r = (d * d).sum(1)
            nah = r < (2.5 * sigma) ** 2
            g = np.exp(-r[nah] / (2 * sigma * sigma))
            eng = r[nah] < 0.006 ** 2
            n = (normalen[nah][eng] if eng.any() else normalen[nah]).mean(0)
            n /= np.linalg.norm(n)
            g = g * (normalen[nah] @ n > 0.2)
            t1 = np.cross(n, [0.0, 0.0, 1.0])
            t1 /= np.linalg.norm(t1)
            t2 = np.cross(n, t1)
            u, v, h = d[nah] @ t1, d[nah] @ t2, d[nah] @ n
            A = np.stack([np.ones_like(u), u, v, u * u, u * v, v * v], 1) * np.sqrt(g)[:, None]
            schon[key] = n * float(np.linalg.lstsq(A, h * np.sqrt(g), rcond=None)[0][0])
        ziel[i] = co[i] + maske * schon[key]
    alt = BVHTree.FromPolygons([V(c) for c in co], flaechen, all_triangles=True)
    for i in {v for p in me.polygons if namen[p.material_index] == 'Beinband' for v in p.vertices}:
        ort, _, k, _ = alt.find_nearest(V(co[i]), 0.02)
        if k is None or not z0 - 0.02 < co[i][2] < z3 + 0.02:
            continue
        a, b, c = (co[j] for j in flaechen[k])
        n = np.cross(b - a, c - a)
        q = n @ n
        if q < 1e-18:
            continue
        o = np.array(ort)
        g = [np.cross(b - o, c - o) @ n / q, np.cross(c - o, a - o) @ n / q, np.cross(a - o, b - o) @ n / q]
        ziel[i] = co[i] + sum(x * (ziel[j] - co[j]) for x, j in zip(g, flaechen[k]))
    me.vertices.foreach_set('co', ziel.astype(np.float32).ravel())
    me.update()
    return float(np.linalg.norm(ziel - co, axis=1).max())


def anlegen(sk, koerper):
    """Setzt die Hilfsknochen ein und verteilt die Gewichte. Kommt nach fee_menue.mittelfuss()."""
    if NAMEN[0] in sk.data.bones:
        return
    weit = _glaetten(koerper)
    sk.hide_viewport = False
    sk.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    sk.select_set(True)
    bpy.context.view_layer.objects.active = sk
    bpy.ops.object.mode_set(mode='EDIT')
    eb = sk.data.edit_bones
    for e in ('.L', '.R'):
        for n, (u, o) in ANKER.items():
            b = eb.new(n + e)
            x = eb['foot' + e].head.x
            b.head, b.tail = (x, *u), (x, *o)                               # y laeuft den Knochen entlang: laengs heisst scale.y
            b.parent = eb['shin' + e]
        for n in ('hip_half', 'thigh_a', 'thigh_b'):
            b = eb.new(n + e)
            b.head = eb['thigh' + e].head
            b.tail = b.head + (eb['thigh' + e].tail - b.head).normalized() * 0.06
            b.parent = eb['hips']
        for n in NAMEN:
            if n in eb:
                eb[n].use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    # Gewichte
    me, kn = koerper.data, sk.data.bones
    for n in NAMEN:
        koerper.vertex_groups.new(name=n)
    gr = [g.name for g in koerper.vertex_groups]
    co = np.array([v.co for v in me.vertices])
    w = np.zeros((len(co), len(gr)))
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    ix = gr.index
    becken, ober = w[:, ix('hips')].copy(), {e: w[:, ix('thigh' + e)].copy() for e in ('.L', '.R')}
    beide = ober['.L'] + ober['.R']                                         # in der Mitte haengt die Haut an beiden Oberschenkeln
    w[beide > 0.0, ix('hips')] = 0.0
    for e in ('.L', '.R'):
        # Knoechel
        bein = [ix(n + e) for n in ('shin', 'foot', 'arch', 'toe')]
        summe = w[:, bein].sum(1)
        z, y = co[:, 2], co[:, 1]
        (vu, vo), (hu, ho) = ANKER['ankle_front'], ANKER['ankle_back']
        tief = np.clip((y - np.interp(z, [vu[1], vo[1]], [vu[0], vo[0]])) / (np.interp(z, [hu[1], ho[1]], [hu[0], ho[0]]) - np.interp(z, [vu[1], vo[1]], [vu[0], vo[0]])), 0, 1)
        unten, oben = st(*UNTEN, z), st(*OBEN, z)
        nah = (summe > 0.0) & (z < OBEN[1])
        for i in bein:                                                      # Schuh und Schuhrand behalten ihre Verteilung
            w[nah, i] *= (1 - unten)[nah]
        w[nah, bein[0]] += (summe * unten * oben)[nah]
        w[nah, ix('ankle_front' + e)] = (summe * unten * (1 - oben) * (1 - tief))[nah]
        w[nah, ix('ankle_back' + e)] = (summe * unten * (1 - oben) * tief)[nah]
        # Huefte
        h, t = ix('hips'), ix('thigh' + e)
        o = ober[e]
        s, da = o + becken * o / np.maximum(beide, 1e-9), o > 0.0
        q = o / np.maximum(s, 1e-9)
        kopf, knie = np.array(kn['thigh' + e].head_local), np.array(kn['shin' + e].head_local)
        lang = (co - kopf) @ (knie - kopf) / ((knie - kopf) @ (knie - kopf))
        a = np.interp(lang, STUFEN[:2], [1, 0])
        c = np.interp(lang, STUFEN[1:], [0, 1])
        rest = s * np.maximum(0, 2 * q - 1)
        w[da, h] += (s * np.maximum(0, 1 - 2 * q))[da]
        w[da, ix('hip_half' + e)] = (s * (1 - np.abs(2 * q - 1)))[da]
        w[da, ix('thigh_a' + e)] = (rest * a)[da]
        w[da, ix('thigh_b' + e)] = (rest * (1 - a - c))[da]
        w[da, t] = (rest * c)[da]
    fuenft = np.sort(w, axis=1)[:, -5][:, None]                             # vier Knochen je Punkt, weich auslaufend
    w *= st(0.0, 0.75, 1 - fuenft / np.maximum(w, 1e-9))
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    geaendert = np.nonzero(w[:, [ix(n) for n in NAMEN]].sum(1) > 0)[0]
    for g in koerper.vertex_groups:
        g.remove([int(i) for i in geaendert])
        for i in geaendert:
            if w[i, g.index] > 1e-4:
                g.add([int(i)], float(w[i, g.index]), 'REPLACE')
    return weit, len(geaendert)


# =============================================================================
# Lagen
# =============================================================================

def _teil(g, u):
    return Quaternion().slerp(g if g.w >= 0.0 else -g, u)


def _beugung(d):
    """Drehung der Ruhehaltung, die das haengende Bein erst nach vorn und dann zur Seite in die Richtung d bringt (ohne Drehung um sich)."""
    vor = math.atan2(-d.y, -d.z)
    seit = math.asin(min(1.0, max(-1.0, d.x)))
    return Quaternion((1.0, 0.0, 0.0), -vor) @ Quaternion((0.0, 1.0, 0.0), -seit)


def lagen(fig, G, e, schub):
    """{Knochen: (Elternknochen, Drehung und Ort des Kopfs im ruhenden Raum des Elternknochens, Streckung)} fuer die Seite e.
    G(n): Drehung eines Knochens in der Welt; schub(rel): Versatz des Fusses."""
    b = fig.sk.data.bones
    aus = {}
    rel = G('shin' + e).inverted() @ G('foot' + e)
    k, halb = b['foot' + e].head_local, _teil(rel, 0.5)
    for n in ANKER:
        u, o = b[n + e].head_local, b[n + e].tail_local
        u1 = k + schub(rel) + rel @ (u - k)
        ruhe, jetzt = halb @ (o - u), o - u1
        kurz = jetzt.length / ruhe.length
        g = ruhe.rotation_difference(jetzt) @ halb
        if n == 'ankle_back':                                               # stark gestaucht weicht die Haut nach hinten aus, sonst wird der Knoechel duenn
            hinten = g @ V((0.0, 1.0, 0.0))
            hinten = (hinten - jetzt * hinten.dot(jetzt) / jetzt.length_squared).normalized()
            u1 = u1 + hinten * AUSWEICHEN * float(st(0.0, 1.0, (0.68 - kurz) / 0.24))
        aus[n + e] = ('shin' + e, g, u1, kurz)
    rel = G('hips').inverted() @ G('thigh' + e)
    kopf = b['thigh' + e].head_local
    achse = (b['shin' + e].head_local - kopf).normalized()
    beugt = _beugung(rel @ achse) @ _beugung(achse).inverted()
    d = beugt.inverted() @ rel
    dreht = math.degrees(2.0 * math.atan2(V((d.x, d.y, d.z)).dot(achse), d.w))
    dreht = (dreht + 180.0) % 360.0 - 180.0
    aus['hip_half' + e] = ('hips', _teil(beugt, 0.5), kopf, 1.0)
    for n, u in DREHT.items():
        aus[n + e] = ('hips', beugt @ Quaternion(achse, math.radians(dreht * u)), kopf, 1.0)
    return aus


def stellen(fig, p, schub):
    """Figur.nach: setzt die Hilfsknochen in jeder Haltung."""
    for e in ('.L', '.R'):
        for n, (_, g, o, s) in lagen(fig, lambda m: fig.G(p, m, p.ort), e, schub).items():
            pb, ruhe = fig.sk.pose.bones[n], fig.ruhe[n]
            pb.rotation_quaternion = ruhe.inverted() @ g @ ruhe
            pb.location = ruhe.inverted() @ (o - fig.sk.data.bones[n].head_local)
            pb.scale = (1.0, s, 1.0)
