# Paints assets/models/atlas.png (picture, alpha = holes) and glow.png (own light, alpha under 1 = company paint) for the 3D buildings,
# and assets/models/tiles.json, which says where each tile lies (only models_bake.gd reads it).
# Special pieces (windows, gates, racks, screens) are cut out of the old building pictures and pulled straight.
# Run from the project folder: python3 test/models_atlas.py
import json
import numpy as np
from PIL import Image

W, H = 1024, 1024
rng = np.random.default_rng(5)
tiles = {}          # name -> (rgb float 0..1, alpha, glow rgb, paint)
C = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def noise(h, w, cells, seed=0):
	"""smooth noise 0..1 that repeats at the edges"""
	r = np.random.default_rng(seed + cells * 77)
	g = r.random((cells, cells))
	y = np.arange(h) / h * cells
	x = np.arange(w) / w * cells
	y0, x0 = y.astype(int), x.astype(int)
	fy, fx = (y - y0)[:, None], (x - x0)[None, :]
	fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
	a, b = g[y0 % cells][:, x0 % cells], g[y0 % cells][:, (x0 + 1) % cells]
	c, d = g[(y0 + 1) % cells][:, x0 % cells], g[(y0 + 1) % cells][:, (x0 + 1) % cells]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def put(name, rgb, alpha=None, glow=None, paint=None):
	h, w = rgb.shape[:2]
	tiles[name] = [np.clip(rgb, 0, 1), np.ones((h, w)) if alpha is None else alpha, np.zeros((h, w, 3)) if glow is None else np.clip(glow, 0, 1), np.zeros((h, w)) if paint is None else paint]


def flat(h, w, c):
	return np.ones((h, w, 1)) * C(c)


def grime(a, seed, grain=0.16, rust=0.0, streak=0.12):
	"""grain, soft dirt, long streaks down and flecks of rust, in steps like pixel art"""
	h, w = a.shape[:2]
	r = np.random.default_rng(seed)
	k = 1 + (r.random((h, w)) - 0.5) * grain + (noise(h, w, 4, seed) - 0.5) * 0.35 + (np.repeat(noise(1, w, 16, seed + 3)[:1], h, 0) - 0.5) * streak * 2
	a = a * (np.round(k * 9) / 9)[..., None]
	if rust > 0:
		m = (noise(h, w, 5, seed + 9) * 0.6 + noise(h, w, 16, seed + 11) * 0.5 + r.random((h, w)) * 0.25) > (1.0 - rust)
		a = np.where(m[..., None], a * 0.35 + C('7a3f14') * (0.35 + 0.5 * r.random((h, w)))[..., None], a)
	return a


def ribs(name, base, seed, h=64, w=64, period=8, rust=0.05, side=False):
	b = C(base) * 0.82
	prof = np.array([0.42, 0.80, 1.35, 1.12, 1.0, 0.92, 0.74, 0.50])
	if period == 6:
		prof = np.array([0.42, 0.9, 1.4, 1.05, 0.9, 0.55])
	n = (h if side else w)
	k = prof[np.arange(n) % period]
	a = np.ones((h, w, 1)) * b * (k[:, None, None] if side else k[None, :, None])
	put(name, grime(a, seed, rust=rust))


def cut(name, pic, tl, tr, br, bl, w, h, heat=1.0, gain=1.0):
	im = np.asarray(Image.open('assets/art/build_%s.png' % pic).convert('RGBA')).astype(float) / 255
	u = (np.arange(w) + 0.5)[None, :] / w
	v = (np.arange(h) + 0.5)[:, None] / h
	q = [np.array(p, float) for p in (tl, tr, br, bl)]
	p = (q[0] * ((1 - u) * (1 - v))[..., None] + q[1] * (u * (1 - v))[..., None] + q[2] * (u * v)[..., None] + q[3] * ((1 - u) * v)[..., None])
	x = np.clip(np.floor(p[..., 0]).astype(int), 0, im.shape[1] - 1)
	y = np.clip(np.floor(p[..., 1]).astype(int), 0, im.shape[0] - 1)
	c = im[y, x]
	rgb = c[..., :3] * gain * (c[..., 3:] > 0.5)
	# since 5.3 lamps and screens are amber or cold white: what the old pictures have in violet (the Land's) turns gold, what they have in teal (the player's) turns white
	r_, g_, b_ = rgb[..., 0], rgb[..., 1], rgb[..., 2]
	hi = rgb.max(-1, keepdims=True)
	violet = ((b_ > g_ * 1.2) & (r_ > g_ * 1.05) & (hi[..., 0] > 0.25))[..., None]
	teal = ((g_ > r_ * 1.35) & (b_ > r_ * 1.25) & (np.abs(g_ - b_) < 0.25) & (hi[..., 0] > 0.25))[..., None]
	rgb = np.where(violet, hi * np.array([1.0, 0.78, 0.42]), rgb)
	rgb = np.where(teal, hi * np.array([0.82, 0.92, 1.0]), rgb)
	put(name, rgb, None, warm(rgb) * heat)
	return tiles[name]


def ss(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def warm(rgb):
	"""which pixels shine by themselves: strong colour or near white, the same rule as sprite.gdshader"""
	hi, lo = rgb.max(-1), rgb.min(-1)
	hot = ss(0.30, 0.58, hi - lo) * ss(0.40, 0.8, hi) + ss(0.62, 0.9, lo) * 0.8
	return rgb * hot[..., None]


def rect(a, x, y, w, h, c):
	a[y:y + h, x:x + w] = C(c) if isinstance(c, str) else c


# ---- plain sheets, 32 pixels a metre
ribs('rib', '272f3f', 1)
ribs('ribdark', '1c222e', 2, rust=0.1)
ribs('ribblue', '26406a', 3, rust=0.05)
ribs('ribred', '7a2b22', 4, rust=0.08)
ribs('ribgrey', '565a62', 5, rust=0.1)
ribs('roofrib', '3f475a', 6, period=6, rust=0.05, side=True)
ribs('shutter', '3f434d', 7, period=6, rust=0.08, side=True)


def plates(name, base, seed, step=32, rust=0.06, light=1.0, h=64, w=64):
	a = grime(flat(h, w, base) * light * 0.84, seed, grain=0.2, rust=rust)
	r = np.random.default_rng(seed)
	for y in range(0, h, step):
		off = 0 if (y // step) % 2 == 0 else step // 2
		for x in range(0, w, step):
			for j in range(step):
				for i in range(step):
					X, Y = (x + i + off) % w, y + j
					if i == 0 or j == 0:
						a[Y, X] *= 0.32
					elif i == 1 or j == 1:
						a[Y, X] = a[Y, X] * 1.45 + 0.02
					elif i == step - 1 or j == step - 1:
						a[Y, X] *= 0.7
					elif (i in (4, step - 4)) and (j in (4, step - 4)):
						a[Y, X] = a[Y, X] * 1.6 + 0.05
			k = 0.86 + 0.3 * r.random()
			for j in range(1, step):
				for i in range(1, step):
					a[y + j, (x + i + off) % w] *= k
	put(name, a)


plates('plate', '2a2e38', 11, 32)
plates('plateroof', '474b58', 12, 32, rust=0.06)
plates('platefine', '3b3f4b', 13, 16, rust=0.1)
plates('concrete', '46474c', 14, 32, rust=0.04)
plates('bunker', '3a3c43', 15, 64, rust=0.05)
put('slab', grime(flat(64, 64, '26282e'), 16, grain=0.3, rust=0.06))
put('floor', grime(flat(64, 64, '6e4d2c'), 17, grain=0.25, rust=0.05))
put('dark', grime(flat(32, 32, '0b0c10'), 18, grain=0.3))
put('beam', grime(flat(32, 32, '262a33'), 19, grain=0.2, rust=0.16))
put('beamrust', grime(flat(32, 32, '9a5c18'), 20, grain=0.3, rust=0.12))
put('orange', grime(flat(32, 32, 'd2780f'), 21, grain=0.2, rust=0.12))
put('steelflat', grime(flat(32, 32, '777880'), 22, grain=0.12, rust=0.05))
put('red', grime(flat(16, 16, 'a02a1c'), 23))
put('wood', grime(flat(32, 32, '6b5238'), 24, grain=0.25))
t = tiles['wood'][0]
t[::8] *= 0.4
t[1::8] *= 1.35


# ---- round things: u runs across the side you see, so the shine is painted once
def round_(name, base, w, h, seed, rust=0.05, band=0, shine=1.0):
	x = (np.arange(w) + 0.5) / w
	k = 0.30 + 0.75 * np.exp(-((x - 0.36) / 0.26) ** 2) + shine * 0.9 * np.exp(-((x - 0.29) / 0.05) ** 2) + 0.12 * np.exp(-((x - 0.9) / 0.06) ** 2)
	k[0] = k[-1] = 0.15
	a = np.ones((h, w, 1)) * C(base) * k[None, :, None]
	a = grime(a, seed, grain=0.12, rust=rust, streak=0.06)
	if band:
		a[::band] *= 0.35
		a[1::band] = a[1::band] * 1.5 + 0.02
	put(name, a)


round_('tank', '85878e', 48, 64, 31, band=0, rust=0.02)
round_('tankband', '6f7076', 48, 64, 32, band=16, rust=0.08)
round_('stack', '343844', 32, 64, 33, band=32, shine=0.6)
round_('pipe', '353944', 16, 32, 34, rust=0.12, shine=1.3)
round_('piperust', 'a5611a', 16, 32, 35, rust=0.15, shine=0.8)
round_('barrel', '2b2e36', 16, 16, 36, shine=1.0)
round_('ceramic', 'b3a996', 16, 16, 37, rust=0, shine=0.5)
tiles['ceramic'][0][::4] *= 0.4
a = tiles['stack'][0].copy()
a[:14] = np.ones((14, 1, 1)) * tiles['stack'][0][20:21] * 2.6 * np.array([1.6, 0.85, 0.25])
a[14:24] = np.ones((10, 1, 1)) * tiles['stack'][0][20:21] * 1.9 * np.array([1.5, 0.3, 0.28])
put('stacktop', a)


# ---- things with holes
def canvas(h, w):
	return np.zeros((h, w, 3)), np.zeros((h, w))


def bar(a, m, x, y, w, h, c):
	a[y:y + h, x:x + w] = C(c)
	m[y:y + h, x:x + w] = 1


def line(a, m, x0, y0, x1, y1, w, c):
	n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
	for i in range(n + 1):
		x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
		for j in range(w):
			for k in range(w):
				X, Y = int(x) + j, int(y) + k
				if 0 <= X < a.shape[1] and 0 <= Y < a.shape[0]:
					a[Y, X] = C(c)
					m[Y, X] = 1


a, m = canvas(16, 32)                    # railing, half a metre high
bar(a, m, 0, 0, 32, 2, 'c98420')
bar(a, m, 0, 7, 32, 1, '8a5514')
bar(a, m, 0, 13, 32, 3, '5e3b12')
for x in (0, 16):
	bar(a, m, x, 0, 2, 16, 'b87419')
put('rail', grime(a, 41, grain=0.3), m)
a, m = canvas(16, 32)                    # the same in dark iron
bar(a, m, 0, 0, 32, 2, '5d6272')
bar(a, m, 0, 7, 32, 1, '343844')
bar(a, m, 0, 13, 32, 3, '23262f')
for x in (0, 16):
	bar(a, m, x, 0, 2, 16, '4a4f5d')
put('raildark', grime(a, 42, grain=0.3), m)
for nm, c1, c2, c3 in (('truss', '3c414e', '2a2e38', '6d7386'), ('trussrust', 'a5661a', '5e3b16', 'd99a3a')):
	a, m = canvas(32, 32)
	line(a, m, 1, 1, 30, 30, 2, c2)
	line(a, m, 30, 1, 1, 30, 2, c1)
	bar(a, m, 0, 0, 32, 3, c1)
	bar(a, m, 0, 0, 32, 1, c3)
	bar(a, m, 0, 0, 3, 32, c1)
	bar(a, m, 29, 0, 3, 32, c1)
	bar(a, m, 0, 0, 1, 32, c3)
	put(nm, grime(a, 43, grain=0.25, rust=0.12) * m[..., None], m)
a, m = canvas(16, 16)
bar(a, m, 1, 0, 2, 16, 'a86c1c')
bar(a, m, 13, 0, 2, 16, '7a4c14')
for y in (2, 7, 12):
	bar(a, m, 1, y, 14, 2, 'c98420')
put('ladder', a, m)
a, m = canvas(32, 32)
a[:] = C('343945')
m[:] = 1
for y in range(0, 32, 4):
	for x in range(0, 32, 4):
		a[y + 1:y + 3, x + 1:x + 4] = C('0c0d12')
a[:, ::16] = C('5d6272')
put('grate', grime(a, 44), m)
a, m = canvas(32, 32)                    # fan
yy, xx = np.mgrid[0:32, 0:32] - 15.5
r_, th = np.hypot(xx, yy), np.arctan2(yy, xx)
blade = (r_ < 15) & (((th + r_ * 0.05) % (np.pi / 2.5)) < 0.72)
a[blade] = C('5b6172')
a[blade & (((th + r_ * 0.05) % (np.pi / 2.5)) < 0.2)] = C('9aa1b6')
m[blade] = 1
a[r_ < 4] = C('b87419')
m[r_ < 4] = 1
put('fan', a, m)
a, m = canvas(16, 16)
a[:], m[:] = C('6a7082'), 1
for y in range(2, 14, 3):
	a[y:y + 2, 2:14] = C('08090c')
a[0], a[-1] = C('9298ac'), C('14161c')
put('vent', a, m)
a = flat(32, 32, '15161a')
for y in range(32):
	for x in range(32):
		if (x + y) % 16 < 8:
			a[y, x] = C('c98a1a')
put('hazard', grime(a, 45, grain=0.3, rust=0.1))
a = flat(16, 32, 'c8c8c8')
for y in range(16):
	for x in range(32):
		if (x + y) % 16 < 8:
			a[y, x] = C('b32217')
put('barrier', grime(a, 46))

# ---- glass, crops, crystals
h, w = 32, 32
a = flat(h, w, '4a5560')
g = flat(h, w, '6e5a34') * 0.35
m = np.zeros((h, w))
by = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
for y in range(h):
	for x in range(w):
		m[y, x] = 1.0 if by[y // 1 % 4, x // 1 % 4] < 0.22 else 0.0
		if (x + y) % 32 in (6, 7, 8, 12):
			m[y, x] = 1
			a[y, x], g[y, x] = C('e6dcc0'), C('a89060') * 0.6
for y in (0, 1):
	a[y], g[y], m[y] = C('3b5560'), 0, 1
a[2], g[2], m[2] = C('fff0cc'), C('ffd494') * 0.7, 1
a[:, 0], g[:, 0], m[:, 0] = C('2b3c46'), 0, 1
a[:, 1], g[:, 1], m[:, 1] = C('b8b09a'), C('8a7850') * 0.5, 1
put('glass', a, m, g)
r = np.random.default_rng(8)
a = flat(32, 64, '15301a')
g = np.zeros((32, 64, 3))
for i in range(420):
	x, y = r.integers(0, 64), r.integers(0, 32)
	c = [C('2f7a2c'), C('4fae3a'), C('86d84a'), C('1f5a2a'), C('c8f08a'), C('d8792a')][r.choice(6, p=[.3, .26, .17, .17, .06, .04])]
	a[y % 32, x], a[(y + 1) % 32, x] = c, c * 0.6
	a[y % 32, (x + 1) % 64] = c * 0.85
g = a * 0.42
put('plants', a, None, g)
# 'tealbar' and 'violet' keep their names (the shapes ask for them) but are cold white and pale gold since 5.3: teal is the player's colour, violet the Land's
put('tealbar', flat(16, 16, 'e6f3ff'), None, flat(16, 16, 'b8d8ff'))
put('amber', flat(16, 16, 'ffd27a'), None, flat(16, 16, 'ff9420'))
put('white', flat(16, 16, 'f2f8ff'), None, flat(16, 16, 'd6e8ff'))
put('redlamp', flat(16, 16, 'ff5a4a'), None, flat(16, 16, 'ff3020'))
put('blue', flat(16, 16, '6fc4ff'), None, flat(16, 16, '3a9cff'))
put('violet', flat(16, 16, 'ffe6b0'), None, flat(16, 16, 'ffc060'))
a = np.zeros((64, 32, 3))
for y in range(64):
	for x in range(32):
		facet = (x + (y // 21) * 5) % 16
		k = 0.12 + 0.8 * abs(facet - 5) / 9
		a[y, x] = C('8fb4d8') * k + C('1c2c44') * (1 - k)
		if facet == 5 or (x * 2 + y) % 43 == 0:
			a[y, x] = C('eef8ff')
a *= (0.8 + 0.4 * noise(64, 32, 6, 3))[..., None]
put('crystal', a, None, a * 0.6)
a, m = canvas(64, 64)                    # force field
g = np.zeros((64, 64, 3))
for y in range(64):
	for x in range(64):
		m[y, x] = 1.0 if by[y % 4, x % 4] < 0.7 * (abs(x - 31.5) / 32) ** 5 else 0.0
		q = (x + (8 if (y // 8) % 2 else 0)) % 16
		if (y % 8 == 0 or q == 0) and (x + y) % 3 == 0:
			m[y, x] = 1
a[:] = C('2f7dff')
g[:] = C('1a62f0') * 0.8
a[-2:], g[-2:], m[-2:] = C('6fc0ff'), C('4f9cff') * 0.8, 1
put('field', a, m, g)
a, m = canvas(16, 32)                    # electric arc
g = np.zeros((16, 32, 3))
y = 8
for x in range(32):
	y = int(np.clip(y + r.integers(-3, 4), 2, 13)) if x < 30 else 8
	for d in range(-1, 2):
		m[y + d, x] = 1
		a[y + d, x] = C('f2f8ff') if d == 0 else C('8cc4ff')
g = a * m[..., None]
put('arc', a, m, g)

# ---- company paint: alpha of glow under 1
a, m = canvas(32, 32)
for y in range(32):
	for x in range(32):
		d = abs(x - 15.5)
		for top in (1, 14):
			if 1.5 < d < 13 and 0 <= y - (top + 13 - d * 1.15) < 8:
				m[y, x] = 1
				a[y, x] = C('d8d8de') * (0.8 + 0.3 * r.random())
put('chevron', a, m, None, m.copy())
a = grime(flat(32, 32, 'c4c4cc'), 47, grain=0.25)
wear = noise(32, 32, 8, 5) + r.random((32, 32)) * 0.3 > 0.95
a[wear] = C('22252d')
put('paint', a, None, None, 1.0 - wear)
put('neon', flat(16, 16, 'ffffff'), None, flat(16, 16, 'ffffff') * 0.6, np.ones((16, 16)))

# ---- machines
a = flat(32, 32, '2a2c33')
for i in range(0, 32, 8):
	a[:, i:i + 2] = C('08090b')
	a[:, i + 2:i + 3] = C('7a7e8c')
put('tread', grime(a, 48, rust=0.15))
a = flat(32, 32, '1b2a48')
a[:, ::8] = C('0a0c12')
a[:, 1::8] = C('7f93b8')
a[:3], a[-3:] = C('c98420'), C('8a5514')
put('belt', grime(a, 49))
a = np.zeros((48, 32, 3))                # the drill's thread
for y in range(48):
	for x in range(32):
		s = (y + x * 0.35) % 12
		sh = 0.45 + 0.75 * np.exp(-((x / 32 - 0.35) / 0.25) ** 2)
		c = C('eef4f8') if s < 2 else (C('9fb0bc') if s < 6 else (C('50606c') if s < 9 else C('1c242c')))
		a[y, x] = c * sh
put('screw', a, None, a * 0.8)
a = np.zeros((64, 32, 3))                # flame
m = np.zeros((64, 32))
for y in range(64):
	for x in range(32):
		t = y / 64
		half = 11 * np.sin(min(1, t * 1.15) * np.pi * 0.72) * (0.55 + 0.45 * t)
		d = abs(x - 15.5 - 3 * np.sin(y * 0.22) * (1 - t))
		if d < half:
			m[y, x] = 1
			q = d / half
			a[y, x] = C('fff3b0') if q < 0.35 and t > 0.35 else (C('ffc23a') if q < 0.68 else C('ff7a14'))
put('flame', a, m, a.copy())
a = flat(32, 32, '14161c')
yy, xx = np.mgrid[0:32, 0:32] - 15.5
r_ = np.hypot(xx, yy)
a[r_ < 13] = C('3a3e4a')
a[(r_ < 13) & (r_ > 11)] = C('7d8296')
a[(r_ < 6)] = C('1a1c22')
a[(r_ < 3)] = C('8a5514')
put('wheel', grime(a, 50), (r_ < 15.4) * 1.0)

# ---- cut from the old pictures
cut('gate', 'warehouse', (163, 75), (232, 53), (232, 153), (163, 175), 64, 96)
S = lambda a, b: (10 + a * 160 + b * 64, 52 - a * 47 + b * 39)
cut('skylight', 'warehouse', (47, 47), (63, 42), (110, 71), (94, 77), 32, 64)
cut('officewin', 'hq', (63, 121), (159, 149), (159, 188), (63, 155), 96, 32)
cut('officeside', 'hq', (163, 151), (199, 140), (199, 176), (163, 188), 48, 32)
cut('contlamp', 'hq', (2, 223), (30, 232), (30, 274), (2, 262), 32, 48, gain=1.25)
cut('contdoor', 'farm', (33, 212), (81, 232), (81, 270), (33, 250), 48, 48, gain=1.2)
cut('crate', 'hq', (58, 276), (72, 282), (72, 305), (58, 299), 16, 16, gain=1.1)
cut('cratetop', 'hq', (58, 276), (72, 270), (85, 276), (71, 282), 16, 16)
cut('doorwarm', 'barracks', (134, 123), (152, 115), (152, 150), (134, 156), 16, 32)
cut('doorside', 'barracks', (171, 118), (187, 125), (187, 161), (171, 152), 16, 32)
cut('winwarm', 'barracks', (102, 83), (130, 73), (130, 95), (102, 104), 32, 24 // 8 * 8 + 8)
cut('sandbag', 'barracks', (31, 147), (77, 168), (77, 209), (31, 182), 48, 32)
cut('hazbox', 'barracks', (89, 181), (121, 170), (121, 206), (89, 217), 32, 32)
cut('rack', 'armory', (56, 99), (106, 82), (106, 122), (56, 139), 48, 48, heat=0.8)
cut('hooks', 'armory', (106, 82), (136, 73), (136, 108), (106, 121), 32, 48, heat=0.8)
cut('winstall', 'exchange', (80, 97), (105, 106), (105, 259), (80, 250), 32, 160)
cut('screen1', 'exchange', (31, 157), (55, 171), (55, 237), (31, 223), 32, 64)
cut('screen2', 'exchange', (130, 139), (159, 126), (159, 200), (130, 213), 32, 80)
cut('winlow', 'exchange', (148, 249), (177, 239), (177, 313), (148, 324), 32, 80)
cut('entrance', 'exchange', (53, 304), (92, 321), (92, 361), (53, 342), 48, 48)
cut('wincone', 'exchange', (21, 239), (40, 248), (40, 327), (21, 318), 32, 80)
cut('ticker', 'exchange', (70, 265), (104, 281), (104, 310), (70, 292), 32, 32)
cut('refgate', 'refinery', (133, 241), (199, 219), (199, 291), (133, 313), 64, 80)
cut('gengate', 'generator', (150, 143), (208, 119), (208, 185), (150, 211), 64, 64)
cut('drum', 'generator', (39, 175), (79, 182), (79, 225), (39, 207), 48, 48, gain=1.2)
cut('beltside', 'factory', (139, 216), (208, 195), (208, 208), (139, 228), 64, 16)
cut('roofwin', 'factory', (98, 21), (185, 67), (157, 104), (76, 60), 96, 48)
cut('controls', 'drill', (136, 226), (168, 220), (168, 246), (136, 250), 32, 32)
cut('cabwin', 'drill', (51, 228), (81, 240), (81, 276), (51, 262), 32, 32, gain=1.15)
cut('bluewin', 'kitchen', (78, 238), (108, 238), (108, 268), (78, 268), 32, 32)
cut('blueshed', 'kitchen', (198, 206), (250, 183), (250, 231), (198, 254), 48, 48, gain=1.1)
cut('grille', 'shield', (32, 126), (50, 134), (50, 164), (32, 153), 16, 32)

# ---- pack, everything on a grid of 16 so the small copies of the picture never mix two tiles
atlas = np.zeros((H, W, 4))
glow = np.zeros((H, W, 4))
glow[..., 3] = 1
where = {}
x = y = shelf = 0
for name in sorted(tiles, key=lambda n: (-tiles[n][0].shape[0], -tiles[n][0].shape[1], n)):
	rgb, al, gl, pa = tiles[name]
	h, w = rgb.shape[:2]
	assert h % 16 == 0 and w % 16 == 0, (name, w, h)
	if x + w > W:
		x, y, shelf = 0, y + shelf, 0
	shelf = max(shelf, h)
	atlas[y:y + h, x:x + w, :3], atlas[y:y + h, x:x + w, 3] = rgb, al
	glow[y:y + h, x:x + w, :3], glow[y:y + h, x:x + w, 3] = gl, 1 - pa * 0.5
	where[name] = [x, y, w, h]
	x += w
used = y + shelf
print(len(tiles), 'tiles, rows used', used)
size = 512 if used <= 512 else 1024
Image.fromarray((atlas[:size] * 255 + 0.5).astype(np.uint8)).save('assets/models/atlas.png', optimize=True)
Image.fromarray((glow[:size] * 255 + 0.5).astype(np.uint8)).save('assets/models/glow.png', optimize=True)
json.dump({"size": [W, size], "tiles": where}, open('assets/models/tiles.json', 'w'), indent=0)
