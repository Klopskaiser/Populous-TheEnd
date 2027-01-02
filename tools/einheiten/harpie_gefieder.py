"""Gefieder, Gesicht und beweglicher Schurz des Bergadlers im Menue und im Film.

Ausgangspunkt ist die unmodifizierte Blender-Werkbank der feinen Harpie.
Der Aufbau folgt nach dem Laden, damit ein erneuter Export keine Federn verdoppelt.
"""

import bpy, math, random
import numpy as np
from math import sin, cos, pi, tau, sqrt, exp
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from functools import lru_cache


@lru_cache(None)
def rgb(code):
    return tuple(((n / 255 + 0.055) / 1.055) ** 2.4 for n in bytes.fromhex(code))


def tint(c, m=1):
    return tuple(min(1, v * m) for v in (rgb(c) if isinstance(c, str) else c))


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(tint(a), tint(b)))


def blend(a, b, t):
    if t <= 0:
        return a
    if t >= 1:
        return b
    d = {k: v * (1 - t) for k, v in a.items()}
    for k, v in b.items():
        d[k] = d.get(k, 0) + v * t
    return d


def smooth(a, b, z):
    t = min(1, max(0, (z - a) / (b - a)))
    return t * t * (3 - 2 * t)


def bone(n):
    return {n: 1.0}


def trunk(z):
    hp, sp, ch = 1.18, 1.30, 1.40
    if z < sp:
        return blend(bone('hips'), bone('spine'), smooth(hp, sp, z))
    return blend(bone('spine'), bone('chest'), smooth(sp, ch, z))


def material(name, c='ffffff', rough=0.68, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value = (*rgb(c), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    m.use_backface_culling = False
    return m


def clothe(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if obj.data.color_attributes.get('farbe'):
        obj.data.color_attributes.remove(obj.data.color_attributes['farbe'])
    for p in obj.data.polygons:
        p.material_index = 0


def remove(fig, *names):
    for k, o in list(fig.objekte.items()):
        if o.name in names:
            del fig.objekte[k]
            bpy.data.objects.remove(o, do_unlink=True)


class Batch:
    def __init__(self):
        self.v = []
        self.f = []
        self.c = []
        self.w = []

    def grid(self, n, m, fn, reverse=False):
        start = len(self.v)
        for j in range(m + 1):
            for i in range(n + 1):
                p, c, w = fn(i / n, j / m)
                self.v.append(tuple(p))
                self.c.append((*tint(c), 1))
                self.w.append(w)
                if i * j:
                    a = start + j * (n + 1) + i
                    q = (a - n - 2, a - n - 1, a, a - 1)
                    self.f.append(q[::-1] if reverse else q)

    def finish(self, fig, name, rough=0.7, metal=0):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        mesh.update()
        mesh.polygons.foreach_set('use_smooth', [True] * len(mesh.polygons))
        col = mesh.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
        col.data.foreach_set('color', np.array(self.c, dtype='f').ravel())
        mesh.color_attributes.active_color = col
        mat = material('koerper_' + name, rough=rough, metal=metal)
        mesh.materials.append(mat)
        o = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(o)
        o.parent = fig.sk
        mod = o.modifiers.new('Bindung', 'ARMATURE')
        mod.object = fig.sk
        groups = {}
        for i, w in enumerate(self.w):
            for k, v in w.items():
                if v < 0.00001:
                    continue
                if k not in groups:
                    groups[k] = o.vertex_groups.new(name=k)
                groups[k].add([i], v, 'REPLACE')
        fig.objekte[name] = o
        return o


GOLD = 'f1b85a'


def tab(z, profile):
    return [float(np.interp(z, profile[:, 0], col)) for col in profile.T[1:]]


def oval(a, z, rx, front, back, off=0):
    return V(((rx + off) * sin(a), (back - front) / 2 - ((back + front) / 2 + off) * cos(a), z))


def bauen(fig):
    rng = random.Random(92154)
    remove(fig, 'Oberteil', 'Haar_sturm', 'Haarkappe', 'Federschopf', 'Shorts_Bund', 'Shorts')
    body = fig.koerper.data
    cols = body.color_attributes['Col']
    for v in body.vertices:
        x, y, z = v.co
        if z > 1.653 and y < -0.084:
            v.co.y = -0.084 + (y + 0.084) * 0.77
        if 0.705 < z <= 0.865:
            # Warm the spaces between feathers, preserving the underlying scale grooves.
            c = tuple(cols.data[v.index].color)[:3]
            fade = smooth(0.716, 0.869, z - 0.028 * math.sin(33 * x + 15 * y))
            cols.data[v.index].color = (*mix(c, tint('985431', 0.45 + c[0] * 0.91), fade * 0.87), 1)
        if 0.865 < z < 1.6:
            c = '673b2c'
            if abs(x) < 0.14 and y < -0.03 and z > 1.205:
                c = 'dbc096'
            if z > 1.535 and abs(x) < 0.12:
                c = 'dfd2c0'
            cols.data[v.index].color = (*rgb(c), 1)
    # Use the same pigments for each flight feather and its coverts as the mantle.
    import bmesh

    for o in list(fig.objekte.values()):
        if not o.name.startswith(('Fluegel.', 'Deckfedern.')):
            continue
        small = o.name.startswith('Deck')
        m = o.data
        bm = bmesh.new()
        bm.from_mesh(m)
        bm.verts.ensure_lookup_table()
        seen = set()
        buf = np.ones((len(m.vertices), 4), dtype='f')
        for seed in bm.verts:
            if seed.index in seen:
                continue
            stack = [seed]
            seen.add(seed.index)
            ids = []
            tones = []
            while stack:
                v = stack.pop()
                ids.append(v.index)
                tones.extend(f.material_index for f in v.link_faces)
                for e in v.link_edges:
                    b = e.other_vert(v)
                    if b.index not in seen:
                        seen.add(b.index)
                        stack.append(b)
            if not tones:
                continue
            mat = max(set(tones), key=tones.count)
            pts = np.array([bm.verts[k].co[:] for k in ids])
            pro = (pts - pts.mean(axis=0)) @ np.linalg.svd(pts - pts.mean(axis=0), full_matrices=False)[2].T
            if (pts[:, 0] * np.sign(pts[:, 0].mean()) - pts[:, 2]) @ pro[:, 0] < 0:
                pro[:, 0] *= -1
            ts = (pro[:, 0] - min(pro[:, 0])) / max(0.0001, np.ptp(pro[:, 0]))
            widths = pro[:, 1] / max(0.0001, max(abs(pro[:, 1])))
            for idx, t, k in zip(ids, ts, widths):
                if 2 in tones:
                    c = mix('b58867', 'ffecd3' if mat == 0 else 'ecd3b9', smooth(0.10, 0.51, t))
                    c = mix(c, '512b20', smooth(0.71, 0.81, t - 0.045 * k * k))
                elif small and mat == 0:
                    c = mix('82472b', 'f7e1c4', smooth(0.21, 0.88, t))
                else:
                    c = mix('512e22', ['995836', '82442a', '6c3523', '935134', '784129'][mat], smooth(0.03, 0.91, t))
                buf[idx, :3] = tint(c, 0.87 + 0.11 * t - 0.17 * abs(k) + 0.09 * exp(-k * k * 80))
        bm.free()
        clothe(o, material('koerper_' + o.name, rough=0.76))
        col = m.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
        col.data.foreach_set('color', buf.ravel())
        m.color_attributes.active_color = col
    face = bpy.data.objects['Gesichtsfedern'].data.color_attributes['Col']
    for v in face.data:
        r, g, b, _ = v.color
        warm = tint('ffe3c3', 0.48 + 0.79 * g)
        cool = tint('3958b5', 0.84 + g * 0.35)
        v.color = (*mix(warm, cool, smooth(0.025, 0.24, b - r)), 1)
    # Undercoat follows the actual crown line. Keep the brow, bill and lids untouched.
    for obj in [fig.koerper, bpy.data.objects['Gesichtsfedern']]:
        attr = obj.data.color_attributes['Col']
        for v in obj.data.vertices:
            x, y, z = v.co
            if z < 1.662:
                continue
            blendline = max(1.671, 1.744 - 0.77 * y - 0.26 * abs(x))
            if y < -0.036:
                blendline += 0.010
            amt = smooth(blendline - 0.003, blendline + 0.014, z)
            if amt > 0:
                c = attr.data[v.index].color[:3]
                if c[2] < c[0] + 0.045:
                    attr.data[v.index].color = (*mix(c, '334eab', amt), 1)
    pl = Batch()
    leather = Batch()
    gold = Batch()
    A = np.array(
        [
            [1.13, 0.168, 0.104, 0.161],
            [1.18, 0.166, 0.101, 0.148],
            [1.22, 0.159, 0.094, 0.120],
            [1.25, 0.148, 0.093, 0.109],
            [1.28, 0.132, 0.093, 0.100],
            [1.31, 0.119, 0.094, 0.091],
            [1.34, 0.116, 0.095, 0.086],
            [1.37, 0.124, 0.105, 0.087],
            [1.39, 0.133, 0.125, 0.090],
            [1.425, 0.148, 0.142, 0.102],
            [1.46, 0.149, 0.143, 0.105],
            [1.49, 0.148, 0.125, 0.103],
            [1.52, 0.152, 0.098, 0.096],
            [1.55, 0.155, 0.087, 0.090],
            [1.57, 0.14, 0.08, 0.086],
            [1.585, 0.115, 0.076, 0.080],
            [1.60, 0.093, 0.069, 0.074],
            [1.615, 0.082, 0.067, 0.072],
            [1.63, 0.074, 0.067, 0.071],
            [1.647, 0.069, 0.070, 0.069],
            [1.66, 0.067, 0.074, 0.068],
            [1.675, 0.070, 0.080, 0.069],
            [1.69, 0.074, 0.087, 0.07],
            [1.71, 0.077, 0.089, 0.08],
        ]
    )

    def weights(z):
        stem = blend(bone('chest'), bone('neck'), smooth(1.550, 1.612, z))
        return blend(stem, bone('head'), smooth(1.604, 1.653, z))

    def contour(x, z, rx):
        # Shift the same volume down on each side. Both smooth bells integrate to
        # their radius, and rx cancels the changing width of a transverse section.
        x2 = x * x
        side = x / sqrt(x2 + 0.035)
        fall = 0.0035 * side
        lower = smooth(1, 0, abs(z - 1.383 + fall) / 0.069)
        upper = smooth(1, 0, abs(z - 1.482 + fall) / 0.078)
        span = (1 - x2) ** 2 * (0.16 + 6.55 * x2)
        shift = 0.0178 * 0.145 / rx * span * (lower - upper * 0.069 / 0.078)
        # Derivative of x³(1-x²)³ pulls the outer contour inward without
        # adding volume. The two contours settle at slightly different heights.
        base = smooth(1.34, 1.403, z) * smooth(1.518, 1.449, z)
        narrow = 0.026 * base * x2 * (1 - x2) ** 2 * (3 - 9 * x2)
        # Reduce projection over the full curve, with the strongest easing
        # at either apex. The broad taper preserves the lower fold and sternum.
        depth = smooth(1, 0, abs(z - 1.417 + fall) / 0.089)
        flatten = 0.009 * depth * (1 - x2) ** 3 * (0.18 + 8.7 * x2)
        return shift + narrow - flatten

    def bird(a, z, h=0):
        rx, rf, rb = tab(z, A)
        p = oval(a, z, rx, rf, rb, h)
        p.y -= 0.016 * sin(a * 2) ** 2 * smooth(1.37, 1.425, z) * smooth(1.52, 1.45, z) * max(0, cos(a))
        # Redistribute the front surface from the sternum to the two sides.
        # With x = sin(a), (1-x²)^n * ((2n+3)x²-1) has zero integral
        # on each half. Keep the same section area even as the lobes taper.
        if 1.36 < z < 1.535 and cos(a) > 0:
            x2 = sin(a) ** 2
            n = 3 + smooth(1.412, 1.505, z)
            fullness = smooth(1.36, 1.42, z) * smooth(1.535, 1.437, z)
            p.y -= 0.029 * fullness * (1 - x2) ** n * ((2 * n + 3) * x2 - 1)
        if 1.310 < z < 1.564 and cos(a) > 0:
            p.y -= contour(sin(a), z, rx)
        return p

    def breast(a, z):
        f = cos(a)
        if z > 1.536:
            return 'efe1cd'
        if f > 0.68:
            return 'f2d5a5'
        if f > 0.46:
            return 'bd7642'
        return '663824'

    def down(u, t):
        z = 1.175 + t * 0.414
        return bird(tau * u, z), breast(tau * u, z), weights(z) if z > 1.55 else trunk(z)

    pl.grid(60, 42, down)

    # A vane curves away from the contour; the two halves fold about a narrow rachis.
    def vane(grid, profile, base, shade, tip=None, n=6, m=8, wide=False):
        tone = rng.uniform(0.90, 1.09)

        def fn(u, t):
            k = u * 2 - 1
            shape = (0.3 + 0.70 * sin(min(1, t * 2.35) * pi / 2)) * (1 - t ** (2.5 if wide else 1.94)) ** (
                0.97 if wide else 0.72
            ) + 0.008
            v = shape * k
            p, w = profile(v, t, (1 - abs(k)) * (1 - t * t))
            light = 0.65 + 0.28 * sin(t * 2.13) - 0.135 * abs(k) ** 2 + 0.08 * k + 0.025 * sin(33 * t - 6 * abs(k))
            if abs(k) < 0.01:
                light += 0.16
            color = mix(base, shade, smooth(0.1, 1, t) * 0.78)
            if tip:
                color = mix(color, tip, smooth(0.77, 0.99, t))
            return p, tint(color, light * tone), w

        grid.grid(n, m, fn, True)

    # White bib, buff chest, brown mantle. Longer upper rows cover the roots below.
    for row in range(20):
        z = 1.247 + row * 0.0215
        count = 40 if row < 16 else 32
        long = 0.058 if row < 16 else 0.067
        for j in range(count):
            angle = tau * (j + 0.5 * (row % 2) + rng.uniform(-0.10, 0.10)) / count
            l = long * rng.uniform(0.83, 1.13)
            front = cos(angle)
            if row >= 16:
                l *= 1 + 0.30 * max(0, front) ** 5
                color, tip = 'c79e7c', 'ffead2'
            elif front > 0.55 + rng.uniform(-0.12, 0.12):
                color, tip = rng.choice([('c1844d', 'ffe6ba'), ('dea666', 'fff0cd'), ('ca8e54', 'f9e3bc'), ('e6be90', 'fbebd9')])
            else:
                color, tip = rng.choice([('522c26', 'a46742'), ('5c3122', '884425'), ('663522', 'b0683b'), ('422524', '8e4c31')])

            # Vary the drape on each side, keeping the roots and centre covered.
            flow = sin(4 * angle) * max(0, front) ** 4
            drift = (0.022 + 0.012 * sin(angle * 3)) * flow

            def layer(v, t, r):
                a = angle + v * 4.85 / count + 0.115 * sin(angle * 2) * t
                zz = z - l * t + 0.006 * (1 - cos(angle)) + 0.007 * sin(4 * angle + row * 0.07)
                curve = smooth(1.34, 1.398, zz) * smooth(1.47, 1.422, zz)
                a += drift * t * curve
                zz -= 0.0025 * sin(angle * 3) * max(0, front) ** 3 * curve
                lift = 0.002 + 0.002 * r + 0.005 * t + 0.002 * t * t
                if row >= 16:
                    lift += 0.006 * t + 0.003 * sin(pi * t)
                # Ease the tips off the tighter turn along the lower edge.
                lift += 0.0025 * smooth(1.34, 1.37, zz) * smooth(1.42, 1.39, zz) * max(0, front) ** 3 * t
                return bird(a, zz, lift), weights(zz) if zz > 1.55 else trunk(zz)

            if row < 16:
                vane(pl, layer, color, tip, n=6, m=6)
            else:
                rng.random()
    for _ in range(3 * 35 * 2):
        rng.random()

    # Continuous feather tract from cheek down the throat and onto the shoulders.
    # Shared deformation profile for roots and tips where neck and mantle overlap.
    mantle = Batch()
    rf = random.Random(301)
    for row in range(10):
        count = [34, 35, 38, 39, 42, 44, 46, 48, 50, 53][row]
        for j in range(count):
            angle = tau * (j + 0.5 * (row % 2) + rf.uniform(-0.17, 0.17)) / count
            front = cos(angle)
            root = (
                1.566
                + row * 0.0147
                + rf.uniform(-0.006, 0.006)
                + 0.010 * sin(3 * angle + 0.7 * row)
                + 0.005 * sin(6 * angle + 0.65 * row)
                - 0.012 * max(front, 0) ** 3
            )
            root -= 0.013 * smooth(6, 9, row) * max(-front, 0)
            length = (0.078 - 0.053 * (row / 9) ** 1.4) * rf.uniform(0.84, 1.19)
            length += 0.019 * max(0, front) ** 4 * smooth(5, 0, row)
            width = rf.uniform(4.0, 5.4) / count * (1 - 0.19 * smooth(5, 9, row))
            sweep = rf.uniform(-0.06, 0.06) + 0.12 * sin(angle) + 0.035 * sin(angle * 5)
            cool = smooth(0, 7, row)
            edge = smooth(1.580, 1.48, root - length + rf.uniform(-0.033, 0.033)) * (1 - smooth(0.16, 0.76, front))
            base = mix(mix('dab58c', 'f1d6b8', cool), '77432d', edge * 0.93)
            end = mix(mix('ffe6c4', 'ffebd4', cool), 'b57650', edge * 0.93)

            def tuft(v, t, r):
                a = angle + v * width + sweep * t * (1 - 0.05 * row) + 0.225 * sin(angle) * t * smooth(4, 9, row)
                z = root - length * t + 0.003 * v * sin(angle * 3)
                soft = smooth(1.56, 1.672, z)
                lift = 0.002 + 0.0017 * r + 0.009 * t + 0.003 * t * t
                lift += 0.005 * sin(t * pi) * smooth(1.64, 1.58, z)
                lift += 0.004 * t * smooth(1.607, 1.554, z)
                lift *= 1 - 0.71 * soft
                lift -= 0.003 * (1 - t) ** 2
                p = bird(a, z, lift)
                return p, weights(z)

            vane(mantle, tuft, base, end, n=6, m=8)
    # Shoulder coverts fan across the joint, progressively taking the wing's weight.
    for sign, side in [(1, '.L'), (-1, '.R')]:
        for row in range(2):
            for j in range(17):
                theta = (j - 8) * 0.173 + row * 0.061
                x0 = 0.064 + row * 0.014 + rf.uniform(-0.005, 0.005)
                x1 = 0.161 + row * 0.015 + rf.uniform(-0.012, 0.013) - 0.030 * abs(sin(theta))
                shade = rf.uniform(0.02, 0.16) + row * 0.31

                def shoulder(v, t, r):
                    a = theta + 0.147 * v + 0.29 * t * sin(theta)
                    x = x0 + (x1 - x0) * t
                    z = 1.513 + (0.073 + 0.033 * t) * cos(a) - 0.053 * t * t + 0.004 * r + 0.009 * sin(pi * t) - 0.008 * row
                    y = 0.002 - (0.071 + 0.018 * t) * sin(a)
                    w = blend(bone('chest'), bone('shoulder' + side), smooth(0.084, 0.157, x))
                    return (sign * x, y, z), w

                vane(mantle, shoulder, mix('d7a975', '5d3223', shade), mix('ffecd1', 'a96942', shade * 1.35), n=6, m=8)
    mantle.finish(fig, 'Kehlgefieder')
    surface = BVHTree.FromObject(fig.koerper, bpy.context.evaluated_depsgraph_get())
    # Contour feathers lie along the upper arms, meeting the existing flight feathers.
    for s, side in [(1, '.L'), (-1, '.R')]:
        for row in range(11):
            for j in range(17):
                a0 = tau * (j + 0.5 * (row % 2) + rng.uniform(-0.08, 0.08)) / 17
                start = -0.038 + row * 0.025
                length = rng.uniform(0.056, 0.076)

                def arm(v, t, r):
                    a = a0 + v * 0.315
                    d = start + t * length
                    radius = ((0.061 - 0.018 * smooth(0.05, 0.24, d)) + 0.008 * t + 0.003 * r + 0.009 * smooth(0.12, 0, d)) * (
                        0.36 + 0.64 * smooth(-0.055, 0.019, d)
                    )
                    h = sin(a) * radius
                    x = 0.140 + 0.7071 * (d + h)
                    z = 1.533 + 0.7071 * (h - d)
                    w = blend(bone('shoulder' + side), bone('upper_arm' + side), smooth(-0.07, 0.04, d))
                    return (s * x, 0.004 - radius * cos(a), z), w

                vane(pl, arm, '583022', rng.choice(['884831', 'ab6339', '925839', 'b6754d']))

        # The same contour drives the skin and each vane. The two hips round out
        # individually and merge below the belt without a shorts mesh.
        def hip(a, z, lift):
            q = smooth(0.98, 1.126, z)
            top = smooth(1.115, 1.237, z)
            dx = 0.092 - 0.017 * q - 0.004 * top
            width = 0.061 + 0.022 * smooth(0.794, 0.961, z) + 0.014 * q - 0.015 * top
            front = 0.096 + 0.010 * smooth(0.805, 0.953, z) - 0.009 * top
            rear = 0.072 + 0.023 * smooth(0.81, 1.00, z) + 0.061 * q - 0.042 * top
            sa, ca = sin(a), cos(a)
            x = dx + (width + lift) * sa
            y = (rear - front) * 0.5 - ((rear + front) * 0.5 + lift) * ca
            # Bring the inside edges together progressively, from the thighs upward.
            y += 0.019 * q * max(0, -ca) ** 2 * max(0, -sa)
            y -= 0.014 * q * max(0, ca) ** 2 * max(0, -sa)
            x += 0.003 * sin(2 * a) * smooth(1.084, 0.90, z)
            # Taper the top of each thigh beneath the belly, including its feather roots.
            tuck = smooth(1.151, 1.214, z) * smooth(-0.02, 0.089, -y)
            x *= 1 - 0.15 * tuck
            y += 0.034 * tuck
            # Beneath the thigh follow the tapered, slightly forward-leaning knee.
            if z < 0.938:
                taper = smooth(0.938, 0.837, z)
                d = V((s * sa, -ca, 0))
                origin = V((s * 0.091, -0.011 - 0.22 * max(0, 0.841 - z), z))
                hit = surface.ray_cast(origin, d, 0.15)[0]
                if hit is not None:
                    edge = hit + d * (0.62 * lift - 0.002)
                    x += (s * edge.x - x) * taper
                    y += (edge.y - y) * taper
            return (s * x, y, z), blend(bone('hips'), bone('thigh' + side), smooth(1.194, 1.015, z))

        def base(u, t):
            a = u * tau
            z = 0.875 + 0.345 * t
            p, w = hip(a, z, -0.002)
            return p, 'ac7848' if cos(a) > 0.53 else '633b2a', w

        pl.grid(56, 40, base, s < 0)
        for row in range(-4, 17):
            start = 0.895 + 0.0198 * row
            count = 24 if row < 0 else (29 if row < 3 else 34)
            for j in range(count):
                a0 = tau * (j + 0.5 * (row % 2) + rng.uniform(-0.135, 0.135)) / count
                # Longer trailing feathers outside and behind, shorter down above the kneecap.
                edge = 0.037 * cos(a0) - 0.034 * sin(a0) + 0.014 * sin(a0 * 3 + 1.4)
                start = 0.895 + 0.0198 * row + smooth(6, -2, row) * (edge + rng.uniform(-0.011, 0.011))
                l = rng.uniform(0.042, 0.061) + smooth(4, -2, row) * rng.uniform(-0.010, 0.018)
                if row == -4 and rng.random() < 0.25:
                    continue
                # Feathers hug the narrowing thigh and stream down and outward.
                sweep = 0.083 * sin(2 * a0) + 0.057 * sin(a0) + rng.uniform(-0.040, 0.040)
                pale = smooth(0.29, 0.80, cos(a0) + rng.uniform(-0.14, 0.14))
                color = mix('532e22', 'b57844', pale)
                tip = mix(rng.choice(['8e5238', '7f452e', '955f42', '91502d']), 'f5ce99', pale)

                def thigh(v, t, r):
                    a = a0 + v * 5.08 / count + sweep * t
                    z = start - l * t - 0.009 * cos(a * 2) - 0.008 * sin(a * 3 + row * 0.12)
                    lift = 0.002 + 0.0019 * r + 0.0053 * t + 0.0018 * t**3 - 0.012 * smooth(1.14, 1.197, z)
                    lift += smooth(0.914, 0.815, z) * (0.0005 + 0.001 * t)
                    return hip(a, z, lift)

                end = smooth(0.936, 0.725, start - l)
                color = mix(color, 'ad682e', end * 0.78)
                tip = mix(tip, 'd8a153', end * 0.82)
                vane(pl, thigh, color, tip, n=6, m=6)
    # Layered coverts rooted on the curvature of the skull, then the longer fan.
    cap = Batch()

    def crown(a, h, offset=0):
        return V(
            ((0.083 + offset) * cos(h) * sin(a), 0.011 - (0.108 + offset) * cos(h) * cos(a), 1.743 + (0.089 + offset) * sin(h))
        )

    def dome(u, t):
        a = tau * u
        start = 0.23 + 0.54 * cos(a)
        return crown(a, start + t * (pi / 2 - start), 0.002), '172965', bone('head')

    cap.grid(60, 20, dome)
    # Layered crest. All sizes share a folded vane with a narrow raised rachis.
    cr = random.Random(3471)

    def feather(profile, deep, blue, tip=None, large=False):
        phase = cr.uniform(0, 6)
        notch = cr.uniform(0.52, 0.72)
        sided = cr.choice((-1, 1))

        def surface(u, t):
            k = u * 2 - 1
            q = abs(k)
            # Round pennaceous outline, tapered towards the tip.
            outline = (0.12 + 0.88 * sin(min(1, t * 1.8) * pi / 2)) * (1 - t**2.85) ** (0.84 if large else 0.91) + 0.001
            if large:
                # A tiny split where the barbs separate at the outer edge.
                outline *= 1 - 0.14 * max(0, 1 - abs(t - notch - 0.063 * q) / 0.028) * max(0, k * sided) ** 3
            f = k * outline
            ridge = (1 - q**1.25) * outline
            p = profile(f, t, ridge)
            val = 0.78 + 0.22 * sin(t * 2.52) - 0.32 * q * q + 0.07 * k + 0.048 * cos(71 * t - 7 * q + phase)
            val += 0.31 * exp(-q * q * 240)
            c = mix(deep, blue, smooth(0.05, 0.94, t))
            if tip:
                c = mix(c, tip, smooth(0.81, 1, t - 0.024 * q))
            return p, tint(c, val), bone('head')

        cap.grid(16 if large else 8, 40 if large else 10, surface, True)

    # Seven main vanes spread from the crown. Each carries its own twist.
    for i in range(-3, 4):
        sign = 1 if i >= 0 else -1
        k = abs(i)
        root = V((sign * [0, 0.028, 0.049, 0.066][k], [-0.022, -0.005, 0.014, 0.028][k], [1.813, 1.81, 1.793, 1.768][k]))
        end = V(
            (
                sign * [0, 0.079, 0.114, 0.125][k],
                [0.239, 0.276, 0.281, 0.239][k],
                [2.066, 2.003, 1.910, 1.811][k] + 0.004 * sin(3.5 * i),
            )
        )
        width = [0.043, 0.046, 0.048, 0.045][k]
        # Across the shaft and normal to the outward-facing vane.
        edge = V((sign * [1, 0.8, 0.44, 0.17][k], [0, 0.40, 0.45, 0.12][k], [0, -0.52, -0.80, -0.98][k])).normalized()
        normal = V((sign * [0, 0.56, 0.88, 1][k], [-0.66, -0.51, -0.26, -0.07][k], [0.75, 0.65, 0.31, 0.06][k])).normalized()

        def main(v, t, r):
            p = root.lerp(end, t)
            p.z += [0.030, 0.041, 0.046, 0.039][k] * sin(pi * t) + 0.008 * sin(tau * t)
            p.x += sign * [0, 0.019, 0.016, 0.009][k] * sin(pi * t)
            p.y -= 0.024 * sin(pi * t) * (1 - k * 0.26)
            if k == 0:
                p += normal * (0.017 * v * t - 0.013 * v * v + 0.004 * r)
                p.x += 0.006 * t * t
            if k == 1:
                p.z += 0.008 * sin(pi * t)
            p += edge * (width * v) + normal * (0.010 * r - 0.005 * v * v + 0.013 * v * (t - 0.5))
            return p

        feather(main, '182d72', ['4b6dda', '4166dc', '3455c5', '2e4bb0'][k], ['d2e3ff', 'a5c0ff', '7793ee', '6883d8'][k], True)
    # From the temple to the crown the vanes gradually broaden and rise.
    for row in range(4):
        m = [3, 4, 5, 7][row]
        for j in range(-m, m + 1):
            b = (j + (0.32 if row % 2 else 0) + cr.uniform(-0.13, 0.13)) / m
            a = b * 1.41
            f = max(0, cos(a))
            h = 0.198 + 0.49 * f + 0.115 * (3 - row) + cr.uniform(-0.068, 0.068)
            root = crown(a, h, 0.002)
            length = [0.138, 0.095, 0.059, 0.034][row] * cr.uniform(0.87, 1.10)
            width = [0.027, 0.023, 0.017, 0.012][row] * cr.uniform(0.89, 1.15)
            outward = V((sin(a), -0.83 * f, 0.55 * f)).normalized()
            up = V((0, 0.55 * f, 1)).normalized()
            edge = V((cos(a), 0.45 * sin(a), -0.91 * sin(a))).normalized()

            # Curve up directly above the brow, then sweep back as the stem lengthens.
            def covert(v, t, r):
                p = root.copy()
                p.x += sin(a) * t * (0.038 - 0.0107 * row)
                p.y += length * t * (1.04 - (0.335 + 0.054 * row) * f) - f * (0.010 - 0.0027 * row) * sin(pi * t)
                p.z += length * t * ((0.935 + 0.036 * row) * f + 0.036) + (0.001 + 0.006 * (1 - row / 3)) * sin(pi * t)
                p += outward * ((0.0005 + 0.006 * (1 - row / 3)) * sin(pi * t) + 0.004 * r - 0.002 * v * v + 0.003 * t)
                p += outward * (0.007 * t * t + 0.004 * sin(pi * t)) * smooth(3, 0, row)
                p += edge * v * width + V((sin(a) * 0.010 * cos(a), 0, 0)) * t
                return p

            feather(covert, '203982', cr.choice(['466bd1', '4b71d7', '4565c8', '3a60c6']), '7595ea' if row < 2 else '567dd3')
    # Sweep a layer forward across the roots of the large vanes on the reverse side.
    for row in range(2):
        for j in range(-4, 5):
            f = (j + row * 0.23) / 4.5
            x0 = 0.063 * f
            root = V((x0, 0.064 - 0.032 * f * f, 1.782 - 0.013 * f * f))
            span = cr.uniform(0.92, 1.05) * (0.111 - 0.029 * row)

            def reverse(v, t, r):
                p = root + V(
                    (
                        0.022 * f * t + 0.025 * v,
                        span * t + 0.012 * r,
                        span * t * (0.77 - 0.27 * f * f) + 0.008 * sin(pi * t) + 0.015 * f * v - 0.009 * r,
                    )
                )
                return p

            feather(reverse, '182c69', '3956bc')
    # The lateral coverts turn around the roots, filling the side of the crown.
    for sign in (-1, 1):
        for j in range(4):
            root = V((sign * 0.070, 0.038, 1.739 + j * 0.014))

            def flank(v, t, r):
                p = root + V(
                    (
                        sign * (0.034 * t + 0.009 * r + 0.006 * sin(pi * t)),
                        (0.113 + 0.007 * j) * t - 0.009 * v,
                        0.025 * (j - 1) * t + 0.019 * sin(pi * t) + v * 0.025,
                    )
                )
                return p

            feather(flank, '1e3681', '385dbc')
    # Broad scalloped nape coverts, staggered across the curved back of the skull.
    for row in range(4):
        for j in range(-5, 6):
            a = pi + (j + 0.50 * (row % 2)) * 0.255 + cr.uniform(-0.04, 0.04)
            h = 0.01 + 0.30 * row + 0.14 * sin(a) ** 2 + cr.uniform(-0.05, 0.05)
            drop = cr.uniform(0.47, 0.59)

            def nape(v, t, r):
                b = a + 0.205 * v + 0.085 * t * sin(3 * a)
                p = crown(b, h - drop * t, 0.003 + 0.005 * r + 0.011 * t)
                p.y += (0.008 + 0.004 * row) * t * t
                p.z += 0.009 * t * sin(3 * a)
                return p

            feather(nape, '162d71', cr.choice(['304dad', '3e60be', '3455b2', '3d5dbb']))
    # Sample the head surface in profile so the small ear coverts come down
    # to the facial feathers without leaving an unfeathered strip.
    skull = BVHTree.FromObject(fig.koerper, bpy.context.evaluated_depsgraph_get())
    for side in (-1, 1):
        for row in range(3):
            for j in range(14):
                y0 = -0.054 + 0.010 * j + 0.004 * (row % 2)
                z0 = 1.770 - 0.52 * (y0 + 0.05) - 0.026 * smooth(0.0, 0.065, y0) + row * 0.012 + rng.uniform(-0.002, 0.002)

                def cheek(v, t, r):
                    y = y0 + 0.025 * t + 0.003 * v
                    z = z0 + 0.009 * t + 0.013 * v
                    pt = skull.ray_cast(V((side * 0.22, y, z)), V((-side, 0, 0)))[0]
                    if pt is None:
                        pt = V((0.050, y, z))
                    x = (
                        max(abs(pt.x), 0.079 * sqrt(max(0.08, 1 - ((y - 0.011) / 0.115) ** 2 - ((z - 1.743) / 0.095) ** 2)))
                        + 0.002
                        + r * 0.002
                        + 0.005 * t
                        + 0.001 * row
                    )
                    return (side * x, y, z), bone('head')

                vane(cap, cheek, '334693', '4966c9', n=6, m=7)
    # Short overlapping belly coverts reach inside the dip at the front of the sash.
    belt_rng = random.Random(741)
    for row in (0, 1):
        for j in range(-8, 9):
            az = 0.143 * (j + 0.5 * row) + belt_rng.uniform(-0.009, 0.009)
            start = 1.228 + 0.016 * row + belt_rng.uniform(-0.004, 0.004)
            end = 1.185 + 0.029 * sin(az) ** 2 + 0.017 * row + belt_rng.uniform(-0.009, 0.004) - 0.011
            pale = smooth(0.41, 0.70, cos(az))

            def covert(v, t, r):
                angle = az + 0.119 * v + 0.046 * t * sin(2 * az)
                z = start + (end - start) * t
                lift = -0.001 + 0.006 * t + 0.0013 * r + 0.001 * row
                return bird(angle, z, lift), trunk(z)

            vane(pl, covert, mix('663522', 'd8a268', pale), mix('9b5434', 'ffe8be', pale), n=6, m=7)
    # Small flank feathers overlap the hip root when the belt rises.
    local = random.Random(343)
    for row in range(3):
        for j in range(48):
            angle = tau * (j + 0.5 * (row % 2) + local.uniform(-0.09, 0.09)) / 48
            pale = smooth(0.38, 0.72, cos(angle) + local.uniform(-0.11, 0.11))
            root = 1.189 + 0.016 * row + local.uniform(-0.003, 0.003)
            end = root - 0.055 + local.uniform(-0.009, 0.008)

            def flank(v, t, r):
                az = angle + 0.112 * v + 0.044 * sin(2 * angle) * t
                height = root * (1 - t) + end * t + 0.006 * sin(3 * az)
                lift = 0.0005 + 0.0045 * t + 0.0014 * r + 0.001 * row
                x, y, z = bird(az, height, lift)
                y += 0.005 * smooth(0.018, 0.1, -y)
                return (x, y, z), trunk(z)

            vane(pl, flank, mix('592e20', 'c78749', pale), mix('955337', 'fae0b0', pale), n=6, m=7)

    # Recess the hidden original pelvis inside the feathered thigh shells.
    # Fade out before the knees and the natural waist.
    for v in body.vertices:
        x, y, z = v.co
        strength = smooth(0.875, 0.947, z) * smooth(1.31, 1.204, z) * smooth(0.24, 0.18, abs(x))
        if strength > 0:
            center = 0.091 * math.copysign(smooth(0, 0.085, abs(x)), x) * smooth(1.12, 0.96, z)
            v.co.x += (center - x) * 0.29 * strength
            v.co.y *= 1 - 0.43 * strength
    body.update()

    # Front of the sash rides up when the thighs are pulled up to the chest.
    # The panel pivots about the moving lower seam of this band.
    def sash_skin(pos):
        x, y, z = pos
        return blend(trunk(z), bone('sash_front'), smooth(0.017, 0.106, -y))

    # Hip sash only.
    def waist(a, h):
        z = 1.183 - 0.046 * max(0, cos(a)) ** 7 - 0.020 * max(0, -cos(a)) ** 5 + h * 0.047
        x = (0.180 - 0.015 * h) * math.copysign(abs(sin(a)) ** 0.75, sin(a))
        y = 0.019 - (0.156 - 0.022 * h) * math.copysign(abs(cos(a)) ** 0.71, cos(a))
        if cos(a) < 0:
            y -= (0.012 - 0.006 * h) * abs(cos(a)) ** 4
        else:
            x *= 1 - 0.052 * cos(a) ** 2
            y -= 0.008 * h * cos(a) ** 6
            y += (0.012 - 0.003 * h) * cos(a) ** 2 + 0.010 * sin(2 * a) ** 2 * (0.35 + 0.65 * h)
        return V((x, y, z))

    for lo, hi, c in [(0, 0.14, GOLD), (0.14, 0.86, '234aaa'), (0.86, 1, GOLD)]:

        def band(u, t):
            p = waist(tau * u, lo + t * (hi - lo))
            return p, c, sash_skin(p)

        (gold if c == GOLD else leather).grid(88, 3, band)
    for h in [0, 1]:

        def join(u, t):
            x, y, z = waist(tau * u, h)
            # Fold the top edge down behind the gold trim with identical skin weights at the seam.
            if h:
                return (x * (1 - 0.048 * t), y * (1 - 0.065 * t), z - 0.013 * t), GOLD, sash_skin((x, y, z))
            return (x * (1 - 0.065 * t), y * (1 - 0.086 * t), z + 0.009 * t), GOLD, sash_skin((x, y, z))

        leather.grid(88, 3, join, h == 0)

        # A folded lining continues behind the piping, maintaining contact as the belt flexes.
        def lining(u, t):
            p, _, w = join(u, 1)
            x, y, z = p
            wrap = smooth(0.058, 0.103, abs(x)) if not h else 1
            q = (x * (1 - 0.18 * t * wrap), y * (1 - 0.25 * t * wrap), z + (-0.006 if h else 0.006) * t)
            return q, ('162f75' if h else '172e69'), w

        leather.grid(88, 3, lining, h == 0)

    # Tuck a plain, tapered panel just inside the lower lip of the sash.
    def flap(u, t):
        k = 2 * u - 1
        half = 0.070 - 0.016 * t + 0.0036 * sin(pi * t)
        x = k * half
        a = math.asin(math.copysign((abs(k) * 0.070 / 0.180) ** (4 / 3), k))
        _, y0, z0 = waist(a, 0)
        z = (1 - t) * (z0 + 0.009) + t * (0.950 + 0.034 * (sqrt(k * k + 0.012) - sqrt(0.012)))
        fall = smooth(0, 0.35, t)
        y = y0 + 0.003 - 0.016 * fall - 0.004 * t + 0.002 * t * sin(1.7 * pi * k + 0.18) - 0.002 * k * k * fall
        c = '512e22'
        if abs(k) > 0.91 or t > 0.966:
            c = GOLD
        elif abs(k) > 0.79 or t > 0.925:
            c = '244cae'
        return (
            (x, y, z),
            tint(c, 0.93 + 0.07 * cos(1.7 * pi * k + 0.18)),
            blend(bone('sash_front'), bone('flap_front'), smooth(0.024, 0.135, t)),
        )

    leather.grid(64, 54, flap, True)
    # The nape undercoat is cream even in the recesses of the moving neck.
    for obj in [fig.koerper, bpy.data.objects['Gesichtsfedern']]:
        attr = obj.data.color_attributes['Col']
        for v in obj.data.vertices:
            x, y, z = v.co
            if z < 1.574:
                continue
            c = attr.data[v.index].color[:3]
            if y > 0 and z < 1.700 and c[2] > c[0]:
                attr.data[v.index].color = (*mix('f9dfc3', c, smooth(1.678, 1.700, z)), 1)
            if z > 1.735 and y > -0.089 and c[2] > 0.18:
                start = 1.732 - 0.56 * y - 0.18 * abs(x)
                amt = smooth(start, start + 0.013, z)
                if c[2] < c[0] + 0.035:
                    attr.data[v.index].color = (*mix(c, '344fab', amt), 1)
    cap.finish(fig, 'Adlerhaube')

    # Broaden the skull without magnifying the length of the bill or crest.
    def headpoint(p, crest=False):
        x, y, z = p
        amount = 1 if crest else smooth(1.608, 1.688, z)
        taper = smooth(1.826, 2.035, z) if crest else 0
        dx = x * (0.215 - 0.16 * taper)
        dy = 0.154 * max(-0.091, min(y, 0.094)) - 0.006
        dz = 0.177 * (min(z, 1.838) - 1.715) + 0.008 - 0.046 * taper
        return V((x + amount * dx, y + amount * dy, z + amount * dz))

    for obj in [fig.koerper] + [
        bpy.data.objects[n] for n in ('Augen', 'Lid.L', 'Lid.R', 'Gesichtsfedern', 'Adlerhaube', 'Kehlgefieder')
    ]:
        for v in obj.data.vertices:
            if v.co.z > 1.608:
                v.co = headpoint(v.co, obj.name == 'Adlerhaube')
        obj.data.update()
    # Match the preening target to the reshaped beak in rest coordinates.
    import harpie_arten

    tip = harpie_arten.spitze().copy()
    if tip.z > 1.653 and tip.y < -0.084:
        tip.y = -0.084 + (tip.y + 0.084) * 0.77
    fig.schnabelspitze = headpoint(tip)
    # Keep the blink and jaw pivots registered with the enlarged face.
    bpy.context.view_layer.objects.active = fig.sk
    fig.sk.hide_set(False)
    bpy.ops.object.mode_set(mode='EDIT')
    bones = fig.sk.data.edit_bones
    panel = bones['flap_front']
    panel.translate(V((0, -0.123, 1.139)) - panel.head)
    sash = bones.new('sash_front')
    sash.parent = bones['hips']
    sash.head = (0, -0.123, 1.139)
    sash.tail = (0, -0.123, 1.197)
    for n in ('jaw', 'lid.L', 'lid.R'):
        b = fig.sk.data.edit_bones[n]
        delta = headpoint(b.head) - b.head
        b.translate(delta)
    bpy.ops.object.mode_set(mode='OBJECT')

    # Scale the eyeballs, eyelids and socket rims about the actual lid pivots.
    # A smooth falloff in the surrounding plumage keeps the bill and silhouette intact.
    pivots = [fig.sk.data.bones[n].head_local.copy() for n in ('lid.L', 'lid.R')]
    for obj in [fig.koerper] + [
        bpy.data.objects[n] for n in ('Augen', 'Lid.L', 'Lid.R', 'Gesichtsfedern', 'Adlerhaube', 'Kehlgefieder')
    ]:
        full = obj.name in ('Augen', 'Lid.L', 'Lid.R')
        for v in obj.data.vertices:
            if abs(v.co.z - pivots[0].z) > 0.042:
                continue
            center = pivots[int(v.co.x < 0)]
            offset = v.co - center
            amount = 1.0 if full else smooth(0.042, 0.024, offset.length)
            if amount > 0:
                v.co += 0.10 * amount * offset
        obj.data.update()
    # Give the shell clearance even over the raised glint during rotation.
    for sign, side in enumerate(('.L', '.R')):
        obj = bpy.data.objects['Lid' + side]
        from mathutils import Quaternion

        # The cached lid has 19 meridians, each with 11 vertices. Its hidden
        # end must still reach beneath the brow at maximum closure.
        assert len(obj.data.vertices) == 19 * 11
        axis = fig.sk.data.bones['lid' + side].matrix_local.to_quaternion() @ V((0.976, 0, -0.218 if sign == 0 else 0.218))
        for v in obj.data.vertices:
            angle = math.radians(63) * (v.index % 11) / 10
            v.co = pivots[sign] + Quaternion(axis, angle) @ (1.070 * (v.co - pivots[sign]))
        obj.data.update()
    fig.nach.append(drape)
    pl.finish(fig, 'Gefieder')
    leather.finish(fig, 'Schurz')
    gold.finish(fig, 'Schmuck', 0.32, 0.48)
    bpy.context.view_layer.update()


def drape(f, p):
    from mathutils import Quaternion

    pb = f.sk.pose.bones
    # The original short blinks use the global X axis. Rotate around each
    # tilted eye's true hinge and preserve the timing and the half-closed gaze.
    for n in ('lid.L', 'lid.R'):
        angle = math.degrees(pb[n].rotation_quaternion.angle)
        angle = min(angle, 360 - angle)
        pb[n].rotation_quaternion = Quaternion((1, 0, 0), -math.radians(min(48.0, angle) + 26.0 * smooth(14, 48, angle)))
    # Relative forward bend of each thigh, without the lean of the trunk.
    angles = []
    for n in ('thigh.L', 'thigh.R'):
        q = f.ruhe[n]
        v = (q @ pb[n].rotation_quaternion @ q.inverted()) @ V((0, 0, -1))
        angles.append(math.atan2(-v.y, -v.z))
    a, b = angles
    flex = max(0, (a + b + math.hypot(a - b, 0.043)) * 0.5)
    # The fold follows the foremost thigh. Leave a small margin for quill tips.
    # Both thighs support the panel in flight. Its narrower hem can settle
    # a little further between them than on a single raised thigh.
    both = smooth(0.47, 0.78, min(a, b))
    theta = flex * smooth(0.048, 0.33, flex) * 0.974 - 0.066 * both
    shift = 0.011 * smooth(0.25, 0.82, flex) - 0.009 * smooth(0.90, 1.34, flex)
    lift = max(0, 0.135 + 0.012 * sin(flex) - (0.135 + shift) * cos(flex)) * smooth(0.235, 0.83, flex)
    lift -= 0.009 * both
    shift += 0.004 * both
    delta = V((0, -shift, lift))
    for n in ('flap_front', 'sash_front'):
        q = f.sk.data.bones[n].matrix_local.to_quaternion()
        pb[n].location = q.inverted() @ delta
        pb[n].rotation_quaternion = (
            q.inverted() @ Quaternion((1, 0, 0), -theta if n == 'flap_front' else 0.31 * smooth(0.22, 0.91, flex)) @ q
        )
    pb['sash_front'].scale.x = 1 - 0.042 * smooth(0.35, 0.85, flex) - 0.096 * smooth(0.85, 1.35, flex)
