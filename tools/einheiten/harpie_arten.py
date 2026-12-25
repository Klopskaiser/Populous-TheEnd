# -*- coding: utf-8 -*-
"""Kopf der feinen Harpie (seit 2026-12-24): `adler_schwingen` ist die Harpie im Spiel, die anderen sind Entwuerfe, die nur auf Wunsch gebaut werden.

Nutzervorgabe 2026-12-24: Der Kopf sieht zu sehr nach Taube aus; gewuenscht sind eine Raben- und eine Adlervariante als
Standbild, der Schnabel des Adlers darf nicht zu kurz sein. Gewaehlt hat der Nutzer den Adler, er ersetzt den Amselkopf. Ohne
Angabe baut harpie_fein in allen Modi den Adler:

    ... einheit_bauen.py -- harpie_fein bild stand 0 rabe          Standbild (bilder/harpie_fein_rabe_stand0_*.png)
    ... einheit_bauen.py -- harpie_fein probe bueste rabe          nur Kopf und Schultern (rund eine Minute)
    ... einheit_bauen.py -- harpie_fein menue bau entwurf rabe     werkbank/entwurf_harpy_rabe.glb

waehlen() stellt harpie_kopf, harpie_fein, harpie und harpie_bein auf eine Art um, bevor gebaut wird. Beide Schnaebel sind
wie in harpie_kopf.py Schlaeuche laengs einer Bahn, die hier auf der Schnabelspalte liegt: halbe Hoehe = Hoehe des Firsts
ueber (OBEN) bzw. Tiefe unter der Spalte (UNTEN). Kopfmass: f nach vorn, z hoch."""
import math

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

import frau as F
import harpie as H
import harpie_bein as BE
import harpie_fein as HF
import harpie_kopf as K
from frau import ei, kegel, mische, rauschen, srgb, st, weich_max, weich_min

ARTEN = {
    # Kolkrabe: langer, hoher Keilschnabel mit Borsten ueber der Wurzel, zottige Kehle, dunkle Augen
    'rabe': {
        'oben': [(0.046, -0.0270, 0.0380, 0.0270), (0.066, -0.0268, 0.0365, 0.0212), (0.086, -0.0268, 0.0340, 0.0172), (0.106, -0.0272, 0.0302, 0.0140),
                 (0.126, -0.0284, 0.0246, 0.0110), (0.144, -0.0310, 0.0172, 0.0080), (0.159, -0.0352, 0.0092, 0.0047), (0.170, -0.0400, 0.0020, 0.0016)],
        'unten': [(0.042, -0.0290, 0.0225, 0.0250), (0.066, -0.0268, 0.0190, 0.0195), (0.086, -0.0268, 0.0162, 0.0156), (0.106, -0.0272, 0.0132, 0.0126),
                  (0.126, -0.0284, 0.0096, 0.0096), (0.144, -0.0310, 0.0054, 0.0064), (0.157, -0.0345, 0.0016, 0.0022)],
        'spalt': [(0.040, -0.0310), (0.054, -0.0282), (0.070, -0.0266), (0.090, -0.0268), (0.110, -0.0274), (0.130, -0.0289), (0.148, -0.0320), (0.175, -0.0420)],
        'winkel': 0.0530, 'vorn': 0.186, 'loch': None,
        'schaedel': ((0, -0.012, 0.018), (0.0680, 0.0890, 0.0680)),
        'stirn': ((0, 0.018, 0.012), (0.0530, 0.0580, 0.0480)),
        'braue': ((0.016, 0.0680, 0.0150), (0.052, 0.0390, 0.0180), 0.0105, 0.0090),
        'lid': (0.0142, 0.0084, 0.0080), 'schraeg': 6.0, 'iris': 1.95,
        'schnabel': {'horn': '#23252E', 'hell': '#4C5164', 'spitze': '#15161C', 'kante': '#0B0B0F', 'loch': '#0B0B0F', 'schlund': '#4A1D22', 'ring': '#3C4152'},
        'gefieder': {'hell': '#343849', 'warm': '#1E2029', 'schaft': '#59618A', 'blau': '#3E6BDC'},
        'ohr': '#2A2C38', 'armflaum': '#2A2C38', 'pony': 0.30,
        'augen': {'hf_weiss': '#2B1A10', 'hf_iris': '#8A5222', 'hf_rand': '#2B1A10'},
        'schwingen': {'hp_feder': '#2B2D3A', 'hp_feder_b': '#22242F', 'hp_feder_spitze': '#14151C', 'hp_decke': '#383C4E', 'hp_decke_b': '#2B2E3C'},
        # Nutzervorgabe 2026-12-24: dunkle Haut. Die braune Hose haette fast denselben Ton, darum hier wie das Oberteil
        'haut': ('#523A35', '#5E403C', '#32211F'), 'nabel': '#241512', 'hose': {'hp_shorts': '#343850', 'hp_bund': '#565E86'},
        'beine': {'grund': '#4C4D59', 'hell': '#676977', 'tief': '#363740', 'fuge': '#1A1A20', 'sohle': '#5A5A64', 'warm': '#5C5F78'},
    },
    # Weisskopfseeadler: langer, hoher Hakenschnabel, der erst gerade laeuft; tiefe Brauen, weisser Kopf auf braunem Hals
    'adler': {
        'oben': [(0.046, -0.0262, 0.0375, 0.0285), (0.066, -0.0255, 0.0372, 0.0222), (0.086, -0.0255, 0.0362, 0.0188), (0.106, -0.0265, 0.0335, 0.0162),
                 (0.125, -0.0277, 0.0286, 0.0134), (0.142, -0.0315, 0.0202, 0.0098), (0.1550, -0.0388, 0.0115, 0.0062), (0.1615, -0.0463, 0.0050, 0.0031), (0.1638, -0.0533, 0.0008, 0.0008)],
        'unten': [(0.042, -0.0285, 0.0215, 0.0260), (0.066, -0.0258, 0.0180, 0.0203), (0.086, -0.0258, 0.0155, 0.0168), (0.106, -0.0266, 0.0122, 0.0134),
                  (0.120, -0.0280, 0.0086, 0.0098), (0.131, -0.0300, 0.0030, 0.0040)],
        'spalt': [(0.040, -0.0320), (0.050, -0.0290), (0.070, -0.0258), (0.090, -0.0256), (0.110, -0.0268), (0.127, -0.0284), (0.135, -0.0309), (0.1435, -0.0378),
                  (0.1518, -0.0455), (0.1585, -0.0595), (0.175, -0.1500)],
        'winkel': 0.0490, 'vorn': 0.180, 'loch': ((0.0166, 0.0810, -0.0085), (0.0046, 0.0052, 0.0022)),
        'schaedel': ((0, -0.014, 0.017), (0.0690, 0.0920, 0.0640)),
        'stirn': ((0, 0.020, 0.008), (0.0560, 0.0580, 0.0460)),
        'braue': ((0.016, 0.0740, 0.0120), (0.057, 0.0420, 0.0225), 0.0132, 0.0118),
        'lid': (0.0150, 0.0066, 0.0082), 'schraeg': 13.0, 'iris': 1.95,
        'schnabel': {'horn': '#F0AE1C', 'hell': '#FFD35A', 'spitze': '#C98A1C', 'kante': '#7A4A10', 'loch': '#4E2E0C', 'schlund': '#8A3A20', 'ring': '#C99A3A'},
        'gefieder': {'hell': '#F7F3EA', 'warm': '#DACDB6', 'schaft': '#B9A98E', 'blau': '#3E6BDC'},
        'hals': {'hell': '#7A5A3C', 'warm': '#4A3424', 'schaft': '#9A7850'}, 'hals_z': (-0.078, -0.112),
        'top': ('#5A3A27', '#D0A24A'),          # Nutzervorgabe 2026-12-24: bessere Farbe; Leder mit goldener Borte ist meine Wahl
        'ohr': None, 'armflaum': '#6A4E37', 'pony': 0.0,
        'augen': {'hf_weiss': '#C89A2C', 'hf_iris': '#F6CB34', 'hf_rand': '#A8741A'},
        'schwingen': {'hp_feder': '#5E4531', 'hp_feder_b': '#4E3827', 'hp_feder_spitze': '#2B1F18', 'hp_decke': '#7D5E43', 'hp_decke_b': '#684C36'},
        'beine': {'grund': '#CB9A40', 'hell': '#DFBB68', 'tief': '#A5782C', 'fuge': '#5E3F16', 'sohle': '#B88F4C'},
    },
}
# Nutzervorgabe 2026-12-25: mehr Weiss an den Federn, der Adler wirkte braun in braun. Gewaehlt: adler_schwingen. Kopf und Kleidung wie `adler`
# und ohne die spitzen Ohren
_WEISS = {'ohren': False, 'hals': {'hell': '#F3EDE0', 'warm': '#CDBDA2', 'schaft': '#A8967A'}, 'armflaum': '#E6DDCB'}
# wie der Riesenseeadler: weisse Deckfedern, dunkle Schwingen
ARTEN['adler_decken'] = dict(ARTEN['adler'], **_WEISS, deckwahl=(0.0, 0.0, 0.65, 0.35), schopf='hp_decke',
                             schwingen={'hp_feder': '#5E4531', 'hp_feder_b': '#4E3827', 'hp_feder_spitze': '#2B1F18', 'hp_decke': '#F5F1E8', 'hp_decke_b': '#E0D7C6'})
# weisse Schwingen mit braunen Spitzen unter braunen Deckfedern
ARTEN['adler_schwingen'] = dict(ARTEN['adler'], ohren=False, hals=_WEISS['hals'], armflaum='#8A6A4C', deckwahl=(0.18, 0.12, 0.40, 0.30), schopf='hp_feder',
                                schwingen={'hp_feder': '#F5F1E8', 'hp_feder_b': '#E0D7C6', 'hp_feder_spitze': '#4A3324', 'hp_decke': '#7D5E43', 'hp_decke_b': '#684C36'})
IM_SPIEL = 'adler_schwingen'
LUFT = 0.0012
ART = None                      # Name der gewaehlten Art


def aus(args):
    """Die Art aus den Argumenten der Befehlszeile, sonst die im Spiel."""
    return next((a for a in args if a in ARTEN), IM_SPIEL)


def waehlen(name, farben):
    """Alles auf die Art umstellen; farben = einheit_bauen.FARBEN."""
    global ART
    ART = name
    a, m = ARTEN[name], HF.MASS
    K.OBEN_S, K.UNTEN_S, K.WINKEL = a['oben'], a['unten'], a['winkel']
    K.spalt_z = spalt_z
    if name.startswith('adler'):
        K.ober_feld = ober_glatt
    K.FARBEN, K.GEFIEDER = a['schnabel'], a['gefieder']
    K.FEDER = feder
    m.kopf_feld, m.kopf_farbe, m.kiefer = kopf_feld, faerben, kiefer
    m.vorn, m.schaedel, m.lid, m.lid_schraeg, m.iris = a['vorn'], a['schaedel'], a['lid'], a['schraeg'], a['iris']
    m.ohren = a.get('ohren', True)
    m.gelenk = (K.WINKEL - 0.012, float(spalt_z(K.WINKEL)))
    HF.PONY, HF.ARMFLAUM = a['pony'], a['armflaum']
    HF.HALSFLAUM = a.get('hals', a['gefieder'])['warm']
    HF.zusatz = zusatz
    HF.DECKWAHL, HF.SCHOPFSPITZE = a.get('deckwahl', HF.DECKWAHL), a.get('schopf', HF.SCHOPFSPITZE)
    HF.TOP = a.get('top', HF.TOP)
    BE.FARBEN = dict(a['beine'])
    if 'haut' in a:
        m.haut, m.haut_rot, m.haut_tief = a['haut']
        m.lid_ton = m.haut_tief
        HF.NABEL = a['nabel']
        BE.FARBEN['haut'] = farben['hp_haut'] = m.haut
        farben.update(a['hose'])
    farben.update(a['augen'])
    farben.update(a['schwingen'])


def spalt_z(f):
    return np.interp(f, *zip(*ARTEN[ART]['spalt']))


@K._nah
def ober_glatt(q):
    """Oberschnabel ohne aufgesetzten First: am gebogenen Haken ergaebe der Stufen."""
    return weich_max(K._bahn(q, K.OBEN_S), spalt_z(q[1]) - q[2], 0.0008)


def kopf_feld(q, m):
    """Wie harpie_kopf.kopf_feld, mit Stirn, Brauen und Schnabelansatz der Art."""
    a = ARTEN[ART]
    x, f, z = q
    d = ei(q, *m.schaedel)
    d = weich_min(d, ei(q, *a['stirn']), 0.024)
    d = weich_min(d, kegel(q, (0, 0.012, -0.012), (0, 0.054, -0.022), 0.0530, 0.0285), 0.022)       # Gesichtskegel, vorn hoeher: der Schnabel ist es auch
    d = weich_min(d, kegel(q, (0, -0.005, -0.026), (0, -0.006, -0.170), 0.0560, 0.0500), 0.034)     # Hals und Kehle wie bisher
    d = weich_min(d, kegel(q, (0, 0.040, -0.034), (0, 0.000, -0.215), 0.0235, 0.0360), 0.034)
    innen, aussen, ri, ra = a['braue']
    d = weich_min(d, kegel(q, innen, aussen, ri, ra), 0.010)
    d = F.auge_feld(d, q, m)
    o, u = K.ober_feld(q), K.unter_feld(q)
    d = weich_min(d, o, 0.0060)
    d = weich_min(d, u, 0.0060)
    hoehe = 0.0005 + 0.0003 * st(K.WINKEL, K.WINKEL + 0.02, f)
    if ART.startswith('adler'):          # Luft zwischen der Spitze des Unterschnabels und dem Haken, sonst waechst das Netz dort zusammen
        hoehe = hoehe + LUFT * st(0.118, 0.127, f) * (1 - st(0.137, 0.144, f))
    spalt = np.maximum(np.maximum(np.abs(z - spalt_z(f)) - hoehe, K.WINKEL - f), np.minimum(o, u) - 0.0040)
    hohl = ei(q, (0, 0.0680, float(spalt_z(0.068))), (0.0115, 0.0240, 0.0036))
    d = weich_max(d, -np.minimum(spalt, hohl), 0.0007)
    if a['loch']:
        d = weich_max(d, -ei(q, *a['loch']), 0.0010)
    if not m.ohren:
        return d
    return weich_min(d, F._ohr_spitz(q), 0.005)


def kiefer(co, m, bisher=K.kiefer):
    """Gewicht des Unterschnabels. Hinter seinem Ende (unten[-1]) steht nur noch der Haken: der bleibt am Kopf, auch wo er unter die
    Spalte reicht. Davor entscheidet allein die Spalte, sonst haengt der Unterschnabel in Faeden am Oberschnabel."""
    x, f, z = F.kopfmass(co.T, m)
    return np.where(f > ARTEN[ART]['unten'][-1][0] + 0.0055, 0.0, bisher(co, m))


def spitze():
    """Spitze des Oberschnabels an der fertigen Figur (Ruhehaltung, Welt)."""
    f, z = ARTEN[ART]['oben'][-1][:2]
    return HF.gedehnt(F.welt(0, f, z, HF.MASS)) - F.V(0, 0, H.GRUND)


def _hals(z):
    """0 am Kopf, 1 am Hals (nur beim Adler andersfarbig)."""
    a = ARTEN[ART]
    return st(a['hals_z'][0], a['hals_z'][1], z) if 'hals' in a else np.zeros_like(np.asarray(z, dtype=np.float64))


def faerben(rgb, q, no, m):
    a = ARTEN[ART]
    x, f, z = q
    t = {k: srgb(v) for k, v in a['schnabel'].items()}
    g = {k: srgb(v) for k, v in a['gefieder'].items()}
    h = {k: srgb(v) for k, v in a.get('hals', a['gefieder']).items()}
    o, u = K.ober_feld(q), K.unter_feld(q)
    ohr = 1 - st(0.0, 0.0040, F._ohr_spitz(q)) if m.ohren else np.zeros_like(f)
    r = 0.5 + 0.5 * rauschen(x * 90, z * 90, f * 90, 8)
    flaum = mische(np.broadcast_to(g['warm'], rgb.shape).copy(), g['hell'], r)
    flaum = mische(flaum, h['warm'], _hals(z))
    grund = rgb
    rgb = mische(rgb, flaum, (1 - ohr) * st(-0.150, -0.135, z))
    if a['ohr']:
        rgb = mische(rgb, srgb(a['ohr']), 0.92 * ohr)
    au, b, w = F.auge_lokal(q, m)
    oben, unten = F.lidkante(au, m)
    ab = np.maximum(np.maximum(b - oben, unten - b), (np.abs(au) - m.lid[0]) * 0.8)
    ring = st(0.0004, 0.0012, ab) * (1 - st(0.0030, 0.0042, ab)) * (w > 0)
    lid = (w > 0) & (ab <= 0.0012)
    rgb = np.where(lid[:, None], grund * 0.35, rgb)
    rgb = mische(rgb, t['ring'], ring)
    s = (1 - st(0.0003, 0.0024, np.minimum(o, u))) * st(0.050, 0.057, f)
    s = np.where(f > 0.100, 1.0, s)
    ende = a['oben'][-1][0]
    laengs = np.clip((f - 0.060) / (ende - 0.060), 0, 1)
    if ART.startswith('adler'):                                     # die Hakenspitze liegt unten, nicht vorn
        laengs = np.maximum(0.6 * laengs, st(-0.037, -0.060, z) * (f > 0.13))
    ton = mische(np.broadcast_to(t['horn'], rgb.shape).copy(), t['spitze'], 0.75 * st(0.60, 1.0, laengs))
    ton = mische(ton, t['hell'], 0.50 * F._glocke(x, 0.0045) * (z > spalt_z(f)) * (1 - laengs))
    ton = mische(ton, t['kante'], 0.55 * F._glocke(z - spalt_z(f), 0.0014) * (f < 0.135))
    rgb = mische(rgb, ton, s)
    if a['loch']:
        c, halb = a['loch']
        rgb = np.where((ei(q, c, tuple(v + 0.0006 for v in halb)) < 0)[:, None], t['loch'], rgb)
    hohl = ei(q, (0, 0.0680, float(spalt_z(0.068))), (0.0125, 0.0252, 0.0046)) < 0
    return np.where(hohl[:, None], t['schlund'], rgb)


def feder(x, f, z, weit, rng):
    """Form und Toene einer Gesichtsfeder: (Faktor Laenge, Faktor Breite, Spitze abgehoben in m, Toene)."""
    a = ARTEN[ART]
    if ART == 'rabe':                                               # zottige Kehle aus langen, schmalen Federn
        kehle = float(st(-0.045, -0.075, z) * st(-0.005, 0.030, f))
        schimmer = srgb('#3A4C8C') if rng.rand() < 0.5 else srgb('#4B3C7C')
        g = {k: srgb(v) for k, v in a['gefieder'].items()}
        g['hell'] = g['hell'] + (schimmer - g['hell']) * rng.uniform(0.0, 0.45)
        return 1 + 0.9 * kehle, 1 - 0.30 * kehle, 0.0045 * kehle, g
    h = float(_hals(z + rng.uniform(-0.012, 0.012)))                # Adler: lanzettfoermig zum Hals hin, Kopf weiss, Hals braun
    lanz = float(st(-0.020, -0.070, z))
    g = {k: srgb(a['gefieder'][k]) * (1 - h) + srgb(a['hals'].get(k, a['gefieder'][k])) * h for k in a['gefieder']}
    return 1 + 0.6 * lanz, 1 - 0.18 * lanz, 0.0025 * lanz, g


def zusatz(kopf, m):
    """Borstenfedern des Raben: liegen von der Stirn her nach vorn ueber der Schnabelwurzel und den Nasenloechern."""
    if ART != 'rabe':
        return []
    rng = np.random.RandomState(3)
    me = kopf.data
    me.calc_loop_triangles()
    d = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get('vertices', d)
    co, _ = F.punkte(kopf)
    baum = BVHTree.FromPolygons(co.tolist(), d.reshape(-1, 3).tolist(), all_triangles=True)
    tab = np.array(ARTEN['rabe']['oben'])
    hell, tief = srgb('#3A3F54'), srgb('#1A1B24')
    pk, fa, vier = [], [], []
    for j, f0 in enumerate(np.arange(0.050, 0.0830, 0.0036)):
        n = 15
        for k in range(n):
            w = math.radians(-82 + 164 * (k + 0.5 * (j % 2)) / (n - 0.5)) + rng.normal(0, 0.05)
            lang = rng.uniform(0.019, 0.027) * (1 - 0.25 * abs(w) / 1.4)
            grund = tief + (hell - tief) * rng.uniform(0.0, 1.0)
            start = len(pk)
            reihen = ((0.0, 0.6), (0.25, 1.0), (0.55, 0.85), (0.8, 0.5), (1.0, 0.06))
            for s, b in reihen:
                f = f0 + lang * s
                z0, h, br = (float(np.interp(f, tab[:, 0], tab[:, i])) for i in (1, 2, 3))
                w1 = w * (1 - 0.10 * s)
                c, nn, _, _ = baum.find_nearest(F.welt(br * math.sin(w1), f, z0 + h * math.cos(w1), m), 0.05)
                c, nn = np.array(c), np.array(nn)
                quer = np.cross(nn, np.array([0.0, -1.0, 0.0]))
                quer /= np.linalg.norm(quer) + 1e-9
                for v in (-1, 0, 1):
                    pk.append(c + quer * (v * b * 0.0024) + nn * (0.0006 + 0.0014 * s + (0.0004 if v == 0 else 0.0)))
                    fa.append(grund * (0.65 + 0.45 * s))
            for i in range(len(reihen) - 1):
                for v in (0, 1):
                    g = start + 3 * i + v
                    vier.append((g, g + 1, g + 4, g + 3))
    me = bpy.data.meshes.new('Gesichtsfedern_Borsten')
    me.from_pydata([tuple(c) for c in pk], [], vier)
    me.polygons.foreach_set('use_smooth', [True] * len(vier))
    ob = bpy.data.objects.new('Gesichtsfedern_Borsten', me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(F.punktfarben_material('koerper_flaum', 0.75))
    F.farbe_setzen(ob, np.array(fa))
    return [ob]


def bueste(einheit, P):
    """Kopf und Schultern ohne Skelettgewichte, zum schnellen Nachbessern; P = frau_probe."""
    m = HF.MASS
    sk = bpy.data.objects.new('Skelett', bpy.data.armatures.new('Skelett'))
    bpy.context.scene.collection.objects.link(sk)
    kopf, rumpf = F.kopf_bauen(m, HF.arm), HF.rumpf_netz(h=0.005)
    bpy.ops.object.select_all(action='DESELECT')
    for o in (rumpf, kopf):
        o.select_set(True)
    bpy.context.view_layer.objects.active = kopf
    bpy.ops.object.join()
    teile = [kopf] + HF.gesicht_dazu(kopf, sk) + [HF.oberteil()]
    teile.append(K.gefieder(kopf, m, HF.haaransatz, lambda p, rng: HF.verlauf(p) > 0.01, verlauf=HF.verlauf, flach=HF.unter_stoff))
    teile += HF.zusatz(kopf, m)
    haar = HF.haar_bauen(None, None)
    HF.strecken(teile + haar, sk)
    mitte = HF.gedehnt(F.welt(0, 0.035, -0.015, m))
    for o in haar:
        o.hide_render = True
    P.aufnehmen(einheit + '_probe_schnabel', mitte, 0.30, (0, 35, 90), px=800)
    for o in haar:
        o.hide_render = False
    P.aufnehmen(einheit + '_probe_bueste', mitte, 0.56, (0, 35, 90), px=800)
