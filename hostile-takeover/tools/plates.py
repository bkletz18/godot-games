"""Draws assets/art/ground_plate_h.png: the broken plates of the ground, metres across, black for the lowest bed and white for the highest shelf.
Angular pieces, as stone breaks; neighbours lie on a few common levels, so they join into shelves with steps between them, and thin cracks part pieces of one level. Seamless.
python3 tools/plates.py"""
import numpy as np
from PIL import Image, ImageFilter

ART = "assets/art/"
N = 2048
CELLS = 16
LEVELS = np.array([0.0, 0.0, 0.42, 0.42, 0.74, 1.0], dtype=np.float32)
rng = np.random.default_rng(11)


def waves(n: int, power: float, seed: int) -> np.ndarray:
    """Smooth seamless noise, 0..1, from a few waves that fit the picture whole times"""
    r = np.random.default_rng(seed)
    y, x = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    out = np.zeros((N, N), np.float32)
    for _ in range(14):
        fx, fy = r.integers(-n, n + 1, 2)
        out += (np.sin(2 * np.pi * (fx * x + fy * y) + r.random() * 6.283) / (1 + np.hypot(fx, fy)) ** power).astype(np.float32)
    return (out - out.min()) / (out.max() - out.min())


rock = np.asarray(Image.open(ART + "ground_rock_h.png").convert("L").resize((N, N)).filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) / 255.0
fray = 0.16
y, x = np.meshgrid(np.arange(N, dtype=np.float32) * CELLS / N, np.arange(N, dtype=np.float32) * CELLS / N, indexing="ij")
x = (x + (waves(9, 0.4, 1) - 0.5) * 0.45 + (rock - 0.5) * fray) % CELLS
y = (y + (waves(9, 0.4, 2) - 0.5) * 0.45 + (np.roll(rock, 700, 1) - 0.5) * fray) % CELLS
seeds = rng.random((CELLS, CELLS, 2)).astype(np.float32) * 0.9 + 0.05
broad = waves(3, 0.6, 3)
rank = np.array([[broad[int((j + 0.5) * N / CELLS), int((i + 0.5) * N / CELLS)] + rng.normal() * 0.30 for i in range(CELLS)] for j in range(CELLS)])
order = rank.ravel().argsort().argsort().reshape(rank.shape) / rank.size
level = LEVELS[(order * len(LEVELS)).astype(int)]

ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
one = np.full((N, N), 9.0, np.float32)
two = one.copy()
high = np.zeros((N, N), np.float32)
for dy in range(-2, 3):
    for dx in range(-2, 3):
        cx, cy = ix + dx, iy + dy
        s = seeds[cy % CELLS, cx % CELLS]
        d = np.hypot(cx + s[..., 0] - x, cy + s[..., 1] - y)
        near = d < one
        two = np.where(near, one, np.minimum(two, d))
        high = np.where(near, level[cy % CELLS, cx % CELLS], high)
        one = np.where(near, d, one)
crack = np.clip((two - one) / 0.035, 0, 1)                # 1 inside a piece, 0 where two meet
high = np.maximum(high - (1 - crack) * 0.30, 0)
im = Image.fromarray((high * 255).astype(np.uint8))
wide = Image.new("L", (N + 32, N + 32))
for oy in (-N, 0, N):
    for ox in (-N, 0, N):
        wide.paste(im, (16 + ox, 16 + oy))
wide.filter(ImageFilter.GaussianBlur(1.1)).crop((16, 16, N + 16, N + 16)).save(ART + "ground_plate_h.png")
