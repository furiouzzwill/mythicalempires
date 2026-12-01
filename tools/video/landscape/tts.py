"""Speak each line of the script with the local Kokoro voice, trim the silence, and record the lengths."""
import json, sys
import numpy as np, soundfile as sf
from kokoro_onnx import Kokoro
sys.path.insert(0, "/tmp/yl")
from script import LINES

voice = sys.argv[1] if len(sys.argv) > 1 else "am_michael"
speed = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
k = Kokoro("/tmp/tts/kokoro-v1.0.int8.onnx", "/tmp/tts/voices-v1.0.bin")
import os
lens = json.load(open("/tmp/yl/vo_lengths.json")) if os.path.exists("/tmp/yl/vo_lengths.json") else {}
keys = [k for k, _ in LINES]
lens = {k: v for k, v in lens.items() if k in keys}
for key, line in LINES:
    if key in lens and os.path.exists(f"/tmp/yl/vo_{key}.wav"):
        continue
    s, sr = k.create(line, voice=voice, speed=speed, lang="en-us")
    loud = np.where(np.abs(s) > 0.01)[0]
    s = s[max(loud[0] - int(0.03 * sr), 0): loud[-1] + int(0.12 * sr)]
    sf.write(f"/tmp/yl/vo_{key}.wav", s, sr)
    lens[key] = round(len(s) / sr, 3)
    print(key, lens[key], round(float(np.abs(s).max()), 2))
json.dump(lens, open("/tmp/yl/vo_lengths.json", "w"), indent=1)
print("total", round(sum(lens.values()), 1))
