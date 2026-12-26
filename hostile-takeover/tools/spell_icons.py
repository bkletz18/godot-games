"""Draws the icons of the spells of 6.2, assets/art/spell_<id>.png, 64 x 64, and gives four of the older ones the colour of their class.
python3 tools/spell_icons.py assets/art        (needs Pillow and numpy; the older four are read from git, so running it twice changes nothing)
Drawn eight times as large, then made small, hard-edged and few-coloured, with a line of ink round it, like the ones that were there."""
import colorsys, io, math, random, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 512
OUT = sys.argv[1]
BONE = [(24, 22, 26), (74, 72, 80), (146, 144, 148), (214, 210, 200), (255, 252, 240)]
GOLD = [(48, 22, 4), (132, 72, 10), (214, 138, 24), (255, 196, 64), (255, 240, 170)]
RED = [(40, 2, 8), (112, 8, 16), (190, 20, 28), (244, 62, 52), (255, 178, 150)]
LIME = [(22, 34, 4), (74, 110, 10), (150, 200, 30), (206, 255, 84), (246, 255, 200)]
GREEN = [(4, 34, 22), (10, 94, 58), (30, 170, 104), (92, 244, 164), (214, 255, 232)]
ICE = [(8, 24, 48), (28, 78, 128), (84, 158, 210), (166, 220, 250), (244, 252, 255)]
FIRE = [(60, 8, 2), (160, 34, 4), (240, 96, 14), (255, 176, 48), (255, 244, 190)]
SMOKE = [(18, 17, 22), (46, 45, 52), (82, 80, 88), (128, 126, 132), (186, 184, 184)]


class Pic:
    def __init__(self, seed=1):
        self.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.r = random.Random(seed)

    def poly(self, pts, c):
        self.d.polygon([(x * 8, y * 8) for x, y in pts], fill=tuple(c) + (255,))

    def line(self, pts, c, w):
        p = [(x * 8, y * 8) for x, y in pts]
        self.d.line(p, fill=tuple(c) + (255,), width=int(w * 8), joint="curve")

    def ell(self, x, y, rx, ry, c, w=None):
        box = [(x - rx) * 8, (y - ry) * 8, (x + rx) * 8, (y + ry) * 8]
        if w:
            self.d.ellipse(box, outline=tuple(c) + (255,), width=int(w * 8))
        else:
            self.d.ellipse(box, fill=tuple(c) + (255,))

    def ball(self, x, y, r, ramp, squash=1.0):
        for i, c in enumerate(ramp):
            k = 1.0 - i * 0.21
            self.ell(x - r * 0.10 * i, y - r * 0.12 * i, r * k, r * k * squash, c)

    def cloud(self, balls, ramp):
        """many balls that are one cloud: layer by layer, so no ball has an edge of its own"""
        for i, c in enumerate(ramp):
            for x, y, r in balls:
                k = 1.0 - i * .22
                self.ell(x - r * .13 * i, y - r * .17 * i, r * k, r * k * .92, c)

    def shard(self, x, y, a, long, wide, ramp):
        """from x, y towards a (degrees, 0 right, 90 down)"""
        u = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        v = (-u[1], u[0])
        at = lambda l, s: (x + u[0] * l + v[0] * s, y + u[1] * l + v[1] * s)
        self.poly([at(0, 0), at(long * .25, -wide), at(long, 0), at(long * .25, wide)], ramp[1])
        self.poly([at(0, 0), at(long * .25, -wide), at(long, 0)], ramp[3])
        self.poly([at(long * .1, 0), at(long * .28, -wide * .45), at(long * .85, 0)], ramp[4])

    def sword(self, x, y, a, long, wide, ramp=BONE, gem=RED):
        """its point at x, y; a = where the blade looks"""
        u = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        v = (-u[1], u[0])
        at = lambda l, s: (x - u[0] * l * long + v[0] * s * wide, y - u[1] * l * long + v[1] * s * wide)
        self.poly([at(0, 0), at(.12, -1), at(.70, -1.15), at(.70, 1.15), at(.12, 1)], ramp[1])
        self.poly([at(0, 0), at(.12, -1), at(.70, -1.15), at(.70, 0)], ramp[4])
        self.poly([at(.14, .1), at(.14, .55), at(.70, .6), at(.70, .1)], ramp[2])
        self.poly([at(.68, -3.4), at(.72, -3.4), at(.78, -1), at(.78, 1), at(.72, 3.4), at(.66, 3.4), at(.70, 0)], ramp[3])
        self.poly([at(.78, -.55), at(.93, -.55), at(.93, .55), at(.78, .55)], (52, 34, 34))
        g = at(.97, 0)
        self.ell(g[0], g[1], wide * 1.0, wide * 1.0, gem[3])

    def bolt(self, a, b, ramp, w=2.2, bend=5, n=6):
        pts = [a]
        for i in range(1, n):
            k = i / n
            pts.append((a[0] + (b[0] - a[0]) * k + self.r.uniform(-bend, bend), a[1] + (b[1] - a[1]) * k + self.r.uniform(-bend, bend)))
        pts.append(b)
        self.line(pts, ramp[2], w * 2.1)
        self.line(pts, ramp[3], w * 1.3)
        self.line(pts, ramp[4], w * .6)

    def coin(self, x, y, r, turn=1.0):
        self.ell(x + r * .16, y + r * .10, r * turn, r, GOLD[1])
        self.ell(x, y, r * turn, r, GOLD[3])
        self.ell(x, y, r * turn * .76, r * .76, GOLD[2])
        self.ell(x - r * .1 * turn, y - r * .1, r * turn * .55, r * .55, GOLD[3])
        self.d.rectangle([(x - r * .12 * turn) * 8, (y - r * .5) * 8, (x + r * .12 * turn) * 8, (y + r * .5) * 8], fill=GOLD[0] + (255,))

    def bits(self, ramp, n, mid=(32, 32), near=22, far=30, size=2.2):
        for i in range(n):
            a = i * 360 / n + self.r.uniform(-12, 12)
            d = self.r.uniform(near, far)
            self.shard(mid[0] + math.cos(math.radians(a)) * d, mid[1] + math.sin(math.radians(a)) * d, a, self.r.uniform(1.6, 2.8) * size, size * .55, ramp)

    def save(self, name, glow=None):
        small = self.im.resize((64, 64), Image.BOX)
        a = np.asarray(small).astype(float)
        on = a[..., 3] > 110
        rgb = np.where(a[..., 3:4] > 0, a[..., :3], 0)
        noise = np.random.RandomState(4).uniform(-7, 7, (64, 64, 1))
        rgb = np.clip(rgb + noise, 0, 255)
        q = Image.fromarray(rgb.astype(np.uint8)).quantize(28, dither=Image.Dither.NONE).convert("RGB")
        rgb = np.asarray(q)
        grow = lambda m: m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
        on[[0, 63], :] = False
        on[:, [0, 63]] = False
        out = np.zeros((64, 64, 4), np.uint8)
        ink = grow(on)
        out[ink] = (glow or (10, 9, 14)) + (255,)
        out[on, :3] = rgb[on]
        Image.fromarray(out).save("%s/spell_%s.png" % (OUT, name))


def seal(p, x, y, rx, ry, ramp):
    n = 40
    p.poly([(x + math.cos(i * math.tau / n) * rx * (1.06 if i % 2 else .96), y + math.sin(i * math.tau / n) * ry * (1.06 if i % 2 else .96)) for i in range(n)], ramp[2])
    p.ell(x, y, rx * .86, ry * .86, ramp[0])
    p.ell(x, y, rx * .80, ry * .80, ramp[3], .9)
    for i in range(22):
        a = i * math.tau / 22
        p.line([(x + math.cos(a) * rx * .58, y + math.sin(a) * ry * .58), (x + math.cos(a) * rx * .70, y + math.sin(a) * ry * .70)], ramp[2], 1.4)
    p.ell(x, y, rx * .48, ry * .48, ramp[3], 1.0)


p = Pic(2)                                  # a stamp that has just come down on its seal
seal(p, 32, 48, 28, 12, RED)
for x, y, a in [(8, 20, 12), (52, 14, -20), (50, 32, 25)]:
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    q = [(x + dx * c - dy * s, y + dx * s + dy * c) for dx, dy in [(-4, -5), (4, -5), (4, 5), (-4, 5)]]
    p.poly(q, BONE[3])
    for k in (-2, 0, 2):
        p.line([(x - 2.4 * c - k * s, y - 2.4 * s + k * c), (x + 2.4 * c - k * s, y + 2.4 * s + k * c)], BONE[1], .7)
p.poly([(14, 40), (50, 40), (50, 47), (14, 47)], RED[2])
p.poly([(12, 31), (52, 31), (52, 41), (12, 41)], BONE[2])
p.poly([(12, 31), (52, 31), (50, 34), (14, 34)], BONE[4])
p.poly([(34, 34), (52, 34), (52, 41), (40, 41)], BONE[1])
p.poly([(25, 31), (39, 31), (35, 25), (35, 16), (29, 16), (29, 25)], BONE[1])
p.poly([(25, 31), (32, 31), (31, 25), (31, 16), (29, 16), (29, 25)], BONE[3])
p.ball(32, 11, 8, [(22, 14, 16), (58, 28, 28), (104, 50, 44), (160, 92, 76), (226, 180, 150)], .85)
p.save("injunction")

p = Pic(3)                                  # six blades round nobody
p.ell(32, 32, 29, 29, BONE[1], 1.2)
p.ell(32, 32, 11, 11, BONE[1], 1.2)
for i in range(6):
    a = i * 60 + 12
    m = (32 + math.cos(math.radians(a)) * 20, 32 + math.sin(math.radians(a)) * 20)
    b = a + 78
    p.sword(m[0] + math.cos(math.radians(b)) * 13, m[1] + math.sin(math.radians(b)) * 13, b, 25, 2.1)
p.ball(32, 32, 5, RED)
p.save("blades")

p = Pic(4)                                  # the great sword in the seal
seal(p, 32, 51, 29, 11, RED)
for i in range(9):
    a = 180 + i * 22.5
    p.shard(32 + math.cos(math.radians(a)) * 9, 50 + math.sin(math.radians(a)) * 5, a, 13 if i % 2 else 19, 1.8, BONE)
p.sword(32, 58, 90, 58, 4.6)
p.save("verdict")

p = Pic(5)                                  # coins in a fan
for i, a in enumerate([-62, -36, -10, 16]):
    d = 42 if i in (1, 2) else 36
    x, y = 8 + math.cos(math.radians(a)) * d, 47 + math.sin(math.radians(a)) * d
    u = (math.cos(math.radians(a)), math.sin(math.radians(a)))
    p.poly([(8, 47), (x - u[1] * 5, y + u[0] * 5), (x + u[1] * 5, y - u[0] * 5)], GOLD[1])
    p.poly([(14, 46), (x - u[1] * 2, y + u[0] * 2), (x + u[1] * 2, y - u[0] * 2)], GOLD[3])
    p.coin(x, y, 9.0, [1, .72, 1, .8][i])
p.save("coins")

p = Pic(6)                                  # a cloud with a door plate shining in it
p.cloud([(11, 45, 9), (53, 45, 9), (24, 47, 11), (41, 47, 11), (17, 32, 11), (47, 31, 11), (32, 32, 13), (27, 18, 10), (40, 17, 8), (6, 34, 4), (58, 33, 5), (50, 14, 4)], [SMOKE[0], SMOKE[1], SMOKE[2], (112, 110, 117)])
for x, y in [(23, 33), (41, 33)]:
    p.poly([(x - 5, y - 1), (x, y - 4), (x + 5, y - 1), (x, y + 3)], GOLD[3])
    p.ell(x, y - .6, 1.6, 2.4, GOLD[0])
p.save("smoke")

p = Pic(7)                                  # the bull
for s in (-1, 1):
    f = lambda pts: [(32 + s * x, y) for x, y in pts]
    p.poly(f([(8, 22), (20, 23), (25, 16), (22, 3), (30, 13), (30, 24), (22, 32), (9, 31)]), GOLD[2])
    p.poly(f([(8, 22), (20, 23), (25, 16), (22, 3), (27, 16), (22, 26), (9, 26)]), GOLD[4])
    p.poly(f([(11, 32), (23, 34), (18, 40), (11, 38)]), GOLD[1])
p.poly([(18, 22), (46, 22), (45, 36), (39, 52), (36, 60), (28, 60), (25, 52), (19, 36)], GOLD[2])
p.poly([(18, 22), (32, 22), (32, 60), (28, 60), (25, 52), (19, 36)], GOLD[3])
p.poly([(27, 22), (37, 22), (34, 44), (30, 44)], GOLD[4])
p.poly([(26, 49), (38, 49), (36, 59), (28, 59)], GOLD[1])
for s in (-1, 1):
    p.poly([(32 + s * 5, 34), (32 + s * 12, 30), (32 + s * 11, 36)], RED[3])
    p.ell(32 + s * 3, 54, 1.6, 2.0, GOLD[0])
p.save("bull")

p = Pic(8)                                  # the price falls, and bullets with it
for i in range(5):
    x = 9 + i * 10.5
    y = 13 + i * 7.5
    p.line([(x, y - 8), (x, y + 13)], RED[2], 1.3)
    p.poly([(x - 3.6, y - 4), (x + 3.6, y - 4), (x + 3.6, y + 8), (x - 3.6, y + 8)], RED[2])
    p.poly([(x - 3.6, y - 4), (x - .6, y - 4), (x - .6, y + 8), (x - 3.6, y + 8)], RED[3])
for x, y in [(36, 4), (52, 10), (20, 38), (36, 44)]:
    p.poly([(x + 3, y - 5), (x + 7, y - 4), (x + 1, y + 6)], GOLD[1])
    p.poly([(x - 1, y), (x + 6, y + 2), (x + 2, y + 13), (x - 5, y + 11)], GOLD[2])
    p.poly([(x - 1, y), (x + 2, y + 1), (x - 2, y + 12), (x - 5, y + 11)], GOLD[4])
    p.poly([(x - 5, y + 11), (x + 2, y + 13), (x - 4, y + 19)], BONE[3])
p.save("crash")

p = Pic(9)                                  # a mine
for i in range(8):
    a = i * 45 + 22
    p.shard(32 + math.cos(math.radians(a)) * 15, 36 + math.sin(math.radians(a)) * 15, a, 13, 3.4, BONE)
p.ball(32, 36, 19, [(20, 19, 24), (52, 50, 58), (92, 90, 98), (150, 148, 152), (232, 228, 220)])
p.poly([(13, 34), (51, 34), (51, 39), (13, 39)], (30, 28, 34))
p.poly([(26, 13), (38, 13), (40, 19), (24, 19)], BONE[1])
p.ball(32, 10, 6.5, RED)
for a in (-150, -90, -30):
    p.shard(32 + math.cos(math.radians(a)) * 6, 9 + math.sin(math.radians(a)) * 5, a, 7 if a != -90 else 4, 1.2, RED)
p.save("mines")

p = Pic(10)                                 # a golden parachute over a blast
for i in range(11):
    a = 180 + i * 18
    p.shard(32 + math.cos(math.radians(a)) * 6, 58 + math.sin(math.radians(a)) * 4, a, 24 if i % 2 else 17, 3.6, FIRE)
p.ball(32, 57, 7, FIRE)
for x in (7, 19, 32, 45, 57):
    p.line([(x, 27), (32, 47)], BONE[2], .9)
top = [(32 + math.cos(math.pi + math.pi * i / 24) * 28, 28 + math.sin(math.pi + math.pi * i / 24) * 25) for i in range(25)]
p.poly(top, GOLD[3])
for i in range(5):
    if i % 2:
        a, b = 4 + i * 11.2, 4 + (i + 1) * 11.2
        arc = [(32 + (a + (b - a) * j - 32) * math.sqrt(max(0, 1 - ((28 - y) / 25) ** 2)), y) for j in (0, 1) for y in (list(range(3, 29)) if j == 0 else list(range(28, 2, -1)))]
        p.poly(arc, (40, 28, 22))
p.poly([(9, 22), (16, 10), (24, 6), (17, 14), (13, 22)], GOLD[4])
for i in range(5):
    p.ell(9.6 + i * 11.2, 28.5, 5.4, 3.0, GOLD[1] if i % 2 == 0 else (24, 18, 16))
p.save("shock")

p = Pic(12)                                 # the coil
p.bolt((32, 13), (5, 26), LIME)
p.bolt((32, 13), (59, 24), LIME)
p.bolt((32, 13), (53, 3), LIME, 1.5, 3)
p.bolt((32, 13), (10, 5), LIME, 1.5, 3)
for s in (-1, 1):
    p.poly([(32 + s * 5, 44), (32 + s * 9, 44), (32 + s * 20, 61), (32 + s * 14, 61)], BONE[1])
p.poly([(28, 18), (36, 18), (38, 56), (26, 56)], (40, 36, 42))
for i in range(4):
    p.ell(32, 26 + i * 8, 8 + i * 2.4, 3.4, BONE[1])
    p.ell(31, 25.2 + i * 8, 7 + i * 2.4, 2.2, BONE[3])
p.ell(32, 57, 15, 4.5, BONE[2])
p.ball(32, 13, 8, BONE)
p.save("coil")

p = Pic(13)                                 # the wall
at = lambda u, v: (6 + u * 52, 14 + u * 7 + v * (42 - u * 8) - u * 4)
p.poly([at(0, 0), at(1, 0), at(1, 1), at(0, 1)], LIME[0])
for r in range(5):
    for c in range(6):
        u, v = (c + (.5 if r % 2 else 0)) / 5.4, (r + .4) / 4.6
        pts = [(u + math.cos(math.radians(k * 60 + 30)) * .10, v + math.sin(math.radians(k * 60 + 30)) * .125) for k in range(6)]
        pts = [at(min(1, max(0, x)), min(1, max(0, y))) for x, y in pts]
        p.poly(pts, LIME[1] if (r * 3 + c * 2) % 5 else LIME[2])
        p.line(pts + pts[:1], LIME[3], .9)
p.line([at(0, 0), at(1, 0)], LIME[4], 1.6)
p.line([at(0, 1), at(1, 1)], LIME[4], 1.6)
for x, y1, y2 in [(6, 8, 61), (58, 11, 58)]:
    p.poly([(x - 3.5, y1), (x, y1 - 5), (x + 3.5, y1), (x + 3.5, y2), (x - 3.5, y2)], BONE[1])
    p.poly([(x - 3.5, y1), (x, y1 - 5), (x - .3, y1), (x - .3, y2), (x - 3.5, y2)], BONE[3])
p.save("barrier")

p = Pic(14)                                 # two strands and a drop
def strand(o, lo, hi):
    pts = []
    for i in range(33):
        t = i / 32
        a = t * math.tau * 1.35 + o
        k = math.sin(a) * 9.5 * math.sin(math.pi * min(1, t * .9 + .1))
        pts.append((5 + t * 45 + k * .7, 59 - t * 45 + k * .7))
    return pts
for i in range(1, 12):
    t = i / 12
    a, b = strand(0, 0, 0)[int(t * 32)], strand(math.pi, 0, 0)[int(t * 32)]
    p.line([a, b], RED[2], 1.3)
for o, r in ((0, RED[2]), (math.pi, RED[3])):
    p.line(strand(o, 0, 0), RED[0], 5.4)
    p.line(strand(o, 0, 0), r, 3.6)
    p.line([(x - .8, y - .8) for x, y in strand(o, 0, 0)], RED[4], 1.0)
p.poly([(50, 3), (57, 14), (43, 14)], RED[3])
p.ball(50, 16, 8, RED)
p.poly([(9, 8), (15, 8), (15, 14), (21, 14), (21, 20), (15, 20), (15, 26), (9, 26), (9, 20), (3, 20), (3, 14), (9, 14)], GREEN[3])
p.poly([(11, 10), (13, 10), (13, 16), (19, 16), (19, 18), (13, 18), (13, 24), (11, 24), (11, 18), (5, 18), (5, 16), (11, 16)], GREEN[4])
p.save("transfuse")

p = Pic(15)                                 # the sign in its cloud
p.cloud([(13, 44, 11), (51, 44, 11), (32, 50, 11), (14, 22, 11), (50, 22, 11), (32, 13, 11), (32, 32, 18), (5, 33, 5), (59, 33, 5)], [GREEN[0], (8, 58, 38), (14, 88, 56), (24, 116, 74)])


def horns(c, w):
    for q in range(3):
        a = math.radians(q * 120 - 90)
        x, y = 32 + math.cos(a) * 10.5, 33 + math.sin(a) * 10.5
        gap = math.degrees(a)
        p.d.arc([(x - 9.5) * 8, (y - 9.5) * 8, (x + 9.5) * 8, (y + 9.5) * 8], gap + 38, gap + 322, fill=c + (255,), width=int(w * 8))
horns(GREEN[0], 7.0)
horns(GREEN[4], 4.2)
p.ell(32, 33, 9, 9, GREEN[4], 2.2)
p.ell(32, 33, 3.4, 3.4, GREEN[0])
p.save("quarantine")

p = Pic(16)                                 # the orb and its crown
for i in range(12):
    a = i * 30 + 8
    p.shard(32 + math.cos(math.radians(a)) * 14, 32 + math.sin(math.radians(a)) * 14, a, 17 if i % 2 else 12, 3.6, ICE)
p.ball(32, 32, 17, ICE)
p.line([(24, 24), (30, 33), (27, 43)], ICE[1], 1.2)
p.line([(30, 33), (41, 36), (45, 30)], ICE[1], 1.2)
p.line([(41, 36), (39, 45)], ICE[1], 1.2)
p.save("orb")

p = Pic(17)                                 # a flake as big as a wheel, and ice that falls past it
for i in range(3):
    y = 20 + i * 14
    r = 30 - i * 4
    p.d.arc([(32 - r) * 8, (y - 9) * 8, (32 + r) * 8, (y + 9) * 8], 10, 170, fill=ICE[1] + (255,), width=34)
for w, c in ((5.0, ICE[1]), (3.0, ICE[3]), (1.2, ICE[4])):
    for i in range(6):
        a = math.radians(i * 60 + 30)
        at = lambda l, t=0: (30 + math.cos(a + t) * l, 31 + math.sin(a + t) * l)
        p.line([(30, 31), at(24)], c, w)
        for l in (11, 18):
            for q in (-1, 1):
                e = at(l)
                p.line([e, (e[0] + math.cos(a + q * .95) * (24 - l) * .75, e[1] + math.sin(a + q * .95) * (24 - l) * .75)], c, w * .8)
for x, y, l in [(56, 2, 20), (59, 34, 17), (12, 44, 17), (46, 46, 15)]:
    p.shard(x, y, 110, l, 3.4, ICE)
p.save("blizzard")

p = Pic(18)                                 # the magnet and its filings
for r, c in ((29, LIME[1]), (24, LIME[2])):
    for s in (-1, 1):
        p.d.arc([(32 + s * 14 - r * .55) * 8, (47 - r * .5) * 8, (32 + s * 14 + r * .55) * 8, (47 + r * .5) * 8], 20 if s > 0 else 60, 120 if s > 0 else 160, fill=c + (255,), width=10)
p.d.arc([10 * 8, 5 * 8, 54 * 8, 49 * 8], 180, 360, fill=RED[2] + (255,), width=104)
p.d.arc([10 * 8, 5 * 8, 54 * 8, 49 * 8], 185, 290, fill=RED[3] + (255,), width=36)
for x in (10, 41):
    p.poly([(x, 27), (x + 13, 27), (x + 13, 36), (x, 36)], RED[2])
    p.poly([(x, 27), (x + 4.5, 27), (x + 4.5, 36), (x, 36)], RED[3])
    p.poly([(x, 36), (x + 13, 36), (x + 13, 47), (x, 47)], BONE[2])
    p.poly([(x, 36), (x + 5, 36), (x + 5, 47), (x, 47)], BONE[4])
for x, y, a in [(16, 60, -80), (47, 59, -95), (27, 56, -120), (37, 57, -60), (6, 55, -50), (58, 54, -130), (32, 47, -90)]:
    p.shard(x, y, a, 7, 1.6, BONE)
p.save("void")


def tint(name, hue, sat, light=1.0):
    """An older icon in the colour of the class that has the spell now"""
    old = subprocess.run(["git", "show", "3ff3c8e:./%s/spell_%s.png" % (OUT, name)], capture_output=True, check=True).stdout
    im = Image.open(io.BytesIO(old)).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if a and s > .25:
                r, g, b = colorsys.hsv_to_rgb(hue, min(1, s * sat), min(1, v * light))
                px[x, y] = (round(r * 255), round(g * 255), round(b * 255), a)
    im.save("%s/spell_%s.png" % (OUT, name))


tint("chain", .205, .85, 1.05)              # the Engineer's
tint("ward", .43, .85)                      # the Medic's
tint("heal", .43, .85)
tint("blink", .985, .95)                    # the Lawyer's
