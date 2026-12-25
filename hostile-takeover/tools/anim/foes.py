"""The company's Guard, the rivals' Thug and Enforcer, and three bosses (the Repo Man, the Chairman and the Foreman): the hero's body in clothes of their own (outfits/kit.js), with what they hold in their hands and moves of their own.
Their moves are pieces of the hero's, joined, or worked out here from a few held poses. The game decides when a blow lands; "hits" says which picture that is.

python foes.py outfits/kits.json <hero.raw from outfits_bake.gd> <raw folder> [only these kinds]      see README.md, "Guard, Thug and Enforcer"
Writes the raw files for bodies_bake.gd, assets/bodies/<kind>.webp and assets/art/beast_<kind>.json. Needs numpy and pillow."""
import json
import os
import sys

import numpy as np
from PIL import Image

import wear
from rig import between, pure, turn

BEASTS = os.path.normpath(os.path.join(wear.ART, "..", "art"))
BONES = ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head", "head_end", "headfront", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand",
         "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToe", "RightUpLeg", "RightLeg", "RightFoot", "RightToe"]
PARENT = [-1, 0, 1, 2, 3, 4, 5, 5, 3, 8, 9, 10, 3, 12, 13, 14, 0, 16, 17, 18, 0, 20, 21, 22]
FEET = [[18, 19], [22, 23], [11], [15]]
CLOTH = {"guard": (0.85, 0.83, 0.86), "thug": (1.25, 0.78, 0.5), "enforcer": (0.62, 0.55, 0.52), "repo": (0.5, 0.44, 0.41), "board": (0.34, 0.3, 0.31)}      # what their coat is dyed
SIZE = {"guard": (1.0, 1.0, 1.0), "thug": (0.965, 1.0, 0.965), "enforcer": (1.2, 1.09, 1.2), "repo": (2.75, 2.17, 2.75), "board": (2.35, 2.81, 2.35), "foreman": (4.12, 3.08, 4.12)}
MACHINE = ["foreman"]                       # no man under it: only what kit.js draws
GUN = 0.85                                  # the shotgun, against the drawing: short enough for both his hands
STRIDE = {"walk": 3.0, "run": 4.0}          # metres both steps cover, as in view/hero.gd


class Pose:
    """How far each bone has turned from rest, and where the hips are"""
    def __init__(self, turns, hips):
        self.r, self.hips = turns.copy(), hips.copy()

    def copy(self):
        return Pose(self.r, self.hips)

    def joints(self):
        at = np.zeros((24, 3))
        at[0] = self.hips
        for b in range(1, 24):
            at[b] = at[PARENT[b]] + self.r[PARENT[b]] @ (REST[b] - REST[PARENT[b]])
        return at

    def rows(self):
        return np.concatenate([self.r, (self.joints() - np.einsum("bij,bj->bi", self.r, REST))[:, :, None]], 2)

    def turn(self, name, x=0, y=0, z=0):
        """Turns a bone and all that hangs on it: x forward, y to his left, z sideways, in degrees"""
        b, m = BONES.index(name), turn([0, 1, 0], y) @ turn([1, 0, 0], x) @ turn([0, 0, 1], z)
        for k in below(b):
            self.r[k] = m @ self.r[k]
        return self

    def point(self, b, end, way):
        """Turns bone b until its far end lies the given way"""
        m = between(self.r[b] @ (REST[end] - REST[b]), way)
        for k in below(b):
            self.r[k] = m @ self.r[k]

    def reach(self, upper, to, pole):
        """Bends an arm or a leg until its hand or foot is at a point; the elbow or knee goes towards the pole"""
        lower, end = upper + 1, upper + 2
        at = self.joints()[upper]
        a, b = np.linalg.norm(REST[lower] - REST[upper]), np.linalg.norm(REST[end] - REST[lower])
        way = to - at
        d = min(np.linalg.norm(way), (a + b) * 0.995)
        way /= np.linalg.norm(way)
        along = (a * a - b * b + d * d) / (2 * d)
        side = np.array(pole, float) - way * (way @ pole)
        knee = at + way * along + side / np.linalg.norm(side) * np.sqrt(max(a * a - along * along, 0))
        self.point(upper, lower, knee - at)
        self.point(lower, end, at + way * d - self.joints()[lower])
        return self


def below(b):
    out = [b]
    for k in range(b + 1, 24):
        if PARENT[k] in out:
            out.append(k)
    return out


def mix(a, b, k):
    """Between two poses: every bone turns the short way"""
    r = []
    for x, y in zip(a.r, b.r):
        m = y @ x.T
        axis = np.array([m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1]])
        s = np.linalg.norm(axis)
        r.append(turn(axis, np.degrees(np.arctan2(s, np.trace(m) - 1)) * k) @ x if s > 1e-6 else x)
    return Pose(np.array(r), a.hips * (1 - k) + b.hips * k)


def soft(k):
    return k * k * (3 - 2 * k)


class Hero:
    """The hero's own moves, picture by picture"""
    def __init__(self, rows, info):
        self.clips, self.all = info["clips"], []
        for m in rows:
            r = np.array([pure(x) for x in m[:, :, :3]])
            self.all.append(Pose(r, m[0, :, :3] @ REST[0] + m[0, :, 3]))

    def __call__(self, clip, a=0, b=None):
        first, n, _ = (int(x) for x in self.clips[clip])
        return [p.copy() for p in self.all[first + a:first + (n if b is None else b)]]


def join(*parts):
    """Pieces of moves after one another. A number between two: so many pictures to get from one to the next"""
    out, gap = [], 0
    for p in parts:
        if isinstance(p, int):
            gap = p
            continue
        for i in range(gap):
            out.append(mix(out_last, p[0], soft((i + 1) / (gap + 1))))
        gap = 0
        out += p
        out_last = p[-1]
    return out


def keys(*held):
    """Held poses, each with its picture number; "fast" gets there without slowing down first"""
    out = [held[0][1]]
    for (a, x, *_), (b, y, *fast) in zip(held, held[1:]):
        for i in range(a + 1, b + 1):
            k = (i - a) / (b - a)
            out.append((x, y, k ** 1.6 if fast else soft(k)))
    return out


def shield(p, stand, elbow, yaw):
    """His left arm: which way the elbow goes from the shoulder, and how far the shield has turned to his left since he stood"""
    p.point(9, 10, np.array(elbow, float))
    for b in (10, 11):
        p.r[b] = turn([0, 1, 0], yaw) @ stand.r[b]
    return p


def moves_guard(h):
    idle = h("idle")
    stand = idle[0]
    back = shield(stand.copy().turn("Spine02", -8, -20).turn("RightArm", 25), stand, [0.75, -0.55, -0.35], 10)
    back.hips += [0, -0.05, -0.12]
    out = stand.copy().turn("Spine02", 16, 34).turn("RightArm", 40)
    out.hips += [0, -0.06, 0.24]
    out.reach(16, np.array([0.1, 0.13, 0.62]), [0, 0.2, 1])
    shield(out, stand, [0.05, 0.02, 1], 31)
    held = out.copy().turn("Spine02", 4, 4)
    shove = [p if isinstance(p, Pose) else mix(*p) for p in keys((0, stand), (11, back), (14, back), (18, out, 1), (24, held), (36, stand))]
    return {"idle": idle, "walk": h("walk"), "swipe": join([stand], 4, h("w1", 3), h("s1"), h("f1"), 6, [stand]), "shove": shove, "hurt": h("hurt"),
            "stagger": h("down", 0, 13), "down": h("down")}, {"swipe": 1 + 4 + 9 + 6, "shove": 18}


def moves_thug(h):
    stand = h("idle")[0]
    return {"idle": h("idle"), "walk": h("run"), "run": h("run"), "swipe": join([stand], 4, h("w1", 3), h("s1"), h("f1")), "haymaker": join(h("w2"), h("s2"), h("f2"), 6, [stand]),
            "heavy": join([stand], 5, h("wh"), h("sh"), 14, [stand]), "rush": join([stand], 4, h("w3"), h("s3"), h("f3"), 6, [stand]), "hurt": h("hurt"),
            "stagger": h("down", 0, 13), "down": h("down")}, {"swipe": 1 + 4 + 9 + 6, "haymaker": 12 + 4, "heavy": 1 + 5 + 24 + 4, "rush": 1 + 4 + 12 + 6}


def aim(p, palm, way, down=(0, -1, 0), chest=True, left=0.56):
    """Both hands on the shotgun: where the right palm is (from the breast), which way the barrels point, and which way its underside is"""
    way = np.array(way, float) / np.linalg.norm(way)
    down = np.array(down, float) - way * (way @ np.array(down, float))
    down /= np.linalg.norm(down)
    p = p.copy()
    at = np.array(palm, float) + (p.joints()[3] if chest else 0)
    hand = np.stack([way, down, np.cross(way, down)], 1) @ np.stack([BLADE, UNDER, np.cross(BLADE, UNDER)], 1).T
    p.reach(13, at - hand @ (GRIP - REST[15]), [-1, -0.8, -0.3])
    p.r[15] = hand
    p.reach(9, at + way * left * GUN * 1.15 - p.r[10] @ [0.09, 0, 0], [0.8, -1, 0])
    return p


def moves_enforcer(h):
    low = dict(palm=[-0.20, -0.46, 0.20], way=[0.50, 0.72, 0.42], left=0.46)
    level = dict(palm=[-0.17, 0.06, 0.20], way=[0.06, -0.02, 1])
    idle, walk = [aim(p, **low) for p in h("idle")], [aim(p, **low) for p in h("walk")]
    stand, plain = idle[0], h("idle")[0]
    lean = plain.copy().turn("Spine02", 5)
    lean.reach(16, np.array([0.16, 0.13, 0.42]), [0, 0.2, 1])
    up = aim(lean, **level)
    kicked = lean.copy().turn("Spine02", -17, -8)
    kicked.hips += [0, 0, -0.08]
    kick = aim(kicked, [-0.19, 0.04, 0.06], [0.04, 0.55, 1])
    rest = aim(lean, [-0.18, -0.10, 0.17], [0.1, 0.12, 1])
    shoot = keys((0, stand), (12, up), (20, up), (22, kick, 1), (30, rest), (36, rest), (46, stand))
    high = plain.copy().turn("Spine02", -14, -14)
    high = aim(high, [-0.16, 0.42, 0.02], [0.1, 0.55, -1], (0, 1, 0.2), left=0.42)
    hit = plain.copy().turn("Spine02", 34, 20)
    hit.hips += [0, -0.14, 0.2]
    hit.reach(16, np.array([0.14, 0.13, 0.62]), [0, 0.2, 1])
    deep = aim(hit.copy().turn("Spine02", 8), [-0.08, -0.40, 0.44], [0.05, 0.9, -0.42], (0, 0.3, 1), left=0.42)
    hit = aim(hit, [-0.10, -0.16, 0.48], [0.05, 0.7, -0.75], (0, 0.75, 0.7), left=0.42)
    stock = keys((0, stand), (15, high), (20, high), (24, hit, 1), (27, deep), (34, deep), (48, stand))
    cock = plain.copy().turn("Spine02", -4, 26)
    cock.reach(20, cock.joints()[20] + np.array([0.02, -0.28, 0.24]), [0, 0.6, 1])
    out = plain.copy().turn("Spine02", -20, 30)
    out.reach(20, out.joints()[20] + np.array([0.10, 0.02, 0.82]), [0, 1, 0.3]).turn("RightFoot", -55)
    cock, out = [aim(p, [-0.2, -0.30, 0.16], [0.6, 0.25, 0.6]) for p in (cock, out)]
    boot = keys((0, stand), (10, cock), (13, cock), (17, out, 1), (21, out), (28, cock), (38, stand))
    solved = [[p if isinstance(p, Pose) else mix(*p) for p in clip] for clip in (shoot, stock, boot)]
    shoot, stock, boot = [[both(p) for p in clip] for clip in solved]
    return {"idle": idle, "walk": walk, "shoot": shoot, "heavy": stock, "boot": boot, "hurt": h("hurt"),
            "stagger": h("down", 0, 13), "down": h("down")}, {"shoot": 20, "heavy": 24, "boot": 17}


def grip(p, palm, way, pole=(-1, -0.8, -0.3)):
    """The right palm to a point, seen from the breast, and what it holds pointing the given way"""
    for _ in range(2):                            # the hand turns about the palm, so once more after it has turned
        p.r[15] = between(p.r[15] @ BLADE, np.array(way, float)) @ p.r[15]
        hand = p.r[15].copy()
        p.reach(13, np.array(palm, float) + p.joints()[3] - hand @ (GRIP - REST[15]), pole)
        p.r[15] = hand
    return p


def left(p, to, pole=(0.8, -1, 0)):
    return p.reach(9, np.array(to, float) + p.joints()[3], pole)


def body(p, x=0, y=0, hips=(0, 0, 0), step=None):
    """Leans and turns the back, shifts the hips, and puts the left foot somewhere"""
    p = p.copy().turn("Spine02", x, y)
    p.hips += hips
    return p.reach(16, np.array(step, float), [0, 0.2, 1]) if step else p


def solve(*held):
    return [p if isinstance(p, Pose) else mix(*p) for p in keys(*held)]


def spin(clip, first, last):
    """One whole turn to his left between two pictures"""
    out = []
    for i, p in enumerate(clip):
        m, p = turn([0, 1, 0], 360 * soft(np.clip((i - first) / (last - first), 0, 1))), p.copy()
        p.r, p.hips = np.einsum("ij,bjk->bik", m, p.r), m @ p.hips
        out.append(p)
    return out


def basics(h):
    return {"idle": h("idle"), "walk": h("walk"), "stagger": h("down", 0, 13), "down": h("down")}


def three(h):
    """The hero's three blows, one after another, and the big one over the head"""
    stand = h("idle")[0]
    return ({"swipe": join([stand], 4, h("w1", 3), h("s1"), h("f1")), "haymaker": join(h("w2"), h("s2"), h("f2"), 6, [stand]),
             "third": join([stand], 6, h("w3"), h("s3"), h("f3"), 6, [stand]), "heavy": join([stand], 5, h("wh"), h("sh"), 14, [stand])},
            {"swipe": 20, "haymaker": 16, "third": 1 + 6 + 12 + 6, "heavy": 34})


def moves_repo(h):
    stand = h("idle")[0]
    clips, hits = three(h)
    up = grip(body(stand, -12, -16), [-0.24, 0.50, -0.02], [0.3, 0.75, -0.5])
    round_ = grip(body(stand, -10, 6), [-0.10, 0.52, 0.06], [-0.6, 0.7, 0.3])
    out = grip(body(stand, 20, 26, (0, -0.08, 0.2), (0.12, 0.13, 0.60)), [-0.08, 0.02, 0.52], [0.05, 0.0, 1])
    pull = grip(body(stand, -8, -18, (0, -0.06, -0.06)), [-0.30, -0.20, 0.10], [0.2, 0.0, 1])
    clips["chain"] = solve((0, stand), (9, up), (15, round_), (21, up), (25, out, 1), (32, out), (39, pull), (52, stand))
    ram = shield(grip(body(stand, 16, 20, (0, -0.10, 0)), [-0.34, -0.40, -0.10], [-0.2, -0.6, -0.7]), stand, [0.25, 0.0, 1], 31)
    lean = ram.copy().turn("Spine02", 8, 6)
    clips["charge"] = solve((0, stand), (12, ram), (18, ram), (22, lean, 1), (27, lean), (44, stand))
    run = []
    for p in h("run"):
        p.turn("Spine02", 6, 24)
        run.append(shield(grip(p, [-0.34, -0.40, -0.10], [-0.2, -0.6, -0.7]), stand, [0.25, 0.0, 1], 31))
    wide = shield(grip(body(stand, -16, 6), [-0.50, 0.25, 0.10], [-0.6, 0.6, 0.3]), stand, [0.95, -0.1, 0.0], 80)
    clips["roar"] = solve((0, stand), (12, wide), (38, wide), (48, stand))
    clips["open"] = [shield(p, stand, [0.85, -0.5, -0.3], 95) for p in h("idle")]      # after a parry: the door hangs aside
    return {**basics(h), "run": run, **clips}, {**hits, "chain": 25, "charge": 22}


def moves_board(h):
    stand = h("idle")[0]
    clips, hits = three(h)
    draw = grip(body(stand, -6, -26, (0, -0.06, -0.12)), [-0.36, 0.02, -0.12], [0.25, 0.0, 1])
    thrust = left(grip(body(stand, 22, 34, (0, -0.12, 0.26), (0.10, 0.13, 0.72)), [-0.06, 0.05, 0.54], [0.05, -0.05, 1]), [0.35, 0.1, -0.35])
    clips["lunge"] = solve((0, stand), (12, draw), (18, draw), (22, thrust, 1), (28, thrust), (44, stand))
    clips["leap"] = [thrust.copy() for _ in range(6)]
    high = left(grip(body(stand, -12, 0), [-0.10, 0.50, 0.30], [0.05, -1, 0.1]), [0.10, 0.45, 0.30])
    down = left(grip(body(stand, 24, 4, (0, -0.16, 0.06)), [-0.08, -0.24, 0.44], [0, -1, 0.05]), [0.10, -0.20, 0.44])
    clips["stomp"] = solve((0, stand), (12, high), (18, high), (21, down, 1), (30, down), (46, stand))
    open_ = left(grip(body(stand, -12, 24), [-0.52, 0.12, 0.10], [-0.7, 0.5, 0.4]), [0.55, 0.12, 0.10])
    shut = left(grip(body(stand, 18, 30, (0, -0.06, 0.2), (0.12, 0.13, 0.60)), [-0.07, -0.02, 0.50], [0.35, 0.5, 0.8]), [0.09, -0.02, 0.50])
    clips["grab"] = solve((0, stand), (12, open_), (18, open_), (21, shut, 1), (30, shut), (46, stand))
    back = left(body(stand, 0, -24), [-0.28, -0.05, 0.25])
    fling = left(body(stand, 8, 26), [0.38, 0.22, 0.42])
    clips["cast"] = solve((0, stand), (11, back), (16, back), (20, fling, 1), (32, fling), (44, stand))
    call = left(grip(body(stand, -16, 10), [-0.30, 0.55, 0.12], [-0.1, 1, 0.1]), [0.50, 0.20, 0.20])
    clips["call"] = solve((0, stand), (14, call), (22, call), (34, call), (46, stand))
    level = grip(body(stand, 4, 0, (0, -0.10, 0)), [-0.48, -0.05, 0.10], [-1, 0.05, 0.2])
    clips["whirl"] = spin(solve((0, stand), (10, level), (34, level), (46, stand)), 12, 32)
    clips["roar"] = [p.copy() for p in clips["call"]]
    return {**basics(h), **clips}, {**hits, "lunge": 22, "stomp": 21, "grab": 21, "cast": 20, "call": 24, "whirl": 20}


def moves_foreman(h):
    stand = h("idle")[0]
    clips, hits = three(h)
    up = left(grip(body(stand, -14, 22), [-0.40, -0.25, 0.10], [-0.2, -0.4, 0.8]), [0.16, 0.52, 0.08], [1, 0.3, 0])
    slam = left(body(stand, 38, -10, (0, -0.20, 0.10), (0.14, 0.13, 0.60)), [0.10, -0.42, 0.40])
    clips["bucket"] = solve((0, stand), (13, up), (20, up), (24, slam, 1), (32, slam), (48, stand))
    over = left(body(stand, 10, -40), [-0.30, -0.10, 0.36])
    away = left(body(stand, 4, 52), [0.52, 0.06, 0.16])
    clips["backhand"] = solve((0, slam), (8, over), (12, over), (15, away, 1), (24, away), (40, stand))
    low = grip(body(stand, -4, -20, (0, -0.08, -0.08)), [-0.40, -0.25, -0.05], [0.1, -0.1, 1])
    into = grip(body(stand, 20, 22, (0, -0.12, 0.14), (0.14, 0.13, 0.62)), [-0.12, -0.18, 0.50], [0.05, -0.12, 1])
    clips["charge"] = solve((0, stand), (12, low), (18, low), (22, into, 1), (28, into), (44, stand))
    run = [grip(p.turn("Spine02", 8, 18), [-0.12, -0.18, 0.50], [0.05, -0.12, 1]) for p in h("run")]
    scoop = left(body(stand, 18, -30, (0, -0.10, 0)), [0.05, -0.50, 0.15])
    hurl = left(body(stand, 6, 30), [0.25, 0.32, 0.45])
    clips["cast"] = solve((0, stand), (10, scoop), (15, scoop), (19, hurl, 1), (30, hurl), (44, stand))
    open_ = left(grip(body(stand, -14, 24), [-0.55, 0.05, 0.10], [-0.6, 0.1, 0.8]), [0.55, 0.05, 0.10])
    shut = left(grip(body(stand, 20, 28, (0, -0.08, 0.2), (0.14, 0.13, 0.62)), [-0.14, -0.06, 0.48], [0.45, 0.0, 0.9]), [0.16, -0.06, 0.48])
    clips["grab"] = solve((0, stand), (12, open_), (18, open_), (21, shut, 1), (30, shut), (46, stand))
    level = left(grip(body(stand, 6, 0, (0, -0.12, 0)), [-0.50, -0.12, 0.08], [-1, -0.05, 0.2]), [0.52, -0.05, 0.05])
    clips["whirl"] = spin(solve((0, stand), (10, level), (34, level), (46, stand)), 12, 32)
    wide = left(grip(body(stand, -20, 16), [-0.50, 0.30, 0.10], [-0.5, 0.7, 0.4]), [0.52, 0.32, 0.10])
    clips["roar"] = solve((0, stand), (12, wide), (38, wide), (48, stand))
    return {**basics(h), "run": run, **clips}, {**hits, "bucket": 24, "backhand": 15, "charge": 22, "cast": 19, "grab": 21, "whirl": 20}


def both(p):
    """Between two held poses the left hand would slide off the gun: puts it back"""
    way = p.r[15] @ BLADE
    at = p.joints()[15] + p.r[15] @ (GRIP - REST[15])
    now = p.joints()[11] + p.r[10] @ [0.09, 0, 0]
    return p.reach(9, at + way * np.clip((now - at) @ way, 0.3, 0.56 * GUN * 1.15) - p.r[10] @ [0.09, 0, 0], [0.8, -1, 0])


def dyed(skin, tone):
    """The hero's coat in another colour; what is teal on him is red wax on them"""
    a = np.asarray(skin.convert("RGBA")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    teal = np.minimum(g, b) - r > 10
    grey = a[..., :3].mean(2)
    coat = (grey < 85) & (a[..., :3].max(2) - a[..., :3].min(2) < 30) & ~teal
    a[teal, :3] = g[teal, None] * [0.95, 0.16, 0.22]
    a[coat, :3] = np.minimum(255, grey[coat, None] * [1.2, 1.15, 1.15] + [5, 4, 4]) * np.array(tone) ** (1 / 2.2)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main():
    global REST, GRIP, BLADE, UNDER
    kits, raw = json.load(open(sys.argv[1])), sys.argv[3]
    os.makedirs(raw, exist_ok=True)
    p, j, w, full, more = wear.read(sys.argv[2])
    n = len(p)
    normal = np.frombuffer(more.read(n * 12), np.float32).reshape(-1, 3)
    uv = np.frombuffer(more.read(n * 8), np.float32).reshape(-1, 2)
    tris = np.frombuffer(more.read(int(np.frombuffer(more.read(4), np.int32)[0]) * 4), np.int32).reshape(-1, 3)
    count = int(np.frombuffer(more.read(4), np.int32)[0])
    rows = np.frombuffer(more.read(count * 24 * 48), np.float32).reshape(count, 24, 3, 4).astype(float)
    info = json.loads(more.read())
    REST = np.zeros((24, 3))                     # where the joints sit: the one point a bone and the next always agree on
    REST[0] = [0, 1.0, -0.04]
    for b in range(1, 24):
        up = PARENT[b]
        if BONES[b] in ("Spine", "head_end", "headfront"):      # these never turn by themselves
            REST[b] = [0, 1.469, -0.066] if b == 3 else REST[up] + [0, 0.1, 0]
            continue
        a, y = rows[:, b, :, :3] - rows[:, up, :, :3], rows[:, up, :, 3] - rows[:, b, :, 3]
        REST[b] = np.linalg.lstsq(a.reshape(-1, 3), y.ravel(), rcond=None)[0]
    hold = np.array(info["hand"][0])             # the middle of the fist, the way a blade points and the way across it
    wrist = rows[0, 15]
    GRIP, BLADE, across = wrist[:, :3].T @ (hold[:3] - wrist[:, 3]), wrist[:, :3].T @ hold[3:6], wrist[:, :3].T @ hold[6:]
    UNDER = np.cross(across, BLADE)
    hero = Hero(rows, info)
    skin = Image.open(os.path.join(wear.ART, "hero.webp"))
    strip = Image.fromarray(wear.strip(kits["names"], kits["cols"]))
    for kind, moves in {"guard": moves_guard, "thug": moves_thug, "enforcer": moves_enforcer, "repo": moves_repo, "board": moves_board, "foreman": moves_foreman}.items():
        if sys.argv[4:] and kind not in sys.argv[4:]:
            continue
        size = np.array(SIZE[kind])
        long = GUN if kind == "enforcer" else 1.0
        palm = np.concatenate([np.stack([across, BLADE * long, UNDER], 1), GRIP[:, None]], 1)
        P, N, U, J, W, I = wear.fit(kits["kits"][kind], np.array(kits["pose"]), p, full, palm)
        man = kind not in MACHINE
        top = skin.height if man else 0
        whole = Image.new("RGBA", (skin.width, top + strip.height))
        if man:
            whole.paste(dyed(skin, CLOTH[kind]), (0, 0))
        whole.paste(strip, (0, top))
        whole.save(os.path.join(wear.ART, kind + ".webp"), quality=92, alpha_quality=100, exact=True)
        share = top / whole.height
        U = U * [1, 1 - share] + [0, share]
        if man:
            P, N, J, W = np.concatenate([p, P]), np.concatenate([normal, N]), np.concatenate([j, J]), np.concatenate([np.round(w * 255), W])
            U, I = np.concatenate([uv * [1, share], U]), np.concatenate([tris, I + n])
            ground, pull = p, full
        else:                                        # it stands on what it is made of, but for what is in its hands
            solid = ~np.isin(J[:, 0], [11, 15])
            ground, pull = P[solid], np.zeros((solid.sum(), 24))
            for k in range(4):
                np.add.at(pull, (np.arange(len(pull)), J[solid, k]), W[solid, k] / 255)
        J = J.astype(int)
        clips, hits = moves(hero)
        out, touch, at, first = [], [], {}, 0
        main_ = np.isin(pull.argmax(1), sum(FEET, []))
        limbs = [np.isin(pull.argmax(1)[main_], f) for f in FEET]
        for name, poses in clips.items():
            for t, pose in enumerate(poses):
                m = pose.rows()
                low = ((pull @ m[:, 1, :3]) * ground).sum(1) + pull @ m[:, 1, 3]
                m[:, 1, 3] -= low.min()
                m = m * size[None, :, None]
                out.append(m)
                q = np.einsum("nb,bij->nij", pull[main_], m)
                q = np.einsum("nij,nj->ni", q[:, :, :3], ground[main_]) + q[:, :, 3]
                on = [q[l & (q[:, 1] < 0.095 * size[1])] for l in limbs]
                touch.append([[round(float(x), 3) for x in (*(g[:, [0, 2]].min(0) + g[:, [0, 2]].max(0)) / 2, np.ptp(g[:, 0]) * 0.5 + np.ptp(g[:, 2]) * 0.5)] for g in on if len(g) > 8])
            at[name] = [first, len(poses), int(name in ("idle", "walk", "run", "open"))]
            first += len(poses)
        table = np.array(out, np.float32)
        wear.write(raw, kind, [P, N, U, J, W, I, table])
        json.dump({"kind": kind, "clips": at, "touch": touch, "points": len(P), "faces": len(I), "bones": 24, "rows": len(out), "high": round(float(np.ptp(p[:, 1]) * size[1]), 3)}, open(os.path.join(raw, kind + ".json"), "w"))
        walks = {c: round(STRIDE["run" if kind == "thug" else c] * float(size[2]), 3) for c in ("walk", "run") if c in clips}
        json.dump({"clips": {"f_" + c: v[:2] for c, v in at.items()}, "hits": hits, "walks": walks}, open(os.path.join(BEASTS, "beast_%s.json" % kind), "w"))
        print(kind, {c: v[1] for c, v in at.items()}, len(P), "points", len(I), "triangles")


if __name__ == "__main__":
    main()
