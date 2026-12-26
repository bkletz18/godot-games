"""The iron of the HUD, built as solid things and lit like the world: a console, a flask, the bars and the boss's skull.
python3 -m pip install bpy scikit-image      (Blender as a module, free; no window needed)
python3 test/ui_forge.py <console|flask|bars|skull> [samples]      writes assets/ui/fine/*.png, 3 px for every pixel of the 1280 x 720 screen
1 unit = 1 screen pixel. The camera looks straight at the wall the things hang on: x to the right, y up, z towards you."""
import bpy, math, os, random, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../assets/ui/fine/")
Q = 3
WHAT = sys.argv[1]
SAMPLES = int(sys.argv[2]) if len(sys.argv) > 2 else 160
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
    S.view_settings.exposure = 0.55 if WHAT != "skull" else -.3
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


def slab(loops, z, thick, mat, bevel=1.5):
    """A flat piece cut out of a plate: the first loop is its outline, the rest are holes."""
    cu = bpy.data.curves.new("slab", "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = max(thick / 2 - bevel, .05)
    cu.bevel_depth = bevel
    cu.bevel_resolution = 3
    cu.offset = -bevel
    for pts in loops:
        s = cu.splines.new("POLY")
        s.points.add(len(pts) - 1)
        for q, (x, y) in zip(s.points, pts):
            q.co = (x, y, 0, 1)
        s.use_cyclic_u = True
    o = bpy.data.objects.new("slab", cu)
    o.location.z = z
    cu.materials.append(mat)
    S.collection.objects.link(o)
    return o


def rrect(x0, y0, x1, y1, r=3, n=5):
    out = []
    for cx, cy, a in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180), (x1 - r, y0 + r, 270)):
        out += [(cx + r * math.cos(math.radians(a + 90 * i / n)), cy + r * math.sin(math.radians(a + 90 * i / n))) for i in range(n + 1)]
    return out


def circle(x, y, r, n=96):
    return [(x + r * math.cos(math.tau * i / n), y + r * math.sin(math.tau * i / n)) for i in range(n)]


def smooth(o, mat):
    o.data.materials.append(mat)
    for f in o.data.polygons:
        f.use_smooth = True
    return o


def torus(x, y, z, R, r, mat, rot=(0, 0, 0), squash=1.0):
    bpy.ops.mesh.primitive_torus_add(location=(x, y, z), rotation=rot, major_radius=R, minor_radius=r, major_segments=128, minor_segments=24)
    o = bpy.context.object
    o.scale.z = squash
    return smooth(o, mat)


def ball(x, y, z, r, mat, sz=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(location=(x, y, z), radius=r, segments=32, ring_count=16)
    o = bpy.context.object
    o.scale.z = sz
    return smooth(o, mat)


def bolt(x, y, z, r, mat):
    """A six-sided head on a washer, never two turned alike."""
    slab([circle(x, y, r * 1.45, 32)], z + .3, 1.4, mat, .4)
    a = random.random() * math.tau
    slab([[(x + r * math.cos(a + i * math.tau / 6), y + r * math.sin(a + i * math.tau / 6)) for i in range(6)]], z + 1.6, 2.4, mat, .55)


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


def light(w, y=60):
    """The world's own light: a cold key from the upper left, a warm lamp from the right, a thin rim from above."""
    lamp((-w * .5, y + 230, 260), 130, 2.6e6, "dfe6ff", (0, y, 0))
    lamp((w * .55, y + 60, 200), 90, 5.5e5, "ffb060", (w * .15, y, 0))
    lamp((0, y + 300, 40), 260, 9e5, "ffffff", (0, y, 0))


def console():
    clean()
    iron = metal("iron", "5b606c", rust=.42)
    dark = metal("dark", "3a3b44", rust=.25, rough=.5)
    brass = metal("brass", "a8793a", "ffe2a6", rust=0, rough=.3)
    steel = metal("steel", "7d808a", "ffffff", rust=.3, rough=.32)
    floor = plain("floor", "0c0a0d", .7)
    ox, oy, r = 209, 58, 44
    slots = [(-146, 16), (-92, 16), (44, 16), (98, 16)]
    # the body: one thick plate with everything let into it
    edge = [(-160, 4), (160, 4), (166, 12), (166, 84), (152, 101), (-152, 101), (-166, 84), (-166, 12)]
    holes = [rrect(x - 1, y - 1, x + 49, y + 49, 4) for x, y in slots] + [circle(0, 44, 32), rrect(-147, 84, 99, 95, 3), rrect(-143, 5.5, 143, 10.5, 2)]
    holes += [[(x - 8, 89.5), (x, 81.5), (x + 8, 89.5), (x, 97.5)] for x in (114, 131.5, 149)]
    slab([edge] + holes, 0, 12, iron, 2.0)
    slab([[(-158, 6), (158, 6), (158, 98), (-158, 98)]], -8, 2, floor, .3)
    # panels a step higher, so the light has something to catch
    for s in (-1, 1):
        x0, x1 = sorted((s * 38.5, s * 152))
        slab([rrect(x0, 11.5, x1, 80, 5)] + [rrect(x - 2.5, y - 2.5, x + 50.5, y + 50.5, 5) for x, y in slots if x * s > 0], 6.5, 4, dark, 1.0)
        for q in (s * 95.5,):
            bolt(q, 74, 8, 2.0, steel)
            bolt(q, 14.5, 8, 0.01, steel)
        for q in (42.5, 148):
            bolt(s * q, 75, 8, 1.9, steel)
    for x, y in slots:
        slab([rrect(x - 2, y - 2, x + 50, y + 50, 5), rrect(x + .6, y + .6, x + 47.4, y + 47.4, 3.5)], 8, 6, steel, 1.1)
    slab([rrect(-149.5, 81.5, 101.5, 97.5, 5), rrect(-146, 85, 98, 94, 2.5)], 6.5, 5, brass, 1.0)
    for x in (114, 131.5, 149):
        slab([[(x - 9.5, 89.5), (x, 80), (x + 9.5, 89.5), (x, 99)], [(x - 6.2, 89.5), (x, 83.3), (x + 6.2, 89.5), (x, 95.7)]], 7, 5, brass, .9)
    slab([rrect(-145.5, 3.8, 145.5, 12.2, 3), rrect(-142, 6, 142, 10, 1.5)], 6.5, 3, dark, .8)
    # the medallion of the ultimate
    torus(0, 44, 7, 35.2, 4.6, steel, squash=.9)
    torus(0, 44, 10.5, 32.0, 1.3, brass)
    for i in range(24):
        a = math.tau * i / 24
        ball(35.6 * math.cos(a), 44 + 35.6 * math.sin(a), 10.8, 1.25, brass)
    for i in range(3):
        a = math.pi / 2 + math.tau * i / 3
        o = slab([rrect(-4.5, -3.5, 4.5, 3.5, 1.2)], 0, 5, dark, .9)
        o.location = (36 * math.cos(a), 44 + 36 * math.sin(a), 11.5)
        o.rotation_euler.z = a + math.pi / 2
        ball(36 * math.cos(a), 44 + 36 * math.sin(a), 14.3, 1.5, brass, .7)
    # the orbs' cradles
    for s in (-1, 1):
        x = ox * s
        torus(x, oy, 6, r + 6.0, 6.2, iron)
        torus(x, oy, 11.5, r + 6.4, 1.7, steel)
        torus(x, oy, 8.5, r + .9, 1.5, brass)
        for i in range(4):
            a = math.pi / 4 + math.pi / 2 * i
            u, v = math.cos(a), math.sin(a)
            o = slab([[(-8, -8), (8, -8), (6.5, 8), (-6.5, 8)]], 0, 9, dark, 1.4)
            o.location = (x + u * (r + 6), oy + v * (r + 6), 11)
            o.rotation_euler.z = a + math.pi / 2
            bolt(x + u * (r + 7), oy + v * (r + 7), 15.6, 2.4, brass)
        # the arm to the outer socket
        slab([rrect(min(s * 258, s * 286), 28, max(s * 258, s * 286), 52, 3)], -2, 9, iron, 1.6)
        for y in (33, 47):
            slab([rrect(min(s * 260, s * 280), y - 2.2, max(s * 260, s * 280), y + 2.2, 2)], 4, 6, steel, 1.4)
        c = 299 * s
        slab([[(c - 22, 3), (c + 22, 3), (c + 28, 9), (c + 28, 74), (c + 21, 81), (c - 21, 81), (c - 28, 74), (c - 28, 9)], rrect(c - 22, 9, c + 22, 73, 4)], 1, 12, iron, 2)
        slab([rrect(c - 24.5, 6.5, c + 24.5, 75.5, 6), rrect(c - 21.5, 9.5, c + 21.5, 72.5, 4)], 7.5, 5, steel, 1.1)
        slab([rrect(c - 24, 7, c + 24, 75, 3)], -8, 2, floor, .3)
        for q in ((-24, 7), (24, 7)):
            pass
    # the level: a stone set in the foot of the left orb
    y = 14
    slab([[(-ox - 17.5, y), (-ox, y - 13.8), (-ox + 17.5, y), (-ox, y + 17.5)], [(-ox - 12, y), (-ox, y - 11.5), (-ox + 12, y), (-ox, y + 12)]], 14, 8, brass, 1.4)
    slab([[(-ox - 13, y), (-ox, y - 12), (-ox + 13, y), (-ox, y + 13)]], 11, 3, plain("stone", "2a0a10", .3), .3)
    # and its twin under the right one: a red stone
    slab([[(ox - 13, y), (ox, y - 11), (ox + 13, y), (ox, y + 13)], [(ox - 8, y), (ox, y - 7.4), (ox + 8, y), (ox, y + 8)]], 14, 8, brass, 1.4)
    slab([[(ox - 9, y), (ox, y - 8), (ox + 9, y), (ox, y + 9)]], 14, 5, plain("gem", "b01526", .15, 0, .35), 1.8)
    light(660)
    glow((-ox, oy, 34), 20, 9e4, "ff2030")
    glow((ox, oy, 34), 20, 9e4, "3a6cff")
    shoot("console", -330, 0, 330, 118)



def flask():
    """The flask in its niche, 44 x 64: five pictures, from empty (0) to full (4)."""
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
        juice = plain("juice", "e06a08", .05, 0, .10)
        jp = juice.node_tree.nodes["Principled BSDF"]
        jp.inputs["Transmission Weight"].default_value = .75
        jp.inputs["IOR"].default_value = 1.33
        # the back of the niche: riveted plate, lit from behind the flask
        bpy.ops.mesh.primitive_plane_add(size=140, location=(22, 32, -16))
        bpy.context.object.data.materials.append(dark)
        for x in (3, 41):
            for y in (4, 60):
                bolt(x, y, -16, 1.6, steel)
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
                ball(cx + math.cos(a) * k, h, 2 + abs(math.sin(a)) * k * .9, .5 + random.random() * .8, plain("b", "ffc860", .1, 0, .5))
            glow((cx, min(cy, top * .6), -13), 5, 4.2e3 * (.5 + lv * .16), "ff8a18")
        # what holds it: a collar, a ring round its belly, two ribs and a foot
        lathe([(6.2, 43.2), (8.4, 43.6), (8.8, 45), (7.2, 46.2), (7.2, 48.6), (8.2, 49.6), (8.2, 51.6), (6.4, 52.4)], cx, 0, 2, brass)
        torus(cx, cy, 2, R + .5, 1.35, brass, rot=(math.pi / 2, 0, 0))
        for i in range(9):
            a = math.pi * (i + .5) / 9
            ball(cx + (R + 1.5) * math.cos(a), cy, 2 + (R + 1.5) * math.sin(a), .95, steel)
        for t in (-1, 1):
            o = torus(cx, cy, 2, R + .45, .95, brass, rot=(0, math.radians(58) * t, 0))
        lathe([(0.01, 2.2), (11.5, 2.2), (12, 3.6), (10.2, 5.4), (8.6, 7.2)], cx, 0, 2, brass)
        lathe([(5.4, 50), (5.8, 55), (6.6, 58), (6.2, 59.6), (0.01, 60)], cx, 0, 2, cork)
        for i in range(3):
            torus(cx, 46.6 + i * .9, 2, 7.5, .55, cord, rot=(math.pi / 2, 0, 0))
        # a seal of red wax hanging from the cord
        lathe([(.4, 0), (.4, 9)], cx + 6, 38, 9.4, cord, 12)
        o = ball(cx + 6.4, 36.5, 13.5, 4.3, wax, .38)
        torus(cx + 6.4, 36.5, 14.6, 2.6, .5, wax)
        slab([[(cx + 6.4 + math.cos(math.radians(a)) * r, 36.5 + math.sin(math.radians(a)) * r) for a, r in zip(range(90, 450, 45), (2.2, .7) * 4)]], 15.2, .7, wax, .15)
        w = 1.5
        lamp((-50, 110, 120), 45, 3.6e5, "e6ecff", (cx, 30, 0))
        lamp((95, 60, 80), 30, 9e4, "ffb060", (cx, 30, 0))
        lamp((cx, 120, 0), 60, 1.0e5, "ffffff", (cx, 40, 0))
        shoot("flask_%d" % lv, 0, 0, 44, 64)


def bars():
    """A plain steel channel with solid ends. tube: 160 x 22, its hole is 14 high and begins 8 from each end."""
    for name, inner, rim, end in (("tube", 14, 4, 9), ("tube_thin", 7, 3, 6)):
        clean()
        steel = metal("steel", "666a76", "ffffff", rust=.34, rough=.34)
        dark = metal("dark", "3a3b44", rust=.2, rough=.5)
        w, h = 160, inner + rim * 2
        slab([rrect(.4, .4, w - .4, h - .4, 3 if inner > 9 else 2), rrect(end, rim, w - end, h - rim, 1.5)], 4, 7, steel, 1.1)
        slab([rrect(end - .8, rim - .8, w - end + .8, h - rim + .8, 2), rrect(end + .1, rim + .1, w - end - .1, h - rim - .1, 1.4)], 6.8, 2.2, dark, .5)
        if inner > 9:
            for x in (end * .5, w - end * .5):
                bolt(x, h / 2, 7.4, 1.7, steel)
        lamp((-60, 230, 240), 130, 2.2e6, "dfe6ff", (80, 10, 0))
        lamp((80, 260, 60), 200, 8e5, "ffffff", (80, 10, 0))
        lamp((260, 40, 160), 80, 3e5, "ffb060", (110, 10, 0))
        shoot(name, 0, 0, w, h)
    # the strip under the top bar: no ends, it goes on
    clean()
    steel = metal("steel", "666a76", "ffffff", rust=.4, rough=.34)
    slab([rrect(-20, 1.2, 180, 6.8, 1)], 2, 5, steel, 1.2)
    slab([rrect(-20, 6, 180, 14, 1)], -2, 4, metal("dark", "3a3b44", rust=.3, rough=.5), .8)
    for x in (40, 120):
        bolt(x, 4, 4.6, 1.3, steel)
    lamp((-60, 230, 240), 130, 2.2e6, "dfe6ff", (80, 5, 0))
    lamp((260, 40, 160), 80, 3e5, "ffb060", (110, 5, 0))
    shoot("rail", 0, 0, 160, 8)
    # what fills a bar: thick, lit from above. Grey: the game gives it its colour
    from PIL import Image
    from scipy import ndimage as nd
    g = np.random.default_rng(5)
    w, h = 288, 42
    y = (np.arange(h) + .5) / h
    body = .50 + .42 * np.exp(-((y - .27) / .13) ** 2) + .16 * (1 - y) - .22 * y ** 3
    n = nd.gaussian_filter(g.standard_normal((h, w)), (2.2, 14), mode="wrap") + .5 * nd.gaussian_filter(g.standard_normal((h, w)), (1, 5), mode="wrap")
    v = np.clip(body[:, None] * (1 + .10 * n / n.std()), 0, 1)
    Image.fromarray((np.repeat(v[..., None], 3, 2) * 255).astype(np.uint8)).save(OUT + "fill.png")


def skull():
    from skimage import measure
    import importlib.util
    src = open(os.path.join(HERE, "ui_make.py")).read()
    a, b = src.index("def seg("), src.index("def claw_d(")      # the shape itself is written down there
    ns = {"np": np}
    exec(src[a:b], ns)
    clean()
    step = .5
    X, Y, Z = np.arange(-128, .51, step), np.arange(-54, 66, step), np.arange(-32, 36, step)
    F = np.empty((len(X), len(Y), len(Z)), np.float32)
    for i in range(0, len(X), 16):
        P = np.stack(np.meshgrid(X[i:i + 16], Y, Z, indexing="ij"), -1)
        F[i:i + 16] = ns["skull_d"](P.reshape(-1, 3)).reshape(P.shape[:3])
    F = np.concatenate([F[:-1], F[:-1][::-1][:len(X)]], 0)
    from scipy import ndimage as nd                    # old bone: lumps, pits, and grooves that run along the horns
    g = np.random.default_rng(3)
    for sig, amp in ((1.3, .07), (3.5, .22), (9, .5)):
        N = nd.gaussian_filter(g.standard_normal(F.shape).astype(np.float32), (sig * 1.6, sig, sig))
        F += N / N.std() * amp
    N = nd.gaussian_filter(g.standard_normal(F.shape).astype(np.float32), (5, 2.2, 2.2))
    N /= N.std()
    F += .7 * np.exp(-(N / .07) ** 2)                 # cracks: where the noise crosses nothing
    v, f, _, _ = measure.marching_cubes(F, 0, spacing=(step,) * 3)
    v += (X[0], Y[0], Z[0])
    me = bpy.data.meshes.new("skull")
    me.from_pydata(v.tolist(), [], f[:, ::-1].tolist())
    me.update()
    bone = metal("bone", "6b5a49", "e8d2ac", rust=0, rough=.55, wear=.9)
    n, l = bone.node_tree.nodes, bone.node_tree.links
    p = n["Principled BSDF"]
    for k in list(l):
        if k.to_socket.name == "Metallic":
            l.remove(k)
    p.inputs["Metallic"].default_value = 0
    p.inputs["Subsurface Weight"].default_value = .12
    p.inputs["Subsurface Radius"].default_value = (3, 1.2, .7)
    # dirt in the hollows, and the horns go black towards their tips
    col = p.inputs["Base Color"].links[0].from_socket
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 9
    r = n.new("ShaderNodeMapRange")
    r.inputs[1].default_value, r.inputs[2].default_value = .35, .95
    l.new(ao.outputs["AO"], r.inputs[0])
    m1 = n.new("ShaderNodeMix"); m1.data_type = "RGBA"
    l.new(r.outputs[0], m1.inputs[0]); m1.inputs[6].default_value = lin("2a120e"); l.new(col, m1.inputs[7])
    geo = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); ab = n.new("ShaderNodeMath"); ab.operation = "ABSOLUTE"
    l.new(geo.outputs["Position"], sep.inputs[0]); l.new(sep.outputs[0], ab.inputs[0])
    r2 = n.new("ShaderNodeMapRange"); r2.inputs[1].default_value, r2.inputs[2].default_value = 26, 62
    l.new(ab.outputs[0], r2.inputs[0])
    mu = n.new("ShaderNodeMix"); mu.data_type = "RGBA"
    l.new(r2.outputs[0], mu.inputs[0]); l.new(m1.outputs[2], mu.inputs[6]); mu.inputs[7].default_value = lin("2c2527")
    l.new(mu.outputs[2], p.inputs["Base Color"])
    o = bpy.data.objects.new("skull", me)
    S.collection.objects.link(o)
    smooth(o, bone)
    lamp((-120, 210, 190), 90, 1.9e6, "e6ecff", (0, 10, 0))
    lamp((170, 60, 120), 60, 4.2e5, "ffb060", (30, 10, 0))
    lamp((0, -150, 90), 160, 5e5, "ff2030", (0, 0, 0))             # his own health glows up at him
    lamp((0, 200, -60), 200, 9e5, "aab4d8", (0, 20, 0))
    shoot("skull", -128, -52, 128, 60)


def boxes():
    """What windows and buttons are cut from: corners stay, the middle repeats (UiSkin.Fine). Nothing stands out past its edge."""
    import itertools
    def lights(w):
        lamp((-w * .8, w * 2.4, 230), 120, 1.5e6, "dfe6ff", (w / 2, w / 2, 0))
        lamp((w * 2.2, w, 150), 80, 2.2e5, "ffb060", (w / 2, w / 2, 0))
    # a window: a heavy rim with a brass line inside, and a bolted plate over every corner. Its middle is open
    clean()
    iron, dark = metal("iron", "5b606c", rust=.42), metal("dark", "3a3b44", rust=.3, rough=.5)
    brass, steel = metal("brass", "a8793a", "ffe2a6", rust=0, rough=.3), metal("steel", "7d808a", "ffffff", rust=.3, rough=.32)
    S.view_settings.exposure = 1.5
    w = 240
    slab([rrect(.4, .4, w - .4, w - .4, 4), rrect(8, 8, w - 8, w - 8, 2)], 3, 7, iron, 1.6)
    slab([rrect(7.4, 7.4, w - 7.4, w - 7.4, 2), rrect(9.4, 9.4, w - 9.4, w - 9.4, 1.5)], 2, 4, brass, .7)
    for sx, sy in itertools.product((0, 1), (0, 1)):
        f = lambda pts: [((w - x) if sx else x, (w - y) if sy else y) for x, y in pts]
        slab([f([(.6, .6), (30, .6), (30, 8.5), (17, 11), (11, 17), (8.5, 30), (.6, 30)])], 7, 5, dark, 1.2)
        for q in ((6.4, 6.4), (24, 4.8), (4.8, 24)):
            bolt(*f([q])[0], 9.4, 1.9 if q[0] == q[1] else 1.4, brass if q[0] == q[1] else steel)
    lights(w)
    shoot("frame", 0, 0, w, w)
    # a small box: a thin rim
    clean()
    iron = metal("iron", "6a6058", "ffe8c8", rust=.35)
    w = 120
    slab([rrect(.3, .3, w - .3, w - .3, 3), rrect(3.2, 3.2, w - 3.2, w - 3.2, 1.6)], 2, 4, iron, .9)
    lights(w)
    shoot("box", 0, 0, w, w)
    # buttons: a pressed plate in a rim. (face, rust on it, rim, how bright)
    for name, face, rough, rim, red, ex in (("btn", "38322f", .5, "steel", 0, -.1), ("btn_hi", "51483f", .45, "brass", 0, .15), ("btn_on", "7c121f", .4, "steel", 1, -1.0),
            ("wax", "8e1524", .36, "brass", 1, -.6), ("wax_hi", "a81b2c", .32, "brass", 1, -.05), ("wax_off", "37302f", .6, "steel", 0, -.7)):
        clean()
        S.view_settings.exposure = ex
        m = metal("face", face, "e8a898" if face[0] in "789b" else "c8c4c4", rust=0, rough=rough, wear=.7)
        if red:                           # red enamel, not red metal
            for k in list(m.node_tree.links):
                if k.to_socket.name == "Metallic":
                    m.node_tree.links.remove(k)
            m.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .25
        r = metal("steel", "7d808a", "ffffff", rust=.3, rough=.32) if rim == "steel" else metal("brass", "a8793a", "ffe2a6", rust=0, rough=.3)
        w, h = 120, 48
        slab([rrect(.3, .3, w - .3, h - .3, 4), rrect(2.6, 2.6, w - 2.6, h - 2.6, 2.6)], 2, 4.5, r, .9)
        slab([rrect(1.5, 1.5, w - 1.5, h - 1.5, 3)], -1.5, 3, m, .3)
        slab([rrect(5, 5, w - 5, h - 5, 2.5)], .4, 3, m, 1.2)
        lamp((-60, 190, 230), 120, 1.5e6, "dfe6ff", (60, 24, 0))
        lamp((260, 40, 150), 80, 2.2e5, "ffb060", (60, 24, 0))
        shoot(name, 0, 0, w, h)


{"console": console, "flask": flask, "bars": bars, "skull": skull, "boxes": boxes}[WHAT]()
