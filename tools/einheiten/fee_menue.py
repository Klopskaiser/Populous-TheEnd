# -*- coding: utf-8 -*-
"""Weitere Bewegungen der Feenkoenigin im Kampagnenmenue (seit 2026-12-23, wird von menue.py geladen).

Nutzervorgabe 2026-12-23: Sie soll zwischendurch landen und eine Dehnuebung machen, eine Pirouette drehen
und dem Betrachter im Fliegen zuwinken. `idle` und `gesture` stehen weiter in menue_clips.py.

Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (RUHE nennt alle). Anders als bei der Woelfin laufen
die Werte ohne Halt durch die Schluessel (fluss()): nur wo zwei Schluessel gleich sind, bleibt sie stehen.

Beine: gestellt wird die Schuhspitze. *_vor, *_seit: Spitze gegen die Bauhaltung (m), *_hoch: tiefster Punkt des
Schuhs ueber dem Boden, *_fuss und *_zeh: Neigung von Fuss und Ballen in der Welt (- = Spitze nach unten; fuss -45 mit
zeh 0 ist halbe Spitze). Zeigen die Zehen steiler nach unten als der Fuss, biegt sich der Mittelfuss mit (mittelfuss(),
Knochen arch.L/.R) und der Spann woelbt sich zu einem Bogen: ganze Spitze ist fuss -58 mit zeh -90, nie beide -90 (dann knickt
der Knoechel ab, Nutzervorgabe 2026-12-23).
 *_folgt 0 .. 1: der Fuss steht nicht am Boden und richtet sich seitlich nach dem Schienbein.
 *_aus: Fuss und *_knie: Knie nach aussen gedreht, *_kipp: Fuss auf die Aussenkante gekippt (90 = Sohlen zueinander). Die Huefthoehe z ist gegen den
Stand mit gestreckten Beinen gemessen; reicht ein Bein nicht bis zum Fuss, sinkt der Koerper (_bein).

Haende (seit 2026-12-24): *_hand_beugt beugt das Handgelenk, *_hand_woelbt den Schuh in sich (je + = zur Sohle hin), siehe
hand_stellen(). mit_haenden() laesst sie dazu in jedem Clip der Bewegung des Arms weich hinterherlaufen.
*_frei 0 .. 1: das Bein haengt nicht am Boden, sondern zeigt um *_heb Grad nach hinten gehoben und *_weg Grad nach aussen (Arabesque).

Ganze Figur zuletzt: flug hebt sie, px / py schieben sie, gier dreht sie um den Punkt (achse_x, achse_y).
"""
import functools
import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector

import bewegung as B
import fee_clips as F
import fee_gelenke as FG
from bewegung import X, Z, P, pose, rumpf
from menue_clips import fee_idle, greifen, huelle

V = Vector
IDLE = 6.0                  # Dauer eines Teils der Ruhe (menue.CLIPS)
SCHLAEGE = 9                # Fluegelschlaege je Teil (Nutzervorgabe 2026-12-24: schneller; vorher 8 in 12 s)
SCHLAG = SCHLAEGE / IDLE    # je Sekunde
_mass = {}                  # Masse der Figur, einmal je Lauf: _messen()


# =============================================================================
# Spuren
# =============================================================================

def fluss(punkte, t):
    """Weiche Kurve durch (Zeit, Wert) ohne Ueberschwingen (monoton kubisch), steht am Anfang und Ende still."""
    if t <= punkte[0][0]:
        return punkte[0][1]
    if t >= punkte[-1][0]:
        return punkte[-1][1]
    n = len(punkte)
    h = [punkte[i + 1][0] - punkte[i][0] for i in range(n - 1)]
    d = [(punkte[i + 1][1] - punkte[i][1]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    for i in range(1, n - 1):
        if d[i - 1] * d[i] > 0.0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    i = next(j for j in range(n - 1) if t <= punkte[j + 1][0])
    u = (t - punkte[i][0]) / h[i]
    return ((1 + 2 * u) * (1 - u) ** 2 * punkte[i][1] + u * (1 - u) ** 2 * h[i] * m[i]
            + u * u * (3 - 2 * u) * punkte[i + 1][1] + u * u * (u - 1) * h[i] * m[i + 1])


def lesen(keys, t, dauer, ruhe):
    """keys: [(Zeit, {Stellgroesse: Wert})]; jede Groesse beginnt und endet bei ihrem Wert in `ruhe`."""
    aus = {}
    for name, r in ruhe.items():
        aus[name] = fluss([(0.0, r)] + sorted((z, k[name]) for z, k in keys if name in k) + [(dauer, r)], t)
    return aus


def beide(**w):
    """Dieselben Werte fuer beide Beine (Namen ohne l_ / r_)."""
    return {a + n: x for n, x in w.items() for a in ('l_', 'r_')}


def arme(wer='lr', **w):
    return {'a%s_%s' % (s, n): x for n, x in w.items() for s in wer}


def hand(*folge, wer='lr', nach=0.09):
    """Schluessel fuer die Haende: (Zeit, Handgelenk, Schuh) in Grad zur Sohle hin; die rechte folgt etwas spaeter und anders weit."""
    return [(t + (nach if s == 'r' else 0.0), arme(s, hand_beugt=b, hand_woelbt=w * (1.12 if s == 'r' and len(wer) > 1 else 1.0)))
            for t, b, w in folge for s in wer]


# =============================================================================
# Figur stellen
# =============================================================================

BOGEN = (0.020, -0.055)         # y in der Ruhehaltung: von hier (Fuss) bis dort (Mittelfuss) geht das Gewicht ueber
BOGEN_GELENK = (-0.022, 0.050)  # y, z des neuen Gelenks
KNOECHEL = (0.055, 0.150)       # z in der Ruhehaltung: von hier bis dort geht die Haut des Fusses ins Schienbein ueber (vorher erst bei 0,2)


def mittelfuss(sk, koerper):
    """Setzt zwischen Fuss und Ballen einen Knochen arch.L/.R ein und gibt ihm den vorderen Teil der Gewichte des Fusses.
    Nur im Menuemodell; steht er still, verformt sich der Schuh wie vorher."""
    if 'arch.L' in sk.data.bones:
        return
    sk.hide_viewport = False
    sk.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    sk.select_set(True)
    bpy.context.view_layer.objects.active = sk
    bpy.ops.object.mode_set(mode='EDIT')
    for e in ('.L', '.R'):
        fuss, zeh = sk.data.edit_bones['foot' + e], sk.data.edit_bones['toe' + e]
        b = sk.data.edit_bones.new('arch' + e)
        b.head, b.tail = (zeh.head.x, *BOGEN_GELENK), zeh.head
        b.roll = 0.0
        zeh.use_connect = fuss.use_connect = False          # gekoppelte Knochen lassen sich nicht verschieben (fuss_schub)
        b.parent, zeh.parent = fuss, b
    bpy.ops.object.mode_set(mode='OBJECT')
    for e in ('.L', '.R'):
        fuss, bogen = koerper.vertex_groups['foot' + e], koerper.vertex_groups.new(name='arch' + e)
        schien = koerper.vertex_groups['shin' + e]
        for v in koerper.data.vertices:
            g = next((g.weight for g in v.groups if g.group == fuss.index), 0.0)
            alt = next((g.weight for g in v.groups if g.group == schien.index), 0.0)
            u = min(1.0, max(0.0, (v.co.z - KNOECHEL[0]) / (KNOECHEL[1] - KNOECHEL[0])))
            neu = max(alt, (alt + g) * u * u * (3 - 2 * u))
            if g > 0.0 and neu > alt:
                schien.add([v.index], neu, 'REPLACE')
                g = g + alt - neu
                fuss.add([v.index], g, 'REPLACE')
            u = min(1.0, max(0.0, (BOGEN[0] - v.co.y) / (BOGEN[0] - BOGEN[1])))
            u = u * u * (3 - 2 * u)
            if g * u > 0.0:
                bogen.add([v.index], g * u, 'REPLACE')
                fuss.add([v.index], g * (1 - u), 'REPLACE')


SCHUB = 0.032                   # so weit (m) gleitet der ganz gestreckte Fuss im Knoechel nach vorn


def fuss_schub(rel):
    """Versatz des Fusses gegen das Schienbein (Ruhehaltung) bei der Drehung `rel` zwischen beiden. Der Knoechel sitzt im
    Modell weit hinten; ohne den Schub springt der Spann beim Strecken hinter die Linie des Schienbeins zurueck."""
    vorn = rel @ V((0.0, -1.0, 0.0))
    grad = math.degrees(math.atan2(-vorn.z, -vorn.y))                       # + = Spitze nach unten
    u = min(1.0, max(0.0, grad / 60.0))
    return V((0.0, -SCHUB * u * u * (3 - 2 * u), 0.0))


def fuesse_schieben(fig, p):
    """Figur.nach: setzt den Schub in jeder Haltung, auch in idle und gesture."""
    for e in ('.L', '.R'):
        n = 'foot' + e
        rel = fig.G(p, 'shin' + e, p.ort).inverted() @ fig.G(p, n, p.ort)
        fig.sk.pose.bones[n].location = fig.ruhe[n].inverted() @ fuss_schub(rel)
    FG.stellen(fig, p, fuss_schub)          # Hilfsknochen an Knoechel und Huefte


KNICK = 32.0                    # entspannte Streckung im Sprunggelenk (Grad)
MITTELFUSS = 6.0
BALLEN = 4.0


def neigung(g):
    """Neigung (Grad, + = Spitze nach unten) eines Knochens mit der Drehung g in der Welt."""
    v = g @ V((0.0, -1.0, 0.0))
    return math.degrees(math.atan2(-v.z, -v.y))


def fuesse_woelben(fig, p, phase=0.0, amplitude=1.0, hub=0.0):
    """Beim Aufsteigen haengen die Fuesse leicht nach. Der Vorfuss folgt dem
    Knoechel mit kleinerer Amplitude. phase zaehlt ganze Schwebezyklen."""
    for e, delay, staerke in (('.L', 0.13, 1.0), ('.R', 0.23, 0.84)):
        w = math.tau * phase - delay
        schien = neigung(fig.G(p, 'shin' + e))
        knick = KNICK - 0.5 * max(0.0, schien)
        winkel = schien + knick + staerke * (2.6 * amplitude * math.cos(w) + hub)
        p.W['foot' + e] = B.q([(X, winkel)])
        winkel += MITTELFUSS + staerke * 0.7 * amplitude * math.cos(w - 0.12)
        p.W['arch' + e] = B.q([(X, winkel)])
        winkel += BALLEN + staerke * 0.5 * amplitude * math.cos(w - 0.24)
        p.W['toe' + e] = B.q([(X, winkel)])
    return p


HAND2 = (0.680, 0.732)          # x in der Ruhehaltung (T-Pose): von hier bis dort geht das Gewicht der Hand auf das erste Gelenk im Schuh ueber
HAND3 = (0.732, 0.786)          # und von hier bis dort auf das zweite; Ferse und Armband bleiben bei der Hand
HAND_GELENK = ((0.705, 1.348), (0.757, 1.374))      # x, z der beiden Gelenke, in der Mitte des Schuhs


def handgelenke(sk, koerper):
    """Setzt in jeden Hand-Schuh zwei Knochen (hand2, hand3 .L/.R), damit er sich im Bogen biegt. Nur im Menuemodell; stehen sie still,
    verformt sich der Schuh wie vorher."""
    if 'hand2.L' in sk.data.bones:
        return
    sk.hide_viewport = False
    sk.hide_set(False)
    bpy.ops.object.select_all(action='DESELECT')
    sk.select_set(True)
    bpy.context.view_layer.objects.active = sk
    bpy.ops.object.mode_set(mode='EDIT')
    for s, e in ((1, '.L'), (-1, '.R')):
        hand = sk.data.edit_bones['hand' + e]
        orte = [V((s * x, hand.head.y, z)) for x, z in HAND_GELENK] + [V((s * 0.812, hand.head.y, 1.392))]
        eltern = hand
        for i, n in enumerate(('hand2', 'hand3')):
            b = sk.data.edit_bones.new(n + e)
            b.head, b.tail = orte[i], orte[i + 1]
            b.roll = 0.0
            b.parent = eltern
            eltern = b
    bpy.ops.object.mode_set(mode='OBJECT')
    for e in ('.L', '.R'):
        hand = koerper.vertex_groups['hand' + e]
        zwei, drei = (koerper.vertex_groups.new(name=n + e) for n in ('hand2', 'hand3'))
        for v in koerper.data.vertices:
            g = next((g.weight for g in v.groups if g.group == hand.index), 0.0)
            u, w = (B_weich((abs(v.co.x) - a) / (b - a)) for a, b in (HAND2, HAND3))
            if g * u > 0.0:
                hand.add([v.index], g * (1 - u), 'REPLACE')
                zwei.add([v.index], g * u * (1 - w), 'REPLACE')
                if w > 0.0:
                    drei.add([v.index], g * u * w, 'REPLACE')


def hand_stellen(p, s, beugt=0.0, zwei=0.0, drei=0.0, seit=0.0, seit_schuh=0.0):
    """Dreht Handgelenk (beugt) und die beiden Gelenke im Schuh (zwei, drei) zur Sohle hin, seit nach vorn (T-Pose); Grad, kommt zu
    dem dazu, was schon in der Haltung steht. In der Bauhaltung zeigt der Schuh 22 Grad nach oben: bei beugt 20 liegt er in der
    Linie des Unterarms, ueberstreckt wirkt er unter etwa -5."""
    e = '.L' if s > 0 else '.R'
    for n, w, q in (('hand', beugt, seit), ('hand2', zwei, 0.5 * seit_schuh), ('hand3', drei, 0.5 * seit_schuh)):
        p.L[n + e] = p.L.get(n + e, Quaternion()) @ B.q([(B.Y, s * w), (Z, -s * q)])
    return p


def _hand_weg(fig, p, s):
    """Ort der Hand gegen das Becken und die Richtungen Handruecken und Rueckseite, alles im Becken (die Pirouette zaehlt nicht mit)."""
    e = '.L' if s > 0 else '.R'
    kette = ('hips', 'spine', 'chest', 'upper_chest', 'shoulder' + e, 'upper_arm' + e, 'forearm' + e, 'hand' + e)
    kopf = {n: fig.sk.data.bones[n].head_local for n in kette}
    becken = fig.G(p, 'hips').inverted()
    g = Quaternion()
    ort = V()
    for a, b in zip(kette, kette[1:]):
        ort += g @ (kopf[b] - kopf[a])
        g = becken @ fig.G(p, b)
    ort += g @ V((s * 0.10, 0.0, 0.0))
    return ort, g @ V((0.0, 0.0, 1.0)), g @ V((0.0, 1.0, 0.0))


NACHLAUF = (0.05, 0.12, 0.20)   # so viel spaeter (s) als der Unterarm folgen Handgelenk, Schuhmitte und Schuhspitze
_weg = {}                       # je Clip die Geschwindigkeit der Haende: _tempo()


def _tempo(fn, fig, dauer):
    """Geschwindigkeit (m/s) beider Haende quer zur Sohle und zur Seite ueber den ganzen Clip, geglaettet."""
    if _weg.get(fn, (None,))[0] is not fig:
        n = int(round(dauer * 24))
        zeit = np.linspace(0.0, dauer, n + 1)
        lagen = [fn(fig, float(t), dauer) for t in zeit]
        kern = np.exp(-0.5 * (np.arange(-6, 7) / 2.2) ** 2)
        kern /= kern.sum()
        aus = {}
        for s in (1, -1):
            wege = [[np.array(v) for v in _hand_weg(fig, p, s)] for p in lagen]
            ort, hoch, hinten = (np.array([w[i] for w in wege]) for i in range(3))
            v = np.gradient(ort, zeit, axis=0)
            for name, achse in (('hoch', hoch), ('seit', hinten)):
                w = np.pad((v * achse).sum(axis=1), 6)
                aus[s, name] = np.convolve(w, kern, 'valid')
        _weg[fn] = (fig, zeit, aus)
    return _weg[fn][1:]


def mit_haenden(fn):
    """Clip, dessen Haende dem Arm folgen: hebt sich die Hand, haengen Handgelenk, Schuhmitte und Spitze nacheinander nach und
    richten sich auf, sobald der Arm langsamer wird; senkt sie sich, umgekehrt."""
    @functools.wraps(fn)
    def clip(fig, t, dauer):
        p = fn(fig, t, dauer)
        zeit, tempo = _tempo(fn, fig, dauer)
        for s in (1, -1):
            halt = huelle(t, 0.0, 0.5, dauer - 0.6, dauer) * (1.0 - getattr(p, 'anliegend', {}).get(s, 0.0))
            w = [float(np.interp(t - z, zeit, tempo[s, 'hoch'])) for z in NACHLAUF]
            w = [x if x > 0.0 else 0.5 * x for x in w]          # zum Handruecken hin nur halb so weit, sonst wirkt sie ueberstreckt
            q = [float(np.interp(t - z, zeit, tempo[s, 'seit'])) for z in NACHLAUF]
            hand_stellen(p, s, *(halt * g * math.tanh(k * x / g) for x, k, g in zip(w, (11.0, 13.0, 16.0), (10.0, 14.0, 16.0))),
                         seit=halt * 5.0 * math.tanh(q[0]), seit_schuh=halt * 9.0 * math.tanh(q[2]))
        return p
    return clip


def ruhehand(fig, p, u, links=0.0, rechts=0.0):
    """Haende in der Ruhe: sie atmen einmal je Teil mit, Handgelenk zuerst, die Spitze zuletzt, rechts etwas spaeter und anders als
    links. links / rechts 0 .. 1: diese Hand oeffnet sich dabei weich. u = 0 und u = 1 ist die Ruhehaltung."""
    w = 2 * math.pi * u
    for s, a, spaet, auf in ((1, 'al_', 0.9, links), (-1, 'ar_', 1.7, rechts)):
        def atem(weite, nach):
            return weite * (math.sin(w - spaet - nach) + math.sin(spaet + nach))        # 0 bei u = 0
        b, h = RUHE[a + 'hand_beugt'], RUHE[a + 'hand_woelbt']
        hand_stellen(p, s, b + atem(4.0, 0.0) - 11.0 * auf, 0.5 * h + atem(5.0, 0.5) - 15.0 * auf, 0.5 * h + atem(6.0, 1.0) - 19.0 * auf)
    return p


def _mitte(k, a):
    """Neigung des Mittelfusses: halb zwischen Fuss und Zehen, wenn diese steiler stehen; sonst starr am Fuss."""
    return k.get(a + 'mitte', k[a + 'fuss'] + 0.5 * min(0.0, k[a + 'zeh'] - k[a + 'fuss']))


def _messen(fig):
    """Schuhe (Punkte mit Anteil des Ballens, Spitze) und die Ruhepose als Stellgroessen."""
    if _mass.get('fig') is fig:
        return _mass
    knochen = fig.sk.data.bones
    gruppen = {g.index: g.name for g in fig.koerper.vertex_groups}
    for s, e in ((1, '.L'), (-1, '.R')):
        ort, bogen, ballen = [], [], []
        for v in fig.koerper.data.vertices:
            w = {gruppen[g.group]: g.weight for g in v.groups}
            fuss, mitte, zeh = (w.get(n + e, 0.0) for n in ('foot', 'arch', 'toe'))
            if fuss + mitte + zeh > 0.95:
                ort.append(tuple(v.co))
                bogen.append(mitte / (fuss + mitte + zeh))
                ballen.append(zeh / (fuss + mitte + zeh))
        ort, bogen, ballen = np.array(ort), np.array(bogen), np.array(ballen)
        k, b = knochen['foot' + e].head_local.copy(), knochen['toe' + e].head_local.copy()
        vorn = ort[ort[:, 1].argmin()]
        _mass[s] = dict(ort=ort, bogen=bogen, ballen=ballen, k=k, m=knochen['arch' + e].head_local.copy(), b=b, spitze=V((b.x, float(vorn[1]), float(ort[:, 2].min()))))
    ruhe = P(fee_idle(fig, 0.0, IDLE))
    ruhe.passen = False
    fig.setzen(ruhe)
    hips = fig.sk.pose.bones['hips']
    ruhe.ort = fig.ruhe['hips'] @ hips.location
    ruhe.boden = False
    k = dict(RUHE, x=ruhe.ort.x, y=ruhe.ort.y, z=ruhe.ort.z - F.SCHWEBE, flug=F.SCHWEBE)
    for s, a, e in ((1, 'l_', '.L'), (-1, 'r_', '.R')):
        k[a + 'fuss'], k[a + 'zeh'] = -neigung(ruhe.W['foot' + e]), -neigung(ruhe.W['toe' + e])
        rel, tief = _schuh(_mass, s, k[a + 'fuss'], _mitte(k, a), k[a + 'zeh'], 0.0)
        knoechel = fig.sk.pose.bones['foot' + e].matrix.translation
        spitze = knoechel + rel
        k[a + 'vor'] = _mass[s]['spitze'].y - spitze.y
        k[a + 'seit'] = s * (spitze.x - _mass[s]['spitze'].x)
        k[a + 'hoch'] = knoechel.z + tief - F.SCHWEBE
    _mass.update(fig=fig, ruhe=ruhe, k=k)
    return _mass


def fussdrehung(s, neigt, aus, kipp):
    """Drehung eines Fussteils in der Welt: neigt sich um `neigt`, kippt um `kipp` auf die Aussenkante (90 = die Sohle zeigt zum
    anderen Fuss) und dreht sich um `aus` nach aussen."""
    return B.q([(X, -neigt), (B.Y, s * kipp), (Z, aus * s)])


def _schuh(m, s, fuss, mitte, zeh, aus, kipp=0.0):
    """Lage der Schuhspitze und des tiefsten Punkts gegen den Knoechel."""
    g = m[s]
    rf, rm, rz = (fussdrehung(s, w, aus, kipp) for w in (fuss, mitte, zeh))
    vorn = rf @ (g['m'] - g['k'])
    arm = vorn + rm @ (g['b'] - g['m'])
    mf, mm, mz = (np.array(r.to_matrix()) for r in (rf, rm, rz))
    zf = (g['ort'] - np.array(g['k'])) @ mf[2]
    zm = (g['ort'] - np.array(g['m'])) @ mm[2] + vorn.z
    zz = (g['ort'] - np.array(g['b'])) @ mz[2] + arm.z
    tief = float((zf * (1 - g['bogen'] - g['ballen']) + zm * g['bogen'] + zz * g['ballen']).min())
    return arm + rz @ (g['spitze'] - g['b']), tief


def _gestell(achse, vorn):
    """Drehung, deren y die Achse und deren z moeglichst `vorn` ist."""
    a = achse.normalized()
    v = (vorn - a * vorn.dot(a)).normalized()
    m = np.array([a.cross(v), a, v]).T
    from mathutils import Matrix
    return Matrix(m.tolist()).to_quaternion()


def _bein(fig, s, d, gh, knie):
    """Ober- und Unterschenkel (Drehung in der Welt) von der Huefte ueber den Weg d zum Knoechel, das Knie um `knie` Grad nach aussen."""
    weite = min(d.length, fig.l1 + fig.l2 - 1e-5)
    n = d.normalized()
    w = math.radians(knie)
    pol = gh @ V((math.sin(w) * s, -math.cos(w), 0.0))
    pol = (pol - n * pol.dot(n)).normalized()
    ca = (fig.l1 ** 2 + weite ** 2 - fig.l2 ** 2) / (2 * fig.l1 * weite)
    ober = n * ca + pol * math.sqrt(max(0.0, 1.0 - ca * ca))
    unter = (n * weite - ober * fig.l1).normalized()
    vorn = V((0.0, -1.0, 0.0))
    return (_gestell(ober, pol) @ _gestell(fig.a0[s], vorn).inverted(), _gestell(unter, pol) @ _gestell(fig.b0[s], vorn).inverted())


def _gerade(fuss, schien, u):
    """Drehung (Welt), die den Fuss zum Anteil u in die Ebene des Schienbeins dreht: gestreckt bleibt er, seitlich verdreht nicht mehr."""
    rel = schien.inverted() @ fuss
    vorn = rel @ V((0.0, -1.0, 0.0))
    grad = math.degrees(math.atan2(-vorn.z, -vorn.y))
    if grad > 48.0:                                             # weiter als 60 streckt sich kein Fuss, den Rest macht der Bogen
        grad = 48.0 + 12.0 * math.tanh((grad - 48.0) / 12.0)
    ziel = schien @ B.q([(X, grad)])
    return Quaternion().slerp(ziel @ fuss.inverted(), u)


def stellen(k):
    """Haltung aus Stellgroessen."""
    m = _mass
    fig = m['fig']
    p = P(pose(
        rumpf(vor=k['vor'], dreh=k['dreh'], seit=k['seit'], becken_dreh=k['becken_dreh'], becken_vor=k['becken_vor'],
              becken_seit=k['becken_seit'], kopf_dreh=0.6 * k['kopf_dreh'], kopf_nick=k['kopf_nick'], kopf_seit=k['kopf_seit']),
        {'neck': [(Z, 0.4 * k['kopf_dreh'])]},
        F.arm(1, **{n: k['al_' + n] for n in ARM}), F.arm(-1, **{n: k['ar_' + n] for n in ARM}),
        F.schlag(k['schlag'], mitte=k['fl_mitte'], weite=k['fl_weite'], hub=k['fl_hub'])))
    for s, e, a in ((1, '.L', 'al_'), (-1, '.R', 'ar_')):       # ueber der Waagerechten hebt sich die Schulter mit
        p.L['shoulder' + e] = B.q([(B.Y, -s * 0.22 * max(0.0, k[a + 'ab'] - 80.0))])
    for s, a in ((1, 'al_'), (-1, 'ar_')):
        hand_stellen(p, s, k[a + 'hand_beugt'], 0.5 * k[a + 'hand_woelbt'], 0.5 * k[a + 'hand_woelbt'], seit_schuh=k[a + 'hand_seit'])
    gh = p.L['hips']
    ort = V((k['x'], k['y'], k['z']))
    lang = (fig.l1 + fig.l2) * 0.9985
    knoechel, gelenk, bein, frei = {}, {}, {}, {}
    for s, a in ((1, 'l_'), (-1, 'r_')):
        rel, tief = _schuh(m, s, k[a + 'fuss'], _mitte(k, a), k[a + 'zeh'], k[a + 'aus'], k[a + 'kipp'])
        sp = m[s]['spitze'] + V((s * k[a + 'seit'], -k[a + 'vor'], 0.0))
        knoechel[s] = V((sp.x - rel.x, sp.y - rel.y, k[a + 'hoch'] - tief))
        gelenk[s] = fig.h0 + gh @ (fig.J0[s] - fig.h0)
        heb, weg = math.radians(k[a + 'heb']), math.radians(k[a + 'weg'])
        frei[s] = (k[a + 'frei'], lang * V((s * math.sin(heb) * math.sin(weg), math.sin(heb) * math.cos(weg), -math.cos(heb))))
    folgt = {s: max(k[a + 'frei'], k[a + 'folgt']) for s, a in ((1, 'l_'), (-1, 'r_'))}
    schub = {1: V(), -1: V()}
    hoch = ort.z

    def weg_zum_knoechel(s):
        d = knoechel[s] - schub[s] - gelenk[s] - ort
        return d.lerp(frei[s][1], frei[s][0]) if frei[s][0] > 0.0 else d
    for _ in range(4):                      # der Schub des Fusses haengt vom Schienbein ab und umgekehrt
        ort.z = hoch
        for s in (1, -1):
            d = weg_zum_knoechel(s)
            zuviel = -d.z - math.sqrt(max(0.0, lang * lang - d.x * d.x - d.y * d.y))
            ort.z -= (1.0 - frei[s][0]) * 0.004 * math.log1p(math.exp(min(60.0, zuviel / 0.004)))     # weich, damit das Knie nicht einrastet; das
            # Bein in der Luft zieht nicht
        for s, a in ((1, 'l_'), (-1, 'r_')):
            bein[s] = _bein(fig, s, weg_zum_knoechel(s), gh, k[a + 'knie'])
            fuss = fussdrehung(s, k[a + 'fuss'], k[a + 'aus'], k[a + 'kipp'])
            if folgt[s] > 0.0:              # das Bein in der Luft nimmt den Fuss mit, sonst steht er seitlich verdreht
                fuss = _gerade(fuss, bein[s][1], folgt[s]) @ fuss
            schub[s] = bein[s][1] @ fuss_schub(bein[s][1].inverted() @ fuss)
    for s, a, e in ((1, 'l_', '.L'), (-1, 'r_', '.R')):
        p.W['thigh' + e], p.W['shin' + e] = bein[s]
        teile = {n: fussdrehung(s, w, k[a + 'aus'], k[a + 'kipp']) for n, w in (('foot', k[a + 'fuss']), ('arch', _mitte(k, a)), ('toe', k[a + 'zeh']))}
        mit = _gerade(teile['foot'], bein[s][1], folgt[s]) if folgt[s] > 0.0 else Quaternion()
        for n, g in teile.items():
            p.W[n + e] = mit @ g
    # ganze Figur drehen, schieben, heben
    g = B.q([(Z, k['gier'])])
    c = V((k['achse_x'], k['achse_y'], 0.0))
    p.ort = g @ (fig.h0 + ort - c) + c - fig.h0 + V((k['px'], k['py'], k['flug']))
    p.L['hips'] = g @ gh
    for n in p.W:
        p.W[n] = g @ p.W[n]
    p.boden = p.passen = False
    return p


def abspielen(fig, t, dauer, keys, fluegel, zusatz=None):
    """Haltung des Clips zur Zeit t. fluegel: [(Zeit, Schlaege je Sekunde)]; zusatz(k): Feinheiten obendrauf."""
    m = _messen(fig)
    k = lesen(keys, t, dauer, m['k'])
    raster = np.linspace(0.0, dauer, int(dauer * 48) + 1)
    takt = [(0.0, SCHLAG)] + fluegel + [(dauer, SCHLAG)]
    f = np.array([fluss(takt, z) for z in raster])
    ph = np.concatenate([[0.0], np.cumsum((f[1:] + f[:-1]) / 2 * np.diff(raster))])
    ph *= round(ph[-1]) / ph[-1]                    # ganze Schlaege: am Ende stehen die Fluegel wie am Anfang
    k['schlag'] = F.RUHE_PH + float(np.interp(t, raster, ph))
    if zusatz:
        zusatz(k)
    voll = stellen(k)
    p = fig.mischen(m['ruhe'], voll, huelle(t, 0.0, 0.5, dauer - 0.5, dauer))
    for n in voll.L:
        if n.startswith('wing'):                    # die Fluegel schlagen auch beim Uebergang ins Idle durch
            p.L[n] = voll.L[n]
    p.boden = p.passen = False
    return p


ARM = ('ab', 'vor', 'dreh', 'beuge', 'udreh', 'hand_dreh', 'hand_kipp', 'hand_knick')
RUHE = dict(                    # Bild 1 des Idle; Ort und Fuesse traegt _messen() ein
    x=0.0, y=0.0, z=0.0, flug=0.0, px=0.0, py=0.0, gier=0.0, achse_x=0.0, achse_y=0.0,
    vor=-2.0, dreh=0.0, seit=0.0, becken_dreh=0.0, becken_vor=0.0, becken_seit=0.0, kopf_dreh=0.0, kopf_nick=-2.0, kopf_seit=0.0,
    l_vor=0.0, l_seit=0.0, l_hoch=0.0, l_fuss=-50.0, l_zeh=-50.0, l_aus=0.0, l_kipp=0.0, l_folgt=0.0, l_knie=4.0,
    r_vor=0.0, r_seit=0.0, r_hoch=0.0, r_fuss=-46.0, r_zeh=-46.0, r_aus=0.0, r_kipp=0.0, r_folgt=0.0, r_knie=4.0,
    al_ab=16.0, al_vor=6.0, al_dreh=34.0, al_beuge=18.0, al_udreh=0.0, al_hand_dreh=0.0, al_hand_kipp=0.0, al_hand_knick=-10.0,
    ar_ab=16.0 + 3 * math.sin(0.7), ar_vor=6.0 + 4 * math.sin(0.7), ar_dreh=34.0, ar_beuge=18.0 + 5 * math.sin(0.7), ar_udreh=0.0,
    ar_hand_dreh=0.0, ar_hand_kipp=0.0, ar_hand_knick=-10.0,
    al_hand_beugt=11.0, al_hand_woelbt=22.0, al_hand_seit=0.0, ar_hand_beugt=8.0, ar_hand_woelbt=27.0, ar_hand_seit=0.0,
    l_frei=0.0, l_heb=0.0, l_weg=0.0, r_frei=0.0, r_heb=0.0, r_weg=0.0,
    fl_mitte=40.0, fl_weite=22.0, fl_hub=0.0, schlag=F.RUHE_PH)
RUHE['ar_ab'], RUHE['ar_vor'], RUHE['ar_beuge'] = (c + a * -math.sin(-0.7) for c, a in ((16.0, 3), (6.0, 4), (18.0, 5)))

GRAD = 0.5235                   # so weit steht sie auf der Buehne vom Betrachter weggedreht (ShamanStage.TURN)


# =============================================================================
# Ruhe, Teil 2: betrachtet die Sohle ihres Hand-Schuhs, poliert sie am Anzug und nickt
# =============================================================================

RUHE_B = 32.0 / 3.0             # Dauer: 16 Fluegelschlaege
FELD = (0.17, 0.90, 1.32)       # Stueck des Rumpfs, an dem poliert wird: |x| bis, z von .. bis (Ruhehaltung)
_flaeche = {}


def _lage(fig, p, namen):
    """Drehung und Kopf der Knochen, gemessen vom Kopf des Beckens."""
    aus = {'hips': (fig.G(p, 'hips'), V())}

    def holen(n):
        if n not in aus and n in FG.NAMEN:
            e, g, o, _ = FG.lagen(fig, lambda m: fig.G(p, m), n[-2:], fuss_schub)[n]        # ohne die Streckung: hier unerheblich
            ge, oe = holen(e)
            aus[n] = (ge @ g, oe + ge @ (o - fig.sk.data.bones[e].head_local))
        if n not in aus:
            e = fig.eltern[n]
            g, o = holen(e)
            b = fig.sk.data.bones
            aus[n] = (fig.G(p, n), o + g @ (b[n].head_local - b[e].head_local))
        return aus[n]
    return {n: holen(n) for n in namen}


def _verformen(fig, p, teil):
    """Punkte eines vorbereiteten Teils (ort, gewicht je Knochen) in der Haltung p, gemessen vom Kopf des Beckens."""
    lage = _lage(fig, p, teil['knochen'])
    aus = np.zeros_like(teil['ort'])
    for i, n in enumerate(teil['knochen']):
        g, o = lage[n]
        aus += teil['gewicht'][:, i:i + 1] * ((teil['ort'] - np.array(fig.sk.data.bones[n].head_local)) @ np.array(g.to_matrix()).T + np.array(o))
    return aus


def _teil(fig, wahl):
    """Punkte und Dreiecke des Koerpers, deren Punkte alle in `wahl` liegen."""
    me = fig.koerper.data
    neu = {int(v): i for i, v in enumerate(np.flatnonzero(wahl))}
    me.calc_loop_triangles()
    dreiecke = [[neu[v] for v in d.vertices] for d in me.loop_triangles if all(v in neu for v in d.vertices)]
    gruppen = [g.name for g in fig.koerper.vertex_groups]
    knochen = sorted({gruppen[g.group] for v in neu for g in me.vertices[v].groups if g.weight > 0.0})
    gewicht = np.zeros((len(neu), len(knochen)))
    for v, i in neu.items():
        for g in me.vertices[v].groups:
            if g.weight > 0.0:
                gewicht[i, knochen.index(gruppen[g.group])] = g.weight
    return dict(ort=np.array([me.vertices[v].co for v in neu]), dreiecke=dreiecke, knochen=knochen, gewicht=gewicht / gewicht.sum(axis=1, keepdims=True))


def _flaechen(fig):
    """Rumpf (Feld) und rechter Hand-Schuh samt Sohle, einmal je Lauf."""
    if _flaeche.get('fig') is not fig:
        me = fig.koerper.data
        ort = np.array([v.co for v in me.vertices])
        namen = [g.name for g in fig.koerper.vertex_groups]
        arm = {i for i, n in enumerate(namen) if n.startswith(('shoulder', 'upper_arm', 'forearm', 'hand'))}
        frei = np.array([not any(g.group in arm and g.weight > 0.01 for g in v.groups) for v in me.vertices])
        schuh = np.zeros(len(ort), dtype=bool)
        sohle = np.zeros(len(ort), dtype=bool)
        for f in me.polygons:
            name = me.materials[f.material_index].name
            if name in ('fk_sohle', 'fk_rosa', 'fk_rand', 'Schuh_Sohle', 'Schuh_Latex', 'Schuh_Einfassung', 'Schuh_Schleife'):
                schuh[list(f.vertices)] = True
            if name in ('fk_sohle', 'Schuh_Sohle'):
                sohle[list(f.vertices)] = True
        rechts = ort[:, 0] < -0.60
        rumpf_ = _teil(fig, frei & (np.abs(ort[:, 0]) < FELD[0]) & (ort[:, 2] > FELD[1]) & (ort[:, 2] < FELD[2]))
        hand_ = _teil(fig, schuh & rechts)
        o = hand_['ort']
        hand_['sohle'] = sohle[schuh & rechts] & (o[:, 2] < 1.322 + 0.47 * (-o[:, 0] - 0.66)) & (o[:, 0] > -0.795) & (o[:, 0] < -0.665)
        from mathutils.bvhtree import BVHTree
        _flaeche.update(fig=fig, rumpf=rumpf_, hand=hand_, BVH=BVHTree, ruhe=BVHTree.FromPolygons(rumpf_['ort'].tolist(), rumpf_['dreiecke'], all_triangles=True))
    return _flaeche


def _rahmen(u, n):
    """Drehung der Bauhaltung (rechte Hand: zeigt nach -x, Sohle nach unten) auf Richtung u und Sohlenseite n."""
    u = u.normalized()
    n = (n - u * n.dot(u)).normalized()
    return _gestell(u, n) @ _gestell(V((-1.0, 0.0, 0.0)), V((0.0, 0.0, -1.0))).inverted()


def rechter_arm(fig, p, gelenk, hand_g, pol):
    """Stellt den rechten Arm: Handgelenk nach `gelenk` (vom Kopf des Beckens), Hand mit der Drehung hand_g, Ellbogen Richtung pol.
    Der Unterarm dreht sich mit der Sohle, das Handgelenk knickt nur, soweit noetig. Liefert dessen Winkel und die Beugung (+ = zur Sohle hin)."""
    knochen = fig.sk.data.bones
    schulter = _lage(fig, p, ['upper_arm.R'])['upper_arm.R'][1]
    l1 = (knochen['forearm.R'].head_local - knochen['upper_arm.R'].head_local).length
    l2 = (knochen['hand.R'].head_local - knochen['forearm.R'].head_local).length
    d = gelenk - schulter
    weite = min(max(d.length, 0.08), l1 + l2 - 0.002)
    n = d.normalized()
    pol = (pol - n * pol.dot(n)).normalized()
    ca = (l1 * l1 + weite * weite - l2 * l2) / (2 * l1 * weite)
    ober = n * ca + pol * math.sqrt(max(0.0, 1.0 - ca * ca))
    unter = (n * weite - ober * l1).normalized()
    ruhe, vorn = V((-1.0, 0.0, 0.0)), V((0.0, -1.0, 0.0))
    go = _gestell(ober, unter) @ _gestell(ruhe, vorn).inverted()          # der Ellbogen beugt zum Unterarm hin
    gu = _rahmen(unter, hand_g @ V((0.0, 0.0, -1.0)))
    p.L['upper_arm.R'] = fig.G(p, 'shoulder.R').inverted() @ go
    p.L['forearm.R'] = go.inverted() @ gu
    p.L['hand.R'] = gu.inverted() @ hand_g
    d = hand_g @ ruhe
    return math.degrees(unter.angle(d)), math.degrees(math.asin(d.dot(gu @ V((0.0, 0.0, -1.0)))))


def polierhand(fig, p, wohin, zeigt, zwei, drei, kipp, heben, pol, druck=0.0015):
    """Legt die Sohle der Rechten flach an den Rumpf: Mitte ueber den Punkt (x, z) `wohin` der Ruhehaltung, Spitze Richtung `zeigt`,
    `heben` m davor. kipp: um (laengs, quer) Grad gegen die Flaeche geneigt; zwei, drei: Biegung im Schuh. Die Haut des Rumpfs wird mitgerechnet; angehoben wird, bis kein Punkt des Schuhs tiefer als `druck` (m) liegt."""
    f = _flaechen(fig)
    hand_stellen(p, -1, 0.0, zwei, drei)
    p.L['hand.R'] = Quaternion()
    # Sohle im Rahmen der Hand
    gh, oh = _lage(fig, p, ['hand.R'])['hand.R']
    schuh = (_verformen(fig, p, f['hand']) - np.array(oh)) @ np.array(gh.to_matrix())
    sohle = schuh[f['hand']['sohle']]
    mitte = sohle.mean(axis=0)
    _, _, achsen = np.linalg.svd(sohle - mitte, full_matrices=False)
    lang, quer = V(achsen[0]), V(achsen[2])
    lang = lang if lang.x < 0.0 else -lang
    quer = quer if quer.z < 0.0 else -quer
    # Stelle am Rumpf
    haut = _verformen(fig, p, f['rumpf'])
    baum = f['BVH'].FromPolygons(haut.tolist(), f['rumpf']['dreiecke'], all_triangles=True)
    ort, _, i, _ = f['ruhe'].ray_cast(V((wohin[0], -0.5, wohin[1])), V((0.0, 1.0, 0.0)))
    from mathutils.interpolate import poly_3d_calc
    ecken = f['rumpf']['dreiecke'][i]
    anteil = poly_3d_calc([V(f['rumpf']['ort'][e]) for e in ecken], ort)
    ziel = sum((V(haut[e]) * w for e, w in zip(ecken, anteil)), V())
    feld = []                                   # Ebene durch den Rumpf rundherum: glatter als die Normalen der Flaechen
    for a in np.linspace(-0.055, 0.055, 7):
        a = max(a, -0.088 - wohin[0])           # weiter aussen geht der Strahl am Rumpf vorbei, dann springt die Ebene
        for b in np.linspace(-0.035, 0.035, 5):
            o, _, _, _ = f['ruhe'].ray_cast(V((wohin[0] + a, -0.5, wohin[1] + b)), V((0.0, 1.0, 0.0)))
            if o is not None:
                feld.append((a, b, o.y))
    feld = np.array(feld)
    ebene = np.linalg.lstsq(np.c_[feld[:, :2], np.ones(len(feld))], feld[:, 2], rcond=None)[0]
    normale = V((ebene[0], -1.0, ebene[1]))
    g, _ = _lage(fig, p, ['spine'])['spine']
    normale = (g @ normale).normalized()
    richtung = V(zeigt) - normale * V(zeigt).dot(normale)
    hand_g = _gestell(richtung, -normale) @ B.q([(B.Y, kipp[0]), (X, kipp[1])]) @ _gestell(lang, quer).inverted()
    m = np.array(hand_g.to_matrix())
    lage = (schuh - mitte) @ m.T + np.array(ziel)
    weg = -0.05                                 # so weit heraus, dass kein Punkt tiefer als `druck` liegt, gemessen laengs der Normale
    for q in lage:
        q = V(q)
        nah, _, _, _ = baum.ray_cast(q + normale * 0.15, -normale, 0.22)
        if nah is not None:
            weg = max(weg, (nah - q).dot(normale))
    weg -= druck
    p.kontakt = dict(weg=weg)
    gelenk = ziel + normale * (weg + heben) - hand_g @ V(mitte)
    p.kontakt['knick'] = rechter_arm(fig, p, gelenk, hand_g, pol)
    if heben < 0.03:
        ab = []
        for q in lage[f['hand']['sohle']]:
            q = V(q) + normale * (weg + heben)
            nah, n, _, _ = baum.find_nearest(q, 0.08)
            ab.append((q - nah).dot(n) if nah is not None else 0.08)
        p.kontakt['abstand'] = ab
    return p


def betrachten(fig, p, gelenk, zeigt, sohle, zwei, drei, dreh=0.0, pol=V((-0.55, 0.25, -1.0))):
    """Hebt die rechte Hand vors Gesicht: Handgelenk bei `gelenk`, Spitze Richtung `zeigt`, Sohle Richtung `sohle` (alles gegen den
    Brustkorb), um dreh Grad um die eigene Laengsachse gedreht."""
    g, o = _lage(fig, p, ['upper_chest'])['upper_chest']
    kopf = fig.sk.data.bones['upper_chest'].head_local
    for n, w in (('hand2.R', zwei), ('hand3.R', drei)):
        p.L[n] = B.q([(B.Y, -w)])
    hand_g = g @ B.q([(zeigt, dreh)]) @ _rahmen(V(zeigt), V(sohle))
    p.knick = rechter_arm(fig, p, o + g @ (V(gelenk) - kopf), hand_g, g @ pol)
    return p


STRICHE, STRICH_AB, STRICH = 3, 4.20, 0.68      # so oft streicht sie hin und her, ab dieser Zeit, so lange je Strich (s)
KOPF_B = [(0.5, 0, 0, 0), (1.7, -4, 24, 0), (2.25, -5, 26, -14), (2.95, 0, 27, 13), (3.4, -2, 25, 2), (4.2, -8, 33, -4), (6.2, -8, 34, -7),
          (7.05, -3, 24, 0), (7.6, -4, 27, 15), (8.1, -3, 15, 3), (8.42, -3, 27, 0), (8.80, -2, 5, 0), (10.2, 0, 0, 0)]   # nickt einmal kurz (Nutzervorgabe 2026-12-24)


# Hand am Anzug: (Mitte, Weg bis zum Ende des Strichs), gesucht mit kleinstem Abstand der Sohle und Handgelenk unter 25 Grad
POLIEREN = dict(x=(-0.020, 0.030), z=(1.103, 0.0), zeigt=(-0.13, 0.17), zwei=(17.4, 8.2), drei=(9.6, -5.5), laengs=(0.5, 0.4),
                quer=(0.0, 0.0), pol_x=(-0.48, 0.08), pol_y=(0.17, -0.02), pol_z=(0.15, 0.04))


def _fee_polieren(fig, t, dauer):
    takt = t / IDLE + (2.0 - dauer / IDLE) * huelle(t, 0.0, dauer, dauer + 1, dauer + 2)    # Pendeln: Anfang und Ende im Tempo von idle, zwei volle Zuege
    w = 2 * math.pi * takt
    ende = STRICH_AB + STRICHE * STRICH
    streicht = huelle(t, STRICH_AB - 0.1, STRICH_AB + 0.1, ende - 0.1, ende + 0.1)
    strich = 2 * math.pi * min(STRICHE, max(0.0, (t - STRICH_AB) / STRICH))
    zug = -math.cos(strich)                                                     # -1 .. 1 am Anzug entlang
    dreh, nick, neig = (fluss([(0.0, 0.0)] + [(k[0], k[i]) for k in KOPF_B] + [(dauer, 0.0)], t) for i in (1, 2, 3))
    lehnt = fluss([(0.0, 0.0), (0.5, 0.0), (1.9, 5.0), (3.0, 6.0), (4.2, 9.0), (6.2, 9.0), (7.2, 4.0), (8.1, 2.5), (8.45, 3.5), (8.85, 1.0), (9.45, 0.0), (dauer, 0.0)], t)
    p = F.schwebe(takt % 1.0)
    p.update(F.schlag(SCHLAG * t + F.RUHE_PH))
    p['hoch'] += 0.005 * math.sin(2 * math.pi * SCHLAG * t) + 0.007 * streicht * math.sin(strich - 0.9) - 0.0016 * lehnt
    p.update(rumpf(vor=-2 + 1.5 * math.sin(w) + lehnt, dreh=0.4 * dreh + 2.6 * streicht * math.sin(strich - 1.1), seit=-1.8 * streicht * math.cos(strich - 0.6) + 0.12 * neig,
                   becken_dreh=-1.4 * streicht * math.sin(strich - 1.1),
                   kopf_dreh=dreh, kopf_seit=neig + 1.5 * streicht * math.sin(strich), kopf_nick=-2 + 2 * math.sin(w) + 0.72 * nick))
    p['neck'] = [(X, 0.28 * nick)]
    p = ruhehand(fig, P(p), takt, links=0.8 * huelle(t, 4.0, 5.3, 5.8, 7.6))
    glieder = [n + '.R' for n in ('upper_arm', 'forearm', 'hand', 'hand2', 'hand3')]
    lage = {n: p.L.get(n, Quaternion()) for n in glieder}

    def dazu(u):
        for n in glieder:
            lage[n] = lage[n].slerp(p.L[n], u)
            p.L[n] = lage[n].copy()
    schaut = huelle(t, 0.45, 1.75, 9.05, 10.35)
    if schaut > 0.0:
        wendet = fluss([(0.0, 0.0), (1.7, -10.0), (2.35, 28.0), (3.05, -20.0), (3.6, 0.0), (6.8, 14.0), (7.55, -22.0), (8.15, 6.0), (dauer, 0.0)], t)
        biegt = fluss([(0.0, 20.0), (1.6, 22.0), (2.3, 4.0), (3.0, 16.0), (6.7, 22.0), (7.45, 2.0), (8.15, 10.0), (8.7, 20.0), (dauer, 24.0)], t)
        nah = fluss([(0.0, 0.0), (1.8, 0.0), (2.9, 0.035), (7.0, 0.0), (7.7, 0.04), (8.3, 0.0), (dauer, 0.0)], t)
        betrachten(fig, p, (-0.050, -0.300 + nah, 1.335), (0.20, -0.17, 1.0), (-0.10, 1.0, 0.18), 0.5 * biegt, 0.5 * biegt, dreh=wendet)
        dazu(schaut)
    legt = huelle(t, 3.30, 4.12, ende + 0.10, ende + 0.95)
    if legt > 0.0:
        heben = 0.10 * (1.0 - huelle(t, 3.72, STRICH_AB, ende, ende + 0.5))
        m = {n: a + b * zug for n, (a, b) in POLIEREN.items()}
        polierhand(fig, p, (m['x'], m['z']), (1.0, -0.2, m['zeigt']), m['zwei'], m['drei'], (m['laengs'], m['quer']), heben,
                   V((m['pol_x'], m['pol_y'], m['pol_z'])))
        dazu(legt)
        p.anliegend = {-1: huelle(t, 3.30, 3.8, ende + 0.4, ende + 0.95)}
    return fuesse_woelben(fig, p, takt)


def fee_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe (Wunsch des Nutzers 2026-12-24): hebt die rechte Hand vors Gesicht und sieht sich die Sohle an, poliert sie mit drei
    Strichen am Anzug, prueft sie noch einmal und nickt."""
    return mit_haenden(_fee_polieren)(fig, t, dauer)


# =============================================================================
# Winken
# =============================================================================

@mit_haenden
def fee_wave(fig, t, dauer):
    """Steigt auf, wendet sich dem Betrachter zu, winkt ihm mit der Rechten und wiegt sich dabei in der Luft; nickt und
    gleitet zurueck."""
    hin = -math.degrees(GRAD)
    winkt = arme('r', ab=78, vor=0, dreh=-88, beuge=88, hand_knick=0)
    keys = [
        (0.45, dict(flug=0.10, vor=3, kopf_nick=4, l_hoch=0.0)),
        (1.50, dict(gier=hin, flug=0.30, px=-0.05, py=-0.10, vor=5, becken_vor=6, kopf_nick=-7, kopf_seit=0, dreh=0)),
        (1.55, dict(l_vor=0.00, l_hoch=0.02, r_vor=-0.26, r_hoch=0.20, r_fuss=-72, r_zeh=-102, r_knie=14, l_fuss=-44, l_zeh=-72)),
        (1.00, arme('r', ab=44, dreh=-30, beuge=50, vor=0)),
        (1.70, winkt),
        (1.60, arme('l', ab=40, vor=0, dreh=0, beuge=20, hand_knick=-6)),
        (2.30, dict(kopf_seit=-9)),
        (4.60, dict(kopf_seit=-9, kopf_nick=-7)),
        (2.90, dict(px=0.07, flug=0.33)),
        (4.40, dict(px=-0.04, flug=0.30, gier=hin, vor=5, becken_vor=6)),
        (4.60, dict(l_vor=0.00, l_hoch=0.02, r_vor=-0.26, r_hoch=0.20, r_fuss=-72, r_zeh=-102, r_knie=14, l_fuss=-44, l_zeh=-72)),
        (4.70, winkt),
        (4.90, arme('l', ab=40, vor=0, dreh=0, beuge=20, hand_knick=-6)),
        (5.30, dict(kopf_nick=13, kopf_seit=0, gier=hin, vor=9)),            # nickt ihm zu
        (5.45, arme('r', ab=46, dreh=-26, beuge=46, vor=0)),
        (6.00, dict(kopf_nick=-3, flug=0.22)),
    ] + hand((0.95, 12, 30), (1.55, 2, 4), (4.55, 2, 6), (5.10, 13, 34), (5.75, 3, 8), (6.60, 12, 28), wer='r') + hand(
        (0.90, 13, 30), (1.65, 1, 0), (2.60, 8, 18), (3.50, 2, 4), (4.40, 9, 20), (5.25, 14, 34), (6.10, 4, 10), (6.80, 12, 26), wer='l')
    an = huelle(t, 1.55, 1.95, 4.35, 4.80)
    w = 2 * math.pi * (t - 1.75) / 0.62                                     # ein Hin und Her in 0,62 s

    def zusatz(k):
        k['ar_beuge'] += -4 * an + 16 * an * math.sin(w)
        k['ar_hand_kipp'] += 18 * an * math.sin(w - 0.8)                     # das Handgelenk kommt etwas nach,
        k['ar_hand_seit'] += 14 * an * math.sin(w - 1.5)                     # der Schuh noch etwas spaeter
        k['ar_hand_beugt'] += 5 * an * math.sin(w - 1.2)                     # und nickt dabei: die Hand zieht eine liegende Acht
        k['ar_hand_woelbt'] += an * (8 + 20 * math.sin(w - 2.0))
        k['ar_ab'] += 3 * an * math.sin(w + 0.4)
        k['seit'] += 2.2 * an * math.sin(w / 2)
        k['flug'] += 0.010 * huelle(t, 0.4, 1.2, dauer - 1.4, dauer - 0.4) * math.sin(2 * math.pi * k['schlag'])
    return abspielen(fig, t, dauer, keys, [(0.6, 2.2), (1.6, 1.7), (4.8, 1.5), (6.4, 1.5)], zusatz)


# =============================================================================
# Landen und Abheben (Bausteine der beiden Clips am Boden)
# =============================================================================

def landen(t0, tief=-0.055, stand=None):
    """Setzt bei t0 mit den Spitzen auf, rollt ueber den Ballen ab und faengt sich in einem kleinen Plie."""
    stand = stand or {}
    luft = {n: x for n, x in stand.items() if n[2:] in ('vor', 'seit', 'aus', 'knie')}
    return [(t0 - 0.25, dict(luft, **beide(hoch=0.0, fuss=-50, zeh=-72))),
            (t0, dict(luft, flug=0.0, z=0.085, **beide(hoch=0.0, fuss=-50, zeh=-72))),
            (t0 + 0.22, beide(zeh=0.0, fuss=-40)),
            (t0 + 0.50, dict(luft, z=tief, **beide(hoch=0.0, fuss=0.0, zeh=0.0)))]


def abheben(t0, luft=None):
    """Plie bei t0, streckt sich durch bis auf die Spitze und steigt; danach nur noch die Ruhepose."""
    return [(t0, dict(z=-0.075, flug=0.0, **beide(hoch=0.0, fuss=0.0, zeh=0.0))),
            (t0 + 0.24, dict(z=0.05, flug=0.0, **beide(hoch=0.0, fuss=-48, zeh=0.0))),
            (t0 + 0.36, dict(z=0.085, flug=0.02, **beide(hoch=0.0, fuss=-52, zeh=-66))),
            (t0 + 1.00, dict(flug=0.19, z=0.085, **beide(hoch=0.0, fuss=-50, zeh=-72)))]


FLUEGEL_AN = dict(fl_mitte=40, fl_weite=26, fl_hub=0)
FLUEGEL_RUHT = dict(fl_mitte=60, fl_weite=4, fl_hub=-6)


# =============================================================================
# Dehnuebung
# =============================================================================

@mit_haenden
def fee_stretch(fig, t, dauer):
    """Landet, streckt sich auf halber Spitze ganz lang, neigt sich zu beiden Seiten (ein Arm ueber dem Kopf), stellt den
    rechten Fuss gestreckt vor und beugt sich ueber das Bein; richtet sich auf und hebt wieder ab."""
    stand = beide(seit=0.075, vor=0.02, aus=26, knie=26)
    oben = dict(ab=152, vor=0, dreh=-90, beuge=20, hand_knick=4)
    neben = dict(ab=54, vor=0, dreh=0, beuge=14, hand_knick=-6)              # der untere Arm beim Neigen, frei neben dem Schenkel
    tief = dict(ab=20, vor=4, dreh=26, beuge=26, hand_knick=-6)
    keys = landen(1.70, stand=stand) + [
        (0.80, arme(ab=48, vor=0, dreh=4, beuge=20)),
        (1.70, dict(FLUEGEL_AN, x=0.0, y=0.0, vor=0, kopf_nick=6)),
        (2.25, dict(vor=5, kopf_nick=8, **arme(**tief))),
        (2.40, FLUEGEL_RUHT),
        (2.90, dict(z=-0.004, vor=-1, kopf_nick=0, **beide(fuss=0.0))),
        # ganz lang, halbe Spitze
        (3.50, arme(ab=86, vor=0, dreh=-40, beuge=20, hand_knick=0)),
        (4.20, dict(z=0.09, vor=-5, kopf_nick=-13, **beide(fuss=-42, zeh=0.0))),
        (4.40, arme(**oben)),
        (4.90, dict(z=0.09, vor=-6, kopf_nick=-15, **beide(fuss=-44, zeh=0.0))),
        (5.45, dict(z=-0.004, vor=-1, kopf_nick=0, seit=0, becken_seit=0, x=0.0, **beide(fuss=0.0, zeh=0.0))),
        # zu ihrer Rechten, der linke Arm ueber dem Kopf
        (5.10, arme('lr', **oben)),
        (6.40, arme('r', **neben)),
        (6.45, dict(seit=-34, becken_seit=6, x=0.045, kopf_seit=-14, kopf_dreh=10)),
        (7.05, dict(seit=-38, becken_seit=7, x=0.050, kopf_seit=-16, kopf_dreh=10)),
        (6.90, arme('l', **dict(oben, ab=164, beuge=40))),
        (6.95, arme('r', **neben)),
        # Wechsel ueber die Mitte
        (7.75, arme('l', **oben)),
        (7.95, dict(seit=0, becken_seit=0, x=0.0, kopf_seit=0, kopf_dreh=0)),
        (8.25, arme('r', **oben)),
        (9.00, arme('l', **neben)),
        (8.90, dict(seit=34, becken_seit=-6, x=-0.045, kopf_seit=14, kopf_dreh=-10)),
        (9.50, dict(seit=38, becken_seit=-7, x=-0.050, kopf_seit=16, kopf_dreh=-10)),
        (9.35, arme('r', **dict(oben, ab=164, beuge=40))),
        (9.60, arme('l', **neben)),
        (10.60, arme('l', **tief)),
        (10.35, dict(seit=0, becken_seit=0, x=0.0, y=0.0, z=-0.004, vor=-1, becken_vor=0, kopf_seit=0, kopf_dreh=0, kopf_nick=0)),
        (10.30, arme('r', **oben)),
        # rechter Fuss gestreckt vor, Oberkoerper ueber das Bein
        (10.20, dict(r_vor=0.02, r_seit=0.075, r_fuss=0.0, r_zeh=0.0, r_aus=26, r_knie=26)),
        (10.80, dict(r_vor=0.15, r_seit=0.03, r_fuss=-38, r_zeh=-62, r_aus=12, r_knie=10, x=0.030)),
        (11.10, arme('r', **dict(ab=96, vor=0, dreh=-20, beuge=16, hand_knick=0))),
        (11.20, dict(r_vor=0.28, r_seit=0.02, r_fuss=-42, r_zeh=-70, z=-0.02, y=0.045)),
        (11.95, dict(vor=50, becken_vor=34, kopf_nick=10, z=-0.02, y=0.095, x=0.030, **arme(ab=17, vor=92, dreh=4, beuge=12, hand_knick=0))),
        (12.60, dict(vor=60, becken_vor=39, kopf_nick=16, z=-0.02, y=0.105, x=0.030, **arme(ab=17, vor=102, dreh=4, beuge=8, hand_knick=4))),
        (12.70, dict(r_vor=0.28, r_seit=0.02, r_fuss=-42, r_zeh=-70, r_aus=12, r_knie=10)),
        (13.70, dict(vor=0, becken_vor=0, kopf_nick=-4, z=-0.01, y=0.0, x=0.0, **arme(ab=44, vor=10, dreh=10, beuge=24, hand_knick=-6))),
        (13.75, dict(r_vor=0.03, r_seit=0.075, r_fuss=-20, r_zeh=0, r_aus=26, r_knie=26)),
        (13.70, FLUEGEL_RUHT),
        (14.20, dict(vor=7, kopf_nick=8, **arme(ab=24, vor=2, dreh=20, beuge=28))),
        (14.30, dict(fl_mitte=36, fl_weite=30, fl_hub=0)),
        (14.60, dict(vor=-4, kopf_nick=-12, **arme(ab=58, vor=0, dreh=0, beuge=16))),
        (15.30, dict(fl_mitte=38, fl_weite=28)),
    ] + abheben(14.20)
    keys += [(14.60, stand)]
    keys += hand((0.80, 3, 6), (1.65, 13, 30), (2.35, 14, 34), (3.35, 3, 4), (4.15, 12, 30), (4.75, 1, 0), (5.25, 10, 24))
    keys += hand((6.35, 8, 20), (7.00, 14, 38), (7.85, 8, 16), (8.65, 14, 32), (9.20, 1, 0), (9.75, 9, 20), (10.60, 13, 30), wer='l')
    keys += hand((5.80, 14, 32), (6.45, 1, 0), (7.10, 6, 14), (7.85, 13, 32), (8.40, 7, 14), (9.40, 14, 40), (10.25, 4, 6), wer='r')
    keys += hand((11.25, 4, 6), (11.95, 13, 30), (12.60, 2, 2), (13.15, 14, 34), (13.75, 4, 8), (14.20, 14, 32), (14.65, 1, -4), (15.40, 10, 24))
    return abspielen(fig, t, dauer, keys, [(0.8, 1.6), (1.7, 1.9), (2.4, 0.35), (13.6, 0.35), (14.3, 2.6), (15.2, 1.7)])


# =============================================================================
# Pirouette
# =============================================================================

# Drehung (Grad, sie dreht nach rechts auf dem linken Bein): Gegenschwung, Abstoss, drei Umdrehungen, Auslaufen
DREHUNG = [(1.9, 0.0), (2.55, 14.0), (2.95, -70.0), (3.30, -300.0), (3.90, -660.0), (4.50, -930.0), (5.05, -1062.0), (5.40, -1080.0)]


def _blick(gier):
    """Kopf waehrend der Drehung: haelt den Blick nach vorn, so lange der Hals reicht, und holt dann schnell auf."""
    rest = (-gier) % 360.0
    if rest < 180.0:
        return 62.0 * B_weich(rest / 75.0) * (1.0 - B_weich((rest - 95.0) / 85.0))
    return -62.0 * B_weich((rest - 180.0) / 75.0) * (1.0 - B_weich((rest - 285.0) / 75.0))


def B_weich(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


@mit_haenden
def fee_pirouette(fig, t, dauer):
    """Landet in der vierten Position, holt Schwung und dreht sich dreimal auf der linken Schuhspitze, das rechte Bein im Passe, der
    Kopf haelt den Blick; endet im Ausfall mit offenen Armen, verneigt sich leicht und hebt ab."""
    m = _messen(fig)
    # Nutzervorgabe 2026-12-23: ganz auf der Spitze. Senkrecht (-90) liegt das flache Ende des Schuhs mit 49 x 28 mm auf, seine
    # Mitte 7 mm neben und 19 mm vor der Sohlenkante, die gestellt wird; sie kommt auf die Drehachse.
    auflage = B.q([(Z, 22.0)]) @ V((-0.007, -0.019, 0.0))
    mitte = -m[1]['spitze'].x - auflage.x
    vor = m[1]['spitze'].y + auflage.y
    spitze = dict(l_fuss=-58, l_zeh=-90, z=0.072)                            # z: eben mehr, als das Bein reicht, es ist also gestreckt
    links = dict(l_seit=mitte, l_vor=vor, l_aus=22, l_knie=22)
    # der hintere Schuh steht so weit weg, dass er den vorderen nicht beruehrt (vorher steckten sie ineinander, 2026-12-24)
    hinten = dict(r_seit=0.07, r_vor=vor - 0.22, r_aus=48, r_knie=40)
    passe = dict(r_seit=m[-1]['spitze'].x + 0.055, r_vor=m[-1]['spitze'].y + 0.05, r_hoch=0.50, r_fuss=-90, r_zeh=-122, r_aus=72, r_knie=76)
    rund = dict(ab=38, vor=54, dreh=58, beuge=54, hand_knick=6)
    offen = dict(ab=74, vor=0, dreh=-8, beuge=22, hand_knick=-6)
    keys = landen(1.45, tief=-0.03, stand=dict(links, **hinten)) + [
        (0.70, arme(ab=50, vor=0, dreh=4, beuge=20)),
        (1.45, dict(FLUEGEL_AN, x=-0.02, y=0.110, vor=0, kopf_nick=4)),
        (2.10, dict(x=-0.02, y=0.105, z=-0.035, vor=0, kopf_nick=0)),
        (2.10, FLUEGEL_RUHT),
        (2.05, dict(arme('l', **offen), **arme('r', **rund))),
        (2.55, dict(x=-0.02, y=0.085, z=-0.085, vor=3, dreh=10)),            # Schwung holen
        (2.55, dict(arme('l', **offen), **arme('r', **rund))),
        (2.55, dict(links, l_fuss=0, l_zeh=0, l_hoch=0, **hinten)),
        (2.55, dict(r_fuss=0, r_zeh=0, r_hoch=0)),
        (2.72, dict(r_fuss=-40, r_zeh=-10, r_hoch=0.0)),
        (2.88, dict(r_seit=0.075, r_vor=vor - 0.13, r_hoch=0.20)),              # aussen am Standbein vorbei
        (2.72, dict(l_fuss=-44, l_zeh=-6)),                                     # rollt ueber den Ballen hinauf
        (2.92, dict(spitze, x=0.0, y=0.0, vor=0, dreh=-4, kopf_nick=-2)),
        (3.00, arme(**rund)),
        (3.05, dict(passe, fl_mitte=68, fl_weite=1, fl_hub=-8)),
        (5.00, dict(passe, fl_mitte=68, fl_weite=1, fl_hub=-8)),
        (4.90, arme(**rund)),
        (5.22, dict(spitze, x=0.0, y=0.0, vor=0, dreh=0, kopf_nick=-2, l_knie=22)),
        # Ausfall
        (5.55, dict(r_seit=0.05, r_vor=vor - 0.23, r_hoch=0.0, r_fuss=-46, r_zeh=0, r_aus=40, r_knie=34)),
        (5.50, dict(l_fuss=-44, l_zeh=-6)),
        (5.80, dict(l_fuss=0, l_zeh=0, x=-0.005, y=0.075, z=-0.075)),
        (5.95, dict(vor=-6, kopf_nick=-10, kopf_seit=6, dreh=0)),
        (6.00, dict(arme('l', ab=128, vor=0, dreh=-88, beuge=30, hand_knick=0), **arme('r', **offen))),
        (6.00, dict(fl_mitte=22, fl_weite=6, fl_hub=6)),
        (6.70, dict(r_seit=0.05, r_vor=vor - 0.23, r_fuss=-46, r_zeh=0, r_aus=40, r_knie=34, l_fuss=0, l_zeh=0, x=-0.005, y=0.075, z=-0.080)),
        (6.75, dict(vor=-7, kopf_nick=-11, kopf_seit=6)),
        (6.75, dict(arme('l', ab=130, vor=0, dreh=-88, beuge=30, hand_knick=0), **arme('r', **offen))),
        (6.80, dict(fl_mitte=22, fl_weite=6, fl_hub=6)),
        # verneigt sich
        (7.55, dict(vor=20, becken_vor=10, kopf_nick=20, kopf_seit=0, z=-0.105, y=0.100, **arme(ab=52, vor=0, dreh=6, beuge=20, hand_knick=-8))),
        (7.80, dict(vor=20, becken_vor=10, kopf_nick=20, z=-0.105, y=0.100, fl_mitte=56, fl_weite=6)),
        (8.30, dict(vor=0, becken_vor=0, kopf_nick=-2, z=-0.03, y=0.070, **arme(ab=34, vor=0, dreh=12, beuge=22))),
        (8.30, dict(links, r_seit=0.05, r_vor=vor - 0.23, r_aus=40, r_knie=34)),
        (8.55, dict(vor=6, kopf_nick=6)),
        (8.60, dict(fl_mitte=36, fl_weite=30, fl_hub=0)),
        (8.90, dict(vor=-4, kopf_nick=-12, **arme(ab=58, vor=0, dreh=0, beuge=16))),
        (9.60, dict(fl_mitte=38, fl_weite=28)),
        (8.90, dict(links, r_seit=0.05, r_vor=vor - 0.23, r_aus=40, r_knie=34)),
    ] + abheben(8.55)
    keys += hand((0.70, 3, 6), (1.45, 13, 30))
    keys += hand((2.05, 2, 2), (2.55, 9, 20), (3.00, 13, 34), (3.90, 10, 26), (4.85, 14, 36), (5.45, 4, 8), (6.00, 13, 32), (6.55, 1, -4), (7.00, 6, 10), wer='l')
    keys += hand((2.05, 14, 36), (2.55, 13, 30), (3.10, 12, 38), (4.00, 14, 30), (4.90, 12, 34), (5.65, 2, 0), (6.30, 9, 22), (6.95, 2, 4), wer='r')
    keys += hand((7.60, 14, 36), (8.25, 4, 8), (8.60, 13, 32), (8.95, 1, -4), (9.75, 10, 24))

    def zusatz(k):
        k['gier'] = 0.0 if t >= DREHUNG[-1][0] else fluss(DREHUNG, t)
        k['achse_x'], k['achse_y'] = 0.0, 0.0
        if DREHUNG[1][0] < t < DREHUNG[-1][0]:
            k['kopf_dreh'] += _blick(k['gier'])
    return abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.45, 1.9), (2.1, 0.35), (8.0, 0.4), (8.65, 2.6), (9.5, 1.7)], zusatz)


# =============================================================================
# Arabesque
# =============================================================================

@mit_haenden
def fee_arabesque(fig, t, dauer):
    """Wendet sich im Flug ins Profil, landet weich und steigt auf die linke Spitze: das rechte Bein hebt sich gestreckt nach hinten, der
    Rumpf neigt sich dagegen, ein Arm vor, einer zur Seite. Sie haelt die Linie, die Fluegel gleichen aus, das Bein steigt noch
    etwas; dann senkt es sich, die Arme gehen ueber dem Kopf durch ein Port de bras, und sie hebt wieder ab."""
    m = _messen(fig)
    auflage = B.q([(Z, 22.0)]) @ V((-0.007, -0.019, 0.0))                   # Mitte des flachen Schuhendes, wie in der Pirouette
    vor = m[1]['spitze'].y + auflage.y + 0.10                               # die Spitze steht 10 cm vor der Mitte der Insel, das Bein reicht weit nach hinten
    links = dict(l_seit=-m[1]['spitze'].x - auflage.x, l_vor=vor, l_aus=22, l_knie=22)
    spitze = dict(l_fuss=-58, l_zeh=-90, z=0.100)
    hinten = dict(r_seit=0.08, r_vor=vor - 0.21, r_aus=46, r_knie=38)
    lang = dict(r_seit=0.0, r_vor=vor - 0.34, r_aus=24, r_knie=30)        # Spitze hinten am Boden
    linie = dict(becken_vor=36, vor=-20, becken_dreh=-7, dreh=5, becken_seit=0, y=-0.088, x=0.0)
    vorn = dict(ab=12, vor=112, dreh=52, beuge=8, udreh=24, hand_knick=0)
    seite = dict(ab=68, vor=-40, dreh=-6, beuge=8, udreh=0, hand_knick=0)
    kranz = dict(ab=150, vor=0, dreh=-90, beuge=32, udreh=0, hand_knick=4)
    weit = dict(ab=80, vor=4, dreh=-8, beuge=18, udreh=0, hand_knick=-6)
    tief = dict(ab=22, vor=8, dreh=30, beuge=28, udreh=0, hand_knick=-6)
    keys = landen(1.55, tief=-0.035, stand=dict(links, **hinten)) + [
        (0.25, dict(gier=0.0)),
        (1.35, dict(gier=50.0)),
        (0.75, arme(ab=50, vor=0, dreh=4, beuge=20)),
        (1.55, dict(FLUEGEL_AN, x=-0.015, y=-0.035, vor=0, kopf_nick=5)),
        (2.15, dict(x=-0.012, y=-0.040, z=-0.050, vor=4, kopf_nick=10, becken_vor=0, **arme(**tief))),
        (2.30, dict(FLUEGEL_RUHT)),
        (2.45, dict(links, l_fuss=0, l_zeh=0, l_hoch=0, r_fuss=0, r_zeh=0, r_hoch=0, **hinten)),
        # die Spitze schleift nach hinten, sie steigt auf
        (2.70, dict(r_fuss=-42, r_zeh=-8, r_frei=0.0, r_heb=24)),
        (2.75, arme(ab=26, vor=46, dreh=40, beuge=52)),
        (2.95, dict(lang, r_fuss=-58, r_zeh=-90, l_fuss=0, l_zeh=0, vor=0, becken_vor=6, y=-0.085, z=-0.012, x=0.0, r_frei=0.0, r_heb=26, kopf_nick=0)),
        (3.12, dict(l_fuss=-44, l_zeh=-6)),
        (3.32, dict(spitze)),
        (3.45, dict(r_frei=1.0, r_aus=10, r_knie=24, r_seit=-0.03)),
        (3.55, dict(r_heb=52, becken_vor=22, vor=-10)),
        (3.95, dict(arme('l', **vorn), **arme('r', **seite))),
        (4.35, dict(linie, r_heb=84, kopf_nick=-10, kopf_dreh=0, fl_mitte=28, fl_weite=9, fl_hub=5)),
        (5.30, dict(linie, r_heb=85, kopf_nick=-11)),
        (5.95, dict(linie, r_heb=91, vor=-23, kopf_nick=-16, r_aus=4, r_knie=24)),   # noch ein wenig hoeher
        (5.95, dict(arme('l', **dict(vorn, vor=119)), **arme('r', **dict(seite, ab=72)))),
        (6.05, dict(spitze, fl_mitte=28, fl_weite=9, fl_hub=5)),
        # heraus: das Bein senkt sich, die Arme gehen ueber den Kopf
        (6.70, dict(r_heb=50, becken_vor=16, vor=-8, dreh=0, becken_dreh=0)),
        (6.75, dict(spitze, r_frei=1.0)),
        (7.20, dict(r_heb=26, r_frei=0.0, l_fuss=-42, l_zeh=-4, z=0.02)),
        (7.25, dict(lang, r_fuss=-58, r_zeh=-90, r_hoch=0.0)),
        (7.30, dict(arme(**kranz), kopf_nick=-13, vor=-6, becken_vor=2, y=-0.070)),
        (7.50, dict(l_fuss=0, l_zeh=0, z=-0.012, r_fuss=-40, r_zeh=0)),
        (7.95, dict(links, r_fuss=0, r_zeh=0, r_hoch=0, l_hoch=0, z=-0.030, y=-0.040, x=-0.012, vor=0, becken_vor=0, **hinten)),
        (8.05, arme(**weit)),
        (7.60, dict(kopf_nick=-12, fl_mitte=40, fl_weite=8, fl_hub=0)),
        (8.40, dict(kopf_dreh=0, kopf_nick=2)),
        (8.72, dict(vor=6, kopf_nick=8, x=-0.012, y=-0.040, **arme(**tief))),
        (8.75, dict(fl_mitte=36, fl_weite=30, fl_hub=0)),
        (9.10, dict(vor=-4, kopf_nick=-12, y=-0.045, **arme(ab=58, vor=0, dreh=0, beuge=16, udreh=0))),
        (9.10, dict(links, gier=50.0, **hinten)),
        (9.80, dict(fl_mitte=38, fl_weite=28)),
        (10.80, dict(gier=0.0)),
    ] + abheben(8.70)
    keys += hand((0.75, 3, 6), (1.60, 13, 30), (2.25, 14, 34), (2.75, 8, 18), (3.30, 14, 34))
    keys += hand((3.95, 3, 6), (4.50, 7, 14), (5.20, 3, 4), (5.90, 6, 0), (6.45, 13, 32), (7.35, 9, 26), (7.75, 2, 2), (8.15, 3, 4), (8.70, 14, 34), (9.15, 1, -4), (9.90, 10, 24))
    haelt = huelle(t, 3.7, 4.3, 6.0, 6.5)
    w = 2 * math.pi * 0.95 * (t - 4.2)
    ruhig = 1.0 - 0.55 * huelle(t, 4.3, 5.8, 8.0, 9.0)                      # das Wackeln klingt ab

    def zusatz(k):
        k['r_fuss'] -= k['r_heb'] * k['r_frei']                             # der gestreckte Fuss geht mit dem Bein
        k['r_zeh'] -= k['r_heb'] * k['r_frei']
        a = haelt * ruhig
        k['x'] += 0.006 * a * math.sin(w)
        k['seit'] += 1.6 * a * math.sin(w + 0.6)
        k['becken_seit'] -= 1.2 * a * math.sin(w)
        k['ar_ab'] += 4.0 * a * math.sin(w + 0.9)
        k['al_ab'] -= 2.5 * a * math.sin(w + 1.2)
        k['fl_hub'] += 6.0 * a * math.sin(w + 0.3)
        k['r_heb'] += 1.2 * a * math.sin(0.5 * w)
    return abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.55, 1.9), (2.3, 0.5), (3.2, 0.8), (4.2, 1.7), (6.0, 1.7), (7.2, 0.6), (8.3, 0.6), (8.85, 2.6), (9.7, 1.7)], zusatz)


# =============================================================================
# Bausteine fuer Purzelbaum, Anschleichen und Fluegelputzen (seit 2026-12-26)
# =============================================================================

def rollen(p, grad):
    """Dreht die ganze Figur um die Querachse durch das Becken (+ = vorwaerts), innerhalb ihrer Blickrichtung `gier`."""
    g = B.q([(Z, p.gier)])
    r = g @ B.q([(X, grad)]) @ g.inverted()
    p.L['hips'] = r @ p.L['hips']
    for n in p.W:
        p.W[n] = r @ p.W[n]
    return p


def fluegel_stellen(p, s, hub, oben, weg=0.0, anteil=1.0, seiten=None):
    """Stellt die Fluegel der Seite s unabhaengig vom Schlag. hub: (oberer, unterer) Fluegel, Grad nach oben, oben: Grad nach hinten
    (- = nach vorn), weg: vom Ruecken weggekippt."""
    e = '.L' if s > 0 else '.R'
    if anteil > 0.0:
        for n, h, o in zip(('wing_up', 'wing_low'), hub, oben):
            p.L[n + e] = p.L[n + e].slerp(B.q([(B.Y, -s * h), (Z, s * o), (X, weg)]), anteil)



def _proben(fig):
    """Jeder achte Punkt des Koerpers ohne die Fluegel samt Gewichten, fuer den tiefsten Punkt einer Haltung."""
    if _flaeche.get('proben_fig') is not fig:
        me = fig.koerper.data
        namen = [g.name for g in fig.koerper.vertex_groups]
        punkte = []
        for v in list(me.vertices)[::8]:
            w = [(namen[g.group], g.weight) for g in v.groups if g.weight > 0.0 and namen[g.group] in fig.eltern]
            if w and not any(n.startswith('wing') for n, _ in w):
                punkte.append((tuple(v.co), w))
        knochen = sorted({n for _, w in punkte for n, _ in w})
        gewicht = np.zeros((len(punkte), len(knochen)))
        for i, (_, w) in enumerate(punkte):
            for n, g in w:
                gewicht[i, knochen.index(n)] = g
        _flaeche.update(proben_fig=fig, proben=dict(ort=np.array([o for o, _ in punkte]), knochen=knochen, gewicht=gewicht / gewicht.sum(axis=1, keepdims=True)))
    return _flaeche['proben']


def tiefster(fig, p):
    """Hoehe des tiefsten Punkts (ohne Fluegel) in der Haltung p, in der Welt."""
    return float(_verformen(fig, p, _proben(fig))[:, 2].min()) + fig.h0.z + p.ort.z


# =============================================================================
# Purzelbaum
# =============================================================================

ROLLT = [(2.62, 0.0), (2.95, 38.0), (3.30, 128.0), (3.62, 236.0), (3.95, 322.0), (4.25, 366.0), (4.55, 354.0), (4.85, 361.0), (5.10, 360.0)]
AM_BODEN = (2.30, 2.62, 7.45, 7.80)         # dazwischen liegt der tiefste Punkt genau auf dem Boden
_hoehe = {}


def _purzeln(fig, t, dauer, ablage=True):
    """Haltung ohne und mit Bodenhoehe (die Hoehe kommt aus _hoehe)."""
    hocke = beide(seit=0.03, vor=0.02, aus=14, knie=16, fuss=0.0, zeh=0.0, hoch=0.0)
    stand = beide(seit=0.045, vor=0.02, aus=18, knie=20)
    kugel = beide(vor=0.20, seit=0.036, aus=6, knie=8, fuss=-30.0, zeh=-46.0, hoch=0.04, kipp=0.0)
    # Nutzervorgabe 2026-12-26: im Sitzen liegen die Fuesse auf der Aussenkante, die Sohlen zueinander, die Knie fallen nach aussen
    sitz = beide(vor=0.42, seit=-0.053, aus=6, knie=80, fuss=0.0, zeh=0.0, hoch=0.0, kipp=80.0, folgt=0.0)
    haelt = dict(ab=26, vor=74, dreh=30, beuge=70, hand_knick=0)
    stuetzt = dict(ab=16, vor=92, dreh=4, beuge=22, hand_knick=0)
    keys = landen(1.30, tief=-0.06, stand=stand) + [
        (0.35, dict(gier=0.0, py=0.0)), (1.10, dict(gier=48.0, py=0.0, px=0.0)),
        (0.65, arme(ab=48, vor=0, dreh=4, beuge=20)),
        (1.30, dict(FLUEGEL_AN, x=0.0, y=0.0, vor=0, kopf_nick=4)),
        # holt mit den Armen aus, geht in die Hocke, stuetzt sich ab
        (1.85, dict(z=-0.02, vor=-5, kopf_nick=-8, becken_vor=0, y=0.0, **arme(ab=60, vor=110, dreh=-20, beuge=14, hand_knick=0))),
        (1.85, dict(fl_mitte=40, fl_weite=10)),
        (2.30, dict(hocke, z=-0.40, y=0.06, vor=34, becken_vor=20, kopf_nick=10, **arme(**stuetzt))),
        (2.62, dict(hocke, z=-0.52, y=0.06, vor=48, becken_vor=34, kopf_nick=34, **arme(**stuetzt))),
        (3.30, beide(folgt=0.0)), (3.75, beide(folgt=1.0)), (4.02, beide(folgt=1.0)),
        (2.80, beide(fuss=-34.0, zeh=0.0, hoch=0.0, vor=0.02)),
        # als Kugel herum
        (3.15, dict(kugel, z=-0.62, y=0.05, vor=62, becken_vor=20, kopf_nick=44, **arme(**haelt))),
        (3.60, beide(knie=10)), (3.80, beide(knie=18)), (4.00, beide(knie=46)),        # die Knie fallen nach und nach auseinander
        (3.80, dict({n: w for n, w in kugel.items() if 'knie' not in n}, z=-0.64, y=0.05, vor=60, becken_vor=14, kopf_nick=40, **arme(**haelt))),
        (2.80, arme(ab=33, vor=86, dreh=4, beuge=26, hand_knick=0)), (4.02, arme(ab=74, vor=46, dreh=8, beuge=36, hand_knick=0)),
        # sitzt
        (4.25, dict(sitz, z=-0.865, y=0.05, vor=22, becken_vor=-4, kopf_nick=8, **arme(ab=56, vor=10, dreh=0, beuge=30, hand_knick=0))),
        (4.75, dict(sitz, vor=16, becken_vor=-6, kopf_nick=-4)),
        # benommen: der Kopf kreist, dann schuettelt sie ihn
        (4.70, arme(ab=52, vor=-28, dreh=0, beuge=22, hand_knick=-6)),
        (5.95, dict(kopf_dreh=0.0)), (6.08, dict(kopf_dreh=24.0)), (6.22, dict(kopf_dreh=-24.0)), (6.36, dict(kopf_dreh=20.0)), (6.50, dict(kopf_dreh=-12.0)), (6.64, dict(kopf_dreh=0.0)),
        (6.60, arme(ab=52, vor=-28, dreh=0, beuge=22, hand_knick=-6)),
        # reisst die Arme hoch: geschafft!
        (6.75, dict(sitz, z=-0.865, y=0.05, vor=20, becken_vor=-6, kopf_nick=4)),
        (7.05, dict(vor=2, kopf_nick=-16, **arme(ab=140, vor=0, dreh=-60, beuge=16, hand_knick=0))),
        (7.60, dict(sitz, z=-0.865, y=0.05, vor=2, becken_vor=-6, kopf_nick=-16, **arme(ab=144, vor=0, dreh=-60, beuge=14, hand_knick=0))),
        # die Fluegel tragen sie aus dem Sitz hoch
        (7.60, dict(fl_mitte=40, fl_weite=30)), (9.40, dict(fl_mitte=38, fl_weite=28)),
        (8.05, dict(vor=12, becken_vor=4, kopf_nick=2, **arme(ab=62, vor=10, dreh=0, beuge=20, hand_knick=-6))),
        (8.05, beide(folgt=1.0)),
        (8.60, dict(z=-0.20, y=0.02, gier=48.0, px=0.0, py=0.0, **beide(vor=0.06, seit=0.0, fuss=-50.0, zeh=-72.0, aus=4, knie=6, kipp=0.0, folgt=0.0))),
    ]
    keys += hand((0.65, 3, 6), (1.25, 13, 30), (1.85, 2, 2), (2.35, 0, 4), (3.10, 12, 34), (3.90, 12, 34), (4.35, 2, 6), (5.40, 4, 10), (6.70, 12, 28), (7.10, 1, -4), (7.60, 4, 6), (8.10, 13, 32), (9.0, 6, 14))
    rollt = 0.0 if t <= ROLLT[0][0] or t >= ROLLT[-1][0] else fluss(ROLLT, t)
    benommen = huelle(t, 4.65, 5.00, 5.70, 6.00)
    w = 2 * math.pi * (t - 4.7) / 0.72

    def zusatz(k):
        k['kopf_nick'] += 11.0 * benommen * math.cos(w)
        k['kopf_seit'] += 13.0 * benommen * math.sin(w)
        k['seit'] += 3.5 * benommen * math.sin(w - 0.9)
        k['vor'] += 2.5 * benommen * math.cos(w - 0.9)
        # sie rollt ueber die Insel: hinten ab, vorn an; im Aufsteigen wieder zur Mitte
        lauf = fluss([(0.0, 0.0), (1.10, 0.27), (2.62, 0.27), (3.30, 0.08), (3.95, -0.16), (4.40, -0.20), (7.60, -0.20), (8.80, 0.0), (dauer, 0.0)], t)
        g = B.q([(Z, k['gier'])]) @ V((0.0, lauf, 0.0))
        k['px'], k['py'] = g.x, g.y
        if ablage:
            k['flug'] += huelle(t, *AM_BODEN) * (float(np.interp(t, *_hoehe['tafel'])) - k['flug'])
        k['flug'] = max(k['flug'], 0.0) if t < AM_BODEN[0] else k['flug']
        _hoehe['gier'], _hoehe['flug'] = k['gier'], k['flug']
    p = abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.4, 1.9), (2.0, 0.6), (4.3, 0.5), (7.0, 1.2), (7.7, 3.0), (8.8, 2.2)], zusatz)
    p.gier = _hoehe['gier']
    if rollt % 360.0:
        rollen(p, rollt)
    an = huelle(t, 1.95, 2.50, 6.85, 7.20)
    # Auf dem Ruecken streichen sie flach am Boden zur Seite: so liegen sie laengs der Rollachse und stossen beim Aufrichten nicht in
    # die Insel. Im Sitzen haengen sie matt herab.
    seit, matt = B_weich((t - 3.30) / 0.32), B_weich((t - 3.95) / 0.45)
    flach = huelle(t, 3.10, 3.40, 3.62, 4.05)               # gemessen: sonst druecken sie 12 cm tief in den Boden
    for s in (1, -1):
        fluegel_stellen(p, s, anteil=an, hub=(-122.0 + 80.0 * seit - 22.0 * matt, -52.0 + 76.0 * seit - 30.0 * matt),
                        oben=(4.0 - 20.0 * flach + 24.0 * matt, 8.0 - 26.0 * flach + 26.0 * matt), weg=16.0 * (1.0 - seit))
    return p


@mit_haenden
def fee_tumble(fig, t, dauer):
    """Landet hinten auf der Insel, geht in die Hocke und schlaegt einen Purzelbaum: die Fluegel liegen wie ein Umhang am Ruecken. Sie
    kommt im Sitzen heraus, ihr ist schwindlig, sie schuettelt den Kopf, reisst die Arme hoch, und die Fluegel tragen sie wieder auf."""
    if _hoehe.get('fig') is not fig:
        zeiten = np.linspace(AM_BODEN[0], AM_BODEN[3], 124)
        werte = []
        for z in zeiten:
            p = _purzeln(fig, float(z), dauer, ablage=False)
            werte.append(_hoehe['flug'] - tiefster(fig, p))
        _hoehe.update(fig=fig, tafel=(zeiten, werte))
    return _purzeln(fig, t, dauer)


# =============================================================================
# Anschleichen und Erschrecken
# =============================================================================

def _schleichen(a, t0, von, nach):
    """Ein Schritt auf Zehenspitzen: Knie hoch, Spitze voran, weich auf den Ballen."""
    n = lambda **w: {a + m: x for m, x in w.items()}  # noqa: E731
    return [(t0, n(vor=von, hoch=0.0, fuss=-36.0, zeh=0.0)), (t0 + 0.24, n(vor=von + 0.45 * (nach - von), hoch=0.17, fuss=-52.0, zeh=-64.0)),
            (t0 + 0.46, n(vor=nach, hoch=0.02, fuss=-46.0, zeh=-40.0)), (t0 + 0.58, n(vor=nach, hoch=0.0, fuss=-36.0, zeh=0.0))]


BUH = 5.75
BAUCH, BAUCH_INNEN = (0.0, -0.175, 1.06), (0.0, 1.0, 0.0)     # Ort der Hand am Bauch in Ruhelage und wohin ihre Flaeche zeigt


@mit_haenden
def fee_sneak(fig, t, dauer):
    """Landet hinten auf der Insel, schleicht geduckt auf Zehenspitzen auf den Betrachter zu, erstarrt und sieht sich um, schleicht weiter und
    springt mit hochgerissenen Armen und offenen Fluegeln auf. Dann lacht sie, nur mit dem Koerper (sie hat kein Gesicht, Nutzervorgabe
    2026-12-26): vorgebeugt, eine Hand vor dem Kopf, eine am Bauch, die Schultern beben."""
    hin = -math.degrees(GRAD)
    b = BUH
    pfoten = dict(arme('l', ab=24, vor=44, dreh=14, beuge=112, hand_knick=0), **arme('r', ab=22, vor=56, dreh=14, beuge=104, hand_knick=0))
    andere = dict(arme('l', ab=22, vor=58, dreh=14, beuge=102, hand_knick=0), **arme('r', ab=24, vor=42, dreh=14, beuge=114, hand_knick=0))
    breit = beide(seit=0.05, aus=12, knie=16)
    geduckt = dict(z=-0.115, vor=30, becken_vor=12, kopf_nick=-14)
    lacht = dict(arme('r', ab=20, vor=66, dreh=34, beuge=118, hand_knick=0), **arme('l', ab=30, vor=8, dreh=62, beuge=84, hand_knick=0))
    keys = landen(1.35, tief=-0.06, stand=beide(seit=0.05, vor=-0.20, aus=12, knie=16)) + [
        (0.35, dict(gier=0.0)), (1.20, dict(gier=hin)),
        (0.70, arme(ab=48, vor=0, dreh=4, beuge=20)),
        (1.35, dict(FLUEGEL_AN, x=0.0, y=0.20, vor=0, kopf_nick=4)),
        (2.05, dict(geduckt, y=0.24, **pfoten)), (2.05, dict(breit, l_fuss=-36.0, r_fuss=-36.0, l_zeh=0.0, r_zeh=0.0)), (2.05, FLUEGEL_RUHT),
        *_schleichen('l_', 2.15, -0.20, -0.03), *_schleichen('r_', 2.80, -0.20, 0.07),
        (2.15, dict(y=0.24, x=0.0)), (2.35, dict(x=-0.045, z=-0.095)), (2.72, dict(y=0.13, x=0.030, z=-0.125, **andere)), (3.02, dict(x=0.045, z=-0.095)), (3.40, dict(y=0.045, x=0.0, z=-0.135, **pfoten)),
        # erstarrt, nur der Kopf geht nach beiden Seiten
        (3.42, dict(kopf_dreh=0, vor=32)), (3.62, dict(kopf_dreh=38)), (3.92, dict(kopf_dreh=40)), (4.18, dict(kopf_dreh=-36)), (4.44, dict(kopf_dreh=-38)), (4.62, dict(kopf_dreh=0)),
        (4.40, dict(y=0.045, x=0.0, z=-0.140, vor=32, **pfoten)),
        *_schleichen('l_', 4.50, -0.03, 0.12), (4.72, dict(x=-0.045, z=-0.10)), (5.06, dict(y=-0.035, x=0.0, z=-0.13, **andere)),
        # duckt sich und springt auf
        (b - 0.12, dict(y=-0.030, x=0.0, z=-0.235, vor=42, becken_vor=16, kopf_nick=-10, kopf_seit=0, **arme(ab=26, vor=20, dreh=20, beuge=96, hand_knick=0))),
        (b - 0.12, dict(fl_mitte=66, fl_weite=3, fl_hub=-10)), (b - 0.10, dict(l_fuss=0.0, r_fuss=0.0, l_vor=0.12, r_vor=0.07)),
        (b + 0.16, dict(z=0.075, y=-0.075, vor=6, becken_vor=4, kopf_nick=2, **arme(ab=132, vor=14, dreh=-72, beuge=26, hand_knick=0))),
        (b + 0.16, dict(fl_mitte=12, fl_weite=5, fl_hub=16)), (b + 0.14, dict(l_fuss=-42.0, r_fuss=-42.0, l_zeh=0.0, r_zeh=0.0, l_vor=0.12, r_vor=0.07)),
        (b + 0.75, dict(z=0.065, y=-0.075, vor=8, becken_vor=4, kopf_nick=4, **arme(ab=128, vor=14, dreh=-72, beuge=30, hand_knick=0))),
        (b + 0.75, dict(fl_mitte=14, fl_weite=5, fl_hub=14, l_fuss=-42.0, r_fuss=-42.0)),
        # lacht
        (b + 1.10, dict(l_fuss=0.0, r_fuss=0.0)),
        (b + 1.25, dict(z=-0.090, y=0.025, vor=34, becken_vor=12, kopf_nick=16, kopf_seit=6, fl_mitte=50, fl_weite=6, fl_hub=-4, **lacht)),
        (b + 1.95, dict(z=-0.100, y=0.030, vor=38, becken_vor=14, kopf_nick=20, kopf_seit=8, seit=4, **lacht)),
        (b + 2.55, dict(z=-0.050, y=-0.055, vor=-10, becken_vor=-2, kopf_nick=-20, kopf_seit=-6, seit=-3, **lacht)),
        (b + 2.95, dict(z=-0.050, y=-0.055, vor=-10, kopf_nick=-20, seit=-3)),
        (b + 3.50, dict(z=-0.080, y=0.010, vor=22, becken_vor=8, kopf_nick=10, kopf_seit=0, seit=0, **lacht)),
        (b + 4.05, dict(vor=4, becken_vor=0, kopf_nick=0, y=-0.03, z=-0.03, fl_mitte=40, fl_weite=22, fl_hub=0, **arme(ab=34, vor=6, dreh=12, beuge=26, hand_knick=-6))),
        (b + 4.05, dict(l_vor=0.12, r_vor=0.07)),
        (b + 4.40, dict(gier=hin, vor=7, y=-0.02, kopf_nick=8)), (b + 4.75, dict(vor=-4, kopf_nick=-12, **arme(ab=58, vor=0, dreh=0, beuge=16, hand_knick=-6))),
        (b + 4.75, dict(l_vor=0.12, r_vor=0.07, fl_mitte=38, fl_weite=28)), (b + 4.80, breit),
    ] + abheben(b + 4.35)
    keys += hand((0.70, 3, 6), (1.35, 13, 30), (2.10, 16, 40), (3.40, 15, 38), (5.50, 15, 40), (b + 0.18, -2, -8), (b + 0.7, 0, -4), (b + 1.25, 10, 22), (b + 3.4, 10, 22), (b + 4.1, 6, 12), (b + 4.8, 1, -4), (b + 5.4, 10, 24))
    bebt = huelle(t, b + 1.05, b + 1.45, b + 3.10, b + 3.90)
    zittert = huelle(t, b + 0.12, b + 0.20, b + 0.55, b + 0.80)
    w = 2 * math.pi * 4.2 * (t - b)

    def zusatz(k):
        k['z'] += 0.010 * bebt * math.sin(w)
        k['vor'] += 2.6 * bebt * math.sin(w + 0.5)
        k['kopf_nick'] += 4.0 * bebt * math.sin(w - 0.6)
        for a in ('al_', 'ar_'):
            k[a + 'ab'] += 3.5 * bebt * math.sin(w - 0.3) + 4.0 * zittert * math.sin(1.9 * w)
        k['fl_hub'] += 5.0 * bebt * math.sin(w - 1.0) + 4.0 * zittert * math.sin(1.9 * w)
    p = abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.4, 1.9), (2.2, 0.35), (b + 3.6, 0.5), (b + 4.4, 2.6), (b + 5.4, 1.7)], zusatz)
    haelt = huelle(t, b + 0.70, b + 1.30, b + 3.35, b + 3.95)
    if haelt > 0.0:                                             # die linke Hand liegt am Bauch, auch wenn sie sich kruemmt
        fig._legen(p, p.ort)
        starr = fig.starr('spine')
        r = starr.to_quaternion()
        zeigt, innen = r @ V((-0.96, -0.12, 0.10)).normalized(), r @ V(BAUCH_INNEN)
        greifen(fig, p, 1, starr @ V(BAUCH) - zeigt * 0.07, haelt, r @ V((0.95, 0.10, -0.35)), tuple(zeigt), tuple(innen), fig.arm_punkte(1), knick=30)
    return p


# =============================================================================
# Fluegel putzen
# =============================================================================

ELLBOGEN = (0.0, -1.0, -0.6)
PUTZT = [(3.10, 0.95), (4.20, 0.95), (5.30, 1.15)]          # Beginn und Dauer der Striche von der Wurzel zur Spitze


def _hand_links(fig):
    """Punkte der linken Hand samt Schuh, fuer _verformen."""
    if _flaeche.get('hand_fig') is not fig:
        namen = [g.name for g in fig.koerper.vertex_groups]
        wahl = np.array([bool(v.groups) and namen[max(v.groups, key=lambda g: g.weight).group] in ('hand.L', 'hand2.L', 'hand3.L') for v in fig.koerper.data.vertices])
        _flaeche.update(hand_fig=fig, hand_ganz=_teil(fig, wahl))      # nicht 'hand': das ist der Schuh aus _flaechen()
    return _flaeche['hand_ganz']


@mit_haenden
def fee_preen(fig, t, dauer):
    """Landet, holt den rechten Fluegel nach vorn und streicht ihn mit der linken Hand dreimal glatt, von der Wurzel zur Spitze; sieht ihn an,
    laesst ihn los und schuettelt beide Fluegel aus."""
    stand = dict(beide(seit=0.05, vor=0.02, aus=20, knie=22))
    stand.update(r_vor=-0.05, l_vor=0.05)
    locker = arme('r', ab=22, vor=-6, dreh=22, beuge=24, hand_knick=-6)
    ruhig = arme('l', ab=24, vor=30, dreh=40, beuge=60, hand_knick=0)
    wendet = dict(dreh=-14, becken_dreh=-8, kopf_dreh=-34, kopf_nick=0, kopf_seit=-6, x=0.030, seit=2)
    keys = landen(1.40, tief=-0.055, stand=stand) + [
        (0.70, arme(ab=48, vor=0, dreh=4, beuge=20)),
        (1.40, dict(FLUEGEL_AN, x=0.0, y=0.0, vor=0, kopf_nick=4)),
        (2.10, dict(z=-0.012, vor=2, x=0.0, dreh=0, becken_dreh=0, seit=0, kopf_dreh=0, kopf_seit=0, **dict(locker, **ruhig))), (2.10, FLUEGEL_RUHT),
        (2.80, dict(wendet, z=-0.016, vor=2, **ruhig)), (6.60, dict(wendet, z=-0.016, vor=2, **dict(locker, **ruhig))),
        # sieht ihn sich noch einmal an, dann ausschuetteln
        (6.95, dict(kopf_seit=10, kopf_dreh=-36)), (7.30, dict(kopf_seit=10, kopf_dreh=-36, dreh=-10)),
        (7.85, dict(z=-0.06, vor=10, x=0.0, dreh=0, becken_dreh=0, seit=0, kopf_dreh=0, kopf_seit=0, kopf_nick=8, fl_mitte=54, fl_weite=8, fl_hub=-6, **arme(ab=26, vor=2, dreh=18, beuge=26))),
        (8.15, dict(z=0.0, vor=-4, kopf_nick=-8, fl_mitte=36, fl_weite=20, fl_hub=6, **arme(ab=40, vor=-8, dreh=6, beuge=16))),
        (9.00, dict(z=-0.004, vor=-3, kopf_nick=-6, fl_mitte=36, fl_weite=20, fl_hub=4, **arme(ab=38, vor=-6, dreh=8, beuge=18))),
        (9.00, stand), (9.45, dict(vor=6, kopf_nick=6)), (9.80, dict(vor=-4, kopf_nick=-12, **arme(ab=58, vor=0, dreh=0, beuge=16))), (9.80, stand), (10.5, dict(fl_mitte=38, fl_weite=28)),
    ] + abheben(9.42)
    keys += hand((0.70, 3, 6), (1.40, 13, 30), (2.40, 6, 4), (6.70, 6, 4), (7.90, 14, 34), (8.25, 2, 0), (8.90, 5, 10), (9.45, 13, 32), (9.90, 1, -4), (10.7, 10, 24))
    vorn = huelle(t, 2.05, 2.75, 7.15, 7.80)
    streicht = max([huelle(t, a - 0.10, a + 0.10, a + d - 0.10, a + d + 0.12) for a, d in PUTZT])

    def zusatz(k):
        for a, d in PUTZT:
            u = min(1.0, max(0.0, (t - a) / d))
            k['dreh'] -= 5.0 * math.sin(math.pi * u) ** 2
            k['kopf_nick'] -= 7.0 * math.sin(math.pi * u) ** 2
            k['x'] -= 0.012 * math.sin(math.pi * u) ** 2
    p = abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.4, 1.9), (2.1, 0.3), (7.6, 0.4), (8.1, 4.2), (8.8, 4.0), (9.3, 2.4), (10.4, 1.7)], zusatz)
    # weiter nach vorn geholt schnitte er durch Schulter und Nacken (gemessen am 2026-12-26)
    fluegel_stellen(p, -1, (6.0 - 5.0 * streicht, 0.0), (-18.0 + 6.0 * streicht, 14.0), anteil=vorn)
    an = huelle(t, 2.45, 3.05, 6.45, 7.15)
    if an > 0.0:
        weit = fluss([(2.45, 0.42)] + [q for a, d in PUTZT for q in ((a, 0.42), (a + d, 0.80))] + [(7.15, 0.55)], t)
        ab = 0.012 + 0.070 * (1.0 - streicht)
        fig._legen(p, p.ort)
        b = fig.sk.data.bones['wing_up.R']
        starr = fig.starr('wing_up.R')
        w = math.radians(44.0)
        laengs = V((-math.cos(w), 0.0, math.sin(w)))
        ort = starr @ (b.head_local + laengs * 0.50 * weit)
        r = starr.to_quaternion()
        aussen, innen = r @ laengs, r @ V((0.0, -1.0, 0.0))
        zeigt = (aussen + V((-0.5, 0.0, 0.0))).normalized()
        # Die Hand folgt dem Unterarm, ihre Spitze zeigt also schraeg gegen den Fluegel: so weit abheben, dass der naechste Punkt
        # der Hand gerade anliegt (ab) und sie nicht hindurchsticht
        teil = _hand_links(fig)
        zuvor = {n: q.copy() for n, q in p.W.items()}
        hub = 0.045 + ab
        for _ in range(4):
            p.W = {n: q.copy() for n, q in zuvor.items()}
            greifen(fig, p, 1, ort + innen * hub - zeigt * 0.09, 1.0, ELLBOGEN, tuple(zeigt), tuple(-innen), fig.arm_punkte(1), knick=30)
            fig._legen(p, p.ort)
            nah = min((V(q) - ort).dot(innen) for q in _verformen(fig, p, teil) + np.array(fig.h0 + p.ort))
            hub += ab - nah
        p.W = zuvor                                             # erst jetzt eingeblendet, sonst spraenge der Arm am Anfang und Ende
        greifen(fig, p, 1, ort + innen * hub - zeigt * 0.09, an, ELLBOGEN, tuple(zeigt), tuple(-innen), fig.arm_punkte(1), knick=30)
        p.anliegend = {1: an}
    return p


# =============================================================================
# Ruhe, Teil 3 (der ruhige): laesst sich im Schweben sinken und wieder tragen
# =============================================================================

RUHE_C = 8.0                    # Dauer: 12 Fluegelschlaege


def _senke(u, spaet=0.0):
    """0 .. 1 .. 0 ueber den Teil, steht an beiden Enden still; spaet: um so viel (Anteil) kommt der Hoechstwert spaeter."""
    return 0.5 - 0.5 * math.cos(2 * math.pi * (u - spaet * math.sin(math.pi * u) ** 2))


def fee_idle_c(fig, t, dauer):
    """Teil 3 der Ruhe (Nutzervorgabe 2026-12-24, keine Handlung): sie sinkt ein paar Zentimeter und wird wieder getragen, der Kopf neigt
    sich dabei weich nach rechts unten; Arme, Beine und zuletzt die Hand-Schuhe folgen verzoegert. Das Pendeln aus idle laeuft darunter
    weiter, an den Enden genauso schnell wie dort (gang), in der Mitte langsamer und halb so weit."""
    u = t / dauer
    gang = u + (dauer / IDLE - 1.0) / (2 * math.pi) * math.sin(2 * math.pi * u)
    w = 2 * math.pi * gang
    mehr = 1.0 - 0.5 * _senke(u)
    tief, folgt = _senke(u), _senke(u, 0.07)
    schlaege = round(SCHLAG * dauer)
    dreh = fluss([(0.0, 0.0), (0.6, 0.0), (3.7, -11.0), (4.9, -11.5), (7.6, 0.0), (dauer, 0.0)], t)
    senkt = fluss([(0.0, 0.0), (0.9, 0.0), (4.3, 1.0), (7.8, 0.0), (dauer, 0.0)], t)
    a = {1: mehr * math.sin(w), -1: mehr * math.sin(w + 0.7) + (1.0 - mehr) * math.sin(0.7)}
    p = pose(rumpf(vor=-2 + 1.5 * mehr * math.sin(w) + 1.5 * tief, dreh=0.3 * dreh, seit=-1.5 * senkt,
                   kopf_dreh=dreh, kopf_nick=-2 + 2 * mehr * math.sin(w) + 8.0 * senkt, kopf_seit=-5.0 * senkt),
             *[F.arm(s, ab=16 + 3 * a[s] + 3.0 * _senke(u, z), vor=6 + 4 * a[s] - 2.0 * _senke(u, z), dreh=34, beuge=18 + 5 * a[s] + 2.0 * _senke(u, z), hand_knick=-10)
               for s, z in ((1, 0.05), (-1, 0.09))],
             F.bein(1, vor=5 + 4 * mehr * math.sin(w) - 2.0 * folgt, ab=3, knie=8 + 5 * mehr * math.sin(w) + 4.0 * folgt, fuss=-50),
             F.bein(-1, vor=-5 - 4 * mehr * math.sin(w) - 2.0 * folgt, ab=3, knie=30 - 6 * mehr * math.sin(w) + 4.0 * folgt, fuss=-46),
             F.schlag(schlaege * u + F.RUHE_PH, weite=22.0 - 4.0 * _senke(u, -0.10) + 4.0 * _senke(u, 0.10)),
             hoch=F.SCHWEBE + 0.022 * mehr * math.sin(w) - 0.042 * tief + 0.005 * math.sin(2 * math.pi * schlaege * u))
    p = ruhehand(fig, P(p), gang)
    for s, z in ((1, 0.09), (-1, 0.13)):                    # beim Sinken bleiben die Hand-Schuhe zurueck, beim Steigen haengen sie nach
        hand_stellen(p, s, *(g * (_senke(u, z + n) - _senke(u, -z)) for g, n in ((5.0, 0.0), (6.0, 0.03), (7.0, 0.06))))
    return fuesse_woelben(fig, p, gang, mehr, 4.5 * (folgt - _senke(u, -0.07)))


WEITERE = [('idle_c', fee_idle_c, RUHE_C), ('arabesque', fee_arabesque, 11.0), ('tumble', fee_tumble, 9.8), ('sneak', fee_sneak, 11.6), ('preen', fee_preen, 11.2)]      # haengt menue.py an die Clips der Feenkoenigin an
