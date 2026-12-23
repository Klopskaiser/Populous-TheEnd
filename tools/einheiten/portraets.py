# -*- coding: utf-8 -*-
"""Portraets der sechs Schamaninnen fuer das Kampagnenmenue (2026-12-22): schneidet die Koepfe aus
den Entwurfsbildern der Baukette (<einheit>_kopf.png bzw. _ruhe.png) und nimmt den Grund heraus.

    python portraets.py <ordner mit den entwurfsbildern> [werewolf,lamia]

Schreibt assets/ui/campaign/portrait_<schamanin>.png (192 x 192, Python mit Pillow)."""
import os
import sys

import numpy as np
from PIL import Image

ZIEL = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'ui', 'campaign'))
GRUND = (107, 128, 97)
# Schamanin -> (Bild, linke obere Ecke x, y, Kantenlaenge) in Bildpunkten der Vorlage
AUSSCHNITT = {
    'werewolf': ('werwoelfin_wild_kopf', 110, 98, 378),          # bis 2026-12-23: ('werwoelfin_kopf', 90, 60, 420)
    'lamia': ('lamia_kopf', 134, 80, 332),
    'dragon_maid': ('drachenmaid_kopf', 750, 60, 340),
    'fairy_queen': ('feenkoenigin_ruhe', 306, 100, 270),
    'harpy': ('harpie_kopf', 130, 84, 340),
    'fox_mage': ('fuchsmagierin_kopf', 112, 50, 376),
}

os.makedirs(ZIEL, exist_ok=True)
wahl = sys.argv[2].split(',') if len(sys.argv) > 2 else list(AUSSCHNITT)
for name in wahl:
    bild, x, y, k = AUSSCHNITT[name]
    a = np.asarray(Image.open(os.path.join(sys.argv[1], bild + '.png')).convert('RGB').crop((x, y, x + k, y + k))).astype(int)
    frei = np.abs(a - np.array(GRUND)).max(axis=2) < 10
    aus = np.dstack([a, np.where(frei, 0, 255)]).astype(np.uint8)
    aus[frei, :3] = 20                      # dunkler Rand beim Verkleinern statt gruenem
    Image.fromarray(aus, 'RGBA').resize((192, 192), Image.LANCZOS).save(os.path.join(ZIEL, 'portrait_%s.png' % name))
    print(name)
