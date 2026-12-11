class_name CharacterModel
extends Node3D
## Animated player character: user supplied rigged mannequin with merged clips
## (tools/blender/merge_animations.py). Tinted per background.
## Falls back to the procedural PlayerVisual placeholder if the model is missing.

const MODEL := "res://assets/models/characters/mannequin.glb"
const TINT := {"hunter": Color(0.45, 0.36, 0.24), "artisan": Color(0.72, 0.55, 0.34),
	"gatherer": Color(0.45, 0.55, 0.32), "warrior": Color(0.62, 0.24, 0.18)}
## Logical state -> substring of the clip name.
const CLIPS := {"idle": "idle", "walk": "walk_1", "sprint": "sprint", "jump": "jump",
	"action": "attack", "hit": "hit", "getup": "get_up", "crouch": "crouch"}
const LOOPING := ["idle", "walk", "sprint", "crouch"]

var outfit := "gatherer"
var anim: AnimationPlayer
var _fallback: PlayerVisual
var _meshes: Array[GeometryInstance3D] = []
var _names := {}
var _state := ""
var _oneshot := 0.0

func _ready() -> void:
	if not ResourceLoader.exists(MODEL):
		_fallback = PlayerVisual.new()
		_fallback.outfit = outfit
		add_child(_fallback)
		return
	var m: Node3D = load(MODEL).instantiate()
	m.rotation.y = PI  # glTF faces +Z, the player faces -Z
	add_child(m)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = TINT.get(outfit, TINT.gatherer)
	tint.roughness = 0.85
	for gi in m.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(gi)
		var mi: MeshInstance3D = gi
		# Surface 0 is the body (M_Main) -> outfit colour; joints keep their colour.
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			mi.set_surface_override_material(0, tint)
		if mi.mesh and mi.mesh.get_surface_count() > 1:
			var joints := StandardMaterial3D.new()
			joints.albedo_color = Color(0.3, 0.22, 0.15)  # leather wraps
			joints.roughness = 0.9
			mi.set_surface_override_material(1, joints)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	anim = aps[0]
	for logical in CLIPS:
		for n in anim.get_animation_list():
			if n.to_lower().contains(CLIPS[logical]):
				_names[logical] = n
				var a: Animation = anim.get_animation(n)
				a.loop_mode = Animation.LOOP_LINEAR if logical in LOOPING else Animation.LOOP_NONE
				break
	_play("idle")

func set_first_person(fp: bool) -> void:
	if _fallback:
		_fallback.set_first_person(fp)
		return
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func play_oneshot(logical: String) -> void:
	if anim and _names.has(logical):
		_state = logical
		anim.play(_names[logical], 0.1)
		_oneshot = anim.get_animation(_names[logical]).length

func animate(delta: float, speed: float, on_floor: bool, action: float) -> void:
	if _fallback:
		_fallback.animate(delta, speed, on_floor, action)
		return
	if anim == null:
		return
	if action > 0.4 and _state != "action":
		play_oneshot("action")
	_oneshot -= delta
	if _oneshot > 0.0:
		return
	var want := "idle"
	if not on_floor:
		want = "jump"
	elif speed > 4.5:
		want = "sprint"
	elif speed > 0.4:
		want = "walk"
	_play(want)
	if want == "walk":
		anim.speed_scale = clampf(speed / 3.0, 0.6, 1.4)
	else:
		anim.speed_scale = 1.0

func _play(logical: String) -> void:
	if logical == _state or not _names.has(logical):
		return
	_state = logical
	anim.play(_names[logical], 0.2)
