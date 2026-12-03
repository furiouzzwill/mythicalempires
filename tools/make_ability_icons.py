"""Turn ChatGPT ability pictures into action bar icons.

Name each picture after its ability's id (heroic_strike.png, charge.png, momentum.png... the
"Warrior ability icon prompts" doc lists them), then:

    python tools/make_ability_icons.py pictures/*.png

Each is cut to its middle square, scaled to 256 x 256 and saved as
assets/ui/icons/abilities/<id>.png, where the action bar picks it up (an ability without one
keeps its drawn symbol). Needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui" / "icons" / "abilities"
SIZE = 256


def main(paths):
    if not paths:
        print(__doc__)
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    for p in map(Path, paths):
        im = Image.open(p).convert("RGB")
        side = min(im.size)
        left = (im.width - side) // 2
        top = (im.height - side) // 2
        im = im.crop((left, top, left + side, top + side)).resize((SIZE, SIZE), Image.LANCZOS)
        dst = OUT / (p.stem.lower().replace(" ", "_") + ".png")
        im.save(dst, optimize=True)
        print(f"{p.name} -> {dst.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
