"""Trailer: Texturen fuer Baeume und Gras (Nadelzweig, Laub, Gras, Rinde). python pflanzen_malen.py <ordner>"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from rauschen import Rauschen

r = np.random.default_rng(5)
SS = 3


def fertig(im, name, w, h):
    """Verkleinern; durchsichtige Stellen bekommen die Farbe der Nachbarn, sonst saeumt es schwarz."""
    im = im.resize((w, h), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32); al = a[..., 3:] / 255
    aus = np.zeros_like(a[..., :3]); offen = np.ones_like(al)
    for n in (1, 2, 4, 8, 16, 32, 64):
        g = (max(w // n, 1), max(h // n, 1))
        f = np.stack([np.asarray(Image.fromarray(k).resize(g, Image.BOX).resize((w, h), Image.BILINEAR))
                      for k in np.moveaxis(np.concatenate([a[..., :3] * al, al], -1), -1, 0)], -1)
        da = np.clip(f[..., 3:] * 4, 0, 1) * offen
        aus += f[..., :3] / np.maximum(f[..., 3:], 1e-3) * da; offen *= 1 - np.clip(f[..., 3:] * 4, 0, 1)
    Image.fromarray(np.concatenate([np.clip(aus, 0, 255), a[..., 3:]], -1).astype(np.uint8)).save(name)


def nadelzweig(name, W=512, H=256):
    im = Image.new("RGBA", (W * SS, H * SS)); d = ImageDraw.Draw(im)
    def nadeln(x0, y0, x1, y1, lang, zahl):
        t = np.sort(r.random(zahl)); w = np.arctan2(y1 - y0, x1 - x0)
        for s in t:
            px, py = x0 + (x1 - x0) * s, y0 + (y1 - y0) * s
            for seite in (-1, 1):
                wi = w + seite * r.uniform(.45, 1.0); l = lang * r.uniform(.6, 1.1) * (1 - .4 * s)
                g = r.uniform(.62, 1.15); c = (int(58 * g), int(92 * g), int(48 * g), 255)
                d.line((px, py, px + np.cos(wi) * l, py + np.sin(wi) * l), fill=c, width=int(2.2 * SS))
    M = H * SS / 2
    zweige = []
    for i in range(17):
        s = .04 + .93 * i / 17
        for seite in (-1, 1):
            l = H * SS * .50 * (1 - s) ** .7 * r.uniform(.8, 1.05) + 14 * SS
            w = seite * r.uniform(.65, .95); x0 = W * SS * (s + r.uniform(-.01, .01))
            zweige.append((x0, M, x0 + np.cos(w) * l, M + np.sin(w) * l * .92))
    for z in zweige:
        nadeln(*z, 15 * SS, 62)
        d.line(z, fill=(70, 52, 36, 255), width=2 * SS)
    nadeln(0, M, W * SS * .985, M, 17 * SS, 130)
    d.line((0, M, W * SS * .95, M), fill=(74, 54, 38, 255), width=5 * SS)
    fertig(im, name, W, H)


def laub(name, W=512):
    im = Image.new("RGBA", (W * SS, W * SS)); d = ImageDraw.Draw(im)
    for i in range(7):
        w = r.uniform(0, 6.28); l = W * SS * .36
        d.line((W * SS / 2, W * SS / 2, W * SS / 2 + np.cos(w) * l, W * SS / 2 + np.sin(w) * l), fill=(72, 56, 38, 255), width=3 * SS)
    for i in range(900):
        ab = r.random() ** .6 * .43 * W * SS; w = r.uniform(0, 6.28)
        x, y = W * SS / 2 + np.cos(w) * ab, W * SS / 2 + np.sin(w) * ab
        l, b, wi = r.uniform(17, 27) * SS, r.uniform(8, 12) * SS, r.uniform(0, 6.28)
        g = r.uniform(.55, 1.12) * (.72 + .4 * i / 900)
        t = np.linspace(0, np.pi, 9)
        px = np.concatenate([-np.cos(t) * l / 2, np.cos(t) * l / 2]); py = np.concatenate([np.sin(t) ** .8 * b / 2, -np.sin(t) ** .8 * b / 2])
        q = np.stack([x + px * np.cos(wi) - py * np.sin(wi), y + px * np.sin(wi) + py * np.cos(wi)], -1)
        d.polygon([tuple(p) for p in q], fill=(int(96 * g * r.uniform(.85, 1.2)), int(122 * g), int(48 * g), 255))
        d.line((x - np.cos(wi) * l * .45, y - np.sin(wi) * l * .45, x + np.cos(wi) * l * .4, y + np.sin(wi) * l * .4), fill=(int(120 * g), int(146 * g), int(72 * g), 255), width=SS)
    fertig(im, name, W, W)


def gras(name, W=512, H=256):
    im = Image.new("RGBA", (W * SS, H * SS)); d = ImageDraw.Draw(im)
    for i in range(150):
        x = r.uniform(.06, .94) * W * SS; h = H * SS * r.uniform(.4, .96) * (1 - 1.1 * abs(x / (W * SS) - .5) ** 2); nei = r.normal(0, .28) * h
        b = r.uniform(3, 5.5) * SS; g = r.uniform(.6, 1.12)
        t = np.linspace(0, 1, 9); mx, my = x + nei * t ** 2, H * SS - h * t
        br = b * (1 - t) ** .7
        q = list(zip(mx - br, my)) + list(zip((mx + br)[::-1], my[::-1]))
        halm = r.random() < .16
        d.polygon(q, fill=(int((168 if halm else 98) * g), int((158 if halm else 128) * g), int((92 if halm else 46) * g), 255))
    a = np.asarray(im).astype(np.float32).copy(); a[..., :3] *= np.linspace(1.1, .45, H * SS)[:, None, None]
    fertig(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), name, W, H)


def rinde(name, W=256, H=512):
    R = Rauschen(8); y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    w = x / W * 2 * np.pi; u, v = np.cos(w) * 2.4 + 9, np.sin(w) * 2.4 + 9
    n = R.fbm(u * 1.6 + y / H * .5, v * 1.6 + y / H * 1.3, 6, .6); f = np.abs(R.fbm(u * 2.2, v * 2.2 + y / H * 2.2, 5, .55, 30))
    g = np.clip(.62 + .5 * n - .5 * np.exp(-f * 14), .12, 1.2)[..., None]
    Image.fromarray(np.clip(np.array([112, 88, 68]) * g, 0, 255).astype(np.uint8)).save(name)


if __name__ == "__main__":
    o = sys.argv[1]; os.makedirs(o, exist_ok=True)
    nadelzweig(o + "/nadel.png"); laub(o + "/laub.png"); gras(o + "/gras.png"); rinde(o + "/rinde.png")
