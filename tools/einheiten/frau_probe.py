# -*- coding: utf-8 -*-
"""Schnelle Probebilder der feinen Koerperteile aus frau.py, ohne Figur und Clips:

    ... einheit_bauen.py -- <lamia_fein|harpie_fein> probe [kopf,rumpf,hand]

schreibt bilder/<einheit>_probe_<teil>.png (Workbench, Farbe je Punkt)."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

import frau

E = None


def _szene():
    sz = bpy.context.scene
    sz.render.engine = 'BLENDER_WORKBENCH'
    sh = sz.display.shading
    sh.light, sh.studio_light = 'STUDIO', 'Default'
    sh.color_type = 'VERTEX'
    sh.show_cavity, sh.cavity_type = True, 'WORLD'
    sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.2, 1.0
    sh.show_backface_culling = False
    sz.display.render_aa = '8'
    sz.view_settings.view_transform = 'Standard'
    sz.world = sz.world or bpy.data.worlds.new('W')
    sz.world.color = (0.09, 0.10, 0.13)
    sz.render.film_transparent = False


def aufnehmen(name, ziel, weite, drehungen, neigung=4, px=640):
    _szene()
    sz = bpy.context.scene
    for o in bpy.data.objects:
        if o.type == 'MESH' and not any(a.name in ('farbe', 'Col') for a in o.data.color_attributes):
            frau.WW.faerben_nach_material(o)
    kam = bpy.data.objects.get('ProbeKam')
    if kam is None:
        kam = bpy.data.objects.new('ProbeKam', bpy.data.cameras.new('ProbeKam'))
        sz.collection.objects.link(kam)
    kam.data.type = 'ORTHO'
    kam.data.ortho_scale = weite
    sz.camera = kam
    sz.render.resolution_x = sz.render.resolution_y = px
    sz.render.resolution_percentage = 100
    sz.render.image_settings.file_format = 'PNG'
    teile = []
    for d in drehungen:
        w, n = math.radians(d), math.radians(neigung)
        r = Vector((math.sin(w) * math.cos(n), -math.cos(w) * math.cos(n), math.sin(n)))
        kam.location = Vector(ziel) + r * 3
        kam.rotation_euler = (-r).to_track_quat('-Z', 'Y').to_euler()
        sz.render.filepath = E.TMP
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(E.TMP)
        a = np.empty(px * px * 4, dtype=np.float32)
        img.pixels.foreach_get(a)
        bpy.data.images.remove(img)
        teile.append(a.reshape(px, px, 4))
    a = np.concatenate(teile, axis=1)
    a[..., 3] = 1
    img = bpy.data.images.new('aus', a.shape[1], a.shape[0])
    img.pixels.foreach_set(a.ravel())
    img.filepath_raw = os.path.join(E.BILDER, name + '.png')
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)
    E.log('  Bild:', name)


def bauen(modul, einheit, teile):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    if hasattr(modul, 'einstellen'):
        modul.einstellen()
    m = modul.MASS
    if 'bueste' in teile:               # Kopf mit Federn und Haar auf den Schultern (nur Harpie)
        import harpie_arten
        harpie_arten.bueste(einheit, sys.modules[__name__])
        return
    if 'kopf' in teile:
        sk = bpy.data.objects.new('Skelett', bpy.data.armatures.new('Skelett'))
        bpy.context.scene.collection.objects.link(sk)
        frau.kopf_bauen(m, modul.arm)
        E.log('  Kopf gebaut')
        kopf = bpy.data.objects['Kopf']
        modul.gesicht_dazu(kopf, sk)
        c = frau.welt(0, 0, -0.005, m)
        aufnehmen(einheit + '_probe_kopf', c, 0.36, (0, 30, 90))
        aufnehmen(einheit + '_probe_gesicht', frau.welt(0, 0, -0.03, m), 0.18, (0, 28, 60))
        for ob in list(bpy.data.objects):
            ob.hide_render = True
    if 'rumpf' in teile:
        ob = modul.rumpf_netz()
        E.log('  Rumpf gebaut: %d' % len(ob.data.vertices))
        aufnehmen(einheit + '_probe_rumpf', (0, 0, 1.2), 0.85, (0, 40, 90, 180))
        ob.hide_render = True
    if 'hand' in teile:
        ob = modul.hand_netz(1)
        E.log('  Hand gebaut: %d' % len(ob.data.vertices))
        h = modul.arm_punkte(1)
        aufnehmen(einheit + '_probe_hand', h[2] + h[4] * 0.08, 0.26, (0, 90, 180, 270), neigung=10)
    if 'arm' in teile:
        modul.rumpf_netz(h=0.004)
        modul.arm_probe()
        c = modul.arm_punkte(1)[1]
        aufnehmen(einheit + '_probe_arm', c + (modul.arm_punkte(1)[2] - c) * 0.6, 0.62, (0, 60, 120, 180), neigung=15)
        for ob in list(bpy.data.objects):
            ob.hide_render = True
    if 'top' in teile:                  # nur das Oberteil, auch von der Seite
        modul.rumpf_netz(h=0.005)
        top = modul.oberteil()
        co, _ = frau.punkte(top)
        for z in (1.28, 1.30, 1.32, 1.34, 1.36, 1.38, 1.40):        # Vorderkante des Stoffs je Hoehe: x -> y
            nah = co[(abs(co[:, 2] - z) < 0.004) & (co[:, 0] > 0.03)]
            if len(nah):
                aussen = nah[nah[:, 0].argsort()[-3:]].mean(axis=0)
                E.log('  Rand z %.2f: x %.3f y %.3f' % (z, aussen[0], aussen[1]))
        aufnehmen(einheit + '_probe_top', (0, 0, 1.34), 0.40, (50, 90, 130, 180))
        for ob in list(bpy.data.objects):
            ob.hide_render = True
    if 'haar' in teile:                 # Oberteil und Haar auf dem Rumpf
        modul.rumpf_netz(h=0.005)
        if hasattr(modul, 'oberteil'):
            modul.oberteil()
            aufnehmen(einheit + '_probe_oberteil', (0, 0, 1.3), 0.55, (0, 40, 90, 180))
        frau.kopf_bauen(m, modul.arm, h=0.0025)
        teile_haar = modul.haar_bauen(None, None)
        E.log('  Haar gebaut: %d' % len(teile_haar[0].data.vertices))
        aufnehmen(einheit + '_probe_haar', (0, 0, 1.45), 0.80, (0, 40, 90, 180))
    if 'bein' in teile:                 # Beine der Harpie (harpie_bein.py)
        import harpie_bein
        harpie_bein.E = E
        harpie_bein.netz()
        harpie_bein.krallen()
        aufnehmen(einheit + '_probe_bein', (0, -0.05, 0.36), 0.98, (0, 45, 90, 180), px=900)
        aufnehmen(einheit + '_probe_fuss', (0.13, -0.10, 0.02), 0.40, (0, 45, 90, 180), neigung=18, px=900)
