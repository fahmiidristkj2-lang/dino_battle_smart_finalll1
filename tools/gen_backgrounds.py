# Membuat 50 latar stage (assets/stages/stage_XX.png) + 16 latar shop (assets/arenas/*.png)
# Jalankan dari folder proyek:  python3 tools/gen_backgrounds.py   (butuh Pillow + numpy)
import os, math, random, colorsys
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H = 640, 360
HORIZON = 235

def hsv(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v)))
    return (int(r * 255), int(g * 255), int(b * 255))

def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

# per elemen: hue dasar, tema langit, fitur siluet, fitur tanah, partikel
EL = {
 "hutan":  dict(h=0.33, sky=(0.38, 0.55), far="trees",   ground="grass",  fx="firefly"),
 "tanah":  dict(h=0.08, sky=(0.07, 0.45), far="mesa",    ground="crack",  fx="dust"),
 "air":    dict(h=0.58, sky=(0.58, 0.50), far="islands", ground="water",  fx="bubble"),
 "api":    dict(h=0.02, sky=(0.02, 0.85), far="volcano", ground="lava",   fx="ember"),
 "angin":  dict(h=0.48, sky=(0.52, 0.40), far="floating",ground="grass",  fx="streak"),
 "es":     dict(h=0.54, sky=(0.55, 0.30), far="glacier", ground="ice",    fx="snow"),
 "petir":  dict(h=0.13, sky=(0.70, 0.55), far="storm",   ground="metal",  fx="bolt"),
 "racun":  dict(h=0.78, sky=(0.80, 0.50), far="swamp",   ground="pool",   fx="spore"),
 "cahaya": dict(h=0.12, sky=(0.12, 0.35), far="pillars", ground="tile",   fx="sparkle"),
 "gelap":  dict(h=0.75, sky=(0.75, 0.70), far="deadtree",ground="ash",    fx="wisp"),
}

def gradient(top, bot):
    t = np.linspace(0, 1, H)[:, None, None]
    a = np.array(top)[None, None, :]; b = np.array(bot)[None, None, :]
    img = (a + (b - a) * t) * np.ones((1, W, 1))
    return Image.fromarray(img.astype(np.uint8), "RGB")

def ridge(rng, base, amp, rough, n=W):
    ys = np.zeros(n); amp_i = amp
    for o in range(4):
        step = max(2, int(n / (4 * (2 ** o)) * rough))
        pts = [rng.uniform(-1, 1) for _ in range(n // step + 2)]
        for x in range(n):
            i = x // step; f = (x % step) / step
            ys[x] += (pts[i] * (1 - f) + pts[i + 1] * f) * amp_i
        amp_i *= 0.5
    return base + ys

def poly_ridge(d, ys, color, bottom=H):
    pts = [(0, bottom)] + [(x, float(ys[x])) for x in range(W)] + [(W - 1, bottom)]
    d.polygon(pts, fill=color)

def draw_far(d, rng, kind, pal, v):
    far, mid, near = pal["far"], pal["mid"], pal["near"]
    if kind in ("mesa", "storm", "glacier", "volcano", "swamp"):
        ys = ridge(rng, HORIZON - 70 - v * 6, 40 + v * 5, 1.0)
        if kind == "mesa": ys = np.round(ys / 14) * 14
        if kind == "glacier": ys = np.abs(ys - HORIZON + 70) * -0.8 + HORIZON - 70
        poly_ridge(d, ys, far)
        if kind == "volcano":
            cx = rng.randint(180, 460); hgt = 120 + v * 8
            d.polygon([(cx - 150, HORIZON), (cx - 25, HORIZON - hgt), (cx + 25, HORIZON - hgt), (cx + 150, HORIZON)], fill=mid)
            d.polygon([(cx - 25, HORIZON - hgt), (cx + 25, HORIZON - hgt), (cx + 8, HORIZON - hgt + 18), (cx - 8, HORIZON - hgt + 14)], fill=pal["glow"])
            for k in range(6):
                x = cx + rng.randint(-8, 8); y0 = HORIZON - hgt + 16
                d.line([(x, y0), (x + rng.randint(-40, 40), y0 + rng.randint(40, 100))], fill=pal["glow"], width=2)
        ys2 = ridge(rng, HORIZON - 30, 22, 0.8)
        poly_ridge(d, ys2, mid)
    elif kind in ("trees", "deadtree"):
        poly_ridge(d, ridge(rng, HORIZON - 40, 18, 0.7), far)
        for layer, col, hh in ((0, mid, 80), (1, near, 110)):
            x = -10
            while x < W + 10:
                th = rng.randint(hh - 25, hh + 25); tw = rng.randint(6, 12)
                y = HORIZON - 5 + layer * 12
                if kind == "trees":
                    d.rectangle([x, y - th, x + tw, y], fill=col)
                    for k in range(3):
                        r = rng.randint(16, 28)
                        d.ellipse([x - r + tw // 2, y - th - r + k * 14, x + r + tw // 2, y - th + r + k * 14], fill=col)
                else:
                    d.rectangle([x, y - th, x + tw, y], fill=col)
                    for k in range(rng.randint(2, 4)):
                        by = y - th + rng.randint(5, th - 10); dx = rng.choice([-1, 1]) * rng.randint(14, 34)
                        d.line([(x + tw // 2, by), (x + tw // 2 + dx, by - rng.randint(10, 26))], fill=col, width=3)
                x += rng.randint(26, 54)
    elif kind in ("islands", "floating"):
        poly_ridge(d, ridge(rng, HORIZON - 20, 8, 1.2), far)
        for k in range(rng.randint(4, 7)):
            x = rng.randint(20, W - 80); y = rng.randint(60, HORIZON - 80); w = rng.randint(50, 110)
            if kind == "floating":
                d.polygon([(x, y), (x + w, y), (x + w - 14, y + 26), (x + w // 2, y + 44), (x + 14, y + 26)], fill=mid)
                d.rectangle([x, y - 5, x + w, y + 1], fill=near)
            else:
                d.ellipse([x, y + 40, x + w, y + 70], fill=mid)
                d.polygon([(x + 10, y + 56), (x + w // 2, y + 6), (x + w - 10, y + 56)], fill=near)
    elif kind == "pillars":
        poly_ridge(d, ridge(rng, HORIZON - 30, 12, 1.0), far)
        x = 20
        while x < W:
            ph = rng.randint(90, 170); pw = 18
            d.rectangle([x, HORIZON - ph, x + pw, HORIZON], fill=mid)
            d.rectangle([x - 4, HORIZON - ph - 8, x + pw + 4, HORIZON - ph], fill=near)
            d.rectangle([x - 4, HORIZON - 4, x + pw + 4, HORIZON], fill=near)
            x += rng.randint(70, 120)

def draw_sky_objects(d, rng, el, pal, v):
    if el in ("gelap", "petir", "es", "racun") or v >= 3:
        for _ in range(60 if el in ("gelap", "es") else 25):
            x = rng.randint(0, W); y = rng.randint(0, 150)
            d.point((x, y), fill=(255, 255, 255))
    cx = rng.randint(80, W - 80); cy = rng.randint(34, 90); r = rng.randint(18, 32)
    col = {"gelap": (190, 30, 40), "es": (230, 245, 255), "cahaya": (255, 240, 150), "api": (255, 150, 60),
           "petir": (200, 200, 230)}.get(el, (255, 245, 210))
    if v % 2 == 0 or el in ("gelap", "cahaya", "api"):
        d.ellipse([cx - r - 6, cy - r - 6, cx + r + 6, cy + r + 6], fill=mix(pal["skyb"], col, 0.25))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
    # awan
    for _ in range(rng.randint(3, 7)):
        x = rng.randint(-20, W); y = rng.randint(20, 150); w = rng.randint(50, 120)
        c = mix(pal["skyt"], (255, 255, 255), 0.25 if el not in ("petir", "gelap", "racun") else -0.2 if False else 0.12)
        if el in ("petir", "gelap", "racun"): c = mix(pal["skyt"], (10, 10, 20), 0.35)
        for k in range(4):
            d.ellipse([x + k * w // 5, y - 8 + (k % 2) * 6, x + k * w // 5 + w // 2, y + 14 + (k % 2) * 6], fill=c)

def draw_ground(d, rng, kind, pal):
    g1, g2 = pal["g1"], pal["g2"]
    d.rectangle([0, HORIZON, W, H], fill=g1)
    for y in range(HORIZON, H, 6):
        t = (y - HORIZON) / (H - HORIZON)
        d.rectangle([0, y, W, y + 6], fill=mix(g1, g2, t))
    if kind == "grass":
        for _ in range(260):
            x = rng.randint(0, W); y = rng.randint(HORIZON + 4, H - 2)
            d.line([(x, y), (x + rng.randint(-2, 2), y - rng.randint(3, 8))], fill=mix(g2, pal["accent"], 0.4))
    elif kind == "crack":
        for _ in range(18):
            x = rng.randint(0, W); y = rng.randint(HORIZON + 8, H - 5)
            pts = [(x, y)]
            for k in range(rng.randint(3, 6)):
                x += rng.randint(-18, 18); y += rng.randint(2, 9); pts.append((x, y))
            d.line(pts, fill=mix(g2, (0, 0, 0), 0.5), width=2)
    elif kind in ("water", "pool"):
        for y in range(HORIZON, H, 9):
            for x in range(-20, W, 40):
                xx = x + (y % 18) * 2 + rng.randint(-4, 4)
                d.line([(xx, y), (xx + 22, y)], fill=mix(g1, pal["accent"], 0.5), width=2)
    elif kind == "lava":
        d.rectangle([0, HORIZON, W, H], fill=mix(g1, (0, 0, 0), 0.55))
        for _ in range(9):
            x = rng.randint(0, W); y = rng.randint(HORIZON + 8, H - 6); pts = [(x, y)]
            for k in range(rng.randint(5, 9)):
                x += rng.randint(-26, 26); y += rng.randint(-5, 9); pts.append((x, max(HORIZON + 3, min(H - 2, y))))
            d.line(pts, fill=pal["glow"], width=4); d.line(pts, fill=(255, 220, 120), width=1)
    elif kind == "ice":
        for _ in range(26):
            x = rng.randint(0, W); y = rng.randint(HORIZON + 6, H - 4)
            d.line([(x, y), (x + rng.randint(20, 60), y - rng.randint(0, 6))], fill=mix(g2, (255, 255, 255), 0.6), width=2)
    elif kind == "metal":
        for x in range(0, W, 64): d.line([(x, HORIZON), (x - 90 + (x // 64 % 3) * 30, H)], fill=mix(g1, (0, 0, 0), 0.4), width=2)
        for y in range(HORIZON + 30, H, 36): d.line([(0, y), (W, y)], fill=mix(g1, (0, 0, 0), 0.4), width=2)
    elif kind == "tile":
        for x in range(0, W + 1, 80): d.line([(x, HORIZON), (x - 160 + x // 2, H)], fill=mix(g2, (255, 255, 255), 0.35), width=1)
        for y in range(HORIZON + 14, H, 26): d.line([(0, y), (W, y)], fill=mix(g2, (255, 255, 255), 0.35), width=1)
    elif kind == "ash":
        for _ in range(150):
            x = rng.randint(0, W); y = rng.randint(HORIZON + 4, H - 2)
            d.point((x, y), fill=mix(g2, (150, 100, 190), 0.4))

def draw_fx(d, rng, kind, pal, n):
    c = pal["accent"]
    for _ in range(n):
        x = rng.randint(0, W); y = rng.randint(30, H - 10)
        if kind in ("firefly", "sparkle", "wisp"):
            d.rectangle([x, y, x + 1, y + 1], fill=c)
            if rng.random() < 0.4: d.rectangle([x - 1, y, x + 2, y + 1], fill=mix(c, pal["skyb"], 0.5))
        elif kind == "ember": d.rectangle([x, y, x + 1, y + 2], fill=rng.choice([(255, 160, 40), (255, 90, 30), (255, 220, 120)]))
        elif kind == "snow": d.rectangle([x, y, x + 1, y + 1], fill=(245, 250, 255))
        elif kind == "bubble": d.ellipse([x, y, x + 4, y + 4], outline=mix(c, (255, 255, 255), 0.6))
        elif kind == "dust": d.line([(x, y), (x + 5, y + 1)], fill=mix(pal["skyb"], (255, 230, 180), 0.4))
        elif kind == "streak": d.line([(x, y), (x + rng.randint(14, 34), y)], fill=mix(pal["skyb"], (255, 255, 255), 0.5))
        elif kind == "spore": d.ellipse([x, y, x + 2, y + 2], fill=c)
        elif kind == "bolt":
            if rng.random() < 0.05:
                pts = [(x, 0)]; yy = 0
                while yy < HORIZON:
                    yy += rng.randint(14, 30); x += rng.randint(-14, 14); pts.append((x, yy))
                d.line(pts, fill=(255, 255, 190), width=3); d.line(pts, fill=(255, 255, 255), width=1)

def make(el, variant, seed, name_tier=0):
    e = EL[el]; rng = random.Random(seed)
    h0 = e["h"] + (variant % 5 - 2) * 0.035 + rng.uniform(-0.01, 0.01)
    night = variant in (1, 3) or el in ("gelap",)
    sat = max(0.15, e["sky"][1] + rng.uniform(-0.1, 0.1))
    skyt = hsv(e["sky"][0] + (variant % 5 - 2) * 0.02, sat, 0.30 if night else 0.62 + (variant % 3) * 0.06)
    skyb = hsv(e["sky"][0] + (variant % 5 - 2) * 0.02 + 0.03, sat * 0.8, 0.55 if night else 0.95)
    if el == "api": skyt = hsv(0.0 + variant * 0.01, 0.9, 0.25 + variant * 0.03); skyb = hsv(0.07, 0.85, 0.85)
    if el == "gelap": skyt = hsv(0.76 + variant * 0.01, 0.8, 0.12 + variant * 0.02); skyb = hsv(0.85, 0.7, 0.4 + variant * 0.03)
    if el == "es":
        skyt = hsv(0.5 + 0.035 * (variant % 5), 0.45, 0.38 if night else 0.78); skyb = hsv(0.48 + 0.04 * (variant % 5), 0.2, 0.75 if night else 1.0)
    pal = dict(skyt=skyt, skyb=skyb,
               far=mix(skyb, hsv(h0, 0.45, 0.45), 0.55), mid=hsv(h0, 0.5, 0.40 if night else 0.50),
               near=hsv(h0, 0.55, 0.26 if night else 0.34),
               g1=hsv(h0 + 0.01, 0.55, 0.45 if night else 0.58), g2=hsv(h0 + 0.02, 0.6, 0.28 if night else 0.36),
               accent=hsv(h0, 0.35, 1.0), glow=(255, 110, 30))
    if el == "es": pal.update(g1=hsv(0.55 + 0.03 * (variant % 5), 0.12, 0.95 if not night else 0.7), g2=hsv(0.57 + 0.03 * (variant % 5), 0.3, 0.88 if not night else 0.5), far=hsv(0.55 + 0.03 * (variant % 5), 0.25, 0.85 if not night else 0.5), mid=hsv(0.57 + 0.03 * (variant % 5), 0.4, 0.75 if not night else 0.4), near=hsv(0.6 + 0.03 * (variant % 5), 0.5, 0.6 if not night else 0.3), accent=(220, 245, 255))
    if el == "cahaya": pal.update(g1=(240, 225, 170), g2=(200, 175, 100), far=(235, 215, 170), mid=(215, 190, 130), near=(180, 150, 90), accent=(255, 255, 210))
    if el == "gelap": pal.update(accent=(190, 120, 255), far=(50, 25, 70), mid=(35, 18, 55), near=(20, 10, 36))
    img = gradient(skyt, skyb); d = ImageDraw.Draw(img)
    draw_sky_objects(d, rng, el, pal, variant)
    draw_far(d, rng, e["far"], pal, variant)
    draw_ground(d, rng, e["ground"], pal)
    draw_fx(d, rng, e["fx"], pal, 70 + variant * 12 + name_tier * 40)
    arr = np.asarray(img).astype(np.float64)
    yy, xx = np.mgrid[0:H, 0:W]
    vig = 1 - 0.28 * (((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2) * 0.5
    arr *= vig[..., None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")

# urutan region stage: tiap elemen = 5 stage berturut-turut
REGIONS = ["hutan", "tanah", "air", "api", "angin", "es", "petir", "racun", "cahaya", "gelap"]
STAGE_NAMES = {
 "hutan":  ["Hutan Pemula", "Rimba Lumut", "Lembah Pakis", "Hutan Kabut", "Gerbang Rimba"],
 "tanah":  ["Padang Batu", "Ngarai Merah", "Gurun Retak", "Bukit Fosil", "Tebing Purba"],
 "air":    ["Teluk Tenang", "Karang Biru", "Laguna Dalam", "Pulau Ombak", "Samudra Badai"],
 "api":    ["Kawah Muda", "Lembah Bara", "Sungai Lava", "Gunung Api", "Jantung Magma"],
 "angin":  ["Dataran Bayu", "Tebing Angin", "Pulau Melayang", "Menara Awan", "Pusaran Langit"],
 "es":     ["Padang Salju", "Gua Kristal", "Danau Beku", "Gletser Biru", "Puncak Abadi"],
 "petir":  ["Dataran Badai", "Menara Kilat", "Lembah Voltase", "Reaktor Tua", "Mahkota Petir"],
 "racun":  ["Rawa Hijau", "Hutan Jamur", "Kolam Beracun", "Rawa Bangkai", "Sarang Bisa"],
 "cahaya": ["Taman Fajar", "Kuil Emas", "Aula Cahaya", "Menara Surya", "Singgasana Suci"],
 "gelap":  ["Hutan Senja", "Makam Sunyi", "Reruntuhan Iblis", "Lembah Arwah", "Takhta Kegelapan"],
}
# latar shop: (id, nama, elemen, tier, variant)
SHOP = [
 ("hutan_awal", "Hutan Awal", "hutan", "basic", 7), ("padang_debu", "Padang Debu", "tanah", "basic", 8),
 ("telaga_kecil", "Telaga Kecil", "air", "basic", 9), ("bukit_angin", "Bukit Angin", "angin", "basic", 6),
 ("kawah_senja", "Kawah Senja", "api", "special", 6), ("salju_tipis", "Salju Tipis", "es", "special", 7),
 ("rawa_hijau", "Rawa Lembap", "racun", "special", 8), ("lapangan_petir", "Lapangan Petir", "petir", "special", 9),
 ("karang_mutiara", "Karang Mutiara", "air", "epic", 5), ("sarang_naga", "Sarang Naga Api", "api", "epic", 7),
 ("rimba_roh", "Rimba Roh", "hutan", "epic", 8), ("gua_permata", "Gua Permata", "tanah", "epic", 9),
 ("kuil_langit", "Kuil Langit", "cahaya", "legend", 6), ("neraka_es", "Neraka Es", "es", "legend", 8),
 ("alam_iblis", "Alam Iblis Kultivator", "gelap", "legend", 7), ("badai_abadi", "Badai Abadi", "petir", "legend", 8),
]
TIERN = {"basic": 0, "special": 1, "epic": 2, "legend": 4}

if __name__ == "__main__":
    os.makedirs(os.path.join(ROOT, "assets", "stages"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "assets", "arenas"), exist_ok=True)
    n = 0
    for ri, el in enumerate(REGIONS):
        for k in range(5):
            n += 1
            make(el, k, 1000 + n * 17).save(os.path.join(ROOT, "assets", "stages", f"stage_{n:02d}.png"), optimize=True)
    for (aid, nm, el, tier, var) in SHOP:
        make(el, var, 5000 + hash(aid) % 997 if False else 5000 + sum(map(ord, aid)), TIERN[tier]).save(os.path.join(ROOT, "assets", "arenas", aid + ".png"), optimize=True)
    print("ok", n)
