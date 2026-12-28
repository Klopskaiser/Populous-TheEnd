"""Feuertempel (firewarrior_camp): bildet Braves zu Feuerkriegern aus.

Footprint 8 x 8 m (Balance.FIREWARRIOR_CAMP_FOOTPRINT), Eingang nach -Y (Spiel: +Z).
Das groesste Ausbildungsgebaeude, seit 2026-12-28 aus Holz statt Feldstein (Nutzervorgabe:
weniger Stein, mehr Holz; die Steinfassung steht im Git): achteckiger Bohlenbau mit dunklen
Eckpfosten und Balkenkreuzen auf niedrigem Steinsockel, gestuftes Strohdach (unteres Ringdach,
Trommel mit 16 Fenstern, oberes Zeltdach), auf der Dachspitze eine grosse eiserne Feuerschale
mit einer einzelnen grossen Flamme: das Stammeszeichen als Bauteil, dieselbe Schale wie auf den
vier Feuerpfeilern. Vorn ein Torhaus als Balkenrahmen mit gekreuzten Windbrettern und dunklem
Tor (keine Glut darin). Von den schraegen Seiten laufen vier niedrige Blockwaende zu den
Feuerpfeilern (Holz auf Steinfuss) an den Ecken des Footprints; zwischen den beiden vorderen
liegt der Vorhof mit einem Bohlenweg.

Aus dem Gebaeudeskript (scripts/buildings/firewarrior_camp.gd, training_building.gd,
building.gd): keine festen Punkte am Modell. Einheiten erscheinen und verschwinden in
der Zelle vor der Mitte der Eingangsseite (ausserhalb des Footprints), die
Warteschlange laeuft aussen um den Footprint, der Klickkoerper ist ein Kasten
8 x 2,5 x 8, die Infoleiste sitzt auf 4,4 m (das Dach endet darunter, nur Schale und
Flamme der Spitze ragen bis 5,58 m).

Farbmarker: Rundschild stamm_feuerschale am Torgiebel, hinten und an beiden Seiten
(die Feuerpfeiler bleiben ohne Schild); stamm_dach (dunkle Strohkappe mit Bogenlinie)
unter der Feuerschale, am First des Torhauses und rundum am Fuss der Trommel. Kein Flag.
"""
from gebaeude_bauen import *

CY = 0.45                      # Mitte des Achtecks: nach hinten gerueckt, vorn bleibt der Vorhof
A0 = math.pi / 8               # erste Ecke: flache Seiten zeigen nach vorn, hinten, links, rechts
R_WAND = 3.00                  # Eckradius der Bohlenwand
AP = R_WAND * math.cos(A0)     # Abstand der flachen Wandseiten von der Mitte
R_TROMMEL = 1.85               # Fenstertrommel zwischen den beiden Daechern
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
# Dunkle Bohlen der Waende und des Torhauses, Blockwand aus drei liegenden Balken (eine Kachel
# = eine Wandhoehe) und der Bohlenweg vor dem Tor
textur_neu('feuertempel_bohlen', lambda rng: tex_bretter(rng, 5, (118, 76, 47)), kachel_m=1.3)
# Rahmenholz: dunkel wie angekohlt, damit Pfosten und Kreuze vor den Bohlen stehen; der Weg
# ist hell und verwittert, sonst verschwimmt er mit dem Torhaus
textur_neu('feuertempel_rahmen', lambda rng: tex_bretter(rng, 1, (62, 45, 34), fugen=False), kachel_m=0.6)
textur_neu('feuertempel_weg', lambda rng: tex_bretter(rng, 5, (142, 116, 86)), kachel_m=1.2)
SOCKEL = 0.30
BLOCK_H = 0.62


def tex_blockwand(rng):
    """Drei liegende Kantbalken uebereinander: Maserung waagerecht, dunkle Lagerfugen."""
    n = 3
    k = np.floor(YY * n).astype(int) % n
    fu = YY * n - np.floor(YY * n)
    col = farbe(104, 72, 46) * (0.84 + 0.30 * rng.random((n, 1)))[k]
    col *= (1 + 0.13 * rausch(rng, 4, 70) + 0.05 * rausch(rng, 12, 150))[..., None]
    rand = np.minimum(fu, 1 - fu)
    col *= (0.66 + 0.34 * glatt(0.0, 0.20, rand))[..., None]
    return mische(col, farbe(28, 20, 14), glatt(0.06, 0.02, rand))


textur_neu('feuertempel_blockwand', tex_blockwand, kachel_m=1.0)


def tex_fenster(rng):
    """Fensterband der Trommel: je Kachel ein Fenster zwischen dunklen Pfosten, warmes
    Bernsteinglas mit Kreuzsprosse, darunter eine Bruestung aus Bohlen. Nur gemalt, leuchtet
    nicht von selbst."""
    v = 1 - YY
    holz = tex_bretter(rng, 1, (62, 45, 34), fugen=False)
    col = tex_bretter(rng, 4, (118, 76, 47))
    d = np.minimum(XX, 1 - XX)
    # Glas: in der Mitte heller, einzelne Scheiben leicht verschieden
    m = np.clip(1 - np.hypot((XX - 0.5) / 0.55, (v - 0.52) / 0.55), 0, 1)
    glas = mische(np.ones((N, N, 3)) * farbe(168, 92, 30), farbe(255, 206, 112), m ** 0.7)
    scheibe_nr = (XX > 0.5).astype(int) + 2 * (v > 0.58).astype(int)
    glas *= (0.90 + 0.18 * rng.random((4, 1)))[scheibe_nr]
    glas *= (1 + 0.05 * fbm(rng, 6, 3))[..., None]
    offen = (d > 0.17) & (v > 0.28) & (v < 0.88)
    rahmen = (d > 0.12) & (v > 0.22) & (v < 0.93) & ~offen
    sprosse = offen & ((np.abs(XX - 0.5) < 0.026) | (np.abs(v - 0.58) < 0.026))
    col = np.where(offen[..., None], glas, col)
    dunkel = (d < 0.085) | (v < 0.06) | (v > 0.95) | rahmen | sprosse
    return np.where(dunkel[..., None], holz, col)


# eine halbe Achteckseite = eine Kachel, Pfosten an Ecken und Mitten
textur_neu('feuertempel_fenster', tex_fenster, kachel_m=SEITE_TROMMEL / 2)


def achteck(r):
    """Geschlossener Pfad um die Mitte des Tempels, gegen den Uhrzeigersinn."""
    return [(r * math.cos(A0 + k * math.pi / 4), CY + r * math.sin(A0 + k * math.pi / 4))
            for k in range(9)]


def tex_flamme(rng):
    """Flamme ueber die ganze Hoehe (v = 0 Fuss, 1 Spitze): hellgelb, orange, rote Spitzen."""
    v = 1 - YY + 0.05 * rausch(rng, 5, 2)
    col = mische(np.ones((N, N, 3)) * farbe(255, 214, 96), farbe(250, 142, 30), glatt(0.05, 0.38, v))
    col = mische(col, farbe(206, 58, 16), glatt(0.38, 0.88, v))
    return col * (1 + 0.05 * rausch(rng, 12, 4))[..., None]


textur_neu('feuertempel_flamme', tex_flamme, kachel_m=1.0, leucht=0.7)


FLAMME = ((0.0, 0.70), (0.09, 0.93), (0.20, 1.0), (0.34, 0.78), (0.50, 0.50), (0.67, 0.29), (0.84, 0.13))


def flamme(b, z, r, h, seg, profil=FLAMME):
    """Eine einzelne Flamme (Tropfen): unten bauchig, oben in einer S-Form ausgezogen. Drei
    flache Grate winden sich nach oben, damit sie von allen Seiten lebendig aussieht."""
    def achse(t):                              # Mittellinie: erst nach links, die Spitze nach rechts
        return h * (0.13 * t * t - 0.16 * math.sin(math.pi * t) * t), h * 0.07 * math.sin(2 * math.pi * t) * t
    ringe = []
    for t, f in profil:
        mx, my = achse(t)
        dreh_w = 1.5 * t
        ringe.append((t, [(mx + r * f * (1 + 0.22 * math.cos(3 * w)) * math.cos(w + dreh_w),
                           my + r * f * (1 + 0.22 * math.cos(3 * w)) * math.sin(w + dreh_w), z + h * t)
                          for w in (2 * math.pi * k / seg for k in range(seg))]))
    vv = lambda t: 0.04 + 0.92 * t
    for (ta, ra), (tb, rb) in zip(ringe, ringe[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            u0, u1 = k / seg, (k + 1) / seg
            b.flaeche([ra[k], ra[j], rb[j]], [(u0, vv(ta)), (u1, vv(ta)), (u1, vv(tb))], 'feuertempel_flamme')
            b.flaeche([ra[k], rb[j], rb[k]], [(u0, vv(ta)), (u1, vv(tb)), (u0, vv(tb))], 'feuertempel_flamme')
    ta, ra = ringe[-1]
    for k in range(seg):
        b.flaeche([ra[k], ra[(k + 1) % seg], (*achse(1.0), z + h)],
                  [(k / seg, vv(ta)), ((k + 1) / seg, vv(ta)), ((k + 0.5) / seg, vv(1.0))], 'feuertempel_flamme')


def leiste(b, a, c, breit, dick, n, mat='feuertempel_rahmen', enden=False):
    """Brett von a nach c flach auf einer Wand mit der Normalen n: Vorderseite, beide Kanten,
    mit enden=True auch Stirnen und Rueckseite. a und c liegen auf der Wandflaeche."""
    a, c, n = Vector(a), Vector(c), Vector(n).normalized()
    d = (c - a).normalized()
    q = n.cross(d) * (breit / 2)
    v = n * dick
    l, t = (c - a).length, kachel(mat)
    streifen = lambda p0, p1, w, r: poly(b, [p0, p0 + (c - a), p1 + (c - a), p1], mat, r,
                                         uvs=[(0, 0), (0, l / t), (w / t, l / t), (w / t, 0)])
    streifen(a - q + v, a + q + v, breit, n)
    streifen(a + q, a + q + v, dick, q)
    streifen(a - q, a - q + v, dick, -q)
    if enden:
        streifen(a - q, a + q, breit, -n)
        for m, r in ((a, -d), (c, d)):
            poly(b, [m - q, m + q, m + q + v, m - q + v], mat, r)


def eckpfosten(b, vor, ecke, nach, breit, dick, z0, z1, mat='feuertempel_rahmen'):
    """Pfosten aussen um eine Wandecke gelegt (8 Dreiecke): vor -> ecke -> nach laeuft wie der
    Wandpfad. Innen bleibt alles frei, dort stehen die Balken des Skeletts."""
    v, e, n = (Vector((p[0], p[1])) for p in (vor, ecke, nach))
    d1, d2 = (e - v).normalized(), (n - e).normalized()
    n1, n2 = Vector((d1.y, -d1.x)), Vector((d2.y, -d2.x))
    kante = e + (n1 + n2) * (dick / (1 + n1.dot(n2)))
    pfad = [e - d1 * breit, e - d1 * breit + n1 * dick, kante, e + d2 * breit + n2 * dick, e + d2 * breit]
    wand(b, [tuple(p) for p in pfad], z0, z1, mat)


def blockwand(b, p0, p1, dicke, h):
    """Niedrige Wand aus drei liegenden Balken von p0 nach p1: zwei Seiten und die Krone."""
    (x0, y0), (x1, y1) = p0, p1
    l = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / l * dicke / 2, (x1 - x0) / l * dicke / 2
    for s in (1, -1):
        poly(b, [(x0 + s * nx, y0 + s * ny, 0.0), (x1 + s * nx, y1 + s * ny, 0.0),
                 (x1 + s * nx, y1 + s * ny, h), (x0 + s * nx, y0 + s * ny, h)], 'feuertempel_blockwand',
             (s * nx, s * ny, 0), uvs=[(0, 0), (l, 0), (l, 1), (0, 1)])
    poly(b, [(x0 + nx, y0 + ny, h), (x1 + nx, y1 + ny, h), (x1 - nx, y1 - ny, h), (x0 - nx, y0 - ny, h)],
         'feuertempel_blockwand', (0, 0, 1), uvs=[(0, 0.33), (l, 0.33), (l, 0.0), (0, 0.0)])


def feuerpfeiler(b, x, y):
    """Dicker Holzpfosten auf einem Steinfuss, Eisenmanschette, Schale, Kohlebett und Flamme."""
    with trafo(b, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.atan2(y, x), 4, 'Z')):
        vier = dict(seg=4, a0=math.pi / 4, a1=math.pi / 4 + 2 * math.pi)
        dreh(b, [(0.44, 0.0), (0.38, 0.24)], 'stein', deckel='oben', **vier)
        dreh(b, [(0.31, 0.24), (0.25, 1.02)], 'feuertempel_rahmen', **vier)
        dreh(b, [(0.29, 1.02), (0.29, 1.15)], 'eisen', deckel='beide', **vier)
        dreh(b, [(0.13, 1.15), (0.36, 1.42)], 'eisen', seg=6)
        # Kohlebett buendig am Schalenrand: sonst sieht man innen durch die Rueckseite
        dreh(b, [(0.36, 1.42)], 'dunkel', seg=6, deckel='oben')
        flamme(b, 1.41, 0.18, 0.56, 6, FLAMME[::2])


def _profil_z(profil, r):
    """Hoehe eines Dachprofils [(r, z), ...] (Eckradius) bei r, aussen weitergefuehrt."""
    pts = sorted(profil)
    for (ra, za), (rb, zb) in zip(pts, pts[1:]):
        if r <= rb or (rb, zb) == pts[-1]:
            return za + (zb - za) * (r - ra) / (rb - ra)


RINGDACH = [(1.72, 2.90), (2.62, 2.25), (3.30, 1.90)]
ZELTDACH = [(0.40, 4.36), (2.06, 3.50)]


def skelett(YG, GW, GH, neig):
    """Innenskelett: Achteck-Pfostenkranz knapp in der Bohlenwand (Schwelle, Riegel, Rahm;
    vorn offen, dort steht das Torhaus), Sparren des Ringdachs auf den Graten bis unter die
    Trommel, vier Innenpfosten, Trommelpfosten mit Kopfring, Rippen des Zeltdachs zur Spitze
    unter der Feuerschale. Torhaus: zwei Pfosten, Sturz, Giebelsparren und First bis zu
    einem Wechsel unter der Trommel. Feuerpfeiler, Blockwaende und Bohlenweg ohne Balken.
    Kein Fussring rundum: so fallen in Stufe 3 auch einige Sparrenspitzen (Stuempfe)."""
    sk = Skelett()
    E, AB = 0.15, 0.20                       # Abstand innen zur Wand, unter dem Dach
    rw = (AP - E) / math.cos(A0)             # Eckradius des Pfostenkranzes
    rt = (R_TROMMEL * math.cos(A0) - 0.20) / math.cos(A0)   # weiter innen: Ringdachkante
    Z_S, Z_M, Z_R = 0.08, 1.0, 1.85          # Wand endet bei 2,0
    Z_FUSS, Z_KOPF = 2.70, 3.45              # Trommel 2,74 .. 3,58
    winkel = [A0 + k * math.pi / 4 for k in range(8)]
    p = lambda r, w, z: (r * math.cos(w), CY + r * math.sin(w), z)
    dach = lambda r: _profil_z(RINGDACH, r) - AB

    # Ecken des Kranzes; die beiden vorderen sitzen etwas zur Seite, neben den Torhauswaenden
    ecken = [p(rw, w, 0.0)[:2] for w in winkel]
    for k, k_nach in ((5, 4), (6, 7)):
        (xa, ya), (xb, yb) = ecken[k], ecken[k_nach]
        l = math.hypot(xb - xa, yb - ya)
        ecken[k] = (xa + (xb - xa) * 0.15 / l, ya + (yb - ya) * 0.15 / l)
    reihe = [6, 7, 0, 1, 2, 3, 4, 5]          # rundum, vorn (5 -> 6) offen
    for x, y in ecken:
        sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    for z in (Z_S, Z_M, Z_R):
        sk.kette([(ecken[k][0], ecken[k][1], z) for k in reihe])

    # Ringdach: Sparren auf den Graten in drei Stuecken vom Rahm bis unter die Trommel
    for k, w in enumerate(winkel):
        x, y = ecken[k]
        sk.kette([(x, y, Z_R), p(2.55, w, dach(2.55)), p(2.10, w, dach(2.10)), p(rt, w, Z_FUSS)])
    # Innenpfosten unter der Trommel (an den vier seitlichen Ecken)
    for k in (0, 3, 4, 7):
        sk.balken_neu(p(rt, winkel[k], 0.0), p(rt, winkel[k], Z_FUSS))
    # Trommel und Zeltdach
    for w in winkel:
        sk.balken_neu(p(rt, w, Z_FUSS), p(rt, w, Z_KOPF))
        sk.kette([p(rt, w, Z_KOPF), p(1.0, w, _profil_z(ZELTDACH, 1.0) - AB), (0.0, CY, 4.02)])
    sk.kette([p(rt, w, Z_KOPF) for w in winkel + winkel[:1]])

    # Torhaus: Giebelgeruest, der First laeuft zum Wechsel unter der Trommel
    tx, ty, zt = GW - E, YG + E, GH - E
    dz = lambda x: GH + (GW - abs(x)) * neig + 0.06 - AB
    for sx in (-1, 1):
        sk.kette([(sx * tx, ty, 0.0), (sx * tx, ty, Z_M), (sx * tx, ty, zt)])
        sk.kette([(sx * tx, ty, zt), (sx * 0.45, ty, dz(0.45)), (0.0, ty, dz(0.0))])
    sk.balken_neu((-tx, ty, zt), (tx, ty, zt))
    # Wechsel zwischen den vorderen Gratsparren, hinter dem Ende des Torhausdachs und
    # unter der Unterkante der Trommel (2,74)
    yw = CY - R_TROMMEL * math.cos(A0) + 0.15
    a, c = p(2.10, winkel[6], dach(2.10)), p(rt, winkel[6], Z_FUSS)
    f = (yw - a[1]) / (c[1] - a[1])
    xw, zw = a[0] + (c[0] - a[0]) * f, a[2] + (c[2] - a[2]) * f
    sk.balken_neu((-xw, yw, zw), (xw, yw, zw))
    sk.balken_neu((0.0, ty, dz(0.0)), (0.0, yw, zw))
    SKELETTE['firewarrior_camp'] = sk


def feuertempel():
    b = Bau()
    mitte = Matrix.Translation((0, CY, 0))
    voll = dict(a0=A0, a1=A0 + 2 * math.pi)

    # --- Achteckiger Bohlenbau auf niedrigem Steinsockel ------------------------------
    with trafo(b, mitte):
        dreh(b, [(R_WAND + 0.16, 0.0), (R_WAND + 0.11, SOCKEL), (R_WAND, SOCKEL)], 'stein', seg=8, **voll)
    ring = achteck(R_WAND)
    wand(b, ring, SOCKEL, 2.0, 'feuertempel_bohlen')
    for k in range(8):
        eckpfosten(b, ring[(k - 1) % 8], ring[k], ring[k + 1], 0.17, 0.10, SOCKEL, 1.99)
    # Rahmholz unter der Traufe; die vordere Seite steckt im Torhaus
    r_rahm = R_WAND + 0.06 / math.cos(A0)
    aussen = achteck(r_rahm)
    for k in range(8):
        if k == 5:
            continue
        wand(b, aussen[k:k + 2], 1.72, 1.99, 'feuertempel_rahmen')
        poly(b, [(*p, 1.72) for p in (aussen[k], aussen[k + 1], ring[k + 1], ring[k])], 'feuertempel_rahmen', (0, 0, -1))
    # Andreaskreuze auf den vier schraegen Seiten, ein Riegel auf den drei geraden
    for k in range(8):
        (xa, ya), (xb, yb) = ring[k], ring[k + 1]
        q = lambda f, z, o: (xa + (xb - xa) * f + nx * o, ya + (yb - ya) * f + ny * o, z)
        l = math.hypot(xb - xa, yb - ya)
        nx, ny = (yb - ya) / l, -(xb - xa) / l
        if k in (0, 2, 4, 6):
            leiste(b, q(0.07, 0.36, 0.0), q(0.93, 1.72, 0.0), 0.15, 0.06, (nx, ny, 0))
            leiste(b, q(0.07, 1.72, 0.0), q(0.93, 0.36, 0.0), 0.15, 0.075, (nx, ny, 0))
        elif k != 5:
            leiste(b, q(0.06, 0.95, 0.0), q(0.94, 0.95, 0.0), 0.15, 0.06, (nx, ny, 0))

    # --- Gestuftes Dach: Ringdach, Fenstertrommel, Zeltdach mit Anstrich -----------
    # Das Ringdach laeuft oben in die Trommel hinein und die Trommel unter das Zeltdach:
    # sonst bleibt ein Schlitz, durch den die Kamera ins hohle Innere sieht.
    # Das oberste Stueck des Ringdachs ist stamm_dach: die dunkle Kappe steckt fast ganz in
    # der Trommel, die Bogenlinie laeuft knapp davor einmal um den Bau (Farbe von allen Seiten).
    dach_rund(b, RINGDACH, seg=8, spitze_m=0.4,
              mitte=(0, CY), a0=A0)
    wand(b, achteck(R_TROMMEL), 2.74, 3.58, 'feuertempel_fenster', v_fit=True)
    dach_rund(b, ZELTDACH, seg=8, spitze_m=0.5, mitte=(0, CY), a0=A0)

    # --- Grosse Feuerschale auf der Dachspitze --------------------------------------
    # Dieselbe Schale wie auf den Pfeilern, das Dach zeigt so das Stammeszeichen. Achteckig
    # und gedreht wie das Dach: die Schale schliesst das Loch im Zeltdach (r 0,40) ohne Keile.
    with trafo(b, mitte):
        dreh(b, [(0.28, 4.18), (0.58, 4.52)], 'eisen', seg=8, **voll)
        dreh(b, [(0.58, 4.52)], 'dunkel', seg=8, deckel='oben', **voll)
        flamme(b, 4.50, 0.34, 1.08, 9)       # eine grosse Flamme (Nutzer 2026-12-28)
    # Arbeitseffekt: das Tempelfeuer lodert auf, Funken steigen aus der grossen Schale
    effekt('firewarrior_camp', 'flamme', (0, CY, 4.62), staerke=2.0)
    effekt('firewarrior_camp', 'funken', (0, CY, 4.95), staerke=1.6)

    # --- Torhaus vorn: Balkenrahmen mit Bohlen, Tor mit Kopfbuegen --------------------
    YK = CY - AP                    # Wandlinie des Achtecks vorn
    YG = YK - 0.55                  # Front des Torhauses
    GW, GH, GF = 1.08, 2.20, 2.76   # halbe Breite, Traufhoehe, Giebelspitze
    TOR, TIEF = 0.68, 0.36
    YH = CY - 1.9                   # die Seitenwaende enden hinten im Achteck
    oeffnung = [(-TOR, 1.18), (-0.34, 1.66), (0.34, 1.66), (TOR, 1.18)]
    front = ([(-GW, 0.0), (-TOR, 0.0)] + oeffnung
             + [(TOR, 0.0), (GW, 0.0), (GW, GH), (0.0, GF), (-GW, GH)])
    poly(b, [(x, YG, z) for x, z in front], 'feuertempel_bohlen', (0, -1, 0))
    for sx in (-1, 1):
        poly(b, [(sx * GW, YG, 0.0), (sx * GW, YH, 0.0), (sx * GW, YH, GH), (sx * GW, YG, GH)],
             'feuertempel_bohlen', (sx, 0, 0))
    eckpfosten(b, (-GW, YH), (-GW, YG), (GW, YG), 0.24, 0.09, 0.0, GH)
    eckpfosten(b, (-GW, YG), (GW, YG), (GW, YH), 0.24, 0.09, 0.0, GH)
    # Sturz ueber die ganze Breite, zwei Kopfbuege bilden die schraegen Torecken
    quader(b, (0, YG - 0.055, 1.77), (2 * GW + 0.36, 0.15, 0.20), 'feuertempel_rahmen')
    for sx in (-1, 1):
        leiste(b, (sx * (TOR + 0.05), YG, 1.12), (sx * 0.30, YG, 1.74), 0.15, 0.06, (0, -1, 0))
    tor_pfad = [(-TOR, 0.0)] + oeffnung + [(TOR, 0.0)]
    for (xa, za), (xb, zb) in zip(tor_pfad, tor_pfad[1:]):
        poly(b, [(xa, YG, za), (xb, YG, zb), (xb, YG + TIEF, zb), (xa, YG + TIEF, za)], 'dunkel')
    poly(b, [(x, YG + TIEF, z) for x, z in tor_pfad], 'dunkel', (0, -1, 0))
    poly(b, [(-TOR, YG, 0.012), (TOR, YG, 0.012), (TOR, YG + TIEF, 0.012), (-TOR, YG + TIEF, 0.012)],
         'dunkel', (0, 0, 1))
    # Satteldach des Torhauses, laeuft hinten in die Trommel
    neig = (GF - GH) / GW
    dach_first(b, [(0.0, GF + 0.06), (GW + 0.18, GF + 0.06 - (GW + 0.18) * neig)],
               YG - 0.18, CY - R_TROMMEL * math.cos(A0) + 0.05, first_m=0.45)
    # Windbretter vor dem Giebel, ueber dem First gekreuzt
    for sx, y in ((-1, YG - 0.15), (1, YG - 0.205)):
        z_dach = lambda x: GF + 0.02 - x * neig
        leiste(b, (sx * (GW + 0.24), y, z_dach(GW + 0.24)), (-sx * 0.42, y, z_dach(-0.42)), 0.19, 0.055,
               (0, -1, 0), enden=True)
    # Aufgeschlagene Torfluegel, 9 cm dick: je eine Haelfte der Oeffnung, innen zwei Querleisten
    fluegel = [(0.0, 0.0), (TOR, 0.0), (TOR, 1.66), (TOR - 0.34, 1.66), (0.0, 1.18)]
    for sx in (-1, 1):
        u, n = Vector((sx * 0.59, -0.81, 0)).normalized(), Vector((sx * 0.81, 0.59, 0)).normalized()
        o = Vector((sx * (TOR + 0.03), YG - 0.11, 0))
        q = lambda s, z, d=0.0: o + u * s + n * d + Vector((0, 0, z))
        poly(b, [q(s, z) for s, z in fluegel], 'bretter', -n)
        poly(b, [q(s, z, 0.09) for s, z in fluegel], 'bretter', n)
        m = (0.36, 0.8)
        for (sa, za), (sb, zb) in zip(fluegel, fluegel[1:] + fluegel[:1]):
            if za == zb == 0.0:
                continue                 # Unterkante steht auf dem Boden
            aus = u * ((sa + sb) / 2 - m[0]) + Vector((0, 0, (za + zb) / 2 - m[1]))
            if sa == sb:
                aus = u * (sa - m[0])
            poly(b, [q(sa, za), q(sb, zb), q(sb, zb, 0.09), q(sa, za, 0.09)], 'feuertempel_rahmen', aus)
        for z in (0.32, 1.02):
            leiste(b, q(0.02, z), q(TOR - 0.02, z), 0.12, 0.03, -n)

    # --- Stammeszeichen: am Torgiebel, hinten und an beiden Seiten -------------------
    scheibe(b, (0, YG - 0.14, 2.14), 0.34, 'stamm_feuerschale', (0, -1, 0), seg=10, uv_rund=True)
    scheibe(b, (0, CY + AP + 0.085, 0.92), 0.45, 'stamm_feuerschale', (0, 1, 0), seg=10, uv_rund=True)
    for sx in (-1, 1):
        scheibe(b, (sx * (AP + 0.085), CY, 0.92), 0.45, 'stamm_feuerschale', (sx, 0, 0), seg=10,
                uv_rund=True)

    # --- Vier niedrige Blockwaende zu den Feuerpfeilern an den Ecken ---------------------
    d = (AP - 0.13) * math.sqrt(0.5)       # Mauerfuss knapp in der schraegen Wand
    for sx in (-1, 1):
        for sy in (-1, 1):
            blockwand(b, (sx * ECKE, sy * ECKE), (sx * d, CY + sy * d), 0.26, BLOCK_H)
            feuerpfeiler(b, sx * ECKE, sy * ECKE)
            effekt('firewarrior_camp', 'flamme', (sx * ECKE, sy * ECKE, 1.50), staerke=1.0)

    # --- Vorhof: Bohlenweg vom Tor bis an die Grenze, die Bohlen liegen quer ----------
    weg_pts = [(-1.0, YG, 0.015), (1.0, YG, 0.015), (1.7, -3.95, 0.015), (-1.7, -3.95, 0.015)]
    poly(b, weg_pts, 'feuertempel_weg', (0, 0, 1), uvs=[(y / 1.2, x / 1.2) for x, y, _ in weg_pts])

    skelett(YG, GW, GH, neig)
    ob = b.objekt('firewarrior_camp')
    # Die Grate der Achteckdaecher sollen kantig bleiben (Knick zwischen zwei Dachflaechen
    # rund 23 Grad, unter der Grenze des Kerns von 40 Grad)
    try:
        ob.data.set_sharp_from_angle(angle=math.radians(18))
    except Exception as fehler:
        log('  feuertempel: set_sharp_from_angle fehlt:', fehler)
    return ob


auftrag_neu('feuertempel', 'buildings/firewarrior_camp.glb', feuertempel, footprint=(8, 8))
