"""Small modelling toolkit for building game assets in Blender from Python.

Each asset is one Part: shapes are added in metres (Z up, front facing -Y, origin at the
bottom centre) and merged into a single mesh with one material slot per material name.
Materials only carry a stand-in colour; the game swaps in real textured materials by name
(see scripts/world/material_library.gd), so every asset shares one consistent look.

Run with Blender's Python (bpy), for example: python tools/blender/build_valoria_kit.py
"""
import json
import math
from contextlib import contextmanager

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise

# Stand-in colours, used in Blender and by anything that doesn't know the material library.
COLORS = {
    "stone_white": (0.86, 0.83, 0.76), "stone_grey": (0.48, 0.47, 0.45), "cobblestone": (0.45, 0.43, 0.40),
    "plaster": (0.9, 0.87, 0.8), "timber": (0.2, 0.13, 0.08), "planks": (0.47, 0.32, 0.2),
    "paint_blue": (0.13, 0.2, 0.45), "slate_blue": (0.2, 0.27, 0.45), "thatch": (0.6, 0.48, 0.26),
    "iron": (0.12, 0.12, 0.13), "gold": (0.85, 0.65, 0.25), "cloth_blue": (0.1, 0.17, 0.45),
    "cloth_cream": (0.85, 0.8, 0.68), "cloth_red": (0.45, 0.09, 0.07), "glass_lit": (1.0, 0.75, 0.4),
    "flame": (1.0, 0.55, 0.15), "water": (0.08, 0.16, 0.18), "leaves": (0.2, 0.33, 0.1),
    "pine_leaves": (0.1, 0.2, 0.1), "bark": (0.25, 0.19, 0.13), "grass": (0.3, 0.42, 0.14),
    "dirt": (0.42, 0.32, 0.21), "apple": (0.6, 0.06, 0.05), "bread": (0.7, 0.45, 0.2),
    "cheese": (0.9, 0.7, 0.3), "flower_blue": (0.25, 0.35, 0.85), "flower_white": (0.95, 0.95, 0.92),
    "shadow": (0.02, 0.02, 0.02), "rope": (0.55, 0.45, 0.3), "hay": (0.75, 0.62, 0.32), "rock": (0.45, 0.44, 0.42),
    "glass_day": (0.85, 0.92, 1.0), "bottle": (0.12, 0.25, 0.14), "leather": (0.36, 0.2, 0.1), "embers": (1.0, 0.3, 0.05),
    "pewter": (0.55, 0.56, 0.58), "wax": (0.95, 0.9, 0.78), "steel": (0.7, 0.72, 0.75), "plaster_in": (0.8, 0.73, 0.62),
    "glass": (0.7, 0.8, 0.85),
}
EMISSIVE = {"glass_lit": 2.0, "flame": 6.0, "glass_day": 1.5, "embers": 4.0}
METALLIC = {"iron": 0.7, "gold": 1.0, "pewter": 0.8, "steel": 0.9}


def material(name: str, image_path: str | None = None):
    m = bpy.data.materials.get(name)
    if m is not None:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    c = COLORS.get(name, (0.7, 0.7, 0.7))
    bsdf.inputs["Base Color"].default_value = (*c, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85 if name not in METALLIC else 0.4
    bsdf.inputs["Metallic"].default_value = METALLIC.get(name, 0.0)
    if name in EMISSIVE:
        bsdf.inputs["Emission Color"].default_value = (*c, 1.0)
        bsdf.inputs["Emission Strength"].default_value = EMISSIVE[name]
    if image_path:
        img = bpy.data.images.load(image_path, check_existing=True)
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = img
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def _new() -> bmesh.types.BMesh:
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    return bm


def _grain_uvs(bm, axis, offset, scale):
    """UVs in metres: u along `axis` on the faces it runs across, v along the face's other direction."""
    uv = bm.loops.layers.uv.active
    for f in bm.faces:
        n = [abs(c) for c in f.normal]
        facing = n.index(max(n))
        others = [i for i in range(3) if i != facing]
        if axis in others:
            u_ax, v_ax = axis, [i for i in others if i != axis][0]
        else:  # an end face: the grain comes straight out of it
            u_ax, v_ax = others
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = ((co[u_ax] + offset[0]) * scale[0], (co[v_ax] + offset[1]) * scale[1])


def _xf(loc=(0, 0, 0), rot=(0, 0, 0), scale=None) -> Matrix:
    m = Matrix.Translation(Vector(loc)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    if scale is not None:
        m = m @ Matrix.Diagonal((*scale, 1.0))
    return m


class Part:
    """One asset being built. Shapes go in through box(), cyl(), lathe() and friends."""

    def __init__(self, name: str):
        self.name = name
        self.bm = _new()
        self.mats: list[str] = []
        self.images: dict[str, str] = {}
        self._stack = [Matrix.Identity(4)]
        # Extra data for the game, saved next to the GLB as <name>.json in Godot's axes:
        # lights to place, named points (doors, walk routes) and indoor boxes.
        self.meta: dict = {}

    # ---- placement
    @property
    def M(self) -> Matrix:
        return self._stack[-1]

    @contextmanager
    def at(self, loc=(0, 0, 0), rot=(0, 0, 0)):
        """Build the shapes inside this block relative to a moved and turned frame."""
        self._stack.append(self.M @ _xf(loc, rot))
        try:
            yield self
        finally:
            self._stack.pop()

    # ---- merging
    def _merge(self, tmp: bmesh.types.BMesh, mat: str, local: Matrix):
        bmesh.ops.transform(tmp, matrix=self.M @ local, verts=tmp.verts)
        if mat not in self.mats:
            self.mats.append(mat)
        mi = self.mats.index(mat)
        me = bpy.data.meshes.new("_tmp")
        tmp.to_mesh(me)
        tmp.free()
        before = len(self.bm.faces)
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        self.bm.faces.ensure_lookup_table()
        for f in self.bm.faces[before:]:
            f.material_index = mi

    # ---- shapes
    def box(self, size, loc=(0, 0, 0), mat="stone_white", rot=(0, 0, 0), bevel=0.0, grain=None,
            uv_offset=(0.0, 0.0), uv_scale=(1.0, 1.0)):
        """grain ("x", "y" or "z", the box's own axis) gives the box UVs in metres with the texture's
        width running along that axis on every side face: wood grain down a beam, boards across a
        ceiling. Materials marked "uv" in the game's MaterialLibrary use these instead of triplanar."""
        tmp = _new()
        bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.scale(tmp, vec=Vector(size), verts=tmp.verts)
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges) + list(tmp.verts), offset=bevel, segments=1,
                            affect="EDGES", profile=0.5, clamp_overlap=True)
        for f in tmp.faces:
            f.smooth = False
        if grain is not None:
            _grain_uvs(tmp, "xyz".index(grain), uv_offset, uv_scale)
        self._merge(tmp, mat, _xf(loc, rot))

    def cyl(self, r1, h, loc=(0, 0, 0), mat="stone_white", rot=(0, 0, 0), r2=None, seg=16, smooth=True):
        """A cylinder (or a cone when r2 is 0) standing on its centre, axis along Z."""
        tmp = _new()
        bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=seg, radius1=r1,
                              radius2=r1 if r2 is None else r2, depth=h)
        for f in tmp.faces:
            f.smooth = smooth and abs(f.normal.z) < 0.98
        self._merge(tmp, mat, _xf(loc, rot))

    def sphere(self, r, loc=(0, 0, 0), mat="stone_white", scale=(1, 1, 1), seg=16, rings=8, rot=(0, 0, 0)):
        tmp = _new()
        bmesh.ops.create_uvsphere(tmp, u_segments=seg, v_segments=rings, radius=r)
        for f in tmp.faces:
            f.smooth = True
        self._merge(tmp, mat, _xf(loc, rot, scale))

    def blob(self, r, loc=(0, 0, 0), mat="leaves", scale=(1, 1, 1), lumps=0.25, freq=1.6, subdiv=3, seed=0.0):
        """A lumpy ball: foliage clumps, bushes and rocks."""
        tmp = _new()
        bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=r)
        for v in tmp.verts:
            n = noise.noise((v.co * freq / max(r, 0.01)) + Vector((seed, seed * 1.7, seed * 0.3)))
            v.co += v.co.normalized() * (n * lumps * r)
        for f in tmp.faces:
            f.smooth = True
        self._merge(tmp, mat, _xf(loc, (0, 0, 0), scale))

    def lathe(self, profile, loc=(0, 0, 0), mat="planks", seg=16, rot=(0, 0, 0), smooth=True, caps=True):
        """Spin a list of (radius, height) points around Z: barrels, buckets, finials."""
        tmp = _new()
        rings = []
        for r, z in profile:
            ring = []
            for i in range(seg):
                a = 2 * math.pi * i / seg
                ring.append(tmp.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                f = tmp.faces.new((a[i], a[j], b[j], b[i]))
                f.smooth = smooth
        if caps:
            if profile[0][0] > 1e-4:
                tmp.faces.new(list(reversed(rings[0]))).smooth = False
            if profile[-1][0] > 1e-4:
                tmp.faces.new(rings[-1]).smooth = False
        bmesh.ops.remove_doubles(tmp, verts=tmp.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(tmp, mat, _xf(loc, rot))

    def prism(self, points, y0, y1, mat="plaster", loc=(0, 0, 0), rot=(0, 0, 0)):
        """Extrude a polygon drawn in the XZ plane from y0 to y1 (gables, arches, shields)."""
        tmp = _new()
        front = [tmp.verts.new((x, y0, z)) for x, z in points]
        back = [tmp.verts.new((x, y1, z)) for x, z in points]
        tmp.faces.new(front)
        tmp.faces.new(list(reversed(back)))
        n = len(points)
        for i in range(n):
            j = (i + 1) % n
            tmp.faces.new((front[i], back[i], back[j], front[j]))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        for f in tmp.faces:
            f.smooth = False
        self._merge(tmp, mat, _xf(loc, rot))

    def picture_sheet(self, w, h, image_path, mat, loc=(0, 0, 0), rot=(0, 0, 0), bounds=None, v_range=(0.0, 1.0),
                      wave=0.0, cols=8, rows=16):
        """A cloth-like sheet facing -Y with a picture on it (banners, crests).
        bounds(v) -> (u_left, u_right) bends the sheet's sides to follow the picture's
        outline, so a pointed banner gets a clean point. The sheet hangs down from loc."""
        tmp = _new()
        uv = tmp.loops.layers.uv.active
        grid = []
        v0, v1 = v_range
        for r in range(rows + 1):
            t = r / rows
            v = v0 + (v1 - v0) * t
            ul, ur = bounds(v) if bounds else (0.0, 1.0)
            row = []
            for c in range(cols + 1):
                u = ul + (ur - ul) * (c / cols)
                x = (u - 0.5) * w
                z = -t * h
                y = math.sin(t * math.pi * 2.0 + u * 2.0) * wave * t
                row.append((tmp.verts.new((x, y, z)), (u, 1.0 - v)))
            grid.append(row)
        for r in range(rows):
            for c in range(cols):
                quad = [grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]]
                verts = [q[0] for q in quad]
                if len({v.co.to_tuple(5) for v in verts}) < 3:
                    continue
                f = tmp.faces.new(verts)
                for loop, (_, coords) in zip(f.loops, quad):
                    loop[uv].uv = coords
                f.smooth = True
        bmesh.ops.remove_doubles(tmp, verts=tmp.verts, dist=1e-6)
        for f in tmp.faces:
            f.normal_update()
            if f.normal.y > 0:
                f.normal_flip()
        self.images[mat] = image_path
        self._merge(tmp, mat, _xf(loc, rot))

    def boolean_box(self, size, loc, cutters, mat="stone_white", rot=(0, 0, 0)):
        """A box with holes cut through it. cutters: list of (kind, args) where kind is
        'box' (size, loc) or 'cyl' (radius, depth, loc, rot)."""
        base = _new()
        bmesh.ops.create_cube(base, size=1.0)
        bmesh.ops.scale(base, vec=Vector(size), verts=base.verts)
        bmesh.ops.transform(base, matrix=_xf(loc), verts=base.verts)
        objs = []
        me = bpy.data.meshes.new("_base")
        base.to_mesh(me)
        base.free()
        base_obj = bpy.data.objects.new("_base", me)
        bpy.context.scene.collection.objects.link(base_obj)
        for kind, args in cutters:
            c = _new()
            if kind == "box":
                bmesh.ops.create_cube(c, size=1.0)
                bmesh.ops.scale(c, vec=Vector(args[0]), verts=c.verts)
                bmesh.ops.transform(c, matrix=_xf(args[1]), verts=c.verts)
            elif kind == "poly":
                pts, y0, y1 = args
                fr = [c.verts.new((x, y0, z)) for x, z in pts]
                bk = [c.verts.new((x, y1, z)) for x, z in pts]
                c.faces.new(fr)
                c.faces.new(list(reversed(bk)))
                for i in range(len(pts)):
                    j = (i + 1) % len(pts)
                    c.faces.new((fr[i], bk[i], bk[j], fr[j]))
                bmesh.ops.recalc_face_normals(c, faces=c.faces)
            else:
                bmesh.ops.create_cone(c, cap_ends=True, cap_tris=False, segments=32, radius1=args[0], radius2=args[0], depth=args[1])
                bmesh.ops.transform(c, matrix=_xf(args[2], args[3]), verts=c.verts)
            cme = bpy.data.meshes.new("_cut")
            c.to_mesh(cme)
            c.free()
            cobj = bpy.data.objects.new("_cut", cme)
            bpy.context.scene.collection.objects.link(cobj)
            cobj.hide_render = True
            mod = base_obj.modifiers.new("cut", "BOOLEAN")
            mod.operation = "DIFFERENCE"
            mod.solver = "EXACT"
            mod.object = cobj
            objs.append(cobj)
        dg = bpy.context.evaluated_depsgraph_get()
        result = bpy.data.meshes.new_from_object(base_obj.evaluated_get(dg))
        out = _new()
        out.from_mesh(result)
        for f in out.faces:
            f.smooth = False
        for o in objs + [base_obj]:
            data = o.data
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(data)
        bpy.data.meshes.remove(result)
        self._merge(out, mat, _xf((0, 0, 0), rot))

    # ---- game data
    def _godot(self, loc) -> list:
        v = self.M @ Vector(loc)
        return [round(v.x, 3), round(v.z, 3), round(-v.y, 3)]

    def light(self, loc, color=(1.0, 0.62, 0.3), energy=1.6, rng=6.0, flicker=0.0):
        """A warm point light the game adds at this spot (candles, hearths, braziers)."""
        self.meta.setdefault("lights", []).append(
            {"pos": self._godot(loc), "color": list(color), "energy": energy, "range": rng, "flicker": flicker})

    def point(self, name, loc):
        """A named spot the game can use: door_in, door_out, a stop on a walk route."""
        self.meta.setdefault("points", {})[name] = self._godot(loc)

    def prop(self, asset, loc, yaw=0.0, height=None, lie=False, solid=True, fit=None):
        """A separate kit model the game places here (a barrel, a crate...) instead of building
        it into this mesh, so a better version of it (say a Meshy one) shows up everywhere it's
        used. loc is the bottom centre; for a prop lying on its side, the floor under its middle.
        height is the size it should be (its length when lying); None keeps the model's own.
        solid=False leaves out its collision box (for things overhead, like a forge hood).
        fit=(x, y, z) sizes it exactly on its own axes in the game's terms (x across its front,
        y up, z front to back), e.g. a beam section stretched a little to fill a span."""
        m = self.M
        frame_yaw = math.atan2(m[1][0], m[0][0])
        self.meta.setdefault("props", []).append({
            "asset": asset, "pos": self._godot(loc), "yaw": round(frame_yaw + yaw, 4),
            "height": height, "lie": lie, "solid": solid, "fit": list(fit) if fit else None})

    def indoor(self, lo, hi):
        """A box (two opposite corners) that counts as being inside the building."""
        a, b = self._godot(lo), self._godot(hi)
        self.meta.setdefault("indoor", []).append(
            {"min": [min(a[i], b[i]) for i in range(3)], "max": [max(a[i], b[i]) for i in range(3)]})

    # ---- output
    def export(self, path: str):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, me)
        for m in self.mats:
            obj.data.materials.append(material(m, self.images.get(m)))
        scene = bpy.context.scene
        for o in list(scene.collection.objects):
            scene.collection.objects.unlink(o)
        scene.collection.objects.link(obj)
        for o in scene.collection.objects:
            o.select_set(o == obj)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=True, export_animations=False, export_yup=True)
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        if self.meta:
            with open(path[:-4] + ".json", "w") as f:
                json.dump(self.meta, f, indent=1)
        bpy.data.objects.remove(obj)
        bpy.data.meshes.remove(me)
        return tris
