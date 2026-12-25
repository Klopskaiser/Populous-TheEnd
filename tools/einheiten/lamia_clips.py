# -*- coding: utf-8 -*-
"""Bewegungen der Lamia (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Nutzervorgabe 2026-12-11: der Schwanz macht die Beinarbeit. Schlaengeln statt Gehen, der Tritt
ist ein Hieb mit dem Schwanz, im Idle bewegt sich der Schwanz; beim Purzeln und im Flug bleibt
er im Bild, darf es aber ausnutzen.

Der Schwanz hat 48 kurze Knochen (tail1 .. tail48, lamia.SCHWANZ_KNOCHEN). Gestellt werden sie
nicht einzeln: ein Clip beschreibt die Mittellinie, der der Schwanz folgen soll (Punkte in der
Welt, ab der Wurzel unter der Huefte), anlegen() legt die Knochenkette darauf. Drei Wege zu
einer Mittellinie:

  ruhelinie() + formen()   die Schnecke der Ruhepose, der Stamm folgt der Huefte; eine Form hebt
                           oder biegt das Ende (Idle, Zaubern, Schlag, Stoss, Hieb, Ertrinken)
  schlaengeln(), sitz()    neu gezogen am Boden (Gehen, Sitzen)
  welle(), rad()           in der Ebene des Koerpers, dreht sich mit ihm (Flug, Leichen, Purzeln)

Was in die Zelle passt (64 x 96 px, 46 px je m): um die Achse 0,65 m, und am Boden nur 0,35 m,
denn was der Kamera naeher liegt, erscheint tiefer und stiesse unter den Zellrand. Weiter
aussen muss der Schwanz angehoben sein: je 10 cm weiter aussen 4 cm hoeher (schale()).
"""
import bisect
import math

from mathutils import Matrix, Vector

import bewegung as B
from bewegung import X, Y, Z, P, pose, arm, rumpf, clip

import lamia

E = 'lamia'
N = lamia.SCHWANZ_KNOCHEN
V = Vector
SE, CE = math.sin(B.KAMERA_HOEHE), math.cos(B.KAMERA_HOEHE)
RUNTER = V((0.0, 0.0, -1.0))
_R = {}


def stufe(a, b, x):
    if b == a:
        return 1.0 if x >= a else 0.0
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# =============================================================================
# Ruhelage des Schwanzes
# =============================================================================

def ruhe():
    """Masse des Schwanzes in der Ruhepose: gel = Gelenke der Knochenkette, kn = je Knochen
    (Laenge, Richtung, Unterseite, Achsen als Matrix); dazu die Mittellinie im Abstand ds ab der
    Wurzel: pk (Punkte), hw (Richtung der Unterseite), ru / rv (halbe Breite / Hoehe), phi (Lauf-
    richtung am Boden, Bogenmass, 0 = nach links, gegen den Uhrzeigersinn von oben), pit
    (Steigung), k0 (Kruemmung am Boden), auf = Index, ab dem der Schwanz am Boden liegt."""
    if _R:
        return _R
    b = lamia.bahn()
    bs = b['s']
    s0 = lamia.SCHWANZ_S0
    lang = bs[-1] - s0
    ver = lamia.VERSATZ

    def wert(feld, s):
        i = min(max(bisect.bisect_right(bs, s), 1), len(bs) - 1)
        k = min(1.0, max(0.0, (s - bs[i - 1]) / (bs[i] - bs[i - 1])))
        a, c = b[feld][i - 1], b[feld][i]
        return a.lerp(c, k) if isinstance(a, Vector) else a + (c - a) * k

    gel = [wert('ort', s0 + lang * k / N) + ver for k in range(N + 1)]
    kn = []
    for k in range(N):
        d = gel[k + 1] - gel[k]
        t = d.normalized()
        h = wert('bauch', s0 + lang * (k + 0.5) / N)
        n = (h - t * h.dot(t)).normalized()
        kn.append((d.length, t, n, Matrix((t, n, t.cross(n))).transposed()))
    m = int(round(lang / 0.01))
    ds = lang / m
    pk = [wert('ort', s0 + i * ds) + ver for i in range(m + 1)]
    phi, pit, k0 = [0.0] * (m + 1), [0.0] * (m + 1), [0.0] * (m + 1)
    for i in range(1, m + 1):
        d = pk[i] - pk[i - 1]
        pit[i] = math.asin(max(-1.0, min(1.0, d.z / d.length)))
        w = math.atan2(d.y, d.x)
        if i > 1:
            while w - phi[i - 1] > math.pi:
                w -= 2 * math.pi
            while w - phi[i - 1] < -math.pi:
                w += 2 * math.pi
        phi[i] = w
    phi[0], pit[0] = phi[1], pit[1]
    for i in range(2, m + 1):
        k0[i] = (phi[i] - phi[i - 1]) / ds
    _R.update(gel=gel, kn=kn, m=m, ds=ds, lang=lang, pk=pk, phi=phi, pit=pit, k0=k0,
              hw=[wert('bauch', s0 + i * ds).normalized() for i in range(m + 1)],
              ru=[wert('ru', s0 + i * ds) for i in range(m + 1)],
              rv=[wert('rv', s0 + i * ds) for i in range(m + 1)],
              auf=int(round((bs[lamia.AUFSETZEN * lamia.BAHN_TEIL] - s0) / ds)),
              mitte=(lamia.SCHNECKE_MITTE[0] + ver.x, lamia.SCHNECKE_MITTE[1] + ver.y))
    return _R


def halb(feld, s):
    """Halbe Breite ('ru') oder Hoehe ('rv') des Schwanzes s Meter hinter der Wurzel."""
    r = ruhe()
    return r[feld][min(max(int(round(s / r['ds'])), 0), r['m'])]


def wurzel(fig, p):
    """Ort der Schwanzwurzel und Drehung der Huefte in der Haltung p."""
    gh = fig.G(p, 'hips')
    return fig.h0 + p.ort + gh @ (ruhe()['gel'][0] - fig.h0), gh


# =============================================================================
# Knochenkette auf eine Mittellinie legen
# =============================================================================

def anlegen(fig, p, pk, hw):
    """Stellt tail1 .. tailN so, dass die Kette der Linie pk folgt (Punkte in der Welt, pk[0] =
    Wurzel). hw nennt je Punkt die Richtung der Unterseite; None heisst: sie dreht sich mit der
    Biegung mit (ohne Verwindung). Ist die Linie zu kurz, laeuft der Rest gerade weiter."""
    r = ruhe()
    gh = fig.G(p, 'hips')
    j = pk[0].copy()
    d_alt, n_alt = gh @ r['kn'][0][1], gh @ r['kn'][0][2]
    i = 1
    for k in range(N):
        lang, _, _, m0 = r['kn'][k]
        i0 = i
        while i < len(pk) and (pk[i] - j).length < lang:
            i += 1
        if i < len(pk):
            a, c = pk[i - 1], pk[i]
            e = c - a
            f = a - j
            qa, qb, qc = e.dot(e), 2 * f.dot(e), f.dot(f) - lang * lang
            t = 1.0
            if qa > 1e-12:
                dis = max(0.0, qb * qb - 4 * qa * qc)
                t = min(1.0, max(0.0, (-qb + math.sqrt(dis)) / (2 * qa)))
            d = (a + e * t - j).normalized()
        else:
            d = (pk[-1] - pk[-2]).normalized() if (pk[-1] - j).length < 1e-4 else (pk[-1] - j).normalized()
            if i0 >= len(pk):
                d = d_alt
        h = hw[min((i0 + i) // 2, len(hw) - 1)]
        n = None
        if h is not None:
            n = h - d * h.dot(d)
            if n.length < 0.15:
                n = None
        if n is None:
            n = d_alt.rotation_difference(d) @ n_alt
            n = n - d * n.dot(d)
        n.normalize()
        p.W['tail%d' % (k + 1)] = (Matrix((d, n, d.cross(n))).transposed() @ m0.transposed()).to_quaternion()
        j = j + d * lang
        d_alt, n_alt = d, n
    return p


def abtasten(pk, ds):
    """Dieselbe Linie mit Punkten im gleichen Abstand ds."""
    aus = [pk[0].copy()]
    rest = ds
    for a, c in zip(pk, pk[1:]):
        lang = (c - a).length
        if lang < 1e-9:
            continue
        ort = 0.0
        while lang - ort >= rest:
            ort += rest
            aus.append(a.lerp(c, ort / lang))
            rest = ds
        rest -= lang - ort
    return aus


def kurve(p0, d0, p1, d1, teile=80):
    """Bogen von p0 (Richtung und Schwung d0) nach p1 (d1)."""
    aus = []
    for i in range(teile + 1):
        t = i / teile
        aus.append(p0 * (2 * t ** 3 - 3 * t * t + 1) + d0 * (t ** 3 - 2 * t * t + t)
                   + p1 * (-2 * t ** 3 + 3 * t * t) + d1 * (t ** 3 - t * t))
    return aus


def stamm_hw(pk, gh):
    """Unterseite am Stamm: zeigt am stehenden Teil nach vorn, am liegenden nach unten."""
    vorn = gh @ V((0.0, -1.0, 0.0))
    hw = []
    for i in range(len(pk)):
        t = (pk[min(i + 1, len(pk) - 1)] - pk[max(i - 1, 0)]).normalized()
        a = stufe(0.35, 0.85, abs(t.z))
        hw.append(vorn * a + RUNTER * (1.0 - a))
    return hw


def schale(q, s):
    """Hebt einen Punkt der Mittellinie so weit an, dass der Schwanz dort nicht unter den
    Zellrand ragt (Regel aus Figur._heben): am Boden ist bis 0,35 m von der Achse Platz."""
    rad = math.hypot(q.x, q.y)
    ru, rv = halb('ru', s), halb('rv', s)
    return rv + max(0.0, (rad - 0.335) / 2.4, (rad + ru - 0.335) / 2.4 - rv)


def melden(was, pk):
    """Schreibt ins Protokoll, wenn die Linie aus der Zelle ragt oder die Figur anhebt."""
    weit = unter = 0.0
    for i, q in enumerate(pk):
        s = i * ruhe()['ds']
        rad = math.hypot(q.x, q.y)
        weit = max(weit, rad + halb('ru', s))
        unter = max(unter, rad * SE - (q.z - halb('rv', s)) * CE - B.RAND_UNTEN,
                    (rad + halb('ru', s)) * SE - q.z * CE - B.RAND_UNTEN)
    if weit > B.ZELL_RADIUS or unter > 0.004:
        lamia.E.log('      %s: Schwanz bis %.2f m von der Achse (Zelle %.2f), hebt die Figur um %.1f cm' % (
            was, weit, B.ZELL_RADIUS, unter / CE * 100))


# =============================================================================
# Die Schnecke der Ruhepose, verformt
# =============================================================================

def ruhelinie(fig, p, fest=0.80):
    """Mittellinie der Ruhepose; der Stamm unter der Huefte folgt ihr (Ort und Drehung), ab
    `fest` Metern hinter der Wurzel liegt der Schwanz wie gebaut."""
    r = ruhe()
    wo, gh = wurzel(fig, p)
    g0 = r['gel'][0]
    pk, hw = [], []
    for i, (q, h) in enumerate(zip(r['pk'], r['hw'])):
        w = stufe(0.0, fest, i * r['ds'])
        if w >= 1.0:
            pk.append(q.copy())
            hw.append(h)
        else:
            pk.append((wo + gh @ (q - g0)).lerp(q, w))
            hw.append((gh @ h).lerp(h, w))
    return pk, hw


class Form:
    """Abweichung von der Ruhelage am Boden, je Punkt der Mittellinie: el = Steigung dazu (Grad),
    ka = Faktor auf die Kruemmung der Schnecke (0 = laeuft gerade weiter), kb = Kruemmung dazu
    (Grad je Meter, + = gegen den Uhrzeigersinn von oben). Die Angaben sind Funktionen der
    Bogenlaenge s in Metern ab der Wurzel (der Schwanz ist 2,76 m lang, am Boden ab 0,91)."""

    def __init__(self, el=None, ka=None, kb=None):
        r = ruhe()
        s = [i * r['ds'] for i in range(r['m'] + 1)]
        self.el = [el(x) if el else 0.0 for x in s]
        self.ka = [ka(x) if ka else 1.0 for x in s]
        self.kb = [kb(x) if kb else 0.0 for x in s]

    def misch(self, o, u):
        f = Form.__new__(Form)
        f.el = [a + (c - a) * u for a, c in zip(self.el, o.el)]
        f.ka = [a + (c - a) * u for a, c in zip(self.ka, o.ka)]
        f.kb = [a + (c - a) * u for a, c in zip(self.kb, o.kb)]
        return f


def form_folge(keys, t):
    """Wie Figur.folge, fuer Formen: keys = [(zeit, Form[, kurve])]."""
    if t <= keys[0][0]:
        return keys[0][1]
    for a, b in zip(keys, keys[1:]):
        if t <= b[0]:
            u = (t - a[0]) / (b[0] - a[0])
            art = b[2] if len(b) > 2 else 'weich'
            if art == 'weich':
                u = u * u * (3 - 2 * u)
            elif art == 'an':
                u = u * u
            elif art == 'aus':
                u = 1 - (1 - u) * (1 - u)
            return a[1].misch(b[1], u)
    return keys[-1][1]


def formen(pk, hw, f):
    """Zieht die Mittellinie ab der ersten Stelle neu, an der die Form von der Ruhe abweicht."""
    r = ruhe()
    ds, m = r['ds'], r['m']
    i1 = next((i for i in range(r['auf'], m + 1) if abs(f.el[i]) > 1e-6 or abs(f.ka[i] - 1.0) > 1e-6 or abs(f.kb[i]) > 1e-6), None)
    if i1 is None:
        return pk, hw
    i1 = max(i1 - 1, r['auf'])
    pk, hw = pk[:i1 + 1], hw[:i1 + 1]
    phi = r['phi'][i1]
    ort = pk[-1].copy()
    for i in range(i1 + 1, m + 1):
        phi += (r['k0'][i] * f.ka[i] + math.radians(f.kb[i])) * ds
        pit = r['pit'][i] + math.radians(f.el[i])
        c = math.cos(pit)
        ort = ort + V((c * math.cos(phi), c * math.sin(phi), math.sin(pit))) * ds
        if ort.z < r['rv'][i]:
            ort.z = r['rv'][i]
        pk.append(ort.copy())
        hw.append(None)
    return pk, hw


def mit_schwanz(fig, p, f, was=''):
    """Haltung p (Oberkoerper) mit der Schnecke in der Form f."""
    pk, hw = formen(*ruhelinie(fig, p), f)
    if was:
        melden(was, pk)
    return anlegen(fig, p, pk, hw)


def lang():
    return ruhe()['lang']


def aufgerichtet(ab, hoch=76.0, haken=110.0, gerade=0.75, dreh=0.0, haken_lang=0.22):
    """Das Schwanzende ab `ab` Metern richtet sich auf: Steigung `hoch` Grad, die Spitze biegt
    sich um `haken` Grad zurueck nach unten (Krummstab). gerade: so weit verliert der
    aufgerichtete Teil die Kruemmung der Schnecke. dreh: schwenkt ihn am Fuss (Grad)."""
    ende = lang()
    return Form(el=lambda s: hoch * stufe(ab, ab + 0.20, s) - haken * stufe(ende - haken_lang, ende - 0.02, s),
                ka=lambda s: 1.0 - gerade * stufe(ab - 0.05, ab + 0.15, s),
                kb=lambda s: dreh / 0.2 * (stufe(ab - 0.2, ab - 0.1, s) - stufe(ab - 0.1, ab, s)) * 2.0)


# =============================================================================
# Bausteine fuer den Oberkoerper
# =============================================================================

def st():
    return B.stand(E)


def arme(ab=14, vor=0, beuge=16, **mehr):
    return pose(arm(1, ab=ab, vor=vor, beuge=beuge, **mehr), arm(-1, ab=ab, vor=vor, beuge=beuge, **mehr))


def hals(nick=0.0, dreh=0.0):
    """Hals mitnehmen (rumpf() stellt nur den Kopf): nick + = nach unten."""
    return {'neck': [(Z, dreh), (X, nick)]}


def beten(hoch=1.0):
    """Beide Haende vor der Brust aneinander (hoch = 0: vor dem Bauch)."""
    return arme(ab=6, vor=34 + 26 * hoch, dreh=44, beuge=74 + 22 * hoch)


# =============================================================================
# Clips
# =============================================================================

def c_stand(fig, e, i, n):
    return P(st())


def c_idle(fig, e, i, n, beten=beten):
    """Andacht: sie legt die Haende vor der Brust zusammen und senkt den Kopf; dabei richtet
    sich das Schwanzende neben ihr auf wie ein Krummstab und wiegt hin und her. Dann sieht sie
    hin, und er legt sich wieder ab."""
    t = i / 6.0
    andacht = pose(st(), rumpf(vor=5, kopf_nick=16), hals(6), beten(1.0))
    blick = pose(st(), rumpf(vor=2, dreh=10, kopf_dreh=30, kopf_nick=10), hals(4, 10), beten(0.9))
    p = fig.folge([(0.0, st()), (0.30, andacht), (0.62, andacht), (0.84, blick), (1.02, blick), (1.34, st())], t)
    ab = 1.92
    f = form_folge([(0.0, Form()), (0.34, aufgerichtet(ab, hoch=70, dreh=0)), (0.52, aufgerichtet(ab, hoch=84, dreh=14)),
                    (0.68, aufgerichtet(ab, hoch=66, dreh=-12)), (0.84, aufgerichtet(ab, hoch=84, dreh=14)),
                    (1.00, aufgerichtet(ab, hoch=68, dreh=-10)), (1.34, Form())], t)
    return mit_schwanz(fig, p, f, 'idle %d' % i)


# --- Schlaengeln ----------------------------------------------------------------------

WELLE = 1.70            # Wellenlaenge am Schwanz entlang, in Metern
STAMM_ZIEL = 0.17       # so weit hinter der Huefte setzt der Schwanz auf
_GEHEN = {}


def bodenwelle(ph, s_ab):
    """Schlangenlinie am Boden nach hinten (+Y), als Liste (x, y, hub) ab dem Aufsetzpunkt
    (0, 0); die Welle wandert mit der Phase ph (0 .. 1) zur Spitze. s_ab = Bogenlaenge am
    Aufsetzpunkt. Das Ende steigt vom Boden auf (hub): in die Hoehe ist Platz, nach hinten nicht."""
    r = ruhe()
    ds = r['ds']
    ende = r['lang']
    x = y = h = 0.0
    aus = [(x, y, h)]
    s = s_ab
    while s < ende + 0.02:
        s += ds
        # Ausschlag der Laufrichtung; nie enger gebogen, als der Schwanz dick ist
        a = math.radians(100.0 + 12.0 * stufe(s_ab, s_ab + 1.0, s))
        a = min(a, WELLE / (2 * math.pi * 1.3 * halb('ru', s)))
        th = a * math.sin(2 * math.pi * ((s - s_ab) / WELLE - ph))
        steil = math.radians(58.0) * stufe(ende - 0.66, ende - 0.32, s) - math.radians(46.0) * stufe(ende - 0.20, ende, s)
        x += math.sin(th) * math.cos(steil) * ds
        y += math.cos(th) * math.cos(steil) * ds
        h += math.sin(steil) * ds
        aus.append((x, y, h))
    return aus


def gehen_masse():
    """Ueber den ganzen Durchlauf: wie weit reicht die Welle nach hinten? Daraus der feste Ort
    des Aufsetzpunkts in der Zelle (sonst zuckt die Figur von Bild zu Bild)."""
    if not _GEHEN:
        s_ab = 0.90
        ymax = 0.0
        for k in range(16):
            for i, (x, y, h) in enumerate(bodenwelle(k / 16.0, s_ab)):
                ymax = max(ymax, y + halb('ru', s_ab + i * ruhe()['ds']))
        _GEHEN.update(s_ab=s_ab, ymax=ymax)
        lamia.E.log('      walk: die Welle reicht %.2f m hinter den Aufsetzpunkt, die Huefte steht %.2f m vor der Achse' % (
            ymax, -(0.625 - ymax - STAMM_ZIEL)))
    return _GEHEN


def schlaengeln(fig, p, ph):
    """Mittellinie beim Schlaengeln: von der Huefte nach unten und hinten auf den Boden, dort
    eine Schlangenlinie, die nach hinten wandert; das Ende steigt auf. Was am Boden weiter als
    0,35 m von der Achse liegt, hebt sich an (schale)."""
    r = ruhe()
    ds = r['ds']
    g = gehen_masse()
    wo, gh = wurzel(fig, p)
    welle_xy = bodenwelle(ph, g['s_ab'])
    # quer: die Welle pendelt um die Zellachse; der Aufsetzpunkt wandert dabei hin und her
    teil = welle_xy[:int(WELLE / ds)]
    xm = (min(q[0] for q in teil) + max(q[0] for q in teil)) / 2
    ya = 0.625 - g['ymax']
    boden = []
    for i, (x, y, h) in enumerate(welle_xy):
        q = V((x - xm, ya + y, 0.0))
        q.z = schale(q, g['s_ab'] + i * ds) + h
        boden.append(q)
    richtung = (boden[1] - boden[0]).normalized()
    stamm = abtasten(kurve(wo, gh @ r['kn'][0][1] * 0.75, boden[0], richtung * 0.70), ds)
    pk = stamm + abtasten(boden, ds)[1:]
    hw = stamm_hw(stamm, gh) + [RUNTER if q.z < 0.2 else None for q in pk[len(stamm):]]
    return pk, hw


def c_walk(fig, e, i, n):
    """Schlaengeln: der Oberkoerper ist vorgebeugt und wiegt sich, die Arme halten das
    Gleichgewicht; hinter ihr laeuft die Welle durch den Schwanz zur Spitze, die aufgerichtet mitschwingt."""
    ph = i / n
    w = 2 * math.pi * ph
    a, c = math.sin(w), math.cos(w)
    ya = 0.625 - gehen_masse()['ymax']
    p = P(pose(rumpf(vor=12, dreh=9 * a, seit=-4 * a, becken_dreh=-8 * a, becken_seit=5 * a, kopf_nick=-12, kopf_dreh=-4 * a),
               hals(-4),
               arm(1, ab=20 + 4 * a, vor=-2 - 14 * a, beuge=30 + 8 * a), arm(-1, ab=20 - 4 * a, vor=-2 + 14 * a, beuge=30 - 8 * a),
               ort=(0.045 * a + 0.03, ya - STAMM_ZIEL - 0.022, -0.05 + 0.012 * math.cos(2 * w))))
    pk, hw = schlaengeln(fig, p, ph)
    melden('walk %d' % i, pk)
    return anlegen(fig, p, pk, hw)


# --- Zaubern, Schlag, Stoss, Hieb -------------------------------------------------------

def c_cast(fig, e, i, n):
    """Zaubern (Schleife): beide Haende erhoben und offen wie zur Anrufung, dann stoesst sie den
    Zauber vor. Das Schwanzende richtet sich mit den Armen auf und schlaegt beim Stoss nach unten."""
    hoch = pose(rumpf(vor=-8, kopf_nick=-14), hals(-6), arme(ab=48, vor=62, beuge=76, dreh=-10, hand_knick=-20), ort=(0.0, 0.02, 0.0))
    weit = pose(rumpf(vor=-5, dreh=6, kopf_nick=-10), hals(-4), arm(1, ab=60, vor=48, beuge=64, dreh=-10, hand_knick=-20),
                arm(-1, ab=42, vor=70, beuge=68, dreh=-10, hand_knick=-20), ort=(0.0, 0.02, 0.0))
    stoss = pose(rumpf(vor=12, kopf_nick=2), arme(ab=12, vor=66, beuge=28, dreh=14, hand_knick=-16), ort=(0.0, -0.05, -0.03))
    nach = pose(stoss, rumpf(vor=14, dreh=-5, kopf_nick=4), arme(ab=16, vor=64, beuge=22, dreh=14, hand_knick=-18))
    t = i * 8.0 / n
    p = fig.folge([(0, hoch), (2, weit), (4, stoss, 'an'), (5, nach, 'aus'), (8, hoch)], t)
    ab = 1.95
    f = form_folge([(0, aufgerichtet(ab, hoch=78, dreh=6)), (2, aufgerichtet(ab, hoch=90, dreh=-8, haken=80)),
                    (4, aufgerichtet(ab, hoch=52, haken=60), 'an'), (5, aufgerichtet(ab, hoch=46, haken=50), 'aus'),
                    (8, aufgerichtet(ab, hoch=78, dreh=6))], t)
    return mit_schwanz(fig, p, f, 'cast %d' % i)


def spitze(hoch, ab=2.05):
    """Nur die Schwanzspitze hebt sich (Gegenschwung bei Schlag und Stoss)."""
    return aufgerichtet(ab, hoch=hoch, haken=hoch * 1.2, gerade=0.4, haken_lang=0.16)


def c_punch(fig, e, i, n):
    """Schlag mit der flachen Rechten: neben dem Kopf ausholen, schraeg nach unten durchziehen.
    Der Stamm des Schwanzes geht mit der Huefte mit, die Spitze schnellt als Gegenschwung hoch."""
    aus = pose(rumpf(dreh=-24, vor=-4, kopf_dreh=18), arm(-1, ab=68, vor=26, dreh=-24, beuge=96, hand_knick=-20),
               arm(1, ab=20, vor=40, dreh=20, beuge=84), ort=(0.0, 0.04, 0.0))
    treffer = pose(rumpf(dreh=24, vor=14, kopf_dreh=-14), arm(-1, ab=22, vor=74, dreh=22, beuge=52, hand_knick=18),
                   arm(1, ab=24, vor=0, beuge=72), ort=(0.0, -0.07, -0.03))
    durch = pose(rumpf(dreh=32, vor=20, kopf_dreh=-18), arm(-1, ab=-6, vor=40, dreh=44, beuge=66, hand_knick=20),
                 arm(1, ab=24, vor=-6, beuge=68), ort=(0.0, -0.08, -0.045))
    t = i / 10.0
    p = fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.38, treffer, 'an'), (0.50, durch, 'aus'), (0.80, st())], t)
    f = form_folge([(0.0, Form()), (0.22, spitze(24)), (0.38, spitze(72), 'an'), (0.50, spitze(58), 'aus'), (0.80, Form())], t)
    return mit_schwanz(fig, p, f, 'punch %d' % i)


def c_shove(fig, e, i, n):
    """Stoss mit beiden Haenden: an die Brust ziehen, die Huefte schiebt vor, stossen."""
    aus = pose(rumpf(vor=-6, kopf_nick=-4), arme(ab=18, vor=24, dreh=26, beuge=122), ort=(0.0, 0.05, -0.01))
    stoss = pose(rumpf(vor=12, kopf_nick=-10), arme(ab=8, vor=80, dreh=8, beuge=26, hand_knick=-18), ort=(0.0, -0.06, -0.04))
    nach = pose(stoss, rumpf(vor=15, kopf_nick=-12), arme(ab=8, vor=78, dreh=8, beuge=16, hand_knick=-18))
    t = i / 10.0
    p = fig.folge([(0.0, st()), (0.22, aus, 'aus'), (0.36, stoss, 'an'), (0.48, nach, 'aus'), (0.80, st())], t)
    f = form_folge([(0.0, Form()), (0.22, spitze(20)), (0.36, spitze(68), 'an'), (0.48, spitze(54), 'aus'), (0.80, Form())], t)
    return mit_schwanz(fig, p, f, 'shove %d' % i)


HIEB_AB = 1.05          # ab hier (hinter ihr, links) loest sich der Schwanz fuer den Hieb vom Boden


def k0_bei(s):
    r = ruhe()
    return r['k0'][min(max(int(round(s / r['ds'])), 2), r['m'])]


def hieb(weite, hub, spitze_hoch=0.0):
    """Rundschlag: der aeussere Ring hebt sich vom Boden (hub = Steigung am Anfang in Grad, 35
    sind rund 25 cm) und oeffnet sich (weite 0 = Ring der Ruhepose, 1 = Bogen mit 0,38 m
    Halbmesser um sie herum: weiter passt er nicht in die Zelle). Dabei laeuft das Schwanzende
    von hinten links an ihrer Linken vorbei nach vorn, der Bogen davor schiebt sich vor ihr
    nach aussen. spitze_hoch hebt die Spitze dazu."""
    ab, ende = HIEB_AB, lang()
    r_ab = 1.0 / k0_bei(ab)

    def ka(s):
        if s <= ab:
            return 1.0
        ziel = 1.0 / (r_ab + 0.40 * min(s - ab, 0.55))
        return 1.0 + weite * (ziel / max(k0_bei(s), 0.5) - 1.0)
    return Form(el=lambda s: hub * (stufe(ab, ab + 0.12, s) - stufe(ab + 0.40, ab + 0.60, s)) + spitze_hoch * stufe(ende - 0.35, ende - 0.05, s),
                ka=ka)


def c_kick(fig, e, i, n):
    """Statt des Tritts ein Rundschlag mit dem Schwanz: der aeussere Ring hebt sich, sie dreht den
    Oberkoerper weg; dann schnellt der Ring auf und fegt vor ihr herum, der Oberkoerper dreht mit."""
    hebt = pose(rumpf(dreh=-24, vor=-6, kopf_dreh=16, kopf_nick=-2), arm(1, ab=24, vor=34, dreh=18, beuge=64),
                arm(-1, ab=50, vor=-18, dreh=-10, beuge=58), ort=(0.0, 0.03, 0.0))
    schlag = pose(rumpf(dreh=26, vor=10, kopf_dreh=-12, kopf_nick=6), arm(1, ab=52, vor=-20, dreh=-10, beuge=40),
                  arm(-1, ab=26, vor=36, dreh=20, beuge=52), ort=(0.0, -0.03, -0.03))
    nach = pose(schlag, rumpf(dreh=32, vor=12, kopf_dreh=-14, kopf_nick=6))
    t = i / 10.0
    p = fig.folge([(0.0, st()), (0.20, hebt, 'aus'), (0.34, schlag, 'an'), (0.44, nach, 'aus'), (0.80, st())], t)
    f = form_folge([(0.0, Form()), (0.20, hieb(0.0, 28, 30), 'aus'), (0.34, hieb(1.0, 40, -8), 'an'), (0.44, hieb(1.12, 34, -14), 'aus'),
                    (0.80, Form())], t)
    return mit_schwanz(fig, p, f, 'kick %d' % i)


# --- Sitzen --------------------------------------------------------------------------

def sitz(fig, p):
    """Mittellinie im Sitzen: die Huefte ist tief, der Schwanz liegt als Ring um sie; was dabei
    an Laenge uebrig ist, steigt hinten auf den Ring und liegt als Schlinge darauf."""
    r = ruhe()
    ds = r['ds']
    wo, gh = wurzel(fig, p)
    mx, my = r['mitte']
    r0, zu = 0.150, 0.178
    lt = 0.60
    start = V((mx + r0, my, halb('rv', lt)))
    stamm = abtasten(kurve(wo, gh @ r['kn'][0][1] * 0.60, start, V((0.0, 0.45, 0.0))), ds)
    s = (len(stamm) - 1) * ds
    pk, hw = list(stamm), stamm_hw(stamm, gh)
    g = 0.0
    um = 2 * math.pi
    while s < r['lang'] + 0.03:
        rad = r0 + zu * min(g, um) / um - 0.115 * stufe(um, um * 1.28, g)
        g += ds / rad
        s += ds
        oben = stufe(um * 0.97, um * 1.12, g)
        pk.append(V((mx + rad * math.cos(g), my + rad * math.sin(g), halb('rv', s) + 0.205 * oben)))
        hw.append(RUNTER if oben <= 0.0 else None)
    return pk, hw


def c_sit(fig, e, i, n, beten=beten):
    """Sitzt tief in ihrem eingerollten Schwanz, die Haende im Schoss gefaltet, den Kopf geneigt."""
    p = P(pose(rumpf(vor=6, kopf_nick=14), hals(6), beten(0.15), ort=(0.0, 0.0, -0.33)))
    pk, hw = sitz(fig, p)
    melden('sit', pk)
    return anlegen(fig, p, pk, hw)


# --- Purzeln -------------------------------------------------------------------------

RAD = 0.520             # Halbmesser des Rads (Mittellinie), aussen kommt der halbe Schwanz dazu


def c_roll(fig, e, i, n):
    """Purzeln als Rad: der Oberkoerper beugt sich vor, der Schwanz rollt sich davor zu einer
    Spirale ein, und alles zusammen dreht sich vorwaerts um die Radmitte. Das Rad fuellt die
    Zelle in der Breite fast aus (1,2 von 1,3 m)."""
    r = ruhe()
    ds = r['ds']
    spec = pose(arme(ab=12, vor=66, beuge=96, dreh=24), rumpf(vor=64, kopf_nick=30), hals(18))
    spec['hips'] = [(X, 360.0 * i / n)]
    p = P(spec)
    g0 = r['gel'][0]
    mitte0 = V((g0.x, g0.y - RAD, g0.z))            # Radmitte, solange die Figur noch aufrecht steht: vor der Huefte
    pk = [g0.copy()]
    psi, s = 0.0, 0.0
    while s < r['lang'] + 0.02:
        rad = RAD - 0.03 * s - 0.20 * stufe(1.9, 2.5, s)      # fast ein voller Kreis, das Ende laeuft innen am Oberkoerper vorbei
        psi += ds / rad
        s += ds
        pk.append(mitte0 + V((0.0, rad * math.cos(psi), -rad * math.sin(psi))))
    gh = fig.G(p, 'hips')
    mitte = V((fig.h0.x, 0.0, RAD + 0.12))          # das Rad steht ueber der Zellachse
    p.ort = mitte + gh @ (fig.h0 - mitte0) - fig.h0
    return anlegen(fig, p, [mitte + gh @ (q - mitte0) for q in pk], [None] * len(pk))


# --- Ertrinken, Flug, Leichen -----------------------------------------------------------

def c_drown(fig, e, i, n):
    """Im Wasser: die Arme rudern, der Koerper windet sich, durch den Schwanz laufen Wellen."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    p = P(pose(arm(1, ab=30 + 12 * a, vor=70 + 14 * a, dreh=10, beuge=60 - 14 * a),
               arm(-1, ab=30 - 12 * a, vor=70 - 14 * a, dreh=10, beuge=60 + 14 * a),
               rumpf(vor=-6, dreh=8 * a, kopf_nick=-26, kopf_dreh=-10 * a, seit=5 * b, becken_seit=-5 * b, becken_dreh=-6 * a), hals(-10),
               ort=(0.03 * b, 0.02 * a, 0.0), boden=False))
    ende = lang()
    f = Form(el=lambda s: 30 * math.sin(2 * math.pi * (s / 0.85 - i / n)) * stufe(1.15, 1.6, s) + 16 * stufe(1.5, 2.2, s)
             - 30 * stufe(ende - 0.3, ende, s),
             ka=lambda s: 1.0 - 0.25 * stufe(1.3, 1.9, s))
    return mit_schwanz(fig, p, f)


def welle(ph, a0, a1, wl, tief=None, seite=0.0, hub=0.0, ringel=0.0):
    """Schwanz als Schlangenlinie in der Ebene des Koerpers, in den Massen der Ruhepose: von der
    Wurzel nach unten (vom Kopf weg), Ausschlag nach links und rechts. a0, a1 = Ausschlag der
    Laufrichtung vorn und hinten (Grad), wl = Wellenlaenge. tief: liegt die Figur auf dem Bauch,
    ist das die Lage des Bodens (y der Ruhepose); der Schwanz legt sich dann darauf. hub: Welle
    aus der Ebene heraus (Meter). ringel: so viele Meter am Ende rollen sich zu einer Spirale ein
    (+ nach links, - nach rechts); das haelt den Schwanz kurz. Liefert (Punkte, Reichweite ab
    der Wurzel)."""
    r = ruhe()
    ds = r['ds']
    g0 = r['gel'][0]
    x = z = 0.0
    pk = [g0.copy()]
    weit = 0.0
    rolle = 0.0
    r_ab = r['lang'] - abs(ringel)
    for i in range(1, r['m'] + 3):
        s = i * ds
        a = math.radians(a0 + (a1 - a0) * stufe(0.2, 1.5, s)) * stufe(0.0, 0.30, s)
        a = min(a, wl / (2 * math.pi * 1.3 * halb('ru', s)))
        if ringel and s > r_ab:
            u = min(1.0, (s - r_ab) / abs(ringel))
            rolle += math.copysign(ds / (0.17 - 0.11 * u), ringel)
            a *= 1.0 - stufe(0.0, 0.5, u)
        th = a * math.sin(2 * math.pi * (s / wl - ph)) + math.radians(seite) * stufe(0.0, 0.6, s) + rolle
        x += math.sin(th) * ds
        z -= math.cos(th) * ds
        y = g0.y + hub * math.sin(2 * math.pi * (s / wl - ph) + 1.3) * stufe(0.3, 1.0, s)
        if tief is not None:
            y += (tief + halb('rv', s) - g0.y) * stufe(0.05, 0.55, s)
        pk.append(V((g0.x + x, y, g0.z + z)))
        weit = max(weit, math.hypot(x, z) + halb('ru', s))
    return pk, weit


def im_koerper(fig, p, pk):
    """Legt eine Linie aus den Massen der Ruhepose an den gedrehten Koerper: sie dreht sich mit
    der Huefte, die Unterseite zeigt wie der Bauch."""
    r = ruhe()
    wo, gh = wurzel(fig, p)
    g0 = r['gel'][0]
    return anlegen(fig, p, [wo + gh @ (q - g0) for q in pk], [gh @ V((0.0, -1.0, 0.0))] * len(pk))


def liegend(drehung, *teile, mitte=True):
    """Wie bewegung.liegen (Bauchlage, um die Hochachse gedreht), ohne die Beine."""
    p = pose(*teile)
    p['hips'] = [(X, 90), (Z, drehung)]
    return P(pose(p, liegt=True, mitte=mitte, boden=False, passen=False))


def c_airborne(fig, e, i, n, beuge=80):
    """Flug: waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weitergedreht.
    Die Arme rudern, durch den Schwanz laeuft eine Schlangenlinie. Sie ist so eng gelegt, dass
    der Schwanz nicht weiter reicht als der Kopf auf der anderen Seite: so fuellt die Figur das
    Querbild (96 px) in jeder Drehung fast aus und bleibt darin."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    p = liegend(-45.0 - 360.0 * i / n,
                arm(1, ab=64 + 14 * a, dreh=-85, vor=-3, beuge=beuge - 16 * a),
                arm(-1, ab=64 - 14 * a, dreh=-85, vor=-3, beuge=beuge + 16 * a),
                rumpf(vor=-8, seit=5 * a, kopf_nick=-18, kopf_dreh=12 * b), hals(-8), mitte=False)
    pk, weit = welle(i / n, 100, 110, 1.60, hub=0.05, ringel=0.8)
    if i == 0:
        lamia.E.log('      airborne: Schwanz reicht %.2f m von der Huefte' % weit)
    return im_koerper(fig, p, pk)


BODEN_Y = -0.135        # Bauchlage: so weit vor der Koerperachse liegt der Boden (Brust und Bauch liegen auf)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera; der Schwanz liegt als
    schlaffe Schlangenlinie hinter ihr."""
    p = liegend(-70, arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=70, vor=-3, beuge=22),
                rumpf(seit=5, kopf_dreh=58, kopf_nick=-6))
    pk, weit = welle(0.10, 90, 104, 1.50, tief=BODEN_Y, seite=-6, ringel=0.75)
    lamia.E.log('      dead_back: Schwanz reicht %.2f m von der Huefte' % weit)
    return im_koerper(fig, p, pk)


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg; der Schwanz anders gelegt."""
    p = liegend(110, arm(1, ab=100, dreh=-85, vor=-3, beuge=70), arm(-1, ab=16, vor=-2, beuge=14),
                rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6))
    pk, weit = welle(0.62, 94, 106, 1.40, tief=BODEN_Y, seite=8, ringel=-0.7)
    lamia.E.log('      dead_front: Schwanz reicht %.2f m von der Huefte' % weit)
    return im_koerper(fig, p, pk)


CLIPS = [
    clip('stand', c_stand),
    clip('idle', c_idle, 8, 6),
    clip('walk', c_walk, 8, 10),
    clip('cast', c_cast, 8, 8),
    clip('punch', c_punch, 8, 10),
    clip('kick', c_kick, 8, 10),
    clip('shove', c_shove, 8, 10),
    clip('sit', c_sit),
    clip('roll', c_roll, 8, 8),
    clip('drown', c_drown, 4, 6),
    clip('airborne', c_airborne, 8, 8, art='flug'),
    clip('dead_back', c_dead_back, art='liegt'),
    clip('dead_front', c_dead_front, art='liegt'),
]
