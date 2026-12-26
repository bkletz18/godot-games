"""The flask on the HUD, built as a solid thing and lit like the world.
python3 -m pip install bpy scikit-image      (Blender as a module, free; no window needed)
python3 test/ui_forge.py [samples]      writes assets/ui/fine/flask_*.png, 3 px for every pixel of the 1280 x 720 screen
1 unit = 1 screen pixel. The camera looks straight at the wall the things hang on: x to the right, y up, z towards you."""
import bpy, math, os, random, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../assets/ui/fine/")
Q = 3
SAMPLES = int(sys.argv[1]) if len(sys.argv) > 1 else 160
random.seed(4)
S = bpy.context.scene


def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global S
    S = bpy.context.scene
    S.render.engine = "CYCLES"
    S.cycles.samples = SAMPLES
    S.cycles.use_denoising = True
    S.cycles.max_bounces = 10
    S.cycles.transmission_bounces = 10
    S.render.film_transparent = True
    S.view_settings.view_transform = "AgX"
    S.view_settings.look = "AgX - Medium High Contrast"
    S.view_settings.exposure = 0.55
    w = bpy.data.worlds.new("w")
    S.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.055, 0.075, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c) + (1,)


def metal(name, base, edge="d8d2cc", rust=.45, rough=.42, wear=1.0, scale=1.0):
    """Worn metal: bright where hands and blows took the paint off its edges, rust in patches like the world's containers."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    co = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")

    def noise(sc, detail=8, rgh=.6):
        t = n.new("ShaderNodeTexNoise")
        t.inputs["Scale"].default_value = sc * scale
        t.inputs["Detail"].default_value = detail
        t.inputs["Roughness"].default_value = rgh
        l.new(geo.outputs["Position"], t.inputs["Vector"])
        return t.outputs[0]

    def ramp(src, a, b):
        r = n.new("ShaderNodeMapRange")
        r.interpolation_type = "SMOOTHSTEP"
        r.inputs[1].default_value, r.inputs[2].default_value = a, b
        l.new(src, r.inputs[0])
        return r.outputs[0]

    def mix(f, a, b):
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        l.new(f, x.inputs[0])
        for s, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                x.inputs[s].default_value = v
            else:
                l.new(v, x.inputs[s])
        return x.outputs[2]

    def math_(op, a, b):
        x = n.new("ShaderNodeMath")
        x.operation = op
        for s, v in ((0, a), (1, b)):
            if isinstance(v, (int, float)):
                x.inputs[s].default_value = v
            else:
                l.new(v, x.inputs[s])
        return x.outputs[0]

    bev = n.new("ShaderNodeBevel")
    bev.samples = 6
    bev.inputs[0].default_value = 1.6
    dot = n.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    l.new(bev.outputs[0], dot.inputs[0])
    l.new(geo.outputs["Normal"], dot.inputs[1])
    worn = math_("MULTIPLY", ramp(math_("SUBTRACT", 1.0, dot.outputs["Value"]), .01, .10), ramp(noise(.22), .36, .62))
    worn = math_("MULTIPLY", worn, wear)
    b = lin(base)
    tone = mix(ramp(noise(.09), .3, .7), tuple(x * .55 for x in b[:3]) + (1,), tuple(min(x * 1.5, 1) for x in b[:3]) + (1,))
    r_mask = math_("MULTIPLY", ramp(noise(.075, 12, .72), .60 - .16 * rust, .66 - .1 * rust), 1.0 if rust > 0 else 0.0)
    r_col = mix(ramp(noise(.35), .35, .7), lin("6e2c10"), lin("d0702a"))
    col = mix(r_mask, tone, r_col)
    col = mix(worn, col, lin(edge))
    l.new(col, p.inputs["Base Color"])
    l.new(math_("SUBTRACT", 1.0, math_("MULTIPLY", r_mask, .85)), p.inputs["Metallic"])
    rg = math_("ADD", math_("MULTIPLY", noise(.3), .35), rough - .17)
    l.new(math_("ADD", rg, math_("MULTIPLY", r_mask, .35)), p.inputs["Roughness"])
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .55
    bump.inputs["Distance"].default_value = .7
    l.new(math_("ADD", math_("MULTIPLY", noise(.55, 10, .7), .8), math_("MULTIPLY", noise(.12, 4), 1.3)), bump.inputs["Height"])
    l.new(bump.outputs[0], p.inputs["Normal"])
    return m


def plain(name, col, rough=.6, metal_=0.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = lin(col)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal_
    p.inputs["Emission Color"].default_value = lin(col)
    p.inputs["Emission Strength"].default_value = emit
    return m


def smooth(o, mat):
    o.data.materials.append(mat)
    for f in o.data.polygons:
        f.use_smooth = True
    return o


def ball(x, y, z, r, mat, sz=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(location=(x, y, z), radius=r, segments=32, ring_count=16)
    o = bpy.context.object
    o.scale.z = sz
    return smooth(o, mat)


def lathe(pts, x, y, z, mat, seg=96):
    """pts: (radius, height) from bottom to top; it stands upright, seen from the side."""
    V, F = [], []
    for r, h in pts:
        for i in range(seg):
            a = math.tau * i / seg
            V.append((x + r * math.cos(a), y + h, z + r * math.sin(a)))
    for j in range(len(pts) - 1):
        for i in range(seg):
            k = (i + 1) % seg
            F.append((j * seg + i, (j + 1) * seg + i, (j + 1) * seg + k, j * seg + k))
    me = bpy.data.meshes.new("lathe")
    me.from_pydata(V, [], F)
    me.update()
    o = bpy.data.objects.new("lathe", me)
    S.collection.objects.link(o)
    return smooth(o, mat)


def lamp(at, size, watt, col, to=(0, 0, 0)):
    d = bpy.data.lights.new("l", "AREA")
    d.size = size
    d.energy = watt
    d.color = lin(col)[:3]
    o = bpy.data.objects.new("l", d)
    o.location = at
    from mathutils import Vector
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    S.collection.objects.link(o)
    return o


def glow(at, r, watt, col):
    d = bpy.data.lights.new("p", "POINT")
    d.shadow_soft_size = r
    d.energy = watt
    d.color = lin(col)[:3]
    o = bpy.data.objects.new("p", d)
    o.location = at
    S.collection.objects.link(o)


def shoot(name, x0, y0, x1, y1):
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    w, h = x1 - x0, y1 - y0
    cam.ortho_scale = max(w, h)
    cam.clip_end = 2000
    o = bpy.data.objects.new("c", cam)
    o.location = ((x0 + x1) / 2, (y0 + y1) / 2, 500)
    S.collection.objects.link(o)
    S.camera = o
    S.render.resolution_x, S.render.resolution_y = int(w * Q), int(h * Q)
    S.render.image_settings.file_format = "PNG"
    S.render.image_settings.color_mode = "RGBA"
    os.makedirs(OUT, exist_ok=True)
    S.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)


def flask():
    """The flask on black, 64 x 64: five pictures, from empty (0) to full (4)."""
    for lv in range(5):
        clean()
        S.cycles.max_bounces = 16
        S.cycles.transmission_bounces = 16
        dark = metal("dark", "3a3b44", rust=.35, rough=.5)
        brass = metal("brass", "a8793a", "ffe2a6", rust=0, rough=.28)
        steel = metal("steel", "7d808a", "ffffff", rust=.3, rough=.32)
        cork = metal("cork", "8a5a34", "c89a68", rust=0, rough=.8)
        cork.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0
        for l in list(cork.node_tree.links):
            if l.to_socket.name == "Metallic":
                cork.node_tree.links.remove(l)
        cord = plain("cord", "6b4022", .8)
        wax = plain("wax", "9c1422", .35)
        glass = plain("glass", "f4fff6", .02)
        glass.node_tree.nodes["Principled BSDF"].inputs["Transmission Weight"].default_value = 1
        glass.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.38
        juice = plain("juice", "b8200c", .05, 0, .2)
        jp = juice.node_tree.nodes["Principled BSDF"]
        jp.inputs["Transmission Weight"].default_value = .75
        jp.inputs["IOR"].default_value = 1.33
        bpy.ops.mesh.primitive_plane_add(size=300, location=(22, 32, -40))
        bpy.context.object.data.materials.append(plain("back", "060607", 1))
        cx, cy, R = 22, 23, 18.6
        body = [(R * math.sin(a), cy - R * math.cos(a)) for a in np.linspace(.42, math.pi - .36, 30)]
        neck = [(6.4, 42.6), (5.9, 45), (5.9, 51), (6.6, 52)]
        out = [(0.01, body[0][1])] + body + neck
        inn = [(max(r - 1.5, .01), h + (1.4 if i < 3 else 0)) for i, (r, h) in enumerate(out)][::-1]
        lathe(out + inn, cx, 0, 2, glass)
        top = [None, 12.0, 21.0, 30.0, 37.5][lv]
        if top:
            q = [(max(r - 1.75, .01), h + 1.7 if i < 3 else h) for i, (r, h) in enumerate(out) if h < top]
            rt = math.sqrt(max(R * R - (top - cy) ** 2, 1)) - 1.8
            lathe(q + [(rt, top), (.01, top)], cx, 0, 2, juice)
            for i in range(5 + lv * 4):              # bubbles on their way up
                a, k = random.random() * math.tau, random.random() * 11
                h = 9 + random.random() * max(top - 11, 1)
                ball(cx + math.cos(a) * k, h, 2 + abs(math.sin(a)) * k * .9, .5 + random.random() * .8, plain("b", "ff9a50", .1, 0, .4))
            glow((cx, min(cy, top * .6), -13), 9, 1.3e3 * (.5 + lv * .16), "ff5a20")
        # what holds it: a collar, a ring round its belly, two ribs and a foot
        lathe([(6.2, 43.2), (8.4, 43.6), (8.8, 45), (7.2, 46.2), (7.2, 48.6), (8.2, 49.6), (8.2, 51.6), (6.4, 52.4)], cx, 0, 2, brass)
        lathe([(0.01, 2.2), (11.5, 2.2), (12, 3.6), (10.2, 5.4), (8.6, 7.2)], cx, 0, 2, brass)
        lathe([(5.4, 50), (5.8, 55), (6.6, 58), (6.2, 59.6), (0.01, 60)], cx, 0, 2, cork)
        w = 1.5
        lamp((-50, 110, 120), 45, 3.6e5, "e6ecff", (cx, 30, 0))
        lamp((95, 60, 80), 30, 9e4, "ffb060", (cx, 30, 0))
        lamp((cx, 120, 0), 60, 1.0e5, "ffffff", (cx, 40, 0))
        shoot("flask_%d" % lv, -10, -1, 54, 63)


flask()
