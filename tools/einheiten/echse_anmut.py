# -*- coding: utf-8 -*-
"""Stolze Drachenmaid (Einheit drachenmaid_anmut): neue Variante neben echse_natur.py, seit 2026-12-23.

Vorgabe des Auftraggebers nach dem Ansehen im Kampagnenmenue: Brust nach hinten geneigt, die Schultern von der Seite ueber
dem Schwanzansatz, noch staerkeres Hohlkreuz, der Hals gleicht aus; Halsansatz und Material naeher an die Vorlagenbilder.

Die Datei laedt echse_natur.py in den eigenen Namensraum und ueberschreibt danach nur, was anders ist. echse_natur.py
und die Fassung im Spiel bleiben, wie sie sind.
"""
import os as _os

_NATUR = _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), 'echse_natur.py')
with open(_NATUR, encoding='utf-8') as _f:
    exec(compile(_f.read(), _NATUR, 'exec'), globals())

# =============================================================================
# Farben: Platten fast schwarz mit heller Kante, Haut hell und gelbgruen, dazwischen sattes Gruen
# =============================================================================

FARBEN = dict(FARBEN, **{
    'en_grund': '#A7BC5E', 'en_hell': '#D6DD9C', 'en_tief': '#2B8433', 'en_fuge': '#3B5A26',
    'en_platte': '#2A3330', 'en_kante': '#9DAE9C', 'en_dorn': '#1A1E22'})

# =============================================================================
# Masse: der Rumpf schwingt schon in der Ruhelage, die Schultern sitzen hinten und fallen ab, der Hals ist laenger im Bogen
# =============================================================================

RUMPF = [                   # (z, halbe Breite, halbe Tiefe, Mitte y)
    (0.862, 0.046, 0.052, 0.012), (0.900, 0.104, 0.082, 0.014), (0.950, 0.143, 0.099, 0.016), (1.000, 0.155, 0.101, 0.014),
    (1.050, 0.141, 0.092, 0.006), (1.105, 0.110, 0.077, -0.006), (1.165, 0.086, 0.067, -0.016), (1.215, 0.083, 0.068, -0.018),
    (1.270, 0.097, 0.080, -0.014), (1.325, 0.113, 0.091, -0.008), (1.375, 0.116, 0.086, 0.002), (1.415, 0.102, 0.071, 0.014),
    (1.445, 0.076, 0.058, 0.026), (1.470, 0.054, 0.050, 0.034)]
HALS = [                    # (y, z, Radius): unten breit, oben im Bogen nach vorn zum Kopf
    (0.026, 1.405, 0.060), (0.040, 1.455, 0.0545), (0.052, 1.515, 0.0480), (0.056, 1.580, 0.0440), (0.049, 1.640, 0.0425),
    (0.030, 1.692, 0.0405), (0.004, 1.724, 0.0360)]
SCHULTER = V(0.130, 0.038, 1.394)
KOPF_ORT = V(0.0, -0.030, 1.700)


def hals_feld(p):
    d = pfad(p, [(V(0, y, z), r) for y, z, r in HALS])
    return weich_min(d, pfad(p, [(V(0.024, 0.000, 1.640), 0.0130), (V(0.022, 0.001, 1.560), 0.0125), (V(0.014, -0.026, 1.440), 0.0095)]), 0.018)


def rumpf_feld(p):
    x, y, z = p
    rx, ry, cy = (tab(RUMPF, z, k) for k in (1, 2, 3))
    g = ((np.abs(x) / rx) ** 2.25 + (np.abs(y - cy) / ry) ** 2.25 + 1e-9) ** (1 / 2.25)
    d = (g - 1) * np.minimum(rx, ry)
    d = weich_max(d, np.maximum(RUMPF[0][0] - z, z - RUMPF[-1][0]), 0.012)
    d = weich_min(d, ei(p, (0.048, -0.056, 1.338), (0.054, 0.042, 0.058)), 0.032)            # Brust, flach
    d = weich_min(d, ei(p, (0.072, 0.058, 0.985), (0.084, 0.080, 0.092)), 0.030)             # Gesaess
    d = weich_min(d, ei(p, (0.058, 0.070, 1.350), (0.044, 0.026, 0.068)), 0.032)             # Schulterblatt
    # Nackenmuskel: vom Hals in einem Schwung auf die Schulter
    d = weich_min(d, kegel(p, V(0.010, 0.048, 1.500), SCHULTER + V(-0.012, 0.004, 0.000), 0.040, 0.032), 0.050)
    d = weich_min(d, kegel(p, V(0.014, -0.026, 1.432), V(0.108, 0.012, 1.412), 0.010, 0.012), 0.028)        # Schluesselbein
    return d


# =============================================================================
# Haut: Schuppen als weiche Buckel statt gezeichneter Fugen, Hals, Schultern und Armbeugen fast glatt
# =============================================================================

def haut_schuppen(ob):
    co, no, q, rand, g, ton = zellen(ob, groesse_koerper, 7)
    b = bereiche(q)
    x, y, z = q.T
    n = len(q)
    ober = (1 - b['arm']) * (1 - b['schwanz']) * (1 - b['bein'])
    vorn = st(0.55, -0.45, no[:, 1])
    kehle = st(1.360, 1.425, z) * (1 - b['arm']) * np.maximum(vorn, st(1.44, 1.38, z))
    fleck = rauschen(q[:, 0] * 14, q[:, 1] * 14, q[:, 2] * 14, 3)
    fein = rauschen(q[:, 0] * 45 + 9, q[:, 1] * 45, q[:, 2] * 45, 3)
    c = np.tile(lin('grund'), (n, 1))
    # sattes Gruen dort, wo die Vorlage orange ist: zwischen den Platten, Schenkel vorn und innen, Knie, Lauf, Fuesse, Ellbogen
    tief = 1.0 * ober * st(1.400, 1.350, z) * (0.55 + 0.45 * st(0.80, 0.10, no[:, 1]))
    tief = tief + b['bein'] * np.maximum(0.95 * st(0.95, 0.30, b['ub']) * st(0.45, -0.45, no[:, 1] + 0.75 * no[:, 0]), 0.85 * st(2.10, 3.0, b['ub']))
    tief = tief + b['bein'] * 0.60 * np.exp(-((b['ub'] - 1.0) / 0.12) ** 2) + b['bein'] * 0.40 * np.exp(-((b['ub'] - 2.0) / 0.10) ** 2)
    tief = tief + b['arm'] * (0.55 * st(2.0, 2.7, b['ua']) + 0.50 * np.exp(-((b['ua'] - 1.0) / 0.14) ** 2) + 0.35 * st(0.35, 0.12, b['ua']))
    c = mische(c, lin('tief'), np.clip(tief + 0.14 * fleck, 0, 1))
    hell = 1.0 * kehle + b['arm'] * 0.60 * st(2.0, 0.5, b['ua']) * (1 - 0.7 * np.exp(-((b['ua'] - 1.0) / 0.16) ** 2))
    hell = hell + b['bein'] * 0.35 * st(0.2, 0.9, no[:, 1]) * st(1.9, 0.6, b['ub'])
    t = np.minimum(b['us'], len(SCHWANZ) - 1.001)
    tang = np.array([list(schwanz_punkt(k + 0.5)[1]) for k in range(len(SCHWANZ) - 1)])[t.astype(int)]
    unten = no[:, 1] * tang[:, 2] - no[:, 2] * tang[:, 1]
    hell = hell + b['schwanz'] * 0.80 * st(-0.35, 0.55, unten)
    c = mische(c, lin('hell'), np.clip(hell, 0, 1))
    # wie stark die Schuppen hervortreten: glatt an Kehle, Schultern und Armbeugen, auf den Armen in Inseln
    insel = st(-0.25, 0.30, fleck)
    glatt = np.clip(1.0 - 0.90 * kehle, 0, 1)
    glatt = glatt * (1 - b['arm'] * st(1.95, 1.6, b['ua']) * (0.70 * (1 - insel)))
    c = c * (1.0 + 0.11 * ton * glatt)[:, None]
    kuppe = st(0.02, 0.36, rand / g)
    c = c * (0.90 + 0.20 * kuppe * glatt + 0.10 * (1 - glatt) + 0.05 * fein)[:, None]
    fuge = np.clip(g * 0.10, 0.0009, 0.0020)
    c = mische(c, c * lin('fuge') / lin('fuge').max() * 0.55, 0.60 * glatt * (1 - st(0.3, 1.7, rand / fuge)))
    # Kehle: feine Querfalten, zwei laengs laufende Sehnen etwas dunkler
    c = c * (1.0 - 0.07 * kehle * st(0.3, 1.0, np.sin(z * 2 * math.pi / 0.017 + 7 * np.abs(x) + 2 * fein)))[:, None]
    f, innen, vorn_ = (np.array(a) for a in hand_achsen(1))
    nq = no.copy()
    nq[:, 0] *= np.sign(co[:, 0] + 1e-9)
    ruecken = st(-0.2, 0.35, -(nq @ innen))
    for pk, _, _ in finger_punkte():
        for a, r in pk[2:]:
            weg = np.linalg.norm(q - np.array(a), axis=1)
            c = mische(c, lin('platte'), 0.95 * ruecken * st(r * 1.50, r * 1.15, weg))
    c = mische(c, lin('fuge') * 0.8, 0.8 * st(0.010, 0.003, z))
    woelb = g * np.where(b['schwanz'] > 0, 0.125, np.where(b['bein'] > 0, 0.120, 0.105)) * glatt
    hub = woelb * (np.sqrt(st(0.0, 0.42, rand / g)) - 0.6) * (1 + 0.35 * ton)
    hub = np.where(co[:, 2] < 0.002, 0.0, hub)
    co = co + no * hub[:, None]
    co[:, 2] = np.maximum(co[:, 2], 0.0)
    ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    ob.data.update()
    attribute(ob, c)


# =============================================================================
# Panzer: breite dunkle Klingen, die sich ueberlappen; nur die Kante ist hell
# =============================================================================

T_QUER = (-1.0, -0.95, -0.80, -0.62, -0.45, -0.28, -0.13, 0.0, 0.13, 0.28, 0.45, 0.62, 0.80, 0.95, 1.0)


def _korn(p, m):
    q = [np.array([c * m]) for c in p]
    return float(rauschen(q[0], q[1], q[2], 3)[0])


def plattenrelief(s, t, p):
    """Narbiges Leder: flache Laengsrillen, die zur Spitze auslaufen, und eine unruhige Oberflaeche."""
    return 0.00055 * math.cos(t * 6 * math.pi) * min(1.0, 3 * s) * (1 - 0.5 * s) + 0.0011 * _korn(p, 95.0)


def plattenfarbe(g, k_, s, t, ton, p):
    a = abs(t)
    hell = max(0.55 if a > 0.99 else (0.16 if a > 0.9 else 0.0), 0.50 * max(0.0, s - 0.93) / 0.07, 0.20 * max(0.0, 1 - 6 * a))
    matt = 1.0 + 0.45 * _korn(p, 60.0) + 0.10 * math.cos(t * 6 * math.pi)
    return (g + (k_ - g) * hell * 0.60) * ton * (0.55 + 0.80 * s) * matt


def panzer_bauen(koerper, kopf):
    P = Panzer(koerper, kopf)

    def rumpf(grad, z):
        w = math.radians(grad)
        return P.strahl(V(0, float(tab(RUMPF, z, 3)), z), V(math.sin(w), -math.cos(w), 0))

    # Brust und Rippen: vom Brustbein im Bogen zur Seite, breit und spitz auslaufend
    for z0, z1, grad, br in ((1.388, 1.398, 58, 0.0225), (1.358, 1.384, 72, 0.0255), (1.324, 1.362, 84, 0.0260), (1.288, 1.336, 98, 0.0255),
                             (1.252, 1.304, 104, 0.0240), (1.216, 1.268, 102, 0.0230), (1.180, 1.232, 96, 0.0220), (1.144, 1.194, 92, 0.0215),
                             (1.108, 1.156, 94, 0.0215)):
        bahn = [rumpf(2 + (grad - 2) * t, z0 + (z1 - z0) * t ** 1.25) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        P.platte(bahn, br, -Z, BLATT, heben=(0.0030, 0.0055), quer=0.0100, kiel=0.0042, ns=17)
    for z0, z1, grad, br in ((1.062, 1.116, 112, 0.0235), (1.020, 1.080, 122, 0.0265), (0.974, 1.040, 112, 0.0250), (0.932, 0.996, 80, 0.0195)):
        bahn = [rumpf(4 + (grad - 4) * t, z0 + (z1 - z0) * t ** 1.1) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        P.platte(bahn, br, -Z, BLATT, heben=(0.0030, 0.0055), quer=0.0105, kiel=0.0042, ns=17)
    for z, br, lang in ((1.388, 0.0105, 0.042), (1.355, 0.0120, 0.042), (1.322, 0.0140, 0.044), (1.289, 0.0175, 0.046), (1.256, 0.0230, 0.048),
                        (1.222, 0.0285, 0.049), (1.188, 0.0320, 0.049), (1.154, 0.0340, 0.049), (1.120, 0.0355, 0.049), (1.086, 0.0370, 0.050),
                        (1.050, 0.0375, 0.052), (1.014, 0.0360, 0.052)):
        P.platte([rumpf(0, z), rumpf(0, z - lang / 2), rumpf(0, z - lang)], br, X, SCHILD, heben=(0.0070, 0.0130), zunge=0.38, kiel=0.0036, ns=10, beide=False)
    P.platte([rumpf(0, z) for z in (0.984, 0.950, 0.916, 0.888)], 0.0340, X, [(0, 0.8), (0.2, 1.0), (0.6, 0.74), (0.9, 0.24), (1, 0.05)],
             heben=(0.0065, 0.0095), kiel=0.0032, ns=12, beide=False)
    # Ruecken: breite Schilde vom Hinterkopf ueber den ganzen Nacken bis auf den Schwanz
    kette = [(P.strahl(V(0, y, z), V(0, 1, 0.12)), b) for y, z, b in ((-0.038, 1.765, 0.024), (0.004, 1.724, 0.0330), (0.040, 1.665, 0.0400), (0.055, 1.595, 0.0430), (0.053, 1.525, 0.0470))]
    kette += [(rumpf(180, z), b) for z, b in ((1.455, 0.052), (1.390, 0.052), (1.320, 0.048), (1.250, 0.043), (1.180, 0.042), (1.110, 0.048), (1.060, 0.056))]
    for t in (1.0, 1.6, 2.2, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0):
        m, tang, r = schwanz_punkt(t)
        kette.append((P.strahl(m, V(0, -tang.z, tang.y)), min(0.078, r * 1.30)))
    pts, lage = kurve([a for a, _ in kette], 14)
    weg = np.concatenate([[0], np.cumsum([(b - a).length for a, b in zip(pts, pts[1:])])])
    br_an = np.interp(lage, range(len(kette)), [b for _, b in kette])

    def an(w):
        i = min(int(np.searchsorted(weg, w, 'right')) - 1, len(pts) - 2)
        return pts[i].lerp(pts[i + 1], float((w - weg[i]) / max(1e-6, weg[i + 1] - weg[i])))
    w = 0.0
    while w < weg[-1] - 0.03:
        b = float(np.interp(w, weg, br_an))
        schritt = 0.024 + 0.30 * b
        lang = min(schritt * 1.45, weg[-1] - w)
        P.platte([an(w), an(w + lang / 2), an(w + lang)], b, X, SCHILD, heben=(0.0015, 0.0085), zunge=0.24, kiel=0.0030, ns=9, beide=False)
        w += schritt
    # Schultern: gefiedertes Blatt vom Nacken bis auf den Oberarm, darueber zwei kleinere
    schulter, ellbogen, hand, d, f = arm_punkte(1)
    P.platte([P.haut(a)[0] for a in (V(0.040, 0.096, 1.440), V(0.078, 0.090, 1.440), V(0.116, 0.078, 1.428), V(0.156, 0.062, 1.402), schulter + d * 0.120 + V(0.022, 0.014, 0.022))],
             0.0400, -Y, [(0, 0.5), (0.25, 0.8), (0.55, 1.0), (0.78, 0.66), (0.93, 0.24), (1, 0.03)], heben=(0.0010, 0.0065), kiel=0.0045, ns=17)
    P.platte([P.haut(a)[0] for a in (V(0.034, 0.090, 1.474), V(0.062, 0.078, 1.468), V(0.094, 0.064, 1.452), V(0.136, 0.046, 1.428))],
             0.0270, -Y, BLATT, heben=(0.0020, 0.0075), kiel=0.0035, ns=14)
    P.platte([P.haut(a)[0] for a in (V(0.030, 0.084, 1.506), V(0.048, 0.070, 1.492), V(0.072, 0.056, 1.474), V(0.100, 0.044, 1.456))],
             0.0190, -Y, BLATT, heben=(0.0025, 0.0080), kiel=0.0030, ns=12)
    # Oberschenkel: acht breite Schilde vorn aussen
    for i in range(8):
        u0, lang = 0.115 + 0.102 * i, 0.150
        w = math.radians(31 - 1.2 * i)
        r = V(math.sin(w), -math.cos(w), 0)
        bahn = [P.strahl(bein_achse(u0 + lang * t), r) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, (0.050, 0.062, 0.0680, 0.0690, 0.0680, 0.063, 0.056, 0.046)[i], X, SCHILD, heben=(0.0020, 0.0130), zunge=0.20, kiel=0.0022, ns=10)
    _, innen, vorn = hand_achsen(1)
    for i in range(5):                                      # Unterarm aussen
        a = 0.030 + 0.045 * i
        bahn = [P.strahl(ellbogen + f * (a + 0.062 * t), -innen + Y * 0.35) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, (0.0230, 0.0255, 0.0250, 0.0225, 0.0195)[i], Y, SCHILD, heben=(0.0015, 0.0070), zunge=0.24, kiel=0.0022, ns=9)
    for i in range(6):                                      # Lauf und Zehen
        u0 = 2.40 + 0.098 * i
        bahn = [P.strahl(bein_achse(min(3.0, u0 + 0.135 * t)), V(0.10, -1, 0.10 + 0.5 * max(0, u0 - 2.6))) for t in (0.0, 0.5, 1.0)]
        P.platte(bahn, 0.0230 + 0.0018 * i, X, SCHILD, heben=(0.0010, 0.0056), zunge=0.22, kiel=0.0012, ns=5)
    for i in range(len(ZEHEN)):
        n = 5 if i < 3 else 3
        for j in range(n):
            t0 = 0.02 + 0.92 * j / n
            bahn = [P.strahl(zehe_punkt(i, min(1.0, t0 + 1.28 / n * 0.92 * t)), Z) for t in (0.0, 0.5, 1.0)]
            P.platte(bahn, zehe_dicke(i, t0) * 0.90, X, SCHILD, heben=(0.0008, 0.0044), zunge=0.25, kiel=0.0010, ns=5)
    E.log('  Panzer: %d Platten, %d Punkte' % (P.zahl, len(P.S.pk)))
    return P.S


# =============================================================================
# Skelett und Zusammenbau
# =============================================================================

KNIEDORN = (0.66, 0.74)      # kleiner als in echse_natur.py (Vorgabe)
LENDE, RUECKEN = V(0, -0.010, 1.140), V(0, -0.010, 1.290)       # Drehpunkte des Hohlkreuzes
_skelett_natur = skelett_bauen


def skelett_bauen():
    """Knochen wie echse_natur.py, Wirbelsaeule und Halsansatz in der neuen Linie."""
    ob = _skelett_natur()
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = ob.data.edit_bones
    for name, kopf, ende in (('hips', V(0, 0.010, 1.010), LENDE), ('spine', LENDE, RUECKEN), ('chest', RUECKEN, V(0, 0.034, 1.448)),
                             ('neck', V(0, 0.038, 1.456), KOPF_ORT)):
        eb[name].head, eb[name].tail, eb[name].roll = kopf, ende, 0.0
    for s, e in ((1, '.L'), (-1, '.R')):
        eb['shoulder' + e].head = V(0.030 * s, 0.036, 1.408)
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


RAU = {'koerper_haut': 0.50, 'koerper_platte': 0.50, 'koerper_kamm': 0.32, 'koerper_kragen': 0.42}


def figur_bauen():
    grob = 2.0 if 'grob' in E.ARGS else 1.0
    skelett = skelett_bauen()
    haut = Gewichte(skelett)
    koerper = netz('Koerper', koerper_feld, (0, -0.30, -0.03), (0.76, 0.74, SCHNITT + 0.03), WEITE * grob, lambda c: c[:, 2] > SCHNITT + 0.002)
    kopf = netz('Kopf', kopf_feld, (0, -0.22, SCHNITT - 0.02), (0.10, 0.13, 1.87), WEITE_KOPF * grob, lambda c: c[:, 2] < SCHNITT - 0.002)
    kiefer = netz('Kiefer', kiefer_feld, (0, -0.22, 1.56), (0.08, 0.06, 1.75), WEITE_KOPF * grob)
    panzer = panzer_bauen(koerper, kopf)
    haut_schuppen(koerper)
    kopf_schuppen(kopf, False)
    kopf_schuppen(kiefer, True)
    kamm, kragen = Sammler(), Sammler()
    anbauten(kamm)
    kragen_bauen(kragen)
    haut.binden(koerper, skelett)
    haut.binden(kopf, skelett)
    kiefer.vertex_groups.new(name='jaw').add(list(range(len(kiefer.data.vertices))), 1.0, 'REPLACE')
    E._binden(kiefer, skelett)
    paare = [(koerper, 'koerper_haut'), (kopf, 'koerper_haut'), (kiefer, 'koerper_haut'), (panzer.objekt('Panzer', skelett, haut), 'koerper_platte'),
             (kamm.objekt('Kamm', skelett, haut), 'koerper_kamm'), (kragen.objekt('Kragen', skelett, haut), 'koerper_kragen')]
    for ob, stoff in paare:
        ob.data.polygons.foreach_set('use_smooth', [True] * len(ob.data.polygons))
        ob.data.materials.append(F.punktfarben_material(stoff, RAU[stoff]))
    teile = [ob for ob, _ in paare]
    E.log('  Teile:', ', '.join('%s %d' % (o.name, len(o.data.vertices)) for o in teile))
    atem = Atem('Atem')
    E.FLAMMEN[:] = [atem]
    skelett.hide_render = True
    figur = E.bewegung.Figur(skelett, koerper, arm_punkte, HUEFTE, KNIE, HOCKE, {o.name: o for o in teile + atem.obs})
    figur.nach = [atem_stellen(atem)]
    return figur


def linie_messen(fig, log):
    """Vorgabe: von der Seite liegen die Schultern ueber dem Schwanzansatz, der lange Arm geht hinter dem Schenkel vorbei."""
    ort = lambda n: fig.lage(n).translation
    log('  Seite (cm nach hinten): Schulter %.1f / %.1f, Schwanzansatz %.1f, Huefte %.1f, Kopf %.1f, Hand R %.1f, Knie R %.1f' % tuple(
        100 * ort(n).y for n in ('upper_arm.L', 'upper_arm.R', 'tail1', 'hips', 'head', 'hand.R', 'shin.R')))
