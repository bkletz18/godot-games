"""The company's Guard and the rivals' Thug and Enforcer: the hero's body in clothes of their own (outfits/kit.js), with what they hold in their hands and moves of their own.
Their moves are pieces of the hero's, joined, or worked out here from a few held poses. The game decides when a blow lands; "hits" says which picture that is.

python foes.py outfits/kits.json <hero.raw from outfits_bake.gd> <raw folder>      see README.md, "Guard, Thug and Enforcer"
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
CLOTH = {"guard": (0.85, 0.83, 0.86), "thug": (1.25, 0.78, 0.5), "enforcer": (0.62, 0.55, 0.52)}      # what their coat is dyed
SIZE = {"guard": (1.0, 1.0, 1.0), "thug": (0.965, 1.0, 0.965), "enforcer": (1.2, 1.09, 1.2)}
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
    for kind, moves in {"guard": moves_guard, "thug": moves_thug, "enforcer": moves_enforcer}.items():
        size = np.array(SIZE[kind])
        long = GUN if kind == "enforcer" else 1.0
        palm = np.concatenate([np.stack([across, BLADE * long, UNDER], 1), GRIP[:, None]], 1)
        P, N, U, J, W, I = wear.fit(kits["kits"][kind], np.array(kits["pose"]), p, full, palm)
        whole = Image.new("RGBA", (skin.width, skin.height + strip.height))
        whole.paste(dyed(skin, CLOTH[kind]), (0, 0))
        whole.paste(strip, (0, skin.height))
        whole.save(os.path.join(wear.ART, kind + ".webp"), quality=92, alpha_quality=100, exact=True)
        share = skin.height / whole.height
        P, N, J, W = np.concatenate([p, P]), np.concatenate([normal, N]), np.concatenate([j, J]).astype(int), np.concatenate([np.round(w * 255), W])
        U = np.concatenate([uv * [1, share], U * [1, 1 - share] + [0, share]])
        I = np.concatenate([tris, I + n])
        clips, hits = moves(hero)
        out, touch, at, first = [], [], {}, 0
        main_ = np.isin(full.argmax(1), sum(FEET, []))
        limbs = [np.isin(full.argmax(1)[main_], f) for f in FEET]
        for name, poses in clips.items():
            for t, pose in enumerate(poses):
                m = pose.rows()
                low = np.einsum("nb,bj,nj->n", full, m[:, 1, :3], p) + full @ m[:, 1, 3]
                m[:, 1, 3] -= low.min()
                m = m * size[None, :, None]
                out.append(m)
                q = np.einsum("nb,bij->nij", full[main_], m)
                q = np.einsum("nij,nj->ni", q[:, :, :3], p[main_]) + q[:, :, 3]
                on = [q[l & (q[:, 1] < 0.095)] for l in limbs]
                touch.append([[round(float(x), 3) for x in (*(g[:, [0, 2]].min(0) + g[:, [0, 2]].max(0)) / 2, np.ptp(g[:, 0]) * 0.5 + np.ptp(g[:, 2]) * 0.5)] for g in on if len(g) > 8])
            at[name] = [first, len(poses), int(name in ("idle", "walk", "run"))]
            first += len(poses)
        table = np.array(out, np.float32)
        wear.write(raw, kind, [P, N, U, J, W, I, table])
        json.dump({"kind": kind, "clips": at, "touch": touch, "points": len(P), "faces": len(I), "bones": 24, "rows": len(out), "high": round(float(np.ptp(p[:, 1]) * size[1]), 3)}, open(os.path.join(raw, kind + ".json"), "w"))
        walks = {c: round(STRIDE["run" if kind == "thug" else c] * float(size[2]), 3) for c in ("walk", "run") if c in clips}
        json.dump({"clips": {"f_" + c: v[:2] for c, v in at.items()}, "hits": hits, "walks": walks}, open(os.path.join(BEASTS, "beast_%s.json" % kind), "w"))
        print(kind, {c: v[1] for c, v in at.items()}, len(P), "points", len(I), "triangles")


if __name__ == "__main__":
    main()
