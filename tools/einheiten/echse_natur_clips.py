# -*- coding: utf-8 -*-
"""Bewegungen der natuerlichen Drachenmaid (Vorgaben des Auftraggebers, 2026-12-23).

Ruhehaltung wie auf den Vorlagenbildern: grosses Hohlkreuz, Gewicht auf dem rechten Bein, der linke Arm angewinkelt
vor dem Schenkel, der rechte lang. Gang wie ein Model: Fuesse auf einer Linie, die Huefte arbeitet, der Oberkoerper
bleibt ruhig. Die Flamme bleibt klein am Maul, den Strahl
zeichnet die Spielwelt. Im Kampf Raubkatze und Taenzerin: tief geduckt laden, lang gestreckt vorschnellen, die Arme fliessen nach.
Sitzen, Rollen, Ertrinken, Flug und Leichen kommen aus echse_clips.py.

kragen(grad): 0 = aufgestellt wie gebaut, + = nach hinten angelegt, - = weiter nach vorn gerissen (Drohen)."""
import math

import bewegung as B
import echse_clips as D
from bewegung import P, X, Y, Z, arm, clip, pose
from echse_clips import atem, flackern, maul, schwanz


def kragen(grad):
    return {'kragen.L': [(Z, grad)], 'kragen.R': [(Z, -grad)]}


def _kurve(keys, t):
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if t <= b:
            u = max(0.0, (t - a) / (b - a))
            return x + (y - x) * u * u * (3 - 2 * u)
    return keys[-1][1]


# =============================================================================
# Bausteine
# =============================================================================

def leib(hohl=1.0, vor=0.0, dreh=0.0, seit=0.0, b_dreh=0.0, b_seit=0.0, hals=0.0, kopf=0.0, k_dreh=0.0, k_seit=0.0):
    """Rumpf mit Hohlkreuz: das Becken kippt nach vorn, Lende und Brust richten sich darueber wieder auf, der Hals
    schwingt nach vorn, der Kopf bleibt waagerecht. vor/dreh/seit = Oberkoerper in der Welt, b_* = Becken in der Welt,
    hals = zusaetzlich vor (+) oder zurueck (-), kopf = Nicken in der Welt."""
    bk = 17.0 * hohl
    lende, brust = -15.0 * hohl + 0.35 * vor, -12.0 * hohl + 0.65 * vor
    oben = bk + lende + brust
    nick = 12.0 * hohl + hals
    return {'hips': [(Z, b_dreh), (X, bk), (Y, b_seit)],
            'spine': [(Z, (dreh - b_dreh) * 0.5), (X, lende), (Y, (seit - b_seit) * 0.55)],
            'chest': [(Z, (dreh - b_dreh) * 0.5), (X, brust), (Y, (seit - b_seit) * 0.45)],
            'neck': [(Z, 0.4 * k_dreh), (X, nick), (Y, 0.3 * k_seit)],
            'head': [(Z, 0.6 * k_dreh), (X, kopf - oben - nick), (Y, 0.7 * k_seit)]}


def tatze(s, vor=0.0, seit=0.0, hoch=0.0, roll=0.0, spitz=0.0):
    """Fuss mit festem Ziel, gedreht um den Ballen: roll = Ferse steigt (Grad), der Ballen bleibt stehen;
    spitz = Zehen zeigen nach unten (nur in der Luft). vor/seit/hoch = Versatz des Ballens."""
    e = '.L' if s > 0 else '.R'
    dy, dz = 0.248, 0.338                       # Sprunggelenk ueber dem Ballen (echse_natur.HOCKE, BALLEN)
    a = math.radians(roll)
    y = dy * math.cos(a) - dz * math.sin(a) - dy
    z = dy * math.sin(a) + dz * math.cos(a) - dz
    return {'ziel' + e: (s * seit, -vor + y, hoch + z), '@foot' + e: [(X, roll)], '@toe' + e: [(X, spitz)]}


def rute(hoch=4.0, seit=-30.0, amp=0.0, ph=0.0, bogen=-16.0, streck=0.0):
    """Schwanz als Welle: jedes Glied schwingt spaeter als das davor (ph in Umdrehungen)."""
    w = [amp * k * math.sin(2 * math.pi * (ph - v)) for k, v in ((0.7, 0.0), (0.8, 0.12), (1.0, 0.24), (1.2, 0.36))]
    # das Hohlkreuz kippt das Becken: der Schwanzansatz geht um denselben Winkel zurueck
    return {'tail1': [(X, hoch - 13.0), (Z, seit + w[0])], 'tail2': [(X, streck), (Z, seit * 0.4 + w[1] + bogen * 0.6)],
            'tail3': [(X, streck), (Z, w[2] + bogen * 0.8)], 'tail4': [(X, streck), (Z, w[3] + bogen)]}


ARM_L = dict(ab=17, vor=-10, dreh=34, beuge=64, udreh=10, hand_knick=16)          # angewinkelt, Hand vor dem Schenkel
ARM_R = dict(ab=14, vor=-6, beuge=9, hand_knick=-8)                               # lang


def stand(atmen=0.0, last=1.0, **mehr):
    """Ruhepose. atmen 0..1, last = Gewicht auf ihrem rechten Bein (1) oder mittig (0)."""
    return pose(tatze(1, vor=0.13, seit=0.015, roll=0), tatze(-1, vor=-0.035, seit=-0.012),
                leib(1.0, vor=-1.5 * atmen, dreh=-3, b_dreh=-7, b_seit=6.5 * last, seit=-1.5, kopf=-1 * atmen),
                arm(1, **ARM_L), arm(-1, **ARM_R), rute(), ort=(-0.034 * last, 0.0, -0.030), **mehr)


def c_stand(fig, e, i, n):
    return P(stand())


def c_idle(fig, e, i, n):
    """Atmet, wendet langsam den Kopf wie eine Katze, schnaubt eine kleine Flamme; das Schwanzende spielt."""
    ph = i / n
    a = 0.5 - 0.5 * math.cos(2 * math.pi * ph)
    blick = _kurve([(0.0, 0.0), (0.38, 20.0), (0.62, -4.0), (1.0, 0.0)], ph)
    s = pose(stand(atmen=a), leib(1.0 + 0.10 * a, vor=-1.5 * a, dreh=-3 + 0.15 * blick, b_dreh=-7, b_seit=6.5, seit=-1.5, k_dreh=blick,
                                  k_seit=0.25 * blick, kopf=-2 * a),
             arm(1, **dict(ARM_L, beuge=64 + 6 * a, hand_knick=16 - 14 * a)), arm(-1, **dict(ARM_R, ab=14 + 1.5 * a)), rute(amp=11, ph=ph))
    p = P(pose(s, maul(_kurve([(0.40, 0), (0.55, 13), (0.80, 0)], ph)), atem(_kurve([(0.45, 0), (0.56, 0.32), (0.75, 0)], ph))))
    return flackern(p, i)


# =============================================================================
# Modellgang
# =============================================================================

SCHRITT = 0.235                                 # halbe Schrittlaenge (Ballen gegen die Ruhelage)
STAND = 0.58                                    # Anteil, den ein Fuss am Boden ist


def gang(ph):
    """Ein Doppelschritt; ph 0 = der linke Fuss setzt vorn auf. Die Fuesse treffen fast auf einer Linie auf."""
    teile = []
    for s, p in ((1, ph % 1.0), (-1, (ph + 0.5) % 1.0)):
        if p < STAND:
            u = p / STAND
            vor = SCHRITT * (1 - 2 * u)
            roll = 44.0 * max(0.0, (u - 0.55) / 0.45) ** 1.6
            teile.append(tatze(s, vor=vor, seit=-0.078, roll=roll))
        else:
            u = (p - STAND) / (1 - STAND)
            w = u * u * (3 - 2 * u)
            vor = -SCHRITT + 2 * SCHRITT * w
            hoch = 0.105 * math.sin(math.pi * min(1.0, u * 1.06)) ** 1.2 if u < 0.94 else 0.0
            roll = 44.0 * (1 - u) ** 1.1 + 6.0 * math.sin(math.pi * u)
            teile.append(tatze(s, vor=vor, seit=-0.078 + 0.055 * math.sin(math.pi * u), hoch=hoch, roll=roll, spitz=roll + 26.0 * math.sin(math.pi * u)))
    # Mitte des Standes links bei ph = STAND / 2: dort ist die linke Huefte am hoechsten und am weitesten draussen
    m = math.cos(2 * math.pi * (ph - STAND / 2))
    v = math.cos(2 * math.pi * ph)              # +1: linkes Bein vorn
    teile.append(leib(0.9, vor=0.0, dreh=1.5 * v, seit=0.0, b_dreh=-11.0 * v, b_seit=-9.0 * m, kopf=-2.0))
    teile.append(arm(1, ab=16, vor=-12 - 16 * v, dreh=5, beuge=16 - 5 * v, hand_knick=-10 + 6 * v))
    teile.append(arm(-1, ab=16, vor=-12 + 16 * v, dreh=5, beuge=16 + 5 * v, hand_knick=-10 - 6 * v))
    teile.append(rute(hoch=0, seit=-30, amp=11, ph=ph + 0.1, bogen=-30))
    return pose(*teile, ort=(0.036 * m, 0.0, -0.030 + 0.012 * math.cos(4 * math.pi * (ph - STAND / 2))))


def c_walk(fig, e, i, n):
    return P(gang(i / n))


# =============================================================================
# Zaubern und Kampf
# =============================================================================

def c_cast(fig, e, i, n):
    """Beschwoerungstanz (Schleife): die Arme ziehen einen Bogen von der Huefte ueber die Brust nach vorn, der Leib
    windet sich gegen sie; dann stoesst sie die Klauen vor."""
    beine = pose(tatze(1, vor=0.12, seit=0.03), tatze(-1, vor=-0.08, seit=0.02, roll=14))
    sammeln = pose(beine, leib(0.8, vor=4, dreh=-20, b_dreh=8, b_seit=6, k_dreh=16, kopf=2, hals=4),
                   arm(1, ab=22, vor=46, dreh=22, beuge=84, hand_knick=-20), arm(-1, ab=26, vor=6, dreh=30, beuge=92, hand_knick=14),
                   maul(6), atem(0.10), rute(hoch=8, seit=-40, bogen=-22), ort=(-0.03, 0.02, -0.055))
    oeffnen = pose(beine, leib(1.35, vor=-10, dreh=8, b_dreh=-6, b_seit=-3, hals=-10, kopf=-14, k_dreh=-6),
                   arm(1, ab=44, vor=46, dreh=-6, beuge=60, hand_knick=-34), arm(-1, ab=34, vor=-14, dreh=-8, beuge=42, hand_knick=-28),
                   maul(16), atem(0.18), rute(hoch=8, seit=-52, bogen=-20), ort=(0.01, 0.0, -0.030))
    kreis = pose(beine, leib(1.2, vor=-6, dreh=20, b_dreh=-10, b_seit=-6, hals=-4, kopf=-8, k_dreh=-14),
                 arm(1, ab=35, vor=-12, dreh=-6, beuge=44, hand_knick=-28), arm(-1, ab=34, vor=54, dreh=4, beuge=66, hand_knick=-34),
                 maul(12), atem(0.16), rute(hoch=6, seit=-56, bogen=-18), ort=(0.03, 0.0, -0.040))
    stoss = pose(beine, leib(0.9, vor=14, dreh=2, b_dreh=-6, b_seit=2, hals=8, kopf=2),
                 arm(1, ab=17, vor=52, dreh=10, beuge=36, hand_knick=-44), arm(-1, ab=17, vor=46, dreh=10, beuge=42, hand_knick=-44),
                 maul(6), atem(0.0), rute(hoch=10, seit=-46, bogen=-18), ort=(0.0, -0.03, -0.060))
    p = fig.folge([(0, sammeln), (2, oeffnen), (4, kreis), (5.4, stoss, 'an'), (6.2, stoss), (8, sammeln)], i * 8.0 / n)
    return flackern(p, i)


def c_punch(fig, e, i, n):
    """Feuerstoss: zieht sich wie eine Katze auf das hintere Bein zurueck, der Hals legt sich als S in den Nacken,
    dann schnellt sie lang gestreckt vor; ein Arm fuehrt, der andere fliesst nach hinten."""
    laden = pose(tatze(1, vor=0.13, seit=0.01, roll=26), tatze(-1, vor=-0.06, seit=0.01),
                 leib(1.3, vor=-6, dreh=-14, b_dreh=-14, b_seit=7, hals=-18, kopf=-6),
                 arm(1, ab=24, vor=34, dreh=20, beuge=88, hand_knick=20), arm(-1, ab=26, vor=-24, beuge=34, hand_knick=-20),
                 maul(4), rute(hoch=10, seit=-46), ort=(-0.03, 0.085, -0.135))
    sprung = pose(tatze(1, vor=0.22, seit=-0.02), tatze(-1, vor=-0.16, seit=-0.02, roll=30),
                  leib(1.1, vor=20, dreh=12, b_dreh=8, b_seit=0, hals=16, kopf=6),
                  arm(1, ab=29, vor=-34, dreh=-6, beuge=22, hand_knick=-26), arm(-1, ab=22, vor=26, dreh=12, beuge=52, hand_knick=-30),
                  maul(32), atem(0.32), rute(hoch=12, seit=-56, bogen=-20), ort=(0.0, -0.055, -0.095))
    halt = pose(sprung, leib(1.15, vor=22, dreh=14, b_dreh=8, hals=18, kopf=8), arm(1, ab=30, vor=-38, dreh=-6, beuge=18, hand_knick=-30))
    ende = pose(stand(), leib(1.1, vor=6, dreh=4, b_dreh=0, b_seit=4, hals=4, kopf=0), maul(10), atem(0.12),
                arm(1, ab=24, vor=-14, dreh=12, beuge=40, hand_knick=-6), arm(-1, ab=18, vor=4, beuge=24, hand_knick=-16), rute(hoch=10, seit=-44),
                ort=(-0.01, -0.02, -0.055))
    p = fig.folge([(0.0, P(stand())), (0.17, laden, 'aus'), (0.29, sprung, 'an'), (0.46, halt), (0.58, ende, 'weich'), (0.76, P(stand()))], i / 10.0)
    return flackern(p, i)


def c_kick(fig, e, i, n):
    """Fegender Atem: gleitet tief in die Hocke, das hintere Bein lang gestreckt, und zieht den Strahl in einem Bogen
    von ihrer Rechten nach links; Arme und Schwanz schwingen als Gegengewicht mit."""
    beine = pose(tatze(1, vor=0.12, seit=0.03), tatze(-1, vor=-0.13, seit=0.06, roll=20))
    hol = pose(beine, leib(1.2, vor=-4, dreh=-30, b_dreh=-14, b_seit=5, hals=-14, k_dreh=-18, kopf=-4),
               arm(1, ab=24, vor=44, dreh=22, beuge=80, hand_knick=-10), arm(-1, ab=27, vor=-22, beuge=32, hand_knick=-24),
               maul(4), rute(hoch=2, seit=-26, bogen=-30), ort=(-0.02, 0.04, -0.075))
    rechts = pose(beine, leib(1.0, vor=20, dreh=-26, b_dreh=-10, b_seit=4, hals=12, k_dreh=-26, kopf=8),
                  arm(1, ab=28, vor=34, dreh=8, beuge=50, hand_knick=-30), arm(-1, ab=33, vor=-32, beuge=24, hand_knick=-28),
                  maul(30), atem(0.32), rute(hoch=10, seit=-42, bogen=-22), ort=(-0.03, 0.0, -0.135))
    links = pose(beine, leib(1.0, vor=20, dreh=28, b_dreh=12, b_seit=-5, hals=12, k_dreh=26, kopf=8),
                 arm(1, ab=33, vor=-32, beuge=24, hand_knick=-28), arm(-1, ab=28, vor=34, dreh=8, beuge=50, hand_knick=-30),
                 maul(30), atem(0.34), rute(hoch=10, seit=-60, bogen=-24), ort=(0.035, 0.0, -0.135))
    ende = pose(stand(), leib(1.1, vor=6, dreh=12, b_dreh=2, b_seit=0, hals=2, k_dreh=10), arm(1, ab=26, vor=-14, beuge=34, hand_knick=-14),
                arm(-1, ab=20, vor=12, dreh=8, beuge=34, hand_knick=-20), maul(8), atem(0.12), rute(hoch=8, seit=-46), ort=(0.0, 0.0, -0.065))
    p = fig.folge([(0.0, P(stand())), (0.15, hol, 'aus'), (0.27, rechts, 'an'), (0.50, links, 'weich'), (0.62, ende, 'aus'), (0.76, P(stand()))], i / 10.0)
    return flackern(p, i)


def c_shove(fig, e, i, n):
    """Grosser Strahl: hebt die Brust, die Arme oeffnen sich nach hinten wie Schwingen, dann ein langer Ausfallschritt,
    vom Hinterfuss bis zur Schnauze eine Linie."""
    hol = pose(tatze(1, vor=0.10, seit=0.0, roll=34), tatze(-1, vor=-0.04, seit=0.0),
               leib(1.55, vor=-12, dreh=0, b_dreh=-6, b_seit=6, hals=-22, kopf=-16),
               arm(1, ab=44, vor=-22, beuge=30, hand_knick=-30), arm(-1, ab=42, vor=-24, beuge=26, hand_knick=-30),
               maul(6), rute(hoch=14, seit=-46), ort=(-0.03, 0.06, -0.050))
    strahl = pose(tatze(1, vor=0.27, seit=-0.02), tatze(-1, vor=-0.20, seit=-0.01, roll=34),
                  leib(1.1, vor=26, dreh=0, b_dreh=4, b_seit=0, hals=18, kopf=6),
                  arm(1, ab=28, vor=-42, beuge=16, hand_knick=-30), arm(-1, ab=28, vor=-42, beuge=16, hand_knick=-30),
                  maul(36), atem(0.36), rute(hoch=12, seit=-58, bogen=-22), ort=(0.0, -0.06, -0.125))
    halt = pose(strahl, leib(1.15, vor=28, dreh=3, b_dreh=4, hals=20, kopf=8), atem(0.40), ort=(0.0, -0.060, -0.130))
    ende = pose(stand(), leib(1.1, vor=8, b_dreh=-2, b_seit=3, hals=4), arm(1, ab=26, vor=-20, beuge=34, hand_knick=-12),
                arm(-1, ab=22, vor=-18, beuge=18, hand_knick=-16), maul(10), atem(0.12), rute(hoch=10, seit=-46), ort=(-0.01, -0.02, -0.060))
    p = fig.folge([(0.0, P(stand())), (0.17, hol, 'aus'), (0.30, strahl, 'an'), (0.50, halt), (0.62, ende), (0.76, P(stand()))], i / 10.0)
    return flackern(p, i)


# =============================================================================
# Clips: eigene Bewegungen, sonst echse_clips.py; dazu der Kragen
# =============================================================================

RUHE = 8.0
KRAGEN = {                                      # je Clip: Funktion (Bild, Anzahl) -> Grad
    'stand': lambda i, n: RUHE,
    'idle': lambda i, n: _kurve([(0.0, RUHE), (0.38, 4), (0.58, 16), (0.80, 14), (1.0, RUHE)], i / n),
    'walk': lambda i, n: 24 + 3 * math.cos(4 * math.pi * i / n),
    'cast': lambda i, n: _kurve([(0, 20), (2, 0), (4, -4), (5.4, 16), (8, 20)], i * 8.0 / n),
    'punch': lambda i, n: _kurve([(0.0, RUHE), (0.17, 34), (0.29, -10), (0.46, -8), (0.76, RUHE)], i / 10.0),
    'kick': lambda i, n: _kurve([(0.0, RUHE), (0.15, 30), (0.27, -8), (0.50, -8), (0.76, RUHE)], i / 10.0),
    'shove': lambda i, n: _kurve([(0.0, RUHE), (0.17, 36), (0.30, -12), (0.50, -12), (0.76, RUHE)], i / 10.0),
    'sit': lambda i, n: 24.0,
    'roll': lambda i, n: 42.0,
    'drown': lambda i, n: 20.0 + 6 * math.sin(2 * math.pi * i / n),
    'airborne': lambda i, n: 34.0,
    'dead_back': lambda i, n: 38.0,
    'dead_front': lambda i, n: 38.0,
}
EIGENE = {'stand': c_stand, 'idle': c_idle, 'walk': c_walk, 'cast': c_cast, 'punch': c_punch, 'kick': c_kick, 'shove': c_shove}

# Schwanzende staerker eingerollt (Grad), damit es in der Sprite-Zelle bleibt
EINROLLEN = {'sit': -34.0, 'roll': -34.0}


def _mit_kragen(name, fn):
    def neu(fig, e, i, n):
        p = fn(fig, e, i, n)
        if name in EIGENE:
            # frisch, weil setzen() die Fussziele verschiebt
            p.ziel = {s: v.copy() for s, v in p.ziel.items()}
            p.mitziehen = True
        for k, v in kragen(KRAGEN[name](i, n)).items():
            p.L[k] = B.q(v)
        if name in EINROLLEN:
            for k, a in (('tail3', 0.5), ('tail4', 1.0)):
                p.L[k] = p.L[k] @ B.q([(Z, a * EINROLLEN[name])])
        return p
    return neu


CLIPS = [clip(c['name'], _mit_kragen(c['name'], EIGENE.get(c['name'], c['fn'])), c['n'], c['fps'], c['art'], c['zeigen']) for c in D.CLIPS]
