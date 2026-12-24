#!/usr/bin/env python3
"""Draws the eleven goods icons that had no picture: shell, ration and the nine kit items.
    python3 test/icons_make.py            writes assets/art/icon_<id>.png (64 x 64, like the other goods icons)
    python3 test/icons_make.py sheet.png  also saves a contact sheet beside the old icons, large and at menu size
Everything is drawn from shapes, lit from the top left, in a few tones a material, with a dark outline:
the same recipe the old icons follow. Change a shape here and run it again. Needs Pillow."""
import glob
import math
import os
import random
import sys
from PIL import Image, ImageDraw

S = 64
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
EDGE = (18, 14, 22, 255)            # the outline round every icon

STEEL = (150, 160, 176)
PALE = (214, 222, 234)
IRON = (84, 90, 104)
BRASS = (214, 158, 58)
GOLD = (250, 205, 96)
WOOD = (132, 84, 48)
LEATHER = (150, 92, 50)
OLIVE = (92, 104, 62)
RED = (196, 58, 48)
ORANGE = (240, 128, 52)
CREAM = (232, 214, 170)
BLACK = (38, 36, 44)
GLASS = (96, 214, 232)


def tone(c, k):
    """k below 1 darkens towards a cool shadow, above 1 lightens towards a warm white."""
    if k <= 1.0:
        return tuple(int(v * k + s * (1.0 - k) * 0.25) for v, s in zip(c, (30, 24, 60)))
    t = min(k - 1.0, 1.0)
    return tuple(int(v + (w - v) * t) for v, w in zip(c, (255, 250, 232)))


class Pic:
    def __init__(self, seed):
        self.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        self.rng = random.Random(seed)

    def lit(self, draw_mask, base, light=(-1.0, -1.0), deep=0.5, bright=1.35, steps=5):
        """Fills a shape with a few tones of one colour: brightest where it faces the light."""
        m = Image.new("L", (S, S), 0)
        draw_mask(ImageDraw.Draw(m))
        box = m.getbbox()
        if not box:
            return
        lx, ly = light
        ln = math.hypot(lx, ly)
        lx, ly = lx / ln, ly / ln
        cx, cy = (box[0] + box[2]) / 2.0, (box[1] + box[3]) / 2.0
        half = max(abs(lx) * (box[2] - box[0]) + abs(ly) * (box[3] - box[1]), 1.0) / 2.0
        px = self.im.load()
        mp = m.load()
        for y in range(box[1], box[3]):
            for x in range(box[0], box[2]):
                if mp[x, y] < 128:
                    continue
                t = ((x - cx) * lx + (y - cy) * ly) / half          # -1 in the shade .. 1 in the light
                t += (self.rng.random() - 0.5) * 0.14              # a little grain, so it is not a flat ramp
                q = round((t * 0.5 + 0.5) * (steps - 1)) / (steps - 1)
                q = min(max(q, 0.0), 1.0)
                px[x, y] = tone(base, deep + (bright - deep) * q) + (255,)

    def poly(self, pts, base, **kw):
        self.lit(lambda d: d.polygon(pts, fill=255), base, **kw)

    def oval(self, box, base, **kw):
        self.lit(lambda d: d.ellipse(box, fill=255), base, **kw)

    def rect(self, box, base, **kw):
        self.lit(lambda d: d.rectangle(box, fill=255), base, **kw)

    def band(self, pts, w, base, **kw):
        self.lit(lambda d: d.line(pts, fill=255, width=w, joint="curve"), base, **kw)

    def flat(self):
        return ImageDraw.Draw(self.im)

    def done(self):
        """A rim of light top left and of shade bottom right, then the dark outline: every clear pixel that touches the drawing."""
        a = self.im.getchannel("A")
        ap = a.load()
        px = self.im.load()
        clear = lambda u, v: not (0 <= u < S and 0 <= v < S) or ap[u, v] == 0
        for y in range(S):
            for x in range(S):
                if ap[x, y] == 0:
                    continue
                k = 1.0
                if clear(x + 1, y + 1) or clear(x + 2, y + 2) or clear(x, y + 2):
                    k = 0.62
                elif clear(x - 1, y - 1) or clear(x, y - 1):
                    k = 1.22
                if k != 1.0:
                    px[x, y] = tone(px[x, y][:3], k) + (255,)
        out = self.im.copy()
        op = out.load()
        for y in range(S):
            for x in range(S):
                if ap[x, y] > 0:
                    continue
                near = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1), (2, 0), (-2, 0), (0, 2), (0, -2)):
                    u, v = x + dx, y + dy
                    if 0 <= u < S and 0 <= v < S and ap[u, v] > 0:
                        near = True
                        break
                if near:
                    op[x, y] = EDGE
        return out


def spark(d, x, y, r, c=(255, 250, 220, 255)):
    d.line([(x - r, y), (x + r, y)], fill=c, width=2)
    d.line([(x, y - r), (x, y + r)], fill=c, width=2)
    d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=(255, 255, 255, 255))


def shell(p):
    # a mortar bomb, nose up and to the right: fat body, thin tail, four fins
    p.poly([(4, 44), (14, 40), (24, 50), (20, 60)], IRON, bright=1.3)                 # fins, across
    p.poly([(2, 56), (8, 50), (14, 56), (8, 62)], IRON, deep=0.4, bright=1.0)
    p.poly([(12, 42), (20, 34), (30, 44), (22, 52)], STEEL, bright=1.5)               # tail tube
    p.poly([(18, 30), (26, 18), (40, 10), (52, 12), (54, 24), (46, 38), (34, 46)], OLIVE, bright=1.7, deep=0.4)   # body
    p.poly([(46, 10), (60, 3), (61, 4), (54, 18)], BRASS, bright=1.7)                 # nose fuze
    d = p.flat()
    d.line([(24, 24), (40, 40)], fill=tone(GOLD, 1.0) + (255,), width=4)             # the painted band
    d.line([(24, 24), (40, 40)], fill=tone(GOLD, 1.5) + (255,), width=1)
    d.line([(30, 17), (42, 12)], fill=tone(OLIVE, 2.0) + (255,), width=2)            # light on the shoulder


def ration(p):
    # an opened tin of stew: the lid bent back, a label round it
    p.oval([8, 42, 52, 60], STEEL, deep=0.4)                                         # bottom rim
    p.rect([8, 24, 52, 51], STEEL, light=(-1.0, 0.0), bright=1.6, deep=0.4)          # side
    p.rect([8, 30, 52, 47], CREAM, light=(-1.0, 0.0), deep=0.5)                      # label
    p.rect([8, 35, 52, 42], RED, light=(-1.0, 0.0), deep=0.5, bright=1.4)
    p.oval([8, 14, 52, 34], PALE, bright=1.2, deep=0.6)                              # the open rim
    p.oval([12, 17, 48, 31], (176, 96, 44), bright=1.5, deep=0.6)                    # stew
    p.oval([34, 0, 62, 16], PALE, light=(-1.0, 1.0), bright=1.5, deep=0.5)           # lid, bent back
    d = p.flat()
    for x, y, c in ((18, 22, (226, 170, 80)), (28, 20, (120, 150, 60)), (36, 25, (226, 170, 80)), (24, 27, (150, 60, 40)), (41, 21, (120, 150, 60))):
        d.rectangle([x, y, x + 3, y + 2], fill=c + (255,))                           # what is in it
    d.line([(12, 27), (12, 49)], fill=tone(PALE, 1.6) + (255,), width=2)
    d.line([(46, 14), (50, 12)], fill=tone(IRON, 0.8) + (255,), width=2)             # the hinge


def k_edge(p):
    # a blade on a whetstone, with the glint of a fresh edge
    p.poly([(4, 46), (34, 38), (46, 46), (16, 56)], IRON, deep=0.5, bright=1.2)      # stone, top
    p.poly([(4, 46), (16, 56), (16, 62), (4, 52)], IRON, deep=0.3, bright=0.8)
    p.poly([(16, 56), (46, 46), (46, 52), (16, 62)], IRON, deep=0.35, bright=0.9)
    p.poly([(18, 44), (52, 6), (58, 4), (58, 12), (26, 50)], PALE, bright=1.6, deep=0.6)   # blade
    p.poly([(18, 44), (52, 6), (54, 8), (21, 47)], STEEL, deep=0.55)                 # its back
    p.poly([(10, 44), (24, 56), (20, 60), (6, 48)], BRASS)                           # guard
    p.poly([(4, 54), (12, 60), (8, 63), (1, 58)], LEATHER)                           # grip
    d = p.flat()
    d.line([(27, 49), (57, 13)], fill=(255, 255, 255, 255), width=2)             # the whetted edge
    spark(d, 44, 28, 5)


def k_guard(p):
    # a sword hilt with a broad cup guard: what you parry with
    p.poly([(29, 2), (35, 2), (35, 22), (29, 22)], PALE, light=(-1.0, 0.0), bright=1.5)     # stub of blade
    p.poly([(6, 22), (58, 22), (60, 28), (52, 38), (40, 34), (24, 34), (12, 38), (4, 28)], STEEL, bright=1.6)   # guard
    p.oval([18, 24, 46, 44], BRASS, bright=1.6)                                       # cup
    p.rect([27, 40, 37, 56], LEATHER, light=(-1.0, 0.0))                              # grip
    p.oval([24, 52, 40, 63], BRASS, bright=1.5)                                       # pommel
    d = p.flat()
    for y in (43, 47, 51):
        d.line([(27, y), (37, y + 2)], fill=tone(LEATHER, 0.5) + (255,), width=1)
    d.arc([20, 26, 44, 42], 200, 300, fill=tone(GOLD, 1.5) + (255,), width=2)
    d.line([(8, 25), (20, 24)], fill=(255, 255, 255, 255), width=2)


def k_plate(p):
    # a chest plate with a cross brace and rivets
    p.poly([(12, 8), (24, 4), (32, 10), (40, 4), (52, 8), (58, 22), (52, 46), (32, 60), (12, 46), (6, 22)], STEEL, bright=1.6, deep=0.45)
    p.poly([(24, 4), (32, 10), (40, 4), (38, 16), (32, 20), (26, 16)], IRON, deep=0.4)           # neck
    p.band([(10, 20), (54, 44)], 5, IRON, bright=1.1)                                         # brace
    p.band([(54, 20), (10, 44)], 5, IRON, bright=1.1)
    p.oval([26, 26, 38, 38], BRASS, bright=1.6)
    d = p.flat()
    for x, y in ((12, 21), (52, 21), (13, 43), (51, 43), (32, 54)):
        d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=tone(PALE, 1.5) + (255,))
    d.line([(12, 12), (20, 8)], fill=(255, 255, 255, 255), width=2)


def k_sight(p):
    # a telescope sight, big lens towards you
    p.poly([(8, 40), (40, 14), (50, 26), (18, 52)], IRON, bright=1.5, deep=0.45)       # tube
    p.poly([(4, 42), (12, 36), (22, 50), (14, 56)], BRASS, bright=1.5)                # eyepiece
    p.poly([(22, 28), (30, 22), (40, 34), (32, 40)], BRASS, bright=1.6)               # ring
    p.rect([24, 40, 34, 52], IRON, deep=0.4)                                         # mount
    p.rect([18, 50, 40, 56], IRON, deep=0.4, bright=1.0)
    p.oval([36, 4, 62, 30], BRASS, bright=1.6)                                       # front bell
    p.oval([40, 8, 58, 26], GLASS, bright=1.6, deep=0.45)                             # lens
    d = p.flat()
    d.line([(49, 9), (49, 25)], fill=tone(BLACK, 0.8) + (255,), width=1)             # cross hair
    d.line([(41, 17), (57, 17)], fill=tone(BLACK, 0.8) + (255,), width=1)
    d.rectangle([43, 11, 46, 13], fill=(255, 255, 255, 255))


def k_drum(p):
    # a drum magazine, seen from the side: a round can with a feed tower
    p.rect([24, 2, 40, 20], IRON, light=(-1.0, 0.0), bright=1.4)                     # feed tower
    p.rect([27, 0, 37, 5], GOLD, light=(-1.0, 0.0), bright=1.5)                      # the round on top
    p.oval([4, 12, 60, 62], IRON, bright=1.5, deep=0.4)                              # drum
    p.oval([12, 20, 52, 54], BLACK, light=(1.0, 1.0), bright=1.5, deep=0.8)          # sunk face
    for i in range(8):                                                               # rounds in a ring
        a = i * math.tau / 8.0 + 0.4
        x, y = 32 + math.cos(a) * 14.0, 37 + math.sin(a) * 12.0
        p.oval([x - 4, y - 4, x + 4, y + 4], BRASS, bright=1.7)
    p.oval([26, 31, 38, 43], STEEL, bright=1.6)                                      # hub
    d = p.flat()
    d.arc([7, 15, 57, 59], 190, 270, fill=tone(PALE, 1.3) + (255,), width=2)


def k_spring(p):
    # a coil spring between two end caps
    p.poly([(4, 50), (16, 44), (22, 54), (10, 60)], IRON, bright=1.4)
    p.poly([(44, 8), (56, 2), (62, 12), (50, 18)], IRON, bright=1.4)
    for i in range(5):                                                               # far side of the coils
        x, y = 14 + i * 8, 46 - i * 8
        p.band([(x + 8, y + 4), (x + 4, y - 12)], 3, BRASS, deep=0.3, bright=0.7)
    for i in range(5):                                                               # near side
        x, y = 12 + i * 8, 48 - i * 8
        p.band([(x - 2, y - 6), (x + 14, y + 4)], 5, BRASS, bright=1.8, deep=0.7)
    d = p.flat()
    for i in range(5):
        x, y = 12 + i * 8, 48 - i * 8
        d.line([(x, y - 6), (x + 6, y - 2)], fill=tone(GOLD, 1.6) + (255,), width=1)


def k_fuse(p):
    # a short stick of dynamite with the fuse already burning
    p.poly([(6, 40), (34, 20), (46, 36), (18, 58)], RED, bright=1.5, deep=0.5)        # stick
    p.poly([(6, 40), (12, 36), (24, 54), (18, 58)], CREAM, deep=0.55)                 # paper end
    p.poly([(30, 23), (34, 20), (46, 36), (42, 39)], CREAM, deep=0.6)
    p.band([(18, 34), (32, 52)], 3, BLACK)                                           # band
    p.band([(39, 28), (46, 18), (50, 20), (52, 12)], 3, WOOD, bright=1.5)              # fuse cord
    p.oval([44, 0, 62, 18], ORANGE, bright=1.9, deep=0.9)                             # flame
    d = p.flat()
    d.ellipse([49, 5, 57, 13], fill=(255, 240, 150, 255))
    d.rectangle([52, 8, 54, 10], fill=(255, 255, 255, 255))
    for x, y in ((42, 4), (60, 22), (46, 22), (62, 2)):
        d.rectangle([x, y, x + 1, y + 1], fill=(255, 214, 90, 255))
    d.line([(12, 42), (30, 28)], fill=tone(RED, 1.7) + (255,), width=2)


def k_satchel(p):
    # a canvas satchel charge: bag, flap, strap and a warning patch
    p.band([(14, 22), (20, 6), (44, 6), (50, 22)], 4, LEATHER, deep=0.4)               # strap
    p.poly([(6, 24), (58, 24), (60, 54), (54, 60), (10, 60), (4, 54)], OLIVE, bright=1.4, deep=0.45)    # bag
    p.poly([(6, 20), (58, 20), (58, 38), (32, 46), (6, 38)], OLIVE, bright=1.7, deep=0.7)             # flap
    p.rect([28, 38, 36, 50], BRASS, bright=1.6)                                      # buckle
    p.poly([(40, 46), (54, 46), (54, 56), (40, 56)], ORANGE, bright=1.5)               # patch
    d = p.flat()
    d.rectangle([30, 41, 34, 47], fill=tone(BLACK, 1.0) + (255,))
    d.line([(47, 48), (47, 52)], fill=tone(BLACK, 0.9) + (255,), width=2)            # "!"
    d.rectangle([46, 54, 47, 55], fill=tone(BLACK, 0.9) + (255,))
    d.line([(8, 38), (32, 46), (56, 38)], fill=tone(OLIVE, 0.4) + (255,), width=1)
    for x in range(10, 56, 6):
        d.rectangle([x, 22, x + 1, 23], fill=tone(CREAM, 1.0) + (255,))               # stitches


def k_powder(p):
    # a small keg with black powder heaped on top and spilled beside it
    p.oval([34, 50, 62, 62], BLACK, bright=1.15, deep=0.7)                             # spilled heap
    p.poly([(10, 14), (46, 14), (50, 34), (46, 58), (10, 58), (6, 34)], WOOD, light=(-1.0, 0.0), bright=1.6, deep=0.45)   # keg
    p.rect([8, 20, 48, 25], IRON, light=(-1.0, 0.0), bright=1.5)                     # hoops
    p.rect([7, 46, 49, 51], IRON, light=(-1.0, 0.0), bright=1.5)
    p.oval([10, 6, 46, 22], WOOD, bright=1.2, deep=0.6)                               # rim
    p.oval([13, 2, 43, 19], BLACK, bright=1.15, deep=0.7)                              # powder
    d = p.flat()
    for x in (18, 28, 38):
        d.line([(x, 26), (x, 45)], fill=tone(WOOD, 0.45) + (255,), width=1)
    for x, y in ((20, 7), (30, 5), (36, 10), (24, 12), (44, 54), (52, 56), (56, 52)):
        d.rectangle([x, y, x + 1, y + 1], fill=tone(STEEL, 1.2) + (255,))             # grains catching light
    d.polygon([(22, 30), (34, 30), (28, 42)], fill=tone(ORANGE, 1.1) + (255,))        # the flame mark
    d.polygon([(26, 33), (30, 33), (28, 38)], fill=(255, 226, 120, 255))


ICONS = {"shell": shell, "ration": ration, "k_edge": k_edge, "k_guard": k_guard, "k_plate": k_plate, "k_sight": k_sight, "k_drum": k_drum,
    "k_spring": k_spring, "k_fuse": k_fuse, "k_satchel": k_satchel, "k_powder": k_powder}


def main():
    made = {}
    for n, (id_, f) in enumerate(ICONS.items()):
        p = Pic(1000 + n)
        f(p)
        made[id_] = p.done()
        made[id_].save(os.path.join(OUT, "icon_%s.png" % id_))
    print("wrote %d icons to %s" % (len(made), os.path.normpath(OUT)))
    if len(sys.argv) > 1:
        old = [f for f in sorted(glob.glob(os.path.join(OUT, "icon_*.png"))) if os.path.basename(f)[5:-4] not in ICONS]
        rows = [[Image.open(f).convert("RGBA") for f in old[:11]], list(made.values())]
        sheet = Image.new("RGBA", (11 * 136 + 8, 2 * 190 + 8), (23, 27, 37, 255))
        for r, row in enumerate(rows):
            for i, im in enumerate(row):
                sheet.alpha_composite(im.resize((128, 128), Image.NEAREST), (8 + i * 136, 8 + r * 190))
                sheet.alpha_composite(im.resize((30, 30), Image.LANCZOS), (8 + i * 136, 142 + r * 190))
                sheet.alpha_composite(im.resize((22, 22), Image.LANCZOS), (50 + i * 136, 146 + r * 190))
        sheet.save(sys.argv[1])
        print("sheet", sys.argv[1])


if __name__ == "__main__":
    main()
