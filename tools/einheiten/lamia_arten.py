# -*- coding: utf-8 -*-
"""Kopfformen der Lamia zur Auswahl (seit 2026-12-25), nach dem Muster von harpie_arten.py.

Nutzervorgabe 2026-12-25: spitze Ohren weg wie bei der Harpie, keine Kante am Halsansatz, Hals etwas kuerzer (aber nicht gedrungen), der Kopf
darf runder werden. waehlen() ersetzt die Vorgaben in lamia_kopf.py und lamia_fein.MASS. Ansehen:

    ... lamia_kopf_probe.py -- bueste|nackt|maul <name>[_hals<mm>][_zopfhoch|_zopftief]          z. B. python_hals15: Hals 15 mm kuerzer
"""
import re

import lamia_fein as LF
import lamia_kopf as K

ARTEN = {
    # Form wie bisher, nur ohne Ohren und Kante
    'viper': {},
    # die bisherige Viper, Kanten und Leiste gerundet, Scheitel gewoelbt, Schnauze stumpfer
    'sanft': {
        'oben': [(-0.072, 0.003, 0.034, 0.042), (-0.048, 0.006, 0.047, 0.067), (-0.018, 0.010, 0.053, 0.080), (0.014, 0.011, 0.052, 0.076),
                 (0.045, 0.009, 0.046, 0.064), (0.075, 0.003, 0.037, 0.053), (0.099, -0.003, 0.0285, 0.0435), (0.116, -0.007, 0.021, 0.033), (0.126, -0.010, 0.0135, 0.022)],
        'leiste': ((0.0400, 0.0860, 0.0225), (0.0580, 0.0300, 0.0330), 0.0055, 0.0070, 0.020), 'rinne': 0.0012,
        'schaedel': ((0, -0.018, 0.007), (0.0820, 0.0610, 0.0520)), 'auge': (0.0465, 0.0640, 0.0135), 'schraeg': 10.0,
        'loch': (0.0165, 0.1310, -0.0030), 'grube': (0.0435, 0.0950, 0.0040),
    },
    # Python: hoher runder Schaedel, volle Backen, stumpfe Schnauze
    'python': {
        'oben': [(-0.062, 0.006, 0.042, 0.048), (-0.044, 0.011, 0.056, 0.067), (-0.018, 0.015, 0.063, 0.077), (0.014, 0.015, 0.062, 0.076),
                 (0.045, 0.011, 0.055, 0.068), (0.073, 0.004, 0.0455, 0.058), (0.095, -0.002, 0.0365, 0.049), (0.111, -0.006, 0.0285, 0.039), (0.120, -0.008, 0.0215, 0.029)],
        'unten': [(-0.040, -0.022, 0.031, 0.064), (-0.010, -0.029, 0.030, 0.066), (0.025, -0.033, 0.0265, 0.055), (0.058, -0.034, 0.0225, 0.043),
                  (0.086, -0.033, 0.0180, 0.0335), (0.106, -0.031, 0.0130, 0.0255), (0.117, -0.029, 0.0085, 0.0165)],
        'leiste': None, 'rinne': 0.0, 'druese': ((0.0500, -0.0200, -0.0060), (0.0360, 0.0460, 0.0380), 0.026),
        'schaedel': ((0, -0.018, 0.012), (0.0800, 0.0620, 0.0620)), 'auge': (0.0495, 0.0620, 0.0165), 'schraeg': 6.0,
        'loch': (0.0175, 0.1335, 0.0010), 'grube': (9.0, 0.0, 0.0),
        'fang_x': 0.0030,
    },
    # Natter: glattes Oval, kaum breiter als der Hals, grosse runde Augen, grosse Schilde auf dem Kopf
    'natter': {
        'oben': [(-0.062, 0.002, 0.042, 0.048), (-0.044, 0.007, 0.053, 0.060), (-0.020, 0.011, 0.058, 0.067), (0.014, 0.012, 0.057, 0.068),
                 (0.045, 0.009, 0.051, 0.063), (0.073, 0.004, 0.0425, 0.054), (0.096, -0.001, 0.0345, 0.0445), (0.113, -0.005, 0.0265, 0.034), (0.122, -0.007, 0.0195, 0.0245)],
        'unten': [(-0.040, -0.022, 0.029, 0.054), (-0.010, -0.029, 0.028, 0.058), (0.025, -0.032, 0.0245, 0.052), (0.058, -0.033, 0.0205, 0.041),
                  (0.087, -0.032, 0.0160, 0.0315), (0.108, -0.030, 0.0112, 0.0230), (0.119, -0.028, 0.0070, 0.0140)],
        'leiste': None, 'rinne': 0.0, 'druese': ((0.0380, -0.0200, -0.0060), (0.0340, 0.0460, 0.0340), 0.026),
        'schaedel': ((0, -0.018, 0.009), (0.0720, 0.0620, 0.0590)), 'auge': (0.0455, 0.0620, 0.0150), 'schraeg': 3.0,
        'loch': (0.0130, 0.1355, 0.0010), 'grube': (9.0, 0.0, 0.0),
        'auge_r': 0.0172, 'lid': (0.0172, 0.0128, 0.0110), 'schilde': 0.0270,
    },
}

# Mischung: der runde Python mit den grossen Augen der Natter und etwas groesseren Schilden auf dem Scheitel
ARTEN['rund'] = dict(ARTEN['python'], auge=(0.0490, 0.0620, 0.0165), auge_r=0.0182, lid=(0.0182, 0.0128, 0.0112), schraeg=8.0, schilde=0.0205)

IM_SPIEL = 'sanft_hals15_zopfhoch'          # gewaehlt vom Nutzer am 2026-12-25


def waehlen(name):
    t = re.fullmatch(r'(\w+?)(?:_hals(\d+))?(?:_(zopfhoch|zopftief))?', name)
    a, m = ARTEN[t[1]], LF.MASS
    m.ohren = m.ohr_spitz = False
    LF.ZOPF = {'zopfhoch': LF.ZOPF_HOCH, 'zopftief': LF.ZOPF_TIEF}.get(t[3])
    K.HAARGRUND = 0.020 if LF.ZOPF else 0.0
    m.ort = (m.ort[0], m.ort[1], m.ort[2] - int(t[2] or 0) / 1000)
    m.nacken = tuple(z - int(t[2] or 0) / 1000 for z in m.nacken)
    K.OBEN, K.UNTEN = a.get('oben', K.OBEN), a.get('unten', K.UNTEN)
    for wert, feld in (('leiste', 'LEISTE'), ('rinne', 'RINNE'), ('druese', 'DRUESE'), ('gruben', 'LIPPENGRUBEN'), ('schilde', 'SCHILDE'), ('loch', 'LOCH'), ('grube', 'GRUBE')):
        if wert in a:
            setattr(K, feld, a[wert])
    LF.REIF = (0.022, -0.016, 80, True)                       # ohne Ohren laufen die Enden des Reifs unter das Haar an der Schlaefe
    dx = a.get('fang_x', 0.0)
    K.FANG = [(x + dx, *r) for x, *r in K.FANG]
    K.SPIEL_FANG = [(x + dx, *r) for x, *r in K.SPIEL_FANG]
    K.WULST = ((K.WULST[0][0] + dx, *K.WULST[0][1:]), K.WULST[1])
    m.schaedel, m.auge, m.lid_schraeg = a.get('schaedel', m.schaedel), a.get('auge', m.auge), a.get('schraeg', m.lid_schraeg)
    K.SCHEITEL_PLUS = m.schaedel[0][2] + m.schaedel[1][2] - 0.0505
    m.auge_r, m.lid = a.get('auge_r', m.auge_r), a.get('lid', m.lid)
