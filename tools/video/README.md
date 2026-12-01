# Build videos

Scripts that made the first two YouTube videos of Valoria. They work in a scratch folder
(`/tmp/yl` for the landscape video, `/tmp/yt` for the Short): copy a folder's scripts there and run them in order.

## Landscape video with voiceover (`landscape/`)
1. `render.sh` then `render2.sh` render the 1920x1080 before/after stills (`--meshy-only`, `--oldcobble`, `--oldgrass`,
   `--olddirt`) and record the walks (`--demo=street`, `--demo=smithy`). Movie size comes from `project.godot`,
   so the scripts set it for the recording and put it back afterwards.
2. `script.py` holds the narration; `tts.py` voices it with the local Kokoro model
   (`kokoro-v1.0.int8.onnx` and `voices-v1.0.bin` from the kokoro-onnx GitHub releases, put in `/tmp/tts`).
3. `hero_model.gd` renders one model on its own; `card.py` draws the "How it works" card and the caption shading.
4. `compose.py` cuts the scenes to the voice timings, makes a music bed with `music.py`, ducks it under the voice,
   brings the mix to -14 LUFS, and writes the video, a captions file and the chapter times.
   `python3 compose.py --test <scene> ...` renders single scenes to check them.

## Vertical Short (`short/`)
`pairs.sh` renders 1080x1920 before/after stills; `compose.py` cuts the hook, the wipes, the walk-in and the end card.
