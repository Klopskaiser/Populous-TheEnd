"""Naturhain (buildings/nature_grove.glb): hier werden aus je zwei Braves ein Hirschkrieger.

ENTWURF seit 2026-12-29, noch nicht im Spiel. Vorgaben des Nutzers: kostet 20 Holz, wird durch
die Tierzucht freigeschaltet. Footprint vorerst 5 x 5, Eingang -Y (mittig, x = 0).

Bild: zwei lebende Staemme links und rechts des Eingangs neigen sich zueinander, winden sich
ueber dem Tor zu einem Stamm (zwei werden eins, wie die Braves) und tragen ein riesiges Geweih
aus blankem Holz. Dahinter eine runde Halle aus Flechtwerk und lebenden Pfosten unter einer
Mooskuppel. Der Vorhof: rechts eine Quelle in Feldsteinen, links ein Totem mit geschnitztem
Affenkopf; die Mitte bleibt als Weg frei. Moos nur auf der Kuppel, keine Buesche, keine
Menhire (Vorgabe 2026-12-29).

Farbmarker: Rundschild stamm_geweih (Geweih ueber Huf, dasselbe Zeichen wie auf dem Schurz des
Hirschkriegers) ueber dem Tor, an der Hallenrueckseite und an beiden Seiten; stamm_dach auf der Kuppel,
bemalte Ringe (stamm_pfosten) um beide Staemme und den Pfahl des Totems (der Kopf bleibt ohne Farbe).
"""
from gebaeude_bauen import *
import gebaeude_bauen as G

M = 'nature_grove'


# --- Stammeszeichen: Geweih ueber Huf ---------------------------------------------------

def zeichen_geweih():
    ax = np.abs(ZX)

    def strich(a, c, d):
        ux, uy = c[0] - a[0], c[1] - a[1]
        t = np.clip(((ax - a[0]) * ux + (ZY - a[1]) * uy) / (ux * ux + uy * uy), 0, 1)
        return np.hypot(ax - a[0] - ux * t, ZY - a[1] - uy * t) < d
    g = strich((0.0, -0.16), (0.14, 0.00), 0.075) | strich((0.14, 0.00), (0.44, 0.16), 0.070) | strich((0.44, 0.16), (0.46, 0.52), 0.062)
    g |= strich((0.20, 0.04), (0.17, 0.42), 0.058)
    huf = (ax > 0.045) & (ax < 0.25 - 0.25 * (ZY + 0.62) * (ZY > -0.62)) & (ZY < -0.27) & (ZY > -0.62)
    return g | huf


zeichen_neu('stamm_geweih', zeichen_geweih)


# --- Texturen ---------------------------------------------------------------------------

def tex_lebholz(rng):
    """Lebende Rinde: warmes Braun, tiefe Laengsfurchen."""
    furche = rausch(rng, 26, 4) + 0.6 * rausch(rng, 60, 9)
    col = np.ones((N, N, 3)) * farbe(166, 126, 86)
    col *= (1 + 0.16 * furche + 0.06 * rausch(rng, 110))[..., None]
    return mische(col, farbe(74, 53, 37), glatt(0.7, 1.7, -furche) * 0.80)


def tex_geweihholz(rng):
    """Blankes, ausgeblichenes Holz wie Horn: Riefen laengs, unten dunkler Grund in den Rissen."""
    riefe = rausch(rng, 34, 3)
    col = np.ones((N, N, 3)) * farbe(228, 206, 164)
    col *= (1 + 0.10 * riefe + 0.05 * rausch(rng, 90, 20))[..., None]
    return mische(col, farbe(150, 118, 82), glatt(0.9, 2.0, -riefe) * 0.65)


def tex_ranken(rng):
    """Flechtwand, in die Laub eingewachsen ist."""
    col = G._basis('flechtwerk') * 1.20
    blatt = glatt(0.25, 1.0, rausch(rng, 9) + 0.5 * rausch(rng, 24))
    laub = farbe(118, 150, 60) * (1 + 0.22 * rausch(rng, 40))[..., None]
    return mische(col, laub, blatt * 0.92)


def tex_quelle(rng):
    """Quellwasser: fahles Licht, fast farblos (Blau, Gelb und Gruen sind Stammesfarben)."""
    dx, dy = XX - 0.5, YY - 0.5
    r = np.sqrt(dx * dx + dy * dy) * 2
    ringe = 0.5 + 0.5 * np.cos(r * 17 + 0.7 * rausch(rng, 5))
    col = mische(farbe(92, 116, 112), farbe(190, 206, 196), glatt(1.0, 0.1, r) * 0.6 + 0.4 * ringe * glatt(1.05, 0.5, r))
    return mische(col, farbe(240, 246, 236), glatt(0.35, 0.05, r) * 0.8)


def tex_hof(rng):
    """Waldboden: festgetretene Erde mit etwas trockenem Laub."""
    col = np.ones((N, N, 3)) * farbe(140, 112, 78)
    col *= (1 + 0.13 * fbm(rng, 5, 4))[..., None]
    col = mische(col, farbe(108, 84, 58), glatt(0.4, 1.3, rausch(rng, 6)) * 0.60)
    return mische(col, farbe(172, 124, 62), glatt(1.6, 2.2, rausch(rng, 46)) * 0.7)


textur_neu('naturhain_lebholz', tex_lebholz, kachel_m=1.0)
textur_neu('naturhain_geweih', tex_geweihholz, kachel_m=0.8)
textur_neu('naturhain_ranken', tex_ranken, kachel_m=1.1, beidseitig=True)
textur_neu('naturhain_quelle', tex_quelle, kachel_m=1.0, leucht=0.30)
textur_neu('naturhain_moos', lambda rng: G._basis('moos') * 1.65, kachel_m=1.2, beidseitig=True)
textur_neu('naturhain_hof', tex_hof, kachel_m=1.6)


# --- Bauteile ---------------------------------------------------------------------------

def ast(b, pts, radien, mat, seg=6, ende='spitz', ringmat=None):
    """Gewachsenes Rohr: Dicke je Punkt, Spitze oder Schnittflaeche am Ende.
    ringmat = {Stueck: Material} faerbt einzelne Stuecke um."""
    P = [Vector(p) for p in pts]
    n = len(P)
    T = [(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized() for i in range(n)]
    a = Vector((0, 0, 1)) if abs(T[0].z) < 0.8 else Vector((0, -1, 0))
    N_ = [(a - T[0] * a.dot(T[0])).normalized()]
    for i in range(1, n):
        N_.append((N_[-1] - T[i] * N_[-1].dot(T[i])).normalized())
    ringe = []
    for i in range(n):
        B = T[i].cross(N_[i])
        ringe.append([P[i] + (N_[i] * math.cos(2 * math.pi * k / seg) + B * math.sin(2 * math.pi * k / seg)) * radien[i] for k in range(seg)])
    t = kachel(mat)
    umf = max(1, round(2 * math.pi * max(radien) / t * 1.2))
    s = 0.0
    letzte = n - 1
    for i in range(letzte):
        l = (P[i + 1] - P[i]).length
        m = (ringmat or {}).get(i, mat)
        spitz = ende == 'spitz' and i == letzte - 1
        for k in range(seg):
            j = (k + 1) % seg
            u0, u1 = k / seg * umf, (k + 1) / seg * umf
            if spitz:
                b.flaeche([ringe[i][k], ringe[i][j], P[-1]], [(u0, s / t), (u1, s / t), ((u0 + u1) / 2, (s + l) / t)], m)
            else:
                b.flaeche([ringe[i][k], ringe[i][j], ringe[i + 1][j], ringe[i + 1][k]],
                          [(u0, s / t), (u1, s / t), (u1, (s + l) / t), (u0, (s + l) / t)], m)
        s += l
    if ende == 'schnitt':
        poly(b, ringe[-1], 'hirnholz', T[-1], [(0.5 + 0.5 * math.cos(2 * math.pi * k / seg), 0.5 + 0.5 * math.sin(2 * math.pi * k / seg)) for k in range(seg)])


def ei(b, mitte, halb, mat, seg=8, ringe=5):
    """Ellipsoid mit den Halbachsen halb = (x, y, z)."""
    rx, ry, rz = halb
    pr = [(math.sin(math.pi * i / ringe), -rz * math.cos(math.pi * i / ringe)) for i in range(ringe + 1)]
    pr[0], pr[-1] = (0.0, -rz), (0.0, rz)
    with trafo(b, Matrix.Translation(mitte)):
        dreh(b, pr, mat, seg=seg, a0=math.pi / seg, a1=math.pi / seg + 2 * math.pi, r_ref=max(rx, ry), verzerr=lambda j: (rx, ry))


def affenkopf(b):
    """Geschnitzter Affenkopf, Gesicht nach -Y, Mitte im Ursprung, rund 0,75 m breit samt Ohren
    1 m: dunkler Schaedel, helles Gesicht aus blankem Holz, keine
    Stammesfarbe im Gesicht (sah nach Traenen aus)."""
    holz, hell = 'naturhain_lebholz', 'naturhain_geweih'
    ei(b, (0, 0, 0.02), (0.36, 0.31, 0.36), holz)
    for sx in (-1, 1):
        ei(b, (sx * 0.40, 0.02, 0.05), (0.145, 0.06, 0.165), holz, seg=8, ringe=4)          # Ohren
        scheibe(b, (sx * 0.41, -0.050, 0.05), 0.090, hell, (0, -1, 0), seg=7)
        ei(b, (sx * 0.125, -0.23, 0.055), (0.145, 0.10, 0.135), hell, seg=7, ringe=4)          # helle Augenhoefe
        scheibe(b, (sx * 0.135, -0.350, 0.055), 0.056, 'dunkel', (sx * 0.12, -1, 0.0), seg=7)
        scheibe(b, (sx * 0.042, -0.522, -0.095), 0.026, 'dunkel', (0, -1, 0.1), seg=5)          # Nuestern
        ei(b, (sx * 0.215, -0.09, -0.150), (0.165, 0.180, 0.215), holz, seg=7, ringe=4)          # Backenbart
    ei(b, (0, -0.02, 0.300), (0.130, 0.210, 0.150), holz, seg=6, ringe=4)          # Scheitelkamm
    ei(b, (0, -0.28, -0.155), (0.235, 0.235, 0.165), hell, seg=10, ringe=5)          # Schnauze
    ast(b, [(-0.31, -0.19, 0.165), (-0.15, -0.325, 0.178), (0, -0.340, 0.125), (0.15, -0.325, 0.178), (0.31, -0.19, 0.165)], [0.055, 0.068, 0.055, 0.068, 0.055], holz, seg=5, ende='schnitt')
    maul = [(x, -0.28 - 0.235 * math.sqrt(max(0.0, 1 - (x / 0.235) ** 2 - (0.065 / 0.165) ** 2)), -0.220 + 0.9 * x * x) for x in (-0.175, -0.10, 0.0, 0.10, 0.175)]
    rohr(b, maul, 0.026, 'dunkel', seg=4)
    for sx in (-1, 1):                  # Eckzaehne
        ast(b, [(sx * 0.105, -0.485, -0.195), (sx * 0.108, -0.505, -0.250), (sx * 0.105, -0.495, -0.320)], [0.030, 0.024, 0.0], hell, seg=4)


# --- Naturhain --------------------------------------------------------------------------

def stamm_linie(s):
    """Achse eines der beiden Staemme bis zur Gabel; s = 1 rechts. Oberhalb des Tors eine
    halbe Schraube um die gemeinsame Achse, danach wechselt der Stamm die Seite."""
    fuss = [(s * 1.34, -1.22, -0.15), (s * 1.27, -1.20, 0.35), (s * 1.24, -1.18, 0.95), (s * 1.23, -1.18, 1.12), (s * 1.08, -1.12, 1.75), (s * 0.68, -1.06, 2.36)]
    r = [0.40, 0.29, 0.245, 0.24, 0.235, 0.225]
    for i in range(6):
        w = math.pi * i / 5
        fuss.append((s * 0.185 * math.cos(w), -1.03 - 0.185 * s * math.sin(w), 2.68 + 0.22 * i))
        r.append(0.205 - 0.006 * i)
    r[-1] = 0.13                        # steckt in der Rose des Geweihs
    return fuss, r


def naturhain():
    rng = np.random.default_rng(12)
    HY, RX, RY = 0.88, 1.58, 1.32       # Halle: Mitte und Halbachsen der Wand
    WAND = 1.24
    KUPPEL = [(0.0, 2.86), (0.26, 2.42), (0.70, 2.10), (1.28, 1.66), (1.80, 1.06)]     # geschweift, spitz
    b = Bau()

    # Vorhof
    hof = [(-2.05, -2.30), (-0.80, -2.50), (0.80, -2.50), (2.05, -2.30), (2.42, -1.40), (2.30, -0.30), (-2.30, -0.30), (-2.42, -1.40)]
    poly(b, [(x, y, 0.012) for x, y in hof], 'naturhain_hof', (0, 0, 1))

    # Halle: Flechtwand mit eingewachsenem Laub, lebende Pfosten, Mooskuppel
    seg = 12
    ecke = [(RX * math.cos(math.pi / seg + 2 * math.pi * i / seg), HY + RY * math.sin(math.pi / seg + 2 * math.pi * i / seg)) for i in range(seg + 1)]
    wand(b, ecke, 0.0, WAND + 0.12, 'naturhain_ranken')
    for i, (x, y) in enumerate(ecke[:-1]):
        if y > -0.45:                   # vorn uebernimmt der Torbogen
            q = Vector((x, y - HY, 0)).normalized()
            ast(b, [(x + 0.16 * q.x, y + 0.16 * q.y, -0.05), (x + 0.03 * q.x, y + 0.03 * q.y, 0.45), (x + 0.05 * q.x, y + 0.05 * q.y, WAND + 0.10)], [0.15, 0.095, 0.085], 'naturhain_lebholz', seg=4, ende='offen')
    dach_rund(b, KUPPEL, seg=12, mat='naturhain_moos', mitte=(0.0, HY), fy=0.86, a0=math.pi / 12, spitze_m=0.78)
    # Traufwulst aus gewundenen Aesten
    traufe = [(1.77 * math.cos(2 * math.pi * i / 12 + math.pi / 12), HY + 1.77 * 0.86 * math.sin(2 * math.pi * i / 12 + math.pi / 12), 1.07 + 0.035 * (-1) ** i) for i in range(12)]
    rohr(b, traufe, 0.075, 'naturhain_lebholz', seg=4, zu=True)

    # Zweigbuendel auf der Spitze (deckt den dunklen Kern der Strohkappe)
    for i in range(5):
        w = 2 * math.pi * i / 5 + 0.3
        ast(b, [(0.03 * math.cos(w), HY + 0.03 * math.sin(w), 2.62), (0.07 * math.cos(w), HY + 0.07 * math.sin(w), 2.95), (0.24 * math.cos(w), HY + 0.24 * math.sin(w), 3.22)], [0.075, 0.05, 0.0], 'naturhain_geweih', seg=3)

    # Eingang: dunkle Oeffnung, davor ein Bogen aus Wurzeln
    ty = HY - RY * math.cos(math.pi / seg) - 0.03
    tor = [(-0.52, 0.0), (0.52, 0.0), (0.52, 0.92), (0.36, 1.32), (0.0, 1.50), (-0.36, 1.32), (-0.52, 0.92)]
    poly(b, [(x, ty - 0.30, z) for x, z in tor], 'dunkel', (0, -1, 0))
    for sx in (-1, 1):                  # Laibung bis an die Wand
        poly(b, [(sx * 0.56, ty - 0.29, 0), (sx * 0.56, ty + 0.10, 0), (sx * 0.56, ty + 0.10, 1.2), (sx * 0.56, ty - 0.29, 1.0)], 'naturhain_ranken', (sx, 0, 0))
    bogen_ = [(-0.66, -0.08), (-0.60, 0.60), (-0.54, 1.02), (-0.34, 1.42), (0.0, 1.60), (0.34, 1.42), (0.54, 1.02), (0.60, 0.60), (0.66, -0.08)]
    ast(b, [(x, ty - 0.34, z) for x, z in bogen_], [0.17, 0.12, 0.11, 0.11, 0.12, 0.11, 0.11, 0.12, 0.17], 'naturhain_lebholz', seg=5, ende='offen')

    # Zwillingsstaemme: ein bemalter Ring je Stamm, Wurzelanlauf
    for s in (1, -1):
        pts, r = stamm_linie(s)
        x, y, z = pts[-1]
        ast(b, pts, r, 'naturhain_lebholz', seg=7, ende='offen', ringmat={2: 'stamm_pfosten'})
        for grad, l in ((-75, 0.72), (20, 0.60), (150, 0.55)):
            w = math.radians(grad if s > 0 else 180 - grad)
            d = Vector((math.cos(w), math.sin(w), 0))
            f = Vector((s * 1.31, -1.21, 0))
            ast(b, [f + d * 0.10 + Vector((0, 0, 0.42)), f + d * 0.38 + Vector((0, 0, 0.15)), f + d * l + Vector((0, 0, -0.04))], [0.15, 0.115, 0.03], 'naturhain_lebholz', seg=4)
    # Geweih: jede Stange setzt einen Stamm fort (der rechte endet links und umgekehrt)
    # Eigenes Objekt: es bleibt bei Bau und Zerstoerung ganz (Zacken ohne Stange schwebten) und faellt in Stufe 3
    g = Bau()
    for s in (1, -1):
        pts, r = stamm_linie(-s)
        a = Vector(pts[-1])
        stange = [a - Vector((0, 0, 0.12)), Vector((s * 0.46, -0.98, 4.06)), Vector((s * 1.08, -0.86, 4.28)), Vector((s * 1.72, -0.64, 4.62)), Vector((s * 2.14, -0.30, 5.12)), Vector((s * 2.12, 0.14, 5.72))]
        ast(g, stange, [0.195, 0.190, 0.175, 0.150, 0.110, 0.0], 'naturhain_geweih', seg=6)
        # nach hinten geneigt: die Spielkamera schaut 55 Grad von oben, so liegt das Geweih breit im Bild
        for i, u, d, l, rr in ((1, 0.25, (0.10, -0.85, 0.30), 0.62, 0.095), (2, 0.10, (-0.20, 0.42, 0.88), 0.86, 0.095), (2, 0.95, (-0.16, 0.45, 0.88), 0.98, 0.095),
                               (3, 0.55, (0.92, 0.05, 0.30), 0.52, 0.080), (4, 0.15, (-0.62, 0.40, 0.66), 0.72, 0.075)):
            p = stange[i].lerp(stange[i + 1], u)
            d = Vector((s * d[0], d[1], d[2])).normalized()
            e = p + d * l + Vector((0, 0, 0.10))
            ast(g, [p, p + d * l * 0.55 - Vector((0, 0, 0.03)), e], [rr, rr * 0.72, 0.0], 'naturhain_geweih', seg=4)
        # Rose: Wulst am Stangenansatz wie beim echten Geweih, deckt den Uebergang vom Stamm
        t = (stange[1] - stange[0]).normalized()
        u = t.cross(Vector((0, 1, 0))).normalized()
        v = t.cross(u)
        rohr(g, [stange[0] + t * 0.10 + (u * math.cos(2 * math.pi * k / 7) + v * math.sin(2 * math.pi * k / 7)) * 0.185 for k in range(7)], 0.075, 'naturhain_geweih', seg=4, zu=True)

    # Zeichen: ueber dem Tor im Kreuz der Staemme, hinten und seitlich an der Halle
    scheibe(b, (0.0, -1.44, 2.58), 0.40, 'stamm_geweih', (0, -1, 0.10), seg=10, uv_rund=True)
    scheibe(b, (0.0, HY + 1.56, 0.66), 0.38, 'stamm_geweih', (0, 1, 0.30), seg=10, uv_rund=True)
    for sx in (-1, 1):
        scheibe(b, (sx * 1.84, HY, 0.66), 0.38, 'stamm_geweih', (sx, 0, 0.30), seg=10, uv_rund=True)

    # Vorhof rechts: Quelle in Feldsteinen
    qx, qy = 1.62, -1.98
    with trafo(b, Matrix.Translation((qx, qy, 0))):
        f = [rng.uniform(0.96, 1.05) for _ in range(9)]
        dreh(b, [(0.52, -0.1), (0.50, 0.24), (0.36, 0.26), (0.34, 0.12)], 'fels', seg=9, verzerr=lambda j: (f[j], f[j]))
        scheibe(b, (0, 0, 0.17), 0.40, 'naturhain_quelle', (0, 0, 1), seg=9, uv_rund=True)
    # links: Totem, ein Pfahl mit geschnitztem Affenkopf; leicht nach oben geneigt, der Kamera entgegen
    kx, ky = -1.66, -1.74
    ast(b, [(kx, ky, -0.1), (kx, ky, 0.32), (kx, ky, 0.56), (kx, ky, 0.86), (kx, ky, 1.20)], [0.34, 0.27, 0.26, 0.29, 0.35], 'naturhain_lebholz', seg=7, ende='schnitt', ringmat={1: 'stamm_pfosten'})
    with trafo(b, Matrix.Translation((kx, ky, 1.46)) @ Matrix.Rotation(math.radians(8), 4, 'Z') @ Matrix.Rotation(math.radians(-24), 4, 'X') @ Matrix.Scale(1.28, 4)):
        affenkopf(b)

    # Arbeitseffekte: Lichtpunkte ueber der Quelle und im Tor
    effekt(M, 'licht', (qx, qy, 0.35), staerke=0.9, farbe=(0.80, 1.0, 0.72))
    effekt(M, 'licht', (0.0, ty - 0.45, 0.70), staerke=1.0, farbe=(1.0, 0.86, 0.50))

    # Innenskelett: Pfostenkranz mit Rahm und Kuppelrippen, dazu die beiden Staemme
    sk = Skelett()
    n = 8
    kranz = [(1.28 * math.cos(math.pi / n + 2 * math.pi * i / n), HY + 1.04 * math.sin(math.pi / n + 2 * math.pi * i / n)) for i in range(n)]
    for x, y in kranz:
        sk.balken_neu((x, y, 0.0), (x, y, WAND))
        sk.kette([(x, y, WAND), (x * 0.60, HY + (y - HY) * 0.60, 1.68), (0.0, HY, 2.12)])
    for (xa, ya), (xb, yb) in zip(kranz, kranz[1:] + kranz[:1]):
        sk.balken_neu((xa, ya, WAND), (xb, yb, WAND))
    for s in (1, -1):
        pts, _ = stamm_linie(s)
        sk.kette([(pts[1][0], pts[1][1], 0.0), pts[2], pts[4], pts[5], (0.0, -1.03, 2.75)])
    sk.balken_neu((0.0, -1.03, 2.75), (0.0, -1.03, 3.70))
    sk.ganz = {'steine': [{'knoten': 'geweih', 'staerke': 0.25}],
               'weg_je_stufe': [0, 0, 0, 1], 'weg_beim_bau': [1, 1, 0, 0]}
    SKELETTE[M] = sk

    obs = [b.objekt(M), g.objekt('geweih')]
    log('  %d Dreiecke' % sum(len(f.vertices) - 2 for o in obs for f in o.data.polygons))
    return obs


auftrag_neu('naturhain', 'buildings/nature_grove.glb', naturhain, footprint=(5, 5))
