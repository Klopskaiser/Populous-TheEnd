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
    schnabel = harpie_arten.spitze()                        # in der Ruhehaltung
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


CLIPS = [('idle_c', harpie_idle_c, 7.0), ('preen', harpie_preen, 9.6), ('display', harpie_display, 8.8)]            # (Name, Funktion(fig, t, dauer), Dauer in Sekunden)
