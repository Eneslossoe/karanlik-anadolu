class_name Seasons
extends Node3D
## Season visuals and winter cold. Autumn browns the meadows, winter lays
## snow on the ground (terrain shader), lets snow fall around the camera and
## makes the cold bite: away from a fire or a house, without a fur cloak,
## you lose health slowly.

var world: World
var season := -1
var _snow: GPUParticles3D
var _cold_t := 0.0

static func apply(w: World, ns: int) -> void:
	var s: Seasons = w.get_node_or_null("Seasons")
	if s == null:
		s = Seasons.new()
		s.name = "Seasons"
		s.world = w
		w.add_child(s)
	s._set_season(ns)

func _set_season(ns: int) -> void:
	season = ns
	if world.chunks and world.chunks.terrain_mat:
		var tw := create_tween()
		var m: ShaderMaterial = world.chunks.terrain_mat
		tw.tween_method(func(x: float): m.set_shader_parameter("snow", x),
			float(m.get_shader_parameter("snow") if m.get_shader_parameter("snow") != null else 0.0),
			1.0 if ns == 3 else 0.0, 4.0)
		m.set_shader_parameter("autumn", 1.0 if ns == 2 else 0.0)
	if ns == 3 and _snow == null and Settings.preset != "mobile_low":
		_snow = _make_snow()
		add_child(_snow)
	elif ns != 3 and _snow:
		_snow.queue_free()
		_snow = null

func _make_snow() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 900 if Settings.preset.begins_with("pc") else 350
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 1, 24)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -0.4, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.85)
	q.material = mat
	p.draw_pass_1 = q
	return p

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _snow and cam:
		_snow.global_position = cam.global_position + Vector3(0, 12, 0)
	_cold_t -= delta
	if _cold_t > 0.0:
		return
	_cold_t = 1.0
	var me := Game.local_player as Player
	if me and season == 3 and not warm(me.global_position):
		var night: bool = world.time_of_day < 6.0 or world.time_of_day > 20.0
		me.damage(0.45 if night else 0.18, "")
		me.stats.stamina = maxf(0.0, me.stats.stamina - 1.5)
		if world.hud and world.hud.has_method("set_cold"):
			world.hud.set_cold(true)
	elif world.hud and world.hud.has_method("set_cold"):
		world.hud.set_cold(false)

## Warm: by a lit fire, inside a finished house, in a cave, or wearing fur.
func warm(p: Vector3) -> bool:
	var inv: Inventory = world.my_inventory()
	if inv and inv.count("fur_cloak") > 0:
		return true
	if world.near_lit_fire(p, 7.0) or Caves.cave_at(p) != "":
		return true
	for sid in world.structures:
		var s: Dictionary = world.structures[sid]
		if s.t in ["house", "kitchen", "smithy"] and Quests.complete(s) and Vector2(s.p.x - p.x, s.p.z - p.z).length() < 3.2:
			return true
	return false
