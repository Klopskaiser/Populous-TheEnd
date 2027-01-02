# -*- coding: utf-8 -*-
"""Harpie: weitere Einlagen im Kampagnenmenue (seit 2026-12-24). Bausteine kommen aus menue_clips.py.
Jeder Clip beginnt und endet in Bild 1 des Idle. menue.py haengt CLIPS an die Liste der Figur an."""
import math

import numpy as np

import bewegung as B
import menue_clips as M
from bewegung import X, Y, Z, P, pose
from menue_clips import HARPIE, V, blinzeln, huelle, ruck, spur

KOPF = {n: HARPIE[n] for n in ('kopf_dreh', 'kopf_seit', 'kopf_nick', 'hals_nick', 'hals_dreh')}
KOERPER = {n: w for n, w in HARPIE.items() if n not in KOPF}


def _kopf(p, k):
    """Kopf und Hals wie bei einem Vogel: erst drehen, dann in der neuen Blickrichtung nicken (rumpf() nickt um die
    Querachse der Brust, bei weit gedrehtem Kopf kippt er damit zur Seite)."""
    p.L['neck'] = B.q([(X, k['hals_nick']), (Z, k['hals_dreh'])])
    p.L['head'] = B.q([(Y, k['kopf_seit']), (X, k['kopf_nick']), (Z, k['kopf_dreh'])])


def _schnabel_an(fig, p, k, ziel, anteil):
    """Dreht Hals und Kopf so wenig wie noetig weiter, bis die Schnabelspitze auf `ziel` (Welt) liegt. anteil 0 .. 1 blendet ein."""
    if anteil <= 0.0:
        return k
    import harpie_arten
    schnabel = getattr(fig, 'schnabelspitze', harpie_arten.spitze())                        # in der Ruhehaltung
    knochen = fig.sk.data.bones
    nk, hd = knochen['neck'].head_local, knochen['head'].head_local
    brust = fig.starr('chest')
    ziel = brust.inverted() @ ziel
    namen = ('hals_nick', 'hals_dreh', 'kopf_nick', 'kopf_dreh')

    def spitze(w):
        h = dict(k, **dict(zip(namen, w)))
        rn = B.q([(X, h['hals_nick']), (Z, h['hals_dreh'])])
        rh = rn @ B.q([(Y, h['kopf_seit']), (X, h['kopf_nick']), (Z, h['kopf_dreh'])])
        return np.array(nk + rn @ (hd - nk) + rh @ (schnabel - hd))
    w = np.array([k[n] for n in namen])
    for _ in range(12):
        s = spitze(w)
        fehlt = np.array(ziel) - s
        if np.abs(fehlt).max() < 2e-4:
            break
        j = np.array([(spitze(w + d) - s) / 0.5 for d in 0.5 * np.eye(4)]).T
        w = w + np.clip(j.T @ np.linalg.solve(j @ j.T + 1e-8 * np.eye(3), fehlt), -8.0, 8.0)
    return dict(k, **{n: k[n] + (float(x) - k[n]) * anteil for n, x in zip(namen, w)})


def _feder(fig, knochen, weit, ueber):
    """Punkt auf der Oberseite einer Schwinge (Welt): `weit` m vom Kiel, `ueber` m ueber der Mittelflaeche."""
    import harpie
    n = harpie.fluegel_achsen(1 if knochen.endswith('.L') else -1)[2]
    b = fig.sk.data.bones[knochen]
    return fig.starr(knochen) @ (b.head_local + (b.tail_local - b.head_local).normalized() * weit + n * ueber)


# --- Gefieder putzen ----------------------------------------------------------------------------------------------------

# Der gehobene rechte Fluegel, gesucht mit Probebildern: Die Oberseite zeigt zum Betrachter, der Schnabel erreicht die
# Schwingen am Handgelenk (sec3), ohne den Unterarm zu streifen. Der Kopf nur ungefaehr, den Rest macht _schnabel_an().
PUTZ_FLUEGEL = dict(zu=0.10, ab=59, vor=61, dreh=-47, beuge=148, udreh=-105, hand_kipp=-107)
PUTZ_KOPF = dict(hals_nick=10, hals_dreh=-8, kopf_dreh=-34, kopf_nick=10, kopf_seit=-29)


def harpie_preen(fig, t, dauer):
    """Putzt den rechten Fluegel: hebt ihn vor die Brust, faehrt mit dem Kopf zu den Schwingen und zieht eine Feder in kleinen Rucken
    glatt, lauscht, putzt an der naechsten weiter, plustert sich auf, schuettelt das Gefieder und laesst es fallen."""
    import harpie
    import harpie_clips as H
    f = lambda li, re: P(pose(H.fl(1, **li), H.fl(-1, **re)))  # noqa: E731
    haengt = dict(zu=1.0, ab=13, beuge=24)
    locker = dict(zu=0.92, ab=16, beuge=28)
    ruhe = f(haengt, haengt)
    weg = f(locker, dict(zu=0.45, ab=46, vor=34, dreh=-15, beuge=92, udreh=-45, hand_kipp=-80))      # auf dem Weg: seitlich am Rumpf vorbei
    putzt = f(locker, PUTZ_FLUEGEL)
    sinkt = f(locker, dict(PUTZ_FLUEGEL, ab=48, vor=25, beuge=130))
    weiter = f(locker, dict(PUTZ_FLUEGEL, ab=63, vor=57, udreh=-98, zu=0.0))
    auf = f(dict(zu=0.15, ab=30, beuge=34, udreh=30), dict(zu=0.15, ab=30, beuge=34, udreh=30))    # aufgeplustert
    links, rechts = (f(dict(zu=0.10 if w > 0 else 0.40, ab=25 + 3 * w, beuge=32, udreh=32 + 8 * w), dict(zu=0.40 if w > 0 else 0.10, ab=25 - 3 * w, beuge=32, udreh=32 - 8 * w)) for w in (1, -1))
    halb = f(dict(zu=0.80, ab=15, beuge=28), dict(zu=0.80, ab=15, beuge=28))
    p = fig.folge([k + ('aus',) for k in ruck([
        (0, 0, ruhe), (0.70, 0.17, weg), (0.90, 0.17, putzt), (3.12, 0.14, sinkt), (4.62, 0.14, weiter), (6.30, 0.15, weg), (6.48, 0.17, auf),
        (6.90, 0.10, links), (7.02, 0.10, rechts), (7.14, 0.10, links), (7.26, 0.10, rechts), (7.38, 0.10, links), (7.52, 0.14, auf), (7.86, 0.13, halb), (8.20, 0.15, ruhe)], t)], t)

    # Rumpf und Beine: das Gewicht geht auf links, der Rumpf dreht sich dem Fluegel entgegen, jeder Zug nickt mit
    zuege = (1.52, 1.76, 1.98, 2.46, 2.68, 5.02, 5.22, 5.42, 5.62, 5.84)
    tief = dict(vor=10, dreh=-11, seit=-4, x=0.040, y=-0.018, z=-0.040, becken_dreh=-8, becken_seit=1.5)
    k = spur(ruck([(0, 0, {n: HARPIE[n] for n in ('vor', 'dreh', 'seit', 'x', 'y', 'z', 'becken_vor', 'becken_dreh', 'becken_seit', 'l_neig', 'r_neig')}),
                   (0.70, 0.16, dict(x=0.030, seit=-1, vor=6, dreh=-4)), (0.92, 0.16, tief),
                   (3.12, 0.15, dict(vor=4, dreh=-3, seit=-1, x=0.022, y=-0.028, z=-0.020, becken_dreh=-6)), (4.62, 0.15, tief),
                   (6.30, 0.15, dict(vor=8, dreh=0, seit=0, x=0.0, y=-0.022, z=-0.050, becken_dreh=-3, becken_seit=0)), (6.48, 0.17, dict(vor=1, y=-0.036, z=-0.030)),
                   (6.90, 0.10, dict(dreh=11, vor=5)), (7.02, 0.10, dict(dreh=-9)), (7.14, 0.10, dict(dreh=11)), (7.26, 0.10, dict(dreh=-9)), (7.38, 0.10, dict(dreh=9)),
                   (7.52, 0.12, dict(dreh=1, vor=2, z=-0.006, l_neig=-10, r_neig=-8)), (7.86, 0.12, dict(vor=8, y=-0.024, z=-0.046, l_neig=-2, r_neig=0)),
                   (8.20, 0.16, {n: HARPIE[n] for n in ('vor', 'dreh', 'y', 'z', 'becken_dreh', 'l_neig', 'r_neig')})], t), t, dauer, KOERPER)
    zug = max(huelle(t, z, z + 0.09, z + 0.12, z + 0.22) for z in zuege)
    k['vor'] += 1.6 * zug
    k['z'] -= 0.005 * zug

    # Kopf: jeder Blick steht still und springt weiter
    ko = spur(ruck([(0, 0, KOPF), (0.28, 0.12, dict(kopf_dreh=-26, kopf_seit=-10, kopf_nick=4, hals_dreh=-9)), (0.70, 0.13, dict(kopf_dreh=6, kopf_seit=-6, kopf_nick=-8, hals_dreh=0)),
                    (1.22, 0.13, PUTZ_KOPF), (2.20, 0.10, dict(kopf_nick=0, kopf_seit=-10)), (2.32, 0.10, PUTZ_KOPF),
                    (3.02, 0.12, dict(kopf_dreh=20, kopf_seit=-4, kopf_nick=-12, hals_dreh=7, hals_nick=-3)), (3.46, 0.12, dict(kopf_dreh=26, kopf_seit=15)),
                    (4.02, 0.13, dict(kopf_dreh=-18, kopf_seit=-9, kopf_nick=-8, hals_dreh=-6)),
                    (4.76, 0.13, dict(PUTZ_KOPF, kopf_seit=-20)), (6.12, 0.13, dict(kopf_dreh=4, kopf_seit=0, kopf_nick=-14, hals_nick=0, hals_dreh=0)),
                    (6.88, 0.10, dict(kopf_dreh=-15, kopf_seit=8, kopf_nick=-2)), (7.00, 0.10, dict(kopf_dreh=15, kopf_seit=-8)), (7.12, 0.10, dict(kopf_dreh=-15, kopf_seit=8)),
                    (7.24, 0.10, dict(kopf_dreh=15, kopf_seit=-8)), (7.36, 0.10, dict(kopf_dreh=-12, kopf_seit=6)), (7.50, 0.12, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-14)),
                    (7.88, 0.12, dict(kopf_nick=-4)), (8.30, 0.12, dict(kopf_dreh=20, kopf_seit=9, kopf_nick=-6, hals_dreh=6)), (8.95, 0.14, KOPF)], t), t, dauer, KOPF)

    # Schnabel an der Feder: `weit` laeuft in Rucken vom Kiel zur Spitze, die gezogene Feder gibt etwas nach
    an = max(huelle(t, 1.24, 1.38, 2.18, 2.28), huelle(t, 2.32, 2.43, 3.00, 3.10), huelle(t, 4.78, 4.92, 6.10, 6.20))
    lage = spur(ruck([(0, 0, dict(weit=0.145, zupf=0.0)), (1.52, 0.10, dict(weit=0.160, zupf=2.5)), (1.76, 0.10, dict(weit=0.180, zupf=4.5)), (1.98, 0.10, dict(weit=0.205, zupf=6.0)),
                      (2.20, 0.10, dict(zupf=0.0, weit=0.148)), (2.46, 0.10, dict(weit=0.175, zupf=3.0)), (2.68, 0.12, dict(weit=0.210, zupf=6.0)), (3.02, 0.10, dict(zupf=0.0)),
                      (4.00, 0.10, dict(weit=0.150)), (5.02, 0.08, dict(weit=0.158, zupf=2.0)), (5.22, 0.08, dict(weit=0.166, zupf=0.5)), (5.42, 0.08, dict(weit=0.174, zupf=3.0)),
                      (5.62, 0.08, dict(weit=0.182, zupf=1.0)), (5.84, 0.12, dict(weit=0.190, zupf=6.0)), (6.12, 0.10, dict(zupf=0.0))], t), t, dauer, dict(weit=0.145, zupf=0.0))
    offen = 0.30 * max(huelle(t, a, a + 0.08, b, b + 0.06) for a, b in ((1.24, 1.44), (2.30, 2.40), (4.78, 4.94))) + 0.10 * an + 0.18 * max(
        huelle(t, z - 0.10, z - 0.05, z - 0.03, z + 0.03) for z in zuege)
    M._harpie_haltung(p, dict(k, **ko), offen)
    p.L['sec3.R'] = B.q([(tuple(harpie.falt_achse(-1)), lage['zupf'])]) @ p.L['sec3.R']
    fig._legen(p, p.ort)
    if an > 0.0:
        ko = _schnabel_an(fig, p, ko, _feder(fig, 'sec3.R', lage['weit'], 0.006 + 0.045 * (1.0 - an)), an)
    _kopf(p, ko)
    blinzeln(p, t, (0.34, 1.28, 2.24, 3.08, 3.75, 4.08, 4.82, 6.18, 6.95, 7.56, 8.36), dauer=0.16)
    return p


# --- Imponieren ---------------------------------------------------------------------------------------------------------

TRITT = 0.46                # Sekunden je Tritt
TRITTE = ('r_', 'l_', 'r_', 'l_', 'r_', 'l_')


def harpie_display(fig, t, dauer):
    """Imponiert wie bei Balz und Drohung: duckt sich und faechert die Fluegel auf, wippt von Fuss zu Fuss und wiegt den Kopf,
    schnellt hoch, die Fluegel weit nach oben, ruft einmal und faltet alles wieder ein."""
    import harpie_clips as H
    f = lambda **a: P(pose(H.fl(1, **a), H.fl(-1, **a)))  # noqa: E731
    ruhe = f(zu=1.0, ab=13, beuge=24)
    halb = f(zu=0.75, ab=15, beuge=30)
    faecher = dict(zu=0.0, rund=0.0, ab=45, dreh=-108, beuge=100, udreh=0, hand_kipp=-74)
    zu = f(zu=0.55, rund=0.3, ab=36, dreh=-88, beuge=62, udreh=0, hand_kipp=-95)
    weit = f(**faecher)

    def neigt(w):
        """Der Faecher auf der Seite des Standbeins geht hoch, der andere sinkt. Der hohe ist enger gebeugt: Dort steht auch der
        Koerper weiter aussen, sonst ragt die Spitze aus dem Bild; der rechte steht der Kamera naeher und ist noch etwas enger."""
        return P(pose(*(H.fl(s, **dict(faecher, ab=45 + 7 * s * w, dreh=-108 - 6 * s * w, beuge=100 + 9 * (1 + s * w) + (6 if s < 0 else 0), hand_kipp=-74 - 8 * (1 + s * w) - (12 if s < 0 else 0))) for s in (1, -1))))
    hoch = f(zu=0.0, rund=0.0, ab=76, dreh=-92, beuge=80, udreh=0, hand_kipp=-14)
    zittert = f(zu=0.0, rund=0.0, ab=74, dreh=-92, beuge=84, udreh=0, hand_kipp=-26)
    t0 = 1.46                                               # erster Tritt
    t1 = t0 + len(TRITTE) * TRITT                           # beide Fuesse stehen wieder
    schuettelt = [P(pose(H.fl(1, zu=0.30 if w > 0 else 0.55, ab=16, udreh=32 + 5 * w), H.fl(-1, zu=0.55 if w > 0 else 0.30, ab=16, udreh=32 - 5 * w))) for w in (1, -1)]
    folge = [(0, 0, ruhe), (0.92, 0.14, zu), (1.10, 0.18, weit)]
    for i, a in enumerate(TRITTE):
        folge.append((t0 + i * TRITT, 0.15, neigt(1 if a == 'r_' else -1)))
    folge += [(t1, 0.15, zu), (t1 + 0.36, 0.17, hoch)]
    ruf = t1 + 0.62
    folge += [(ruf + 0.02 + 0.13 * i, 0.09, zittert if i % 2 == 0 else hoch) for i in range(6)]
    ende = ruf + 1.15                                       # faltet ein
    folge += [(ende, 0.15, weit), (ende + 0.17, 0.15, zu), (ende + 0.34, 0.14, halb), (ende + 0.66, 0.10, schuettelt[0]), (ende + 0.77, 0.10, schuettelt[1]),
              (ende + 0.88, 0.10, schuettelt[0]), (ende + 1.00, 0.12, halb), (ende + 1.34, 0.15, ruhe)]
    p = fig.folge([k + ('aus',) for k in ruck(folge, t)], t)

    duck = dict(vor=21, becken_vor=11, z=-0.115, y=0.022, dreh=0, becken_dreh=0, l_neig=5, r_neig=7)
    # Gewicht ueber dem Fuss, der stehen bleibt (x wie beim Scharren)
    ueber = {'r_': dict(x=0.118, seit=-4.0, becken_seit=3.0), 'l_': dict(x=-0.140, seit=4.0, becken_seit=-3.0)}
    keys = ruck([(0, 0, {n: HARPIE[n] for n in ('vor', 'becken_vor', 'z', 'y', 'dreh', 'becken_dreh', 'l_neig', 'r_neig', 'x', 'seit', 'becken_seit')}),
                 (0.92, 0.18, duck)]
                + [s for i, a in enumerate(TRITTE) for s in ((t0 + i * TRITT, 0.17, dict(ueber[a], z=-0.080, dreh=7 if a == 'r_' else -7, vor=17)),
                                                             (t0 + i * TRITT + 0.28, 0.12, dict(z=-0.112, vor=22)))]
                + [(t1, 0.17, dict(duck, x=0.0, seit=0, becken_seit=0, z=-0.150, vor=25, y=0.026)),
                   (t1 + 0.36, 0.16, dict(vor=-9, becken_vor=2, z=0.012, y=-0.046, l_neig=-17, r_neig=-15)),
                   (ende, 0.16, dict(vor=13, becken_vor=6, z=-0.072, y=-0.006, l_neig=2, r_neig=4)), (ende + 0.36, 0.14, dict(vor=6, becken_vor=3, z=-0.034, y=-0.024, l_neig=-3, r_neig=-1)),
                   (ende + 0.66, 0.10, dict(dreh=9)), (ende + 0.77, 0.10, dict(dreh=-7)), (ende + 0.88, 0.10, dict(dreh=9)),
                   (ende + 1.00, 0.14, {n: HARPIE[n] for n in ('vor', 'z', 'y', 'dreh', 'becken_dreh', 'l_neig', 'r_neig')})], t)
    for i, a in enumerate(TRITTE):                          # der andere Fuss tritt hoch, die Krallen schliessen sich, und stampft auf
        z = t0 + i * TRITT + 0.13
        fuss = lambda **w: {a + n: x for n, x in w.items()}  # noqa: E731
        keys += [(z, fuss(hoch=0.0, kipp=0.0, krall=0.0)), (z + 0.05, fuss(hoch=0.070, kipp=-3.0, krall=3.0)), (z + 0.12, fuss(hoch=0.132, kipp=-24.0, krall=26.0)),
                 (z + 0.16, fuss(hoch=0.132, kipp=-24.0, krall=26.0)), (z + 0.22, fuss(hoch=0.065, kipp=-3.0, krall=3.0)), (z + 0.27, fuss(hoch=0.0, kipp=0.0, krall=0.0))]
    k = spur(keys, t, dauer, KOERPER)

    blick = [(0, 0, KOPF), (0.25, 0.12, dict(kopf_dreh=12, kopf_seit=15, kopf_nick=-4, hals_dreh=5)), (0.60, 0.12, dict(kopf_dreh=-9, kopf_seit=-13, hals_dreh=-4)),
             (0.92, 0.13, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-30, hals_nick=8, hals_dreh=0))]
    for i, a in enumerate(TRITTE):                          # der Kopf pendelt gegen den Koerper, haelt an beiden Enden still
        w = 1 if a == 'r_' else -1
        blick += [(t0 + i * TRITT + 0.02, 0.12, dict(kopf_dreh=-20 * w, kopf_seit=20 * w, hals_dreh=-9 * w, kopf_nick=-26, hals_nick=6)),
                  (t0 + i * TRITT + 0.27, 0.10, dict(kopf_seit=8 * w, kopf_nick=-34, hals_nick=14))]
    blick += [(t1, 0.12, dict(kopf_dreh=0, kopf_seit=0, hals_dreh=0, kopf_nick=-22, hals_nick=10)), (t1 + 0.36, 0.14, dict(kopf_nick=-8, hals_nick=-4)),
              (ruf, 0.10, dict(kopf_nick=-17, hals_nick=-10)), (ruf + 0.62, 0.12, dict(kopf_nick=-2, hals_nick=0)), (ende - 0.16, 0.11, dict(kopf_dreh=16, kopf_seit=8)),
              (ende + 0.04, 0.12, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-16, hals_nick=4)), (ende + 0.66, 0.10, dict(kopf_dreh=-14)), (ende + 0.77, 0.10, dict(kopf_dreh=14)),
              (ende + 0.88, 0.10, dict(kopf_dreh=-14)), (ende + 1.00, 0.12, dict(kopf_dreh=0, kopf_nick=-6, hals_nick=0)),
              (ende + 1.42, 0.12, dict(kopf_dreh=-20, kopf_seit=10, hals_dreh=-7)), (ende + 1.95, 0.13, KOPF)]
    k.update(spur(ruck(blick, t), t, dauer, KOPF))
    M._harpie_haltung(p, k, max(0.45 * huelle(t, 1.06, 1.14, 1.24, 1.34), huelle(t, ruf + 0.02, ruf + 0.10, ruf + 0.56, ruf + 0.66)))
    _kopf(p, k)
    blinzeln(p, t, (0.30, 0.98, t1 + 0.05, ende + 0.08, ende + 0.70, ende + 1.48), dauer=0.16)
    return p


# --- Fluegel und Bein strecken ------------------------------------------------------------------------------------------

STEHT_L = dict(x=0.122, seit=-3.0, becken_seit=3.0, becken_dreh=0.0, dreh=0.0)       # Gewicht auf dem linken Ballen (wie beim Scharren)
STEHT_R = dict(x=-0.134, seit=3.0, becken_seit=-3.0, becken_dreh=0.0, dreh=0.0)
FUSS = {a: {a + n: HARPIE[a + n] for n in ('vor', 'seit', 'hoch', 'neig', 'kipp', 'aus', 'krall')} for a in ('l_', 'r_')}


def _absetzen(a, t0, t1):
    """Der Fuss a kommt aus der Luft auf seinen Platz der Ruhehaltung."""
    return [(t1 - 0.10, {a + 'hoch': 0.070, a + 'kipp': -6.0, a + 'krall': 5.0}), (t1, FUSS[a])] if t1 - t0 > 0.12 else [(t1, FUSS[a])]


def _wie_ruhe(*namen):
    return {n: HARPIE[n] for n in namen}


LEIB = ('vor', 'dreh', 'seit', 'x', 'y', 'z', 'becken_vor', 'becken_dreh', 'becken_seit')


def _lider(p, t, zeiten):
    """zeiten: [(Beginn, zu, ab, offen)]; laengs der Lidspalte, nur so deckt das Lid das Auge ganz."""
    import harpie_fein
    zu = max(huelle(t, *z) for z in zeiten)
    if zu > 0.0:
        for e, achse in M.lidachsen(harpie_fein.MASS).items():
            p.L['lid' + e] = B.q([(achse, 54.0 * min(1.0, 1.15 * zu))])


def harpie_stretch(fig, t, dauer):
    """Streckt sich wie ein Vogel nach dem Schlaf: Fluegel und Bein derselben Seite lang nach hinten, erst rechts, dann links, zuletzt
    hebt sie beide Fluegel halb gefaltet ueber den Ruecken und beugt den Hals vor. Gestreckt wird langsam, gewechselt in Rucken."""
    import harpie_clips as H
    haengt, locker = dict(zu=1.0, ab=13, beuge=24), dict(zu=0.95, ab=15, beuge=28)
    lang = dict(zu=0.0, rund=0.0, ab=26, vor=-10, dreh=-12, beuge=8, udreh=22, hand_kipp=-30)          # der Faecher haengt am Bein entlang
    weiter = dict(lang, ab=30, vor=-17, hand_kipp=-20)
    lang_l = dict(lang, ab=56, vor=-4, dreh=-40, udreh=14)                                          # links weiter aussen, sonst verdeckt sie der Rumpf
    weiter_l = dict(lang_l, ab=61, vor=-8, hand_kipp=-20)
    halb = dict(zu=0.60, rund=0.5, ab=24, vor=-12, dreh=-10, beuge=40, udreh=28, hand_kipp=-20)
    f = lambda li, re: P(pose(H.fl(1, **li), H.fl(-1, **re)))  # noqa: E731
    dach = dict(zu=0.55, rund=0.3, ab=112, vor=-10, dreh=-90, beuge=84, udreh=0, hand_kipp=-70)
    ruhe = f(haengt, haengt)
    t1, t2, t3 = 0.95, 4.05, 7.05                          # rechts, links, beide
    folge = [(0.0, ruhe), (t1, ruhe), (t1 + 0.30, f(locker, halb)), (t1 + 1.05, f(locker, lang), 'aus'), (t1 + 1.95, f(locker, weiter)), (t1 + 2.35, f(locker, halb)), (t1 + 2.60, ruhe),
             (t2, ruhe), (t2 + 0.30, f(halb, locker)), (t2 + 1.05, f(lang_l, locker), 'aus'), (t2 + 1.95, f(weiter_l, locker)), (t2 + 2.35, f(halb, locker)), (t2 + 2.60, ruhe),
             (t3, ruhe), (t3 + 0.30, f(halb, halb)), (t3 + 0.95, f(dach, dach), 'aus'), (t3 + 1.60, f(dict(dach, ab=120), dict(dach, ab=120))), (t3 + 1.90, f(halb, halb)), (t3 + 2.15, ruhe), (dauer, ruhe)]
    p = fig.folge(folge, t)

    def bein(a, z):
        """Hebt den Fuss a, streckt ihn lang nach hinten, spreizt die Krallen und setzt ihn zurueck."""
        n = lambda **w: {a + m: x for m, x in w.items()}  # noqa: E731
        return [(z + 0.05, FUSS[a]), (z + 0.22, n(hoch=0.115, kipp=-8, krall=9)), (z + 0.60, n(hoch=0.150, kipp=-20)), (z + 1.00, n(vor=-0.33, hoch=0.140, neig=-26, kipp=-34, krall=30, aus=5)),
                (z + 1.35, n(krall=30)), (z + 1.60, n(krall=-7)), (z + 1.95, n(vor=-0.36, hoch=0.145, neig=-28, kipp=-38, krall=-7, aus=5)), (z + 2.12, n(krall=20, hoch=0.160)),
                (z + 2.38, n(vor=FUSS[a][a + 'vor'], hoch=0.080, neig=-4, kipp=-6, krall=5)), (z + 2.52, FUSS[a])]
    keys = [(0.62, _wie_ruhe(*LEIB)), (t1, dict(STEHT_L, vor=6, y=-0.027, z=-0.020, becken_vor=3)), (t1 + 1.05, dict(STEHT_L, vor=17, becken_vor=10, y=-0.030, z=-0.034, dreh=-7, becken_dreh=-6)),
            (t1 + 1.95, dict(STEHT_L, vor=19, becken_vor=12, y=-0.034, z=-0.026, dreh=-9, becken_dreh=-8)), (t1 + 2.52, dict(STEHT_L, vor=6, becken_vor=3, y=-0.027, z=-0.024)),
            (t2, dict(STEHT_R, vor=6, becken_vor=3, y=-0.020, z=-0.024)), (t2 + 1.05, dict(STEHT_R, vor=17, becken_vor=10, y=0.004, z=-0.034, dreh=-9, becken_dreh=-4)),
            (t2 + 1.95, dict(STEHT_R, vor=19, becken_vor=12, y=0.0, z=-0.026, dreh=-12, becken_dreh=-5)), (t2 + 2.52, dict(STEHT_R, vor=6, becken_vor=3, y=-0.020, z=-0.024)),
            (t3, _wie_ruhe(*LEIB)), (t3 + 0.95, dict(vor=20, becken_vor=9, z=-0.050, y=-0.006, dreh=0, becken_dreh=0, x=0.0, seit=0, becken_seit=0)),
            (t3 + 1.60, dict(vor=22, becken_vor=10, z=-0.044, y=-0.004)), (t3 + 2.15, _wie_ruhe(*LEIB))] + bein('r_', t1) + bein('l_', t2)
    k = spur(keys, t, dauer, KOERPER)
    k.update(spur(ruck([(0, 0, KOPF), (0.25, 0.12, dict(kopf_dreh=-20, kopf_seit=-6, hals_dreh=-7)), (0.70, 0.13, dict(KOPF, kopf_nick=-10)),
                        (t1 + 0.35, 0.55, dict(kopf_nick=-24, hals_nick=8, kopf_dreh=10, hals_dreh=6)), (t1 + 1.55, 0.13, dict(kopf_seit=10, kopf_dreh=16)), (t1 + 2.15, 0.13, dict(KOPF, kopf_nick=-12)),
                        (t1 + 2.65, 0.12, dict(kopf_dreh=22, kopf_seit=8, hals_dreh=7)), (t2 - 0.05, 0.12, dict(KOPF, kopf_nick=-10)),
                        (t2 + 0.35, 0.55, dict(kopf_nick=-24, hals_nick=8, kopf_dreh=-10, hals_dreh=-6)), (t2 + 1.55, 0.13, dict(kopf_seit=-10, kopf_dreh=-16)), (t2 + 2.15, 0.13, dict(KOPF, kopf_nick=-12)),
                        (t3 + 0.20, 0.60, dict(kopf_nick=2, hals_nick=22)), (t3 + 1.70, 0.16, dict(KOPF, kopf_nick=-16)), (t3 + 2.15, 0.10, dict(kopf_dreh=13, kopf_nick=-6)),
                        (t3 + 2.26, 0.10, dict(kopf_dreh=-13)), (t3 + 2.37, 0.12, KOPF)], t), t, dauer, KOPF))
    M._harpie_haltung(p, k, 0.55 * huelle(t, t3 + 0.45, t3 + 0.85, t3 + 1.35, t3 + 1.65))
    _kopf(p, k)
    _lider(p, t, ((t1 + 0.75, t1 + 1.00, t1 + 1.40, t1 + 1.52), (t2 + 0.75, t2 + 1.00, t2 + 1.40, t2 + 1.52), (t3 + 0.55, t3 + 0.85, t3 + 1.45, t3 + 1.70)))
    return p


# --- Insekt fangen ------------------------------------------------------------------------------------------------------

FANG = 4.70                 # hier schliesst sich der Schnabel um das Insekt


def harpie_snap(fig, t, dauer):
    """Etwas Unsichtbares schwirrt um sie herum: der Kopf folgt ihm in Rucken, sie schnappt daneben, es fliegt hoeher, sie duckt sich,
    schnellt hoch und faengt es; dann wirft sie den Kopf zurueck, schluckt zweimal und schuettelt zufrieden das Gefieder."""
    import harpie_clips as H
    f = lambda **a: P(pose(H.fl(1, **a), H.fl(-1, **a)))  # noqa: E731
    ruhe, halb = f(zu=1.0, ab=13, beuge=24), f(zu=0.75, ab=17, beuge=30)
    auf = f(zu=0.10, rund=0.1, ab=48, vor=-30, dreh=-60, beuge=40, udreh=0, hand_kipp=-60)       # stuetzt sich beim Vorschnellen
    links, rechts = (P(pose(H.fl(1, zu=0.25 if w > 0 else 0.55, ab=16, udreh=32 + 5 * w), H.fl(-1, zu=0.55 if w > 0 else 0.25, ab=16, udreh=32 - 5 * w))) for w in (1, -1))
    p = fig.folge([k + ('aus',) for k in ruck([(0, 0, ruhe), (2.42, 0.12, auf), (2.86, 0.16, halb), (3.30, 0.16, ruhe), (4.12, 0.14, halb), (FANG - 0.16, 0.13, auf), (FANG + 0.42, 0.18, halb),
                                               (6.80, 0.10, links), (6.91, 0.10, rechts), (7.02, 0.10, links), (7.13, 0.10, rechts), (7.26, 0.12, halb), (7.60, 0.16, ruhe)], t)], t)
    k = spur(ruck([(0, 0, _wie_ruhe(*LEIB, 'l_neig', 'r_neig')), (1.62, 0.16, dict(vor=9, dreh=9, becken_dreh=-1, z=-0.040)), (2.20, 0.14, dict(vor=4, z=-0.075, y=-0.020)),
                   (2.42, 0.10, dict(vor=22, becken_vor=9, dreh=15, z=-0.040, y=-0.044, l_neig=-9, r_neig=-7)), (2.86, 0.16, dict(vor=8, becken_vor=4, dreh=6, z=-0.030, y=-0.027, l_neig=-4, r_neig=-2)),
                   (3.36, 0.14, dict(vor=1, becken_vor=2, dreh=-4, z=-0.020)), (4.12, 0.16, dict(vor=12, becken_vor=8, dreh=-7, z=-0.125, y=0.010, l_neig=6, r_neig=8)),
                   (FANG - 0.16, 0.12, dict(vor=6, becken_vor=2, dreh=-12, z=0.014, y=-0.052, l_neig=-18, r_neig=-16)), (FANG + 0.42, 0.18, _wie_ruhe(*LEIB, 'l_neig', 'r_neig')),
                   (5.70, 0.16, dict(vor=-2, z=-0.014)), (6.50, 0.18, dict(vor=6, z=-0.040)), (6.80, 0.10, dict(dreh=11)), (6.91, 0.10, dict(dreh=-7)), (7.02, 0.10, dict(dreh=11)),
                   (7.13, 0.10, dict(dreh=-7)), (7.26, 0.14, _wie_ruhe(*LEIB))], t), t, dauer, KOERPER)
    ko = spur(ruck([(0, 0, KOPF), (0.30, 0.09, dict(kopf_dreh=-34, hals_dreh=-12, kopf_nick=-10)), (0.62, 0.08, dict(kopf_dreh=-26, kopf_seit=-10, kopf_nick=-20)), (0.86, 0.08, dict(kopf_dreh=-10, kopf_nick=-26, hals_dreh=-4)),
                    (1.08, 0.08, dict(kopf_dreh=12, kopf_seit=6, kopf_nick=-24, hals_dreh=5)), (1.30, 0.08, dict(kopf_dreh=30, kopf_seit=0, kopf_nick=-10, hals_dreh=11)), (1.62, 0.09, dict(kopf_dreh=34, kopf_nick=4, hals_nick=4)),
                    (1.92, 0.09, dict(kopf_seit=14)), (2.20, 0.10, dict(kopf_seit=0, kopf_dreh=26, kopf_nick=-8, hals_nick=-10)), (2.42, 0.09, dict(kopf_dreh=22, kopf_nick=-12, hals_nick=20)),
                    (2.86, 0.12, dict(kopf_dreh=30, kopf_nick=8, hals_nick=6)), (3.08, 0.08, dict(kopf_dreh=8, kopf_nick=-14, hals_nick=0, hals_dreh=3)), (3.26, 0.08, dict(kopf_dreh=-14, kopf_nick=-28, hals_dreh=-5)),
                    (3.52, 0.08, dict(kopf_dreh=-24, kopf_seit=-12, kopf_nick=-34, hals_dreh=-8)), (3.82, 0.08, dict(kopf_dreh=-12, kopf_seit=8, kopf_nick=-36, hals_nick=-6)),
                    (4.12, 0.14, dict(kopf_dreh=-14, kopf_seit=0, kopf_nick=-38, hals_nick=-4)), (FANG - 0.16, 0.10, dict(kopf_dreh=-12, kopf_nick=-30, hals_nick=10)),
                    (FANG + 0.42, 0.14, dict(kopf_dreh=0, hals_dreh=0, kopf_nick=-4, hals_nick=2)), (FANG + 0.64, 0.08, dict(kopf_seit=11)), (FANG + 0.74, 0.08, dict(kopf_seit=-11)), (FANG + 0.84, 0.08, dict(kopf_seit=0)),
                    (5.70, 0.14, dict(kopf_nick=-42, hals_nick=-14)), (6.02, 0.08, dict(kopf_nick=-32, hals_nick=-6)), (6.12, 0.10, dict(kopf_nick=-42, hals_nick=-14)), (6.30, 0.08, dict(kopf_nick=-32, hals_nick=-6)),
                    (6.50, 0.14, dict(kopf_nick=-8, hals_nick=2)), (6.80, 0.10, dict(kopf_dreh=-13)), (6.91, 0.10, dict(kopf_dreh=13)), (7.02, 0.10, dict(kopf_dreh=-13)), (7.13, 0.10, dict(kopf_dreh=13)),
                    (7.26, 0.12, dict(kopf_dreh=0, kopf_seit=0, kopf_nick=-8, hals_nick=0)), (7.55, 0.12, dict(kopf_dreh=12, kopf_seit=12)), (8.10, 0.13, KOPF)], t), t, dauer, KOPF)
    k.update(ko)
    offen = max(huelle(t, 2.40, 2.47, 2.49, 2.55), 0.95 * huelle(t, FANG - 0.18, FANG - 0.08, FANG - 0.05, FANG + 0.01), 0.10 * huelle(t, FANG, FANG + 0.02, 5.66, 5.72),
                *(0.42 * huelle(t, z, z + 0.05, z + 0.08, z + 0.14) for z in (5.80, 6.10)))
    M._harpie_haltung(p, k, offen)
    _kopf(p, k)
    blinzeln(p, t, (0.32, 1.32, 2.90, 3.28, FANG + 0.44, 6.54, 7.58), dauer=0.15)
    return p


# --- Einnicken ----------------------------------------------------------------------------------------------------------

SCHRECK = 7.35              # sie kippt und wacht auf


def harpie_doze(fig, t, dauer):
    """Schlaeft im Stehen: zieht ein Bein hoch, steckt den Schnabel in den rechten Fluegel und atmet tief; sie neigt sich langsam zur
    Seite, kippt fast um, reisst die Fluegel auf, stampft den Fuss auf, faengt sich und sieht sich um, ob es jemand gesehen hat."""
    import harpie_clips as H
    f = lambda li, re: P(pose(H.fl(1, **li), H.fl(-1, **re)))  # noqa: E731
    haengt, halb = dict(zu=1.0, ab=13, beuge=24), dict(zu=0.75, ab=16, beuge=30)
    ruhe = f(haengt, haengt)
    deckt = f(dict(zu=1.0, ab=11, beuge=26), dict(zu=0.88, ab=50, vor=20, dreh=-30, beuge=128, udreh=-60, hand_kipp=-70))
    weg = f(dict(zu=1.0, ab=12, beuge=25), dict(zu=0.60, ab=44, vor=16, dreh=-15, beuge=80, udreh=-35, hand_kipp=-70))
    weit = f(dict(zu=0.0, rund=0.0, ab=82, dreh=-92, beuge=62, udreh=0, hand_kipp=-40), dict(zu=0.0, rund=0.0, ab=66, dreh=-92, beuge=70, udreh=0, hand_kipp=-40))
    tief = f(dict(zu=0.05, rund=0.0, ab=44, dreh=-80, beuge=52, udreh=0, hand_kipp=-60), dict(zu=0.05, rund=0.0, ab=44, dreh=-80, beuge=58, udreh=0, hand_kipp=-60))
    hoch = f(dict(zu=0.0, rund=0.0, ab=74, dreh=-92, beuge=74, udreh=0, hand_kipp=-34), dict(zu=0.0, rund=0.0, ab=74, dreh=-92, beuge=78, udreh=0, hand_kipp=-34))
    s = SCHRECK
    kippt = f(dict(zu=0.95, ab=44, beuge=20), dict(zu=0.88, ab=50, vor=20, dreh=-30, beuge=128, udreh=-60, hand_kipp=-70))     # der linke Arm haengt senkrecht, wenn sie kippt
    p = fig.folge([(0.0, ruhe), (1.25, ruhe), (1.80, weg), (2.40, deckt, 'aus'), (4.90, deckt), (5.70, f(dict(zu=1.0, ab=20, beuge=26), dict(zu=0.88, ab=50, vor=20, dreh=-30, beuge=128, udreh=-60, hand_kipp=-70))),
                   (s - 0.45, f(dict(zu=1.0, ab=26, beuge=26), dict(zu=0.88, ab=50, vor=20, dreh=-30, beuge=128, udreh=-60, hand_kipp=-70))), (s, kippt), (s + 0.05, weg), (s + 0.17, weit, 'aus'), (s + 0.32, tief), (s + 0.47, hoch, 'aus'), (s + 0.62, tief), (s + 0.77, hoch, 'aus'),
                   (s + 0.98, tief), (s + 1.25, f(halb, halb), 'aus'), (s + 2.30, f(halb, halb)), (s + 2.48, ruhe, 'aus'), (dauer, ruhe)], t)
    n = lambda **w: {'r_' + m: x for m, x in w.items()}  # noqa: E731
    steht = dict(x=0.125, seit=-1.0, becken_seit=3.0, becken_dreh=-2.0, dreh=0.0, y=-0.030, vor=6.0, z=-0.022, becken_vor=3.0)
    keys = [(0.55, _wie_ruhe(*LEIB)), (1.00, steht), (0.95, FUSS['r_']), (1.12, n(hoch=0.075, kipp=-4, krall=6)), (1.45, n(hoch=0.190, vor=-0.060, seit=-0.012, kipp=-34, krall=34, aus=4)),
            (2.40, dict(steht, vor=10, z=-0.040, dreh=-6)), (4.90, dict(steht, vor=11, z=-0.046, dreh=-6)),
            (5.70, dict(x=0.140, seit=2.0)), (6.05, dict(x=0.136, seit=1.0)), (s - 0.30, dict(x=0.195, seit=11.0, becken_seit=-1.0, vor=13)), (s, dict(x=0.265, seit=21.0, becken_seit=-7.0, vor=14, z=-0.052, dreh=-6)),
            (s, n(hoch=0.190, vor=-0.060, seit=-0.012, kipp=-34, krall=34, aus=4)), (s + 0.12, n(hoch=0.250, seit=0.050, vor=-0.02, kipp=-20, krall=-7, aus=14)), (s + 0.40, n(hoch=0.10, seit=0.06, kipp=-6, krall=-5)),
            (s + 0.50, n(hoch=0.0, vor=-0.105, seit=0.055, kipp=0, krall=0, aus=16)),
            (s + 0.16, dict(x=0.165, seit=-8.0, becken_seit=4.0, vor=-3, z=-0.030, dreh=4)), (s + 0.50, dict(x=0.060, seit=-3.0, becken_seit=0, vor=14, becken_vor=8, z=-0.115, y=0.004, dreh=2)),
            (s + 0.98, dict(x=0.040, seit=0, vor=14, becken_vor=8, z=-0.105, y=0.004)), (s + 1.25, dict(x=0.020, vor=6, becken_vor=3, z=-0.034, y=-0.027)),
            (s + 1.95, dict(x=0.020, seit=0, becken_seit=0)), (s + 2.16, dict(STEHT_L, vor=5, z=-0.022, becken_vor=3)), (s + 2.40, dict(STEHT_L, vor=5)), (s + 2.72, _wie_ruhe(*LEIB)),
            (s + 2.14, n(hoch=0.0, seit=0.055, aus=16, kipp=0, krall=0)), (s + 2.26, n(hoch=0.065, kipp=-6, krall=5)), (s + 2.38, FUSS['r_'])]
    k = spur(keys, t, dauer, KOERPER)
    schlaf = huelle(t, 2.6, 3.4, s - 0.1, s)
    atem = 0.5 - 0.5 * M.welle(t, 1.9, 0.25)
    k['vor'] -= 2.2 * atem * schlaf
    k['z'] += 0.005 * atem * schlaf
    steckt = dict(hals_nick=16, hals_dreh=-24, kopf_dreh=-44, kopf_nick=14, kopf_seit=-14)
    k.update(spur(ruck([(0, 0, KOPF), (0.30, 0.13, dict(kopf_dreh=14, kopf_seit=5, hals_dreh=5)), (0.95, 0.30, dict(KOPF, kopf_nick=2)), (1.90, 0.50, steckt), (s - 0.02, 0.10, dict(KOPF, kopf_nick=-26, hals_nick=-8)),
                        (s + 0.50, 0.10, dict(kopf_nick=-18, hals_nick=6, kopf_dreh=18, hals_dreh=6)), (s + 0.80, 0.09, dict(kopf_dreh=-18, hals_dreh=-6)), (s + 1.22, 0.12, dict(KOPF, kopf_dreh=30, hals_dreh=10)),
                        (s + 1.62, 0.10, dict(kopf_dreh=-30, hals_dreh=-10)), (s + 2.05, 0.12, dict(kopf_dreh=-4, hals_dreh=0, kopf_seit=9)), (s + 2.62, 0.13, KOPF)], t), t, dauer, KOPF))
    M._harpie_haltung(p, k, 0.8 * huelle(t, s + 0.03, s + 0.10, s + 0.42, s + 0.52))
    _kopf(p, k)
    _lider(p, t, ((0.95, 1.30, 1.42, 1.62), (1.75, 2.35, s - 0.03, s + 0.03), (s + 0.80, s + 0.86, s + 0.88, s + 0.95), (s + 1.64, s + 1.70, s + 1.72, s + 1.79)))
    return p


# --- Ruhe, Teil 3: doest ------------------------------------------------------------------------------------------------

def harpie_idle_c(fig, t, dauer):
    """Teil 3 der Ruhe: sieht kurz zur Seite, sinkt auf den Ballen zusammen, der Kopf zwischen die Schultern, schliesst zweimal langsam
    die Lider und atmet tief; dann sieht sie wieder nach vorn und richtet sich sanft auf. Nur die zwei Blicke rucken."""
    import harpie_fein
    sinkt = dict(z=-0.058, y=-0.020, vor=8.5, becken_vor=5.0, dreh=1.0)
    k = spur([(0.6, {n: HARPIE[n] for n in sinkt}), (2.7, sinkt), (4.5, sinkt), (6.8, {n: HARPIE[n] for n in sinkt})], t, dauer, KOERPER)
    blick = spur(ruck([(0, 0, dict(kopf_dreh=0, kopf_seit=0, hals_dreh=0)), (0.75, 0.20, dict(kopf_dreh=8, kopf_seit=3, hals_dreh=3)),
                       (5.25, 0.22, dict(kopf_dreh=0, kopf_seit=0, hals_dreh=0))], t), t, dauer, {n: 0.0 for n in ('kopf_dreh', 'kopf_seit', 'hals_dreh')})
    tief = huelle(t, 0.9, 2.9, 4.6, 6.7)                                    # der Hals legt sich vor, der Kopf bleibt dabei waagerecht
    k.update(blick, hals_nick=13.0 * tief, kopf_nick=HARPIE['kopf_nick'] - 13.0 * tief)
    p = M.harpie_pose(k, 1.7 * (0.5 + 0.5 * M.welle(t, dauer / 2, -0.25)))
    lid = max(M.stufe(0.0, 1.0, 1.0 - abs(t - z) / halb) for z, halb in ((2.35, 0.75), (4.20, 0.95)))      # langsam zu, langsam auf
    for e, achse in M.lidachsen(harpie_fein.MASS).items():                  # laengs der Lidspalte: nur so deckt das Lid das Auge ganz
        p.L['lid' + e] = B.q([(achse, 54.0 * min(1.0, 1.15 * lid))])
    return p


CLIPS = [('idle_c', harpie_idle_c, 7.0), ('preen', harpie_preen, 9.6), ('display', harpie_display, 8.8),
         ('stretch', harpie_stretch, 9.8), ('snap', harpie_snap, 8.6), ('doze', harpie_doze, 10.4)]            # (Name, Funktion(fig, t, dauer), Dauer in Sekunden)
