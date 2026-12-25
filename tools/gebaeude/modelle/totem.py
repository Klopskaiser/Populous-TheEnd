"""Totem (totem): hier opfert jeder Stamm der Vulkanwelt seine Gefolgsleute.

Footprint 3 x 3 (Balance.TOTEM_FOOTPRINT), Eingang -Y. Seit 2026-12-25 statt der gestapelten
Quader aus totem.gd (Nutzervorgabe: etwas besser, ohne die Geometrie aufzublasen).

Drei geschnitzte Koepfe auf einem achteckigen Steinsockel: unten ein Tier mit offenem Maul
(dort geht der Gefolgsmann hinein), in der Mitte ein Vogel mit Hakenschnabel und Fluegeln,
oben eine Maske mit Hoernern. Kerbbaender und Maserung stecken in der Textur (totem_holz ist
je Kopf genau eine Texturhoehe hoch), nur Schnauze, Schnabel, Brauen und Zaehne sind Geometrie.

Vertrag mit dem Spiel (scripts/buildings/totem.gd, totem_look.gd):
  - Knoten: totem (Sockel, unterer Kopf, Kern), totem_mitte und totem_oben (Ursprung im
    Modellursprung, das Spiel hebt und dreht sie), totem_fluegel_l / _r (Kinder von
    totem_mitte, Ursprung im Schultergelenk).
  - Material totem_auge: das Spiel ersetzt es durch die Farbe der Stimmung (Totem.Mood).
  - Material totem_kern: Saeule und Halsflaechen zwischen den Koepfen. In Ruhe verdeckt und
    dunkel, bei der Arbeit heben sich die Koepfe und der Kern glueht in den Fugen.
Farbmarker: Federspitzen (stamm_totem_federn) und Stirnband (stamm_totem_band).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Texturen -------------------------------------------------------------------------

def _zickzack(v, mitte, hoehe, zacken=4):
    """Abstand zu einer Zickzacklinie um v = mitte (in Texturhoehen)."""
    zick = np.abs(((XX * zacken) % 1.0) - 0.5) * 2
    return np.abs(v - (mitte + (zick - 0.5) * hoehe))


def tex_holz(rng):
    """Geschnitzter Stamm: Maserung, Trockenrisse, oben und unten ein Kerbband."""
    v = 1 - YY
    col = np.ones((N, N, 3)) * farbe(136, 90, 56)
    col *= (1 + 0.20 * fbm(rng, 9, 4, ax=1.0, ay=0.12))[..., None]
    col *= (1 + 0.07 * rausch(rng, 90, 12))[..., None]
    riss = rausch(rng, 26, 2)
    col = mische(col, farbe(44, 27, 18), glatt(1.6, 2.2, riss) * 0.85)
    for mitte in (0.075, 0.925):
        rand = np.minimum(np.abs(v - mitte + 0.062), np.abs(v - mitte - 0.062))
        kerbe = np.maximum(glatt(0.030, 0.014, _zickzack(v, mitte, 0.055)), glatt(0.014, 0.006, rand))
        innen = glatt(0.066, 0.058, np.abs(v - mitte))
        col *= (1 + 0.22 * innen)[..., None]
        col = mische(col, farbe(40, 25, 17), kerbe * 0.9)
    return col


textur_neu('totem_holz', tex_holz)
textur_neu('totem_holz_dunkel', lambda rng: tex_holz(rng) * farbe(196, 190, 196) * 1.0)
textur_neu('totem_schnitz', lambda rng: G._basis('balken') * 1.55, kachel_m=0.6)


def tex_knochen(rng):
    col = np.ones((N, N, 3)) * farbe(216, 200, 164)
    col *= (1 + 0.08 * fbm(rng, 6, 4, ax=1.0, ay=0.3))[..., None]
    return mische(col, farbe(140, 116, 82), glatt(1.4, 2.4, rausch(rng, 24, 5)) * 0.7)


textur_neu('totem_knochen', tex_knochen, kachel_m=0.6)
textur_neu('totem_auge', lambda rng: np.ones((N, N, 3)) * farbe(255, 190, 80), leucht=0.8)
material_neu('totem_kern', 'dunkel')


# Beide Anstriche sind bewusst grob: bei Standardzoom (22 Pixel je Meter) mittelt Godot die
# Textur, und der Farbshader faerbt nur, was heller als 0,40 bleibt. Feine Rauten und Kiele
# wurden dort grau. Deshalb geschlossene Farbflaechen, Muster nur an deren Rand.

def tex_federn(rng):
    """Eine Feder je Kachelbreite (v = 0 an der Spitze): Spitze voll bemalt, darueber Holz mit
    einem Farbkeil am Kiel."""
    v = 1 - YY
    x = np.abs(XX - 0.5)
    holz = G._basis('balken') * 0.80 * (1 - 0.45 * glatt(0.42, 0.48, x))[..., None]
    maske = glatt(0.60, 0.57, v + 0.35 * x)
    maske = maske * glatt(-2.4, -1.9, rausch(rng, 40))
    kiel = glatt(0.030, 0.015, x) * glatt(0.30, 0.36, v)
    holz = holz * (1 - 0.5 * kiel)[..., None]
    return G._farbe_auf(rng, holz, maske * (1 - kiel))


def tex_band(rng):
    """Stirnband: unten geschlossen bemalt, nach oben grosse Zacken auf dunklem Holz."""
    v = 1 - YY
    zick = np.abs(((XX * 3) % 1.0) - 0.5) * 2
    maske = glatt(0.03, -0.01, v - (0.52 + 0.36 * zick)) * glatt(0.05, 0.08, v)
    return G._farbe_auf(rng, G._basis('balken') * 0.6, maske * glatt(-2.4, -1.9, rausch(rng, 40)))


anstrich_neu('stamm_totem_federn', tex_federn, kachel_m=1.0, beidseitig=True)
anstrich_neu('stamm_totem_band', tex_band, kachel_m=1.0, beidseitig=False)


# --- Bauteile ---------------------------------------------------------------------------

def ecken8(hx, hy, c, z):
    """Quadrat mit gefasten Ecken, gegen den Uhrzeigersinn."""
    return [(hx, -hy + c, z), (hx, hy - c, z), (hx - c, hy, z), (-hx + c, hy, z),
            (-hx, hy - c, z), (-hx, -hy + c, z), (-hx + c, -hy, z), (hx - c, -hy, z)]


def stamm(b, ringe, mat, kacheln=4, unten=None, oben=None):
    """Achteckiges Stammstueck aus Ringen (hx, hy, Fase, z); die Textur ist genau so hoch wie
    das Stueck. unten / oben = Material der Deckflaechen."""
    P = [ecken8(*r) for r in ringe]
    s = [0.0]
    for i in range(8):
        s.append(s[-1] + (Vector(P[1][(i + 1) % 8]) - Vector(P[1][i])).length)
    z0, z1 = ringe[0][3], ringe[-1][3]
    for a, c in zip(P, P[1:]):
        for i in range(8):
            j = (i + 1) % 8
            u0, u1 = s[i] / s[8] * kacheln, s[i + 1] / s[8] * kacheln
            va, vc = (a[0][2] - z0) / (z1 - z0), (c[0][2] - z0) / (z1 - z0)
            b.flaeche([a[i], a[j], c[j], c[i]], [(u0, va), (u1, va), (u1, vc), (u0, vc)], mat)
    if unten:
        poly(b, P[0], unten, (0, 0, -1))
    if oben:
        poly(b, P[-1], oben, (0, 0, 1))


def relief(b, umriss, y0, y1, mat, schmal=0.85, dz=0.0):
    """Schnitzerei auf der Front: Umriss (x, z) von y0 (im Holz) nach vorn bis y1, vorn um
    schmal verkleinert und um dz versetzt. Ohne Rueckseite."""
    if sum(a[0] * c[1] - c[0] * a[1] for a, c in zip(umriss, umriss[1:] + umriss[:1])) < 0:
        umriss = umriss[::-1]
    mx = sum(p[0] for p in umriss) / len(umriss)
    mz = sum(p[1] for p in umriss) / len(umriss)
    vorn = [(mx + (x - mx) * schmal, y1, mz + (z - mz) * schmal + dz) for x, z in umriss]
    hinten = [(x, y0, z) for x, z in umriss]
    poly(b, vorn, mat, (0, -1, 0))
    for i in range(len(umriss)):
        j = (i + 1) % len(umriss)
        (xa, za), (xb, zb) = umriss[i], umriss[j]
        poly(b, [hinten[i], hinten[j], vorn[j], vorn[i]], mat, (zb - za, 0, xa - xb))


def braue(b, w, z, y0, y1, hoch=0.13, mat='totem_schnitz'):
    """Eine durchgehende Braue, zur Nase hin gesenkt (boeser Blick)."""
    relief(b, [(-w, z + 0.20), (0, z), (w, z + 0.20), (w, z + 0.20 + hoch), (0, z + hoch * 1.3),
               (-w, z + 0.20 + hoch)], y0, y1, mat, schmal=0.94)


def augen(b, x0, x1, z, h, y, y_oben):
    """Zwei schraege Augen, aussen hoeher, unten weit vor dem Holz: so schauen sie schraeg nach
    oben und bleiben aus der Spielkamera (55 Grad) unter der Braue sichtbar. Je 2 Dreiecke."""
    for sx in (-1, 1):
        poly(b, [(sx * x0, y, z), (sx * x1, y, z + 0.05), (sx * x1, y_oben, z + h + 0.05),
                 (sx * x0, y_oben, z + h * 0.62)], 'totem_auge', (0, -1, 0))


def zahn(b, x, y, z, r, l):
    """Reisszahn: dreiseitige Pyramide, l > 0 zeigt nach oben. 3 Dreiecke."""
    e = [Vector((x - r, y - r * 0.5, z)), Vector((x + r, y - r * 0.5, z)), Vector((x, y + r, z))]
    s = Vector((x, y, z + l))
    for i in range(3):
        a, c = e[i], e[(i + 1) % 3]
        poly(b, [a, c, s], 'totem_knochen', (a + c) / 2 - Vector((x, y, z)))


def spitz(b, ringe, spitze, mat):
    """Gebogenes Horn oder Schnabel: Ringe (gleich viele Ecken, gegen den Uhrzeigersinn um die
    Laufrichtung) und eine Spitze."""
    t = kachel(mat)
    n = len(ringe[0])
    for k, (a, c) in enumerate(zip(ringe, ringe[1:] + [None])):
        for i in range(n):
            j = (i + 1) % n
            if c is None:
                b.flaeche([a[i], a[j], spitze], [(i * 0.2 / t, k * 0.4 / t), ((i + 1) * 0.2 / t, k * 0.4 / t),
                                                ((i + 0.5) * 0.2 / t, (k + 1) * 0.4 / t)], mat)
            else:
                b.flaeche([a[i], a[j], c[j], c[i]],
                          [(i * 0.2 / t, k * 0.4 / t), ((i + 1) * 0.2 / t, k * 0.4 / t),
                           ((i + 1) * 0.2 / t, (k + 1) * 0.4 / t), (i * 0.2 / t, (k + 1) * 0.4 / t)], mat)


def horn(b, sx):
    """Geschwungenes Horn, vier Seiten, zwei Stuecke und Spitze: 20 Dreiecke."""
    linie = [((0.42, 5.05), 0.17, 25), ((0.80, 5.30), 0.13, 55), ((1.02, 5.72), 0.08, 80)]
    ringe = []
    for (x, z), r, grad in linie:
        w = math.radians(grad)
        d, q = Vector((math.cos(w), 0, math.sin(w))), Vector((-math.sin(w), 0, math.cos(w)))
        m, y = Vector((x, 0.02, z)), Vector((0, r, 0))
        ring = [m + q * r, m - y, m - q * r, m + y]
        if normale(ring).dot(d) < 0:
            ring = ring[::-1]
        ringe.append([tuple(p) for p in ring])
    spitze = (0.98, 0.02, 6.20)
    if sx < 0:
        ringe = [[(-x, y, z) for x, y, z in r][::-1] for r in ringe]
        spitze = (-spitze[0], spitze[1], spitze[2])
    spitz(b, ringe, spitze, 'totem_knochen')


SCHULTER = (0.60, 0.04, 3.12)
FEDERN = 5


def fluegel(sx):
    """Ein Fluegel um das Schultergelenk: fuenf Federn (je 3 Dreiecke) unter einem Armholz.
    Leicht nach vorn geneigt, damit die Kamera von oben auf die Flaeche sieht."""
    b = Bau()
    neig = math.tan(math.radians(16))

    def p(x, z, y=0.0):
        return (sx * x, y + z * neig, z)

    def oben(x):
        return 0.16 + 0.26 * x - 0.05 * x * x
    for i in range(FEDERN):
        x0, x1 = -0.05 + 0.34 * i, 0.31 + 0.34 * i
        f = 0.07 * i                                    # die Federn faechern nach aussen auf
        l = 0.74 + 0.09 * i - (0.10 if i == FEDERN - 1 else 0)
        y = -0.025 * (i % 2)
        zu = oben((x0 + x1) / 2) - l
        pts = [p(x0, oben(x0), y), p(x0 + f, zu + 0.15, y), p((x0 + x1) / 2 + f, zu, y),
               p(x1 + f, zu + 0.15, y), p(x1, oben(x1), y)]
        uvs = [(0, 1), (0, 0.15 / l), (0.5, 0), (1, 0.15 / l), (1, 1)]
        if sx < 0:
            pts, uvs = pts[::-1], uvs[::-1]
        b.flaeche(pts, uvs, 'stamm_totem_federn')
    rohr(b, [p(-0.10, oben(-0.1)), p(1.72, oben(1.72))], 0.11, 'totem_schnitz', seg=4)
    return b.objekt('totem_fluegel_' + ('r' if sx > 0 else 'l'), schweissen=False)


# --- Totem ------------------------------------------------------------------------------

def totem():
    a0 = math.pi / 8

    # Sockel (reicht 0,25 m in den Boden: das Totem uebersteht verformtes Gelaende), unterer
    # Kopf mit offenem Maul, Kern
    b = Bau()
    dreh(b, [(1.52, -0.25), (1.44, 0.26), (1.20, 0.26), (1.12, 0.50)], 'fels', seg=8, a0=a0,
         a1=a0 + 2 * math.pi, deckel='oben')
    stamm(b, [(0.74, 0.74, 0.20, 0.48), (0.84, 0.82, 0.23, 1.00), (0.80, 0.78, 0.22, 1.75),
              (0.64, 0.62, 0.17, 2.17)], 'totem_holz', oben='totem_kern')
    poly(b, [(-0.52, -0.835, 0.64), (0.52, -0.835, 0.64), (0.52, -0.835, 1.22), (-0.52, -0.835, 1.22)],
         'dunkel', (0, -1, 0))
    relief(b, [(-0.56, 1.14), (0.56, 1.14), (0.44, 1.50), (-0.44, 1.50)], -0.70, -1.14, 'totem_schnitz',
           schmal=0.82, dz=-0.04)
    relief(b, [(-0.54, 0.52), (0.54, 0.52), (0.54, 0.72), (-0.54, 0.72)], -0.70, -1.08, 'totem_schnitz',
           schmal=0.86)
    for sx in (-1, 1):
        poly(b, [(sx * 0.10, -1.145, 1.28), (sx * 0.24, -1.145, 1.31), (sx * 0.22, -1.145, 1.41),
                 (sx * 0.10, -1.145, 1.38)], 'dunkel', (0, -1, 0))
        zahn(b, sx * 0.38, -1.00, 1.17, 0.085, -0.34)
        zahn(b, sx * 0.14, -1.03, 1.16, 0.065, -0.20)
        zahn(b, sx * 0.26, -0.98, 0.70, 0.070, 0.24)
    augen(b, 0.13, 0.56, 1.54, 0.24, -0.92, -0.785)
    braue(b, 0.66, 1.73, -0.60, -0.84, hoch=0.13)
    dreh(b, [(0.30, 2.10), (0.30, 4.30)], 'totem_kern', seg=6)
    fuss = b.objekt('totem')

    # Vogel
    b = Bau()
    stamm(b, [(0.70, 0.68, 0.19, 2.16), (0.74, 0.72, 0.21, 2.85), (0.54, 0.52, 0.15, 3.72)],
          'totem_holz_dunkel', unten='totem_kern', oben='totem_kern')
    wurzel = [(-0.24, -0.60, 2.72), (0.24, -0.60, 2.72), (0.20, -0.60, 3.22), (-0.20, -0.60, 3.22)]
    knick = [(-0.17, -1.12, 2.78), (0.17, -1.12, 2.78), (0.11, -1.06, 3.08), (-0.11, -1.06, 3.08)]
    spitz(b, [wurzel, knick], (0.0, -1.30, 2.50), 'totem_knochen')
    for sx in (-1, 1):
        scheibe(b, (sx * 0.38, -0.725, 3.07), 0.16, 'totem_auge', (0, -0.90, 0.45), seg=6)
    braue(b, 0.60, 3.19, -0.45, -0.70, hoch=0.12)
    mitte = b.objekt('totem_mitte')
    fl = []
    for sx in (-1, 1):
        ob = fluegel(sx)
        ob.parent = mitte
        ob.matrix_parent_inverse = Matrix.Identity(4)
        ob.location = (sx * SCHULTER[0], SCHULTER[1], SCHULTER[2])
        fl.append(ob)

    # Maske mit Stirnband, Kappe und Hoernern
    b = Bau()
    stamm(b, [(0.60, 0.58, 0.17, 3.71), (0.64, 0.62, 0.18, 4.25), (0.66, 0.64, 0.18, 5.00)], 'totem_holz',
          unten='totem_kern')
    # das Stirnband liegt schraeg wie eine Hutkrempe: von oben aus jeder Richtung zu sehen
    stamm(b, [(0.66, 0.64, 0.18, 5.00), (0.38, 0.36, 0.11, 5.24)], 'stamm_totem_band', kacheln=4)
    krone = ecken8(0.38, 0.36, 0.11, 5.24)
    for i in range(8):
        poly(b, [krone[i], krone[(i + 1) % 8], (0, 0, 5.44)], 'totem_schnitz', (0, 0, 1))
    relief(b, [(-0.17, 4.16), (0.17, 4.16), (0.08, 4.62), (-0.08, 4.62)], -0.50, -0.84, 'totem_schnitz',
           schmal=0.8, dz=-0.05)
    poly(b, [(-0.38, -0.632, 3.94), (0.38, -0.632, 3.94), (0.32, -0.632, 4.11), (-0.32, -0.632, 4.11)],
         'dunkel', (0, -1, 0))
    for sx in (-1, 1):
        zahn(b, sx * 0.24, -0.68, 3.95, 0.065, 0.24)
        horn(b, sx)
    augen(b, 0.12, 0.49, 4.35, 0.21, -0.73, -0.605)
    braue(b, 0.54, 4.53, -0.42, -0.67, hoch=0.11)
    kopf = b.objekt('totem_oben')

    # Arbeit (ein Gefolgsmann ist im Totem): Feuer im Maul, Glutpunkte rund um den Sockel
    effekt('totem', 'flamme', (0.0, -0.98, 0.76), staerke=1.0)
    for x, y in ((-0.92, -0.92), (0.92, -0.92), (0.92, 0.92), (-0.92, 0.92)):
        effekt('totem', 'licht', (x, y, 0.55), staerke=1.25, farbe=(1.0, 0.58, 0.22))

    objs = [fuss, mitte] + fl + [kopf]
    log('  zusammen %d Dreiecke' % sum(len(f.vertices) - 2 for o in objs for f in o.data.polygons))
    bpy.context.view_layer.update()
    return objs


auftrag_neu('totem', 'buildings/totem.glb', totem, footprint=(3, 3))
