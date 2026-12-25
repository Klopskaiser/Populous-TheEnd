# -*- coding: utf-8 -*-
"""Bewegungen der stolzen Drachenmaid (echse_anmut.py): die Clips aus echse_natur_clips.py mit neuer Haltung (2026-12-23).

Vorgabe des Auftraggebers: Schenkel leicht nach vorn, Brust deutlich nach hinten geneigt, von der Seite liegen die Schultern
ueber dem Schwanzansatz, der Hals gleicht aus und der Kopf ist gerade; der haengende Arm geht hinter dem Schenkel vorbei."""
import os as _os

_NATUR = _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), 'echse_natur_clips.py')
with open(_NATUR, encoding='utf-8') as _f:
    exec(compile(_f.read(), _NATUR, 'exec'), globals())
from bewegung import bein, liegen, rumpf  # noqa: E402
from echse_clips import beine_lang, hals  # noqa: E402

BECKEN, LENDE, BRUST = 20.0, -32.0, -20.0       # Grad: Becken nach vorn gekippt, Lende und Brust nach hinten
NICK = 25.0                                     # der Hals schwingt nach vorn zurueck
MEHR = (BECKEN + LENDE + BRUST) - (17.0 - 15.0 - 12.0)      # so viel weiter lehnt die Brust als in echse_natur_clips.py


def leib(hohl=1.0, vor=0.0, dreh=0.0, seit=0.0, b_dreh=0.0, b_seit=0.0, hals=0.0, kopf=0.0, k_dreh=0.0, k_seit=0.0):
    """Wie in echse_natur_clips.py, mit staerkerem Hohlkreuz; hohl ueber 1 wirkt nur noch zum Teil."""
    h = hohl if hohl < 1 else 1 + 0.35 * (hohl - 1)
    bk = BECKEN * h
    lende, brust = LENDE * h + 0.35 * vor, BRUST * h + 0.65 * vor
    oben = bk + lende + brust
    nick = NICK * h + hals
    return {'hips': [(Z, b_dreh), (X, bk), (Y, b_seit)],
            'spine': [(Z, (dreh - b_dreh) * 0.5), (X, lende), (Y, (seit - b_seit) * 0.55)],
            'chest': [(Z, (dreh - b_dreh) * 0.5), (X, brust), (Y, (seit - b_seit) * 0.45)],
            'neck': [(Z, 0.4 * k_dreh), (X, nick), (Y, 0.3 * k_seit)],
            'head': [(Z, 0.6 * k_dreh), (X, kopf - oben - nick), (Y, 0.7 * k_seit)]}


def arm(s, ab=10.0, vor=0.0, **mehr):
    """Die Arme haengen an der Brust: lehnt sie weiter zurueck, muessen sie um denselben Winkel nach hinten."""
    return B.arm(s, ab=ab, vor=vor + MEHR, **mehr)


AUSWEICHEN = 20.0                               # Armwechsel im Menue: so weit schwingt die Hand aussen um den Schenkel
ARM_L = dict(ab=21, vor=-14, dreh=18, beuge=60, udreh=6, hand_knick=14)          # angewinkelt, Hand vor dem Schenkel
ARM_R = dict(ab=13, vor=-33, beuge=12, hand_knick=2)                              # lang, geht hinter dem Schenkel vorbei
HOCH = 0.034                                    # aufrechter in den Knien als echse_natur_clips.py


def rute(hoch=4.0, seit=-30.0, amp=0.0, ph=0.0, bogen=-16.0, streck=0.0):
    w = [amp * k * math.sin(2 * math.pi * (ph - v)) for k, v in ((0.7, 0.0), (0.8, 0.12), (1.0, 0.24), (1.2, 0.36))]
    return {'tail1': [(X, hoch - 15.0), (Z, seit + w[0])], 'tail2': [(X, streck), (Z, seit * 0.4 + w[1] + bogen * 0.6)],
            'tail3': [(X, streck), (Z, w[2] + bogen * 0.8)], 'tail4': [(X, streck), (Z, w[3] + bogen)]}


def stand(atmen=0.0, last=1.0, **mehr):
    return pose(tatze(1, vor=0.13, seit=0.015, roll=0), tatze(-1, vor=-0.035, seit=-0.012),
                leib(1.0, vor=-1.5 * atmen, dreh=-3, b_dreh=-7, b_seit=6.5 * last, seit=-1.5, kopf=-1 * atmen),
                arm(1, **ARM_L), arm(-1, **ARM_R), rute(), ort=(-0.034 * last, 0.0, -0.030 + HOCH), **mehr)


VORM = dict(ab=22, vor=56, dreh=30, beuge=104, udreh=10, hand_knick=-12)          # linke Hand vor dem Gesicht


def c_idle(fig, e, i, n):
    """Mustert ihre Krallen: hebt die linke Hand vors Gesicht, dreht sie, laesst sie fallen und wendet sich hochmuetig ab; der Schwanz
    schwingt nach. Ohne Flamme (Nutzervorgabe 2026-12-24: Feuer nur im Kampf und beim Zaubern)."""
    ph = i / n
    ruhe = pose(stand(), rute(amp=10, ph=ph))
    schau = dict(b_dreh=-7, b_seit=8.5, seit=-1.5, hals=2)
    hebt = pose(stand(), leib(1.1, dreh=-5, k_dreh=10, k_seit=5, kopf=4, **schau), arm(1, ab=27, vor=10, dreh=24, beuge=88, hand_knick=0), rute(seit=-34, amp=10, ph=ph))
    mustert = pose(stand(), leib(1.2, dreh=-7, k_dreh=16, k_seit=9, kopf=7, **schau), arm(1, **VORM), rute(hoch=7, seit=-38, amp=10, ph=ph))
    dreht = pose(mustert, leib(1.2, dreh=-7, k_dreh=12, k_seit=-6, kopf=7, **schau), arm(1, **dict(VORM, hand_dreh=-80, hand_knick=-6)))
    weg = pose(stand(), leib(1.25, vor=-2, dreh=2, b_dreh=-7, b_seit=8, seit=-1.5, hals=-4, k_dreh=-28, k_seit=-5, kopf=-8),
               arm(1, ab=40, vor=20, dreh=14, beuge=66, hand_knick=-30), rute(hoch=5, seit=-24, amp=9, ph=ph, bogen=-12))
    p = fig.folge([(0.0, P(ruhe)), (1.0, P(hebt)), (2.0, P(mustert), 'aus'), (3.0, P(mustert)), (4.0, P(dreht)), (5.0, P(weg), 'aus'), (6.0, P(weg)), (8.0, P(ruhe))], float(i))
    return p


# =============================================================================
# Der eine Angriff und das Sitzen
# =============================================================================

def strahl(ph=0.0):
    """Der Flammenatem im Ausfallschritt: vom Hinterfuss bis zur Schnauze eine Linie, die Arme wie Schwingen zurueck.
    ph 0 .. 1 = eine Schleife; das Spiel wiederholt sie, solange sie speit (Shaman._hold_breath_pose)."""
    w, c = math.sin(2 * math.pi * ph), math.cos(2 * math.pi * ph)
    return pose(tatze(1, vor=0.23, seit=-0.02), tatze(-1, vor=-0.22, seit=-0.01, roll=38),
                leib(0.65, vor=36 + 1.0 * c, dreh=4 * w, b_dreh=5, hals=12, kopf=3, k_dreh=5 * w),
                arm(1, ab=30 + 2 * w, vor=-52, beuge=30, hand_knick=-26), arm(-1, ab=30 - 2 * w, vor=-52, beuge=30, hand_knick=-26),
                maul(36), atem(0.37 + 0.03 * c), rute(hoch=12, seit=-56, bogen=-22, amp=5, ph=ph), ort=(0.0, -0.06, -0.110))


def c_shove(fig, e, i, n):
    """Ihr einziger Angriff. Bild 0 bis 2: sie hebt sich auf den Ballen, oeffnet Brust und Arme und holt Luft. Bild 3 bis 5: der
    Strahl (Schleife). Bild 6 und 7: das Maul schliesst sich, sie richtet sich auf."""
    hol = pose(tatze(1, vor=0.12, seit=0.0, roll=30), tatze(-1, vor=-0.05, seit=0.0, roll=6),
               leib(1.35, vor=-6, dreh=-4, b_dreh=-8, b_seit=6, hals=-10, kopf=-10),
               arm(1, ab=46, vor=-10, beuge=34, hand_knick=-28), arm(-1, ab=44, vor=-14, beuge=30, hand_knick=-28),
               maul(5), rute(hoch=12, seit=-44), ort=(-0.025, 0.045, -0.015))
    ende = pose(tatze(1, vor=0.20, seit=0.0), tatze(-1, vor=-0.12, seit=-0.01, roll=14),
                leib(0.95, vor=8, dreh=2, b_dreh=0, b_seit=3, hals=4), arm(1, ab=27, vor=-22, beuge=34, hand_knick=-14),
                arm(-1, ab=22, vor=-26, beuge=20, hand_knick=-16), maul(8), atem(0.10), rute(hoch=9, seit=-44), ort=(-0.01, -0.02, -0.030))
    if 3 <= i <= 5:
        return flackern(P(strahl((i - 3) / 3.0)), i)
    if i < 3:
        return P(fig.folge([(0.0, P(stand())), (2.0, P(hol), 'aus')], (0.7, 1.4, 2.0)[i]))
    return flackern(P(fig.folge([(5.0, P(strahl(1.0))), (6.0, P(ende), 'aus'), (7.6, P(stand()))], i)), i)


def c_sit(fig, e, i, n):
    """Sitzt aufrecht mit durchgedruecktem Ruecken, ein Knie hoch, das andere Bein weiter vorn; die Haende
    liegen locker auf Knie und Schenkel, der Schwanz liegt im Bogen neben ihr."""
    p = P(pose(tatze(1, vor=0.12, seit=0.0), tatze(-1, vor=0.27, seit=-0.01),
                  {'hips': [(Z, -4), (X, -10)], 'spine': [(X, -8)], 'chest': [(Z, -6), (X, -8)], 'neck': [(X, 14)],
                   'head': [(Z, 14), (X, 10)]},
                  B.arm(1, ab=14, vor=34, beuge=30, hand_knick=30), B.arm(-1, ab=14, vor=14, beuge=52, hand_knick=12),
                  rute(hoch=88, seit=-70, bogen=-84, streck=5), ort=(0.0, 0.24, -1.10)))
    p.mitheben = True
    return p


def c_airborne(fig, e, i, n):
    """Wie in echse_clips.py; der Schwanz im engeren Bogen, der Kopf weniger haengend."""
    w = 2 * math.pi * i / n
    a, b = math.sin(w), math.cos(w)
    return liegen(-45.0 - 360.0 * i / n, B.arm(1, ab=32 + 8 * a, dreh=-85, vor=-3, beuge=76 - 14 * a),
                  B.arm(-1, ab=32 - 8 * a, dreh=-85, vor=-3, beuge=76 + 14 * a),
                  rumpf(vor=8, seit=5 * a, kopf_nick=0, kopf_dreh=12 * b), hals(22), maul(10),
                  beine_lang(a, b), {'tail1': [(X, -30), (Y, 34 + 4 * a)], 'tail2': [(X, -8), (Y, 38 + 5 * a)], 'tail3': [(X, -8), (Y, 40 + 6 * a)],
                                      'tail4': [(X, -16), (Y, 42 + 8 * a)]}, mitte=False)


def c_dead_back(fig, e, i, n):
    """Leiche 1: auf dem Bauch, Kopf links und naeher an der Kamera; Beine und Schwanz liegen am Boden."""
    return liegen(-70, B.arm(1, ab=16, vor=-2, beuge=18), B.arm(-1, ab=50, vor=-3, beuge=22),
                  rumpf(seit=5, kopf_dreh=58, kopf_nick=-6), hals(16, dreh=20), maul(8),
                  bein(1, vor=8, ab=10, dreh=14, knie=-18, fuss_rel=-50), bein(-1, vor=14, ab=26, dreh=80, knie=30, fuss_rel=-40),
                  schwanz(hoch=-34, seit=30, streck=2, bogen=30))


def c_dead_front(fig, e, i, n):
    """Leiche 2: auf dem Bauch, Kopf rechts und weiter weg."""
    return liegen(110, B.arm(1, ab=70, dreh=-85, vor=-3, beuge=60), B.arm(-1, ab=16, vor=-2, beuge=14),
                  rumpf(seit=-5, kopf_dreh=-58, kopf_nick=-6), maul(8),
                  bein(1, vor=6, ab=24, dreh=80, knie=20, fuss_rel=-45), bein(-1, vor=4, ab=10, dreh=14, knie=-18, fuss_rel=-50),
                  schwanz(hoch=-34, seit=26, streck=2, bogen=20))


EIGENE = {'stand': c_stand, 'idle': c_idle, 'walk': c_walk, 'cast': c_cast, 'shove': c_shove, 'sit': c_sit,
          'airborne': c_airborne, 'dead_back': c_dead_back, 'dead_front': c_dead_front}
KRAGEN['idle'] = lambda i, n: (RUHE, 12, 16, 16, 14, -4, -2, 4)[i]
KRAGEN['shove'] = lambda i, n: (16, 30, 36, -10, -14, -10, 4, RUHE)[i]
CLIPS = [clip(c['name'], _mit_kragen(c['name'], EIGENE.get(c['name'], c['fn'])), c['n'], c['fps'], c['art'], c['zeigen'])
         for c in D.CLIPS if c['name'] not in ('punch', 'kick')]     # nur ein Angriff (Vorgabe)
