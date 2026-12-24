"""Films a rigged 3D body in pixel art. Model in, one packed sheet for the game out.

python film.py creatures/brute.json model.glb            writes assets/art/beast_brute.png and .json, and a contact sheet to look at
python film.py creatures/brute.json model.glb --draft    only some of the pictures and only the contact sheet, to try settings

Needs Blender as a Python package (pip install bpy numpy pillow). The moves come from moves.npz, see moves.py."""
import argparse
import json
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image, ImageChops, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import held
import legs
from rig import Model, add_tail, bend, copy_move, mix, turn

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "art"))
FINE = 3                 # each pixel is worked out from this many by this many
FPS = 30


# ---------------------------------------------------------------- moves

def pictures(clip, moves):
    """Which moments of a kept move a clip shows, as fractions of its pictures"""
    last = len(moves["turn_" + clip["move"]]) - 1
    a, b = clip.get("from", 0) * FPS, min(clip.get("to", 1e9) * FPS, last)
    n = clip.get("n") or int(round(b - a)) + (0 if clip.get("loop") else 1)
    return np.linspace(a, b, n, endpoint=not clip.get("loop"))


def bones(clip, k):
    """The turns a clip's own keys add at picture k, smoothly from key to key; "breath" lifts the shoulders once a round"""
    out = {}
    keys = clip.get("keys", [])
    for a, b in zip(keys, keys[1:]):
        if a["at"] <= k <= b["at"]:
            f = (k - a["at"]) / max(1, b["at"] - a["at"])
            f = f * f if b.get("fast") else f * f * (3 - 2 * f)
            for joint in {*a["turn"], *b["turn"]}:
                out[joint] = np.array(a["turn"].get(joint, [0, 0, 0])) * (1 - f) + np.array(b["turn"].get(joint, [0, 0, 0])) * f
            break
    if "breath" in clip:
        wave = math.sin(2 * math.pi * k / clip["n"]) * clip["breath"]
        out.update({"Spine01": np.array([-wave, 0, 0]), "Head": np.array([wave * 0.7, 0, 0]), "LeftArm": np.array([wave, 0, wave]), "RightArm": np.array([wave, 0, -wave])})
    return out


ARMS = ["LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]


def poses(model, body, clip, moves, spec):
    """Every point of the body at each picture of a clip, standing on the ground, where its joints are, and in which picture a blow lands"""
    names = list(moves["names"])
    turns, hips = moves["turn_" + clip["move"]].astype(float), moves["hips_" + clip["move"]].astype(float).copy()
    if clip.get("loop"):                                   # walks on the spot
        hips -= (hips[-1] - hips[0]) * np.linspace(0, 1, len(hips))[:, None] * [1, 0, 1]
    if clip.get("stay"):                                   # steps taken in the blow are left to the game: only the sway is kept
        reach = 12
        drift = np.pad(hips, ((reach, reach), (0, 0)), "edge")
        drift = np.array([drift[i:i + 2 * reach + 1].mean(0) for i in range(len(hips))])
        hips[:, [0, 2]] -= (drift - drift[0])[:, [0, 2]]
    middle = moves["rest"][names.index("Hips")][[0, 2]]
    hips[:, [0, 2]] -= hips[0, [0, 2]] - middle
    at = np.round(pictures(clip, moves)).astype(int) if "keys" not in clip else np.zeros(clip["n"], int)      # a move of its own starts from one still moment
    turns, hips = turns[at], hips[at]
    arms = clip.get("arms", spec.get("arms"))
    if arms and clip.get("arms") is not False:                                     # the arms of another moment, swinging against the legs
        spine, still = names.index("Spine"), moves["turn_" + arms["move"]][int(arms["at"] * FPS)].astype(float)
        for t in range(len(turns)):
            for j in ARMS:
                leg = turns[t, names.index("RightUpLeg" if j.startswith("Left") else "LeftUpLeg")] @ [0, -1, 0]
                swing = turn([1, 0, 0], -arms.get("swing", 0) * leg[2] / 0.5)
                turns[t, names.index(j)] = turns[t, spine] @ swing @ still[spine].T @ still[names.index(j)]
    hit = clip.get("hit") if "keys" in clip else int(np.argmin(np.abs(at - clip["hit"] * FPS))) if "hit" in clip else None
    stand, foot = moves["turn_idle"][0].astype(float).copy(), moves["hips_idle"][0].astype(float).copy()
    if "arms" in spec:                                     # it also stands with those arms
        spine, still = names.index("Spine"), moves["turn_" + spec["arms"]["move"]][int(spec["arms"]["at"] * FPS)].astype(float)
        for j in ARMS:
            stand[names.index(j)] = stand[spine] @ still[spine].T @ still[names.index(j)]
    foot[[0, 2]] = middle
    lead, home = clip.get("lead", 0), clip.get("home", 0)      # pictures to get here from standing, and back again
    ease = lambda k: k * k * (3 - 2 * k)
    first = [(mix(stand, turns[0], ease(k / lead)), foot + (hips[0] - foot) * ease(k / lead)) for k in range(lead)]
    last = [(mix(turns[-1], stand, ease((k + 1) / home)), hips[-1] + (foot - hips[-1]) * ease((k + 1) / home)) for k in range(home)]
    turns = np.array([f[0] for f in first] + list(turns) + [f[0] for f in last])
    hips = np.array([f[1] for f in first] + list(hips) + [f[1] for f in last])
    always, things = clip.get("always", spec.get("always", {})), spec.get("held", {})
    extra = [{j: np.add(e.get(j, 0), always.get(j, 0)) for j in {**always, **e}} for e in (bones(clip, k - lead) for k in range(len(turns)))]
    q, p = copy_move(model, turns, hips, names, moves["rest"].astype(float), {**spec.get("spread", {}), **clip.get("spread", {})}, {**spec.get("nod", {}), **clip.get("nod", {})}, [{j: v for j, v in e.items() if j not in things} for e in extra])
    q, p = held.carry(model, things, q, p, spec["height"] / np.ptp(body["p"][:body.get("bare"), 1]), extra, clip)
    points = []
    for t in range(len(turns)):
        now = body
        if "tail" in body:                                  # it swings from side to side, the tip a little later than the root
            which, along = body["tail"]
            root = model.rest[model.names.index("Hips")]
            swing = np.radians(spec["tail"].get("aside", 0)) + np.radians(spec["tail"].get("swing", 14)) * along * np.sin(2 * np.pi * (t / len(turns) * spec["tail"].get("times", 1) - along * 0.3))
            back = body["p"][which] - root
            now = {**body, "p": body["p"].copy()}
            now["p"][which] = root + np.stack([back[:, 0] * np.cos(swing) + back[:, 2] * np.sin(swing), back[:, 1], back[:, 2] * np.cos(swing) - back[:, 0] * np.sin(swing)], 1)
        points.append(bend(now, model.rest, q[t], p[t]))
    points = np.array(points)
    trunk = points[:, :body["tail"][0][0] if "tail" in body else body.get("bare")]
    points[:, :, 1] -= trunk[:, :, 1].min(1, keepdims=True)      # never floats, never sinks
    points[:, :, 1] = np.maximum(points[:, :, 1], 0)             # and what it carries rests on the ground
    return points, p, None if hit is None else hit + lead


def stride(model, p, metre):
    """Metres one round of a walk covers, from how fast a foot on the ground moves back, and how unevenly it does so"""
    feet = p[:, [model.names.index("LeftFoot"), model.names.index("RightFoot")]] * metre
    step, high = np.roll(feet[..., 2], -1, 0) - feet[..., 2], feet[..., 1] - feet[..., 1].min(0)
    back = -step[(step < 0) & (high < high.max(0) * 0.4)]
    return float(np.median(back) * len(p)), float(np.std(back) / np.median(back))


# ---------------------------------------------------------------- the film set

def film_set(body, picture, spec, tmp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    mesh = bpy.data.meshes.new("body")
    mesh.from_pydata(np.zeros_like(body["p"]).tolist(), [], body["f"].tolist())
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    s.collection.objects.link(bpy.data.objects.new("body", mesh))

    # What glows in the picture glows in the film
    lit = np.asarray(picture).astype(np.float32) / 255
    glow = spec.get("glow")
    shine = np.zeros_like(lit)
    if glow:
        want = np.array([int(glow["color"][i:i + 2], 16) for i in (0, 2, 4)]) / 255
        rich = lit.max(2) - lit.min(2)
        same = ((lit - lit.min(2, keepdims=True)) / np.maximum(rich, 1e-3)[..., None] * ((want - want.min()) / (want.max() - want.min()))).sum(2) / np.linalg.norm((want - want.min()) / (want.max() - want.min())) / np.maximum(np.linalg.norm((lit - lit.min(2, keepdims=True)) / np.maximum(rich, 1e-3)[..., None], axis=2), 1e-3)
        shine[(same > 0.93) & (rich > glow.get("rich", 0.25))] = want
    shine = Image.fromarray((shine * 255).astype(np.uint8))
    if glow and glow.get("wide"):                           # thin cracks would vanish at this size
        shine = shine.filter(ImageFilter.MaxFilter(glow["wide"]))
    if "held" in spec:
        picture, more = held.paint(body, picture, spec["held"])
        whole = Image.new("RGB", picture.size)
        whole.paste(shine, (0, 0))
        shine = ImageChops.lighter(whole, more)
    shine.save(tmp + "/glow.png")
    picture.save(tmp + "/skin.png")
    uv = mesh.uv_layers.new()
    places = body["uv"][body["f"].reshape(-1)].copy()
    places[:, 1] = 1 - places[:, 1]
    uv.data.foreach_set("uv", places.astype(np.float32).ravel())
    mat = bpy.data.materials.new("skin")
    mat.use_nodes = True
    tree = mat.node_tree
    skin = tree.nodes["Principled BSDF"]
    skin.inputs["Roughness"].default_value = 0.85
    for name, plug in (("skin", "Base Color"), ("glow", "Emission Color")):
        n = tree.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(f"{tmp}/{name}.png")
        tree.links.new(n.outputs["Color"], skin.inputs[plug])
    if glow:                                                # the eyes shine harder than the cracks
        head = mesh.attributes.new("head", "FLOAT", "POINT")
        head.data.foreach_set("value", (glow["strength"] * (1 + (glow.get("eyes", 1) - 1) * (body["w"] * (body["j"] == spec["head"])).sum(1))).astype(np.float32))
        n = tree.nodes.new("ShaderNodeAttribute")
        n.attribute_name = "head"
        tree.links.new(n.outputs["Fac"], skin.inputs["Emission Strength"])
    else:
        skin.inputs["Emission Strength"].default_value = 0
    mesh.materials.append(mat)

    for name, energy, angles in (("key", 3.2, (50, 0, -35)), ("fill", 0.9, (60, 0, 60)), ("rim", 2.0, (-55, 0, -30))):
        lamp = bpy.data.lights.new(name, "SUN")
        lamp.energy = energy * spec.get("light", 1.0)
        lamp.angle = 0.2
        o = bpy.data.objects.new(name, lamp)
        o.rotation_euler = [math.radians(a) for a in angles]
        s.collection.objects.link(o)
    s.world = bpy.data.worlds.new("sky")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.7, 1)
    s.world.node_tree.nodes["Background"].inputs[1].default_value = 0.45 * spec.get("light", 1.0)

    wide, tall, per, feet = spec["wide"], spec["tall"], spec["per"], spec["feet"]
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = max(wide, tall) * per
    o = bpy.data.objects.new("cam", cam)
    pitch = math.radians(spec.get("pitch", 22))
    o.rotation_euler = (math.pi / 2 - pitch, 0, 0)
    up = (feet - tall / 2) * per                            # the ground sits on row `feet`
    far = 30
    o.location = (0, -far * math.cos(pitch) + up * math.sin(pitch), far * math.sin(pitch) + up * math.cos(pitch))
    s.collection.objects.link(o)
    s.camera = o

    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 4
    s.cycles.use_denoising = False
    s.render.use_persistent_data = True                     # keeps the pictures on the skin loaded between shots
    s.cycles.max_bounces = 2
    s.cycles.pixel_filter_type = "BOX"
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = wide * FINE, tall * FINE
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.render.image_settings.compression = 0
    return mesh


def shoot(mesh, points, yaw, path):
    """One picture. The game's bodies face +z with y up; here z is up and the camera looks along +y."""
    v = points @ turn([0, 1, 0], yaw).T
    mesh.vertices.foreach_set("co", np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).astype(np.float32).ravel())
    mesh.update()
    s, cam = bpy.context.scene, bpy.context.scene.camera
    pitch, size = cam.rotation_euler.x, cam.data.ortho_scale
    seen = np.stack([v[:, 0], (v[:, 1] - cam.location.z) * math.sin(pitch) + (-v[:, 2] - cam.location.y) * math.cos(pitch)], 1) / size
    far = np.array([s.render.resolution_x, s.render.resolution_y]) / max(s.render.resolution_x, s.render.resolution_y)
    low, high = seen.min(0) / far + 0.49, seen.max(0) / far + 0.51
    s.render.use_border = True                              # nothing is worked out where the body is not
    s.render.border_min_x, s.render.border_min_y = low
    s.render.border_max_x, s.render.border_max_y = high
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return np.asarray(Image.open(path).convert("RGBA"))


# ---------------------------------------------------------------- pixels

def lab(rgb):
    c = np.asarray(rgb, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1, 1.089]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def palette(files, n, swap=None):
    """The colours of the creature's older pictures, so the new ones belong to the same world. The first one is the outline."""
    seen = np.concatenate([(lambda a: a[a[..., 3] > 127][:, :3])(np.asarray(Image.open(os.path.join(ART, f)).convert("RGBA"))) for f in files])
    if swap:                                                # its bright colour has got another meaning since those were drawn
        old, new = (np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float) for c in swap)
        rich = np.ptp(seen.astype(float), axis=1) / np.maximum(seen.max(1), 1)
        same = lab(seen)[:, 1:] @ (lab(old)[1:] / np.linalg.norm(lab(old)[1:])) > 6
        bright = seen.max(1, keepdims=True) / 255
        seen = np.where((same & (rich > 0.25))[:, None], new * bright + (255 - new) * np.clip(bright - 0.75, 0, 1), seen).astype(np.uint8)
    colours, count = np.unique(seen // 4 * 4 + 2, axis=0, return_counts=True)
    here, weight = lab(colours), np.sqrt(count)
    chosen = [int(np.argmin(here[:, 0]))]
    gap = np.full(len(colours), np.inf)
    for _ in range(n - 1):                                  # always the colour furthest from those already chosen, common ones first
        gap = np.minimum(gap, ((here - here[chosen[-1]]) ** 2).sum(1))
        chosen.append(int(np.argmax(gap * weight)))
    for _ in range(12):
        near = ((here[:, None] - here[chosen][None]) ** 2).sum(2).argmin(1)
        middle = [np.average(here[near == k], axis=0, weights=weight[near == k]) if (near == k).any() else here[c] for k, c in enumerate(chosen)]
        chosen = [chosen[0]] + [int(((here - m) ** 2).sum(1).argmin()) for m in middle[1:]]
    return colours[list(dict.fromkeys(chosen))].astype(np.uint8)


def ink(shot, pal, spec):
    """A big soft picture to a small hard one: 0 is empty, 1.. a place in the palette"""
    h, w = shot.shape[0] // FINE, shot.shape[1] // FINE
    a = shot[..., 3].astype(np.float32)
    c = (shot[..., :3].astype(np.float32) * a[..., None]).reshape(h, FINE, w, FINE, 3).sum((1, 3))
    a = a.reshape(h, FINE, w, FINE).sum((1, 3))
    solid = a > 127 * FINE * FINE
    c = c / np.maximum(a, 1)[..., None]
    c = 255 * np.clip(c / 255, 0, 1) ** (1 / spec.get("gamma", 1.0))
    if spec.get("crisp"):                                   # draws the edges and cracks harder, as a pixel artist would
        w8, light = solid.astype(np.float32), c.mean(2) * solid
        for axis in (0, 1):
            light, w8 = [sum(np.roll(m, k, axis) for k in range(-3, 4)) for m in (light, w8)]
        near = light / np.maximum(w8, 1)
        now = c.mean(2)
        c = c * (np.clip(near * spec.get("bright", 1.0) + (now - near) * spec["crisp"], 4, 255) / np.maximum(now, 1))[..., None]
        c = np.clip(c, 0, 255)
    out = np.zeros((h, w), np.uint8)
    here = lab(c[solid])
    out[solid] = ((here[:, None] - lab(pal)[None]) ** 2 * [1, spec.get("hue", 1.0), spec.get("hue", 1.0)]).sum(2).argmin(1) + 1
    grown = np.pad(solid, 1)
    grown = grown[1:-1, :-2] | grown[1:-1, 2:] | grown[:-2, 1:-1] | grown[2:, 1:-1]
    out[grown & ~solid] = 1                                 # a dark line round the whole body
    return out


def pack(shots, across):
    """Cuts the empty edges off and lays the pictures in rows, tallest first"""
    boxes = []
    for s in shots:
        y, x = np.nonzero(s)
        boxes.append([int(x.min()), int(y.min()), int(np.ptp(x)) + 1, int(np.ptp(y)) + 1])
    at, x, y, row, laid = [None] * len(shots), 1, 1, 0, {}
    for i in sorted(range(len(shots)), key=lambda i: -boxes[i][3]):
        left, top, w, h = boxes[i]
        same = shots[i][top:top + h, left:left + w].tobytes(), w
        if same in laid:                                    # moves share the moment they start from
            at[i] = laid[same]
            continue
        if x + w + 1 > across:
            x, y, row = 1, y + row + 1, 0
        at[i] = laid[same] = [x, y]
        x, row = x + w + 1, max(row, h)
    out = np.zeros((y + row + 1, across), np.uint8)
    for s, b, (x, y) in zip(shots, boxes, at):
        out[y:y + b[3], x:x + b[2]] = s[b[1]:b[1] + b[3], b[0]:b[0] + b[2]]
    return out, at, boxes


def contact(clips, shots, pal, every, path):
    """One sheet to look at: eight moments of each move, or all of them in a draft"""
    look = np.concatenate([[[70, 70, 82]], pal]).astype(np.uint8)
    blank = np.zeros_like(shots[0])
    rows = []
    for first, n in clips.values():
        some = [shots[first + k] for k in range(n)] if every else [shots[first + min(n - 1, k * n // 8)] for k in range(8)]
        some += [blank] * (-len(some) % 8)
        rows += [np.concatenate([look[s] for s in some[i:i + 8]], 1) for i in range(0, len(some), 8)]
    Image.fromarray(np.concatenate(rows)).save(path)


# ---------------------------------------------------------------- all of it

def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("creature")
    ask.add_argument("model")
    ask.add_argument("--draft", action="store_true")
    ask.add_argument("--every", type=int, default=6, help="a draft takes one picture in this many")
    ask.add_argument("--only", default="", help="draft just these clips, split by commas, from the front")
    ask.add_argument("--look", default="", help="where the contact sheet goes")
    a = ask.parse_args()
    spec = json.load(open(a.creature))
    kind = spec["kind"]
    a.draft = a.draft or bool(a.only)
    moves = dict(np.load(os.path.join(HERE, "moves.npz")))
    model = Model(a.model)
    body = model.body()
    if "legs" in spec:
        legs.skin(model, body, spec)
    spec["head"] = model.names.index("Head")
    metre = spec["height"] / np.ptp(body["p"][:, 1])            # the model's units to metres
    if "tail" in spec:
        body["tail"] = add_tail(body, model, [[v / metre for v in m] for m in spec["tail"]["path"]])
    if "held" in spec:
        held.give(body, model, spec["held"], metre)
    pal = palette(spec["colors_from"], spec.get("colors", 40), spec.get("recolor"))
    shots, clips, trouble, walks, hits, keep = [], {}, [], {}, {}, {}
    with tempfile.TemporaryDirectory() as tmp:
        mesh = film_set(body, model.picture(), spec, tmp)
        for side, yaw in (("f_", spec.get("front", 40)), ("b_", spec.get("back", 140))):
            for name, clip in spec["clips"].items():
                if a.only and (side == "b_" or name not in a.only.split(",")):
                    continue
                points, joints, hit = legs.poses(model, body, clip, spec, metre) if "legs" in spec else poses(model, body, clip, moves, spec)
                if hit is not None:
                    hits[name] = hit
                if "span" in clip:
                    walks[name] = clip["span"] / clip["duty"]
                if clip.get("steps") and side == "f_":
                    walks[name], uneven = stride(model, joints, metre)
                    print(f"{name}: one round covers {walks[name]:.2f} m, uneven by {uneven:.0%}")
                    if walks[name] <= 0 or uneven > 0.6:
                        trouble.append(f"{name}: the feet slide")
                points = points * metre
                kept = list(range(len(points)))
                if spec.get("thin", 1) > 1 and not clip.get("loop"):      # fewer pictures, but all of them around the moment a blow lands
                    kept = [k for k in kept if k % spec["thin"] == 0 or k == kept[-1] or hit is not None and hit - 5 <= k <= hit + 2]
                    if not a.draft:
                        keep[side + name] = kept
                points = points[kept]
                if a.draft:
                    points = points[::a.every]
                clips[side + name] = [len(shots), len(points)]
                for k, p in enumerate(points):
                    s = ink(shoot(mesh, p, yaw, tmp + "/shot.png"), pal, spec)
                    if not s.any():
                        sys.exit(f"{side + name} picture {k} is empty")
                    if s[0].any() or s[-1].any() or s[:, 0].any() or s[:, -1].any():
                        trouble.append(f"{side + name} picture {k} is cut off at the edge")
                    shots.append(s)
                print(f"{side + name}: {len(points)}", flush=True)
    contact(clips, shots, pal, a.draft, a.look or os.path.join(tempfile.gettempdir(), f"look_{kind}.png"))
    if not a.draft:
        sheet, at, boxes = pack(shots, spec.get("sheet", 4096))
        Image.fromarray(sheet).save(os.path.join(ART, f"beast_{kind}.png"), optimize=True)
        json.dump({"clips": clips, "at": at, "box": boxes, "wide": spec["wide"], "tall": spec["tall"], "per": spec["per"], "feet": spec["feet"], "walks": walks, "hits": hits, "keep": keep,
                   "pal": ["%02x%02x%02x" % tuple(int(v) for v in c) for c in pal]}, open(os.path.join(ART, f"beast_{kind}.json"), "w"), separators=(",", ":"))
        print(f"{len(shots)} pictures on a sheet of {sheet.shape[1]} x {sheet.shape[0]}")
    for t in trouble:
        print("LOOK AT:", t)


if __name__ == "__main__":
    main()
