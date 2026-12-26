#!/usr/bin/env python3
"""Draws the carved metal of the menus and the HUD: everything in assets/ui except paper.png.
python3 test/ui_make.py [contact sheet.png]      needs numpy, scipy and pillow
One pixel here is one pixel of a 1280 x 720 screen. Every shape is a silhouette, chiselled by its distance to the edge,
lit from the upper left and brought down to one ramp of tones, so all parts read as the same iron."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui")
S = 6                       # drawn this much larger, then brought down
rng = np.random.default_rng(5)


def hexes(*h):
    return np.array([[int(x[i:i + 2], 16) for i in (0, 2, 4)] for x in h], float) / 255


IRON = hexes("0b0809", "140f12", "1e171b", "2a2126", "392d31", "4c3c3d", "634e49", "806558", "a5856c", "cdab85", "efd9b2")
BRONZE = hexes("140d0b", "241814", "3a2820", "543a2d", "72503c", "946c4f", "b58a66", "d2ab81", "ecd1a4", "fbeccb")
WAX = hexes("1c0508", "2f080d", "470b13", "5f0f19", "781420", "8f1826", "a8202f", "c4323f", "e05a5c")
GREY = hexes("0b0809", "151011", "1d1718", "262021", "302829", "3b3232", "4a3f3e", "5c4f4d")
VIOL = hexes("100a18", "20122f", "371f52", "56327e", "7b4bb0", "a673e0", "d3b0ff")
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + .5) / 16 - .5


class Pic:
    """An image being built from chiselled layers."""
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))

    def mask(self, *polys, holes=(), ells=(), ell_holes=()):
        im = Image.new("L", (self.w * S, self.h * S), 0)
        d = ImageDraw.Draw(im)
        for e in ells:
            d.ellipse([v * S for v in e], fill=255)
        for p in polys:
            d.polygon([(x * S, y * S) for x, y in p], fill=255)
        for p in holes:
            d.polygon([(x * S, y * S) for x, y in p], fill=0)
        for e in ell_holes:
            d.ellipse([v * S for v in e], fill=0)
        return np.asarray(im) > 127

    def lay(self, m, ramp=IRON, bevel=3.0, base=.36, gain=.5, rough=.05, light=(-.55, -.83), dip=0.0, alpha=1.0, dither=.5, outline=True):
        """m: silhouette at S times the size. bevel: how far in the slope runs, in pixels. dip above 0 hollows the middle."""
        d = nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] / S
        h = np.minimum(d, bevel)
        if dip:
            h = h - np.clip(d - bevel, 0, dip)
        h = nd.gaussian_filter(h, S * .35)
        gy, gx = np.gradient(h, 1 / S)
        lum = base + gain * (gx * -light[0] + gy * -light[1])
        n = nd.gaussian_filter(rng.standard_normal(m.shape), S * 1.1)
        n2 = nd.gaussian_filter(rng.standard_normal(m.shape), (S * .5, S * 4))
        lum = lum + rough * (n / n.std() + .6 * n2 / n2.std())
        cov = m.reshape(self.h, S, self.w, S).mean((1, 3))
        L = (lum * m).reshape(self.h, S, self.w, S).mean((1, 3)) / np.maximum(cov, 1e-6)
        on = cov > .42
        if outline:
            edge = on & ~nd.binary_erosion(np.pad(on, 1), nd.generate_binary_structure(2, 1))[1:-1, 1:-1]
            shade = np.where(edge, .5, 1.0)
            low = np.roll(~on, -1, 0) | np.roll(~on, -1, 1)
            L = np.where(edge & low, L * shade, L)
        k = len(ramp) - 1
        t = np.tile(BAYER, (self.h // 4 + 1, self.w // 4 + 1))[:self.h, :self.w]
        i = np.clip(np.round(np.clip(L, 0, 1) * k + t * dither), 0, k).astype(int)
        self.rgb[on] = ramp[i][on]
        self.a[on] = np.maximum(self.a[on], alpha) if alpha == 1.0 else alpha
        return self

    def shadow(self, m, px=2, dy=1, a=.6):
        cov = m.reshape(self.h, S, self.w, S).mean((1, 3))
        s = np.roll(nd.gaussian_filter(cov, px), dy, 0) * a
        s = np.clip(s, 0, 1)
        out = s + self.a * (1 - s)
        self.rgb = np.where(out[..., None] > 0, self.rgb * (self.a * (1 - s) / np.maximum(out, 1e-6))[..., None] + IRON[0] * (s / np.maximum(out, 1e-6))[..., None], self.rgb)
        self.a = out
        return self

    def flat(self, x0, y0, x1, y1, col, a=1.0):
        c = hexes(col)[0]
        self.rgb[y0:y1, x0:x1] = c
        self.a[y0:y1, x0:x1] = a
        return self

    def line(self, pts, col, a=1.0):
        c = hexes(col)[0]
        im = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(im).line(pts, fill=255)
        m = np.asarray(im) > 0
        self.rgb[m] = c
        self.a[m] = np.maximum(self.a[m], a)
        return self

    def sym(self, x=True, y=False):
        """The left half (and the upper one) mirrored. The light stays where it was only roughly, as on real castings."""
        if x:
            n = self.w // 2
            self.rgb[:, self.w - n:] = self.rgb[:, :n][:, ::-1]
            self.a[:, self.w - n:] = self.a[:, :n][:, ::-1]
        if y:
            n = self.h // 2
            self.rgb[self.h - n:] = self.rgb[:n][::-1]
            self.a[self.h - n:] = self.a[:n][::-1]
        return self

    def image(self):
        return Image.fromarray((np.dstack([self.rgb, self.a]) * 255 + .5).astype(np.uint8), "RGBA")

    def save(self, name):
        self.image().save(os.path.join(OUT, name + ".png"))
        made[name] = self.image()


made = {}


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def dia(x, y, r, ry=None):
    ry = ry or r
    return [(x, y - ry), (x + r, y), (x, y + ry), (x - r, y)]


def thorn(x, y, ang, long, wide, bend=0.0, n=10):
    """A curved spike from (x, y): long pixels in direction ang (degrees), wide at its foot, bend in degrees along the way."""
    L, R = [], []
    px, py = x, y
    for i in range(n + 1):
        t = i / n
        a = math.radians(ang + bend * t)
        w = wide * .5 * (1 - t) ** .8
        L.append((px - math.sin(a) * w, py + math.cos(a) * w))
        R.append((px + math.sin(a) * w, py - math.cos(a) * w))
        px += math.cos(a) * long / n
        py += math.sin(a) * long / n
    return L + R[::-1]


def cut(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


# ---- windows and boxes ----

def frame():
    """A window. 48 px corners, 10 px of thorns outside the edge (UiSkin gives it an expand margin of 10)."""
    n, o = 144, 10
    p = Pic(n, n)
    p.flat(o + 2, o + 2, n - o - 2, n - o - 2, "100c0e", .975)
    q = n / 2
    rail = p.mask(cut(o, o, n - o, n - o, 7), holes=[cut(o + 6, o + 6, n - o - 6, n - o - 6, 9)])
    p.lay(rail, bevel=3, base=.34, gain=.34)
    # the thin bronze line inside, broken by the corner
    for a, b in (((o + 26, o + 9), (n - o - 27, o + 9)), ((o + 9, o + 26), (o + 9, n - o - 27))):
        p.line([a, b], "54403a")
    th = [thorn(o + 5, o + 5, 225, 15, 8), thorn(o + 9, o + 4, 200, 16, 6, 40), thorn(o + 4, o + 9, 250, 16, 6, -40),
          thorn(o + 6, o + 4, 0, 34, 7, -9), thorn(o + 4, o + 6, 90, 34, 7, 9), thorn(o + 14, o + 7, 70, 13, 5, -60), thorn(o + 7, o + 14, 20, 13, 5, 60)]
    p.lay(p.mask(*th), bevel=4, base=.42, gain=.42)
    p.lay(p.mask(dia(o + 7, o + 7, 8)), BRONZE, bevel=5, base=.42, gain=.42)
    p.lay(p.mask(dia(o + 7, o + 7, 3.2)), WAX, bevel=3, base=.55, gain=.4)
    p.sym(True, True)
    p.save("frame")


def small_box(name, c=12, n=48, rim=BRONZE, fill="151011", fa=.92, base=.36, glow=None):
    p = Pic(n, n)
    p.flat(1, 1, n - 1, n - 1, fill, fa)
    p.lay(p.mask(cut(0, 0, n, n, 3), holes=[cut(2, 2, n - 2, n - 2, 3)]), rim, bevel=1.2, base=base, gain=.2, rough=.03)
    p.lay(p.mask([(0, 0), (9, 0), (6, 3), (3, 6), (0, 9)]), rim, bevel=2.5, base=base + .2, gain=.3, rough=.02)
    p.line([(5, 8), (8, 5)], "72503c" if name != "note" else "808080")
    p.sym(True, True)
    for x, y in ((0, 0), (n - 1, 0), (0, n - 1), (n - 1, n - 1)):
        p.a[y, x] = 0
    p.save(name)


def slot(name, on=False, hot=False):
    n = 40
    p = Pic(n, n)
    ramp = WAX if on else (BRONZE if hot else IRON)
    p.flat(2, 2, n - 2, n - 2, "2a1016" if on else "120d0f", .96)
    for i, a in enumerate((.55, .3)):                      # the socket is sunk: dark under its upper edge
        p.rgb[4 + i, 4:n - 4] *= 1 - a
        p.rgb[4:n - 4, 4 + i] *= 1 - a * .7
    p.lay(p.mask(cut(0, 0, n, n, 4), holes=[cut(4, 4, n - 4, n - 4, 2)]), ramp, bevel=2, base=.62 if on else .44, gain=.34, rough=.04)
    p.lay(p.mask(dia(3.5, 3.5, 3.8)), BRONZE, bevel=3, base=.6 if (on or hot) else .42, gain=.4)
    p.sym(True, True)
    p.save(name)


def key():
    n = 24
    p = Pic(n, n)
    p.lay(p.mask(cut(0, 0, n, n, 3)), IRON, bevel=3, base=.26, gain=.3, rough=.02)
    p.lay(p.mask(cut(3, 2, n - 3, n - 5, 2)), IRON, bevel=1.5, base=.2, gain=.12, rough=.015)
    p.line([(4, 1), (n - 5, 1)], "8f7160")
    p.save("key")


def button(name, ramp, base, edge, gain=.26):
    """The main button and the plain one: a plate with a bronze line sunk into it and pointed corners."""
    n = 48
    p = Pic(n, n)
    p.lay(p.mask(cut(0, 0, n, n, 6)), ramp, bevel=2.4, base=base, gain=gain, rough=.018, dither=.35)
    p.lay(p.mask(cut(0, 0, n, n, 6), holes=[cut(1.5, 1.5, n - 1.5, n - 1.5, 5)]), edge, bevel=1, base=.42, gain=.25, rough=.02)
    e = edge[5 if len(edge) > 8 else 4]
    m = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(m)
    q = cut(4, 4, n - 5, n - 5, 5)
    d.line(q + [q[0]], fill=255)
    m = np.asarray(m) > 0
    p.rgb[m] = p.rgb[m] * .45 + e * .55
    for x, y in ((2, 2), (n - 3, 2), (2, n - 3), (n - 3, n - 3)):
        if p.a[y, x]:
            p.rgb[y, x] = edge[-3]
    p.save(name)


# ---- bars ----

def tube(name, inner, cap, wide):
    """The iron round a bar, in three pieces: cap | 8 px that stretch | cap. The hole is inner px high, 2 px of rim above and below."""
    h = inner + 14
    w = cap * 2 + 8
    p = Pic(w, h)
    m = h / 2
    r = inner / 2 + 3
    body = [(cap * .62, m), (cap - 4, m - r), (w - cap + 4, m - r), (w - cap * .62, m), (w - cap + 4, m + r), (cap - 4, m + r)]
    hole = [(cap - 2, m), (cap + 1, m - inner / 2), (w - cap - 1, m - inner / 2), (w - cap + 2, m), (w - cap - 1, m + inner / 2), (cap + 1, m + inner / 2)]
    p.lay(p.mask(thorn(cap * .7, m, 180, cap * .72, inner * .55 + 2), thorn(cap - 4, m - r + 2, 215, cap * .5, 5, 30), thorn(cap - 4, m + r - 2, 145, cap * .5, 5, -30)), bevel=4, base=.45, gain=.42)
    p.lay(p.mask(body, holes=[hole]), bevel=2.2, base=.4, gain=.4)
    p.lay(p.mask(dia(cap * .66, m, min(5, inner * .32 + 1.5), min(6, inner * .4 + 2))), BRONZE, bevel=3, base=.45, gain=.42)
    p.sym(True, False)
    p.save(name)


def fill():
    """What runs in every bar: hammered, grey, and tinted by the code. Repeats sideways."""
    w, h = 96, 16
    a = nd.gaussian_filter(rng.standard_normal((h * 4, w * 4)), (5, 11), mode="wrap")
    b = nd.gaussian_filter(rng.standard_normal((h * 4, w * 4)), (2, 3), mode="wrap")
    n = (a / a.std() * .6 + b / b.std() * .4).reshape(h, 4, w, 4).mean((1, 3))
    y = np.linspace(0, 1, h)[:, None]
    L = .8 + .11 * n + .3 * np.exp(-((y - .2) / .13) ** 2) - .32 * np.clip(y - .55, 0, 1) * 1.6
    L = np.round(np.clip(L, .35, 1.25) * 9) / 9
    g = np.clip(L / 1.25, 0, 1)
    im = Image.fromarray((np.dstack([g, g, g, np.ones_like(g)]) * 255).astype(np.uint8), "RGBA")
    im.save(os.path.join(OUT, "fill.png"))
    made["fill"] = im


# ---- small ornaments ----

def crest():
    """Sits on the top edge of a window, in the middle."""
    w, h = 120, 30
    p = Pic(w, h)
    c, m = w / 2, 19
    p.lay(p.mask(thorn(c - 6, m, 183, 52, 8, -6), thorn(c - 10, m - 1, 200, 26, 7, -45), thorn(c - 8, m + 2, 165, 22, 6, 40), thorn(c - 4, m - 2, 235, 18, 7, 30)), bevel=4, base=.44, gain=.42)
    p.sym()
    p.lay(p.mask(thorn(c, m, 270, 19, 9)), bevel=5, base=.44, gain=.42)
    p.lay(p.mask(dia(c, m, 11, 9)), BRONZE, bevel=5, base=.42, gain=.4)
    p.lay(p.mask(dia(c, m, 5, 4.5)), WAX, bevel=3, base=.6, gain=.45)
    p.save("crest")


def spear():
    """The point at the end of a line, pointing left, and the diamond in its middle."""
    p = Pic(22, 12)
    p.lay(p.mask(thorn(16, 6, 180, 16, 7), thorn(15, 6, 215, 8, 4, 40), thorn(15, 6, 145, 8, 4, -40)), BRONZE, bevel=3, base=.4, gain=.4)
    p.lay(p.mask(dia(17, 6, 4.5)), BRONZE, bevel=3, base=.5, gain=.4)
    p.save("spear")


def grip():
    """The handle of a scroll bar and a slider."""
    p = Pic(16, 32)
    p.lay(p.mask(cut(4, 6, 12, 26, 3)), BRONZE, bevel=3, base=.36, gain=.36)
    p.lay(p.mask(thorn(8, 9, 270, 9, 8), thorn(8, 23, 90, 9, 8)), BRONZE, bevel=3, base=.42, gain=.4)
    p.lay(p.mask(dia(8, 16, 4, 5)), WAX, bevel=3, base=.55, gain=.4)
    p.save("grip")


def lip():
    """The strip along the top of the screen. 32 px repeat."""
    w, h = 32, 56
    p = Pic(w, h)
    p.flat(0, 0, w, 48, "110d0f", .97)
    for y in range(48):
        p.rgb[y] = p.rgb[y] * (1.25 - .6 * abs(y / 47 - .35))
    m = np.zeros((h * S, w * S), bool)
    m[44 * S:50 * S] = True
    p.lay(m, bevel=3, base=.36, gain=.34, rough=0)
    p.lay(p.mask(dia(16, 47, 4, 3)), bevel=3, base=.5, gain=.4, rough=0)
    p.lay(p.mask(thorn(16, 49, 90, 6, 5)), bevel=3, base=.42, gain=.4, rough=0)
    p.save("lip")


# ---- the console: orbs, sockets, medallion ----

def ring(name, r, w, thorns, claw=None):
    """An iron ring: r is the radius of the hole. The hole's middle is the middle of the picture."""
    n = int((r + w + 20) * 2)
    p = Pic(n, n)
    c = n / 2
    if thorns:
        p.lay(p.mask(*[thorn(c + math.cos(math.radians(a)) * (r + w - 2), c + math.sin(math.radians(a)) * (r + w - 2), a, l, 7, b) for a, l, b in thorns]), bevel=4, base=.44, gain=.42)
    p.lay(p.mask(ells=[(c - r - w, c - r - w, c + r + w, c + r + w)], ell_holes=[(c - r, c - r, c + r, c + r)]), bevel=w * .5, base=.4, gain=.4)
    p.lay(p.mask(ells=[(c - r - 1.6, c - r - 1.6, c + r + 1.6, c + r + 1.6)], ell_holes=[(c - r, c - r, c + r, c + r)]), BRONZE, bevel=1, base=.5, gain=.3)
    for a in range(0, 360, 45):
        x, y = c + math.cos(math.radians(a)) * (r + w * .55), c + math.sin(math.radians(a)) * (r + w * .55)
        p.lay(p.mask(dia(x, y, w * .42)), BRONZE, bevel=2.5, base=.44, gain=.42)
    p.save(name)


# ---- true shapes: the boss skull and the claws, marched as solids ----

SKULL = hexes("0b0809", "130f13", "1d171d", "292129", "372d36", "473a43", "5b4a52", "746068", "938078", "b8a28c", "e0cba6")


def seg(p, a, b, ra, rb=None):
    """Distance to a rounded cone from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    rb = ra if rb is None else rb
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1) - (ra + (rb - ra) * t)


def ell(p, c, r):
    q = (p - np.array(c, float)) / np.array(r, float)
    k = np.linalg.norm(q, axis=-1)
    return (k - 1) * min(r)


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def curve(pts, n=9):
    """A smooth line through the points: [x, y, z, radius]."""
    P = np.array(pts, float)
    P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(P) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            a, b, c, d = P[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-2]])


def chain(p, pts, k=1.5, ridges=0.0):
    d = None
    c = curve(pts)
    for i in range(len(c) - 1):
        bump = ridges * (1 if i % 2 else -.4) * min(1, c[i, 3] / 5)
        s = seg(p, c[i, :3], c[i + 1, :3], max(c[i, 3] + bump, .3), max(c[i + 1, 3], .3))
        d = s if d is None else smin(d, s, k)
    return d


def skull_d(p):
    p = p.copy()
    p[..., 0] = np.abs(p[..., 0])
    d = ell(p, (0, 17, 0), (27, 25, 26))
    d = smin(d, seg(p, (4, 7, 24), (26, 17, 12), 4.5, 6.5), 4)          # the brow, drawn down in anger
    d = smin(d, seg(p, (13, -10, 19), (27, -3, 6), 4, 5), 4)            # cheekbone
    d = smin(d, ell(p, (0, -9, 9), (14, 15, 17)), 5)                     # upper jaw
    d = smax(d, -seg(p, (8, .5, 27), (17, 5, 22), 5.2, 6.6), 1.5)             # eyes
    d = smax(d, -seg(p, (2.6, -5, 29), (4.6, -12, 27), 1.2, 3.0), 1)     # nose
    d = smax(d, -ell(p, (23, -14, 14), (8, 9, 14)), 3)                   # hollow under the cheek
    d = smax(d, -seg(p, (0, 40, 14), (3, 16, 28), .5, 1.2), 1.2)         # a crack over the forehead
    jaw = smin(seg(p, (0, -34, 17), (11, -27, 11), 5.5, 4), seg(p, (11, -27, 11), (21, -10, 0), 4, 3.5), 3)
    jaw = smin(jaw, seg(p, (0, -36, 17), (0, -48, 19), 4.5, .3), 3)      # the chin ends in a point
    d = np.minimum(d, jaw)
    for x, l in ((2.0, 6.5), (6.0, 9.5), (9.8, 6)):
        d = np.minimum(d, seg(p, (x, -19, 23 - x * .5), (x * .96, -19 - l, 24 - x * .5), 2.0, .5))
        d = np.minimum(d, seg(p, (x + 1.2, -30, 20 - x * .5), (x + 1.2, -30 + l * .55, 21 - x * .5), 1.7, .5))
    d = smin(d, chain(p, [(20, 25, 2, 12), (42, 31, 0, 11), (68, 22, 4, 9), (92, 12, 10, 6.5), (112, 22, 14, 3.6), (121, 46, 14, .4)], 1.5, .75), 5)
    d = smin(d, chain(p, [(24, 14, 4, 5), (38, 9, 10, 4), (50, -4, 14, 2.2), (54, -18, 15, .3)], 1.5, .5), 3)      # a second pair, small, turned down
    d = np.minimum(d, seg(p, (10, 38, 4), (15, 54, 2), 4, .3))           # short spikes on the crown
    d = np.minimum(d, seg(p, (0, 40, 6), (0, 60, 4), 4.5, .3))
    for a, b in (((44, 40, 0), (50, 54, -2)), ((66, 30, 3), (77, 43, 0))):
        d = np.minimum(d, seg(p, a, b, 3.4, .3))
    return d


def claw_d(p):
    """Four talons round the left side of an orb of radius 40 at the origin: they come from the lower left."""
    d = chain(p, [(-60, -50, -6, 9), (-56, -30, -2, 11), (-54, -8, 0, 10)], 3, .6)
    for pts in ([(-52, -34, 4, 7), (-36, -42, 11, 5.5), (-20, -42, 14, 3.6), (-11, -34, 14, .5)],
                [(-54, -16, 4, 7), (-47, -10, 13, 5.5), (-37, -13, 17, 3.8), (-28, -20, 17, .5)],
                [(-54, 0, 4, 7), (-46, 13, 12, 5.6), (-35, 14, 17, 3.8), (-25, 8, 18, .5)],
                [(-52, 6, 2, 7), (-42, 34, 7, 5.6), (-25, 41, 13, 3.8), (-13, 35, 15, .5)]):
        d = smin(d, chain(p, pts, 1.5, .8), 3)
    for a, b in (((-62, -4, 0), (-76, 8, -2)), ((-62, -20, 0), (-79, -14, -2)), ((-50, 26, 4), (-60, 41, 2)), ((-64, -36, -2), (-79, -36, -4))):
        d = np.minimum(d, seg(p, a, b, 4.5, .3))
    return d


def march(name, fn, x0, x1, y0, y1, ramp, key_=(-.5, .75, .55), gain=.54, base=.03, under=.42, clear=None):
    q = 3
    w, h = x1 - x0, y1 - y0
    X, Y = np.meshgrid(x0 + (np.arange(w * q) + .5) / q, y1 - (np.arange(h * q) + .5) / q)
    P = np.stack([X, Y, np.full_like(X, 70.0)], -1).reshape(-1, 3)
    alive = np.arange(len(P))
    hit = np.zeros(len(P), bool)
    for _ in range(70):
        d = fn(P[alive])
        P[alive, 2] -= np.maximum(d, .05) * .85
        got = d < .12
        hit[alive[got]] = True
        alive = alive[~got & (P[alive, 2] > -45)]
        if len(alive) == 0:
            break
    H = P[hit]
    e = .35
    N = np.stack([fn(H + np.eye(3)[i] * e) - fn(H - np.eye(3)[i] * e) for i in range(3)], -1)
    N /= np.linalg.norm(N, axis=-1, keepdims=True) + 1e-9
    k = np.array(key_) / np.linalg.norm(key_)
    ao = np.clip(.35 + fn(H + N * 5) / 5 * .65, .12, 1) * np.clip(.4 + fn(H + N * 11) / 11 * .6, .2, 1)
    half = k + np.array([0, 0, 1.0]); half /= np.linalg.norm(half)
    lum = base + gain * np.clip(N @ k, 0, 1) * ao + .16 * ao + .34 * np.clip(N @ half, 0, 1) ** 22 * ao
    red = under * np.clip(-N[:, 1] * .9 + N[:, 2] * .1, 0, 1) ** 1.6 * np.clip(ao * 1.5, 0, 1)      # the bar glows up at it
    F = np.zeros(len(P)); F[hit] = lum
    R = np.zeros(len(P)); R[hit] = red
    M = hit.reshape(h, q, w, q).mean((1, 3))
    F = F.reshape(h, q, w, q).mean((1, 3)) / np.maximum(M, 1e-6)
    R = R.reshape(h, q, w, q).mean((1, 3)) / np.maximum(M, 1e-6)
    g = nd.gaussian_filter(rng.standard_normal(F.shape), 1.1)
    F = F + .04 * g / g.std()
    p = Pic(w, h)
    on = M > .45
    t = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    n = len(ramp) - 1
    p.rgb[:] = ramp[np.clip(np.round(np.clip(F, 0, 1) * n + t * .45), 0, n).astype(int)]
    p.rgb += np.round(np.clip(R, 0, 1) * 6 + t * .4)[..., None].clip(0) / 6 * hexes("b3202f")[0]
    edge = on & ~nd.binary_erosion(np.pad(on, 1))[1:-1, 1:-1]
    p.rgb[edge] *= .45
    p.rgb = p.rgb.clip(0, 1)
    p.a = on.astype(float)
    p.save(name)


def ledge():
    """What the console stands on, between the orbs: 420 px wide, a rail, a sunk field for the sockets and a row of points."""
    w, h = 420, 84
    p = Pic(w, h)
    c = w / 2
    top = [(0, 22), (30, 16), (150, 16), (166, 8), (w - 166, 8), (w - 150, 16), (w - 30, 16), (w, 22)]
    low = [(w, 72), (w - 40, 76), (c + 60, 76), (c, 84), (c - 60, 76), (40, 76), (0, 72)]
    p.lay(p.mask(top + low), GREY, bevel=3, base=.2, gain=.2, rough=.05)
    p.lay(p.mask(top + low, holes=[[(4, 28), (34, 22), (152, 22), (168, 14), (w - 168, 14), (w - 152, 22), (w - 34, 22), (w - 4, 28), (w - 4, 67), (w - 40, 70), (c + 58, 70), (c, 77), (c - 58, 70), (40, 70), (4, 67)]]), bevel=3, base=.4, gain=.42)
    for x in range(46, 150, 26):
        for q in (x, w - x):
            p.lay(p.mask(thorn(q, 18, 270, 9, 6)), bevel=3, base=.44, gain=.42)
    for x in (30, 150, w - 150, w - 30):
        p.lay(p.mask(dia(x, 19, 5)), BRONZE, bevel=3, base=.46, gain=.42)
    p.save("ledge")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    frame()
    small_box("box")
    small_box("note", rim=hexes("202020","3c3c3c","606060","888888","a8a8a8","c4c4c4","dcdcdc","f0f0f0","ffffff"), fill="2a2626", fa=.95, base=.5)
    slot("slot"); slot("slot_hot", hot=True); slot("slot_on", on=True)
    key()
    button("wax", WAX, .5, BRONZE); button("wax_hi", WAX, .66, BRONZE); button("wax_off", GREY, .3, GREY)
    button("btn", IRON, .17, IRON, .12); button("btn_hi", IRON, .27, BRONZE, .16); button("btn_on", WAX, .22, WAX, .16)
    tube("tube", 14, 26, 0); tube("tube_thin", 7, 20, 0)
    fill(); crest(); spear(); grip(); lip()
    ring("orb", 40, 9, [(a, l, b) for a, l, b in ((150, 15, 35), (178, 19, 10), (208, 15, -30), (240, 12, -30), (120, 12, 30))])
    ring("medal", 31, 6, [(270, 13, 0), (250, 9, -20), (290, 9, 20)])
    ledge()
    march("skull", skull_d, -128, 128, -50, 62, SKULL)
    march("claw", claw_d, -84, 0, -60, 60, SKULL, under=.12)
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (760, 560), (46, 42, 44))
        x = y = 8; low = 0
        for k, im in made.items():
            if x + im.width > 750:
                x, y, low = 8, y + low + 8, 0
            sheet.paste(im, (x, y), im); x += im.width + 8; low = max(low, im.height)
        sheet.resize((1520, 1120), 0).save(sys.argv[1])
