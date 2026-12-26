# -*- coding: utf-8 -*-
"""Einlagen der Lamia im Kampagnenmenue (seit 2026-12-24, geladen von menue.py): Gaehnen mit ausgehaktem Kiefer, Drohen,
Schlangentanz, Schwanzpflege, Sprungfeder und Zubiss (seit 2026-12-26).

Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (RUHE nennt alle), weich durchlaufen mit fee_menue.fluss. Alle Clips
beginnen und enden in RUHE, das ist die Haltung, mit der lamia_idle beginnt.

Schwanz: stamm() fuehrt den stehenden Teil, wenn die Huefte wandert (gleiche Laenge, die Schnecke bleibt liegen); ende_linie() formt das
freie Ende ab s_ab Metern: s_hoch richtet es auf, s_haken biegt die Spitze, s_wild laesst eine seitliche Welle hindurchlaufen,
s_quer / s_tiefe winden es vom Betrachter gesehen quer und in die Tiefe, etwas vom Rumpf weggelehnt (Schlangentanz).
Schwanzpflege: das freie Ende laeuft als Bogen fester Laenge zu einem Ziel (bogen())."""
import json
import math

import bpy
import numpy as np
from mathutils import Vector

import bewegung as B
import lamia_clips as L
import lamia_zopf
from bewegung import P, X, Y, Z, pose, rumpf
from fee_menue import fluss
from menue_clips import greifen, huelle, lidachsen, stufe

V = Vector
ARM = dict(ab=16.0, vor=9.0, dreh=16.0, beuge=36.0, udreh=0.0, knick=-8.0, hdreh=0.0, kipp=0.0)      # wie lamia_idle bei t = 0


def arm(wer, werte=None, **w):
    return {'a%s_%s' % (s, n): x for n, x in dict(werte or {}, **w).items() for s in wer}


RUHE = dict(
    x=0.0, y=0.0, z=0.0, b_dreh=0.0, b_vor=0.0, b_seit=0.0,
    vor=2.0, dreh=0.0, seit=0.0, h_nick=1.0, h_dreh=0.0, h_seit=0.0, k_nick=0.0, k_dreh=0.0, k_seit=0.0,
    maul=0.0, hak=0.0, hak_quer=0.0, fang=0.0, lid=0.0, zunge=0.0,
    s_ab=1.92, s_hoch=24.42, s_haken=36.3, s_gerade=0.2475, s_dreh=0.0, s_wild=0.0, s_quer=0.0, s_tiefe=0.0, s_zitter=0.0,
    **arm('lr', ARM))

HAK = V((0.0, -0.020, -0.012))          # so weit rutscht der ausgehakte Kiefer nach vorn und unten (Ruhehaltung, Meter)


def lesen(keys, t, dauer):
    aus = {}
    for name, r in RUHE.items():
        punkte = sorted((z, k[name]) for z, k in keys if name in k)
        aus[name] = fluss([(0.0, r)] + punkte + [(dauer, r)], t)
    return aus


# =============================================================================
# Schwanz
# =============================================================================

FEST = 1.00             # ab hier liegt die Schnecke wie gebaut


def _hermite(p0, d0, p1, d1, n):
    return L.kurve(p0, d0, p1, d1, n)


def _laenge(pk):
    return sum((b - a).length for a, b in zip(pk, pk[1:]))


def bogen(p0, t0, p1, t1, lang, n=60, lo=0.05, hi=6.0):
    """Bogen von p0 (Richtung t0) nach p1 (Richtung t1) mit der Laenge `lang`; der Schwung waechst, bis sie stimmt.
    n + 1 Punkte in gleichem Abstand."""
    for _ in range(26):
        h = 0.5 * (lo + hi)
        if _laenge(_hermite(p0, t0 * h, p1, t1 * h, 40)) < lang:
            lo = h
        else:
            hi = h
    pk = _hermite(p0, t0 * lo, p1, t1 * lo, 160)
    weg = np.concatenate([[0.0], np.cumsum([(b - a).length for a, b in zip(pk, pk[1:])])])
    ziel = np.linspace(0.0, weg[-1], n + 1)
    a = np.array([tuple(q) for q in pk])
    return [V(q) for q in np.stack([np.interp(ziel, weg, a[:, k]) for k in range(3)], axis=1)]


_ST = {}


def stamm(fig, p):
    """Wie L.ruhelinie, aber fuer weite Wege der Huefte: der Stamm behaelt seine Laenge und biegt sich."""
    r = L.ruhe()
    ds = r['ds']
    m = int(round(FEST / ds))
    wo, gh = L.wurzel(fig, p)
    g0 = r['gel'][0]
    t1 = (r['pk'][m + 1] - r['pk'][m - 1]).normalized()
    if not _ST:
        t0 = (r['pk'][2] - r['pk'][0]).normalized()
        _ST.update(t0=t0, lang=_laenge(r['pk'][:m + 1]))
        _ST['ruhe'] = bogen(r['pk'][0], t0, r['pk'][m], t1, _ST['lang'], m)
    neu = bogen(wo + gh @ (r['pk'][0] - g0), gh @ _ST['t0'], r['pk'][m], t1, _ST['lang'], m)
    pk = [a + (b - c) for a, b, c in zip(r['pk'], neu, _ST['ruhe'])] + [q.copy() for q in r['pk'][m + 1:]]
    hw = [(gh @ h).lerp(h, stufe(0.0, FEST, i * ds)) for i, h in enumerate(r['hw'])]
    return pk, hw


WELLE = 0.80            # Laenge der Welle im Schlangentanz (Meter)


def ende_linie(pk, hw, k, t):
    """Das freie Ende ab k['s_ab']; dieselbe Rechnung wie L.formen, dazu die seitliche Welle."""
    r = L.ruhe()
    ds, m, ende = r['ds'], r['m'], r['lang']
    ab = k['s_ab']
    i1 = max(r['auf'], int((ab - 0.22) / ds))
    pk, hw = pk[:i1 + 1], hw[:i1 + 1]
    phi, ort = r['phi'][i1], pk[-1].copy()
    for i in range(i1 + 1, m + 1):
        s = i * ds
        el = k['s_hoch'] * stufe(ab, ab + 0.20, s) - k['s_haken'] * stufe(ende - 0.22, ende - 0.02, s)
        ka = 1.0 - k['s_gerade'] * stufe(ab - 0.05, ab + 0.15, s)
        kb = k['s_dreh'] / 0.2 * (stufe(ab - 0.2, ab - 0.1, s) - stufe(ab - 0.1, ab, s)) * 2.0
        phi += (r['k0'][i] * ka + math.radians(kb)) * ds
        pit = r['pit'][i] + math.radians(el)
        frei = stufe(ab + 0.05, ab + 0.45, s)
        w = k['s_wild'] * frei * math.sin(2 * math.pi * ((s - ab) / 0.95 - k.get('takt', 0.0)))
        w += k['s_zitter'] * stufe(ende - 0.42, ende - 0.05, s) * math.sin(2 * math.pi * (6.0 * t - 3.0 * (s - ab)))
        w = math.radians(w)
        c = math.cos(pit)
        d = V((c * math.cos(phi), c * math.sin(phi), math.sin(pit))) * math.cos(w) + V((-math.sin(phi), math.cos(phi), 0.0)) * math.sin(w)
        if k['s_quer']:
            an = stufe(ab + 0.08, ab + 0.40, s)
            ph = 2 * math.pi * ((s - ab) / WELLE - k.get('takt', 0.0))
            for achse, w in ((V((1.0, 0.0, 0.0)), k['s_quer'] * (math.sin(ph) + 0.30)), (V((0.0, 1.0, 0.0)), k['s_tiefe'] * (math.cos(ph) - 0.35))):
                achse = (achse - d * achse.dot(d)).normalized()
                w = math.radians(w * an)
                d = d * math.cos(w) + achse * math.sin(w)
        ort = ort + d * ds
        ort.z = max(ort.z, r['rv'][i])
        pk.append(ort.copy())
        hw.append(None)
    return pk, hw


# =============================================================================
# Haltung
# =============================================================================

def oberkoerper(k, t, dauer):
    k = dict(k)
    atem = 0.5 - 0.5 * math.cos(2 * math.pi * max(1, round(dauer / 4.0)) * t / dauer)      # 0 am Anfang und Ende, wie im Idle
    k['vor'] -= 2.2 * atem
    k['k_nick'] += 1.6 * atem
    k['al_ab'] += 1.5 * atem
    k['ar_ab'] += 1.5 * atem
    p = P(pose(L.st(), rumpf(vor=k['vor'], dreh=k['dreh'], seit=k['seit'], becken_dreh=k['b_dreh'], becken_vor=k['b_vor'], becken_seit=k['b_seit'],
                             kopf_nick=k['k_nick'], kopf_dreh=k['k_dreh'], kopf_seit=k['k_seit']),
               {'neck': [(Z, k['h_dreh']), (X, k['h_nick']), (Y, k['h_seit'])]},
               *[B.arm(s, ab=k[a + 'ab'], vor=k[a + 'vor'], dreh=k[a + 'dreh'], beuge=k[a + 'beuge'], udreh=k[a + 'udreh'], hand_knick=k[a + 'knick'],
                       hand_dreh=k[a + 'hdreh'], hand_kipp=k[a + 'kipp']) for s, a in ((1, 'al_'), (-1, 'ar_'))],
               ort=(k['x'], k['y'], k['z'])))
    gesicht(p, k, t)
    return p


def gesicht(p, k, t):
    import lamia_fein
    p.L['jaw'] = B.q([(Z, 420.0 * k['hak_quer']), (X, k['maul'])])
    p.L['fang'] = B.q([(X, -k['fang'])])
    lang = 0.085 * k['zunge']
    p.schub = {'tongue1': V((0.0, -lang, 0.0)), 'jaw': HAK * k['hak'] + V((k['hak_quer'], 0.0, 0.0))}
    p.L['tongue1'] = B.q([(X, -0.6 * k['maul'] * min(1.0, 2.0 * k['zunge']))])
    for j in range(3, 6):
        p.L['tongue%d' % j] = B.q([(X, min(1.0, 1.5 * k['zunge']) * (4.0 + 20.0 * math.sin(2 * math.pi * (3.6 * t - 0.13 * j))))])
    achsen = lidachsen(lamia_fein.MASS)
    for e in ('.L', '.R'):
        p.L['lid' + e] = B.q([(achsen[e], k['lid'])])


def schieben(fig, p):
    """Figur.nach: Kiefer und Zunge verschieben (Pose.schub), damit auch Vorschau und Messung sie so sehen."""
    for n in ('jaw', 'tongue1'):
        fig.sk.pose.bones[n].location = fig.ruhe[n].inverted() @ getattr(p, 'schub', {}).get(n, V())
    locke_stellen(fig, p)
    lamia_zopf.stellen(fig, p)


def _winkel(d, seite):
    """Richtung im Brustkorb -> (Neigung, Ausschlag) in Grad: 0 = haengt, 90 = nach vorn, 180 = nach oben, 270 = nach hinten; Ausschlag nach aussen."""
    d = d.normalized()
    return math.degrees(math.atan2(-d.y, -d.z)), math.degrees(math.asin(max(-1.0, min(1.0, d.x * seite))))


def _richten(neigung, ausschlag, seite):
    return B.q([(Y, -ausschlag * seite), (X, -neigung)])


ARM_FREI = 0.068        # Abstand der losen Straehne von der Mittellinie des Oberarms (Meter)


def locke_stellen(fig, p):
    """Die lose Straehne (lamia_fein.locke_binden) folgt der Haut unter ihr; p.locke(u, Neigung, Ausschlag) stellt sie
    anders (u = 0 Ansatz .. 1 Spitze, Winkel wie in _winkel). Gedreht wird nur, ihre Laenge bleibt."""
    sk = fig.sk
    if 'locke' not in sk or 'locke1' not in sk.pose.bones:
        return
    if not hasattr(fig, 'locke_haut'):
        fig.locke_haut = json.loads(sk['locke'])
        fig.locke_j = [sk.data.bones['locke%d' % (k + 1)].head_local.copy() for k in range(len(fig.locke_haut) - 1)]
        fig.locke_j.append(sk.data.bones['locke%d' % (len(fig.locke_haut) - 1)].tail_local.copy())
    bpy.context.view_layer.update()
    namen = {n for w in fig.locke_haut for n in w} | {'neck'}
    m = {n: sk.pose.bones[n].matrix @ sk.data.bones[n].matrix_local.inverted() for n in namen}
    ziel = [sum((m[n] @ q * x for n, x in w.items()), V((0.0, 0.0, 0.0))) for q, w in zip(fig.locke_j, fig.locke_haut)]
    e = '.L' if fig.locke_j[0].x > 0 else '.R'          # der Oberarm schiebt sie weg, statt hineinzufahren
    a, b = (sk.pose.bones['upper_arm' + e].matrix @ V((0.0, y, 0.0)) for y in (0.0, sk.data.bones['upper_arm' + e].length))
    schub = [V((0.0, 0.0, 0.0)) for _ in ziel]
    for k in range(3, len(ziel)):
        u = min(1.0, max(0.0, (ziel[k] - a).dot(b - a) / (b - a).length_squared))
        q = ziel[k] - (a + (b - a) * u)
        if q.length < ARM_FREI:                         # an der Mittellinie 0: kein Seitenwechsel im Sprung
            schub[k] = q.normalized() * min(0.022, ARM_FREI - q.length) * stufe(0.0, 0.045, q.length)
    for _ in range(3):                                  # auf die Nachbarn verteilt, sonst knickt sie
        schub = [(schub[max(0, k - 1)] + schub[k] * 2.0 + schub[min(len(schub) - 1, k + 1)]) / 4.0 for k in range(len(schub))]
    ziel = [q + w for q, w in zip(ziel, schub)]
    seite = 1 if fig.locke_j[0].x > 0 else -1
    grund = m['chest'].to_quaternion()
    zur_brust = grund.inverted()
    n = len(ziel) - 1
    glied = [fig.locke_j[k + 1] - fig.locke_j[k] for k in range(n)]
    g_vor, ort = m['neck'].to_quaternion(), m['neck'] @ fig.locke_j[0]
    for k, d in enumerate(glied):
        lauf = (ziel[k + 1] - ziel[k]).normalized()
        ab = ziel[k] - ort                          # zurueck zur Linie, aber nur quer: sonst knickt sie im Zickzack, wo die Haut sich staucht
        w = _winkel(zur_brust @ (lauf + (ab - lauf * ab.dot(lauf)) * (0.5 / d.length)), seite)
        frei = getattr(p, 'locke', None)
        ort = ort + grund @ _richten(*w, seite) @ V((0.0, 0.0, -d.length))      # diese Bahn traegt die Haut
        if frei:
            w = frei((k + 0.5) / n, *w)
        g = grund @ _richten(*w, seite) @ _richten(*_winkel(d, seite), seite).inverted()
        r = fig.ruhe['locke%d' % (k + 1)]
        sk.pose.bones['locke%d' % (k + 1)].rotation_quaternion = r.inverted() @ g_vor.inverted() @ g @ r
        g_vor = g
    bpy.context.view_layer.update()


def fertig(fig, p, pk, hw):
    p.linie = pk
    p.boden = p.passen = False
    return L.anlegen(fig, p, pk, hw)


def zuck(t, zeiten, dauer=0.22):
    """0 .. 1: kurzer Lidschlag."""
    a = max([0.0] + [1.0 - abs(t - z) / (dauer / 2) for z in zeiten])
    return min(1.0, 1.6 * stufe(0.0, 1.0, a))


def zuengeln(t, zeiten, dauer=0.8):
    return max([0.0] + [huelle((t - z) / dauer, 0.0, 0.24, 0.74, 1.0) for z in zeiten if z <= t <= z + dauer])


def halten(von, bis, **w):
    return [(von, w), (bis, w)]


# =============================================================================
# Gaehnen
# =============================================================================

GAEHNEN = [
    (0.7, dict(k_nick=6, lid=12)),
    # streckt sich in die Hoehe, das Schwanzende wird steif
    (2.4, dict(vor=-9, b_vor=-3, h_nick=-13, z=0.028, y=0.015, s_hoch=80, s_haken=8, s_gerade=1.0, s_ab=1.86)),
    (1.5, dict(k_nick=-8, maul=5, lid=50)), (2.9, dict(k_nick=-29, maul=62, hak=1.0, fang=42, lid=70, k_seit=0)),
    *halten(3.1, 4.3, vor=-14, b_vor=-4, h_nick=-15, z=0.034, y=0.020, s_hoch=86, s_haken=0, s_gerade=1.0, s_ab=1.86),
    (3.6, dict(k_nick=-33, maul=66, hak=1.0, fang=46, lid=76, k_seit=6)), (4.3, dict(k_nick=-31, maul=63, hak=1.0, fang=44, lid=76, k_seit=4)),
    (2.1, dict(hak=0.0)), (1.9, dict(fang=0.0)),
    # zu, der Kiefer sitzt noch nicht: links, rechts, zurecht
    (4.9, dict(maul=26, fang=0, lid=62)), (5.2, dict(k_nick=-4, maul=11, hak=0.75, k_seit=0, h_nick=-3)),
    (5.35, dict(hak_quer=0.0)), (5.62, dict(hak_quer=0.0085, maul=7, k_seit=-5, hak=0.65)), (5.80, dict(hak_quer=0.0085)),
    (6.10, dict(hak_quer=-0.0085, maul=10, k_seit=5, hak=0.5)), (6.28, dict(hak_quer=-0.0085)),
    (6.52, dict(hak_quer=0.0045, maul=5, k_seit=-2, hak=0.25)), (6.75, dict(hak_quer=0.0, maul=0, hak=0.0, k_seit=0, k_nick=3)),
    (6.0, dict(lid=20)), (6.9, dict(lid=0)),
    (6.4, dict(vor=2, b_vor=0, h_nick=1, z=0, y=0, s_hoch=34, s_haken=60, s_gerade=0.35, s_ab=1.92)),
    # Arme: erst angewinkelt nach hinten gedehnt, dann nach aussen weggestreckt
    *[(z, arm('lr', **w)) for z, w in ((1.5, dict(ab=48, vor=-6, dreh=-8, beuge=112, knick=0)), (2.7, dict(ab=72, vor=-16, dreh=-30, beuge=104, knick=6)),
                                      (3.7, dict(ab=84, vor=-20, dreh=-34, beuge=46, knick=-14)), (4.4, dict(ab=80, vor=-18, dreh=-30, beuge=40, knick=-14)),
                                      (5.7, dict(ab=30, vor=2, dreh=4, beuge=34, knick=-8)))],
]


def lamia_yawn(fig, t, dauer):
    k = lesen(GAEHNEN, t, dauer)
    beben = huelle(t, 2.9, 3.4, 4.0, 4.4)                       # am hoechsten Punkt zittert sie leicht
    k['maul'] += 1.6 * beben * math.sin(2 * math.pi * 4.6 * t)
    k['s_zitter'] = 5.0 * beben
    k['zunge'] = zuengeln(t, (7.15,))
    k['lid'] = max(k['lid'], 76.0 * zuck(t, (7.6,)))
    p = oberkoerper(k, t, dauer)
    return fertig(fig, p, *ende_linie(*stamm(fig, p), k, t))


# =============================================================================
# Drohen
# =============================================================================

LAUER = dict(y=0.115, z=-0.175, b_vor=-7, vor=-6, h_nick=20, k_nick=-14)
DROHEN = [
    (0.5, dict(k_dreh=0)),
    (1.7, dict(LAUER, b_dreh=-5, dreh=-6, s_ab=1.76, s_hoch=80, s_haken=10, s_gerade=0.9, maul=14, fang=10)),
    (3.3, dict(LAUER, y=0.130, z=-0.190, b_dreh=-5, dreh=-6, s_ab=1.76, s_hoch=82, s_haken=10, s_gerade=0.9, maul=18, fang=14)),
    (1.9, dict(x=0.0, k_seit=0, h_seit=0)), (2.35, dict(x=0.030, h_seit=5, k_seit=-5)), (2.95, dict(x=-0.030, h_seit=-5, k_seit=5)), (3.35, dict(x=0.0, h_seit=0, k_seit=0)),
    # ausholen, zubeissen, zuschnappen
    (3.72, dict(y=0.150, z=-0.200, b_vor=-9, vor=-11, h_nick=24, k_nick=-15, maul=22, fang=20, b_dreh=-3, dreh=-3)),
    (3.92, dict(x=-0.045, y=-0.215, z=-0.120, b_vor=17, vor=24, h_nick=-13, k_nick=-32, maul=56, hak=0.5, fang=40, b_dreh=0, dreh=0)),
    (3.72 + 0.001, dict(hak=0.0)),
    (4.04, dict(x=-0.045, y=-0.225, z=-0.122, b_vor=18, vor=26, h_nick=-15, k_nick=-22, maul=8, hak=0.0, fang=0)),
    (4.30, dict(x=-0.045, y=-0.205, z=-0.118, b_vor=16, vor=23, h_nick=-13, k_nick=-20, maul=0)),
    (3.70, dict(s_dreh=0)), (3.95, dict(s_dreh=-46)), (5.0, dict(s_dreh=-46)), (6.0, dict(s_dreh=0)),         # das Schwanzende weicht dem Biss aus
    # langsam zurueck in die Lauer, dann richtet sie sich auf
    (5.5, dict(x=0.0, y=0.050, z=-0.090, b_vor=-3, vor=-3, h_nick=10, k_nick=-6, b_dreh=0, dreh=0, k_dreh=0)),
    (4.2, dict(s_ab=1.76, s_hoch=78, s_haken=20, s_gerade=0.9)), (5.8, dict(s_ab=1.84, s_hoch=55, s_haken=70, s_gerade=0.6)),
    *[(z, arm('lr', **w)) for z, w in ((1.7, dict(ab=46, vor=22, dreh=-12, beuge=100, knick=14)), (3.3, dict(ab=50, vor=20, dreh=-14, beuge=104, knick=14)),
                                      (3.72, dict(ab=54, vor=6, dreh=-16, beuge=100, knick=14)), (3.95, dict(ab=44, vor=-34, dreh=-6, beuge=34, knick=-6)),
                                      (4.3, dict(ab=42, vor=-30, dreh=-4, beuge=34, knick=-6)), (5.5, dict(ab=26, vor=8, dreh=10, beuge=56, knick=0)))],
]


def lamia_threat(fig, t, dauer):
    k = lesen(DROHEN, t, dauer)
    k['s_zitter'] = 17.0 * huelle(t, 1.2, 1.7, 3.70, 3.95) + 12.0 * huelle(t, 4.35, 4.6, 5.0, 5.5)         # die Spitze rasselt
    k['zunge'] = zuengeln(t, (2.05, 4.95), 0.75)
    k['lid'] = 76.0 * zuck(t, (6.2,)) + 12.0 * huelle(t, 0.8, 1.5, 3.4, 3.8)                               # schmale Augen
    p = oberkoerper(k, t, dauer)
    return fertig(fig, p, *ende_linie(*stamm(fig, p), k, t))


# =============================================================================
# Zubiss
# =============================================================================

# Flach ueber den Windungen: der Rumpf liegt fast waagerecht, Hals und Kopf richten sich daraus wieder auf die Beute
# (y und z ausgemessen: tiefer oder weiter vorn schneidet der Stamm in die Schnecke)
FLACH = dict(y=0.070, z=-0.215, b_vor=35, vor=44, h_nick=-38, k_nick=-31, s_ab=1.86, s_hoch=20, s_haken=34, s_gerade=0.4)
# Gespannt: Huefte zurueck, Ruecken hohl, Hals nach vorn gefaltet
GESPANNT = dict(x=0.0, y=0.140, z=-0.080, b_vor=-9, vor=-12, h_nick=30, k_nick=-15, h_seit=0, k_seit=0, b_dreh=0, dreh=0, seit=0, k_dreh=0, h_dreh=0)
BISS = 4.62             # die Kiefer schliessen sich
ZUBISS = [
    # sieht die Beute und sinkt
    (0.45, dict(k_nick=0, h_nick=1, lid=0)), (0.75, dict(k_nick=9, h_nick=5)), (0.6, dict(y=0, z=0, b_vor=0, vor=2)),
    (1.95, FLACH),
    # pirscht: der Koerper gleitet hin und her, der Kopf bleibt auf der Beute
    (1.85, dict(x=0.0, dreh=0, b_dreh=0, h_dreh=0, k_dreh=0)), (2.35, dict(x=0.040, dreh=7, b_dreh=5, h_dreh=-8, k_dreh=-7)), (2.95, dict(x=-0.040, dreh=-7, b_dreh=-5, h_dreh=8, k_dreh=7)),
    (3.05, dict(FLACH, y=0.060, z=-0.222)),
    # spannt sich zum S, haelt still
    (3.85, GESPANNT), (4.30, dict(GESPANNT, y=0.150, z=-0.088, vor=-14, h_nick=34, k_nick=-16)),
    (4.30, dict(maul=0, hak=0, fang=0)),
    # schnellt vor
    (4.47, dict(x=-0.030, y=-0.170, z=-0.115, b_vor=8, vor=24, h_nick=-14, k_nick=-38, maul=62, hak=1.0, fang=46)),
    (4.56, dict(y=-0.250, z=-0.165, b_vor=18, vor=34, h_nick=-18, k_nick=-34, maul=58, hak=0.9, fang=46)),
    (BISS, dict(x=-0.035, y=-0.265, z=-0.180, b_vor=25, vor=33, h_nick=-14, k_nick=-20, maul=12, hak=0.2, fang=34)),
    # haelt fest und ruettelt
    (4.80, dict(x=-0.035, y=-0.255, z=-0.180, b_vor=24, vor=32, h_nick=-12, k_nick=-16, maul=9, hak=0.0, fang=30, k_seit=0, h_seit=0, dreh=0)),
    (4.95, dict(k_seit=9, h_seit=5, dreh=5)), (5.13, dict(k_seit=-9, h_seit=-5, dreh=-5)), (5.31, dict(k_seit=6, h_seit=3, dreh=3)), (5.50, dict(k_seit=0, h_seit=0, dreh=0)),
    (5.55, dict(x=-0.030, y=-0.235, z=-0.170, b_vor=22, vor=29, h_nick=-10, k_nick=-14, maul=9, fang=26)),
    # richtet sich genuesslich auf, der Kopf legt sich zurueck und schluckt
    (6.75, dict(x=0.0, y=0.020, z=0.012, b_vor=-3, vor=-7, h_nick=-9, k_nick=-19, maul=3, fang=0)), (6.2, dict(maul=8)),
    (7.55, dict(y=0.022, z=0.014, b_vor=-3, vor=-7, h_nick=-9, k_nick=-17, maul=0, k_seit=0)),
    (8.35, dict(y=0.0, z=0.0, b_vor=0, vor=1, h_nick=1, k_nick=4, k_seit=8, k_dreh=6)), (9.10, dict(k_seit=7, k_dreh=5, k_nick=3)),
    # das Schwanzende: ruhig beim Pirschen, steif beim Spannen, weicht dem Stoss aus, wippt zuletzt zufrieden
    (3.85, dict(s_ab=1.76, s_hoch=80, s_haken=8, s_gerade=0.95)), (4.40, dict(s_ab=1.76, s_hoch=82, s_haken=8, s_gerade=0.95)), (4.62, dict(s_ab=1.76, s_hoch=46, s_haken=10, s_gerade=0.9)), (5.6, dict(s_ab=1.76, s_hoch=52, s_haken=30, s_gerade=0.8)),
    (7.3, dict(s_ab=1.84, s_hoch=60, s_haken=95, s_gerade=0.5)), (8.3, dict(s_ab=1.86, s_hoch=52, s_haken=80, s_gerade=0.45)),
    (4.30, dict(s_dreh=0)), (4.60, dict(s_dreh=-46)), (5.7, dict(s_dreh=-46)), (6.9, dict(s_dreh=0)),
    *[(z, arm('lr', **w)) for z, w in ((0.6, ARM), (1.95, dict(ab=44, vor=2, dreh=-10, beuge=96, knick=10)), (3.05, dict(ab=46, vor=0, dreh=-10, beuge=98, knick=10)),
                                      (3.85, dict(ab=42, vor=6, dreh=-10, beuge=96, knick=12)), (4.30, dict(ab=44, vor=0, dreh=-10, beuge=98, knick=12)),
                                      (4.55, dict(ab=48, vor=-40, dreh=-6, beuge=30, knick=-6)), (5.5, dict(ab=44, vor=-34, dreh=-4, beuge=34, knick=-6)),
                                      (6.75, dict(ab=26, vor=6, dreh=8, beuge=52, knick=0)), (8.6, ARM))],
]


def lamia_strike(fig, t, dauer):
    """Zubiss: sinkt flach ueber ihre Windungen und pirscht, der Kopf bleibt auf der Beute; faltet sich zum S, schnellt vor und beisst zu,
    ruettelt, richtet sich langsam auf, schluckt und leckt sich die Lippen."""
    k = lesen(ZUBISS, t, dauer)
    k['zunge'] = zuengeln(t, (1.80, 2.70), 0.75) + zuengeln(t, (8.05,), 0.95)
    k['s_zitter'] = 8.0 * huelle(t, 3.5, 3.9, 4.35, 4.5) + 5.0 * huelle(t, 7.2, 7.6, 8.4, 8.9)
    schluckt = [huelle(t, z, z + 0.20, z + 0.24, z + 0.52) for z in (6.62, 7.18)]       # zwei Schlucke: der Kiefer hebt sich, der Hals gibt nach
    k['h_nick'] += 5.0 * sum(schluckt)
    k['k_nick'] -= 5.0 * sum(schluckt)
    k['z'] -= 0.008 * sum(schluckt)
    k['lid'] = max(14.0 * huelle(t, 0.9, 1.6, 3.9, 4.3), 34.0 * huelle(t, BISS - 0.02, BISS + 0.10, 5.5, 6.0),
                   62.0 * huelle(t, 6.0, 6.7, 7.6, 8.3), 76.0 * zuck(t, (9.2,)))
    p = oberkoerper(k, t, dauer)
    return fertig(fig, p, *ende_linie(*stamm(fig, p), k, t))


# =============================================================================
# Schlangentanz
# =============================================================================

TAKT = 2.6              # eine Welle vom Kopf bis in die Schwanzspitze


def lamia_dance(fig, t, dauer):
    """Eine Welle laeuft vom Kopf durch Hals, Brust, Lende und Huefte in das aufgerichtete Schwanzende; die Arme schlaengeln mit,
    in der Mitte steigen sie ueber den Kopf."""
    keys = [
        (1.8, dict(s_ab=1.72, s_hoch=80, s_haken=10, s_gerade=0.95)), (dauer - 2.0, dict(s_ab=1.72, s_hoch=80, s_haken=10, s_gerade=0.95)),
        *[(z, arm('lr', **w)) for z, w in ((1.8, dict(ab=72, vor=16, dreh=-12, beuge=40, knick=0)), (dauer * 0.36, dict(ab=76, vor=16, dreh=-14, beuge=42, knick=0)),
                                          (dauer * 0.54, dict(ab=126, vor=14, dreh=-20, beuge=52, knick=0)), (dauer * 0.66, dict(ab=124, vor=14, dreh=-20, beuge=52, knick=0)),
                                          (dauer * 0.82, dict(ab=70, vor=16, dreh=-10, beuge=40, knick=0)))],
    ]
    k = lesen(keys, t, dauer)
    a = huelle(t, 0.2, 1.9, dauer - 2.1, dauer - 0.2)
    w = lambda spaeter: a * math.sin(2 * math.pi * (t / TAKT - spaeter))
    k['k_seit'] += 9 * w(0.0)
    k['k_dreh'] += 9 * w(0.10)
    k['h_seit'] += 10 * w(0.08)
    k['seit'] += 17 * w(0.22)
    k['dreh'] += 7 * w(0.30)
    k['b_seit'] += -11 * w(0.30)
    k['b_dreh'] += 7 * w(0.42)
    k['x'] += 0.070 * w(0.36)
    k['y'] += -0.020 * a * math.sin(4 * math.pi * (t / TAKT - 0.30))
    k['z'] += -0.030 * a * (0.5 - 0.5 * math.cos(4 * math.pi * (t / TAKT - 0.36)))
    k['vor'] += -3.0 * a
    k['h_nick'] += -3.0 * a
    k['s_quer'], k['s_tiefe'] = 50.0 * a, 22.0 * a             # Nutzervorgabe 2026-12-24: das Ende in der Luft windet sich sichtbar mit
    k['takt'] = t / TAKT - 0.62
    for seite, e in ((1, 'al_'), (-1, 'ar_')):                  # die Welle laeuft aus der Schulter in die Hand
        k[e + 'ab'] += 17 * seite * w(0.22)
        k[e + 'beuge'] += 20 * seite * w(0.36)
        k[e + 'knick'] += 17 * seite * w(0.50)
        k[e + 'vor'] += 8 * seite * w(0.30)
    k['lid'] = 42.0 * huelle(t, 1.2, 2.2, dauer - 2.6, dauer - 1.6)      # halb geschlossen, versunken
    k['zunge'] = zuengeln(t, (dauer * 0.60, dauer - 1.25))
    p = oberkoerper(k, t, dauer)
    return fertig(fig, p, *ende_linie(*stamm(fig, p), k, t))


# =============================================================================
# Schwanzpflege
# =============================================================================

LOS = 1.32              # ab hier hebt sich der Schwanz und kommt zu ihr
WICKEL = [              # Schwanzspitze (Ort) und ihre Laufrichtung
    (0.0, None, None),
    (1.0, (0.44, -0.36, 0.48), (0.30, -0.10, 0.95)),
    (2.3, (0.360, -0.390, 0.690), (0.90, 0.10, -0.35)),
    (7.2, (0.360, -0.390, 0.690), (0.90, 0.10, -0.35)),
    # entwischt nach oben, tanzt vor ihrer Nase und legt sich wieder ab
    (7.6, (0.300, -0.560, 1.040), (0.60, -0.30, 0.75)),
    (8.3, (0.020, -0.600, 1.060), (-0.65, -0.10, 0.70)),
    (8.8, (0.240, -0.580, 1.090), (0.65, -0.10, 0.70)),
    (9.9, (0.460, -0.280, 0.540), (0.30, 0.10, 0.95)),
    (11.5, None, None),
]
SCHOSS = dict(s=2.16, ort=(-0.200, -0.360, 0.640), lauf=(0.85, -0.25, 0.45))       # hier liegt der Schwanz quer vor ihr, solange sie ihn haelt
TIEF = dict(z=-0.220, y=0.060, b_vor=6, vor=20, h_nick=8, k_nick=16)              # Nutzervorgabe 2026-12-24: sie bueckt sich und hat mehr Schwanz vor sich
PFLEGE = [
    (1.2, dict(k_nick=12, k_dreh=12, h_nick=6, z=-0.07)), (2.4, dict(TIEF, k_dreh=2, seit=-2)),
    (3.0, dict(k_dreh=-8, k_seit=-5)), (4.7, dict(k_dreh=16, k_seit=5)), (5.2, dict(k_dreh=-7, k_seit=-5)), (6.9, dict(k_dreh=17, k_seit=6)),
    (7.2, dict(TIEF, seit=-2, maul=0)),
    (7.7, dict(k_nick=-4, h_nick=-2, k_dreh=14, k_seit=0, vor=-4, b_vor=0, seit=0, z=-0.080, y=0.075, maul=17)), (8.35, dict(k_nick=-6, k_dreh=-7, maul=9)), (8.8, dict(k_nick=-5, k_dreh=12, maul=4)),
    (9.9, dict(z=-0.01, y=0.0, k_nick=6, k_dreh=20, h_nick=3, vor=2, maul=0)), (10.7, dict(k_nick=2, k_dreh=8)),
    # beide Arme vorn, bis die Haende am Schwanz liegen
    *[(z, arm('lr', **w)) for z, w in ((2.0, dict(ab=20, vor=14, dreh=14, beuge=62, knick=0)), (7.2, dict(ab=20, vor=14, dreh=14, beuge=62, knick=0)),
                                      (7.75, dict(ab=34, vor=18, dreh=4, beuge=70, knick=-4)), (8.7, dict(ab=26, vor=12, dreh=10, beuge=54, knick=-6)))],
    (8.25, arm('l', ab=30, vor=46, dreh=4, beuge=52)),               # greift noch einmal danach
]


def _spitze(t, ruhe_ort, ruhe_lauf):
    """Ort und Laufrichtung der Schwanzspitze und wie weit die Linie noch die der Ruhe ist."""
    werte = [(z, tuple(ruhe_ort) if o is None else o, tuple(ruhe_lauf) if d is None else d) for z, o, d in WICKEL]
    ort = V([fluss([(z, o[k]) for z, o, _ in werte], t) for k in range(3)])
    lauf = V([fluss([(z, d[k]) for z, _, d in werte], t) for k in range(3)]).normalized()
    ort.x += 0.012 * huelle(t, 7.45, 7.75, 8.9, 9.5) * math.sin(2 * math.pi * 2.2 * t)
    return ort, lauf, 1.0 - huelle(t, 0.0, 1.4, 9.6, 11.5)


HALT, STRICH = 2.26, (2.36, 2.72)          # Stellen am Schwanz (Meter ab der Wurzel): hier haelt die rechte, dort streicht die linke Hand
TRAGEN = dict(her=(0.04, 0.10, -0.03), griff=dict(finger=(0.15, -0.80, -0.55), flaeche=(-0.38, -0.58, 0.70), pol=(-0.6, 0.5, -0.6), laengs=0.150, weg=0.101))
STREICHEN = dict(finger=(-0.10, -0.95, -0.25), flaeche=(0.0, 0.10, -1.0), pol=(0.5, 0.5, -0.6), 
                 mass=[(2.36, 0.150, 0.095), (2.54, 0.142, 0.087), (2.72, 0.118, 0.052)])        # Stelle, laengs, weg: duenn wird er ganz umfasst, dick zwischen den Klauenspitzen gehalten)


def auflegen(fig, p, s, ziel, lauf, anteil, finger, flaeche, pol, laengs, weg, knick=20.0):
    """Legt die Handflaeche der Seite s quer an den Schwanz (Mitte `ziel`, Laufrichtung `lauf`). laengs / weg: so weit liegt die
    Schwanzmitte vom Handgelenk zu den Klauen hin und vor der Handflaeche."""
    if anteil <= 0.0:
        return
    e = '.L' if s > 0 else '.R'
    punkte = fig.arm_punkte(s)
    f = punkte[4]
    innen = (V((f.z, 0, -f.x)) * s).normalized()
    alt = {n: p.W.get(n + e) for n in ('upper_arm', 'forearm', 'hand')}

    def zurueck():
        for n, w in alt.items():
            if w is None:
                p.W.pop(n + e, None)
            else:
                p.W[n + e] = w
    a, b = (V(q) - lauf * lauf.dot(V(q)) for q in (finger, flaeche))
    a.normalize()
    b.normalize()
    finger, flaeche = V(a), V(b)
    for _ in range(3):                          # die Hand folgt dem Unterarm: Handgelenk so setzen, dass die Flaeche trifft
        greifen(fig, p, s, ziel - a * laengs - b * weg, 1.0, pol, finger, flaeche, punkte, knick)
        g = p.W['hand' + e]
        a, b = (g @ f).normalized(), (g @ innen).normalized()
        zurueck()
    greifen(fig, p, s, ziel - a * laengs - b * weg, anteil, pol, finger, flaeche, punkte, knick)


def lamia_tail(fig, t, dauer):
    """Holt sich das Schwanzende in die rechte Hand und streicht mit der linken zweimal zur Spitze; dann entwischt es ihr, wippt vor
    ihrer Nase und legt sich wieder hin."""
    k = lesen(PFLEGE, t, dauer)
    k['zunge'] = zuengeln(t, (4.7, 9.0))
    k['lid'] = 76.0 * zuck(t, (2.6, 7.65, 10.0)) + 26.0 * huelle(t, 2.8, 3.4, 6.9, 7.25)
    p = oberkoerper(k, t, dauer)
    innen = 7.0 * huelle(t, 6.4, 7.1, 7.9, 8.8)      # der rechte Unterarm schwingt hier dicht an der losen Straehne vorbei
    if innen > 0.0:
        p.locke = lambda u, neigung, ausschlag: (neigung, ausschlag - innen * stufe(0.10, 0.55, u))
    r = L.ruhe()
    ds, m = r['ds'], r['m']
    ruhe, hw = ende_linie(*stamm(fig, p), k, t)
    i0 = int(LOS / ds)
    n = m - i0
    t0 = (ruhe[i0 + 1] - ruhe[i0 - 1]).normalized()
    ende, lauf = ruhe[-1], (ruhe[-1] - ruhe[-5]).normalized()
    ort, richtung, rest = _spitze(t, ende, lauf)
    grund = bogen(ruhe[i0], t0, ende, lauf, n * ds, n)
    neu = bogen(ruhe[i0], t0, ort, richtung, n * ds, n)
    quer = huelle(t, 0.9, 2.3, 7.2, 7.8)
    if quer > 0.0:                              # in zwei Boegen: vom Boden in den Schoss und von dort zur Spitze
        c = int(SCHOSS['s'] / ds) - i0
        mitte, ml = V(SCHOSS['ort']), V(SCHOSS['lauf']).normalized()
        doppelt = bogen(ruhe[i0], t0, mitte, ml, c * ds, c)[:-1] + bogen(mitte, ml, ort, richtung, (n - c) * ds, n - c)
        neu = [a.lerp(b, quer) for a, b in zip(neu, doppelt)]
    frei = [b + (a - g) * rest for a, b, g in zip(ruhe[i0:], neu, grund)]
    for i, q in enumerate(frei):
        q.z = max(q.z, r['rv'][i0 + i])
    pk = ruhe[:i0] + frei
    fertig(fig, p, pk, hw[:i0] + [None] * len(frei))
    j = _gelenke(fig, p)
    ab = np.linspace(0, r['lang'], L.N + 1)
    stelle = lambda s: V([float(np.interp(s, ab, j[:, c])) for c in range(3)])
    richt = lambda s: (stelle(s + 0.05) - stelle(s - 0.05)).normalized()
    # rechts haelt, links streicht: aufsetzen, ziehen, abheben, noch einmal
    traegt = huelle(t, 1.4, 2.1, 7.35, 7.8)
    if traegt > 0.0:
        auflegen(fig, p, -1, stelle(HALT) + V(TRAGEN['her']) * (1.0 - huelle(t, 2.2, 2.65, 6.95, 7.25)), richt(HALT), traegt, **TRAGEN['griff'])
    streicht = huelle(t, 1.6, 2.3, 7.25, 7.7)
    if streicht > 0.0:
        s = fluss([(3.0, STRICH[0]), (4.7, STRICH[1]), (5.2, STRICH[0]), (6.9, STRICH[1])], t)
        hoch = (0.075 + 0.055 * (1.0 - huelle(t, 2.4, 3.0, 7.0, 7.4))) * (1.0 - huelle(t, 2.65, 3.05, 4.65, 4.9) - huelle(t, 4.98, 5.25, 6.80, 7.05))
        griff = {n: w for n, w in STREICHEN.items() if n != 'mass'}
        griff.update({n: float(np.interp(s, *np.array(STREICHEN['mass'])[:, (0, i)].T)) for i, n in ((1, 'laengs'), (2, 'weg'))})
        auflegen(fig, p, 1, stelle(s) + V((0.0, 0.0, hoch)), richt(s), streicht, **griff)
    return p


# =============================================================================
# Sprungfeder
# =============================================================================

RING = ((0.0, 0.165), (0.8, 0.155), (1.5, 0.130), (2.8, 0.125))      # Halbmesser der engen Wicklung je Stelle: unten ist der Schwanz duenner
FEDER_AUF = 17.0        # so viel steiler (Grad) laufen die Windungen, wenn die Feder ganz gestreckt ist
AB, FALL, STOSS = 3.05, 6.5, 0.36      # Absprung (s), Schwerkraft (m/s2, ruhiger als echt), Dauer des Abstosses
G_AUF, G_LAND = 1.0, 0.80              # Streckung beim Absprung und beim Aufsetzen
SETZEN = dict(hoehe=0.80, daempfung=1.9, takt=4.2)                     # gefederte Landung: Hoehe der Schwanzwurzel, auf die sie sich beruhigt
_FD = {}


def _richtungen(pk):
    """Laufrichtung am Boden (fortlaufend) und Steigung je Punkt einer Linie (Bogenmass)."""
    a = np.array([tuple(q) for q in pk])
    d = np.gradient(a, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    return np.unwrap(np.arctan2(d[:, 1], d[:, 0])), np.arcsin(np.clip(d[:, 2], -1, 1))


def _tangenten(phi, pit):
    c = np.cos(pit)
    return np.stack([c * np.cos(phi), c * np.sin(phi), np.sin(pit)], axis=1)


def _feder_masse(fig):
    """Einmalig: Ruhelinie als Richtungen, Lage der Unterseite und die ganz zusammengedrueckte Feder."""
    if _FD:
        return _FD
    r = L.ruhe()
    ds, m = r['ds'], r['m']
    s = np.arange(m + 1) * ds
    rv = np.array(r['rv'])
    k = lesen([], 0.0, 1.0)
    p = oberkoerper(k, 0.0, 1.0)
    pk, hw = ende_linie(*stamm(fig, p), k, 0.0)
    phi, pit = _richtungen(pk)
    fertig(fig, p, pk, hw)
    # Unterseite je Knochen als Winkel gegen "unten" um die Laufrichtung: gilt so auch fuer die gewickelte Linie
    mitten, winkel = [], []
    ab = 0.0
    for i in range(L.N):
        lang, d, n, _ = r['kn'][i]
        w = p.W['tail%d' % (i + 1)]
        t, n = w @ d, w @ n
        f = math.atan2(t.y, t.x)
        seite = V((-math.sin(f), math.cos(f), 0.0))
        winkel.append(math.atan2(n.dot(seite), n.dot(seite.cross(t))))
        mitten.append(ab + 0.5 * lang)
        ab += lang
    psi = np.interp(s, mitten, np.unwrap(winkel))
    # gestapelte Windungen: jede liegt auf der naechsten, die letzte am Boden
    z = rv.copy()
    ring = np.interp(s, *np.array(RING).T)
    dreh = np.concatenate([[0.0], np.cumsum(ds / ring[1:])])
    for i in range(m, -1, -1):
        n = int(np.searchsorted(dreh, dreh[i] + 2 * math.pi))
        if n <= m:
            z[i] = max(z[i], z[n] + 1.10 * (rv[n] + rv[i]))
    kern = np.hanning(25)
    z = np.convolve(np.pad(z, 12, mode='edge'), kern / kern.sum(), mode='valid')
    flach = np.arcsin(np.clip(np.gradient(z, ds), -0.9, 0.9))
    oben = np.array([stufe(0.0, 0.46, x) for x in s])
    eng = math.radians(-86.0) * (1 - oben) + flach * oben
    fuss = np.array([stufe(0.10, 0.45, x) * (1 - stufe(1.75, 2.35, x)) for x in s])       # die letzte Windung bleibt flach liegen
    _FD.update(ring=ring, s=s, rv=rv, phi=phi, pit=pit, psi=psi, eng=eng, fuss=fuss, hoehe=_tiefe(phi, pit, rv, ds))
    return _FD


def _linie(phi, pit, ds):
    t = _tangenten(phi, pit)
    return np.concatenate([[[0.0, 0.0, 0.0]], np.cumsum(0.5 * (t[1:] + t[:-1]) * ds, axis=0)])


def _tiefe(phi, pit, rv, ds):
    """So hoch liegt die Schwanzwurzel ueber dem Boden, wenn die Linie ihn gerade beruehrt."""
    return float(-(_linie(phi, pit, ds)[:, 2] - rv).min())


def _stapeln(phi, pit, f, ds):
    """Beim Einrollen schiebt sich das Schwanzende unter die Schnecke: wo Windungen uebereinander liegen, hebt die untere die obere an."""
    s, rv = f['s'], f['rv']
    ru = np.array(L.ruhe()['ru'])
    kern = np.hanning(31)
    kern /= kern.sum()
    for _ in range(3):
        q = _linie(phi, pit, ds)
        z0 = q[:, 2] - (q[:, 2] - rv).min()
        z = z0.copy()
        weit = np.hypot(q[:, None, 0] - q[None, :, 0], q[:, None, 1] - q[None, :, 1]) / (ru[:, None] + ru[None])
        hub = (rv[:, None] + rv[None]) * np.sqrt(np.clip(1.0 - weit * weit, 0.0, 1.0)) * 1.04
        gilt = (hub > 0.0) & (s[None] > s[:, None] + 0.45)
        for i in range(len(s) - 1, -1, -1):
            j = gilt[i]
            if j.any():
                z[i] = max(z[i], (z[j] + hub[i, j]).max())
        mehr = z - z0
        if mehr.max() < 0.001:
            break
        mehr = np.convolve(np.pad(mehr, 15, mode='edge'), kern, mode='valid')
        pit = np.arcsin(np.clip(np.sin(pit) + np.gradient(mehr, ds), -0.999, 0.9))
    return phi, pit


def _feder(fig, auf, eng, lage=None):
    """Linie der Feder (Richtungen): auf 0 = zusammengedrueckt, 1 = gestreckt; eng 0 = Ruhelage, 1 = ganz gewickelt; lage: so weit
    hat sich das aufgerichtete Schwanzende schon hingelegt."""
    f = _feder_masse(fig)
    ds = L.ruhe()['ds']
    pit = f['eng'] - math.radians(FEDER_AUF) * auf * f['fuss']
    kr = np.cos(pit) / (f['ring'] - 0.010 * auf) * np.array([stufe(0.02, 0.30, x) for x in f['s']])
    phi = math.radians(-128.0) + np.concatenate([[0.0], np.cumsum(0.5 * (kr[1:] + kr[:-1]) * ds)])
    ende = np.array([stufe(1.80, 2.05, x) for x in f['s']])
    we = eng + ((eng if lage is None else lage) - eng) * ende
    phi, pit = f['phi'] + (phi - f['phi']) * eng, f['pit'] + (pit - f['pit']) * we
    return _stapeln(phi, pit, f, ds) if 0.0 < eng < 1.0 else (phi, pit)


def _hoehe(fig, auf, eng=1.0):
    return _tiefe(*_feder(fig, auf, eng), _feder_masse(fig)['rv'], L.ruhe()['ds'])


def _strecken(fig, hoehe):
    """Umkehrung von _hoehe fuer die gewickelte Feder."""
    lo, hi = 0.0, 1.6
    for _ in range(24):
        mi = 0.5 * (lo + hi)
        lo, hi = (mi, hi) if _hoehe(fig, mi) < hoehe else (lo, mi)
    return 0.5 * (lo + hi)


def _flug(fig):
    """Absprung und Landung: Tempo beim Abheben, Flugzeit."""
    if 'dauer' not in _FD:
        _feder_masse(fig)
        h1, h2 = _hoehe(fig, G_AUF), _hoehe(fig, G_LAND)
        v = 1e2 * (_hoehe(fig, _druck(AB)) - _hoehe(fig, _druck(AB - 0.01)))
        dauer = (v + math.sqrt(v * v + 2 * FALL * (h1 - h2))) / FALL
        _FD.update(h1=h1, h2=h2, tempo=v, dauer=dauer, fall=FALL * dauer - v)
    return _FD


def _druck(t):
    """Streckung am Boden bis zum Absprung: einrollen, tief zusammendruecken, losschnellen."""
    if t < AB - STOSS:
        return fluss([(0.0, 0.62), (1.0, 0.50), (2.1, 0.05), (AB - STOSS, 0.0)], t)
    u = min(1.0, (t - AB + STOSS) / STOSS)              # wie eine Feder: am schnellsten in der Mitte, dann traegt sie der Schwung
    return G_AUF * (1 - math.cos(math.radians(120) * u)) / 1.5


def lamia_spring(fig, t, dauer):
    """Sprungfeder: der Schwanz wickelt sich enger, sie sinkt darauf zusammen, schnellt hoch, haengt mit dem ganzen Schwanz in der
    Luft und federt auf den Windungen weich aus. Die Hoehe folgt der Linie: am Boden beruehrt sie ihn immer genau."""
    f = _flug(fig)
    ds = L.ruhe()['ds']
    land = AB + f['dauer']
    eng = huelle(t, 0.55, 2.15, land + 1.25, dauer - 0.75)
    lage = huelle(t, 0.1, 1.0, dauer - 1.2, dauer - 0.1)
    luft = None
    if t < AB:
        auf = _druck(t)
    elif t < land:
        x = t - AB
        luft = f['h1'] + f['tempo'] * x - 0.5 * FALL * x * x
        u = x / f['dauer']
        laenge = (f['h1'] * (2 * u ** 3 - 3 * u * u + 1) + f['tempo'] * f['dauer'] * (u ** 3 - 2 * u * u + u)
                  + f['h2'] * (3 * u * u - 2 * u ** 3) - 0.5 * f['fall'] * f['dauer'] * (u ** 3 - u * u))
        auf = _strecken(fig, laenge - 0.36 * math.sin(math.pi * u) ** 2)          # im Flug zieht sich die Feder wieder zusammen
    else:
        x, e = t - land, SETZEN
        a = f['h2'] - e['hoehe']
        b = (e['daempfung'] * a - f['fall']) / e['takt']
        auf = _strecken(fig, e['hoehe'] + math.exp(-e['daempfung'] * x) * (a * math.cos(e['takt'] * x) + b * math.sin(e['takt'] * x)))
    phi, pit = _feder(fig, auf, eng, lage)
    hoch = AB + 0.5 * f['dauer']
    keys = [
        (1.0, dict(k_nick=12, h_nick=6, k_dreh=10)), (2.1, dict(vor=17, b_vor=3, h_nick=10, k_nick=2, k_dreh=0)), (AB - STOSS, dict(vor=22, b_vor=4, h_nick=12, k_nick=-8, maul=0)),
        (AB, dict(vor=-6, b_vor=-2, h_nick=-8, k_nick=-8, maul=12)), (hoch, dict(vor=-9, b_vor=-2, h_nick=-6, k_nick=-4, maul=26, fang=16)),
        (land, dict(vor=3, b_vor=0, h_nick=5, k_nick=8, maul=12, fang=6)), (land + 0.5, dict(vor=14, b_vor=2, h_nick=6, k_nick=2, maul=0, fang=0)),
        (land + 1.4, dict(vor=1, b_vor=0, h_nick=-2, k_nick=-3, k_dreh=0)), (land + 2.2, dict(k_dreh=-8)),
        *[(z, arm('lr', **w)) for z, w in ((1.0, dict(ab=30, vor=16, dreh=16, beuge=48, knick=-4)), (2.1, dict(ab=38, vor=-14, dreh=10, beuge=62, knick=-6)),
                                          (AB - STOSS, dict(ab=42, vor=-24, dreh=8, beuge=66, knick=-8)), (AB + 0.05, dict(ab=84, vor=26, dreh=-10, beuge=34, knick=6)),
                                          (hoch + 0.05, dict(ab=100, vor=18, dreh=-14, beuge=42, knick=10)), (land, dict(ab=92, vor=14, dreh=-8, beuge=34, knick=10)),
                                          (land + 0.5, dict(ab=58, vor=14, dreh=2, beuge=46, knick=-6)), (land + 1.4, dict(ab=34, vor=12, dreh=10, beuge=44, knick=-8)))],
    ]
    k = lesen(keys, t, dauer)
    k['lid'] = 34.0 * huelle(t, 1.6, 2.3, AB - 0.12, AB) + 76.0 * zuck(t, (0.8, land + 0.35, land + 2.0))
    k['zunge'] = zuengeln(t, (land + 1.5,))
    p = oberkoerper(k, t, dauer)
    pk = _linie(phi, pit, ds)
    boden = _tiefe(phi, pit, f['rv'], ds)
    mitte = pk[60:].mean(axis=0)
    wo, gh = L.wurzel(fig, p)
    if 'mitte' not in f:
        rest = _linie(f['phi'], f['pit'], ds)
        f['mitte'] = rest[60:].mean(axis=0)
    weg = f['mitte'] - mitte                        # die Windungen bleiben, wo die Schnecke liegt
    p.ort = p.ort + V((0.85 * weg[0], 0.85 * weg[1], (luft if luft is not None else boden) - f['hoehe']))
    wo, gh = L.wurzel(fig, p)
    # Richtungen am Ansatz folgen der Huefte
    t3, psi = _tangenten(phi, pit), f['psi']
    seite = np.stack([-np.sin(phi), np.cos(phi), 0 * phi], axis=1)
    unten = np.cross(seite, t3)
    hw = seite * np.sin(psi)[:, None] + unten * np.cos(psi)[:, None]
    linie = [V(q) + wo for q in pk]
    return fertig(fig, p, linie, [V(q) for q in hw])


# =============================================================================
# Ruhe, Teil 2: streicht sich das Haar ueber die Schulter
# =============================================================================

# Lose Straehne (lamia_fein.LOCKE): Neigung und Ausschlag (siehe _winkel) an fuenf Stellen vom Ansatz zur Spitze. Die Neigung laeuft beim
# Zuruecklegen ueber oben (180) nach hinten (360 = haengt hinten), beim Zurueckfallen denselben Weg.
STRAEHNE = [
    (0.9, (32, 26, 8, -4, -6), (0, 0, 0, 0, 0)),
    (1.5, (76, 60, 20, -8, -10), (0, 0, 0, 0, 0)),
    (2.8, (74, 60, 4, -8, -10), (0, 0, 0, 0, 0)),
    (3.35, (100, 78, -10, -8, -6), (2, 4, 4, 4, 4)),                    # hebt sie an, das Ende haengt hinter der Handflaeche herab
    (3.75, (140, 84, -12, -8, -4), (4, 8, 12, 14, 14)),
    (4.08, (195, 165, 118, 84, 62), (10, 30, 46, 48, 42)),               # der Ansatz zuerst, die Spitze rollt nach
    (4.32, (242, 236, 212, 180, 146), (8, 24, 40, 46, 44)),
    (4.60, (270, 284, 300, 300, 288), (2, 10, 20, 28, 30)),
    (4.95, (276, 296, 336, 368, 372), (0, 2, 2, 2, 4)),
    (5.40, (270, 288, 330, 352, 356), (0, 0, 0, 0, 0)),
    (6.75, (270, 288, 330, 352, 356), (0, 0, 0, 0, 0)),
    (7.06, (226, 262, 314, 350, 356), (14, 20, 14, 6, 2)),                # Kopfschuetteln: sie rollt vom Ansatz her wieder nach vorn
    (7.24, (130, 186, 250, 300, 330), (20, 38, 42, 30, 18)),
    (7.41, (62, 102, 172, 236, 280), (14, 32, 46, 48, 40)),
    (7.58, (36, 46, 86, 146, 200), (6, 18, 34, 46, 50)),
    (7.78, (30, 22, 20, 50, 94), (0, 6, 16, 28, 36)),
    (7.98, (36, 30, 0, -14, -6), (0, 0, 4, 8, 12)),
    (8.30, (33, 27, 8, -4, -6), (0, 0, 0, 1, 2)),
]
GREIFT = [(1.6, 0.225), (2.8, 0.150), (3.35, 0.145), (3.75, 0.138)]      # Stelle der Straehne unter der Klaue (Meter ab dem Ansatz)
STELLEN = (0.0, 0.29, 0.58, 0.87, 1.16)                 # wo die fuenf Winkel gelten (1 = Spitze)
LOCKE_SEITE = -1                                        # an der rechten Schulter, die linke Klaue greift hinueber
HAARGRIFF = dict(finger=(-0.82, 0.12, 0.50), flaeche=(0.0, 1.0, 0.10), pol=(0.76, -0.58, -0.48), laengs=0.118, weg=0.052)
BIS = 3.76                                              # so lange fuehrt die Klaue die Straehne
STREICHT = [
    # neigt den Kopf weg und sieht auf die Straehne, sackt dabei etwas in die Huefte
    (1.5, dict(k_dreh=-14, k_nick=9, k_seit=8, h_seit=5, h_dreh=-4, h_nick=3, seit=5, dreh=-5, b_seit=-4, x=0.022, z=-0.022)),
    (2.8, dict(k_dreh=-16, k_nick=5, k_seit=10, h_seit=7, h_dreh=-4, h_nick=0, seit=6, dreh=-4, b_seit=-5, x=0.026, z=-0.026)),
    (3.9, dict(k_dreh=2, k_nick=-6, k_seit=13, h_seit=8, h_dreh=3, h_nick=-5, seit=3, dreh=7, b_seit=-3, x=0.016, z=0.004, vor=-2)),
    # richtet sich auf und sieht den Betrachter an
    (5.0, dict(k_dreh=-9, k_nick=1, k_seit=4, h_seit=2, h_dreh=-6, h_nick=-3, seit=-1, dreh=4, b_seit=0, x=0.0, z=0.010, vor=-2)),
    (6.4, dict(k_dreh=-9, k_nick=3, k_seit=-3, h_seit=-1, h_dreh=-6, h_nick=-2, seit=-2, dreh=2, b_seit=1, x=-0.006, z=0.008, vor=-1)),
    # schuettelt kurz den Kopf, davon rutscht die Straehne wieder nach vorn
    (6.86, dict(k_dreh=-15, k_nick=-3, k_seit=4, h_nick=-5)), (7.16, dict(k_dreh=9, k_nick=13, k_seit=-11, h_seit=-5, h_dreh=2, h_nick=9, seit=-3, dreh=-3, b_seit=0, x=0.0, z=0.0, vor=5)),
    (7.44, dict(k_dreh=-8, k_nick=7, k_seit=5, h_seit=1, h_nick=5)), (7.72, dict(k_dreh=3, k_nick=2, k_seit=-2, h_nick=1, vor=1)),
    # der Schwanz liegt erst ruhig, rollt beim Streichen die Spitze ein und schnellt mit dem Wurf auf
    (1.6, dict(s_hoch=10, s_haken=20, s_gerade=0.10)), (3.2, dict(s_hoch=16, s_haken=95, s_gerade=0.15)),
    (4.3, dict(s_hoch=62, s_haken=5, s_gerade=0.70, s_dreh=-14)), (5.6, dict(s_hoch=50, s_haken=55, s_gerade=0.50, s_dreh=10)),
    (7.0, dict(s_hoch=34, s_haken=60, s_gerade=0.35, s_dreh=0)),
    (3.0, arm('r', ab=20, vor=2, beuge=30)), (5.0, arm('r', ab=19, vor=6, beuge=40)),
]


def straehne_legen(t):
    """p.locke fuer locke_stellen nach STRAEHNE, am Anfang und Ende wie die Haut sie traegt."""
    an = huelle(t, 0.9, 1.6, 8.05, 8.7)
    if an <= 0.0:
        return None
    stellen = [[fluss([(k[0], k[art][i]) for k in STRAEHNE], t) for i in range(5)] for art in (1, 2)]

    def fn(u, neigung, ausschlag):
        n, a = (float(np.interp(u, STELLEN, w)) for w in stellen)
        return neigung + (n - neigung) * an, ausschlag + (a - ausschlag) * an
    return fn


def _straehne_ort(fig, s):
    """Punkt der gestellten Straehne s Meter nach ihrem Ansatz."""
    pb = fig.sk.pose.bones
    for k in range(1, len(fig.locke_j)):
        b = pb['locke%d' % k]
        lang = fig.sk.data.bones[b.name].length
        if s <= lang or k == len(fig.locke_j) - 1:
            return b.matrix @ V((0.0, min(s, lang), 0.0))
        s -= lang


def lamia_idle_b(fig, t, dauer):
    """Teil 2 der Ruhe (Nutzerwahl 2026-12-24): die linke Klaue faehrt an der losen Straehne hoch und legt sie ueber die rechte
    Schulter, dann sieht sie den Betrachter an und zuengelt; beim Aufrichten gleitet das Haar wieder nach vorn."""
    k = lesen(STREICHT, t, dauer)
    k['zunge'] = zuengeln(t, (5.45, 6.35), 0.75)
    k['lid'] = 76.0 * zuck(t, (0.8, 4.35, 7.5)) + 22.0 * huelle(t, 1.2, 2.0, 3.6, 4.2)
    p = oberkoerper(k, t, dauer)
    p.locke = straehne_legen(t)
    fertig(fig, p, *ende_linie(*stamm(fig, p), k, t))
    greift = huelle(t, 0.25, 1.45, BIS + 0.45, 6.0)
    if greift > 0.0:
        if t > BIS:                             # losgelassen: die Hand bleibt, wo sie war, und zieht sich zurueck
            p.locke = straehne_legen(BIS)
        fig._legen(p, p.ort)
        halt, dreh = _straehne_ort(fig, fluss(GREIFT, t)), fig.starr('chest').to_quaternion()
        p.locke = straehne_legen(t)
        weg = V((0.02, -0.09, -0.05)) * (1.0 - stufe(0.7, 1.55, t)) + V((0.03, -0.12, -0.01)) * stufe(BIS - 0.16, BIS + 0.42, t)
        griff = {n: (tuple(dreh @ V(w)) if isinstance(w, tuple) else w) for n, w in HAARGRIFF.items()}
        hoch = (dreh @ V((0.0, 0.0, 1.0)))
        auflegen(fig, p, -LOCKE_SEITE, halt + dreh @ weg, hoch, greift, **griff)
    return p


# =============================================================================
# Ruhe, Teil 3: fixiert den Betrachter
# =============================================================================

KREIS = dict(seit=4.2, vor=6.0, still=0.80, kopf=0.90)       # Neigung des Oberkoerpers (Grad); so weit bleiben Ort und Richtung des Kopfes stehen
FIXIERT = [
    # das Schwanzende legt sich erst flacher hin, hebt sich dann traege mit eingerollter Spitze, streckt sie und sinkt wieder
    (2.0, dict(s_hoch=20, s_haken=36, s_gerade=0.24)), (4.4, dict(s_hoch=40, s_haken=72, s_gerade=0.34)),
    (6.1, dict(s_hoch=46, s_haken=26, s_gerade=0.42)), (7.6, dict(s_hoch=30, s_haken=30, s_gerade=0.29)),
    (3.0, dict(k_seit=0.0)), (5.2, dict(k_seit=-4.0)), (6.6, dict(k_seit=-4.0)),
]


def _kette(fig, p):
    """Drehung von Brust, Hals und Kopf und der Ort des Kopfgelenks (Welt) aus einer Haltung."""
    knochen, g, ort, aus = fig.sk.data.bones, B.q([]), p.ort + fig.sk.data.bones['hips'].head_local, {}
    vor = None
    for n in ('hips', 'spine', 'chest', 'neck', 'head'):
        if vor:
            ort = ort + g @ (knochen[n].head_local - knochen[vor].head_local)
        g = g @ p.L.get(n, B.q([]))
        aus[n] = g.copy()
        vor = n
    return aus, ort


_ROLLE = []


def _ruhig_rollen(fig, p, dauer):
    """L.anlegen liest die Unterseite je Knochen an einem Punkt der Linie ab und springt beim Wiegen zum Nachbarpunkt; dann rollt ein Glied
    in einem Bild um 4 Grad. Hier behaelt jeder Knochen den Punkt, den er in RUHE hat."""
    r = L.ruhe()

    def achsen(q, i):
        w = q.W['tail%d' % (i + 1)]
        return w @ r['kn'][i][1], w @ r['kn'][i][2]

    def quer(h, d):
        return (h - d * h.dot(d)).normalized()
    if not _ROLLE:
        k = lesen([], 0.0, dauer)
        q = oberkoerper(k, 0.0, dauer)
        _, hw = ende_linie(*stamm(fig, q), k, 0.0)
        q = fertig(fig, q, *ende_linie(*stamm(fig, q), k, 0.0))
        for i in range(L.N):
            d, n = achsen(q, i)
            j = max((j for j, h in enumerate(hw) if h is not None and abs(h.dot(d)) < 0.98), key=lambda j: quer(hw[j], d).dot(n))
            _ROLLE.append(j if quer(hw[j], d).dot(n) > 0.999999 else None)
    _, hw = stamm(fig, p)
    for i, j in enumerate(_ROLLE):
        if j is not None:
            d, n = achsen(p, i)
            p.W['tail%d' % (i + 1)] = n.rotation_difference(quer(hw[j], d)) @ p.W['tail%d' % (i + 1)]
    return p


def lamia_idle_c(fig, t, dauer):
    """Teil 3 der Ruhe: der Oberkoerper zieht ueber der Schnecke einen langsamen Kreis (rechts, zurueck, links), der Kopf bleibt dabei fast
    still auf dem Betrachter wie bei einer Schlange, die fixiert; das Schwanzende hebt sich traege und legt sich wieder."""
    zug = dauer / 3                             # Atemzug, etwa wie in lamia_idle
    k = lesen(FIXIERT, t, dauer)
    w = lambda spaeter: 2 * math.pi * stufe(0.0, 1.0, (t - spaeter) / (dauer - 0.6))
    k['seit'] += -KREIS['seit'] * math.sin(w(0.0))
    k['vor'] += -KREIS['vor'] * (0.5 - 0.5 * math.cos(w(0.0)))
    for s, e in ((1, 'al_'), (-1, 'ar_')):      # die Arme haengen und schwingen spaeter nach
        k[e + 'ab'] += -1.6 * s * math.sin(w(0.5))
        k[e + 'vor'] += 2.5 * (0.5 - 0.5 * math.cos(w(0.5)))
    k['lid'] = max(12.0 * huelle(t, 0.8, 2.6, 6.4, 8.4), 76.0 * zuck(t, (2.9, 6.9), 0.34))
    p = oberkoerper(k, t, zug)
    p.L['neck'] = p.L['neck'].copy()
    ruhig = oberkoerper(dict(k, **{n: RUHE[n] for n in ('seit', 'vor')}), t, zug)       # dieselbe Haltung ohne Kreis: hier soll der Kopf bleiben
    g, _ = _kette(fig, p)
    z, wo = _kette(fig, ruhig)
    ziel = g['head'].slerp(z['head'], KREIS['kopf'])
    hals = g['neck'].slerp(z['neck'], 0.6 * KREIS['kopf'])
    p.L['neck'], p.L['head'] = g['chest'].inverted() @ hals, hals.inverted() @ ziel
    ist = _kette(fig, p)[1]
    p.ort = p.ort + V((wo.x - ist.x, wo.y - ist.y, 0.0)) * KREIS['still']
    return _ruhig_rollen(fig, fertig(fig, p, *ende_linie(*stamm(fig, p), k, t)), dauer)


CLIPS = [('idle_c', lamia_idle_c, 9.0), ('yawn', lamia_yawn, 8.5), ('threat', lamia_threat, 7.0), ('tail', lamia_tail, 11.5), ('dance', lamia_dance, 13.0), ('spring', lamia_spring, 8.0), ('strike', lamia_strike, 10.0)]


# =============================================================================
# Pruefung: steckt der Schwanz in sich selbst oder in der Figur?
# =============================================================================

def _gelenke(fig, p):
    r = L.ruhe()
    j = [L.wurzel(fig, p)[0]]
    for i in range(L.N):
        lang, d, _, _ = r['kn'][i]
        j.append(j[-1] + (p.W['tail%d' % (i + 1)] @ d) * lang)
    return np.array([tuple(q) for q in j])


def _querschnitt(fig, p, j, pk, von=0):
    """Abstand der Punkte pk (n, 3) von der Haut des Schwanzes ab Knochen `von` (elliptischer Querschnitt; negativ = darin)."""
    r = L.ruhe()
    a, b = j[von:-1], j[von + 1:]
    ab = b - a
    k = np.clip(((pk[:, None] - a[None]) * ab[None]).sum(2) / (ab * ab).sum(1)[None], 0, 1)
    q = pk[:, None] - a[None] - k[..., None] * ab[None]
    i = (q * q).sum(2).argmin(1)
    z = np.arange(len(pk))
    q, k = q[z, i], k[z, i]
    quer = np.array([tuple(p.W['tail%d' % (von + n + 1)] @ r['kn'][von + n][2]) for n in range(len(a))])
    seite = np.cross(ab / np.linalg.norm(ab, axis=1)[:, None], quer)
    s = (von + i + k) * r['lang'] / L.N
    ab_s = np.arange(r['m'] + 1) * r['ds']
    ru, rv = np.interp(s, ab_s, r['ru']), np.interp(s, ab_s, r['rv'])
    laengs = (q * ab[i]).sum(1) / np.linalg.norm(ab[i], axis=1)       # ungleich 0 nur vor einem Ende: dort als Kappe, sonst zaehlt die ganze Verlaengerung als darin
    rel = np.sqrt(((q * seite[i]).sum(1) / ru) ** 2 + ((q * quer[i]).sum(1) / rv) ** 2 + (laengs / np.minimum(ru, rv)) ** 2) + 1e-6
    return np.linalg.norm(q, axis=1) * (1.0 - 1.0 / rel)


def _abstand(pk, a, b):
    """Abstand der Punkte pk (n, 3) von den Strecken a -> b (m, 3); liefert (n, m)."""
    ab = b - a
    u = np.clip(((pk[:, None] - a[None]) * ab[None]).sum(2) / (ab * ab).sum(1)[None], 0, 1)
    return np.linalg.norm(pk[:, None] - a[None] - u[..., None] * ab[None], axis=2)


def schwanz_messen(fig, clips, log, fps, schritt=3):
    """Je Clip die tiefste Durchdringung des Schwanzes mit sich selbst (Ruhe = 0) und des freien Endes mit Koerper, Armen und Haar."""
    r = L.ruhe()
    ab = np.linspace(0, r['lang'], L.N + 1)
    rad = np.array([min(L.halb('ru', s), L.halb('rv', s)) for s in ab])
    paar = np.abs(ab[:, None] - (ab[:-1] + ab[1:])[None] / 2) > 0.40

    def selbst(j):
        d = _abstand(j, j[:-1], j[1:]) - rad[:, None] - (rad[:-1] + rad[1:])[None] / 2
        return np.where(paar, d, 9.0)
    grund = None
    teile = []
    for n, o in fig.objekte.items():
        gruppen = [g.name for g in o.vertex_groups]
        w = [max(v.groups, key=lambda g: g.weight, default=None) for v in o.data.vertices]
        ok = np.array([g is not None and not gruppen[g.group].startswith('tail') and gruppen[g.group] != 'hips' for g in w])
        if ok.any():
            teile.append((n, o, np.nonzero(ok)[0][::7]))
            hand = np.array([g is not None and gruppen[g.group].startswith('hand') for g in w])
            if hand.any():                      # die Klauen sind duenn: jeden Punkt
                teile.append((n + ' (Haende)', o, np.nonzero(hand)[0]))
    for name, fn, dauer in clips:
        schlimm, eng = (0.0, 0, ''), (0.0, 0, 0)
        for i in range(0, int(round(dauer * fps)) + 1, schritt):
            p = fn(fig, i / fps, dauer)
            p.passen = False
            j = _gelenke(fig, p)
            d = selbst(j)
            if grund is None:
                grund = np.minimum(d, 0.0)
            tief = (d - grund)
            tief = np.where(d < 0, tief, 0.0)
            m = np.unravel_index(tief.argmin(), tief.shape)
            if tief[m] < eng[0]:
                eng = (tief[m], i / fps, ab[m[0]], ab[m[1]])
            fig.setzen(p)
            von = int(np.searchsorted(ab, 1.30))
            for n, o, ix in teile:
                pk = fig._netz(o)[ix]
                nah = pk[(pk > j[von:].min(0) - 0.1).all(1) & (pk < j[von:].max(0) + 0.1).all(1)]
                if len(nah):
                    q = _querschnitt(fig, p, j, nah, von).min()
                    if q < schlimm[0]:
                        schlimm = (q, i / fps, n)
        log('  Schwanz in %s: gegen sich selbst %s; gegen die Figur %s' % (
            name, 'frei' if eng[0] > -0.004 else '%.0f mm tief bei %.2f s (%.2f m an %.2f m)' % ((-1000 * eng[0],) + eng[1:]),
            'frei' if schlimm[0] > -0.004 else '%.0f mm tief bei %.2f s in %s' % (-1000 * schlimm[0], schlimm[1], schlimm[2])))

