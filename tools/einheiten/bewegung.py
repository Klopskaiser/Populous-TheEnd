# -*- coding: utf-8 -*-
"""Haltungen und Bewegungen der Fusseinheiten (wird von einheit_bauen.py geladen).

Eine Haltung ist eine Liste von Drehungen je Knochen. Die Achsen gelten in der Ruhehaltung
(Z oben, die Figur schaut nach -Y, links ist +X), gedreht wird relativ zum Elternknochen, die
erste Drehung zuerst. Ein Knochenname mit '@' davor meint die Lage in der Welt (z. B. ein Fuss,
der flach am Boden bleibt, egal was das Bein tut).

Ein Clip ist eine Funktion (einheit, bild, anzahl) -> Haltung. Die Tabelle CLIPS am Ende nennt
je Einheit die Sheets mit Bildzahl und fps; die Vorgaben dazu stehen in tools/sprites/LIESMICH.md.
"""
import math

import numpy as np
import bpy
from mathutils import Quaternion, Vector

X, Y, Z = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)
A = {}          # Achsen je Seite, von Figur gefuellt: ('d', s), ('f', s), ('beuge', s), ('kipp', s), ('bein', s)


def q(drehungen):
    g = Quaternion()
    for achse, grad in drehungen:
        g = Quaternion(Vector(achse).normalized(), math.radians(grad)) @ g
    return g


class Pose:
    def __init__(self):
        self.L = {}             # Knochen -> Drehung relativ zum Elternknochen
        self.W = {}             # Knochen -> Drehung in der Welt
        self.ziel = {}          # Seite (1 links, -1 rechts) -> Versatz des Knoechels gegen die Ruhelage (Welt)
        self.ort = Vector((0.0, 0.0, 0.0))
        self.boden = True       # tiefsten Punkt des Koerpers auf den Boden setzen
        self.hoch = 0.0         # danach anheben
        self.passen = True      # in die Zelle einpassen (Koerper verschieben, wenn etwas hinausragt)
        self.mitziehen = False  # beim Einpassen wandern die Fussziele mit (sonst steht die Huefte neben den Fuessen)
        self.liegt = False      # liegend: Koerper auf den Boden, kein Einpassen
        self.mitte = True       # liegend: Mitte der Figur ueber den Fusspunkt (Leiche); False = die Huefte bleibt dort (Flug)
        self.fx = {}            # Stellgroessen der freien Teile (Flammen, Buch), siehe FX


def P(spec):
    if isinstance(spec, Pose):
        return spec
    p = Pose()
    for k, v in spec.items():
        if k == 'ort':
            p.ort = Vector(v)
        elif k in ('boden', 'passen', 'liegt', 'mitte'):
            setattr(p, k, bool(v))
        elif k == 'hoch':
            p.hoch = float(v)
        elif k == 'fx':
            p.fx = dict(v)
        elif k.startswith('ziel'):
            p.ziel[1 if k.endswith('.L') else -1] = Vector(v)
        elif k.startswith('@'):
            p.W[k[1:]] = q(v)
        else:
            p.L[k] = q(v)
    return p


def pose(*teile, **mehr):
    spec = {}
    for t in teile:
        spec.update(t)
    spec.update(mehr)
    return spec


# Stellgroessen der freien Teile mit ihrer Vorgabe. Die Teile selbst stellt einheit_bauen.py
# (Figur.nach): flamme = Groesse der Handflammen (1 = Ruhe, 0 = aus), mitte_r / mitte_h = Radius und
# Hoehe der Flamme zwischen den Haenden (0 = keine), mitte_vor = so weit liegt sie vor den Haenden,
# buch_hoch / buch_dreh = das Buch fliegt so hoch ueber der Hand und ist so weit gedreht (Grad),
# phase = Flackern (0 .. 2 pi ueber einen Durchlauf).
# atem = Laenge des Flammenatems der Drachenmaid (1 = voll, 0 = keiner; echse.Atem).
FX = {'flamme': 1.0, 'mitte_r': 0.0, 'mitte_h': 0.0, 'mitte_vor': 0.0, 'buch_hoch': 0.0, 'buch_dreh': 0.0, 'phase': 0.0,
      'atem': 0.0}

BEIN = {'thigh.L': (1, 0), 'shin.L': (1, 1), 'thigh.R': (-1, 0), 'shin.R': (-1, 1)}
ZELL_RADIUS = (32 - 2) / 46.0        # halbe Zellbreite ohne Kontur und einen Bildpunkt Luft, in Metern
W2 = math.sqrt(0.5)
RICHTUNGEN_8 = ((1.0, 0.0), (0.0, 1.0), (W2, W2), (W2, -W2))    # Bildachsen der acht Ansichten
KAMERA_HOEHE = math.radians(22.0)
RAND_UNTEN = (7 - 1) / 46.0          # so weit darf etwas unter den Fusspunkt reichen (Zellrand), in Metern


# Schultern gehen mit dem Arm mit (seit 2026-12-25, wo figur.schulterhub gesetzt ist: Lamia, Harpie, Werwoelfin, Fuchsmagierin): ab 50 Grad Hebung gegen den Brustkorb (45 = Ruhehaltung) heben sie
# sich, bis 150 Grad um `hub`, und mit einem Arm nach vorn oder hinten drehen sie sich um `vor`. Grad. Die Richtung des Oberarms bleibt,
# nur sein Gelenk wandert.
SCHULTERHUB = dict(hub=22.0, vor=9.0)


class Figur:
    schulterhub = None

    def __init__(self, skelett, koerper, arm_punkte, huefte, knie, knoechel, objekte):
        self.sk, self.koerper, self.objekte = skelett, koerper, objekte
        self.arm_punkte = arm_punkte
        self.namen = [b.name for b in skelett.data.bones]
        self.eltern = {b.name: (b.parent.name if b.parent else None) for b in skelett.data.bones}
        self.ruhe = {b.name: b.matrix_local.to_3x3().to_quaternion() for b in skelett.data.bones}
        self.h0 = skelett.data.bones['hips'].head_local.copy()
        self.J0, self.A0, self.a0, self.b0 = {}, {}, {}, {}
        for s in (1, -1):
            schulter, ellbogen, hand, d, f = arm_punkte(s)
            vorn = (Vector((0, -1, 0)) - f * Vector((0, -1, 0)).dot(f)).normalized()
            A['d', s], A['f', s] = tuple(d), tuple(f)
            A['beuge', s] = tuple(d.cross(Vector((0, -1, 0))))
            A['kipp', s] = tuple(f.cross(vorn))
            hu, kn, kc = (Vector((v.x * s, v.y, v.z)) for v in (huefte, knie, knoechel))
            A['bein', s] = tuple((kn - hu).normalized())
            self.J0[s], self.A0[s] = hu, kc
            self.a0[s], self.b0[s] = (kn - hu).normalized(), (kc - kn).normalized()
            self.l1, self.l2 = (kn - hu).length, (kc - kn).length
        for pb in skelett.pose.bones:
            pb.rotation_mode = 'QUATERNION'
        self.sichtbar = {n: not o.hide_render for n, o in objekte.items()}
        self.richtungen = RICHTUNGEN_8
        self.nach = []          # fn(figur, pose): stellt freie Teile, nachdem das Skelett steht
        self.schub = Vector((0.0, 0.0, 0.0))
        bpy.context.view_layer.update()
        self.sohle = self.tief()            # Hoehe der Sohle in der Ruhehaltung

    # --- Drehungen -------------------------------------------------------------------

    def G(self, p, n, ort=None):
        """Drehung eines Knochens in der Welt."""
        if n in p.W:
            return p.W[n]
        if n in BEIN and BEIN[n][0] in p.ziel:
            return self.ik(p, BEIN[n][0], ort)[BEIN[n][1]]
        e = self.eltern[n]
        g = p.L.get(n, Quaternion())
        return self.G(p, e, ort) @ g if e else g

    def schulter(self, p, n, brust, ober):
        """Drehung der Schulter n in der Welt zu der des Oberarms, None wenn sie ruht oder der Clip sie selbst stellt."""
        if not self.schulterhub or not n.startswith('shoulder') or n in p.L or n in p.W:
            return None
        s = 1 if n.endswith('.L') else -1
        r = brust.inverted() @ ober @ Vector(A['d', s])
        u = min(max((math.degrees(math.acos(min(max(-r.z, -1.0), 1.0))) - 50.0) / 100.0, 0.0), 1.0)
        return brust @ q([(Z, s * self.schulterhub['vor'] * r.y), (Y, -s * self.schulterhub['hub'] * u * u * (3 - 2 * u))])

    def gelenk(self, p, s, ober):
        """Ort des Schultergelenks in der jetzigen Haltung, wenn der Oberarm die Drehung `ober` (Welt) bekaeme."""
        e = '.L' if s > 0 else '.R'
        g = self.schulter(p, 'shoulder' + e, self.G(p, 'chest'), ober)
        if g is None:
            return self.lage('upper_arm' + e).translation
        b = self.sk.data.bones
        return self.lage('shoulder' + e).translation + g @ (b['upper_arm' + e].head_local - b['shoulder' + e].head_local)

    def ik(self, p, s, ort=None):
        """Bein mit festem Fussziel: Drehung von Ober- und Unterschenkel in der Welt."""
        gh = self.G(p, 'hips')
        o = p.ort if ort is None else ort
        gelenk = self.h0 + o + gh @ (self.J0[s] - self.h0)
        ziel = self.A0[s] + p.ziel[s] - Vector((0.0, 0.0, self.sohle))
        d = ziel - gelenk
        l1, l2 = self.l1, self.l2
        weite = min(max(d.length, abs(l1 - l2) + 1e-4), l1 + l2 - 1e-4)
        n = d.normalized()
        pol = gh @ Vector((0.18 * s, -1.0, 0.0))          # das Knie zeigt nach vorn, leicht nach aussen
        pol = (pol - n * pol.dot(n)).normalized()
        ca = (l1 * l1 + weite * weite - l2 * l2) / (2 * l1 * weite)
        ober = n * ca + pol * math.sqrt(max(0.0, 1.0 - ca * ca))
        unter = (gelenk + n * weite - (gelenk + ober * l1)).normalized()
        gt = (gh @ self.a0[s]).rotation_difference(ober) @ gh
        gs = (gt @ self.b0[s]).rotation_difference(unter) @ gt
        return gt, gs

    def mischen(self, a, b, u):
        r = Pose()
        welt = set(a.W) | set(b.W)
        namen = set(a.L) | set(b.L) | welt
        for s, e in ((1, '.L'), (-1, '.R')):
            if s in a.ziel and s in b.ziel:
                r.ziel[s] = a.ziel[s].lerp(b.ziel[s], u)
                namen -= {'thigh' + e, 'shin' + e}
            elif s in a.ziel or s in b.ziel:
                welt |= {'thigh' + e, 'shin' + e}
                namen |= {'thigh' + e, 'shin' + e}
        for n in namen:
            if n in welt:
                r.W[n] = self.G(a, n).slerp(self.G(b, n), u)
            else:
                r.L[n] = a.L.get(n, Quaternion()).slerp(b.L.get(n, Quaternion()), u)
        r.ort = a.ort.lerp(b.ort, u)
        r.hoch = a.hoch + (b.hoch - a.hoch) * u
        r.boden = a.boden or b.boden
        r.passen = a.passen or b.passen
        r.liegt = a.liegt or b.liegt
        for k, v in FX.items():
            if k in a.fx or k in b.fx:
                r.fx[k] = a.fx.get(k, v) + (b.fx.get(k, v) - a.fx.get(k, v)) * u
        return r

    # --- Haltung einnehmen -----------------------------------------------------------

    def _legen(self, p, ort):
        G = {}
        pb = self.sk.pose.bones
        for n in self.namen:
            e = self.eltern[n]
            gp = G[e] if e else Quaternion()
            if n in p.W:
                g = p.W[n]
            elif n in BEIN and BEIN[n][0] in p.ziel:
                g = self.ik(p, BEIN[n][0], ort)[BEIN[n][1]]
            elif n.startswith('foot') and (1 if n.endswith('.L') else -1) in p.ziel:
                g = Quaternion()                      # Fuss mit Ziel: flach, wenn nichts anderes gesagt ist
            else:
                g = gp @ p.L.get(n, Quaternion())
                if self.schulterhub and n.startswith('shoulder'):
                    g = self.schulter(p, n, gp, self.G(p, 'upper_arm' + n[-2:], ort)) or g
                elif self.schulterhub and n.startswith('upper_arm'):
                    g = self.G(p, n, ort)         # gegen die ruhende Schulter gestellt: ihr Hub dreht den Arm nicht mit
            G[n] = g
            lokal = gp.inverted() @ g
            pb[n].rotation_quaternion = self.ruhe[n].inverted() @ lokal @ self.ruhe[n]
        # Schurzlappen: haengen senkrecht und legen sich auf den Oberschenkel, der nach vorn bzw. hinten geht
        hi = G['hips'].inverted()
        vor = []
        for s in (1, -1):
            d = (hi @ G['thigh.L' if s > 0 else 'thigh.R']) @ Vector(A['bein', s])
            vor.append(math.degrees(math.atan2(-d.y, -d.z)))
        oben = G['hips'] @ Vector(Z)
        neigung = math.degrees(math.atan2(-oben.y, oben.z))
        for n, winkel in (('flap_front', -max(0.85 * max(vor), neigung, 0.0)),
                          ('flap_back', max(-0.85 * min(vor), -neigung, 0.0))):
            if n not in p.L and n not in p.W:
                lokal = q([(X, winkel)])
                pb[n].rotation_quaternion = self.ruhe[n].inverted() @ lokal @ self.ruhe[n]
        pb['hips'].location = self.ruhe['hips'].inverted() @ ort
        bpy.context.view_layer.update()
        if self.nach:
            for fn in self.nach:
                fn(self, p)
            bpy.context.view_layer.update()

    def lage(self, n):
        """Lage eines Knochens in der jetzigen Haltung (Matrix; y laeuft den Knochen entlang)."""
        dg = bpy.context.evaluated_depsgraph_get()
        return self.sk.evaluated_get(dg).pose.bones[n].matrix.copy()

    def starr(self, n):
        """Welt-Matrix eines Teils, das in der Ruhehaltung gebaut ist und starr am Knochen n haengt."""
        return self.lage(n) @ self.sk.data.bones[n].matrix_local.inverted()

    def setzen(self, p):
        ort = p.ort.copy()
        self._legen(p, ort)
        self.schub = Vector((0.0, 0.0, 0.0))
        if p.liegt:
            if p.mitte:
                pk = self.punkte()
                ort.x -= float(pk[:, 0].min() + pk[:, 0].max()) / 2
                ort.y -= float(pk[:, 1].min() + pk[:, 1].max()) / 2
            ort.z -= self.tief()
            self._legen(p, ort)
            return
        if p.passen:
            self.schub = self._schub()
            if self.schub.length > 1e-4:
                ort += self.schub
                if p.mitziehen:
                    for s in p.ziel:
                        p.ziel[s] = Vector(p.ziel[s]) + self.schub
                self._legen(p, ort)
        if p.boden:
            for _ in range(2 if p.ziel else 1):
                ort.z += -self.tief()
                self._legen(p, ort)
            if p.hoch:
                ort.z += p.hoch
                self._legen(p, ort)
            if len(self.richtungen) > 1:
                heben = self._heben()
                if heben > 1e-3:
                    ort.z += heben
                    if getattr(p, 'mitheben', False):       # im Sitzen: die Fuesse steigen mit
                        for s in p.ziel:
                            p.ziel[s] = Vector(p.ziel[s]) + Vector((0.0, 0.0, heben))
                    self._legen(p, ort)

    def _schub(self):
        """Verschiebung, mit der alles in die Zelle passt (in jeder Ansicht)."""
        pkte = self.punkte()
        grenzen = []
        for ux, uy in self.richtungen:
            t = pkte[:, 0] * ux + pkte[:, 1] * uy
            lo, hi = -ZELL_RADIUS - float(t.min()), ZELL_RADIUS - float(t.max())
            if lo > hi:
                lo = hi = (lo + hi) / 2
            grenzen.append((ux, uy, lo, hi))
        sx = sy = 0.0
        for _ in range(30):
            for ux, uy, lo, hi in grenzen:
                t = sx * ux + sy * uy
                k = min(max(t, lo), hi) - t
                sx += k * ux
                sy += k * uy
        return Vector((sx, sy, 0.0))

    def _heben(self):
        """Was der Kamera naeher ist als die Achse, erscheint tiefer. Liegt die Figur am Boden,
        ragt sie so unter den Zellrand: um so viel wird sie angehoben."""
        pkte = self.punkte()
        se, ce = math.sin(KAMERA_HOEHE), math.cos(KAMERA_HOEHE)
        unter = 0.0
        for k in range(8):
            w = math.pi / 4 * k
            unter = max(unter, float((pkte[:, 0] * math.sin(w) * se - pkte[:, 1] * math.cos(w) * se - pkte[:, 2] * ce).max()))
        return max(0.0, unter - RAND_UNTEN) / ce

    def _netz(self, o):
        dg = bpy.context.evaluated_depsgraph_get()
        ob = o.evaluated_get(dg)
        me = ob.to_mesh()
        a = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get('co', a)
        ob.to_mesh_clear()
        a = a.reshape(-1, 3)
        if o.parent is None:                 # freies Teil: steht ueber seine eigene Matrix in der Welt
            m = np.array(o.matrix_world, dtype=np.float32)
            a = a @ m[:3, :3].T + m[:3, 3]
        return a

    def punkte(self):
        """Alle Punkte der sichtbaren Teile in der jetzigen Haltung."""
        return np.concatenate([self._netz(o) for o in self.objekte.values() if not o.hide_render])

    def tief(self):
        """Tiefster Punkt des verformten Koerpers."""
        return float(self._netz(self.koerper)[:, 2].min())

    def zeigen(self, wahl):
        for n, o in self.objekte.items():
            o.hide_render = not wahl.get(n, self.sichtbar[n])

    def folge(self, keys, t):
        """keys: [(zeit, Pose oder spec[, kurve])], kurve gilt fuer den Weg ZU diesem Punkt:
        'weich' (Vorgabe), 'linear', 'an' (beschleunigt), 'aus' (bremst)."""
        keys = [(k[0], k[1] if isinstance(k[1], Pose) else P(k[1]), k[2] if len(k) > 2 else 'weich') for k in keys]
        if t <= keys[0][0]:
            return keys[0][1]
        for a, b in zip(keys, keys[1:]):
            if t <= b[0]:
                u = (t - a[0]) / (b[0] - a[0])
                if b[2] == 'weich':
                    u = u * u * (3 - 2 * u)
                elif b[2] == 'an':
                    u = u * u
                elif b[2] == 'aus':
                    u = 1 - (1 - u) * (1 - u)
                return self.mischen(a[1], b[1], u)
        return keys[-1][1]


# =============================================================================
# Bausteine
# =============================================================================

def arm(s, ab=10.0, vor=0.0, dreh=0.0, beuge=10.0, udreh=0.0, hand_dreh=0.0, hand_kipp=0.0, hand_knick=0.0):
    """ab: Abspreizen von der Senkrechten (45 = Ruhehaltung, 90 = waagerecht). vor: nach vorn
    schwingen. dreh: Oberarm um die eigene Achse nach innen (der Ellbogen beugt dann vor den
    Koerper). beuge: Ellbogen. udreh: Unterarm nach innen drehen. hand_dreh: Hand nach aussen
    drehen, hand_kipp: zur Daumenseite kippen (richtet Schwert/Hammer auf), hand_knick: beugen."""
    e = '.L' if s > 0 else '.R'
    return {
        'upper_arm' + e: [(A['d', s], dreh * s), (Y, s * (45.0 - ab)), (X, -vor)],
        'forearm' + e: [(A['f', s], udreh * s), (A['beuge', s], beuge)],
        'hand' + e: [(A['f', s], -s * hand_dreh), (A['kipp', s], hand_kipp), (A['beuge', s], hand_knick)],
    }


def bein(s, vor=0.0, ab=0.0, knie=0.0, dreh=0.0, fuss=None, fuss_rel=None, zehen=None):
    """vor: Oberschenkel nach vorn. ab: abspreizen. dreh: Bein nach aussen drehen. knie: beugen.
    fuss: Neigung des Fusses in der Welt (+ = Zehen hoch), fuss_rel: gegen das Schienbein.
    zehen: Neigung der Zehen in der Welt."""
    e = '.L' if s > 0 else '.R'
    t = {'thigh' + e: [(A['bein', s], -s * dreh), (X, -vor), (Y, -s * ab)], 'shin' + e: [(X, knie)]}
    if fuss is not None:
        t['@foot' + e] = [(X, -fuss)]
    if fuss_rel is not None:
        t['foot' + e] = [(X, -fuss_rel)]
    if zehen is not None:
        t['@toe' + e] = [(X, -zehen)]
    return t


def rumpf(vor=0.0, dreh=0.0, seit=0.0, becken_dreh=0.0, becken_vor=0.0, becken_seit=0.0,
          kopf_dreh=0.0, kopf_nick=0.0, kopf_seit=0.0):
    """vor/dreh/seit: Oberkoerper vorbeugen, nach links drehen, nach links neigen (je zur
    Haelfte in Lende und Brust). becken_*: das Becken selbst (die Beine gehen mit)."""
    halb = [(Z, dreh * 0.5), (X, vor * 0.5), (Y, seit * 0.5)]
    return {'hips': [(Z, becken_dreh), (X, becken_vor), (Y, becken_seit)], 'spine': halb, 'chest': halb,
            'head': [(Z, kopf_dreh), (X, kopf_nick), (Y, kopf_seit)]}


def fz(s, vor=0.0, seit=0.0, hoch=0.0, neigung=0.0):
    """Fuss mit festem Ziel: Versatz gegen die Ruhelage in Metern (vor, nach aussen, hoch),
    neigung = Zehen hoch. Das Bein folgt, das Knie beugt sich nach Bedarf."""
    e = '.L' if s > 0 else '.R'
    return {'ziel' + e: (s * seit, -vor, hoch), '@foot' + e: [(X, -neigung)]}


def fuesse(l_vor=0.0, r_vor=0.0, l_seit=0.0, r_seit=0.0):
    return pose(fz(1, l_vor, l_seit), fz(-1, r_vor, r_seit))


# =============================================================================
# Ruhepose
# =============================================================================

def wie(e):
    """Feuerkrieger und Priester bewegen sich, wo nichts Eigenes steht, wie der Brave."""
    return 'brave' if e in ('feuerkrieger', 'priester') else e


def arme_stand(e):
    if e == 'lamia':            # Arme etwas ab: die Hueften sind breit
        return pose(arm(1, ab=14, beuge=16), arm(-1, ab=14, beuge=16))
    if e == 'werwoelfin':       # Arme etwas ab: die Hueften sind breit, die Krallen sollen frei haengen
        return pose(arm(1, ab=17, beuge=18), arm(-1, ab=17, beuge=18))
    if e == 'feuerkrieger':     # Arme etwas ab, damit die Flammen nicht am Schenkel liegen
        return pose(arm(1, ab=15, beuge=14), arm(-1, ab=15, beuge=14))
    if e == 'priester':         # das Buch in der Linken an der Huefte
        return pose(arm(1, ab=14, vor=4, beuge=24), arm(-1, ab=9, beuge=12))
    if e == 'krieger':
        return pose(arm(1, ab=12, dreh=8, beuge=18), arm(-1, ab=8, beuge=10, hand_dreh=20))
    if e == 'brave':
        return pose(arm(1, ab=9, beuge=12), arm(-1, ab=9, beuge=12))
    return pose(arm(1, ab=9, beuge=10), arm(-1, ab=9, beuge=14, hand_dreh=12))


def stand(e):
    if e in ('lamia', 'lamia_fein'):    # keine Beine: der Schwanz liegt in der Ruhe so, wie er gebaut ist
        return pose(arme_stand('lamia'), rumpf())
    if e == 'werwoelfin':       # die Rute haengt nicht gerade nach hinten, sondern schwingt zu ihrer Linken
        return pose(arme_stand(e), rumpf(), fuesse(), {'tail1': [(Z, -24)], 'tail2': [(Z, -12)]})
    if e == 'werwoelfin_wild':  # dieselbe Haltung, das Maul halb offen: wolf_wild_clips.py
        return wolf_wild_clips.stand()
    if e == 'harpie':           # Arme und geschlossene Fluegel: harpie_clips.py
        return harpie_clips.stand()
    if e == 'harpie_fein':      # der Stand aus dem Kampagnenmenue: harpie_fein_clips.py
        return harpie_fein_clips.stand()
    if e == 'fuchsmagierin':    # Statur der Werwoelfin, Robe und buschige Rute: fuchs_clips.py
        return fuchs_clips.stand()
    if e == 'fuchsmagierin_natur':      # dieselbe Haltung, Maul geschlossen
        return fuchs_natur_clips.stand()
    if e == 'feenkoenigin':     # schwebt; Ruhepose = erstes Bild des Idle: fee_clips.py
        return fee_clips.stand()
    if e == 'drachenmaid_natur':        # Hohlkreuz, ein Arm angewinkelt: echse_natur_clips.py
        return echse_natur_clips.stand()
    if e == 'drachenmaid_anmut':        # Brust zurueckgelehnt: echse_anmut_clips.py
        return echse_anmut_clips.stand()
    if e == 'hirschkrieger':    # halb Hirsch, halb Affe: hirschkrieger_clips.py
        return hirschkrieger_clips.stand()
    if e == 'drachenmaid':      # Echsenfrau, langer Schwanz: echse_clips.py
        return echse_clips.stand()
    return pose(arme_stand(e), rumpf(), fuesse())


def c_stand(fig, e, i, n):
    return P(stand(e))


# =============================================================================
# Clips
# =============================================================================
# In die Zelle (64 px) passen um die Koerperachse nur 0,65 m. Ein Schwert oder Hammer darf
# deshalb nie waagerecht gestreckt sein: Hiebe enden steil nach unten.

def haende_zusammen(hoch=0.0):
    """Feuerkrieger: beide Haende vor dem Bauch aneinander (hoch hebt sie zur Brust)."""
    return pose(arm(1, ab=6, vor=34 + 26 * hoch, dreh=44, beuge=74 + 22 * hoch),
                arm(-1, ab=6, vor=34 + 26 * hoch, dreh=44, beuge=74 + 22 * hoch))


def c_idle(fig, e, i, n):
    t = i / 6.0
    if e == 'feuerkrieger':
        # steckt die Haende zusammen, eine Flamme schiesst daraus bis zum Kopf hoch
        zu = pose(stand(e), rumpf(vor=4, kopf_nick=10), haende_zusammen())
        auf = pose(stand(e), rumpf(vor=-4, kopf_nick=-8), haende_zusammen())
        p = fig.folge([(0.0, stand(e)), (0.30, zu), (0.50, auf), (0.92, auf), (1.08, zu), (1.34, stand(e))], t)
        r, h = ((0, 0), (0, 0), (0.060, 0.14), (0.100, 0.38), (0.115, 0.50), (0.110, 0.43), (0.075, 0.20), (0, 0))[i % 8]
        p.fx.update(mitte_r=r, mitte_h=h, mitte_vor=0.02)
        return p
    if e == 'priester':
        # wirft das Buch hoch und faengt es wieder
        tief = pose(stand(e), rumpf(kopf_dreh=14, kopf_nick=12), arm(1, ab=12, vor=14, dreh=10, beuge=30), ort=(0.0, 0.0, -0.02))
        wurf = pose(stand(e), rumpf(vor=-3, kopf_dreh=12, kopf_nick=-6), arm(1, ab=10, vor=50, dreh=18, beuge=74))
        wartet = pose(stand(e), rumpf(vor=-4, kopf_dreh=12, kopf_nick=-16), arm(1, ab=10, vor=44, dreh=18, beuge=70))
        faengt = pose(stand(e), rumpf(vor=2, kopf_dreh=12, kopf_nick=4), arm(1, ab=10, vor=40, dreh=18, beuge=58), ort=(0.0, 0.0, -0.015))
        p = fig.folge([(0.0, stand(e)), (0.167, tief), (0.333, wurf, 'an'), (0.667, wartet), (1.0, faengt), (1.34, stand(e))], t)
        lauf = min(1.0, max(0.0, (i - 2) / 4.0))                  # Bild 3 wirft, Bild 7 faengt
        p.fx.update(buch_hoch=4 * 0.32 * lauf * (1.0 - lauf), buch_dreh=360.0 * lauf)
        return p
    if e == 'krieger':
        links = pose(stand(e), rumpf(dreh=8, kopf_dreh=26), arm(1, ab=14, dreh=22, vor=8, beuge=38))
        rechts = pose(stand(e), rumpf(dreh=-7, kopf_dreh=-26))
        return fig.folge([(0.0, stand(e)), (0.40, links), (0.62, links), (0.95, rechts), (1.12, rechts), (1.34, stand(e))], t)
    if e == 'brave':        # sieht sich um und kratzt sich am Kopf
        links = pose(stand(e), rumpf(dreh=8, kopf_dreh=28))
        kratzt = pose(stand(e), rumpf(dreh=-6, kopf_dreh=-14, kopf_nick=10, kopf_seit=-6),
                      arm(-1, ab=30, vor=58, dreh=-14, beuge=142))
        reibt = pose(kratzt, arm(-1, ab=36, vor=64, dreh=-14, beuge=136))
        return fig.folge([(0.0, stand(e)), (0.30, links), (0.46, links), (0.78, kratzt), (0.90, reibt), (1.02, kratzt),
                          (1.34, stand(e))], t)
    # Techniker: hebt den Hammer und sieht ihn an
    hoch = pose(stand(e), rumpf(kopf_dreh=-16, kopf_nick=12), arm(-1, ab=12, vor=18, dreh=20, beuge=96, hand_dreh=10))
    wiegt = pose(stand(e), rumpf(kopf_dreh=-16, kopf_nick=14), arm(-1, ab=12, vor=22, dreh=20, beuge=84, hand_dreh=10, hand_kipp=14))
    return fig.folge([(0.0, stand(e)), (0.38, hoch), (0.62, wiegt), (0.86, hoch), (1.34, stand(e))], t)


def gehen(e, ph, trage=False):
    c = math.cos(2 * math.pi * ph)
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        vor = 23.0 * math.cos(2 * math.pi * p)                 # p = 0 vorn (Aufsetzen), 0,5 hinten (Abdruck)
        if p < 0.5:
            knie = 6.0 + 12.0 * math.sin(math.pi * p / 0.5)
        else:
            knie = 6.0 + 50.0 * math.sin(math.pi * (p - 0.5) / 0.5)
        if p < 0.12:
            fuss = 14.0 * (1.0 - p / 0.12)
        elif p < 0.32:
            fuss = 0.0
        elif p < 0.52:
            fuss = -40.0 * (p - 0.32) / 0.20
        elif p < 0.70:
            fuss = -40.0 + 22.0 * (p - 0.52) / 0.18
        else:
            fuss = -18.0 + 32.0 * (p - 0.70) / 0.30
        zehen = 0.0 if (0.30 < p < 0.56) else None
        teile.append(bein(s, vor=vor, knie=knie, fuss=fuss, zehen=zehen))
    teile.append(rumpf(vor=5, dreh=9 * c, becken_dreh=-5 * c))
    if e == 'feuerkrieger' and not trage:
        teile.append(arm(1, ab=15, vor=-18 * c, beuge=18 + 10 * max(0.0, -c)))
        teile.append(arm(-1, ab=15, vor=18 * c, beuge=18 + 10 * max(0.0, c)))
    elif e == 'priester' and not trage:      # die Linke haelt das Buch ruhig, die Rechte schwingt
        teile.append(arm(1, ab=14, vor=6 - 5 * c, beuge=28 - 3 * c))
        teile.append(arm(-1, ab=9, vor=20 * c, beuge=16 + 10 * max(0.0, c)))
    elif e == 'krieger':
        teile.append(arm(1, ab=14, dreh=24, vor=10 - 7 * c, beuge=46 - 5 * c))
        teile.append(arm(-1, ab=9, vor=-3 + 8 * c, beuge=12 + 4 * c, hand_dreh=12, hand_kipp=-18))
    elif trage == 'bretter':                 # Bretter unter dem rechten Arm, die Linke schwingt frei
        teile.append(arm(1, ab=9, vor=-20 * c, beuge=16 + 10 * max(0.0, -c)))
        teile.append(arm_bretter())
    elif trage:
        teile.append(arme_tragen())
    elif e == 'brave':
        teile.append(arm(1, ab=9, vor=-20 * c, beuge=16 + 10 * max(0.0, -c)))
        teile.append(arm(-1, ab=9, vor=20 * c, beuge=16 + 10 * max(0.0, c)))
    else:
        teile.append(arm(1, ab=9, vor=-19 * c, beuge=16 + 9 * max(0.0, -c)))
        teile.append(arm(-1, ab=10, vor=2 + 11 * c, beuge=22 + 5 * c, hand_dreh=12, hand_kipp=-10))
    return pose(*teile)


def c_walk(fig, e, i, n):
    return P(gehen(e, i / n))


def schlag(e):
    """Hieb mit Schwert bzw. Hammer: ueber die Schulter ausholen, steil nach unten schlagen,
    durchziehen. Linker Fuss vor."""
    if e == 'priester':     # haut mit dem Buch zu: mit der Linken ueber die Schulter ausholen, rechter Fuss vor
        aus = pose(rumpf(dreh=22, vor=-6, kopf_dreh=-16),
                   arm(1, ab=24, vor=34, beuge=134, hand_kipp=20),
                   arm(-1, ab=14, vor=22, dreh=20, beuge=52),
                   fuesse(r_vor=0.10, l_vor=-0.04), ort=(0.0, 0.03, 0.0))
        treffer = pose(rumpf(dreh=-20, vor=18, kopf_dreh=10),
                       arm(1, ab=10, vor=58, dreh=10, beuge=18, hand_kipp=-10),
                       arm(-1, ab=16, vor=-14, beuge=44),
                       fuesse(r_vor=0.14, l_vor=-0.08), ort=(0.0, -0.02, -0.05))
        durch = pose(rumpf(dreh=-26, vor=22, kopf_dreh=14),
                     arm(1, ab=4, vor=38, dreh=24, beuge=20, hand_kipp=-14),
                     arm(-1, ab=16, vor=-18, beuge=40),
                     fuesse(r_vor=0.14, l_vor=-0.08), ort=(0.0, -0.02, -0.06))
        return aus, treffer, durch
    e = wie(e) if e == 'feuerkrieger' else e
    if e == 'krieger':
        aus = pose(rumpf(dreh=-22, vor=-6, kopf_dreh=16),
                   arm(-1, ab=22, vor=26, beuge=140, hand_kipp=44),
                   arm(1, ab=14, dreh=34, vor=22, beuge=66),
                   fuesse(l_vor=0.10, r_vor=-0.04), ort=(0.0, 0.03, 0.0))
        treffer = pose(rumpf(dreh=20, vor=18, kopf_dreh=-10),
                       arm(-1, ab=10, vor=36, dreh=10, beuge=8, hand_kipp=-34),
                       arm(1, ab=14, dreh=24, vor=4, beuge=62),
                       fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.05))
        durch = pose(rumpf(dreh=28, vor=22, kopf_dreh=-14),
                     arm(-1, ab=0, vor=20, dreh=30, beuge=14, hand_kipp=-34),
                     arm(1, ab=14, dreh=22, vor=0, beuge=58),
                     fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.06))
    elif e == 'brave':      # Faustschlag mit rechts, die Linke deckt
        aus = pose(rumpf(dreh=-24, vor=-4, kopf_dreh=18),
                   arm(-1, ab=20, vor=-22, beuge=112),
                   arm(1, ab=14, vor=44, dreh=24, beuge=104),
                   fuesse(l_vor=0.10, r_vor=-0.04), ort=(0.0, 0.03, 0.0))
        treffer = pose(rumpf(dreh=26, vor=12, kopf_dreh=-16),
                       arm(-1, ab=8, vor=92, dreh=12, beuge=10),
                       arm(1, ab=18, vor=8, dreh=24, beuge=118),
                       fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.04))
        durch = pose(rumpf(dreh=30, vor=14, kopf_dreh=-18),
                     arm(-1, ab=4, vor=82, dreh=20, beuge=26),
                     arm(1, ab=18, vor=4, dreh=24, beuge=116),
                     fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.05))
    else:
        aus = pose(rumpf(dreh=-20, vor=-6, kopf_dreh=14),
                   arm(-1, ab=22, vor=38, beuge=136, hand_kipp=24),
                   arm(1, ab=14, vor=22, dreh=20, beuge=52),
                   fuesse(l_vor=0.10, r_vor=-0.04), ort=(0.0, 0.03, 0.0))
        treffer = pose(rumpf(dreh=20, vor=18, kopf_dreh=-10),
                       arm(-1, ab=10, vor=44, dreh=10, beuge=14, hand_kipp=-26),
                       arm(1, ab=16, vor=-14, beuge=44),
                       fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.05))
        durch = pose(rumpf(dreh=26, vor=22, kopf_dreh=-14),
                     arm(-1, ab=2, vor=30, dreh=26, beuge=16, hand_kipp=-28),
                     arm(1, ab=16, vor=-18, beuge=40),
                     fuesse(l_vor=0.14, r_vor=-0.08), ort=(0.0, -0.02, -0.06))
    return aus, treffer, durch


def c_punch(fig, e, i, n):
    aus, treffer, durch = schlag(e)
    if e == 'feuerkrieger':     # die Faust flammt im Schlag auf
        p = fig.folge([(0.0, stand(e)), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, stand(e))], i / 10.0)
        p.fx['flamme'] = (1.0, 1.0, 1.1, 1.35, 1.5, 1.25, 1.1, 1.0)[i % 8]
        return p
    return fig.folge([(0.0, stand(e)), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, stand(e))], i / 10.0)


def c_kick(fig, e, i, n):
    b = wie(e)
    if b == 'krieger':
        arme1 = pose(arm(1, ab=14, dreh=30, vor=20, beuge=62), arm(-1, ab=16, vor=-10, beuge=22, hand_dreh=12, hand_kipp=-18))
        arme2 = pose(arm(1, ab=14, dreh=30, vor=24, beuge=66), arm(-1, ab=18, vor=-16, beuge=20, hand_dreh=12, hand_kipp=-18))
    elif b == 'brave':
        arme1 = pose(arm(1, ab=22, vor=10, dreh=14, beuge=52), arm(-1, ab=20, vor=-12, beuge=48))
        arme2 = pose(arm(1, ab=28, vor=14, dreh=14, beuge=44), arm(-1, ab=24, vor=-20, beuge=40))
    else:
        arme1 = pose(arm(1, ab=20, vor=22, beuge=50), arm(-1, ab=18, vor=-12, beuge=34, hand_dreh=12, hand_kipp=-10))
        arme2 = pose(arm(1, ab=24, vor=30, beuge=56), arm(-1, ab=20, vor=-18, beuge=30, hand_dreh=12, hand_kipp=-10))
    hebt = pose(arme1, rumpf(vor=-4, becken_vor=-4), fz(1), bein(-1, vor=72, knie=98, fuss_rel=-10), ort=(0.05, 0.03, 0.0))
    tritt = pose(arme2, rumpf(vor=-6, becken_vor=-10), fz(1), bein(-1, vor=52, knie=16, fuss_rel=18), ort=(0.05, 0.08, 0.0))
    return fig.folge([(0.0, stand(e)), (0.20, hebt, 'aus'), (0.34, tritt, 'an'), (0.42, tritt), (0.56, hebt), (0.80, stand(e))], i / 10.0)


def c_sit(fig, e, i, n):
    b = wie(e)
    if b == 'krieger':
        arme = pose(arm(1, ab=16, dreh=10, vor=34, beuge=52), arm(-1, ab=10, vor=40, beuge=38, hand_dreh=10, hand_kipp=-30))
    elif b == 'brave':
        arme = pose(arm(1, ab=10, vor=46, beuge=44), arm(-1, ab=10, vor=46, beuge=44))
    else:
        arme = pose(arm(1, ab=10, vor=46, beuge=44), arm(-1, ab=10, vor=46, beuge=40, hand_dreh=10, hand_kipp=-20))
    return P(pose(arme, rumpf(vor=40, becken_vor=-26, kopf_nick=-6),
                  bein(1, vor=118, knie=100, ab=8, fuss=0), bein(-1, vor=118, knie=100, ab=8, fuss=0)))


def c_roll(fig, e, i, n):
    w = 360.0 * i / n
    b = wie(e)
    if b == 'krieger':
        arme = pose(arm(1, ab=16, dreh=30, vor=50, beuge=84), arm(-1, ab=10, vor=24, dreh=70, beuge=96, hand_kipp=-24))
    elif b == 'brave':
        arme = pose(arm(1, ab=14, vor=70, beuge=84), arm(-1, ab=14, vor=70, beuge=84))
    else:
        arme = pose(arm(1, ab=14, vor=70, beuge=84), arm(-1, ab=10, vor=30, dreh=70, beuge=100, hand_kipp=-24))
    p = pose(arme, rumpf(vor=56, kopf_nick=24), bein(1, vor=112, knie=124, ab=6), bein(-1, vor=104, knie=118, ab=6))
    p['hips'] = [(X, w)]
    p['flap_front'], p['flap_back'] = [(X, -60)], []
    return P(p)


def c_drown(fig, e, i, n):
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    if wie(e) == 'krieger':
        arme = pose(arm(1, ab=20 + 6 * a, dreh=50, vor=56 + 16 * a, beuge=78 - 12 * a),
                    arm(-1, ab=14, vor=-4 + 8 * b, beuge=16, hand_dreh=8, hand_kipp=-24))
    elif wie(e) == 'brave':
        arme = pose(arm(1, ab=30 + 12 * a, vor=70 + 14 * a, dreh=10, beuge=60 - 14 * a),
                    arm(-1, ab=30 - 12 * a, vor=70 - 14 * a, dreh=10, beuge=60 + 14 * a))
    else:
        arme = pose(arm(1, ab=30 + 12 * a, vor=70 + 14 * a, dreh=10, beuge=60 - 14 * a),
                    arm(-1, ab=28 - 10 * a, vor=50 - 14 * a, dreh=10, beuge=80 + 10 * a, hand_kipp=-30))
    return P(pose(arme, rumpf(vor=-6, dreh=8 * a, kopf_nick=-22, kopf_dreh=-10 * a, seit=5 * b),
                  bein(1, vor=6 + 12 * a, knie=24 - 14 * a, fuss_rel=-30), bein(-1, vor=6 - 12 * a, knie=24 + 14 * a, fuss_rel=-30),
                  boden=False, fx={'flamme': 0.6}))       # im Wasser brennen die Haende nur noch klein


def liegen(drehung, *teile, mitte=True):
    """Bauchlage. drehung: Lage des Koerpers um die Hochachse; 0 = Kopf zur Kamera, -70 = Kopf
    links und etwas naeher (die linke Seite liegt zur Kamera), 110 = Kopf rechts und etwas
    weiter weg (die rechte Seite liegt zur Kamera). mitte=False laesst die Huefte ueber dem
    Fusspunkt (Flug: die Figur dreht sich um diese Achse)."""
    p = pose(*teile)
    p['hips'] = [(X, 90), (Z, drehung)]
    p['flap_front'], p['flap_back'] = [], []
    return P(pose(p, liegt=True, mitte=mitte, boden=False, passen=False))


def c_airborne(fig, e, i, n):
    """Flug (Wirbel, Wurf): waagerecht in der Luft, Bauch nach unten, und von Bild zu Bild 360/n
    Grad um die Hochachse weitergedreht; Arme und Beine rudern um das Gleichgewicht. Gerendert
    wie die Leichen (liegend, schraeg von der Seite), das Spiel dreht die Zelle zurueck.
    Die Figur muss in jeder Richtung in das Querbild passen: der Waffenarm liegt deshalb am
    Koerper, nur der andere rudert."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    if wie(e) == 'krieger':
        arme = pose(arm(1, ab=68 + 10 * a, dreh=-85, vor=-3, beuge=88 - 12 * a, udreh=-90),
                    arm(-1, ab=18 - 6 * a, vor=-3, beuge=10 + 6 * b, hand_kipp=-24))
    elif wie(e) == 'brave':      # ohne Waffe rudern beide Arme (der Priester haelt den Buch-Arm enger)
        links = 50 if e == 'priester' else 66
        arme = pose(arm(1, ab=links + 14 * a, dreh=-85, vor=-3, beuge=78 - 16 * a + (links - 66) * -0.8),
                    arm(-1, ab=66 - 14 * a, dreh=-85, vor=-3, beuge=78 + 16 * a))
    else:
        arme = pose(arm(1, ab=78 + 16 * a, dreh=-85, vor=-3, beuge=72 - 16 * a),
                    arm(-1, ab=24 - 8 * a, vor=-3, beuge=14 + 8 * b, hand_kipp=-32))
    return liegen(-45.0 - 360.0 * i / n, arme,
                  rumpf(vor=-8, seit=5 * a, kopf_nick=-16, kopf_dreh=12 * b),
                  bein(1, vor=-5 - 5 * b, ab=17 + 6 * a, knie=24 - 14 * b, fuss_rel=-40),
                  bein(-1, vor=-5 + 5 * b, ab=17 - 6 * a, knie=24 + 14 * b, fuss_rel=-40), mitte=False)


def erloschen(e, p):
    """Die Flammen eines toten Feuerkriegers sind aus."""
    if e == 'feuerkrieger':
        p.fx['flamme'] = 0.0
    return p


# Arme einer Leiche liegen in der Bodenebene: abgespreizt (ab), der Ellbogen beugt mit dreh=-85
# zum Kopf hin statt in den Boden. Der Arm auf der Kameraseite liegt am Koerper, sonst reicht er
# unter den Bildrand; hand_kipp legt Schwert (-24) und Hammer (-32) in die Linie des Unterarms,
# udreh=-90 legt den Schild flach auf den Boden (sonst steht er auf der Kante).

def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera."""
    if wie(e) == 'krieger':
        arme = pose(arm(1, ab=26, vor=-2, beuge=22, udreh=-90), arm(-1, ab=74, vor=-3, beuge=10, hand_kipp=-24))
    elif wie(e) == 'brave':
        arme = pose(arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=70, vor=-3, beuge=22))
    else:
        arme = pose(arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=62, vor=-3, beuge=14, hand_kipp=-32))
    return erloschen(e, liegen(-70, arme, rumpf(seit=5, kopf_dreh=58, kopf_nick=-6),
                               bein(1, ab=10, dreh=14, knie=4, fuss_rel=-52), bein(-1, ab=26, dreh=70, knie=46, fuss_rel=-52)))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    if wie(e) == 'krieger':
        arme = pose(arm(1, ab=96, dreh=-85, vor=-3, beuge=74, udreh=-90), arm(-1, ab=8, vor=-2, beuge=6, hand_kipp=-24))
    elif wie(e) == 'brave':
        arme = pose(arm(1, ab=100, dreh=-85, vor=-3, beuge=70), arm(-1, ab=16, vor=-2, beuge=14))
    else:
        arme = pose(arm(1, ab=100, dreh=-85, vor=-3, beuge=70), arm(-1, ab=16, vor=-2, beuge=12, hand_kipp=-32))
    return erloschen(e, liegen(110, arme, rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6),
                               bein(1, ab=24, dreh=66, knie=40, fuss_rel=-52), bein(-1, ab=10, dreh=14, knie=4, fuss_rel=-52)))


# --- Techniker und Brave ---------------------------------------------------------------

def c_shove(fig, e, i, n):
    """Stoss mit beiden Haenden (nur Brave): Haende an die Brust, Schritt vor, stossen."""
    aus = pose(rumpf(vor=-6, kopf_nick=-4), arm(1, ab=16, vor=26, dreh=26, beuge=124), arm(-1, ab=16, vor=26, dreh=26, beuge=124),
               fuesse(l_vor=0.06, r_vor=-0.04), ort=(0.0, 0.05, -0.01))
    stoss = pose(rumpf(vor=14, kopf_nick=-10), arm(1, ab=6, vor=94, dreh=8, beuge=18, hand_knick=-50),
                 arm(-1, ab=6, vor=94, dreh=8, beuge=18, hand_knick=-50),
                 fuesse(l_vor=0.16, r_vor=-0.08), ort=(0.0, -0.01, -0.035))
    nach = pose(stoss, rumpf(vor=18, kopf_nick=-12), arm(1, ab=6, vor=92, dreh=8, beuge=8, hand_knick=-50),
                arm(-1, ab=6, vor=92, dreh=8, beuge=8, hand_knick=-50))
    return fig.folge([(0.0, stand(e)), (0.22, aus, 'aus'), (0.36, stoss, 'an'), (0.48, nach, 'aus'), (0.80, stand(e))], i / 10.0)


def c_attack(fig, e, i, n):
    """Arbeiten. Techniker: mit dem Hammer vor sich auf Hueft-Hoehe schlagen (Bauen, Reparieren).
    Brave: Lufthammer, die Faust haemmert wie mit einem Hammer (Hacken, Bauen, Pflanzen)."""
    if e == 'brave':
        # Lufthammer: die rechte Faust haemmert zweimal je Durchlauf auf die vorgehaltene Linke,
        # als hielte sie einen Hammer. Der Koerper bleibt dabei fast ruhig (frueher schlugen beide
        # Arme mit einer Kniebeuge nach unten: das las sich nicht als Arbeit).
        links = arm(1, ab=10, vor=44, dreh=20, beuge=62)
        hoch = pose(rumpf(vor=10, dreh=-14, kopf_nick=10), arm(-1, ab=32, vor=82, beuge=116), links,
                    fuesse(l_vor=0.10), ort=(0.0, 0.01, -0.03))
        halb = pose(rumpf(vor=14, dreh=-8, kopf_nick=12), arm(-1, ab=26, vor=66, beuge=112), links,
                    fuesse(l_vor=0.10), ort=(0.0, 0.01, -0.04))
        unten = pose(rumpf(vor=22, dreh=8, kopf_nick=14), arm(-1, ab=8, vor=50, dreh=14, beuge=34), links,
                     fuesse(l_vor=0.10), ort=(0.0, 0.01, -0.06))
        return fig.folge([(0, stand(e)), (1, hoch, 'aus'), (2, unten, 'an'), (3, halb, 'aus'), (4, unten, 'an'), (6, stand(e))], i)
    hoch = pose(rumpf(vor=6, dreh=-10, kopf_nick=10), arm(-1, ab=18, vor=36, beuge=132, hand_kipp=20),
                arm(1, ab=12, vor=30, dreh=16, beuge=44), fuesse(l_vor=0.10), ort=(0.0, 0.0, -0.02))
    unten = pose(rumpf(vor=30, dreh=8, kopf_nick=14), arm(-1, ab=12, vor=40, dreh=10, beuge=22, hand_kipp=-22),
                 arm(1, ab=12, vor=38, dreh=16, beuge=38), fuesse(l_vor=0.10), ort=(0.0, 0.0, -0.09))
    prall = pose(rumpf(vor=26, dreh=6, kopf_nick=14), arm(-1, ab=12, vor=40, dreh=10, beuge=40, hand_kipp=-14),
                 arm(1, ab=12, vor=38, dreh=16, beuge=38), fuesse(l_vor=0.10), ort=(0.0, 0.0, -0.08))
    return fig.folge([(0.0, stand(e)), (0.30, hoch, 'aus'), (0.46, unten, 'an'), (0.56, prall), (0.70, hoch), (1.00, stand(e))], i / 6.0)


def c_jump(fig, e, i, n):
    if i == 0:
        return P(stand(e))
    rechts = arm(-1, ab=42, dreh=-50, vor=26, beuge=72) if e == 'brave' else arm(-1, ab=34, dreh=-30, vor=40, beuge=84, hand_kipp=-10)
    return P(pose(rumpf(vor=-4, kopf_nick=-8), arm(1, ab=46, dreh=-50, vor=20, beuge=76),
                  rechts,
                  bein(1, vor=74, knie=122, fuss_rel=-25), bein(-1, vor=58, knie=106, fuss_rel=-25), boden=False,
                  ort=(0.0, 0.0, 0.03)))


def arme_tragen():
    """Ein Stamm auf der rechten Schulter, die rechte Hand haelt ihn."""
    return pose(arm(-1, ab=22, vor=56, dreh=-10, beuge=132), arm(1, ab=10, vor=4, beuge=16))


def c_carry(fig, e, i, n):
    return P(pose(stand(e), arme_tragen()))


def c_carry_walk(fig, e, i, n):
    return P(gehen(e, i / n, trage=True))


def arm_bretter():
    """Zwei Bretter unter dem rechten Arm: der Oberarm liegt darueber an, der Unterarm greift
    vorn ueber die Bretter (einheit_bauen.BRETTER)."""
    return arm(-1, ab=16, vor=6, beuge=30)


def c_carry_boards(fig, e, i, n):
    return P(pose(stand(e), arm_bretter()))


def c_carry_boards_walk(fig, e, i, n):
    return P(gehen(e, i / n, trage='bretter'))


# --- Feuerkrieger und Priester -----------------------------------------------------------

def c_throw(fig, e, i, n):
    """Fernangriff des Feuerkriegers, 9 Bilder zu 6 fps = 1,5 s (Balance.FIREWARRIOR_FIRE_COOLDOWN).
    Das Spiel startet die Animation mit dem Schuss: Bild 1 ist der Abschuss. Leicht gebueckt,
    fester Stand, die Arme angewinkelt, beide Haende zusammen; danach waechst zwischen den
    Haenden der naechste Feuerball, bis die Schleife wieder beim Abschuss ankommt."""
    beine = fuesse(l_vor=0.13, r_vor=-0.11, l_seit=0.03, r_seit=0.04)
    # nicht weiter vorstossen: um die Koerperachse passen nur 0,65 m in die Zelle, der Ball braucht davon 0,3
    stoss = pose(rumpf(vor=22, dreh=-6, kopf_nick=-16), arm(1, ab=4, vor=62, dreh=38, beuge=70),
                 arm(-1, ab=4, vor=62, dreh=38, beuge=70), beine, ort=(0.0, -0.015, -0.075))
    nach = pose(rumpf(vor=20, dreh=-4, kopf_nick=-14), arm(1, ab=6, vor=62, dreh=36, beuge=58),
                arm(-1, ab=6, vor=62, dreh=36, beuge=58), beine, ort=(0.0, -0.01, -0.07))
    laden = pose(rumpf(vor=14, dreh=4, kopf_nick=-6), haende_zusammen(0.25), beine, ort=(0.0, 0.01, -0.075))
    spannt = pose(rumpf(vor=10, dreh=8, kopf_nick=-4), haende_zusammen(0.55), beine, ort=(0.0, 0.035, -0.085))
    p = fig.folge([(0, stoss), (1, nach, 'aus'), (3, laden), (7, spannt), (8, spannt), (9, stoss, 'an')], i % 9)
    # Ball zwischen den Haenden: (Radius, Hoehe, vor den Haenden), Handflammen
    r, h, vor, hand = ((0.140, 0.16, 0.05, 1.20), (0.0, 0.0, 0.0, 0.55), (0.0, 0.0, 0.0, 0.70), (0.035, 0.05, 0.02, 0.85),
                       (0.060, 0.08, 0.02, 0.90), (0.085, 0.11, 0.02, 0.95), (0.105, 0.135, 0.02, 1.00),
                       (0.125, 0.16, 0.02, 1.00), (0.145, 0.18, 0.02, 1.05))[i % 9]
    p.fx.update(mitte_r=r, mitte_h=h, mitte_vor=vor, flamme=hand)
    return p


def c_cast(fig, e, i, n):
    """Predigen (Schleife, 12 Bilder): das Buch liegt aufgeschlagen auf der Linken, die Rechte
    gestikuliert, der Blick geht in die Menge und wandert, einmal kurz ins Buch."""
    buch = arm(1, ab=10, vor=36, dreh=22, beuge=86)
    beine = fuesse(l_seit=0.02, r_seit=0.02)
    weit = pose(rumpf(dreh=-8, vor=-2, kopf_dreh=-24, kopf_nick=-4), buch, arm(-1, ab=62, vor=38, dreh=-20, beuge=58), beine)
    zeigt = pose(rumpf(dreh=4, vor=6, kopf_dreh=10, kopf_nick=16), buch, arm(-1, ab=16, vor=84, dreh=10, beuge=30), beine)
    hoch = pose(rumpf(dreh=0, vor=-5, kopf_dreh=0, kopf_nick=-12), buch, arm(-1, ab=26, vor=118, dreh=-10, beuge=46), beine)
    quer = pose(rumpf(dreh=10, vor=2, kopf_dreh=24, kopf_nick=-2), buch, arm(-1, ab=10, vor=66, dreh=44, beuge=54), beine)
    return fig.folge([(0, weit), (3, zeigt), (6, hoch), (9, quer), (12, weit)], i * 12.0 / n)


def bild(fig, c, e, i):
    """Haltung fuer Bild i eines Clips; setzt die Flackerphase der Flammen, wenn der Clip nichts sagt."""
    p = c['fn'](fig, e, i, c['n'])
    p.fx.setdefault('phase', 2 * math.pi * i / c['n'])
    return p


def clip(name, fn, n=1, fps=None, art='', zeigen=None):
    """art: '' = acht Blickrichtungen (acht Zeilen). 'liegt' = eine Zeile, liegend von schraeg
    oben gesehen; das Bild wird quer gerendert und um 90 Grad in die Zelle gedreht (das Spiel
    dreht es zurueck). 'flug' = dasselbe, die Figur liegt aber mittig im Querbild statt am Boden."""
    return {'name': name, 'fn': fn, 'n': n, 'fps': fps, 'art': art, 'zeigen': zeigen or {}}


ALLE = [
    clip('stand', c_stand),
    clip('idle', c_idle, 8, 6),
    clip('walk', c_walk, 8, 10),
    clip('punch', c_punch, 8, 10),
    clip('kick', c_kick, 8, 10),
    clip('sit', c_sit),
    clip('roll', c_roll, 8, 8),
    clip('drown', c_drown, 4, 6),
    clip('airborne', c_airborne, 8, 8, art='flug'),
    clip('dead_back', c_dead_back, art='liegt'),
    clip('dead_front', c_dead_front, art='liegt'),
]
TRAGEN = {'Hammer': False, 'Stamm': True}
TRAGEN_BRETTER = {'Hammer': False, 'Bretter': True}
TRAGEN_FLEISCH = {'Hammer': False, 'Keule': True}
CLIPS = {
    'krieger': ALLE,
    'brave': ALLE + [
        clip('shove', c_shove, 8, 10),
        clip('attack', c_attack, 6, 6),
        clip('jump', c_jump, 2),
        clip('carry', c_carry, zeigen=TRAGEN),
        clip('carry_walk', c_carry_walk, 8, 10, zeigen=TRAGEN),
        clip('carry_boards', c_carry_boards, 1, 1, zeigen=TRAGEN_BRETTER),
        clip('carry_boards_walk', c_carry_boards_walk, 8, 10, zeigen=TRAGEN_BRETTER),
        clip('carry_meat', c_carry, 1, 1, zeigen=TRAGEN_FLEISCH),
        clip('carry_meat_walk', c_carry_walk, 8, 10, zeigen=TRAGEN_FLEISCH),
    ],
    'techniker': ALLE + [
        clip('attack', c_attack, 6, 6),
        clip('jump', c_jump, 2),
        clip('carry', c_carry, zeigen=TRAGEN),
        clip('carry_walk', c_carry_walk, 8, 10, zeigen=TRAGEN),
        clip('carry_boards', c_carry_boards, 1, 1, zeigen=TRAGEN_BRETTER),
        clip('carry_boards_walk', c_carry_boards_walk, 8, 10, zeigen=TRAGEN_BRETTER),
        clip('carry_meat', c_carry, 1, 1, zeigen=TRAGEN_FLEISCH),
        clip('carry_meat_walk', c_carry_walk, 8, 10, zeigen=TRAGEN_FLEISCH),
    ],
    'feuerkrieger': ALLE + [
        clip('shove', c_shove, 8, 10),
        clip('throw', c_throw, 9, 6),
    ],
    'priester': ALLE + [
        clip('shove', c_shove, 8, 10),
        clip('cast', c_cast, 12, 6, zeigen={'Buch': False, 'Buch_offen': True}),
    ],
}
# fps, die nicht am Sheet haengen: beide Leichen teilen sich "dead"
MANIFEST_MEHR = {'dead': 1, 'stand': 1, 'sit': 1}

import wolf_clips  # noqa: E402  (Werwoelfin: eigene Clips, brauchen die Bausteine oben)
CLIPS['werwoelfin'] = wolf_clips.CLIPS
import wolf_wild_clips  # noqa: E402  (wilde Werwoelfin: dieselben Clips, dazu der Unterkiefer)
CLIPS['werwoelfin_wild'] = wolf_wild_clips.CLIPS
import harpie_clips  # noqa: E402  (Harpie: bisher nur die Ruhepose)
CLIPS['harpie'] = harpie_clips.CLIPS
import harpie_fein_clips  # noqa: E402  (feine Harpie: ruckartig wie ein Vogel, hackt mit dem Schnabel)
CLIPS['harpie_fein'] = harpie_fein_clips.CLIPS
import lamia_clips  # noqa: E402  (Lamia: der Schwanz macht die Beinarbeit)
CLIPS['lamia'] = lamia_clips.CLIPS
import lamia_fein_clips  # noqa: E402  (Lamia mit Schlangenkopf: dieselben Clips, dazu der Unterkiefer)
CLIPS['lamia_fein'] = lamia_fein_clips.CLIPS
import fuchs_clips  # noqa: E402  (Fuchsmagierin: eigene Clips nach denen der Werwoelfin)
CLIPS['fuchsmagierin'] = fuchs_clips.CLIPS
import fuchs_natur_clips  # noqa: E402  (natuerliche Fuchsmagierin: dieselben Clips, dazu der Unterkiefer)
CLIPS['fuchsmagierin_natur'] = fuchs_natur_clips.CLIPS
import fee_clips  # noqa: E402  (Feenkoenigin: Ballettschuh-Golem mit Fluegeln, schwebt)
CLIPS['feenkoenigin'] = fee_clips.CLIPS
import echse_clips  # noqa: E402  (Drachenmaid: Echsenfrau mit Poncho; einziger Angriff ist der Flammenatem)
CLIPS['drachenmaid'] = echse_clips.CLIPS
import echse_natur_clips  # noqa: E402  (natuerliche Drachenmaid: dieselben Clips, dazu der Kragen)
CLIPS['drachenmaid_natur'] = echse_natur_clips.CLIPS
import echse_anmut_clips  # noqa: E402  (stolze Drachenmaid: dieselben Clips in neuer Haltung)
CLIPS['drachenmaid_anmut'] = echse_anmut_clips.CLIPS
import hirschkrieger_clips  # noqa: E402  (Hirschkrieger: auf Hufen, nur Schlag und Tritt)
CLIPS['hirschkrieger'] = hirschkrieger_clips.CLIPS
import tiere_clips  # noqa: E402  (Tiere der Welt: Hirschkuh, Hirsch, Affe; nur Fressen und Laufen)
CLIPS.update(tiere_clips.CLIPS)
