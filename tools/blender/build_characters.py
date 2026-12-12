"""Build the playable character GLBs from Quaternius CC0 kits.

  base body (Universal Base Characters) + outfit (Modular Character Outfits -
  Fantasy) + hair (rigged to head bone) + clips (Universal Animation Library,
  and Universal Animation Library 2 for combat/farming, plus a few clips
  from the user's own mannequin.glb on the same skeleton)

Base body is cut to head + hands (the outfits carry their own skin), the
junk "Icosphere" helpers are dropped, textures are capped and exported as JPEG.

Usage: python build_characters.py <ubc_dir> <outfits_dir> <ual_glb> <ual2_glb> <user_mannequin_glb> <out_dir>
"""
import os, sys
import bpy, bmesh

UBC, OUTF, UAL, UAL2, USER, OUT = sys.argv[-6:]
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
## UAL2: sword combo, block, dodge dash, knockback, farming and chopping.
UAL2_CLIPS = {
    "Sword_Regular_A": "slash_a", "Sword_Regular_B": "slash_b", "Sword_Regular_C": "slash_c",
    "Sword_Heavy_Combo": "heavy", "Sword_Block": "sword_block", "Sword_Dash": "dash",
    "Idle_Shield_Loop": "guard", "Idle_Shield_Break": "guard_break", "Hit_Knockback": "knockback",
    "Melee_Hook": "hook", "Farm_Harvest": "harvest", "Farm_PlantSeed": "plant",
    "Farm_Watering": "water", "TreeChopping_Loop": "chop", "Consume": "consume",
    "Walk_Carry_Loop": "carry",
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
    """Keep only the head and hands of the base body.

    The Fantasy outfits are complete bodies of their own: their arm, leg and
    torso pieces already carry skin where the outfit is bare. Keeping the base
    body under them made two skins z-fight ("a character inside the
    character"). Cut the body at the outfit's collar and cuffs instead.
    """
    pts = [c.matrix_world @ v.co for c in cloth for v in c.data.vertices
           if not any(k in c.name for k in ("Head", "Hood", "Hat", "Helmet"))]
    print("  cloth:", [c.name for c in cloth])
    top = max(p.z for p in pts if abs(p.x) < 0.25)   # collar height
    cuff = max(abs(p.x) for p in pts)                 # sleeve end (T-pose)
    bb = bmesh.new()
    bb.from_mesh(body.data)
    mw = body.matrix_world

    def keep(p):
        if abs(p.x) >= cuff - 0.03:            # hands
            return True
        if p.z >= top + 0.05:                  # head
            return True
        return p.z >= top - 0.035 and abs(p.x) < 0.075   # neck only, not shoulders
    kill = [v for v in bb.verts if not keep(mw @ v.co)]
    bmesh.ops.delete(bb, geom=kill, context="VERTS")
    bb.to_mesh(body.data)
    print("  collar %.3f cuff %.3f skin verts removed: %d" % (top, cuff, len(kill)))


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
    for path, table in ((UAL, UAL_CLIPS), (UAL2, UAL2_CLIPS), (USER, USER_CLIPS)):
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
