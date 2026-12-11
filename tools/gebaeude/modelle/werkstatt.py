"""Werkstatt (buildings/workshop.glb): baut die Katapulte und, seit 2026-12-11, auch die
Feuerrammen des Stammes (Workshop.product_kinds).

Footprint 7 x 4 (Balance.WORKSHOP_FOOTPRINT, breite Front), Eingang nach -Y.

Aufbau: breite Fachwerkhalle auf Feldsteinsockel, Strohdach quer (First entlang der
breiten Seite). Vor der Mitte des Footprints steht ein Torhaus mit Quergiebel, rechts
neben der Halle der offene Werkhof: vorn eine aufgebockte Feuerramme im Bau (Bohlenrumpf
mit eisernem Wolfskopf, noch ohne Raeder), dahinter ein halbfertiges Katapult (Kufen,
Staender, aufgelegter Wurfarm), vor der Halle ein Wagenrad. Hinten links ragt die
Esse aus dem Dach (fuer das Eisen der Ramme; dunkler Schlund, keine Glut). Am Tor ein
Sturzbalken und zwei aufgeklappte Fluegel.
Verwandt mit der Feuerrammenwerkstatt (Sockel, Fachwerk, Brettergiebel, dunkles Tor,
Esse), aber breit statt lang und ohne Apsis.

Aus scripts/buildings/workshop.gd:
  - Das fertige Katapult erscheint auf der Eingangszelle VOR dem Footprint, mittig vor der
    Front (Building.entrance_cell, x = 0). Deshalb sitzt das Tor bei x = 0, obwohl die
    Halle nach links versetzt ist, und vor dem Tor steht nichts.
  - Das Holz liegt als Stapel-Sprite am Eingang (delivery_point), die Arbeiter sind im
    Gebaeude untergebracht: im Modell gibt es keine festen Plaetze fuer Besatzung,
    Effekte oder Vorrat.
  - Der Platzhalter zeigte: lange Halle, breites Tor, Wurfarm, Rad. Das sind die Merkmale.
  - Arbeitseffekte (effekt(), nur solange ein Fahrzeug gebaut wird): Rauch aus der Esse,
    Saegestaub am Katapult, Funken am Wolfskopf der Ramme.

Farbmarker: Rundschild stamm_rad (Speichenrad) am Torgiebel, an beiden Hallengiebeln und
am Zwerchgiebel hinten; stamm_dach am First der Halle und der beiden Quergiebel; bemalte
Spitzen der gekreuzten Giebelbretter (stamm_pfosten wie an der Halle; im Spiel beidseitig,
weil tribe_emblem.gdshader ohne Culling zeichnet).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Zeichen und Texturen -----------------------------------------------------------

def zeichen_rad():
    """Speichenrad: breite Felge, sechs kraeftige Speichen, Nabe mit hellem Achsloch.
    Sechs statt acht Speichen: bei 64 px lag das Rad sonst zu nah an der achtstrahligen
    Sonne des Tempels; so bleiben sechs grosse Farbfelder in einem dunklen Reif."""
    felge = (ZR > 0.47) & (ZR < 0.64)
    nabe = (ZR < 0.20) & ~(ZR < 0.07)
    speichen = np.zeros_like(felge)
    for k in range(6):
        a = math.pi / 3 * k + math.pi / 6          # eine Speiche steht senkrecht
        quer = np.abs(ZX * math.sin(a) - ZY * math.cos(a))
        laengs = ZX * math.cos(a) + ZY * math.sin(a)
        speichen |= (quer < 0.06) & (laengs > 0.1) & (ZR < 0.55)
    return felge | nabe | speichen


zeichen_neu('stamm_rad', zeichen_rad)


def tex_rad(rng):
    """Wagenrad fuer runde Scheiben (uv_rund): Holzfelge mit Eisenreif, acht Speichen,
    Nabe; dazwischen dunkel (die Scheibe ist nicht durchbrochen)."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    holz = tex_bretter(rng, n=1, basis=(124, 92, 58), fugen=False)
    col = np.ones((N, N, 3)) * farbe(24, 17, 12)
    speiche = np.zeros((N, N))
    for k in range(8):
        a = math.pi / 4 * k + math.pi / 8
        quer = np.abs(dx * math.sin(a) - dy * math.cos(a)) * 2
        laengs = (dx * math.cos(a) + dy * math.sin(a)) * 2
        speiche = np.maximum(speiche, glatt(0.085, 0.06, quer) * (laengs > 0))
    speiche = speiche * (r < 0.74)
    col = mische(col, holz * 0.82, speiche)
    col = mische(col, holz, glatt(0.66, 0.69, r) * glatt(0.89, 0.86, r))
    col = mische(col, holz * 0.72, glatt(0.25, 0.22, r))
    eisen = farbe(72, 67, 62) * (1 + 0.1 * rausch(rng, 60))[..., None]
    col = mische(col, eisen, glatt(0.86, 0.885, r) * glatt(0.975, 0.955, r))
    return mische(col, eisen, glatt(0.09, 0.07, r))


textur_neu('werkstatt_rad', tex_rad, kachel_m=1.0, beidseitig=True)


# --- Masse --------------------------------------------------------------------------

XL, XR = -3.15, 1.50        # Giebelwaende der Halle (rechts daneben der Werkhof)
Y0 = 0.20                   # Firstlinie
HT = 1.40                   # halbe Hallentiefe: Waende bei Y0 -+ HT
YV, YH = Y0 - HT, Y0 + HT
SOCKEL = 0.45
ZF = 3.70                   # First
DACH = [(0.0, ZF), (0.95, 2.58), (1.65, 1.90)]   # (Abstand vom First, z), unten flacher
UEB = 0.17                  # Dachueberstand an den Giebeln

PW = 1.10                   # Torhaus: halbe Breite
YP = -1.74                  # Torhaus: Giebelwand
ZP = 3.20                   # Torhaus: First
P_NEIG = 0.94               # Torhaus: Dachneigung (z je Meter)
P_TRAUFE = 1.30             # Torhaus: Dach reicht seitlich so weit
TOR, TOR_Z, TOR_K = 0.80, 1.80, 0.32   # halbe Torbreite, Sturzhoehe, Kopfband


def dach_z(d):
    """Hoehe des Hallendachs im Abstand d von der Firstlinie."""
    d = abs(d)
    for (da, za), (db, zb) in zip(DACH, DACH[1:]):
        if d <= db:
            return za + (zb - za) * (d - da) / (db - da)
    return DACH[-1][1]


WAND = dach_z(HT)           # Wandkrone liegt am Dach


def kantholz(b, a, c, w, h=None, mat='balken', enden=True):
    """Vierkantbalken von a nach c (beliebige Richtung, nicht senkrecht nach unten).
    Maserung laeuft entlang des Balkens."""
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


def fachwand(b, a, c, felder):
    """Fachwerkwand vom Sockel bis zur Wandkrone mit einer ganzen Zahl Gefache
    (von aussen gesehen von links nach rechts: Normale zeigt nach rechts der Laufrichtung)."""
    (xa, ya), (xb, yb) = a, c
    b.flaeche([(xa, ya, SOCKEL), (xb, yb, SOCKEL), (xb, yb, WAND), (xa, ya, WAND)],
              [(0, 0), (felder, 0), (felder, 1), (0, 1)], 'fachwerk')


def esse(b, x, y, z0, z1, halb=0.24):
    """Gemauerte Esse, ragt aus dem Dach. Der Schlund ist dunkel und russig, ohne Glut
    (Nutzervorgabe 2026-12-10: Glut im Schlot sah aus wie Lava)."""
    ecken = [(x - halb, y - halb), (x + halb, y - halb), (x + halb, y + halb), (x - halb, y + halb),
             (x - halb, y - halb)]
    wand(b, ecken, z0, z1, 'stein')
    poly(b, [(px, py, z1 - 0.05) for px, py in ecken[:4]], 'dunkel', (0, 0, 1))


def giebelkreuz(b, xg, s):
    """Zwei gekreuzte Windbretter an der Giebelspitze (Ebene x = xg, s = Richtung nach
    aussen). Die Spitzen oberhalb des Firsts sind in Stammesfarbe gestrichen: stamm_pfosten
    wie an den Giebelhoernern der Halle. Eine Flaeche je Spitze genuegt, das Spiel zeichnet
    stamm_-Materialien ohne Culling."""
    (d0, z0), (d1, z1) = DACH[0], DACH[1]
    l = math.hypot(d1 - d0, z1 - z0)
    uy, uz = (d1 - d0) / l, (z1 - z0) / l          # hangabwaerts
    q0, q1 = -0.03, 0.10                           # Brett liegt knapp ueber der Dachkante
    for k, seite in enumerate((1, -1)):
        x = xg + s * (0.01 + 0.02 * k)             # hintereinander, sonst flimmert die Kreuzung

        def P(t, q, seite=seite, x=x):
            return (x, Y0 + seite * (uy * t - uz * q), ZF + uz * t + uy * q)
        poly(b, [P(0.85, q0), P(-0.22, q0), P(-0.22, q1), P(0.85, q1)], 'bretter', (s, 0, 0),
             [(0.03, 0.0), (0.03, 0.9), (0.17, 0.9), (0.17, 0.0)])
        poly(b, [P(-0.22, q0), P(-0.50, q0), P(-0.60, (q0 + q1) / 2), P(-0.50, q1), P(-0.22, q1)],
             'stamm_pfosten', (s, 0, 0),
             [(0.0, 0.0), (0.0, 0.47), (0.11, 0.63), (0.22, 0.47), (0.22, 0.0)])


# =============================================================================
# Katapultwerkstatt  (Footprint 7 x 4, breite Front, Eingang -Y)
# =============================================================================

def werkstatt():
    b = Bau()

    # --- Halle: Sockel, Fachwerk, Eckpfosten -----------------------------------------
    umriss = [(PW, YV), (XR, YV), (XR, YH), (XL, YH), (XL, YV), (-PW, YV)]
    wand(b, umriss, 0.0, SOCKEL, 'stein')
    fachwand(b, umriss[0], umriss[1], 0.36)        # schmales Stueck rechts vom Torhaus
    fachwand(b, umriss[1], umriss[2], 3)
    fachwand(b, umriss[2], umriss[3], 5)
    fachwand(b, umriss[3], umriss[4], 3)
    fachwand(b, umriss[4], umriss[5], 2)
    z_pf = dach_z(HT + 0.09) - 0.02                # Pfosten bleiben unter dem Dach
    for x, y in ((XR, YV), (XR, YH), (XL, YH), (XL, YV)):
        pfosten(b, x, y, 0.0, z_pf, 0.18, 'balken')

    # Brettergiebel links und rechts, darueber die gekreuzten Windbretter
    giebel = [(YV, WAND), (YH, WAND)] + [(Y0 + d, z) for d, z in DACH[1::-1]] + [(Y0 - DACH[1][0], DACH[1][1])]
    for x, s in ((XL, -1), (XR, 1)):
        poly(b, [(x, y, z) for y, z in giebel], 'bretter', (s, 0, 0))
        giebelkreuz(b, x + s * UEB, s)

    # Strohdach quer: First entlang X (dach_first laeuft entlang Y, deshalb gedreht)
    with trafo(b, Matrix.Translation((0, Y0, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')):
        dach_first(b, DACH, -(XR + UEB), -(XL - UEB), mat='stroh')

    # --- Torhaus mit Quergiebel -------------------------------------------------------
    zp_wand = ZP - P_NEIG * PW
    tor = [(-TOR, 0.0), (-TOR, TOR_Z - TOR_K * 1.1), (-TOR + TOR_K, TOR_Z),
           (TOR - TOR_K, TOR_Z), (TOR, TOR_Z - TOR_K * 1.1), (TOR, 0.0)]
    front = [(-PW, 0.0)] + tor + [(PW, 0.0), (PW, zp_wand), (0.0, ZP), (-PW, zp_wand)]
    poly(b, [(x, YP, z) for x, z in front], 'bretter', (0, -1, 0))
    wand(b, [(PW, YP), (PW, YV)], 0.0, zp_wand, 'bretter')
    wand(b, [(-PW, YV), (-PW, YP)], 0.0, zp_wand, 'bretter')
    for sx in (-1, 1):
        pfosten(b, sx * PW, YP, 0.0, ZP - P_NEIG * (PW + 0.09) - 0.02, 0.18, 'balken')
    quer = [(0.0, ZP), (P_TRAUFE, ZP - P_NEIG * P_TRAUFE)]
    dach_first(b, quer, YP - 0.11, Y0 - 0.35, mat='stroh')     # laeuft innen unter das Hallendach

    # Zwerchgiebel hinten in derselben Flucht (das Dach wird von oben zum Kreuz): er hebt
    # das Zeichen ueber die Traufe, an der Rueckwand laege es im Schatten des Dachs
    dach_first(b, quer, Y0 + 0.35, YH + 0.12, mat='stroh')
    poly(b, [(-PW, YH, WAND), (PW, YH, WAND), (PW, YH, zp_wand), (0.0, YH, ZP), (-PW, YH, zp_wand)],
         'bretter', (0, 1, 0))

    # Torlaibung und dunkles Inneres
    tief = 0.5
    for (xa, za), (xb, zb) in zip(tor, tor[1:]):
        poly(b, [(xa, YP, za), (xb, YP, zb), (xb, YP + tief, zb), (xa, YP + tief, za)], 'dunkel')
    poly(b, [(x, YP + tief, z) for x, z in tor], 'dunkel', (0, -1, 0))
    poly(b, [(-TOR, YP, 0.01), (TOR, YP, 0.01), (TOR, YP + tief, 0.01), (-TOR, YP + tief, 0.01)],
         'dunkel', (0, 0, 1))

    # Sturzbalken ueber dem Tor, zwischen den Eckpfosten (Maserung laengs; die Unterseite
    # sieht keine Kamera) und zwei aufgeklappte Torfluegel wie an der Feuerrammenwerkstatt
    # (einfache Flaechen, bretter ist beidseitig): die Front bekommt Tiefe und Gliederung
    t = kachel('balken')
    xs, ys, zs0, zs1 = PW - 0.09, YP - 0.07, TOR_Z, TOR_Z + 0.16
    poly(b, [(-xs, ys, zs0), (xs, ys, zs0), (xs, ys, zs1), (-xs, ys, zs1)], 'balken', (0, -1, 0),
         [(zs0 / t, -xs / t), (zs0 / t, xs / t), (zs1 / t, xs / t), (zs1 / t, -xs / t)])
    poly(b, [(-xs, ys, zs1), (xs, ys, zs1), (xs, YP, zs1), (-xs, YP, zs1)], 'balken', (0, 0, 1),
         [(0, -xs / t), (0, xs / t), (0.07 / t, xs / t), (0.07 / t, -xs / t)])
    for sx in (-1, 1):
        x0, x1 = sx * (TOR + 0.02), sx * (TOR + 0.62)
        poly(b, [(x0, YP - 0.11, 0.0), (x1, YP - 0.11, 0.0), (x1, YP - 0.11, 1.55), (x0, YP - 0.11, 1.55)],
             'bretter', (0, -1, 0))

    # --- Stammeszeichen: Torgiebel, beide Hallengiebel, Zwerchgiebel hinten ----------
    scheibe(b, (0, YP - 0.03, 2.44), 0.40, 'stamm_rad', (0, -1, 0), seg=10, uv_rund=True)
    for x, s in ((XL, -1), (XR, 1)):
        scheibe(b, (x + s * 0.03, Y0, 2.72), 0.38, 'stamm_rad', (s, 0, 0), seg=10, uv_rund=True)
    scheibe(b, (0, YH + 0.03, 2.56), 0.40, 'stamm_rad', (0, 1, 0), seg=10, uv_rund=True)   # wie vorn

    # --- Esse hinten links im Dach (seit 2026-12-11: hier entstehen auch Feuerrammen, deren
    # Eisen geschmiedet wird). Sie steht zwischen zwei Bindungen des Skeletts (x = -2,98 und
    # -2,19) auf der hinteren Dachflaeche und endet unter der Infoleiste (4,4 m).
    EX, EY, EZ = -2.60, 0.90, 4.30
    esse(b, EX, EY, dach_z(EY + 0.24 - Y0) - 0.08, EZ)
    effekt('workshop', 'rauch', (EX, EY, EZ), staerke=1.0)

    # --- Vor der Halle: ein Rad lehnt an der Wand (links neben dem Torfluegel). Das zweite,
    # liegende Rad ist 2026-12-11 der Ramme im Hof gewichen (Dreiecke).
    kipp = math.radians(18)
    scheibe(b, (-1.92, YV - 0.32 + 0.42 * math.sin(kipp), 0.42 * math.cos(kipp)), 0.42, 'werkstatt_rad',
            (0, -math.cos(kipp), math.sin(kipp)), seg=10, uv_rund=True)

    # --- Werkhof rechts: Spaene, Flechtzaun, Feuerramme im Bau, halbfertiges Katapult ---
    hof = [(XR + 0.02, -1.80), (2.45, -1.97), (3.30, -1.78), (3.42, -0.70), (3.42, 1.92), (XR + 0.02, 1.92)]
    poly(b, [(x, y, 0.012) for x, y in hof], 'spaene', (0, 0, 1))
    wand(b, [(3.42, -0.70), (3.42, 1.92), (XR + 0.1, 1.92)], 0.0, 0.55, 'flechtwerk')
    for x, y in ((3.42, -0.70), (3.42, 1.92)):                 # Zaunpfosten mit Deckel
        pfosten(b, x, y, 0.0, 0.60, 0.09, 'balken')
        poly(b, [(x - 0.045, y - 0.045, 0.60), (x + 0.045, y - 0.045, 0.60),
                 (x + 0.045, y + 0.045, 0.60), (x - 0.045, y + 0.045, 0.60)], 'balken', (0, 0, 1))

    # Feuerramme im Bau vorn im Hof (seit 2026-12-11; der Kantholzstapel ist dafuer
    # entfallen, das Katapult steht jetzt dahinter: es ist hoch genug, die Ramme nicht).
    # Aufgebockt auf zwei Kanthoelzern, noch ohne Raeder. Sie liegt quer (laengs X), damit
    # die Standardkamera sie von der Seite sieht: Bohlenrumpf wie ein liegendes Fass, vorn
    # (rechts) der eiserne Wolfskopf des Fahrzeugs als stumpfer Kegel mit zwei Ohren.
    RY, RZ, RR = -1.15, 0.50, 0.28                 # Achse (y, z), Rumpfradius
    RX0, RX1, RX2 = 1.72, 2.85, 3.36               # Heck, Hals, Schnauze
    for x in (RX0 + 0.25, RX1 - 0.22):
        kantholz(b, (x, RY - 0.42, 0.11), (x, RY + 0.42, 0.11), 0.22)
    # dreh() baut um Z: gedreht, sodass die Achse laengs X liegt (eine Sechseckkante unten)
    with trafo(b, Matrix.Translation((0, RY, RZ)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')):
        dreh(b, [(RR, RX0), (RR, RX1)], 'bretter', seg=6, deckel='unten')
        dreh(b, [(RR + 0.02, RX1), (0.15, RX2)], 'eisen', seg=6, deckel='oben')
    for sy in (-1, 1):                             # Ohren
        with trafo(b, Matrix.Translation((RX1 + 0.13, RY + sy * 0.15, RZ + 0.17))):
            dreh(b, [(0.085, 0.0), (0.0, 0.30)], 'eisen', seg=3, a0=math.pi / 6, a1=math.pi / 6 + 2 * math.pi)
    effekt('workshop', 'funken', (RX1 + 0.2, RY - 0.25, RZ + 0.25), staerke=0.9)

    # Gestell schraeg im Hof, damit der Wurfarm aus jeder Kamerarichtung als Schraege zu
    # sehen ist; der Arm neigt sich von der Halle weg (das Hallendach steht 0,17 m ueber)
    YU = 0.20                      # Staender, im Gestell gemessen (Mitte = Ursprung)
    with trafo(b, Matrix.Translation((2.50, 0.75, 0)) @ Matrix.Rotation(math.radians(-25), 4, 'Z')):
        for sx in (-1, 1):
            x = sx * 0.46
            kantholz(b, (x, -0.85, 0.08), (x, 0.85, 0.08), 0.16)                 # Kufe
            pfosten(b, x, YU, 0.16, 1.30, 0.14, 'balken')                        # Staender
            poly(b, [(x - 0.07, YU - 0.07, 1.30), (x + 0.07, YU - 0.07, 1.30),
                     (x + 0.07, YU + 0.07, 1.30), (x - 0.07, YU + 0.07, 1.30)], 'balken', (0, 0, 1))
            kantholz(b, (x, 0.80, 0.12), (x, YU + 0.02, 1.02), 0.10, enden=False)   # Strebe
        for y in (-0.66, 0.66):
            kantholz(b, (-0.56, y, 0.22), (0.56, y, 0.22), 0.12)                 # Querhoelzer
        kantholz(b, (-0.62, YU, 1.14), (0.62, YU, 1.14), 0.13)                   # Lagerholz
        fuss, kopf = Vector((0, -0.77, 0.33)), Vector((0, 0.88, 2.00))
        kantholz(b, fuss, kopf, 0.14)                                            # Wurfarm, aufgelegt
        d = (kopf - fuss).normalized()
        auf = Vector((0, -d.z, d.y)) * 0.10                                      # auf dem Arm
        kantholz(b, kopf - d * 0.32 + auf, kopf + d * 0.04 + auf, 0.36, 0.07, mat='bretter')   # Schale
    effekt('workshop', 'staub', (2.50, 0.45, 0.30), staerke=1.0)       # Saegestaub am Katapult

    # --- Innenskelett (wie ramme()): Schwelle, Riegel und Rahm laufen knapp innerhalb der
    # Hallenwaende um, vorn offen zum Torhaus. Fuenf Bindungen quer zur Halle, jede mit einem
    # Sparrenpaar in drei Stuecken bis zum First; Koenigspfosten in den Hallengiebeln. Die
    # Bindungen meiden |x| < 1,3, dort laufen die Daecher von Torhaus und Zwerchgiebel innen
    # unter das Hallendach (ausser x = 0, wo deren First ansetzt). Torhaus und Zwerchgiebel
    # bekommen je ein Sparrenpaar mit Koenigspfosten am Giebel und einen First bis zum
    # Hallensparren.
    # Werkhof, Rad, Ramme und Esse haben keine Balken, sie zerfallen mit der Huelle.
    sk = Skelett()
    E = 0.17                         # Wandbalken so weit innen (frei von den Eckpfosten)
    ED = 0.13 + SKELETT_D / 2        # Dachbalken so weit (senkrecht) unter dem Stroh
    xl, xr, yv, yh = XL + E, XR - E, YV + E, YH - E
    xp, yp = PW - E, YP + E          # Torhaus: Seitenwaende, Giebel
    Z_S, Z_M, Z_R = 0.08, 0.95, 1.80  # Schwelle, Riegel, Rahm (unter der Traufe der Querdaecher)
    Z_T = 2.00                       # Rahm am Torgiebel (ueber der Torlaibung)
    dz = lambda d: dach_z(d) - ED
    z_first, zp_first = dz(0.0), ZP - ED
    bindung = [xl, -2.19, -1.40, 0.0, xr]
    stiele = [xl, -2.19, -xp, xp, xr]                # Wandpfosten vorn und hinten
    for y in (yv, yh):
        for x in stiele:
            sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    for z in (Z_S, Z_M):
        sk.kette([(x, yv, z) for x in stiele[:3]])   # vorn links vom Torhaus
        sk.balken_neu((xp, yv, z), (xr, yv, z))      # vorn rechts
        sk.kette([(x, yh, z) for x in stiele])
        for x in (xl, xr):
            sk.balken_neu((x, yv, z), (x, yh, z))    # Hallengiebel
    for y in (yv, yh):
        sk.kette([(x, y, Z_R) for x in sorted(set(stiele + bindung))])
    for x in (xl, xr):
        sk.balken_neu((x, yv, Z_R), (x, yh, Z_R))
    for x in bindung[1:4]:
        sk.balken_neu((x, yv, Z_R), (x, yh, Z_R))   # Bundbalken
    for x in bindung:                                # Sparren vom Rahm zum First
        for s, y in ((-1, yv), (1, yh)):
            sk.kette([(x, y, Z_R)] + [(x, Y0 + s * d, dz(d)) for d in (0.85, 0.40)] + [(x, Y0, z_first)])
    sk.kette([(x, Y0, z_first) for x in bindung])    # First
    for x in (xl, xr):
        sk.balken_neu((x, Y0, Z_R), (x, Y0, z_first))   # Koenigspfosten
    # Torhaus: Eckpfosten am Torgiebel (die hinteren sind Wandpfosten der Halle), Schwelle
    # seitlich, Rahm ueber dem Tor, Sparrenpaar mit Koenigspfosten, First bis zum Hallensparren
    for sx in (-1, 1):
        sk.balken_neu((sx * xp, yp, 0.0), (sx * xp, yp, Z_T))
        sk.balken_neu((sx * xp, yp, Z_S), (sx * xp, yv, Z_S))
        sk.balken_neu((sx * xp, yp, Z_T), (0.0, yp, zp_first))
    sk.balken_neu((-xp, yp, Z_T), (xp, yp, Z_T))
    sk.balken_neu((0.0, yp, Z_T), (0.0, yp, zp_first))
    # Die Querfirste enden auf dem Hallensparren bei x = 0 (dort liegt er auf Hoehe zp_first)
    d_k = DACH[1][0] * (ZF - ZP) / (ZF - DACH[1][1])
    sk.balken_neu((0.0, yp, zp_first), (0.0, Y0 - d_k, zp_first))
    # Zwerchgiebel hinten: Sparrenpaar und Koenigspfosten auf dem Rahm, First wie vorn
    for sx in (-1, 1):
        sk.balken_neu((sx * xp, yh, Z_R), (0.0, yh, zp_first))
    sk.balken_neu((0.0, yh, Z_R), (0.0, yh, zp_first))
    sk.balken_neu((0.0, yh, zp_first), (0.0, Y0 + d_k, zp_first))
    SKELETTE['workshop'] = sk

    return b.objekt('workshop')


auftrag_neu('werkstatt', 'buildings/workshop.glb', werkstatt, footprint=(7, 4))
