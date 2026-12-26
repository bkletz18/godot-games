"""Paints what the town (view/town.gd) is made of: bone-white marble, tarnished gold, black iron, roses and blood-red water, and the sea of clouds under it.
Writes assets/models/town_atlas.png, town_glow.png and town_tiles.json (everything the common atlas has, and the town's own tiles below it),
and assets/art/town_clouds.png (seamless: red = how high, green and blue = which way it faces, alpha = drawn lines).
python3 tools/town_tiles.py, then test/models_bake.gd for the kinds that begin with town_"""
import json
import numpy as np
from PIL import Image

DIR = "assets/models/"
rng = np.random.default_rng(7)
atlas = np.asarray(Image.open(DIR + "atlas.png").convert("RGBA")).copy()
glow = np.asarray(Image.open(DIR + "glow.png").convert("RGBA")).copy()
book = json.load(open(DIR + "tiles.json"))
tiles = book["tiles"]
FREE = max(t[1] + t[3] for t in tiles.values())
atlas[FREE:] = 0
glow[FREE:] = (0, 0, 0, 255)
pen = [0, FREE, 0]


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


MARBLE, SHADE, DEEP, GOLD, GOLD_LOW = rgb("b9b2a6"), rgb("6f6c72"), rgb("1a1a22"), rgb("a87c3c"), rgb("46290f")


def noise(w, h, n, seed):
    """Smooth and seamless, 0..1"""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    out = np.zeros((h, w), np.float32)
    for _ in range(16):
        fx, fy = r.integers(-n, n + 1, 2)
        out += np.sin(6.2832 * (fx * x / w + fy * y / h) + r.random() * 6.283) / (1 + np.hypot(fx, fy)) ** 0.7
    return (out - out.min()) / (out.max() - out.min())


def marble(w, h, seed=1):
    v = np.abs(noise(w, h, 4, seed) - 0.5)
    a = MARBLE * (0.95 + 0.07 * noise(w, h, 6, seed + 50))[..., None]
    a = a * (1 - 0.24 * np.clip(1 - v * 22, 0, 1))[..., None] + rgb("6a3030") * (0.05 * np.clip(1 - v * 22, 0, 1))[..., None]
    y, x = np.mgrid[0:h, 0:w]
    bend = noise(w, h, 2, seed + 90)
    cut = np.abs(((y + bend * 14) / 4.0) % 1.0 - 0.5) < 0.13       # fine lines cut into the stone, as in an engraving
    a = a * (1 - 0.13 * (cut & (bend > 0.42)))[..., None]
    return a + rng.normal(0, 1.6, (h, w, 1))


def put(name, a, alpha=None, light=None):
    h, w = a.shape[:2]
    if pen[0] + w > 1024:
        pen[0], pen[1], pen[2] = 0, pen[1] + pen[2], 0
    x, y = pen[0], pen[1]
    assert y + h <= 512, name
    atlas[y:y + h, x:x + w, :3] = np.clip(a, 0, 255)
    atlas[y:y + h, x:x + w, 3] = 255 if alpha is None else np.where(alpha, 255, 0)
    glow[y:y + h, x:x + w, :3] = 0 if light is None else np.clip(light, 0, 255)
    glow[y:y + h, x:x + w, 3] = 255
    tiles[name] = [x, y, w, h]
    pen[0], pen[2] = x + w, max(pen[2], h)


def mix(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


# the tall ones first, so the rows stay tight
def arcade():
    """A blind arch between two pilasters: walls, spires, bridges"""
    w, h = 64, 96
    a = marble(w, h, 3)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = np.abs(x - 31.5)
    for r, k in ((22, 0.80), (20, 1.06), (18, 0.72), (16.5, 0.0)):
        hole = (dx < r) & ((y > 34) | (np.hypot(dx, (y - 34) * 0.85) < r))
        if k == 0.0:
            deep = np.clip((y - 20) / 70, 0, 1)[..., None]
            back = rgb("08080c") * (1 - deep) + rgb("241c22") * deep
            back = back * (0.94 + 0.1 * (np.abs((x % 11) - 5) < 1))[..., None]
            a = np.where(hole[..., None], back, a)
        else:
            a = np.where(hole[..., None], marble(w, h, 3) * k, a)
    lace = marble(w, h, 3) * 0.62                # tracery: a mullion, two pointed lights, a ring with four leaves
    in_it = (dx < 16.5) & ((y > 34) | (np.hypot(dx, (y - 34) * 0.85) < 16.5))
    two = np.minimum(np.hypot(x - 23.5 + 5, (y - 46) * 0.8), np.hypot(x - 39.5 - 5, (y - 46) * 0.8))
    ring = np.hypot(dx, y - 30)
    leaf = np.minimum(np.hypot(dx - 3, y - 30), np.minimum(np.hypot(dx, y - 27), np.hypot(dx, y - 33)))
    bones = (dx < 1) & (y > 38) | (np.abs(ring - 7.5) < 1.1) | (np.abs(two - 12) < 0.9) & (y < 46) & (y > 36) | (ring < 7) & (leaf > 3.4)
    a = np.where((in_it & bones)[..., None], lace, a)
    a[:3] *= 1.05
    a[3:5] = GOLD
    a[5] = GOLD_LOW
    a[6:8] *= 0.7
    a[9:12, ::4] *= 0.72
    a[-3:] *= 0.86
    a[:, :1] *= 0.8
    return a


put("arcade", arcade())


def gothic():
    """A tall window with a warm light behind it"""
    w, h = 32, 96
    a = marble(w, h, 5)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = np.abs(x - 15.5)
    inside = lambda r: (dx < r) & (y < 90) & ((y > 30) | (np.hypot(dx + r * 0.7, (y - 30) * 0.62) < r * 1.7))
    a[inside(11.5)] = SHADE * 0.8
    a[inside(10)] = GOLD * 0.85
    pane = inside(8.5)
    warm = rgb("ffb060") * (0.55 + 0.45 * noise(w, h, 3, 8))[..., None]
    rose = np.hypot(dx, y - 24)
    lead = ((x + y) % 7 < 1) | ((x - y) % 7 < 1)
    bars = (dx < 1) & (y > 31) | (np.abs(rose - 6.5) < 1) | (np.abs(y - 60) < 1) | lead & (y > 31)
    red = (rose < 5.5) | ((np.floor(y / 14) + (x > 15.5)) % 5 == 1) & (y > 31)
    warm = np.where(red[..., None], rgb("d02a1c") * (0.7 + 0.5 * noise(w, h, 3, 8))[..., None], warm)
    a[pane] = (warm * 0.8)[pane]
    a[pane & bars] = rgb("15131a")
    g = np.zeros((h, w, 3), np.float32)
    g[pane & ~bars] = (warm * np.array([1.0, 0.60, 0.28]) * 0.95)[pane & ~bars]
    return a, g


a, g = gothic()
put("gothic", a, light=g)


def flute(gold=False):
    w, h = 32, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.arcsin(np.clip((x - 15.5) / 16, -1, 1))
    rib = np.abs(np.sin(ang * 7.0))
    a = marble(w, h, 6) * (0.70 + 0.34 * rib)[..., None]
    a *= (1.04 - 0.30 * np.clip((x - 10) / 22, 0, 1))[..., None]
    return a


put("flute", flute())


def robe():
    w, h = 32, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    f = np.sin(x * 0.75 + np.sin(y * 0.07) * 2.4 + y * 0.05) * 0.5 + 0.5
    a = marble(w, h, 9) * (0.66 + 0.40 * f)[..., None]
    return a * (1.04 - 0.28 * np.clip((x - 10) / 22, 0, 1))[..., None]


put("robe", robe())


def scales(c, seed):
    """Roof tiles, row over row"""
    h = w = 32
    y, x = np.mgrid[0:h, 0:w]
    row = y // 8
    at = (x + (row % 2) * 4) % 8
    k = np.random.default_rng(seed).random((4, 8))
    a = np.ones((h, w, 1)) * rgb(c) * (0.78 + 0.34 * k[row, ((x + (row % 2) * 4) // 8) % 8])[..., None]
    a *= (1.12 - 0.05 * (y % 8))[..., None]
    a[np.hypot(at - 3.5, (y % 8) - 2.5) > 4.9] *= 0.5
    a[y % 8 == 0] *= 0.62
    return a


put("terra", scales("43181a", 1))
put("slate", scales("2c2e37", 2))


def cloth(c):
    a = robe()
    return a / 190.0 * rgb(c) * 1.12


for name, c in (("clothblue", "2c3a40"), ("clothred", "6e1214"), ("clothink", "1e1d24"), ("clothgold", "8a6a3a"), ("clothgrey", "77747a"), ("clothgreen", "26342c")):
    put(name, cloth(c))


# ---- drawn like the posters: thin lines, circles, a star with four long points
def star4(x, y, r, thin=0.5):
    """Inside a star with four points, r long"""
    return (np.abs(x) / r) ** thin + (np.abs(y) / r) ** thin < 1.0


def flag(ground, ink, seed):
    """A hanging cloth with a sign on it, torn at the foot"""
    w, h = 32, 96
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, dx = x - 15.5, np.abs(x - 15.5)
    fold = 0.80 + 0.28 * np.sin(x * 0.55 + np.sin(y * 0.05 + seed) * 1.6)
    a = np.ones((h, w, 1)) * rgb(ground) * fold[..., None]
    pen_ = np.zeros((h, w), bool)
    pen_ |= star4(cx, y - 32, 13) | (np.abs(np.hypot(cx, y - 32) - 10) < 0.6)
    pen_ |= (dx < 0.8) & (y > 45) & (y < 72) | star4(cx, y - 60, 6, 0.6) | (np.abs(y - 52) < 0.6) & (dx < 5)
    pen_ |= (np.abs(dx - 12.5) < 0.5) & (y > 6) | (np.abs(y - 10) < 0.6) & (dx < 13) | (np.abs(y - 76) < 0.6) & (dx < 13)
    a[pen_] = (rgb(ink) * fold[..., None])[pen_]
    a[dx > 14.4] = GOLD * 0.8
    a[:4] = GOLD
    a[4] = GOLD_LOW
    r_ = np.random.default_rng(seed)
    foot = 88 - np.abs(dx - 8) * 0.8 - np.repeat(r_.integers(0, 6, 16), 2)
    return a, y < foot


for name, c, ink, seed in (("flagred", "5c0f12", "cfc3ae", 1), ("flagink", "15141a", "b9ae9c", 2), ("flagbone", "a69e90", "5c0f12", 3)):
    a, s = flag(c, ink, seed)
    put(name, a, s)


def plaque():
    """A sign cut in black stone and laid out in gold"""
    y, x = np.mgrid[0:48, 0:48].astype(np.float32) - 23.5
    a = np.ones((48, 48, 1)) * rgb("17161b") * (0.8 + 0.4 * noise(48, 48, 4, 23))[..., None]
    d = np.hypot(x, y)
    m = np.maximum(np.abs(x), np.abs(y))
    a[(np.abs(d - 20) < 0.7) | (np.abs(d - 13) < 0.6) | (np.minimum(np.abs(x), np.abs(y)) < 0.5) & (d < 20)] = rgb("8f877a")
    a[star4(x, y, 19)] = rgb("cfc6b4")
    a[star4(x + y, x - y, 14, 0.55)] = GOLD
    a[d < 2.5] = rgb("7c1518")
    a[m > 21] = GOLD
    a[m > 22.6] = GOLD_LOW
    return a


put("plaque", plaque())


def niche():
    """Somebody in stone in the shade of a wall"""
    w, h = 32, 96
    a = marble(w, h, 27)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, dx = x - 15.5, np.abs(x - 15.5)
    hole = (dx < 12) & (y < 88) & ((y > 26) | (np.hypot(dx + 8, (y - 26) * 0.75) < 20))
    rim = (dx < 13.6) & (y < 90) & ((y > 26) | (np.hypot(dx + 8, (y - 26) * 0.75) < 21.6))
    a[rim] = GOLD * 0.8
    a[hole] = (rgb("0b0a0f")[None, None] * np.ones((h, w, 1)))[hole]
    body = (dx < 4.6 + (y - 36) * 0.085) & (y > 36) & (y < 84) & hole
    head = np.hypot(dx, (y - 31) * 0.8) < 4.4
    fold = 0.55 + 0.4 * (np.sin(x * 1.3 + y * 0.05) * 0.5 + 0.5)
    lit = np.clip(1.05 - (x - 9) * 0.045, 0.3, 1.1)
    a[body] = (MARBLE * (fold * lit)[..., None])[body]
    a[head] = (MARBLE * lit[..., None])[head]
    a[(np.hypot(dx, (y - 32.5) * 0.8) < 2.4)] = rgb("1b171b")
    a[(np.abs(np.hypot(dx, y - 30) - 8.5) < 0.8) & hole] = GOLD
    a[(dx < 3) & (np.abs(y - 49) < 2)] = MARBLE * 0.95
    a[(y > 84) & (y < 88) & hole] = GOLD_LOW
    return a


put("niche", niche())


def frieze():
    """A band of carving: stars in circles, with leaves between"""
    y, x = np.mgrid[0:32, 0:64].astype(np.float32)
    a = marble(64, 32, 29) * 0.55
    cx = (x % 32) - 15.5
    d = np.hypot(cx, y - 15.5)
    up = (np.abs(d - 12) < 1.2) | star4(cx, y - 15.5, 11) | (np.abs(np.hypot(np.abs(cx) - 16, (y - 15.5) * 0.7) - 5) < 1.1)
    a[up] = (marble(64, 32, 30) * 1.05)[up]
    a[np.roll(up, 1, 0) & ~up] *= 0.45
    a[:3] = GOLD
    a[-3:] = GOLD * 0.8
    a[3] = a[-4] = GOLD_LOW
    return a


put("frieze", frieze())


def door():
    w, h = 32, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = np.abs(x - 15.5)
    a = np.ones((h, w, 1)) * rgb("2a1a16") * (0.75 + 0.5 * noise(w, h, 5, 33))[..., None]
    a[x % 5 < 1] *= 0.5
    for at in (14, 34, 54):
        a[(np.abs(y - at) < 1.6) & (dx < 14)] = rgb("4d4a52")
        a[(np.abs(y - at) < 0.8) & (x % 4 < 1.5) & (dx < 14)] = rgb("a39c92")
    a[dx < 0.8] = rgb("050507")
    a[(np.abs(np.hypot(dx - 4, y - 40) - 2.6) < 0.8)] = GOLD
    a[(dx > 14) | (y < 2)] = GOLD * 0.7
    return a


put("door", door())


def fence():
    """Iron with points, seen through"""
    y, x = np.mgrid[0:32, 0:32].astype(np.float32)
    dx = np.abs((x % 8) - 3.5)
    s = (dx < 0.9) & (y > 5) | (dx < (y - 0) * 0.45) & (y < 6) & (dx < 2.2) | (np.abs(y - 9) < 1) | (np.abs(y - 28) < 1) | (np.abs(np.hypot(dx, y - 14) - 2.8) < 0.7)
    a = np.ones((32, 32, 1)) * rgb("34323a")
    a[dx < 0.6] = rgb("6e6a72")
    a[y < 5] = GOLD
    return a, s


a, s = fence()
put("fence", a, s)


def chain():
    y, x = np.mgrid[0:32, 0:8].astype(np.float32)
    odd = (y // 5) % 2 == 0
    s = np.where(odd, np.abs(np.abs(x - 3.5) - 1.8) < 0.8, np.abs(x - 3.5) < 0.9)
    return np.ones((32, 8, 1)) * rgb("8a8078") * np.where(x < 4, 1.0, 0.6)[..., None], s


a, s = chain()
put("chain", a, s)


def tent(c, ink):
    """A strip of awning: a gold seam to both sides, small stars, worn"""
    w, h = 16, 48
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    a = np.ones((h, w, 1)) * rgb(c) * (0.80 + 0.3 * noise(w, h, 3, 35))[..., None] * (0.93 + 0.1 * np.sin(x * 0.8))[..., None]
    a[star4(x - 7.5, y - 30, 6, 0.5)] = rgb(ink) * 0.8
    a[(np.abs(y - 42) < 0.6) | (np.abs(y - 45) < 0.6)] = rgb(ink) * 0.7
    a[(x < 1)] = GOLD * 0.75
    a[(x > 14)] *= 0.55
    return a


put("tentred", tent("4c0f12", "a07c46"))
put("tentink", tent("1d1c23", "8f877a"))
put("tentbone", tent("8d8577", "4c0f12"))


def bricks():
    """Plain cut stone for plinths: a sunk panel with a line round it"""
    y, x = np.mgrid[0:32, 0:32].astype(np.float32) - 15.5
    m = np.maximum(np.abs(x), np.abs(y))
    a = marble(32, 32, 37) * 0.92
    a[m > 14.6] *= 0.6
    a[np.abs(m - 12) < 0.6] = GOLD * 0.85
    a[m < 11] *= 0.72
    a[star4(x, y, 10)] = (marble(32, 32, 38) * 1.05)[star4(x, y, 10)]
    return a


put("panel", bricks())


def hem(c, trim):
    """A robe with worked borders"""
    a = robe() / 190.0 * rgb(c) * 1.12
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    fold = (a.sum(-1) / a.sum(-1).max())[..., None]
    band = (y > 54) & (y < 60)
    a[band] = (rgb(trim) * (0.5 + 0.7 * fold))[band]
    a[(y > 55) & (y < 59) & ((x + np.floor(y)) % 4 < 1.5)] *= 0.35
    a[(y > 49) & (y < 52) & (x % 5 < 2)] = rgb(trim) * 0.8
    a[y > 61] *= 0.7
    return a


for name, c, trim in (("hemwhite", "b9b2a6", "a87c3c"), ("hemred", "6e1214", "a87c3c"), ("hemink", "1e1d24", "7c1518"), ("hemgrey", "77747a", "2a2830")):
    put(name, hem(c, trim))


def rose_window():
    w = h = 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32) - 31.5
    d, t = np.hypot(x, y), np.arctan2(y, x)
    a = marble(w, h, 5)
    a[d < 30] = GOLD_LOW
    a[d < 28] = GOLD
    pane = (d < 26) & (d > 7) & (np.abs(np.sin(t * 6)) > 0.22) & (np.abs(d - 17) > 1.2) | (d < 5)
    a[d < 26] = rgb("121016")
    hue = np.where((np.floor(t / (np.pi / 6)) % 2 == 0)[..., None], rgb("b8622a"), rgb("7e1418"))
    a[pane] = hue[pane]
    g = np.zeros((h, w, 3), np.float32)
    g[pane] = hue[pane] * 0.8
    return a, g


a, g = rose_window()
put("rosewin", a, light=g)


def ribs():
    """The upright lines of a tower that is mostly height"""
    w, h = 32, 64
    y, x = np.mgrid[0:h, 0:w]
    a = marble(w, h, 15)
    a[(x % 8) < 3] = rgb("1d1c24")
    a[(x % 8) == 3] *= 1.1
    a[(x % 8) == 2] = rgb("0b0a0f")
    lit = ((x % 8) < 2) & ((y // 4 * 7 + x // 8 * 13) % 11 < 3) & (y % 4 < 3)
    a[lit] = rgb("ffce80")
    g = np.zeros((h, w, 3), np.float32)
    g[lit] = rgb("ff9040") * 0.8
    a[y % 32 == 0] = GOLD * 0.9
    return a, g


a, g = ribs()
put("ribs", a, light=g)


def ribbed(c, low, n=8):
    w, h = 48, 64
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.arcsin(np.clip((x - 23.5) / 24, -1, 1))
    rib = np.abs(np.sin(ang * n))
    a = c * (1.10 - 0.45 * np.clip((x - 12) / 36, 0, 1))[..., None]
    a = mix(low[None, None] * np.ones((h, w, 1)), a, np.clip(rib * 1.7, 0, 1))
    shine = np.exp(-((x - 14) / 4.5) ** 2) * 0.55
    return mix(a, rgb("e8dccb")[None, None], shine) + rng.normal(0, 2, (h, w, 1))


put("domegold", ribbed(GOLD, GOLD_LOW, 12))
put("domewhite", ribbed(MARBLE, SHADE, 12))
put("domeblue", ribbed(rgb("33353f"), rgb("0c0c11"), 13))
put("domered", ribbed(rgb("5a1216"), rgb("1c0406"), 13))


def ashlar():
    a = marble(64, 64, 11)
    y, x = np.mgrid[0:64, 0:64]
    row = y // 16
    at = (x + (row % 2) * 16) % 32
    k = np.random.default_rng(3).random((4, 3))
    a *= (0.93 + 0.10 * k[row, ((x + (row % 2) * 16) // 32) % 3])[..., None]
    grime = np.clip(noise(64, 64, 5, 14) * 1.6 - 0.75, 0, 1)
    a *= (1 - 0.34 * grime)[..., None]
    drip = np.clip(noise(64, 1, 12, 16) * 1.8 - 1.0, 0, 1) * (1 - (y % 32) / 40.0)       # rain has run down it
    a *= (1 - 0.35 * drip)[..., None]
    crack = (np.abs(noise(64, 64, 6, 18) - 0.5) < 0.012) & (noise(64, 64, 2, 19) > 0.55)
    a[crack] *= 0.45
    chip = np.random.default_rng(4).random((64, 64)) < 0.10
    a[((y % 16 == 15) | (at == 31)) | (((y % 16 == 14) | (at == 30)) & chip)] *= 0.55
    a[(y % 16 == 0) | (at == 0)] *= 1.12
    return a


put("ashlar", ashlar())
put("marble", marble(64, 64, 12))


def water():
    n = noise(64, 64, 5, 21)
    v = np.clip(1 - np.abs(n - 0.5) * 16, 0, 1)
    a = mix(np.ones((64, 64, 1)) * rgb("26040a"), np.ones((64, 64, 1)) * rgb("640a0e"), noise(64, 64, 3, 22))
    a = mix(a, np.ones((64, 64, 1)) * rgb("d8503e"), v * 0.6)
    return a


a = water()
put("water", a, light=a * 0.34)


def fall():
    w, h = 64, 64
    n = noise(w, h, 9, 31)
    streak = np.repeat(noise(w, 1, 14, 32), h, 0) * 0.6 + n * 0.5
    a = mix(np.ones((h, w, 1)) * rgb("6a0a10"), np.ones((h, w, 1)) * rgb("b02a24"), np.clip((streak - 0.35) * 2.4, 0, 1))
    x = np.arange(w)[None] * np.ones((h, 1))
    return a, (streak > 0.42) | ((x > 7) & (x < w - 8))


a, s = fall()
put("fall", a, s, light=a * 0.34)


def leaves(green, bloom, much, seed, w=32, h=32):
    r = np.random.default_rng(seed)
    a = np.ones((h, w, 1)) * rgb(green) * 0.5
    for i in range(260):
        x, y = r.integers(0, w), r.integers(0, h)
        c = rgb(green) * (0.6 + 0.7 * r.random())
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            a[(y + dy) % h, (x + dx) % w] = c * (1.15 - 0.3 * dy)
    for i in range(much):
        x, y = r.integers(0, w), r.integers(0, h)
        c = rgb(bloom) * (0.75 + 0.35 * r.random())
        for dx, dy, k in ((0, 0, 1.2), (1, 0, 1.0), (0, 1, 0.9), (1, 1, 0.7), (-1, 0, 0.9), (0, -1, 1.1)):
            a[(y + dy) % h, (x + dx) % w] = c * k
    return a


put("cypress", leaves("1c2b24", "000000", 0, 41))
put("bush", leaves("23322a", "80141a", 16, 42))
put("bloom", leaves("23322a", "86161c", 60, 43))
put("lawn", leaves("28332a", "a5161c", 3, 44))


def gold(seed=51):
    a = np.ones((32, 32, 1)) * GOLD * (0.85 + 0.25 * noise(32, 32, 3, seed))[..., None]
    return a + rng.normal(0, 3, (32, 32, 1))


put("gold", gold())


def baluster():
    y, x = np.mgrid[0:32, 0:32].astype(np.float32)
    dx = np.abs((x % 16) - 7.5)
    r = 2.2 + 2.6 * np.exp(-((y - 19) / 5.5) ** 2) + 1.6 * (np.abs(y - 6) < 1.5) + 2.6 * (y > 28)
    a = marble(32, 32, 61) * (1.05 - 0.30 * np.clip(((x % 16) - 5) / 8, 0, 1))[..., None]
    solid = (dx < r) | (y < 4) | (y > 29)
    a[3] *= 0.7
    return a, solid


a, s = baluster()
put("baluster", a, s)


def cornice():
    a = marble(32, 16, 71)
    a[0:2] *= 1.06
    a[3] = GOLD
    a[4] = GOLD_LOW
    a[6:10, :] *= 0.95
    y, x = np.mgrid[0:16, 0:32]
    a[(y >= 7) & (y < 11) & (x % 6 < 2)] *= 0.55
    a[11] *= 0.75
    return a


put("cornice", cornice())


def stripes(c):
    a = np.ones((16, 16, 1)) * rgb(c) * (0.94 + 0.1 * noise(16, 16, 2, 81))[..., None]
    return a


put("silk", stripes("cfc6b6"))
put("silkgold", stripes("4a3c28"))
put("silkblue", stripes("25262e"))
put("silkred", stripes("641418"))
put("rose", stripes("a81a20"))
put("skin", stripes("b98a68"))
put("ink", stripes("20202c"))

Image.fromarray(atlas).save(DIR + "town_atlas.png")
Image.fromarray(glow).save(DIR + "town_glow.png")
json.dump(book, open(DIR + "town_tiles.json", "w"))
print("tiles to row", pen[1] + pen[2])

# ---------------------------------------------------------------- the clouds
N = 1024
high = np.zeros((N, N), np.float32)
line = np.zeros((N, N), np.float32)
r = np.random.default_rng(5)
where = noise(N, N, 3, 91)
yy, xx = np.mgrid[-200:201, -200:201].astype(np.float32)
for size, count, rise in ((150, 26, 0.62), (84, 120, 0.60), (44, 520, 0.62), (25, 1500, 0.66), (13, 1500, 0.7)):
    spots = r.random((count, 2)) * N
    order = np.argsort([high[int(p[1]), int(p[0])] for p in spots])
    for px, py in spots[order]:
        x, y = int(px), int(py)
        base = high[y, x]
        if size < 150 and base < 20 or size == 150 and where[y, x] < 0.36:
            continue                              # small puffs only grow on big ones: between the heaps you look down into the blue
        s = size * (0.7 + 0.5 * r.random())
        n = int(s) + 1
        sub = slice(200 - n, 201 + n)
        d2 = (xx[sub, sub] ** 2 + yy[sub, sub] ** 2) / (s * s)
        cap = np.where(d2 < 1, base - s * 0.25 + np.sqrt(np.clip(1 - d2, 0, 1)) * s * rise, -1)
        iy = np.arange(y - n, y + n + 1) % N
        ix = np.arange(x - n, x + n + 1) % N
        at = np.ix_(iy, ix)
        wins = cap > high[at]
        high[at] = np.where(wins, cap, high[at])
        if size <= 44:                            # drawn like an engraving: rings that follow each puff
            d = np.sqrt(d2)
            ring = (np.abs(((d * s / 6.0) % 1.0) - 0.5) < 0.14) & (d > 0.45)
            line[at] = np.where(wins, np.maximum(ring * 0.55, (d > 0.93) * 1.0), line[at])
gx = np.roll(high, -1, 1) - np.roll(high, 1, 1)
gy = np.roll(high, -1, 0) - np.roll(high, 1, 0)
f = np.exp(-(np.fft.fftfreq(N)[:, None] ** 2 + np.fft.fftfreq(N)[None] ** 2) * 2 * (np.pi * 14) ** 2)
soft = np.real(np.fft.ifft2(np.fft.fft2(high) * f)).astype(np.float32)      # whole heaps have a light and a dark side too, not only their puffs
bx = np.roll(soft, -4, 1) - np.roll(soft, 4, 1)
by = np.roll(soft, -4, 0) - np.roll(soft, 4, 0)
gx, gy = np.clip(gx * 0.16 + bx * 0.085, -1, 1), np.clip(gy * 0.16 + by * 0.085, -1, 1)
out = np.stack([high / high.max(), gx * 0.5 + 0.5, gy * 0.5 + 0.5, 1 - line * 0.6], -1)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save("assets/art/town_clouds.png")
print("clouds", high.max(), (high < 20).mean())
