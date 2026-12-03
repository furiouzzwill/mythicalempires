"""Copy animation clips from other GLBs of the same rigged character into one GLB.

Meshy only lets you download 20 added animations at once (or one with "Current"), so new clips
often arrive in a separate file. This takes the clips out of those files and adds them to the
character we already have, matching bones by name. Clips with a name the target already has are
skipped unless --replace is given.

    python tools/merge_clips.py base.glb out.glb extra1.glb [extra2.glb ...] [--only Run_02,Run_03]

Run tools/shrink_glb.py on the result only if the base still has 4K textures (the extras'
textures and meshes are not copied, so the result stays the size of the base plus the clips).
"""
import argparse
import struct
import sys
import os

sys.path.insert(0, os.path.dirname(__file__))
from shrink_glb import read_glb, write_glb  # noqa: E402


def merge(base_path, out_path, extras, only=None, replace=False):
    doc, binary = read_glb(base_path)
    binary = bytearray(binary)
    node_by_name = {n.get("name"): i for i, n in enumerate(doc["nodes"])}
    have = {a.get("name"): i for i, a in enumerate(doc.get("animations", []))}
    doc.setdefault("animations", [])
    added = []
    for path in extras:
        src, sbin = read_glb(path)
        for anim in src.get("animations", []):
            name = anim.get("name")
            if only and name not in only:
                continue
            if name in have and not replace:
                print(f"skip {name}: already in the base")
                continue
            acc_map = {}

            def copy_accessor(ai):
                if ai in acc_map:
                    return acc_map[ai]
                acc = dict(src["accessors"][ai])
                bv = src["bufferViews"][acc["bufferView"]]
                chunk = sbin[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
                while len(binary) % 4:
                    binary.append(0)
                new_bv = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(chunk)}
                if "byteStride" in bv:
                    new_bv["byteStride"] = bv["byteStride"]
                binary.extend(chunk)
                doc["bufferViews"].append(new_bv)
                acc["bufferView"] = len(doc["bufferViews"]) - 1
                doc["accessors"].append(acc)
                acc_map[ai] = len(doc["accessors"]) - 1
                return acc_map[ai]

            samplers = []
            for s in anim["samplers"]:
                samplers.append({"input": copy_accessor(s["input"]), "output": copy_accessor(s["output"]),
                                 "interpolation": s.get("interpolation", "LINEAR")})
            channels = []
            missing = set()
            for c in anim["channels"]:
                node_name = src["nodes"][c["target"]["node"]].get("name")
                if node_name not in node_by_name:
                    missing.add(node_name)
                    continue
                channels.append({"sampler": c["sampler"],
                                 "target": {"node": node_by_name[node_name], "path": c["target"]["path"]}})
            if missing:
                print(f"{name}: {len(missing)} bones not in the base, left out: {sorted(missing)[:5]}")
            new = {"name": name, "samplers": samplers, "channels": channels}
            if name in have:
                doc["animations"][have[name]] = new
            else:
                doc["animations"].append(new)
                have[name] = len(doc["animations"]) - 1
            added.append(name)
    doc["buffers"][0]["byteLength"] = len(binary)
    write_glb(out_path, doc, bytes(binary))
    print(f"added {added} -> {out_path} ({os.path.getsize(out_path) / 1e6:.1f} MB)")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("base")
    ap.add_argument("out")
    ap.add_argument("extras", nargs="+")
    ap.add_argument("--only", default="")
    ap.add_argument("--replace", action="store_true")
    a = ap.parse_args()
    merge(a.base, a.out, a.extras, set(filter(None, a.only.split(","))) or None, a.replace)
