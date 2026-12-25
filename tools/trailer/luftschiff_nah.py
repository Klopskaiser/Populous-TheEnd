# -*- coding: utf-8 -*-
"""Trailer Nr. 5: das Luftschiff fuer die Naehe. Grundmasse, Dampfmaschine und Schraube wie im Spiel (assets/models/units/airship.glb),
dazu ein runder, bemalter Ballon mit Tauwerk, ein Korb aus Brettern mit Gelaender, Schilden und Laternen.

    blender-launcher.exe --background --factory-startup --python luftschiff_nah.py -- <ziel.glb>      Protokoll: <ziel.glb>.txt

Masse in Spielkoordinaten (x rechts, y hoch, z = Bug), wie tools/fahrzeuge/LIESMICH.md. Die Stammesfarbe ist STAMM (Rot = zweiter Stamm)."""
import math
import os
import sys
import traceback

import bpy
import numpy as np

ZIEL = sys.argv[sys.argv.index('--') + 1]
SPIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'models', 'units')
STAMM = (0.50, 0.045, 0.030)
CREME = (0.80, 0.66, 0.42)
DUNKEL = (0.16, 0.022, 0.020)

# Ballon: Mitte, Halbachsen, Bahnen rundum
MITTE = np.array((0.0, 3.17, 0.0))
HALB = np.array((1.30, 0.76, 1.72))
BAHNEN = 14


def g(p):
    """Spiel (x, y, z) -> Blender (x, -z, y)"""
    p = np.asarray(p, dtype=float)
    return np.stack((p[..., 0], -p[..., 2], p[..., 1]), -1)


def ballon_punkt(u, v, fuer_farbe=False):
    """u rundum (0 oben, 0.25 = +x, 0.5 unten), v laengs (0 = Bug, 1 = Heck)."""
    a, b = 2 * np.pi * u, np.pi * v
    hoch = lambda x, e: np.sign(x) * np.abs(x) ** e  # noqa: E731
    r = np.abs(np.sin(b)) ** 0.80
    x, y, z = r * hoch(np.sin(a), 0.92), r * hoch(np.cos(a), 0.92), hoch(np.cos(b), 0.86)
    if not fuer_farbe:
        wulst = 1.0 - 0.030 * np.abs(np.cos(np.pi * u * BAHNEN)) ** 6 * np.minimum(1.0, r * 1.6)        # Naehte ziehen den Stoff ein
        x, y = x * wulst, y * wulst
    # das Heck laeuft etwas schmaler aus
    duenn = 1.0 - 0.16 * np.clip(-z, 0, 1) ** 2
    return np.stack((x * duenn, y * duenn, z), -1) * HALB + MITTE


def spirale(x, y, radius, gang, dicke):
    """1 auf der gemalten Linie."""
    r, w = np.hypot(x, y), np.arctan2(y, x)
    lage = r / gang - w / (2 * np.pi)
    d = np.abs(lage - np.round(lage)) * gang
    return np.clip((dicke - d) / 0.006 + 0.5, 0, 1) * (r < radius) * (r > gang * 0.15)


def rauschen(n, m, zelle, saat):
    r = np.random.default_rng(saat)
    k = r.random((n // zelle + 2, m // zelle + 2))
    y, x = np.arange(n) / zelle, np.arange(m) / zelle
    j, i = y.astype(int), x.astype(int)
    fy, fx = (y - j)[:, None], (x - i)[None]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = k[j][:, i] * (1 - fx) + k[j][:, i + 1] * fx
    b = k[j + 1][:, i] * (1 - fx) + k[j + 1][:, i + 1] * fx
    return a * (1 - fy) + b * fy


def ballon_malen(breit=3072, hoch=2048):
    """Bild: Zeile = v (laengs), Spalte = u (rundum)."""
    u, v = np.meshgrid((np.arange(breit) + .5) / breit, (np.arange(hoch) + .5) / hoch)
    p = ballon_punkt(u, v, True) - MITTE
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    farbe = np.empty((hoch, breit, 3)); farbe[:] = STAMM
    fleck = rauschen(hoch, breit, 256, 1) * .5 + rauschen(hoch, breit, 96, 2) * .3 + rauschen(hoch, breit, 24, 3) * .2
    farbe *= (0.72 + 0.56 * fleck)[..., None]

    def male(maske, ton, kraft=0.92):
        m = (np.clip(maske, 0, 1) * kraft * (0.62 + 0.55 * rauschen(hoch, breit, 12, 9)).clip(0, 1))[..., None]   # abgewetzte Farbe
        farbe[:] = farbe * (1 - m) + np.array(ton) * m
    # Flanken: Reihe von Spiralen zwischen zwei Baendern, wie die Wirbel auf dem Ballon im Spiel
    seite = np.abs(x) / HALB[0]
    flanke = np.clip((np.abs(z) < 1.18) * 1.0, 0, 1) * (seite > 0.45)
    for oben in (0.40, -0.36):
        male(flanke * np.clip((0.032 - np.abs(y - oben)) / 0.006 + .5, 0, 1), CREME)
        male(flanke * np.clip((0.014 - np.abs(y - oben - (0.065 if oben > 0 else -0.065))) / 0.006 + .5, 0, 1), DUNKEL)
    for i in range(-1, 2):
        male(flanke * spirale((z - i * 0.78) * np.sign(x), y - 0.02, 0.33, 0.118, 0.030), CREME)
    for i in range(-2, 2):
        zz, yy = z - (i + .5) * 0.78, np.abs(y - 0.02)
        male(flanke * np.clip((0.075 - np.abs(zz) - yy * 0.35) / 0.008, 0, 1), DUNKEL)
    # Bug und Heck: grosse Spirale mit Strahlen
    for s in (1, -1):
        stirn = (z * s > 0.9) * 1.0
        yy = y / HALB[1] * 0.92
        xx = x / HALB[0] * 1.15
        r, w = np.hypot(xx, yy), np.arctan2(yy, xx)
        male(stirn * spirale(xx * s, yy, 0.40, 0.135, 0.036), CREME)
        strahl = np.abs(((w / (2 * np.pi) * 16) % 1) - .5) * 2
        male(stirn * np.clip((0.62 - strahl - (r - 0.46) * 2.6) / 0.05, 0, 1) * (r > 0.455) * (r < 0.70), CREME)
        male(stirn * np.clip((0.016 - np.abs(r - 0.435)) / 0.006 + .5, 0, 1), DUNKEL)
    # Naehte: dunkle Rinne, helle Stiche; quer dazu Stossnaehte
    n = np.abs(((u * BAHNEN + 0.5) % 1) - 0.5) / BAHNEN * 6.6 * np.sin(np.pi * v)          # Abstand in m
    farbe *= (1 - 0.55 * np.exp(-(n / 0.012) ** 2) - 0.20 * np.exp(-(n / 0.05) ** 2))[..., None]
    stich = (np.abs(n - 0.022) < 0.004) * ((v * 260) % 1 < 0.55)
    farbe[:] = np.where(stich[..., None], np.array(CREME) * 0.7, farbe)
    quer = np.abs(((v * 7) % 1) - .5) / 7 * 5.2
    farbe *= (1 - 0.35 * np.exp(-(quer / 0.010) ** 2))[..., None]
    # Flicken
    r = np.random.default_rng(5)
    for _ in range(26):
        cu, cv = r.random(), r.uniform(.12, .88); bu, bv = r.uniform(.008, .020), r.uniform(.012, .030)
        du, dv = np.abs(u - cu) / bu, np.abs(v - cv) / bv
        innen = np.maximum(du, dv)
        ton = np.array((0.42, 0.10, 0.05)) * r.uniform(.6, 1.5) if r.random() < .7 else np.array(CREME) * .55
        farbe[:] = np.where((innen < 1)[..., None], farbe * .35 + ton * .65, farbe)
        rand = (np.abs(innen - .86) < .05) * ((u * 900 + v * 700) % 1 < .5)
        farbe[:] = np.where(rand[..., None], np.array(CREME) * .6, farbe)
    # Gewebe, Russ zum Heck und Schmutz unten
    farbe *= (0.93 + 0.14 * np.random.default_rng(3).random((hoch, breit)))[..., None]
    russ = np.clip((v - 0.55) / 0.45, 0, 1) * np.clip(-y / HALB[1] + 0.35, 0, 1) * (0.5 + fleck)
    farbe *= (1 - 0.55 * np.clip(russ, 0, 1))[..., None]
    return np.clip(farbe, 0, 1)


def bild(name, farbe):
    h, b = farbe.shape[:2]
    s = np.where(farbe < 0.0031308, farbe * 12.92, 1.055 * np.clip(farbe, 0.0031308, 1) ** (1 / 2.4) - 0.055)
    im = bpy.data.images.new(name, b, h)
    voll = np.ones((h, b, 4), np.float32); voll[..., :3] = s
    im.pixels.foreach_set(voll.ravel())                                                   # Zeile 0 = unten = v 0
    im.filepath_raw = ZIEL + '.' + name + '.png'; im.file_format = 'PNG'; im.save(); im.pack()
    return im


def stoff(name, farbe=None, im=None, rau=0.85, metall=0.0, glut=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    k = m.node_tree; e = next(n for n in k.nodes if n.type == 'BSDF_PRINCIPLED')
    e.inputs['Roughness'].default_value = rau; e.inputs['Metallic'].default_value = metall
    if im:
        t = k.nodes.new('ShaderNodeTexImage'); t.image = im
        k.links.new(t.outputs['Color'], e.inputs['Base Color'])
    else:
        e.inputs['Base Color'].default_value = (*farbe, 1)
    if glut:
        e.inputs['Emission Color'].default_value = (*glut, 1); e.inputs['Emission Strength'].default_value = 1.0
    return m


class Teil:
    """Sammelt Flaechen eines Stoffs."""

    def __init__(self, name, material, glatt=False):
        self.name, self.material, self.glatt = name, material, glatt
        self.p, self.f, self.uv = [], [], []

    def netz(self, p, f, uv=None):
        n = len(self.p)
        self.p += [tuple(q) for q in p]; self.f += [tuple(i + n for i in q) for q in f]
        self.uv += [tuple(q) for q in uv] if uv is not None else [(0, 0)] * len(p)

    def kiste(self, a, b, dreh=None, uvm=0.9, versatz=0.0):
        """Achsparalleles Brett; die Maserung laeuft laengs."""
        a, b = np.minimum(a, b).astype(float), np.maximum(a, b).astype(float)
        lang = int(np.argmax(b - a)); mitte = (a + b) / 2
        for ax in range(3):
            for s in (0, 1):
                i, j = [k for k in range(3) if k != ax]
                ecken = []
                for q, w in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    p = np.zeros(3); p[ax] = (a, b)[s][ax]; p[i] = (a, b)[q][i]; p[j] = (a, b)[w][j]; ecken.append(p)
                quer = i if j == lang else j
                l = lang if lang != ax else i
                uv = [(p[quer] * uvm + versatz * 0.37, p[l] * uvm + versatz) for p in ecken]
                if dreh is not None:
                    ecken = [mitte + dreh @ (p - mitte) for p in ecken]
                fl = (0, 1, 2, 3)
                n = np.cross(ecken[1] - ecken[0], ecken[2] - ecken[0])
                if n @ (np.mean(ecken, 0) - mitte) < 0:
                    fl = (3, 2, 1, 0)
                self.netz(ecken, [fl], uv)

    def rohr(self, punkte, r, n=8, uvm=3.0, zu=True):
        """Rohr oder Tau entlang der Punkte; r darf je Punkt verschieden sein."""
        q = np.asarray(punkte, float); m = len(q); r = np.broadcast_to(r, m)
        t = np.gradient(q, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
        n0 = np.cross(t[0], (0, 1, 0) if abs(t[0][1]) < .9 else (1, 0, 0)); n0 /= np.linalg.norm(n0)
        weg = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))))
        p, uv = [], []
        for i in range(m):
            n0 = n0 - t[i] * (n0 @ t[i]); n0 /= np.linalg.norm(n0); b0 = np.cross(t[i], n0)
            for k in range(n + 1):
                w = 2 * math.pi * k / n
                p.append(q[i] + r[i] * (math.cos(w) * n0 + math.sin(w) * b0)); uv.append((k / n * .25, weg[i] * uvm))
        f = [(i * (n + 1) + k, i * (n + 1) + k + 1, (i + 1) * (n + 1) + k + 1, (i + 1) * (n + 1) + k) for i in range(m - 1) for k in range(n)]
        if zu:
            f += [tuple(range(n))[::-1], tuple((m - 1) * (n + 1) + k for k in range(n))]
        self.netz(p, f, uv)

    def fertig(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(q) for q in g(self.p)], [], self.f)
        lage = me.uv_layers.new(name='UVMap')
        ecken = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', ecken)
        lage.data.foreach_set('uv', np.array(self.uv, np.float32)[ecken].ravel())
        me.materials.append(self.material)
        me.polygons.foreach_set('use_smooth', [self.glatt] * len(me.polygons))
        me.validate(); me.update()
        ob = bpy.data.objects.new(self.name, me); bpy.context.collection.objects.link(ob)
        return ob


def bauen():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SPIEL, 'airship.glb'))
    for n in ('Hull', 'Flag'):
        bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)
    holz = stoff('holz', im=bpy.data.images.load(os.path.join(SPIEL, 'airship_holz.png')))
    balken = stoff('balken', im=bpy.data.images.load(os.path.join(SPIEL, 'airship_holz_glatt.png')))
    eisen = stoff('beschlag', (0.09, 0.09, 0.10), rau=0.45, metall=0.7)
    messing = stoff('messing_nah', (0.60, 0.38, 0.12), rau=0.35, metall=0.8)
    tau = stoff('tau', (0.36, 0.25, 0.14), rau=0.95)
    rot, creme = stoff('schild_rot', STAMM, rau=0.6), stoff('schild_creme', CREME, rau=0.6)
    licht = stoff('laterne', (1.0, 0.62, 0.20), glut=(1.0, 0.55, 0.16))
    fertig = []

    # Ballon
    nu, nv = BAHNEN * 14, 110
    u, v = np.meshgrid(np.arange(nu + 1) / nu, np.arange(nv + 1) / nv)
    b = Teil('Balloon', stoff('ballon', im=bild('ballon', ballon_malen()), rau=0.72), True)
    f = [(j * (nu + 1) + i, (j + 1) * (nu + 1) + i, (j + 1) * (nu + 1) + i + 1, j * (nu + 1) + i + 1) for j in range(nv) for i in range(nu)]
    b.netz(ballon_punkt(u, v).reshape(-1, 3), f, np.stack((u, v), -1).reshape(-1, 2))
    fertig.append(b)

    def aussen(u, v, ab=0.012):
        p = ballon_punkt(np.asarray(u, float), np.asarray(v, float), True)
        w = (p - MITTE) / HALB ** 2
        return p + ab * w / np.linalg.norm(w, axis=-1)[..., None]
    # Tauwerk: Ringe quer, von ihnen haengen die Seile zum Korb
    t = Teil('Ropes', tau, True)
    ring = np.linspace(0, 1, 61)
    lagen = (0.20, 0.36, 0.50, 0.64, 0.80)
    for v0 in lagen:
        t.rohr(aussen(ring, np.full(61, v0)), 0.013, 6, zu=False)
    for s in (1, -1):
        um = 0.25 if s > 0 else 0.75
        laengs = np.linspace(0.12, 0.88, 40)
        t.rohr(aussen(np.full(40, um + s * 0.055), laengs), 0.016, 6)
        for i, v0 in enumerate((0.20, 0.28, 0.36, 0.43, 0.50, 0.57, 0.64, 0.72, 0.80)):
            o = aussen(um + s * 0.055, v0)
            unten = np.array((s * 0.70, 0.90, 1.30 - 2.60 * i / 8))
            w = np.linspace(0, 1, 9)[:, None]
            seil = o * (1 - w) + unten * w
            t.rohr(seil, 0.0075, 5)
    # Korb: Bretter mit Fugen, Pfosten, Handlauf
    r = np.random.default_rng(2)
    k = Teil('Basket', holz); bk = Teil('Beams', balken); e = Teil('Iron', eisen)
    for i in range(9):                                                                     # Boden
        x0 = -0.68 + i * 1.36 / 9
        k.kiste((x0 + .004, 0.555, -1.36), (x0 + 1.36 / 9 - .004, 0.60 + r.uniform(-.003, .002), 1.36), versatz=r.random() * 5)
    for zeile in range(3):
        y0 = 0.565 + zeile * 0.112
        for s in (1, -1):
            for a, b_ in ((-1.38, -0.30), (-0.29, 0.62), (0.63, 1.38)) if zeile % 2 else ((-1.38, 0.10), (0.11, 1.38)):
                tief = r.uniform(-.004, .004)
                k.kiste((s * (0.690 + tief), y0, a), (s * (0.728 + tief), y0 + 0.106, b_), versatz=r.random() * 5)
            tief = r.uniform(-.004, .004)
            k.kiste((-0.728, y0, s * (1.375 + tief)), (0.728, y0 + 0.106, s * (1.413 + tief)), versatz=r.random() * 5)
    for s in (1, -1):
        for z in (-1.40, -0.70, 0.0, 0.70, 1.40):
            ecke = abs(z) > 1.3
            bk.kiste((s * 0.725, 0.50, z - .035), (s * 0.785, 1.16 if not ecke else 1.26, z + .035), versatz=r.random() * 5)
            e.kiste((s * 0.722, 0.60, z - .040), (s * 0.790, 0.625, z + .040)); e.kiste((s * 0.722, 0.84, z - .040), (s * 0.790, 0.862, z + .040))
        bk.kiste((s * 0.715, 1.13, -1.44), (s * 0.790, 1.175, 1.44), versatz=r.random() * 5)      # Handlauf
        bk.kiste((s * 0.700, 0.895, -1.42), (s * 0.750, 0.925, 1.42), versatz=r.random() * 5)     # Bordkante
        t.rohr([(s * 0.755, 1.02 - 0.03 * math.sin(math.pi * ((q * 4) % 1)), -1.40 + 2.8 * q) for q in np.linspace(0, 1, 33)], 0.010, 6)
        for z in (-1.40, 1.40):                                                           # Eckmasten bis unter den Ballon
            bk.rohr([(s * 0.755, 1.2, z), (s * 0.745, 1.9, z * 0.99), (s * 0.70, 2.72, z * 0.92)], (0.034, 0.030, 0.024), 10)
    for z in (1.44, -1.44):
        if z > 0:
            bk.kiste((-0.79, 1.13, z - .035), (0.79, 1.175, z + .035), versatz=1.3)
        bk.kiste((-0.74, 0.895, z - .03), (0.74, 0.925, z + .02), versatz=2.1)
    for x in (-0.45, 0.45):
        bk.kiste((x - .05, 0.47, -1.44), (x + .05, 0.553, 1.62), versatz=3 + x)
        e.kiste((x - .056, 0.462, 1.56), (x + .056, 0.560, 1.66))
    # Rammsporn am Bug
    bk.rohr([(0, 0.62, 1.38), (0, 0.66, 1.75), (0, 0.74, 2.02)], (0.055, 0.050, 0.040), 12)
    e.rohr([(0, 0.73, 1.98), (0, 0.75, 2.06), (0, 0.80, 2.22), (0, 0.87, 2.38)], (0.052, 0.050, 0.026, 0.003), 12)
    # Schilde an der Bordwand
    sr, sc, buckel = Teil('Shields', rot, True), Teil('ShieldRims', creme, True), Teil('Bosses', messing, True)
    for s in (1, -1):
        for i, z in enumerate((-1.05, -0.35, 0.35, 1.05)):
            def scheibe(teil, r0, r1, x0, x1, n=28):
                p = []
                for q in range(n):
                    w = 2 * math.pi * q / n
                    p += [(s * (0.795 + x0), 0.80 + r0 * math.cos(w), z + r0 * math.sin(w)), (s * (0.795 + x1), 0.80 + r1 * math.cos(w), z + r1 * math.sin(w))]
                f = [(2 * q, 2 * ((q + 1) % n), 2 * ((q + 1) % n) + 1, 2 * q + 1) for q in range(n)]
                teil.netz(p, f if s < 0 else [x[::-1] for x in f])
            a, b_ = (sr, sc) if i % 2 else (sc, sr)
            scheibe(a, 0.215, 0.135, 0.012, 0.030); scheibe(b_, 0.135, 0.055, 0.030, 0.042)
            scheibe(e, 0.232, 0.232, -0.004, 0.018); scheibe(e, 0.232, 0.212, 0.018, 0.022)
            for a0, b0 in ((0, 1), (1, 2), (2, 3), (3, 4)):
                w0, w1 = math.pi / 2 * a0 / 4, math.pi / 2 * b0 / 4
                scheibe(buckel, 0.058 * math.cos(w0), 0.058 * math.cos(w1) + 1e-4, 0.040 + 0.045 * math.sin(w0), 0.040 + 0.045 * math.sin(w1), 16)
    # Laternen: zwei am Bug, eine am Heck
    glas = Teil('Lantern', licht, True)
    for x, y, z in ((0.755, 1.62, 1.62), (-0.755, 1.62, 1.62), (0.60, 1.62, -1.60)):
        e.rohr([(x, y + .22, z - .24 * np.sign(z)), (x, y + .25, z - .10 * np.sign(z)), (x, y + .19, z)], 0.008, 6)
        glas.rohr([(x, y - .055, z), (x, y - .02, z), (x, y + .04, z), (x, y + .075, z)], (0.036, 0.050, 0.050, 0.034), 12)
        e.rohr([(x, y + .072, z), (x, y + .10, z), (x, y + .15, z)], (0.066, 0.044, 0.008), 10)
        e.rohr([(x, y - .085, z), (x, y - .055, z)], (0.040, 0.056), 10)
        for q in range(4):
            w = math.pi / 4 + math.pi / 2 * q
            e.rohr([(x + .056 * math.cos(w), y - .06, z + .056 * math.sin(w)), (x + .056 * math.cos(w), y + .08, z + .056 * math.sin(w))], 0.005, 5)
    for teil in [*fertig, t, k, bk, e, sr, sc, buckel, glas]:
        teil.fertig()
    bpy.ops.export_scene.gltf(filepath=ZIEL, export_format='GLB', export_yup=True, export_apply=True, export_animations=False)
    return sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')


with open(ZIEL + '.txt', 'w', encoding='utf-8') as protokoll:
    try:
        protokoll.write('%d Flaechen\nfertig\n' % bauen())
    except Exception:
        protokoll.write(traceback.format_exc() + '\nABBRUCH\n')
