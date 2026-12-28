"""Verstaerkter Wachturm (buildings/reinforced_watchtower.glb): eigenes Gebaeude, groesser
und wehrhafter als der Wachturm, mit Brettern verstaerkt (Nutzervorgabe 2026-12-20: kostet
4 Bretter, seit 2026-12-28 sieben; doppeltes Leben wie der Wachturm, eigenes Modell, darf groesser werden).

Footprint 3 x 3 m, Eingang nach -Y.

Aufbau im Stil von turm() (gebaeude_bauen.py), aber breiter und hoeher:
  - Runder Steinschaft auf Sockel (Durchmesser 2,9 m am Fuss, 2,5 m bei 2,40 m), darueber
    bis 4,85 m eine Verschalung aus senkrechten Brettern, gehalten von drei Eisenbaendern
    (eins deckt die Fuge zum Stein).
  - Holzkragen bis 5,30 m mit acht Kopfbaendern darunter, darauf ein eiserner Drehkranz.
  - Seit 2026-12-28 dreht sich alles darueber (Knoten turm_plattform): Deck mit der Oberkante
    genau auf 5,60 m (Radius 1,50 m), Bruestung 0,50 m hoch mit fuenf Zinnen bis 6,45 m und vier
    Pfosten mit bemalten Spitzkappen bis 7,05 m. Vorn ist sie offen; dort steht auf einem
    Ausleger der Bock fuer den Bolzenwerfer, den das Spiel aufsetzt (TowerBallistaLook).
  - Kein Dach ueber dem Deck: aus der Spielkamera (55 Grad) wuerde jedes Dach die
    Besatzung verdecken, deshalb ist auch das Deck des Wachturms offen (LIESMICH, Vertrag).
  - Tuer mit Rundbogen nach Sueden, Schiessscharten im Stein und in der Verschalung.

Alle Drehkoerper sind Zwoelfecke mit a0 = 15 Grad: dann zeigt je eine ebene Flaeche genau
nach Sueden, Norden, Osten und Westen (Tuer und Schilde liegen flach an).

Farbmarker: Rundschild stamm_auge (wie am Wachturm) am Schaft vorn ueber der Tuer und
hinten, dreimal aussen an der Bruestung; die Bruestung selbst als stamm_bruestung
(Farbkleckse); die vier Spitzkappen der Pfosten als stamm_pfosten.
Keine Arbeitseffekte (wie beim Wachturm, Nutzervorgabe).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


A0 = math.radians(15)                 # Zwoelfeck: Flaechen nach S, N, O, W
STEIN = [(1.46, 0.0), (1.46, 0.30), (1.34, 0.36), (1.30, 1.30), (1.26, 2.40)]
HOLZ = [(1.28, 2.40), (1.22, 4.85)]
Z_KRAGEN, DECK_O, R_DECK = 5.30, 5.60, 1.50
Z_DECK_U, R_KRANZ = 5.38, 1.20       # Unterkante der drehenden Plattform, eiserner Drehkranz
NEIGE_VOR, NEIGE_Z = 1.45, 6.55       # Neigeachse des Bolzenwerfers (TowerBallista.PIVOT_*)
OEFFNUNG = 38                         # Bruestung vorn offen, Grad je Seite
R_BR, BR_H, ZINNE_H = 1.46, 0.50, 0.35
FLACH = math.cos(math.radians(15))   # Abstand der Flaechenmitte / Eckradius


def schaft_r(z):
    """Eckradius des Schafts auf Hoehe z (Stein bis 2,40 m, darueber Verschalung)."""
    prof = STEIN[2:] if z <= 2.40 else HOLZ
    if z <= prof[0][1]:
        return prof[0][0]
    for (ra, za), (rb, zb) in zip(prof, prof[1:]):
        if za <= z <= zb:
            return ra + (rb - ra) * (z - za) / (zb - za)
    return prof[-1][0]


def kantholz(b, a, c, w, mat='balken'):
    """Vierkantbalken von a nach c ohne Enden (8 Dreiecke)."""
    a, c = Vector(a), Vector(c)
    d = c - a
    m = Matrix.Translation(a) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    ecken = [(-w / 2, -w / 2), (w / 2, -w / 2), (w / 2, w / 2), (-w / 2, w / 2), (-w / 2, -w / 2)]
    with trafo(b, m):
        wand(b, ecken, 0.0, d.length, mat)


def am_schaft(b, w_grad, z, hb, hh, mat):
    """Flaches Rechteck (halbe Breite hb, halbe Hoehe hh) auf der Schaftflaeche w_grad."""
    w = math.radians(w_grad)
    r = schaft_r(z) * FLACH + 0.008
    c, s = math.cos(w), math.sin(w)
    pts = [(r * c - s * x, r * s + c * x, z + y) for x, y in ((-hb, -hh), (hb, -hh), (hb, hh), (-hb, hh))]
    poly(b, pts, mat, (c, s, 0))


def wachturm2():
    b = Bau()
    voll = dict(seg=12, a0=A0, a1=A0 + 2 * math.pi)

    # --- Schaft: Stein, Verschalung, Eisenbaender ------------------------------------------
    dreh(b, STEIN, 'stein', **voll)
    dreh(b, HOLZ, 'bretter', **voll)
    for z0, z1 in ((2.36, 2.50), (3.55, 3.65), (4.70, 4.80)):
        r = schaft_r(z0 + 0.01) + 0.03
        dreh(b, [(r, z0), (r, z1)], 'eisen', **voll)

    # --- Holzkragen, Kopfbaender, eiserner Drehkranz -----------------------------------------
    dreh(b, [(HOLZ[-1][0], HOLZ[-1][1]), (R_DECK - 0.04, Z_KRAGEN - 0.10)], 'bretter', **voll)
    dreh(b, [(R_DECK - 0.04, Z_KRAGEN - 0.10), (R_DECK - 0.04, Z_KRAGEN)], 'balken', **voll)
    dreh(b, [(R_DECK - 0.04, Z_KRAGEN)], 'bretter', deckel='oben', **voll)
    dreh(b, [(R_KRANZ, Z_KRAGEN), (R_KRANZ, Z_DECK_U)], 'eisen', **voll)
    for k in range(8):
        w = math.radians(22.5 + 45 * k)
        c, s = math.cos(w), math.sin(w)
        kantholz(b, (1.18 * c, 1.18 * s, 4.12), (1.36 * c, 1.36 * s, 5.05), 0.11)

    # --- Tuer mit dunkler Laibung (flach auf der Suedflaeche) -----------------------------
    yt = -(schaft_r(0.9) * FLACH + 0.012)
    tuer = [(-0.34, 0.34)] + bogen(-0.34, 0.34, 1.20, 0.34, 5) + [(0.34, 0.34)]
    rahmen = [(-0.43, 0.34)] + bogen(-0.43, 0.43, 1.20, 0.43, 5) + [(0.43, 0.34)]
    poly(b, [(x, yt + 0.004, z) for x, z in rahmen], 'dunkel', (0, -1, 0))
    poly(b, [(x, yt - 0.004, z) for x, z in tuer], 'bretter', (0, -1, 0))

    # --- Schiessscharten: vier im Stein, drei in der Verschalung ---------------------------
    for w_grad, z in ((30, 1.85), (150, 1.85), (210, 1.85), (330, 1.85), (0, 3.15), (180, 3.15), (90, 4.15)):
        am_schaft(b, w_grad, z, 0.065, 0.25, 'dunkel')

    # --- Stammeszeichen: Schaft vorn und hinten, viermal an der Bruestung ------------------
    for w_grad, z in ((270, 1.98), (90, 1.80)):
        w = math.radians(w_grad)
        r = schaft_r(z) * FLACH + 0.03
        scheibe(b, (r * math.cos(w), r * math.sin(w), z), 0.32, 'stamm_auge',
                (math.cos(w), math.sin(w), 0), seg=10, uv_rund=True)
    _skelett()
    return [b.objekt('reinforced_watchtower'), _plattform()]


def _plattform():
    """Drehbare Plattform (Knoten turm_plattform, Drehachse = Turmachse): Deck, Bruestung mit
    Zinnen und Eckpfosten, vorn (-Y) offen. Dort tragen zwei Balken mit Streben den eisernen
    Bock des Bolzenwerfers bis vor die Deckkante, damit er steil nach unten neigen kann. Die
    Armbrust selbst setzt das Spiel darauf (TowerBallistaLook, Neigeachse NEIGE_VOR vor der
    Turmachse, NEIGE_Z hoch)."""
    b = Bau()
    voll = dict(seg=12, a0=A0, a1=A0 + 2 * math.pi)
    dreh(b, [(R_DECK, Z_DECK_U), (R_DECK, DECK_O)], 'balken', **voll)
    dreh(b, [(R_DECK, DECK_O)], 'bretter', deckel='oben', **voll)
    dreh(b, [(R_KRANZ, Z_DECK_U), (R_DECK, Z_DECK_U)][::-1], 'bretter', **voll)

    # Bruestung: zehn der zwoelf Flaechen, vorn fehlen die mittlere und je eine halbe daneben
    z0, z1 = DECK_O + BR_H, DECK_O + BR_H + ZINNE_H
    ecke = lambda w, r=R_BR: (r * math.cos(w), r * math.sin(w))
    a_br = math.radians(-90 + OEFFNUNG)
    dreh(b, [(R_BR, DECK_O), (R_BR, z0)], 'stamm_bruestung', seg=10, a0=a_br,
         a1=a_br + math.radians(360 - 2 * OEFFNUNG))
    dreh(b, [(R_BR - 0.05, DECK_O), (R_BR - 0.05, z0)][::-1], 'bretter', seg=10, a0=a_br,
         a1=a_br + math.radians(360 - 2 * OEFFNUNG))
    schritt = (360 - 2 * OEFFNUNG) / 10
    for k in range(1, 10, 2):                # fuenf Zinnen auf jeder zweiten Flaeche
        wa, wb = a_br + math.radians(schritt * k), a_br + math.radians(schritt * (k + 1))
        pa, pb = ecke(wa), ecke(wb)
        wm = (wa + wb) / 2
        for r in (1, -1):
            poly(b, [(pa[0], pa[1], z0), (pb[0], pb[1], z0), (pb[0], pb[1], z1), (pa[0], pa[1], z1)],
                 'bretter', (r * math.cos(wm), r * math.sin(wm), 0))
    # Pfosten beiderseits der Oeffnung und hinten, Spitzkappen in Stammesfarbe
    for w_grad in (-90 - OEFFNUNG, -90 + OEFFNUNG, 45, 135):
        x, y = ecke(math.radians(w_grad), 1.40)
        pfosten(b, x, y, DECK_O, 6.60, 0.13, 'balken')
        with trafo(b, Matrix.Translation((x, y, 0))):
            dreh(b, [(0.12, 6.48), (0.12, 6.60), (0.0, 7.05)], 'stamm_pfosten', seg=4,
                 a0=math.pi / 4, a1=math.pi / 4 + 2 * math.pi)
    # Stammeszeichen aussen an der Bruestung
    for w_grad in (0, 90, 180):
        c, s = math.cos(math.radians(w_grad)), math.sin(math.radians(w_grad))
        r = R_BR * FLACH + 0.04
        scheibe(b, (r * c, r * s, DECK_O + 0.25), 0.24, 'stamm_auge', (c, s, 0), seg=10, uv_rund=True)

    # Ausleger: zwei Balken ueber dem Deck nach vorn, Querholz, Bock aus Eisen mit zwei Streben
    yv = -NEIGE_VOR
    for sx in (-1, 1):
        quader(b, (sx * 0.17, (yv - 0.09 - 0.55) / 2, DECK_O + 0.06), (0.12, NEIGE_VOR + 0.09 - 0.55, 0.12), 'balken')
        kantholz(b, (sx * 0.17, -0.75, DECK_O + 0.10), (sx * 0.035, yv + 0.05, NEIGE_Z - 0.22), 0.06, 'eisen')
    quader(b, (0, yv, DECK_O + 0.15), (0.46, 0.18, 0.07), 'eisen')
    quader(b, (0, yv, (DECK_O + 0.18 + NEIGE_Z + 0.022) / 2), (0.10, 0.07, NEIGE_Z + 0.022 - DECK_O - 0.18), 'eisen')
    with trafo(b, Matrix.Translation((0, yv, NEIGE_Z)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')):
        dreh(b, [(0.022, -0.075), (0.022, 0.075)], 'eisen', seg=6, deckel='beide')
    return b.objekt('turm_plattform')


def _skelett():
    """Innenskelett wie beim Wachturm: acht Pfosten folgen dem Schaft (die Tuer liegt
    zwischen zweien), Ringe auf jeder Ebene, je Geschoss eine schraege Strebe wie eine
    Treppe, Streben unter dem Kragen zum Deckring, vier Deckbalken quer."""
    sk = Skelett()
    E = 0.17
    ri = lambda z: schaft_r(max(z, 0.36)) * FLACH - E
    ebenen = [0.0, 1.30, 2.40, 3.60, 4.85]
    winkel = [math.radians(22.5 + 45 * k) for k in range(8)]
    punkt = lambda w, z, r=None: ((ri(z) if r is None else r) * math.cos(w),
                                  (ri(z) if r is None else r) * math.sin(w), z)
    for w in winkel:
        sk.kette([punkt(w, z) for z in ebenen])
    for z in [0.08] + ebenen[1:]:
        sk.kette([punkt(w, z) for w in winkel + winkel[:1]])
    for k in range(4):
        sk.balken_neu(punkt(winkel[k], ebenen[k]), punkt(winkel[k + 1], ebenen[k + 1]))
    z_deck, r_deck = Z_KRAGEN - 0.10, R_DECK - 0.26
    for w in winkel:
        sk.balken_neu(punkt(w, ebenen[-1]), punkt(w, z_deck, r_deck))
    sk.kette([punkt(w, z_deck, r_deck) for w in winkel + winkel[:1]])
    for k in range(4):
        sk.balken_neu(punkt(winkel[k], z_deck, r_deck), punkt(winkel[k + 4], z_deck, r_deck))
    # Die Plattform bleibt in Stufe 1 und 2 ganz (die Besatzung steht darauf) und geht in Stufe 3
    # auf einmal; beim Bau erscheint sie mit der dritten Baustufe.
    sk.ganz = {'steine': [{'knoten': 'turm_plattform', 'staerke': 0.4}],
               'weg_je_stufe': [0, 0, 0, 1], 'weg_beim_bau': [1, 1, 0, 0]}
    SKELETTE['reinforced_watchtower'] = sk


auftrag_neu('turm2', 'buildings/reinforced_watchtower.glb', wachturm2, footprint=(3, 3))
