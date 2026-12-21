# -*- coding: utf-8 -*-
"""Tiere der Welt (seit 2026-12-21): Hirschkuh ("Reh"), Hirsch und Affe.

Die Tiere sind neutral und tragen keine Stammesfarbe. Sie haben nur zwei Animationen,
fressen (`eat`) und laufen (`walk`), je in den acht Blickrichtungen der Einheiten. Gebaut wird
wie bei den Schamaninnen: Rumpf, Hals, Kopf, Beine und Schwanz als Schlaeuche, zu einer Haut
verschmolzen (Voxel), Gewichte aus Bone Heat; Augen, Nase und Geweih haengen starr am Kopf.

Vierbeiner passen nicht in die aufrechte Figur aus bewegung.py: sie bekommen hier eine eigene,
einfache Figur (TierFigur, nur Vorwaertskinematik). Eine Haltung ist wie dort ein Pose-Objekt
aus bewegung.P: je Knochen Drehungen um die Achsen der Ruhehaltung (X quer, Y nach hinten,
Z hoch), relativ zum Elternknochen; 'ort' verschiebt das Tier, danach steht der tiefste Punkt
auf dem Boden. Die Tiere schauen wie die Einheiten nach -Y; ihr Fusspunkt (die Mitte der
Spielzelle) liegt unter der Mitte des Rumpfs.

Hirschkuh und Hirsch sind derselbe Koerper; der Hirsch hat dazu das Geweih (eigene Sheets,
damit das Spiel beide zeigen kann). Zellen: 96 x 96 px fuer die Hirsche (der Koerper ist der
Laenge nach 1,4 m lang, die 64 px breite Zelle der Einheiten fasst nur 1,3 m), 64 x 64 px fuer
den Affen (er ist kleiner, als er breit ist).
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

import bewegung as B

E = None            # einheit_bauen (Baukasten); von dort gesetzt

ARTEN = ('reh', 'hirsch', 'affe')
ORDNER = {'reh': 'animal_deer', 'hirsch': 'animal_stag', 'affe': 'animal_monkey'}
# Der Hirsch seit 2026-12-21 in 112er-Zellen: mit Geweih passt er geworfen (fly) nicht in 96 px.
ZELLEN = {'reh': (96, 96), 'hirsch': (112, 112), 'affe': (64, 64)}
# Fusspunkt (Mitte des Tiers) so viele Bildpunkte ueber dem unteren Zellrand (Einheiten: 7). Von
# hinten gesehen reichen die Hinterhufe, die der Kamera naeher sind, 6 px tiefer.
FUSS_PX = 10.0

FARBEN = {
    'rh_fell': '#A2643A',       # Hirsch: rotbraunes Sommerfell
    'rh_hell': '#DDBB90',       # Bauch, Kehle, Innenseite
    'rh_spiegel': '#F0E8D8',    # weisser Spiegel am Hinterteil, Unterseite des Wedels
    'rh_dunkel': '#3A2A22',     # Hufe, Ohrraender, Nase
    'rh_geweih': '#C9B289',     # Geweih (hell, aber nicht nah am Tuch)
    'rh_auge': '#1A1416',
    'af_fell': '#8B6B45',       # Affe: olivbraun
    'af_hell': '#C9AA7E',       # Brust, Bauch, Innenseite der Glieder
    'af_gesicht': '#DDA28A',    # Gesicht, Ohren, Haende, Fuesse
    'af_dunkel': '#3B2C24',     # Augen
    'af_frucht': '#D9B13A',     # Frucht in der Hand beim Fressen
}
# Die Felltoene einer Haut sind Zeichnung, keine Kante (keine Linie zwischen ihnen)
OHNE_GRENZEN = {
    'reh': (('rh_fell', 'rh_hell', 'rh_spiegel'),),
    'hirsch': (('rh_fell', 'rh_hell', 'rh_spiegel'),),
    'affe': (('af_fell', 'af_hell'),),
}


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
# Die Hirsche sind von der Nase bis zum Wedel nicht um y = 0 gebaut: so weit nach hinten
# verschoben, liegt die Mitte des Koerpers ueber dem Fusspunkt der Spielzelle.
VERSATZ = {'reh': V(0, 0.14, 0), 'hirsch': V(0, 0.14, 0)}
# Grosse Entwurfsbilder (quer): Bildmitte und Breite in Metern
ENTWURF = {'reh': (V(0, 0, 0.72), 2.1), 'hirsch': (V(0, 0, 0.82), 2.4), 'affe': (V(0, 0, 0.40), 1.3)}


def sp(v, s):
    return V(v.x * s, v.y, v.z)


# =============================================================================
# Hirsch (Hirschkuh und Hirsch)
# =============================================================================

# Rumpf: Ringe quer zur Laenge (y, Mitte z, halbe Breite, halbe Hoehe)
H_RUMPF = [(-0.47, 0.75, 0.07, 0.09), (-0.42, 0.75, 0.115, 0.15), (-0.33, 0.73, 0.150, 0.195),
           (-0.15, 0.715, 0.170, 0.210), (0.08, 0.72, 0.165, 0.200), (0.28, 0.75, 0.155, 0.190),
           (0.40, 0.775, 0.130, 0.160), (0.47, 0.79, 0.085, 0.105), (0.50, 0.80, 0.030, 0.040)]
H_HALS = [(V(0, -0.30, 0.80), 0.105, 0.135), (V(0, -0.39, 0.91), 0.085, 0.105), (V(0, -0.47, 1.03), 0.070, 0.086),
          (V(0, -0.53, 1.13), 0.062, 0.074), (V(0, -0.565, 1.19), 0.058, 0.066)]
H_KOPF = [(V(0, -0.540, 1.215), 0.050, 0.055), (V(0, -0.575, 1.225), 0.062, 0.068), (V(0, -0.640, 1.215), 0.060, 0.063),
          (V(0, -0.720, 1.175), 0.046, 0.050), (V(0, -0.800, 1.135), 0.035, 0.039), (V(0, -0.858, 1.108), 0.027, 0.029),
          (V(0, -0.872, 1.100), 0.016, 0.018)]
# Beine (linke Seite): Gelenke von oben nach unten und Radien (quer, laengs)
H_VORN = [(V(0.10, -0.30, 0.86), 0.060, 0.110), (V(0.10, -0.27, 0.70), 0.052, 0.085), (V(0.098, -0.245, 0.56), 0.040, 0.055),
          (V(0.093, -0.258, 0.43), 0.028, 0.034), (V(0.090, -0.272, 0.30), 0.024, 0.030), (V(0.088, -0.278, 0.18), 0.018, 0.021),
          (V(0.088, -0.282, 0.08), 0.019, 0.023), (V(0.088, -0.300, 0.03), 0.022, 0.028), (V(0.088, -0.318, 0.006), 0.020, 0.024)]
H_HINTEN = [(V(0.095, 0.33, 0.86), 0.070, 0.130), (V(0.105, 0.30, 0.70), 0.068, 0.118), (V(0.105, 0.245, 0.56), 0.046, 0.066),
            (V(0.100, 0.320, 0.45), 0.034, 0.046), (V(0.095, 0.398, 0.34), 0.026, 0.036), (V(0.092, 0.385, 0.20), 0.019, 0.022),
            (V(0.090, 0.372, 0.08), 0.019, 0.023), (V(0.090, 0.352, 0.03), 0.022, 0.028), (V(0.090, 0.334, 0.006), 0.020, 0.024)]
H_WEDEL = [(V(0, 0.47, 0.84), 0.030, 0.026), (V(0, 0.52, 0.81), 0.034, 0.024), (V(0, 0.555, 0.76), 0.026, 0.018),
           (V(0, 0.565, 0.72), 0.010, 0.008)]
# Gelenke fuer das Skelett (linke Seite)
H_SCHULTER, H_ELLBOGEN, H_VKNIE, H_VFESSEL, H_VSPITZE = (H_VORN[0][0] + V(0, 0, -0.02), H_VORN[2][0], H_VORN[4][0],
                                                        H_VORN[6][0], H_VORN[8][0])
H_HUEFTE, H_KNIE, H_HACKE, H_HFESSEL, H_HSPITZE = (H_HINTEN[0][0] + V(0, 0, -0.02), H_HINTEN[2][0], H_HINTEN[4][0],
                                                  H_HINTEN[6][0], H_HINTEN[8][0])


def _ohr(bm, s, wurzel, spitze, breite):
    d = spitze - wurzel
    pk = [wurzel - d * 0.05, wurzel + d * 0.25, wurzel + d * 0.55, wurzel + d * 0.82, spitze]
    rr = [(0.016, breite * 0.55), (0.014, breite), (0.012, breite * 0.92), (0.010, breite * 0.6), (0.006, breite * 0.12)]
    # flach: die Breite liegt quer zur Blickrichtung (Ohrmuschel nach vorn)
    E.glied(bm, pk, rr, V(s * 0.8, -0.2, 0.0), seg=12)


def hirsch_haut():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, y, z), X, Z, rx, rz, 24, 2.0) for y, z, rx, rz in H_RUMPF])
    E.glied(bm, [p for p, a, b in H_HALS], [(a, b) for p, a, b in H_HALS], V(0, -1, 0.2), seg=18)
    E.glied(bm, [p for p, a, b in H_KOPF], [(a, b) for p, a, b in H_KOPF], Z, seg=18)
    for s in (1, -1):
        for bein in (H_VORN, H_HINTEN):
            E.glied(bm, [sp(p, s) for p, a, b in bein], [(a, b) for p, a, b in bein], Y, seg=14)
        _ohr(bm, s, V(0.036 * s, -0.560, 1.262), V(0.120 * s, -0.530, 1.372), 0.040)
        E.kugel(bm, V(0.070 * s, -0.20, 0.80), (0.075, 0.12, 0.10))         # Schulter
        E.kugel(bm, V(0.080 * s, 0.30, 0.78), (0.080, 0.14, 0.12))          # Keule
    E.glied(bm, [p for p, a, b in H_WEDEL], [(a, b) for p, a, b in H_WEDEL], Z, seg=12)
    roh = E.objekt('Koerper', bm, ['rh_fell'])
    _netz(roh, 0.0075, 6, 0.6, 0.002)
    return roh


def hirsch_ton(c):
    """0 Fell, 1 hell, 2 Spiegel, 3 dunkel (Hufe, Nase, Ohrraender)."""
    x, y, z = abs(c.x), c.y, c.z
    if z < 0.055:
        return 3
    if y > 0.44 and z > 0.60:
        return 2                                         # Spiegel und Wedel
    if y > 0.40 and z > 0.55 and x < 0.07:
        return 2
    if z > 1.30 and x > 0.08:
        return 3                                         # Ohrspitzen
    if -0.40 < y < 0.38 and 0.48 < z < 0.60 and x < 0.13:
        return 1                                         # Bauch
    if 0.40 < z < 0.62 and x < 0.075 and (y < -0.18 or y > 0.22):
        return 1                                         # Innenseite oben an den Beinen
    # Kehle: vor der Halsachse
    if y < -0.30 and 0.80 < z < 1.20:
        a, b = V(0, -0.30, 0.80), V(0, -0.565, 1.19)
        d = (b - a).normalized()
        vorn = V(0, -d.z, d.y)                            # quer zur Achse, nach vorn unten
        if vorn.y > 0:
            vorn = -vorn
        if (V(0, y, z) - a).dot(vorn) > 0.045:
            return 1
    if y < -0.80 and z < 1.12:
        return 1                                         # Maul unten
    return 0


def hirsch_kopfteile(geweih):
    bm = bmesh.new()
    for s in (1, -1):
        E.kugel(bm, V(0.053 * s, -0.655, 1.232), (0.014, 0.017, 0.015), seg=10)
    E.kugel(bm, V(0, -0.872, 1.106), (0.024, 0.014, 0.017), seg=10)
    teile = [E.objekt('Augen', bm, ['rh_auge'])]
    if geweih:
        bm = bmesh.new()
        for s in (1, -1):
            # Stange: steigt nach hinten oben und aussen, drei Enden nach vorn
            st = [V(0.034 * s, -0.575, 1.265), V(0.060 * s, -0.565, 1.34), V(0.095 * s, -0.545, 1.43),
                  V(0.125 * s, -0.520, 1.52), V(0.140 * s, -0.505, 1.60), V(0.142 * s, -0.520, 1.66)]
            E.glied(bm, st, [(0.020, 0.020), (0.016, 0.016), (0.014, 0.014), (0.012, 0.012), (0.010, 0.010), (0.005, 0.005)], X, seg=10)
            E.kugel(bm, st[0], (0.024, 0.024, 0.016), seg=10)            # Rose
            for t0, z_tip, vor in ((st[1], 0.06, 0.10), (st[3], 0.07, 0.09), (st[4] + V(0.004 * s, 0, 0.02), 0.06, 0.05)):
                spitze = t0 + V(0.012 * s, -vor, z_tip)
                E.glied(bm, [t0, t0.lerp(spitze, 0.5) + V(0, 0, -0.008), spitze],
                        [(0.010, 0.010), (0.008, 0.008), (0.004, 0.004)], X, seg=8)
        teile.append(E.objekt('Geweih', bm, ['rh_geweih']))
    return teile


def hirsch_skelett():
    k = [
        ('hips', None, V(0, 0.42, 0.80), V(0, 0.02, 0.76)),
        ('chest', 'hips', V(0, 0.02, 0.76), V(0, -0.30, 0.80)),
        ('neck', 'chest', V(0, -0.30, 0.80), V(0, -0.56, 1.18)),
        ('head', 'neck', V(0, -0.56, 1.18), V(0, -0.87, 1.10)),
        ('tail', 'hips', V(0, 0.47, 0.84), V(0, 0.565, 0.72)),
    ]
    for s, e in ((1, '.L'), (-1, '.R')):
        k += [
            ('f_up' + e, 'chest', sp(H_SCHULTER, s), sp(H_ELLBOGEN, s)),
            ('f_low' + e, 'f_up' + e, sp(H_ELLBOGEN, s), sp(H_VKNIE, s)),
            ('f_can' + e, 'f_low' + e, sp(H_VKNIE, s), sp(H_VFESSEL, s)),
            ('f_hoof' + e, 'f_can' + e, sp(H_VFESSEL, s), sp(H_VSPITZE, s)),
            ('h_up' + e, 'hips', sp(H_HUEFTE, s), sp(H_KNIE, s)),
            ('h_low' + e, 'h_up' + e, sp(H_KNIE, s), sp(H_HACKE, s)),
            ('h_can' + e, 'h_low' + e, sp(H_HACKE, s), sp(H_HFESSEL, s)),
            ('h_hoof' + e, 'h_can' + e, sp(H_HFESSEL, s), sp(H_HSPITZE, s)),
            ('ear' + e, 'head', V(0.036 * s, -0.560, 1.262), V(0.120 * s, -0.530, 1.372)),
        ]
    return _skelett(k, nicht_verformen=())


# =============================================================================
# Affe
# =============================================================================

A_RUMPF = [(-0.27, 0.48, 0.060, 0.065), (-0.24, 0.475, 0.095, 0.100), (-0.17, 0.465, 0.122, 0.128),
           (-0.05, 0.445, 0.118, 0.122), (0.07, 0.425, 0.112, 0.115), (0.16, 0.415, 0.105, 0.105),
           (0.21, 0.415, 0.080, 0.080), (0.24, 0.42, 0.030, 0.030)]
A_KOPF = V(0, -0.345, 0.565)
A_VORN = [(V(0.095, -0.20, 0.49), 0.050, 0.056), (V(0.110, -0.185, 0.37), 0.044, 0.046), (V(0.115, -0.170, 0.26), 0.038, 0.040),
          (V(0.112, -0.190, 0.15), 0.033, 0.034), (V(0.110, -0.210, 0.06), 0.028, 0.030), (V(0.110, -0.230, 0.030), 0.034, 0.022),
          (V(0.110, -0.275, 0.018), 0.030, 0.016)]
A_HINTEN = [(V(0.085, 0.16, 0.43), 0.062, 0.070), (V(0.100, 0.11, 0.33), 0.056, 0.058), (V(0.110, 0.06, 0.24), 0.043, 0.044),
            (V(0.105, 0.13, 0.15), 0.034, 0.034), (V(0.100, 0.185, 0.065), 0.028, 0.030), (V(0.100, 0.150, 0.025), 0.034, 0.020),
            (V(0.100, 0.085, 0.018), 0.030, 0.016)]
A_SCHWANZ = [V(0, 0.22, 0.43), V(0, 0.29, 0.47), V(0, 0.36, 0.53), V(0, 0.41, 0.62), V(0, 0.42, 0.72),
             V(0, 0.38, 0.79), V(0, 0.32, 0.80), V(0, 0.29, 0.76)]
A_SCHULTER, A_ELLBOGEN, A_HGELENK, A_FINGER = A_VORN[0][0], A_VORN[2][0], A_VORN[4][0], A_VORN[6][0]
A_HUEFTE, A_KNIE, A_KNOECHEL, A_ZEHEN = A_HINTEN[0][0], A_HINTEN[2][0], A_HINTEN[4][0], A_HINTEN[6][0]


def affe_haut():
    bm = bmesh.new()
    E.loft(bm, [E.ring(V(0, y, z), X, Z, rx, rz, 24, 2.0) for y, z, rx, rz in A_RUMPF])
    E.glied(bm, [V(0, -0.22, 0.49), V(0, -0.27, 0.52), V(0, -0.31, 0.545)], [(0.062, 0.066), (0.060, 0.062), (0.060, 0.062)],
            V(0, -1, 0.3), seg=16)
    E.kugel(bm, A_KOPF, (0.098, 0.096, 0.094), seg=20)                    # Schaedel
    E.kugel(bm, A_KOPF + V(0, -0.075, -0.032), (0.058, 0.050, 0.044), seg=16)    # Schnauze
    E.kugel(bm, A_KOPF + V(0, -0.070, 0.030), (0.080, 0.030, 0.024), seg=16)     # Brauenwulst
    for s in (1, -1):
        for glied in (A_VORN, A_HINTEN):
            E.glied(bm, [sp(p, s) for p, a, b in glied], [(a, b) for p, a, b in glied], Y, seg=12)
        E.kugel(bm, A_KOPF + V(0.098 * s, 0.006, 0.012), (0.018, 0.036, 0.036), seg=12)   # Ohr
        E.kugel(bm, V(0.078 * s, 0.10, 0.42), (0.070, 0.10, 0.085))            # Keule
    E.glied(bm, A_SCHWANZ, [(0.026, 0.026), (0.024, 0.024), (0.022, 0.022), (0.020, 0.020), (0.019, 0.019),
                            (0.018, 0.018), (0.016, 0.016), (0.012, 0.012)], X, seg=12)
    roh = E.objekt('Koerper', bm, ['af_fell'])
    _netz(roh, 0.006, 6, 0.6, 0.0015)
    return roh


def affe_ton(c):
    """0 Fell, 1 hell, 2 Gesicht (auch Haende und Fuesse)."""
    x, y, z = abs(c.x), c.y, c.z
    if z < 0.045:
        return 2                                         # Haende, Fuesse
    k = c - A_KOPF
    if k.length < 0.16 and k.y < -0.045 and k.z < 0.055:
        return 2                                         # Gesicht unter dem Brauenwulst
    if k.length < 0.16 and x > 0.085 and abs(k.y) < 0.03 and abs(k.z - 0.012) < 0.04:
        return 2                                         # Ohren
    if -0.25 < y < 0.20 and z < 0.36 and x < 0.075 and z > 0.28:
        return 1                                         # Brust und Bauch
    return 0


def affe_kopfteile():
    bm = bmesh.new()
    for s in (1, -1):
        E.kugel(bm, A_KOPF + V(0.036 * s, -0.082, 0.012), (0.013, 0.010, 0.012), seg=10)
    E.kugel(bm, A_KOPF + V(0, -0.128, -0.030), (0.016, 0.006, 0.008), seg=8)    # Nasenloecher
    return [E.objekt('Augen', bm, ['af_dunkel'])]


def affe_frucht(skelett):
    """Eine Frucht in der rechten Hand (nur beim Fressen zu sehen)."""
    bm = bmesh.new()
    hand = sp(A_HGELENK.lerp(A_FINGER, 0.55), -1) + V(0, 0, 0.022)
    E.kugel(bm, hand, (0.030, 0.026, 0.034), seg=12)
    ob = E.objekt('Frucht', bm, ['af_frucht'])
    E.starr(ob, skelett, 'f_hand.R')
    ob.hide_render = True
    return ob


def affe_skelett():
    k = [
        ('hips', None, V(0, 0.22, 0.42), V(0, -0.02, 0.44)),
        ('chest', 'hips', V(0, -0.02, 0.44), V(0, -0.21, 0.48)),
        ('neck', 'chest', V(0, -0.21, 0.48), V(0, -0.29, 0.53)),
        ('head', 'neck', V(0, -0.29, 0.53), V(0, -0.47, 0.54)),
    ]
    vor = 'hips'
    for i in range(4):
        k.append(('tail%d' % (i + 1), vor, A_SCHWANZ[i * 2 if i < 3 else 6], A_SCHWANZ[min(i * 2 + 2, 7)]))
        vor = 'tail%d' % (i + 1)
    for s, e in ((1, '.L'), (-1, '.R')):
        k += [
            ('f_up' + e, 'chest', sp(A_SCHULTER, s), sp(A_ELLBOGEN, s)),
            ('f_low' + e, 'f_up' + e, sp(A_ELLBOGEN, s), sp(A_HGELENK, s)),
            ('f_hand' + e, 'f_low' + e, sp(A_HGELENK, s), sp(A_FINGER, s)),
            ('h_up' + e, 'hips', sp(A_HUEFTE, s), sp(A_KNIE, s)),
            ('h_low' + e, 'h_up' + e, sp(A_KNIE, s), sp(A_KNOECHEL, s)),
            ('h_foot' + e, 'h_low' + e, sp(A_KNOECHEL, s), sp(A_ZEHEN, s)),
        ]
    return _skelett(k, nicht_verformen=())


# =============================================================================
# Gemeinsam
# =============================================================================

def _netz(ob, voxel, runden, faktor, auf):
    """Verschmilzt die Einzelteile zu einer Haut (wie wolf.netz)."""
    m = ob.modifiers.new('netz', 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = voxel
    m.use_smooth_shade = True
    if runden:
        g = ob.modifiers.new('glatt', 'SMOOTH')
        g.factor = faktor
        g.iterations = runden
    if auf:
        a = ob.modifiers.new('auf', 'DISPLACE')
        a.strength = auf
        a.mid_level = 0.0
    E.anwenden(ob)
    ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
    return ob


def _toenen(ob, fn, mats):
    me = ob.data
    me.materials.clear()
    for n in mats:
        me.materials.append(E.material(n))
    me.polygons.foreach_set('material_index', [fn(p.center) for p in me.polygons])


def _skelett(k, nicht_verformen):
    arm = bpy.data.armatures.new('Skelett')
    ob = bpy.data.objects.new('Skelett', arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for name, eltern, kopf, ende in k:
        b = arm.edit_bones.new(name)
        b.head, b.tail = kopf, ende
        b.roll = 0.0
        if eltern:
            b.parent = arm.edit_bones[eltern]
            b.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in nicht_verformen:
        arm.bones[n].use_deform = False
    return ob


def figur_bauen(name):
    if name == 'affe':
        haut, skelett = affe_haut(), affe_skelett()
        _toenen(haut, affe_ton, ['af_fell', 'af_hell', 'af_gesicht'])
        teile = affe_kopfteile()
        frucht = affe_frucht(skelett)
    else:
        haut, skelett = hirsch_haut(), hirsch_skelett()
        _toenen(haut, hirsch_ton, ['rh_fell', 'rh_hell', 'rh_spiegel', 'rh_dunkel'])
        teile = hirsch_kopfteile(geweih=(name == 'hirsch'))
    bpy.ops.object.select_all(action='DESELECT')
    haut.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    leer = sum(1 for v in haut.data.vertices if not v.groups)
    E.log('  Haut: %d Punkte, %d Flaechen, %d ohne Gewicht' % (len(haut.data.vertices), len(haut.data.polygons), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)
    for ob in teile:
        E.starr(ob, skelett, 'head')
    alle = [haut] + teile + ([frucht] if name == 'affe' else [])
    E.log('  Teile:', ', '.join(o.name for o in alle))
    skelett.hide_render = True
    figur = TierFigur(skelett, haut, {o.name: o for o in alle})
    figur.versatz = VERSATZ.get(name, V(0, 0, 0))
    return figur


class TierFigur:
    """Vorwaertskinematik fuer Vierbeiner, mit der Schnittstelle, die einheit_bauen.sheets_rendern
    braucht (zeigen, setzen, schub, punkte, lage)."""

    def __init__(self, skelett, koerper, objekte):
        self.sk, self.koerper, self.objekte = skelett, koerper, objekte
        self.namen = [b.name for b in skelett.data.bones]
        self.eltern = {b.name: (b.parent.name if b.parent else None) for b in skelett.data.bones}
        self.ruhe = {b.name: b.matrix_local.to_3x3().to_quaternion() for b in skelett.data.bones}
        for pb in skelett.pose.bones:
            pb.rotation_mode = 'QUATERNION'
        self.sichtbar = {n: not o.hide_render for n, o in objekte.items()}
        self.schub = Vector((0.0, 0.0, 0.0))
        self.nach = []
        self.versatz = Vector((0.0, 0.0, 0.0))
        bpy.context.view_layer.update()

    def _legen(self, p, ort):
        G = {}
        pb = self.sk.pose.bones
        for n in self.namen:
            e = self.eltern[n]
            gp = G[e] if e else Quaternion()
            g = p.W[n] if n in p.W else gp @ p.L.get(n, Quaternion())
            G[n] = g
            lokal = gp.inverted() @ g
            pb[n].rotation_quaternion = self.ruhe[n].inverted() @ lokal @ self.ruhe[n]
        pb['hips'].location = self.ruhe['hips'].inverted() @ ort
        bpy.context.view_layer.update()

    def setzen(self, p):
        ort = p.ort + self.versatz
        self._legen(p, ort)
        if p.liegt:
            # Gedreht (Fliegen, Rollen, Leiche, tiere_clips): die Figur waagerecht mittig ueber den
            # Fusspunkt, denn um die Wirbelsaeule gedreht ragen die Beine zu einer Seite hinaus.
            a = self.punkte()
            ort.x -= float(a[:, 0].min() + a[:, 0].max()) * 0.5
            ort.y -= float(a[:, 1].min() + a[:, 1].max()) * 0.5
            self._legen(p, ort)
        if p.boden:
            ort.z -= self.tief()
            self._legen(p, ort)
        if p.hoch:
            ort.z += p.hoch
            self._legen(p, ort)

    def lage(self, n):
        dg = bpy.context.evaluated_depsgraph_get()
        return self.sk.evaluated_get(dg).pose.bones[n].matrix.copy()

    def _netz(self, o):
        import numpy as np
        dg = bpy.context.evaluated_depsgraph_get()
        ob = o.evaluated_get(dg)
        me = ob.to_mesh()
        a = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get('co', a)
        ob.to_mesh_clear()
        a = a.reshape(-1, 3)
        m = np.array(o.matrix_world, dtype=np.float32)
        return a @ m[:3, :3].T + m[:3, 3]

    def punkte(self):
        import numpy as np
        return np.concatenate([self._netz(o) for o in self.objekte.values() if not o.hide_render])

    def tief(self):
        return float(self._netz(self.koerper)[:, 2].min())

    def zeigen(self, wahl):
        for n, o in self.objekte.items():
            o.hide_render = not wahl.get(n, self.sichtbar[n])

    def mischen(self, a, b, u):
        p = B.Pose()
        for n in set(a.L) | set(b.L):
            p.L[n] = a.L.get(n, Quaternion()).slerp(b.L.get(n, Quaternion()), u)
        for n in set(a.W) | set(b.W):
            p.W[n] = a.W.get(n, Quaternion()).slerp(b.W.get(n, Quaternion()), u)
        p.ort = a.ort.lerp(b.ort, u)
        p.boden = a.boden
        return p


def stand(e):
    """Ruhepose: so, wie das Tier gebaut ist."""
    return {}
