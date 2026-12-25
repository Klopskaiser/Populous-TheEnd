"""Trailer: Uebergang von Nr. 5 zu Nr. 6. Ein nahes Luftschiff zieht von rechts nach links durchs Bild, hinter seinem Ballon wechselt die Szene.

    python uebergang.py <szene5> <schiff> <szene6> <ziel>

szene5: roh_*.png aus einstellung_5.gd; schiff: schiff_*.png und schiff_lage_*.json (derselbe Lauf mit nur_schiff); szene6: roh_*.png aus
einstellung_6.gd, deren Bild 0 auf Bild VERSATZ des ganzen Films liegt. ziel: roh_0000.png ... fuer look_bauen.sh. Die Laenge ergibt sich aus
den vorhandenen Bildern von Szene 6.

Links der Grenze steht Szene 5 (mit dem Schiff darin), rechts Szene 6 mit dem Schiff darueber. Die Grenze liegt auf der Mitte des Ballons; dort
deckt er die ganze Bildhoehe, auf beiden Seiten steht also dasselbe Bild. Verrechnet wird linear, die Schiffsbilder sind mit der Deckung malgenommen.
"""
import glob, json, os, re, shutil, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

VERSATZ = 360
WEICH = 55                # halbe Breite der Naht (Bildpunkte bei 1920)


def lies(name, art="RGB"):
    a = np.asarray(Image.open(name).convert(art)).astype(np.float32) / 255
    a = a.copy()
    a[..., :3] = np.where(a[..., :3] <= .04045, a[..., :3] / 12.92, ((a[..., :3] + .055) / 1.055) ** 2.4)
    return a


def schreib(a, name):
    a = np.clip(a, 0, 1)
    a = np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)
    Image.fromarray((a * 255 + .5).astype(np.uint8)).save(name, compress_level=1)


def nummern(ordner, art):
    return {int(re.search(r"_(\d+)\.png$", n).group(1)): n for n in glob.glob("%s/%s_*.png" % (ordner, art))}


def legen(quelle, ziel):
    if os.path.exists(ziel):
        os.remove(ziel)
    try:
        os.link(quelle, ziel)
    except OSError:
        shutil.copyfile(quelle, ziel)


def bild(auftrag):
    c, fuenf, schiff, sechs, mitte, ziel = auftrag
    if schiff is None or mitte is None:
        legen(sechs if sechs and c >= VERSATZ and mitte is not None else (fuenf or sechs), ziel)
        return c, None, "kopie"
    s = lies(schiff, "RGBA")
    h, w = s.shape[:2]
    f = w / 1920
    grenze = mitte * w
    if grenze > w + WEICH * f:
        legen(fuenf, ziel)
        return c, None, "5"
    x = np.arange(w)
    t = np.clip((x - grenze) / (2 * WEICH * f) + .5, 0, 1)
    t = (t * t * (3 - 2 * t))[None, :, None]
    b = lies(sechs)
    neu = s[..., :3] + b * (1 - s[..., 3:])
    if grenze < -WEICH * f:
        schreib(neu, ziel)
        return c, None, "6 mit Schiff"
    naht = s[:, max(0, int(grenze - WEICH * f)):int(grenze + WEICH * f) + 1, 3]
    if grenze > w * .7 and (not naht.size or naht.min() < .98):          # ganz rechts deckt der Ballon noch nicht: noch nicht wechseln
        legen(fuenf, ziel)
        return c, None, "5"
    schreib(lies(fuenf) * (1 - t) + neu * t, ziel)
    return c, float(naht.min()) if naht.size else None, "Naht bei %.0f" % (grenze / f)


if __name__ == "__main__":
    a, b, d, ziel = sys.argv[1:5]
    os.makedirs(ziel, exist_ok=True)
    for n in glob.glob(ziel + "/roh_*.png"):
        os.remove(n)
    fuenf, schiff, sechs = nummern(a, "roh"), nummern(b, "schiff"), nummern(d, "roh")
    lage = {int(k): v[0] for n in glob.glob(b + "/schiff_lage_*.json") for k, v in json.load(open(n)).items()}
    ende = VERSATZ + max(sechs)
    auftraege, fehlt = [], []
    for c in range(ende + 1):
        s6, m = sechs.get(c - VERSATZ), lage.get(c)
        vor = m is None and c < VERSATZ or m is not None and m > 1 + WEICH / 1920          # noch ganz Szene 5
        if vor:
            s6 = None
        if (fuenf.get(c) if vor else s6) is None or (not vor and m is not None and m > -WEICH / 1920 and c not in fuenf):
            fehlt.append(c)
            continue
        auftraege.append((c, fuenf.get(c), None if vor else schiff.get(c), s6, None if vor else m, "%s/roh_%04d.png" % (ziel, c)))
    if fehlt:
        print("Es fehlen Bilder fuer %d Stellen: %s ..." % (len(fehlt), fehlt[:12]))
    with Pool(6) as pool:
        for c, deckung, was in pool.imap(bild, auftraege, 4):
            if deckung is not None:
                print("%d: %s, Schiff deckt dort mindestens %.3f" % (c, was, deckung))
    print("fertig: %d Bilder, Szene 6 allein ab %s" % (len(auftraege), max(lage) + 1 if lage else VERSATZ))
