"""Tierzucht (buildings/animal_farm.glb): Endgebaeude des Natur-Zweigs (Kaserne -> Foersterei
-> Tierzucht). Sie verarbeitet angeliefertes Holz zu Fleisch; jedes Stueck gibt einen
befristeten Buff auf die Vermehrungsrate (Spiel folgt, Nutzervorgaben 2026-12-20).

Footprint 7 x 5 (breiter als lang: x = 7, y = 5), Eingang nach -Y. Bei ungerader Breite
liegt die Eingangszelle (Building.entrance_cell_for) mittig vor dem Footprint, also bei
x = 0; dort treffen Hof, Holzlager und Gehegegatter zusammen.

Aufbau (von links nach rechts, wie die Standardkamera es von Sueden sieht):
  - Links eine Scheune aus senkrechten Brettern auf einem Feldsteinsockel, Giebel nach
    Sueden, steiles Strohdach mit Strohkappe am First (stamm_dach), Windbretter an beiden
    Giebeln. Vorn das grosse Scheunentor (dunkle Oeffnung, beide Fluegel flach an die Wand
    geschlagen), darueber die Heuluke mit heraushaengendem Heu. Hinten rechts auf dem Dach
    ein kleiner Feldsteinkamin (Wohnteil des Hirten).
  - Davor ein freier Hof aus Spaenen: hier setzt das Spiel die Holzstapel des Holzlagers
    (bis 25 Holz, fuenf Plaetze HOLZ_PLAETZE), das Modell selbst hat keinen Holzstapel.
  - Rechts vorn das Fleischlager: Fleischgestell unter einem schmalen Strohvordach, zehn
    Schinken an einer Stange (eigene Knoten meat_01 .. meat_10, Nummer = Fuellreihenfolge,
    von links nach rechts). Das Spiel blendet so viele ein, wie auf Lager sind.
  - Dahinter rechts ein Gehege aus Pfaehlen und zwei Riegeln, vorn links ein geschlossenes
    Gatter mit Strebe (Torpfosten mit bemalten Kappen, stamm_pfosten). Boden: helle Streu.
    Hinten ein Futtertrog voll Heu und ein Heuhaufen, hinten links ein Kletterbaum.
  - Im Gehege ein Hirsch mit Geweih, zwei Rehe und zwei Affen (einer auf dem Kletterbaum,
    einer auf einem Zaunpfahl). Jedes Tier ist ein eigener Knoten (tier_hirsch_1,
    tier_reh_1, 2, tier_affe_1, 2) mit Ursprung unter dem Tier (am Boden bzw. auf der
    Sitzflaeche), Blickrichtung lokal +X, in Ruhelage. So kann das Spiel jedes einzeln
    drehen, wippen oder versetzen, ohne einen Drehpunkt zu kennen.
    Arbeitsanimation (seit 2026-12-21): Hals und Kopf von Hirsch und Rehen sind ein
    Kindknoten <tier>_kopf mit Ursprung im Halsgelenk (HALS_GELENK); eine Drehung um die
    Querachse senkt das Maul zum Boden (Grasen). Der Schwanz von Affe 2 ist der Kindknoten
    tier_affe_2_schwanz mit Ursprung an der Wurzel (schwingt um die Laengsachse). Affe 1
    huepft: das Spiel hebt den ganzen Knoten, nichts liegt unter seinem Ursprung.
    Schlaf (Pause, kein Betrieb): neben jedem Tier ein Knoten <tier>_schlaf, liegend bzw.
    eingerollt, an einem passenden Platz (Affe 2 im Heuhaufen, Affe 1 auf der Plattform).
    Das Spiel zeigt entweder das wache Tier oder seinen Schlafknoten.
    Zerfall: Shader und Splitter rechnen je Netz im Netzraum (building_decay.gdshaderinc,
    BuildingSkeleton._sample_surface), die Splitter setzen sie mit global_transform in die
    Welt. Ein Knoten mit eigenem Ursprung zerfaellt deshalb genauso mit.

Farbmarker: Rundschild stamm_hufeisen (Hufeisen, offen nach oben) vorn an den Windbrettern
unter dem First, am Giebel hinten und an beiden Laengswaenden; dazu stamm_dach am First und
stamm_pfosten an den beiden Gatterpfosten.

Arbeitseffekte: Rauch aus dem Kamin, Heu (blatt in Heufarbe) ueber dem Trog, Staub im
Gehege. Innenskelett nur fuer die Scheune; Zaun, Trog, Heu, Gestell, Fleisch und Tiere
zerfallen mit der Huelle.
"""
from gebaeude_bauen import *
import gebaeude_bauen as G

M = 'animal_farm'


# --- Stammeszeichen: Hufeisen ---------------------------------------------------------

def zeichen_hufeisen():
    """Hufeisen, offen nach oben (Gluecksbringer), mit sechs Nagelloechern."""
    cy = 0.02
    r = np.sqrt(ZX ** 2 + (ZY - cy) ** 2)
    ring = (r > 0.27) & (r < 0.58)
    th = np.degrees(np.arctan2(ZX, ZY - cy))          # 0 = oben
    schuh = ring & (np.abs(th) > 34)
    loch = np.zeros_like(schuh)
    for a in (-128, -96, -64, 64, 96, 128):
        hx, hy = 0.425 * math.sin(math.radians(a)), cy + 0.425 * math.cos(math.radians(a))
        loch |= ((ZX - hx) ** 2 + (ZY - hy) ** 2) < 0.05 ** 2
    return schuh & ~loch


zeichen_neu('stamm_hufeisen', zeichen_hufeisen)


# --- Texturen -------------------------------------------------------------------------

def tex_rehfell(rng):
    """Rehfell: warmes Rotbraun, feines Haar laengs, ein paar hellere Stellen."""
    col = np.ones((N, N, 3)) * farbe(156, 92, 50)
    col *= (1 + 0.10 * fbm(rng, 4, 3) + 0.06 * rausch(rng, 120, 20))[..., None]
    return mische(col, farbe(196, 140, 88), glatt(0.9, 1.9, rausch(rng, 5)) * 0.35)


def tex_affenfell(rng):
    """Affenfell: dunkles Schokoladenbraun, zottig."""
    col = np.ones((N, N, 3)) * farbe(84, 56, 38)
    col *= (1 + 0.12 * rausch(rng, 40) + 0.10 * rausch(rng, 140, 30))[..., None]
    return col


def tex_affengesicht(rng):
    """Gesicht und Ohren der Affen: helles Hautbeige."""
    col = np.ones((N, N, 3)) * farbe(226, 186, 146)
    return col * (1 + 0.05 * rausch(rng, 30))[..., None]


def tex_geweih(rng):
    """Geweih (und Spiegel der Rehe): helles Knochenbeige mit Rillen."""
    col = np.ones((N, N, 3)) * farbe(214, 196, 160)
    return col * (1 + 0.10 * rausch(rng, 6, 80))[..., None]


def tex_fleisch(rng):
    """Geraeucherter Schinken: kraeftiges Rot mit hellen Fettadern, Kruste etwas dunkler."""
    col = np.ones((N, N, 3)) * farbe(178, 74, 54)
    col *= (1 + 0.10 * fbm(rng, 4, 3))[..., None]
    col = mische(col, farbe(236, 208, 178), glatt(1.5, 2.1, rausch(rng, 14)) * 0.8)
    return mische(col, farbe(120, 52, 36), glatt(0.6, 1.6, fbm(rng, 3, 3)) * 0.4)


def tex_streu(rng):
    """Gehegeboden: helle Streu (Stroh und trockenes Laub) auf Erde, ein paar Hufspuren.
    Hell, damit die rotbraunen Rehe und dunklen Affen davor stehen."""
    col = np.ones((N, N, 3)) * farbe(176, 152, 102)
    col *= (1 + 0.10 * fbm(rng, 4, 4))[..., None]
    col = mische(col, farbe(130, 106, 74), glatt(0.5, 1.5, fbm(rng, 3, 3)) * 0.5)
    for _ in range(14):
        cx, cy = rng.random(2)
        dx = np.minimum(np.abs(XX - cx), 1 - np.abs(XX - cx))
        dy = np.minimum(np.abs(YY - cy), 1 - np.abs(YY - cy))
        col = mische(col, farbe(98, 76, 54), glatt(0.018, 0.010, np.sqrt(dx ** 2 + (dy * 1.5) ** 2)) * 0.8)
    col = mische(col, farbe(214, 190, 122), glatt(1.8, 2.6, rausch(rng, 120, 8)) * 0.8)
    col = mische(col, farbe(206, 182, 114), glatt(1.8, 2.6, rausch(rng, 8, 120)) * 0.8)
    return col


def tex_heu(rng):
    """Heu: goldene Halme kreuz und quer, gruenliche Stellen, Schatten zwischen Buescheln."""
    col = np.ones((N, N, 3)) * farbe(200, 170, 96)
    col *= (1 + 0.16 * rausch(rng, 90, 6) + 0.12 * rausch(rng, 6, 90))[..., None]
    col = mische(col, farbe(150, 150, 78), glatt(0.5, 1.6, fbm(rng, 3, 3)) * 0.35)
    col *= (0.80 + 0.20 * glatt(-1.0, 1.0, rausch(rng, 20)))[..., None]
    return col


textur_neu('tierfarm_rehfell', tex_rehfell, kachel_m=0.6, beidseitig=True)
textur_neu('tierfarm_affenfell', tex_affenfell, kachel_m=0.4)
textur_neu('tierfarm_affengesicht', tex_affengesicht, kachel_m=0.3, beidseitig=True)
textur_neu('tierfarm_geweih', tex_geweih, kachel_m=0.3, beidseitig=True)
textur_neu('tierfarm_fleisch', tex_fleisch, kachel_m=0.3)
textur_neu('tierfarm_streu', tex_streu, kachel_m=1.6)
textur_neu('tierfarm_heu', tex_heu, kachel_m=0.8, beidseitig=True)


# --- Bauteile -------------------------------------------------------------------------

def kantholz(b, a, c, w, h=None, mat='balken', enden=True):
    """Vierkantbalken von a nach c (nicht senkrecht nach unten); Maserung laengs."""
    a, c = Vector(a), Vector(c)
    d = c - a
    h = h or w
    m = Matrix.Translation(a) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    ecken = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2), (-w / 2, -h / 2)]
    with trafo(b, m):
        wand(b, ecken, 0.0, d.length, mat)
        if enden:
            poly(b, [(x, y, d.length) for x, y in ecken[:4]], mat, (0, 0, 1))
            poly(b, [(x, y, 0.0) for x, y in ecken[:4]], mat, (0, 0, -1))


def schild(b, ort, r, richtung):
    scheibe(b, ort, r, 'stamm_hufeisen', richtung, seg=10, uv_rund=True)


def _koerper(b, profil, mitte_z, mat, seg=6, quer=1.0):
    """Drehkoerper entlang X (Profil [(r, x), ...] von hinten nach vorn), quer = Breite
    im Verhaeltnis zur Hoehe; eine flache Seite liegt oben und unten."""
    m = (Matrix.Translation((0.0, 0.0, mitte_z)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')
         @ Matrix.Diagonal((1.0, quer, 1.0, 1.0)))
    with trafo(b, m):
        dreh(b, profil, mat, seg=seg, a0=math.pi / seg, a1=math.pi / seg + 2 * math.pi, deckel=None)


def glied(b, pfad, radien, mat, seg=6, enden=(True, True)):
    """Geschlossener Schlauch entlang pfad (Hals, Kopf, Arme, Beine, Schwanz). radien je
    Punkt: r oder (r_oben, r_seite); r = 0 laeuft spitz zu. enden: Deckel am Anfang / Ende.
    Ring-Ecke 0 liegt oben (Welt-z, bei senkrechtem Pfad +x), die Flaechen zeigen nach aussen."""
    P = [Vector(p) for p in pfad]
    R = [(r, r) if not isinstance(r, (tuple, list)) else tuple(r) for r in radien]
    n = len(P)
    T = [(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized() for i in range(n)]
    ringe = []
    for i in range(n):
        a = Vector((0, 0, 1)) if abs(T[i].z) < 0.95 else Vector((1, 0, 0))
        nn = (a - T[i] * a.dot(T[i])).normalized()
        bb = T[i].cross(nn)
        ringe.append([P[i] + nn * (R[i][0] * math.cos(2 * math.pi * k / seg))
                      + bb * (R[i][1] * math.sin(2 * math.pi * k / seg)) for k in range(seg)])
    t = kachel(mat)
    s = 0.0
    umfang = 2 * math.pi * max(max(r) for r in R)
    for i in range(n - 1):
        l = (P[i + 1] - P[i]).length
        for k in range(seg):
            k1 = (k + 1) % seg
            u0, u1 = k / seg * umfang / t, (k + 1) / seg * umfang / t
            v0, v1 = s / t, (s + l) / t
            if max(R[i + 1]) < 1e-6:
                b.flaeche([ringe[i][k], ringe[i][k1], P[i + 1]], [(u0, v0), (u1, v0), (u0, v1)], mat)
            elif max(R[i]) < 1e-6:
                b.flaeche([P[i], ringe[i + 1][k1], ringe[i + 1][k]], [(u0, v0), (u1, v1), (u0, v1)], mat)
            else:
                b.flaeche([ringe[i][k], ringe[i][k1], ringe[i + 1][k1], ringe[i + 1][k]],
                          [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], mat)
        s += l
    if enden[0] and max(R[0]) > 1e-6:
        poly(b, ringe[0], mat, -T[0])
    if enden[1] and max(R[-1]) > 1e-6:
        poly(b, ringe[-1], mat, T[-1])


# --- Hirsch und Reh -------------------------------------------------------------------
# Masse bei s = 1 (Reh 0,84-fach). Hals und Kopf haengen am Halsgelenk HALS_GELENK (im
# Brustkorb): stehend sind sie ein eigener Knoten <tier>_kopf mit Ursprung dort, eine
# Drehung um die Querachse senkt das Maul zum Boden (Grasen, Winkel GRASEN_GRAD).
HALS_GELENK = (0.30, 0.0, 0.58)
HALS_WINKEL, HALS_LANG = 55.0, 0.50     # Hals in Ruhe: Grad ueber der Waagerechten, Laenge
KOPF_NICK = 10.0                        # Kopf in Ruhe leicht gesenkt (Grad)
REH_S = 0.84


def _hirsch_rumpf(b, mitte_z, beine):
    """Rumpf (geschlossener Drehkoerper), heller Spiegel, Stummelschwanz; beine: stehend
    vier schlanke Laeufe, sonst nichts (liegend baut _hirsch_schlaf sie selbst)."""
    _koerper(b, [(0.0, -0.42), (0.16, -0.36), (0.20, -0.08), (0.19, 0.18), (0.14, 0.36), (0.0, 0.42)],
             mitte_z, 'tierfarm_rehfell', quer=0.78)
    dz = mitte_z - 0.66
    poly(b, [(-0.40, -0.05, 0.78 + dz), (-0.40, 0.05, 0.78 + dz), (-0.45, 0.0, 0.64 + dz)], 'tierfarm_geweih',
         (-1, 0, 0))
    glied(b, [(-0.38, 0.0, 0.76 + dz), (-0.47, 0.0, 0.72 + dz)], [(0.035, 0.03), 0.0], 'tierfarm_rehfell', seg=4)
    if beine:
        for lx in (-0.26, 0.24):
            for ly in (-0.085, 0.085):
                pfosten(b, lx, ly, 0.0, 0.52, 0.06, 'tierfarm_rehfell')


def _hirsch_kopf(b, geweih, ohren_an=True):
    """Kopf im eigenen Rahmen: Ursprung am Halsende (Hinterkopf unten), Maul nach +X.
    Kopf als Schlauch mit Achtecken: Hinterkopf, Augen, schmales Maul (etwas tiefer)."""
    glied(b, [(-0.03, 0.0, 0.035), (0.08, 0.0, 0.045), (0.27, 0.0, 0.0)],
          [(0.06, 0.05), (0.07, 0.06), (0.035, 0.032)], 'tierfarm_rehfell', seg=6)
    for q in (-1, 1):
        spitze = (-0.07, q * 0.17, 0.20) if ohren_an else (-0.16, q * 0.13, 0.10)
        poly(b, [(0.03, q * 0.035, 0.095), spitze, (0.06, q * 0.11, 0.14 if ohren_an else 0.10)],
             'tierfarm_rehfell', (0, 0, 1))
    if geweih:
        for q in (-1, 1):
            for kette in (((0.02, 0.035, 0.09), (-0.02, 0.15, 0.33), (-0.08, 0.23, 0.55)),
                          ((-0.01, 0.13, 0.28), (0.11, 0.18, 0.41)),
                          ((-0.06, 0.21, 0.49), (0.03, 0.31, 0.64))):
                for a, c in zip(kette, kette[1:]):
                    kantholz(b, (a[0], q * a[1], a[2]), (c[0], q * c[1], c[2]), 0.045, mat='tierfarm_geweih',
                             enden=False)


def _hals(b, gelenk, ende):
    """Hals vom Gelenk (im Brustkorb, etwas dahinter beginnend) bis an den Hinterkopf."""
    g, e = Vector(gelenk), Vector(ende)
    d = (e - g).normalized()
    glied(b, [g - d * 0.05, e], [(0.09, 0.065), (0.06, 0.052)], 'tierfarm_rehfell', seg=6)


def _hals_kopf(b, geweih):
    """Hals und Kopf stehend, in Modellmassen (s = 1): vom HALS_GELENK schraeg hoch."""
    w = math.radians(HALS_WINKEL)
    g = Vector(HALS_GELENK)
    ende = g + Vector((math.cos(w), 0.0, math.sin(w))) * HALS_LANG
    _hals(b, g, ende)
    with trafo(b, Matrix.Translation(ende) @ Matrix.Rotation(math.radians(KOPF_NICK), 4, 'Y')):
        _hirsch_kopf(b, geweih)


def hirsch(b, s=1.0, geweih=True):
    """Hirsch (mit Geweih) bzw. Reh (s kleiner, ohne Geweih), stehend: schlanker Rumpf,
    vier duenne Beine, heller Spiegel. Hals und Kopf gehen in einen eigenen Knoten
    (Rueckgabe: [(Endung, Bau, Gelenk)]). Bei s = 1: Schulter 0,83 m, Ohren bis 1,20 m,
    Geweih bis 1,64 m; Grasen (Maul 3 cm ueber dem Boden) bei 87,7 Grad."""
    k = Bau()
    with trafo(b, Matrix.Scale(s, 4)):
        _hirsch_rumpf(b, 0.66, True)
    with trafo(k, Matrix.Scale(s, 4)):
        _hals_kopf(k, geweih)
    return [('_kopf', k, Vector(HALS_GELENK) * s)]


def reh(b):
    return hirsch(b, s=REH_S, geweih=False)


def _hirsch_schlaf(b, s=1.0, geweih=True):
    """Liegender, schlafender Hirsch bzw. Reh: Rumpf am Boden, Vorderlaeufe untergeschlagen
    (Spitzen schauen vorn heraus), ein Hinterlauf seitlich nach vorn, der Hals lang nach
    vorn, Kopf mit dem Kinn auf dem Boden, Ohren angelegt."""
    with trafo(b, Matrix.Scale(s, 4)):
        _hirsch_rumpf(b, 0.20, False)
        for q in (-1, 1):
            glied(b, [(0.16, q * 0.07, 0.05), (0.44, q * 0.075, 0.035)], [0.035, 0.028], 'tierfarm_rehfell', seg=4,
                  enden=(False, True))
        glied(b, [(-0.30, 0.10, 0.07), (-0.10, 0.17, 0.045), (0.12, 0.18, 0.035)], [0.05, 0.035, 0.028],
              'tierfarm_rehfell', seg=4)
        ende = Vector((0.66, 0.07, 0.07))
        _hals(b, (0.28, 0.0, 0.22), ende)
        with trafo(b, Matrix.Translation(ende) @ Matrix.Rotation(math.radians(14), 4, 'Z')
                   @ Matrix.Rotation(math.radians(-4), 4, 'Y')):
            _hirsch_kopf(b, geweih, ohren_an=False)
    return []


def hirsch_schlaf(b):
    return _hirsch_schlaf(b)


def reh_schlaf(b):
    return _hirsch_schlaf(b, s=REH_S, geweih=False)


# --- Affen ------------------------------------------------------------------------------
AFFE_S = 1.3
SCHWANZ_WURZEL = (-0.075, 0.0, 0.05)     # Affe 2: Ursprung des Schwanzknotens (s = 1)


def _affe_kopf(b, mitte):
    """Runder Kopf, helles Gesicht mit vorstehender Schnauze, Henkelohren."""
    cx, cy, cz = mitte
    with trafo(b, Matrix.Translation(mitte)):
        dreh(b, [(0.0, -0.09), (0.08, -0.04), (0.08, 0.035), (0.0, 0.09)], 'tierfarm_affenfell',
             seg=6, a0=math.pi / 6, a1=math.pi / 6 + 2 * math.pi)
    scheibe(b, (cx + 0.083, cy, cz + 0.02), 0.05, 'tierfarm_affengesicht', (1, 0, 0), seg=6)
    glied(b, [(cx + 0.05, cy, cz - 0.03), (cx + 0.125, cy, cz - 0.035)], [(0.04, 0.045), (0.03, 0.035)],
          'tierfarm_affengesicht', seg=5, enden=(False, True))
    for q in (-1, 1):
        scheibe(b, (cx - 0.01, cy + q * 0.09, cz + 0.01), 0.036, 'tierfarm_affengesicht', (0.5, q, 0), seg=5)


def affe(b, s=AFFE_S, schwanz='liegt'):
    """Sitzender Affe, Gesicht nach +X, alle Teile geschlossen: schlanker Rumpf, runder
    Kopf mit hellem Gesicht, Schnauze und Henkelohren, Arme auf den Knien, Knie hoch,
    Fuesse nach vorn. schwanz = 'liegt': Schwanz eingerollt auf der Sitzflaeche;
    'haengt': haengt seitlich herab (eigener Knoten _schwanz, Ursprung an der Wurzel).
    Bei s = 1,3 sitzend 0,61 m hoch; nichts liegt unter dem Ursprung."""
    teile = []
    with trafo(b, Matrix.Scale(s, 4)):
        with trafo(b, Matrix.Diagonal((0.85, 1.0, 1.0, 1.0))):
            dreh(b, [(0.085, 0.0), (0.11, 0.10), (0.08, 0.24), (0.0, 0.31)],
                 'tierfarm_affenfell', seg=6, deckel='unten')
        _affe_kopf(b, (0.02, 0.0, 0.38))
        for q in (-1, 1):
            glied(b, [(0.0, q * 0.09, 0.25), (0.14, q * 0.08, 0.13)], [0.027, 0.022], 'tierfarm_affenfell', seg=5)
            glied(b, [(0.0, q * 0.055, 0.06), (0.13, q * 0.075, 0.12), (0.235, q * 0.07, 0.03)],
                  [0.04, 0.03, 0.02], 'tierfarm_affenfell', seg=5)
    if schwanz == 'liegt':
        with trafo(b, Matrix.Scale(s, 4)):
            glied(b, [SCHWANZ_WURZEL, (-0.15, 0.04, 0.025), (-0.15, 0.13, 0.022), (-0.07, 0.165, 0.02),
                      (0.0, 0.13, 0.02)], [0.024, 0.022, 0.02, 0.017, 0.0], 'tierfarm_affenfell', seg=5)
    else:
        k = Bau()
        with trafo(k, Matrix.Scale(s, 4)):
            glied(k, [SCHWANZ_WURZEL, (-0.12, 0.08, 0.035), (-0.13, 0.15, -0.04), (-0.125, 0.155, -0.15),
                      (-0.10, 0.15, -0.24), (-0.06, 0.14, -0.25)], [0.024, 0.022, 0.02, 0.018, 0.016, 0.0],
                  'tierfarm_affenfell', seg=5)
        teile.append(('_schwanz', k, Vector(SCHWANZ_WURZEL) * s))
    return teile


def affe_kletterbaum(b):
    return affe(b, schwanz='liegt')


def affe_zaun(b):
    return affe(b, schwanz='haengt')


def affe_schlaf(b, s=AFFE_S):
    """Schlafender Affe, eingerollt auf der Seite: laenglicher Rumpf, der Kopf an den Bauch
    gezogen (Gesicht schaut nach unten vorn), die Fuesse am Bauch, der Schwanz einmal um
    den Koerper gelegt. Kopf nach +X, bei s = 1,3 gut 0,6 m lang, 0,24 m hoch."""
    with trafo(b, Matrix.Scale(s, 4)):
        with trafo(b, Matrix.Translation((-0.02, 0.0, 0.08)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')
                   @ Matrix.Diagonal((0.82, 1.0, 1.0, 1.0))):
            dreh(b, [(0.0, -0.15), (0.08, -0.11), (0.10, 0.0), (0.065, 0.11), (0.0, 0.14)],
                 'tierfarm_affenfell', seg=6, a0=math.pi / 6, a1=math.pi / 6 + 2 * math.pi)
        with trafo(b, Matrix.Translation((0.15, -0.035, 0.075))):
            dreh(b, [(0.0, -0.075), (0.07, -0.035), (0.07, 0.03), (0.0, 0.075)],
                 'tierfarm_affenfell', seg=6, a0=math.pi / 6, a1=math.pi / 6 + 2 * math.pi)
        scheibe(b, (0.205, -0.085, 0.05), 0.045, 'tierfarm_affengesicht', (0.7, -0.6, -0.35), seg=6)
        scheibe(b, (0.135, 0.03, 0.13), 0.03, 'tierfarm_affengesicht', (0, 0.6, 0.8), seg=6)
        for dz in (0.03, 0.075):
            glied(b, [(0.0, -0.07, dz), (0.10, -0.095, dz - 0.005)], [0.026, 0.02], 'tierfarm_affenfell', seg=5)
        glied(b, [(-0.15, 0.0, 0.05), (-0.19, -0.10, 0.024), (-0.06, -0.17, 0.02), (0.12, -0.155, 0.02),
                  (0.23, -0.09, 0.02), (0.26, -0.02, 0.02)], [0.024, 0.022, 0.02, 0.018, 0.015, 0.0],
              'tierfarm_affenfell', seg=5)
    return []


TIER_GLATT = 75      # Knickwinkel, bis zu dem die Tiere weich schattiert werden (rundlich)
KLETTER = (0.22, 1.58, 1.31)     # Kletterbaum: Ort und Hoehe der Plattform (Sitzflaeche Affe 1)
ZAUN_Z = 0.82                    # Oberkante der Zaunpfaehle (Sitzflaeche Affe 2)
HEU = (2.84, 1.72)               # Heuhaufen (Spitze 0,58 m): Schlafplatz von Affe 2
TIERE = (   # Knoten, Bauform, Ort (x, y, z), Blickrichtung in Grad (0 = +X, 90 = nach Norden)
    ('tier_hirsch_1', hirsch, (2.15, 0.20, 0.0), 165),
    ('tier_reh_1', reh, (0.80, -0.45, 0.0), 20),
    ('tier_reh_2', reh, (1.30, 1.22, 0.0), 90),       # frisst am Trog
    ('tier_affe_1', affe_kletterbaum, KLETTER, -65),  # auf dem Kletterbaum
    ('tier_affe_2', affe_zaun, (3.30, 0.55, ZAUN_Z), -90),    # auf einem Zaunpfahl, Blick zur Kamera
    # Schlafend (Spiel zeigt entweder das wache Tier oder <tier>_schlaf)
    ('tier_hirsch_1_schlaf', hirsch_schlaf, (2.15, 0.20, 0.0), 165),
    ('tier_reh_1_schlaf', reh_schlaf, (0.80, -0.45, 0.0), 20),
    ('tier_reh_2_schlaf', reh_schlaf, (1.38, 1.15, 0.0), 185),     # vor dem Trog, Kopf nach Westen
    ('tier_affe_1_schlaf', affe_schlaf, KLETTER, 45),               # auf der Plattform, diagonal
    ('tier_affe_2_schlaf', affe_schlaf, (HEU[0], HEU[1], 0.50), -20),   # im Heuhaufen eingekuschelt
)


def _tier(name, form, ort, blick):
    t = Bau()
    teile = form(t) or []
    ob = t.objekt(name)
    ob.data.set_sharp_from_angle(angle=math.radians(TIER_GLATT))
    ob.matrix_world = Matrix.Translation(ort) @ Matrix.Rotation(math.radians(blick), 4, 'Z')
    kinder = []
    for endung, k, gelenk in teile:
        kob = k.objekt(name + endung)
        kob.data.transform(Matrix.Translation(-gelenk))
        kob.data.set_sharp_from_angle(angle=math.radians(TIER_GLATT))
        kob.parent = ob
        kob.matrix_parent_inverse = Matrix.Identity(4)
        kob.matrix_basis = Matrix.Translation(gelenk)
        kinder.append(kob)
    bpy.context.view_layer.update()       # matrix_world der Kinder fuer masse() und Vorschau
    return [ob] + kinder


def _fleisch(name, ort, drehung):
    """Ein Schinken, haengt mit dem Ursprung an der Stange (Ursprung = Aufhaengepunkt)."""
    t = Bau()
    dreh(t, [(0.045, 0.0), (0.11, -0.15), (0.0, -0.36)], 'tierfarm_fleisch', seg=5, deckel='oben')
    ob = t.objekt(name)
    ob.data.set_sharp_from_angle(angle=math.radians(TIER_GLATT))
    ob.matrix_world = Matrix.Translation(ort) @ Matrix.Rotation(drehung, 4, 'Z')
    return ob


# =============================================================================
# Tierzucht  (Footprint 7 x 5, Eingang -Y)
# =============================================================================

# Scheune
XL, XR = -3.28, -0.78          # Laengswaende
XC = (XL + XR) / 2             # First
YV, YH = -0.75, 2.20           # Giebel vorn / hinten
SOCKEL = 0.30
ZF = 3.55                      # Firsthoehe
TRAUFE = 1.45                  # halbe Dachbreite (Ueberstand 0,20 m)
ZT = 1.70                      # Traufhoehe
NEIG = (ZF - ZT) / TRAUFE
DY0, DY1 = -0.98, 2.42         # Dach vorn / hinten
ZW = ZF - NEIG * (XC - XL) - 0.012   # Oberkante der Laengswaende
TOR = (XC - 0.62, XC + 0.62, 1.62)     # Scheunentor: links, rechts, Hoehe
KX, KY = XC + 0.65, 1.60       # Kamin

# Gehege
PX0, PX1, PY0, PY1 = -0.25, 3.30, -1.10, 2.20
GATTER = (0.0, 0.90)           # Torpfosten

# Fleischlager: Gestell vorn rechts, zehn Schinken an der Stange (Fuellreihenfolge links -> rechts)
FX0, FX1, FY = 1.05, 3.38, -1.72      # Pfosten links / rechts, Stange
FZ = 1.25                             # Hoehe der Stange (Aufhaengepunkt)
FLEISCH_X = [1.22 + 0.22 * i for i in range(10)]

# Holzlager: freie Plaetze fuer die Holzstapel des Spiels (Blender x, y; im Spiel x, z = -y)
HOLZ_PLAETZE = [(-0.40, -1.95), (-1.25, -1.95), (-2.10, -1.95), (-2.95, -1.95), (-2.95, -1.25)]


def dach_z(dx):
    return ZF - NEIG * abs(dx)


def tierfarm():
    b = Bau()
    _scheune(b)
    _hof(b)
    _fleischlager(b)
    _pferch(b)
    _skelett()
    fleisch = [_fleisch('meat_%02d' % (i + 1), (x, FY, FZ), (0.35 if i % 2 else -0.25))
               for i, x in enumerate(FLEISCH_X)]
    return [b.objekt(M)] + [ob for t in TIERE for ob in _tier(*t)] + fleisch


def _scheune(b):
    # Feldsteinsockel und Bretterwaende, Giebeldreiecke
    rand = [(XL, YV), (XR, YV), (XR, YH), (XL, YH), (XL, YV)]
    wand(b, rand, 0.0, SOCKEL, 'stein')
    wand(b, rand, SOCKEL, ZW, 'bretter')
    zg = ZF - 0.02
    for y, r in ((YV, -1), (YH, 1)):
        poly(b, [(XL, y, ZW), (XR, y, ZW), (XC, y, zg)], 'bretter', (0, r, 0))
    # Eckpfosten
    for x in (XL, XR):
        for y in (YV, YH):
            pfosten(b, x, y, 0.0, ZW, 0.14, 'balken')

    # Scheunentor: dunkle Oeffnung, Rahmen, beide Fluegel ganz aufgeschlagen (172 Grad, liegen
    # fast an der Wand, damit die Holzstapel davor Platz haben)
    tl, tr, th = TOR
    poly(b, [(tl, YV - 0.008, 0.0), (tr, YV - 0.008, 0.0), (tr, YV - 0.008, th), (tl, YV - 0.008, th)],
         'dunkel', (0, -1, 0))
    for x in (tl - 0.05, tr + 0.05):
        pfosten(b, x, YV - 0.04, SOCKEL, th + 0.02, 0.10, 'balken')
    kantholz(b, (tl - 0.12, YV - 0.05, th + 0.06), (tr + 0.12, YV - 0.05, th + 0.06), 0.10, 0.12)
    w = math.radians(172)
    fl = (tr - tl) / 2 - 0.02
    for hx, s in ((tl, 1), (tr, -1)):
        ex, ey = hx + s * fl * math.cos(w), YV - 0.03 - fl * math.sin(w)
        poly(b, [(hx, YV - 0.03, 0.02), (ex, ey, 0.02), (ex, ey, th - 0.04), (hx, YV - 0.03, th - 0.04)],
             'bretter', (s * math.sin(w), -s * math.cos(w), 0))

    # Heuluke im Giebel, Heu haengt heraus
    lx0, lx1, lz0, lz1 = XC - 0.26, XC + 0.26, 2.40, 2.78
    poly(b, [(lx0, YV - 0.008, lz0), (lx1, YV - 0.008, lz0), (lx1, YV - 0.008, lz1), (lx0, YV - 0.008, lz1)],
         'dunkel', (0, -1, 0))
    poly(b, [(lx0 + 0.03, YV - 0.01, lz0 + 0.02), (lx1 - 0.03, YV - 0.01, lz0 + 0.02),
             (lx1 - 0.07, YV - 0.20, lz0 - 0.10), (lx0 + 0.06, YV - 0.20, lz0 - 0.10)], 'tierfarm_heu', (0, 0, 1))
    kantholz(b, (lx0 - 0.06, YV - 0.03, lz1 + 0.04), (lx1 + 0.06, YV - 0.03, lz1 + 0.04), 0.07, 0.08)

    # Strohdach mit Strohkappe am First, Windbretter an beiden Giebeln
    dach = [(0.0, ZF), (TRAUFE, ZT)]
    with trafo(b, Matrix.Translation((XC, 0.0, 0.0))):
        dach_first(b, dach, DY0, DY1, mat='stroh', first_m=0.34)
    for y, r in ((DY0 - 0.004, -1), (DY1 + 0.004, 1)):
        for sx in (-1, 1):
            poly(b, [(XC, y, ZF + 0.03), (XC + sx * TRAUFE, y, ZT + 0.03),
                     (XC + sx * TRAUFE, y, ZT - 0.10), (XC, y, ZF - 0.10)], 'balken', (0, r, 0))

    # Kamin aus Feldstein auf der hinteren rechten Dachflaeche (Wohnteil), dunkler Schlund
    kz = 4.00
    k = 0.19
    ecken = [(KX - k, KY - k), (KX + k, KY - k), (KX + k, KY + k), (KX - k, KY + k), (KX - k, KY - k)]
    wand(b, ecken, dach_z(KX - k - XC) - 0.10, kz, 'stein')
    poly(b, [(x, y, kz) for x, y in ecken[:4]], 'dunkel', (0, 0, 1))
    effekt(M, 'rauch', (KX, KY, kz + 0.05), staerke=0.6)

    # Stammeszeichen: vorn an den Windbrettern unter dem First (vor dem Dachueberstand,
    # wie an der Foersterei; an der Giebelwand verdeckten Heuluke und Torsturz es aus der
    # Spielkamera halb), Giebel hinten, beide Laengswaende
    schild(b, (XC, DY0 - 0.03, 3.02), 0.30, (0, -1, 0))
    schild(b, (XC, YH + 0.02, 1.95), 0.32, (0, 1, 0))
    schild(b, (XL - 0.02, 0.75, 1.20), 0.30, (-1, 0, 0))
    schild(b, (XR + 0.02, 1.25, 1.30), 0.30, (1, 0, 0))


def _hof(b):
    # Hof aus Spaenen ueber die ganze Front (Holzlager, Weg zum Gatter, Fleischgestell) und
    # vor dem Scheunentor. Keine Bauteile auf HOLZ_PLAETZE: dort setzt das Spiel die Stapel.
    poly(b, [(-3.38, -2.38, 0.012), (3.38, -2.38, 0.012), (3.38, -1.14, 0.012), (-3.38, -1.14, 0.012)],
         'spaene', (0, 0, 1))
    poly(b, [(-3.38, -1.14, 0.012), (-0.52, -1.14, 0.012), (-0.58, -0.74, 0.012), (-3.38, -0.74, 0.012)],
         'spaene', (0, 0, 1))


def _fleischlager(b):
    """Fleischgestell unter einem schmalen Strohvordach: zwei Pfosten, Stange fuer die
    Schinken (Knoten meat_01 .. meat_10), Pfette unter dem Dach, zwei Kopfbaender. Das Dach
    beginnt erst ueber der Stange und reicht nach hinten: ragte es nach vorn, verdeckte es
    die Schinken aus der Spielkamera (55 Grad) fast ganz (erste Fassung)."""
    zd0, zd1, yd0, yd1 = 1.86, 1.70, FY - 0.03, FY + 0.50
    zp = zd0 + (zd1 - zd0) * (FY - yd0) / (yd1 - yd0) - 0.02
    for x in (FX0, FX1):
        pfosten(b, x, FY, 0.0, zp, 0.10, 'balken')
    kantholz(b, (FX0 - 0.05, FY, FZ), (FX1 + 0.05, FY, FZ), 0.06, enden=False)
    kantholz(b, (FX0 - 0.08, FY, zp - 0.04), (FX1 + 0.08, FY, zp - 0.04), 0.08, enden=False)
    for x, s in ((FX0, 1), (FX1, -1)):
        kantholz(b, (x, FY, zp - 0.40), (x + s * 0.32, FY, zp - 0.06), 0.06, enden=False)
    poly(b, [(FX0 - 0.12, yd0, zd0), (FX1 + 0.06, yd0, zd0), (FX1 + 0.06, yd1, zd1), (FX0 - 0.12, yd1, zd1)],
         'stroh', (0, 0.3, 1))


def _pferch(b):
    # Boden: helle Streu
    poly(b, [(PX0 + 0.04, PY0 + 0.04, 0.012), (PX1 - 0.04, PY0 + 0.04, 0.012),
             (PX1 - 0.04, PY1 - 0.04, 0.012), (PX0 + 0.04, PY1 - 0.04, 0.012)], 'tierfarm_streu', (0, 0, 1))
    effekt(M, 'staub', (1.60, 0.10, 0.10), staerke=0.6)

    # Pfaehle mit Deckel, die Torpfosten hoeher mit bemalter Kappe
    pfaehle = [(PX0, PY0), (PX1, PY0), (2.10, PY0), (PX1, 0.55), (PX1, PY1),
               (2.10, PY1), (0.85, PY1), (PX0, PY1), (PX0, 0.55)]
    zp, wp = ZAUN_Z, 0.10
    for x, y in pfaehle:
        pfosten(b, x, y, 0.0, zp, wp, 'balken')
        poly(b, [(x - wp / 2, y - wp / 2, zp), (x + wp / 2, y - wp / 2, zp), (x + wp / 2, y + wp / 2, zp),
                 (x - wp / 2, y + wp / 2, zp)], 'balken', (0, 0, 1))
    for x in GATTER:
        pfosten(b, x, PY0, 0.0, zp, 0.12, 'balken')
        pfosten(b, x, PY0, zp, zp + 0.16, 0.12, 'stamm_pfosten')
        poly(b, [(x - 0.06, PY0 - 0.06, zp + 0.16), (x + 0.06, PY0 - 0.06, zp + 0.16),
                 (x + 0.06, PY0 + 0.06, zp + 0.16), (x - 0.06, PY0 + 0.06, zp + 0.16)], 'stamm_pfosten', (0, 0, 1))

    # Zwei Riegel ringsum, vorn bis an die Torpfosten
    laeufe = [((PX0, PY0), (GATTER[0], PY0)), ((GATTER[1], PY0), (PX1, PY0)), ((PX1, PY0), (PX1, PY1)),
              ((PX1, PY1), (PX0, PY1)), ((PX0, PY1), (PX0, PY0))]
    for (xa, ya), (xc, yc) in laeufe:
        for z in (0.36, 0.68):
            kantholz(b, (xa, ya, z), (xc, yc, z), 0.06, 0.08, enden=False)

    # Gatter: Rahmen mit Mittelholm und Strebe, geschlossen
    g0, g1 = GATTER[0] + 0.07, GATTER[1] - 0.07
    yg = PY0
    for z in (0.24, 0.70):
        kantholz(b, (g0, yg, z), (g1, yg, z), 0.05, 0.08, enden=False)
    for x in (g0 + 0.03, g1 - 0.03, (g0 + g1) / 2):
        kantholz(b, (x, yg, 0.20), (x, yg, 0.74), 0.05, 0.05, enden=False)
    kantholz(b, (g0 + 0.04, yg, 0.26), (g1 - 0.04, yg, 0.68), 0.05, 0.05, enden=False)

    # Futtertrog hinten im Gehege, voll Heu
    tx, ty, tw, td, tz = 1.40, 1.86, 1.30, 0.34, 0.30
    r = [(tx - tw / 2, ty - td / 2), (tx + tw / 2, ty - td / 2), (tx + tw / 2, ty + td / 2),
         (tx - tw / 2, ty + td / 2)]
    wand(b, r + r[:1], 0.0, tz, 'balken')
    poly(b, [(x, y, tz) for x, y in r], 'tierfarm_heu', (0, 0, 1))
    effekt(M, 'blatt', (tx, ty, 0.50), staerke=0.7, farbe=(0.86, 0.74, 0.38))

    # Heuhaufen hinten rechts im Gehege
    rng = np.random.default_rng(57)
    rauh = [(1 + rng.uniform(-0.08, 0.08), 1 + rng.uniform(-0.08, 0.08)) for _ in range(7)]
    with trafo(b, Matrix.Translation((2.84, 1.72, 0.0))):
        dreh(b, [(0.42, 0.0), (0.38, 0.26), (0.24, 0.48), (0.0, 0.58)], 'tierfarm_heu', seg=7,
             verzerr=lambda j: rauh[j % 7])

    # Kletterbaum hinten links: Stamm, Plattform (Sitz von tier_affe_1), ein Aststummel
    kx, ky, kz = KLETTER
    pfosten(b, kx, ky, 0.0, kz - 0.06, 0.14, 'rinde')
    w = 0.26
    r = [(kx - w, ky - w), (kx + w, ky - w), (kx + w, ky + w), (kx - w, ky + w)]
    wand(b, r + r[:1], kz - 0.06, kz, 'bretter')
    poly(b, [(x, y, kz) for x, y in r], 'bretter', (0, 0, 1))
    kantholz(b, (kx, ky, 0.70), (kx + 0.34, ky - 0.10, 0.92), 0.07, mat='rinde', enden=False)


def _skelett():
    """Innenskelett der Scheune: Schwellen auf dem Sockel, Eck-, Bund- und Torpfosten (je
    Geschoss geteilt), Rahm unter der Traufe, Zange in der Mitte, drei Sparrenpaare in zwei
    Stuecken, First, Koenigspfosten in beiden Giebeln."""
    sk = Skelett()
    E = 0.13
    xl, xr, yv, yh = XL + E, XR - E, YV + E, YH - E
    ym = (yv + yh) / 2
    off = 0.15 * math.hypot(1.0, NEIG)

    def innen(x):
        return dach_z(x - XC) - off

    z_s = SOCKEL + 0.08
    z_r = innen(xl) - 0.02
    z_f = innen(XC)
    xk = 0.50                                   # Sparrenstoss, vom First aus
    for x, y in ((xl, yv), (xr, yv), (xr, yh), (xl, yh), (xl, ym), (xr, ym),
                 (TOR[0] - 0.12, yv), (TOR[1] + 0.12, yv)):
        sk.kette([(x, y, 0.0), (x, y, z_s), (x, y, z_r)])
    # Schwellen (vorn nur bis an die Torpfosten) und Rahm
    sk.kette([(TOR[1] + 0.12, yv, z_s), (xr, yv, z_s), (xr, yh, z_s), (xl, yh, z_s), (xl, yv, z_s),
              (TOR[0] - 0.12, yv, z_s)])
    sk.kette([(xl, yv, z_r), (xr, yv, z_r), (xr, yh, z_r), (xl, yh, z_r), (xl, yv, z_r)])
    sk.balken_neu((xl, ym, z_r), (xr, ym, z_r))          # Zange
    for y in (yv, ym, yh):
        for x in (xl, xr):
            xm = XC + (xk if x > XC else -xk)
            sk.kette([(x, y, z_r), (xm, y, innen(xm)), (XC, y, z_f)])
    sk.kette([(XC, yv, z_f), (XC, ym, z_f), (XC, yh, z_f)])
    for y in (yv, yh):
        sk.balken_neu((XC, y, z_r), (XC, y, z_f))
    SKELETTE[M] = sk


auftrag_neu('tier', 'buildings/animal_farm.glb', tierfarm, footprint=(7, 5))
