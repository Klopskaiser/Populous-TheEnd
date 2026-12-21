"""Tempel (temple.glb): bildet Prediger aus. Footprint 6 x 6, Eingang -Y.

Friedlicher Lehmrundbau auf einer flachen Steinplatte mit gebrochenen Ecken: weit
ausladendes, glockig geschwungenes Strohdach auf einem Kranz von Holzpfosten, darauf eine
achteckige Fachwerk-Laterne mit vier spitzbogigen Kirchenfenstern (Bleiruten, farbiges Glas;
bis 2026-12-20 Glutfenster, Nutzervorgabe: unpassend), kleinem zweitem Dach und bemaltem Knauf.
Vorn woelbt sich das Dach als runder Vorbau mit Traufschwung ueber einen Lehmgiebel mit
Rundbogen; davor eine Stufe. An den vier gebrochenen Ecken der Platte stehen schlanke
Gebetspfosten mit Holzhuetchen (kein Feuer: der Tempel ist friedlich, Licht gibt es
nur in den vier Laternenfenstern; keine Farbe an den Ecken, das ist das Bild des Feuertempels).
Arbeitseffekt: vor jedem Fenster faellt farbiges Licht (Effektart 'glanz', blau und gold wie das
Glas, an allen Fenstern gleich), ruhig nach aussen und unten; aus dem Knauf steigt goldenes Licht.

Aus dem Gebaeudeskript (scripts/buildings/temple.gd, training_building.gd, building.gd):
  - keine festen Punkte im Modell: Auszubildende stehen aussen an der Footprint-Kante,
    fertige Prediger erscheinen an der Kante (edge_spawn_position), der Klickkoerper
    ist der Footprint (6 x 2,5 x 6).
  - Die Infoleiste sitzt bei 4,4 m: Dachspitze der Laterne 4,36 m, nur der Knauf ragt
    darueber (bis 5,0 m).
  - Der Platzhalter zeigt, was gewollt ist: Lehmkuppel, weites rundes Schilfdach,
    farbiger Kegel als Abschluss, kleiner Vorbau mit Bogen.

Kamera 55 Grad von oben: die Wand liegt fast ganz unter der Traufe. Die Sonnenschilde
sitzen deshalb rundum an der Laterne (vier Seiten, das obere Dach steht nur wenig ueber)
und gross am Giebel des Vorbaus. Der Rundbau steht 0,12 m hinter der Footprint-Mitte,
damit vorn Platz fuer Vorbau und Stufe ist.
"""
from gebaeude_bauen import *


def zeichen_sonne():
    """Aufgehende Sonne: Halbscheibe auf einer Grundlinie, darueber fuenf kurze, breite
    Keilstrahlen. Bewusst nicht rundum gleich, damit sie nicht wie das Speichenrad der
    Werkstatt (stamm_rad) aussieht."""
    dy = ZY + 0.24                                   # Hoehe ueber der Grundlinie
    r = np.sqrt(ZX * ZX + dy * dy)
    halb = (r < 0.34) & (dy > 0)
    linie = (np.abs(ZX) < 0.58) & (dy <= 0) & (dy > -0.10)
    strahl = np.zeros_like(halb)
    for grad in (18, 54, 90, 126, 162):
        a = math.radians(grad)
        laengs = ZX * math.cos(a) + dy * math.sin(a)
        quer = np.abs(ZX * math.sin(a) - dy * math.cos(a))
        t = (laengs - 0.43) / 0.21                   # 0 am Fuss, 1 an der Spitze
        strahl |= (t > 0) & (t < 1) & (quer < 0.10 * (1 - t))
    return halb | linie | strahl


zeichen_neu('stamm_sonne', zeichen_sonne)


def tex_kirchenglas(rng):
    """Kirchenfenster fuer genau ein Fenster (UV 0..1 ueber Breite und Hoehe): dunkle
    Bleiruten am Rand, eine senkrechte und zwei waagrechte, dazwischen kraeftig farbiges Glas
    (Blau, Rot, Gold, Gruen), in der Mitte eine goldene Scheibe. Bei 64 px und wenigen
    Bildschirmpixeln liest es sich vor allem als bunt leuchtendes Fenster statt als Glut."""
    blei = np.ones((N, N, 3)) * farbe(34, 30, 36)
    farben = [[farbe(52, 92, 210), farbe(196, 44, 52)],
              [farbe(226, 176, 52), farbe(44, 150, 78)],
              [farbe(196, 44, 52), farbe(52, 92, 210)]]
    spalte = (XX >= 0.5).astype(int)
    zeile = np.clip((YY * 3).astype(int), 0, 2)
    glas = np.zeros((N, N, 3))
    for z in range(3):
        for sp in range(2):
            m = (zeile == z) & (spalte == sp)
            glas[m] = farben[z][sp]
    glas *= (1 + 0.16 * fbm(rng, 4, 3))[..., None]           # ungleich dickes Glas
    glas = mische(glas, glas * 1.35, glatt(0.6, 1.0, 1 - np.abs(XX - 0.5) * 2))   # Mitte heller
    r = np.hypot(XX - 0.5, (YY - 0.5) * 0.55)
    glas = mische(glas, farbe(250, 214, 110), glatt(0.150, 0.135, r))
    rand = np.minimum(np.minimum(XX, 1 - XX), np.minimum(YY, 1 - YY))
    ruten = np.maximum.reduce([
        glatt(0.085, 0.06, rand),
        glatt(0.035, 0.02, np.abs(XX - 0.5)) * (r > 0.15),
        glatt(0.03, 0.017, np.abs(YY - 1 / 3)) * (r > 0.15),
        glatt(0.03, 0.017, np.abs(YY - 2 / 3)) * (r > 0.15),
        glatt(0.025, 0.012, np.abs(r - 0.155)),
    ])
    return mische(glas, blei, ruten)


textur_neu('tempel_kirchenglas', tex_kirchenglas, kachel_m=1.0, leucht=0.8)
# Licht vor den Fenstern: an jedem Fenster dasselbe (Nutzervorgabe: kein Fenster einfarbig
# in einer eigenen Farbe), Blau und Gold aus dem bunten Glas, leicht versetzt.
GLANZ = [((0.50, 0.66, 1.0), -0.06, 0.8), ((1.0, 0.84, 0.45), 0.07, 0.6)]

CY = 0.12                       # Mitte des Rundbaus (hinter der Footprint-Mitte)
A12 = math.pi / 12              # Zwoelfeck: eine Kante zeigt nach vorn
PODEST = 0.24
PX, PY0, PY1, FASE = 2.90, -2.76, 2.94, 0.85      # Steinplatte mit gebrochenen Ecken
# unteres Dach von der Laterne zur Traufe: oben steil, unten flach (Glocke)
DACH_U = [(0.96, 2.98), (1.70, 2.30), (2.80, 1.78)]
R_LAT = 1.05                    # Laterne (Achteck, Eckradius)
Z_LAT0, Z_LATS, Z_LAT1 = 2.70, 2.88, 3.74          # Unterkante (im Dach), sichtbar ab, oben
# steht nur 0,09 m ueber und endet nicht unter der Laternenoberkante: die Schilde bleiben frei
DACH_O = [(0.10, 4.36), (1.15, 3.70)]
YV = -2.72                      # Giebelwand des Vorbaus (0,135 m vor der Traufe des Hauptdachs)
HV = 0.90                       # halbe Breite des Vorbaus
ZV0 = 1.62                      # Wandhoehe des Vorbaus, Mitte der Dachtonne
RV = 1.00                       # Radius des Vorbaudachs
# Vorbaudach (x, z) vom First zur Traufe: Tonne, am Fuss ein Schwung nach aussen wie am Hauptdach
PROFIL_V = [(RV * math.sin(math.radians(a)), ZV0 + RV * math.cos(math.radians(a)))
            for a in (0, 25, 50, 75)] + [(RV + 0.16, ZV0 - 0.02)]
YVF, YVB = YV - 0.08, CY - 1.90   # Vorbaudach von vorn (Ueberstand) bis unter das Hauptdach
VORBAU_FLACH = 0.55             # hinten ist die Tonne auf diesen Anteil abgeflacht


def dach_u_z(r):
    for (ra, za), (rb, zb) in zip(DACH_U, DACH_U[1:]):
        if ra <= r <= rb:
            return za + (zb - za) * (r - ra) / (rb - ra)
    return DACH_U[-1][1]


def stufe(b, x0, x1, y0, y1, z0, z1):
    """Stufe vor dem Podest: Stirn und Wangen aus Stein, Tritt aus Platten."""
    wand(b, [(x0, y1), (x0, y0), (x1, y0), (x1, y1)], z0, z1, 'stein')
    poly(b, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], 'platten', (0, 0, 1))


def vorbau_z(x, y):
    """Hoehe des Vorbaudachs ueber (x, y): Profil quer, nach hinten flacher."""
    x = abs(x)
    z = PROFIL_V[-1][1]
    for (xa, za), (xb, zb) in zip(PROFIL_V, PROFIL_V[1:]):
        if xa <= x <= xb:
            z = za + (zb - za) * (x - xa) / (xb - xa)
            break
    z_fuss = PROFIL_V[-1][1]
    f = (y - YVF) / (YVB - YVF)
    return z + (z_fuss - z) * (1 - VORBAU_FLACH) * f


def gebetspfosten(b, x, y):
    """Holzpfosten mit Huetchen aus Holz (unbemalt), ein kleines Abbild des Tempeldachs (Flaechen
    stehen schraeg wie die gebrochenen Ecken der Platte). Das Huetchen ist unten offen,
    die Kamera sieht nie darunter. 12 Dreiecke."""
    with trafo(b, Matrix.Translation((x, y, PODEST))):
        dreh(b, [(0.12, 0.0), (0.10, 1.14)], 'balken', seg=4)
        dreh(b, [(0.21, 1.10), (0.0, 1.36)], 'balken', seg=4)


def fenster(b, ap, c, s, zm):
    """Spitzbogiges Kirchenfenster auf der Laternenflaeche mit Abstand ap in Richtung (c, s):
    ein Holzrahmen (etwas groesser, knapp vor der Wand), davor das Glas; die UV laufen genau
    einmal ueber das Fenster (tex_kirchenglas)."""
    def umriss(r, hx, z0, z1, spitze):
        teile = [(-hx, z0), (hx, z0), (hx, z1), (0.72 * hx, z1 + 0.55 * spitze), (0.0, z1 + spitze),
                 (-0.72 * hx, z1 + 0.55 * spitze), (-hx, z1)]
        pts = [(r * c - s * l, r * s + c * l, z) for l, z in teile]
        uvs = [((l + hx) / (2 * hx), (z - z0) / (z1 + spitze - z0)) for l, z in teile]
        return pts, uvs
    pts, _ = umriss(ap + 0.012, 0.185, zm - 0.27, zm + 0.22, 0.15)
    poly(b, pts, 'balken', (c, s, 0))
    pts, uvs = umriss(ap + 0.022, 0.15, zm - 0.24, zm + 0.21, 0.12)
    poly(b, pts, 'tempel_kirchenglas', (c, s, 0), uvs)


def tempel():
    b = Bau()
    mitte = Matrix.Translation((0, CY, 0))
    rund = dict(seg=12, a0=A12, a1=A12 + 2 * math.pi)

    # Steinplatte: Quadrat mit gebrochenen Ecken, fuellt den Footprint
    platte = [(-PX + FASE, PY0), (PX - FASE, PY0), (PX, PY0 + FASE), (PX, PY1 - FASE),
              (PX - FASE, PY1), (-PX + FASE, PY1), (-PX, PY1 - FASE), (-PX, PY0 + FASE)]
    wand(b, platte + platte[:1], 0.0, PODEST, 'stein')
    poly(b, [(x, y, PODEST) for x, y in platte], 'platten', (0, 0, 1))

    with trafo(b, mitte):
        # Rundbau aus Lehm, leicht nach innen geneigt (acht ganze Kacheln rundum, keine Naht)
        dreh(b, [(2.00, PODEST), (1.88, 2.15)], 'lehm', r_ref=8 * kachel('lehm') / (2 * math.pi), **rund)
        # Laterne: acht Fachwerkfelder (sichtbares Feld = eine Kachel), Flaechen in den Achsen
        ap = R_LAT * math.cos(math.pi / 8)
        v0 = (Z_LAT0 - Z_LATS) / (Z_LAT1 - Z_LATS)
        zm = (Z_LATS + Z_LAT1) / 2
        for k in range(8):
            w0 = math.pi / 8 + 2 * math.pi * k / 8
            w1 = w0 + 2 * math.pi / 8
            wm = (w0 + w1) / 2
            c, s = math.cos(wm), math.sin(wm)
            pts = [(R_LAT * math.cos(w0), R_LAT * math.sin(w0), Z_LAT0),
                   (R_LAT * math.cos(w1), R_LAT * math.sin(w1), Z_LAT0),
                   (R_LAT * math.cos(w1), R_LAT * math.sin(w1), Z_LAT1),
                   (R_LAT * math.cos(w0), R_LAT * math.sin(w0), Z_LAT1)]
            poly(b, pts, 'fachwerk', (c, s, 0), uvs=[(0, v0), (1, v0), (1, 1), (0, 1)])
            if k % 2 == 1:       # in den Achsen: Sonnenschild (vorn, hinten, beide Seiten)
                scheibe(b, ((ap + 0.03) * c, (ap + 0.03) * s, Z_LATS + 0.32), 0.32, 'stamm_sonne',
                        (c, s, 0), seg=10, uv_rund=True)
            else:                # in den Schraegen: spitzbogiges Kirchenfenster
                fenster(b, ap, c, s, zm)
                # Arbeitseffekt: farbiges Licht faellt aus dem Fenster
                r = ap + 0.10
                for col, dz, st in GLANZ:
                    effekt('temple', 'glanz', (r * c, CY + r * s, zm + dz), staerke=st, farbe=col)
        # Knauf in Stammesfarbe
        dreh(b, [(0.10, 4.30), (0.21, 4.64), (0.0, 5.02)], 'stamm_pfosten', seg=6)
    effekt('temple', 'licht', (0, CY, 4.70), staerke=1.2, farbe=(1.0, 0.82, 0.42))

    # Pfostenkranz unter der Traufe (vorn steht der Vorbau)
    r_pf = 2.45
    for grad in (0, 45, 90, 135, 180, 225, 315):
        w = math.radians(grad)
        d = ((w + A12) % (2 * A12)) - A12              # Winkel zur naechsten Kantenmitte
        # 0,08 unter dem Dach ueber der Pfostenmitte: auch die aeussere Kante bleibt darunter
        z_oben = dach_u_z(r_pf * math.cos(d) / math.cos(A12)) - 0.08
        pfosten(b, r_pf * math.cos(w), CY + r_pf * math.sin(w), PODEST, z_oben, 0.16, 'balken')

    # Daecher: unten weit ausladend, oben klein; beide mit der dunklen Kappe samt Bogenlinie
    dach_rund(b, DACH_U, seg=12, mat='stroh', spitze='stamm_dach', spitze_m=0.5,
              mitte=(0, CY), a0=A12)
    dach_rund(b, DACH_O, seg=8, mat='stroh', spitze='stamm_dach', spitze_m=0.5,
              mitte=(0, CY), a0=math.pi / 8)

    # Vorbau: Lehmwangen (bis in die Rundwand), Lehmgiebel mit Rundbogen, Steinrahmen,
    # dunkle Oeffnung. Der Giebel folgt dem Dachprofil 2 cm darunter: kein Spalt an den Schultern
    wand(b, [(HV, YV), (HV, CY - 1.45)], PODEST, ZV0, 'lehm')
    wand(b, [(-HV, CY - 1.45), (-HV, YV)], PODEST, ZV0, 'lehm')
    xs = [x for x, _ in PROFIL_V if x < HV - 0.05]
    xs = [-HV] + [-x for x in reversed(xs[1:])] + xs + [HV]
    giebel = [(-HV, PODEST)] + [(x, vorbau_z(x, YV) - 0.02) for x in xs] + [(HV, PODEST)]
    poly(b, [(x, YV, z) for x, z in giebel], 'lehm', (0, -1, 0))
    rahmen = [(-0.63, PODEST)] + bogen(-0.63, 0.63, 1.26, 0.63, 5) + [(0.63, PODEST)]
    tuer = [(-0.50, PODEST)] + bogen(-0.50, 0.50, 1.26, 0.50, 5) + [(0.50, PODEST)]
    poly(b, [(x, YV - 0.015, z) for x, z in rahmen], 'stein', (0, -1, 0))
    poly(b, [(x, YV - 0.03, z) for x, z in tuer], 'dunkel', (0, -1, 0))
    scheibe(b, (0, YV - 0.04, 2.17), 0.29, 'stamm_sonne', (0, -1, 0), seg=10, uv_rund=True)

    # Vorbaudach: das Stroh woelbt sich als Tonne ueber den Giebel und laeuft nach hinten
    # flacher werdend ins grosse Dach (hinten taucht es knapp darunter)
    lang = [0.0]
    for (xa, za), (xb, zb) in zip(PROFIL_V, PROFIL_V[1:]):
        lang.append(lang[-1] + math.hypot(xb - xa, zb - za))
    t = kachel('stroh')
    for sx in (-1, 1):
        for i in range(len(PROFIL_V) - 1):
            (xa, za), (xb, zb) = PROFIL_V[i], PROFIL_V[i + 1]
            pts = [(sx * xa, YVF, za), (sx * xb, YVF, zb),
                   (sx * xb, YVB, vorbau_z(xb, YVB)), (sx * xa, YVB, vorbau_z(xa, YVB))]
            uvs = [(YVF / t, lang[i] / t), (YVF / t, lang[i + 1] / t),
                   (YVB / t, lang[i + 1] / t), (YVB / t, lang[i] / t)]
            if sx < 0:
                pts, uvs = pts[::-1], uvs[::-1]
            b.flaeche(pts, uvs, 'stroh')

    # Eine Stufe bis an die Footprint-Grenze
    stufe(b, -0.85, 0.85, -3.0, PY0, 0.0, PODEST / 2)

    # Gebetspfosten auf den vier gebrochenen Ecken der Platte (ausserhalb der Traufe)
    for sx in (-1, 1):
        for sy in (-1, 1):
            gebetspfosten(b, sx * 2.30, CY + sy * 2.24)

    tempel_skelett()
    return b.objekt('temple')


def _profil_z(profil, r):
    """Hoehe eines Dachprofils [(r, z), ...] bei r, an beiden Enden gerade verlaengert."""
    for (ra, za), (rb, zb) in zip(profil, profil[1:]):
        if r <= rb or (rb, zb) == profil[-1]:
            return za + (zb - za) * (r - ra) / (rb - ra)


def _eck_r(rho, w, n, a0):
    """Profilradius eines n-Ecks (erste Ecke bei a0), dessen Flaeche bei Winkel w im
    Abstand rho liegt (zwischen den Ecken liegt die Flaeche naeher an der Mitte)."""
    d = ((w - a0) % (2 * math.pi / n)) - math.pi / n
    return rho * math.cos(d) / math.cos(math.pi / n)


def tempel_skelett():
    """Innenskelett: Pfostenkranz in der Rundwand mit Riegel und Rahm, der
    aeussere Pfostenkranz unter der Traufe mit Traufring, acht Sparren der Glocke (Schwanz
    zur Traufe, zwei Stuecke bis zum Laternenring), Laterne mit vier Pfosten und Kopfring,
    vier Rippen zur Spitze, am Vorbau zwei Torpfosten, Bogen unter der Tonne, Rahm und First."""
    sk = Skelett()
    E, H = 0.15, 0.20                 # Abstand zur Wand, Achse unter der Dachflaeche
    W8 = [math.pi * k / 4 for k in range(8)]
    z_wand = lambda z: 2.00 - 0.12 * (max(z, PODEST) - PODEST) / (2.15 - PODEST)
    p = lambda rho, w, z: (rho * math.cos(w), CY + rho * math.sin(w), z)
    dach_u = lambda rho, w: _profil_z(DACH_U, _eck_r(rho, w, 12, A12)) - H
    dach_o = lambda rho, w: _profil_z(DACH_O, _eck_r(rho, w, 8, math.pi / 8)) - H
    # Rundwand: Punkt E hinter der naechsten Wandflaeche des Zwoelfecks
    rund = lambda w, z: p((z_wand(z) * math.cos(A12) - E) / (_eck_r(1, w, 12, A12) * math.cos(A12)), w, z)
    Z_M, Z_R = 1.15, 2.05             # Riegel, Rahm (Wand bis 2,15)
    for w in W8:                      # geteilt, sonst streift der Fuss die Plattenkante
        sk.kette([rund(w, 0.0), rund(w, Z_M), rund(w, Z_R)])
    for z in (Z_M, Z_R):
        sk.kette([rund(w, z) for w in W8 + W8[:1]])

    # Pfostenkranz unter der Traufe (Balken in den Huellenpfosten), Traufring vorn offen
    R_PF, L_RING = 2.45, 0.84
    aussen = [w for w in W8 if abs(w - 1.5 * math.pi) > 0.1]
    for w in aussen:
        sk.balken_neu(p(R_PF, w, 0.0), p(R_PF, w, dach_u(R_PF, w)))
    ring = aussen[-1:] + aussen[:-1]                     # 315 Grad .. 225 Grad
    sk.kette([p(R_PF, w, dach_u(R_PF, w)) for w in ring])

    # Sparren der Glocke: Schwanz vom Traufpfosten auf den Rahm, dann zwei Stuecke zum
    # Laternenring. Der Ring liegt unter der Laternenwand (beginnt bei 2,70), die Sparren gehen
    # darunter durch. Teilung je Sparren verschieden: in Stufe 3 bleiben ungleiche Stuempfe.
    teilung = [1.15, 1.40, 1.25, 1.10, 1.35, 1.20, 1.45, 1.15]
    Z_L0, Z_L1 = 2.50, 3.60           # Laternenring unten (im Dach), Kopfring
    for k, w in enumerate(W8):
        rahm = rund(w, Z_R)
        if w in aussen:
            sk.balken_neu(p(R_PF, w, dach_u(R_PF, w)), rahm)
        sk.kette([rahm, p(teilung[k], w, dach_u(teilung[k], w)), p(L_RING, w, Z_L0)])
    sk.kette([p(L_RING, w, Z_L0) for w in W8 + W8[:1]])
    for w in W8[::2]:
        sk.balken_neu(p(L_RING, w, Z_L0), p(L_RING, w, Z_L1))
    sk.kette([p(L_RING, w, Z_L1) for w in W8 + W8[:1]])
    for w in W8[1::2]:
        sk.kette([p(L_RING, w, Z_L1), p(0.42, w, dach_o(0.42, w)), (0.0, CY, 4.18)])

    # Vorbau: Torpfosten hinter den Wangenecken, Bogen unter der Tonne vorn, Rahm auf den
    # Wangen bis vor die Rundwand, kurzer First (weiter hinten taucht die Tonne unters Hauptdach)
    xp, yp = HV - 0.13, YV + 0.13
    bogen_v = [(RV - H) * math.sin(math.radians(a)) for a in (75, 40)]
    for sx in (-1, 1):
        sk.kette([(sx * xp, yp, 0.0), (sx * xp, yp, 1.20), (sx * xp, yp, 1.83)])
        sk.kette([(sx * xp, yp, 1.83), (sx * bogen_v[1], yp, ZV0 + (RV - H) * math.cos(math.radians(40))),
                  (0.0, yp, ZV0 + RV - H)])
        sk.balken_neu((sx * xp, yp, 1.50), (sx * xp, -1.85, 1.50))
    sk.balken_neu((0.0, yp, ZV0 + RV - H), (0.0, -2.15, 2.16))
    SKELETTE['temple'] = sk


auftrag_neu('tempel', 'buildings/temple.glb', tempel, footprint=(6, 6))
