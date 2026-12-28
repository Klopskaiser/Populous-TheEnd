"""Nadel- und Laubbaeume (Nutzervorgabe 2026-12-28), je zwei Variationen desselben Baumtyps.
Sie ersetzen Tanne und Laubbaum aus dem Kern. Welche Variation ein Baum zeigt, entscheidet
im Spiel seine Kachel (Balance.TREE_TYPE_PARAMS.variants, TreeResource._create_visuals).

  fichte -> trees/tree.glb       kiefer -> trees/tree_pine.glb    (Typ Nadelbaum, STANDARD)
  linde  -> trees/tree_leaf.glb  birke  -> trees/tree_birch.glb   (Typ Laubbaum, LEAF; das
                                 Spiel staucht ihn in der Breite auf 75 %)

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


auftrag_neu('fichte', 'trees/tree.glb', fichte)
auftrag_neu('kiefer', 'trees/tree_pine.glb', kiefer)
auftrag_neu('linde', 'trees/tree_leaf.glb', linde)
auftrag_neu('birke', 'trees/tree_birch.glb', birke)
