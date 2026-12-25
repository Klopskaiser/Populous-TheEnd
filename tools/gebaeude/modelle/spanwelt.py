"""Requisiten der Spanwelt (Kampagne I.2 "Funkenflug", Nutzervorgabe 2026-12-22).

- kaefig      -> buildings/prison_cage.glb: Eisenkaefig auf Bohlenboden, 2,5 x 2,5 m, 2,1 m
  hoch (Grundflaeche 3 x 3 Zellen). Tuer als eigenes Netz "door", Ursprung in ihrer Mitte:
  Der Feuerball reisst sie heraus (PrisonCage.throw_door). Kappen der Eckpfosten in
  Stammesfarbe.
- kaefigwagen -> decor/cage_wagon.glb: kleinerer Kaefig auf vier Raedern mit Deichsel. Boden
  des Kaefigs auf 0,62 m, Raeder "Wheel1".."Wheel4" (Radius 0,42 m, Achse x), Tuer "door".
- grossfeuer  -> decor/great_fire.glb: das grosse Feuer in der Grube, rund 4,4 m breit, zwei
  Astgabeln mit Bratspiess darueber. Flammen aus great_fire_effekte.json.
- sprungstein -> decor/jump_stone.glb: Findling auf rundem Sockel, 3,0 m hoch, Linien in der
  Textur "runen"; das Spiel laesst sie leuchten (DecorProp.set_glowing).
- stumpf      -> decor/tree_stump.glb: Baumstumpf fuer das Feld im Kahlschlag (MultiMesh).
- holzstapel  -> decor/wood_stack.glb: Staemme zwischen vier Pfaehlen, 3,2 m lang.
- sockel      -> decor/stone_socket.glb: leerer Sockel eines Sprungsteins (Grabung auf der Dornenwelt, I.5), gleiche
  Stufen, in der Mitte das Loch, aus dem der Stein gebrochen wurde; Linien wie beim Sprungstein.
- grabkran    -> decor/dig_crane.glb: Schwenkkran am Rand der Grube, Ausleger nach -y 6 m weit, leeres Seil.
- schwerter   -> decor/sword_rack.glb: Gestell mit fuenf Schwertern (seit 2026-12-23 nicht mehr in I.2 aufgestellt).

Ursprung am Boden, Mitte des Modells; die Tuerseite zeigt nach -y (im Spiel +z).
"""
from gebaeude_bauen import *


# --- Texturen -------------------------------------------------------------------------

def tex_gitter(rng):
    """Geschmiedetes Eisen: dunkelgrau mit Rost in den Mulden und hellen Schlagkanten."""
    col = np.ones((N, N, 3)) * farbe(78, 76, 80)
    col *= (1 + 0.16 * fbm(rng, 6, 3) + 0.06 * rausch(rng, 90))[..., None]
    col = mische(col, farbe(122, 70, 40), glatt(0.5, 1.6, fbm(rng, 5, 3)) * 0.65)
    return mische(col, farbe(156, 154, 160), glatt(1.3, 2.1, rausch(rng, 30, 10)) * 0.6)


def tex_asche(rng):
    """Asche und verbrannte Erde mit Kohleflecken."""
    col = np.ones((N, N, 3)) * farbe(98, 88, 78)
    col *= (1 + 0.10 * fbm(rng, 4, 4) + 0.08 * rausch(rng, 120))[..., None]
    return mische(col, farbe(34, 28, 26), glatt(0.3, 1.4, fbm(rng, 7, 3)) * 0.8)


def tex_kohle(rng):
    """Brennendes Holz: schwarz, laengs gerissen, in den Rissen Glut (leuchtet)."""
    riss = np.abs(rausch(rng, 14, 3))
    col = np.ones((N, N, 3)) * farbe(34, 25, 22) * (1 + 0.25 * rausch(rng, 40, 8))[..., None]
    return mische(col, farbe(255, 118, 26), glatt(0.16, 0.03, riss) * 0.95)


def tex_schnitt(rng):
    """Schnittflaeche eines Stumpfs: helles Holz, Jahresringe um die Mitte, ein Riss."""
    r = np.hypot(XX - 0.5, YY - 0.5)
    ring = 0.5 + 0.5 * np.sin(r * 2 * math.pi * 17 + 0.5 * rausch(rng, 4))
    col = mische(farbe(214, 178, 124), farbe(170, 128, 80), ring * 0.6)
    col *= (1 + 0.06 * rausch(rng, 60))[..., None]
    w = np.arctan2(YY - 0.5, XX - 0.5)
    col = mische(col, farbe(84, 58, 38), glatt(0.10, 0.03, np.abs(w - 0.7)) * glatt(0.03, 0.12, r) * 0.8)
    return mische(col, farbe(92, 66, 44), glatt(0.43, 0.49, r))


def tex_runen(rng):
    """Linien des Sprungsteins: kaltes Hellblau (das Spiel regelt das Leuchten)."""
    col = np.ones((N, N, 3)) * farbe(132, 196, 236)
    return col * (1 + 0.08 * rausch(rng, 30))[..., None]


def tex_findling(rng):
    """Alter, dunkler Stein: blaugrau, gemasert, mit Flechten."""
    col = np.ones((N, N, 3)) * farbe(94, 98, 110)
    col *= (1 + 0.16 * fbm(rng, 4, 4) + 0.05 * rausch(rng, 110))[..., None]
    col = mische(col, farbe(48, 50, 60), glatt(0.10, 0.02, np.abs(rausch(rng, 5, 9))) * 0.6)
    return mische(col, farbe(132, 134, 98), glatt(1.0, 2.0, fbm(rng, 8, 3)) * 0.55)


def tex_klinge(rng):
    """Schwertklinge: heller Stahl, laengs geschliffen."""
    col = np.ones((N, N, 3)) * farbe(186, 192, 202)
    return col * (1 + 0.10 * rausch(rng, 50, 3))[..., None]


textur_neu('span_gitter', tex_gitter, kachel_m=0.6)
textur_neu('span_asche', tex_asche, kachel_m=1.6)
textur_neu('span_kohle', tex_kohle, kachel_m=0.9, leucht=0.9)
textur_neu('span_schnitt', tex_schnitt, kachel_m=1.0)
textur_neu('runen', tex_runen, kachel_m=0.5, leucht=0.5)
textur_neu('span_findling', tex_findling, kachel_m=1.6)
textur_neu('span_klinge', tex_klinge, kachel_m=0.4)


# --- Kaefige --------------------------------------------------------------------------

def _stab(b, x, y, z0, z1, d=0.055):
    """Senkrechter Vierkantstab, uebereck gestellt (faengt Licht auf zwei Flaechen)."""
    with trafo(b, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.pi / 4, 4, 'Z')):
        pfosten(b, 0, 0, z0, z1, d, 'span_gitter')


def _gitterseite(b, a, c, z0, z1, n, d=0.055, raender=False):
    """n Staebe zwischen den Punkten a und c (x, y), ohne die Enden."""
    for i in range(0 if raender else 1, n + 2 if raender else n + 1):
        t = i / (n + 1)
        _stab(b, a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t, z0, z1, d)


def _reif(b, h, z, s, offen=None):
    """Waagerechtes Band um den Kaefig (halbe Breite h); offen = halbe Tuerbreite vorn."""
    for seite in (-1, 1):
        quader(b, (seite * h, 0, z), (s, 2 * h + s, s), 'span_gitter')
    quader(b, (0, h, z), (2 * h - s, s, s), 'span_gitter')
    if offen is None:
        quader(b, (0, -h, z), (2 * h - s, s, s), 'span_gitter')
    else:
        l = h - offen
        for seite in (-1, 1):
            quader(b, (seite * (offen + l / 2), -h, z), (l, s, s), 'span_gitter')


def _korb(b, h, z0, z1, staebe, tuer, kappe):
    """Boden, Gitter, Dach. tuer = halbe Breite der Tueroeffnung in der Seite -y."""
    quader(b, (0, 0, z0 - 0.06), (2 * h + 0.16, 2 * h + 0.16, 0.12), 'bretter')
    for y in (-h - 0.05, h + 0.05):
        quader(b, (0, y, z0 - 0.07), (2 * h + 0.24, 0.12, 0.17), 'balken')
    for sx in (-1, 1):
        for sy in (-1, 1):
            pfosten(b, sx * h, sy * h, z0, z1, 0.13, 'span_gitter')
            quader(b, (sx * h, sy * h, z1 + 0.09), (0.19, 0.19, 0.18), kappe)
    _gitterseite(b, (-h, h), (h, h), z0, z1, staebe)
    _gitterseite(b, (-h, -h), (-h, h), z0, z1, staebe)
    _gitterseite(b, (h, -h), (h, h), z0, z1, staebe)
    neben = max(1, int(round((h - tuer) / (2 * h) * (staebe + 1))) - 1)
    for s in (-1, 1):
        _gitterseite(b, (s * h, -h), (s * tuer, -h), z0, z1, neben)
        pfosten(b, s * tuer, -h, z0, z1, 0.09, 'span_gitter')
    m = (z0 + z1) / 2
    _reif(b, h, z0 + 0.05, 0.09, tuer)
    _reif(b, h, m, 0.07, tuer)
    _reif(b, h, z1 - 0.03, 0.11)
    # Dach: Laengs- und Querstaebe, von oben sieht man die Gefangenen
    for i in range(1, staebe + 1):
        t = -h + 2 * h * i / (staebe + 1)
        quader(b, (t, 0, z1 + 0.02), (0.05, 2 * h, 0.05), 'span_gitter')
    for t in (-h / 3, h / 3):
        quader(b, (0, t, z1 - 0.02), (2 * h, 0.05, 0.05), 'span_gitter')


def _tuer(halb, hoehe, ort):
    """Gittertuer als eigenes Objekt "door", Ursprung in der Mitte des Blatts."""
    b = Bau()
    z = hoehe / 2
    for s in (-1, 1):
        quader(b, (s * (halb - 0.05), 0, 0), (0.08, 0.07, hoehe), 'span_gitter')
        quader(b, (0, 0, s * (z - 0.05)), (2 * halb - 0.18, 0.07, 0.10), 'span_gitter')
    quader(b, (0, 0, 0), (2 * halb - 0.18, 0.06, 0.08), 'span_gitter')
    for i in (-1, 0, 1):
        _stab(b, i * halb * 0.45, 0, -z + 0.08, z - 0.08, 0.05)
    # Schloss
    quader(b, (halb - 0.13, -0.06, 0.02), (0.20, 0.10, 0.24), 'eisen')
    ob = b.objekt('door', schweissen=False)
    ob.location = ort
    return ob


def kaefig():
    b = Bau()
    h, z0, z1 = 1.22, 0.14, 2.0
    _korb(b, h, z0, z1, 7, 0.52, 'stamm_pfosten')
    return [b.objekt('prison_cage', schweissen=False),
            _tuer(0.47, z1 - z0 - 0.18, (0, -h, (z0 + z1) / 2))]


def _rad(name, ort, r=0.42):
    """Scheibenrad mit Eisenreif, Achse x, Ursprung in der Nabe."""
    b = Bau()
    with trafo(b, Matrix.Rotation(math.pi / 2, 4, 'Y')):
        dreh(b, [(r - 0.05, -0.05), (r, -0.055), (r, 0.055), (r - 0.05, 0.05)], 'span_gitter', seg=14)
        scheibe(b, (0, 0, 0.045), r - 0.045, 'bretter', (0, 0, 1), seg=14)
        scheibe(b, (0, 0, -0.045), r - 0.045, 'bretter', (0, 0, -1), seg=14)
        dreh(b, [(0.085, -0.11), (0.085, 0.11)], 'eisen', seg=7, deckel='beide')
    # Zwei Leisten je Seite, damit man die Drehung sieht
    for sx in (-1, 1):
        quader(b, (sx * 0.055, 0, 0), (0.03, 2 * r - 0.14, 0.09), 'balken')
        quader(b, (sx * 0.055, 0, 0), (0.028, 0.09, 2 * r - 0.14), 'balken')
    ob = b.objekt(name, schweissen=False)
    ob.location = ort
    return ob


def kaefigwagen():
    b = Bau()
    h, z0, z1 = 0.86, 0.62, 2.75
    _korb(b, h, z0, z1, 5, 0.46, 'span_gitter')
    # Fahrgestell: zwei Laengsbalken, zwei Achsen, Deichsel nach hinten
    for x in (-0.62, 0.62):
        quader(b, (x, 0, z0 - 0.19), (0.13, 2.1, 0.14), 'balken')
    for y in (-0.62, 0.62):
        rohr(b, [(-1.08, y, 0.42), (1.08, y, 0.42)], 0.045, 'eisen', seg=6)
    rohr(b, [(0, 0.95, 0.46), (0, 1.9, 0.34)], 0.055, 'balken', seg=5)
    rohr(b, [(-0.38, 1.86, 0.35), (0.38, 1.86, 0.35)], 0.04, 'balken', seg=5)
    objs = [b.objekt('cage_wagon', schweissen=False),
            _tuer(0.41, z1 - z0 - 0.18, (0, -h, (z0 + z1) / 2))]
    nr = 0
    for y in (-0.62, 0.62):
        for x in (-1.03, 1.03):
            nr += 1
            objs.append(_rad('Wheel%d' % nr, (x, y, 0.42)))
    return objs


# --- Das grosse Feuer -----------------------------------------------------------------

def _scheit(b, a, c, r, mat, ende, seg=6):
    A, C = Vector(a), Vector(c)
    rohr(b, [A, C], r, mat, seg=seg, enden=False)
    t = (C - A).normalized()
    for p, n in ((A, -t), (C, t)):
        scheibe(b, p, r, ende, n, seg=seg)


def grossfeuer():
    rng = np.random.default_rng(171)
    b = Bau()
    # Aschehuegel: im Boden verankert, sonst ragt das unebene Gelaende durch
    dreh(b, [(2.45, -0.12), (2.05, 0.07), (1.2, 0.10)], 'span_asche', seg=20)
    n = 19
    for i in range(n):                         # Steinring
        w = 2 * math.pi * (i + rng.uniform(-0.2, 0.2)) / n
        fx = [rng.uniform(0.8, 1.2) for _ in range(6)]
        r, h = rng.uniform(0.24, 0.34), rng.uniform(0.24, 0.42)
        with trafo(b, Matrix.Translation((1.95 * math.cos(w), 1.95 * math.sin(w), 0))
                   @ Matrix.Rotation(w + rng.uniform(-0.4, 0.4), 4, 'Z')):
            dreh(b, [(r * 0.95, -0.06), (r, h * 0.35), (r * 0.62, h * 0.85), (0.0, h)], 'fels', seg=6,
                 verzerr=lambda j: (fx[j], fx[(j + 2) % 6]))
    dreh(b, [(1.45, 0.0), (1.15, 0.18), (0.55, 0.34), (0.0, 0.38)], 'glut', seg=14)
    for i in range(6):                         # liegende Staemme in der Glut
        w = math.pi * i / 6 + rng.uniform(-0.15, 0.15)
        l = rng.uniform(1.25, 1.6)
        v = Vector((math.cos(w), math.sin(w), 0)) * l
        z = 0.18 + 0.09 * (i % 3)
        _scheit(b, -v + Vector((0, 0, z)), v + Vector((0, 0, z + 0.08)), rng.uniform(0.10, 0.15),
                'span_kohle', 'span_kohle')
    for i in range(9):                         # Staemme als Zelt
        w = 2 * math.pi * i / 9 + rng.uniform(-0.15, 0.15)
        fuss = Vector((1.25 * math.cos(w), 1.25 * math.sin(w), 0.06))
        kopf = Vector((-0.16 * math.cos(w), -0.16 * math.sin(w), 2.0 + rng.uniform(-0.25, 0.25)))
        k = fuss.lerp(kopf, 0.45)
        r = rng.uniform(0.09, 0.13)
        _scheit(b, fuss, k, r, 'span_kohle', 'span_kohle')
        _scheit(b, k, kopf, r * 0.92, 'rinde', 'span_kohle')
    for s in (-1, 1):                          # Astgabeln und Bratspiess
        rohr(b, [(s * 2.45, 0, -0.1), (s * 2.42, 0, 2.55)], 0.10, 'rinde', seg=6)
        rohr(b, [(s * 2.42, 0, 2.45), (s * 2.42, -0.26, 2.95)], 0.07, 'rinde', seg=5)
        rohr(b, [(s * 2.42, 0, 2.45), (s * 2.42, 0.26, 2.95)], 0.07, 'rinde', seg=5)
    rohr(b, [(-2.75, 0, 2.66), (2.95, 0, 2.66)], 0.055, 'span_gitter', seg=6)
    rohr(b, [(2.95, 0, 2.66), (2.95, 0, 2.30), (3.2, 0, 2.30)], 0.045, 'span_gitter', seg=5)
    m = 'great_fire'
    for x, y, z, st in ((0, 0, 0.7, 4.2), (0.55, 0.2, 0.4, 3.0), (-0.5, 0.3, 0.45, 3.1), (0.1, -0.6, 0.4, 2.9),
                        (-0.35, -0.35, 1.1, 2.6), (0.3, 0.25, 1.3, 2.4)):
        effekt(m, 'flamme', (x, y, z), staerke=st)
    effekt(m, 'funken', (0, 0, 1.4), staerke=2.6)
    effekt(m, 'funken', (0.4, -0.2, 0.9), staerke=2.0)
    effekt(m, 'rauch', (0, 0, 2.6), staerke=2.0)
    return b.objekt('great_fire', schweissen=False)


# --- Der Sprungstein ------------------------------------------------------------------

def _stein_r(w, z):
    """Halbmesser des Findlings im Winkel w auf der Hoehe z (0..1), leicht kantig."""
    p = [(0.0, 0.74), (0.12, 0.80), (0.38, 0.72), (0.66, 0.58), (0.86, 0.40), (1.0, 0.13)]
    for (za, ra), (zb, rb) in zip(p, p[1:]):
        if z <= zb:
            r = ra + (rb - ra) * (z - za) / (zb - za)
            break
    return r * (1 + 0.10 * math.cos(2 * w + 0.5) + 0.06 * math.cos(5 * w + 3 * z))


def _stein_p(w, z, auf=0.0):
    """Punkt auf der Oberflaeche; der Stein neigt sich ein wenig nach vorn (-y)."""
    r = _stein_r(w, z) + auf
    return (r * math.cos(w) * 0.92 + 0.10 * z * z, r * math.sin(w) * 0.66 - 0.16 * z, 0.26 + 2.75 * z)


def _linie(b, pfad, breite):
    """Leuchtlinie auf dem Stein: Band entlang von Punkten (w, z)."""
    P = [Vector(_stein_p(w, z, 0.022)) for w, z in pfad]
    links, rechts = [], []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        w, z = pfad[i]
        n = (Vector(_stein_p(w, z, 0.3)) - Vector(_stein_p(w, z, 0.0))).normalized()
        q = t.cross(n).normalized() * breite / 2
        links.append(p - q)
        rechts.append(p + q)
    for i in range(len(P) - 1):
        n = Vector(_stein_p(*pfad[i], 0.3)) - Vector(_stein_p(*pfad[i], 0.0))
        poly(b, [links[i], rechts[i], rechts[i + 1], links[i + 1]], 'runen', n)


def sprungstein():
    rng = np.random.default_rng(172)
    b = Bau()
    # Sockel aus zwei flachen Stufen
    dreh(b, [(1.95, -0.15), (1.90, 0.12), (1.80, 0.15)], 'platten', seg=18)
    scheibe(b, (0, 0, 0.15), 1.80, 'platten', (0, 0, 1), seg=18)
    dreh(b, [(1.22, 0.15), (1.18, 0.27)], 'span_findling', seg=14)
    scheibe(b, (0, 0, 0.27), 1.18, 'span_findling', (0, 0, 1), seg=14)
    # Findling
    ringe = [0.0, 0.10, 0.24, 0.40, 0.56, 0.70, 0.83, 0.93, 1.0]
    seg = 14
    t = kachel('span_findling')
    for za, zb in zip(ringe, ringe[1:]):
        for j in range(seg):
            wa, wb = 2 * math.pi * j / seg, 2 * math.pi * (j + 1) / seg
            pts = [_stein_p(wa, za), _stein_p(wb, za), _stein_p(wb, zb), _stein_p(wa, zb)]
            b.flaeche(pts, [(wa / t, 2.75 * za / t), (wb / t, 2.75 * za / t),
                            (wb / t, 2.75 * zb / t), (wa / t, 2.75 * zb / t)], 'span_findling')
    poly(b, [_stein_p(2 * math.pi * j / seg, 1.0) for j in range(seg)], 'span_findling', (0, 0, 1))
    # Linien: vorn und hinten eine Spirale, darunter Strahlen, ein Band um den Fuss
    for mitte in (-math.pi / 2, math.pi / 2):
        spirale = []
        for i in range(30):
            a = 2 * math.pi * 1.9 * i / 29
            r = 0.05 + 0.95 * i / 29
            spirale.append((mitte + r * 0.62 * math.cos(a), 0.56 + r * 0.20 * math.sin(a)))
        _linie(b, spirale, 0.075)
        for k in (-1, 0, 1):
            _linie(b, [(mitte + k * 0.34, 0.30 - 0.01 * i * 3) for i in range(6)], 0.065)
    _linie(b, [(2 * math.pi * i / 24, 0.07 + 0.012 * math.sin(6 * math.pi * i / 12)) for i in range(25)], 0.06)
    # Kleine Steine am Rand
    for i in range(7):
        w = 2 * math.pi * (i + rng.uniform(-0.2, 0.2)) / 7
        fx = [rng.uniform(0.8, 1.2) for _ in range(5)]
        r, h = rng.uniform(0.14, 0.2), rng.uniform(0.3, 0.62)
        with trafo(b, Matrix.Translation((1.52 * math.cos(w), 1.52 * math.sin(w), 0.14))):
            dreh(b, [(r, 0), (r * 0.9, h * 0.6), (r * 0.45, h * 0.95), (0, h)], 'span_findling', seg=5,
                 verzerr=lambda j: (fx[j], fx[(j + 2) % 5]))
    m = 'jump_stone'
    blau = (0.55, 0.82, 1.0)
    effekt(m, 'licht', (0, -0.9, 0.5), staerke=1.8, farbe=blau)
    effekt(m, 'licht', (0.9, 0.5, 0.4), staerke=1.6, farbe=blau)
    effekt(m, 'licht', (-0.9, 0.5, 0.4), staerke=1.6, farbe=blau)
    effekt(m, 'licht', (0, 0, 2.6), staerke=1.6, farbe=blau)
    return b.objekt('jump_stone', schweissen=False)


# --- Die Grabung auf der Dornenwelt (Kampagne I.5, 2026-12-24) ------------------------------

def _loch(w, auf=1.0):
    """Rand des Lochs im Sockel: der Fuss des Findlings, an den Ecken ausgebrochen."""
    r = _stein_r(w, 0.0) * auf
    return r * math.cos(w) * 0.98, r * math.sin(w) * 0.80


def _bodenlinie(b, pfad, breite, z):
    """Leuchtlinie auf einer ebenen Stufe, pfad = [(x, y), ...]."""
    P = [Vector((x, y, z)) for x, y in pfad]
    links, rechts = [], []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        q = Vector((-t.y, t.x, 0)) * breite / 2
        links.append(p - q)
        rechts.append(p + q)
    for i in range(len(P) - 1):
        poly(b, [links[i], rechts[i], rechts[i + 1], links[i + 1]], 'runen', (0, 0, 1))


def sockel():
    rng = np.random.default_rng(181)
    b = Bau()
    dreh(b, [(2.25, -0.45), (2.18, 0.12), (2.08, 0.16)], 'platten', seg=18)
    scheibe(b, (0, 0, 0.16), 2.08, 'platten', (0, 0, 1), seg=18)
    # Obere Stufe als Ring um das Loch; zwei Ecken sind beim Herausbrechen abgeplatzt
    seg, oben, aussen = 20, 0.46, 1.38
    t = kachel('span_findling')
    hoch = [oben - (0.20 if j in (4, 5) else 0.12 if j in (13,) else 0.0) for j in range(seg)]
    for j in range(seg):
        k = (j + 1) % seg
        wa, wb = 2 * math.pi * j / seg, 2 * math.pi * (j + 1) / seg
        a = [(aussen * math.cos(w), aussen * math.sin(w)) for w in (wa, wb)]
        i = [_loch(w) for w in (wa, wb)]
        tief = [_loch(w, 0.80) for w in (wa, wb)]
        ha, hb = hoch[j], hoch[k]
        poly(b, [(*a[0], 0.16), (*a[1], 0.16), (*a[1], hb), (*a[0], ha)], 'span_findling',
             (math.cos(wa), math.sin(wa), 0))
        for d in ([(*a[0], ha), (*a[1], hb), (*i[1], hb)], [(*a[0], ha), (*i[1], hb), (*i[0], ha)]):
            poly(b, d, 'span_findling', (0, 0, 1))
        poly(b, [(*i[0], ha), (*i[1], hb), (*tief[1], 0.18), (*tief[0], 0.18)], 'dunkel',
             (-math.cos(wa), -math.sin(wa), 0.2))
        poly(b, [(*tief[0], 0.18), (*tief[1], 0.18), (0, 0, 0.17)], 'dunkel', (0, 0, 1))
    # Linien: ein Ring auf der unteren Stufe, Strahlen auf der oberen, einer fehlt je Bruch
    kreis = [(1.74 * math.cos(2 * math.pi * i / 36), 1.74 * math.sin(2 * math.pi * i / 36)) for i in range(37)]
    _bodenlinie(b, kreis, 0.10, 0.175)
    for j in range(10):
        if j in (2, 3, 6):
            continue
        w = 2 * math.pi * (j + 0.05) / 10
        x, y = _loch(w, 1.10)
        r0 = math.hypot(x, y)
        w = math.atan2(y, x)
        _bodenlinie(b, [(r * math.cos(w), r * math.sin(w)) for r in (r0, 1.32)], 0.10, oben + 0.015)
    # Brocken vom Herausbrechen, zwei Keile stecken noch
    for w, r, h in ((1.55, 1.75, 0.30), (1.95, 2.35, 0.24), (4.2, 1.80, 0.26), (0.7, 2.45, 0.18), (5.3, 2.5, 0.2)):
        fx = [rng.uniform(0.75, 1.25) for _ in range(6)]
        with trafo(b, Matrix.Translation((r * math.cos(w), r * math.sin(w), 0.10 if r < 2.2 else -0.05))
                   @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, 'X') @ Matrix.Rotation(w * 3, 4, 'Z')):
            dreh(b, [(h * 0.95, 0), (h, h * 0.5), (h * 0.55, h)], 'span_findling', seg=6, deckel='oben',
                 verzerr=lambda j: (fx[j], fx[(j + 2) % 6]))
    for w in (0.25, 3.3):
        x, y = _loch(w, 0.93)
        with trafo(b, Matrix.Translation((x, y, 0.62)) @ Matrix.Rotation(w, 4, 'Z') @ Matrix.Rotation(0.35, 4, 'Y')):
            quader(b, (0, 0, 0), (0.10, 0.20, 0.62), 'balken')
    m = 'stone_socket'
    blau = (0.55, 0.82, 1.0)
    effekt(m, 'licht', (0, 0, 0.35), staerke=2.2, farbe=blau)
    effekt(m, 'licht', (1.3, 0.6, 0.4), staerke=1.5, farbe=blau)
    effekt(m, 'licht', (-1.2, 0.8, 0.4), staerke=1.5, farbe=blau)
    effekt(m, 'licht', (0.1, -1.4, 0.4), staerke=1.5, farbe=blau)
    return b.objekt('stone_socket', schweissen=False)


def grabkran():
    """Pfosten auf Kreuzschwellen, Ausleger nach -y, Winde und Gegengewicht hinten."""
    rng = np.random.default_rng(182)
    b = Bau()
    quader(b, (0, 0, 0.10), (3.0, 0.26, 0.24), 'balken')
    quader(b, (0, 0.2, 0.11), (0.26, 3.4, 0.24), 'balken')
    pfosten(b, 0, 0, 0.0, 4.6, 0.30, 'balken')
    quader(b, (0, 0, 4.62), (0.36, 0.36, 0.08), 'eisen')
    for x, y in ((-1.3, 0), (1.3, 0), (0, 1.6)):
        rohr(b, [(x, y, 0.18), (x * 0.1, y * 0.1, 2.3)], 0.085, 'balken', seg=6)
    # Ausleger: hinten tief, vorn hoch
    fuss, spitze = Vector((0, 1.5, 3.05)), Vector((0, -6.0, 4.75))
    rohr(b, [fuss, spitze], 0.13, 'rinde', seg=8)
    rohr(b, [(0, 0, 4.55), (0, -4.6, 4.52)], 0.035, 'eisen', seg=5)
    for z in (3.28, 3.50):
        quader(b, (0, 0, z), (0.42, 0.42, 0.08), 'eisen')
    # Gegengewicht im Netz
    fx = [rng.uniform(0.8, 1.2) for _ in range(7)]
    with trafo(b, Matrix.Translation((0, 1.42, 2.05))):
        dreh(b, [(0.26, 0), (0.44, 0.26), (0.40, 0.6), (0.16, 0.80)], 'span_findling', seg=7, deckel='beide',
             verzerr=lambda j: (fx[j], fx[(j + 3) % 7]))
    rohr(b, [(0, 1.42, 2.75), (0, 1.42, 3.12)], 0.05, 'balken', seg=5)
    # Rolle, Seil und leere Schlinge (das Seil ist abgeschnitten, der Stein fort)
    rohr(b, [(-0.12, -5.85, 4.52), (0.12, -5.85, 4.52)], 0.20, 'eisen', seg=9)
    rohr(b, [(0, -6.04, 4.55), (0.03, -6.05, 2.6), (0, -6.02, 1.35)], 0.038, 'flechtwerk', seg=5)
    schlinge = [(0.42 * math.sin(a), -6.02 + 0.10 * math.sin(2 * a), 0.92 + 0.42 * math.cos(a))
                for a in np.linspace(0, 2 * math.pi, 13)]
    rohr(b, schlinge, 0.038, 'flechtwerk', seg=5)
    rohr(b, [(0, -5.75, 4.42), (0.02, -2.6, 3.0), (0, -0.30, 1.32)], 0.032, 'flechtwerk', seg=5)
    # Winde am Pfosten
    rohr(b, [(-0.42, -0.30, 1.20), (0.42, -0.30, 1.20)], 0.15, 'rinde', seg=8)
    for s in (-1, 1):
        rohr(b, [(s * 0.42, -0.30, 1.20), (s * 0.50, -0.30, 1.20), (s * 0.50, -0.30 - s * 0.40, 1.20 + 0.12)],
             0.035, 'eisen', seg=5)
    return b.objekt('dig_crane', schweissen=False)


# --- Holz -----------------------------------------------------------------------------

def stumpf():
    """0,5 m hoch, Wurzelansaetze, helle Schnittflaeche mit Fallkerbe."""
    b = Bau()
    k = [1.30, 0.95, 1.22, 0.92, 1.28, 0.96, 1.18, 0.94]
    dreh(b, [(0.40, -0.10), (0.33, 0.10)], 'rinde', seg=8, verzerr=lambda j: (k[j], k[j]))
    m = [1.06, 0.98, 1.05, 0.97, 1.06, 0.98, 1.04, 0.98]
    oben = []
    unten = []
    for j in range(8):
        w = 2 * math.pi * j / 8
        unten.append((0.33 * k[j] * math.cos(w), 0.33 * k[j] * math.sin(w), 0.10))
        z = 0.50 if math.cos(w) > -0.3 else 0.42
        oben.append((0.27 * m[j] * math.cos(w), 0.27 * m[j] * math.sin(w), z))
    for j in range(8):
        j1 = (j + 1) % 8
        b.flaeche([unten[j], unten[j1], oben[j1], oben[j]],
                  [(j * 0.27, 0), (j * 0.27 + 0.27, 0), (j * 0.27 + 0.27, 0.5), (j * 0.27, 0.5)], 'rinde')
    for j in range(8):
        j1 = (j + 1) % 8
        uv = [(0.5 + p[0] / 0.6, 0.5 + p[1] / 0.6) for p in (oben[j], oben[j1])]
        b.flaeche([oben[j], oben[j1], (0, 0, 0.49)], uv + [(0.5, 0.5)], 'span_schnitt')
    return b.objekt('tree_stump', schweissen=False)


def holzstapel():
    rng = np.random.default_rng(173)
    b = Bau()
    r = 0.17
    for x in (-1.0, 1.0):
        quader(b, (x, 0, 0.06), (0.16, 2.0, 0.12), 'balken')
    for z, zahl in ((0.0, 5), (1.0, 4), (2.0, 5), (3.0, 4), (4.0, 3)):
        for i in range(zahl):
            y = (i - (zahl - 1) / 2) * 2 * r * 1.02
            hoch = 0.12 + r + z * r * 1.74
            v = rng.uniform(-0.12, 0.12)
            _scheit(b, (-1.55 + v, y, hoch), (1.55 + v, y, hoch), r * rng.uniform(0.9, 1.0), 'rinde',
                    'span_schnitt', seg=7)
    for x in (-1.0, 1.0):
        for y in (-0.98, 0.98):
            pfosten(b, x, y, -0.1, 1.75, 0.10, 'balken')
            quader(b, (x, y, 1.76), (0.12, 0.12, 0.04), 'balken')
    return b.objekt('wood_stack', schweissen=False)


def schwerter():
    b = Bau()
    for x in (-0.85, 0.85):
        for s in (-1, 1):
            rohr(b, [(x, s * 0.34, 0.0), (x, 0, 1.15)], 0.045, 'balken', seg=5)
    rohr(b, [(-0.98, 0, 1.10), (0.98, 0, 1.10)], 0.05, 'balken', seg=6)
    quader(b, (0, -0.22, 0.30), (1.75, 0.10, 0.07), 'balken')
    for i in range(5):
        x = -0.62 + 0.31 * i
        neig = Matrix.Translation((x, -0.24, 0.32)) @ Matrix.Rotation(-0.25, 4, 'X') \
            @ Matrix.Rotation(0.04 * (i - 2), 4, 'Y')
        with trafo(b, neig):
            quader(b, (0, 0, 0.42), (0.085, 0.022, 0.84), 'span_klinge')
            poly(b, [(-0.042, -0.011, 0), (0.042, -0.011, 0), (0, -0.011, -0.10)], 'span_klinge', (0, -1, 0))
            quader(b, (0, 0, 0.86), (0.26, 0.05, 0.05), 'eisen')
            rohr(b, [(0, 0, 0.88), (0, 0, 1.08)], 0.026, 'balken', seg=5)
            quader(b, (0, 0, 1.10), (0.07, 0.07, 0.06), 'eisen')
    return b.objekt('sword_rack', schweissen=False)


auftrag_neu('kaefig', 'buildings/prison_cage.glb', kaefig, footprint=(3, 3))
auftrag_neu('kaefigwagen', 'decor/cage_wagon.glb', kaefigwagen)
auftrag_neu('grossfeuer', 'decor/great_fire.glb', grossfeuer)
auftrag_neu('sprungstein', 'decor/jump_stone.glb', sprungstein)
auftrag_neu('sockel', 'decor/stone_socket.glb', sockel)
auftrag_neu('grabkran', 'decor/dig_crane.glb', grabkran)
auftrag_neu('stumpf', 'decor/tree_stump.glb', stumpf)
auftrag_neu('holzstapel', 'decor/wood_stack.glb', holzstapel)
auftrag_neu('schwerter', 'decor/sword_rack.glb', schwerter)
