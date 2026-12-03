"""Thin a weapon's handle so a hand can close around it.

Meshy makes chunky handles (5-7 cm across where a real grip is about 3 cm), so the warrior's
fist can't close on them and the weapon looks too big in his hand. This squeezes the handle
in towards its own middle line (which can curve, like an axe haft) up to where the head or
guard starts, easing back to full size just below it. Length, head and blade stay as they are.

    python tools/thin_grip.py weapon.glb out.glb --type axe [--radius 1.5]

--type picks the type's length, grip point and where its handle ends (see TYPES); --radius is
the handle's average radius at the grip afterwards, in cm at the size the game shows it (1.4,
what the warrior's fist closes around: GripFist.HANDLE_RADIUS).
The model must stand up (+Y), as tools/shrink_glb.py leaves Meshy weapons.
"""
import argparse
import math
import struct
import sys
import os

sys.path.insert(0, os.path.dirname(__file__))
from shrink_glb import read_glb, write_glb  # noqa: E402

# length in game (m), grip as a share of the length, handle squeezed fully up to `full`,
# easing back to its own size by `end` (shares of the length from the bottom). A grip in the
# middle (a staff, a bow) is squeezed only from `start`, eased in from `begin`.
TYPES = {
    "sword": {"length": 0.95, "grip": 0.175, "full": 0.235, "end": 0.255},
    "axe": {"length": 0.9, "grip": 0.16, "full": 0.66, "end": 0.74},
    "mace": {"length": 0.75, "grip": 0.2, "full": 0.6, "end": 0.68},
    "staff": {"length": 1.7, "grip": 0.52, "begin": 0.45, "start": 0.48, "full": 0.565, "end": 0.595},
    "wand": {"length": 0.35, "grip": 0.13, "full": 0.24, "end": 0.3},
    "bow": {"length": 1.3, "grip": 0.5, "begin": 0.43, "start": 0.46, "full": 0.545, "end": 0.575},
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--type", required=True, choices=sorted(TYPES))
    ap.add_argument("--radius", type=float, default=1.4)
    a = ap.parse_args()
    t = TYPES[a.type]
    doc, binary = read_glb(a.src)
    binary = bytearray(binary)
    # every POSITION accessor of every mesh (Meshy weapons have one)
    accs = sorted({p["attributes"]["POSITION"] for m in doc["meshes"] for p in m["primitives"]})
    all_pts = []
    places = []
    for ai in accs:
        acc = doc["accessors"][ai]
        bv = doc["bufferViews"][acc["bufferView"]]
        base = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        stride = bv.get("byteStride", 12)
        for i in range(acc["count"]):
            off = base + i * stride
            all_pts.append(list(struct.unpack_from("<3f", binary, off)))
            places.append(off)
    lo = min(p[1] for p in all_pts)
    hi = max(p[1] for p in all_pts)
    h = hi - lo
    scale = t["length"] / h

    # the handle's middle line: the centre of each thin slice up to the end of the squeeze
    slices = 100
    centre = {}
    for k in range(slices + 1):
        y = lo + h * k / slices
        band = [p for p in all_pts if abs(p[1] - y) < h / slices]
        if band:
            centre[k] = (sum(p[0] for p in band) / len(band), sum(p[2] for p in band) / len(band))

    def axis_at(y):
        k = min(slices, max(0, round((y - lo) / h * slices)))
        while k not in centre and k > 0:
            k -= 1
        return centre.get(k, (0.0, 0.0))

    gy = lo + h * t["grip"]
    cx, cz = axis_at(gy)
    band = [p for p in all_pts if abs(p[1] - gy) < h * 0.01]
    mean_r = sum(math.hypot(p[0] - cx, p[2] - cz) for p in band) / max(1, len(band))
    squeeze = min(1.0, a.radius / 100.0 / (mean_r * scale))
    print(f"{a.type}: grip radius {mean_r * scale * 100:.1f} cm -> {a.radius:.1f} cm (x{squeeze:.2f})")

    full_y = lo + h * t["full"]
    end_y = lo + h * t["end"]
    start_y = lo + h * t.get("start", 0.0)
    begin_y = lo + h * t.get("begin", 0.0)
    for p, off in zip(all_pts, places):
        if p[1] >= end_y or ("begin" in t and p[1] <= begin_y):
            continue
        if start_y <= p[1] <= full_y or ("start" not in t and p[1] <= full_y):
            s = squeeze
        elif p[1] < start_y:
            u = (start_y - p[1]) / (start_y - begin_y)
            u = u * u * (3 - 2 * u)
            s = squeeze + (1.0 - squeeze) * u
        else:
            u = (p[1] - full_y) / (end_y - full_y)
            u = u * u * (3 - 2 * u)
            s = squeeze + (1.0 - squeeze) * u
        ax, az = axis_at(p[1])
        p[0] = ax + (p[0] - ax) * s
        p[2] = az + (p[2] - az) * s
        struct.pack_into("<3f", binary, off, *p)
    # glTF wants each POSITION accessor's bounds
    i = 0
    for ai in accs:
        acc = doc["accessors"][ai]
        pts = all_pts[i: i + acc["count"]]
        i += acc["count"]
        acc["min"] = [min(q[j] for q in pts) for j in range(3)]
        acc["max"] = [max(q[j] for q in pts) for j in range(3)]
    write_glb(a.dst, doc, bytes(binary))
    print(f"wrote {a.dst}")


if __name__ == "__main__":
    main()
