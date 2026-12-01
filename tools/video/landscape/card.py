"""Draw the "How it works" card in three stages (one more panel each), plus the lower-third shading."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

D = Path("/tmp/yl")
F = Path("/home/claude/mythicalempires/assets/fonts")
W, H = 1920, 1080
GOLD = (226, 189, 107)
WHITE = (244, 240, 230)
GREY = (196, 196, 204)


def font(name, size):
    return ImageFont.truetype(str(F / name), size)


CINZEL = "Cinzel-Variable.ttf"
SANS = "AlegreyaSans-Medium.ttf"
ITALIC = "AlegreyaSans-Italic.ttf"

bg = Image.open(D / "wide_1.png").convert("RGB").filter(ImageFilter.GaussianBlur(16))
bg = ImageEnhance.Brightness(bg).enhance(0.36)


def centered(d, x, y, text, f, fill):
    w = d.textlength(text, font=f)
    d.text((x - w / 2, y), text, font=f, fill=fill)


def check(d, x, y, s=22):
    d.line([(x, y + s * 0.55), (x + s * 0.38, y + s * 0.92), (x + s, y + s * 0.1)], fill=GOLD, width=5, joint="curve")


def panel(img, x, n, head, sub, body):
    y, pw, ph = 215, 500, 650
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([x, y, x + pw, y + ph], 22, fill=(14, 16, 24, 222), outline=GOLD + (150,), width=2)
    img.alpha_composite(layer)
    d = ImageDraw.Draw(img)
    d.ellipse([x + 28, y + 30, x + 84, y + 86], fill=GOLD)
    centered(d, x + 56, y + 36, str(n), font(CINZEL, 38), (20, 20, 28))
    d.text((x + 104, y + 30), head, font=font(CINZEL, 40 if len(head) < 12 else 35), fill=GOLD)
    d.text((x + 106, y + 80), sub, font=font(SANS, 33), fill=WHITE)
    body(img, d, x, y + 150)


def prompt_body(img, d, x, y):
    d.rounded_rectangle([x + 26, y, x + 474, y + 440], 14, fill=(6, 7, 11), outline=(90, 90, 104), width=1)
    d.text((x + 50, y + 22), "PROMPT", font=font(SANS, 24), fill=GOLD)
    lines = ["A medieval village well with a", "round stone base, a blue", "shingle roof and a wooden",
             "winch with a bucket. Stylized", "fantasy, game-ready, single", "object, no background."]
    for i, s in enumerate(lines):
        d.text((x + 50, y + 70 + i * 52), s, font=font(ITALIC, 33), fill=GREY)


def make_body(img, d, x, y):
    import numpy as np
    src = np.array(Image.open(D / "well_hero.png").convert("RGB")).astype(int)
    keyed = np.abs(src - src[5, 5]).sum(2) > 18  # cut the model out of its flat background
    rgba = np.dstack([src, keyed * 255]).astype("uint8")
    model = Image.fromarray(rgba, "RGBA").crop((110, 80, 790, 880)).resize((300, 353), Image.LANCZOS)
    img.alpha_composite(model, (x + 22, y + 2))
    tex = Image.open("/home/claude/mythicalempires/assets/textures/valoria/cobblestone_street_albedo.jpg").convert("RGB")
    tex = tex.resize((150, 150), Image.LANCZOS)
    d.rounded_rectangle([x + 324, y + 190, x + 480, y + 346], 6, fill=GOLD)
    img.paste(tex, (x + 327, y + 193))
    centered(d, x + 172, y + 380, "Meshy model", font(SANS, 30), WHITE)
    centered(d, x + 402, y + 380, "ChatGPT texture", font(SANS, 26), WHITE)
    centered(d, x + 402, y + 120, "or", font(ITALIC, 40), GREY)


def fit_body(img, d, x, y):
    shot = Image.open(D / "well_1.png").convert("RGB")
    sw, sh = shot.size
    cw, ch = 1100, 700  # the middle of the in-game shot, where the well stands
    box = (int(sw * WELL_X - cw / 2), int(sh * 0.5 - ch / 2))
    shot = shot.crop((box[0], box[1], box[0] + cw, box[1] + ch)).resize((452, 288), Image.LANCZOS)
    d.rounded_rectangle([x + 21, y - 3, x + 479, y + 291], 6, fill=GOLD)
    img.paste(shot, (x + 24, y))
    items = [("Size", 0, 0), ("Facing", 1, 0), ("Detail", 0, 1), ("Every copy", 1, 1)]
    for s, cx, cy in items:
        px, py = x + 40 + cx * 225, y + 330 + cy * 60
        check(d, px, py + 6)
        d.text((px + 36, py - 2), s, font=font(SANS, 32), fill=WHITE)


def arrow(d, x):
    y = 540
    d.polygon([(x - 14, y - 26), (x + 16, y), (x - 14, y + 26)], fill=GOLD)


WELL_X = 0.5
panels = [
    (130, 1, "CLAUDE", "writes the prompt", prompt_body),
    (710, 2, "MESHY / CHATGPT", "make the model or texture", make_body),
    (1290, 3, "CLAUDE", "fits it into the game", fit_body),
]
for stage in (1, 2, 3):
    img = bg.convert("RGBA")
    d = ImageDraw.Draw(img)
    centered(d, W / 2, 92, "HOW IT WORKS", font(CINZEL, 72), GOLD)
    for i, p in enumerate(panels[:stage]):
        panel(img, *p)
        if i:
            arrow(ImageDraw.Draw(img), p[0] - 40)
    img.convert("RGB").save(D / f"card_{stage}.png")

# Lower-third shading: clear at the top, darker toward the bottom-left where the captions sit.
band = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = band.load()
for yy in range(620, H):
    a = min(1.0, (yy - 620) / (900 - 620)) ** 1.2
    for xx in range(0, W):
        side = max(0.3, min(1.0, 1.45 - xx / (W * 0.85)))
        px[xx, yy] = (0, 0, 0, int(215 * a * side))
band.save(D / "band.png")
print("card and band done")
