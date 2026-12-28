"""Kaserne (warrior_camp): bildet Krieger aus.

Footprint 5 x 5 (Balance.WARRIOR_CAMP_FOOTPRINT), Eingang nach -Y.
Ein kleines Fort: Palisade aus gespitzten Staemmen im Hufeisen um einen Hof, vorn ein
Balkentor, hinten links ein gedrungener Wehrturm als Blockbau mit Eckpfosten, Luken im Holzkragen und
Kegeldach, hinten rechts die Mannschaftshuette (Blockwaende, Schindeldach). Im Hof ein
Uebungspfahl mit Strohbalg und in der Mitte ein Feuerbecken. Seit 2026-12-28 ohne Feldstein
und Lehm (Nutzervorgabe: weniger Stein, mehr Holz); nur das Feuerbecken ist noch aus Stein. Die Turmtuer zeigt nach
Sueden zum Tor, ein Brettersteg fuehrt ueber den Sockelanlauf zur Schwelle.

Aus dem Gebaeudeskript (scripts/buildings/warrior_camp.gd, training_building.gd):
  - keine festen Punkte im Modell: die Warteschlange laeuft 0,9 m ausserhalb des
    Footprints um das Gebaeude, der fertige Krieger erscheint an der Eingangskachel
    (edge_spawn_position), der Lehrling verschwindet waehrend der Ausbildung.
  - Der Platzhalter wollte: Ringmauer um einen Hof, Tor nach vorn, runder Turm mit
    Spitzdach, Schilde an der Aussenwand. Das Modell bleibt dabei.
  - Infoleiste bei 4,4 m: die Turmspitze endet bei 4,2 m.

Farbmarker: Rundschilde stamm_axt (gekreuzte Aexte) ueber dem Tor, vorn schraeg und
an beiden Seiten der Palisade, am Holzkragen des Turms nach West und Nord und an der
Rueckwand der Huette (acht Schilde, keiner zum Hof); dazu stamm_dach an Turmspitze und Huettenfirst und
stamm_pfosten als Kappen der Torpfosten. Kein Netz "Flag".
"""
from gebaeude_bauen import *
import gebaeude_bauen as G


# --- Stammeszeichen: zwei gekreuzte Aexte, Blaetter nach aussen -------------------

def zeichen_axt():
    def axt(zx):
        a = math.radians(36)
        dx, dy = math.sin(a), math.cos(a)
        s = zx * dx + ZY * dy               # am Stiel entlang
        t = zx * dy - ZY * dx               # quer dazu, positiv = aussen
        stiel = (np.abs(t) < 0.06) & (s > -0.64) & (s < 0.60)
        s0 = 0.38
        blatt = ((t > -0.02) & (t < 0.36) & (np.abs(s - s0) < 0.09 + 0.55 * t)
                 & (np.sqrt((s - s0) ** 2 + (t + 0.12) ** 2) < 0.48))
        nacken = (t > -0.15) & (t < 0.0) & (np.abs(s - s0) < 0.08)
        return stiel | blatt | nacken
    return axt(ZX) | axt(-ZX)


zeichen_neu('stamm_axt', zeichen_axt)


# --- Palisade: drei Staemme je Kachel, Bild-oben = Spitze (v laeuft ueber die ganze Hoehe) --

STAEMME_JE_KACHEL = 3


def tex_palisade(rng):
    n = STAEMME_JE_KACHEL
    k = np.floor(XX * n).astype(int) % n
    fu = XX * n - np.floor(XX * n)
    v = 1 - YY
    col = farbe(116, 86, 57) * (0.80 + 0.34 * rng.random((n, 1)))[k]
    col *= (1 + 0.14 * rausch(rng, 70, 4) + 0.05 * rausch(rng, 150, 12))[..., None]
    col *= (0.58 + 0.42 * np.sin(math.pi * fu) ** 0.6)[..., None]          # runde Staemme
    col = mische(col, farbe(28, 20, 14), glatt(0.07, 0.025, np.minimum(fu, 1 - fu)))
    # behauene Spitzen: helleres Holz
    col = mische(col, farbe(170, 136, 92), glatt(0.80, 0.88, v) * 0.55)
    # Querriegel mit Schatten darunter (dort haengen die Schilde)
    riegel = glatt(0.036, 0.026, np.abs(v - 0.60))
    col *= (1 - 0.40 * glatt(0.09, 0.0, 0.57 - v) * (v < 0.57))[..., None]
    holz = farbe(62, 43, 29) * (1 + 0.12 * rausch(rng, 5, 70))[..., None]
    col = mische(col, holz, riegel)
    # Fuss: feucht, etwas Moos
    col *= (0.66 + 0.34 * glatt(0.0, 0.16, v))[..., None]
    moos = glatt(0.4, 1.5, rausch(rng, 14)) * glatt(0.24, 0.03, v)
    return mische(col, farbe(84, 92, 50), moos * 0.6)


textur_neu('kaserne_palisade', tex_palisade, kachel_m=1.0, beidseitig=True)


# --- Blockbau (Nutzervorgabe 2026-12-28: weniger Stein, mehr Holz): vier liegende Staemme je
# Kachel, geschaelt und heller als die Palisade, damit sich Turm und Huette davon abheben

def tex_stammwand(rng):
    n = 4
    k = np.floor(YY * n).astype(int) % n
    fu = YY * n - np.floor(YY * n)
    col = farbe(158, 120, 78) * (0.84 + 0.28 * rng.random((n, 1)))[k]
    col *= (1 + 0.12 * rausch(rng, 4, 70) + 0.05 * rausch(rng, 12, 150))[..., None]
    col *= (0.52 + 0.48 * np.sin(math.pi * fu) ** 0.6)[..., None]          # runde Staemme
    return mische(col, farbe(34, 25, 17), glatt(0.08, 0.03, np.minimum(fu, 1 - fu)))


textur_neu('kaserne_stammwand', tex_stammwand, kachel_m=0.86)


def tex_flamme(rng):
    """Flamme ueber die ganze Hoehe (v = 0 Fuss, 1 Spitze): hellgelb, orange, rote Spitzen."""
    v = 1 - YY + 0.05 * rausch(rng, 5, 2)
    col = mische(np.ones((N, N, 3)) * farbe(255, 214, 96), farbe(250, 142, 30), glatt(0.05, 0.38, v))
    col = mische(col, farbe(206, 58, 16), glatt(0.38, 0.88, v))
    return col * (1 + 0.05 * rausch(rng, 12, 4))[..., None]


textur_neu('kaserne_flamme', tex_flamme, kachel_m=1.0, leucht=0.7)


FLAMME = ((0.0, 0.70), (0.09, 0.93), (0.20, 1.0), (0.34, 0.78), (0.50, 0.50), (0.67, 0.29), (0.84, 0.13))


def flamme(b, z, r, h, seg, profil=FLAMME):
    """Eine einzelne Flamme (Tropfen): unten bauchig, oben in einer S-Form ausgezogen. Drei
    flache Grate winden sich nach oben, damit sie von allen Seiten lebendig aussieht."""
    def achse(t):                              # Mittellinie: erst nach links, die Spitze nach rechts
        return h * (0.13 * t * t - 0.16 * math.sin(math.pi * t) * t), h * 0.07 * math.sin(2 * math.pi * t) * t
    ringe = []
    for t, f in profil:
        mx, my = achse(t)
        dreh_w = 1.5 * t
        ringe.append((t, [(mx + r * f * (1 + 0.22 * math.cos(3 * w)) * math.cos(w + dreh_w),
                           my + r * f * (1 + 0.22 * math.cos(3 * w)) * math.sin(w + dreh_w), z + h * t)
                          for w in (2 * math.pi * k / seg for k in range(seg))]))
    vv = lambda t: 0.04 + 0.92 * t
    for (ta, ra), (tb, rb) in zip(ringe, ringe[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            u0, u1 = k / seg, (k + 1) / seg
            b.flaeche([ra[k], ra[j], rb[j]], [(u0, vv(ta)), (u1, vv(ta)), (u1, vv(tb))], 'kaserne_flamme')
            b.flaeche([ra[k], rb[j], rb[k]], [(u0, vv(ta)), (u1, vv(tb)), (u0, vv(tb))], 'kaserne_flamme')
    ta, ra = ringe[-1]
    for k in range(seg):
        b.flaeche([ra[k], ra[(k + 1) % seg], (*achse(1.0), z + h)],
                  [(k / seg, vv(ta)), ((k + 1) / seg, vv(ta)), ((k + 0.5) / seg, vv(1.0))], 'kaserne_flamme')


def ecke_verkleiden(b, w, r0, z0, r1, z1, breit=0.11, dick=0.045):
    """Pfosten aussen um eine Ecke des Turmachtecks (Winkel w), folgt der Verjuengung."""
    def umriss(r, z):
        c = Vector((math.cos(w), math.sin(w)))
        pts = []
        for sg in (-1, 1):
            wn = w + sg * math.pi / 8                       # Normale der Nachbarflaeche
            n, t = Vector((math.cos(wn), math.sin(wn))), Vector((-math.sin(wn), math.cos(wn))) * sg
            p = c * r + t * breit
            pts.append([p, p + n * dick])
        mitte = c * (r + dick / KOS)
        return [(*p, z) for p in (pts[0][0], pts[0][1], mitte, pts[1][1], pts[1][0])]
    u, o = umriss(r0, z0), umriss(r1, z1)
    for i in range(4):
        m = (Vector(u[i]) + Vector(u[i + 1])) / 2
        q = (Vector(u[i + 1]) - Vector(u[i]))
        poly(b, [u[i], u[i + 1], o[i + 1], o[i]], 'balken', (q.y, -q.x, 0))


def torfluegel(b, sx):
    """Offener Torfluegel, 8 cm dick, zur Hofseite mit zwei Querriegeln."""
    a, c = Vector((sx * 0.68, TOR_Y + 0.10, 0)), Vector((sx * 0.86, TOR_Y + 0.80, 0))
    u = (c - a).normalized()
    n = Vector((-sx, 0.26, 0)).normalized()                 # zur Torweg-Mitte
    n = (n - u * n.dot(u)).normalized()
    l, d, z0, z1 = (c - a).length, 0.08, 0.04, 1.60
    p = lambda s, z, t: a + u * s - n * t + Vector((0, 0, z))
    poly(b, [p(0, z0, 0), p(l, z0, 0), p(l, z1, 0), p(0, z1, 0)], 'bretter', n)
    poly(b, [p(0, z0, d), p(l, z0, d), p(l, z1, d), p(0, z1, d)], 'bretter', -n)
    poly(b, [p(0, z1, 0), p(l, z1, 0), p(l, z1, d), p(0, z1, d)], 'balken', (0, 0, 1))
    poly(b, [p(l, z0, 0), p(l, z1, 0), p(l, z1, d), p(l, z0, d)], 'balken', u)
    for z in (0.36, 1.18):                                  # Riegel: Vorderseite und Oberkante
        poly(b, [p(0.02, z, -0.03), p(l - 0.02, z, -0.03), p(l - 0.02, z + 0.13, -0.03), p(0.02, z + 0.13, -0.03)],
             'balken', n)
        poly(b, [p(0.02, z + 0.13, -0.03), p(l - 0.02, z + 0.13, -0.03), p(l - 0.02, z + 0.13, 0), p(0.02, z + 0.13, 0)],
             'balken', (0, 0, 1))


def versetzen(pfad, d):
    """Pfad um d nach rechts der Laufrichtung versetzt (= aussen, wenn der Pfad gegen den
    Uhrzeigersinn um den Hof laeuft); Ecken auf Gehrung."""
    P = [Vector((x, y)) for x, y in pfad]
    N = []
    for a, c in zip(P, P[1:]):
        t = (c - a).normalized()
        N.append(Vector((t.y, -t.x)))
    aus = []
    for i, p in enumerate(P):
        if i == 0:
            n = N[0]
        elif i == len(P) - 1:
            n = N[-1]
        else:
            n = (N[i - 1] + N[i]).normalized()
            n = n / max(0.5, n.dot(N[i]))
        aus.append(p + n * d)
    return aus


def palisade(b, pfad, z_wand, z_spitze, dicke=0.2, mat='kaserne_palisade'):
    """Palisade entlang pfad (Mittellinie, gegen den Uhrzeigersinn um den Hof): Aussen- und
    Innenwand, dazwischen ein dunkler Deckel, auf jedem Stamm zwei Dreiecke, die sich
    ueber der Wandmitte zur Spitze treffen. So hat die Wand auch dann Koerper, wenn die Kamera an ihr entlang sieht.
    Je Wandstueck eine ganze Zahl Staemme, damit die Fugen an den Ecken liegen."""
    n_k = STAEMME_JE_KACHEL
    v_top = 0.97
    v_w = v_top * z_wand / z_spitze
    dz = 0.03                                 # Spitzen greifen etwas in die Wand (keine Ritze)
    v_f = v_top * (z_wand - dz) / z_spitze
    A, I = versetzen(pfad, dicke / 2), versetzen(pfad, -dicke / 2)
    M = [Vector(p) for p in pfad]
    for k in range(len(pfad) - 1):
        n = max(1, round((M[k + 1] - M[k]).length * n_k))
        # Deckel knapp unter den Spitzen: durch die Kerben sieht man sonst in die hohle Wand
        zd = z_wand - dz - 0.02
        poly(b, [(A[k].x, A[k].y, zd), (A[k + 1].x, A[k + 1].y, zd),
                 (I[k + 1].x, I[k + 1].y, zd), (I[k].x, I[k].y, zd)], 'dunkel', (0, 0, 1))
        for (a, c), innen in (((A[k], A[k + 1]), False), ((I[k], I[k + 1]), True)):
            P = [(a.x, a.y, 0.0), (c.x, c.y, 0.0), (c.x, c.y, z_wand), (a.x, a.y, z_wand)]
            U = [(0, 0), (n / n_k, 0), (n / n_k, v_w), (0, v_w)]
            b.flaeche(P[::-1] if innen else P, U[::-1] if innen else U, mat)
            for i in range(n):
                p = lambda f, z=z_wand - dz: (a.x + (c.x - a.x) * f, a.y + (c.y - a.y) * f, z)
                fm = (i + 0.5) / n
                sp = M[k] + (M[k + 1] - M[k]) * fm
                P = [p(i / n), p((i + 1) / n), (sp.x, sp.y, z_spitze)]
                U = [(i / n_k, v_f), ((i + 1) / n_k, v_f), ((i + 0.5) / n_k, v_top)]
                b.flaeche(P[::-1] if innen else P, U[::-1] if innen else U, mat)


# --- Masse --------------------------------------------------------------------------

DACH = 'schindel'
TOR, TOR_Y = 0.8, -2.22      # Torpfosten bei x = +-TOR
Z_WAND, Z_SPITZE = 1.45, 1.75
PAL_D = 0.2                  # Dicke der Palisade
# Mittellinie der Palisade, gegen den Uhrzeigersinn um den Hof: rechts vom Tor bis vor die
# Traufe der Huette (die liegt bei y = 0,695 auf 1,40 m, also unter den Spitzen: dort
# uebernimmt ein Eckpfosten), links aus dem Turm bis zum Tor. Bauchig, kein Stueck liegt
# genau in einer Achse.
PAL_R = [(TOR, TOR_Y), (1.50, -1.98), (2.05, -1.30), (2.22, -0.30), (2.09, 0.68)]
PAL_L = [(-1.75, 0.90), (-2.22, -0.30), (-2.05, -1.30), (-1.50, -1.98), (-TOR, TOR_Y)]

TX, TY = -1.25, 1.25         # Turmmitte
T_DREH = math.radians(22.5)  # Achteck so gedreht, dass Flaechen nach N, O, S, W und dazwischen zeigen
KOS = math.cos(math.radians(22.5))
T_STEIN = [(0.95, 0.0), (0.86, 0.30), (0.80, 2.15)]
T_KRAGEN_R, T_KRAGEN_O = 0.98, 2.85
T_TRAUFE_R, T_TRAUFE_Z, T_SPITZE = 1.08, 2.80, 4.20

HX0, HX1, HY0, HY1 = -0.55, 2.20, 0.85, 2.18     # Mannschaftshuette
H_SOCKEL, H_WAND, H_NEIG = 0.30, 1.60, 1.3


def turm_r(z):
    for (ra, za), (rb, zb) in zip(T_STEIN, T_STEIN[1:]):
        if za <= z <= zb:
            return ra + (rb - ra) * (z - za) / (zb - za)
    return T_STEIN[-1][0]


def turmseite(b, grad):
    """Lokales System an einer Turmflaeche: +X zeigt nach aussen, Y laeuft an der Wand."""
    return trafo(b, Matrix.Translation((TX, TY, 0)) @ Matrix.Rotation(math.radians(grad), 4, 'Z'))


def schild(b, mitte, r, richtung):
    scheibe(b, mitte, r, 'stamm_axt', richtung, seg=10, uv_rund=True)


def kaserne():
    b = Bau()

    # Hof: festgetretener Boden, vorn ein Stueck Weg durchs Tor
    hof = PAL_R + [(PAL_R[-1][0], 0.90), (-1.70, 0.90)] + PAL_L[1:]
    poly(b, [(x, y, 0.012) for x, y in hof], 'spaene', (0, 0, 1))
    poly(b, [(-TOR, TOR_Y, 0.012), (-0.55, -2.5, 0.012), (0.55, -2.5, 0.012), (TOR, TOR_Y, 0.012)],
         'spaene', (0, 0, 1))

    # Palisade im Hufeisen
    palisade(b, PAL_R, Z_WAND, Z_SPITZE, PAL_D)
    palisade(b, PAL_L, Z_WAND, Z_SPITZE, PAL_D)
    # Eckpfosten zwischen Palisadenende und Huettenwand, niedriger als die Traufe (1,40 m).
    # Zwei Seiten und ein Deckel: vorn schliesst die Palisade an, hinten die Huette. Der
    # Deckel muss sein, unter dem Ortgang sieht die Kamera sonst von der Seite in den Pfosten.
    pa = versetzen(PAL_R, PAL_D / 2)[-1]
    pi = versetzen(PAL_R, -PAL_D / 2)[-1]
    ye = HY0 + 0.01
    wand(b, [(pa.x, pa.y), (pa.x, ye)], 0.0, 1.38, 'balken')
    wand(b, [(pi.x, ye), (pi.x, pi.y)], 0.0, 1.38, 'balken')
    poly(b, [(pa.x, pa.y, 1.38), (pa.x, ye, 1.38), (pi.x, ye, 1.38), (pi.x, pi.y, 1.38)],
         'balken', (0, 0, 1))

    # Tor: zwei starke Pfosten mit bemalter Kappe, Sturzbalken, Fluegel nach innen offen
    for sx in (-1, 1):
        x = sx * TOR
        pfosten(b, x, TOR_Y, 0.0, 2.04, 0.22, 'balken')
        pfosten(b, x, TOR_Y, 2.04, 2.18, 0.22, 'stamm_pfosten')
        poly(b, [(x - 0.11, TOR_Y - 0.11, 2.18), (x + 0.11, TOR_Y - 0.11, 2.18),
                 (x + 0.11, TOR_Y + 0.11, 2.18), (x - 0.11, TOR_Y + 0.11, 2.18)], 'stamm_pfosten', (0, 0, 1))
        torfluegel(b, sx)
    x0, x1, y0, y1, z0, z1 = -TOR, TOR, TOR_Y - 0.06, TOR_Y + 0.06, 1.66, 1.92
    poly(b, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], 'balken', (0, -1, 0))
    poly(b, [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], 'balken', (0, 1, 0))
    poly(b, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], 'balken', (0, 0, 1))
    schild(b, (0, y0 - 0.03, 1.86), 0.32, (0, -1, 0))

    # Schilde aussen an der Palisade: vorn schraeg und an den Seiten, links wie rechts
    for pfad, k, f, r in ((PAL_R, 1, 0.5, 0.30), (PAL_R, 3, 0.5, 0.32),
                          (PAL_L, 2, 0.5, 0.30), (PAL_L, 0, 0.60, 0.32)):
        a, c = Vector(pfad[k]), Vector(pfad[k + 1])
        t = (c - a).normalized()
        n = Vector((t.y, -t.x))
        m = a + (c - a) * f + n * (PAL_D / 2 + 0.03)
        schild(b, (m.x, m.y, 0.92), r, (n.x, n.y, 0))

    # Wehrturm: Blockbau auf einem Schwellenkranz, Eckpfosten, Holzkragen mit Luken, Kegeldach
    with trafo(b, Matrix.Translation((TX, TY, 0)) @ Matrix.Rotation(T_DREH, 4, 'Z')):
        dreh(b, [(0.95, 0.0), (0.95, 0.20), (T_STEIN[1][0], 0.30)], 'balken', seg=8)
        dreh(b, T_STEIN[1:], 'kaserne_stammwand', seg=8)
        for k in range(8):
            ecke_verkleiden(b, k * math.pi / 4, *T_STEIN[1], *T_STEIN[2])
        dreh(b, [(T_KRAGEN_R + 0.03, T_STEIN[-1][1] - 0.02), (T_KRAGEN_R + 0.03, T_STEIN[-1][1] + 0.11),
                 (T_KRAGEN_R, T_STEIN[-1][1] + 0.11)], 'balken', seg=8)
        dreh(b, [(T_KRAGEN_R, T_STEIN[-1][1]), (T_KRAGEN_R, T_KRAGEN_O)], 'bretter', seg=8)
    dach_rund(b, [(0.0, T_SPITZE), (T_TRAUFE_R, T_TRAUFE_Z)], seg=8, mat=DACH, spitze_m=0.32,
              mitte=(TX, TY), a0=T_DREH)
    xr = lambda z, e: turm_r(z) * KOS + e
    with turmseite(b, 270):      # Tuer zum Hof, nach Sueden: frei von Huettenecke und Traufe
        poly(b, [(xr(0.30, 0.008), -0.29, 0.30), (xr(0.30, 0.008), 0.29, 0.30),
                 (xr(1.90, 0.008), 0.29, 1.90), (xr(1.90, 0.008), -0.29, 1.90)], 'dunkel', (1, 0, 0))
        poly(b, [(xr(0.30, 0.016), -0.22, 0.30), (xr(0.30, 0.016), 0.22, 0.30),
                 (xr(1.82, 0.016), 0.22, 1.82), (xr(1.82, 0.016), -0.22, 1.82)], 'bretter', (1, 0, 0))
        # Die Schwelle liegt ueber dem Sockelanlauf (0,30 m): ein Brettersteg fuehrt hinauf
        poly(b, [(xr(0.30, 0.016), -0.22, 0.30), (xr(0.30, 0.016), 0.22, 0.30),
                 (xr(0.30, 0.60), 0.22, 0.02), (xr(0.30, 0.60), -0.22, 0.02)], 'bretter', (0, 0, 1))
    for grad in (180, 90):       # Schiessscharten nach aussen
        with turmseite(b, grad):
            poly(b, [(xr(1.00, 0.008), -0.05, 1.00), (xr(1.00, 0.008), 0.05, 1.00),
                     (xr(1.50, 0.008), 0.05, 1.50), (xr(1.50, 0.008), -0.05, 1.50)], 'dunkel', (1, 0, 0))
    for grad in (270, 225, 315, 135, 45):   # Luken im Kragen, wo kein Schild haengt
        with turmseite(b, grad):
            x = T_KRAGEN_R * KOS + 0.01
            poly(b, [(x, -0.20, 2.38), (x, 0.20, 2.38), (x, 0.20, 2.70), (x, -0.20, 2.70)], 'dunkel', (1, 0, 0))
    for grad in (180, 90):       # Schilde am Kragen: West und Nord (zum Hof keiner mehr)
        with turmseite(b, grad):
            schild(b, (T_KRAGEN_R * KOS + 0.03, 0, 2.47), 0.28, (1, 0, 0))

    # Mannschaftshuette: Blockbau auf einer Schwelle, Giebel aus Brettern, Schindeldach mit First entlang X
    yc, hb = (HY0 + HY1) / 2, (HY1 - HY0) / 2
    first = H_WAND + hb * H_NEIG
    ecken = [(HX0, HY0), (HX1, HY0), (HX1, HY1), (HX0, HY1), (HX0, HY0)]
    wand(b, ecken, 0.0, 0.14, 'balken')
    wand(b, ecken, 0.14, H_WAND, 'kaserne_stammwand')
    # Eckpfosten an den beiden hinteren Ecken (vorn links steht der Turm, vorn rechts die Palisade)
    for x, sx in ((HX1, 1), (HX0, -1)):
        d, br = 0.05, 0.13
        pts = [(x, HY1 - br), (x + sx * d, HY1 - br), (x + sx * d, HY1 + d), (x - sx * br, HY1 + d), (x - sx * br, HY1)]
        wand(b, pts if sx > 0 else pts[::-1], 0.0, H_WAND - 0.03, 'balken')
    for x, sx in ((HX1, 1), (HX0, -1)):
        poly(b, [(x, HY0, H_WAND), (x, HY1, H_WAND), (x, yc, first)], 'bretter', (sx, 0, 0))
    ueber = 0.155
    with trafo(b, Matrix.Translation((0, yc, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')):
        dach_first(b, [(0.0, first), (hb + ueber, H_WAND - ueber * H_NEIG)], -(HX1 + 0.13), -HX0,
                   mat=DACH, first_m=0.32)
    tm = HX0 + (HX1 - HX0) / 2   # Tuer im mittleren Feld
    poly(b, [(tm - 0.30, HY0 - 0.01, 0.0), (tm + 0.30, HY0 - 0.01, 0.0),
             (tm + 0.30, HY0 - 0.01, 1.52), (tm - 0.30, HY0 - 0.01, 1.52)], 'dunkel', (0, -1, 0))
    # Schild an der Rueckwand: so tief, dass die Traufe (1,40 m) ihn von Norden nicht anschneidet
    schild(b, (0.83, HY1 + 0.03, 0.90), 0.36, (0, 1, 0))

    # Uebungspfahl: Pfosten, Querholz, Strohbalg (ohne Schild: zu klein und vom Hof spiegelverkehrt)
    ux, uy = 0.85, -0.55
    pfosten(b, ux, uy, 0.0, 1.55, 0.10, 'balken')
    poly(b, [(ux - 0.05, uy - 0.05, 1.55), (ux + 0.05, uy - 0.05, 1.55),
             (ux + 0.05, uy + 0.05, 1.55), (ux - 0.05, uy + 0.05, 1.55)], 'balken', (0, 0, 1))
    rohr(b, [(ux - 0.48, uy, 1.20), (ux + 0.48, uy, 1.20)], 0.05, 'balken', seg=4, enden=True)
    with trafo(b, Matrix.Translation((ux, uy, 0))):
        dreh(b, [(0.21, 0.66), (0.17, 1.36)], 'stroh', seg=5, deckel='oben')
    # Arbeitseffekt: am Uebungspfahl fliegen Stroh und Staub
    effekt('warrior_camp', 'staub', (ux, uy - 0.25, 0.75), staerke=0.9)
    effekt('warrior_camp', 'staub', (ux - 0.1, uy - 0.45, 0.10), staerke=0.8)

    # Feuerbecken in der Hofmitte: von Sueden ueber Sturz und Torschild, von Norden neben
    # dem Turmdach zu sehen (hinter dem Torpfosten schaute nur ein Keil Glut heraus)
    with trafo(b, Matrix.Translation((-0.10, -0.45, 0))):
        dreh(b, [(0.25, 0.0), (0.30, 0.30)], 'stein', seg=6)
        dreh(b, [(0.30, 0.30)], 'dunkel', seg=6, deckel='oben')
        flamme(b, 0.28, 0.20, 0.62, 6, FLAMME[::2])
    effekt('warrior_camp', 'flamme', (-0.10, -0.45, 0.34), staerke=1.0)
    effekt('warrior_camp', 'rauch', (-0.10, -0.45, 0.70), staerke=0.45)

    # Innenskelett. Huette: Schwelle, Riegel, Rahm knapp innerhalb der Wandlinie, Pfosten an den
    # Fachwerkfeldern (je Geschoss geteilt), an jeder Bindung ein Sparrenpaar in zwei Stuecken,
    # First und Giebelpfosten. Turm: vier Pfosten an Achteckecken folgen der Verjuengung, Streben
    # hinaus zum Holzkragen, drei Ringe (Mitte, Steinkrone, Kragen), vier Kegelrippen. Palisade:
    # einige Stuetzpfosten hinter der Wand mit Riegel auf Hoehe des Querriegels der Textur. Tor:
    # Pfostenpaar mit Sturz. Uebungspfahl und Feuerbecken haben keine Balken.
    sk = Skelett()
    E = 0.13
    # Westwand liegt im Turm: dort weiter einruecken, sonst steckt der Balken im Turmstein
    xi0, xi1, yi0, yi1 = HX0 + 0.30, HX1 - E, HY0 + E, HY1 - E
    Z_S, Z_M, Z_R = 0.08, 0.90, 1.52                  # Schwelle, Riegel, Rahm (Wand bis 1,60)
    zd = lambda y: first - H_NEIG * abs(y - yc) - E * math.hypot(1, H_NEIG)   # unter dem Dach
    felder = [xi0, HX0 + (HX1 - HX0) / 3, HX0 + 2 * (HX1 - HX0) / 3, xi1]
    for x in felder:
        for y in (yi0, yi1):
            sk.kette([(x, y, 0.0), (x, y, Z_M), (x, y, Z_R)])
    for z in (Z_S, Z_R):
        sk.kette([(xi0, yi0, z), (xi1, yi0, z), (xi1, yi1, z), (xi0, yi1, z), (xi0, yi0, z)])
    sk.balken_neu((xi0, yi0, Z_M), (felder[1], yi0, Z_M))   # vorn ueber der Tuer kein Riegel
    sk.balken_neu((felder[2], yi0, Z_M), (xi1, yi0, Z_M))
    sk.kette([(xi1, yi0, Z_M), (xi1, yi1, Z_M), (xi0, yi1, Z_M), (xi0, yi0, Z_M)])
    ym = yi0 + 0.27
    for x in felder:                                   # Sparren: Rahm -> Mitte -> First
        for y0, y1 in ((yi0, ym), (yi1, 2 * yc - ym)):
            sk.kette([(x, y0, Z_R), (x, y1, zd(y1)), (x, yc, zd(yc))])
    sk.kette([(x, yc, zd(yc)) for x in felder])        # First
    for x in (xi0, xi1):                               # Giebelpfosten
        sk.balken_neu((x, yc, Z_R), (x, yc, zd(yc)))

    # Turm: Ecken des Achtecks liegen bei T_DREH + k * 45 Grad; die Ostseite steckt in der
    # Huette, dort keine Pfosten. Die Pfosten bei k = 5 und 6 rahmen die Tuer.
    ET = 0.15 / KOS                                    # an der Ecke 0,15 m von beiden Flaechen
    ecke = lambda k, z, r: (TX + r * math.cos(T_DREH + k * math.pi / 4),
                            TY + r * math.sin(T_DREH + k * math.pi / 4), z)
    rs = lambda z: turm_r(max(z, 0.30)) - ET
    Z_TS, Z_TK = T_STEIN[-1][1], T_KRAGEN_O - 0.10    # Steinkrone, Kragenring
    r_k = T_KRAGEN_R - ET
    neig = (T_SPITZE - T_TRAUFE_Z) / T_TRAUFE_R
    zk = lambda r: T_SPITZE - neig * r - 0.15 * math.hypot(1, neig)          # unter dem Kegel
    for k in (1, 3, 5, 6):
        sk.kette([ecke(k, z, rs(z)) for z in (0.0, 1.15, Z_TS)] + [ecke(k, Z_TK, r_k)])
    for k in (1, 3, 5, 7):                             # Kegelrippen gleichmaessig verteilt
        sk.kette([ecke(k, Z_TK, r_k), ecke(k, zk(0.45), 0.45), ecke(k, zk(0.0), 0.0)])
    for z, r in ((1.15, rs(1.15)), (Z_TS, rs(Z_TS)), (Z_TK, r_k)):
        sk.kette([ecke(k, z, r) for k in range(9)])

    # Palisade: Stuetzpfosten innen hinter der Wand, Riegel entlang ihrer Linie
    # Der Riegel beginnt auf der Innenlinie neben dem Torpfosten (vom Pfostenmittelpunkt aus
    # schnitte er schraeg durch die Innenwand); der Pfosten rueckt dafuer 3 cm zum Hof.
    Z_P = 1.08
    torp = {}
    for pfad, pf, sx in ((PAL_R, (1, 3, 4), 1), (PAL_L, (1, 3), -1)):
        innen = versetzen(pfad, -(PAL_D / 2 + 0.10))
        for i in pf:
            p = innen[i]
            sk.balken_neu((p.x, p.y, 0.0), (p.x, p.y, Z_P))
        g = Vector((sx * TOR, TOR_Y))
        torp[sx] = g + ((innen[0] if sx > 0 else innen[-1]) - g) * 0.15
        sk.kette([(p.x, p.y, Z_P) for p in (innen if sx > 0 else innen[1:])])   # links nicht in den Turm
    # Tor: Pfostenpaar in den Torpfosten, Sturz im Sturzbalken
    for sx in (-1, 1):
        p = torp[sx]
        sk.kette([(p.x, p.y, 0.0), (p.x, p.y, Z_P), (p.x, p.y, 1.79)])
    sk.balken_neu((-TOR, TOR_Y, 1.79), (TOR, TOR_Y, 1.79))
    SKELETTE['warrior_camp'] = sk

    return b.objekt('warrior_camp')


auftrag_neu('kaserne', 'buildings/warrior_camp.glb', kaserne, footprint=(5, 5))
