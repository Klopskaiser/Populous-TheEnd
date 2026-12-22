# -*- coding: utf-8 -*-
"""Bewegungen der Tiere (tiere.py); wird am Ende von bewegung.py geladen.

Jedes Tier hat zwei Sheets: `eat` (Fressen, die Ruhe im Spiel, als Schleife) und `walk`
(Laufen; das Spiel spielt es schneller ab, wenn das Tier flieht). Die Drehungen gelten wie in
bewegung.py um die Achsen der Ruhehaltung, relativ zum Elternknochen (Pose.L), oder in der
Welt gegen die Ruhehaltung (Pose.W, Schluessel mit '@' bzw. ueber zu()). Vorzeichen bei Tieren,
die nach -Y schauen:
    X +   Bein nach hinten, Hals und Kopf nach unten, Schwanz hoch
    X -   Bein nach vorn, Kopf hoch, beim Affen: Rumpf aufrichten (um die Huefte)
"""
import math

from mathutils import Quaternion, Vector

from bewegung import X, Y, Z, P, clip


def weich(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def schritt(u, A):
    """Ein Bein im Gang: u = 0 .. 1 ueber einen Doppelschritt. Erste Haelfte Stand (das Bein
    schwingt unter dem Koerper von vorn nach hinten), zweite Haelfte Schwung (es kommt
    angehoben wieder nach vorn). Liefert (Winkel um X, Anheben 0 .. 1)."""
    u %= 1.0
    if u < 0.5:
        return -A + 2 * A * (u / 0.5), 0.0
    k = (u - 0.5) / 0.5
    return A - 2 * A * weich(k), math.sin(math.pi * k)


def zu(fig, n, ziel):
    """Drehung in der Welt, die Knochen n aus seiner Ruherichtung nach ziel dreht."""
    b = fig.sk.data.bones[n]
    ruhe = (b.tail_local - b.head_local).normalized()
    return ruhe.rotation_difference(Vector(ziel).normalized())


# =============================================================================
# Hirschkuh und Hirsch
# =============================================================================

def h_fressen(fig, e, i, n):
    """Kopf am Boden, zupft zweimal je Durchlauf am Gras und kaut; ein Ohr zuckt, der Wedel
    schlaegt einmal."""
    t = i / n
    biss = math.sin(2 * math.pi * 2 * t)
    spec = {
        'chest': [(X, 4)],
        'neck': [(X, 112 + 3 * math.sin(2 * math.pi * t))],
        'head': [(X, -34 + 6 * biss)],
        'f_up.L': [(X, -10)], 'f_up.R': [(X, -6)],
        'f_can.L': [(X, 6)], 'f_can.R': [(X, 3)],
        'h_up.L': [(X, -3)], 'h_up.R': [(X, 2)],
        'ear.L': [(X, 25 * max(0.0, math.sin(2 * math.pi * (t - 0.5) * 2)) if 0.5 <= t < 0.75 else 0)],
        'ear.R': [(Y, -8)],
        'tail': [(X, 10 + 30 * max(0.0, math.sin(2 * math.pi * t * 2)) if t < 0.25 else 10),
                 (Z, 25 * math.sin(2 * math.pi * t * 4) if t < 0.25 else 0)],
    }
    return P(spec)


def h_laufen(fig, e, i, n):
    """Trab: diagonale Beinpaare (links vorn mit rechts hinten). Der Wedel steht hoch (der
    weisse Spiegel blitzt), der Kopf nickt im Takt."""
    t = i / n
    spec = {'neck': [(X, -4 + 4 * math.sin(2 * math.pi * 2 * t))], 'head': [(X, 6)],
            'tail': [(X, 55)], 'ear.L': [(X, 12)], 'ear.R': [(X, 12)]}
    for e_, ph in (('.L', 0.0), ('.R', 0.5)):
        w, hoch = schritt(t + ph, 24)                       # vorn
        spec['f_up' + e_] = [(X, w - 10 * hoch)]
        spec['f_low' + e_] = [(X, -12 * hoch)]
        spec['f_can' + e_] = [(X, 85 * hoch)]
        spec['f_hoof' + e_] = [(X, 35 * hoch)]
        w, hoch = schritt(t + ph + 0.5, 21)                 # hinten, diagonal zum Vorderbein
        spec['h_up' + e_] = [(X, w - 22 * hoch)]
        spec['h_low' + e_] = [(X, 18 * hoch)]
        spec['h_can' + e_] = [(X, 40 * hoch)]
        spec['h_hoof' + e_] = [(X, 30 * hoch)]
    return P(spec)


# =============================================================================
# Affe
# =============================================================================

def a_fressen(fig, e, i, n):
    """Hockt auf den Fersen, der Rumpf aufgerichtet; die Rechte fuehrt eine Frucht zum Mund,
    er beisst ab und kaut, die Hand sinkt wieder auf die Knie. Die Linke liegt auf dem Knie."""
    t = i / n
    hoch = weich(t / 0.3) if t < 0.5 else 1.0 - weich((t - 0.55) / 0.35)     # Hand am Mund
    kau = math.sin(2 * math.pi * 3 * t) * (1.0 if 0.25 < t < 0.6 else 0.3)
    p = P({
        'hips': [(X, -58)],
        'chest': [(X, 12)],
        'neck': [(X, -6)],
        'tail1': [(X, -25)], 'tail2': [(X, -20)], 'tail3': [(X, 10)],
    })
    p.W['head'] = Quaternion(Vector(X), math.radians(6 + 10 * hoch + 3 * kau))
    p.W['neck'] = Quaternion(Vector(X), math.radians(-4 + 6 * hoch))
    for e_, x in (('.L', 1.0), ('.R', -1.0)):
        p.W['h_up' + e_] = zu(fig, 'h_up' + e_, (0.30 * x, -0.80, 0.30))
        p.W['h_low' + e_] = zu(fig, 'h_low' + e_, (0.05 * x, 0.22, -1.0))
        p.W['h_foot' + e_] = Quaternion(Vector(Z), math.radians(-12 * x))
    # linke Hand auf dem Knie
    p.W['f_up.L'] = zu(fig, 'f_up.L', (0.20, -0.45, -1.0))
    p.W['f_low.L'] = zu(fig, 'f_low.L', (0.05, -1.0, -0.15))
    p.W['f_hand.L'] = zu(fig, 'f_hand.L', (0.0, -1.0, -0.5))
    # rechte Hand: vom Schoss zum Mund
    p.W['f_up.R'] = zu(fig, 'f_up.R', (-0.25 + 0.10 * hoch, -0.35 - 0.25 * hoch, -1.0 + 0.55 * hoch))
    p.W['f_low.R'] = zu(fig, 'f_low.R', (0.15 * hoch, -1.0 + 0.55 * hoch, -0.10 + 1.3 * hoch))
    p.W['f_hand.R'] = zu(fig, 'f_hand.R', (0.40 * hoch, -1.0 + 0.6 * hoch, 0.25 + 0.6 * hoch))
    return p


def a_laufen(fig, e, i, n):
    """Gang auf allen vieren, diagonale Paare; der Schwanz steht im Bogen und pendelt."""
    t = i / n
    pendel = math.sin(2 * math.pi * t)
    spec = {'chest': [(Z, 4 * pendel)], 'head': [(X, -6), (Z, -4 * pendel)],
            'tail1': [(X, -8), (Z, 6 * pendel)], 'tail2': [(Z, 5 * pendel)], 'tail3': [(Z, 4 * pendel)]}
    for e_, ph in (('.L', 0.0), ('.R', 0.5)):
        w, hoch = schritt(t + ph, 26)                        # Arme
        spec['f_up' + e_] = [(X, w - 8 * hoch)]
        spec['f_low' + e_] = [(X, 30 * hoch)]
        spec['f_hand' + e_] = [(X, 60 * hoch)]
        w, hoch = schritt(t + ph + 0.5, 24)                  # Beine, diagonal zum Arm
        spec['h_up' + e_] = [(X, w - 16 * hoch)]
        spec['h_low' + e_] = [(X, 34 * hoch)]
        spec['h_foot' + e_] = [(X, 30 * hoch)]
    return P(spec)


# =============================================================================
# Fliegen, Rollen, Leiche (plans/10p Stufe 1b, Nutzervorgabe 2026-12-21)
# =============================================================================
# Anders als bei den Fusseinheiten (art='flug'/'liegt': quer gerendert, das Spiel dreht die Zelle)
# sind die Tierzellen quadratisch: diese Clips laufen in acht Blickrichtungen wie Fressen und Laufen,
# der AnimalRenderer zeichnet sie aufrecht. Der ganze Koerper dreht sich um seine Laengsachse (Y,
# durch die Huefte), also um die Wirbelsaeule: so rollt ein Vierbeiner.

def _laengs(grad):
    """Der ganze Koerper um die Wirbelsaeule gedreht (Welt, Wurzelknochen hips)."""
    return Quaternion(Vector(Y), math.radians(grad))


def h_fliegen(fig, e, i, n):
    """Geworfen: dreht sich einmal je Durchlauf um die Laengsachse und kippt dabei leicht
    vor und zurueck; die Beine strampeln. Bleibt auf seiner Hoehe (das Spiel hebt es an)."""
    t = i / n
    w = 2 * math.pi * t
    k = 0.55 if e == 'hirsch' else 1.0       # der Hirsch ist groesser und hat das Geweih: enger, sonst zu breit
    spec = {'neck': [(X, (35 if e == 'hirsch' else -10) + 12 * math.sin(w))], 'head': [(X, 10)], 'tail': [(X, 40)],
            'ear.L': [(X, 30)], 'ear.R': [(X, 30)], 'boden': False, 'liegt': True}
    for e_, ph in (('.L', 0.0), ('.R', math.pi)):
        spec['f_up' + e_] = [(X, k * (-25 + 28 * math.sin(w * 2 + ph)))]
        spec['f_can' + e_] = [(X, 40 + 30 * math.sin(w * 2 + ph + 1.0) + (1 - k) * 60)]
        spec['h_up' + e_] = [(X, k * (20 - 26 * math.sin(w * 2 + ph)))]
        spec['h_can' + e_] = [(X, 30 + 25 * math.sin(w * 2 + ph + 1.0) + (1 - k) * 60)]
    p = P(spec)
    p.W['hips'] = Quaternion(Vector(X), math.radians(12 * math.sin(w))) @ _laengs(360.0 * t)
    return p


def h_rollen(fig, e, i, n):
    """Ueber den Boden gerollt: eine Umdrehung je Durchlauf, die Beine unter den Bauch gefaltet,
    der Hals eingerollt. Der tiefste Punkt liegt in jedem Bild am Boden."""
    t = i / n
    spec = {'neck': [(X, 55)], 'head': [(X, -20)], 'tail': [(X, 20)],
            'ear.L': [(X, 40)], 'ear.R': [(X, 40)], 'liegt': True}
    for e_ in ('.L', '.R'):
        spec['f_up' + e_] = [(X, -15)]
        spec['f_low' + e_] = [(X, -15)]
        spec['f_can' + e_] = [(X, 135)]
        spec['f_hoof' + e_] = [(X, 40)]
        spec['h_up' + e_] = [(X, -50)]
        spec['h_low' + e_] = [(X, 65)]
        spec['h_can' + e_] = [(X, 75)]
    p = P(spec)
    p.W['hips'] = _laengs(360.0 * t)
    return p


def h_tot(fig, e, i, n):
    """Leiche: auf der linken Seite, die Beine gestreckt, Hals und Kopf liegen lang nach vorn."""
    hirsch = e == 'hirsch'                   # mit Geweih: Kopf naeher an der Brust, sonst zu breit
    spec = {'neck': [(X, 70 if hirsch else 38)], 'head': [(X, -20 if hirsch else -30)], 'tail': [(X, 5)],
            'ear.L': [(X, 35)], 'ear.R': [(X, 35)], 'liegt': True,
            'f_up.L': [(X, -18)], 'f_up.R': [(X, -8)], 'f_can.L': [(X, 10)], 'f_can.R': [(X, 25)],
            'h_up.L': [(X, 14)], 'h_up.R': [(X, 4)], 'h_can.L': [(X, 8)], 'h_can.R': [(X, 20)]}
    p = P(spec)
    p.W['hips'] = _laengs(90.0)
    return p


def a_fliegen(fig, e, i, n):
    """Affe geworfen: Arme und Beine weit gespreizt und rudernd, dreht sich um die Laengsachse."""
    t = i / n
    w = 2 * math.pi * t
    spec = {'head': [(X, -10)], 'tail1': [(X, -20 + 15 * math.sin(w))], 'tail2': [(Z, 20 * math.sin(w))],
            'tail3': [(Z, 20 * math.sin(w + 1.0))], 'boden': False, 'liegt': True}
    for e_, s, ph in (('.L', 1, 0.0), ('.R', -1, math.pi)):
        spec['f_up' + e_] = [(X, -40 + 30 * math.sin(w * 2 + ph)), (Y, -35 * s)]
        spec['f_low' + e_] = [(X, 30)]
        spec['h_up' + e_] = [(X, 20 - 30 * math.sin(w * 2 + ph)), (Y, 30 * s)]
        spec['h_low' + e_] = [(X, 35)]
    p = P(spec)
    p.W['hips'] = Quaternion(Vector(X), math.radians(12 * math.sin(w))) @ _laengs(360.0 * t)
    return p


def a_rollen(fig, e, i, n):
    """Affe gerollt: zusammengekauert (Knie an die Brust, Arme um den Kopf), eine Umdrehung."""
    t = i / n
    spec = {'chest': [(X, 20)], 'neck': [(X, 25)], 'head': [(X, 15)],
            'tail1': [(X, -30)], 'tail2': [(X, -30)], 'tail3': [(X, -20)], 'liegt': True}
    for e_ in ('.L', '.R'):
        spec['f_up' + e_] = [(X, -70)]
        spec['f_low' + e_] = [(X, -80)]
        spec['h_up' + e_] = [(X, -60)]
        spec['h_low' + e_] = [(X, 90)]
    p = P(spec)
    p.W['hips'] = _laengs(360.0 * t)
    return p


def a_tot(fig, e, i, n):
    """Affe als Leiche: auf der linken Seite, Glieder locker, der Schwanz liegt im Bogen."""
    spec = {'neck': [(X, 10)], 'head': [(X, 10)],
            'tail1': [(X, 40)], 'tail2': [(Z, 30)], 'tail3': [(Z, 30)], 'liegt': True,
            'f_up.L': [(X, -30)], 'f_up.R': [(X, -10)], 'f_low.L': [(X, 20)], 'f_low.R': [(X, 35)],
            'h_up.L': [(X, -10)], 'h_up.R': [(X, 15)], 'h_low.L': [(X, 25)], 'h_low.R': [(X, 40)]}
    p = P(spec)
    p.W['hips'] = _laengs(90.0)
    return p


# =============================================================================
# Angriff der Plagetiere (Zauber Stampede, Nutzervorgabe 2026-12-22)
# =============================================================================
# 8 Bilder, 10 fps = 0,8 s, ein Schlagtakt des Spiels (Balance.PLAGUE_FIGHT_COOLDOWN). Das Spiel
# startet den Clip mit dem Schlag und zieht das Leben sofort ab: der Treffer liegt deshalb frueh
# (Bild 2 bis 3), der Rest ist Zurueckkommen und neues Ausholen.

def _wert(liste, i):
    """Stellgroesse je Bild aus einer Liste mit acht Werten."""
    return float(liste[i % len(liste)])


def h_schlagen(fig, e, i, n):
    """Hirschkuh: steigt auf die Hinterbeine und schlaegt mit den Vorderhufen nach vorn unten,
    erst rechts, dann links (so kaempfen Hirschkuehe wirklich). Ohren angelegt."""
    r = _wert([22, 34, 36, 30, 20, 8, 2, 10], i)            # Steigen in Grad
    rechts = _wert([0.3, 1.0, 0.9, 0.2, 0.0, 0.0, 0.0, 0.1], i)     # Huf vorn (1) oder angezogen (0)
    links = _wert([0.0, 0.1, 0.8, 1.0, 0.5, 0.0, 0.0, 0.0], i)
    hoch = min(1.0, r / 30.0)
    p = P({'chest': [(X, -0.15 * r)], 'neck': [(X, 0.75 * r)], 'head': [(X, -6)],
           'tail': [(X, 60)], 'ear.L': [(X, 60)], 'ear.R': [(X, 60)]})
    p.W['hips'] = Quaternion(Vector(X), math.radians(-r))
    for e_, k in (('.L', links), ('.R', rechts)):
        p.W['f_up' + e_] = Quaternion(Vector(X), math.radians(-(30 * hoch + 45 * k)))
        p.L['f_low' + e_] = Quaternion(Vector(X), math.radians(-14 * hoch * (1 - k)))
        p.L['f_can' + e_] = Quaternion(Vector(X), math.radians(95 * hoch * (1 - k)))
        p.L['f_hoof' + e_] = Quaternion(Vector(X), math.radians(30 * hoch * (1 - k)))
        # Hinterbeine: gegen das Steigen gehalten, leicht eingeknickt unter dem Koerper
        p.W['h_up' + e_] = Quaternion(Vector(X), math.radians(-10 * hoch))
        p.W['h_low' + e_] = Quaternion(Vector(X), math.radians(8 * hoch))
        p.W['h_can' + e_] = Quaternion(Vector(X), math.radians(-6 * hoch))
        p.W['h_hoof' + e_] = Quaternion()
    return p


def h_stossen(fig, e, i, n):
    """Hirsch: Geweih gesenkt, Satz nach vorn, reisst den Kopf hoch und geht wieder zurueck."""
    tief = _wert([1.0, 1.0, 0.75, 0.25, 0.0, 0.2, 0.6, 0.9], i)     # Kopf unten
    vor = _wert([0.2, 0.8, 1.0, 0.9, 0.5, 0.1, -0.4, -0.4], i)      # Satz nach vorn
    p = P({'ort': (0.0, -0.10 * vor, 0.0), 'chest': [(X, 10 * tief - 6 * (1 - tief))],
           'neck': [(X, 62 * tief - 6)], 'head': [(X, 34 * tief - 14 * (1 - tief))],
           'tail': [(X, 50)], 'ear.L': [(X, 50)], 'ear.R': [(X, 50)]})
    for e_, s in (('.L', 1.0), ('.R', -1.0)):
        p.L['f_up' + e_] = Quaternion(Vector(X), math.radians(-16 * vor * (1.0 if s > 0 else 0.4) - 6 * tief))
        p.L['f_can' + e_] = Quaternion(Vector(X), math.radians(10 * tief + (12 * max(0.0, vor) if s < 0 else 0)))
        p.L['h_up' + e_] = Quaternion(Vector(X), math.radians(20 * vor * (1.0 if s < 0 else 0.6)))
        p.L['h_low' + e_] = Quaternion(Vector(X), math.radians(-10 * vor))
    return p


def a_schlagen(fig, e, i, n):
    """Affe: richtet sich auf den Hinterbeinen auf, holt mit gebeugten Armen ueber dem Kopf aus
    (gestreckt ragten sie aus der 64er-Zelle) und drischt mit
    beiden Haenden nach vorn unten; der Kopf stoesst mit."""
    auf = _wert([46, 44, 38, 36, 40, 44, 47, 48], i)               # Rumpf aufgerichtet
    arm = _wert([0.62, 0.25, 0.0, 0.0, 0.2, 0.45, 0.64, 0.70], i)    # 1 = ueber dem Kopf, 0 = unten vorn
    p = P({'chest': [(X, 10 - 14 * arm)], 'neck': [(X, 30)], 'head': [(X, 14 - 10 * arm)],
           'tail1': [(X, -30)], 'tail2': [(X, -20)], 'tail3': [(X, 10)]})
    p.W['hips'] = Quaternion(Vector(X), math.radians(-auf))
    for e_, x in (('.L', 1.0), ('.R', -1.0)):
        p.W['f_up' + e_] = zu(fig, 'f_up' + e_, (0.30 * x + 0.20 * x * arm, -1.0 + 0.45 * arm, -0.35 + 0.95 * arm))
        p.W['f_low' + e_] = zu(fig, 'f_low' + e_, (0.05 * x - 0.15 * x * arm, -1.0 + 1.15 * arm, -0.75 + 1.40 * arm))
        p.W['f_hand' + e_] = zu(fig, 'f_hand' + e_, (0.0, -1.0 + 1.1 * arm, -0.6 + 1.1 * arm))
        p.W['h_up' + e_] = zu(fig, 'h_up' + e_, (0.22 * x, -0.45, -1.0))
        p.W['h_low' + e_] = zu(fig, 'h_low' + e_, (0.05 * x, 0.35, -1.0))
        p.W['h_foot' + e_] = Quaternion(Vector(Z), math.radians(-12 * x))
    return p


FRUCHT = {'Frucht': True}
REH = [clip('eat', h_fressen, 8, 5), clip('walk', h_laufen, 8, 10),
       clip('fly', h_fliegen, 8, 8), clip('roll', h_rollen, 8, 10), clip('dead', h_tot, 1, 1)]
CLIPS = {
    'reh': REH + [clip('attack', h_schlagen, 8, 10)],
    'hirsch': REH + [clip('attack', h_stossen, 8, 10)],
    'affe': [clip('eat', a_fressen, 8, 5, zeigen=FRUCHT), clip('walk', a_laufen, 8, 10),
             clip('fly', a_fliegen, 8, 8), clip('roll', a_rollen, 8, 10), clip('dead', a_tot, 1, 1),
             clip('attack', a_schlagen, 8, 10)],
}
