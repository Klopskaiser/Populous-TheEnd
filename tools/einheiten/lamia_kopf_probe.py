# -*- coding: utf-8 -*-
"""Schnelle Bilder des Schlangenkopfs (lamia_kopf.py mit den Massen aus lamia_fein.py) ohne Skelett und Clips, je Lauf rund eine
Minute, zwei nebeneinander moeglich:

    blender-launcher.exe --background --factory-startup --python D:/game/Populous-TheEnd/tools/einheiten/lamia_kopf_probe.py -- bueste|maul|klauen

schreibt bilder/lamia_schlange_<name>.png; klauen: Hand mit Fingern und Versuch mit Klauen (lamia_klauen.py) nebeneinander."""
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
        for klauen in (False, True):
            M.klauen = klauen
            haende = [LF.hand_netz(s) for s in (1,)]
            name = 'hand_klauen' if klauen else 'hand_finger'
            for zusatz, neigung, drehungen in (('', 8, (0, 60, 150, 270)), ('_unten', -35, (-30, 20, 270, 320))):
                bild(name + zusatz, a[2] + a[4] * 0.06, 0.32, drehungen, neigung=neigung, px=700)
            for o in haende:
                bpy.data.objects.remove(o)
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
    bild('oben', c, 0.42, (0, 35, 150), neigung=45, px=700)
    co, _ = F.punkte(kopf)                          # Unterkiefer drehen
    j = K.kiefer(co, M)
    g = np.array(F.welt(0, *M.gelenk, M))
    neu = (co - g) @ np.array(Matrix.Rotation(math.radians(34), 3, 'X')).T + g
    co = co * (1 - j[:, None]) + neu * j[:, None]
    kopf.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    kopf.data.update()
    bild('maul', F.welt(0, 0.02, -0.03, M), 0.46, (0, 35, 90), px=900)


def sicher(*a):
    try:
        bauen(*a)
    except Exception:
        P.E.log(traceback.format_exc())
        raise


P.bauen = sicher
runpy.run_path(os.path.join(D, 'einheit_bauen.py'), run_name='__main__')
