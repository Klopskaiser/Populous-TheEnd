"""Korrekturen an Gesicht und Augen fuer Spielsprites und Kampagnenmenue."""

import math
import bpy
import numpy as np
from mathutils import Quaternion, Vector


def werwoelfin(fig):
    # Zentrum aus der Hornhaut bestimmen. Den separaten Glanzpunkt nicht mitfitten.
    augen = bpy.data.objects['Augen']
    for s in (-1, 1):
        ids = {
            i
            for face in augen.data.polygons
            if face.material_index != 3
            for i in face.vertices
            if s * augen.data.vertices[i].co.x > 0
        }
        pts = np.array([augen.data.vertices[i].co[:] for i in ids])
        a = np.column_stack((2 * pts, np.ones(len(pts))))
        mitte = Vector(np.linalg.lstsq(a, (pts * pts).sum(axis=1), rcond=None)[0][:3])
        for obj in (augen, fig.koerper):
            for v in obj.data.vertices:
                if v.co.x * s <= 0:
                    continue
                d = v.co - mitte
                t = 1.0 if obj == augen else min(1.0, max(0.0, (0.039 - d.length) / 0.016))
                v.co += d * (0.1 * t * t * (3 - 2 * t))
            obj.data.update()


def drachenmaid(fig):
    # Die Wurzeln der beiden unteren Wangendornen liegen im Unterkiefer.
    # Bis zur Spitze die urspruengliche Richtung und Kieferbindung erhalten.
    mesh = bpy.data.objects['Kamm'].data
    links = [[] for _ in mesh.vertices]
    for e in mesh.edges:
        a, b = e.vertices
        links[a].append(b)
        links[b].append(a)
    gesehen = set()
    gefunden = 0
    for v in mesh.vertices:
        if v.index in gesehen:
            continue
        gruppe = [v.index]
        gesehen.add(v.index)
        for i in gruppe:
            for n in links[i]:
                if n not in gesehen:
                    gesehen.add(n)
                    gruppe.append(n)
        if len(gruppe) != 182:
            continue
        ringe = [mesh.vertices[i] for i in sorted(gruppe)]
        wurzel = sum((v.co for v in ringe[:14]), Vector()) / 14
        if not (1.65 < wurzel.z < 1.67 and 0.038 < abs(wurzel.x) < 0.049):
            continue
        gefunden += 1
        delta = Vector((-math.copysign(0.014, wurzel.x), -0.006, 0.0045))
        for i, v in enumerate(ringe):
            t = min(1.0, (i // 14) / 9)
            v.co += delta * ((1 - t) ** 2 * (1 + 2 * t))
    assert gefunden == 2, gefunden
    mesh.update()


def lamia(fig):
    # Seitlich schliessende Nickhaut. Der vordere Rand wandert vom inneren
    # Augenwinkel nach aussen. Die Schale bleibt bis zum Ende hinter dem Rand.
    for side, sign in (('.L', 1), ('.R', -1)):
        obj = bpy.data.objects['Lid' + side]
        mesh = obj.data
        auge = fig.sk.data.bones['lid' + side].matrix_local
        assert len(mesh.vertices) == 19 * 11
        for v in mesh.vertices:
            i, j = divmod(v.index, 11)
            phi = (i / 18 - 0.5) * math.radians(144)
            a = math.radians(78 + 7 * math.sin(phi) ** 2 + 166 * j / 10)
            r = 0.02195
            local = Vector((sign * r * math.cos(phi) * math.sin(a), r * math.cos(phi) * math.cos(a), r * math.sin(phi)))
            v.co = auge @ local
        mesh.update()
        if sum((p.normal.dot(p.center - auge.translation) for p in mesh.polygons)) < 0:
            mesh.flip_normals()
            mesh.update()
    fig.nach.append(nickhaut)


def nickhaut(fig, pose):
    for side, sign in (('.L', 1), ('.R', -1)):
        lid = fig.sk.pose.bones['lid' + side]
        winkel = math.degrees(lid.rotation_quaternion.angle)
        anteil = min(1.0, min(winkel, 360 - winkel) / 76.0)
        lid.rotation_quaternion = Quaternion((0, 0, 1), sign * math.radians(155) * anteil)


def anwenden(fig, einheit):
    {'werwoelfin_wild': werwoelfin, 'drachenmaid_anmut': drachenmaid, 'lamia_fein': lamia}[einheit](fig)
