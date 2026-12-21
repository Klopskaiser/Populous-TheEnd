"""Dampfpanzer (Nutzervorgabe 2026-12-20): zwei Fahrzeugmodelle komplett aus Code, im Stil
des Bolzenwerfers (bolzenwerfer_turm_bauen.py; Texturen, Teil, flaeche, dreh, kasten ... sind
von dort uebernommen). Nur Modelle, kein Spielcode; Vertrag in LIESMICH.md, "Dampfpanzer".

Aufruf (Blender im Hintergrund, siehe LIESMICH.md):
    blender --background --factory-startup --python dampfpanzer_bauen.py -- [bolzen|kanone|alle] [nur-modell]

Ausgang:   ../../assets/models/units/steam_tank_crossbow.glb, steam_tank_cannon.glb
Texturen:  texturen_dampfpanzer/*.png
Protokoll: bau_protokoll_dampfpanzer.txt neben diesem Skript
Bilder:    bilder_dampfpanzer/blender_<bolzen|kanone>_*.png (ohne "nur-modell")

Beide Panzer: geschlossener Rumpf aus Bohlen mit Eisenkanten, Baendern, Sehschlitzen und einem
Rammbalken mit Eisenspitzen vorn (Besatzung innen), Dampfkessel mit gezackt gekroentem
Schornstein, Bohlenraeder mit Eisenreifen, Eisenspangen und Dornen, liegender Dampfzylinder mit
Kreuzkopf und Pleuel auf die Kurbel der Schwungradwelle, Riemen von der Kurbelwelle auf eine
Antriebsscheibe an der Radachse, die Waffe auf einem Drehturm mit Neigeknoten (Elevation).
  bolzen  Bolzenwerferpanzer: Hochrad (vorn gross, hinten klein), stehender Kessel, Armbrust mit
          Spanntrieb (Kurbelrad, Pleuel, Schieber) und Klappmagazin nach dem Vertrag von FlakRig
  kanone  Kanonenpanzer: vier gleich grosse Raeder, liegender Querkessel mit zwei Schornsteinen,
          Bombarde aus geschmiedeten Staeben auf einem Holzschlitten, der auf der Rohrwiege
          zuruecklaeuft

Alle Masse in SPIELKOORDINATEN: x quer (+x = links), y hoch, z vorn, Meter, Ursprung am Boden
in der Mitte. Erst beim Schreiben der Netze wird nach Blender umgerechnet
(Spiel (x, y, z) -> Blender (x, -z, y)).
"""
import bpy
import bmesh
import sys
import os
import math
import zlib
import struct
import traceback
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.normpath(os.path.join(HIER, '..', '..', 'assets', 'models', 'units'))
TEX = os.path.join(HIER, 'texturen_dampfpanzer')
BILDER = os.path.join(HIER, 'bilder_dampfpanzer')
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
WAHL = ARGS[0] if ARGS and ARGS[0] in ('bolzen', 'kanone', 'alle') else 'alle'
MIT_BILDERN = 'nur-modell' not in ARGS

_log = open(os.path.join(HIER, 'bau_protokoll_dampfpanzer.txt'), 'w', encoding='utf-8')


def log(*teile):
    _log.write(' '.join(str(t) for t in teile) + '\n')
    _log.flush()


# =============================================================================
# Texturen (kachelbar, auf 256 px gerechnet; Rauschen wie in tools/gebaeude)
# =============================================================================

N = 256
FY = (np.fft.fftfreq(N) * N)[:, None]
FX = (np.fft.fftfreq(N) * N)[None, :]
YY, XX = np.mgrid[0:N, 0:N] / N           # Zeile 0 = oberer Bildrand
ZX = (XX - 0.5) * 2
ZY = -(YY - 0.5) * 2
ZR = np.sqrt(ZX * ZX + ZY * ZY)


def farbe(r, g, b):
    return np.array([r, g, b], dtype=float) / 255.0


def rausch(rng, fx, fy=None):
    """Kachelbares Rauschen, Mittel 0, Streuung 1; fx gross und fy klein gibt
    senkrechte Streifen (Maserung entlang v)."""
    fy = fx if fy is None else fy
    w = rng.standard_normal((N, N))
    m = np.exp(-0.5 * ((FX / fx) ** 2 + (FY / fy) ** 2))
    r = np.real(np.fft.ifft2(np.fft.fft2(w) * m))
    r -= r.mean()
    return r / (r.std() + 1e-9)


def fbm(rng, f0, okt=4):
    s = np.zeros((N, N))
    a = 1.0
    for o in range(okt):
        s += a * rausch(rng, f0 * 2 ** o)
        a *= 0.5
    return s / s.std()


def glatt(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mische(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def tex_holz(rng, n=3, basis=(126, 82, 51), fugen=True):
    """Bohlen entlang v im warmen Braun der Feuerramme: Maserung, dunkle Risse,
    helle abgegriffene Stellen, dunkle Fugen mit heller Kante."""
    k = np.floor(XX * n).astype(int) % n
    fu = XX * n - np.floor(XX * n)
    col = farbe(*basis) * (0.84 + 0.30 * rng.random((n, 1)))[k]
    col = col * (1 + 0.12 * rausch(rng, 64, 3) + 0.05 * rausch(rng, 150, 10))[..., None]
    ader = np.sin((XX * 9 * n + 0.9 * rausch(rng, 4, 2.5) + 2.0 * rng.random(n)[k]) * 2 * math.pi)
    col = col * (1 - 0.13 * glatt(0.55, 1.0, ader))[..., None]
    col = mische(col, farbe(178, 124, 80), glatt(0.9, 2.2, rausch(rng, 26, 3)) * 0.42)
    col = mische(col, farbe(44, 26, 16), glatt(1.8, 2.4, rausch(rng, 96, 2.2)) * 0.9)
    if fugen:
        rand = np.minimum(fu, 1 - fu)
        col = mische(col, farbe(182, 130, 86), glatt(0.16, 0.07, rand) * 0.30)
        col = mische(col, farbe(34, 21, 14), glatt(0.05, 0.018, rand))
        stoss = rng.random(n)[k]
        d = np.abs(YY - stoss)
        d = np.minimum(d, 1 - d)
        col = mische(col, farbe(38, 24, 16), glatt(0.010, 0.004, d))
    return col


def _eisen_grund(rng, basis=(52, 52, 58)):
    col = np.ones((N, N, 3)) * farbe(*basis)
    col = col * (1 + 0.10 * fbm(rng, 6, 4))[..., None]
    col = mische(col, farbe(112, 112, 122), glatt(1.3, 2.4, rausch(rng, 80, 7)) * 0.5)
    return mische(col, farbe(98, 60, 40), glatt(1.5, 2.4, rausch(rng, 20)) * 0.45)


def tex_eisen(rng):
    return _eisen_grund(rng)


def tex_eisenband(rng):
    """Eisenband quer zu v: oben helle, unten dunkle Kante, in der Mitte eine Niete je
    Kachel (eine Kachel = zwei Bandbreiten)."""
    col = _eisen_grund(rng, (50, 50, 56))
    col = mische(col, farbe(132, 132, 142), glatt(0.16, 0.04, YY) * 0.75)
    col = mische(col, farbe(26, 26, 30), glatt(0.84, 0.97, YY) * 0.8)
    r = np.sqrt(((XX - 0.5) / 0.085) ** 2 + ((YY - 0.5) / 0.17) ** 2)
    col = mische(col, farbe(30, 30, 34), glatt(1.35, 1.0, r) * 0.8)
    kopf = glatt(1.0, 0.75, r)
    niete = farbe(104, 104, 114) * (1.0 + 0.5 * np.clip(0.5 - YY, -0.2, 0.2) / 0.17)[..., None]
    return mische(col, niete, kopf)


def tex_kessel(rng):
    """Kesselblech: dunkel, genietete Naehte (senkrecht zweimal, waagerecht einmal je Kachel)."""
    col = _eisen_grund(rng, (40, 43, 50))
    for mitte, feld, quer in ((0.25, XX, YY), (0.75, XX, YY), (0.5, YY, XX)):
        d = np.abs(feld - mitte)
        col = mische(col, farbe(22, 23, 27), glatt(0.014, 0.004, d))
        col = mische(col, farbe(92, 96, 108), glatt(0.03, 0.018, np.abs(d - 0.022)) * 0.35)
        reihe = np.abs(((quer * 8) % 1.0) - 0.5) / 8
        r = np.sqrt((np.abs(d - 0.05)) ** 2 + reihe ** 2)
        col = mische(col, farbe(104, 108, 120), glatt(0.022, 0.012, r))
    return col


def tex_messing(rng):
    col = np.ones((N, N, 3)) * farbe(176, 134, 58)
    col = col * (1 + 0.08 * fbm(rng, 5, 4))[..., None]
    col = mische(col, farbe(108, 80, 38), glatt(0.6, 1.9, rausch(rng, 14)) * 0.55)
    return mische(col, farbe(226, 194, 112), glatt(1.2, 2.3, rausch(rng, 70, 6)) * 0.6)


def tex_riemen(rng):
    """Heller Rohhautriemen entlang v (Nutzervorgabe 2026-12-12: hebt sich vom Holz ab):
    dunkle Naehte an beiden Kanten, viermal je Kachel eine dunkle Querfuge (daran sieht
    man ihn laufen)."""
    col = np.ones((N, N, 3)) * farbe(218, 208, 186)
    col = col * (1 + 0.06 * fbm(rng, 7, 3) + 0.04 * rausch(rng, 30, 90))[..., None]
    rand = np.minimum(XX, 1 - XX)
    col = mische(col, farbe(150, 130, 100), glatt(0.10, 0.02, rand) * 0.7)
    stich = (np.abs(rand - 0.17) < 0.035) & (((YY * 16) % 1.0) < 0.55)
    col = mische(col, farbe(92, 66, 42), stich.astype(float) * 0.85)
    t = (YY * 4) % 1.0
    col = mische(col, farbe(160, 138, 106), glatt(0.16, 0.06, np.abs(t - 0.5)) * 0.8)
    return mische(col, farbe(70, 50, 34), glatt(0.035, 0.015, np.abs(t - 0.5 - 0.19)))


def tex_sehne(rng):
    col = np.ones((N, N, 3)) * farbe(204, 178, 122)
    drall = ((XX * 2 + YY * 6) % 1.0)
    col = mische(col, farbe(128, 100, 62), glatt(0.25, 0.0, np.abs(drall - 0.5)) * 0.7)
    return col * (1 + 0.06 * rausch(rng, 60))[..., None]


def tex_rad(rng):
    """Radscheibe von der Seite (Bild auf die Scheibe gespannt): Bohlen, Eisenreifen mit
    Nieten, Nabe, zwei Querleisten."""
    col = tex_holz(rng, n=5, basis=(120, 78, 48))
    leiste = (np.abs(np.abs(ZY) - 0.42) < 0.085) & (ZR < 0.86)
    dunkler = tex_holz(rng, n=1, basis=(92, 58, 36), fugen=False)
    col = mische(col, np.rot90(dunkler), leiste.astype(float))
    kante = (np.abs(np.abs(np.abs(ZY) - 0.42) - 0.085) < 0.012) & (ZR < 0.86)
    col = mische(col, farbe(30, 19, 13), kante.astype(float) * 0.9)
    eisen = _eisen_grund(rng, (58, 58, 65))
    reif = glatt(0.83, 0.85, ZR)
    col = mische(col, eisen, reif)
    col = mische(col, farbe(24, 24, 28), glatt(0.025, 0.008, np.abs(ZR - 0.84)) * 0.9)
    col = mische(col, farbe(128, 128, 138), glatt(0.03, 0.01, np.abs(ZR - 0.975)) * 0.6)
    w = np.arctan2(ZY, ZX)
    for i in range(8):
        a = (i + 0.5) * math.pi / 4
        r = np.sqrt((ZX - 0.915 * math.cos(a)) ** 2 + (ZY - 0.915 * math.sin(a)) ** 2)
        col = mische(col, farbe(118, 118, 128), glatt(0.045, 0.028, r))
    col = mische(col, farbe(24, 20, 18), glatt(0.30, 0.265, ZR) * 0.9)
    col = mische(col, eisen * 1.1, glatt(0.265, 0.25, ZR))
    col = mische(col, farbe(26, 26, 30), glatt(0.03, 0.012, np.abs(ZR - 0.12)) * 0.8)
    return mische(col, farbe(126, 126, 136), glatt(0.10, 0.07, ZR) * 0.8)


def tex_bolzenstapel(rng):
    """Bolzen nebeneinander, Spitze oben (v = 1): runder Schaft, Messingspitze, rote Befiederung."""
    n = 5
    fu = XX * n - np.floor(XX * n)
    rund = 1.0 - (np.abs(fu - 0.5) * 2) ** 2
    schaft = farbe(150, 112, 68) * (1 + 0.08 * rausch(rng, 80, 4))[..., None]
    col = schaft * (0.45 + 0.75 * rund)[..., None]
    spitze = farbe(214, 176, 84) * (0.5 + 0.7 * rund)[..., None]
    col = mische(col, spitze, glatt(0.13, 0.10, YY))
    feder = farbe(168, 52, 40) * (0.55 + 0.6 * rund)[..., None]
    col = mische(col, feder, glatt(0.84, 0.87, YY))
    return mische(col, farbe(22, 15, 10), glatt(0.14, 0.05, np.minimum(fu, 1 - fu)))


def tex_bolzen(rng):
    """Ein Bolzen entlang v: Schaft, Messingspitze oben (v = 1), Befiederung unten."""
    col = np.ones((N, N, 3)) * farbe(96, 66, 40)
    col = col * (1 + 0.08 * rausch(rng, 60, 4))[..., None]
    col = mische(col, farbe(222, 184, 88), glatt(0.16, 0.12, YY))
    return mische(col, farbe(176, 54, 40), glatt(0.82, 0.86, YY))


def tex_glut(rng):
    n = fbm(rng, 5, 4)
    col = mische(farbe(255, 132, 30), farbe(255, 214, 96), glatt(-0.5, 1.2, n))
    return mische(col, farbe(130, 40, 10), glatt(-1.2, -2.0, n))


def tex_dunkel(rng):
    return np.ones((N, N, 3)) * farbe(22, 17, 14) * (1 + 0.2 * fbm(rng, 6, 3))[..., None]


def tex_tuch(rng):
    """Wimpel: helles Leinen (das Spiel multipliziert es mit der Stammesfarbe)."""
    col = np.ones((N, N, 3)) * farbe(236, 232, 222)
    gewebe = 0.5 + 0.5 * np.sin(XX * 2 * math.pi * 24) * np.sin(YY * 2 * math.pi * 24)
    col = col * (0.90 + 0.10 * gewebe)[..., None]
    return col * (1 + 0.05 * fbm(rng, 3, 3))[..., None]


# Name -> (Funktion, Pixel, Startwert)
TEXTUREN = {
    'holz': (tex_holz, 256, 11),
    'holz_glatt': (lambda rng: tex_holz(rng, n=1, basis=(118, 76, 46), fugen=False), 256, 12),
    'eisen': (tex_eisen, 64, 13),
    'eisenband': (tex_eisenband, 64, 14),
    'kessel': (tex_kessel, 128, 15),
    'messing': (tex_messing, 64, 16),
    'riemen': (tex_riemen, 64, 17),
    'sehne': (tex_sehne, 32, 18),
    'rad': (tex_rad, 256, 19),
    'bolzenstapel': (tex_bolzenstapel, 64, 20),
    'bolzen': (tex_bolzen, 32, 21),
    'glut': (tex_glut, 32, 22),
    'dunkel': (tex_dunkel, 32, 23),
    'tuch': (tex_tuch, 32, 24),
}

# Name -> (Textur, Meter je Kachel, Leuchtstaerke, beidseitig)
MATERIAL = {
    'holz': ('holz', 0.45, 0, False),
    'holz_glatt': ('holz_glatt', 0.40, 0, False),
    'eisen': ('eisen', 0.40, 0, False),
    'eisenband': ('eisenband', 0.20, 0, False),
    'kessel': ('kessel', 0.50, 0, False),
    'messing': ('messing', 0.30, 0, False),
    'riemen': ('riemen', 0.25, 0, True),
    'sehne': ('sehne', 0.10, 0, False),
    'rad': ('rad', 1.0, 0, False),
    'bolzenstapel': ('bolzenstapel', 0.15, 0, False),
    'bolzen': ('bolzen', 1.0, 0, False),
    'glut': ('glut', 0.3, 1.2, False),
    'dunkel': ('dunkel', 0.5, 0, True),
    'flag': ('tuch', 0.3, 0, True),
}


def png_schreiben(pfad, bild):
    """Eigener PNG-Schreiber: 8 bit, ohne Farbprofil (Godot verschluckt sich an ICC)."""
    a = (np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    roh = b''.join(b'\x00' + a[y].tobytes() for y in range(h))

    def stueck(typ, daten):
        return (struct.pack('>I', len(daten)) + typ + daten
                + struct.pack('>I', zlib.crc32(typ + daten) & 0xffffffff))
    with open(pfad, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n'
                + stueck(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + stueck(b'IDAT', zlib.compress(roh, 9)) + stueck(b'IEND', b''))


def texturen_bauen():
    os.makedirs(TEX, exist_ok=True)
    for alt in os.listdir(TEX):
        if alt.endswith('.png'):
            os.remove(os.path.join(TEX, alt))
    for name, (fn, px, saat) in sorted(TEXTUREN.items()):
        a = fn(np.random.default_rng(saat))
        k = N // px
        png_schreiben(os.path.join(TEX, name + '.png'), a.reshape(px, k, px, k, 3).mean(axis=(1, 3)))
    log('Texturen geschrieben nach', TEX)


def kachel(mat):
    return MATERIAL[mat][1]


def eingang(knoten, *namen):
    for n in namen:
        if n in knoten.inputs:
            return knoten.inputs[n]
    return None


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    tex, _, leucht, beidseitig = MATERIAL[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    m.use_backface_culling = not beidseitig
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    eingang(bsdf, 'Roughness').default_value = 0.9
    eingang(bsdf, 'Metallic').default_value = 0.0
    spec = eingang(bsdf, 'Specular IOR Level', 'Specular')
    if spec is not None:
        spec.default_value = 0.2
    img = bpy.data.images.load(os.path.join(TEX, tex + '.png'), check_existing=True)
    knoten = m.node_tree.nodes.new('ShaderNodeTexImage')
    knoten.image = img
    m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Base Color'))
    if leucht:
        m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Emission Color', 'Emission'))
        eingang(bsdf, 'Emission Strength').default_value = leucht
    return m


# =============================================================================
# Geometrie-Baukasten (Spielkoordinaten)
# =============================================================================

def B(p):
    """Spiel (x, y, z) -> Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def B_matrix(x, y, z, ort):
    """4x4-Blender-Matrix eines Knotens, dessen lokale SPIEL-Achsen (x, y, z) in
    Spielkoordinaten gegeben sind. Godot lokal (x, y, z) = Blender lokal (x, z, -y)."""
    m = Matrix.Identity(4)
    bx, by, bz = B(x), -B(z), B(y)
    for i in range(3):
        m[i][0], m[i][1], m[i][2] = bx[i], by[i], bz[i]
        m[i][3] = B(ort)[i]
    return m


def normale(pts):
    n = Vector((0, 0, 0))
    for i in range(len(pts)):
        a, c = pts[i], pts[(i + 1) % len(pts)]
        n.x += (a.y - c.y) * (a.z + c.z)
        n.y += (a.z - c.z) * (a.x + c.x)
        n.z += (a.x - c.x) * (a.y + c.y)
    return n


class Teil:
    """Sammelt Flaechen mit UV und Material; alle Punkte in Spielkoordinaten."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.mats = []
        self.m = Matrix.Identity(4)
        self.nr = 0

    def versatz(self):
        """Je Bauteil ein anderer Texturausschnitt, sonst sehen alle Balken gleich aus."""
        self.nr += 1
        return (self.nr * 0.37) % 1.0, (self.nr * 0.23) % 1.0

    def flaeche(self, pts, uvs, mat, aussen=None):
        welt = [self.m @ Vector(p) for p in pts]
        uvs = list(uvs)
        if aussen is not None:
            a = self.m.to_3x3() @ Vector(aussen)
            if normale(welt).dot(a) < 0:
                welt.reverse()
                uvs.reverse()
        if normale(welt).length < 1e-10:
            return None
        try:
            f = self.bm.faces.new([self.bm.verts.new(B(p)) for p in welt])
        except ValueError:
            return None
        if mat not in self.mats:
            self.mats.append(mat)
        f.material_index = self.mats.index(mat)
        f.smooth = True
        for schleife, uv in zip(f.loops, uvs):
            schleife[self.uv].uv = uv
        return f

    def objekt(self, name, welt=None, scharf=40):
        """Blender-Objekt mit der Knotenmatrix `welt` (Blender, Standard Einheit)."""
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        lose = [v for v in self.bm.verts if not v.link_faces]
        if lose:
            bmesh.ops.delete(self.bm, geom=lose, context='VERTS')
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for n in self.mats:
            me.materials.append(material(n))
        try:
            me.set_sharp_from_angle(angle=math.radians(scharf))
        except Exception as fehler:
            log('  set_sharp_from_angle fehlt:', fehler)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if welt is not None:
            me.transform(welt.inverted())
            ob.matrix_world = welt
        return ob


class trafo:
    """with trafo(t, M): alle Flaechen im Block werden mit M (Spielkoordinaten) versetzt."""

    def __init__(self, t, m):
        self.t, self.neu = t, m

    def __enter__(self):
        self.alt = self.t.m
        self.t.m = self.alt @ self.neu

    def __exit__(self, *a):
        self.t.m = self.alt


def rahmen(a, c, oben=(0, 1, 0)):
    """Matrix, deren z-Achse von a nach c zeigt; y moeglichst nach `oben`."""
    a, c = Vector(a), Vector(c)
    z = (c - a).normalized()
    o = Vector(oben)
    if abs(z.dot(o.normalized())) > 0.98:
        o = Vector((1, 0, 0))
    x = o.cross(z).normalized()
    y = z.cross(x)
    m = Matrix.Identity(4)
    for i in range(3):
        m[i][0], m[i][1], m[i][2], m[i][3] = x[i], y[i], z[i], a[i]
    return m, (c - a).length


def kasten(t, mitte, groesse, mat, faser=2, stirn=None, v_fit=False):
    """Quader; die Maserung (Textur-v) laeuft entlang der Achse `faser`. v_fit (Eisenband):
    v laeuft genau einmal ueber die Ausdehnung in `faser`, eine Kachel in u = zwei Bandbreiten."""
    du, dv = t.versatz()
    c = Vector(mitte)
    h = Vector(groesse) / 2
    for ax in range(3):
        i, j = [a for a in range(3) if a != ax]
        for s in (-1, 1):
            pts = []
            for si, sj in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [0.0, 0.0, 0.0]
                p[ax] = c[ax] + s * h[ax]
                p[i] = c[i] + si * h[i]
                p[j] = c[j] + sj * h[j]
                pts.append(tuple(p))
            m = stirn if (stirn and ax == faser) else mat
            k = kachel(m)
            if v_fit and ax != faser:
                quer = j if faser == i else i
                breite = 2 * h[faser]
                uvs = [(p[quer] / (2 * breite) + du, (p[faser] - c[faser] + h[faser]) / breite) for p in pts]
            elif faser == i:
                uvs = [(p[j] / k + du, p[i] / k + dv) for p in pts]
            else:
                uvs = [(p[i] / k + du, p[j] / k + dv) for p in pts]
            n = [0, 0, 0]
            n[ax] = s
            t.flaeche(pts, uvs, m, n)


def balken(t, a, c, breite, hoehe, mat, oben=(0, 1, 0), stirn=None, faser=2, v_fit=False):
    """Balken von a nach c, Maserung laengs (faser 2 = laengs, 0 = Breite, 1 = Hoehe)."""
    m, l = rahmen(a, c, oben)
    with trafo(t, m):
        kasten(t, (0, 0, l / 2), (breite, hoehe, l), mat, faser, stirn, v_fit)


def zyl(t, a, c, r, mat, seg=10, r2=None, deckel='beide', v_fit=False, mat_deckel=None):
    """Zylinder oder Kegelstumpf von a (Radius r) nach c (Radius r2)."""
    m, l = rahmen(a, c)
    r2 = r if r2 is None else r2
    k = kachel(mat)
    u_rep = max(1, round(2 * math.pi * max(r, r2) / k))
    du, dv = t.versatz()
    v1 = 1.0 if v_fit else l / k
    with trafo(t, m):
        def punkt(rr, z, j):
            w = 2 * math.pi * j / seg
            return (rr * math.cos(w), rr * math.sin(w), z)
        for j in range(seg):
            wm = 2 * math.pi * (j + 0.5) / seg
            u0, u1 = j / seg * u_rep + du, (j + 1) / seg * u_rep + du
            if r2 < 1e-6:
                t.flaeche([punkt(r, 0, j), punkt(r, 0, j + 1), (0, 0, l)],
                          [(u0, dv), (u1, dv), ((u0 + u1) / 2, v1 + dv)], mat,
                          (math.cos(wm), math.sin(wm), 0.3))
            else:
                t.flaeche([punkt(r, 0, j), punkt(r, 0, j + 1), punkt(r2, l, j + 1), punkt(r2, l, j)],
                          [(u0, dv), (u1, dv), (u1, v1 + dv), (u0, v1 + dv)], mat,
                          (math.cos(wm), math.sin(wm), 0))
        md = mat_deckel or mat
        kd = kachel(md)
        if deckel in ('beide', 'unten') and r > 1e-6:
            pts = [punkt(r, 0, j) for j in range(seg)]
            t.flaeche(pts, [(p[0] / kd + du, p[1] / kd + dv) for p in pts], md, (0, 0, -1))
        if deckel in ('beide', 'oben') and r2 > 1e-6:
            pts = [punkt(r2, l, j) for j in range(seg)]
            t.flaeche(pts, [(p[0] / kd + du, p[1] / kd + dv) for p in pts], md, (0, 0, 1))


def dreh(t, profil, mat, seg=16, v_fit=False, u_rep=None, ohne=()):
    """Drehkoerper um die lokale y-Achse aus einem Profil [(r, y), ...]. Die Normale
    zeigt rechts vom Profilweg nach aussen: (dy, -dr). ohne = Paare (Profilabschnitt i, Sektor j),
    die ausgelassen werden (Oeffnungen)."""
    k = kachel(mat)
    r_ref = max(r for r, _ in profil)
    u_rep = u_rep or max(1, round(2 * math.pi * r_ref / k))
    s = [0.0]
    for (ra, ya), (rb, yb) in zip(profil, profil[1:]):
        s.append(s[-1] + math.hypot(rb - ra, yb - ya))
    du, dv = t.versatz()

    def punkt(r, y, j):
        w = 2 * math.pi * j / seg
        return (r * math.cos(w), y, r * math.sin(w))

    for j in range(seg):
        wm = 2 * math.pi * (j + 0.5) / seg
        u0, u1 = j / seg * u_rep + du, (j + 1) / seg * u_rep + du
        for i in range(len(profil) - 1):
            if (i, j) in ohne:
                continue
            (ra, ya), (rb, yb) = profil[i], profil[i + 1]
            if v_fit:
                va, vb = s[i] / s[-1], s[i + 1] / s[-1]
            else:
                va, vb = s[i] / k + dv, s[i + 1] / k + dv
            dr, dy = rb - ra, yb - ya
            aussen = (dy * math.cos(wm), -dr, dy * math.sin(wm))
            if rb < 1e-6:
                t.flaeche([punkt(ra, ya, j), punkt(ra, ya, j + 1), (0, yb, 0)],
                          [(u0, va), (u1, va), ((u0 + u1) / 2, vb)], mat, aussen)
            elif ra < 1e-6:
                t.flaeche([(0, ya, 0), punkt(rb, yb, j + 1), punkt(rb, yb, j)],
                          [((u0 + u1) / 2, va), (u1, vb), (u0, vb)], mat, aussen)
            else:
                t.flaeche([punkt(ra, ya, j), punkt(ra, ya, j + 1), punkt(rb, yb, j + 1), punkt(rb, yb, j)],
                          [(u0, va), (u1, va), (u1, vb), (u0, vb)], mat, aussen)


def scheibe(t, mitte, r, richtung, mat, seg=16):
    """Kreisflaeche, das Bild auf die Scheibe gespannt."""
    n = Vector(richtung).normalized()
    o = Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((0, 0, 1))
    x = o.cross(n).normalized()
    y = n.cross(x)
    pts, uvs = [], []
    for j in range(seg):
        w = 2 * math.pi * j / seg
        pts.append(tuple(Vector(mitte) + (x * math.cos(w) + y * math.sin(w)) * r))
        uvs.append((0.5 + 0.5 * math.cos(w), 0.5 + 0.5 * math.sin(w)))
    t.flaeche(pts, uvs, mat, tuple(n))


def box_uv(pts, k, du=0.0, dv=0.0):
    n = normale([Vector(p) for p in pts])
    ax = max(range(3), key=lambda i: abs(n[i]))
    i, j = [a for a in range(3) if a != ax]
    return [(p[i] / k + du, p[j] / k + dv) for p in pts]


def auszug(t, umriss, vec, mat):
    """Ebenes Vieleck (3D-Punkte) entlang vec ausgezogen: Prisma mit beiden Deckeln."""
    du, dv = t.versatz()
    k = kachel(mat)
    P = [Vector(p) for p in umriss]
    v = Vector(vec)
    mitte = sum(P, Vector()) / len(P) + v / 2
    t.flaeche([tuple(p) for p in P], box_uv(P, k, du, dv), mat, tuple(-v))
    Q = [p + v for p in P]
    t.flaeche([tuple(p) for p in Q], box_uv(Q, k, du, dv), mat, tuple(v))
    for i in range(len(P)):
        a, c = P[i], P[(i + 1) % len(P)]
        viereck = [a, c, c + v, a + v]
        aussen = (a + c) / 2 + v / 2 - mitte
        t.flaeche([tuple(p) for p in viereck], box_uv(viereck, k, du, dv), mat, tuple(aussen))


def zug(t, pfad, schnitte, mat, oben=(0, 1, 0), enden=True):
    """Rechteckquerschnitt (Breite quer, Hoehe entlang `oben`) entlang eines Pfads;
    schnitte = [(breite, hoehe), ...] je Pfadpunkt. Maserung laengs."""
    P = [Vector(p) for p in pfad]
    n = len(P)
    U = Vector(oben).normalized()
    ecken = []
    for i in range(n):
        T = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        S = U.cross(T).normalized()
        b, h = schnitte[i]
        ecken.append([P[i] + S * (sx * b / 2) + U * (sy * h / 2)
                      for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    k = kachel(mat)
    du, dv = t.versatz()
    s = 0.0
    for i in range(n - 1):
        l = (P[i + 1] - P[i]).length
        for q in range(4):
            a0, a1 = ecken[i][q], ecken[i][(q + 1) % 4]
            b0, b1 = ecken[i + 1][q], ecken[i + 1][(q + 1) % 4]
            aussen = (a0 + a1 + b0 + b1) / 4 - (P[i] + P[i + 1]) / 2
            u0 = q * 0.25 + du
            u1 = u0 + (a1 - a0).length / k
            t.flaeche([tuple(a0), tuple(a1), tuple(b1), tuple(b0)],
                      [(u0, s / k + dv), (u1, s / k + dv), (u1, (s + l) / k + dv), (u0, (s + l) / k + dv)],
                      mat, tuple(aussen))
        s += l
    if enden:
        t.flaeche([tuple(p) for p in ecken[0]], box_uv(ecken[0], k, du, dv), mat, tuple(P[0] - P[1]))
        t.flaeche([tuple(p) for p in ecken[-1]], box_uv(ecken[-1], k, du, dv), mat, tuple(P[-1] - P[-2]))


def leer(name, ort):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_size = 0.05
    ob.matrix_world = Matrix.Translation(B(ort))
    bpy.context.scene.collection.objects.link(ob)
    return ob


def anhaengen(kind, eltern):
    welt = kind.matrix_world.copy()
    kind.parent = eltern
    kind.matrix_parent_inverse = eltern.matrix_world.inverted()
    kind.matrix_world = welt


ACHSE_X = Matrix.Rotation(-math.pi / 2, 4, 'Z')     # lokale y-Achse -> Spiel-x (fuer dreh)


def verschoben(x, y, z):
    return Matrix.Translation((x, y, z))


def drehen(v, achse, winkel):
    return Matrix.Rotation(winkel, 3, Vector(achse).normalized()) @ Vector(v)



# =============================================================================
# Zusaetzliche Texturen der Dampfpanzer
# =============================================================================

def tex_bohlenscheibe(rng):
    """Radscheibe aus sechs Bohlen (das Bild wird auf die Scheibe gespannt), dunkler Rand."""
    col = tex_holz(rng, n=6, basis=(124, 81, 50))
    return mische(col, farbe(30, 20, 14), glatt(0.86, 0.99, ZR) * 0.55)


def tex_stahl(rng):
    """Helles Schmiedeeisen fuer die Dornen: hebt sich vom dunklen Reifen ab."""
    col = _eisen_grund(rng, (118, 118, 126))
    return mische(col, farbe(178, 178, 188), glatt(1.0, 2.2, rausch(rng, 40, 8)) * 0.5)


def tex_staebe(rng):
    """Geschmiedete Eisenstaebe entlang v (sechs je Kachel), dunkle Fugen, Hammerspuren quer."""
    n = 6
    fu = XX * n - np.floor(XX * n)
    col = _eisen_grund(rng, (52, 52, 58))
    rund = 1.0 - (np.abs(fu - 0.5) * 2) ** 2
    col = col * (0.70 + 0.45 * rund)[..., None]
    col = col * (1 + 0.07 * rausch(rng, 4, 40))[..., None]
    return mische(col, farbe(16, 16, 20), glatt(0.07, 0.02, np.minimum(fu, 1 - fu)))


TEXTUREN.pop('rad', None)
MATERIAL.pop('rad', None)
TEXTUREN.update({
    'bohlenscheibe': (tex_bohlenscheibe, 256, 31),
    'stahl': (tex_stahl, 32, 32),
    'staebe': (tex_staebe, 128, 33),
})
MATERIAL.update({
    'bohlenscheibe': ('bohlenscheibe', 1.0, 0, False),
    'stahl': ('stahl', 0.15, 0, False),
    'staebe': ('staebe', 0.5, 0, False),
    'zifferblatt': ('tuch', 0.3, 0, False),
})


# =============================================================================
# Gemeinsame Bauteile
# =============================================================================

ROT_Y180 = Matrix.Rotation(math.pi, 4, 'Y')
ACHSE_Z = Matrix.Rotation(math.pi / 2, 4, 'X')      # lokale y-Achse -> Spiel-z (fuer dreh)
KOLBEN_HUB = 0.06               # m: Kurbelradius der Dampfmaschine, Kolbenweg 2 * KOLBEN_HUB (FlakRig PISTON_STROKE)
RIEMEN_D = 0.016                # Riemendicke


def rad_bauen(name, x, z, R, breite, seg, nieten, n_dornen, dorn_h, nabe_aussen=0.06):
    """Bohlenrad: Scheibe aus Bohlen (beidseits), Eisenreifen mit Nieten, Dornen auf der
    Laufflaeche (einer zeigt genau nach vorn), aussen zwei Querleisten und zwei Eisenspangen,
    eiserne Nabe. Ursprung auf der Achse, Radius = Achshoehe R."""
    t = Teil()
    hb = breite / 2
    ri = R - max(0.05, 0.065 * R)
    d = 0.003
    m = verschoben(x, R, z) @ (ROT_Y180 if x < 0 else Matrix.Identity(4)) @ ACHSE_X
    with trafo(t, m):
        # lokal: y = quer (aussen +y), die Radebene ist lokal (x, z); lokal z = Spiel-z
        dreh(t, [(ri, -hb), (R, -hb), (R, hb), (ri, hb)], 'eisenband', seg=seg, v_fit=True, u_rep=nieten)
        scheibe(t, (0, hb - d, 0), ri, (0, 1, 0), 'bohlenscheibe', seg=seg)
        scheibe(t, (0, -hb + d, 0), ri, (0, -1, 0), 'bohlenscheibe', seg=seg)
        y0 = hb - d
        for s in (-1, 1):           # Querleisten quer zu den Bohlen
            kasten(t, (0, y0 + 0.0175, s * 0.45 * ri), (1.64 * ri, 0.035, 0.15 * ri), 'holz_glatt', faser=0)
        for s in (-1, 1):           # Eisenspangen ueber Leisten und Bohlen
            kasten(t, (s * 0.30 * ri, y0 + 0.025, 0), (0.08 * ri, 0.05, 1.80 * ri), 'eisenband', faser=0,
                   v_fit=True)
        rh = max(0.07, 0.15 * R)
        dreh(t, [(rh, y0), (rh, hb + 0.03), (rh * 0.65, hb + nabe_aussen - 0.012), (0.0, hb + nabe_aussen)],
             'eisen', seg=8)
        dreh(t, [(0.0, -hb - 0.035), (rh * 0.65, -hb - 0.025), (rh, -y0)], 'eisen', seg=8)
        a = Vector((0, 1, 0))
        for i in range(n_dornen):
            w = 2 * math.pi * i / n_dornen
            dv = Vector((math.cos(w), 0, math.sin(w)))
            tg = Vector((-math.sin(w), 0, math.cos(w)))
            sb, sa = dorn_h * 0.62, hb * 0.5
            c = dv * (R - 0.01)
            ecken = [c + tg * sb + a * sa, c - tg * sb + a * sa, c - tg * sb - a * sa, c + tg * sb - a * sa]
            spitze = dv * (R + dorn_h)
            for k in range(4):
                p, q = ecken[k], ecken[(k + 1) % 4]
                t.flaeche([tuple(p), tuple(q), tuple(spitze)], [(0, 0), (1, 0), (0.5, 1)], 'stahl',
                          tuple((p + q) / 2 - c + dv * sb * 0.5))
    return t.objekt(name, Matrix.Translation(B((x, R, z))))


def profil_hoehen(profil, z):
    """Unter- und Oberkante eines Seitenprofils [(z, y), ...] bei z."""
    ys = []
    n = len(profil)
    for i in range(n):
        (za, ya), (zb, yb) = profil[i], profil[(i + 1) % n]
        if za != zb and (za - z) * (zb - z) <= 0:
            ys.append(ya + (yb - ya) * (z - za) / (zb - za))
    return min(ys), max(ys)


def rumpf(t, profil, hx, z_baender, z_dachbaender):
    """Geschlossener Rumpf: Seitenprofil (z, y) quer ausgezogen, Bohlen; Eisenkanten an allen
    Profilkanten, senkrechte Eisenbaender an den Seiten, Querbaender ueber das Dach."""
    auszug(t, [(-hx, y, z) for z, y in profil], (2 * hx, 0, 0), 'holz')
    n = len(profil)
    for s in (-1, 1):
        for i in range(n):
            (za, ya), (zb, yb) = profil[i], profil[(i + 1) % n]
            if max(ya, yb) < 0.5:   # Unterkante: von aussen nicht zu sehen
                continue
            balken(t, (s * hx, ya, za), (s * hx, yb, zb), 0.04, 0.04, 'eisen', oben=(1, 0, 0))
    for z in z_baender:
        lo, hi = profil_hoehen(profil, z)
        for s in (-1, 1):
            kasten(t, (s * (hx + 0.006), (lo + hi) / 2, z), (0.012, hi - lo - 0.04, 0.07), 'eisenband', faser=2,
                   v_fit=True)
    for z in z_dachbaender:
        _, hi = profil_hoehen(profil, z)
        kasten(t, (0, hi + 0.006, z), (2 * hx - 0.04, 0.012, 0.07), 'eisenband', faser=2, v_fit=True)


def platte(t, a, c, hx, aussen, dicke=0.02, mat='kessel', rand=0.03):
    """Genietete Eisenplatte auf einer schraegen Rumpfflaeche zwischen den Profilpunkten a und c
    (z, y), um `aussen` (Spiel) nach aussen."""
    n = Vector(aussen).normalized()
    A = Vector((0, a[1], a[0]))
    C = Vector((0, c[1], c[0]))
    A, C = A + (C - A) * 0.05, C + (A - C) * 0.05
    q = [Vector((-hx + rand, 0, 0)) + A, Vector((hx - rand, 0, 0)) + A,
         Vector((hx - rand, 0, 0)) + C, Vector((-hx + rand, 0, 0)) + C]
    auszug(t, [tuple(p + n * 0.003) for p in q], tuple(n * dicke), mat)


def schlitz(t, mitte, normal, breite=0.20, hoehe=0.045):
    """Sehschlitz: eiserner Rahmen, darin ein dunkler Spalt."""
    m, _ = rahmen(mitte, tuple(Vector(mitte) + Vector(normal).normalized()), (0, 1, 0))
    with trafo(t, m):
        kasten(t, (0, 0, 0.008), (breite + 0.07, hoehe + 0.06, 0.016), 'eisen')
        t.flaeche([(-breite / 2, -hoehe / 2, 0.0165), (breite / 2, -hoehe / 2, 0.0165),
                   (breite / 2, hoehe / 2, 0.0165), (-breite / 2, hoehe / 2, 0.0165)],
                  [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (0, 0, 1))


def feuertuer(t, z, y, aussen_z=-1):
    """Feuerloch hinten: eiserne Tuer mit drei gluehenden Schlitzen."""
    zz = z + aussen_z * 0.012
    kasten(t, (0, y, zz), (0.34, 0.26, 0.024), 'eisen')
    for i in range(3):
        yy = y - 0.07 + i * 0.07
        zf = zz + aussen_z * 0.0125
        t.flaeche([(-0.11, yy - 0.015, zf), (0.11, yy - 0.015, zf), (0.11, yy + 0.015, zf), (-0.11, yy + 0.015, zf)],
                  [(0, 0), (1, 0), (1, 1), (0, 1)], 'glut', (0, 0, aussen_z))
    for s in (-1, 1):           # Angeln
        kasten(t, (s * 0.185, y + 0.07, zz), (0.03, 0.05, 0.03), 'eisen')
        kasten(t, (s * 0.185, y - 0.07, zz), (0.03, 0.05, 0.03), 'eisen')


def luke(t, x, y, z, r=0.15):
    """Geschlossene runde Dachluke mit Eisenring und Griff."""
    with trafo(t, verschoben(x, 0, z)):
        dreh(t, [(r + 0.03, y), (r + 0.03, y + 0.03), (r, y + 0.03)], 'eisen', seg=12)
        dreh(t, [(r, y + 0.03), (r, y + 0.05), (0.0, y + 0.06)], 'holz_glatt', seg=12)
        kasten(t, (0, y + 0.07, 0), (0.12, 0.025, 0.025), 'eisen')


def schornstein(t, x, z, y0, y1, r, zahn_h=0.10, zaehne=8):
    """Eiserner Schornstein mit Fussflansch, Band und gezackter Krone (Zackenspitzen bei y1)."""
    rk = r + 0.05
    with trafo(t, verschoben(x, 0, z)):
        yk = y1 - zahn_h
        dreh(t, [(r + 0.035, y0), (r + 0.035, y0 + 0.035), (r, y0 + 0.045), (r * 0.94, yk - 0.08)], 'eisen', seg=10)
        dreh(t, [(r * 0.94, yk - 0.08), (rk, yk), (rk, yk + 0.012), (rk - 0.016, yk + 0.012),
                 (rk - 0.016, yk - 0.03)], 'eisen', seg=10)
        scheibe(t, (0, yk - 0.03, 0), rk - 0.016, (0, 1, 0), 'dunkel', seg=10)
        ym = (y0 + yk) / 2
        rb = r * 0.97 + 0.012
        dreh(t, [(rb, ym - 0.035), (rb, ym + 0.035)], 'eisenband', seg=10, v_fit=True, u_rep=5)
        for i in range(zaehne):
            a0, a1 = 2 * math.pi * i / zaehne, 2 * math.pi * (i + 1) / zaehne
            am = (a0 + a1) / 2
            p0 = (rk * math.cos(a0), yk - 0.005, rk * math.sin(a0))
            p1 = (rk * math.cos(a1), yk - 0.005, rk * math.sin(a1))
            sp = ((rk + 0.018) * math.cos(am), y1, (rk + 0.018) * math.sin(am))
            auszug(t, [p0, p1, sp], (-math.cos(am) * 0.016, 0, -math.sin(am) * 0.016), 'eisen')


def messingband(t, r, y, seg=16):
    dreh(t, [(r + 0.012, y - 0.03), (r + 0.012, y + 0.03)], 'messing', seg=seg)


def scheibe_rad(t, xm, breite, y, z, r, seg=12):
    """Riemenscheibe mit Bordraendern; helle Marken aussen, daran sieht man sie drehen."""
    hb = breite / 2
    with trafo(t, verschoben(xm, y, z) @ ACHSE_X):
        dreh(t, [(0.0, -hb), (r + 0.014, -hb), (r, -hb + 0.014), (r, hb - 0.014), (r + 0.014, hb), (0.0, hb)],
             'eisen', seg=seg)
    s = 1 if xm > 0 else -1
    c = Vector((xm + s * (hb + 0.002), y, z))
    for i in range(3):
        w = i * 2 * math.pi / 3
        d = Vector((0, math.sin(w), math.cos(w)))
        balken(t, c + d * 0.025, c + d * (r + 0.006), 0.03, 0.006, 'messing', oben=(1, 0, 0))


def schwungrad(t, x0, x1, y, z, R, speichen=6, seg=16):
    """Schwungrad: schwerer Kranz, Speichen, Messingnabe."""
    xm = (x0 + x1) / 2
    hb = (x1 - x0) / 2
    ri = R - max(0.045, 0.14 * R)
    with trafo(t, verschoben(xm, y, z) @ ACHSE_X):
        dreh(t, [(ri, -hb), (R, -hb), (R, hb), (ri, hb), (ri, -hb)], 'eisen', seg=seg)
        dreh(t, [(0.0, -hb - 0.012), (0.065, -hb - 0.012), (0.065, hb + 0.012), (0.0, hb + 0.012)], 'messing',
             seg=8)
    c = Vector((xm, y, z))
    for i in range(speichen):
        w = i * 2 * math.pi / speichen
        d = Vector((0, math.sin(w), math.cos(w)))
        balken(t, c + d * 0.05, c + d * (ri + 0.005), 0.055, 0.04, 'eisen', oben=(1, 0, 0))
    # eine Messingmarke am Kranz
    s = 1 if xm > 0 else -1
    balken(t, Vector((xm + s * (hb + 0.002), y + R - 0.035, z - 0.04)), Vector((xm + s * (hb + 0.002), y + R - 0.035,
           z + 0.04)), 0.05, 0.006, 'messing', oben=(1, 0, 0))


def riemen_teilung(c1, r1, c2, r2):
    """Punktzahlen der beiden Boegen (fuer alle Lagen eines Riemens gleich)."""
    g = math.acos((r1 - r2) / (Vector(c2) - Vector(c1)).length)
    return (min(14, max(6, round((2 * math.pi - 2 * g) * r1 / 0.05))),
            min(14, max(6, round(2 * g * r2 / 0.05))))


def riemen_weg(c1, r1, c2, r2, teilung):
    """Geschlossener Weg (z, y) eines offenen Riemens um die Scheiben c1 (Radius r1) und c2.
    Laufrichtung = Laufrichtung des Riemens, wenn die Scheiben positiv um +x drehen."""
    c1, c2 = Vector(c1), Vector(c2)
    d = (c2 - c1).length
    phi = math.atan2(c2.y - c1.y, c2.x - c1.x)
    g = math.acos((r1 - r2) / d)
    n1, n2 = teilung
    pts = []
    for i in range(n2 + 1):                      # um c2, Winkel faellt
        w = phi + g - 2 * g * i / n2
        pts.append(c2 + Vector((math.cos(w), math.sin(w))) * r2)
    for i in range(n1 + 1):                      # um c1
        w = phi - g - (2 * math.pi - 2 * g) * i / n1
        pts.append(c1 + Vector((math.cos(w), math.sin(w))) * r1)
    return pts


def riemen_bauen(c1, r1, c2, r2, x0, x1):
    """Zwei Riemen (links x0..x1, rechts gespiegelt) zwischen Kurbelwellenscheibe c1 und
    Antriebsscheibe c2 (je (z, y)). Gibt das Objekt und die Riementextur-v je Umdrehung der
    Scheibe c1 zurueck."""
    t = Teil()
    teil = riemen_teilung(c1, r1, c2, r2)
    mitte = riemen_weg(c1, r1 + RIEMEN_D / 2, c2, r2 + RIEMEN_D / 2, teil)
    aussen = riemen_weg(c1, r1 + RIEMEN_D, c2, r2 + RIEMEN_D, teil)
    innen = riemen_weg(c1, r1, c2, r2, teil)
    n = len(mitte)
    laenge = sum((mitte[(i + 1) % n] - mitte[i]).length for i in range(n))
    kacheln = max(1, round(laenge / kachel('riemen')))
    for xa, xb in ((x0, x1), (-x1, -x0)):
        s = 0.0
        for i in range(n):
            j = (i + 1) % n
            l = (mitte[j] - mitte[i]).length
            if l < 1e-6:
                continue
            v0, v1 = s / laenge * kacheln, (s + l) / laenge * kacheln
            tang = (mitte[j] - mitte[i]).normalized()
            raus = (0.0, tang.x, -tang.y)
            rein = (0.0, -tang.x, tang.y)
            for weg, richtung in ((aussen, raus), (innen, rein)):
                a, c = weg[i], weg[j]
                t.flaeche([(xa, a.y, a.x), (xb, a.y, a.x), (xb, c.y, c.x), (xa, c.y, c.x)],
                          [(0, v0), (1, v0), (1, v1), (0, v1)], 'riemen', richtung)
            s += l
    je_umdrehung = 2 * math.pi * (r1 + RIEMEN_D / 2) / laenge * kacheln
    log('  Riemen: Laenge %.3f m, %d Kacheln, v je Umdrehung der Kurbelwellenscheibe %.4f, je Umdrehung der '
        'Antriebsscheibe %.4f' % (laenge, kacheln, je_umdrehung, je_umdrehung * (r2 + RIEMEN_D / 2) / (r1 + RIEMEN_D / 2)))
    return t.objekt('Belt', scharf=50), je_umdrehung



# -----------------------------------------------------------------------------
# Liegende Dampfmaschine: Zylinder VOR der Kurbel, Kolbenstange in z, Pleuel zur Kurbel
# -----------------------------------------------------------------------------
# Ruhelage: Kurbelzapfen zeigt nach vorn zum Zylinder (Kolben am vorderen Totpunkt, tief im
# Zylinder). Dreht die Welle um theta (Flywheel.rotation.x), laeuft der Kolben nach hinten:
#   Piston.position.z = z0 - (r (1 - cos theta) + L - sqrt(L^2 - r^2 sin^2 theta))
#                     ~ z0 + r (cos theta - 1)        (FlakRig.pose_engine, PISTON_STROKE = r)
#   ConRod.position   = (x, y_welle - r sin theta, z_welle + r cos theta)   (Kurbelzapfen)
#   ConRod.rotation.x = -asin(r sin theta / L)

def dampfzylinder_liegend(t, x, y, z_hinten, z_vorn, r, z_fuehr, x_rumpf):
    """Liegender Dampfzylinder (fest): Messingmantel z_hinten..z_vorn mit Eisenflanschen,
    Stopfbuchse hinten, zwei Gleitbahnen fuer den Kreuzkopf nach hinten bis z_fuehr, zwei
    Konsolen zur Rumpfwand bei x_rumpf."""
    zyl(t, (x, y, z_hinten), (x, y, z_vorn), r, 'messing', seg=8, deckel='keine')
    for zz in (z_hinten, z_vorn):
        zyl(t, (x, y, zz - 0.012), (x, y, zz + 0.012), r + 0.012, 'eisen', seg=8)
    zyl(t, (x, y, z_hinten - 0.022), (x, y, z_hinten), 0.03, 'eisen', seg=6)
    for s in (-1, 1):
        balken(t, (x, y + s * 0.068, z_hinten), (x, y + s * 0.068, z_fuehr), 0.035, 0.014, 'eisen')
    for zz in (z_hinten + 0.05, z_vorn - 0.05):
        kasten(t, ((x + x_rumpf) / 2, y, zz), (abs(x - x_rumpf), 0.05, 0.05), 'eisen')


def kolben_liegend(t, x, y, z_kreuz, z_vorn):
    """Kreuzkopf mit Kolbenstange (bewegt): Stange vom Kreuzkopf nach vorn in den Zylinder."""
    zyl(t, (x, y, z_kreuz), (x, y, z_vorn), 0.016, 'eisen', seg=6)
    kasten(t, (x, y, z_kreuz), (0.05, 0.11, 0.07), 'eisen')
    zyl(t, (x - 0.032, y, z_kreuz), (x + 0.032, y, z_kreuz), 0.013, 'messing', seg=6)


def pleuel_masch(t, x, y, z_zapfen, z_kreuz):
    """Pleuel der Dampfmaschine (bewegt): vom Kurbelzapfen nach vorn zum Kreuzkopf."""
    balken(t, (x, y, z_zapfen), (x, y, z_kreuz), 0.022, 0.03, 'eisen')
    for z in (z_zapfen, z_kreuz):
        zyl(t, (x - 0.014, y, z), (x + 0.014, y, z), 0.027, 'eisen', seg=6)
    zyl(t, (x, y + 0.015, (z_zapfen + z_kreuz) / 2), (x, y + 0.04, (z_zapfen + z_kreuz) / 2), 0.012, 'messing', seg=5)


def kurbelscheibe_masch(t, x0, x1, xp, y, z, r):
    """Kurbelscheibe auf der Welle (dreht mit dem Schwungrad), Zapfen in Ruhe vorn bei z + r."""
    zyl(t, (x0, y, z), (x1, y, z), 0.09, 'eisen', seg=10)
    zyl(t, (x1, y, z + r), (xp, y, z + r), 0.017, 'messing', seg=6)


def stachelbug(t, z0, y, hx, spitzen_x, laenge, tiefe=0.10, hoehe=0.13):
    """Rammbalken quer vor der Bugwand (ab z0) mit eisernen Kappen und Spitzen nach vorn."""
    zm = z0 + tiefe / 2
    kasten(t, (0, y, zm), (2 * hx, hoehe, tiefe), 'holz', faser=0)
    for s in (-1, 1):
        kasten(t, (s * (hx - 0.02), y, zm), (0.04 + 0.012, hoehe + 0.012, tiefe + 0.012), 'eisen')
    for x in spitzen_x:
        zb = z0 + tiefe
        kasten(t, (x, y, zb + 0.006), (0.11, 0.11, 0.012), 'eisen')
        if abs(x) > 0.05:
            kasten(t, (x, y, zm), (0.05, hoehe + 0.012, tiefe + 0.006), 'eisenband', faser=1, v_fit=True)
        b = 0.036
        ecken = [Vector((x - b, y - b, zb + 0.012)), Vector((x + b, y - b, zb + 0.012)),
                 Vector((x + b, y + b, zb + 0.012)), Vector((x - b, y + b, zb + 0.012))]
        spitze = Vector((x, y - 0.012, zb + laenge))
        mitte = Vector((x, y, zb + 0.012))
        for k in range(4):
            p, q = ecken[k], ecken[(k + 1) % 4]
            t.flaeche([tuple(p), tuple(q), tuple(spitze)], [(0, 0), (1, 0), (0.5, 1)], 'stahl',
                      tuple((p + q) / 2 - mitte))


def fahne_bauen(x, z, y0, y1, laenge=0.36):
    """Wimpel nach hinten (helle Leinentextur, das Spiel faerbt ihn in der Stammesfarbe)."""
    t = Teil()
    pts = [(x, y0, z - 0.018), (x, y0 + 0.04, z - laenge), (x, y1 - 0.02, z - laenge), (x, y1, z - 0.018)]
    t.flaeche(pts, [(0, 0), (1, 0), (1, 1), (0, 1)], 'flag')
    return t.objekt('Flag', scharf=180)


def fahnenstange(t, x, z, y0, y1):
    zyl(t, (x, y0, z), (x, y1, z), 0.018, 'holz_glatt', seg=6)
    zyl(t, (x, y1, z), (x, y1 + 0.035, z), 0.03, 'messing', seg=6)
    kasten(t, (x, y0 + 0.03, z), (0.08, 0.06, 0.08), 'eisen')


def drehkranz(t, P, r, y0, n_nieten=6):
    """Fester eiserner Drehkranz auf dem Dach, oben bei P.y."""
    with trafo(t, verschoben(P.x, 0, P.z)):
        dreh(t, [(r, y0), (r, P.y), (r - 0.10, P.y)], 'eisen', seg=20)
        for i in range(n_nieten):
            w = 2 * math.pi * (i + 0.5) / n_nieten
            p = (math.cos(w) * (r - 0.02), P.y, math.sin(w) * (r - 0.02))
            zyl(t, p, (p[0], p[1] + 0.009, p[2]), 0.014, 'eisen', seg=4, deckel='oben')


def trommel(t, P, r, y1):
    """Drehtrommel des Turms (dreht) auf dem Kranz."""
    with trafo(t, verschoben(P.x, 0, P.z)):
        dreh(t, [(0.0, P.y), (r, P.y), (r, y1), (0.0, y1)], 'holz', seg=18)
        dreh(t, [(r + 0.006, P.y), (r + 0.006, P.y + 0.035)], 'eisenband', seg=18, v_fit=True, u_rep=10)


def rohrleitung(t, punkte, r=0.02):
    for p, q in zip(punkte, punkte[1:]):
        zyl(t, p, q, r, 'messing', seg=6, deckel='keine')


# =============================================================================
# Bolzenwerferpanzer
# =============================================================================

BZ_GR_R, BZ_GR_B, BZ_GR_X, BZ_GR_Z = 0.90, 0.18, 1.00, 0.68    # grosses Vorderrad (Durchmesser 1,80)
BZ_KL_R, BZ_KL_B, BZ_KL_X, BZ_KL_Z = 0.35, 0.13, 0.85, -1.25   # kleines Hinterrad (0,70)
BZ_GR_DORN, BZ_KL_DORN = 0.07, 0.05
BZ_HX = 0.66                                    # halbe Rumpfbreite
BZ_HOEHER = 0.20                                # Rumpf hoeher als die erste Fassung: Armbrust ueber den Vorderraedern
BZ_PROFIL = [(-1.45, 0.38), (-1.45, 1.32), (-1.36, 1.45), (0.70, 1.45), (1.08, 1.00), (1.08, 0.54), (0.80, 0.25),
             (-1.30, 0.25)]
BZ_DACH = 1.45
BZ_TURM = Vector((0.0, 1.50, 0.30))             # Drehachse oben auf dem Kranz
BZ_KRANZ_R, BZ_TROMMEL_R = 0.36, 0.30
BZ_ELEV_Y = 1.88                                # Neigeachse (Schildzapfen) der Armbrust
BZ_TROMMEL_Y1 = BZ_ELEV_Y - 0.185               # Oberkante der Panzertrommel
BZ_KESSEL_Z, BZ_KESSEL_R, BZ_KESSEL_Y1 = -1.00, 0.38, 2.02
BZ_SCHLOT_R, BZ_SCHLOT_Y1 = 0.11, 3.00
BZ_WELLE = (1.02, -0.95)                        # Kurbelwelle (y, z), quer durch den Rumpf
BZ_SCHEIBE_R, BZ_SCHEIBE_X, BZ_SCHEIBE_B = 0.12, 0.78, 0.08     # Scheiben auf der Kurbelwelle, beidseits
BZ_ANTRIEB_R, BZ_ANTRIEB_B = 0.22, 0.09         # Antriebsscheiben auf der Vorderachse, beidseits
BZ_RIEMEN_B = 0.06
BZ_SCHWUNG_R, BZ_SCHWUNG_X0, BZ_SCHWUNG_X1 = 0.28, 0.855, 0.925  # Schwungrad links
BZ_ZYL_X = -0.89                                # Dampfzylinder rechts aussen
BZ_PLEUEL_L = 0.24
BZ_FAHNE = (0.50, -1.25)
BZ_NEIGUNG = (-15.0, 10.0)                      # Grad, positiv = Bolzenspitze hoch
BZ_SCHWENK = 100                                # Grad je Seite (Vorgabe), Freigang bis dahin geprueft

# Armbrust (Spielkoordinaten in Ruhelage; Namen wie in bolzenwerfer_turm_bauen.py)
SEHNE_Y = BZ_ELEV_Y + 0.195
WURZEL = (0.08, 0.72)           # Wurzel eines Wurfarms (x, z)
SPITZE = (0.84, 0.47)           # Armspitze entspannt
ARM_D0, ARM_D1 = 0.12, 0.06
ARM_H0, ARM_H1 = 0.14, 0.08
BOLZEN_L = 0.68
SEHNE_R = 0.010
# Spanntrieb (schiebt, wie beim Bolzenwerfer): Kurbelrad links neben dem Schaft auf der Neigeachse
KURBEL_Y, KURBEL_Z = BZ_ELEV_Y, BZ_TURM.z
KURBEL_R = 0.137
KURBELSCHEIBE_R = KURBEL_R + 0.025
KURBEL_X0 = 0.10                # Scheibe 2 cm neben dem Schaft
AUGE_R = 0.035
PLEUEL_L = 0.40
PLEUEL_X = 0.14
ZAPFEN_Y = BZ_ELEV_Y + 0.10     # Zapfen des Schiebers, seitlich durch einen Schlitz im Schaft
KLAUE_RUHE = SPITZE[1] + 0.025  # Klauenmitte in Ruhe, knapp vor der entspannten Sehne
KLAUE_DICKE = 0.02
SCHAFT_B, SCHAFT_Y0, SCHAFT_Y1, SCHAFT_Z0, SCHAFT_Z1 = 0.16, BZ_ELEV_Y + 0.04, BZ_ELEV_Y + 0.16, BZ_TURM.z - 0.60, 0.74
MAG_X, MAG_Y0, MAG_Y1, MAG_Z1 = 0.075, SEHNE_Y + 0.05, SEHNE_Y + 0.235, 0.60
MAGAZIN_KIPP = 0.85             # rad (FlakRig MAGAZINE_TILT)

_h = ZAPFEN_Y - KURBEL_Y
ABST_VORN = math.sqrt((PLEUEL_L - KURBEL_R) ** 2 - _h * _h)
ABST_HINTEN = math.sqrt((PLEUEL_L + KURBEL_R) ** 2 - _h * _h)
ZAPFEN_VORN = KURBEL_Z - ABST_VORN                  # Ruhelage
ZAPFEN_HINTEN = KURBEL_Z - ABST_HINTEN              # Sehne in der Kerbe
HUB = ZAPFEN_VORN - ZAPFEN_HINTEN
KLAUE_ABST = KLAUE_RUHE - ZAPFEN_VORN
KERBE = KLAUE_RUHE - HUB - KLAUE_DICKE / 2 - SEHNE_R    # Sehnenmitte gespannt
MAG_Z0 = KERBE + 0.035
W_VORN = math.atan2(-_h, ABST_VORN)
W_HINTEN = math.atan2(_h, -ABST_HINTEN)
PHASE_HINTEN = ((W_VORN - W_HINTEN) % (2 * math.pi)) / (2 * math.pi)


def _spitze_bei(w, seite=1):
    dx, dz = seite * (SPITZE[0] - WURZEL[0]), SPITZE[1] - WURZEL[1]
    w = seite * w
    return (seite * WURZEL[0] + dx * math.cos(w) + dz * math.sin(w),
            WURZEL[1] - dx * math.sin(w) + dz * math.cos(w))


def _federweg():
    """Biegewinkel der Wurfarme, bei dem die Sehne gespannt so lang ist wie entspannt."""
    lo, hi = 0.0, 0.6
    for _ in range(60):
        m = (lo + hi) / 2
        x, z = _spitze_bei(m)
        if math.hypot(x, z - KERBE) > SPITZE[0]:
            lo = m
        else:
            hi = m
    return (lo + hi) / 2


ARM_FEDERWEG = _federweg()


def kurbel(phase):
    """Kurbelzapfen (y, z), Schieberzapfen z und Pleuelwinkel fuer die Spannphase 0..1 (0 und 1 =
    vorderer Totpunkt = Ruhelage), in Ruhelage-Koordinaten der Neigung (wie FlakRig._crank)."""
    w = W_VORN - 2 * math.pi * phase
    py = KURBEL_Y + KURBEL_R * math.sin(w)
    pz = KURBEL_Z + KURBEL_R * math.cos(w)
    sz = pz - math.sqrt(PLEUEL_L ** 2 - (ZAPFEN_Y - py) ** 2)
    return py, pz, sz, math.atan2(ZAPFEN_Y - py, sz - pz)


def sehne_z(phase):
    if phase <= 0.0 or phase >= PHASE_HINTEN:
        return KERBE
    _, _, sz, _ = kurbel(phase)
    return min(SPITZE[1], sz + KLAUE_ABST - KLAUE_DICKE / 2 - SEHNE_R)


def arm_spitze(seite, zug_anteil):
    return _spitze_bei(ARM_FEDERWEG * zug_anteil, seite)


def bz_rumpf():
    t = Teil()
    P = BZ_TURM
    rumpf(t, BZ_PROFIL, BZ_HX, (-1.10, -0.22, 0.25), (-0.45,))
    a, c = BZ_PROFIL[3], BZ_PROFIL[4]
    n = Vector((0, c[0] - a[0], a[1] - c[1])).normalized()       # (x, y, z) nach vorn oben
    platte(t, a, c, BZ_HX, n)
    mz, my = (a[0] + c[0]) / 2, (a[1] + c[1]) / 2
    for s in (-1, 1):
        schlitz(t, (s * 0.30, my + n.y * 0.023, mz + n.z * 0.023), n)
        schlitz(t, (s * BZ_HX, 1.30, -1.25), (s, 0, 0), breite=0.18)
    schlitz(t, (0, 1.22, -1.45), (0, 0, -1), breite=0.22)
    feuertuer(t, -1.45, 0.62)
    luke(t, -0.36, BZ_DACH, -0.22)
    stachelbug(t, 1.08, 0.66, 0.60, (0.0, 0.27, -0.27, 0.50, -0.50), 0.24)
    # Achsen, Achsstoecke, Lager der Kurbelwelle
    zyl(t, (-0.88, BZ_GR_R, BZ_GR_Z), (0.88, BZ_GR_R, BZ_GR_Z), 0.05, 'eisen', seg=8)
    zyl(t, (-0.76, BZ_KL_R, BZ_KL_Z), (0.76, BZ_KL_R, BZ_KL_Z), 0.035, 'eisen', seg=8)
    wy, wz = BZ_WELLE
    for s in (-1, 1):
        kasten(t, (s * (BZ_HX + 0.03), BZ_GR_R, BZ_GR_Z), (0.06, 0.20, 0.22), 'eisen')
        kasten(t, (s * (BZ_HX - 0.04), BZ_KL_R, BZ_KL_Z), (0.10, 0.10, 0.16), 'holz_glatt')
        kasten(t, (s * (BZ_HX + 0.02), wy, wz), (0.04, 0.13, 0.15), 'eisen')
    drehkranz(t, P, BZ_KRANZ_R, BZ_DACH - 0.01)
    # stehender Kessel mit Schornstein
    with trafo(t, verschoben(0, 0, BZ_KESSEL_Z)):
        r, y1 = BZ_KESSEL_R, BZ_KESSEL_Y1
        dreh(t, [(r + 0.03, BZ_DACH - 0.01), (r + 0.03, BZ_DACH + 0.06), (r, BZ_DACH + 0.06)], 'eisen', seg=16)
        dreh(t, [(r, BZ_DACH + 0.06), (r, y1)], 'kessel', seg=16, u_rep=3)
        dreh(t, [(r, y1), (r * 0.93, y1 + 0.05), (r * 0.72, y1 + 0.10), (r * 0.42, y1 + 0.13),
                 (BZ_SCHLOT_R + 0.03, y1 + 0.14)], 'kessel', seg=16, u_rep=3)
        for y in (BZ_DACH + 0.20, y1 - 0.08):
            messingband(t, r, y)
        schornstein(t, 0, 0, y1 + 0.12, BZ_SCHLOT_Y1, BZ_SCHLOT_R)
        zyl(t, (-0.17, y1 + 0.06, 0.08), (-0.17, y1 + 0.18, 0.08), 0.028, 'messing', seg=6)
        zyl(t, (-0.17, y1 + 0.18, 0.08), (-0.17, y1 + 0.22, 0.08), 0.042, 'messing', seg=6, r2=0.012)
        zyl(t, (0.16, y1 + 0.07, -0.10), (0.16, y1 + 0.15, -0.10), 0.02, 'messing', seg=6)
        zyl(t, (0.16, y1 + 0.15, -0.10), (0.16, y1 + 0.20, -0.10), 0.03, 'messing', seg=6, r2=0.03)
        zyl(t, (0, 1.80, r - 0.01), (0, 1.80, r + 0.035), 0.055, 'messing', seg=10)
        scheibe(t, (0, 1.80, r + 0.036), 0.042, (0, 0, 1), 'zifferblatt', seg=10)
    # liegender Dampfzylinder rechts aussen vor der Kurbel, Dampfrohr vom Kessel ueber den Riemen
    zk = wz + KOLBEN_HUB + BZ_PLEUEL_L
    dampfzylinder_liegend(t, BZ_ZYL_X, wy, zk + 0.06, zk + 0.28, 0.06, zk - 0.17, -BZ_HX)
    zr = zk + 0.17
    rohrleitung(t, [(-0.24, 1.60, -0.705), (BZ_ZYL_X, 1.60, -0.705), (BZ_ZYL_X, 1.60, zr),
                    (BZ_ZYL_X, wy + 0.055, zr)])
    fahnenstange(t, BZ_FAHNE[0], BZ_FAHNE[1], BZ_DACH, 2.58)
    return t.objekt('Body')


def bz_turmkoerper():
    """Panzertrommel (dreht) mit Eisenbaendern und Sehschlitzen, darauf ein eiserner Lagerbock mit
    dem Schildzapfen der Armbrust."""
    t = Teil()
    P = BZ_TURM
    Y1 = BZ_TROMMEL_Y1
    trommel(t, P, BZ_TROMMEL_R, Y1)
    zm = P.z
    with trafo(t, verschoben(0, 0, zm)):
        dreh(t, [(BZ_TROMMEL_R + 0.006, Y1 - 0.04), (BZ_TROMMEL_R + 0.006, Y1)], 'eisenband', seg=18, v_fit=True,
             u_rep=10)
        dreh(t, [(BZ_TROMMEL_R + 0.006, Y1), (0.0, Y1 + 0.003)], 'eisen', seg=18)
    ys = (P.y + Y1) / 2 - 0.01
    for w in (0.0, 1.2, -1.2, math.pi):
        d = Vector((math.sin(w), 0, math.cos(w)))
        schlitz(t, (d.x * BZ_TROMMEL_R, ys, zm + d.z * BZ_TROMMEL_R), tuple(d), breite=0.13, hoehe=0.035)
    # Fussplatte, Lagerbock, Schildzapfen
    kasten(t, (0, Y1 + 0.013, zm), (0.18, 0.02, 0.24), 'eisen')
    kasten(t, (0, (Y1 + 0.02 + BZ_ELEV_Y + 0.022) / 2, zm), (0.10, BZ_ELEV_Y + 0.002 - Y1, 0.07), 'eisen')
    for s in (-1, 1):
        balken(t, (s * 0.04, Y1 + 0.02, zm + s * 0.10), (s * 0.02, BZ_ELEV_Y - 0.04, zm + s * 0.03), 0.04, 0.03,
               'eisen', oben=(1, 0, 0))
    zyl(t, (-0.075, BZ_ELEV_Y, zm), (0.075, BZ_ELEV_Y, zm), 0.022, 'eisen', seg=8)
    return t.objekt('TurretBody', Matrix.Translation(B(P)))


def bz_neigeteil():
    """Neigeknoten Elevation (Ursprung in der Neigeachse): Schaft mit Eisenbaendern, Rinne,
    Schlitz fuer den Schieberzapfen, Lagerlaschen um den Zapfen, Bogenklammer, Abzugsbock,
    Magazinauflage."""
    t = Teil()
    sm = (SCHAFT_Y0 + SCHAFT_Y1) / 2
    sh = SCHAFT_Y1 - SCHAFT_Y0
    zm = BZ_TURM.z
    balken(t, (0, sm, SCHAFT_Z0), (0, sm, SCHAFT_Z1), SCHAFT_B, sh, 'holz_glatt')
    for z, l in ((SCHAFT_Z0 + 0.016, 0.03), (zm + 0.12, 0.05), (0.62, 0.05)):
        kasten(t, (0, sm, z), (SCHAFT_B + 0.016, sh + 0.016, l), 'eisenband', faser=2, v_fit=True)
    kasten(t, (0, SCHAFT_Y1 + 0.003, (KERBE + SCHAFT_Z1) / 2), (0.07, 0.008, SCHAFT_Z1 - KERBE), 'dunkel')
    s0, s1 = ZAPFEN_HINTEN - 0.035, ZAPFEN_VORN + 0.035
    kasten(t, (SCHAFT_B / 2 + 0.002, ZAPFEN_Y, (s0 + s1) / 2), (0.006, 0.036, s1 - s0), 'dunkel')
    for z in (s0 - 0.012, s1 + 0.012):
        kasten(t, (SCHAFT_B / 2 + 0.004, ZAPFEN_Y, z), (0.008, 0.07, 0.02), 'eisen')
    # Lagerlaschen beidseits des Lagerbocks, Lagerbuechse der Kurbel links
    for s in (-1, 1):
        kasten(t, (s * 0.065, (SCHAFT_Y0 + BZ_ELEV_Y - 0.045) / 2, zm), (0.02, SCHAFT_Y0 - BZ_ELEV_Y + 0.045, 0.11),
               'eisen')
    zyl(t, (SCHAFT_B / 2, KURBEL_Y, KURBEL_Z), (SCHAFT_B / 2 + 0.008, KURBEL_Y, KURBEL_Z), 0.045, 'eisen', seg=10)
    # Bogenklammer vorn
    for s in (-1, 1):
        kasten(t, (s * 0.085, SEHNE_Y - 0.01, WURZEL[1] + 0.005), (0.10, 0.17, 0.11), 'eisen')
        kasten(t, (s * 0.085, SEHNE_Y - 0.01, WURZEL[1] + 0.065), (0.11, 0.08, 0.02), 'eisenband', faser=1,
               v_fit=True)
    # Abzugsbock hinter der Kerbe, Magazinauflage und vordere Stuetzen
    kasten(t, (0, SCHAFT_Y1 + 0.035, KERBE - 0.075), (0.08, 0.07, 0.05), 'eisen')
    kasten(t, (0, MAG_Y0 - 0.008, KERBE - 0.03), (0.09, 0.016, 0.12), 'eisen')
    for s in (-1, 1):
        kasten(t, (s * 0.05, (SCHAFT_Y1 + MAG_Y0) / 2, MAG_Z1 - 0.04), (0.04, MAG_Y0 - SCHAFT_Y1, 0.06), 'eisen')
    return t.objekt('Elevation', Matrix.Translation(B((0.0, BZ_ELEV_Y, zm))))


def kurbel_bauen():
    """Kurbelrad links neben dem Schaft: Scheibe mit Eisenreifen, vier Speichenmarken aus Messing,
    Zapfen auf der Seite, die in der Ruhelage vom Schieber weg zeigt (vorderer Totpunkt)."""
    t = Teil()
    py, pz, _, _ = kurbel(0.0)
    x0, x1 = KURBEL_X0, KURBEL_X0 + 0.016
    xm, hb = (x0 + x1) / 2, (x1 - x0) / 2
    with trafo(t, verschoben(xm, KURBEL_Y, KURBEL_Z) @ ACHSE_X):
        dreh(t, [(0.0, -hb), (KURBELSCHEIBE_R, -hb), (KURBELSCHEIBE_R, hb), (0.0, hb)], 'holz', seg=20)
        dreh(t, [(KURBELSCHEIBE_R + 0.006, -hb - 0.002), (KURBELSCHEIBE_R + 0.006, hb + 0.002)], 'eisenband', seg=20,
             v_fit=True, u_rep=10)
        dreh(t, [(0.05, hb), (0.04, hb + 0.014), (0.0, hb + 0.014)], 'messing', seg=10)
    zyl(t, (SCHAFT_B / 2 + 0.008, KURBEL_Y, KURBEL_Z), (x0, KURBEL_Y, KURBEL_Z), 0.03, 'eisen', seg=8)
    c = Vector((x1 + 0.002, KURBEL_Y, KURBEL_Z))
    w0 = math.atan2(py - KURBEL_Y, pz - KURBEL_Z)
    for i in range(1, 4):
        w = w0 + i * math.pi / 2
        d = Vector((0, math.sin(w), math.cos(w)))
        balken(t, c + d * 0.05, c + d * (KURBELSCHEIBE_R - 0.004), 0.03, 0.007, 'messing', oben=(1, 0, 0))
    d = Vector((0, py - KURBEL_Y, pz - KURBEL_Z)).normalized()
    balken(t, c + d * 0.05, c + d * (KURBEL_R + 0.03), 0.07, 0.008, 'eisen', oben=(1, 0, 0))
    zyl(t, (x1, py, pz), (PLEUEL_X + 0.03, py, pz), 0.02, 'messing', seg=8)
    return t.objekt('Crank', Matrix.Translation(B((0.0, KURBEL_Y, KURBEL_Z))))


def pleuel_bauen():
    t = Teil()
    py, pz, sz, _ = kurbel(0.0)
    a = Vector((PLEUEL_X, py, pz))
    c = Vector((PLEUEL_X, ZAPFEN_Y, sz))
    balken(t, a, c, 0.05, 0.026, 'eisen', oben=(1, 0, 0))
    for p in (a, c):
        zyl(t, p - Vector((0.017, 0, 0)), p + Vector((0.017, 0, 0)), AUGE_R, 'eisen', seg=10)
    return t.objekt('Rod', Matrix.Translation(B((0.0, py, pz))))


def schieber_bauen():
    """Spannschieber: laeuft im Schaft; sichtbar sind Zapfen mit Gleitplatte im linken Schlitz und
    vorn die Klaue, zwei Finger beidseits der Bolzenrinne."""
    t = Teil()
    z = ZAPFEN_VORN
    kasten(t, (SCHAFT_B / 2 + 0.007, ZAPFEN_Y, z), (0.012, 0.06, 0.09), 'eisen')
    zyl(t, (SCHAFT_B / 2 - 0.01, ZAPFEN_Y, z), (PLEUEL_X + 0.03, ZAPFEN_Y, z), 0.02, 'eisen', seg=8)
    zyl(t, (PLEUEL_X + 0.03, ZAPFEN_Y, z), (PLEUEL_X + 0.04, ZAPFEN_Y, z), 0.03, 'messing', seg=8)
    k = KLAUE_RUHE
    y0, y1 = SCHAFT_Y1 - 0.01, SEHNE_Y + 0.02
    for s in (-1, 1):
        kasten(t, (s * 0.033, (y0 + y1) / 2, k), (0.016, y1 - y0, KLAUE_DICKE), 'eisen')
        kasten(t, (s * 0.033, y1 + 0.004, k), (0.022, 0.008, KLAUE_DICKE + 0.006), 'messing')
    kasten(t, (0, SCHAFT_Y1 + 0.006, k), (0.082, 0.01, KLAUE_DICKE), 'messing')
    return t.objekt('Slider', Matrix.Translation(B((0.0, ZAPFEN_Y, z))))


def wurfarm_bauen(seite):
    t = Teil()
    wurzel = Vector((seite * WURZEL[0], SEHNE_Y - 0.01, WURZEL[1]))
    spitze = Vector((seite * SPITZE[0], SEHNE_Y - 0.01, SPITZE[1]))
    quer = Vector((0, 1, 0)).cross((spitze - wurzel).normalized()) * seite
    if quer.z < 0:
        quer = -quer
    with trafo(t, verschoben(*wurzel) @ Matrix.Rotation(seite * ARM_FEDERWEG, 4, 'Y') @ verschoben(*(-wurzel))):
        n = 7
        pfad, schnitte = [], []
        for i in range(n + 1):
            f = i / n
            pfad.append(wurzel + (spitze - wurzel) * f + quer * (0.045 * math.sin(math.pi * f)))
            schnitte.append((ARM_D0 - (ARM_D0 - ARM_D1) * f, ARM_H0 - (ARM_H0 - ARM_H1) * f))
        zug(t, pfad, schnitte, 'holz_glatt')
        for f in (0.25, 0.55):
            i = f * n
            a = pfad[int(i)].lerp(pfad[int(i) + 1], i - int(i))
            b, h = ARM_D0 - (ARM_D0 - ARM_D1) * f + 0.016, ARM_H0 - (ARM_H0 - ARM_H1) * f + 0.016
            richtung = (pfad[int(i) + 1] - pfad[int(i)]).normalized()
            balken(t, a - richtung * 0.025, a + richtung * 0.025, b, h, 'eisenband', faser=2, v_fit=True)
        richtung = (pfad[-1] - pfad[-2]).normalized()
        balken(t, pfad[-1] - richtung * 0.045, pfad[-1] + richtung * 0.03, ARM_D1 + 0.02, ARM_H1 + 0.02, 'eisen')
    return t.objekt('Limb_L' if seite > 0 else 'Limb_R', Matrix.Translation(B(wurzel)))


def sehne_matrix(spitze, kerbe):
    z = kerbe - spitze
    l = z.length
    z.normalize()
    x = Vector((0, 1, 0)).cross(z).normalized()
    return B_matrix(x, z.cross(x), z * l, spitze)


def sehne_bauen(seite, arm):
    """Sehnenhaelfte wie beim Bolzenwerfer: Netz 1 m lang entlang lokal +z, die Knotenmatrix
    richtet und streckt es von der Armspitze zur Kerbe."""
    sx, sz = _spitze_bei(ARM_FEDERWEG, seite)
    spitze = Vector((sx, SEHNE_Y, sz))
    t = Teil()
    k = kachel('sehne')
    r = SEHNE_R
    ecken = [(-r, -r), (r, -r), (r, r), (-r, r)]
    for q in range(4):
        (x0, y0), (x1, y1) = ecken[q], ecken[(q + 1) % 4]
        t.flaeche([(x0, y0, 0), (x1, y1, 0), (x1, y1, 1), (x0, y0, 1)],
                  [(q * 0.25, 0), (q * 0.25 + 0.25, 0), (q * 0.25 + 0.25, 1 / k), (q * 0.25, 1 / k)],
                  'sehne', ((x0 + x1), (y0 + y1), 0))
    ob = t.objekt('String_L' if seite > 0 else 'String_R')
    ob.matrix_world = sehne_matrix(spitze, Vector((0.0, SEHNE_Y, KERBE)))
    bpy.context.view_layer.update()
    anhaengen(ob, arm)
    return ob


def bolzen_bauen():
    t = Teil()
    z0 = KERBE + 0.005
    l = BOLZEN_L
    y = SEHNE_Y
    r = 0.016
    ecken = [(-r, -r), (r, -r), (r, r), (-r, r)]
    for q in range(4):
        (x0, y0), (x1, y1) = ecken[q], ecken[(q + 1) % 4]
        t.flaeche([(x0, y + y0, z0), (x1, y + y1, z0), (x1, y + y1, z0 + l * 0.86), (x0, y + y0, z0 + l * 0.86)],
                  [(0.2, 0.0), (0.8, 0.0), (0.8, 0.86), (0.2, 0.86)], 'bolzen', (x0 + x1, y0 + y1, 0))
        t.flaeche([(x0 * 1.6, y + y0 * 1.6, z0 + l * 0.86), (x1 * 1.6, y + y1 * 1.6, z0 + l * 0.86), (0, y, z0 + l)],
                  [(0.2, 0.9), (0.8, 0.9), (0.5, 1.0)], 'bolzen', (x0 + x1, y0 + y1, 0.2))
    t.flaeche([(x, y + yy, z0) for x, yy in ecken], [(0.3, 0.02)] * 4, 'bolzen', (0, 0, -1))
    t.flaeche([(x * 1.6, y + yy * 1.6, z0 + l * 0.86) for x, yy in ecken], [(0.5, 0.95)] * 4, 'bolzen', (0, 0, -1))
    return t.objekt('Bolt', Matrix.Translation(B((0.0, y, z0))))


def magazin_bauen():
    """Offenes Bolzenmagazin ueber der Rinne, Scharnier am vorderen unteren Rand (Ursprung);
    Kind MagazineBolts = Bolzenstapel, Ursprung am Boden, wird beim Fuellen in y skaliert."""
    t = Teil()
    w = 0.018
    zm = (MAG_Z0 + MAG_Z1) / 2
    ym = (MAG_Y0 + MAG_Y1) / 2
    hy = MAG_Y1 - MAG_Y0
    lz = MAG_Z1 - MAG_Z0
    for z in (MAG_Z0 + w / 2, MAG_Z1 - w / 2):
        kasten(t, (0, ym, z), (2 * MAG_X, hy, w), 'holz', faser=1)
    for s in (-1, 1):
        x = s * (MAG_X - w / 2)
        kasten(t, (x, MAG_Y0 + 0.03, zm), (w, 0.06, lz - 2 * w), 'holz_glatt', faser=2)
        kasten(t, (x, MAG_Y1 - 0.025, zm), (w, 0.05, lz - 2 * w), 'holz_glatt', faser=2)
        kasten(t, (x, ym, zm), (w, hy - 0.11, 0.05), 'holz_glatt', faser=1)
        for z in (MAG_Z0 + 0.012, MAG_Z1 - 0.012):
            kasten(t, (s * MAG_X, ym, z), (0.012, hy + 0.012, 0.036), 'eisen')
    t.flaeche([(-MAG_X + w, MAG_Y0 + 0.004, MAG_Z0 + w), (MAG_X - w, MAG_Y0 + 0.004, MAG_Z0 + w),
               (MAG_X - w, MAG_Y0 + 0.004, MAG_Z1 - w), (-MAG_X + w, MAG_Y0 + 0.004, MAG_Z1 - w)],
              [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (0, 1, 0))
    mag = t.objekt('Magazine', Matrix.Translation(B((0.0, MAG_Y0, MAG_Z1))))
    t = Teil()
    x1 = MAG_X - w - 0.004
    y0, y1 = MAG_Y0 + 0.008, MAG_Y1 - 0.03
    z0, z1 = MAG_Z0 + w + 0.006, MAG_Z1 - w - 0.006
    k = kachel('bolzenstapel')

    def seite(pts, quer, aussen):
        t.flaeche(pts, [(p[quer] / k, (p[2] - z0) / (z1 - z0)) for p in pts], 'bolzenstapel', aussen)
    seite([(-x1, y1, z0), (x1, y1, z0), (x1, y1, z1), (-x1, y1, z1)], 0, (0, 1, 0))
    seite([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], 1, (1, 0, 0))
    seite([(-x1, y0, z0), (-x1, y1, z0), (-x1, y1, z1), (-x1, y0, z1)], 1, (-1, 0, 0))
    for z, n in ((z0, -1), (z1, 1)):
        t.flaeche([(-x1, y0, z), (x1, y0, z), (x1, y1, z), (-x1, y1, z)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel',
                  (0, 0, n))
    stapel = t.objekt('MagazineBolts', Matrix.Translation(B((0.0, y0, zm))))
    anhaengen(stapel, mag)
    return mag, stapel


def bz_bauen():
    teile = {}
    teile['Body'] = bz_rumpf()
    raeder = {}
    for name, x, z, R, b, seg, nieten, nd, dh in (
            ('Wheel_FL', BZ_GR_X, BZ_GR_Z, BZ_GR_R, BZ_GR_B, 26, 24, 16, BZ_GR_DORN),
            ('Wheel_FR', -BZ_GR_X, BZ_GR_Z, BZ_GR_R, BZ_GR_B, 26, 24, 16, BZ_GR_DORN),
            ('Wheel_RL', BZ_KL_X, BZ_KL_Z, BZ_KL_R, BZ_KL_B, 14, 12, 8, BZ_KL_DORN),
            ('Wheel_RR', -BZ_KL_X, BZ_KL_Z, BZ_KL_R, BZ_KL_B, 14, 12, 8, BZ_KL_DORN)):
        teile[name] = rad_bauen(name, x, z, R, b, seg, nieten, nd, dh, nabe_aussen=0.06 if R > 0.5 else 0.04)
        raeder[name] = (x, z, R, b, dh)
    wy, wz = BZ_WELLE
    r = KOLBEN_HUB
    t = Teil()
    schwungrad(t, BZ_SCHWUNG_X0, BZ_SCHWUNG_X1, wy, wz, BZ_SCHWUNG_R)
    zyl(t, (-BZ_SCHEIBE_X - 0.075, wy, wz), (BZ_SCHWUNG_X1 + 0.025, wy, wz), 0.028, 'eisen', seg=8)
    kurbelscheibe_masch(t, -0.835, -0.855, BZ_ZYL_X - 0.035, wy, wz, r)
    teile['Flywheel'] = t.objekt('Flywheel', Matrix.Translation(B((0.0, wy, wz))))
    t = Teil()
    for s in (-1, 1):
        scheibe_rad(t, s * BZ_SCHEIBE_X, BZ_SCHEIBE_B, wy, wz, BZ_SCHEIBE_R)
    teile['Pulley'] = t.objekt('Pulley', Matrix.Translation(B((0.0, wy, wz))))
    t = Teil()
    for s in (-1, 1):
        scheibe_rad(t, s * BZ_SCHEIBE_X, BZ_ANTRIEB_B, BZ_GR_R, BZ_GR_Z, BZ_ANTRIEB_R, seg=14)
    teile['PulleyDrive'] = t.objekt('PulleyDrive', Matrix.Translation(B((0.0, BZ_GR_R, BZ_GR_Z))))
    teile['Belt'], v = riemen_bauen((wz, wy), BZ_SCHEIBE_R, (BZ_GR_Z, BZ_GR_R), BZ_ANTRIEB_R,
                                    BZ_SCHEIBE_X - BZ_RIEMEN_B / 2, BZ_SCHEIBE_X + BZ_RIEMEN_B / 2)
    zp, zk = wz + r, wz + r + BZ_PLEUEL_L
    t = Teil()
    kolben_liegend(t, BZ_ZYL_X, wy, zk, zk + 0.22)
    teile['Piston'] = t.objekt('Piston', Matrix.Translation(B((BZ_ZYL_X, wy, zk))))
    t = Teil()
    pleuel_masch(t, BZ_ZYL_X, wy, zp, zk)
    teile['ConRod'] = t.objekt('ConRod', Matrix.Translation(B((BZ_ZYL_X, wy, zp))))
    teile['Flag'] = fahne_bauen(BZ_FAHNE[0], BZ_FAHNE[1], 2.28, 2.56)
    teile['Chimney'] = leer('Chimney', (0.0, BZ_SCHLOT_Y1 - 0.05, BZ_KESSEL_Z))
    # Turm: Turret > TurretBody, Elevation > (Crank, Rod, Slider, Limb_L/R > String, Bolt, Magazine > MagazineBolts, Muzzle)
    teile['Turret'] = leer('Turret', tuple(BZ_TURM))
    teile['TurretBody'] = bz_turmkoerper()
    teile['Elevation'] = bz_neigeteil()
    teile['Crank'] = kurbel_bauen()
    teile['Rod'] = pleuel_bauen()
    teile['Slider'] = schieber_bauen()
    for seite, kurz in ((1, 'L'), (-1, 'R')):
        arm = wurfarm_bauen(seite)
        teile['Limb_' + kurz] = arm
        teile['String_' + kurz] = sehne_bauen(seite, arm)
    teile['Bolt'] = bolzen_bauen()
    teile['Magazine'], teile['MagazineBolts'] = magazin_bauen()
    teile['Muzzle'] = leer('Muzzle', (0.0, SEHNE_Y, KERBE + 0.005 + BOLZEN_L))
    bpy.context.view_layer.update()
    for n in ('TurretBody', 'Elevation'):
        anhaengen(teile[n], teile['Turret'])
    bpy.context.view_layer.update()
    for n in ('Crank', 'Rod', 'Slider', 'Limb_L', 'Limb_R', 'Bolt', 'Magazine', 'Muzzle'):
        anhaengen(teile[n], teile['Elevation'])
    bpy.context.view_layer.update()
    sx, sz = arm_spitze(1, 1.0)
    info = {
        'name': 'bolzen', 'datei': 'steam_tank_crossbow.glb', 'turm': BZ_TURM,
        'neig': ('Elevation', 'Crank', 'Rod', 'Slider', 'Limb_L', 'Limb_R', 'String_L', 'String_R', 'Bolt',
                 'Magazine', 'MagazineBolts'),
        'achse': Vector((0.0, BZ_ELEV_Y, BZ_TURM.z)),
        'neigung': BZ_NEIGUNG, 'ruecklauf': 0.0, 'schwenk_ziel': BZ_SCHWENK,
        'phasen': [0.0, 0.25, 0.5, 0.75, PHASE_HINTEN],
        'mech': ('Crank', 'Rod'),
        'trommel_y0': BZ_TURM.y, 'kranz_y1': BZ_TURM.y,
        'raeder': raeder,
        'riemen_v': v, 'scheibe_r': BZ_SCHEIBE_R, 'antrieb_r': BZ_ANTRIEB_R, 'antrieb_achse': 'vorn',
        'kolben': {'x': BZ_ZYL_X, 'y': wy, 'z_welle': wz, 'r': r, 'L': BZ_PLEUEL_L, 'z_kreuz': zk,
                   'zylinder': (zk + 0.06, zk + 0.28)},
        'extra': ('Armbrust (Spanntrieb schiebt wie beim Bolzenwerfer): Kurbel y %.3f z %.3f Radius %.3f, Pleuel %.3f '
                  'bei x %.3f, Schieberzapfen y %.3f vorn z %.4f hinten z %.4f, Hub %.4f, Klaue %.4f vor dem Zapfen, '
                  'Kerbe z %.4f, Sehne in der Kerbe bei Phase %.4f; Wurfarme Federweg %.4f rad (Spitze gespannt '
                  'x %.3f z %.3f), Bolzenspitze z %.3f, Spannweite %.2f m; Magazin Scharnier y %.3f z %.3f, '
                  'Kippen %.2f rad' % (KURBEL_Y, KURBEL_Z, KURBEL_R, PLEUEL_L, PLEUEL_X, ZAPFEN_Y, ZAPFEN_VORN,
                                       ZAPFEN_HINTEN, HUB, KLAUE_ABST, KERBE, PHASE_HINTEN, ARM_FEDERWEG, sx, sz,
                                       KERBE + 0.005 + BOLZEN_L, 2 * SPITZE[0], MAG_Y0, MAG_Z1, MAGAZIN_KIPP)),
    }
    return teile, info


# =============================================================================
# Kanonenpanzer
# =============================================================================

KN_R, KN_RB, KN_RX = 0.725, 0.22, 1.12         # vier gleiche Raeder (Durchmesser 1,45)
KN_ZV, KN_ZH = 1.06, -1.06
KN_DORN = 0.065
KN_HX = 0.62
KN_PROFIL = [(-1.70, 0.40), (-1.70, 1.13), (-1.58, 1.25), (1.10, 1.25), (1.48, 0.83), (1.48, 0.59), (1.28, 0.30),
             (-1.52, 0.30)]
KN_DACH = 1.25
KN_TURM = Vector((0.0, 1.30, 0.35))
KN_KRANZ_R, KN_TROMMEL_R, KN_TROMMEL_Y1 = 0.54, 0.50, 1.36
KN_ELEV_Y = 1.51                # Schildzapfen der Rohrwiege = Neigeachse
KN_SCHLITTEN_Y = 0.04           # Schlittenboden ueber der Neigeachse (Gleitbalken oben bei 0,035)
KN_SEELE_Y = 0.27               # Rohrachse ueber der Neigeachse
KN_ROHR_Z1 = 0.92               # Muendung vor der Turmachse
KN_RUECKLAUF = 0.35
KN_NEIGUNG = (-15.0, 10.0)
KN_KESSEL = (1.71, -1.25)       # Kesselachse (y, z), quer
KN_KESSEL_R, KN_KESSEL_X = 0.38, 0.45
KN_SCHLOT_X, KN_SCHLOT_R, KN_SCHLOT_Y1 = 0.25, 0.10, 3.00
KN_SCHLOT_Z0 = -1.35                    # Fuss auf dem Kessel (hinter der Kesselachse)
KN_SCHLOT_RICHTUNG = (0.45, 0.80, -0.25) # erstes Stueck: seitlich nach aussen, etwas nach hinten, aufwaerts
KN_SCHLOT_L1 = 0.32                     # Laenge bis zum Knick, danach senkrecht
KN_WELLE = (1.00, -0.25)
KN_SCHEIBE_R, KN_SCHEIBE_X, KN_SCHEIBE_B = 0.13, 0.72, 0.08
KN_ANTRIEB_R, KN_ANTRIEB_B = 0.24, 0.09         # auf der Hinterachse
KN_RIEMEN_B = 0.06
KN_SCHWUNG_R, KN_SCHWUNG_X0, KN_SCHWUNG_X1 = 0.32, 0.80, 0.88  # beidseits
KN_ZYL_X = 0.935                # zwei Dampfzylinder, beidseits
KN_PLEUEL_L = 0.28
KN_FAHNE = (-0.56, -1.50)
KN_WANGE = [(-0.30, 1.36), (0.28, 1.36), (0.28, 1.50), (0.12, 1.60), (-0.12, 1.60), (-0.30, 1.48)]  # (z rel, y)
KN_WANGE_X0, KN_WANGE_X1 = 0.29, 0.38
KN_GLEIT_X0, KN_GLEIT_X1 = 0.155, 0.245         # Gleitbalken der Rohrwiege
KN_GLEIT_Z0, KN_GLEIT_Z1 = -0.95, 0.32
KN_SCHL_Z0, KN_SCHL_Z1 = -0.50, 0.36            # Schlitten
KN_SCHWENK = 80                                 # Grad je Seite (Vorgabe)
# Kugelmagazin hinten auf dem Schlitten: schraege Rinne ueber der Pulverkammer, steigt nach hinten an;
# Ball_1 (naechster Schuss) liegt unten am Ladetor, die anderen rutschen um KB_ABST entlang der Rinne nach
KB_R = 0.09                     # Kugelradius (Seele an der Muendung 0,14)
KB_ABST = 0.185                 # Abstand zweier Kugeln entlang der Rinne = Nachrutschweite
KB_W = math.radians(45)         # Neigung der Rinne gegen die Rohrachse, steigt nach hinten
KB_FEED_Z = -0.40               # Ball_1 ueber der Kammer, z relativ zur Turmachse
KB_FEED_DY = 0.15 + KB_R + 0.025  # Ball_1 ueber der Rohrachse (Kammer aussen 0,15)
KB_SPALT, KB_WAND = 0.008, 0.025
KB_ENDE = 2 * KB_ABST + KB_R + 0.12   # Innenkante der hinteren Stirn, entlang der Rinne ab Ball_1
KB_DECKEL_U0 = 2 * KB_ABST + KB_R + 0.012
KB_SEITE_V1 = 0.055             # Oberkante der Seitenbretter ueber der Kugelmitte (Kugeln sichtbar)
KB_DECKEL_KIPP = 1.40           # rad, Klappe auf zum Nachladen
KB_D = Vector((0.0, math.sin(KB_W), -math.cos(KB_W)))      # entlang der Rinne nach hinten oben
# Ladeloch oben in der Pulverkammer unter Ball_1, mit Klappe BreechHatch (Fallklappe, oeffnet nach innen)
KN_KAMMER_R, KN_ROHR_SEG = 0.15, 10
LOCH_Z0, LOCH_Z1 = -0.52, -0.30         # Ladeloch, z relativ zur Turmachse (Ball_1 bei -0.40)
LOCH_SEKTOREN = (6, 7, 8)               # Sektoren des Rohrprofils (seg 10, Sektor 7 = oben), +-54 Grad
LUKE_R0, LUKE_R1 = 0.152, 0.166         # Klappe innen/aussen (Radius um die Rohrachse)
LUKE_AUF = 1.05                         # rad: BreechHatch.rotation.z = +LUKE_AUF ist offen (nach innen)
LOCH_TIEF = -0.145                      # Boden des dunklen Schachts unter dem Loch, relativ zur Rohrachse
KB_BODEN_U0 = 0.044                     # Rinnenboden endet hier (offenes unteres Ende ueber dem Loch)
KB_SEITE_U0 = -0.05                     # Seitenbretter fuehren Ball_1 bis hierher
KB_N = Vector((0.0, math.cos(KB_W), math.sin(KB_W)))       # senkrecht dazu, offene Seite


def kn_rumpf():
    t = Teil()
    P = KN_TURM
    rumpf(t, KN_PROFIL, KN_HX, (-1.55, -0.85, 0.20, 0.90), (1.00,))
    a, c = KN_PROFIL[3], KN_PROFIL[4]
    n = Vector((0, c[0] - a[0], a[1] - c[1])).normalized()
    platte(t, a, c, KN_HX, n)
    mz, my = (a[0] + c[0]) / 2, (a[1] + c[1]) / 2
    for s in (-1, 1):
        schlitz(t, (s * 0.30, my + n.y * 0.023, mz + n.z * 0.023), n)
        schlitz(t, (s * KN_HX, 1.07, -1.35), (s, 0, 0), breite=0.18)
    schlitz(t, (0, 1.07, -1.70), (0, 0, -1), breite=0.22)
    feuertuer(t, -1.70, 0.65)
    luke(t, 0.38, KN_DACH, -0.78, r=0.13)
    stachelbug(t, 1.48, 0.71, 0.58, (0.0, 0.26, -0.26, 0.48, -0.48), 0.21)
    for z in (KN_ZV, KN_ZH):
        zyl(t, (-0.98, KN_R, z), (0.98, KN_R, z), 0.05, 'eisen', seg=8)
        for s in (-1, 1):
            kasten(t, (s * (KN_HX + 0.025), KN_R, z), (0.05, 0.20, 0.22), 'eisen')
    wy, wz = KN_WELLE
    for s in (-1, 1):
        kasten(t, (s * (KN_HX + 0.02), wy, wz), (0.04, 0.14, 0.16), 'eisen')
    drehkranz(t, P, KN_KRANZ_R, KN_DACH - 0.01, n_nieten=8)
    # liegender Querkessel auf zwei Saetteln, zwei Schornsteine, Dampfdom
    yk, zk = KN_KESSEL
    r, hx = KN_KESSEL_R, KN_KESSEL_X
    with trafo(t, verschoben(0, yk, zk) @ ACHSE_X):
        dreh(t, [(0.0, -hx - 0.08), (0.18, -hx - 0.066), (0.30, -hx - 0.036), (r, -hx), (r, hx), (0.30, hx + 0.036),
                 (0.18, hx + 0.066), (0.0, hx + 0.08)], 'kessel', seg=12, u_rep=3)
        for y in (-hx + 0.05, hx - 0.05):
            messingband(t, r, y, seg=12)
        for y in (-0.28, 0.28):
            dreh(t, [(r + 0.006, y - 0.03), (r + 0.006, y + 0.03)], 'eisenband', seg=12, v_fit=True, u_rep=12)
        for s in (-1, 1):
            zyl(t, (0, s * (hx + 0.06), 0), (0, s * (hx + 0.095), 0), 0.12, 'eisen', seg=8)
    for s in (-1, 1):
        kasten(t, (s * 0.28, (KN_DACH + yk - r + 0.04) / 2, zk), (0.10, yk - r + 0.04 - KN_DACH, 0.62), 'holz', faser=0)
        dz = KN_SCHLOT_Z0 - zk
        schornstein_knick(t, s * KN_SCHLOT_X, KN_SCHLOT_Z0, yk + math.sqrt(r * r - dz * dz) - 0.01,
                          (s * KN_SCHLOT_RICHTUNG[0], KN_SCHLOT_RICHTUNG[1], KN_SCHLOT_RICHTUNG[2]), KN_SCHLOT_L1,
                          KN_SCHLOT_Y1, KN_SCHLOT_R)
    with trafo(t, verschoben(0, 0, zk)):
        dreh(t, [(0.095, yk + r - 0.06), (0.095, yk + r + 0.08), (0.065, yk + r + 0.12), (0.0, yk + r + 0.13)],
             'messing', seg=10)
        zyl(t, (0, yk + r + 0.12, 0), (0, yk + r + 0.20, 0), 0.02, 'messing', seg=6)
        zyl(t, (0, yk + r + 0.20, 0), (0, yk + r + 0.24, 0), 0.034, 'messing', seg=6, r2=0.01)
        zyl(t, (0, yk, r - 0.01), (0, yk, r + 0.035), 0.055, 'messing', seg=10)
        scheibe(t, (0, yk, r + 0.036), 0.042, (0, 0, 1), 'zifferblatt', seg=10)
    # zwei liegende Dampfzylinder vor den Kurbeln, Dampfrohre vom Kessel an der Rumpfwand entlang
    zkr = wz + KOLBEN_HUB + KN_PLEUEL_L
    zr = zkr + 0.17
    for s in (-1, 1):
        dampfzylinder_liegend(t, s * KN_ZYL_X, wy, zkr + 0.06, zkr + 0.28, 0.055, zkr - 0.19, s * KN_HX)
        rohrleitung(t, [(s * 0.40, 1.55, -0.905), (s * 0.645, 1.55, -0.905), (s * 0.645, 1.15, -0.905),
                        (s * 0.645, 1.15, zr), (s * KN_ZYL_X, 1.15, zr), (s * KN_ZYL_X, wy + 0.05, zr)])
    fahnenstange(t, KN_FAHNE[0], KN_FAHNE[1], KN_DACH, 2.47)
    return t.objekt('Body')


def kn_turmkoerper():
    """Drehtrommel, zwei Holzwangen mit Eisenbaendern und Lagerdeckeln, Querriegel unten,
    Schildzapfen (die Rohrwiege neigt sich um sie)."""
    t = Teil()
    P = KN_TURM
    trommel(t, P, KN_TROMMEL_R, KN_TROMMEL_Y1)
    for s in (-1, 1):
        x0 = KN_WANGE_X0 if s > 0 else -KN_WANGE_X1
        auszug(t, [(x0, y, z + P.z) for z, y in KN_WANGE], (KN_WANGE_X1 - KN_WANGE_X0, 0, 0), 'holz')
        xa = s * (KN_WANGE_X1 + 0.005)
        for dz in (-0.22, 0.20):
            lo, hi = profil_hoehen(KN_WANGE, dz)
            kasten(t, (xa, (lo + hi) / 2, P.z + dz), (0.01, hi - lo + 0.01, 0.05), 'eisenband', faser=2, v_fit=True)
        kasten(t, (s * (KN_WANGE_X0 + KN_WANGE_X1) / 2, 1.585, P.z), (KN_WANGE_X1 - KN_WANGE_X0 + 0.012, 0.05, 0.15),
               'eisen')
        for dz in (-0.055, 0.055):
            zyl(t, (s * KN_WANGE_X1, 1.59, P.z + dz), (s * (KN_WANGE_X1 + 0.015), 1.59, P.z + dz), 0.014, 'messing',
                seg=6)
        zyl(t, (s * 0.17, KN_ELEV_Y, P.z), (s * (KN_WANGE_X1 + 0.012), KN_ELEV_Y, P.z), 0.03, 'eisen', seg=6)
        zyl(t, (s * (KN_WANGE_X1 + 0.012), KN_ELEV_Y, P.z), (s * (KN_WANGE_X1 + 0.03), KN_ELEV_Y, P.z), 0.05,
            'messing', seg=6)
    for dz in (-0.22, 0.20):
        kasten(t, (0, 1.375, P.z + dz), (2 * KN_WANGE_X0, 0.03, 0.10), 'holz_glatt', faser=0)
    return t.objekt('TurretBody', Matrix.Translation(B(P)))


def kn_wiege():
    """Neigeknoten Elevation = Rohrwiege (Ursprung in der Neigeachse): zwei Gleitbalken aus Holz mit
    Eisenbaendern, Zapfenaugen, Querriegel, hinten ein Prellklotz mit Eisenstirn."""
    t = Teil()
    E = Vector((0.0, KN_ELEV_Y, KN_TURM.z))
    z0, z1 = E.z + KN_GLEIT_Z0, E.z + KN_GLEIT_Z1
    xm, bx = (KN_GLEIT_X0 + KN_GLEIT_X1) / 2, KN_GLEIT_X1 - KN_GLEIT_X0
    for s in (-1, 1):
        balken(t, (s * xm, E.y, z0), (s * xm, E.y, z1), bx, 0.07, 'holz')
        for dz in (-0.75, -0.40, 0.22):
            kasten(t, (s * (KN_GLEIT_X1 + 0.004), E.y, E.z + dz), (0.008, 0.07, 0.05), 'eisenband', faser=1,
                   v_fit=True)
            kasten(t, (s * xm, E.y - 0.039, E.z + dz), (bx + 0.016, 0.008, 0.05), 'eisenband', faser=0, v_fit=True)
        zyl(t, (s * KN_GLEIT_X1, E.y, E.z), (s * (KN_GLEIT_X1 + 0.015), E.y, E.z), 0.03, 'eisen', seg=8)
    for zz in (E.z + 0.29, E.z - 0.91):
        kasten(t, (0, E.y, zz), (2 * KN_GLEIT_X0, 0.05, 0.06), 'holz_glatt', faser=0)
    # Prellklotz hinten auf den Gleitbalken: der Schlitten stoesst bei vollem Ruecklauf fast an
    zs = E.z + KN_SCHL_Z0 - KN_RUECKLAUF - 0.012            # Eisenstirn vorn
    kasten(t, (0, E.y + 0.035 + 0.035, zs - 0.004 - 0.04), (2 * KN_GLEIT_X1, 0.07, 0.08), 'holz', faser=0)
    kasten(t, (0, E.y + 0.035 + 0.035, zs - 0.004), (2 * KN_GLEIT_X1 - 0.02, 0.06, 0.008), 'eisen')
    return t.objekt('Elevation', Matrix.Translation(B(E)))


def kn_schlitten():
    """Schlitten (Knoten Sled, Kind von Elevation): Holztrog mit Bodenbrett, zwei Seitenbrettern,
    Fuehrungsklotz zwischen den Gleitbalken und Richtkeil unter der Kammer; Eisenbaender."""
    t = Teil()
    y0 = KN_ELEV_Y + KN_SCHLITTEN_Y
    zm = KN_TURM.z
    z0, z1 = zm + KN_SCHL_Z0, zm + KN_SCHL_Z1
    l, zc = z1 - z0, (z0 + z1) / 2
    kasten(t, (0, y0 + 0.015, zc), (0.55, 0.03, l), 'holz_glatt', faser=2)
    for s in (-1, 1):
        kasten(t, (s * 0.255, y0 + 0.115, zc), (0.04, 0.17, l), 'holz', faser=2)
        for dz in (0.06, 0.30):
            kasten(t, (s * 0.279, y0 + 0.115, zm + dz), (0.008, 0.18, 0.05), 'eisenband', faser=1, v_fit=True)
            kasten(t, (s * 0.255, y0 + 0.204, zm + dz), (0.048, 0.008, 0.05), 'eisenband', faser=0, v_fit=True)
        kasten(t, (s * 0.279, y0 + 0.11, z0 + 0.03), (0.008, 0.15, 0.05), 'eisen')
    kasten(t, (0, y0 - 0.0375, zm - 0.15), (0.29, 0.075, 0.50), 'holz_glatt', faser=2)
    kasten(t, (0, y0 + 0.055, zm - 0.415), (0.16, 0.05, 0.15), 'holz_glatt', faser=0)
    return t.objekt('Sled', Matrix.Translation(B((0.0, y0, zm))))


def kn_rohr():
    """Bombarde: Pulverkammer (schmaler) und Flug aus zwoelf geschmiedeten Staeben, darueber
    dicke Eisenringe, Muendungswulst, Traube hinten, Zuendloch. Liegt im Schlitten."""
    t = Teil()
    P = KN_TURM
    ya = KN_ELEV_Y + KN_SEELE_Y
    with trafo(t, verschoben(0, ya, P.z) @ ACHSE_Z):
        dreh(t, [(0.0, -0.71), (0.06, -0.68), (0.045, -0.645), (0.15, -0.60)], 'eisen', seg=10)
        dreh(t, [(0.15, -0.60), (0.15, LOCH_Z0), (0.15, LOCH_Z1), (0.15, -0.20), (0.20, -0.17), (0.20, 0.80)], 'staebe',
             seg=KN_ROHR_SEG, u_rep=2, ohne={(1, j) for j in LOCH_SEKTOREN})
        dreh(t, [(0.20, 0.80), (0.245, 0.815), (0.245, 0.905), (0.225, 0.92), (0.14, 0.92), (0.14, 0.72)],
             'eisen', seg=10)
        dreh(t, [(0.14, 0.72), (0.0, 0.72)], 'dunkel', seg=10)
        dreh(t, [(0.15, -0.29), (0.175, -0.26), (0.15, -0.23)], 'eisen', seg=10)
        dreh(t, [(0.15, LOCH_Z0 - 0.025), (0.163, LOCH_Z0 - 0.02), (0.163, LOCH_Z0 - 0.005), (0.15, LOCH_Z0)], 'eisen',
             seg=10)
        for y in (-0.08, 0.20, 0.48, 0.74):
            dreh(t, [(0.20, y - 0.032), (0.228, y), (0.20, y + 0.032)], 'eisen', seg=10)
    zyl(t, (-0.135, ya + 0.05, P.z - 0.57), (-0.17, ya + 0.05, P.z - 0.57), 0.02, 'messing', seg=6)  # Zuendloch seitlich
    # fester Rand an der freien Kante der Klappe (216..226 Grad), auf ihm liegt die Klappe zu auf
    schale(t, [loch_winkel()[0], LUKE_W0], 0.149, LUKE_R1, P.z + LOCH_Z0, P.z + LOCH_Z1)
    # dunkler Schacht unter dem Ladeloch: die Rohrhaut ist nur eine Flaeche, ohne ihn saehe man durchs Rohr
    za, zb = P.z + LOCH_Z0, P.z + LOCH_Z1
    rand = [loch_punkt(w) for w in loch_winkel()]
    xl, yl = rand[-1][0], rand[-1][1]
    for z, n in ((za, 1), (zb, -1)):
        t.flaeche([(-xl, ya + LOCH_TIEF, z), (xl, ya + LOCH_TIEF, z)] + [(x, ya + y, z) for x, y in reversed(rand)],
                  [(0, 0), (1, 0)] + [(0.5, 1)] * len(rand), 'dunkel', (0, 0, n))
    for sx in (-1, 1):
        t.flaeche([(sx * xl, ya + LOCH_TIEF, za), (sx * xl, ya + LOCH_TIEF, zb), (sx * xl, ya + yl, zb),
                   (sx * xl, ya + yl, za)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (-sx, 0, 0))
    t.flaeche([(-xl, ya + LOCH_TIEF, za), (xl, ya + LOCH_TIEF, za), (xl, ya + LOCH_TIEF, zb), (-xl, ya + LOCH_TIEF, zb)],
              [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (0, 1, 0))
    return t.objekt('Barrel', Matrix.Translation(B((0.0, ya, P.z))))


def kb_feed():
    return Vector((0.0, KN_ELEV_Y + KN_SEELE_Y + KB_FEED_DY, KN_TURM.z + KB_FEED_Z))


def kb_rahmen():
    """Lokaler Rahmen der Rinne: x quer, y = entlang der Rinne (u), z = offene Seite (v), Ursprung Ball_1."""
    F = kb_feed()
    M = Matrix.Identity(4)
    for i in range(3):
        M[i][1], M[i][2] = KB_D[i], KB_N[i]
    return Matrix.Translation(F) @ M


def kn_kugelmagazin():
    """Knoten BallMagazine (Kind von Sled, macht den Ruecklauf mit): offene Holzrinne, unten offen
    ueber dem Ladeloch (Ball_1 liegt auf der Klappe BreechHatch, die Seitenbretter fuehren ihn),
    Stirn hinten, Eisenbaender, zwei Eisenstuetzen auf den Rohrreif hinter dem Loch; Kinder
    Ball_1..Ball_3 (Ursprung in der Kugelmitte) und MagazineLid (Klappe ueber der Einfuellmuendung,
    Ursprung im Scharnier)."""
    t = Teil()
    w_in = KB_R + KB_SPALT
    xa = w_in + KB_WAND / 2
    v0 = -(KB_R + KB_SPALT)             # Innenseite Boden
    u0 = -(KB_R + KB_SPALT)             # Innenseite Ladetor
    u_hinten = KB_ENDE + KB_WAND
    with trafo(t, kb_rahmen()):
        kasten(t, (0, (KB_BODEN_U0 + u_hinten) / 2, v0 - KB_WAND / 2),
               (2 * (w_in + KB_WAND), u_hinten - KB_BODEN_U0, KB_WAND), 'holz_glatt', faser=1)
        for sx in (-1, 1):
            hv = KB_SEITE_V1 - v0 + KB_WAND
            kasten(t, (sx * xa, (KB_SEITE_U0 + u_hinten) / 2, KB_SEITE_V1 - hv / 2),
                   (KB_WAND, u_hinten - KB_SEITE_U0, hv), 'holz', faser=1)
        hv = KB_SEITE_V1 - v0
        kasten(t, (0, KB_ENDE + KB_WAND / 2, v0 + hv / 2), (2 * w_in, KB_WAND, hv), 'holz', faser=0)
        for u in (0.08, 0.30):
            kasten(t, (0, u, v0 - KB_WAND - 0.004), (2 * (w_in + KB_WAND) + 0.016, 0.04, 0.008), 'eisenband', faser=0,
                   v_fit=True)
            for sx in (-1, 1):
                kasten(t, (sx * (w_in + KB_WAND + 0.004), u, (KB_SEITE_V1 + v0 - KB_WAND) / 2 - 0.004),
                       (0.008, 0.04, KB_SEITE_V1 - v0 + KB_WAND + 0.008), 'eisenband', faser=2, v_fit=True)
        # Scharnierstifte an der hinteren Stirn
        uh, vh = KB_ENDE + KB_WAND, KB_SEITE_V1 + 0.012
        for sx in (-1, 1):
            zyl(t, (sx * (w_in + KB_WAND + 0.003), uh, vh), (sx * (w_in + KB_WAND + 0.019), uh, vh), 0.012, 'eisen', seg=6)
    # zwei Eisenstuetzen vom Rinnenboden senkrecht auf den Rohrreif hinter dem Ladeloch
    F = kb_feed()
    ya = KN_ELEV_Y + KN_SEELE_Y
    vb = v0 - KB_WAND
    z_reif = KN_TURM.z + LOCH_Z0 - 0.0125
    u_st = (F.z + KB_N.z * vb - z_reif) / -KB_D.z
    for sx in (-1, 1):
        oben = F + KB_D * u_st + KB_N * vb + Vector((sx * 0.10, 0, 0))
        unten = Vector((sx * 0.10, ya + math.sqrt(0.163 ** 2 - 0.10 ** 2) - 0.006, oben.z))
        balken(t, oben + Vector((0, 0.01, 0)), unten, 0.025, 0.02, 'eisen', oben=(1, 0, 0))
    mag = t.objekt('BallMagazine', Matrix.Translation(B(F)))
    kugeln = []
    for k in range(3):
        t = Teil()
        c = F + KB_D * (k * KB_ABST)
        r = KB_R
        prof = [(r * math.sin(math.pi * i / 4), -r * math.cos(math.pi * i / 4)) for i in range(5)]
        with trafo(t, verschoben(*c)):
            dreh(t, prof, 'eisen', seg=6)
        kugeln.append(t.objekt('Ball_%d' % (k + 1), Matrix.Translation(B(c))))
    # Klappe: Brett mit Eisenrand, Griff vorn, zwei Scharnierlappen hinten
    t = Teil()
    uh, vh = KB_ENDE + KB_WAND, KB_SEITE_V1 + 0.012
    with trafo(t, kb_rahmen()):
        u1 = uh - 0.002
        kasten(t, (0, (KB_DECKEL_U0 + u1) / 2, KB_SEITE_V1 + 0.002 + 0.01), (2 * (w_in + KB_WAND), u1 - KB_DECKEL_U0,
                                                                              0.02), 'holz', faser=1)
        kasten(t, (0, KB_DECKEL_U0 + 0.012, KB_SEITE_V1 + 0.026), (2 * (w_in + KB_WAND) - 0.02, 0.024, 0.008),
               'eisen')
        kasten(t, (0, KB_DECKEL_U0 + 0.05, KB_SEITE_V1 + 0.04), (0.08, 0.02, 0.02), 'messing')
        for sx in (-1, 1):
            kasten(t, (sx * (w_in + KB_WAND - 0.02), uh - 0.022, vh + 0.004), (0.03, 0.04, 0.016), 'eisen')
    H = kb_feed() + KB_D * uh + KB_N * vh
    deckel = t.objekt('MagazineLid', Matrix.Translation(B(H)))
    return mag, kugeln, deckel


def loch_winkel():
    """Winkel der Rohrprofil-Ecken am Ladeloch (wie in dreh: w = 2 pi j / seg)."""
    j0, j1 = LOCH_SEKTOREN[0], LOCH_SEKTOREN[-1] + 1
    return [2 * math.pi * j / KN_ROHR_SEG for j in range(j0, j1 + 1)]


def loch_punkt(w, r=KN_KAMMER_R):
    """Rohrprofil-Ecke als (x, y relativ zur Rohrachse): dreh legt (r cos w, -r sin w) im Spiel."""
    return (r * math.cos(w), -r * math.sin(w))


def luke_scharnier():
    """Scharnierachse der Ladeluke: an der Kante bei 324 Grad, aber 4 mm innerhalb der Schachtwand
    (x = Lochkante - 0.004), sonst schnitte die Klappe beim Aufgehen die Wand."""
    w = loch_winkel()[-1]
    _, y = loch_punkt(w, (LUKE_R0 + LUKE_R1) / 2)
    x = loch_punkt(w)[0] - 0.004
    return Vector((x, KN_ELEV_Y + KN_SEELE_Y + y, KN_TURM.z + (LOCH_Z0 + LOCH_Z1) / 2))


def schale(t, ws, r0, r1, za, zb, mat_innen='dunkel'):
    """Gewoelbte Eisenschale ueber dem Rohr: Sektoren zwischen den Winkeln ws (wie dreh), Radius r0
    bis r1, z von za bis zb (Spielkoordinaten, Rohrachse bei y KN_ELEV_Y + KN_SEELE_Y)."""
    ya = KN_ELEV_Y + KN_SEELE_Y

    def p(w, r, z):
        x, y = loch_punkt(w, r)
        return (x, ya + y, z)
    for wa, wb in zip(ws, ws[1:]):
        wm = (wa + wb) / 2
        n = (math.cos(wm), -math.sin(wm), 0)
        t.flaeche([p(wa, r1, za), p(wb, r1, za), p(wb, r1, zb), p(wa, r1, zb)],
                  [(0, 0), (0.3, 0), (0.3, 1), (0, 1)], 'eisen', n)
        t.flaeche([p(wa, r0, za), p(wb, r0, za), p(wb, r0, zb), p(wa, r0, zb)],
                  [(0, 0), (0.3, 0), (0.3, 1), (0, 1)], mat_innen, (-n[0], -n[1], 0))
        for z, nz in ((za, -1), (zb, 1)):
            t.flaeche([p(wa, r0, z), p(wb, r0, z), p(wb, r1, z), p(wa, r1, z)],
                      [(0, 0), (1, 0), (1, 0.1), (0, 0.1)], 'eisen', (0, 0, nz))
    for w, sg in ((ws[0], -1), (ws[-1], 1)):
        n = (sg * math.sin(w), sg * math.cos(w), 0)
        t.flaeche([p(w, r0, za), p(w, r1, za), p(w, r1, zb), p(w, r0, zb)],
                  [(0, 0), (0.1, 0), (0.1, 1), (0, 1)], 'eisen', n)


LUKE_W0 = math.radians(226)     # freie Kante der Klappe; 216..226 Grad deckt der feste Rand am Rohr


def kn_luke():
    """Knoten BreechHatch (Kind von Barrel): gewoelbte Eisenklappe ueber dem Ladeloch, Scharnier an
    der linken Kante (+x) laengs der Rohrachse; oeffnet nach innen (Fallklappe), Ball_1 faellt durch.
    Die freie Kante liegt am festen Rand (216..226 Grad), sonst kaeme die Klappe nicht ins Loch."""
    t = Teil()
    ya = KN_ELEV_Y + KN_SEELE_Y
    za, zb = KN_TURM.z + LOCH_Z0 + 0.005, KN_TURM.z + LOCH_Z1 - 0.005
    schale(t, [LUKE_W0] + loch_winkel()[1:], LUKE_R0, LUKE_R1, za, zb)
    # Griff oben, zwei Scharnierlappen an der Kante
    zm = (za + zb) / 2
    yo = ya + LUKE_R1 * math.cos(math.pi / KN_ROHR_SEG)
    kasten(t, (-0.04, yo + 0.012, zm), (0.025, 0.024, 0.07), 'messing')
    h = luke_scharnier()
    for z in (za + 0.03, zb - 0.03):
        zyl(t, (h.x, h.y, z - 0.025), (h.x, h.y, z + 0.025), 0.013, 'eisen', seg=6)
    return t.objekt('BreechHatch', Matrix.Translation(B(h)))


def schlot_knick(s):
    """Knickstelle des Schornsteins (s = +1 links / Chimney, -1 rechts / Chimney2)."""
    yk, zk = KN_KESSEL
    r = KN_KESSEL_R
    dz = KN_SCHLOT_Z0 - zk
    d = Vector((s * KN_SCHLOT_RICHTUNG[0], KN_SCHLOT_RICHTUNG[1], KN_SCHLOT_RICHTUNG[2])).normalized()
    return Vector((s * KN_SCHLOT_X, yk + math.sqrt(r * r - dz * dz) - 0.01, KN_SCHLOT_Z0)) + d * KN_SCHLOT_L1


def schornstein_knick(t, x0, z0, y_kessel, richtung, l1, y1, r):
    """Schornstein, der seitlich schraeg aus dem Kessel kommt und nach dem Knick senkrecht steigt:
    Fussflansch am Kessel, schraeges Rohr, Kugelgelenk, dann der senkrechte Teil mit Zackenkrone.
    Liefert die Knickstelle."""
    d = Vector(richtung).normalized()
    b = Vector((x0, y_kessel, z0))
    k = b + d * l1
    zyl(t, b - d * 0.03, b + d * 0.04, r + 0.035, 'eisen', seg=10)
    zyl(t, b, k, r * 0.94, 'eisen', seg=10, deckel='keine')
    prof = [((r + 0.01) * math.sin(math.pi * i / 4), -(r + 0.01) * math.cos(math.pi * i / 4)) for i in range(5)]
    with trafo(t, verschoben(*k)):
        dreh(t, prof, 'eisen', seg=8)
    schornstein(t, k.x, k.z, k.y + 0.02, y1, r)
    return k


def kn_bauen():
    teile = {}
    teile['Body'] = kn_rumpf()
    raeder = {}
    for name, x, z in (('Wheel_FL', KN_RX, KN_ZV), ('Wheel_FR', -KN_RX, KN_ZV),
                       ('Wheel_RL', KN_RX, KN_ZH), ('Wheel_RR', -KN_RX, KN_ZH)):
        teile[name] = rad_bauen(name, x, z, KN_R, KN_RB, 16, 16, 12, KN_DORN, nabe_aussen=0.07)
        raeder[name] = (x, z, KN_R, KN_RB, KN_DORN)
    wy, wz = KN_WELLE
    r = KOLBEN_HUB
    t = Teil()
    for s in (-1, 1):
        x0, x1 = (KN_SCHWUNG_X0, KN_SCHWUNG_X1) if s > 0 else (-KN_SCHWUNG_X1, -KN_SCHWUNG_X0)
        schwungrad(t, x0, x1, wy, wz, KN_SCHWUNG_R, speichen=4, seg=12)
        kurbelscheibe_masch(t, s * KN_SCHWUNG_X1, s * (KN_SCHWUNG_X1 + 0.02), s * (KN_ZYL_X + 0.035), wy, wz, r)
    zyl(t, (-KN_SCHWUNG_X1 - 0.02, wy, wz), (KN_SCHWUNG_X1 + 0.02, wy, wz), 0.03, 'eisen', seg=8)
    teile['Flywheel'] = t.objekt('Flywheel', Matrix.Translation(B((0.0, wy, wz))))
    t = Teil()
    for s in (-1, 1):
        scheibe_rad(t, s * KN_SCHEIBE_X, KN_SCHEIBE_B, wy, wz, KN_SCHEIBE_R, seg=8)
    teile['Pulley'] = t.objekt('Pulley', Matrix.Translation(B((0.0, wy, wz))))
    t = Teil()
    for s in (-1, 1):
        scheibe_rad(t, s * KN_SCHEIBE_X, KN_ANTRIEB_B, KN_R, KN_ZH, KN_ANTRIEB_R, seg=10)
    teile['PulleyDrive'] = t.objekt('PulleyDrive', Matrix.Translation(B((0.0, KN_R, KN_ZH))))
    teile['Belt'], v = riemen_bauen((wz, wy), KN_SCHEIBE_R, (KN_ZH, KN_R), KN_ANTRIEB_R,
                                    KN_SCHEIBE_X - KN_RIEMEN_B / 2, KN_SCHEIBE_X + KN_RIEMEN_B / 2)
    zp, zk = wz + r, wz + r + KN_PLEUEL_L
    t = Teil()
    for s in (-1, 1):
        kolben_liegend(t, s * KN_ZYL_X, wy, zk, zk + 0.21)
    teile['Piston'] = t.objekt('Piston', Matrix.Translation(B((0.0, wy, zk))))
    t = Teil()
    for s in (-1, 1):
        pleuel_masch(t, s * KN_ZYL_X, wy, zp, zk)
    teile['ConRod'] = t.objekt('ConRod', Matrix.Translation(B((0.0, wy, zp))))
    teile['Flag'] = fahne_bauen(KN_FAHNE[0], KN_FAHNE[1], 2.17, 2.45, laenge=0.32)
    yk, zkk = KN_KESSEL
    for s, n in ((1, 'Chimney'), (-1, 'Chimney2')):
        k = schlot_knick(s)
        teile[n] = leer(n, (k.x, KN_SCHLOT_Y1 - 0.05, k.z))
    # Turm: Turret > TurretBody, Elevation (Wiege) > Sled > Barrel > Muzzle
    teile['Turret'] = leer('Turret', tuple(KN_TURM))
    teile['TurretBody'] = kn_turmkoerper()
    teile['Elevation'] = kn_wiege()
    teile['Sled'] = kn_schlitten()
    teile['Barrel'] = kn_rohr()
    teile['Muzzle'] = leer('Muzzle', (0.0, KN_ELEV_Y + KN_SEELE_Y, KN_TURM.z + KN_ROHR_Z1))
    teile['BallMagazine'], kugeln, teile['MagazineLid'] = kn_kugelmagazin()
    teile['BreechHatch'] = kn_luke()
    for k, o in enumerate(kugeln):
        teile['Ball_%d' % (k + 1)] = o
    bpy.context.view_layer.update()
    for n in ('TurretBody', 'Elevation'):
        anhaengen(teile[n], teile['Turret'])
    bpy.context.view_layer.update()
    anhaengen(teile['Sled'], teile['Elevation'])
    bpy.context.view_layer.update()
    anhaengen(teile['Barrel'], teile['Sled'])
    bpy.context.view_layer.update()
    anhaengen(teile['Muzzle'], teile['Barrel'])
    anhaengen(teile['BreechHatch'], teile['Barrel'])
    anhaengen(teile['BallMagazine'], teile['Sled'])
    bpy.context.view_layer.update()
    for n in ('Ball_1', 'Ball_2', 'Ball_3', 'MagazineLid'):
        anhaengen(teile[n], teile['BallMagazine'])
    bpy.context.view_layer.update()
    info = {
        'name': 'kanone', 'datei': 'steam_tank_cannon.glb', 'turm': KN_TURM,
        'neig': ('Elevation', 'Sled', 'Barrel', 'BreechHatch', 'BallMagazine', 'Ball_1', 'Ball_2', 'Ball_3',
                 'MagazineLid'),
        'achse': Vector((0.0, KN_ELEV_Y, KN_TURM.z)),
        'neigung': KN_NEIGUNG, 'ruecklauf': KN_RUECKLAUF, 'schwenk_ziel': KN_SCHWENK,
        'phasen': [0.0], 'mech': (),
        'trommel_y0': KN_TURM.y, 'kranz_y1': KN_TURM.y,
        'raeder': raeder,
        'riemen_v': v, 'scheibe_r': KN_SCHEIBE_R, 'antrieb_r': KN_ANTRIEB_R, 'antrieb_achse': 'hinten',
        'kolben': {'x': 0.0, 'y': wy, 'z_welle': wz, 'r': r, 'L': KN_PLEUEL_L, 'z_kreuz': zk,
                   'zylinder': (zk + 0.06, zk + 0.28)},
        'extra': ('Kanone: Neigeachse y %.3f z %.3f; Schlitten (Sled) Boden %.3f ueber der Achse, Rohrachse y %.3f, '
                  'Muendung z %.3f, Rohr aussen bis Radius 0.245; Ruecklauf %.2f m entlang -z der Wiege, Prellklotz '
                  '%.3f hinter dem Schlitten bei vollem Ruecklauf; Gleitbalken x %.3f..%.3f, z %.2f..%.2f relativ'
                  % (KN_ELEV_Y, KN_TURM.z, KN_SCHLITTEN_Y, KN_ELEV_Y + KN_SEELE_Y, KN_TURM.z + KN_ROHR_Z1,
                     KN_RUECKLAUF, 0.012, KN_GLEIT_X0, KN_GLEIT_X1, KN_GLEIT_Z0, KN_GLEIT_Z1)),
    }
    return teile, info


# =============================================================================
# Pose, Freigang, Protokoll, Ausgabe, Vorschau
# =============================================================================

def maschine(info, theta):
    """Kolbenweg (Spiel-z, <= 0) und Pleuel (Zapfen y, z, Winkel) fuer den Wellenwinkel theta."""
    k = info['kolben']
    r, L = k['r'], k['L']
    s = r * math.sin(theta)
    dz = -(r * (1 - math.cos(theta)) + L - math.sqrt(L * L - s * s))
    return dz, k['y'] - s, k['z_welle'] + r * math.cos(theta), -math.asin(s / L)


class Pose:
    """Stellt die Knoten in Blender so, wie das Spiel es spaeter tun soll (Vorschau, Freigang)."""

    def __init__(self, teile, info):
        self.t, self.info = teile, info
        self.ruhe = {n: o.matrix_world.copy() for n, o in teile.items()}
        self.basis = {n: o.matrix_basis.copy() for n, o in teile.items()}

    def setzen(self, turm=0.0, strecke=0.0, schwung=0.0, hoehe=0.0, rueck=0.0, phase=0.0, kipp=0.0, fuell=1.0,
               bolzen=True, kugeln=3, rutsch=0.0, luke=0.0):
        """turm in rad, positiv = nach links (+x); hoehe = Neigung in rad (positiv = hoch); rueck =
        Ruecklauf des Schlittens in m; phase = Spannphase 0..1 (Armbrust); kipp = Magazin bzw.
        Klappe 0..1; kugeln = Kugeln im Magazin (Ball_1..Ball_n), rutsch = Nachrutschen 0..1 nach
        einem Schuss (Ball_2..Ball_n+1 unterwegs zu den Plaetzen davor, Ball_1 weg)."""
        t, ruhe, P = self.t, self.ruhe, self.info['turm']
        T = Matrix.Translation(B(P)) @ Matrix.Rotation(turm, 4, 'Z') @ Matrix.Translation(-B(P))
        t['Turret'].matrix_world = T @ ruhe['Turret']
        for n, (x, z, R, b, dh) in self.info['raeder'].items():
            t[n].matrix_world = ruhe[n] @ Matrix.Rotation(strecke / R, 4, 'X')
        for n in ('Flywheel', 'Pulley'):
            t[n].matrix_world = ruhe[n] @ Matrix.Rotation(schwung, 4, 'X')
        t['PulleyDrive'].matrix_world = ruhe['PulleyDrive'] @ Matrix.Rotation(
            schwung * self.info['scheibe_r'] / self.info['antrieb_r'], 4, 'X')
        dz, py, pz, phi = maschine(self.info, schwung)
        t['Piston'].matrix_world = ruhe['Piston'] @ Matrix.Translation((0.0, -dz, 0.0))
        t['ConRod'].matrix_world = Matrix.Translation(B((self.info['kolben']['x'], py, pz))) @ \
            Matrix.Rotation(phi, 4, 'X')
        # Neigung: Spiel rotation.x = -hoehe (Muendung hoch = negative Drehung um x)
        t['Elevation'].matrix_basis = self.basis['Elevation'] @ Matrix.Rotation(-hoehe, 4, 'X')
        if 'Sled' in t:
            t['Sled'].matrix_basis = self.basis['Sled'] @ Matrix.Translation((0.0, rueck, 0.0))
        if 'MagazineLid' in t:
            t['MagazineLid'].matrix_basis = self.basis['MagazineLid'] @ Matrix.Rotation(-kipp * KB_DECKEL_KIPP, 4, 'X')
            # Spiel: BreechHatch.rotation.z = +luke * LUKE_AUF (Spiel-z = Blender -y)
            t['BreechHatch'].matrix_basis = self.basis['BreechHatch'] @ Matrix.Rotation(-luke * LUKE_AUF, 4, 'Y')
            weg = B(-KB_D * (KB_ABST * rutsch))
            for k in range(1, 4):
                o = t['Ball_%d' % k]
                if rutsch > 0.0:
                    o.hide_render = not (2 <= k <= kugeln + 1)
                    o.matrix_basis = Matrix.Translation(weg) @ self.basis['Ball_%d' % k]
                else:
                    o.hide_render = k > kugeln
                    o.matrix_basis = self.basis['Ball_%d' % k].copy()
        if 'Crank' in t:
            b = self.basis
            py, pz, sz, w = kurbel(phase)
            w0 = kurbel(0.0)[3]
            t['Crank'].matrix_basis = b['Crank'] @ Matrix.Rotation(2 * math.pi * phase, 4, 'X')
            t['Rod'].matrix_basis = Matrix.Translation(B((0.0, py, pz))) @ Matrix.Rotation(-(w - w0), 4, 'X')
            t['Slider'].matrix_basis = Matrix.Translation(B((0.0, ZAPFEN_Y, sz)))
            kz = sehne_z(phase)
            anteil = (SPITZE[1] - kz) / (SPITZE[1] - KERBE)
            for seite, kurz in ((1, 'L'), (-1, 'R')):
                t['Limb_' + kurz].matrix_basis = b['Limb_' + kurz] @ Matrix.Rotation(
                    -seite * ARM_FEDERWEG * (1 - anteil), 4, 'Z')
            t['Magazine'].matrix_basis = b['Magazine'] @ Matrix.Rotation(kipp * MAGAZIN_KIPP, 4, 'X')
            bpy.context.view_layer.update()
            D = t['Elevation'].matrix_world @ ruhe['Elevation'].inverted()
            for seite, kurz in ((1, 'L'), (-1, 'R')):
                sx, sz2 = arm_spitze(seite, anteil)
                t['String_' + kurz].matrix_world = D @ sehne_matrix(Vector((sx, SEHNE_Y, sz2)),
                                                                    Vector((0.0, SEHNE_Y, kz)))
            t['Bolt'].hide_render = not bolzen
            st = t['MagazineBolts']
            st.hide_render = fuell <= 0.01
            st.matrix_world = t['Magazine'].matrix_world @ ruhe['Magazine'].inverted() @ ruhe['MagazineBolts'] \
                @ Matrix.Diagonal((1.0, 1.0, max(fuell, 0.01), 1.0))
        bpy.context.view_layer.update()


def _bvh(o, epsilon=0.008, nur=None):
    """BVH der Flaechen von o in Weltlage; nur(Weltmitte) waehlt Flaechen aus."""
    m = o.matrix_world
    polys = [tuple(p.vertices) for p in o.data.polygons if nur is None or nur(m @ p.center)]
    return BVHTree.FromPolygons([m @ v.co for v in o.data.vertices], polys, epsilon=epsilon)


def _auf_dem_kranz(info, dreht, i, fest, j):
    """Gewollte Auflage: Unterseite der Trommel auf dem Drehkranz (Spiel-y = Blender-z)."""
    def hoehen(o, k):
        return [(o.matrix_world @ o.data.vertices[v].co).z for v in o.data.polygons[k].vertices]
    return min(hoehen(dreht, i)) <= info['trommel_y0'] + 0.004 and max(hoehen(fest, j)) <= info['kranz_y1'] + 0.009


def rad_huellen(info):
    """Huellzylinder der Raeder (Radius bis zur Dornspitze, volle Reifenbreite): die Raeder
    drehen, die Dornen stehen also irgendwann ueberall."""
    obs = []
    for n, (x, z, R, b, dh) in info['raeder'].items():
        t = Teil()
        zyl(t, (x - b / 2, R, z), (x + b / 2, R, z), R + dh, 'eisen', seg=28)
        obs.append(t.objekt('Huelle_' + n))
    return obs


def _achsnah(elev, grenze=0.075):
    """Auswahl: Flaechen weiter als `grenze` von der Neigeachse (dort sitzen Schildzapfen und
    Zapfenaugen, die sich gewollt durchdringen)."""
    inv = elev.matrix_world.inverted()

    def weg(c):
        l = inv @ c
        return l.y * l.y + l.z * l.z > grenze * grenze
    return weg


def freigang(p, teile, info):
    """Prueft fuer wachsende Schwenkwinkel (5-Grad-Schritte, beide Seiten, bis zur Vorgabe) jede
    Kombination aus Neigung (tief, halb, null, halb, hoch), Ruecklauf (0, halb, ganz) und
    Spannphase, ob ein Turmteil ein festes Teil (8 mm Zugabe je Seite, Raeder als Huellzylinder)
    oder den Turmkoerper (1,5 mm je Seite, ohne die Schildzapfen) beruehrt. Ergebnis: groesster
    freier Schwenkbereich."""
    neig = info['neig']
    lo, hi = info['neigung']
    rl = info['ruecklauf']
    E = [math.radians(e) for e in (lo, lo / 2, 0.0, hi / 2, hi)]
    R = [0.0, rl / 2, rl] if rl else [0.0]
    phasen = info['phasen']
    am = set(neig) | {'TurretBody'}
    fest_namen = [n for n, o in teile.items() if o.type == 'MESH' and n not in am and n not in info['raeder']]
    huellen = rad_huellen(info)
    p.setzen()
    fest = {n: _bvh(teile[n]) for n in fest_namen}
    for o in huellen:
        fest[o.name] = _bvh(o)
    tb = teile['TurretBody']
    elev = teile['Elevation']

    def pruefe(gw):
        hits = set()
        p.setzen(turm=math.radians(gw))
        btb = _bvh(tb)
        for f, bf in fest.items():
            paare = btb.overlap(bf)
            if f == 'Body':
                paare = [pr for pr in paare if not _auf_dem_kranz(info, tb, pr[0], teile[f], pr[1])]
            if paare:
                hits.add('TurretBody/%s' % f)
        tb_frei = _bvh(tb, 0.0015, nur=_achsnah(elev))
        for e in E:
            for r in R:
                for i, ph in enumerate(phasen):
                    for kipp in ((0.0, 1.0) if ('Magazine' in teile or 'MagazineLid' in teile) and i == 0 else (0.0,)):
                        p.setzen(turm=math.radians(gw), hoehe=e, rueck=r, phase=ph, kipp=kipp)
                        weg = _achsnah(elev)
                        for d in neig:
                            bd = _bvh(teile[d])
                            for f, bf in fest.items():
                                if bd.overlap(bf):
                                    hits.add('%s/%s (Neigung %+.0f, Ruecklauf %.2f, Phase %.2f, Kippen %.0f)' % (
                                        d, f, math.degrees(e), r, ph, kipp))
                            if bd.overlap(tb_frei) and _bvh(teile[d], 0.0015, nur=weg).overlap(tb_frei):
                                hits.add('%s/TurretBody (Neigung %+.0f, Phase %.2f)' % (d, math.degrees(e), ph))
        return hits

    frei, belege = 0, {}
    ziel = info['schwenk_ziel']
    for gw in range(0, ziel + 1, 5):
        h = pruefe(gw) | (pruefe(-gw) if gw else set())
        if h:
            belege[gw] = h
            break
        frei = gw
    for gw, h in belege.items():
        for x in sorted(h)[:12]:
            log('  Freigang: bei +-%d Grad beruehrt %s' % (gw, x))
    if 0 in belege:
        log('  Freigang: FEHLER, schon bei geradem Turm eine Beruehrung')
    log('  Freigang: Schwenkbereich frei bis +-%d Grad (Vorgabe +-%d; Neigung %+.0f..%+.0f Grad%s%s)%s' % (
        frei, ziel, lo, hi, ', Ruecklauf 0..%.2f m' % rl if rl else '',
        ', Spannphasen %s, Magazin zu/hoch' % ', '.join('%.2f' % x for x in phasen) if len(phasen) > 1 else
        ', Kugelmagazin mit Klappe zu/offen' if 'MagazineLid' in teile else '',
        '' if frei >= ziel else '  VORGABE NICHT ERREICHT'))
    # Schlitten und Rohr gegen die eigene Wiege ueber den ganzen Ruecklauf (gewollte Spalte 5 und 10 mm)
    if 'Sled' in teile:
        hits = []
        for i in range(8):
            r = rl * i / 7
            p.setzen(rueck=r)
            bw = _bvh(elev, 0.0015)
            for d in ('Sled', 'Barrel'):
                if _bvh(teile[d], 0.0015).overlap(bw):
                    hits.append('%s bei %.2f m' % (d, r))
        log('  Ruecklauf 0..%.2f m: Schlitten/Rohr gegen Wiege (Elevation): %s' % (rl, ', '.join(hits) or 'frei'))
    if 'BallMagazine' in teile:
        hits = []
        for n, f in ((3, 0.0), (2, 0.0), (1, 0.0), (2, 0.5), (2, 1.0), (1, 0.5)):
            p.setzen(rueck=rl, kugeln=n, rutsch=f)
            fest_k = {d: _bvh(teile[d], 0.0015) for d in ('BallMagazine', 'Barrel', 'Sled', 'MagazineLid')}
            for k in range(1, 4):
                o = teile['Ball_%d' % k]
                if o.hide_render:
                    continue
                bk = _bvh(o, 0.0015)
                for d, bd in fest_k.items():
                    if bk.overlap(bd):
                        hits.append('Ball_%d/%s (%d Kugeln, Rutsch %.1f)' % (k, d, n, f))
        H = teile['MagazineLid']
        for kp in (0.5, 1.0):
            p.setzen(kipp=kp)
            inv = H.matrix_world.inverted()
            bh = _bvh(H, 0.0015, nur=lambda c: (inv @ c).yz.length > 0.04)
            for d in ('BallMagazine', 'Ball_3', 'Barrel'):
                if bh.overlap(_bvh(teile[d], 0.0015)):
                    hits.append('MagazineLid/%s (Klappe %.1f)' % (d, kp))
        L = teile['BreechHatch']
        p.setzen(rueck=rl)
        for d in ('Ball_1', 'BallMagazine'):
            if _bvh(L, 0.0015).overlap(_bvh(teile[d], 0.0015)):
                hits.append('BreechHatch zu/%s' % d)
        abst = 1e9
        for lk in (0.25, 0.5, 0.75, 1.0):
            p.setzen(luke=lk, kugeln=2, rutsch=0.0)
            inv = L.matrix_world.inverted()

            def weit(c, g=0.04):
                lc = inv @ c
                return Vector((lc.x, lc.z)).length > g        # Abstand zur Scharnierachse (Blender lokal -y)
            bl = _bvh(L, 0.0, nur=weit)
            for d in ('Barrel', 'BallMagazine', 'Sled', 'Ball_2'):
                if bl.overlap(_bvh(teile[d], 0.0)):
                    hits.append('BreechHatch offen %.2f/%s' % (lk, d))
            bb = _bvh(teile['Barrel'], 0.0)
            m = L.matrix_world
            for v in L.data.vertices:
                w = m @ v.co
                if weit(w, 0.06):
                    abst = min(abst, bb.find_nearest(w)[3])
        info['luke_abstand'] = abst
        log('  Kugelmagazin: Kugeln beim Nachrutschen, Klappe und Ladeluke beim Oeffnen gegen Rinne, Rohr, Schlitten: %s'
            % (', '.join(hits) or 'frei'))
        log('  Ladeluke offen (0..%.2f rad): kleinster Abstand zum Rohr (ohne Scharnierbereich 6 cm) %.1f mm' % (
            LUKE_AUF, info['luke_abstand'] * 1000))
        p.setzen()
    p.setzen()
    for o in huellen:
        bpy.data.objects.remove(o)
    info['schwenk'] = frei
    return frei


def _abstand(o, baum):
    m = o.matrix_world
    best = 1e9
    for v in o.data.vertices:
        tr = baum.find_nearest(m @ v.co)
        if tr[0] is not None:
            best = min(best, tr[3])
    return best


def abstaende(p, teile, info):
    """Kurbel und Pleuel des Spanntriebs gegen Turmkoerper und Wagen ueber eine ganze Umdrehung
    (2-%-Schritte), bei jeder Neigung und am Rand des Schwenkbereichs: echter kleinster Abstand."""
    if not info['mech']:
        return
    lo, hi = info['neigung']
    S = info['schwenk']
    for d in info['mech']:
        for f in ('TurretBody', 'Body'):
            best, bei = 1e9, None
            for e in (lo, 0.0, hi):
                for gw in ((0,) if f == 'TurretBody' else (-S, 0, S)):
                    for i in range(50):
                        p.setzen(turm=math.radians(gw), hoehe=math.radians(e), phase=i / 50)
                        a = min(_abstand(teile[d], _bvh(teile[f], 0.0)), _abstand(teile[f], _bvh(teile[d], 0.0)))
                        if a < best:
                            best, bei = a, (i / 50, e, gw)
            log('  Abstand %-5s zu %-10s mindestens %.1f mm (Phase %.2f, Neigung %+.0f, Schwenk %+d)%s' % (
                d, f, best * 1000, bei[0], bei[1], bei[2], '  ZU NAH' if best < 0.002 else ''))
    p.setzen()


def protokoll(teile, info):
    bpy.context.view_layer.update()
    dreiecke = 0
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for name in sorted(teile):
        o = teile[name]
        ort = o.matrix_world.translation
        if o.type != 'MESH':
            log('  Knoten %-13s (leer) Eltern %-10s Ort Spiel (%.3f %.3f %.3f)' % (
                name, o.parent.name if o.parent else '-', ort.x, ort.z, -ort.y))
            continue
        n = sum(len(pl.vertices) - 2 for pl in o.data.polygons)
        dreiecke += n
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3):
                lo[i] = min(lo[i], w[i])
                hi[i] = max(hi[i], w[i])
        log('  Knoten %-13s Eltern %-10s Ort Spiel (%.3f %.3f %.3f) Dreiecke %4d  %s' % (
            name, o.parent.name if o.parent else '-', ort.x, ort.z, -ort.y, n,
            ', '.join(m.name for m in o.data.materials)))
    log('  gesamt %d Dreiecke; %.3f breit (x %.3f..%.3f), %.3f lang (z %.3f..%.3f), %.3f hoch (Oberkante; '
        'Dornen unten bis y %.3f)' % (dreiecke, hi.x - lo.x, lo.x, hi.x, hi.y - lo.y, -hi.y, -lo.y, hi.z, lo.z))
    for n, (x, z, R, b, dh) in sorted(info['raeder'].items()):
        log('  Rad %s: Radius %.3f = Achshoehe %.3f, Dornen bis %.3f, Breite %.2f' % (
            n, R, teile[n].matrix_world.translation.z, R + dh, b))
    log('  Riemen: Scheibe Kurbelwelle r %.3f, Antriebsscheibe (Achse %s) r %.3f, Uebersetzung %.4f; '
        'RIEMEN_V_JE_UMDREHUNG (Kurbelwellenscheibe) %.4f' % (
            info['scheibe_r'], info['antrieb_achse'], info['antrieb_r'], info['scheibe_r'] / info['antrieb_r'],
            info['riemen_v']))
    k = info['kolben']
    log('  Dampfmaschine: Zylinder liegend in z (Achse y %.3f, x %s, z %.3f..%.3f) vor der Kurbel; Kurbelwelle '
        'y %.3f z %.3f, Kurbelradius %.3f (Kolbenweg %.3f), Pleuel %.3f; Kreuzkopf in Ruhe z %.3f (vorderer '
        'Totpunkt), laeuft nach -z: Piston.position.z = %.3f - (r(1-cos t) + L - sqrt(L^2 - r^2 sin^2 t)), '
        'naeherungsweise %.3f + %.3f (cos t - 1) (Fehler hoechstens %.1f mm); ConRod.position = (x, %.3f - r sin t, '
        '%.3f + r cos t), ConRod.rotation.x = -asin(r sin t / L), t = Flywheel.rotation.x' % (
            k['y'], '+-%.3f' % KN_ZYL_X if info['name'] == 'kanone' else '%.3f' % k['x'], k['zylinder'][0],
            k['zylinder'][1], k['y'], k['z_welle'], k['r'], 2 * k['r'], k['L'], k['z_kreuz'], k['z_kreuz'],
            k['z_kreuz'], k['r'], 1000 * k['r'] ** 2 / (2 * k['L']), k['y'], k['z_welle']))
    log('  Neigung: Knoten Elevation (Kind von Turret), Achse = lokale x-Achse durch (0 %.3f %.3f), Bereich '
        '%+.0f..%+.0f Grad (positiv = hoch); Spiel: Elevation.rotation.x = -Neigung' % (
            info['achse'].y, info['achse'].z, info['neigung'][0], info['neigung'][1]))
    log('  ' + info['extra'])
    info['dreiecke'] = dreiecke
    info['masse'] = (hi.x - lo.x, hi.y - lo.y, hi.z)


def ausgeben(datei):
    os.makedirs(ZIEL, exist_ok=True)
    pfad = os.path.join(ZIEL, datei)
    bpy.ops.export_scene.gltf(filepath=pfad, export_format='GLB', export_yup=True,
                              export_apply=True, export_animations=False,
                              export_image_format='AUTO', export_cameras=False, export_lights=False)
    log('  geschrieben', pfad, os.path.getsize(pfad), 'Bytes')


def vorschau_materialien():
    for name, rgb in (('tuch_pfahl', (0.85, 0.80, 0.55)), ('boden', (0.30, 0.42, 0.24))):
        if name not in bpy.data.materials:
            m = bpy.data.materials.new(name)
            m.diffuse_color = (*rgb, 1.0)
        MATERIAL[name] = (None, 1.0, 0, False)


def vorschau(teile, info):
    vorschau_materialien()
    os.makedirs(BILDER, exist_ok=True)
    vor = 'blender_%s_' % info['name']
    for alt in os.listdir(BILDER):
        if alt.startswith(vor) and alt.endswith('.png'):
            os.remove(os.path.join(BILDER, alt))
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'TEXTURE'
    sh.show_cavity = True
    sh.show_shadows = True
    sc.world = bpy.data.worlds.new('welt')
    sc.world.color = (0.30, 0.42, 0.26)
    t = Teil()
    kasten(t, (1.7, 0.72, -1.2), (0.08, 1.44, 0.08), 'tuch_pfahl')       # 1,44-m-Pfahl (Hoehe einer Einheit)
    pfahl = t.objekt('pfahl')
    t = Teil()
    t.flaeche([(-5, 0, -5), (5, 0, -5), (5, 0, 5), (-5, 0, 5)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'boden', (0, 1, 0))
    boden = t.objekt('boden')
    kam = bpy.data.objects.new('Kamera', bpy.data.cameras.new('Kamera'))
    sc.collection.objects.link(kam)
    sc.camera = kam
    kam.data.type = 'ORTHO'
    kam.data.clip_end = 100

    def bild(name, az, el, mitte=(0.0, 1.3, 0.0), breite=5.0, px=(1000, 800)):
        sc.render.resolution_x, sc.render.resolution_y = px
        kam.data.ortho_scale = breite
        a, e = math.radians(az), math.radians(el)
        d = Vector((math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)))     # Spiel
        kam.location = B(Vector(mitte) + d * 14)
        kam.rotation_euler = (-B(d)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(BILDER, vor + '%s.png' % name)
        bpy.ops.render.render(write_still=True)

    p = Pose(teile, info)
    p.setzen()
    bild('01_vorn_links', 35, 25)
    bild('02_hinten_links', 145, 25)
    bild('03_hinten_rechts', 215, 25)
    bild('04_seite_links', 90, 3)
    bild('05_seite_rechts', 270, 3)
    bild('06_oben', 0, 89, breite=4.6)
    bild('07_spiel', 180, 55)
    bild('08_vorn', 0, 8)
    S = info.get('schwenk', 60)
    lo, hi = info['neigung']
    rl = info['ruecklauf']
    P = info['turm']
    nah = (0.0, info['achse'].y, P.z - 0.1)
    p.setzen(turm=math.radians(S), strecke=0.4, schwung=1.0, hoehe=math.radians(lo), rueck=rl, phase=0.3)
    bild('09_turm_%+d_tief_vorn_links' % S, 35, 30)
    bild('10_turm_%+d_tief_oben' % S, 0, 89, breite=4.6)
    p.setzen(turm=math.radians(-S), hoehe=math.radians(hi))
    bild('11_turm_%+d_hoch_vorn_rechts' % -S, 325, 25)
    p.setzen(hoehe=math.radians(lo), rueck=rl, schwung=2.0)
    bild('12_seite_links_tief', 90, 3)
    bild('13_seite_links_tief_nah', 90, 5, mitte=nah, breite=2.4)
    if 'Crank' in teile:
        for i, ph in enumerate((0.15, 0.35, PHASE_HINTEN, 0.8)):
            p.setzen(phase=ph, bolzen=ph >= 0.9)
            bild('14_spannen_%d_phase_%.2f' % (i, ph), 70, 15, mitte=nah, breite=2.2)
        p.setzen(kipp=1.0, fuell=0.4, phase=0.5, bolzen=False)
        bild('15_nachladen', 60, 20, mitte=nah, breite=2.2)
    else:
        p.setzen(hoehe=math.radians(lo))
        bild('14_ruhe_tief_nah', 70, 12, mitte=nah, breite=2.4)
        p.setzen(hoehe=math.radians(lo), rueck=rl)
        bild('15_ruecklauf_tief_nah', 70, 12, mitte=nah, breite=2.4)
        hinten = (0.0, 2.1, P.z - 0.55)
        p.setzen(kugeln=2, rutsch=0.5)
        bild('16_nachrutschen', 55, 40, mitte=hinten, breite=1.6)
        p.setzen(kipp=1.0, kugeln=0)
        bild('17_nachladen_klappe_offen', 55, 40, mitte=hinten, breite=1.6)
        p.setzen(kugeln=3)
        bild('18_magazin_voll', 55, 40, mitte=hinten, breite=1.6)
        p.setzen(kugeln=2, luke=1.0)
        bild('19_ladeluke_offen', 60, 55, mitte=(0.0, 1.95, P.z - 0.4), breite=1.0)
        p.setzen()
        bild('20_schornsteine_hinten', 160, 15, mitte=(0.0, 2.3, -1.3), breite=2.4)
    bpy.data.objects.remove(pfahl)
    bpy.data.objects.remove(boden)
    bpy.data.objects.remove(kam)
    p.setzen()


def fahrzeug(baue):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    teile, info = baue()
    log('%s -> %s' % (info['name'], info['datei']))
    protokoll(teile, info)
    p = Pose(teile, info)
    freigang(p, teile, info)
    abstaende(p, teile, info)
    lo, hi = info['neigung']
    vertrag = ('  Vertrag %s: SCHWENK_GRAD %d  NEIGUNG_GRAD %+.0f..%+.0f  KOLBEN_HUB %.3f (Kurbelradius, FlakRig '
               'PISTON_STROKE)  PLEUEL_L %.3f  RIEMEN_V_JE_UMDREHUNG %.4f  ANTRIEB_ANTEIL %.4f  Turmachse (%.3f %.3f '
               '%.3f)  Neigeachse (y %.3f z %.3f)' % (info['name'], info['schwenk'], lo, hi, KOLBEN_HUB,
                                                      info['kolben']['L'], info['riemen_v'],
                                                      info['scheibe_r'] / info['antrieb_r'], *info['turm'],
                                                      info['achse'].y, info['achse'].z))
    if info['name'] == 'kanone':
        vertrag += '  RUECKLAUF %.2f (Sled.position.z -= Ruecklauf)' % info['ruecklauf']
        F = kb_feed()
        so = Vector((0.0, KN_ELEV_Y + KN_SCHLITTEN_Y, KN_TURM.z))
        uh, vh = KB_ENDE + KB_WAND, KB_SEITE_V1 + 0.012
        H = KB_D * uh + KB_N * vh
        nr = -KB_D * KB_ABST
        vertrag += ('  KUGELMAGAZIN 3 (BallMagazine Kind von Sled bei (%.3f %.3f %.3f) relativ zu Sled; Ball_1..Ball_3 '
                    'Kinder von BallMagazine bei %s, Ball_1 = naechster Schuss; Kugelradius %.3f; NACHRUTSCH (%.3f %.3f '
                    '%.3f) je Schuss = %.3f m entlang der Rinne, Rinne %.0f Grad steigend nach hinten; MagazineLid Kind '
                    'von BallMagazine, Scharnier bei (%.3f %.3f %.3f), Achse lokal x, offen MagazineLid.rotation.x = '
                    '-%.2f (LID_TILT); Nachladen im Spiel 3 s)' % (
                        F.x - so.x, F.y - so.y, F.z - so.z,
                        ', '.join('(%.3f %.3f %.3f)' % tuple(KB_D * (k * KB_ABST)) for k in range(3)), KB_R,
                        nr.x, nr.y, nr.z, KB_ABST, math.degrees(KB_W), H.x, H.y, H.z, KB_DECKEL_KIPP))
        h = luke_scharnier()
        ro = Vector((0.0, KN_ELEV_Y + KN_SEELE_Y, KN_TURM.z))
        vertrag += ('  LADELUKE (BreechHatch Kind von Barrel, Scharnier bei (%.3f %.3f %.3f) relativ zu Barrel, Achse lokal z '
                    '(laengs zum Rohr), zu = rotation 0, offen BreechHatch.rotation.z = +%.2f (Fallklappe nach innen); '
                    'Ladeloch z %.3f..%.3f relativ zu Barrel, Ball_1 liegt darueber)' % (
                        h.x - ro.x, h.y - ro.y, h.z - ro.z, LUKE_AUF, LOCH_Z0, LOCH_Z1))
        vertrag += '  SCHORNSTEINE (Muendung, Modellraum) %s' % ', '.join(
            '%s (%.3f %.3f %.3f)' % (n, k.x, KN_SCHLOT_Y1 - 0.05, k.z) for n, k in
            (('Chimney', schlot_knick(1)), ('Chimney2', schlot_knick(-1))))
    else:
        vertrag += ('  FlakRig-Abweichungen: LIMB_RELAX %.4f (FlakRig 0.0683)  MAGAZINE_TILT %.2f (gleich)  '
                    'PISTON_STROKE %.3f (gleich)  keine TowerPulley (TOWER_PULLEY_RATIO entfaellt; Pulley/Belt '
                    'treiben die Raeder und sollen beim Spannen stehen bleiben)  keine Anchor*  gemeinsamer Elternknoten '
                    'der Armbrust = Elevation' % (ARM_FEDERWEG, MAGAZIN_KIPP, KOLBEN_HUB))
    log(vertrag)
    ausgeben(info['datei'])
    if MIT_BILDERN:
        vorschau(teile, info)
        log('  Vorschau nach', BILDER)


try:
    log('Dampfpanzer (%s)' % WAHL)
    texturen_bauen()
    if WAHL in ('bolzen', 'alle'):
        fahrzeug(bz_bauen)
    if WAHL in ('kanone', 'alle'):
        fahrzeug(kn_bauen)
    log('fertig')
except Exception:
    log(traceback.format_exc())
_log.close()
