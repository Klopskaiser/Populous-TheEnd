# -*- coding: utf-8 -*-
"""Schlangenkopf der Lamia im Kampagnenmenue (seit 2026-12-24, geladen von lamia_fein.py).

Nutzervorgabe 2026-12-24: schlangenhafter Kopf nach dem Rezept der Harpie, recht flach, aber gross genug fuer den
Menschenoberkoerper; Fangzaehne immer sichtbar.

Wie harpie_kopf.py: kopf_feld ersetzt frau.kopf_feld. Ober- und Unterkopf sind zwei Bahnen (OBEN, UNTEN) im Kopfmass: x zur
Seite, f nach vorn, z hoch. Der Unterkiefer ist schmaler als der Oberkopf, darum haengen die Faenge auch bei
geschlossenem Maul aussen an ihm vorbei."""
import math

import bmesh
import numpy as np

import frau as F
from frau import Y, ei, kegel, mische, rauschen, srgb, st, weich_max, weich_min
from harpie_kopf import _bahn

E = None

# (f, z, halbe Hoehe, halbe Breite)
OBEN = [(-0.072, 0.002, 0.028, 0.040), (-0.048, 0.003, 0.040, 0.069), (-0.018, 0.005, 0.045, 0.083), (0.014, 0.007, 0.044, 0.077),
        (0.045, 0.007, 0.039, 0.062), (0.075, 0.003, 0.031, 0.050), (0.100, -0.002, 0.024, 0.041), (0.119, -0.006, 0.017, 0.031), (0.131, -0.009, 0.010, 0.019)]
UNTEN = [(-0.040, -0.020, 0.026, 0.066), (-0.010, -0.027, 0.025, 0.068), (0.025, -0.031, 0.022, 0.054), (0.058, -0.032, 0.0185, 0.041),
         (0.088, -0.031, 0.0145, 0.031), (0.110, -0.029, 0.0100, 0.0225), (0.122, -0.027, 0.0060, 0.0130)]
WINKEL = 0.004                  # Maulwinkel (f)
LOCH = (0.0175, 0.1235, 0.0010)
GRUBE = (0.0400, 0.0960, 0.0040)                # Waermegrube zwischen Nasenloch und Auge
FANG = [(0.0345, 0.0980, -0.0150, 0.0062), (0.0365, 0.1010, -0.0270, 0.0056), (0.0370, 0.0995, -0.0420, 0.0042), (0.0362, 0.0945, -0.0560, 0.0024), (0.0350, 0.0885, -0.0665, 0.0004)]
SPIEL_FANG = [(a * 1.10, b, -0.012 + (c + 0.015) * 1.55, d * 2.1) for a, b, c, d in FANG]
# Weitere Formteile von kopf_feld; lamia_arten.py tauscht sie fuer andere Kopfformen aus
LEISTE = ((0.0400, 0.0880, 0.0225), (0.0590, 0.0280, 0.0330), 0.0070, 0.0090, 0.012)      # ueber dem Auge: der strenge Blick; None = keine
DRUESE = ((0.0560, -0.0220, -0.0080), (0.0340, 0.0420, 0.0300), 0.018)                    # Giftdruesen: der Kopf wird hinten breit
RINNE = 0.0030                                  # flache Rinne auf dem Scheitel
NACKEN = ((0, -0.0300, -0.0100), (0, -0.0060, -0.1700), 0.0455, 0.0400, 0.026)
WULST = ((0.0340, 0.0985, -0.0135), (0.0098, 0.0125, 0.0105))                             # Lippe ueber dem Fang
KERBE = (0, 0.1330, -0.0185)                    # hier kommt die Zunge heraus
LIPPENGRUBEN = []                               # Python: (f, z) je Grube auf der Oberlippe
SCHILDE = None                                  # Groesse der Schilde auf dem Kopf (Natter), None = kleine Schuppen
TOENE = {'rot': '#B3282D', 'dunkel': '#6E141C', 'rosa': '#F2A7B4', 'rosa_tief': '#DD8799', 'fuge': '#4A0E14', 'maul': '#7E2436', 'schwarz': '#1E0A0C'}


def spalt_z(f):
    """Maulspalte: vorn fast gerade, zum Winkel hin nach oben geschwungen."""
    return np.interp(f, (-0.03, 0.000, 0.020, 0.045, 0.075, 0.105, 0.135), (-0.0060, -0.0125, -0.0190, -0.0225, -0.0218, -0.0190, -0.0175))


def auge_feld(d, q, m):
    """Wie frau.auge_feld, aber ohne die menschliche Augenhoehle."""
    u, v, w = F.auge_lokal(q, m)
    r = np.sqrt(u * u + v * v + w * w)
    oben, unten = F.lidkante(u, m)
    d = weich_min(d, r - (m.auge_r + 0.0024), 0.0060)
    spalt = np.maximum(np.maximum(v - oben, unten - v) * 0.85, -w)
    spalt = np.maximum(spalt, (np.abs(u) - m.lid[0]) * 0.6)
    d = weich_max(d, -spalt, 0.0010)
    return np.maximum(d, -(r - m.auge_r - 0.0002))


def maulhoehle(q):
    """Oben ein Gewoelbe, unten eine Mulde mit zwei Laengswuelsten; hinten der Schlund."""
    d = ei(q, (0, 0.0560, -0.0205), (0.0300, 0.0560, 0.0115))
    d = weich_max(d, -kegel(q, (0.0125, 0.0250, -0.0350), (0.0080, 0.0880, -0.0330), 0.0050, 0.0036), 0.003)
    return weich_min(d, ei(q, (0, 0.0100, -0.0190), (0.0170, 0.0200, 0.0120)), 0.004)


def ober_feld(q):
    return weich_max(_bahn(q, OBEN), np.where(q[1] > WINKEL - 0.02, spalt_z(q[1]) - q[2], -9.0), 0.0025)


def unter_feld(q):
    return weich_max(_bahn(q, UNTEN), q[2] - spalt_z(q[1]), 0.0025)


def kopf_feld(q, m):
    x, f, z = q
    o, u = _bahn(q, OBEN), _bahn(q, UNTEN)
    d = weich_min(o, u, 0.010)
    if LEISTE:
        d = weich_min(d, kegel(q, *LEISTE[:4]), LEISTE[4])
    d = weich_min(d, ei(q, *DRUESE[:2]), DRUESE[2])
    d = d + RINNE * F._glocke(x, 0.011) * st(-0.03, 0.02, f) * (1 - st(0.07, 0.10, f)) * (z > 0)
    d = weich_min(d, kegel(q, *NACKEN[:4]), NACKEN[4])
    d = auge_feld(d, q, m)
    d = weich_min(d, np.maximum(ei(q, *WULST), spalt_z(f) - z), 0.007)                            # Wulst ueber dem Fang
    breit = np.interp(f, [r[0] for r in OBEN], [r[3] for r in OBEN]) + 0.02
    spalt = np.maximum(np.maximum(np.abs(z - spalt_z(f)) - 0.0008, WINKEL - f), x - breit)
    hohl = maulhoehle(q)
    d = weich_max(d, -np.minimum(spalt, hohl), 0.0010)
    d = weich_max(d, -ei(q, KERBE, (0.0060, 0.0120, 0.0034)), 0.0012)                               # Kerbe fuer die Zunge
    d = weich_max(d, -ei(q, LOCH, (0.0028, 0.0040, 0.0024)), 0.0012)
    d = weich_max(d, -ei(q, GRUBE, (0.0060, 0.0050, 0.0038)), 0.0016)
    for gf, gz in LIPPENGRUBEN:
        d = weich_max(d, -ei(q, (float(np.interp(gf, [r[0] for r in OBEN], [r[3] for r in OBEN])) * 0.97, gf, gz), (0.0050, 0.0036, 0.0030)), 0.0012)
    if not m.ohren:
        return d
    return weich_min(d, F._ohr_spitz(q), 0.005)


def kiefer(co, m):
    x, f, z = F.kopfmass(co.T, m)
    dz = spalt_z(f) - z
    band = np.maximum(0.0, WINKEL + 0.006 - f) * 0.75      # um den Maulwinkel dehnt sich die Haut, nach hinten immer weicher
    a = np.where(band <= 0.0, np.where(dz > 0, 1.0, 0.0), st(-band - 1e-5, band + 1e-5, dz))
    kehle = st(-0.150, -0.055, z)                   # die Kehle weicht dem Kiefer aus, sonst steckt er bei weit offenem Maul im Hals
    return a * st(-0.030, 0.012, f) * np.maximum(st(-0.085, -0.060, z), kehle)


def farbe(rgb, q, no, m):
    return rgb                  # gefaerbt wird erst mit den Schuppen


SCHEITEL_PLUS = 0.0                             # um so viel liegt der Scheitel hoeher als bei der Viper: der Haaransatz geht vorn mit
HAARGRUND = 0.0                                 # um so viel beginnt die Haarfarbe auf der Haut hinten hoeher als der Haaransatz (hochgebundenes Haar deckt den Rand nicht)


def haaransatz(psi):
    return SCHEITEL_PLUS * np.interp(np.abs(psi), [0.0, 1.0, 2.3], [1.0, 0.75, 0.0]) + np.interp(np.abs(psi), [0.0, 0.5, 1.0, 1.4, 1.8, 2.3, math.pi], [0.047, 0.043, 0.030, 0.016, 0.000, -0.024, -0.036])


def scheitel(m, n, rng, f_von=0.006, f_bis=-0.070, weg=0.0012):
    f = np.linspace(f_von, f_bis, n) + rng.uniform(-0.001, 0.001, n)
    x = np.where(np.arange(n) % 2 == 0, 1, -1) * rng.uniform(0.3, 1.6, n) * weg
    z = np.interp(f, [r[0] for r in OBEN], [r[1] + r[2] for r in OBEN])
    ort = np.stack([m.ort[0] + x * m.mass, m.ort[1] - f * m.mass, m.ort[2] + z * m.mass], axis=1)
    nw = np.stack([np.sign(x) * 0.25, np.where(f < -0.03, 0.4, 0.0), np.ones(n)], axis=1)
    nw /= np.linalg.norm(nw, axis=1)[:, None]
    return ort + nw * 0.004, nw


def faenge(m, skelett):
    """Zwei lange, nach hinten gebogene Giftzaehne; sie gehoeren zum Oberkopf. In den Sheets ist ein Bildpunkt gut 2 cm breit:
    dort sind sie dicker, laenger und stehen etwas weiter aussen, sonst waeren sie nicht zu sehen."""
    FANG = SPIEL_FANG if E.MODUS == 'sheets' else globals()['FANG']
    bm = bmesh.new()
    for s in (1, -1):
        pk = [F.welt(s * a[0], a[1], a[2], m) for a in FANG]
        fein = [pk[0].lerp(pk[1], t / 3) for t in range(3)]
        for a, b in zip(pk[1:], pk[2:]):
            fein += [a.lerp(b, t / 3) for t in range(3)]
        fein.append(pk[-1])
        r = np.interp(np.linspace(0, len(FANG) - 1, len(fein)), range(len(FANG)), [a[3] * m.mass for a in FANG])
        E.glied(bm, fein, [(a, a * 1.05) for a in r], Y, seg=14)
    ob = E.objekt('Faenge', bm, ['ww_zahn'])
    return F.starr_an(ob, skelett, 'fang' if skelett is not None and 'fang' in skelett.data.bones else 'head')


# --- Maul weit offen (Gaehnen im Kampagnenmenue, Nutzervorgabe 2026-12-24) ---------------------------------------

FANG_GELENK = (0.0980, -0.0140)                 # (f, z) hier klappen die Faenge nach vorn
HAUT_BIS = 0.054                                # so weit nach vorn reicht die Haut zwischen den Kiefern


def maulhaut(m, skelett):
    """Dehnbare Haut zwischen den Kiefern hinter den Mundwinkeln. Geschlossen liegt sie gefaltet in der Maulspalte, offen spannt
    sie sich vom Ober- zum Unterkiefer; der vordere Rand ist eingebuchtet."""
    nu, nv = 25, 23
    pk, vier, rgb, w = [], [], [], []
    xs = np.linspace(0.0, 0.10, 401)

    def lippe(f, feld, dz):                         # wie weit aussen die Lippe hier noch 1,5 mm Fleisch hat
        d = feld((xs, np.full_like(xs, f), np.full_like(xs, float(spalt_z(f)) + dz)))
        return float(xs[d < -0.0015].max())
    t = {k: srgb(v) for k, v in TOENE.items()}
    for s in (1, -1):
        a0 = len(pk)
        for j in range(nv):
            v = j / (nv - 1)
            for i in range(nu):
                u = i / (nu - 1)
                f = 0.002 + (HAUT_BIS * (1 - 0.42 * math.sin(math.pi * v) ** 0.8) - 0.002) * u
                x = lippe(f, lambda q: _bahn(q, OBEN), 0.002) * (1 - v) + lippe(f, lambda q: _bahn(q, UNTEN), -0.002) * v - 0.004 * math.sin(math.pi * v) * st(0.0, 0.3, u)
                pk.append(tuple(F.welt(s * x, f, float(spalt_z(f)) + 0.0006 * (1 - 2 * v), m)))
                w.append(v * v * (3 - 2 * v))
                falte = 0.5 + 0.5 * math.sin(2 * math.pi * (5.0 * u + 0.6 * math.sin(3 * v)))
                c = t['rosa_tief'] * (0.70 + 0.20 * falte)
                rgb.append(c * (0.62 + 0.38 * min(1.0, 3.0 * u)))
        for j in range(nv - 1):
            for i in range(nu - 1):
                q = [a0 + j * nu + i, a0 + j * nu + i + 1, a0 + (j + 1) * nu + i + 1, a0 + (j + 1) * nu + i]
                vier.append(q if s > 0 else q[::-1])
    ob = F.netz_objekt('Maulhaut', np.array(pk), np.array(vier), ['haut_hell'])
    F.farbe_setzen(ob, np.array(rgb))
    gk, gj = ob.vertex_groups.new(name='head'), ob.vertex_groups.new(name='jaw')
    for i, a in enumerate(w):
        gk.add([i], 1.0 - a, 'REPLACE')
        gj.add([i], a, 'REPLACE')
    if skelett is not None and skelett.type == 'ARMATURE' and len(skelett.data.bones):
        E._binden(ob, skelett)
    return ob


def schuppen(ob, m, haar=True):
    """Schuppen auf Kopf und Hals, die sich auf Brust und Schultern einzeln in der Haut verlieren; an der Huefte
    loesen sich ebenso die des Schwanzes nach oben auf (Nutzervorgabe 2026-12-24)."""
    import echse_natur as EN
    EN.E = E

    def gross(p):
        x, f, z = F.kopfmass(p.T, m)
        g = np.interp(f, (-0.05, 0.02, 0.07, 0.125), (0.0150, 0.0125, 0.0095, 0.0075))
        if SCHILDE:
            g = np.where((z > 0.016) & (f > -0.05), SCHILDE, g)
        g = np.where(z < -0.055, 0.0140, g)
        return np.where(p[:, 2] < 1.25, 0.0175, g)
    co, no, p, rand, g, ton = EN.zellen(ob, gross, 17)
    x, f, z = F.kopfmass(p.T, m)
    q = (x, f, z)
    n = len(p)
    t = {k: srgb(v) for k, v in TOENE.items()}
    alt = np.empty(n * 4, dtype=np.float32)
    ob.data.color_attributes['farbe'].data.foreach_get('color', alt)
    haut = alt.reshape(-1, 4)[:, :3].astype(np.float64)
    kopf = st(-0.075, -0.050, z)
    # Oberseite rot mit dunkler Zeichnung, Lippen und Kehle rosa wie die Unterseite des Schwanzes
    c = np.tile(t['rot'], (n, 1))
    pfeil = np.abs(x - (0.012 + 0.50 * np.maximum(0.0, 0.060 - f)))                                            # Pfeil auf dem Scheitel
    c = mische(c, t['dunkel'], 0.85 * st(0.0075, 0.0045, pfeil) * st(0.010, 0.022, z) * (f < 0.075))
    strich = np.abs(z - (0.010 - 0.22 * (0.05 - f)))                                                          # Schlaefenstrich hinter dem Auge
    c = mische(c, t['dunkel'], 0.90 * st(0.0100, 0.0065, strich) * st(0.052, 0.040, f) * st(-0.070, -0.045, f) * (x > 0.03))
    lippe = st(spalt_z(f) + 0.0125, spalt_z(f) + 0.0085, z) * (f > -0.01) * kopf
    unten = np.maximum(st(spalt_z(f) + 0.001, spalt_z(f) - 0.001, z) * st(-0.030, 0.0, f) * kopf, lippe)
    vorn = st(0.10, -0.45, no[:, 1]) * (1 - kopf)                                                             # Kehle
    hell = np.maximum(unten, vorn)
    c = mische(c, t['rosa'], hell)
    # vorn am Hals breite Querschilde statt Schuppen
    schild = vorn * st(0.050, 0.040, x) * st(1.455, 1.480, p[:, 2])
    quer = np.abs((z * 1.0 / 0.0150) % 1.0 - 0.5)
    c = c * (1 + 0.16 * ton * (1 - schild))[:, None]
    c = c * (0.84 + 0.24 * st(0.05, 0.40, rand / g))[:, None]
    fuge = 1 - st(0.4, 1.5, rand / np.clip(g * 0.10, 0.0007, 0.0016))
    c = mische(c, mische(np.tile(t['fuge'], (n, 1)), t['rosa_tief'] * 0.75, hell), 0.75 * fuge * (1 - schild))
    c = mische(c, t['rosa_tief'] * 0.85, 0.8 * schild * st(0.44, 0.48, quer))
    # Augenrand, Grube, Nasenloch, Maul
    u, v, w = F.auge_lokal(q, m)
    oben, unt = F.lidkante(u, m)
    ab = np.maximum(np.maximum(v - oben, unt - v), (np.abs(u) - m.lid[0]) * 0.8)
    ring = (w > 0) * st(0.0036, 0.0026, ab)
    lidhof = (w > 0) * st(0.0085, 0.0060, ab)
    c = mische(c, t['schwarz'], ring)
    c = mische(c, t['schwarz'], (ei(q, GRUBE, (0.0066, 0.0056, 0.0044)) < 0) * 0.9)
    for gf, gz in LIPPENGRUBEN:
        gx = float(np.interp(gf, [r[0] for r in OBEN], [r[3] for r in OBEN])) * 0.97
        c = mische(c, t['schwarz'], (ei(q, (gx, gf, gz), (0.0056, 0.0040, 0.0034)) < 0) * 0.85)
    c = mische(c, t['schwarz'], (ei(q, LOCH, (0.0034, 0.0046, 0.0030)) < 0) * 1.0)
    saum = np.exp(-((z - spalt_z(f)) / 0.0016) ** 2) * (f > WINKEL - 0.002) * kopf
    c = mische(c, t['maul'], 0.85 * saum)
    innen = (np.minimum(_bahn(q, OBEN), _bahn(q, UNTEN)) < -0.0045) & (np.abs(z - spalt_z(f)) < 0.012) & (f > WINKEL - 0.003)
    innen |= maulhoehle(q) < 0.0012
    fleisch = mische(np.tile(t['maul'], (n, 1)), t['rosa_tief'], 0.55 * st(0.010, 0.026, x) * st(0.020, 0.060, f))
    fleisch = mische(fleisch, t['maul'] * 0.16, 0.92 * st(0.036, 0.010, f))                                      # Schlund
    c = np.where(innen[:, None], fleisch, c)
    if haar:
        psi = np.arctan2(x, f - m.schaedel[0][1])
        c = mische(c, srgb(m.haar_tief), 0.9 * st(-0.002, 0.004, z - haaransatz(psi) - HAARGRUND * st(1.1, 1.6, np.abs(psi))) * (f < 0.02))
    # Auslauf: jede Schuppe ganz oder gar nicht, nach unten immer seltener
    hoehe = p[:, 2] + 0.055 * np.where(ton < 0, 0.4 * ton, ton) - 0.12 * np.maximum(0, p[:, 0] - 0.08)
    da = st(1.402, 1.408, hoehe) * np.maximum(st(1.455, 1.495, p[:, 2]), st(0.0002, 0.0012, rand))
    # Huefte: vorn rosa, sonst rot wie der Schwanz; was dort schon Schwanz ist, bleibt
    if p[:, 2].min() < 1.0:
        w = np.arctan2(p[:, 0], -(p[:, 1] - 0.012))
        rosa = st(1.06, 0.98, w)
        cu = mische(np.tile(t['rot'], (n, 1)), t['rosa'], rosa) * (1 + 0.14 * ton)[:, None]
        cu = cu * (0.86 + 0.22 * st(0.05, 0.40, rand / g))[:, None]
        cu = mische(cu, mische(np.tile(t['fuge'], (n, 1)), t['rosa_tief'] * 0.75, rosa), 0.70 * fuge)
        schwanz = np.array([E.farbe(k) for k in ('schuppe', 'schuppe_dunkel', 'bauch', 'bauch_dunkel')])
        ist = np.abs(haut[:, None] - schwanz[None]).max(axis=2).min(axis=1) < 1e-3
        vorn_tief = 0.045 * np.maximum(0, np.cos(w))                                                # vorn liegt der Rand des Schwanzes tiefer
        hu = p[:, 2] + vorn_tief + 0.060 * ton
        du = st(1.046, 1.040, hu) * np.maximum(st(0.985, 0.965, p[:, 2] + vorn_tief), st(0.0002, 0.0014, rand)) * (p[:, 0] < 0.24) * (p[:, 2] < 1.20) * ~ist
        c = np.where((p[:, 2] < 1.20)[:, None], cu, c)
        da = np.where(p[:, 2] < 1.20, du, da)
    ohr = 1 - st(0.0, 0.0040, F._ohr_spitz(q)) if m.ohren and m.ohr_spitz else 0.0
    rgb = mische(haut, c, da)
    if m.ohren:
        rgb = mische(rgb, mische(np.tile(t['rot'], (n, 1)), t['rosa'], st(0.2, -0.4, no[:, 1])), ohr)
    glatt = da * (1 - lidhof) * (1 - schild) * (1 - innen) * (1 - ohr) * (1 - saum)
    hub = g * 0.075 * glatt * (st(0.0, 0.30, rand / g) - 0.3)
    co = co + no * hub[:, None]
    ob.data.vertices.foreach_set('co', co.astype(np.float32).ravel())
    ob.data.update()
    F.farbe_setzen(ob, rgb)
