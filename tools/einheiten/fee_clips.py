# -*- coding: utf-8 -*-
"""Haltungen und Clips der Feenkoenigin (wird am Ende von bewegung.py geladen und nutzt dessen Bausteine).

Sie schwebt immer knapp ueber dem Boden (SCHWEBE: so hoch liegt ihr tiefster Punkt, die Spitzen
der gestreckten Fuesse), die Fluegel schlagen in jedem Clip ausser den Leichen. Idle ist eine
geschlossene Schleife, deren erstes Bild die Ruhepose ist (stand = Idle Bild 1), damit das Spiel
das Idle ohne Pause durchlaufen lassen kann.

Arme: die Ruhehaltung des Golems ist eine T-Pose. arm() hier nimmt wie ueberall das wirkliche
Abspreizen von der Senkrechten (0 = Arm haengt, 90 = waagerecht) und rechnet es fuer
bewegung.arm um (dort ist die Ruhehaltung 45 Grad). dreh + beugt den Ellbogen zur Koerpermitte.

Fluegel: fluegel(oben, unten, hub): so weit sind Vorder- und Hinterfluegel aus der Ebene des
Rueckens nach hinten geschwenkt (0 = flach zur Seite, 90 = ganz nach hinten), hub hebt sie an.
schlag(ph) ist ein Fluegelschlag (ph 0 = offen, 0,5 = hinten zusammen, RUHE_PH in der Ruhe); der Hinterfluegel folgt
etwas spaeter.

Um die Koerperachse passen 0,65 m in die Zelle: ein gestreckter Arm mit Hand-Schuh misst ab
der Schulter rund 0,70 m, waagerecht zur Seite passt er also nie, und die Fluegel (Vorderfluegel 0,44 m)
reichen nach hinten geschwenkt von vorn gesehen fast an den oberen Zellrand.
"""
import math

import bewegung as B
from bewegung import X, Y, Z, P, pose, bein, rumpf, liegen, clip

E = 'feenkoenigin'
AB_RUHE = 90.0          # T-Pose
SCHWEBE = 0.13          # Abstand der Fussspitzen vom Boden in der Ruhe
RUHE_PH = 0.25          # Fluegelschlag in der Ruhepose: halb nach hinten (flach zur Seite waeren sie von der Seite ein Strich)


def arm(s, ab=10.0, **w):
    return B.arm(s, ab=ab - (AB_RUHE - 45.0), **w)


def fluegel(oben=45.0, unten=None, hub=0.0, hub_unten=None):
    unten = oben + 6.0 if unten is None else unten
    hub_unten = hub if hub_unten is None else hub_unten
    t = {}
    for s, e in ((1, '.L'), (-1, '.R')):
        t['wing_up' + e] = [(Y, -s * hub), (Z, s * oben)]
        t['wing_low' + e] = [(Y, -s * hub_unten), (Z, s * unten)]
    return t


def schlag(ph, mitte=40.0, weite=22.0, hub=0.0, nach=0.12):
    """Fluegelschlag: ph 0 = offen (mitte - weite), 0,5 = hinten zusammen (mitte + weite). Ueber
    gut 65 Grad sind die Fluegel von vorn verdeckt und von hinten nur noch ein Strich; in den
    Schleifen bleibt der Schlag deshalb darunter."""
    def stellung(ph):
        o = mitte - weite * math.cos(2 * math.pi * ph)
        u = mitte - weite * math.cos(2 * math.pi * (ph - nach))
        return fluegel(o, u, hub + 6.0 * math.sin(2 * math.pi * ph), hub + 6.0 * math.sin(2 * math.pi * (ph - nach)))
    import fee_fein
    t = stellung(ph)
    if fee_fein.SPRITE:                     # Fluegel mit biegsamen Spitzen (im Menue rechnet das fee_fein.nachschwingen)
        t.update(fee_fein.biegung_im_schlag(stellung, ph, B.q))
    return t


def arme_bas(t=0.0, mehr=1.0):
    """Bras bas: die Arme haengen leicht gerundet vor den Oberschenkeln, die Hand-Schuhe zeigen
    schraeg nach unten zueinander (nicht nach vorn)."""
    w = 2 * math.pi * t
    teile = []
    for s, ph in ((1, 0.0), (-1, 0.7)):
        a = mehr * math.sin(w + ph) if mehr else 0.0
        teile.append(arm(s, ab=16 + 3 * a, vor=6 + 4 * a, dreh=34, beuge=18 + 5 * a, hand_knick=-10))
    return pose(*teile)


def beine(t=0.0, mehr=1.0):
    """Schwebend: das linke Bein fast gestreckt, das rechte leicht gebeugt dahinter, beide Fuesse
    gestreckt (Spitze nach unten); sie pendeln sacht gegeneinander."""
    w = 2 * math.pi * t
    return pose(bein(1, vor=5 + 4 * mehr * math.sin(w), ab=3, knie=8 + 5 * mehr * math.sin(w), fuss=-50),
                bein(-1, vor=-5 - 4 * mehr * math.sin(w), ab=3, knie=30 - 6 * mehr * math.sin(w), fuss=-46))


def schwebe(t=0.0):
    """Idle-Haltung zur Zeit t (0..1 = ein Durchlauf); t = 0 ist die Ruhepose."""
    w = 2 * math.pi * t
    return pose(rumpf(vor=-2 + 1.5 * math.sin(w), kopf_nick=-2 + 3 * math.sin(w), kopf_seit=3 * math.sin(w), kopf_dreh=4 * math.sin(w)),
                arme_bas(t), beine(t), schlag(3 * t + RUHE_PH), hoch=SCHWEBE + 0.022 * math.sin(w))


def stand():
    return schwebe(0.0)


def c_idle(fig, e, i, n):
    """Schweben: hebt und senkt sich einmal je Durchlauf um gut 2 cm, drei Fluegelschlaege, Arme
    und Beine pendeln sacht. Bild 1 ist die Ruhepose, das letzte geht nahtlos in sie ueber."""
    p = P(schwebe(i / n))
    if 'arch.L' in fig.ruhe:
        import fee_menue
        fee_menue.fuesse_woelben(fig, p, i / n)
    return p


def c_walk(fig, e, i, n):
    """Gleiten: vorgeneigt, die Beine wehen nach hinten und schlagen sacht gegeneinander, die
    Arme ein wenig zurueck, zwei kraeftige Fluegelschlaege je Durchlauf."""
    t = i / n
    w = 2 * math.pi * t
    a = math.sin(w)
    return P(pose(rumpf(vor=12, kopf_nick=-10, dreh=3 * a),
                  arm(1, ab=22, vor=-16 + 6 * a, dreh=10, beuge=24, hand_knick=10),
                  arm(-1, ab=22, vor=-16 - 6 * a, dreh=10, beuge=24, hand_knick=10),
                  bein(1, vor=-8 + 9 * a, ab=3, knie=20 - 10 * a, fuss=-62),
                  bein(-1, vor=-8 - 9 * a, ab=3, knie=20 + 10 * a, fuss=-62),
                  schlag(2 * t, mitte=44, weite=26), hoch=SCHWEBE + 0.01 * math.sin(2 * w)))


def c_cast(fig, e, i, n):
    """Zaubern (Schleife): Port de bras. Aus bras bas heben sich die Arme vor den Bauch (en avant),
    weiter gerundet ueber den Kopf (en haut), dabei sinkt sie etwas (sonst stossen die Haende
    oben an die Zelle) und breitet die Fluegel; dann
    oeffnen sich die Arme nach vorn unten und geben den Zauber frei, die Fluegel schlagen zurueck."""
    k = i * 8.0 / n
    bas = stand()
    avant = pose(rumpf(vor=2, kopf_nick=6), arm(1, ab=16, vor=48, dreh=40, beuge=62, hand_knick=6),
                 arm(-1, ab=16, vor=48, dreh=40, beuge=62, hand_knick=6), beine(0.0, 0.0), fluegel(30, 36),
                 hoch=SCHWEBE)
    haut = pose(rumpf(vor=-6, kopf_nick=-12), arm(1, ab=26, vor=130, dreh=80, beuge=88, hand_knick=6),
                arm(-1, ab=26, vor=130, dreh=80, beuge=88, hand_knick=6),
                bein(1, vor=2, ab=3, knie=2, fuss=-56), bein(-1, vor=-2, ab=3, knie=14, fuss=-54),
                fluegel(10, 16, hub=8), hoch=SCHWEBE - 0.07)
    frei = pose(rumpf(vor=8, kopf_nick=4), arm(1, ab=28, vor=60, dreh=6, beuge=14, hand_knick=-12),
                arm(-1, ab=28, vor=60, dreh=6, beuge=14, hand_knick=-12), beine(0.25, 1.0),
                fluegel(58, 64, hub=-6), hoch=SCHWEBE - 0.075)
    return fig.folge([(0, bas), (2, avant), (4, haut), (5.5, frei, 'an'), (8, bas)], k)


def c_punch(fig, e, i, n):
    """Schlag mit dem rechten Hand-Schuh: Schulter zurueck, dann gerade nach vorn durch, die Linke
    zieht zurueck, das rechte Bein schwingt als Gegengewicht nach hinten."""
    k = i * 8.0 / n
    ruhe = stand()
    hol = pose(rumpf(dreh=-16, vor=-2, kopf_dreh=12), arm(-1, ab=30, vor=-24, dreh=20, beuge=96, hand_knick=10),
               arm(1, ab=26, vor=30, dreh=30, beuge=70), beine(0.0, 0.0), schlag(0.45), hoch=SCHWEBE - 0.015)
    stoss = pose(rumpf(dreh=16, vor=6, kopf_dreh=-14), arm(-1, ab=20, vor=80, dreh=8, beuge=22, hand_knick=-6),
                 arm(1, ab=24, vor=-14, dreh=20, beuge=50), bein(1, vor=10, ab=3, knie=10, fuss=-50),
                 bein(-1, vor=-14, ab=3, knie=34, fuss=-50), schlag(0.0, mitte=40), hoch=SCHWEBE - 0.03)
    nach = pose(rumpf(dreh=10, vor=5, kopf_dreh=-8), arm(-1, ab=22, vor=60, dreh=14, beuge=30),
                arm(1, ab=24, vor=0, dreh=20, beuge=44), beine(0.0, 0.0), schlag(0.5), hoch=SCHWEBE - 0.015)
    return fig.folge([(0, ruhe), (2.4, hol), (3.6, stoss, 'an'), (5.4, nach), (8, ruhe)], k)


def c_kick(fig, e, i, n):
    """Grand battement devant mit rechts: das Bein holt etwas nach hinten aus und schwingt
    gestreckt mit gestrecktem Fuss nach vorn oben, die Arme oeffnen sich zur Seite (so weit die
    Zelle es zulaesst), der Oberkoerper bleibt aufrecht."""
    k = i * 8.0 / n
    ruhe = stand()
    hol = pose(rumpf(vor=4), arm(1, ab=34, vor=20, dreh=30, beuge=40), arm(-1, ab=34, vor=20, dreh=30, beuge=40),
               bein(1, vor=2, ab=3, knie=4, fuss=-52), bein(-1, vor=-18, ab=3, knie=10, fuss_rel=-48),
               schlag(0.5), hoch=SCHWEBE - 0.01)
    tritt = pose(rumpf(vor=-8, kopf_nick=-4), arm(1, ab=40, vor=10, dreh=24, beuge=30), arm(-1, ab=40, vor=10, dreh=24, beuge=30),
                 bein(1, vor=-4, ab=3, knie=6, fuss=-54), bein(-1, vor=52, ab=2, knie=4, fuss_rel=-46),
                 schlag(0.0, mitte=38), hoch=SCHWEBE - 0.015)
    zurueck = pose(rumpf(vor=-2), arm(1, ab=30, vor=16, dreh=28, beuge=36), arm(-1, ab=30, vor=16, dreh=28, beuge=36),
                   bein(1, vor=2, ab=3, knie=6, fuss=-52), bein(-1, vor=12, ab=3, knie=16, fuss_rel=-46),
                   schlag(0.5), hoch=SCHWEBE - 0.005)
    return fig.folge([(0, ruhe), (2, hol), (3.6, tritt, 'an'), (5.6, zurueck), (8, ruhe)], k)


def c_shove(fig, e, i, n):
    """Stoss mit beiden Hand-Schuhen: zieht sie vor die Brust, lehnt sich zurueck, stoesst beide
    nach vorn, die Fluegel schlagen dabei nach vorn auf."""
    k = i * 8.0 / n
    ruhe = stand()
    zieht = pose(rumpf(vor=-8, kopf_nick=-4), arm(1, ab=22, vor=56, dreh=34, beuge=118), arm(-1, ab=22, vor=56, dreh=34, beuge=118),
                 bein(1, vor=-6, ab=3, knie=14, fuss=-52), bein(-1, vor=-14, ab=3, knie=30, fuss=-50),
                 fluegel(70, 78, hub=4), hoch=SCHWEBE + 0.02)
    stoss = pose(rumpf(vor=12, kopf_nick=2), arm(1, ab=16, vor=80, dreh=10, beuge=8, hand_knick=-14),
                 arm(-1, ab=16, vor=80, dreh=10, beuge=8, hand_knick=-14),
                 bein(1, vor=8, ab=3, knie=10, fuss=-50), bein(-1, vor=-12, ab=3, knie=28, fuss=-50),
                 fluegel(6, 12, hub=10), hoch=SCHWEBE)
    return fig.folge([(0, ruhe), (2.6, zieht), (3.8, stoss, 'an'), (5.4, stoss), (8, ruhe)], k)


def c_sit(fig, e, i, n):
    """Sitzt in der Luft: Knie vor, Unterschenkel haengen, die Knoechel gekreuzt, die Hand-Schuhe
    auf den Knien, die Fluegel ruhen nach hinten."""
    return P(pose(rumpf(vor=6, becken_vor=-8, kopf_nick=4), arm(1, ab=14, vor=40, dreh=18, beuge=34),
                  arm(-1, ab=14, vor=40, dreh=18, beuge=34),
                  bein(1, vor=84, ab=8, knie=96, fuss=-34), bein(-1, vor=88, ab=-2, knie=102, fuss=-38),
                  fluegel(68, 76), hoch=0.10))


def c_roll(fig, e, i, n):
    """Purzeln: zur Kugel eingerollt, die Fluegel liegen flach und abgesenkt am Ruecken."""
    p = pose(arm(1, ab=14, vor=70, dreh=20, beuge=96), arm(-1, ab=14, vor=70, dreh=20, beuge=96), rumpf(vor=56, kopf_nick=24),
             bein(1, vor=108, knie=122, ab=6, fuss_rel=-30), bein(-1, vor=100, knie=116, ab=6, fuss_rel=-30),
             fluegel(4, 10, hub=-28))                    # flach am Ruecken, abgesenkt
    p['hips'] = [(X, 360.0 * i / n)]
    return P(p)


def c_drown(fig, e, i, n):
    """Ertrinken: rudert mit den Armen, die nassen Fluegel schlagen flach und hilflos, Kopf im Nacken."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return P(pose(arm(1, ab=36 + 10 * a, vor=60 + 14 * a, dreh=14, beuge=60 - 14 * a),
                  arm(-1, ab=36 - 10 * a, vor=60 - 14 * a, dreh=14, beuge=60 + 14 * a),
                  rumpf(vor=-6, dreh=8 * a, kopf_nick=-22, kopf_dreh=-10 * a, seit=5 * b),
                  bein(1, vor=6 + 12 * a, knie=24 - 14 * a, fuss_rel=-30), bein(-1, vor=6 - 12 * a, knie=24 + 14 * a, fuss_rel=-30),
                  fluegel(24 + 22 * a, 30 + 22 * b, hub=-12 + 6 * b), boden=False))


def c_airborne(fig, e, i, n):
    """Flug (Wirbel): waagerecht, Bauch nach unten, je Bild 360/n Grad um die Hochachse weiter;
    Arme rudern, die Fluegel flattern halb offen, die Knie sind angewinkelt."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return liegen(-45.0 - 360.0 * i / n,
                  arm(1, ab=62 + 14 * a, dreh=-85, vor=-3, beuge=74 - 16 * a),
                  arm(-1, ab=62 - 14 * a, dreh=-85, vor=-3, beuge=74 + 16 * a),
                  rumpf(vor=-8, seit=5 * a, kopf_nick=-16, kopf_dreh=12 * b),
                  bein(1, vor=-5 - 5 * b, ab=14 + 6 * a, knie=34 - 12 * b, fuss_rel=-44),
                  bein(-1, vor=-5 + 5 * b, ab=14 - 6 * a, knie=34 + 12 * b, fuss_rel=-44),
                  fluegel(30 + 18 * a, 36 + 18 * b, hub=10 * b), mitte=False)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera, Fluegel flach auf dem Ruecken."""
    return liegen(-70, arm(1, ab=16, vor=-2, beuge=18), arm(-1, ab=66, vor=-3, beuge=22, dreh=-85),
                  rumpf(seit=5, kopf_dreh=58, kopf_nick=-6),
                  bein(1, ab=8, dreh=14, knie=4, fuss_rel=-52), bein(-1, ab=22, dreh=66, knie=44, fuss_rel=-52),
                  fluegel(6, 18, hub=-4, hub_unten=-8))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, arm(1, ab=96, dreh=-85, vor=-3, beuge=70), arm(-1, ab=16, vor=-2, beuge=14),
                  rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6),
                  bein(1, ab=22, dreh=66, knie=40, fuss_rel=-52), bein(-1, ab=8, dreh=14, knie=4, fuss_rel=-52),
                  fluegel(18, 8, hub=-8, hub_unten=-4))


CLIPS = [
    clip('stand', c_idle),
    clip('idle', c_idle, 12, 10),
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
