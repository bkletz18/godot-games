"""The people of the town: the hero's body under robes, hoods, masks and crowns of their own, with calm moves (standing, talking, walking).
Unlike the outfits of outfits/kit.js they are made here, from rings, spikes and chains on the body at rest, so a new one is a function below and a line in KINDS.

python folk.py <hero.raw from outfits_bake.gd> <raw folder>      then bodies_bake.gd, see README.md, "People of the town"
Writes the raw files for bodies_bake.gd and assets/bodies/folk.webp, the one skin they share. Needs numpy and pillow."""
import json
import os
import sys

import numpy as np
from PIL import Image

import foes
import wear
from rig import turn

HEAD, HAND_R, HAND_L = 5, 15, 11
SKIN = 1024                                 # the hero's own skin on top, SHEET rows of cloth and metal below
SHEET = 512
CLOTH = ["white", "red", "black", "grey", "white2", "red2", "black2", "sack"]      # squares of 256 by 256, the last four without a hem
METAL = {"silver": "a39f9a", "dark": "3b3838", "gold": "a5803f", "bone": "cdbb9b", "ink": "0f0d0e", "wax": "74121e", "pale": "d9d2c6", "glow": "ffcf8a", "wood": "3b2318", "paper": "c4b494"}
RNG = np.random.default_rng(12)


# ---------------------------------------------------------------- the skin

def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def cloth(base, trim, hem, seed):
    """Once round the wearer from left to right, from the neck down to the floor. A point of the game is about 6 of these"""
    n = 256
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    fold = np.zeros((n, n), np.float32)
    for k in (5, 9, 14, 23):                 # folds hang from the belt and spread
        fold += np.sin(x / n * 6.2832 * k + r.random() * 6.28 + np.sin(y / n * 5 + k) * 1.3) / (1 + k * 0.07)
    fold = (fold - fold.min()) / (fold.max() - fold.min())
    a = rgb(base) * (0.42 + 0.78 * fold ** 1.3)[..., None]
    a *= (1.08 - 0.30 * (y / n) ** 2)[..., None]
    patch = r.random((32, 32)).repeat(8, 0).repeat(8, 1)
    a *= (0.88 + 0.2 * patch)[..., None]
    a[(np.abs(fold - 0.30) < 0.012)] *= 0.55
    if hem:                                   # worked borders: lines, and stars with four points
        t = rgb(trim) * (0.55 + 0.6 * fold)[..., None]
        for lo, hi in ((190, 194), (236, 242)):
            a[(y > lo) & (y < hi)] = t[(y > lo) & (y < hi)]
        u, v = (x % 32) - 15.5, y - 215
        star = np.abs(u / 14) ** 0.6 + np.abs(v / 17) ** 0.6 < 1
        a[star] = (t * 1.15)[star]
        a[y > 243] *= 0.5
    out = np.dstack([np.clip(a, 0, 255), np.full((n, n), 255)])
    return out.astype(np.uint8)


def sheet():
    im = np.zeros((SHEET, 1024, 4), np.uint8)
    im[..., 3] = 255
    look = {"white": ("cfc6b6", "8f6c34", 1), "red": ("761319", "b08a48", 1), "black": ("2c2a30", "7a1820", 1), "grey": ("6f6a66", "2c2828", 1), "white2": ("cfc6b6", "", 0), "red2": ("761319", "", 0), "black2": ("2c2a30", "", 0), "sack": ("5b4a38", "", 0)}
    for i, name in enumerate(CLOTH):
        c = cloth(*look[name], 20 + i)
        im[i // 4 * 256:i // 4 * 256 + 256, i % 4 * 256:i % 4 * 256 + 256] = c
    # metals take the last 32 rows of the cloth without a hem: one strip each, dark below, bright above, with a dark line as chrome has
    for i, (name, c) in enumerate(METAL.items()):
        x = np.linspace(0, 1, 64)
        shiny = name in ("silver", "dark", "gold")
        k = np.interp(x, [0, 0.25, 0.42, 0.5, 0.62, 0.8, 0.92, 1], [0.28, 0.5, 0.65, 0.3, 0.7, 1.05, 1.5, 1.6]) if shiny else 0.55 + 0.5 * x
        im[SHEET - 32:, i * 64:i * 64 + 64, :3] = np.clip(rgb(c) * k[:, None], 0, 255)[None]
        im[SHEET - 32:, i * 64:i * 64 + 64, 3] = 90 if name == "glow" else 255
    return im


# ---------------------------------------------------------------- pieces, on the body at rest: arms straight out, he looks along +z, his left is +x

class Kit:
    def __init__(self, body, full):
        self.body, self.full = body, full
        self.parts = []

    def pull(self, q, among, wide=0.07):
        """The bones that pull the body beside each point, smoothly"""
        ok = np.flatnonzero(np.isin(self.full.argmax(1), among))
        ok = ok[::3]
        d = ((q[:, None] - self.body[ok][None]) ** 2).sum(2)
        d -= d.min(1, keepdims=True)
        k = np.exp(-d / (2 * wide * wide))
        out = k @ self.full[ok]
        out[:, [b for b in range(24) if b not in among]] = 0
        return out / out.sum(1, keepdims=True)

    def add(self, q, tri, uv, w, out_from=None):
        """w: one bone, or a row of 24 for each point"""
        q, tri = np.asarray(q, float), np.asarray(tri, int)
        if np.isscalar(w):
            one = np.zeros((len(q), 24))
            one[:, w] = 1
            w = one
        elif np.ndim(w) == 1:
            w = np.repeat(np.asarray(w, float)[None], len(q), 0)
        nn = np.zeros_like(q)
        f = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]])
        for k in range(3):
            np.add.at(nn, tri[:, k], f)
        if out_from is not None and (nn * (q - out_from)).sum() < 0:
            tri, nn = tri[:, ::-1], -nn
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        self.parts.append((q, nn, uv, w, tri))

    def metal(self, name, nn_like):
        """A place on the strip of a metal, by how far a point faces up"""
        i = list(METAL).index(name)
        return np.stack([(i * 64 + 6 + 52 * np.clip(nn_like, 0, 1)) / 1024, np.full(len(nn_like), (SHEET - 16) / SHEET)], 1)

    def loft(self, rings, tile, w, u=(0, 1), v=(0, 1), closed=True, out_from=None):
        """Skin over rings of the same number of points, the first is the top"""
        rings = np.asarray(rings, float)
        h, n = rings.shape[:2]
        q = rings.reshape(-1, 3)
        uv = np.zeros((h * n, 2))
        for j in range(h):
            for i in range(n):
                t = i / (n if closed else n - 1)
                uv[j * n + i] = [u[0] + (u[1] - u[0]) * (1 - abs(2 * t - 1) if closed else t), v[0] + (v[1] - v[0]) * j / (h - 1)]
        if tile in METAL:
            y = q[:, 1]
            uv = self.metal(tile, (y - y.min()) / max(np.ptp(y), 1e-6))
        else:
            c = CLOTH.index(tile)
            low = 220 if c > 3 else 252
            uv = np.stack([(c % 4 * 256 + 3 + 250 * uv[:, 0]) / 1024, (c // 4 * 256 + 3 + low * uv[:, 1]) / SHEET], 1)
        tri = []
        for j in range(h - 1):
            for i in range(n if closed else n - 1):
                a, b = j * n + i, j * n + (i + 1) % n
                tri += [[a, a + n, b], [b, a + n, b + n]]
        self.add(q, tri, uv, w, q.mean(0) if out_from is None else out_from)

    def ball(self, at, r, tile, w, n=7, m=5):
        at, r = np.array(at, float), np.broadcast_to(np.array(r, float), 3)
        rings = [[at + r * [np.sin(a) * np.sin(b), np.cos(b), np.cos(a) * np.sin(b)] for a in np.arange(n) / n * 6.2832] for b in np.linspace(0.05, np.pi - 0.05, m)]
        self.loft(rings, tile, w)

    def spike(self, at, way, long, r, tile, w, bend=(0, 0, 0), n=4, flat=1.0, steps=2):
        at, way, bend = np.array(at, float), np.array(way, float), np.array(bend, float)
        way /= np.linalg.norm(way)
        side = np.cross(way, [0, 1, 0] if abs(way[1]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(side, way)
        rings = [[at + way * long * t + bend * t * t + (side * np.cos(a) * flat + up * np.sin(a)) * (r * (1 - t) ** 0.85 + 0.001) for a in np.arange(n) / n * 6.2832] for t in np.linspace(1, 0, steps + 1)]
        self.loft(rings, tile, w)

    def rod(self, a, b, r, tile, w, n=5, r2=None):
        a, b = np.array(a, float), np.array(b, float)
        way = (b - a) / np.linalg.norm(b - a)
        side = np.cross(way, [0, 1, 0] if abs(way[1]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(side, way)
        ring = lambda p, r: [p + (side * np.cos(t) + up * np.sin(t)) * r for t in np.arange(n) / n * 6.2832]
        self.loft([ring(b, 0.001), ring(b, r if r2 is None else r2), ring(a, r), ring(a, 0.001)], tile, w)

    def box(self, at, size, tile, w, lean=0.0):
        x, y, z = np.array(size) / 2
        at = np.array(at, float)
        ring = lambda h, k: [at + np.array(c) * [k, 1, k] + [0, h, lean * h] for c in ((-x, 0, z), (x, 0, z), (x, 0, -z), (-x, 0, -z))]
        self.loft([ring(y, 0.01), ring(y, 1), ring(-y, 1), ring(-y, 0.01)], tile, w)

    def hoop(self, at, r, thick, tile, w, way="z", n=20, a0=0.0, a1=6.2832):
        """A ring that faces the front (z) or lies flat (y)"""
        at = np.array(at, float)
        for i in range(n):
            a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
            p = lambda t: at + (np.array([np.sin(t), np.cos(t), 0]) if way == "z" else np.array([np.sin(t), 0, np.cos(t)])) * r
            self.rod(p(a), p(b), thick, tile, w, 3)

    def chain(self, a, b, sag, tile, w, r=0.013, push=0.04):
        a, b = np.array(a, float), np.array(b, float)
        n = max(4, int((np.linalg.norm(b - a) + sag * 1.6) / (r * 2.4)))
        for i in range(n + 1):
            t = i / n
            c = a + (b - a) * t + [0, -sag * 4 * t * (1 - t), push * 4 * t * (1 - t)]
            self.ball(c, [r * (1.0 if i % 2 else 0.7), r, r * 0.8], tile, w, 4, 3)


CHEST = [0, 1, 2, 3, 8, 12]


def ring(y, rx, rz, z=0.0, n=20, wave=0.0, k=7, a0=0.0, a1=6.2832, closed=True, phase=0.0):
    t = a0 + (a1 - a0) * np.arange(n) / (n if closed else n - 1)
    r = 1 + wave * np.sin(t * k + phase)
    return np.stack([np.sin(t) * rx * r, np.full(n, float(y)), np.cos(t) * rz * r + z], 1)


def legs(q, much=0.85):
    """How a skirt follows the legs: more the lower, each side its own"""
    y, x = q[:, 1], q[:, 0]
    t = np.clip((1.05 - y) / 0.6, 0, 1) * much
    s = np.clip((x + 0.13) / 0.26, 0, 1)
    s = s * s * (3 - 2 * s)
    k = np.clip((0.55 - y) / 0.5, 0, 1) * 0.55
    w = np.zeros((len(q), 24))
    w[:, 0] = 1 - t
    for up, side in ((16, s), (20, 1 - s)):
        w[:, up] = t * side * (1 - k)
        w[:, up + 1] = t * side * k
    return w


def skirt(k, tile, top=1.12, low=0.03, rx=0.23, rz=0.19, flare=1.75, n=24, rag=0.05, wave=0.09, seed=1, v=(0.25, 1), a0=0.0, a1=6.2832, grow=0.0):
    closed = a1 - a0 > 6.2
    ph = seed * 1.7
    rings = []
    for t in np.linspace(0, 1, 7):
        f = 1 + (flare - 1) * t ** 0.8
        q = ring(top + (low - top) * t, rx * f + grow, rz * f * 1.06 + grow, -0.015 - 0.03 * t, n, wave * t, 6, a0, a1, closed, ph)
        if t == 1:
            q[:, 1] += rag * np.random.default_rng(seed).random(n)
        rings.append(q)
    rings = np.array(rings)
    k.loft(rings, tile, legs(rings.reshape(-1, 3)), v=v, closed=closed, out_from=np.array([0, 0.6, 0]))


def trunk(k, tile, wide=1.0):
    rings = np.array([ring(1.63, 0.075 * wide, 0.085, -0.03), ring(1.585, 0.17 * wide, 0.125, -0.025), ring(1.51, 0.232 * wide, 0.165, -0.01), ring(1.38, 0.225 * wide, 0.18, -0.005), ring(1.22, 0.2, 0.17), ring(1.10, 0.215, 0.18)])
    k.loft(rings, tile, k.pull(rings.reshape(-1, 3), CHEST, 0.09), v=(0.0, 0.5))


def sleeves(k, tile, end=0.80, bell=0.16, cuff="gold"):
    for s in (1, -1):
        rings, w = [], []
        up, low, hand = (9, 10, 11) if s > 0 else (13, 14, 15)
        for t in np.linspace(0, 1, 7):
            x = 0.17 + (end - 0.17) * t
            r = 0.115 - 0.03 * np.sin(t * np.pi) + (bell - 0.10) * t ** 2.5
            c = np.array([x * s, 1.52 - 0.10 * t - (r - 0.08) * 0.6 * t, -0.03 - 0.03 * t])
            a = np.arange(12) / 12 * 6.2832
            rings.append(np.stack([np.full(12, c[0]) + 0.05 * t ** 3 * s * np.clip(np.cos(a + np.pi), 0, 1), c[1] + np.cos(a) * r * (1 + 0.35 * t * t), c[2] + np.sin(a) * r * 0.85], 1))
            row = np.zeros(24)
            b = np.clip((x - 0.42) / 0.10, 0, 1)
            a_ = np.clip((x - 0.14) / 0.12, 0, 1)
            row[8 if s > 0 else 12] = 1 - a_
            row[up], row[low] = a_ * (1 - b), a_ * b
            w += [row] * 12
        k.loft(rings, tile, np.array(w), v=(0.35, 1.0), out_from=np.array([0.5 * s, 1.45, -0.05]))


def cowl(k, tile, low=1.42, wide=0.33, deep=0.24, rag=0.04, seed=3, v=(0, 1), n=22):
    """What lies over the shoulders"""
    rings = np.array([ring(1.655, 0.10, 0.11, -0.035, n), ring(1.60, 0.19, 0.155, -0.03, n, 0.03), ring(1.53, wide * 0.88, deep * 0.86, -0.02, n, 0.05), ring(low, wide, deep, -0.01, n, 0.07)])
    rings[-1][:, 1] -= rag * np.random.default_rng(seed).random(n)
    k.loft(rings, tile, k.pull(rings.reshape(-1, 3), [2, 3, 8, 9, 12, 13], 0.10), v=v, out_from=np.array([0, 1.4, 0]))


def hood(k, tile, peak=0.06, open_=0.95, fall=True, trim="gold"):
    """Cloth over the head with the face left out, a rim round it, and a point at the back"""
    n = 15
    c = np.array([0, 1.79, -0.015])
    rings = []
    for b in np.linspace(0.06, 2.45, 8):          # from the crown down
        half = np.pi - (open_ * np.clip((b - 0.75) / 0.35, 0, 1))
        a = np.linspace(np.pi - half, np.pi + half, n)
        r = np.sin(b) * (1 + 0.10 * np.clip(b - 1.7, 0, 1))
        q = np.stack([np.sin(a) * 0.150 * r, np.full(n, np.cos(b) * 0.178), np.cos(a) * 0.178 * r], 1) + c
        q[:, 2] -= np.clip(np.cos(b), 0, 1) ** 2 * peak * 1.2
        q[:, 1] += np.clip(np.cos(b), 0, 1) ** 3 * peak
        rim = np.clip(np.abs(np.arange(n) - (n - 1) / 2) / ((n - 1) / 2), 0, 1) ** 8
        if b > 0.8:
            q[:, 2] += rim * 0.045                # the rim stands forward
        rings.append(q)
    k.loft(rings, tile, HEAD, v=(0, 0.8), closed=False, out_from=c)
    if trim:
        for i in range(2, len(rings) - 1):
            for e in (0, -1):
                k.rod(rings[i][e], rings[i + 1][e], 0.011, trim, HEAD, 3)
        k.rod(rings[2][0], rings[2][-1], 0.011, trim, HEAD, 3)


def belt(k, tile="gold", y=1.12, knot=True):
    r = np.array([ring(y + 0.03, 0.226, 0.19), ring(y - 0.03, 0.236, 0.20)])
    k.loft(r, tile, k.pull(r.reshape(-1, 3), [0, 1], 0.1))
    if knot:
        k.ball([0, y, 0.20], [0.045, 0.045, 0.02], "wax", 0)
        for s, l in ((-0.03, 0.42), (0.035, 0.32)):
            strip_(k, [s, y - 0.03, 0.215], 0.05, l, "red2")


def strip_(k, at, w, l, tile, out=0.10, v=(0, 1)):
    """A flat length of cloth that hangs down the front (or the back, with out < 0) and ends in two points"""
    x, y, z = at
    rows = []
    for t in np.linspace(0, 1, 5):
        rows.append([[x + w * (u - 0.5) * (1 + 0.25 * t), y - l * t - (0.06 * abs(u - 0.5) * 2 if t == 1 else 0), z + out * t] for u in (0, 0.5, 1)])
    rows = np.array(rows)
    k.loft(rows, tile, legs(rows.reshape(-1, 3), 0.6), v=v, closed=False, out_from=np.array([x, y - l / 2, 0]))


def mask(k, tile="pale", eyes="ink", line="gold"):
    """A smooth face with narrow eyes and a gold line down the middle"""
    a = np.linspace(-1.35, 1.35, 9)
    rings = [np.stack([np.sin(a) * 0.112 * np.sin(b) ** 0.7, np.full(9, 1.775 + np.cos(b) * 0.145), 0.01 + np.cos(a) * 0.135 * np.sin(b) ** 0.7], 1) for b in np.linspace(0.12, np.pi - 0.18, 7)]
    k.loft(rings, tile, HEAD, closed=False, out_from=np.array([0, 1.775, 0]))
    for s in (-1, 1):
        k.box([s * 0.045, 1.795, 0.137], [0.05, 0.02, 0.03], eyes, HEAD)
    k.box([0, 1.735, 0.146], [0.012, 0.13, 0.012], line, HEAD)


def thorns(k, tile="dark", n=11, r=0.15, y=1.87, long=0.17):
    k.hoop([0, y, -0.02], r, 0.014, tile, HEAD, "y", 14)
    k.hoop([0, y + 0.03, -0.02], r * 1.03, 0.009, "gold", HEAD, "y", 14)
    for i in range(n):
        a = i / n * 6.2832
        l = long * [1.0, 0.55, 0.8][i % 3] * (1.25 if np.cos(a) > 0.3 else 1)
        k.spike([np.sin(a) * r, y, np.cos(a) * r - 0.02], [np.sin(a) * 0.42, 1, np.cos(a) * 0.42], l, 0.026, tile if i % 3 else "gold", HEAD, bend=[np.sin(a) * -0.02, 0, np.cos(a) * -0.02])


def halo(k, r=0.27, rays=16, tile="gold"):
    """A gilded ring behind the head, with rays"""
    at = np.array([0, 1.86, -0.17])
    k.hoop(at, r, 0.012, tile, HEAD, "z", 26)
    k.hoop(at, r * 0.8, 0.007, tile, HEAD, "z", 22)
    for i in range(rays):
        a = i / rays * 6.2832
        d = np.array([np.sin(a), np.cos(a), 0])
        k.spike(at + d * r, d, 0.13 if i % 4 == 0 else 0.065, 0.016, tile, HEAD, n=3, steps=1)


def plates(k, tile="silver", spikes=5, s=1.0):
    """Shoulders of metal, one plate over the next"""
    for x in (1, -1):
        w = np.zeros(24)
        w[[3, 8 if x > 0 else 12, 9 if x > 0 else 13]] = [0.3, 0.3, 0.4]
        for i in range(3):
            c = np.array([x * (0.235 + 0.045 * i), 1.575 - 0.035 * i, -0.03])
            a = np.linspace(0, np.pi, 8)
            rings = [np.stack([c[0] + x * np.sin(b) * 0.10 * s * np.ones(8) + x * 0.0, c[1] + np.sin(a) * np.cos(b) * 0.095 * s - 0.045 * np.sin(b), c[2] + np.cos(a) * 0.135 * s * (0.75 + 0.25 * np.cos(b))], 1) for b in np.linspace(0.1, 1.45, 4)]
            k.loft(rings, tile if i % 2 == 0 else "dark", w, closed=False, out_from=c - [x * 0.1, 0.1, 0])
        for i in range(spikes):
            k.spike([x * (0.26 + 0.012 * i), 1.645 - 0.008 * i, 0.075 - 0.055 * i], [x * 0.55, 1, -0.25 - 0.1 * i], (0.20 - 0.022 * i) * s, 0.024, tile, w, bend=[x * 0.04, 0, -0.03])


def chains(k, n=3, tile="silver", pearl=None):
    w = np.zeros(24)
    w[2], w[3] = 0.5, 0.5
    for i in range(n):
        k.chain([-0.15 - 0.012 * i, 1.58 - 0.02 * i, 0.12], [0.15 + 0.012 * i, 1.58 - 0.02 * i, 0.12], 0.10 + 0.075 * i, pearl if pearl and i % 2 else tile, w, 0.013 + 0.002 * (i % 2), 0.075)
    k.ball([0, 1.58 - 0.02 * n - 0.11 - 0.075 * (n - 1), 0.205], [0.04, 0.05, 0.016], "gold", w, 6, 5)
    k.ball([0, 1.58 - 0.02 * n - 0.11 - 0.075 * (n - 1), 0.218], [0.018, 0.024, 0.012], "wax", w, 5, 4)


def cape(k, tile, wide=0.36, low=0.10, seed=5, v=(0, 1)):
    rings = []
    for t in np.linspace(0, 1, 8):
        n = 11
        a = np.linspace(np.pi * 0.52, np.pi * 1.48, n)
        q = np.stack([np.sin(a) * (0.23 + (wide - 0.23) * t ** 0.7) * (1 + 0.06 * t * np.sin(np.arange(n) * 2.1)), np.full(n, 1.56 + (low - 1.56) * t), np.cos(a) * (0.17 + 0.16 * t) - 0.05 - 0.04 * t], 1)
        if t == 1:
            q[:, 1] += np.random.default_rng(seed).random(n) * 0.12
        rings.append(q)
    q = np.array(rings).reshape(-1, 3)
    w = np.where((q[:, 1] > 1.15)[:, None], k.pull(q, [1, 2, 3], 0.12), legs(q, 0.5))
    k.loft(rings, tile, w, v=v, closed=False, out_from=np.array([0, 0.8, 0.1]))


def gauntlet(k, tile="dark"):
    """Fingers of metal, and rings up the arm"""
    for s, h, f in ((1, HAND_L, 10), (-1, HAND_R, 14)):
        for i in range(3):
            c = [s * (0.62 + 0.05 * i), 1.45 - 0.012 * i, -0.06]
            k.rod(np.array(c) - [0.018, 0, 0], np.array(c) + [0.018, 0, 0], 0.062 - 0.004 * i, tile if i % 2 else "silver", f, 7)
        for i in range(4):
            k.spike([s * 0.88, 1.405, -0.105 + 0.033 * i], [s, -0.25, 0.05 * (i - 1.5)], 0.13, 0.014, "silver", h, n=3)


# ---------------------------------------------------------------- the people. held: what they carry, drawn where their hands are when they stand

def saint(k):
    trunk(k, "white2")
    skirt(k, "white", seed=1)
    skirt(k, "red", top=1.10, low=0.16, a0=-0.55, a1=3.6, grow=0.022, seed=2, rag=0.09, n=20)
    sleeves(k, "white", bell=0.17)
    cowl(k, "white2", rag=0.05)
    hood(k, "white2", peak=0.07)
    thorns(k, long=0.23, n=13)
    chains(k, 4, "silver", "gold")
    belt(k, "dark")
    gauntlet(k)


def widow(k):
    trunk(k, "black2")
    skirt(k, "black", seed=4, flare=1.95, rag=0.08)
    sleeves(k, "black", bell=0.2)
    cowl(k, "black2", low=1.36, wide=0.35, rag=0.12, seed=8)
    hood(k, "black2", peak=0.10, trim="silver")
    mask(k, "pale", "ink", "wax")
    halo(k, 0.23, 12, "silver")
    chains(k, 3, "bone", "silver")
    belt(k, "wax")


def cardinal(k):
    trunk(k, "red2", 1.05)
    skirt(k, "red", seed=6, flare=1.7, rag=0.02)
    sleeves(k, "red", bell=0.18)
    cowl(k, "white2", low=1.30, wide=0.40, deep=0.29, rag=0.03, seed=9, v=(0, 1))
    chains(k, 4, "gold", "bone")
    belt(k, "gold")
    strip_(k, [0, 1.6, 0.19], 0.16, 1.2, "white", 0.12)
    # a mitre in two horns, with a star, and cloth down the neck
    for z in (0.085, -0.115):
        rows = [[[x * (0.135 - 0.02 * t) * (1 - t ** 3), 1.84 + 0.36 * t, z * (1 - 0.55 * t) - 0.01] for x in (-1, -0.5, 0, 0.5, 1)] for t in (1, 0.75, 0.5, 0.25, 0)]
        k.loft(rows, "white2", HEAD, closed=False, out_from=np.array([0, 2.0, 0]))
    for s in (-1, 1):
        rows = [[[s * (0.135 - 0.02 * t) * (1 - t ** 3), 1.84 + 0.36 * t, zz * (1 - 0.55 * t) - 0.01] for zz in (0.085, -0.115)] for t in (0.75, 0.5, 0.25, 0)]
        k.loft(rows, "red2", HEAD, closed=False, out_from=np.array([0, 2.0, 0]))
    k.hoop([0, 1.85, -0.02], 0.14, 0.02, "gold", HEAD, "y", 14)
    for d in ([0, 1, 0], [0, -1, 0], [1, 0, 0], [-1, 0, 0]):
        k.spike([0, 2.0, 0.065], d, 0.085, 0.02, "gold", HEAD, n=4, steps=1)
    mask(k, "gold", "ink", "dark")
    for s in (-1, 1):
        k.rod([s * 0.11, 1.80, -0.09], [s * 0.13, 1.50, -0.16], 0.03, "red2", HEAD, 4)


def clerk(k):
    trunk(k, "black2")
    skirt(k, "black", seed=11, flare=1.35, rag=0.02, top=1.14)
    skirt(k, "grey", top=1.13, low=0.35, a0=0.7, a1=5.58, grow=0.03, seed=12, rag=0.1, n=20, flare=1.7)
    sleeves(k, "black", end=0.76, bell=0.115)
    cape(k, "black2", 0.30, 0.55, 13)
    mask(k, "pale", "ink", "gold")
    belt(k, "silver", knot=False)
    for s in (-1, 1):                         # a collar that hides the jaw, a hat as tall as a career
        rows = [[[s * (0.03 + 0.10 * u), 1.60 + 0.17 * u * (1 - t) + 0.02, 0.13 - 0.16 * u + 0.015 * (1 - t)] for u in (0, 0.5, 1)] for t in (0, 1)]
        k.loft(rows, "white2", 3, closed=False, out_from=np.array([0, 1.6, -0.1]))
    k.rod([0, 1.875, -0.02], [0, 1.895, -0.02], 0.225, "ink", HEAD, 14)
    k.rod([0, 1.89, -0.02], [0, 2.20, -0.05], 0.13, "ink", HEAD, 12, 0.15)
    k.rod([0, 1.90, -0.02], [0, 1.945, -0.024], 0.136, "wax", HEAD, 12)
    k.spike([0.13, 1.94, 0.03], [0.5, 1, -0.3], 0.30, 0.03, "bone", HEAD, bend=[0.02, 0, -0.10], flat=0.3)
    chains(k, 2, "gold")
    strip_(k, [0, 1.56, 0.185], 0.07, 0.42, "red2", 0.0)
    for i in range(3):                        # letters under the belt
        k.box([-0.13 + 0.035 * i, 1.09 - 0.02 * i, 0.21], [0.075, 0.13, 0.012], "paper" if i % 2 == 0 else "wax", 0)


def pilgrim(k):
    trunk(k, "sack")
    skirt(k, "grey", seed=15, flare=1.6, rag=0.16)
    skirt(k, "sack", top=1.12, low=0.42, grow=0.022, seed=16, rag=0.2, v=(0.2, 1), flare=1.6)
    sleeves(k, "grey", end=0.74, bell=0.15)
    cowl(k, "sack", low=1.33, wide=0.36, rag=0.16, seed=17)
    hood(k, "sack", peak=0.12, trim=None)
    cape(k, "grey", 0.36, 0.30, 18)
    belt(k, "wood")
    chains(k, 2, "bone")
    for s in (-1, 1):                         # horns, and candles that have burned down on the shoulders
        pts = [np.array([s * 0.10, 1.90, 0.02]), np.array([s * 0.22, 1.99, 0.0]), np.array([s * 0.28, 2.13, 0.02]), np.array([s * 0.23, 2.27, 0.06])]
        for a, b, r, r2 in zip(pts, pts[1:], (0.035, 0.028, 0.02), (0.028, 0.02, 0.004)):
            k.rod(a, b, r, "bone", HEAD, 6, r2)
        for i in range(3):
            c, h = [s * (0.17 + 0.05 * i), 1.60 - 0.02 * i, -0.03 + 0.04 * (i % 2)], 0.13 - 0.03 * i
            k.rod(c, [c[0], c[1] + h, c[2]], 0.022, "pale", 3, 5, 0.017)
            k.spike([c[0], c[1] + h, c[2]], [0, 1, 0], 0.05, 0.013, "glow", 3, n=4, steps=1)
    k.box([0, 1.40, -0.27], [0.34, 0.38, 0.18], "wood", 2)
    for i in range(4):
        k.rod([-0.14 + 0.09 * i, 1.55, -0.27], [-0.17 + 0.11 * i, 1.80 + 0.07 * (i % 2), -0.29], 0.032, "paper", 2, 6)


def knight(k):
    trunk(k, "white2", 1.08)
    skirt(k, "white", seed=21, flare=1.55, rag=0.06)
    skirt(k, "red", top=1.10, low=0.22, a0=-0.62, a1=0.62, grow=0.03, seed=22, rag=0.05, n=9)
    skirt(k, "red", top=1.10, low=0.22, a0=2.5, a1=3.8, grow=0.03, seed=23, rag=0.05, n=9)
    sleeves(k, "white2", end=0.70, bell=0.11)
    cape(k, "red", 0.42, 0.06, 24)
    plates(k, "silver", 5, 1.15)
    gauntlet(k, "dark")
    mask(k, "silver", "ink", "gold")
    k.ball([0, 1.80, -0.02], [0.135, 0.165, 0.15], "silver", HEAD, 12, 7)
    for i in range(5):                        # a crest of blades
        k.spike([0, 1.93 - 0.03 * i * i / 4, 0.06 - 0.05 * i], [0, 1, -0.25 * i], 0.24 - 0.02 * i, 0.03, "silver" if i % 2 else "gold", HEAD, flat=0.3)
    chains(k, 4, "silver", "gold")
    belt(k, "gold", knot=False)
    for i in range(9):
        a = (i / 8 - 0.5) * 2.4
        k.box([np.sin(a) * 0.232, 1.06, np.cos(a) * 0.195], [0.05, 0.09, 0.02], "silver" if i % 2 else "dark", 0)


def book(k, at):
    k.box(at + [0, 0.0, 0.03], [0.26, 0.045, 0.19], "wax", HAND_R)
    k.box(at + [0, 0.028, 0.03], [0.235, 0.03, 0.17], "paper", HAND_R)


def lantern(k, at):
    k.hoop(at + [0, -0.03, 0.02], 0.035, 0.008, "gold", HAND_L, "z", 8)
    c = at + [0, -0.20, 0.02]
    k.rod(c, c + [0, 0.13, 0], 0.045, "glow", HAND_L, 6, 0.055)
    k.rod(c + [0, 0.13, 0], c + [0, 0.18, 0], 0.075, "gold", HAND_L, 6, 0.01)
    k.rod(c - [0, 0.03, 0], c, 0.035, "gold", HAND_L, 6, 0.065)
    for i in range(6):
        a = i / 6 * 6.2832
        k.rod(c + [np.sin(a) * 0.058, 0, np.cos(a) * 0.058], c + [np.sin(a) * 0.062, 0.13, np.cos(a) * 0.062], 0.006, "gold", HAND_L, 3)


def crozier(k, at):
    foot, top = at * [1, 0, 1] + [0, 0.05, 0], at * [1, 0, 1] + [0, 2.05, 0]
    k.rod(foot, top, 0.018, "gold", HAND_R, 6)
    for i in range(3):
        k.ball(top - [0, 0.09 * i, 0], 0.034 - 0.004 * i, "gold" if i % 2 == 0 else "wax", HAND_R, 7, 5)
    c = top + [0, 0.20, 0]
    k.hoop(c, 0.15, 0.014, "gold", HAND_R, "z", 18)
    for d in ([0, 1, 0], [0, -1, 0], [1, 0, 0], [-1, 0, 0]):
        k.spike(c, d, 0.22, 0.026, "silver", HAND_R, n=4, steps=2)
    k.ball(c, 0.035, "wax", HAND_R, 6, 5)


def staff(k, at):
    foot, top = at * [1, 0, 1] + [0, 0.05, 0], at * [1, 0, 1] + [0, 1.75, 0]
    k.rod(foot, top, 0.02, "wood", HAND_R, 5, 0.026)
    for s in (-1, 1):
        k.spike(top - [0, 0.03, 0], [s * 0.8, 1, 0], 0.22, 0.02, "wood", HAND_R, bend=[-s * 0.06, 0.05, 0])
    k.chain(top + [0.02, -0.05, 0.02], top + [0.04, -0.30, 0.03], 0.0, "silver", HAND_R, 0.01, 0.0)
    k.ball(top + [0.04, -0.33, 0.03], [0.03, 0.04, 0.03], "glow", HAND_R, 6, 4)


def sword(k, at):
    """Point down, both hands on it"""
    c = at * [0, 1, 1]
    k.rod(c + [0, -0.10, 0.02], c + [0, 0.13, 0.02], 0.02, "ink", HAND_R, 6)
    k.ball(c + [0, 0.15, 0.02], 0.032, "gold", HAND_R, 6, 5)
    k.box(c + [0, -0.11, 0.02], [0.30, 0.035, 0.04], "gold", HAND_R)
    k.spike(c + [0, -0.12, 0.02], [0, -1, 0], 0.94, 0.045, "silver", HAND_R, n=4, flat=0.3, steps=3)


# where the right and the left hand are when they stand, and what is in them
FOLD_R, FOLD_L = [-0.05, 1.17, 0.27], [0.06, 1.13, 0.26]
KINDS = [(saint, FOLD_R, FOLD_L, None), (widow, [-0.08, 1.15, 0.25], [0.24, 1.22, 0.32], lantern), (cardinal, [-0.36, 1.22, 0.24], [0.10, 1.15, 0.26], crozier),
         (clerk, [-0.06, 1.16, 0.27], [0.10, 1.16, 0.26], book), (pilgrim, [-0.33, 1.18, 0.27], [0.12, 1.12, 0.25], staff), (knight, [-0.03, 1.08, 0.27], [0.04, 1.02, 0.27], sword)]


def moves(hero, right, left, free):
    """Standing, talking (with the hand that is free) and walking"""
    still = foes.Pose(np.repeat(np.eye(3)[None], 24, 0), foes.REST[0].copy())
    away = lambda p, r, l: p.reach(13, np.array(r, float), [-1, -0.9, -0.5]).reach(9, np.array(l, float), [1, -0.9, -0.5])

    def stand(t, r=right, l=left, look=0.0, nod=0.0, lean=0.0):
        p = still.copy()
        p.hips = p.hips + [0.008 * np.sin(t), -0.012 + 0.004 * np.sin(t * 2), 0]
        p.turn("Spine02", 2 + np.sin(t) + lean, 2.5 * np.sin(t))
        p.turn("Head", 6 + nod, look)
        lift = np.array([0, 0.008 * np.sin(t), 0.0])
        return away(p, np.array(r) + lift, np.array(l) + lift)
    idle = [stand(6.2832 * i / 60, look=9 * np.sin(6.2832 * i / 60 + 1)) for i in range(60)]
    talk = []
    for i in range(80):
        t = i / 80
        k = foes.soft(np.clip(min(t, 1 - t) * 6, 0, 1))
        hand = np.array([0.26 if free == "l" else -0.26, 1.34, 0.36]) + [0.05 * np.sin(t * 31), 0.05 * np.sin(t * 25 + 1), 0.03 * np.sin(t * 19)]
        r, l = np.array(right, float), np.array(left, float)
        if free == "l":
            l = l * (1 - k) + hand * k
        else:
            r = r * (1 - k) + hand * k
        talk.append(stand(6.2832 * t, r, l, 7 * np.sin(t * 12), 4 * np.sin(t * 38) * k, 2 * k))
    walk = []
    for i, w in enumerate(hero("walk")):
        p = foes.mix(still, w, 0.62)              # half his stride: nobody here is in a hurry
        for b in (1, 2, 3, 8, 12, *range(4, 8), *range(9, 12), *range(13, 16)):
            p.r[b] = still.r[b]
        a = 6.2832 * i / 40
        p.turn("Spine02", 5, 4 * np.sin(a))
        p.turn("Head", 3, -4 * np.sin(a))
        at = p.hips - still.hips
        sway = np.array([0, 0.012 * np.sin(a * 2), 0.015 * np.sin(a)]) + at
        walk.append(away(p, np.array(right) + sway + [0, 0, 0.03], np.array(left) + sway + [0, 0, 0.03]))
    return {"idle": idle, "talk": talk, "walk": walk}


def main():
    raw = sys.argv[2]
    os.makedirs(raw, exist_ok=True)
    p, j, w, full, more = wear.read(sys.argv[1])
    n = len(p)
    normal = np.frombuffer(more.read(n * 12), np.float32).reshape(-1, 3)
    uv = np.frombuffer(more.read(n * 8), np.float32).reshape(-1, 2)
    tris = np.frombuffer(more.read(int(np.frombuffer(more.read(4), np.int32)[0]) * 4), np.int32).reshape(-1, 3)
    count = int(np.frombuffer(more.read(4), np.int32)[0])
    rows = np.frombuffer(more.read(count * 24 * 48), np.float32).reshape(count, 24, 3, 4).astype(float)
    info = json.loads(more.read())
    rest = np.zeros((24, 3))
    rest[0] = [0, 1.0, -0.04]
    for b in range(1, 24):
        up = foes.PARENT[b]
        if foes.BONES[b] in ("Spine", "head_end", "headfront"):
            rest[b] = [0, 1.469, -0.066] if b == 3 else rest[up] + [0, 0.1, 0]
            continue
        a, y = rows[:, b, :, :3] - rows[:, up, :, :3], rows[:, up, :, 3] - rows[:, b, :, 3]
        rest[b] = np.linalg.lstsq(a.reshape(-1, 3), y.ravel(), rcond=None)[0]
    foes.REST = rest
    hero = foes.Hero(rows, info)
    skin = foes.dyed(Image.open(os.path.join(wear.ART, "hero.webp")), (0.5, 0.45, 0.45))
    whole = Image.new("RGBA", (1024, SKIN + SHEET))
    whole.paste(skin, (0, 0))
    whole.paste(Image.fromarray(sheet()), (0, SKIN))
    whole.save(os.path.join(wear.ART, "folk.webp"), quality=92, alpha_quality=100, exact=True)
    share = SKIN / (SKIN + SHEET)
    bare = np.isin(full.argmax(1), [4, 5, 6, 7, 11, 14, 15, 10, 17, 18, 19, 21, 22, 23])      # what shows of the body: head, hands, feet
    keep = tris[bare[tris].all(1)]
    # nobody looks at them closer than the camera does, so points within 16 mm of each other become one
    cell = np.concatenate([np.round(p / 0.016), np.round(uv * 24)], 1)
    _, first_of, same = np.unique(cell, axis=0, return_index=True, return_inverse=True)
    keep = first_of[same.reshape(-1)][keep]
    keep = keep[(keep[:, 0] != keep[:, 1]) & (keep[:, 1] != keep[:, 2]) & (keep[:, 0] != keep[:, 2])]
    keep = keep[np.unique(np.sort(keep, 1), axis=0, return_index=True)[1]]
    print(len(keep), "triangles of the hero")
    used, inv = np.unique(keep, return_inverse=True)
    for i, (dress, right, left, held) in enumerate(KINDS):
        kit = Kit(p, full)
        dress(kit)
        clips = moves(hero, right, left, "r" if held in (None, lantern) else "l")
        first_ = clips["idle"][0]
        if held:                                      # drawn in the standing hand, then taken back to the body at rest
            was = len(kit.parts)
            bone = HAND_L if held == lantern else HAND_R
            at = first_.joints()[bone] + first_.r[bone] @ (np.array([0.07 if bone == HAND_L else -0.07, -0.01, 0.0]))
            held(kit, at)
            m = first_.rows()[bone]
            for q in range(was, len(kit.parts)):
                a, nn, *others = kit.parts[q]
                kit.parts[q] = ((a - m[:, 3]) @ m[:, :3], nn @ m[:, :3], *others)
        P, N, U, W, I, at0 = [p[used]], [normal[used]], [uv[used] * [1, share]], [full[used]], [inv.reshape(-1, 3)], len(used)
        for q, nn, uu, ww, tri in kit.parts:
            P.append(q)
            N.append(nn)
            U.append(uu * [1, 1 - share] + [0, share])
            W.append(ww)
            I.append(tri[:, ::-1] + at0)
            at0 += len(q)
        P, N, U, W, I = (np.concatenate(x) for x in (P, N, U, W, I))
        top = np.argsort(-W, axis=1)[:, :4]
        b = np.take_along_axis(W, top, 1)
        b = np.round(b / b.sum(1, keepdims=True) * 255)
        b[:, 0] += 255 - b.sum(1)
        out, touch, at, first = [], [], {}, 0
        feet = np.isin(full.argmax(1), [18, 19, 22, 23])
        for name, poses in clips.items():
            for pose in poses:
                m = pose.rows()
                low = ((full[feet] @ m[:, 1, :3]) * p[feet]).sum(1) + full[feet] @ m[:, 1, 3]
                m[:, 1, 3] -= low.min()
                out.append(m)
                touch.append([])
            at[name] = [first, len(poses), 1]
            first += len(poses)
        kind = "folk-%d" % i
        wear.write(raw, kind, [P, N, U, top, b, I, np.array(out, np.float32)])
        json.dump({"kind": kind, "clips": at, "touch": touch, "points": len(P), "faces": len(I), "bones": 24, "rows": len(out), "high": round(float(np.ptp(P[:, 1])), 3)}, open(os.path.join(raw, kind + ".json"), "w"))
        print(kind, dress.__name__, len(P), "points", len(I), "triangles")


if __name__ == "__main__":
    main()
