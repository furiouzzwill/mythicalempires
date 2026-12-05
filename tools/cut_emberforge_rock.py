#!/usr/bin/env python3
"""Splits the rock shell of Will's Emberforge Hall from the forge itself.

The Meshy model is one mesh: a stone floor, three forges with brick chimneys, pillars,
beams, banners, racks, benches and barrels, all inside a shell of dark cracked rock (its
back wall, side walls and top). The dwarves' hall paints that shell with its own cavern
rock so it runs on into the hall's walls, while everything built against it stays exactly
where Meshy put it. So this writes the model with the shell as a second part of the mesh,
with its own material named "EmberforgeRock" (the same textures until the game paints it
over): every triangle whose UV island is painted grey stone and sits
in the shell (above 4.8 m, more than 2.6 m behind the middle, or more than 6.5 m to either
side), except the three forges and their chimneys (within 1.05 m of x = -2.9, 0 and 2.9,
in front of the back rock face at z = -4.95 and below 5.35 m), and never the floor.
Measured in the model's own metres (x across, z toward its open front).

    python3 tools/cut_emberforge_rock.py assets/world/thalindor/thalindor_emberforge_v01.glb \\
        assets/world/thalindor/thalindor_emberforge_split_v01.glb
"""
import io
import json
import struct
import sys

import numpy as np
from PIL import Image

FORGES = [-2.9, 0.0, 2.9]


def main(src, dst):
    b = open(src, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    bin0 = 20 + n + 8
    binlen = struct.unpack("<I", b[20 + n:24 + n])[0]

    def acc(i, comps):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        off = bin0 + bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]
        arr = np.frombuffer(b[off:off + a["count"] * comps * np.dtype(dt).itemsize], dtype=dt)
        return arr.reshape(a["count"], comps) if comps > 1 else arr

    prim = j["meshes"][0]["primitives"][0]
    P = acc(prim["attributes"]["POSITION"], 3)
    UV = acc(prim["attributes"]["TEXCOORD_0"], 2)
    I = acc(prim["indices"], 1).reshape(-1, 3).astype(np.int64)
    tex = j["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    bv = j["bufferViews"][j["images"][j["textures"][tex]["source"]]["bufferView"]]
    start = bin0 + bv.get("byteOffset", 0)
    A = np.asarray(Image.open(io.BytesIO(b[start:start + bv["byteLength"]])).convert("RGB")).astype(np.float32) / 255
    H, W = A.shape[:2]

    # how grey-stone each triangle's paint is (four samples), then each UV island's share
    def sample(uv):
        x = np.clip((uv[:, 0] % 1) * W, 0, W - 1).astype(int)
        y = np.clip((uv[:, 1] % 1) * H, 0, H - 1).astype(int)
        return A[y, x]
    c = UV[I].mean(1)
    cols = np.stack([sample(c)] + [sample(c * 0.5 + UV[I][:, k] * 0.5) for k in range(3)], 1)
    mx, mn = cols.max(2), cols.min(2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    grey = ((sat < 0.22) & (mx < 0.62)).mean(1)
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
    area = np.linalg.norm(np.cross(v1 - v0, v2 - v0), axis=1) / 2 + 1e-9
    share = np.zeros(len(I))
    for r in np.unique(island):
        m = island == r
        share[m] = (grey[m] * area[m]).sum() / area[m].sum()

    cent = P[I].mean(1)
    shell = (cent[:, 1] > 4.8) | (cent[:, 2] < -2.6) | (np.abs(cent[:, 0]) > 6.5)
    forge = np.zeros(len(I), bool)
    for fx in FORGES:
        forge |= (np.abs(cent[:, 0] - fx) < 1.05) & (cent[:, 2] > -4.95) & (cent[:, 1] < 5.35)
    rock = (share > 0.6) & shell & (cent[:, 1] > 0.7) & ~forge
    print("rock: %d of %d triangles" % (rock.sum(), len(I)))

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

    prim["indices"] = indices(I[~rock])
    rock_mat = dict(j["materials"][prim["material"]])
    rock_mat["name"] = "EmberforgeRock"
    j["materials"].append(rock_mat)
    shell_prim = {"attributes": dict(prim["attributes"]), "indices": indices(I[rock]),
                  "material": len(j["materials"]) - 1}
    if "mode" in prim:
        shell_prim["mode"] = prim["mode"]
    j["meshes"][0]["primitives"].append(shell_prim)
    while len(binc) % 4:
        binc.append(0)
    j["buffers"][0]["byteLength"] = len(binc)
    js = json.dumps(j).encode()
    while len(js) % 4:
        js += b" "
    with open(dst, "wb") as o:
        o.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binc)))
        o.write(struct.pack("<II", len(js), 0x4E4F534A))
        o.write(js)
        o.write(struct.pack("<II", len(binc), 0x004E4942))
        o.write(binc)
    print("wrote", dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
