"""Build the playable character GLBs from Quaternius CC0 kits.

  base body (Universal Base Characters) + outfit (Modular Character Outfits -
  Fantasy) + hair (rigged to head bone) + clips (Universal Animation Library,
  plus a few clips from the user's own mannequin.glb on the same skeleton)

Skin hidden under clothing is deleted (less overdraw, no poke-through), the
junk "Icosphere" helpers are dropped, textures are capped and exported as JPEG.

Usage: python build_characters.py <ubc_dir> <outfits_dir> <ual_glb> <user_mannequin_glb> <out_dir>
"""
import os, sys
import bpy, bmesh
from mathutils.bvhtree import BVHTree

UBC, OUTF, UAL, USER, OUT = sys.argv[-5:]
TEX = 1024

VARIANTS = {
    "male_peasant":   ("Male", "Male_Peasant",   ["Hair_SimpleParted", "Hair_Beard"]),
    "female_peasant": ("Female", "Female_Peasant", ["Hair_Long"]),
    "male_ranger":    ("Male", "Male_Ranger",    ["Hair_Beard"]),
    "female_ranger":  ("Female", "Female_Ranger",  []),
}
UAL_CLIPS = {
    "Idle_Loop": "idle", "Walk_Loop": "walk", "Jog_Fwd_Loop": "jog", "Sprint_Loop": "sprint",
    "Jump_Start": "jump_start", "Jump_Loop": "jump", "Jump_Land": "jump_land",
    "Crouch_Idle_Loop": "crouch_idle", "Crouch_Fwd_Loop": "crouch_walk", "Roll": "roll",
    "Hit_Chest": "hit", "Death01": "death", "Interact": "interact", "PickUp_Table": "pickup",
    "Sword_Attack": "attack", "Sword_Idle": "sword_idle", "Punch_Jab": "punch",
    "Swim_Fwd_Loop": "swim", "Swim_Idle_Loop": "swim_idle", "Sitting_Idle_Loop": "sit",
    "Fixing_Kneeling": "kneel_work",
}
USER_CLIPS = {"get_up": "get_up", "shield_broken": "block"}


def find(root, name):
    for d, _, fs in os.walk(root):
        if name in fs:
            return os.path.join(d, name)
    raise FileNotFoundError(name)


def imp(path):
    before = set(bpy.data.objects)
    acts = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    return list(set(bpy.data.objects) - before), list(set(bpy.data.actions) - acts)


def rebind(objs, arm):
    for o in objs:
        if o.type == "MESH":
            mw = o.matrix_world.copy()
            o.parent = arm
            o.matrix_world = mw
            for m in o.modifiers:
                if m.type == "ARMATURE":
                    m.object = arm
    for o in objs:
        if o.type in ("ARMATURE", "EMPTY") or o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o, do_unlink=True)


def hide_covered_skin(body, cloth):
    """Delete body vertices that sit inside (behind) the clothing surface."""
    dg = bpy.context.evaluated_depsgraph_get()
    bms = []
    for c in cloth:
        bm = bmesh.new()
        bm.from_mesh(c.data)
        bm.transform(c.matrix_world)
        bms.append(bm)
    merged = bmesh.new()
    for bm in bms:
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        merged.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    tree = BVHTree.FromBMesh(merged)
    bb = bmesh.new()
    bb.from_mesh(body.data)
    mw = body.matrix_world
    kill = []
    for v in bb.verts:
        p = mw @ v.co
        hit = tree.find_nearest(p, 0.09)
        if hit[0] is None:
            continue
        loc, nrm, _, dist = hit
        if (p - loc).dot(nrm) < 0.004:
            kill.append(v)
    bmesh.ops.delete(bb, geom=kill, context="VERTS")
    bb.to_mesh(body.data)
    print("  skin verts removed:", len(kill))


def cap_textures():
    for img in bpy.data.images:
        if img.size[0] > TEX:
            img.scale(TEX, TEX)


def build(name, sex, outfit, hairs):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs, _ = imp(find(UBC, "Superhero_%s_FullBody.gltf" % sex))
    arm = next(o for o in objs if o.type == "ARMATURE")
    for o in objs:
        if o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o, do_unlink=True)
    body = max((o for o in arm.children if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    cobjs, _ = imp(find(OUTF, outfit + ".gltf"))
    cloth = [o for o in cobjs if o.type == "MESH" and not o.name.startswith("Icosphere")]
    rebind(cobjs, arm)
    for h in hairs:
        p = None
        for d, _, fs in os.walk(UBC):
            if "Rigged to Head Bone" in d and h + ".gltf" in fs:
                p = os.path.join(d, h + ".gltf")
        hobjs, _ = imp(p)
        rebind(hobjs, arm)
    bpy.context.view_layer.update()
    hide_covered_skin(body, cloth)
    # Clips: UAL + a couple from the user's mannequin, same 65-bone skeleton.
    keep = []
    for path, table in ((UAL, UAL_CLIPS), (USER, USER_CLIPS)):
        o2, acts = imp(path)
        for a in acts:
            if a.name in table:
                a.name = "clip__" + table[a.name]
                a.use_fake_user = True
                keep.append(a)
            else:
                bpy.data.actions.remove(a)
        for o in o2:
            bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in keep:
            bpy.data.actions.remove(a)
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = None
    for a in keep:
        tr = ad.nla_tracks.new()
        tr.name = a.name[6:]
        st = tr.strips.new(tr.name, int(a.frame_range[0]), a)
        if hasattr(st, "action_slot") and a.slots:
            st.action_slot = a.slots[0]
        tr.mute = True
    cap_textures()
    out = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animation_mode="NLA_TRACKS",
                              export_image_format="JPEG", export_jpeg_quality=85)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("BUILT", name, "tris", tris, "clips", len(keep), os.path.getsize(out) // 1024, "KB")


os.makedirs(OUT, exist_ok=True)
for n, v in VARIANTS.items():
    build(n, *v)
