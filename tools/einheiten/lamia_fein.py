# -*- coding: utf-8 -*-
"""Lamia fuer das Kampagnenmenue (Einheit lamia_fein), seit 2026-12-23.

Nutzervorgabe 2026-12-23: der Schwanz ist in Ordnung, Koerper, Haende und Gesicht waren zu grob, und sie
soll ihre gespaltene Zunge zeigen. Seit 2026-12-24 Schlangenkopf statt Menschengesicht (lamia_kopf.py). Skelett, Schwanz und Gewichte kommen aus lamia.py, der Oberkoerper aus
frau.py. Seit 2026-12-24 kommen auch die Sheets im Spiel von hier (fuer_sheets, Clips in lamia_fein_clips.py).
"""
import json
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import bewegung as B
import frau as F
import lamia as L
import lamia_kopf as K
import lamia_menue as LM
import lamia_zopf as LZ
from frau import V, X, Y, Z
from lamia import arm_punkte, hand_achsen

E = None


class MASS(F.Mass):
    ort = (0.0, -0.004, 1.646)                                      # Nutzervorgabe 2026-12-24: Hals 10 % kuerzer als im Entwurf (1.662)
    mass = 1.22
    rumpf = [(0.860, 0.176, 0.114, 0.010), (0.900, 0.184, 0.116, 0.014), (0.950, 0.182, 0.114, 0.014), (1.000, 0.166, 0.106, 0.008),
             (1.050, 0.141, 0.095, 0.000), (1.100, 0.121, 0.087, -0.006), (1.150, 0.114, 0.083, -0.008), (1.205, 0.120, 0.085, -0.007),
             (1.265, 0.131, 0.090, -0.003), (1.325, 0.134, 0.090, 0.002), (1.375, 0.122, 0.080, 0.007), (1.412, 0.090, 0.064, 0.010),
             (1.440, 0.062, 0.054, 0.011), (1.470, 0.046, 0.042, 0.012), (1.500, 0.034, 0.032, 0.012)]     # laeuft im Hals aus: eine flache Kappe drueckte als Stufe durch
    schulter = tuple(L.SCHULTER)
    schaedel = ((0, -0.018, 0.004), (0.0840, 0.0600, 0.0465))       # flache Decke unter dem Haar
    auge = (0.0455, 0.0640, 0.0125)
    auge_r = 0.0161                                                 # Nutzervorgabe 2026-12-24: Augen 15 % groesser (vorher 0.0140)
    auge_dreh = 42.0
    blick = 20.0                                                    # die Pupillen sehen schraeg nach vorn
    lid = (0.0161, 0.01035, 0.0092)
    lid_schraeg = 14.0
    glanz_r = 0.0010
    lid_bis = 2.05                                                  # grosse Augen: das Lid muss 76 Grad weit zugehen
    iris = 2.1
    schlitz = True
    vorn = 0.150
    kopf_feld, kiefer, kopf_farbe = K.kopf_feld, K.kiefer, K.farbe
    gelenk = (-0.010, -0.014)
    ohr_spitz = True
    brust = 0.97
    klauen = True                                                   # drei starre Klauen statt Finger (lamia_klauen.py), Nutzervorgabe 2026-12-24
    haut, haut_rot, haut_tief = '#E4AE8B', '#CE7A66', '#B4735A'


ZUNGE_LANG = 0.105          # davon ragt sie herausgestreckt rund 6 cm vor das Maul
ZUNGE_KNOCHEN = 5


def arm(p):
    return F.menschenarm(p, MASS, arm_punkte)


def rumpf_netz(rumpf_dazu=None, h=0.0026, ziel=400000, ab=0.845):
    pk, vier = F.netz_gespiegelt(lambda p: F.feld(p, MASS, arm, rumpf_dazu), (0, -0.175, ab), (0.545, 0.135, F.HALS_SCHNITT + 0.026), h)
    ob = F.netz_objekt('Rumpf', pk, vier, ['haut_hell'])
    F.beschneiden(ob, lambda c: (c[:, 2] > F.HALS_SCHNITT + 0.006) | (c[:, 2] < ab + 0.007))
    H, f = [np.array(q) for q in (arm_punkte(1)[2], arm_punkte(1)[4])]
    F.beschneiden(ob, lambda c: (np.abs(c * (1, 0, 0)) + c * (0, 1, 1) - H) @ f > -0.024)      # unter dem Armreif Schluss, sonst sticht das Ende durch den Handruecken
    F.duenner(ob, ziel)
    rumpf_faerben(ob)
    return ob


def vernaehen(rumpf, kopf):
    """Kopf- und Rumpfnetz glatt abschneiden und die Raender mit einem Band verbinden. Vorher lagen sie 6 mm uebereinander, das war
    am Halsansatz als Kante zu sehen (Nutzervorgabe 2026-12-25). Liefert das gemeinsame Netz."""
    zu, zo = F.HALS_SCHNITT + 0.0010, F.HALS_SCHNITT + 0.0032
    for ob, z, oben in ((rumpf, zu, True), (kopf, zo, False)):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6, plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=oben, clear_inner=not oben)
        bm.to_mesh(ob.data)
        bm.free()
    bpy.ops.object.select_all(action='DESELECT')
    for o in (rumpf, kopf):
        o.select_set(True)
    bpy.context.view_layer.objects.active = kopf
    bpy.ops.object.join()
    bm = bmesh.new()
    bm.from_mesh(kopf.data)
    rand = [e for e in bm.edges if e.is_boundary and any(abs(e.verts[0].co.z - z) < 1e-4 and abs(e.verts[1].co.z - z) < 1e-4 for z in (zu, zo))]
    neu = bmesh.ops.bridge_loops(bm, edges=rand)['faces']
    for f in neu:
        f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    offen = sum(1 for e in bm.edges if e.is_boundary and abs(e.verts[0].co.z - zu) < 0.006)
    E.log('  Naht am Hals: %d Raender, %d Flaechen, offen %d' % (len(rand), len(neu), offen))
    bm.to_mesh(kopf.data)
    bm.free()
    return kopf


def rumpf_faerben(ob):
    m = MASS
    co, no = F.punkte(ob)
    rgb = F.haut_ton(co, m)
    rot, tief = F.srgb(m.haut_rot), F.srgb(m.haut_tief)
    ax = np.abs(co[:, 0])
    S, Lb, H, d, f = arm_punkte(1)
    ell = np.sqrt((ax - Lb.x) ** 2 + (co[:, 1] - Lb.y - 0.03) ** 2 + (co[:, 2] - Lb.z) ** 2)
    rgb = F.mische(rgb, rot, 0.30 * F._glocke(ell, 0.030))
    rgb = F.mische(rgb, tief, 0.30 * F._glocke(ax, 0.010) * (co[:, 1] < 0) * F.st(0.98, 1.03, co[:, 2]) * (1 - F.st(1.19, 1.24, co[:, 2])))
    n = F.nabel_ort(m)
    rgb = F.mische(rgb, F.srgb('#7A3F30'), 0.85 * F._glocke(np.sqrt((co[:, 0] / 1.0) ** 2 + ((co[:, 2] - n[2]) / 1.5) ** 2), 0.0050) * (co[:, 1] < 0))
    rgb = F.mische(rgb, tief, 0.30 * F.st(0.3, 1.0, -no[:, 2]) * (co[:, 1] < 0.0) * (co[:, 2] > 1.2))
    F.farbe_setzen(ob, rgb)


def hand_netz(s):
    if MASS.klauen:
        import lamia_klauen
        lamia_klauen.E = E
        mehr = {'groesse': 1.25 * lamia_klauen.GROESSE} if E.MODUS == 'sheets' else {}      # im Spiel sind die Klauen sonst nur zwei Punkte
        return lamia_klauen.hand_bauen(s, MASS, arm_punkte, hand_achsen, **mehr)
    return F.hand_bauen(s, MASS, arm_punkte, hand_achsen, nagel='#8E2430', nagel_lang=0.011, groesse=0.96)


def zunge_punkte():
    m = MASS
    f1, z = 0.1180, -0.0183                         # in Ruhe liegt die Spitze dicht hinter der Kerbe in der Oberlippe
    return [F.welt(0, f1 - ZUNGE_LANG / m.mass * (1 - i / ZUNGE_KNOCHEN), z, m) for i in range(ZUNGE_KNOCHEN + 1)]


def zunge_bauen(skelett):
    """Schmale, vorn gespaltene Zunge; in Ruhe liegt sie im Kopf, der Knochen tongue1 schiebt sie heraus."""
    p = zunge_punkte()
    a, b = p[0], p[-1]
    r = (b - a).normalized()
    bm = bmesh.new()
    lang = (b - a).length
    ende = 0.70
    pk = [a + r * lang * ende * i / 14 for i in range(15)]
    E.glied(bm, pk, [(0.0075 - 0.0024 * i / 14, 0.0026 - 0.0006 * i / 14) for i in range(15)], Z, seg=10)
    for s in (1, -1):
        q = []
        for i in range(9):
            t = i / 8
            q.append(a + r * lang * (ende - 0.03 + (1 - ende + 0.03) * t) + X * s * (0.0022 + 0.0125 * t ** 1.4))
        E.glied(bm, q, [(0.0031 * (1 - 0.80 * i / 8), 0.0021 * (1 - 0.70 * i / 8)) for i in range(9)], Z, seg=8)
    ob = E.objekt('Zunge', bm, ['lf_zunge'])
    gr = [ob.vertex_groups.new(name='tongue%d' % (k + 1)) for k in range(ZUNGE_KNOCHEN)]
    for v in ob.data.vertices:
        u = max(0.0, min(ZUNGE_KNOCHEN - 1.0, (v.co - a).dot(r) / lang * ZUNGE_KNOCHEN - 0.5))
        k = min(int(u), ZUNGE_KNOCHEN - 2)
        gr[k].add([v.index], 1 - (u - k), 'REPLACE')
        gr[k + 1].add([v.index], u - k, 'REPLACE')
    E._binden(ob, skelett)
    return ob


def gesicht_dazu(kopf, skelett):
    m = MASS
    teile = [F.augen_bauen(m, skelett, ('lf_iris', 'lf_iris', 'lf_iris', 'lf_pupille', 'lf_glanz'))]
    for o in F.lider_bauen(m, skelett):                 # Lider ja, Wimpern und Brauen nein
        if o.name.startswith('Wimpern'):
            bpy.data.objects.remove(o)
        else:
            F.farbe_setzen(o, F.srgb(K.TOENE['rot']) * 0.75)
            teile.append(o)
    return teile + [K.faenge(m, skelett)]


FARBEN = {
    'lf_weiss': '#E9DFC8', 'lf_iris': '#E8A81E', 'lf_rand': '#7A4A0C', 'lf_pupille': '#0D0806', 'lf_glanz': '#FFFFFF',
    'lf_stein': '#B3182A', 'lf_zunge': '#7A1830',
}


# =============================================================================
# Haar und Schmuck
# =============================================================================

# Pferdeschwanz (Nutzervorgabe 2026-12-25): None = Haar hinten offen. winkel: Lage des Haarrings am Hinterkopf (Grad ueber der Waagrechten),
# ab: Abstand der Mitte des Rings von der Haut, ende: so tief reicht die Spitze, breit/tief: Halbmesser des Schweifs, fall: wie schnell er sich neigt
ZOPF = None
ZOPF_HOCH = dict(winkel=34, ab=0.028, ende=1.03, breit=0.056, tief=0.043, fall=0.13, ring=0.0185, schwung=0.024)
ZOPF_TIEF = dict(winkel=-14, ab=0.026, ende=1.03, breit=0.054, tief=0.040, fall=0.18, ring=0.0185, schwung=0.020)


def zopf_linie(fn):
    """Mitte des Haarrings, Richtung des Schweifs dort und seine Mittellinie bis zur Spitze; fn = Feld der Haut."""
    z, m = ZOPF, MASS
    a = math.radians(z['winkel'])
    r = np.array((0.0, math.cos(a), math.sin(a)))
    c = np.array(F.welt(0, m.schaedel[0][1] - 0.010, m.schaedel[0][2], m))
    weg = np.linspace(0.0, 0.30, 601)
    d = fn((c + r * weg[:, None]).T)
    ort = c + r * weg[np.nonzero(d > z['ab'])[0][0]]
    linie, p, v = [ort], ort.copy(), r.copy()
    H = F.Haar(fn)
    while p[2] > z['ende'] and len(linie) < 160:
        v = v * (1 - z['fall']) + np.array((0, 0, -1.0)) * z['fall']
        v /= np.linalg.norm(v)
        i = len(linie)
        neu = H._heraus((p + v * 0.008)[None], np.array([min(z['ab'] + 0.002 * i, z['tief'] + 0.006)]))[0]
        v = (neu - p) / np.linalg.norm(neu - p)
        p = neu
        linie.append(p)
    linie = np.array(linie)
    u = np.linspace(0, 1, len(linie))                           # leichter S-Schwung, die Spitze zeigt nach hinten
    linie[:, 1] += z['schwung'] * (0.9 * u ** 3 - np.sin(2 * math.pi * u) * u)
    for _ in range(12):
        linie[1:-1] = (linie[:-2] + 2 * linie[1:-1] + linie[2:]) / 4
    return ort, r, linie


def zopf_bahnen(H, ort, plus):
    """Straehnen von den Wurzeln eng am Kopf zum Haarring und dahinter als Schweif nach unten."""
    z, rng, n = ZOPF, H.rng, len(ort)
    mitte, r, linie = zopf_linie(H.feld)
    hoch = np.cross(r, (1.0, 0, 0))
    hoch = hoch if hoch[2] > 0 else -hoch
    ab = ort - mitte
    u, v = ab[:, 0], ab @ hoch
    w = np.arctan2(v, u) + rng.uniform(-0.35, 0.35, n)          # jede Straehne kommt auf ihrer Seite im Ring an
    s = np.sqrt(rng.uniform(0.10, 1.0, n))
    a, b = np.cos(w) * s, np.sin(w) * s
    ring = mitte + np.outer(a, (1.0, 0, 0)) * z['ring'] + np.outer(b, hoch) * z['ring']
    t = np.linspace(0, 1, 18)[None, :, None]
    kopf = ort[:, None] * (1 - t) + ring[:, None] * t
    for lauf in range(4):                                       # um den Schaedel herum statt hindurch
        innen = kopf[:, 1:-1]
        k = innen.shape[1]
        kopf[:, 1:-1] = H._heraus(innen.reshape(-1, 3), np.repeat(plus, k) * np.tile(np.minimum(1.0, 0.5 + 3 * t[0, 1:-1, 0]), n)).reshape(n, k, 3)
        if lauf < 3:
            for _ in range(2):
                kopf[:, 1:-1] = (kopf[:, :-2] + 2 * kopf[:, 1:-1] + kopf[:, 2:]) / 4
    m = 44
    e = np.linspace(0, 1, m)[None] * rng.uniform(0.72, 1.0, n)[:, None]        # unterschiedlich lang
    q = e * (len(linie) - 1)
    i = np.minimum(q.astype(int), len(linie) - 2)
    rest = (q - i)[..., None]
    tang = np.gradient(linie, axis=0)
    tang /= np.linalg.norm(tang, axis=1)[:, None]
    quer = np.cross(tang, (1.0, 0, 0))
    quer *= np.sign(quer @ hoch)[:, None] * np.where(np.abs(quer @ hoch) < 1e-6, 0, 1)[:, None]
    for j in range(1, len(quer)):                               # die Querrichtung darf nicht umschlagen
        if quer[j] @ quer[j - 1] < 0:
            quer[j] *= -1
    lage, qk = (x[i] * (1 - rest) + x[i + 1] * rest for x in (linie, quer))
    fx = np.interp(e, (0, 0.05, 0.28, 0.65, 1.0), (z['ring'], z['ring'] * 1.15, z['breit'], z['breit'] * 0.86, z['breit'] * 0.22))
    fy = np.interp(e, (0, 0.05, 0.28, 0.65, 1.0), (z['ring'], z['ring'] * 1.10, z['tief'], z['tief'] * 0.86, z['tief'] * 0.25))
    ph = rng.uniform(0, 2 * math.pi, (n, 2))
    welle = 0.0065 * F.st(0.05, 0.35, e)
    x = a[:, None] * fx + welle * np.sin(5.5 * e + ph[:, :1])
    y = b[:, None] * fy + welle * np.sin(4.5 * e + ph[:, 1:])
    schweif = lage + x[..., None] * np.array((1.0, 0, 0)) + y[..., None] * qk
    schweif = H._heraus(schweif.reshape(-1, 3), np.full(n * m, 0.004)).reshape(n, m, 3)
    bahn = np.concatenate([kopf[:, :-1], schweif], axis=1)
    for _ in range(3):
        bahn[:, 14:22] = (bahn[:, 13:21] + 2 * bahn[:, 14:22] + bahn[:, 15:23]) / 4
    ab = bahn - mitte                                           # im Ring zusammengeschnuert, davor und dahinter oeffnet sich das Haar
    laengs = ab @ r
    rad = ab - laengs[..., None] * r
    weit = np.linalg.norm(rad, axis=2)
    platz = z['ring'] - 0.0035 + np.where(laengs < 0, 2.2, 0.9) * np.maximum(0.0, np.abs(laengs - 0.004) - 0.011)
    eng = np.where((np.abs(laengs) < 0.05) & (weit < 0.09), np.minimum(1.0, platz / np.maximum(weit, 1e-6)), 1.0)
    return mitte + laengs[..., None] * r + rad * eng[..., None]


def zopf_ring(skelett):
    """Goldener Haarring wie die Armreife: drei Reife, der mittlere dicker."""
    ort, r, linie = zopf_linie(F.beidseitig(type('OhneOhren', (MASS,), {'ohren': False}), arm))
    r = V(*r)
    hoch = r.cross(X).normalized()
    bm = bmesh.new()
    for ab, dick, weit in ((-0.0085, 0.0030, 0.0), (0.0, 0.0060, 0.0015), (0.0085, 0.0030, 0.0)):
        c = V(*ort) + r * (ab + 0.004)
        rad = ZOPF['ring'] + 0.0050 + weit
        kreis = [c + (X * math.cos(w) + hoch * math.sin(w)) * rad for w in (2 * math.pi * i / 40 for i in range(41))]
        E.glied(bm, kreis, [(dick, dick)] * 41, r, seg=8, deckel=(False, False))
    ob = E.objekt('Zopfring', bm, ['gold'])
    E.starr(ob, skelett, 'head')
    return ob


def haar_bauen(alt, skelett):
    """Langes, glattes Haar mit Mittelscheitel: ueber Ruecken und Schultern bis zur Huefte, vorn je Seite
    ein Vorhang ueber der Brust. Ein Oberteil traegt sie nicht (Nutzervorgabe 2026-12-24)."""
    m = MASS
    fn = F.beidseitig(type('OhneOhren', (m,), {'ohren': False}), arm)      # die Ohren stehen durch das Haar
    H = F.Haar(fn, saat=4)
    rng = H.rng
    teile, zopf = [], []

    def lage(ort, aus, seite, plus_von, plus_bis, breit, kuerzer=0.0, locke=None):
        n = len(ort)
        x, f = (ort[:, 0] - m.ort[0]) / m.mass, -(ort[:, 1] - m.ort[1]) / m.mass
        vorn = f + 0.35 * np.abs(x) > rng.uniform(0.004, 0.020, n)
        ziel_x = seite * rng.uniform(0.032, 0.112, n)
        if locke:
            vorn, ziel_x = np.ones(n, bool), seite * rng.uniform(*locke, n)
        hinten_x = np.zeros(n)                       # hinten gleichmaessig ueber den Ruecken verteilt, in der Reihenfolge am Kopf
        k = np.nonzero(~vorn)[0]
        hinten_x[k[np.argsort(x[k])]] = np.linspace(-0.120, 0.120, len(k))
        ende = np.where(vorn, rng.uniform(1.110, 1.200, n), rng.uniform(1.00, 1.12, n)) + kuerzer
        lang = 0.10 + (ort[:, 2] - ende)
        r = np.stack([seite * np.where(vorn, 1.0, 0.25), np.where(vorn, 0.25, 0.9), np.full(n, 0.10)], axis=1)      # hinten erst nach hinten: sonst klafft der Nacken
        r = r - aus * np.sum(r * aus, axis=1)[:, None]
        plus = rng.uniform(plus_von, plus_bis, n)

        def zug(p, t):
            z = np.interp(p[:, 2], (1.440, m.ort[2] - 0.056, m.ort[2] + 0.055), (1.440, 1.590, 1.780))        # Hoehen am Menschenkopf -> flacher Kopf
            v = H.zur_haut(p, plus + 0.002) * (0.30 + 0.70 * F.st(1.60, 1.68, z) + 0.30 * (1 - F.st(1.36, 1.44, z)))[:, None]
            v[:, 2] -= 0.8
            kopf = F.st(1.68, 1.78, z)
            v[:, 0] += seite * np.where(vorn, 0.9, 0.22) * kopf
            v[:, 1] += np.where(vorn, 0.15, 0.5) * F.st(1.58, 1.68, z)
            gesicht = F.st(1.50, 1.55, z) * (1 - F.st(1.69, 1.73, z)) * F.st(0.020, 0.045, -p[:, 1]) * (1 - F.st(0.086, 0.096, np.abs(p[:, 0])))
            v[:, 0] += seite * 1.5 * gesicht
            v[:, 1] += 1.5 * gesicht
            hals = (1 - F.st(1.53, 1.60, z)) * F.st(1.40, 1.45, z)              # vor oder hinter die Schulter
            v[:, 1] += hals * np.where(vorn, np.where(p[:, 1] > -0.045, -0.7, 0.0), np.where(p[:, 1] < 0.060, 0.5, 0.0))
            unten = 1 - F.st(1.42, 1.52, z)
            v[:, 0] += np.where(vorn, unten * 12 * np.clip(ziel_x - p[:, 0], -0.05, 0.05),
                                (1 - F.st(1.50, 1.74, z)) * 7 * np.clip(hinten_x * (1 - 0.35 * F.st(1.42, 1.60, z)) - p[:, 0], -0.06, 0.06))
            return v
        breiten, dicken = rng.uniform(0.75, 1.2, n) * breit, rng.uniform(0.0018, 0.0028, n)
        if ZOPF and not vorn.all():                 # alles Haar hinten laeuft zum Haarring
            h = ~vorn
            zopf.append(H.netz(zopf_bahnen(H, ort[h], plus[h]), breiten[h] * 0.52, dicken[h], seg=5, spitz=0.80))
            ort, r, lang, plus, seite, ziel_x, hinten_x, breiten, dicken = (a[vorn] for a in (ort, r, lang, plus, seite, ziel_x, hinten_x, breiten, dicken))
            vorn = vorn[vorn]
        if len(ort):
            bahn = H.laufen(ort, r, lang, 40, zug, plus, wirbel=0.12, steif=0.62, frequenz=7.0)
            teile.append(H.netz(bahn, breiten, dicken, seg=5))
    for n, a, b, breit, kurz in ((230, 0.0045, 0.0085, 0.0140, 0.0), (190, 0.0085, 0.0150, 0.0095, 0.03)):
        ort, aus = F.kopfhaut(m, K.haaransatz, n, rng, 0.004)
        lage(ort, aus, np.where(ort[:, 0] < 0, -1, 1), a, b, breit, kurz)
    for n, a, b, breit in ((120, 0.0090, 0.0125, 0.0105), (90, 0.0120, 0.0165, 0.0065)):
        ort, aus = K.scheitel(m, n, rng)
        lage(ort, aus, np.sign(ort[:, 0]), a, b, breit)
    haar = H.objekt('Haar_lang', teile, m)
    F.duenner(haar, 34000 if zopf else 60000)
    alles = [haar]
    if zopf:
        schweif = H.objekt('Haar_zopf', zopf, m)
        alles.append(schweif)
        if skelett is not None:
            je = zopf[0][0].shape[0] // (int(zopf[0][2].max()) + 1)                # Punkte je Straehne; die ersten 17 Ringe liegen am Kopf
            frei = np.concatenate([np.arange(len(q[0])) % je >= 17 * 5 for q in zopf])
            LZ.binden(schweif, skelett, zopf_linie(fn)[2], frei, F)
        F.duenner(schweif, 42000)
        if skelett is not None:
            E._binden(schweif, skelett)
    if skelett is None:                             # Probebild
        return alles
    haar_gewichte(alt, haar, skelett)
    if E.MODUS != 'menue':                          # die Sheets brauchen keine bewegliche Straehne
        return alles                               # unter den Straehnen sind die Schuppen dunkelblau, eine Kappe entfaellt
    teile.clear()
    ort, aus = F.kopfhaut(m, K.haaransatz, 260, rng, 0.004)
    f = -(ort[:, 1] - m.ort[1]) / m.mass
    gut = (ort[:, 0] < -0.045) & (f > -0.030) & (f < 0.012)
    lage(ort[gut], aus[gut], -np.ones(gut.sum()), *LOCKE['plus'], LOCKE['breit'], LOCKE['kuerzer'], locke=LOCKE['x'])
    locke = H.objekt('Haar_locke', teile, m)
    haar_gewichte(alt, locke, skelett)
    locke_binden(alt, locke, skelett)
    return alles + [locke]


def haar_gewichte(alt, haar, skelett):
    """Vorn bewegt sich das Haar wie die Haut darunter, also auch mit Schulter und Oberarm: sonst schiebt sich die Brust durch die
    Straehnen, sobald sie den Arm hebt (Nutzervorgabe 2026-12-24). Hinten haengt es frei und folgt nur dem Rumpf."""
    alt.gewichte(haar, skelett, erlaubt=['neck', 'chest', 'spine', 'hips'] + [n + e for n in ('shoulder', 'upper_arm') for e in ('.L', '.R')], k=24)
    co, _ = F.punkte(haar)
    vorn = 1 - F.st(-0.020, 0.020, co[:, 1])
    w = F.st(1.450, 1.545, co[:, 2])
    arm_nr = {g.index for g in haar.vertex_groups if g.name.startswith(('shoulder', 'upper_arm'))}
    brust = haar.vertex_groups['chest'].index
    kopf = haar.vertex_groups.get('head') or haar.vertex_groups.new(name='head')
    for v in haar.data.vertices:
        a, b = float(w[v.index]), float(vorn[v.index])
        neu = {g.group: g.weight * (b if g.group in arm_nr else 1.0) for g in v.groups}
        summe = sum(neu.values())
        if summe < 1e-6:                            # hinten unter dem Arm
            neu[brust], summe = 1.0, 1.0
        for nr, x in neu.items():
            haar.vertex_groups[nr].add([v.index], x / summe * (1 - a), 'REPLACE')
        if a > 0.001:
            kopf.add([v.index], a, 'REPLACE')


# Lose Straehne vorn an der rechten Schulter, liegt ueber dem uebrigen Haar (idle_b streicht sie ueber die Schulter): Lage, Dicke, Knochen
LOCKE = dict(x=(0.100, 0.130), plus=(0.0165, 0.0225), breit=0.0110, kuerzer=0.050, knochen=10, oben=1.468, unten=1.165)      # kuerzer: sonst streift sie der Unterarm in lamia_tail


def locke_binden(alt, ob, skelett):
    """Kette locke1 .. lockeN laengs der Straehne. Je Gelenk merkt sich das Skelett die Gewichte der Haut darunter, damit fuehrt
    lamia_menue.locke_stellen die Straehne in allen anderen Clips mit der Haut mit."""
    co, _ = F.punkte(ob)
    n = LOCKE['knochen']
    zk = np.linspace(LOCKE['oben'], LOCKE['unten'], n + 1)
    unten = co[:, 2].min()
    j = []
    for z in zk:
        nah = np.abs(co[:, 2] - max(z, unten + 0.03)) < 0.018
        j.append(V(*co[nah, :2].mean(axis=0), z))
    F.knochen_dazu(skelett, [('locke%d' % (k + 1), 'neck' if k == 0 else 'locke%d' % k, j[k], j[k + 1]) for k in range(n)])
    schritt = zk[0] - zk[1]
    u = (zk[0] - co[:, 2]) / schritt - 0.5                  # 0 = Mitte des ersten Knochens
    an = F.st(LOCKE['oben'] + 0.035, LOCKE['oben'] - 0.015, co[:, 2])
    gruppen = [ob.vertex_groups.new(name='locke%d' % (k + 1)) for k in range(n)]
    for v in ob.data.vertices:
        a = float(an[v.index])
        if a <= 0.001:
            continue
        for g in list(v.groups):
            g.weight *= 1 - a
        q = min(max(float(u[v.index]), 0.0), n - 1.0)
        k = min(int(q), n - 2)
        for i, x in ((k, 1 - (q - k)), (k + 1, q - k)):
            if x * a > 0.001:
                gruppen[i].add([v.index], x * a, 'REPLACE')
    haut = []
    for q in j:                                             # Gewichte der Haut an jedem Gelenk
        w = {}
        for _, idx, dist in alt.kd.find_n(q, 24):
            for g in alt.ob.data.vertices[idx].groups:
                name = alt.namen[g.group]
                if name.startswith(('neck', 'chest', 'spine', 'hips', 'shoulder', 'upper_arm')):
                    w[name] = w.get(name, 0.0) + g.weight / (dist + 1e-4)
        haut.append({name: x / sum(w.values()) for name, x in w.items()})
    skelett['locke'] = json.dumps(haut)
    E.log('  Locke: %d Punkte, Gelenke %s' % (len(co), ' '.join('(%.3f %.3f %.3f)' % tuple(q) for q in j)))


class Figur(B.Figur):
    """Stellt die Straehne in jeder Haltung, auch im vollen Bau (dort leert menue.haut_vorbereiten die Liste `nach`)."""
    def _legen(self, p, ort):
        super()._legen(p, ort)
        LM.locke_stellen(self, p)
        LZ.stellen(self, p)


REIF = (0.020, 0.010, 104, False)       # f am Scheitel, um so viel weiter vorn an den Enden, Winkel (Grad), Enden unter dem Haar


def reif_bauen(skelett, teile):
    """Goldener Buegel quer ueber den flachen Kopf, haelt hinter den Augen das Haar; auf der Stirn die Sonnenscheibe."""
    m = MASS
    baeume = [BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get()) for o in teile if not (REIF[3] and o.name.startswith('Haar'))]
    n, weit_w = 60, math.radians(REIF[2])
    mitte = lambda w: F.welt(0, REIF[0] + REIF[1] * (w / weit_w) ** 2, 0.000, m)
    strahl = lambda w: V(math.sin(w), 0, math.cos(w))
    wk = [weit_w * (2 * j / (n - 1) - 1) for j in range(n)]
    rad = []
    for w in wk:
        c, r, weit = mitte(w), strahl(w), 0.0
        for b in baeume:
            ort, _, _, _ = b.ray_cast(c + r * 0.15, -r)
            if ort is not None:
                weit = max(weit, (ort - c).dot(r))
        rad.append(weit)
    rad = np.array(rad)
    for _ in range(10):
        g = np.convolve(np.pad(rad, 1, mode='edge'), (0.25, 0.5, 0.25), mode='valid')
        rad = np.maximum(rad, g) * 0.5 + 0.5 * g
    bm = bmesh.new()
    E.glied(bm, [mitte(w) + strahl(w) * (r + 0.0012) for w, r in zip(wk, rad)], [(0.0058, 0.0026)] * n, Y, seg=10)
    c = mitte(0) + V(0, -0.014, rad[n // 2] + 0.006)
    dreh = Matrix.Rotation(math.radians(-38), 3, 'X')               # lehnt sich auf der Stirn nach hinten
    E.kugel(bm, c, (0.0165, 0.0050, 0.0165), dreh, 24)
    for k in range(12):
        w = 2 * math.pi * k / 12
        r = dreh @ V(math.cos(w), 0.0, math.sin(w))
        lang = 0.034 if k % 3 == 0 else 0.027
        E.glied(bm, [c + r * 0.014, c + r * lang], [(0.0040, 0.0024), (0.0005, 0.0005)], dreh @ Y, seg=6)
    ob = E.objekt('Stirnreif', bm, ['gold'])
    st = bmesh.new()
    E.kugel(st, c - dreh @ Y * 0.0042, (0.0085, 0.0040, 0.0085), dreh, 20)
    stein = E.objekt('Stirnstein', st, ['lf_stein'])
    for o in (ob, stein):
        E.starr(o, skelett, 'head')
    return [ob, stein] + ([zopf_ring(skelett)] if ZOPF else [])


def kiefer_dunkel(kopf):
    """Nur fuer die Sheets: der Unterkiefer hinter den Faengen ist dunkler, damit sie sich abheben."""
    co, _ = F.punkte(kopf)
    x, f, z = F.kopfmass(co.T, MASS)
    n = len(co)
    a = np.empty(n * 4, dtype=np.float32)
    kopf.data.color_attributes['farbe'].data.foreach_get('color', a)
    rgb = a.reshape(-1, 4)[:, :3].astype(np.float64)
    w = F.st(0.030, 0.050, f) * F.st(-0.012, -0.018, z) * F.st(-0.080, -0.062, z)
    F.farbe_setzen(kopf, rgb * (1 - 0.55 * w)[:, None])


GEDECKT = 0.86              # helle Haut und rosa Bauch ueberstrahlen sonst im Licht der Sheets


def fuer_sheets(teile):
    """Jedes Teil bekommt `farbe` und `maske` (Anteil der Stammesfarbe), so liest sie echse_natur.aufnehmen().
    Die Stammesfarbe traegt allein das Haar."""
    for o in teile:
        me = o.data
        if 'farbe' in me.color_attributes:
            n = len(me.vertices)
            a = np.empty(n * 4, dtype=np.float32)
            me.color_attributes['farbe'].data.foreach_get('color', a)
            rgb, maske, ecken = a.reshape(-1, 4)[:, :3].astype(np.float64), np.zeros(n), 'POINT'
            if o.name.startswith('Haar'):
                hell = rgb.max(axis=1)
                rgb = np.repeat(0.86 * np.clip(hell / np.percentile(hell, 80), 0.30, 1.0)[:, None], 3, axis=1)      # Helligkeit der Straehne bleibt
                maske[:] = 1
            elif not o.name.startswith('Augen'):
                rgb = rgb * GEDECKT
        else:                                               # Teile mit einfachen Materialien
            mat = np.empty(len(me.polygons), dtype=np.int32)
            me.polygons.foreach_get('material_index', mat)
            lang = np.empty(len(me.polygons), dtype=np.int32)
            me.polygons.foreach_get('loop_total', lang)
            rgb = np.array([tuple(E.farbe(m.name))[:3] for m in me.materials])[np.repeat(mat, lang)]
            if o.name.startswith('Augen') and E.MODUS == 'sheets':
                rgb[:] = F.srgb('#FFD21E')                  # ein Auge ist im Spiel kaum einen Bildpunkt breit: ganz gelb, ohne Pupille
                co, _ = F.punkte(o)                         # und groesser
                for s in (1, -1):
                    w = co[:, 0] * s > 0
                    co[w] = co[w].mean(axis=0) + (co[w] - co[w].mean(axis=0)) * 1.6
                me.vertices.foreach_set('co', co.astype(np.float32).ravel())
                me.update()
            maske, ecken = np.zeros(len(rgb)), 'CORNER'
        for name, w in (('farbe', rgb), ('maske', np.repeat(maske[:, None], 3, axis=1))):
            if name in me.color_attributes:
                me.color_attributes.remove(me.color_attributes[name])
            at = me.color_attributes.new(name=name, type='FLOAT_COLOR', domain=ecken)
            at.data.foreach_set('color', np.concatenate([w, np.ones((len(w), 1))], axis=1).astype(np.float32).ravel())


def armreife_bauen(skelett):
    """Schmale Reife: drei duenne am Handgelenk (ueber der Naht zur Hand), eine Schlange am Oberarm."""
    teile = []
    for s, e in ((1, '.L'), (-1, '.R')):
        S, Lb, H, d, f = arm_punkte(s)
        oben = V(math.sin(L.ARM_WINKEL) * s, 0.0, math.cos(L.ARM_WINKEL))
        bm = bmesh.new()
        for k, dick in ((-0.040, 0.0028), (-0.031, 0.0040), (-0.021, 0.0028)):
            c = H + f * k
            u, v = Y, oben - f * oben.dot(f)
            v.normalize()
            ring = [c + u * math.cos(w) * 0.0275 + v * math.sin(w) * 0.0225 for w in (2 * math.pi * i / 36 for i in range(37))]
            E.glied(bm, ring, [(dick, dick)] * 37, f, seg=8, deckel=(False, False))
        ob = E.objekt('Armreif' + e, bm, ['gold'])
        E.starr(ob, skelett, 'forearm' + e)
        teile.append(ob)
        bm = bmesh.new()                                    # Schlange: anderthalb Windungen, Kopf nach unten
        pk, rad = [], []
        for i in range(61):
            t = i / 60
            w = 2 * math.pi * 1.6 * t - 0.6
            c = S + d * (0.128 + 0.050 * t)
            r = 0.0405 - 0.03 * (0.050 * t)
            pk.append(c + (Y * -math.cos(w) + oben * math.sin(w)) * r)
            dick = 0.0042 * min(1.0, 0.25 + 3 * t)
            rad.append((dick * (1.5 if 0.93 < t < 0.985 else 1.0), dick))
        E.glied(bm, pk, rad, d, seg=10)
        ob = E.objekt('Oberarmreif' + e, bm, ['gold'])
        E.starr(ob, skelett, 'upper_arm' + e)
        teile.append(ob)
    return teile


# =============================================================================
# Zusammenbau
# =============================================================================

def _toene(co, mats):
    ton = L.ton_koerper()
    toene = np.array([E.farbe(n) for n in mats])
    return np.array([toene[ton(Vector(c))] for c in co])


def figur_bauen():
    alte = L.figur_bauen()
    skelett, koerper = alte.sk, alte.koerper
    zurueck = Matrix.Translation(-L.VERSATZ)
    for n, o in list(alte.objekte.items()):
        if o != koerper:
            bpy.data.objects.remove(o)
    koerper.data.transform(zurueck)
    skelett.data.transform(zurueck)
    bpy.context.view_layer.update()
    alt = E.Haut(koerper)
    m = MASS
    F.knochen_dazu(skelett, F.gesichtsknochen(m) + [('fang', 'head', F.welt(0, *K.FANG_GELENK, m), F.welt(0, K.FANG_GELENK[0], -0.060, m))])
    zp = zunge_punkte()
    F.knochen_dazu(skelett, [('tongue%d' % (k + 1), 'jaw' if k == 0 else 'tongue%d' % k, zp[k], zp[k + 1]) for k in range(ZUNGE_KNOCHEN)])

    def schwanz_dazu(p, r):
        """Unten geht das Feld des Rumpfes in die Oberflaeche des alten Netzes ueber."""
        x, y, z = p
        w = 1 - F.st(0.885, 0.955, z)
        nah = (w > 0) & (np.abs(r) < 0.030)
        aus = np.array(r, dtype=np.float32)
        for i in np.argwhere(nah):
            i = tuple(i)
            q = Vector((float(x[i]), float(y[i]), float(z[i])))
            ort, n, _, _ = alt.bvh.find_nearest(q, 0.05)
            if ort is not None:
                g = (q - ort).length
                aus[i] = r[i] * (1 - w[i]) + w[i] * (g if (q - ort).dot(n) >= 0 else -g)
        return aus
    grob = E.MODUS == 'sheets'                      # dort sind keine einzelnen Schuppen zu sehen
    rumpf = rumpf_netz(schwanz_dazu, *((0.0036,) if grob else ()))
    co, _ = F.punkte(rumpf)
    unten = np.nonzero(co[:, 2] < 1.0)[0]
    a = rumpf.data.color_attributes['farbe']
    haut = np.array(E.farbe('haut_hell'))
    for i, c in zip(unten, _toene(co[unten], L.HAUT5)):
        if np.abs(c - haut).max() > 1e-4:
            a.data[int(i)].color = (*c, 1.0)
    alt.gewichte(rumpf, skelett)
    E.log(F.gewichte_glaetten(rumpf, 1.00, F.HALS_SCHNITT, arm_punkte))
    if grob:
        F.duenner(rumpf, 40000)                     # erst nach dem Glaetten: ausgeduennt sind die Kanten ungleich lang, dann wird es fleckig
    K.E = E
    kopf = F.kopf_bauen(m, arm, h=0.0018, punkte_ziel=60000 if grob else 400000)      # nicht ausduennen: sonst verschmieren die Schuppen
    F.kopf_gewichte(kopf, m, alt, skelett)
    vernaehen(rumpf, kopf)                          # die Schuppen laufen ueber die Naht am Hals
    K.schuppen(kopf, m)
    if grob:
        kiefer_dunkel(kopf)
    gesicht = gesicht_dazu(kopf, skelett) + [zunge_bauen(skelett)]
    if not grob:
        gesicht.append(K.maulhaut(m, skelett))      # nur im Menue geht das Maul so weit auf
    # alter Koerper: nur der Schwanz bleibt
    co, _ = F.punkte(koerper)
    F.farbe_setzen(koerper, F.WW.mische(np.zeros((len(co), 3)), np.zeros(3), np.zeros(len(co))))
    me = koerper.data
    toene = np.array([E.farbe(mt.name) for mt in me.materials])
    summe, zahl = np.zeros((len(co), 3)), np.zeros(len(co))
    for p in me.polygons:
        for v in p.vertices:
            summe[v] += toene[p.material_index]
            zahl[v] += 1
    F.farbe_setzen(koerper, summe / np.maximum(zahl, 1)[:, None])
    F.beschneiden(koerper, lambda c: c[:, 2] > 0.860)
    n = len(koerper.data.vertices)
    bpy.context.view_layer.objects.active = koerper
    mo = koerper.modifiers.new('duenn', 'DECIMATE')
    mo.ratio = min(1.0, 42000 / n)
    koerper.modifiers.move(len(koerper.modifiers) - 1, 0)
    bpy.ops.object.select_all(action='DESELECT')
    koerper.select_set(True)
    bpy.ops.object.modifier_apply(modifier='duenn')
    haende = []
    for s, e in ((1, '.L'), (-1, '.R')):
        h = hand_netz(s)
        L._alle(h, 'hand' + e)
        haende.append(h)
    bpy.ops.object.select_all(action='DESELECT')
    for o in [kopf] + haende:
        o.select_set(True)
    koerper.select_set(True)
    bpy.context.view_layer.objects.active = koerper
    bpy.ops.object.join()
    koerper.data.polygons.foreach_set('use_smooth', [True] * len(koerper.data.polygons))
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    E.log('  feiner Koerper: %d Punkte, %d ohne Gewicht (Schwanz vorher %d)' % (len(koerper.data.vertices), leer, n))
    bpy.context.view_layer.update()
    neu = E.Haut(koerper)
    teile = [koerper] + gesicht
    haar = haar_bauen(neu, skelett)
    teile += haar + reif_bauen(skelett, haar + [koerper])
    teile += armreife_bauen(skelett)
    schub = Matrix.Translation(L.VERSATZ)
    for o in teile:
        o.data.transform(schub)
    skelett.data.transform(schub)
    bpy.context.view_layer.update()
    skelett.hide_render = True
    if E.MODUS in ('sheets', 'bild', 'entwurf'):
        fuer_sheets(teile)
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.vertices)) for o in teile))
    figur = Figur(skelett, koerper, arm_punkte, L.HUEFTE, L.KNIE, L.KNOECHEL, {o.name: o for o in teile})
    figur.schulterhub = B.SCHULTERHUB
    return figur
