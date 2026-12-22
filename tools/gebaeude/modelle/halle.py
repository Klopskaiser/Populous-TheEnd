"""Ausbildungshalle (training_hall): Lehrwerkstatt der Techniker.

Footprint 4 x 4 m (Balance.TRAINING_HALL_FOOTPRINT), Eingang nach -Y.

Neu seit 2026-12-22 (Nutzervorgabe: die alte sah aus wie eine Schmiede; mehr Holz, weniger
Stein, eher in einer Reihe mit den uebrigen Ausbildungsgebaeuden, es geht um
Mechanikertraining: kleine Halle mit hohem Torbogen, ein paar Zahnraeder am Gebaeude, eine
altmodische Sonnenuhr; der Hammer bleibt als Zeichen). Schornstein, Esse, Amboss, Feuerloch
und das Steinpodest mit dem Hammer sind entfallen.

Form: Bretterhalle mit Pfosten auf einer Holzschwelle, Strohdach wie Tempel und Feuertempel.
Vorn ein hoher hoelzerner Torbogen, der selbst ein halbes Zahnrad ist: auf dem Bogen sitzen
sieben Kaemme, im Scheitel das Stammeszeichen. Rechts an der Halle das Lehrgeruest: ein
grosses Holzkammrad und darueber ein kleines aus Messing, die ineinandergreifen, dahinter ein
Bretterstapel. Im Hof (Spaene, kein Pflaster) rechts die Sonnenuhr: Zifferblatt mit
Schattenwerfer auf einem Baumstumpf, zur Suedkamera geneigt; links die Werkbank mit einem
kleinen Zahnrad.

Aus dem Gebaeudeskript (scripts/buildings/training_hall.gd, training_building.gd):
  - Keine festen Punkte im Modell. Die Warteschlange laeuft 0,9 m ausserhalb des
    Footprints um das Gebaeude (QUEUE_MARGIN), der Lehrling verschwindet am Rand,
    der Techniker erscheint am Rand (edge_spawn_position).
  - Infoleiste bei 4,4 m: der First endet bei 2,95 m.

Farbmarker: Rundschild stamm_hammer im Scheitel des Torbogens, als Nabe je eines Zahnrads an
der linken Wand, der rechten Wand und der Rueckwand; dazu die Firstkappe stamm_dach.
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


# --- Texturen --------------------------------------------------------------------------

def tex_kammrad(rng):
    """Holzkammrad fuer runde Flaechen (uv_rund): Kranz aus hellem Holz, vier Speichen,
    dazwischen dunkel, Eisennabe. Das Rad ist nicht durchbrochen."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    w = np.arctan2(dy, dx)
    holz = tex_bretter(rng, n=4, basis=(150, 108, 66), fugen=False)
    col = mische(holz, farbe(26, 19, 14), glatt(0.60, 0.57, r))
    speiche = np.minimum(np.abs(dx), np.abs(dy)) * 2 < 0.10
    col = mische(col, holz * 0.92, speiche & (r < 0.62))
    # Fugen im Kranz, an jeder zweiten Speiche ein Stoss
    stoss = np.abs(np.sin(2 * (w - math.pi / 4))) < 0.05
    col = mische(col, farbe(60, 42, 27), stoss & (r > 0.60))
    col *= (1 - 0.35 * glatt(0.05, 0.0, np.abs(r - 0.60)))[..., None]
    return mische(col, farbe(70, 65, 60), glatt(0.21, 0.19, r))


def tex_messing(rng):
    """Messing: warmes Gelbbraun mit dunklen Flecken."""
    col = np.ones((N, N, 3)) * farbe(186, 140, 62)
    col *= (1 + 0.10 * fbm(rng, 5, 4))[..., None]
    return mische(col, farbe(104, 74, 34), glatt(0.8, 1.7, rausch(rng, 14)) * 0.6)


def tex_zifferblatt(rng):
    """Zifferblatt der Sonnenuhr (uv_rund, Bild-oben = Norden): helles Holz, dunkler Rand,
    Stundenstriche rundum ausser im Norden, wo der Schatten nie faellt, innerer Ring."""
    dx, dy = XX - 0.5, 0.5 - YY
    r = np.sqrt(dx * dx + dy * dy) * 2
    w = np.degrees(np.arctan2(dx, dy))              # 0 = oben, im Uhrzeigersinn
    col = tex_bretter(rng, n=3, basis=(206, 180, 132), fugen=False)
    dunkel = farbe(58, 40, 26)
    strich = np.zeros((N, N), dtype=bool)
    for std in range(-7, 8):                        # fuenfzehn Stunden, jede 15 Grad
        ziel = std * 15.0 + 180.0
        ab = np.abs((w - ziel + 180.0) % 360.0 - 180.0)
        lang = std % 3 == 0
        strich |= (ab * r < (3.4 if lang else 2.0)) & (r > (0.46 if lang else 0.60)) & (r < 0.80)
    col = mische(col, dunkel, strich)
    col = mische(col, dunkel, (np.abs(r - 0.40) < 0.025))
    return mische(col, farbe(96, 66, 42), glatt(0.85, 0.88, r))


textur_neu('halle_kammrad', tex_kammrad, kachel_m=1.0)
textur_neu('halle_messing', tex_messing, kachel_m=0.6, beidseitig=True)
textur_neu('halle_zifferblatt', tex_zifferblatt, kachel_m=1.0)


# --- Helfer (nur dieses Modul) ----------------------------------------------------------

def zahnrad(b, mitte, r_fuss, r_kopf, zaehne, mat, richtung, a0=math.pi / 2, dicke=0.0,
            rand=None, uv_rund=False):
    """Zahnrad als ein Vieleck (4 Ecken je Zahn), senkrecht zu richtung; mit dicke bekommt es
    nach hinten einen Mantel aus dem Material rand."""
    n = Vector(richtung).normalized()
    oben = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((0, 1, 0))
    x = oben.cross(n).normalized()
    y = n.cross(x)
    p = 2 * math.pi / zaehne
    pts, uvs = [], []
    for k in range(zaehne):
        c = a0 + k * p
        for r, w in ((r_kopf, c - 0.17 * p), (r_kopf, c + 0.17 * p),
                     (r_fuss, c + 0.29 * p), (r_fuss, c + 0.71 * p)):
            pts.append(Vector(mitte) + (x * math.cos(w) + y * math.sin(w)) * r)
            uvs.append((0.5 + 0.5 * math.cos(w) * r / r_kopf, 0.5 + 0.5 * math.sin(w) * r / r_kopf))
    poly(b, pts, mat, richtung, uvs if uv_rund else None)
    if dicke <= 0.0:
        return
    for i in range(len(pts)):
        a, c = pts[i], pts[(i + 1) % len(pts)]
        aus = (c - a).cross(n)
        poly(b, [a, c, c - n * dicke, a - n * dicke], rand or mat, aus)


def nabe(b, ort, richtung, r=0.33):
    """Stammeszeichen als Nabe eines flachen Kammrads an einer Wand."""
    n = Vector(richtung)
    zahnrad(b, Vector(ort) + n * 0.03, r + 0.09, r + 0.20, 10, 'halle_kammrad', richtung, uv_rund=True)
    scheibe(b, Vector(ort) + n * 0.06, r, 'stamm_hammer', richtung, seg=10, uv_rund=True)


def bretterwand(b, a, c, z0, z1):
    """Wand aus stehenden Brettern von a nach c (gegen den Uhrzeigersinn = Normale aussen)."""
    wand(b, [a, c], z0, z1, 'bretter')


# --- Das Gebaeude ---------------------------------------------------------------------

def halle():
    XL, XR = -1.60, 0.70          # Wandlinien der Halle (das Lehrgeruest steht rechts daneben)
    XM = (XL + XR) / 2            # Firstlinie und Tormitte
    HW = (XR - XL) / 2
    YF, YB = -0.72, 1.62          # Giebelwand vorn, Rueckwand
    SCHWELLE, WAND = 0.16, 1.70
    # Dach: vom First nach aussen, unten flacher (Aufschiebling)
    FIRST, KNICK, TRAUFE = (0.0, 2.95), (0.95, 2.02), (1.42, 1.52)

    def dach_z(dx):
        dx = abs(dx)
        if dx <= KNICK[0]:
            return FIRST[1] + (KNICK[1] - FIRST[1]) * dx / KNICK[0]
        return KNICK[1] + (TRAUFE[1] - KNICK[1]) * (dx - KNICK[0]) / (TRAUFE[0] - KNICK[0])

    b = Bau()

    # Hof: festgetretene Erde mit Spaenen
    poly(b, [(-1.95, -1.95, 0.012), (1.95, -1.95, 0.012), (1.95, 1.70, 0.012),
             (XR, 1.70, 0.012), (XR, YF, 0.012), (-1.95, YF, 0.012)], 'spaene', (0, 0, 1))

    # Torbogen: lichte Weite 2 * RI, Kaempfer bei ZK, der Bogen ist ein halbes Kammrad
    RI, RA, RZ, ZK = 0.70, 1.02, 1.19, 1.62
    YB0, YB1 = -1.06, YF          # Tiefe des Bogens vor der Giebelwand
    N_B = 8

    # Halle: Schwelle, Bretterwaende, Pfosten an den Ecken und rechts in der Wandmitte (links
    # und hinten sitzt dort ein Rad mit dem Zeichen)
    umlauf = [(XR, YF), (XR, YB), (XL, YB), (XL, YF)]
    wand(b, [(x + (0.03 if x > XM else -0.03), y + (0.03 if y > 0 else -0.03)) for x, y in umlauf],
         0.0, SCHWELLE, 'balken')
    for a, c in zip(umlauf, umlauf[1:]):
        bretterwand(b, a, c, SCHWELLE - 0.06, WAND)      # die Schwelle steht 3 cm vor
    ym = (YF + YB) / 2
    for x, y in ((XL, YF), (XR, YF), (XL, YB), (XR, YB), (XR, ym)):
        pfosten(b, x, y, 0.0, WAND, 0.17, 'balken')

    # Giebelwand vorn: Bretter bis unters Dach, die Toroeffnung ist dunkel davor gesetzt
    giebel = [(-HW, WAND), (HW, WAND), (HW, dach_z(HW) - 0.02), (KNICK[0], KNICK[1] - 0.02),
              (0.0, FIRST[1] - 0.02), (-KNICK[0], KNICK[1] - 0.02), (-HW, dach_z(HW) - 0.02)]
    bretterwand(b, (XL, YF), (XR, YF), 0.0, WAND)
    for y, r in ((YF, -1), (YB, 1)):
        poly(b, [(XM + x, y, z) for x, z in giebel], 'bretter', (0, r, 0))
    tor = [(XM - RI, 0.02)] + bogen(XM - RI, XM + RI, ZK, RI, N_B) + [(XM + RI, 0.02)]
    poly(b, [(x, YF - 0.012, z) for x, z in tor], 'dunkel', (0, -1, 0))

    # Pfeiler des Bogens
    t = kachel('balken')
    for sx in (-1, 1):
        xa, xb = sorted((XM + sx * RI, XM + sx * RA))
        wand(b, [(xa, YB1), (xa, YB0), (xb, YB0), (xb, YB1)], 0.0, ZK, 'balken')
    # Bogen: vorn, Laibung, Ruecken; die Maserung laeuft am Bogen entlang
    w = lambda i: math.pi - math.pi * i / N_B
    p = lambda r, i: (XM + r * math.cos(w(i)), ZK + r * math.sin(w(i)))
    for i in range(N_B):
        (ax, az), (bx, bz) = p(RI, i), p(RI, i + 1)
        (cx, cz), (dx_, dz_) = p(RA, i), p(RA, i + 1)
        s0, s1 = i * RA * math.pi / N_B / t, (i + 1) * RA * math.pi / N_B / t
        q0, q1, tief = 0.0, (RA - RI) / t, (YB1 - YB0) / t
        poly(b, [(ax, YB0, az), (cx, YB0, cz), (dx_, YB0, dz_), (bx, YB0, bz)], 'balken', (0, -1, 0),
             [(q0, s0), (q1, s0), (q1, s1), (q0, s1)])
        m = Vector((math.cos((w(i) + w(i + 1)) / 2), 0, math.sin((w(i) + w(i + 1)) / 2)))
        poly(b, [(ax, YB0, az), (ax, YB1, az), (bx, YB1, bz), (bx, YB0, bz)], 'balken', -m,
             [(0, s0), (tief, s0), (tief, s1), (0, s1)])
        poly(b, [(cx, YB0, cz), (cx, YB1, cz), (dx_, YB1, dz_), (dx_, YB0, dz_)], 'balken', m,
             [(0, s0), (tief, s0), (tief, s1), (0, s1)])
    # Kaemme auf dem Bogen: sieben, der mittlere traegt das Zeichen
    for k in range(7):
        a = math.pi * (0.5 + k) / 7
        m = Matrix.Translation((XM, 0, ZK)) @ Matrix.Rotation(-a, 4, 'Y')
        with trafo(b, m):          # lokale +X-Achse zeigt vom Bogenmittelpunkt nach aussen
            x0, x1, h0, h1 = RA - 0.02, RZ, 0.115, 0.085
            ya, yb = YB0 + 0.04, YB1 - 0.04
            poly(b, [(x0, ya, -h0), (x1, ya, -h1), (x1, ya, h1), (x0, ya, h0)], 'halle_hellholz', (0, -1, 0))
            poly(b, [(x0, yb, -h0), (x1, yb, -h1), (x1, yb, h1), (x0, yb, h0)], 'halle_hellholz', (0, 1, 0))
            poly(b, [(x1, ya, -h1), (x1, yb, -h1), (x1, yb, h1), (x1, ya, h1)], 'halle_hellholz', (1, 0, 0))
            for s in (-1, 1):
                poly(b, [(x0, ya, s * h0), (x1, ya, s * h1), (x1, yb, s * h1), (x0, yb, s * h0)],
                     'halle_hellholz', (0, 0, s))
    scheibe(b, (XM, YB0 - 0.03, ZK + (RI + RA) / 2 + 0.05), 0.31, 'stamm_hammer', (0, -1, 0), seg=10,
            uv_rund=True)

    # Strohdach, First mit Kappe und Bogenlinie in Stammesfarbe
    with trafo(b, Matrix.Translation((XM, 0, 0))):
        dach_first(b, [FIRST, KNICK, TRAUFE], YF - 0.10, YB + 0.18, mat='stroh', first_m=0.42)

    # Zeichen in Kammraedern: links und rechts an der Wand, hinten am Giebelfeld
    nabe(b, (XL, ym, 0.86), (-1, 0, 0), 0.31)
    nabe(b, (XR, 1.05, 0.98), (1, 0, 0), 0.31)
    nabe(b, (XM, YB, 1.06), (0, 1, 0), 0.36)

    # Lehrgeruest rechts: Pfosten, zwei Riegel zur Hallenwand, davor die beiden Raeder
    GX, GY = 1.84, -0.42
    pfosten(b, GX, GY, 0.0, 2.24, 0.15, 'balken')
    poly(b, [(GX - 0.075, GY - 0.075, 2.24), (GX + 0.075, GY - 0.075, 2.24),
             (GX + 0.075, GY + 0.075, 2.24), (GX - 0.075, GY + 0.075, 2.24)], 'balken', (0, 0, 1))
    MX, MZ = 1.30, 0.92           # grosses Rad
    KW = math.radians(72)
    KX, KZ = MX + 0.79 * math.cos(KW), MZ + 0.79 * math.sin(KW)
    for z in (MZ, KZ, 2.12):
        quader(b, ((XR + GX) / 2, GY, z), (GX - XR, 0.11, 0.13), 'balken')
    ZA = 10
    zahnrad(b, (MX, GY - 0.20, MZ), 0.44, 0.57, ZA, 'halle_kammrad', (0, -1, 0), a0=KW, dicke=0.13,
            rand='halle_hellholz', uv_rund=True)
    zahnrad(b, (KX, GY - 0.20, KZ), 0.21, 0.33, 6, 'halle_messing', (0, -1, 0),
            a0=KW + math.pi + math.pi / 6, dicke=0.13)
    for x, z, r in ((MX, MZ, 0.09), (KX, KZ, 0.07)):       # Achsenden
        with trafo(b, Matrix.Translation((x, GY - 0.20, z)) @ Matrix.Rotation(math.pi / 2, 4, 'X')):
            dreh(b, [(r, 0.0), (r, 0.07)], 'eisen', seg=6, deckel='oben')
    # Bretterstapel dahinter, zwei Lagen
    quader(b, (1.36, 0.62, 0.20), (0.92, 1.70, 0.34), 'halle_bretter')
    quader(b, (1.28, 0.55, 0.47), (0.70, 1.52, 0.20), 'halle_bretter')

    # Sonnenuhr vorn rechts: Baumstumpf, darauf das Zifferblatt, nach Sueden geneigt
    with trafo(b, Matrix.Translation((1.28, -1.38, 0.0))):
        dreh(b, [(0.27, 0.0), (0.21, 0.16), (0.20, 0.50)], 'rinde', seg=7)
        with trafo(b, Matrix.Translation((0, 0, 0.55)) @ Matrix.Rotation(math.radians(20), 4, 'X')):
            R = 0.50
            dreh(b, [(R - 0.05, -0.05), (R, 0.0), (R, 0.06)], 'balken', seg=12)
            scheibe(b, (0, 0, 0.06), R, 'halle_zifferblatt', (0, 0, 1), seg=12, uv_rund=True)
            # Schattenwerfer: Dreieck auf der Mittagslinie, die Schraege zeigt nach Norden hinauf
            poly(b, [(0, -0.20, 0.06), (0, 0.27, 0.06), (0, 0.27, 0.48)], 'halle_messing', (1, 0, 0))

    # Werkbank vorn links, darauf ein kleines Zahnrad und ein Holzklotz
    quader(b, (-1.55, -1.52, 0.70), (0.66, 0.62, 0.09), 'bretter')
    for y in (-1.78, -1.26):
        poly(b, [(-1.84, y, 0.0), (-1.26, y, 0.0), (-1.26, y, 0.66), (-1.84, y, 0.66)], 'bretter')
    zahnrad(b, (-1.58, -1.60, 0.80), 0.13, 0.21, 6, 'halle_messing', (0, 0, 1), dicke=0.05)
    quader(b, (-1.40, -1.34, 0.80), (0.24, 0.13, 0.12), 'halle_hellholz')

    # Arbeitseffekte: an der Werkbank und unter den Raedern fliegen Spaene
    effekt('training_hall', 'staub', (-1.50, -1.50, 0.85), staerke=0.8)
    effekt('training_hall', 'staub', (MX, GY - 0.35, 0.30), staerke=0.8)

    # Innenskelett: Schwelle, Riegel und Rahm knapp innerhalb der Wandlinie, Pfosten an drei
    # Bindungen und am Tor, je Bindung ein Sparrenpaar in drei Stuecken mit Kehlbalken, First,
    # Koenigspfosten in beiden Giebeln, je Seitenwand eine Strebe. Dazu der Pfosten des
    # Lehrgeruests mit seinem Kopfriegel. Torbogen, Raeder, Stapel, Sonnenuhr und Werkbank haben keine Balken.
    sk = Skelett()
    E = 0.17                         # Balkenachse so weit innerhalb der Huelle
    xi = HW - E
    yv, yh = YF + E, YB - E
    Z_S, Z_M, Z_R = 0.08, 0.95, 1.56
    TP = RI + 0.12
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
        sk.balken_neu((x, yv, Z_R), (XM + sx * 0.55, yv, dz(0.55)))
        for y in bindung[1:]:
            sk.balken_neu((x, y, Z_R), (XM + sx * 0.55, y, dz(0.55)))
        for y in bindung:
            sk.kette([(XM + sx * d, y, dz(d)) for d in (0.55, 0.25)] + [(XM, y, z_first)])
    for z in (Z_S, Z_M, Z_R):                                  # Rueckwand
        sk.balken_neu((XM - xi, yh, z), (XM + xi, yh, z))
    sk.balken_neu((XM - xi, yv, Z_R), (XM + xi, yv, Z_R))      # Rahm vorn
    sk.balken_neu((XM - xi, ym, Z_R), (XM + xi, ym, Z_R))      # Bundbalken Mitte
    for y in bindung:                                          # Kehlbalken
        sk.balken_neu((XM - 0.55, y, dz(0.55)), (XM + 0.55, y, dz(0.55)))
    for y in (yv, yh):                                         # Koenigspfosten
        sk.balken_neu((XM, y, Z_R), (XM, y, z_first))
    sk.kette([(XM, y, z_first) for y in bindung])              # First
    SKELETTE['training_hall'] = sk

    return b.objekt('training_hall')


# Liegende Bretter (Maserung laengs Y) und helles, frisch geschnittenes Holz fuer die Kaemme
textur_neu('halle_bretter', lambda rng: tex_bretter(rng, n=4, basis=(160, 120, 76)), kachel_m=0.9)
textur_neu('halle_hellholz', lambda rng: tex_bretter(rng, n=2, basis=(158, 116, 72), fugen=False), kachel_m=0.6)

auftrag_neu('halle', 'buildings/training_hall.glb', halle, footprint=(4, 4))
