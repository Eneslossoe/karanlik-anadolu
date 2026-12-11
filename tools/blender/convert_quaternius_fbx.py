"""Convert old Quaternius FBX packs (animals, weapons) to clean GLBs.

animals: scaled so the body is `height` m tall, feet at y=0, facing +Z, clips
         renamed "Armature|Walk" -> "walk".
weapons: static; longest axis -> +Y, the thin end (grip) at the origin,
         scaled to `length` m.

Usage: python convert_quaternius_fbx.py <animals|weapons> <out_dir> <file.fbx>=<size> ...
"""
import os, sys
import bpy
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
mode, out_dir, items = args[0], args[1], args[2:]
os.makedirs(out_dir, exist_ok=True)


def world_verts(objs):
    pts = []
    for o in objs:
        if o.type == "MESH":
            pts += [o.matrix_world @ v.co for v in o.data.vertices]
    return pts


for it in items:
    path, size = it.rsplit("=", 1)
    size = float(size)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    objs = list(bpy.data.objects)
    roots = [o for o in objs if o.parent is None]
    bpy.context.view_layer.update()
    pts = world_verts(objs)
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ext = hi - lo
    piv = bpy.data.objects.new("pivot", None)
    bpy.context.scene.collection.objects.link(piv)
    for r in roots:
        r.parent = piv
    if mode == "animals":
        s = size / ext.z
        centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
        piv.matrix_world = Matrix.Scale(s, 4) @ Matrix.Translation(-centre)
    else:
        ax = max(range(3), key=lambda i: ext[i])
        # Grip = the end of the long axis with the smaller cross-section.
        mid = (lo[ax] + hi[ax]) / 2
        def spread(sel):
            q = [p for p in pts if sel(p[ax])]
            o = [i for i in range(3) if i != ax]
            return sum(max(p[i] for p in q) - min(p[i] for p in q) for i in o) if q else 0
        span = ext[ax]
        low_s = spread(lambda v: v < lo[ax] + span * 0.15)
        high_s = spread(lambda v: v > hi[ax] - span * 0.15)
        grip = lo.copy() if low_s <= high_s else hi.copy()
        for i in range(3):
            if i != ax:
                grip[i] = (lo[i] + hi[i]) / 2
        grip[ax] = lo[ax] if low_s <= high_s else hi[ax]
        # Rotate long axis onto +Z (Blender up -> glTF +Y), grip end at the origin.
        d = Vector((0, 0, 0)); d[ax] = 1.0 if low_s <= high_s else -1.0
        rot = d.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4()
        s = size / span
        piv.matrix_world = Matrix.Scale(s, 4) @ rot @ Matrix.Translation(-grip)
    # The old FBX files import with alpha 0 (invisible with alpha MASK): force opaque.
    for m in bpy.data.materials:
        if m.node_tree:
            for nd in m.node_tree.nodes:
                if nd.type == "BSDF_PRINCIPLED":
                    nd.inputs["Alpha"].default_value = 1.0
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "DITHERED"
        if hasattr(m, "blend_method"):
            m.blend_method = "OPAQUE"
    for a in bpy.data.actions:
        a.name = a.name.split("|")[-1].lower()
    name = os.path.splitext(os.path.basename(path))[0]
    out = os.path.join(out_dir, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animation_mode="ACTIONS",
                              export_apply=False)
    print("CONVERTED", name, "ext", tuple(round(e, 4) for e in ext), "scale", round(s, 3),
          "anims", [a.name for a in bpy.data.actions])
