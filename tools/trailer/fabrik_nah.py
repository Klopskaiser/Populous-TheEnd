# -*- coding: utf-8 -*-
"""Trailer Nr. 6: die Dampfmaschinenhalle fuer die Naehe. Dieselbe Bauvorschrift wie im Spiel (tools/gebaeude/modelle/dampfhalle.py), nur mit
feinen Texturen (512 statt 64 px) und mehr Ecken an Schornsteinen, Kessel, Rohren und Raedern. Am Spiel aendert sich nichts.

    blender-launcher.exe --background --factory-startup --python fabrik_nah.py -- dampf - <arbeitsordner> dampfhalle
    Protokoll: <arbeitsordner>/bau_protokoll.txt, Ergebnis: <arbeitsordner>/modelle/buildings/steam_factory.glb (rund 1 min)
"""
import importlib.util
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
GEBAEUDE = os.path.normpath(os.path.join(HIER, '..', 'gebaeude'))
sys.path.insert(0, GEBAEUDE)


def tauschen(text, *paare):
    for alt, neu in paare:
        if alt not in text:
            raise RuntimeError('In der Bauvorschrift nicht gefunden: ' + alt)
        text = text.replace(alt, neu)
    return text


KERN = (('N = 256  ', 'N = 1024  '), ('TEX_PX = 64  ', 'TEX_PX = 512  '),
        ("def dreh(b, profil, mat, seg=16,", "def dreh(b, profil, mat, seg=48,"),
        ("def rohr(b, pfad, r, mat, seg=8,", "def rohr(b, pfad, r, mat, seg=20,"))
HALLE = (('SEG = 12 ', 'SEG = 44 '),
         ("(0.75, 3.72), (0.32, 3.86)], 'dampfhalle_kessel', seg=10)", "(0.93, 3.58), (0.75, 3.72), (0.55, 3.81), (0.32, 3.86)], 'dampfhalle_kessel', seg=44)"),
         ("'dampfhalle_kupfer',\n             seg=6)", "'dampfhalle_kupfer',\n             seg=28)"),
         ('am = RK * math.cos(math.radians(18)) + 0.03', 'am = RK + 0.012'),
         ("0.14, 'eisen',\n         seg=6, enden=False)", "0.14, 'eisen',\n         seg=24, enden=False)"),
         ("'dampfhalle_kessel', seg=8,", "'dampfhalle_kessel', seg=32,"))


class Lader(importlib.machinery.SourceFileLoader):
    """Laedt dampfhalle.py mit den feineren Werten."""
    def get_data(self, pfad):
        roh = super().get_data(pfad)
        if pfad.endswith('dampfhalle.py'):
            return tauschen(roh.decode('utf-8').replace('\r\n', '\n'), *HALLE).encode('utf-8')
        return roh

    def path_stats(self, pfad):
        raise OSError                       # kein Zwischenspeicher, weder lesen noch schreiben


def spec_aus_datei(name, pfad, _alt=importlib.util.spec_from_file_location):
    return _alt(name, pfad, loader=Lader(name, pfad)) if pfad.endswith('dampfhalle.py') else _alt(name, pfad)


importlib.util.spec_from_file_location = spec_aus_datei
pfad = os.path.join(GEBAEUDE, 'gebaeude_bauen.py')
with open(pfad, encoding='utf-8') as f:
    kern = tauschen(f.read(), *KERN)
__file__ = pfad
exec(compile(kern, pfad, 'exec'), globals())
