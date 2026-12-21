"""Bolzenwerfer mit Drehturm (Nutzervorgabe 2026-12-12): baut das Spielmodell komplett aus
Code. Es loest das alte Modell (bolzenwerfer_bauen.py, jetzt nach ausgang_alt/) ab; die
Knoten bewegt FlakRig (scripts/units/flak_rig.gd), Vertrag in LIESMICH.md.

Aufruf (Blender im Hintergrund, siehe LIESMICH.md):
    blender --background --factory-startup --python bolzenwerfer_turm_bauen.py -- [<vorschau-ordner>]

Ausgang:   ../../assets/models/units/crossbow_flak.glb
Texturen:  texturen_bolzenwerfer_turm/*.png
Protokoll: bau_protokoll_bolzenwerfer_turm.txt neben diesem Skript

Alle Masse stehen in SPIELKOORDINATEN: x quer (+x = links), y hoch, z vorn, Meter,
Ursprung am Boden in der Mitte zwischen den Achsen. Erst beim Schreiben der Netze wird
nach Blender umgerechnet (Spiel (x, y, z) -> Blender (x, -z, y)).

Aufbau: Die Armbrust sitzt auf einem Drehturm vorn auf dem Wagen (Achse x = 0, z = TURM_Z)
und schwenkt +-SCHWENK_GRAD nach vorn; Wagen, Stuetzen und Dampfmaschine bleiben stehen.
Der Riemen laeuft von der Riemenscheibe der Maschine auf die Turmscheibe hinter dem Turm;
von dort fuehren ein Winkelgetriebe und eine Schnecke auf die senkrechte Welle in der
Turmachse (nicht sichtbar). In der linken Turmwange sitzt die Kurbel; ihre Scheibe liegt
aussen in der Wange, das Pleuel ist sichtbar. Das Pleuel SCHIEBT: es drueckt den
Spannschieber nach hinten, dessen Klaue (zwei Finger beidseits der Bolzenrinne) vor der
Sehne liegt und sie bis in die Abzugskerbe schiebt. Danach laeuft der Schieber wieder vor;
in der Ruhelage steht er vorn, die Sehne liegt gespannt in der Kerbe.

Knoten:
  Turret             leerer Knoten in der Turmachse auf dem Drehkranz; dreht um y. Kinder:
    TurretBody       Trommel, Wangen, Schaft, Bogenklammer, Abzug
    Crank            Kurbelscheibe in der linken Wange, eine Umdrehung um x je Schuss
    Rod              Pleuel: Ursprung im Kurbelzapfen, fuehrt zum Zapfen des Schiebers
    Slider           Spannschieber: Ursprung im Pleuelzapfen, gleitet in z; Klaue davor
    Limb_L / Limb_R  Wurfarme (Kinder String_L/String_R) wie beim alten Modell
    Bolt, Magazine, MagazineBolts
  Wheel_FL/FR/RL/RR, Pulley, TowerPulley, Belt, Flywheel, Piston, Anchor_FL/FR/Rear,
  Chimney, Flag      fest am Wagen (wie beim alten Modell; TowerPulley = Turmscheibe)
"""
import bpy
import bmesh
import sys
import os
import math
import zlib
import struct
import traceback
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.normpath(os.path.join(HIER, '..', '..', 'assets', 'models', 'units'))
TEX = os.path.join(HIER, 'texturen_bolzenwerfer_turm')
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
VORSCHAU = ARGS[0] if ARGS and ARGS[0] not in ('', '-') else None

# --- Vertrag mit dem Spiel (dieselben Zahlen stehen in scripts/units/flak_rig.gd) ---------
# Dazu ARM_FEDERWEG (unten berechnet) und RIEMEN_V_JE_UMDREHUNG (aus dem Riemen), beide im
# Protokoll unter "Vertrag".
ANKER_SCHWENK = 2.2         # rad: Stuetzbeine und Erdsporn von eingeklappt nach gesetzt
TURMSCHEIBE_UEBERSETZUNG = 3.0  # die Turmscheibe dreht so viel schneller als die Kurbel
MAGAZIN_KIPP = 0.85         # rad: so weit klappt das Magazin beim Nachladen hoch
KOLBEN_HUB = 0.06           # m: Kolbenstange laeuft +-KOLBEN_HUB in z

# --- Stellschrauben (Spielkoordinaten) -------------------------------------------------
RAD_R = 0.28                # Raeder: Radius = Achshoehe
RAD_B = 0.10
SPUR = 0.56                 # Radmitte in x
ACHSE_V = 0.55
ACHSE_H = -0.60
HOLM_X = 0.36               # Laengsholme des Rahmens
HOLM_B = 0.10
HOLM_Y0, HOLM_Y1 = 0.34, 0.46
RAHMEN_Z0, RAHMEN_Z1 = -1.00, 0.90
DECK_Y = 0.50
DECK_Z1 = -0.42
# Drehturm
TURM_Z = 0.62               # Drehachse (x = 0)
SCHWENK_GRAD = 100.0        # +- so weit schwenkt der Turm (200 Grad nach vorn)
SOCKEL_R, SOCKEL_Y1 = 0.31, 0.49        # Grundplatte auf den Holmen
KRANZ_R, KRANZ_Y1 = 0.30, 0.52          # eiserner Drehkranz (fest)
TROMMEL_R, TROMMEL_Y0 = 0.16, 0.522     # Drehtrommel (dreht) zwischen den Wangen; die Kurbel liegt ausserhalb
WANGE_X0, WANGE_X1 = 0.10, 0.20         # Wangen links und rechts neben dem Schaft
WANGE_Z0, WANGE_Z1 = 0.43, 0.81
WANGE_Y1 = 0.86
# Armbrust
SCHAFT_B = 0.20
SCHAFT_Y0, SCHAFT_Y1 = 0.70, 0.86
SCHAFT_Z0, SCHAFT_Z1 = 0.02, 1.02
SEHNE_Y = 0.89              # Bolzen und Sehne (FlakBolt.FLY_HEIGHT 0,9)
WURZEL = (0.10, 0.97)       # Wurzel eines Wurfarms (x, z)
SPITZE = (0.97, 0.72)       # Armspitze entspannt (x, z): dort liegt die Sehne an
ARM_D0, ARM_D1 = 0.14, 0.07     # Wurfarm: Dicke an Wurzel und Spitze
ARM_H0, ARM_H1 = 0.17, 0.10     # ... und Hoehe
# Kurbeltrieb in der linken Wange (schiebt)
KURBEL_Y, KURBEL_Z = 0.71, TURM_Z      # hoch genug, dass Scheibe und Pleuelauge ueber Trommel und Kranz bleiben
KURBEL_R = 0.125
KURBELSCHEIBE_R = KURBEL_R + 0.028
KURBEL_X0 = 0.203                      # Scheibe 3 mm vor der Wange
AUGE_R = 0.035                         # Pleuelaugen
PLEUEL_L = 0.40
PLEUEL_X = 0.24
ZAPFEN_Y = 0.78             # Zapfen des Schiebers, seitlich durch einen Schlitz im Schaft
KLAUE_RUHE = 0.745          # Mitte der Klauenfinger in der Ruhelage (knapp vor der entspannten Sehne)
KLAUE_DICKE = 0.02
SEHNE_R = 0.011
# Antrieb
SCHEIBE_Y, SCHEIBE_Z = 0.74, -0.72     # Welle von Riemenscheibe und Schwungrad
SCHEIBE_R = 0.088
TS_Y, TS_Z, TS_R = 0.535, 0.27, 0.065  # Turmscheibe hinter dem Turm
RIEMEN_X0, RIEMEN_X1 = 0.13, 0.20      # Riemenebene (wie beim alten Modell)
RIEMEN_D = 0.016            # Riemendicke
SCHWUNG_R = 0.21
SCHWUNG_X0, SCHWUNG_X1 = 0.31, 0.37
KESSEL_X, KESSEL_Z, KESSEL_R = -0.13, -0.70, 0.23
KESSEL_Y1 = 0.98
SCHLOT_Y1 = 1.40
SCHLOT_R = 0.078
SCHLOT_ZAHN = 0.07          # gezackte Krone wie bei den Dampfpanzern: Zackenspitzen bei SCHLOT_Y1
SCHLOT_MUENDUNG = SCHLOT_Y1 - 0.05      # Knoten Chimney, innen in der Krone (wie bei den Dampfpanzern)
MAG_X = 0.085               # Magazin: halbe Breite, Hoehe, Laenge
MAG_Y0, MAG_Y1 = 0.94, 1.22
MAG_Z1 = 0.90
BOLZEN_L = 0.60
BEIN_GELENK = (0.45, 0.40, 0.90)       # Stuetzbein links (rechts gespiegelt)
BEIN_L = 0.60
BEIN_ZIEL = (0.42, -0.72, 0.55)        # Richtung gesetzt: vorn, aussen, in den Boden
SPORN_GELENK = (0.0, 0.40, -1.03)
SPORN_L = 0.68
SPORN_ZIEL = (0.0, -0.6, -0.8)

# abgeleitet: Kurbeltrieb. Der Schieberzapfen liegt HINTER der Kurbel und um h darueber;
# vorderer Totpunkt = Kurbelzapfen zeigt vom Schieber weg (Ruhelage), hinterer = zu ihm hin.
_h = ZAPFEN_Y - KURBEL_Y
ABST_VORN = math.sqrt((PLEUEL_L - KURBEL_R) ** 2 - _h * _h)
ABST_HINTEN = math.sqrt((PLEUEL_L + KURBEL_R) ** 2 - _h * _h)
ZAPFEN_VORN = KURBEL_Z - ABST_VORN                  # Ruhelage
ZAPFEN_HINTEN = KURBEL_Z - ABST_HINTEN              # Sehne in der Kerbe
HUB = ZAPFEN_VORN - ZAPFEN_HINTEN
KLAUE_ABST = KLAUE_RUHE - ZAPFEN_VORN               # Klaue vor dem Zapfen
KERBE = KLAUE_RUHE - HUB - KLAUE_DICKE / 2 - SEHNE_R    # Sehnenmitte gespannt
MAG_Z0 = KERBE + 0.035
W_VORN = math.atan2(-_h, ABST_VORN)                 # Kurbelwinkel in der (z, y)-Ebene
W_HINTEN = math.atan2(_h, -ABST_HINTEN)
PHASE_HINTEN = ((W_VORN - W_HINTEN) % (2 * math.pi)) / (2 * math.pi)


def _spitze_bei(w, seite=1):
    dx, dz = seite * (SPITZE[0] - WURZEL[0]), SPITZE[1] - WURZEL[1]
    w = seite * w
    return (seite * WURZEL[0] + dx * math.cos(w) + dz * math.sin(w),
            WURZEL[1] - dx * math.sin(w) + dz * math.cos(w))


def _federweg():
    """Biegewinkel der Wurfarme, bei dem die Sehne gespannt so lang ist wie entspannt."""
    lo, hi = 0.0, 0.6
    for _ in range(60):
        m = (lo + hi) / 2
        x, z = _spitze_bei(m)
        if math.hypot(x, z - KERBE) > SPITZE[0]:
            lo = m
        else:
            hi = m
    return (lo + hi) / 2


ARM_FEDERWEG = _federweg()

_log = open(os.path.join(HIER, 'bau_protokoll_bolzenwerfer_turm.txt'), 'w', encoding='utf-8')


def log(*teile):
    _log.write(' '.join(str(t) for t in teile) + '\n')
    _log.flush()


# =============================================================================
# Texturen (kachelbar, auf 256 px gerechnet; Rauschen wie in tools/gebaeude)
# =============================================================================

N = 256
FY = (np.fft.fftfreq(N) * N)[:, None]
FX = (np.fft.fftfreq(N) * N)[None, :]
YY, XX = np.mgrid[0:N, 0:N] / N           # Zeile 0 = oberer Bildrand
ZX = (XX - 0.5) * 2
ZY = -(YY - 0.5) * 2
ZR = np.sqrt(ZX * ZX + ZY * ZY)


def farbe(r, g, b):
    return np.array([r, g, b], dtype=float) / 255.0


def rausch(rng, fx, fy=None):
    """Kachelbares Rauschen, Mittel 0, Streuung 1; fx gross und fy klein gibt
    senkrechte Streifen (Maserung entlang v)."""
    fy = fx if fy is None else fy
    w = rng.standard_normal((N, N))
    m = np.exp(-0.5 * ((FX / fx) ** 2 + (FY / fy) ** 2))
    r = np.real(np.fft.ifft2(np.fft.fft2(w) * m))
    r -= r.mean()
    return r / (r.std() + 1e-9)


def fbm(rng, f0, okt=4):
    s = np.zeros((N, N))
    a = 1.0
    for o in range(okt):
        s += a * rausch(rng, f0 * 2 ** o)
        a *= 0.5
    return s / s.std()


def glatt(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mische(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def tex_holz(rng, n=3, basis=(126, 82, 51), fugen=True):
    """Bohlen entlang v im warmen Braun der Feuerramme: Maserung, dunkle Risse,
    helle abgegriffene Stellen, dunkle Fugen mit heller Kante."""
    k = np.floor(XX * n).astype(int) % n
    fu = XX * n - np.floor(XX * n)
    col = farbe(*basis) * (0.84 + 0.30 * rng.random((n, 1)))[k]
    col = col * (1 + 0.12 * rausch(rng, 64, 3) + 0.05 * rausch(rng, 150, 10))[..., None]
    ader = np.sin((XX * 9 * n + 0.9 * rausch(rng, 4, 2.5) + 2.0 * rng.random(n)[k]) * 2 * math.pi)
    col = col * (1 - 0.13 * glatt(0.55, 1.0, ader))[..., None]
    col = mische(col, farbe(178, 124, 80), glatt(0.9, 2.2, rausch(rng, 26, 3)) * 0.42)
    col = mische(col, farbe(44, 26, 16), glatt(1.8, 2.4, rausch(rng, 96, 2.2)) * 0.9)
    if fugen:
        rand = np.minimum(fu, 1 - fu)
        col = mische(col, farbe(182, 130, 86), glatt(0.16, 0.07, rand) * 0.30)
        col = mische(col, farbe(34, 21, 14), glatt(0.05, 0.018, rand))
        stoss = rng.random(n)[k]
        d = np.abs(YY - stoss)
        d = np.minimum(d, 1 - d)
        col = mische(col, farbe(38, 24, 16), glatt(0.010, 0.004, d))
    return col


def _eisen_grund(rng, basis=(52, 52, 58)):
    col = np.ones((N, N, 3)) * farbe(*basis)
    col = col * (1 + 0.10 * fbm(rng, 6, 4))[..., None]
    col = mische(col, farbe(112, 112, 122), glatt(1.3, 2.4, rausch(rng, 80, 7)) * 0.5)
    return mische(col, farbe(98, 60, 40), glatt(1.5, 2.4, rausch(rng, 20)) * 0.45)


def tex_eisen(rng):
    return _eisen_grund(rng)


def tex_eisenband(rng):
    """Eisenband quer zu v: oben helle, unten dunkle Kante, in der Mitte eine Niete je
    Kachel (eine Kachel = zwei Bandbreiten)."""
    col = _eisen_grund(rng, (50, 50, 56))
    col = mische(col, farbe(132, 132, 142), glatt(0.16, 0.04, YY) * 0.75)
    col = mische(col, farbe(26, 26, 30), glatt(0.84, 0.97, YY) * 0.8)
    r = np.sqrt(((XX - 0.5) / 0.085) ** 2 + ((YY - 0.5) / 0.17) ** 2)
    col = mische(col, farbe(30, 30, 34), glatt(1.35, 1.0, r) * 0.8)
    kopf = glatt(1.0, 0.75, r)
    niete = farbe(104, 104, 114) * (1.0 + 0.5 * np.clip(0.5 - YY, -0.2, 0.2) / 0.17)[..., None]
    return mische(col, niete, kopf)


def tex_kessel(rng):
    """Kesselblech: dunkel, genietete Naehte (senkrecht zweimal, waagerecht einmal je Kachel)."""
    col = _eisen_grund(rng, (40, 43, 50))
    for mitte, feld, quer in ((0.25, XX, YY), (0.75, XX, YY), (0.5, YY, XX)):
        d = np.abs(feld - mitte)
        col = mische(col, farbe(22, 23, 27), glatt(0.014, 0.004, d))
        col = mische(col, farbe(92, 96, 108), glatt(0.03, 0.018, np.abs(d - 0.022)) * 0.35)
        reihe = np.abs(((quer * 8) % 1.0) - 0.5) / 8
        r = np.sqrt((np.abs(d - 0.05)) ** 2 + reihe ** 2)
        col = mische(col, farbe(104, 108, 120), glatt(0.022, 0.012, r))
    return col


def tex_messing(rng):
    col = np.ones((N, N, 3)) * farbe(176, 134, 58)
    col = col * (1 + 0.08 * fbm(rng, 5, 4))[..., None]
    col = mische(col, farbe(108, 80, 38), glatt(0.6, 1.9, rausch(rng, 14)) * 0.55)
    return mische(col, farbe(226, 194, 112), glatt(1.2, 2.3, rausch(rng, 70, 6)) * 0.6)


def tex_riemen(rng):
    """Heller Rohhautriemen entlang v (Nutzervorgabe 2026-12-12: hebt sich vom Holz ab):
    dunkle Naehte an beiden Kanten, viermal je Kachel eine dunkle Querfuge (daran sieht
    man ihn laufen)."""
    col = np.ones((N, N, 3)) * farbe(218, 208, 186)
    col = col * (1 + 0.06 * fbm(rng, 7, 3) + 0.04 * rausch(rng, 30, 90))[..., None]
    rand = np.minimum(XX, 1 - XX)
    col = mische(col, farbe(150, 130, 100), glatt(0.10, 0.02, rand) * 0.7)
    stich = (np.abs(rand - 0.17) < 0.035) & (((YY * 16) % 1.0) < 0.55)
    col = mische(col, farbe(92, 66, 42), stich.astype(float) * 0.85)
    t = (YY * 4) % 1.0
    col = mische(col, farbe(160, 138, 106), glatt(0.16, 0.06, np.abs(t - 0.5)) * 0.8)
    return mische(col, farbe(70, 50, 34), glatt(0.035, 0.015, np.abs(t - 0.5 - 0.19)))


def tex_sehne(rng):
    col = np.ones((N, N, 3)) * farbe(204, 178, 122)
    drall = ((XX * 2 + YY * 6) % 1.0)
    col = mische(col, farbe(128, 100, 62), glatt(0.25, 0.0, np.abs(drall - 0.5)) * 0.7)
    return col * (1 + 0.06 * rausch(rng, 60))[..., None]


def tex_rad(rng):
    """Radscheibe von der Seite (Bild auf die Scheibe gespannt): Bohlen, Eisenreifen mit
    Nieten, Nabe, zwei Querleisten."""
    col = tex_holz(rng, n=5, basis=(120, 78, 48))
    leiste = (np.abs(np.abs(ZY) - 0.42) < 0.085) & (ZR < 0.86)
    dunkler = tex_holz(rng, n=1, basis=(92, 58, 36), fugen=False)
    col = mische(col, np.rot90(dunkler), leiste.astype(float))
    kante = (np.abs(np.abs(np.abs(ZY) - 0.42) - 0.085) < 0.012) & (ZR < 0.86)
    col = mische(col, farbe(30, 19, 13), kante.astype(float) * 0.9)
    eisen = _eisen_grund(rng, (58, 58, 65))
    reif = glatt(0.83, 0.85, ZR)
    col = mische(col, eisen, reif)
    col = mische(col, farbe(24, 24, 28), glatt(0.025, 0.008, np.abs(ZR - 0.84)) * 0.9)
    col = mische(col, farbe(128, 128, 138), glatt(0.03, 0.01, np.abs(ZR - 0.975)) * 0.6)
    w = np.arctan2(ZY, ZX)
    for i in range(8):
        a = (i + 0.5) * math.pi / 4
        r = np.sqrt((ZX - 0.915 * math.cos(a)) ** 2 + (ZY - 0.915 * math.sin(a)) ** 2)
        col = mische(col, farbe(118, 118, 128), glatt(0.045, 0.028, r))
    col = mische(col, farbe(24, 20, 18), glatt(0.30, 0.265, ZR) * 0.9)
    col = mische(col, eisen * 1.1, glatt(0.265, 0.25, ZR))
    col = mische(col, farbe(26, 26, 30), glatt(0.03, 0.012, np.abs(ZR - 0.12)) * 0.8)
    return mische(col, farbe(126, 126, 136), glatt(0.10, 0.07, ZR) * 0.8)


def tex_bolzenstapel(rng):
    """Bolzen nebeneinander, Spitze oben (v = 1): runder Schaft, Messingspitze, rote Befiederung."""
    n = 5
    fu = XX * n - np.floor(XX * n)
    rund = 1.0 - (np.abs(fu - 0.5) * 2) ** 2
    schaft = farbe(150, 112, 68) * (1 + 0.08 * rausch(rng, 80, 4))[..., None]
    col = schaft * (0.45 + 0.75 * rund)[..., None]
    spitze = farbe(214, 176, 84) * (0.5 + 0.7 * rund)[..., None]
    col = mische(col, spitze, glatt(0.13, 0.10, YY))
    feder = farbe(168, 52, 40) * (0.55 + 0.6 * rund)[..., None]
    col = mische(col, feder, glatt(0.84, 0.87, YY))
    return mische(col, farbe(22, 15, 10), glatt(0.14, 0.05, np.minimum(fu, 1 - fu)))


def tex_bolzen(rng):
    """Ein Bolzen entlang v: Schaft, Messingspitze oben (v = 1), Befiederung unten."""
    col = np.ones((N, N, 3)) * farbe(96, 66, 40)
    col = col * (1 + 0.08 * rausch(rng, 60, 4))[..., None]
    col = mische(col, farbe(222, 184, 88), glatt(0.16, 0.12, YY))
    return mische(col, farbe(176, 54, 40), glatt(0.82, 0.86, YY))


def tex_glut(rng):
    n = fbm(rng, 5, 4)
    col = mische(farbe(255, 132, 30), farbe(255, 214, 96), glatt(-0.5, 1.2, n))
    return mische(col, farbe(130, 40, 10), glatt(-1.2, -2.0, n))


def tex_dunkel(rng):
    return np.ones((N, N, 3)) * farbe(22, 17, 14) * (1 + 0.2 * fbm(rng, 6, 3))[..., None]


def tex_tuch(rng):
    """Wimpel: helles Leinen (das Spiel multipliziert es mit der Stammesfarbe)."""
    col = np.ones((N, N, 3)) * farbe(236, 232, 222)
    gewebe = 0.5 + 0.5 * np.sin(XX * 2 * math.pi * 24) * np.sin(YY * 2 * math.pi * 24)
    col = col * (0.90 + 0.10 * gewebe)[..., None]
    return col * (1 + 0.05 * fbm(rng, 3, 3))[..., None]


# Name -> (Funktion, Pixel, Startwert)
TEXTUREN = {
    'holz': (tex_holz, 256, 11),
    'holz_glatt': (lambda rng: tex_holz(rng, n=1, basis=(118, 76, 46), fugen=False), 256, 12),
    'eisen': (tex_eisen, 64, 13),
    'eisenband': (tex_eisenband, 64, 14),
    'kessel': (tex_kessel, 128, 15),
    'messing': (tex_messing, 64, 16),
    'riemen': (tex_riemen, 64, 17),
    'sehne': (tex_sehne, 32, 18),
    'rad': (tex_rad, 256, 19),
    'bolzenstapel': (tex_bolzenstapel, 64, 20),
    'bolzen': (tex_bolzen, 32, 21),
    'glut': (tex_glut, 32, 22),
    'dunkel': (tex_dunkel, 32, 23),
    'tuch': (tex_tuch, 32, 24),
}

# Name -> (Textur, Meter je Kachel, Leuchtstaerke, beidseitig)
MATERIAL = {
    'holz': ('holz', 0.45, 0, False),
    'holz_glatt': ('holz_glatt', 0.40, 0, False),
    'eisen': ('eisen', 0.40, 0, False),
    'eisenband': ('eisenband', 0.20, 0, False),
    'kessel': ('kessel', 0.50, 0, False),
    'messing': ('messing', 0.30, 0, False),
    'riemen': ('riemen', 0.25, 0, True),
    'sehne': ('sehne', 0.10, 0, False),
    'rad': ('rad', 1.0, 0, False),
    'bolzenstapel': ('bolzenstapel', 0.15, 0, False),
    'bolzen': ('bolzen', 1.0, 0, False),
    'glut': ('glut', 0.3, 1.2, False),
    'dunkel': ('dunkel', 0.5, 0, True),
    'flag': ('tuch', 0.3, 0, True),
}


def png_schreiben(pfad, bild):
    """Eigener PNG-Schreiber: 8 bit, ohne Farbprofil (Godot verschluckt sich an ICC)."""
    a = (np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    roh = b''.join(b'\x00' + a[y].tobytes() for y in range(h))

    def stueck(typ, daten):
        return (struct.pack('>I', len(daten)) + typ + daten
                + struct.pack('>I', zlib.crc32(typ + daten) & 0xffffffff))
    with open(pfad, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n'
                + stueck(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + stueck(b'IDAT', zlib.compress(roh, 9)) + stueck(b'IEND', b''))


def texturen_bauen():
    os.makedirs(TEX, exist_ok=True)
    for alt in os.listdir(TEX):
        if alt.endswith('.png'):
            os.remove(os.path.join(TEX, alt))
    for name, (fn, px, saat) in sorted(TEXTUREN.items()):
        a = fn(np.random.default_rng(saat))
        k = N // px
        png_schreiben(os.path.join(TEX, name + '.png'), a.reshape(px, k, px, k, 3).mean(axis=(1, 3)))
    log('Texturen geschrieben nach', TEX)


def kachel(mat):
    return MATERIAL[mat][1]


def eingang(knoten, *namen):
    for n in namen:
        if n in knoten.inputs:
            return knoten.inputs[n]
    return None


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    tex, _, leucht, beidseitig = MATERIAL[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    m.use_backface_culling = not beidseitig
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    eingang(bsdf, 'Roughness').default_value = 0.9
    eingang(bsdf, 'Metallic').default_value = 0.0
    spec = eingang(bsdf, 'Specular IOR Level', 'Specular')
    if spec is not None:
        spec.default_value = 0.2
    img = bpy.data.images.load(os.path.join(TEX, tex + '.png'), check_existing=True)
    knoten = m.node_tree.nodes.new('ShaderNodeTexImage')
    knoten.image = img
    m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Base Color'))
    if leucht:
        m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Emission Color', 'Emission'))
        eingang(bsdf, 'Emission Strength').default_value = leucht
    return m


# =============================================================================
# Geometrie-Baukasten (Spielkoordinaten)
# =============================================================================

def B(p):
    """Spiel (x, y, z) -> Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def B_matrix(x, y, z, ort):
    """4x4-Blender-Matrix eines Knotens, dessen lokale SPIEL-Achsen (x, y, z) in
    Spielkoordinaten gegeben sind. Godot lokal (x, y, z) = Blender lokal (x, z, -y)."""
    m = Matrix.Identity(4)
    bx, by, bz = B(x), -B(z), B(y)
    for i in range(3):
        m[i][0], m[i][1], m[i][2] = bx[i], by[i], bz[i]
        m[i][3] = B(ort)[i]
    return m


def normale(pts):
    n = Vector((0, 0, 0))
    for i in range(len(pts)):
        a, c = pts[i], pts[(i + 1) % len(pts)]
        n.x += (a.y - c.y) * (a.z + c.z)
        n.y += (a.z - c.z) * (a.x + c.x)
        n.z += (a.x - c.x) * (a.y + c.y)
    return n


class Teil:
    """Sammelt Flaechen mit UV und Material; alle Punkte in Spielkoordinaten."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.mats = []
        self.m = Matrix.Identity(4)
        self.nr = 0

    def versatz(self):
        """Je Bauteil ein anderer Texturausschnitt, sonst sehen alle Balken gleich aus."""
        self.nr += 1
        return (self.nr * 0.37) % 1.0, (self.nr * 0.23) % 1.0

    def flaeche(self, pts, uvs, mat, aussen=None):
        welt = [self.m @ Vector(p) for p in pts]
        uvs = list(uvs)
        if aussen is not None:
            a = self.m.to_3x3() @ Vector(aussen)
            if normale(welt).dot(a) < 0:
                welt.reverse()
                uvs.reverse()
        if normale(welt).length < 1e-10:
            return None
        try:
            f = self.bm.faces.new([self.bm.verts.new(B(p)) for p in welt])
        except ValueError:
            return None
        if mat not in self.mats:
            self.mats.append(mat)
        f.material_index = self.mats.index(mat)
        f.smooth = True
        for schleife, uv in zip(f.loops, uvs):
            schleife[self.uv].uv = uv
        return f

    def objekt(self, name, welt=None, scharf=40):
        """Blender-Objekt mit der Knotenmatrix `welt` (Blender, Standard Einheit)."""
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        lose = [v for v in self.bm.verts if not v.link_faces]
        if lose:
            bmesh.ops.delete(self.bm, geom=lose, context='VERTS')
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for n in self.mats:
            me.materials.append(material(n))
        try:
            me.set_sharp_from_angle(angle=math.radians(scharf))
        except Exception as fehler:
            log('  set_sharp_from_angle fehlt:', fehler)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if welt is not None:
            me.transform(welt.inverted())
            ob.matrix_world = welt
        return ob


class trafo:
    """with trafo(t, M): alle Flaechen im Block werden mit M (Spielkoordinaten) versetzt."""

    def __init__(self, t, m):
        self.t, self.neu = t, m

    def __enter__(self):
        self.alt = self.t.m
        self.t.m = self.alt @ self.neu

    def __exit__(self, *a):
        self.t.m = self.alt


def rahmen(a, c, oben=(0, 1, 0)):
    """Matrix, deren z-Achse von a nach c zeigt; y moeglichst nach `oben`."""
    a, c = Vector(a), Vector(c)
    z = (c - a).normalized()
    o = Vector(oben)
    if abs(z.dot(o.normalized())) > 0.98:
        o = Vector((1, 0, 0))
    x = o.cross(z).normalized()
    y = z.cross(x)
    m = Matrix.Identity(4)
    for i in range(3):
        m[i][0], m[i][1], m[i][2], m[i][3] = x[i], y[i], z[i], a[i]
    return m, (c - a).length


def kasten(t, mitte, groesse, mat, faser=2, stirn=None, v_fit=False):
    """Quader; die Maserung (Textur-v) laeuft entlang der Achse `faser`. v_fit (Eisenband):
    v laeuft genau einmal ueber die Ausdehnung in `faser`, eine Kachel in u = zwei Bandbreiten."""
    du, dv = t.versatz()
    c = Vector(mitte)
    h = Vector(groesse) / 2
    for ax in range(3):
        i, j = [a for a in range(3) if a != ax]
        for s in (-1, 1):
            pts = []
            for si, sj in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [0.0, 0.0, 0.0]
                p[ax] = c[ax] + s * h[ax]
                p[i] = c[i] + si * h[i]
                p[j] = c[j] + sj * h[j]
                pts.append(tuple(p))
            m = stirn if (stirn and ax == faser) else mat
            k = kachel(m)
            if v_fit and ax != faser:
                quer = j if faser == i else i
                breite = 2 * h[faser]
                uvs = [(p[quer] / (2 * breite) + du, (p[faser] - c[faser] + h[faser]) / breite) for p in pts]
            elif faser == i:
                uvs = [(p[j] / k + du, p[i] / k + dv) for p in pts]
            else:
                uvs = [(p[i] / k + du, p[j] / k + dv) for p in pts]
            n = [0, 0, 0]
            n[ax] = s
            t.flaeche(pts, uvs, m, n)


def balken(t, a, c, breite, hoehe, mat, oben=(0, 1, 0), stirn=None, faser=2, v_fit=False):
    """Balken von a nach c, Maserung laengs (faser 2 = laengs, 0 = Breite, 1 = Hoehe)."""
    m, l = rahmen(a, c, oben)
    with trafo(t, m):
        kasten(t, (0, 0, l / 2), (breite, hoehe, l), mat, faser, stirn, v_fit)


def zyl(t, a, c, r, mat, seg=10, r2=None, deckel='beide', v_fit=False, mat_deckel=None):
    """Zylinder oder Kegelstumpf von a (Radius r) nach c (Radius r2)."""
    m, l = rahmen(a, c)
    r2 = r if r2 is None else r2
    k = kachel(mat)
    u_rep = max(1, round(2 * math.pi * max(r, r2) / k))
    du, dv = t.versatz()
    v1 = 1.0 if v_fit else l / k
    with trafo(t, m):
        def punkt(rr, z, j):
            w = 2 * math.pi * j / seg
            return (rr * math.cos(w), rr * math.sin(w), z)
        for j in range(seg):
            wm = 2 * math.pi * (j + 0.5) / seg
            u0, u1 = j / seg * u_rep + du, (j + 1) / seg * u_rep + du
            if r2 < 1e-6:
                t.flaeche([punkt(r, 0, j), punkt(r, 0, j + 1), (0, 0, l)],
                          [(u0, dv), (u1, dv), ((u0 + u1) / 2, v1 + dv)], mat,
                          (math.cos(wm), math.sin(wm), 0.3))
            else:
                t.flaeche([punkt(r, 0, j), punkt(r, 0, j + 1), punkt(r2, l, j + 1), punkt(r2, l, j)],
                          [(u0, dv), (u1, dv), (u1, v1 + dv), (u0, v1 + dv)], mat,
                          (math.cos(wm), math.sin(wm), 0))
        md = mat_deckel or mat
        kd = kachel(md)
        if deckel in ('beide', 'unten') and r > 1e-6:
            pts = [punkt(r, 0, j) for j in range(seg)]
            t.flaeche(pts, [(p[0] / kd + du, p[1] / kd + dv) for p in pts], md, (0, 0, -1))
        if deckel in ('beide', 'oben') and r2 > 1e-6:
            pts = [punkt(r2, l, j) for j in range(seg)]
            t.flaeche(pts, [(p[0] / kd + du, p[1] / kd + dv) for p in pts], md, (0, 0, 1))


def dreh(t, profil, mat, seg=16, v_fit=False, u_rep=None):
    """Drehkoerper um die lokale y-Achse aus einem Profil [(r, y), ...]. Die Normale
    zeigt rechts vom Profilweg nach aussen: (dy, -dr)."""
    k = kachel(mat)
    r_ref = max(r for r, _ in profil)
    u_rep = u_rep or max(1, round(2 * math.pi * r_ref / k))
    s = [0.0]
    for (ra, ya), (rb, yb) in zip(profil, profil[1:]):
        s.append(s[-1] + math.hypot(rb - ra, yb - ya))
    du, dv = t.versatz()

    def punkt(r, y, j):
        w = 2 * math.pi * j / seg
        return (r * math.cos(w), y, r * math.sin(w))

    for j in range(seg):
        wm = 2 * math.pi * (j + 0.5) / seg
        u0, u1 = j / seg * u_rep + du, (j + 1) / seg * u_rep + du
        for i in range(len(profil) - 1):
            (ra, ya), (rb, yb) = profil[i], profil[i + 1]
            if v_fit:
                va, vb = s[i] / s[-1], s[i + 1] / s[-1]
            else:
                va, vb = s[i] / k + dv, s[i + 1] / k + dv
            dr, dy = rb - ra, yb - ya
            aussen = (dy * math.cos(wm), -dr, dy * math.sin(wm))
            if rb < 1e-6:
                t.flaeche([punkt(ra, ya, j), punkt(ra, ya, j + 1), (0, yb, 0)],
                          [(u0, va), (u1, va), ((u0 + u1) / 2, vb)], mat, aussen)
            elif ra < 1e-6:
                t.flaeche([(0, ya, 0), punkt(rb, yb, j + 1), punkt(rb, yb, j)],
                          [((u0 + u1) / 2, va), (u1, vb), (u0, vb)], mat, aussen)
            else:
                t.flaeche([punkt(ra, ya, j), punkt(ra, ya, j + 1), punkt(rb, yb, j + 1), punkt(rb, yb, j)],
                          [(u0, va), (u1, va), (u1, vb), (u0, vb)], mat, aussen)


def scheibe(t, mitte, r, richtung, mat, seg=16):
    """Kreisflaeche, das Bild auf die Scheibe gespannt."""
    n = Vector(richtung).normalized()
    o = Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((0, 0, 1))
    x = o.cross(n).normalized()
    y = n.cross(x)
    pts, uvs = [], []
    for j in range(seg):
        w = 2 * math.pi * j / seg
        pts.append(tuple(Vector(mitte) + (x * math.cos(w) + y * math.sin(w)) * r))
        uvs.append((0.5 + 0.5 * math.cos(w), 0.5 + 0.5 * math.sin(w)))
    t.flaeche(pts, uvs, mat, tuple(n))


def box_uv(pts, k, du=0.0, dv=0.0):
    n = normale([Vector(p) for p in pts])
    ax = max(range(3), key=lambda i: abs(n[i]))
    i, j = [a for a in range(3) if a != ax]
    return [(p[i] / k + du, p[j] / k + dv) for p in pts]


def auszug(t, umriss, vec, mat):
    """Ebenes Vieleck (3D-Punkte) entlang vec ausgezogen: Prisma mit beiden Deckeln."""
    du, dv = t.versatz()
    k = kachel(mat)
    P = [Vector(p) for p in umriss]
    v = Vector(vec)
    mitte = sum(P, Vector()) / len(P) + v / 2
    t.flaeche([tuple(p) for p in P], box_uv(P, k, du, dv), mat, tuple(-v))
    Q = [p + v for p in P]
    t.flaeche([tuple(p) for p in Q], box_uv(Q, k, du, dv), mat, tuple(v))
    for i in range(len(P)):
        a, c = P[i], P[(i + 1) % len(P)]
        viereck = [a, c, c + v, a + v]
        aussen = (a + c) / 2 + v / 2 - mitte
        t.flaeche([tuple(p) for p in viereck], box_uv(viereck, k, du, dv), mat, tuple(aussen))



def schornstein(t, y0, y1, r, zahn_h=SCHLOT_ZAHN, zaehne=8):
    """Eiserner Schornstein mit Fussflansch, Band und gezackter Krone (Zackenspitzen bei y1), wie
    in dampfpanzer_bauen.py; im lokalen Rahmen des Kessels (Achse x = z = 0)."""
    rk = r + 0.045
    yk = y1 - zahn_h
    dreh(t, [(r + 0.025, y0), (r + 0.025, y0 + 0.03), (r, y0 + 0.035), (r * 0.94, yk - 0.07)], 'eisen', seg=10)
    dreh(t, [(r * 0.94, yk - 0.07), (rk, yk), (rk, yk + 0.012), (rk - 0.014, yk + 0.012), (rk - 0.014, yk - 0.03)],
         'eisen', seg=10)
    scheibe(t, (0, yk - 0.03, 0), rk - 0.014, (0, 1, 0), 'dunkel', seg=10)
    ym = (y0 + yk) / 2
    rb = r * 0.97 + 0.01
    dreh(t, [(rb, ym - 0.03), (rb, ym + 0.03)], 'eisenband', seg=10, v_fit=True, u_rep=4)
    for i in range(zaehne):
        a0, a1 = 2 * math.pi * i / zaehne, 2 * math.pi * (i + 1) / zaehne
        am = (a0 + a1) / 2
        p0 = (rk * math.cos(a0), yk - 0.005, rk * math.sin(a0))
        p1 = (rk * math.cos(a1), yk - 0.005, rk * math.sin(a1))
        sp = ((rk + 0.015) * math.cos(am), y1, (rk + 0.015) * math.sin(am))
        auszug(t, [p0, p1, sp], (-math.cos(am) * 0.014, 0, -math.sin(am) * 0.014), 'eisen')

def zug(t, pfad, schnitte, mat, oben=(0, 1, 0), enden=True):
    """Rechteckquerschnitt (Breite quer, Hoehe entlang `oben`) entlang eines Pfads;
    schnitte = [(breite, hoehe), ...] je Pfadpunkt. Maserung laengs."""
    P = [Vector(p) for p in pfad]
    n = len(P)
    U = Vector(oben).normalized()
    ecken = []
    for i in range(n):
        T = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        S = U.cross(T).normalized()
        b, h = schnitte[i]
        ecken.append([P[i] + S * (sx * b / 2) + U * (sy * h / 2)
                      for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    k = kachel(mat)
    du, dv = t.versatz()
    s = 0.0
    for i in range(n - 1):
        l = (P[i + 1] - P[i]).length
        for q in range(4):
            a0, a1 = ecken[i][q], ecken[i][(q + 1) % 4]
            b0, b1 = ecken[i + 1][q], ecken[i + 1][(q + 1) % 4]
            aussen = (a0 + a1 + b0 + b1) / 4 - (P[i] + P[i + 1]) / 2
            u0 = q * 0.25 + du
            u1 = u0 + (a1 - a0).length / k
            t.flaeche([tuple(a0), tuple(a1), tuple(b1), tuple(b0)],
                      [(u0, s / k + dv), (u1, s / k + dv), (u1, (s + l) / k + dv), (u0, (s + l) / k + dv)],
                      mat, tuple(aussen))
        s += l
    if enden:
        t.flaeche([tuple(p) for p in ecken[0]], box_uv(ecken[0], k, du, dv), mat, tuple(P[0] - P[1]))
        t.flaeche([tuple(p) for p in ecken[-1]], box_uv(ecken[-1], k, du, dv), mat, tuple(P[-1] - P[-2]))


def leer(name, ort):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_size = 0.05
    ob.matrix_world = Matrix.Translation(B(ort))
    bpy.context.scene.collection.objects.link(ob)
    return ob


def anhaengen(kind, eltern):
    welt = kind.matrix_world.copy()
    kind.parent = eltern
    kind.matrix_parent_inverse = eltern.matrix_world.inverted()
    kind.matrix_world = welt


ACHSE_X = Matrix.Rotation(-math.pi / 2, 4, 'Z')     # lokale y-Achse -> Spiel-x (fuer dreh)


def verschoben(x, y, z):
    return Matrix.Translation((x, y, z))


def drehen(v, achse, winkel):
    return Matrix.Rotation(winkel, 3, Vector(achse).normalized()) @ Vector(v)


# =============================================================================
# Kinematik (das Spiel wird dieselbe Rechnung aus den Knoten des Modells machen)
# =============================================================================

PIVOT = Vector((0.0, KRANZ_Y1, TURM_Z))


def kurbel(phase):
    """Kurbelzapfen (y, z), Schieberzapfen z und Pleuelwinkel fuer die Phase 0..1 seit dem
    Schuss (0 und 1 = vorderer Totpunkt = Ruhelage). +x-Drehung im Spiel senkt den Winkel."""
    w = W_VORN - 2 * math.pi * phase
    py = KURBEL_Y + KURBEL_R * math.sin(w)
    pz = KURBEL_Z + KURBEL_R * math.cos(w)
    sz = pz - math.sqrt(PLEUEL_L ** 2 - (ZAPFEN_Y - py) ** 2)
    return py, pz, sz, math.atan2(ZAPFEN_Y - py, sz - pz)


def sehne_z(phase):
    """z der Sehnenmitte: nach dem Schuss vorn an der Klaue, bis PHASE_HINTEN von ihr in
    die Kerbe geschoben, danach (und in der Ruhelage) in der Kerbe."""
    if phase <= 0.0 or phase >= PHASE_HINTEN:
        return KERBE
    _, _, sz, _ = kurbel(phase)
    return min(SPITZE[1], sz + KLAUE_ABST - KLAUE_DICKE / 2 - SEHNE_R)


def arm_spitze(seite, zug_anteil):
    """Armspitze (x, z) fuer den Zuganteil 0 (entspannt) .. 1 (gespannt)."""
    return _spitze_bei(ARM_FEDERWEG * zug_anteil, seite)


# =============================================================================
# Bauteile am Wagen (fest)
# =============================================================================

def rad_bauen(name, x, z):
    t = Teil()
    hb = RAD_B / 2
    ri = RAD_R - 0.045
    with trafo(t, verschoben(x, RAD_R, z) @ ACHSE_X):
        dreh(t, [(ri, -hb), (RAD_R, -hb), (RAD_R, hb), (ri, hb)], 'eisenband', seg=16, v_fit=True, u_rep=9)
        dreh(t, [(ri, -hb + 0.012), (ri, -hb)], 'eisen', seg=16)
        dreh(t, [(ri, hb), (ri, hb - 0.012)], 'eisen', seg=16)
        scheibe(t, (0, hb - 0.012, 0), ri, (0, 1, 0), 'rad')
        scheibe(t, (0, -hb + 0.012, 0), ri, (0, -1, 0), 'rad')
        dreh(t, [(0.0, -hb - 0.035), (0.045, -hb - 0.035), (0.065, -hb + 0.012)], 'eisen', seg=8)
        dreh(t, [(0.065, hb - 0.012), (0.045, hb + 0.035), (0.0, hb + 0.035)], 'eisen', seg=8)
    return t.objekt(name, Matrix.Translation(B((x, RAD_R, z))))


def rumpf_bauen():
    t = Teil()
    # Rahmen: zwei Laengsholme, Querbalken, Deck hinten
    hm = (HOLM_Y0 + HOLM_Y1) / 2
    hh = HOLM_Y1 - HOLM_Y0
    for s in (-1, 1):
        balken(t, (s * HOLM_X, hm, RAHMEN_Z0), (s * HOLM_X, hm, RAHMEN_Z1), HOLM_B, hh, 'holz_glatt')
    for z in (RAHMEN_Z1 - 0.05, 0.60, TS_Z, -0.22, RAHMEN_Z0 + 0.05):
        balken(t, (-HOLM_X + HOLM_B / 2, hm, z), (HOLM_X - HOLM_B / 2, hm, z), 0.12, hh - 0.01, 'holz_glatt')
    kasten(t, (0, (HOLM_Y1 + DECK_Y) / 2, (RAHMEN_Z0 + DECK_Z1) / 2),
           (2 * HOLM_X + HOLM_B, DECK_Y - HOLM_Y1, DECK_Z1 - RAHMEN_Z0), 'holz', faser=0)
    # Achsen mit Achsstoecken
    for z in (ACHSE_V, ACHSE_H):
        zyl(t, (-SPUR - 0.02, RAD_R, z), (SPUR + 0.02, RAD_R, z), 0.03, 'eisen', seg=8)
        for s in (-1, 1):
            kasten(t, (s * HOLM_X, (RAD_R - 0.045 + HOLM_Y0) / 2, z), (HOLM_B + 0.02, HOLM_Y0 - RAD_R + 0.045, 0.16),
                   'holz_glatt', faser=2)
    # Turmsockel: runde Grundplatte auf den Holmen, darauf der eiserne Drehkranz
    with trafo(t, verschoben(0, 0, TURM_Z)):
        dreh(t, [(SOCKEL_R, HOLM_Y1), (SOCKEL_R, SOCKEL_Y1), (0.0, SOCKEL_Y1)], 'holz', seg=20)
        dreh(t, [(SOCKEL_R + 0.006, HOLM_Y1), (SOCKEL_R + 0.006, SOCKEL_Y1)], 'eisenband', seg=20, v_fit=True, u_rep=14)
        dreh(t, [(KRANZ_R, SOCKEL_Y1), (KRANZ_R, KRANZ_Y1), (TROMMEL_R - 0.03, KRANZ_Y1)], 'eisen', seg=20)
        for i in range(10):         # Nieten im Kranz
            w = 2 * math.pi * (i + 0.5) / 10
            p = (math.cos(w) * (KRANZ_R - 0.018), KRANZ_Y1, math.sin(w) * (KRANZ_R - 0.018))
            zyl(t, p, (p[0], p[1] + 0.008, p[2]), 0.011, 'eisen', seg=6)
    # Winkelgetriebe hinter dem Turm, Welle der Turmscheibe, Lagerbock, Wellentunnel zum Turm
    kasten(t, (0.0, (HOLM_Y1 + TS_Y - 0.05) / 2, TS_Z), (0.12, TS_Y - 0.05 - HOLM_Y1, 0.13), 'holz_glatt', faser=1)
    kasten(t, (0.0, TS_Y, TS_Z), (0.14, 0.10, 0.11), 'eisen')
    kasten(t, (0.0, TS_Y + 0.054, TS_Z), (0.10, 0.012, 0.08), 'eisenband', faser=0, v_fit=True)
    kasten(t, (0.245, (HOLM_Y1 + TS_Y) / 2 + 0.01, TS_Z), (0.04, TS_Y - HOLM_Y1 + 0.03, 0.08), 'holz_glatt', faser=1)
    zyl(t, (0.07, TS_Y, TS_Z), (0.27, TS_Y, TS_Z), 0.016, 'eisen', seg=8)
    zyl(t, (0.265, TS_Y, TS_Z), (0.285, TS_Y, TS_Z), 0.03, 'eisen', seg=8)
    kasten(t, (0.0, HOLM_Y1 - 0.03, (TS_Z + TURM_Z) / 2), (0.06, 0.05, TURM_Z - TS_Z), 'eisen')
    # Dampfkessel: stehend, Messingreifen, Kuppel, Schornstein mit Krone
    with trafo(t, verschoben(KESSEL_X, 0, KESSEL_Z)):
        r = KESSEL_R
        dreh(t, [(r + 0.02, DECK_Y), (r + 0.02, DECK_Y + 0.05), (r, DECK_Y + 0.05)], 'eisen', seg=14)
        dreh(t, [(r, DECK_Y + 0.05), (r, KESSEL_Y1)], 'kessel', seg=14, u_rep=3)
        dreh(t, [(r, KESSEL_Y1), (r * 0.93, KESSEL_Y1 + 0.05), (r * 0.72, KESSEL_Y1 + 0.095),
                 (r * 0.40, KESSEL_Y1 + 0.12), (SCHLOT_R + 0.02, KESSEL_Y1 + 0.125)], 'kessel', seg=14, u_rep=3)
        for y in (DECK_Y + 0.13, KESSEL_Y1 - 0.05):
            dreh(t, [(r, y - 0.03), (r + 0.014, y - 0.024), (r + 0.014, y + 0.024), (r, y + 0.03)], 'messing', seg=14)
        schornstein(t, KESSEL_Y1 + 0.115, SCHLOT_Y1, SCHLOT_R)
        zyl(t, (-0.11, KESSEL_Y1 + 0.06, 0.08), (-0.11, KESSEL_Y1 + 0.17, 0.08), 0.028, 'messing', seg=6)
        zyl(t, (-0.11, KESSEL_Y1 + 0.17, 0.08), (-0.11, KESSEL_Y1 + 0.21, 0.08), 0.042, 'messing', seg=6, r2=0.012)
        with trafo(t, Matrix.Rotation(math.radians(35), 4, 'Y')):
            kasten(t, (0, DECK_Y + 0.17, -r - 0.012), (0.18, 0.17, 0.05), 'eisen')
            t.flaeche([(-0.055, DECK_Y + 0.12, -r - 0.039), (0.055, DECK_Y + 0.12, -r - 0.039),
                       (0.055, DECK_Y + 0.16, -r - 0.039), (-0.055, DECK_Y + 0.16, -r - 0.039)],
                      [(0, 0), (1, 0), (1, 1), (0, 1)], 'glut', (0, 0, -1))
    # Lagerbock der Schwungradwelle, Zylinder auf seinem Sockel, Dampfrohr (faellt hinten am
    # Zylinder herab, ausserhalb des Schwenkkreises der Wurfarme)
    kasten(t, (0.255, (DECK_Y + SCHEIBE_Y) / 2 + 0.02, SCHEIBE_Z), (0.07, SCHEIBE_Y - DECK_Y + 0.04, 0.14), 'holz_glatt',
           faser=1)
    kasten(t, (0.255, SCHEIBE_Y + 0.045, SCHEIBE_Z), (0.08, 0.02, 0.15), 'eisen')
    zx = 0.40
    kasten(t, (zx - 0.02, (HOLM_Y1 + SCHEIBE_Y - 0.06) / 2, -0.28), (0.10, SCHEIBE_Y - 0.06 - HOLM_Y1, 0.20), 'holz_glatt',
           faser=1)
    zyl(t, (zx, SCHEIBE_Y, -0.40), (zx, SCHEIBE_Y, -0.16), 0.062, 'messing', seg=10)
    for z in (-0.40, -0.16):
        zyl(t, (zx, SCHEIBE_Y, z - 0.012), (zx, SCHEIBE_Y, z + 0.012), 0.072, 'eisen', seg=10)
    rohr = [(KESSEL_X + 0.11, KESSEL_Y1 + 0.06, KESSEL_Z + 0.11), (KESSEL_X + 0.11, 1.16, KESSEL_Z + 0.11),
            (zx, 1.16, -0.52), (zx, 1.16, -0.45), (zx, SCHEIBE_Y + 0.05, -0.45), (zx, SCHEIBE_Y + 0.05, -0.41)]
    for a, c in zip(rohr, rohr[1:]):
        zyl(t, a, c, 0.02, 'messing', seg=6)
    # Gelenkbeschlaege der Stuetzbeine und des Sporns
    for s in (-1, 1):
        kasten(t, (s * (HOLM_X + HOLM_B / 2 + 0.02), BEIN_GELENK[1], BEIN_GELENK[2]), (0.05, 0.10, 0.10), 'eisen')
    kasten(t, (0, SPORN_GELENK[1], RAHMEN_Z0 - 0.01), (0.16, 0.10, 0.05), 'eisen')
    # Fahnenstange
    zyl(t, (-HOLM_X, DECK_Y, RAHMEN_Z0 + 0.06), (-HOLM_X, 1.60, RAHMEN_Z0 + 0.06), 0.016, 'holz_glatt', seg=6)
    return t.objekt('Body')


def riemen_weg(versatz=0.0):
    """Geschlossener Weg (z, y) um Turmscheibe und Riemenscheibe, um `versatz` neben der
    Riemenmitte."""
    r1 = SCHEIBE_R + RIEMEN_D / 2 + versatz
    r2 = TS_R + RIEMEN_D / 2 + versatz
    c1 = Vector((SCHEIBE_Z, SCHEIBE_Y))
    c2 = Vector((TS_Z, TS_Y))
    d = (c2 - c1).length
    phi = math.atan2(c2.y - c1.y, c2.x - c1.x)
    g = math.acos((r1 - r2) / d)
    pts = []
    n2, n1 = 10, 12
    for i in range(n2 + 1):                      # um die Turmscheibe, Winkel faellt
        w = phi + g - 2 * g * i / n2
        pts.append(c2 + Vector((math.cos(w), math.sin(w))) * r2)
    for i in range(n1 + 1):                      # um die Riemenscheibe
        w = phi - g - (2 * math.pi - 2 * g) * i / n1
        pts.append(c1 + Vector((math.cos(w), math.sin(w))) * r1)
    return pts


def riemen_bauen():
    t = Teil()
    mitte = riemen_weg()
    aussen = riemen_weg(RIEMEN_D / 2)
    innen = riemen_weg(-RIEMEN_D / 2)
    n = len(mitte)
    laenge = sum((mitte[(i + 1) % n] - mitte[i]).length for i in range(n))
    kacheln = max(1, round(laenge / kachel('riemen')))
    x0, x1 = RIEMEN_X0 + 0.005, RIEMEN_X1 - 0.005
    s = 0.0
    for i in range(n):
        j = (i + 1) % n
        l = (mitte[j] - mitte[i]).length
        if l < 1e-6:
            continue
        v0, v1 = s / laenge * kacheln, (s + l) / laenge * kacheln
        tang = (mitte[j] - mitte[i]).normalized()
        raus = (0.0, tang.x, -tang.y)
        rein = (0.0, -tang.x, tang.y)
        for weg, richtung in ((aussen, raus), (innen, rein)):
            a, c = weg[i], weg[j]
            t.flaeche([(x0, a.y, a.x), (x1, a.y, a.x), (x1, c.y, c.x), (x0, c.y, c.x)],
                      [(0, v0), (1, v0), (1, v1), (0, v1)], 'riemen', richtung)
        for x, nx in ((x0, -1), (x1, 1)):
            t.flaeche([(x, aussen[i].y, aussen[i].x), (x, aussen[j].y, aussen[j].x),
                       (x, innen[j].y, innen[j].x), (x, innen[i].y, innen[i].x)],
                      [(0.0, v0), (0.0, v1), (0.07, v1), (0.07, v0)], 'riemen', (nx, 0, 0))
        s += l
    je_umdrehung = 2 * math.pi * (TS_R + RIEMEN_D / 2) / laenge * kacheln
    log('  Riemen: Laenge %.3f m, %d Kacheln, v je Umdrehung der Turmscheibe %.4f' % (laenge, kacheln, je_umdrehung))
    return t.objekt('Belt', scharf=50), je_umdrehung


def scheibe_bauen(name, r, y, z):
    t = Teil()
    xm = (RIEMEN_X0 + RIEMEN_X1) / 2
    hb = (RIEMEN_X1 - RIEMEN_X0) / 2
    with trafo(t, verschoben(xm, y, z) @ ACHSE_X):
        dreh(t, [(0.0, -hb), (r + 0.012, -hb), (r + 0.012, -hb + 0.008), (r, -hb + 0.008),
                 (r, hb - 0.008), (r + 0.012, hb - 0.008), (r + 0.012, hb), (0.0, hb)],
             'eisen', seg=12)
    for i in range(3):          # helle Marken, daran sieht man sie drehen
        w = i * 2 * math.pi / 3
        d = Vector((0, math.sin(w), math.cos(w)))
        c = Vector((RIEMEN_X1 + 0.002, y, z))
        balken(t, c + d * 0.02, c + d * (r + 0.008), 0.03, 0.006, 'messing', oben=(1, 0, 0))
    return t.objekt(name, Matrix.Translation(B((0.0, y, z))))


def schwungrad_bauen():
    t = Teil()
    xm = (SCHWUNG_X0 + SCHWUNG_X1) / 2
    hb = (SCHWUNG_X1 - SCHWUNG_X0) / 2
    ri = SCHWUNG_R - 0.05
    with trafo(t, verschoben(xm, SCHEIBE_Y, SCHEIBE_Z) @ ACHSE_X):
        dreh(t, [(ri, -hb), (SCHWUNG_R, -hb), (SCHWUNG_R, hb), (ri, hb), (ri, -hb)], 'eisen', seg=16)
        dreh(t, [(0.0, -hb - 0.01), (0.05, -hb - 0.01), (0.05, hb + 0.01), (0.0, hb + 0.01)], 'messing', seg=8)
    c = Vector((xm, SCHEIBE_Y, SCHEIBE_Z))
    for i in range(4):
        w = i * math.pi / 2
        d = Vector((0, math.sin(w), math.cos(w)))
        balken(t, c + d * 0.04, c + d * (ri + 0.005), 0.04, 0.035, 'eisen', oben=(1, 0, 0))
    zyl(t, (RIEMEN_X0 - 0.01, SCHEIBE_Y, SCHEIBE_Z), (SCHWUNG_X1 + 0.02, SCHEIBE_Y, SCHEIBE_Z), 0.022, 'eisen', seg=6)
    zyl(t, (SCHWUNG_X1, SCHEIBE_Y, SCHEIBE_Z + KOLBEN_HUB), (SCHWUNG_X1 + 0.05, SCHEIBE_Y, SCHEIBE_Z + KOLBEN_HUB), 0.02,
        'messing', seg=6)
    return t.objekt('Flywheel', Matrix.Translation(B((0.0, SCHEIBE_Y, SCHEIBE_Z))))


def kolben_bauen():
    t = Teil()
    x = SCHWUNG_X1 + 0.03
    z0 = SCHEIBE_Z + KOLBEN_HUB
    kasten(t, (x, SCHEIBE_Y, z0), (0.04, 0.07, 0.06), 'eisen')
    zyl(t, (x, SCHEIBE_Y, z0), (x, SCHEIBE_Y, -0.30), 0.016, 'eisen', seg=6)
    return t.objekt('Piston', Matrix.Translation(B((0.0, SCHEIBE_Y, z0))))


def anker_bauen(name, gelenk, ziel, laenge, eingeklappt, sporn=False):
    g = Vector(gelenk)
    b = Vector(ziel).normalized()
    achse = Vector(eingeklappt).normalized().cross(b).normalized()
    a = drehen(b, achse, -ANKER_SCHWENK)
    t = Teil()
    ende = g + a * laenge
    seitlich = achse
    if sporn:
        balken(t, g, ende - a * 0.10, 0.07, 0.07, 'holz_glatt', oben=tuple(seitlich))
        quer = seitlich
        hoch = a.cross(quer).normalized()
        p0 = ende - a * 0.20
        umriss = [p0 - quer * 0.10, p0 + quer * 0.10, ende - a * 0.05 + quer * 0.10, ende + a * 0.06,
                  ende - a * 0.05 - quer * 0.10]
        versatz_blatt = hoch * 0.045
        auszug(t, [tuple(p + versatz_blatt) for p in umriss], tuple(hoch * 0.022), 'eisen')
        balken(t, g + a * 0.10, g + a * 0.16, 0.085, 0.085, 'eisen', oben=tuple(seitlich))
    else:
        balken(t, g, ende - a * 0.12, 0.05, 0.06, 'holz_glatt', oben=tuple(seitlich))
        m, l = rahmen(ende - a * 0.14, ende + a * 0.04)
        with trafo(t, m):
            zyl(t, (0, 0, 0), (0, 0, 0.07), 0.04, 'eisen', seg=6)
            zyl(t, (0, 0, 0.07), (0, 0, l), 0.04, 'eisen', seg=6, r2=0.0, deckel='unten')
        balken(t, g + a * 0.22, g + a * 0.27, 0.062, 0.072, 'eisen', oben=tuple(seitlich))
    zyl(t, g - seitlich * 0.045, g + seitlich * 0.045, 0.03, 'eisen', seg=8)
    y = a.cross(achse).normalized()
    z = achse.cross(y)
    return t.objekt(name, B_matrix(achse, y, z, g))


def fahne_bauen():
    t = Teil()
    x, z = -HOLM_X, RAHMEN_Z0 + 0.06
    y1 = 1.58
    pts = [(x, y1 - 0.24, z - 0.018), (x, y1 - 0.24, z - 0.40), (x, y1, z - 0.40), (x, y1, z - 0.018)]
    t.flaeche(pts, [(0, 0), (1, 0), (1, 1), (0, 1)], 'flag')
    return t.objekt('Flag', scharf=180)


# =============================================================================
# Bauteile auf dem Turm (in der Ruhelage gebaut: Turm geradeaus, Schieber vorn)
# =============================================================================

def turmkoerper_bauen():
    t = Teil()
    # Drehtrommel auf dem Kranz
    with trafo(t, verschoben(0, 0, TURM_Z)):
        dreh(t, [(0.0, TROMMEL_Y0), (TROMMEL_R, TROMMEL_Y0), (TROMMEL_R, 0.60), (0.0, 0.60)], 'holz', seg=18)
        dreh(t, [(TROMMEL_R + 0.006, TROMMEL_Y0), (TROMMEL_R + 0.006, TROMMEL_Y0 + 0.035)], 'eisenband', seg=18,
             v_fit=True, u_rep=9)
    # Wangen links und rechts, oben mit Eisenkante; ein Lagerklotz traegt den Schaft
    wy0, wy1 = TROMMEL_Y0, WANGE_Y1
    for s in (-1, 1):
        xm = s * (WANGE_X0 + WANGE_X1) / 2
        kasten(t, (xm, (wy0 + wy1) / 2, (WANGE_Z0 + WANGE_Z1) / 2), (WANGE_X1 - WANGE_X0, wy1 - wy0, WANGE_Z1 - WANGE_Z0),
               'holz', faser=1)
        kasten(t, (xm, wy1 + 0.006, (WANGE_Z0 + WANGE_Z1) / 2), (WANGE_X1 - WANGE_X0, 0.012,
               WANGE_Z1 - WANGE_Z0 + 0.012), 'eisen')     # aussen buendig: dort dreht die Kurbelscheibe
        for z in (WANGE_Z0 + 0.012, WANGE_Z1 - 0.012):
            kasten(t, (s * (WANGE_X1 + 0.004), (wy0 + wy1) / 2, z), (0.008, wy1 - wy0, 0.024), 'eisenband', faser=1)
    kasten(t, (0, (0.60 + SCHAFT_Y0) / 2, TURM_Z), (2 * WANGE_X0, SCHAFT_Y0 - 0.60, 0.30), 'holz_glatt', faser=2)
    # rechts: Lagerdeckel der Kurbelwelle (links sitzt die Kurbelscheibe)
    zyl(t, (-WANGE_X1 - 0.012, KURBEL_Y, KURBEL_Z), (-WANGE_X1, KURBEL_Y, KURBEL_Z), 0.06, 'eisen', seg=10)
    zyl(t, (-WANGE_X1 - 0.024, KURBEL_Y, KURBEL_Z), (-WANGE_X1 - 0.012, KURBEL_Y, KURBEL_Z), 0.03, 'eisen', seg=6)
    # Schaft: dicker Balken mit Eisenbaendern, Rinne oben, Schlitz links fuer den Schieberzapfen
    sm = (SCHAFT_Y0 + SCHAFT_Y1) / 2
    sh = SCHAFT_Y1 - SCHAFT_Y0
    balken(t, (0, sm, SCHAFT_Z0), (0, sm, SCHAFT_Z1), SCHAFT_B, sh, 'holz_glatt')
    kasten(t, (0, sm, SCHAFT_Z0 + 0.016), (SCHAFT_B + 0.016, sh + 0.016, 0.03), 'eisenband', faser=2, v_fit=True)
    kasten(t, (0, sm, 0.86), (SCHAFT_B + 0.016, sh + 0.016, 0.06), 'eisenband', faser=2, v_fit=True)
    kasten(t, (0, SCHAFT_Y1 + 0.003, (KERBE + SCHAFT_Z1) / 2), (0.085, 0.008, SCHAFT_Z1 - KERBE), 'dunkel')
    s0, s1 = ZAPFEN_HINTEN - 0.035, ZAPFEN_VORN + 0.035
    kasten(t, (SCHAFT_B / 2 + 0.002, ZAPFEN_Y, (s0 + s1) / 2), (0.006, 0.036, s1 - s0), 'dunkel')
    for z in (s0 - 0.012, s1 + 0.012):          # Beschlaege an den Schlitzenden
        kasten(t, (SCHAFT_B / 2 + 0.004, ZAPFEN_Y, z), (0.008, 0.07, 0.02), 'eisen')
    # Bogenklammer vorn (haelt die Wurfarme)
    for s in (-1, 1):
        kasten(t, (s * 0.105, SEHNE_Y - 0.01, WURZEL[1] + 0.005), (0.13, 0.20, 0.13), 'eisen')
        kasten(t, (s * 0.105, SEHNE_Y - 0.01, WURZEL[1] + 0.074), (0.14, 0.09, 0.02), 'eisenband', faser=1, v_fit=True)
    # Abzugsbock hinter der Sehne mit Auflage fuer das Magazin, Wangen vorn
    kasten(t, (0, SCHAFT_Y1 + 0.04, KERBE - 0.085), (0.09, 0.08, 0.07), 'eisen')
    kasten(t, (0, MAG_Y0 - 0.008, KERBE - 0.02), (0.10, 0.016, 0.20), 'eisen')
    for s in (-1, 1):
        kasten(t, (s * 0.06, (SCHAFT_Y1 + MAG_Y0) / 2, 0.875), (0.05, MAG_Y0 - SCHAFT_Y1, 0.09), 'eisen')
    return t.objekt('TurretBody', Matrix.Translation(B(PIVOT)))


def kurbel_bauen():
    """Kurbelscheibe aussen in der linken Wange, Zapfen auf der Seite, die in der Ruhelage
    vom Schieber weg zeigt (vorderer Totpunkt)."""
    t = Teil()
    py, pz, _, _ = kurbel(0.0)
    x0, x1 = KURBEL_X0, KURBEL_X0 + 0.016
    xm, hb = (x0 + x1) / 2, (x1 - x0) / 2
    with trafo(t, verschoben(xm, KURBEL_Y, KURBEL_Z) @ ACHSE_X):
        dreh(t, [(0.0, -hb), (KURBELSCHEIBE_R, -hb), (KURBELSCHEIBE_R, hb), (0.0, hb)], 'eisen', seg=20)
        dreh(t, [(KURBELSCHEIBE_R + 0.005, -hb), (KURBELSCHEIBE_R + 0.005, hb)], 'eisenband', seg=20, v_fit=True,
             u_rep=10)
        dreh(t, [(0.05, hb), (0.04, hb + 0.012), (0.0, hb + 0.012)], 'messing', seg=10)
    c = Vector((x1 + 0.002, KURBEL_Y, KURBEL_Z))
    w0 = math.atan2(py - KURBEL_Y, pz - KURBEL_Z)
    for i in range(1, 4):           # Messingmarken, daran sieht man sie drehen
        w = w0 + i * math.pi / 2
        d = Vector((0, math.sin(w), math.cos(w)))
        balken(t, c + d * 0.055, c + d * (KURBELSCHEIBE_R - 0.012), 0.025, 0.006, 'messing', oben=(1, 0, 0))
    zyl(t, (x1, py, pz), (x1 + 0.012, py, pz), 0.04, 'eisen', seg=10)
    zyl(t, (x1, py, pz), (PLEUEL_X + 0.03, py, pz), 0.02, 'messing', seg=8)
    return t.objekt('Crank', Matrix.Translation(B((0.0, KURBEL_Y, KURBEL_Z))))


def pleuel_bauen():
    t = Teil()
    py, pz, sz, _ = kurbel(0.0)
    a = Vector((PLEUEL_X, py, pz))
    c = Vector((PLEUEL_X, ZAPFEN_Y, sz))
    balken(t, a, c, 0.05, 0.026, 'eisen', oben=(1, 0, 0))
    for p in (a, c):
        zyl(t, p - Vector((0.017, 0, 0)), p + Vector((0.017, 0, 0)), AUGE_R, 'eisen', seg=10)
    return t.objekt('Rod', Matrix.Translation(B((0.0, py, pz))))


def schieber_bauen():
    """Spannschieber: laeuft im Schaft (unsichtbar); sichtbar sind der Zapfen mit Gleitplatte
    im linken Schlitz und vorn die Klaue, zwei Finger beidseits der Bolzenrinne."""
    t = Teil()
    z = ZAPFEN_VORN
    kasten(t, (SCHAFT_B / 2 + 0.007, ZAPFEN_Y, z), (0.012, 0.06, 0.09), 'eisen')
    zyl(t, (SCHAFT_B / 2 - 0.01, ZAPFEN_Y, z), (PLEUEL_X + 0.03, ZAPFEN_Y, z), 0.02, 'eisen', seg=8)
    zyl(t, (PLEUEL_X + 0.03, ZAPFEN_Y, z), (PLEUEL_X + 0.04, ZAPFEN_Y, z), 0.03, 'messing', seg=8)
    k = KLAUE_RUHE
    y0, y1 = SCHAFT_Y1 - 0.01, 0.915
    for s in (-1, 1):
        kasten(t, (s * 0.033, (y0 + y1) / 2, k), (0.016, y1 - y0, KLAUE_DICKE), 'eisen')
        kasten(t, (s * 0.033, y1 + 0.004, k), (0.022, 0.008, KLAUE_DICKE + 0.006), 'messing')
    kasten(t, (0, SCHAFT_Y1 + 0.006, k), (0.082, 0.01, KLAUE_DICKE), 'messing')
    return t.objekt('Slider', Matrix.Translation(B((0.0, ZAPFEN_Y, z))))


def wurfarm_bauen(seite):
    t = Teil()
    wurzel = Vector((seite * WURZEL[0], SEHNE_Y - 0.01, WURZEL[1]))
    spitze = Vector((seite * SPITZE[0], SEHNE_Y - 0.01, SPITZE[1]))
    quer = Vector((0, 1, 0)).cross((spitze - wurzel).normalized()) * seite
    if quer.z < 0:
        quer = -quer
    with trafo(t, verschoben(*wurzel) @ Matrix.Rotation(seite * ARM_FEDERWEG, 4, 'Y') @ verschoben(*(-wurzel))):
        n = 7
        pfad, schnitte = [], []
        for i in range(n + 1):
            f = i / n
            pfad.append(wurzel + (spitze - wurzel) * f + quer * (0.055 * math.sin(math.pi * f)))
            schnitte.append((ARM_D0 - (ARM_D0 - ARM_D1) * f, ARM_H0 - (ARM_H0 - ARM_H1) * f))
        zug(t, pfad, schnitte, 'holz_glatt')
        for f in (0.22, 0.48, 0.74):
            i = f * n
            a = pfad[int(i)].lerp(pfad[int(i) + 1], i - int(i))
            b, h = ARM_D0 - (ARM_D0 - ARM_D1) * f + 0.016, ARM_H0 - (ARM_H0 - ARM_H1) * f + 0.016
            richtung = (pfad[int(i) + 1] - pfad[int(i)]).normalized()
            balken(t, a - richtung * 0.03, a + richtung * 0.03, b, h, 'eisenband', faser=2, v_fit=True)
        richtung = (pfad[-1] - pfad[-2]).normalized()
        balken(t, pfad[-1] - richtung * 0.05, pfad[-1] + richtung * 0.035, ARM_D1 + 0.02, ARM_H1 + 0.02, 'eisen')
    return t.objekt('Limb_L' if seite > 0 else 'Limb_R', Matrix.Translation(B(wurzel)))


def sehne_matrix(spitze, kerbe):
    z = kerbe - spitze
    l = z.length
    z.normalize()
    x = Vector((0, 1, 0)).cross(z).normalized()
    return B_matrix(x, z.cross(x), z * l, spitze)


def sehne_bauen(seite, arm):
    """Sehnenhaelfte: Netz 1 m lang entlang lokal +z, die Knotenmatrix richtet und streckt
    es von der Armspitze zur Kerbe."""
    sx, sz = arm_spitze(seite, 1.0)
    spitze = Vector((sx, SEHNE_Y, sz))
    t = Teil()
    k = kachel('sehne')
    r = SEHNE_R
    ecken = [(-r, -r), (r, -r), (r, r), (-r, r)]
    for q in range(4):
        (x0, y0), (x1, y1) = ecken[q], ecken[(q + 1) % 4]
        t.flaeche([(x0, y0, 0), (x1, y1, 0), (x1, y1, 1), (x0, y0, 1)],
                  [(q * 0.25, 0), (q * 0.25 + 0.25, 0), (q * 0.25 + 0.25, 1 / k), (q * 0.25, 1 / k)],
                  'sehne', ((x0 + x1), (y0 + y1), 0))
    ob = t.objekt('String_L' if seite > 0 else 'String_R')
    ob.matrix_world = sehne_matrix(spitze, Vector((0.0, SEHNE_Y, KERBE)))
    bpy.context.view_layer.update()
    anhaengen(ob, arm)
    return ob


def bolzen_bauen():
    t = Teil()
    z0 = KERBE + 0.005
    l = BOLZEN_L
    y = SEHNE_Y
    r = 0.016
    ecken = [(-r, -r), (r, -r), (r, r), (-r, r)]
    for q in range(4):
        (x0, y0), (x1, y1) = ecken[q], ecken[(q + 1) % 4]
        t.flaeche([(x0, y + y0, z0), (x1, y + y1, z0), (x1, y + y1, z0 + l * 0.86), (x0, y + y0, z0 + l * 0.86)],
                  [(0.2, 0.0), (0.8, 0.0), (0.8, 0.86), (0.2, 0.86)], 'bolzen', (x0 + x1, y0 + y1, 0))
        t.flaeche([(x0 * 1.5, y + y0 * 1.5, z0 + l * 0.86), (x1 * 1.5, y + y1 * 1.5, z0 + l * 0.86), (0, y, z0 + l)],
                  [(0.2, 0.9), (0.8, 0.9), (0.5, 1.0)], 'bolzen', (x0 + x1, y0 + y1, 0.2))
    t.flaeche([(x, y + yy, z0) for x, yy in ecken], [(0.3, 0.02)] * 4, 'bolzen', (0, 0, -1))
    t.flaeche([(x * 1.5, y + yy * 1.5, z0 + l * 0.86) for x, yy in ecken], [(0.5, 0.95)] * 4, 'bolzen', (0, 0, -1))
    return t.objekt('Bolt', Matrix.Translation(B((0.0, y, z0))))


def magazin_bauen():
    t = Teil()
    w = 0.02
    zm = (MAG_Z0 + MAG_Z1) / 2
    ym = (MAG_Y0 + MAG_Y1) / 2
    hy = MAG_Y1 - MAG_Y0
    lz = MAG_Z1 - MAG_Z0
    for z in (MAG_Z0 + w / 2, MAG_Z1 - w / 2):
        kasten(t, (0, ym, z), (2 * MAG_X, hy, w), 'holz', faser=1)
    for s in (-1, 1):
        x = s * (MAG_X - w / 2)
        kasten(t, (x, MAG_Y0 + 0.03, zm), (w, 0.06, lz - 2 * w), 'holz_glatt', faser=2)
        kasten(t, (x, MAG_Y1 - 0.025, zm), (w, 0.05, lz - 2 * w), 'holz_glatt', faser=2)
        kasten(t, (x, ym, zm), (w, hy - 0.11, 0.05), 'holz_glatt', faser=1)
        for z in (MAG_Z0 + 0.012, MAG_Z1 - 0.012):
            kasten(t, (s * MAG_X, ym, z), (0.012, hy + 0.012, 0.036), 'eisen')
    t.flaeche([(-MAG_X + w, MAG_Y0 + 0.004, MAG_Z0 + w), (MAG_X - w, MAG_Y0 + 0.004, MAG_Z0 + w),
               (MAG_X - w, MAG_Y0 + 0.004, MAG_Z1 - w), (-MAG_X + w, MAG_Y0 + 0.004, MAG_Z1 - w)],
              [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (0, 1, 0))
    mag = t.objekt('Magazine', Matrix.Translation(B((0.0, MAG_Y0, MAG_Z1))))
    t = Teil()
    x1 = MAG_X - w - 0.006
    y0, y1 = MAG_Y0 + 0.008, MAG_Y1 - 0.03
    z0, z1 = MAG_Z0 + w + 0.01, MAG_Z1 - w - 0.01
    k = kachel('bolzenstapel')

    def seite(pts, quer, aussen):
        t.flaeche(pts, [(p[quer] / k, (p[2] - z0) / (z1 - z0)) for p in pts], 'bolzenstapel', aussen)
    seite([(-x1, y1, z0), (x1, y1, z0), (x1, y1, z1), (-x1, y1, z1)], 0, (0, 1, 0))
    seite([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], 1, (1, 0, 0))
    seite([(-x1, y0, z0), (-x1, y1, z0), (-x1, y1, z1), (-x1, y0, z1)], 1, (-1, 0, 0))
    for z, n in ((z0, -1), (z1, 1)):
        t.flaeche([(-x1, y0, z), (x1, y0, z), (x1, y1, z), (-x1, y1, z)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel',
                  (0, 0, n))
    stapel = t.objekt('MagazineBolts', Matrix.Translation(B((0.0, y0, zm))))
    anhaengen(stapel, mag)
    return mag, stapel


# =============================================================================
# Zusammenbau, Pruefung, Ausgabe, Vorschau
# =============================================================================

AM_TURM = ('TurretBody', 'Crank', 'Rod', 'Slider', 'Limb_L', 'Limb_R', 'Bolt', 'Magazine')
DREHT = AM_TURM + ('String_L', 'String_R', 'MagazineBolts')
FEST = ('Body', 'Wheel_FL', 'Wheel_FR', 'Wheel_RL', 'Wheel_RR', 'Belt', 'Pulley', 'TowerPulley', 'Flywheel', 'Piston',
        'Anchor_FL', 'Anchor_FR', 'Anchor_Rear', 'Flag')


def bauen():
    teile = {}
    teile['Body'] = rumpf_bauen()
    for name, x, z in (('Wheel_FL', SPUR, ACHSE_V), ('Wheel_FR', -SPUR, ACHSE_V),
                       ('Wheel_RL', SPUR, ACHSE_H), ('Wheel_RR', -SPUR, ACHSE_H)):
        teile[name] = rad_bauen(name, x, z)
    teile['Belt'], je_umdrehung = riemen_bauen()
    teile['Pulley'] = scheibe_bauen('Pulley', SCHEIBE_R, SCHEIBE_Y, SCHEIBE_Z)
    teile['TowerPulley'] = scheibe_bauen('TowerPulley', TS_R, TS_Y, TS_Z)
    teile['Flywheel'] = schwungrad_bauen()
    teile['Piston'] = kolben_bauen()
    gx, gy, gz = BEIN_GELENK
    teile['Anchor_FL'] = anker_bauen('Anchor_FL', (gx, gy, gz), BEIN_ZIEL, BEIN_L, (0, 0.05, -1))
    teile['Anchor_FR'] = anker_bauen('Anchor_FR', (-gx, gy, gz), (-BEIN_ZIEL[0], BEIN_ZIEL[1], BEIN_ZIEL[2]), BEIN_L,
                                     (0, 0.05, -1))
    teile['Anchor_Rear'] = anker_bauen('Anchor_Rear', SPORN_GELENK, SPORN_ZIEL, SPORN_L, (0, 1, 0), sporn=True)
    teile['Flag'] = fahne_bauen()
    teile['Chimney'] = leer('Chimney', (KESSEL_X, SCHLOT_MUENDUNG, KESSEL_Z))
    # Turm
    teile['Turret'] = leer('Turret', tuple(PIVOT))
    teile['TurretBody'] = turmkoerper_bauen()
    teile['Crank'] = kurbel_bauen()
    teile['Rod'] = pleuel_bauen()
    teile['Slider'] = schieber_bauen()
    for seite, kurz in ((1, 'L'), (-1, 'R')):
        arm = wurfarm_bauen(seite)
        teile['Limb_' + kurz] = arm
        teile['String_' + kurz] = sehne_bauen(seite, arm)
    teile['Bolt'] = bolzen_bauen()
    teile['Magazine'], teile['MagazineBolts'] = magazin_bauen()
    bpy.context.view_layer.update()
    for n in AM_TURM:
        anhaengen(teile[n], teile['Turret'])
    bpy.context.view_layer.update()
    return teile, je_umdrehung


class Pose:
    """Stellt die Knoten in Blender so, wie das Spiel es spaeter tun soll (Vorschau, Freigang)."""

    def __init__(self, teile):
        self.t = teile
        self.ruhe = {n: o.matrix_world.copy() for n, o in teile.items()}

    def setzen(self, phase=0.0, anker=0.0, kipp=0.0, fuell=1.0, bolzen=True, strecke=0.0, schwung=0.0, turm=0.0):
        """turm in rad, positiv = nach links (+x); phase 0..1 seit dem Schuss."""
        t, ruhe = self.t, self.ruhe
        T = Matrix.Translation(B(PIVOT)) @ Matrix.Rotation(turm, 4, 'Z') @ Matrix.Translation(-B(PIVOT))
        t['Turret'].matrix_world = T @ ruhe['Turret']
        for n in ('Wheel_FL', 'Wheel_FR', 'Wheel_RL', 'Wheel_RR'):
            t[n].matrix_world = ruhe[n] @ Matrix.Rotation(strecke / RAD_R, 4, 'X')
        py, pz, sz, w = kurbel(phase)
        _, _, _, w0 = kurbel(0.0)
        # Kinder des Turms: matrix_basis = Lage bei geradem Turm (Elterninverse = Turm in Ruhe)
        t['Crank'].matrix_basis = ruhe['Crank'] @ Matrix.Rotation(2 * math.pi * phase, 4, 'X')
        t['Rod'].matrix_basis = Matrix.Translation(B((0.0, py, pz))) @ Matrix.Rotation(-(w - w0), 4, 'X')
        t['Slider'].matrix_basis = Matrix.Translation(B((0.0, ZAPFEN_Y, sz)))
        kz = sehne_z(phase)
        anteil = (SPITZE[1] - kz) / (SPITZE[1] - KERBE)
        for seite, kurz in ((1, 'L'), (-1, 'R')):
            t['Limb_' + kurz].matrix_basis = ruhe['Limb_' + kurz] @ Matrix.Rotation(
                -seite * ARM_FEDERWEG * (1 - anteil), 4, 'Z')
        t['Magazine'].matrix_basis = ruhe['Magazine'] @ Matrix.Rotation(kipp * MAGAZIN_KIPP, 4, 'X')
        t['TowerPulley'].matrix_world = ruhe['TowerPulley'] @ Matrix.Rotation(schwung, 4, 'X')
        t['Pulley'].matrix_world = ruhe['Pulley'] @ Matrix.Rotation(schwung * TS_R / SCHEIBE_R, 4, 'X')
        bpy.context.view_layer.update()
        for seite, kurz in ((1, 'L'), (-1, 'R')):
            sx, sz2 = arm_spitze(seite, anteil)
            t['String_' + kurz].matrix_world = T @ sehne_matrix(Vector((sx, SEHNE_Y, sz2)), Vector((0.0, SEHNE_Y, kz)))
        t['Bolt'].hide_render = not bolzen
        st = t['MagazineBolts']
        st.hide_render = fuell <= 0.01
        st.matrix_world = t['Magazine'].matrix_world @ ruhe['Magazine'].inverted() @ ruhe['MagazineBolts'] \
            @ Matrix.Diagonal((1.0, 1.0, max(fuell, 0.01), 1.0))
        for n in ('Anchor_FL', 'Anchor_FR', 'Anchor_Rear'):
            t[n].matrix_world = ruhe[n] @ Matrix.Rotation(anker * ANKER_SCHWENK, 4, 'X')
        t['Flywheel'].matrix_world = ruhe['Flywheel'] @ Matrix.Rotation(schwung, 4, 'X')
        t['Piston'].matrix_world = ruhe['Piston'] @ Matrix.Translation((0.0, -KOLBEN_HUB * (math.cos(schwung) - 1.0), 0.0))
        bpy.context.view_layer.update()


def _bvh(o, epsilon=0.008):
    m = o.matrix_world
    return BVHTree.FromPolygons([m @ v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons],
                                epsilon=epsilon)


def _auf_dem_kranz(dreht, i, fest, j):
    """Gewollte Auflage: Unterseite von Trommel und Wangen auf dem Drehkranz (Spiel-y = Blender-z)."""
    def hoehen(o, k):
        return [(o.matrix_world @ o.data.vertices[v].co).z for v in o.data.polygons[k].vertices]
    unten = min(hoehen(dreht, i)) <= TROMMEL_Y0 + 0.004
    kranz = max(hoehen(fest, j)) <= KRANZ_Y1 + 0.009
    return unten and kranz


def freigang(p):
    """Prueft ueber den ganzen Schwenkbereich (10-Grad-Schritte, elf Phasen, Stuetzen ein/aus), ob
    ein Turmteil ein festes Teil beruehrt (BVH-Ueberlappung mit 8 mm Zugabe); danach die echten
    Abstaende von Kurbel und Pleuel (abstaende)."""
    treffer = {}
    winkel = list(range(-int(SCHWENK_GRAD), int(SCHWENK_GRAD) + 1, 10))
    for anker in (0.0, 1.0):
        for phase in [i / 10 for i in range(10)] + [0.2, PHASE_HINTEN]:
            for gw in winkel:
                p.setzen(phase=phase, anker=anker, turm=math.radians(gw))
                fest = {n: _bvh(p.t[n]) for n in FEST}
                for d in DREHT:
                    bd = _bvh(p.t[d])
                    for f, bf in fest.items():
                        paare = bd.overlap(bf)
                        if d == 'TurretBody' and f == 'Body':
                            paare = [pr for pr in paare if not _auf_dem_kranz(p.t[d], pr[0], p.t[f], pr[1])]
                        if paare:
                            treffer.setdefault((d, f), set()).add(gw)
    if not treffer:
        log('  Freigang: kein Turmteil beruehrt ein festes Teil (+-%d Grad, elf Phasen, Stuetzen ein/aus)'
            % SCHWENK_GRAD)
    for (d, f), ws in sorted(treffer.items()):
        log('  Freigang: %s beruehrt %s bei %s Grad' % (d, f, sorted(ws)))
    abstaende(p)
    p.setzen()
    return treffer


def _abstand(o, baum):
    """Kleinster Abstand der Ecken von o zur Flaeche hinter `baum` (Meter)."""
    m = o.matrix_world
    best = 1e9
    for v in o.data.vertices:
        treffer = baum.find_nearest(m @ v.co)
        if treffer[0] is not None:
            best = min(best, treffer[3])
    return best


def abstaende(p):
    """Kurbel und Pleuel gegen Turmkoerper und Wagen (Kranz) ueber eine ganze Umdrehung in
    1-%-Schritten: wirklicher kleinster Abstand, nicht nur Beruehrung."""
    for d in ('Rod', 'Crank'):
        for f in ('TurretBody', 'Body'):
            best, bei = 1e9, 0.0
            for i in range(100):
                p.setzen(phase=i / 100)
                a = min(_abstand(p.t[d], _bvh(p.t[f], 0.0)), _abstand(p.t[f], _bvh(p.t[d], 0.0)))
                if a < best:
                    best, bei = a, i / 100
            log('  Abstand %-5s zu %-10s mindestens %.1f mm (Phase %.2f)%s' % (
                d, f, best * 1000, bei, '  ZU NAH' if best < 0.002 else ''))
    tief = min(kurbel(i / 200)[0] for i in range(200)) - AUGE_R
    log('  Pleuelauge unten bei y %.3f (Kranz %.3f, Trommel bis y 0.60 mit Radius %.2f); Scheibe y %.3f..%.3f, '
        'Wange bis %.3f, Sehne ab %.3f' % (tief, KRANZ_Y1, TROMMEL_R, KURBEL_Y - KURBELSCHEIBE_R,
                                         KURBEL_Y + KURBELSCHEIBE_R, WANGE_Y1, SEHNE_Y - SEHNE_R))


def protokoll(teile, je_umdrehung):
    bpy.context.view_layer.update()
    dreiecke = 0
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for name in sorted(teile):
        o = teile[name]
        ort = o.matrix_world.translation
        if o.type != 'MESH':
            log('  Knoten %-14s (leer) Eltern %-7s Ort Spiel (%.3f %.3f %.3f)' % (
                name, o.parent.name if o.parent else '-', ort.x, ort.z, -ort.y))
            continue
        n = sum(len(pl.vertices) - 2 for pl in o.data.polygons)
        dreiecke += n
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3):
                lo[i] = min(lo[i], w[i])
                hi[i] = max(hi[i], w[i])
        log('  Knoten %-14s Eltern %-9s Ort Spiel (%.3f %.3f %.3f) Dreiecke %4d  %s' % (
            name, o.parent.name if o.parent else '-', ort.x, ort.z, -ort.y, n,
            ', '.join(m.name for m in o.data.materials)))
    log('  gesamt %d Dreiecke; %.2f breit (x), %.2f lang (z, %.2f..%.2f), %.2f hoch' % (
        dreiecke, hi.x - lo.x, hi.y - lo.y, -hi.y, -lo.y, hi.z))
    log('  Kurbeltrieb (schiebt): Kurbel y %.3f z %.3f Radius %.3f, Pleuel %.3f, Zapfen vorn z %.4f hinten z %.4f, '
        'Hub %.4f, Klaue %.4f vor dem Zapfen, Kerbe z %.4f, Sehne in der Kerbe bei Phase %.4f' % (
            KURBEL_Y, KURBEL_Z, KURBEL_R, PLEUEL_L, ZAPFEN_VORN, ZAPFEN_HINTEN, HUB, KLAUE_ABST, KERBE, PHASE_HINTEN))
    sx, sz = arm_spitze(1, 1.0)
    log('  Wurfarme: Federweg %.4f rad; Sehne halb entspannt %.4f, gespannt %.4f (Spitze gespannt x %.3f z %.3f)' % (
        ARM_FEDERWEG, SPITZE[0], math.hypot(sx, sz - KERBE), sx, sz))
    log('  Turm: Achse z %.3f, Schwenk +-%d Grad; Riemen v je Turmscheibenumdrehung %.4f' % (
        TURM_Z, SCHWENK_GRAD, je_umdrehung))
    log('  Vertrag: ARM_FEDERWEG %.4f  ANKER_SCHWENK %.3f  MAGAZIN_KIPP %.2f  KOLBEN_HUB %.3f  SCHWENK_GRAD %.0f  '
        'TURMSCHEIBE_UEBERSETZUNG %.2f  RIEMENSCHEIBE_ANTEIL %.4f  RIEMEN_V_JE_UMDREHUNG %.4f  TURM_Z %.3f' % (
            ARM_FEDERWEG, ANKER_SCHWENK, MAGAZIN_KIPP, KOLBEN_HUB, SCHWENK_GRAD, TURMSCHEIBE_UEBERSETZUNG,
            TS_R / SCHEIBE_R, je_umdrehung, TURM_Z))


def ausgeben():
    os.makedirs(ZIEL, exist_ok=True)
    pfad = os.path.join(ZIEL, 'crossbow_flak.glb')
    bpy.ops.export_scene.gltf(filepath=pfad, export_format='GLB', export_yup=True,
                              export_apply=True, export_animations=False,
                              export_image_format='AUTO', export_cameras=False, export_lights=False)
    log('  geschrieben', pfad, os.path.getsize(pfad), 'Bytes')


def vorschau(teile):
    os.makedirs(VORSCHAU, exist_ok=True)
    for alt in os.listdir(VORSCHAU):
        if alt.startswith('blender_') and alt.endswith('.png'):
            os.remove(os.path.join(VORSCHAU, alt))
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'TEXTURE'
    sh.show_cavity = True
    sh.show_shadows = True
    sc.world = bpy.data.worlds.new('welt')
    sc.world.color = (0.30, 0.42, 0.26)
    t = Teil()
    kasten(t, (1.0, 0.72, -1.52), (0.08, 1.44, 0.08), 'tuch_pfahl')       # 1,44-m-Pfahl (Hoehe einer Einheit)
    pfahl = t.objekt('pfahl')
    t = Teil()
    t.flaeche([(-4, 0, -4), (4, 0, -4), (4, 0, 4), (-4, 0, 4)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'boden', (0, 1, 0))
    boden = t.objekt('boden')
    kam = bpy.data.objects.new('Kamera', bpy.data.cameras.new('Kamera'))
    sc.collection.objects.link(kam)
    sc.camera = kam
    kam.data.type = 'ORTHO'
    kam.data.clip_end = 100

    def bild(name, az, el, mitte=(0.0, 0.7, 0.0), breite=3.4, px=(1000, 760)):
        sc.render.resolution_x, sc.render.resolution_y = px
        kam.data.ortho_scale = breite
        a, e = math.radians(az), math.radians(el)
        d = Vector((math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)))     # Spiel
        kam.location = B(Vector(mitte) + d * 12)
        kam.rotation_euler = (-B(d)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(VORSCHAU, 'blender_%s.png' % name)
        bpy.ops.render.render(write_still=True)

    p = Pose(teile)
    p.setzen()
    bild('01_vorn_links', 35, 28)
    bild('02_hinten_links', 145, 28)
    bild('03_hinten_rechts', 215, 28)
    bild('04_seite_links', 90, 4)
    bild('05_oben', 0, 89, breite=3.6)
    bild('06_spiel', 180, 55, breite=3.6)
    bild('07_vorn', 0, 12)
    p.setzen(anker=1.0)
    bild('08_verankert', 35, 28)
    for gw in (60, 100, -100):
        p.setzen(anker=1.0, turm=math.radians(gw))
        bild('09_turm_%+d_spiel' % gw, 180, 55, breite=3.6)
        bild('10_turm_%+d_oben' % gw, 0, 89, breite=3.6)
    p.setzen(anker=1.0, turm=math.radians(100))
    bild('11_turm_+100_vorn_links', 35, 28)
    namen = (('0_ruhe', 0.0), ('1_geschossen', 0.02), ('2_schiebt', 0.22), ('3_in_der_kerbe', PHASE_HINTEN),
             ('4_zurueck', 0.75))
    for name, ph in namen:
        p.setzen(phase=ph, anker=1.0, bolzen=(ph == 0.0 or ph >= 0.9))
        bild('12_mechanik_%s_seite' % name, 90, 6, mitte=(0.0, 0.75, 0.45), breite=1.6, px=(900, 620))
        bild('13_mechanik_%s_oben' % name, 0, 89, mitte=(0.0, 0.8, 0.45), breite=2.2, px=(800, 800))
    p.setzen(anker=1.0, phase=0.22, bolzen=False)
    bild('14_mechanik_schiebt_schraeg', 50, 30, mitte=(0.0, 0.75, 0.45), breite=1.8, px=(900, 700))
    bpy.data.objects.remove(pfahl)
    bpy.data.objects.remove(boden)
    bpy.data.objects.remove(kam)
    p.setzen()


def vorschau_materialien():
    for name, rgb in (('tuch_pfahl', (0.85, 0.80, 0.55)), ('boden', (0.30, 0.42, 0.24))):
        m = bpy.data.materials.new(name)
        m.diffuse_color = (*rgb, 1.0)
        MATERIAL[name] = (None, 1.0, 0, False)


try:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    log('Bolzenwerfer mit Drehturm')
    texturen_bauen()
    teile, je_umdrehung = bauen()
    protokoll(teile, je_umdrehung)
    freigang(Pose(teile))
    ausgeben()
    if VORSCHAU:
        vorschau_materialien()
        vorschau(teile)
        log('  Vorschau nach', VORSCHAU)
    log('fertig')
except Exception:
    log(traceback.format_exc())
_log.close()
