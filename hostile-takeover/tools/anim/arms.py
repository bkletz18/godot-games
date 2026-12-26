"""The players' weapons from outfits/arms.js as meshes for the hand.
They are laid out as view/held.gd wants them: like the card they replace (x -0.5..0.5 along, y 0..1 up), so the grip in assets/art/held.json stays true.

python arms.py outfits/kits.json <raw folder>      see README.md, "Weapons"
Needs numpy and pillow."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

import wear

ACROSS = 74.0                                # picture points in a metre of a new weapon's picture
LONGER = {"ripper": 1.15, "daggers": 1.2}    # drawn shorter than they cut


def card(P, U, I, strip):
    """For a weapon without a picture: its line for held.json, and a flat picture of it from the side, as large as it is."""
    low, high = P.min(0), P.max(0)
    w, h = [int(np.ceil((high[k] - low[k]) * ACROSS)) for k in (0, 1)]
    big = Image.new("RGBA", (w * 4, h * 4))
    pen = ImageDraw.Draw(big)
    q = np.stack([(P[:, 0] - low[0]), (high[1] - P[:, 1])], 1) * ACROSS * 4
    c = strip[(U[:, 1] * strip.shape[0]).astype(int).clip(0, strip.shape[0] - 1), (U[:, 0] * strip.shape[1]).astype(int).clip(0, strip.shape[1] - 1)]
    for t in I[np.argsort(P[I, 2].mean(1))]:
        pen.polygon([tuple(q[k]) for k in t], fill=tuple(int(x) for x in c[t, :3].mean(0)) + (255,))
    small = np.array(big.resize((w, h), Image.BOX))
    small[..., 3] = np.where(small[..., 3] > 110, 255, 0)
    return {"x": round(float(-low[0] / (high[0] - low[0])), 3), "y": round(float(high[1] / (high[1] - low[1])), 3), "m": round(w / ACROSS, 2)}, Image.fromarray(small)


def main():
    kits, raw = json.load(open(sys.argv[1])), sys.argv[2]
    os.makedirs(raw, exist_ok=True)
    art = os.path.join(wear.ART, "..", "art")
    held = json.load(open(os.path.join(art, "held.json")))
    strip = wear.strip(kits["names"], kits["cols"])
    Image.fromarray(strip).save(os.path.join(wear.ART, "outfits.png"))
    light = np.array([0.75, 0.25, 0.5]) / np.linalg.norm([0.75, 0.25, 0.5])
    for kind, kit in kits["arms"].items():
        P, N, U, I, at = [], [], [], [], 0
        for part in kit["parts"]:
            q, n = np.array(part["p"]).reshape(-1, 3) * LONGER.get(kind, 1), np.array(part["n"]).reshape(-1, 3)
            ix, m = np.array(part["i"]).reshape(-1, 3), part["m"]
            shine = np.stack([n[:, 0], n[:, 1], np.abs(n[:, 2])], 1) @ light * 0.5 + 0.5      # both flat sides catch the light
            U.append(np.stack([np.full(len(q), (m % 16 + 0.5) * wear.CELL / wear.WIDE), (m // 16 + 0.2 + 0.6 * shine) * wear.CELL / wear.STRIP], 1))
            P.append(q[:, [1, 0, 2]] * [1, 1, -1])
            N.append(n[:, [1, 0, 2]] * [1, 1, -1])
            I.append((ix if part["flip"] else ix[:, ::-1]) + at)
            at += len(q)
        P, N, U, I = [np.concatenate(x) for x in (P, N, U, I)]
        picture = os.path.join(art, "held_%s.png" % kind)
        if not os.path.exists(picture):
            held[kind], flat = card(P, U, I, strip)
            flat.save(picture)
            json.dump(held, open(os.path.join(art, "held.json"), "w"), indent=0)
        grip, wide = held[kind], Image.open(picture).size
        size = np.array([grip["m"], grip["m"] * wide[1] / wide[0], grip["m"]])
        print(kind, len(I), "triangles, metres from the hand", P.min(0).round(2), P.max(0).round(2))
        P = P / size + [grip["x"] - 0.5, 1 - grip["y"], 0]
        N = N * size                          # so that it is right again once the card is stretched to its size
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        with open(os.path.join(raw, "arm-%s.bin" % kind), "wb") as f:
            for a in (P.astype(np.float32), N.astype(np.float32), U.astype(np.float32), I.astype(np.int32)):
                f.write(a.tobytes())
        json.dump({"kind": "arm-" + kind, "points": len(P), "faces": len(I)}, open(os.path.join(raw, "arm-%s.json" % kind), "w"))


if __name__ == "__main__":
    main()
