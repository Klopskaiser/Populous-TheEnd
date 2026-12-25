# -*- coding: utf-8 -*-
"""Wie weit knicken die Handgelenke? Aufruf: -- <einheit> handgelenke [clip,menue:clip] (Figur aus dem letzten `menue`-Bau,
kein Netzbau, wenige Sekunden). Schreibt je Clip und Seite die groessten Winkel der Hand gegen den Unterarm ins Protokoll:
knick = Winkel zwischen Unterarm und Hand, beuge = Anteil zur Handflaeche (+) oder zum Handruecken (-), kipp = Anteil zur
Daumenseite (+), dreh = Verdrehung um den Unterarm."""
import math

from mathutils import Quaternion, Vector

import bewegung as B

GRENZE = 35.0           # ab hier sieht es abgeknickt aus; mit * markiert


def winkel(fig, p, s):
    e = '.L' if s > 0 else '.R'
    f = Vector(B.A['f', s]).normalized()
    innen = (Vector((f.z, 0, -f.x)) * s).normalized()
    vorn = (Vector((0, -1, 0)) - f * f.dot(Vector((0, -1, 0)))).normalized()
    r = fig.G(p, 'forearm' + e).inverted() @ fig.G(p, 'hand' + e)
    h = r @ f
    knick = math.degrees(f.angle(h))
    ohne = f.rotation_difference(h).inverted() @ r          # was nach dem Knick bleibt, ist die Verdrehung
    if ohne.w < 0:
        ohne = Quaternion((-ohne.w, -ohne.x, -ohne.y, -ohne.z))
    dreh = math.degrees(2 * math.atan2(Vector((ohne.x, ohne.y, ohne.z)).dot(f), ohne.w))
    return knick, math.degrees(math.atan2(h.dot(innen), h.dot(f))), math.degrees(math.atan2(h.dot(vorn), h.dot(f))), dreh


def messen(fig, einheit, namen, log, menue_clips, fps=30):
    """Liefert die Zahl der Clips ueber GRENZE."""
    clips = [(c['name'], c['n'], lambda i, c=c: B.bild(fig, c, einheit, i)) for c in B.CLIPS.get(einheit, [])]
    clips += [('menue:' + n, int(round(d * fps)) // 3, lambda i, fn=fn, d=d: fn(fig, 3 * i / fps, d)) for n, fn, d in menue_clips]
    zu_weit = 0
    for name, n, hole in clips:
        if namen and name not in namen:
            continue
        reihe = {1: [], -1: []}
        for i in range(n):
            p = hole(i)
            p = B.P(p)
            for s in (1, -1):
                reihe[s].append(winkel(fig, p, s))
        for s in (1, -1):
            i = max(range(n), key=lambda k: reihe[s][k][0])
            w = reihe[s][i]
            schlecht = w[0] > GRENZE or max(abs(a[3]) for a in reihe[s]) > 80.0
            zu_weit += schlecht
            zeit = '%5.2f s' % (3 * i / fps) if name.startswith('menue:') else 'Bild %2d' % i
            log('  %-16s %s %s knick %5.1f (beuge %6.1f, kipp %6.1f) dreh %6.1f  groesste dreh %5.1f  %s' % (
                name, 'L' if s > 0 else 'R', '*' if schlecht else ' ', *w, max(abs(a[3]) for a in reihe[s]), zeit))
    return zu_weit
