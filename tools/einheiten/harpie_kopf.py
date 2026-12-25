# -*- coding: utf-8 -*-
"""Vogelkopf der Harpie im Kampagnenmenue (seit 2026-12-23, geladen von harpie_fein.py).

Nutzervorgabe 2026-12-23: Schnabel statt Mund und Nase, deutlich mehr Anthro, spitze Ohren wie bei der Lamia. Nach dem
ersten Entwurf (Hakenschnabel im Menschengesicht): ein Amselschnabel und mehr Vogelkopf, der unten ohne Kieferlinie in
den Hals uebergeht.

kopf_feld ersetzt frau.kopf_feld (Augen und Lider bleiben von dort). Der Schnabel besteht aus Ober- und
Unterschnabel entlang zweier Bahnen (OBEN_S, UNTEN_S) im Kopfmass: x zur Seite, f nach vorn, z hoch. gefieder() deckt
Gesicht und Hals mit kleinen Federn, am Haaransatz blau, zum Hals hin groesser."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

import frau as F
from frau import ei, kegel, mische, rauschen, srgb, st, weich_max, weich_min

# (f, z, halbe Hoehe, halbe Breite)
OBEN_S = [(0.046, -0.0125, 0.0185, 0.0230), (0.062, -0.0135, 0.0148, 0.0165), (0.078, -0.0150, 0.0117, 0.0119), (0.096, -0.0170, 0.0092, 0.0088),
          (0.114, -0.0197, 0.0068, 0.0062), (0.130, -0.0230, 0.0045, 0.0041), (0.143, -0.0265, 0.0022, 0.0020), (0.149, -0.0285, 0.0008, 0.0008)]
UNTEN_S = [(0.040, -0.0330, 0.0150, 0.0210), (0.058, -0.0318, 0.0112, 0.0150), (0.076, -0.0302, 0.0084, 0.0108), (0.094, -0.0290, 0.0064, 0.0078),
           (0.112, -0.0285, 0.0047, 0.0054), (0.129, -0.0288, 0.0030, 0.0034), (0.142, -0.0293, 0.0012, 0.0014)]
# Nutzervorgabe 2026-12-23: Schnabel insgesamt 10 % groesser und dazu 10 % breiter. Er waechst vom Ansatz (f, z) aus; ganz
# hinten bleibt er schmaler, sonst stiesse er an die Augenwinkel.
GROSS, BREIT, ANSATZ = 1.10, 1.10, (0.046, -0.0245)


def _groesser(tab):
    return [(ANSATZ[0] + (f - ANSATZ[0]) * GROSS, ANSATZ[1] + (z - ANSATZ[1]) * GROSS, h * GROSS,
             w * float(np.interp(f, (0.046, 0.066), (1.04, GROSS * BREIT)))) for f, z, h, w in tab]


OBEN_S, UNTEN_S = _groesser(OBEN_S), _groesser(UNTEN_S)
WINKEL = 0.0548                 # Schnabelwinkel (f): bis hier reicht die Spalte
LOCH = (0.0102, 0.0930, -0.0096)                # Nasenloch: ganz auf dem Schnabel, vor den Federn
FARBEN = {'horn': '#F2A51E', 'hell': '#FFC64A', 'spitze': '#B8741A', 'kante': '#7A4310', 'loch': '#5A3310', 'schlund': '#6A2A14', 'ring': '#F0A828'}
FEDER = None                    # Form und Toene je Feder fuer eine andere Art, siehe harpie_arten.feder
GEFIEDER = {'hell': '#EFEAE0', 'warm': '#C9B392', 'schaft': '#B5A58D', 'blau': '#3E6BDC'}


def spalt_z(f):
    """Hoehe der Schnabelspalte: vom Winkel erst leicht hoch, dann mit dem Schnabel sanft nach unten."""
    f = ANSATZ[0] + (f - ANSATZ[0]) / GROSS
    return ANSATZ[1] + GROSS * (-ANSATZ[1] + np.interp(f, (0.040, 0.054, 0.070, 0.090, 0.110, 0.130, 0.150), (-0.0300, -0.0278, -0.0250, -0.0240, -0.0248, -0.0268, -0.0292)))


def _bahn(q, tab):
    """Schlauch laengs der Bahn, Querschnitt elliptisch (halbe Hoehe / Breite)."""
    x, f, z = q
    d = None
    fein = np.array([[np.interp(t, np.arange(len(tab)), [r[k] for r in tab]) for k in range(4)] for t in np.linspace(0, len(tab) - 1, 6 * (len(tab) - 1) + 1)])
    kern = np.array([0.25, 0.5, 0.25])
    for _ in range(8):
        fein[1:-1] = kern[0] * fein[:-2] + kern[1] * fein[1:-1] + kern[2] * fein[2:]
    for a, b in zip(fein, fein[1:]):
        df, dz = b[0] - a[0], b[1] - a[1]
        l2 = df * df + dz * dz
        t = np.clip(((f - a[0]) * df + (z - a[1]) * dz) / l2, 0, 1)
        r2 = (f - a[0] - t * df) ** 2 + (z - a[1] - t * dz) ** 2
        h, w = a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
        g = np.sqrt(r2 / h ** 2 + (x / w) ** 2 + 1e-9)
        k = (g - 1) * np.minimum(h, w)
        d = k if d is None else np.minimum(d, k)
    return d


def _nah(fn):
    """Nur um den Schnabel herum rechnen, sonst weit weg: spart fast das ganze Kopfgitter."""
    def feld(q):
        x, f, z = (np.asarray(c) for c in q)
        nah = (f > 0.008) & (x < 0.064) & (z > -0.095) & (z < 0.032)
        d = np.full(x.shape, 9.0, dtype=np.float32)
        if nah.any():
            d[nah] = fn((x[nah], f[nah], z[nah]))
        return d
    return feld


@_nah
def ober_feld(q):
    x, f, z = q
    d = _bahn(q, OBEN_S)
    first = None                                                    # schmaler First auf dem Schnabelruecken
    for a, b in zip(OBEN_S[1:-2], OBEN_S[2:-1]):
        nach = np.array([0.0, b[0] - a[0], b[1] - a[1]])
        nach = nach / np.linalg.norm(nach)
        hoch = (-nach[2], nach[1])
        pa, pb = ((0.0, r[0] + hoch[0] * (r[2] - 0.0026), r[1] + hoch[1] * (r[2] - 0.0026)) for r in (a, b))
        k = kegel(q, pa, pb, 0.0030, 0.0027)
        first = k if first is None else np.minimum(first, k)
    d = weich_min(d, first, 0.004)
    return weich_max(d, spalt_z(f) - z, 0.0012)                     # unten an der Spalte gerade abgeschnitten


@_nah
def unter_feld(q):
    return weich_max(_bahn(q, UNTEN_S), q[2] - spalt_z(q[1]), 0.0012)


def kopf_feld(q, m):
    """Runder Vogelschaedel, das Gesicht laeuft als Kegel in den Schnabel, die Kehle gerade in den Hals."""
    x, f, z = q
    d = ei(q, *m.schaedel)
    d = weich_min(d, ei(q, (0, 0.018, 0.016), (0.0540, 0.0560, 0.0480)), 0.024)                     # Stirn, faellt rund zum Schnabel ab
    d = weich_min(d, kegel(q, (0, 0.012, -0.012), (0, 0.054, -0.020), 0.0530, 0.0240), 0.022)       # Gesichtskegel
    d = weich_min(d, kegel(q, (0, -0.005, -0.026), (0, -0.006, -0.170), 0.0560, 0.0500), 0.034)     # kurzer, dicker Hals, zu den Schultern breiter
    d = weich_min(d, kegel(q, (0, 0.040, -0.032), (0, 0.000, -0.215), 0.0225, 0.0360), 0.034)      # Kehle: schraeg vom Schnabel zur Brust
    d = weich_min(d, kegel(q, (0.014, 0.0660, 0.0150), (0.050, 0.0400, 0.0170), 0.0095, 0.0085), 0.014)     # Brauenkante
    d = F.auge_feld(d, q, m)
    o, u = ober_feld(q), unter_feld(q)
    d = weich_min(d, o, 0.0070)
    d = weich_min(d, u, 0.0070)
    hoehe = 0.0005 + 0.0003 * st(WINKEL, WINKEL + 0.02, f)
    spalt = np.maximum(np.maximum(np.abs(z - spalt_z(f)) - hoehe, WINKEL - f), np.minimum(o, u) - 0.0040)
    hohl = ei(q, (0, 0.0660, -0.0262), (0.0105, 0.0230, 0.0036))
    d = weich_max(d, -np.minimum(spalt, hohl), 0.0007)
    d = weich_max(d, -ei(q, LOCH, (0.0046, 0.0060, 0.0016)), 0.0010)           # Nasenloch: laenglicher Schlitz
    if not m.ohren:
        return d
    return weich_min(d, F._ohr_spitz(q), 0.005)


def kiefer(co, m):
    """Gewicht des Unterschnabels: unter der Spalte 1, darueber 0, am Winkel und zur Kehle hin fliessend."""
    x, f, z = F.kopfmass(co.T, m)
    ax = np.abs(x)
    dz = spalt_z(f) - z
    weich = 1 - st(WINKEL - 0.004, WINKEL + 0.010, f)
    q = (ax, f, z)                                                  # neben dem Schnabel bleibt die Haut zusammen: der Spalt laeuft dort spitz zu
    weich = np.maximum(weich, st(0.0004, 0.0030, np.minimum(ober_feld(q), unter_feld(q))) * (1 - st(WINKEL + 0.014, WINKEL + 0.026, f)))
    halb = 0.5 * weich * (1 - st(0.0, 0.016, np.abs(dz)))
    a = np.where(dz > 0, 1 - halb, halb) * st(0.010, 0.050, f) * st(-0.085, -0.050, z)
    return np.where(ax > 0.045, 0, a)


def _haut_frei(q, m):
    """0 unter Federn, 1 auf Schnabel und Augenring (dort waechst nichts)."""
    u, v, w = F.auge_lokal(q, m)
    auge = np.sqrt((u / (m.lid[0] + 0.0058)) ** 2 + (v / (m.lid[1] + 0.0050)) ** 2)
    auge = np.where(w > 0, auge, 9.0)
    return auge, np.minimum(ober_feld(q), unter_feld(q))


def faerben(rgb, q, no, m):
    """Orangegelber Schnabel und Augenring wie bei der Amsel, der Rest heller Flaum unter den Federn."""
    x, f, z = q
    t = {k: srgb(v) for k, v in FARBEN.items()}
    g = {k: srgb(v) for k, v in GEFIEDER.items()}
    o, u = ober_feld(q), unter_feld(q)
    ohr = 1 - st(0.0, 0.0040, F._ohr_spitz(q))
    flaum = mische(np.broadcast_to(g['warm'], rgb.shape).copy(), g['hell'], 0.5 + 0.5 * rauschen(x * 90, z * 90, f * 90, 8))
    grund = rgb
    rgb = mische(rgb, flaum, (1 - ohr) * st(-0.150, -0.135, z))
    # Augenring; der dunkle Lidrand bleibt stehen
    a, b, w = F.auge_lokal(q, m)
    oben, unten = F.lidkante(a, m)
    ab = np.maximum(np.maximum(b - oben, unten - b), (np.abs(a) - m.lid[0]) * 0.8)
    ring = st(0.0004, 0.0012, ab) * (1 - st(0.0034, 0.0046, ab)) * (w > 0)
    lid = (w > 0) & (ab <= 0.0012)
    rgb = np.where(lid[:, None], grund, rgb)
    rgb = mische(rgb, t['ring'], ring)
    # Schnabel
    s = (1 - st(0.0003, 0.0024, np.minimum(o, u))) * st(0.054, 0.060, f)
    s = np.where(f > 0.095, 1.0, s)                                 # so weit vorn ist nur noch Schnabel
    laengs = np.clip((f - 0.060) / 0.099, 0, 1)
    ton = mische(np.broadcast_to(t['horn'], rgb.shape).copy(), t['spitze'], 0.75 * st(0.72, 1.0, laengs))
    ton = mische(ton, t['hell'], 0.45 * F._glocke(x, 0.0035) * (z > spalt_z(f)) * (1 - laengs))
    ton = mische(ton, t['kante'], 0.50 * F._glocke(z - spalt_z(f), 0.0014))
    rgb = mische(rgb, ton, s)
    loch = ei(q, LOCH, (0.0056, 0.0062, 0.0018)) < 0
    rgb = np.where(loch[:, None], t['loch'], rgb)
    hohl = ei(q, (0, 0.0660, -0.0262), (0.0115, 0.0242, 0.0046)) < 0
    return np.where(hohl[:, None], t['schlund'], rgb)


def gefieder(kopf, m, haaransatz, bis_z, stoff=None, saat=5, verlauf=None, flach=None):
    """Kleine Federn auf Gesicht, Kehle und Hals bis zum Halsband (bis_z in der Welt, oder eine Funktion (p, rng) -> welche bleiben): am Schnabel winzig, nach unten
    groesser, vom Schnabel weg gestrichen. stoff(p) -> Hoehe des Stoffs, ueber dem sie liegen;
    verlauf(p) -> 1 dichtes Gefieder .. 0 Haut: dazwischen kleiner, seltener und hautfarbener; flach(p) -> Faktor auf ihre
    Hoehe, damit sie unter dem Stoff bleiben. Ein Netz mit Farbe je Punkt."""
    rng = np.random.RandomState(saat)
    me = kopf.data
    me.calc_loop_triangles()
    d = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get('vertices', d)
    d = d.reshape(-1, 3)
    co, no = F.punkte(kopf)
    if callable(bis_z):                                             # ganze Haut: nur Kopf und Schultern
        mitte = co[d].mean(axis=1)
        d = d[(mitte[:, 2] > 1.34) & (np.abs(mitte[:, 0]) < 0.24)]
    e = co[d]
    fl = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1)
    n = 100000 if callable(bis_z) else 60000
    wahl = rng.choice(len(d), n, p=fl / fl.sum())
    a, b = rng.rand(n), rng.rand(n)
    a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
    p = e[wahl, 0] * (1 - a - b)[:, None] + e[wahl, 1] * a[:, None] + e[wahl, 2] * b[:, None]
    nr = no[d[wahl]].sum(axis=1)
    nr /= np.linalg.norm(nr, axis=1)[:, None] + 1e-9
    x, f, z = F.kopfmass(p.T, m)
    q = (np.abs(x), f, z)
    auge, schnabel = _haut_frei(q, m)
    grenze = haaransatz(np.arctan2(x, f + 0.010))
    gut = (auge > 1.0) & (schnabel > 0.0030) & (f < 0.085) & (~np.array(m.ohren) | (F._ohr_spitz(q) > 0.0030)) & (z < grenze + 0.012) & (bis_z(p, rng) if callable(bis_z) else p[:, 2] > bis_z)
    p, nr, x, f, z, grenze, auge = (c[gut] for c in (p, nr, x, f, z, grenze, auge))
    weit = np.sqrt(x ** 2 + (f - 0.062) ** 2 + (z + 0.020) ** 2)                        # Abstand vom Schnabelgrund
    mass = np.interp(weit, (0.012, 0.040, 0.080, 0.150, 0.240), (0.0032, 0.0050, 0.0072, 0.0098, 0.0098)) * np.clip(0.55 + 0.45 * (auge - 1) / 0.6, 0.55, 1.0)
    dicht = verlauf(p) if verlauf else np.ones(len(p))
    mass = mass * (0.34 + 0.66 * dicht ** 0.8)
    zelle, behalten = {}, []
    for i in range(len(p)):                                                             # Abstand halten
        k = tuple(int(c) for c in p[i] // 0.010)
        nah = [j for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for j in zelle.get((k[0] + dx, k[1] + dy, k[2] + dz), ())]
        if any(((p[i] - p[j]) ** 2).sum() < mass[i] ** 2 for j in nah):
            continue
        zelle.setdefault(k, []).append(i)
        behalten.append(i)
    if verlauf:
        bleibt = rng.rand(len(p)) < np.clip(1.35 * dicht, 0.0, 1.0)
        behalten = [i for i in behalten if bleibt[i]]
    baum = BVHTree.FromPolygons(co.tolist(), d.tolist(), all_triangles=True)
    t = {k: srgb(v) for k, v in GEFIEDER.items()}
    reihen = ((0.0, 0.45), (0.22, 0.88), (0.48, 1.0), (0.72, 0.84), (0.90, 0.46), (1.0, 0.06))
    pk, fa, vier = [], [], []
    for i in behalten:
        ort, aus = p[i], nr[i]
        weg = np.array([x[i], -(f[i] - 0.075), z[i] + 0.012])
        weg /= np.linalg.norm(weg) + 1e-9
        r = weg + np.array([0.0, 0.35, -0.75 * float(F.st(0.02, 0.09, weit[i]))]) + rng.normal(0, 0.10, 3)
        r -= aus * r.dot(aus)
        r /= np.linalg.norm(r) + 1e-9
        quer = np.cross(aus, r)
        lang, breit = mass[i] * 2.7 * rng.uniform(0.9, 1.15), mass[i] * 0.80
        lang *= 1 + 0.7 * float(F._glocke(p[i, 2] - 1.525, 0.05))       # im Halsstueck laenger: harpie_fein.strecken() staucht es danach
        hebt = 0.0
        if FEDER:
            mal_lang, mal_breit, hebt, t = FEDER(x[i], f[i], z[i], weit[i], rng)
            lang, breit = lang * mal_lang, breit * mal_breit
        blau = float(F.st(-0.042, -0.006, z[i] - grenze[i])) * rng.uniform(0.7, 1.0)
        grund = t['hell'] + (t['warm'] - t['hell']) * min(1.0, rng.uniform(0.0, 0.55) + 0.55 * float(F.st(0.02, 0.05, weit[i]) * (1 - F.st(0.07, 0.11, weit[i]))))
        grund = grund + (t['blau'] * rng.uniform(0.8, 1.15) - grund) * blau
        grund = grund + (srgb(m.haut) - grund) * 0.85 * (1 - float(dicht[i])) ** 1.3
        rand = 1 - float(dicht[i])                      # am Auslauf heller Ansatz, schmal und flach: keine Sprenkel auf der Haut
        breit *= 1 - 0.35 * rand
        start = len(pk)
        for s, w in reihen:
            c, nn, _, _ = baum.find_nearest((ort + r * lang * (s - 0.25)).tolist())
            c, nn = np.array(c), np.array(nn)
            hoch = 0.0004 + 0.0016 * s * lang / 0.020 + (stoff(c) if stoff else 0.0) + hebt * s * s
            if flach:
                hoch *= flach(c)
            for v in (-1, 0, 1):
                pk.append(c + quer * (v * breit * w) + nn * (hoch + (0.10 * breit if v == 0 else -0.12 * breit) * (1 - 0.5 * rand)))
                ton = grund * (0.66 + 0.38 * s + (0.34 - 0.34 * s) * min(1.0, 1.25 * rand))
                fa.append(ton + ((t['schaft'] - ton) * 0.30 * (1 - blau) * (1 - rand) if v == 0 else 0.0))
        for j in range(len(reihen) - 1):
            for v in (0, 1):
                g = start + 3 * j + v
                vier.append((g, g + 1, g + 4, g + 3))
    me = bpy.data.meshes.new('Gesichtsfedern')
    me.from_pydata([tuple(c) for c in pk], [], vier)
    me.polygons.foreach_set('use_smooth', [True] * len(vier))
    ob = bpy.data.objects.new('Gesichtsfedern', me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(F.punktfarben_material('koerper_flaum', 0.75))
    F.farbe_setzen(ob, np.array(fa))
    return ob
