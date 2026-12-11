"""Merge several GLBs that share one rig (one clip each) into a single GLB
with all clips. Usage: python merge_animations.py out.glb a.glb b.glb ...
Each clip is named after its file (e.g. walk_1.glb -> walk_1)."""
import os, sys
import bpy

out, files = sys.argv[1], sys.argv[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
main_arm = None
for i, f in enumerate(files):
    before = set(bpy.data.objects)
    acts_before = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=f)
    new_objs = set(bpy.data.objects) - before
    clip = os.path.splitext(os.path.basename(f))[0].replace("-", "_")
    for a in set(bpy.data.actions) - acts_before:
        a.name = clip
        a.use_fake_user = True
    if main_arm is None:
        main_arm = next(o for o in new_objs if o.type == "ARMATURE")
        main_arm.animation_data.action = None
    else:
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
# Each action as an NLA track so the exporter writes all of them.
ad = main_arm.animation_data or main_arm.animation_data_create()
for a in bpy.data.actions:
    tr = ad.nla_tracks.new()
    tr.name = a.name
    st = tr.strips.new(a.name, int(a.frame_range[0]), a)
    tr.mute = True
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animation_mode="NLA_TRACKS")
print("CLIPS", [a.name for a in bpy.data.actions])
