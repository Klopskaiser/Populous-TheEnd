"""Trailer: der Look des Intros von "Populous: The Beginning" auf fertige Rohbilder.

    python look.py klein  <ordner>            roh_*.png -> klein_*.png (Schleier, Linsenring, kleine Aufloesung)
    python look.py gross  <ordner>            alt_*.png (nach dem MPEG-1-Lauf, video.py) -> fertig_*.png

Gemessen am 2026-12-24 an drei Standbildern: Zeichnung nur bis rund 200 Bildzeilen, Schwarz bei 15, Gelb statt Weiss,
kein Filmkorn (ruhige Flaechen streuen nur um 0,2), dafuer Bloecke, Streifen und waagerecht verschmierte Punkte.
"""
import glob, json, os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageFilter

KLEIN = (768, 432)     # deutlich mehr als das Original (416 x 234 war dem Nutzer zu grob, 704 x 396 gut, dann noch 10 % mehr)
GROSS = (1280, 720)
KORN = 1.6             # vor der Kompression: sie macht daraus die Flecken, nicht ein sauberes Korn
SCHWARZ, WEISS = 15.0, 238.0


def lies(name):
    return np.asarray(Image.open(name).convert("RGB")).astype(np.float32)


def weich(a, r):
    b = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    return np.asarray(b.filter(ImageFilter.GaussianBlur(r))).astype(np.float32)


def klein(auftrag):
    name, lage = auftrag
    with Image.open(name) as quelle:
        klein_bild(quelle, lage).save(name.replace("roh_", "klein_"))


def klein_bild(quelle, lage):
    bild, sx, sy, sr = lage
    a = np.asarray(quelle.convert("RGB").resize(KLEIN, Image.BOX)).astype(np.float32)
    h, w = a.shape[:2]
    f = h / 234     # Weiten sind an 234 Zeilen gemessen
    # Schleier: was hell ist, streut weit ins Bild.
    hell = np.clip(a - 120, 0, None) * 1.5
    a = 255 - (255 - a) * (1 - weich(hell, 24 * f) / 255 * 0.16) * (1 - weich(hell, 5 * f) / 255 * 0.12)
    # Regenbogenring der Linse, der Sonne gegenueber versetzt.
    if sx < 90:
        y, x = np.mgrid[0:h, 0:w].astype(np.float32)
        px, py = (sx * w, sy * h)
        cx, cy = w / 2 + (px - w / 2) * 0.55, h / 2 + (py - h / 2) * 0.55
        d = np.hypot(x - cx, y - cy) / h - 1.12
        for k, (mitte, staerke) in enumerate(((0.030, 6), (0.0, 6), (-0.032, 6))):
            a[..., k] += staerke * np.exp(-(d - mitte) ** 2 / (2 * 0.020 ** 2))
    # Punkte laufen waagerecht aus.
    k = np.pad(a, ((0, 0), (2, 2), (0, 0)), "edge")
    a = 0.56 * k[:, 2:-2] + 0.20 * (k[:, 1:-3] + k[:, 3:-1]) + 0.02 * (k[:, :-4] + k[:, 4:])
    a = SCHWARZ + np.clip(a, 0, 255) * (WEISS - SCHWARZ) / 255
    g = np.random.default_rng(1000 + bild)
    a += g.normal(0, KORN, (h, w, 1)) + g.normal(0, KORN * 0.4, a.shape)
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8))


def gross(name):
    Image.open(name).convert("RGB").resize(GROSS, Image.LANCZOS).save(name.replace("alt_", "fertig_"))


if __name__ == "__main__":
    was, ordner = sys.argv[1:3]
    with Pool(6) as pool:
        if was == "klein":
            lage = {int(z[0]): z for f in glob.glob(ordner + "/lage*.json") for z in json.load(open(f))}
            namen = sorted(glob.glob(ordner + "/roh_*.png"))
            pool.map(klein, [(n, lage.get(int(n[-8:-4]), (int(n[-8:-4]), 999, 999, 0))) for n in namen])     # ohne Eintrag keine Sonne im Bild
        else:
            namen = sorted(glob.glob(ordner + "/alt_*.png"))
            pool.map(gross, namen)
    print(was, len(namen))
