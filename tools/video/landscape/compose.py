"""Cut the landscape Valoria build video (1920x1080, 30 fps) and mix its voiceover and music.

Each scene is encoded to its own file with the same settings, the files are joined with the concat demuxer,
and the sound (voice placed by the scene timings, music ducked under it) is added last.
    python3 compose.py [scene names to re-render ...]
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import pyloudnorm
import soundfile as sf
from scipy.signal import resample_poly

sys.path.insert(0, "/tmp/yl")
from script import CAPTION, LINES  # noqa: E402

D = Path("/tmp/yl")
SEG = D / "seg"
SEG.mkdir(exist_ok=True)
TXT = D / "txt"
TXT.mkdir(exist_ok=True)
F = Path("/home/claude/mythicalempires/assets/fonts")
TITLE, CINZEL, SANS = F / "CinzelDecorative-Bold.ttf", F / "Cinzel-Variable.ttf", F / "AlegreyaSans-Medium.ttf"
GOLD = "0xE2BD6B"
W, H, FPS = 1920, 1080, 30
ENC = ["-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS)]
LEN = json.load(open(D / "vo_lengths.json"))
TEST = "--test" in sys.argv
ONLY = set(a for a in sys.argv[1:] if a != "--test")

scenes = []   # (name, duration, maker)
placed = []   # (absolute time, line key)
clock = 0.0


def say(key, at):
    """Place a voice line `at` seconds into the scene being added; returns when it ends."""
    placed.append((clock + at, key))
    return at + LEN[key]


def add(name, dur, maker):
    global clock
    scenes.append((name, dur, maker))
    clock += dur


# ---------- drawing helpers ----------
_n = 0


def text(t, font, size, color, x, y, start=None, end=None, fade=0.35, border=0):
    """drawtext from a file (no escaping trouble), optionally faded in and out between start and end."""
    global _n
    _n += 1
    p = TXT / f"t{_n}.txt"
    p.write_text(t)
    alpha = ""
    if start is not None:
        alpha = (f":alpha='if(lt(t,{start}),0,if(lt(t,{start + fade}),(t-{start})/{fade},"
                 f"if(lt(t,{end - fade}),1,if(lt(t,{end}),({end}-t)/{fade},0))))'")
    b = f":borderw={border}:bordercolor=black@0.5" if border else ""
    return (f"drawtext=fontfile={font}:textfile={p}:fontsize={size}:fontcolor={color}:x={x}:y={y}"
            f":shadowx=0:shadowy=3:shadowcolor=black@0.55{b}{alpha}")


def lower_third(title, sub, start=0.0, end=99.0, sub2=None, switch=None):
    """Caption at the bottom left: a gold title and a white line under it (optionally changing at `switch`)."""
    out = [f"drawbox=x=84:y=878:w=5:h=118:color={GOLD}@0.9:t=fill:enable='between(t,{start},{end})'",
           text(title.upper(), CINZEL, 60, GOLD, 108, 872, start, end, border=2)]
    if sub2 is None:
        out.append(text(sub, SANS, 40, "white", 110, 952, start, end))
    else:
        out.append(text(sub, SANS, 40, "white", 110, 952, start, switch, 0.2))
        out.append(text(sub2, SANS, 40, "white", 110, 952, switch, end, 0.2))
    return out


def kb(n, z0=1.0, z1=1.05, pan=0.0, fx=0.5, fy=0.5):
    """Slow push-in on a still, centred on (fx, fy): one input picture, `n` frames out."""
    return (f"scale={W * 2}:{H * 2},zoompan=z='{z0}+({z1}-{z0})*on/{n}':d={n}:s={W}x{H}:fps={FPS}"
            f":x='max(0,min(iw-iw/zoom,{fx}*iw-iw/zoom/2+{pan}*on/{n}*iw/zoom))'"
            f":y='max(0,min(ih-ih/zoom,{fy}*ih-ih/zoom/2))'")


def ffmpeg(args, out):
    tmp = out.with_name(out.stem + ".tmp.mp4")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args, *ENC, "-an", str(tmp)], check=True)
    tmp.rename(out)


def still(img, overlays, z0=1.0, z1=1.05, pan=0.0):
    def make(out, dur):
        n = round(dur * FPS)
        fc = f"[0]{kb(n, z0, z1, pan)}[v];[v][1]overlay=0:0" + "".join("," + o for o in overlays) + ",format=yuv420p[o]"
        ffmpeg(["-i", str(D / img), "-i", str(D / "band.png"), "-filter_complex", fc, "-map", "[o]",
                "-frames:v", str(n)], out)
    return make


def pair(name, wipe_at, overlays, wipe=0.6, focus=(1.0, 1.04, 0.5, 0.5)):
    def make(out, dur):
        n = round(dur * FPS)
        z0, z1, fx, fy = focus
        fc = (f"[0]{kb(n, z0, z1, 0, fx, fy)}[b];[1]{kb(n, z0, z1, 0, fx, fy)}[a];"
              f"[b][a]xfade=transition=wipeleft:duration={wipe}:offset={wipe_at}[x];[x][2]overlay=0:0"
              + "".join("," + o for o in overlays) + ",format=yuv420p[o]")
        ffmpeg(["-i", str(D / f"{name}_0.png"), "-i", str(D / f"{name}_1.png"), "-i", str(D / "band.png"),
                "-filter_complex", fc, "-map", "[o]", "-frames:v", str(n)], out)
    return make


def clip(src, start, overlays, band=True):
    def make(out, dur):
        n = round(dur * FPS)
        if band:
            fc = "[0]fps=30[v];[v][1]overlay=0:0" + "".join("," + o for o in overlays) + ",format=yuv420p[o]"
            ffmpeg(["-ss", str(start), "-i", str(D / src), "-i", str(D / "band.png"), "-filter_complex", fc,
                    "-map", "[o]", "-frames:v", str(n)], out)
        else:
            fc = "[0]fps=30" + "".join("," + o for o in overlays) + ",format=yuv420p[o]"
            ffmpeg(["-ss", str(start), "-i", str(D / src), "-filter_complex", fc, "-map", "[o]",
                    "-frames:v", str(n)], out)
    return make


def card(switch2, switch3):
    def make(out, dur):
        n = round(dur * FPS)
        fc = (f"[0]loop=-1:1,trim=duration={dur},setpts=N/{FPS}/TB,fps={FPS}[c1];"
              f"[1]loop=-1:1,trim=duration={dur},setpts=N/{FPS}/TB,fps={FPS}[c2];"
              f"[2]loop=-1:1,trim=duration={dur},setpts=N/{FPS}/TB,fps={FPS}[c3];"
              f"[c1][c2]xfade=transition=fade:duration=0.35:offset={switch2}[c12];"
              f"[c12][c3]xfade=transition=fade:duration=0.35:offset={switch3 - 0.35},format=yuv420p[o]")
        ffmpeg(["-i", str(D / "card_1.png"), "-i", str(D / "card_2.png"), "-i", str(D / "card_3.png"),
                "-filter_complex", fc, "-map", "[o]", "-frames:v", str(n)], out)
    return make


def end_card(blur_at):
    def make(out, dur):
        n = round(dur * FPS)
        t0 = blur_at + 0.5
        over = [text("MYTHICAL EMPIRES", TITLE, 112, GOLD, "(w-text_w)/2", 215, t0, dur + 5, 0.6, border=3),
                text("Built with Claude  ·  Meshy  ·  ChatGPT  ·  Godot", SANS, 46, "white", "(w-text_w)/2", 375, t0 + 0.3, dur + 5, 0.6, border=2),
                text("SUBSCRIBE TO FOLLOW THE BUILD", CINZEL, 46, GOLD, "(w-text_w)/2", 462, t0 + 0.6, dur + 5, 0.6, border=2)]
        fc = (f"[0]split[s1][s2];[s1]{kb(n, 1.0, 1.06)}[a];"
              f"[s2]boxblur=20:2,eq=brightness=-0.3:saturation=0.75,{kb(n, 1.0, 1.06)}[b];"
              f"[a][b]xfade=transition=fade:duration=1.0:offset={blur_at}"
              + "".join("," + o for o in over) + ",format=yuv420p[o]")
        ffmpeg(["-i", str(D / "wide_1.png"), "-filter_complex", fc, "-map", "[o]", "-frames:v", str(n)], out)
    return make


# ---------- the timeline ----------
# 1. Opening: walking up the finished main street, with the title.
e = say("open", 0.5)
add("open", e + 0.4, clip("street.avi", 0.0, [
    "drawbox=x=0:y=160:w=iw:h=280:color=black@0.45:t=fill:enable='between(t,0.3,6.2)'",
    text("MYTHICAL EMPIRES", TITLE, 120, GOLD, "(w-text_w)/2", 190, 0.3, 6.2, 0.6, border=3),
    text("Building a fantasy MMO with AI  ·  Day 1: Valoria", SANS, 48, "white", "(w-text_w)/2", 345, 0.7, 6.2, 0.6, border=2),
], band=False))

# 2. The same walk in the blockout.
e = say("was", 0.3)
add("was", e + 0.55, clip("street_old.avi", 0.6, lower_third("When we started", "Claude’s Blender blockout", 0.4, e + 0.4)))

# 3. The whole blockout from the field road, then the blockout castle.
e = say("blockout", 0.3)
split = 6.2
add("blockout_a", split, still("wide_0.png", lower_third("The blockout", "built by Claude in Blender, playable from day one", 0.4, split), 1.0, 1.06))
e2 = say("how_a", e + 0.35 - split)
add("blockout_b", e2 + 0.5, still("castle_0.png", [], 1.0, 1.05))

# 4. How it works.
b = say("how_b", 0.4)
c0 = b + 0.3
c = say("how_c", c0)
d0 = c + 0.3
d = say("how_d", d0)
add("card", d + 0.7, card(c0 - 0.15, d0 - 0.15))

# 5. Before and after, piece by piece.
PAIRS = [
    ("well", "The well", "Meshy model"),
    ("props", "Barrels, crates & lamps", "Meshy models"),
    ("stall", "Market stalls", "Meshy stalls and sacks"),
    ("street", "The streets", "ChatGPT cobbles  ·  Meshy houses"),
    ("houses", "The houses", "three Meshy designs"),
    ("walls", "City walls & towers", "Meshy models"),
    ("gate", "The city gate", "Meshy gate  ·  ChatGPT grass & dirt"),
    ("trees", "The woods", "Meshy trees"),
]
FOCUS = {"trees": (1.55, 1.63, 0.52, 0.40)}  # the two trees are small in the wide shot
for key, title, after in PAIRS:
    e = say(key, 0.25)
    dur = max(e + 0.45, 3.2)
    wipe_at = 1.0
    add(key, dur, pair(key, wipe_at, lower_third(title, "BEFORE  ·  Claude’s Blender blockout", 0.15, dur + 1,
                                                  f"AFTER  ·  {after}", wipe_at + 0.3),
                        focus=FOCUS.get(key, (1.0, 1.04, 0.5, 0.5))))

# 6. The smithy: the blockout, then the Meshy shell cut open.
a = say("smithy_a", 0.3)
wipe_at = a + 0.1
b = say("smithy_b", wipe_at + 0.7)
add("smithy", b + 0.5, pair("smithy", wipe_at, lower_third("The smithy", "BEFORE  ·  Claude’s Blender blockout", 0.2, 99,
                                                             "AFTER  ·  Meshy shell, cut open by Claude", wipe_at + 0.3), 0.7))

# 7. Walking in.
e = say("walkin", 0.4)
add("walkin", e + 0.8, clip("smithy.avi", 1.5, lower_third("Walk-in smithy", "Forge, anvil, bellows, workbench & weapon rack: all Meshy", 0.3, 6.5)))

# 8. What's next, over the castle.
a = say("outro_a", 0.3)
b = say("outro_b", a + 0.35)
add("outro", b + 0.5, still("castle_1.png", [], 1.0, 1.06))

# 9. End card: the finished city from the field road, blurring into the title.
e = say("outro_c", 0.4)
add("end", e + 7.5, end_card(1.2))

total = clock
print(f"total {total:.1f} s, {len(scenes)} scenes")

# ---------- render the scenes ----------
files = []
for name, dur, make in scenes:
    out = SEG / f"{name}.mp4"
    if TEST and name not in ONLY:
        continue
    if not out.exists() or name in ONLY or "all" in ONLY:
        make(out, dur)
        print("scene", name, round(dur, 2))
    files.append(out)
if TEST:
    sys.exit(0)
(SEG / "list.txt").write_text("".join(f"file '{f}'\n" for f in files))
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(SEG / "list.txt"),
                "-c", "copy", str(D / "video_only.mp4")], check=True)

# ---------- sound ----------
SR = 48000
n = int((total + 0.5) * SR)
voice = np.zeros(n)
for at, key in placed:
    s, sr = sf.read(D / f"vo_{key}.wav")
    s = resample_poly(s, SR, sr)
    i = int(at * SR)
    voice[i:i + len(s)] += s[: n - i]
subprocess.run(["python3", str(D / "music.py"), str(total + 0.5), str(D / "music.wav")], check=True)
music, _ = sf.read(D / "music.wav")
music = music[:n]

meter = pyloudnorm.Meter(SR)
v_lufs = meter.integrated_loudness(voice)
m_lufs = meter.integrated_loudness(music)
# Music sits 19 LU under the voice while it speaks, 9 LU under when it doesn't, with smooth ducking.
talking = np.zeros(n)
for at, key in placed:
    i = int(at * SR)
    talking[max(i - int(0.25 * SR), 0): i + int((LEN[key] + 0.35) * SR)] = 1
k = int(0.6 * SR)
talking = np.convolve(talking, np.ones(k) / k, mode="same")
duck_db = -19 + 10 * (1 - talking)
music_gain = 10 ** ((v_lufs - m_lufs + duck_db) / 20)
mix = np.stack([voice, voice], 1) + music * music_gain[:, None]
gain = 10 ** ((-14.0 - meter.integrated_loudness(mix)) / 20)
mix *= gain
peak = np.abs(mix).max()
if peak > 0.89:  # keep the peaks under -1 dBFS with a soft knee
    mix = np.tanh(mix / 0.89) * 0.89
sf.write(D / "mix.wav", mix.astype(np.float32), SR)
print(f"voice {v_lufs:.1f} LUFS, music {m_lufs:.1f} LUFS, mix peak {np.abs(mix).max():.2f}, "
      f"final {meter.integrated_loudness(mix):.1f} LUFS")

subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(D / "video_only.mp4"), "-i", str(D / "mix.wav"),
                "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest",
                "-movflags", "+faststart", str(D / "valoria_build.mp4")], check=True)

# ---------- captions file for YouTube ----------
spoken = dict(LINES)


def ts(x):
    h, r = divmod(x, 3600)
    m, s = divmod(r, 60)
    return f"{int(h):02}:{int(m):02}:{int(s):02},{int(round((s % 1) * 1000)) % 1000:03}"


srt = []
for i, (at, key) in enumerate(sorted(placed), 1):
    words = CAPTION.get(key, spoken[key])
    srt.append(f"{i}\n{ts(at)} --> {ts(at + LEN[key])}\n{words}\n")
(D / "valoria_build.srt").write_text("\n".join(srt))
print("wrote", D / "valoria_build.mp4")

# ---------- chapters for the YouTube description ----------
CHAPTERS = {"open": "Valoria, then and now", "card": "How it works",
            "well": "Before & after", "smithy": "The walk-in smithy", "outro": "What's next"}
t = 0.0
lines = []
for name, dur, _ in scenes:
    if name in CHAPTERS:
        lines.append(f"{int(t // 60)}:{int(t % 60):02} {CHAPTERS[name]}")
    t += dur
(D / "chapters.txt").write_text("\n".join(lines) + "\n")
print("\n".join(lines))
