#!/usr/bin/env python3
"""Turn a picture of a surface (Will makes them in ChatGPT) into a game texture: it's made to
tile without a seam, shrunk, and given a normal map drawn from its own shading, so light
catches its bumps and cracks.

    python3 tools/make_texture.py in.png assets/textures/thalindor/brick [--blend 0.06]
        [--axis both|v|h] [--normal 5] [--size 1024]

writes <prefix>_albedo.jpg and <prefix>_normal.jpg.

Tiling: the strip just past the right (and bottom) edge is cross-faded into the left (and
top) edge, then cut off, so the far edge runs straight on into the near one. --blend is that
strip's width as a share of the picture: small (0.04-0.08) for patterns like bricks or
knotwork, so they don't ghost, larger (0.15) for rock or snow. --axis v tiles only up and
down (a carpet runner whose borders sit at its sides).
"""
import argparse

import numpy as np
from PIL import Image, ImageFilter


def _smooth(n: int) -> np.ndarray:
    t = np.linspace(0.0, 1.0, n)
    return t * t * (3 - 2 * t)


def tile(img: np.ndarray, blend: float, axis: str) -> np.ndarray:
    out = img
    if axis in ("both", "h"):
        w = out.shape[1]
        b = max(2, int(w * blend))
        crop = out[:, : w - b].copy()
        band = out[:, w - b :]
        s = _smooth(b)[None, :, None]
        crop[:, :b] = band * (1 - s) + crop[:, :b] * s
        out = crop
    if axis in ("both", "v"):
        h = out.shape[0]
        b = max(2, int(h * blend))
        crop = out[: h - b].copy()
        band = out[h - b :]
        s = _smooth(b)[:, None, None]
        crop[:b] = band * (1 - s) + crop[:b] * s
        out = crop
    return out


def normal_map(rgb: Image.Image, strength: float) -> Image.Image:
    lum = np.asarray(rgb.convert("L").filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255.0
    gx = (np.roll(lum, -1, 1) - np.roll(lum, 1, 1)) * 0.5
    gy = (np.roll(lum, -1, 0) - np.roll(lum, 1, 0)) * 0.5
    n = np.dstack([-gx * strength, gy * strength, np.ones_like(lum)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("prefix")
    ap.add_argument("--blend", type=float, default=0.06)
    ap.add_argument("--axis", default="both", choices=["both", "v", "h"])
    ap.add_argument("--normal", type=float, default=5.0)
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args()
    img = np.asarray(Image.open(a.src).convert("RGB")).astype(np.float32)
    img = tile(img, a.blend, a.axis)
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    w, h = out.size
    k = a.size / max(w, h)
    out = out.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    out.save(a.prefix + "_albedo.jpg", quality=90)
    normal_map(out, a.normal).save(a.prefix + "_normal.jpg", quality=90)
    print("wrote", a.prefix + "_albedo.jpg", out.size)


if __name__ == "__main__":
    main()
