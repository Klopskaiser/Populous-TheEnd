# -*- coding: utf-8 -*-
"""Fusseinheiten als 3D-Figur (Blender): ein gemeinsamer Koerper mit Lendenschurz, dazu
Ausruestung je Einheit. Aufruf und Stellgroessen: LIESMICH.md in diesem Ordner.

    blender-launcher.exe --background --factory-startup --python einheit_bauen.py -- krieger

Blender-Koordinaten: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
Der Starter gibt nichts aus: alles steht in bau_protokoll.txt, fertig ist der Lauf bei "fertig".
"""
import bpy
import bmesh
import json
import math
import os
import struct
import sys
import time
import traceback
import zlib

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

BASIS = os.path.dirname(os.path.abspath(__file__))
BILDER = os.path.join(BASIS, 'bilder')
sys.path.insert(0, BASIS)
import bewegung  # noqa: E402
import rute_menue  # noqa: E402
import wolf  # noqa: E402
import wolf_wild  # noqa: E402
import lamia  # noqa: E402
import harpie  # noqa: E402
import fuchs  # noqa: E402
import fuchs_natur  # noqa: E402
import fee  # noqa: E402
import fee_fein  # noqa: E402
import echse  # noqa: E402
import echse_natur  # noqa: E402
import echse_anmut  # noqa: E402
import tiere  # noqa: E402
import frau  # noqa: E402
import harpie_fein
import harpie_arten  # noqa: E402
import hirschkrieger  # noqa: E402
import lamia_fein  # noqa: E402

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
EINHEIT = ARGS[0] if ARGS else 'krieger'
MODUS = ARGS[1] if len(ARGS) > 1 else 'entwurf'
# Name des Laufs fuer Protokoll und Zwischenbild: zwei Laeufe mit verschiedenen Clips stoeren sich nicht
LAUF = '_'.join([EINHEIT, MODUS] + [a.replace(',', '-').replace(':', '_') for a in ARGS[2:3] if MODUS in ('sheets', 'probe', 'posen')] + (ARGS[2:4] if 'messen' in ARGS else []))
ART = harpie_arten.aus(ARGS) if EINHEIT == 'harpie_fein' else None      # Kopf der Harpie: adler (im Spiel) oder der Entwurf rabe
ART_ENDUNG = '_' + ART if ART and ART != harpie_arten.IM_SPIEL else ''
if EINHEIT == 'feenkoenigin' and (MODUS == 'menue' or 'fein' in ARGS):     # im Menue die feine Figur mit den Fluegeln des Falters, siehe fee_fein.py
    fee_fein.ART = ARGS[ARGS.index('fein') + 1] if 'fein' in ARGS else fee_fein.IM_SPIEL
    ART_ENDUNG = '_fein_' + fee_fein.ART if fee_fein.ART != fee_fein.IM_SPIEL else ''
if EINHEIT == 'feenkoenigin' and MODUS in ('sheets', 'bild', 'entwurf'):       # Sprites: der Falter vereinfacht, helle Adern im Spiel, `falter dunkel` nur als Probe
    fee_fein.ART, fee_fein.SPRITE = 'falter', ARGS[ARGS.index('falter') + 1] if 'falter' in ARGS else 'hell'
    ART_ENDUNG = '_falter_' + fee_fein.SPRITE if fee_fein.SPRITE != 'hell' else ''
LAUF += ART_ENDUNG
ORDNER_IM_SPIEL = {'krieger': 'warrior', 'techniker': 'technician', 'brave': 'brave', 'grundfigur': 'grundfigur',
                   'feuerkrieger': 'firewarrior', 'priester': 'preacher', 'werwoelfin': 'shaman_werewolf', 'lamia': 'shaman_lamia_alt'}
ORDNER_IM_SPIEL['lamia_fein'] = 'shaman_lamia'       # seit 2026-12-24 das Aussehen der Lamia im Spiel (Schlangenkopf)
ORDNER_IM_SPIEL['werwoelfin_wild'] = 'shaman_werewolf_wild'     # seit 2026-12-23 das Aussehen der Werwoelfin im Spiel
ORDNER_IM_SPIEL['harpie'] = 'shaman_harpy_alt'
ORDNER_IM_SPIEL['harpie_fein'] = 'shaman_harpy'      # seit 2026-12-23 das Aussehen der Harpie im Spiel
ORDNER_IM_SPIEL['fuchsmagierin'] = 'shaman_fox_mage'
ORDNER_IM_SPIEL['fuchsmagierin_natur'] = 'shaman_fox_mage_natural'     # seit 2026-12-23 das Aussehen der Fuchsmagierin im Spiel
ORDNER_IM_SPIEL['feenkoenigin'] = 'shaman_fairy_queen' + (ART_ENDUNG if fee_fein.SPRITE else '')
ORDNER_IM_SPIEL['drachenmaid'] = 'shaman_dragon_maid'
ORDNER_IM_SPIEL['drachenmaid_anmut'] = 'shaman_dragon_maid_graceful'     # neue Haltung und neues Material (2026-12-23)
ORDNER_IM_SPIEL['drachenmaid_natur'] = 'shaman_dragon_maid_natural'     # Extravariante nach Vorlagenbildern (2026-12-23)
ORDNER_IM_SPIEL['hirschkrieger'] = 'stag_warrior'     # Naturzweig (2026-12-29), noch nicht im Spiel
ORDNER_IM_SPIEL.update(tiere.ORDNER)      # Tiere der Welt (2026-12-21), siehe tiere.py
# je Einheit und Modus ein eigenes Protokoll, damit zwei Laeufe nebeneinander gehen
_log = open(os.path.join(BASIS, 'bau_protokoll_%s.txt' % LAUF), 'w', encoding='utf-8')


def log(*teile):
    _log.write(' '.join(str(t) for t in teile) + '\n')
    _log.flush()


def V(x, y, z):
    return Vector((x, y, z))


# =============================================================================
# Farben (sRGB, wie im Bild zu sehen) und Materialien
# =============================================================================

FARBEN = {
    'haut': '#C67E4B',
    'haar': '#5B3B26',
    'dunkel': '#1D1512',        # Augen, Brauen, Mund
    'tuch': '#E9D7A8',          # Lendenschurz
    'leder': '#7B5335',         # Guertel, Riemen, Griff
    'niete': '#8D6A45',
    'eisen': '#8B8D95',         # Helm, Brustpanzer
    'eisen_dunkel': '#63656D',  # Kamm, Hoerner, Schildrand
    'fell': '#70727A',          # Schulterfell
    'holz': '#8C7458',          # Schildflaeche
    'buckel': '#A9ADB5',        # Schildbuckel
    'klinge': '#BFC4CC',
    'schuerze': '#6B4429',      # Techniker: Lederschuerze
    'tasche': '#553623',
    'band': '#DCCDA4',          # Stirnband, helles Leinen
    'stiel': '#B08A5C',         # Hammerstiel
    'stamm': '#8C6841',         # getragenes Holz
    'schnitt': '#DDBE8E',
    'brett': '#E0BD72',         # gesaegte Bretter: helles, gelbliches Holz (Flaechen)
    'brett_kante': '#C9A05A',   # Laengskanten der Bretter
    'brett_hirn': '#B08547',    # Hirnholz an den Enden
    'fleisch': '#A5402E',       # Jagdbeute: Keule, Fettrand am Anschnitt, Knochen
    'fett': '#D99A84',
    'knochen': '#E6E2DA',
    'horn': '#D6CDB0',          # Feuerkrieger: Hoerner (nicht zu nah am Tuch, sonst faerbt die Maske sie mit)
    'glut_rand': '#E9471C',     # Flammen: aussen, Mitte, Kern. Ohne Lichtstufen und ohne Linien gerendert
    'glut': '#FB8E22',
    'glut_kern': '#FFD84A',
    'robe': '#8C8E96',          # Priester: Wickelrobe
    'robe_rand': '#74767F',     # Kragenband
    'schaerpe': '#6C6E77',      # Schaerpe, Quaste
    'buch': '#7E2F2F',
    'buch_dunkel': '#5E2222',   # Ruecken, Kanten
    'seiten': '#E6E0D0',
    'pelz': '#A4A9B4',          # Werwoelfin: silbergraues Fell
    'pelz_hell': '#E2E5EA',     # Kehle, Brust, Bauch, Haende, Pfoten, Rutenspitze
    'pelz_dunkel': '#787D8A',   # Aalstrich, Ohrspitzen
    'ohr_innen': '#B9959B',
    'auge': '#E9A31D',          # bernsteinfarben
    'glanz': '#FFFFFF',         # Lichtpunkt im Auge, Fangzaehne
    'nase': '#26232B',
    'kralle': '#3A3640',
    'gold': '#C9983A',          # Marke am Halsband
    'haut_hell': '#E6B08A',     # Lamia: Haut
    'ohr_haut': '#C98B74',      # Innenohr
    'schuppe': '#B3282D',       # roter Schuppenschwanz
    'schuppe_dunkel': '#8C1C25',  # Rautenmuster der Schuppen
    'bauch': '#F2A7B4',         # rosa Unterseite
    'bauch_dunkel': '#DD8799',  # Querlinien der Bauchschilde
}
FARBEN.update(wolf_wild.FARBEN)     # wilde Werwoelfin: ihre Farben (ww_...) stehen in wolf_wild.py
FARBEN.update(harpie.FARBEN)    # Harpie: ihre Farben (hp_...) stehen in harpie.py
FARBEN.update(fuchs.FARBEN)     # Fuchsmagierin: ihre Farben (fx_...) stehen in fuchs.py
FARBEN.update(fuchs_natur.FARBEN)     # natuerliche Fuchsmagierin: ihre Farben (fn_...) stehen in fuchs_natur.py
FARBEN.update(fee.FARBEN)       # Feenkoenigin: ihre Farben (fk_...) stehen in fee.py
FARBEN.update(harpie_fein.FARBEN)
FARBEN.update(lamia_fein.FARBEN)      # Lamia im Kampagnenmenue: lf_..., siehe lamia_fein.py
FARBEN.update(echse_natur.FARBEN)     # natuerliche Drachenmaid: ihre Farben (en_...) stehen in echse_natur.py
FARBEN.update(echse.FARBEN)     # Drachenmaid: ihre Farben (dm_...) stehen in echse.py
FARBEN.update(hirschkrieger.FARBEN)   # Hirschkrieger: hk_..., siehe hirschkrieger.py
FARBEN.update(tiere.FARBEN)     # Tiere: Hirsch (rh_...) und Affe (af_...), siehe tiere.py
GLUT = ('glut_rand', 'glut', 'glut_kern')
GLUT_KONTUR = (0.62, 0.16, 0.05)   # Aussenlinie um Flammen statt der dunklen Kontur
STAMMESFARBE = 'tuch'           # dieses Material nimmt im Spiel die Stammesfarbe an (Maske weiss)
TUCH_HELL = 0.93                # im Farbsheet ist es fast weiss; das Spiel multipliziert die Farbe darauf
PELZ = ('pelz_dunkel', 'pelz', 'pelz_hell')     # Felltoene einer Haut: zwischen ihnen zieht der Renderer keine Linie
# Lamia: das Muster der Schuppen und der Bauchschilde ist Zeichnung, keine Kante
OHNE_GRENZEN = {'werwoelfin': (PELZ,), 'lamia': (('schuppe_dunkel', 'schuppe'), ('bauch_dunkel', 'bauch'))}
OHNE_GRENZEN['harpie'] = harpie.OHNE_GRENZEN     # Harpie: Federn eines Tons, siehe harpie.py
OHNE_GRENZEN['fuchsmagierin'] = fuchs.OHNE_GRENZEN   # Fuchsmagierin: ihre Felltoene, siehe fuchs.py
OHNE_GRENZEN['feenkoenigin'] = fee.OHNE_GRENZEN     # Feenkoenigin: Adern auf den Fluegeln, siehe fee.py
OHNE_GRENZEN['drachenmaid'] = echse.OHNE_GRENZEN    # Drachenmaid: Schuppentoene, siehe echse.py
OHNE_GRENZEN.update(tiere.OHNE_GRENZEN)             # Tiere: Felltoene, siehe tiere.py


def _linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def farbe(name):
    h = FARBEN[name].lstrip('#')
    return tuple(_linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4))


def farbe_hex(h):
    """'#RRGGBB' als sRGB 0..1."""
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


SPIELERFARBE_MENUE = '#3F6FE0'      # wie menue.SPIELERFARBE


def eingang(knoten, *namen):
    for n in namen:
        if n in knoten.inputs:
            return knoten.inputs[n]
    return None


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    rgb = farbe(name)
    m.diffuse_color = (*rgb, 1.0)
    m.use_backface_culling = False
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    eingang(bsdf, 'Base Color').default_value = (*rgb, 1.0)
    eingang(bsdf, 'Roughness').default_value = 1.0
    eingang(bsdf, 'Metallic').default_value = 0.0
    spec = eingang(bsdf, 'Specular IOR Level', 'Specular')
    if spec is not None:
        spec.default_value = 0.0
    return m


# =============================================================================
# Geometrie-Baukasten
# =============================================================================

def _hoch(c, e):
    return math.copysign(abs(c) ** (2.0 / e), c)


def ring(c, u, v, ru, rv, seg=20, exp=2.0):
    """Punkte einer (Super-)Ellipse um c in der Ebene u, v."""
    pts = []
    for j in range(seg):
        a = 2 * math.pi * j / seg
        pts.append(c + u * (ru * _hoch(math.cos(a), exp)) + v * (rv * _hoch(math.sin(a), exp)))
    return pts


def loft(bm, ringe, deckel=(True, True), mat=0):
    """Verbindet Ringe gleicher Punktzahl zu einem Schlauch."""
    vr = [[bm.verts.new(p) for p in r] for r in ringe]
    n = len(ringe[0])
    neu = []
    for i in range(len(vr) - 1):
        for j in range(n):
            neu.append(bm.faces.new((vr[i][j], vr[i][(j + 1) % n], vr[i + 1][(j + 1) % n], vr[i + 1][j])))
    if deckel[0]:
        neu.append(bm.faces.new(list(reversed(vr[0]))))
    if deckel[1]:
        neu.append(bm.faces.new(vr[-1]))
    for f in neu:
        f.material_index = mat
        f.smooth = True
    return neu


def glied(bm, pkte, radien, ref, seg=16, exp=2.0, deckel=(True, True), mat=0):
    """Schlauch entlang pkte; radien = (ru, rv) je Punkt, rv liegt in Richtung ref."""
    ringe = []
    n = len(pkte)
    for i, p in enumerate(pkte):
        t = (pkte[min(i + 1, n - 1)] - pkte[max(i - 1, 0)]).normalized()
        v = (ref - t * ref.dot(t)).normalized()
        u = v.cross(t)
        ringe.append(ring(p, u, v, radien[i][0], radien[i][1], seg, exp))
    return loft(bm, ringe, deckel, mat)


def kugel(bm, mitte, radien, dreh=None, seg=16, mat=0):
    m = Matrix.Translation(mitte)
    if dreh is not None:
        m = m @ dreh.to_4x4()
    m = m @ Matrix.Diagonal((radien[0], radien[1], radien[2], 1.0))
    vorher = set(bm.faces)
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=1.0, matrix=m)
    for f in bm.faces:
        if f not in vorher:
            f.material_index = mat
            f.smooth = True


def quader(bm, mitte, groesse, dreh=None, mat=0):
    m = Matrix.Translation(mitte)
    if dreh is not None:
        m = m @ dreh.to_4x4()
    m = m @ Matrix.Diagonal((groesse[0], groesse[1], groesse[2], 1.0))
    vorher = set(bm.faces)
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    for f in bm.faces:
        if f not in vorher:
            f.material_index = mat


def schale(bm, n_phi, n_z, pkt, behalten, mat=0):
    """Gitter ueber (Zeile i, Spalte j), um die Figur geschlossen. pkt(i, j) -> Vector,
    behalten(i, j) -> bool fuer die Zelle zwischen Zeile i und i + 1."""
    vs = {}

    def v(i, j):
        k = (i, j % n_phi)
        if k not in vs:
            vs[k] = bm.verts.new(pkt(k[0], k[1]))
        return vs[k]

    for i in range(n_z - 1):
        for j in range(n_phi):
            if behalten(i, j):
                f = bm.faces.new((v(i, j), v(i, j + 1), v(i + 1, j + 1), v(i + 1, j)))
                f.material_index = mat
                f.smooth = True


def rand_glaetten(bm, runden=4, nur=None):
    """Rundet die Treppenstufen ausgeschnittener Raender: jeder Randpunkt rueckt zwischen seine
    beiden Nachbarn am Rand. nur(co) -> bool begrenzt, welche Punkte sich bewegen."""
    for _ in range(runden):
        neu = {}
        for v in bm.verts:
            if nur is not None and not nur(v.co):
                continue
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                neu[v] = v.co * 0.5 + (nb[0].co + nb[1].co) * 0.25
        for v, co in neu.items():
            v.co = co


def objekt(name, bm, mats, glatt=True, scharf=None, innen=None):
    """innen: Punkt im Inneren einer offenen Schale; ihre Flaechen zeigen dann von ihm weg."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if innen is not None:
        bm.normal_update()
        if sum(f.normal.dot(f.calc_center_median() - innen) * f.calc_area() for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for n in mats:
        me.materials.append(material(n))
    if not glatt:
        me.polygons.foreach_set('use_smooth', [False] * len(me.polygons))
    elif scharf is not None:
        try:
            me.set_sharp_from_angle(angle=math.radians(scharf))
        except Exception as fehler:
            log('  set_sharp_from_angle fehlt:', fehler)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def anwenden(ob):
    """Wendet alle Modifikatoren an (ohne Operatoren)."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    neu = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    alt = ob.data
    ob.modifiers.clear()
    ob.data = neu
    bpy.data.meshes.remove(alt)
    return ob


def dicke(ob, d, nach_aussen=True, gleich=True):
    """gleich=False fuer Schalen mit geglaetteten Raendern: gleichmaessige Wandstaerke
    zieht dort an spitzen Winkeln Stacheln."""
    m = ob.modifiers.new('dicke', 'SOLIDIFY')
    m.thickness = d
    m.offset = 1.0 if nach_aussen else -1.0
    m.use_even_offset = gleich
    return anwenden(ob)


def tabelle(tab, z):
    """Lineare Interpolation in einer Tabelle [(z, a, b, ...)], z aufsteigend."""
    if z <= tab[0][0]:
        return tab[0][1:]
    for a, b in zip(tab, tab[1:]):
        if z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[k] + (b[k] - a[k]) * t for k in range(1, len(a)))
    return tab[-1][1:]


def stufe(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# =============================================================================
# Der Koerper (Ruhehaltung: A-Pose, Arme 45 Grad abgespreizt)
# =============================================================================

GROESSE = 1.75
# Rumpf: (z, halbe Breite, halbe Tiefe, Mitte y)
RUMPF = [
    (0.800, 0.060, 0.060, 0.008),
    (0.840, 0.118, 0.088, 0.010),
    (0.890, 0.148, 0.102, 0.012),
    (0.950, 0.150, 0.102, 0.010),
    (1.010, 0.136, 0.094, 0.004),
    (1.070, 0.124, 0.086, 0.000),
    (1.140, 0.132, 0.090, -0.004),
    (1.210, 0.150, 0.100, -0.008),
    (1.280, 0.162, 0.110, -0.010),
    (1.340, 0.162, 0.106, -0.006),
    (1.390, 0.150, 0.094, 0.000),
    (1.425, 0.112, 0.076, 0.006),
    (1.450, 0.066, 0.062, 0.010),
]
RUMPF_EXP = 2.3
# Kopf: (z, halbe Breite, halbe Tiefe, Mitte y)
KOPF = [
    (1.508, 0.020, 0.022, -0.044),
    (1.520, 0.044, 0.050, -0.030),
    (1.545, 0.064, 0.076, -0.013),
    (1.580, 0.077, 0.092, -0.005),
    (1.620, 0.084, 0.100, 0.000),
    (1.660, 0.088, 0.104, 0.002),
    (1.700, 0.086, 0.102, 0.004),
    (1.730, 0.071, 0.087, 0.006),
    (1.746, 0.042, 0.054, 0.006),
]
KOPF_MASS = 1.15                         # Kopf etwas groesser als natuerlich (Comic, lesbar im Sprite)
KOPF_FUSS = Vector((0.0, 0.004, 1.500))
ARM_WINKEL = math.radians(45)
SCHULTER = V(0.172, 0.004, 1.392)        # linke Seite; rechts gespiegelt
OBERARM, UNTERARM = 0.285, 0.255
HUEFTE = V(0.086, 0.008, 0.905)
KNIE = V(0.096, -0.004, 0.490)
KNOECHEL = V(0.112, 0.014, 0.072)
FUSS_AUSSEN = math.radians(12)        # Zehen nach aussen


def kopf_s(p):
    """Vergroessert einen Punkt der Kopfgegend um den Halsansatz."""
    return KOPF_FUSS + (p - KOPF_FUSS) * KOPF_MASS


def sp(v, s):
    """Spiegelt fuer die rechte Seite (s = -1)."""
    return V(v.x * s, v.y, v.z)


def arm_punkte(s):
    d = V(math.cos(ARM_WINKEL) * s, 0.0, -math.sin(ARM_WINKEL))
    schulter = sp(SCHULTER, s)
    ellbogen = schulter + d * OBERARM
    f = (d + V(0, -0.10, 0)).normalized()       # Unterarm leicht nach vorn
    hand = ellbogen + f * UNTERARM
    return schulter, ellbogen, hand, d, f


def rumpf_punkt(phi, z, plus=0.0):
    rx, ry, cy = tabelle(RUMPF, z)
    return V((rx + plus) * _hoch(math.cos(phi), RUMPF_EXP), cy + (ry + plus) * _hoch(math.sin(phi), RUMPF_EXP), z)


def rumpf_bei(x, z, plus=0.0, vorn=True):
    """Punkt der Rumpfoberflaeche bei gegebenem x, vorn oder hinten."""
    rx = tabelle(RUMPF, z)[0] + plus
    c = max(-1.0, min(1.0, x / rx))
    phi = math.acos(math.copysign(abs(c) ** (RUMPF_EXP / 2.0), c))
    return rumpf_punkt(-phi if vorn else phi, z, plus)


def koerper_bauen():
    bm = bmesh.new()
    X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
    # Rumpf
    loft(bm, [ring(V(0, cy, z), X, Y, rx, ry, 28, RUMPF_EXP) for z, rx, ry, cy in RUMPF])
    # Hals und Kopf
    KM = KOPF_MASS
    loft(bm, [ring(V(0, cy, z), X, Y, r, r * 1.05, 16) for z, r, cy in
              ((1.42, 0.064, 0.012), (1.47, 0.058, 0.010), (1.56, 0.056, 0.004))])
    loft(bm, [ring(kopf_s(V(0, cy, z)), X, Y, rx * KM, ry * KM, 24) for z, rx, ry, cy in KOPF])
    kugel(bm, kopf_s(V(0, -0.097, 1.612)), (0.015 * KM, 0.018 * KM, 0.027 * KM),
          Matrix.Rotation(math.radians(-18), 3, 'X'))                                                   # Nase
    for s in (1, -1):
        kugel(bm, kopf_s(V(0.087 * s, 0.014, 1.622)), (0.011 * KM, 0.020 * KM, 0.030 * KM))            # Ohr
        # Brust, Gesaess
        kugel(bm, V(0.074 * s, -0.084, 1.298), (0.076, 0.036, 0.054))
        kugel(bm, V(0.066 * s, 0.062, 0.905), (0.076, 0.072, 0.086))
        # Arm
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        kugel(bm, schulter + V(-0.004 * s, 0, -0.002), (0.060, 0.058, 0.060))
        glied(bm,
              [schulter - d * 0.03, schulter + d * 0.06, schulter + d * 0.14, schulter + d * 0.22, ellbogen,
               ellbogen + f * 0.06, ellbogen + f * 0.13, hand - f * 0.04, hand + f * 0.01],
              [(0.050, 0.052), (0.057, 0.059), (0.056, 0.059), (0.048, 0.050), (0.044, 0.045),
               (0.049, 0.051), (0.046, 0.047), (0.034, 0.031), (0.032, 0.027)], Y)
        # Hand: lockere Faust. Handflaeche zum Koerper, Daumen vorn.
        n = f.cross(V(0, -1, 0)).normalized() * s            # Handruecken nach aussen
        vorn = n.cross(f).normalized() * s
        dreh = Matrix((vorn, n, f)).transposed()             # Spalten: Breite, Dicke, Laenge
        kugel(bm, hand + f * 0.056, (0.047, 0.033, 0.054), dreh)
        kugel(bm, hand + f * 0.052 + vorn * 0.036 + n * 0.012, (0.018, 0.018, 0.034), dreh)   # Daumen
        # Bein
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(KNOECHEL, s)

        def bein(t, dy=0.0):
            a, b = (hu, kn) if t <= 1.0 else (kn, kc)
            k = t if t <= 1.0 else t - 1.0
            return a.lerp(b, k) + V(0, dy, 0)
        glied(bm,
              [bein(-0.02), bein(0.25), bein(0.55), bein(0.83), bein(1.0, -0.004), bein(1.17, 0.006),
               bein(1.34, 0.016), bein(1.64, 0.010), bein(1.88), bein(2.0), bein(2.10)],
              [(0.082, 0.092), (0.083, 0.094), (0.076, 0.084), (0.062, 0.067), (0.055, 0.059), (0.052, 0.059),
               (0.059, 0.069), (0.047, 0.053), (0.036, 0.040), (0.036, 0.042), (0.035, 0.042)], Y)
        kugel(bm, kn + V(0, -0.046, 0.004), (0.034, 0.022, 0.040))          # Kniescheibe
        # Fuss: Schlauch von der Ferse zu den Zehen, etwas nach aussen gedreht
        dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
        ringe = []
        for y, rx, rz, cz in ((0.062, 0.028, 0.026, 0.026), (0.036, 0.039, 0.039, 0.039), (-0.020, 0.043, 0.042, 0.042),
                              (-0.080, 0.049, 0.030, 0.030), (-0.130, 0.056, 0.022, 0.022),
                              (-0.178, 0.053, 0.017, 0.017), (-0.204, 0.038, 0.013, 0.013)):
            # Querschnitt: oben rund, unten flach, damit die Sohle ganz aufliegt
            pkte = []
            for j in range(16):
                a = 2 * math.pi * j / 16
                hoch = math.sin(a)
                pkte.append(V(kc.x, kc.y, 0) + dr @ V(rx * _hoch(math.cos(a), 2.6), y,
                                                      cz + rz * (_hoch(hoch, 2.2) if hoch > 0 else _hoch(hoch, 7.0))))
            ringe.append(pkte)
        loft(bm, ringe)
    roh = objekt('Koerper', bm, ['haut'])
    m = roh.modifiers.new('netz', 'REMESH')
    m.mode = 'VOXEL'
    m.voxel_size = 0.006
    m.use_smooth_shade = True
    g = roh.modifiers.new('glatt', 'SMOOTH')
    g.factor = 0.7
    g.iterations = 16
    a = roh.modifiers.new('auf', 'DISPLACE')      # gleicht das Schrumpfen beim Glaetten aus
    a.strength = 0.003
    a.mid_level = 0.0
    anwenden(roh)
    roh.data.materials.clear()
    roh.data.materials.append(material('haut'))
    roh.data.polygons.foreach_set('use_smooth', [True] * len(roh.data.polygons))
    log('  Koerper: %d Punkte, %d Flaechen' % (len(roh.data.vertices), len(roh.data.polygons)))
    return roh


# =============================================================================
# Skelett
# =============================================================================

def skelett_bauen():
    """Knochen: (Name, Elternknochen, Kopf, Ende). Namen englisch wie im Spielcode ueblich."""
    k = [
        ('hips', None, V(0, 0.008, 0.930), V(0, 0.004, 1.060)),
        ('spine', 'hips', V(0, 0.004, 1.060), V(0, -0.002, 1.220)),
        ('chest', 'spine', V(0, -0.002, 1.220), V(0, 0.006, 1.430)),
        ('neck', 'chest', V(0, 0.008, 1.440), V(0, 0.004, 1.530)),
        ('head', 'neck', V(0, 0.004, 1.530), kopf_s(V(0, 0.004, 1.750))),
        ('flap_front', 'hips', V(0, -0.100, 0.950), V(0, -0.108, 0.630)),
        ('flap_back', 'hips', V(0, 0.140, 0.950), V(0, 0.158, 0.650)),
    ]
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        hu, kn, kc = sp(HUEFTE, s), sp(KNIE, s), sp(KNOECHEL, s)
        dr = Matrix.Rotation(FUSS_AUSSEN * s, 3, 'Z')
        ballen = V(kc.x, kc.y, 0) + dr @ V(0, -0.125, 0.020)
        spitze = V(kc.x, kc.y, 0) + dr @ V(0, -0.195, 0.014)
        k += [
            ('shoulder' + e, 'chest', V(0.030 * s, 0.004, 1.400), schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * 0.095),
            ('thigh' + e, 'hips', hu, kn),
            ('shin' + e, 'thigh' + e, kn, kc),
            ('foot' + e, 'shin' + e, kc, ballen),
            ('toe' + e, 'foot' + e, ballen, spitze),
        ]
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
            b.use_connect = (arm.edit_bones[eltern].tail - kopf).length < 1e-5
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


def haut_binden(koerper, skelett):
    """Gewichte des Koerpers aus Blender (Bone Heat); die Schurzknochen bleiben draussen."""
    for n in ('flap_front', 'flap_back'):
        skelett.data.bones[n].use_deform = False
    bpy.ops.object.select_all(action='DESELECT')
    koerper.select_set(True)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for n in ('flap_front', 'flap_back'):
        skelett.data.bones[n].use_deform = True
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    log('  Gewichte: %d Gruppen, %d Punkte ohne Gewicht' % (len(koerper.vertex_groups), leer))
    if leer:
        raise RuntimeError('Bone Heat hat %d Punkte ohne Gewicht gelassen' % leer)


def starr(ob, skelett, knochen):
    """Haengt ein ganzes Objekt an einen Knochen (Gewicht 1)."""
    g = ob.vertex_groups.new(name=knochen)
    g.add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')
    _binden(ob, skelett)


def _binden(ob, skelett):
    ob.parent = skelett
    m = ob.modifiers.new('Skelett', 'ARMATURE')
    m.object = skelett


class Haut:
    """Gewichte vom Koerper auf Kleidung uebertragen (naechste Punkte, nach Abstand gemittelt)."""

    def __init__(self, koerper):
        self.ob = koerper
        self.namen = [g.name for g in koerper.vertex_groups]
        self.kd = KDTree(len(koerper.data.vertices))
        for v in koerper.data.vertices:
            self.kd.insert(v.co, v.index)
        self.kd.balance()
        dg = bpy.context.evaluated_depsgraph_get()
        self.bvh = BVHTree.FromObject(koerper, dg)

    def gewichte(self, ob, skelett, erlaubt=None, fest=None, k=6):
        """erlaubt: nur diese Knochen (neu normiert). fest(v) -> {knochen: gewicht} oder None."""
        gruppen = {}
        for v in ob.data.vertices:
            w = fest(v.co) if fest else None
            if w is None:
                w = {}
                for co, idx, dist in self.kd.find_n(v.co, k):
                    f = 1.0 / (dist + 1e-4)
                    for g in self.ob.data.vertices[idx].groups:
                        n = self.namen[g.group]
                        if erlaubt is None or n in erlaubt:
                            w[n] = w.get(n, 0.0) + g.weight * f
                if sum(w.values()) <= 0.0:          # auch: Gruppen da, aber alle mit Gewicht 0
                    w = {(erlaubt or ['chest'])[0]: 1.0}
            summe = sum(w.values())
            for n, x in w.items():
                if x / summe < 0.01:
                    continue
                if n not in gruppen:
                    gruppen[n] = ob.vertex_groups.new(name=n)
                gruppen[n].add([v.index], x / summe, 'REPLACE')
        _binden(ob, skelett)

    def rumpf(self, phi, z, plus=0.0):
        """Wie rumpf_punkt, aber auf der wirklichen Koerperoberflaeche (Brust, Gesaess). An den
        Schultern, wo der Strahl in den Arm laeuft, bleibt es bei der Tabelle."""
        p0 = rumpf_punkt(phi, z)
        c = V(0, tabelle(RUMPF, z)[2], z)
        r0 = (p0 - c).length
        richtung = (p0 - c) / r0
        ort, _, _, dist = self.bvh.ray_cast(c, richtung)
        grenze = 0.040 if z < 1.33 else 0.010
        r = r0 if ort is None else min(max(dist, r0 - 0.020), r0 + grenze)
        return c + richtung * (r + plus)

    def rumpf_bei(self, x, z, plus=0.0, vorn=True):
        rx = tabelle(RUMPF, z)[0]
        c = max(-1.0, min(1.0, x / rx))
        phi = math.acos(math.copysign(abs(c) ** (RUMPF_EXP / 2.0), c))
        return self.rumpf(-phi if vorn else phi, z, plus)

    def treffer(self, von, richtung):
        """Schnitt eines Strahls mit der Koerperoberflaeche (Ruhehaltung)."""
        ort, normale, _, _ = self.bvh.ray_cast(von, richtung)
        return ort, normale


# =============================================================================
# Gemeinsame Teile: Gesicht, Haar, Lendenschurz
# =============================================================================

def kopf_punkt(psi, z, plus=0.0):
    """Punkt auf der Kopfform; psi = 0 vorn, pi/2 links, pi hinten."""
    rx, ry, cy = tabelle(KOPF, z)
    return kopf_s(V((rx + plus) * math.sin(psi), cy - (ry + plus) * math.cos(psi), z))


def haar_punkt(psi, z, plus=0.0):
    """Wie kopf_punkt, folgt unter den Ohren aber nicht dem Kinn, sondern faellt in den Nacken."""
    rx, ry, cy = tabelle(KOPF, max(z, 1.600))
    eng = 1.0 - 0.20 * stufe(1.600, 1.490, z)
    return kopf_s(V((rx * eng + plus) * math.sin(psi), cy - (ry * eng + plus) * math.cos(psi), z))


def von_vorn(x, z):
    p = kopf_s(V(x, 0, z))
    return V(p.x, -0.6, p.z)


def gesicht_bauen(haut, skelett):
    bm = bmesh.new()
    for s in (1, -1):
        ort, _ = haut.treffer(von_vorn(0.034 * s, 1.642), V(0, 1, 0))
        kugel(bm, ort + V(0, 0.003, 0), (0.010, 0.006, 0.0145), seg=10)
        ort, _ = haut.treffer(von_vorn(0.036 * s, 1.669), V(0, 1, 0))
        quader(bm, ort + V(0, 0.001, 0), (0.039, 0.008, 0.008), Matrix.Rotation(math.radians(-9 * s), 3, 'Y'))
    ort, _ = haut.treffer(von_vorn(0, 1.562), V(0, 1, 0))
    kugel(bm, ort + V(0, 0.002, 0), (0.024, 0.005, 0.004), seg=10)
    ob = objekt('Gesicht', bm, ['dunkel'])
    starr(ob, skelett, 'head')
    bm = bmesh.new()
    ort, _ = haut.treffer(V(0, -0.6, 1.035), V(0, 1, 0))
    kugel(bm, ort + V(0, 0.003, 0), (0.005, 0.005, 0.011), seg=8)
    nabel = objekt('Nabel', bm, ['dunkel'])
    haut.gewichte(nabel, skelett, erlaubt=['hips', 'spine'])
    return [ob, nabel]


def haar_bauen(skelett, unter_helm):
    """Zotteliges Haar als Schale um den Schaedel, unten ausgefranst. Unter einem Helm liegt
    es oben eng an und wird erst unter dem Helmrand voller."""
    n_phi, zs = 40, [1.488 + 0.262 * i / 22 for i in range(23)]
    oben = 0.007 if unter_helm else 0.016

    def unterkante(psi):
        a = abs(psi)
        if a < 0.95:
            return 1.700                       # Stirn
        if a < 1.30:
            return 1.700 - 0.110 * stufe(0.95, 1.30, a)     # Schlaefe, vor dem Ohr
        return 1.590 - 0.090 * stufe(1.30, 2.10, a)         # hinter dem Ohr bis in den Nacken

    def psi_von(j):
        return (2 * math.pi * j / n_phi + math.pi) % (2 * math.pi) - math.pi

    def pkt(i, j):
        psi = psi_von(j)
        z = zs[i]
        kante = unterkante(psi) - (0.022 if j % 2 else 0.0)       # Zacken
        z = max(z, kante)
        fuelle = oben + 0.016 * (1.0 - stufe(1.530, 1.585, z)) * (1.0 if abs(psi) > 1.2 else 0.3)
        if z >= 1.746:
            # ueber der Kopftabelle: Kuppe schliessen
            t = (z - 1.746) / (zs[-1] - 1.746 + 1e-6)
            rx, ry, cy = tabelle(KOPF, 1.746)
            k = math.sqrt(max(0.0, 1.0 - t * t))
            return kopf_s(V((rx * k + fuelle * k) * math.sin(psi), cy - (ry * k + fuelle * k) * math.cos(psi),
                            1.746 + (0.004 + fuelle) * t))
        return haar_punkt(psi, z, fuelle)

    def behalten(i, j):
        psi = (psi_von(j) + psi_von(j + 1)) / 2 if j + 1 < n_phi else psi_von(j)
        return zs[i + 1] > unterkante(psi) - 0.022 + 1e-4

    bm = bmesh.new()
    schale(bm, n_phi, len(zs), pkt, behalten)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    ob = objekt('Haar', bm, ['haar'], innen=V(0, 0, 1.64))
    dicke(ob, 0.010, nach_aussen=False)
    starr(ob, skelett, 'head')
    return ob


GUERTEL_Z = (0.948, 0.986)


def schurz_bauen(haut, skelett):
    """Lendenschurz: Lederguertel, vorn und hinten ein spitzer Lappen. Bei allen Einheiten gleich."""
    # Guertel
    n = 40
    bm = bmesh.new()
    schale(bm, n, 2, lambda i, j: haut.rumpf(2 * math.pi * j / n, GUERTEL_Z[i], 0.006), lambda i, j: True)
    guertel = objekt('Guertel', bm, ['leder'], innen=V(0, 0, 0.96))
    dicke(guertel, 0.008)
    haut.gewichte(guertel, skelett, erlaubt=['hips', 'spine'])
    # Lappen
    lappen = []
    for name, knochen, vorn, laenge in (('Schurz_vorn', 'flap_front', True, 0.355), ('Schurz_hinten', 'flap_back', False, 0.315)):
        bm = bmesh.new()
        breite, spalten, zeilen = 0.190, 8, 12
        z_oben = GUERTEL_Z[1] - 0.004
        pkte = {}
        for i in range(zeilen + 1):
            for j in range(spalten + 1):
                u = j / spalten * 2 - 1                       # -1 .. 1 quer
                t = i / zeilen
                spitz = laenge * (1.0 - 0.24 * abs(u))        # unten spitz
                z = z_oben - spitz * t
                x = u * breite / 2 * (1.0 - 0.10 * t)
                am_koerper = haut.rumpf_bei(x, max(z, 0.90), 0.003, vorn)
                y_frei = (-0.106 if vorn else 0.158)
                k = stufe(0.955, 0.900, z)
                y = am_koerper.y * (1 - k) + y_frei * k
                if vorn:
                    y += 0.010 * (u * u) * k               # leichte Woelbung quer
                pkte[i, j] = bm.verts.new(V(x, y, z))
        for i in range(zeilen):
            for j in range(spalten):
                bm.faces.new((pkte[i, j], pkte[i, j + 1], pkte[i + 1, j + 1], pkte[i + 1, j])).smooth = True
        ob = objekt(name, bm, ['tuch'], innen=V(0, 0.01, 0.8))
        dicke(ob, 0.006)

        def fest(co, knochen=knochen):
            k = stufe(0.960, 0.880, co.z)
            return {'hips': 1.0 - k, knochen: k} if k > 0 else {'hips': 1.0}
        haut.gewichte(ob, skelett, fest=fest)
        lappen.append(ob)
    return [guertel] + lappen


# =============================================================================
# Krieger: Helm, Brustpanzer mit Schulterfell und Riemen, Schild, Schwert
# =============================================================================

HELM_A, HELM_B, HELM_CY = 0.101, 0.124, -0.002      # Halbachsen der Helmschale innen


def helm_punkt(psi, z, plus=0.0):
    z_kuppel, z_top = 1.690, 1.790
    if z <= z_kuppel:
        k = 1.0
    else:
        k = math.sqrt(max(0.0, 1.0 - ((z - z_kuppel) / (z_top - z_kuppel)) ** 2))
    a, b = (HELM_A + plus) * k, (HELM_B + plus) * k
    return kopf_s(V(a * math.sin(psi), HELM_CY - b * math.cos(psi), z + plus * (1 - k)))


def helm_bauen(skelett):
    n_phi = 112
    zs = [1.520 + 0.170 * i / 34 for i in range(35)] + [1.690 + 0.100 * math.sin(math.pi / 2 * i / 12) for i in range(1, 13)]

    def psi_von(j):
        return (2 * math.pi * (j + 0.0) / n_phi + math.pi) % (2 * math.pi) - math.pi

    def unterkante(a):
        # Wangenklappen vorn tief, hinten kuerzer (das Haar schaut heraus)
        return 1.528 + 0.050 * stufe(1.35, 2.0, a)

    def behalten(i, j):
        a = abs(psi_von(j) + math.pi / n_phi)
        z = (zs[i] + zs[i + 1]) / 2
        if z < unterkante(a):
            return False
        if 0.11 < a < 0.80 and 1.618 < z < 1.662:         # Sehschlitze
            return False
        if z < 1.598 and a < 0.34 + (1.598 - z) * 1.6:    # Mund und Kinn frei, nach unten weiter
            return False
        return True

    bm = bmesh.new()
    schale(bm, n_phi, len(zs), lambda i, j: helm_punkt(psi_von(j), zs[i]), behalten)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    rand_glaetten(bm, 3)
    helm = objekt('Helm', bm, ['eisen'], innen=V(0, 0, 1.65))
    dicke(helm, 0.008, gleich=False)

    bm = bmesh.new()
    # Kamm von der Stirn ueber den Scheitel in den Nacken
    pfad, rad = [], []
    for i in range(25):
        t = i / 24
        if t < 0.5:
            w = t / 0.5
            z = 1.655 + (1.790 - 1.655) * math.sin(w * math.pi / 2)
            p = helm_punkt(0.0, z, 0.008) if z < 1.789 else kopf_s(V(0, HELM_CY, 1.798))
        else:
            w = (1.0 - t) / 0.5
            z = 1.585 + (1.790 - 1.585) * math.sin(w * math.pi / 2)
            p = helm_punkt(math.pi, z, 0.008) if z < 1.789 else kopf_s(V(0, HELM_CY, 1.798))
        pfad.append(p)
        rad.append((0.011, 0.007))
    glied(bm, pfad, rad, V(0, 0, 1), seg=8, exp=3.0)
    # Stirnband ueber den Sehschlitzen
    band = [helm_punkt(-1.45 + 2.90 * i / 20, 1.668, 0.008) for i in range(21)]
    glied(bm, band, [(0.004, 0.009)] * len(band), V(0, 0, 1), seg=8, exp=3.0)
    for s in (1, -1):
        # Hoerner
        fuss = helm_punkt(1.25 * s, 1.752, 0.004)
        richtung = V(0.42 * s, 0.0, 0.91).normalized()
        glied(bm, [fuss - richtung * 0.01, fuss + richtung * 0.022, fuss + richtung * 0.058],
              [(0.017, 0.017), (0.011, 0.011), (0.0015, 0.0015)], V(0, 1, 0), seg=10)
        # Niete an der Schlaefe
        kugel(bm, helm_punkt(1.02 * s, 1.640, 0.008), (0.009, 0.009, 0.009), seg=10)
    kamm = objekt('Helm_Kamm', bm, ['eisen_dunkel'])
    for ob in (helm, kamm):
        starr(ob, skelett, 'head')
    return [helm, kamm]


PANZER_PLUS = 0.011
PANZER_Z = (1.128, 1.446)


def panzer_bauen(haut, skelett):
    """Brustpanzer: aermelloses Leibchen bis ueber den Nabel, unten gezackt."""
    n_phi, n_z = 96, 48
    zs = [PANZER_Z[0] + (PANZER_Z[1] - PANZER_Z[0]) * i / (n_z - 1) for i in range(n_z)]

    def phi_von(j):
        return 2 * math.pi * j / n_phi

    def pkt(i, j):
        z = zs[i]
        if i == 0:
            z += (-0.028, -0.014, 0.002, 0.014, 0.002, -0.014)[j % 6]        # Zacken
        return haut.rumpf(phi_von(j), z, PANZER_PLUS)

    def behalten(i, j):
        p = rumpf_punkt(phi_von(j + 0.5), (zs[i] + zs[i + 1]) / 2, PANZER_PLUS)
        vorn = p.y < 0
        # Armloch
        if (V(abs(p.x), 0, p.z) - V(SCHULTER.x + 0.012, 0, SCHULTER.z - 0.012)).length < 0.074:
            return False
        # Halsausschnitt: vorn tiefer
        if (V(p.x, 0, p.z) - V(0, 0, 1.475)).length < (0.092 if vorn else 0.074):
            return False
        return True

    bm = bmesh.new()
    schale(bm, n_phi, n_z, pkt, behalten)
    rand_glaetten(bm, 3, nur=lambda co: co.z > PANZER_Z[0] + 0.020)
    panzer = objekt('Panzer', bm, ['eisen'], innen=V(0, 0, 1.3))
    dicke(panzer, 0.009, gleich=False)
    haut.gewichte(panzer, skelett, erlaubt=['hips', 'spine', 'chest'])

    # Riemen: von der linken Schulter zur rechten Seite. Ausschnitt einer Rumpfschale
    # zwischen zwei schraegen Ebenen.
    bm = bmesh.new()
    zr = [1.10 + 0.36 * i / 36 for i in range(37)]
    schale(bm, 64, len(zr), lambda i, j: haut.rumpf(2 * math.pi * j / 64, zr[i], PANZER_PLUS + 0.011), lambda i, j: True)
    steigung = (1.432 - 1.185) / (0.118 + 0.150)
    normale = V(-steigung, 0, 1).normalized()
    mitte = V(-0.150, 0, 1.185)
    halb = 0.021
    for vorzeichen in (1, -1):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=mitte + normale * halb * vorzeichen,
                               plane_no=normale * vorzeichen, clear_outer=True, clear_inner=False)
    riemen = objekt('Riemen', bm, ['leder'], innen=V(0, 0, 1.3))
    dicke(riemen, 0.006)
    haut.gewichte(riemen, skelett, erlaubt=['spine', 'chest'])
    # Nieten auf dem Riemen (vorn)
    bm = bmesh.new()
    for x in (0.060, 0.000, -0.060, -0.115):
        z = mitte.z + (x - mitte.x) * steigung
        kugel(bm, haut.rumpf_bei(x, z, PANZER_PLUS + 0.017), (0.009, 0.006, 0.009), seg=10)
    nieten = objekt('Riemen_Nieten', bm, ['niete'])
    haut.gewichte(nieten, skelett, erlaubt=['spine', 'chest'])

    # Schulterfell: zwei Lagen Zotteln ueber dem Schultergelenk
    teile = [panzer, riemen, nieten]
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter = arm_punkte(s)[0]
        achse = V(0.50 * s, 0.0, 0.87).normalized()
        quer = V(0, 1, 0)
        dritte = achse.cross(quer)
        bm = bmesh.new()
        for lage, (radius, weit, zotte, hebung) in enumerate(((0.086, 1.95, 0.058, 0.0), (0.078, 1.25, 0.044, 0.012))):
            n, zeilen = 18, 7
            mitte_p = schulter + V(-0.006 * s, 0, 0.002) + achse * hebung

            def pkt(i, j, radius=radius, weit=weit, zotte=zotte, mitte_p=mitte_p, lage=lage):
                th = weit * i / (zeilen - 1)                      # Winkel von der Achse
                a = 2 * math.pi * (j + 0.5 * lage) / n
                r = radius
                if i == zeilen - 1:
                    r += zotte if j % 2 == 0 else 0.004           # Zotteln am Rand
                    th += 0.10 if j % 2 == 0 else -0.16
                richtung = achse * math.cos(th) + (quer * math.cos(a) + dritte * math.sin(a)) * math.sin(th)
                p = mitte_p + richtung * r
                # nicht in den Hals hinein
                grenze = 0.070
                if abs(p.x) < grenze:
                    p.x = grenze * s
                return p
            schale(bm, n, zeilen, pkt, lambda i, j: True)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        fell = objekt('Fell' + e, bm, ['fell'], scharf=35, innen=schulter)
        dicke(fell, 0.005, nach_aussen=False)
        haut.gewichte(fell, skelett, fest=lambda co, e=e: {'shoulder' + e: 0.55, 'upper_arm' + e: 0.20, 'chest': 0.25})
        teile.append(fell)
    return teile


def schild_bauen(skelett):
    """Rundschild am linken Unterarm, Flaeche nach aussen."""
    schulter, ellbogen, hand, d, f = arm_punkte(1)
    aussen = V(0, -1, 0).cross(f).normalized()         # weg vom Koerper (in der A-Pose schraeg nach oben)
    if aussen.z < 0:
        aussen = -aussen
    quer = f.cross(aussen).normalized()
    R = 0.245
    mitte = ellbogen + f * 0.165 + aussen * 0.062
    dreh = Matrix((quer, f, aussen)).transposed()      # lokal: x quer, y entlang des Arms, z nach aussen

    def welt(x, y, z):
        return mitte + dreh @ V(x, y, z)

    def scheibe(bm, profil, seg=40, mat=0, reif=False):
        ringe = [[welt(r * math.cos(2 * math.pi * j / seg), r * math.sin(2 * math.pi * j / seg), z) for j in range(seg)]
                 for r, z in profil]
        if reif:
            loft(bm, ringe + [ringe[0]], deckel=(False, False), mat=mat)
        else:
            loft(bm, ringe, mat=mat)

    def holz_z(r):
        k = 0.55 * R
        if r > k:
            return 0.004 + 0.012 * (R - 0.012 - r) / (R - 0.012 - k)
        return 0.016 + 0.006 * (1.0 - r / k)

    bm = bmesh.new()
    scheibe(bm, [(0.02, -0.004), (R - 0.02, -0.014), (R - 0.012, -0.012), (R - 0.012, 0.004),
                 (R * 0.55, 0.016), (0.02, 0.022)], mat=0)                                    # Holz, leicht gewoelbt
    scheibe(bm, [(R - 0.030, -0.018), (R, -0.018), (R + 0.004, -0.004), (R, 0.012), (R - 0.030, 0.012)], mat=1, reif=True)   # Rand
    scheibe(bm, [(0.070, 0.014), (0.064, 0.030), (0.040, 0.052), (0.012, 0.062)], seg=24, mat=2)                 # Buckel
    scheibe(bm, [(0.090, 0.010), (0.092, 0.023), (0.066, 0.027), (0.066, 0.010)], seg=24, mat=1, reif=True)                                 # Buckelring
    for j in range(10):
        a = 2 * math.pi * (j + 0.5) / 10
        kugel(bm, welt((R - 0.014) * math.cos(a), (R - 0.014) * math.sin(a), 0.012), (0.010, 0.010, 0.007), dreh, seg=8, mat=2)
    # Risse im Holz: flache dunkle Leisten
    for (x0, y0, x1, y1) in ((0.10, 0.05, 0.17, 0.11), (-0.12, -0.02, -0.19, -0.07), (0.03, -0.11, 0.10, -0.17),
                             (-0.05, 0.12, -0.02, 0.18)):
        a = math.atan2(y1 - y0, x1 - x0)
        lg = math.hypot(x1 - x0, y1 - y0)
        zf = holz_z(math.hypot((x0 + x1) / 2, (y0 + y1) / 2))
        quader(bm, welt((x0 + x1) / 2, (y0 + y1) / 2, zf + 0.001), (lg, 0.007, 0.004),
               dreh @ Matrix.Rotation(a, 3, 'Z'), mat=1)
    schild = objekt('Schild', bm, ['holz', 'eisen_dunkel', 'buckel'], scharf=40)
    starr(schild, skelett, 'forearm.L')
    return [schild]


def schwert_bauen(skelett, neigung=66.0):
    """Schwert in der rechten Faust. Die Klinge zeigt bei haengendem Arm schraeg nach vorn unten."""
    schulter, ellbogen, hand, d, f = arm_punkte(-1)
    vorn = (V(0, -1, 0) - f * V(0, -1, 0).dot(f)).normalized()
    n = math.radians(neigung)
    klinge = (vorn * math.cos(n) + f * math.sin(n)).normalized()
    flach = f.cross(vorn).normalized()                  # Normale der Klingenflaeche
    breit = flach.cross(klinge).normalized()
    faust = hand + f * 0.056
    dreh = Matrix((breit, flach, klinge)).transposed()  # lokal: x Breite, y Dicke, z Klinge

    def welt(x, y, z):
        return faust + dreh @ V(x, y, z)

    bm = bmesh.new()
    # Klinge: Raute im Querschnitt, zur Spitze schmaler
    profil = [(0.060, 0.037, 0.0075), (0.280, 0.034, 0.007), (0.470, 0.030, 0.006), (0.550, 0.020, 0.005), (0.610, 0.001, 0.001)]
    ringe = [[welt(b, 0, z), welt(0, t, z), welt(-b, 0, z), welt(0, -t, z)] for z, b, t in profil]
    loft(bm, ringe, mat=0)
    # Parierstange, Griff, Knauf
    stange = [welt(x, 0, 0.050 + 0.010 * (abs(x) / 0.085) ** 2) for x in (-0.085, -0.045, 0.0, 0.045, 0.085)]
    glied(bm, stange, [(0.010, 0.012), (0.012, 0.014), (0.014, 0.015), (0.012, 0.014), (0.010, 0.012)], klinge, seg=8, mat=1)
    glied(bm, [welt(0, 0, 0.050), welt(0, 0, -0.060)], [(0.0135, 0.0135), (0.0135, 0.0135)], flach, seg=10, mat=2)
    kugel(bm, welt(0, 0, -0.072), (0.021, 0.019, 0.021), dreh, seg=10, mat=1)
    schwert = objekt('Schwert', bm, ['klinge', 'eisen_dunkel', 'leder'], scharf=40)
    starr(schwert, skelett, 'hand.R')
    return [schwert]


# =============================================================================
# Techniker: Stirnband, Lederschuerze, Armstulpen, Werkzeugtasche, Hammer; zum Tragen ein Stamm
# =============================================================================

def stirnband_bauen(skelett):
    n = 40
    zz = (1.662, 1.700)
    bm = bmesh.new()
    schale(bm, n, 2, lambda i, j: kopf_punkt(2 * math.pi * j / n, zz[i], 0.019), lambda i, j: True)
    band = objekt('Stirnband', bm, ['band'], innen=kopf_s(V(0, 0, 1.68)))
    dicke(band, 0.006)
    # Knoten im Nacken mit zwei Enden
    bm = bmesh.new()
    knoten = kopf_punkt(math.pi, 1.683, 0.026)
    kugel(bm, knoten, (0.016, 0.012, 0.016), seg=8)
    for dx in (0.022, -0.016):
        glied(bm, [knoten, knoten + V(dx * 0.6, 0.012, -0.05), knoten + V(dx, 0.016, -0.11)],
              [(0.010, 0.004), (0.011, 0.004), (0.008, 0.003)], V(0, 1, 0), seg=6)
    ende = objekt('Stirnband_Knoten', bm, ['band'])
    for ob in (band, ende):
        starr(ob, skelett, 'head')
    return [band, ende]


def schuerze_bauen(haut, skelett):
    """Lederschuerze: Latz von der Brust bis unter den Guertel, Band um den Hals."""
    z0, z1, zeilen, spalten = 0.972, 1.368, 30, 16

    def halb(z):
        return 0.116 - 0.036 * stufe(1.10, 1.368, z)

    bm = bmesh.new()
    pkte = {}
    for i in range(zeilen + 1):
        z = z0 + (z1 - z0) * i / zeilen
        for j in range(spalten + 1):
            u = j / spalten * 2 - 1
            pkte[i, j] = bm.verts.new(haut.rumpf_bei(u * halb(z), z, 0.004))
    for i in range(zeilen):
        for j in range(spalten):
            bm.faces.new((pkte[i, j], pkte[i, j + 1], pkte[i + 1, j + 1], pkte[i + 1, j])).smooth = True
    latz = objekt('Schuerze', bm, ['schuerze'], innen=V(0, 0.02, 1.2))
    dicke(latz, 0.007)
    haut.gewichte(latz, skelett, erlaubt=['hips', 'spine', 'chest'])
    # Halsband: von den oberen Ecken ueber die Schultern in den Nacken
    links = [haut.rumpf_bei(halb(z1) - 0.008, z1 - 0.01, 0.007), haut.rumpf_bei(0.082, 1.400, 0.007),
             haut.rumpf(-0.80, 1.432, 0.007), haut.rumpf(0.0, 1.444, 0.007), haut.rumpf(0.95, 1.446, 0.007),
             haut.rumpf(math.pi / 2, 1.446, 0.007)]
    pfad = links + [V(-p.x, p.y, p.z) for p in reversed(links[:-1])]
    bm = bmesh.new()
    glied(bm, pfad, [(0.008, 0.006)] * len(pfad), V(0.2, -1, 0.4), seg=8)
    band = objekt('Schuerze_Band', bm, ['leder'])
    haut.gewichte(band, skelett, erlaubt=['spine', 'chest'])
    return [latz, band]


def stulpen_bauen(skelett):
    teile = []
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        bm = bmesh.new()
        glied(bm, [ellbogen + f * 0.105, ellbogen + f * 0.160, hand - f * 0.030],
              [(0.056, 0.057), (0.052, 0.052), (0.045, 0.042)], V(0, 1, 0), seg=14)
        ob = objekt('Stulpe' + e, bm, ['schuerze'])
        starr(ob, skelett, 'forearm' + e)
        teile.append(ob)
    return teile


def tasche_bauen(haut, skelett):
    """Werkzeugtasche hinten rechts am Guertel."""
    phi = math.pi - 0.62
    p = haut.rumpf(phi, 0.925, 0.030)
    aussen = (p - V(0, 0.01, p.z)).normalized()
    dreh = Matrix.Rotation(math.atan2(aussen.y, aussen.x) - math.pi / 2, 3, 'Z')    # lokale -y... +y nach aussen
    bm = bmesh.new()
    quader(bm, p, (0.095, 0.052, 0.110), dreh, mat=0)
    quader(bm, p + V(0, 0, 0.040) + aussen * 0.006, (0.103, 0.058, 0.045), dreh, mat=1)       # Klappe
    kugel(bm, p + V(0, 0, 0.014) + aussen * 0.034, (0.009, 0.009, 0.009), seg=8, mat=2)       # Knopf
    ob = objekt('Tasche', bm, ['tasche', 'leder', 'niete'], scharf=40)
    starr(ob, skelett, 'hips')
    return [ob]


def griff_lage(s, neigung):
    """Lage eines Werkzeugs in der Faust: lokal x Breite, y Dicke, z entlang (Daumenseite)."""
    schulter, ellbogen, hand, d, f = arm_punkte(s)
    vorn = (V(0, -1, 0) - f * V(0, -1, 0).dot(f)).normalized()
    n = math.radians(neigung)
    entlang = (vorn * math.cos(n) + f * math.sin(n)).normalized()
    flach = f.cross(vorn).normalized()
    breit = flach.cross(entlang).normalized()
    return hand + f * 0.056, Matrix((breit, flach, entlang)).transposed()


def hammer_bauen(skelett, neigung=58.0):
    faust, dreh = griff_lage(-1, neigung)

    def welt(x, y, z):
        return faust + dreh @ V(x, y, z)

    bm = bmesh.new()
    glied(bm, [welt(0, 0, -0.075), welt(0, 0, 0.250)], [(0.0135, 0.0135), (0.0125, 0.0125)], dreh @ V(0, 1, 0), seg=10, mat=0)
    quader(bm, welt(0, 0, 0.262), (0.135, 0.062, 0.064), dreh, mat=1)                  # Kopf
    for x in (0.058, -0.058):
        quader(bm, welt(x, 0, 0.262), (0.022, 0.070, 0.072), dreh, mat=2)              # Baender an den Schlagflaechen
    ob = objekt('Hammer', bm, ['stiel', 'eisen', 'eisen_dunkel'], scharf=40)
    starr(ob, skelett, 'hand.R')
    return [ob]


def stamm_bauen(skelett):
    """Ein Stueck Holz auf der rechten Schulter (nur in den Trage-Sheets zu sehen)."""
    mitte = V(-0.205, 0.000, 1.520)
    r, halb = 0.066, 0.36
    bm = bmesh.new()
    ringe = [ring(mitte + V(0, y, 0), V(1, 0, 0), V(0, 0, 1), r * k, r * k, 14) for y, k in
             ((-halb, 0.95), (-halb * 0.4, 1.0), (halb * 0.5, 1.03), (halb, 0.98))]
    loft(bm, ringe, deckel=(False, False), mat=0)
    for y in (-halb, halb):
        loft(bm, [ring(mitte + V(0, y, 0), V(1, 0, 0), V(0, 0, 1), r * 0.96, r * 0.96, 14),
                  ring(mitte + V(0, y * 1.01, 0), V(1, 0, 0), V(0, 0, 1), 0.004, 0.004, 14)], deckel=(False, True), mat=1)
    bm2 = bm
    quader(bm2, mitte + V(0.02, 0.12, r * 0.96), (0.02, 0.05, 0.02), mat=0)             # Aststumpf
    ob = objekt('Stamm', bm, ['stamm', 'schnitt'], scharf=50)
    starr(ob, skelett, 'chest')
    ob.hide_render = True
    return [ob]


def keule_bauen(skelett):
    """Eine Wildkeule auf der rechten Schulter (Jagdbeute, nur in den Trage-Sheets carry_meat und
    carry_meat_walk zu sehen): vorn der Knochen in der Hand, hinten der dicke Anschnitt."""
    m = V(-0.235, 0.0, 1.550)
    bm = bmesh.new()
    #            y      hoch   Radius
    fleisch = [(-0.130, 0.000, 0.040), (-0.070, 0.004, 0.066), (0.020, 0.012, 0.100), (0.120, 0.022, 0.130),
               (0.215, 0.026, 0.140), (0.290, 0.022, 0.128), (0.325, 0.018, 0.112)]
    loft(bm, [ring(m + V(0, y, z), V(1, 0, 0), V(0, 0, 1), r * 0.92, r, 18) for y, z, r in fleisch],
         deckel=(True, False), mat=0)
    y, z, r = fleisch[-1]
    loft(bm, [ring(m + V(0, y, z), V(1, 0, 0), V(0, 0, 1), r * 0.92, r, 18),
              ring(m + V(0, y + 0.012, z), V(1, 0, 0), V(0, 0, 1), r * 0.70, r * 0.76, 18)], deckel=(False, False), mat=1)
    loft(bm, [ring(m + V(0, y + 0.012, z), V(1, 0, 0), V(0, 0, 1), r * 0.70, r * 0.76, 18),
              ring(m + V(0, y + 0.014, z), V(1, 0, 0), V(0, 0, 1), r * 0.26, r * 0.26, 18)], deckel=(False, False), mat=0)
    loft(bm, [ring(m + V(0, y + 0.014, z), V(1, 0, 0), V(0, 0, 1), r * 0.26, r * 0.26, 18),
              ring(m + V(0, y + 0.020, z), V(1, 0, 0), V(0, 0, 1), 0.004, 0.004, 18)], deckel=(False, True), mat=2)
    glied(bm, [m + V(0, -0.330, -0.004), m + V(0, -0.110, 0)], [(0.024, 0.024), (0.027, 0.027)], V(0, 0, 1), seg=12, mat=2)
    for x in (0.022, -0.022):                                                             # Gelenkkopf
        kugel(bm, m + V(x, -0.345, -0.004), (0.036, 0.034, 0.036), seg=12, mat=2)
    ob = objekt('Keule', bm, ['fleisch', 'fett', 'knochen'], scharf=50)
    starr(ob, skelett, 'chest')
    ob.hide_render = True
    return [ob]


# zwei gesaegte Bretter unter dem rechten Arm (Trage-Sheets carry_boards, carry_boards_walk):
# Mitte an der rechten Huefte, vorn tiefer (neigung, Grad), um die Laengsachse nach aussen
# gerollt (roll, Grad), damit die breite Flaeche von vorn wie von der Seite zu sehen ist; die
# beiden Bretter liegen um versatz gegeneinander verschoben aufeinander (das obere weiter hinten)
BRETTER = {'mitte': (-0.24, 0.0, 1.03), 'neigung': 40.0, 'roll': 40.0, 'laenge': 1.40, 'breite': 0.20,
           'dicke': 0.03, 'versatz': 0.05}


def brett(bm, mitte, u, w, n, laenge, breite, dicke):
    """Ein gesaegtes Brett, kantig: Flaechen (Material 0), Laengskanten (1), Hirnholz (2)."""
    ecke = {}
    for a in (-1, 1):
        for b in (-1, 1):
            for c in (-1, 1):
                ecke[a, b, c] = bm.verts.new(mitte + u * (a * laenge / 2) + w * (b * breite / 2) + n * (c * dicke / 2))
    for keys, mat in (
            (((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)), 0),
            (((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)), 0),
            (((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), 1),
            (((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)), 1),
            (((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)), 2),
            (((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)), 2)):
        bm.faces.new([ecke[k] for k in keys]).material_index = mat


def bretter_bauen(skelett):
    """Zwei gesaegte Bretter unter dem rechten Arm (nur in den Trage-Sheets der Bretter zu sehen)."""
    b = BRETTER
    t, r = math.radians(b['neigung']), math.radians(b['roll'])
    u = V(0, -math.cos(t), -math.sin(t))                 # die Laenge entlang, vorn tiefer
    w0 = V(1, 0, 0)
    n0 = u.cross(w0)                                     # Flaechennormale ohne Rollen (oben)
    n = n0 * math.cos(r) - w0 * math.sin(r)              # nach aussen (-X) gerollt
    w = w0 * math.cos(r) + n0 * math.sin(r)              # die Breite: innere Kante oben
    mitte = V(*b['mitte'])
    bm = bmesh.new()
    brett(bm, mitte + u * (b['versatz'] / 2), u, w, n, b['laenge'], b['breite'], b['dicke'])
    brett(bm, mitte + n * (b['dicke'] + 0.002) - u * (b['versatz'] / 2), u, w, n, b['laenge'], b['breite'], b['dicke'])
    ob = objekt('Bretter', bm, ['brett', 'brett_kante', 'brett_hirn'], glatt=False)
    starr(ob, skelett, 'chest')
    ob.hide_render = True
    return [ob]


# =============================================================================
# Feuerkrieger: offener Helm mit Hoernern, Flammen statt Haenden
# =============================================================================

def feuerhelm_bauen(skelett):
    """Offener Helm: Kuppel bis zur Stirn, Stirnreif, Nasenschutz, Buegel ueber den Scheitel,
    grosse gebogene Hoerner."""
    n_phi = 64
    zs = [1.664 + 0.026 * i / 4 for i in range(5)] + [1.690 + 0.100 * math.sin(math.pi / 2 * i / 12) for i in range(1, 13)]

    def psi_von(j):
        return (2 * math.pi * j / n_phi + math.pi) % (2 * math.pi) - math.pi

    bm = bmesh.new()
    schale(bm, n_phi, len(zs), lambda i, j: helm_punkt(psi_von(j), zs[i]), lambda i, j: True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    helm = objekt('Helm', bm, ['eisen'], innen=V(0, 0, 1.65))
    dicke(helm, 0.008, gleich=False)

    bm = bmesh.new()
    # Stirnreif rundum
    reif = [helm_punkt(2 * math.pi * i / 32, 1.676, 0.008) for i in range(33)]
    glied(bm, reif, [(0.005, 0.014)] * len(reif), V(0, 0, 1), seg=8, exp=3.0, deckel=(False, False))
    # Nasenschutz
    nase = [helm_punkt(0.0, z, 0.009) + V(0, -0.004 * (1.676 - z) / 0.07, 0) for z in (1.682, 1.650, 1.622, 1.602)]
    glied(bm, nase, [(0.015, 0.005), (0.013, 0.005), (0.011, 0.005), (0.008, 0.004)], V(0, -1, 0), seg=8, exp=3.0)
    # Buegel von der Stirn ueber den Scheitel in den Nacken
    pfad = []
    for i in range(25):
        t = i / 24
        w = (t / 0.5) if t < 0.5 else ((1.0 - t) / 0.5)
        z = 1.676 + (1.790 - 1.676) * math.sin(w * math.pi / 2)
        psi = 0.0 if t < 0.5 else math.pi
        pfad.append(helm_punkt(psi, z, 0.008) if z < 1.789 else kopf_s(V(0, HELM_CY, 1.798)))
    glied(bm, pfad, [(0.013, 0.005)] * len(pfad), V(0, 0, 1), seg=8, exp=3.0)
    for s in (1, -1):
        for psi in (0.55, 1.15, 2.0):
            kugel(bm, helm_punkt(psi * s, 1.676, 0.012), (0.008, 0.008, 0.008), seg=8)        # Nieten
        # Sockel der Hoerner
        fuss = helm_punkt(1.50 * s, 1.722, 0.002)
        glied(bm, [fuss - V(0.012 * s, 0, 0), fuss + V(0.014 * s, 0, 0)], [(0.031, 0.031), (0.030, 0.030)], V(0, 1, 0), seg=12)
    beschlag = objekt('Helm_Beschlag', bm, ['eisen_dunkel'])

    bm = bmesh.new()
    for s in (1, -1):
        fuss = helm_punkt(1.50 * s, 1.722, 0.004)
        # nach aussen, dann in weitem Bogen nach oben, die Spitze neigt sich wieder nach innen
        weg = [(0.000, 0.000), (0.034, 0.010), (0.064, 0.040), (0.078, 0.082), (0.072, 0.120), (0.058, 0.150)]
        rad = [0.026, 0.024, 0.020, 0.014, 0.008, 0.0015]
        pkte = [fuss + V(dx * s * KOPF_MASS, 0, dz * KOPF_MASS) for dx, dz in weg]
        glied(bm, pkte, [(r, r) for r in rad], V(0, 1, 0), seg=10)
    hoerner = objekt('Hoerner', bm, ['horn'])
    for ob in (helm, beschlag, hoerner):
        starr(ob, skelett, 'head')
    return [helm, beschlag, hoerner]


FLAMME_R, FLAMME_H = 0.105, 0.205      # Handflamme: Radius des Balls, Hoehe der Spitze ueber der Mitte
# Schalen einer Flamme: (Farbe, Radius, Hoehe, tiefer, Versatz zur Kamera, Dicke in Blickrichtung);
# alles in Anteilen des Radius. Die inneren Schalen sind flach und liegen vor der aeusseren, damit
# man sie wie in einer Zeichnung ineinander sieht.
FLAMME_SCHALEN = (('glut_rand', 1.00, 1.00, 0.00, 0.00, 1.00),
                  ('glut', 0.70, 0.72, 0.14, 0.80, 0.35),
                  ('glut_kern', 0.42, 0.46, 0.30, 1.04, 0.35))


def tropfen(bm, fuss, r, h, neig, form, seg=12, ringe=9, voll=1.0):
    """Flammenzunge um die Hochachse: unten rund (der Ball), oben spitz. fuss = Mitte des Balls,
    h = Hoehe der Spitze darueber, neig = Versatz der Spitze (x, y), form(p) -> p stellt den Punkt
    in die Schale (stauchen, zur Kamera ruecken). voll > 1 haelt die Zunge nach oben laenger breit
    (Flammensaeule)."""
    alle = []
    for i in range(ringe + 1):
        u = i / ringe
        rr = max(r * math.sin(math.pi * u ** 0.55) ** (0.9 / voll), 0.0012)
        c = fuss + V(neig[0] * u * u, neig[1] * u * u, -r + (h + r) * u)
        alle.append([form(c + V(rr * math.cos(2 * math.pi * j / seg), rr * math.sin(2 * math.pi * j / seg), 0.0))
                     for j in range(seg)])
    loft(bm, alle)


class Flamme:
    """Eine Flamme aus drei Schalen. Sie haengt an keinem Knochen: stellen() legt Ort und Groesse
    fest (die Flamme brennt immer nach oben), richten() baut die Netze fuer eine Blickrichtung."""

    def __init__(self, name):
        self.name = name
        self.obs = []
        for farbe_n, *_ in FLAMME_SCHALEN:
            bm = bmesh.new()
            kugel(bm, V(0, 0, -5), (0.01, 0.01, 0.01), seg=6)
            self.obs.append(objekt('%s_%s' % (name, farbe_n), bm, [farbe_n]))
        self.ort, self.r, self.h, self.phase, self.funken = V(0, 0, 0), 0.0, 0.0, 0.0, True
        self.weg = V(0, -1, 0)

    def stellen(self, ort, r, h, phase, funken=True):
        self.ort, self.r, self.h, self.phase, self.funken = ort.copy(), r, h, phase, funken
        for ob in self.obs:
            ob.hide_render = r < 0.012
        self.richten(self.weg)

    def richten(self, weg):
        """weg: Richtung zur Kamera."""
        self.weg = weg.copy()
        if self.r < 0.012:
            return
        R, H, ph = self.r, self.h, self.phase
        for ob, (farbe_n, kr, kh, tiefer, vor, dick) in zip(self.obs, FLAMME_SCHALEN):
            mitte = self.ort + V(0, 0, -tiefer * R)

            def form(p, mitte=mitte, vor=vor, dick=dick):
                d = p - mitte
                return mitte + d - weg * (d.dot(weg) * (1.0 - dick)) + weg * (vor * R)

            bm = bmesh.new()
            # Hauptzunge: die Spitze wandert und zuckt
            voll = 1.0 + min(1.0, max(0.0, (H / R - 2.2) / 2.0))      # hohe Flammen sind Saeulen
            tropfen(bm, mitte, R * kr, H * kh * (1.0 + 0.14 * math.sin(2 * ph + 0.6)),
                    (0.32 * R * math.sin(ph + 0.3), 0.32 * R * math.cos(ph + 1.1)), form, ringe=12, voll=voll)
            # zwei Nebenzungen, die um die Mitte wandern
            for k in range(2):
                a = math.pi * k + 0.9 + 0.7 * math.sin(ph + 2.1 * k)
                aus = V(math.cos(a), math.sin(a), 0.0)
                hk = H * kh * (0.50 + 0.22 * math.sin(ph * (1 + k) + 1.7 * k + 0.4))
                tropfen(bm, mitte + aus * (0.42 * R * kr) + V(0, 0, 0.10 * R), R * kr * 0.62, hk,
                        (aus.x * 0.45 * R, aus.y * 0.45 * R), form, seg=10, ringe=7)
            if self.funken and farbe_n == 'glut':
                # Funken steigen ueber der Spitze auf
                for k in range(2):
                    lauf = (ph / (2 * math.pi) * 2 + 0.5 * k + 0.15) % 1.0
                    a = 2.4 * k + 1.0
                    ort = self.ort + V(math.cos(a) * R * (0.5 + 0.5 * lauf), math.sin(a) * R * (0.5 + 0.5 * lauf),
                                       min(H * (0.80 + 0.30 * lauf) + 0.04, H + 0.03))
                    rf = 0.024 * (1.0 - 0.5 * lauf) * min(1.0, R / FLAMME_R)
                    tropfen(bm, ort, rf, rf * 1.8, (0.0, 0.0), lambda p: p + weg * (vor * R), seg=6, ringe=4)
            netz_tauschen(ob, bm)


def netz_tauschen(ob, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    neu = bpy.data.meshes.new(ob.name)
    bm.to_mesh(neu)
    bm.free()
    alt = ob.data
    for m in alt.materials:
        neu.materials.append(m)
    neu.polygons.foreach_set('use_smooth', [True] * len(neu.polygons))
    ob.data = neu
    bpy.data.meshes.remove(alt)


FLAMMEN = []        # alle Flammen der Figur; aufnehmen_comic richtet sie vor jedem Bild zur Kamera


def flammen_bauen(figur_teile):
    """Zwei Handflammen und eine zwischen den Haenden (Flammensaeule, Feuerball). Liefert die
    Objekte und die Funktion, die sie nach jeder Haltung stellt."""
    links, rechts, mitte = Flamme('Flamme.L'), Flamme('Flamme.R'), Flamme('Flamme.M')
    FLAMMEN[:] = [links, rechts, mitte]

    def nach(fig, p):
        fx = dict(bewegung.FX)
        fx.update(p.fx)
        ph = fx['phase']
        faust = {}
        for fl, n, versatz in ((links, 'hand.L', 0.0), (rechts, 'hand.R', 2.3)):
            faust[n] = fig.lage(n) @ V(0, 0.056, 0)
            g = fx['flamme']
            fl.stellen(faust[n], FLAMME_R * g, FLAMME_H * g, ph + versatz)
        vorn = fig.G(p, 'chest') @ V(0, -1, 0)
        vorn = V(vorn.x, vorn.y, 0).normalized()
        ort = (faust['hand.L'] + faust['hand.R']) / 2 + vorn * fx['mitte_vor'] + V(0, 0, 0.6 * fx['mitte_r'])
        mitte.stellen(ort, fx['mitte_r'], fx['mitte_h'], 2 * ph + 1.0)

    return [o for fl in FLAMMEN for o in fl.obs], nach


# =============================================================================
# Priester: Doktorhut (Stammesfarbe), aermellose Wickelrobe mit Schaerpe, Buch
# =============================================================================

ROBE_SAUM = 0.425           # Hoehe des Saums ueber dem Boden (knapp unter dem Knie)
SCHAERPE_Z = (0.952, 1.030)


def robe_bauen(haut, skelett):
    """Oberteil wie ein Leibchen (Armloecher, spitzer Ausschnitt), ein Kragenband schraeg ueber
    Brust und Ruecken, Schaerpe, Rock bis unters Knie. Der Rock haengt an Becken und
    Oberschenkeln, damit er beim Gehen mitgeht."""
    plus = 0.009
    n_phi, n_z = 96, 44
    z0, z1 = 0.985, 1.452
    zs = [z0 + (z1 - z0) * i / (n_z - 1) for i in range(n_z)]

    def phi_von(j):
        return 2 * math.pi * j / n_phi

    def behalten(i, j):
        p = rumpf_punkt(phi_von(j + 0.5), (zs[i] + zs[i + 1]) / 2, plus)
        vorn = p.y < 0
        if (V(abs(p.x), 0, p.z) - V(SCHULTER.x + 0.014, 0, SCHULTER.z - 0.016)).length < 0.078:      # Armloch
            return False
        if vorn and p.z > 1.335 + abs(p.x) * 1.55:                                                   # spitzer Ausschnitt
            return False
        if not vorn and (V(p.x, 0, p.z) - V(0, 0, 1.478)).length < 0.074:                            # Nacken
            return False
        return True

    bm = bmesh.new()
    schale(bm, n_phi, n_z, lambda i, j: haut.rumpf(phi_von(j), zs[i], plus), behalten)
    rand_glaetten(bm, 3)
    oben = objekt('Robe', bm, ['robe'], innen=V(0, 0, 1.25))
    dicke(oben, 0.008, gleich=False)
    haut.gewichte(oben, skelett, erlaubt=['hips', 'spine', 'chest'])

    # Kragenband: von der rechten Schulter zur linken Huefte, rund um den Rumpf
    bm = bmesh.new()
    zr = [1.00 + 0.46 * i / 40 for i in range(41)]
    schale(bm, 64, len(zr), lambda i, j: haut.rumpf(2 * math.pi * j / 64, zr[i], plus + 0.011), lambda i, j: True)
    steigung = (1.440 - 1.060) / (0.105 + 0.150)
    normale = V(steigung, 0, 1).normalized()
    mitte = V(0.150, 0, 1.060)
    for vorzeichen in (1, -1):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=mitte + normale * 0.024 * vorzeichen,
                               plane_no=normale * vorzeichen, clear_outer=True, clear_inner=False)
    kragen = objekt('Robe_Kragen', bm, ['robe_rand'], innen=V(0, 0, 1.25))
    dicke(kragen, 0.006)
    haut.gewichte(kragen, skelett, erlaubt=['hips', 'spine', 'chest'])

    # Schaerpe
    n = 48
    bm = bmesh.new()
    zz = (SCHAERPE_Z[0], (SCHAERPE_Z[0] + SCHAERPE_Z[1]) / 2, SCHAERPE_Z[1])
    schale(bm, n, 3, lambda i, j: haut.rumpf(2 * math.pi * j / n, zz[i], plus + (0.012, 0.016, 0.012)[i]), lambda i, j: True)
    schaerpe = objekt('Schaerpe', bm, ['schaerpe'], innen=V(0, 0, 1.0))
    dicke(schaerpe, 0.008)
    haut.gewichte(schaerpe, skelett, erlaubt=['hips', 'spine'])

    # Rock: oben am Rumpf, darunter eine Ellipse um beide Beine, zum Saum etwas weiter
    n_phi, zeilen = 48, 16
    z_oben = SCHAERPE_Z[0] + 0.020

    def rock(i, j):
        t = i / (zeilen - 1)
        z = z_oben + (ROBE_SAUM - z_oben) * t
        phi = 2 * math.pi * j / n_phi
        am = haut.rumpf(phi, max(z, 0.905), plus + 0.004)
        rx = 0.178 + 0.030 * t
        ry = 0.128 + 0.024 * t
        frei = V(rx * _hoch(math.cos(phi), 2.4), 0.018 + ry * _hoch(math.sin(phi), 2.4), z)
        k = stufe(0.955, 0.860, z)
        # leichte Falten zum Saum hin
        falte = 1.0 + 0.030 * t * math.cos(phi * 9)
        return V((am.x * (1 - k) + frei.x * k) * falte, (am.y * (1 - k) + frei.y * k - 0.018) * falte + 0.018, z)

    bm = bmesh.new()
    schale(bm, n_phi, zeilen, rock, lambda i, j: True)
    rock_ob = objekt('Robe_Rock', bm, ['robe'], innen=V(0, 0.02, 0.7))
    dicke(rock_ob, 0.008, nach_aussen=False)

    def fest(co):
        k = stufe(0.950, 0.830, co.z)
        links = stufe(-0.085, 0.085, co.x)
        w = {'hips': 1.0 - k, 'thigh.L': k * links, 'thigh.R': k * (1.0 - links)}
        return {n: x for n, x in w.items() if x > 0.0}
    haut.gewichte(rock_ob, skelett, fest=fest)

    # Unterkleid: eng um Becken und Oberschenkel, in der Farbe der Robe. Klafft der Rock (Purzeln,
    # Sitzen, Tritt), sieht man darunter Stoff statt Haut.
    bm = bmesh.new()
    zu = [0.842 + (0.990 - 0.842) * i / 9 for i in range(10)]
    schale(bm, 40, len(zu), lambda i, j: haut.rumpf(2 * math.pi * j / 40, zu[i], 0.006), lambda i, j: True)
    for s in (1, -1):
        hu, kn = sp(HUEFTE, s), sp(KNIE, s)
        glied(bm, [hu.lerp(kn, t) for t in (-0.04, 0.25, 0.55, 0.80)],
              [(0.090, 0.100), (0.091, 0.102), (0.084, 0.092), (0.071, 0.076)], V(0, 1, 0), seg=16)
    unter = objekt('Robe_Unter', bm, ['robe'])
    haut.gewichte(unter, skelett, erlaubt=['hips', 'spine', 'thigh.L', 'thigh.R'])
    return [oben, kragen, schaerpe, rock_ob, unter]


def hut_bauen(skelett):
    """Doktorhut: Kappe, quadratischer Deckel, Knopf und Quaste. Kappe und Deckel tragen die
    Stammesfarbe."""
    X, Y = V(1, 0, 0), V(0, 1, 0)
    KM = KOPF_MASS
    bm = bmesh.new()
    kappe = [(1.704, 1.000), (1.734, 1.000), (1.758, 0.930), (1.774, 0.800)]
    loft(bm, [ring(kopf_s(V(0, HELM_CY, z)), X, Y, (HELM_A - 0.004) * k * KM, (HELM_B - 0.006) * k * KM, 32)
              for z, k in kappe])
    kipp = Matrix.Rotation(math.radians(5), 3, 'X')          # vorn etwas tiefer
    deckel = kopf_s(V(0, HELM_CY, 1.780))
    quader(bm, deckel, (0.350, 0.350, 0.020), kipp)
    hut = objekt('Hut', bm, [STAMMESFARBE], scharf=40)
    bm = bmesh.new()
    kugel(bm, deckel + kipp @ V(0, 0, 0.014), (0.020, 0.020, 0.012), seg=10)       # Knopf
    # Kordel vom Knopf zur linken vorderen Kante, dort haengt die Quaste
    kante = deckel + kipp @ V(0.168, -0.070, 0.012)
    unten = kante + V(0.012, -0.004, -0.150)
    glied(bm, [deckel + kipp @ V(0, 0, 0.016), kante, kante + V(0.010, 0, -0.020), unten],
          [(0.006, 0.006)] * 4, V(0, 1, 0), seg=6)
    glied(bm, [unten + V(0, 0, 0.012), unten, unten + V(0, 0, -0.060)],
          [(0.012, 0.012), (0.019, 0.019), (0.023, 0.023)], V(0, 1, 0), seg=8)
    quaste = objekt('Hut_Quaste', bm, ['schaerpe'])
    for ob in (hut, quaste):
        starr(ob, skelett, 'head')
    return [hut, quaste]


BUCH_L, BUCH_B, BUCH_D = 0.250, 0.185, 0.052       # Laenge am Ruecken, Breite, Dicke


def buch_lage():
    """Geschlossenes Buch in der linken Hand (Ruhehaltung): liegt an der Handflaeche, die Hand
    fasst es unten, es ragt nach vorn oben. Liefert Mitte und Achsen (Breite, Dicke, Laenge)."""
    schulter, ellbogen, hand, d, f = arm_punkte(1)
    aussen = f.cross(V(0, -1, 0)).normalized()               # Handruecken
    vorn = aussen.cross(f).normalized()                      # Daumenseite
    a = math.radians(58)
    lang = (-f * math.cos(a) + vorn * math.sin(a)).normalized()
    breit = aussen.cross(lang).normalized()
    faust = hand + f * 0.056
    mitte = faust - aussen * (0.034 + BUCH_D / 2) + lang * 0.060 - breit * 0.020
    return mitte, Matrix((breit, aussen, lang)).transposed()


def buch_bauen():
    """Geschlossenes Buch. Haengt an keinem Knochen: die Figur stellt es je Bild an die linke
    Hand oder laesst es fliegen (fx buch_hoch, buch_dreh)."""
    mitte, dreh = buch_lage()
    bm = bmesh.new()
    quader(bm, mitte, (BUCH_B, BUCH_D, BUCH_L), dreh, mat=0)                                        # Deckel
    quader(bm, mitte + dreh @ V(0.012, 0, 0), (BUCH_B - 0.012, BUCH_D - 0.016, BUCH_L + 0.004), dreh, mat=1)   # Seiten an drei Kanten
    quader(bm, mitte + dreh @ V(-BUCH_B / 2 + 0.010, 0, 0), (0.024, BUCH_D + 0.006, BUCH_L + 0.002), dreh, mat=2)   # Ruecken
    ob = objekt('Buch', bm, ['buch', 'seiten', 'buch_dunkel'], glatt=False)
    return ob, mitte


def buch_offen_bauen():
    """Aufgeschlagenes Buch, gebaut um den Ursprung: der Leser steht bei +y und schaut nach -y,
    die Seiten liegen links und rechts des Rueckens leicht hochgeklappt. Nur beim Predigen zu sehen."""
    bm = bmesh.new()
    for s in (1, -1):
        kipp = Matrix.Rotation(math.radians(-14 * s), 3, 'Y')
        quader(bm, kipp @ V(s * BUCH_B / 2, 0, 0.000), (BUCH_B, BUCH_L, 0.010), kipp, mat=0)             # Deckel
        quader(bm, kipp @ V(s * (BUCH_B / 2 - 0.004), 0, 0.016), (BUCH_B - 0.014, BUCH_L - 0.018, 0.024), kipp, mat=1)   # Seiten
    quader(bm, V(0, 0, -0.004), (0.026, BUCH_L + 0.002, 0.012), mat=2)                                   # Ruecken
    ob = objekt('Buch_offen', bm, ['buch', 'seiten', 'buch_dunkel'], glatt=False)
    ob.hide_render = True
    return ob


def buch_stellen(buch, buch_mitte, offen):
    """Liefert die Funktion, die beide Buecher nach jeder Haltung stellt."""
    def nach(fig, p):
        fx = dict(bewegung.FX)
        fx.update(p.fx)
        m = fig.starr('hand.L')
        if fx['buch_hoch'] or fx['buch_dreh']:
            c = m @ buch_mitte + V(0, 0, fx['buch_hoch'])
            quer = fig.G(p, 'chest') @ V(1, 0, 0)
            m = (Matrix.Translation(c) @ Matrix.Rotation(math.radians(-fx['buch_dreh']), 4, quer)
                 @ Matrix.Translation(-(m @ buch_mitte)) @ m)
        buch.matrix_world = m
        # das offene Buch liegt auf der Hand, zum Leser geneigt, und folgt der Drehung der Brust
        vorn = fig.G(p, 'chest') @ V(0, -1, 0)
        faust = fig.lage('hand.L') @ V(0, 0.056, 0)
        offen.matrix_world = (Matrix.Translation(faust + V(0, 0, 0.050)) @ Matrix.Rotation(math.atan2(vorn.x, -vorn.y), 4, 'Z')
                              @ Matrix.Rotation(math.radians(-32), 4, 'X'))
    return nach


# =============================================================================
# Bilder
# =============================================================================

KONTUR = (0.09, 0.07, 0.11)
GRUND = (0.42, 0.50, 0.38)
STAMM_FARBEN = {'blau': (0.35, 0.55, 1.0), 'rot': (1.0, 0.3, 0.25), 'gelb': (1.0, 0.9, 0.35)}     # Unit.TRIBE_COLORS
ANSICHTEN = (0, 180, -90, 90, -45, 45, -135, 135)      # vorn, hinten, rechts, links, vorn rechts, vorn links, hinten rechts, hinten links
ZELLE_B, ZELLE_H = 64, 96
if EINHEIT in tiere.ZELLEN:     # Tiere haben ihre eigene Zellgroesse (Hirsche quer, Affe klein)
    ZELLE_B, ZELLE_H = tiere.ZELLEN[EINHEIT]
PX_JE_M, RAND_UNTEN, KAMERA_HOEHE, FACH = 46.0, 7.0, 22.0, 8
if EINHEIT == 'harpie_fein' and MODUS == 'sheets':
    PX_JE_M = 41.5  # Die Federhaube muss auch beim Aufrichten in die Zelle passen.
# Ein Kameramassstab pro Clip, gemessen an der weitesten Ausladung von
# Fluegeln und Schwanz ueber alle Posen und Richtungen (30 px je Seite).
CLIP_PX_JE_M = {('harpie_fein', 'fly'): 32.94708542723436,
                ('drachenmaid_anmut', 'sit'): 42.003514560087886}
if EINHEIT in tiere.ZELLEN:     # Tiere: der Fusspunkt liegt hoeher (die Hufe nahe der Kamera reichen tiefer)
    RAND_UNTEN = tiere.FUSS_PX
TMP = os.path.join(BILDER, '_tmp_%s.png' % LAUF)


def szene_vorbereiten():
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'MATERIAL'
    sh.show_shadows = False
    sh.show_specular_highlight = False
    sh.show_cavity = True
    sh.cavity_type = 'BOTH'
    sh.cavity_ridge_factor = 0.0
    sh.cavity_valley_factor = 1.0
    sh.curvature_ridge_factor = 0.0
    sh.curvature_valley_factor = 1.2
    sh.show_object_outline = False
    sc.display.render_aa = '8'
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.render.image_settings.compression = 0
    sc.view_settings.view_transform = 'Standard'
    try:
        sc.view_settings.look = 'None'
    except Exception:
        pass
    kam = bpy.data.cameras.new('Kamera')
    kam.type = 'ORTHO'
    ob = bpy.data.objects.new('Kamera', kam)
    sc.collection.objects.link(ob)
    sc.camera = ob
    return ob


def kamera_stellen(kam, drehung, hoehe, ziel, massstab, px):
    """drehung 0 = Kamera vor der Figur, -90 = auf ihrer rechten Seite (wie VIEW_YAW im Spielwerkzeug)."""
    y, e = math.radians(drehung), math.radians(hoehe)
    weg = V(math.sin(y) * math.cos(e), -math.cos(y) * math.cos(e), math.sin(e))
    kam.location = ziel + weg * 12.0
    kam.rotation_euler = (-weg).to_track_quat('-Z', 'Y').to_euler()
    kam.data.ortho_scale = massstab
    kam.data.clip_start, kam.data.clip_end = 0.1, 40.0
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = px
    sc.render.resolution_percentage = 100


def kamera_zelle(kam, drehung, hoehe, massstab=PX_JE_M):
    """Kamera fuer eine Spielzelle: der Fusspunkt der Figur liegt RAND_UNTEN ueber der Zellmitte unten."""
    y, e = math.radians(drehung), math.radians(hoehe)
    weg = V(math.sin(y) * math.cos(e), -math.cos(y) * math.cos(e), math.sin(e))
    hoch = (V(0, 0, 1) - weg * weg.z).normalized()
    groesse = ZELLE_H / massstab
    kamera_stellen(kam, drehung, hoehe, hoch * (groesse * 0.5 - RAND_UNTEN / massstab), groesse, (ZELLE_B * FACH, ZELLE_H * FACH))


# Leichen: Kamerahoehe und Lage des Fusspunkts im Querbild. Das Spiel dreht die Zelle um 90 Grad
# und haengt ihre Mittelachse 0,18 m ueber den Fusspunkt der Einheit (UnitRenderer: halbe
# Zellbreite 0,48 m - LIE_DROP_M 0,30 m); bei 0,015 m je Bildpunkt waeren das 12 px. Hier 9: die
# Leiche liegt damit 4,5 cm hoeher, dafuer bleibt unten Platz fuer Arm, Schild und Waffe auf der
# Kameraseite.
# Im Flug dreht sich die Figur um die Hochachse; zeigt sie zur Kamera oder von ihr weg, reicht
# sie am weitesten nach oben und unten. Ihre Lage im Querbild misst flug_tief je Sheet so aus,
# dass alle Bilder zusammen mittig liegen.
# Der Flug ist etwas flacher aufgenommen (FLUG_HOEHE), sonst passt die Figur der Laenge nach
# nicht in die 64 px, wenn sie zur Kamera zeigt.
LIEGE_HOEHE, LIEGE_TIEF, FLUG_HOEHE = 32.0, 9.0, 28.0


def flug_tief(figur, name, c):
    """So viele Bildpunkte muss der Fusspunkt unter und links der Mitte des Querbilds liegen,
    damit die Figur ueber alle Bilder des Sheets mittig steht (sie dreht sich um die Huefte,
    und die liegt nicht in der Mitte zwischen Kopf, Fuessen und Waffe). Liefert (tief, links,
    Hoehe und Breite aller Bilder zusammen in px)."""
    e = math.radians(FLUG_HOEHE)
    lo, hi, xlo, xhi = 1e9, -1e9, 1e9, -1e9
    for i in range(c['n']):
        figur.setzen(bewegung.bild(figur, c, name, i))
        pk = figur.punkte()
        v = pk[:, 1] * math.sin(e) + pk[:, 2] * math.cos(e)          # Hoehe im Bild
        lo, hi = min(lo, float(v.min())), max(hi, float(v.max()))
        xlo, xhi = min(xlo, float(pk[:, 0].min())), max(xhi, float(pk[:, 0].max()))
    return (hi + lo) / 2 * PX_JE_M, (xhi + xlo) / 2 * PX_JE_M, (hi - lo) * PX_JE_M, (xhi - xlo) * PX_JE_M


def kamera_liegend(kam, hoehe, tief, links=0.0):
    """Kamera fuer eine liegende Figur: Querformat (96 x 64), von vorn schraeg oben; der
    Fusspunkt der Einheit liegt tief px unter und links px links der Bildmitte."""
    e = math.radians(hoehe)
    weg = V(0.0, -math.cos(e), math.sin(e))
    hoch = (V(0, 0, 1) - weg * weg.z).normalized()
    ziel = hoch * (tief / PX_JE_M) + V(links / PX_JE_M, 0, 0)
    kamera_stellen(kam, 0.0, hoehe, ziel, ZELLE_H / PX_JE_M, (ZELLE_H * FACH, ZELLE_B * FACH))


def aufnehmen(pfad):
    bpy.context.scene.render.filepath = pfad
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(pfad)
    w, h = img.size
    a = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1].copy()            # Zeile 0 = oben


def _srgb(name):
    h = FARBEN[name].lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


def ohne_pelzgrenzen(rgb, gruppen=(PELZ,)):
    """Fuer die Liniensuche gelten alle Felltoene als eine Farbe, auch ihre Mischungen an
    geglaetteten Kanten (alles nahe der Strecke dunkel - mittel - hell im Farbraum). gruppen:
    mehrere solche Farbfolgen (OHNE_GRENZEN), jede fuer sich."""
    aus = rgb.copy()
    for namen in gruppen:
        pkte = [_srgb(n) for n in namen]
        nah = np.zeros(rgb.shape[:2], dtype=bool)
        for a, b in zip(pkte, pkte[1:]):
            ab = b - a
            t = np.clip(((rgb - a) * ab).sum(axis=2) / float((ab * ab).sum()), 0.0, 1.0)
            nah |= np.abs(rgb - (a + t[:, :, None] * ab)).max(axis=2) < 0.02
        aus[nah] = pkte[1]
    return aus


def aufnehmen_comic(pfad, linie):
    """Comic-Bild aus zwei Durchgaengen: flache Materialfarben, dazu das Licht auf Weiss in
    Stufen (Schatten, Grundton, Glanz). Wo zwei Farben aneinanderstossen, eine dunkle Linie
    (linie = Breite in Bildpunkten, 0 = keine). Liefert das Bild (das Tuch fast weiss) und die
    Maske der Stammesfarbe (1 = Tuch) und die Maske der Flammen. Flammen leuchten selbst: sie
    bekommen keine Lichtstufen und keine Linien."""
    if FLAMMEN:
        weg = bpy.context.scene.camera.rotation_euler.to_matrix() @ V(0, 0, 1)
        for fl in FLAMMEN:
            fl.richten(weg)
    sh = bpy.context.scene.display.shading
    sh.light, sh.color_type, sh.show_cavity = 'FLAT', 'MATERIAL', False
    flach = aufnehmen(pfad)
    sh.light, sh.color_type, sh.show_cavity = 'STUDIO', 'SINGLE', True
    sh.single_color = (1.0, 1.0, 1.0)
    licht = aufnehmen(pfad)[:, :, :3].mean(axis=2)
    drin = flach[:, :, 3] > 0.5
    maske = (np.abs(flach[:, :, :3] - _srgb(STAMMESFARBE)).max(axis=2) < 0.03) & drin
    glut = np.zeros(drin.shape, dtype=bool)
    if FLAMMEN:
        for n in GLUT:
            glut |= np.abs(flach[:, :, :3] - _srgb(n)).max(axis=2) < 0.03
        glut &= drin
    if not drin.any():
        return flach, maske.astype(np.float32), glut.astype(np.float32)
    if not _gemessen:
        _gemessen.append(1)
        log('  Licht (10/50/80/95 %%): %s' % ' '.join('%.2f' % v for v in np.percentile(licht[drin], (10, 50, 80, 95))))
    stufen = np.ones_like(licht)
    stufen[licht < 0.80 * LICHT_BEZUG] = 0.76
    stufen[licht < 0.50 * LICHT_BEZUG] = 0.55
    stufen[licht > 1.10 * LICHT_BEZUG] = 1.07
    stufen[glut] = 1.0
    aus = flach.copy()
    aus[maske, :3] = TUCH_HELL
    aus[:, :, :3] = np.clip(aus[:, :, :3] * stufen[:, :, None], 0.0, 1.0)
    if linie:
        kante = np.zeros(drin.shape, dtype=bool)
        fl = ohne_pelzgrenzen(flach[:, :, :3], OHNE_GRENZEN[EINHEIT]) if EINHEIT in OHNE_GRENZEN else flach[:, :, :3]
        dx = (np.abs(fl[:, 1:] - fl[:, :-1]).max(axis=2) > 0.06) & drin[:, 1:] & drin[:, :-1]
        dy = (np.abs(fl[1:] - fl[:-1]).max(axis=2) > 0.06) & drin[1:] & drin[:-1]
        kante[:, 1:] |= dx
        kante[1:] |= dy
        kante = weiten(kante, linie - 1) & drin
        if FLAMMEN:
            kante &= ~weiten(glut, linie + 1)
        aus[kante, :3] = aus[kante, :3] * 0.30 + np.array(KONTUR, dtype=np.float32) * 0.70
    return aus, maske.astype(np.float32), glut.astype(np.float32)


# Helligkeit einer voll beleuchteten weissen Flaeche im Licht-Durchgang. Fest, damit alle
# Bilder einer Animation gleich gestuft sind (gemessen: 80. Perzentil der Ruhepose).
LICHT_BEZUG = 0.65
_gemessen = []


def toenen(bild, maske, ton):
    """Stammesfarbe wie im Spiel: Farbe * mix(1, Ton, Maske)."""
    aus = bild.copy()
    t = np.array(ton, dtype=np.float32)
    aus[:, :, :3] *= 1.0 + (t - 1.0) * maske[:, :, None]
    return aus


def speichern(pfad, bild):
    h, w = bild.shape[:2]
    if bild.shape[2] == 3:
        bild = np.concatenate([bild, np.ones((h, w, 1), dtype=bild.dtype)], axis=2)
    png_schreiben(pfad, (np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8))


def png_schreiben(pfad, a):
    """a: uint8, (h, w, 4) RGBA oder (h, w) Graustufen."""
    h, w = a.shape[:2]
    farbtyp = 6 if a.ndim == 3 else 0
    roh = b''.join(b'\x00' + a[y].tobytes() for y in range(h))

    def stueck(typ, daten):
        return struct.pack('>I', len(daten)) + typ + daten + struct.pack('>I', zlib.crc32(typ + daten) & 0xffffffff)
    with open(pfad, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + stueck(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, farbtyp, 0, 0, 0))
                + stueck(b'IDAT', zlib.compress(roh, 9)) + stueck(b'IEND', b''))


def weiten(maske, n):
    for _ in range(n):
        m = maske.copy()
        m[1:] |= maske[:-1]
        m[:-1] |= maske[1:]
        m[:, 1:] |= maske[:, :-1]
        m[:, :-1] |= maske[:, 1:]
        maske = m
    return maske


def mit_kontur(bild, breite, grund=GRUND, glut=None):
    """Legt die Figur mit dunkler Aussenlinie auf den Grund (um Flammen ist die Linie rot)."""
    alpha = bild[:, :, 3:4]
    aus = np.empty(bild.shape[:2] + (3,), dtype=np.float32)
    aus[:] = grund
    if breite:
        aus[weiten(bild[:, :, 3] > 0.5, breite)] = KONTUR
        if glut is not None and glut.any():
            aus[weiten(glut > 0.5, breite)] = GLUT_KONTUR
    return bild[:, :, :3] * alpha + aus * (1 - alpha)


def zelle_rendern(kam, drehung, hoehe, liegt=False, tief=LIEGE_TIEF, links=0.0, massstab=PX_JE_M):
    """Eine Spielzelle: Farbe (uint8 RGBA, Alpha hart, 1 px Kontur), Maske (uint8), Raender.
    liegt: quer gerendert und gegen den Uhrzeigersinn in die Zelle gedreht (rechts im Querbild
    ist oben in der Zelle); das Spiel dreht die Zelle im Uhrzeigersinn zurueck."""
    if liegt:
        kamera_liegend(kam, hoehe, tief, links)
    else:
        kamera_zelle(kam, drehung, hoehe, massstab)
    a, m, g = aufnehmen_comic(TMP, 3)
    alpha = a[:, :, 3]
    form = (ZELLE_B, FACH, ZELLE_H, FACH) if liegt else (ZELLE_H, FACH, ZELLE_B, FACH)
    al = alpha.reshape(form).mean(axis=(1, 3))
    farbe_k = (a[:, :, :3] * alpha[:, :, None]).reshape(form + (3,)).mean(axis=(1, 3))
    maske_k = (m * alpha).reshape(form).mean(axis=(1, 3))
    glut_k = (g * alpha).reshape(form).mean(axis=(1, 3))
    if liegt:
        al, farbe_k, maske_k, glut_k = np.rot90(al), np.rot90(farbe_k), np.rot90(maske_k), np.rot90(glut_k)
    drin = al >= 0.5
    zelle = np.zeros((ZELLE_H, ZELLE_B, 4), dtype=np.uint8)
    maske = np.zeros((ZELLE_H, ZELLE_B), dtype=np.uint8)
    teiler = np.maximum(al, 1e-4)
    zelle[drin, :3] = np.clip(farbe_k[drin] / teiler[drin][:, None] * 255 + 0.5, 0, 255).astype(np.uint8)
    zelle[drin, 3] = 255
    maske[drin] = np.clip(maske_k[drin] / teiler[drin] * 255 + 0.5, 0, 255).astype(np.uint8)
    rand = weiten(drin, 1) & ~drin
    zelle[rand, :3] = (np.array(KONTUR) * 255).astype(np.uint8)
    zelle[rand, 3] = 255
    if FLAMMEN:
        heiss = rand & weiten(drin & (glut_k > 0.5 * teiler), 1)
        zelle[heiss, :3] = (np.array(GLUT_KONTUR) * 255).astype(np.uint8)
    zeilen, spalten = np.nonzero(drin.any(axis=1))[0], np.nonzero(drin.any(axis=0))[0]
    if len(zeilen) == 0:
        return zelle, maske, None
    return zelle, maske, (int(zeilen[0]), ZELLE_H - 1 - int(zeilen[-1]), int(spalten[0]), ZELLE_B - 1 - int(spalten[-1]))


def auf_grund(zelle, maske, ton):
    """Zelle wie im Spiel getoent auf dem Vorschaugrund (float RGB)."""
    f = zelle.astype(np.float32) / 255.0
    f = toenen(f, maske.astype(np.float32) / 255.0, ton)
    aus = np.empty(f.shape[:2] + (3,), dtype=np.float32)
    aus[:] = GRUND
    a = f[:, :, 3:4]
    return f[:, :, :3] * a + aus * (1 - a)


def entwurf_bilder(name, kam, ton='blau'):
    """Vier grosse Ansichten wie in der Vorlage und die acht Ansichten in Spielgroesse,
    der Lendenschurz in einer Stammesfarbe."""
    teile = []
    for drehung in (35, 145, 90, 0):                 # schraeg vorn, schraeg hinten, Seite, vorn
        if EINHEIT in tiere.ARTEN:                   # Tiere quer (tiere.ENTWURF: Bildmitte, Massstab)
            mitte, mass = tiere.ENTWURF[EINHEIT]
            kamera_stellen(kam, drehung, 8, mitte, mass, (2000, 1400))
        else:
            hoch = EINHEIT in ('drachenmaid_natur', 'drachenmaid_anmut')    # Kragenspitzen
            kamera_stellen(kam, drehung, 8, V(0, -0.05, 0.98 if hoch else 0.90), 2.26 if hoch else 2.10, (1400, 2000))
        a, m, g = aufnehmen_comic(TMP, 4)
        gross = mit_kontur(toenen(a, m, STAMM_FARBEN[ton]), 6, glut=g)
        h, w = gross.shape[0] // 2, gross.shape[1] // 2
        teile.append(gross.reshape(h, 2, w, 2, 3).mean(axis=(1, 3)))
    speichern(os.path.join(BILDER, name + '_entwurf.png'), np.concatenate(teile, axis=1))
    reihen = []
    for farbton in ('blau', 'rot'):
        zellen = []
        for drehung in ANSICHTEN:
            zelle, maske, rand = zelle_rendern(kam, drehung, KAMERA_HOEHE)
            zellen.append(auf_grund(zelle, maske, STAMM_FARBEN[farbton]))
            if farbton == 'blau':
                log('  Spielgroesse %4d: Figur %d px hoch, Rand oben %d, unten %d, links %d, rechts %d px' % (
                    drehung, ZELLE_H - rand[0] - rand[1], *rand))
        reihen.append(np.concatenate(zellen, axis=1))
    bild = np.concatenate(reihen, axis=0)
    speichern(os.path.join(BILDER, name + '_spielgroesse_x5.png'), bild.repeat(5, axis=0).repeat(5, axis=1))


# =============================================================================
# Sheets
# =============================================================================

def sheets_rendern(name, figur, kam, auswahl):
    """Schreibt die Sheets nach sheets/<ordner im spiel>/: <anim>.png, <anim>_mask.png, manifest.json."""
    ziel = os.path.join(BASIS, 'sheets', ORDNER_IM_SPIEL[name])
    os.makedirs(ziel, exist_ok=True)
    clips = [c for c in bewegung.CLIPS[name] if not auswahl or c['name'] in auswahl]
    for c in clips:
        beginn = time.time()
        n = c['n']
        art = c['art']
        zeilen = 1 if art else len(ANSICHTEN)
        farbe_s = np.zeros((zeilen * ZELLE_H, n * ZELLE_B, 4), dtype=np.uint8)
        maske_s = np.zeros((zeilen * ZELLE_H, n * ZELLE_B), dtype=np.uint8)
        figur.zeigen(c['zeigen'])
        massstab = CLIP_PX_JE_M.get((name, c['name']), PX_JE_M)
        tief, links = LIEGE_TIEF, 0.0
        if art == 'flug':
            tief, links, hoch_px, breit_px = flug_tief(figur, name, c)
            log('  %-11s Fusspunkt %.1f px unter und %.1f px links der Bildmitte; alle Bilder zusammen %.0f x %.0f von %d x %d px' % (
                c['name'], tief, links, breit_px, hoch_px, ZELLE_H, ZELLE_B))
        eng, hoehen, schub = [], [], []
        for i in range(n):
            figur.setzen(bewegung.bild(figur, c, name, i))
            schub.append('%d/%d' % (round(figur.schub.x * 100), round(figur.schub.y * 100)))
            if art:                             # 'liegt' (Leiche) oder 'flug'
                sichten = [(0.0, FLUG_HOEHE if art == 'flug' else LIEGE_HOEHE)]
            else:
                sichten = [(d, KAMERA_HOEHE) for d in ANSICHTEN]
            for r, (drehung, hoehe) in enumerate(sichten):
                zelle, maske, rand = zelle_rendern(kam, drehung, hoehe, bool(art), tief, links, massstab)
                farbe_s[r * ZELLE_H:(r + 1) * ZELLE_H, i * ZELLE_B:(i + 1) * ZELLE_B] = zelle
                maske_s[r * ZELLE_H:(r + 1) * ZELLE_H, i * ZELLE_B:(i + 1) * ZELLE_B] = maske
                if rand is None:
                    eng.append('Bild %d Zeile %d LEER' % (i + 1, r + 1))
                    continue
                hoehen.append(ZELLE_H - rand[0] - rand[1])
                # oben, links, rechts: 1 px fuer die Kontur und 1 px Luft (sheets_pruefen.py meldet
                # schon die Kontur am Rand); unten darf ein Fuss an den Rand
                if min(rand[0], rand[2], rand[3]) < 2 or (art and rand[1] < 2):
                    eng.append('Bild %d Zeile %d ANGESCHNITTEN (oben %d, links %d, rechts %d)' % (i + 1, r + 1, rand[0], rand[2], rand[3]))
        png_schreiben(os.path.join(ziel, c['name'] + '.png'), farbe_s)
        png_schreiben(os.path.join(ziel, c['name'] + '_mask.png'), maske_s)
        log('  %-11s %d Bilder x %d Zeilen, Figur %d bis %d px hoch, %.0f s, eingepasst (cm quer/laengs) %s%s' % (
            c['name'], n, zeilen, min(hoehen), max(hoehen), time.time() - beginn, ' '.join(schub),
            ''.join('\n      ' + t for t in eng)))
    figur.zeigen({})
    # Manifest: fps aller Sheets dieser Einheit (auch der nicht neu gerechneten)
    anims = {}
    for c in bewegung.CLIPS[name]:
        if c['fps']:
            anims[c['name']] = {'fps': c['fps']}
    for k, v in bewegung.MANIFEST_MEHR.items():
        if name not in tiere.ARTEN:      # Tiere haben nur ihre eigenen Sheets
            anims[k] = {'fps': v}
    with open(os.path.join(ziel, 'manifest.json'), 'w', encoding='utf-8') as f:
        kopf = {'frame_width': ZELLE_B, 'frame_height': ZELLE_H}
        if PX_JE_M != 46.0:
            kopf['draw_scale'] = round(46.0 / PX_JE_M, 6)
        for (figur_name, clip_name), massstab in CLIP_PX_JE_M.items():
            if name == figur_name:
                anims[clip_name]['draw_scale'] = round(46.0 / massstab, 6)
        if name in tiere.ARTEN:
            kopf['foot_px'] = RAND_UNTEN        # Fusspunkt ueber dem unteren Zellrand (AnimalRenderer)
        kopf['anims'] = anims
        f.write(json.dumps(kopf, indent=2) + '\n')


# =============================================================================
# Einheiten
# =============================================================================

def figur_bauen(name):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    log(name)
    if MODUS == 'menue' and name in rute_menue.FORM:     # im Kampagnenmenue haengt die Rute, siehe rute_menue.py
        rute_menue.einschalten(name, sys.modules[__name__])
    if name in tiere.ARTEN:             # Vierbeiner mit eigener, einfacher Figur, siehe tiere.py
        tiere.E = sys.modules[__name__]
        return tiere.figur_bauen(name)
    if name == 'werwoelfin':            # eigener Koerper und eigenes Skelett, siehe wolf.py
        wolf.E = sys.modules[__name__]
        return wolf.figur_bauen()
    if name == 'werwoelfin_wild':       # Extravariante nach dem Referenzbild, siehe wolf_wild.py
        wolf.E = wolf_wild.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = wolf_wild.aufnehmen      # weiche Fellzeichnung statt Comic-Flaechen
        return wolf_wild.figur_bauen()
    if name == 'harpie':                # ebenso, siehe harpie.py
        harpie.E = sys.modules[__name__]
        return harpie.figur_bauen()
    if name == 'lamia':                 # ebenso, siehe lamia.py
        lamia.E = sys.modules[__name__]
        return lamia.figur_bauen()
    if name == 'harpie_fein':           # Vogelfrau mit Schnabel, seit 2026-12-23 auch fuer die Sheets: harpie_fein.py
        harpie.E = frau.E = harpie_fein.E = wolf_wild.E = echse_natur.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = echse_natur.aufnehmen     # Farbe und Stammesfarbe je Punkt
        return harpie_fein.figur_bauen()
    if name == 'lamia_fein':            # Schlangenkopf, seit 2026-12-24 auch fuer die Sheets: lamia_fein.py
        lamia.E = frau.E = lamia_fein.E = wolf_wild.E = echse_natur.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = echse_natur.aufnehmen     # Farbe und Stammesfarbe je Punkt
        return lamia_fein.figur_bauen()
    if name == 'fuchsmagierin':         # Statur der Werwoelfin, eigener Kopf, Rute und Robe: fuchs.py
        wolf.E = fuchs.E = sys.modules[__name__]
        return fuchs.figur_bauen()
    if name == 'fuchsmagierin_natur':   # Extravariante, realistischer: fuchs_natur.py
        fuchs_natur.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = fuchs_natur.aufnehmen    # weiche Fellzeichnung statt Comic-Flaechen
        return fuchs_natur.figur_bauen()
    if name == 'feenkoenigin':          # der Ballettschuh-Golem mit Fluegeln, siehe fee.py
        fee.E = fee_fein.E = sys.modules[__name__]
        if fee_fein.SPRITE:
            fee.FLUEGEL_BAU = fee_fein.fluegel_sprite
            return fee.figur_bauen()
        return fee_fein.figur_bauen() if fee_fein.ART else fee.figur_bauen()
    if name == 'drachenmaid':           # Echsenfrau mit kurzem Poncho, siehe echse.py
        wolf.E = fuchs.E = echse.E = sys.modules[__name__]
        return echse.figur_bauen()
    if name == 'drachenmaid_natur':     # Extravariante nach Vorlagenbildern: echse_natur.py
        wolf.E = echse.E = frau.E = wolf_wild.E = echse_natur.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = echse_natur.aufnehmen     # Farbe und Stammesfarbe je Punkt
        return echse_natur.figur_bauen()
    if name == 'drachenmaid_anmut':     # neue Variante davon: echse_anmut.py
        wolf.E = echse.E = frau.E = wolf_wild.E = echse_anmut.E = sys.modules[__name__]
        globals()['aufnehmen_comic'] = echse_anmut.aufnehmen
        return echse_anmut.figur_bauen()
    koerper = koerper_bauen()
    skelett = skelett_bauen()
    haut_binden(koerper, skelett)
    haut = Haut(koerper)
    teile = [koerper] + gesicht_bauen(haut, skelett)
    nach = []
    if name != 'priester':              # unter der Robe waere der Lendenschurz nicht zu sehen
        teile += schurz_bauen(haut, skelett)
    if name == 'feuerkrieger':
        teile.append(haar_bauen(skelett, unter_helm=True))
        teile += feuerhelm_bauen(skelett)
        flammen, stellen = flammen_bauen(teile)
        teile += flammen
        nach.append(stellen)
    elif name == 'priester':
        teile.append(haar_bauen(skelett, unter_helm=True))
        teile += hut_bauen(skelett)
        teile += robe_bauen(haut, skelett)
        buch, buch_mitte = buch_bauen()
        offen = buch_offen_bauen()
        teile += [buch, offen]
        nach.append(buch_stellen(buch, buch_mitte, offen))
    elif name == 'krieger':
        teile.append(haar_bauen(skelett, unter_helm=True))
        teile += helm_bauen(skelett)
        teile += panzer_bauen(haut, skelett)
        teile += schild_bauen(skelett)
        teile += schwert_bauen(skelett)
    elif name == 'techniker':
        teile.append(haar_bauen(skelett, unter_helm=False))
        teile += stirnband_bauen(skelett)
        teile += schuerze_bauen(haut, skelett)
        teile += stulpen_bauen(skelett)
        teile += tasche_bauen(haut, skelett)
        teile += hammer_bauen(skelett)
        teile += stamm_bauen(skelett)
        teile += bretter_bauen(skelett)
        teile += keule_bauen(skelett)
    elif name == 'brave':
        # der Brave ist die Grundfigur: Haare und Lendenschurz, sonst nichts; Stamm und Bretter nur zum Tragen
        teile.append(haar_bauen(skelett, unter_helm=False))
        teile += stamm_bauen(skelett)
        teile += bretter_bauen(skelett)
        teile += keule_bauen(skelett)
    else:
        teile.append(haar_bauen(skelett, unter_helm=False))
    log('  Teile:', ', '.join(o.name for o in teile))
    skelett.hide_render = True
    figur = bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, KNOECHEL, {o.name: o for o in teile})
    figur.nach = nach
    return figur


def posen_bilder(einheit, namen):
    """Schnelle Vorschau von Clips ohne Netzbau: -- <einheit> posen <clip,clip>. Nimmt die Figur aus dem letzten `menue`-Bau;
    je Clip bilder/posen/<einheit>_<clip>.png (Zeilen: schraeg vorn, Seite, schraeg hinten). menue:<clip> = Clip des Kampagnenmenues,
    menue:<clip>@2-4.5 nur dieser Ausschnitt in Sekunden."""
    import menue
    menue.E = sys.modules[__name__]
    figur = menue.laden(einheit)
    figur.richtungen = bewegung.RICHTUNGEN_8
    kam = szene_vorbereiten()
    bpy.context.scene.display.shading.color_type = 'VERTEX'
    figur.sk.hide_render = True
    os.makedirs(os.path.join(BILDER, 'posen'), exist_ok=True)
    for name in namen:
        if name.startswith('menue:'):
            clip_, _, teil = name[6:].partition('@')
            _, fn, dauer = [c for c in menue.CLIPS[einheit] if c[0] == clip_][0]
            von, bis = (float(x) for x in teil.split('-')) if teil else (0.0, dauer)
            haltungen = [fn(figur, von + (bis - von) * i / 10, dauer) for i in range(10)]
            figur.richtungen = bewegung.RICHTUNGEN_8[:1]
        else:
            c = [k for k in bewegung.CLIPS[einheit] if k['name'] == name][0]
            haltungen = [bewegung.bild(figur, c, einheit, i) for i in range(c['n'])]
            if c['art'] == 'flug':
                log('  %s: alle Bilder zusammen %.0f x %.0f von hoechstens 92 x 60 px' % ((name,) + flug_tief(figur, einheit, c)[:1:-1]))
        spalten, schub = [], []
        for p in haltungen:
            figur.setzen(p)
            if einheit == 'drachenmaid_anmut' and p is haltungen[0]:
                echse_anmut.linie_messen(figur, log)
            schub.append('%d/%d' % (round(figur.schub.x * 100), round(figur.schub.y * 100)))
            zeilen = []
            for drehung in (-35, -90, 145):
                kamera_stellen(kam, drehung, 8, V(0, 0, 0.95), 2.3, (220, 340))
                bpy.context.scene.render.filepath = TMP
                bpy.ops.render.render(write_still=True)
                b = bpy.data.images.load(TMP, check_existing=False)
                a = np.array(b.pixels[:], dtype=np.float32).reshape(340, 220, 4)[::-1]
                bpy.data.images.remove(b)
                zeilen.append(a[:, :, :3] * a[:, :, 3:] + np.array(GRUND, dtype=np.float32) * (1 - a[:, :, 3:]))
            spalten.append(np.concatenate(zeilen, axis=0))
        speichern(os.path.join(BILDER, 'posen', '%s_%s.png' % (einheit, name.replace(':', '_'))), np.concatenate(spalten, axis=1))
        log('  Posen', name, 'eingepasst (cm quer/laengs)', ' '.join(schub))


def main():
    os.makedirs(BILDER, exist_ok=True)
    if fee_fein.ART and not fee_fein.SPRITE and (ART_ENDUNG or MODUS != 'menue') and not (MODUS == 'menue' and ('probe' in ARGS or 'entwurf' in ARGS or 'messen' in ARGS)):
        raise RuntimeError('fein ist nur ein Entwurf: menue bau probe fein <art>')
    if ART:
        if ART_ENDUNG and not (MODUS in ('bild', 'probe') or MODUS == 'menue' and 'entwurf' in ARGS and 'clips' not in ARGS):
            raise RuntimeError('Die Art %s ist nur ein Entwurf: bild, probe oder menue bau entwurf' % ART)
        harpie_arten.waehlen(ART, FARBEN)
    if EINHEIT == 'lamia_fein' and MODUS != 'probe':       # Kopfform, auch fuer Laeufe ohne figur_bauen() (Lidachsen in den Clips)
        import lamia_arten
        lamia_arten.waehlen(lamia_arten.IM_SPIEL)
        frau.SCHNELL = True
    if MODUS in ('posen', 'handgelenke') or MODUS == 'menue' and ('clips' in ARGS or 'messen' in ARGS):       # ohne figur_bauen()
        frau.E = lamia.E = harpie.E = wolf_wild.E = lamia_fein.E = harpie_fein.E = echse_natur.E = sys.modules[__name__]
    if MODUS == 'posen' and EINHEIT != 'hirschkrieger':
        posen_bilder(EINHEIT, ARGS[2].split(','))
        log('fertig')
        return
    if MODUS == 'handgelenke':          # wie weit knicken die Handgelenke in den Clips? siehe handgelenk_messen.py
        import handgelenk_messen
        import menue
        menue.E = sys.modules[__name__]
        handgelenk_messen.messen(menue.laden(EINHEIT), EINHEIT, ARGS[2].split(',') if len(ARGS) > 2 else [], log, menue.CLIPS.get(EINHEIT, []))
        log('fertig')
        return
    if MODUS == 'probe':                # Einzelteile der feinen Figuren im Bild, siehe frau_probe.py
        import frau_probe
        modul = {'lamia_fein': lamia_fein, 'harpie_fein': harpie_fein}[EINHEIT]
        frau_probe.E = frau.E = lamia.E = harpie.E = wolf_wild.E = modul.E = sys.modules[__name__]
        frau_probe.bauen(modul, EINHEIT + ART_ENDUNG, ARGS[2].split(',') if len(ARGS) > 2 else ['kopf', 'rumpf', 'hand'])
        log('fertig')
        return
    if MODUS == 'menue' and 'clips' in ARGS:      # nur die Clips neu, siehe menue.laden()
        import menue
        menue.E = sys.modules[__name__]
        menue.exportieren(menue.laden(EINHEIT), EINHEIT)
        log('fertig')
        return
    if MODUS == 'menue' and 'messen' in ARGS:       # nur die Haende messen: menue messen [clip]
        import menue
        menue.E = sys.modules[__name__]
        menue.haende_messen(menue.laden(EINHEIT), EINHEIT)
        log('fertig')
        return
    if EINHEIT == 'hirschkrieger':      # eigene Figur mit gesichertem Bau (bau, entwurf, posen, sheets): hirschkrieger.py
        frau.E = wolf_wild.E = echse_natur.E = hirschkrieger.E = sys.modules[__name__]
        hirschkrieger.lauf(MODUS, ARGS)
        if os.path.exists(TMP):
            os.remove(TMP)
        log('fertig')
        return
    figur = figur_bauen(EINHEIT)
    if MODUS in ('sheets', 'bild', 'entwurf') and EINHEIT in ('werwoelfin_wild', 'drachenmaid_anmut', 'lamia_fein'):
        import gesichtsdetails
        gesichtsdetails.anwenden(figur, EINHEIT)
    kam = szene_vorbereiten()
    if MODUS == 'entwurf':
        figur.setzen(bewegung.P({}))
        kamera_stellen(kam, 20, 8, V(0, 0, 0.9), 2.1, (900, 1000))
        a, m, g = aufnehmen_comic(TMP, 2)
        speichern(os.path.join(BILDER, EINHEIT + '_ruhe.png'), mit_kontur(toenen(a, m, STAMM_FARBEN['blau']), 2, glut=g))
        figur.setzen(bewegung.P(tiere.stand(EINHEIT) if EINHEIT in tiere.ARTEN else bewegung.stand(EINHEIT)))
        entwurf_bilder(EINHEIT, kam)
        if EINHEIT == 'werwoelfin':
            wolf.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'werwoelfin_wild':
            wolf_wild.bein_bilder(EINHEIT, kam)
            wolf_wild.kopf_bilder(EINHEIT, kam, figur)
        elif EINHEIT == 'lamia':
            lamia.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'harpie':
            harpie.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'fuchsmagierin':
            fuchs.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'fuchsmagierin_natur':
            wolf_wild.bein_bilder(EINHEIT, kam)
            fuchs_natur.kopf_bilder(EINHEIT, kam, figur)
        elif EINHEIT == 'feenkoenigin':
            fee.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'drachenmaid':
            echse.kopf_bilder(EINHEIT, kam)
        elif EINHEIT == 'drachenmaid_natur':
            wolf_wild.bein_bilder(EINHEIT, kam)
            echse_natur.kopf_bilder(EINHEIT, kam, figur)
        elif EINHEIT == 'drachenmaid_anmut':
            echse_anmut.linie_messen(figur, log)
            echse_anmut.kopf_bilder(EINHEIT, kam, figur)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BASIS, 'werkbank', EINHEIT + '.blend'))
    elif MODUS == 'sheets':
        sheets_rendern(EINHEIT, figur, kam, ARGS[2].split(',') if len(ARGS) > 2 else None)
    elif MODUS == 'bild':
        # ein Bild eines Clips gross: -- <einheit> bild <clip> <bild>; schreibt
        # bilder/<einheit>_<clip><bild>_entwurf.png, _spielgroesse_x5.png und _kopf.png
        c = [k for k in bewegung.CLIPS[EINHEIT] if k['name'] == ARGS[2]][0]
        i = int(ARGS[3]) if len(ARGS) > 3 else 0
        name = '%s_%s%d' % (EINHEIT + ART_ENDUNG, c['name'], i)
        figur.zeigen(c['zeigen'])
        figur.setzen(bewegung.bild(figur, c, EINHEIT, i))
        entwurf_bilder(name, kam)
        kopf = figur.lage('head').translation + V(0, 0, 0.05)
        teile = []
        for drehung in (0, 35, 90, 145):
            kamera_stellen(kam, drehung, 6, kopf, 0.70, (1200, 1200))
            a, m, g = aufnehmen_comic(TMP, 4)
            gross = mit_kontur(toenen(a, m, STAMM_FARBEN['blau']), 6, glut=g)
            teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
        speichern(os.path.join(BILDER, name + '_kopf.png'), np.concatenate(teile, axis=1))
    elif MODUS == 'menue':              # 3D-Modell mit Clips fuer das Kampagnenmenue, siehe menue.py
        import menue
        menue.E = sys.modules[__name__]
        menue.exportieren(figur, EINHEIT)
    else:
        raise RuntimeError('Modus unbekannt: ' + MODUS)
    if os.path.exists(TMP):
        os.remove(TMP)
    log('fertig')


try:
    os.makedirs(os.path.join(BASIS, 'werkbank'), exist_ok=True)
    main()
except Exception:
    log(traceback.format_exc())
    log('ABBRUCH')
finally:
    _log.close()
