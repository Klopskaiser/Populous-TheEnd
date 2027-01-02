# -*- coding: utf-8 -*-
"""Harpie fuer das Kampagnenmenue (Einheit harpie_fein), seit 2026-12-23.

Nutzervorgabe 2026-12-23: Fluegel vorerst in Ordnung; Unterarme flacher, passend zu den Schwingen, die
daraus wachsen; Gesicht ganz neu, Haare feiner (sturmzerzaust passt), Brustform natuerlicher, Bauchnabel.
Beine nach Vorlagenbild in harpie_bein.py, Vogelkopf mit Schnabel in harpie_kopf.py. Becken und Shorts in harpie_becken.py. Skelett und Schwingen kommen aus harpie.py, der Rest
aus frau.py. Die Sheets im Spiel bleiben bei harpie.py.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import frau as F
import harpie as H
import harpie_becken as BK
import harpie_bein as BE
import harpie_kopf as K
from frau import V, X, Y, Z
from harpie import arm_punkte

E = None


class MASS(F.Mass):
    ort = (0.0, -0.004, 1.648)
    rumpf = [(0.900, 0.164, 0.104, 0.016), (0.950, 0.174, 0.106, 0.016), (1.000, 0.162, 0.100, 0.010), (1.050, 0.139, 0.092, 0.003),
             (1.100, 0.120, 0.085, -0.004), (1.150, 0.113, 0.082, -0.007), (1.205, 0.120, 0.085, -0.007), (1.265, 0.133, 0.091, -0.004),
             (1.325, 0.139, 0.091, 0.001), (1.375, 0.128, 0.081, 0.007), (1.412, 0.094, 0.065, 0.010), (1.440, 0.062, 0.054, 0.011),
             (1.470, 0.046, 0.042, 0.012), (1.500, 0.034, 0.032, 0.012)]     # laeuft im Hals aus: eine flache Kappe drueckte als Kante im Nacken durch
    schulter = tuple(H.SCHULTER)
    auge = (0.0365, 0.0530, 0.0020)                                 # weiter seitlich, wie beim Vogel
    auge_r = 0.0142
    auge_dreh = 22.0
    lid = (0.0146, 0.0088, 0.0078)
    lid_schraeg = 9.0
    schaedel = ((0, -0.012, 0.020), (0.0690, 0.0880, 0.0690))       # flacher als beim Menschen
    kopf_feld, kiefer, kopf_farbe = K.kopf_feld, K.kiefer, K.faerben
    vorn = 0.166
    breit = 1.06
    gelenk = (K.WINKEL - 0.012, float(K.spalt_z(K.WINKEL)))         # dicht am Mundwinkel: der Schnabel klappt als V auf, die Wange bleibt
    iris = 1.85
    ohr_spitz = True
    brust = 0.96
    nabel_z = 1.056
    haut, haut_rot, haut_tief = '#E6B08A', '#D4806A', '#BC7C5C'
    lippe, lid_ton, braue = '#B75F58', '#A5705F', '#22306E'


# Stellschrauben der Kopfvarianten (harpie_arten.py); hier stehen die Werte der Fassung im Spiel
PONY = 0.55                     # Anteil der Straehnen, die vorn ins Gesicht fallen
NABEL = '#7E4532'
TOP = ('#40445A', '#8A93BE')     # Oberteil: Stoff, Borte
ARMFLAUM = '#D8CFC0'            # Haut unter den Deckfedern
DECKWAHL = (0.30, 0.25, 0.30, 0.15)    # Anteile von hp_feder, hp_feder_b, hp_decke, hp_decke_b in den kleinen Federn am Unterarm
SCHOPFSPITZE = 'hp_feder'
HALSFLAUM = K.GEFIEDER['warm']  # Haut unter dem auslaufenden Gefieder
zusatz = lambda kopf, m: []     # weitere Federn am Kopf

FARBEN = {
    'hf_weiss': '#EFE9DC', 'hf_iris': '#D9851C', 'hf_rand': '#5E3208', 'hf_pupille': '#0C0706', 'hf_glanz': '#FFFFFF',
}

# Nutzervorgabe 2026-12-23: Koerper kuerzer, Beine laenger. Gebaut wird in den alten Hoehen, dehnen() verschiebt am Ende
# alles in der Hoehe: (Bauhoehe z, Faktor). Fuss, Becken, Brust, Kopf und Fluegel behalten ihre Form.
STRECKUNG = [(-0.030, 1.0), (0.000, 1.16), (0.120, 1.16), (0.160, 1.05), (0.200, 1.18), (0.460, 1.18), (0.495, 1.08), (0.540, 1.17), (0.840, 1.17),
             (0.900, 1.0), (0.985, 1.0), (1.030, 0.62), (1.180, 0.62), (1.225, 0.92), (1.345, 0.92), (1.375, 1.0)]
# Der Hals ist unter und ueber dem Halsband gestaucht (kuerzer und dicker, Nutzervorgabe 2026-12-23), das Band selbst behaelt seine Hoehe
HALS = [(1.395, 1.0), (1.430, 0.66), (1.460, 0.66), (1.477, 1.0), (1.503, 1.0), (1.516, 0.50), (1.575, 0.50), (1.595, 1.0)]
_Z = np.linspace(H.GRUND - 0.1, 2.2, 2301)


def _tabelle(streckung):
    return np.concatenate([[0.0], np.cumsum(np.interp((_Z[1:] + _Z[:-1]) / 2, *zip(*streckung)) * np.diff(_Z))]) + _Z[0]


_NEU = _tabelle(STRECKUNG + HALS)


def einstellen():
    """Die Naht von Kopf und Rumpf liegt unter dem Halsband (frau.py teilt sich diesen Wert mit der Lamia)."""
    F.HALS_SCHNITT = 1.487


def dehnen(z):
    """Bauhoehe -> Hoehe an der fertigen Figur (vor dem Anheben um -GRUND)."""
    return np.interp(z, _Z, _NEU)


# Der Rumpf ist schmaler als gebaut (Nutzervorgabe 2026-12-23), Kopf, Haar, Arme und die Dicke der Beine bleiben:
# die Huefte und die Schultern ruecken nach innen, Beine und Arme wandern mit.
SCHMAL = 0.85
BEIN_INNEN = (1.0 - SCHMAL) * H.HUEFTE.x
ARM_INNEN = (1.0 - SCHMAL) * H.SCHULTER.x


def breite(x, z):
    """Seitliche Lage x auf der Bauhoehe z -> Lage an der schmaleren Figur."""
    ax = np.abs(x)
    rumpf = ax * (1.0 - (1.0 - SCHMAL) * (1.0 - F.st(1.425, 1.490, z)))
    unten = 1.0 - F.st(0.30, 0.60, z)                                   # innen am Schenkel bleibt die Mitte frei
    bein = ax - BEIN_INNEN * np.maximum(F.st(0.0, 0.085, ax), unten)
    w = 1.0 - F.st(0.780, 0.915, z)
    return np.sign(x) * ((1 - w) * rumpf + w * bein)


def gedehnt(p):
    return V(float(breite(np.float64(p[0]), np.float64(p[2]))), p[1], float(dehnen(p[2])))


ARM_KNOCHEN = ('upper_arm', 'forearm', 'hand', 'sec', 'prim')
ARM_HOCH = float(dehnen(H.SCHULTER.z)) - H.SCHULTER.z                # Arme und Schwingen wandern starr mit der Schulter


def strecken(teile, skelett):
    """Netze und Knochen auf die neuen Proportionen bringen."""
    for o in teile:
        co, _ = F.punkte(o)
        arme = {g.index for g in o.vertex_groups if g.name.startswith(ARM_KNOCHEN)}
        w = np.zeros(len(co))
        if arme:
            for v in o.data.vertices:
                w[v.index] = min(1.0, sum(g.weight for g in v.groups if g.group in arme))
        neu = np.array(co, dtype=np.float64)
        neu[:, 2] = (1 - w) * dehnen(co[:, 2]) + w * (co[:, 2] + ARM_HOCH)
        if not o.name.startswith(('Haar', 'Federschopf')):
            x = np.asarray(co[:, 0], dtype=np.float64)
            neu[:, 0] = (1 - w) * breite(x, np.asarray(co[:, 2], dtype=np.float64)) + w * (x - np.sign(x) * ARM_INNEN)
        o.data.vertices.foreach_set('co', neu.astype(np.float32).ravel())
        o.data.update()
    bpy.ops.object.select_all(action='DESELECT')
    skelett.hide_set(False)
    skelett.select_set(True)
    bpy.context.view_layer.objects.active = skelett
    bpy.ops.object.mode_set(mode='EDIT')
    ziel = {}
    for b in skelett.data.edit_bones:
        if b.name.startswith(ARM_KNOCHEN):
            ziel[b.name] = tuple(p + V(-math.copysign(ARM_INNEN, p.x), 0, ARM_HOCH) for p in (b.head, b.tail))
        else:
            ziel[b.name] = (gedehnt(b.head), gedehnt(b.tail))
    for b in skelett.data.edit_bones:
        b.head, b.tail = ziel[b.name]
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.context.view_layer.update()


# Unterarm und Fluegelhand: (Meter ab dem Ellbogen, halbe Breite zur Hinterkante, halbe Dicke)
FLACH = [(-0.02, 0.0310, 0.0290), (0.03, 0.0390, 0.0270), (0.08, 0.0425, 0.0240), (0.15, 0.0400, 0.0200), (0.22, 0.0340, 0.0165),
         (0.26, 0.0310, 0.0150), (0.30, 0.0240, 0.0125), (0.338, 0.0130, 0.0085)]
LANG = H.UNTERARM + H.HAND - 0.007


def arm(p):
    """Oberarm wie ein Mensch, Unterarm und Fluegelhand flach: duenn quer zur Fluegelflaeche, breit zur
    Hinterkante hin, vorn abgerundet - die Schwingen wachsen aus der Kante."""
    ober = F.menschenarm(p, MASS, arm_punkte, nur_ober=True)
    Lb = arm_punkte(1)[1]
    f, h, n = H.fluegel_achsen(1)
    q = [p[i] - Lb[i] for i in range(3)]
    t, u, v = (sum(q[i] * a[i] for i in range(3)) for a in (f, h, n))
    tk = np.clip(t, 0.0, LANG)
    b, d = F._tab(FLACH, tk, 1), F._tab(FLACH, tk, 2)
    u = u - 0.006 * F.st(0.0, 0.08, tk)
    unter = (np.sqrt((u / b) ** 2 + (v / d) ** 2 + ((t - tk) / d) ** 2 + 1e-9) - 1) * d
    return F.weich_min(ober, unter, 0.014)


def rumpf_netz(rumpf_dazu=None, h=0.0036, ziel=400000):
    pk, vier = F.netz_gespiegelt(lambda p: F.feld(p, MASS, arm, rumpf_dazu), (0, -0.175, 0.925), (0.625, 0.135, F.HALS_SCHNITT + 0.026), h)
    ob = F.netz_objekt('Rumpf', pk, vier, ['hp_haut'])
    F.beschneiden(ob, lambda c: (c[:, 2] > F.HALS_SCHNITT + 0.006) | ((c[:, 2] < 0.945) & (np.abs(c[:, 0]) < 0.28)))
    F.duenner(ob, ziel)
    m = MASS
    co, no = F.punkte(ob)
    rgb = F.haut_ton(co, m)
    tief = F.srgb(m.haut_tief)
    ax = np.abs(co[:, 0])
    rgb = F.mische(rgb, tief, 0.30 * F._glocke(ax, 0.010) * (co[:, 1] < 0) * F.st(1.00, 1.04, co[:, 2]) * (1 - F.st(1.18, 1.22, co[:, 2])))
    n = F.nabel_ort(m)
    rgb = F.mische(rgb, F.srgb(NABEL), 0.85 * F._glocke(np.sqrt(co[:, 0] ** 2 + ((co[:, 2] - n[2]) / 1.5) ** 2), 0.0050) * (co[:, 1] < 0))
    rgb = F.mische(rgb, tief, 0.25 * F.st(0.3, 1.0, -no[:, 2]) * (co[:, 1] < 0.0) * (co[:, 2] > 1.2) * (ax < 0.2))
    Lb, f = arm_punkte(1)[1], arm_punkte(1)[4]                  # unter den Deckfedern hell
    t = (ax - Lb.x) * f.x + (co[:, 1] - Lb.y) * f.y + (co[:, 2] - Lb.z) * f.z
    rgb = F.mische(rgb, F.srgb(ARMFLAUM), F.st(0.000, 0.022, t) * (ax > 0.28))
    # heller Flaum unter dem auslaufenden Gefieder
    rgb = F.mische(rgb, F.srgb(HALSFLAUM), 0.90 * F.st(0.05, 0.95, verlauf(co)))
    F.farbe_setzen(ob, rgb)
    return ob


def deckfedern_bauen():
    """Kleine Federn dachziegelartig um den flachen Unterarm, am Ellbogen kurz und zerstreut auslaufend."""
    rng = np.random.RandomState(7)
    teile = []
    for s, e in ((1, '.L'), (-1, '.R')):
        Lb = arm_punkte(s)[1]
        f, h, n = H.fluegel_achsen(s)
        bm = bmesh.new()
        reihen = np.concatenate([[-0.034, -0.018, -0.002], np.arange(0.014, LANG - 0.035, 0.0225)])
        for j, t0 in enumerate(reihen):
            m = 11 if t0 < 0.20 else 9
            for k in range(m):
                w = math.radians(-155 + 310 * (k + 0.5 * (j % 2)) / (m - 0.5))         # 0 = Vorderkante, +-180 = Hinterkante
                if t0 < 0.0 and rng.rand() < (0.45 if t0 < -0.03 else 0.2):
                    continue
                t = t0 + rng.uniform(-0.005, 0.005)
                tk = max(t, 0.0)
                b, d = (float(np.interp(tk, [z[0] for z in FLACH], [z[i] for z in FLACH])) for i in (1, 2))
                if t < 0.0:
                    b = d = 0.0305
                ort = Lb + f * t - h * (math.cos(w) * b - 0.006 * min(1.0, tk / 0.08)) + n * (math.sin(w) * d)
                if t < 0.0:
                    ort = Lb + arm_punkte(s)[3] * t - h * (math.cos(w) * b) + n * (math.sin(w) * d)
                aus = (-h * (math.cos(w) / b) + n * (math.sin(w) / d)).normalized()
                tang = (h * (math.sin(w) * b) + n * (math.cos(w) * d)).normalized() * (1 if w >= 0 else -1)
                quer = math.radians(16 + 30 * abs(w) / math.pi + rng.uniform(-6, 6))
                u = (f * math.cos(quer) + tang * math.sin(quer) + aus * 0.10).normalized()
                nn = (aus - u * aus.dot(u)).normalized()
                klein = min(1.0, 0.45 + 0.55 * max(0.0, (t + 0.034) / 0.075)) * (1.0 - 0.25 * max(0.0, (t - 0.24) / 0.10))
                H.feder(bm, ort - aus * 0.0015, u, nn, 0.066 * klein * rng.uniform(0.9, 1.15), 0.0145 * klein * rng.uniform(0.9, 1.1),
                        int(rng.choice([0, 1, 3, 4], p=DECKWAHL)), dick=0.0022, bogen=rng.uniform(-0.05, 0.05), seg=6)
        ob = E.objekt('Deckfedern' + e, bm, H.MATS_FLUEGEL)
        teile.append(ob)
    return teile


def arm_probe():
    return deckfedern_bauen()


def gesicht_dazu(kopf, skelett):
    m = MASS
    teile = [F.augen_bauen(m, skelett, ('hf_weiss', 'hf_iris', 'hf_rand', 'hf_pupille', 'hf_glanz'))]
    for o in F.lider_bauen(m, skelett):                 # Vogelaugen: Lider ja, Wimpern und Brauen nein
        if o.name.startswith('Wimpern'):
            bpy.data.objects.remove(o)
        else:
            F.farbe_setzen(o, F.srgb(K.FARBEN['ring']) * 0.8)
            teile.append(o)
    return teile                                        # das Gefieder kommt in figur_bauen dazu: es laeuft ueber die Schultern aus


# =============================================================================
# Haar: viele duenne Straehnen, vom Sturm nach hinten und zu ihrer Linken gerissen
# =============================================================================

def haaransatz(psi):
    return np.interp(np.abs(psi), [0.0, 0.35, 0.80, 1.15, 1.45, 1.75, 2.10, math.pi], [0.055, 0.051, 0.034, 0.010, -0.010, -0.027, -0.055, -0.070])


def haar_bauen(haut, skelett):
    m = MASS
    H_ = F.Haar(F.beidseitig(type('OhneOhren', (m,), {'ohren': False}), arm), saat=11)
    rng = H_.rng
    teile = []

    def lage(n, plus_von, plus_bis, lang_von, lang_bis, breit, wirbel, frei):
        ort, aus = F.kopfhaut(m, haaransatz, n, rng, 0.004)
        n = len(ort)
        x, f, z0 = (ort[:, 0] - m.ort[0]) / (m.mass * m.breit), -(ort[:, 1] - m.ort[1]) / m.mass, (ort[:, 2] - m.ort[2]) / m.mass
        pony = (f > 0.045) & (rng.rand(n) < PONY)
        lang = rng.uniform(lang_von, lang_bis, n) * np.where(pony, 0.44, 1.0) * (1 + 0.25 * F.st(0.0, 0.08, z0))
        plus = rng.uniform(plus_von, plus_bis, n)
        wind = np.stack([np.full(n, 0.45), np.full(n, 0.75), np.full(n, -0.10)], axis=1)
        wind[pony] = np.stack([rng.uniform(0.2, 1.0, pony.sum()), np.full(pony.sum(), -0.30), np.full(pony.sum(), -0.60)], axis=1)
        r = 0.55 * aus + 0.7 * wind + rng.normal(0, 0.16, (n, 3))
        r -= aus * np.minimum(0, np.sum(r * aus, axis=1))[:, None]
        r /= np.linalg.norm(r, axis=1)[:, None]

        def zug(p, t):
            v = 0.55 * wind * (1 - 0.35 * t) + H_.zur_haut(p, plus + 0.006, 0.04) * (0.75 * (1 - frei))[:, None]
            v[:, 2] -= np.where(pony, 0.25, 0.30 + 0.35 * t)
            v[:, 0] += np.sign(x) * 0.25 * F.st(-0.02, 0.03, -p[:, 1]) * ~pony          # am Gesicht vorbei
            gesicht = (1 - F.st(1.675, 1.705, p[:, 2])) * F.st(0.030, 0.060, -p[:, 1]) * (1 - F.st(0.080, 0.092, np.abs(p[:, 0])))
            v[:, 0] += np.where(p[:, 0] < -0.02, -1, 1) * 1.6 * gesicht
            v[:, 1] += 1.2 * gesicht
            return v
        bahn = H_.laufen(ort, r, lang, 26, zug, plus, wirbel=wirbel, steif=0.70, frequenz=9.0, eigen=0.9)
        kx, kf, kz = F.kopfmass(np.moveaxis(bahn, 2, 0), m)     # keine Straehnen quer vor dem Schnabel
        bahn = bahn[~((np.abs(kx) < 0.066) & (kf > 0.036) & (kz < 0.013)).any(axis=1)]
        n = len(bahn)
        teile.append(H_.netz(bahn, rng.uniform(0.6, 1.25, n) * breit, rng.uniform(0.0014, 0.0024, n), seg=5, spitz=0.45))
    null = lambda n: np.zeros(n)
    for n, a, b, l0, l1, breit, wirbel, frei in ((320, 0.005, 0.010, 0.15, 0.23, 0.0140, 0.35, 0.0), (320, 0.010, 0.022, 0.15, 0.26, 0.0090, 0.60, 0.30),
                                                  (170, 0.016, 0.032, 0.12, 0.21, 0.0062, 0.70, 0.55), (60, 0.018, 0.036, 0.08, 0.15, 0.0034, 0.90, 0.70)):
        k = F.kopfhaut(m, haaransatz, n, rng, 0.004)[0]
        lage(n, a, b, l0, l1, breit, wirbel, np.full(len(k), frei))
    haar = H_.objekt('Haar_sturm', teile, m)
    F.duenner(haar, 75000)
    kappe = F.kappe_bauen(m, haaransatz)
    # Schopf: ein paar schmale Federn, die aus dem Haar nach hinten oben stehen
    bm = bmesh.new()
    for x, f, z, dx, dy, dz, lang, breit in ((0.006, 0.010, 0.106, 0.10, 0.86, 0.62, 0.190, 0.0150), (-0.016, -0.010, 0.106, -0.10, 0.90, 0.48, 0.165, 0.0135),
                                             (0.026, -0.012, 0.102, 0.34, 0.86, 0.44, 0.160, 0.0135), (0.000, -0.040, 0.098, 0.06, 0.96, 0.22, 0.150, 0.0130),
                                             (0.040, -0.036, 0.088, 0.52, 0.86, 0.16, 0.135, 0.0115), (-0.036, -0.034, 0.090, -0.30, 0.94, 0.20, 0.130, 0.0115)):
        u = V(dx, dy, dz).normalized()
        nn = (Z - u * Z.dot(u)).normalized()
        H.feder(bm, F.welt(x, f, z, m), u, nn, lang, breit, 0, 1, ab=0.70, bogen=0.10, dick=0.0026, kipp=14)
    schopf = E.objekt('Federschopf', bm, [E.STAMMESFARBE, SCHOPFSPITZE])
    if skelett is None:
        return [haar, kappe, schopf]
    haut.gewichte(haar, skelett, erlaubt=['neck', 'chest'])
    co, _ = F.punkte(haar)
    w = F.st(1.430, 1.520, co[:, 2])
    kopf = haar.vertex_groups.get('head') or haar.vertex_groups.new(name='head')
    for v in haar.data.vertices:
        a = float(w[v.index])
        if a > 0.001:
            for g in list(v.groups):
                g.weight *= 1 - a
            kopf.add([v.index], a, 'REPLACE')
    for o in (kappe, schopf):
        E.starr(o, skelett, 'head')
    return [haar, kappe, schopf]


def schnitt(x, y, z):
    """Sportliches Oberteil: breites Band, vorn hoch geschlossen, Traeger zum Halsband."""
    band = np.maximum(z - (1.328 + 0.026 * F.st(0.010, 0.060, x)), 1.206 - z)
    # Armloch: von der Seite gesehen ein Bogen (Ellipse in y, z) vom Traeger zur Achsel, hinten sanft hinab zum Rueckenband
    mitte = 1.395 - 0.026 * F.st(0.000, 0.100, y)
    loch = (np.sqrt((np.minimum(y - 0.015, 0) / 0.100) ** 2 + ((z - mitte) / 0.105) ** 2 + 1e-9) - 1) * 0.100
    loch = loch + 0.05 * (1 - F.st(0.050, 0.070, x)) * (1 - F.st(-0.030, 0.010, y))
    band = F.weich_max(band, -loch, 0.010)
    ax, az, bx, bz = 0.072, 1.335, 0.034, 1.486
    t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
    traeger = np.sqrt((x - ax - t * (bx - ax)) ** 2 + (z - az - t * (bz - az)) ** 2) - (0.0190 - 0.0070 * t)
    traeger = np.where(y > -0.005, 9.0, traeger)
    rund = 0.012 + 0.020 * F.st(0.050, 0.080, x)
    halsband = np.abs(z - 1.490) - 0.0115
    return F.weich_min(band, np.minimum(traeger, halsband), rund)


def verlauf(p):
    """Dichte des Gefieders: 1 am Halsband, von dort allmaehlich auf 0 ueber Schluesselbein, Schultern und Nacken. p (n, 3)."""
    ax = np.abs(p[:, 0])
    kante = np.where(p[:, 1] < -0.004, 1.338, 1.350) + 0.20 * ax
    return F.st(0.0, 1.0, (p[:, 2] - kante) / 0.135) * (1 - F.st(0.060, 0.195, ax))


def unter_stoff(c):
    """Unter Halsband und Traegern liegen die Federn flach an, der Stoff bleibt obenauf."""
    ab = float(schnitt(*(np.array([v], dtype=np.float32) for v in (abs(c[0]), c[1], c[2])))[0])
    return 0.25 + 0.75 * float(F.st(0.000, 0.012, ab))


def oberteil():
    return F.oberteil_bauen(MASS, schnitt, *TOP, borte_breit=0.0055, h=0.0022, ziel=20000)


# =============================================================================
# Sheets im Spiel: Farbe je Punkt, Haar und Scheitelfedern in der Stammesfarbe
# =============================================================================

def fuer_sheets(teile):
    """Jedes Teil bekommt `farbe` und `maske` (Anteil der Stammesfarbe), so liest sie echse_natur.aufnehmen()."""
    blau, hell = F.srgb(K.GEFIEDER['blau']), 0.86
    for o in teile:
        me = o.data
        if 'farbe' in me.color_attributes:
            n = len(me.vertices)
            a = np.empty(n * 4, dtype=np.float32)
            me.color_attributes['farbe'].data.foreach_get('color', a)
            rgb = a.reshape(-1, 4)[:, :3].astype(np.float64)
            if E.MODUS == 'sheets':                         # ein Auge ist im Spiel kaum einen Bildpunkt breit: samt Ring dunkel
                co, _ = F.punkte(o)
                mitte = gedehnt(F.auge_welt(0, 0, 0, 1, MASS)) + V(0, 0, -H.GRUND)
                nah = np.linalg.norm((np.abs(co[:, 0]) - mitte.x, co[:, 1] - mitte.y, co[:, 2] - mitte.z), axis=0) < 0.0175
                nah &= (rgb[:, 0] > 2.2 * rgb[:, 2]) | o.name.startswith(('Augen', 'Lid'))
                rgb[nah] = F.srgb('#3A2208')
            if o.name.startswith('Haar'):
                maske = np.ones(n)
            elif o.name in ('Adlerhaube', 'Gesichtsfedern', 'Schurz') or o.name.startswith('Koerper'):
                # Nur blaue Federn und blaue Stoffe nehmen die Stammesfarbe an.
                maske = np.clip((rgb[:, 2] - rgb[:, 0]) / 0.075, 0, 1)
            else:
                maske = np.zeros(n)
            ton = rgb.max(axis=1) / (0.80 if o.name.startswith('Haar') else blau[2])      # Helligkeit der Straehne bleibt
            grau = hell * np.clip(ton, 0.30, 1.0)
            rgb = rgb * (1 - maske)[:, None] + grau[:, None] * maske[:, None]
            ecken = 'POINT'
        else:                                               # Teile mit einfachen Materialien
            mat = np.empty(len(me.polygons), dtype=np.int32)
            me.polygons.foreach_get('material_index', mat)
            lang = np.empty(len(me.polygons), dtype=np.int32)
            me.polygons.foreach_get('loop_total', lang)
            stamm = np.array([m.name == E.STAMMESFARBE for m in me.materials])
            toene = np.array([(0.86,) * 3 if s else tuple(E.farbe(m.name))[:3] for s, m in zip(stamm, me.materials)])
            wer = np.repeat(mat, lang)
            rgb, maske, ecken = toene[wer], stamm[wer].astype(float), 'CORNER'
        for name, w in (('farbe', rgb), ('maske', np.repeat(maske[:, None], 3, axis=1))):
            if name in me.color_attributes:
                me.color_attributes.remove(me.color_attributes[name])
            at = me.color_attributes.new(name=name, type='FLOAT_COLOR', domain=ecken)
            at.data.foreach_set('color', np.concatenate([w, np.ones((len(w), 1))], axis=1).astype(np.float32).ravel())


# =============================================================================
# Zusammenbau
# =============================================================================

def figur_bauen():
    einstellen()
    alte = H.figur_bauen()
    skelett, koerper = alte.sk, alte.koerper
    boden = Matrix.Translation((0, 0, H.GRUND))
    behalten = [o for n, o in alte.objekte.items() if n.startswith(('Fluegel', 'Krallen')) and not n.startswith('Krallen_Fuss')]
    for o in list(alte.objekte.values()):
        if o != koerper and o not in behalten:
            bpy.data.objects.remove(o)
    for o in [koerper] + behalten:
        o.data.transform(boden)
    skelett.data.transform(boden)
    bpy.context.view_layer.update()
    alt = E.Haut(koerper)
    m = MASS
    BE.E = E
    F.knochen_dazu(skelett, F.gesichtsknochen(m) + BE.knochen())

    BK.E = E
    rumpf = rumpf_netz(BK.rumpf_dazu(m))
    traeger = BK.Traeger(alt, skelett, m)
    E.log('  ' + traeger.bericht)
    alt.gewichte(rumpf, skelett, fest=traeger)
    E.log(F.gewichte_glaetten(rumpf, 1.00, F.HALS_SCHNITT, arm_punkte))
    F.duenner(rumpf, 40000)                         # erst nach dem Glaetten: ausgeduennt sind die Kanten ungleich lang, dann wird es fleckig
    kopf = F.kopf_bauen(m, arm)
    F.kopf_gewichte(kopf, m, alt, skelett)
    gesicht = gesicht_dazu(kopf, skelett)
    beine = BE.netz(lambda p: BK.ganz(p, m))
    alt.gewichte(beine, skelett, fest=lambda co: BE.gewicht(co) or traeger(co))
    becken = BK.netz(m)
    alt.gewichte(becken, skelett, fest=traeger)
    # vom alten Koerper bleiben nur Vertexgruppen und Bindung, das Netz kommt ganz aus den neuen Teilen
    co, _ = F.punkte(koerper)
    me = koerper.data
    toene = np.array([E.farbe(mt.name) for mt in me.materials])
    summe, zahl = np.zeros((len(co), 3)), np.zeros(len(co))
    for p in me.polygons:
        for v in p.vertices:
            summe[v] += toene[p.material_index]
            zahl[v] += 1
    F.farbe_setzen(koerper, summe / np.maximum(zahl, 1)[:, None])
    F.beschneiden(koerper, lambda c: np.ones(len(c), dtype=bool))
    bpy.ops.object.select_all(action='DESELECT')
    for o in (rumpf, kopf, koerper, becken, beine):
        o.select_set(True)
    bpy.context.view_layer.objects.active = koerper
    bpy.ops.object.join()
    koerper.data.polygons.foreach_set('use_smooth', [True] * len(koerper.data.polygons))
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    E.log('  feiner Koerper: %d Punkte, %d ohne Gewicht' % (len(koerper.data.vertices), leer))
    bpy.context.view_layer.update()
    neu = E.Haut(koerper)
    top = oberteil()
    neu.gewichte(top, skelett)
    hose = BK.shorts(m)
    for o in hose:
        neu.gewichte(o, skelett, fest=traeger)
        E.log('  ' + BK.glaetten(o, 0.006))
    gesicht.append(K.gefieder(koerper, m, haaransatz, lambda p, rng: verlauf(p) > 0.01, verlauf=verlauf, flach=unter_stoff))
    neu.gewichte(gesicht[-1], skelett)
    for o in zusatz(koerper, m):
        E.starr(o, skelett, 'head')
        gesicht.append(o)
    federn = deckfedern_bauen()
    for o in federn:
        neu.gewichte(o, skelett)
    teile = [koerper] + gesicht + [top] + federn + behalten + hose + BE.krallen(skelett) + haar_bauen(neu, skelett)
    n = len(koerper.data.vertices)
    F.beschneiden(koerper, BK.verdeckt)              # erst jetzt: neu.gewichte braucht die Haut unter den Shorts
    E.log('  unter den Shorts entfernt: %d Punkte' % (n - len(koerper.data.vertices)))
    strecken(teile, skelett)
    hoch = Matrix.Translation((0, 0, -H.GRUND))
    for o in teile:
        o.data.transform(hoch)
    skelett.data.transform(hoch)
    bpy.context.view_layer.update()
    skelett.hide_render = True
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.vertices)) for o in teile))
    oben = V(0, 0, -H.GRUND)
    H.FIGUR = E.bewegung.Figur(skelett, koerper, arm_punkte, gedehnt(H.HUEFTE) + oben, gedehnt(H.KNIE) + oben, gedehnt(H.HOCKE) + oben, {o.name: o for o in teile})
    H.FIGUR.schulterhub = E.bewegung.SCHULTERHUB
    if E.MODUS in ('sheets', 'bild', 'entwurf'):
        if not E.ART_ENDUNG:
            import harpie_gefieder
            # Das Menue benennt die Punktfarben vor dem Gefiederbau in Col um.
            for o in (koerper, bpy.data.objects['Gesichtsfedern']):
                o.data.color_attributes['farbe'].name = 'Col'
            harpie_gefieder.bauen(H.FIGUR)
            teile = list(H.FIGUR.objekte.values())
            H.FIGUR.sichtbar = {o.name: not o.hide_render for o in teile}
            for o in teile:
                if 'Col' in o.data.color_attributes:
                    o.data.color_attributes['Col'].name = 'farbe'
        fuer_sheets(teile)
    return H.FIGUR
