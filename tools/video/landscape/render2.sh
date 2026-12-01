#!/bin/bash
# Waits for render.sh, then renders the blockout castle still and the blockout walk up the main street.
while ! grep -q all-done /tmp/yl/render.log; do sleep 20; done
cd /home/claude/mythicalempires
OLD="--meshy=off --oldcobble --oldgrass --olddirt"
[ -f /tmp/yl/castle_0.png ] || timeout 400 xvfb-run -a -s "-screen 0 2000x1200x24" /tmp/godot/godot --path . res://scenes/valoria.tscn \
    --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 1920x1080 -- \
    --view=castle --hideplayer --nohud --shot=/tmp/yl/castle_0.png $OLD 2>&1 | grep -E "SCRIPT ERR"
cp project.godot /tmp/yl/project.godot.bak2
sed -i 's/^window\/size\/window_width_override=.*/window\/size\/window_width_override=1920/; s/^window\/size\/window_height_override=.*/window\/size\/window_height_override=1080/' project.godot
[ -f /tmp/yl/street_old.avi ] || timeout 3600 xvfb-run -a -s "-screen 0 2000x1200x24" /tmp/godot/godot --path . res://scenes/valoria.tscn \
    --rendering-method gl_compatibility --rendering-driver opengl3 --write-movie /tmp/yl/street_old.avi --fixed-fps 30 -- \
    --demo=street --nohud $OLD 2>&1 | grep -E "SCRIPT ERR"
cp /tmp/yl/project.godot.bak2 project.godot
echo render2-done
