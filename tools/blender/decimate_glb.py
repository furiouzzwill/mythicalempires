"""Cut a GLB's triangle count in Blender, keeping its textures and UVs.

Only for small props that skipped Meshy's Remesh. On big, flat models (walls, towers) it
warps the stone pattern and the baked normal map; keep those at full detail instead (Godot
builds lighter versions for distance on its own) or use Meshy's Remesh, which re-bakes.

    python tools/blender/decimate_glb.py in.glb out.glb 8000      # about 8,000 triangles

Then shrink its textures with tools/shrink_glb.py.
"""
import sys

import bpy

src, dst, target = sys.argv[-3], sys.argv[-2], int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
total = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
ratio = min(1.0, target / max(1, total))
for o in meshes:
    m = o.modifiers.new("dec", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = ratio
    m.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="dec")
after = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
print(f"{total} -> {after} triangles")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_yup=True, export_image_format="AUTO")
