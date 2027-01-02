# -*- coding: utf-8 -*-
"""Feenkoenigin: Schamanin aus dem Ballettschuh-Golem mit Feenfluegeln (wird von einheit_bauen.py geladen).

Vorgabe des Auftraggebers (2026-12-19): die Feenkoenigin ist der Ballettschuh-Golem mit Fluegeln
hinten dran wie eine Fee; sie schwebt knapp ueber dem Boden und hat eine durchgehende Idle-Animation.

Die Figur wird nicht neu gebaut: Haut, Anzug, Schuhe und Baender kommen unveraendert aus dem
abgenommenen Golem (`ballett_golem.glb` aus D:\\game\\gymnastikschuh, Baukette dort in
ballett_variante/LIESMICH.md). Hier wird er nur
  - auf Schamaninnengroesse gebracht (HOEHE, gleichmaessig),
  - auf ein Skelett mit den Knochennamen der Fusseinheiten gesetzt (bewegung.py), die Gewichte
    der Haut bleiben die des Golems,
  - flach eingefaerbt wie alle Einheiten (Farben aus den Texturen gemessen, siehe FARBEN),
  - um zwei Fluegelpaare am Ruecken ergaenzt (eigene Knochen, starr).
Die Ruhehaltung des Golems ist eine T-Pose (Arme waagerecht); fee_clips.arm() rechnet das um.

Blender-Koordinaten wie ueberall: Z oben, die Figur schaut nach -Y, ihre linke Seite ist +X.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

E = None            # einheit_bauen (Baukasten); von dort gesetzt
FIGUR = None        # die gebaute Figur (fuer die Zusatzbilder)

QUELLE = os.environ.get('FEE_VORLAGE', r'D:\game\gymnastikschuh\out\golem_groesse\stufen\engel.hart.glb')      # ohne die Knoechelknochen von knoechel_weich.mjs
HOEHE = 1.70        # Sohle bis Spitze des Kopfschuhs (der Golem ist 4 m hoch exportiert); mit 1,74 stiessen
                    # Kopfschuh und Fluegel in einigen Zellen oben an den Rand


def V(x, y, z):
    return Vector((x, y, z))


X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)

# Farben (sRGB), in einheit_bauen.FARBEN eingehaengt. Gemessen am Golem (Median der Textur
# ueber die Flaechen je Material): Haut 246/230/224 (Albino), Latex und Anzug 239/179/197,
# Gummibaender 231/173/190, Sohle 205/162/54. Einfassung und Schleife sind im Golem Latex; hier
# einen Hauch dunkler, damit Schuhrand und Schleife im Sprite eine Linie bekommen.
# Keine Farbe darf dem Tuch (#E9D7A8) auf 0,03 nahekommen.
FARBEN = {
    'fk_haut': '#F6E6E0',
    'fk_rosa': '#EFB3C5',           # Anzug, Streben, Latex der Schuhe
    'fk_rand': '#E09CB2',           # Einfassung und Schleife der Schuhe
    'fk_band': '#E7ADBE',           # Gummibaender an Schuh, Bein, Arm und Hals
    'fk_sohle': '#CDA236',
    'fk_ader': '#8C7BAA',           # Adern und Rand der Fluegel
    'fk_perl': '#FBDDEB',           # helle Adern und Tupfen (Probe mit den Fluegeln des Falters, fee_fein.fluegel_sprite)
}
# Die Adern sind Zeichnung auf dem Fluegel, keine Kante: zwischen ihnen und dem Tuch keine Linie.
OHNE_GRENZEN = (('fk_ader', 'tuch', 'fk_perl'),)

MATERIAL_TAUSCH = {
    'Haut': 'fk_haut', 'Schulter': 'fk_haut',
    'Anzug': 'fk_rosa', 'Streben': 'fk_rosa', 'Schuh_Latex': 'fk_rosa',
    'Schuh_Einfassung': 'fk_rand', 'Schuh_Schleife': 'fk_rand',
    'Schuh_Gummiband': 'fk_band', 'Beinband': 'fk_band', 'Armband': 'fk_band', 'Halsband': 'fk_band',
    'Schuh_Sohle': 'fk_sohle',
    'Flag': 'tuch',                 # die Raute auf der Brust: wie beim Golem in der Stammesfarbe
}

KNOCHEN = {'hips': 'hips', 'spine': 'spine', 'chest': 'chest', 'upperChest': 'upper_chest', 'neck': 'neck', 'head': 'head'}
for _g, _e in (('left', '.L'), ('right', '.R')):
    KNOCHEN.update({_g + 'Shoulder': 'shoulder' + _e, _g + 'UpperArm': 'upper_arm' + _e, _g + 'LowerArm': 'forearm' + _e,
                    _g + 'Hand': 'hand' + _e, _g + 'UpperLeg': 'thigh' + _e, _g + 'LowerLeg': 'shin' + _e,
                    _g + 'Foot': 'foot' + _e, _g + 'Toes': 'toe' + _e})

GELENK = {}         # Knochenkopf je neuem Namen (Welt, nach dem Skalieren)
MASS = 1.0          # Faktor Golem -> Feenkoenigin
FLUEGEL_BAU = None  # andere Fluegel fuer die Sheets (fee_fein.fluegel_sprite)
KOPF = (1.08, 0.95) # Kopfschuh gegen den Golem: Breite, Laenge (Nutzervorgabe 2026-12-28); None = wie beim Golem
TEXTUR = False      # True: Texturen und Materialien des Golems bleiben (fee_fein.py), sonst flache Farben

# Fluegel: (Knochen, Achse in Grad ueber der Waagerechten, Laenge, groesste Breite, Wurzel ueber
# dem Kopf von upper_chest, Adern als Bruchteile des Umrisses). Gebaut flach zur Seite in der
# Ebene des Rueckens; fee_clips.fluegel schwenkt sie nach hinten.
FLUEGEL = [
    ('wing_up', 46.0, 0.44, 0.140, 0.030, (0.30, 0.50, 0.70)),
    ('wing_low', -48.0, 0.30, 0.112, -0.060, (0.50,)),
]
FLUEGEL_RINGE = (0.16, 0.32, 0.48, 0.64, 0.78, 0.90, 0.955, 1.0)   # der letzte Ring ist der Rand
FLUEGEL_WOELBUNG = 0.045        # so weit biegt sich die Spitze nach hinten (sonst von der Seite nur ein Strich)
FLUEGEL_DICKE = 0.004


def sp(v, s):
    return V(v.x * s, v.y, v.z)


def arm_punkte(s):
    """Schulter-, Ellbogen-, Handgelenk der Ruhehaltung (T-Pose), Richtung Oberarm d und Unterarm f."""
    e = '.L' if s > 0 else '.R'
    schulter, ellbogen, hand = GELENK['upper_arm' + e], GELENK['forearm' + e], GELENK['hand' + e]
    return schulter, ellbogen, hand, (ellbogen - schulter).normalized(), (hand - ellbogen).normalized()


# =============================================================================
# Golem laden
# =============================================================================

HALB = {'leftHandHalb': ('leftLowerArm', 'leftHand'), 'rightHandHalb': ('rightLowerArm', 'rightHand')}


def halb_verteilen(o):
    """Der Golem hat seit 2026-12-25 am Handgelenk einen Hilfsknochen, der halb mit der Hand dreht (--gelenkweich). Hier
    gibt es ihn nicht: sein Gewicht geht je zur Haelfte an Unterarm und Hand, das ergibt dieselbe halbe Drehung."""
    for name, ziele in HALB.items():
        g = o.vertex_groups.get(name)
        if g is None:
            continue
        ziele = [o.vertex_groups.get(z) or o.vertex_groups.new(name=z) for z in ziele]
        for v in o.data.vertices:
            w = next((x.weight for x in v.groups if x.group == g.index), 0.0)
            if w > 0:
                for z in ziele:
                    z.add([v.index], w / 2, 'ADD')
        o.vertex_groups.remove(g)


def golem_laden():
    """Liest den Golem, bringt ihn auf HOEHE (Sohle bei z = 0) und fuegt alle Netze zu einem
    Koerper; Gruppen auf die neuen Knochennamen, Materialien auf die flachen Farben. Liefert den
    Koerper; die Gelenke stehen danach in GELENK."""
    global MASS
    if not os.path.exists(QUELLE):
        raise RuntimeError('Vorlage fehlt: %s (in D:\\game\\gymnastikschuh: '
                           'bash golem_fein/schuhgroesse_bauen.sh engel)' % QUELLE)
    bpy.ops.import_scene.gltf(filepath=QUELLE)
    skelett = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    netze = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == skelett]
    for o in list(bpy.data.objects):
        if o != skelett and o not in netze:
            bpy.data.objects.remove(o)
    if 'leftFootFront' in skelett.data.bones:
        raise RuntimeError('%s hat schon die weichen Knoechel, die Fee macht ihre selbst (fee_gelenke.py): die Stufe davor nehmen, stufen/engel.hart.glb' % QUELLE)
    zmin, zmax = 1e9, -1e9
    for o in netze:
        for v in o.data.vertices:
            z = (o.matrix_world @ v.co).z
            zmin, zmax = min(zmin, z), max(zmax, z)
    MASS = HOEHE / (zmax - zmin)
    skal = Matrix.Translation((0.0, 0.0, -zmin * MASS)) @ Matrix.Scale(MASS, 4)
    mw = skelett.matrix_world.copy()
    for b in skelett.data.bones:
        if b.name in HALB:
            continue
        GELENK[KNOCHEN[b.name]] = skal @ (mw @ b.head_local)
    for o in netze:
        m = o.matrix_world.copy()
        o.parent = None
        o.modifiers.clear()
        o.data.transform(skal @ m)
        o.matrix_world = Matrix.Identity(4)
        if o.data.shape_keys:
            o.shape_key_clear()
        halb_verteilen(o)
        for g in o.vertex_groups:
            g.name = KNOCHEN[g.name]
        for i, mat in enumerate(o.data.materials):
            name = mat.name.split('.')[0] if mat else ''
            if name not in MATERIAL_TAUSCH:
                raise RuntimeError('Material ohne Farbe: %s in %s' % (name, o.name))
            if not TEXTUR or name == 'Flag':
                o.data.materials[i] = E.material(MATERIAL_TAUSCH[name])
    bpy.data.objects.remove(skelett)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    koerper = next(o for o in netze if o.name.startswith('Koerper'))
    bpy.ops.object.select_all(action='DESELECT')
    for o in netze:
        o.select_set(True)
    bpy.context.view_layer.objects.active = koerper
    bpy.ops.object.join()
    koerper.name = 'Koerper'
    for a in list(koerper.data.attributes):          # Punktfarben brauchen wir nicht (flache Farben)
        if not TEXTUR and a.name in ('Color', 'Col', 'COLOR_0') and not a.is_internal:
            koerper.data.attributes.remove(a)
    E.log('  Golem: Massstab %.4f (Golem %.3f m -> %.2f m), %d Punkte, %d Flaechen, Materialien %s' % (
        MASS, zmax - zmin, HOEHE, len(koerper.data.vertices), len(koerper.data.polygons),
        [m.name for m in koerper.data.materials]))
    if KOPF:
        kopf_formen(koerper, *KOPF)
    return koerper


def skelett_bauen():
    """Knochennamen wie bei den Fusseinheiten, Koepfe an den Gelenken des Golems, Rollen 0.
    Dazu je Seite wing_up und wing_low (an upper_chest) und die Schurzknochen als Attrappen."""
    G = GELENK
    hand_lang = 0.30 * MASS         # Hand-Schuh ab dem Handgelenk (Golem: 0,35 m bei 4 m)
    k = [
        ('hips', None, G['hips'], G['spine']),
        ('spine', 'hips', G['spine'], G['chest']),
        ('chest', 'spine', G['chest'], G['upper_chest']),
        ('upper_chest', 'chest', G['upper_chest'], G['neck']),
        ('neck', 'upper_chest', G['neck'], G['head']),
        ('head', 'neck', G['head'], G['head'] + V(0, 0, 0.14)),
        ('flap_front', 'hips', G['hips'] + V(0, -0.10, 0.0), G['hips'] + V(0, -0.10, -0.20)),
        ('flap_back', 'hips', G['hips'] + V(0, 0.12, 0.0), G['hips'] + V(0, 0.12, -0.20)),
    ]
    for s, e in ((1, '.L'), (-1, '.R')):
        schulter, ellbogen, hand, d, f = arm_punkte(s)
        k += [
            ('shoulder' + e, 'upper_chest', G['shoulder' + e], schulter),
            ('upper_arm' + e, 'shoulder' + e, schulter, ellbogen),
            ('forearm' + e, 'upper_arm' + e, ellbogen, hand),
            ('hand' + e, 'forearm' + e, hand, hand + f * hand_lang),
            ('thigh' + e, 'hips', G['thigh' + e], G['shin' + e]),
            ('shin' + e, 'thigh' + e, G['shin' + e], G['foot' + e]),
            ('foot' + e, 'shin' + e, G['foot' + e], G['toe' + e]),
            ('toe' + e, 'foot' + e, G['toe' + e], G['toe' + e] + V(0, -0.065, -0.012)),
        ]
    arm = bpy.data.armatures.new('Skelett')
    ob = bpy.data.objects.new('Skelett', arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for name, eltern, kopf, ende in k:
        b = arm.edit_bones.new(name)
        b.head, b.tail = kopf, ende
        b.roll = 0.0
        if eltern:
            b.parent = arm.edit_bones[eltern]
            b.use_connect = (arm.edit_bones[eltern].tail - kopf).length < 1e-5
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in ('flap_front', 'flap_back'):
        arm.bones[n].use_deform = False
    return ob


# =============================================================================
# Fluegel
# =============================================================================

def wurzel(koerper, s, z):
    """Punkt auf dem Ruecken (Ruhehaltung) neben der Wirbelsaeule, 1,2 cm hinter der Haut."""
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(koerper, dg)
    von = V(0.035 * s, 0.6, z)
    ort, _, _, _ = bvh.ray_cast(von, V(0, -1, 0))
    if ort is None:
        raise RuntimeError('Ruecken bei z = %.3f nicht getroffen' % z)
    return ort + V(0, 0.012, 0)


def umriss(laenge, breite, n=24):
    """Blatt entlang der Achse (Ursprung an der Wurzel): Punkte (entlang, quer), erst die obere
    Kante zur Spitze, dann die untere zurueck. Breiteste Stelle bei 55 % der Laenge."""
    norm = (0.545 ** 0.6) * (0.455 ** 0.5)
    seite = []
    for i in range(1, n + 1):
        t = i / n
        h = breite * (t ** 0.6) * ((1.0 - t) ** 0.5) / norm
        seite.append((t * laenge, h))
    oben = seite
    unten = [(a, -h) for a, h in reversed(seite[:-1])]
    return oben + unten


def fluegel_bauen(koerper, skelett):
    """Je Seite zwei Fluegel als duenne, leicht nach hinten gewoelbte Faecher aus der Wurzel:
    Flaeche im Tuch (Stammesfarbe), Adern und Rand in fk_ader. Starr an ihrem Knochen."""
    teile = []
    arm = skelett.data
    bpy.context.view_layer.objects.active = skelett
    wurzeln = {}
    for name, achse, laenge, breite, hoch, adern in FLUEGEL:
        for s, e in ((1, '.L'), (-1, '.R')):
            wurzeln[name + e] = wurzel(koerper, s, GELENK['upper_chest'].z + hoch)
    bpy.ops.object.mode_set(mode='EDIT')
    for knochen, w in wurzeln.items():
        b = arm.edit_bones.new(knochen)
        b.head, b.tail = w, w + V(0, 0, 0.10)
        b.roll = 0.0
        b.parent = arm.edit_bones['upper_chest']
    bpy.ops.object.mode_set(mode='OBJECT')     # Fluegelknochen verformen (starr) nur die Fluegel; der Koerper hat keine Gruppe dafuer
    for name, achse, laenge, breite, hoch, adern in FLUEGEL:
        pkte2 = umriss(laenge, breite)
        m = len(pkte2)
        ader_spalten = {min(m - 2, max(0, int(round(a * (m - 1))))) for a in adern}
        for s, e in ((1, '.L'), (-1, '.R')):
            w = wurzeln[name + e]
            a = math.radians(achse)
            u = V(math.cos(a) * s, 0, math.sin(a))          # Achse des Fluegels (seitlich, hoch)
            q = V(-math.sin(a) * s, 0, math.cos(a))         # quer dazu in der Ebene des Rueckens
            if s < 0:
                q = -q                                       # gespiegelt: dieselbe Reihenfolge der Kanten
            bm = bmesh.new()
            mitte = bm.verts.new(w)
            ringe = []
            for r in FLUEGEL_RINGE:
                ring = []
                for along, quer in pkte2:
                    p = w + (u * along + q * quer) * r
                    # Woelbung nach hinten, mit dem Abstand von der Wurzel quadratisch
                    abstand = ((u * along + q * quer) * r).length / laenge
                    ring.append(bm.verts.new(p + V(0, FLUEGEL_WOELBUNG * abstand * abstand, 0)))
                ringe.append(ring)
            for j in range(m - 1):
                f = bm.faces.new((mitte, ringe[0][j], ringe[0][j + 1]))
                f.material_index = 1 if j in ader_spalten else 0
            for i in range(len(ringe) - 1):
                for j in range(m - 1):
                    f = bm.faces.new((ringe[i][j], ringe[i + 1][j], ringe[i + 1][j + 1], ringe[i][j + 1]))
                    rand = i == len(ringe) - 2
                    f.material_index = 1 if (rand or j in ader_spalten) else 0
            # Rand auch an der Wurzelseite (erste und letzte Spalte)
            ob = E.objekt('Fluegel_%s%s' % (name, e), bm, ['tuch', 'fk_ader'], glatt=False)
            E.dicke(ob, FLUEGEL_DICKE, nach_aussen=True, gleich=False)
            E.starr(ob, skelett, name + e)
            teile.append(ob)
    E.log('  Fluegel: %s' % ', '.join('%s Wurzel (%.3f, %.3f, %.3f)' % (k, w.x, w.y, w.z) for k, w in wurzeln.items()))
    return teile


# =============================================================================
# Figur
KOPF_RAND = (0.067, 1.4345)       # y, z am hinteren Ende des Schuhrands
KOPF_MITTE = (0.023, 1.475)       # y, z in der Mitte des Halses am Rand: der Punkt bleibt beim Kuerzen stehen
KOPF_NEIGT = math.radians(41.0)   # Sohle und Rand gegen die Waagrechte


def kopf_formen(koerper, breite, laenge):
    """Dieselbe Rechnung wie gymnastikschuh/golem_fein/kopf_form.mjs (Engelsgolemin), Masse immer in beiden aendern.
    Kopfschuh quer und laengs der Sohle skalieren, seine Hoehe ueber der Sohle bleibt. Haut, Baender und Schleife gehen mit,
    am Hals laeuft es bis zum Ansatz der Schultern weich aus."""
    def st(a, b, x):
        u = max(0.0, min(1.0, (x - a) / (b - a)))
        return u * u * (3 - 2 * u)
    c, s = math.cos(KOPF_NEIGT), math.sin(KOPF_NEIGT)      # laengs zur Spitze: (y, z) = (-c, s)
    n = 0
    for v in koerper.data.vertices:
        x, y, z = v.co
        if z < 1.404 or abs(x) > 0.13:
            continue
        unter = -(y - KOPF_RAND[0]) * s - (z - KOPF_RAND[1]) * c     # Abstand unter der Ebene des Schuhrands
        m = st(1.404, 1.436, z) * (1 - st(0.024, 0.078, unter))
        if m <= 0:
            continue
        weg = (-(y - KOPF_MITTE[0]) * c + (z - KOPF_MITTE[1]) * s) * (laenge - 1) * m
        v.co = (x * (1 + (breite - 1) * m), y - c * weg, z + s * weg)
        n += 1
    koerper.data.update()
    E.log('  Kopf: Breite x %.3f, Laenge x %.3f, %d Punkte' % (breite, laenge, n))


# =============================================================================

def figur_bauen():
    global FIGUR
    koerper = golem_laden()
    skelett = skelett_bauen()
    E._binden(koerper, skelett)
    leer = sum(1 for v in koerper.data.vertices if not v.groups)
    if leer:
        raise RuntimeError('%d Punkte des Golems ohne Gewicht' % leer)
    bpy.context.view_layer.update()
    teile = (FLUEGEL_BAU or fluegel_bauen)(koerper, skelett)
    alle = [koerper] + teile
    E.log('  Teile:', ', '.join(o.name for o in alle))
    E.log('  Gelenke: Huefte %.3f, Knie %.3f, Knoechel %.3f, Schulter %.3f, Hals %.3f m' % (
        GELENK['thigh.L'].z, GELENK['shin.L'].z, GELENK['foot.L'].z, GELENK['upper_arm.L'].z, GELENK['neck'].z))
    skelett.hide_render = True
    if E.MODUS == 'sheets':
        import fee_menue, fee_gelenke
        fee_menue.mittelfuss(skelett, koerper)
        fee_gelenke.anlegen(skelett, koerper)
    FIGUR = E.bewegung.Figur(skelett, koerper, arm_punkte, GELENK['thigh.L'], GELENK['shin.L'], GELENK['foot.L'],
                             {o.name: o for o in alle})
    if E.MODUS == 'sheets':
        FIGUR.nach.append(fee_menue.fuesse_schieben)
    return FIGUR


# =============================================================================
# Zusatzbilder zum Entwurf
# =============================================================================

def kopf_bilder(name, kam, ton='blau'):
    """Fluegel und Oberkoerper gross (hinten, schraeg hinten, Seite, schraeg vorn) und das
    Schweben von der Seite mit einer Bodenlinie."""
    np = E.np
    teile = []
    for drehung in (180, 135, 90, 30):
        E.kamera_stellen(kam, drehung, 10, V(0, 0.05, 1.25), 1.25, (1200, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 4)
        gross = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 6, glut=g)
        teile.append(gross.reshape(600, 2, 600, 2, 3).mean(axis=(1, 3)))
    E.speichern(os.path.join(E.BILDER, name + '_fluegel.png'), np.concatenate(teile, axis=1))
    teile = []
    for drehung in (90, 20):
        E.kamera_stellen(kam, drehung, 0, V(0, 0, 0.95), 2.2, (1100, 1200))
        a, m, g = E.aufnehmen_comic(E.TMP, 3)
        bild = E.mit_kontur(E.toenen(a, m, E.STAMM_FARBEN[ton]), 4, glut=g)
        boden = int(round(600 + 0.95 / 2.2 * 1200)) - 1          # Zeile von z = 0
        bild[boden:boden + 3, :, :] = (0.2, 0.2, 0.2)
        teile.append(bild)
    E.speichern(os.path.join(E.BILDER, name + '_schweben.png'), np.concatenate(teile, axis=1))
