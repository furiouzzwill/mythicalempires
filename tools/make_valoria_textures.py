"""Make Valoria's tiling material textures (colour + normal map) with no outside images.

Every texture tiles seamlessly and is painted to match the Valoria concept art:
cream-white castle stone over a grey base, cobbled streets, white plaster with dark
timber, blue slate roofs, warm wood, iron, royal-blue cloth, grass and dirt paths.

Run from the repo root:

    python3 tools/make_valoria_textures.py

Writes assets/textures/valoria/<name>_albedo.jpg and <name>_normal.jpg (1024 x 1024).
Godot maps them onto the Blender-made kit by material name (scripts/world/material_library.gd).
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "textures" / "valoria"
N = 1024
RNG = np.random.default_rng(1234)


# ------------------------------------------------------------------ building blocks

def noise(scale: float, octaves: int = 4, n: int = N) -> np.ndarray:
    """Tileable fractal noise in 0..1, made by filtering white noise in frequency space."""
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    total = np.zeros((n, n))
    amp, freq = 1.0, 1.0 / scale
    for _ in range(octaves):
        spectrum = np.fft.fft2(RNG.standard_normal((n, n)))
        band = np.exp(-((f / freq) ** 2))
        total += amp * np.real(np.fft.ifft2(spectrum * band))
        amp *= 0.5
        freq *= 2.0
    total -= total.min()
    return total / max(total.max(), 1e-9)


def stretch_noise(sx: float, sy: float, octaves: int = 4) -> np.ndarray:
    """Tileable noise stretched along one axis (wood grain, fabric)."""
    fx = np.fft.fftfreq(N)[:, None]
    fy = np.fft.fftfreq(N)[None, :]
    total = np.zeros((N, N))
    amp = 1.0
    ax, ay = 1.0 / sx, 1.0 / sy
    for _ in range(octaves):
        spectrum = np.fft.fft2(RNG.standard_normal((N, N)))
        band = np.exp(-((fx / ax) ** 2 + (fy / ay) ** 2))
        total += amp * np.real(np.fft.ifft2(spectrum * band))
        amp *= 0.5
        ax *= 2.0
        ay *= 2.0
    total -= total.min()
    return total / max(total.max(), 1e-9)


def colorize(t: np.ndarray, stops) -> np.ndarray:
    """Map 0..1 values through colour stops [(pos, (r,g,b)), ...] to an RGB float image."""
    pos = np.array([s[0] for s in stops])
    cols = np.array([s[1] for s in stops], dtype=np.float64)
    out = np.zeros(t.shape + (3,))
    for c in range(3):
        out[..., c] = np.interp(t, pos, cols[:, c])
    return out


def normal_from_height(h: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nz = np.ones_like(h)
    length = np.sqrt(dx * dx + dy * dy + nz * nz)
    # OpenGL-style normal map (green up), which is what Godot expects
    return np.stack([(-dx / length) * 0.5 + 0.5, (dy / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)


def blocks(rows: int, min_w: float, max_w: float, mortar: float, bevel: float):
    """Running-bond block pattern. Returns (height 0..1, per-block random id 0..1, mortar mask)."""
    y = np.arange(N)[:, None] / N
    x = np.arange(N)[None, :] / N
    row_h = 1.0 / rows
    height = np.zeros((N, N))
    block_id = np.zeros((N, N))
    mortar_mask = np.zeros((N, N))
    for r in range(rows):
        y0 = r * row_h
        in_row = (y >= y0) & (y < y0 + row_h)
        # widths for this row that add up to exactly 1 so the texture tiles
        widths = []
        while sum(widths) < 1.0:
            widths.append(RNG.uniform(min_w, max_w))
        widths = np.array(widths) / sum(widths)
        start = RNG.uniform(0, 1)
        edges = (start + np.concatenate([[0], np.cumsum(widths)])) % 1.0
        for i in range(len(widths)):
            a, w = edges[i], widths[i]
            xr = (x - a) % 1.0
            in_block = in_row & (xr < w)
            # distance to the block's nearest edge, for a bevelled rise
            dx = np.minimum(xr, w - xr)
            dy = np.minimum(y - y0, y0 + row_h - y)
            d = np.minimum(dx * 1.0, dy)
            rise = np.clip((d - mortar) / bevel, 0, 1)
            height = np.where(in_block, rise, height)
            block_id = np.where(in_block, RNG.uniform(), block_id)
            mortar_mask = np.where(in_block, (d < mortar).astype(float), mortar_mask)
    return height, block_id, mortar_mask


def cells(count: int, jitter: float = 0.8):
    """Tileable Voronoi cells. Returns (distance to the cell edge 0..1, cell id 0..1)."""
    g = int(np.sqrt(count))
    pts = []
    for i in range(g):
        for j in range(g):
            pts.append(((i + 0.5 + RNG.uniform(-jitter, jitter) / 2) / g, (j + 0.5 + RNG.uniform(-jitter, jitter) / 2) / g))
    pts = np.array(pts) % 1.0
    ids = RNG.uniform(size=len(pts))
    y = (np.arange(N)[:, None] + 0.5) / N
    x = (np.arange(N)[None, :] + 0.5) / N
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    owner = np.zeros((N, N))
    for k, (px, py) in enumerate(pts):
        ddx = np.abs(x - px)
        ddx = np.minimum(ddx, 1 - ddx)
        ddy = np.abs(y - py)
        ddy = np.minimum(ddy, 1 - ddy)
        d = np.sqrt(ddx * ddx + ddy * ddy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        owner = np.where(closer, ids[k], owner)
        d1 = np.where(closer, d, d1)
    edge = (d2 - d1) * g
    return np.clip(edge, 0, 1), owner


def save(name: str, rgb: np.ndarray, normal: np.ndarray):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(OUT / f"{name}_albedo.jpg", quality=90)
    Image.fromarray((np.clip(normal, 0, 1) * 255).astype(np.uint8)).save(OUT / f"{name}_normal.jpg", quality=93)
    print(name)


def tint(rgb, amount):
    return rgb * amount[..., None]


# ------------------------------------------------------------------ the materials

def stone_white():
    h, bid, mortar = blocks(rows=5, min_w=0.16, max_w=0.3, mortar=0.004, bevel=0.012)
    grain = noise(30, 5)
    base = colorize(bid * 0.6 + grain * 0.4, [(0, (0.74, 0.70, 0.63)), (0.5, (0.85, 0.82, 0.75)), (1, (0.93, 0.90, 0.84))])
    base = tint(base, 0.88 + 0.12 * noise(80, 3))
    mortar_col = np.array([0.55, 0.52, 0.47])
    rgb = base * (1 - mortar[..., None]) + mortar_col * mortar[..., None]
    rgb *= (0.86 + 0.14 * h)[..., None]
    height = h * 0.8 + grain * 0.2
    save("stone_white", rgb, normal_from_height(height, 14))


def stone_grey():
    h, bid, mortar = blocks(rows=4, min_w=0.2, max_w=0.36, mortar=0.005, bevel=0.02)
    grain = noise(18, 5)
    base = colorize(bid * 0.5 + grain * 0.5, [(0, (0.36, 0.36, 0.35)), (0.5, (0.50, 0.49, 0.47)), (1, (0.62, 0.60, 0.57))])
    moss = noise(90, 3)
    base = base * (1 - 0.25 * np.clip((moss - 0.6) * 3, 0, 1))[..., None] + np.array([0.18, 0.22, 0.12]) * 0.25 * np.clip((moss - 0.6) * 3, 0, 1)[..., None]
    rgb = base * (1 - mortar[..., None]) + np.array([0.27, 0.26, 0.24]) * mortar[..., None]
    rgb *= (0.8 + 0.2 * h)[..., None]
    save("stone_grey", rgb, normal_from_height(h * 0.7 + grain * 0.3, 16))


def cobblestone():
    edge, cid = cells(256, 0.85)
    dome = np.clip(edge * 2.6, 0, 1) ** 0.5
    grain = noise(10, 4)
    base = colorize(cid * 0.6 + grain * 0.4, [(0, (0.36, 0.33, 0.29)), (0.4, (0.50, 0.46, 0.40)), (0.75, (0.60, 0.55, 0.47)), (1, (0.68, 0.62, 0.52))])
    gaps = np.clip(1 - edge * 11, 0, 1)
    rgb = base * (0.78 + 0.22 * dome)[..., None]
    rgb = rgb * (1 - 0.55 * gaps[..., None]) + np.array([0.22, 0.19, 0.15]) * 0.55 * gaps[..., None]
    save("cobblestone", rgb, normal_from_height(dome * 0.8 + grain * 0.2, 12))


def plaster():
    n1 = noise(60, 5)
    n2 = noise(6, 3)
    stain = np.clip((noise(160, 2) - 0.55) * 2.5, 0, 1)
    rgb = colorize(n1 * 0.7 + n2 * 0.3, [(0, (0.82, 0.79, 0.72)), (1, (0.95, 0.93, 0.88))])
    rgb = rgb * (1 - 0.18 * stain[..., None]) + np.array([0.62, 0.55, 0.45]) * 0.18 * stain[..., None]
    save("plaster", rgb, normal_from_height(n2 * 0.6 + n1 * 0.4, 6))


def timber():
    grain = stretch_noise(400, 6, 5)
    knots = noise(40, 2)
    t = grain * 0.8 + knots * 0.2
    rgb = colorize(t, [(0, (0.12, 0.08, 0.05)), (0.5, (0.22, 0.15, 0.10)), (1, (0.33, 0.23, 0.15))])
    save("timber", rgb, normal_from_height(grain, 10))


def planks(name="planks", palette=((0.33, 0.22, 0.13), (0.48, 0.33, 0.20), (0.60, 0.44, 0.28))):
    grain = stretch_noise(300, 5, 5)
    boards = 6
    x = np.arange(N)[None, :] / N
    board_id = np.floor(x * boards)
    seam = np.clip(1 - np.abs(((x * boards) % 1) - 0.5) * 2 * 40 + 38, 0, 1)
    seam = (((x * boards) % 1) < 0.012) | (((x * boards) % 1) > 0.988)
    shade = (np.sin(board_id * 12.9898) * 43758.5453) % 1
    rgb = colorize(grain, [(0, palette[0]), (0.5, palette[1]), (1, palette[2])])
    rgb = rgb * (0.82 + 0.18 * shade)[..., None]
    rgb = np.where(seam[..., None], rgb * 0.35, rgb)
    h = grain * 0.5 + (~seam) * 0.5
    save(name, rgb, normal_from_height(h.astype(float), 9))


def slate_blue():
    rows = 14
    y = np.arange(N)[:, None] / N
    x = np.arange(N)[None, :] / N
    row = np.floor(y * rows)
    within = (y * rows) % 1
    cols = 10
    offset = (row % 2) * 0.5 / cols
    tile_x = ((x + offset) * cols) % 1
    tile_id = np.floor((x + offset) * cols) + row * 37
    rnd = (np.sin(tile_id * 12.9898) * 43758.5453) % 1
    edge_x = np.minimum(tile_x, 1 - tile_x)
    gap = (edge_x < 0.025)
    overlap = within  # each row darkens toward the row above it
    grain = noise(10, 3)
    base = colorize(rnd * 0.6 + grain * 0.4, [(0, (0.13, 0.17, 0.30)), (0.5, (0.20, 0.27, 0.46)), (1, (0.30, 0.38, 0.58))])
    rgb = base * (0.6 + 0.4 * overlap)[..., None]
    rgb = np.where(gap[..., None], rgb * 0.35, rgb)
    h = overlap * 0.8 + grain * 0.2 - gap * 0.5
    save("slate_blue", rgb, normal_from_height(h, 12))


def iron():
    n = noise(8, 4)
    rust = np.clip((noise(70, 3) - 0.62) * 3, 0, 1)
    rgb = colorize(n, [(0, (0.10, 0.10, 0.11)), (1, (0.24, 0.24, 0.25))])
    rgb = rgb * (1 - 0.5 * rust[..., None]) + np.array([0.30, 0.16, 0.08]) * 0.5 * rust[..., None]
    save("iron", rgb, normal_from_height(n, 4))


def cloth(name, dark, light):
    weave_x = 0.5 + 0.5 * np.sin(np.arange(N)[None, :] / N * np.pi * 2 * 220)
    weave_y = 0.5 + 0.5 * np.sin(np.arange(N)[:, None] / N * np.pi * 2 * 220)
    weave = (weave_x * weave_y)
    n = noise(50, 3)
    rgb = colorize(n * 0.7 + weave * 0.3, [(0, dark), (1, light)])
    save(name, rgb, normal_from_height(weave * 0.6 + n * 0.4, 3))


def grass():
    big = noise(120, 3)
    mid = noise(20, 4)
    blades = noise(2.5, 2)
    t = big * 0.45 + mid * 0.35 + blades * 0.2
    rgb = colorize(t, [(0, (0.16, 0.23, 0.07)), (0.35, (0.25, 0.36, 0.11)), (0.7, (0.38, 0.47, 0.17)), (1, (0.55, 0.56, 0.26))])
    dry = np.clip((noise(200, 2) - 0.6) * 2.5, 0, 1)
    rgb = rgb * (1 - 0.35 * dry[..., None]) + np.array([0.55, 0.50, 0.28]) * 0.35 * dry[..., None]
    save("grass", rgb, normal_from_height(blades * 0.7 + mid * 0.3, 8))


def dirt():
    big = noise(90, 3)
    fine = noise(5, 3)
    edge, cid = cells(400, 1.0)
    pebbles = np.clip(edge * 3 - 1.6, 0, 1) * (cid > 0.7)
    t = big * 0.6 + fine * 0.4
    rgb = colorize(t, [(0, (0.26, 0.19, 0.12)), (0.5, (0.42, 0.32, 0.21)), (1, (0.56, 0.45, 0.31))])
    rgb = rgb * (1 - pebbles[..., None] * 0.4) + np.array([0.6, 0.57, 0.52]) * pebbles[..., None] * 0.4
    save("dirt", rgb, normal_from_height(fine * 0.5 + pebbles * 0.5 + big * 0.2, 10))


def bark():
    grain = stretch_noise(500, 10, 5)
    cracks = np.clip((stretch_noise(300, 18, 3) - 0.62) * 4, 0, 1)
    rgb = colorize(grain, [(0, (0.14, 0.10, 0.07)), (1, (0.34, 0.27, 0.20))]) * (1 - 0.6 * cracks[..., None])
    save("bark", rgb, normal_from_height(grain - cracks, 14))


def leaves():
    big = noise(40, 3)
    edge, cid = cells(576, 1.0)
    leaf = np.clip(edge * 2.5, 0, 1)
    rgb = colorize(cid * 0.6 + big * 0.4, [(0, (0.10, 0.20, 0.06)), (0.5, (0.18, 0.33, 0.09)), (1, (0.33, 0.45, 0.14))])
    rgb = rgb * (0.55 + 0.45 * leaf)[..., None]
    save("leaves", rgb, normal_from_height(leaf, 10))


def rock():
    big = noise(70, 4)
    fine = noise(6, 3)
    cracks = np.clip((noise(25, 3) - 0.62) * 5, 0, 1)
    t = big * 0.6 + fine * 0.4
    rgb = colorize(t, [(0, (0.30, 0.30, 0.29)), (0.5, (0.47, 0.46, 0.43)), (1, (0.62, 0.60, 0.56))])
    lichen = np.clip((noise(40, 3) - 0.66) * 4, 0, 1)
    rgb = rgb * (1 - 0.4 * cracks[..., None])
    rgb = rgb * (1 - 0.35 * lichen[..., None]) + np.array([0.45, 0.5, 0.3]) * 0.35 * lichen[..., None]
    save("rock", rgb, normal_from_height(big * 0.5 + fine * 0.3 - cracks * 0.3, 14))


def thatch():
    grain = stretch_noise(4, 260, 4)
    rgb = colorize(grain, [(0, (0.33, 0.26, 0.13)), (0.6, (0.58, 0.47, 0.25)), (1, (0.74, 0.64, 0.38))])
    save("thatch", rgb, normal_from_height(grain, 10))


def tufts():
    """Grass and wildflower tufts with see-through gaps, drawn on crossed cards in the fields."""
    from PIL import ImageDraw
    rnd = np.random.default_rng(77)
    for name, flowers in (("grass_tuft", False), ("flower_tuft", True)):
        size = 256
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        for i in range(46):
            base_x = size / 2 + rnd.normal(0, size * 0.16)
            lean = rnd.normal(0, size * 0.18)
            h = rnd.uniform(0.45, 0.95) * size
            w = rnd.uniform(3, 7)
            tip = (base_x + lean, size - h)
            shade = rnd.uniform(0.75, 1.15)
            col = (int(70 * shade), int(105 * shade), int(32 * shade), 255)
            d.polygon([(base_x - w, size), (base_x + w, size), tip], fill=col)
        if flowers:
            palette = [(240, 240, 230), (250, 215, 80), (120, 140, 240), (200, 120, 220)]
            for i in range(14):
                x = rnd.uniform(size * 0.15, size * 0.85)
                y = rnd.uniform(size * 0.15, size * 0.6)
                c = palette[rnd.integers(0, len(palette))]
                r = rnd.uniform(5, 9)
                d.ellipse((x - r, y - r, x + r, y + r), fill=c + (255,))
                d.ellipse((x - r * 0.35, y - r * 0.35, x + r * 0.35, y + r * 0.35), fill=(240, 200, 60, 255))
        OUT.mkdir(parents=True, exist_ok=True)
        img.save(OUT / f"{name}.png")
        print(name)


if __name__ == "__main__":
    stone_white()
    stone_grey()
    cobblestone()
    plaster()
    timber()
    planks()
    planks("paint_blue", ((0.07, 0.12, 0.30), (0.12, 0.20, 0.44), (0.20, 0.30, 0.56)))
    slate_blue()
    iron()
    cloth("cloth_blue", (0.06, 0.10, 0.32), (0.13, 0.22, 0.55))
    cloth("cloth_cream", (0.72, 0.66, 0.54), (0.90, 0.85, 0.74))
    cloth("cloth_red", (0.32, 0.06, 0.05), (0.55, 0.12, 0.08))
    grass()
    dirt()
    bark()
    leaves()
    thatch()
    rock()
    tufts()
