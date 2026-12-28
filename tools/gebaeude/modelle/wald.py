"""Nadel- und Laubbaeume (Nutzervorgabe 2026-12-28), je zwei Variationen desselben Baumtyps.
Sie ersetzen Tanne und Laubbaum aus dem Kern. Welche Variation ein Baum zeigt, entscheidet
im Spiel seine Kachel (Balance.TREE_TYPE_PARAMS.variants, TreeResource._create_visuals).

  fichte -> trees/tree.glb       kiefer -> trees/tree_pine.glb    (Typ Nadelbaum, STANDARD)
  linde  -> trees/tree_leaf.glb  birke  -> trees/tree_birch.glb   (Typ Laubbaum, LEAF; das
                                 Spiel staucht ihn in der Breite auf 75 %)

  goldbambus   -> trees/tree_bamboo_gold.glb  (Typ Bambus, neben dem Horst aus dem Kern)
  faecherpalme -> trees/tree_palm_fan.glb     (Typ Palme, neben der Kokospalme aus dem Kern)
  adlerfarn    -> decor/ferns_bracken.glb     (Typ Farn, neben decor/ferns.glb; zwei Groessen
                                 bracken_1, bracken_2)

Alle Kronentexturen laufen ueber die Hoehe eines Kronenteils (v = 0 unten, 1 oben), damit
unter jedem Astkranz und jedem Laubballen ein Schatten steht. Je Baum zwei Materialien.
"""
from gebaeude_bauen import *


# --- Texturen ------------------------------------------------------------------------

def _zweige(rng, dunkel, mittel, hell):
    """Astkranz: v = 0 Zweigspitzen (hell), v = 1 am Stamm (im Schatten des naechsten)."""
    v = 1 - YY
    col = np.ones((N, N, 3)) * mittel
    col = mische(col, dunkel, glatt(0.35, 0.95, v + 0.07 * rausch(rng, 9, 4)))
    # Nadelbueschel: laengs gestreckte Flecken, die zur Spitze hin heller werden
    b = rausch(rng, 22, 7)
    col *= (1 + 0.17 * b + 0.08 * rausch(rng, 60, 14))[..., None]
    col = mische(col, hell, glatt(0.30, 0.02, v + 0.06 * b) * 0.75)
    return mische(col, dunkel * 0.6, glatt(1.1, 1.9, rausch(rng, 26, 8)) * 0.55)


def _blaetter(rng, dunkel, mittel, hell):
    """Laubballen: unten Schatten, oben Licht, darauf Blattbueschel mit weichem Schatten."""
    v = 1 - YY
    b = 0.7 * rausch(rng, 13, 15) + 0.5 * rausch(rng, 26, 30)
    licht = np.clip(v + 0.10 * fbm(rng, 4, 3) + 0.10 * b, 0, 1)
    col = np.ones((N, N, 3)) * mittel
    col = mische(col, dunkel, glatt(0.55, 0.05, licht))
    col = mische(col, hell, glatt(0.50, 1.0, licht) * 0.65)
    col = mische(col, dunkel, glatt(-0.35, -1.3, b) * 0.70)
    col = mische(col, hell, glatt(0.7, 1.5, b) * glatt(0.15, 0.6, v) * 0.45)
    return col * (1 + 0.07 * rausch(rng, 70))[..., None]


def tex_fichtenzweig(rng):
    return _zweige(rng, farbe(26, 42, 26), farbe(52, 80, 42), farbe(112, 138, 72))


def tex_kiefernadeln(rng):
    return _blaetter(rng, farbe(28, 46, 34), farbe(58, 86, 52), farbe(108, 134, 78))


def tex_lindenlaub(rng):
    return _blaetter(rng, farbe(42, 54, 18), farbe(88, 106, 38), farbe(142, 154, 62))


def tex_birkenlaub(rng):
    return _blaetter(rng, farbe(62, 78, 24), farbe(118, 138, 48), farbe(172, 180, 80))


def tex_kiefernrinde(rng):
    """Unten graubraun gefeldert, im Ganzen rotbraun."""
    col = np.ones((N, N, 3)) * farbe(128, 86, 60)
    col *= (1 + 0.14 * rausch(rng, 26, 7))[..., None]
    return mische(col, farbe(72, 46, 34), glatt(0.9, 1.7, rausch(rng, 24, 9)) * 0.8)


def tex_birkenrinde(rng):
    """Weiss mit kurzen dunklen Querstrichen."""
    col = np.ones((N, N, 3)) * farbe(214, 208, 194)
    col *= (1 + 0.05 * fbm(rng, 5, 3))[..., None]
    return mische(col, farbe(52, 46, 42), glatt(1.25, 1.75, rausch(rng, 5, 18)) * 0.9)


def tex_goldrohr(rng):
    """Bambusrohr goldgelb, einzelne gruene Laengsstreifen, drei Knoten je Kachel."""
    col = np.ones((N, N, 3)) * farbe(192, 152, 56)
    col *= (1 + 0.07 * rausch(rng, 20, 2) + 0.04 * rausch(rng, 160, 8))[..., None]
    col = mische(col, farbe(104, 122, 44), glatt(0.9, 1.3, rausch(rng, 9, 1)) * 0.8)
    knoten = np.abs(((YY * 3) % 1.0) - 0.5)
    col = mische(col, farbe(226, 200, 116), glatt(0.41, 0.45, knoten) * 0.7)
    return mische(col, farbe(92, 66, 28), glatt(0.465, 0.485, knoten))


def tex_faecherblatt(rng):
    """Faecherblatt: v = 0 am Stiel, 1 an den Spitzen; schmale Falten laengs (u)."""
    v = 1 - YY
    col = mische(farbe(58, 90, 48), farbe(112, 142, 74), glatt(0.05, 0.95, v))
    col = col * (1 + 0.06 * rausch(rng, 8) + 0.04 * rausch(rng, 100))[..., None]
    falte = np.abs(((XX * 6) % 1.0) - 0.5) * 2
    col *= (0.72 + 0.36 * falte)[..., None]
    return mische(col, farbe(176, 160, 92), glatt(0.88, 1.0, v) * 0.6)


def tex_trockenblatt(rng):
    """Trockene Blaetter unter der Krone: strohbraun, laengs gefasert, oben im Schatten."""
    v = 1 - YY
    col = np.ones((N, N, 3)) * farbe(150, 118, 74)
    col *= (1 + 0.20 * rausch(rng, 34, 4) + 0.06 * rausch(rng, 90))[..., None]
    return mische(col, farbe(70, 50, 32), glatt(0.45, 1.0, v) * 0.75)


def tex_adlerfarn(rng):
    """Fieder des Adlerfarns: v = 0 an der Mittelrippe, 1 an der Spitze; gelbgruen, kleine
    Fiederchen als Querstreifen beiderseits der hellen Rippe (u = 0,5)."""
    mitte = np.abs(XX - 0.5)
    v = 1 - YY
    col = mische(farbe(78, 112, 36), farbe(142, 164, 62), glatt(0.0, 1.0, v))
    col = col * (1 + 0.07 * rausch(rng, 7) + 0.05 * rausch(rng, 90))[..., None]
    streif = (v * 8 - mitte * 1.6) % 1.0
    col = mische(col, farbe(38, 62, 22), glatt(0.24, 0.06, streif) * glatt(0.02, 0.10, mitte) * 0.75)
    return mische(col, farbe(176, 178, 96), glatt(0.05, 0.02, mitte) * 0.7)


textur_neu('goldrohr', tex_goldrohr, 0.7)
textur_neu('faecherblatt', tex_faecherblatt, 1.0, beidseitig=True)
textur_neu('trockenblatt', tex_trockenblatt, 1.0, beidseitig=True)
textur_neu('adlerfarn', tex_adlerfarn, 1.0, beidseitig=True)
textur_neu('fichtenzweig', tex_fichtenzweig)
textur_neu('kiefernadeln', tex_kiefernadeln)
textur_neu('lindenlaub', tex_lindenlaub)
textur_neu('birkenlaub', tex_birkenlaub)
textur_neu('kiefernrinde', tex_kiefernrinde, 0.7)
textur_neu('birkenrinde', tex_birkenrinde, 0.7)


# --- Bauteile ------------------------------------------------------------------------

def kranz(b, rng, z_spitze, z_rand, r, zacken, drehung, mat, mitte=(0.0, 0.0), haengen=0.07):
    """Astkranz: Stern aus Zweigspitzen und Kerben, Spitzen haengen tiefer."""
    n = 2 * zacken
    P = []
    for j in range(n):
        w = drehung + 2 * math.pi * j / n
        if j % 2:
            rr, zz = r * rng.uniform(0.62, 0.70), z_rand + 0.05
        else:
            rr, zz = r * rng.uniform(0.90, 1.08), z_rand - haengen * rng.uniform(0.6, 1.4)
        P.append((mitte[0] + rr * math.cos(w), mitte[1] + rr * math.sin(w), zz))
    oben = (mitte[0], mitte[1], z_spitze)
    unten = (mitte[0], mitte[1], z_rand + 0.14)
    for j in range(n):
        a, c = P[j], P[(j + 1) % n]
        va, vc = (0.02, 0.20) if j % 2 == 0 else (0.20, 0.02)
        u0, u1 = j * 2.0 / n, (j + 1) * 2.0 / n
        poly(b, [a, c, oben], mat, uvs=[(u0, va), (u1, vc), ((u0 + u1) / 2, 0.98)])
        poly(b, [c, a, unten], mat, uvs=[(u1, 0.80), (u0, 0.80), ((u0 + u1) / 2, 0.98)])


def ballen(b, rng, mitte, r, h, mat, liste, seg=7, rauh=0.10):
    """Laubballen (Radius r, Hoehe h), leicht unregelmaessig. liste merkt sich die Mitten
    fuer die weichen Normalen."""
    m = Vector(mitte)
    a0 = rng.uniform(0, 2 * math.pi)
    ringe = []
    for i, (fr, fz) in enumerate(((0.96, -0.17), (0.74, 0.27))):
        ringe.append([m + Vector((r * fr * f * math.cos(w), r * fr * f * math.sin(w),
                                  h * (fz + 0.05 * rng.uniform(-1, 1))))
                      for j in range(seg)
                      for w in (a0 + 2 * math.pi * (j + 0.5 * i) / seg,)
                      for f in (1 + rauh * rng.uniform(-1, 1),)])
    unten = m + Vector((0, 0, -0.37 * h))
    oben = m + Vector((r * 0.1 * rng.uniform(-1, 1), r * 0.1 * rng.uniform(-1, 1), 0.47 * h))
    k = max(1, round(2 * math.pi * r / h / 1.6)) * 1.0
    v = lambda p: min(0.98, max(0.02, (p.z - m.z) / h + 0.5))
    A, C = ringe
    for j in range(seg):
        j1 = (j + 1) % seg
        u, u1, um = k * j / seg, k * (j + 1) / seg, k * (j + 0.5) / seg
        u2 = k * (j + 1.5) / seg
        for pts, uu in (((A[j1], A[j], unten), (u1, u, um)),
                        ((A[j], A[j1], C[j]), (u, u1, um)),
                        ((A[j1], C[j1], C[j]), (u1, u2, um)),
                        ((C[j], C[j1], oben), (um, u2, u1))):
            poly(b, pts, mat, uvs=[(x, v(p)) for x, p in zip(uu, pts)])
    liste.append((m, r, h))


def ast(b, von, nach, r0, r1, mat, seg=4):
    """Sich verjuengender Ast ohne Enden."""
    von, nach = Vector(von), Vector(nach)
    d = (nach - von).normalized()
    x = d.cross(Vector((0.3, 1, 0.1))).normalized()
    y = d.cross(x)
    ring = lambda p, r: [p + (x * math.cos(2 * math.pi * j / seg)
                              + y * math.sin(2 * math.pi * j / seg)) * r for j in range(seg)]
    A, C = ring(von, r0), ring(nach, r1)
    l = (nach - von).length / kachel(mat)
    for j in range(seg):
        j1 = (j + 1) % seg
        n = (A[j] + A[j1]) / 2 - von
        poly(b, [A[j], A[j1], C[j1], C[j]], mat, n,
             uvs=[(j / seg, 0), ((j + 1) / seg, 0), ((j + 1) / seg, l), (j / seg, l)])


def stamm(b, pfad, mat, seg=6):
    """Stamm aus Ringen entlang [(x, y, z, r), ...]."""
    for (xa, ya, za, ra), (xb, yb, zb, rb) in zip(pfad, pfad[1:]):
        for j in range(seg):
            w, w1 = 2 * math.pi * j / seg, 2 * math.pi * (j + 1) / seg
            t = kachel(mat)
            uf = max(1, round(2 * math.pi * pfad[0][3] / t))
            p = lambda x, y, z, r, a: (x + r * math.cos(a), y + r * math.sin(a), z)
            poly(b, [p(xa, ya, za, ra, w), p(xa, ya, za, ra, w1), p(xb, yb, zb, rb, w1),
                     p(xb, yb, zb, rb, w)], mat,
                 uvs=[(uf * j / seg, za / t), (uf * (j + 1) / seg, za / t),
                      (uf * (j + 1) / seg, zb / t), (uf * j / seg, zb / t)])


def weich(ob, laub, liste, mitte):
    """Normalen der Krone: halb vom Ballen, halb von der ganzen Krone weg. Dadurch wirkt die
    Krone rund und das Licht laeuft weich darueber, trotz weniger Dreiecke."""
    me = ob.data
    idx = [i for i, m in enumerate(me.materials) if m.name.split('.')[0] == laub]
    normalen = [Vector(n.vector) for n in me.corner_normals]
    for f in me.polygons:
        if f.material_index not in idx:
            continue
        c = f.center
        m, r, h = min(liste, key=lambda e: abs(Vector(((c.x - e[0].x) / e[1], (c.y - e[0].y) / e[1],
                                                       (c.z - e[0].z) / (0.5 * e[2]))).length - 0.9))
        for li in f.loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co
            a = Vector(((p.x - m.x) / r, (p.y - m.y) / r, (p.z - m.z) / (0.5 * h)))
            g = p - Vector(mitte)
            normalen[li] = (a.normalized() * 0.65 + g.normalized() * 0.35).normalized()
    me.normals_split_custom_set([tuple(n) for n in normalen])
    return ob


# --- Baeume --------------------------------------------------------------------------

def fichte():
    """Fichte: kraeftiger Stamm, fuenf gezackte Astkraenze, schlanke Spitze."""
    rng = np.random.default_rng(21)
    b = Bau()
    stamm(b, [(0, 0, 0, 0.15), (0, 0, 0.22, 0.115), (0, 0, 0.75, 0.10)], 'rinde')
    for i, (zs, zr, r, z) in enumerate(((1.10, 0.46, 0.66, 7), (1.42, 0.82, 0.55, 7),
                                        (1.72, 1.16, 0.44, 6), (2.00, 1.48, 0.33, 6),
                                        (2.32, 1.78, 0.22, 5))):
        kranz(b, rng, zs, zr, r, z, i * 0.55, 'fichtenzweig')
    return b.objekt('tree')


def kiefer():
    """Kiefer: hoher, leicht gebogener rotbrauner Stamm, flache Nadelschirme an Aesten."""
    rng = np.random.default_rng(22)
    b, L = Bau(), []
    stamm(b, [(0, 0, 0, 0.13), (0.02, 0, 0.25, 0.10), (0.07, 0.02, 1.05, 0.08),
              (0.02, 0, 1.95, 0.05)], 'kiefernrinde')
    ast(b, (0.06, 0.02, 0.95), (0.38, 0.10, 1.28), 0.045, 0.025, 'kiefernrinde')
    ast(b, (0.05, 0.02, 1.15), (-0.32, -0.12, 1.50), 0.045, 0.025, 'kiefernrinde')
    for m, r, h in (((0.38, 0.06, 1.38), 0.40, 0.42), ((-0.34, -0.14, 1.58), 0.42, 0.42),
                    ((0.12, 0.26, 1.80), 0.42, 0.44), ((0.02, -0.06, 2.04), 0.46, 0.50)):
        ballen(b, rng, m, r, h, 'kiefernadeln', L)
    return weich(b.objekt('tree_pine'), 'kiefernadeln', L, (0.03, 0, 1.55))


def linde():
    """Linde: dicker Stamm mit Wurzelanlauf und Gabel, breite Krone aus sechs Laubballen."""
    rng = np.random.default_rng(23)
    b, L = Bau(), []
    stamm(b, [(0, 0, 0, 0.23), (0, 0, 0.18, 0.15), (0.03, 0, 0.95, 0.125)], 'rinde')
    ast(b, (0.03, 0, 0.88), (0.52, 0.05, 1.38), 0.085, 0.05, 'rinde')
    ast(b, (0.03, 0, 0.88), (-0.46, -0.14, 1.36), 0.085, 0.05, 'rinde')
    for m, r, h in (((0.62, 0.22, 1.56), 0.56, 0.86), ((-0.62, 0.16, 1.46), 0.56, 0.84),
                    ((0.30, -0.56, 1.38), 0.54, 0.80), ((-0.40, -0.48, 1.56), 0.50, 0.78),
                    ((-0.04, 0.60, 1.64), 0.56, 0.84), ((0.02, 0.0, 1.98), 0.80, 0.98)):
        ballen(b, rng, m, r, h, 'lindenlaub', L, seg=8 if r > 0.6 else 6)
    return weich(b.objekt('tree_leaf'), 'lindenlaub', L, (0, 0, 1.35))


def birke():
    """Birke: schlanker weisser Stamm, hohe, lockere Krone in hellem Gruen."""
    rng = np.random.default_rng(24)
    b, L = Bau(), []
    stamm(b, [(0, 0, 0, 0.13), (0.01, 0, 0.20, 0.095), (0.06, 0.02, 1.10, 0.075),
              (0.02, 0, 2.00, 0.045)], 'birkenrinde')
    ast(b, (0.05, 0.02, 0.92), (0.46, -0.10, 1.32), 0.045, 0.025, 'birkenrinde')
    for m, r, h in (((0.38, -0.10, 1.32), 0.42, 0.86), ((-0.36, 0.12, 1.26), 0.44, 0.90),
                    ((0.02, -0.28, 1.70), 0.46, 0.92), ((0.08, 0.26, 1.74), 0.48, 0.94),
                    ((0.02, 0.0, 2.18), 0.40, 0.86)):
        ballen(b, rng, m, r, h, 'birkenlaub', L)
    return weich(b.objekt('tree_birch'), 'birkenlaub', L, (0.05, 0, 1.55))


def _blatt(b, fuss, d, laenge, breit, fall, mat='bambusblatt'):
    """Schmales, haengendes Blatt aus zwei Dreiecken."""
    q = Vector((-d.y, d.x, 0))
    m = fuss + d * laenge * 0.4 + Vector((0, 0, 0.02 - fall * 0.25))
    sp = fuss + d * laenge - Vector((0, 0, fall))
    k = breit / kachel(mat)
    poly(b, [fuss, m + q * breit, sp], mat, (0, 0, 1), [(0.5, 0.0), (0.5 + k, 0.2), (0.5, 0.5)])
    poly(b, [fuss, sp, m - q * breit], mat, (0, 0, 1), [(0.5, 0.0), (0.5, 0.5), (0.5 - k, 0.2)])


def goldbambus():
    """Goldrohrbambus: fuenf gelbe Rohre, die sich oben leicht nach aussen neigen, mit
    Laubbuescheln an den Knoten ueber die obere Haelfte statt eines Schopfs an der Spitze."""
    rng = np.random.default_rng(25)
    b = Bau()
    for k, (h, w_grad, r0) in enumerate(((2.02, 75, 0.05), (1.82, 200, 0.13), (1.66, 325, 0.13),
                                         (1.46, 20, 0.16), (1.24, 140, 0.16))):
        w = math.radians(w_grad)
        aus = Vector((math.cos(w), math.sin(w), 0))
        fuss = aus * r0
        neig = rng.uniform(0.10, 0.17)
        # Achse: unten gerade, oben im Bogen nach aussen
        achse = lambda t: fuss + aus * (neig * h * t * t) + Vector((0, 0, h * t))
        ast(b, achse(0.0), achse(0.55), 0.040, 0.034, 'goldrohr')
        ast(b, achse(0.55), achse(1.0), 0.034, 0.016, 'goldrohr')
        a = rng.uniform(0, 2 * math.pi)
        for t, n_bl, lang in ((0.46, 2, 0.30), (0.62, 3, 0.36), (0.80, 3, 0.36), (0.985, 4, 0.32)):
            a += 2.4                                   # Bueschel stehen reihum
            for i in range(n_bl):
                aa = a + (2 * math.pi * i / n_bl if t > 0.9 else (i - (n_bl - 1) / 2) * 0.95)
                d = Vector((math.cos(aa), math.sin(aa), 0))
                _blatt(b, achse(t), d, lang * rng.uniform(0.85, 1.12), 0.062, rng.uniform(0.10, 0.24))
    return b.objekt('tree_bamboo_gold', schweissen=False)


def _faecher(b, mitte, d, hoch, r, zacken, winkel=1.9):
    """Faecherblatt um mitte: Blattebene aus d (vom Stiel weg) und der Querrichtung, die
    Zacken haengen aussen etwas. hoch = Neigung der Ebene."""
    q = Vector((-d.y, d.x, 0))
    vor = (d * math.cos(hoch) + Vector((0, 0, math.sin(hoch)))).normalized()
    auf = q.cross(vor)
    if auf.z < 0:
        auf = -auf
    n = 2 * zacken
    P = []
    for j in range(n + 1):
        w = winkel * (2 * j / n - 1)
        rr = r * (1.0 if j % 2 else 0.62) * (0.80 + 0.20 * math.cos(w * 0.7))
        falte = 0.035 if j % 2 else -0.02
        P.append(mitte + (vor * math.cos(w) + q * math.sin(w)) * rr
                 + auf * (falte - 0.16 * r * abs(math.sin(w))) - Vector((0, 0, 0.16 * r if j % 2 else 0.05 * r)))
    for j in range(n):
        u0, u1 = j / 6.0, (j + 1) / 6.0
        va, vc = (0.98, 0.62) if j % 2 else (0.62, 0.98)
        poly(b, [mitte, P[j], P[j + 1]], 'faecherblatt', auf, [((u0 + u1) / 2, 0.02), (u0, va), (u1, vc)])


def faecherpalme():
    """Faecherpalme: gerader, kraeftiger Stamm, darunter ein Kragen aus trockenen Blaettern,
    oben eine runde Krone aus gefaltelten Faecherblaettern an Stielen."""
    rng = np.random.default_rng(26)
    b = Bau()
    stamm(b, [(0, 0, 0, 0.19), (0, 0, 0.20, 0.13), (0.03, 0.01, 1.05, 0.115), (0.04, 0.01, 1.92, 0.13)],
          'palmstamm')
    kopf = Vector((0.04, 0.01, 1.92))
    # Kragen aus trockenen Blaettern: zwei gezackte Kegel uebereinander
    kranz(b, rng, 1.96, 1.38, 0.31, 6, 0.2, 'trockenblatt', (kopf.x, kopf.y), haengen=0.12)
    # Drei Lagen: unten haengend, in der Mitte flach, oben steil; zusammen eine runde Krone
    for lage, (n_bl, steig, stiel, r) in enumerate(((6, -0.42, 0.24, 0.62), (5, 0.28, 0.24, 0.62),
                                                    (4, 0.95, 0.20, 0.54))):
        for i in range(n_bl):
            a = 2 * math.pi * (i + 0.5 * lage) / n_bl + rng.uniform(-0.15, 0.15)
            d = Vector((math.cos(a), math.sin(a), 0))
            s = steig + rng.uniform(-0.12, 0.12)
            l = stiel * rng.uniform(0.85, 1.15)
            m = kopf + Vector((0, 0, 0.04 + 0.05 * lage)) + d * l * math.cos(s) + Vector((0, 0, l * math.sin(s)))
            q = Vector((-d.y, d.x, 0)) * 0.02
            poly(b, [kopf - q, kopf + q, m + q, m - q], 'faecherblatt', (0, 0, 1),
                 [(0.0, 0.3), (0.08, 0.3), (0.08, 0.6), (0.0, 0.6)])
            _faecher(b, m, d, s, r * rng.uniform(0.92, 1.08), 4, 1.25)
    return b.objekt('tree_palm_fan', schweissen=False)


def _adlerfarn(name, wedel, stiel, blatt, breite, paare, saat):
    """Adlerfarn: einzelne Wedel auf hohen Stielen, die Blattflaeche liegt als breites Dreieck
    fast waagerecht darueber (der andere Farn ist ein Trichter aus Boegen vom Boden weg)."""
    rng = np.random.default_rng(saat)
    b = Bau()
    oben = Vector((0, 0, 1))
    a0 = rng.uniform(0, 2 * math.pi)
    for i in range(wedel):
        a = a0 + 2 * math.pi * i / wedel + rng.uniform(-0.22, 0.22)
        d = Vector((math.cos(a), math.sin(a), 0))
        q = Vector((-d.y, d.x, 0))
        g = rng.uniform(0.86, 1.10) * (0.80 if i % 2 else 1.0)
        fuss = d * 0.06
        knick = fuss + d * stiel * 0.30 * g + oben * stiel * (1.18 if i % 2 else 1.0) * g
        lang = blatt * g
        achse = lambda t: knick + d * lang * t + oben * lang * (0.26 * t - 0.52 * t * t)
        for quer, w in ((q, 0.014), (d, 0.014)):       # Stiel als Kreuz aus zwei Streifen
            poly(b, [fuss - quer * w, fuss + quer * w, knick + quer * w * 0.7, knick - quer * w * 0.7],
                 'adlerfarn', None, [(0.46, 0.0), (0.54, 0.0), (0.54, 0.4), (0.46, 0.4)])
        for k in range(paare):
            t = 0.02 + 0.84 * k / paare
            w = breite * g * (1 - t) ** 0.9 * rng.uniform(0.93, 1.07)
            tief = lang * 0.84 / paare * 0.62               # halbe Breite der Fieder
            p = achse(t)
            for s in (-1, 1):
                r_ = (q * s + d * 0.42).normalized()
                sp = p + r_ * w - oben * w * 0.26
                m = p + r_ * w * 0.42 + oben * 0.01
                vorn, hinten = m + d * tief, m - d * tief
                poly(b, [p, hinten, sp], 'adlerfarn', oben, [(0.5, 0.0), (0.12, 0.42), (0.5, 1.0)])
                poly(b, [p, sp, vorn], 'adlerfarn', oben, [(0.5, 0.0), (0.5, 1.0), (0.88, 0.42)])
        p, sp = achse(0.84), achse(1.06)
        poly(b, [p - q * 0.035, p + q * 0.035, sp], 'adlerfarn', oben, [(0.3, 0.5), (0.7, 0.5), (0.5, 1.0)])
    return b.objekt(name, schweissen=False)


def adlerfarn():
    objs = []
    for nr, (wedel, stiel, blatt, breite, paare) in enumerate(((5, 0.40, 0.58, 0.34, 5),
                                                              (6, 0.52, 0.76, 0.42, 6))):
        ob = _adlerfarn('bracken_%d' % (nr + 1), wedel, stiel, blatt, breite, paare, 90 + nr)
        ob.location = (2.0 * (nr - 0.5), 0, 0)
        objs.append(ob)
    return objs


auftrag_neu('fichte', 'trees/tree.glb', fichte)
auftrag_neu('kiefer', 'trees/tree_pine.glb', kiefer)
auftrag_neu('linde', 'trees/tree_leaf.glb', linde)
auftrag_neu('birke', 'trees/tree_birch.glb', birke)
auftrag_neu('goldbambus', 'trees/tree_bamboo_gold.glb', goldbambus)
auftrag_neu('faecherpalme', 'trees/tree_palm_fan.glb', faecherpalme)
auftrag_neu('adlerfarn', 'decor/ferns_bracken.glb', adlerfarn)
