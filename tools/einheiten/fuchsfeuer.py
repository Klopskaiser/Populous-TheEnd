# -*- coding: utf-8 -*-
"""Fuchsfeuer der Fuchsmagierin im Kampagnenmenue (seit 2026-12-23, geladen von menue.py).

Statt der verschraenkten Arme (vom Nutzer abgelehnt) laesst sie in `idle` eine blaue Flamme ueber der offenen
Hand aufgehen. Die Flamme haengt an zwei eigenen Knochen: `feuer` (Lage und Groesse) und `feuer2` (Spitze, wiegt
sich). Ausserhalb der Geste ist sie auf ein Tausendstel verkleinert. Die Haltung setzt Pose.feuer = (Ort, Groesse,
Neigung x, Neigung y, Streckung); menue._clip() schreibt daraus die Schluessel. Seit 2026-12-26 gibt es zwei weitere
Flammen an `feuerb`, `feuerc` (Pose.feuer_mehr, Liste wie Pose.feuer), nur der Feuerreigen (fuchs_menue.fuchs_ring) zeigt sie."""
import math

import bmesh
import bpy
from mathutils import Quaternion, Vector

KNOCHEN = ('feuer', 'feuer2', 'feuerb', 'feuerb2', 'feuerc', 'feuerc2')       # je Flamme Lage und Spitze
AUS = 0.001
HOCH = 0.215                    # Hoehe der ganzen Flamme (m)
# (Material, Groesse, Farbe, Leuchten, Deckkraft)
SCHICHTEN = [('ff_kern', 0.50, (0.80, 0.97, 1.00), 2.2, 1.0), ('ff_mitte', 0.76, (0.16, 0.66, 1.00), 1.7, 0.55),
             ('ff_rand', 1.00, (0.05, 0.26, 1.00), 1.3, 0.30)]
# Zungen: (x, y, Hoehe, Halbmesser, Neigung) als Anteil von HOCH
ZUNGEN = [(0.0, 0.0, 1.00, 0.250, 0.05), (0.125, 0.030, 0.66, 0.145, 0.10), (-0.110, 0.070, 0.74, 0.150, -0.09), (-0.015, -0.125, 0.58, 0.140, -0.02)]


def _material(name, farbe, leuchten, deckt):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = True
    b = m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value = (0.0, 0.0, 0.0, 1.0)
    b.inputs['Roughness'].default_value = 1.0
    b.inputs['Emission Color'].default_value = (*farbe, 1.0)
    b.inputs['Emission Strength'].default_value = leuchten
    b.inputs['Alpha'].default_value = deckt
    if deckt < 1.0:
        m.surface_render_method = 'BLENDED'
    return m


def _zunge(bm, zunge, gross, mat, ringe=14, seg=16):
    """Tropfen mit runder Unterseite und ausgezogener, geschwungener Spitze."""
    zx, zy, hoch, r, neig = zunge
    reihen = []
    for i in range(ringe + 1):
        t = i / ringe
        breit = math.sin(math.pi * min(1.0, t) ** 0.62) ** 0.85 * (1.0 - 0.45 * t) if 0 < t < 1 else 0.0
        schwung = 0.055 * math.sin(2.6 * math.pi * t) * t + neig * t * t
        z = (hoch * t - 0.09) * gross + 0.09 * gross
        mitte = Vector(((zx + schwung) * gross, (zy + 0.4 * schwung) * gross, z + 0.10 * (1.0 - gross)))
        if breit == 0.0:
            reihen.append([bm.verts.new(mitte * HOCH)])
            continue
        reihen.append([bm.verts.new((mitte + Vector((math.cos(w), math.sin(w), 0)) * r * breit * gross) * HOCH)
                       for w in (2 * math.pi * j / seg for j in range(seg))])
    for a, b in zip(reihen, reihen[1:]):
        for j in range(seg):
            k = (j + 1) % seg
            pk = [a[0], b[k], b[j]] if len(a) == 1 else ([a[j], a[k], b[0]] if len(b) == 1 else [a[j], a[k], b[k], b[j]])
            f = bm.faces.new(pk)
            f.material_index, f.smooth = mat, True


def anlegen(sk):
    """Flamme und Knochen zum Skelett sk; der Ursprung liegt unten in der Flamme."""
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = sk
    sk.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, m in zip(KNOCHEN[::2], KNOCHEN[1::2]):
        unten = sk.data.edit_bones.new(n)
        unten.head, unten.tail = (0, 0, 0), (0, 0, HOCH * 0.40)
        spitze = sk.data.edit_bones.new(m)
        spitze.head, spitze.tail, spitze.parent = unten.tail, (0, 0, HOCH), unten
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in KNOCHEN:
        sk.pose.bones[n].rotation_mode = 'QUATERNION'
    bm = bmesh.new()
    flamme = bm.verts.layers.int.new('flamme')
    for j in range(len(KNOCHEN) // 2):
        davor = len(bm.verts)
        for i, schicht in enumerate(SCHICHTEN):
            for z in ZUNGEN:
                _zunge(bm, z, schicht[1], i)
        bm.verts.ensure_lookup_table()
        for v in bm.verts[davor:]:
            v[flamme] = j
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('Fuchsfeuer')
    bm.to_mesh(me)
    bm.free()
    for name, _, farbe, leuchten, deckt in SCHICHTEN:
        me.materials.append(_material(name, farbe, leuchten, deckt))
    ob = bpy.data.objects.new('Fuchsfeuer', me)
    bpy.context.collection.objects.link(ob)
    gruppen = [ob.vertex_groups.new(name=n) for n in KNOCHEN]
    welche = me.attributes['flamme'].data
    for v in me.vertices:
        j = 2 * welche[v.index].value
        u = min(1.0, max(0.0, (v.co.z / HOCH - 0.18) / 0.45))
        u = u * u * (3 - 2 * u)
        gruppen[j].add([v.index], 1.0 - u, 'REPLACE')
        gruppen[j + 1].add([v.index], u, 'REPLACE')
    me.attributes.remove(me.attributes['flamme'])
    ob.parent = sk
    ob.modifiers.new('Skelett', 'ARMATURE').object = sk
    return ob


def setzen(sk, p):
    """Schreibt Pose.feuer und Pose.feuer_mehr in die Knochen (was fehlt, ist aus)."""
    aus = (Vector((0, 0, 1.0)), AUS, 0.0, 0.0, 1.0)
    flammen = [getattr(p, 'feuer', None) or aus] + list(getattr(p, 'feuer_mehr', None) or [])
    for i in range(len(KNOCHEN) // 2):
        ort, gross, nx, ny, streck = (flammen[i] if i < len(flammen) else None) or aus
        a, b = (sk.pose.bones[n] for n in KNOCHEN[2 * i:2 * i + 2])
        ruhe = sk.data.bones[KNOCHEN[2 * i]].matrix_local.to_quaternion()
        a.location = ruhe.inverted() @ Vector(ort)
        a.scale = (max(gross, AUS),) * 3
        neigung = Quaternion((1, 0, 0), math.radians(nx)) @ Quaternion((0, 1, 0), math.radians(ny))
        b.rotation_quaternion = ruhe.inverted() @ neigung @ ruhe
        b.scale = (1.0, streck, 1.0)             # y laeuft den Knochen entlang


def flackern(t, gross):
    """Unruhe der Flamme, alle Schwingungen aus t: (Groesse, Neigung x, Neigung y, Streckung)."""
    s = lambda f, ph: math.sin(2 * math.pi * (f * t + ph))
    return (gross * (1.0 + 0.045 * s(3.1, 0.0) + 0.03 * s(5.3, 0.3)), 9 * s(1.3, 0.1) + 5 * s(2.9, 0.6), 10 * s(1.1, 0.4) + 6 * s(3.3, 0.2),
            1.0 + 0.13 * s(2.3, 0.5) + 0.08 * s(4.7, 0.1))
