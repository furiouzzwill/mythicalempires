"""Make character-creator portraits from the character concept art.

For every concept image named <race>_<sex>_v<NN>_front.png (and its _back.png),
cuts the character out of the plain grey background and writes:

    assets/ui/portraits/<race>_<sex>_front.png   full body, transparent background
    assets/ui/portraits/<race>_<sex>_back.png    the back view, if there is one
    assets/ui/portraits/<race>_<sex>_face.png    128 x 128 head shot for the race list

The newest version number wins. Run from the repo root:

    python3 tools/make_portraits.py
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from make_class_icons import cut_out

ROOT = Path(__file__).resolve().parent.parent
CONCEPT = ROOT / "assets" / "concept"
OUT = ROOT / "assets" / "ui" / "portraits"
NAME = re.compile(r"^(?P<race>[a-z-]+)_(?P<sex>male|female)_v(?P<ver>\d+)_(?P<view>front|back)\.png$")
MAX_HEIGHT = 1100


def newest_views():
    found = {}
    for f in CONCEPT.glob("*.png"):
        m = NAME.match(f.name)
        if not m:
            continue
        key = (m["race"], m["sex"], m["view"])
        ver = int(m["ver"])
        if key not in found or ver > found[key][0]:
            found[key] = (ver, f)
    return {k: v[1] for k, v in found.items()}


def shrink(img: Image.Image) -> Image.Image:
    if img.height <= MAX_HEIGHT:
        return img
    s = MAX_HEIGHT / img.height
    return img.resize((int(img.width * s), MAX_HEIGHT), Image.LANCZOS)


def drop_floor_shadow(body: Image.Image) -> Image.Image:
    """Clear the pale grey shadow some images draw under the feet."""
    a = np.asarray(body).copy()
    h = a.shape[0]
    rgb = a[..., :3].astype(np.float32)
    lum = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    floor = np.zeros(lum.shape, dtype=bool)
    floor[int(h * 0.92):] = True
    pale = floor & (lum > 110) & (sat < 18) & (a[..., 3] > 0)
    # only pale patches that touch the empty background (a shadow), not highlights on a boot
    outside = ndimage.binary_dilation(a[..., 3] == 0, iterations=2)
    labels, n = ndimage.label(pale)
    for i in range(1, n + 1):
        part = labels == i
        if (part & outside).any():
            a[part, 3] = 0
    return Image.fromarray(a, "RGBA")


def face_from(body: Image.Image) -> Image.Image:
    """Square crop around the head: the top of the cut-out, centred on the head's pixels."""
    a = np.asarray(body.getchannel("A")) > 128
    rows = np.where(a.any(axis=1))[0]
    top, bottom = rows[0], rows[-1]
    height = bottom - top
    side = int(height * 0.17)
    band = a[top: top + int(height * 0.08)]
    xs = np.where(band.any(axis=0))[0]
    cx = int(xs.mean()) if len(xs) else body.width // 2
    x0 = max(0, cx - side // 2)
    y0 = max(0, top - int(side * 0.06))
    face = body.crop((x0, y0, x0 + side, y0 + side))
    bg = Image.new("RGBA", face.size, (26, 20, 15, 255))
    bg.alpha_composite(face)
    return bg.convert("RGB").resize((128, 128), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for (race, sex, view), path in sorted(newest_views().items()):
        body = shrink(drop_floor_shadow(cut_out(path)))
        # pad so every portrait has the same small margin around the body
        pad = int(body.height * 0.03)
        canvas = Image.new("RGBA", (body.width + pad * 2, body.height + pad * 2), (0, 0, 0, 0))
        canvas.alpha_composite(body, (pad, pad))
        dest = OUT / f"{race}_{sex}_{view}.png"
        canvas.save(dest, optimize=True)
        print(dest.relative_to(ROOT))
        if view == "front":
            face_dest = OUT / f"{race}_{sex}_face.png"
            face_from(body).save(face_dest, optimize=True)
            print(face_dest.relative_to(ROOT))


if __name__ == "__main__":
    main()
