# -*- coding: utf-8 -*-
"""Bewegungen der feinen Harpie fuer die Sheets im Spiel (Einheit harpie_fein, seit 2026-12-23).

Nutzervorgabe 2026-12-23: Ihre Bewegungen sind ruckartig wie die eines Vogels. Darum steht hier je Bild eine eigene
Haltung, ohne weiche Zwischenbilder: sie haelt zwei, drei Bilder still und springt dann weiter. Dazu:
    walk    der Kopf bleibt stehen, waehrend der Koerper weitergeht, und schnellt dann nach (wie bei Tauben)
    punch   hackt mit dem Schnabel (der Fluegelhieb steckt noch in shove)
    sit     hockt wie ein Vogel auf den Fuessen, die Fluegel angelegt
Der Stand ist der aus dem Kampagnenmenue (menue_clips.HARPIE: das Gewicht liegt auf den Ballen). Die Fluegelhaltungen
kommen aus harpie_clips.py, dort steht auch, was in die Zelle passt.
"""
import math

import bewegung as B
import harpie_clips as H
import menue_clips as M
from bewegung import X, P, pose, bein, rumpf, liegen, clip
from harpie_clips import beide, breit, fl, gefaltet, hals


def schnabel(offen):
    """0 = geschlossen, 1 = weit offen."""
    return {'jaw': [(X, 24.0 * offen)]}


def krallen(p, grad):
    """Zehen einrollen (Grad je Glied), fuer Beine ohne festen Ballen."""
    halt = P({})
    M.vogelbein(halt, dict(M.HARPIE, l_krall=grad, r_krall=grad))
    p.L.update({n: q for n, q in halt.L.items() if n.startswith('zeh')})
    return p


def steht(k=None, *teile, offen=0.0):
    """Haltung auf festen Ballen: k = Stellgroessen wie menue_clips.HARPIE, teile = Arme, Fluegel und Kopf darueber."""
    k = dict(M.HARPIE, **(k or {}))
    p = M.harpie_pose(k)
    for n, d in pose(*teile, schnabel(offen)).items():
        p.L[n] = B.q(d)
    p.passen = p.mitziehen = True           # was aus der Zelle ragt, schiebt die ganze Figur samt Fuessen
    return p


def stand():
    return steht()


def c_stand(fig, e, i, n):
    return stand()


def c_idle(fig, e, i, n):
    """Sieht sich um, scharrt zweimal mit dem rechten Fuss, sieht nach, schuettelt das Gefieder."""
    blick = lambda dreh, seit=0, nick=-6, **k: steht(dict(k, kopf_dreh=dreh, kopf_seit=seit, kopf_nick=nick, hals_dreh=0.4 * dreh))  # noqa: E731
    boden = dict(vor=20, z=-0.075, y=0.0, hals_nick=16)
    scharrt = dict(x=0.100, seit=-2.0, becken_seit=3.0, dreh=0, becken_dreh=0, vor=18, becken_vor=7, y=0.0, hals_nick=16, kopf_nick=6)
    vorn = lambda: steht(dict(scharrt, z=-0.070, r_vor=0.165, r_hoch=0.040, r_neig=6, r_krall=12, r_aus=4))  # noqa: E731
    hinten = lambda: steht(dict(scharrt, z=-0.050, r_vor=-0.300, r_hoch=0.110, r_neig=-24, r_kipp=-24, r_krall=30, r_aus=4))  # noqa: E731
    plustert = dict(z=-0.045, kopf_nick=-12)
    return [
        stand(), blick(42), blick(42), blick(-36, -18),
        vorn(), hinten(), vorn(), hinten(), blick(-20, -14, 14, **boden), blick(18, 12, 14, **boden),
        steht(dict(plustert, dreh=11, kopf_dreh=-14), fl(1, zu=0.05, ab=14, udreh=36), fl(-1, zu=0.45, ab=12)),
        steht(dict(plustert, dreh=-8, kopf_dreh=14), fl(1, zu=0.45, ab=12), fl(-1, zu=0.05, ab=14, udreh=36)),
        steht(dict(plustert, dreh=11, kopf_dreh=-14), fl(1, zu=0.05, ab=14, udreh=36), fl(-1, zu=0.45, ab=12)),
        steht(dict(z=0.010, vor=0, kopf_nick=-12)), blick(-14, -16), blick(-14, -16),
    ][i]


def c_walk(fig, e, i, n):
    """Schreiten auf festen Ballen. Der Fuss in der Luft haengt mit eingerollten Krallen; je Schritt (vier Bilder) bleibt
    der Kopf drei Bilder am Ort und schnellt im vierten nach vorn."""
    ph = i / n
    k = dict(vor=9.0, z=-0.045, y=-0.030, becken_vor=2.0)
    for a, p in (('l_', ph % 1.0), ('r_', (ph + 0.5) % 1.0)):
        k[a + 'aus'], k[a + 'seit'] = 7.0, -0.020
        if p < 0.5:                                         # Stand: der Ballen wandert mit dem Boden nach hinten
            u = p / 0.5
            k.update({a + 'vor': 0.135 - 0.330 * u, a + 'neig': -4.0 - 24.0 * M.stufe(0.45, 1.0, u), a + 'hoch': 0.0, a + 'kipp': 0.0, a + 'krall': 0.0})
        else:                                               # Schwung: schnell nach vorn, hoch angezogen
            u = (p - 0.5) / 0.5
            h = math.sin(math.pi * min(1.0, 0.15 + 0.85 * u))
            k.update({a + 'vor': -0.195 + 0.330 * M.stufe(0.10, 0.85, u), a + 'hoch': 0.150 * h, a + 'neig': -14.0 * (1 - u), a + 'kipp': -30.0 * h,
                      a + 'krall': 34.0 * h})
    c = math.cos(2 * math.pi * ph)
    ruecken = (0.0, 0.45, 1.0, 0.30)[i % 4]                 # Kopf gegen den Koerper: 0 = vorgestreckt, 1 = zurueckgeblieben
    k.update(dreh=5 * c, becken_dreh=-4 * c, seit=0.0, hals_nick=26 - 50 * ruecken, kopf_nick=-34 + 46 * ruecken, kopf_dreh=0.0)
    return steht(k, fl(1, vor=-3 - 7 * c, beuge=30), fl(-1, vor=-3 + 7 * c, beuge=30))


BREITBEINIG = dict(l_vor=0.02, r_vor=-0.10, l_seit=0.03, r_seit=0.03)


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): zwei schnelle Fluegelschlaege, dazwischen haelt sie mit offenem Schnabel still."""
    hoch = dict(BREITBEINIG, z=0.012, y=-0.042, l_neig=-15, r_neig=-13, vor=-9, hals_nick=-10, kopf_nick=-16)
    tief = dict(BREITBEINIG, z=-0.075, y=-0.005, vor=14, hals_nick=14, kopf_nick=-20)
    weit = pose(breit(1, dreh=-102, ab=31, beuge=56, udreh=30), breit(-1, dreh=-98, ab=29, beuge=60, udreh=28))
    zu = lambda f, d, b: pose(breit(1, zu=f, dreh=d, beuge=b), breit(-1, zu=f, dreh=d, beuge=b))  # noqa: E731
    return [
        steht(hoch, weit, offen=0.5), steht(dict(hoch, kopf_dreh=14), weit, offen=1.0), steht(dict(hoch, kopf_dreh=-14), weit, offen=1.0),
        steht(tief, zu(0.1, -30, 50)), steht(tief, zu(0.2, -20, 44)),
        steht(dict(hoch, kopf_nick=-10), weit, offen=0.8),
        steht(tief, zu(0.1, -30, 50)), steht(dict(tief, kopf_dreh=12), zu(0.2, -20, 44)),
    ][i]


def c_punch(fig, e, i, n):
    """Hackt mit dem Schnabel: zuckt zurueck, stoesst mit Hals und Oberkoerper vor, hackt gleich noch einmal nach. Die
    Fluegel reisst sie dabei nach hinten auf."""
    schritt = dict(l_vor=0.12, r_vor=-0.13, l_seit=0.02, r_seit=0.02, dreh=0, becken_dreh=0)
    hinten = lambda zu, vor: beide(zu=zu, rund=0.3, vor=vor, ab=17, beuge=60, udreh=0, hand_kipp=-100)  # noqa: E731
    aus = steht(dict(schritt, vor=-12, z=-0.04, y=0.055, hals_nick=-24, kopf_nick=14), hinten(0.8, -10), offen=0.2)
    hack = lambda **k: steht(dict(schritt, vor=28, z=-0.080, y=0.060, hals_nick=26, kopf_nick=-34, becken_vor=6, **k), hinten(0.35, -34), offen=0.9)  # noqa: E731
    halb = steht(dict(schritt, vor=6, z=-0.05, y=0.035, hals_nick=-20, kopf_nick=2), hinten(0.5, -24), offen=0.3)
    return [stand(), aus, aus, hack(), halb, hack(kopf_seit=12), steht(dict(z=-0.02, vor=8), hinten(0.9, -4)), stand()][i]


def c_kick(fig, e, i, n):
    """Krallentritt mit rechts: reisst das Bein hoch, die Krallen gespreizt, und schlaegt sie nach vorn unten."""
    ein = dict(x=0.082, seit=2.0, becken_seit=3.0, dreh=0, becken_dreh=0, l_vor=-0.02, l_seit=-0.02)
    def tritt(fluegel, offen, krall, **k):
        k = dict(ein, **k)
        return steht(dict(k, r_krall=krall), pose(fl(1, zu=fluegel, vor=12, ab=14), fl(-1, zu=fluegel, vor=-12, ab=16)), offen=offen)
    hoch = tritt(0.4, 0.2, 30, r_hoch=0.36, r_vor=0.10, r_kipp=-18, vor=-4, y=0.0)
    stoss = tritt(0.15, 0.9, -8, r_hoch=0.42, r_vor=0.42, r_kipp=42, vor=-12, y=0.045, z=-0.040, kopf_nick=2)
    greift = tritt(0.15, 0.9, 30, r_hoch=0.33, r_vor=0.40, r_kipp=18, vor=-6, y=0.03, kopf_nick=2)
    return [stand(), hoch, hoch, stoss, greift, hoch, steht(dict(ein, x=0.045, z=-0.03)), stand()][i]


def c_shove(fig, e, i, n):
    """Schlaegt beide Fluegel nach vorn wie ein Hahn: zieht sie an die Brust, springt vor und stoesst zu."""
    weg = dict(l_vor=0.05, r_vor=-0.08, l_seit=0.02, r_seit=0.02, dreh=0, becken_dreh=0)
    vor = dict(weg, l_vor=0.13, r_vor=-0.12, z=-0.055)
    an = beide(zu=1.0, rund=0.5, ab=16, vor=10, dreh=20, beuge=110, hand_kipp=-125)
    aus = steht(dict(weg, vor=-10, z=-0.05, y=0.02, hals_nick=-12), an)
    stoss = beide(zu=0.3, ab=12, vor=48, dreh=8, beuge=50, hand_kipp=-110)
    nach = beide(zu=0.3, ab=12, vor=46, dreh=8, beuge=44, hand_kipp=-110)
    kurz = beide(zu=1.0, rund=0.7, vor=4, beuge=56, hand_kipp=-105)
    return [stand(), aus, aus, steht(dict(vor, vor=16, hals_nick=10, kopf_nick=-18), stoss, offen=0.9), steht(dict(vor, vor=19, hals_nick=10, kopf_nick=-20), nach, offen=0.9),
            steht(dict(vor, vor=6, z=-0.03), an), steht(dict(z=-0.015), kurz), stand()][i]


def c_sit(fig, e, i, n):
    """Hockt wie ein Vogel: die Laeufe unter sich gefaltet, der Rumpf aufrecht darueber, die Fluegel angelegt."""
    return steht(dict(l_vor=0.02, r_vor=0.02, l_seit=0.05, r_seit=0.05, l_aus=16, r_aus=16, l_neig=26, r_neig=26, z=-0.46, y=0.05, vor=16, becken_vor=6, dreh=0,
                      becken_dreh=0, kopf_nick=-20, hals_nick=6), gefaltet(ab=14, vor=6, beuge=52, udreh=30))


def c_roll(fig, e, i, n):
    """Purzeln: ganz eng zusammengerollt, die Laeufe an die Schenkel gezogen; dreht um die Mitte des Knaeuels statt um die Huefte."""
    w = 2 * math.pi * i / n
    y, z = -0.20, 0.06                                      # Mitte des Knaeuels gegen die Huefte
    p = pose(gefaltet(ab=10, vor=62, beuge=100, udreh=20), rumpf(vor=62, kopf_nick=24), hals(16), schnabel(0.0),
             bein(1, vor=122, knie=122, ab=6, fuss_rel=-34), bein(-1, vor=116, knie=118, ab=6, fuss_rel=-34),
             ort=(0.0, y - (y * math.cos(w) - z * math.sin(w)), 0.0))
    p['hips'] = [(X, 360.0 * i / n)]
    return krallen(P(p), 44)


def c_drown(fig, e, i, n):
    """Ertrinken: schlaegt wild mit den Fluegeln, der Kopf ruckt hin und her."""
    a = (1, -1, 1, -1)[i]
    b = (1, 1, -1, -1)[i]
    p = P(pose(breit(1, zu=0.1, dreh=-60 + 36 * a, ab=28 + 5 * a, beuge=52 - 12 * a), breit(-1, zu=0.1, dreh=-60 + 36 * a * b, ab=28 - 5 * b, beuge=52 + 12 * b),
               rumpf(vor=-6, dreh=9 * b, kopf_nick=-22, kopf_dreh=-24 * a, seit=6 * b), hals(-10), schnabel(1.0),
               bein(1, vor=12 + 9 * a, knie=30 - 10 * a, fuss_rel=-20), bein(-1, vor=12 - 9 * a, knie=30 + 10 * a, fuss_rel=-20), boden=False))
    return krallen(p, 20)


def c_airborne(fig, e, i, n):
    """Flug nach einem Treffer: wie bei der bisherigen Harpie, die laengeren Beine staerker angezogen, die Fluegel enger."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    p = liegen(-45.0 - 360.0 * i / n,
               fl(1, zu=0.40 + 0.12 * a, rund=0.0, ab=28 + 7 * a, dreh=-85, vor=-3, beuge=112 - 8 * a, udreh=0, hand_kipp=-122),
               fl(-1, zu=0.40 - 0.12 * a, rund=0.0, ab=28 - 7 * a, dreh=-85, vor=-3, beuge=112 + 8 * a, udreh=0, hand_kipp=-122),
               rumpf(vor=-8, seit=5 * a, kopf_nick=-18, kopf_dreh=22 * (1 if i % 2 else -1)), hals(-8), schnabel(0.9),
               bein(1, vor=40 - 5 * b, ab=12 + 5 * a, knie=95 - 8 * b, fuss_rel=-10),
               bein(-1, vor=40 + 5 * b, ab=12 - 5 * a, knie=95 + 8 * b, fuss_rel=-10), mitte=False)
    return krallen(p, 30)


def c_fly(fig, e, i, n):
    """Fliegen wie bei der bisherigen Harpie (Fluegelschlag abgenommen 2026-12-12), staerker vorgeneigt, die Faenge haengen wie bei einem Greifvogel."""
    p = H.c_fly(fig, e, i, n)
    for b in (rumpf(becken_vor=46, vor=-2, kopf_nick=-42), bein(1, vor=82, ab=8, knie=88, fuss_rel=-52), bein(-1, vor=92, ab=8, knie=78, fuss_rel=-48)):
        for name, d in b.items():
            p.L[name] = B.q(d)
    p.ort = p.ort + B.Vector((0.0, 0.11, 0.075))    # fester Platz in der Zelle: einzeln eingepasst zittert der Koerper bis 18 cm
    p.passen = False
    return p


def _dazu(fn, krall, offen):
    """Clip der bisherigen Harpie, dazu eingerollte Krallen und der Schnabel."""
    def aus(fig, e, i, n):
        p = krallen(fn(fig, e, i, n), krall)
        p.L['jaw'] = B.q(schnabel(offen)['jaw'])
        return p
    return aus


CLIPS = [
    clip('stand', c_stand),
    clip('idle', c_idle, 16, 7),
    clip('walk', c_walk, 8, 10),
    clip('cast', c_cast, 8, 8),
    clip('punch', c_punch, 8, 10),
    clip('kick', c_kick, 8, 10),
    clip('shove', c_shove, 8, 10),
    clip('sit', c_sit),
    clip('roll', c_roll, 8, 8),
    clip('drown', c_drown, 4, 6),
    clip('airborne', c_airborne, 8, 8, art='flug'),
    clip('fly', _dazu(c_fly, 34, 0.0), 8, 10),
    clip('dead_back', _dazu(H.c_dead_back, 38, 0.35), art='liegt'),
    clip('dead_front', _dazu(H.c_dead_front, 38, 0.35), art='liegt'),
]
