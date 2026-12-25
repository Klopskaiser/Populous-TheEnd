# -*- coding: utf-8 -*-
"""Feine Feenkoenigin fuer das Kampagnenmenue: neue Fluegel, Schultern, Huefte und Materialien (seit 2026-12-25 im Spiel).

Auftrag vom 2026-12-25: Fluegel sind grob, clippen und sitzen nicht richtig; dazu Schultern, Hueftkante und Materialien.
Gewaehlt ist der Falter (IM_SPIEL), `feenkoenigin menue bau` baut ihn. Die anderen Formen nur als Probe:

    ... einheit_bauen.py -- feenkoenigin menue bau probe fein <libelle|elfe>

Die Figur bleibt der Ballettgolem aus fee.py, hier behaelt sie aber dessen Texturen. Neu sind
  - die Fluegel (ARTEN): Flaeche zwischen zwei Kantenlinien, Adern und Membran als gemalte Textur, dazu
    Hauptadern als duenne Rohre und ein Ansatz, der aus der Haut kommt,
  - glatte Gewichte an Schulter und Huefte (GELENKE) und Schultern, die mit den Armen mitgehen (bewegung.SCHULTERHUB).
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import fee

E = None            # einheit_bauen
ART = None          # gewaehlte Fluegelform
IM_SPIEL = 'falter' # Nutzervorgabe 2026-12-25

# Laengen in Metern an der Feenkoenigin (1,70 m). oben/unten: Kantenlinien (Anteil der Laenge, Abstand quer zur Achse).
# winkel: Achse ueber der Waagerechten; kruemm: so weit biegt sich die Achse bis zur Spitze nach oben (+) oder unten.
# spitze: ab diesem Anteil der Laenge rundet sich das Ende.
ARTEN = {
    'libelle': {
        'wing_up': dict(winkel=40.0, lang=0.56, kruemm=0.020, spitze=0.80, muster='netz',
                        oben=[(0, .004), (.10, .010), (.30, .036), (.60, .056), (.80, .058), (1, .044)],
                        unten=[(0, -.004), (.10, -.010), (.30, -.044), (.60, -.078), (.80, -.078), (1, -.050)]),
        'wing_low': dict(winkel=-8.0, lang=0.47, kruemm=-0.020, spitze=0.76, muster='netz',
                         oben=[(0, .004), (.10, .009), (.30, .034), (.60, .052), (.80, .052), (1, .036)],
                         unten=[(0, -.004), (.10, -.013), (.28, -.066), (.50, -.092), (.75, -.082), (1, -.046)]),
    },
    'falter': {
        'wing_up': dict(winkel=44.0, lang=0.50, kruemm=0.015, spitze=0.88, muster='falter', wellen=(6, .0065),
                        oben=[(0, .004), (.08, .010), (.30, .055), (.60, .108), (.85, .134), (1, .112)],
                        unten=[(0, -.004), (.08, -.012), (.28, -.068), (.55, -.120), (.80, -.118), (1, -.040)]),
        'wing_low': dict(winkel=-30.0, lang=0.40, kruemm=-0.030, spitze=0.90, muster='falter', wellen=(5, .006),
                         oben=[(0, .004), (.08, .010), (.28, .070), (.50, .104), (.68, .078), (.82, .024), (1, .010)],
                         unten=[(0, -.004), (.08, -.010), (.28, -.052), (.50, -.076), (.68, -.060), (.82, -.024), (1, -.014)]),
    },
    'elfe': {
        'wing_up': dict(winkel=46.0, lang=0.59, kruemm=0.055, spitze=0.96, muster='blatt',
                        oben=[(0, .004), (.10, .010), (.30, .046), (.52, .068), (.75, .046), (.90, .018), (1, .004)],
                        unten=[(0, -.004), (.10, -.012), (.28, -.066), (.50, -.106), (.72, -.078), (.88, -.030), (1, -.004)]),
        'wing_low': dict(winkel=-20.0, lang=0.43, kruemm=-0.060, spitze=0.96, muster='blatt',
                         oben=[(0, .004), (.10, .010), (.30, .058), (.50, .076), (.72, .052), (.88, .020), (1, .004)],
                         unten=[(0, -.004), (.10, -.010), (.30, -.048), (.52, -.064), (.74, -.042), (.90, -.014), (1, -.004)]),
    },
}
WURZEL = {'wing_up': (0.068, 1.335), 'wing_low': (0.050, 1.262)}     # x und z am Ruecken, zwischen den Schulterblaettern
GLIEDER = (0.32, 0.64)      # hier (Anteil der Laenge) sitzen die Knochen wing_*2 und wing_*3, WEICH ist der halbe Uebergang
WEICH = 0.21
NACHLAUF = 0.06             # Sekunden, um die jedes Glied dem davor nachlaeuft
BIEGUNG = 1.15
GRENZE = math.radians(32)   # je Glied, wird weich erreicht
WOELBUNG = 0.055            # so weit biegt sich die Spitze nach hinten
LAENGS, QUER = 44, 16       # Teilung der Flaeche
BILD = (1024, 512)
PERLMUTT = (0.97, 0.84, 0.90)       # Adern, sRGB

# Gewichte: (Gelenk, ganz glatt bis, unveraendert ab, Strecke, auf der ein Uebergang verlaeuft); Meter
GELENKE = (('upper_arm', 0.140, 0.230, 0.055), ('thigh', 0.150, 0.225, 0.040))
FEINER = 0.20               # im Umkreis dieser Gelenke werden Haut und Anzug feiner geteilt

MATERIAL = {                # Rauheit je Material des Golems; Farbe und Textur bleiben
    'Haut': 0.58, 'Schulter': 0.58, 'Anzug': 0.30, 'Streben': 0.30, 'Schuh_Latex': 0.22, 'Schuh_Einfassung': 0.28,
    'Schuh_Sohle': 0.62, 'Schuh_Schleife': 0.25, 'Schuh_Gummiband': 0.55, 'Beinband': 0.50, 'Armband': 0.50, 'Halsband': 0.50,
}


def V(x, y, z):
    return Vector((x, y, z))


def st(a, b, x):
    u = np.clip((x - a) / (b - a), 0.0, 1.0)
    return u * u * (3 - 2 * u)


# =============================================================================
# Fluegel: Form
# =============================================================================

def kurve(punkte, t):
    """Monotone kubische Kurve durch (t, wert)."""
    x, y = (np.array(a, dtype=float) for a in zip(*punkte))
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.concatenate([[d[0]], np.where(d[1:] * d[:-1] > 0, 2 * d[1:] * d[:-1] / np.where(d[1:] + d[:-1] == 0, 1, d[1:] + d[:-1]), 0), [d[-1]]])
    i = np.clip(np.searchsorted(x, t) - 1, 0, len(h) - 1)
    u = (t - x[i]) / h[i]
    return (y[i] * (1 + 2 * u) * (1 - u) ** 2 + m[i] * h[i] * u * (1 - u) ** 2 + y[i + 1] * u * u * (3 - 2 * u) + m[i + 1] * h[i] * u * u * (u - 1))


def kanten(f, t):
    """Obere und untere Kante (quer, Meter) bei t = 0..1 der Laenge, samt runder Spitze und Wellen am Hinterrand."""
    rund = np.sqrt(np.clip(1 - np.clip((t - f['spitze']) / (1 - f['spitze']), 0, 1) ** 2, 0, 1))
    o, u = kurve(f['oben'], t), kurve(f['unten'], t)
    mitte = (o + u) / 2
    if 'wellen' in f:
        n, hub = f['wellen']
        # der hintere Rand: beim Vorderfluegel unten, beim Hinterfluegel aussen auf beiden Seiten
        w = hub * np.abs(np.sin(np.pi * n * t)) * st(0.25, 0.45, t)
        u = u - w + hub * 0.5 * st(0.25, 0.45, t)
        if f['winkel'] < 0:
            o = o + w - hub * 0.5 * st(0.25, 0.45, t)
    bogen = f['kruemm'] * t * t
    return mitte + (o - mitte) * rund + bogen, mitte + (u - mitte) * rund + bogen


def ort(f, t, quer):
    """Punkt in der Fluegelebene (laengs, quer, nach hinten)."""
    return t * f['lang'], quer, WOELBUNG * t * t - 0.22 * (quer - f['kruemm'] * t * t) ** 2 / 0.12


# =============================================================================
# Fluegel: Zeichnung
# =============================================================================

def adern(f):
    """Aderlinien als (Punkte [(t, v)], Breite an der Wurzel, Breite am Ende); v = 0 untere, 1 obere Kante."""
    a = []
    m = f['muster']
    if m == 'netz':
        for v0, v1, bis in ((.98, .985, 1.0), (.80, .84, .985), (.60, .62, .985), (.44, .38, .97), (.30, .16, .90), (.18, .03, .62)):
            a.append(([(t, v0 + (v1 - v0) * t ** 0.8) for t in np.linspace(0, bis, 30)], .0030, .0011))
    elif m == 'falter':
        zelle = 0.46            # Zelle in der Mitte, von ihr gehen die Adern an den Rand
        for v0, v1 in ((.98, .985), (.72, .70), (.30, .32)):
            a.append(([(t, v0 + (v1 - v0) * t) for t in np.linspace(0, 1.0 if v0 > .9 else zelle, 24)], .0034, .0020))
        a.append(([(zelle + .03 * math.sin(math.pi * u), .32 + .38 * u) for u in np.linspace(0, 1, 12)], .0018, .0018))
        for start, ende in (((.40, .70), (.93, .93)), ((zelle, .69), (.985, .74)), ((zelle + .02, .58), (.995, .54)), ((zelle + .02, .46), (.97, .34)),
                            ((zelle, .33), (.90, .13)), ((.36, .31), (.74, .02)), ((.20, .30), (.52, .02))):
            a.append(([(start[0] + (ende[0] - start[0]) * u, start[1] + (ende[1] - start[1]) * u ** 1.25) for u in np.linspace(0, 1, 16)], .0022, .0011))
    else:
        rippe = lambda t: .62 - .06 * math.sin(math.pi * t)
        a.append(([(t, .985) for t in np.linspace(0, 1, 30)], .0026, .0009))
        a.append(([(t, rippe(t)) for t in np.linspace(0, .985, 36)], .0036, .0010))
        for i in range(8):
            t0 = .10 + .095 * i
            for ziel, weit in ((1.0, .15), (0.0, .22)):
                v0 = rippe(t0)
                t1 = min(.985, t0 + weit * (1.12 - .5 * t0))
                pk = [(t0 + (t1 - t0) * u, v0 + (ziel - v0) * u ** 1.5 * .985) for u in np.linspace(0, 1, 14)]
                a.append((pk, .0019, .0008))
                j = 7                       # Gabel zur Spitze hin
                a.append(([(pk[j][0] + (min(.99, t1 + .055) - pk[j][0]) * u, pk[j][1] + (ziel * .97 + .015 - pk[j][1]) * u ** 1.3) for u in np.linspace(0, 1, 9)], .0011, .0006))
    return a


def _abstand(px, linie):
    """Abstand der Punkte px (n, 2) zu einer Linie und die Stelle darauf (0..1)."""
    d, s = np.full(len(px), 1e9, np.float32), np.zeros(len(px), np.float32)
    n = len(linie) - 1
    for i in range(n):
        a, b = linie[i], linie[i + 1]
        ab = b - a
        u = np.clip(((px - a) @ ab) / max(float(ab @ ab), 1e-12), 0, 1)
        q = np.hypot(px[:, 0] - a[0] - u * ab[0], px[:, 1] - a[1] - u * ab[1])
        k = q < d
        d[k], s[k] = q[k], (i + u[k]) / n
    return d, s


def malen(f, name):
    """Malt Membran und Adern: RGB = Farbe (Stammesfarbe des Menues), Alpha = Deckung. Bild u = Laenge, v = zwischen den Kanten."""
    w, h = BILD
    t = (np.arange(w) + .5) / w
    v = (np.arange(h) + .5) / h
    o, u = kanten(f, t)
    T, W = np.meshgrid(t, v)
    Q = u[None, :] + (o - u)[None, :] * W
    px = np.stack([T.ravel() * f['lang'], Q.ravel()], 1).astype(np.float32)
    welt = lambda tt, vv: (tt * f['lang'], np.interp(tt, t, u) + (np.interp(tt, t, o) - np.interp(tt, t, u)) * vv)
    strich = np.zeros(len(px), np.float32)
    for linie, b0, b1 in adern(f):
        d, s = _abstand(px, np.array([welt(*p) for p in linie], np.float32))
        b = (b0 + (b1 - b0) * s) / 2
        strich = np.maximum(strich, 1 - st(b * .75, b * 1.25 + .0004, d))
    # Rand: Abstand zur echten Kante
    fein = np.linspace(0, 1, 140)
    fo, fu = kanten(f, fein)
    rand = np.minimum(_abstand(px, np.stack([fein * f['lang'], fo], 1).astype(np.float32))[0], _abstand(px, np.stack([fein * f['lang'], fu], 1).astype(np.float32))[0])
    # feine Zellen zwischen den Adern
    rng = np.random.default_rng(7)
    zahl, dick, stark = {'netz': (330, .00055, .80), 'falter': (90, .0004, .16), 'blatt': (210, .0004, .30)}[f['muster']]
    kern = []
    while len(kern) < zahl:                     # gleichmaessig verteilt: von zwoelf Vorschlaegen der mit dem groessten Abstand
        c = rng.random((12, 2))
        c = np.stack(welt(c[:, 0], c[:, 1]), 1)
        kern.append(c[0] if not kern else c[np.argmax(np.min(np.hypot(*(c[:, None] - np.array(kern)[None]).transpose(2, 0, 1)), axis=1))])
    a1, a2 = np.full(len(px), 1e9, np.float32), np.full(len(px), 1e9, np.float32)
    for k in np.array(kern, np.float32):
        q = np.hypot((px[:, 0] - k[0]) * .8, px[:, 1] - k[1])
        a2 = np.where(q < a1, a1, np.minimum(a2, q))
        a1 = np.minimum(a1, q)
    zellen = (1 - st(dick, dick * 2.6, (a2 - a1) / 2)) * stark
    # Farbe: an der Wurzel perlmutt, zum Rand hin satte Stammesfarbe
    H = E.farbe_hex(E.SPIELERFARBE_MENUE)
    satt, hell, tief = np.array(H), 1 - (1 - np.array(H)) * .42, np.array(H) * .62
    tt = px[:, 0] / f['lang']
    z = st(.10, .80, tt)[:, None]
    rgb = hell * (1 - z) + satt * z
    saum = (1 - st(.004, .040 if f['muster'] != 'netz' else .018, rand))[:, None] * st(.10, .35, tt)[:, None]
    rgb = rgb * (1 - .75 * saum) + tief * .75 * saum
    deck = .40 + .22 * z[:, 0] + .30 * saum[:, 0]
    perl = np.array(PERLMUTT)
    if f['muster'] == 'falter':                 # helle Tupfen in der Randbinde
        for ti, vi, r in [(.93, .84, .0085), (.955, .64, .010), (.95, .44, .010), (.89, .235, .009), (.78, .10, .008), (.62, .085, .007)]:
            c = welt(ti, vi)
            m = (1 - st(r * .75, r, np.hypot(px[:, 0] - c[0], px[:, 1] - c[1])))[:, None]
            rgb, deck = rgb * (1 - m) + (perl * .55 + hell * .45) * m, deck * (1 - m[:, 0]) + .85 * m[:, 0]
    if f['muster'] == 'netz':                   # Fluegelmal der Libelle
        c0, c1 = welt(.83, .92), welt(.90, .92)
        m = (1 - st(.0045, .0060, _abstand(px, np.array([c0, c1], np.float32))[0]))[:, None]
        rgb, deck = rgb * (1 - m) + tief * .8 * m, np.maximum(deck, .95 * m[:, 0])
    linie = np.maximum(np.maximum(strich, zellen), (1 - st(.0011, .0020, rand)) * .95)[:, None]
    rgb = rgb * (1 - linie) + (perl * .88 + satt * .12) * linie
    deck = np.maximum(deck, linie[:, 0] * .97)
    a = np.concatenate([rgb, deck[:, None]], 1).reshape(h, w, 4)
    pfad = os.path.join(E.BASIS, 'werkbank', 'fee_%s_%s.png' % (ART, name))
    E.png_schreiben(pfad, (np.clip(a[::-1], 0, 1) * 255 + .5).astype(np.uint8))
    return pfad


def membran(name, pfad):
    m = bpy.data.materials.new('fee_fluegel_' + name)
    m.use_nodes = True
    m.use_backface_culling = False
    if hasattr(m, 'surface_render_method'):
        m.surface_render_method = 'BLENDED'
    b = m.node_tree.nodes.get('Principled BSDF')
    k = m.node_tree.nodes.new('ShaderNodeTexImage')
    k.image = bpy.data.images.load(pfad, check_existing=False)
    k.image.pack()
    m.node_tree.links.new(k.outputs['Color'], E.eingang(b, 'Base Color'))
    m.node_tree.links.new(k.outputs['Alpha'], E.eingang(b, 'Alpha'))
    E.eingang(b, 'Roughness').default_value = 0.22
    return m


def glatt_material(name, farbe, rau):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    E.eingang(b, 'Base Color').default_value = (*(E._linear(c) for c in farbe), 1.0)
    E.eingang(b, 'Roughness').default_value = rau
    return m


# =============================================================================
# Fluegel: Bau
# =============================================================================

def rohr(bm, punkte, radien, seg=8, deckel=True, mat=0):
    """Rohr entlang der Punkte; liefert die Ringe."""
    ringe = []
    ref = None
    for i, p in enumerate(punkte):
        d = (punkte[min(i + 1, len(punkte) - 1)] - punkte[max(i - 1, 0)]).normalized()
        ref = d.orthogonal().normalized() if ref is None else (ref - d * ref.dot(d)).normalized()
        q = d.cross(ref)
        ringe.append([bm.verts.new(p + (ref * math.cos(2 * math.pi * k / seg) + q * math.sin(2 * math.pi * k / seg)) * radien[i]) for k in range(seg)])
    for a, b in zip(ringe, ringe[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k])).material_index = mat
    if deckel:
        bm.faces.new(ringe[0][::-1]).material_index = mat
        bm.faces.new(ringe[-1]).material_index = mat
    return ringe


def haut_probe(koerper, bei):
    """Material im Ton der Haut nahe `bei`. Am Ruecken liegt das Schulterstueck des Golems, seine Farbe steht in den Punkten."""
    me = koerper.data
    i = [m.name.split('.')[0] for m in me.materials].index('Schulter')
    p = min((p for p in me.polygons if p.material_index == i), key=lambda p: (p.center - bei).length)
    farbe = me.color_attributes[0]
    c = farbe.data[p.vertices[0] if farbe.domain == 'POINT' else p.loop_indices[0]].color
    m = glatt_material('fee_ansatz', (1, 1, 1), MATERIAL['Schulter'])
    E.eingang(m.node_tree.nodes.get('Principled BSDF'), 'Base Color').default_value = (c[0], c[1], c[2], 1.0)
    m.use_backface_culling = False
    E.log('  Ansatz: Hautton', [round(x, 3) for x in c])
    return m


def achsen(f, s):
    """Laengsachse und Querachse des Fluegels auf der Seite s."""
    a = math.radians(f['winkel'])
    return V(math.cos(a) * s, 0, math.sin(a)), V(-math.sin(a) * s, 0, math.cos(a))


def biegsam(ob, skelett, n, e, laengs):
    """Bindet den Fluegel an seine drei Glieder, mit weichen Uebergaengen an GLIEDER."""
    t = np.array([laengs(v.co) for v in ob.data.vertices])
    a, b = (st(g - WEICH, g + WEICH, t) for g in GLIEDER)
    for name, w in ((n + e, 1 - a), (n + '2' + e, a - np.minimum(a, b)), (n + '3' + e, np.minimum(a, b))):
        g = ob.vertex_groups.new(name=name)
        for i in np.nonzero(w > 1e-4)[0]:
            g.add([int(i)], float(w[i]), 'REPLACE')
    E._binden(ob, skelett)


def _winkel(r, achse, quer):
    """Biegung aus dem Rueckstand r (Drehung in den Achsen der Ruhehaltung): quer zum Fluegel ganz, um seine Laengsachse halb."""
    if r.w < 0:
        r = -r
    v = r.to_exponential_map()
    weich = lambda x: GRENZE * math.tanh(x / GRENZE)
    return Quaternion(quer * weich(v.dot(quer) * BIEGUNG) + achse * weich(v.dot(achse) * BIEGUNG * .5))


def biegung_im_schlag(stellung, ph, q):
    """Wie nachschwingen(), fuer die Sheets: dort gibt es nur einzelne Bilder, die fruehere Lage kommt aus dem Takt des Schlags."""
    aus, takt = {}, 0.09                    # so viel Schlag vergeht im Menue in NACHLAUF
    lagen = [stellung(ph - k * takt) for k in range(len(GLIEDER) + 1)]
    for name in lagen[0]:
        achse, quer = achsen(ARTEN[ART][name[:-2]], 1 if name.endswith('.L') else -1)
        for k in range(len(GLIEDER)):
            a, w = _winkel(q(lagen[k][name]).inverted() @ q(lagen[k + 1][name]), achse, quer).to_axis_angle()
            aus['%s%d%s' % (name[:-2], k + 2, name[-2:])] = [(tuple(a), math.degrees(w))]
    return aus


def nachschwingen(figur, lagen, fps):
    """Biegt die Fluegel fuer einen fertigen Clip: jedes Glied steht so, wie das davor NACHLAUF Sekunden frueher stand. Das gilt
    fuer den Schlag und ebenso, wenn sie sich dreht oder beugt. lagen: {Fluegelknochen: [Drehung in der Welt je Bild]}. Liefert
    {Knochen: [Drehung je Bild]} in den Achsen der Ruhehaltung. Vor dem ersten Bild gilt der Schlag der Ruhe, und zum Ende hin geht
    die Biegung auf ihn ueber: so passen die Clips in jeder Reihenfolge aneinander."""
    import fee_clips as F
    import fee_menue as FM
    aus = {}
    for name, liste in lagen.items():
        n, e, s = name[:-2], name[-2:], 1 if name.endswith('.L') else -1
        achse, quer = achsen(ARTEN[ART][n], s)
        dauer = (len(liste) - 1) / fps
        schlag = lambda t: figur.q(F.schlag(FM.SCHLAG * t + F.RUHE_PH)[name])
        brust = liste[0] @ schlag(0.0).inverted()

        def lage(t):
            if t <= 0.0:
                return brust @ schlag(t)
            i = min(int(t * fps), len(liste) - 2)
            return liste[i].slerp(liste[i + 1], t * fps - i)
        for k in range(len(GLIEDER)):
            werte = []
            for i in range(len(liste)):
                t = i / fps
                r = _winkel(lage(t - k * NACHLAUF).inverted() @ lage(t - (k + 1) * NACHLAUF), achse, quer)
                ruhe = _winkel(schlag(t - dauer - k * NACHLAUF).inverted() @ schlag(t - dauer - (k + 1) * NACHLAUF), achse, quer)
                werte.append(r.slerp(ruhe, float(st(dauer - 0.4, dauer, t))))
            aus['%s%d%s' % (n, k + 2, e)] = werte
    return aus


def knochen_setzen(koerper, skelett):
    """Je Fluegel drei Knochen; liefert die Wurzeln und den Suchbaum der Haut."""
    dg = bpy.context.evaluated_depsgraph_get()
    haut = BVHTree.FromObject(koerper, dg)
    wurzeln = {}
    for n, (x, z) in WURZEL.items():
        for s, e in ((1, '.L'), (-1, '.R')):
            p, _, _, _ = haut.ray_cast(V(x * s, 0.6, z), V(0, -1, 0))
            wurzeln[n + e] = p + V(0, 0.004, 0)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    for n, w in wurzeln.items():
        b = skelett.data.edit_bones.new(n)
        b.head, b.tail, b.roll = w, w + V(0, 0, 0.10), 0.0
        b.parent = skelett.data.edit_bones['upper_chest']
        s, f = (1 if n.endswith('.L') else -1), ARTEN[ART][n[:-2]]
        achse, quer = achsen(f, s)
        for k, t in enumerate(GLIEDER):             # weiter aussen: dort biegt sich der Fluegel, siehe nachschwingen()
            x, y, h = ort(f, t, float(np.mean([c[0] for c in kanten(f, np.array([t]))])))
            g = skelett.data.edit_bones.new('%s%d%s' % (n[:-2], k + 2, n[-2:]))
            g.head = w + achse * x + quer * y + V(0, h, 0)
            g.tail, g.roll, g.parent = g.head + V(0, 0, 0.06), 0.0, b
            b = g
    bpy.ops.object.mode_set(mode='OBJECT')
    return wurzeln, haut


SPRITE = None               # 'hell' oder 'dunkel': vereinfachte Fluegel fuer die Sheets (Farbe der Adern)
SPRITE_ADERN = (((0, .66), (.46, .66), (.98, .68)), ((0, .32), (.42, .32), (.92, .24)))    # (t, v)
SPRITE_BREIT = (.0095, .0080)       # halbe Breite von Rand und Adern in Metern; ein Bildpunkt im Spiel sind 22 mm
SPRITE_FORM = {'wing_up': (.86, 1.10, 33.0), 'wing_low': (1.0, 1.20, -32.0)}       # Laenge und Breite gegen das Menue, Winkel: die Zelle ist 96 Bildpunkte hoch
SPRITE_TUPFEN = ((.84, .84), (.86, .48), (.70, .12))


def sprite_form():
    """Der Falter in der Groesse fuer die Sheets, als eigene Form neben den anderen."""
    global ART
    ARTEN['sprite'] = {}
    for n, (mass, breit, winkel) in SPRITE_FORM.items():
        f = dict(ARTEN['falter'][n], winkel=winkel)
        f['lang'], f['kruemm'] = f['lang'] * mass, f['kruemm'] * mass
        for k in ('oben', 'unten'):
            f[k] = [(t, w * breit) for t, w in f[k]]
        ARTEN['sprite'][n] = f
    ART = 'sprite'


def fluegel_sprite(koerper, skelett):
    """Dieselben Fluegel fuer die Sheets: deckend in der Stammesfarbe, Rand und wenige breite Adern als eigene Flaechen."""
    sprite_form()
    wurzeln, _ = knochen_setzen(koerper, skelett)
    teile = []
    for n in WURZEL:
        f = ARTEN[ART][n]
        laengs, quer_n = 96, 48
        ts = np.linspace(0, .997, laengs + 1)
        o, u = kanten(f, ts)
        lage = lambda t, v: np.stack([np.asarray(t) * f['lang'], np.interp(t, ts, u) + (np.interp(t, ts, o) - np.interp(t, ts, u)) * v], axis=-1)
        T, W = np.meshgrid((ts[1:] + ts[:-1]) / 2, (np.arange(quer_n) + .5) / quer_n, indexing='ij')
        mitte = lage(T, W)

        def abstand(pk):
            d = np.full(T.shape, 9.0)
            for a, b in zip(pk, pk[1:]):
                ab = b - a
                x = np.clip(((mitte - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
                d = np.minimum(d, np.linalg.norm(mitte - a - x[..., None] * ab, axis=-1))
            return d
        voll = np.linspace(0, 1, 60) * .997
        rand = np.minimum(np.minimum(abstand(lage(voll, 0.0)), abstand(lage(voll, 1.0))), abstand(lage(np.full(9, .997), np.linspace(0, 1, 9))))
        ader = rand < SPRITE_BREIT[0]
        for linie in SPRITE_ADERN:
            t, v = np.array(linie).T
            fein = np.linspace(t[0], t[-1], 24)
            ader |= abstand(lage(fein, np.interp(fein, t, v))) < SPRITE_BREIT[1]
        punkt = np.zeros(T.shape, dtype=bool)
        for t, v in SPRITE_TUPFEN if n == 'wing_up' else ():
            punkt |= np.linalg.norm(mitte - lage(t, v), axis=-1) < .014
        for s, e in ((1, '.L'), (-1, '.R')):
            w = wurzeln[n + e]
            achse, quer = achsen(f, s)
            bm = bmesh.new()
            netz = []
            for i, t in enumerate(ts):
                reihe = []
                for j in range(quer_n + 1):
                    x, y, h = ort(f, t, u[i] + (o[i] - u[i]) * j / quer_n)
                    reihe.append(bm.verts.new(w + achse * x + quer * y + V(0, h, 0)))
                netz.append(reihe)
            for i in range(laengs):
                for j in range(quer_n):
                    fl = bm.faces.new((netz[i][j], netz[i + 1][j], netz[i + 1][j + 1], netz[i][j + 1]))
                    fl.material_index = 2 if punkt[i, j] else 1 if ader[i, j] else 0
            ob = E.objekt('Fluegel_%s%s' % (n, e), bm, ['tuch', 'fk_perl' if SPRITE == 'hell' else 'fk_ader', 'fk_perl'], glatt=True)
            biegsam(ob, skelett, n, e, lambda p: (p - w).dot(achse) / f['lang'])
            teile.append(ob)
    return teile


def fluegel_bauen(koerper, skelett):
    wurzeln, haut = knochen_setzen(koerper, skelett)
    perl = glatt_material('fee_ader', PERLMUTT, 0.25)
    hautstoff = haut_probe(koerper, wurzeln['wing_up.L'])
    teile = []
    for n in WURZEL:
        f = ARTEN[ART][n]
        flaeche = membran(n, malen(f, n))
        ts = 1 - (1 - np.linspace(0, 1, LAENGS + 1)) ** 1.35            # zur Spitze hin enger
        ts = np.concatenate([ts[:-1], [.997]])
        o, u = kanten(f, ts)
        for s, e in ((1, '.L'), (-1, '.R')):
            w = wurzeln[n + e]
            achse, quer = achsen(f, s)

            def welt(t, q):
                x, y, h = ort(f, t, q)
                return w + achse * x + quer * y + V(0, h, 0)
            bm = bmesh.new()
            uv = bm.loops.layers.uv.new('UVMap')
            netz = [[(bm.verts.new(welt(t, o[i] * j / QUER + u[i] * (1 - j / QUER))), (t, j / QUER)) for j in range(QUER + 1)] for i, t in enumerate(ts)]
            for i in range(LAENGS):
                for j in range(QUER):
                    ecken = (netz[i][j], netz[i + 1][j], netz[i + 1][j + 1], netz[i][j + 1])
                    fl = bm.faces.new([c[0] for c in (ecken if s < 0 else ecken[::-1])])
                    for l in fl.loops:
                        l[uv].uv = next(c[1] for c in ecken if c[0] == l.vert)
            # Hauptadern als Rohr: Vorderkante und die Adern, die an der Wurzel beginnen
            for linie, b0, b1 in adern(f):
                if linie[0][0] > 1e-6:
                    continue
                pk = [welt(t, float(np.interp(t, ts, u) + (np.interp(t, ts, o) - np.interp(t, ts, u)) * v)) for t, v in linie]
                rohr(bm, pk, [(b0 * 1.05 + (b1 * .9 - b0 * 1.05) * i / (len(pk) - 1)) / 2 * (1.5 - .5 * min(1, i / 6)) for i in range(len(pk))], 6, mat=1)
            # Stiel: von unter der Haut bis dorthin, wo die Adern auseinandergehen
            mitte = lambda x: welt(x, float(np.interp(x, ts, (o + u) / 2)))
            rohr(bm, [w - (achse + V(0, 1, 0)) * .008] + [mitte(x) for x in np.linspace(0, .17, 10)], [.0040, .0040] + [.0040 * (1 - i / 9) ** .8 + .0005 for i in range(1, 10)], 12, mat=1)
            ob = E.objekt('Fluegel_%s%s' % (n, e), bm, [], glatt=True)
            ob.data.materials.clear()
            ob.data.materials.append(flaeche)
            ob.data.materials.append(perl)
            biegsam(ob, skelett, n, e, lambda p: (p - w).dot(achse) / f['lang'])
            teile.append(ob)
            # Ansatz: die Haut zieht sich ringsum zu einem kleinen Huegel hoch, aus dem der Stiel des Fluegels kommt
            aus = (V(0, 1, 0) + achse * .55).normalized()
            seg, ringe, normal = 24, [], []
            quer_a = aus.cross(V(0, 0, 1)).normalized()
            quer_b = quer_a.cross(aus)
            bm = bmesh.new()
            for weite, hub, frei in ((.0205, -.0012, 0), (.0165, .0002, 0), (.0125, .0011, .25), (.0092, .0028, .6), (.0066, .0056, .9), (.0048, .0090, 1), (.0036, .0125, 1), (.0012, .0142, 1)):
                ring = []
                for k in range(seg):
                    b = 2 * math.pi * k / seg
                    r_ = quer_a * math.cos(b) + quer_b * math.sin(b)
                    q = w + r_ * weite
                    auf, nor, _, _ = haut.ray_cast(q + V(0, .10, 0), V(0, -1, 0))
                    if auf is None or abs(auf.y - w.y) > .02:
                        auf, nor = q, V(0, 1, 0)
                    ring.append(bm.verts.new(auf.lerp(q - V(0, .004, 0), frei) + aus * hub))
                    huegel = (r_ + aus * (.45 if frei < .8 else .25)).normalized()
                    normal.append((nor.normalized().lerp(huegel, frei) if weite > .002 else aus).normalized())
                ringe.append(ring)
            for x, y in zip(ringe, ringe[1:]):
                for k in range(seg):
                    bm.faces.new((x[k], y[k], y[(k + 1) % seg], x[(k + 1) % seg]))
            bm.faces.new(ringe[-1])
            ob = E.objekt('Ansatz_%s%s' % (n, e), bm, [], glatt=True, innen=w - aus * .02)
            ob.data.materials.clear()
            ob.data.materials.append(hautstoff)
            ob.data.normals_split_custom_set_from_vertices(normal)
            brust, fl = ob.vertex_groups.new(name='upper_chest'), ob.vertex_groups.new(name=n + e)
            for k in range(len(ringe)):
                g = (0, 0, 0, .05, .15, .30, .45, .5)[k]
                for name, x in ((brust, 1 - g), (fl, g)):
                    if x > 0:
                        name.add(list(range(k * seg, (k + 1) * seg)), x, 'REPLACE')
            E._binden(ob, skelett)
            teile.append(ob)
    E.log('  Fluegel %s: %s' % (ART, ', '.join('%s (%.3f, %.3f, %.3f)' % (k, *w) for k, w in wurzeln.items())))
    return teile


# =============================================================================
# Koerper: Gewichte und Materialien
# =============================================================================

def schulter_ebnen(koerper, voll=.045, frei_ab=.105, runden=10):
    """Der Golem hat am Schultergelenk eine senkrechte Kerbe (Form und Normalen), sie faellt auf, sobald der Arm zur Seite geht."""
    me = koerper.data
    namen = [m.name.split('.')[0] for m in me.materials]
    n = len(me.vertices)
    co, norm = np.empty(n * 3), np.zeros((n, 3))
    me.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    for l, c in zip(me.loops, me.corner_normals):
        norm[l.vertex_index] = c.vector
    haut = np.zeros(n, bool)
    for p in me.polygons:
        if namen[p.material_index] in ('Haut', 'Schulter'):
            haut[list(p.vertices)] = True
    c = np.array(fee.GELENK['upper_arm.L'])
    d = np.linalg.norm(co * [0, 1, 1] + np.abs(co) * [1, 0, 0] - c, axis=1)
    mask = ((1 - st(voll, frei_ab, d)) * st(.080, .105, np.abs(co[:, 0])))[:, None]
    nah = np.nonzero(haut & (d < frei_ab + .03))[0]
    kd = KDTree(len(nah))
    for i in nah:
        kd.insert(co[i], int(i))
    kd.balance()
    a, b, f = [], [], []
    for i in nah:
        for _, j, q in kd.find_range(co[i], .022):
            if norm[i] @ norm[j] > .3:
                a.append(i), b.append(j), f.append(math.exp(-(q / .011) ** 2))
    a, b, f = np.array(a), np.array(b), np.array(f)
    su = np.maximum(np.bincount(a, f, n), 1e-9)[:, None]
    mitteln = lambda x: np.stack([np.bincount(a, f * x[b, k], n) for k in range(3)], 1) / su
    alt = co.copy()
    for _ in range(runden):                              # Taubin: glaetten, ohne die Schulter duenner zu machen
        for s in (.6, -.62):
            co = co + mask * s * (mitteln(co) - co)
        norm = norm + mask * .8 * (mitteln(norm) - norm)
    norm /= np.maximum(np.linalg.norm(norm, axis=1, keepdims=True), 1e-12)
    me.vertices.foreach_set('co', co.ravel())
    me.update()
    me.normals_split_custom_set_from_vertices(norm.tolist())
    E.log('  Schulter geebnet: hoechstens %.1f mm' % (np.linalg.norm(co - alt, axis=1).max() * 1000))


def gewichte_glaetten(koerper):
    """Laesst die Gewichte um Schulter- und Hueftgelenk weich verlaufen. Das Netz des Golems ist an Material- und Texturgrenzen
    aufgetrennt und der Anzug liegt lose auf der Haut: verbunden wird darum auch, was dicht beieinander liegt und in dieselbe
    Richtung schaut, sonst reisst dort die Kante auf."""
    me = koerper.data
    n = len(me.vertices)
    co, no = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32)
    me.vertices.foreach_get('co', co)
    me.vertices.foreach_get('normal', no)
    co, no = co.reshape(-1, 3), no.reshape(-1, 3)
    gr = [g.name for g in koerper.vertex_groups]
    w = np.zeros((n, len(gr)), np.float32)
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for gelenk, voll, frei_ab, weit in GELENKE:
        c = np.array(fee.GELENK[gelenk + '.L'])
        d = np.linalg.norm(np.abs(co) * [1, 0, 0] + co * [0, 1, 1] - c, axis=1)
        mask = 1 - st(voll, frei_ab, d)
        nah = np.nonzero(d < frei_ab + .03)[0]
        kd = KDTree(len(nah))
        for i in nah:
            kd.insert(co[i], int(i))
        kd.balance()
        a, b, f = [], [], []
        for i in nah:                                   # alle Nachbarn im Umkreis, gewichtet nach Abstand
            for _, j, q in kd.find_n(co[i], 28):
                if no[i] @ no[j] > .25 and q < .030:
                    a.append(i), b.append(j), f.append(math.exp(-(q / .011) ** 2))
        a, b, f = np.array(a), np.array(b), np.array(f, np.float32)
        su = np.maximum(np.bincount(a, f, n), 1e-9)
        spalten = np.nonzero(w[nah].sum(0) > 0)[0]
        runden = max(1, int(round((weit / .0085) ** 2)))
        for _ in range(runden):
            for k in spalten:
                w[:, k] += mask * (np.bincount(a, f * w[b, k], n) / su - w[:, k])
        E.log('  Gewichte %s: %d Punkte, %d Runden' % (gelenk, len(nah), runden))
    # vier Knochen je Punkt, weich auslaufend (wie frau.gewichte_glaetten)
    fuenft = np.sort(w, axis=1)[:, -5][:, None]
    w *= st(0.0, 0.75, 1 - fuenft / np.maximum(w, 1e-9))
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    for g in koerper.vertex_groups:
        k = np.nonzero(w[:, g.index] > 1e-4)[0]
        g.remove(list(range(n)))
        for i in k:
            g.add([int(i)], float(w[i, g.index]), 'REPLACE')


def vorbereiten(koerper):
    """Punktfarben nur an der Schulter (sonst weiss), feineres Netz um Schulter- und Hueftgelenk, Normalen ueber Naehte hinweg."""
    me = koerper.data
    namen = [m.name.split('.')[0] for m in me.materials]
    schulter = np.zeros(len(me.vertices), bool)
    for p in me.polygons:
        if namen[p.material_index] == 'Schulter':
            schulter[list(p.vertices)] = True
    for a in me.color_attributes:
        for i, c in enumerate(a.data):
            if not schulter[i if a.domain == 'POINT' else me.loops[i].vertex_index]:
                c.color = (1.0, 1.0, 1.0, 1.0)
    # Das Schulterstueck endet auf dem Oberarm als feine Stufe: dort laeuft es auf die Haut darunter aus
    haut = [tuple(p.vertices) for p in me.polygons if namen[p.material_index] == 'Haut']
    baum = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], haut)
    weg = 0.0
    for i in np.flatnonzero(schulter):
        c = me.vertices[i].co
        f = float(st(.185, .222, abs(c.x)))
        if f > 0:
            auf, _, _, d = baum.find_nearest(c, .02)
            if auf is not None:
                weg = max(weg, d)
                me.vertices[i].co = c.lerp(auf, f)
    E.log('  Schulterstueck: Stufe bis %.1f mm' % (weg * 1000))
    vorher = len(me.vertices)
    # Die Normalen des Golems sind glatter, als sein Netz sie hergibt: sie bleiben, geteilte Kanten mitteln sie
    normal = np.zeros((len(me.vertices), 3))
    for l, c in zip(me.loops, me.corner_normals):
        normal[l.vertex_index] += c.vector
    bm = bmesh.new()
    bm.from_mesh(me)
    lage = bm.verts.layers.float_vector.new('normale')
    for v in bm.verts:
        v[lage] = Vector(normal[v.index]).normalized()
    gelenke = [fee.GELENK[g + e] for g, *_ in GELENKE for e in ('.L', '.R')]
    weich = {namen.index(n) for n in ('Haut', 'Schulter', 'Anzug')}
    kanten_ = [k for k in bm.edges if k.link_faces and all(f.material_index in weich for f in k.link_faces)
               and min(((k.verts[0].co + k.verts[1].co) / 2 - g).length for g in gelenke) < FEINER and k.calc_length() > .006]
    bmesh.ops.subdivide_edges(bm, edges=kanten_, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    norm = np.array([v[lage].normalized() for v in bm.verts])
    bm.verts.layers.float_vector.remove(lage)
    bm.to_mesh(me)
    bm.free()
    me.update()
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    baum = BVHTree.FromPolygons([Vector(c) for c in co], [tuple(p.vertices) for p in me.polygons if namen[p.material_index] == 'Haut'])
    flaechen = [tuple(p.vertices) for p in me.polygons if namen[p.material_index] == 'Haut']
    for i in {v for p in me.polygons if namen[p.material_index] == 'Schulter' for v in p.vertices}:
        f = float(st(.195, .225, abs(co[i][0])))
        if f > 0:
            _, _, k, d = baum.find_nearest(Vector(co[i]), .02)
            if k is not None:
                g = np.array([1 / (np.linalg.norm(co[v] - co[i]) + 1e-5) for v in flaechen[k]])
                ziel = (norm[list(flaechen[k])] * g[:, None]).sum(0)
                norm[i] = norm[i] * (1 - f) + ziel / np.linalg.norm(ziel) * f
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    me.normals_split_custom_set_from_vertices(norm.tolist())
    E.log('  Netz: %d -> %d Punkte' % (vorher, n))


def materialien(koerper):
    for m in koerper.data.materials:
        name = m.name.split('.')[0]
        b = m.node_tree.nodes.get('Principled BSDF')
        if name in MATERIAL and b:
            r = E.eingang(b, 'Roughness')
            for l in list(r.links):
                m.node_tree.links.remove(l)
            r.default_value = MATERIAL[name]


def figur_bauen():
    fee.TEXTUR = True
    koerper = fee.golem_laden()
    skelett = fee.skelett_bauen()
    vorbereiten(koerper)
    schulter_ebnen(koerper)
    gewichte_glaetten(koerper)
    materialien(koerper)
    E._binden(koerper, skelett)
    bpy.context.view_layer.update()
    alle = [koerper] + fluegel_bauen(koerper, skelett)
    skelett.hide_render = True
    G = fee.GELENK
    return E.bewegung.Figur(skelett, koerper, fee.arm_punkte, G['thigh.L'], G['shin.L'], G['foot.L'], {o.name: o for o in alle})
