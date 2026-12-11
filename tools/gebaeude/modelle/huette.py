"""Huette in fuenf Ausbaustufen (scripts/buildings/hut.gd, Balance.HUT_FOOTPRINT 4 x 4).

  huette   -> buildings/hut.glb    Huette:        runde Lehmhuette mit Strohkegel
  huette1  -> buildings/hut1.glb   Grosse Huette: ovale Lehmhuette, Rauchhaube, Vordach
  huette2  -> buildings/hut2.glb   Langhaus:      Satteldach, Lehmwaende, Brettergiebel mit
                                                  gekreuzten Giebelhoelzern
  huette3  -> buildings/hut3.glb   Wohnhaus:      Steingeschoss, Fachwerk, Zwerchgiebel, Kamin
  huette4  -> buildings/hut4.glb   Wohnpalast:    Kreuzdach mit vier Giebeln, Dachreiter und
                                                  Ecktuermchen mit Schindelhelm

Eine Familie: derselbe Flechtzaun mit Luecke am Eingang, dieselbe dunkle Tuer im
Balkenrahmen, Stroh auf allen Daechern, das Hauszeichen (Dachwinkel ueber einem Punkt)
als kleines Rundschild. Die Stufen unterscheiden sich an der Silhouette: Kegel, Oval mit
Haube, langer First mit Hoernern, hoher Block mit Quergiebel und Kamin, Kreuz mit Spitze.
Nur die hoechste Stufe traegt Schindeln (Helme von Dachreiter und Tuermchen) und einen
bemalten Knauf (stamm_pfosten).

Aus dem Gebaeudeskript:
  - Der Grundriss waechst nicht (Kommentar bei Hut.BODY_WIDE): Braves stehen an der
    Footprint-Grenze bei 2,0 m. Waende bleiben innerhalb +-1,7 m, Traufen innerhalb
    +-1,85 m; nur der Zaun (0,5 m hoch) reicht bis +-1,88 m. Es waechst nach oben.
  - Keine festen Punkte am Modell: Besatzung ist unsichtbar, neue Braves erscheinen
    ausserhalb des Footprints (Building.edge_spawn_position). Die Infoleiste sitzt bei
    4,4 m (Building.OVERLAY_Y): Firste bleiben darunter, nur Kamin (4,75 m),
    Dachreiter (4,85 m) und Tuermchen (4,80 m) ragen darueber.
  - asset_kind(): Stufe 0 heisst hut, die anderen hut1 ... hut4.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# =============================================================================
# Zeichen und eigene Texturen
# =============================================================================

def zeichen_huette():
    """Hauszeichen: ein Dachwinkel ueber einem Punkt (dem Herd)."""
    winkel = (np.abs(ZY - (0.44 - 0.85 * np.abs(ZX))) < 0.12) & (np.abs(ZX) < 0.54)
    punkt = (ZX ** 2 + (ZY + 0.30) ** 2) < 0.18 ** 2
    return winkel | punkt


zeichen_neu('stamm_huette', zeichen_huette)


def tex_tuer(rng):
    """Tuer als ein Bild: dunkle Oeffnung, Pfosten links und rechts, Sturz oben, unten
    eine Schwelle; links steht ein Bretterfluegel halb offen. Nicht zum Kacheln gedacht
    (ein Bild = eine Tuer)."""
    holz = G._basis('balken') * 0.95
    innen = G._basis('dunkel')
    d = np.minimum(XX, 1 - XX)
    rahmen = np.maximum(glatt(0.15, 0.13, d), glatt(0.11, 0.09, YY))
    fluegel = glatt(0.50, 0.47, XX) * glatt(0.13, 0.15, YY)
    col = mische(innen, G._basis('bretter') * 0.62, fluegel)
    col = mische(col, holz, rahmen)
    # Schatten unter dem Sturz und ein heller Fleck Lehmboden an der Schwelle
    boden = glatt(0.90, 0.97, YY) * (1 - rahmen)
    col = mische(col, farbe(92, 74, 54), boden * 0.8)
    return col * (1 - 0.25 * glatt(0.13, 0.09, YY) * rahmen)[..., None]


def tex_fenster(rng):
    """Kleines Fenster als ein Bild: dunkle Oeffnung im Holzrahmen mit Kreuzsprosse."""
    holz = G._basis('balken')
    innen = G._basis('dunkel') * 1.25
    rand = np.minimum(np.minimum(XX, 1 - XX), np.minimum(YY, 1 - YY))
    sprosse = np.maximum(glatt(0.055, 0.035, np.abs(XX - 0.5)), glatt(0.055, 0.035, np.abs(YY - 0.45)))
    return mische(innen, holz, np.maximum(glatt(0.17, 0.14, rand), sprosse))


textur_neu('huette_tuer', tex_tuer, kachel_m=1.0)
textur_neu('huette_fenster', tex_fenster, kachel_m=1.0)


# =============================================================================
# Gemeinsame Teile
# =============================================================================

ZAUN_R, ZAUN_ECK, ZAUN_H = 1.88, 1.28, 0.50     # Flechtzaun: Achteck mit kurzen Schraegen
TOR = 0.66                                      # halbe Luecke am Eingang
Y_TOR = -1.84                                   # Pfosten des Vordachs stehen in der Zaunluecke


def rechteck(hx, hy, mx=0.0, my=0.0):
    """Geschlossener Pfad gegen den Uhrzeigersinn, beginnt vorn links."""
    return [(mx - hx, my - hy), (mx + hx, my - hy), (mx + hx, my + hy), (mx - hx, my + hy),
            (mx - hx, my - hy)]


def zaun(b, torpfosten=True):
    """Niedriger Flechtzaun rund um den Hof, vorn offen. Haelt die fuenf Stufen zusammen."""
    r, e = ZAUN_R, ZAUN_ECK
    pfad = [(TOR, -r), (e, -r), (r, -e), (r, e), (e, r), (-e, r), (-r, e), (-r, -e), (-e, -r),
            (-TOR, -r)]
    wand(b, pfad, 0.0, ZAUN_H, 'flechtwerk')
    if torpfosten:
        for sx in (-1, 1):
            pfosten(b, sx * TOR, -r, 0.0, 0.60, 0.10, 'balken')
            deckel(b, sx * TOR, -r, 0.05, 0.60, 'balken')


def deckel(b, x, y, halb, z, mat):
    """Waagerechtes Quadrat als Deckel (Pfosten, Kamin)."""
    poly(b, [(px, py, z) for px, py in rechteck(halb, halb, x, y)[:4]], mat, (0, 0, 1))


def schild(b, mitte, r, richtung):
    """Rundschild mit dem Hauszeichen (8 Dreiecke)."""
    scheibe(b, mitte, r, 'stamm_huette', richtung, seg=10, uv_rund=True)


def dachschild(b, pa, pb, f, w, r, seg, fx=1.0):
    """Schild flach auf einer Flaeche eines Kegeldachs (dach_rund mit seg Ecken, fx = Oval).
    w = Richtung der Flaechenmitte (-pi/2 = ueber der Tuer), pa, pb = Profilpunkte (r, z)
    der Dachbahn von innen nach aussen, f = Lage dazwischen."""
    h = math.pi / seg
    ecke = lambda p, a: Vector((p[0] * math.cos(a) * fx, p[0] * math.sin(a), p[1]))
    ma = (ecke(pa, w - h) + ecke(pa, w + h)) / 2
    mb = (ecke(pb, w - h) + ecke(pb, w + h)) / 2
    n = (ecke(pb, w + h) - ecke(pb, w - h)).cross(ma - mb).normalized()
    if n.z < 0:
        n = -n
    schild(b, tuple(ma + (mb - ma) * f + n * 0.03), r, tuple(n))


def bild(b, mitte_unten, breite, hoehe, mat, richtung):
    """Aufrechtes Rechteck, das ein Bild ganz fuellt (Fenster)."""
    n = Vector(richtung).normalized()
    q = Vector((0, 0, 1)).cross(n) * (breite / 2)
    m, h = Vector(mitte_unten), Vector((0, 0, hoehe))
    poly(b, [m - q, m + q, m + q + h, m - q + h], mat, richtung, uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])


def tuer(b, y, breite=0.88, hoehe=1.62, tief=0.18):
    """Tuerkasten vor der Wandflaeche bei y (Eingang -Y): Seiten und Sturz aus Balken,
    vorn das Tuerbild. Die Tuer ist ueber 1,5 m hoch (Einheiten sind 1,44 m gross)."""
    x0, x1, yv = -breite / 2, breite / 2, y - tief
    for x, s in ((x0, -1), (x1, 1)):
        poly(b, [(x, yv, 0.0), (x, y, 0.0), (x, y, hoehe), (x, yv, hoehe)], 'balken', (s, 0, 0))
    poly(b, [(x0, yv, hoehe), (x1, yv, hoehe), (x1, y, hoehe), (x0, y, hoehe)], 'balken', (0, 0, 1))
    poly(b, [(x0, yv, 0.0), (x1, yv, 0.0), (x1, yv, hoehe), (x0, yv, hoehe)], 'huette_tuer', (0, -1, 0),
         uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])


def vordach(b, y_hinten, z_first, z_traufe, halb, r_schild=0.0):
    """Kleines Giebeldach ueber dem Eingang auf zwei Pfosten, die in der Zaunluecke stehen.
    Mit r_schild sitzt das Hauszeichen im Brettergiebel."""
    for sx in (-1, 1):
        pfosten(b, sx * TOR, Y_TOR, 0.0, z_traufe + 0.08, 0.11, 'balken')
    dach_first(b, [(0.0, z_first), (halb, z_traufe)], Y_TOR - 0.01, y_hinten, first=None)
    poly(b, [(-halb, Y_TOR, z_traufe), (halb, Y_TOR, z_traufe), (0.0, Y_TOR, z_first)], 'bretter',
         (0, -1, 0))
    if r_schild:
        schild(b, (0.0, Y_TOR - 0.03, z_traufe + r_schild + 0.03), r_schild, (0, -1, 0))


def fachwand(b, achse, c, q0, q1, z0, tv, umriss, felder, aussen):
    """Fachwerkflaeche in der Ebene x = c (achse 'x') oder y = c (achse 'y').
    umriss = [(q, z), ...]. Die Kachel wird eingepasst: `felder` Kacheln zwischen q0 und
    q1 (Pfosten an den Ecken), eine Kachel je tv Hoehe ab z0 (Schwelle und Rahm)."""
    tu = (q1 - q0) / felder
    pts = [((c, q, z) if achse == 'x' else (q, c, z)) for q, z in umriss]
    uvs = [((q - q0) / tu, (z - z0) / tv) for q, z in umriss]
    poly(b, pts, 'fachwerk', aussen, uvs)


def dachstueck(b, plan, hoehe, uv, mat):
    """Dachflaeche ueber einem Grundriss-Vieleck [(x, y), ...]; hoehe(x, y) -> z,
    uv(x, y) -> (u, v) mit v = Weg ab First in Kacheln (wie dach_first)."""
    poly(b, [(x, y, hoehe(x, y)) for x, y in plan], mat, (0, 0, 1), [uv(x, y) for x, y in plan])


def kamin(b, x, y, z0, z1, halb=0.21):
    """Gemauerter Kamin mit dunklem Schlund."""
    wand(b, rechteck(halb, halb, x, y), z0, z1, 'stein')
    deckel(b, x, y, halb, z1 - 0.04, 'dunkel')


def topf(b, x, y, s=1.0):
    """Vorratskrug aus Lehm."""
    with trafo(b, Matrix.Translation((x, y, 0))):
        dreh(b, [(0.11 * s, 0.0), (0.20 * s, 0.20 * s), (0.12 * s, 0.42 * s)], 'lehm', seg=5,
             deckel='oben')


def fass(b, x, y):
    with trafo(b, Matrix.Translation((x, y, 0))):
        dreh(b, [(0.15, 0.0), (0.18, 0.27), (0.15, 0.54)], 'bretter', seg=6)
        dreh(b, [(0.15, 0.54)], 'dunkel', seg=6, deckel='oben')


def holzstoss(b, x, y0, y1):
    """Drei Scheite Brennholz, laengs der Wand gestapelt. Dreikant (gespaltenes Holz),
    Hirnholz an den Enden: 8 Dreiecke je Scheit, bei Standardzoom ein paar Pixel."""
    for dx, z, r in ((0.0, 0.0, 0.11), (0.20, 0.0, 0.10), (0.10, 0.10, 0.10)):
        w3 = [2 * math.pi * i / 3 for i in range(3)]
        e = [(x + dx + r * math.sin(a), z + r * 0.5 + r * math.cos(a)) for a in w3]
        for i in range(3):
            (xa, za), (xb, zb) = e[i], e[(i + 1) % 3]
            aus = ((xa + xb) / 2 - x - dx, 0, (za + zb) / 2 - z - r * 0.5)
            poly(b, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], 'rinde', aus)
        uvs = [(0.5 + 0.45 * math.sin(a), 0.5 + 0.45 * math.cos(a)) for a in w3]
        for y, s in ((y0, -1), (y1, 1)):
            poly(b, [(px, y, pz) for px, pz in e], 'hirnholz', (0, s, 0), list(uvs))


# --- Innenskelett (Bau- und Zerstoerungsstufen) ---------------------------------------
# Nur das Haus bekommt Balken; Zaun, Toepfe, Faesser, Holzstoss und Vordach zerfallen mit
# der Huelle. Balkenachse ~0,15 m innerhalb der Wand, Sparren SP_UNTER unter der Dachhaut.

SP_UNTER = 0.22                                 # Sparrenachse senkrecht unter dem Dach


def profil_z(profil, r):
    """Hoehe eines Dachprofils [(r, z), ...] (von der Spitze nach aussen) bei r."""
    r = abs(r)
    for (ra, za), (rb, zb) in zip(profil, profil[1:]):
        if ra <= r <= rb:
            return za + (zb - za) * (r - ra) / (rb - ra)
    return profil[-1][1]


def kegel_skelett(sk, seg, a0, r, z_rahm, profil, r_mitte, fx=1.0):
    """Runde Huette: Pfosten an jeder Wandecke, Rahmkranz obenauf, Sparren in zwei
    Stuecken unter den Graten des Kegels zur Spitze."""
    ecken = [(a0 + 2 * math.pi * j / seg) for j in range(seg)]
    p = lambda w, rr, z: (rr * math.cos(w) * fx, rr * math.sin(w), z)
    z_mitte = profil_z(profil, r_mitte) - SP_UNTER
    spitze = (0.0, 0.0, profil_z(profil, 0.0) - SP_UNTER)
    for w in ecken:
        sk.balken_neu(p(w, r, 0.0), p(w, r, z_rahm))
        sk.kette([p(w, r, z_rahm), p(w, r_mitte, z_mitte), spitze])
    sk.kette([p(w, r, z_rahm) for w in ecken + ecken[:1]])


def geschoss(sk, ecken, z0, z1, schwelle=True):
    """Fachwerkgeschoss im Grundriss ecken [(x, y), ...]: Eckpfosten von z0 bis z1, Rahm
    obenauf und (ab dem Obergeschoss) eine Schwelle unten."""
    for x, y in ecken:
        sk.balken_neu((x, y, z0), (x, y, z1))
    for z in ((z0, z1) if schwelle else (z1,)):
        sk.kette([(x, y, z) for x, y in ecken + ecken[:1]])


# =============================================================================
# Stufe 0: Huette  (runde Lehmhuette, Strohkegel)
# =============================================================================

def huette0():
    SEG = 8
    A0 = -math.pi / 2 - math.pi / SEG          # eine flache Seite zeigt zum Eingang
    A1 = A0 + 2 * math.pi
    RW = 1.18
    DACH = [(0.0, 3.00), (0.85, 2.15), (1.60, 1.50)]
    b = Bau()
    zaun(b)
    dreh(b, [(RW + 0.07, 0.0), (RW + 0.07, 0.24), (RW, 0.30)], 'stein', seg=SEG, a0=A0, a1=A1)
    dreh(b, [(RW, 0.30), (RW, 1.84)], 'lehm', seg=SEG, a0=A0, a1=A1)
    tuer(b, -RW * math.cos(math.pi / SEG))
    dach_rund(b, DACH, seg=SEG, a0=A0)
    effekt('hut', 'rauch', (0, 0, 3.02), staerke=0.7)          # Rauch zieht durch die Dachspitze
    # Hauszeichen liegt auf dem Dach ueber der Tuer und hinten: so sieht es die Kamera
    # von schraeg oben aus jeder Richtung
    for w in (-math.pi / 2, math.pi / 2):
        dachschild(b, DACH[1], DACH[2], 0.50, w, 0.26, SEG)
    topf(b, 1.30, -1.32)
    topf(b, 1.55, -1.02, 0.75)
    # Innenskelett: acht Eckpfosten, Rahmkranz unter der Traufe, acht Sparren zur Spitze
    sk = Skelett()
    r = RW - 0.15 / math.cos(math.pi / SEG)
    kegel_skelett(sk, SEG, A0, r, 1.76, DACH, 0.50)
    SKELETTE['hut'] = sk
    return b.objekt('hut')


# =============================================================================
# Stufe 1: Grosse Huette  (oval, Rauchhaube, Vordach)
# =============================================================================

def huette1():
    SEG = 10
    A0 = -math.pi / 2 - math.pi / SEG
    A1 = A0 + 2 * math.pi
    FX = 1.22                                   # Oval: breiter als tief
    RW = 1.33
    DACH = [(0.0, 3.52), (0.98, 2.38), (1.51, 1.62)]     # Spitze steckt in der Rauchhaube
    b = Bau()
    zaun(b, torpfosten=False)
    with trafo(b, Matrix.Diagonal((FX, 1.0, 1.0, 1.0))):
        dreh(b, [(RW + 0.06, 0.0), (RW + 0.06, 0.26), (RW, 0.32)], 'stein', seg=SEG, a0=A0, a1=A1)
        dreh(b, [(RW, 0.32), (RW, 1.86)], 'lehm', seg=SEG, a0=A0, a1=A1)
    y_wand = -RW * math.cos(math.pi / SEG)
    tuer(b, y_wand)
    dach_rund(b, DACH, seg=SEG, spitze=None, fx=FX, a0=A0)
    # Rauchhaube: kleiner Strohkegel ueber der Dachspitze, traegt den Anstrich
    dach_rund(b, [(0.0, 3.74), (0.60, 3.27)], seg=6, fx=FX, a0=-math.pi / 2 - math.pi / 6)
    effekt('hut1', 'rauch', (0, 0, 3.76), staerke=0.75)
    vordach(b, -0.95, 2.44, 1.76, 0.80, r_schild=0.26)
    # Hauszeichen: vorn im Vordachgiebel, dazu auf den beiden hinteren Schraegflaechen des
    # Dachs (54 Grad hinter der Querachse). So zeigt jede Kamerarichtung eins oder zwei,
    # auch die Seite, und von vorn bleibt es bei dem einen im Giebel.
    for w in (0.3 * math.pi, 0.7 * math.pi):
        dachschild(b, DACH[1], DACH[2], 0.50, w, 0.28, SEG, FX)
    topf(b, -1.32, -1.36)
    holzstoss(b, 1.20, -1.62, -1.02)
    # Innenskelett: zehn Eckpfosten im Oval, Rahmkranz, zehn Sparren zur Spitze unter der Haube
    sk = Skelett()
    r = RW - 0.15 / math.cos(math.pi / SEG)
    kegel_skelett(sk, SEG, A0, r, 1.64, DACH, 0.60, FX)   # Rahm unter dem Vordachende
    SKELETTE['hut1'] = sk
    return b.objekt('hut1')


# =============================================================================
# Stufe 2: Langhaus  (Satteldach, First nach hinten, gekreuzte Giebelhoelzer)
# =============================================================================

def huette2():
    HW, YV, YH = 1.30, -1.62, 1.62
    SOCKEL = 0.30
    PROFIL = [(0.0, 3.20), (0.80, 2.28), (1.60, 1.55)]

    def dz(x):
        x = abs(x)
        for (xa, za), (xb, zb) in zip(PROFIL, PROFIL[1:]):
            if xa <= x <= xb:
                return za + (zb - za) * (x - xa) / (xb - xa)
        return PROFIL[-1][1]

    WAND = dz(HW) - 0.02
    b = Bau()
    zaun(b)
    wand(b, rechteck(HW, YH), 0.0, SOCKEL, 'stein')
    wand(b, [(HW, YV), (HW, YH)], SOCKEL, WAND, 'lehm')
    wand(b, [(-HW, YH), (-HW, YV)], SOCKEL, WAND, 'lehm')
    # Giebelwaende: bis zur Traufhoehe Lehm wie die Langseiten (die Tuer hebt sich ab),
    # darueber ein Riegel und das Giebeldreieck aus Brettern mit dem Hauszeichen
    unten = [(-HW, SOCKEL), (HW, SOCKEL), (HW, WAND), (-HW, WAND)]
    giebel = [(-HW, WAND), (HW, WAND), (0.80, dz(0.80) - 0.02), (0.0, dz(0.0) - 0.02),
              (-0.80, dz(0.80) - 0.02)]
    tb = kachel('balken')
    for y, s in ((YV, -1), (YH, 1)):
        poly(b, [(x, y, z) for x, z in unten], 'lehm', (0, s, 0))
        poly(b, [(x, y, z) for x, z in giebel], 'bretter', (0, s, 0))
        yr = y + s * 0.025
        poly(b, [(-HW, yr, WAND - 0.09), (HW, yr, WAND - 0.09), (HW, yr, WAND + 0.05),
                 (-HW, yr, WAND + 0.05)], 'balken', (0, s, 0),
             uvs=[(0, 0), (0, 2 * HW / tb), (0.14 / tb, 2 * HW / tb), (0.14 / tb, 0)])
        schild(b, (0.0, y + s * 0.03, 2.42), 0.30, (0, s, 0))
        # Giebelhoelzer kreuzen sich ueber dem First (Silhouette des Langhauses)
        for sx in (-1, 1):
            rohr(b, [(sx * 0.44, y + s * 0.22, 2.68), (-sx * 0.32, y + s * 0.22, 3.62)], 0.05, 'balken',
                 seg=4, enden=True)
    for x in (-HW, HW):
        for y in (YV, YH):
            pfosten(b, x, y, 0.0, dz(HW + 0.08) - 0.03, 0.16, 'balken')    # bleibt unter dem Dach
    tuer(b, YV, breite=0.92, hoehe=1.66)
    dach_first(b, PROFIL, -1.85, 1.85)
    effekt('hut2', 'rauch', (0, 0.75, 3.22), staerke=0.8)      # Rauch zieht durch den First
    for sx in (-1, 1):
        schild(b, (sx * (HW + 0.03), -0.35, 0.86), 0.26, (sx, 0, 0))
    holzstoss(b, 1.47, 0.25, 1.22)
    fass(b, -1.56, -1.22)
    # Innenskelett: vier Bindungen mit Pfostenpaar, Bundbalken und Sparrenpaar (je zwei
    # Stuecke), Rahm an den Langseiten, First, Firstsaeule in beiden Giebeln
    sk = Skelett()
    xi, yi, zr = HW - 0.15, YH - 0.15, 1.70
    zf = dz(0.0) - SP_UNTER
    bindung = [-yi, -yi / 3, yi / 3, yi]
    for y in bindung:
        for sx in (-1, 1):
            sk.balken_neu((sx * xi, y, 0.0), (sx * xi, y, zr))
            sk.kette([(sx * xi, y, zr), (sx * 0.6, y, dz(0.6) - SP_UNTER), (0.0, y, zf)])
        sk.balken_neu((-xi, y, zr), (xi, y, zr))
    for sx in (-1, 1):
        sk.kette([(sx * xi, y, zr) for y in bindung])
        sk.balken_neu((0.0, sx * yi, zr), (0.0, sx * yi, zf))
    sk.kette([(0.0, y, zf) for y in bindung])
    SKELETTE['hut2'] = sk
    return b.objekt('hut2')


# =============================================================================
# Stufe 3: Wohnhaus  (Steingeschoss, Fachwerk darueber, First quer, Zwerchgiebel vorn)
# =============================================================================

def _fenster_reihe(b, c, s, achse, plaetze, z, breite=0.40, hoehe=0.50):
    """Fenster auf der Wandflaeche x = c bzw. y = c, 0,03 m davor."""
    for q in plaetze:
        if achse == 'x':
            bild(b, (c + s * 0.03, q, z), breite, hoehe, 'huette_fenster', (s, 0, 0))
        else:
            bild(b, (q, c + s * 0.03, z), breite, hoehe, 'huette_fenster', (0, s, 0))


def huette3():
    E, ZR, ZE = 1.85, 4.20, 2.90               # Traufe aussen, First, Traufhoehe
    WG, WO, ZG = 1.50, 1.62, 1.70              # Steingeschoss, Fachwerk (kragt vor), Geschosshoehe
    A = 1.20                                    # halbe Breite des Zwerchgiebels
    GF = 2 * WO / 3                             # Mitte der aeusseren Gefache (drei Felder)
    k = (ZR - ZE) / E
    w = math.sqrt(1 + k * k)
    t = kachel('stroh')
    d = 0.5 / w                                 # Firstkappe (stamm_dach) im Grundriss
    ZA = ZE + k * A                             # First des Zwerchgiebels
    zw = ZR - k * WO - 0.02                     # Wandoberkante an der Traufseite
    tv = zw - ZG
    b = Bau()
    zaun(b, torpfosten=False)
    wand(b, rechteck(WG, WG), 0.0, ZG, 'stein')
    for s in (-1, 1):
        fachwand(b, 'y', s * WO, -WO, WO, ZG, tv, [(-WO, ZG), (WO, ZG), (WO, zw), (-WO, zw)], 3,
                 (0, s, 0))
        fachwand(b, 'x', s * WO, -WO, WO, ZG, tv,
                 [(-WO, ZG), (WO, ZG), (WO, zw), (0.0, ZR - 0.02), (-WO, zw)], 3, (s, 0, 0))
    xg = (ZA - 0.02 - zw) / k
    fachwand(b, 'y', -WO, -WO, WO, ZG, tv, [(-xg, zw), (xg, zw), (0.0, ZA - 0.02)], 3, (0, -1, 0))

    haupt = lambda x, y: ZR - k * abs(y)
    uv_x = lambda x, y: (x / t, abs(y) * w / t)
    gaube = lambda x, y: ZA - k * abs(x)
    uv_y = lambda x, y: (y / t, abs(x) * w / t)
    dachstueck(b, [(-E, 0), (E, 0), (E, d), (-E, d)], haupt, uv_x, 'stamm_dach')
    dachstueck(b, [(-E, d), (E, d), (E, E), (-E, E)], haupt, uv_x, 'stroh')
    P = (0.0, -(E - A))
    for s in (-1, 1):
        dachstueck(b, [(s * E, 0), (0, 0), (0, -d), (s * E, -d)], haupt, uv_x, 'stamm_dach')
        dachstueck(b, [(s * E, -d), (0, -d), P, (s * A, -E), (s * E, -E)], haupt, uv_x, 'stroh')
        dachstueck(b, [P, (0, -E), (s * A, -E)], gaube, uv_y, 'stroh')

    kamin(b, 0.95, 0.80, 3.30, 4.75)
    effekt('hut3', 'rauch', (0.95, 0.80, 4.75), staerke=0.85)
    tuer(b, -WG)
    vordach(b, -WO + 0.02, 2.36, 1.82, 0.80)
    # Hauszeichen: im Zwerchgiebel ueber der Tuer, in beiden Giebeln, hinten unter der Traufe
    schild(b, (0.0, -WO - 0.03, 3.14), 0.30, (0, -1, 0))
    schild(b, (0.0, WO + 0.03, 2.22), 0.28, (0, 1, 0))
    for s in (-1, 1):
        schild(b, (s * (WO + 0.03), 0.0, 3.32), 0.30, (s, 0, 0))
        _fenster_reihe(b, s * WO, s, 'x', (-GF, GF), 2.12)
        _fenster_reihe(b, s * WG, s, 'x', (0.0,), 0.85, 0.44, 0.46)
    _fenster_reihe(b, -WO, -1, 'y', (-GF, GF), 2.12)
    _fenster_reihe(b, WO, 1, 'y', (-GF, GF), 2.12)
    fass(b, 1.15, -1.69)
    topf(b, -1.14, -1.70, 0.9)
    # Innenskelett: Steingeschoss mit Eckpfosten und Rahm, darauf das Fachwerkgeschoss
    # (Schwelle, Pfosten, Rahm), Sparren an beiden Giebeln und hinten in der Mitte, First
    # quer mit Firstsaeulen, vorn der Zwerchgiebel mit Saeule, Sparren und eigenem First
    sk = Skelett()
    xu, xo = WG - 0.15, WO - 0.16
    zu, zs, zr = ZG - 0.07, ZG + 0.06, ZE
    zf, zz = ZR - SP_UNTER, ZA - SP_UNTER
    sp = lambda x, s: [(x, s * q, (haupt(0, q) - SP_UNTER) if q < xo else zr)
                       for q in (xo, 0.55 * xo, 0.25 * xo, 0.0)]   # drei Stuecke, unten lang (Stuempfe)
    geschoss(sk, rechteck(xu, xu)[:4], 0.0, zu, schwelle=False)
    geschoss(sk, rechteck(xo, xo)[:4], zs, zr)
    for q in (-WO / 3, WO / 3):              # Bundpfosten zwischen den Gefachen
        for s in (-1, 1):
            sk.balken_neu((q, s * xo, zs), (q, s * xo, zr))
            sk.balken_neu((s * xo, q, zs), (s * xo, q, zr))
    for x in (-xo, xo):
        for s in (-1, 1):
            sk.kette(sp(x, s))
        sk.balken_neu((x, 0.0, zr), (x, 0.0, zf))
    sk.kette(sp(0.0, 1))
    sk.balken_neu((0.0, -xo, zr), (0.0, xo, zr))
    sk.balken_neu((0.0, -xo, zr), (0.0, -xo, zz))
    sk.kette([(0.0, -xo, zz), (0.0, P[1], zz), (0.0, 0.0, zf)])
    for s in (-1, 1):
        sk.balken_neu((s * 0.9, -xo, zr), (0.0, -xo, zz))
    sk.kette([(-xo, 0.0, zf), (0.0, 0.0, zf), (xo, 0.0, zf)])
    SKELETTE['hut3'] = sk
    return b.objekt('hut3')


# =============================================================================
# Stufe 4: Wohnpalast  (Kreuzdach mit vier Giebeln, Dachreiter mit Spitze, Ecktuermchen)
# =============================================================================

def huette4():
    E, ZR, ZE = 1.85, 4.10, 2.90
    WG, WO, ZG = 1.50, 1.62, 1.75
    GF = 2 * WO / 3                             # Mitte der aeusseren Gefache
    k = (ZR - ZE) / E
    w = math.sqrt(1 + k * k)
    t = kachel('stroh')
    d = 0.5 / w
    zw = ZR - k * WO - 0.02
    tv = zw - ZG
    arm = lambda x, y: ZR - k * abs(x)          # First entlang Y (im gedrehten Viertel)
    uv_y = lambda x, y: (y / t, abs(x) * w / t)
    b = Bau()
    zaun(b, torpfosten=False)
    wand(b, rechteck(WG, WG), 0.0, ZG, 'stein')
    for viertel in range(4):
        with trafo(b, Matrix.Rotation(viertel * math.pi / 2, 4, 'Z')):
            fachwand(b, 'y', -WO, -WO, WO, ZG, tv,
                     [(-WO, ZG), (WO, ZG), (WO, zw), (0.0, ZR - 0.02), (-WO, zw)], 3, (0, -1, 0))
            for s in (-1, 1):
                if viertel % 2:      # nur der Hauptfirst (quer) traegt die Kappe mit dem Anstrich
                    dachstueck(b, [(0, 0), (0, -E), (s * d, -E), (s * d, -d)], arm, uv_y, 'stamm_dach')
                    dachstueck(b, [(s * d, -d), (s * d, -E), (s * E, -E)], arm, uv_y, 'stroh')
                else:
                    dachstueck(b, [(0, 0), (0, -E), (s * E, -E)], arm, uv_y, 'stroh')
            schild(b, (0.0, -WO - 0.03, 3.28), 0.30, (0, -1, 0))
            # Fenster in der Mitte der aeusseren Gefache; an der Turmecke entfaellt je eins
            _fenster_reihe(b, -WO, -1, 'y', {2: (-GF,), 3: (GF,)}.get(viertel, (-GF, GF)), 2.14)
            if viertel:
                _fenster_reihe(b, -WG, -1, 'y', (-0.62, 0.62), 0.85, 0.44, 0.46)
    # Dachreiter ueber der Vierung: hohe Bretterlaterne mit Schallluken rundum (liegen
    # unter der Helmtraufe frei, die Spielkamera sieht sie), Schindelhelm (setzt sich vom
    # Stroh ab) und ein bemalter Knauf als Spitze. Hoechster Punkt 4,85 m: der Wohnpalast
    # bleibt unter Tempel (5,02 m) und Feuertempel (4,95 m).
    a0 = math.pi / 3
    RL = 0.46
    dreh(b, [(RL, 3.75), (RL, 4.44)], 'bretter', seg=6, a0=a0, a1=a0 + 2 * math.pi)
    ap = RL * math.cos(math.pi / 6) + 0.03
    for j in range(6):
        w = a0 + (j + 0.5) * math.pi / 3
        c, s = math.cos(w), math.sin(w)
        poly(b, [(ap * c + q * s, ap * s - q * c, z) for q, z in
                 ((-0.15, 4.13), (0.15, 4.13), (0.15, 4.33), (-0.15, 4.33))], 'dunkel', (c, s, 0))
    dach_rund(b, [(0.0, 4.76), (0.54, 4.37)], seg=6, mat='schindel', spitze=None, a0=a0)
    pfosten(b, 0.0, 0.0, 4.66, 4.85, 0.13, 'stamm_pfosten')
    deckel(b, 0.0, 0.0, 0.065, 4.85, 'stamm_pfosten')
    # Treppentuermchen an der hinteren linken Ecke: schlanker Steinschaft (bleibt hinter dem
    # Zaun), darueber kragt das Lehmgeschoss vor wie am Haus und fasst dessen Ecke ein;
    # Schindelkegel wie der Dachreiter
    TX, TY, RS, RO = -1.30, 1.30, 0.37, 0.51
    with trafo(b, Matrix.Translation((TX, TY, 0))):
        dreh(b, [(RS, 0.0), (RS, ZG)], 'stein', seg=6)
        dreh(b, [(RS, ZG), (RO, ZG + 0.16), (RO, 3.96)], 'lehm', seg=6)
    dach_rund(b, [(0.0, 4.80), (0.55, 3.90)], seg=6, mat='schindel', spitze=None, mitte=(TX, TY))
    kamin(b, 1.02, 0.62, 3.30, 4.66)
    effekt('hut4', 'rauch', (1.02, 0.62, 4.66), staerke=0.9)
    tuer(b, -WG)
    vordach(b, -WO + 0.02, 2.40, 1.84, 0.80)
    fass(b, 1.15, -1.69)
    # Innenskelett: zwei Geschosse wie das Wohnhaus; an der Turmecke steht statt des
    # Eckpfostens ein Mast durch das Tuermchen mit drei Kegelrippen. Unter dem Kreuzdach
    # vier Giebelsaeulen, vier Firste zur Vierung, Kehlsparren aus den Ecken und Ortsparren
    # in jedem Giebel; ueber der Vierung die Saeule des Dachreiters.
    sk = Skelett()
    xu, xo = WG - 0.15, WO - 0.16
    zu, zs, zr = ZG - 0.07, ZG + 0.06, ZE
    zf = ZR - SP_UNTER
    turm = lambda x, y: (TX, TY) if x < 0 < y else (x, y)
    unten = [turm(x, y) for x, y in rechteck(xu, xu)[:4]]
    oben = [turm(x, y) for x, y in rechteck(xo, xo)[:4]]
    # Eckpfosten ohne die Turmecke (dort steht der Mast); Rahm und Schwelle laufen ueber den Mast
    for ecken, z0, z1 in ((unten, 0.0, zu), (oben, zs, zr)):
        for x, y in ecken:
            if (x, y) != (TX, TY):
                sk.balken_neu((x, y, z0), (x, y, z1))
    sk.kette([(x, y, zu) for x, y in unten + unten[:1]])
    for z in (zs, zr):
        sk.kette([(x, y, z) for x, y in oben + oben[:1]])
    sk.kette([(TX, TY, z) for z in (0.0, zu, zr, zf, 4.45)])
    for j in range(3):
        w = math.pi / 3 * (2 * j + 1)
        sk.balken_neu((TX, TY, 4.45), (TX + 0.36 * math.cos(w), TY + 0.36 * math.sin(w), 3.95))
    for viertel in range(4):
        c, s = round(math.cos(viertel * math.pi / 2)), round(math.sin(viertel * math.pi / 2))
        dreh_p = lambda x, y, z: (c * x - s * y, s * x + c * y, z)
        sk.balken_neu(dreh_p(0.0, -xo, zr), dreh_p(0.0, -xo, zf))
        sk.balken_neu(dreh_p(0.0, 0.0, zf), dreh_p(0.0, -xo, zf))
        for sx in (-1, 1):
            ex, ey = dreh_p(sx * xo, -xo, 0)[:2]
            ex, ey = turm(ex, ey)
            zm = (zr + zf) / 2
            sk.kette([(ex, ey, zr), dreh_p(sx * xo / 2, -xo, zm), dreh_p(0.0, -xo, zf)])
        ex, ey = turm(*dreh_p(xo, -xo, 0)[:2])
        sk.kette([(ex, ey, zr), dreh_p(xo / 2, -xo / 2, arm(xo / 2, 0) - SP_UNTER), (0.0, 0.0, zf)])
    sk.kette([(0.0, 0.0, zf), (0.0, 0.0, 4.20), (0.0, 0.0, 4.55)])
    SKELETTE['hut4'] = sk
    return b.objekt('hut4')


auftrag_neu('huette', 'buildings/hut.glb', huette0, footprint=(4, 4))
auftrag_neu('huette1', 'buildings/hut1.glb', huette1, footprint=(4, 4))
auftrag_neu('huette2', 'buildings/hut2.glb', huette2, footprint=(4, 4))
auftrag_neu('huette3', 'buildings/hut3.glb', huette3, footprint=(4, 4))
auftrag_neu('huette4', 'buildings/hut4.glb', huette4, footprint=(4, 4))
