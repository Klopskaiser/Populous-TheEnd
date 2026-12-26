# -*- coding: utf-8 -*-
"""Fuchsmagierin: weitere Einlagen im Kampagnenmenue (seit 2026-12-24). Bausteine kommen aus menue_clips.py.
Jeder Clip beginnt und endet in Bild 1 des Idle. menue.py haengt CLIPS an die Liste der Figur an.

    toss    wirft das Fuchsfeuer hoch, sieht ihm nach, faengt es mit der anderen Hand und pustet es aus
    pounce  Maeuselsprung: horcht mit schiefem Kopf, duckt sich, springt, landet mit den Haenden voran; nichts gefangen
    groom   putzt Ohr und Wange mit dem Handruecken wie eine Katze, schuettelt danach den Kopf
    ring    Feuerreigen: drei Fuchsfeuer fliegen aus der linken Hand um sie herum und vereinen sich in der rechten
    twirl   dreht sich einmal auf dem linken Ballen, die Rute schwingt nach, kleine Verneigung
    curl    Einrollen: tritt um den Liegeplatz, kippt auf die Seite, die Rute legt sich um sie; doest, schreckt auf, steht auf
    peek    Versteckspiel: haelt sich die Rute vors Gesicht, lugt rechts und links daran vorbei, laesst sie fallen
    idle_c  dritter, ruhiger Teil der Ruhe: lauscht mit schraegem Kopf, das Gewicht sinkt auf ein Bein

Ein Clip ist eine Spur aus Schluesselwerten je Stellgroesse (RUHE nennt alle), weich durchlaufen (fee_menue.fluss). Die Haende
folgen in den Griffen festen Punkten (hand()). Laengen: + ist vor, hoch, zur jeweiligen Koerperseite."""
import math

from mathutils import Quaternion, Vector

import bewegung as B
import fuchsfeuer as FF
import menue_clips as M
import rute_menue as R
from bewegung import Z, P, pose
from fee_menue import fluss
from menue_clips import huelle, stufe, welle

V = Vector
RUHE = dict(M.FUCHS, al_udreh=0.0, ar_udreh=0.0)


def lesen(keys, t, dauer):
    aus = {}
    for name, r in RUHE.items():
        aus[name] = fluss([(0.0, r)] + sorted((z, k[name]) for z, k in keys if name in k) + [(dauer, r)], t)
    return aus


def arme(wer='lr', **w):
    return {'a%s_%s' % (s, n): x for n, x in w.items() for s in wer}


def rest(*namen):
    """Ruhewerte der genannten Stellgroessen (ganze Namen oder Anfaenge wie 'al_')."""
    return {n: r for n, r in RUHE.items() if any(n == a or a.endswith('_') and n.startswith(a) for a in namen)}


KOPF = rest('kopf_', 'hals_')
RUMPF = rest('x', 'y', 'z', 'vor', 'dreh', 'seit', 'becken_')


def haltung(fig, k):
    """Wie wolf_pose, dazu die Drehung des Unterarms; reicht ein Bein nicht bis zum Fuss, sinkt der Koerper."""
    p = M.wolf_pose(k, M._fuchs_maul)
    for s, a in ((1, 'al_'), (-1, 'ar_')):
        if k[a + 'udreh']:
            p.L.update(P(B.arm(s, ab=k[a + 'ab'], vor=k[a + 'vor'], beuge=k[a + 'beuge'], dreh=k[a + 'dreh'], udreh=k[a + 'udreh'],
                               hand_knick=k[a + 'knick'])).L)
    gh = fig.G(p, 'hips')
    for s in (1, -1):
        d = fig.A0[s] + p.ziel[s] - V((0.0, 0.0, fig.sohle)) - (fig.h0 + p.ort + gh @ (fig.J0[s] - fig.h0))
        lang = 0.999 * (fig.l1 + fig.l2)
        p.ort.z -= max(0.0, -d.z - math.sqrt(max(0.0, lang * lang - d.x * d.x - d.y * d.y)))
    return p


def atem(k, t, dauer, staerke=1.0):
    return M.atmen(k, t, staerke, periode=dauer / max(1, round(dauer / 3.7)))


def hand(fig, p, s, ziel, u, zeigt, flaeche, pol, knick=24.0):
    M.greifen(fig, p, s, V(ziel), u, pol, zeigt, flaeche, fig.arm_punkte(s), knick)


def bahn(keys, t):
    """Punkt auf einer weichen Bahn: keys = [(Zeit, (x, y, z))]."""
    return V([fluss([(z, o[i]) for z, o in keys], t) for i in range(3)])


# =============================================================================
# Fuchsfeuer werfen
# =============================================================================
AB, AN = 2.62, 3.72                     # die Flamme verlaesst die rechte Hand, liegt in der linken
SCHALE_R = ((-0.40, -0.90, 0.10), (0.10, 0.05, 1.0), (-0.40, 0.70, -0.60))       # Finger, Handflaeche, Ellbogen
SCHALE_L = ((0.40, -0.90, 0.10), (-0.10, 0.05, 1.0), (0.40, 0.70, -0.60))
BAHN_R = [(0.0, (-0.38, -0.20, 1.02)), (1.4, (-0.355, -0.255, 1.13)), (1.95, (-0.350, -0.255, 1.14)), (2.34, (-0.345, -0.240, 1.00)), (AB, (-0.315, -0.265, 1.29)),
          (2.85, (-0.315, -0.265, 1.35)), (3.35, (-0.36, -0.24, 1.20)), (4.2, (-0.40, -0.18, 1.02))]
BAHN_L = [(0.0, (0.40, -0.18, 1.00)), (2.6, (0.40, -0.20, 1.04)), (3.35, (0.345, -0.255, 1.20)), (AN, (0.335, -0.260, 1.17)), (4.02, (0.345, -0.245, 1.03)), (4.6, (0.330, -0.255, 1.13)),
          (5.6, (0.315, -0.265, 1.19)), (6.3, (0.335, -0.250, 1.15)), (7.6, (0.40, -0.18, 1.00))]


def fuchs_toss(fig, t, dauer):
    keys = [
        # rechts: ansehen
        (1.5, dict(kopf_dreh=-24, hals_dreh=-9, kopf_nick=19, hals_nick=8, kopf_seit=4, x=-0.026, becken_seit=-3.0, seit=2.0, dreh=-3, becken_dreh=-4)),
        (1.95, dict(kopf_dreh=-24, hals_dreh=-9, kopf_nick=18, hals_nick=8, kopf_seit=6, z=-0.014, vor=0, l_neig=0, r_neig=0)),
        # ausholen, hochwerfen
        (2.34, dict(z=-0.072, vor=9, kopf_nick=20, hals_nick=8, dreh=-9, becken_vor=2, rute_hoch=2)),
        (AB, dict(z=0.004, vor=-3, kopf_nick=-2, hals_nick=-2, kopf_dreh=-20, dreh=-2, becken_vor=0, l_neig=-10, r_neig=-10)),
        (3.05, dict(z=0.006, vor=-7, kopf_nick=-24, hals_nick=-12, kopf_dreh=-4, hals_dreh=-1, kopf_seit=0, x=0.004, becken_seit=0, seit=0, dreh=3, l_neig=-10, r_neig=-10, maul=0.22,
                    rute_hoch=20, rute_bogen=30)),
        (3.45, dict(kopf_dreh=17, hals_dreh=7, kopf_nick=-9, hals_nick=-4, x=0.024, vor=-2, l_neig=-3, r_neig=-6)),
        # fangen: der Koerper gibt nach
        (AN, dict(kopf_dreh=25, hals_dreh=9, kopf_nick=10, hals_nick=4, z=-0.014, x=0.030, becken_seit=2.8, seit=-2.0, dreh=6, maul=0.0, l_neig=0, r_neig=0)),
        (4.02, dict(z=-0.058, vor=8, kopf_nick=20, hals_nick=8, rute_hoch=5, rute_bogen=16)),
        (4.7, dict(z=-0.012, vor=1, kopf_nick=15, hals_nick=6, kopf_seit=-6)),
        # Luft holen und auspusten
        (5.15, dict(vor=-4, kopf_nick=9, hals_nick=1, maul=0.0, kopf_seit=-2, kopf_dreh=25, hals_dreh=9)),
        (5.45, dict(vor=5, kopf_nick=13, hals_nick=11, maul=0.26, kopf_dreh=26, hals_dreh=11, x=0.034)), (5.95, dict(vor=6, kopf_nick=13, hals_nick=12, maul=0.24, kopf_dreh=26, hals_dreh=11)),
        (6.35, dict(maul=0.0, vor=1, kopf_seit=5, kopf_nick=13, hals_nick=6, x=0.030, becken_seit=2.8, seit=-2.0, dreh=5, z=-0.012)),
        (7.0, dict(kopf_dreh=2, hals_dreh=0, kopf_nick=2, hals_nick=0, kopf_seit=6)),
        (7.8, dict(RUMPF, **KOPF)),
        (1.6, rest('al_')), (2.30, arme('l', ab=25, vor=6, beuge=26)), (3.0, arme('l', ab=25, vor=6, beuge=26)),      # die Linke haelt Abstand vom Rock
        (3.3, rest('ar_')), (3.95, arme('r', ab=23, vor=2, beuge=26)), (4.8, rest('ar_')),
        (0.8, dict(rute_seit=-6)), (1.9, dict(rute_seit=9)), (2.6, dict(rute_seit=2)), (3.2, dict(rute_seit=-10)), (4.0, dict(rute_seit=16)), (5.0, dict(rute_seit=4)),
        (6.1, dict(rute_seit=-12)), (7.0, dict(rute_seit=0)), (7.8, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    p = haltung(fig, atem(stell(t), t, dauer, 0.7))
    R.haltung(fig, p, stell, t, dauer)
    hand(fig, p, -1, bahn(BAHN_R, t), huelle(t, 0.35, 1.5, 3.0, 4.5), *SCHALE_R)
    hand(fig, p, 1, bahn(BAHN_L, t), huelle(t, 2.3, 3.4, 6.3, 7.9), *SCHALE_L)
    an = huelle(t, 1.05, 1.75, 5.40, 6.02)
    if an > 0.0:
        fig._legen(p, p.ort)
        gross, nx, ny, streck = FF.flackern(t, an)
        liegt = [fig.lage(h) @ V((0, 0.066, 0)) + V((0, 0, 0.046)) for h in ('hand.R', 'hand.L')]
        if t <= AB:
            ort = liegt[0]
        elif t >= AN:
            ort = liegt[1]
        else:                                                   # Wurf: die Enden sitzen genau auf den Haenden
            u = (t - AB) / (AN - AB)
            a, b = START, V((0.335, -0.325, 1.215))
            ort = a.lerp(b, u) + V((0.0, -0.02 * math.sin(math.pi * u), 4.0 * 0.62 * u * (1.0 - u)))
            ort = ort.lerp(liegt[1], stufe(0.80, 1.0, u)).lerp(liegt[0], 1.0 - stufe(0.0, 0.10, u))
            steigt = 1.0 - 2.0 * u                              # beim Steigen gestaucht, beim Fallen lang nach oben gezogen
            streck *= 1.0 - 0.22 * steigt
            ny += -16.0 * math.sin(math.pi * u)
            gross *= 1.0 + 0.15 * math.sin(math.pi * u)
        pust = huelle(t, 5.35, 5.5, 5.95, 6.05)                  # weg vom Mund: nach aussen und vorn
        nx, ny = nx + 38.0 * pust, ny + 40.0 * pust
        p.feuer = (ort, gross, nx, ny, streck)
    return p


START = V((-0.315, -0.325, 1.335))


# =============================================================================
# Maeuselsprung
# =============================================================================
SPRUNG, BODEN = 3.72, 4.46              # die Laeufe verlassen den Boden, die Haende sind auf dem Fleck
LAEUFE = 0.10                           # so viel spaeter kommen die Laeufe auf
FLECK = (0.108, -0.325, 0.100)          # Handgelenke am Boden (x je Seite)


def fuchs_pounce(fig, t, dauer):
    a, b = SPRUNG, BODEN
    hinten = dict(l_vor=-0.02, l_seit=0.035, r_vor=-0.10, r_seit=0.045)
    hocke = dict(z=-0.405, y=0.085, x=0.0, becken_vor=30, becken_dreh=0, becken_seit=0, vor=62, dreh=0, seit=0, l_neig=-4, r_neig=-6)
    keys = [
        # horcht nach unten, erst mit dem einen, dann mit dem anderen Ohr
        (0.35, dict(KOPF, **RUMPF)), (1.0, dict(vor=9, kopf_nick=20, hals_nick=14, kopf_dreh=-5, hals_dreh=0, kopf_seit=19, z=-0.030, x=-0.018, dreh=-2, seit=2)),
        (1.75, dict(vor=9, kopf_nick=20, hals_nick=14, kopf_seit=19, x=-0.018, seit=2)), (2.05, dict(vor=11, kopf_nick=20, kopf_seit=-19, kopf_dreh=3, x=0.018, seit=-2, z=-0.034)),
        (2.65, dict(vor=12, kopf_nick=20, hals_nick=14, kopf_seit=-19, kopf_dreh=3, x=0.018, seit=-2, z=-0.036)),
        # duckt sich, die Haende gehen aussen am Rock vorbei nach hinten
        (2.3, rest('al_', 'ar_')), (2.85, arme(ab=36, vor=12, beuge=52, knick=10)),
        (3.20, dict(arme(ab=30, vor=-16, beuge=34, knick=6), vor=31, becken_vor=17, z=-0.235, y=0.055, x=0.0, seit=0, dreh=0, becken_dreh=0, becken_seit=0, kopf_nick=-8, hals_nick=2,
                    kopf_seit=0, kopf_dreh=0, l_neig=6, r_neig=-4)),
        (3.52, dict(arme(ab=31, vor=-22, beuge=36, knick=6), vor=35, becken_vor=19, z=-0.260, y=0.060, kopf_nick=-10, hals_nick=2, l_neig=6, r_neig=-4)),
        # Absprung
        (a, dict(arme(ab=22, vor=34, beuge=98, knick=26), vor=4, becken_vor=4, z=0.010, y=-0.045, kopf_nick=6, hals_nick=4, l_neig=-30, r_neig=-32, l_kipp=0, r_kipp=0)),
        # oben: der Kopf voran, die Beine ziehen nach
        (a + 0.27, dict(arme(ab=22, vor=46, beuge=100, knick=30), vor=34, becken_vor=10, y=0.02, kopf_nick=14, hals_nick=10, l_neig=-10, r_neig=-10, l_kipp=-34, r_kipp=-40)),
        (b - 0.26, arme(ab=26, vor=84, beuge=62, knick=14)), (b - 0.10, dict(arme(ab=33, vor=80, beuge=24, knick=8), vor=64, becken_vor=25, y=0.05, kopf_nick=0, hals_nick=6, l_kipp=-26, r_kipp=-31, l_neig=-18, r_neig=-18)),
        (b + 0.09, dict(l_kipp=-3, r_kipp=-8, l_neig=-22, r_neig=-22)), (b + 0.17, dict(l_kipp=0, r_kipp=0)),
        (b, dict(z=-0.160)), (b + 0.22, dict(hocke, kopf_nick=-2, hals_nick=6)),
        (b + 0.45, dict(hocke, z=-0.395, kopf_nick=-4, hals_nick=6, kopf_seit=0)),
        # sieht unter den Haenden nach
        (5.25, dict(hocke, vor=64, kopf_nick=6, hals_nick=14, kopf_seit=13, kopf_dreh=-7)), (5.75, dict(hocke, vor=64, kopf_nick=6, hals_nick=14, kopf_seit=13, kopf_dreh=-7)),
        (6.05, dict(kopf_seit=-13, kopf_dreh=8)), (6.40, dict(hocke, vor=63, kopf_nick=6, hals_nick=14, kopf_seit=-13, kopf_dreh=8)),
        # blickt auf
        (6.75, dict(hocke, vor=46, kopf_nick=-34, hals_nick=-12, kopf_seit=0, kopf_dreh=-14, hals_dreh=-5)), (7.35, dict(hocke, vor=45, kopf_nick=-34, hals_nick=-12, kopf_seit=7, kopf_dreh=-14, hals_dreh=-5)),
        # richtet sich auf, sieht verlegen zur Seite, die rechte Pfote dreht auf dem Ballen
        (6.6, dict(arme(ab=42, vor=14, beuge=40, knick=8))), (7.7, dict(arme(ab=38, vor=10, beuge=44, knick=8))),
        (8.35, dict(z=-0.018, y=0.0, becken_vor=0, vor=3, l_neig=0, r_neig=0, kopf_nick=12, hals_nick=4, kopf_dreh=20, hals_dreh=8, kopf_seit=8, x=0.020, becken_seit=2.2, seit=-2, r_aus=10)),
        (8.75, dict(kopf_nick=16, hals_nick=6, kopf_dreh=30, hals_dreh=11, kopf_seit=9, r_neig=-20, r_aus=0, x=0.026, z=-0.020, vor=2, dreh=5)),
        (9.05, dict(r_neig=-20, r_aus=20, seit=-2)), (9.35, dict(r_neig=-20, r_aus=2, kopf_nick=16, hals_nick=6, kopf_dreh=30, hals_dreh=11, x=0.026, dreh=5, becken_seit=2.2)),
        (9.65, dict(r_neig=0, r_aus=10)), (9.75, dict(kopf_dreh=-6, hals_dreh=-2, kopf_nick=9, kopf_seit=4)),
        (8.5, dict(arme('l', ab=15, vor=4, beuge=22, knick=5), **arme('r', ab=16, vor=2, beuge=26, knick=6))),
        (10.4, dict(RUMPF, **KOPF)), (10.2, rest('al_', 'ar_')),
        # Pfoten: springen etwas zurueck, spaeter mit zwei kleinen Schritten wieder vor
        (a, rest('l_vor', 'l_seit', 'r_vor', 'r_seit')), (a + 0.32, dict(l_vor=-0.20, r_vor=-0.27)), (b - 0.05, dict(l_vor=-0.17, r_vor=-0.25)), (b + LAEUFE, dict(hinten)), (7.75, dict(l_vor=-0.02, l_seit=0.035)), (8.05, rest('l_vor', 'l_seit')),
        (8.10, dict(r_vor=-0.10, r_seit=0.045)), (8.40, rest('r_vor', 'r_seit')),
        # Rute: ruhig beim Horchen, steif beim Ducken, fliegt hoch, sinkt, pendelt verlegen
        (1.0, dict(rute_seit=6, rute_bogen=20)), (2.0, dict(rute_seit=-8, rute_bogen=20)), (3.2, dict(rute_hoch=34, rute_bogen=24, rute_seit=0)), (a, dict(rute_hoch=24, rute_bogen=10, rute_seit=0)),
        (a + 0.35, dict(rute_hoch=44, rute_bogen=14)), (b + 0.15, dict(rute_hoch=40, rute_bogen=20)), (5.2, dict(rute_hoch=30, rute_bogen=24, rute_seit=8)), (6.0, dict(rute_seit=-8)),
        (6.8, dict(rute_hoch=34, rute_bogen=20, rute_seit=2)), (7.35, dict(rute_hoch=30, rute_bogen=20, rute_seit=0)),
        (8.4, dict(rute_hoch=5, rute_bogen=16, rute_seit=4)), (8.9, dict(rute_seit=18)), (9.45, dict(rute_seit=-16)), (10.1, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    k = stell(t)
    atem(k, t, dauer, 1.0 - huelle(t, 2.6, 3.2, 7.4, 8.4))
    # wackelt vor dem Sprung mit dem Hinterteil
    w = huelle(t, 2.95, 3.15, 3.42, 3.60) * welle(t, 0.24)
    k['x'] += 0.014 * w
    k['becken_seit'] += 5.0 * w
    # Flug: der Koerper auf einer Wurfbahn, die Fuesse ziehen etwas hoeher nach
    if a < t < b:
        u = min(1.0, (t - a) / (b - a))
        k['z'] = 0.010 * (1 - u) - 0.160 * u + 4.0 * 0.40 * u * (1.0 - u)
    if a < t < b + LAEUFE:
        u = (t - a) / (b + LAEUFE - a)
        for e, mehr in (('l_', 0.04), ('r_', 0.08)):
            k[e + 'hoch'] = 4.0 * 0.26 * u * (1.0 - u) + mehr * huelle(u, 0.05, 0.45, 0.55, 0.95)
    for e, von in (('l_', 7.75), ('r_', 8.10)):
        k[e + 'hoch'] += 0.045 * math.sin(math.pi * min(1.0, max(0.0, (t - von) / 0.30)))
    p = haltung(fig, k)
    R.haltung(fig, p, stell, t, dauer)
    # Haende: im Flug voraus, dann nebeneinander auf dem Fleck; nacheinander angehoben, um nachzusehen
    lausch = huelle(t, 0.35, 1.15, 2.45, 2.90)
    if lausch > 0.0:                                                       # wie Pfoten vor der Brust
        fig._legen(p, p.ort)
        brust = fig.starr('chest')
        for s in (1, -1):
            hand(fig, p, s, brust @ V((s * 0.128, -0.250 - 0.03 * (1 - lausch), 1.215 - 0.06 * (1 - lausch))), lausch, brust.to_3x3() @ V((-0.10 * s, -0.62, -0.78)),
                 (0.0, 0.70, -0.70), (0.85 * s, 0.35, -0.55), knick=34.0)
    for s, hebt in ((-1, 5.25), (1, 6.00)):
        u = huelle(t, b - 0.26, b + 0.10, 6.75, 7.65)
        if u > 0.0:
            h = huelle(t, hebt, hebt + 0.25, hebt + 0.45, hebt + 0.70)
            ziel = V((s * (FLECK[0] + 0.045 * h), FLECK[1] + 0.02 * h, FLECK[2] + 0.085 * h)) + V((s * 0.10, 0.02, 0.16)) * stufe(6.55, 7.5, t)
            hand(fig, p, s, ziel, u, (-0.10 * s, -0.66, -0.74 + 0.35 * h), (0.0, 0.74, -0.66), (0.75 * s, 0.50, 0.25), knick=34.0)
    return p


# =============================================================================
# Putzen
# =============================================================================
def fuchs_groom(fig, t, dauer):
    # Orte des rechten Handgelenks in der Ruhehaltung, am Kopf mitgefuehrt
    leck, ohr, wange = (-0.075, -0.300, 1.440), (-0.205, -0.060, 1.610), (-0.195, -0.125, 1.495)
    streich = [(2.30, 2.95), (3.35, 4.00), (4.40, 5.15)]                 # Zeiten je Strich: am Ohr oben, unten an der Wange
    weg = [(0.0, (-0.22, -0.34, 1.33)), (1.05, leck), (1.72, leck), (2.00, (-0.255, -0.215, 1.520))]
    for a, b in streich:
        weg += [(a, ohr), (b, wange)]
    weg += [(5.7, (-0.26, -0.24, 1.40)), (6.6, (-0.34, -0.20, 1.20))]
    keys = [
        (0.95, dict(kopf_nick=20, hals_nick=8, kopf_dreh=-6, hals_dreh=-2, kopf_seit=-4, x=-0.020, seit=3, dreh=-3, z=-0.016)),
        (1.08, dict(maul=0.0)), (1.22, dict(maul=0.22, kopf_nick=22)), (1.38, dict(maul=0.05, kopf_nick=16)), (1.55, dict(maul=0.22, kopf_nick=22)), (1.74, dict(maul=0.0, kopf_nick=17)),
        (0.8, arme('l', ab=17, vor=2, beuge=24)), (6.4, arme('l', ab=17, vor=2, beuge=24)),
    ]
    for i, (a, b) in enumerate(streich):                                   # der Kopf draengt gegen die Hand und geht mit
        keys += [(a, dict(kopf_seit=-15, kopf_nick=20, kopf_dreh=8, hals_nick=7, hals_dreh=3, x=-0.026, seit=4, dreh=2, becken_seit=-2.5)),
                 (b, dict(kopf_seit=-5, kopf_nick=9, kopf_dreh=14, hals_nick=3, hals_dreh=5, x=-0.020, seit=2, dreh=4, becken_seit=-1.8))]
    keys += [
        (5.75, dict(KOPF, kopf_nick=12, hals_nick=5, x=-0.012, vor=4, z=-0.026, dreh=2, seit=1.5)), (6.55, dict(KOPF, kopf_nick=12, hals_nick=5, vor=5, z=-0.028)), (7.6, dict(RUMPF, **KOPF)),
        (1.0, dict(rute_seit=-10)), (2.0, dict(rute_seit=6)), (3.2, dict(rute_seit=-8)), (4.4, dict(rute_seit=8)), (5.4, dict(rute_seit=-6)), (6.4, dict(rute_seit=-4)), (7.4, rest('rute_')),
    ]

    def stell(z):
        k = lesen(keys, z, dauer)
        k['rute_wedel'] += 12 * huelle(z, 5.95, 6.2, 6.6, 7.1) * welle(z, 0.27, -0.45)
        return k
    k = atem(stell(t), t, dauer)
    sch = huelle(t, 5.70, 5.95, 6.35, 6.90)                                # schuettelt sich, vom Kopf aus
    k['kopf_seit'] += 15 * sch * welle(t, 0.27)
    k['kopf_dreh'] += 11 * sch * welle(t, 0.27, 0.12)
    k['hals_dreh'] += 5 * sch * welle(t, 0.27, 0.05)
    k['dreh'] += 4 * sch * welle(t, 0.27, -0.12)
    p = haltung(fig, k)
    R.haltung(fig, p, stell, t, dauer)
    u = huelle(t, 0.10, 0.95, 5.35, 6.9)
    if u > 0.0:
        fig._legen(p, p.ort)
        am = stufe(0.2, 0.9, t) * (1.0 - stufe(5.2, 5.7, t))               # am Kopf mitgefuehrt, solange sie putzt
        o = bahn(weg, t)
        ziel = o.lerp(fig.starr('head') @ o, am)
        wisch = stufe(1.72, 2.12, t) * (1.0 - stufe(5.2, 5.8, t))
        kopf = fig.starr('head').to_3x3()
        zeigt = V((0.62, 0.10, 0.62)).lerp(V((0.50, 0.24, 0.84)), wisch)
        innen = V((0.55, -0.40, -0.55)).lerp(V((-0.60, -0.72, 0.30)), wisch)    # lecken: Ruecken zum Maul; wischen: Flaeche nach aussen
        hand(fig, p, -1, ziel, u, zeigt.lerp(kopf @ zeigt, am), innen.lerp(kopf @ innen, am), (-0.70, -0.10, -0.70), knick=30.0)
    return p


# =============================================================================
# Drehung und Verneigung
# =============================================================================
DREHUNG = [(1.50, 0.0), (1.78, 38.0), (2.10, 165.0), (2.42, 292.0), (2.72, 349.0), (2.98, 360.0)]


def drehen(fig, p, stell_gier, t, um):
    """Dreht die fertige Haltung um die Senkrechte durch `um`; die Glieder der Rute kommen spaeter nach."""
    gier = stell_gier(t)
    r = B.q([(Z, gier)])
    for s in (1, -1):
        if s in p.ziel:
            p.ziel[s] = r @ (fig.A0[s] + V(p.ziel[s]) - um) + um - fig.A0[s]
    p.ort = r @ (fig.h0 + p.ort - um) + um - fig.h0
    for n in list(p.W):
        g = gier
        if n.startswith('tail'):
            g += max(-46.0, min(46.0, 0.8 * (stell_gier(t - 0.055 * int(n[4:])) - gier)))
        p.W[n] = B.q([(Z, g)]) @ p.W[n]
    p.L['hips'] = r @ p.L['hips']


def fuchs_twirl(fig, t, dauer):
    gier = lambda z: fluss(DREHUNG, z)
    offen = arme(ab=48, vor=10, beuge=34, dreh=-10, knick=-8)
    passe = dict(r_vor=0.10, r_seit=-0.045, r_hoch=0.155, r_kipp=-48, r_neig=-12)
    keys = [
        # holt nach rechts aus
        (0.75, dict(arme('l', ab=30, vor=32, beuge=48, dreh=12, knick=6), **arme('r', ab=44, vor=-8, beuge=30, dreh=-8, knick=-4))),
        (0.95, dict(dreh=-16, becken_dreh=-14, z=-0.060, vor=6, kopf_dreh=14, hals_dreh=5, kopf_nick=6, x=-0.020, kopf_seit=0, seit=0)),
        (1.15, dict(arme('l', ab=30, vor=34, beuge=50, dreh=12, knick=6), **arme('r', ab=46, vor=-12, beuge=30, dreh=-8, knick=-4))),
        (1.22, dict(dreh=-18, becken_dreh=-15, z=-0.066, vor=6, x=-0.004)),
        # auf den linken Ballen
        (1.52, dict(offen, dreh=6, becken_dreh=-2, z=0.020, vor=-2, x=0.100, y=-0.030, kopf_dreh=10, hals_dreh=4, kopf_nick=0, becken_seit=0, l_neig=-27)),
        (2.10, dict(offen, dreh=8, becken_dreh=0, z=0.036, vor=-2, x=0.112, y=-0.034, kopf_dreh=16, hals_dreh=6, l_neig=-30)),
        (2.55, dict(offen, dreh=4, becken_dreh=0, z=0.026, x=0.105, y=-0.030, kopf_dreh=8, hals_dreh=3, l_neig=-27)),
        (1.28, rest('r_')), (1.62, dict(passe)), (2.42, dict(passe)), (2.86, dict(r_vor=-0.06, r_seit=0.045, r_hoch=0.0, r_kipp=0, r_neig=-10)),
        # faengt sich, der Oberkoerper schwingt aus
        (2.98, dict(arme(ab=44, vor=6, beuge=30, dreh=-6, knick=-4), dreh=11, becken_dreh=4, z=-0.050, vor=4, x=0.030, y=0.0, l_neig=0, r_neig=0, kopf_dreh=-4, hals_dreh=0, kopf_nick=4)),
        (3.45, dict(dreh=0, becken_dreh=-3, z=-0.010, vor=0, x=0.000, kopf_nick=2, kopf_seit=5, kopf_dreh=-10, hals_dreh=-3)),
        # Verneigung: rechte Pfote zurueck, rechte Hand vor den Leib, die linke nach hinten hinaus
        (3.55, dict(r_vor=-0.06, r_seit=0.045, r_hoch=0.0, r_neig=0.0)), (3.75, dict(r_hoch=0.040)), (3.95, dict(r_vor=-0.15, r_seit=0.030, r_hoch=0.0, r_neig=-14)),
        (3.65, arme(ab=36, vor=4, beuge=32, dreh=-2, knick=0)),
        (4.55, dict(arme('l', ab=42, vor=-24, beuge=24, dreh=-8, knick=-6), vor=21, becken_vor=13, z=-0.105, y=0.030, x=0.012, dreh=2, kopf_nick=12, hals_nick=8, kopf_seit=0, kopf_dreh=-6, l_neig=4, r_neig=-20, seit=0, becken_seit=0)),
        (5.05, dict(arme('l', ab=43, vor=-26, beuge=24, dreh=-8, knick=-6), vor=22, becken_vor=13, z=-0.108, y=0.030, x=0.012, kopf_nick=13, hals_nick=8, kopf_dreh=-6, l_neig=4, r_neig=-20, r_vor=-0.15, r_seit=0.030)),
        (5.75, dict(vor=1, becken_vor=0, z=-0.018, y=0.0, x=0.010, kopf_nick=0, hals_nick=0, kopf_seit=7, kopf_dreh=-8, l_neig=0, r_neig=0, dreh=2)),
        (5.55, dict(r_vor=-0.15, r_seit=0.030, r_hoch=0.0)), (5.75, dict(r_hoch=0.038)), (5.98, rest('r_vor', 'r_seit', 'r_hoch')),
        (4.6, arme('r', ab=24, vor=16, beuge=50, knick=6)), (5.3, arme('r', ab=24, vor=16, beuge=50, knick=6)),
        (6.75, dict(RUMPF, **KOPF)), (6.5, rest('al_', 'ar_')),
        # Rute: hebt sich mit der Drehung, schwingt weit nach, sinkt
        (1.0, dict(rute_seit=12, rute_hoch=6)), (1.6, dict(rute_seit=0, rute_hoch=22, rute_bogen=22)), (2.2, dict(rute_hoch=34, rute_bogen=24, rute_seit=-6)), (2.75, dict(rute_hoch=26, rute_seit=-10)),
        (3.12, dict(rute_seit=30, rute_hoch=20, rute_bogen=22)), (3.62, dict(rute_seit=-20, rute_hoch=16)), (4.15, dict(rute_seit=8, rute_hoch=20)), (4.7, dict(rute_seit=-4, rute_hoch=34, rute_bogen=26)),
        (5.1, dict(rute_seit=-3, rute_hoch=34, rute_bogen=26)), (5.9, dict(rute_seit=6, rute_hoch=6, rute_bogen=16)), (6.5, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    p = haltung(fig, atem(stell(t), t, dauer, 1.0 - huelle(t, 0.6, 1.2, 3.2, 4.2)))
    R.haltung(fig, p, stell, t, dauer)
    if t > DREHUNG[0][0]:
        ballen = fig.sk.data.bones['toe.L'].head_local + V((RUHE['l_seit'], -RUHE['l_vor'], 0.0))
        drehen(fig, p, gier, t, V((ballen.x, ballen.y, 0.0)))
    rund = huelle(t, 1.45, 1.90, 2.25, 2.80)
    if rund > 0.0:                                                         # beim Drehen rund vor dem Leib, ohne sich zu beruehren
        fig._legen(p, p.ort)
        brust = fig.starr('chest')
        g = brust.to_3x3()
        for s in (1, -1):
            hand(fig, p, s, brust @ V((s * 0.215, -0.290, 1.165)), rund, g @ V((-0.78 * s, -0.50, 0.05)), g @ V((-0.35 * s, 0.90, 0.10)), g @ V((0.95 * s, -0.05, -0.15)), knick=26.0)
    u = huelle(t, 3.75, 4.5, 5.1, 6.2)                                     # rechte Hand vor den Leib
    if u > 0.0:
        fig._legen(p, p.ort)
        hand(fig, p, -1, fig.starr('chest') @ V((-0.115, -0.265, 1.200)), u, (0.88, -0.34, 0.10), (0.25, 0.95, 0.0), (-0.75, -0.15, -0.60), knick=20.0)
    return p


# =============================================================================
# Feuerreigen
# =============================================================================
LOS = (1.60, 2.20, 2.80)                # die drei Flammen verlassen die linke Hand
UMLAUF = 1.80                           # Sekunden je Runde; sie laufen nach links, hinten herum und rechts wieder vor
VON, BIS = 40.0, 1040.0                 # Winkel: 0 vorn, 90 zu ihrer Linken; bis zur rechten Hand (320) in der dritten Runde
REISE = (BIS - VON) / 360.0 * UMLAUF
DA = tuple(z + REISE for z in LOS)      # in der rechten Hand
VEREINT = DA[2]
REIGEN_L = [(0.0, (0.40, -0.18, 1.00)), (1.1, (0.335, -0.270, 1.12)), (1.45, (0.330, -0.275, 1.08)), (1.68, (0.325, -0.285, 1.18)), (2.02, (0.330, -0.275, 1.09)), (2.28, (0.325, -0.285, 1.18)),
            (2.62, (0.330, -0.275, 1.09)), (2.90, (0.330, -0.280, 1.19)), (3.5, (0.390, -0.230, 1.16)), (4.75, (0.375, -0.190, 1.47)), (5.15, (0.375, -0.190, 1.47)), (6.3, (0.390, -0.230, 1.12)),
            (7.6, (0.345, -0.245, 1.08)), (9.4, (0.40, -0.18, 1.00))]
REIGEN_R = [(0.0, (-0.40, -0.18, 1.00)), (2.6, (-0.40, -0.20, 1.02)), (3.6, (-0.390, -0.230, 1.16)), (4.75, (-0.375, -0.190, 1.47)), (5.15, (-0.375, -0.190, 1.47)), (6.25, (-0.340, -0.260, 1.14)),
            (6.60, (-0.330, -0.270, 1.11)), (7.2, (-0.325, -0.270, 1.12)), (7.8, (-0.315, -0.275, 1.10)), (8.35, (-0.315, -0.275, 1.19)), (8.8, (-0.325, -0.265, 1.15)), (10.2, (-0.40, -0.18, 1.00))]
REIGEN_HOCH = [(0.0, 1.34), (3.3, 1.36), (4.85, 1.92), (5.10, 1.92), (6.3, 1.36), (12.0, 1.34)]      # Unterkante der Flammen auf dem Kreis


def _reigen(t, i):
    """Winkel (Grad) und Ort der Flamme i auf dem Kreis; oben ist er enger."""
    u = max(0.0, t - LOS[i])
    w = VON + 360.0 / UMLAUF * (u - 0.12 * (1.0 - math.exp(-u / 0.12)))
    hoch = fluss(REIGEN_HOCH, t)
    eng = 1.0 - 0.20 * stufe(1.45, 1.92, hoch)
    a = math.radians(w)
    return w, V((0.480 * eng * math.sin(a), -0.450 * eng * math.cos(a), hoch + 0.035 * math.sin(2 * a + 0.8 * i)))


def fuchs_ring(fig, t, dauer):
    """Feuerreigen: aus der linken Hand steigen nacheinander drei Fuchsfeuer und kreisen um sie. Sie hebt die Arme, der Kreis steigt mit
    ueber ihren Kopf und wieder herab; eins nach dem anderen landet in der rechten Hand, dort lodern sie als eine Flamme auf und verloeschen."""
    if FF.setzen not in getattr(fig, 'reigen', ()):             # damit Vorschau und Messung die Flammen zeigen (im Spiel schreibt sie menue._clip)
        fig.reigen = (FF.setzen,)
        fig.nach.append(lambda f, p: FF.setzen(f.sk, p))
    keys = [
        # links: ansehen, dann jeder Flamme ein kleiner Schubs
        (1.15, dict(kopf_dreh=23, hals_dreh=9, kopf_nick=17, hals_nick=7, kopf_seit=-4, x=0.022, becken_seit=2.5, seit=-2.0, dreh=6, becken_dreh=1, z=-0.020, vor=2)),
        (1.68, dict(kopf_dreh=27, hals_dreh=11, kopf_nick=4, hals_nick=2, dreh=11, z=-0.010, vor=0)), (2.02, dict(kopf_dreh=22, hals_dreh=9, kopf_nick=14, hals_nick=6, dreh=6, z=-0.022)),
        (2.28, dict(kopf_dreh=27, hals_dreh=11, kopf_nick=4, hals_nick=2, dreh=11, z=-0.010)), (2.62, dict(kopf_dreh=22, hals_dreh=9, kopf_nick=14, hals_nick=6, dreh=6, z=-0.022)),
        # die dritte verfolgt sie nach hinten, der Kopf wechselt die Seite und holt sie dort wieder ab
        (2.95, dict(kopf_dreh=34, hals_dreh=15, kopf_nick=2, hals_nick=1, kopf_seit=0, dreh=13, z=-0.008, vor=-1)),
        (3.60, dict(kopf_dreh=-30, hals_dreh=-13, kopf_nick=2, hals_nick=0, dreh=-7, x=-0.006, becken_seit=0, seit=0, maul=0.10)),
        # die Arme heben den Kreis ueber den Kopf
        (4.75, dict(kopf_dreh=0, hals_dreh=0, kopf_nick=-24, hals_nick=-11, vor=-6, dreh=0, z=0.006, x=0.0, l_neig=-9, r_neig=-9, maul=0.20)),
        (5.15, dict(kopf_dreh=0, hals_dreh=0, kopf_nick=-24, hals_nick=-11, vor=-6, dreh=0, z=0.006, x=0.0, l_neig=-9, r_neig=-9, maul=0.20)),
        (6.20, dict(kopf_dreh=-12, hals_dreh=-5, kopf_nick=4, hals_nick=2, vor=0, dreh=-3, z=-0.018, x=-0.014, l_neig=0, r_neig=0, maul=0.0)),
        # rechts: jede Flamme drueckt die Hand ein wenig
        (6.62, dict(kopf_dreh=-24, hals_dreh=-9, kopf_nick=15, hals_nick=7, kopf_seit=3, x=-0.026, becken_seit=-3.0, seit=2.0, dreh=-5, z=-0.026, vor=2)),
        (7.70, dict(kopf_dreh=-24, hals_dreh=-9, kopf_nick=16, hals_nick=7, kopf_seit=3, x=-0.028, becken_seit=-3.0, seit=2.0, dreh=-6, z=-0.030, vor=3)),
        (8.15, dict(kopf_dreh=-21, hals_dreh=-8, kopf_nick=4, hals_nick=1, kopf_seit=7, vor=-3, z=-0.012, dreh=-4, maul=0.12)),
        (8.75, dict(kopf_dreh=-20, hals_dreh=-8, kopf_nick=9, hals_nick=4, kopf_seit=9, vor=0, x=-0.026, becken_seit=-2.8, seit=1.8, maul=0.0)),
        (9.50, dict(kopf_dreh=2, hals_dreh=0, kopf_nick=7, hals_nick=1, kopf_seit=7)),
        (10.2, dict(RUMPF, **KOPF)), (9.9, rest('maul', 'l_neig', 'r_neig')),
        (0.8, rest('rute_')), (1.7, dict(rute_seit=12, rute_hoch=7)), (2.8, dict(rute_seit=-4)), (3.7, dict(rute_seit=16, rute_hoch=8, rute_bogen=24)), (4.8, dict(rute_seit=-12, rute_hoch=12, rute_bogen=28)),
        (5.8, dict(rute_seit=10)), (6.9, dict(rute_seit=-8, rute_hoch=7, rute_bogen=20)), (8.1, dict(rute_seit=12, rute_hoch=8)), (9.1, dict(rute_seit=-9)), (10.0, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    p = haltung(fig, atem(stell(t), t, dauer, 0.7))
    R.haltung(fig, p, stell, t, dauer)
    hoch = huelle(t, 3.6, 4.7, 5.2, 6.2)                        # oben zeigen die Finger nach aussen und hinauf
    for s, weg, u, (zeigt, flaeche, pol) in ((1, REIGEN_L, huelle(t, 0.25, 1.1, 7.0, 9.2), SCHALE_L), (-1, REIGEN_R, huelle(t, 2.5, 3.6, 8.7, 10.2), SCHALE_R)):
        zeigt = V(zeigt).lerp(V((0.55 * s, -0.45, 0.70)), hoch)
        flaeche = V(flaeche).lerp(V((-0.45 * s, -0.35, 0.80)), hoch)
        hand(fig, p, s, bahn(weg, t), u, tuple(zeigt), tuple(flaeche), pol)
    if not 0.9 < t < 9.2:
        return p
    fig._legen(p, p.ort)
    liegt = {s: fig.lage(h) @ V((0, 0.066, 0)) + V((0, 0, 0.046)) for s, h in ((1, 'hand.L'), (-1, 'hand.R'))}
    flammen = []
    for i in range(3):
        an = 0.88 * stufe(LOS[i] - 0.42, LOS[i] + 0.02, t)
        if an <= 0.0:
            continue
        _, nx, ny, streck = FF.flackern(t + 0.37 * i, 1.0)
        w, kreis = _reigen(min(t, DA[i]), i)
        frei = stufe(LOS[i], LOS[i] + 0.36, t)
        zur = stufe(DA[i] - 0.36, DA[i], t)
        ort = liegt[1].lerp(kreis, frei).lerp(liegt[-1], zur)
        a, zug = math.radians(w), 30.0 * frei * (1.0 - zur)     # die Spitze weht hinterher
        nx, ny = nx * (1 - 0.6 * frei) + zug * math.sin(a), ny * (1 - 0.6 * frei) - zug * math.cos(a)
        streck *= 1.0 + 0.10 * frei * (1.0 - zur)
        if i == 0:                                              # sie nimmt die anderen auf
            an += 0.12 * stufe(DA[1] - 0.10, DA[1] + 0.14, t) + 0.22 * stufe(DA[2] - 0.10, DA[2] + 0.16, t)
            lodert = huelle(t, VEREINT, VEREINT + 0.30, VEREINT + 0.40, VEREINT + 0.95)
            an = (an + 0.28 * lodert) * (1.0 - stufe(VEREINT + 0.55, VEREINT + 1.25, t))
            streck *= 1.0 + 0.30 * lodert
        else:
            an *= 1.0 - stufe(DA[i] - 0.10, DA[i] + 0.10, t)
        flammen.append((ort, an, nx, ny, streck) if an > 0.0 else None)
    if flammen:
        p.feuer, p.feuer_mehr = flammen[0], flammen[1:]
    return p


# =============================================================================
# Rute am Koerper: Einrollen und Versteckspiel (seit 2026-12-26)
# =============================================================================

def _kurve(m):
    """Dichte Catmull-Rom-Kurve durch die Punkte m, dazu die Laenge bis zu jedem Punkt."""
    p = [m[0] * 2 - m[1]] + m + [m[-1] * 2 - m[-2]]
    dicht = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for j in range(12):
            u = j / 12
            dicht.append((b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u ** 3) / 2)
    dicht.append(m[-1])
    weg = [0.0]
    for a, b in zip(dicht, dicht[1:]):
        weg.append(weg[-1] + (b - a).length)
    return dicht, weg


def rute_legen(fig, p, punkte, t, anteil, nachlauf=0.0, dreh=0.0):
    """Legt die Rute laengs einer Kurve: von der Wurzel durch punkte(zeit) (Welt), jedes Glied zeigt zum Punkt der Kurve in seiner
    Laenge. nachlauf: Sekunden, die jedes Glied dem vorigen nachhinkt. anteil 0 .. 1 blendet von der haengenden Rute ein,
    die Wurzel zuerst. dreh: Drehung um die eigene Achse bis zur Spitze (Grad)."""
    if anteil <= 0.0:
        return
    fig._legen(p, p.ort)
    bones = fig.sk.data.bones
    wurzel = fig.lage('tail1').translation
    ort, lang = wurzel.copy(), 0.0
    g = fig.G(p, 'hips')
    for i in range(R.GLIEDER):
        b = bones['tail%d' % (i + 1)]
        d0 = b.tail_local - b.head_local
        lang += d0.length
        dicht, weg = _kurve([wurzel] + punkte(t - nachlauf * i))
        j = next((n for n, w in enumerate(weg) if w >= lang), None)
        if j is None:
            ziel = dicht[-1] + (dicht[-1] - dicht[-2]).normalized() * (lang - weg[-1])
        else:
            ziel = dicht[j - 1].lerp(dicht[j], (lang - weg[j - 1]) / max(1e-6, weg[j] - weg[j - 1]))
        d = (ziel - ort).normalized()
        g = (g @ d0).rotation_difference(d) @ g
        ort = ort + d * d0.length
        lage = Quaternion(d, math.radians(dreh * (i + 1) / R.GLIEDER)) @ g
        u = stufe(0.0, 1.0, min(1.0, max(0.0, anteil * (1.0 + 0.5) - 0.5 * i / (R.GLIEDER - 1))))
        p.W[b.name] = p.W[b.name].slerp(lage, u)


def bahnen(keys):
    """keys: [(Zeit, [Punkte])], ueberall gleich viele -> Funktion der Zeit, die die Punkte weich dazwischen fuehrt."""
    n = len(keys[0][1])
    return lambda z: [bahn([(a, m[i]) for a, m in keys], z) for i in range(n)]


# =============================================================================
# Einrollen
# =============================================================================
LIEGT = -95.0                           # so weit nach rechts gewandt liegt sie: Bauch und Gesicht zeigen zum Betrachter
KREIS = [(0.60, 0.0), (1.00, 32.0), (2.70, 238.0), (3.30, 360.0 + LIEGT), (12.05, 360.0 + LIEGT), (13.05, 360.0)]    # um den Liegeplatz
SETZT = 0.26                            # so lange ist ein Fuss in der Luft
TRITTE = {1: [(0.62 + 0.47 * j, 53.0) for j in range(5)] + [(12.10, 47.5), (12.58, 47.5)],                # Beginn und Drehung je Schritt
          -1: [(0.855 + 0.47 * j, 53.0) for j in range(5)] + [(12.34, 47.5), (12.82, 47.5)]}


def heben(k, t, tritte):
    for s, a in ((1, 'l_'), (-1, 'r_')):
        for z, _ in tritte[s]:
            u = (t - z) / SETZT
            if 0.0 < u < 1.0:
                k[a + 'hoch'] += 0.055 * math.sin(math.pi * u)
                k[a + 'kipp'] -= 12.0 * math.sin(math.pi * u) ** 2


def umkreisen(fig, p, t, kreis, tritte):
    """Dreht die Haltung um die Mitte der Insel; jeder Fuss bleibt stehen und wird mit seinen Tritten nachgesetzt."""
    fuss = {s: (V(p.ziel[s]), p.W['foot' + e].copy(), p.W['toe' + e].copy()) for s, e in ((1, '.L'), (-1, '.R'))}
    drehen(fig, p, lambda z: fluss(kreis, z), t, V())
    for s, e in ((1, '.L'), (-1, '.R')):
        q = B.q([(Z, sum(w * stufe(z + 0.03, z + SETZT - 0.03, t) for z, w in tritte[s]))])
        ziel, f, z = fuss[s]
        p.ziel[s] = q @ (fig.A0[s] + ziel) - fig.A0[s]
        p.W['foot' + e], p.W['toe' + e] = q @ f, q @ z


def beine(vor, hoch, neig, kipp=0.0, seit=0.0, aus=0.0):
    """Beide Laeufe gleich gestellt."""
    return {a + n: w for a in ('l_', 'r_') for n, w in (('vor', vor), ('hoch', hoch), ('neig', neig), ('kipp', kipp), ('seit', seit), ('aus', aus))}


# Eingerollt, noch aufrecht gedacht: Knie an der Brust, Fersen am Gesaess, Ruecken rund; `kippen` legt sie so auf die rechte Seite.
KUGEL = dict(beine(0.10, 0.19, 65, -50), l_seit=-0.10, z=-0.325, y=0.0, x=0.0, becken_vor=-6, becken_dreh=0, becken_seit=0, vor=144, dreh=14, seit=26,
             kopf_nick=-4, hals_nick=10, kopf_dreh=-20, hals_dreh=0, kopf_seit=34)
HOCKE = beine(0.0, 0.0, 52) | rest('l_vor', 'l_seit', 'l_aus', 'r_vor', 'r_seit', 'r_aus') | dict(z=-0.545, y=0.0, x=0.0, becken_vor=30, becken_dreh=0, becken_seit=0, vor=62, dreh=-10, seit=0,
             kopf_nick=-12, hals_nick=4, kopf_dreh=-10, hals_dreh=-6, kopf_seit=0)
FERSEN = dict(l_vor=0.24, r_vor=0.24, l_hoch=0.12, r_hoch=0.12)
KIPPT = [(4.45, 0.0), (5.45, 1.0), (10.35, 1.0), (11.25, 0.0)]          # 0: in der Hocke, 1: auf der rechten Seite
KIPPT_UM, ROLLT_VOR = 104.0, 24.0        # so weit kippt sie zur Seite und rollt dabei zum Bauch hin; so liegen Schulter und Wange unten
MITTE = V((0.0, 0.13, 0.0))             # dort liegen die Hueften, Rute und Haende sind darauf bezogen
RUECKT = V((-0.12, -0.01, 0.0))         # so weit rueckt alles zusammen, damit der Ring mitten auf der Insel liegt
# Rute im Liegen (Hueften bei MITTE): hinten auf dem Boden, dann um Gesaess und Laeufe bis vor die Schnauze
RUTE_LOCKER = [(0.04, 0.32, 0.30), (0.18, 0.44, 0.17), (0.38, 0.42, 0.12), (0.54, 0.28, 0.12), (0.62, 0.12, 0.13)]
RUTE_RING = [(0.1, 0.34, 0.22), (0.28, 0.3, 0.12), (0.42, 0.15, 0.11), (0.39, -0.05, 0.15), (0.27, -0.18, 0.24)]
# Haende: rechts stuetzt sie sich ab und legt dann den Kopf darauf, die linke liegt auf den Knien. (Ort, Finger, Handflaeche, Ellbogen)
HAND_R = [(3.70, ((-0.44, -0.08, 0.72), (-0.1, -0.2, -1.0), (1.0, 0.0, 0.0), (-0.6, 0.8, 0.0))), (4.45, ((-0.47, -0.10, 0.12), (-0.5, -0.8, -0.1), (0.0, 0.0, -1.0), (-0.6, 0.8, 0.2))),
          (5.05, ((-0.36, -0.14, 0.142), (-0.4, -0.9, 0.0), (0.0, 0.0, -1.0), (-0.6, 0.6, 0.2))), (5.45, ((-0.14, -0.40, 0.085), (0.5, -0.8, 0.14), (0.0, 0.0, -1.0), (-0.8, -0.6, 0.2))),
          (5.90, ((0.19, -0.13, 0.062), (0.74, 0.58, 0.0), (-0.53, 0.68, -0.5), (-0.15, -1.0, 0.0))),
          (10.12, ((0.19, -0.13, 0.062), (0.74, 0.58, 0.0), (-0.53, 0.68, -0.5), (-0.15, -1.0, 0.0))), (10.50, ((-0.14, -0.40, 0.085), (0.5, -0.8, 0.14), (0.0, 0.0, -1.0), (-0.8, -0.6, 0.2))),
          (10.80, ((-0.36, -0.16, 0.145), (-0.4, -0.9, 0.0), (0.0, 0.0, -1.0), (-0.6, 0.6, 0.2))),
          (11.20, ((-0.46, -0.12, 0.12), (-0.5, -0.8, -0.1), (0.0, 0.0, -1.0), (-0.6, 0.8, 0.2))), (11.80, ((-0.44, -0.08, 0.72), (-0.1, -0.2, -1.0), (1.0, 0.0, 0.0), (-0.6, 0.8, 0.0)))]
HAND_L = [(3.70, ((0.44, -0.08, 0.72), (0.1, -0.2, -1.0), (-1.0, 0.0, 0.0), (0.6, 0.8, 0.0))), (4.60, ((0.42, -0.34, 0.42), (0.1, -0.8, -0.5), (-0.6, 0.0, -0.8), (0.6, 0.3, 0.5))),
          (5.12, ((0.30, -0.36, 0.56), (0.6, -0.5, -0.5), (0.0, 0.2, -1.0), (0.0, 0.3, 0.9))),          # ueber den Zehen weg
          (5.60, ((0.24, -0.16, 0.42), (0.8, 0.2, -0.5), (0.0, 0.2, -1.0), (-0.3, -0.3, 0.8))), (10.30, ((0.24, -0.16, 0.42), (0.8, 0.2, -0.5), (0.0, 0.2, -1.0), (-0.3, -0.3, 0.8))),
          (10.62, ((0.30, -0.36, 0.56), (0.6, -0.5, -0.5), (0.0, 0.2, -1.0), (0.0, 0.3, 0.9))),
          (11.10, ((0.42, -0.34, 0.42), (0.1, -0.8, -0.5), (-0.6, 0.0, -0.8), (0.6, 0.3, 0.5))), (11.80, ((0.44, -0.08, 0.72), (0.1, -0.2, -1.0), (-1.0, 0.0, 0.0), (0.6, 0.8, 0.0)))]
DECKT = ((5.9, 6.7, 7.75, 8.10), (9.45, 10.05, 10.15, 10.55))         # dann liegt die linke Hand auf den Augen
DECKT_ORT = ((0.055, 0.147, 0.12), (-1.0, -0.38, -0.15), (-0.38, -1.0, 0.0))   # Ort, Finger, Handflaeche, gemessen am Kopf (x zu ihrer Linken, y zum Scheitel, z zur Nase)
_liegt = {}


def kippen(fig, p, grad, vor, um):
    """Kippt die fertige Haltung samt Fusszielen um `um` nach rechts und rollt sie dabei zum Bauch hin."""
    r = B.q([(B.Y, -grad), (B.X, vor)])
    for s in (1, -1):
        p.ziel[s] = r @ (fig.A0[s] + V(p.ziel[s]) - um) + um - fig.A0[s]
    p.ort = r @ (fig.h0 + p.ort - um) + um - fig.h0
    for n in list(p.W):
        p.W[n] = r @ p.W[n]
    p.L['hips'] = r @ p.L['hips']


def schieben(p, weg):
    p.ort = p.ort + weg
    for s in p.ziel:
        p.ziel[s] = V(p.ziel[s]) + weg


def tiefster(fig, p):
    """Hoehe des tiefsten Punkts von Koerper und Kleid, ohne Arme und Rute (die kommen erst danach an ihren Platz)."""
    if _liegt.get('fig') is not fig:
        teile = []
        for name, o in fig.objekte.items():
            if name.startswith('Fuchsfeuer') or '_Hand' in name:
                continue
            g = [x.name for x in o.vertex_groups]
            wer = [g[max(v.groups, key=lambda a: a.weight).group] if v.groups else '' for v in o.data.vertices]
            teile.append((o, [i for i, n in enumerate(wer) if not n.startswith(('hand', 'forearm', 'upper_arm', 'tail'))]))
        _liegt.clear()
        _liegt.update(fig=fig, teile=[(o, i) for o, i in teile if i])
    p.passen = p.boden = False
    fig.setzen(p)
    return min(float(fig._netz(o)[i, 2].min()) for o, i in _liegt['teile'])


def _einrollen(fig, t, dauer, hoehe=None):
    schlaeft = dict(KUGEL)
    schreckt = dict(vor=118, seit=14, dreh=4, kopf_nick=-10, hals_nick=-10, kopf_dreh=-4, kopf_seit=14)
    keys = [
        (0.6, dict(kopf_nick=20, hals_nick=12, kopf_dreh=16, hals_dreh=8, vor=8, z=-0.040)),
        (1.4, dict(kopf_nick=20, hals_nick=14, kopf_dreh=22, hals_dreh=12, vor=14, z=-0.075, seit=0, becken_seit=0, becken_dreh=0, x=0.0)),
        (2.7, dict(kopf_nick=20, hals_nick=14, kopf_dreh=18, hals_dreh=10, vor=14, dreh=2, z=-0.085, x=0.0)),
        (0.9, arme(ab=20)), (3.3, arme(ab=20)), (12.0, arme(ab=20)), (12.9, rest('al_ab', 'ar_ab')),
        # gibt nur vor, wie sich der Oberarm verdreht (den Ort bestimmt HAND_R)
        (3.7, rest('ar_vor')), (4.4, dict(ar_vor=70, ar_ab=60)), (5.2, dict(ar_vor=110)), (10.35, dict(ar_vor=110)), (11.1, dict(ar_vor=70, ar_ab=60)), (11.8, rest('ar_vor')),
        # laesst sich nieder, kippt auf die Seite, zieht die Laeufe an
        (3.30, dict(l_neig=0, r_neig=0, l_hoch=0, r_hoch=0, l_kipp=0, r_kipp=0, y=0.0, becken_vor=0, z=-0.085)),
        (3.44, rest('l_vor', 'l_seit', 'l_aus', 'r_vor', 'r_seit', 'r_aus')),
        (4.35, HOCKE), (4.60, {a + n: HOCKE[a + n] for a in ('l_', 'r_') for n in ('hoch', 'kipp', 'vor', 'seit', 'aus')}),
        (5.1, FERSEN), (10.62, FERSEN),                                     # sonst stechen die Fersen beim Kippen hinten durch das Kleid
        (5.55, schlaeft), (7.9, schlaeft),
        (8.15, dict(schlaeft, **schreckt)), (8.9, dict(schlaeft, **dict(schreckt, kopf_seit=16, kopf_dreh=-9))),
        (9.6, schlaeft), (10.15, schlaeft),
        # steht auf
        (11.20, dict(HOCKE, dreh=0)), (11.27, dict(HOCKE, dreh=0)),
        (12.12, dict(l_neig=0, r_neig=0, l_hoch=0, r_hoch=0, l_kipp=0, r_kipp=0, z=-0.080, y=0.0, becken_vor=2, vor=12, dreh=0, seit=0, kopf_nick=8, hals_nick=6, kopf_dreh=10, hals_dreh=5)),
        (12.12, rest('l_vor', 'l_seit', 'l_aus', 'r_vor', 'r_seit', 'r_aus')),
        (13.2, dict(RUMPF, **KOPF)),
        (3.2, dict(rute_hoch=14, rute_bogen=20, rute_seit=8)), (4.4, dict(rute_hoch=46, rute_bogen=40, rute_seit=20)), (11.2, dict(rute_hoch=46, rute_bogen=40, rute_seit=20)),
        (12.2, dict(rute_hoch=12, rute_bogen=24, rute_seit=-8)), (12.8, dict(rute_seit=6)), (13.3, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    schlaf = huelle(t, 5.3, 6.2, 9.8, 10.3)
    k = atem(stell(t), t, dauer, 1.0 - schlaf)
    zug = math.sin(math.pi * (t - 5.9) / 1.95) ** 2                         # im Schlaf atmet der ganze Ruecken, langsam und tief
    k['vor'] -= 3.5 * schlaf * zug
    k['kopf_nick'] += 2.5 * schlaf * zug
    heben(k, t, TRITTE)
    p = haltung(fig, k)
    R.haltung(fig, p, stell, t, dauer)
    kippt = fluss(KIPPT, t)
    if kippt > 0.0:
        kippen(fig, p, KIPPT_UM * kippt, ROLLT_VOR * kippt, fig.h0 + p.ort)
        mitte = MITTE + RUECKT - (fig.h0 + p.ort)
        schieben(p, V((mitte.x, mitte.y, 0.0)) * kippt)
    umkreisen(fig, p, t, KREIS, TRITTE)
    if hoehe is not None:
        schieben(p, V((0.0, 0.0, hoehe(t))))
    return p, B.q([(Z, fluss(KREIS, t))])


IN_ABLAGE = (4.35, 11.35)               # dazwischen liegt der tiefste Punkt genau auf dem Boden


def fuchs_curl(fig, t, dauer):
    """Tritt einmal um ihren Liegeplatz, geht in die Hocke, kippt auf die rechte Seite und rollt sich ein: Knie an der Brust, der Kopf auf
    der Pfote, die Rute um die Laeufe bis vor die Schnauze. Sie doest, schreckt kurz auf und sieht zum Betrachter, schlaeft weiter und steht auf."""
    if _liegt.get('fig') is not fig or 'tafel' not in _liegt:
        zeiten = [IN_ABLAGE[0] + (IN_ABLAGE[1] - IN_ABLAGE[0]) * i / 168 for i in range(169)]
        werte = [-tiefster(fig, _einrollen(fig, z, dauer)[0]) for z in zeiten]
        _liegt['tafel'] = (zeiten, werte)
    a, b = IN_ABLAGE

    def hoehe(z):
        if not a < z < b:
            return 0.0
        i = (z - a) / (b - a) * 168
        j = min(167, int(i))
        w = _liegt['tafel'][1]
        return (w[j] + (w[j + 1] - w[j]) * (i - j)) * huelle(z, a, a + 0.15, b - 0.15, b)
    p, um = _einrollen(fig, t, dauer, hoehe)
    weg = bahnen([(4.6, RUTE_LOCKER), (5.9, RUTE_RING), (10.1, RUTE_RING), (11.0, RUTE_LOCKER)])
    rueckt = RUECKT * fluss(KIPPT, t)
    rute_legen(fig, p, lambda z: [um @ (q + rueckt) for q in weg(z)], t, huelle(t, 3.6, 4.6, 10.9, 12.0), 0.05)
    u = huelle(t, 3.35, 3.95, 11.35, 12.4)
    if u > 0.0:
        for s, wege in ((1, HAND_L), (-1, HAND_R)):
            ziel, zeigt, flaeche, pol = (um @ bahn([(z, w[i]) for z, w in wege], t) for i in range(4))
            ziel = ziel + um @ rueckt
            deckt = max(huelle(t, *z) for z in DECKT) if s == 1 else 0.0
            if deckt > 0.0:                                                  # geht mit dem Kopf mit
                fig._legen(p, p.ort)
                kopf = fig.lage('head')
                ziel = ziel.lerp(kopf @ V(DECKT_ORT[0]), deckt)
                zeigt, flaeche = (a.normalized().lerp((kopf.to_3x3() @ V(b)).normalized(), deckt) for a, b in ((zeigt, DECKT_ORT[1]), (flaeche, DECKT_ORT[2])))
            hand(fig, p, s, ziel, u, zeigt, flaeche, pol, knick=28)
    return p


# =============================================================================
# Versteckspiel
# =============================================================================
WEG = 90.0                              # so weit wendet sie sich nach links ab, die rechte Seite steht zum Betrachter
P_KREIS = [(0.45, 0.0), (1.55, WEG), (8.35, WEG), (9.55, 0.0)]
P_TRITTE = {1: [(0.50, 45.0), (1.02, 45.0), (8.72, -45.0), (9.24, -45.0)],
            -1: [(0.76, 45.0), (1.28, 45.0), (8.46, -45.0), (8.98, -45.0)]}
# Rute an der rechten Seite hinauf, gegen die Hueften: vor dem Gesicht, nach hinten gezogen, nach vorn gezogen, auf dem Weg dorthin, abgespreizt, fallend
VOR = [(-0.10, 0.27, 1.09), (-0.29, 0.27, 1.28), (-0.44, 0.20, 1.46), (-0.48, 0.10, 1.62)]
HINTEN = [(-0.10, 0.29, 1.08), (-0.24, 0.32, 1.28), (-0.33, 0.28, 1.48), (-0.37, 0.22, 1.66)]
VORN = [(-0.11, 0.27, 1.07), (-0.32, 0.19, 1.23), (-0.45, 0.04, 1.38), (-0.45, -0.11, 1.53)]
UEBER = [(-0.11, 0.29, 1.08), (-0.36, 0.25, 1.25), (-0.50, 0.13, 1.41), (-0.52, 0.00, 1.56)]
AUSSEN = [(-0.09, 0.32, 1.03), (-0.25, 0.42, 1.12), (-0.42, 0.46, 1.24), (-0.58, 0.46, 1.36)]
FAELLT = [(-0.06, 0.30, 1.00), (-0.16, 0.48, 0.98), (-0.26, 0.64, 0.92), (-0.35, 0.78, 0.84)]
FLACH = (1.0, -0.30, 0.20)              # Handflaeche der rechten Hand an der Rute
ELLE = [(1.7, (-0.5, -0.1, -0.85)), (2.1, (-0.4, -0.7, -0.6)), (7.3, (-0.4, -0.7, -0.6)), (7.6, (-0.5, -0.1, -0.85))]       # dorthin weicht der rechte Ellbogen aus
VERSTECKT = dict(dreh=-42, vor=-4, seit=-28, becken_dreh=-14, becken_seit=0, z=-0.03, hals_dreh=-26, kopf_dreh=-34, hals_nick=20, kopf_nick=35, kopf_seit=0)
LUGT_R = dict(dreh=-30, vor=-2, seit=-16, becken_dreh=-10, hals_dreh=-26, kopf_dreh=-38, hals_nick=2, kopf_nick=6, kopf_seit=14, z=-0.012)
LUGT_L = dict(dreh=-50, vor=-8, seit=-22, becken_dreh=-18, hals_dreh=-32, kopf_dreh=-48, hals_nick=2, kopf_nick=8, kopf_seit=-14, z=-0.016)


def fuchs_peek(fig, t, dauer):
    """Versteckspiel: wendet sich ab, holt die Rute an der Seite hoch vors Gesicht, lugt erst rechts, dann links daran vorbei,
    laesst sie fallen und dreht sich zurueck."""
    keys = [
        (0.5, dict(kopf_dreh=14, hals_dreh=6, kopf_nick=12)),
        (1.3, dict(kopf_dreh=-10, hals_dreh=-8, kopf_nick=16, hals_nick=8, dreh=-10, vor=4, z=-0.05, seit=0, becken_seit=0, becken_dreh=0, x=0.0)),
        (2.2, VERSTECKT), (2.75, dict(VERSTECKT, seit=-26, z=-0.040)), (3.4, VERSTECKT),
        (3.8, LUGT_R), (4.35, dict(LUGT_R, kopf_seit=17)), (4.9, LUGT_R),
        (5.25, VERSTECKT), (5.75, dict(VERSTECKT, z=-0.040)),
        (6.2, LUGT_L), (6.7, dict(LUGT_L, kopf_seit=-17)), (7.3, LUGT_L),
        # laesst die Rute fallen, richtet sich auf, dreht sich zurueck
        (7.75, dict(dreh=-12, vor=-4, seit=-4, becken_dreh=-4, hals_dreh=-18, kopf_dreh=-30, hals_nick=-2, kopf_nick=-4, kopf_seit=6, z=0.0)),
        (8.6, dict(dreh=0, vor=4, seit=0, becken_dreh=0, hals_dreh=-10, kopf_dreh=-18, hals_nick=4, kopf_nick=8, kopf_seit=6, z=-0.045)),
        (9.4, dict(kopf_dreh=0, hals_dreh=0, z=-0.030)), (10.1, dict(RUMPF, **KOPF)),
        (1.0, dict(rute_hoch=18, rute_bogen=26, rute_seit=-16)), (1.8, dict(rute_hoch=50, rute_bogen=40, rute_seit=-24)), (7.6, dict(rute_hoch=50, rute_bogen=40, rute_seit=-24)),
        (8.3, dict(rute_hoch=4, rute_bogen=6, rute_seit=16)), (8.9, dict(rute_hoch=14, rute_bogen=24, rute_seit=-14)), (9.6, dict(rute_seit=6)), (10.3, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    k = atem(stell(t), t, dauer)
    heben(k, t, P_TRITTE)
    p = haltung(fig, k)
    R.haltung(fig, p, stell, t, dauer)
    umkreisen(fig, p, t, P_KREIS, P_TRITTE)
    um = B.q([(Z, fluss(P_KREIS, t))])
    weg = bahnen([(1.45, AUSSEN), (2.15, VOR), (3.45, VOR), (3.85, HINTEN), (4.9, HINTEN), (5.25, VOR), (5.65, VOR), (5.92, UEBER), (6.2, VORN), (7.3, VORN), (7.55, AUSSEN), (7.95, FAELLT)])
    u = huelle(t, 1.05, 1.75, 7.6, 8.3)
    auf = [(1.35, 0.0), (2.1, 1.0), (7.1, 1.0), (7.75, 0.0)]             # 1: die Finger der rechten Hand zeigen nach oben, 0: nach unten
    if u > 0.0:                         # die rechte Hand haelt die Rute von aussen und geht mit ihr, die linke liegt am Bauch
        m = weg(min(max(t, 2.15), 7.3))
        hand(fig, p, 1, um @ V((-0.05, -0.195, 1.095)), u, um @ V((-0.95, -0.1, 0.2)), um @ V((0.15, 1.0, 0.0)), um @ V((0.7, -0.2, -0.7)))
        hand(fig, p, -1, um @ (m[1] + V((-0.155, -0.075, -0.03)) + V((-0.10, -0.10, -0.16)) * (1.0 - stufe(1.6, 2.2, t)) + V((0.0, -0.14, -0.05)) * stufe(7.15, 7.5, t)), u, um @ B.q([(B.X, 70.0 - 195.0 * fluss(auf, t))]) @ V((-0.1, -1.0, 0.0)), um @ V((1.0, 0.0, 0.0)).lerp(V(FLACH), fluss(auf, t)), um @ bahn(ELLE, t))
    rute_legen(fig, p, lambda z: [um @ q for q in weg(z)], t, huelle(t, 0.95, 1.75, 7.85, 8.6), 0.03)
    return p


# =============================================================================
# Ruhe, dritter Teil
# =============================================================================
def fuchs_idle_c(fig, t, dauer):
    """Teil 3 der Ruhe, laeuft so oft wie Teil 1 und darf nicht auffallen (Nutzerwunsch 2026-12-24): Sie lauscht. Der Kopf neigt sich
    langsam schraeg, bleibt so und richtet sich wieder auf; das Gewicht sinkt auf das rechte Bein. Keine Hand, kein Fuss, kein Fuchsfeuer."""
    keys = [
        (0.5, KOPF), (2.7, dict(kopf_seit=12, kopf_dreh=-4, hals_dreh=-3, kopf_nick=7, hals_nick=2)), (4.7, dict(kopf_seit=12, kopf_dreh=-4, hals_dreh=-3, kopf_nick=7, hals_nick=2)), (7.5, KOPF),
        (0.3, RUMPF), (3.3, dict(x=-0.032, becken_seit=-4.2, seit=3.6, dreh=0.5, z=-0.022, vor=1.0)), (5.2, dict(x=-0.032, becken_seit=-4.2, seit=3.6, dreh=0.5, z=-0.022, vor=1.0)), (7.7, RUMPF),
        # die Arme haengen und kommen eine Spur spaeter nach
        (0.6, rest('al_', 'ar_')), (3.7, dict(al_ab=17, al_vor=2.5, ar_ab=14.5, ar_vor=1.5)), (5.5, dict(al_ab=17, al_vor=2.5, ar_ab=14.5, ar_vor=1.5)), (7.7, rest('al_', 'ar_')),
        # die Rute schwingt der Huefte langsam nach
        (0.4, rest('rute_')), (2.3, dict(rute_seit=3)), (4.3, dict(rute_seit=-12)), (5.9, dict(rute_seit=-2)), (7.3, rest('rute_')),
    ]
    stell = lambda z: lesen(keys, z, dauer)
    p = haltung(fig, atem(stell(t), t, dauer))
    R.haltung(fig, p, stell, t, dauer)
    return p


CLIPS = [('toss', fuchs_toss, 8.4), ('pounce', fuchs_pounce, 11.0), ('groom', fuchs_groom, 8.2), ('twirl', fuchs_twirl, 7.3), ('idle_c', fuchs_idle_c, 8.0), ('ring', fuchs_ring, 10.6),
         ('curl', fuchs_curl, 13.6), ('peek', fuchs_peek, 10.4)]      # (Name, Funktion(fig, t, dauer), Dauer in Sekunden)
