# -*- coding: utf-8 -*-
"""Beine und Pfoten nach Vorlagenbild (2026-12-23) fuer die realistischeren Schamaninnen.

Kraeftiger Oberschenkel, der zum Knie hin schmal wird; der Unterschenkel laeuft schraeg nach hinten
zum Sprunggelenk, das als Ecke (Fersenbein mit Sehne) nach hinten steht; der Mittelfuss ist in der
Mitte schmal und wird zur Pfote hin breit; grosse Pfote mit vier getrennten, hohen Zehen und langen
gebogenen Krallen. Fellzotteln hinten am Schenkel, innen am Knie, am Sprunggelenk und hinten am
Mittelfuss.

Hueft- und Kniegelenk sowie der Ballen liegen wie bei der Werwoelfin (wolf.py), nur das Sprunggelenk
sitzt weiter hinten. Wer diese Beine nimmt, uebergibt bein() an wolf.rumpf_bauen(), ruft nach
wolf.skelett_bauen() gelenke_setzen() auf und gibt HOCKE an bewegung.Figur weiter."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import wolf

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
V = wolf.V

HOCKE = V(0.118, 0.140, 0.372)          # Sprunggelenk (wolf.HOCKE: y 0,098, z 0,385)


def gelenke(s):
    return wolf.sp(wolf.HUEFTE, s), wolf.sp(wolf.KNIE, s), wolf.sp(HOCKE, s), wolf.fuss_lage(s)[0](*wolf.BALLEN)


def gelenke_setzen(skelett):
    """Sprunggelenk im fertigen Skelett versetzen."""
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    eb = skelett.data.edit_bones
    for s, e in ((1, '.L'), (-1, '.R')):
        eb['shin' + e].tail = wolf.sp(HOCKE, s)
        eb['foot' + e].head = wolf.sp(HOCKE, s)
    bpy.ops.object.mode_set(mode='OBJECT')


FELL_ORTE = ('schenkel', 'wade', 'ferse', 'lauf')


def bein(bm, s, zotteln=1.0, schlank=None, fell=FELL_ORTE):
    """Ein Bein als Rohteile (vor dem Verschmelzen). zotteln: Laenge der Fellzacken, fell: wo sie stehen
    (unter einem Rock keine am Schenkel). schlank: [(Lage, Faktor)] fuer die Dicke um die Beinachse,
    Lage 0 = Huefte, 1 = Knie, 2 = Sprunggelenk, 3 = Ballen."""
    vorher = len(bm.verts)
    _bein_teile(bm, s, zotteln, fell)
    if schlank:
        achse = gelenke(s)
        bm.verts.ensure_lookup_table()
        for v in bm.verts[vorher:]:
            nah = None
            for i, (a, b) in enumerate(zip(achse, achse[1:])):
                t = min(1.0, max(0.0, (v.co - a).dot(b - a) / (b - a).length_squared))
                p = a.lerp(b, t)
                if nah is None or (v.co - p).length < nah[0]:
                    nah = ((v.co - p).length, i + t, p)
            v.co = nah[2] + (v.co - nah[2]) * wolf.E.tabelle(schlank, nah[1])[0]


def _bein_teile(bm, s, zotteln, fell):
    E = wolf.E
    hu, kn, kc, ba = gelenke(s)
    aus = X * s
    mf = (ba - kc).normalized()
    vorn = (-Y - mf * (-Y).dot(mf)).normalized()                    # Vorderseite des Mittelfusses
    E.glied(bm,
            [hu.lerp(kn, -0.22) - aus * 0.022, hu.lerp(kn, -0.02) - aus * 0.004, hu.lerp(kn, 0.20), hu.lerp(kn, 0.48), hu.lerp(kn, 0.76), kn + V(0, -0.002, 0),
             kn.lerp(kc, 0.24) + V(0, 0.004, 0), kn.lerp(kc, 0.55), kn.lerp(kc, 0.82), kc,
             kc.lerp(ba, 0.25), kc.lerp(ba, 0.52), kc.lerp(ba, 0.78), ba, ba + mf * 0.02],
            [(0.052, 0.066), (0.088, 0.102), (0.102, 0.122), (0.095, 0.112), (0.069, 0.080), (0.052, 0.057),
             (0.052, 0.062), (0.041, 0.046), (0.033, 0.035), (0.035, 0.040),
             (0.034, 0.038), (0.034, 0.033), (0.047, 0.033), (0.064, 0.038), (0.064, 0.036)], Y)
    am_schenkel = Matrix.Rotation(math.radians(-13), 3, 'X')
    am_schien = Matrix.Rotation(math.atan2(kc.y - kn.y, kn.z - kc.z), 3, 'X')
    # Oberschenkel: Strecker vorn, aussen und innen (Tropfen ueber dem Knie), Beuger, Gesaess
    E.kugel(bm, hu.lerp(kn, 0.46) + V(0.008 * s, -0.058, 0), (0.070, 0.056, 0.138), am_schenkel)
    E.kugel(bm, hu.lerp(kn, 0.38) + V(0.044 * s, -0.012, 0), (0.054, 0.080, 0.150), am_schenkel)
    E.kugel(bm, hu.lerp(kn, 0.72) + V(0.030 * s, -0.034, 0), (0.036, 0.040, 0.070), am_schenkel)
    E.kugel(bm, hu.lerp(kn, 0.76) + V(-0.028 * s, -0.034, 0), (0.034, 0.038, 0.062), am_schenkel)
    E.kugel(bm, hu.lerp(kn, 0.44) + V(0.014 * s, 0.072, 0), (0.068, 0.056, 0.130), am_schenkel)
    E.kugel(bm, V(0.084 * s, 0.078, 0.912), (0.096, 0.088, 0.092))
    # Knie: Scheibe und Sehne darunter
    E.kugel(bm, kn + V(0, -0.046, 0.006), (0.034, 0.026, 0.038))
    E.glied(bm, [kn + V(0, -0.050, -0.020), kn + V(0, -0.026, -0.070)], [(0.020, 0.018), (0.013, 0.013)], Y, seg=10)
    # Wade: zwei Koepfe dicht am Knie, dann die Sehne zum Fersenbein
    E.kugel(bm, kn.lerp(kc, 0.24) + V(0.018 * s, 0.040, 0.016), (0.036, 0.044, 0.078), am_schien)
    E.kugel(bm, kn.lerp(kc, 0.27) + V(-0.018 * s, 0.038, 0.014), (0.034, 0.040, 0.072), am_schien)
    ferse = kc + V(0, 0.046, 0.026)
    E.glied(bm, [kn.lerp(kc, 0.40) + V(0, 0.052, 0.018), kn.lerp(kc, 0.72) + V(0, 0.045, 0.022), ferse],
            [(0.022, 0.020), (0.0145, 0.0145), (0.018, 0.018)], Y, seg=10)
    # Fersenbein: steht als Ecke nach hinten oben
    E.glied(bm, [kc + V(0, 0.004, -0.004), ferse], [(0.029, 0.032), (0.024, 0.024)], Z, seg=12)
    E.kugel(bm, ferse, (0.025, 0.024, 0.026))
    for q in (1, -1):                                               # Knoechel
        E.kugel(bm, kc + aus * 0.030 * q + V(0, -0.004, 0.004), (0.015, 0.021, 0.021))
    # Mittelfuss: hinten die Beugesehne, vorn vier Strecksehnen zu den Zehen
    E.glied(bm, [ferse - Z * 0.010, kc.lerp(ba, 0.32) - vorn * 0.034, kc.lerp(ba, 0.68) - vorn * 0.026],
            [(0.020, 0.020), (0.016, 0.014), (0.018, 0.012)], Y, seg=10)
    for q in (-0.036, -0.013, 0.013, 0.036):
        E.glied(bm, [kc.lerp(ba, 0.42) + vorn * 0.026 + aus * q * 0.55, kc.lerp(ba, 0.75) + vorn * 0.031 + aus * q * 0.95,
                     ba + vorn * 0.038 + aus * q * 1.25], [(0.0085, 0.010), (0.0095, 0.011), (0.0105, 0.012)], Y, seg=8)
    if zotteln <= 0:
        return

    def zotte(fuss, richtung, lang, r, ref=X):
        wolf.buschel(bm, fuss, fuss + richtung.normalized() * lang * 1.35 * zotteln, r, flach=0.7, ref=ref, seg=8)

    # hinten am Oberschenkel, zum Knie hin laenger, zwei versetzte Reihen
    for i, t in enumerate((0.34, 0.48, 0.62, 0.76, 0.88) if 'schenkel' in fell else ()):
        tiefe = (0.112, 0.112, 0.100, 0.080, 0.062)[i]
        for q in (0.040, -0.006, -0.048):
            v = 0.05 * (q == -0.006)
            zotte(hu.lerp(kn, t + v) + V(q * s * (1 - 0.35 * t), tiefe - abs(q) * 0.45, 0), V(q * s * 0.5, 0.42, -1), 0.074 + 0.006 * i, 0.021)
    # Innenseite ueber dem Knie
    for t, y in ((0.60, 0.010), (0.72, 0.030), (0.84, 0.008), (0.90, 0.036)) if 'schenkel' in fell else ():
        zotte(hu.lerp(kn, t) + V(-0.058 * s * (1.25 - 0.45 * t), y, 0), V(-0.38 * s, 0.30, -1), 0.070, 0.019, Y)
    # Wade hinten
    for t, q in ((0.30, 0.016), (0.36, -0.018), (0.50, 0.0)) if 'wade' in fell else ():
        zotte(kn.lerp(kc, t) + V(q * s, 0.072, 0.014), V(q * s, 0.40, -1), 0.058, 0.017)
    # Sprunggelenk: Bueschel an der Ecke
    for q, h, l in ((0.0, 0.004, 0.058), (0.015, -0.010, 0.052), (-0.015, -0.010, 0.052), (0.0, -0.026, 0.056)) if 'ferse' in fell else ():
        zotte(ferse + V(q * s, 0.012, h), V(q * s * 6, 0.75, -1), l, 0.016)
    # hinten am Mittelfuss, auslaufend
    for i, t in enumerate((0.26, 0.42, 0.58, 0.74, 0.88) if 'lauf' in fell else ()):
        q = 0.010 * (-1) ** i
        zotte(kc.lerp(ba, t) - vorn * 0.034 + V(q * s, 0, 0), mf - vorn * 0.42, 0.054 - 0.004 * i, 0.016)


# Zehen im Fuss (x nach aussen, -y nach vorn): seitliche Lage am Grundgelenk, vorn, Weite nach vorn
ZEHEN = ((-0.057, -0.070, 0.000), (-0.0195, -0.0225, 0.026), (0.0195, 0.0225, 0.026), (0.057, 0.070, 0.000))


def pfote_bauen(s, kralle=1.0, mass=(1.0, 1.0, 1.0)):
    """Grosse Pfote: Mittelhand, vier hohe Zehen mit Knoechel, je eine lange gebogene Kralle.
    mass: Breite, Laenge ab dem Ballen, Hoehe. Rueckgabe wie wolf.pfote_bauen: Pfote, Krallen."""
    E = wolf.E
    L, dr = wolf.fuss_lage(s)
    bm, kr = bmesh.new(), bmesh.new()
    E.kugel(bm, L(0, -0.104, 0.060), (0.058, 0.050, 0.046), dr)
    E.kugel(bm, L(0, -0.138, 0.050), (0.074, 0.054, 0.050), dr)
    E.kugel(bm, L(0, -0.128, 0.018), (0.060, 0.058, 0.026), dr)                    # Hauptballen
    for x0, x1, weit in ZEHEN:
        x0, x1 = x0 * s, x1 * s
        mitte = (x0 + x1) / 2
        quer = dr @ X
        vor = V(x1 - x0, -0.105, 0).normalized()
        d = Matrix.Rotation(math.atan2(vor.x, -vor.y), 3, 'Z')
        y = -weit
        E.glied(bm, [L(x0 * 0.86, -0.122, 0.068), L(x0, -0.162 + y * 0.5, 0.080), L(mitte, -0.198 + y, 0.072), L(x1, -0.226 + y, 0.044)],
                [(0.017, 0.018), (0.0190, 0.0210), (0.0193, 0.0225), (0.0186, 0.0215)], Z, seg=14)
        E.kugel(bm, L(mitte * 0.98, -0.178 + y, 0.078), (0.0202, 0.0230, 0.0220), dr @ d)   # Knoechel
        E.kugel(bm, L(x1, -0.216 + y, 0.026), (0.0188, 0.030, 0.027), dr @ d)               # Zehenballen
        E.glied(bm, [L(x0, -0.140, 0.030), L(x1, -0.215 + y, 0.024)], [(0.018, 0.024), (0.018, 0.022)], Z, seg=12)
        p = V(x1, -0.232 + y, 0)

        def k(vorwaerts, hoch):
            return L(p.x + vor.x * vorwaerts * kralle, p.y + vor.y * vorwaerts * kralle, hoch)
        E.glied(kr, [k(-0.006, 0.040), k(0.014, 0.043), k(0.032, 0.036), k(0.047, 0.021), k(0.055, 0.003)],
                [(0.0100, 0.0125), (0.0095, 0.0120), (0.0075, 0.0095), (0.0045, 0.0060), (0.0008, 0.0008)], Z, seg=8)
    fuss = L(0, wolf.BALLEN[1], 0)
    for v in list(bm.verts) + list(kr.verts):
        p = dr.transposed() @ (v.co - fuss)
        v.co = fuss + dr @ V(p.x * mass[0], p.y * mass[1], p.z * mass[2])
    e = '.L' if s > 0 else '.R'
    ob = E.objekt('Pfote' + e, bm, ['pelz_hell'])
    wolf.netz(ob, 0.0026, 3, 0.5, 0.0006)
    for v in ob.data.vertices:
        if v.co.z < 0.0:
            v.co.z = 0.0
    ob.data.materials.clear()
    ob.data.materials.append(E.material('pelz_hell'))
    return ob, E.objekt('Krallen_Pfote' + e, kr, ['kralle'])
