"""Dampfantrieb des Luftschiffs (Nutzervorgabe 2026-12-20): Kessel, Zackenschornstein,
liegende Dampfmaschine mit Schwungrad, Riemen und Luftschraube auf einer Heckgalerie hinter
der Gondel. Kein eigenes Bauskript: fahrzeuge_bauen.py (luftschiff_bauen) ruft
`antrieb_bauen` auf, nachdem das Rohmodell an seinen Platz gelegt ist.

Texturen und Geometrie-Baukasten sind aus bolzenwerfer_turm_bauen.py bzw. dampfpanzer_bauen.py
abgeschrieben (Stand 2026-12-20). Nicht importiert: beide Skripte oeffnen beim Laden ihr
Protokoll und bauen sofort los.

Alle Masse in SPIELKOORDINATEN: x quer (+x = links), y hoch, z vorn (Bug), Meter, Ursprung
wie im Luftschiffmodell (Deckboden y = 0,6, Gondel in z +-1,35). Beim Schreiben der Netze wird
nach Blender umgerechnet (Spiel (x, y, z) -> Blender (x, -z, y)).
"""
import bpy
import bmesh
import os
import math
import zlib
import struct
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HIER = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HIER, 'texturen_luftschiff')
_LOG = [print]


def log(*teile):
    _LOG[0](*teile)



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










def tex_glut(rng):
    n = fbm(rng, 5, 4)
    col = mische(farbe(255, 132, 30), farbe(255, 214, 96), glatt(-0.5, 1.2, n))
    return mische(col, farbe(130, 40, 10), glatt(-1.2, -2.0, n))


def tex_dunkel(rng):
    return np.ones((N, N, 3)) * farbe(22, 17, 14) * (1 + 0.2 * fbm(rng, 6, 3))[..., None]




def tex_gitter(rng):
    """Funkengitter im Schornstein: dunkles Drahtgeflecht, sechs Draehte je Richtung."""
    col = tex_dunkel(rng)
    d = np.minimum(np.abs((XX * 6) % 1.0 - 0.5), np.abs((YY * 6) % 1.0 - 0.5))
    return mische(col, farbe(120, 112, 96), glatt(0.10, 0.04, 0.5 - d))


# Name -> (Funktion, Pixel, Startwert)
TEXTUREN = {
    'holz': (tex_holz, 256, 11),
    'holz_glatt': (lambda rng: tex_holz(rng, n=1, basis=(118, 76, 46), fugen=False), 256, 12),
    'eisen': (tex_eisen, 64, 13),
    'eisenband': (tex_eisenband, 64, 14),
    'kessel': (tex_kessel, 128, 15),
    'messing': (tex_messing, 64, 16),
    'riemen': (tex_riemen, 64, 17),
    'glut': (tex_glut, 32, 22),
    'dunkel': (tex_dunkel, 32, 23),
    'gitter': (tex_gitter, 64, 25),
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
    'glut': ('glut', 0.3, 1.2, False),
    'dunkel': ('dunkel', 0.5, 0, True),
    'gitter': ('gitter', 1.0, 0, True),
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


def dreh(t, profil, mat, seg=16, v_fit=False, u_rep=None):
    """Drehkoerper um die lokale y-Achse aus einem Profil [(r, y), ...]. Die Normale
    zeigt rechts vom Profilweg nach aussen: (dy, -dr)."""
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
# Bauteile der Dampfmaschine (aus dampfpanzer_bauen.py)
# =============================================================================

ACHSE_Z = Matrix.Rotation(math.pi / 2, 4, 'X')      # lokale y-Achse -> Spiel-z (fuer dreh)
RIEMEN_D = 0.016                # Riemendicke


def schornstein(t, x, z, y0, y1, r, zahn_h=0.10, zaehne=8, innen='dunkel'):
    """Eiserner Schornstein mit Fussflansch, Band und gezackter Krone (Zackenspitzen bei y1);
    `innen` ist das Material der Scheibe in der Muendung (Luftschiff: Funkengitter)."""
    rk = r + 0.05
    with trafo(t, verschoben(x, 0, z)):
        yk = y1 - zahn_h
        dreh(t, [(r + 0.035, y0), (r + 0.035, y0 + 0.035), (r, y0 + 0.045), (r * 0.94, yk - 0.08)], 'eisen', seg=10)
        dreh(t, [(r * 0.94, yk - 0.08), (rk, yk), (rk, yk + 0.012), (rk - 0.016, yk + 0.012),
                 (rk - 0.016, yk - 0.03)], 'eisen', seg=10)
        scheibe(t, (0, yk - 0.03, 0), rk - 0.016, (0, 1, 0), innen, seg=10)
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




# =============================================================================
# Luftschiff: Heckgalerie mit Kessel, Dampfmaschine, Riemen und Luftschraube
# =============================================================================
# Die Teile liegen hinter der Heckwand der Gondel (z < -1,36) und unter dem Deckboden: die
# sechs Passagierplaetze (x +-0,44, z -0,85 / 0 / +0,85 auf y 0,6, Airship.crew_slot_position)
# bleiben frei, nichts ragt in die Ballonhuelle (Unterkante y 2,425, Enden z +-1,42).

HECKWAND_Z = -1.35          # Aussenseite der Heckwand der Gondel
GALERIE_Z0 = -1.37          # Heckgalerie beginnt 2 cm hinter der Heckwand (nie koplanar)
GALERIE_Z1 = -1.95
GALERIE_X = 0.44            # halbe Breite der Bohlen
GALERIE_Y = 0.635           # Oberkante der Bohlen (Deckboden 0,6)
BOHLE_D = 0.04
AUSLEGER_X = 0.30           # zwei Auslegerbalken unter dem Deckboden tragen die Galerie
AUSLEGER_Z0 = 0.95
AUSLEGER_Q = 0.08
AUSLEGER_OBEN = GALERIE_Y - BOHLE_D     # 0,595: 5 mm unter dem Deckboden, nie koplanar

KESSEL_X, KESSEL_Z = 0.18, -1.64
KESSEL_R = 0.17
KESSEL_Y1 = 1.15            # Oberkante des Mantels, darueber die Haube (+0,12)
SCHLOT_R = 0.055
SCHLOT_Y0 = 1.24
SCHLOT_Y1 = 2.00            # Zackenspitzen der Krone
ZAHN_H = 0.09

WELLE_Y, WELLE_Z = 0.95, -1.79          # Kurbelwelle (Achse x) mit Schwungrad und Riemenscheibe
SCHWUNG_X0, SCHWUNG_X1 = -0.355, -0.305
SCHWUNG_R = 0.19
KURBEL_R = 0.05             # Kurbelradius (Kolbenhub 2 * KURBEL_R)
PLEUEL_L = 0.17
MASCH_X = -0.20             # Ebene von Zylinder, Kolbenstange, Kreuzkopf und Pleuel
ZYL_R = 0.055
ZYL_Z0, ZYL_Z1 = -1.50, -1.385
FUEHRUNG_Z = -1.705         # hinteres Ende der Gleitbahnen
LAGER_X = (-0.42, -0.26)    # Lagerboecke der Kurbelwelle
KURBEL_X = (-0.17, -0.15)   # Kurbelscheibe innen, Zapfen nach aussen durch das Pleuelauge
SCHEIBE_R = 0.09            # beide Riemenscheiben gleich gross
SCHEIBE_X = -0.49
SCHEIBE_B = 0.04
VORGELEGE_Y, VORGELEGE_Z = 1.45, -1.90  # obere Welle (Achse x): Riemenscheibe Pulley, Kegelrad
KEGEL_UEBERSETZUNG = 2.0    # Luftschraube dreht doppelt so schnell wie die obere Welle
GETRIEBE_R = 0.07
SCHRAUBE_Z = -2.04          # Blattmitte
SCHRAUBE_R = 0.42
SCHRAUBE_STEIGUNG = 0.42    # rad
BLAETTER = 4
STREBE_HECK = 0.69          # Heckstreben der Gondel bei y 1,6 (x +-0,69, z -1,36): dort enden die Spannstangen

KREUZKOPF_Z = WELLE_Z + KURBEL_R + PLEUEL_L          # -1,57 in der Ruhelage (vorderer Totpunkt)
ZAPFEN_Z = WELLE_Z + KURBEL_R                        # Kurbelzapfen in Ruhe vorn


def _galerie(t):
    """Auslegerbalken unter dem Deckboden, Querhoelzer, Bohlen, Eisenkante."""
    ym = AUSLEGER_OBEN - AUSLEGER_Q / 2
    for s in (-1, 1):
        balken(t, (s * AUSLEGER_X, ym, AUSLEGER_Z0), (s * AUSLEGER_X, ym, GALERIE_Z1 - 0.02),
               AUSLEGER_Q, AUSLEGER_Q, 'holz_glatt')
        for z in (0.55, -0.35, -1.25):              # Eisenbuegel, die Balken haengen am Boden
            kasten(t, (s * AUSLEGER_X, ym - 0.004, z), (AUSLEGER_Q + 0.014, AUSLEGER_Q + 0.006, 0.045),
                   'eisenband', faser=1, v_fit=True)
    for z in (GALERIE_Z0 - 0.04, GALERIE_Z1 + 0.02):
        balken(t, (-GALERIE_X, ym - 0.002, z), (GALERIE_X, ym - 0.002, z), 0.07, AUSLEGER_Q - 0.004, 'holz_glatt')
    zm = (GALERIE_Z0 + GALERIE_Z1) / 2
    kasten(t, (0, GALERIE_Y - BOHLE_D / 2, zm), (2 * GALERIE_X, BOHLE_D, GALERIE_Z0 - GALERIE_Z1), 'holz')
    kasten(t, (0, GALERIE_Y - BOHLE_D / 2, GALERIE_Z1 - 0.006), (2 * GALERIE_X + 0.012, BOHLE_D + 0.012, 0.014),
           'eisenband', faser=1, v_fit=True)


def _kessel(t):
    """Stehender Kessel mit Haube, Messingbaendern, Dampfdom, Feuertuer nach hinten."""
    R, y0, y1 = KESSEL_R, GALERIE_Y, KESSEL_Y1
    with trafo(t, verschoben(KESSEL_X, 0, KESSEL_Z)):
        dreh(t, [(0.0, y0), (R + 0.025, y0), (R + 0.025, y0 + 0.05), (R, y0 + 0.05)], 'eisen', seg=14)
        dreh(t, [(R, y0 + 0.05), (R, y1), (R * 0.82, y1 + 0.07), (R * 0.45, y1 + 0.11), (0.0, y1 + 0.12)],
             'kessel', seg=14)
        for y in (0.83, 1.07):
            messingband(t, R, y, seg=14)
        with trafo(t, verschoben(-0.075, 0, 0.05)):            # Dampfdom auf der Schulter
            dreh(t, [(0.0, y1 + 0.06), (0.042, y1 + 0.06), (0.042, y1 + 0.11), (0.026, y1 + 0.14), (0.0, y1 + 0.145)],
                 'messing', seg=8)
        zyl(t, (0.07, y1 + 0.07, 0.07), (0.07, y1 + 0.16, 0.07), 0.012, 'messing', seg=6)   # Sicherheitsventil
        zyl(t, (0.07, y1 + 0.16, 0.07), (0.07, y1 + 0.175, 0.07), 0.022, 'messing', seg=6)
    zt = KESSEL_Z - KESSEL_R                       # Feuertuer hinten (-z), Glutschlitz
    kasten(t, (KESSEL_X, 0.76, zt + 0.012), (0.14, 0.12, 0.04), 'eisen')
    kasten(t, (KESSEL_X, 0.745, zt - 0.011), (0.10, 0.028, 0.008), 'glut')
    zyl(t, (KESSEL_X + 0.035, 0.80, zt - 0.008), (KESSEL_X + 0.035, 0.80, zt - 0.03), 0.009, 'messing', seg=5)
    # Manometer vorn zur Gondel
    zf = KESSEL_Z + KESSEL_R
    zyl(t, (KESSEL_X - 0.05, 1.0, zf - 0.01), (KESSEL_X - 0.05, 1.0, zf + 0.012), 0.035, 'messing', seg=8)


def _maschine(t):
    """Feste Teile der Dampfmaschine: Lagerboecke, Zylinder mit Gleitbahnen, Dampfrohr."""
    for x in LAGER_X:
        hoehe = WELLE_Y - GALERIE_Y - 0.03
        kasten(t, (x, GALERIE_Y + hoehe / 2, WELLE_Z), (0.04, hoehe, 0.06), 'eisen', faser=1)
        kasten(t, (x, GALERIE_Y + 0.01, WELLE_Z), (0.07, 0.02, 0.14), 'eisen')
        kasten(t, (x, WELLE_Y, WELLE_Z), (0.05, 0.075, 0.09), 'eisen')
        zyl(t, (x, WELLE_Y + 0.0375, WELLE_Z), (x, WELLE_Y + 0.06, WELLE_Z), 0.01, 'messing', seg=5)
    x, y = MASCH_X, WELLE_Y
    zyl(t, (x, y, ZYL_Z0), (x, y, ZYL_Z1), ZYL_R, 'messing', seg=10, deckel='keine')
    for zz in (ZYL_Z0, ZYL_Z1):
        zyl(t, (x, y, zz - 0.012), (x, y, zz + 0.012), ZYL_R + 0.012, 'eisen', seg=10)
    zyl(t, (x, y, ZYL_Z0 - 0.022), (x, y, ZYL_Z0), 0.03, 'eisen', seg=6)         # Stopfbuchse
    for s in (-1, 1):
        balken(t, (x, y + s * 0.068, ZYL_Z0), (x, y + s * 0.068, FUEHRUNG_Z), 0.035, 0.014, 'eisen')
    for zz in (ZYL_Z0 + 0.06, -1.63):                                               # Stuetzen zur Galerie
        unten = y - (ZYL_R + 0.012 if zz > ZYL_Z0 else 0.075)
        kasten(t, (x, (GALERIE_Y + unten) / 2, zz), (0.04, unten - GALERIE_Y, 0.035), 'eisen', faser=1)
    # Dampfrohr vom Dom zum Zylinder
    pfad = [(KESSEL_X - 0.075, KESSEL_Y1 + 0.13, KESSEL_Z + 0.05), (KESSEL_X - 0.075, KESSEL_Y1 + 0.19, KESSEL_Z + 0.05),
            (x, KESSEL_Y1 + 0.19, KESSEL_Z + 0.20), (x, y + ZYL_R + 0.005, -1.445)]
    for p, q in zip(pfad, pfad[1:]):
        zyl(t, p, q, 0.016, 'messing', seg=6, deckel='keine')
    for p in pfad[1:3]:
        zyl(t, (p[0], p[1] - 0.02, p[2]), (p[0], p[1] + 0.02, p[2]), 0.022, 'eisen', seg=6)


def _bock(t):
    """Bock fuer die obere Welle: Pfosten aussen und unter dem Kegelradgetriebe, Querriegel,
    Getriebegehaeuse, Spannstangen zu den Heckstreben der Gondel."""
    y, z = VORGELEGE_Y, VORGELEGE_Z
    for x, oben in ((LAGER_X[0], y - 0.04), (0.0, y - GETRIEBE_R)):
        kasten(t, (x, (GALERIE_Y + oben) / 2, z), (0.05, oben - GALERIE_Y, 0.05), 'holz_glatt', faser=1)
        kasten(t, (x, GALERIE_Y + 0.012, z), (0.08, 0.024, 0.09), 'eisen')
    kasten(t, (LAGER_X[0], y, z), (0.05, 0.08, 0.09), 'eisen')
    balken(t, (LAGER_X[0] + 0.025, 1.25, z), (-0.025, 1.25, z), 0.035, 0.035, 'holz_glatt')
    # Kegelradgetriebe: Glocke laengs, Stutzen zur Welle
    zyl(t, (0, y, z + 0.065), (0, y, z - 0.065), GETRIEBE_R, 'eisen', seg=10)
    zyl(t, (0, y, z - 0.065), (0, y, z - 0.08), 0.035, 'eisen', seg=8)
    zyl(t, (-0.03, y, z), (-0.09, y, z), 0.045, 'eisen', seg=8)
    with trafo(t, verschoben(0, y, z) @ ACHSE_Z):
        dreh(t, [(GETRIEBE_R + 0.008, -0.018), (GETRIEBE_R + 0.008, 0.018)], 'messing', seg=10)
    # Spannstangen von den Heckstreben der Gondel: rechts zum Bock, beide zum Schornstein
    schlot = Vector((KESSEL_X, 1.76, KESSEL_Z))
    for a, c in (((-STREBE_HECK, 1.60, -1.378), (LAGER_X[0], y + 0.03, z + 0.03)),
                 ((-STREBE_HECK, 1.66, -1.378), schlot + Vector((-SCHLOT_R, 0, 0.01))),
                 ((STREBE_HECK, 1.66, -1.378), schlot + Vector((SCHLOT_R * 0.7, 0, SCHLOT_R * 0.7)))):
        zyl(t, a, c, 0.010, 'eisen', seg=5)
        zyl(t, a, Vector(a) + (Vector(c) - Vector(a)).normalized() * 0.04, 0.02, 'eisen', seg=6)   # Schelle


def _schwungrad():
    """Kurbelwelle mit Schwungrad, unterer Riemenscheibe und Kurbel (Knoten Flywheel)."""
    t = Teil()
    zyl(t, (SCHEIBE_X - SCHEIBE_B / 2 - 0.01, WELLE_Y, WELLE_Z), (KURBEL_X[1], WELLE_Y, WELLE_Z), 0.022, 'eisen',
        seg=8)
    schwungrad(t, SCHWUNG_X0, SCHWUNG_X1, WELLE_Y, WELLE_Z, SCHWUNG_R, speichen=6, seg=18)
    scheibe_rad(t, SCHEIBE_X, SCHEIBE_B, WELLE_Y, WELLE_Z, SCHEIBE_R, seg=12)
    zyl(t, (KURBEL_X[0], WELLE_Y, WELLE_Z), (KURBEL_X[1], WELLE_Y, WELLE_Z), 0.078, 'eisen', seg=12)
    zyl(t, (KURBEL_X[0], WELLE_Y, ZAPFEN_Z), (MASCH_X - 0.025, WELLE_Y, ZAPFEN_Z), 0.016, 'messing', seg=6)
    ort = Vector((0.5 * (SCHWUNG_X0 + SCHWUNG_X1), WELLE_Y, WELLE_Z))
    return t.objekt('Flywheel', Matrix.Translation(B(ort)))


def _kolben():
    """Kreuzkopf mit Kolbenstange (Knoten Piston, Ursprung im Kreuzkopf, gleitet in z)."""
    t = Teil()
    x, y, zk = MASCH_X, WELLE_Y, KREUZKOPF_Z
    zyl(t, (x, y, zk), (x, y, ZYL_Z1 - 0.01), 0.015, 'eisen', seg=6)
    kasten(t, (x, y, zk), (0.05, 0.11, 0.07), 'eisen')
    zyl(t, (x - 0.032, y, zk), (x + 0.032, y, zk), 0.013, 'messing', seg=6)
    return t.objekt('Piston', Matrix.Translation(B((x, y, zk))))


def _pleuel():
    """Pleuel (Knoten ConRod, Ursprung im Kurbelzapfen, zeigt in Ruhe nach vorn zum Kreuzkopf)."""
    t = Teil()
    x, y = MASCH_X, WELLE_Y
    balken(t, (x, y, ZAPFEN_Z), (x, y, KREUZKOPF_Z), 0.02, 0.028, 'eisen')
    for z in (ZAPFEN_Z, KREUZKOPF_Z):
        zyl(t, (x - 0.013, y, z), (x + 0.013, y, z), 0.026, 'eisen', seg=8)
    return t.objekt('ConRod', Matrix.Translation(B((x, y, ZAPFEN_Z))))


def _riemenscheibe_oben():
    """Obere Welle mit Riemenscheibe (Knoten Pulley), fuehrt ins Kegelradgetriebe."""
    t = Teil()
    scheibe_rad(t, SCHEIBE_X, SCHEIBE_B, VORGELEGE_Y, VORGELEGE_Z, SCHEIBE_R, seg=12)
    zyl(t, (SCHEIBE_X - SCHEIBE_B / 2 - 0.01, VORGELEGE_Y, VORGELEGE_Z), (-0.03, VORGELEGE_Y, VORGELEGE_Z), 0.02,
        'eisen', seg=8)
    return t.objekt('Pulley', Matrix.Translation(B((SCHEIBE_X, VORGELEGE_Y, VORGELEGE_Z))))


def _riemen():
    """Offener Riemen zwischen der Scheibe auf der Kurbelwelle und der oberen Scheibe.
    Gibt das Objekt und die Riementextur-v je Umdrehung der Kurbelwelle zurueck."""
    t = Teil()
    c1, c2 = (WELLE_Z, WELLE_Y), (VORGELEGE_Z, VORGELEGE_Y)
    r1 = r2 = SCHEIBE_R
    teil = riemen_teilung(c1, r1, c2, r2)
    mitte = riemen_weg(c1, r1 + RIEMEN_D / 2, c2, r2 + RIEMEN_D / 2, teil)
    aussen = riemen_weg(c1, r1 + RIEMEN_D, c2, r2 + RIEMEN_D, teil)
    innen = riemen_weg(c1, r1, c2, r2, teil)
    n = len(mitte)
    laenge = sum((mitte[(i + 1) % n] - mitte[i]).length for i in range(n))
    kacheln = max(1, round(laenge / kachel('riemen')))
    xa, xb = SCHEIBE_X - 0.015, SCHEIBE_X + 0.015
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
        for x, seite in ((xa, -1.0), (xb, 1.0)):     # Kanten: von der Seite ein Band, nicht nur Linien
            ai, aa, ci, ca = innen[i], aussen[i], innen[j], aussen[j]
            t.flaeche([(x, ai.y, ai.x), (x, aa.y, aa.x), (x, ca.y, ca.x), (x, ci.y, ci.x)],
                      [(0.0, v0), (0.06, v0), (0.06, v1), (0.0, v1)], 'riemen', (seite, 0.0, 0.0))
        s += l
    je_umdrehung = 2 * math.pi * (r1 + RIEMEN_D / 2) / laenge * kacheln
    log('  Riemen: Laenge %.3f m, %d Kacheln, Textur-v je Umdrehung der Kurbelwelle (Flywheel) %.4f' % (
        laenge, kacheln, je_umdrehung))
    return t.objekt('Belt', scharf=50), je_umdrehung


def _luftschraube():
    """Vierblattschraube (Knoten Propeller, Ursprung in der Nabe, dreht um z)."""
    t = Teil()
    y, z = VORGELEGE_Y, SCHRAUBE_Z
    zyl(t, (0, y, VORGELEGE_Z - 0.075), (0, y, z), 0.02, 'eisen', seg=8)
    zyl(t, (0, y, z + 0.035), (0, y, z - 0.045), 0.05, 'messing', seg=10)
    zyl(t, (0, y, z - 0.045), (0, y, z - 0.11), 0.05, 'messing', seg=10, r2=0.0)
    for i in range(BLAETTER):
        a = 2 * math.pi * (i + 0.5) / BLAETTER
        d = Vector((math.cos(a), math.sin(a), 0.0))
        quer = Vector((math.sin(a), -math.cos(a), 0.0))
        oben = Vector((0, 0, 1)) * math.cos(SCHRAUBE_STEIGUNG) + quer * math.sin(SCHRAUBE_STEIGUNG)
        mitte = Vector((0, y, z))
        radien = [0.035, 0.10, 0.22, 0.31, 0.36]
        breiten = [(0.05, 0.03), (0.10, 0.024), (0.13, 0.018), (0.12, 0.016), (0.10, 0.014)]
        zug(t, [mitte + d * r for r in radien], breiten, 'holz_glatt', oben=tuple(oben))
        zug(t, [mitte + d * r for r in (0.36, 0.40, SCHRAUBE_R)], [(0.10, 0.015), (0.08, 0.014), (0.05, 0.012)],
            'messing', oben=tuple(oben))
    return t.objekt('Propeller', Matrix.Translation(B((0, y, z))))


def huelle_doppelt(me):
    """Anzahl der Flaechen je Material, die eine Gegenflaeche mit umgekehrter Normale in
    weniger als 5 mm Abstand haben (zweilagige Wand ohne Dicke; die Wandvierecke sind leicht
    verwunden und innen anders in Dreiecke geteilt als aussen)."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    baum = BVHTree.FromBMesh(bm)
    zaehler = {}
    for f in bm.faces:
        n = f.normal.normalized()
        c = f.calc_center_median()
        treffer = baum.ray_cast(c + n * 5e-3, -n, 1e-2)
        gegen = False
        if treffer[0] is not None and treffer[2] != f.index:
            g = bm.faces[treffer[2]]
            gegen = g.normal.dot(n) < -0.95
        if not gegen:                               # Strahl kann die eigene Flaeche treffen
            for g in bm.faces:
                if g is f or g.normal.dot(n) > -0.95:
                    continue
                if abs((c - g.verts[0].co).dot(g.normal)) < 5e-3 and \
                        BVHTree.FromPolygons([v.co for v in g.verts], [list(range(len(g.verts)))]).ray_cast(
                            c + n * 5e-3, -n, 1e-2)[0] is not None:
                    gegen = True
                    break
        z = zaehler.setdefault(f.material_index, [0, 0])
        z[0] += 1
        z[1] += gegen
    bm.free()
    return zaehler


def antrieb_bauen():
    """Baut alle Teile; gibt {Name: Objekt} und die Kennzahlen fuer Protokoll und Spiel zurueck."""
    texturen_bauen()
    t = Teil()
    _galerie(t)
    _kessel(t)
    schornstein(t, KESSEL_X, KESSEL_Z, SCHLOT_Y0, SCHLOT_Y1, SCHLOT_R, zahn_h=ZAHN_H, zaehne=8, innen='gitter')
    with trafo(t, verschoben(KESSEL_X, 0, KESSEL_Z)):      # Schelle fuer die Spannstangen
        dreh(t, [(SCHLOT_R + 0.004, 1.735), (SCHLOT_R + 0.012, 1.745), (SCHLOT_R + 0.012, 1.775),
                 (SCHLOT_R + 0.004, 1.785)], 'eisen', seg=10)
    _maschine(t)
    _bock(t)
    teile = {'Engine': t.objekt('Engine', scharf=40)}
    teile['Flywheel'] = _schwungrad()
    teile['Piston'] = _kolben()
    teile['ConRod'] = _pleuel()
    teile['Pulley'] = _riemenscheibe_oben()
    teile['Belt'], uv = _riemen()
    teile['Propeller'] = _luftschraube()
    teile['Chimney'] = leer('Chimney', (KESSEL_X, SCHLOT_Y1 - ZAHN_H + 0.01, KESSEL_Z))
    werte = {
        'riemen_v_je_umdrehung': uv,
        'pulley_anteil': 1.0,                       # gleich grosse Scheiben
        'schraube_je_umdrehung': KEGEL_UEBERSETZUNG,
        'kurbel_r': KURBEL_R, 'pleuel_l': PLEUEL_L,
        'welle': (WELLE_Y, WELLE_Z), 'kreuzkopf_z': KREUZKOPF_Z, 'masch_x': MASCH_X,
    }
    return teile, werte


def maschine_stellen(teile, theta):
    """Stellt die beweglichen Teile auf den Kurbelwinkel theta (Flywheel.rotation.x), genau
    wie es das Spiel tun soll (Formeln in LIESMICH.md, Abschnitt Luftschiff)."""
    r, L = KURBEL_R, PLEUEL_L
    s = r * math.sin(theta)
    for name in ('Flywheel', 'Pulley'):
        teile[name].rotation_mode = 'XYZ'
        teile[name].rotation_euler = (theta, 0, 0)          # Godot +x = Blender +x
    p = teile['Propeller']
    p.rotation_mode = 'XYZ'
    p.rotation_euler = (0, -theta * KEGEL_UEBERSETZUNG, 0)   # Godot +z = Blender -y
    dz = r * (1 - math.cos(theta)) + L - math.sqrt(L * L - s * s)
    teile['Piston'].location = B((MASCH_X, WELLE_Y, KREUZKOPF_Z - dz))
    c = teile['ConRod']
    c.location = B((MASCH_X, WELLE_Y - s, WELLE_Z + r * math.cos(theta)))
    c.rotation_mode = 'XYZ'
    c.rotation_euler = (-math.asin(s / L), 0, 0)


def kontrolle(teile, statisch, ballon):
    """Freigang: kleinster Abstand der beweglichen Teile zu allem Festen ueber eine Umdrehung
    (Vertices, ohne die gewollt gelagerten Wellen), Passagierraum und Ballonabstand."""
    bpy.context.view_layer.update()
    feste = {}
    for o in statisch:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.transform(o.matrix_world)
        feste[o.name] = BVHTree.FromBMesh(bm)
        bm.free()

    def ausschluss(name, p_lokal):
        """Gewollte Beruehrung: Wellen in Lagern/Getriebe, Kolbenstange im Zylinder."""
        if name in ('Flywheel', 'Pulley'):
            return math.hypot(p_lokal.y, p_lokal.z) < 0.03           # Welle (Blender lokal y/z = Spiel z/y)
        if name == 'Propeller':
            return math.hypot(p_lokal.x, p_lokal.z) < 0.03 and p_lokal.y < 0.045
        if name == 'Piston':
            return -p_lokal.y > (ZYL_Z0 - 0.03 - KREUZKOPF_Z)        # Spiel z = -Blender y
        return False

    # Kurbeltrieb: Pleuel muss in jeder Stellung an Kurbelzapfen und Kreuzkopf haengen
    fw, cr, pi_ = teile['Flywheel'], teile['ConRod'], teile['Piston']
    zapfen_lokal = B((MASCH_X, WELLE_Y, ZAPFEN_Z)) - fw.matrix_world.translation
    fehler_kt = 0.0
    for schritt in range(36):
        maschine_stellen(teile, 2 * math.pi * schritt / 36)
        bpy.context.view_layer.update()
        zapfen = fw.matrix_world @ zapfen_lokal
        kopf = cr.matrix_world @ Vector((0.0, -PLEUEL_L, 0.0))
        fehler_kt = max(fehler_kt, (cr.matrix_world.translation - zapfen).length,
                        (kopf - pi_.matrix_world.translation).length)
    log('  Kurbeltrieb: groesster Versatz Pleuel/Kurbelzapfen/Kreuzkopf ueber eine Umdrehung %.5f m' % fehler_kt)

    minimum = {}
    for schritt in range(48):
        theta = 2 * math.pi * schritt / 48
        maschine_stellen(teile, theta)
        bpy.context.view_layer.update()
        for name in ('Flywheel', 'Pulley', 'Propeller', 'Piston', 'ConRod'):
            o = teile[name]
            mw = o.matrix_world
            for v in o.data.vertices:
                if ausschluss(name, v.co):
                    continue
                w = mw @ v.co
                for fn, baum in feste.items():
                    hit = baum.find_nearest(w)
                    if hit[0] is None:
                        continue
                    if hit[3] < minimum.get((name, fn), (9.0,))[0]:
                        minimum[(name, fn)] = (hit[3], schritt)
    maschine_stellen(teile, 0.0)
    bpy.context.view_layer.update()
    for (name, fn), (d, schritt) in sorted(minimum.items()):
        if d < 0.06:
            log('  Freigang %-9s zu %-8s %.4f m (Schritt %d/48)%s' % (name, fn, d, schritt,
                                                                      '  ZU NAH' if d < 0.004 else ''))
    # Passagierraum und Ballon
    fehler = []
    for name, o in teile.items():
        if o.type != 'MESH':
            continue
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            x, y, z = w.x, w.z, -w.y
            if abs(x) < 0.69 and z > HECKWAND_Z - 0.005 and 0.6 < y < 2.2:
                fehler.append((name, round(x, 3), round(y, 3), round(z, 3)))
            if abs(x) < 1.21 and abs(z) < 1.43 and y > 2.42:
                fehler.append((name, round(x, 3), round(y, 3), round(z, 3)))
    log('  Passagierraum und Ballonhuelle: %d Vertices im Weg%s %s' % (len(fehler), '  FEHLER' if fehler else '',
                                                                       fehler[:8]))
    bm = bmesh.new()
    bm.from_mesh(ballon.data)
    bm.transform(ballon.matrix_world)
    baum = BVHTree.FromBMesh(bm)
    bm.free()
    for name in ('Chimney',):
        p = teile[name].matrix_world.translation
        log('  Abstand Schornsteinmuendung zur Ballonhuelle %.3f m' % baum.find_nearest(p)[3])
    hoch = max(((o.matrix_world @ v.co).z, n) for n, o in teile.items() if o.type == 'MESH' for v in o.data.vertices)
    log('  hoechster Punkt des Antriebs y %.3f (%s), Ballon-Unterkante y %.3f' % (
        hoch[0], hoch[1], min((ballon.matrix_world @ v.co).z for v in ballon.data.vertices)))
