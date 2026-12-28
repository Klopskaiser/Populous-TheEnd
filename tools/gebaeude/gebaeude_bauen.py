"""Baut Gebaeudemodelle aus Code: Formen und Texturen entstehen hier, nichts wird geladen.

Aufruf (Blender im Hintergrund, siehe LIESMICH.md):
    blender --background --factory-startup --python gebaeude_bauen.py -- <was> [<vorschau-ordner>]
    <was> = ramme | turm | ritual | stapel | tanne | laub | bambus | palme | steine |
            gebaeude | baeume | deko | alle
           oder ein Auftrag bzw. Modulname aus modelle/*.py (huette, kaserne, ...)
    Werkbank: ... -- <was> <vorschau-ordner|-> <werkbank-ordner> <modul|->  (werkbank_bauen.sh)

Ausgang:   ../../assets/models/buildings/fireram_workshop.glb, watchtower.glb, ritual_chamber.glb,
           wood_depot.glb
           ../../assets/models/trees/tree.glb, tree_leaf.glb, tree_bamboo.glb, tree_palm.glb
           ../../assets/models/decor/stones.glb (Feldsteine der Bodendeko)
Texturen:  texturen/*.png (zum Ansehen; dieselben Bytes stecken in den GLBs)
Protokoll: bau_protokoll.txt neben diesem Skript (der Store-Starter gibt nichts aus).

Vertrag mit dem Spiel (assets/README.md, Abschnitt Gebaeude):
  - Meter, Ursprung am Boden in der Mitte des Footprints, Eingang nach +Z (glTF).
    In Blender heisst das: Eingang nach -Y, Z oben.
  - Materialien mit dem Praefix "stamm_" tragen das Stammeszeichen: Schildflaeche hell
    bemalt, Zeichen dunkel ausgespart; das Spiel faerbt die helle Farbe in der Stammesfarbe
    (Building.tint_emblem_surfaces). Dasselbe gilt fuer den Anstrich stamm_dach
    (Werkstattfirst) und stamm_bruestung (Farbkleckse am Turm). Zeichen und Anstrich
    sind der Farbmarker, deshalb haben die Modelle kein Netz "Flag" (Nutzervorgabe 2026-12-06).
    Die Maske liegt nur zur Kontrolle als texturen/<name>_maske.png daneben.
"""
import bpy
import bmesh
import sys
import os
import math
import zlib
import json
import struct
import traceback
import numpy as np
from mathutils import Vector, Matrix

HIER = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
WAS = ARGS[0] if ARGS else 'alle'
VORSCHAU = ARGS[1] if len(ARGS) > 1 and ARGS[1] not in ('', '-') else None
# Werkbank (seit 2026-12-09): ein eigener Ausgabeordner, damit mehrere Laeufe nebeneinander
# arbeiten koennen. Texturen, Modelle und Protokoll landen dann dort statt im Projekt;
# geladen wird nur das Modul PLUGIN aus modelle/ (siehe LIESMICH.md "Module").
WERKBANK = ARGS[2] if len(ARGS) > 2 and ARGS[2] not in ('', '-') else None
PLUGIN = ARGS[3] if len(ARGS) > 3 else None
BASIS = WERKBANK or HIER
MODELLE = (os.path.join(WERKBANK, 'modelle') if WERKBANK
           else os.path.normpath(os.path.join(HIER, '..', '..', 'assets', 'models')))
TEX = os.path.join(BASIS, 'texturen')
MODULE = os.path.join(HIER, 'modelle')
os.makedirs(BASIS, exist_ok=True)
# Module holen sich den Baukasten mit "from gebaeude_bauen import *": dasselbe Modul, kein
# zweiter Lauf dieses Skripts.
sys.modules.setdefault('gebaeude_bauen', sys.modules[__name__])

N = 256            # Rechengroesse der Texturen in Pixeln
TEX_PX = 64        # ausgegebene Groesse: etwas feiner als die 32-px-Kacheln der alten Gebaeude
SCHARF_GRAD = 40   # Kanten mit groesserem Knick bleiben hart, alles andere wird weich

_log = open(os.path.join(BASIS, 'bau_protokoll.txt'), 'w', encoding='utf-8')


def log(*teile):
    _log.write(' '.join(str(t) for t in teile) + '\n')
    _log.flush()


# =============================================================================
# Texturen (kachelbar, 256 px, alles aus Rauschen und Voronoi)
# =============================================================================

FY = (np.fft.fftfreq(N) * N)[:, None]     # Wellen je Kachel, Zeilenrichtung (Bild-y)
FX = (np.fft.fftfreq(N) * N)[None, :]
YY, XX = np.mgrid[0:N, 0:N] / N           # Zeile 0 = oberer Bildrand = "oben" im Modell


def farbe(r, g, b):
    return np.array([r, g, b], dtype=float) / 255.0


def rausch(rng, fx, fy=None):
    """Kachelbares Rauschen, Mittel 0, Streuung 1. fx/fy = Grenzfrequenz in Wellen je
    Kachel; fx gross und fy klein gibt senkrechte Streifen."""
    fy = fx if fy is None else fy
    w = rng.standard_normal((N, N))
    m = np.exp(-0.5 * ((FX / fx) ** 2 + (FY / fy) ** 2))
    r = np.real(np.fft.ifft2(np.fft.fft2(w) * m))
    r -= r.mean()
    return r / (r.std() + 1e-9)


def fbm(rng, f0, okt=4, ax=1.0, ay=1.0):
    s = np.zeros((N, N))
    a = 1.0
    for o in range(okt):
        f = f0 * 2 ** o
        s += a * rausch(rng, f * ax, f * ay)
        a *= 0.5
    return s / s.std()


def voronoi(rng, n, sx=1.0, sy=1.0):
    """Kachelbares Voronoi: Abstand zum naechsten und zweitnaechsten Punkt, Zellnummer."""
    p = rng.random((n, 2))
    dx = np.abs(XX[..., None] - p[:, 0])
    dx = np.minimum(dx, 1 - dx) * sx
    dy = np.abs(YY[..., None] - p[:, 1])
    dy = np.minimum(dy, 1 - dy) * sy
    d = np.sqrt(dx * dx + dy * dy)
    zwei = np.argpartition(d, 1, axis=2)[..., :2]
    d2 = np.take_along_axis(d, zwei, axis=2)
    erst = np.argmin(d2, axis=2)
    f1 = np.min(d2, axis=2)
    f2 = np.max(d2, axis=2)
    zelle = np.take_along_axis(zwei, erst[..., None], axis=2)[..., 0]
    return f1, f2, zelle


def glatt(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mische(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def licht_von_oben(h):
    """Kantenlicht aus einer Hoehenkarte: Oberkanten heller, Unterkanten dunkler."""
    return np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)


def tex_stein(rng):
    """Feldsteinmauer: breite, flache Steine in dunklem Moertel."""
    n = 34
    f1, f2, z = voronoi(rng, n, 1.0, 1.7)
    e = f2 - f1
    pal = np.array([farbe(128, 118, 98), farbe(110, 104, 90), farbe(136, 121, 95),
                    farbe(100, 96, 86), farbe(121, 110, 88), farbe(117, 108, 100)])
    zf = pal[rng.integers(0, len(pal), n)] * (0.85 + 0.3 * rng.random((n, 1)))
    col = zf[z]
    col *= (1 + 0.10 * fbm(rng, 10, 4))[..., None]
    col *= (1 + 0.06 * rausch(rng, 100))[..., None]
    wulst = np.clip(e / 0.05, 0, 1) ** 0.6
    col *= (0.55 + 0.45 * wulst)[..., None]
    col *= (1 + 4.0 * licht_von_oben(wulst))[..., None]
    moertel = farbe(66, 58, 47) * (1 + 0.15 * rausch(rng, 80))[..., None]
    return mische(moertel, col, glatt(0.006, 0.016, e))


def tex_lehm(rng):
    """Lehmputz mit Strohhaecksel."""
    col = np.ones((N, N, 3)) * farbe(164, 132, 90)
    col *= (1 + 0.11 * fbm(rng, 5, 4, ax=1.4, ay=1.0))[..., None]
    col *= (1 + 0.05 * rausch(rng, 110))[..., None]
    halm = rausch(rng, 140, 25)
    col = mische(col, farbe(186, 158, 104), glatt(1.9, 2.6, halm) * 0.8)
    fleck = rausch(rng, 60)
    col = mische(col, farbe(92, 74, 54), glatt(-2.0, -2.6, fleck) * 0.7)
    return col


def tex_bretter(rng, n=5, basis=(92, 64, 42), fugen=True):
    """Senkrechte Bretter mit Maserung, Fugen und Stoessen."""
    k = np.floor(XX * n).astype(int)
    fu = XX * n - k
    col = farbe(*basis) * (0.78 + 0.38 * rng.random((n, 1)))[k]
    col *= (1 + 0.13 * rausch(rng, 70, 4) + 0.05 * rausch(rng, 150, 12))[..., None]
    rand = np.minimum(fu, 1 - fu)
    if fugen:
        col *= (0.72 + 0.28 * glatt(0.0, 0.14, rand))[..., None]
        col = mische(col, farbe(30, 21, 15), glatt(0.045, 0.02, rand))
        stoss = rng.random(n)[k]
        d = np.abs(YY - stoss)
        d = np.minimum(d, 1 - d)
        col = mische(col, farbe(34, 24, 17), glatt(0.009, 0.004, d))
    for _ in range(3):        # Aeste
        cx, cy = rng.random(2)
        dx = np.minimum(np.abs(XX - cx), 1 - np.abs(XX - cx))
        dy = np.minimum(np.abs(YY - cy), 1 - np.abs(YY - cy))
        r = np.sqrt((dx * 3.5) ** 2 + dy ** 2)
        col = mische(col, farbe(52, 34, 22), glatt(0.035, 0.015, r) * 0.85)
    return col


def tex_stroh(rng):
    """Strohdach: lange Halme, vier Lagen je Kachel, unter jeder Lage ein Schatten."""
    col = np.ones((N, N, 3)) * farbe(146, 106, 64)
    col *= (1 + 0.22 * rausch(rng, 75, 3) + 0.08 * rausch(rng, 170, 9))[..., None]
    alt = glatt(-0.3, 1.5, fbm(rng, 3, 3))
    col = mische(col, farbe(104, 94, 80), alt * 0.45)
    lagen = 4
    t = (YY * lagen + 0.035 * rausch(rng, 45, 30)) % 1.0
    col *= (0.56 + 0.44 * glatt(0.0, 0.35, t))[..., None]
    col *= (1 + 0.10 * glatt(0.75, 1.0, t))[..., None]
    return col


def tex_platten(rng):
    """Steinplatten, flach verlegt."""
    n = 11
    f1, f2, z = voronoi(rng, n)
    e = f2 - f1
    zf = farbe(118, 110, 98) * (0.82 + 0.3 * rng.random((n, 1)))
    col = zf[z] * (1 + 0.08 * fbm(rng, 8, 4))[..., None]
    col *= (1 + 0.05 * rausch(rng, 120))[..., None]
    wulst = np.clip(e / 0.03, 0, 1)
    col *= (0.8 + 0.2 * wulst)[..., None]
    return mische(farbe(58, 52, 45), col, glatt(0.006, 0.013, e))


def tex_fels(rng):
    """Rauer Findling mit Flechten und Rissen (Menhire, Altar)."""
    col = np.ones((N, N, 3)) * farbe(112, 106, 94)
    col *= (1 + 0.15 * fbm(rng, 4, 5))[..., None]
    col *= (1 + 0.06 * rausch(rng, 120))[..., None]
    flechte = glatt(1.0, 1.8, rausch(rng, 22))
    col = mische(col, farbe(118, 122, 82), flechte * 0.7)
    f1, f2, _ = voronoi(rng, 9)
    col *= (0.62 + 0.38 * glatt(0.002, 0.008, f2 - f1))[..., None]
    return col


def tex_eisen(rng):
    col = np.ones((N, N, 3)) * farbe(62, 58, 55)
    col *= (1 + 0.10 * fbm(rng, 6, 4))[..., None]
    return mische(col, farbe(112, 62, 36), glatt(0.7, 1.6, rausch(rng, 18)) * 0.8)


def tex_dunkel(rng):
    return np.ones((N, N, 3)) * farbe(24, 17, 12) * (1 + 0.2 * fbm(rng, 6, 3))[..., None]


def tex_glut(rng):
    n = fbm(rng, 5, 4)
    col = mische(farbe(255, 132, 30), farbe(255, 214, 96), glatt(-0.5, 1.2, n))
    return mische(col, farbe(130, 40, 10), glatt(-1.2, -2.0, n))


def tex_fachwerk(rng):
    """Lehmwand zwischen Holz: senkrechter Pfosten am Kachelrand, Schwelle unten, Rahm oben.
    Gedacht fuer v_fit (eine Wandhoehe = eine Kachelhoehe)."""
    col = tex_lehm(rng)
    holz = tex_bretter(rng, n=1, basis=(84, 58, 38), fugen=False)
    d = np.minimum(XX, 1 - XX)
    rand = np.minimum(d, np.minimum(YY, 1 - YY))
    balken = np.maximum(np.maximum(glatt(0.075, 0.06, d), glatt(0.11, 0.095, YY)),
                        glatt(0.89, 0.905, YY))
    col *= (1 - 0.35 * glatt(0.14, 0.08, rand))[..., None]
    return mische(col, holz, balken)


def tex_violett(rng):
    n = fbm(rng, 5, 4)
    return mische(farbe(140, 52, 214), farbe(226, 150, 255), glatt(-0.6, 1.4, n))


# --- Baeume -------------------------------------------------------------------
# Eigene Kacheln statt der alten tx-Kacheln (die trugen bunte Markierungspixel in den
# Ecken, die am Modell als helle Punkte an den Kanten zu sehen waren).

def tex_rinde(rng):
    """Borke: senkrechte Rippen und Risse, dunkelbraun."""
    col = np.ones((N, N, 3)) * farbe(86, 62, 42)
    rippe = rausch(rng, 60, 5)
    col *= (1 + 0.16 * rippe + 0.06 * rausch(rng, 140, 30))[..., None]
    riss = glatt(-1.2, -1.9, rausch(rng, 90, 7))
    col = mische(col, farbe(38, 27, 19), riss * 0.85)
    return mische(col, farbe(104, 98, 70), glatt(1.6, 2.4, rausch(rng, 20)) * 0.4)


def tex_nadeln(rng):
    """Tannenzweige: sechs Astreihen je Kachel, jede oben hell und unten im Schatten der
    naechsten, Rand gezackt; dazu feine senkrechte Nadelstriche (v = 1 - Bildzeile)."""
    v = 1 - YY
    t = (v * 6 + 0.10 * rausch(rng, 48, 4) + 0.04 * rausch(rng, 130, 10)) % 1.0
    col = np.ones((N, N, 3)) * farbe(50, 72, 38)
    col *= (1 + 0.12 * fbm(rng, 4, 3))[..., None]
    col *= (0.50 + 0.50 * glatt(0.0, 0.75, t))[..., None]
    col = mische(col, farbe(98, 120, 62), glatt(0.80, 0.97, t) * 0.45)
    col *= (1 + 0.12 * rausch(rng, 150, 14))[..., None]
    return col


def tex_laub(rng):
    """Laubkrone im Ton der alten Baeume (Nutzervorgabe 2026-12-06: an der Vorlage
    orientieren): warmes Oliv, Blattbueschel getrennt durch geschwungene dunkle Furchen,
    feines Korn, ein paar helle Blattspitzen. Keine weichen runden Lichtflecken mehr,
    die zweite Fassung wirkte verwaschen und zu kuehl."""
    col = np.ones((N, N, 3)) * farbe(90, 96, 38)
    col *= (1 + 0.12 * fbm(rng, 3, 3))[..., None]
    # Furchen: Nullstellen von Rauschen ergeben geschwungene Linien
    grob = np.abs(fbm(rng, 5, 3))
    fein = np.abs(rausch(rng, 11))
    furche = np.maximum(glatt(0.30, 0.02, grob), 0.6 * glatt(0.22, 0.02, fein))
    # Bueschel woelben sich zwischen den Furchen: oben heller, zur Furche hin dunkler
    hoehe = glatt(0.0, 0.9, grob) * (0.6 + 0.4 * glatt(0.0, 0.7, fein))
    col *= (0.78 + 0.28 * hoehe + 2.2 * licht_von_oben(hoehe))[..., None]
    col = mische(col, farbe(30, 32, 8), furche * 0.85)
    col = mische(col, farbe(130, 132, 58), glatt(1.7, 2.4, rausch(rng, 90)) * hoehe * 0.45)
    col *= (1 + 0.13 * rausch(rng, 120))[..., None]
    return col


def tex_bambus(rng):
    """Bambusrohr: gelbgruen, Laengsstreifen, drei Knoten je Kachel."""
    col = np.ones((N, N, 3)) * farbe(132, 138, 64)
    col *= (1 + 0.08 * rausch(rng, 20, 2) + 0.05 * rausch(rng, 160, 8))[..., None]
    knoten = np.abs(((YY * 3) % 1.0) - 0.5)
    col = mische(col, farbe(70, 72, 34), glatt(0.47, 0.49, knoten))
    return mische(col, farbe(170, 168, 96), glatt(0.43, 0.46, knoten) * glatt(0.5, 0.47, knoten) * 0.6)


def tex_bambusblatt(rng):
    """Bambusblatt: hellgruen, Mittelrippe laengs (v), zum Rand etwas dunkler."""
    col = np.ones((N, N, 3)) * farbe(98, 128, 50)
    col *= (1 + 0.10 * rausch(rng, 12, 40) + 0.05 * rausch(rng, 120))[..., None]
    mitte = np.abs(XX - 0.5)
    col *= (1 - 0.35 * glatt(0.25, 0.5, mitte))[..., None]
    return mische(col, farbe(150, 168, 90), glatt(0.025, 0.01, mitte) * 0.7)


def tex_palmstamm(rng):
    """Palmenstamm: graubraun, fuenf Blattnarben-Ringe je Kachel (v), feine Laengsfasern."""
    col = np.ones((N, N, 3)) * farbe(126, 106, 80)
    col *= (1 + 0.10 * rausch(rng, 70, 6) + 0.05 * rausch(rng, 150, 40))[..., None]
    ring = ((YY * 5 + 0.05 * rausch(rng, 6, 3)) % 1.0)
    col *= (0.80 + 0.26 * glatt(0.0, 0.8, ring))[..., None]          # unter jeder Narbe heller
    col = mische(col, farbe(62, 50, 38), glatt(0.16, 0.04, ring) * 0.8)
    return mische(col, farbe(158, 140, 104), glatt(1.5, 2.3, rausch(rng, 30, 12)) * 0.35)


def tex_palmwedel(rng):
    """Palmwedel: Mittelrippe laengs (v) bei u = 0,5, Fiedern schraeg zur Spitze hin als
    helle und dunkle Streifen, Rand dunkler."""
    mitte = np.abs(XX - 0.5)
    col = np.ones((N, N, 3)) * farbe(62, 112, 44)
    col *= (1 + 0.08 * rausch(rng, 5) + 0.05 * rausch(rng, 110))[..., None]
    fieder = ((1 - YY) * 9 - mitte * 4.0 + 0.04 * rausch(rng, 40)) % 1.0
    col *= (0.70 + 0.42 * glatt(0.05, 0.6, fieder))[..., None]
    col = mische(col, farbe(24, 52, 20), glatt(0.12, 0.02, fieder) * 0.75)
    col *= (1 - 0.30 * glatt(0.30, 0.5, mitte))[..., None]
    return mische(col, farbe(168, 172, 92), glatt(0.035, 0.012, mitte) * 0.8)


def tex_kokos(rng):
    """Kokosnuss: dunkelbraun, faserig."""
    col = np.ones((N, N, 3)) * farbe(84, 58, 34)
    return col * (1 + 0.14 * rausch(rng, 30, 6) + 0.06 * rausch(rng, 120))[..., None]


def tex_kiesel(rng):
    """Feldstein (Bodendeko): grau wie der Fels der Karte, grobe Flecken, feines Korn,
    ein paar Flechten."""
    col = np.ones((N, N, 3)) * farbe(124, 120, 112)
    col *= (1 + 0.14 * fbm(rng, 3, 4) + 0.07 * rausch(rng, 120))[..., None]
    col = mische(col, farbe(84, 82, 78), glatt(0.9, 1.8, rausch(rng, 7)) * 0.5)
    return mische(col, farbe(132, 134, 96), glatt(1.5, 2.2, rausch(rng, 12)) * 0.35)


# --- Holzstation ------------------------------------------------------------------

def tex_hirnholz(rng):
    """Stirnseite eines Stamms: Jahresringe um die Bildmitte, Borke am Rand, ein Riss.
    Fuer runde Scheiben (uv_rund), die Bildmitte ist die Stammmitte."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    w = np.arctan2(dy, dx)
    ringe = np.sin(r * 34 + 0.6 * rausch(rng, 8)) * 0.5 + 0.5
    col = np.ones((N, N, 3)) * farbe(178, 138, 88)
    col *= (1 - 0.18 * ringe - 0.10 * r)[..., None]
    col *= (1 + 0.05 * rausch(rng, 120))[..., None]
    riss = (np.abs(w - 0.7) < 0.05 * (1 - r)) & (r > 0.12) & (r < 0.85)
    col = mische(col, farbe(70, 48, 30), riss.astype(float) * 0.8)
    return mische(col, farbe(64, 46, 32), glatt(0.80, 0.88, r))


def tex_spaene(rng):
    """Boden unter der Holzlege: festgetretene Erde, darauf Spaene und Rindenstuecke.
    Der Grund liegt nahe am Sand der Karte, damit der Fleck nicht als Platte wirkt."""
    col = np.ones((N, N, 3)) * farbe(124, 106, 78)
    col *= (1 + 0.10 * fbm(rng, 6, 4))[..., None]
    col = mische(col, farbe(92, 76, 56), glatt(0.4, 1.4, fbm(rng, 3, 3)) * 0.5)
    for fx, fy, c, s in ((70, 16, farbe(186, 150, 102), 0.9), (16, 70, farbe(176, 140, 92), 0.9),
                         (40, 40, farbe(70, 50, 34), 0.7)):
        col = mische(col, c, glatt(1.9, 2.5, rausch(rng, fx, fy)) * s)
    return col * (1 + 0.08 * rausch(rng, 140))[..., None]


# --- Dorf (seit 2026-12-09, gemeinsame Texturen der Gebaeude-Module in modelle/) -----

def tex_flechtwerk(rng):
    """Flechtzaun: waagerechte Ruten, abwechselnd vor und hinter vier Staken je Kachel."""
    reihen, staken = 8, 4
    k = np.floor(YY * reihen).astype(int) % reihen
    fy = YY * reihen - np.floor(YY * reihen)
    welle = 0.5 + 0.5 * np.cos(2 * math.pi * (XX * staken + 0.5 * (k % 2)))   # 1 = Rute vorn
    col = farbe(122, 94, 62) * (0.80 + 0.35 * rng.random((reihen, 1)))[k]
    col *= (1 + 0.12 * rausch(rng, 6, 90))[..., None]
    rund = np.sin(math.pi * fy) ** 0.6
    col *= ((0.45 + 0.55 * rund) * (0.62 + 0.38 * welle))[..., None]
    return mische(col, farbe(66, 47, 32), glatt(0.22, 0.06, welle) * 0.8)


def tex_tuch(rng):
    """Grobes Leinen (Planen, Ballonhuelle, Vordach): Gewebe, Falten, eine Naht je halbe
    Kachel, ein paar Flecken. Bleibt unter 0,40 Leuchtdichte (Anstrich darauf moeglich)."""
    col = np.ones((N, N, 3)) * farbe(166, 150, 118)
    col *= (1 + 0.07 * rausch(rng, 120, 14) + 0.07 * rausch(rng, 14, 120))[..., None]
    col *= (1 + 0.09 * fbm(rng, 3, 3, ax=2.0, ay=0.6))[..., None]
    naht = np.abs(((XX * 2) % 1.0) - 0.5)
    col *= (1 - 0.30 * glatt(0.03, 0.012, naht))[..., None]
    return mische(col, farbe(118, 102, 80), glatt(1.2, 2.0, rausch(rng, 9)) * 0.5)


def tex_schindel(rng):
    """Holzschindeln: vier Reihen je Kachel, versetzt, sechs Schindeln je Reihe; Schatten
    unter der naechsten Reihe wie beim Stroh (gleiche Richtung)."""
    reihen, je = 4, 6
    k = np.floor(YY * reihen).astype(int) % reihen
    t = YY * reihen - np.floor(YY * reihen)
    u = XX * je + 0.5 * (k % 2)
    j = np.floor(u).astype(int) % je
    fu = u - np.floor(u)
    col = farbe(98, 78, 60) * (0.75 + 0.45 * rng.random((reihen, je)))[k, j][..., None]
    col *= (1 + 0.14 * rausch(rng, 80, 5))[..., None]
    col = mische(col, farbe(104, 100, 90), glatt(0.2, 1.6, fbm(rng, 3, 3)) * 0.35)
    col *= (0.50 + 0.50 * glatt(0.0, 0.30, t))[..., None]
    col *= (1 + 0.10 * glatt(0.8, 1.0, t))[..., None]
    return mische(col, farbe(30, 22, 16), glatt(0.05, 0.02, np.minimum(fu, 1 - fu)) * 0.9)


def tex_moos(rng):
    """Grasdach (Foersterei): Moos- und Graspolster, trockene Stellen, drei Soden je Kachel."""
    col = np.ones((N, N, 3)) * farbe(84, 100, 48)
    col *= (1 + 0.16 * fbm(rng, 5, 4))[..., None]
    col = mische(col, farbe(112, 96, 60), glatt(0.6, 1.6, fbm(rng, 3, 3)) * 0.55)
    col = mische(col, farbe(48, 62, 30), glatt(0.9, 1.7, rausch(rng, 26)) * 0.7)
    col *= (1 + 0.14 * rausch(rng, 130, 40))[..., None]
    t = (YY * 3 + 0.05 * rausch(rng, 30, 20)) % 1.0
    return col * (0.72 + 0.28 * glatt(0.0, 0.3, t))[..., None]


# --- Stammeszeichen ------------------------------------------------------------
# Eigene Zeichen, gerechnet auf 512 px und auf 256 px gemittelt. Koordinaten im
# Zeichen: -1..1, y nach oben.

Y2, X2 = np.mgrid[0:2 * N, 0:2 * N] / (2 * N)
ZX = (X2 - 0.5) * 2
ZY = -(Y2 - 0.5) * 2
ZR = np.sqrt(ZX * ZX + ZY * ZY)


def zeichen_flamme():
    def zunge(cx, y0, h, w, schwung):
        t = (ZY - y0) / h
        mitte = cx + schwung * np.sin(t * math.pi * 1.2) * t
        halb = np.where(t < 0.3, w * np.sqrt(np.clip(1 - ((0.3 - t) / 0.3) ** 2, 0, 1)),
                        w * np.clip(1 - (t - 0.3) / 0.7, 0, 1) ** 1.4)
        return (t >= 0) & (t <= 1) & (np.abs(ZX - mitte) < halb)
    gross = zunge(0.0, -0.62, 1.32, 0.36, 0.10) & ~zunge(0.02, -0.48, 0.74, 0.16, 0.06)
    seiten = zunge(-0.34, -0.56, 0.76, 0.16, -0.12) | zunge(0.34, -0.56, 0.80, 0.16, 0.12)
    sockel = (np.abs(ZY + 0.66) < 0.045) & (np.abs(ZX) < 0.5)
    return gross | seiten | sockel


def zeichen_auge():
    w, h = 0.68, 0.36
    aussen = (np.abs(ZX) < w) & (np.abs(ZY) < h * (1 - (ZX / w) ** 2))
    wi = w - 0.16
    innen = (np.abs(ZX) < wi) & (np.abs(ZY) < (h - 0.13) * (1 - (ZX / wi) ** 2))
    pupille = ZR < 0.17
    theta = np.degrees(np.arctan2(ZY, ZX))
    strahl = np.zeros_like(pupille)
    for a in (62, 90, 118):
        strahl |= (np.abs(theta - a) < 7.0) & (ZR > 0.46) & (ZR < 0.66)
    return (aussen & ~innen) | pupille | strahl


def zeichen_spirale():
    a, windungen, r_end = 0.06, 1.8, 0.66
    b = (r_end - a) / (windungen * 2 * math.pi)
    th = np.mod(np.arctan2(ZY, ZX), 2 * math.pi)
    k = np.round((ZR - a - b * th) / (2 * math.pi * b))
    tt = th + 2 * math.pi * k
    d = np.abs(ZR - a - b * tt)
    gueltig = (tt >= 0) & (tt <= windungen * 2 * math.pi)
    return (gueltig & (d < 0.07)) | (ZR < 0.10)


def zeichen_stapel():
    """Holzstation: drei gestapelte Stammenden, jedes mit hellem Kern."""
    aus = np.zeros_like(ZR, dtype=bool)
    for cx, cy in ((-0.25, -0.17), (0.25, -0.17), (0.0, 0.26)):
        r = np.sqrt((ZX - cx) ** 2 + (ZY - cy) ** 2)
        aus |= (r < 0.23) & ~(r < 0.07)
    return aus


# --- Anstrich in Stammesfarbe ----------------------------------------------------
# Helle Farbe auf Stroh bzw. Brettern; das Spiel faerbt sie wie die Zeichen ein. Die
# Farbe ist heller als alles Stroh (Stroh hoechstens ~0,37 lineare Leuchtdichte, die
# Farbe ~0,77; der Shader blendet zwischen 0,40 und 0,52 ueber).

FARBE_HELL = (236, 228, 206)


def _basis(name):
    """Dieselbe Kachel wie das gleichnamige Material (gleicher Zufallsstartwert)."""
    return TEXTUREN[name](np.random.default_rng(saat(name)))


def _farbe_auf(rng, basis, maske):
    hell = farbe(*FARBE_HELL) * (1 + 0.05 * rausch(rng, 120))[..., None]
    return mische(basis, hell, maske), maske


FIRST_KAPPE = 0.17     # dunkle Firstkappe bis hier (v in Kacheln, 1 Kachel = 1,2 m)
FIRST_ZACKEN = 8       # Bogen der Zierlinie je Kachel (muss ganzzahlig sein: kachelbar)


def tex_anstrich_dach(rng):
    """First wie bei der alten Katapultwerkstatt: eine dunkle, gebundene Strohkappe
    am First (v = 0 liegt am unteren Bildrand), gesaeumt von einer schmalen Bogenlinie
    in Stammesfarbe. Nur die Linie ist bemalt, nicht die ganze Spitze (Nutzervorgabe
    2026-12-06: der voll bemalte Streifen von gut 0,3 m war "viel zu sehr on the nose").
    Sichtbar ist v < 0,42 (oberstes Dachband)."""
    v = 1 - YY
    stroh = _basis('stroh')
    rand = 0.012 * rausch(rng, 40, 6)
    kappe = glatt(FIRST_KAPPE + 0.01, FIRST_KAPPE - 0.01, v + rand)
    dunkel = stroh * 0.42 * farbe(255, 214, 190)
    col = mische(stroh, dunkel, kappe)
    # Schnuere quer zum First halten die Kappe (dunkle Linien, kein Anstrich)
    schnur = np.abs(((XX * FIRST_ZACKEN) % 1.0) - 0.5)
    col *= (1 - 0.35 * kappe * glatt(0.06, 0.02, schnur))[..., None]
    # Zierlinie: Boegen, die sich vom First weg woelben, Spitzen zeigen zur Kappe
    mitte = FIRST_KAPPE + 0.012 + 0.032 * np.abs(np.sin(math.pi * FIRST_ZACKEN * XX))
    maske = glatt(0.026, 0.018, np.abs(v - mitte))
    return _farbe_auf(rng, col, maske)


def tex_anstrich_bruestung(rng):
    """Ein paar Farbkleckse auf den Brettern der Bruestung (sichtbar ist nur v < 0,375,
    also die untere Bildhaelfte), nicht voll bemalt."""
    maske = np.zeros((N, N))
    rand = rausch(rng, 30)
    for k in range(4):
        cx, cy = (k + rng.uniform(0.2, 0.8)) / 4, rng.uniform(0.72, 0.88)
        r0 = rng.uniform(0.07, 0.11)
        dx = np.minimum(np.abs(XX - cx), 1 - np.abs(XX - cx))
        d = np.sqrt((dx * 1.3) ** 2 + (YY - cy) ** 2)
        maske = np.maximum(maske, glatt(r0 * (1 + 0.25 * rand), r0 * (1 + 0.25 * rand) - 0.012, d))
        for _ in range(4):       # Spritzer daneben
            sx, sy = cx + rng.normal(0, 0.06), cy + rng.normal(0, 0.05)
            dx = np.minimum(np.abs(XX - sx % 1), 1 - np.abs(XX - sx % 1))
            maske = np.maximum(maske, glatt(0.018, 0.010, np.sqrt(dx ** 2 + (YY - sy) ** 2)))
    return _farbe_auf(rng, _basis('bretter'), maske)


def tex_anstrich_pfosten(rng):
    """Pfostenkappe der Holzstation: ganz bemalt, an ein paar Stellen abgestossen."""
    maske = glatt(-2.0, -1.5, rausch(rng, 40))
    return _farbe_auf(rng, _basis('balken'), maske)


# Neue Anstriche alphabetisch hinter den alten benennen (Startwert 300 + i)
ANSTRICHE = {'stamm_dach': tex_anstrich_dach, 'stamm_bruestung': tex_anstrich_bruestung,
             'stamm_pfosten': tex_anstrich_pfosten}


def halbieren(a):
    return a.reshape(N, 2, N, 2).mean(axis=(1, 3))


def tex_zeichen(rng, glyphe):
    """Rundschild: Eisenrand, hell bemalte Flaeche mit Ring, das Zeichen bleibt als
    dunkles Holz ausgespart. Die ganze Flaeche nimmt im Spiel die Stammesfarbe an
    (Farbmarker statt Flagge, Nutzervorgabe 2026-12-06); ein heller Ring auf dunklem
    Holz allein war aus der Standardzoomstufe nur ein paar Pixel gross.
    Gibt Farbe und Maske (gemalte Flaeche) zurueck."""
    holz = tex_bretter(rng, n=4, basis=(70, 47, 31), fugen=True) * 0.85
    feld = (ZR < 0.70) & ~glyphe
    ring = (ZR > 0.76) & (ZR < 0.88)
    gemalt = halbieren((feld | ring).astype(float))
    abrieb = glatt(-2.2, -1.7, rausch(rng, 40))
    maske = gemalt * abrieb
    weiss = farbe(224, 214, 188) * (1 + 0.06 * rausch(rng, 120))[..., None]
    col = mische(holz, weiss, maske)
    r = halbieren(ZR)
    col = mische(col, farbe(52, 48, 45) * (1 + 0.1 * rausch(rng, 60))[..., None],
                 glatt(0.925, 0.94, r))
    return col, maske


def png_schreiben(pfad, bild):
    """Eigener PNG-Schreiber: 8 bit, ohne Farbprofil (Godot verschluckt sich an ICC)."""
    if bild.ndim == 2:
        bild = np.repeat(bild[..., None], 3, axis=2)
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


TEXTUREN = {
    'stein': tex_stein, 'lehm': tex_lehm, 'bretter': tex_bretter, 'stroh': tex_stroh,
    'platten': tex_platten, 'fels': tex_fels, 'eisen': tex_eisen, 'dunkel': tex_dunkel,
    'glut': tex_glut, 'violett': tex_violett,
    'balken': lambda rng: tex_bretter(rng, n=1, basis=(88, 62, 40), fugen=False),
    'fachwerk': tex_fachwerk,
    'rinde': tex_rinde, 'nadeln': tex_nadeln, 'laub': tex_laub, 'bambus': tex_bambus,
    'bambusblatt': tex_bambusblatt,
    'palmstamm': tex_palmstamm, 'palmwedel': tex_palmwedel, 'kokos': tex_kokos,
    'kiesel': tex_kiesel,
    'hirnholz': tex_hirnholz, 'spaene': tex_spaene,
    'flechtwerk': tex_flechtwerk, 'tuch': tex_tuch, 'schindel': tex_schindel, 'moos': tex_moos,
}
# Startwert je Textur: feste Reihenfolge, damit neue Texturen die alten nicht neu
# auswuerfeln (die ersten zwoelf sind die alphabetische Reihenfolge der Gebaeudetexturen).
SAAT_REIHE = ['balken', 'bretter', 'dunkel', 'eisen', 'fachwerk', 'fels', 'glut', 'lehm',
              'platten', 'stein', 'stroh', 'violett',
              'rinde', 'nadeln', 'laub', 'bambus', 'bambusblatt', 'hirnholz', 'spaene',
              'flechtwerk', 'tuch', 'schindel', 'moos']
# Zeichen und Anstriche des Kerns behalten ihre alten Startwerte; alles, was ein Modul
# anmeldet, bekommt einen Startwert aus dem Namen (unabhaengig von der Reihenfolge).
ZEICHEN_SAAT = {'stamm_auge': 200, 'stamm_flamme': 201, 'stamm_spirale': 202, 'stamm_stapel': 203}
ANSTRICH_SAAT = {'stamm_bruestung': 300, 'stamm_dach': 301, 'stamm_pfosten': 302}


def saat(name):
    if name in SAAT_REIHE:
        return 100 + SAAT_REIHE.index(name)
    for feste in (ZEICHEN_SAAT, ANSTRICH_SAAT):
        if name in feste:
            return feste[name]
    return 1000 + zlib.crc32(name.encode('utf-8')) % 9000


# Neue Zeichen so benennen, dass sie alphabetisch hinter den alten liegen (Startwert 200 + i)
ZEICHEN = {'stamm_flamme': zeichen_flamme, 'stamm_auge': zeichen_auge,
           'stamm_spirale': zeichen_spirale, 'stamm_stapel': zeichen_stapel}


def verkleinern(a):
    k = N // TEX_PX
    if a.ndim == 2:
        return a.reshape(TEX_PX, k, TEX_PX, k).mean(axis=(1, 3))
    return a.reshape(TEX_PX, k, TEX_PX, k, 3).mean(axis=(1, 3))


def texturen_bauen():
    os.makedirs(TEX, exist_ok=True)
    for alt in os.listdir(TEX):
        if alt.endswith('.png'):
            os.remove(os.path.join(TEX, alt))
    for name, fn in sorted(TEXTUREN.items()):
        png_schreiben(os.path.join(TEX, name + '.png'), verkleinern(fn(np.random.default_rng(saat(name)))))
    for name, fn in sorted(ZEICHEN.items()):
        col, maske = tex_zeichen(np.random.default_rng(saat(name)), fn())
        png_schreiben(os.path.join(TEX, name + '.png'), verkleinern(col))
        png_schreiben(os.path.join(TEX, name + '_maske.png'), verkleinern(maske))
    for name, fn in sorted(ANSTRICHE.items()):
        col, maske = fn(np.random.default_rng(saat(name)))
        png_schreiben(os.path.join(TEX, name + '.png'), verkleinern(col))
        png_schreiben(os.path.join(TEX, name + '_maske.png'), verkleinern(maske))
    log('Texturen geschrieben nach', TEX)


# =============================================================================
# Materialien
# =============================================================================

# Name -> (Textur, Meter je Kachelwiederholung, Leuchtstaerke, beidseitig)
MATERIAL = {
    'stein': ('stein', 1.4, 0, False),
    'lehm': ('lehm', 1.6, 0, False),
    'bretter': ('bretter', 1.2, 0, True),
    'fachwerk': ('fachwerk', 1.1, 0, False),
    'balken': ('balken', 0.6, 0, False),
    'stroh': ('stroh', 1.2, 0, True),
    'platten': ('platten', 1.6, 0, False),
    'fels': ('fels', 1.1, 0, False),
    'eisen': ('eisen', 0.5, 0, False),
    'dunkel': ('dunkel', 1.0, 0, True),
    'glut': ('glut', 0.6, 1.2, False),
    'violett': ('violett', 0.5, 0.9, False),
    'stamm_flamme': ('stamm_flamme', 1.0, 0, False),
    'stamm_auge': ('stamm_auge', 1.0, 0, False),
    'stamm_spirale': ('stamm_spirale', 1.0, 0, False),
    'stamm_dach': ('stamm_dach', 1.2, 0, True),            # wie stroh
    'stamm_bruestung': ('stamm_bruestung', 1.2, 0, True),  # wie bretter
    'rinde': ('rinde', 0.8, 0, False),
    'nadeln': ('nadeln', 1.0, 0, False),
    'laub': ('laub', 1.3, 0, False),
    'bambus': ('bambus', 0.6, 0, False),
    'bambusblatt': ('bambusblatt', 1.0, 0, True),
    'palmstamm': ('palmstamm', 0.6, 0, False),
    'palmwedel': ('palmwedel', 1.0, 0, True),
    'kokos': ('kokos', 0.3, 0, False),
    'kiesel': ('kiesel', 0.9, 0, False),
    'hirnholz': ('hirnholz', 1.0, 0, False),
    'spaene': ('spaene', 1.2, 0, False),
    'stamm_stapel': ('stamm_stapel', 1.0, 0, False),
    'stamm_pfosten': ('stamm_pfosten', 0.6, 0, False),   # wie balken
    'flechtwerk': ('flechtwerk', 1.0, 0, True),
    'tuch': ('tuch', 1.2, 0, True),
    'schindel': ('schindel', 1.2, 0, True),
    'moos': ('moos', 1.2, 0, True),
}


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
    eingang(bsdf, 'Roughness').default_value = 0.92
    eingang(bsdf, 'Metallic').default_value = 0.0
    spec = eingang(bsdf, 'Specular IOR Level', 'Specular')
    if spec is not None:
        spec.default_value = 0.2
    if tex is None:
        eingang(bsdf, 'Base Color').default_value = (0.8, 0.8, 0.8, 1.0)
        return m
    pfad = os.path.join(TEX, tex + '.png')
    img = bpy.data.images.load(pfad, check_existing=True)
    knoten = m.node_tree.nodes.new('ShaderNodeTexImage')
    knoten.image = img
    m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Base Color'))
    if leucht:
        m.node_tree.links.new(knoten.outputs['Color'], eingang(bsdf, 'Emission Color', 'Emission'))
        eingang(bsdf, 'Emission Strength').default_value = leucht
    return m


# =============================================================================
# Geometrie-Baukasten (Blender-Koordinaten: Z oben, Eingang -Y)
# =============================================================================

class Bau:
    """Sammelt Flaechen mit UV und Material in einem bmesh."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.mats = []
        self.m = Matrix.Identity(4)

    def mat_index(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def flaeche(self, pts, uvs, mat):
        vs = [self.bm.verts.new(self.m @ Vector(p)) for p in pts]
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mat_index(mat)
        f.smooth = True
        for schleife, uv in zip(f.loops, uvs):
            schleife[self.uv].uv = uv
        return f

    def objekt(self, name, schweissen=True):
        if schweissen:
            bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for n in self.mats:
            me.materials.append(material(n))
        try:
            me.set_sharp_from_angle(angle=math.radians(SCHARF_GRAD))
        except Exception as fehler:
            log('  set_sharp_from_angle fehlt:', fehler)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


class trafo:
    """with trafo(b, M): alle Flaechen im Block werden mit M versetzt."""

    def __init__(self, b, m):
        self.b, self.neu = b, m

    def __enter__(self):
        self.alt = self.b.m
        self.b.m = self.alt @ self.neu

    def __exit__(self, *a):
        self.b.m = self.alt


def normale(pts):
    n = Vector((0, 0, 0))
    for i in range(len(pts)):
        a, c = Vector(pts[i]), Vector(pts[(i + 1) % len(pts)])
        n.x += (a.y - c.y) * (a.z + c.z)
        n.y += (a.z - c.z) * (a.x + c.x)
        n.z += (a.x - c.x) * (a.y + c.y)
    return n


def box_uv(pts, t):
    n = normale(pts)
    ax = max(range(3), key=lambda i: abs(n[i]))
    if ax == 2:
        return [(p[0] / t, p[1] / t) for p in pts]
    if ax == 0:
        return [(p[1] / t, p[2] / t) for p in pts]
    return [(p[0] / t, p[2] / t) for p in pts]


def poly(b, pts, mat, richtung=None, uvs=None):
    """Ebenes Vieleck; mit richtung wird die Umlaufrichtung passend gedreht."""
    pts = [tuple(p) for p in pts]
    if richtung is not None and normale(pts).dot(Vector(richtung)) < 0:
        pts = pts[::-1]
        if uvs is not None:
            uvs = uvs[::-1]
    if uvs is None:
        uvs = box_uv(pts, kachel(mat))
    return b.flaeche(pts, uvs, mat)


def quader(b, mitte, groesse, mat):
    cx, cy, cz = mitte
    hx, hy, hz = (g / 2 for g in groesse)
    x0, x1, y0, y1, z0, z1 = cx - hx, cx + hx, cy - hy, cy + hy, cz - hz, cz + hz
    seiten = [
        ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0)),
        ([(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)], (0, 1, 0)),
        ([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0)),
        ([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], (-1, 0, 0)),
        ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
        ([(x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0)], (0, 0, -1)),
    ]
    for pts, r in seiten:
        poly(b, pts, mat, r)


def dreh(b, profil, mat, seg=16, a0=0.0, a1=2 * math.pi, r_ref=None, deckel=None,
         verzerr=None):
    """Drehkoerper aus einem Profil [(r, z), ...] von unten nach oben (Normale aussen).
    deckel = 'oben' / 'unten' / 'beide' schliesst mit Kreisflaechen.
    verzerr(j) -> (fx, fy) streckt die Ecke j (fuer unregelmaessige Steine)."""
    t = kachel(mat)
    r_ref = r_ref or max(max(r for r, _ in profil), 0.05)
    s = [0.0]
    for (ra, za), (rb, zb) in zip(profil, profil[1:]):
        s.append(s[-1] + math.hypot(rb - ra, zb - za))
    voll = abs((a1 - a0) - 2 * math.pi) < 1e-6

    def punkt(r, z, j):
        w = a0 + (a1 - a0) * j / seg
        fx, fy = verzerr(j % seg if voll else j) if verzerr else (1.0, 1.0)
        return (r * math.cos(w) * fx, r * math.sin(w) * fy, z)

    for j in range(seg):
        u0 = (a0 + (a1 - a0) * j / seg) * r_ref / t
        u1 = (a0 + (a1 - a0) * (j + 1) / seg) * r_ref / t
        for i in range(len(profil) - 1):
            (ra, za), (rb, zb) = profil[i], profil[i + 1]
            va, vb = s[i] / t, s[i + 1] / t
            if rb < 1e-6:
                b.flaeche([punkt(ra, za, j), punkt(ra, za, j + 1), (0, 0, zb)],
                          [(u0, va), (u1, va), ((u0 + u1) / 2, vb)], mat)
            elif ra < 1e-6:
                b.flaeche([(0, 0, za), punkt(rb, zb, j + 1), punkt(rb, zb, j)],
                          [((u0 + u1) / 2, va), (u1, vb), (u0, vb)], mat)
            else:
                b.flaeche([punkt(ra, za, j), punkt(ra, za, j + 1),
                           punkt(rb, zb, j + 1), punkt(rb, zb, j)],
                          [(u0, va), (u1, va), (u1, vb), (u0, vb)], mat)
    if deckel in ('oben', 'beide') and profil[-1][0] > 1e-6:
        r, z = profil[-1]
        poly(b, [punkt(r, z, j) for j in range(seg + (0 if voll else 1))], mat, (0, 0, 1))
    if deckel in ('unten', 'beide') and profil[0][0] > 1e-6:
        r, z = profil[0]
        poly(b, [punkt(r, z, j) for j in range(seg + (0 if voll else 1))], mat, (0, 0, -1))


def scheibe(b, mitte, r, mat, richtung, seg=20, uv_rund=False):
    """Kreisflaeche um mitte, senkrecht zu richtung. uv_rund: Bild auf die Scheibe
    gespannt (fuer Stammeszeichen, Bild-oben = Welt-oben)."""
    n = Vector(richtung).normalized()
    oben = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((0, 1, 0))
    x = oben.cross(n).normalized()
    y = n.cross(x)
    pts, uvs = [], []
    for j in range(seg):
        w = 2 * math.pi * j / seg
        pts.append(tuple(Vector(mitte) + (x * math.cos(w) + y * math.sin(w)) * r))
        uvs.append((0.5 + 0.5 * math.cos(w), 0.5 + 0.5 * math.sin(w)))
    return poly(b, pts, mat, richtung, uvs if uv_rund else None)


def rohr(b, pfad, r, mat, seg=8, zu=False, enden=True):
    """Rohr (Balken, Seil, Reif) entlang eines Pfads."""
    P = [Vector(p) for p in pfad]
    n = len(P)
    T = []
    for i in range(n):
        if zu:
            t = P[(i + 1) % n] - P[i - 1]
        else:
            t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
        T.append(t.normalized())
    a = Vector((0, 0, 1)) if abs(T[0].z) < 0.9 else Vector((1, 0, 0))
    Nn = [(a - T[0] * a.dot(T[0])).normalized()]
    for i in range(1, n):
        v = Nn[-1] - T[i] * Nn[-1].dot(T[i])
        Nn.append(v.normalized() if v.length > 1e-6 else Nn[-1])
    ringe = []
    for i in range(n):
        B = T[i].cross(Nn[i])
        ringe.append([P[i] + (Nn[i] * math.cos(2 * math.pi * k / seg)
                              + B * math.sin(2 * math.pi * k / seg)) * r for k in range(seg)])
    t = kachel(mat)
    s = [0.0]
    paare = [(i, i + 1) for i in range(n - 1)] + ([(n - 1, 0)] if zu else [])
    for i, j in paare:
        s.append(s[-1] + (P[j] - P[i]).length)
    umfang = 2 * math.pi * r
    for q, (i, j) in enumerate(paare):
        for k in range(seg):
            u0, u1 = k / seg * umfang / t, (k + 1) / seg * umfang / t
            b.flaeche([ringe[i][k], ringe[i][(k + 1) % seg], ringe[j][(k + 1) % seg], ringe[j][k]],
                      [(u0, s[q] / t), (u1, s[q] / t), (u1, s[q + 1] / t), (u0, s[q + 1] / t)], mat)
    if enden and not zu:
        poly(b, ringe[0], mat, -T[0])
        poly(b, ringe[-1], mat, T[-1])


def kreis(r, z, n, a0=0.0, a1=2 * math.pi, mx=0.0, my=0.0, zu=True):
    k = n if zu else n + 1
    return [(mx + r * math.cos(a0 + (a1 - a0) * i / n), my + r * math.sin(a0 + (a1 - a0) * i / n), z)
            for i in range(k)]


def wand(b, pfad, z0, z1, mat, v_fit=False):
    """Senkrechte Wand entlang eines 2D-Pfads (gegen den Uhrzeigersinn = Normale aussen).
    v_fit: die Wandhoehe nimmt genau eine Texturhoehe ein (Fachwerk mit Schwelle und Rahm)."""
    t = kachel(mat)
    v0, v1 = (0.0, 1.0) if v_fit else (z0 / t, z1 / t)
    s = 0.0
    for (xa, ya), (xb, yb) in zip(pfad, pfad[1:]):
        l = math.hypot(xb - xa, yb - ya)
        b.flaeche([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)],
                  [(s / t, v0), ((s + l) / t, v0), ((s + l) / t, v1), (s / t, v1)], mat)
        s += l


def pfosten(b, x, y, z0, z1, w, mat):
    """Vierkantpfosten ohne Deckel (8 Dreiecke)."""
    h = w / 2
    ecken = [(x - h, y - h), (x + h, y - h), (x + h, y + h), (x - h, y + h), (x - h, y - h)]
    wand(b, ecken, z0, z1, mat)


def band(b, aussen, innen, z, mat):
    """Waagerechter Streifen zwischen zwei gleich langen Pfaden (Deckel einer Wand)."""
    for i in range(len(aussen) - 1):
        poly(b, [(aussen[i][0], aussen[i][1], z), (aussen[i + 1][0], aussen[i + 1][1], z),
                 (innen[i + 1][0], innen[i + 1][1], z), (innen[i][0], innen[i][1], z)], mat, (0, 0, 1))


def prisma_xz(b, umriss, y0, y1, mat, mat_vorn=None):
    """Umriss in (x, z) zwischen y0 (vorn) und y1 (hinten) ausgezogen."""
    poly(b, [(x, y0, z) for x, z in umriss], mat_vorn or mat, (0, -1, 0))
    poly(b, [(x, y1, z) for x, z in umriss], mat, (0, 1, 0))
    t = kachel(mat)
    s = 0.0
    m = len(umriss)
    mx = sum(p[0] for p in umriss) / m
    mz = sum(p[1] for p in umriss) / m
    for i in range(m):
        (xa, za), (xb, zb) = umriss[i], umriss[(i + 1) % m]
        l = math.hypot(xb - xa, zb - za)
        pts = [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)]
        aus = Vector(((xa + xb) / 2 - mx, 0, (za + zb) / 2 - mz))
        uvs = [(s / t, 0), ((s + l) / t, 0), ((s + l) / t, (y1 - y0) / t), (s / t, (y1 - y0) / t)]
        poly(b, pts, mat, aus, uvs)
        s += l


def bogen(xl, xr, z_kaempfer, stich, n=10):
    """Rundbogen von links nach rechts (x, z)."""
    m, w = (xl + xr) / 2, (xr - xl) / 2
    return [(m - w * math.cos(math.pi * i / n), z_kaempfer + stich * math.sin(math.pi * i / n))
            for i in range(n + 1)]


# --- Daecher mit Anstrich (seit 2026-12-09) -------------------------------------------
# Gemeinsame Regel fuer alle Daecher: v = Weg am Dach entlang ab First bzw. Spitze (in
# Kacheln), wie am Werkstattfirst. Das oberste Stueck kann ein zweites Material tragen;
# mit 'stamm_dach' ist das die dunkle Strohkappe mit der schmalen Bogenlinie in Stammesfarbe.

def _profil_teilen(profil, s_teil):
    """Profilpunkte mit Bogenlaenge; bei s_teil wird ein Punkt eingefuegt."""
    pts, s = [tuple(profil[0])], [0.0]
    for a, c in zip(profil, profil[1:]):
        l = math.hypot(c[0] - a[0], c[1] - a[1])
        s0 = s[-1]
        if s_teil is not None and s0 + 1e-4 < s_teil < s0 + l - 1e-4:
            f = (s_teil - s0) / l
            pts.append((a[0] + (c[0] - a[0]) * f, a[1] + (c[1] - a[1]) * f))
            s.append(s_teil)
        pts.append(tuple(c))
        s.append(s0 + l)
    return pts, s


def dach_rund(b, profil, seg=8, mat='stroh', spitze='stamm_dach', spitze_m=0.5,
              mitte=(0.0, 0.0), fx=1.0, fy=1.0, a0=0.0, a1=None):
    """Rundes oder vieleckiges Dach (Kegel, Zelt, Kuppel). profil = [(r, z), ...] von der
    Spitze nach aussen zur Traufe (r = 0 an der Spitze, sonst bleibt oben ein Loch).
    Die obersten spitze_m (Meter am Dach entlang) bekommen das Material `spitze`
    (None = keins). fx/fy strecken zum Oval, a0 dreht die erste Ecke, a1 gibt ein Teilstueck."""
    t = kachel(mat)
    pts, s = _profil_teilen(profil, spitze_m if spitze else None)
    grenze = spitze_m if spitze else -1.0
    voll = a1 is None
    a1 = a0 + 2 * math.pi if voll else a1
    r_ref = max(r for r, _ in pts) * 0.6
    if voll:      # ganze Kacheln rundum, sonst gibt es eine Naht
        r_ref = max(1, round(2 * math.pi * r_ref / t)) * t / (2 * math.pi)

    def punkt(r, z, j):
        w = a0 + (a1 - a0) * j / seg
        return (mitte[0] + r * math.cos(w) * fx, mitte[1] + r * math.sin(w) * fy, z)

    for j in range(seg):
        u0 = (a1 - a0) * j / seg * r_ref / t
        u1 = (a1 - a0) * (j + 1) / seg * r_ref / t
        for i in range(len(pts) - 1):
            (ra, za), (rb, zb) = pts[i], pts[i + 1]
            m = spitze if s[i + 1] <= grenze + 1e-4 else mat
            va, vb = s[i] / t, s[i + 1] / t
            if ra < 1e-6:
                b.flaeche([punkt(0, za, j), punkt(rb, zb, j), punkt(rb, zb, j + 1)],
                          [((u0 + u1) / 2, va), (u0, vb), (u1, vb)], m)
            else:
                b.flaeche([punkt(ra, za, j), punkt(rb, zb, j), punkt(rb, zb, j + 1), punkt(ra, za, j + 1)],
                          [(u0, va), (u0, vb), (u1, vb), (u1, va)], m)


def dach_first(b, profil, y0, y1, mat='stroh', first='stamm_dach', first_m=0.5, seiten=(-1, 1)):
    """Satteldach, First entlang Y bei x = 0. profil = [(x, z), ...] vom First nach aussen
    zur Traufe (mehr Punkte = Knick oder Woelbung), gespiegelt auf beide Seiten
    (seiten=(1,) nur die rechte). Die obersten first_m bekommen das Material `first`.
    Fuer einen First entlang X: with trafo(b, Matrix.Rotation(math.pi / 2, 4, 'Z'))."""
    t = kachel(mat)
    pts, s = _profil_teilen(profil, first_m if first else None)
    grenze = first_m if first else -1.0
    for sx in seiten:
        for i in range(len(pts) - 1):
            (xa, za), (xb, zb) = pts[i], pts[i + 1]
            m = first if s[i + 1] <= grenze + 1e-4 else mat
            P = [(sx * xa, y0, za), (sx * xb, y0, zb), (sx * xb, y1, zb), (sx * xa, y1, za)]
            U = [(y0 / t, s[i] / t), (y0 / t, s[i + 1] / t), (y1 / t, s[i + 1] / t), (y1 / t, s[i] / t)]
            if sx < 0:
                P, U = P[::-1], U[::-1]
            b.flaeche(P, U, m)


# =============================================================================
# Innenskelett (Bau- und Zerstoerungsstufen, Nutzervorgabe 2026-12-07)
# Balken, die die Form des Gebaeudes innen nachbilden. Das Spiel zeigt sie, wenn die Huelle
# kachelweise abfaellt (Zerstoerung) oder noch nicht steht (Bau). In Stufe 3 fehlt das obere
# Drittel der Balken; es darf dabei kein Balken in der Luft haengen.
# Das Skelett geht als <modell>_skelett.json neben das GLB (Spielkoordinaten: x, y oben, z
# = Blender -y); das Spiel baut die Balken selbst, damit es jeden einzeln splittern lassen kann.
# =============================================================================

SKELETT_D = 0.15        # Balkenstaerke: duenner flimmert bei Standardzoom (1-2 px)
SKELETTE = {}           # Modellname -> Skelett, gefuellt von den Bau-Funktionen


class Skelett:
    def __init__(self, d=SKELETT_D):
        self.d = d
        self.balken = []    # (a, b) in Blender-Koordinaten

    def balken_neu(self, a, c):
        self.balken.append((Vector(a), Vector(c)))

    def kette(self, pts):
        for a, c in zip(pts, pts[1:]):
            self.balken_neu(a, c)


def _abstand_strecken(p1, q1, p2, q2):
    """Kleinster Abstand zweier Strecken (Ericson, Real-Time Collision Detection 5.1.9)."""
    d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    a, e, f = d1.dot(d1), d2.dot(d2), d2.dot(r)
    if a < 1e-9 and e < 1e-9:
        return r.length
    if a < 1e-9:
        s, t = 0.0, min(max(f / e, 0.0), 1.0)
    else:
        c = d1.dot(r)
        if e < 1e-9:
            t, s = 0.0, min(max(-c / a, 0.0), 1.0)
        else:
            b = d1.dot(d2)
            nenner = a * e - b * b
            s = min(max((b * f - c * e) / nenner, 0.0), 1.0) if nenner > 1e-9 else 0.0
            t = (b * s + f) / e
            if t < 0.0:
                t, s = 0.0, min(max(-c / a, 0.0), 1.0)
            elif t > 1.0:
                t, s = 1.0, min(max((b - c) / a, 0.0), 1.0)
    return ((p1 + d1 * s) - (p2 + d2 * t)).length


def _getragen(balken, d):
    """Indizes der Balken, die ueber andere Balken mit dem Boden verbunden sind."""
    fest = {i for i, (a, c) in enumerate(balken) if min(a.z, c.z) < 0.05}
    offen = list(fest)
    while offen:
        i = offen.pop()
        for j, (a, c) in enumerate(balken):
            if j not in fest and _abstand_strecken(a, c, *balken[i]) <= d + 0.03:
                fest.add(j)
                offen.append(j)
    return fest


def skelett_schreiben(name, sk):
    """Legt das obere Drittel fest (faellt in Stufe 3), prueft auf schwebende Balken und
    schreibt <name>_skelett.json neben das Modell."""
    n = len(sk.balken)
    oben = lambda i: max(sk.balken[i][0].z, sk.balken[i][1].z)
    unten = lambda i: min(sk.balken[i][0].z, sk.balken[i][1].z)
    # Von oben nach unten; bei gleicher Oberkante zuerst das Liegende (ein Ringbalken vor dem
    # Pfosten, der ihn traegt), sonst entscheidet ein fester Wuerfel, damit in der
    # angebrochenen Lage nicht alle Stuempfe gleich aussehen.
    reihe = sorted(range(n), key=lambda i: (-round(oben(i), 2), -round(unten(i), 2),
                                            zlib.crc32(b'%d' % i)))
    weg = set(reihe[:(n + 2) // 3])
    bleibt = [sk.balken[i] for i in range(n) if i not in weg]
    for titel, menge in (('voll', sk.balken), ('Stufe 3', bleibt)):
        lose = len(menge) - len(_getragen(menge, sk.d))
        if lose:
            raise RuntimeError('Skelett %s (%s): %d Balken schweben' % (name, titel, lose))
    log('  Skelett %d Balken, in Stufe 3 fallen %d (oberstes bei %.2f m), nichts schwebt' % (
        n, len(weg), oben(reihe[0])))
    spiel = lambda v: [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]
    zeilen = [json.dumps({'a': spiel(a), 'b': spiel(c), 'oben': i in weg})
              for i, (a, c) in enumerate(sk.balken)]
    # Teile, die bis zu einer Stufe ganz bleiben und dann auf einmal gehen (seit 2026-12-28,
    # Plattform des verstaerkten Wachturms): sk.ganz = {'steine': [{'knoten', 'staerke'}], ...}
    ganz = getattr(sk, 'ganz', None)
    zusatz = '' if ganz is None else ' "weg_je_stufe": %s,\n "weg_beim_bau": %s,\n "steine": %s,\n' % (
        json.dumps(ganz['weg_je_stufe']), json.dumps(ganz['weg_beim_bau']),
        json.dumps([dict(s, rang=i) for i, s in enumerate(ganz['steine'])]))
    pfad = os.path.join(MODELLE, 'buildings', name + '_skelett.json')
    with open(pfad, 'w', encoding='utf-8') as f:
        f.write('{"staerke": %s,\n%s "balken": [\n  %s\n ]\n}\n' % (sk.d, zusatz, ',\n  '.join(zeilen)))
    log('  geschrieben', pfad)
    return weg


def skelett_pruefen(name, sk, objs, weg):
    """Prueft, ob die Balken innen liegen (seit 2026-12-10, fuer die Module). Je Balken
    fuenf Punkte; von jedem gehen acht waagrechte Strahlen und einer nach oben. Treffen
    weniger als sechs die Huelle, liegt der Punkt draussen (oder in einer offenen Halle).
    'Zu nah' = die Balkenkante steckt in der Huelle (Abstand Achse-Flaeche < halbe Staerke):
    dort schaut der Balken in Stufe 1 und 2 aus der Wand. Nur Warnungen, kein Abbruch."""
    from mathutils.bvhtree import BVHTree
    pts, polys = [], []
    for o in objs:
        mw, n0 = o.matrix_world, len(pts)
        pts += [mw @ v.co for v in o.data.vertices]
        polys += [[n0 + i for i in p.vertices] for p in o.data.polygons]
    baum = BVHTree.FromPolygons(pts, polys)
    richtungen = [Vector((math.cos(2 * math.pi * k / 8), math.sin(2 * math.pi * k / 8), 0.0))
                  for k in range(8)] + [Vector((0, 0, 1))]
    draussen, nah = [], []
    for i, (a, c) in enumerate(sk.balken):
        n_aus, n_nah = 0, 0
        for t in (0.1, 0.3, 0.5, 0.7, 0.9):
            p = a.lerp(c, t)
            if p.z < 0.05:
                continue
            treffer = sum(1 for r in richtungen if baum.ray_cast(p, r, 40.0)[0] is not None)
            if treffer < 6:
                n_aus += 1
            gefunden = baum.find_nearest(p)
            if gefunden[0] is not None and gefunden[3] < sk.d / 2 - 0.01:
                n_nah += 1
        if n_aus >= 2:
            draussen.append(i)
        if n_nah:
            nah.append(i)
    fmt = lambda i: '#%d (%.2f %.2f %.2f)-(%.2f %.2f %.2f)%s' % (
        (i,) + tuple(sk.balken[i][0]) + tuple(sk.balken[i][1]) + (' oben' if i in weg else '',))
    log('  Skelettpruefung: %d Balken draussen, %d zu nah an der Huelle' % (len(draussen), len(nah)))
    for titel, liste in (('draussen', draussen), ('zu nah', nah)):
        for i in liste[:12]:
            log('    %s: %s' % (titel, fmt(i)))
        if len(liste) > 12:
            log('    %s: ... und %d weitere' % (titel, len(liste) - 12))


# Steinkreis der Ritualkammer: Reihenfolge, in der die Steine zerbrechen (vorn zuerst, der
# hohe Stein hinten links bleibt am laengsten), und wie viele je Stufe fehlen.
# STEINKREISE[modell] = Liste (Reihenfolge, dann gelten die Zahlen der Ritualkammer) oder
# {'folge': [...], 'weg_je_stufe': [4 Zahlen], 'weg_beim_bau': [4 Zahlen]} (seit 2026-12-10).
STEINKREISE = {}

# Arbeitseffekte (seit 2026-12-11): wo am Modell Rauch, Funken, Flammen, Staub, Lichtpunkte
# oder Blaetter entstehen, solange das Gebaeude arbeitet. Die Bau-Funktion meldet die Punkte
# mit effekt() neben dem Bauteil, zu dem sie gehoeren (Schornstein, Feuerschale, Beet); sie
# gehen als <modell>_effekte.json neben das GLB (Spielkoordinaten wie beim Skelett). Das Spiel
# zeichnet sie selbst (scripts/buildings/building_work_fx.gd), am Modell aendert sich nichts.
EFFEKT_ARTEN = ('rauch', 'funken', 'flamme', 'staub', 'licht', 'blatt', 'glanz')
EFFEKTE = {}            # Modellname -> Liste der Effektpunkte


def effekt(modell, art, ort, staerke=1.0, farbe=None):
    """Effektpunkt am Modell (Blender-Koordinaten). art aus EFFEKT_ARTEN, staerke = Groesse
    (1,0 = der Schornstein der Ausbildungshalle), farbe = (r, g, b) statt der Farbe der Art
    (Lichtpunkte in Gold, Violett oder Gruen; weisser Dampf statt Rauch)."""
    if art not in EFFEKT_ARTEN:
        raise RuntimeError('Effektart unbekannt: %s' % art)
    e = {'art': art, 'ort': tuple(float(v) for v in ort), 'staerke': float(staerke)}
    if farbe is not None:
        e['farbe'] = [round(float(v), 3) for v in farbe]
    EFFEKTE.setdefault(modell, []).append(e)


def effekte_schreiben(name):
    """Schreibt <name>_effekte.json neben das Modell."""
    zeilen = []
    for e in EFFEKTE[name]:
        x, y, z = e['ort']
        d = {'art': e['art'], 'ort': [round(x, 3), round(z, 3), round(-y, 3)],
             'staerke': round(e['staerke'], 3)}
        if 'farbe' in e:
            d['farbe'] = e['farbe']
        zeilen.append(json.dumps(d))
    pfad = os.path.join(MODELLE, 'buildings', name + '_effekte.json')
    with open(pfad, 'w', encoding='utf-8') as f:
        f.write('{"effekte": [\n  %s\n ]\n}\n' % ',\n  '.join(zeilen))
    log('  Effekte %d (%s), geschrieben %s' % (
        len(zeilen), ', '.join(sorted(set(e['art'] for e in EFFEKTE[name]))), pfad))


STEIN_FOLGE = ['stein_325', 'stein_215', 'stein_165', 'stein_15', 'stein_115', 'stele', 'stein_65']
STEINE_WEG_JE_STUFE = [0, 2, 4, 6]     # Zerstoerungsstufe 0..3
STEINE_WEG_BEIM_BAU = [6, 4, 2, 1]     # Baustufe 1..4


def steinkreis_schreiben(name, folge, objs):
    je_stufe, beim_bau = STEINE_WEG_JE_STUFE, STEINE_WEG_BEIM_BAU
    if isinstance(folge, dict):
        je_stufe = folge.get('weg_je_stufe', je_stufe)
        beim_bau = folge.get('weg_beim_bau', beim_bau)
        folge = folge['folge']
    if len(je_stufe) != 4 or len(beim_bau) != 4 or max(je_stufe + beim_bau) > len(folge):
        raise RuntimeError('Steinkreis %s: je Stufe/beim Bau brauchen je 4 Zahlen <= %d' % (name, len(folge)))
    namen = {o.name for o in objs}
    fehlt = [n for n in folge if n not in namen]
    if fehlt:
        raise RuntimeError('Steinkreis %s: Objekte fehlen: %s' % (name, fehlt))
    zeilen = [json.dumps({'knoten': n, 'rang': i}) for i, n in enumerate(folge)]
    pfad = os.path.join(MODELLE, 'buildings', name + '_skelett.json')
    with open(pfad, 'w', encoding='utf-8') as f:
        f.write('{"huelle_zerfaellt": false,\n "weg_je_stufe": %s,\n "weg_beim_bau": %s,\n'
                ' "steine": [\n  %s\n ]\n}\n' % (json.dumps(je_stufe),
                                               json.dumps(beim_bau), ',\n  '.join(zeilen)))
    log('  Steinkreis %d Steine, je Stufe fehlen %s, beim Bau %s' % (
        len(folge), je_stufe, beim_bau))
    log('  geschrieben', pfad)


def beschriften(ob):
    me = ob.data
    log('  %-10s %5d Dreiecke  Materialien: %s' % (
        ob.name, sum(len(p.vertices) - 2 for p in me.polygons), ', '.join(m.name for m in me.materials)))


# =============================================================================
# Feuerrammenwerkstatt  (Footprint 3 x 6, schmale Front, Eingang -Y)
# Sparsam wie die alten Gebaeude: wenige hundert Dreiecke, Details stecken in der Textur.
# =============================================================================

def ramme():
    HW = 1.2                 # halbe Hallenbreite (Wandlinie)
    YF = -2.7                # Giebelwand vorn
    YA = 1.55                # Mitte der runden Apsis hinten
    SOCKEL, WAND = 0.40, 2.02
    WR = 1.48                # Dach reicht so weit seitlich
    Z_TRAUFE, H_DACH = 1.60, 1.75
    TOR = 0.72

    def dach_z(x):
        f = max(0.0, 1 - (abs(x) / WR) ** 2)
        return Z_TRAUFE + H_DACH * f ** 1.3

    def umriss(r, tor=None, n=6):
        pfad = [(r, YF), (r, YA)] + [(r * math.cos(math.pi * i / n), YA + r * math.sin(math.pi * i / n))
                                     for i in range(1, n)] + [(-r, YA), (-r, YF)]
        if tor:
            pfad = [(tor, YF)] + pfad + [(-tor, YF)]
        return pfad

    b = Bau()
    wand(b, umriss(HW, tor=TOR), 0.0, SOCKEL, 'stein')
    wand(b, umriss(HW), SOCKEL, WAND, 'fachwerk', v_fit=True)
    for x, y in ((HW, YF), (-HW, YF), (HW, YA), (-HW, YA)):
        pfosten(b, x, y, 0.0, WAND + 0.04, 0.18, 'balken')

    # Giebel aus Brettern mit Rundbogentor
    tor_bogen = bogen(-TOR, TOR, 1.40, 0.42, 6)
    giebel = [(-HW, SOCKEL), (-TOR, SOCKEL)] + tor_bogen + [(TOR, SOCKEL), (HW, SOCKEL)]
    giebel += [(x, dach_z(x) - 0.02) for x in np.linspace(HW, -HW, 7)]
    poly(b, [(x, YF, z) for x, z in giebel], 'bretter', (0, -1, 0))

    # Torlaibung, dunkles Inneres, Glutschein der Esse
    tief = 0.5
    tor_pfad = [(-TOR, 0.0)] + tor_bogen + [(TOR, 0.0)]
    for (xa, za), (xb, zb) in zip(tor_pfad, tor_pfad[1:]):
        poly(b, [(xa, YF, za), (xb, YF, zb), (xb, YF + tief, zb), (xa, YF + tief, za)], 'dunkel')
    poly(b, [(x, YF + tief, z) for x, z in tor_pfad], 'dunkel', (0, -1, 0))
    poly(b, [(-TOR, YF, 0.01), (TOR, YF, 0.01), (TOR, YF + tief, 0.01), (-TOR, YF + tief, 0.01)],
         'dunkel', (0, 0, 1))
    poly(b, [(-0.45, YF + tief - 0.01, 0.10), (0.05, YF + tief - 0.01, 0.10),
             (0.05, YF + tief - 0.01, 0.55), (-0.45, YF + tief - 0.01, 0.55)], 'glut', (0, -1, 0))

    # Aufgeklappte Torfluegel (einfache Flaechen, das Brettermaterial ist beidseitig)
    for sx in (-1, 1):
        x0, x1 = sx * 0.80, sx * 1.45
        poly(b, [(x0, YF - 0.06, 0.0), (x1, YF - 0.06, 0.0), (x1, YF - 0.06, 1.5), (x0, YF - 0.06, 1.5)],
             'bretter', (0, -1, 0))

    # Rammbock als Giebelzier
    with trafo(b, Matrix.Translation((0, YF + 0.1, 2.2)) @ Matrix.Rotation(math.pi / 2, 4, 'X')):
        dreh(b, [(0.20, 0.0), (0.20, 0.62)], 'balken', seg=6)
        dreh(b, [(0.215, 0.60), (0.0, 0.84)], 'eisen', seg=6)
        dreh(b, [(0.215, 0.26), (0.215, 0.34)], 'eisen', seg=6)

    # Stammeszeichen = Farbmarker (keine Flagge): gross am Giebel, dazu hinten und an beiden
    # Langseiten, damit es aus jeder Kameradrehung zu sehen ist
    scheibe(b, (0, YF - 0.03, 2.85), 0.40, 'stamm_flamme', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (0, YA + HW + 0.03, 1.12), 0.36, 'stamm_flamme', (0, 1, 0), seg=10, uv_rund=True)
    for sx in (-1, 1):
        scheibe(b, (sx * (HW + 0.03), 0.3, 1.05), 0.36, 'stamm_flamme', (sx, 0, 0), seg=10, uv_rund=True)

    # Esse: der Schlund ist dunkel und russig. Bis 2026-12-10 lag dort Glut; das sah aus
    # wie ein mit Lava gefuellter Schornstein (Nutzervorgabe).
    with trafo(b, Matrix.Translation((-0.62, 0.9, 0))):
        dreh(b, [(0.30, 2.3), (0.27, 3.7)], 'stein', seg=8)
        dreh(b, [(0.27, 3.7)], 'dunkel', seg=8, deckel='oben')
    effekt('fireram_workshop', 'rauch', (-0.62, 0.9, 3.74))

    # Wasserfass und zwei Stammholz-Rollen
    with trafo(b, Matrix.Translation((1.12, -3.02, 0))):
        dreh(b, [(0.17, 0.0), (0.20, 0.25), (0.17, 0.5)], 'bretter', seg=6)
        dreh(b, [(0.17, 0.5)], 'dunkel', seg=6, deckel='oben')
    for x, z in ((1.38, 0.11), (1.38, 0.32)):
        with trafo(b, Matrix.Translation((x, -1.7, z)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')):
            dreh(b, [(0.11, 0.0), (0.11, 1.6)], 'balken', seg=6, deckel='beide')

    # Gewoelbtes Strohdach, hinten als Halbkuppel ueber der Apsis
    rad = [WR * math.sin(math.pi / 2 * i / 5) for i in range(6)]
    lang = [0.0]
    for i in range(1, len(rad)):
        lang.append(lang[-1] + math.hypot(rad[i] - rad[i - 1], dach_z(rad[i]) - dach_z(rad[i - 1])))
    t = kachel('stroh')
    y0 = YF - 0.3
    for sx in (-1, 1):
        for i in range(len(rad) - 1):
            a, c = rad[i] * sx, rad[i + 1] * sx
            pts = [(a, y0, dach_z(a)), (c, y0, dach_z(c)), (c, YA, dach_z(c)), (a, YA, dach_z(a))]
            uvs = [((y0 - YA) / t, lang[i] / t), ((y0 - YA) / t, lang[i + 1] / t),
                   (0, lang[i + 1] / t), (0, lang[i] / t)]
            if sx < 0:
                pts, uvs = pts[::-1], uvs[::-1]
            b.flaeche(pts, uvs, 'stamm_dach' if i == 0 else 'stroh')
    seg = 6
    for j in range(seg):
        w0, w1 = math.pi * j / seg, math.pi * (j + 1) / seg
        u0 = min(w0, math.pi - w0) * WR / t
        u1 = min(w1, math.pi - w1) * WR / t
        for i in range(len(rad) - 1):
            ra, rb = rad[i], rad[i + 1]
            p = lambda r, w: (r * math.cos(w), YA + r * math.sin(w), dach_z(r))
            if ra < 1e-6:
                b.flaeche([p(0, 0), p(rb, w0), p(rb, w1)],
                          [((u0 + u1) / 2, 0), (u0, lang[i + 1] / t), (u1, lang[i + 1] / t)], 'stamm_dach')
            else:
                b.flaeche([p(ra, w0), p(rb, w0), p(rb, w1), p(ra, w1)],
                          [(u0, lang[i] / t), (u0, lang[i + 1] / t), (u1, lang[i + 1] / t),
                           (u1, lang[i] / t)], 'stroh')

    # Innenskelett: Schwelle, Riegel und Rahm laufen knapp innerhalb der Wandlinie um,
    # Pfosten an vier Bindungen, an jeder Bindung ein Bundbalken und ein Sparrenpaar unter
    # dem gewoelbten Dach, First, Koenigspfosten vorn und drei Rippen unter der Halbkuppel.
    sk = Skelett()
    E = 0.13                         # Balkenachse so weit innerhalb der Huelle
    xi, yv, ri = HW - E, YF + E, HW - E
    Z_S, Z_M, Z_R = 0.08, 1.0, 1.92  # Schwelle, Riegel, Rahm (Wand endet bei 2,02)
    TP = TOR + 0.12                  # Torpfosten
    dz = lambda x: dach_z(x) - E - SKELETT_D / 2
    z_first = dz(0.0)
    bindung = [yv, -1.3, 0.1, YA]
    apsis = [(ri * math.cos(math.pi * k / 4), YA + ri * math.sin(math.pi * k / 4)) for k in range(5)]
    for sx in (-1, 1):
        for y in bindung:
            sk.kette([(sx * xi, y, 0.0), (sx * xi, y, Z_M), (sx * xi, y, Z_R)])
        sk.kette([(sx * TP, yv, 0.0), (sx * TP, yv, Z_M), (sx * TP, yv, 1.86)])
        for z in (Z_S, Z_M):
            sk.balken_neu((sx * xi, yv, z), (sx * TP, yv, z))
        for z in (Z_S, Z_M, Z_R):
            sk.kette([(sx * xi, y, z) for y in bindung])
        # Sparren der Bindungen: vom Rahm in drei Stuecken zum First
        for y in bindung:
            sk.kette([(sx * xi, y, Z_R)] + [(sx * x, y, dz(x)) for x in (0.75, 0.38)] + [(0.0, y, z_first)])
    for x, y in apsis[1:4]:
        sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    for z in (Z_S, Z_M, Z_R):
        sk.kette([(x, y, z) for x, y in apsis])
    for y in bindung:
        sk.balken_neu((-xi, y, Z_R), (xi, y, Z_R))
    sk.balken_neu((-TP, yv, 1.86), (TP, yv, 1.86))       # Torsturz
    sk.kette([(0.0, y, z_first) for y in bindung])        # First
    sk.balken_neu((0.0, yv, Z_R), (0.0, yv, z_first))    # Koenigspfosten im Giebel
    for k in (1, 2, 3):
        w = math.pi * k / 4
        sk.kette([(apsis[k][0], apsis[k][1], Z_R)]
                 + [(r * math.cos(w), YA + r * math.sin(w), dz(r)) for r in (0.75, 0.38)]
                 + [(0.0, YA, z_first)])
    SKELETTE['fireram_workshop'] = sk
    return b.objekt('fireram_workshop')


# =============================================================================
# Wachturm  (Footprint 2 x 2; Besatzung steht auf 4,75 m bei x = +-0,45)
# =============================================================================

TURM_PROFIL = [(0.98, 0.0), (0.98, 0.28), (0.84, 0.34), (0.80, 1.5), (0.72, 2.8), (0.66, 3.95)]


def turm_r(z):
    for (ra, za), (rb, zb) in zip(TURM_PROFIL[2:], TURM_PROFIL[3:]):
        if za <= z <= zb:
            return ra + (rb - ra) * (z - za) / (zb - za)
    return TURM_PROFIL[-1][0]


def turm():
    DECK_U, DECK_O, R_DECK = 4.45, 4.75, 1.04
    b = Bau()
    dreh(b, TURM_PROFIL, 'stein', seg=12)
    dreh(b, [(turm_r(1.94), 1.94), (turm_r(2.0) + 0.05, 2.0), (turm_r(2.06), 2.06)], 'stein', seg=12)

    # Holzkragen unter dem Deck, Deck, Bruestung mit sechs Pfosten
    dreh(b, [(turm_r(3.95), 3.95), (R_DECK, DECK_U)], 'bretter', seg=12)
    dreh(b, [(R_DECK, DECK_U), (R_DECK, DECK_O)], 'balken', seg=12)
    dreh(b, [(R_DECK, DECK_O)], 'bretter', seg=12, deckel='oben')
    dreh(b, [(1.0, DECK_O), (1.0, DECK_O + 0.45)], 'stamm_bruestung', seg=12)   # Farbkleckse
    for k in range(6):
        w = 2 * math.pi * k / 6 + math.pi / 6
        pfosten(b, 1.0 * math.cos(w), 1.0 * math.sin(w), DECK_O, DECK_O + 0.68, 0.09, 'balken')

    # Tuer mit dunkler Laibung
    yt = -(turm_r(0.9) + 0.012)
    tuer = [(-0.30, 0.34)] + bogen(-0.30, 0.30, 1.15, 0.30, 5) + [(0.30, 0.34)]
    rahmen = [(-0.38, 0.34)] + bogen(-0.38, 0.38, 1.15, 0.38, 5) + [(0.38, 0.34)]
    poly(b, [(x, yt + 0.004, z) for x, z in rahmen], 'dunkel', (0, -1, 0))
    poly(b, [(x, yt - 0.004, z) for x, z in tuer], 'bretter', (0, -1, 0))

    # Schiessscharten
    for w_grad, z in ((25, 2.65), (155, 2.65), (90, 3.1)):
        w = math.radians(w_grad)
        r = turm_r(z) + 0.008
        c, s = math.cos(w), math.sin(w)
        pts = [(r * c - s * hx, r * s + c * hx, z + hz) for hx, hz in
               ((-0.06, -0.24), (0.06, -0.24), (0.06, 0.24), (-0.06, 0.24))]
        poly(b, pts, 'dunkel', (c, s, 0))

    # Stammeszeichen = Farbmarker (keine Flagge): am Schaft und rundum an der Bruestung
    ze = 2.62
    scheibe(b, (0, -(turm_r(ze) + 0.03), ze), 0.30, 'stamm_auge', (0, -1, 0), seg=10, uv_rund=True)
    for k in range(4):
        w = math.pi * k / 2
        c, s = math.cos(w), math.sin(w)
        scheibe(b, (1.07 * c, 1.07 * s, DECK_O + 0.20), 0.25, 'stamm_auge', (c, s, 0), seg=10, uv_rund=True)

    # Innenskelett: sechs Pfosten folgen der Verjuengung des Schafts (die Tuer liegt zwischen
    # zweien), Ringbalken auf jeder Hoehe des Profils, je Geschoss eine schraege Strebe wie eine
    # Treppe, oben Streben unter dem Holzkragen, Deckring und zwei Deckbalken.
    sk = Skelett()
    E = 0.17
    ri = lambda z: turm_r(max(z, 0.34)) - E
    ebenen = [0.0, 1.5, 2.8, 3.95]
    winkel = [math.pi * k / 3 for k in range(6)]
    punkt = lambda w, z, r=None: ((ri(z) if r is None else r) * math.cos(w),
                                  (ri(z) if r is None else r) * math.sin(w), z)
    for w in winkel:
        sk.kette([punkt(w, z) for z in ebenen])
    for z in [0.08] + ebenen[1:]:
        sk.kette([punkt(w, z) for w in winkel + winkel[:1]])
    for k in range(3):
        sk.balken_neu(punkt(winkel[k], ebenen[k]), punkt(winkel[k + 1], ebenen[k + 1]))
    z_deck, r_deck = 4.57, R_DECK - 0.14
    for w in winkel:
        sk.balken_neu(punkt(w, ebenen[-1]), punkt(w, z_deck, r_deck))
    sk.kette([punkt(w, z_deck, r_deck) for w in winkel + winkel[:1]])
    for k in (0, 1):
        sk.balken_neu(punkt(winkel[k], z_deck, r_deck), punkt(winkel[k + 3], z_deck, r_deck))
    SKELETTE['watchtower'] = sk
    return b.objekt('watchtower')


# =============================================================================
# Ritualkammer  (Footprint 3 x 3)
# =============================================================================

def ritual():
    b = Bau()
    vorn = 1.5 * math.pi          # Eingang (-Y)
    luecke = math.radians(22)

    dreh(b, [(1.47, 0.0), (1.47, 0.12)], 'stein', seg=14)
    dreh(b, [(1.47, 0.12)], 'platten', seg=14, deckel='oben')

    # Ringmauer mit Durchlass vorn
    profil = [(1.46, 0.12), (1.46, 0.45), (1.27, 0.45), (1.27, 0.12)]
    a0, a1 = vorn + luecke - 2 * math.pi, vorn - luecke
    dreh(b, profil, 'stein', seg=10, a0=a0, a1=a1)
    for w, r in ((a0, -1), (a1, 1)):       # Stirnflaechen am Durchlass, Normale zur Luecke
        c, s = math.cos(w), math.sin(w)
        poly(b, [(rr * c, rr * s, z) for rr, z in profil], 'stein', (-s * r, c * r, 0))

    # Menhire, nach hinten hoeher, kantig wie Bruchstein. Jeder Stein und die Stele sind ein
    # eigenes Objekt: in den Bau- und Zerstoerungsstufen fehlen einzelne (Nutzervorgabe
    # 2026-12-07, Steinkreis statt Balkenskelett). STEIN_FOLGE: wer zuerst zerbricht.
    steine = []
    rng = np.random.default_rng(7)
    for w_grad, h in ((325, 1.50), (15, 1.72), (65, 1.95), (115, 1.95), (165, 1.72), (215, 1.50)):
        w = math.radians(w_grad)
        kipp = math.radians(rng.uniform(2, 6)) * (1 if rng.random() < 0.5 else -1)
        streck = [(rng.uniform(0.85, 1.15), rng.uniform(0.85, 1.15)) for _ in range(5)]
        m = (Matrix.Translation((1.0 * math.cos(w), 1.0 * math.sin(w), 0.08))
             @ Matrix.Rotation(w, 4, 'Z') @ Matrix.Rotation(kipp, 4, 'X')
             @ Matrix.Diagonal((0.7, 1.0, 1.0, 1.0)))
        bs = Bau()
        with trafo(bs, m):
            dreh(bs, [(0.21, 0.0), (0.15, h)], 'fels', seg=5, deckel='oben',
                 verzerr=lambda j, st=streck: st[j])
            if w_grad in (15, 165):    # Schild aussen, fuer die Kamera von der Seite
                scheibe(bs, (0.17, 0, 0.95), 0.19, 'stamm_spirale', (1, 0, 0), seg=10, uv_rund=True)
        steine.append(bs.objekt('stein_%d' % w_grad))

    # Stele hinten mit Stammeszeichen
    stele = [(-0.31, 0.10), (0.31, 0.10), (0.30, 1.50)] + \
        [(0.28 * math.cos(math.pi * i / 4), 1.50 + 0.30 * math.sin(math.pi * i / 4)) for i in range(1, 4)] + \
        [(-0.30, 1.50)]
    bs = Bau()
    with trafo(bs, Matrix.Translation((0, 1.12, 0))):
        prisma_xz(bs, stele, -0.11, 0.11, 'fels')
        scheibe(bs, (0, -0.135, 1.28), 0.29, 'stamm_spirale', (0, -1, 0), seg=10, uv_rund=True)
        scheibe(bs, (0, 0.135, 1.28), 0.29, 'stamm_spirale', (0, 1, 0), seg=10, uv_rund=True)
    steine.append(bs.objekt('stele'))
    STEINKREISE['ritual_chamber'] = STEIN_FOLGE

    # Altar: Stufe, Steintrommel mit violetter Glut, schwebende Kugel
    # Die Stufe traegt das Stammeszeichen: um die Trommel bleibt ein farbiger Ring sichtbar
    dreh(b, [(0.58, 0.12), (0.58, 0.22)], 'platten', seg=10)
    scheibe(b, (0, 0, 0.22), 0.58, 'stamm_spirale', (0, 0, 1), seg=10, uv_rund=True)
    dreh(b, [(0.40, 0.22), (0.36, 0.70), (0.44, 0.76), (0.30, 0.80)], 'fels', seg=8)
    dreh(b, [(0.30, 0.80)], 'violett', seg=8, deckel='oben')
    dreh(b, [(0.0, 1.08), (0.11, 1.14), (0.15, 1.25), (0.11, 1.36), (0.0, 1.42)], 'violett', seg=6)
    effekt('ritual_chamber', 'licht', (0, 0, 1.25), staerke=0.9, farbe=(0.78, 0.42, 1.0))

    # Runenkreis im Boden
    for k in range(8):
        w0 = 2 * math.pi * k / 8 + math.radians(6)
        w1 = 2 * math.pi * (k + 1) / 8 - math.radians(6)
        dreh(b, [(0.84, 0.125), (0.76, 0.125)], 'violett', seg=1, a0=w0, a1=w1)

    # Feuerschalen auf den Mauerenden
    for w in (a1 - math.radians(5), a0 + math.radians(5) + 2 * math.pi):
        with trafo(b, Matrix.Translation((1.365 * math.cos(w), 1.365 * math.sin(w), 0.45))):
            dreh(b, [(0.04, 0.0), (0.14, 0.12)], 'eisen', seg=6)
            dreh(b, [(0.13, 0.11)], 'violett', seg=6, deckel='oben')
    return [b.objekt('ritual_chamber')] + steine


# =============================================================================
# Holzstation  (Footprint 1 x 1, Eingang -Y)
# Der Vorrat sind echte Holzstapel-Sprites des Spiels auf vier Plaetzen bei +-0,28 m
# (WoodDepot._pile_slot_pos). Das Modell ist deshalb eine offene Holzlege ohne Dach:
# alles ueber den Plaetzen bliebe aus der Spielkamera vor den Stapeln haengen.
# =============================================================================

def holzstation():
    P, H = 0.44, 1.12              # Pfosten bei +-P, Hoehe
    KAPPE = 0.14                   # bemalte Pfostenkappe (Farbmarker)
    YW = 0.47                      # Rueckwand aus liegenden Staemmen
    rng = np.random.default_rng(14)
    b = Bau()

    # Spaene am Boden: unregelmaessiges Achteck, damit der Fleck nicht als Platte wirkt
    rand = [(0.60 * (1 + 0.12 * rng.uniform(-1, 1)), 2 * math.pi * (k + 0.5) / 8) for k in range(8)]
    poly(b, [(r * math.cos(w), r * math.sin(w), 0.012) for r, w in rand], 'spaene', (0, 0, 1))

    # Zwei Schwellen unter den Stapeln
    for y in (-0.28, 0.28):
        quader(b, (0, y, 0.03), (0.98, 0.09, 0.06), 'balken')

    # Pfosten, oben in Stammesfarbe gestrichen (mit Deckel, die Kamera sieht von oben)
    for x in (-P, P):
        for y in (-P, P):
            pfosten(b, x, y, 0.0, H - KAPPE, 0.09, 'balken')
            pfosten(b, x, y, H - KAPPE, H, 0.09, 'stamm_pfosten')
            poly(b, [(x - 0.045, y - 0.045, H), (x + 0.045, y - 0.045, H),
                     (x + 0.045, y + 0.045, H), (x - 0.045, y + 0.045, H)], 'stamm_pfosten', (0, 0, 1))

    # Riegel oben: an beiden Seiten und hinten (traegt das Schild)
    for x in (-P, P):
        quader(b, (x, 0, H - 0.22), (0.06, 2 * P + 0.02, 0.07), 'balken')
    quader(b, (0, YW, H - 0.22), (2 * P + 0.02, 0.06, 0.07), 'balken')

    # Rueckwand: drei liegende Staemme, Hirnholz an den Enden
    for i, (z, r, dx) in enumerate(((0.10, 0.10, 0.0), (0.29, 0.095, 0.04), (0.47, 0.09, -0.03))):
        x0, x1 = -0.52 + dx, 0.52 + dx
        rohr(b, [(x0, YW, z), (x1, YW, z)], r, 'rinde', seg=6, enden=False)
        for x, s in ((x0, -1), (x1, 1)):
            scheibe(b, (x, YW, z), r, 'hirnholz', (s, 0, 0), seg=6, uv_rund=True)

    # Stammeszeichen an der Querlatte, vorn und hinten
    zs = H - 0.44
    scheibe(b, (0, YW - 0.045, zs), 0.17, 'stamm_stapel', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (0, YW + 0.045, zs), 0.17, 'stamm_stapel', (0, 1, 0), seg=10, uv_rund=True)

    return b.objekt('wood_depot')


# =============================================================================
# Baeume  (Ursprung am Fuss des Stamms; das Spiel skaliert je Wachstumsstufe,
# Balance.TREE_TYPE_PARAMS.stage_scales). Low-Poly wie die alten Baeume (40-70
# Dreiecke), Groesse wie diese: Tanne 2,2 m, Laubbaum 2,5 m, Bambus 1,9 m.
# =============================================================================

def tri(b, a, c, d, mat, aussen):
    """Dreieck mit Box-UV, Normale zeigt von `aussen` weg (Punkt im Inneren)."""
    n = normale([a, c, d])
    mitte = (Vector(a) + Vector(c) + Vector(d)) / 3
    return poly(b, [a, c, d], mat, n if n.dot(mitte - Vector(aussen)) > 0 else -n)


def krone(b, ringe, seg, rng, mat, innen, rauh=0.0, z_rauh=0.0, spitze=None, unten=None,
          lappen=0.0):
    """Krone aus Ringen [(r, z), ...] von unten nach oben. Jeder Ring ist um einen halben
    Schritt gegen den vorigen gedreht und mit Dreiecken verbunden; rauh/z_rauh wuerfeln
    Radius und Hoehe jeder Ecke, damit Silhouette und Kronenkante nicht glatt werden.
    spitze = (x, y, z) schliesst oben, unten = (x, y, z) schliesst unten (Facher).
    lappen: die unterste Ecke haengt abwechselnd tiefer und hoeher (Kronenkante in Lappen)."""
    P = []
    for i, (r, z) in enumerate(ringe):
        ring = []
        for j in range(seg):
            w = 2 * math.pi * (j + 0.5 * (i % 2)) / seg
            rr = r * (1 + rauh * rng.uniform(-1, 1))
            zz = z + z_rauh * rng.uniform(-1, 1)
            if i == 0 and lappen:
                zz += lappen * (1 if j % 2 else -1) * rng.uniform(0.5, 1.0)
            ring.append((rr * math.cos(w), rr * math.sin(w), zz))
        P.append(ring)
    for i in range(len(P) - 1):
        a, c = P[i], P[i + 1]
        for j in range(seg):
            j1 = (j + 1) % seg
            if i % 2 == 0:      # oberer Ring liegt einen halben Schritt weiter
                tri(b, a[j], a[j1], c[j], mat, innen)
                tri(b, a[j1], c[j1], c[j], mat, innen)
            else:
                tri(b, a[j], a[j1], c[j1], mat, innen)
                tri(b, a[j], c[j1], c[j], mat, innen)
    if spitze is not None:
        for j in range(seg):
            tri(b, P[-1][j], P[-1][(j + 1) % seg], spitze, mat, innen)
    if unten is not None:
        for j in range(seg):
            tri(b, P[0][j], P[0][(j + 1) % seg], unten, mat, (unten[0], unten[1], unten[2] + 1.0))
    return P


def tanne():
    """Tanne: dicker Stamm (Nutzervorgabe 2026-12-06), zwei Nadelstufen."""
    rng = np.random.default_rng(11)
    b = Bau()
    dreh(b, [(0.15, 0.0), (0.12, 0.30), (0.09, 0.80)], 'rinde', seg=6)
    krone(b, [(0.52, 0.42), (0.27, 1.30)], 8, rng, 'nadeln', (0, 0, 0.9), rauh=0.08,
          z_rauh=0.04, unten=(0, 0, 0.58))
    krone(b, [(0.40, 1.12), (0.16, 1.85)], 8, rng, 'nadeln', (0, 0, 1.5), rauh=0.08,
          z_rauh=0.03, spitze=(0.02, -0.01, 2.2), unten=(0, 0, 1.28))
    return b.objekt('tree')


def laubbaum():
    """Laubbaum: leicht schiefer Stamm, Krone mit unregelmaessiger Kante (Nutzervorgabe
    2026-12-06: die alte Kronenkante war zu glatt)."""
    rng = np.random.default_rng(12)
    b = Bau()
    with trafo(b, Matrix.Rotation(math.radians(5), 4, 'Y')):
        dreh(b, [(0.19, 0.0), (0.13, 0.55), (0.11, 1.36)], 'rinde', seg=7)
    # 11 statt 9 Ecken je Ring und weniger Wuerfel (Nutzervorgabe 2026-12-06: rund 20 %
    # mehr Dreiecke, nicht ganz so kantig und unruhig), Kante bleibt leicht gelappt
    with trafo(b, Matrix.Translation((0.06, 0.0, 0.0))):
        krone(b, [(0.95, 1.02), (1.22, 1.42), (1.12, 1.90), (0.66, 2.30)], 11, rng, 'laub',
              (0, 0, 1.7), rauh=0.09, z_rauh=0.06, spitze=(0.05, 0.03, 2.5),
              unten=(0, 0, 1.30), lappen=0.09)
    return b.objekt('tree_leaf')


def bambus():
    """Bambushorst: vier duenne Rohre mit Blattfaechern, schmaler als der alte
    (Nutzervorgabe 2026-12-06, gut 1 m statt 1,6 m breit)."""
    rng = np.random.default_rng(13)
    b = Bau()
    t = kachel('bambusblatt')
    for k, (h, w_grad) in enumerate(((1.92, 20), (1.62, 120), (1.40, 230), (1.18, 300))):
        w = math.radians(w_grad)
        neig = math.radians(rng.uniform(4, 9))
        m = (Matrix.Translation((0.09 * math.cos(w), 0.09 * math.sin(w), 0))
             @ Matrix.Rotation(w, 4, 'Z') @ Matrix.Rotation(neig, 4, 'Y'))
        with trafo(b, m):
            dreh(b, [(0.040, 0.0), (0.032, h)], 'bambus', seg=4)
            # Blattfaecher: oben fuenf Blaetter, darunter zwei
            for z, n_bl, laenge in ((h, 5, 0.42), (h * 0.62, 2, 0.32)):
                a0 = rng.uniform(0, 2 * math.pi)
                for i in range(n_bl):
                    a = a0 + 2 * math.pi * i / n_bl + rng.uniform(-0.3, 0.3)
                    d = Vector((math.cos(a), math.sin(a), 0))
                    q = Vector((-d.y, d.x, 0))
                    fall = rng.uniform(0.10, 0.22)
                    fuss = Vector((0, 0, z))
                    breit = 0.075
                    pts = [fuss, fuss + d * laenge * 0.35 + q * breit + Vector((0, 0, 0.03)),
                           fuss + d * laenge + Vector((0, 0, -fall)),
                           fuss + d * laenge * 0.35 - q * breit + Vector((0, 0, 0.03))]
                    v0 = rng.uniform(0, 1)   # Mittelrippe der Kachel liegt bei u = 0,5
                    uvs = [(0.5, v0), (0.5 + breit / t, v0 + 0.35 * laenge / t),
                           (0.5, v0 + laenge / t), (0.5 - breit / t, v0 + 0.35 * laenge / t)]
                    poly(b, [tuple(p) for p in pts], 'bambusblatt', (0, 0, 1), uvs)
    return b.objekt('tree_bamboo', schweissen=False)


def palme():
    """Palme (Nutzervorgabe 2026-12-11, waechst nur auf Sand): schlanker, leicht gebogener
    Stamm mit Blattnarben, oben ein Schopf aus acht Wedeln (in der Mitte gefaltet, zur
    Spitze haengend) und drei Kokosnuesse. Etwas hoeher als der Laubbaum, viel schmaler
    im Stamm."""
    rng = np.random.default_rng(14)
    b = Bau()
    # Stamm: Ringe entlang einer gebogenen Achse, unten ausgestellt
    hoehe, seg = 2.30, 5
    achse = []
    for z, r in ((0.0, 0.165), (0.22, 0.115), (0.80, 0.100), (1.40, 0.088), (1.90, 0.078),
                 (hoehe, 0.085)):
        achse.append((Vector((0.34 * (z / hoehe) ** 2, 0.05 * math.sin(2.4 * z / hoehe), z)), r))
    t = kachel('palmstamm')
    ringe, s_weg = [], [0.0]
    for i, (p, r) in enumerate(achse):
        ringe.append([p + Vector((r * math.cos(2 * math.pi * (k + 0.5 * (i % 2)) / seg),
                                  r * math.sin(2 * math.pi * (k + 0.5 * (i % 2)) / seg), 0))
                      for k in range(seg)])
        if i:
            s_weg.append(s_weg[-1] + (p - achse[i - 1][0]).length)
    for i in range(len(ringe) - 1):
        for k in range(seg):
            k1 = (k + 1) % seg
            u0, u1 = k / seg * 0.6 / t, (k + 1) / seg * 0.6 / t
            b.flaeche([ringe[i][k], ringe[i][k1], ringe[i + 1][k1], ringe[i + 1][k]],
                      [(u0, s_weg[i] / t), (u1, s_weg[i] / t),
                       (u1, s_weg[i + 1] / t), (u0, s_weg[i + 1] / t)], 'palmstamm')
    kopf = achse[-1][0]
    # Schopf: Wedel als gefaltete Streifen; jeder steigt kurz an und haengt dann durch
    n_wedel = 8
    a0 = rng.uniform(0, 2 * math.pi)
    for i in range(n_wedel):
        a = a0 + 2 * math.pi * i / n_wedel + rng.uniform(-0.18, 0.18)
        lang = (1.10 if i % 2 == 0 else 0.92) * rng.uniform(0.94, 1.06)
        steig = (0.30 if i % 2 == 0 else 0.46) * rng.uniform(0.9, 1.1)
        fall = (0.62 if i % 2 == 0 else 0.34) * rng.uniform(0.9, 1.1)
        d = Vector((math.cos(a), math.sin(a), 0))
        q = Vector((-d.y, d.x, 0))
        v0 = rng.uniform(0, 1)
        rippe, links, rechts, vs = [], [], [], []
        for tt, breit in ((0.0, 0.035), (0.30, 0.21), (0.66, 0.17), (1.0, 0.0)):
            m = kopf + d * (0.04 + lang * tt) + Vector(
                (0, 0, 0.03 + steig * math.sin(math.pi * min(tt * 1.15, 1.0)) - fall * tt * tt))
            rippe.append(m)
            links.append(m + q * breit - Vector((0, 0, 0.42 * breit)))
            rechts.append(m - q * breit - Vector((0, 0, 0.42 * breit)))
            vs.append(v0 + lang * tt)
        for j in range(3):
            if j < 2:
                b.flaeche([rippe[j], links[j], links[j + 1], rippe[j + 1]],
                          [(0.5, vs[j]), (0.0, vs[j]), (0.0, vs[j + 1]), (0.5, vs[j + 1])], 'palmwedel')
                b.flaeche([rechts[j], rippe[j], rippe[j + 1], rechts[j + 1]],
                          [(1.0, vs[j]), (0.5, vs[j]), (0.5, vs[j + 1]), (1.0, vs[j + 1])], 'palmwedel')
            else:
                b.flaeche([rippe[j], links[j], rippe[j + 1]],
                          [(0.5, vs[j]), (0.0, vs[j]), (0.5, vs[j + 1])], 'palmwedel')
                b.flaeche([rechts[j], rippe[j], rippe[j + 1]],
                          [(1.0, vs[j]), (0.5, vs[j]), (0.5, vs[j + 1])], 'palmwedel')
    # Kokosnuesse unter dem Schopf (Oktaeder)
    for w_grad in (40, 170, 290):
        w = math.radians(w_grad)
        mitte = kopf + Vector((0.115 * math.cos(w), 0.115 * math.sin(w), -0.09))
        with trafo(b, Matrix.Translation(mitte)):
            dreh(b, [(0.0, -0.075), (0.07, 0.0), (0.0, 0.075)], 'kokos', seg=4)
    return b.objekt('tree_palm', schweissen=False)


# =============================================================================
# Bodendeko (seit 2026-12-11): Feldsteine. Das Spiel streut die drei Netze als MultiMesh
# (scripts/core/ground_decor.gd); es liest nur die Netze, nicht die Lage der Knoten.
# Ursprung am Boden, der Stein reicht ein Stueck darunter (Haenge).
# =============================================================================

def steine():
    objs = []
    for nr, (rx, ry, h, seg, schief) in enumerate(((0.30, 0.22, 0.20, 6, 0.06),
                                                   (0.21, 0.19, 0.24, 5, -0.04),
                                                   (0.36, 0.20, 0.13, 6, 0.03))):
        rng = np.random.default_rng(40 + nr)
        b = Bau()
        fx = [rng.uniform(0.82, 1.15) for _ in range(seg)]
        with trafo(b, Matrix.Scale(ry / rx, 4, Vector((0, 1, 0)))):
            ringe = [(rx * 1.00, -0.08), (rx * 1.06, h * 0.28), (rx * 0.66, h * 0.82)]
            P = []
            for i, (r, z) in enumerate(ringe):
                P.append([(r * fx[j] * math.cos(2 * math.pi * (j + 0.5 * (i % 2)) / seg) + schief * z / h,
                           r * fx[j] * math.sin(2 * math.pi * (j + 0.5 * (i % 2)) / seg),
                           z + rng.uniform(-0.02, 0.02) * (i > 0)) for j in range(seg)])
            innen = (0, 0, h * 0.3)
            for i in range(len(P) - 1):
                for j in range(seg):
                    j1 = (j + 1) % seg
                    if i % 2 == 0:
                        tri(b, P[i][j], P[i][j1], P[i + 1][j], 'kiesel', innen)
                        tri(b, P[i][j1], P[i + 1][j1], P[i + 1][j], 'kiesel', innen)
                    else:
                        tri(b, P[i][j], P[i][j1], P[i + 1][j1], 'kiesel', innen)
                        tri(b, P[i][j], P[i + 1][j1], P[i + 1][j], 'kiesel', innen)
            spitze = (schief, 0.02, h)
            for j in range(seg):
                tri(b, P[-1][j], P[-1][(j + 1) % seg], spitze, 'kiesel', innen)
        ob = b.objekt('stone_%d' % (nr + 1))
        ob.location = (0.9 * (nr - 1), 0, 0)
        objs.append(ob)
    return objs


# =============================================================================
# Ablauf
# =============================================================================

def leeren():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def masse(objs):
    pts = [o.matrix_world @ Vector(v) for o in objs for v in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    return lo, hi


def ausgeben(datei, objs):
    lo, hi = masse(objs)
    log('  Masse (Blender x, y, z): %.2f x %.2f x %.2f   von %s bis %s' % (
        hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, tuple(round(v, 2) for v in lo), tuple(round(v, 2) for v in hi)))
    for o in objs:
        beschriften(o)
    pfad = os.path.join(MODELLE, datei)
    bpy.ops.export_scene.gltf(filepath=pfad, export_format='GLB', export_yup=True,
                              export_apply=True, export_animations=False,
                              export_image_format='AUTO', export_cameras=False, export_lights=False)
    log('  geschrieben', pfad, os.path.getsize(pfad), 'Bytes')


def png_lesen(pfad):
    """Liest ein PNG, das png_schreiben geschrieben hat (8 bit RGB, ungefiltert)."""
    d = open(pfad, 'rb').read()
    i, idat, w, h = 8, b'', 0, 0
    while i < len(d):
        n, typ = struct.unpack('>I', d[i:i + 4])[0], d[i + 4:i + 8]
        if typ == b'IHDR':
            w, h = struct.unpack('>II', d[i + 8:i + 16])
        elif typ == b'IDAT':
            idat += d[i + 8:i + 8 + n]
        i += 12 + n
    roh = np.frombuffer(zlib.decompress(idat), dtype=np.uint8).reshape(h, 1 + w * 3)
    return roh[:, 1:].reshape(h, w, 3) / 255.0


# Vorschau in Stammesfarbe: dieselbe Rechnung wie shaders/tribe_emblem.gdshader
STAMM_FARBEN = {'blau': (0.35, 0.55, 1.0), 'rot': (1.0, 0.3, 0.25)}     # Unit.TRIBE_COLORS 0, 1
ZOOM_PX_JE_M = 22        # Standardzoom des Spiels (Boom 45): rund 22 Pixel je Meter


def _linear(c):
    c = np.asarray(c, dtype=float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _srgb(c):
    c = np.clip(c, 0, None)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def stammesfarbe_zeigen(ton):
    """Faerbt die stamm_-Materialien der Szene fuer die Vorschau wie das Spiel."""
    stamm = _linear(STAMM_FARBEN[ton])
    for m in bpy.data.materials:
        if not m.name.startswith('stamm_') or m.node_tree is None:
            continue
        kn = next((k for k in m.node_tree.nodes if k.type == 'TEX_IMAGE'), None)
        if kn is None:
            continue
        lin = _linear(png_lesen(os.path.join(TEX, MATERIAL[m.name][0] + '.png')))
        l = lin @ np.array([0.2126, 0.7152, 0.0722])
        gemalt = stamm * np.clip(l / 0.67, 0.0, 1.15)[..., None]
        pfad = os.path.join(VORSCHAU, '_farbe_%s_%s.png' % (m.name, ton))
        png_schreiben(pfad, _srgb(mische(lin, gemalt, glatt(0.40, 0.52, l))))
        kn.image = bpy.data.images.load(pfad, check_existing=False)


def vorschau(name, objs):
    """Bilder aus Blender (Workbench): vorn, hinten, spiel (Kamera wie im Spiel) in Blau,
    seite_rot in Rot, dazu zoom_sued / zoom_nord in der Pixelgroesse des Standardzooms
    (vierfach vergroessert). Am Boden der Footprint (dunkle Linie), daneben ein 1,44 m
    hoher Pfahl wie eine Einheit."""
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.light = 'STUDIO'
    sc.display.shading.color_type = 'TEXTURE'
    sc.display.shading.show_shadows = True
    sc.world = bpy.data.worlds.new('welt')
    sc.world.color = (0.30, 0.40, 0.30)
    fp = FOOTPRINT.get(name)
    p = Bau()
    px, py = (fp[0] / 2 + 0.35, -fp[1] / 2 + 0.5) if fp else (1.9, -1.0)
    quader(p, (px, py, 0.72), (0.08, 0.08, 1.44), 'dunkel')
    if fp:
        hx, hy, d = fp[0] / 2, fp[1] / 2, 0.03
        for mx, my, gx, gy in ((0, -hy, 2 * hx, d), (0, hy, 2 * hx, d), (-hx, 0, d, 2 * hy), (hx, 0, d, 2 * hy)):
            poly(p, [(mx - gx / 2, my - gy / 2, 0.006), (mx + gx / 2, my - gy / 2, 0.006),
                     (mx + gx / 2, my + gy / 2, 0.006), (mx - gx / 2, my + gy / 2, 0.006)], 'dunkel', (0, 0, 1))
    pfahl = p.objekt('pfahl')
    lo, hi = masse(objs)
    mitte = (lo + hi) / 2
    r = max((hi - lo).length / 2, 1.0)
    ton_jetzt = None
    for tag, az, el, ton, zoom in (('vorn', 25, 35, 'blau', False), ('hinten', 205, 30, 'blau', False),
                                   ('spiel', 0, 55, 'blau', False), ('zoom_sued', 0, 55, 'blau', True),
                                   ('seite_rot', 100, 35, 'rot', False), ('zoom_nord', 180, 55, 'rot', True)):
        if ton != ton_jetzt:
            stammesfarbe_zeigen(ton)
            ton_jetzt = ton
        _aufnahme(name, tag, az, el, zoom, mitte, r)
    VORSCHAU_RAHMEN[name] = (mitte, r)
    bpy.data.objects.remove(pfahl)


VORSCHAU_RAHMEN = {}


def _aufnahme(name, tag, az, el, zoom, mitte, r):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new('cam')
    co = bpy.data.objects.new('cam', cam)
    sc.collection.objects.link(co)
    sc.camera = co
    cam.type = 'ORTHO'
    cam.ortho_scale = r * 2.25
    sc.render.resolution_x = sc.render.resolution_y = (
        max(64, int(cam.ortho_scale * ZOOM_PX_JE_M)) if zoom else 720)
    a, e = math.radians(az), math.radians(el)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    co.location = mitte + d * r * 5
    co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    cam.clip_end = 500
    sc.render.filepath = os.path.join(VORSCHAU, '%s_%s.png' % (name, tag))
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co)
    if zoom:
        bild = bpy.data.images.load(sc.render.filepath, check_existing=False)
        bild.scale(bild.size[0] * 4, bild.size[1] * 4)
        bild.save()
        bpy.data.images.remove(bild)


def _balken_objekt(name, balken, d, mat):
    b = Bau()
    for a, c in balken:
        v = c - a
        if v.length < 1e-6:
            continue
        m = Matrix.Translation((a + c) / 2) @ v.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        with trafo(b, m):
            quader(b, (0, 0, 0), (d, d, v.length), mat)
    return b.objekt(name, schweissen=False)


def skelett_vorschau(name, objs, sk, weg):
    """Bilder des Innenskeletts (seit 2026-12-10): skelett_vorn / skelett_hinten mit der
    durchscheinender Huelle (Roentgenansicht), Balken der Stufe 3 (fallen weg) in Glut-Orange;
    skelett_stufe3 = was in Stufe 3 stehen bleibt, ohne Huelle; skelett_oben = Draufsicht."""
    mitte, r = VORSCHAU_RAHMEN[name]
    fest = _balken_objekt('sk_fest', [bk for i, bk in enumerate(sk.balken) if i not in weg], sk.d, 'balken')
    oben = _balken_objekt('sk_oben', [bk for i, bk in enumerate(sk.balken) if i in weg], sk.d, 'glut')
    sh = bpy.context.scene.display.shading
    sh.show_xray, sh.xray_alpha = True, 0.35
    _aufnahme(name, 'skelett_vorn', 25, 35, False, mitte, r)
    _aufnahme(name, 'skelett_hinten', 205, 30, False, mitte, r)
    _aufnahme(name, 'skelett_oben', 0, 89, False, mitte, r)
    sh.show_xray = False
    for o in objs:
        o.hide_render = True
    oben.hide_render = True
    _aufnahme(name, 'skelett_stufe3', 25, 35, False, mitte, r)
    for o in objs:
        o.hide_render = False
    bpy.data.objects.remove(fest)
    bpy.data.objects.remove(oben)


AUFTRAEGE = {
    'ramme': ('buildings/fireram_workshop.glb', ramme),
    'turm': ('buildings/watchtower.glb', turm),
    'ritual': ('buildings/ritual_chamber.glb', ritual),
    'stapel': ('buildings/wood_depot.glb', holzstation),
    'tanne': ('trees/tree.glb', tanne),
    'laub': ('trees/tree_leaf.glb', laubbaum),
    'bambus': ('trees/tree_bamboo.glb', bambus),
    'palme': ('trees/tree_palm.glb', palme),
    'steine': ('decor/stones.glb', steine),
}
GRUPPEN = {'alle': list(AUFTRAEGE), 'gebaeude': ['ramme', 'turm', 'ritual', 'stapel'],
           'baeume': ['tanne', 'laub', 'bambus', 'palme'], 'deko': ['steine']}


FOOTPRINT = {'ramme': (3, 6), 'turm': (2, 2), 'ritual': (3, 3), 'stapel': (1, 1)}

# =============================================================================
# Module (seit 2026-12-09): jedes weitere Gebaeude ist eine Datei modelle/<name>.py.
# Sie holt sich den Baukasten mit "from gebaeude_bauen import *" und meldet an, was sie
# mitbringt. Namen sind einmalig: wer einen vergebenen Namen anmeldet, bricht ab.
# =============================================================================

MODUL_AUFTRAEGE = {}      # Modulname -> Kurznamen seiner Auftraege
_modul = [None]


def _frei(name, wo):
    if name in wo:
        raise RuntimeError('Name schon vergeben: %s' % name)


def textur_neu(name, fn, kachel_m=1.0, leucht=0, beidseitig=False):
    """Eigene Textur samt gleichnamigem Material. fn(rng) -> Bild (N, N, 3), kachelbar.
    kachel_m = Meter je Wiederholung, leucht = glTF-Emission (Godot zeigt sie heller)."""
    _frei(name, TEXTUREN)
    _frei(name, MATERIAL)
    TEXTUREN[name] = fn
    MATERIAL[name] = (name, kachel_m, leucht, beidseitig)


def material_neu(name, textur, kachel_m=1.0, leucht=0, beidseitig=False):
    """Zweites Material auf einer vorhandenen Textur (andere Kachelgroesse, beidseitig ...)."""
    _frei(name, MATERIAL)
    MATERIAL[name] = (textur, kachel_m, leucht, beidseitig)


def zeichen_neu(name, glyphe):
    """Stammeszeichen als Rundschild (tex_zeichen). glyphe() -> bool-Feld ueber ZX, ZY
    (-1..1, y nach oben; das Schildfeld reicht bis Radius 0,70). name beginnt mit stamm_."""
    if not name.startswith('stamm_'):
        raise RuntimeError('Zeichen muessen stamm_... heissen: %s' % name)
    _frei(name, MATERIAL)
    ZEICHEN[name] = glyphe
    MATERIAL[name] = (name, 1.0, 0, False)


def anstrich_neu(name, fn, kachel_m=1.2, beidseitig=True):
    """Anstrich in Stammesfarbe. fn(rng) -> (Bild, Maske), am einfachsten mit
    _farbe_auf(rng, _basis('<grundtextur>'), maske). name beginnt mit stamm_."""
    if not name.startswith('stamm_'):
        raise RuntimeError('Anstriche muessen stamm_... heissen: %s' % name)
    _frei(name, MATERIAL)
    ANSTRICHE[name] = fn
    MATERIAL[name] = (name, kachel_m, 0, beidseitig)


def auftrag_neu(kurz, datei, fn, footprint=None):
    """Modell anmelden: kurz = Name auf der Befehlszeile, datei = 'buildings/<kind>.glb',
    fn() -> Objekt oder Liste, footprint = (Breite x, Tiefe y) in Metern laut balance.gd."""
    _frei(kurz, AUFTRAEGE)
    AUFTRAEGE[kurz] = (datei, fn)
    GRUPPEN['alle'].append(kurz)
    GRUPPEN['gebaeude'].append(kurz)
    if footprint:
        FOOTPRINT[kurz] = footprint
    MODUL_AUFTRAEGE.setdefault(_modul[0], []).append(kurz)


def module_laden():
    """Laedt modelle/*.py (auf der Werkbank nur PLUGIN). Ein kaputtes Modul bricht den
    Lauf ab: ein halbes Dorf soll nicht als fertig durchgehen."""
    if not os.path.isdir(MODULE) or PLUGIN == '-':
        return
    import importlib.util
    namen = sorted(f[:-3] for f in os.listdir(MODULE) if f.endswith('.py') and not f.startswith('_'))
    if PLUGIN:
        namen = [PLUGIN]
    for n in namen:
        _modul[0] = n
        spec = importlib.util.spec_from_file_location('modell_' + n, os.path.join(MODULE, n + '.py'))
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        log('Modul', n, '->', ', '.join(MODUL_AUFTRAEGE.get(n, [])) or 'keine Auftraege')
    _modul[0] = None


def main():
    module_laden()
    texturen_bauen()
    if VORSCHAU:
        os.makedirs(VORSCHAU, exist_ok=True)
    namen = MODUL_AUFTRAEGE.get(WAS) or GRUPPEN.get(WAS, [WAS])
    for n in namen:
        datei, fn = AUFTRAEGE[n]
        os.makedirs(os.path.dirname(os.path.join(MODELLE, datei)), exist_ok=True)
        os.makedirs(os.path.join(MODELLE, 'buildings'), exist_ok=True)
        log(n)
        leeren()
        objs = fn()
        if not isinstance(objs, list):
            objs = [objs]
        ausgeben(datei, objs)
        modell = os.path.splitext(os.path.basename(datei))[0]
        weg = None
        if modell in SKELETTE:
            weg = skelett_schreiben(modell, SKELETTE[modell])
            skelett_pruefen(modell, SKELETTE[modell], objs, weg)
        if modell in STEINKREISE:
            steinkreis_schreiben(modell, STEINKREISE[modell], objs)
        if modell in EFFEKTE:
            effekte_schreiben(modell)
        if VORSCHAU:
            vorschau(n, objs)
            if weg is not None:
                skelett_vorschau(n, objs, SKELETTE[modell], weg)
    log('fertig')


try:
    main()
except Exception:
    log(traceback.format_exc())
