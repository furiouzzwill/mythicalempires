"""Shrink the textures inside a GLB (e.g. a Meshy download) so it fits in normal Git.

Meshy exports 4K PNG textures, which makes a character ~50 MB. This resizes every embedded
image to at most --size pixels (default 2048) and re-encodes it as JPEG, then repacks the
binary buffer. Meshes, skins and animations are copied unchanged.

    python tools/shrink_glb.py in.glb out.glb [--size 2048] [--quality 90] [--yaw 180]

--yaw turns the model around its vertical axis (degrees), for a model that faces the wrong
way (kit pieces face +Z; tools/preview_model.gd shows which way a model faces).
--scale sx,sy,sz stretches it, e.g. to make a wall section exactly the kit's 10 m long.

Needs Pillow (pip install pillow).
"""
import argparse
import io
import json
import math
import struct

from PIL import Image, ImageEnhance


def read_glb(path):
    data = open(path, "rb").read()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2, "not a glTF 2.0 binary"
    off = 12
    doc, binary = None, b""
    while off < len(data):
        clen, ctype = struct.unpack_from("<I4s", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == b"JSON":
            doc = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\x00":
            binary = chunk
        off += 8 + clen
    return doc, binary


def write_glb(path, doc, binary):
    js = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    js += b" " * (-len(js) % 4)
    binary += b"\x00" * (-len(binary) % 4)
    total = 12 + 8 + len(js) + 8 + len(binary)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(binary), b"BIN\x00") + binary)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--size", type=int, default=2048)
    ap.add_argument("--quality", type=int, default=90)
    ap.add_argument("--yaw", type=float, default=0.0)
    ap.add_argument("--scale", default="")
    ap.add_argument("--brightness", type=float, default=1.0, help="scale the colour texture's brightness")
    ap.add_argument("--saturation", type=float, default=1.0, help="scale the colour texture's saturation")
    a = ap.parse_args()

    doc, binary = read_glb(a.src)
    if a.yaw or a.scale:
        # wrap the scene's root nodes in one that turns them about +Y and/or stretches them
        half = math.radians(a.yaw) / 2
        wrap = {"name": "fit", "rotation": [0.0, math.sin(half), 0.0, math.cos(half)]}
        if a.scale:
            wrap["scale"] = [float(v) for v in a.scale.split(",")]
        scene = doc["scenes"][doc.get("scene", 0)]
        wrap["children"] = scene["nodes"]
        doc["nodes"].append(wrap)
        scene["nodes"] = [len(doc["nodes"]) - 1]
    views = doc.get("bufferViews", [])
    replaced = {}
    # the colour (base colour) textures, the only ones --brightness and --saturation touch
    colour = set()
    for m in doc.get("materials", []):
        t = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if t is not None:
            colour.add(doc["textures"][t["index"]]["source"])
    for n, img in enumerate(doc.get("images", [])):
        if "bufferView" not in img:
            continue
        v = views[img["bufferView"]]
        raw = binary[v.get("byteOffset", 0): v.get("byteOffset", 0) + v["byteLength"]]
        im = Image.open(io.BytesIO(raw))
        before = im.size
        im = im.convert("RGB")  # Meshy maps carry no useful alpha
        if max(im.size) > a.size:
            im.thumbnail((a.size, a.size), Image.LANCZOS)
        if n in colour and (a.brightness != 1.0 or a.saturation != 1.0):
            im = ImageEnhance.Color(im).enhance(a.saturation)
            im = ImageEnhance.Brightness(im).enhance(a.brightness)
        out = io.BytesIO()
        im.save(out, "JPEG", quality=a.quality, optimize=True)
        replaced[img["bufferView"]] = out.getvalue()
        img["mimeType"] = "image/jpeg"
        print(f"  {img.get('name', 'image')}: {before} {len(raw) / 1e6:.1f} MB -> {im.size} {len(out.getvalue()) / 1e6:.1f} MB")

    # Repack every buffer view in order, 4-byte aligned.
    packed = bytearray()
    for i, v in enumerate(views):
        chunk = replaced.get(i)
        if chunk is None:
            chunk = binary[v.get("byteOffset", 0): v.get("byteOffset", 0) + v["byteLength"]]
        packed += b"\x00" * (-len(packed) % 4)
        v["byteOffset"] = len(packed)
        v["byteLength"] = len(chunk)
        packed += chunk
    doc["buffers"][0]["byteLength"] = len(packed)
    write_glb(a.dst, doc, bytes(packed))
    print(f"wrote {a.dst}")


if __name__ == "__main__":
    main()
