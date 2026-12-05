#!/usr/bin/env python3
"""Splits one of Will's whole-room Meshy models into the parts the hall paints over.

Each room comes painted in its own stone: its own grey floor tiles, its own brick walls and
(the Emberforge) its own cracked rock. In the dwarves' hall they should all be the hall's
own floor, brick and rock, so the lane's floor runs on into the rooms and their walls match
the hall's. This writes the model with those as separate parts of the mesh, each with its
own material, "RoomFloor", "RoomWall" and "RoomRock" (the same textures until the game paints
them over). Everything else (wood, gold, banners, rugs, iron, the props) keeps its own paint.

The parts are picked by what each triangle's UV island is painted (grey stone, not too dark
to be iron) and where it is, in the model's own metres (x across, z toward its open front):
  floor  grey stone facing up at the floor's height, and the floor slab's edges below it
  wall   grey stone in a band round the sides and back (big islands only, so iron candle
         holders and the like stay as they are)
  rock   (with --rock) grey stone in the Emberforge's shell, apart from its three forges and
         chimneys

    python3 tools/split_room_materials.py in.glb out.glb --band 1.8 [--rock] [--keep x0,x1,z0,z1]

The rooms in the game were made with:
    hearthstone_v01, armory_v01:  --band 1.8
    emberforge_split_v01:         --band 1.8 --rock --keep=-3.4,3.2,2.8,5.0
"""
import argparse
import io
import json
import struct

import numpy as np
from PIL import Image

FORGES = [-2.9, 0.0, 2.9]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--band", type=float, default=1.8, help="how far in from the sides and back the walls reach")
    ap.add_argument("--rock", action="store_true", help="the Emberforge: split its rock shell too")
    ap.add_argument("--keep", action="append", default=[], metavar="X0,X1,Z0,Z1",
                    help="leave this area as it is (the Emberforge's floor grate)")
    a = ap.parse_args()

    b = open(a.src, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    bin0 = 20 + n + 8
    binlen = struct.unpack("<I", b[20 + n:24 + n])[0]

    def acc(i, comps):
        x = j["accessors"][i]
        bv = j["bufferViews"][x["bufferView"]]
        off = bin0 + bv.get("byteOffset", 0) + x.get("byteOffset", 0)
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[x["componentType"]]
        arr = np.frombuffer(b[off:off + x["count"] * comps * np.dtype(dt).itemsize], dtype=dt)
        return arr.reshape(x["count"], comps) if comps > 1 else arr

    prim = j["meshes"][0]["primitives"][0]
    P = acc(prim["attributes"]["POSITION"], 3)
    UV = acc(prim["attributes"]["TEXCOORD_0"], 2)
    I = acc(prim["indices"], 1).reshape(-1, 3).astype(np.int64)
    mat = j["materials"][prim["material"]]
    tex = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    bv = j["bufferViews"][j["images"][j["textures"][tex]["source"]]["bufferView"]]
    start = bin0 + bv.get("byteOffset", 0)
    A = np.asarray(Image.open(io.BytesIO(b[start:start + bv["byteLength"]])).convert("RGB")).astype(np.float32) / 255
    H, W = A.shape[:2]

    def sample(uv):
        x = np.clip((uv[:, 0] % 1) * W, 0, W - 1).astype(int)
        y = np.clip((uv[:, 1] % 1) * H, 0, H - 1).astype(int)
        return A[y, x]
    c = UV[I].mean(1)
    cols = np.stack([sample(c)] + [sample(c * 0.5 + UV[I][:, k] * 0.5) for k in range(3)], 1)
    mx, mn = cols.max(2), cols.min(2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    grey = ((sat < 0.22) & (mx < 0.62)).mean(1)
    stone = ((sat < 0.22) & (mx < 0.62) & (mx > 0.2)).mean(1)  # grey but not dark iron

    parent = np.arange(len(P))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for t in I:
        r0, r1, r2 = find(t[0]), find(t[1]), find(t[2])
        parent[r1] = r0
        parent[r2] = r0
    island = np.array([find(v) for v in I[:, 0]])
    v0, v1, v2 = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
    cr = np.cross(v1 - v0, v2 - v0)
    area = np.linalg.norm(cr, axis=1) / 2 + 1e-9
    nrm = cr / (2 * area[:, None])
    grey_share = np.zeros(len(I))
    stone_share = np.zeros(len(I))
    isl_area = np.zeros(len(I))
    for r in np.unique(island):
        m = island == r
        w = area[m]
        grey_share[m] = (grey[m] * w).sum() / w.sum()
        stone_share[m] = (stone[m] * w).sum() / w.sum()
        isl_area[m] = w.sum()
    cent = P[I].mean(1)
    lo, hi = P.min(0), P.max(0)

    # the floor's height: where most grey, upward-facing area lies low down
    up = (nrm[:, 1] > 0.85) & (stone_share > 0.5) & (cent[:, 1] < lo[1] + 1.2)
    h, e = np.histogram(cent[up, 1], bins=60, range=(lo[1], lo[1] + 1.2), weights=area[up])
    floor_y = e[h.argmax()] + (e[1] - e[0]) * 0.5
    print("floor at %.2f m" % floor_y)

    floor = (stone_share > 0.5) & (((nrm[:, 1] > 0.85) & (np.abs(cent[:, 1] - floor_y) < 0.12)) | (cent[:, 1] < floor_y - 0.03))
    rock = np.zeros(len(I), bool)
    if a.rock:
        shell = (cent[:, 1] > 4.8) | (cent[:, 2] < -2.6) | (np.abs(cent[:, 0]) > 6.5)
        forge = np.zeros(len(I), bool)
        for fx in FORGES:
            forge |= (np.abs(cent[:, 0] - fx) < 1.05) & (cent[:, 2] > -4.95) & (cent[:, 1] < 5.35)
        rock = (grey_share > 0.6) & shell & (cent[:, 1] > 0.7) & ~forge
    band = (np.abs(cent[:, 0]) > hi[0] - a.band) | (cent[:, 2] < lo[2] + a.band)
    wall = (stone_share > 0.6) & band & (isl_area > 0.25) & (cent[:, 1] > floor_y + 0.03) & ~rock & ~floor
    floor &= ~rock
    for k in a.keep:
        x0, x1, z0, z1 = [float(v) for v in k.split(",")]
        inside = (cent[:, 0] > x0) & (cent[:, 0] < x1) & (cent[:, 2] > z0) & (cent[:, 2] < z1)
        floor &= ~inside
        wall &= ~inside
    print("floor %d, wall %d, rock %d of %d triangles" % (floor.sum(), wall.sum(), rock.sum(), len(I)))

    binc = bytearray(b[bin0:bin0 + binlen])

    def indices(tris):
        while len(binc) % 4:
            binc.append(0)
        off = len(binc)
        data = tris.astype(np.uint32).tobytes()
        binc.extend(data)
        j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": 34963})
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125,
                               "count": int(tris.size), "type": "SCALAR"})
        return len(j["accessors"]) - 1

    rest = ~(floor | wall | rock)
    prim["indices"] = indices(I[rest])
    for name, part in [("RoomFloor", floor), ("RoomWall", wall), ("RoomRock", rock)]:
        if not part.any():
            continue
        m = dict(mat)
        m["name"] = name
        j["materials"].append(m)
        p = {"attributes": dict(prim["attributes"]), "indices": indices(I[part]), "material": len(j["materials"]) - 1}
        if "mode" in prim:
            p["mode"] = prim["mode"]
        j["meshes"][0]["primitives"].append(p)
    while len(binc) % 4:
        binc.append(0)
    j["buffers"][0]["byteLength"] = len(binc)
    js = json.dumps(j).encode()
    while len(js) % 4:
        js += b" "
    with open(a.dst, "wb") as o:
        o.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binc)))
        o.write(struct.pack("<II", len(js), 0x4E4F534A))
        o.write(js)
        o.write(struct.pack("<II", len(binc), 0x004E4942))
        o.write(binc)
    print("wrote", a.dst)


if __name__ == "__main__":
    main()
