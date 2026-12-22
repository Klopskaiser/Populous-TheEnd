# -*- coding: utf-8 -*-
"""Vorschau der gerenderten Sheets (Python mit Pillow, ohne Blender).

    python vorschau.py <ordner mit sheets> <ausgabeordner> [anim,anim,...]

Schreibt je Animation <einheit>_<anim>.png (das Sheet dreifach vergroessert, Lendenschurz in
Blau, auf gruenem Grund) und fuer die ganze Einheit <einheit>.gif: alle Animationen
nebeneinander in Bewegung, oben schraeg von vorn rechts, unten schraeg von hinten links
(Zeilen 5 und 8 des Sheets), in den Stammesfarben Blau und Rot. Leichen und Flug sind wie im
Spiel um 90 Grad im Uhrzeigersinn gedreht (dort liegt die Zelle quer).
"""
import json
import os
import sys

from PIL import Image

B, H = 64, 96
LIEGEND = ('dead_back', 'dead_front', 'airborne')       # diese Zellen dreht das Spiel um 90 Grad
GRUND = (107, 128, 97)
TON = {'blau': (0.35, 0.55, 1.0), 'rot': (1.0, 0.3, 0.25)}


def getoent(sheet, maske, ton):
    """Farbe * mix(1, Ton, Maske), wie im Spiel."""
    r, g, b, a = sheet.split()
    kan = []
    for k, t in zip((r, g, b), ton):
        tab = Image.merge('L', (maske,)) if False else maske
        kan.append(Image.composite(k.point(lambda v, t=t: int(v * t)), k, tab))
    return Image.merge('RGBA', (*kan, a))


def laden(ordner, anim, ton):
    sheet = Image.open(os.path.join(ordner, anim + '.png')).convert('RGBA')
    pfad = os.path.join(ordner, anim + '_mask.png')
    if os.path.exists(pfad):
        sheet = getoent(sheet, Image.open(pfad).convert('L'), ton)
    return sheet


def auf_grund(bild, fach):
    aus = Image.new('RGB', bild.size, GRUND)
    aus.paste(bild, (0, 0), bild)
    return aus.resize((bild.width * fach, bild.height * fach), Image.NEAREST)


def main():
    global B, H
    ordner, ziel = sys.argv[1], sys.argv[2]
    einheit = os.path.basename(os.path.normpath(ordner))
    os.makedirs(ziel, exist_ok=True)
    manifest = json.load(open(os.path.join(ordner, 'manifest.json'), encoding='utf-8'))
    B, H = manifest.get('frame_width', B), manifest.get('frame_height', H)     # Tiere: eigene Zellgroesse
    alle = sorted(f[:-4] for f in os.listdir(ordner) if f.endswith('.png') and not f.endswith('_mask.png'))
    wahl = sys.argv[3].split(',') if len(sys.argv) > 3 else alle
    for anim in wahl:
        blatt = laden(ordner, anim, TON['blau'])
        if anim in LIEGEND:
            zellen = [blatt.crop((k * B, 0, (k + 1) * B, H)).rotate(-90, expand=True) for k in range(blatt.width // B)]
            blatt = Image.new('RGBA', (len(zellen) * H, B))
            for k, z in enumerate(zellen):
                blatt.paste(z, (k * H, 0))
        auf_grund(blatt, 3).save(os.path.join(ziel, '%s_%s.png' % (einheit, anim)))
    # GIF: 20 Bilder je Sekunde, 6 Sekunden
    reihenfolge = ['stand', 'idle', 'eat', 'walk', 'cast', 'punch', 'kick', 'shove', 'attack', 'jump', 'carry', 'carry_walk', 'carry_boards', 'carry_boards_walk', 'carry_meat', 'carry_meat_walk', 'sit', 'roll',
                   'drown', 'airborne', 'fly', 'dead_back', 'dead_front']
    anims = [a for a in reihenfolge if a in alle]
    fach = 2
    sheets = {(a, t): laden(ordner, a, TON[t]) for a in anims for t in TON}
    breit = [H if a in LIEGEND else B for a in anims]                  # Leichen und Flug liegen quer
    links = [sum(breit[:i]) for i in range(len(anims))]
    bilder = []
    for tick in range(120):
        zeit = tick / 20.0
        bild = Image.new('RGB', (sum(breit) * fach, 2 * H * fach), GRUND)
        for i, a in enumerate(anims):
            fps = manifest['anims'].get('dead' if a.startswith('dead') else a, {}).get('fps', 2)
            for zeile, (ansicht, ton) in enumerate(((4, 'blau'), (7, 'rot'))):
                s = sheets[a, ton]
                n = s.width // B
                zeilen = s.height // H
                k = int(zeit * fps) % n
                z = s.crop((k * B, (ansicht if zeilen == 8 else 0) * H, (k + 1) * B, ((ansicht if zeilen == 8 else 0) + 1) * H))
                oben = 0
                if a in LIEGEND:
                    z, oben = z.rotate(-90, expand=True), H - B
                z = z.resize((z.width * fach, z.height * fach), Image.NEAREST)
                bild.paste(z, (links[i] * fach, (zeile * H + oben) * fach), z)
        bilder.append(bild.quantize(colors=128, method=Image.MEDIANCUT, dither=Image.NONE))
    bilder[0].save(os.path.join(ziel, einheit + '.gif'), save_all=True, append_images=bilder[1:], duration=50, loop=0)
    print('Vorschau:', ', '.join(wahl), '->', ziel)


main()
