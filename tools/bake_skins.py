# Membuat sprite skin (recolor dari dino1/dino2) dan laser per elemen.
# Jalankan dari folder proyek:  python3 tools/bake_skins.py   (butuh Pillow + numpy)
import colorsys, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
A = os.path.join(ROOT, "assets")
ANIMS = ["diam", "jalan", "serang", "mati"]

# id: (base, hue_shift, sat, val, contrast, white_to)
SKINS = {
 "tyran":     ("dino1", 0.00, 1.00, 1.00, 1.00, None),
 "mountra":   ("dino2", 0.00, 1.00, 1.00, 1.00, None),
 "bayu":      ("dino1", 0.17, 0.85, 1.10, 1.00, None),
 "golem":     ("dino2", -0.01, 0.55, 0.80, 1.05, None),
 "aqua":      ("dino1", 0.26, 1.00, 1.05, 1.00, None),
 "frost":     ("dino1", 0.22, 0.45, 1.25, 1.00, None),
 "volta":     ("dino2", 0.06, 1.05, 1.15, 1.00, None),
 "toxira":    ("dino1", 0.45, 0.90, 0.95, 1.05, (190, 255, 60)),
 "lumina":    ("dino2", 0.00, 0.50, 1.30, 1.00, None),
 "lava":      ("dino2", -0.03, 1.25, 0.85, 1.20, (255, 220, 40)),
 "tsunami":   ("dino1", 0.33, 1.10, 0.80, 1.15, (200, 255, 255)),
 "badai":     ("dino1", 0.20, 0.35, 0.75, 1.25, (90, 230, 255)),
 "fosil":     ("dino2", 0.00, 0.12, 0.85, 1.25, (255, 40, 40)),
 "hantu":     ("dino1", -0.07, 0.90, 0.60, 1.30, (200, 255, 40)),
 # "mozun" memakai gambar dino kerangka buatan sendiri, jangan di-bake ulang
 "xuesha":    ("dino2", -0.057, 1.00, 0.55, 1.50, (255, 70, 70)),
 "yinhun":    ("dino1", 0.20, 0.60, 0.50, 1.40, (120, 255, 230)),
 "heilong":   ("dino1", 0.45, 0.45, 0.35, 1.55, (255, 20, 70)),
 "leitian":   ("dino2", 0.08, 1.00, 0.62, 1.40, (255, 255, 200)),
 "shengguang":("dino2", 0.03, 0.50, 1.40, 1.00, (255, 235, 140)),
}

def rgb2hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1); mn = rgb.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.where(m, d, 1), 0)
    gc = np.where(m, (mx - g) / np.where(m, d, 1), 0)
    bc = np.where(m, (mx - b) / np.where(m, d, 1), 0)
    h = np.where(mx == r, bc - gc, np.where(mx == g, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    h = np.where(m, h, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return np.stack([h, s, mx], -1)

def hsv2rgb(hsv):
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p = v * (1 - s); q = v * (1 - f * s); t = v * (1 - (1 - f) * s)
    out = np.zeros(h.shape + (3,))
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = i == k
        out[..., 0] = np.where(m, a, out[..., 0])
        out[..., 1] = np.where(m, b, out[..., 1])
        out[..., 2] = np.where(m, c, out[..., 2])
    return out

def recolor(img, shift, sat, val, con, white_to):
    a = np.asarray(img.convert("RGBA")).astype(np.float64) / 255.0
    rgb, al = a[..., :3], a[..., 3]
    hsv = rgb2hsv(rgb)
    white = (hsv[..., 1] < 0.15) & (hsv[..., 2] > 0.88) & (al > 0.5)
    eye = (hsv[..., 0] > 0.11) & (hsv[..., 0] < 0.20) & (hsv[..., 1] > 0.6) & (hsv[..., 2] > 0.8) & (al > 0.5)
    white = white | eye
    hsv[..., 0] = (hsv[..., 0] + shift) % 1.0
    hsv[..., 1] = np.clip(hsv[..., 1] * sat, 0, 1)
    hsv[..., 2] = np.clip(hsv[..., 2] * val, 0, 1)
    out = hsv2rgb(hsv)
    out = np.clip((out - 0.5) * con + 0.5, 0, 1)
    if white_to is not None:
        c = np.array(white_to) / 255.0
        lum = hsv[..., 2:3] * 0 + 1.0
        out = np.where(white[..., None], c[None, None, :], out)
    res = np.concatenate([out, al[..., None]], -1)
    return Image.fromarray((res * 255 + 0.5).astype(np.uint8), "RGBA")

def bake_skins():
    for sid, (base, sh, sa, va, co, wt) in SKINS.items():
        for an in ANIMS:
            src = Image.open(os.path.join(A, f"{base}_{an}.png"))
            recolor(src, sh, sa, va, co, wt).save(os.path.join(A, "skins", f"{sid}_{an}.png"), optimize=True)
        print("skin", sid)

# laser per elemen: (base, hue_shift, sat, val)
LASERS = {
 "api":    ("laser_api",  -0.04, 1.0, 1.0),
 "air":    ("laser_biru",  0.00, 1.0, 1.0),
 "tanah":  ("laser_api",   0.01, 0.55, 0.80),
 "angin":  ("laser_biru", -0.09, 0.9, 1.0),
 "petir":  ("laser_api",   0.07, 1.0, 1.1),
 "es":     ("laser_biru", -0.05, 0.45, 1.1),
 "hutan":  ("laser_biru", -0.24, 0.95, 0.95),
 "racun":  ("laser_biru",  0.24, 1.0, 0.95),
 "cahaya": ("laser_api",   0.04, 0.40, 1.1),
 "gelap":  ("laser_biru",  0.19, 1.0, 0.70),
}
def bake_lasers():
    for el, (base, sh, sa, va) in LASERS.items():
        src = Image.open(os.path.join(A, base + ".png"))
        recolor(src, sh, sa, va, 1.0, None).save(os.path.join(A, "lasers", f"laser_{el}.png"), optimize=True)
        print("laser", el)

if __name__ == "__main__":
    bake_skins(); bake_lasers()
