# -*- coding: utf-8 -*-
"""Trailer Nr. 6: Dampfpanzer und Bolzenwerfer fuer die Naehe. Dieselben Bauvorschriften wie im Spiel (tools/fahrzeuge/dampfpanzer_bauen.py,
bolzenwerfer_turm_bauen.py), nur mit feinen Texturen samt Relief, viermal so vielen Ecken an allem Runden, gebrochenen Kanten, Nietkoepfen auf
den Bugplatten, gluehenden Sehschlitzen, einem Gebiss in Stammesgelb unter dem Rammbalken und einer laengeren Fahne. Am Spiel aendert sich nichts: alle Ausgabepfade sind umgelenkt.

    bash panzer_nah.sh <arbeitsordner> [bolzen|kanone|turm|alle]      Protokoll: <arbeitsordner>/bau_protokoll_*.txt
"""
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
FAHRZEUGE = os.path.normpath(os.path.join(HIER, '..', 'fahrzeuge'))
AUS = 'D:/game/gymnastikschuh/einheiten/out/trailer/modelle'
ARBEIT, WAS = sys.argv[sys.argv.index('--') + 1:][:2]


def tauschen(text, *paare):
    for alt, neu in paare:
        if alt not in text:
            raise RuntimeError('In der Bauvorschrift nicht gefunden: ' + alt)
        text = text.replace(alt, neu)
    return text


# Diese Funktionen ersetzen in der Bauvorschrift gleichnamige oder legen sich um sie.
FEIN = r'''
FEIN = 4
_zyl, _dreh, _scheibe, _objekt = zyl, dreh, scheibe, Teil.objekt
# Material -> (rau, metallisch, Relief)
GRIFF = {'eisen': (0.48, 0.45, 2.0), 'eisenband': (0.45, 0.45, 3.0), 'kessel': (0.42, 0.45, 3.0), 'messing': (0.34, 0.6, 1.2), 'stahl': (0.34, 0.6, 1.5),
         'staebe': (0.42, 0.45, 3.0), 'holz': (0.72, 0.0, 3.5), 'holz_glatt': (0.70, 0.0, 2.5), 'bohlenscheibe': (0.72, 0.0, 4.0), 'rad': (0.65, 0.0, 4.0),
         'riemen': (0.7, 0.0, 2.0)}


def zyl(t, a, c, r, mat, seg=10, *rest, **k):
    _zyl(t, a, c, r, mat, seg * FEIN, *rest, **k)


def dreh(t, profil, mat, seg=16, *rest, **k):
    _dreh(t, profil, mat, seg * FEIN if seg <= 26 else seg, *rest, **k)


def scheibe(t, mitte, r, richtung, mat, seg=16):
    _scheibe(t, mitte, r, richtung, mat, seg * FEIN)


def objekt(self, name, welt=None, scharf=40):
    ob = _objekt(self, name, welt, scharf)
    if name in ('Flag', 'Belt'):
        return ob
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    kante = ob.modifiers.new('Kante', 'BEVEL')
    kante.width = 0.005
    kante.segments = 1
    kante.limit_method = 'ANGLE'
    kante.angle_limit = math.radians(42)
    bpy.ops.object.modifier_apply(modifier='Kante')
    ob.data.set_sharp_from_angle(angle=math.radians(35))
    ob.select_set(False)
    return ob


Teil.objekt = objekt


def relief(pfad, staerke):
    """Normalenbild aus der Helligkeit der Farbtextur (dunkel = tief)."""
    bild = bpy.data.images.load(pfad, check_existing=True)
    b, h = bild.size
    a = np.array(bild.pixels[:], dtype=np.float32).reshape(h, b, 4)[..., :3].mean(-1)       # Zeile 0 = unten
    a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    f = staerke * b / 256
    dx = (np.roll(a, -1, 1) - np.roll(a, 1, 1)) * f
    dy = (np.roll(a, -1, 0) - np.roll(a, 1, 0)) * f
    n = np.stack((-dx, -dy, np.ones_like(a)), -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ziel = pfad[:-4] + '_relief.png'
    png_schreiben(ziel, (n * 0.5 + 0.5)[::-1])
    return ziel


_material = material


def material(name):
    neu = name not in bpy.data.materials
    m = _material(name)
    if not neu or name not in GRIFF:
        return m
    rau, metall, tief = GRIFF[name]
    k = m.node_tree
    bsdf = k.nodes.get('Principled BSDF')
    eingang(bsdf, 'Roughness').default_value = rau
    eingang(bsdf, 'Metallic').default_value = metall
    eingang(bsdf, 'Specular IOR Level', 'Specular').default_value = 0.5
    bild = k.nodes.new('ShaderNodeTexImage')
    bild.image = bpy.data.images.load(relief(os.path.join(TEX, MATERIAL[name][0] + '.png'), tief), check_existing=True)
    bild.image.colorspace_settings.name = 'Non-Color'
    normal = k.nodes.new('ShaderNodeNormalMap')
    k.links.new(bild.outputs['Color'], normal.inputs['Color'])
    k.links.new(normal.outputs['Normal'], bsdf.inputs['Normal'])
    return m


def tuchbahn(t, x, z, y0, y1, laenge):
    """Fahne in 28 Streifen, u laeuft vom Mast zur Spitze (panzer_fahne.gdshader laesst sie wehen), am Ende ein Schwalbenschwanz."""
    n = 28
    def p(i, j):
        a, b = i / n, j / 6
        return (x, y0 + (y1 - y0) * (0.5 + (b - 0.5) * (1 - 0.18 * a)), z - 0.018 - laenge * (a - 0.16 * a ** 8 * (1 - abs(2 * b - 1))))
    for i in range(n):
        for j in range(6):
            e = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            t.flaeche([p(*q) for q in e], [(q[0] / n, q[1] / 6) for q in e], 'flag')
    return t.objekt('Flag', scharf=180)
'''

PANZER = r'''
def tex_zaehne(rng):
    """Bugunterseite: geteerte Bohlen, darauf ein Gebiss in Stammesgelb vor rotem Rachen, abgewetzt."""
    holz = tex_holz(rng, n=7, basis=(120, 78, 48))
    col = holz * 0.30
    zittern = 0.010 * rausch(rng, 9)
    def zacken(n, versatz, lang, von_oben, ton):
        u = np.abs(((XX * n + versatz) % 1.0) - 0.5) * 2            # 0 in der Mitte des Zahns
        t = (YY if von_oben else 1 - YY) - 0.05
        rand = lang * (1 - u ** 1.25) + zittern - t
        zahn = glatt(-0.004, 0.010, rand) * (t > 0) * glatt(0.98, 0.93, u)
        kante = zahn * (1 - glatt(0.02, 0.05, rand))
        ab = glatt(0.35, 1.3, fbm(rng, 14, 4)) * 0.45
        return zahn * (1 - ab), kante, ton
    col = mische(col, farbe(92, 16, 8) * (holz / holz.mean() * 0.6), glatt(1.6, 0.2, fbm(rng, 9, 4)) * 0.55)
    for zahn, kante, ton in (zacken(7, 0.0, 0.62, True, (232, 176, 40)), zacken(6, 0.5, 0.36, False, (214, 196, 150))):
        faserig = farbe(*ton) * (0.55 + 0.5 * holz / holz.max())
        col = mische(col, faserig, zahn * 0.92)
        col = mische(col, farbe(18, 12, 8), kante * 0.8)
    return col


TEXTUREN['zaehne'] = (tex_zaehne, 1024, 71)
MATERIAL['zaehne'] = ('zaehne', 1.0, 0, False)
GRIFF['zaehne'] = (0.60, 0.0, 2.5)
_rumpf = rumpf


def rumpf(t, profil, hx, z_baender, z_dachbaender):
    _rumpf(t, profil, hx, z_baender, z_dachbaender)
    A, C = Vector((0, profil[5][1], profil[5][0])), Vector((0, profil[6][1], profil[6][0]))
    n = Vector((0, -(A.z - C.z), A.y - C.y)).normalized()
    x = Vector((hx - 0.03, 0, 0))
    A, C = A + (C - A) * 0.04 + n * 0.005, C + (A - C) * 0.02 + n * 0.005
    t.flaeche([tuple(C - x), tuple(C + x), tuple(A + x), tuple(A - x)], [(0, 0), (1, 0), (1, 1), (0, 1)], 'zaehne', tuple(n))


def fahne_bauen(x, z, y0, y1, laenge=0.36):
    return tuchbahn(Teil(), x, z, y0 - 0.12, y1, 0.78)


_platte, _stachelbug = platte, stachelbug


def nietkopf(t, ort, n, r=0.013):
    o = Vector(ort)
    m, _ = rahmen(tuple(o), tuple(o + Vector(n)))
    with trafo(t, m @ Matrix.Rotation(math.pi / 2, 4, 'X')):
        _dreh(t, [(r, 0.0), (r * 0.86, r * 0.5), (r * 0.5, r * 0.8), (0.0, r * 0.95)], 'stahl', seg=12)


def platte(t, a, c, hx, aussen, dicke=0.02, mat='kessel', rand=0.03):
    _platte(t, a, c, hx, aussen, dicke, mat, rand)
    n = Vector(aussen).normalized()
    A, C = Vector((0, a[1], a[0])), Vector((0, c[1], c[0]))
    for f in (0.11, 0.89):
        for i in range(12):
            nietkopf(t, A + (C - A) * f + n * (dicke + 0.003) + Vector(((i / 11 - 0.5) * 2 * (hx - 0.065), 0, 0)), n)
    for f in (0.30, 0.50, 0.70):
        for s in (-1, 0, 1):
            nietkopf(t, A + (C - A) * f + n * (dicke + 0.003) + Vector((s * (hx - 0.065), 0, 0)), n)


def stachelbug(t, z0, y, hx, spitzen_x, laenge, tiefe=0.10, hoehe=0.13):
    _stachelbug(t, z0, y, hx, spitzen_x, laenge, tiefe, hoehe)
    for x in spitzen_x:
        for sx in (-1, 1):
            for sy in (-1, 1):
                nietkopf(t, (x + sx * 0.043, y + sy * 0.043, z0 + tiefe + 0.012), (0, 0, 1), 0.008)


def freigang(p, teile, info):
    info['schwenk'] = info['schwenk_ziel']


def abstaende(p, teile, info):
    pass
'''

TURM = r'''
def freigang(p):
    pass
'''

GEMEINSAM = (('N = 256\n', 'N = 1024\n'), ("os.path.normpath(os.path.join(HIER, '..', '..', 'assets', 'models', 'units'))", repr(AUS)),
             ('_log = open(os.path.join(HIER, ', '_log = open(os.path.join(%r, ' % ARBEIT),
             (', 256, ', ', 1024, '), (', 128, ', ', 512, '), (', 64, ', ', 512, '), (', 32, ', ', 256, '))
if WAS == 'turm':
    name, titel = 'bolzenwerfer_turm_bauen.py', "\ntry:\n    bpy.ops.wm.read_factory_settings(use_empty=True)\n"
    paare = (("os.path.join(HIER, 'texturen_bolzenwerfer_turm')", repr(ARBEIT + '/texturen_turm')), ("'crossbow_flak.glb'", "'bolt_thrower_near.glb'"),
             ("'glut': ('glut', 0.3, 1.2, False)", "'glut': ('glut', 0.3, 4.0, False)"), (titel, FEIN + TURM + titel))
    sys.argv = ['x', '--', '-']
else:
    name, titel = 'dampfpanzer_bauen.py', "\ntry:\n    log('Dampfpanzer"
    paare = (("os.path.join(HIER, 'texturen_dampfpanzer')", repr(ARBEIT + '/texturen')), ("os.path.join(HIER, 'bilder_dampfpanzer')", repr(ARBEIT + '/bilder')),
             ("'steam_tank_crossbow.glb'", "'tank_crossbow_near.glb'"), ("'steam_tank_cannon.glb'", "'tank_cannon_near.glb'"),
             # Ladeloch im Rohr: dieselben Winkel bei vierfacher Teilung
             ('KN_KAMMER_R, KN_ROHR_SEG = 0.15, 10', 'KN_KAMMER_R, KN_ROHR_SEG = 0.15, 40'), ('LOCH_SEKTOREN = (6, 7, 8) ', 'LOCH_SEKTOREN = tuple(range(24, 36)) '),
             ('[LUKE_W0] + loch_winkel()[1:]', '[LUKE_W0] + [w for w in loch_winkel() if w > LUKE_W0]'),
             ('math.pi * i / 4)) for i in range(5)]', 'math.pi * i / 14)) for i in range(15)]'), ('math.pi * i / 4), ', 'math.pi * i / 14), '),
             ('zahn_h=0.10, zaehne=8', 'zahn_h=0.10, zaehne=12'),
             # hinter den Sehschlitzen brennt die Feuerung
             ("[(0, 0), (1, 0), (1, 1), (0, 1)], 'dunkel', (0, 0, 1))", "[(0, 0), (1, 0), (1, 1), (0, 1)], 'glut', (0, 0, 1))"),
             ("'glut': ('glut', 0.3, 1.2, False)", "'glut': ('glut', 0.3, 4.0, False)"), (titel, FEIN + PANZER + titel))
    sys.argv = ['x', '--', WAS, 'nur-modell']
pfad = os.path.join(FAHRZEUGE, name)
with open(pfad, encoding='utf-8') as f:
    kern = tauschen(f.read().replace('\r\n', '\n'), *GEMEINSAM, *paare)
__file__ = pfad
exec(compile(kern, pfad, 'exec'), globals())
