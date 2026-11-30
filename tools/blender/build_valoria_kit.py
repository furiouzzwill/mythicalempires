"""Build the Valoria kit in Blender and export each piece as a GLB.

Modelled from the ChatGPT concept prompts and art in assets/concept/: half-timbered houses
with grey stone ground floors, white plaster, dark timber and steep blue slate roofs; white
stone walls, towers and a gatehouse with blue cone roofs and gold tips; crowned-lion
banners; the market stall, well, lamp post, cart, barrel and crate; plus trees, rocks,
fences and hay for Valorian Fields.

Run with Blender's Python from the repo root:

    python tools/blender/build_valoria_kit.py            # every asset
    python tools/blender/build_valoria_kit.py house_a     # just some

Writes assets/world/valoria/<name>.glb. Sizes are real metres; fronts face -Y in Blender,
which is +Z in Godot.
"""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit_lib import Part  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "world" / "valoria"
TEX = ROOT / "assets" / "textures" / "valoria"
BANNER_IMG = str(TEX / "banner_crest.jpg")
CREST_IMG = str(TEX / "crest_disc.jpg")
PI = math.pi


# ------------------------------------------------------------------ shared pieces

def banner_bounds(v):
    """Outline of the banner in banner_crest.jpg: straight sides, then a point at the bottom."""
    if v <= 0.74:
        return 0.045, 0.955
    t = min(1.0, (v - 0.74) / (0.985 - 0.74))
    return 0.045 + (0.5 - 0.045) * t, 0.955 - (0.955 - 0.5) * t


def banner(p: Part, w=1.4, h=4.0, loc=(0, 0, 0), rod=True, wave=0.03):
    """A crowned-lion banner hanging from a rod, its top at loc, facing -Y."""
    x, y, z = loc
    p.picture_sheet(w, h, BANNER_IMG, "banner_crest", loc=(x, y, z), bounds=banner_bounds,
                    v_range=(0.03, 0.985), wave=wave, cols=6, rows=14)
    if rod:
        p.cyl(0.035, w + 0.5, (x, y + 0.02, z + 0.02), "iron", rot=(0, PI / 2, 0), seg=8)
        for s in (-1, 1):
            p.sphere(0.07, (x + s * (w / 2 + 0.27), y + 0.02, z + 0.02), "gold", seg=10, rings=6)
        # brackets back to the wall
        for s in (-1, 1):
            p.box((0.05, 0.3, 0.05), (x + s * (w / 2 + 0.05), y + 0.16, z + 0.02), "iron")


def crest_disc(p: Part, r=0.9, loc=(0, 0, 0)):
    x, y, z = loc
    p.cyl(r + 0.08, 0.12, (x, y + 0.02, z), "gold", rot=(PI / 2, 0, 0), seg=32, smooth=False)
    p.picture_sheet(2 * r * 0.98, 2 * r * 0.98, CREST_IMG, "crest_disc", loc=(x, y - 0.045, z + r * 0.98),
                    bounds=lambda v: (0.5 - math.sqrt(max(0.0, 0.25 - (v - 0.5) ** 2)), 0.5 + math.sqrt(max(0.0, 0.25 - (v - 0.5) ** 2))),
                    v_range=(0.0, 1.0), cols=12, rows=12)


def window(p: Part, w=0.9, h=1.2, shutters="paint_blue", flower_box=True, arch=False):
    """A leaded, warmly lit window on a wall facing -Y, centred at the current frame."""
    p.box((w, 0.08, h), (0, 0.0, 0), "glass_lit")
    t = 0.12
    p.box((w + 2 * t, 0.16, t), (0, -0.04, h / 2 + t / 2), "timber")
    p.box((w + 2 * t, 0.2, t), (0, -0.06, -h / 2 - t / 2), "timber")
    for s in (-1, 1):
        p.box((t, 0.16, h), (s * (w / 2 + t / 2), -0.04, 0), "timber")
    p.box((0.05, 0.1, h), (0, -0.05, 0), "timber")
    p.box((w, 0.1, 0.05), (0, -0.05, 0.1), "timber")
    if arch:
        p.cyl(w / 2 + t, 0.16, (0, -0.04, h / 2), "timber", rot=(PI / 2, 0, 0), seg=16, smooth=False)
    if shutters:
        for s in (-1, 1):
            with p.at((s * (w / 2 + t + w / 4 + 0.02), -0.07, 0), (0, 0, s * 0.35)):
                p.box((w / 2, 0.06, h + 0.05), (0, 0, 0), shutters)
                for zz in (-h / 3, h / 3):
                    p.box((w / 2 + 0.02, 0.08, 0.06), (0, -0.01, zz), "iron")
    if flower_box:
        with p.at((0, -0.28, -h / 2 - t - 0.12)):
            p.box((w + 0.4, 0.42, 0.28), (0, 0, 0), "planks")
            rnd = random.Random(int(w * 1000 + h * 100))
            for i in range(7):
                fx = -w / 2 - 0.1 + (w + 0.2) * i / 6
                p.blob(0.13, (fx, rnd.uniform(-0.08, 0.08), 0.2), "leaves", lumps=0.4, subdiv=1, seed=i)
                p.blob(0.09, (fx + 0.05, rnd.uniform(-0.12, 0.05), 0.3), rnd.choice(["flower_blue", "flower_white", "flower_blue"]),
                       lumps=0.5, subdiv=1, seed=i * 3.1)


def arched_door(p: Part, w=1.3, h=2.3):
    """An arched plank door in a white stone frame, on a wall facing -Y, bottom at z=0."""
    fw = w + 0.4
    p.box((fw, 0.16, h), (0, -0.02, h / 2), "stone_white", bevel=0.02)
    p.cyl(fw / 2, 0.16, (0, -0.02, h), "stone_white", rot=(PI / 2, 0, 0), seg=20, smooth=False)
    p.box((w, 0.12, h), (0, -0.08, h / 2), "planks")
    p.cyl(w / 2, 0.12, (0, -0.08, h), "planks", rot=(PI / 2, 0, 0), seg=20, smooth=False)
    for zz in (0.5, h - 0.3):
        p.box((w * 0.75, 0.16, 0.08), (-w * 0.1, -0.1, zz), "iron")
    p.cyl(0.08, 0.04, (w * 0.3, -0.16, h * 0.45), "iron", rot=(PI / 2, 0, 0), seg=10)
    p.box((fw + 0.5, 0.7, 0.18), (0, -0.4, 0.09), "stone_grey", bevel=0.03)


def gable_roof(p: Part, w, d, z0, rise, mat="slate_blue", over=0.45, thick=0.22, y_center=0.0):
    """Two roof slabs meeting at a ridge running along Y."""
    a = math.atan2(rise, w / 2)
    s = math.hypot(w / 2, rise) + over
    length = d + 2 * over
    for side in (1, -1):
        cx = side * (w / 4) + side * (over / 2) * math.cos(a)
        cz = z0 + rise / 2 - (over / 2) * math.sin(a)
        cx += side * math.sin(a) * thick / 2
        cz += math.cos(a) * thick / 2
        p.box((s, length, thick), (cx, y_center, cz), mat, rot=(0, side * a, 0))
    # ridge cap
    p.box((0.32, length + 0.05, 0.2), (0, y_center, z0 + rise + 0.12), "timber" if mat != "thatch" else "thatch")


# ------------------------------------------------------------------ houses

def house(name, w=6.5, d=6.5, g=3.3, u=3.1, jetty=0.5, pitch=1.25, door_x=-1.2, chimney_x=1.6,
          shutters="paint_blue", roof="slate_blue", stone_ground=True, seed=1, dormer=False):
    rnd = random.Random(seed)
    p = Part(name)
    front = -d / 2
    # ground floor
    p.box((w, d, g), (0, 0, g / 2), "stone_grey" if stone_ground else "plaster")
    p.box((w + 0.16, d + 0.16, 0.35), (0, 0, 0.17), "stone_grey", bevel=0.03)
    for i in range(int(g / 0.42)):  # quoins up the front corners
        z = 0.42 * i + 0.21
        ww = 0.55 if i % 2 == 0 else 0.38
        for s in (-1, 1):
            p.box((ww, 0.06, 0.36), (s * (w / 2 - ww / 2 + 0.03), front - 0.03, z), "stone_white", bevel=0.02)
    with p.at((door_x, front, 0)):
        arched_door(p)
    win_x = 1.5 if door_x < 0 else -1.5
    with p.at((win_x, front - 0.04, 1.6)):
        window(p, 1.0, 1.1, shutters=None, flower_box=True, arch=False)
    # upper floor overhangs the street
    uy = -jetty / 2
    uf = front - jetty
    p.box((w + 0.2, d + jetty, u), (0, uy, g + u / 2), "plaster")
    for i in range(int(w / 0.6) + 1):  # joist ends under the overhang
        x = -w / 2 + 0.15 + i * (w - 0.3) / int(w / 0.6)
        p.box((0.16, jetty + 0.2, 0.2), (x, front - jetty / 2, g - 0.08), "timber")
    p.box((w + 0.3, 0.24, 0.24), (0, uf - 0.02, g + 0.1), "timber")
    # timber frame on the front: posts, rails and braces
    posts = [-w / 2, -w / 4, 0, w / 4, w / 2]
    for x in posts:
        p.box((0.2, 0.1, u), (x, uf - 0.06, g + u / 2), "timber")
    p.box((w + 0.3, 0.1, 0.2), (0, uf - 0.06, g + u - 0.1), "timber")
    p.box((w + 0.2, 0.1, 0.16), (0, uf - 0.06, g + 0.75), "timber")
    for a, b in zip(posts, posts[1:]):
        if rnd.random() < 0.6:
            mx = (a + b) / 2
            span = b - a
            ang = math.atan2(u * 0.45, span)
            p.box((math.hypot(span, u * 0.45), 0.08, 0.14), (mx, uf - 0.07, g + 0.75 + u * 0.22), "timber",
                  rot=(0, ang if rnd.random() < 0.5 else -ang, 0))
    # timber frame on the sides
    for s in (-1, 1):
        sx = s * (w / 2 + 0.1)
        for yy in (uf + 0.1, uy, d / 2 - 0.1):
            p.box((0.08, 0.2, u), (sx + s * 0.02, yy, g + u / 2), "timber")
        p.box((0.08, d + jetty, 0.18), (sx + s * 0.02, uy, g + u - 0.1), "timber")
        with p.at((sx + s * 0.06, uy, g + u * 0.55), (0, 0, s * PI / 2)):
            window(p, 0.8, 1.0, shutters=shutters, flower_box=False)
    # upper windows on the front
    for x in (-w / 4 - w / 8, w / 4 + w / 8) if w > 6 else (-w / 4, w / 4):
        with p.at((x, uf - 0.08, g + u * 0.55)):
            window(p, 0.95, 1.2, shutters=shutters, flower_box=rnd.random() < 0.8)
    # gable and roof
    rise = (w / 2) * pitch
    z0 = g + u
    p.prism([(-w / 2 - 0.1, z0), (w / 2 + 0.1, z0), (0, z0 + rise)], uf, d / 2, "plaster")
    # gable timbers
    p.box((0.18, 0.1, rise - 0.3), (0, uf - 0.06, z0 + (rise - 0.3) / 2), "timber")
    p.box((w * 0.55, 0.1, 0.16), (0, uf - 0.06, z0 + rise * 0.4), "timber")
    for s in (-1, 1):
        a = math.atan2(rise, w / 2)
        p.box((math.hypot(w / 2, rise), 0.1, 0.2), (s * w / 4, uf - 0.07, z0 + rise / 2), "timber", rot=(0, s * a, 0))
    with p.at((0, uf - 0.08, z0 + rise * 0.22)):
        window(p, 0.7, 0.9, shutters=None, flower_box=False)
    gable_roof(p, w + 0.2, d + jetty, z0, rise, roof, over=0.5, y_center=uy)
    if dormer:
        with p.at((w / 4, uy + 0.6, z0 + rise * 0.35), (0, 0, 0)):
            p.box((1.4, 1.6, 1.4), (0, 0, 0.6), "plaster")
            gable_roof(p, 1.5, 1.8, 1.3, 0.9, roof, over=0.15, thick=0.14)
    if chimney_x is not None:
        cy = d / 2 - 1.2
        top = z0 + rise * (1 - abs(chimney_x) / (w / 2)) + 1.5
        p.box((0.8, 0.8, top), (chimney_x, cy, top / 2), "stone_grey", bevel=0.02)
        p.box((1.0, 1.0, 0.2), (chimney_x, cy, top), "stone_grey", bevel=0.02)
        p.box((0.5, 0.5, 0.3), (chimney_x, cy, top + 0.25), "shadow")
    return p


def house_shop(name="house_shop"):
    """A house with an open shopfront and a striped awning on the ground floor."""
    p = house(name, w=7.5, d=7.0, door_x=2.3, chimney_x=-2.0, seed=7)
    front = -3.5
    with p.at((-1.0, front - 0.6, 2.6)):
        for i in range(6):
            mat = "cloth_blue" if i % 2 == 0 else "cloth_cream"
            p.box((0.7, 1.4, 0.06), (-1.75 + i * 0.7, -0.2, -0.25), mat, rot=(-0.35, 0, 0))
        p.box((4.3, 0.08, 0.3), (0, -0.85, -0.55), "cloth_blue")
    for i in range(3):
        p.box((0.55, 0.55, 0.55), (-2.2 + i * 0.7, front - 0.5, 0.28), "planks", bevel=0.02)
    return p


def farmhouse(name="farmhouse"):
    """A one-storey farmhouse with a thatched roof, for Valorian Fields."""
    p = Part(name)
    w, d, g = 8.0, 6.0, 3.0
    front = -d / 2
    p.box((w + 0.2, d + 0.2, 0.6), (0, 0, 0.3), "stone_grey", bevel=0.03)
    p.box((w, d, g), (0, 0, g / 2), "plaster")
    for x in (-w / 2, -w / 6, w / 6, w / 2):
        p.box((0.2, 0.1, g), (x, front - 0.05, g / 2), "timber")
        p.box((0.2, 0.1, g), (x, d / 2 + 0.05, g / 2), "timber")
    p.box((w + 0.2, 0.1, 0.2), (0, front - 0.05, g - 0.1), "timber")
    for s in (-1, 1):
        p.box((0.1, d, 0.2), (s * (w / 2 + 0.05), 0, g - 0.1), "timber")
    with p.at((w / 3, front, 0)):
        arched_door(p, 1.2, 2.1)
    for x in (-w / 3, 0):
        with p.at((x, front - 0.06, 1.6)):
            window(p, 0.9, 1.0, shutters="paint_blue", flower_box=True)
    rise = (w / 2) * 0.95
    p.prism([(-w / 2, g), (w / 2, g), (0, g + rise)], front, d / 2, "plaster")
    gable_roof(p, w, d, g, rise, "thatch", over=0.7, thick=0.45)
    p.box((0.9, 0.9, g + rise + 1.0), (-w / 4, 0.8, (g + rise + 1.0) / 2), "stone_grey", bevel=0.02)
    return p


# ------------------------------------------------------------------ city defences

def merlons(p: Part, length, z, y, width=0.9, gap=0.75, depth=0.6, height=0.95, mat="stone_white"):
    n = int(length / (width + gap))
    start = -((n - 1) * (width + gap)) / 2
    for i in range(n):
        p.box((width, depth, height), (start + i * (width + gap), y, z + height / 2), mat, bevel=0.04)


def wall(name="wall", length=10.0, height=6.0, thick=2.2, with_banner=False):
    p = Part(name)
    base_h = 1.6
    p.box((length, thick + 0.3, base_h), (0, 0, base_h / 2), "stone_grey")
    p.box((length, thick, height - base_h - 0.6), (0, 0, base_h + (height - base_h - 0.6) / 2), "stone_white")
    p.box((length, thick + 0.35, 0.3), (0, 0, height - 0.75), "stone_white", bevel=0.04)  # string course
    p.box((length, thick + 0.35, 0.45), (0, 0, height - 0.37), "stone_white")
    for i in range(int(length / 1.25)):  # corbels under the walkway
        x = -length / 2 + 0.6 + i * 1.25
        p.box((0.35, 0.3, 0.5), (x, -thick / 2 - 0.12, height - 1.1), "stone_white", bevel=0.03)
    merlons(p, length, height, -thick / 2 + 0.1)
    merlons(p, length, height, thick / 2 - 0.1, height=0.6)
    for s in (-1, 1):  # buttresses
        p.prism([(-0.45, 0), (0.45, 0), (0.45, 2.4), (0, 3.4), (-0.45, 2.4)], -thick / 2 - 0.9, -thick / 2,
                "stone_white", loc=(s * length * 0.28, 0, 0))
        p.box((1.0, 1.05, base_h), (s * length * 0.28, -thick / 2 - 0.45, base_h / 2), "stone_grey")
    for s in (-1, 1):  # arrow slits
        p.box((0.16, 0.1, 0.9), (s * length * 0.15, -thick / 2 - 0.02, height - 2.2), "shadow")
    if with_banner:
        banner(p, w=1.5, h=4.2, loc=(0, -thick / 2 - 0.12, height - 1.0))
    return p


def round_tower(p: Part, r=3.0, h=14.0, roof_h=6.5, loc=(0, 0, 0), windows=3, merlon_count=10, spikes=True):
    x, y, z = loc
    p.cyl(r + 0.35, 2.2, (x, y, z + 1.1), "stone_grey", r2=r + 0.1, seg=28, smooth=True)
    body = h - 3.0
    p.cyl(r, body, (x, y, z + 2.2 + body / 2 - 0.2), "stone_white", seg=28)
    for zz in (z + 2.2 + body * 0.4, z + 2.2 + body * 0.75):
        p.cyl(r + 0.12, 0.25, (x, y, zz), "stone_white", seg=28)
    top = z + h - 1.0
    for i in range(merlon_count * 2):  # corbels
        a = 2 * PI * i / (merlon_count * 2)
        p.box((0.35, 0.5, 0.5), (x + math.cos(a) * (r + 0.15), y + math.sin(a) * (r + 0.15), top - 0.35), "stone_white",
              rot=(0, 0, a))
    p.cyl(r + 0.45, 0.4, (x, y, top), "stone_white", seg=28)
    for i in range(merlon_count):
        a = 2 * PI * (i + 0.5) / merlon_count
        mx, my = x + math.cos(a) * (r + 0.25), y + math.sin(a) * (r + 0.25)
        p.box((0.85, 0.45, 0.9), (mx, my, top + 0.65), "stone_white", rot=(0, 0, a + PI / 2), bevel=0.04)
        if spikes and i % 2 == 0:
            p.cyl(0.16, 0.5, (mx, my, top + 1.35), "gold", r2=0.0, seg=6)
    p.cyl(r + 0.2, roof_h, (x, y, top + 0.2 + roof_h / 2), "slate_blue", r2=0.05, seg=28)
    p.cyl(r + 0.25, 0.15, (x, y, top + 0.28), "gold", seg=28)
    fz = top + 0.2 + roof_h
    p.lathe([(0.0, fz - 0.1), (0.22, fz), (0.16, fz + 0.3), (0.28, fz + 0.5), (0.0, fz + 1.6)], loc=(x, y, 0), mat="gold", seg=10)
    for i in range(windows):
        a = -PI / 2 + (i - (windows - 1) / 2) * 0.9
        wx, wy = x + math.cos(a) * (r + 0.02), y + math.sin(a) * (r + 0.02)
        with p.at((wx, wy, z + 4.5 + i * 2.6), (0, 0, a + PI / 2)):
            p.box((0.5, 0.15, 1.1), (0, 0, 0), "glass_lit")
            p.box((0.75, 0.2, 0.15), (0, -0.03, -0.62), "stone_white")
            p.cyl(0.25, 0.15, (0, 0, 0.55), "glass_lit", rot=(PI / 2, 0, 0), seg=12, smooth=False)


def tower(name="tower"):
    p = Part(name)
    round_tower(p, r=3.0, h=14.0)
    return p


def gate(name="gate"):
    """Two round towers joined by a gatehouse with a walk-through pointed arch."""
    p = Part(name)
    gw, gd, gh = 9.0, 6.0, 10.0
    aw, ah = 4.6, 6.2
    # the walk-through: a box with a pointed arch cut out
    spring = ah - 2.6
    r = aw * 0.78
    arch = [(-aw / 2, -1.0)]
    for i in range(13):  # left arc up to the point
        t = i / 12
        cx = -aw / 2 + r
        x = -aw / 2 + t * (aw / 2)
        z = spring + math.sqrt(max(0.0, r * r - (x - cx) ** 2))
        arch.append((x, z))
    for i in range(1, 13):  # right arc back down
        t = i / 12
        cx = aw / 2 - r
        x = t * (aw / 2)
        z = spring + math.sqrt(max(0.0, r * r - (x - cx) ** 2))
        arch.append((x, z))
    arch.append((aw / 2, -1.0))
    p.boolean_box((gw, gd, gh), (0, 0, gh / 2), [("poly", (arch, -gd / 2 - 1, gd / 2 + 1))], mat="stone_white")
    side_w = (gw - aw) / 2
    for s in (-1, 1):
        p.box((side_w + 0.15, gd + 0.3, 1.4), (s * (aw / 2 + side_w / 2 + 0.07), 0, 0.7), "stone_grey")
    p.box((aw, gd + 0.4, 0.06), (0, 0, 0.03), "cobblestone")
    # arch trim
    for yy in (-gd / 2 - 0.08, gd / 2 + 0.08):
        for s in (-1, 1):
            p.box((0.55, 0.3, spring), (s * (aw / 2 + 0.27), yy, spring / 2), "stone_white", bevel=0.03)
    # portcullis raised in the arch, spikes down
    for i in range(7):
        x = -aw / 2 + 0.35 + i * (aw - 0.7) / 6
        p.box((0.1, 0.12, 2.4), (x, -gd / 2 + 0.6, ah - 1.2), "iron")
        p.cyl(0.07, 0.3, (x, -gd / 2 + 0.6, ah - 2.55), "gold", r2=0.0, seg=6, rot=(PI, 0, 0))
    for j in range(3):
        p.box((aw, 0.12, 0.1), (0, -gd / 2 + 0.6, ah - 2.2 + j * 0.8), "iron")
    # top: string course, corbels, battlements
    p.box((gw + 0.3, gd + 0.3, 0.35), (0, 0, gh + 0.17), "stone_white", bevel=0.04)
    merlons(p, gw, gh + 0.35, -gd / 2 + 0.15)
    merlons(p, gw, gh + 0.35, gd / 2 - 0.15)
    for i in range(8):
        p.box((0.4, 0.3, 0.5), (-gw / 2 + 0.6 + i * (gw - 1.2) / 7, -gd / 2 - 0.12, gh - 0.4), "stone_white", bevel=0.03)
    # crest above the arch, banners and torches either side
    crest_disc(p, 0.75, (0, -gd / 2 - 0.1, ah + 1.6))
    for s in (-1, 1):
        banner(p, w=1.3, h=3.6, loc=(s * 3.1, -gd / 2 - 0.12, gh - 1.2))
        with p.at((s * (aw / 2 + 0.9), -gd / 2 - 0.15, 2.6)):
            p.box((0.12, 0.35, 0.12), (0, -0.1, 0), "iron")
            p.lathe([(0.05, 0.0), (0.18, 0.35), (0.2, 0.45), (0.0, 0.45)], loc=(0, -0.3, 0.05), mat="iron", seg=8)
            p.blob(0.18, (0, -0.3, 0.62), "flame", scale=(1, 1, 1.6), lumps=0.35, subdiv=1)
    # the two towers
    for s in (-1, 1):
        round_tower(p, r=2.8, h=13.5, roof_h=5.5, loc=(s * (gw / 2 + 1.6), 0.4, 0), windows=2, merlon_count=9)
    return p


def castle(name="castle"):
    """Valoria's royal castle: a landmark for the hill, seen from the city."""
    p = Part(name)
    W, D = 64.0, 52.0
    wall_h = 12.0
    # curtain walls
    for (cx, cy, ln, rot) in [(0, -D / 2, W, 0), (0, D / 2, W, 0), (-W / 2, 0, D, PI / 2), (W / 2, 0, D, PI / 2)]:
        with p.at((cx, cy, 0), (0, 0, rot)):
            p.box((ln, 4.0, 2.5), (0, 0, 1.25), "stone_grey")
            p.box((ln, 3.4, wall_h - 2.5), (0, 0, 2.5 + (wall_h - 2.5) / 2), "stone_white")
            p.box((ln, 4.0, 0.5), (0, 0, wall_h), "stone_white")
            merlons(p, ln, wall_h + 0.25, -1.75, width=1.4, gap=1.1, depth=0.7, height=1.4)
    for sx in (-1, 1):
        for sy in (-1, 1):
            round_tower(p, r=5.0, h=24.0, roof_h=11.0, loc=(sx * W / 2, sy * D / 2, 0), windows=3, merlon_count=12)
    # gatehouse towers on the front wall
    for s in (-1, 1):
        round_tower(p, r=3.6, h=18.0, roof_h=8.0, loc=(s * 6.0, -D / 2 - 1.0, 0), windows=2, merlon_count=10)
    p.box((8.0, 2.0, 7.0), (0, -D / 2 - 1.2, 3.5), "shadow")
    banner(p, w=2.4, h=6.5, loc=(-9.8, -D / 2 - 2.15, 11.0), wave=0.05)
    banner(p, w=2.4, h=6.5, loc=(9.8, -D / 2 - 2.15, 11.0), wave=0.05)
    # great hall
    with p.at((0, 2.0, 0)):
        p.box((34.0, 16.0, 18.0), (0, 0, 9.0), "stone_white")
        gable_roof(p, 34.0, 16.0, 18.0, 9.0, "slate_blue", over=0.8, thick=0.6)
        for i in range(7):
            with p.at((-14 + i * 4.6, -8.05, 11.0)):
                p.box((1.6, 0.2, 4.2), (0, 0, 0), "glass_lit")
                p.cyl(0.8, 0.2, (0, 0, 2.1), "glass_lit", rot=(PI / 2, 0, 0), seg=12, smooth=False)
    # keep
    with p.at((0, 8.0, 0)):
        p.box((18.0, 16.0, 38.0), (0, 0, 19.0), "stone_white")
        p.box((19.0, 17.0, 1.0), (0, 0, 38.5), "stone_white")
        merlons(p, 18.0, 39.0, -8.0, width=1.3, gap=1.0, depth=0.7, height=1.3)
        p.cyl(12.6, 12.0, (0, 0, 39.0 + 6.0), "slate_blue", r2=0.3, seg=4, rot=(0, 0, PI / 4), smooth=False)
        p.lathe([(0.0, 50.8), (0.4, 51.0), (0.3, 51.6), (0.5, 52.0), (0.0, 54.5)], mat="gold", seg=10)
        for sx in (-1, 1):
            for sy in (-1, 1):
                round_tower(p, r=2.4, h=44.0, roof_h=8.0, loc=(sx * 9.0, sy * 8.0, 0), windows=0, merlon_count=8)
        for row in range(4):
            for i in range(4):
                with p.at((-6.0 + i * 4.0, -8.05, 16.0 + row * 6.0)):
                    p.box((1.3, 0.2, 2.6), (0, 0, 0), "glass_lit")
    return p


# ------------------------------------------------------------------ props

def market_stall(name="market_stall"):
    p = Part(name)
    w, d = 3.4, 2.0
    for x in (-w / 2 + 0.1, w / 2 - 0.1):
        p.box((0.16, 0.16, 2.6), (x, -d / 2 + 0.1, 1.3), "planks")
        p.box((0.16, 0.16, 3.0), (x, d / 2 - 0.1, 1.5), "planks")
        p.box((0.12, 0.6, 0.12), (x, -d / 2 + 0.4, 2.35), "planks", rot=(0.8, 0, 0))
    p.box((w, d * 0.8, 0.1), (0, 0, 0.95), "planks")
    p.box((w, 0.08, 0.9), (0, -d * 0.4, 0.5), "planks")
    for x in (-w / 2 + 0.1, 0, w / 2 - 0.1):
        p.box((0.1, 0.1, 0.9), (x, -d * 0.4 - 0.05, 0.45), "timber")
    p.box((w * 0.92, 0.04, 0.6), (0, -d * 0.4 - 0.08, 0.6), "cloth_blue")
    # awning sloping toward the customer, with a pointed cream hem
    a = math.atan2(0.45, d + 0.6)
    p.box((w + 0.5, d + 0.8, 0.05), (0, -0.25, 2.8), "cloth_blue", rot=(-a, 0, 0))
    hem_y = -d / 2 - 0.62
    p.box((w + 0.5, 0.05, 0.22), (0, hem_y, 2.52), "cloth_blue")
    n = 8
    for i in range(n):
        x0 = -(w + 0.5) / 2 + i * (w + 0.5) / n
        x1 = x0 + (w + 0.5) / n
        p.prism([(x0, 2.42), (x1, 2.42), ((x0 + x1) / 2, 2.12)], hem_y - 0.03, hem_y + 0.03, "cloth_cream")
    p.box((w + 0.5, 0.06, 0.05), (0, hem_y - 0.01, 2.43), "cloth_cream")
    # goods: a crate of apples, baskets of bread, cheese, pitchers
    with p.at((-1.0, -0.2, 1.0)):
        p.box((0.75, 0.5, 0.28), (0, 0, 0.14), "planks")
        rnd = random.Random(3)
        for i in range(14):
            p.sphere(0.07, (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.18, 0.18), 0.3 + rnd.uniform(0, 0.05)), "apple", seg=8, rings=5)
    with p.at((0.0, -0.25, 1.0)):
        p.lathe([(0.25, 0.0), (0.32, 0.2), (0.33, 0.24), (0.0, 0.24)], mat="thatch", seg=14)
        for i in range(3):
            p.sphere(0.09, (-0.12 + i * 0.12, 0.0, 0.28), "bread", scale=(1, 2.6, 0.8), seg=10, rings=6, rot=(0, 0, 0.3))
    with p.at((0.9, -0.15, 1.0)):
        p.cyl(0.22, 0.18, (0, 0, 0.09), "cheese", seg=16)
        p.cyl(0.2, 0.16, (0.05, 0.02, 0.26), "cheese", seg=16)
        p.lathe([(0.0, 0.0), (0.1, 0.0), (0.12, 0.12), (0.07, 0.25), (0.08, 0.3), (0.0, 0.3)], loc=(0.35, 0.15, 0), mat="iron", seg=12)
    with p.at((w / 2 - 0.1, -d / 2 + 0.05, 2.2)):
        p.box((0.25, 0.25, 0.32), (0.15, -0.15, -0.3), "glass_lit")
        p.cyl(0.2, 0.25, (0.15, -0.15, -0.05), "iron", r2=0.02, seg=4, rot=(0, 0, PI / 4))
    p.box((0.6, 0.6, 0.6), (-w / 2 - 0.45, 0.4, 0.3), "planks", bevel=0.02)
    return p


def well(name="well"):
    p = Part(name)
    rnd = random.Random(5)
    for ring in range(3):
        n = 14
        for i in range(n):
            a = 2 * PI * (i + (0.5 if ring % 2 else 0)) / n
            p.box((0.55, 0.32, 0.3), (math.cos(a) * 1.0, math.sin(a) * 1.0, 0.15 + ring * 0.3), "stone_grey",
                  rot=(0, 0, a + PI / 2), bevel=0.04)
    p.cyl(1.18, 0.16, (0, 0, 0.98), "stone_white", seg=24, smooth=False)
    p.cyl(0.82, 0.05, (0, 0, 0.6), "water", seg=24, smooth=False)
    p.cyl(0.86, 0.55, (0, 0, 0.27), "shadow", seg=24)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.18, 0.18, 2.4), (sx * 0.95, sy * 0.95, 1.2), "timber")
    for s in (-1, 1):
        p.box((2.1, 0.16, 0.16), (0, s * 0.95, 2.35), "timber")
        p.box((0.16, 2.1, 0.16), (s * 0.95, 0, 2.35), "timber")
    p.cyl(1.75, 1.1, (0, 0, 2.95), "slate_blue", r2=0.05, seg=4, rot=(0, 0, PI / 4), smooth=False)
    p.lathe([(0.0, 3.45), (0.12, 3.5), (0.08, 3.65), (0.14, 3.75), (0.0, 4.25)], mat="gold", seg=8)
    p.cyl(0.07, 2.2, (0, 0, 1.75), "timber", rot=(0, PI / 2, 0), seg=10)
    p.cyl(0.14, 0.45, (0, 0, 1.75), "rope", rot=(0, PI / 2, 0), seg=12)
    p.box((0.05, 0.05, 0.4), (1.2, 0, 1.6), "iron")
    p.box((0.05, 0.35, 0.05), (1.2, 0.17, 1.4), "iron")
    p.cyl(0.015, 0.7, (0, 0, 1.38), "rope", seg=6)
    p.lathe([(0.16, 0.0), (0.2, 0.3), (0.0, 0.3)], loc=(0, 0, 0.9), mat="planks", seg=12, caps=True)
    return p


def lamp_post(name="lamp_post"):
    p = Part(name)
    p.box((0.55, 0.55, 0.6), (0, 0, 0.3), "stone_grey", bevel=0.04)
    p.lathe([(0.16, 0.6), (0.12, 0.8), (0.07, 0.95), (0.07, 2.9), (0.1, 3.0), (0.06, 3.05)], mat="iron", seg=10)
    for z in (1.4, 2.4):
        p.cyl(0.1, 0.1, (0, 0, z), "gold", seg=10)
    for s in (-1, 1):
        p.box((0.32, 0.04, 0.04), (s * 0.18, 0, 2.85), "iron", rot=(0, s * 0.6, 0))
    p.box((0.34, 0.34, 0.45), (0, 0, 3.32), "glass_lit")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.04, 0.04, 0.5), (sx * 0.18, sy * 0.18, 3.32), "iron")
    p.cyl(0.32, 0.25, (0, 0, 3.68), "iron", r2=0.05, seg=4, rot=(0, 0, PI / 4), smooth=False)
    p.lathe([(0.0, 3.78), (0.05, 3.8), (0.0, 4.0)], mat="gold", seg=8)
    return p


def banner_pole(name="banner_pole"):
    p = Part(name)
    p.box((0.5, 0.5, 0.4), (0, 0, 0.2), "stone_grey", bevel=0.03)
    p.cyl(0.06, 5.6, (0, 0, 3.0), "planks", seg=10)
    p.lathe([(0.0, 5.75), (0.08, 5.8), (0.0, 6.1)], mat="gold", seg=8)
    banner(p, w=1.3, h=3.4, loc=(0, -0.1, 5.4))
    return p


def cart(name="cart"):
    p = Part(name)
    p.box((1.7, 1.1, 0.08), (0, 0, 0.75), "planks")
    for s in (-1, 1):
        p.box((1.7, 0.06, 0.45), (0, s * 0.55, 0.98), "planks")
        p.box((0.06, 1.1, 0.45), (s * 0.85, 0, 0.98), "planks")
        for x in (-0.82, 0.0, 0.82):
            p.box((0.07, 0.1, 0.5), (x, s * 0.57, 0.98), "iron")
    p.cyl(0.05, 1.6, (0, 0, 0.55), "iron", rot=(PI / 2, 0, 0), seg=8)
    for s in (-1, 1):
        with p.at((0, s * 0.72, 0.55)):
            p.cyl(0.55, 0.1, (0, 0, 0), "iron", rot=(PI / 2, 0, 0), seg=24)
            p.cyl(0.49, 0.12, (0, 0, 0), "planks", rot=(PI / 2, 0, 0), seg=24)
            p.cyl(0.4, 0.14, (0, 0, 0), "shadow", rot=(PI / 2, 0, 0), seg=24)
            for i in range(8):
                a = PI * i / 8
                p.box((0.82, 0.08, 0.06), (0, 0, 0), "planks", rot=(0, a, 0))
            p.cyl(0.1, 0.18, (0, 0, 0), "iron", rot=(PI / 2, 0, 0), seg=10)
    for s in (-1, 1):
        p.box((1.6, 0.08, 0.08), (1.55, s * 0.4, 0.72), "planks", rot=(0, 0.12, 0))
    return p


def barrel(name="barrel"):
    p = Part(name)
    prof = [(0.32, 0.0), (0.37, 0.15), (0.4, 0.45), (0.37, 0.75), (0.32, 0.9)]
    p.lathe(prof, mat="planks", seg=20)
    for z in (0.08, 0.28, 0.62, 0.82):
        r = 0.32 + 0.08 * math.sin(PI * z / 0.9) + 0.012
        p.cyl(r, 0.06, (0, 0, z), "iron", seg=20)
    return p


def crate(name="crate"):
    p = Part(name)
    s = 0.8
    p.box((s, s, s), (0, 0, s / 2), "planks", bevel=0.015)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.1, 0.1, s + 0.02), (sx * s / 2, sy * s / 2, s / 2), "timber")
    for side in range(4):
        with p.at((0, 0, s / 2), (0, 0, side * PI / 2)):
            p.box((s * 1.25, 0.05, 0.09), (0, -s / 2 - 0.02, 0), "timber", rot=(0, PI / 4, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z in (0.05, s - 0.05):
                p.box((0.14, 0.14, 0.14), (sx * s / 2, sy * s / 2, z), "iron")
    return p


def sacks(name="sacks"):
    p = Part(name)
    for i, (x, y, r) in enumerate([(0, 0, 0.0), (0.5, 0.1, 0.4), (0.25, 0.45, 1.2)]):
        p.blob(0.3, (x, y, 0.28), "cloth_cream", scale=(1, 0.9, 1.15), lumps=0.12, subdiv=2, seed=i)
        p.cyl(0.08, 0.1, (x, y, 0.62), "rope", seg=8)
    return p


# ------------------------------------------------------------------ nature

def oak(name, seed):
    rnd = random.Random(seed)
    p = Part(name)
    h = rnd.uniform(4.5, 6.0)
    p.lathe([(0.55, 0.0), (0.38, 0.4), (0.3, 1.5), (0.26, h * 0.6), (0.12, h)], mat="bark", seg=10)
    for i in range(4):
        a = rnd.uniform(0, 2 * PI)
        z = rnd.uniform(h * 0.45, h * 0.7)
        p.cyl(0.1, 2.0, (math.cos(a) * 0.8, math.sin(a) * 0.8, z + 0.6), "bark", r2=0.05, seg=6, rot=(0, 0.9, a))
    centers = [(0, 0, h + 0.6, 2.4)]
    for i in range(6):
        a = 2 * PI * i / 6 + rnd.uniform(-0.3, 0.3)
        rr = rnd.uniform(1.5, 2.2)
        centers.append((math.cos(a) * rr, math.sin(a) * rr, h + rnd.uniform(-0.4, 0.8), rnd.uniform(1.4, 1.9)))
    for i, (x, y, z, r) in enumerate(centers):
        p.blob(r, (x, y, z), "leaves", scale=(1, 1, 0.8), lumps=0.3, subdiv=3, seed=seed * 7 + i)
    return p


def pine(name, seed):
    rnd = random.Random(seed)
    p = Part(name)
    h = rnd.uniform(8.0, 11.0)
    p.cyl(0.3, h * 0.35, (0, 0, h * 0.175), "bark", r2=0.22, seg=8)
    layers = 5
    for i in range(layers):
        t = i / layers
        r = 2.6 * (1 - t) + 0.5
        z = h * 0.25 + t * h * 0.7
        p.cyl(r, h * 0.3, (0, 0, z + h * 0.15), "pine_leaves", r2=0.0, seg=16)
    return p


def bush(name, seed):
    p = Part(name)
    rnd = random.Random(seed)
    for i in range(4):
        p.blob(rnd.uniform(0.6, 0.9), (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 0.5), "leaves",
               scale=(1, 1, 0.75), lumps=0.35, subdiv=3, seed=seed + i)
    return p


def rock(name, seed, size=1.2):
    p = Part(name)
    p.blob(size, (0, 0, size * 0.35), "rock", scale=(1.3, 1.0, 0.7), lumps=0.35, freq=1.2, subdiv=3, seed=seed)
    return p


def fence(name="fence", length=4.0):
    p = Part(name)
    for x in (-length / 2, 0, length / 2):
        p.box((0.16, 0.16, 1.3), (x, 0, 0.65), "timber")
    for z in (0.5, 1.05):
        p.box((length + 0.2, 0.08, 0.14), (0, 0, z), "planks")
    return p


def hay_bale(name="hay_bale"):
    p = Part(name)
    p.cyl(0.75, 1.3, (0, 0, 0.75), "hay", rot=(0, PI / 2, 0), seg=18)
    return p


def haystack(name="haystack"):
    p = Part(name)
    p.lathe([(1.6, 0.0), (1.75, 0.6), (1.5, 1.6), (0.9, 2.6), (0.0, 3.3)], mat="hay", seg=18)
    return p


# ------------------------------------------------------------------ the list

ASSETS = {
    "house_a": lambda: house("house_a", w=6.5, d=6.5, door_x=-1.3, chimney_x=1.6, seed=1),
    "house_b": lambda: house("house_b", w=5.5, d=7.0, g=3.4, u=3.4, door_x=1.0, chimney_x=-1.2, pitch=1.45, seed=2, dormer=False),
    "house_c": lambda: house("house_c", w=8.0, d=6.5, door_x=0.0, chimney_x=2.5, pitch=1.0, seed=3),
    "house_shop": house_shop,
    "farmhouse": farmhouse,
    "wall": lambda: wall("wall", with_banner=False),
    "wall_banner": lambda: wall("wall_banner", with_banner=True),
    "tower": tower,
    "gate": gate,
    "castle": castle,
    "market_stall": market_stall,
    "well": well,
    "lamp_post": lamp_post,
    "banner_pole": banner_pole,
    "cart": cart,
    "barrel": barrel,
    "crate": crate,
    "sacks": sacks,
    "oak_a": lambda: oak("oak_a", 1),
    "oak_b": lambda: oak("oak_b", 2),
    "oak_c": lambda: oak("oak_c", 3),
    "pine_a": lambda: pine("pine_a", 4),
    "pine_b": lambda: pine("pine_b", 5),
    "bush_a": lambda: bush("bush_a", 6),
    "bush_b": lambda: bush("bush_b", 7),
    "rock_a": lambda: rock("rock_a", 8, 1.2),
    "rock_b": lambda: rock("rock_b", 9, 2.2),
    "rock_c": lambda: rock("rock_c", 10, 0.6),
    "fence": fence,
    "hay_bale": hay_bale,
    "haystack": haystack,
}


def main(names):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for n in names:
        part = ASSETS[n]()
        tris = part.export(str(OUT / f"{n}.glb"))
        print(f"{n}: {tris} triangles")


if __name__ == "__main__":
    wanted = [a for a in sys.argv[1:] if a in ASSETS] or list(ASSETS)
    main(wanted)
