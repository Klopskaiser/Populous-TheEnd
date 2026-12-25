# -*- coding: utf-8 -*-
"""Schnelle Bilder des Schlangenkopfs (lamia_kopf.py mit den Massen aus lamia_fein.py) ohne Skelett und Clips, je Lauf rund eine
Minute, zwei nebeneinander moeglich:

    blender-launcher.exe --background --factory-startup --python D:/game/Populous-TheEnd/tools/einheiten/lamia_kopf_probe.py -- bueste|maul|gaehnen|klauen

schreibt bilder/lamia_schlange_<name>.png; klauen: Klauenhand (lamia_klauen.py); gaehnen: Maul ausgehakt."""
import math
import os
import runpy
import sys
import traceback

D = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, D)
WAS = sys.argv[sys.argv.index('--') + 1]
sys.argv = [sys.argv[0], '--', 'lamia_fein', 'probe', 'schlange_' + WAS]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

import frau as F  # noqa: E402
import frau_probe as P  # noqa: E402
import lamia_fein as LF  # noqa: E402
import lamia_kopf as K  # noqa: E402


def bauen(modul, einheit, teile):
    E = K.E = P.E
    E.TMP = E.TMP.replace('.png', '_%s.png' % WAS)
    M = LF.MASS
    bild = lambda name, *a, **k: P.aufnehmen('lamia_schlange_' + name, *a, **k)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    sk = bpy.data.objects.new('Skelett', bpy.data.armatures.new('Skelett'))
    bpy.context.scene.collection.objects.link(sk)
    if WAS == 'klauen':
        F.beschneiden(LF.rumpf_netz(h=0.0036, ziel=40000), lambda c: np.abs(c[:, 0]) < 0.27)       # nur die Arme
        a = LF.arm_punkte(1)
        LF.hand_netz(1)
        LF.armreife_bauen(sk)
        for zusatz, neigung, drehungen in (('', 8, (0, 60, 150, 270)), ('_unten', -35, (-30, 20, 270, 320))):
            bild('hand_klauen' + zusatz, a[2] + a[4] * 0.06, 0.32, drehungen, neigung=neigung, px=700)
        return
    kopf = F.kopf_bauen(M, LF.arm, h=0.0018, punkte_ziel=400000)
    rumpf = LF.rumpf_netz()
    bpy.ops.object.select_all(action='DESELECT')
    for o in (rumpf, kopf):
        o.select_set(True)
    bpy.context.view_layer.objects.active = kopf
    bpy.ops.object.join()
    K.schuppen(kopf, M)
    LF.gesicht_dazu(kopf, sk)
    if WAS == 'bueste':
        haar = LF.haar_bauen(None, None)
        LF.reif_bauen(sk, haar + [kopf])
        bild('bueste', (0, 0, 1.46), 0.80, (0, 35, 90, 180), px=700)
        bild('bueste_gross', (0, -0.02, 1.59), 0.46, (0, 35, 90), px=900)
        return
    c = F.welt(0, 0.02, -0.02, M)
    if WAS == 'gaehnen':
        gaehnen(kopf, M, bild)
        return
    bild('oben', c, 0.42, (0, 35, 150), neigung=45, px=700)
    co, _ = F.punkte(kopf)                          # Unterkiefer drehen
    j = K.kiefer(co, M)
    g = np.array(F.welt(0, *M.gelenk, M))
    neu = (co - g) @ np.array(Matrix.Rotation(math.radians(34), 3, 'X')).T + g
    co = co * (1 - j[:, None]) + neu * j[:, None]
    kopf.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    kopf.data.update()
    bild('maul', F.welt(0, 0.02, -0.03, M), 0.46, (0, 35, 90), px=900)


def gaehnen(kopf, M, bild, grad=64.0, weg=(0.020, 0.012), klappen=42.0, zurueck=36.0):
    """Unterkiefer ausgehakt: gedreht und nach vorn unten verschoben (weg in Metern), Faenge nach vorn geklappt."""
    haut = K.maulhaut(M, None)
    bild('gaehnen_zu', F.welt(0, 0.02, -0.03, M), 0.46, (0, 35, 90), px=900)
    alt_kopf, _ = F.punkte(kopf)
    g = np.array(F.welt(0, *M.gelenk, M))
    dreh = np.array(Matrix.Rotation(math.radians(grad), 3, 'X')).T
    for ob in (kopf, haut):
        co, _ = F.punkte(ob)
        j = K.kiefer(co, M) if ob is kopf else np.array([sum(a.weight for a in v.groups if a.group == 1) for v in ob.data.vertices])
        neu = (co - g) @ dreh + g + np.array((0, -weg[0], -weg[1]))
        co = co * (1 - j[:, None]) + neu * j[:, None]
        ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
        ob.data.update()
    fang = bpy.data.objects['Faenge']
    co, _ = F.punkte(fang)
    g = np.array(F.welt(0, *K.FANG_GELENK, M))
    co = (co - g) @ np.array(Matrix.Rotation(math.radians(-klappen), 3, 'X')).T + g
    fang.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    fang.data.update()
    nacken = np.array((0.0, 0.010, 1.560))          # Kopf zurueck, wie im Clip
    r = np.array(Matrix.Rotation(math.radians(-zurueck), 3, 'X')).T
    for ob in [o for o in bpy.data.objects if o.type == 'MESH']:
        co, _ = F.punkte(ob)
        w = F.st(1.482, 1.552, co[:, 2] + 0.9 * np.maximum(0, -(co[:, 1] - M.ort[1]) - 0.040))[:, None] if ob is kopf else 1.0
        if ob is kopf:
            w = np.maximum(w, K.kiefer(alt_kopf, M)[:, None])
        co = co * (1 - w) + ((co - nacken) @ r + nacken) * w
        ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
        ob.data.update()
    c = F.welt(0, 0.03, -0.03, M)
    bild('gaehnen', c, 0.46, (0, 35, 90), px=900)
    bild('gaehnen_innen', c, 0.34, (0, 25, 60), neigung=-22, px=900)


def sicher(*a):
    try:
        bauen(*a)
    except Exception:
        P.E.log(traceback.format_exc())
        raise


P.bauen = sicher
runpy.run_path(os.path.join(D, 'einheit_bauen.py'), run_name='__main__')
