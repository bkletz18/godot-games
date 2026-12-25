"""Moves for the hero made by hand, on top of the ones bodies.py gave him. Needs no model: his joints are worked out from the moves he already has.

godot --headless --path ../.. -s res://tools/anim/bodies_open.gd -- hero raw/      python keyed.py hero_keys.json raw/      then bodies_bake.gd as always.
Moves of the same name that are already there are made again, so it can be run as often as you like.

A move: {"n": pictures (60 a second), "keys": [...]}. "fine" makes that many for each of them, for quick cuts. A key is a whole pose:
  at: its picture. from: [move, picture] the pose it starts from. ease: how he gets there: "in" speeds up, "out" lands softly, "smooth", "line"
  turn: {joint: [forward, turned to his left, leaning to his right]} in degrees, measured from the way he faces. An arm or a leg goes forward with less than 0
  hips: [ahead, up, left] metres on top of that pose. air: metres his lowest point is off the ground
  feet, hands: {"Left": [ahead, up, left], "Right": ...} metres from the middle of the ground under him to the ankle or the wrist. knees and elbows follow
  elbow: {"Right": [ahead, up, left]} the way an elbow points. blade: [ahead, up, left] the way his weapon points"""
import json
import os
import sys

import numpy as np

import rig
from bodies import BLADE, GRIP
from rig import between, mix, turn

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = {"Spine02": "Hips", "Spine01": "Spine02", "Spine": "Spine01", "neck": "Spine", "Head": "neck", "head_end": "Head", "headfront": "Head",
          "LeftUpLeg": "Hips", "LeftLeg": "LeftUpLeg", "LeftFoot": "LeftLeg", "LeftToeBase": "LeftFoot", "LeftShoulder": "Spine", "LeftArm": "LeftShoulder", "LeftForeArm": "LeftArm", "LeftHand": "LeftForeArm",
          "RightUpLeg": "Hips", "RightLeg": "RightUpLeg", "RightFoot": "RightLeg", "RightToeBase": "RightFoot", "RightShoulder": "Spine", "RightArm": "RightShoulder", "RightForeArm": "RightArm", "RightHand": "RightForeArm"}
EASE = {"in": lambda k: k ** 2.2, "out": lambda k: 1 - (1 - k) ** 2.5, "smooth": lambda k: k * k * (3 - 2 * k), "line": lambda k: k}


def way(v):
    """[ahead, up, left] to the body's own x, y, z"""
    return np.array([v[2], v[1], v[0]], float)


class Hero:
    def __init__(self, raw):
        self.path = os.path.join(raw, "hero")
        self.info = json.load(open(self.path + ".json"))
        n, f, b, r = [int(self.info[k]) for k in ("points", "faces", "bones", "rows")]
        data = open(self.path + ".bin", "rb").read()
        at = n * (12 + 12 + 8 + 4 + 4) + f * 12
        self.mesh = data[:at]
        self.rows = np.frombuffer(data, np.float32, offset=at).reshape(r, b, 3, 4).astype(float)
        moves = np.load(os.path.join(HERE, "moves.npz"))
        self.names = [str(x) for x in moves["names"]]
        self.up = [self.names.index(PARENT[x]) if x in PARENT else None for x in self.names]
        self.order = sorted(range(b), key=lambda i: rig._depth(self.up, i))
        p = np.frombuffer(data, np.float32, n * 3).reshape(-1, 3).astype(float)
        j = np.frombuffer(data, np.uint8, n * 4, n * 32).reshape(-1, 4).astype(int)
        w = np.frombuffer(data, np.uint8, n * 4, n * 36).reshape(-1, 4).astype(float)
        self.body = {"p": p, "j": j, "w": w / w.sum(1, keepdims=True)}
        q, a = self.rows[..., :3], self.rows[..., 3]
        self.rest = moves["rest"].astype(float) * 1.9 / 1.79
        for i in self.order:                              # a joint is the one place that two bones always agree on
            if self.up[i] is None or self.names[i] in ("head_end", "headfront"):
                continue
            k = self.up[i]
            lines, ends = (q[:, k] - q[:, i]).reshape(-1, 3), (a[:, i] - a[:, k]).reshape(-1)
            where, _, rank, _ = np.linalg.lstsq(lines, ends, rcond=1e-3)
            if rank == 3 and np.linalg.norm(where - self.rest[i]) < 0.15:
                self.rest[i] = where
        self.i = {x: k for k, x in enumerate(self.names)}

    def places(self, q, hips):
        p = np.zeros((len(self.names), 3))
        for i in self.order:
            p[i] = hips if self.up[i] is None else p[self.up[i]] + q[self.up[i]] @ (self.rest[i] - self.rest[self.up[i]])
        return p

    def pose(self, clip, f):
        first, n, loop = [int(x) for x in self.info["clips"][clip]]
        i = min(int(f), n - 1)
        row = self.rows[first + i]
        q = row[:, :, :3].copy()
        return q, q[0] @ self.rest[0] + row[0, :, 3]

    def swing(self, q, joint, m):
        for i in self.order:
            if rig._under(self.up, i, self.i[joint]):
                q[i] = m @ q[i]

    def reach(self, q, hips, limb, to, pole):
        """Bends a leg or an arm so that its ankle or wrist is at `to`"""
        a, b, c = [self.i[x] for x in limb]
        p = self.places(q, hips)
        la, lb = np.linalg.norm(self.rest[b] - self.rest[a]), np.linalg.norm(self.rest[c] - self.rest[b])
        d = to - p[a]
        far = np.clip(np.linalg.norm(d), abs(la - lb) + 0.02, (la + lb) * 0.995)
        d = d / np.linalg.norm(d)
        side = pole - d * (pole @ d)
        side /= max(np.linalg.norm(side), 1e-6)
        along = (la * la - lb * lb + far * far) / (2 * far)
        knee = p[a] + d * along + side * np.sqrt(max(la * la - along * along, 0))
        end = q[c].copy()
        self.swing(q, limb[0], between(p[b] - p[a], knee - p[a]))
        p = self.places(q, hips)
        self.swing(q, limb[1], between(p[c] - p[b], p[a] + d * far - p[b]))
        if "Foot" in limb[2]:                             # a foot stays as flat as it was
            m = end @ q[c].T
            self.swing(q, limb[2], m)

    def key(self, k):
        q, hips = self.pose(*k["from"])
        low = rig.bend(self.body, self.rest, q, self.places(q, hips))[:, 1].min()
        hips = hips - [0, low, 0] + way(k.get("hips", [0, 0, 0]))
        order = lambda e: self.order.index(self.i[e[0]])
        for joint, (x, y, z) in sorted(k.get("turn", {}).items(), key=order):
            self.swing(q, joint, turn([0, 1, 0], y) @ turn([0, 0, 1], z) @ turn([1, 0, 0], x))
        for side, to in k.get("hands", {}).items():
            pole = way(k.get("elbow", {}).get(side, [-0.3, -1, 0.5 if side == "Left" else -0.5]))
            self.reach(q, hips, [side + "Arm", side + "ForeArm", side + "Hand"], way(to), pole)
        if "blade" in k:
            h = self.i["RightHand"]
            aim = way(k["blade"])
            q[h] = between(q[h] @ BLADE, aim) @ q[h]
        for side, to in k.get("feet", {}).items():
            self.reach(q, hips, [side + "UpLeg", side + "Leg", side + "Foot"], way(to), self.knee(q, side))
            if to[1] < 0.2:                               # on the ground: the sole lies flat, the toes stay where they pointed
                f, t = self.i[side + "Foot"], self.i[side + "ToeBase"]
                p = q[f] @ (self.rest[t] - self.rest[f])
                flat = np.array([p[0], self.rest[t][1] - self.rest[f][1], p[2]])
                flat[[0, 2]] *= np.sqrt(max(p @ p - flat[1] ** 2, 0)) / max(np.hypot(p[0], p[2]), 1e-6)
                self.swing(q, side + "Foot", between(p, flat))
        p = self.places(q, hips)
        return q, hips, p[[self.i["LeftFoot"], self.i["RightFoot"]]], k.get("air", 0.0)

    def knee(self, q, side):
        """Knees bend the way the thighs' fronts look"""
        v = q[self.i["Hips"]] @ np.array([0.25 if side == "Left" else -0.25, 0, 1.0])
        return v + [0, 0.2, 0]

    def move(self, clip):
        keys = [(k, self.key(k)) for k in clip["keys"]]
        out = []
        for f in np.arange(0, clip["n"], 1 / clip.get("fine", 1)):
            i = max(0, sum(k["at"] <= f for k, _ in keys) - 1)
            a, b = keys[i], keys[min(i + 1, len(keys) - 1)]
            k = 0.0 if a is b else EASE[b[0].get("ease", "smooth")]((f - a[0]["at"]) / (b[0]["at"] - a[0]["at"]))
            a, b = a[1], b[1]
            q = np.array([mix(x, y, k) for x, y in zip(a[0], b[0])])
            hips = a[1] * (1 - k) + b[1] * k
            for s, side in enumerate(("Left", "Right")):
                self.reach(q, hips, [side + "UpLeg", side + "Leg", side + "Foot"], a[2][s] * (1 - k) + b[2][s] * k, self.knee(q, side))
            p = self.places(q, hips)
            low = rig.bend(self.body, self.rest, q, p)[:, 1].min()
            p[:, 1] += a[3] * (1 - k) + b[3] * k - low
            out.append((q, p))
        return out

    def add(self, clips):
        old = [int(c[0]) for x, c in self.info["clips"].items() if x in clips]
        cut = min(old) if old else len(self.rows)
        gone = [x for x, c in self.info["clips"].items() if int(c[0]) >= cut]
        if any(x not in clips for x in gone):
            sys.exit("moves made by hand must come last: %s" % gone)
        for x in gone:
            del self.info["clips"][x]
        rows, hand = [self.rows[:cut]], self.info["hand"][:cut]
        touch = self.info["touch"][:cut]
        main = self.body["j"][np.arange(len(self.body["p"])), self.body["w"].argmax(1)]
        limbs = [np.isin(main, [i for i, x in enumerate(self.names) if x.startswith(s) and (("Hand" in x) if h else ("Foot" in x or "Toe" in x))]) for s in ("Left", "Right") for h in (False, True)]
        first, wrist = cut, self.i["RightHand"]
        for name, clip in clips.items():
            for q, p in self.move(clip):
                at = p - np.einsum("nab,nb->na", q, self.rest)
                rows.append(np.concatenate([q, at[:, :, None]], 2)[None])
                hand.append(np.round([*(p[wrist] + q[wrist] @ GRIP), *(q[wrist] @ BLADE), *(q[wrist] @ [1, 0, 0])], 4).tolist())
                v = rig.bend(self.body, self.rest, q, p)
                touch.append([[round(float(c), 3) for c in (*(g[:, [0, 2]].min(0) + g[:, [0, 2]].max(0)) / 2, np.ptp(g[:, 0]) * 0.5 + np.ptp(g[:, 2]) * 0.5)] for l in limbs for g in [v[l & (v[:, 1] < 0.095)]] if len(g) > 8])
            self.info["clips"][name] = [first, int(clip["n"] * clip.get("fine", 1)), 0]
            first = len(hand)
        self.info.update(hand=hand, touch=touch, rows=first)
        with open(self.path + ".bin", "wb") as f:
            f.write(self.mesh)
            f.write(np.concatenate(rows).astype(np.float32).tobytes())
        json.dump(self.info, open(self.path + ".json", "w"))
        print("hero:", {x: int(clips[x]["n"]) for x in clips}, first, "pictures")


if __name__ == "__main__":
    Hero(sys.argv[2]).add(json.load(open(sys.argv[1])))
