"""Wildnis-Deko fuer die Kampagne (Nutzervorgabe 2026-12-21: mehr Vegetation, Props, Immersion).

- lagerfeuer -> decor/campfire.glb: Steinring, Asche, Glutbett, vier Scheite als Zelt und zwei
  verkohlte Scheite in der Glut. Flammen, Funken und Rauch zeichnet das Spiel
  (campfire_effekte.json, BuildingWorkFx).
- sitzstamm  -> decor/log_seat.glb: halbierter Stamm auf zwei Kloetzen, Sitzplatz am Feuer.
- farne      -> decor/ferns.glb: drei Farne (fern_1 klein, fern_2 mittel, fern_3 gross) als
  Netze fuer die Bodendeko (MultiMesh in scripts/core/ground_decor.gd, wie die Feldsteine).
  Die Fiedern sind Geometrie (Saegezahn aus Dreiecken), keine Alphatextur.
- pilze      -> decor/mushrooms.glb: drei Gruppen fuer die Bodendeko (mushroom_1 braune
  Steinpilze, mushroom_2 Fliegenpilze, mushroom_3 Bueschel kleiner Hallimasch). Bewusst
  etwas zu gross (Hut bis 0,34 m), sonst sieht man sie aus der Spielkamera nicht.
- dornbusch  -> decor/thorn_bush.glb: dichtes Gestruepp aus dunklen Ranken mit Dornen,
  Blattbueschel und ein paar roten Beeren, etwa 2,4 m breit und 1,5 m hoch. Im Spiel ein
  angreifbares Hindernis (ThornBush).
- magiedorn  -> decor/magic_thorn_bush.glb: magische Dornen (Nutzervorgabe 2026-12-24, nur die
  Feuerramme brennt sie nieder): derselbe Busch hoeher und steiler, Laub fast schwarz mit
  Violett, Ranken mit violett leuchtenden Adern, leuchtende Beeren.
- stamm      -> decor/fallen_log.glb: umgestuerzter Stamm, 3,6 m, mit Wurzelteller am
  einen und abgebrochenem Ende am anderen Ende, Moos oben, zwei Aststummel.

Alles Low-Poly wie die Baeume; Ursprung am Boden, Mitte des Modells.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Texturen -------------------------------------------------------------------------

def tex_farn(rng):
    """Farnwedel: u quer (0,5 = Mittelrippe), v laengs (0 = Stiel, 1 = Spitze). Satt gruen,
    zur Spitze heller und gelblicher, schraege Adern, Mittelrippe hell, Rand dunkler."""
    mitte = np.abs(XX - 0.5)
    laengs = 1 - YY                           # Bildzeile 0 = oben = Spitze
    col = mische(farbe(46, 84, 34), farbe(104, 150, 58), glatt(0.0, 1.0, laengs))
    col *= (1 + 0.07 * rausch(rng, 6) + 0.05 * rausch(rng, 90))[..., None]
    ader = (laengs * 14 - mitte * 5.0 + 0.05 * rausch(rng, 30)) % 1.0
    col = mische(col, farbe(30, 60, 24), glatt(0.10, 0.02, ader) * 0.45)
    col *= (1 - 0.28 * glatt(0.32, 0.5, mitte))[..., None]
    return mische(col, farbe(150, 170, 88), glatt(0.03, 0.010, mitte) * 0.7)


def tex_asche(rng):
    """Asche und verbrannte Erde: grau mit dunklen Kohleflecken, nach aussen erdig."""
    n = fbm(rng, 4, 4)
    col = np.ones((N, N, 3)) * farbe(112, 104, 94)
    col *= (1 + 0.10 * n + 0.08 * rausch(rng, 120))[..., None]
    col = mische(col, farbe(40, 34, 30), glatt(0.6, 1.6, fbm(rng, 9, 3)) * 0.7)
    return mische(col, farbe(150, 146, 138), glatt(1.2, 2.0, rausch(rng, 40)) * 0.5)


def tex_kohle(rng):
    """Verkohltes Holz: schwarz, laengs gerissen, in den Rissen Glut (leuchtet)."""
    riss = np.abs(rausch(rng, 14, 3))
    col = np.ones((N, N, 3)) * farbe(28, 22, 20) * (1 + 0.25 * rausch(rng, 40, 8))[..., None]
    return mische(col, farbe(255, 110, 24), glatt(0.10, 0.02, riss) * 0.9)


def tex_stammholz(rng):
    """Gespaltene Sitzflaeche: helles, abgesessenes Holz mit Laengsmaserung."""
    col = np.ones((N, N, 3)) * farbe(150, 116, 78)
    col *= (1 + 0.10 * rausch(rng, 3, 40) + 0.05 * rausch(rng, 100))[..., None]
    return mische(col, farbe(96, 70, 46), glatt(1.4, 2.2, rausch(rng, 2, 60)) * 0.6)


textur_neu('wildnis_farn', tex_farn, kachel_m=1.0, beidseitig=True)
textur_neu('wildnis_asche', tex_asche, kachel_m=1.0)
textur_neu('wildnis_kohle', tex_kohle, kachel_m=0.5, leucht=0.6)
textur_neu('wildnis_stammholz', tex_stammholz, kachel_m=1.0)


def tex_pilzhut(rng):
    """Brauner Hut (Steinpilz): warmes Braun, zur Mitte dunkler, feine Flecken."""
    v = 1 - YY
    col = mische(farbe(176, 128, 80), farbe(112, 66, 36), glatt(0.0, 0.6, v))
    col *= (1 + 0.08 * rausch(rng, 8) + 0.05 * rausch(rng, 80))[..., None]
    return col


def tex_fliegenpilz(rng):
    """Fliegenpilz: leuchtendes Rot mit weissen Flocken."""
    col = np.ones((N, N, 3)) * farbe(196, 34, 22)
    col *= (1 + 0.08 * rausch(rng, 6))[..., None]
    f1, _, _ = voronoi(rng, 18)
    return mische(col, farbe(238, 232, 214), glatt(0.06, 0.03, f1))


def tex_pilzstiel(rng):
    """Stiel und Lamellen: cremeweiss mit feinen Laengsfasern."""
    col = np.ones((N, N, 3)) * farbe(222, 210, 182)
    return col * (1 + 0.06 * rausch(rng, 60, 4) + 0.04 * rausch(rng, 120))[..., None]


def tex_hallimasch(rng):
    """Kleine Hallimasch-Huete: honiggelb, schuppig."""
    v = 1 - YY
    col = mische(farbe(204, 160, 84), farbe(130, 92, 46), glatt(0.3, 0.9, v))
    return col * (1 + 0.10 * rausch(rng, 40) + 0.05 * rausch(rng, 120))[..., None]


def tex_dornranke(rng):
    """Dornranke: dunkles Rotbraun, laengs gefasert, mit helleren Knoten."""
    col = np.ones((N, N, 3)) * farbe(62, 40, 32)
    col *= (1 + 0.14 * rausch(rng, 50, 4) + 0.06 * rausch(rng, 120))[..., None]
    return mische(col, farbe(104, 76, 52), glatt(1.5, 2.2, rausch(rng, 6, 30)) * 0.6)


def tex_dornlaub(rng):
    """Dichtes, dunkles Dornbuschlaub: kleine Blaetter, kuehler und dunkler als das Laub
    der Baeume, mit schwarzen Luecken."""
    col = np.ones((N, N, 3)) * farbe(54, 74, 36)
    col *= (1 + 0.15 * fbm(rng, 6, 3))[..., None]
    luecke = glatt(0.25, 0.02, np.abs(rausch(rng, 22)))
    col = mische(col, farbe(18, 24, 12), luecke * 0.8)
    return mische(col, farbe(98, 118, 56), glatt(1.6, 2.3, rausch(rng, 110)) * 0.5)


def tex_beere(rng):
    """Beeren: tiefes Rot mit Glanzpunkten."""
    col = np.ones((N, N, 3)) * farbe(150, 16, 24)
    return mische(col, farbe(240, 150, 150), glatt(1.9, 2.5, rausch(rng, 30)) * 0.6)


textur_neu('wildnis_pilzhut', tex_pilzhut, kachel_m=0.5)
textur_neu('wildnis_fliegenpilz', tex_fliegenpilz, kachel_m=0.4)
textur_neu('wildnis_pilzstiel', tex_pilzstiel, kachel_m=0.4)
textur_neu('wildnis_hallimasch', tex_hallimasch, kachel_m=0.3)
textur_neu('wildnis_dornranke', tex_dornranke, kachel_m=0.6)
textur_neu('wildnis_dornlaub', tex_dornlaub, kachel_m=1.2)
textur_neu('wildnis_beere', tex_beere, kachel_m=0.2)


def tex_magieranke(rng):
    """Magische Ranke: fast schwarz, laengs gefasert, violett leuchtende Adern."""
    col = np.ones((N, N, 3)) * farbe(44, 26, 58)
    col *= (1 + 0.16 * rausch(rng, 50, 4))[..., None]
    ader = np.abs(rausch(rng, 5, 2))
    col = mische(col, farbe(112, 52, 170), glatt(0.45, 0.10, ader) * 0.8)
    return mische(col, farbe(206, 130, 255), glatt(0.14, 0.02, ader) * 0.9)


def tex_magielaub(rng):
    """Laub der magischen Dornen: fast schwarzes Gruen mit schwarzen Luecken und
    violetten Blattspitzen."""
    col = np.ones((N, N, 3)) * farbe(34, 52, 34)
    col *= (1 + 0.18 * fbm(rng, 6, 3))[..., None]
    luecke = glatt(0.25, 0.02, np.abs(rausch(rng, 22)))
    col = mische(col, farbe(12, 10, 18), luecke * 0.85)
    return mische(col, farbe(118, 76, 160), glatt(1.4, 2.2, rausch(rng, 110)) * 0.7)


def tex_magiebeere(rng):
    """Leuchtende Beeren: helles Violett."""
    col = np.ones((N, N, 3)) * farbe(196, 96, 255)
    return mische(col, farbe(244, 214, 255), glatt(1.2, 2.2, rausch(rng, 30)) * 0.8)


textur_neu('wildnis_magieranke', tex_magieranke, kachel_m=0.6, leucht=0.5)
textur_neu('wildnis_magielaub', tex_magielaub, kachel_m=1.2)
textur_neu('wildnis_magiebeere', tex_magiebeere, kachel_m=0.2, leucht=1.0)


# --- Lagerfeuer -----------------------------------------------------------------------

def _feldstein(b, mitte, r, h, drehung, rng, mat='kiesel'):
    """Kleiner, unregelmaessiger Stein (fuenfeckiger Drehkoerper, ein Stueck im Boden)."""
    fx = [rng.uniform(0.8, 1.2) for _ in range(5)]
    with trafo(b, Matrix.Translation(mitte) @ Matrix.Rotation(drehung, 4, 'Z')):
        dreh(b, [(r * 0.95, -0.04), (r, h * 0.35), (r * 0.6, h * 0.85), (0.0, h)], mat, seg=5,
             verzerr=lambda j: (fx[j], fx[(j + 2) % 5]))


def _scheit(b, a, c, r, mat='rinde', ende='hirnholz'):
    """Holzscheit von a nach c; die Enden zeigen Hirnholz."""
    A, C = Vector(a), Vector(c)
    rohr(b, [A, C], r, mat, seg=5, enden=False)
    t = (C - A).normalized()
    for p, n in ((A, -t), (C, t)):
        scheibe(b, p, r, ende, n, seg=5)


def lagerfeuer():
    rng = np.random.default_rng(71)
    b = Bau()
    # Asche und verbrannter Grund, flach ueber dem Boden
    scheibe(b, (0, 0, 0.012), 0.56, 'wildnis_asche', (0, 0, 1), seg=12)
    # Steinring
    n = 11
    for i in range(n):
        w = 2 * math.pi * (i + rng.uniform(-0.15, 0.15)) / n
        r = 0.50 + rng.uniform(-0.03, 0.03)
        _feldstein(b, (r * math.cos(w), r * math.sin(w), 0.0), rng.uniform(0.085, 0.12),
                   rng.uniform(0.09, 0.15), w + rng.uniform(-0.4, 0.4), rng)
    # Glutbett
    dreh(b, [(0.30, 0.0), (0.24, 0.045), (0.10, 0.075), (0.0, 0.08)], 'glut', seg=8)
    # Zwei verkohlte Scheite in der Glut
    _scheit(b, (-0.26, -0.08, 0.05), (0.20, 0.10, 0.07), 0.042, 'wildnis_kohle', 'wildnis_kohle')
    _scheit(b, (0.05, -0.27, 0.05), (-0.08, 0.24, 0.08), 0.038, 'wildnis_kohle', 'wildnis_kohle')
    # Vier Scheite als Zelt, oben gekreuzt, unten angekohlt
    a0 = rng.uniform(0, 2 * math.pi)
    for i in range(4):
        w = a0 + 2 * math.pi * i / 4 + rng.uniform(-0.2, 0.2)
        fuss = Vector((0.30 * math.cos(w), 0.30 * math.sin(w), 0.03))
        kopf = Vector((-0.05 * math.cos(w), -0.05 * math.sin(w), 0.46 + rng.uniform(-0.04, 0.04)))
        knick = fuss.lerp(kopf, 0.28)
        _scheit(b, fuss, knick, 0.040, 'wildnis_kohle', 'wildnis_kohle')
        _scheit(b, knick, kopf, 0.036)
    effekt('campfire', 'flamme', (0.0, 0.0, 0.10), staerke=1.25)
    effekt('campfire', 'flamme', (0.07, -0.05, 0.08), staerke=0.85)
    effekt('campfire', 'funken', (0.0, 0.0, 0.30), staerke=0.9)
    effekt('campfire', 'rauch', (0.0, 0.0, 0.55), staerke=0.55)
    return b.objekt('campfire', schweissen=False)


def sitzstamm():
    """Halbierter Stamm (Sitzflaeche oben) auf zwei Kloetzen, 1,1 m lang, Sitzhoehe 0,40 m."""
    rng = np.random.default_rng(72)
    b = Bau()
    for x in (-0.38, 0.38):
        with trafo(b, Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(rng.uniform(0, 1), 4, 'Z')):
            dreh(b, [(0.13, -0.03), (0.13, 0.22)], 'rinde', seg=6)
            scheibe(b, (0, 0, 0.22), 0.13, 'hirnholz', (0, 0, 1), seg=6)
    # Halbstamm: Bogen unten (Rinde), flache Sitzflaeche oben
    r, z0, seg = 0.16, 0.38, 6
    bogen_pts = [(r * math.cos(math.pi + math.pi * k / seg), r * math.sin(math.pi + math.pi * k / seg))
                 for k in range(seg + 1)]           # (y, z) von -r ueber unten nach +r
    for x0, x1 in ((-0.55, 0.55),):
        for k in range(seg):
            (ya, za), (yb, zb) = bogen_pts[k], bogen_pts[k + 1]
            poly(b, [(x0, ya, z0 + za), (x1, ya, z0 + za), (x1, yb, z0 + zb), (x0, yb, z0 + zb)],
                 'rinde', (0, (ya + yb) / 2, (za + zb) / 2))
        poly(b, [(x0, -r, z0), (x0, r, z0), (x1, r, z0), (x1, -r, z0)], 'wildnis_stammholz', (0, 0, 1))
        for x, s in ((x0, -1), (x1, 1)):
            poly(b, [(x, yy, z0 + zz) for yy, zz in bogen_pts], 'hirnholz', (s, 0, 0))
    return b.objekt('log_seat', schweissen=False)


# --- Farne ----------------------------------------------------------------------------

def _bezier(p0, p1, p2, t):
    return p0 * (1 - t) ** 2 + p1 * (2 * (1 - t) * t) + p2 * t * t


def _wedel(b, d, laenge, steil, haengen, breite, fiedern, rng):
    """Ein Wedel: Stiel unten, darueber Fiederpaare als Dreiecke (Saegezahn), zur Spitze
    schmaler. d = Richtung am Boden (Einheitsvektor), steil = Hoehe des Bogens je Laenge,
    haengen = wie tief die Spitze wieder faellt."""
    oben = Vector((0, 0, 1))
    p0 = Vector((0, 0, 0.0))
    p1 = d * laenge * 0.32 + oben * laenge * steil
    p2 = d * laenge * 0.98 + oben * laenge * max(steil - haengen, 0.05)

    def punkt(t):
        return _bezier(p0, p1, p2, t)

    def quer(t):
        tan = (punkt(min(t + 0.02, 1.0)) - punkt(max(t - 0.02, 0.0))).normalized()
        return tan.cross(oben).normalized(), tan

    # Stiel
    t_fieder = 0.20
    for t0, t1 in ((0.0, 0.10), (0.10, t_fieder)):
        q0, _ = quer(t0)
        q1, _ = quer(t1)
        w0, w1 = 0.012, 0.010
        b.flaeche([punkt(t0) - q0 * w0, punkt(t0) + q0 * w0, punkt(t1) + q1 * w1, punkt(t1) - q1 * w1],
                  [(0.47, t0), (0.53, t0), (0.53, t1), (0.47, t1)], 'wildnis_farn')
    # Fiedern
    schritt = (0.97 - t_fieder) / fiedern
    for k in range(fiedern):
        t = t_fieder + (k + 0.5) * schritt
        lauf = (t - t_fieder) / (0.97 - t_fieder)
        w = breite * (0.55 + 0.45 * math.sin(math.pi * min(lauf * 1.4, 1.0))) * (1 - lauf) ** 0.6
        w *= rng.uniform(0.9, 1.1)
        q, tan = quer(t)
        ta, tb = max(t - schritt * 0.75, t_fieder - 0.02), min(t + schritt * 0.75, 1.0)
        for s, u in ((-1, 0.0), (1, 1.0)):
            spitze = punkt(t) + q * (s * w) + tan * (w * 0.45) - oben * (w * 0.30)
            b.flaeche([punkt(ta), punkt(tb), spitze],
                      [(0.5, ta), (0.5, tb), (u, t + schritt * 0.4)], 'wildnis_farn')
    # Spitze
    q, _ = quer(0.97)
    b.flaeche([punkt(0.97) - q * 0.02, punkt(0.97) + q * 0.02, punkt(1.0) + (p2 - p1).normalized() * 0.03],
              [(0.45, 0.97), (0.55, 0.97), (0.5, 1.0)], 'wildnis_farn')


def farn(name, wedel, laenge, breite, fiedern, saat):
    rng = np.random.default_rng(saat)
    b = Bau()
    a0 = rng.uniform(0, 2 * math.pi)
    for i in range(wedel):
        a = a0 + 2 * math.pi * i / wedel + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0))
        innen = i % 3 == 0                        # jeder dritte Wedel steht steiler und kuerzer
        lang = laenge * (0.78 if innen else 1.0) * rng.uniform(0.9, 1.08)
        _wedel(b, d, lang, (1.05 if innen else 0.80) * rng.uniform(0.9, 1.1),
               (0.35 if innen else 0.72) * rng.uniform(0.85, 1.15), breite, fiedern, rng)
    return b.objekt(name, schweissen=False)


def farne():
    objs = []
    for nr, (wedel, laenge, breite, fiedern) in enumerate(((7, 0.55, 0.10, 7),
                                                          (8, 0.80, 0.13, 8),
                                                          (9, 1.05, 0.16, 8))):
        ob = farn('fern_%d' % (nr + 1), wedel, laenge, breite, fiedern, 80 + nr)
        ob.location = (1.4 * (nr - 1), 0, 0)
        objs.append(ob)
    return objs


# --- Pilze ----------------------------------------------------------------------------

def _pilz(b, x, y, hoehe, hut_r, mat_hut, neigung, drehung, wulst=1.0):
    """Ein Pilz: Stiel (unten dicker), Hut als flache Kuppel mit Unterseite (Lamellen)."""
    stiel_r = hut_r * 0.32
    m = (Matrix.Translation((x, y, 0)) @ Matrix.Rotation(drehung, 4, 'Z')
         @ Matrix.Rotation(neigung, 4, 'X'))
    with trafo(b, m):
        dreh(b, [(stiel_r * 1.25 * wulst, -0.02), (stiel_r * 1.1 * wulst, hoehe * 0.25),
                 (stiel_r * 0.85, hoehe * 0.95)], 'wildnis_pilzstiel', seg=6)
        z = hoehe * 0.9
        # Unterseite (Lamellen, Normale nach unten: Profil von aussen nach innen) und Hut
        dreh(b, [(hut_r, z + hut_r * 0.05), (0.0, z)], 'wildnis_pilzstiel', seg=8)
        dreh(b, [(hut_r, z + hut_r * 0.05), (hut_r * 0.92, z + hut_r * 0.32),
                 (hut_r * 0.62, z + hut_r * 0.58), (0.0, z + hut_r * 0.68)], mat_hut, seg=8)


def pilz_gruppe(name, art, saat):
    rng = np.random.default_rng(saat)
    b = Bau()
    if art == 'braun':          # drei Steinpilze, dick, einer klein
        for (x, y, h, r) in ((0.0, 0.0, 0.26, 0.17), (0.20, 0.10, 0.18, 0.12), (-0.12, 0.16, 0.12, 0.08)):
            _pilz(b, x, y, h, r, 'wildnis_pilzhut', rng.uniform(-0.15, 0.15), rng.uniform(0, 6.3), 1.5)
    elif art == 'rot':          # zwei Fliegenpilze, hoch und schlank
        for (x, y, h, r) in ((0.0, 0.0, 0.36, 0.17), (0.18, -0.12, 0.24, 0.12)):
            _pilz(b, x, y, h, r, 'wildnis_fliegenpilz', rng.uniform(-0.12, 0.12), rng.uniform(0, 6.3))
    else:                       # Hallimasch: Bueschel aus sechs kleinen, schraeg nach aussen
        for i in range(6):
            w = 2 * math.pi * i / 6 + rng.uniform(-0.3, 0.3)
            d = rng.uniform(0.03, 0.10)
            _pilz(b, d * math.cos(w), d * math.sin(w), rng.uniform(0.12, 0.20), rng.uniform(0.06, 0.09),
                  'wildnis_hallimasch', rng.uniform(0.25, 0.5), w + math.pi * 0.5)
    return b.objekt(name, schweissen=False)


def pilze():
    objs = []
    for nr, art in enumerate(('braun', 'rot', 'hallimasch')):
        ob = pilz_gruppe('mushroom_%d' % (nr + 1), art, 90 + nr)
        ob.location = (0.8 * (nr - 1), 0, 0)
        objs.append(ob)
    return objs


# --- Dornbusch ------------------------------------------------------------------------

def _bueschel(b, mitte, r, mat, rng, flach=0.75):
    """Unregelmaessiger Laubballen: sechseckiger Drehkoerper, gestaucht und verzerrt."""
    fx = [rng.uniform(0.8, 1.2) for _ in range(6)]
    with trafo(b, Matrix.Translation(mitte) @ Matrix.Rotation(rng.uniform(0, 6.3), 4, 'Z')):
        dreh(b, [(0.0, -r * flach), (r * 0.8, -r * flach * 0.6), (r, 0.0),
                 (r * 0.75, r * flach * 0.65), (0.0, r * flach)], mat, seg=6,
             verzerr=lambda j: (fx[j], fx[(j + 3) % 6]))


def _ranke(b, start, richtung, laenge, hoch, rng, dornen=5, mat='wildnis_dornranke', dick=0.03,
           spitze=0.11):
    """Gebogene Ranke vom Kern nach aussen und oben, mit Dornen (kleine Spitzen)."""
    d = Vector(richtung).normalized()
    p0 = Vector(start)
    p1 = p0 + d * laenge * 0.35 + Vector((0, 0, hoch))
    p2 = p0 + d * laenge + Vector((0, 0, hoch * rng.uniform(0.3, 0.7)))
    pfad = [_bezier(p0, p1, p2, t) for t in (0.0, 0.33, 0.66, 1.0)]
    rohr(b, pfad, dick, mat, seg=4, enden=False)
    for k in range(dornen):
        t = (k + 0.7) / (dornen + 0.5)
        p = _bezier(p0, p1, p2, t)
        tan = (_bezier(p0, p1, p2, min(t + 0.05, 1.0)) - p).normalized()
        seite = tan.cross(Vector((0, 0, 1)))
        if seite.length < 1e-3:
            seite = Vector((1, 0, 0))
        seite.normalize()
        w = rng.uniform(0, 2 * math.pi)
        aus = (seite * math.cos(w) + tan.cross(seite) * math.sin(w)).normalized()
        q = seite * 0.022
        b.flaeche([p - q, p + q, p + aus * spitze + tan * 0.04], [(0, 0), (1, 0), (0.5, 1)], mat)
    return p2


def dornbusch():
    rng = np.random.default_rng(73)
    b = Bau()
    # Kern: drei grosse, dunkle Laubballen, darum sechs kleinere am Rand
    for (x, y, z, r) in ((0.0, 0.0, 0.62, 0.72), (0.38, 0.22, 0.48, 0.55), (-0.35, -0.25, 0.45, 0.58)):
        _bueschel(b, (x, y, z), r, 'wildnis_dornlaub', rng)
    for i in range(6):
        w = 2 * math.pi * i / 6 + rng.uniform(-0.3, 0.3)
        d = rng.uniform(0.70, 0.88)
        _bueschel(b, (d * math.cos(w), d * math.sin(w), rng.uniform(0.22, 0.35)),
                  rng.uniform(0.30, 0.42), 'wildnis_dornlaub', rng, flach=0.7)
    # Ranken: aus dem Kern ueber den Rand hinaus, einige steil nach oben
    enden = []
    for i in range(14):
        w = 2 * math.pi * i / 14 + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(w), math.sin(w), 0))
        steil = i % 4 == 0
        start = d * 0.25 + Vector((0, 0, 0.05))
        enden.append(_ranke(b, start, d, rng.uniform(0.6, 0.85) if steil else rng.uniform(0.95, 1.25),
                            rng.uniform(1.1, 1.35) if steil else rng.uniform(0.45, 0.75), rng))
    # Rote Beeren in kleinen Trauben an jedem zweiten Rankenende
    for k, e in enumerate(enden):
        if k % 2:
            continue
        for j in range(3):
            o = Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), rng.uniform(-0.06, 0.0)))
            with trafo(b, Matrix.Translation(e + o)):
                dreh(b, [(0.0, -0.035), (0.035, 0.0), (0.0, 0.035)], 'wildnis_beere', seg=4)
    return b.objekt('thorn_bush', schweissen=False)


def magiedorn():
    """Wie dornbusch(), aber gut 2 m hoch: steile Ranken, laengere Dornen, eigene Texturen."""
    rng = np.random.default_rng(79)
    b = Bau()
    laub, ranke, beere = 'wildnis_magielaub', 'wildnis_magieranke', 'wildnis_magiebeere'
    for (x, y, z, r) in ((0.0, 0.0, 1.0, 0.72), (0.38, 0.22, 0.72, 0.55), (-0.35, -0.25, 0.55, 0.58)):
        _bueschel(b, (x, y, z), r, laub, rng, flach=0.95)
    for i in range(6):
        w = 2 * math.pi * i / 6 + rng.uniform(-0.3, 0.3)
        d = rng.uniform(0.70, 0.88)
        _bueschel(b, (d * math.cos(w), d * math.sin(w), rng.uniform(0.25, 0.42)),
                  rng.uniform(0.30, 0.42), laub, rng, flach=0.8)
    enden = []
    for i in range(14):
        w = 2 * math.pi * i / 14 + rng.uniform(-0.2, 0.2)
        d = Vector((math.cos(w), math.sin(w), 0))
        steil = i % 2 == 0
        start = d * 0.25 + Vector((0, 0, 0.05))
        enden.append(_ranke(b, start, d, rng.uniform(0.45, 0.75) if steil else rng.uniform(0.95, 1.25),
                            rng.uniform(2.5, 3.2) if steil else rng.uniform(0.7, 1.1), rng,
                            mat=ranke, dick=0.042, spitze=0.17))
    for k, e in enumerate(enden):
        if k % 2:
            continue
        for j in range(3):
            o = Vector((rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.02)))
            with trafo(b, Matrix.Translation(e + o)):
                dreh(b, [(0.0, -0.05), (0.05, 0.0), (0.0, 0.05)], beere, seg=4)
    return b.objekt('magic_thorn_bush', schweissen=False)


# --- Umgestuerzter Stamm --------------------------------------------------------------

def stamm():
    """Liegt laengs x: Wurzelteller bei x = -1,8, abgebrochenes Ende bei x = +1,85."""
    rng = np.random.default_rng(74)
    b = Bau()
    r0, r1, x0, x1 = 0.30, 0.24, -1.75, 1.85
    r = (r0 + r1) / 2
    z0 = r * 0.82                      # etwas eingesunken
    pfad = [Vector((x0 + (x1 - x0) * t, 0.03 * math.sin(t * 5), z0)) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
    rohr(b, pfad, r, 'rinde', seg=7, enden=False)
    # Moos oben auf dem Stamm: zwei flache Polster ueber den Ruecken
    for t0, t1 in ((0.10, 0.42), (0.52, 0.82)):
        a, c = pfad[0].lerp(pfad[-1], t0), pfad[0].lerp(pfad[-1], t1)
        rm = r + 0.015
        pts = [(math.cos(math.pi * (0.3 + 0.4 * k / 4)) * rm, math.sin(math.pi * (0.3 + 0.4 * k / 4)) * rm)
               for k in range(5)]
        for k in range(4):
            (ya, za), (yb, zb) = pts[k], pts[k + 1]
            poly(b, [(a.x, ya, z0 + za), (c.x, ya, z0 + za), (c.x, yb, z0 + zb), (a.x, yb, z0 + zb)],
                 'moos', (0, (ya + yb) / 2, (za + zb) / 2))
    # Wurzelteller: senkrechte, gezackte Scheibe aus Erde, davor ein paar Wurzeln
    rand = []
    for k in range(10):
        w = 2 * math.pi * k / 10
        rr = rng.uniform(0.62, 0.85)
        rand.append((x0 - 0.05, math.cos(w) * rr, max(z0 + math.sin(w) * rr * 0.9, -0.05)))
    poly(b, rand, 'lehm', (-1, 0, 0))
    poly(b, list(reversed(rand)), 'lehm', (1, 0, 0))
    for k in range(7):
        w = 2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / 7
        rr = rng.uniform(0.55, 0.95)
        spitze = Vector((x0 - 0.05 - rng.uniform(0.1, 0.35), math.cos(w) * rr, max(z0 + math.sin(w) * rr, 0.02)))
        rohr(b, [Vector((x0 - 0.05, math.cos(w) * 0.2, z0 + math.sin(w) * 0.2)), spitze], 0.035, 'rinde', seg=4)
    # Abgebrochenes Ende: Hirnholz mit gezackter Bruchkante
    e = pfad[-1]
    for k in range(7):
        w0, w1 = 2 * math.pi * k / 7, 2 * math.pi * (k + 1) / 7
        zack = rng.uniform(0.04, 0.22)
        b.flaeche([e + Vector((0, math.cos(w0) * r, math.sin(w0) * r)),
                   e + Vector((0, math.cos(w1) * r, math.sin(w1) * r)),
                   e + Vector((zack, math.cos((w0 + w1) / 2) * r * 0.3, math.sin((w0 + w1) / 2) * r * 0.3))],
                  [(0, 0), (1, 0), (0.5, 1)], 'hirnholz')
    # Zwei Aststummel
    for t, w, l in ((0.35, 1.9, 0.45), (0.65, 0.9, 0.35)):
        p = pfad[0].lerp(pfad[-1], t)
        d = Vector((0.3, math.cos(w), math.sin(w))).normalized()
        a = p + d * (r - 0.03)
        rohr(b, [a, a + d * l], 0.05, 'rinde', seg=5)
    return b.objekt('fallen_log', schweissen=False)


auftrag_neu('lagerfeuer', 'decor/campfire.glb', lagerfeuer)
auftrag_neu('sitzstamm', 'decor/log_seat.glb', sitzstamm)
auftrag_neu('farne', 'decor/ferns.glb', farne)
auftrag_neu('pilze', 'decor/mushrooms.glb', pilze)
auftrag_neu('dornbusch', 'decor/thorn_bush.glb', dornbusch)
auftrag_neu('magiedorn', 'decor/magic_thorn_bush.glb', magiedorn)
auftrag_neu('stamm', 'decor/fallen_log.glb', stamm)
