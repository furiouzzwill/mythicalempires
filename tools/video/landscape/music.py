"""A soft fantasy music bed for under the voiceover: a slow D-minor pad, a quiet harp-like arpeggio and a low root.

    python3 music.py <seconds> out.wav
"""
import sys
import numpy as np
import soundfile as sf

SR = 48000
secs = float(sys.argv[1])
out = sys.argv[2]
n = int(secs * SR)
t = np.arange(n) / SR
rng = np.random.default_rng(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


# D minor: i - VI - III - VII, five seconds a chord, as (bass root, pad notes, arpeggio notes) in MIDI numbers.
CHORDS = [
    (38, [50, 53, 57, 62], [62, 65, 69, 74, 69, 65]),        # Dm
    (34, [50, 53, 58, 62], [62, 65, 70, 74, 70, 65]),        # Bb
    (41, [53, 57, 60, 65], [65, 69, 72, 77, 72, 69]),        # F
    (36, [52, 55, 60, 64], [64, 67, 72, 76, 72, 67]),        # C
]
BAR = 5.0
STEP = BAR / 8  # arpeggio note spacing


def tone(f, dur, harmonics=6, roll=1.6, detune=0.0):
    """A warm additive tone (both channels slightly detuned for width)."""
    m = int(dur * SR)
    tt = np.arange(m) / SR
    vib = 1 + 0.0018 * np.sin(2 * np.pi * 4.6 * tt + rng.uniform(0, 6))
    left = np.zeros(m)
    right = np.zeros(m)
    for h in range(1, harmonics + 1):
        a = 1 / h ** roll
        ph = rng.uniform(0, 2 * np.pi)
        left += a * np.sin(2 * np.pi * f * h * (1 - detune) * tt * vib + ph)
        right += a * np.sin(2 * np.pi * f * h * (1 + detune) * tt * vib + ph)
    return np.stack([left, right], 1)


def env(m, attack, release):
    e = np.ones(m)
    a, r = int(attack * SR), int(release * SR)
    e[:a] = np.linspace(0, 1, a) ** 2
    e[-r:] *= np.linspace(1, 0, r) ** 1.5
    return e


mix = np.zeros((n + SR * 10, 2))
start = 0.0
i = 0
while start < secs:
    root, pad, arp = CHORDS[i % len(CHORDS)]
    if start + BAR >= secs:  # finish on D minor
        root, pad, arp = CHORDS[0]
    dur = BAR + 1.6  # overlap into the next chord
    s = int(start * SR)
    m = int(dur * SR)
    for note in pad:
        mix[s:s + m] += 0.10 * tone(hz(note), dur, 5, 1.8, 0.0025) * env(m, 1.4, 1.8)[:, None]
    mix[s:s + m] += 0.16 * tone(hz(root), dur, 3, 2.2) * env(m, 0.8, 1.8)[:, None]
    for k in range(8):  # harp-like plucks, panned left and right
        note = arp[k % len(arp)] + (12 if k >= 6 and i % 2 else 0)
        ps = s + int(k * STEP * SR)
        pm = int(2.2 * SR)
        tt = np.arange(pm) / SR
        pl = tone(hz(note), 2.2, 4, 2.4)[:, 0] * np.exp(-tt * 2.6) * np.minimum(tt / 0.004, 1)
        pan = 0.3 if k % 2 else 0.7
        mix[ps:ps + pm, 0] += 0.05 * pl * (1 - pan)
        mix[ps:ps + pm, 1] += 0.05 * pl * pan
    start += BAR
    i += 1
mix = mix[:n]

# Soften the top end with a gentle one-pole low-pass.
alpha = np.exp(-2 * np.pi * 3200 / SR)
for c in range(2):
    y = np.empty(n)
    acc = 0.0
    x = mix[:, c]
    # vectorised in blocks is overkill here; a cumulative filter via lfilter is cleaner
    from scipy.signal import lfilter
    mix[:, c] = lfilter([1 - alpha], [1, -alpha], x)

# Room: convolve with a decaying noise tail and mix it in.
ir_len = int(3.0 * SR)
ir_t = np.arange(ir_len) / SR
from scipy.signal import fftconvolve, lfilter
wet = np.zeros_like(mix)
for c in range(2):
    ir = rng.standard_normal(ir_len) * np.exp(-ir_t * 2.2)
    ir = lfilter([1 - alpha], [1, -alpha], ir)
    ir /= np.sqrt((ir ** 2).sum())
    wet[:, c] = fftconvolve(mix[:, c], ir)[:n]
mix = 0.72 * mix + 0.45 * wet

fade_in, fade_out = int(2.5 * SR), int(5.0 * SR)
mix[:fade_in] *= np.linspace(0, 1, fade_in)[:, None]
mix[-fade_out:] *= np.linspace(1, 0, fade_out)[:, None] ** 1.5
mix *= 0.5 / np.abs(mix).max()
sf.write(out, mix.astype(np.float32), SR)
print("music", out, round(secs, 1), "s")
