"""Cut openings into a Meshy building shell so a room can be fitted inside it.

Meshy buildings are hollow, thin-walled shells with doors and windows painted on or set in
shallow alcoves. This deletes every face whose centre lies inside the given boxes (the
alcove's back and side walls, a window recess...), leaving a hole the room behind it shows
through. Textures and UVs are kept.

Boxes are in the game's axes (x right, y up, z toward the front), in metres, as
x0,x1,y0,y1,z0,z1:

    python tools/blender/cut_shell.py in.glb out.glb -4.58,0.7,0,3.5,-3.9,2.45 [more boxes...]
"""
import sys

import bpy  # noqa: I001 - bpy must load before bmesh and mathutils
import bmesh
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
src, dst = args[0], args[1]
boxes = [[float(v) for v in b.split(",")] for b in args[2:]]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
removed = 0
for obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    mw = obj.matrix_world
    doomed = []
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        g = Vector((c.x, c.z, -c.y))  # Blender (Z up, front -Y) -> game (Y up, front +Z)
        for x0, x1, y0, y1, z0, z1 in boxes:
            if x0 <= g.x <= x1 and y0 <= g.y <= y1 and z0 <= g.z <= z1:
                doomed.append(f)
                break
    removed += len(doomed)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
print(f"removed {removed} faces")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_yup=True, export_image_format="AUTO")
