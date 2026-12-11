"""Foersterei (forester): kleine Blockhuette mit Grasdach, davor ein Pflanzgarten.

Footprint 2 x 4 (schmale Front, Eingang -Y). Hinten die Huette aus liegenden Staemmen
auf einem niedrigen Feldsteinsockel (eine Stammlage hoch, an den Seiten ein schmaler
Absatz), die Giebelwaende stehen als Blockverband seitlich ueber (Hirnholz an den
Enden), darauf ein leicht gewoelbtes Grasdach (moos) mit Strohkappe am First
(stamm_dach), gefasst von zwei Traufstaemmen und Windbrettern, damit das gruene Dach
sich vom Gras der Karte abhebt. Auf dem Dach waechst nichts (Nutzervorgabe 2026-12-10).
Davor der Hof: links ein Hochbeet mit sechs Setzlingen in zwei Reihen (Tannen und Laub,
nach hinten groesser; sie nehmen nadeln und laub der Baeume des Kerns), daneben ein
Giessfass, rechts ein Stapel Pfaehle, links und vorn links ein Flechtzaun, der an der
Huettenecke anschliesst, mit bemaltem Torpfosten.
Farbmarker: stamm_baum (Tanne) an beiden Giebeln und beiden Seitenwaenden, stamm_dach am
First, stamm_pfosten als Kappe des Torpfostens. Das Schild vorn haengt an den
Windbrettern (vor dem Dachueberstand), damit die Spielkamera es ganz sieht.

Aus scripts/buildings/forester.gd:
  - Vier Arbeiterplaetze, die Braves verschwinden im Haus. Sie laufen zur Eingangszelle
    (Building.entrance_cell: bei 2 Zellen Breite liegt deren Mitte 0,5 m RECHTS der
    Gebaeudemitte, 0,5 m vor dem Footprint) und sind ab 1,2 m davor weg. Deshalb sitzt
    die Tuer rechts der Mitte, und die rechte Hofhaelfte bleibt als Weg frei.
  - Keine festen Positionen am Modell (keine Besatzung, keine Effekte); der Klickkoerper
    ist die Footprint-Box, die Infoleiste sitzt 4,4 m hoch.
  - Der Platzhalter zeigt Blockhuette und gruenes Dach; seine Baeumchen auf dem First
    waren laut Nutzer nur ein Debug-Merkmal und fehlen hier.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G

LAGEN = 6                 # Stammlagen je Kachel der Blockwand
LAGE = 0.265              # Hoehe einer Stammlage in Metern
BLOCK_H = LAGEN * LAGE    # eine Kachelhoehe
BLOCK_U = 1.6             # Meter je Kachel entlang der Wand


# --- Stammeszeichen: Tanne ----------------------------------------------------------

def zeichen_baum():
    def stufe(oben, unten, halb):
        return (ZY < oben) & (ZY > unten) & (np.abs(ZX) < halb * (oben - ZY) / (oben - unten))
    krone = stufe(0.64, 0.12, 0.31) | stufe(0.34, -0.26, 0.47)
    stamm = (np.abs(ZX) < 0.085) & (ZY <= -0.26) & (ZY > -0.56)
    return krone | stamm


zeichen_neu('stamm_baum', zeichen_baum)


# --- Texturen -----------------------------------------------------------------------

def tex_block(rng):
    """Blockwand: sechs liegende Staemme je Kachel, jeder rund schattiert (oben hell),
    Maserung und Risse laengs, in den Fugen dunkler Schatten und etwas Moos."""
    k = np.floor(YY * LAGEN).astype(int) % LAGEN
    t = YY * LAGEN - np.floor(YY * LAGEN)          # 0 = Oberkante des Stamms
    col = farbe(124, 94, 64) * (0.80 + 0.34 * rng.random((LAGEN, 1)))[k]
    col *= (1 + 0.13 * rausch(rng, 4, 80) + 0.05 * rausch(rng, 14, 150))[..., None]
    rund = np.sin(math.pi * t) ** 0.7
    col *= ((0.50 + 0.50 * rund) * (1 + 0.24 * (0.5 - t)))[..., None]
    riss = glatt(1.6, 2.3, rausch(rng, 5, 90))
    col = mische(col, farbe(44, 31, 21), riss * 0.7)
    for _ in range(4):        # Astaugen
        cx, cy = rng.random(), (rng.integers(0, LAGEN) + 0.5) / LAGEN
        dx = np.minimum(np.abs(XX - cx), 1 - np.abs(XX - cx))
        r = np.sqrt(dx ** 2 + ((YY - cy) * 1.6) ** 2)
        col = mische(col, farbe(50, 34, 22), glatt(0.035, 0.015, r) * 0.85)
    rand = np.minimum(t, 1 - t)
    col = mische(col, farbe(30, 22, 15), glatt(0.11, 0.03, rand) * 0.9)
    moos = glatt(0.16, 0.04, rand) * glatt(0.3, 1.3, rausch(rng, 12, 6))
    return mische(col, farbe(84, 98, 48), moos * 0.75)


def tex_beet(rng):
    """Pflanzbeet: dunkle Erde in zwei Saatreihen je Kachel (Daemme entlang v), Krumen
    und ein paar gruene Keimlinge auf den Daemmen."""
    col = np.ones((N, N, 3)) * farbe(92, 68, 47)
    col *= (1 + 0.14 * fbm(rng, 6, 4))[..., None]
    damm = 0.5 + 0.5 * np.cos(2 * math.pi * (XX * 2 + 0.03 * rausch(rng, 3, 6)))
    damm = glatt(0.15, 0.85, damm)
    col *= (0.52 + 0.66 * damm)[..., None]
    col = mische(col, farbe(132, 108, 78), glatt(1.6, 2.3, rausch(rng, 60)) * 0.6)
    keim = glatt(1.5, 2.1, rausch(rng, 44)) * glatt(0.55, 0.9, damm)
    col = mische(col, farbe(98, 116, 54), keim * 0.8)
    return col * (1 + 0.07 * rausch(rng, 130))[..., None]


textur_neu('foersterei_block', tex_block, kachel_m=BLOCK_U)
textur_neu('foersterei_beet', tex_beet, kachel_m=0.8)


# --- Bauteile -----------------------------------------------------------------------

def block(b, pts, richtung, quer):
    """Flaeche mit Blockwand-Textur: u laeuft entlang der Achse quer (0 = x, 1 = y),
    v mit der Hoehe, eine Stammlage je LAGE Meter."""
    poly(b, pts, 'foersterei_block', richtung, [(p[quer] / BLOCK_U, p[2] / BLOCK_H) for p in pts])


def stamm_y(b, x, z, y0, y1, r, seg=5):
    """Liegender Stamm entlang Y mit Hirnholz an beiden Enden (Ecken passen aufeinander)."""
    ring = [(x + r * math.sin(2 * math.pi * k / seg), z + r * math.cos(2 * math.pi * k / seg))
            for k in range(seg)]
    t = kachel('rinde')
    umf = 2 * math.pi * r / t
    for k in range(seg):
        (xa, za), (xb, zb) = ring[k], ring[(k + 1) % seg]
        poly(b, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], 'rinde',
             ((xa + xb) / 2 - x, 0, (za + zb) / 2 - z),
             [(k / seg * umf, y0 / t), ((k + 1) / seg * umf, y0 / t),
              ((k + 1) / seg * umf, y1 / t), (k / seg * umf, y1 / t)])
    rund = [(0.5 + 0.5 * math.sin(2 * math.pi * k / seg), 0.5 + 0.5 * math.cos(2 * math.pi * k / seg))
            for k in range(seg)]
    for y, s in ((y0, -1), (y1, 1)):
        poly(b, [(px, y, pz) for px, pz in ring], 'hirnholz', (0, s, 0), list(rund))


def tanne_klein(b, x, y, z0, h, r, w=0.0, stufen=2):
    """Tannensetzling oder Dachtanne: ein bis drei Nadelkegel, sitzt ohne Stamm auf."""
    with trafo(b, Matrix.Translation((x, y, z0)) @ Matrix.Rotation(w, 4, 'Z')):
        if stufen == 1:
            dreh(b, [(r, 0.0), (0.0, h)], 'nadeln', seg=5)
        elif stufen == 2:
            dreh(b, [(r, 0.0), (0.0, 0.68 * h)], 'nadeln', seg=5)
            dreh(b, [(0.68 * r, 0.40 * h), (0.0, h)], 'nadeln', seg=5)
        else:
            dreh(b, [(r, 0.0), (0.0, 0.52 * h)], 'nadeln', seg=5)
            dreh(b, [(0.76 * r, 0.29 * h), (0.0, 0.78 * h)], 'nadeln', seg=5)
            dreh(b, [(0.52 * r, 0.57 * h), (0.0, h)], 'nadeln', seg=5)


def laub_klein(b, x, y, z0, h, r, w=0.0):
    """Laubsetzling: gedrungener Busch aus zwei Kegeln, dickste Stelle im unteren Drittel."""
    with trafo(b, Matrix.Translation((x, y, z0)) @ Matrix.Rotation(w, 4, 'Z')):
        dreh(b, [(0.0, 0.0), (r, 0.32 * h), (0.0, h)], 'laub', seg=5)


# --- Modell -------------------------------------------------------------------------

def foersterei():
    XW = 0.64                 # Seitenwand
    XS = 0.77                 # so weit stehen die Giebelwaende seitlich ueber
    YV, YH = -0.45, 1.78      # Giebelwand vorn / hinten (Aussenseite)
    DICK = 0.26               # Staerke der Giebelwaende (eine Stammdicke)
    DACH = [(0.0, 2.35), (0.40, 2.03), (0.80, 1.30)]     # First -> Knick -> Traufe
    DY0, DY1 = -0.57, 1.84    # Dach vorn / hinten
    SOCKEL = LAGE             # Feldsteinsockel: so hoch wie die unterste Stammlage
    BEET_H = 0.13
    rng = np.random.default_rng(31)

    def dach_z(x):
        x = abs(x)
        for (xa, za), (xb, zb) in zip(DACH, DACH[1:]):
            if x <= xb + 1e-9:
                return za + (zb - za) * (x - xa) / (xb - xa)
        return DACH[-1][1]

    zw = dach_z(XW) - 0.012   # Oberkante Seitenwand
    zs = dach_z(XS) - 0.012   # Oberkante der ueberstehenden Enden

    b = Bau()

    # Hof: festgetretene Erde mit Spaenen, kein Rechteck
    poly(b, [(-1.0, -1.98, 0.012), (0.25, -2.0, 0.012), (0.98, -1.90, 0.012), (1.0, -0.62, 0.012),
             (0.30, -0.40, 0.012), (-1.0, -0.40, 0.012)], 'spaene', (0, 0, 1))

    # Feldsteinsockel (hellt die dunkle Huette auf, bindet sie an die Steinbauten des
    # Dorfs): so breit wie die Giebelwaende samt Ueberstand, an den Seitenwaenden bleibt
    # davon ein schmaler Absatz stehen
    wand(b, [(-XS, YV), (XS, YV), (XS, YH), (-XS, YH), (-XS, YV)], 0.0, SOCKEL, 'stein')
    for sx in (-1, 1):
        poly(b, [(sx * XW, YV + DICK, SOCKEL), (sx * XS, YV + DICK, SOCKEL),
                 (sx * XS, YH - DICK, SOCKEL), (sx * XW, YH - DICK, SOCKEL)], 'stein', (0, 0, 1))

    # Blockhuette: zwei Giebelwaende, die seitlich ueberstehen, dazwischen die Seitenwaende
    giebel = [(-XS, SOCKEL), (XS, SOCKEL), (XS, zs), (DACH[1][0], DACH[1][1] - 0.012),
              (0.0, DACH[0][1] - 0.012), (-DACH[1][0], DACH[1][1] - 0.012), (-XS, zs)]
    for ya, yi, r in ((YV, YV + DICK, -1), (YH, YH - DICK, 1)):
        block(b, [(x, ya, z) for x, z in giebel], (0, r, 0), 0)
        for sx in (-1, 1):
            # Stirnseite: eine Saeule Hirnholz, ein Stammende je Lage
            poly(b, [(sx * XS, ya, SOCKEL), (sx * XS, yi, SOCKEL), (sx * XS, yi, zs), (sx * XS, ya, zs)],
                 'hirnholz', (sx, 0, 0), [(0, 1), (1, 1), (1, zs / LAGE), (0, zs / LAGE)])
            # Rueckseite des Ueberstands
            block(b, [(sx * XW, yi, SOCKEL), (sx * XS, yi, SOCKEL), (sx * XS, yi, zs), (sx * XW, yi, zw)],
                  (0, -r, 0), 0)
    for sx in (-1, 1):
        block(b, [(sx * XW, YV + DICK, SOCKEL), (sx * XW, YH - DICK, SOCKEL),
                  (sx * XW, YH - DICK, zw), (sx * XW, YV + DICK, zw)], (sx, 0, 0), 1)

    # Tuer rechts der Mitte (die Eingangszelle liegt 0,5 m rechts): dunkler Rahmen, Brettertuer
    poly(b, [(-0.11, YV - 0.008, 0.0), (0.55, YV - 0.008, 0.0), (0.55, YV - 0.008, 1.555),
             (-0.11, YV - 0.008, 1.555)], 'dunkel', (0, -1, 0))
    poly(b, [(-0.05, YV - 0.016, 0.0), (0.49, YV - 0.016, 0.0), (0.49, YV - 0.016, 1.50),
             (-0.05, YV - 0.016, 1.50)], 'bretter', (0, -1, 0))

    # Grasdach, am First die Strohkappe mit der Bogenlinie in Stammesfarbe
    dach_first(b, DACH, DY0, DY1, mat='moos', first_m=0.34)
    # Windbretter an beiden Giebeln und Traufstaemme: fassen das Gruen braun ein
    for y, r in ((DY0 - 0.004, -1), (DY1 + 0.004, 1)):
        for sx in (-1, 1):
            for (xa, za), (xb, zb) in zip(DACH, DACH[1:]):
                poly(b, [(sx * xa, y, za + 0.02), (sx * xb, y, zb + 0.02),
                         (sx * xb, y, zb - 0.12), (sx * xa, y, za - 0.12)], 'balken', (0, r, 0))
    # Traufstaemme: hinten stehen sie knapp vor dem Windbrett (Hirnholz bleibt frei)
    for sx in (-1, 1):
        stamm_y(b, sx * 0.79, DACH[-1][1] - 0.01, DY0 - 0.07, DY1 + 0.01, 0.058)

    # Stammeszeichen: an beiden Giebeln und an beiden Seitenwaenden (unter der Traufe).
    # Vorn haengt das Schild an den Windbrettern, also vor dem Dachueberstand: an der
    # Wand darunter verdeckte das Windbrett aus der Spielkamera den oberen Rand.
    scheibe(b, (0.0, DY0 - 0.034, 1.94), 0.33, 'stamm_baum', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (0.0, YH + 0.03, 1.60), 0.34, 'stamm_baum', (0, 1, 0), seg=10, uv_rund=True)
    for sx in (-1, 1):
        scheibe(b, (sx * (XW + 0.03), 0.66, 0.62), 0.29, 'stamm_baum', (sx, 0, 0), seg=10, uv_rund=True)

    # Keine Baeume auf dem Dach (Nutzervorgabe 2026-12-10: die Baeumchen des Platzhalters
    # waren nur ein Debug-Merkmal). Erkennungszeichen sind Grasdach, Beet und Zeichen.

    # Hochbeet links im Hof: Rahmen aus einem Stamm, Erde in zwei Saatreihen
    bx0, bx1, by0, by1 = -0.92, -0.12, -1.88, -0.82
    for pts, r, quer in (
            ([(bx0, by0), (bx1, by0)], (0, -1, 0), 0), ([(bx0, by1), (bx1, by1)], (0, 1, 0), 0),
            ([(bx0, by0), (bx0, by1)], (-1, 0, 0), 1), ([(bx1, by0), (bx1, by1)], (1, 0, 0), 1)):
        (xa, ya), (xb, yb) = pts
        poly(b, [(xa, ya, 0.0), (xb, yb, 0.0), (xb, yb, BEET_H), (xa, ya, BEET_H)], 'foersterei_block', r,
             [((xa, ya)[quer] / BLOCK_U, 0.0), ((xb, yb)[quer] / BLOCK_U, 0.0),
              ((xb, yb)[quer] / BLOCK_U, 1.0 / LAGEN), ((xa, ya)[quer] / BLOCK_U, 1.0 / LAGEN)])
    u = lambda x: (x - bx0) / 0.8 + 0.25          # Daemme bei x = bx0 + 0,2 und + 0,6
    poly(b, [(bx0, by0, BEET_H), (bx1, by0, BEET_H), (bx1, by1, BEET_H), (bx0, by1, BEET_H)],
         'foersterei_beet', (0, 0, 1),
         [(u(bx0), by0 / 0.8), (u(bx1), by0 / 0.8), (u(bx1), by1 / 0.8), (u(bx0), by1 / 0.8)])

    # Setzlinge: links Tannen, rechts Laub, nach hinten groesser
    xt, xl = bx0 + 0.2, bx0 + 0.6
    for i, (y, ht, hl) in enumerate(((-1.70, 0.34, 0.27), (-1.36, 0.52, 0.38), (-1.01, 0.72, 0.50))):
        tanne_klein(b, xt + rng.uniform(-0.02, 0.02), y + rng.uniform(-0.03, 0.03), BEET_H,
                    ht, 0.11 + 0.08 * i / 2, w=rng.uniform(0, 1.2), stufen=1 if i == 0 else 2)
        laub_klein(b, xl + rng.uniform(-0.02, 0.02), y + rng.uniform(-0.03, 0.03), BEET_H,
                   hl, 0.115 + 0.055 * i / 2, w=rng.uniform(0, 1.2))
    # Arbeitseffekt: ueber dem Beet treiben Blaetter und gruene Lichtpunkte (die Foersterei
    # zieht ihre Setzlinge mit Mana)
    bm = ((bx0 + bx1) / 2, (by0 + by1) / 2)
    effekt('forester', 'blatt', (bm[0], bm[1], 0.45), staerke=1.0)
    effekt('forester', 'licht', (bm[0], bm[1], 0.30), staerke=0.7, farbe=(0.55, 1.0, 0.40))

    # Giessfass zwischen Beet und Wand, links der Tuer
    with trafo(b, Matrix.Translation((-0.42, -0.63, 0.0))):
        dreh(b, [(0.13, 0.0), (0.16, 0.24), (0.13, 0.48)], 'bretter', seg=5)
        dreh(b, [(0.13, 0.44)], 'dunkel', seg=5, deckel='oben')

    # Flechtzaun um den Pflanzgarten (schliesst hinten an der Huettenecke an, links und
    # vorn links), Torpfosten mit bemalter Kappe
    wand(b, [(-XS, YV - 0.02), (-0.99, YV - 0.02), (-0.99, -1.96), (-0.06, -1.96)], 0.0, 0.36, 'flechtwerk')
    pfosten(b, -0.99, -1.96, 0.0, 0.46, 0.08, 'balken')
    poly(b, [(-1.03, -2.0, 0.46), (-0.95, -2.0, 0.46), (-0.95, -1.92, 0.46), (-1.03, -1.92, 0.46)],
         'balken', (0, 0, 1))
    pfosten(b, -0.04, -1.96, 0.0, 0.42, 0.09, 'balken')
    pfosten(b, -0.04, -1.96, 0.42, 0.58, 0.09, 'stamm_pfosten')
    poly(b, [(-0.085, -2.005, 0.58), (0.005, -2.005, 0.58), (0.005, -1.915, 0.58), (-0.085, -1.915, 0.58)],
         'stamm_pfosten', (0, 0, 1))

    # Stapel Pfaehle rechts im Hof: drei nebeneinander, zwei Lagen; die Pfaehle stecken in
    # der Textur (Blockwand quer genommen), an den Enden Hirnholz
    hx, hy, hz = 0.18, 0.52, 0.24
    with trafo(b, Matrix.Translation((0.76, -1.36, 0.0)) @ Matrix.Rotation(math.radians(-5), 4, 'Z')):
        poly(b, [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)], 'foersterei_block', (0, 0, 1),
             [(-hy / 0.9, 0.0), (-hy / 0.9, 3.0 / LAGEN), (hy / 0.9, 3.0 / LAGEN), (hy / 0.9, 0.0)])
        for sx in (-1, 1):
            poly(b, [(sx * hx, -hy, 0.0), (sx * hx, hy, 0.0), (sx * hx, hy, hz), (sx * hx, -hy, hz)],
                 'foersterei_block', (sx, 0, 0),
                 [(-hy / 0.9, 0.0), (hy / 0.9, 0.0), (hy / 0.9, 2.0 / LAGEN), (-hy / 0.9, 2.0 / LAGEN)])
        for sy in (-1, 1):
            poly(b, [(-hx, sy * hy, 0.0), (hx, sy * hy, 0.0), (hx, sy * hy, hz), (-hx, sy * hy, hz)],
                 'hirnholz', (0, sy, 0), [(0, 0), (3, 0), (3, 2), (0, 2)])

    # Innenskelett (nur die Huette; Beet, Fass, Zaun und Pfaehle zerfallen mit der Huelle):
    # Schwelle auf dem Sockel, vier Eckpfosten, Rahm unter dem Dach, ein Tuerpfosten, zwei
    # Bundpfosten in der Mitte der Seitenwaende, drei Sparrenpaare (Giebel und Mitte), die dem
    # Dachknick folgen, First und an den Giebeln je ein Koenigspfosten.
    sk = Skelett()
    E = 0.13                          # Balkenachse so weit innerhalb der Wand
    xi, yv, yh = XW - E, YV + E, YH - E
    ym = (yv + yh) / 2

    def dach_innen(x):                # Dachprofil, um 0,15 m nach innen versetzt
        z = 9.0
        for (xa, za), (xb, zb) in zip(DACH, DACH[1:]):
            dx, dz = xb - xa, zb - za
            n = math.hypot(dx, dz)
            ox, oz = xa + 0.15 * dz / n, za - 0.15 * dx / n
            z = min(z, oz + dz / dx * (x - ox))
        return z

    Z_S = SOCKEL + 0.08               # Schwelle liegt auf dem Feldsteinsockel
    Z_R = dach_innen(xi) - 0.02       # Rahm, so hoch wie das steile Dach ueber der Wand zulaesst
    x_knick = 0.28                    # Sparren knicken mit dem Dach
    z_first = dach_innen(0.0)
    ecken = [(-xi, yv), (xi, yv), (xi, yh), (-xi, yh)]
    for x, y in ecken:
        sk.kette([(x, y, 0.0), (x, y, Z_S), (x, y, Z_R)])
    for z in (Z_S, Z_R):
        sk.kette([(x, y, z) for x, y in ecken + ecken[:1]])
    sk.balken_neu((-0.20, yv, Z_S), (-0.20, yv, Z_R))     # Tuerpfosten links der Tuer
    for sx in (-1, 1):
        sk.balken_neu((sx * xi, ym, Z_S), (sx * xi, ym, Z_R))   # Bundpfosten unter dem mittleren Paar
    for y in (yv, ym, yh):
        for sx in (-1, 1):
            sk.kette([(sx * xi, y, Z_R), (sx * x_knick, y, dach_innen(x_knick)), (0.0, y, z_first)])
    sk.kette([(0.0, y, z_first) for y in (yv, ym, yh)])     # First
    for y in (yv, yh):
        sk.balken_neu((0.0, y, Z_R), (0.0, y, z_first))     # Koenigspfosten im Giebel
    SKELETTE['forester'] = sk

    return b.objekt('forester')


auftrag_neu('foersterei', 'buildings/forester.glb', foersterei, footprint=(2, 4))
