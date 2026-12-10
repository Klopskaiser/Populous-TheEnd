"""Reinkarnationsstaette (reincarnation_site): hier kehrt die Schamanin zurueck.

Footprint 3 x 3 (Balance.REINCARNATION_SITE_FOOTPRINT), Eingang -Y.

Offener Kreis aus vier nach innen gebogenen Steinzaehnen auf den Diagonalen, dazwischen
eine flache Steinschale mit fahlem, grauweissem Seelenlicht. Kein Bodenfleck: die Staette
steht direkt im Gelaende und passt so auf jeden Boden (Nutzervorgabe 2026-12-10). Die Zaehne sind aus ausgebleichtem Stein (reinkarnation_zahn) und werden rundum
hoeher (vorn links der kuerzeste, hinten links der hoechste): eine aufsteigende Spirale. Sie
sind gleichsinnig leicht verdreht, die Spitzen laufen als Wirbel um die freie Mitte. Kein
Dach, keine Mauer, keine Stele: das Bauwerk soll sich klar von der Ritualkammer
unterscheiden (dort Ringmauer, gerade dunkle Menhire, violette Glut).

Aus dem Gebaeudeskript (scripts/buildings/reincarnation_site.gd):
  - Die Schamanin erscheint am Rand (Building.edge_spawn_position(): Zelle vor dem
    Eingang, sonst der Ring um den Footprint), nicht in der Mitte. Das Modell hat keine
    festen Plaetze einzuhalten; die Front (-Y) bleibt zwischen den vorderen Zaehnen offen.
  - Unzerstoerbar (take_damage / apply_destruction_stages tun nichts), einmal je Stamm,
    steht von Anfang an. Fuer die Bau- und Zerstoerungsstufen (falls das Spiel sie doch
    zeigt) ist es trotzdem ein Steinkreis wie die Ritualkammer: jeder Zahn ein eigenes Objekt
    (zahn_<grad>), die Schale bleibt ganz (STEINKREISE, siehe reinkarnation()).
  - Uebersteht als einziges Gebaeude Gelaendeverformung und wird ohne Einebnen gesetzt:
    Zahnfuesse und Schalenwand reichen deshalb 0,25 m in den Boden (TIEF).
  - Der Platzhalter (heller Ring + Stein, Ersatzflagge) entfaellt mit eigenem Modell.

Farbmarker: je Zahn ein Rundschild stamm_mond (Mondsichel mit Punkt) aussen am Ruecken,
leicht nach oben geneigt, also rundum in vier Richtungen; dazu eine schmale Zackenlinie auf
dem Schalenrand (stamm_reinkarnation_rand), die von oben aus jeder Kameradrehung zu sehen ist.
Das Licht ist mit Absicht fast farblos: ein blaues Licht las sich als Stammesfarbe (Stamm 0
ist blau, Gelb und Gruen sind Stamm 2 und 3).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: Mondsichel mit Punkt ------------------------------------------

def zeichen_mond():
    aussen = ((ZX + 0.07) ** 2 + (ZY + 0.04) ** 2) < 0.53 ** 2
    schnitt = ((ZX - 0.13) ** 2 + (ZY - 0.10) ** 2) < 0.43 ** 2
    punkt = ((ZX - 0.21) ** 2 + (ZY - 0.14) ** 2) < 0.12 ** 2
    return (aussen & ~schnitt) | punkt


zeichen_neu('stamm_mond', zeichen_mond)


# --- Seelenlicht: fahl, grauweiss, Bildmitte = Schalenmitte (rund aufgespannt) ------
# Kein Blau, kein Gelb, kein Gruen: das sind Stammesfarben. Die Lichtflaeche ist groesser als
# alle Farbmarker zusammen, also muss sie farblos bleiben (Saettigung unter 0,15).

def tex_licht(rng):
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    w = np.arctan2(dy, dx)
    wirbel = 0.5 + 0.5 * np.sin(3 * w + r * 6.5 + 0.9 * rausch(rng, 5))
    # der helle Kern reicht fast bis an den Rand: die Flaeche soll als Licht lesbar sein,
    # nicht als graue Pfuetze; der Wirbel bleibt als graue Schlieren
    kern = glatt(1.05, 0.10, r)
    hell = 0.62 * kern + 0.38 * wirbel * glatt(1.10, 0.30, r) + 0.05 * rausch(rng, 30)
    col = mische(farbe(112, 122, 126), farbe(186, 198, 200), glatt(0.05, 0.40, hell))
    return mische(col, farbe(242, 245, 238), glatt(0.32, 0.70, hell))


# Die Kachel ist fast weiss: mit mehr Leuchtstaerke ueberstrahlt sie in Godot vermutlich
# (violett 0,9 und glut 1,2 sind viel dunklere Kacheln). Die Schale ist die groesste
# leuchtende Flaeche im Dorf und Godot zeigt Emission heller als Blender: daher nur 0,30.
# Im Spiel nach Augenmass pruefen.
textur_neu('reinkarnation_licht', tex_licht, kachel_m=1.0, leucht=0.30)


# --- Zahnstein: derselbe Findling wie fels, aber ausgebleicht ------------------------
# Die Zaehne sollen sich hell von Boden und Schale abheben (und von den dunklen Menhiren
# der Ritualkammer): gleiche Risse und Flechten, nur heller. Faktor 1,25 statt 1,42,
# damit die Zaehne nicht das hellste Material des Dorfs sind; die Menhire (fels x 1)
# bleiben klar dunkler.

def tex_zahn(rng):
    return tex_fels(rng) * 1.25


textur_neu('reinkarnation_zahn', tex_zahn, kachel_m=1.1)


# --- Anstrich: Zackenlinie auf dem Schalenrand ------------------------------------
# Sichtbar ist v < RAND_B / RAND_KACHEL (v = 0 am unteren Bildrand = Aussenkante der
# Schale). Nur die Linie ist bemalt, der Fels darunter bleibt dunkel (unter 0,40).

RAND_KACHEL = 0.5        # Meter je Kachel
RAND_B = 0.20            # Breite des Schalenrands
RAND_ZACKEN = 3          # Zacken je Kachel (ganzzahlig: kachelbar)
RAND_KACHELN = 10        # Kacheln rund um die Schale


def tex_anstrich_rand(rng):
    v = 1 - YY
    fels = G._basis('fels') * 0.92
    sicht = RAND_B / RAND_KACHEL
    zick = np.abs(((XX * RAND_ZACKEN) % 1.0) - 0.5) * 2
    mitte = sicht * (0.24 + 0.52 * zick)
    maske = glatt(0.062, 0.044, np.abs(v - mitte))
    maske = maske * glatt(-2.1, -1.6, rausch(rng, 40))        # hier und da abgewetzt
    return G._farbe_auf(rng, fels, maske)


anstrich_neu('stamm_reinkarnation_rand', tex_anstrich_rand, kachel_m=RAND_KACHEL, beidseitig=False)


# --- Steinzahn ------------------------------------------------------------------------
# Gebaut im eigenen Achsenkreuz: Fuss im Ursprung, +x zeigt vom Kreis nach aussen, der Zahn
# biegt sich nach -x (zur Mitte). Fuenfeckiger Querschnitt: aussen eine flache Seite (traegt
# das Schild), innen ein Grat.

ZAHN_NEIG = (-8, 6, 20, 34, 46)              # Neigung je Stueck zur Mitte hin (Grad)
ZAHN_LANG = (1.0, 1.0, 1.0, 1.0, 0.7)        # Laenge je Stueck (Anteil), die Spitze ist kuerzer
ZAHN_SKALA = (0.88, 1.0, 0.98, 0.76, 0.42)   # Querschnitt je Ring (Bauch ueber dem Fuss)
ZAHN_A, ZAHN_C = 0.25, 0.37                  # halbe Dicke (radial), halbe Breite
# Die flache Aussenseite ist am Schild gut 0,52 m breit: das Schild (0,50 m) steht nicht ueber.
ZAHN_QUER = ((1.0, -0.80), (1.0, 0.80), (-0.15, 1.0), (-1.0, 0.0), (-0.15, -1.0))
SCHILD_R = 0.25
TIEF = 0.25      # so weit reichen Zahnfuss und Schalenwand in den Boden (schraeges Gelaende)


def zahn(b, laenge, rng, schild='stamm_mond', schild_bei=0.45):
    """Ein gebogener Steinzahn, laenge = Laenge je Stueck (fuenf Stuecke, das letzte ist
    die Spitze). schild_bei = Lage des Schilds auf dem dritten Stueck (0 unten, 1 oben).
    45 Dreiecke, dazu 8 fuers Schild."""
    t = kachel('reinkarnation_zahn')
    linie = [(0.0, 0.0)]
    weg = [0.0]
    for grad, anteil in zip(ZAHN_NEIG, ZAHN_LANG):
        w = math.radians(grad)
        linie.append((linie[-1][0] - laenge * anteil * math.sin(w),
                      linie[-1][1] + laenge * anteil * math.cos(w)))
        weg.append(weg[-1] + laenge * anteil)
    kipp = [0.0] + [math.radians((ZAHN_NEIG[k - 1] + ZAHN_NEIG[k]) / 2) for k in range(1, 5)]
    ringe = []
    for k in range(5):
        x, z = linie[k]
        nx, nz = math.cos(kipp[k]), math.sin(kipp[k])
        ring = []
        for i, (qn, qt) in enumerate(ZAHN_QUER):
            # die flache Aussenseite (Ecken 0, 1) bleibt fast eben: dort sitzt das Schild
            f = ZAHN_SKALA[k] * (1 + (0.02 if i < 2 else 0.07) * rng.uniform(-1, 1))
            ring.append((x + nx * qn * ZAHN_A * f, qt * ZAHN_C * f, z + nz * qn * ZAHN_A * f))
        ringe.append(ring)
    # der Fuss steckt im Boden (auf ebenem Grund aendert das nichts)
    ringe[0] = [(x, y, z - TIEF) for x, y, z in ringe[0]]
    weg[0] = -TIEF
    spitze = (linie[5][0], 0.0, linie[5][1])
    # u laeuft um den Querschnitt, v am Zahn entlang; u verjuengt sich mit dem Querschnitt
    # um die Mitte der Abwicklung, sonst laufen die Flecken oben zu Laengsstreifen zusammen
    u = [0.0]
    for i in range(5):
        (na, ta), (nb, tb) = ZAHN_QUER[i], ZAHN_QUER[(i + 1) % 5]
        u.append(u[-1] + math.hypot((nb - na) * ZAHN_A, (tb - ta) * ZAHN_C))
    um = u[5] / 2

    def uk(k, i):
        return (um + (u[i] - um) * ZAHN_SKALA[k]) / t

    for k in range(4):
        v0, v1 = weg[k] / t, weg[k + 1] / t
        for i in range(5):
            j = (i + 1) % 5
            b.flaeche([ringe[k][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i]],
                      [(uk(k, i), v0), (uk(k, i + 1), v0), (uk(k + 1, i + 1), v1), (uk(k + 1, i), v1)],
                      'reinkarnation_zahn')
    for i in range(5):
        j = (i + 1) % 5
        b.flaeche([ringe[4][i], ringe[4][j], spitze],
                  [(uk(4, i), weg[4] / t), (uk(4, i + 1), weg[4] / t),
                   ((uk(4, i) + uk(4, i + 1)) / 2, weg[5] / t)], 'reinkarnation_zahn')
    if schild:
        # auf dem dritten Stueck: dort neigt sich der Ruecken schon, das Schild schaut
        # schraeg nach oben zur Kamera. Der Ruecken ist nach aussen gewoelbt: wo das Schild
        # ueber das Stueck hinausreicht, hebt es sich nur ab und taucht nie ein.
        feld = [ringe[2][0], ringe[2][1], ringe[3][1], ringe[3][0]]
        n = normale(feld).normalized()
        unten = (Vector(feld[0]) + Vector(feld[1])) / 2
        oben = (Vector(feld[2]) + Vector(feld[3])) / 2
        mitte = unten + (oben - unten) * schild_bei + n * 0.03
        scheibe(b, tuple(mitte), SCHILD_R, schild, tuple(n), seg=10, uv_rund=True)


def reinkarnation():
    rng = np.random.default_rng(31)
    b = Bau()

    # Kein Bodenfleck (Nutzervorgabe 2026-12-10): die Staette steht auf jedem Boden, auf
    # Sand, Gras und Fels; ein Moosfleck passte nur auf Gras. Zaehne und Schale stehen
    # direkt im Gelaende. Die 32 Zufallszahlen des frueheren Flecks werden weiter gezogen,
    # damit die Zaehne ihre Form behalten.
    rng.uniform(size=32)

    # Flache Schale: Aussenwand, Rand mit Zackenlinie, Innenschraege, darin das Licht
    a0 = math.pi / 8
    a1 = a0 + 2 * math.pi
    R_A, R_R, R_I, R_L = 0.93, 0.82, 0.82 - RAND_B, 0.54
    Z_R, Z_L = 0.19, 0.08
    # die Aussenwand laeuft mit gleicher Schraege TIEF in den Boden weiter
    dreh(b, [(R_A + TIEF * (R_A - R_R) / Z_R, -TIEF), (R_R, Z_R)], 'fels', seg=8, a0=a0, a1=a1)
    dreh(b, [(R_R, Z_R), (R_I, Z_R)], 'stamm_reinkarnation_rand', seg=8, a0=a0, a1=a1,
         r_ref=RAND_KACHELN * RAND_KACHEL / (2 * math.pi))
    dreh(b, [(R_I, Z_R), (R_L, Z_L)], 'fels', seg=8, a0=a0, a1=a1)
    licht = kreis(R_L, Z_L, 8, a0, a1)
    for j in range(8):
        wa, wb = a0 + 2 * math.pi * j / 8, a0 + 2 * math.pi * (j + 1) / 8
        b.flaeche([licht[j], licht[(j + 1) % 8], (0.0, 0.0, Z_L + 0.05)],
                  [(0.5 + 0.5 * math.cos(wa), 0.5 + 0.5 * math.sin(wa)),
                   (0.5 + 0.5 * math.cos(wb), 0.5 + 0.5 * math.sin(wb)), (0.5, 0.5)],
                  'reinkarnation_licht')

    # Vier Zaehne auf den Diagonalen: (Grad, Laenge je Stueck, Verdrehung, Lage des Schilds).
    # Rundum werden sie hoeher, von vorn links (225) gegen den Uhrzeigersinn bis hinten links
    # (135): eine aufsteigende Spirale, vorn bleibt es niedrig. Alle sind um die eigene Achse
    # gleichsinnig verdreht (Wirbel um die Mitte), aber nur wenig: die Biegung zeigt nach
    # Grad + 180 + Verdrehung und muss von jeder Hauptachse gut 30 Grad wegbleiben, sonst
    # sieht die Spielkamera aus dieser Richtung den Zahn verkuerzt als Klotz.
    # Die beiden vorderen Schilde sitzen deutlich verschieden hoch (Mitte rund 0,95 und 1,25 m):
    # auf gleicher Hoehe wirkten sie aus Sueden wie zwei Augen ueber der runden Schale.
    # Steinkreis fuer Bau und Zerstoerung: jeder Zahn ist ein eigenes Objekt (zahn_<grad>),
    # die Schale bleibt im Hauptobjekt und immer ganz. Gleiche Reihenfolge wie bisher, damit
    # die Zufallszahlen und damit die Formen gleich bleiben.
    RHO = 1.24
    zaehne = []
    for grad, laenge, wirbel, schild_bei in ((225, 0.38, 10, 0.36), (315, 0.46, 12, 0.60),
                                             (45, 0.53, 8, 0.42), (135, 0.60, 12, 0.48)):
        m = (Matrix.Rotation(math.radians(grad), 4, 'Z') @ Matrix.Translation((RHO, 0, 0))
             @ Matrix.Rotation(math.radians(wirbel), 4, 'Z'))
        bz = Bau()
        with trafo(bz, m):
            zahn(bz, laenge, rng, schild_bei=schild_bei)
        zaehne.append((grad, bz))

    # Kontrolle fuers Protokoll: alles ueber 0,6 m muss 0,15 m innerhalb des Footprints
    # bleiben. Der Zahnbauch (Ring 1) liegt je nach Zahn knapp darunter, deshalb ab 0,35 m.
    hoch = [v.co for bb in [b] + [bz for _, bz in zaehne] for v in bb.bm.verts if v.co.z > 0.35]
    log('  hoeher als 0,35 m: |x| bis %.2f, |y| bis %.2f (erlaubt 1,35 ab 0,6 m)' % (
        max(abs(v.x) for v in hoch), max(abs(v.y) for v in hoch)))

    # Fallreihenfolge wie die Spirale: vorn links der kuerzeste zuerst, der hohe Zahn hinten
    # links zuletzt. Zerstoerung 0..3: 0/1/2/3 Zaehne weg (Stufe 3: Schale und der hohe Zahn).
    # Beim Bau steht in Stufe 1 nur die Schale, dann waechst die Spirale von hinten links.
    STEINKREISE['reincarnation_site'] = {
        'folge': ['zahn_225', 'zahn_315', 'zahn_45', 'zahn_135'],
        'weg_je_stufe': [0, 1, 2, 3],
        'weg_beim_bau': [4, 3, 2, 1],
    }
    return [b.objekt('reincarnation_site')] + [bz.objekt('zahn_%d' % grad) for grad, bz in zaehne]


auftrag_neu('reinkarnation', 'buildings/reincarnation_site.glb', reinkarnation, footprint=(3, 3))
