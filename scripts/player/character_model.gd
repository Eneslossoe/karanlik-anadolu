class_name CharacterModel
extends Node3D
## Animated player character built from Quaternius CC0 kits
## (tools/blender/build_characters.py): base body + outfit + hair + Universal
## Animation Library clips. Outfit follows the background, body follows `look`.
## Holds the equipped tool in the right hand. Falls back to the procedural
## PlayerVisual placeholder if the model is missing.

const DIR := "res://assets/models/characters/quaternius/"
const OUTFIT := {"hunter": "ranger", "warrior": "ranger", "artisan": "peasant", "gatherer": "peasant"}
## Logical state -> clip name in the GLB.
const CLIPS := {"idle": "idle", "walk": "walk", "jog": "jog", "sprint": "sprint", "jump": "jump",
	"jump_start": "jump_start", "land": "jump_land", "action": "attack", "punch": "punch",
	"gather": "interact", "pickup": "pickup", "hit": "hit", "getup": "get_up", "death": "death",
	"crouch": "crouch_idle", "crouch_walk": "crouch_walk", "roll": "roll", "swim": "swim",
	"swim_idle": "swim_idle", "sit": "sit", "work": "kneel_work", "block": "block",
	"armed_idle": "sword_idle",
	# Universal Animation Library 2: melee, guard, farming.
	"slash_a": "slash_a", "slash_b": "slash_b", "slash_c": "slash_c", "heavy": "heavy",
	"lunge": "dash", "guard": "guard", "block_hit": "sword_block", "guard_break": "guard_break",
	"knockback": "knockback", "hook": "hook", "harvest": "harvest", "plant": "plant",
	"water": "water", "chop": "chop", "consume": "consume", "carry": "carry"}
const LOOPING := ["idle", "armed_idle", "walk", "jog", "sprint", "jump", "crouch", "crouch_walk", "swim",
	"swim_idle", "sit", "work", "guard", "chop", "carry"]
## Fraction of each strike clip at which the blow lands (timed playback).
const CONTACT := {"action": 0.27, "slash_a": 0.35, "slash_b": 0.38, "lunge": 0.34, "punch": 0.3,
	"hook": 0.55, "heavy": 0.1}
## Held tool models (Quaternius Medieval Weapons, CC0).
const TOOLS := {"stone_axe": "Axe_Small", "stone_pick": "Hammer_Small", "spear": "Spear",
	"bow": "Bow_Wooden", "knife": "Dagger", "bronze_axe": "Axe_Small", "bronze_pick": "Hammer_Small",
	"bronze_sword": "Sword", "bronze_spear": "Spear", "hammer": "Hammer_Small"}
## Items drawn with the same model but bronze-coloured metal.
const BRONZE := ["bronze_axe", "bronze_pick", "bronze_sword", "bronze_spear"]

var outfit := "gatherer"
var look := "m"
var hair_seed := ""
## Monster variants (goblins): skin and eye colour multipliers, white = human.
var skin_tint := Color.WHITE
var eye_tint := Color.WHITE
const HAIR := [Color(0.16, 0.1, 0.06), Color(0.08, 0.06, 0.05), Color(0.3, 0.18, 0.09), Color(0.12, 0.08, 0.05)]
var anim: AnimationPlayer
var skeleton: Skeleton3D
var _fallback: PlayerVisual
var _meshes: Array[GeometryInstance3D] = []
var _state := ""
var _oneshot := 0.0
var _hand: BoneAttachment3D
var _held := ""
var _model: Node3D
## The forward swim clip lies flat at hip height: lift it to the surface.
const SWIM_LIFT := 0.98

static func model_path(bg: String, lk: String) -> String:
	return DIR + "%s_%s.glb" % ["female" if lk == "f" else "male", OUTFIT.get(bg, "peasant")]

func _ready() -> void:
	var path := model_path(outfit, look)
	if not ResourceLoader.exists(path):
		_fallback = PlayerVisual.new()
		_fallback.outfit = outfit
		add_child(_fallback)
		return
	var m: Node3D = load(path).instantiate()
	m.rotation.y = PI  # glTF faces +Z, the player faces -Z
	add_child(m)
	_model = m
	var hair: Color = HAIR[hash(hair_seed) % HAIR.size()]
	for gi in m.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(gi)
		var mi: MeshInstance3D = gi
		for si in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(si)
			# Quaternius hair textures are greyscale, tinted by the material colour.
			if mat is BaseMaterial3D and mat.resource_name.contains("Hair"):
				var hm: BaseMaterial3D = mat.duplicate()
				hm.albedo_color = hair
				mi.set_surface_override_material(si, hm)
			elif mat is BaseMaterial3D and skin_tint != Color.WHITE and mat.resource_name.contains("Superhero"):
				var sm: BaseMaterial3D = mat.duplicate()
				sm.albedo_color = skin_tint
				mi.set_surface_override_material(si, sm)
			elif mat is BaseMaterial3D and eye_tint != Color.WHITE and mat.resource_name.contains("Eye"):
				var em: BaseMaterial3D = mat.duplicate()
				em.albedo_color = eye_tint
				em.emission_enabled = true
				em.emission = eye_tint
				em.emission_energy_multiplier = 1.5
				mi.set_surface_override_material(si, em)
	var sk := m.find_children("*", "Skeleton3D", true, false)
	if not sk.is_empty():
		skeleton = sk[0]
		_hand = BoneAttachment3D.new()
		_hand.bone_name = "hand_r"
		skeleton.add_child(_hand)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	anim = aps[0]
	for logical in CLIPS:
		if anim.has_animation(CLIPS[logical]):
			anim.get_animation(CLIPS[logical]).loop_mode = \
				Animation.LOOP_LINEAR if logical in LOOPING else Animation.LOOP_NONE
	_play("idle")

func has_clip(logical: String) -> bool:
	return anim != null and CLIPS.has(logical) and anim.has_animation(CLIPS[logical])

## Shows `item_id`'s model in the right hand ("" hides it).
func hold(item_id: String) -> void:
	if _hand == null or item_id == _held:
		return
	_held = item_id
	for c in _hand.get_children():
		c.queue_free()
	if not TOOLS.has(item_id):
		return
	var n := AssetLibrary.instance(TOOLS[item_id])
	if n == null:
		return
	_hand.add_child(n)
	if item_id in BRONZE:
		_bronze(n)
	n.transform = _grip_transform(HOLD_AT.get(item_id, 0.12))
	if item_id in FLIP:
		# These models are authored blade-down: turn them so the blade leads.
		var c := n.transform * Vector3(0, HOLD_AT.get(item_id, 0.12), 0)
		n.transform = Transform3D(Basis(n.transform.basis.x.normalized(), PI), Vector3.ZERO) * Transform3D(Basis(), -c) * n.transform
		n.transform.origin += c

## Tool models stand on +Y with the grip end at the origin. The fist's axis
## runs from the pinky knuckle to the index knuckle; put the tool along it,
## through the middle of the fist, `hold` metres up from its grip end.
const FLIP := ["spear", "bronze_sword", "bronze_spear"]
const HOLD_AT := {"bronze_spear": 0.7, "hammer": 0.1, "bronze_axe": 0.1, "bronze_pick": 0.1, "bronze_sword": 0.8, "stone_axe": 0.1, "stone_pick": 0.1, "spear": 0.7, "bow": 0.55, "knife": 0.06}

func _grip_transform(hold: float) -> Transform3D:
	var sk := skeleton
	var h := sk.find_bone("hand_r")
	var hr := sk.get_bone_global_rest(h)
	var inv := hr.affine_inverse()
	var li := inv * sk.get_bone_global_rest(sk.find_bone("index_01_r")).origin
	var lp := inv * sk.get_bone_global_rest(sk.find_bone("pinky_01_r")).origin
	var lm := inv * sk.get_bone_global_rest(sk.find_bone("middle_01_r")).origin
	var axis := (li - lp).normalized()
	var basis := Basis(Quaternion(Vector3.UP, axis))
	# Undo any scale on the armature so tools keep their real size.
	var sc := sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 1.0
	var bone_len := lm.length()
	var centre := lm * 0.8 + _palm_dir(inv, sk) * bone_len * 0.25
	return Transform3D(basis.scaled(Vector3.ONE / maxf(sc, 0.0001)), centre - axis * hold / maxf(sc, 0.0001))

func _palm_dir(inv: Transform3D, sk: Skeleton3D) -> Vector3:
	var lt := inv * sk.get_bone_global_rest(sk.find_bone("thumb_01_r")).origin
	var lm := inv * sk.get_bone_global_rest(sk.find_bone("middle_01_r")).origin
	return (lt - lm.project(lt)).normalized() if lt.length() > 0.0 else Vector3.ZERO

func set_first_person(fp: bool) -> void:
	if _fallback:
		_fallback.set_first_person(fp)
		return
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Plays a clip once. `speed` scales it; `hold` overrides how long it blocks
## the locomotion states (seconds, default: the clip length / speed).
func play_oneshot(logical: String, speed := 1.0, hold := -1.0) -> void:
	if _fallback:
		_fallback.flash_action(hold if hold > 0.0 else 0.45)
		return
	if has_clip(logical):
		_state = logical
		_freeze = 0.0
		anim.speed_scale = speed
		anim.play(CLIPS[logical], 0.08)
		_oneshot = anim.get_animation(CLIPS[logical]).length / maxf(speed, 0.05) if hold < 0.0 else hold
		if logical == "death":
			_oneshot = 1e9

## Plays a strike clip so that its blow lands `windup` seconds from now.
## Returns the speed used.
func play_strike(logical: String, windup: float, hold := -1.0) -> float:
	if not has_clip(logical) and not _fallback:
		logical = "action"
	var ln := anim.get_animation(CLIPS[logical]).length if anim and has_clip(logical) else 1.0
	var spd := clampf(ln * float(CONTACT.get(logical, 0.35)) / maxf(windup, 0.05), 0.35, 2.6)
	play_oneshot(logical, spd, hold)
	return spd

func clear_oneshot() -> void:
	_oneshot = 0.0

func busy() -> bool:
	return _oneshot > 0.0

## Hit-stop: freezes the pose for a moment when a blow connects.
var _freeze := 0.0
var _freeze_speed := 1.0
func freeze(t: float) -> void:
	if anim == null:
		return
	if _freeze <= 0.0:
		_freeze_speed = anim.speed_scale
	_freeze = t
	anim.speed_scale = 0.0

func animate(delta: float, speed: float, on_floor: bool, action: float, in_water := false, crouch := false,
		guard := false) -> void:
	if _fallback:
		_fallback.animate(delta, speed, on_floor, action)
		return
	if anim == null:
		return
	if _freeze > 0.0:
		_freeze -= delta
		if _freeze <= 0.0:
			anim.speed_scale = _freeze_speed
		return
	if action > 0.4 and _state != "action" and _state != "gather" and _oneshot <= 0.0:
		play_oneshot("action" if _held != "" else "gather")
	_oneshot -= delta
	if _model:
		var lift := SWIM_LIFT if _state == "swim" else 0.0
		_model.position.y = move_toward(_model.position.y, lift, delta * 1.5)
	if _oneshot > 0.0:
		return
	var want := "armed_idle" if _held != "" else "idle"
	if guard and not in_water and on_floor:
		want = "guard"
	elif in_water:
		want = "swim" if speed > 0.4 else "swim_idle"
	elif not on_floor:
		want = "jump"
	elif crouch:
		want = "crouch_walk" if speed > 0.3 else "crouch"
	elif speed > 5.0:
		want = "sprint"
	elif speed > 3.9:
		want = "jog"
	elif speed > 0.4:
		want = "walk"
	_play(want)
	if want == "walk":
		anim.speed_scale = clampf(speed / 2.6, 0.6, 1.5)
	elif want == "crouch_walk":
		anim.speed_scale = clampf(speed / 1.6, 0.6, 1.5)
	else:
		anim.speed_scale = 1.0

func _play(logical: String) -> void:
	if logical == _state or not has_clip(logical):
		return
	_state = logical
	anim.play(CLIPS[logical], 0.2)

## Recolour the grey metal parts of a tool model as bronze; wood stays wood.
static func _bronze(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for si in mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(si) as BaseMaterial3D
			if m == null:
				continue
			var c := m.albedo_color
			var tex_metal := m.albedo_texture != null and m.metallic > 0.3
			if (c.s < 0.18 and c.v > 0.35) or tex_metal:
				var b := m.duplicate() as BaseMaterial3D
				b.albedo_color = Color(0.78, 0.5, 0.24)
				b.metallic = 0.75
				b.roughness = 0.38
				(mi as MeshInstance3D).set_surface_override_material(si, b)
