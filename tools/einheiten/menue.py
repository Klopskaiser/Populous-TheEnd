# -*- coding: utf-8 -*-
"""Schamaninnen als 3D-Modell fuer das Kampagnenmenue (seit 2026-12-22).

    blender-launcher.exe --background --factory-startup --python einheit_bauen.py -- werwoelfin_wild menue
    ... -- werwoelfin_wild menue clips      nur die Clips neu (Figur vom letzten vollen Bau, werkbank/menue_*.blend)

Nimmt dieselbe Figur wie die Sheets (gleiche Form, gleiches Skelett) und schreibt sie mit den
Clips `idle` (Schleife), `gesture` und weiteren (CLIPS; Bewegungen in menue_clips.py) als GLB nach
assets/models/shamans/<name>.glb. Das Fell zeichnet im Spiel shaders/campaign_fur.gdshader aus
Schalen; was es dafuer braucht, steht im Netz des Koerpers:

    COLOR_0      Fellfarbe (linear), an den Grenzen der Felltoene weich
    TEXCOORD_0   Ruhelage x, y (glTF kippt v: der Exporter schreibt 1 - y)
    TEXCOORD_1   Ruhelage z und Laenge der Haare (0 .. 1, 1 = die laengsten)

Alles andere (Gesicht, Krallen, Schmuck) behaelt seine Materialien aus einheit_bauen.py.
"""
import importlib
import json
import math
import os
import sys

import numpy as np
import bpy
from mathutils import Quaternion, Vector
from mathutils.kdtree import KDTree

import bewegung as B
import fee_gelenke as FG
import fee_menue as FM
import fuchsfeuer as FF
import drache_menue as DM
import lamia_menue as LM
import menue_clips as M
import rute_menue as R
from bewegung import P, pose, rumpf, fuesse, bein

E = None                    # einheit_bauen, von dort gesetzt
ZIEL = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'models', 'shamans'))
FPS = 24
ANTEIL = 0.34               # so viel bleibt vom feinen Netz (141.000 Punkte) uebrig
PUNKTE_WILD = 48000         # wilde Werwoelfin: so viele Punkte wie die andere, auch wenn der Kopf feiner gebaut ist
WEICH = 7                   # Runden, die die Grenzen der Felltoene verwischen
SPIELERFARBE = '#3F6FE0'    # Halsband und Armreife: der Spieler ist Blau
DATEI = {'werwoelfin': 'werewolf', 'werwoelfin_wild': 'werewolf_wild', 'fuchsmagierin_natur': 'fox_mage',
         'lamia': 'lamia', 'lamia_fein': 'lamia', 'harpie': 'harpy', 'harpie_fein': 'harpy', 'drachenmaid': 'dragon_maid', 'drachenmaid_natur': 'dragon_maid', 'drachenmaid_anmut': 'dragon_maid_graceful', 'feenkoenigin': 'fairy_queen'}
FELL = ('werwoelfin', 'werwoelfin_wild', 'fuchsmagierin_natur')     # die anderen haben Haut, Schuppen oder Federn: haut_vorbereiten()
PUNKTE_HAUT = 60000


# =============================================================================
# Clips
# =============================================================================

def _w(t, dauer, takte, phase=0.0):
    return math.sin(2 * math.pi * (takte * t / dauer + phase))


def wolf_idle(fig, t, dauer):
    """Steht wachsam: atmet, verlagert das Gewicht, sieht sich um, die Rute schwingt nach."""
    from wolf_clips import hals, rute, arme
    atem = 0.5 + 0.5 * _w(t, dauer, 3, -0.25)
    wiege = _w(t, dauer, 1)
    blick = fig.folge([(0.0, pose({'neck': [(B.Z, 0)]})), (0.18, pose({'neck': [(B.Z, 13)]})), (0.40, pose({'neck': [(B.Z, 13)]})),
                       (0.56, pose({'neck': [(B.Z, -15)]})), (0.80, pose({'neck': [(B.Z, -15)]})), (1.0, pose({'neck': [(B.Z, 0)]}))],
                      t / dauer).L['neck']
    dreh = math.degrees(2 * math.atan2(blick.z, blick.w))
    wedel = 9.0 * _w(t, dauer, 2, 0.1)
    return pose(
        fuesse(l_seit=0.025, r_seit=0.035, l_vor=0.07, r_vor=-0.05),
        rumpf(vor=2.0 - 2.4 * atem, dreh=3.0 * wiege, seit=1.6 * wiege, becken_seit=-1.4 * wiege,
              kopf_nick=-2.0 + 2.0 * atem, kopf_dreh=dreh),
        hals(nick=1.0 - 1.5 * atem, dreh=dreh * 0.55),
        B.arm(1, ab=19 + 2.0 * atem, vor=5 + 2.5 * wiege, beuge=24 + 3 * atem, hand_knick=6),
        B.arm(-1, ab=20 + 2.0 * atem, vor=0 - 2.5 * wiege, beuge=30 + 3 * atem, hand_knick=8),
        rute(hoch=5 + 3 * atem, seit=-22, wedel=wedel, streck=2.0 * _w(t, dauer, 2, 0.3)),
        ort=(0.016 * wiege, 0.0, -0.010 + 0.004 * atem))


def wolf_gesture(fig, t, dauer):
    """Heult den Himmel an, aus der Ruhehaltung heraus und wieder hinein."""
    from wolf_clips import hals, rute, arme
    ruhe = P(wolf_idle(fig, 0.0, 10.0))
    beine = fuesse(l_seit=0.025, r_seit=0.035, l_vor=0.07, r_vor=-0.05)
    duckt = pose(beine, rumpf(vor=9, kopf_nick=14), hals(6), arme(ab=15, vor=8, beuge=38), rute(hoch=-6, seit=-18),
                 ort=(0.0, 0.0, -0.035))
    heult = pose(beine, rumpf(vor=-11, kopf_nick=-34), hals(-20), arme(ab=30, vor=-14, beuge=28, hand_knick=-18),
                 rute(hoch=46, seit=-12, streck=6), ort=(0.0, 0.0, -0.006))
    lang = pose(beine, rumpf(vor=-14, kopf_nick=-41), hals(-24), arme(ab=33, vor=-17, beuge=24, hand_knick=-22),
                rute(hoch=52, seit=-6, streck=8), ort=(0.0, 0.0, -0.004))
    return fig.folge([(0.0, ruhe), (0.17, P(duckt)), (0.36, P(heult), 'aus'), (0.68, P(lang)), (1.0, ruhe)], t / dauer)


def _weitere(einheit, modul):
    """Einlagen aus einem eigenen Modul, nur geladen, wenn diese Figur gebaut wird."""
    return importlib.import_module(modul).CLIPS if einheit in sys.argv else []


CLIPS = {'werwoelfin': [('idle', wolf_idle, 10.0), ('gesture', wolf_gesture, 5.0)],
         'werwoelfin_wild': [('idle', M.wolf_idle, 7.0), ('idle_b', M.wolf_idle_b, 10.5), ('track', M.wolf_track, 14.0), ('stretch', M.wolf_stretch, 10.5),
                             ('gesture', M.wolf_gesture, 7.0)] + _weitere('werwoelfin_wild', 'wolf_menue'),
         'fuchsmagierin_natur': [('idle', M.fuchs_idle, 8.0), ('idle_b', M.fuchs_idle_b, 10.0), ('gesture', M.fuchs_gesture, 5.0)] + _weitere('fuchsmagierin_natur', 'fuchs_menue'),
         'lamia': [('idle', M.lamia_idle, 6.5), ('idle_b', M.lamia_idle_b, 6.5), ('gesture', M.lamia_gesture, 6.0)],
         'lamia_fein': [('idle', M.lamia_idle, 6.5), ('idle_b', LM.lamia_idle_b, 9.0), ('gesture', M.lamia_gesture, 6.0)] + LM.CLIPS,
         'harpie_fein': [('idle', M.harpie_idle, 7.0), ('idle_b', M.harpie_idle_b, 7.0), ('scratch', M.harpie_scratch, 8.5), ('gesture', M.harpie_gesture, 5.0), ('flutter', M.harpie_flutter, 6.5)] + _weitere('harpie_fein', 'harpie_menue'),
         'harpie': [('idle', M.harpie_idle, 7.0), ('idle_b', M.harpie_idle_b, 7.0), ('gesture', M.harpie_gesture, 5.0)],
         'drachenmaid': [('idle', M.drache_idle, 12.0), ('gesture', M.drache_gesture, 4.5)],
         'drachenmaid_natur': [('idle', M.drache_natur_idle, 14.0), ('gesture', M.drache_natur_gesture, 5.0)],
         'drachenmaid_anmut': DM.CLIPS,
         'feenkoenigin': [('idle', M.fee_idle, 6.0), ('idle_b', FM.fee_idle_b, FM.RUHE_B), ('gesture', M.fee_gesture, 7.0), ('wave', FM.fee_wave, 7.5), ('stretch', FM.fee_stretch, 16.5),
                          ('pirouette', FM.fee_pirouette, 10.8)] + getattr(FM, 'WEITERE', [])}


# =============================================================================
# Fell
# =============================================================================

def wolf_haarlaenge(c, gruppe):
    """Laenge der Haare (0 .. 1) nach Lage in der Ruhehaltung und staerkstem Knochen."""
    x, y, z = abs(c.x), c.y, c.z
    if gruppe.startswith('tail'):
        return 0.66 if gruppe != 'tail1' else 0.45
    if gruppe.startswith(('hand', 'toe')):
        return 0.08
    if gruppe.startswith('foot'):
        return 0.18
    if gruppe.startswith('head'):
        if z > 1.745 and x > 0.035:                 # Ohren
            return 0.10
        if y < -0.095:                              # Schnauze
            return 0.05
        if y < -0.045:                              # Gesicht um die Augen
            return 0.05 + 0.16 * (y + 0.095) / 0.050
        return 0.20 + (0.22 if x > 0.06 and z < 1.64 else 0.0)       # Backen, Nacken
    if 1.435 < z < 1.535 and x < 0.12:              # unter dem Halsband kurz, sonst verschwindet es
        return 0.03
    if gruppe.startswith(('neck', 'chest', 'shoulder')) and z > 1.20:
        vorn = max(0.0, min(1.0, (0.02 - y) / 0.08))
        mitte = max(0.0, 1.0 - x / 0.17)
        return 0.24 + 0.76 * vorn * mitte           # Halskrause und dichtes Brustfell
    if gruppe.startswith('forearm'):
        return 0.21
    if gruppe.startswith('shin'):
        return 0.18
    return 0.25


HAARLAENGE = {'werwoelfin': wolf_haarlaenge}


def unter_stoff(figur):
    """Fuchsmagierin: die Rute zum Koerper nehmen (sie bekommt dasselbe Fell) und die Haare unter der
    Robe weglassen, sonst stechen sie durch den Stoff."""
    from mathutils.bvhtree import BVHTree
    koerper, rute = figur.koerper, figur.objekte.pop('Rute')
    bpy.ops.object.select_all(action='DESELECT')
    rute.select_set(True)
    koerper.select_set(True)
    bpy.context.view_layer.objects.active = koerper
    bpy.ops.object.join()
    me = koerper.data
    baeume = [BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
              for n, o in figur.objekte.items() if n.startswith(('Robe', 'Rock', 'Guertel'))]
    haar = np.empty(len(me.vertices), dtype=np.float32)
    me.attributes['haar'].data.foreach_get('value', haar)
    kahl = 0
    for i, v in enumerate(me.vertices):
        if any(b.find_nearest(v.co, 0.020)[0] is not None for b in baeume):
            haar[i] = 0.0
            kahl += 1
    me.attributes['haar'].data.foreach_set('value', haar)
    E.log('  unter dem Stoff ohne Haare: %d von %d Punkten' % (kahl, len(haar)))


def _nachbarn_mitteln(werte, kanten, runden):
    n = len(werte)
    zahl = np.bincount(kanten.ravel(), minlength=n).astype(np.float64)
    zahl[zahl == 0] = 1
    for _ in range(runden):
        summe = np.zeros_like(werte)
        np.add.at(summe, kanten[:, 0], werte[kanten[:, 1]])
        np.add.at(summe, kanten[:, 1], werte[kanten[:, 0]])
        werte = 0.4 * werte + 0.6 * summe / zahl[:, None]
    return werte


def fell_vorbereiten(koerper, einheit):
    """Farben aus den Felltoenen der Flaechen auf die Punkte legen, das Netz ausduennen und
    Farbe, Ruhelage und Haarlaenge ins ausgeduennte Netz schreiben."""
    me = koerper.data
    n = len(me.vertices)
    ton = [np.array(E.farbe(m.name)) for m in me.materials]
    farbe, zahl = np.zeros((n, 3)), np.zeros(n)
    laenge = np.zeros((n, 1))
    fertig = 'farbe' in me.color_attributes             # wolf_wild.py legt Farbe und Haarlaenge selbst ab
    if fertig:
        roh = np.empty(n * 4, dtype=np.float32)
        me.color_attributes['farbe'].data.foreach_get('color', roh)
        farbe = roh.reshape(-1, 4)[:, :3].astype(np.float64)
        roh = np.empty(n, dtype=np.float32)
        me.attributes['haar'].data.foreach_get('value', roh)
        laenge = roh.reshape(-1, 1).astype(np.float64)
    else:
        for p in me.polygons:
            for v in p.vertices:
                farbe[v] += ton[p.material_index]
                zahl[v] += 1
        farbe /= np.maximum(zahl, 1)[:, None]
        namen = [g.name for g in koerper.vertex_groups]
        for v in me.vertices:
            g = max(v.groups, key=lambda a: a.weight)
            laenge[v.index] = HAARLAENGE[einheit](v.co, namen[g.group])
    kanten = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get('vertices', kanten)
    kanten = kanten.reshape(-1, 2)
    farbe = _nachbarn_mitteln(farbe, kanten, 1 if fertig else WEICH)
    laenge = _nachbarn_mitteln(laenge, kanten, 1 if fertig else WEICH)
    baum = KDTree(n)
    for v in me.vertices:
        baum.insert(v.co, v.index)
    baum.balance()

    m = koerper.modifiers.new('duenn', 'DECIMATE')
    m.ratio = PUNKTE_WILD / n if fertig else ANTEIL
    bpy.context.view_layer.objects.active = koerper
    koerper.modifiers.move(len(koerper.modifiers) - 1, 0)
    bpy.ops.object.select_all(action='DESELECT')
    koerper.select_set(True)
    bpy.ops.object.modifier_apply(modifier='duenn')
    me = koerper.data
    me.materials.clear()
    mat = E.material('fell') if 'fell' in bpy.data.materials else bpy.data.materials.new('campaign_fur')
    mat.name = 'campaign_fur'
    me.materials.append(mat)
    me.polygons.foreach_set('material_index', [0] * len(me.polygons))
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    for u in list(me.uv_layers):
        me.uv_layers.remove(u)
    for a in [a.name for a in me.color_attributes]:
        me.color_attributes.remove(me.color_attributes[a])
    uv0, uv1 = me.uv_layers.new(name='ruhe_xy'), me.uv_layers.new(name='ruhe_z')
    col = me.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
    quelle = [baum.find(v.co)[1] for v in me.vertices]
    for v in me.vertices:
        col.data[v.index].color = (*farbe[quelle[v.index]], 1.0)
    me.color_attributes.active_color = col
    try:
        me.color_attributes.render_color_index = 0
    except Exception:
        pass
    a, b = np.empty(len(me.loops) * 2, dtype=np.float32), np.empty(len(me.loops) * 2, dtype=np.float32)
    for l in me.loops:
        c = me.vertices[l.vertex_index].co
        a[l.index * 2], a[l.index * 2 + 1] = c.x, c.y
        b[l.index * 2], b[l.index * 2 + 1] = c.z, laenge[quelle[l.vertex_index]][0]
    uv0.data.foreach_set('uv', a)
    uv1.data.foreach_set('uv', b)
    E.log('  Fell: %d Punkte, %d Flaechen' % (len(me.vertices), len(me.polygons)))


# =============================================================================
# Haut, Schuppen, Federn
# =============================================================================

def haut_vorbereiten(figur, einheit):
    """Schamaninnen ohne Fell: die Toene des Koerpers wandern in die Punktfarbe (so sind ihre Grenzen
    weich statt gezackt), alles bekommt ein Material `koerper`. Die Feenkoenigin behaelt die Materialien
    des Golems. Freie Teile (Flammenatem) kommen nicht mit."""
    figur.nach = []
    for n in [n for n, o in figur.objekte.items() if o.parent is None]:
        bpy.data.objects.remove(figur.objekte.pop(n))
    fein = einheit == 'feenkoenigin' and E.fee_fein.ART
    for o in figur.objekte.values():
        for u in [] if fein else list(o.data.uv_layers):
            o.data.uv_layers.remove(u)
    if einheit == 'feenkoenigin':
        return
    if 'farbe' in figur.koerper.data.color_attributes:      # feine Figur (frau.py): die Farben je Punkt sind schon da
        import frau
        for o in figur.objekte.values():
            if 'maske' in o.data.color_attributes:          # echse_natur.py: Stammesfarbe je Punkt einrechnen
                import echse_natur
                echse_natur.stammesfarbe_backen(o, SPIELERFARBE)
            if 'farbe' in o.data.color_attributes:
                o.data.color_attributes['farbe'].name = 'Col'
                o.data.color_attributes.active_color = o.data.color_attributes['Col']
                if not o.data.materials[0].name.startswith('koerper'):
                    o.data.materials.clear()
                    o.data.materials.append(frau.punktfarben_material('koerper', 0.50))
                    o.data.polygons.foreach_set('material_index', [0] * len(o.data.polygons))
        return
    koerper = figur.koerper
    me = koerper.data
    n = len(me.vertices)
    ton = [np.array(E.farbe(m.name)) for m in me.materials]
    farbe, zahl = np.zeros((n, 3)), np.zeros(n)
    for p in me.polygons:
        for v in p.vertices:
            farbe[v] += ton[p.material_index]
            zahl[v] += 1
    farbe /= np.maximum(zahl, 1)[:, None]
    for a in [a.name for a in me.color_attributes]:
        me.color_attributes.remove(me.color_attributes[a])
    col = me.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
    col.data.foreach_set('color', np.concatenate([farbe, np.ones((n, 1))], axis=1).astype(np.float32).ravel())
    me.color_attributes.active_color = col
    mat = bpy.data.materials.new('koerper')
    mat.use_nodes = True
    mat.use_backface_culling = False
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    knoten = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    knoten.layer_name = 'Col'
    mat.node_tree.links.new(knoten.outputs['Color'], E.eingang(bsdf, 'Base Color'))
    E.eingang(bsdf, 'Roughness').default_value = 0.62
    me.materials.clear()
    me.materials.append(mat)
    me.polygons.foreach_set('material_index', [0] * len(me.polygons))
    if n > PUNKTE_HAUT:
        m = koerper.modifiers.new('duenn', 'DECIMATE')
        m.ratio = PUNKTE_HAUT / n
        bpy.context.view_layer.objects.active = koerper
        koerper.modifiers.move(len(koerper.modifiers) - 1, 0)
        bpy.ops.object.select_all(action='DESELECT')
        koerper.select_set(True)
        bpy.ops.object.modifier_apply(modifier='duenn')
    E.log('  Haut: %d von %d Punkten' % (len(koerper.data.vertices), n))


# =============================================================================
# Export
# =============================================================================

def _material(name, rau, metall=0.0, farbe=None, glut=0.0):
    m = bpy.data.materials.get(name)
    if m is None:
        return
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    E.eingang(bsdf, 'Roughness').default_value = rau
    E.eingang(bsdf, 'Metallic').default_value = metall
    if farbe:
        h = farbe.lstrip('#')
        E.eingang(bsdf, 'Base Color').default_value = (*(E._linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)), 1.0)
    if glut:
        E.eingang(bsdf, 'Emission Color', 'Emission').default_value = E.eingang(bsdf, 'Base Color').default_value
        E.eingang(bsdf, 'Emission Strength').default_value = glut


def _clip(figur, einheit, name, fn, dauer):
    sk = figur.sk
    sk.animation_data_create()
    akt = bpy.data.actions.new(name)
    sk.animation_data.action = akt
    bilder = int(round(dauer * FPS))
    vorher = {}
    fluegel = {n: [] for n in ('wing_up.L', 'wing_up.R', 'wing_low.L', 'wing_low.R') if n[:-2] + '2' + n[-2:] in sk.pose.bones}     # Feenkoenigin
    for i in range(bilder + 1):
        p = fn(figur, i / FPS, dauer)
        p = p if isinstance(p, B.Pose) else P(p)
        p.passen = False                        # keine Sprite-Zelle: nichts hineinschieben
        figur.zopf_t = (i / FPS, dauer, 1 / FPS)        # nur die Lamia: lamia_zopf.py laesst den Pferdeschwanz nachschwingen
        figur.setzen(p)
        for pb in sk.pose.bones:
            q = pb.rotation_quaternion.copy()
            if pb.name in vorher and vorher[pb.name].dot(q) < 0:
                q.negate()
                pb.rotation_quaternion = q
            vorher[pb.name] = q
            pb.keyframe_insert('rotation_quaternion', frame=i)
        for n, l in fluegel.items():
            l.append(figur.lage(n).to_quaternion() @ figur.ruhe[n].inverted())
        sk.pose.bones['hips'].keyframe_insert('location', frame=i)
        if 'sash_front' in sk.pose.bones:
            for n in ('sash_front', 'flap_front'):
                sk.pose.bones[n].keyframe_insert('location', frame=i)
            sk.pose.bones['sash_front'].keyframe_insert('scale', frame=i)
        if einheit == 'feenkoenigin':           # der Fuss gleitet im Knoechel, siehe fee_menue.fuss_schub
            for n in ('foot.L', 'foot.R'):
                sk.pose.bones[n].keyframe_insert('location', frame=i)
            for n in FG.NAMEN:                  # Hilfsknochen an Knoechel und Huefte
                sk.pose.bones[n].keyframe_insert('location', frame=i)
                sk.pose.bones[n].keyframe_insert('scale', frame=i)
        if FF.KNOCHEN[0] in sk.pose.bones:      # Fuchsfeuer
            FF.setzen(sk, p)
            for n in FF.KNOCHEN:
                for kanal in ('location', 'rotation_quaternion', 'scale'):
                    sk.pose.bones[n].keyframe_insert(kanal, frame=i)
        for n in ('tongue1', 'jaw'):            # die Zunge schiebt sich heraus, der Kiefer hakt aus (Pose.schub, Meter in der Ruhehaltung)
            if n in sk.pose.bones:
                sk.pose.bones[n].location = figur.ruhe[n].inverted() @ getattr(p, 'schub', {}).get(n, Vector())
                sk.pose.bones[n].keyframe_insert('location', frame=i)
    figur.zopf_t = None
    if fluegel:                                 # die Spitzen biegen sich und laufen nach
        figur.q = B.q
        for n, werte in E.fee_fein.nachschwingen(figur, fluegel, FPS).items():
            for i, d in enumerate(werte):
                sk.pose.bones[n].rotation_quaternion = figur.ruhe[n].inverted() @ d @ figur.ruhe[n]
                sk.pose.bones[n].keyframe_insert('rotation_quaternion', frame=i)
            sk.pose.bones[n].rotation_quaternion = Quaternion()
    spur = sk.animation_data.nla_tracks.new()
    spur.name = name
    streifen = spur.strips.new(name, 0, akt)
    streifen.name = name
    sk.animation_data.action = None
    spur.mute = True
    E.log('  Clip %s: %d Bilder' % (name, bilder + 1))


DISTAL = ('forearm', 'hand')                     # was nirgends eindringen darf
ARM = ('shoulder', 'upper_arm', 'forearm', 'hand', 'sec', 'prim')
MESSUNG_SCHRITT = 6                              # jedes sechste Bild (0,25 s)


def haende_messen(figur, einheit):
    """Stecken Haende oder Unterarme im Koerper, in der Kleidung oder im anderen Arm? Schreibt je Clip die
    Stellen ins Protokoll: Zeit, Seite, geschnittene Flaechen, Tiefe in mm und den getroffenen Teil.
    Nutzervorgabe 2026-12-23: kein Handclipping in den Clips des Kampagnenmenues."""
    from mathutils.bvhtree import BVHTree
    teile = []
    for name, o in figur.objekte.items():
        if name.startswith(('Auge', 'Lid', 'Wimper', 'Braue', 'Zaehne', 'Zunge', 'Stirn', 'Haarkappe', 'Fuchsfeuer', 'Gesichtsfedern')):
            continue
        me = o.data
        gruppen = [g.name for g in o.vertex_groups]
        knochen = []
        for v in me.vertices:
            g = max(v.groups, key=lambda a: a.weight, default=None)
            knochen.append(gruppen[g.group] if g else '')
        me.calc_loop_triangles()
        dreiecke = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
        me.loop_triangles.foreach_get('vertices', dreiecke)
        teile.append((name, o, np.array(knochen), dreiecke.reshape(-1, 3)))
    wahl = {}
    for s in ('.L', '.R'):
        probe, ziel = [], []
        for _, _, k, d in teile:
            ist = np.array([x.endswith(s) and x.startswith(DISTAL) for x in k])
            arm = np.array([x.endswith(s) and x.startswith(ARM) for x in k])
            probe.append(d[ist[d].all(axis=1)])
            schwanz = np.array([einheit != 'drachenmaid_anmut' and x.startswith('tail') and x[4:].isdigit() and int(x[4:]) > 6 for x in k])
            ziel.append(d[~(arm | schwanz)[d].any(axis=1)])
        wahl[s] = (probe, ziel, np.concatenate([np.char.add(teile[j][0] + ' ', teile[j][2][d[:, 0]]) for j, d in enumerate(ziel) if len(d)]))
    if einheit in R.FORM:
        gewaehlt = [c for c in CLIPS[einheit] if c[0] in E.ARGS] or CLIPS[einheit]
        R.messen(figur, gewaehlt, E.log, MESSUNG_SCHRITT, FPS)
        if 'rute' in E.ARGS:
            return 0
    if einheit == 'harpie_fein':
        M.stand_messen(figur, [c for c in CLIPS[einheit] if c[0] in E.ARGS] or CLIPS[einheit], E.log, FPS)
    if einheit == 'lamia_fein':
        if 'zopf' in E.ARGS:
            import lamia_zopf
            lamia_zopf.messen(figur, [c for c in CLIPS[einheit] if c[0] in E.ARGS] or CLIPS[einheit], E.log, FPS)
            return 0
        LM.schwanz_messen(figur, [c for c in CLIPS[einheit] if c[0] in E.ARGS] or CLIPS[einheit], E.log, FPS)
        if 'schwanz' in E.ARGS:
            return 0
    if einheit == 'drachenmaid_anmut':
        DM.schwanz_messen(figur, [c for c in CLIPS[einheit] if c[0] in E.ARGS] or CLIPS[einheit], E.log, FPS)
        if 'schwanz' in E.ARGS:
            return 0
    schlimm = 0
    nur = [a for a in E.ARGS if a in [c[0] for c in CLIPS[einheit]]]
    for name, fn, dauer in CLIPS[einheit]:
        if nur and name not in nur:
            continue
        funde = []
        for i in range(0, int(round(dauer * FPS)) + 1, MESSUNG_SCHRITT):
            p = fn(figur, i / FPS, dauer)
            p = p if isinstance(p, B.Pose) else P(p)
            p.passen = False
            figur.setzen(p)
            netze = [figur._netz(o) for _, o, _, _ in teile]
            for s, (probe, ziel, wer) in wahl.items():
                pk = [netze[j][d].reshape(-1, 3) for j, d in enumerate(probe)]
                zk = [netze[j][d].reshape(-1, 3) for j, d in enumerate(ziel)]
                pk, zk = np.concatenate(pk), np.concatenate(zk)
                lo, hi = pk.min(axis=0) - 0.03, pk.max(axis=0) + 0.03          # nur die Umgebung des Arms
                z3 = zk.reshape(-1, 3, 3)
                nah = ((z3.max(axis=1) > lo) & (z3.min(axis=1) < hi)).all(axis=1)
                z3, wer = z3[nah], wer[nah]
                if not len(z3):
                    continue
                a = BVHTree.FromPolygons(pk.tolist(), np.arange(len(pk)).reshape(-1, 3).tolist(), all_triangles=True)
                b = BVHTree.FromPolygons(z3.reshape(-1, 3).tolist(), np.arange(len(z3) * 3).reshape(-1, 3).tolist(), all_triangles=True)
                paare = a.overlap(b)
                if not paare:
                    continue
                tief = 0.0
                for q in pk[::5]:
                    ort, normale, _, weg = b.find_nearest(Vector(q), 0.08)
                    if ort is not None and (Vector(q) - ort).dot(normale) < 0:
                        tief = max(tief, weg)
                namen, zahl = np.unique(wer[[x[1] for x in paare]], return_counts=True)
                funde.append((i / FPS, s[1], len({x[0] for x in paare}), tief * 1000, namen[zahl.argmax()]))
        schlimm += len(funde)
        E.log('  Haende in %s: %s' % (name, 'frei' if not funde else '%d Stellen' % len(funde)))
        for s in 'LR':                          # aufeinanderfolgende Stellen zu einer Zeile zusammenfassen
            strecke = []
            for f in [f for f in funde if f[1] == s] + [None]:
                if strecke and (f is None or f[0] - strecke[-1][0] > 1.5 * MESSUNG_SCHRITT / FPS):
                    m = max(strecke, key=lambda a: a[3])
                    E.log('    %5.2f - %5.2f s  %s  bis %4d Flaechen, %5.1f mm bei %5.2f s  %s' % (
                        strecke[0][0], strecke[-1][0], s, max(a[2] for a in strecke), m[3], m[0], m[4]))
                    strecke = []
                if f:
                    strecke.append(f)
    return schlimm


def _zwischenstand(einheit):
    return os.path.join(E.BASIS, 'werkbank', 'menue_%s%s.blend' % (einheit, ('_entwurf' if 'entwurf' in E.ARGS else '') + E.ART_ENDUNG))


def laden(einheit):
    """Die fertig vorbereitete Figur vom letzten vollen Bau, fuer reine Arbeit an den Clips
    (-- <einheit> menue clips): das spart den Bau des Netzes."""
    bpy.ops.wm.open_mainfile(filepath=_zwischenstand(einheit))
    d = json.loads(bpy.context.scene['figur'])
    arme = {int(s): [Vector(v) for v in w] for s, w in d['arme'].items()}
    ob = bpy.data.objects
    if einheit == 'fuchsmagierin_natur':        # kommt erst hier dazu, darum auch bei -- menue clips immer neu
        FF.anlegen(ob[d['skelett']])
        d['objekte']['Fuchsfeuer'] = 'Fuchsfeuer'
    if einheit == 'feenkoenigin':               # ebenso: Gelenk im Mittelfuss fuer den Spitzenstand
        FM.mittelfuss(ob[d['skelett']], ob[d['koerper']])
        FM.handgelenke(ob[d['skelett']], ob[d['koerper']])
        E.log('  Knoechel und Huefte weich (weiteste Verschiebung m, Punkte): %s' % (FG.anlegen(ob[d['skelett']], ob[d['koerper']]),))
    if einheit == 'drachenmaid_anmut':          # ebenso: Fingerknochen und zwoelf Schwanzknochen (die Clips der Sheets brauchen vier)
        teile = {n: ob[o] for n, o in d['objekte'].items()}
        DM.finger_anlegen(ob[d['skelett']], teile)
        if E.MODUS == 'menue' or any('menue:' in a for a in E.ARGS):
            DM.schwanz_anlegen(ob[d['skelett']], teile)
    figur = B.Figur(ob[d['skelett']], ob[d['koerper']], lambda s: arme[s], *(Vector(d[n]) for n in ('huefte', 'knie', 'knoechel')),
                    {n: ob[o] for n, o in d['objekte'].items()})
    figur.richtungen = figur.richtungen[:1]
    if einheit == 'feenkoenigin':
        figur.nach.append(FM.fuesse_schieben)
    if einheit == 'lamia_fein':
        figur.nach.append(LM.schieben)
    if einheit in ('lamia_fein', 'harpie_fein', 'werwoelfin_wild', 'fuchsmagierin_natur') or 'wing_up2.L' in ob[d['skelett']].data.bones:
        figur.schulterhub = B.SCHULTERHUB
    if einheit == 'harpie_fein' and not E.ART_ENDUNG:
        import harpie_gefieder
        harpie_gefieder.bauen(figur)
    return figur


def _sichern(figur, einheit):
    a = figur.J0[1] + figur.a0[1] * figur.l1
    d = {'arme': {s: [tuple(v) for v in figur.arm_punkte(s)] for s in (1, -1)}, 'huefte': tuple(figur.J0[1]), 'knie': tuple(a),
         'knoechel': tuple(figur.A0[1]), 'skelett': figur.sk.name, 'koerper': figur.koerper.name,
         'objekte': {n: o.name for n, o in figur.objekte.items()}}
    bpy.context.scene['figur'] = json.dumps(d)
    bpy.ops.wm.save_as_mainfile(filepath=_zwischenstand(einheit), copy=True)


def vorbereiten(figur, einheit):
    if einheit == 'fuchsmagierin_natur':
        unter_stoff(figur)
    if einheit in FELL:
        fell_vorbereiten(figur.koerper, einheit)
    else:
        haut_vorbereiten(figur, einheit)
    _material('tuch', 0.80 if einheit == 'fuchsmagierin_natur' else 0.55, farbe=SPIELERFARBE)
    _material('gold', 0.28, 0.9)
    _material('nase', 0.32)
    _material('kralle', 0.35)
    _material('dunkel', 0.25)
    _material('auge', 0.15, glut=0.7)
    _material('glanz', 0.1, glut=1.0)
    for name, rau, glut in (('ww_nase', 0.30, 0.0), ('ww_kralle', 0.38, 0.0), ('ww_zahn', 0.28, 0.0), ('ww_zahnhals', 0.35, 0.0), ('ww_gaumen', 0.35, 0.0),
                            ('ww_zunge', 0.38, 0.0), ('ww_auge', 0.12, 0.0), ('ww_iris', 0.15, 0.42), ('ww_iris_rand', 0.15, 0.20), ('ww_glanz', 0.1, 1.0),
                            ('fx_borte', 0.75, 0.0), ('fn_nase', 0.30, 0.0), ('fn_kralle', 0.38, 0.0), ('fn_auge', 0.12, 0.0),
                            ('fn_iris', 0.15, 0.42), ('fn_iris_rand', 0.15, 0.20), ('fn_glanz', 0.1, 1.0),
                            ('lf_weiss', 0.18, 0.0), ('lf_iris', 0.12, 0.35), ('lf_rand', 0.12, 0.1), ('lf_pupille', 0.08, 0.0), ('lf_glanz', 0.1, 1.0), ('lf_stein', 0.10, 0.15), ('lf_zunge', 0.25, 0.08),
                            ('hf_weiss', 0.18, 0.0), ('hf_iris', 0.12, 0.30), ('hf_rand', 0.12, 0.1), ('hf_pupille', 0.08, 0.0), ('hf_glanz', 0.1, 1.0)):
        _material(name, rau, glut=glut)
    figur.richtungen = figur.richtungen[:1]     # nicht fuer die schraege Sprite-Kamera anheben
    _sichern(figur, einheit)


def exportieren(figur, einheit):
    os.makedirs(ZIEL, exist_ok=True)
    if 'clips' not in E.ARGS:
        vorbereiten(figur, einheit)
        if einheit in ('fuchsmagierin_natur', 'feenkoenigin', 'drachenmaid_anmut', 'harpie_fein'):
            figur = laden(einheit)              # auch beim Vollbau die Ergaenzungen der Werkbank anwenden
    if einheit in ('lamia_fein', 'drachenmaid_anmut', 'werwoelfin_wild'):
        import gesichtsdetails
        gesichtsdetails.anwenden(figur, einheit)
    bpy.context.scene.render.fps = FPS
    entwurf = 'entwurf' in E.ARGS                # Standbild zum Begutachten: nur Bild 1 des Idle, das Spiel bleibt unberuehrt
    nur = next((a[4:].split(',') for a in E.ARGS if a.startswith('nur=')), None) if 'probe' in E.ARGS else None     # nur=idle,wave: schnellere Probe
    for name, fn, dauer in CLIPS[einheit][:1] if entwurf else [c for c in CLIPS[einheit] if not nur or c[0] in nur]:
        _clip(figur, einheit, name, (lambda f, t, _: fn(f, 0.0, dauer)) if entwurf else fn, 2 / FPS if entwurf else dauer)
    for spur in figur.sk.animation_data.nla_tracks:
        spur.mute = False
    bpy.ops.object.select_all(action='DESELECT')
    figur.sk.hide_render = False
    figur.sk.select_set(True)
    for o in figur.objekte.values():
        o.select_set(True)
    pfad = os.path.join(E.BASIS, 'werkbank', 'entwurf_%s.glb' % (DATEI[einheit] + E.ART_ENDUNG)) if entwurf else os.path.join(ZIEL, DATEI[einheit] + '.glb')
    if 'probe' in E.ARGS:                        # volle Clips zum Begutachten, das Spiel bleibt unberuehrt
        pfad = os.path.join(E.BASIS, 'werkbank', 'probe_%s.glb' % (DATEI[einheit] + E.ART_ENDUNG))
    bpy.ops.export_scene.gltf(filepath=pfad, export_format='GLB', use_selection=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_step=1,
                              export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_texcoords=True,
                              export_normals=True, export_skins=True, export_def_bones=False, export_yup=True)
    E.log('  geschrieben: %s (%.1f MB)' % (pfad, os.path.getsize(pfad) / 1e6))
    figur.sk.animation_data_clear()
    if 'bau' not in E.ARGS:
        haende_messen(figur, einheit)
