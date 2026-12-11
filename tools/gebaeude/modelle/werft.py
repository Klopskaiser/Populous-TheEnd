"""Luftschiffwerft (airship_wharf): hier bauen Techniker die Luftschiffe und, seit
2026-12-11, auch die Bolzenwerfer des Stammes (AirshipWharf.product_kinds).

Footprint 8 x 8 Meter (Balance.AIRSHIP_WHARF_FOOTPRINT), Eingang nach -Y.

Aufbau: eine offene Helling (achteckiges Holzdeck auf Feldsteinsockel, niedrige
Flechtbruestung, Rampe nach vorn), darauf ein halbfertiges Luftschiff nach dem Vorbild des
Spielfahrzeugs (flache Gondel mit Feuerschale, vier Streben, Huelle als flache Linse mit
stumpfer Kuppe: schon mit Leinen bespannt, rechts vorn liegt noch das Flechtgerippe frei).
Hinten rechts ein Kranmast mit Ausleger und drei Seilen, hinten links der Werftschuppen
(Fachwerk, Strohdach), vorn links ein Bolzenwerfer im Bau (Lafette, Schaft, Bogen,
schwarzer Dampfkessel; noch ohne Raeder), hinter der Helling eine Tuchbahn ueber einem
Trockengestell, dazu eine Tuchrolle und zwei Faesser.

Aus dem Gebaeudeskript (airship_wharf.gd erbt workshop.gd, Basis building.gd):
  - Das fertige Luftschiff erscheint NICHT auf dem Gebaeude, sondern auf der Eingangszelle
    vor dem Footprint (Building.edge_spawn_position(): Mitte der Vorderkante, im Modell
    etwa x = +0,5, y = -4,5). Dort liegt auch das Vorratsholz (delivery_point). Deshalb
    steht vorn in der Mitte nichts ueber: die Rampe endet an der Footprint-Grenze, und die
    Torpfosten sind samt Kappe nur 1,30 m hoch.
  - Arbeiter verschwinden am Eingang im Gebaeude (keine sichtbaren Plaetze im Modell).
  - Klickkoerper: Footprint x 2,5 m hoch (Building._click_body_height), keine Aenderung.
  - Farbmarker: Rundschilde stamm_ballon an der Bruestung (wie an einer Bordwand), an
    beiden Schuppengiebeln und an beiden Schuppenwaenden; dazu Firstkappe (stamm_dach),
    bemalte Mastspitze und bemalte Kappen der beiden Torpfosten (stamm_pfosten).
    Kein Netz "Flag".
  - Arbeitseffekte (effekt(), nur solange ein Fahrzeug gebaut wird): Flamme und Funken in
    der Feuerschale der Gondel, weisser Dampf am Kessel, Saegestaub am Bogen.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: Ballon mit Gondel ---------------------------------------------

def _an_strecke(ax, ay, bx, by, d):
    """Punkte des Zeichenfelds, die naeher als d an der Strecke a-b liegen."""
    vx, vy = bx - ax, by - ay
    t = np.clip(((ZX - ax) * vx + (ZY - ay) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(ZX - ax - t * vx, ZY - ay - t * vy) < d


def zeichen_ballon():
    """Ballon als Tropfen (Kugel, nach unten zum Hals verjuengt), darunter an zwei Seilen
    der Korb. Volle Flaechen: bei 64 px bleibt nur die Silhouette lesbar."""
    kugel = ZX ** 2 + (ZY - 0.22) ** 2 < 0.40 ** 2
    t = (0.06 - ZY) / 0.36                       # 0 am Bauch der Kugel, 1 am Hals
    hals = (t >= 0) & (t <= 1) & (np.abs(ZX) < 0.37 - 0.26 * t)
    korb = (ZY > -0.64) & (ZY < -0.45) & (np.abs(ZX) < 0.17)
    seile = _an_strecke(0.10, -0.30, 0.14, -0.46, 0.032) | _an_strecke(-0.10, -0.30, -0.14, -0.46, 0.032)
    return kugel | hals | korb | seile


zeichen_neu('stamm_ballon', zeichen_ballon)


# --- Masse ---------------------------------------------------------------------------

PX, PY = 1.20, -0.90            # Mitte der Helling
PR = 2.60                       # Umkreisradius des Achtecks (Flachseiten nach vorn/hinten/seitlich)
Z_SOCKEL, Z_DECK = 0.26, 0.36   # Feldsteinsockel, Oberkante Deck
Z_BRUEST = 0.98                 # Oberkante Bruestung
SX0, SX1, SY0, SY1 = -3.55, -1.35, 0.40, 3.70    # Schuppen: 2,2 x 3,3 (= 2 x 3 Fachwerkkacheln)
S_SOCKEL, S_WAND = 0.30, 1.90
# First -> Traufe (x ab Firstlinie, z). Die Traufe ist kurz und liegt hoch: aus der
# Spielkamera (55 Grad) bleibt die Wand darunter bis z = 1,55 frei, dort sitzen die Schilde.
DACH = [(0.0, 3.15), (0.55, 2.76), (1.32, 1.86)]
MAST = (2.05, 2.45)


def _eck(k, r=PR, z=0.0):
    """Ecke k des Achtecks (k = 0 liegt rechts oben, weiter gegen den Uhrzeigersinn)."""
    w = math.radians(22.5 + 45 * k)
    return (PX + r * math.cos(w), PY + r * math.sin(w), z)


def _dach_z(x):
    x = abs(x)
    for (xa, za), (xb, zb) in zip(DACH, DACH[1:]):
        if xa <= x <= xb:
            return za + (zb - za) * (x - xa) / (xb - xa)
    return DACH[-1][1]


def _fass(b, x, y, h=0.62, r=0.21):
    with trafo(b, Matrix.Translation((x, y, 0))):
        dreh(b, [(r * 0.84, 0.0), (r, h * 0.5), (r * 0.84, h)], 'bretter', seg=5)
        dreh(b, [(r * 0.84, h)], 'dunkel', seg=5, deckel='oben')


def _pfahl(b, x, y, z0, z1, r, w_grad, mat='balken'):
    """Dreikantpfahl ohne Deckel (6 Dreiecke), eine Flachseite zeigt nach w_grad."""
    a0 = math.radians(w_grad + 60)
    with trafo(b, Matrix.Translation((x, y, 0))):
        dreh(b, [(r, z0), (r, z1)], mat, seg=3, a0=a0, a1=a0 + 2 * math.pi)


def werft():
    b = Bau()

    # --- Werkhof: festgetretene Erde mit Spaenen, unregelmaessiger Rand ----------------
    # (vorn links, vorn neben der Rampe, rechts an der Helling und hinten in der Mitte
    # eingezogen: kein rechteckiger Teppich unter dem Gebaeude)
    hof = [(-3.60, -3.00), (-2.40, -3.80), (-1.00, -3.35), (2.30, -3.97), (3.90, -3.60),
           (3.55, -0.40), (3.95, 2.30), (3.75, 3.92), (-0.50, 3.25), (-1.20, 3.80),
           (-3.70, 3.60), (-3.90, 0.10)]
    poly(b, [(x, y, 0.012) for x, y in hof], 'spaene', (0, 0, 1))

    # --- Helling: Achteck auf Feldsteinsockel -------------------------------------------
    ecken = [_eck(k)[:2] for k in range(8)]
    gel = [_eck(k, PR - 0.07)[:2] for k in range(8)]
    wand(b, gel + gel[:1], 0.0, Z_SOCKEL, 'stein')
    wand(b, ecken + ecken[:1], Z_SOCKEL, Z_DECK, 'balken')
    poly(b, [(x, y, Z_DECK) for x, y in ecken], 'bretter', (0, 0, 1))

    # Flechtbruestung auf sieben Seiten (Seite 5 = vorn bleibt offen fuer die Rampe)
    for k in range(8):
        if k != 5:
            wand(b, [gel[k], gel[(k + 1) % 8]], Z_DECK, Z_BRUEST, 'flechtwerk')
    for k in range(8):
        _pfahl(b, gel[k][0], gel[k][1], Z_SOCKEL, 1.10, 0.10, 22.5 + 45 * k)
        if k in (5, 6):                                # Torpfosten an der Rampe: bemalte Kappe
            a0 = math.radians(22.5 + 45 * k + 60)
            with trafo(b, Matrix.Translation((gel[k][0], gel[k][1], 0))):
                dreh(b, [(0.13, 1.08), (0.13, 1.30)], 'stamm_pfosten', seg=3, a0=a0,
                     a1=a0 + 2 * math.pi, deckel='oben')

    # Rampe nach vorn bis an die Footprint-Grenze
    yv = _eck(5)[1]
    rx0, rx1, ry = PX - 0.93, PX + 0.67, -4.0    # etwas zur Eingangszelle (x = 0..1) hin versetzt
    poly(b, [(rx0, ry, 0.02), (rx1, ry, 0.02), (rx1, yv, Z_DECK), (rx0, yv, Z_DECK)], 'bretter', (0, -0.5, 1))
    for x, s in ((rx0, -1), (rx1, 1)):
        poly(b, [(x, ry, 0.0), (x, yv, 0.0), (x, yv, Z_DECK)], 'balken', (s, 0, 0))

    # Schilde aussen an der Bruestung wie an einer Bordwand: vier Schraegseiten
    # (0,03 m vor dem Flechtwerk, Oberkante buendig mit der Bruestung)
    ap = (PR - 0.07) * math.cos(math.radians(22.5)) + 0.03
    for w_grad in (45, 135, 225, 315):
        c, s = math.cos(math.radians(w_grad)), math.sin(math.radians(w_grad))
        scheibe(b, (PX + ap * c, PY + ap * s, Z_BRUEST - 0.30), 0.30, 'stamm_ballon', (c, s, 0),
                seg=10, uv_rund=True)

    # --- Luftschiff im Bau: Gondel, Streben, Huelle ------------------------------------
    gx, gy = 0.64, 1.05
    g0, g1 = Z_DECK, Z_DECK + 0.40
    rand = [(PX - gx, PY - gy), (PX + gx, PY - gy), (PX + gx, PY + gy), (PX - gx, PY + gy)]
    wand(b, rand + rand[:1], g0, g1, 'bretter')
    poly(b, [(x, y, g0 + 0.10) for x, y in rand], 'bretter', (0, 0, 1))
    # Feuerschale in der Gondel: die Huelle wird mit heisser Luft gefuellt
    with trafo(b, Matrix.Translation((PX, PY, g0 + 0.10))):
        dreh(b, [(0.09, 0.0), (0.25, 0.34)], 'eisen', seg=5)
        dreh(b, [(0.23, 0.32)], 'glut', seg=5, deckel='oben')
    effekt('airship_wharf', 'flamme', (PX, PY, g0 + 0.46), staerke=1.1)
    effekt('airship_wharf', 'funken', (PX, PY, g0 + 0.60), staerke=0.9)
    # Huelle wie beim Fahrzeug: flache Linse mit stumpfer Kuppe, laenglich. Unten bleibt
    # der Mund ueber der Feuerschale offen (von oben nie zu sehen).
    huelle = [(0.72, 2.20), (1.17, 2.60), (1.24, 2.98), (0.95, 3.32)]
    kuppe = 3.46
    fy = 1.28
    for sx in (-1, 1):
        for sy in (-1, 1):
            rohr(b, [(PX + sx * (gx - 0.05), PY + sy * (gy - 0.05), g0 + 0.10),
                     (PX + sx * 0.80, PY + sy * 0.80 * fy, 2.56)], 0.05, 'balken', seg=3, enden=False)
    lang = lambda j: (1.0, fy)
    with trafo(b, Matrix.Translation((PX, PY, 0))):
        # schon mit Leinen bespannt; rechts vorn liegt noch das Flechtgerippe frei
        dreh(b, huelle, 'tuch', seg=6, a0=math.radians(22.5), a1=math.radians(292.5), verzerr=lang)
        dreh(b, huelle, 'flechtwerk', seg=2, a0=math.radians(-67.5), a1=math.radians(22.5), verzerr=lang)
        p = lambda w, rr, zz: (rr * math.cos(math.radians(w)), rr * math.sin(math.radians(w)) * fy, zz)
        # Kuppe: Faecher mit ebener Textur (Stoffbahnen statt Strahlen wie bei einem Schirm)
        r, z = huelle[-1]
        for j in range(8):
            mat = 'tuch' if j < 6 else 'flechtwerk'
            P = [p(22.5 + 45 * j, r, z), p(67.5 + 45 * j, r, z), (0.0, 0.0, kuppe)]
            b.flaeche(P, [(q[0] / kachel(mat), q[1] / kachel(mat)) for q in P], mat)
        # lose Tuchbahn, die vom Gerippe herabhaengt
        r, z = huelle[1]
        poly(b, [p(-67.5, r, z), p(-22.5, r, z), p(-26, r * 0.93, 1.42), p(-64, r * 0.90, 1.18)],
             'tuch', (1, -1, 0))

    # --- Kranmast mit Ausleger und Seilen ----------------------------------------------
    mx, my = MAST
    with trafo(b, Matrix.Translation((mx, my, 0))):
        dreh(b, [(0.14, 0.0), (0.09, 4.50)], 'balken', seg=4)
        dreh(b, [(0.10, 4.50), (0.10, 4.82), (0.0, 4.98)], 'stamm_pfosten', seg=4)
    spitze = (PX + 0.10, PY + 0.25, 4.66)                # Auslegerkopf ueber der Huelle
    rohr(b, [(mx, my, 2.85), spitze], 0.07, 'balken', seg=4, enden=True)
    # Seile so stark wie die Streben: duennere sind bei Standardzoom nur ein Pixel und flimmern
    for a, c in (((mx, my, 4.46), spitze),               # Hanger
                 (spitze, (PX, PY, kuppe - 0.02)),       # Hubseil zur Huelle
                 ((mx, my, 4.46), (3.68, 3.70, 0.04))):  # Abspannung nach hinten rechts
        rohr(b, [a, c], 0.05, 'stroh', seg=3, enden=False)

    # --- Werftschuppen hinten links: Feldsteinsockel, Fachwerk, Strohdach ---------------
    xm = (SX0 + SX1) / 2
    umriss = [(SX0, SY0), (SX1, SY0), (SX1, SY1), (SX0, SY1), (SX0, SY0)]
    wand(b, umriss, 0.0, S_SOCKEL, 'stein')
    wand(b, umriss, S_SOCKEL, S_WAND, 'fachwerk', v_fit=True)
    hw = (SX1 - SX0) / 2
    giebel = [(-hw, S_WAND), (hw, S_WAND), (hw, _dach_z(hw) - 0.02), (DACH[1][0], DACH[1][1] - 0.02),
              (0.0, DACH[0][1] - 0.02), (-DACH[1][0], DACH[1][1] - 0.02), (-hw, _dach_z(hw) - 0.02)]
    for y, r in ((SY0, -1), (SY1, 1)):
        poly(b, [(xm + x, y, z) for x, z in giebel], 'bretter', (0, r, 0))
    with trafo(b, Matrix.Translation((xm, 0, 0))):
        dach_first(b, DACH, SY0 - 0.15, SY1 + 0.15)
    # Tuer im vorderen Giebel
    tuer = [(-0.42, 0.0), (0.42, 0.0), (0.42, 1.66), (-0.42, 1.66)]
    rahmen = [(-0.52, 0.0), (0.52, 0.0), (0.52, 1.76), (-0.52, 1.76)]
    poly(b, [(xm + x, SY0 - 0.012, z) for x, z in rahmen], 'dunkel', (0, -1, 0))
    poly(b, [(xm + x, SY0 - 0.024, z) for x, z in tuer], 'bretter', (0, -1, 0))
    # Schilde: beide Giebel und beide Langwaende (unter der kurzen Traufe frei)
    scheibe(b, (xm, SY0 - 0.03, 2.36), 0.36, 'stamm_ballon', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (xm, SY1 + 0.03, 2.36), 0.36, 'stamm_ballon', (0, 1, 0), seg=10, uv_rund=True)
    scheibe(b, (SX0 - 0.03, (SY0 + SY1) / 2, 1.18), 0.36, 'stamm_ballon', (-1, 0, 0), seg=10, uv_rund=True)
    scheibe(b, (SX1 + 0.03, 2.60, 1.18), 0.36, 'stamm_ballon', (1, 0, 0), seg=10, uv_rund=True)

    # --- Bolzenwerfer im Bau, vorn links ------------------------------------------------
    # Seit 2026-12-11 baut die Werft auch Bolzenwerfer; er steht dort, wo die Standardkamera
    # ihn frei sieht (bis dahin hing hier das Trockengestell). Die Lafette liegt noch ohne
    # Raeder auf dem Boden, darauf der Schaft, vorn (zur Kamera) der Bogen als flaches V,
    # hinten der schwarze Dampfkessel. 1,2-fach: neben Schuppen und Helling sonst zu zierlich.
    BX, BY, BS = -2.55, -1.80, 1.2
    with trafo(b, Matrix.Translation((BX, BY, 0)) @ Matrix.Diagonal((BS, BS, BS, 1.0))):
        rahmen = [(-0.42, -0.75), (0.42, -0.75), (0.42, 0.75), (-0.42, 0.75), (-0.42, -0.75)]
        wand(b, rahmen, 0.0, 0.30, 'bretter')
        poly(b, [(x, y, 0.30) for x, y in rahmen[:4]], 'bretter', (0, 0, 1))
        schaft = [(-0.09, -0.98), (0.09, -0.98), (0.09, 0.20), (-0.09, 0.20), (-0.09, -0.98)]
        wand(b, schaft, 0.30, 0.48, 'balken')
        poly(b, [(x, y, 0.48) for x, y in schaft[:4]], 'balken', (0, 0, 1))
        rohr(b, [(-0.80, -0.42, 0.50), (0.0, -0.84, 0.50), (0.80, -0.42, 0.50)], 0.075, 'balken',
             seg=4, enden=True)
        with trafo(b, Matrix.Translation((0, 0.42, 0))):
            dreh(b, [(0.26, 0.30), (0.26, 0.86), (0.0, 1.06)], 'eisen', seg=5)
    effekt('airship_wharf', 'rauch', (BX, BY + 0.42 * BS, 1.06 * BS), staerke=0.6,
           farbe=(0.93, 0.93, 0.90))                       # weisser Dampf am Kessel
    effekt('airship_wharf', 'staub', (BX, BY - 0.80 * BS, 0.55), staerke=0.9)

    # --- Trockengestell hinter der Helling: eine Tuchbahn ueber einer Stange ------------
    # (bis 2026-12-11 zwei Bahnen vorn links; dort steht jetzt der Bolzenwerfer.) Gebaut
    # laengs Y und um 90 Grad gedreht: die Stange laeuft parallel zur Rueckseite der Helling.
    tz = 1.40
    with trafo(b, Matrix.Translation((0.15, 2.60, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')):
        rohr(b, [(0.0, -0.85, tz), (0.0, 0.85, tz)], 0.05, 'balken', seg=4, enden=True)
        for y in (-0.72, 0.72):                           # Scherenboecke (flache Latten)
            for s in (-1, 1):
                poly(b, [(s * 0.62, y, 0.0), (s * 0.48, y, 0.0),
                         (-s * 0.16, y, tz + 0.16), (-s * 0.06, y, tz + 0.20)], 'bretter', (0, -1, 0))
        t = kachel('tuch')
        y0, y1 = -0.55, 0.55
        for s, zu in ((-1, 0.22), (1, 0.74)):
            weit = 0.24 + 0.30 * (tz - zu)                # je laenger die Bahn, desto weiter haengt sie aus
            lang_m = math.hypot(weit, tz + 0.05 - zu)
            P = [(0.0, y0, tz + 0.05), (s * weit, y0, zu), (s * weit, y1, zu), (0.0, y1, tz + 0.05)]
            U = [(y0 / t, 0), (y0 / t, lang_m / t), (y1 / t, lang_m / t), (y1 / t, 0)]
            poly(b, P, 'tuch', (s, 0, 0.5), U)

    # --- Hof hinten: Tuchrolle; Faesser -------------------------------------------------
    rohr(b, [(1.20, 3.00, 0.18), (1.90, 3.38, 0.18)], 0.18, 'tuch', seg=5, enden=True)
    _fass(b, 3.42, -3.42)
    _fass(b, -1.80, -0.30, h=0.56, r=0.19)

    _skelett(gx, gy, g0, fy, spitze)
    return b.objekt('airship_wharf')


def _skelett(gx, gy, g0, fy, spitze):
    """Innenskelett (Bau- und Zerstoerungsstufen): Helling-Unterbau (Pfosten an den
    Achteckecken, Ringbalken unter dem Deck und als Handlauf hinter der Bruestung, zwei
    Laengsbalken unter der Gondel), vier Streben bis zur Gondel, Kranmast mit Ausleger und
    der Schuppen wie ein kleines Fachwerkhaus (Riegel, Rahm, Tuerpfosten, Sparren, First).
    Trockengestell, Bolzenwerfer und Faesser bekommen keine Balken."""
    sk = Skelett()
    E = 0.13

    # Helling: Pfosten knapp innerhalb der Bruestungspfaehle, vorn an der Rampe hoeher
    R = PR - 0.07 - 0.18
    Z_U, Z_H = Z_DECK - E, Z_BRUEST - E
    ring = lambda z: [_eck(k, R, z) for k in range(8)]
    for k in range(8):
        sk.balken_neu(_eck(k, R, 0.0), _eck(k, R, 1.15 if k in (5, 6) else Z_H))
    sk.kette(ring(Z_U) + ring(Z_U)[:1])
    sk.kette([ring(Z_H)[k % 8] for k in range(6, 14)])        # vorn (Seite 5) offen
    yr = R * math.cos(math.radians(22.5))
    for sx in (-1, 1):                                       # Laengsbalken unter der Gondel
        sk.balken_neu((PX + sx * (gx - 0.07), PY - yr, Z_U), (PX + sx * (gx - 0.07), PY + yr, Z_U))
        # Streben der Huelle, nach unten bis auf den Laengsbalken verlaengert und geteilt:
        # in Stufe 3 bleiben Stuempfe des Schiffsgeruests auf dem Deck
        for sy in (-1, 1):
            a = Vector((PX + sx * (gx - 0.05), PY + sy * (gy - 0.05), g0 + 0.10))
            c = Vector((PX + sx * 0.80, PY + sy * 0.80 * fy, 2.56))
            a = a + (c - a) * ((Z_U - a.z) / (c.z - a.z))
            sk.kette([a, a.lerp(c, 0.5), c])

    # Kranmast als Balkenkette, Ausleger in zwei Stuecken
    mx, my = MAST
    sk.kette([(mx, my, z) for z in (0.0, 1.50, 2.85, 4.46)])
    a, c = Vector((mx, my, 2.85)), Vector(spitze)
    sk.kette([a, a.lerp(c, 0.5), c])

    # Schuppen: Pfosten an Ecken, Langwandmitten, Tuer und hinterem Giebel (je Geschoss
    # geteilt), Riegel und Rahm rundum, Bundbalken, Sparren in zwei Stuecken, First
    xm = (SX0 + SX1) / 2
    xl, xr, yv, yh = SX0 + E, SX1 - E, SY0 + E, SY1 - E
    ym = (SY0 + SY1) / 2
    xt = (xm - 0.60, xm + 0.60)                               # Tuerpfosten
    Z_M, Z_R = 1.00, S_WAND - 0.10
    dz = lambda x: _dach_z(x) - E - SKELETT_D / 2
    z_first = dz(0.0)
    pfosten_xy = [(xl, yv), (xr, yv), (xl, yh), (xr, yh), (xl, ym), (xr, ym), (xm, yh),
                  (xt[0], yv), (xt[1], yv)]
    for x, y in pfosten_xy:
        sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    for x in (xl, xr):
        for z in (Z_M, Z_R):
            sk.kette([(x, y, z) for y in (yv, ym, yh)])
    for z in (Z_M, Z_R):
        sk.kette([(x, yh, z) for x in (xl, xm, xr)])
    sk.balken_neu((xl, yv, Z_M), (xt[0], yv, Z_M))
    sk.balken_neu((xt[1], yv, Z_M), (xr, yv, Z_M))
    sk.kette([(x, yv, Z_R) for x in (xl, xt[0], xt[1], xr)])  # Rahm vorn, ueber der Tuer
    sk.balken_neu((xl, ym, Z_R), (xr, ym, Z_R))               # Bundbalken
    w0 = xr - xm
    for y in (yv, ym, yh):
        for sx in (-1, 1):
            sk.kette([(xm + sx * w0, y, Z_R), (xm + sx * DACH[1][0], y, dz(DACH[1][0])),
                      (xm, y, z_first)])
    for y in (yv, yh):                                        # Koenigspfosten in den Giebeln
        sk.balken_neu((xm, y, Z_R), (xm, y, z_first))
    sk.kette([(xm, y, z_first) for y in (yv, ym, yh)])
    SKELETTE['airship_wharf'] = sk


auftrag_neu('werft', 'buildings/airship_wharf.glb', werft, footprint=(8, 8))
