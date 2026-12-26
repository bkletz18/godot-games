"""Things a creature carries: a stick, a bow, a stone shield. They are built from a few numbers in the settings, so they cost nothing and no 3D model
has to be bought for them. Each becomes one more joint of the body and one more patch on its skin. Only numpy and pillow.

All places are metres, measured from the joint that holds the thing, in a body that stands with its arms out and faces +z with y up."""
import numpy as np
from PIL import Image

from rig import mix, turn

PATCH = 512              # pixels of skin each thing gets


def tube(thing):
    """A long thing. path: points down its middle [left, up, ahead, how thick]. flat: how wide it is against how thick, for blades"""
    path = np.array(thing["path"], float)
    fine = np.linspace(0, len(path) - 1, 8 * len(path))
    at = np.array([np.interp(fine, range(len(path)), path[:, k]) for k in range(4)]).T
    if thing.get("round", True):
        for _ in range(6):
            at[1:-1] = (at[:-2] + 2 * at[1:-1] + at[2:]) / 4
    way = np.gradient(at[:, :3], axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    side = np.array(thing.get("side", [1, 0, 0]), float)
    n = 8
    a = np.arange(n) * 2 * np.pi / n
    points, uv = [], []
    for k, (c, w) in enumerate(zip(at, way)):
        s = side - w * (side @ w)
        s /= np.linalg.norm(s)
        points.append(c[:3] + c[3] * (np.cos(a)[:, None] * s * thing.get("flat", 1) + np.sin(a)[:, None] * np.cross(w, s)))
        uv.append(np.stack([np.abs(a / np.pi - 1), np.full(n, k / (len(at) - 1))], 1))
    faces = [f for i in range(len(at) - 1) for k in range(n) for f in ([i * n + k, i * n + (k + 1) % n, (i + 1) * n + k], [i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k])]
    for ring in (0, (len(at) - 1) * n):
        faces += [[ring, ring + k, ring + k + 1] for k in range(1, n - 1)]
    return np.concatenate(points), np.array(faces), np.concatenate(uv)


def slab(thing):
    """A flat thing. outline: points round its edge [left, up], thick, and bevel: how much smaller its front and back are"""
    edge = np.array(thing["outline"], float)
    middle, n = edge.mean(0), len(edge)
    small = middle + (edge - middle) * (1 - thing.get("bevel", 0.1))
    half = thing["thick"] / 2
    rings = [(small, half), (edge, half * 0.4), (edge, -half * 0.4), (small, -half)]
    points = np.concatenate([np.column_stack([r, np.full(n, z)]) for r, z in rings] + [[[*middle, half * 1.15], [*middle, -half]]])
    faces = [f for i in range(3) for k in range(n) for f in ([i * n + k, (i + 1) * n + k, i * n + (k + 1) % n], [i * n + (k + 1) % n, (i + 1) * n + k, (i + 1) * n + (k + 1) % n])]
    faces += [[4 * n, k, (k + 1) % n] for k in range(n)] + [[4 * n + 1, 3 * n + (k + 1) % n, 3 * n + k] for k in range(n)]
    low, size = edge.min(0), np.ptp(edge, axis=0)
    uv = (points[:, :2] - low) / size
    uv[:, 1] = 1 - uv[:, 1]
    return points, np.array(faces), uv


def boulder(thing):
    """A slab broken out of rock. rough: how far its plates stand out, bulge: how much thicker its middle is, curl: how far its sides bend back"""
    edge = np.array(thing["outline"], float)
    n = 4                                                     # points on each side of the outline
    edge = np.concatenate([edge + (np.roll(edge, -1, 0) - edge) * k / n for k in range(n)], 1).reshape(-1, 2)
    middle, m = edge.mean(0), len(edge)
    low, size = edge.min(0), np.ptp(edge, axis=0)
    rnd = np.random.default_rng(thing.get("seed", 1))
    at, lift = rnd.random((thing.get("plates", 60), 2)), rnd.random(thing.get("plates", 60))
    points, faces, rings = [], [], [1.0, 0.93, 0.8, 0.66, 0.52, 0.38, 0.24, 0.1]
    for side in (1, -1):
        base = len(points)
        for r in rings:
            for x, y in middle + (edge - middle) * r:
                u, w = ([x, y] - low) / size
                far = np.hypot(at[:, 0] - u, at[:, 1] - 1 + w)
                one, two = np.sort(far)[:2]
                plate = (0.35 + 0.65 * lift[far.argmin()]) * min(1, (two - one) * 14)      # the gaps between plates lie deep
                z = side * (thing["thick"] * (0.22 if r == 1 else 0.36) + (thing["bulge"] * (1 - r * r) + thing["rough"] * plate * min(1, (1 - r) * 8)) * (1 if side > 0 else 0.5))
                points.append([x, y, z - thing["curl"] * ((u - 0.5) * 2) ** 2])
        for i in range(len(rings) - 1):
            for k in range(m):
                a, b, c, d = base + i * m + k, base + i * m + (k + 1) % m, base + (i + 1) * m + k, base + (i + 1) * m + (k + 1) % m
                faces += [[a, b, c], [b, d, c]] if side > 0 else [[a, c, b], [b, c, d]]
        last = base + (len(rings) - 1) * m
        faces += [[last, last + k, last + k + 1] if side > 0 else [last, last + k + 1, last + k] for k in range(1, m - 1)]
    back = len(rings) * m
    faces += [f for k in range(m) for f in ([k, back + k, (k + 1) % m], [(k + 1) % m, back + k, back + (k + 1) % m])]
    points = np.array(points)
    uv = (points[:, :2] - low) / size
    uv[:, 1] = 1 - uv[:, 1]
    return points, np.array(faces), uv


def _cells(n, seed):
    """Broken plates: how light each one is, and how near each pixel is to an edge between two of them"""
    rnd = np.random.default_rng(seed)
    at = rnd.random((n, 2))
    y, x = np.mgrid[0:PATCH, 0:PATCH] / PATCH
    far = np.stack([np.hypot(x - a, y - b) for a, b in at])
    order = np.argsort(far, axis=0)[:2]
    one, two = np.take_along_axis(far, order, 0)
    return rnd.random(n)[order[0]], two - one


def patch(thing):
    """The colours of its skin, and which of them shine"""
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)
    base, seed = rgb(thing["color"]), thing.get("seed", 1)
    light, edge = _cells(thing.get("plates", 60), seed)
    skin = base * (0.75 + 0.5 * light)[..., None] * np.clip(0.35 + edge * 40, 0.35, 1)[..., None]
    if "rough" in thing:                                    # stone: worn pale along the edges of its plates, pitted, with scratches across
        rnd = np.random.default_rng(seed + 2)
        grain = sum(np.asarray(Image.fromarray((rnd.random((n, n)) * 255).astype(np.uint8)).resize((PATCH, PATCH), Image.BICUBIC)).astype(float) / 255 - 0.5 for n in (12, 40, 130, 300)) / 2
        skin *= (1 + 0.9 * grain)[..., None]
        skin += base * (1.1 * np.exp(-((edge - 0.022) / 0.007) ** 2) * (0.6 + grain))[..., None]
    shine = np.zeros_like(skin)
    down = np.linspace(0, 1, PATCH)[:, None]
    if "glow" in thing:
        glow = rgb(thing["glow"])
        if "lit" in thing:                                  # the part of its length that shines
            on = np.broadcast_to((down >= thing["lit"][0]) & (down <= thing["lit"][1]), light.shape)
        else:                                               # or the cracks between its biggest plates
            on = _cells(thing.get("cracks", 7), seed + 1)[1] < thing.get("wide", 0.01)
        skin[on], shine[on] = glow, glow
    return np.clip(skin, 0, 255).astype(np.uint8), shine.astype(np.uint8)


def give(body, model, things, metre, first_spot=0):
    """Puts the things in the creature's hands. metre: metres in one of the model's units. first_spot: how many it has already"""
    body.setdefault("bare", len(body["p"]))
    for name, thing in things.items():
        points, faces, uv = (tube if "path" in thing else boulder if "rough" in thing else slab)(thing)
        hand = model.names.index(thing["joint"])
        k, first = len(model.names), len(body["p"])
        model.names = model.names + [name]
        model.rest = np.concatenate([model.rest, [model.rest[hand]]])
        pull = np.zeros((len(points), body["w"].shape[1]))
        pull[:, 0] = 1
        spot = first_spot + list(things).index(name)
        uv = (0.02 + 0.96 * uv + [spot, 0]) * PATCH           # pixels in the band under the skin; `paint` turns them into places
        for key, more in {"p": points / metre + model.rest[hand], "f": faces + first, "uv": uv, "j": np.full(pull.shape, k), "w": pull}.items():
            body[key] = np.concatenate([body[key], more])


def paint(body, picture, things):
    """The skin with a patch for each thing under it, and a picture of what shines on those"""
    wide, tall = picture.size
    skin = Image.new("RGB", (wide, tall + PATCH))
    skin.paste(picture, (0, 0))
    shine = Image.new("RGB", skin.size)
    for spot, thing in enumerate(things.values()):
        for im, a in zip((skin, shine), patch(thing)):
            im.paste(Image.fromarray(a), (spot * PATCH, tall))
    uv, bare = body["uv"], body["bare"]
    uv[:bare, 1] = (uv[:bare, 1] % 1.0000001) * tall / (tall + PATCH)
    uv[bare:] = (uv[bare:] + [0, tall]) / [wide, tall + PATCH]
    return skin, shine


def carry(model, things, q, p, metre, extra, clip):
    """The turn and place of each thing at each picture. rest: how it is held while nothing happens [tip down, turned left, sideways], whatever the hand does.
    In a clip with `swing` it goes with the hand instead, and is back at rest when the clip begins and ends"""
    for name, thing in things.items():
        hand, n = model.names.index(thing["joint"]), len(q)
        turns, places = np.zeros((n, 1, 3, 3)), np.zeros((n, 1, 3))
        first, last = clip.get("show", {}).get(name, [1, 0] if thing.get("hidden") else [0, n])
        whole = lambda a: turn([0, 1, 0], a[1]) @ turn([0, 0, 1], a[2]) @ turn([1, 0, 0], a[0])
        for t in range(n):
            free = 0
            if name in clip.get("swing", []):
                free = min(1, t / 5) if clip["swing"][name] == "go" else min(1, t / 5, (n - 1 - t) / 8)
            turns[t, 0] = whole(np.array(extra[t].get(name, [0, 0, 0]), float)) @ mix(whole(thing.get("rest", [0, 0, 0])), q[t, hand], free * free * (3 - 2 * free))
            places[t, 0] = p[t, hand] + turns[t, 0] @ np.array(thing.get("at", [0, 0, 0]), float) / metre
            if not first <= t <= last:                       # hidden in the hand
                turns[t, 0] = 0
        q, p = np.concatenate([q, turns], 1), np.concatenate([p, places], 1)
    return q, p
