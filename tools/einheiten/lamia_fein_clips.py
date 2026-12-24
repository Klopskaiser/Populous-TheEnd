# -*- coding: utf-8 -*-
"""Bewegungen der Lamia mit Schlangenkopf fuer die Sheets im Spiel (Einheit lamia_fein, seit 2026-12-24).

Es sind die Clips aus lamia_clips.py; dazu kommt der Unterkiefer: sie faucht beim Schlag, Stoss, Hieb und beim Zaubern.
Die Klauen werden nicht gefaltet (sie steckten sonst ineinander), sondern offen vor der Brust gehalten wie im Menue."""
import bewegung as B
import lamia_clips as L
from bewegung import X

# Unterkiefer je Bild in Grad; ohne Eintrag bleibt das Maul zu, die Faenge sind trotzdem zu sehen
MAUL = {
    'cast': (6, 8, 10, 22, 34, 34, 22, 10),
    'punch': (0, 8, 20, 32, 32, 20, 8, 0),
    'shove': (0, 8, 20, 32, 32, 20, 8, 0),
    'kick': (0, 8, 16, 26, 32, 26, 12, 0),
    'drown': (18, 26, 18, 26),
    'airborne': (20,) * 8,
    'dead_back': (16,),
    'dead_front': (12,),
}


def klauen(hoch=1.0):
    """Haltung der Haende statt beten(): offen nebeneinander."""
    return L.arme(ab=20, vor=8 + 22 * hoch, dreh=10, beuge=58 + 12 * hoch)



# zusaetzliche Angaben an die Clips; im Flug die Arme enger, sonst passen die grossen Klauen nicht in die Zelle
EIGEN = {'idle': (klauen,), 'sit': (klauen,), 'airborne': (104,)}


def _mit_maul(c):
    fn, grad = c['fn'], MAUL.get(c['name'])

    def neu(fig, e, i, n):
        p = fn(fig, e, i, n, *EIGEN.get(c['name'], ()))
        if grad:
            p.L['jaw'] = B.q([(X, grad[i % len(grad)])])
        return p
    return dict(c, fn=neu)


CLIPS = [_mit_maul(c) for c in L.CLIPS]
