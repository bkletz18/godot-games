"""Bones and moves for a body that comes without a skeleton and walks on more than two legs. Only numpy.

The settings say where each leg's joints are. A pose says where the body is and where the feet stand; the knees follow from that,
so a foot on the ground never slides. All distances in a pose are metres, all turns degrees."""
import math

import numpy as np

from rig import turn, mix

BODY, HEAD, LEFT_JAW, RIGHT_JAW = range(4)
STILL = {"body": [0, 0, 0], "tilt": [0, 0, 0], "head": [0, 0, 0], "jaws": 0, "loose": 0, "curl": 0}


def names(spec):
    return ["Body", "Head", "LeftJaw", "RightJaw"] + [leg + part for leg in spec["legs"] for part in ("Hip", "Knee", "Claw")]


def _along(p, a, b):
    """How far along a bone each point is (0 at a, 1 at b), and how far from it"""
    k = ((p - a) @ (b - a)) / ((b - a) @ (b - a))
    return k, np.linalg.norm(p - a - np.clip(k, 0, 1)[:, None] * (b - a), axis=1)


def _ease(k):
    k = np.clip(k, 0, 1)
    return k * k * (3 - 2 * k)


def skin(model, body, spec):
    """Gives the body its joints, and says which of them pull each point how much. The plates are stone, so they only bend close to a joint."""
    p, legs = body["p"], {n: np.array(v, float) for n, v in spec["legs"].items()}      # each leg: hip, knee, claw, tip
    pull = np.zeros((len(p), 4 + 3 * len(legs)))
    here = np.unique(np.round(p, 5), axis=0, return_inverse=True)[1].ravel()           # points in the same place are one point
    edges = here[body["f"]]
    edges = np.concatenate([edges[:, [0, 1]], edges[:, [1, 2]], edges[:, [2, 0]]])
    soft = spec.get("soft", 0.012)
    for i, bones in enumerate(legs.values()):
        near = np.stack([_along(p, bones[k], bones[k + 1])[1] / spec["thick"][k] for k in range(3)])
        near[0] /= 1 + 1.1 * np.clip(_along(p, bones[0], bones[1])[0], 0, 1)            # tight at the hip, where the shell hangs over it
        inside = np.ones(here.max() + 1, bool)
        np.logical_and.at(inside, here, near.min(0) < 1)
        mine = np.zeros(here.max() + 1, bool)
        mine[here[np.argmin(np.linalg.norm(p - bones[3], axis=1))]] = True
        while True:                                                                    # grows from the tip up to the hip, never across a gap
            more = mine.copy()
            np.logical_or.at(more, edges[:, 0], mine[edges[:, 1]])
            np.logical_or.at(more, edges[:, 1], mine[edges[:, 0]])
            more &= inside
            if (more == mine).all():
                break
            mine = more
        mine = mine[here]
        ways = [(b - a) / np.linalg.norm(b - a) for a, b in zip(bones, bones[1:])]
        past = [_ease(((p - bones[k + 1]) @ (ways[k] + ways[k + 1]) / np.linalg.norm(ways[k] + ways[k + 1])) / soft / 2 + 0.5) for k in range(2)]
        root = _ease(_along(p, bones[0], bones[1])[0] * 4 + 0.5) * mine
        pull[:, 4 + 3 * i] = root * (1 - past[0])
        pull[:, 5 + 3 * i] = root * past[0] * (1 - past[1])
        pull[:, 6 + 3 * i] = root * past[0] * past[1]
    trunk = 1 - np.clip(pull.sum(1), 0, 1)
    neck = np.array(spec["neck"], float)
    face = _ease((p[:, 2] - neck[2]) / soft / 2 + 0.5) * trunk
    pull[:, BODY] = trunk - face
    for k, side in ((LEFT_JAW, 1), (RIGHT_JAW, -1)):
        low, high = np.array(spec["jaw"]["low"]), np.array(spec["jaw"]["high"])
        q = p * [side, 1, 1]
        pull[:, k] = face * ((q > low) & (q < high)).all(1) * _ease((high[1] - p[:, 1]) / soft)
    pull[:, HEAD] = face - pull[:, LEFT_JAW] - pull[:, RIGHT_JAW]
    pull /= pull.sum(1, keepdims=True)
    most = np.argsort(-pull, axis=1)[:, :4]
    body["j"], body["w"] = most, np.take_along_axis(pull, most, 1)
    body["w"] /= body["w"].sum(1, keepdims=True)
    hinge = np.array(spec["jaw"]["hinge"], float)
    model.names = names(spec)
    model.rest = np.concatenate([[spec["middle"], neck, hinge, hinge * [-1, 1, 1]], *[b[:3] for b in legs.values()]])


def _frame(way, side):
    way = way / np.linalg.norm(way)
    side = side - way * (side @ way)
    side = side / np.linalg.norm(side)
    return np.stack([way, side, np.cross(way, side)], 1)


def reach(bones, foot, claw):
    """The turns of a leg's three bones that put its tip on `foot`, the last bone lying along `claw`, with the knee on top"""
    upper, lower = np.linalg.norm(bones[1] - bones[0]), np.linalg.norm(bones[2] - bones[1])
    way = foot - claw - bones[0]
    far = np.clip(np.linalg.norm(way), abs(upper - lower) * 1.05, (upper + lower) * 0.985)
    way = way / np.linalg.norm(way)
    side = np.cross([0, 1, 0], foot - bones[0])
    was = np.cross([0, 1, 0], bones[3] - bones[0])
    rise = np.cross(way, side / np.linalg.norm(side))
    rise /= np.linalg.norm(rise)
    if rise[1] < 0:
        rise = -rise
    k = (upper ** 2 + far ** 2 - lower ** 2) / (2 * far)
    knee = bones[0] + way * k + rise * math.sqrt(max(upper ** 2 - k ** 2, 0))
    ankle = bones[0] + way * far
    turns = [_frame(b, side) @ _frame(a, was).T for a, b in ((bones[1] - bones[0], knee - bones[0]), (bones[2] - bones[1], ankle - knee), (bones[3] - bones[2], claw))]
    return turns, [bones[0], knee, ankle]


def pose(model, spec, metre, now):
    """The turn and place of every joint. now: body [ahead, up, left], tilt and head [nose down, turned left, leaning right], jaws (open),
    feet {leg: [ahead, up, outward, claw reaching out]} from where it stands, loose (0 the feet stay on the ground, 1 they go with the body), curl (1 pulled in under the belly)"""
    ahead, up, left = np.array(now["body"], float) / metre
    whole = lambda t: turn([0, 1, 0], t[1]) @ turn([0, 0, 1], -t[2]) @ turn([1, 0, 0], t[0])
    r, middle, floor = whole(now["tilt"]), np.array(spec["middle"], float), spec["floor"]
    centre = middle + [left, up + spec.get("raise", 0) / metre, ahead]
    q, p = np.zeros((len(model.names), 3, 3)), np.zeros((len(model.names), 3))
    q[BODY], p[BODY] = r, centre
    q[HEAD] = r @ whole(now["head"])
    p[HEAD] = centre + r @ (model.rest[HEAD] - middle)
    for k, side in ((LEFT_JAW, 1), (RIGHT_JAW, -1)):
        q[k] = q[HEAD] @ turn([0, 0, 1], side * now["jaws"]) @ turn([1, 0, 0], -now["jaws"] * 0.5)
        p[k] = p[HEAD] + q[HEAD] @ (model.rest[k] - model.rest[HEAD])
    for i, (leg, bones) in enumerate(spec["legs"].items()):
        bones = np.array(bones, float)
        go, lift, out, claw = (list(now["feet"].get(leg, [])) + [0, 0, 0, 0])[:4]
        away = (bones[3] - bones[0]) * [1, 0, 1]
        tip = bones[0] * [1, 0, 1] + away * spec.get("stance", 1.0) + np.array([0, floor, 0])
        tip = tip + np.array([0, lift, go]) / metre + away / np.linalg.norm(away) * out / metre
        ground = r.T @ (tip - centre) + middle                                          # the same place as the body sees it
        tucked = bones[0] + away * 0.8 + np.array([0, -0.25, 0])
        loose = tip + (tucked - tip) * now["curl"]
        foot = ground + (loose - ground) * now["loose"]
        a, b = away, (foot - bones[0]) * [1, 0, 1]
        swing = turn([0, 1, 0], np.degrees(math.atan2(b[0], b[2]) - math.atan2(a[0], a[2])))
        side = np.cross([0, 1, 0], away)
        turns, at = reach(bones, foot, mix(r.T, np.eye(3), now["loose"]) @ swing @ turn(side, -claw + 75 * now["curl"] * now["loose"]) @ (bones[3] - bones[2]))
        for k in range(3):
            q[4 + 3 * i + k] = r @ turns[k]
            p[4 + 3 * i + k] = centre + r @ (at[k] - middle)
    return q, p


def _between(a, b, k):
    out = {n: np.array(a.get(n, v), float) * (1 - k) + np.array(b.get(n, v), float) * k for n, v in STILL.items()}
    one, two = a.get("feet", {}), b.get("feet", {})
    pad = lambda v: np.array((list(v) + [0, 0, 0, 0])[:4], float)
    out["feet"] = {n: pad(one.get(n, [])) * (1 - k) + pad(two.get(n, [])) * k for n in {*one, *two}}
    return out


def moments(clip, spec):
    """What the creature does at each picture of a clip, for `pose`"""
    n = clip["n"]
    if "keys" in clip:
        out = []
        for t in range(n):
            a, b = next((a, b) for a, b in zip(clip["keys"], clip["keys"][1:]) if a["at"] <= t <= b["at"])
            k = (t - a["at"]) / (b["at"] - a["at"])
            out.append(_between(a, b, k * k if b.get("fast") else 1 - (1 - k) ** 2 if b.get("soft") else k * k * (3 - 2 * k)))
        return out
    out = []
    for t in range(n):
        round_ = 2 * math.pi * t / n
        now = _between(clip.get("pose", {}), clip.get("pose", {}), 0)
        if "breath" in clip:
            now["body"] = now["body"] + [0, math.sin(round_) * clip["breath"], 0]
            now["head"] = now["head"] + [math.sin(round_ - 1) * 4, math.sin(round_) * 3, 0]
            now["jaws"] += 7 * (1 - math.cos(round_ * 2))
        if "span" in clip:                                  # two sets of three legs, always one of them on the ground
            for i, leg in enumerate(spec["legs"]):
                k = (t / n + spec["step"][i] + 1) % 1
                if k < clip["duty"]:
                    ahead, lift = 0.5 - k / clip["duty"], 0
                else:
                    f = (k - clip["duty"]) / (1 - clip["duty"])
                    ahead, lift = _ease(f) - 0.5, math.sin(math.pi * f)
                now["feet"][leg] = now["feet"].get(leg, np.zeros(4)) + [ahead * clip["span"], lift * clip["lift"], 0, lift * 14]
            now["body"] = now["body"] + [0, math.cos(round_ * 2) * clip["bob"], math.sin(round_) * clip["bob"]]
            now["tilt"] = now["tilt"] + [math.sin(round_ * 2) * 2, math.sin(round_) * 3, math.sin(round_) * 4]
            now["head"] = now["head"] + [0, -math.sin(round_) * 3, 0]
        out.append(now)
    return out


def poses(model, body, clip, spec, metre):
    """As film.poses: every point at each picture, where the joints are, and in which picture a blow lands"""
    from rig import bend
    points, joints = [], []
    for now in moments(clip, spec):
        q, p = pose(model, spec, metre, now)
        v = bend(body, model.rest, q, p) - [0, spec["floor"], 0]
        v[:, 1] = np.maximum(v[:, 1], 0)                    # nothing shows through the ground
        points.append(v)
        joints.append(p)
    return np.array(points), np.array(joints), clip.get("hit")
