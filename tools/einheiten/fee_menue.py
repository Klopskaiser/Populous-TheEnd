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
 *_aus: Fuss und *_knie: Knie nach aussen gedreht. Die Huefthoehe z ist gegen den
Stand mit gestreckten Beinen gemessen; reicht ein Bein nicht bis zum Fuss, sinkt der Koerper (_bein).

Ganze Figur zuletzt: flug hebt sie, px / py schieben sie, gier dreht sie um den Punkt (achse_x, achse_y).
"""
import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector

import bewegung as B
import fee_clips as F
from bewegung import X, Z, P, pose, rumpf
from menue_clips import fee_idle, huelle

V = Vector
IDLE = 12.0                 # Dauer des Idle (menue.CLIPS)
SCHLAEGE = 18               # Fluegelschlaege im Idle (Nutzervorgabe 2026-12-24: schneller; vorher 8)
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


KNICK = 34.0                    # so weit streckt sich der Fuss im Schweben gegen das gestreckte Schienbein (Grad)
WOELBUNG = 17.0                 # und so weit neigt sich danach erst der Mittelfuss, dann der Ballen weiter


def neigung(g):
    """Neigung (Grad, + = Spitze nach unten) eines Knochens mit der Drehung g in der Welt."""
    v = g @ V((0.0, -1.0, 0.0))
    return math.degrees(math.atan2(-v.z, -v.y))


def fuesse_woelben(fig, p, mehr=0.0):
    """Streckt die Fuesse im Schweben in einem Bogen statt als Brett: der Knoechel nur so weit, wie es das Schienbein erlaubt (bei
    gebeugtem Knie lockerer), den Rest uebernehmen Mittelfuss und Ballen. mehr: Grad zusaetzlich, fuer etwas Leben im Idle."""
    for e in ('.L', '.R'):
        schien = neigung(fig.G(p, 'shin' + e))
        w = schien + KNICK - 0.5 * max(0.0, schien) + 0.5 * mehr
        for n in ('foot', 'arch', 'toe'):
            p.W[n + e] = B.q([(X, w)])
            w += WOELBUNG + 0.5 * mehr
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


def _schuh(m, s, fuss, mitte, zeh, aus):
    """Lage der Schuhspitze und des tiefsten Punkts gegen den Knoechel."""
    g = m[s]
    rf, rm, rz = (B.q([(X, -w), (Z, aus * s)]) for w in (fuss, mitte, zeh))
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
    gh = p.L['hips']
    ort = V((k['x'], k['y'], k['z']))
    lang = (fig.l1 + fig.l2) * 0.9985
    knoechel, gelenk, bein = {}, {}, {}
    for s, a in ((1, 'l_'), (-1, 'r_')):
        rel, tief = _schuh(m, s, k[a + 'fuss'], _mitte(k, a), k[a + 'zeh'], k[a + 'aus'])
        sp = m[s]['spitze'] + V((s * k[a + 'seit'], -k[a + 'vor'], 0.0))
        knoechel[s] = V((sp.x - rel.x, sp.y - rel.y, k[a + 'hoch'] - tief))
        gelenk[s] = fig.h0 + gh @ (fig.J0[s] - fig.h0)
    schub = {1: V(), -1: V()}
    hoch = ort.z
    for _ in range(4):                      # der Schub des Fusses haengt vom Schienbein ab und umgekehrt
        ort.z = hoch
        for s in (1, -1):
            d = knoechel[s] - schub[s] - gelenk[s] - ort
            zuviel = -d.z - math.sqrt(max(0.0, lang * lang - d.x * d.x - d.y * d.y))
            ort.z -= 0.004 * math.log1p(math.exp(min(60.0, zuviel / 0.004)))     # weich, damit das Knie nicht einrastet
        for s, a in ((1, 'l_'), (-1, 'r_')):
            bein[s] = _bein(fig, s, knoechel[s] - schub[s] - gelenk[s] - ort, gh, k[a + 'knie'])
            fuss = B.q([(X, -k[a + 'fuss']), (Z, k[a + 'aus'] * s)])
            schub[s] = bein[s][1] @ fuss_schub(bein[s][1].inverted() @ fuss)
    for s, a, e in ((1, 'l_', '.L'), (-1, 'r_', '.R')):
        p.W['foot' + e] = B.q([(X, -k[a + 'fuss']), (Z, k[a + 'aus'] * s)])
        p.W['thigh' + e], p.W['shin' + e] = bein[s]
        p.W['arch' + e] = B.q([(X, -_mitte(k, a)), (Z, k[a + 'aus'] * s)])
        p.W['toe' + e] = B.q([(X, -k[a + 'zeh']), (Z, k[a + 'aus'] * s)])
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
    l_vor=0.0, l_seit=0.0, l_hoch=0.0, l_fuss=-50.0, l_zeh=-50.0, l_aus=0.0, l_knie=4.0,
    r_vor=0.0, r_seit=0.0, r_hoch=0.0, r_fuss=-46.0, r_zeh=-46.0, r_aus=0.0, r_knie=4.0,
    al_ab=16.0, al_vor=6.0, al_dreh=34.0, al_beuge=18.0, al_udreh=0.0, al_hand_dreh=0.0, al_hand_kipp=0.0, al_hand_knick=-10.0,
    ar_ab=16.0 + 3 * math.sin(0.7), ar_vor=6.0 + 4 * math.sin(0.7), ar_dreh=34.0, ar_beuge=18.0 + 5 * math.sin(0.7), ar_udreh=0.0,
    ar_hand_dreh=0.0, ar_hand_kipp=0.0, ar_hand_knick=-10.0,
    fl_mitte=40.0, fl_weite=22.0, fl_hub=0.0, schlag=F.RUHE_PH)
RUHE['ar_ab'], RUHE['ar_vor'], RUHE['ar_beuge'] = (c + a * -math.sin(-0.7) for c, a in ((16.0, 3), (6.0, 4), (18.0, 5)))

GRAD = 0.5235                   # so weit steht sie auf der Buehne vom Betrachter weggedreht (ShamanStage.TURN)


# =============================================================================
# Winken
# =============================================================================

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
    ]
    an = huelle(t, 1.55, 1.95, 4.35, 4.80)
    w = 2 * math.pi * (t - 1.75) / 0.62                                     # ein Hin und Her in 0,62 s

    def zusatz(k):
        k['ar_beuge'] += -4 * an + 19 * an * math.sin(w)
        k['ar_hand_kipp'] += 13 * an * math.sin(w - 0.9)                     # der Hand-Schuh kommt etwas nach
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
    hinten = dict(r_seit=0.02, r_vor=vor - 0.17, r_aus=48, r_knie=40)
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
        (2.72, dict(l_fuss=-44, l_zeh=-6)),                                     # rollt ueber den Ballen hinauf
        (2.92, dict(spitze, x=0.0, y=0.0, vor=0, dreh=-4, kopf_nick=-2)),
        (3.00, arme(**rund)),
        (3.05, dict(passe, fl_mitte=68, fl_weite=1, fl_hub=-8)),
        (5.00, dict(passe, fl_mitte=68, fl_weite=1, fl_hub=-8)),
        (4.90, arme(**rund)),
        (5.22, dict(spitze, x=0.0, y=0.0, vor=0, dreh=0, kopf_nick=-2, l_knie=22)),
        # Ausfall
        (5.55, dict(r_seit=0.03, r_vor=vor - 0.20, r_hoch=0.0, r_fuss=-46, r_zeh=0, r_aus=40, r_knie=34)),
        (5.50, dict(l_fuss=-44, l_zeh=-6)),
        (5.80, dict(l_fuss=0, l_zeh=0, x=-0.005, y=0.075, z=-0.075)),
        (5.95, dict(vor=-6, kopf_nick=-10, kopf_seit=6, dreh=0)),
        (6.00, dict(arme('l', ab=128, vor=0, dreh=-88, beuge=30, hand_knick=0), **arme('r', **offen))),
        (6.00, dict(fl_mitte=22, fl_weite=6, fl_hub=6)),
        (6.70, dict(r_seit=0.03, r_vor=vor - 0.20, r_fuss=-46, r_zeh=0, r_aus=40, r_knie=34, l_fuss=0, l_zeh=0, x=-0.005, y=0.075, z=-0.080)),
        (6.75, dict(vor=-7, kopf_nick=-11, kopf_seit=6)),
        (6.75, dict(arme('l', ab=130, vor=0, dreh=-88, beuge=30, hand_knick=0), **arme('r', **offen))),
        (6.80, dict(fl_mitte=22, fl_weite=6, fl_hub=6)),
        # verneigt sich
        (7.55, dict(vor=20, becken_vor=10, kopf_nick=20, kopf_seit=0, z=-0.105, y=0.100, **arme(ab=52, vor=0, dreh=6, beuge=20, hand_knick=-8))),
        (7.80, dict(vor=20, becken_vor=10, kopf_nick=20, z=-0.105, y=0.100, fl_mitte=56, fl_weite=6)),
        (8.30, dict(vor=0, becken_vor=0, kopf_nick=-2, z=-0.03, y=0.070, **arme(ab=34, vor=0, dreh=12, beuge=22))),
        (8.30, dict(links, r_seit=0.03, r_vor=vor - 0.20, r_aus=40, r_knie=34)),
        (8.55, dict(vor=6, kopf_nick=6)),
        (8.60, dict(fl_mitte=36, fl_weite=30, fl_hub=0)),
        (8.90, dict(vor=-4, kopf_nick=-12, **arme(ab=58, vor=0, dreh=0, beuge=16))),
        (9.60, dict(fl_mitte=38, fl_weite=28)),
        (8.90, dict(links, r_seit=0.03, r_vor=vor - 0.20, r_aus=40, r_knie=34)),
    ] + abheben(8.55)

    def zusatz(k):
        k['gier'] = 0.0 if t >= DREHUNG[-1][0] else fluss(DREHUNG, t)
        k['achse_x'], k['achse_y'] = 0.0, 0.0
        if DREHUNG[1][0] < t < DREHUNG[-1][0]:
            k['kopf_dreh'] += _blick(k['gier'])
    return abspielen(fig, t, dauer, keys, [(0.7, 1.6), (1.45, 1.9), (2.1, 0.35), (8.0, 0.4), (8.65, 2.6), (9.5, 1.7)], zusatz)
