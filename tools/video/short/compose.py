"""Cut the Valoria build Short (1080x1920, 30 fps) from the before/after renders and the walk-in clip."""
import subprocess
from pathlib import Path

D = Path("/tmp/yt")
FONTS = Path("/home/claude/mythicalempires/assets/fonts")
TITLE = FONTS / "CinzelDecorative-Bold.ttf"
CINZEL = FONTS / "Cinzel-Variable.ttf"
SANS = FONTS / "AlegreyaSans-Medium.ttf"
GOLD = "0xE2BD6B"
W, H, FPS = 1080, 1920, 30
SEGS = []


def esc(s: str) -> str:
    return s.replace("\\", "\\\\").replace(":", "\\:").replace("'", "’").replace(",", "\\,")


def text(t, font, size, color, y, start=None, end=None, border=4):
    en = f":enable='between(t,{start},{end})'" if start is not None else ""
    return (f"drawtext=fontfile={font}:text='{esc(t)}':fontsize={size}:fontcolor={color}"
            f":x=(w-text_w)/2:y={y}:borderw={border}:bordercolor=black@0.55:shadowx=0:shadowy=3:shadowcolor=black@0.5{en}")


def band(y, h, alpha=0.38):
    return f"drawbox=x=0:y={y}:w=iw:h={h}:color=black@{alpha}:t=fill"


def zoom(n_frames, z0=1.0, z1=1.045):
    return (f"scale={W*2}:{H*2},zoompan=z='{z0}+({z1}-{z0})*on/{n_frames}':d=1:s={W}x{H}:fps={FPS}"
            f":x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'")


def run(args):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], check=True)


def still(name, img, secs, overlays):
    n = int(secs * FPS)
    vf = ",".join([zoom(n), *overlays, "format=yuv420p"])
    out = D / f"seg_{name}.mp4"
    run(["-loop", "1", "-framerate", str(FPS), "-t", str(secs), "-i", str(img), "-vf", vf,
         "-frames:v", str(n), "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-r", str(FPS), str(out)])
    SEGS.append(out)


def pair(name, title, after_label, before_secs=1.0, wipe=0.45, after_secs=1.35):
    """The Blender stand-in, a wipe across to the finished version, with captions."""
    total = before_secs + wipe + after_secs
    n = int(total * FPS)
    b, a = D / f"{name}_0.png", D / f"{name}_1.png"
    cap_y = 1040
    over = [
        band(cap_y - 30, 250),
        text(title.upper(), CINZEL, 78, GOLD, cap_y),
        text("BEFORE  ·  Claude’s Blender blockout", SANS, 46, "white", cap_y + 120, 0, before_secs + wipe / 2),
        text(f"AFTER  ·  {after_label}", SANS, 46, "white", cap_y + 120, before_secs + wipe / 2, total),
    ]
    fc = (f"[0]{zoom(n)}[b];[1]{zoom(n)}[a];"
          f"[b][a]xfade=transition=wipeleft:duration={wipe}:offset={before_secs},"
          + ",".join(over) + ",format=yuv420p[v]")
    out = D / f"seg_{name}.mp4"
    run(["-loop", "1", "-framerate", str(FPS), "-t", str(total), "-i", str(b),
         "-loop", "1", "-framerate", str(FPS), "-t", str(total), "-i", str(a),
         "-filter_complex", fc, "-map", "[v]", "-frames:v", str(n),
         "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-r", str(FPS), str(out)])
    SEGS.append(out)


def clip(name, src, start, secs, overlays):
    vf = ",".join([f"scale={W}:{H}:flags=lanczos", "fps=30", *overlays, "format=yuv420p"])
    out = D / f"seg_{name}.mp4"
    run(["-ss", str(start), "-t", str(secs), "-i", str(src), "-vf", vf, "-an",
         "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-r", str(FPS), str(out)])
    SEGS.append(out)


# 1. hook
still("hook", D / "hook.png", 3.2, [
    band(190, 330, 0.42),
    text("I’M BUILDING", CINZEL, 64, "white", 225),
    text("A FANTASY MMO", TITLE, 96, GOLD, 300),
    text("with AI  ·  Day 1: the starting city", SANS, 50, "white", 430),
])
# 2. before / after
for name, title, label in [
    ("well", "The well", "Meshy model"),
    ("props", "Barrels, crates & lamps", "Meshy models"),
    ("stall", "Market stalls", "Meshy models"),
    ("street", "The streets", "ChatGPT cobbles \u00b7 Meshy houses"),
    ("houses", "Houses", "three Meshy designs"),
    ("walls", "City walls & towers", "Meshy models"),
    ("gate", "The city gate", "Meshy model"),
    ("trees", "The woods", "Meshy trees"),
    ("smithy", "The blacksmith", "Meshy, cut open by Claude"),
]:
    pair(name, title, label)
# 3. walk inside
clip("walkin", D / "smithy.mp4", 2.0, 9.8, [
    band(190, 220, 0.4),
    text("AND YOU CAN", CINZEL, 64, "white", 220),
    text("WALK INSIDE", TITLE, 96, GOLD, 295),
])
# 4. end card
still("end", D / "hook.png", 3.6, [
    "boxblur=12:2", band(0, H, 0.35),
    text("MYTHICAL EMPIRES", TITLE, 92, GOLD, 760),
    text("Built with Claude · Meshy · ChatGPT · Godot", SANS, 48, "white", 900),
    text("Follow the build", CINZEL, 60, "white", 1040),
])

lst = D / "segs.txt"
lst.write_text("".join(f"file '{p}'\n" for p in SEGS))
run(["-f", "concat", "-safe", "0", "-i", str(lst),
     "-f", "lavfi", "-t", "60", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
     "-shortest", "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
     "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", str(D / "valoria_short.mp4")])
print("wrote", D / "valoria_short.mp4")
