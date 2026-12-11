"""Ausbildungshalle (training_hall): Schmiede- und Lehrwerkstatt, bildet Techniker aus.

Footprint 4 x 4 m (Balance.TRAINING_HALL_FOOTPRINT), Eingang nach -Y.

Form: gedrungene Fachwerkhalle auf Feldsteinsockel, Giebel mit breitem Tor nach vorn,
Schindeldach mit Aufschiebling (unten flacher). Erkennungszeichen ist der gemauerte
Schornstein aussen an der rechten Traufseite: Essensockel mit Feuerloch, Schulter,
Schlot mit Kranz und dunklem Schlund, gut einen Meter ueber dem First. Am Giebel sitzt ein
eisernes Zahnrad, dessen Nabe das Stammeszeichen ist. Im Hof davor: Amboss auf dem
Hackklotz mit gluehendem Werkstueck, Werkbank mit kleinem Zahnrad, vorn links ein
Steinpodest, auf dem der heilige Hammer liegt (Nutzervorgabe 2026-12-10, vorher ein
Schleifstein: die Halle ist Lehr- und Weihestaette, keine Ruestungsschmiede),
niedriger Flechtzaun; hinter dem Schornstein ein Scheitstapel. Das Tor ist nur dunkel,
ohne Glutschein: die Esse steht aussen am Schornstein, und Tor mit Glut hat schon die
Feuerrammenwerkstatt.

Aus dem Gebaeudeskript (scripts/buildings/training_hall.gd, training_building.gd):
  - Keine festen Punkte im Modell. Die Warteschlange laeuft 0,9 m ausserhalb des
    Footprints um das Gebaeude (QUEUE_MARGIN), der Lehrling verschwindet am Rand,
    der Techniker erscheint am Rand (edge_spawn_position). Es gibt keinen Ausgang,
    keine Besatzung und keinen Effektpunkt, der zum Modell passen muesste.
  - Der Platzhalter nennt die gewollten Merkmale: niedrige Halle mit Satteldach,
    breites Tor nach Sueden, Schornstein, Werkbank, Rad. Halle, Tor, Schornstein und
    Werkbank sind da; das Rad ist hier ein Zahnrad (am Giebel und auf der Werkbank).
  - Infoleiste bei 4,4 m: der Schornstein endet bei 4,05 m, der First bei 2,95 m.

Farbmarker: Rundschild stamm_hammer am Giebel vorn (im Zahnrad), hinten an der
Rueckwand, an der linken Wand und rechts am Essensockel; dazu die schmale Firstkappe
stamm_dach aus dach_first (first_m 0,32 wie auf allen Schindeldaechern) und der
Wickel am Stiel des heiligen Hammers (stamm_pfosten). Keine
Giebelhoerner: gekreuzte Hoelzer sind das Motiv von Huette 2 und Werkstatt.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: schraeger Hammer in einem Zahnkranz -----------------------------

def zeichen_hammer():
    a = math.radians(-32)
    u = ZX * math.cos(a) + ZY * math.sin(a)        # quer zum Stiel
    v = -ZX * math.sin(a) + ZY * math.cos(a)       # am Stiel entlang, Kopf oben rechts
    stiel = (np.abs(u) < 0.075) & (v > -0.52) & (v < 0.30)
    kopf = (np.abs(u) < 0.33) & (v > 0.10) & (v < 0.43)
    # Kerben am Feldrand: das bemalte Feld wird zum Zahnrad mit acht Zaehnen
    theta = np.arctan2(ZY, ZX)
    kerbe = (ZR > 0.58) & (ZR < 0.73) & (np.cos(8 * theta) < -0.05)
    return stiel | kopf | kerbe


zeichen_neu('stamm_hammer', zeichen_hammer)


# --- Helfer (nur dieses Modul) ----------------------------------------------------------

def fachwand(b, a, c, z0, z1, u0, u1):
    """Fachwerkwand von a nach c (gegen den Uhrzeigersinn = Normale aussen), die
    Textur wird in u eingepasst: Pfosten sitzen bei ganzen u, also an den Ecken."""
    b.flaeche([(a[0], a[1], z0), (c[0], c[1], z0), (c[0], c[1], z1), (a[0], a[1], z1)],
              [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)], 'fachwerk')


def stumpf(b, a, za, c, zc, mat, seiten='vrhl'):
    """Vier Flaechen zwischen zwei Rechtecken a = (x0, x1, y0, y1) auf Hoehe za und c
    auf Hoehe zc (Mauerstueck, das sich verjuengt oder auskragt). seiten: v = vorn (-Y),
    r = rechts (+X), h = hinten (+Y), l = links (-X)."""
    ax0, ax1, ay0, ay1 = a
    cx0, cx1, cy0, cy1 = c
    if 'v' in seiten:
        poly(b, [(ax0, ay0, za), (ax1, ay0, za), (cx1, cy0, zc), (cx0, cy0, zc)], mat, (0, -1, 0))
    if 'r' in seiten:
        poly(b, [(ax1, ay0, za), (ax1, ay1, za), (cx1, cy1, zc), (cx1, cy0, zc)], mat, (1, 0, 0))
    if 'h' in seiten:
        poly(b, [(ax1, ay1, za), (ax0, ay1, za), (cx0, cy1, zc), (cx1, cy1, zc)], mat, (0, 1, 0))
    if 'l' in seiten:
        poly(b, [(ax0, ay1, za), (ax0, ay0, za), (cx0, cy0, zc), (cx0, cy1, zc)], mat, (-1, 0, 0))


def prisma(b, umriss, y0, y1, mat, ohne=()):
    """Umriss in (x, z), gegen den Uhrzeigersinn von vorn (-Y) gesehen, zwischen y0 und
    y1 ausgezogen. Anders als prisma_xz mit Normalen aus dem Umlauf: taugt fuer
    eingezogene Umrisse (Amboss). ohne = Kanten (Nummer des Anfangspunkts), die keine
    Mantelflaeche bekommen (Standflaeche, die auf etwas anderem aufliegt)."""
    poly(b, [(x, y0, z) for x, z in umriss], mat, (0, -1, 0))
    poly(b, [(x, y1, z) for x, z in umriss], mat, (0, 1, 0))
    m = len(umriss)
    for i in range(m):
        if i in ohne:
            continue
        (xa, za), (xb, zb) = umriss[i], umriss[(i + 1) % m]
        poly(b, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], mat,
             (zb - za, 0, -(xb - xa)))


def zahnrad(b, mitte, r_fuss, r_kopf, zaehne, mat, richtung, a0=math.pi / 2):
    """Flaches Zahnrad als ein Vieleck (4 Ecken je Zahn), senkrecht zu richtung."""
    n = Vector(richtung).normalized()
    oben = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((0, 1, 0))
    x = oben.cross(n).normalized()
    y = n.cross(x)
    p = 2 * math.pi / zaehne
    pts = []
    for k in range(zaehne):
        c = a0 + k * p
        for r, w in ((r_kopf, c - 0.17 * p), (r_kopf, c + 0.17 * p),
                     (r_fuss, c + 0.29 * p), (r_fuss, c + 0.71 * p)):
            pts.append(tuple(Vector(mitte) + (x * math.cos(w) + y * math.sin(w)) * r))
    return poly(b, pts, mat, richtung)


def hammerpodest(b, ort, winkel):
    """Podest mit dem heiligen Hammer (Nutzervorgabe 2026-12-10, statt des Schleifsteins:
    die Halle soll nach Lehre und Weihe aussehen, nicht nach Ruestungsschmiede). Eine
    Stufe aus Steinplatten, darauf ein Felsblock; der Hammer liegt schraeg obenauf,
    ueberlebensgross, damit ihn die Spielkamera von oben liest. Am Stiel ein Wickel in
    Stammesfarbe (stamm_pfosten)."""
    S1, H1 = 0.44, 0.16           # Stufe: halbe Kante, Hoehe
    S2, S3, H2 = 0.34, 0.30, 0.75  # Block: halbe Kante unten und oben, Oberkante
    q = lambda h: [(-h, -h), (h, -h), (h, h), (-h, h), (-h, -h)]
    with trafo(b, Matrix.Translation((ort[0], ort[1], 0.0))):
        wand(b, q(S1), 0.0, H1, 'platten')
        band(b, q(S1), q(S2), H1, 'platten')
        stumpf(b, (-S2, S2, -S2, S2), H1, (-S3, S3, -S3, S3), H2, 'fels')
        poly(b, [(-S3, -S3, H2), (S3, -S3, H2), (S3, S3, H2), (-S3, S3, H2)], 'platten', (0, 0, 1))
        # Hammer: Stiel entlang X, Kopf quer am Ende
        with trafo(b, Matrix.Translation((0, 0, H2 + 0.005)) @ Matrix.Rotation(winkel, 4, 'Z')):
            quader(b, (-0.06, 0.0, 0.05), (0.72, 0.08, 0.08), 'balken')
            quader(b, (-0.25, 0.0, 0.05), (0.18, 0.105, 0.105), 'stamm_pfosten')
            quader(b, (0.30, 0.0, 0.12), (0.24, 0.46, 0.24), 'eisen')


# --- Das Gebaeude ---------------------------------------------------------------------

def halle():
    XL, XR = -1.55, 0.90          # Wandlinien der Halle (der Schornstein steht rechts daneben)
    XM = (XL + XR) / 2            # Firstlinie
    HW = (XR - XL) / 2            # halbe Hallenbreite
    YF, YB = -0.90, 1.60          # Giebelwand vorn, Rueckwand
    SOCKEL, WAND = 0.35, 1.70
    TOR, TOR_H = 0.70, 1.50       # halbe Torbreite, Torhoehe
    UEBER = 0.15                  # Dachueberstand an den Giebeln (klein: die Kamera sieht von oben)
    # Dach: vom First nach aussen, unten flacher (Aufschiebling)
    FIRST, KNICK, TRAUFE = (0.0, 2.95), (1.0, 1.98), (1.525, 1.55)

    def dach_z(dx):
        dx = abs(dx)
        if dx <= KNICK[0]:
            return FIRST[1] + (KNICK[1] - FIRST[1]) * dx / KNICK[0]
        return KNICK[1] + (TRAUFE[1] - KNICK[1]) * (dx - KNICK[0]) / (TRAUFE[0] - KNICK[0])

    b = Bau()

    # Hofboden: Steinplatten vor der Halle und rechts um den Schornstein
    poly(b, [(-1.93, -1.93, 0.012), (1.93, -1.93, 0.012), (1.93, 1.70, 0.012),
             (XR, 1.70, 0.012), (XR, YF, 0.012), (-1.93, YF, 0.012)], 'platten', (0, 0, 1))

    # Feldsteinsockel (am Tor offen) und Fachwerk darueber
    wand(b, [(XM + TOR, YF), (XR, YF), (XR, YB), (XL, YB), (XL, YF), (XM - TOR, YF)],
         0.0, SOCKEL, 'stein')
    fachwand(b, (XM + TOR, YF), (XR, YF), SOCKEL, WAND, 0.0, 0.5)
    fachwand(b, (XR, YF), (XR, YB), SOCKEL, WAND, 0.0, 2.0)
    fachwand(b, (XR, YB), (XL, YB), SOCKEL, WAND, 0.0, 2.0)
    fachwand(b, (XL, YB), (XL, YF), SOCKEL, WAND, 0.0, 2.0)
    fachwand(b, (XL, YF), (XM - TOR, YF), SOCKEL, WAND, 0.5, 1.0)
    for x, y in ((XL, YF), (XR, YF), (XL, YB), (XR, YB)):
        pfosten(b, x, y, 0.0, WAND, 0.16, 'balken')      # nicht hoeher: sonst durchs Dach

    # Sturz ueber dem Tor (Maserung liegt quer)
    t = kachel('balken')
    poly(b, [(XM - TOR, YF, TOR_H), (XM + TOR, YF, TOR_H), (XM + TOR, YF, WAND), (XM - TOR, YF, WAND)],
         'balken', (0, -1, 0),
         [(TOR_H / t, 0.0), (TOR_H / t, 2 * TOR / t), (WAND / t, 2 * TOR / t), (WAND / t, 0.0)])

    # Giebel aus Fachwerk: Mittelpfosten und Kehlbalken stecken in der Textur
    giebel = [(-HW, WAND), (HW, WAND), (HW, dach_z(HW) - 0.02), (KNICK[0], KNICK[1] - 0.02),
              (0.0, FIRST[1] - 0.02), (-KNICK[0], KNICK[1] - 0.02), (-HW, dach_z(HW) - 0.02)]
    for y, r in ((YF, -1), (YB, 1)):
        poly(b, [(XM + x, y, z) for x, z in giebel], 'fachwerk', (0, r, 0),
             [((x + HW) / HW, (z - WAND) / 0.85) for x, z in giebel])

    # Tor: dunkle Laibung ohne Glutschein (die Esse steht aussen), zwei offene Fluegel
    tief = 0.45
    xl, xr = XM - TOR, XM + TOR
    tor_pfad = [(xl, 0.0), (xl, TOR_H), (xr, TOR_H), (xr, 0.0)]
    for (xa, za), (xb, zb) in zip(tor_pfad, tor_pfad[1:]):
        poly(b, [(xa, YF, za), (xb, YF, zb), (xb, YF + tief, zb), (xa, YF + tief, za)], 'dunkel')
    poly(b, [(x, YF + tief, z) for x, z in tor_pfad], 'dunkel', (0, -1, 0))
    poly(b, [(xl, YF, 0.02), (xr, YF, 0.02), (xr, YF + tief, 0.02), (xl, YF + tief, 0.02)],
         'dunkel', (0, 0, 1))
    # (der linke Fluegel liegt ganz offen an der Wand, der rechte steht halb offen)
    for hx, ex, ey in ((xl, xl - 0.64, YF - 0.12), (xr, xr + 0.24, YF - 0.60)):
        poly(b, [(hx, YF - 0.03, 0.0), (ex, ey, 0.0), (ex, ey, TOR_H), (hx, YF - 0.03, TOR_H)], 'bretter')

    # Schindeldach, First mit Kappe und Bogenlinie in Stammesfarbe. first_m 0,32 wie bei
    # der Kaserne: schmale Kappe, auf den Schindeln bleibt kein Strohband stehen. Keine
    # Giebelhoerner: gekreuzte Hoelzer haben Huette 2 und Werkstatt, die Halle erkennt man
    # an Schornstein, Esse und Zahnrad.
    with trafo(b, Matrix.Translation((XM, 0, 0))):
        dach_first(b, [FIRST, KNICK, TRAUFE], YF - UEBER, YB + UEBER, mat='schindel', first_m=0.32)

    # Zahnrad am Giebel, die Nabe ist das Stammeszeichen
    ZG = 2.17
    zahnrad(b, (XM, YF - 0.03, ZG), 0.40, 0.52, 8, 'eisen', (0, -1, 0))
    scheibe(b, (XM, YF - 0.06, ZG), 0.32, 'stamm_hammer', (0, -1, 0), seg=10, uv_rund=True)
    # Zeichen hinten an der Wand (gross und tief: am Giebel lag es fuer die Kamera von
    # Norden im Schatten des Dachs), an der linken Wand (tief, Oberkante 1,14 m: die
    # Traufe bei 1,55 m verdeckt aus der Spielkamera alles ueber 1,16 m) und rechts am
    # Essensockel
    scheibe(b, (XM, YB + 0.03, 1.12), 0.40, 'stamm_hammer', (0, 1, 0), seg=10, uv_rund=True)
    scheibe(b, (XL - 0.03, 0.35, 0.80), 0.34, 'stamm_hammer', (-1, 0, 0), seg=10, uv_rund=True)

    # Schornstein: Essensockel mit Feuerloch, Schulter, Schlot, Kranz, dunkler Schlund
    EX0, EX1, EY0, EY1 = XR, 1.80, -0.60, 0.50
    Z_ESSE, Z_SCHULTER, Z_SCHLOT, Z_KRANZ = 1.25, 1.75, 3.85, 4.05
    mx, my = 1.31, -0.05
    unten = (mx - 0.32, mx + 0.32, my - 0.32, my + 0.32)
    oben = (mx - 0.26, mx + 0.26, my - 0.26, my + 0.26)
    kranz = (mx - 0.34, mx + 0.34, my - 0.34, my + 0.34)
    wand(b, [(EX0, EY0), (EX1, EY0), (EX1, EY1), (EX0, EY1)], 0.0, Z_ESSE, 'stein')
    stumpf(b, (EX0, EX1, EY0, EY1), Z_ESSE, unten, Z_SCHULTER, 'stein')
    stumpf(b, unten, Z_SCHULTER, oben, Z_SCHLOT, 'stein')
    stumpf(b, kranz, Z_SCHLOT, kranz, Z_KRANZ, 'stein')
    innen = [(mx - 0.22, my - 0.22), (mx + 0.22, my - 0.22), (mx + 0.22, my + 0.22),
             (mx - 0.22, my + 0.22), (mx - 0.22, my - 0.22)]
    aussen = [(kranz[0], kranz[2]), (kranz[1], kranz[2]), (kranz[1], kranz[3]),
              (kranz[0], kranz[3]), (kranz[0], kranz[2])]
    band(b, aussen, innen, Z_KRANZ, 'stein')
    # Schlund dunkel und russig, keine Glut (Nutzervorgabe 2026-12-10: Glut im Schlot
    # sah aus wie ein mit Lava gefuellter Schornstein)
    poly(b, [(x, y, Z_KRANZ - 0.10) for x, y in innen[:4]], 'dunkel', (0, 0, 1))
    wand(b, innen[::-1], Z_KRANZ - 0.10, Z_KRANZ, 'dunkel')
    effekt('training_hall', 'rauch', (mx, my, Z_KRANZ), staerke=1.0)
    # Feuerloch vorn im Sockel
    lx0, lx1 = 1.35 - 0.27, 1.35 + 0.27
    loch = [(lx0, 0.36)] + bogen(lx0, lx1, 0.74, 0.24, 4) + [(lx1, 0.36)]
    poly(b, [(x, EY0 - 0.012, z) for x, z in loch], 'dunkel', (0, -1, 0))
    poly(b, [(lx0 + 0.07, EY0 - 0.024, 0.38), (lx1 - 0.07, EY0 - 0.024, 0.38),
             (lx1 - 0.07, EY0 - 0.024, 0.62), (lx0 + 0.07, EY0 - 0.024, 0.62)], 'glut', (0, -1, 0))
    scheibe(b, (EX1 + 0.03, my, 0.74), 0.32, 'stamm_hammer', (1, 0, 0), seg=10, uv_rund=True)

    # Scheitstapel hinter dem Schornstein, oben eine kuerzere Lage: Hirnholz zur Seite,
    # gespaltenes Holz oben und hinten (Maserung laengs der Scheite)
    SX0, SX1, SY0 = XR, 1.76, EY1
    LOG_B, LOG_H = 0.2375, 0.24
    SY1, SY2, SH1, SH2 = SY0 + 4 * LOG_B, SY0 + 3 * LOG_B, 2 * LOG_H, 3 * LOG_H
    tr = kachel('balken')
    stirn = [(SY0, 0.0), (SY1, 0.0), (SY1, SH1), (SY2, SH1), (SY2, SH2), (SY0, SH2)]
    poly(b, [(SX1, y, z) for y, z in stirn], 'hirnholz', (1, 0, 0),
         [((y - SY0) / LOG_B, z / LOG_H) for y, z in stirn])
    for ya, yb, z in ((SY0, SY2, SH2), (SY2, SY1, SH1)):
        poly(b, [(SX0, ya, z), (SX1, ya, z), (SX1, yb, z), (SX0, yb, z)], 'balken', (0, 0, 1),
             [(ya / tr, SX0 / tr), (ya / tr, SX1 / tr), (yb / tr, SX1 / tr), (yb / tr, SX0 / tr)])
    for y, za, zb in ((SY1, 0.0, SH1), (SY2, SH1, SH2)):
        poly(b, [(SX1, y, za), (SX0, y, za), (SX0, y, zb), (SX1, y, zb)], 'balken', (0, 1, 0),
             [(za / tr, SX1 / tr), (za / tr, SX0 / tr), (zb / tr, SX0 / tr), (zb / tr, SX1 / tr)])

    # Amboss auf dem Hackklotz vor dem Feuerloch, darauf ein gluehendes Werkstueck
    with trafo(b, Matrix.Translation((1.30, -1.02, 0.0))):
        dreh(b, [(0.21, 0.0), (0.19, 0.42)], 'balken', seg=6)
        scheibe(b, (0, 0, 0.42), 0.19, 'hirnholz', (0, 0, 1), seg=6, uv_rund=True)
        amboss = [(-0.18, 0.0), (0.18, 0.0), (0.085, 0.12), (0.43, 0.30), (-0.24, 0.30),
                  (-0.24, 0.18), (-0.085, 0.12)]
        with trafo(b, Matrix.Translation((0, 0, 0.42))):
            prisma(b, amboss, -0.095, 0.095, 'eisen', ohne=(0,))      # steht auf dem Klotz
            poly(b, [(-0.16, -0.03, 0.312), (0.10, -0.03, 0.312), (0.10, 0.03, 0.312),
                     (-0.16, 0.03, 0.312)], 'glut', (0, 0, 1))
    effekt('training_hall', 'funken', (1.30, -1.02, 0.76), staerke=1.0)    # Hammerschlaege am Amboss

    # Werkbank vorn rechts, darauf ein kleines Zahnrad
    quader(b, (1.29, -1.60, 0.74), (1.06, 0.48, 0.08), 'bretter')
    for x in (0.88, 1.70):
        poly(b, [(x, -1.80, 0.0), (x, -1.40, 0.0), (x, -1.40, 0.70), (x, -1.80, 0.70)], 'bretter')
    zahnrad(b, (1.06, -1.60, 0.792), 0.12, 0.185, 5, 'eisen', (0, 0, 1))

    # Vorn links: Podest mit dem heiligen Hammer, schraeg zur Kamera
    hammerpodest(b, (-1.46, -1.48), math.radians(35))

    # Niedriger Flechtzaun um den Hof, vorn in der Mitte offen
    wand(b, [(-1.95, YF), (-1.95, -1.95), (-1.05, -1.95)], 0.0, 0.55, 'flechtwerk')
    wand(b, [(1.05, -1.95), (1.95, -1.95), (1.95, EY0)], 0.0, 0.55, 'flechtwerk')

    # Innenskelett (wie die Feuerrammenwerkstatt in klein): Schwelle, Riegel und Rahm knapp
    # innerhalb der Wandlinie, Pfosten an drei Bindungen (Giebel vorn, Mitte, Rueckwand) und
    # am Tor, je Bindung ein Sparrenpaar in drei Stuecken mit Kehlbalken, First und
    # Koenigspfosten in beiden Giebeln, je Seitenwand eine Strebe. Schornstein, Podest,
    # Amboss, Werkbank, Stapel und Zaun haben keine Balken.
    sk = Skelett()
    E = 0.14                         # Balkenachse so weit innerhalb der Huelle
    xi = HW - E                      # halbe Breite der Balkenachsen (um XM)
    yv, ym, yh = YF + E, 0.35, YB - E
    Z_S, Z_M, Z_R = 0.08, 0.95, 1.58  # Schwelle, Riegel, Rahm (Wand endet bei 1,70)
    TP = TOR + 0.12                  # Torpfosten (die dunkle Laibung reicht bis 1,50)
    dz = lambda dx: dach_z(dx) - E - SKELETT_D / 2
    z_first = dz(0.0)
    bindung = [yv, ym, yh]
    for sx in (-1, 1):
        x = XM + sx * xi
        for y in bindung:
            sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
        for z in (Z_S, Z_M):
            sk.balken_neu((x, yv, z), (x, yh, z))
        sk.kette([(x, y, Z_R) for y in bindung])
        sk.balken_neu((x, ym, Z_M), (x, yh, Z_R))               # Strebe im oberen Feld
        # Torpfosten mit Schwelle und Riegel zum Eckpfosten
        sk.kette([(XM + sx * TP, yv, 0.0), (XM + sx * TP, yv, Z_M), (XM + sx * TP, yv, Z_R)])
        for z in (Z_S, Z_M):
            sk.balken_neu((x, yv, z), (XM + sx * TP, yv, z))
        sk.balken_neu((x, yv, Z_R), (XM + sx * TP, yv, Z_R))
        # Sparren: vom Rahm in drei Stuecken zum First (das unterste lang: Stumpf in Stufe 3)
        for y in bindung:
            sk.kette([(x, y, Z_R)] + [(XM + sx * d, y, dz(d)) for d in (0.55, 0.25)]
                     + [(XM, y, z_first)])
    sk.balken_neu((XM - TP, yv, Z_R), (XM + TP, yv, Z_R))      # Torsturz
    for z in (Z_S, Z_M, Z_R):                                  # Rueckwand
        sk.balken_neu((XM - xi, yh, z), (XM + xi, yh, z))
    sk.balken_neu((XM - xi, ym, Z_R), (XM + xi, ym, Z_R))      # Bundbalken Mitte
    for y in bindung:                                          # Kehlbalken
        sk.balken_neu((XM - 0.55, y, dz(0.55)), (XM + 0.55, y, dz(0.55)))
    for y in (yv, yh):                                         # Koenigspfosten
        sk.balken_neu((XM, y, Z_R), (XM, y, z_first))
    sk.kette([(XM, y, z_first) for y in bindung])              # First
    SKELETTE['training_hall'] = sk

    return b.objekt('training_hall')


auftrag_neu('halle', 'buildings/training_hall.glb', halle, footprint=(4, 4))
