# -*- coding: utf-8 -*-
"""Schamaninnen als 3D-Modell fuer das Kampagnenmenue (seit 2026-12-22).

    blender-launcher.exe --background --factory-startup --python einheit_bauen.py -- werwoelfin menue

Nimmt dieselbe Figur wie die Sheets (gleiche Form, gleiches Skelett) und schreibt sie mit den
Clips `idle` (Schleife) und `gesture` (einmalig) als GLB nach
assets/models/shamans/<name>.glb. Das Fell zeichnet im Spiel shaders/campaign_fur.gdshader aus
Schalen; was es dafuer braucht, steht im Netz des Koerpers:

    COLOR_0      Fellfarbe (linear), an den Grenzen der Felltoene weich
    TEXCOORD_0   Ruhelage x, y (glTF kippt v: der Exporter schreibt 1 - y)
    TEXCOORD_1   Ruhelage z und Laenge der Haare (0 .. 1, 1 = die laengsten)

Alles andere (Gesicht, Krallen, Schmuck) behaelt seine Materialien aus einheit_bauen.py.
"""
import math
import os

import numpy as np
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

import bewegung as B
from bewegung import P, pose, rumpf, fuesse, bein

E = None                    # einheit_bauen, von dort gesetzt
ZIEL = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'models', 'shamans'))
FPS = 24
ANTEIL = 0.34               # so viel bleibt vom feinen Netz (141.000 Punkte) uebrig
PUNKTE_WILD = 48000         # wilde Werwoelfin: so viele Punkte wie die andere, auch wenn der Kopf feiner gebaut ist
WEICH = 7                   # Runden, die die Grenzen der Felltoene verwischen
SPIELERFARBE = '#3F6FE0'    # Halsband und Armreife: der Spieler ist Blau
DATEI = {'werwoelfin': 'werewolf', 'werwoelfin_wild': 'werewolf_wild'}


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


def wild_idle(fig, t, dauer):
    """Wie wolf_idle, das Maul geschlossen; einmal je Durchlauf zieht sie kurz die Lefzen hoch."""
    from wolf_wild_clips import maul
    p = wolf_idle(fig, t, dauer)
    knurrt = E.stufe(5.4, 6.2, t) * (1.0 - E.stufe(7.4, 8.2, t))
    return pose(p, maul(0.55 * knurrt, lefze=knurrt))


def wild_gesture(fig, t, dauer):
    """Heult wie wolf_gesture, mit offenem Maul."""
    from wolf_wild_clips import mit_maul
    u = t / dauer
    return mit_maul(wolf_gesture(fig, t, dauer), 1.4 * E.stufe(0.20, 0.36, u) * (1.0 - E.stufe(0.70, 0.90, u)))


CLIPS = {'werwoelfin': [('idle', wolf_idle, 10.0), ('gesture', wolf_gesture, 5.0)],
         'werwoelfin_wild': [('idle', wild_idle, 10.0), ('gesture', wild_gesture, 5.0)]}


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
    for i in range(bilder + 1):
        p = fn(figur, i / FPS, dauer)
        p = p if isinstance(p, B.Pose) else P(p)
        p.passen = False                        # keine Sprite-Zelle: nichts hineinschieben
        figur.setzen(p)
        for pb in sk.pose.bones:
            q = pb.rotation_quaternion.copy()
            if pb.name in vorher and vorher[pb.name].dot(q) < 0:
                q.negate()
                pb.rotation_quaternion = q
            vorher[pb.name] = q
            pb.keyframe_insert('rotation_quaternion', frame=i)
        sk.pose.bones['hips'].keyframe_insert('location', frame=i)
    spur = sk.animation_data.nla_tracks.new()
    spur.name = name
    streifen = spur.strips.new(name, 0, akt)
    streifen.name = name
    sk.animation_data.action = None
    spur.mute = True
    E.log('  Clip %s: %d Bilder' % (name, bilder + 1))


def exportieren(figur, einheit):
    os.makedirs(ZIEL, exist_ok=True)
    fell_vorbereiten(figur.koerper, einheit)
    _material('tuch', 0.55, farbe=SPIELERFARBE)
    _material('gold', 0.28, 0.9)
    _material('nase', 0.32)
    _material('kralle', 0.35)
    _material('dunkel', 0.25)
    _material('auge', 0.15, glut=0.7)
    _material('glanz', 0.1, glut=1.0)
    for name, rau, glut in (('ww_nase', 0.30, 0.0), ('ww_kralle', 0.38, 0.0), ('ww_zahn', 0.28, 0.0), ('ww_zahnhals', 0.35, 0.0), ('ww_gaumen', 0.35, 0.0),
                            ('ww_zunge', 0.38, 0.0), ('ww_auge', 0.12, 0.0), ('ww_iris', 0.15, 0.42), ('ww_iris_rand', 0.15, 0.20), ('ww_glanz', 0.1, 1.0)):
        _material(name, rau, glut=glut)
    figur.richtungen = figur.richtungen[:1]     # nicht fuer die schraege Sprite-Kamera anheben
    bpy.context.scene.render.fps = FPS
    for name, fn, dauer in CLIPS[einheit]:
        _clip(figur, einheit, name, fn, dauer)
    for spur in figur.sk.animation_data.nla_tracks:
        spur.mute = False
    bpy.ops.object.select_all(action='DESELECT')
    figur.sk.hide_render = False
    figur.sk.select_set(True)
    for o in figur.objekte.values():
        o.select_set(True)
    pfad = os.path.join(ZIEL, DATEI[einheit] + '.glb')
    bpy.ops.export_scene.gltf(filepath=pfad, export_format='GLB', use_selection=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_step=1,
                              export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_texcoords=True,
                              export_normals=True, export_skins=True, export_def_bones=False, export_yup=True)
    E.log('  geschrieben: %s (%.1f MB)' % (pfad, os.path.getsize(pfad) / 1e6))
