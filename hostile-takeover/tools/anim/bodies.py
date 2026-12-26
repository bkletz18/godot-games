"""Makes a true 3D body for the game out of a rigged model: its skin, its bones and where they are at each moment of every move.
The moves are the ones film.py films, picture for picture, so the game's timing fits both.

python bodies.py creatures/brute.json model.glb raw/        then      godot --headless --path ../.. -s res://tools/anim/bodies_bake.gd -- <full path of raw/>
python bodies.py hero model.glb raw/

Needs numpy and pillow. See view/body.gd for how the game draws it."""
import json
import os
import sys
import types

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.modules.setdefault("bpy", types.ModuleType("bpy"))      # film.py films with Blender, but its moves need none
import film
import held
import legs
import rig
from rig import Model, add_tail, copy_move, mix, turn

ART = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "bodies"))
# The hero's moves are pieces of the kept ones: which move, from and to which of its pictures, how many pictures the game counts, whether it goes round
HERO = {"idle": ("idle", 0, 51, 30, 1), "walk": ("walk", 0, 52, 40, 1), "run": ("run", 0, 15, 28, 1), "roll": ("roll", 0, 39, 24, 0), "guard": ("parry", 53, 56, 16, 0),
        "w1": ("combo", 9.5, 18.3, 12, 0), "s1": ("combo", 18.3, 27.5, 14, 0), "f1": ("combo", 27.5, 33.5, 14, 0),
        "w2": ("combo", 34, 45, 12, 0), "s2": ("combo", 45, 51.5, 14, 0), "f2": ("combo", 52, 59, 14, 0),
        "w3": ("combo", 59.5, 65, 12, 0), "s3": ("combo", 65, 72, 14, 0), "f3": ("combo", 72, 85, 14, 0),
        "wh": ("heavy", 18, 41, 24, 0), "sh": ("heavy", 41.5, 53.5, 11, 0), "cast": ("cast", 10.5, 39.5, 24, 0), "hurt": ("hurt", 5.5, 25.5, 18, 0), "down": ("down", 35.5, 89.5, 35, 0)}
BLADE = np.array([0.051, -0.579, 0.794]) / 0.984      # the way a blade points, seen by the hand
PALM, HOLE, BIG = 0.115, 0.052, 1.3    # a fist: metres from the wrist to where the fingers fold, from the palm's middle to the middle of the handle, and how much bigger the hand gets
ROLL = np.arctan2(-BLADE[1], BLADE[2])      # the hand turns on the wrist until its fist lies round the blade's handle
GRIP = np.array([-PALM, -HOLE * np.cos(ROLL), -HOLE * np.sin(ROLL)])      # metres from the wrist to the middle of the handle

TAIL = np.linspace(0, 1, 5)            # the pieces of a tail, root to tip


def fist(model, body, name, metre, roll, fold):
    """The model's hands are flat boards: folds the fingers round a handle that lies across the palm. fold: 1 is a closed fist"""
    b = model.names.index(name)
    on = (body["w"] * (body["j"] == b)).sum(1)
    v = (body["p"] - model.rest[b]) * metre
    side = np.sign(np.median(v[on > 0.9][:, 0]))             # which way the fingers go
    s, y, z = v[:, 0] * side, v[:, 1], v[:, 2]
    k = on * np.clip(s / 0.05, 0, 1)
    big = 1 + (BIG - 1) * k
    s, y, z = s * big, y * big, z * big
    thumb = np.clip(z - 0.055, 0, None)                      # it folds down beside the fingers
    z, y = z - thumb * 0.75, y - thumb * 0.7 * k
    turn = np.clip(s - PALM, 0, None) / HOLE * fold
    s = np.where(turn > 0, PALM + (HOLE + y) * np.sin(turn) + (s - PALM) * (1 - fold), s)
    y = np.where(turn > 0, -HOLE + (HOLE + y) * np.cos(turn), y)
    a = roll * k
    new = np.stack([s * side, y * np.cos(a) - z * np.sin(a), y * np.sin(a) + z * np.cos(a)], 1)
    hand = on > 0.3
    body["p"][hand] = (new / metre + model.rest[b])[hand]


def hero(model, body):
    moves = dict(np.load(os.path.join(HERE, "moves.npz")))
    names, rest = list(moves["names"]), moves["rest"].astype(float)
    metre, hips, hand = 1.9 / np.ptp(body["p"][:, 1]), model.names.index("Hips"), model.names.index("RightHand")
    fist(model, body, "RightHand", metre, ROLL, 1.0)
    fist(model, body, "LeftHand", metre, 0.0, 0.55)
    out, clips, hands, first = [], {}, [], 0
    for name, (move, a, b, n, loop) in HERO.items():
        q, p = copy_move(model, moves["turn_" + move].astype(float), moves["hips_" + move].astype(float), names, rest)
        for t in np.linspace(a, b, n, endpoint=not loop):
            i = min(int(t), len(q) - 2)
            f = t - i
            qt = np.array([mix(x, y, f) for x, y in zip(q[i], q[i + 1])])
            pt = p[i] * (1 - f) + p[i + 1] * f
            pt = pt - pt[hips] * [1, 0, 1]                    # on the spot: the game moves him
            pt[:, 1] -= rig.bend(body, model.rest, qt, pt)[:, 1].min()
            out.append((qt, pt))
            hands.append([*(pt[hand] * metre + qt[hand] @ GRIP), *(qt[hand] @ BLADE), *(qt[hand] @ [1, 0, 0])])
        clips[name] = [first, n, loop]
        first += n
    return out, metre, {"clips": clips, "hand": np.round(hands, 4).tolist()}


def creature(model, body, spec):
    moves = dict(np.load(os.path.join(HERE, "moves.npz")))
    if "legs" in spec:
        legs.skin(model, body, spec)
    metre = spec["height"] / np.ptp(body["p"][:, 1])
    body["own"], body["parts"] = len(body["f"]), []
    trunk = len(body["p"])                                    # tails and what it carries never lift it off the ground
    if "tail" in spec:
        body["parts"].append(len(body["f"]))
        which, along = add_tail(body, model, [[v / metre for v in m] for m in spec["tail"]["path"]])
    if "held" in spec:
        for name, thing in spec["held"].items():
            body["parts"].append(len(body["f"]))
            held.give(body, model, {name: thing}, metre, list(spec["held"]).index(name))
    only = {k: v[:trunk] if k in "pjw" else v for k, v in body.items()}
    out, clips, first, kept, bend = [], {}, 0, [], rig.bend

    def watch(b, rest, q, p):                                 # film.py works the poses out: note down each one it asks for
        kept.append((np.array(q), np.array(p)))
        return bend(b, rest, q, p)

    rig.bend = film.bend = watch
    for name, clip in spec["clips"].items():
        kept.clear()
        n = len((legs.poses(model, body, clip, spec, metre) if "legs" in spec else film.poses(model, body, clip, moves, spec))[0])
        for q, p in kept:
            low = spec["floor"] if "legs" in spec else bend(only, model.rest, q, p)[:, 1].min()
            q, p = np.array(q), p - [0, low, 0]
            if "tail" in spec:                                # each piece sways a little later than the one before it
                hips, t = model.names.index("Hips"), len(out) - first
                sway = [spec["tail"].get("aside", 0) + spec["tail"].get("swing", 14) * k * np.sin(2 * np.pi * (t / n * spec["tail"].get("times", 1) - k * 0.3)) for k in TAIL]
                q = np.concatenate([q, [q[hips] @ turn([0, 1, 0], a) for a in sway]])
                p = np.concatenate([p, [p[hips]] * len(TAIL)])
            out.append((q, p))
        clips[name] = [first, n, int(bool(clip.get("loop")))]
        first += n
    rig.bend = film.bend = bend
    if "tail" in spec:                                        # its points hang on pieces of their own
        base, at = len(model.names), along * (len(TAIL) - 1)
        low = np.minimum(at.astype(int), len(TAIL) - 2)
        body["j"][which], body["w"][which] = base, 0
        body["j"][which, 0], body["j"][which, 1] = base + low, base + low + 1
        body["w"][which, 0], body["w"][which, 1] = 1 - (at - low), at - low
        model.rest = np.concatenate([model.rest, [model.rest[model.names.index("Hips")]] * len(TAIL)])
        model.names = model.names + ["Tail%d" % k for k in range(len(TAIL))]
    return out, metre, {"clips": clips}


def shine(picture, glow):
    """The part of the skin that glows, as film.py finds it"""
    lit = np.asarray(picture).astype(np.float32) / 255
    want = np.array([int(glow["color"][i:i + 2], 16) for i in (0, 2, 4)]) / 255
    rich = lit.max(2) - lit.min(2)
    pure, aim = (lit - lit.min(2, keepdims=True)) / np.maximum(rich, 1e-3)[..., None], (want - want.min()) / (want.max() - want.min())
    same = (pure * aim).sum(2) / np.linalg.norm(aim) / np.maximum(np.linalg.norm(pure, axis=2), 1e-3)
    on = Image.fromarray((((same > 0.93) & (rich > glow.get("rich", 0.25))) * 255).astype(np.uint8))
    return on.filter(ImageFilter.MaxFilter(3))


def main():
    what, glb, raw = sys.argv[1:4]
    os.makedirs(raw, exist_ok=True)
    os.makedirs(ART, exist_ok=True)
    model = Model(glb)
    body = model.body()
    if what == "hero":
        kind, (poses, metre, info), spec = "hero", hero(model, body), {}
    else:
        spec = json.load(open(what))
        kind, (poses, metre, info) = spec["kind"], creature(model, body, spec)
    skin, also = (held.paint(body, model.picture(), spec["held"]) if "held" in spec else (model.picture(), None))      # this moves the places on the skin too
    v = body["p"] * metre
    f = body["f"]
    way = lambda g: np.sign(np.einsum("ij,ij->", v[f[g, 0]] - v[f[g]].mean((0, 1)), np.cross(v[f[g, 1]] - v[f[g, 0]], v[f[g, 2]] - v[f[g, 0]])))
    own = body.get("own", len(f))                             # a tail and things it carries are wound like the model itself, or they would be seen from inside
    for a, b in zip(body.get("parts", []), body.get("parts", [])[1:] + [len(f)]):
        g = np.arange(a, b)
        if way(g) != way(np.arange(own)):
            f[g] = f[g][:, ::-1]
    key = np.unique(np.round(body["p"], 5), axis=0, return_inverse=True)[1].ravel()      # smooth across the seams of the skin
    flat, normal = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), np.zeros((key.max() + 1, 3))
    for k in range(3):
        np.add.at(normal, key[f[:, k]], flat)
    normal = normal[key] / np.maximum(np.linalg.norm(normal[key], axis=1, keepdims=True), 1e-12)
    rows = np.zeros((len(poses), len(model.names) * 3, 4), np.float32)      # each bone: three rows of a matrix that takes a resting point to its place
    for t, (q, p) in enumerate(poses):
        at = (p - np.einsum("nab,nb->na", q, model.rest)) * metre
        rows[t] = np.concatenate([q, at[:, :, None]], 2).reshape(-1, 4)
    j, w = body["j"], np.round(body["w"] * 255)
    main_ = body["j"][np.arange(len(v)), body["w"].argmax(1)]              # where feet, fists and claws touch the ground: [aside, ahead, how wide] for each that does
    ends = [[n for n in model.names if n.startswith(side) and any(e in n for e in ("Foot", "Toe", "Hand"))] for side in ("Left", "Right")]
    limbs = [[n for n in model.names if n.endswith("Claw") and n == c] for c in model.names if c.endswith("Claw")] or [[n for n in e if ("Hand" in n) == h] for e in ends for h in (False, True)]
    groups, high, touch = [np.isin(main_, [model.names.index(n) for n in l]) for l in limbs], v[:, 1].max() - v[:, 1].min(), []
    for t in range(len(poses)):
        m = rows[t].reshape(-1, 3, 4)
        at = sum(body["w"][:, k, None] * (np.einsum("nab,nb->na", m[j[:, k], :, :3], v) + m[j[:, k], :, 3]) for k in range(j.shape[1])) if t % 2 == 0 else at      # every second picture is enough
        touch.append([[round(float(c), 3) for c in (*(q[:, [0, 2]].min(0) + q[:, [0, 2]].max(0)) / 2, np.ptp(q[:, 0]) * 0.5 + np.ptp(q[:, 2]) * 0.5)] for g in groups for q in [at[g & (at[:, 1] < high * 0.05)]] if len(q) > 8])
    info.update(kind=kind, touch=touch, points=len(v), faces=len(f), bones=len(model.names), rows=len(poses), high=round(float(v[:, 1].max() - v[:, 1].min()), 3))
    with open(os.path.join(raw, kind + ".bin"), "wb") as out:
        for a in (v.astype(np.float32), normal.astype(np.float32), body["uv"].astype(np.float32), j.astype(np.uint8), w.astype(np.uint8), f[:, ::-1].astype(np.int32), rows):
            out.write(a.tobytes())
    json.dump(info, open(os.path.join(raw, kind + ".json"), "w"))
    size = 2048 if spec.get("height", 0) > 5 else 1024
    if kind == "hero":                                        # the model's coat has shirt-white stains on its back: cloth over them
        back, size0 = Image.new("L", skin.size), skin.size[0]
        draw = ImageDraw.Draw(back)
        for tri, way, mid in zip(f, flat, v[f].mean(1)):
            if way[2] > -0.2 * np.linalg.norm(way) and mid[2] < -0.02 and mid[1] < v[:, 1].min() + 1.60:      # these triangles are wound inwards
                draw.polygon([tuple(c) for c in body["uv"][tri] * size0], fill=255)
        a = np.asarray(skin).copy()
        stain = Image.fromarray(((a.min(2) > 62) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))
        on = (np.asarray(back) > 0) & (np.asarray(stain) > 0)
        a[on] = np.clip(a[on].mean(1, keepdims=True) * 0.06 + [32, 32, 33], 0, 255)
        skin = Image.fromarray(a)
    glow = shine(skin, spec["glow"]) if "glow" in spec else Image.new("L", skin.size)
    if also is not None:                                      # and what shines on the things it carries
        glow = ImageChops.lighter(glow, also.convert("L").point(lambda x: 255 if x > 40 else 0))
    if "tone" in spec:                                        # [darkest, brightest, how much of its own colour is left]: a body too black for the dark land
        lo, hi, rich = spec["tone"]
        a = np.asarray(skin).astype(np.float32) / 255
        grey = a.max(2, keepdims=True)
        on = 1 - np.asarray(glow.resize(skin.size)).astype(np.float32)[..., None] / 255
        want = lo + (hi - lo) * np.clip(grey, 0, 1) ** spec.get("curve", 0.8)
        new = (a.mean(2, keepdims=True) * (1 - rich) + a * rich) / np.maximum(grey, 1e-3) * want
        skin = Image.fromarray((np.clip(a * (1 - on) + new * on, 0, 1) * 255).astype(np.uint8))
    skin = skin.convert("RGBA")
    skin.putalpha(Image.eval(glow, lambda x: 255 - x * 225 // 255))      # partly see-through is what glows; never wholly, or the import would repaint it
    r, g, b, a = [c.resize((size, size), Image.LANCZOS) for c in skin.split()]
    Image.merge("RGBA", (r, g, b, a)).save(os.path.join(ART, kind + ".webp"), quality=92, alpha_quality=100, exact=True)
    print(kind, {k: c[1] for k, c in info["clips"].items()}, len(v), "points", len(model.names), "bones")


if __name__ == "__main__":
    main()
