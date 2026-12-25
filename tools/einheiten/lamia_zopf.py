# -*- coding: utf-8 -*-
"""Pferdeschwanz der Lamia: Knochenkette und Bewegung (seit 2026-12-25; das Haar selbst baut lamia_fein.zopf_bahnen).

Am Haarring haengt die Kette fest am Kopf, dahinter faellt sie der Schwerkraft nach (STEIF: wie weit sie die Neigung des Kopfs mitmacht) und
bleibt vor Kopf, Nacken und Ruecken (KOERPER). In den Clips des Menues (menue._clip setzt fig.zopf_t) schwingt sie als gedaempftes Pendel nach;
am Ende jedes Clips laeuft die Schwingung aus, damit alle Clips wieder in Bild 1 des Idle enden. Sheets und Messung stellen sie ohne Schwung."""
import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector

N = 10
STEIF = (1.0, 0.62, 0.34, 0.15, 0.05)
# Rueckseite des Koerpers in der Ruhehaltung: (Knochen, Punkt auf der Mittellinie, Abstand der Haut nach hinten)
KOERPER = (('hips', 0.93, 0.120), ('hips', 1.03, 0.108), ('spine', 1.13, 0.088), ('chest', 1.24, 0.094), ('chest', 1.36, 0.096), ('neck', 1.455, 0.066), ('neck', 1.53, 0.062))
LUFT = 0.006
TAKT = (15.0, 8.0)              # Eigenfrequenz (1/s) am Ring und an der Spitze
DAEMPFUNG = 0.42
SCHWER = 9.81


def _st(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def binden(ob, skelett, linie, frei, F):
    """Knochen zopf1 .. zopfN laengs der Mittellinie, Gewichte nach der Laenge. frei: je Punkt, ob er hinter dem Ring liegt."""
    weg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(linie, axis=0), axis=1))])
    s = np.linspace(0, weg[-1], N + 1)
    j = [Vector([float(np.interp(x, weg, linie[:, i])) for i in range(3)]) for x in s]
    F.knochen_dazu(skelett, [('zopf%d' % (k + 1), 'head' if k == 0 else 'zopf%d' % k, j[k], j[k + 1]) for k in range(N)])
    co, _ = F.punkte(ob)
    u = np.zeros(len(co))
    ix = np.nonzero(frei)[0]
    for a in range(0, len(ix), 4000):
        i = ix[a:a + 4000]
        u[i] = weg[np.linalg.norm(co[i][:, None] - linie[None], axis=2).argmin(axis=1)]
    u = u / s[1] - 0.5
    gruppen = [ob.vertex_groups.new(name=n) for n in ['head'] + ['zopf%d' % (k + 1) for k in range(N)]]
    for i, x in enumerate(u):
        if not frei[i]:
            gruppen[0].add([i], 1.0, 'REPLACE')
            continue
        x = min(max(x, 0.0), N - 1.0)
        k = min(int(x), N - 2)
        gruppen[k + 1].add([i], 1 - (x - k), 'REPLACE')
        if x > k:
            gruppen[k + 2].add([i], x - k, 'REPLACE')


def _halb(k):
    """Halbe Dicke des Schweifs am Gelenk k."""
    import lamia_fein
    z = lamia_fein.ZOPF or lamia_fein.ZOPF_HOCH
    return float(np.interp(k / N, (0, 0.05, 0.28, 0.65, 1.0), (z['ring'], z['ring'] * 1.1, z['tief'], z['tief'] * 0.86, z['tief'] * 0.25)))


def _wegschieben(q, k, ruecken):
    """Hinter Nacken und Ruecken bleiben: naechste Stelle der Mittellinie, dort nach hinten bis zum noetigen Abstand."""
    best = None
    for (a, ba, ra), (b, bb, rb) in zip(ruecken, ruecken[1:]):
        t = min(1.0, max(0.0, (q - a).dot(b - a) / (b - a).length_squared))
        m = a.lerp(b, t)
        d = (q - m).length
        if best is None or d < best[0]:
            best = (d, m, ba.lerp(bb, t).normalized(), ra + (rb - ra) * t)
    _, m, hinten, r = best
    fehlt = r + _halb(k) + LUFT - (q - m).dot(hinten)
    quer = (q - m) - hinten * (q - m).dot(hinten)
    return q + hinten * min(0.25, fehlt) * (1 - _st(0.17, 0.24, quer.length)) if fehlt > 0 else q


def stellen(fig, p):
    sk = fig.sk
    if 'zopf1' not in sk.pose.bones:
        return
    if not hasattr(fig, 'zopf_j'):
        b = sk.data.bones
        fig.zopf_j = [b['zopf%d' % (k + 1)].head_local.copy() for k in range(N)] + [b['zopf%d' % N].tail_local.copy()]
        # die Skelettlage kann verschoben sein (lamia.VERSATZ): KOERPER ist auf den Knochen hips bezogen
        fig.zopf_null = b['chest'].head_local - Vector((0.0, -0.006, 1.210))
    bpy.context.view_layer.update()
    j = fig.zopf_j
    m = {n: sk.pose.bones[n].matrix @ sk.data.bones[n].matrix_local.inverted() for n in ('head', 'neck', 'chest', 'spine', 'hips')}
    ruecken = []
    for n, z, r in KOERPER:
        ruecken.append((m[n] @ (Vector((0.0, 0.0, z)) + fig.zopf_null), m[n].to_quaternion() @ Vector((0.0, 1.0, 0.0)), r))
    kopf = m['head'].to_quaternion()
    hinten = kopf @ Vector((0.0, 1.0, 0.0))
    if math.hypot(hinten.x, hinten.y) < 0.35:               # Kopf fast senkrecht: die Brust gibt die Richtung vor
        hinten = m['chest'].to_quaternion() @ Vector((0.0, 1.0, 0.0))
    dreh = Quaternion((0.0, 0.0, 1.0), math.atan2(-hinten.x, hinten.y))
    rueckenlage = _st(-0.35, -0.75, ruecken[3][1].z) if ruecken[3][1].z < -0.35 else 0.0       # auf dem Ruecken liegend folgt er dem Koerper
    brust = m['chest'].to_quaternion()
    glied = [(j[k + 1] - j[k]) for k in range(N)]
    ort = m['head'] @ j[0]
    ziel = []
    for k, d in enumerate(glied):
        s = STEIF[k] if k < len(STEIF) else 0.0
        haengt = (dreh @ d).lerp(brust @ d, rueckenlage)
        ziel.append(((kopf @ d) * s + haengt * (1 - s)).normalized())
    ziel = _schwung(fig, ort, ziel)
    g_vor = kopf
    for k, d in enumerate(glied):
        neu = ort + ziel[k] * d.length
        if k > 0:
            for _ in range(3):
                neu = ort + (_wegschieben(neu, k + 1, ruecken) - ort).normalized() * d.length
        r = (neu - ort).normalized()
        getragen = kopf @ d
        g = getragen.rotation_difference(r) @ kopf
        ru = fig.ruhe['zopf%d' % (k + 1)]
        sk.pose.bones['zopf%d' % (k + 1)].rotation_quaternion = ru.inverted() @ g_vor.inverted() @ g @ ru
        g_vor, ort = g, neu
    bpy.context.view_layer.update()


def _schwung(fig, ort, ziel):
    """Pendel je Glied; fig.zopf_t = (Zeit, Dauer, Schritt) nur beim Backen der Clips."""
    zeit = getattr(fig, 'zopf_t', None)
    if zeit is None:
        return ziel
    t, dauer, dt = zeit
    if t <= 0.0:
        fig.zopf_stand = {0: (t, [ort.copy()] * 3, [z.copy() for z in ziel], [Vector() for _ in ziel])}
        return ziel
    alt = fig.zopf_stand
    letzte = max((k for k in alt if alt[k][0] < t - 1e-6), key=lambda k: alt[k][0])        # _legen kann je Bild mehrfach laufen
    _, orte, lage, tempo = alt[letzte]
    orte = [orte[1], orte[2], ort.copy()]
    b = (orte[2] - orte[1] * 2 + orte[0]) / (dt * dt)
    if b.length > 9.0:
        b = b * (9.0 / b.length)
    aus = _st(dauer - 0.75, dauer - 0.04, t)                # am Ende steht alles wieder in der Ruhe
    neu_l, neu_t = [], []
    for k, z in enumerate(ziel):
        u = (k + 0.5) / N
        w = TAKT[0] + (TAKT[1] - TAKT[0]) * u
        frei = _st(0.0, 0.45, u)
        soll = (z * SCHWER - b * 0.55 * frei * (1 - aus)).normalized()
        l, v = lage[k].copy(), tempo[k].copy()
        for _ in range(4):
            h = dt / 4
            v += ((soll - l) * w * w - v * 2 * DAEMPFUNG * w) * h
            l += v * h
        l = l.lerp(z, aus).normalized()
        neu_l.append(l)
        neu_t.append(v * (1 - aus))
    fig.zopf_stand = {letzte: alt[letzte], letzte + 1: (t, orte, neu_l, neu_t)}
    return neu_l


def messen(fig, clips, log, fps, schritt=3):
    """Je Clip: tiefste Stelle des Schweifs im Koerper (Netz, ohne Haar) und groesster Knick zwischen zwei Gliedern."""
    from mathutils.bvhtree import BVHTree
    haar, koerper = fig.objekte['Haar_zopf'], fig.koerper
    namen = [g.name for g in haar.vertex_groups]
    wer = np.array([max(((g.weight, namen[g.group]) for g in v.groups), default=(0, 'head'))[1] for v in haar.data.vertices])
    ix = np.nonzero([w.startswith('zopf') and w != 'zopf1' for w in wer])[0][::9]
    kn = [g.name for g in koerper.vertex_groups]
    kw = np.array([kn[max(v.groups, key=lambda g: g.weight).group] for v in koerper.data.vertices])
    koerper.data.calc_loop_triangles()
    dr = np.empty(len(koerper.data.loop_triangles) * 3, dtype=np.int64)
    koerper.data.loop_triangles.foreach_get('vertices', dr)
    dr = dr.reshape(-1, 3)
    for name, fn, dauer in clips:
        tiefste, knick = (0.0, 0.0, ''), (0.0, 0.0)
        for i in range(0, int(round(dauer * fps)) + 1):
            fig.zopf_t = (i / fps, dauer, 1 / fps)
            p = fn(fig, i / fps, dauer)
            p.passen = False
            fig.setzen(p)
            pb = fig.sk.pose.bones
            r = [(pb['zopf%d' % (k + 1)].matrix.to_quaternion() @ Vector((0, 1, 0))) for k in range(N)]
            w = max(math.degrees(a.angle(b)) for a, b in zip(r, r[1:]))
            knick = max(knick, (w, i / fps))
            if i % schritt:
                continue
            pk, kk = fig._netz(haar)[ix], fig._netz(koerper)
            lo, hi = pk.min(0) - 0.05, pk.max(0) + 0.05
            nah = ((kk > lo) & (kk < hi)).all(1)
            d = dr[nah[dr].all(1)]
            if not len(d):
                continue
            b = BVHTree.FromPolygons(kk[d].reshape(-1, 3).tolist(), np.arange(len(d) * 3).reshape(-1, 3).tolist(), all_triangles=True)
            for q in pk:
                o, n, nr, weg = b.find_nearest(Vector(q), 0.08)
                if o is not None and (Vector(q) - o).dot(n) < 0 and -weg < tiefste[0]:
                    tiefste = (-weg, i / fps, kw[d[nr][0]])
        fig.zopf_t = None
        log('  Zopf in %s: %s; groesster Knick %.0f Grad bei %.2f s' % (
            name, 'frei' if tiefste[0] > -0.004 else '%.0f mm tief bei %.2f s in %s' % (-1000 * tiefste[0], tiefste[1], tiefste[2]), *knick))
