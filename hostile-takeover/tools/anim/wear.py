"""Fits what outfits/kit.js draws (shoulders, masks, chains, spikes) onto the hero's true body, so that it moves with his bones.
Every part hangs on the bones that pull the skin beside it. Hard parts stay hard, chains bend link by link.

python wear.py outfits/kits.json <hero.raw from outfits_bake.gd> <raw folder>      see README.md, "Outfits"
Needs numpy and pillow."""
import json
import os
import sys

import numpy as np
from PIL import Image

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "bodies"))
KIND = {"sword": "blade", "gun": "gun", "bomb": "blast", "eng": "engineer", "mage": "mage", "med": "medic"}      # the names of the classes in data/gear.gd
HIPS, CHEST, HEAD = [0], [0, 1, 2, 3, 8, 12, 16, 20], 5
R_ARM, L_ARM = [13, 14, 15], [9, 10, 11]
CELL, WIDE, STRIP = 64, 1024, 128           # the strip of metals and cloths under the hero's skin
TONE = 0.58                                  # the game's moon is far brighter than the light the drawings were made in
PAPER = {"wax", "paper", "red", "you", "bone", "pearl", "glow", "ice", "sack", "ink", "lamp", "slit", "rust", "rustd", "hot", "violet", "stone", "stoned", "wood", "clothd", "blood", "light", "vio2"}      # what does not shine like metal

GLOW = {"glow": (181.6, 162.4, 132.8), "lamp": (255, 176, 84), "slit": (211, 187, 152), "hot": (255, 118, 24), "violet": (150, 84, 255), "blood": (214, 26, 44), "light": (255, 238, 208)}


def strip(names, cols):
    """One square for each material: from dark, facing away from the moon, to bright. Metal has a dark line across the middle, as chrome has"""
    im = np.zeros((STRIP, WIDE, 4), np.uint8)
    im[..., 3] = 255
    for i, (n, c) in enumerate(zip(names, cols)):
        c = np.array([int(c[k:k + 2], 16) for k in (1, 3, 5)], float)
        if n in GLOW:
            c = np.array(GLOW[n], float)
        x = np.clip((np.arange(CELL) - CELL * 0.2) / (CELL * 0.6), 0, 1)
        if n in PAPER:
            k = 0.6 + 0.5 * x
        else:
            k = np.interp(x, [0, 0.25, 0.42, 0.5, 0.62, 0.8, 0.9, 1], [0.3, 0.5, 0.62, 0.32, 0.6, 0.95, 1.3, 1.4])
        r, u = i // 16 * CELL, i % 16 * CELL
        im[r:r + CELL, u:u + CELL, :3] = np.clip(c * TONE * k[:, None], 0, 255)[:, None]
        if n in GLOW:
            im[r:r + CELL, u:u + CELL, 3] = 90
    return im


def read(path):
    """The hero's body as outfits_bake.gd wrote it: his points at rest, how much each bone pulls each, and the rest of the file for foes.py"""
    hero = open(path, "rb")
    n, bones = np.frombuffer(hero.read(8), np.int32)
    p = np.frombuffer(hero.read(n * 12), np.float32).reshape(-1, 3).astype(float)
    j = np.frombuffer(hero.read(n * 4), np.uint8).reshape(-1, 4)
    w = np.frombuffer(hero.read(n * 4), np.uint8).reshape(-1, 4) / 255.0
    w = w / w.sum(1, keepdims=True)
    full = np.zeros((n, bones))
    for k in range(4):
        np.add.at(full, (np.arange(n), j[:, k]), w[:, k])
    return p, j, w, full, hero


def fit(kit, pose, p, full, palm=None):
    """A kit's parts on the resting body: [points, normals, places on the strip, bones, how much each pulls (0-255), triangles].
    palm: the matrix from the palm to the resting body, for what is held"""
    n, bones = full.shape
    m = np.einsum("nb,bij->nij", full, pose)
    stand = np.einsum("nij,nj->ni", m[:, :, :3], p) + m[:, :, 3]
    main_ = full.argmax(1)
    light = np.array([-0.45, 0.8, 0.4]) / np.linalg.norm([-0.45, 0.8, 0.4])
    chest_y = 1.46

    def near(at, among):
        """The bones that pull the skin beside a point"""
        ok = np.flatnonzero(np.isin(main_, among))
        d = ((stand[ok] - at) ** 2).sum(1)
        got = ok[np.argpartition(d, 6)[:6]]
        out = full[got].mean(0)
        out[[b for b in range(bones) if b not in among]] = 0
        return out / out.sum()

    P, N, U, J, W, I, at0 = [], [], [], [], [], [], 0
    for part in kit["parts"]:
        q, nn = np.array(part["p"]).reshape(-1, 3), np.array(part["n"]).reshape(-1, 3)
        ix = np.array(part["i"]).reshape(-1, 3)
        root = q[:3].mean(0) if part["spike"] else (q.min(0) + q.max(0)) / 2
        on, one = part["on"], np.zeros(bones)
        pull = None
        if on == "head":
            one[HEAD] = 1
        elif on in "RL":                         # a shoulder plate: half the chest's, half the arm's
            one[[2, 12 if on == "R" else 8, 13 if on == "R" else 9]] = [0.3, 0.3, 0.4]
        elif on == "chest":
            if root[1] > chest_y - 0.3 and (part["spike"] or not part["soft"]) and np.linalg.norm(root[[0, 2]] - [-0.12, 0.05]) > 0.24:
                one[2] = 1                       # what stands off the back
            elif part["soft"]:
                pull = np.array([near(x, CHEST) for x in q])
            else:
                one = near(root, CHEST)
        elif on[1:].isdigit():                   # "b" and the number of a bone
            one[int(on[1:])] = 1
        elif on == "forearm":
            one[10] = 1
        elif on == "held":
            one[15] = 1
        else:
            one = near(root, R_ARM if root[0] < -0.25 else CHEST)
        if pull is None:
            pull = np.repeat(one[None], len(q), 0)
        top = np.argsort(-pull, axis=1)[:, :4]
        b = np.take_along_axis(pull, top, 1)
        b = np.round(b / b.sum(1, keepdims=True) * 255)
        b[:, 0] += 255 - b.sum(1)
        if on == "held":
            q, nn = q @ palm[:, :3].T + palm[:, 3], nn @ np.linalg.inv(palm[:, :3])
        way = np.einsum("nk,nkij->nij", b / 255, pose[top]) if on != "held" else np.repeat(np.eye(4)[None, :3], len(q), 0)
        back = np.linalg.inv(way[:, :, :3])
        P.append(np.einsum("nij,nj->ni", back, q - way[:, :, 3]))
        rest = np.einsum("nji,nj->ni", way[:, :, :3], nn)
        N.append(rest / np.maximum(np.linalg.norm(rest, axis=1, keepdims=True), 1e-9))
        shine = (nn @ light) * 0.5 + 0.5
        i = part["m"]
        U.append(np.stack([np.full(len(q), (i % 16 + 0.5) * CELL / WIDE), (i // 16 + 0.2 + 0.6 * shine) * CELL / STRIP], 1))      # down the strip only; view/body.gd puts it under the skin
        J.append(top)
        W.append(b)
        I.append((ix if part["flip"] else ix[:, ::-1]) + at0)
        at0 += len(q)
    return [np.concatenate(x) for x in (P, N, U, J, W, I)]


def write(raw, kind, arrays):
    P, N, U, J, W, I = arrays[:6]
    with open(os.path.join(raw, kind + ".bin"), "wb") as f:
        for a in (P.astype(np.float32), N.astype(np.float32), U.astype(np.float32), J.astype(np.uint8), W.astype(np.uint8), I.astype(np.int32), *arrays[6:]):
            f.write(a.tobytes())


def main():
    kits, raw = json.load(open(sys.argv[1])), sys.argv[3]
    os.makedirs(raw, exist_ok=True)
    p, _, _, full, _ = read(sys.argv[2])
    pose = np.array(kits["pose"])               # how he stands in the drawings: a matrix for each bone, from the resting body to there
    Image.fromarray(strip(kits["names"], kits["cols"])).save(os.path.join(ART, "outfits.png"))
    for c, kit in kits["kits"].items():
        if c not in KIND:
            continue                             # foes.py makes those
        got = fit(kit, pose, p, full)
        kind = "hero-" + KIND[c]
        write(raw, kind, got)
        s = 1 + (np.array(kit["scale"]) - 1) * 0.5      # half of what the drawings have: what he holds grows with him
        json.dump({"kind": kind, "points": len(got[0]), "faces": len(got[5]), "size": [round(float(x), 3) for x in s]}, open(os.path.join(raw, kind + ".json"), "w"))
        print(kind, len(got[0]), "points", len(got[5]), "triangles")


if __name__ == "__main__":
    main()
