"""Make the class icons for the character creator from the weapon concept art.

Cuts each weapon out of its plain grey background, turns it diagonal and lays it
on a dark glow in the class colour. Run from the repo root:

    python3 tools/make_class_icons.py

Writes assets/ui/icons/class_<id>.png (256 x 256).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
CONCEPT = ROOT / "assets" / "concept"
OUT = ROOT / "assets" / "ui" / "icons"
SIZE = 256

# class id: (weapon image, glow colour, how far to turn it, how much of the icon it fills)
CLASSES = {
    "warrior": ("valoria_sword_v01.png", (192, 57, 43), -45, 0.9),
    "mage": ("valoria_staff_v01.png", (61, 123, 224), -45, 0.9),
    "ranger": ("valoria_bow_v01.png", (63, 154, 74), -40, 0.86),
}


def cut_out(path: Path) -> Image.Image:
    """Return the weapon with its grey background made transparent."""
    img = Image.open(path).convert("RGB")
    a = np.asarray(img).astype(np.int32)
    h, w, _ = a.shape
    border = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
    bg = np.median(border, axis=0)
    dist = np.sqrt(((a - bg) ** 2).sum(axis=2))
    near = dist < 26
    labels, count = ndimage.label(near)
    edge_labels = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])))
    sizes = ndimage.sum(near, labels, range(count + 1))
    # background: grey regions that touch the edge, or big enclosed ones (inside a bow)
    keep = [i for i in range(1, count + 1) if i in edge_labels or sizes[i] > 4000]
    background = np.isin(labels, keep)
    # close only tiny holes in the weapon, then soften the cut edge a little
    weapon = ~background
    holes = ndimage.binary_fill_holes(weapon) & ~weapon
    hl, hn = ndimage.label(holes)
    if hn:
        hs = ndimage.sum(holes, hl, range(hn + 1))
        weapon |= np.isin(hl, [i for i in range(1, hn + 1) if hs[i] < 400])
    alpha = Image.fromarray((weapon * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    out = img.convert("RGBA")
    out.putalpha(alpha)
    return out.crop(out.getbbox())


def glow_background(color) -> Image.Image:
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    r = np.sqrt((x - SIZE / 2) ** 2 + (y - SIZE / 2) ** 2) / (SIZE / 2)
    t = np.clip(1.0 - r, 0, 1) ** 1.6
    base = np.array([14, 11, 9], dtype=np.float32)
    col = np.array(color, dtype=np.float32) * 0.55
    rgb = base + (col - base) * t[..., None]
    return Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")


def make_icon(cls_id: str, file: str, color, turn: float, fill: float) -> Path:
    weapon = cut_out(CONCEPT / file).rotate(turn, resample=Image.BICUBIC, expand=True)
    weapon = weapon.crop(weapon.getbbox())
    scale = (SIZE * fill) / max(weapon.size)
    weapon = weapon.resize((max(1, int(weapon.width * scale)), max(1, int(weapon.height * scale))), Image.LANCZOS)
    icon = glow_background(color)
    shadow = Image.new("RGBA", weapon.size, (0, 0, 0, 0))
    shadow.putalpha(weapon.getchannel("A").point(lambda v: int(v * 0.6)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(6))
    ox, oy = (SIZE - weapon.width) // 2, (SIZE - weapon.height) // 2
    icon.alpha_composite(shadow, (ox + 4, oy + 6))
    icon.alpha_composite(weapon, (ox, oy))
    OUT.mkdir(parents=True, exist_ok=True)
    dest = OUT / f"class_{cls_id}.png"
    icon.convert("RGB").save(dest)
    return dest


if __name__ == "__main__":
    for cid, (file, color, turn, fill) in CLASSES.items():
        if not (CONCEPT / file).exists():
            sys.exit(f"missing concept art: {file}")
        print(make_icon(cid, file, color, turn, fill))
