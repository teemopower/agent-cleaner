"""Draws stand-in photos for store screenshots: sets of near-identical scenes, exact copies and soft shots."""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "media"
os.makedirs(OUT, exist_ok=True)
W, H = 1200, 1600

def sky(d, top, bottom):
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))

def grain(img, rnd, amount=14):
    px = img.load()
    for _ in range(90000):
        x, y = rnd.randrange(W), rnd.randrange(H)
        r, g, b = px[x, y]
        k = rnd.randint(-amount, amount)
        px[x, y] = (max(0, min(255, r + k)), max(0, min(255, g + k)), max(0, min(255, b + k)))
    return img

def hills(d, rnd, base, colors):
    for i, col in enumerate(colors):
        pts = [(0, H)]
        level = base + i * 150
        phase = rnd.random() * 6
        for x in range(0, W + 40, 40):
            pts.append((x, level + math.sin(x / 170 + phase) * 70 + math.sin(x / 61 + phase * 2) * 25))
        pts.append((W, H))
        d.polygon(pts, fill=col)

def sunset(seed, shift=0):
    rnd = random.Random(seed)
    img = Image.new("RGB", (W, H)); d = ImageDraw.Draw(img)
    sky(d, (250, 170, 90), (120, 60, 110))
    sx = 380 + rnd.randint(0, 400) + shift
    d.ellipse([sx - 120, 520, sx + 120, 760], fill=(255, 226, 150))
    hills(d, rnd, 900, [(92, 62, 110), (60, 42, 84), (34, 26, 56)])
    return grain(img, rnd)

def beach(seed, shift=0):
    rnd = random.Random(seed)
    img = Image.new("RGB", (W, H)); d = ImageDraw.Draw(img)
    sky(d, (110, 190, 240), (210, 236, 250))
    d.rectangle([0, 800, W, 1150], fill=(40, 140, 190))
    for i in range(7):
        y = 830 + i * 44
        d.line([(0, y), (W, y + rnd.randint(-8, 8))], fill=(210, 240, 250), width=5)
    d.polygon([(0, 1150), (W, 1090), (W, H), (0, H)], fill=(238, 214, 160))
    ux = 620 + shift
    d.pieslice([ux - 240, 900, ux + 240, 1380], 180, 360, fill=(240, 90, 70))
    d.line([(ux, 1140), (ux, 1480)], fill=(90, 70, 60), width=14)
    return grain(img, rnd)

def city(seed, shift=0):
    rnd = random.Random(seed)
    img = Image.new("RGB", (W, H)); d = ImageDraw.Draw(img)
    sky(d, (16, 22, 60), (70, 50, 120))
    x = -shift
    while x < W:
        w = rnd.randint(90, 190); h = rnd.randint(380, 980)
        d.rectangle([x, H - h, x + w - 12, H], fill=(22, 26, 46))
        for wy in range(H - h + 30, H - 30, 56):
            for wx in range(int(x) + 16, int(x + w) - 34, 40):
                if rnd.random() < 0.55:
                    d.rectangle([wx, wy, wx + 18, wy + 28], fill=(250, 214, 120))
        x += w
    return grain(img, rnd, 10)

def plate(seed, shift=0):
    rnd = random.Random(seed)
    img = Image.new("RGB", (W, H), (150, 104, 70)); d = ImageDraw.Draw(img)
    for i in range(0, W, 150):
        d.line([(i, 0), (i + 60, H)], fill=(132, 90, 60), width=8)
    cx, cy = 600 + shift, 820
    d.ellipse([cx - 440, cy - 440, cx + 440, cy + 440], fill=(244, 240, 232))
    d.ellipse([cx - 330, cy - 330, cx + 330, cy + 330], fill=(232, 226, 214))
    for _ in range(9):
        a = rnd.random() * 6.28; r = rnd.randint(40, 230); s = rnd.randint(50, 110)
        col = rnd.choice([(214, 70, 60), (96, 160, 80), (240, 190, 70), (150, 90, 50)])
        d.ellipse([cx + math.cos(a) * r - s, cy + math.sin(a) * r - s, cx + math.cos(a) * r + s, cy + math.sin(a) * r + s], fill=col)
    return grain(img, rnd)

def meadow(seed, shift=0):
    rnd = random.Random(seed)
    img = Image.new("RGB", (W, H)); d = ImageDraw.Draw(img)
    sky(d, (120, 200, 250), (230, 244, 250))
    for _ in range(5):
        x, y = rnd.randint(0, W), rnd.randint(120, 520)
        for k in range(5):
            d.ellipse([x + k * 70 + shift, y + rnd.randint(-20, 20), x + k * 70 + 170 + shift, y + 110], fill=(255, 255, 255))
    hills(d, rnd, 880, [(120, 190, 100), (86, 160, 84), (60, 130, 70)])
    for _ in range(140):
        x, y = rnd.randint(0, W), rnd.randint(1250, H - 10)
        d.ellipse([x, y, x + 16, y + 16], fill=rnd.choice([(250, 220, 80), (250, 250, 250), (240, 120, 150)]))
    return grain(img, rnd)

def stamp(img, name, when):
    exif = Image.Exif()
    exif[306] = when
    exif.get_ifd(0x8769)[36867] = when
    img.save(os.path.join(OUT, name), "JPEG", quality=92, exif=exif)

makers = [sunset, beach, city, plate, meadow]
n = 0
# Sets of lookalikes: same scene, small shifts, seconds apart.
for s in range(14):
    make = makers[s % len(makers)]
    count = 2 + (s % 3)
    for k in range(count):
        stamp(make(100 + s, shift=k * 6), f"set{s:02d}_{k}.jpg", f"2025:{1 + s % 12:02d}:{3 + s:02d} 10:{s:02d}:{k * 4:02d}")
        n += 1
# Single scenes.
for s in range(16):
    stamp(makers[s % len(makers)](500 + s), f"solo{s:02d}.jpg", f"2024:{1 + s % 12:02d}:{5 + s:02d} 15:20:00"); n += 1
# Exact copies: the very same file twice.
for s in range(5):
    img = makers[s % len(makers)](800 + s)
    for k in range(2):
        stamp(img, f"copy{s}_{k}.jpg", f"2025:03:{10 + s:02d} 09:00:00"); n += 1
# Soft, shaky shots.
for s in range(6):
    img = makers[s % len(makers)](900 + s).filter(ImageFilter.GaussianBlur(14))
    stamp(img, f"soft{s}.jpg", f"2025:08:{2 + s:02d} 18:00:00"); n += 1
print(n, "pictures in", OUT)
