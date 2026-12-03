"""Valoria's enterable buildings: the tavern, the blacksmith, the general store and the castle's
throne room. Same look and materials as the rest of the kit (build_valoria_kit.py), but with
real doorways, rooms, floors, ceilings and furniture inside.

Each piece also saves <name>.json next to its GLB (see Part.light/point/indoor in kit_lib.py):
the warm lights the game adds inside, the spots the game uses for doors and walk routes, and
the box that counts as indoors.

    python tools/blender/build_valoria_interiors.py               # all four
    python tools/blender/build_valoria_interiors.py tavern        # just one
"""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit_lib import Part  # noqa: E402
from build_valoria_kit import OUT, banner, crest_disc, gable_roof, window  # noqa: E402

PI = math.pi
FLOOR = 0.12  # top of the floor inside; a stone sill ramps up to it at each door


# ------------------------------------------------------------------ walls and rooms

def wall_run(p: Part, length, height, thick, mat, openings=(), z0=0.0):
    """A straight wall along X centred on the current frame, faces at y = +-thick/2, from z0 up.
    openings: (x_centre, width, bottom, top), heights measured from z0."""
    x = -length / 2
    for ox, ow, ob, ot in sorted(openings):
        a, b = ox - ow / 2, ox + ow / 2
        if a - x > 1e-3:
            p.box((a - x, thick, height), ((x + a) / 2, 0, z0 + height / 2), mat)
        if ob > 1e-3:
            p.box((ow, thick, ob), (ox, 0, z0 + ob / 2), mat)
        if height - ot > 1e-3:
            p.box((ow, thick, height - ot), (ox, 0, z0 + (ot + height) / 2), mat)
        x = b
    if length / 2 - x > 1e-3:
        p.box((length / 2 - x, thick, height), ((x + length / 2) / 2, 0, z0 + height / 2), mat)


def shell(p: Part, w, d, g, t, outer="stone_grey", lining="plaster_in", floor="planks",
          front=(), back=(), left=(), right=()):
    """A ground-floor room: four walls with openings, a floor, and (optionally) a lining.
    The front wall faces -Y. Front/back openings are measured along X; left/right along Y.
    Openings are (centre, width, bottom, top); a bottom of 0 makes it a doorway."""
    with p.at((0, -d / 2 + t / 2, 0)):
        wall_run(p, w, g, t, outer, front)
    with p.at((0, d / 2 - t / 2, 0)):
        wall_run(p, w, g, t, outer, back)
    for side, ops in ((-1, left), (1, right)):
        with p.at((side * (w / 2 - t / 2), 0, 0), (0, 0, PI / 2)):
            wall_run(p, d - 2 * t, g, t, outer, ops)
    iw, idp = w - 2 * t, d - 2 * t
    p.box((iw, idp, FLOOR), (0, 0, FLOOR / 2), floor)
    if lining:
        lt = 0.04

        def lin(ops):
            return [(o[0], o[1], max(0.0, o[2] - FLOOR), o[3] - FLOOR) for o in ops]
        with p.at((0, -d / 2 + t + lt / 2, 0)):
            wall_run(p, iw, g - FLOOR, lt, lining, lin(front), z0=FLOOR)
        with p.at((0, d / 2 - t - lt / 2, 0)):
            wall_run(p, iw, g - FLOOR, lt, lining, lin(back), z0=FLOOR)
        for side, ops in ((-1, left), (1, right)):
            with p.at((side * (w / 2 - t - lt / 2), 0, 0), (0, 0, PI / 2)):
                wall_run(p, idp - 2 * lt, g - FLOOR, lt, lining, lin(ops), z0=FLOOR)
    # sills and ramps for the doorways in the front wall
    for ox, ow, ob, ot in front:
        if ob <= 1e-3:
            door_sill(p, ox, ow, -d / 2, t + 0.05)


def door_sill(p: Part, x, width, wall_y, depth, mat="stone_grey", run=0.8):
    """Fill the doorway's floor and ramp up to it from the street, so feet don't catch."""
    p.box((width, depth, FLOOR), (x, wall_y + depth / 2, FLOOR / 2), mat)
    with p.at((x, wall_y, 0), (0, 0, PI / 2)):
        p.prism([(-run, 0.0), (0.0, 0.0), (0.0, FLOOR)], -(width + 0.3) / 2, (width + 0.3) / 2, mat)


def inner_window(p: Part, w, h, pane=True):
    """A window frame on an inside wall facing +Y (into the room), centred on the frame.
    pane=True fills it with a glowing daylight pane (for rooms with no outside to see)."""
    if pane:
        p.box((w, 0.03, h), (0, 0.015, 0), "glass_day")
    t = 0.1
    p.box((w + 2 * t, 0.08, t), (0, 0.05, h / 2 + t / 2), "timber")
    p.box((w + 2 * t + 0.1, 0.2, 0.08), (0, 0.1, -h / 2 - 0.04), "timber")
    for s in (-1, 1):
        p.box((t, 0.08, h), (s * (w / 2 + t / 2), 0.05, 0), "timber")
    p.box((0.04, 0.06, h), (0, 0.04, 0), "timber")
    p.box((w, 0.06, 0.04), (0, 0.04, h * 0.15), "timber")


def outer_frame(p: Part, w, h, shutters="paint_blue", flower_box=True):
    """The outside of a window (frame, cross bars, shutters, flower box) with no pane, on a
    wall facing -Y and centred on the frame: kit_lib's window() minus its lit glass."""
    t = 0.12
    p.box((w + 2 * t, 0.16, t), (0, -0.04, h / 2 + t / 2), "timber")
    p.box((w + 2 * t, 0.2, t), (0, -0.06, -h / 2 - t / 2), "timber")
    for s in (-1, 1):
        p.box((t, 0.16, h), (s * (w / 2 + t / 2), -0.04, 0), "timber")
    p.box((0.05, 0.1, h), (0, -0.05, 0), "timber")
    p.box((w, 0.1, 0.05), (0, -0.05, 0.1), "timber")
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


def leaded_pane(p: Part, w, h):
    """Clear glass with thin lead lines, centred on the frame, facing along Y."""
    p.box((w, 0.02, h), (0, 0, 0), "glass")
    n = max(1, int(w / 0.3))
    for i in range(1, n):
        p.box((0.012, 0.03, h), (-w / 2 + i * w / n, 0, 0), "iron")
    m = max(1, int(h / 0.3))
    for i in range(1, m):
        p.box((w, 0.03, 0.012), (0, 0, -h / 2 + i * h / m), "iron")


def window_pair(p: Part, x, w, d, t, z, ww, wh, side="front", shutters="paint_blue", flowers=True, lined=True):
    """A real window through one of the walls: frames outside and in, and a clear leaded pane
    in the middle of the wall, so you can see into the room from the street and out from it."""
    inset = t + (0.04 if lined else 0.0) + 0.005
    if side == "front":
        with p.at((x, -d / 2 - 0.04, z)):
            outer_frame(p, ww, wh, shutters=shutters, flower_box=flowers)
        with p.at((x, -d / 2 + t / 2, z)):
            leaded_pane(p, ww, wh)
        with p.at((x, -d / 2 + inset, z)):
            inner_window(p, ww, wh, pane=False)
    else:
        s = -1 if side == "left" else 1
        with p.at((s * (w / 2 + 0.04), x, z), (0, 0, s * PI / 2)):
            outer_frame(p, ww, wh, shutters=shutters, flower_box=flowers)
        with p.at((s * (w / 2 - t / 2), x, z), (0, 0, s * PI / 2)):
            leaded_pane(p, ww, wh)
        with p.at((s * (w / 2 - inset), x, z), (0, 0, s * PI / 2)):
            inner_window(p, ww, wh, pane=False)


def ceiling_beams(p: Part, w, d, g, t, every=1.8):
    iw, idp = w - 2 * t, d - 2 * t
    n = max(1, int(iw / every))
    for i in range(n + 1):
        x = -iw / 2 + 0.12 + i * (iw - 0.24) / n
        p.box((0.22, idp, 0.28), (x, 0, g - 0.14), "timber")
    p.box((iw, 0.3, 0.32), (0, 0, g - 0.3), "timber")


def upper_storey(p: Part, w, d, g, u, jetty, pitch, rnd, shutters="paint_blue", roof="slate_blue",
                 chimney=None, upper_windows=None):
    """The half-timbered floor above, gable and roof, as on the kit houses. Its underside is
    the ceiling of the room below."""
    front = -d / 2
    uy = -jetty / 2
    uf = front - jetty
    p.box((w + 0.2, d + jetty, u), (0, uy, g + u / 2), "plaster")
    for i in range(int(w / 0.6) + 1):
        x = -w / 2 + 0.15 + i * (w - 0.3) / int(w / 0.6)
        p.box((0.16, jetty + 0.2, 0.2), (x, front - jetty / 2, g - 0.08), "timber")
    p.box((w + 0.3, 0.24, 0.24), (0, uf - 0.02, g + 0.1), "timber")
    nposts = max(4, int(round(w / 1.8)))
    posts = [-w / 2 + i * w / nposts for i in range(nposts + 1)]
    for x in posts:
        p.box((0.2, 0.1, u), (x, uf - 0.06, g + u / 2), "timber")
    p.box((w + 0.3, 0.1, 0.2), (0, uf - 0.06, g + u - 0.1), "timber")
    p.box((w + 0.2, 0.1, 0.16), (0, uf - 0.06, g + 0.75), "timber")
    for a, b in zip(posts, posts[1:]):
        if rnd.random() < 0.6:
            mx, span = (a + b) / 2, b - a
            ang = math.atan2(u * 0.45, span)
            p.box((math.hypot(span, u * 0.45), 0.08, 0.14), (mx, uf - 0.07, g + 0.75 + u * 0.22), "timber",
                  rot=(0, ang if rnd.random() < 0.5 else -ang, 0))
    for s in (-1, 1):
        sx = s * (w / 2 + 0.1)
        for yy in (uf + 0.1, uy, d / 2 - 0.1):
            p.box((0.08, 0.2, u), (sx + s * 0.02, yy, g + u / 2), "timber")
        p.box((0.08, d + jetty, 0.18), (sx + s * 0.02, uy, g + u - 0.1), "timber")
        with p.at((sx + s * 0.06, uy, g + u * 0.55), (0, 0, s * PI / 2)):
            window(p, 0.8, 1.0, shutters=shutters, flower_box=False)
    if upper_windows is None:
        upper_windows = (-w / 4 - w / 8, w / 4 + w / 8) if w > 6 else (-w / 4, w / 4)
    for x in upper_windows:
        with p.at((x, uf - 0.08, g + u * 0.55)):
            window(p, 0.95, 1.2, shutters=shutters, flower_box=rnd.random() < 0.8)
    rise = (w / 2) * pitch
    z0 = g + u
    p.prism([(-w / 2 - 0.1, z0), (w / 2 + 0.1, z0), (0, z0 + rise)], uf, d / 2, "plaster")
    p.box((0.18, 0.1, rise - 0.3), (0, uf - 0.06, z0 + (rise - 0.3) / 2), "timber")
    p.box((w * 0.55, 0.1, 0.16), (0, uf - 0.06, z0 + rise * 0.4), "timber")
    a = math.atan2(rise, w / 2)
    for s in (-1, 1):
        p.box((math.hypot(w / 2, rise), 0.1, 0.2), (s * w / 4, uf - 0.07, z0 + rise / 2), "timber", rot=(0, s * a, 0))
    with p.at((0, uf - 0.08, z0 + rise * 0.22)):
        window(p, 0.7, 0.9, shutters=None, flower_box=False)
    gable_roof(p, w + 0.2, d + jetty, z0, rise, roof, over=0.5, y_center=uy)
    if chimney:
        cx, cy = chimney
        top = z0 + rise * (1 - abs(cx) / (w / 2 + 0.1)) + 1.6
        p.box((0.9, 0.9, top - g), (cx, cy, (top + g) / 2), "stone_grey", bevel=0.02)
        p.box((1.1, 1.1, 0.2), (cx, cy, top), "stone_grey", bevel=0.02)
        p.box((0.55, 0.55, 0.3), (cx, cy, top + 0.25), "shadow")


def door_frame(p: Part, x, wall_y, width, height, mat="stone_white"):
    """Jambs and a lintel around an open doorway on an outside wall facing -Y."""
    for s in (-1, 1):
        p.box((0.32, 0.22, height), (x + s * (width / 2 + 0.16), wall_y - 0.08, height / 2), mat, bevel=0.02)
    p.box((width + 0.84, 0.26, 0.36), (x, wall_y - 0.1, height + 0.18), mat, bevel=0.02)


def door(p: Part, asset, hinge, direction, width, height, start_open=False, pair=None, angle=PI / 2):
    """Record a hinged door for the game (it's a separate model, door_<asset>.glb). hinge is the
    bottom of the hinge in the building's space; the closed leaf runs from it toward +X
    (direction 1) or -X (-1), and it swings open into the room (+Y)."""
    g = p._godot(hinge)
    p.meta.setdefault("doors", []).append({
        "asset": asset, "hinge": g, "yaw": 0.0 if direction > 0 else PI,
        "open": angle if direction > 0 else -angle, "width": width, "height": height,
        "start_open": start_open, "pair": pair})


def door_leaf(name, width, height, style="plank"):
    """One door leaf: hinge edge on the Z axis, running along +X, bottom at z=0, centred on
    y=0 and finished the same on both faces. Styles: plank, barn, great."""
    p = Part(name)
    th = 0.09 if style != "great" else 0.14
    p.box((width, th, height), (width / 2, 0, height / 2), "planks")
    n = max(2, int(width / 0.24))
    for i in range(1, n):
        for s in (-1, 1):
            p.box((0.016, 0.01, height - 0.06), (i * width / n, s * (th / 2 + 0.004), height / 2), "timber")
    for s in (-1, 1):  # a frame of rails round the edge
        y = s * (th / 2 + 0.012)
        p.box((width, 0.024, 0.12), (width / 2, y, 0.06), "timber")
        p.box((width, 0.024, 0.12), (width / 2, y, height - 0.06), "timber")
        p.box((0.12, 0.024, height), (0.06, y, height / 2), "timber")
        p.box((0.12, 0.024, height), (width - 0.06, y, height / 2), "timber")
        if style == "barn":
            a = math.atan2(height - 0.3, width - 0.25)
            p.box((math.hypot(width - 0.25, height - 0.3), 0.026, 0.14), (width / 2, y, height / 2), "timber", rot=(0, -a, 0))
    straps = [0.38, height - 0.42] if height < 4.0 else [0.6, height * 0.36, height * 0.64, height - 0.6]
    for zz in straps:
        p.cyl(0.04, 0.22, (0, 0, zz), "iron", seg=8)
        for s in (-1, 1):
            y = s * (th / 2 + 0.03)
            p.box((width * 0.78, 0.022, 0.1), (width * 0.39 + 0.02, y, zz), "iron")
            p.sphere(0.06, (width * 0.78 + 0.02, y, zz), "iron", scale=(1, 0.3, 1), seg=8, rings=4)
    hz = min(1.05, height * 0.4)
    for s in (-1, 1):
        y = s * (th / 2 + 0.03)
        p.cyl(0.06, 0.03, (width - 0.2, y, hz + 0.08), "iron", rot=(PI / 2, 0, 0), seg=10)
        with p.at((width - 0.2, y + s * 0.02, hz - 0.02), (PI / 2, 0, 0)):
            for i in range(12):
                a = 2 * PI * i / 12
                p.box((0.035, 0.02, 0.02), (math.cos(a) * 0.09, math.sin(a) * 0.09, 0), "iron", rot=(0, 0, a + PI / 2))
    if style == "great":
        for s in (-1, 1):
            y = s * (th / 2 + 0.03)
            for row in range(9):
                for col in range(4):
                    zz = 0.9 + row * (height - 1.8) / 8
                    xx = 0.3 + col * (width - 0.6) / 3
                    p.sphere(0.035, (xx, y, zz), "gold", seg=8, rings=4)
    return p


def lantern(p: Part, loc, hang=0.6, light=True, energy=1.2, rng=6.0):
    """An iron lantern hanging from the ceiling on a short chain; its glow is a game light."""
    x, y, z = loc
    p.cyl(0.015, hang, (x, y, z + hang / 2), "iron", seg=6)
    p.box((0.24, 0.24, 0.32), (x, y, z - 0.16), "glass_lit")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.03, 0.03, 0.36), (x + sx * 0.12, y + sy * 0.12, z - 0.16), "iron")
    p.cyl(0.2, 0.16, (x, y, z + 0.08), "iron", r2=0.03, seg=4, rot=(0, 0, PI / 4))
    p.box((0.28, 0.28, 0.04), (x, y, z - 0.34), "iron")
    if light:
        p.light((x, y, z - 0.2), (1.0, 0.62, 0.32), energy, rng, flicker=0.08)


def wall_lantern(p: Part, loc):
    """A lantern on a bracket beside an outside door, facing -Y (no game light; it's daytime)."""
    x, y, z = loc
    p.box((0.06, 0.4, 0.06), (x, y + 0.2, z + 0.25), "iron")
    p.box((0.22, 0.22, 0.3), (x, y, z), "glass_lit")
    p.cyl(0.18, 0.14, (x, y, z + 0.22), "iron", r2=0.03, seg=4, rot=(0, 0, PI / 4))
    p.box((0.26, 0.26, 0.04), (x, y, z - 0.17), "iron")


def candle(p: Part, loc, h=0.14):
    x, y, z = loc
    p.cyl(0.03, h, (x, y, z + h / 2), "wax", seg=8)
    p.sphere(0.022, (x, y, z + h + 0.03), "flame", scale=(1, 1, 1.8), seg=6, rings=4)


def mug(p: Part, loc):
    x, y, z = loc
    p.cyl(0.05, 0.12, (x, y, z + 0.06), "pewter", seg=10)
    p.box((0.02, 0.03, 0.07), (x + 0.065, y, z + 0.06), "pewter")


def bottle(p: Part, loc, mat="bottle", h=0.3):
    x, y, z = loc
    p.lathe([(0.0, 0.0), (0.06, 0.0), (0.065, h * 0.6), (0.02, h * 0.8), (0.022, h), (0.0, h)],
            loc=(x, y, z), mat=mat, seg=10)


def barrel_up(p: Part, loc, r=0.38, h=0.9):
    """A standing barrel. The game places the barrel model here (Meshy's when we have one)."""
    p.prop("barrel", loc, height=h)


def barrel_side(p: Part, loc, yaw=0.0):
    """A barrel lying on its side along X (turned by yaw), its middle over loc."""
    p.prop("barrel", loc, yaw=yaw, height=0.9, lie=True)


def crate_at(p: Part, loc, s=0.8, yaw=0.0):
    """A crate s metres tall. The game places the crate model here."""
    p.prop("crate", loc, yaw=yaw, height=s)


def sacks_at(p: Part, loc, yaw=0.0):
    """A pile of grain sacks (front toward -Y, turned by yaw). The game places the sacks model."""
    p.prop("sacks", loc, yaw=yaw, height=0.7)


def stool(p: Part, loc):
    x, y, z = loc
    p.cyl(0.2, 0.06, (x, y, z + 0.46), "planks", seg=12)
    for i in range(3):
        a = 2 * PI * i / 3
        p.box((0.05, 0.05, 0.46), (x + math.cos(a) * 0.12, y + math.sin(a) * 0.12, z + 0.23), "timber",
              rot=(math.sin(a) * 0.12, -math.cos(a) * 0.12, 0))


def round_table(p: Part, loc, rnd, r=0.62, stools=4, candle_on=True):
    x, y, z = loc
    p.cyl(r, 0.07, (x, y, z + 0.76), "planks", seg=20)
    p.cyl(r + 0.02, 0.03, (x, y, z + 0.715), "timber", seg=20)
    p.cyl(0.09, 0.72, (x, y, z + 0.36), "timber", seg=10)
    p.box((0.9, 0.1, 0.08), (x, y, z + 0.04), "timber")
    p.box((0.1, 0.9, 0.08), (x, y, z + 0.04), "timber")
    a0 = rnd.uniform(0, PI)
    for i in range(stools):
        a = a0 + 2 * PI * i / stools
        stool(p, (x + math.cos(a) * (r + 0.35), y + math.sin(a) * (r + 0.35), z))
    for i in range(rnd.randint(1, 3)):
        a = rnd.uniform(0, 2 * PI)
        mug(p, (x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, z + 0.795))
    if candle_on:
        p.cyl(0.08, 0.02, (x, y, z + 0.805), "pewter", seg=10)
        candle(p, (x, y, z + 0.815))


def bench(p: Part, loc, length=1.6, yaw=0.0):
    x, y, z = loc
    with p.at((x, y, z), (0, 0, yaw)):
        p.box((length, 0.36, 0.07), (0, 0, 0.45), "planks")
        for s in (-1, 1):
            p.box((0.07, 0.3, 0.42), (s * (length / 2 - 0.15), 0, 0.21), "timber")


def shelf_unit(p: Part, x0, x1, y, z0, levels, depth=0.4, mat="planks"):
    """Shelves along a wall facing -Y (fill them with goods yourself)."""
    length = x1 - x0
    cx = (x0 + x1) / 2
    top = levels[-1] + 0.05
    nv = max(2, int(length / 1.6) + 1)
    for i in range(nv):
        vx = x0 + 0.04 + i * (length - 0.08) / (nv - 1)
        p.box((0.06, depth, top - z0), (vx, y, (z0 + top) / 2), "timber")
    for zz in levels:
        p.box((length, depth, 0.05), (cx, y, zz), mat)


def chandelier(p: Part, loc, r=0.9, candles=8, energy=1.8, rng=9.0, drop=0.9):
    x, y, z = loc
    for i in range(16):
        a = 2 * PI * i / 16
        p.box((r * 2 * PI / 16 + 0.02, 0.06, 0.06), (x + math.cos(a) * r, y + math.sin(a) * r, z), "iron", rot=(0, 0, a + PI / 2))
    for i in range(3):
        a = 2 * PI * i / 3
        ex, ey = x + math.cos(a) * r, y + math.sin(a) * r
        length = math.hypot(r, drop)
        tilt = math.atan2(r, drop)
        with p.at(((x + ex) / 2, (y + ey) / 2, z + drop / 2), (0, 0, a)):
            p.box((0.02, 0.02, length), (0, 0, 0), "iron", rot=(0, -tilt, 0))
    p.cyl(0.02, 1.2, (x, y, z + drop + 0.6), "iron", seg=6)
    for i in range(candles):
        a = 2 * PI * (i + 0.5) / candles
        cx, cy = x + math.cos(a) * r, y + math.sin(a) * r
        p.cyl(0.06, 0.03, (cx, cy, z + 0.045), "iron", seg=8)
        candle(p, (cx, cy, z + 0.06), h=0.16)
    p.light((x, y, z - 0.2), (1.0, 0.66, 0.36), energy, rng, flicker=0.06)


def hanging_sign(p: Part, x, wall_y, z, emblem="crest"):
    """An iron bracket sticking out from an outside wall with a sign hanging from it, turned
    side-on to the wall so it reads from along the street."""
    p.box((0.07, 1.3, 0.07), (x, wall_y - 0.65, z), "iron")
    p.box((0.05, 0.5, 0.05), (x, wall_y - 0.25, z - 0.25), "iron", rot=(-0.8, 0, 0))
    for yy in (wall_y - 0.5, wall_y - 1.1):
        p.box((0.02, 0.02, 0.22), (x, yy, z - 0.11), "iron")
    with p.at((x, wall_y - 0.8, z - 0.22), (0, 0, PI / 2)):
        p.box((0.95, 0.06, 0.75), (0, 0, -0.38), "planks", bevel=0.01)
        p.box((1.03, 0.08, 0.06), (0, 0, -0.02), "timber")
        if emblem == "crest":
            for side in (-1, 1):
                with p.at((0, side * 0.035, -0.38), (0, 0, 0 if side < 0 else PI)):
                    crest_disc(p, r=0.25, loc=(0, 0, 0))
        elif emblem == "shield":
            for side in (-1, 1):
                with p.at((0, side * 0.05, -0.38), (PI / 2, 0, 0)):
                    p.cyl(0.27, 0.04, (0, 0, 0), "paint_blue", seg=18, smooth=False)
                    p.cyl(0.3, 0.03, (0, 0, -0.005), "iron", seg=18, smooth=False)
                    p.cyl(0.07, 0.06, (0, 0, side * -0.02), "gold", seg=10)
        elif emblem == "loaf":
            for side in (-1, 1):
                p.sphere(0.2, (0, side * 0.06, -0.38), "bread", scale=(1.4, 0.4, 0.75), seg=12, rings=6)


# ------------------------------------------------------------------ the tavern

def tavern(name="tavern"):
    """The Gilded Lion, on the market square: hearth, bar, tables and a chandelier."""
    rnd = random.Random(11)
    p = Part(name)
    p.meta.update({"title": "The Gilded Lion", "sub": "Tavern"})
    w, d, g, t = 12.0, 10.0, 4.4, 0.45
    door_w, door_h = 2.2, 2.9
    shell(p, w, d, g, t, front=[(0.0, door_w, 0.0, door_h), (-3.8, 1.3, 1.2, 2.6), (3.8, 1.3, 1.2, 2.6)],
          left=[(-3.2, 1.1, 1.3, 2.6)], right=[(-2.6, 1.1, 1.3, 2.6), (0.8, 1.1, 1.3, 2.6)])
    # exterior quoins and the door
    for i in range(int(g / 0.42)):
        z = 0.42 * i + 0.21
        ww = 0.55 if i % 2 == 0 else 0.38
        for s in (-1, 1):
            p.box((ww, 0.06, 0.36), (s * (w / 2 - ww / 2 + 0.03), -d / 2 - 0.03, z), "stone_white", bevel=0.02)
    door_frame(p, 0.0, -d / 2, door_w, door_h)
    hinge_y = -d / 2 + t - 0.06
    leaf_h = door_h - FLOOR - 0.03
    door(p, "door_tavern", (-door_w / 2 + 0.01, hinge_y, FLOOR + 0.01), 1, door_w / 2 - 0.02, leaf_h, pair="front")
    door(p, "door_tavern", (door_w / 2 - 0.01, hinge_y, FLOOR + 0.01), -1, door_w / 2 - 0.02, leaf_h, pair="front")
    with p.at((0, -d / 2 - 0.15, 3.78)):
        crest_disc(p, r=0.4, loc=(0, 0, 0))
    for s in (-1, 1):
        wall_lantern(p, (s * 1.9, -d / 2 - 0.35, 2.6))
    hanging_sign(p, -5.2, -d / 2, 3.95, "crest")
    # windows in the openings above
    for x in (-3.8, 3.8):
        window_pair(p, x, w, d, t, 1.9, 1.3, 1.4, "front")
    window_pair(p, -3.2, w, d, t, 1.95, 1.1, 1.3, "left", flowers=False)
    for y in (-2.6, 0.8):
        window_pair(p, y, w, d, t, 1.95, 1.1, 1.3, "right", flowers=False)
    ceiling_beams(p, w, d, g, t)
    upper_storey(p, w, d, g, 3.4, 0.6, 0.85, rnd, chimney=(-5.15, 0.6), upper_windows=(-4.4, -1.5, 1.5, 4.4))

    ix0, ix1 = -w / 2 + t + 0.04, w / 2 - t - 0.04
    iy0, iy1 = -d / 2 + t + 0.04, d / 2 - t - 0.04
    # hearth on the left wall
    hy = 0.6
    p.box((0.9, 2.8, 2.3), (ix0 + 0.45, hy, FLOOR + 1.15), "stone_grey", bevel=0.03)
    p.box((0.42, 1.5, 1.15), (ix0 + 0.9 - 0.2 + 0.012, hy, FLOOR + 0.6), "shadow")
    p.box((0.34, 3.1, 0.2), (ix0 + 0.98, hy, FLOOR + 2.3), "timber")
    p.box((0.7, 2.0, g - FLOOR - 2.3), (ix0 + 0.35, hy, (FLOOR + 2.3 + g) / 2), "stone_grey")
    p.box((1.3, 3.2, 0.06), (ix0 + 1.25, hy, FLOOR + 0.03), "stone_grey")
    for i, yy in enumerate((-0.3, 0.05, 0.4)):
        p.cyl(0.08, 1.0, (ix0 + 1.0, hy + yy * 0.6, FLOOR + 0.12 + 0.12 * (i % 2)), "bark", rot=(PI / 2, 0, 0.3 * (i - 1)), seg=8)
    for i in range(5):
        p.blob(0.16, (ix0 + 1.02, hy - 0.4 + i * 0.2, FLOOR + 0.42 + 0.06 * (i % 2)), "flame",
               scale=(0.6, 0.8, 1.7), lumps=0.35, subdiv=1, seed=i)
    p.light((ix0 + 1.4, hy, FLOOR + 0.8), (1.0, 0.52, 0.22), 2.2, 9.0, flicker=0.35)
    p.box((2.4, 3.0, 0.02), (ix0 + 2.4, hy, FLOOR + 0.01), "cloth_red")
    bench(p, (ix0 + 2.6, hy, FLOOR), 1.7, PI / 2)
    # bar along the back right, with shelves of bottles behind it
    bx0, bx1, by = 1.6, ix1, 2.4
    p.box((bx1 - bx0, 0.7, 1.08), ((bx0 + bx1) / 2, by, FLOOR + 0.54), "planks")
    p.box((bx1 - bx0 + 0.1, 0.86, 0.08), ((bx0 + bx1) / 2, by - 0.03, FLOOR + 1.12), "timber")
    for i in range(5):
        p.box((0.12, 0.06, 1.0), (bx0 + 0.2 + i * (bx1 - bx0 - 0.4) / 4, by - 0.37, FLOOR + 0.52), "timber")
    for i, xx in enumerate((2.3, 3.4, 4.5)):
        stool(p, (xx, by - 0.85, FLOOR))
    for xx in (2.0, 2.9, 3.7, 4.8):
        mug(p, (xx, by - 0.1 + rnd.uniform(-0.1, 0.1), FLOOR + 1.16))
    bottle(p, (4.2, by + 0.1, FLOOR + 1.16))
    shelf_unit(p, 1.8, ix1 - 0.05, iy1 - 0.2, FLOOR, [FLOOR + 1.35, FLOOR + 1.85, FLOOR + 2.35], depth=0.36)
    for zz in (FLOOR + 1.38, FLOOR + 1.88, FLOOR + 2.38):
        x = 2.0
        while x < ix1 - 0.2:
            if rnd.random() < 0.7:
                bottle(p, (x, iy1 - 0.2, zz), rnd.choice(["bottle", "bottle", "glass_lit"]), h=rnd.uniform(0.26, 0.34))
            else:
                mug(p, (x, iy1 - 0.2, zz))
            x += rnd.uniform(0.18, 0.3)
    lantern(p, (3.6, by, g - 0.75), hang=0.45, energy=1.2, rng=6.0)
    # barrels by the front corner and in the back corner
    for i in range(2):
        barrel_side(p, (ix0 + 0.5, iy0 + 0.55 + i * 0.95, FLOOR), yaw=PI / 2)
    barrel_up(p, (ix0 + 1.5, iy0 + 0.5, FLOOR))
    barrel_up(p, (1.0, iy1 - 0.45, FLOOR))
    crate_at(p, (0.15, iy1 - 0.45, FLOOR), 0.6, 0.2)
    # the Valorian banner on the back wall, facing the door
    banner(p, w=1.3, h=2.6, loc=(-1.6, iy1 - 0.05, g - 0.8), wave=0.02)
    # tables
    for (tx, ty) in ((-3.0, -2.6), (3.4, -2.6), (3.7, -0.2), (-2.6, 3.3)):
        round_table(p, (tx, ty, FLOOR), rnd)
    chandelier(p, (0.0, 0.3, g - 1.15), r=0.9, energy=1.3, rng=10.0, drop=0.85)
    # where the game walks and what counts as inside
    p.point("door_out", (0, -d / 2 - 2.6, 0))
    p.point("door_in", (0, -d / 2 + 1.6, FLOOR))
    p.point("fire", (-1.6, 0.0, FLOOR))
    p.point("fire_look", (ix0 + 0.9, hy, FLOOR))
    p.point("bar", (0.9, 1.0, FLOOR))
    p.point("bar_look", (3.6, iy1, FLOOR))
    p.indoor((-w / 2 + t, -d / 2 + t, -0.5), (w / 2 - t, d / 2 - t, g))
    return p


# ------------------------------------------------------------------ the blacksmith

def blacksmith(name="blacksmith"):
    """Ironhand Smithy, just inside the south gate: an open-fronted forge with anvil and racks."""
    rnd = random.Random(12)
    p = Part(name)
    p.meta.update({"title": "Ironhand Smithy", "sub": "Blacksmith"})
    w, d, g, t = 9.0, 9.0, 4.4, 0.5
    bay_x, bay_w, bay_h = -0.8, 4.4, 3.3
    shell(p, w, d, g, t, outer="stone_grey", lining=None, floor="dirt",
          front=[(bay_x, bay_w, 0.0, bay_h), (3.1, 1.0, 1.3, 2.4)],
          right=[(-2.6, 1.0, 1.4, 2.5)])
    # heavy timber lintel and posts round the open bay
    p.box((bay_w + 0.7, 0.4, 0.42), (bay_x, -d / 2 - 0.05, bay_h + 0.21), "timber")
    for s in (-1, 1):
        p.box((0.32, 0.36, bay_h), (bay_x + s * (bay_w / 2 + 0.16), -d / 2 - 0.05, bay_h / 2), "timber")
        p.box((0.3, 0.7, 0.12), (bay_x + s * (bay_w / 2 + 0.16), -d / 2 - 0.2, bay_h - 0.4), "timber", rot=(0.6, 0, 0))
    window_pair(p, 3.1, w, d, t, 1.85, 1.0, 1.1, "front", lined=False)
    window_pair(p, -2.6, w, d, t, 1.95, 1.0, 1.1, "right", flowers=False, lined=False)
    leaf_w = bay_w / 2 - 0.02
    for sx, direction in ((-1, 1), (1, -1)):
        door(p, "door_smithy", (bay_x + sx * (bay_w / 2 - 0.01), -d / 2 + t - 0.06, FLOOR + 0.01), direction,
             leaf_w, bay_h - FLOOR - 0.03, start_open=True, pair="bay")
    hanging_sign(p, 2.0, -d / 2, 4.05, "shield")
    # grindstone and a barrel outside
    with p.at((3.4, -d / 2 - 1.1, 0)):
        for s in (-1, 1):
            p.box((0.1, 0.1, 0.8), (s * 0.3, 0, 0.4), "timber")
        p.cyl(0.42, 0.14, (0, 0, 0.72), "stone_grey", rot=(0, PI / 2, 0), seg=20)
        p.cyl(0.03, 0.8, (0, 0, 0.72), "iron", rot=(0, PI / 2, 0), seg=6)
        p.box((0.5, 0.06, 0.06), (0.45, -0.25, 0.72), "timber", rot=(0, 0, 0.5))
    ceiling_beams(p, w, d, g, t, every=2.2)
    upper_storey(p, w, d, g, 2.9, 0.4, 1.05, rnd, chimney=(-2.6, 2.9), upper_windows=(-2.6, 2.6))

    ix0, ix1 = -w / 2 + t, w / 2 - t
    iy0, iy1 = -d / 2 + t, d / 2 - t
    # the forge in the back left corner, with a hood up to the chimney
    fx, fy = -2.6, 2.9
    p.box((2.4, 1.8, 0.95), (fx, fy, FLOOR + 0.475), "stone_grey", bevel=0.03)
    p.box((1.7, 1.2, 0.06), (fx, fy - 0.1, FLOOR + 0.96), "embers")
    for i in range(7):
        p.blob(0.12, (fx - 0.7 + i * 0.23, fy - 0.1 + rnd.uniform(-0.4, 0.4), FLOOR + 1.0), "shadow", lumps=0.4, subdiv=1, seed=i)
    for i in range(3):
        p.blob(0.14, (fx - 0.35 + i * 0.35, fy - 0.15, FLOOR + 1.12), "flame", scale=(0.8, 0.8, 1.5), lumps=0.3, subdiv=1, seed=10 + i)
    hood_z = FLOOR + 2.15
    p.cyl(1.25 * math.sqrt(2), g - hood_z, (fx, fy, (hood_z + g) / 2), "stone_grey", r2=0.45 * math.sqrt(2),
          seg=4, rot=(0, 0, PI / 4), smooth=False)
    p.box((2.6, 2.0, 0.12), (fx, fy, hood_z - 0.06), "iron")
    p.light((fx, fy - 0.6, FLOOR + 1.35), (1.0, 0.45, 0.15), 3.2, 8.5, flicker=0.4)
    # bellows beside the forge
    with p.at((fx - 0.85, fy - 1.25, FLOOR + 0.7), (0, 0, 0.2)):
        p.prism([(-0.25, 0.0), (0.25, 0.0), (0.0, 0.85)], -0.07, 0.07, "leather", rot=(-PI / 2, 0, 0))
        p.box((0.6, 0.06, 0.04), (0, 0, 0.1), "timber")
        p.box((0.6, 0.06, 0.04), (0, 0, -0.1), "timber")
        p.cyl(0.04, 0.6, (0, 0.6, 0), "iron", rot=(PI / 2, 0, 0), seg=6)
    for s in (-1, 1):
        p.box((0.08, 0.08, 0.7), (fx - 0.85 + s * 0.25, fy - 1.25, FLOOR + 0.35), "timber")
    # the anvil on its stump, with a hammer resting on it
    ax, ay = -1.0, 0.7
    p.cyl(0.34, 0.5, (ax, ay, FLOOR + 0.25), "bark", seg=14)
    p.box((0.32, 0.22, 0.2), (ax, ay, FLOOR + 0.6), "iron")
    p.box((0.75, 0.3, 0.22), (ax, ay, FLOOR + 0.81), "iron", bevel=0.02)
    p.cyl(0.13, 0.42, (ax + 0.58, ay, FLOOR + 0.84), "iron", r2=0.0, rot=(0, PI / 2, 0), seg=10)
    p.box((0.45, 0.04, 0.04), (ax - 0.05, ay + 0.06, FLOOR + 0.94), "timber", rot=(0, 0, 0.3))
    p.box((0.08, 0.14, 0.08), (ax + 0.16, ay + 0.13, FLOOR + 0.95), "iron", rot=(0, 0, 0.3))
    # quench trough along the left wall
    p.box((0.75, 1.6, 0.6), (ix0 + 0.4, 0.2, FLOOR + 0.3), "stone_grey", bevel=0.02)
    p.box((0.55, 1.4, 0.02), (ix0 + 0.4, 0.2, FLOOR + 0.55), "water")
    # workbench and tool board on the back wall
    with p.at((1.9, iy1 - 0.35, FLOOR)):
        p.box((3.2, 0.62, 0.09), (0, 0, 0.88), "planks")
        for sx in (-1, 1):
            for sy in (-1, 1):
                p.box((0.09, 0.09, 0.84), (sx * 1.5, sy * 0.25, 0.42), "timber")
        p.box((3.0, 0.06, 0.08), (0, 0.25, 0.25), "timber")
        for i in range(3):
            p.box((0.3, 0.04, 0.04), (-1.0 + i * 0.6, -0.05, 0.95), "timber", rot=(0, 0, rnd.uniform(-0.5, 0.5)))
            p.box((0.07, 0.12, 0.07), (-0.86 + i * 0.6, -0.05, 0.96), "iron")
        p.sphere(0.18, (1.1, 0.0, 0.93), "steel", scale=(1, 1, 0.8), seg=12, rings=6)
        p.box((2.8, 0.05, 1.0), (0, 0.29, 1.7), "planks")
        for i in range(7):
            x = -1.2 + i * 0.4
            p.box((0.03, 0.03, 0.12), (x, 0.24, 2.1), "iron")
            p.box((0.04, 0.03, 0.55), (x, 0.24, 1.8), "timber" if i % 2 else "iron")
            p.box((0.14, 0.05, 0.1), (x, 0.23, 1.55), "iron")
    # weapon rack and shields on the right wall
    with p.at((ix1, 0.6, FLOOR), (0, 0, PI / 2)):
        p.box((3.0, 0.08, 1.7), (0, 0.04, 1.55), "planks")
        for i in range(5):
            x = -1.15 + i * 0.58
            with p.at((x, 0.12, 0)):
                p.box((0.06, 0.03, 0.85), (0, 0, 1.45), "steel")
                p.box((0.28, 0.06, 0.05), (0, -0.01, 1.9), "gold")
                p.box((0.05, 0.05, 0.24), (0, -0.01, 2.04), "leather")
                p.sphere(0.04, (0, -0.01, 2.18), "gold", seg=8, rings=4)
        for i, x in enumerate((-1.0, 0.0, 1.0)):
            with p.at((x, 0.12, 2.85), (PI / 2, 0, 0)):
                p.cyl(0.36, 0.05, (0, 0, 0), "paint_blue", seg=20, smooth=False)
                p.cyl(0.39, 0.035, (0, 0, -0.012), "iron", seg=20, smooth=False)
                p.cyl(0.09, 0.08, (0, 0, -0.03), "gold", seg=12)
    # an axe and a barrel of swords by the bay
    barrel_up(p, (2.7, iy0 + 0.9, FLOOR))
    for i in range(3):
        a = 2 * PI * i / 3
        with p.at((2.7 + math.cos(a) * 0.12, iy0 + 0.9 + math.sin(a) * 0.12, FLOOR + 0.9), (math.sin(a) * 0.15, math.cos(a) * 0.15, 0)):
            p.box((0.05, 0.03, 0.5), (0, 0, 0.1), "steel")
            p.box((0.24, 0.05, 0.05), (0, 0, 0.36), "gold")
            p.box((0.05, 0.05, 0.22), (0, 0, 0.48), "leather")
    crate_at(p, (3.4, iy0 + 2.3, FLOOR), 0.7, 0.3)
    crate_at(p, (3.4, iy0 + 2.3, FLOOR + 0.7), 0.55, -0.2)
    p.blob(0.5, (-0.4, iy1 - 0.45, FLOOR), "shadow", scale=(1.2, 0.8, 0.5), lumps=0.3, subdiv=2, seed=4)
    lantern(p, (1.8, -0.4, g - 0.7), hang=0.4, energy=1.1, rng=6.5)
    p.point("door_out", (bay_x, -d / 2 - 2.8, 0))
    p.point("door_in", (bay_x, -d / 2 + 1.4, FLOOR))
    p.point("anvil", (0.5, -0.3, FLOOR))
    p.point("anvil_look", (fx, fy, FLOOR))
    p.indoor((-w / 2 + t, -d / 2 + t, -0.5), (w / 2 - t, d / 2 - t, g))
    return p


# ------------------------------------------------------------------ the general store

def general_store(name="general_store"):
    """Valoria Provisions, on the main street: a counter and shelves of goods."""
    rnd = random.Random(13)
    p = Part(name)
    p.meta.update({"title": "Valoria Provisions", "sub": "General Goods"})
    w, d, g, t = 8.0, 8.0, 4.0, 0.4
    door_x, door_w, door_h = 2.3, 1.6, 2.7
    shell(p, w, d, g, t, front=[(door_x, door_w, 0.0, door_h), (-1.5, 2.6, 0.9, 2.5)],
          left=[(-1.0, 1.0, 1.3, 2.4)])
    for i in range(int(g / 0.42)):
        z = 0.42 * i + 0.21
        ww = 0.55 if i % 2 == 0 else 0.38
        for s in (-1, 1):
            p.box((ww, 0.06, 0.36), (s * (w / 2 - ww / 2 + 0.03), -d / 2 - 0.03, z), "stone_white", bevel=0.02)
    door_frame(p, door_x, -d / 2, door_w, door_h, "timber")
    door(p, "door_store", (door_x - door_w / 2 + 0.01, -d / 2 + t - 0.06, FLOOR + 0.01), 1, door_w - 0.02, door_h - FLOOR - 0.03)
    window_pair(p, -1.5, w, d, t, 1.7, 2.6, 1.6, "front")
    window_pair(p, -1.0, w, d, t, 1.85, 1.0, 1.1, "left", flowers=False)
    # striped awning over the shop window
    with p.at((-1.5, -d / 2 - 0.6, 3.0)):
        for i in range(5):
            p.box((0.66, 1.3, 0.05), (-1.32 + i * 0.66, 0.0, -0.22), "cloth_blue" if i % 2 == 0 else "cloth_cream", rot=(-0.33, 0, 0))
        p.box((3.4, 0.06, 0.26), (0, -0.62, -0.5), "cloth_blue")
    hanging_sign(p, 3.55, -d / 2, 3.6, "loaf")
    crate_at(p, (-3.1, -d / 2 - 0.65, 0), 0.7, 0.3)
    sacks_at(p, (-1.9, -d / 2 - 0.85, 0))
    barrel_up(p, (3.55, -d / 2 - 0.7, 0))
    ceiling_beams(p, w, d, g, t)
    upper_storey(p, w, d, g, 3.0, 0.5, 1.25, rnd, chimney=(-2.4, 2.4))

    ix0, ix1 = -w / 2 + t + 0.04, w / 2 - t - 0.04
    iy0, iy1 = -d / 2 + t + 0.04, d / 2 - t - 0.04
    # counter, with scales and a candle
    cx0, cx1, cy = -3.0, 0.9, 1.1
    p.box((cx1 - cx0, 0.7, 1.0), ((cx0 + cx1) / 2, cy, FLOOR + 0.5), "planks")
    p.box((cx1 - cx0 + 0.1, 0.84, 0.08), ((cx0 + cx1) / 2, cy, FLOOR + 1.04), "timber")
    for i in range(4):
        p.box((0.1, 0.05, 0.95), (cx0 + 0.2 + i * (cx1 - cx0 - 0.4) / 3, cy - 0.36, FLOOR + 0.5), "timber")
    with p.at((-1.0, cy, FLOOR + 1.08)):
        p.cyl(0.03, 0.5, (0, 0, 0.25), "pewter", seg=8)
        p.box((0.6, 0.03, 0.03), (0, 0, 0.5), "pewter")
        for s in (-1, 1):
            p.cyl(0.12, 0.03, (s * 0.28, 0, 0.3), "pewter", seg=12)
            p.box((0.01, 0.01, 0.2), (s * 0.28, 0, 0.4), "iron")
    p.cyl(0.07, 0.02, (-2.5, cy, FLOOR + 1.09), "pewter", seg=10)
    candle(p, (-2.5, cy, FLOOR + 1.1))
    p.light((-2.5, cy - 0.3, FLOOR + 1.4), (1.0, 0.66, 0.35), 1.0, 4.5, flicker=0.2)
    for i in range(5):
        p.sphere(0.06, (0.1 + i * 0.13, cy + rnd.uniform(-0.1, 0.1), FLOOR + 1.14), "apple", seg=8, rings=5)
    p.sphere(0.12, (-0.4, cy + 0.1, FLOOR + 1.15), "bread", scale=(1.6, 0.8, 0.7), seg=10, rings=6)
    # shelves of goods along the back wall
    levels = [FLOOR + 0.55, FLOOR + 1.15, FLOOR + 1.75, FLOOR + 2.35]
    shelf_unit(p, ix0 + 0.05, ix1 - 0.05, iy1 - 0.22, FLOOR, levels, depth=0.42)
    for zz in levels:
        x = ix0 + 0.25
        while x < ix1 - 0.3:
            kind = rnd.random()
            z = zz + 0.025
            if kind < 0.22:
                p.cyl(0.18, 0.12, (x, iy1 - 0.22, z + 0.06), "cheese", seg=14)
                x += 0.42
            elif kind < 0.4:
                bottle(p, (x, iy1 - 0.22, z), rnd.choice(["bottle", "pewter"]), h=0.28)
                x += 0.2
            elif kind < 0.58:
                p.lathe([(0.0, 0.0), (0.1, 0.0), (0.12, 0.12), (0.08, 0.24), (0.09, 0.27), (0.0, 0.27)],
                        loc=(x, iy1 - 0.22, z), mat="iron", seg=12)
                x += 0.3
            elif kind < 0.74:
                p.box((0.34, 0.3, 0.14), (x, iy1 - 0.22, z + 0.07), rnd.choice(["cloth_blue", "cloth_cream", "cloth_red"]))
                p.box((0.34, 0.3, 0.1), (x, iy1 - 0.22, z + 0.19), rnd.choice(["cloth_blue", "cloth_cream", "cloth_red"]))
                x += 0.44
            elif kind < 0.88:
                p.sphere(0.11, (x, iy1 - 0.22, z + 0.08), "bread", scale=(1.6, 0.8, 0.7), seg=10, rings=6)
                x += 0.36
            else:
                p.cyl(0.14, 0.12, (x, iy1 - 0.22, z + 0.06), "rope", seg=12)
                x += 0.36
    # sacks and barrels along the side walls, a display table under the window
    sacks_at(p, (ix0 + 0.5, -1.3, FLOOR), yaw=PI / 2)
    for yy in (1.4, 2.25):
        barrel_up(p, (ix1 - 0.45, yy, FLOOR))
    crate_at(p, (ix1 - 0.45, 0.35, FLOOR), 0.75, 0.15)
    with p.at((-1.5, iy0 + 0.55, FLOOR)):
        p.box((2.2, 0.7, 0.07), (0, 0, 0.78), "planks")
        for sx in (-1, 1):
            p.box((0.08, 0.6, 0.76), (sx * 1.0, 0, 0.38), "timber")
        p.box((0.6, 0.45, 0.22), (-0.6, 0, 0.92), "planks")
        for i in range(10):
            p.sphere(0.065, (-0.6 + rnd.uniform(-0.22, 0.22), rnd.uniform(-0.15, 0.15), 1.06), "apple", seg=8, rings=5)
        p.cyl(0.2, 0.14, (0.3, 0, 0.88), "cheese", seg=14)
        p.cyl(0.17, 0.12, (0.32, 0.02, 1.01), "cheese", seg=14)
        p.lathe([(0.0, 0.0), (0.18, 0.0), (0.22, 0.14), (0.0, 0.14)], loc=(0.8, 0.05, 0.815), mat="hay", seg=12)
    p.box((2.4, 1.8, 0.02), (0.2, -1.2, FLOOR + 0.01), "cloth_blue")
    lantern(p, (0.0, -0.4, g - 0.7), hang=0.4, energy=1.5, rng=7.0)
    p.point("door_out", (door_x, -d / 2 - 2.4, 0))
    p.point("door_in", (door_x, -d / 2 + 1.3, FLOOR))
    p.point("counter", (0.2, -0.5, FLOOR))
    p.point("counter_look", (-1.2, iy1, FLOOR))
    p.indoor((-w / 2 + t, -d / 2 + t, -0.5), (w / 2 - t, d / 2 - t, g))
    return p

# ------------------------------------------------------------------ furniture (each its own model)
# Built at the origin, standing on z=0, the working side facing -Y. A Meshy model saved under
# the same name in assets/world/valoria/meshy/ replaces each one everywhere.

def anvil(name="anvil"):
    p = Part(name)
    p.cyl(0.34, 0.5, (0, 0, 0.25), "bark", seg=14)
    p.box((0.32, 0.22, 0.2), (0, 0, 0.6), "iron")
    p.box((0.75, 0.3, 0.22), (0, 0, 0.81), "iron", bevel=0.02)
    p.cyl(0.13, 0.42, (0.58, 0, 0.84), "iron", r2=0.0, rot=(0, PI / 2, 0), seg=10)
    p.box((0.45, 0.04, 0.04), (-0.05, 0.06, 0.94), "timber", rot=(0, 0, 0.3))
    p.box((0.08, 0.14, 0.08), (0.16, 0.13, 0.95), "iron", rot=(0, 0, 0.3))
    return p


def forge(name="forge"):
    """The stone hearth with its bed of coals (the hood above it belongs to the room)."""
    p = Part(name)
    rnd = random.Random(21)
    p.box((2.2, 1.6, 0.95), (0, 0, 0.475), "stone_grey", bevel=0.03)
    p.box((1.6, 1.1, 0.06), (0, -0.05, 0.96), "embers")
    for i in range(7):
        p.blob(0.12, (-0.65 + i * 0.22, -0.05 + rnd.uniform(-0.35, 0.35), 1.0), "shadow", lumps=0.4, subdiv=1, seed=i)
    for i in range(3):
        p.blob(0.14, (-0.32 + i * 0.32, -0.1, 1.12), "flame", scale=(0.8, 0.8, 1.5), lumps=0.3, subdiv=1, seed=10 + i)
    return p


# Ceiling beams are built from beam sections the shape of the Meshy one (1.9 m long, 0.38 wide,
# 0.37 tall), set end to end and stretched a little so they fill each span exactly.
BEAM_H = 0.28
BEAM_W = BEAM_H * 0.382 / 0.37
BEAM_LEN = BEAM_H * 1.903 / 0.37
CORBEL_H = 0.55
CORBEL_DEEP = CORBEL_H * 1.604 / 1.903  # how far the Meshy support sticks out from the wall
BAY_DOOR_H = 2.88  # the smithy's bay doors clear the header beam


def beam_run(p, a, b, z_top, flip=0):
    """A ceiling beam from a to b (x, y), its top at z_top."""
    (ax, ay), (bx, by) = a, b
    length = math.hypot(bx - ax, by - ay)
    n = max(1, round(length / BEAM_LEN))
    ang = math.atan2(by - ay, bx - ax)
    for k in range(n):
        t = (k + 0.5) / n
        p.prop("beam", (ax + (bx - ax) * t, ay + (by - ay) * t, z_top - BEAM_H),
               yaw=ang + (PI if (k + flip) % 2 else 0.0), fit=(length / n, BEAM_H, BEAM_W), solid=False)


def corbel(p, wall_pt, into_room, z_top):
    """A carved support on the wall at wall_pt (x, y), sticking out along into_room, its top at z_top."""
    (x, y), (dx, dy) = wall_pt, into_room
    p.prop("corbel", (x + dx * CORBEL_DEEP / 2, y + dy * CORBEL_DEEP / 2, z_top - CORBEL_H),
           yaw=math.atan2(-dy, -dx), height=CORBEL_H, solid=False)


def beam(name="beam"):
    """One beam section (the stand-in for the Meshy beam): hewn oak with an iron band near each end."""
    p = Part(name)
    p.box((1.903, 0.382, 0.37), (0, 0, 0.185), "beam", bevel=0.03, grain="x")
    for s in (-1, 1):
        p.box((0.07, 0.40, 0.385), (s * 0.72, 0, 0.185), "iron")
    return p


def corbel_piece(name="corbel"):
    """A wall support for a beam end (the stand-in for the Meshy one): its back on +X, reaching to -X."""
    p = Part(name)
    p.box((0.42, 0.78, 1.9), (0.59, 0, 0.95), "timber")
    p.box((1.6, 0.78, 0.34), (0, 0, 1.73), "timber")
    p.box((0.26, 0.7, 1.35), (0.05, 0, 1.05), "timber", rot=(0, -0.72, 0))
    return p


def forge_hood(name="forge_hood"):
    """The stone hood that hangs over the forge and narrows up into the chimney, on an iron rim."""
    p = Part(name)
    p.box((2.0, 2.3, 0.12), (0, 0, 0.06), "iron")
    p.cyl(1.3 * math.sqrt(2), 1.25, (0, 0, 0.12 + 0.625), "stone_grey", r2=0.42 * math.sqrt(2),
          seg=4, rot=(0, 0, PI / 4), smooth=False)
    return p


def bellows(name="bellows"):
    p = Part(name)
    with p.at((0, 0, 0.7)):
        p.prism([(-0.25, 0.0), (0.25, 0.0), (0.0, 0.85)], -0.07, 0.07, "leather", rot=(-PI / 2, 0, 0))
        p.box((0.6, 0.06, 0.04), (0, 0, 0.1), "timber")
        p.box((0.6, 0.06, 0.04), (0, 0, -0.1), "timber")
        p.cyl(0.04, 0.6, (0, 0.6, 0), "iron", rot=(PI / 2, 0, 0), seg=6)
    for s in (-1, 1):
        p.box((0.08, 0.08, 0.7), (s * 0.25, 0, 0.35), "timber")
    return p


def workbench(name="workbench"):
    p = Part(name)
    rnd = random.Random(22)
    p.box((3.2, 0.62, 0.09), (0, 0, 0.88), "planks")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.09, 0.09, 0.84), (sx * 1.5, sy * 0.25, 0.42), "timber")
    p.box((3.0, 0.06, 0.08), (0, 0.25, 0.25), "timber")
    for i in range(3):
        p.box((0.3, 0.04, 0.04), (-1.0 + i * 0.6, -0.05, 0.95), "timber", rot=(0, 0, rnd.uniform(-0.5, 0.5)))
        p.box((0.07, 0.12, 0.07), (-0.86 + i * 0.6, -0.05, 0.96), "iron")
    p.sphere(0.18, (1.1, 0.0, 0.93), "steel", scale=(1, 1, 0.8), seg=12, rings=6)
    p.box((2.8, 0.05, 1.0), (0, 0.29, 1.7), "planks")  # tool board behind it
    for i in range(7):
        x = -1.2 + i * 0.4
        p.box((0.03, 0.03, 0.12), (x, 0.24, 2.1), "iron")
        p.box((0.04, 0.03, 0.55), (x, 0.24, 1.8), "timber" if i % 2 else "iron")
        p.box((0.14, 0.05, 0.1), (x, 0.23, 1.55), "iron")
    return p


def weapon_rack(name="weapon_rack"):
    p = Part(name)
    p.box((3.0, 0.08, 1.7), (0, 0.04, 1.4), "planks")
    for i in range(5):
        with p.at((-1.15 + i * 0.58, -0.06, 0)):
            p.box((0.06, 0.03, 0.85), (0, 0, 1.3), "steel")
            p.box((0.28, 0.06, 0.05), (0, -0.01, 1.75), "gold")
            p.box((0.05, 0.05, 0.24), (0, -0.01, 1.89), "leather")
            p.sphere(0.04, (0, -0.01, 2.03), "gold", seg=8, rings=4)
    for x in (-1.0, 0.0, 1.0):
        with p.at((x, -0.06, 0.55), (PI / 2, 0, 0)):
            p.cyl(0.3, 0.05, (0, 0, 0), "paint_blue", seg=20, smooth=False)
            p.cyl(0.33, 0.035, (0, 0, -0.012), "iron", seg=20, smooth=False)
            p.cyl(0.08, 0.08, (0, 0, -0.03), "gold", seg=12)
    return p


def quench_trough(name="quench_trough"):
    p = Part(name)
    p.box((1.6, 0.75, 0.6), (0, 0, 0.3), "stone_grey", bevel=0.02)
    p.box((1.4, 0.55, 0.02), (0, 0, 0.55), "water")
    return p


# ------------------------------------------------------------------ the inside of a Meshy shell

def blacksmith_inside(name="blacksmith_inside"):
    """The room fitted inside Will's Meshy smithy (Blue Shingle Smithy), after
    tools/blender/cut_shell.py opened its bay and window. Sizes come from measuring that model:
    ground floor 9.4 x 6.9 m inside thin walls, a 4.1 m bay between posts at x -4.0..0.08 under
    a 3.24 m beam, a window at x 1.9..3.5 on the right of the front, the chimney on the right.
    The furniture is laid out for Will's Meshy pieces (sizes in the comments)."""
    p = Part(name)
    p.meta.update({"title": "Ironhand Smithy", "sub": "Blacksmith", "shell": True})
    x0, x1, yf, yb, g, t = -4.55, 4.55, -2.72, 3.95, 3.3, 0.12
    w, d = x1 - x0, yb - yf
    cx, cy = (x0 + x1) / 2, (yf + yb) / 2
    xi0, xi1, yi0, yi1 = x0 + t, x1 - t, yf + t, yb - t  # inner faces of the walls
    bay_l, bay_r = -4.0, 0.08
    bay_cx, bay_w = (bay_l + bay_r) / 2, bay_r - bay_l
    win_x, win_w, win_b, win_t = 2.7, 1.5, 1.25, 2.55
    # cobbled floor, stone walls lining the shell, plank ceiling on beams
    p.box((w, d, FLOOR), (cx, cy, FLOOR / 2), "cobblestone")
    with p.at((cx, yf + t / 2, 0)):
        wall_run(p, w, g, t, "stone_in", [(bay_cx - cx, bay_w, 0.0, g), (win_x - cx, win_w, win_b, win_t)])
    with p.at((cx, yb - t / 2, 0)):
        wall_run(p, w, g, t, "stone_in")
    for side, x in ((-1, x0), (1, x1)):
        with p.at((x - side * t / 2, cy, 0), (0, 0, PI / 2)):
            wall_run(p, d - 2 * t, g, t, "stone_in")
    # ceiling boards run across the beams, one board length from beam to beam, so their nailed
    # ends meet over a beam; the beams are hewn oak with the grain along them
    beam0, gap = x0 + 0.6, (w - 1.2) / 4
    p.box((w, d, 0.14), (cx, cy, g + 0.07), "ceiling", grain="x", uv_offset=(cx - beam0, 0.0),
          uv_scale=(2.0 / gap, 1.4))
    # a header beam across the top of the bay, then the beams front to back resting on it or on
    # the walls, with a carved support under each end that meets a wall
    beam_run(p, (xi0, yi0 + BEAM_W / 2), (bay_r + 0.5, yi0 + BEAM_W / 2), g, flip=1)
    for i in range(5):
        bx = beam0 + i * gap
        on_header = bx < bay_r + 0.5
        beam_run(p, (bx, yi0 + (BEAM_W if on_header else 0.0)), (bx, yi1), g, flip=i)
        corbel(p, (bx, yi1), (0, -1), g - BEAM_H)
        if not on_header and not win_x - win_w / 2 - 0.2 < bx < win_x + win_w / 2 + 0.2:  # not over the window
            corbel(p, (bx, yi0), (0, 1), g - BEAM_H)
    corbel(p, (xi0, yi0 + BEAM_W / 2), (1, 0), g - BEAM_H)
    # a cobbled ramp out to the street, so the street's cobbles run straight in
    door_sill(p, bay_cx, bay_w, yf, t + 0.05, mat="cobblestone", run=1.55)
    # the window: frame inside, clear leaded glass in the shell's opening
    with p.at((win_x, yi0 + 0.005, (win_b + win_t) / 2)):
        inner_window(p, win_w - 0.2, win_t - win_b - 0.2, pane=False)
    with p.at((win_x, yf + 0.05, (win_b + win_t) / 2)):
        leaded_pane(p, win_w - 0.2, win_t - win_b - 0.2)
    # barn doors across the bay, open by day: the left leaf folds back beside the left wall,
    # the right one swings right round to lie flat against the front wall, out of the way
    leaf = bay_w / 2 - 0.02
    hy = yi0 + 0.06
    door(p, "door_smithy_bay", (bay_l + 0.01, hy, FLOOR + 0.01), 1, leaf, BAY_DOOR_H, start_open=True, pair="bay")
    door(p, "door_smithy_bay", (bay_r - 0.01, hy, FLOOR + 0.01), -1, leaf, BAY_DOOR_H, start_open=True, pair="bay",
         angle=PI * 0.97)
    # the forge (2.12 x 1.82 m) against the right wall under the chimney, its crest toward the
    # room, with the hood above it from just over head height up to the ceiling, and the forge's glow
    fx, fy = xi1 - 0.96, -0.15
    p.prop("forge", (fx, fy, FLOOR), yaw=-PI / 2)
    hood_z = FLOOR + 1.75
    p.prop("forge_hood", (fx - 0.19, fy, hood_z), yaw=-PI / 2, height=g - hood_z, solid=False)
    p.light((fx - 0.4, fy, FLOOR + 1.6), (1.0, 0.52, 0.24), 2.8, 9.0, flicker=0.4)
    # bellows (2.08 m long) behind the forge, nozzle into its side
    p.prop("bellows", (fx + 0.1, fy + 1.06 + 1.08, FLOOR), yaw=-PI / 2)
    # quench trough (1.32 m) on the forge's other side, along the right wall
    p.prop("quench_trough", (xi1 - 0.36, fy - 1.06 - 0.78, FLOOR), yaw=-PI / 2)
    # the anvil out in the room, between the bay and the forge
    p.prop("anvil", (1.35, 0.45, FLOOR), yaw=-0.55)
    # workbench (3.43 x 1.29 m) on the back wall, tools toward the room
    p.prop("workbench", (-1.15, yi1 - 0.7, FLOOR))
    # weapon rack (2.4 m) on the left wall, shields toward the room
    p.prop("weapon_rack", (xi0 + 0.42, 1.55, FLOOR), yaw=PI / 2)
    # a barrel of finished swords by the door, the stock in the corners
    bx, by = 0.95, yi0 + 0.55
    p.prop("barrel", (bx, by, FLOOR), height=0.9)
    rnd = random.Random(23)
    for i in range(4):
        a = 2 * PI * i / 4 + 0.4
        with p.at((bx + math.cos(a) * 0.13, by + math.sin(a) * 0.13, FLOOR + 0.92), (math.sin(a) * 0.16, -math.cos(a) * 0.16, rnd.uniform(0, PI))):
            p.box((0.06, 0.02, 0.62), (0, 0, 0.18), "steel")
            p.box((0.26, 0.05, 0.05), (0, 0, 0.5), "gold")
            p.box((0.05, 0.05, 0.22), (0, 0, 0.63), "leather")
            p.sphere(0.04, (0, 0, 0.76), "gold", seg=8, rings=4)
    p.prop("barrel", (xi0 + 0.45, yi1 - 0.45, FLOOR), height=0.9)
    p.prop("crate", (1.25, yi1 - 0.45, FLOOR), yaw=0.3, height=0.7)
    p.prop("crate", (1.25, yi1 - 0.45, FLOOR + 0.7), yaw=-0.2, height=0.55)
    # a heap of coal beside the forge's front corner
    for i in range(9):
        p.blob(0.16 + 0.04 * (i % 3), (fx - 0.6 + rnd.uniform(-0.35, 0.35), fy - 1.35 + rnd.uniform(-0.2, 0.2), FLOOR + 0.05),
               "shadow", scale=(1, 1, 0.55), lumps=0.4, subdiv=1, seed=40 + i)
    lantern(p, (-1.9, 0.6, g - 0.55), hang=0.3, energy=1.3, rng=7.5)
    lantern(p, (-1.1, yi1 - 1.6, g - 0.55), hang=0.3, energy=0.9, rng=5.5)
    # where the game walks and what counts as inside
    p.point("door_out", (bay_cx, yf - 3.0, 0))
    p.point("door_in", (bay_cx, yf + 1.4, FLOOR))
    p.point("anvil", (0.15, -0.75, FLOOR))
    p.point("anvil_look", (fx, fy, FLOOR))
    p.point("rack_look", (xi0, 1.55, FLOOR))
    p.point("bench_look", (-1.15, yi1, FLOOR))
    p.indoor((x0, yf, -0.5), (x1, yb, g))
    return p


# ------------------------------------------------------------------ the tavern (Meshy shell)

def window_tunnel(p: Part, w, h, depth, mat="stone_in"):
    """Lining between a room's window opening and the shell's glass further out: a short stone
    tunnel centred on the frame, running from y=0 out to y=-depth, so the gap behind the shell's
    wall never shows through the glass."""
    p.box((w + 0.12, depth, 0.06), (0, -depth / 2, h / 2 + 0.03), mat)
    p.box((w + 0.12, depth, 0.06), (0, -depth / 2, -h / 2 - 0.03), mat)
    for s in (-1, 1):
        p.box((0.06, depth, h), (s * (w / 2 + 0.03), -depth / 2, 0), mat)


def tavern_inside(name="tavern_inside"):
    """The taproom fitted inside Will's Meshy tavern (The Golden Lion Inn), after
    tools/blender/cut_shell.py opened its doorway and six ground-floor windows. Sizes come from
    measuring that model: walls at x +-4.55 and from y -3.95 (front) to 5.65 (back), the doorway
    a 0.45 m deep stone arch 2.36 m wide, windows flat on the walls, the chimney back left.
    Furniture is laid out for Will's Meshy pieces; until they arrive, simple stand-ins."""
    p = Part(name)
    p.meta.update({"title": "The Gilded Lion", "sub": "Tavern", "shell": True})
    x0, x1, yf, yb, g, t = -4.42, 4.42, -3.48, 5.58, 3.0, 0.12
    w, d = x1 - x0, yb - yf
    cx, cy = (x0 + x1) / 2, (yf + yb) / 2
    xi0, xi1, yi0, yi1 = x0 + t, x1 - t, yf + t, yb - t
    door_w, door_h = 2.36, 2.5
    front_glass, side_glass = -3.95, 4.56  # where the shell's window glass sits
    front_wins = [(-3.035, 1.16), (3.055, 1.13)]            # (x centre, width), sill 1.22, head 2.36
    left_wins, right_wins = [(-1.26, 1.1), (2.72, 1.1)], [(-1.27, 1.13), (2.70, 1.17)]  # (y centre, width)
    wb, wt = 1.22, 2.33
    # plank floor, stone walls lining the shell
    p.box((w, d, FLOOR), (cx, cy, FLOOR / 2), "planks")
    with p.at((cx, yf + t / 2, 0)):
        wall_run(p, w, g, t, "stone_in", [(0.0, door_w, 0.0, door_h)] + [(x, ww + 0.04, wb, wt) for x, ww in front_wins])
    with p.at((cx, yb - t / 2, 0)):
        wall_run(p, w, g, t, "stone_in")
    for side, x, wins in ((-1, x0, left_wins), (1, x1, right_wins)):
        with p.at((x - side * t / 2, cy, 0), (0, 0, PI / 2)):
            wall_run(p, d - 2 * t, g, t, "stone_in", [(y - cy, ww + 0.04, wb, wt) for y, ww in wins])
    # windows: a frame inside, a stone lining out to the shell, clear leaded glass where its glass was
    for x, ww in front_wins:
        with p.at((x, yi0 + 0.005, (wb + wt) / 2)):
            inner_window(p, ww - 0.16, wt - wb - 0.16, pane=False)
        with p.at((x, yf, (wb + wt) / 2)):
            window_tunnel(p, ww, wt - wb, yf - front_glass + 0.02)
        with p.at((x, front_glass + 0.03, (wb + wt) / 2)):
            leaded_pane(p, ww, wt - wb)
    for side, wins in ((-1, left_wins), (1, right_wins)):
        xi, xo = (xi0, x0) if side < 0 else (xi1, x1)
        for y, ww in wins:
            with p.at((xi - side * 0.005, y, (wb + wt) / 2), (0, 0, -side * PI / 2)):
                inner_window(p, ww - 0.16, wt - wb - 0.16, pane=False)
            with p.at((xo, y, (wb + wt) / 2), (0, 0, side * PI / 2)):
                window_tunnel(p, ww, wt - wb, side_glass - abs(xo) + 0.02)
            with p.at((side * (side_glass - 0.03), y, (wb + wt) / 2), (0, 0, PI / 2)):
                leaded_pane(p, ww, wt - wb)
    # ceiling boards across the beams, beams front to back with carved supports at the walls
    beam0, gap = x0 + 0.6, (w - 1.2) / 4
    p.box((w, d, 0.14), (cx, cy, g + 0.07), "ceiling", grain="x", uv_offset=(cx - beam0, 0.0),
          uv_scale=(2.0 / gap, 1.4))
    for i in range(5):
        bx = beam0 + i * gap
        beam_run(p, (bx, yi0), (bx, yi1), g, flip=i)
        corbel(p, (bx, yi1), (0, -1), g - BEAM_H)
        clear_door = abs(bx) > door_w / 2 + 0.25
        clear_win = all(abs(bx - x) > ww / 2 + 0.2 for x, ww in front_wins)
        if clear_door and clear_win:
            corbel(p, (bx, yi0), (0, 1), g - BEAM_H)
    # the doorway: a step up from the square, and double doors that open inward with F
    door_sill(p, 0.0, door_w, yf, t + 0.04, mat="cobblestone", run=0.8)
    leaf, hy = door_w / 2 - 0.02, yi0 + 0.06
    door(p, "door_tavern_in", (-door_w / 2 + 0.01, hy, FLOOR + 0.01), 1, leaf, door_h - FLOOR - 0.03, pair="front")
    door(p, "door_tavern_in", (door_w / 2 - 0.01, hy, FLOOR + 0.01), -1, leaf, door_h - FLOOR - 0.03, pair="front")
    # the hearth on the back wall under the chimney, with its fire and glow
    fx = -1.7
    p.prop("fireplace", (fx, yi1 - 0.5, FLOOR), height=2.0)
    rnd = random.Random(31)
    for i in range(5):
        p.blob(0.13, (fx - 0.36 + i * 0.18, yi1 - 0.42 + rnd.uniform(-0.05, 0.05), FLOOR + 0.3 + 0.05 * (i % 2)), "flame",
               scale=(0.6, 0.7, 1.6), lumps=0.35, subdiv=1, seed=50 + i)
    p.light((fx, yi1 - 1.2, FLOOR + 0.9), (1.0, 0.52, 0.22), 2.6, 9.0, flicker=0.35)
    p.prop("barrel", (xi0 + 0.45, yi1 - 0.45, FLOOR), height=0.9)
    p.prop("barrel", (xi0 + 0.45, yi1 - 1.35, FLOOR), yaw=0.6, height=0.9)
    # the bar along the back right: counter, shelves of bottles behind it, kegs in the corner, stools
    bar_x, bar_y = 2.1, yi1 - 1.7
    p.prop("bar_counter", (bar_x, bar_y, FLOOR), fit=(3.9, 1.05, 0.9))  # Will's is 4.5 m: a touch shorter, so the bartender can get behind it
    p.prop("bar_shelf", (bar_x - 0.25, yi1 - 0.32, FLOOR), height=2.05)
    # Will's rack of three kegs on the right wall between the windows, low enough to sit under the sills
    p.prop("keg_rack", (xi1 - 0.55, 0.71, FLOOR), yaw=-PI / 2, height=1.15)
    for xx in (1.35, 2.2, 3.05):
        p.prop("bar_stool", (xx, bar_y - 0.85, FLOOR), yaw=rnd.uniform(-0.4, 0.4), height=0.78)
    lantern(p, (bar_x, bar_y, g - 0.45), hang=0.3, energy=1.0, rng=5.5)
    # a long table with benches by the left wall, round tables with chairs, food on the tables
    lt_x, lt_y = -2.85, -1.45
    p.prop("long_table", (lt_x, lt_y, FLOOR), yaw=PI / 2, height=0.8)
    for s in (-1, 1):
        p.prop("tavern_bench", (lt_x + s * 0.78, lt_y, FLOOR), yaw=PI / 2, height=0.48)
    p.prop("food_platter", (lt_x, lt_y + 0.3, FLOOR + 0.8), yaw=0.3, height=0.3)
    for i, (tx, ty) in enumerate(((-2.75, 1.75), (1.7, 0.45), (2.6, -2.15))):
        p.prop("round_table", (tx, ty, FLOOR), yaw=rnd.uniform(0, PI), height=0.8)
        a0 = rnd.uniform(0, PI / 2)
        for k in range(3 if i == 2 else 4):
            a = a0 + 2 * PI * k / (3 if i == 2 else 4)
            p.prop("tavern_chair", (tx + math.cos(a) * 0.95, ty + math.sin(a) * 0.95, FLOOR),
                   yaw=a - PI / 2 + rnd.uniform(-0.25, 0.25), height=1.0)
        if i == 1:
            p.prop("food_platter", (tx, ty, FLOOR + 0.8), yaw=1.2, height=0.3)
        else:
            mug(p, (tx + 0.2, ty - 0.1, FLOOR + 0.8))
    # chandeliers between the beams, over the long table and the middle of the room
    for (hx, hy2) in ((-2.87, -1.45), (0.95, 0.6)):
        p.prop("chandelier", (hx, hy2, g - 0.9), height=0.9, solid=False)
        p.light((hx, hy2, g - 0.95), (1.0, 0.66, 0.36), 1.4, 8.5, flicker=0.06)
    # the quest board out on the square by the door, where everyone passing sees it, and a
    # boar's head trophy between the left windows
    p.prop("notice_board", (3.6, yf - 2.6, 0.0), yaw=-0.35, height=2.2)
    p.prop("boar_head", (xi0 + 0.27, 0.73, FLOOR + 1.75), yaw=PI / 2, height=0.8, solid=False)
    p.prop("crate", (xi1 - 0.45, yi0 + 0.45, FLOOR), yaw=0.2, height=0.7)
    # where the game walks and what counts as inside
    p.point("door_out", (0.0, yf - 3.2, 0))
    p.point("door_in", (0.0, yi0 + 1.4, FLOOR))
    p.point("fire", (-1.0, yi1 - 2.25, FLOOR))
    p.point("fire_look", (fx, yi1, FLOOR))
    p.point("bar", (0.25, bar_y - 1.05, FLOOR))
    p.point("bar_look", (bar_x, yi1, FLOOR))
    # inside starts behind the door leaves, so standing at the shut door still counts as outside
    p.indoor((xi0, yi0 + 0.3, -0.5), (xi1, yi1, g))
    return p


def general_store_inside(name="general_store_inside"):
    """Valoria Provisions' shop floor, fitted inside Will's Meshy store (the Blue Roof Bakery,
    scaled 1.2x) after tools/blender/cut_shell.py opened its doorway, shop window and side window.
    Sizes come from measuring that model: walls at x -3.66 / 3.6, front 2.64 and back -2.76 (game z),
    an arched doorway 1.28 m wide right of centre, a wide shop window on the left of the front and
    one window in the left wall. The counter is laid out so the shopkeeper's spot behind it is at
    (-1.0, 2.15), where the gameplay branch stands Willa Pratt."""
    p = Part(name)
    p.meta.update({"title": "Valoria Provisions", "sub": "General Goods", "shell": True})
    x0, x1, yf, yb, g, t = -3.53, 3.47, -2.51, 2.63, 3.5, 0.12
    w, d = x1 - x0, yb - yf
    cx, cy = (x0 + x1) / 2, (yf + yb) / 2
    xi0, xi1, yi0, yi1 = x0 + t, x1 - t, yf + t, yb - t
    door_x, door_w, door_h = 1.82, 1.28, 2.62
    shop_x, shop_w, shop_b, shop_t = -1.35, 3.1, 1.3, 2.68
    side_y, side_w, side_b, side_t = 0.065, 1.2, 1.88, 2.86
    front_glass, side_glass = -2.64, 3.54
    # plank floor, stone walls lining the shell
    p.box((w, d, FLOOR), (cx, cy, FLOOR / 2), "planks")
    with p.at((cx, yf + t / 2, 0)):
        wall_run(p, w, g, t, "stone_in", [(door_x - cx, door_w, 0.0, door_h), (shop_x - cx, shop_w + 0.04, shop_b, shop_t)])
    with p.at((cx, yb - t / 2, 0)):
        wall_run(p, w, g, t, "stone_in")
    for side, x in ((-1, x0), (1, x1)):
        with p.at((x - side * t / 2, cy, 0), (0, 0, PI / 2)):
            wall_run(p, d - 2 * t, g, t, "stone_in", [(side_y - cy, side_w + 0.04, side_b, side_t)] if side < 0 else [])
    # the shop window on the street and the window in the left wall: frames, stone reveals, clear glass
    with p.at((shop_x, yi0 + 0.005, (shop_b + shop_t) / 2)):
        inner_window(p, shop_w - 0.16, shop_t - shop_b - 0.16, pane=False)
    with p.at((shop_x, yf, (shop_b + shop_t) / 2)):
        window_tunnel(p, shop_w, shop_t - shop_b, yf - front_glass + 0.02)
    with p.at((shop_x, front_glass + 0.03, (shop_b + shop_t) / 2)):
        leaded_pane(p, shop_w, shop_t - shop_b)
    with p.at((xi0 + 0.005, side_y, (side_b + side_t) / 2), (0, 0, PI / 2)):
        inner_window(p, side_w - 0.16, side_t - side_b - 0.16, pane=False)
    with p.at((x0, side_y, (side_b + side_t) / 2), (0, 0, -PI / 2)):
        window_tunnel(p, side_w, side_t - side_b, side_glass - abs(x0) + 0.02)
    with p.at((-(side_glass - 0.03), side_y, (side_b + side_t) / 2), (0, 0, PI / 2)):
        leaded_pane(p, side_w, side_t - side_b)
    # board ceiling, beams front to back with carved supports where they meet a wall
    beam0, gap = x0 + 0.6, (w - 1.2) / 4
    p.box((w, d, 0.14), (cx, cy, g + 0.07), "ceiling", grain="x", uv_offset=(cx - beam0, 0.0),
          uv_scale=(2.0 / gap, 1.4))
    for i in range(5):
        bx = beam0 + i * gap
        beam_run(p, (bx, yi0), (bx, yi1), g, flip=i)
        corbel(p, (bx, yi1), (0, -1), g - BEAM_H)
        if abs(bx - door_x) > door_w / 2 + 0.25 and abs(bx - shop_x) > shop_w / 2 + 0.2:
            corbel(p, (bx, yi0), (0, 1), g - BEAM_H)
    # the doorway: a step up from the street and the door, which opens inward with F
    door_sill(p, door_x, door_w, yf, t + 0.04, mat="cobblestone", run=0.8)
    door(p, "door_store", (door_x + door_w / 2 - 0.01, yi0 + 0.06, FLOOR + 0.01), -1, door_w - 0.02, door_h - FLOOR - 0.03)
    # the counter across the back left with the scale on it, shelves of goods behind on the back wall
    p.prop("shop_counter", (-1.1, 1.35, FLOOR), fit=(2.4, 1.05, 0.7))
    p.prop("merchant_scale", (-1.75, 1.3, FLOOR + 1.05), height=0.5, solid=False)
    p.prop("goods_shelf", (-2.7, yi1 - 0.24, FLOOR), height=2.2)
    p.prop("goods_shelf", (0.6, yi1 - 0.24, FLOOR), height=2.2)
    # the right wall: potions and travel bags; sacks and a crate in the back corner
    p.prop("potion_cabinet", (xi1 - 0.25, 1.05, FLOOR), yaw=-PI / 2, height=1.8)
    p.prop("bag_rack", (xi1 - 0.3, -0.55, FLOOR), yaw=-PI / 2, height=1.6)
    p.prop("sacks", (xi1 - 0.45, yi1 - 0.4, FLOOR), yaw=0.4, height=0.75)
    p.prop("crate", (1.75, yi1 - 0.35, FLOOR), yaw=0.15, height=0.7)
    # bread under the shop window where the street can see it, apples by the door
    p.prop("bread_table", (shop_x, yi0 + 0.75, FLOOR), height=0.9)
    p.prop("apple_barrel", (0.65, yi0 + 0.42, FLOOR), height=1.0)
    # herbs hanging from the beams, a lantern over the counter and one by the door
    for hx, hy2 in ((beam0 + gap, 0.2), (beam0 + 3 * gap, 0.55)):
        p.prop("herb_rack", (hx, hy2, g - BEAM_H - 0.8), height=0.8, solid=False)
    lantern(p, (-1.1, 0.85, g - 0.45), hang=0.3, energy=1.1, rng=5.5)
    lantern(p, (2.2, -0.9, g - 0.45), hang=0.3, energy=0.9, rng=5.0)
    # where the game walks and what counts as inside
    p.point("door_out", (door_x, yf - 3.2, 0))
    p.point("door_in", (door_x, yi0 + 1.3, FLOOR))
    p.point("counter", (-1.0, 0.4, FLOOR))
    p.point("counter_look", (-1.0, yi1, FLOOR))
    p.point("shopkeeper", (-1.0, 2.15, FLOOR))
    p.point("window_look", (shop_x, yf, FLOOR))
    p.indoor((xi0, yi0 + 0.3, -0.5), (xi1, yi1, g))
    return p


# Stand-ins for the general store furniture Will is making in Meshy (each faces -Y, like the kit).

def shop_counter(name="shop_counter"):
    p = Part(name)
    p.box((2.4, 0.62, 1.0), (0, 0.04, 0.5), "planks")
    p.box((2.5, 0.76, 0.08), (0, 0, 1.04), "timber", bevel=0.02)
    for i in range(4):
        p.box((0.08, 0.05, 0.96), (-1.1 + i * 0.733, -0.28, 0.48), "timber")
    return p


def goods_shelf(name="goods_shelf"):
    p = Part(name)
    rnd = random.Random(21)
    shelf_unit(p, -0.6, 0.6, 0.0, 0.0, [0.5, 0.95, 1.4, 1.85], depth=0.42)
    for zz in (0.53, 0.98, 1.43, 1.88):
        x = -0.48
        while x < 0.48:
            r = rnd.random()
            if r < 0.3:
                p.blob(0.09, (x, 0.0, zz + 0.07), "bread", scale=(1.4, 0.9, 0.75), lumps=0.2, subdiv=1, seed=int(x * 100))
            elif r < 0.6:
                bottle(p, (x, 0.0, zz), "pewter", h=0.22)
            elif r < 0.8:
                p.box((0.2, 0.26, 0.08), (x, 0.0, zz + 0.04), "cloth_cream")
            else:
                candle(p, (x, 0.0, zz), h=0.18)
            x += rnd.uniform(0.18, 0.26)
    return p


def potion_cabinet(name="potion_cabinet"):
    p = Part(name)
    rnd = random.Random(23)
    shelf_unit(p, -0.5, 0.5, 0.0, 0.0, [0.45, 0.9, 1.35], depth=0.32)
    p.box((1.08, 0.36, 0.08), (0, 0, 1.76), "timber")
    for zz in (0.48, 0.93, 1.38):
        x = -0.4
        while x < 0.4:
            bottle(p, (x, 0.0, zz), rnd.choice(["glass_lit", "bottle", "paint_blue"]), h=rnd.uniform(0.16, 0.26))
            x += rnd.uniform(0.12, 0.17)
    return p


def bread_table(name="bread_table"):
    p = Part(name)
    p.box((1.2, 0.6, 0.06), (0, 0, 0.72), "planks")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.06, 0.06, 0.7), (sx * 0.52, sy * 0.24, 0.35), "timber")
    rnd = random.Random(25)
    for i in range(7):
        p.blob(0.1, (-0.45 + i * 0.15, rnd.uniform(-0.12, 0.12), 0.82), "bread", scale=(1.4, 1.0, 0.75), lumps=0.2,
               subdiv=1, seed=40 + i)
    return p


def merchant_scale(name="merchant_scale"):
    p = Part(name)
    p.box((0.3, 0.16, 0.03), (0, 0, 0.015), "timber")
    p.cyl(0.015, 0.42, (0, 0, 0.24), "gold", seg=8)
    p.box((0.42, 0.02, 0.02), (0, 0, 0.44), "gold")
    for sx in (-1, 1):
        p.cyl(0.08, 0.015, (sx * 0.19, 0, 0.2), "gold", seg=12)
    return p


def apple_barrel(name="apple_barrel"):
    p = Part(name)
    p.cyl(0.32, 0.9, (0, 0, 0.45), "planks", seg=14)
    for zz in (0.15, 0.75):
        p.cyl(0.335, 0.05, (0, 0, zz), "iron", seg=14)
    rnd = random.Random(27)
    for i in range(9):
        a = 2 * PI * i / 9
        p.sphere(0.06, (math.cos(a) * 0.18 * rnd.uniform(0.3, 1), math.sin(a) * 0.18 * rnd.uniform(0.3, 1), 0.93 + rnd.uniform(0, 0.05)),
                 "apple", seg=8, rings=5)
    return p


def herb_rack(name="herb_rack"):
    p = Part(name)
    p.cyl(0.03, 1.1, (0, 0, 0.75), "timber", rot=(0, PI / 2, 0), seg=6)
    rnd = random.Random(29)
    for i in range(6):
        x = -0.45 + i * 0.18
        p.cyl(0.004, 0.25, (x, 0, 0.62), "rope", seg=4)
        p.blob(0.06, (x, 0, 0.42), "leaves" if i % 2 else "bread", scale=(0.7, 0.7, 1.8), lumps=0.3, subdiv=1, seed=60 + i)
    return p


def bag_rack(name="bag_rack"):
    p = Part(name)
    for sx in (-1, 1):
        p.box((0.06, 0.3, 1.5), (sx * 0.55, 0, 0.75), "timber")
        p.box((0.3, 0.4, 0.06), (sx * 0.55, 0, 0.03), "timber")
    p.box((1.2, 0.06, 0.08), (0, 0, 1.45), "timber")
    for i, x in enumerate((-0.35, 0.0, 0.35)):
        p.blob(0.16, (x, -0.06, 1.12), "leather" if i != 1 else "cloth_cream", scale=(1.0, 0.5, 1.2), lumps=0.15, subdiv=1, seed=70 + i)
    return p


# Stand-ins for the tavern furniture Will is making in Meshy (each faces -Y, like the kit).

def bar_counter(name="bar_counter"):
    p = Part(name)
    p.box((3.2, 0.62, 1.0), (0, 0.04, 0.5), "planks")
    p.box((3.3, 0.78, 0.1), (0, 0, 1.05), "timber", bevel=0.02)
    for i in range(5):
        p.box((0.1, 0.06, 0.96), (-1.5 + i * 0.75, -0.29, 0.48), "timber")
    p.cyl(0.025, 3.1, (0, -0.42, 0.18), "gold", rot=(0, PI / 2, 0), seg=8)
    return p


def bar_shelf(name="bar_shelf"):
    p = Part(name)
    rnd = random.Random(7)
    shelf_unit(p, -1.1, 1.1, 0.0, 0.0, [0.75, 1.25, 1.75], depth=0.4)
    p.box((2.3, 0.44, 0.12), (0, 0, 2.0), "timber")
    for zz in (0.78, 1.28, 1.78):
        x = -0.95
        while x < 0.95:
            if rnd.random() < 0.7:
                bottle(p, (x, 0.0, zz), rnd.choice(["bottle", "bottle", "glass_lit"]), h=rnd.uniform(0.24, 0.32))
            else:
                mug(p, (x, 0.0, zz))
            x += rnd.uniform(0.16, 0.26)
    return p


def keg_rack(name="keg_rack"):
    p = Part(name)
    for s in (-1, 1):
        p.box((0.1, 0.8, 1.5), (s * 0.55, 0, 0.75), "timber")
    for zz in (0.42, 0.98):
        p.box((1.2, 0.8, 0.08), (0, 0, zz - 0.3), "timber")
    for i, (xx, zz) in enumerate(((-0.27, 0.42), (0.27, 0.42), (0.0, 0.98))):
        p.cyl(0.27, 0.7, (xx, 0, zz), "planks", rot=(PI / 2, 0, 0), seg=14)
        for yy in (-0.22, 0.22):
            p.cyl(0.285, 0.05, (xx, yy, zz), "iron", rot=(PI / 2, 0, 0), seg=14)
        p.box((0.05, 0.12, 0.05), (xx, -0.41, zz - 0.1), "gold")
    return p


def fireplace(name="fireplace"):
    p = Part(name)
    p.box((2.4, 0.9, 2.0), (0, 0, 1.0), "stone_grey", bevel=0.03)
    p.box((1.4, 0.05, 1.0), (0, -0.43, 0.55), "shadow")
    p.box((2.6, 1.0, 0.16), (0, -0.05, 1.45), "timber")
    for i, xx in enumerate((-0.3, 0.0, 0.3)):
        p.cyl(0.07, 0.8, (xx * 0.6, -0.25, 0.1 + 0.1 * (i % 2)), "bark", rot=(0, PI / 2, 0.3 * (i - 1)), seg=8)
    return p


def chandelier_piece(name="chandelier"):
    p = Part(name)
    r = 0.6
    for i in range(16):
        a = 2 * PI * i / 16
        p.box((r * 2 * PI / 16 + 0.02, 0.06, 0.06), (math.cos(a) * r, math.sin(a) * r, 0.05), "iron", rot=(0, 0, a + PI / 2))
    for i in range(4):
        a = 2 * PI * i / 4
        tilt = math.atan2(r, 0.75)
        with p.at((math.cos(a) * r / 2, math.sin(a) * r / 2, 0.45), (0, 0, a)):
            p.box((0.02, 0.02, math.hypot(r, 0.75)), (0, 0, 0), "iron", rot=(0, -tilt, 0))
    p.cyl(0.06, 0.06, (0, 0, 0.85), "iron", seg=8)
    for i in range(8):
        a = 2 * PI * (i + 0.5) / 8
        candle(p, (math.cos(a) * r, math.sin(a) * r, 0.08), h=0.14)
    return p


def round_table_piece(name="round_table"):
    p = Part(name)
    p.cyl(0.6, 0.07, (0, 0, 0.765), "planks", seg=20)
    p.cyl(0.09, 0.72, (0, 0, 0.36), "timber", seg=10)
    p.box((0.9, 0.1, 0.08), (0, 0, 0.04), "timber")
    p.box((0.1, 0.9, 0.08), (0, 0, 0.04), "timber")
    return p


def long_table(name="long_table"):
    p = Part(name)
    p.box((2.4, 0.9, 0.08), (0, 0, 0.76), "planks")
    for s in (-1, 1):
        p.box((0.1, 0.7, 0.72), (s * 0.95, 0, 0.36), "timber")
    p.box((1.9, 0.08, 0.08), (0, 0, 0.3), "timber")
    return p


def tavern_bench(name="tavern_bench"):
    p = Part(name)
    bench(p, (0, 0, 0), 2.2)
    return p


def tavern_chair(name="tavern_chair"):
    p = Part(name)
    p.box((0.46, 0.44, 0.06), (0, 0, 0.45), "planks")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.05, 0.05, 0.45 if sy < 0 else 1.0), (sx * 0.19, sy * 0.18, 0.225 if sy < 0 else 0.5), "timber")
    for zz in (0.65, 0.8, 0.95):
        p.box((0.42, 0.04, 0.06), (0, 0.18, zz), "timber")
    return p


def bar_stool(name="bar_stool"):
    p = Part(name)
    p.cyl(0.2, 0.06, (0, 0, 0.75), "planks", seg=12)
    for i in range(3):
        a = 2 * PI * i / 3
        p.box((0.05, 0.05, 0.75), (math.cos(a) * 0.13, math.sin(a) * 0.13, 0.37), "timber",
              rot=(math.sin(a) * 0.1, -math.cos(a) * 0.1, 0))
    p.cyl(0.17, 0.03, (0, 0, 0.3), "iron", seg=12)
    return p


def food_platter(name="food_platter"):
    p = Part(name)
    p.cyl(0.24, 0.03, (0, 0, 0.015), "timber", seg=14)
    p.blob(0.1, (-0.05, 0.02, 0.09), "bread", scale=(1.3, 1.0, 0.8), lumps=0.2, subdiv=1, seed=3)
    p.blob(0.07, (0.1, -0.06, 0.07), "cheese", scale=(1.0, 0.8, 0.7), lumps=0.1, subdiv=1, seed=4)
    p.sphere(0.04, (0.08, 0.1, 0.07), "apple", seg=8, rings=5)
    mug(p, (0.3, 0.05, 0.0))
    return p


def notice_board(name="notice_board"):
    p = Part(name)
    rnd = random.Random(9)
    for s in (-1, 1):
        p.box((0.1, 0.1, 2.0), (s * 0.6, 0, 1.0), "timber")
    p.box((1.15, 0.05, 0.9), (0, 0, 1.4), "planks")
    p.cyl(0.85, 0.3, (0, 0, 2.05), "slate_blue", r2=0.05, seg=4, rot=(0, 0, PI / 4))
    for i in range(6):
        p.box((0.22, 0.01, 0.28), (-0.4 + (i % 3) * 0.4 + rnd.uniform(-0.05, 0.05), -0.035, 1.18 + (i // 3) * 0.42), "cloth_cream",
              rot=(0, rnd.uniform(-0.12, 0.12), 0))
    return p


def boar_head(name="boar_head"):
    p = Part(name)
    p.box((0.55, 0.06, 0.7), (0, 0.19, 0.35), "timber", bevel=0.02)
    p.blob(0.2, (0, -0.02, 0.4), "leather", scale=(1.0, 1.4, 0.95), lumps=0.2, subdiv=1, seed=5)
    for s in (-1, 1):
        p.cyl(0.02, 0.14, (s * 0.09, -0.2, 0.34), "pewter", r2=0.0, rot=(-0.6, 0, 0), seg=6)
    return p


# ------------------------------------------------------------------ the throne room

def brazier(p: Part, loc, light=True):
    x, y, z = loc
    for i in range(3):
        a = 2 * PI * i / 3 + 0.3
        p.box((0.06, 0.06, 1.05), (x + math.cos(a) * 0.22, y + math.sin(a) * 0.22, z + 0.5), "iron",
              rot=(math.sin(a) * 0.25, -math.cos(a) * 0.25, 0))
    p.lathe([(0.12, 0.0), (0.42, 0.18), (0.46, 0.3), (0.0, 0.3)], loc=(x, y, z + 0.95), mat="iron", seg=16)
    p.cyl(0.4, 0.04, (x, y, z + 1.24), "embers", seg=16)
    for i in range(4):
        a = 2 * PI * i / 4
        p.blob(0.17, (x + math.cos(a) * 0.14, y + math.sin(a) * 0.14, z + 1.42), "flame", scale=(0.8, 0.8, 1.9),
               lumps=0.3, subdiv=1, seed=i + int(x * 10))
    if light:
        p.light((x, y, z + 1.9), (1.0, 0.58, 0.28), 2.4, 10.0, flicker=0.3)


def throne_room(name="throne_room"):
    """King Aldric's throne hall: pillars, a red carpet, banners, braziers and the throne."""
    p = Part(name)
    p.meta.update({"title": "Throne Room", "sub": "Castle of King Aldric the Brave"})
    W, L, H, T = 16.0, 36.0, 11.0, 1.0
    y0, y1 = -L / 2, L / 2
    door_w, door_h = 4.4, 6.2
    # floor, walls and ceiling
    p.box((W + 2 * T, L + 2 * T, 0.4), (0, 0, -0.2), "stone_grey")
    with p.at((0, y0 - T / 2, 0)):
        wall_run(p, W + 2 * T, H, T, "stone_white", [(0.0, door_w, 0.0, door_h)])
    p.box((W + 2 * T, T, H), (0, y1 + T / 2, H / 2), "stone_white")
    for s in (-1, 1):
        p.box((T, L, H), (s * (W / 2 + T / 2), 0, H / 2), "stone_white")
    p.box((W + 2 * T, L + 2 * T, 0.5), (0, 0, H + 0.25), "plaster")
    # skirting and a cornice
    for s in (-1, 1):
        p.box((0.25, L, 0.5), (s * (W / 2 - 0.125), 0, 0.25), "stone_grey")
        p.box((0.4, L, 0.4), (s * (W / 2 - 0.2), 0, H - 0.2), "stone_grey")
    # roof beams
    for i in range(10):
        yy = y0 + 1.8 + i * (L - 3.6) / 9
        p.box((W, 0.45, 0.6), (0, yy, H - 0.3), "timber")
        for s in (-1, 1):
            p.box((0.5, 0.45, 1.4), (s * (W / 2 - 0.25), yy, H - 1.0), "timber")
            p.box((1.6, 0.3, 0.3), (s * (W / 2 - 0.85), yy, H - 1.25), "timber", rot=(0, s * 0.6, 0))
    # the entrance passage beyond the doors: dark, leading back outside
    vy0, vy1 = y0 - T, y0 - T - 4.5
    p.box((7.0, vy0 - vy1, 0.4), (0, (vy0 + vy1) / 2, -0.2), "stone_grey")
    for s in (-1, 1):
        p.box((0.8, vy0 - vy1, 7.0), (s * 3.1, (vy0 + vy1) / 2, 3.5), "stone_white")
    p.box((7.0, vy0 - vy1, 0.5), (0, (vy0 + vy1) / 2, 7.25), "stone_white")
    p.box((7.0, 0.4, 7.0), (0, vy1 - 0.2, 3.5), "glass_day")  # daylight at the far end
    # the great doors (separate models; they open into the hall)
    for sx, direction in ((-1, 1), (1, -1)):
        door(p, "door_throne", (sx * (door_w / 2 - 0.05), y0 - 0.1, 0.01), direction, door_w / 2 - 0.06, door_h - 0.04, pair="great")
    # door frame on the inside
    for s in (-1, 1):
        p.box((0.6, 0.4, door_h), (s * (door_w / 2 + 0.3), y0 + 0.2, door_h / 2), "stone_grey", bevel=0.03)
    p.box((door_w + 1.6, 0.5, 0.7), (0, y0 + 0.25, door_h + 0.35), "stone_grey", bevel=0.03)
    with p.at((0, y0 + 0.5, door_h + 1.6)):
        p.box((2.0, 0.1, 1.2), (0, 0.0, 0), "stone_grey")
    with p.at((0, y0 + 0.6, door_h + 1.6), (0, 0, PI)):
        crest_disc(p, r=0.5, loc=(0, 0, 0))
    # pillars in two rows
    pillar_y = [-13.0, -7.5, -2.0, 3.5, 9.0]
    for s in (-1, 1):
        for yy in pillar_y:
            x = s * 5.2
            p.box((1.7, 1.7, 0.5), (x, yy, 0.25), "stone_grey", bevel=0.04)
            p.cyl(0.8, 0.25, (x, yy, 0.62), "stone_white", seg=20)
            p.cyl(0.62, H - 1.9, (x, yy, 0.75 + (H - 1.9) / 2), "stone_white", seg=20)
            p.cyl(0.66, 0.16, (x, yy, 2.0), "gold", seg=20)
            p.cyl(0.8, 0.3, (x, yy, H - 1.0), "stone_white", seg=20)
            p.box((1.7, 1.7, 0.4), (x, yy, H - 0.65), "stone_grey", bevel=0.04)
    # banners on the pillars, facing the carpet
    for s in (-1, 1):
        for yy in (-7.5, 3.5):
            with p.at((s * (5.2 - 0.68), yy, 0), (0, 0, -s * PI / 2)):
                banner(p, w=1.2, h=3.6, loc=(0, 0, 8.2), wave=0.02)
    # tall windows between the pillars
    for s in (-1, 1):
        for i in range(len(pillar_y) - 1):
            yy = (pillar_y[i] + pillar_y[i + 1]) / 2
            with p.at((s * (W / 2 - 0.01), yy, 5.2), (0, 0, -s * PI / 2 + PI)):
                inner_window(p, 1.5, 4.0)
                p.cyl(0.75, 0.03, (0, 0.015, 2.0), "glass_day", rot=(PI / 2, 0, 0), seg=16, smooth=False)
                p.box((2.0, 0.3, 0.2), (0, 0.15, -2.2), "stone_grey")
    # the carpet down the middle and up the dais
    p.box((3.0, 28.8, 0.03), (0, y0 + 0.4 + 14.4, 0.015), "cloth_red")
    for s in (-1, 1):
        p.box((0.1, 28.8, 0.035), (s * 1.45, y0 + 0.4 + 14.4, 0.018), "gold")
    steps = [(12.0, 11.0, 0.3), (10.0, 11.8, 0.6), (8.0, 12.6, 0.9)]
    for sw, sy, sh in steps:
        p.box((sw, y1 - sy, sh), (0, (sy + y1) / 2, sh / 2), "stone_white", bevel=0.02)
        p.box((3.0, y1 - sy, 0.02), (0, (sy + y1) / 2, sh + 0.01), "cloth_red")
        p.box((3.0, 0.02, sh), (0, sy - 0.01, sh / 2), "cloth_red")
    # the throne
    with p.at((0, 15.2, 0.9)):
        p.box((1.6, 1.1, 0.5), (0, 0, 0.25), "gold", bevel=0.03)
        p.box((1.3, 0.9, 0.14), (0, -0.05, 0.57), "cloth_blue", bevel=0.03)
        p.box((1.7, 0.3, 3.0), (0, 0.45, 1.5), "gold", bevel=0.03)
        p.box((1.3, 0.1, 2.3), (0, 0.29, 1.55), "cloth_blue")
        with p.at((0, 0.27, 3.2)):
            with p.at((0, 0, 0), (0, 0, 0)):
                crest_disc(p, r=0.5, loc=(0, 0, 0))
        for s in (-1, 1):
            p.box((0.22, 1.1, 0.7), (s * 0.8, 0, 0.7), "gold", bevel=0.02)
            p.sphere(0.13, (s * 0.8, -0.5, 1.1), "gold", seg=10, rings=6)
            p.cyl(0.08, 0.5, (s * 0.8, 0.45, 3.25), "gold", seg=10)
            p.sphere(0.14, (s * 0.8, 0.45, 3.6), "gold", seg=10, rings=6)
    # banners and a great crest behind the throne
    for s in (-1, 1):
        banner(p, w=2.2, h=6.5, loc=(s * 4.0, y1 - 0.08, H - 1.6), wave=0.02)
    crest_disc(p, r=1.2, loc=(0, y1 - 0.08, 8.0))
    # braziers along the carpet and by the dais, chandeliers overhead
    for s in (-1, 1):
        for yy in (-9.0, 2.0):
            brazier(p, (s * 2.6, yy, 0.0))
        brazier(p, (s * 4.6, 10.0, 0.0))
    for yy in (-7.0, 4.0):
        chandelier(p, (0, yy, H - 3.2), r=1.6, candles=12, energy=2.0, rng=13.0, drop=1.6)
    p.point("spawn", (0, y0 + 4.0, 0))
    p.point("mid", (0, -4.0, 0))
    p.point("throne_view", (0, 9.0, 0))
    p.point("throne_look", (0, 15.2, 0))
    p.point("exit", (0, y0 - T - 1.6, 0))
    p.indoor((-W / 2, y0, -0.5), (W / 2, y1, H))
    return p


ASSETS = {
    "tavern": tavern, "blacksmith": blacksmith, "general_store": general_store, "throne_room": throne_room,
    "door_tavern": lambda: door_leaf("door_tavern", 1.08, 2.75),
    "door_store": lambda: door_leaf("door_store", 1.58, 2.55),  # the Blender store's; the Meshy store uses Will's oak door
    "door_smithy": lambda: door_leaf("door_smithy", 2.18, 3.15, "barn"),
    "door_throne": lambda: door_leaf("door_throne", 2.14, 6.16, "great"),
    "door_smithy_bay": lambda: door_leaf("door_smithy_bay", 2.02, BAY_DOOR_H, "barn"),
    "blacksmith_inside": blacksmith_inside,
    "beam": beam, "corbel": corbel_piece,
    "tavern_inside": tavern_inside,
    "general_store_inside": general_store_inside,
    "shop_counter": shop_counter, "goods_shelf": goods_shelf, "potion_cabinet": potion_cabinet,
    "bread_table": bread_table, "merchant_scale": merchant_scale, "apple_barrel": apple_barrel,
    "herb_rack": herb_rack, "bag_rack": bag_rack,
    "door_tavern_in": lambda: door_leaf("door_tavern_in", 1.16, 2.35),
    "bar_counter": bar_counter, "bar_shelf": bar_shelf, "keg_rack": keg_rack, "fireplace": fireplace,
    "chandelier": chandelier_piece, "round_table": round_table_piece, "long_table": long_table,
    "tavern_bench": tavern_bench, "tavern_chair": tavern_chair, "bar_stool": bar_stool,
    "food_platter": food_platter, "notice_board": notice_board, "boar_head": boar_head,
    "anvil": anvil, "forge": forge, "forge_hood": forge_hood, "bellows": bellows, "workbench": workbench,
    "weapon_rack": weapon_rack, "quench_trough": quench_trough,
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
