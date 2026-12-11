"""Karanlik Anadolu - Blender asset pipeline.

Imports raw AI-generated GLB models (Meshy / Tripo), then for each one:
  * joins meshes, applies transforms
  * scales to a real-world height (metres)
  * moves the pivot to bottom-centre and the model to the origin
  * decimates to a triangle budget
  * ensures a UV map exists (smart UV project if missing)
  * caps texture resolution
  * exports an optimized GLB for Godot

Usage (bpy module or Blender CLI):
  python process_assets.py <raw_dir> <out_dir> <manifest.json>
  blender -b -P process_assets.py -- <raw_dir> <out_dir> <manifest.json>

manifest.json: {"name": {"height": 2.5, "tris": 6000, "tex": 1024}, ...}
A report is written to <out_dir>/asset_report.json.
"""
import json
import os
import sys

import bpy


def args():
    a = sys.argv
    if "--" in a:
        a = a[a.index("--") + 1:]
    else:
        a = a[1:]
    if len(a) < 3:
        raise SystemExit(__doc__)
    return a[0], a[1], a[2]


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def tri_count(objs):
    n = 0
    for o in objs:
        if o.type == "MESH":
            for p in o.data.polygons:
                n += len(p.vertices) - 2
    return n


def process(name, cfg, raw_dir, out_dir):
    reset()
    src = os.path.join(raw_dir, name + ".glb")
    bpy.ops.import_scene.gltf(filepath=src)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        return {"name": name, "error": "no mesh"}

    # Drop armatures/animation for static props (rigged models handled separately).
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            for m in list(o.modifiers):
                if m.type == "ARMATURE":
                    o.modifiers.remove(m)
            o.parent_type = "OBJECT"
    for o in list(bpy.context.scene.objects):
        if o.type not in ("MESH",):
            # keep world transform of children
            for c in o.children:
                mw = c.matrix_world.copy()
                c.parent = None
                c.matrix_world = mw
            bpy.data.objects.remove(o, do_unlink=True)

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    tris_before = tri_count(meshes)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Scale to real-world height.
    import mathutils
    vs = [v.co for v in obj.data.vertices]
    mn = mathutils.Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = mathutils.Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    h = mx.z - mn.z
    s = cfg["height"] / h if h > 0 else 1.0
    # Pivot: bottom centre.
    off = mathutils.Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    for v in obj.data.vertices:
        v.co = (v.co - off) * s
    obj.data.update()

    # Decimate.
    tris = tri_count([obj])
    budget = cfg.get("tris", 8000)
    if tris > budget:
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.ratio = max(0.01, budget / tris)
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # UVs.
    had_uv = len(obj.data.uv_layers) > 0
    if not had_uv:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")

    # Smooth normals by angle keeps faceted rocks readable after decimation.
    try:
        bpy.ops.object.shade_auto_smooth(angle=0.7)
    except Exception:
        pass

    # Texture cap.
    tex = cfg.get("tex", 1024)
    images = []
    for img in bpy.data.images:
        if img.size[0] > tex or img.size[1] > tex:
            img.scale(min(tex, img.size[0]), min(tex, img.size[1]))
        if img.size[0] > 0:
            images.append([img.name, img.size[0], img.size[1]])

    vs = [v.co for v in obj.data.vertices]
    dims = [round(max(v.x for v in vs) - min(v.x for v in vs), 2),
            round(max(v.y for v in vs) - min(v.y for v in vs), 2),
            round(max(v.z for v in vs) - min(v.z for v in vs), 2)]
    out = os.path.join(out_dir, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False,
                              export_image_format="JPEG", export_jpeg_quality=88,
                              export_animations=False, export_skins=False)
    return {"name": name, "tris_before": tris_before, "tris_after": tri_count([obj]),
            "had_uv": had_uv, "dims_xyz_m": dims, "images": images,
            "bytes": os.path.getsize(out)}


def main():
    raw_dir, out_dir, manifest = args()
    os.makedirs(out_dir, exist_ok=True)
    with open(manifest) as f:
        cfgs = json.load(f)
    report = []
    for name, cfg in cfgs.items():
        try:
            r = process(name, cfg, raw_dir, out_dir)
        except Exception as e:  # keep going, report the failure
            r = {"name": name, "error": repr(e)}
        print(json.dumps(r))
        report.append(r)
    with open(os.path.join(out_dir, "asset_report.json"), "w") as f:
        json.dump(report, f, indent=1)


if __name__ == "__main__":
    main()
