"""Reads rigged GLB models and works out where every point of a body is while it makes somebody else's move. Only numpy."""
import io
import json
import struct

import numpy as np

KINDS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
# The next joint along each limb. These are lined up between two bodies; the trunk keeps its own hunch.
LIMBS = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
         "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
FOLLOW = {"LeftHand": "LeftForeArm", "RightHand": "RightForeArm"}      # turned the way the bone before them was


def quat_to_mat(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
                     2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                     2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1).reshape(x.shape + (3, 3))


def turn(axis, degrees):
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    h = np.radians(degrees) / 2
    return quat_to_mat(np.append(a * np.sin(h), np.cos(h)))


def between(a, b):
    """The smallest turn that takes direction a to direction b"""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    axis = np.cross(a, b)
    if np.linalg.norm(axis) < 1e-6:
        return np.eye(3)
    return turn(axis, np.degrees(np.arctan2(np.linalg.norm(axis), a @ b)))


def pure(m):
    """The turn inside a matrix that may also scale"""
    u, _, v = np.linalg.svd(m)
    return u @ v


class Model:
    def __init__(self, path):
        raw = open(path, "rb").read()
        size = struct.unpack("<I", raw[12:16])[0]
        self.j = json.loads(raw[20:20 + size])
        self.bin = raw[28 + size:]
        self.nodes = self.j["nodes"]
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}
        if "skins" not in self.j:                             # a body without bones: legs.py gives it some
            return
        skin = self.j["skins"][0]
        self.joints = skin["joints"]
        self.names = [self.nodes[i]["name"] for i in self.joints]
        self.unbind = self.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.rest = np.linalg.inv(self.unbind)[:, :3, 3]                  # where each joint sits in the resting body

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        kind, wide = np.dtype(KINDS[a["componentType"]]), WIDTH[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", 0) or kind.itemsize * wide
        rows = np.ndarray((a["count"], wide), kind, self.bin, at, (step, kind.itemsize))
        if a.get("normalized"):
            return rows / float(np.iinfo(kind).max)
        return rows.copy()

    def body(self):
        """Points, triangles, texture places, and which joints pull each point how much"""
        node = next(n for n in self.nodes if "mesh" in n and ("skin" in n or "skins" not in self.j))
        out, base = {"p": [], "f": [], "uv": [], "j": [], "w": []}, 0
        for prim in self.j["meshes"][node["mesh"]]["primitives"]:
            a = prim["attributes"]
            p = self.read(a["POSITION"]).astype(float)
            out["p"].append(p)
            out["f"].append(self.read(prim["indices"]).reshape(-1, 3).astype(int) + base)
            out["uv"].append(self.read(a["TEXCOORD_0"]).astype(float))
            if "JOINTS_0" in a:
                out["j"].append(self.read(a["JOINTS_0"]).astype(int))
                w = self.read(a["WEIGHTS_0"]).astype(float)
                out["w"].append(w / w.sum(1, keepdims=True))
            base += len(p)
        return {k: np.concatenate(v) for k, v in out.items() if v}

    def picture(self):
        """The colour texture"""
        from PIL import Image
        m = self.j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        i = self.j["images"][self.j["textures"][m]["source"]]
        v = self.j["bufferViews"][i["bufferView"]]
        at = v.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.bin[at:at + v["byteLength"]])).convert("RGB")

    def move(self, fps=30):
        """The model's own move: how far each joint has turned from rest, and where the hips are, at each picture"""
        anim = self.j["animations"][0]
        tracks = {}
        for c in anim["channels"]:
            s = anim["samplers"][c["sampler"]]
            tracks[c["target"]["node"], c["target"]["path"]] = (self.read(s["input"])[:, 0], self.read(s["output"]).astype(float))
        end = max(t[-1] for t, _ in tracks.values())
        times = np.arange(int(round(end * fps)) + 1) / fps
        turns, hips = [], []
        for t in times:
            world = {}

            def place(i):
                if i in world:
                    return world[i]
                n = self.nodes[i]
                m = np.eye(4)
                if "matrix" in n:
                    m = np.array(n["matrix"], float).reshape(4, 4).T
                else:
                    q = self._at(tracks.get((i, "rotation")), t, n.get("rotation", [0, 0, 0, 1]), True)
                    s = self._at(tracks.get((i, "scale")), t, n.get("scale", [1, 1, 1]))
                    m[:3, :3] = quat_to_mat(q) * s
                    m[:3, 3] = self._at(tracks.get((i, "translation")), t, n.get("translation", [0, 0, 0]))
                world[i] = place(self.parent[i]) @ m if i in self.parent else m
                return world[i]

            turns.append([pure((place(i) @ self.unbind[k])[:3, :3]) for k, i in enumerate(self.joints)])
            hips.append(place(self.joints[self.names.index("Hips")])[:3, 3])
        return np.array(turns), np.array(hips)

    @staticmethod
    def _at(track, t, rest, spin=False):
        if track is None:
            return np.array(rest, float)
        ts, vs = track
        i = int(np.clip(np.searchsorted(ts, t) - 1, 0, max(0, len(ts) - 2)))
        if len(ts) == 1:
            return vs[0]
        k = np.clip((t - ts[i]) / max(ts[i + 1] - ts[i], 1e-9), 0, 1)
        a, b = vs[i], vs[i + 1]
        if spin and a @ b < 0:
            b = -b
        v = a + (b - a) * k
        return v / np.linalg.norm(v) if spin else v


def copy_move(model, turns, hips, names, rest, spread=None, nod=None, extra=None):
    """Makes `model` do a move that was made for another body.
    turns, hips: the move, as Model.move gives it. names, rest: the joints of the body it was made for. spread: {joint: degrees away from the trunk}.
    nod: {joint: degrees forward, less than 0 is up}. extra: for each picture {joint: [degrees forward, turned, sideways]} on top of the move,
    measured from the way the creature faces, so a leg or an arm goes forward with less than 0.
    Returns the turn and the place of each of the model's joints at each picture."""
    where = {n: i for i, n in enumerate(names)}
    mine = {n: i for i, n in enumerate(model.names)}
    lined = {}
    for a, b in LIMBS.items():
        lined[a] = between(model.rest[mine[b]] - model.rest[mine[a]], rest[where[b]] - rest[where[a]])
    for a, b in FOLLOW.items():
        lined[a] = lined[b]
    long = lambda r, w: np.linalg.norm(r[w["LeftUpLeg"]] - r[w["LeftLeg"]]) + np.linalg.norm(r[w["LeftLeg"]] - r[w["LeftFoot"]])
    size = long(model.rest, mine) / long(rest, where)
    above = [None if i not in model.parent or model.parent[i] not in model.joints else model.joints.index(model.parent[i]) for i in model.joints]
    order = sorted(range(len(above)), key=lambda i: _depth(above, i))
    q = np.zeros((len(turns), len(above), 3, 3))
    p = np.zeros((len(turns), len(above), 3))
    for t in range(len(turns)):
        for i in order:
            name = model.names[i]
            q[t, i] = turns[t, where[name]] @ lined.get(name, np.eye(3))
        for joint, degrees in (spread or {}).items():
            side = 1 if model.rest[mine[joint]][0] > 0 else -1
            trunk = q[t, mine["Hips" if "Leg" in joint else "Spine"]]
            out = trunk @ turn([0, 0, 1], degrees * side) @ trunk.T
            for i in order:
                if _under(above, i, mine[joint]):
                    q[t, i] = out @ q[t, i]
        bows = [(joint, q[t, mine[joint]] @ turn([1, 0, 0], degrees) @ q[t, mine[joint]].T) for joint, degrees in (nod or {}).items()]
        bows += [(joint, turn([0, 1, 0], y) @ turn([0, 0, 1], z) @ turn([1, 0, 0], x)) for joint, (x, y, z) in sorted((extra[t] if extra else {}).items(), key=lambda e: order.index(mine[e[0]]))]      # always the shoulder before the elbow
        for joint, bow in bows:
            for i in order:
                if _under(above, i, mine[joint]):
                    q[t, i] = bow @ q[t, i]
        for i in order:
            if above[i] is None:
                p[t, i] = model.rest[i] + (hips[t] - rest[where["Hips"]]) * size
            else:
                p[t, i] = p[t, above[i]] + q[t, above[i]] @ (model.rest[i] - model.rest[above[i]])
    return q, p


def add_tail(body, model, metres):
    """Gives a body a tail it was made without, hanging from the hips. metres: the points down its middle, each [behind, above, how thick], all in model units.
    Its colour is that of the skin nearest to where it starts. Returns which points are the tail and how far along it each one is."""
    hips = model.names.index("Hips")
    path = np.array([model.rest[hips] + [0, up, -back] for back, up, _ in metres])
    fine = np.linspace(0, len(path) - 1, 28)
    smooth = lambda v: np.array([np.interp(fine, range(len(v)), v[:, k]) for k in range(v.shape[1])]).T
    path, thick = smooth(path), np.interp(fine, range(len(metres)), [m[2] for m in metres])
    for _ in range(4):                                      # rounds the corners
        path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
    way = np.gradient(path, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    side = np.array([1.0, 0, 0])
    n, first = 10, len(body["p"])
    round_ = np.arange(n) * 2 * np.pi / n
    points = np.concatenate([c + r * (np.cos(round_)[:, None] * side + np.sin(round_)[:, None] * np.cross(side, w)) for c, w, r in zip(path, way, thick)])
    faces = [f for i in range(len(path) - 1) for k in range(n)
             for f in ([i * n + k, i * n + (k + 1) % n, (i + 1) * n + k], [i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k])]
    near = np.argmin(((body["p"] - path[2]) ** 2).sum(1))
    pull = np.zeros((len(points), body["w"].shape[1]))
    pull[:, 0] = 1
    for key, more in {"p": points, "f": np.array(faces) + first, "uv": np.repeat(body["uv"][near][None], len(points), 0), "j": np.full(pull.shape, hips), "w": pull}.items():
        body[key] = np.concatenate([body[key], more])
    return np.arange(first, first + len(points)), np.repeat(np.linspace(0, 1, len(path)), n)


def mix(a, b, k):
    """Between two turns, k from 0 to 1"""
    u, _, v = np.linalg.svd(a * (1 - k) + b * k)
    return u @ v


def _depth(above, i):
    return 0 if above[i] is None else 1 + _depth(above, above[i])


def _under(above, i, top):
    while i is not None:
        if i == top:
            return True
        i = above[i]
    return False


def bend(body, rest, q, p):
    """Where every point of the body is, given the turn and place of each joint"""
    out = np.zeros_like(body["p"])
    for k in range(body["j"].shape[1]):
        j = body["j"][:, k]
        out += body["w"][:, k, None] * (np.einsum("nab,nb->na", q[j], body["p"] - rest[j]) + p[j])
    return out
