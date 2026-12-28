"""Saegewerk (buildings/sawmill.glb): hier schneiden Braves aus Holz Bretter
(Nutzervorgabe 2026-12-20: Sawmill kostet 12 Holz, vier Arbeitsplaetze).

Footprint 7 x 7 m (Nutzervorgabe 2026-12-20 abends: groesser, knapp unter dem Feuertempel
mit 8 x 8). Die Halle von vorher (6 x 4) steht gleichmaessig um S = 1,15 vergroessert im
hinteren Teil, davor liegt ein Holzplatz (verlaengerte Schienen, Stammholz-Polter rechts,
Saegebock links). Eingang nach -Y.

Aufbau (von links nach rechts, wie die Standardkamera es von Sueden sieht):
  - Vorn links ein Stapel fertiger Bretter (helles, frisch gesaegtes Holz auf Stapellatten).
  - Ein offener Bretterschuppen mit Pultdach: Rueckwand und linke Wand aus Brettern, rechts
    eine halbe Wand, vorn offen. Das Dach steigt nach vorn an (vorn 3,40 m, hinten 2,40 m)
    und endet vorn erst bei y = -0,30: so bleibt das Gatter aus der Spielkamera (55 Grad
    von Sueden) bis zum Gatterhaupt sichtbar. Ein Satteldach haette es bis auf 0,5 m
    verdeckt.
  - Im Schuppen eine Gattersaege (Bundgatter, gerade Blaetter, keine Kreissaege): zwei
    Gattersaeulen mit Gatterhaupt und Streben, darin der Gatterrahmen mit vier senkrechten
    Blaettern. Davor laeuft ein Blochwagen auf zwei Schienen, auf seinen zwei Lagerboecken
    ein Stamm, dessen Vorderende kurz vor den Blaettern liegt; vor und hinter dem Gatter je
    eine Speisewalze zwischen den Streben, hinter dem Gatter Schnittware auf den Schienen.
  - Der Antrieb liegt rechts vom Gatter: eine Welle quer zur Front (laengs Y) mit dem
    Schwungrad vorn (zur Kamera) und einer Kurbel hinten am Gatter. Von der Kurbel geht die
    Pleuelstange senkrecht hoch zum Treibarm des Gatterrahmens. Am Schwungrad greift auf
    der Rueckseite die Pleuelstange der Dampfmaschine an: liegender Zylinder mit
    Schieberkasten auf einem Steinbett, Kreuzkopf, Kolbenstange.
  - Rechts hinten der stehende Kessel auf gemauertem Feuerkasten (Feuertuer mit Glut nach
    Sueden), Dampfrohr aus Kupfer zum Schieberkasten, Schornstein bis 4,30 m (unter der
    Infoleiste), rund mit zwoelf Ecken wie an der Dampfhalle (seit 2026-12-28, vorher
    sechs), Kranz aus Kupfer, dunkler Schlund ohne Glut. Nach dem Vergroessern endet
    er bei 4,77 m, knapp unter dem Feuertempel (4,95 m).
  - Vorn rechts ein Wasserfass, hinten links ein Haufen Saegespaene.

Animation (seit 2026-12-20 abends): die bewegten Teile sind eigene Objekte, alle mit
Ursprung im Modellursprung (die Huelle zerfaellt im Netzraum, building_skeleton.gd):
  saege_gatter         Gatterrahmen, Blaetter, Treibarm (hebt und senkt sich)
  saege_welle          Welle, Kurbel, Schwungrad (dreht um die Achse laengs Y)
  saege_pleuel_gatter  Pleuel von der Kurbel zum Treibarm
  saege_kreuzkopf      Kreuzkopf und Kolbenstange (laeuft laengs X)
  saege_pleuel_dampf   Pleuel vom Schwungrad zum Kreuzkopf
  saege_stamm          Stamm auf dem Blochwagen (seit 2026-12-21; faehrt laengs +Y durch
                       das Gatter, Weg STAMM_WEG, in der Startstellung gebaut)
  saege_wagen          Blochwagen mit Raedern, Lagerboecken und Rungen (faehrt mit, aber
                       nur WAGEN_WEG weit, dann bleibt er vor der Speisewalze stehen)
Das Spiel (scripts/buildings/sawmill_look.gd) rechnet die Kurbeltriebe aus den Massen hier
nach: Welle (XC, ZC), Kurbel KR bei KW0, Treibarm-Gelenk (XC, ZA - 0,05), Dampfkurbel KRD
bei KWD0, Kreuzkopf XK auf der Hoehe ZC.

Farbmarker: Rundschild stamm_saege (gerade Handsaege) vorn am Kessel, an der linken Wand,
an der Rueckwand und rechts am Kessel (leicht nach Suedosten gedreht); dazu das Stirnbrett
unter der Dachvorderkante als stamm_bruestung (Farbkleckse wie an der Turmbruestung).
Kein stamm_dach: ein Pultdach hat keinen First.

Arbeitseffekte (effekt()): Rauch aus dem Schornstein, weisser Dampf am Schieberkasten,
Saegestaub, wo die Blaetter in den Stamm gehen.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: gerade Handsaege -------------------------------------------------

def zeichen_saege():
    """Gerade Saege mit grossen Zaehnen und Griff mit Loch. Volle Flaechen, bei 64 px
    bleibt nur die Silhouette."""
    x0, x1 = -0.62, 0.30
    t = (ZX - x0) / (x1 - x0)
    blatt = (ZX > x0) & (ZX < x1) & (ZY > -0.06) & (ZY < 0.10 + 0.12 * t)
    zahn = ((ZX - x0) / 0.115) % 1.0
    zaehne = (ZX > x0) & (ZX < x1) & (ZY <= -0.06) & (ZY > -0.06 - 0.14 * (1 - zahn))
    griff = ((ZX - 0.44) / 0.17) ** 2 + ((ZY - 0.04) / 0.27) ** 2 < 1.0
    loch = ((ZX - 0.46) / 0.07) ** 2 + ((ZY - 0.07) / 0.13) ** 2 < 1.0
    return blatt | zaehne | (griff & ~loch)


zeichen_neu('stamm_saege', zeichen_saege)


# --- Texturen ---------------------------------------------------------------------------

def tex_stahl(rng):
    """Blankes Saegeblatt- und Kolbenstangeneisen, heller als 'eisen'."""
    col = np.ones((N, N, 3)) * farbe(150, 154, 160)
    return col * (1 + 0.06 * rausch(rng, 90, 8) + 0.04 * rausch(rng, 160))[..., None]


def tex_kupfer(rng):
    col = np.ones((N, N, 3)) * farbe(168, 96, 56)
    col *= (1 + 0.10 * fbm(rng, 6, 3))[..., None]
    return mische(col, farbe(70, 118, 96), glatt(1.4, 2.2, rausch(rng, 24)) * 0.5)   # Gruenspan


def tex_brett(rng):
    """Frisch gesaegte Bretter: hell, laengs (Bild-y), schmale dunkle Fugen."""
    return tex_bretter(rng, n=4, basis=(178, 134, 86), fugen=True)


def tex_schwungrad(rng):
    """Schwungrad fuer runde Scheiben (uv_rund): Kranz und sechs Speichen aus Gusseisen,
    dazwischen dunkel (die Scheibe ist nicht durchbrochen)."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    guss = farbe(104, 100, 96) * (1 + 0.08 * rausch(rng, 60))[..., None]
    col = np.ones((N, N, 3)) * farbe(22, 18, 15)
    speiche = np.zeros((N, N))
    for k in range(6):
        a = math.pi / 3 * k + math.pi / 6
        quer = np.abs(dx * math.sin(a) - dy * math.cos(a)) * 2
        laengs = (dx * math.cos(a) + dy * math.sin(a)) * 2
        speiche = np.maximum(speiche, glatt(0.085, 0.06, quer) * (laengs > 0))
    col = mische(col, guss * 0.9, speiche * (r < 0.82))
    col = mische(col, guss, glatt(0.74, 0.77, r))
    col = mische(col, guss * 1.1, glatt(0.25, 0.22, r))
    return mische(col, farbe(32, 28, 25), glatt(0.08, 0.06, r))


def tex_kessel(rng):
    """Kesselblech: Platten mit Naehten und Nietreihen (zwei Plattenreihen je Kachel)."""
    col = tex_eisen(rng) * 1.15
    fy = (YY * 2) % 1.0
    reihe = np.floor(YY * 2)
    fx = (XX * 2 + 0.5 * (reihe % 2)) % 1.0
    dy = np.minimum(fy, 1 - fy)
    dx = np.minimum(fx, 1 - fx)
    col *= (1 - 0.45 * np.maximum(glatt(0.03, 0.01, dy), glatt(0.03, 0.01, dx)))[..., None]
    k = (XX * 12) % 1.0
    niet = glatt(0.30, 0.18, np.hypot(np.minimum(k, 1 - k) * 2, (dy - 0.06) * 12))
    return col * (1 + 0.35 * niet)[..., None]


textur_neu('saegewerk_stahl', tex_stahl, kachel_m=0.6)
textur_neu('saegewerk_kupfer', tex_kupfer, kachel_m=0.6)
textur_neu('saegewerk_brett', tex_brett, kachel_m=1.0, beidseitig=True)
textur_neu('saegewerk_rad', tex_schwungrad, kachel_m=1.0)
textur_neu('saegewerk_kessel', tex_kessel, kachel_m=1.0)


# --- Masse ----------------------------------------------------------------------------------
# Die Halle wird in ihren alten Massen (6 x 4) gebaut und dann um S vergroessert und um
# (DX, DY) nach hinten geschoben; T() rechnet einen Punkt der Halle in Modellkoordinaten um
# (fuer Effekte und Skelett, die trafo() nicht sehen).
S = 1.15
DX, DY = 0.10, 1.20


def T(p):
    return (p[0] * S + DX, p[1] * S + DY, p[2] * S)


XL, XR = -2.88, 0.78            # Schuppen: linke Wand, rechte (halbe) Wand
YF, YB = -0.12, 1.88            # Vorderpfosten, Rueckwand
YR = 0.55                       # rechte Wand beginnt hier
DACH_V, DACH_H = (-0.30, 3.40), (2.00, 2.40)    # Pultdach (y, z) vorn und hinten
XS, YS = -1.05, 0.20            # Gatter: Mitte, Ebene
XC, ZC = 0.08, 0.70             # Welle (laengs Y): x, Hoehe
YW = -0.78                      # Schwungrad
BX, BY = 2.14, 0.90             # Kessel (groesser seit 2026-12-28, Nutzervorgabe)
KF, KM = 0.80, 0.72             # Radius Feuerkasten, Kesselmantel (vorher 0,66 und 0,58)
KS = 0.24                       # Radius Schornstein (vorher 0,13)
SCHLOT_SEG = 12                 # Ecken des runden Schornsteins (wie SEG der Dampfhalle)
YZ = -0.64                      # Zylinderachse (y), Hoehe ZC
KR, KW0 = 0.16, 115.0           # Gatterkurbel: Radius, Winkel in Ruhe (Grad, von +x nach +z)
KRD, KWD0 = 0.25, 25.0          # Dampfkurbel am Schwungrad
ZA = 1.55                       # Treibarm des Gatterrahmens
XK = 1.24                       # Kreuzkopf in Ruhe
SX, SY = -2.30, -1.22           # Bretterstapel


def dach_z(y):
    (ya, za), (yb, zb) = DACH_V, DACH_H
    return za + (zb - za) * (y - ya) / (yb - ya)


def kiste(b, mitte, groesse, mat):
    """Quader ohne Boden (10 Dreiecke)."""
    cx, cy, cz = mitte
    hx, hy, hz = (g / 2 for g in groesse)
    r = [(cx - hx, cy - hy), (cx + hx, cy - hy), (cx + hx, cy + hy), (cx - hx, cy + hy)]
    wand(b, r + r[:1], cz - hz, cz + hz, mat)
    poly(b, [(x, y, cz + hz) for x, y in r], mat, (0, 0, 1))


def kantholz(b, a, c, w, h=None, mat='balken', enden=True):
    """Vierkantbalken von a nach c (nicht senkrecht nach unten); Maserung laengs."""
    a, c = Vector(a), Vector(c)
    d = c - a
    h = h or w
    m = Matrix.Translation(a) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    ecken = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2), (-w / 2, -h / 2)]
    with trafo(b, m):
        wand(b, ecken, 0.0, d.length, mat)
        if enden:
            poly(b, [(x, y, d.length) for x, y in ecken[:4]], mat, (0, 0, 1))
            poly(b, [(x, y, 0.0) for x, y in ecken[:4]], mat, (0, 0, -1))


# =============================================================================
# Saegewerk  (Footprint 7 x 7, Eingang -Y)
# =============================================================================

TEILE = ('saege_gatter', 'saege_welle', 'saege_pleuel_gatter', 'saege_kreuzkopf',
         'saege_pleuel_dampf', 'saege_stamm', 'saege_wagen')

# Stamm und Blochwagen (seit 2026-12-21, Hallenmasse): beide fahren laengs +Y zur Saege und
# sind in der START-Stellung gebaut (Stamm ganz vor den Blaettern). Der Stamm liegt so hoch,
# dass er durch das Gatterfenster passt: ueber dem Unterriegel auch in dessen oberster
# Stellung (0,63 m), unter dem Oberriegel auch in dessen unterster (2,10 m); die Blaetter
# (0,63 .. 2,40 m, bis 0,30 m tiefer) schneiden ihn ueber die ganze Hoehe.
STAMM_R, STAMM_L = 0.25, 1.50            # Radius, Laenge (vorher 0,29 und 2,14)
STAMM_Z = 0.66 + STAMM_R                 # Achse: Unterkante 0,66 m
STAMM_Y0 = 0.05                          # Vorderende (zur Saege) in der Startstellung
STAMM_WEG = (YS + 0.13) - (STAMM_Y0 - STAMM_L)   # bis das Hinterende 0,05 m hinter den Blaettern ist
WAGEN_Y = (-1.55, -0.65)                 # Blochwagen: Bett hinten / vorn (Start)
WAGEN_BOECKE = (-1.35, -0.85)            # Lagerboecke auf dem Wagen (Mitte y)
WALZEN = (YS - 0.34, YS + 0.34)          # Speisewalzen vor und hinter dem Gatter (y)
WALZE_R = 0.055
# Der Wagen faehrt mit, bis der vordere Bock vor der Walze steht (Bett und Raeder bleiben
# dann noch vor Unterriegel und Schwelle des Gatters); danach laeuft der Stamm allein weiter.
WAGEN_WEG = min((WALZEN[0] - WALZE_R - 0.02) - (WAGEN_BOECKE[1] + 0.06),      # Bock / Walze
                (YS - 0.10) - WAGEN_Y[1],                                    # Bett / Unterriegel
                (YS - 0.17) - (WAGEN_Y[1] - 0.17 + 0.13))                    # Rad / Schwelle


def saegewerk():
    b = Bau()
    t = {n: Bau() for n in TEILE}
    M = Matrix.Translation((DX, DY, 0.0)) @ Matrix.Scale(S, 4)
    alle = [b] + [t[n] for n in TEILE]
    alt = [x.m for x in alle]
    for x in alle:
        x.m = M
    _halle(b, t)
    for x, m in zip(alle, alt):
        x.m = m
    _holzplatz(b)
    _skelett()
    return [b.objekt('sawmill')] + [t[n].objekt(n) for n in TEILE]


def _halle(b, t):
    """Die Halle in ihren alten Massen (Footprint 6 x 4, Mitte im Ursprung); die
    bewegten Teile gehen in die Bau-Objekte t[...]."""
    g, w, pg, kk, pd, st, wg = (t[n] for n in TEILE)
    # --- Boden des Schuppens: Spaene, vorn unregelmaessig ---------------------------------
    boden = [(XL - 0.05, -0.45), (-2.05, -0.62), (-0.55, -0.40), (0.35, -0.55), (XR + 0.15, -0.20),
             (XR + 0.10, YB + 0.08), (XL - 0.05, YB + 0.08)]
    poly(b, [(x, y, 0.012) for x, y in boden], 'spaene', (0, 0, 1))
    with trafo(b, Matrix.Translation((-2.15, 1.05, 0))):          # Spaenehaufen hinten links
        dreh(b, [(0.55, 0.0), (0.0, 0.32)], 'spaene', seg=6)

    # --- Schuppen: Pfosten, Waende, Pultdach, Stirnbrett ---------------------------------
    z_vorn = dach_z(YF)
    for x in (XL + 0.09, XR - 0.09):
        pfosten(b, x, YF, 0.0, z_vorn - 0.01, 0.18, 'balken')
    kiste(b, ((XL + XR) / 2, YF, z_vorn - 0.10), (XR - XL, 0.18, 0.18), 'balken')   # Rahm vorn
    for x, y in ((XL, YB), (XR, YB), (XR, YR)):
        pfosten(b, x, y, 0.0, dach_z(y) - 0.01, 0.18, 'balken')
    wand(b, [(XR, YB), (XL, YB)], 0.0, dach_z(YB), 'bretter')                        # Rueckwand
    poly(b, [(XL, YF, 0.0), (XL, YB, 0.0), (XL, YB, dach_z(YB)), (XL, YF, dach_z(YF))],
         'bretter', (-1, 0, 0))                                                      # links
    poly(b, [(XR, YR, 0.0), (XR, YB, 0.0), (XR, YB, dach_z(YB)), (XR, YR, dach_z(YR))],
         'bretter', (1, 0, 0))                                                       # rechts halb
    (yv, zv), (yh, zh) = DACH_V, DACH_H
    x0, x1 = XL - 0.16, XR + 0.16
    poly(b, [(x0, yv, zv), (x1, yv, zv), (x1, yh, zh), (x0, yh, zh)], 'schindel', (0, 0, 1))
    # Stirnbrett unter der Dachvorderkante: Farbkleckse (sichtbar ist v < 0,375)
    t = kachel('stamm_bruestung')
    poly(b, [(x0, yv - 0.01, zv - 0.30), (x1, yv - 0.01, zv - 0.30), (x1, yv - 0.01, zv + 0.02),
             (x0, yv - 0.01, zv + 0.02)], 'stamm_bruestung', (0, -1, 0),
         [(x0 / t, 0.04), (x1 / t, 0.04), (x1 / t, 0.31), (x0 / t, 0.31)])

    # --- Schienen, Schwellen, Blochwagen, Stamm, Speisewalzen -------------------------------
    for y in (-1.70, -0.75, 0.85):
        kiste(b, (XS, y, 0.06), (1.00, 0.16, 0.12), 'balken')
    for sx in (-1, 1):
        kiste(b, (XS + sx * 0.36, -0.15, 0.17), (0.08, 3.70, 0.10), 'balken')
    # Blochwagen (beweglich, saege_wagen): Bett, Raeder, zwei Lagerboecke mit Rungen
    (wy0, wy1), ZB = WAGEN_Y, 0.42
    kiste(wg, (XS, (wy0 + wy1) / 2, 0.36), (0.86, wy1 - wy0, 0.12), 'bretter')
    for sx in (-1, 1):
        for y in (wy0 + 0.17, wy1 - 0.17):
            scheibe(wg, (XS + sx * 0.445, y, 0.24), 0.13, 'eisen', (sx, 0, 0), seg=6)
    for y in WAGEN_BOECKE:
        kiste(wg, (XS, y, (ZB + 0.66) / 2), (0.74, 0.12, 0.66 - ZB), 'balken')
        for sx in (-1, 1):
            kiste(wg, (XS + sx * 0.33, y, 0.66 + 0.11), (0.07, 0.09, 0.22), 'balken')    # Rungen
    # Stamm (beweglich, saege_stamm), in der Startstellung, beide Enden Hirnholz
    st_y = (STAMM_Y0 - STAMM_L, STAMM_Y0)
    rohr(st, [(XS, st_y[0], STAMM_Z), (XS, st_y[1], STAMM_Z)], STAMM_R, 'rinde', seg=7, enden=False)
    scheibe(st, (XS, st_y[0], STAMM_Z), STAMM_R, 'hirnholz', (0, -1, 0), seg=7, uv_rund=True)
    scheibe(st, (XS, st_y[1], STAMM_Z), STAMM_R, 'hirnholz', (0, 1, 0), seg=7, uv_rund=True)
    # Speisewalzen vor und hinter dem Gatter, zwischen den Streben der Saeulen: tragen den
    # Stamm, wenn der Wagen vor dem Gatter stehen bleibt
    for y in WALZEN:
        rohr(b, [(XS - 0.62, y, 0.66 - WALZE_R), (XS + 0.62, y, 0.66 - WALZE_R)], WALZE_R, 'eisen', seg=6)
    # Schnittware hinter dem Gatter auf den Schienen
    kiste(b, (XS, 1.10, 0.25), (0.58, 1.30, 0.06), 'saegewerk_brett')

    # --- Gattersaege: Saeulen, Gatterhaupt, Schwelle, Streben -----------------------------
    GS = 0.66
    for sx in (-1, 1):
        x = XS + sx * GS
        wand(b, [(x - 0.10, YS - 0.14), (x + 0.10, YS - 0.14), (x + 0.10, YS + 0.14),
                 (x - 0.10, YS + 0.14), (x - 0.10, YS - 0.14)], 0.0, 2.86, 'balken')
        for sy in (-1, 1):
            kantholz(b, (x, YS + sy * 0.62, 0.0), (x, YS + sy * 0.10, 1.15), 0.10, enden=False)
    kiste(b, (XS, YS, 2.96), (2 * GS + 0.28, 0.30, 0.20), 'balken')                  # Gatterhaupt
    kiste(b, (XS, YS, 0.08), (2 * GS, 0.30, 0.16), 'balken')                         # Schwelle
    # Gatterrahmen (beweglich): zwei Stiele, Ober- und Unterriegel, vier gerade Blaetter
    # Der Rahmen steht in Ruhe fast oben (Kurbel bei KW0): er laeuft von dort bis
    # 0,30 m tiefer, der Unterriegel bleibt ueber der Schwelle.
    GR = 0.50
    for sx in (-1, 1):
        pfosten(g, XS + sx * GR, YS, 0.49, 2.58, 0.10, 'balken')
    kiste(g, (XS, YS, 2.49), (2 * GR + 0.10, 0.14, 0.18), 'balken')
    kiste(g, (XS, YS, 0.56), (2 * GR + 0.10, 0.14, 0.14), 'balken')
    for dx in (-0.21, -0.07, 0.07, 0.21):
        x = XS + dx
        wand(g, [(x - 0.02, YS - 0.08), (x + 0.02, YS - 0.08), (x + 0.02, YS + 0.08),
                 (x - 0.02, YS + 0.08), (x - 0.02, YS - 0.08)], 0.63, 2.40, 'saegewerk_stahl')
    effekt('sawmill', 'staub', T((XS, YS - 0.16, STAMM_Z)), staerke=1.0)
    # Treibarm vom rechten Stiel ueber die Welle (laeuft vor der Saeule vorbei)
    kiste(g, (XS + GR + 0.02, YS - 0.10, ZA), (0.12, 0.26, 0.14), 'balken')
    kiste(g, ((XS + GR + XC + 0.06) / 2, YS - 0.20, ZA), (XC + 0.06 - XS - GR, 0.08, 0.12), 'eisen')

    # --- Welle, Kurbel, Pleuel zum Gatter, Schwungrad --------------------------------------
    for y in (-0.45, -0.10):
        kiste(b, (XC, y, (ZC - 0.05) / 2), (0.26, 0.18, ZC - 0.05), 'stein')
    rohr(w, [(XC, YW - 0.06, ZC), (XC, 0.10, ZC)], 0.05, 'eisen', seg=6)
    kw = math.radians(KW0)
    zapfen = (XC + KR * math.cos(kw), ZC + KR * math.sin(kw))
    kantholz(w, (XC, 0.06, ZC), (zapfen[0], 0.06, zapfen[1]), 0.12, 0.06, mat='eisen')   # Kurbel
    kantholz(pg, (zapfen[0], YS - 0.20, zapfen[1]), (XC, YS - 0.20, ZA - 0.05), 0.07,
             mat='balken', enden=False)                                                 # Pleuel
    with trafo(w, Matrix.Translation((XC, YW, ZC)) @ Matrix.Rotation(math.pi / 2, 4, 'X')):
        dreh(w, [(0.62, -0.04), (0.62, 0.04)], 'eisen', seg=12)
    scheibe(w, (XC, YW - 0.04, ZC), 0.62, 'saegewerk_rad', (0, -1, 0), seg=12, uv_rund=True)
    scheibe(w, (XC, YW + 0.04, ZC), 0.62, 'saegewerk_rad', (0, 1, 0), seg=12, uv_rund=True)

    # --- Dampfmaschine: Steinbett, Zylinder, Schieberkasten, Kreuzkopf, Pleuel ------------
    kiste(b, (1.65, YZ, 0.235), (1.10, 0.44, 0.47), 'stein')
    kw = math.radians(KWD0)
    zapfen = (XC + KRD * math.cos(kw), ZC + KRD * math.sin(kw))
    kantholz(pd, (zapfen[0], YZ, zapfen[1]), (XK, YZ, ZC), 0.07, mat='eisen', enden=False)
    kiste(kk, (XK, YZ, ZC), (0.16, 0.13, 0.18), 'eisen')
    # Kolbenstange mit Ueberlaenge: sie verschwindet auch am Ende des Hubs im Zylinder
    rohr(kk, [(XK, YZ, ZC), (XK + 0.75, YZ, ZC)], 0.03, 'saegewerk_stahl', seg=4, enden=False)
    with trafo(b, Matrix.Translation((1.48, YZ, ZC)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')):
        dreh(b, [(0.22, 0.0), (0.22, 0.62)], 'eisen', seg=8, deckel='beide')
    kiste(b, (1.80, YZ, ZC + 0.28), (0.40, 0.22, 0.16), 'eisen')                      # Schieberkasten
    effekt('sawmill', 'rauch', T((1.80, YZ, ZC + 0.42)), staerke=0.45, farbe=(0.93, 0.93, 0.90))
    rohr(b, [(1.80, YZ, ZC + 0.34), (1.82, YZ + 0.08, 1.72), (2.02, BY - KM + 0.05, 1.80)], 0.045,
         'saegewerk_kupfer', seg=4, enden=False)

    # --- Kessel: Feuerkasten, Mantel, Schornstein ------------------------------------------
    # Zehneck, eine Flaeche zeigt genau nach Sueden (Feuertuer, Schild), eine nach Ostsuedost
    with trafo(b, Matrix.Translation((BX, BY, 0))):
        dreh(b, [(KF, 0.0), (KF, 0.54), (KM, 0.60)], 'stein', seg=10)
        dreh(b, [(KM, 0.60), (KM, 2.25), (0.54, 2.50), (KS + 0.01, 2.62)], 'saegewerk_kessel', seg=10)
        # Rund wie die Schornsteine der Dampfhalle (Nutzervorgabe 2026-12-28): zwoelf Ecken,
        # glatt schattiert, oben ein Rand aus Kupfer um den versenkten dunklen Schlund
        dreh(b, [(KS + 0.02, 2.58), (KS, 3.93)], 'eisen', seg=SCHLOT_SEG)
        dreh(b, [(KS, 3.93), (KS + 0.10, 4.03), (KS + 0.10, 4.15)], 'saegewerk_kupfer', seg=SCHLOT_SEG)
        ring = lambda r: [p[:2] for p in kreis(r, 0.0, SCHLOT_SEG)]
        aussen, innen = ring(KS + 0.10), ring(KS + 0.03)
        band(b, aussen + aussen[:1], innen + innen[:1], 4.15, 'saegewerk_kupfer')
        wand(b, (innen + innen[:1])[::-1], 3.97, 4.15, 'dunkel')
        poly(b, [(x, y, 3.97) for x, y in innen], 'dunkel', (0, 0, 1))
    effekt('sawmill', 'rauch', T((BX, BY, 4.17)), staerke=0.9)
    yt = BY - KF * math.cos(math.radians(18)) - 0.008
    poly(b, [(BX - 0.20, yt, 0.10), (BX + 0.20, yt, 0.10), (BX + 0.20, yt, 0.45), (BX - 0.20, yt, 0.45)],
         'glut', (0, -1, 0))
    am = KM * math.cos(math.radians(18)) + 0.03
    scheibe(b, (BX, BY - am, 1.50), 0.34, 'stamm_saege', (0, -1, 0), seg=10, uv_rund=True)
    ws = math.radians(-18)
    scheibe(b, (BX + am * math.cos(ws), BY + am * math.sin(ws), 1.50), 0.34, 'stamm_saege',
            (math.cos(ws), math.sin(ws), 0), seg=10, uv_rund=True)

    # --- Schilde am Schuppen: linke Wand, Rueckwand ----------------------------------------
    scheibe(b, (XL - 0.03, 0.85, 1.55), 0.36, 'stamm_saege', (-1, 0, 0), seg=10, uv_rund=True)
    scheibe(b, (XS, YB + 0.03, 1.40), 0.36, 'stamm_saege', (0, 1, 0), seg=10, uv_rund=True)

    # --- Bretterstapel vorn links: Unterlagen, drei Lagen, Stapellatten --------------------
    for y in (-1.80, -0.64):
        kiste(b, (SX, y, 0.05), (0.96, 0.12, 0.10), 'balken')
    for k, (dx, dy) in enumerate(((0.0, 0.0), (0.04, -0.03), (-0.03, 0.02))):
        z0 = 0.10 + k * 0.12
        kiste(b, (SX + dx, SY + dy, z0 + 0.035), (0.80, 1.40, 0.07), 'saegewerk_brett')
        if k < 2:
            for y in (-1.80, -0.64):
                kiste(b, (SX, y, z0 + 0.095), (0.88, 0.07, 0.05), 'balken')

    # --- Wasserfass vorn rechts -------------------------------------------------------------
    with trafo(b, Matrix.Translation((2.55, -1.45, 0))):
        dreh(b, [(0.18, 0.0), (0.21, 0.28), (0.18, 0.56)], 'bretter', seg=6)
        dreh(b, [(0.18, 0.56)], 'dunkel', seg=6, deckel='oben')


def _holzplatz(b):
    """Holzplatz vor der Halle (Modellkoordinaten, y von -3,4 bis -1,1): Spaeneboden, die
    Schienen des Blochwagens bis an die Vorderkante, rechts ein Polter aus fuenf Staemmen,
    links ein Saegebock mit Stamm."""
    xs = DX + S * XS                                            # Schienenmitte
    y_halle = DY - 2.0 * S                                      # Vorderende der alten Schienen
    boden = [(-3.30, -3.35), (-0.40, -3.42), (2.70, -3.30), (2.85, -1.10), (-0.40, -1.00),
             (-3.20, -1.25)]
    poly(b, [(x, y, 0.010) for x, y in boden], 'spaene', (0, 0, 1))
    for y in (-1.75, -2.75):
        kiste(b, (xs, y, 0.06 * S), (1.00 * S, 0.16 * S, 0.12 * S), 'balken')
    y0, y1 = -3.30, y_halle + 0.02
    for sx in (-1, 1):
        kiste(b, (xs + sx * 0.36 * S, (y0 + y1) / 2, 0.17 * S), (0.08 * S, y1 - y0, 0.10 * S), 'balken')
    # Polter rechts: zwei Unterlagen, drei Staemme unten, zwei oben (laengs x)
    PX0, PX1, R = 0.30, 2.45, 0.20
    for x in (0.65, 2.10):
        kiste(b, (x, -2.55, 0.05), (0.16, 1.30, 0.10), 'balken')
    staemme = [(-2.95, 0.30), (-2.55, 0.30), (-2.15, 0.30), (-2.75, 0.30 + 0.346), (-2.35, 0.30 + 0.346)]
    for k, (y, z) in enumerate(staemme):
        d = 0.06 * ((k * 37) % 3 - 1)                           # Enden leicht versetzt
        rohr(b, [(PX0 + d, y, z), (PX1 + d, y, z)], R, 'rinde', seg=7, enden=False)
        scheibe(b, (PX1 + d, y, z), R, 'hirnholz', (1, 0, 0), seg=7, uv_rund=True)
        scheibe(b, (PX0 + d, y, z), R, 'hirnholz', (-1, 0, 0), seg=7, uv_rund=True)
    # Saegebock links: zwei Kreuzboecke, darauf ein Stamm
    yb = -2.35
    for x in (-2.85, -2.05):
        kantholz(b, (x, yb - 0.32, 0.0), (x, yb + 0.20, 0.74), 0.08)
        kantholz(b, (x, yb + 0.32, 0.0), (x, yb - 0.20, 0.74), 0.08)
    rohr(b, [(-3.25, yb, 0.62), (-1.65, yb, 0.62)], 0.14, 'rinde', seg=6, enden=False)
    for x, r in ((-3.25, -1), (-1.65, 1)):
        scheibe(b, (x, yb, 0.62), 0.14, 'hirnholz', (r, 0, 0), seg=6, uv_rund=True)


class _SkelettT(Skelett):
    """Skelett in alten Hallenmassen, beim Eintragen um S vergroessert und verschoben."""

    def balken_neu(self, a, c):
        Skelett.balken_neu(self, T(a), T(c))


def _skelett():
    """Innenskelett: Schuppen als Pfostenbau (Vorderpfosten, Pfosten an Rueckwand und
    Seitenwaenden, je Geschoss geteilt), Schwelle und Riegel an den Waenden, Rahm vorn,
    Wandrahm hinten, Sparren in zwei Stuecken unter dem Pultdach; dazu die Gattersaeulen
    mit dem Gatterhaupt. Maschine, Wagen, Stapel und Kessel zerfallen mit der Huelle."""
    sk = _SkelettT()
    E = 0.13
    D2 = SKELETT_D / 2
    xl, xr, yv, yh = XL + E, XR - E, YF, YB - E
    dz = lambda y: dach_z(y) - E - D2
    Z_S, Z_M = 0.08, 1.20
    zv, zh = dz(yv), dz(yh)
    yr = YR + E
    # Pfosten
    for x in (xl, xr):
        sk.kette([(x, yv, 0.0), (x, yv, Z_M), (x, yv, zv)])
    for x in (xl, XS, xr):
        sk.kette([(x, yh, 0.0), (x, yh, Z_M), (x, yh, zh)])
    sk.kette([(xl, 0.85, 0.0), (xl, 0.85, Z_M), (xl, 0.85, dz(0.85))])
    sk.kette([(xr, yr, 0.0), (xr, yr, Z_M), (xr, yr, dz(yr))])
    # Schwelle und Riegel an Rueckwand, linker und rechter Wand
    for z in (Z_S, Z_M):
        sk.kette([(xl, yv, z), (xl, 0.85, z), (xl, yh, z), (XS, yh, z), (xr, yh, z), (xr, yr, z)])
    # Rahm vorn, Wandrahm hinten, Sparren
    sk.kette([(xl, yv, zv), (XS, yv, zv), (xr, yv, zv)])
    sk.kette([(xl, yh, zh), (XS, yh, zh), (xr, yh, zh)])
    ym = (yv + yh) / 2
    for x in (xl, XS, xr):
        sk.kette([(x, yv, zv), (x, ym, dz(ym)), (x, yh, zh)])
    # Gattersaeulen und Gatterhaupt
    for sx in (-1, 1):
        sk.kette([(XS + sx * 0.66, YS, 0.0), (XS + sx * 0.66, YS, 1.45), (XS + sx * 0.66, YS, 2.90)])
    sk.balken_neu((XS - 0.66, YS, 2.90), (XS + 0.66, YS, 2.90))
    SKELETTE['sawmill'] = sk


auftrag_neu('saege', 'buildings/sawmill.glb', saegewerk, footprint=(7, 7))
