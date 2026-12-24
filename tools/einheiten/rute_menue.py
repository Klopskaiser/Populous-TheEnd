# -*- coding: utf-8 -*-
"""Ruten der Werwoelfin und der Fuchsmagierin im Kampagnenmenue (seit 2026-12-23).

Nutzervorgabe 2026-12-23: Die Ruten sahen aus wie Wuerste, die aus dem Steiss kommen; vor allem Lage und
Bewegung muessen natuerlich sein, dauernd bewegen muessen sie sich nicht.

Bau: Die Rute setzt am Ende des Kreuzbeins an (nicht mehr auf Taillenhoehe), beginnt duenn, haengt von dort
hinter den Laeufen herab und ist unterhalb der Mitte am vollsten. Das erste Stueck gehoert zum Rumpf
(ansatz()), damit sie aus dem Ruecken waechst; der Rest ist ein eigenes Netz mit langem Fell an acht
Knochen (tail1 .. tail8). Nur fuer das Menue: Die Sheets behalten Rute und Knochen aus wolf_wild.py und
fuchs.py. einheit_bauen.figur_bauen() schaltet das mit einschalten() um.

Bewegung (haltung()): Die Schwerkraft gibt die Lage vor, die Huefte nimmt nur die Wurzel mit. Jedes Glied
folgt spaeter als das vorige, und die Spitze bleibt zurueck, wenn sich das Becken verschiebt. Stellgroessen:
    rute_hoch   ganze Rute nach hinten hoch (Grad, 0 = haengt, 90 = waagerecht)
    rute_bogen  dasselbe, aber zur Spitze hin zunehmend (die Spitze biegt sich auf)
    rute_seit   zur Seite (Grad, + = ihre linke), zur Spitze hin zunehmend
    rute_wedel  schnelles Schuetteln, laeuft als Peitsche durch
"""
import math

import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Quaternion, Vector

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
E = None
AN = None                   # FORM der Figur, die gerade fuers Menue gebaut wird
GLIEDER = 8
FREI = 0.09                 # bis hierher (Anteil der Laenge) steckt sie im Ansatz am Rumpf

# mitte: (y, z) von der Wurzel zur Spitze, dick: (Anteil der Laenge, Radius ohne Fell)
FORM = {
    'werwoelfin_wild': dict(
        mitte=[(0.092, 0.972), (0.140, 0.945), (0.178, 0.885), (0.200, 0.800), (0.212, 0.700), (0.218, 0.590), (0.226, 0.480),
               (0.246, 0.385), (0.276, 0.315)],
        dick=[(0.0, 0.034), (0.10, 0.029), (0.25, 0.034), (0.45, 0.046), (0.62, 0.050), (0.78, 0.042), (0.91, 0.024), (1.0, 0.004)],
        haar=[(0.0, 0.24), (0.10, 0.34), (0.30, 0.66), (0.55, 0.90), (1.0, 0.95)]),
    'fuchsmagierin_natur': dict(
        mitte=[(0.092, 0.972), (0.152, 0.950), (0.208, 0.900), (0.244, 0.825), (0.264, 0.730), (0.273, 0.620), (0.276, 0.505),
               (0.290, 0.395), (0.326, 0.305)],
        dick=[(0.0, 0.032), (0.10, 0.029), (0.24, 0.041), (0.42, 0.065), (0.60, 0.078), (0.76, 0.070), (0.90, 0.040), (1.0, 0.004)],
        haar=[(0.0, 0.24), (0.10, 0.40), (0.28, 0.78), (0.50, 0.98), (1.0, 1.0)]),
}


def einschalten(einheit, umgebung):
    global AN, E
    AN, E = FORM[einheit], umgebung
    m = [V((0, y, z)) for y, z in AN['mitte']]
    p = [m[0] * 2 - m[1]] + m + [m[-1] * 2 - m[-2]]
    dicht = []
    for i in range(1, len(p) - 2):                      # Catmull-Rom, danach gleichmaessig nach der Laenge
        a, b, c, d = p[i - 1:i + 3]
        for k in range(40):
            t = k / 40
            dicht.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2)
    dicht.append(m[-1])
    weg = [0.0]
    for a, b in zip(dicht, dicht[1:]):
        weg.append(weg[-1] + (b - a).length)
    AN['linie'] = np.array(dicht)
    AN['weg'] = np.array(weg) / weg[-1]
    AN['lang'] = weg[-1]


def ort(u):
    return V([float(np.interp(u, AN['weg'], AN['linie'][:, j])) for j in range(3)])


def richtung(u):
    return (ort(min(1.0, u + 0.01)) - ort(max(0.0, u - 0.01))).normalized()


def _weich(tafel, u):
    """Tafel weich ablesen (gleitendes Mittel, damit keine Knicke im Umriss stehen)."""
    a, b = zip(*tafel)
    return sum(np.interp(np.clip(u + d, 0, 1), a, b) for d in (-0.05, -0.025, 0, 0.025, 0.05)) / 5


def dicke(u):
    return _weich(AN['dick'], u) * (1.0 if u < 0.95 else math.sqrt(max(0.0, (1.0 - u) / 0.05)))


def abschnitte():
    """(Anfang, Ende) der Knochen als Anteil der Laenge."""
    g = [FREI * 0.6 + (1.0 - FREI * 0.6) * i / GLIEDER for i in range(GLIEDER + 1)]
    return list(zip(g, g[1:]))


# =============================================================================
# Netz und Knochen
# =============================================================================

def ansatz(bm):
    """Rumpfteil: das Kreuzbein laeuft in die Rutenwurzel aus (vor dem Verschmelzen)."""
    w = ort(0.0)
    E.glied(bm, [w + V((0, -0.050, 0.085)), w + V((0, -0.022, 0.040)), ort(0.02), ort(FREI * 0.7), ort(FREI * 1.25)],
            [(0.040, 0.026), (0.046, 0.032), (0.042, 0.037), (0.033, 0.033), (0.024, 0.024)], X, seg=16)


def knochen(skelett):
    """Ersetzt tail1 .. tail4 durch acht Glieder laengs der Mittellinie."""
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    eb = skelett.data.edit_bones
    for b in [b for b in eb if b.name.startswith('tail')]:
        eb.remove(b)
    vor = eb['hips']
    for i, (a, b) in enumerate(abschnitte()):
        k = eb.new('tail%d' % (i + 1))
        k.head, k.tail, k.roll = ort(a), ort(b), 0.0
        k.parent = vor
        k.use_connect = i > 0
        vor = k
    bpy.ops.object.mode_set(mode='OBJECT')


def namen():
    return ['tail%d' % (i + 1) for i in range(GLIEDER)]


def netz(farben):
    """farben(u, oben, fein) -> rgb je Punkt; u = Lage laengs, oben = 1 auf der Rueckenseite."""
    from wolf_wild import rauschen, faerben, st, _hell
    ringe, seg = 120, 40
    us = [FREI * 0.55 + (1.0 - FREI * 0.55) * i / (ringe - 1) for i in range(ringe)]
    w = 2 * np.pi * np.arange(seg) / seg
    kx, ky = np.cos(w), np.sin(w)
    bm = bmesh.new()
    reihen, lage, oben, fein = [], [], [], []
    for u in us:
        c, t, r = ort(u), richtung(u), dicke(u)
        q = X.cross(t).normalized()                     # Rueckenseite
        z = np.full(seg, u * AN['lang'])
        # Zotteln: Straehnen laengs der Rute, die nach aussen wachsen und an ihrer Spitze abfallen
        reihe = rauschen(kx * 3.1 + 9, ky * 3.1 + 9, z * 0, 71)
        saege = np.mod(z * 13.0 + reihe * 2.2, 1.0)
        zottel = (saege - 0.5) * st(1.0, 0.86, saege)
        f = 0.6 * rauschen(kx * 8, ky * 8, z * 14, 61) + 0.6 * rauschen(kx * 3.5, ky * 3.5, z * 8, 62)
        voll = float(st(0.12, 0.40, u))
        rr = r * (1.0 + voll * (0.20 * zottel + 0.10 * f))
        # unten laenger behaart als am Ruecken
        quer = rr * (1.0 + 0.10 * voll * np.clip(-ky, 0, 1))
        reihen.append([bm.verts.new(c + X * float(a * b) + q * float(d * e)) for a, b, d, e in zip(rr, kx, quer, ky)])
        lage.append(np.full(seg, u))
        oben.append(ky)
        fein.append(f)
    for a, b in zip(reihen, reihen[1:]):
        for j in range(seg):
            k = (j + 1) % seg
            bm.faces.new((a[j], a[k], b[k], b[j]))
    spitze = bm.verts.new(ort(1.0))
    for j in range(seg):
        bm.faces.new((reihen[-1][j], reihen[-1][(j + 1) % seg], spitze))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = E.objekt('Rute', bm, ['fx_pelz'])
    lage, oben, fein = (np.append(np.concatenate(a), e) for a, e in ((lage, 1.0), (oben, 0.0), (fein, 0.0)))
    if len(ob.data.vertices) != len(lage):
        raise RuntimeError('Rute: %d Punkte statt %d' % (len(ob.data.vertices), len(lage)))
    c = farben(lage, oben, fein)
    c = c * (1.0 + 0.28 * fein * _hell(c))[:, None]
    haar = _weich(AN['haar'], lage) * (1.0 + 0.16 * fein)
    faerben(ob, c, np.clip(haar, 0.05, 1.0))
    E.log('  Rute: %d Punkte, %.2f m lang' % (len(lage), AN['lang']))
    return ob, lage


def gewichte(ob, lage, skelett):
    """Jeder Punkt haengt an den zwei Gliedern, zwischen deren Mitten er liegt; die Wurzel an der Huefte."""
    g = {n: ob.vertex_groups.new(name=n) for n in ['hips'] + namen()}
    folge = [FREI * 0.7] + [(a + b) / 2 for a, b in abschnitte()]
    wer = ['hips'] + namen()
    for i, u in enumerate(lage):
        x = float(np.interp(u, folge, range(len(folge))))
        k = min(int(x), len(folge) - 2)
        r = x - k
        for n, a in ((wer[k], 1 - r), (wer[k + 1], r)):
            if a > 0.001:
                g[n].add([i], a, 'REPLACE')
    E._binden(ob, skelett)


def wolf_farben(u, oben, fein):
    """Wie der Wolf: Ruecken der Rute dunkel mit silbernen Grannen, Unterseite braungrau, Spitze schwarz."""
    from wolf_wild import st, mische, lin
    t = {k: lin('ww_' + k) for k in ('schwarz', 'dunkel', 'grau', 'silber', 'braun', 'sand')}
    c = mische(np.tile(t['grau'], (len(u), 1)), t['braun'], 0.55 * st(0.3, -0.6, oben))
    c = mische(c, t['sand'], 0.22 * st(-0.1, -0.9, oben) * st(0.2, 0.4, u) * st(-0.6, 0.7, fein))
    c = mische(c, t['dunkel'], 0.85 * st(-0.15, 0.65, oben + 0.35 * fein))
    c = mische(c, t['dunkel'], 0.7 * st(0.16, 0.04, u))
    c = mische(c, t['silber'], 0.30 * st(-0.1, 0.8, oben) * st(-0.1, 0.9, fein))
    return mische(c, t['schwarz'], 0.92 * st(0.76, 0.90, u + 0.05 * fein))


def fuchs_farben(u, oben, fein):
    """Rot, am Ruecken dunkler gestichelt, unten golden, vor der cremeweissen Spitze ein dunkler Hauch."""
    from wolf_wild import st, mische, lin
    c = np.tile(lin('fn_rot'), (len(u), 1))
    c = mische(c, lin('fn_gold'), 0.55 * st(0.2, -0.7, oben) * st(-0.8, 0.6, fein))
    c = mische(c, lin('fn_tief'), 0.55 * st(-0.2, 0.7, oben) * st(-0.6, 0.8, fein))
    c = mische(c, lin('fn_dunkel'), 0.42 * st(0.45, 0.66, u) * st(0.80, 0.70, u) * st(-0.6, 0.8, fein))
    return mische(c, lin('fn_creme'), st(0.70, 0.79, u + 0.06 * fein))


def bauen(farben, skelett):
    ob, lage = netz(farben)
    gewichte(ob, lage, skelett)
    return ob


def rock_anpassen(F):
    """Fuchsmagierin: Der Rock ist hinten geschlossen, nur an der Wurzel ein Loch (vorher ein Schlitz bis
    zum Saum), und faellt unter der Rute flacher."""
    F.RUTE = [(*ort(u)[1:], dicke(u)) for u in (0.0, 0.08, 0.17, 0.30, 0.45, 0.60, 0.80, 1.0)]
    F.SCHLITZ, F.LOCH_PLUS = 0.0, 0.020
    alt = F.falte

    def falte(phi, t):
        a = (phi - math.pi / 2 + math.pi) % (2 * math.pi) - math.pi
        return alt(phi, t) * (1.0 - 0.17 * t * math.exp(-(a / 0.45) ** 2))
    F.falte = falte


# =============================================================================
# Haltung
# =============================================================================

NACHLAUF = 0.075            # Sekunden, die jedes Glied dem vorigen nachhinkt
RUHIG = 1.0                 # in den letzten Sekunden eines Clips laeuft der Nachlauf aus (gleiche Haltung am Ende)


def haltung(fig, p, stell, t, dauer):
    """Stellt alle Glieder. stell(zeit) -> Stellgroessen (rute_*, x, becken_dreh) zu einem Zeitpunkt."""
    q = lambda achse, grad: Quaternion(achse, math.radians(grad))
    huefte = fig.G(p, 'hips')
    jetzt = stell(t)
    ein = max(0.0, min(1.0, t / RUHIG, (dauer - t) / RUHIG))
    ein = ein * ein * (3 - 2 * ein)
    n = GLIEDER
    for i in range(n):
        u = i / (n - 1)
        k = stell(max(0.0, t - NACHLAUF * i * ein))
        schnell = stell(max(0.0, t - 0.030 * i * ein))
        hoch = k['rute_hoch'] * min(1.0, 0.45 + 0.35 * i) + k['rute_bogen'] * u ** 1.4
        zug = math.degrees(math.atan2(k['x'] - jetzt['x'], 0.24)) * u      # bleibt hinter dem Becken zurueck
        seit = (k['rute_seit'] * (0.22 + 0.78 * u) + zug + schnell['rute_wedel'] * (0.25 + 0.75 * u))
        b = fig.sk.data.bones['tail%d' % (i + 1)]
        heben = q(X, hoch)
        d = heben @ (b.tail_local - b.head_local).normalized()
        frei = q(Z, k['becken_dreh'])                                       # die Schwerkraft zieht sie herab
        g = frei.slerp(huefte, (0.75, 0.45, 0.20, 0.08)[i] if i < 4 else 0.0)
        p.W[b.name] = g @ Quaternion(d.cross(X).normalized(), math.radians(seit)) @ heben


def messen(figur, clips, log, schritt=6, fps=24):
    """Steckt die Rute in den Laeufen, im Rock oder im Boden? Je Clip die tiefste Stelle."""
    from mathutils.bvhtree import BVHTree
    koerper = figur.koerper
    gruppen = [g.name for g in koerper.vertex_groups]
    wer = [gruppen[max(v.groups, key=lambda a: a.weight).group] if v.groups else '' for v in koerper.data.vertices]
    nr = np.array([int(n[4:]) if n.startswith('tail') else 0 for n in wer])
    probe = np.nonzero(nr >= 3)[0][::3]
    fest = [tuple(f.vertices) for f in koerper.data.polygons if all(nr[v] == 0 for v in f.vertices)]
    stoff = [o for n, o in figur.objekte.items() if n.startswith('Robe_Rock')]
    for name, fn, dauer in clips:
        tief, unten = {}, (9.0, 0.0)
        for i in range(0, int(round(dauer * fps)) + 1, schritt):
            p = fn(figur, i / fps, dauer)
            p.passen = False
            figur.setzen(p)
            netz_ = figur._netz(koerper)
            pk = netz_[probe]
            if pk[:, 2].min() < unten[0]:
                unten = (float(pk[:, 2].min()), i / fps)
            ziele = [('Koerper', BVHTree.FromPolygons(netz_.tolist(), fest))]
            ziele += [('Rock', BVHTree.FromPolygons(figur._netz(o).tolist(), [tuple(f.vertices) for f in o.data.polygons])) for o in stoff]
            achse = figur.lage('hips').translation
            for teil, b in ziele:
                for q in pk:
                    v = Vector(q)
                    co, no, _, weg = b.find_nearest(v, 0.10)
                    if co is None:
                        continue
                    if teil == 'Rock':          # duenne Schale: innen ist, was naeher an der Koerperachse liegt
                        innen = (v.xy - achse.xy).length < (co.xy - achse.xy).length and weg > 0.004
                    else:
                        innen = (v - co).dot(no) < 0
                    if innen and weg > tief.get(teil, (0,))[0]:
                        tief[teil] = (weg, i / fps, tuple(round(c, 2) for c in co))
        log('  Rute in %s: tiefster Punkt %.3f m bei %.2f s; %s' % (name, unten[0], unten[1], '; '.join(
            '%s %.0f mm bei %.2f s %s' % (n, d[0] * 1000, d[1], d[2]) for n, d in tief.items()) or 'frei'))
