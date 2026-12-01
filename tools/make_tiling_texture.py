"""Turn a flat, top-down texture image (from ChatGPT or a photo) into a game texture set.

- Evens out the colours across the wrap edges so it repeats without a visible seam
  (a gradient correction near the edges, no blending of two images, so no ghost stones).
- Writes <name>_albedo.jpg and a <name>_normal.jpg worked out from the image's light and
  dark areas (dark joints sink, light stones rise), into assets/textures/valoria/.

    python tools/make_tiling_texture.py picture.png cobblestone_street [--size 1024] [--strength 6]
        [--rotate 90] [--light-joints]

--rotate turns the picture first (degrees anticlockwise), e.g. so boards run along the image's width.
--light-joints is for light mortar between dark stones: the joints sink instead of rising.

Then point a material at it in scripts/world/material_library.gd ("tex": "cobblestone_street").
Needs numpy and Pillow.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "textures" / "valoria"


def blur1d(a: np.ndarray, radius: int, axis: int) -> np.ndarray:
    """Box blur along one axis, wrapping around."""
    out = np.zeros_like(a)
    for k in range(-radius, radius + 1):
        out += np.roll(a, k, axis=axis)
    return out / (2 * radius + 1)


def fix_seams(img: np.ndarray, band: int) -> np.ndarray:
    """Spread the colour difference across each wrap edge over a band, so edge pixels match."""
    out = img.copy()
    h, w, _ = img.shape
    ramp = np.clip(1.0 - np.arange(band) / band, 0, 1) ** 2  # 1 at the edge, 0 inside
    # left/right
    d = blur1d(img[:, -1] - img[:, 0], 6, axis=0)  # per row, smoothed down the column
    out[:, :band] += d[:, None, :] * 0.5 * ramp[None, :, None]
    out[:, -band:] -= d[:, None, :] * 0.5 * ramp[::-1][None, :, None]
    # top/bottom
    d = blur1d(out[-1] - out[0], 6, axis=0)
    out[:band] += d[None, :, :] * 0.5 * ramp[:, None, None]
    out[-band:] -= d[None, :, :] * 0.5 * ramp[::-1][:, None, None]
    return np.clip(out, 0, 255)


def normal_from_height(hm: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(hm, -1, axis=1) - np.roll(hm, 1, axis=1)) * strength
    dy = (np.roll(hm, -1, axis=0) - np.roll(hm, 1, axis=0)) * strength
    nz = np.ones_like(hm)
    length = np.sqrt(dx * dx + dy * dy + nz * nz)
    # OpenGL-style (green up), which Godot expects
    return np.stack([(-dx / length) * 0.5 + 0.5, (dy / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)


def wrap_blur(img: Image.Image, sigma: float) -> np.ndarray:
    """Gaussian blur done in frequency space, so it wraps round the edges (the normal map tiles too)."""
    a = np.asarray(img).astype(float)
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    g = np.exp(-2.0 * (np.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("name")
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--strength", type=float, default=6.0, help="how deep the normal map reads")
    ap.add_argument("--rotate", type=int, default=0, help="turn the picture first (degrees anticlockwise)")
    ap.add_argument("--light-joints", action="store_true", help="light mortar between darker stones")
    a = ap.parse_args()

    src = Image.open(a.src).convert("RGB")
    if a.rotate:
        src = src.rotate(a.rotate, expand=True)
    img = np.asarray(src).astype(float)
    img = fix_seams(img, band=max(8, img.shape[1] // 24))
    albedo = Image.fromarray(img.astype(np.uint8)).resize((a.size, a.size), Image.LANCZOS)
    OUT.mkdir(parents=True, exist_ok=True)
    albedo.save(OUT / f"{a.name}_albedo.jpg", quality=92)

    lum = albedo.convert("L")
    fine = wrap_blur(lum, 1.2) / 255.0
    broad = wrap_blur(lum, a.size / 160) / 255.0  # rounded stone tops, sunken joints
    if a.light_joints:
        broad = 1.0 - broad
    height = 0.45 * fine + 0.55 * broad
    height = (height - height.min()) / max(1e-6, height.max() - height.min())
    normal = normal_from_height(height, a.strength)
    Image.fromarray((normal * 255).astype(np.uint8)).save(OUT / f"{a.name}_normal.jpg", quality=95)
    print(f"wrote {a.name}_albedo.jpg and {a.name}_normal.jpg ({a.size}px) to {OUT}")


if __name__ == "__main__":
    main()
