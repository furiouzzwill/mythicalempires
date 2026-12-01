# Asset credits

One row per asset (or pack) that came from a tool, store or another person.

| File or folder | Source | Made or bought by | License | Date |
|----------------|--------|-------------------|---------|------|
| `fonts/Cinzel-Variable.ttf`, `fonts/CinzelDecorative-Bold.ttf` | Google Fonts (Natanael Gama) | Downloaded | SIL Open Font License 1.1 (`fonts/OFL-Cinzel.txt`) | 2026-11-30 |
| `fonts/AlegreyaSans-*.ttf` | Google Fonts (Huerta Tipográfica) | Downloaded | SIL Open Font License 1.1 (`fonts/OFL-AlegreyaSans.txt`) | 2026-11-30 |
| `characters/good/valorian/valorian_male_v01.glb` | Meshy (image-to-3D from our concept art, remeshed and rigged in Meshy, textures shrunk with `tools/shrink_glb.py`) | Will | Meshy output, owned under the Meshy plan's terms | 2026-11-30 |
| `world/valoria/*.glb` | Modelled with Python in Blender (`tools/blender/build_valoria_kit.py`) | Claude for Will | Ours | 2026-11-30 |
| `textures/valoria/*` | Generated procedurally (`tools/make_valoria_textures.py`); `banner_crest.jpg` and `crest_disc.jpg` are crops of our concept art | Claude for Will | Ours | 2026-11-30 |
| `world/valoria/meshy/barrel.glb`, `crate.glb`, `lamp_post.glb`, `well.glb`, `market_stall.glb`, `cart.glb`, `sacks.glb`, `wall_banner.glb`, `wall.glb`, `tower.glb`, `gate.glb`, `banner_pole.glb`, `fence.glb`, `oak_a.glb`, `pine_a.glb`, `house_a.glb`, `house_b.glb`, `house_c.glb` | Meshy (Rustic Oak Barrel, Royal Lion Crate, Victorian Street Lantern, Moonlit Village Well, Blue Canopy Market Stall, Wooden Wagon, Royal Grain Sacks, Lioncrest Battlement, Ivory Battlement Wall, Azure Crown Tower, Azure Lion Gate, Crowned Lion Standard, Rustic Wooden Fence, Verdant Elder, Emerald Sentinel, Blue Lion Cottage, Bluebell Gable, Bluebell Gables; Bluebell Gables scaled evenly to 0.85; the cottage scaled evenly to 0.87 to fit the 8 m house plots; the fence stretched 13% so neighbouring end posts meet as one, the oak made rounder from above, 0.85 wide by 1.45 deep); textures shrunk with `tools/shrink_glb.py`, the sacks cut from 10K to 4.3K triangles in Blender, the walls scaled up evenly to the kit's 10 m section | Will | Meshy output, owned under the Meshy plan's terms | 2026-11-30 |
| `textures/valoria/cobblestone_street_*` | ChatGPT image (Will's prompt), made tileable with a normal map by `tools/make_tiling_texture.py` | Will, Claude | Ours | 2026-11-30 |
| `textures/valoria/grass_meadow_*` | ChatGPT image (Will's prompt, "Seamless Lush Clover Meadow"), made tileable with a normal map by `tools/make_tiling_texture.py`, toned slightly greener | Will, Claude | Ours | 2026-11-30 |
| `textures/valoria/dirt_earth_*` | ChatGPT image (Will's prompt, "Cracked Earth with Grass and Pebbles"), made tileable with a normal map by `tools/make_tiling_texture.py`, toned slightly darker | Will, Claude | Ours | 2026-11-30 |
| `world/valoria/meshy/blacksmith.glb` | Meshy (Blue Shingle Smithy), cut open with `tools/blender/cut_shell.py` so the smithy room fits inside | Will, Claude | Meshy output, owned under the Meshy plan's terms | 2026-12-01 |
