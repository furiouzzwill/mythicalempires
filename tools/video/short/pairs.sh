#!/bin/bash
# Before/after pairs for the Short: each pair is the finished city with one thing switched back.
cd /home/claude/mythicalempires
ALL=$(ls assets/world/valoria/meshy/*.glb | xargs -n1 basename | sed 's/.glb//' | tr '\n' ',')
without() { local out=",$ALL"; for a in "$@"; do out=${out//,$a,/,}; done; echo "${out#,}"; }
r() { # name view args...
  local name=$1 view=$2; shift 2
  [ -f /tmp/yt/$name.png ] && return
  timeout 280 xvfb-run -a -s "-screen 0 1200x2000x24" /tmp/godot/godot --path . res://scenes/valoria.tscn \
    --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 1080x1920 -- \
    --view=$view --hideplayer --nohud --shot=/tmp/yt/$name.png "$@" 2>&1 | grep -E "SCRIPT ERR"
}
r hook short_b
r well_0 well --meshy-only=$(without well);                      r well_1 well
r props_0 props --meshy-only=$(without barrel crate lamp_post);  r props_1 props
r stall_0 stall --meshy-only=$(without market_stall sacks);      r stall_1 stall
r street_0 street --oldcobble --meshy-only=$(without house_a house_b house_c lamp_post banner_pole); r street_1 street
r walls_0 south_wall --meshy-only=$(without wall wall_banner tower); r walls_1 south_wall
r gate_0 gate --meshy-only=$(without gate fence) --oldgrass --olddirt; r gate_1 gate
r trees_0 hill --meshy-only=$(without oak_a pine_a);             r trees_1 hill
r houses_0 lane --meshy-only=$(without house_a house_b house_c) --olddirt; r houses_1 lane
r smithy_0 smithy --meshy-only=$(without blacksmith anvil forge bellows workbench weapon_rack quench_trough); r smithy_1 smithy
echo pairs-done
