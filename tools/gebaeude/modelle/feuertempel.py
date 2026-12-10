"""Feuertempel (firewarrior_camp): bildet Braves zu Feuerkriegern aus.

Footprint 8 x 8 m (Balance.FIREWARRIOR_CAMP_FOOTPRINT), Eingang nach -Y (Spiel: +Z).
Das groesste Ausbildungsgebaeude: achteckiger Feldsteinbau mit gestuftem Strohdach
(unteres Ringdach, Fachwerktrommel, oberes Zeltdach), auf der Dachspitze eine grosse
eiserne Feuerschale mit Flamme: das Stammeszeichen als Bauteil, dieselbe Schale wie auf
den vier Feuerpfeilern. Vorn ein Torhaus mit dunklem Rundbogentor und Giebel, tief im
Tor ein niedriges Glutbett. Von den schraegen Seiten laufen vier niedrige Mauern zu den
Feuerpfeilern an den Ecken des Footprints; zwischen den beiden vorderen liegt der
gepflasterte Vorhof.

Aus dem Gebaeudeskript (scripts/buildings/firewarrior_camp.gd, training_building.gd,
building.gd): keine festen Punkte am Modell. Einheiten erscheinen und verschwinden in
der Zelle vor der Mitte der Eingangsseite (ausserhalb des Footprints), die
Warteschlange laeuft aussen um den Footprint, der Klickkoerper ist ein Kasten
8 x 2,5 x 8, die Infoleiste sitzt auf 4,4 m (das Dach endet darunter, nur Schale und
Flamme der Spitze ragen bis 4,95 m). Der Platzhalter zeigt, was gewollt ist:
achteckiger Bau, Stufe, Achteckdach, dunkles Tor vorn, vier Feuerschalen an den Ecken.

Farbmarker: Rundschild stamm_feuerschale am Torgiebel, hinten und an beiden Seiten
(die Feuerpfeiler bleiben ohne Schild); stamm_dach (dunkle Strohkappe mit Bogenlinie)
unter der Feuerschale, am First des Torhauses und rundum am Fuss der Trommel. Kein Flag.
"""
from gebaeude_bauen import *

CY = 0.45                      # Mitte des Achtecks: nach hinten gerueckt, vorn bleibt der Vorhof
A0 = math.pi / 8               # erste Ecke: flache Seiten zeigen nach vorn, hinten, links, rechts
R_WAND = 3.00                  # Eckradius der Steinwand
AP = R_WAND * math.cos(A0)     # Abstand der flachen Wandseiten von der Mitte
R_TROMMEL = 1.85               # Fachwerktrommel zwischen den beiden Daechern
SEITE_TROMMEL = 2 * R_TROMMEL * math.sin(A0)
ECKE = 3.4                     # Feuerpfeiler bei (+-ECKE, +-ECKE)


def zeichen_feuerschale():
    """Schale auf einem Fuss, darueber eine einzelne Flamme mit hellem Kern."""
    schale = (ZY < -0.08) & ((ZX / 0.54) ** 2 + ((ZY + 0.08) / 0.34) ** 2 < 1)
    fuss = (np.abs(ZX) < 0.09) & (ZY < -0.38) & (ZY > -0.58)
    sockel = (np.abs(ZX) < 0.27) & (np.abs(ZY + 0.57) < 0.05)

    def tropfen(cx, y0, h, w, schwung):
        t = (ZY - y0) / h
        mitte = cx + schwung * np.sin(t * math.pi) * t
        halb = np.where(t < 0.3, w * np.sqrt(np.clip(1 - ((0.3 - t) / 0.3) ** 2, 0, 1)),
                        w * np.clip(1 - (t - 0.3) / 0.7, 0, 1) ** 1.3)
        return (t >= 0) & (t <= 1) & (np.abs(ZX - mitte) < halb)

    flamme = tropfen(0.0, -0.01, 0.68, 0.30, 0.10) & ~tropfen(0.02, 0.07, 0.36, 0.12, 0.04)
    return schale | fuss | sockel | flamme


zeichen_neu('stamm_feuerschale', zeichen_feuerschale)
# Fachwerk der Trommel: eine halbe Achteckseite = eine Kachel, Pfosten an Ecken und Mitten
material_neu('feuertempel_fachwerk', 'fachwerk', kachel_m=SEITE_TROMMEL / 2)


def achteck(r):
    """Geschlossener Pfad um die Mitte des Tempels, gegen den Uhrzeigersinn."""
    return [(r * math.cos(A0 + k * math.pi / 4), CY + r * math.sin(A0 + k * math.pi / 4))
            for k in range(9)]


def mauer(b, p0, p1, dicke, h, mat='stein'):
    """Niedrige Mauer von p0 nach p1: zwei Seiten und die Krone (6 Dreiecke), Enden offen."""
    (x0, y0), (x1, y1) = p0, p1
    l = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / l * dicke / 2, (x1 - x0) / l * dicke / 2
    t = kachel(mat)
    for s in (1, -1):
        poly(b, [(x0 + s * nx, y0 + s * ny, 0.0), (x1 + s * nx, y1 + s * ny, 0.0),
                 (x1 + s * nx, y1 + s * ny, h), (x0 + s * nx, y0 + s * ny, h)], mat, (s * nx, s * ny, 0),
             uvs=[(0, 0), (l / t, 0), (l / t, h / t), (0, h / t)])
    poly(b, [(x0 + nx, y0 + ny, h), (x1 + nx, y1 + ny, h), (x1 - nx, y1 - ny, h), (x0 - nx, y0 - ny, h)],
         mat, (0, 0, 1))


def feuerpfeiler(b, x, y):
    """Steinpfeiler mit Eisenschale, Kohlebett und kleiner Flamme (glut sparsam). Ohne
    Schild: die Stammesfarbe tragen die vier Wandschilde und die drei stamm_dach-Linien."""
    with trafo(b, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.atan2(y, x), 4, 'Z')):
        dreh(b, [(0.42, 0.0), (0.33, 1.15)], 'stein', seg=4, a0=math.pi / 4,
             a1=math.pi / 4 + 2 * math.pi, deckel='oben')
        dreh(b, [(0.13, 1.15), (0.36, 1.42)], 'eisen', seg=6)
        # Kohlebett buendig am Schalenrand: sonst sieht man innen durch die Rueckseite
        dreh(b, [(0.36, 1.42)], 'dunkel', seg=6, deckel='oben')
        dreh(b, [(0.17, 1.42), (0.0, 1.78)], 'glut', seg=4)


def feuertempel():
    b = Bau()
    mitte = Matrix.Translation((0, CY, 0))
    voll = dict(a0=A0, a1=A0 + 2 * math.pi)

    # --- Achteckiger Feldsteinbau mit ausgestelltem Sockel ---------------------------
    with trafo(b, mitte):
        dreh(b, [(R_WAND + 0.15, 0.0), (R_WAND, 0.42), (R_WAND, 2.0)], 'stein', seg=8, **voll)

    # --- Gestuftes Dach: Ringdach, Fachwerktrommel, Zeltdach mit Anstrich -----------
    # Das Ringdach laeuft oben in die Trommel hinein und die Trommel unter das Zeltdach:
    # sonst bleibt ein Schlitz, durch den die Kamera ins hohle Innere sieht.
    # Das oberste Stueck des Ringdachs ist stamm_dach: die dunkle Kappe steckt fast ganz in
    # der Trommel, die Bogenlinie laeuft knapp davor einmal um den Bau (Farbe von allen Seiten).
    dach_rund(b, [(1.72, 2.90), (2.62, 2.25), (3.30, 1.90)], seg=8, spitze_m=0.4,
              mitte=(0, CY), a0=A0)
    wand(b, achteck(R_TROMMEL), 2.74, 3.58, 'feuertempel_fachwerk', v_fit=True)
    dach_rund(b, [(0.40, 4.36), (2.06, 3.50)], seg=8, spitze_m=0.5, mitte=(0, CY), a0=A0)

    # --- Grosse Feuerschale auf der Dachspitze --------------------------------------
    # Dieselbe Schale wie auf den Pfeilern, das Dach zeigt so das Stammeszeichen. Achteckig
    # und gedreht wie das Dach: die Schale schliesst das Loch im Zeltdach (r 0,40) ohne Keile.
    with trafo(b, mitte):
        dreh(b, [(0.28, 4.18), (0.58, 4.52)], 'eisen', seg=8, **voll)
        dreh(b, [(0.58, 4.52)], 'dunkel', seg=8, deckel='oben', **voll)
        dreh(b, [(0.32, 4.52), (0.0, 4.95)], 'glut', seg=4)

    # --- Torhaus vorn: Steingiebel mit dunklem Rundbogentor -------------------------
    YK = CY - AP                    # Wandlinie des Achtecks vorn
    YG = YK - 0.55                  # Front des Torhauses
    GW, GH, GF = 1.08, 2.20, 2.76   # halbe Breite, Traufhoehe, Giebelspitze
    TOR, TIEF = 0.68, 0.36      # flacher als der ausgestellte Sockel dahinter
    tor_bogen = bogen(-TOR, TOR, 1.12, 0.55, 6)
    front = ([(-GW, 0.0), (-TOR, 0.0)] + tor_bogen
             + [(TOR, 0.0), (GW, 0.0), (GW, GH), (0.0, GF), (-GW, GH)])
    poly(b, [(x, YG, z) for x, z in front], 'stein', (0, -1, 0))
    for sx in (-1, 1):
        poly(b, [(sx * GW, YG, 0.0), (sx * GW, CY - 1.9, 0.0), (sx * GW, CY - 1.9, GH), (sx * GW, YG, GH)],
             'stein', (sx, 0, 0))
    tor_pfad = [(-TOR, 0.0)] + tor_bogen + [(TOR, 0.0)]
    for (xa, za), (xb, zb) in zip(tor_pfad, tor_pfad[1:]):
        poly(b, [(xa, YG, za), (xb, YG, zb), (xb, YG + TIEF, zb), (xa, YG + TIEF, za)], 'dunkel')
    poly(b, [(x, YG + TIEF, z) for x, z in tor_pfad], 'dunkel', (0, -1, 0))
    poly(b, [(-TOR, YG, 0.012), (TOR, YG, 0.012), (TOR, YG + TIEF, 0.012), (-TOR, YG + TIEF, 0.012)],
         'dunkel', (0, 0, 1))
    # Glutbett des Tempelfeuers tief im Tor: niedrig und breit (kein leuchtendes Schild)
    poly(b, [(-0.46, YG + TIEF - 0.02, 0.05), (0.46, YG + TIEF - 0.02, 0.05),
             (0.46, YG + TIEF - 0.02, 0.21), (-0.46, YG + TIEF - 0.02, 0.21)], 'glut', (0, -1, 0))
    # Satteldach des Torhauses, laeuft hinten in die Trommel
    neig = (GF - GH) / GW
    dach_first(b, [(0.0, GF + 0.06), (GW + 0.18, GF + 0.06 - (GW + 0.18) * neig)],
               YG - 0.18, CY - R_TROMMEL * math.cos(A0) + 0.05, first_m=0.45)
    # Aufgeschlagene Torfluegel (Bretter sind beidseitig): je eine Haelfte der Oeffnung,
    # oben mit dem halben Bogen; die Angel sitzt am Gewaende, die hohe Kante steht frei
    halb = [(TOR + x, z) for x, z in tor_bogen[:4]]          # Weg ab der Angel, Hoehe
    for sx in (-1, 1):
        fluegel = [(0.0, 0.0), (TOR, 0.0)] + halb[::-1]
        poly(b, [(sx * (TOR + 0.03 + 0.59 * s), YG - 0.02 - 0.81 * s, z) for s, z in fluegel],
             'bretter', (sx * 0.8, -0.6, 0))

    # --- Stammeszeichen: am Torgiebel, hinten und an beiden Seiten -------------------
    scheibe(b, (0, YG - 0.03, 2.12), 0.34, 'stamm_feuerschale', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (0, CY + AP + 0.035, 0.92), 0.45, 'stamm_feuerschale', (0, 1, 0), seg=10, uv_rund=True)
    for sx in (-1, 1):
        scheibe(b, (sx * (AP + 0.035), CY, 0.92), 0.45, 'stamm_feuerschale', (sx, 0, 0), seg=10,
                uv_rund=True)

    # --- Vier niedrige Mauern zu den Feuerpfeilern an den Ecken ---------------------
    d = (AP - 0.13) * math.sqrt(0.5)       # Mauerfuss knapp in der schraegen Wand
    for sx in (-1, 1):
        for sy in (-1, 1):
            mauer(b, (sx * ECKE, sy * ECKE), (sx * d, CY + sy * d), 0.36, 0.56)
            feuerpfeiler(b, sx * ECKE, sy * ECKE)

    # --- Vorhof: Pflaster vom Tor bis an die Grenze ---------------------------------
    poly(b, [(-1.0, YG, 0.015), (1.0, YG, 0.015), (1.7, -3.95, 0.015), (-1.7, -3.95, 0.015)],
         'platten', (0, 0, 1))

    ob = b.objekt('firewarrior_camp')
    # Die Grate der Achteckdaecher sollen kantig bleiben (Knick zwischen zwei Dachflaechen
    # rund 23 Grad, unter der Grenze des Kerns von 40 Grad)
    try:
        ob.data.set_sharp_from_angle(angle=math.radians(18))
    except Exception as fehler:
        log('  feuertempel: set_sharp_from_angle fehlt:', fehler)
    return ob


auftrag_neu('feuertempel', 'buildings/firewarrior_camp.glb', feuertempel, footprint=(8, 8))
