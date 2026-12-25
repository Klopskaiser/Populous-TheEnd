"""Dampfmaschinenhalle (buildings/steam_factory.glb): Produktionsstaette der Dampfpanzer
(Nutzervorgabe 2026-12-20: Grundriss 10 x 8 laengs, Hallenausgang fuer die Panzer, zwei bis
drei grosse Schornsteine, ein paar bewegte Teile beim Produzieren).

Footprint 8 x 10 m (Breite x = 8, Tiefe y = 10), Eingang nach -Y (Spiel: +Z).

Aufbau (von links nach rechts, wie die Standardkamera es von Sueden sieht):
  - Links die Werkhalle (4,4 x 8,0 m, Traufe 3,90 m, First 5,85 m) im Stil der Dorfgebaeude
    (Nutzervorgabe 2026-12-20 abends: keine Ziegel, Steine und mehr Bretter): Bruchsteinsockel
    bis 1,00 m, Steinpfeiler an den Ecken und am Tor, darueber Bretterwaende mit Pfosten und
    Fenstern (in der Textur), Bretter in den Giebeln, Satteldach aus Schindeln mit
    Lueftungsaufsatz (Laterne) laengs des Firsts. Vorn das Hallentor, lichte Oeffnung
    3,60 x 3,20 m; das Rolltor ist oben als eiserne Rolle aufgewickelt, darueber das
    Firmenbrett (stamm_bruestung) und das Schild. Hinter dem Tor ein dunkler Hallenschlund ohne
    Glut (Nutzervorgabe 2026-12-20 spaet: keine breite Glutfront im Tor) mit einem halbfertigen,
    genieteten Panzerrumpf auf Boecken, darueber ein Laufkran mit Kette und Haken, an der linken
    Wand ein Werkzeugbrett. Davor ein
    Plattenvorplatz bis an die Footprintkante, ueber den die Panzer herausrollen.
  - Drei runde gemauerte Schornsteine aus Bruchstein (rund seit 2026-12-25, kein Ziegel), alle Teil des Baus: zwei Hallenessen stehen in
    der Halle und gehen durchs Dach, hinten auf der Westseite (7,0 m) und in der Mitte auf der
    Ostseite (7,6 m), je breiter Fuss bis ueber den Dachanschluss, Schulter, verjuengter Schaft,
    Kranz; der Kesselschornstein rechts hinten (9,0 m, der hoechste) hat
    einen breiten Sockel, an den der Feuerkasten des Kessels mit einem Fuchs anschliesst, und
    oben fuehrt das eiserne Rauchrohr vom Kessel hinein.
  - Rechts hinten ein grosser stehender, genieteter Kessel (Durchmesser 2,0 m, mit Dom 4,3 m;
    Nutzervorgabe 2026-12-20 spaet: der Kessel kann groesser) auf gemauertem Feuerkasten mit einer kleinen,
    eisern gerahmten Feuertuer nach Sueden (Tuerfluegel offen), Dampfdom aus Kupfer, Kupferrohr
    zum Zylinder; daneben Kohlehaufen mit Schaufel.
  - Rechts in der Mitte eine Balancier-Dampfmaschine im Freien: stehender Zylinder auf einem
    Steinsockel an der Hallenwand, Schwinghebel (Balancier) auf zwei Holzboecken, Pleuel zur
    Kurbel am grossen Schwungrad. Alles liegt in Ebenen parallel zur Front, die Kamera sieht
    es von vorn. Hinter dem Schwungrad laeuft ein Treibriemen von der Riemenscheibe schraeg
    hoch durch einen Schlitz in die Halle.
  - Rechts vorn ein Dampfhammer im Hof: zwei schraege Gussstaender, Querhaupt mit Zylinder,
    Fuehrungen, darin der Baer ueber der Schabotte mit gluehendem Werkstueck; daneben eine
    gemauerte Esse und ein Stapel Panzerplatten.

Bewegte Teile (eigene Objekte, alle mit Ursprung im Modellursprung und in Ruhestellung
gebaut wie im Saegewerk; das Spiel setzt die Transformationen):
  dampf_schwungrad  Schwungrad, Welle, Kurbel mit Zapfen, Riemenscheibe
                    (dreht um die Achse parallel zu Y durch (XC, ZC))
  dampf_balancier   Schwinghebel mit den beiden Endzapfen (wippt um die Achse parallel zu Y
                    durch (XP, ZP))
  dampf_pleuel      Pleuel vom rechten Balancierende zum Kurbelzapfen (ebene Bewegung)
  dampf_kolben      Kolbenstange mit Kreuzkopf (laeuft senkrecht, haengt am linken Ende)
  dampf_baer        Baer des Dampfhammers mit Gesenk und Kolbenstange (faellt senkrecht)
Ruhestellung: Kurbelzapfen bei KW0 = 0 Grad (genau oestlich der Welle, auf Wellenhoehe),
Balancier waagerecht, Baer ganz oben.

Farbmarker: Rundschild stamm_zahnrad am Torgiebel, an der Westwand (Sockel), am Hallengiebel
hinten, am Kessel nach Sueden und nach Ostsuedost und am Sockel des Kesselschornsteins (Osten); Firmenbrett ueber dem Tor als stamm_bruestung,
der First der Laterne als stamm_dach.

Arbeitseffekte (effekt()): Rauch aus allen drei Schornsteinen, weisser Dampf am Zylinder der
Maschine, am Hammerzylinder und am Dampfdom des Kessels, Funken am Amboss,
kleine Flamme auf der Esse.

Kopplung (Vorschlag fuers Spiel): das Schwungrad treibt alles. Aus dem Kurbelwinkel phi folgt
der Balancierwinkel theta ueber das Gelenkviereck |E - K| = Pleuellaenge (E = Ostende des
Balanciers, K = Kurbelzapfen), daraus Pleuel (zwei Gelenkpunkte) und Kolben (dz = -L1 sin theta).
Der Hammer schlaegt einmal je Umdrehung (Fallweg HUB).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: Zahnrad --------------------------------------------------------------

def zeichen_zahnrad():
    """Zahnrad mit acht Zaehnen und Nabenloch. Volle Flaechen, bei 64 px zaehlt die
    Silhouette."""
    a = np.arctan2(ZY, ZX)
    zahn = np.cos(8 * a) > 0.05
    rad = ZR < np.where(zahn, 0.64, 0.47)
    loch = ZR < 0.17
    return rad & ~loch


zeichen_neu('stamm_zahnrad', zeichen_zahnrad)


# --- Texturen -------------------------------------------------------------------------------

def tex_wand(rng):
    """Bretterwand der Halle fuer v_fit (Sockel 1,00 m bis Traufe 3,90 m = eine Kachel, 2 m
    breit = ein Joch): senkrechte Bretter wie 'bretter', Pfosten am Kachelrand, oben Rahm,
    unten Schwelle, ein Riegel unter dem Fenster; das Fenster mit Holzrahmen, Kreuzsprossen
    und schwachem warmem Schein (keine Emission)."""
    col = tex_bretter(rng, n=10, basis=(92, 64, 42), fugen=True)
    holz = tex_bretter(rng, n=1, basis=(84, 58, 38), fugen=False)
    d = np.minimum(XX, 1 - XX)
    balken = (d < 0.04) | (YY < 0.07) | (YY > 0.93) | ((YY > 0.70) & (YY < 0.75))
    col = mische(col, holz, balken)
    dx = XX - 0.5
    rahmen = (np.abs(dx) < 0.19) & (YY > 0.20) & (YY < 0.68)
    fenster = (np.abs(dx) < 0.155) & (YY > 0.235) & (YY < 0.645)
    col = mische(col, farbe(122, 90, 58) * (1 + 0.06 * rausch(rng, 80))[..., None], rahmen & ~fenster)
    glas = mische(farbe(40, 46, 56), farbe(70, 78, 88), glatt(0.5, 0.25, YY))
    glas = mische(glas, farbe(96, 56, 32), glatt(0.45, 0.64, YY) * 0.55)
    glas = glas * (1 + 0.05 * rausch(rng, 60))[..., None]
    sprosse = (np.abs(dx) < 0.012) | (np.abs(YY - 0.44) < 0.012)
    glas = mische(glas, farbe(96, 70, 46), sprosse)
    return mische(col, glas, fenster)


def tex_luefter(rng):
    """Lamellen des Lueftungsaufsatzes: sechs schraege Bretter je Kachel, dazwischen dunkle
    Schlitze, Pfosten am Kachelrand."""
    t = (YY * 6) % 1.0
    holz = farbe(84, 70, 58) * (1 + 0.10 * rausch(rng, 70, 6))[..., None]
    col = mische(holz * 1.25, holz * 0.8, glatt(0.0, 0.6, t))
    col = mische(col, farbe(16, 12, 10), glatt(0.66, 0.72, t))
    d = np.minimum(XX, 1 - XX)
    return mische(col, farbe(72, 52, 36), glatt(0.06, 0.045, d))


def tex_schwungrad(rng):
    """Schwungrad fuer runde Scheiben (uv_rund): Kranz und sechs Speichen aus Gusseisen,
    dazwischen dunkel (die Scheibe ist nicht durchbrochen)."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    guss = farbe(112, 106, 100) * (1 + 0.08 * rausch(rng, 60))[..., None]
    col = np.ones((N, N, 3)) * farbe(20, 16, 14)
    speiche = np.zeros((N, N))
    for k in range(6):
        a = math.pi / 3 * k
        quer = np.abs(dx * math.sin(a) - dy * math.cos(a)) * 2
        laengs = (dx * math.cos(a) + dy * math.sin(a)) * 2
        speiche = np.maximum(speiche, glatt(0.09, 0.065, quer) * (laengs > 0))
    col = mische(col, guss * 0.9, speiche * (r < 0.82))
    col = mische(col, guss, glatt(0.72, 0.75, r))
    col = mische(col, guss * 1.12, glatt(0.26, 0.23, r))
    return mische(col, farbe(34, 30, 27), glatt(0.08, 0.06, r))


def tex_kupfer(rng):
    col = np.ones((N, N, 3)) * farbe(170, 98, 58)
    col *= (1 + 0.10 * fbm(rng, 6, 3))[..., None]
    return mische(col, farbe(70, 118, 96), glatt(1.4, 2.2, rausch(rng, 24)) * 0.5)   # Gruenspan


def tex_stahl(rng):
    """Blankes Eisen fuer Kolbenstangen und Gesenk, heller als 'eisen'."""
    col = np.ones((N, N, 3)) * farbe(150, 154, 160)
    return col * (1 + 0.06 * rausch(rng, 90, 8) + 0.04 * rausch(rng, 160))[..., None]


def tex_kessel(rng):
    """Genietetes Blech (Zylinder, Hammerzylinder, Panzerrumpf): Platten mit Naehten und
    Nietreihen, zwei Plattenreihen je Kachel."""
    col = tex_eisen(rng) * 1.15
    fy = (YY * 2) % 1.0
    reihe = np.floor(YY * 2)
    fx = (XX * 2 + 0.5 * (reihe % 2)) % 1.0
    dy = np.minimum(fy, 1 - fy)
    dx = np.minimum(fx, 1 - fx)
    col *= (1 - 0.45 * np.maximum(glatt(0.03, 0.01, dy), glatt(0.03, 0.01, dx)))[..., None]
    k = (XX * 12) % 1.0
    niet = glatt(0.30, 0.18, np.hypot(np.minimum(k, 1 - k) * 2, (dy - 0.06) * 12))
    return col * (1 + 0.40 * niet)[..., None]


def tex_kohle(rng):
    """Kohlehaufen: schwarze Brocken mit matten Glanzkanten."""
    f1, f2, z = voronoi(rng, 60)
    e = f2 - f1
    ton = (0.7 + 0.6 * rng.random(60))[z]
    col = np.ones((N, N, 3)) * farbe(34, 33, 36) * ton[..., None]
    col *= (1 + 3.0 * licht_von_oben(np.clip(e / 0.04, 0, 1)))[..., None]
    return mische(farbe(12, 11, 12), col, glatt(0.004, 0.012, e))


def tex_riemen(rng):
    """Lederriemen: braun, laengs gemasert, dunkle Kanten."""
    col = np.ones((N, N, 3)) * farbe(104, 62, 36)
    col *= (1 + 0.12 * rausch(rng, 6, 60) + 0.05 * rausch(rng, 120))[..., None]
    d = np.minimum(XX, 1 - XX)
    return col * (1 - 0.35 * glatt(0.08, 0.02, d))[..., None]


textur_neu('dampfhalle_wand', tex_wand, kachel_m=2.0)
textur_neu('dampfhalle_luefter', tex_luefter, kachel_m=0.5, beidseitig=True)
textur_neu('dampfhalle_rad', tex_schwungrad, kachel_m=1.0)
textur_neu('dampfhalle_kupfer', tex_kupfer, kachel_m=0.6)
textur_neu('dampfhalle_stahl', tex_stahl, kachel_m=0.6)
textur_neu('dampfhalle_kessel', tex_kessel, kachel_m=1.0)
textur_neu('dampfhalle_riemen', tex_riemen, kachel_m=0.5)
textur_neu('dampfhalle_kohle', tex_kohle, kachel_m=0.8)


# --- Masse ----------------------------------------------------------------------------------

M = 'steam_factory'
# Halle
XM, HB = -1.55, 2.20            # Mitte (x) und halbe Breite der Halle
XW0, XW1 = XM - HB, XM + HB     # Westwand -3,75, Ostwand 0,65
YF, YB = -4.30, 3.70            # Torgiebel, Hallengiebel hinten
ZS = 1.00                       # Bruchsteinsockel
ZT = 3.90                       # Traufe
NEIG = 0.70                     # Dachneigung (35 Grad)
LW, ZL0 = 0.70, 4.95            # Laterne: halbe Breite, Fuss (Oberkante des Hauptdachs)
ZF, NL = 5.85, 0.60             # First der Laterne, Neigung ihres Dachs
ZL = ZF - LW * NL               # Oberkante der Laternenwand (5,43)
UE = 0.25                       # Dachueberstand (bis an die Footprintkante)
TB, TH, TT = 1.80, 3.20, 2.00   # Tor: halbe Breite, Hoehe, Tiefe des Hallenschlunds
# Kessel (stehend) auf gemauertem Feuerkasten
BX, BY = 2.40, 2.30             # Mitte
RF, ZFK = 1.22, 0.90            # Feuerkasten: Eckradius, Hoehe
RK = 1.00                       # Kesselmantel
# Dampfmaschine
XC, ZC, YW = 3.05, 1.00, -0.10  # Schwungradwelle (laengs Y): x, Hoehe; Ebene des Rads
RW, KR, KW0 = 0.85, 0.25, 0.0   # Schwungrad, Kurbelradius, Kurbelwinkel in Ruhe (von +x nach +z)
XP, ZP = 2.00, 3.00             # Drehpunkt des Balanciers
L1, L2 = 0.80, XC - XP          # Arm zum Kolben (Westen), Arm zum Pleuel (Osten)
YE = -0.40                      # Ebene von Balancier und Zylinder
YK, YR = YE - 0.10, YE - 0.11   # Ebene der Kolbenstange, des Pleuels
XZ = XP - L1                    # Zylinderachse (1,20)
YRI = 0.18                      # Ebene des Treibriemens
XB, ZB, RB = 0.00, 3.45, 0.25   # Riemenscheibe in der Halle (verdeckt, nur fuer den Riemen)
RA = 0.35                       # Riemenscheibe an der Schwungradwelle
# Dampfhammer
XH, YH = 2.45, -3.10
HUB = 0.50                      # Fallweg des Baers
# Schornsteine: Hallenessen (durchs Westdach hinten, durchs Ostdach in der Mitte), Kesselschornstein
SX1, SY1 = XM - 1.40, 2.60
SX2, SY2 = 2.95, 4.10
SX3, SY3 = XM + 1.40, -1.30
SEG = 12                        # Ecken der runden Schornsteine (30 Grad: glatt schattiert)
RS, HK = 0.72, 9.00             # Kesselschornstein: Sockelradius, Hoehe


def dach_z(dx):
    """Oberkante des Hauptdachs im Abstand dx von der Hallenmitte (ab der Laterne)."""
    return ZL0 - (dx - LW) * NEIG


def schlot(b, mx, my, ringe, kranz, seg=SEG):
    """Runder gemauerter Schornstein aus Bruchstein (Nutzervorgabe 2026-12-25): Ringe
    [(r, z, n), ...] von unten nach oben, dann kranz = (r, z0, z1, n) als auskragender Kopf,
    oben ein Band und ein dunkler Schlund (keine Glut im Schlot, Nutzervorgabe 2026-12-10).
    n = ganze Kacheln um den Umfang bis zum naechsten Ring: so schliesst die Steinnaht, und
    weil v mit derselben Kachelgroesse laeuft wie u, werden die Steine nicht gestaucht. Eine
    Flaeche zeigt genau nach Osten (Mauervorlage des Kesselschornsteins)."""
    a0 = -math.pi / seg
    ring = lambda r, z: kreis(r, z, seg, a0=a0, mx=mx, my=my)
    rk, z0, z1, nk = kranz
    prof = ringe + [(rk, z0, nk), (rk, z1, nk)]
    v = 0.0
    for (ra, za, n), (rc, zc, _) in zip(prof, prof[1:]):
        unten, oben = ring(ra, za), ring(rc, zc)
        v1 = v + math.hypot(rc - ra, zc - za) * n / (math.pi * (ra + rc))
        for j in range(seg):
            k = (j + 1) % seg
            u0, u1 = mx + n * j / seg, mx + n * (j + 1) / seg
            b.flaeche([unten[j], unten[k], oben[k], oben[j]], [(u0, v), (u1, v), (u1, v1), (u0, v1)], 'stein')
        v = v1
    i, zu = ringe[-1][0] - 0.06, z1 - 0.20
    pfad = lambda r: [(x, y) for x, y, _ in ring(r, 0.0)] + [ring(r, 0.0)[0][:2]]
    band(b, pfad(rk), pfad(i), z1, 'stein')
    poly(b, ring(i, zu), 'dunkel', (0, 0, 1))
    wand(b, pfad(i)[::-1], zu, z1, 'dunkel')


def kiste(b, mitte, groesse, mat):
    """Quader ohne Boden (10 Dreiecke)."""
    cx, cy, cz = mitte
    hx, hy, hz = (g / 2 for g in groesse)
    r = [(cx - hx, cy - hy), (cx + hx, cy - hy), (cx + hx, cy + hy), (cx - hx, cy + hy)]
    wand(b, r + r[:1], cz - hz, cz + hz, mat)
    poly(b, [(x, y, cz + hz) for x, y in r], mat, (0, 0, 1))


def kantholz(b, a, c, w, h=None, mat='balken', enden=True):
    """Vierkant von a nach c (nicht senkrecht nach unten); w quer in der Ebene der Biegung,
    h quer dazu."""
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


def scheibe_y(b, mitte, r, dicke, mat_rand, mat_flaeche, seg):
    """Rad mit Achse parallel zu Y: Kranz (Drehkoerper) und zwei Scheiben mit Radbild."""
    x, y, z = mitte
    with trafo(b, Matrix.Translation(mitte) @ Matrix.Rotation(math.pi / 2, 4, 'X')):
        dreh(b, [(r, -dicke / 2), (r, dicke / 2)], mat_rand, seg=seg)
    scheibe(b, (x, y - dicke / 2, z), r, mat_flaeche, (0, -1, 0), seg=seg, uv_rund=True)
    scheibe(b, (x, y + dicke / 2, z), r, mat_flaeche, (0, 1, 0), seg=seg, uv_rund=True)


def schild(b, ort, r, richtung):
    scheibe(b, ort, r, 'stamm_zahnrad', richtung, seg=10, uv_rund=True)


# =============================================================================
# Dampfmaschinenhalle  (Footprint 8 x 10, Eingang -Y)
# =============================================================================

TEILE = ('dampf_schwungrad', 'dampf_balancier', 'dampf_pleuel', 'dampf_kolben', 'dampf_baer')


def dampfhalle():
    b = Bau()
    t = {n: Bau() for n in TEILE}
    _halle(b)
    _schornsteine(b)
    _kessel(b)
    _maschine(b, t)
    _hammer(b, t)
    _skelett()
    return [b.objekt(M)] + [t[n].objekt(n) for n in TEILE]


def _halle(b):
    """Werkhalle: Bruchsteinsockel, Bretterwaende mit Pfosten, Steinpfeiler an Ecken und Tor,
    Bretter in den Giebeln, Satteldach mit Laterne, Tor mit Rolltor, Hallenschlund, Vorplatz."""
    gl, gr, yt = XM - TB, XM + TB, YF + TT
    # --- Sockel aus Bruchstein (am Tor offen), darueber Bretter (Fenster in der Textur) ---
    wand(b, [(gr, YF), (XW1, YF), (XW1, YB), (XW0, YB), (XW0, YF), (gl, YF)], 0.0, ZS, 'stein')
    wand(b, [(XW1, YF), (XW1, YB)], ZS, ZT, 'dampfhalle_wand', v_fit=True)
    wand(b, [(XW0, YB), (XW0, YF)], ZS, ZT, 'dampfhalle_wand', v_fit=True)
    giebel = [(HB, ZS), (HB, ZT), (LW, ZL0), (LW, ZL), (0.0, ZF), (-LW, ZL), (-LW, ZL0), (-HB, ZT)]
    vorn = [(-HB, ZS), (-TB, ZS), (-TB, TH), (TB, TH), (TB, ZS)] + giebel
    poly(b, [(XM + x, YF, z) for x, z in vorn], 'bretter', (0, -1, 0))
    poly(b, [(XM + x, YB, z) for x, z in [(-HB, ZS)] + giebel], 'bretter', (0, 1, 0))

    # --- Steinpfeiler an den Ecken und am Tor, Pfosten an den Jochgrenzen -----------------
    # Die Pfeiler stehen nach aussen vor und greifen nur wenig in die Wand: innen bleibt
    # Platz fuer die Pfosten des Skeletts.
    for sx, x in ((-1, XW0), (1, XW1)):
        for sy, y in ((-1, YF), (1, YB)):
            kiste(b, (x + sx * 0.05, y + sy * 0.05, 3.75 / 2), (0.28, 0.28, 3.75), 'stein')
    for x in (gl - 0.16, gr + 0.16):
        kiste(b, (x, YF - 0.04, TH / 2), (0.32, 0.24, TH), 'stein')
    for x in (XW0, XW1):
        for y in (-2.30, -0.30, 1.70):
            pfosten(b, x, y, ZS, ZT - 0.02, 0.20, 'balken')

    # --- Dach: Schindeln bis zur Laterne, Lamellenwaende, Laternendach mit Anstrich -------
    with trafo(b, Matrix.Translation((XM, 0, 0))):
        dach_first(b, [(LW, ZL0), (HB + UE, dach_z(HB + UE))], YF - UE, YB + UE,
                   mat='schindel', first=None)
        dach_first(b, [(0.0, ZF), (LW + 0.22, ZF - (LW + 0.22) * NL)], YF - 0.20, YB + 0.20,
                   mat='schindel', first='stamm_dach', first_m=0.32)
    for sx in (-1, 1):
        x = XM + sx * LW
        poly(b, [(x, YF, ZL0), (x, YB, ZL0), (x, YB, ZL), (x, YF, ZL)], 'dampfhalle_luefter', (sx, 0, 0))

    # --- Tor: Hallenschlund (dunkel, keine Glut), Panzerrumpf auf Boecken, Laufkran ---------
    poly(b, [(gl, YF, 0.012), (gr, YF, 0.012), (gr, yt, 0.012), (gl, yt, 0.012)], 'dunkel', (0, 0, 1))
    poly(b, [(gl, YF, TH), (gr, YF, TH), (gr, yt, TH), (gl, yt, TH)], 'dunkel', (0, 0, -1))
    for x, s in ((gl, 1), (gr, -1)):
        poly(b, [(x, YF, 0.0), (x, yt, 0.0), (x, yt, TH), (x, YF, TH)], 'dunkel', (s, 0, 0))
    poly(b, [(gl, yt, 0.0), (gr, yt, 0.0), (gr, yt, TH), (gl, yt, TH)], 'dunkel', (0, -1, 0))
    for y in (YF + 0.75, YF + 1.65):
        kiste(b, (XM, y, 0.17), (1.10, 0.20, 0.34), 'balken')
    RP = 0.55
    rohr(b, [(XM, YF + 0.45, 0.34 + RP), (XM, YF + 1.90, 0.34 + RP)], RP, 'dampfhalle_kessel', seg=8,
         enden=False)
    scheibe(b, (XM, YF + 0.45, 0.34 + RP), RP, 'eisen', (0, -1, 0), seg=8)
    # Laufkran quer unter der Decke, Katze, Kette mit Haken ueber dem Rumpf
    yk = YF + 1.25
    kantholz(b, (gl + 0.01, yk, TH - 0.18), (gr - 0.01, yk, TH - 0.18), 0.22, 0.16)
    kiste(b, (XM + 0.35, yk, TH - 0.36), (0.30, 0.26, 0.20), 'eisen')
    kiste(b, (XM + 0.35, yk, (TH - 0.46 + 1.95) / 2), (0.04, 0.04, TH - 0.46 - 1.95), 'eisen')
    kiste(b, (XM + 0.35, yk, 1.88), (0.16, 0.06, 0.14), 'eisen')
    # Werkzeugbrett an der linken Wand des Schlunds (Zangen, Hammer, Schluessel)
    xw = gl + 0.012
    poly(b, [(xw, YF + 0.55, 1.10), (xw, YF + 1.75, 1.10), (xw, YF + 1.75, 2.10), (xw, YF + 0.55, 2.10)],
         'bretter', (1, 0, 0))
    for k, (y, h) in enumerate(((0.75, 0.50), (1.00, 0.36), (1.25, 0.56), (1.50, 0.42))):
        kiste(b, (xw + 0.02, YF + y, 1.95 - h / 2), (0.04, 0.05, h), 'eisen')
        kiste(b, (xw + 0.03, YF + y, 1.95 - h - 0.03), (0.05, 0.14 if k % 2 else 0.08, 0.07), 'eisen')

    # --- Rolltor oben (auf den Torpfeilern), Firmenbrett, Schild -----------------------------
    rohr(b, [(gl - 0.10, YF - 0.21, TH + 0.21), (gr + 0.10, YF - 0.21, TH + 0.21)], 0.20, 'eisen', seg=6)
    for x in (gl - 0.16, gr + 0.16):
        kiste(b, (x, YF - 0.16, TH + 0.21), (0.06, 0.32, 0.46), 'eisen')
    tk = kachel('stamm_bruestung')
    x0, x1, z0, z1 = gl + 0.05, gr - 0.05, TH + 0.47, TH + 0.79
    poly(b, [(x0, YF - 0.02, z0), (x1, YF - 0.02, z0), (x1, YF - 0.02, z1), (x0, YF - 0.02, z1)],
         'stamm_bruestung', (0, -1, 0), [(x0 / tk, 0.04), (x1 / tk, 0.04), (x1 / tk, 0.31), (x0 / tk, 0.31)])
    schild(b, (XM, YF - 0.03, 4.47), 0.38, (0, -1, 0))

    # --- Schilde: Westwand (am Sockel unter dem mittleren Pfosten), Giebel hinten ----------
    schild(b, (XW0 - 0.03, -0.30, 0.60), 0.36, (-1, 0, 0))
    schild(b, (XM, YB + 0.03, 2.70), 0.45, (0, 1, 0))

    # --- Vorplatz: Platten vor dem Tor und im Hammerhof -------------------------------------
    platz = [(XM - 2.0, -4.97), (3.95, -4.97), (3.95, -2.25), (XW1 + 0.30, -2.25),
             (XW1 + 0.30, YF), (XM - 2.0, YF)]
    poly(b, [(x, y, 0.015) for x, y in platz], 'platten', (0, 0, 1))


def _schornsteine(b):
    """Drei runde, gemauerte Schornsteine aus Bruchstein. Hallenessen (West hinten, Ost Mitte): stehen
    in der Halle (Fuss ab dem Boden), der breite Fuss reicht bis ueber den hoechsten
    Dachanschluss, darueber Schulter, verjuengter Schaft und Kranz; beide stehen zwischen zwei
    Bindern des Skeletts. In der Halle ist der Fuss schmaler (Abstand zu den Pfosten), er wird
    erst dicht unter dem Dach auf 0,54 breiter. Kesselschornstein (hoeher als die beiden, Nutzervorgabe 2026-12-25):
    breiter runder Sockel mit Mauervorlage nach Osten, Schulter, Gesims, Schaft, Kranz; der
    Feuerkasten des Kessels schliesst ueber einen gemauerten Fuchs an den Sockel an."""
    schlot(b, SX1, SY1, [(0.48, 0.0, 2), (0.48, 3.78, 2), (0.54, 4.00, 2), (0.54, 5.00, 2), (0.46, 5.30, 2), (0.39, 6.62, 2)],
           (0.50, 6.68, 7.00, 2))
    effekt(M, 'rauch', (SX1, SY1, 7.05), staerke=1.3)
    schlot(b, SX3, SY3, [(0.48, 0.0, 2), (0.48, 3.78, 2), (0.54, 4.00, 2), (0.54, 5.00, 2), (0.46, 5.30, 2), (0.39, 7.22, 2)],
           (0.50, 7.28, 7.60, 2))
    effekt(M, 'rauch', (SX3, SY3, 7.65), staerke=1.3)
    schlot(b, SX2, SY2, [(RS, 0.0, 3), (RS, 1.55, 3), (0.50, 2.12, 2), (0.56, 2.16, 2),
                        (0.56, 2.30, 2), (0.49, 2.35, 2), (0.38, HK - 0.48, 2)],
           (0.50, HK - 0.40, HK, 2))
    effekt(M, 'rauch', (SX2, SY2, HK + 0.05), staerke=1.5)
    # Mauervorlage am Sockel nach Osten: ebene Flaeche fuer das Stammeszeichen
    kiste(b, (SX2 + 0.555, SY2, 0.64), (0.39, 0.84, 1.28), 'stein')
    # Fuchs: niedriger Mauerkanal vom Feuerkasten zum Sockel, auf der Linie der beiden Mitten
    dx, dy = SX2 - BX, SY2 - BY
    y0, y1 = RF * 0.80, math.hypot(dx, dy) - RS + 0.12
    with trafo(b, Matrix.Translation((BX, BY, 0)) @ Matrix.Rotation(-math.atan2(dx, dy), 4, 'Z')):
        kiste(b, (0.0, (y0 + y1) / 2, 0.30), (0.56, y1 - y0, 0.60), 'stein')


def _kessel(b):
    """Stehender, genieteter Kessel auf gemauertem Feuerkasten (Zehneck, eine Flaeche genau
    nach Sueden): kleine Feuertuer mit eisernem Rahmen und offenem Fluegel, Dampfdom aus
    Kupfer, eisernes Rauchrohr in den Kesselschornstein, Kohlehaufen mit Schaufel."""
    with trafo(b, Matrix.Translation((BX, BY, 0))):
        dreh(b, [(RF + 0.05, 0.0), (RF, 0.12), (RF, ZFK), (RK + 0.04, ZFK + 0.08)], 'stein', seg=10)
        dreh(b, [(RK, ZFK + 0.05), (RK, 3.40), (0.75, 3.72), (0.32, 3.86)], 'dampfhalle_kessel', seg=10)
        dreh(b, [(0.32, 3.84), (0.32, 4.12), (0.38, 4.16), (0.38, 4.24), (0.0, 4.32)], 'dampfhalle_kupfer',
             seg=6)
    effekt(M, 'rauch', (BX, BY, 4.36), staerke=0.35, farbe=(0.93, 0.93, 0.90))
    # Feuertuer: Rahmen, kleine Glut, offener Fluegel (Angel links)
    yt = BY - RF * math.cos(math.radians(18)) - 0.008
    poly(b, [(BX - 0.25, yt, 0.24), (BX + 0.25, yt, 0.24), (BX + 0.25, yt, 0.76), (BX - 0.25, yt, 0.76)],
         'eisen', (0, -1, 0))
    poly(b, [(BX - 0.14, yt - 0.008, 0.36), (BX + 0.14, yt - 0.008, 0.36), (BX + 0.14, yt - 0.008, 0.64),
             (BX - 0.14, yt - 0.008, 0.64)], 'glut', (0, -1, 0))
    hx, hy = BX - 0.26, yt - 0.01
    fx, fy = hx - 0.40 * 0.5, hy - 0.40 * 0.866
    poly(b, [(hx, hy, 0.27), (fx, fy, 0.27), (fx, fy, 0.73), (hx, hy, 0.73)], 'eisen', (0.866, -0.5, 0))
    # Schilde am Kesselmantel (nach Sueden und Ostsuedost) und am Schornsteinsockel (Osten)
    am = RK * math.cos(math.radians(18)) + 0.03
    schild(b, (BX, BY - am, 2.30), 0.40, (0, -1, 0))
    w = math.radians(-18)
    schild(b, (BX + am * math.cos(w), BY + am * math.sin(w), 2.30), 0.40, (math.cos(w), math.sin(w), 0))
    schild(b, (SX2 + 0.75 + 0.015, SY2, 0.80), 0.40, (1, 0, 0))
    # Rauchrohr vom Kesselscheitel in den Schornsteinschaft
    rohr(b, [(BX, BY + 0.55, 3.70), (BX, BY + 0.55, 4.10), (SX2 - 0.07, SY2 - 0.30, 4.10)], 0.14, 'eisen',
         seg=6, enden=False)
    # Kohlehaufen mit Schaufel (rechts vor dem Kessel, hinter dem Lagerbock des Schwungrads)
    with trafo(b, Matrix.Translation((3.55, 0.95, 0))):
        dreh(b, [(0.40, 0.0), (0.25, 0.29), (0.0, 0.40)], 'dampfhalle_kohle', seg=6)
    kantholz(b, (3.40, 0.88, 0.25), (3.18, 0.74, 1.02), 0.04)
    kiste(b, (3.41, 0.89, 0.22), (0.20, 0.04, 0.20), 'eisen')


def _maschine(b, t):
    """Balancier-Dampfmaschine vor der Ostwand; die bewegten Teile gehen nach t[...]."""
    rad, bal, pl, kb = (t[n] for n in TEILE[:4])

    # --- Zylinder auf Steinsockel, Schieberkasten, Dampfrohr vom Kessel --------------------
    kiste(b, (XZ, YE, 0.275), (0.56, 0.56, 0.55), 'stein')
    with trafo(b, Matrix.Translation((XZ, YE, 0))):
        dreh(b, [(0.24, 0.55), (0.24, 1.78), (0.28, 1.80), (0.28, 1.88), (0.10, 1.92)], 'dampfhalle_kessel',
             seg=8, deckel='oben')
    kiste(b, (XZ, YE + 0.30, 1.35), (0.30, 0.16, 0.42), 'eisen')
    rohr(b, [(BX - RK + 0.04, BY, 1.70), (1.30, BY, 1.70), (1.30, 0.02, 1.70), (1.24, -0.08, 1.56)], 0.045,
         'dampfhalle_kupfer', seg=4, enden=False)
    effekt(M, 'rauch', (XZ, YE, 2.00), staerke=0.5, farbe=(0.93, 0.93, 0.90))

    # --- Zwei Holzboecke mit Lager, Drehzapfen ----------------------------------------------
    for sy in (-1, 1):
        y = YE + sy * 0.15
        for sx in (-1, 1):
            kantholz(b, (XP + sx * 0.42, y, 0.0), (XP + sx * 0.06, y, ZP - 0.08), 0.10)
        kiste(b, (XP, y, 1.40), (0.54, 0.08, 0.10), 'balken')
        kiste(b, (XP, y, ZP - 0.06), (0.22, 0.10, 0.12), 'eisen')
    rohr(b, [(XP, YE - 0.22, ZP), (XP, YE + 0.22, ZP)], 0.04, 'eisen', seg=4)

    # --- Balancier (beweglich): flache Raute aus Guss, zwei Endzapfen -----------------------
    umriss = [(XZ - 0.08, ZP - 0.05), (XP, ZP - 0.20), (XC + 0.08, ZP - 0.05),
              (XC + 0.08, ZP + 0.05), (XP, ZP + 0.20), (XZ - 0.08, ZP + 0.05)]
    prisma_xz(bal, umriss, YE - 0.05, YE + 0.05, 'eisen')
    for x in (XZ, XC):
        rohr(bal, [(x, YE - 0.16, ZP), (x, YE + 0.05, ZP)], 0.03, 'dampfhalle_stahl', seg=4)

    # --- Kolbenstange mit Kreuzkopf (beweglich, senkrecht) ----------------------------------
    rohr(kb, [(XZ, YK, 1.45), (XZ, YK, ZP - 0.07)], 0.035, 'dampfhalle_stahl', seg=4, enden=False)
    kiste(kb, (XZ, YK, ZP), (0.10, 0.06, 0.14), 'eisen')

    # --- Pleuel (beweglich) vom Balancierende zum Kurbelzapfen ------------------------------
    kw = math.radians(KW0)
    zapfen = (XC + KR * math.cos(kw), ZC + KR * math.sin(kw))
    kantholz(pl, (XC, YR, ZP), (zapfen[0], YR, zapfen[1]), 0.08, 0.06, mat='eisen')

    # --- Schwungrad mit Welle, Kurbel, Zapfen und Riemenscheibe (beweglich) -----------------
    scheibe_y(rad, (XC, YW, ZC), RW, 0.12, 'eisen', 'dampfhalle_rad', 12)
    rohr(rad, [(XC, -0.36, ZC), (XC, 0.47, ZC)], 0.06, 'eisen', seg=6)
    kantholz(rad, (XC - 0.08, -0.33, ZC), (XC + (KR + 0.06) * math.cos(kw), -0.33, ZC + (KR + 0.06) * math.sin(kw)),
             0.11, 0.06, mat='eisen')
    rohr(rad, [(zapfen[0], -0.30, zapfen[1]), (zapfen[0], YR - 0.06, zapfen[1])], 0.035, 'dampfhalle_stahl', seg=4)
    scheibe_y(rad, (XC, YRI, ZC), RA, 0.12, 'eisen', 'dampfhalle_rad', 8)
    kiste(b, (XC, 0.40, (ZC - 0.06) / 2), (0.30, 0.20, ZC - 0.06), 'stein')     # Lagerbock

    # --- Treibriemen (fest): zwei Trums von der Riemenscheibe schraeg hoch in die Halle ------
    ax, az, bx, bz = XC, ZC, XB, ZB
    d = math.hypot(bx - ax, bz - az)
    ux, uz = (bx - ax) / d, (bz - az) / d
    c = (RA - RB) / d
    h = math.sqrt(1 - c * c)
    zs = []
    for s in (1, -1):
        nx, nz = c * ux - s * h * uz, c * uz + s * h * ux
        p = (ax + RA * nx, az + RA * nz)
        q = (bx + RB * nx, bz + RB * nz)
        f = (p[0] - XW1) / (p[0] - q[0])
        q = (XW1 - 0.01, p[1] + (q[1] - p[1]) * f)
        kantholz(b, (p[0], YRI, p[1]), (q[0], YRI, q[1]), 0.025, 0.10, mat='dampfhalle_riemen', enden=False)
        zs.append(q[1])
    z0, z1 = min(zs) - 0.10, max(zs) + 0.10
    poly(b, [(XW1 + 0.005, YRI - 0.09, z0), (XW1 + 0.005, YRI + 0.09, z0), (XW1 + 0.005, YRI + 0.09, z1),
             (XW1 + 0.005, YRI - 0.09, z1)], 'dunkel', (1, 0, 0))
    G.log('  Riemen trifft die Wand bei z = %.2f und %.2f' % tuple(sorted(zs)))


def _hammer(b, t):
    """Dampfhammer im Hof rechts vorn, Front zur Kamera; der Baer geht nach t['dampf_baer']."""
    br = t['dampf_baer']
    # Schabotte, Amboss, gluehendes Werkstueck
    kiste(b, (XH, YH, 0.175), (0.95, 0.80, 0.35), 'stein')
    kiste(b, (XH, YH, 0.535), (0.50, 0.46, 0.37), 'eisen')
    kiste(b, (XH, YH, 0.77), (0.36, 0.28, 0.10), 'glut')
    effekt(M, 'funken', (XH, YH, 0.86), staerke=0.8)
    # Staender, Querhaupt, Zylinder
    for sx in (-1, 1):
        kantholz(b, (XH + sx * 0.95, YH, 0.0), (XH + sx * 0.56, YH, 2.58), 0.18, 0.30, mat='eisen')
        kiste(b, (XH + sx * 0.25, YH, 1.75), (0.06, 0.20, 1.60), 'eisen')            # Fuehrung
        kiste(b, (XH + sx * 0.53, YH, 1.05), (0.52, 0.10, 0.10), 'eisen')            # Riegel
    kiste(b, (XH, YH, 2.70), (1.40, 0.34, 0.30), 'eisen')
    with trafo(b, Matrix.Translation((XH, YH, 0))):
        dreh(b, [(0.28, 2.85), (0.28, 3.55), (0.12, 3.62)], 'dampfhalle_kessel', seg=8, deckel='oben')
    rohr(b, [(XW1, YH, 3.25), (XH - 0.27, YH, 3.25)], 0.05, 'dampfhalle_kupfer', seg=4, enden=False)
    effekt(M, 'rauch', (XH, YH, 3.65), staerke=0.45, farbe=(0.93, 0.93, 0.90))
    # Baer (beweglich): Block, Gesenk, Kolbenstange; in Ruhe oben
    kiste(br, (XH, YH, 1.65), (0.42, 0.34, 0.50), 'eisen')
    kiste(br, (XH, YH, 1.36), (0.30, 0.30, 0.08), 'dampfhalle_stahl')
    rohr(br, [(XH, YH, 1.90), (XH, YH, 3.45)], 0.05, 'dampfhalle_stahl', seg=6)
    # Esse mit Glut rechts vorn, Plattenstapel hinter dem Hammer
    kiste(b, (3.40, -4.35, 0.40), (0.80, 0.60, 0.80), 'stein')
    poly(b, [(3.15, -4.52, 0.805), (3.65, -4.52, 0.805), (3.65, -4.18, 0.805), (3.15, -4.18, 0.805)],
         'glut', (0, 0, 1))
    effekt(M, 'flamme', (3.40, -4.35, 0.90), staerke=0.5)
    for k, (dx, dy) in enumerate(((0.0, 0.0), (0.05, -0.04), (-0.04, 0.03))):
        kiste(b, (3.38 + dx, -1.85 + dy, 0.03 + 0.06 * k), (0.80, 0.55, 0.06), 'dampfhalle_kessel')


def _skelett():
    """Innenskelett: Halle als Holzbau auf dem Steinsockel (Pfosten je Joch und an den Ecken,
    je Geschoss geteilt; Schwelle und Riegel an Laengswaenden und Rueckgiebel, Rahm, Zangen,
    Sparren in zwei Stuecken, Laternenpfosten, Laternensparren, First, Laternenpfetten,
    Koenigspfosten im Rueckgiebel). Die Hallenessen stehen zwischen zwei Bindern. Schornsteine,
    Kessel, Maschine, Hammer und Esse zerfallen mit der Huelle."""
    sk = Skelett()
    E, AB = 0.22, 0.20                                 # Abstand zu den Waenden (Pfeiler greifen 0,09 m hinein)
    xl, xr, yf, yb = XW0 + E, XW1 - E, YF + E, YB - E
    joche = [yf, -2.30, -0.30, 1.70, yb]
    Z_S, Z_M, Z_R = 0.08, 1.95, 3.70
    for x in (xl, xr):
        for y in joche:
            sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    # Koenigspfosten im Rueckgiebel bis unter den First
    zf = ZF - AB - 0.05
    sk.kette([(XM, yb, 0.0), (XM, yb, Z_M), (XM, yb, Z_R), (XM, yb, 4.70), (XM, yb, zf)])
    # Schwelle und Riegel: Westwand, Rueckgiebel, Ostwand (vorn ist das Tor)
    for z in (Z_S, Z_M):
        sk.kette([(xl, y, z) for y in joche] + [(XM, yb, z)] + [(xr, y, z) for y in joche[::-1]])
    # Rahm an beiden Laengswaenden, Zangen quer (vorn = Torsturz)
    for x in (xl, xr):
        sk.kette([(x, y, Z_R) for y in joche])
    for y in joche:
        sk.kette([(xl, y, Z_R), (XM, y, Z_R), (xr, y, Z_R)])
    # Sparren, Laternenpfosten, Laternensparren
    dl = LW - 0.15
    zl = ZF - dl * NL - AB          # Laternenpfosten: Abstand, Oberkante
    zu = dach_z(LW) + (LW - dl) * NEIG - AB           # Fuss des Laternenpfostens
    for y in joche:
        for s in (-1, 1):
            x0 = xl if s < 0 else xr
            sk.kette([(x0, y, Z_R), (XM + s * 1.45, y, dach_z(1.45) - AB), (XM + s * dl, y, zu),
                      (XM + s * dl, y, zl), (XM, y, zf)])
    # First und Laternenpfetten
    sk.kette([(XM, y, zf) for y in joche])
    for s in (-1, 1):
        sk.kette([(XM + s * dl, y, zl) for y in joche])

    SKELETTE[M] = sk


auftrag_neu('dampf', 'buildings/steam_factory.glb', dampfhalle, footprint=(8, 10))
