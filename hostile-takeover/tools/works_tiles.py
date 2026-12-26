"""Paints the fine pictures of the buildings out on the land: black iron cut with silver, pointed windows, slates, blood red and tarnished gold, like the heroes.
Every tile lies where assets/models/tiles.json says, but is drawn with 4 points for each texel, so the models need not be baked again for a new picture.
Writes assets/models/works.png (picture, alpha = holes), works_glow.png (half as fine: own light, alpha under 1 = company paint)
and works_cut.png (red, green = which way the surface leans, blue = how much it is polished metal). python3 tools/works_tiles.py [sheet.png], then an import run."""
import json, sys
import numpy as np
from PIL import Image

S = 4
DIR = "assets/models/"
BOOK = json.load(open(DIR + "tiles.json"))["tiles"]
HIGH = max(t[1] + t[3] for t in BOOK.values())
rgb = lambda h: np.array([(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)], np.float32)
INK, COAL, IRON, SILVER, BONE, BLOOD, GOLD, RUST = map(rgb, ("0b0b0e", "141418", "24252b", "b4b8c4", "b9aa8c", "5c0a10", "9a6e30", "56290f"))
FIRE, EMBER = rgb("ffb14a"), rgb("ff5a1c")
out = np.zeros((HIGH * S, 1024 * S, 4), np.float32)
lit = np.zeros((HIGH * S, 1024 * S, 4), np.float32)
lit[..., 3] = 1
cut = np.zeros((HIGH * S, 1024 * S, 3), np.float32)
cut[..., :2] = 0.5
done = set()


def noise(w, h, n, seed):
    """Smooth, repeats at the edges, 0..1. w, h in points, n waves across 64 texels"""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    o = np.zeros((h, w), np.float32)
    kx, ky = max(1, round(n * w / (64 * S))), max(1, round(n * h / (64 * S)))
    for _ in range(14):
        fx, fy = r.integers(-kx, kx + 1), r.integers(-ky, ky + 1)
        o += np.sin(6.2832 * (fx * x / w + fy * y / h) + r.random() * 6.283)
    return np.clip(o / 7.5 * 0.5 + 0.5, 0, 1)


class Tile:
    def __init__(s, name, color, metal=0.5, seed=None, grain=0.10, dirt=0.35):
        s.name = name
        s.w, s.h = BOOK[name][2:]
        s.seed = seed if seed is not None else sum(map(ord, name))
        W, H = s.w * S, s.h * S
        s.y, s.x = (np.mgrid[0:H, 0:W].astype(np.float32) + 0.5) / S
        s.c = np.ones((H, W, 1), np.float32) * color
        s.z = np.zeros((H, W), np.float32)            # height in texels
        s.m = np.full((H, W), metal, np.float32)
        s.a = np.ones((H, W), np.float32)
        s.g = np.zeros((H, W, 3), np.float32)
        s.p = np.zeros((H, W), np.float32)
        s.grain, s.dirt = grain, dirt

    def on(s, d):                                     # signed distance in texels -> how much of each point is inside
        return np.clip(0.5 - d * S, 0, 1)

    def fill(s, d, color=None, z=None, metal=None, glow=None, much=1.0, up=None, soft=0.0):
        """d: distance (under 0 = inside). up: raised by so much, with an edge `soft` texels wide"""
        k = s.on(d) * much
        if color is not None: s.c = s.c * (1 - k[..., None]) + color * k[..., None]
        if metal is not None: s.m = s.m * (1 - k) + metal * k
        if glow is not None: s.g = s.g * (1 - k[..., None]) + glow * k[..., None]
        if z is not None: s.z = s.z * (1 - k) + z * k
        if up is not None: s.z = s.z + up * np.clip(-d / max(soft, 0.25), 0, 1)
        return k

    def rect(s, x, y, w, h):
        qx, qy = np.abs(s.x - x - w / 2) - w / 2, np.abs(s.y - y - h / 2) - h / 2
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0)

    def disc(s, x, y, r):
        return np.hypot(s.x - x, s.y - y) - r

    def seg(s, x0, y0, x1, y1, r):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((s.x - x0) * dx + (s.y - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
        return np.hypot(s.x - x0 - dx * t, s.y - y0 - dy * t) - r

    def arch(s, x, y, w, h):
        """A pointed window: x, y its foot in the middle, h to the point"""
        spring = y - h + w * 0.95
        r = w * 1.05
        a = np.hypot(s.x - (x - w / 2 + r), s.y - spring) - r
        b = np.hypot(s.x - (x + w / 2 - r), s.y - spring) - r
        top = np.maximum(np.maximum(a, b), s.y - spring)
        low = np.maximum(np.abs(s.x - x) - w / 2, np.maximum(spring - s.y, s.y - y))
        return np.minimum(top, low)

    def rim(s, d, wide, color=SILVER, metal=1.0, up=0.5):
        """A moulding along an edge"""
        s.fill(np.abs(d) - wide / 2, color, metal=metal)
        s.z += up * np.sqrt(np.clip(1 - (d / (wide / 2)) ** 2, 0, 1))

    def scroll(s, x, y, r, way=1, turn=0.0, wide=0.42, color=SILVER, up=0.4, rounds=1.35):
        """A curl of filigree with a pearl at its heart"""
        dx, dy = (s.x - x) * way, s.y - y
        far = np.hypot(dx, dy)
        a = (np.arctan2(dy, dx) - turn) / 6.2832 % 1.0
        d = np.full_like(far, 99.0)
        for n in range(3):
            t = a + n
            rr = r * (1 - t / rounds)
            d = np.where(t < rounds * 0.95, np.minimum(d, np.abs(far - rr)), d)
        s.rim(d, wide * 1.6, color, up=up)
        s.pearl(x, y, r * 0.17, color)

    def pearl(s, x, y, r, color=BONE, metal=0.6):
        d = np.hypot(s.x - x, s.y - y) / r
        s.fill((d - 1) * r, color * 1.1, metal=metal)
        s.z += r * 0.8 * np.sqrt(np.clip(1 - d * d, 0, 1))

    def rivets(s, xs, ys, r=0.55, color=SILVER):
        for x in xs:
            for y in ys: s.pearl(x, y, r, color, 1.0)

    def engrave(s, n=5, much=0.5, color=SILVER, wide=0.10, seed=0, where=None):
        """Fine winding lines cut in and filled with silver, as on the heroes' coats"""
        f = noise(s.w * S, s.h * S, n, s.seed + 40 + seed)
        g = noise(s.w * S, s.h * S, max(2, n - 2), s.seed + 60 + seed)
        v = np.sin(f * 26.0 + g * 9.0)
        slope = np.hypot(*np.gradient(v)) + 1e-4
        k = np.clip(1 - np.abs(v) / slope / (S * wide * 2.4), 0, 1) * np.clip((g - 0.36) * 9, 0, 1)
        if where is not None: k = k * where
        s.c = s.c * (1 - (k * much)[..., None]) + color * (k * much)[..., None]
        s.m = np.maximum(s.m, k * much)
        s.z -= k * 0.22

    def window(s, x, y, w, h, hot=1.0, tint=FIRE, frame=SILVER, sill=True):
        """Pointed, leaded, with a light behind it"""
        d = s.arch(x, y, w, h)
        s.fill(d - 1.1, INK, z=-0.4, metal=0.4)
        k = s.on(d)
        up = np.clip((y - s.y) / h, 0, 1)
        n = noise(s.w * S, s.h * S, 9, s.seed + int(x * 7))
        pane = np.floor((s.x - x) / (w * 0.25) + 99.5) * 3.1 + np.floor((s.y + (s.x - x) * 0.55) / (w * 0.42)) * 7.7 + np.floor((s.y - (s.x - x) * 0.55) / (w * 0.42)) * 5.3
        pick = np.abs(np.sin(pane * 12.9898) * 43758.5453) % 1.0
        warm = tint * (0.30 + 0.55 * np.exp(-((up - 0.32) / 0.34) ** 2) + 0.2 * n)[..., None]
        warm = np.where((pick > 0.80)[..., None], rgb("a8101a") * 0.95, warm * (0.72 + 0.45 * pick)[..., None])
        warm = np.where((pick < 0.10)[..., None], BONE * 0.95, warm)
        s.c = s.c * (1 - k[..., None]) + warm * 0.8 * k[..., None]
        s.g = s.g * (1 - k[..., None]) + warm * hot * k[..., None]
        s.m *= 1 - k
        q = w * 0.42
        for sign in (1, -1):                          # leads
            t = ((s.y + sign * (s.x - x) * 0.55) / q) % 1.0
            e = np.minimum(t, 1 - t) * q * 0.88
            s.fill(np.maximum(e - 0.13, d), INK * 0.5, glow=np.zeros(3), metal=0.3)
        if w > 5:
            s.fill(np.maximum(np.abs(s.x - x) - 0.26, d), IRON, glow=np.zeros(3), metal=0.8)
            c = s.disc(x, y - h + w * 0.72, w * 0.17)
            s.fill(np.abs(c) - 0.22, IRON * 1.4, glow=np.zeros(3), metal=0.8)
        s.rim(d - 0.35, 0.75, frame, up=0.6)
        if sill: s.block(x - w / 2 - 1, y, w + 2, 1.1, SILVER * 0.7, 0.8)

    def block(s, x, y, w, h, color, up=0.6, metal=0.8, soft=0.45):
        s.fill(s.rect(x, y, w, h), color, metal=metal)
        s.z += up * np.clip(-s.rect(x, y, w, h) / soft, 0, 1)

    def hole(s, d):
        s.a *= 1 - s.on(d)

    def only(s, d):                                   # nothing but this is left
        s.a = np.maximum(s.a * 0, s.on(d))

    def worn(s, much=0.35, color=RUST):
        W, H = s.w * S, s.h * S
        k = np.clip((noise(W, H, 6, s.seed + 5) * 0.6 + noise(W, H, 17, s.seed + 6) * 0.5 - (1.0 - much)) * 7, 0, 1)
        s.c = s.c * (1 - 0.8 * k[..., None]) + color * (0.55 + 0.6 * noise(W, H, 31, s.seed + 8))[..., None] * 0.8 * k[..., None]
        s.m *= 1 - 0.8 * k
        s.z -= 0.12 * k

    def save(s, wrap=True):
        W, H = s.w * S, s.h * S
        r = np.random.default_rng(s.seed)
        k = 1 + (r.random((H, W)) - 0.5) * s.grain + (noise(W, H, 4, s.seed + 1) - 0.5) * s.dirt
        glowing = s.g.max(-1) > 0.05
        c = s.c * np.where(glowing, 1, k)[..., None]
        z = s.z + (noise(W, H, 23, s.seed + 2) - 0.5) * 0.10
        gx = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * S / 2
        gy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * S / 2
        if not wrap: gx[:, 0] = gx[:, -1] = 0; gy[0] = gy[-1] = 0
        low = np.clip(-(np.roll(z, 2, 0) + np.roll(z, -2, 0) + np.roll(z, 2, 1) + np.roll(z, -2, 1) - 4 * z) * 0.5, -0.55, 0.5)
        c = c * (1 + low)[..., None]                  # dark in the corners, pale on the edges
        x, y = BOOK[s.name][:2]
        at = (slice(y * S, y * S + H), slice(x * S, x * S + W))
        out[at] = np.dstack([np.clip(c, 0, 1), s.a])
        lit[at] = np.dstack([np.clip(s.g, 0, 1), 1 - np.clip(s.p, 0, 1)])
        cut[at] = np.dstack([np.clip(0.5 - gx * 0.28, 0, 1), np.clip(0.5 - gy * 0.28, 0, 1), np.clip(s.m, 0, 1)])
        done.add(s.name)


def ribs(name, panel, line=SILVER, gild=0.45, rust=0.28):
    """Walls: pillars every half metre with blind pointed arches between them, a carved band at the top of every two metres"""
    t = Tile(name, panel, 0.55)
    t.engrave(6, gild, line)
    for x in (8, 24, 40, 56):
        d = t.arch(x, 60, 11, 46)
        t.fill(d, panel * 0.62, metal=0.7, much=0.9)
        t.rim(d, 0.8, line * 0.8, up=0.5)
        t.rim(t.arch(x, 59, 7.5, 40), 0.35, line * 0.5, up=0.25)
        t.scroll(x - 2.0, 20.5 + 9, 1.6, 1, 0.6, 0.22, line)
        t.scroll(x + 2.0, 20.5 + 9, 1.6, -1, 0.6, 0.22, line)
        t.fill(t.disc(x, 34.5, 0.8), rgb("8a0d16"), metal=0.9, up=0.6, soft=0.8)
    for x in (0, 16, 32, 48, 64):
        d = np.abs(t.x - x) - 1.5
        t.fill(d, panel * 1.35 + 0.01, metal=0.9)
        t.z += 1.3 * np.sqrt(np.clip(1 - ((t.x - x) / 1.6) ** 2, 0, 1))
        t.fill(np.abs(t.x - x + 0.55) - 0.16, line, metal=1.0, much=0.7)
    t.block(0, 0, 64, 2.0, panel * 1.6 + 0.02, 1.0)
    t.block(0, 7.6, 64, 1.2, line * 0.55, 0.8)
    for i in range(16): t.scroll(2 + i * 4, 4.9, 1.7, 1 if i % 2 else -1, 0, 0.24, line)
    t.block(0, 61, 64, 3, panel * 1.4 + 0.015, 0.9)
    t.worn(rust)
    t.save()


ribs("rib", rgb("1b1c22"))
ribs("ribdark", rgb("0e0e12"), SILVER * 0.8)
ribs("ribblue", rgb("16181f"), rgb("a4acbc"))
ribs("ribred", rgb("3a070c"), GOLD * 1.15)
ribs("ribgrey", rgb("5d574e"), BONE * 1.1, 0.25, 0.2)


def slates(name, color, edge=SILVER, w=8, rows=8):
    t = Tile(name, color * 0.5, 0.35)
    r = np.random.default_rng(5)
    step = t.h / rows
    for j in range(rows + 1, -2, -1):
        for i in range(-1, t.w // w + 1):
            x = i * w + (w / 2 if j % 2 else 0) + w / 2
            y = (j + 1) * step + 1.2
            d = np.maximum(np.abs(t.x - x) - w / 2 + 0.18, np.maximum((np.abs(t.x - x) * 0.72 + (t.y - y)), y - step * 2.2 - t.y))
            k = 0.72 + 0.6 * np.random.default_rng((j % rows) * 31 + (i % (t.w // w)) * 7).random()
            t.fill(d, color * k, z=0.0, metal=0.45)
            t.z += 0.9 * np.clip(-d / 0.5, 0, 1) * t.on(d) * np.clip(1 - (y - t.y) / (step * 2.2), 0.2, 1)
            t.fill(np.maximum(np.abs(d + 0.35) - 0.17, y - step * 0.9 - t.y), edge, metal=1.0, much=0.65)
    t.worn(0.22)
    t.save()


slates("roofrib", rgb("23242b"))
slates("plateroof", rgb("1e1f26"), w=8, rows=8)


def stones(name, color, w, h, line=0.0, seed=1, metal=0.15, studs=False):
    t = Tile(name, color * 0.35, 0.1, seed)
    r = np.random.default_rng(seed)
    for j in range(t.h // h):
        off = w / 2 if j % 2 else 0
        tone = [0.75 + 0.5 * r.random() for _ in range(t.w // w)]
        for i in range(-1, t.w // w + 1):
            d = t.rect(i * w + off + 0.45, j * h + 0.45, w - 0.9, h - 0.9) - 0.25 + (noise(t.w * S, t.h * S, 21, seed + 3) - 0.5) * 0.9
            t.fill(d, color * tone[i % (t.w // w)], metal=metal, up=1.0, soft=0.9)
            if studs: t.rivets([i * w + off + 2.2, i * w + off + w - 2.2], [j * h + 2.2, j * h + h - 2.2], 0.6)
    if line: t.engrave(7, line)
    f = noise(t.w * S, t.h * S, 5, seed + 70)         # cracks
    crack = np.clip(1 - np.abs(f - 0.5) * 60, 0, 1) * (noise(t.w * S, t.h * S, 3, seed + 71) > 0.6)
    t.c *= (1 - 0.7 * crack)[..., None]
    t.z -= crack * 0.5
    t.worn(0.2)
    t.save()


stones("plate", rgb("24242a"), 32, 16, 0.25, 11, 0.6, True)
stones("platefine", rgb("2a2b32"), 16, 16, 0.4, 13, 0.8, True)
stones("concrete", rgb("3b3a3e"), 32, 16, 0, 14)
stones("bunker", rgb("35343a"), 32, 32, 0.12, 15, 0.25)
stones("slab", rgb("222126"), 32, 32, 0, 16)
stones("floor", rgb("3c2a1b"), 16, 32, 0, 17, 0.1)


def plain(name, color, metal, line=0.0, rust=0.2, n=7, tint=SILVER):
    t = Tile(name, color, metal)
    if line: t.engrave(n, line, tint)
    t.worn(rust)
    t.save()


plain("dark", INK * 0.7, 0.2)
plain("steelflat", rgb("7f828c"), 1.0, 0.3, 0.1, tint=INK)
plain("red", BLOOD * 1.3, 0.6, 0.4, tint=GOLD)
for name, c, l in (("beam", rgb("26272e"), SILVER), ("beamrust", GOLD * 0.8, rgb("e2b566")), ("orange", GOLD * 1.1, rgb("e2b566"))):
    t = Tile(name, c, 0.9)
    t.engrave(9, 0.45, l)
    for y in (0, 16, 32): t.rim(t.y - y, 1.4, l * 0.7, up=0.7)
    t.rivets([4, 28], [8, 24], 0.8, l)
    t.worn(0.25)
    t.save()
t = Tile("wood", rgb("33241a"), 0.05)
for i in range(4):
    grainy = np.sin((t.y + noise(128, 128, 5, 9 + i) * 5) * 5.0 + i) * 0.5 + 0.5
    k = t.on(t.rect(0, i * 8 + 0.4, 32, 7.2))
    t.c = t.c * (1 - 0.35 * (grainy * k)[..., None])
    t.z += 0.7 * np.clip(-t.rect(-4, i * 8 + 0.3, 40, 7.4) / 0.5, 0, 1) - grainy * 0.12
    t.rivets([3, 29], [i * 8 + 4], 0.6, IRON * 1.6)
t.save()


def round_(name, color, metal=1.0, bands=0, line=0.35, rust=0.15, tint=SILVER, heat=False):
    """Round things: u runs across the side you see. What chrome mirrors, painted once: sky, a black horizon, a pale ground, and the moon as a hard streak"""
    t = Tile(name, color, metal * 0.35, dirt=0.2)
    u = t.x / t.w
    if line: t.engrave(8, line, tint, seed=3)
    s = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    k = 0.18 + 0.75 * s(0.05, 0.16, u) * (1 - s(0.40, 0.50, u)) + 0.45 * s(0.72, 0.84, u) * (1 - s(0.92, 0.99, u))
    k += metal * 2.0 * s(0.215, 0.235, u) * (1 - s(0.285, 0.31, u))
    for y in (range(0, t.h + 1, bands) if bands else []):
        t.rim(t.y - y, 2.4, tint * 0.8, up=0.0)
        t.rim(t.y - y - 2.0, 0.5, tint * 0.5, up=0.0)
        t.rivets([t.w * q for q in (0.16, 0.38, 0.60, 0.80)], [y], 0.75, tint)
    t.c = t.c * k[..., None] + (metal * 0.10 * s(0.215, 0.235, u) * (1 - s(0.285, 0.31, u)))[..., None]
    if heat:
        q = np.clip(1 - t.y / 26, 0, 1)
        t.c = t.c * (1 - 0.6 * q[..., None]) + EMBER * (q * k * 0.8)[..., None]
        t.g = EMBER * (q ** 2 * (0.3 + 0.7 * noise(t.w * S, t.h * S, 9, 4)) * 0.8)[..., None]
    t.worn(rust)
    t.save()


round_("tank", rgb("6d7078"))
round_("tankband", rgb("54565e"), bands=16)
round_("stack", rgb("34353d"), bands=32)
round_("stacktop", rgb("34353d"), bands=32, heat=True)
round_("pipe", rgb("4a4c55"), bands=16, line=0)
round_("piperust", GOLD * 0.9, bands=16, line=0, tint=rgb("d8a858"))
round_("barrel", rgb("40424a"), bands=8, line=0)
round_("ceramic", BONE, 0.3, bands=4, line=0, tint=BONE)


# ---- wrought iron, with holes
def iron(name, color, gold=GOLD):
    t = Tile(name, color, 0.9)
    d = np.minimum(np.abs(t.y - 5.2) - 0.45, np.abs(t.y - 14.6) - 0.8)
    for x in range(0, 33, 4):
        d = np.minimum(d, np.maximum(np.abs(t.x - x) - 0.38, 3.2 - t.y))
        d = np.minimum(d, np.maximum(np.abs(t.x - x) - np.clip((t.y - 0.1) * 0.55, 0, 1.0) , t.y - 3.0))      # spear heads
    keep = d.copy()
    for x in range(2, 33, 4):
        for way, y in ((1, 8.1), (-1, 11.6)):
            far = np.hypot(t.x - x, t.y - y)
            a = (np.arctan2((t.y - y), (t.x - x) * way) / 6.2832) % 1.0
            keep = np.minimum(keep, np.minimum(np.abs(far - 1.5 * (1 - a * 0.7)), np.abs(far - 1.5 * (1 - (a + 1) * 0.7)) + (a > 0.3) * 9) - 0.22)
    t.only(keep)
    t.z += np.clip(-keep / 0.4, 0, 1)
    t.fill(np.maximum(t.y - 3.0, d), SILVER, metal=1.0)
    for x in range(0, 33, 4): t.pearl(x, 3.6, 0.62, gold, 1.0)
    t.save()


iron("rail", GOLD * 0.75, SILVER)
iron("raildark", IRON * 1.3)
for name, c in (("truss", IRON * 1.2), ("trussrust", GOLD * 0.7)):
    t = Tile(name, c, 0.9)
    d = np.minimum(np.minimum(np.abs(t.x - 1.2), np.abs(t.x - 30.8)) - 1.2, np.abs(t.y - 1.2) - 1.2)
    d = np.minimum(d, np.minimum(t.seg(1, 1, 31, 31, 0.75), t.seg(31, 1, 1, 31, 0.75)))
    d = np.minimum(d, np.abs(t.disc(16, 16, 6.2)) - 0.75)
    for a in range(4): d = np.minimum(d, np.abs(t.disc(16 + 3 * np.cos(a * 1.5708), 16 + 3 * np.sin(a * 1.5708), 2.6)) - 0.35)
    t.only(d)
    t.z += np.clip(-d / 0.7, 0, 1)
    t.fill(np.abs(d + 0.45) - 0.14, SILVER, metal=1, much=0.6)
    t.rivets([1.2, 30.8], [1.2, 9, 23], 0.8)
    t.save()
t = Tile("ladder", IRON * 1.4, 0.9)
d = np.minimum(np.abs(t.x - 2), np.abs(t.x - 14)) - 0.7
for y in (2.5, 7.8, 13.1): d = np.minimum(d, np.maximum(np.abs(t.y - y) - 0.6, np.abs(t.x - 8) - 6))
t.only(d); t.z += np.clip(-d / 0.6, 0, 1); t.fill(np.abs(d + 0.4) - 0.13, SILVER, metal=1, much=0.7); t.save()
t = Tile("grate", IRON, 0.9)
for q in (t.x, t.y): t.rim((q % 4) - 2, 1.3, IRON * 1.5, up=0.8)
k = np.maximum(np.abs((t.x % 4) - 2), np.abs((t.y % 4) - 2))
t.fill(0.65 - np.minimum(np.abs((t.x % 4) - 2), np.abs((t.y % 4) - 2)), INK * 0.4, metal=0.1)
t.rivets(range(2, 32, 8), range(2, 32, 8), 0.8); t.save()
t = Tile("fan", IRON, 0.9)
x, y = t.x - 16, t.y - 16
r, a = np.hypot(x, y), np.arctan2(y, x)
b = ((a + r * 0.06) % (2 * np.pi / 7)) / (2 * np.pi / 7)
d = np.maximum(np.maximum((np.abs(b - 0.4) - 0.30) * r * 0.9, r - 15.2), 3 - r)
t.only(np.minimum(np.minimum(d, r - 4.5), np.abs(r - 15) - 0.6))
t.c = (IRON * 0.8 + SILVER * 0.5 * np.clip(1 - b * 1.6, 0, 1)[..., None]).astype(np.float32); t.z += b * 2
t.fill(r - 4.2, GOLD, metal=1, up=1, soft=2); t.pearl(16, 16, 1.6, SILVER, 1); t.save()
for name in ("vent", "grille"):
    t = Tile(name, IRON, 0.8)
    t.fill(t.rect(1.6, 1.6, t.w - 3.2, t.h - 3.2), INK * 0.3, metal=0.1, z=-1)
    for j in range(2, t.h - 1, 3): t.block(1.6, j + 0.3, t.w - 3.2, 1.5, IRON * 1.7, 1.0, soft=0.9)
    t.rim(t.rect(1.1, 1.1, t.w - 2.2, t.h - 2.2), 1.0); t.rivets([1.1, t.w - 1.1], [1.1, t.h - 1.1], 0.8, GOLD); t.save()
for name, c1, c2 in (("hazard", INK, GOLD * 1.1), ("barrier", BONE, BLOOD * 1.3)):
    t = Tile(name, c1, 0.4)
    k = ((t.x + t.y) % 16)
    t.fill(np.abs(k - 8) - 4, c2, metal=0.7, up=0.3, soft=0.4); t.engrave(8, 0.25, INK); t.worn(0.4); t.save()


# ---- light
for name, c, g in (("tealbar", "e6f3ff", "b8d8ff"), ("amber", "ffd27a", "ff9420"), ("white", "f2f8ff", "d6e8ff"), ("redlamp", "ff5a4a", "ff3020"), ("blue", "6fc4ff", "3a9cff"), ("violet", "ffe6b0", "ffc060")):
    t = Tile(name, rgb(c), 0, grain=0, dirt=0)
    t.g[:] = rgb(g)
    for q in (t.x, t.y): t.fill(np.minimum(q % 8, 8 - q % 8) - 0.4, INK, glow=rgb(g) * 0.12)
    t.save()
t = Tile("neon", rgb("ffffff"), 0, grain=0, dirt=0); t.g[:] = 0.6; t.p[:] = 1; t.save()
t = Tile("glass", rgb("4a5058"), 0.9)
d = np.minimum(np.minimum(t.x % 16, 16 - t.x % 16), np.minimum(t.y % 16, 16 - t.y % 16)) - 0.7
w = np.abs(((t.x + t.y) % 32) - 9) - 1.2
t.a = np.maximum(np.maximum(t.on(d), t.on(w) * 0.9), (((np.floor(t.x * 2) + np.floor(t.y * 2) * 3) % 5) == 0) * 1.0)
t.fill(w, BONE, glow=rgb("a89060") * 0.5); t.fill(d, IRON, glow=np.zeros(3), metal=0.9, up=1, soft=0.6); t.save()
t = Tile("plants", rgb("0a120c"), 0.0)
r = np.random.default_rng(8)
for i in range(330):
    x, y, a, l = r.random() * 64, r.random() * 32, r.random() * 6.28, 1.6 + r.random() * 2.2
    c = [rgb("1d4a26"), rgb("2c6a30"), rgb("163a22"), rgb("4d8a3a"), rgb("7a1018")][r.choice(5, p=[.33, .24, .25, .10, .08])]
    x0, x1, y0, y1 = [int(v) for v in (max(0, (x - 5) * S), min(64 * S, (x + 5) * S), max(0, (y - 5) * S), min(32 * S, (y + 5) * S))]
    X, Y = t.x[y0:y1, x0:x1] - x, t.y[y0:y1, x0:x1] - y
    u, v = X * np.cos(a) + Y * np.sin(a), -X * np.sin(a) + Y * np.cos(a)
    k = np.clip((l * 0.42 * (1 - (u / l) ** 2) - np.abs(v)) * S * 0.7, 0, 1)
    shade = np.where(v > 0, 1.25, 0.7) * (1 - 0.5 * np.clip(1 - np.abs(v) * 5, 0, 1))
    t.c[y0:y1, x0:x1] = t.c[y0:y1, x0:x1] * (1 - k[..., None]) + c * (k * shade)[..., None] + 0
    t.z[y0:y1, x0:x1] = t.z[y0:y1, x0:x1] * (1 - k) + k * (0.6 + r.random())
t.g = t.c * 0.35; t.save()
t = Tile("crystal", rgb("8fa8c0"), 0.6)
f = np.floor((t.x + np.floor(t.y / 21.4) * 5) / 5.33); k = np.abs(np.sin(f * 7.3 + np.floor(t.y / 21.4) * 3.1))
t.c = (rgb("1e2836") + (rgb("b8d0e4") - rgb("1e2836")) * k[..., None]).astype(np.float32); t.fill(np.minimum((t.x + np.floor(t.y / 21.4) * 5) % 5.33, 9) - 0.35, rgb("f2f8ff")); t.engrave(6, 0.4); t.g = t.c * 0.55; t.save()
t = Tile("field", rgb("2f7dff"), 0)
x, y = t.x, t.y
row = np.floor(y / 9.237); hx = (x + (row % 2) * 5.333) % 10.667 - 5.333; hy = y % 9.237 - 4.6
d = np.minimum(np.abs(np.maximum(np.abs(hx), np.abs(hx) * 0.5 + np.abs(hy) * 0.866) - 5.0) - 0.14, np.abs(y - 63) - 1)
t.only(np.minimum(d, (3.4 - np.abs(np.abs(x - 32) - 34)) * 0.2)); t.a *= ((np.floor(x * 2) + np.floor(y * 2)) % 2 == 0) | (d < 0.1); t.g[:] = rgb("1a62f0") * 0.8; t.save()
t = Tile("arc", rgb("dcecff"), 0)
r = np.random.default_rng(3); d = t.x * 0 + 99; last = (0, 8)
for i in range(1, 17):
    p = (i * 2, 8 if i == 16 else float(np.clip(last[1] + r.uniform(-3.5, 3.5), 2, 14))); d = np.minimum(d, t.seg(*last, *p, 0.35)); last = p
t.only(d - 0.5); t.fill(d, rgb("ffffff")); t.g = t.c * np.array([.8, .92, 1]); t.save()
t = Tile("flame", rgb("ff7a14"), 0, grain=0, dirt=0)
v = t.y / 64
half = 12 * np.sin(np.minimum(1, v * 1.12) * np.pi * 0.72) * (0.5 + 0.5 * v) * (0.8 + 0.35 * noise(32 * S, 64 * S, 9, 5))
q = np.abs(t.x - 16 - 3.2 * np.sin(t.y * 0.2) * (1 - v)) / np.maximum(half, 0.01)
t.a = np.clip((1 - q) * half * S, 0, 1)
t.c = np.where((q < 0.32 * v)[..., None], rgb("fff3c0"), np.where((q < 0.66)[..., None], rgb("ffb53a"), rgb("e8480c"))).astype(np.float32); t.g = t.c.copy(); t.save(False)

# ---- company paint
t = Tile("chevron", rgb("e0e0e6"), 0.8)
u = np.abs(t.x - 16); d = t.x * 0 + 99
for top in (1.0, 14.0):
    v = t.y - (top + 13.6 - u * 1.12); d = np.minimum(d, np.maximum(np.maximum(-v, v - 7.4), np.maximum(1.4 - u, u - 13.6)))
t.only(d); t.p = t.on(d); t.z += np.clip(-d, 0, 1); t.c *= (0.7 + 0.45 * np.clip(-d / 1.2, 0, 1))[..., None]; t.fill(np.abs(d + 1.5) - 0.18, rgb("50505a")); t.save()
t = Tile("paint", rgb("c0c0c8"), 0.7); k = noise(128, 128, 9, 5) > 0.24
t.engrave(8, 0.5, INK); t.p = k * 1.0; t.c = np.where(k[..., None], t.c, IRON).astype(np.float32); t.save()

# ---- machines
t = Tile("tread", INK, 0.7)
for i in range(4): t.block(i * 8 + 1, -2, 5.4, 36, IRON * 1.4, 1.6, soft=1.0); t.rivets([i * 8 + 3.7], (6, 16, 26), 1.0); t.fill(t.arch(i * 8 + 3.7, 36, 3, 8), INK)
t.worn(0.4); t.save()
t = Tile("belt", rgb("15161c"), 0.5)
for i in range(4): t.rim(t.x - i * 8 - 1, 1.2, SILVER * 0.8, up=0.8)
t.engrave(8, 0.4); t.block(-2, 0, 36, 3, GOLD, 1); t.block(-2, 29, 36, 3, GOLD * 0.7, 1); t.save()
t = Tile("beltside", IRON, 0.8)
t.engrave(7, 0.3); t.rim(t.y - 1, 1.4, GOLD); t.rim(t.y - 15, 1.4, GOLD * 0.7)
for i in range(8): t.disc_ = t.disc(4 + i * 8, 8, 3.2); t.fill(t.disc_, IRON * 1.6, metal=1, up=0.8, soft=1.5); t.rim(t.disc_, 0.6); t.pearl(4 + i * 8, 8, 0.9, GOLD, 1)
t.save()
t = Tile("screw", rgb("8a9098"), 1.0)
k = ((t.y + t.x * 0.35) % 12) / 12; u = t.x / 32
t.c = (SILVER * (np.where(k < 0.14, 1.4, np.where(k < 0.5, 0.75, np.where(k < 0.78, 0.35, 0.08))) * (0.3 + 0.9 * np.exp(-((u - 0.33) / 0.24) ** 2)))[..., None]).astype(np.float32); t.engrave(9, 0.4, INK); t.g = t.c * 0.35; t.z += np.sin(k * 6.28) * 1.5; t.save()
t = Tile("wheel", INK, 0.6); r = t.disc(16, 16, 0)
t.only(r - 15.4); a = np.arctan2(t.y - 16, t.x - 16)
t.fill(np.abs(r - 13.2) - 1.7, INK * 1.5); t.z += np.where(r > 11, np.sin(a * 22) * 0.6, 0)
t.rim(r - 11, 1.2); t.fill(r - 10.4, IRON, metal=0.9)
for i in range(8): t.fill(np.maximum(t.seg(16, 16, 16 + 9.4 * np.cos(i * 0.785), 16 + 9.4 * np.sin(i * 0.785), 0.7), 3 - r), SILVER * 0.8, metal=1, up=1, soft=0.6)
for i in range(8): t.fill(t.disc(16 + 7.4 * np.cos(i * 0.785 + 0.39), 16 + 7.4 * np.sin(i * 0.785 + 0.39), 1.7), INK * 0.4, metal=0)
t.pearl(16, 16, 3.4, GOLD, 1); t.save()


# ---- windows, doors and fronts
def wall(name, color=rgb("17171c"), **k):
    t = Tile(name, color, 0.55, **k)
    t.engrave(6, 0.4)
    return t


def front(name, xs, w, rows, tint=FIRE, hot=1.0, color=rgb("17171c")):
    """rows: [foot, height] of each row of windows, from the top"""
    t = wall(name, color)
    for y, h in rows:
        for x in xs: t.window(x, y, w, h, hot, tint)
    for x in [0, t.w] + [(a + b) / 2 for a, b in zip(xs, xs[1:])]:
        t.fill(np.abs(t.x - x) - 0.8, IRON * 1.2, metal=0.9); t.z += 1.2 * np.sqrt(np.clip(1 - ((t.x - x) / 0.9) ** 2, 0, 1)); t.fill(np.abs(t.x - x + 0.3) - 0.12, SILVER, metal=1, much=0.7)
    t.rim(t.y - 0.7, 1.4, SILVER * 0.7, up=0.8); t.rim(t.y - t.h + 0.6, 1.2, SILVER * 0.5, up=0.8)
    t.save(False)


COLD = rgb("c8dcf0")
front("officewin", [6 + i * 12 for i in range(8)], 8.4, [[29, 26]])
front("officeside", [6 + i * 12 for i in range(4)], 8.4, [[29, 26]])
front("cabwin", [8, 24], 11, [[29, 26]])
front("winwarm", [8, 24], 11, [[29, 26]])
front("bluewin", [8, 24], 11, [[29, 26]], COLD, 0.7)
front("blueshed", [8, 24, 40], 10, [[44, 38]], COLD, 0.6)
front("winstall", [8, 24], 9, [[30 + i * 32, 25] for i in range(5)])
front("wincone", [8, 24], 9, [[37, 32], [77, 32]])
front("winlow", [8, 24], 9, [[37, 32], [77, 32]])
for name in ("roofwin", "skylight"):                  # stained glass laid in a roof
    t = wall(name)
    n = 3 if t.w > t.h else 2
    for i in range(n):
        x, y = (16 + 32 * i, 24) if n == 3 else (16, 16 + 32 * i)
        d = t.disc(x, y, 13.5); a = (np.arctan2(t.y - y, t.x - x) / 6.2832 * 12) % 1.0; r = d + 13.5
        petal = np.floor(np.arctan2(t.y - y, t.x - x) / 6.2832 * 12) % 3
        c = np.where((petal == 0)[..., None], rgb("a8101a"), np.where((petal == 1)[..., None], FIRE * 0.75, BONE * 0.8))
        c = np.where((r < 5)[..., None], FIRE, c); c = np.where((np.abs(r - 9) < 1.4)[..., None], rgb("70060e"), c)
        k = t.on(d)[..., None]; t.c = t.c * (1 - k) + c * 0.8 * k; t.g = t.g * (1 - k) + c * 0.75 * k; t.m *= 1 - k[..., 0]
        lead = np.minimum(np.minimum(a, 1 - a) * r * 0.52, np.minimum(np.abs(r - 5), np.minimum(np.abs(r - 7.6), np.abs(r - 10.4)))) - 0.24
        t.fill(np.maximum(lead, d), INK * 0.5, glow=np.zeros(3), metal=0.4); t.rim(d - 0.6, 1.5, SILVER, up=1); t.pearl(x, y, 1.2, GOLD, 1)
    t.save(False)


def door(name, hot=1.0, lamp=True, color=rgb("2a1c14"), wide=0.72):
    t = wall(name)
    w, h, x = t.w * wide, t.h * 0.88, t.w / 2
    d = t.arch(x, t.h - 1, w, h)
    for g in (3.0, 1.7): t.rim(d - g, 0.9, SILVER * (0.8 if g > 2 else 0.6), up=0.7)
    t.fill(d, color, z=-0.6, metal=0.1)
    plank = np.minimum((t.x - x) % 3.2, 3.2 - (t.x - x) % 3.2) - 0.16
    t.fill(np.maximum(plank, d), INK * 0.5)
    t.c *= (1 - 0.25 * t.on(d) * (np.sin(t.y * 3 + noise(t.w * S, t.h * S, 6, 3) * 9) > 0.4))[..., None]
    t.fill(np.maximum(np.abs(t.x - x) - 0.35, d), INK * 0.3)
    for k in (0.24, 0.62):                            # iron straps that end in curls
        y = t.h - 1 - h * k
        t.fill(np.maximum(np.abs(t.y - y) - 0.8, d), IRON * 1.7, metal=1, up=0.8, soft=0.5)
        for side in (-1, 1): t.scroll(x + side * w * 0.17, y - 2.2, 1.7, side, 0, 0.32); t.scroll(x + side * w * 0.17, y + 2.2, 1.7, -side, 3.1, 0.32)
        t.rivets([x + (i - 2.5) * w / 6 for i in range(6)], [y], 0.5)
    for side in (-1, 1): r = t.disc(x + side * 2.2, t.h - 1 - h * 0.42, 1.3); t.rim(r, 0.55, GOLD * 1.3)
    e = t.arch(x, t.h - 1 - h * 0.70, w * 0.42, h * 0.20)
    t.fill(e, FIRE, glow=FIRE * hot); t.rim(e, 0.5)
    if lamp:
        for px in (x - w / 2 - 3.4, x + w / 2 + 3.4):
            if 1.5 < px < t.w - 1.5: t.fill(t.rect(px - 1, t.h * 0.42, 2, 3.2), FIRE, glow=FIRE * hot); t.rim(t.rect(px - 1, t.h * 0.42, 2, 3.2), 0.5, INK * 2); t.fill(np.maximum(np.abs(t.x - px) - (t.y - t.h * 0.42 + 3), t.y - t.h * 0.42), IRON * 1.8, metal=1)
    t.save(False)


for n in ("gate", "refgate", "gengate", "contdoor", "contlamp", "entrance", "doorwarm", "doorside"): door(n)
door("hazbox", 0.8, False, BLOOD * 0.8)


def screen(name, seed):
    """Prices on black glass in a gilt frame"""
    t = Tile(name, INK, 0.3, seed)
    r = np.random.default_rng(seed)
    y = t.h * 0.7
    n = t.w // 3
    for i in range(n):
        y2 = float(np.clip(y + r.uniform(-0.16, 0.10) * t.h, 5, t.h - 6)); up = y2 < y
        c = BONE if up else rgb("c01822")
        t.fill(t.rect(2.4 + i * (t.w - 4.8) / n, min(y, y2), (t.w - 4.8) / n - 0.7, abs(y2 - y) + 0.6), c, glow=c * 0.8)
        t.fill(t.rect(2.4 + (i + 0.4) * (t.w - 4.8) / n, min(y, y2) - 2, 0.3, abs(y2 - y) + 4), c, glow=c * 0.6); y = y2
    for q in range(6, t.h - 2, 6): t.fill(np.maximum(np.abs(t.y - q) - 0.1, np.abs(t.x - t.w / 2) - t.w / 2 + 3), GOLD, glow=GOLD * 0.3, much=0.5)
    t.rim(t.rect(1.2, 1.2, t.w - 2.4, t.h - 2.4), 1.6, GOLD * 1.1, up=1); t.rivets([1.2, t.w - 1.2], [1.2, t.h - 1.2], 1.0, SILVER); t.save(False)


for i, n in enumerate(("screen1", "screen2", "ticker")): screen(n, 20 + i)
t = wall("controls"); t.fill(t.rect(4, 5, 24, 12), INK, glow=GOLD * 0.15); t.rim(t.rect(4, 5, 24, 12), 1, GOLD)
for i in range(3): r = t.disc(9 + i * 7, 11, 2.6); t.fill(r, BONE, glow=BONE * 0.4); t.rim(r, 0.6); t.fill(t.seg(9 + i * 7, 11, 9 + i * 7 + 1.6 * np.cos(i * 2), 11 - 1.6 * abs(np.sin(i * 2 + 1)), 0.2), BLOOD)
for i in range(6): t.pearl(6 + i * 4, 23, 1.2, [FIRE, BLOOD * 1.8, BONE][i % 3], 0.4)
t.save(False)
t = wall("drum", rgb("2a2b32"))
for q, c in ((21, SILVER), (16, GOLD), (8, SILVER)): t.rim(t.disc(24, 24, q), 1.6, c, up=1)
for i in range(12): t.rivets([24 + 18.5 * np.cos(i * 0.5236)], [24 + 18.5 * np.sin(i * 0.5236)], 1.2); t.fill(np.maximum(t.seg(24, 24, 24 + 14 * np.cos(i * 0.5236), 24 + 14 * np.sin(i * 0.5236), 0.5), 8.5 - t.disc(24, 24, 0)), SILVER * 0.7, metal=1, up=0.7)
t.fill(t.disc(24, 24, 5), EMBER, glow=EMBER * 0.7); t.save(False)
t = Tile("crate", rgb("3a281a"), 0.05)
for i in range(4): t.z += 0.5 * np.clip(-t.rect(-1, i * 4 + 0.15, 18, 3.7) / 0.3, 0, 1)
t.c *= (1 - 0.3 * (np.sin(t.y * 9 + noise(64, 64, 9, 2) * 14) > 0.3))[..., None]
for q in (1.4, 14.6): t.block(q - 1.3, -1, 2.6, 18, IRON * 1.2, 0.7); t.block(-1, q - 1.3, 18, 2.6, IRON * 1.2, 0.7)
t.rivets([1.4, 8, 14.6], [1.4, 14.6], 0.55); t.scroll(6.4, 8, 1.6, 1, 0, 0.25, GOLD); t.scroll(9.6, 8, 1.6, -1, 0, 0.25, GOLD); t.save(False)
c0 = [v.copy() for v in (t.c, t.z, t.m)]
t = Tile("cratetop", rgb("3a281a"), 0.05); t.c, t.z, t.m = c0; t.c = t.c * 1.15; t.save(False)
t = Tile("sandbag", INK, 0.0)
for j in range(5):
    for i in range(-1, 5):
        x, y = i * 12 + (6 if j % 2 else 0) + 6, j * 6.6 + 3.2
        d = (np.abs((t.x - x) / 6.4) ** 3 + np.abs((t.y - y) / 3.7) ** 2.4) - 1
        t.fill(d * 3, rgb("5a4e3c") * (0.8 + 0.4 * ((i * 7 + j * 3) % 5) / 5), z=0); t.z += 2.4 * np.sqrt(np.clip(-d, 0, 1)); t.fill(np.maximum(np.abs(t.x - x - 4.6) - 0.2, d * 3), rgb("2a2018"))
        t.c *= (1 - 0.12 * t.on(d * 3) * (np.sin(t.x * 9) * np.sin(t.y * 9) > 0))[..., None]
t.save()
for name in ("rack", "hooks"):                        # arms on a wall
    t = wall(name, rgb("1c120e")); n = 5 if name == "rack" else 3
    for i in range(n):
        x = (i + 0.5) * t.w / n
        t.fill(t.seg(x, 14, x, t.h - 13, 0.5), SILVER, metal=1, up=1, soft=0.5)
        t.fill(np.maximum(np.abs(t.x - x) - np.clip((t.y - 4) * 0.18, 0, 1.6), t.y - 15), SILVER, metal=1, up=0.8, soft=0.8)
        t.fill(t.seg(x - 2.4, 15.5, x + 2.4, 15.5, 0.6), GOLD, metal=1, up=1); t.pearl(x, t.h - 11.5, 1.2, BLOOD * 1.8, 0.7)
    for y in (20, t.h - 8): t.block(-1, y, t.w + 2, 2, rgb("4a3020"), 1, 0.1)
    t.fill(t.rect(0, 0, t.w, 2), FIRE, glow=FIRE * 0.8); t.save(False)
t = Tile("shutter", rgb("1c1d23"), 0.8)
for j in range(8): t.block(-2, j * 8 + 0.4, 68, 6.6, rgb("2a2b33"), 1.5, soft=2.2); t.rim(t.y - j * 8 - 1.4, 0.5, SILVER * 0.8, up=0.2)
t.engrave(6, 0.35)
for x in (8, 24, 40, 56): t.rivets([x], [j * 8 + 3.7 for j in range(8)], 0.9)
t.worn(0.3); t.save()

left = set(BOOK) - done
assert not left, left
to = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
to(out).save(DIR + "works.png")
to(lit).resize((1024 * S // 2, HIGH * S // 2), Image.BOX).save(DIR + "works_glow.png")
to(cut).save(DIR + "works_cut.png")
if len(sys.argv) > 1: to(out[..., :3] * out[..., 3:] + (1 - out[..., 3:]) * 0.3).save(sys.argv[1])
