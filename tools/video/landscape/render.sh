#!/bin/bash
# Landscape renders for the build video: stills first, then the two walking clips.
cd /home/claude/mythicalempires
ALL=$(ls assets/world/valoria/meshy/*.glb | xargs -n1 basename | sed 's/.glb//' | tr '\n' ',')
without() { local out=",$ALL"; for a in "$@"; do out=${out//,$a,/,}; done; echo "${out#,}"; }
OLD="--meshy=off --oldcobble --oldgrass --olddirt"
r() { # name view args...
  local name=$1 view=$2; shift 2
  [ -f /tmp/yl/$name.png ] && return
  timeout 400 xvfb-run -a -s "-screen 0 2000x1200x24" /tmp/godot/godot --path . res://scenes/valoria.tscn \
    --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 1920x1080 -- \
    --view=$view --hideplayer --nohud --shot=/tmp/yl/$name.png "$@" 2>&1 | grep -E "SCRIPT ERR"
}
r open_0 short_a $OLD;  r open_1 short_a
r wide_0 short_b $OLD;  r wide_1 short_b
r castle_1 castle
r well_0 well --meshy-only=$(without well);                      r well_1 well
r props_0 props --meshy-only=$(without barrel crate lamp_post);  r props_1 props
r stall_0 stall --meshy-only=$(without market_stall sacks);      r stall_1 stall
r street_0 street --oldcobble --meshy-only=$(without house_a house_b house_c lamp_post banner_pole); r street_1 street
r walls_0 south_wall --meshy-only=$(without wall wall_banner tower); r walls_1 south_wall
r gate_0 gate --meshy-only=$(without gate fence) --oldgrass --olddirt; r gate_1 gate
r trees_0 hill --meshy-only=$(without oak_a pine_a);             r trees_1 hill
r houses_0 lane --meshy-only=$(without house_a house_b house_c) --olddirt; r houses_1 lane
r smithy_0 smithy --meshy-only=$(without blacksmith anvil forge bellows workbench weapon_rack quench_trough); r smithy_1 smithy
echo stills-done
# Clips: Godot's movie size comes from project.godot, so set it for the recording and put it back after.
cp project.godot /tmp/yl/project.godot.bak
sed -i 's/^window\/size\/window_width_override=.*/window\/size\/window_width_override=1920/; s/^window\/size\/window_height_override=.*/window\/size\/window_height_override=1080/' project.godot
grep -q window_width_override project.godot || echo "NO OVERRIDE KEY"
for d in street smithy; do
  [ -f /tmp/yl/$d.avi ] && continue
  timeout 3600 xvfb-run -a -s "-screen 0 2000x1200x24" /tmp/godot/godot --path . res://scenes/valoria.tscn \
    --rendering-method gl_compatibility --rendering-driver opengl3 --write-movie /tmp/yl/$d.avi --fixed-fps 30 -- \
    --demo=$d --nohud 2>&1 | grep -E "SCRIPT ERR"
  echo "clip $d done"
done
cp /tmp/yl/project.godot.bak project.godot
echo all-done
