MYTHICAL EMPIRES | CONTINUOUS COBBLESTONE REVIEW

Extract this ZIP over the standalone Full-Resolution Fortress review,
or use a fresh folder. Keep the original Meshy fortress export at
assets/world/frontier/fortress_source.glb (not included).

Open project.godot, let Godot import the assets, and press F5.
P toggles between the original Meshy material and continuous cobblestone.
V switches between courtyard and overhead views.
For the prior pale trim comparison, launch with -- --stone-trim.

The old trim now uses exactly the same worn cobblestone as the paths.
This replaces the surface finish, not the raised shape of the fused mesh.
The main game and Western Landing are unchanged.

Source export: Meshy_AI_medieval_fortress_diorama_3d_20261206_image-to-3d-texture.glb
Rename or copy it to the path above. The raw export is not checked in.

Optional smoke test, after Godot has imported the assets:
  godot --headless --path . res://view.tscn -- --self-test
