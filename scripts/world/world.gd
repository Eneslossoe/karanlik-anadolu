class_name World
extends Node3D
## Root of a running game. Same node path on every peer (/root/Main/World), so
## all gameplay RPCs live here.
##
## Authority model:
##  * Host owns inventories, resources, structures, storages, loot, time.
##  * Each player owns its own movement and survival stats; the host relays
##    movement to the other peers and keeps the latest stats for saving.
##  * Clients only send requests (request_*); the host validates and broadcasts.

const DAY_LENGTH := 1440.0   ## real seconds per in-game day (24 min)
const PLAYER_INV := 24
const STORAGE_INV := 30
const FIRE_INV := 4
const HOTBAR := 6
const FUEL_PER_WOOD := 60.0      ## seconds a log keeps the fire going
const COOK_TIME := 20.0          ## seconds per piece of meat in the fire
const REACH := 6.0

const RES_TYPES := {
	"common_tree":  {"name": "Meşe Ağacı", "item": "wood", "per_hit": 2, "hp": 8, "respawn": 600.0,
		"skill": "woodcutting", "tool": "axe", "verb": "Odun kes"},
	"pine":         {"name": "Karaçam", "item": "wood", "per_hit": 2, "hp": 9, "respawn": 600.0,
		"skill": "woodcutting", "tool": "axe", "verb": "Odun kes"},
	"twisted_tree": {"name": "Yaşlı Zeytin", "item": "wood", "per_hit": 3, "hp": 10, "respawn": 800.0,
		"skill": "woodcutting", "tool": "axe", "verb": "Odun kes"},
	"dead_tree":    {"name": "Kuru Ağaç", "item": "wood", "per_hit": 2, "hp": 4, "respawn": 500.0,
		"skill": "woodcutting", "tool": "axe", "verb": "Odun topla"},
	"rock":         {"name": "Kireçtaşı Kaya", "item": "stone", "per_hit": 2, "hp": 10, "respawn": 900.0,
		"skill": "mining", "tool": "pick", "verb": "Taş kır"},
	"pebbles":      {"name": "Çakıl Taşları", "item": "stone", "per_hit": 1, "hp": 2, "respawn": 400.0,
		"skill": "mining", "verb": "Taş topla"},
	"berry_bush":   {"name": "Yaban Meyvesi Çalısı", "item": "berries", "per_hit": 1, "hp": 4,
		"respawn": 420.0, "skill": "foraging", "bonus": {"fiber": 1}, "verb": "Topla"},
	"fiber_plant":  {"name": "Lifli Bitki", "item": "fiber", "per_hit": 2, "hp": 3,
		"respawn": 360.0, "skill": "foraging", "verb": "Lif topla"},
	"mushroom":     {"name": "Mantar", "item": "mushroom", "per_hit": 2, "hp": 2,
		"respawn": 480.0, "skill": "foraging", "verb": "Topla"},
}
const LOOT := {"flatbread": 3, "empty_skin": 1, "berries": 3}

signal inventory_changed(key: String)
signal skills_changed

var config := {}
var tg: TerrainGen
var chunks: ChunkManager
var settlement: SettlementBuilder
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var hud: Node
var animals: Animals
var caves: Caves
var npcs: Npcs

## Quest / village state shared by everyone (see Quests).
var village := {"quest": 0, "rep": 0, "flags": {}, "kills": {}, "villagers": {}, "side": {}, "day": 1,
	"hungry": false}
var _fx_res := {}                ## resource id -> true: play the fall / break effect
var _tick_t := 0.0
var _last_hour := -1
var _raid_n := 0
var _rng := RandomNumberGenerator.new()

var time_of_day := 8.5           ## hours
var resources: Array = []        ## [{t, p, y, s}]
var res_hp := {}                 ## id -> hp (only damaged ones)
var res_timer := {}              ## host: id -> seconds until respawn
var structures := {}             ## sid -> {t, p, r, state}
var structure_nodes := {}        ## sid -> Node3D
var next_sid := 1
var inventories := {}            ## key -> Inventory
var loot_taken := {}             ## loot index -> true
var loot_nodes := {}
var my_skills := {}

# Host only.
var ready_peers: Array[int] = []
var pinfo := {}                  ## peer -> {name, background, skills, stats, spawn}
var saved_players := {}          ## name -> saved data
var slot := ""
var _time_sync := 0.0
var _autosave := 300.0

var players_node: Node3D
var structures_node: Node3D

## Host: {"host": true, "slot": str, "seed": int, "save": dict}
## Client: {"host": false, "welcome": dict}
func setup(p_config: Dictionary) -> void:
	config = p_config

func _ready() -> void:
	name = "World"
	Game.world = self
	var seed := 0
	if config.host:
		slot = config.slot
		var save: Dictionary = config.get("save", {})
		seed = int(save.get("seed", config.get("seed", 1200)))
	else:
		seed = int(config.welcome.seed)
		time_of_day = float(config.welcome.time)
	var t0 := Time.get_ticks_msec()
	tg = TerrainGen.new(seed)
	tg.build()
	_build_environment()
	_build_terrain()
	_build_water()
	settlement = SettlementBuilder.new(tg)
	add_child(settlement.build())
	_build_backdrop()
	# Caves first, so trees and rocks keep clear of the mouths.
	caves = Caves.new()
	caves.setup(self)
	add_child(caves)
	caves.build()
	_gen_resources()
	_place_loot()
	animals = Animals.new()
	animals.setup(self)
	add_child(animals)
	animals.spawn_all()
	_build_nomad_camp()
	npcs = Npcs.new()
	npcs.setup(self)
	add_child(npcs)
	npcs.spawn_all()
	players_node = Node3D.new()
	players_node.name = "Players"
	add_child(players_node)
	structures_node = Node3D.new()
	structures_node.name = "Structures"
	add_child(structures_node)
	chunks.build_far()
	print("[World] built in %d ms, seed %d, %d resources" % [Time.get_ticks_msec() - t0, seed, resources.size()])
	if not Game.user_args().has("--no-hud"):
		hud = preload("res://scripts/ui/hud.gd").new()
		add_child(hud)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	if config.host:
		_host_start(config.get("save", {}))
	else:
		client_ready.rpc_id(1)

func _exit_tree() -> void:
	Sfx.stop_ambience()
	if Game.world == self:
		Game.world = null
		Game.local_player = null

# ------------------------------------------------------------------ building

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.55, 0.85)
	sm.sky_horizon_color = Color(0.75, 0.84, 0.9)
	sm.ground_horizon_color = Color(0.7, 0.75, 0.75)
	sm.ground_bottom_color = Color(0.2, 0.18, 0.15)
	sm.sun_angle_max = 20.0
	sm.sky_curve = 0.12
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.86, 0.8, 0.7)
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_density = 0.0016
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.3
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.85, 0.85, 0.8)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 120.0
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = 0.8
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.55, 0.65, 0.9)
	moon.shadow_enabled = false
	add_child(moon)
	_update_sun()

func _build_terrain() -> void:
	chunks = ChunkManager.new()
	chunks.name = "Terrain"
	add_child(chunks)
	chunks.setup(self, tg)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var cs := CollisionShape3D.new()
	cs.shape = tg.build_collision()
	body.add_child(cs)
	add_child(body)

func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 4.0
	var w := 16.0
	var z := -float(TerrainGen.HALF)
	while z < TerrainGen.HALF:
		var xa := tg.river_x(z)
		var xb := tg.river_x(z + step)
		var a0 := Vector3(xa - w, TerrainGen.WATER, z)
		var a1 := Vector3(xa + w, TerrainGen.WATER, z)
		var b0 := Vector3(xb - w, TerrainGen.WATER, z + step)
		var b1 := Vector3(xb + w, TerrainGen.WATER, z + step)
		for v in [[a0, Vector2(0, z)], [a1, Vector2(w * 2, z)], [b0, Vector2(0, z + step)],
				[a1, Vector2(w * 2, z)], [b1, Vector2(w * 2, z + step)], [b0, Vector2(0, z + step)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
		z += step
	var mi := MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/water.gdshader")
	for p in ["n1", "n2"]:
		var nt := NoiseTexture2D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.03 if p == "n1" else 0.05
		nt.noise = n
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 4.0
		m.set_shader_parameter(p, nt)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Meshy mountain peaks on the horizon beyond the playable edge.
func _build_backdrop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tg.seed + 5
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(TerrainGen.HALF + 45.0, TerrainGen.HALF + 105.0)
		var n := AssetLibrary.instance(AssetLibrary.VARIANTS.rock[i % 3])
		var s := rng.randf_range(32.0, 48.0)
		n.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.5, s, s * 1.5)),
			Vector3(cos(a) * r, -6.0, sin(a) * r))
		for mi in n.find_children("*", "GeometryInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)

func _gen_resources() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tg.seed * 31 + 7
	for i in 25000:
		var x := rng.randf_range(-TerrainGen.HALF + 30, TerrainGen.HALF - 30)
		var z := rng.randf_range(-TerrainGen.HALF + 30, TerrainGen.HALF - 30)
		if tg.in_settlement(x, z, 6.0) or tg.river_dist(x, z) < 13.0 or tg.in_nomad_camp(x, z, 8.0):
			continue
		var h := tg.height_at(x, z)
		var slope := tg.slope_at(x, z)
		var forest := tg.forest.get_noise_2d(x, z)
		var rocky := 1.0 - smoothstep(30.0, 110.0, Vector2(x, z).distance_to(TerrainGen.ROCKY))
		var roll := rng.randf()
		var t := ""
		if rocky > 0.25:
			if roll < 0.18 * rocky:
				t = "rock"
			elif roll < 0.26 * rocky:
				t = "pebbles"
			elif roll < 0.29 * rocky and slope < 0.3:
				t = "dead_tree"
		elif slope > 0.35:
			if roll < 0.08:
				t = "rock"
		elif forest > 0.18:
			if roll < 0.42:
				t = "pine" if h > 13.0 or rng.randf() < 0.3 else "common_tree"
			elif roll < 0.47:
				t = "mushroom"
			elif roll < 0.52:
				t = "fiber_plant"
			elif roll < 0.56:
				t = "berry_bush"
		elif forest > -0.05:
			if roll < 0.06:
				t = "twisted_tree"
			elif roll < 0.11:
				t = "common_tree"
			elif roll < 0.15:
				t = "berry_bush"
			elif roll < 0.19:
				t = "fiber_plant"
		else:
			if roll < 0.012:
				t = "twisted_tree"
			elif roll < 0.02:
				t = "dead_tree"
			elif roll < 0.035:
				t = "pebbles"
			elif roll < 0.05:
				t = "fiber_plant"
		if t == "":
			continue
		var near := false
		for cm in caves.mouths.values():
			if Vector2(cm.p.x, cm.p.z).distance_to(Vector2(x, z)) < 22.0:
				near = true
		if near:
			continue
		var min_d := 5.0 if t.ends_with("tree") or t == "pine" else 2.5
		for j in range(maxi(0, resources.size() - 80), resources.size()):
			if Vector2(resources[j].p.x, resources[j].p.z).distance_to(Vector2(x, z)) < min_d:
				near = true
				break
		if near:
			continue
		resources.append({"t": t, "p": Vector3(x, h, z), "y": rng.randf() * TAU,
			"s": rng.randf_range(0.8, 1.2), "v": rng.randi() % 8})
	# Guaranteed starter resources just outside the settlement walls.
	var c := Vector3(TerrainGen.SETTLEMENT.x, 0, TerrainGen.SETTLEMENT.y)
	var starter := [["common_tree", Vector3(58, 0, 8)], ["twisted_tree", Vector3(64, 0, -8)],
		["pine", Vector3(55, 0, -18)], ["berry_bush", Vector3(52, 0, 2)],
		["fiber_plant", Vector3(50, 0, -9)], ["pebbles", Vector3(48, 0, 16)],
		["rock", Vector3(60, 0, 22)], ["pebbles", Vector3(-52, 0, 10)],
		["berry_bush", Vector3(-50, 0, -6)], ["common_tree", Vector3(-58, 0, -14)],
		["mushroom", Vector3(56, 0, -12)], ["fiber_plant", Vector3(-55, 0, -20)],
		["dead_tree", Vector3(-48, 0, 24)], ["rock", Vector3(-60, 0, 26)]]
	for e in starter:
		var p: Vector3 = c + e[1]
		p.y = tg.height_at(p.x, p.z)
		resources.append({"t": e[0], "p": p, "y": rng.randf() * TAU, "s": 1.0, "v": rng.randi() % 8})
	for id in resources.size():
		chunks.register_resource(id, resources[id].p)

func resource_model(id: int) -> String:
	var r: Dictionary = resources[id]
	return AssetLibrary.model_for(r.t, int(r.get("v", 0)))

func resource_alive(id: int) -> bool:
	return int(res_hp.get(id, RES_TYPES[resources[id].t].hp)) > 0

func resource_transform(id: int) -> Transform3D:
	var r: Dictionary = resources[id]
	var sc: float = r.s * float(AssetLibrary.TYPE_SCALE.get(r.t, 1.0))
	return Transform3D(Basis(Vector3.UP, r.y).scaled(Vector3.ONE * sc), r.p - Vector3(0, 0.1, 0))

func make_resource_node(id: int) -> Node3D:
	var r: Dictionary = resources[id]
	var body := Interactable.new()
	body.kind = "resource"
	body.ref = id
	body.name = "R%d" % id
	body.transform = resource_transform(id)
	var mid := resource_model(id)
	var model := AssetLibrary.instance(mid)
	body.add_child(model)
	var cs := CollisionShape3D.new()
	if r.t.ends_with("_tree") or r.t == "pine":
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45 if r.t != "twisted_tree" else 1.2
		cyl.height = 4.0
		cs.shape = cyl
		cs.position.y = 2.0
	elif r.t == "rock":
		cs.shape = AssetLibrary.convex_shape(mid, model)
	else:
		var sph := SphereShape3D.new()
		sph.radius = {"pebbles": 0.25, "mushroom": 0.35, "fiber_plant": 0.6, "berry_bush": 0.8}.get(r.t, 0.5)
		cs.shape = sph
		cs.position.y = sph.radius * 0.6
	body.add_child(cs)
	return body

func _place_loot() -> void:
	for i in settlement.loot_points.size():
		var b := Interactable.new()
		b.kind = "loot"
		b.ref = i
		b.transform = settlement.loot_points[i]
		for e in [["Vase_2", Vector3(0, 0, 0)], ["Vase_4", Vector3(0.55, 0, 0.2)], ["Pot_1", Vector3(-0.5, 0, 0.25)]]:
			var v := AssetLibrary.instance(e[0])
			v.position = e[1]
			b.add_child(v)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 1.0, 0.6)
		cs.shape = bs
		cs.position.y = 0.5
		b.add_child(cs)
		add_child(b)
		loot_nodes[i] = b
	var st := Interactable.new()
	st.kind = "storage0"
	st.transform = settlement.storage_point
	st.add_child(AssetLibrary.instance("Chest_Wood"))
	var bar := AssetLibrary.instance("Barrel")
	bar.position = Vector3(1.0, 0, 0.3)
	st.add_child(bar)
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(1.8, 1.4, 1.8)
	scs.shape = sbs
	scs.position.y = 0.7
	st.add_child(scs)
	add_child(st)
	var bed := Interactable.new()
	bed.kind = "bed"
	bed.transform = settlement.bed_point
	var bcs := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(1.4, 0.7, 1.0)
	bcs.shape = bbs
	bcs.position.y = 0.35
	bed.add_child(bcs)
	add_child(bed)
	for wp in settlement.water_points:
		var w := Interactable.new()
		w.kind = "well"
		w.ref = 0
		w.position = Vector3(wp.x, tg.height_at(wp.x, wp.z), wp.z)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.3
		cyl.height = 1.2
		cs.shape = cyl
		cs.position.y = 0.6
		w.add_child(cs)
		add_child(w)

# ------------------------------------------------------------------ settings

func _apply_settings() -> void:
	Settings.apply(get_viewport(), env, sun)
	chunks.apply_settings()
	env.fog_density = 0.0016 * 450.0 / Settings.current().view_dist

# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta * 24.0 / DAY_LENGTH, 24.0)
	_update_sun()
	_update_ambience(delta)
	if not Game.is_server():
		return
	_time_sync -= delta
	if _time_sync <= 0.0:
		_time_sync = 10.0
		for p in ready_peers:
			set_time.rpc_id(p, time_of_day)
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = 1.0
		_tick_fires(1.0)
		_tick_traps(1.0)
		_tick_village()
	for id in res_timer.keys():
		res_timer[id] -= delta
		if res_timer[id] <= 0.0:
			res_timer.erase(id)
			_bcast("set_resource", [id, int(RES_TYPES[resources[id].t].hp)])
	_autosave -= delta
	if _autosave <= 0.0:
		_autosave = 300.0
		save_now()

func _update_ambience(delta: float) -> void:
	var p: Node3D = Game.local_player
	if p == null or not is_instance_valid(p):
		return
	var pos := p.global_position
	var fire := 0.0
	for sid in structures:
		var st: Dictionary = structures[sid]
		if st.t == "campfire" and st.state.get("lit", false):
			fire = maxf(fire, 1.0 - st.p.distance_to(pos) / 14.0)
	var river := clampf(1.0 - tg.river_dist(pos.x, pos.z) / 40.0, 0.0, 1.0)
	var dayl := clampf(sin((time_of_day - 6.0) / 12.0 * PI) * 3.0, 0.0, 1.0)
	var height := clampf((pos.y - 10.0) / 25.0, 0.0, 1.0)
	Sfx.set_ambience({"fire": fire * 0.9, "river": river * 0.7, "birds": dayl * 0.45 * (1.0 - height),
		"wind": 0.15 + height * 0.5 + (1.0 - dayl) * 0.15}, delta)

func _exit_ambience() -> void:
	Sfx.stop_ambience()

var _was_in_cave := false

func _update_sun() -> void:
	if sun == null:
		return
	# Sun angle: rises 6h, sets 18h.
	var a := (time_of_day - 6.0) / 12.0 * PI
	var elev := sin(a)
	sun.rotation = Vector3(-a, deg_to_rad(-35.0), 0.0)
	var day := clampf(elev * 4.0 + 0.2, 0.0, 1.0)
	var warm := 1.0 - clampf(elev * 2.5, 0.0, 1.0)
	sun.light_energy = day * 1.25
	sun.light_color = Color(1.0, 0.93, 0.82).lerp(Color(1.0, 0.6, 0.35), warm)
	sun.visible = day > 0.0
	moon.rotation = Vector3(-a + PI, deg_to_rad(20.0), 0.0)
	moon.light_energy = clampf(-elev * 2.0, 0.0, 1.0) * 0.18
	moon.visible = moon.light_energy > 0.0
	env.ambient_light_energy = lerpf(0.3, 1.1, day)
	env.background_energy_multiplier = lerpf(0.08, 1.0, day)
	env.fog_light_color = Color(0.68, 0.7, 0.72).lerp(Color(0.85, 0.6, 0.45), warm * day).lerp(Color(0.05, 0.06, 0.09), 1.0 - day)
	# Inside a cave hall: no sun or moon, only torches and a dim ambient.
	var cam := get_viewport().get_camera_3d()
	var in_cave := cam != null and Caves.cave_at(cam.global_position) != ""
	if in_cave:
		sun.visible = false
		moon.visible = false
		# Sky-sourced ambient and aerial fog would tint the hall with daylight.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.3, 0.25, 0.21)
		env.ambient_light_energy = 1.0
		env.background_energy_multiplier = 0.0
		env.fog_light_color = Color(0.02, 0.02, 0.025)
		env.fog_aerial_perspective = 0.0
		env.fog_density = 0.012
		env.volumetric_fog_enabled = false
	elif _was_in_cave:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.fog_aerial_perspective = 0.6
		env.fog_density = 0.0016 * 450.0 / Settings.current().view_dist
		env.volumetric_fog_enabled = Settings.current().vol_fog
	_was_in_cave = in_cave

# ------------------------------------------------------------------ helpers

## _bcast for an RPC that lives on another node (e.g. Animals).
func _bcast_node(node: Node, method: String, args: Array) -> void:
	for p in ready_peers:
		node.callv("rpc_id", [p, method] + args)
	node.callv(method, args)

func _bcast(method: String, args: Array) -> void:
	for p in ready_peers:
		callv("rpc_id", [p, method] + args)
	callv(method, args)

func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else 1

func _to_server(method: String, args: Array) -> void:
	if Game.is_server():
		callv(method, args)
	else:
		callv("rpc_id", [1, method] + args)

func _inv_size(key: String) -> int:
	if key.begins_with("p:"):
		return PLAYER_INV
	if key.begins_with("f:"):
		return FIRE_INV
	return STORAGE_INV

func inv_key(peer: int) -> String:
	return "p:%d" % peer

func my_inventory() -> Inventory:
	return inventories.get(inv_key(Game.my_id()))

func player_node(peer: int) -> Node3D:
	return players_node.get_node_or_null(str(peer))

static func v2a(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

static func a2v(a) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else Vector3.ZERO

func _send_inv(key: String) -> void:
	var arr: Array = inventories[key].to_array()
	if key.begins_with("p:"):
		var owner := int(key.substr(2))
		if owner == Game.my_id():
			set_inventory(key, arr)
		elif owner in ready_peers:
			set_inventory.rpc_id(owner, key, arr)
	else:
		_bcast("set_inventory", [key, arr])

func _send_skills(peer: int) -> void:
	var s: Dictionary = pinfo[peer].skills
	if peer == Game.my_id():
		set_skills(s)
	else:
		set_skills.rpc_id(peer, s)

## "+3 Wood, +1 Fiber" in the receiver's language.
func _gain_to(peer: int, items: Dictionary) -> void:
	if peer == Game.my_id():
		toast_gain(items)
	else:
		toast_gain.rpc_id(peer, items)

@rpc("authority", "reliable")
func toast_gain(items: Dictionary) -> void:
	for k in items:
		Game.item_gained.emit(k, int(items[k]))

func _toast_to(peer: int, text: String, args := []) -> void:
	if peer == Game.my_id():
		Game.toast(text, args)
	else:
		toast.rpc_id(peer, text, args)

func _gain_xp(peer: int, skill: String, amount: float) -> void:
	var s: Dictionary = pinfo[peer].skills
	var before := Skills.level(s, skill)
	s[skill] = float(s.get(skill, 0.0)) + amount
	var after := Skills.level(s, skill)
	if after > before:
		_toast_to(peer, "%s seviyesi %d!", [Skills.SKILLS[skill], after])
	_send_skills(peer)

func _in_reach(peer: int, p: Vector3, extra := 0.0) -> bool:
	var pn := player_node(peer)
	return pn != null and pn.global_position.distance_to(p) < REACH + extra

# ------------------------------------------------------------------ session (host)

func make_welcome() -> Dictionary:
	return {"seed": tg.seed, "time": time_of_day}

func _host_start(save: Dictionary) -> void:
	inventories["s:0"] = Inventory.new(STORAGE_INV)
	if not save.is_empty():
		_load_save(save)
	animals.apply_story(village.get("flags", {}))
	Seasons.apply(self, Farming.season(int(village.get("day", 1))))
	npcs.sync_people()
	pinfo[1] = _new_pinfo(Net.players[1].name, Net.players[1].background, Net.players[1].get("look", "m"))
	inventories[inv_key(1)] = _restore_inventory(pinfo[1])
	_spawn_player(1, pinfo[1].name, pinfo[1].background, pinfo[1].look, pinfo[1].pos, pinfo[1].stats)
	set_spawn(pinfo[1].spawn)
	_send_inv(inv_key(1))
	_send_inv("s:0")
	_send_skills(1)
	if save.is_empty():
		Game.toast("Terk edilmiş bir yerleşimde uyandın. Hayatta kal.")
		if hud and hud.has_method("show_story") and not Game.automation():
			hud.show_story("Karanlık Anadolu", INTRO, "Hayatta kal")

const INTRO := [
	"MÖ 1200. Hatti'nin büyük başkenti yandı, kervan yolları kesildi. Kıtlık ve karanlık Anadolu'nun üstüne çöktü.",
	"Dağlardan gelen gök gürültüsü değil: eski masallardaki tek gözlü dev, Tepegöz, Kara Mağara'da uyandı. Goblinler ve tekgözler onun karanlığıyla birlikte çoğalıyor.",
	"Terk edilmiş bir yerleşimde, elinde hiçbir şey olmadan uyandın. Batıdaki göçer obasını bul, hayatta kal, köyünü kur... ve bu karanlığı bitir.",
]
const ENDING := [
	"Tepegöz'ün tek gözü söndü. Kara Mağara'nın derinliklerinden yükselen çığlık dağlarda yankılandı ve sustu.",
	"Goblinler ormanlara dağıldı, tekgözler kayalıklardan çekildi. Göçerler ateşlerinin başında senin adını anıyor.",
	"Karanlık Anadolu'dan kalktı. Hikâye burada biter, ama köyün yaşamaya devam ediyor.",
]

## Host: a boss died. Opens the next cave, tells everyone, ends the story.
func _on_boss_killed(type: String) -> void:
	var d: Dictionary = Animals.TYPES[type]
	var cid: String = d.cave
	var flag: String = Caves.CAVES[cid].flag
	village.flags[flag] = true
	if type == "tepegoz":
		village.flags["ended"] = true
		var days := int(village.get("day", 0))
		var kills := 0
		for k in village.get("kills", {}):
			kills += int(village.kills[k])
		_bcast("story_ending", [days, kills])
	else:
		var have := 0
		for f in Caves.CAVES.kara.needs:
			if village.flags.get(f, false):
				have += 1
		_bcast("story_banner", [tr("%s yenildi!") % tr(d.name), tr("Mühür alındı (%d/2).") % have])

@rpc("authority", "reliable")
func story_banner(title: String, sub: String) -> void:
	if hud and hud.has_method("show_banner"):
		hud.show_banner(title, sub)

@rpc("authority", "reliable")
func story_ending(days: int, kills: int) -> void:
	if hud and hud.has_method("show_story"):
		var lines: Array = ENDING.duplicate()
		lines.append(tr("Hayatta kalınan gün: %d   •   Yenilen düşman: %d") % [days, kills])
		lines.append(tr("Yapım: Karanlık Anadolu ekibi. Modeller: Quaternius, Kenney (CC0), Tripo. Müzik ve sesler: OpenGameArt (CC0)."))
		hud.show_story("Son", lines, "Oynamaya devam et")
	Sfx.play("fire_ignite")

## Local: boss of the cave the camera is in, for the HUD bar.
func boss_view() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var cid := Caves.cave_at(cam.global_position)
	return {} if cid == "" else animals.boss_view(cid)

func _new_pinfo(pname: String, bg: String, look := "m") -> Dictionary:
	var spawn_i := pinfo.size() % settlement.spawn_points.size()
	var d := {"name": pname, "background": bg, "look": look, "skills": Skills.new_skills(bg),
		"stats": {"health": 100.0, "hunger": 80.0, "thirst": 75.0, "stamina": 100.0},
		"pos": settlement.spawn_points[spawn_i] + Vector3(0, 0.2, 0),
		"spawn": settlement.spawn_points[spawn_i], "inv": [], "new": true}
	if saved_players.has(pname):
		var s: Dictionary = saved_players[pname]
		d.background = s.get("background", bg)
		d.skills = s.get("skills", d.skills)
		d.stats = s.get("stats", d.stats)
		d.pos = a2v(s.get("pos")) + Vector3(0, 0.3, 0)
		d.spawn = a2v(s.get("spawn", v2a(d.spawn)))
		d.inv = s.get("inv", [])
		d.new = false
	return d

func _restore_inventory(info: Dictionary) -> Inventory:
	var inv := Inventory.new(PLAYER_INV)
	inv.reserved_front = HOTBAR
	if info.inv.is_empty() and info.new:
		inv.add("berries", 2)
	else:
		inv.from_array(info.inv)
	if Game.user_args().has("--test-kit"):
		for k in {"wood": 40, "stone": 40, "fiber": 30}.keys():
			inv.add(k, {"wood": 40, "stone": 40, "fiber": 30}[k])
	return inv

@rpc("any_peer", "reliable")
func client_ready() -> void:
	if not Game.is_server():
		return
	var id := _sender()
	if not Net.players.has(id) or id in ready_peers:
		return
	pinfo[id] = _new_pinfo(Net.players[id].name, Net.players[id].background, Net.players[id].get("look", "m"))
	inventories[inv_key(id)] = _restore_inventory(pinfo[id])
	ready_peers.append(id)
	apply_state.rpc_id(id, _state_for(id))
	_bcast("spawn_player", [id, pinfo[id].name, pinfo[id].background, pinfo[id].look, pinfo[id].pos, pinfo[id].stats])
	set_spawn.rpc_id(id, pinfo[id].spawn)
	_send_inv(inv_key(id))
	_send_skills(id)
	_bcast("toast", ["%s kampa katıldı.", [pinfo[id].name]])

func on_peer_left(id: int) -> void:
	if pinfo.has(id):
		_store_player(id)
		_bcast("toast", ["%s ayrıldı.", [pinfo[id].name]])
		pinfo.erase(id)
	ready_peers.erase(id)
	inventories.erase(inv_key(id))
	_bcast("despawn_player", [id])

func _state_for(id: int) -> Dictionary:
	var st := {}
	for sid in structures:
		st[sid] = _structure_wire(sid)
	var storages := {}
	for k in inventories:
		if k.begins_with("s:") or k.begins_with("f:"):
			storages[k] = inventories[k].to_array()
	var others := []
	for p in pinfo:
		if p != id:
			var pn := player_node(p)
			others.append([p, pinfo[p].name, pinfo[p].background, pinfo[p].look,
				pn.global_position if pn else pinfo[p].pos])
	return {"time": time_of_day, "res_hp": res_hp, "structures": st, "storages": storages,
		"loot": loot_taken.keys(), "players": others, "next_sid": next_sid,
		"animals_dead": animals.state_for_join(), "village": village}

func _structure_wire(sid: int) -> Dictionary:
	var s: Dictionary = structures[sid]
	return {"t": s.t, "p": s.p, "r": s.r, "state": s.state}

# ------------------------------------------------------------------ client side state

@rpc("authority", "reliable")
func apply_state(st: Dictionary) -> void:
	time_of_day = st.time
	for id in st.res_hp:
		set_resource(int(id), int(st.res_hp[id]))
	for sid in st.structures:
		add_structure(int(sid), st.structures[sid])
	for k in st.storages:
		set_inventory(k, st.storages[k])
	for i in st.loot:
		set_loot(int(i))
	for p in st.players:
		spawn_player(p[0], p[1], p[2], p[3], p[4], {})
	animals.apply_join_state(st.get("animals_dead", {}))
	set_village(st.get("village", village))
	Seasons.apply(self, Farming.season(int(village.get("day", 1))))

@rpc("authority", "reliable")
func set_time(t: float) -> void:
	time_of_day = t

@rpc("authority", "reliable")
func toast(text: String, args := []) -> void:
	Game.toast(text, args)

@rpc("authority", "reliable")
func set_inventory(key: String, arr: Array) -> void:
	if not inventories.has(key):
		inventories[key] = Inventory.new(_inv_size(key))
		if key.begins_with("p:"):
			inventories[key].reserved_front = HOTBAR
	inventories[key].from_array(arr)
	inventory_changed.emit(key)

@rpc("authority", "reliable")
func set_skills(s: Dictionary) -> void:
	my_skills = s
	skills_changed.emit()

@rpc("authority", "reliable")
func set_resource(id: int, hp: int) -> void:
	var before := int(res_hp.get(id, RES_TYPES[resources[id].t].hp))
	if hp >= int(RES_TYPES[resources[id].t].hp):
		res_hp.erase(id)
	else:
		res_hp[id] = hp
	if hp < before:
		var node: Node3D = chunks.resource_node(id)
		if hp <= 0 and before > 0:
			_fx_res[id] = true
		elif node:
			Fx.hit(node, resources[id].t)
	chunks.refresh_resource(id)

## ChunkManager hands over a resource node that just ran out: animate it away.
func take_resource_fx(id: int) -> bool:
	return _fx_res.erase(id)

@rpc("authority", "reliable")
func set_loot(i: int) -> void:
	loot_taken[i] = true
	if loot_nodes.has(i):
		loot_nodes[i].get_child(0).visible = false  # the big jar has been taken

@rpc("authority", "reliable")
func spawn_player(id: int, pname: String, bg: String, look: String, pos: Vector3, stats: Dictionary) -> void:
	if player_node(id):
		return
	var p: Node3D = preload("res://scripts/player/player.gd").new()
	p.name = str(id)
	p.peer_id = id
	p.display_name = pname
	p.background = bg
	p.look = look
	players_node.add_child(p)
	p.global_position = pos
	if id == Game.my_id():
		p.stats.merge(stats, true)
		chunks.force_load_around(pos)

@rpc("authority", "reliable")
func despawn_player(id: int) -> void:
	var p := player_node(id)
	if p:
		p.queue_free()

func _spawn_player(id: int, pname: String, bg: String, look: String, pos: Vector3, stats: Dictionary) -> void:
	spawn_player(id, pname, bg, look, pos, stats)

# ------------------------------------------------------------------ movement relay

## Owner -> host (unreliable). Host stores and forwards to everyone else.
@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func relay_state(pos: Vector3, yaw: float, pitch: float, anim: Vector4) -> void:
	var id := _sender()
	var pn := player_node(id)
	if pn == null or id == Game.my_id():
		return
	pn.net_update(pos, yaw, pitch, anim)
	for p in ready_peers:
		if p != id:
			player_state.rpc_id(p, id, pos, yaw, pitch, anim)

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func player_state(id: int, pos: Vector3, yaw: float, pitch: float, anim: Vector4) -> void:
	var pn := player_node(id)
	if pn and id != Game.my_id():
		pn.net_update(pos, yaw, pitch, anim)

func send_my_state(pos: Vector3, yaw: float, pitch: float, anim: Vector4) -> void:
	if Game.is_server():
		for p in ready_peers:
			player_state.rpc_id(p, 1, pos, yaw, pitch, anim)
	else:
		relay_state.rpc_id(1, pos, yaw, pitch, anim)

@rpc("any_peer", "reliable")
func report_stats(stats: Dictionary) -> void:
	var id := _sender()
	if pinfo.has(id):
		pinfo[id].stats = stats

# ------------------------------------------------------------------ interaction (local)

func prompt_for(kind: String, ref: int) -> String:
	var key := OS.get_keycode_string(Settings.key_list("interact")[0]) if not Settings.key_list("interact").is_empty() else "E"
	if Settings.use_touch_ui():
		key = tr("Etkileşim")
	return _prompt_raw(kind, ref).replace("[E]", "[%s]" % key)

func _prompt_raw(kind: String, ref: int) -> String:
	match kind:
		"resource":
			var rt: Dictionary = RES_TYPES[resources[ref].t]
			return "%s — %s [E]" % [tr(rt.name), tr(rt.verb)]
		"loot":
			return tr("Boş erzak küpleri") if loot_taken.has(ref) else tr("Erzak küpleri — Ara [E]")
		"well":
			return tr("Kuyu — Su iç / Tulum doldur [E]")
		"structure":
			var s: Dictionary = structures.get(ref, {})
			if s.is_empty():
				return ""
			var bd: Dictionary = ItemDB.BUILDABLES[s.t]
			if bd.has("work") and not Quests.complete(s):
				return tr("%s (inşaat %d/%d) — İnşa et [E] · %s") % [tr(bd.name), int(s.state.build),
					int(bd.work), ItemDB.cost_text(stage_cost(s.t, int(s.state.build)))]
			if Dynasty.is_workplace(s.t):
				var ws := Dynasty.workers_at(village, ref)
				var names := []
				for id in ws:
					names.append(tr(Dynasty.person(id).get("name", id)))
				return tr("%s — %s: %d/%d %s") % [tr(bd.name), tr(Dynasty.WORK[s.t].job), ws.size(),
					int(Dynasty.WORK[s.t].slots), ("(" + ", ".join(names) + ")") if names.size() > 0 else tr("· Köy penceresinden işçi ata")]
			match s.get("t", ""):
				"well":
					return tr("Kuyu — Su iç / Tulum doldur [E]")
				"campfire":
					return tr("Kamp ateşi (%s) — Aç [E]") % tr("yanıyor" if s.state.get("lit", false) else "sönük")
				"trap":
					return tr("Kafes tuzak — Av yakalandı! Al [E]") if s.state.get("catch", "") != "" else tr("Kafes tuzak — Boş")
				"house":
					return tr("Kerpiç ev — Doğma noktası yap [E]")
				"field":
					return field_prompt(s.state)
				"fence", "wall":
					return ""
				"storage":
					return tr("Ortak depo — Aç [E]")
				"shelter":
					return tr("Barınak — Doğma noktası yap [E]")
		"storage0":
			return tr("Ortak depo (köy) — Aç [E]")
		"bed":
			return tr("Yatak — Doğma noktası yap [E]")
		"animal":
			return animal_prompt(ref)
		"cave":
			var cid: String = Caves.ORDER[ref]
			if caves.is_open(cid):
				return tr("%s — Gir [E]") % tr(Caves.CAVES[cid].name)
			return tr("%s — Mühürlü") % tr(Caves.CAVES[cid].name)
		"cave_exit":
			return tr("Mağaradan çık [E]")
		"npc":
			var id := npcs.person(ref)
			return tr("%s — Konuş [E]") % tr(Quests.PEOPLE[id].name) if id != "" else ""
	return ""

func animal_prompt(id: int) -> String:
	return animals.prompt(id)

func local_interact(kind: String, ref: int) -> void:
	match kind:
		"animal":
			if animals.animals.has(ref) and animals.animals[ref].state == "dead":
				_to_server("request_butcher", [ref])
				if Game.local_player:
					Game.local_player.play_action("harvest")
			elif Game.local_player:
				Game.local_player.attack()
		"resource":
			_to_server("request_gather", [ref])
			if Game.local_player and ref >= 0 and ref < resources.size():
				var rt: Dictionary = RES_TYPES[resources[ref].t]
				Game.local_player.play_action("chop" if rt.has("tool") else "harvest")
		"loot":
			_to_server("request_loot", [ref])
		"well":
			drink_water()
		"structure":
			var s: Dictionary = structures.get(ref, {})
			if s.is_empty():
				return
			if ItemDB.BUILDABLES[s.t].has("work") and not Quests.complete(s):
				_to_server("request_structure", [ref])
				return
			if Dynasty.is_workplace(s.t):
				if hud and hud.has_method("open_village"):
					hud.open_village()
				return
			match s.get("t", ""):
				"well":
					drink_water()
				"storage":
					if hud:
						hud.open_storage("s:%d" % ref)
				"campfire":
					if hud:
						hud.open_fire(ref)
				"fence", "wall":
					pass
				_:
					_to_server("request_structure", [ref])
		"npc":
			if hud:
				hud.open_npc(npcs.person(ref))
		"storage0":
			if hud:
				hud.open_storage("s:0")
		"bed":
			_to_server("request_set_spawn", [-1])
		"cave":
			var cid: String = Caves.ORDER[ref]
			if not caves.is_open(cid):
				Game.toast("Kapı mühürlü. İki mühür gerekli: Goblin Reisi ve Dev.")
			else:
				_enter_cave(cid)
		"cave_exit":
			_leave_cave(Caves.ORDER[ref])

func _enter_cave(cid: String) -> void:
	var me: Player = Game.local_player
	if me == null:
		return
	me.teleport(Caves.hall_spawn(cid), PI * 0.0)
	Game.toast(Caves.CAVES[cid].name)
	if hud and hud.has_method("show_banner"):
		hud.show_banner(tr(Caves.CAVES[cid].name), tr(Caves.CAVES[cid].text))

func _leave_cave(cid: String) -> void:
	var me: Player = Game.local_player
	if me == null:
		return
	var m: Dictionary = caves.mouths[cid]
	me.teleport(caves.mouth_exit(cid), float(m.yaw) + PI)
	chunks.force_load_around(me.global_position)

func drink_water() -> void:
	if Game.local_player:
		Game.local_player.drink(30.0)
	_to_server("request_fill_skin", [])

func near_water(p: Vector3) -> bool:
	if tg.river_dist(p.x, p.z) < 16.0 and p.y < TerrainGen.WATER + 2.5:
		return true
	if _built_well_near(p, 3.5):
		return true
	for wp in settlement.water_points:
		if Vector2(wp.x, wp.z).distance_to(Vector2(p.x, p.z)) < 3.0:
			return true
	return false

## Crafting station check: "fire" (a lit campfire or a kitchen), or a finished
## workshop / tannery / smithy / kitchen within reach.
func near_station(kind: String, p: Vector3) -> bool:
	if kind == "":
		return true
	if kind == "fire" and near_lit_fire(p, 4.0):
		return true
	for sid in structures:
		var s: Dictionary = structures[sid]
		if (s.t == kind or (kind == "fire" and s.t == "kitchen")) and Quests.complete(s) and s.p.distance_to(p) < 6.0:
			return true
	return false

func near_lit_fire(p: Vector3, r := 5.0) -> bool:
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t == "campfire" and s.state.get("lit", false) and s.p.distance_to(p) < r:
			return true
	return false

# ------------------------------------------------------------------ requests (host)

@rpc("any_peer", "reliable")
func request_gather(id: int) -> void:
	if not Game.is_server() or id < 0 or id >= resources.size():
		return
	var peer := _sender()
	if not pinfo.has(peer) or not resource_alive(id) or not _in_reach(peer, resources[id].p, 2.5):
		return
	var r: Dictionary = resources[id]
	var rt: Dictionary = RES_TYPES[r.t]
	var inv: Inventory = inventories[inv_key(peer)]
	var amount := float(rt.per_hit) * Skills.yield_mult(pinfo[peer].skills, rt.skill)
	var used_tool := ""
	if rt.has("tool"):
		var best := 1.0
		for item in ItemDB.ITEMS:
			if ItemDB.ITEMS[item].get("tool", "") == rt.tool and inv.count(item) > 0:
				var m := 3.0 if int(ItemDB.ITEMS[item].get("tier", 1)) >= 2 else 2.0
				if m > best:
					best = m
					used_tool = item
		amount *= best
	var n := int(floor(amount + randf() * fmod(amount, 1.0)))
	n = maxi(1, n)
	if not inv.can_fit(rt.item, n):
		_toast_to(peer, "Envanter dolu.")
		return
	inv.add(rt.item, n)
	var got := {rt.item: n}
	if used_tool != "" and inv.wear(used_tool, 1):
		_toast_to(peer, "%s kırıldı!", [ItemDB.ITEMS[used_tool].name])
	# Copper ore shows in the rocks for those who mine them with a pick.
	if rt.get("tool", "") == "pick" and used_tool != "" and randf() < 0.22:
		inv.add("copper_ore", 1)
		got["copper_ore"] = 1
	for b in rt.get("bonus", {}):
		inv.add(b, rt.bonus[b])
		got[b] = rt.bonus[b]
	var hp := int(res_hp.get(id, rt.hp)) - 1
	_bcast("set_resource", [id, hp])
	var snd: String = {"axe": "chop", "pick": "mine"}.get(rt.get("tool", ""), "gather")
	_bcast("play_sfx_at", [snd, r.p + Vector3(0, 1.0, 0)])
	if hp <= 0:
		res_timer[id] = rt.respawn
		if snd == "chop" and r.t != "dead_tree":
			_bcast("play_sfx_at", ["tree_fall", r.p + Vector3(0, 2.0, 0)])
	_send_inv(inv_key(peer))
	_gain_to(peer, got)
	_gain_xp(peer, rt.skill, 2.0)

## Melee strike from PlayerCombat at the moment the blow lands. Damage comes
## from the held item, combat skill and the kind of strike: light combo hits
## (combo 0..2), heavy strikes (cleave, break guards). Animals decides what it
## hits, blocks, ripostes and sneak attacks.
@rpc("any_peer", "reliable")
func request_attack(origin: Vector3, dir: Vector3, held: String, kind: String, combo: int, weak: bool) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	var pn := player_node(peer)
	if pn == null or origin.distance_to(pn.global_position) > 3.0:
		return
	var inv: Inventory = inventories[inv_key(peer)]
	var dmg := 6.0
	var reach := 1.6
	if held != "" and inv.count(held) > 0:
		var d: Dictionary = ItemDB.ITEMS.get(held, {})
		dmg = float(d.get("weapon", 14.0 if d.has("tool") else 6.0))
		reach = float(d.get("reach", 2.0))
	dmg *= 1.0 + 0.08 * Skills.level(pinfo[peer].skills, "combat")
	if kind == "heavy":
		dmg *= 2.3
		reach += 0.3
	else:
		kind = "light"
		dmg *= [1.0, 1.15, 1.45][clampi(combo, 0, 2)]
	if weak:
		dmg *= 0.6
	var res := animals.melee(peer, origin, dir.normalized(), reach, dmg, kind, pn.get("crouching") == true)
	if res.result != "":
		_gain_xp(peer, "combat", 3.0 if res.result != "blocked" else 1.0)
		if held != "" and ItemDB.ITEMS.get(held, {}).has("dur") and inv.wear(held, 1):
			_toast_to(peer, "%s kırıldı!", [ItemDB.ITEMS[held].name])
			_send_inv(inv_key(peer))
	if peer == Game.my_id():
		attack_result(res.result, res.id, res.frac)
	else:
		attack_result.rpc_id(peer, res.result, res.id, res.frac)

## Host -> attacker: what the strike did ("", hit, crit, sneak, blocked, guardbreak).
@rpc("authority", "reliable")
func attack_result(result: String, id: int, frac: float) -> void:
	var me: Player = Game.local_player
	if me and me.combat:
		me.combat.on_result(result, id, frac)

## Client parried enemy `id`'s blow: the host checks it and staggers it.
@rpc("any_peer", "reliable")
func request_parry(id: int) -> void:
	if Game.is_server():
		animals.parried(_sender(), id)

## Host: an enemy blow reaches a player, who resolves block / parry / dodge.
func strike_player(peer: int, enemy_id: int, dmg: float, from: Vector3, kind: String, msg: String) -> void:
	if peer == Game.my_id():
		on_strike(enemy_id, dmg, from, kind, msg)
	elif pinfo.has(peer):
		on_strike.rpc_id(peer, enemy_id, dmg, from, kind, msg)

@rpc("authority", "reliable")
func on_strike(enemy_id: int, dmg: float, from: Vector3, kind: String, msg: String) -> void:
	var me: Player = Game.local_player
	if me and me.combat:
		me.combat.receive(enemy_id, dmg, from, kind, msg)
	elif me:
		me.damage(dmg, msg)

## Combat clips are shown on everyone's copy of the player.
@rpc("any_peer", "reliable")
func request_player_anim(clip: String, speed: float, hold: float) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	for p in ready_peers:
		if p != peer:
			player_anim.rpc_id(p, peer, clip, speed, hold)
	if peer != Game.my_id():
		player_anim(peer, clip, speed, hold)

@rpc("authority", "reliable")
func player_anim(peer: int, clip: String, speed: float, hold: float) -> void:
	var pn := player_node(peer) as Player
	if pn and peer != Game.my_id() and pn.visual:
		pn.visual.play_oneshot(clip, speed, hold)
		if clip in ["slash_a", "slash_b", "lunge", "action", "punch", "hook"]:
			Sfx.play_at("slash", pn.global_position + Vector3(0, 1.2, 0), -4.0)

@rpc("any_peer", "reliable")
func request_butcher(id: int) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer) or not animals.animals.has(id) or not _in_reach(peer, animals.animals[id].p, 1.0):
		return
	var drops := animals.butcher(id)
	if drops.is_empty():
		return
	var inv: Inventory = inventories[inv_key(peer)]
	var mult := Skills.yield_mult(pinfo[peer].skills, "hunting")
	var got := {}
	for k in drops:
		var n := int(round(drops[k] * mult))
		inv.add(k, n)
		got[k] = n
	_send_inv(inv_key(peer))
	_gain_to(peer, got)
	_gain_xp(peer, "hunting", 5.0)

## Host: hurt a player (their own peer applies it to its stats).
func damage_player(peer: int, amount: float, msg: String) -> void:
	if peer == Game.my_id():
		apply_damage(amount, msg)
	elif pinfo.has(peer):
		apply_damage.rpc_id(peer, amount, msg)

@rpc("authority", "reliable")
func apply_damage(amount: float, msg: String) -> void:
	if Game.local_player:
		Game.local_player.damage(amount, msg)

@rpc("authority", "reliable")
func play_sfx_at(id: String, p: Vector3) -> void:
	Sfx.play_at(id, p)

@rpc("any_peer", "reliable")
func request_craft(recipe: String) -> void:
	if not Game.is_server() or not ItemDB.RECIPES.has(recipe):
		return
	var peer := _sender()
	if not pinfo.has(peer):
		return
	var rc: Dictionary = ItemDB.RECIPES[recipe]
	var inv: Inventory = inventories[inv_key(peer)]
	var need_st: String = rc.get("needs", "")
	if need_st != "":
		var pn := player_node(peer)
		if pn == null or not near_station(need_st, pn.global_position):
			if need_st == "fire":
				_toast_to(peer, "Bunun için yanan bir ateşin başında olmalısın.")
			else:
				_toast_to(peer, "Bunun için %s yanında olmalısın.", [ItemDB.STATIONS[need_st]])
			return
	if not inv.has_all(rc.cost):
		_toast_to(peer, "Malzeme yetersiz.")
		return
	inv.remove_all(rc.cost)
	if not inv.can_fit(recipe, rc.out):
		for k in rc.cost:
			inv.add(k, rc.cost[k])
		_toast_to(peer, "Envanter dolu.")
		return
	inv.add(recipe, rc.out)
	for k in rc.get("returns", {}):
		inv.add(k, int(rc.returns[k]))
	_send_inv(inv_key(peer))
	var pn := player_node(peer)
	if pn:
		_bcast("play_sfx_at", ["craft", pn.global_position + Vector3(0, 1, 0)])
	_gain_to(peer, {recipe: rc.out})
	_gain_xp(peer, rc.skill, 6.0)

@rpc("any_peer", "reliable")
func request_build(type: String, pos: Vector3, rot: float) -> void:
	if not Game.is_server() or not ItemDB.BUILDABLES.has(type):
		return
	var peer := _sender()
	if not pinfo.has(peer):
		return
	var sn := Buildings.snap(structures, type, pos, rot)
	pos = sn[0]
	rot = sn[1]
	var reason := build_blocker(type, pos, rot)
	if reason == "" and not _in_reach(peer, pos, 4.0):
		reason = "Çok uzak."
	var b: Dictionary = ItemDB.BUILDABLES[type]
	var inv: Inventory = inventories[inv_key(peer)]
	if reason == "" and not b.has("work") and not inv.has_all(b.cost):
		reason = "Malzeme yetersiz: %s" % ItemDB.cost_text(b.cost)
	if reason != "":
		_toast_to(peer, reason)
		return
	if not b.has("work"):
		inv.remove_all(b.cost)
	var sid := next_sid
	next_sid += 1
	pos.y = Buildings.fit(tg, type, pos, rot).x
	var state := {}
	match type:
		"campfire":
			state = {"lit": true, "fuel": 120.0, "cook": 0.0}
		"trap":
			state = {"catch": ""}
		"field":
			state = {"crop": ""}
	if b.has("work"):
		state["build"] = 0
	structures[sid] = {"t": type, "p": pos, "r": rot, "state": state}
	if type == "storage":
		inventories["s:%d" % sid] = Inventory.new(STORAGE_INV)
	elif type == "campfire":
		inventories["f:%d" % sid] = Inventory.new(FIRE_INV)
	_bcast("add_structure", [sid, _structure_wire(sid)])
	_bcast("play_sfx_at", ["build", pos])
	if type == "storage":
		_send_inv("s:%d" % sid)
	elif type == "campfire":
		_send_inv("f:%d" % sid)
	_send_inv(inv_key(peer))
	_gain_xp(peer, "building", 8.0)

## Shared by the build preview (client) and the host validation.
func build_blocker(type: String, pos: Vector3, rot := 0.0) -> String:
	var b: Dictionary = ItemDB.BUILDABLES[type]
	if not Quests.unlocked(village, type):
		return "Bunu henüz bilmiyorsun. Göçer obasından öğren."
	if tg.river_dist(pos.x, pos.z) < 11.0 or tg.height_at(pos.x, pos.z) < TerrainGen.WATER + 0.3:
		return "Suya inşa edilemez."
	if tg.in_nomad_camp(pos.x, pos.z, 4.0):
		return "Obanın yerine inşa edilemez."
	var f := Buildings.fit(tg, type, pos, rot)
	if f.x - f.y > Buildings.MAX_STEP:
		return "Zemin çok engebeli."
	for sid in structures:
		var s: Dictionary = structures[sid]
		if Vector2(s.p.x - pos.x, s.p.z - pos.z).length() < b.radius + ItemDB.BUILDABLES[s.t].radius - 0.05:
			return "Başka bir yapıya çok yakın."
	return ""

@rpc("authority", "reliable")
func add_structure(sid: int, d: Dictionary) -> void:
	structures[sid] = {"t": d.t, "p": d.p, "r": d.r, "state": d.state}
	next_sid = maxi(next_sid, sid + 1)
	if structure_nodes.has(sid):
		return
	var body := Interactable.new()
	body.kind = "structure"
	body.ref = sid
	body.name = "S%d" % sid
	body.transform = Transform3D(Basis(Vector3.UP, d.r), d.p)
	var model := Buildings.make_model(d.t)
	body.add_child(model)
	Buildings.add_colliders(d.t, body, model)
	Buildings.add_plinth(body, d.t, d.p.y - Buildings.fit(tg, d.t, d.p, d.r).y)
	structures_node.add_child(body)
	structure_nodes[sid] = body
	_refresh_structure(sid)

@rpc("authority", "reliable")
func set_structure_state(sid: int, state: Dictionary) -> void:
	if structures.has(sid):
		structures[sid].state = state
		_refresh_structure(sid)

func _refresh_structure(sid: int) -> void:
	var s: Dictionary = structures[sid]
	var n: Node = structure_nodes.get(sid)
	if n and s.t == "campfire":
		var fire := n.find_child("Fire", true, false)
		if fire:
			fire.visible = s.state.get("lit", false)
	if n and s.t == "field":
		Farming.refresh(n, s.state)
	if n and ItemDB.BUILDABLES[s.t].has("work"):
		Buildings.show_progress(n, s)
	if n and s.t == "trap":
		var bag := n.get_node_or_null("Catch")
		if s.state.get("catch", "") != "" and bag == null:
			bag = AssetLibrary.instance("Bag")
			bag.name = "Catch"
			bag.scale = Vector3.ONE * 0.6
			n.add_child(bag)
		elif s.state.get("catch", "") == "" and bag:
			bag.queue_free()
	if hud and hud.has_method("on_structure_changed"):
		hud.on_structure_changed(sid)

@rpc("any_peer", "reliable")
func request_structure(sid: int) -> void:
	if not Game.is_server() or not structures.has(sid):
		return
	var peer := _sender()
	if not _in_reach(peer, structures[sid].p, 1.0):
		return
	var s: Dictionary = structures[sid]
	if ItemDB.BUILDABLES[s.t].has("work") and not Quests.complete(s):
		_construct(peer, sid)
		return
	match s.t:
		"campfire":
			var st: Dictionary = s.state.duplicate()
			if st.get("lit", false):
				st.lit = false
			else:
				var fi: Inventory = inventories.get("f:%d" % sid)
				if float(st.get("fuel", 0.0)) <= 0.0:
					if fi and fi.remove("wood", 1):
						st.fuel = FUEL_PER_WOOD
						_send_inv("f:%d" % sid)
					elif inventories[inv_key(peer)].remove("wood", 1):
						st.fuel = FUEL_PER_WOOD
						_send_inv(inv_key(peer))
					else:
						_toast_to(peer, "Ateşi yakmak için odun gerekli.")
						return
				st.lit = true
			_bcast("set_structure_state", [sid, st])
		"field":
			_field_action(peer, sid)
		"shelter":
			request_set_spawn_for(peer, s.p + Vector3(0, 0.3, 0.6))
		"house":
			request_set_spawn_for(peer, s.p + Basis(Vector3.UP, s.r) * Vector3(0, 0.3, 0))
		"trap":
			if s.state.get("catch", "") == "":
				return
			var inv: Inventory = inventories[inv_key(peer)]
			var got := {"raw_meat": 2, "hide": 1}
			if randf() < 0.4:
				got["wool"] = 1
			for k in got:
				inv.add(k, got[k])
			_bcast("set_structure_state", [sid, {"catch": ""}])
			_send_inv(inv_key(peer))
			_gain_to(peer, got)
			_gain_xp(peer, "hunting", 4.0)

@rpc("any_peer", "reliable")
func request_set_spawn(_sid: int) -> void:
	var peer := _sender()
	request_set_spawn_for(peer, settlement.bed_point.origin + Vector3(0, 0.4, 0.8))

func request_set_spawn_for(peer: int, p: Vector3) -> void:
	if not pinfo.has(peer):
		return
	pinfo[peer].spawn = p
	_toast_to(peer, "Doğma noktası ayarlandı.")
	if peer == Game.my_id():
		set_spawn(p)
	else:
		set_spawn.rpc_id(peer, p)

@rpc("authority", "reliable")
func set_spawn(p: Vector3) -> void:
	if Game.local_player:
		Game.local_player.spawn_point = p

@rpc("any_peer", "reliable")
func request_loot(i: int) -> void:
	if not Game.is_server() or loot_taken.has(i) or i < 0 or i >= settlement.loot_points.size():
		return
	var peer := _sender()
	if not pinfo.has(peer) or not _in_reach(peer, settlement.loot_points[i].origin, 1.0):
		return
	var inv: Inventory = inventories[inv_key(peer)]
	for k in LOOT:
		inv.add(k, LOOT[k])
	_bcast("set_loot", [i])
	_send_inv(inv_key(peer))
	_gain_to(peer, LOOT)
	_gain_xp(peer, "foraging", 3.0)

@rpc("any_peer", "reliable")
func request_use(item: String) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer) or not ItemDB.is_food(item):
		return
	var inv: Inventory = inventories[inv_key(peer)]
	if not inv.remove(item, 1):
		return
	var d: Dictionary = ItemDB.ITEMS[item]
	if d.has("returns"):
		inv.add(d.returns, 1)
	_send_inv(inv_key(peer))
	var sick := float(d.get("sick", 0.0))
	var heal := float(d.get("heal", 0.0))
	if peer == Game.my_id():
		apply_consumable(d.food, d.water, sick, heal)
	else:
		apply_consumable.rpc_id(peer, d.food, d.water, sick, heal)

@rpc("authority", "reliable")
func apply_consumable(food: float, water: float, sick := 0.0, heal := 0.0) -> void:
	if Game.local_player:
		Game.local_player.eat(food, water)
		if heal > 0.0:
			Game.local_player.stats.health = minf(100.0, Game.local_player.stats.health + heal)
		Sfx.play("eat")
		if sick > 0.0:
			Game.local_player.damage(sick, "Çiğ et midene dokundu.")

@rpc("any_peer", "reliable")
func request_fill_skin() -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	var pn := player_node(peer)
	if pn == null or not near_water(pn.global_position + Vector3(0, -1.0, 0)) and not _near_well(pn.global_position):
		return
	var inv: Inventory = inventories[inv_key(peer)]
	if inv.count("empty_skin") > 0:
		inv.remove("empty_skin", 1)
		inv.add("water_skin", 1)
		_send_inv(inv_key(peer))
		_toast_to(peer, "Su tulumu dolduruldu.")

func _built_well_near(p: Vector3, r: float) -> bool:
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t == "well" and Quests.complete(s) and s.p.distance_to(p) < r:
			return true
	return false

func _near_well(p: Vector3) -> bool:
	if _built_well_near(p, 4.5):
		return true
	for wp in settlement.water_points:
		if Vector2(wp.x, wp.z).distance_to(Vector2(p.x, p.z)) < 4.0:
			return true
	return false

## Moves one whole slot between the player's inventory and a storage.
@rpc("any_peer", "reliable")
func request_transfer(from_key: String, slot_i: int, to_key: String) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	var mine := inv_key(peer)
	if not inventories.has(from_key) or not inventories.has(to_key):
		return
	if not ((from_key == mine and _shared_key(to_key)) or (to_key == mine and _shared_key(from_key))):
		return
	var src: Inventory = inventories[from_key]
	var dst: Inventory = inventories[to_key]
	if slot_i < 0 or slot_i >= src.size or src.slots[slot_i].is_empty():
		return
	var s: Dictionary = src.slots[slot_i]
	var left := dst.add_slot(s)
	if left == 0:
		src.slots[slot_i] = {}
	else:
		s.n = left
	_send_inv(from_key)
	_send_inv(to_key)

## Reorder the player's own inventory (hotbar = first 6 slots).
@rpc("any_peer", "reliable")
func request_swap(a: int, b: int) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer):
		return
	var inv: Inventory = inventories[inv_key(peer)]
	if a < 0 or b < 0 or a >= inv.size or b >= inv.size or a == b:
		return
	var t = inv.slots[a]
	inv.slots[a] = inv.slots[b]
	inv.slots[b] = t
	_send_inv(inv_key(peer))

## Bow shot: consumes an arrow, hits the first animal near the line of fire.
@rpc("any_peer", "reliable")
func request_shoot(origin: Vector3, dir: Vector3) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	var pn := player_node(peer)
	if pn == null or origin.distance_to(pn.global_position) > 3.0:
		return
	var inv: Inventory = inventories[inv_key(peer)]
	var bow: Dictionary = ItemDB.ITEMS.bow
	if inv.count("bow") == 0:
		return
	if inv.count("arrow") == 0:
		_toast_to(peer, "Okun kalmadı.")
		return
	inv.remove("arrow", 1)
	if inv.wear("bow", 1):
		_toast_to(peer, "%s kırıldı!", [ItemDB.ITEMS.bow.name])
	_send_inv(inv_key(peer))
	dir = dir.normalized()
	var dmg := float(bow.ranged) * (1.0 + 0.08 * Skills.level(pinfo[peer].skills, "hunting"))
	var reach := float(bow.range)
	# Stop at terrain / obstacles.
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * reach)
	q.exclude = [pn.get_rid()] if pn is CollisionObject3D else []
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		reach = origin.distance_to(hit.position)
	_bcast("play_sfx_at", ["swing", origin])
	_bcast("arrow_fx", [origin, dir, reach])
	if animals.hit(peer, origin, dir, reach, dmg):
		_gain_xp(peer, "hunting", 3.0)

@rpc("authority", "reliable")
func arrow_fx(origin: Vector3, dir: Vector3, dist: float) -> void:
	var a := load("res://assets/models/quaternius/weapons/Arrow.glb").instantiate() as Node3D
	add_child(a)
	a.global_position = origin
	# Model's long axis is +Y: point it along dir.
	a.global_basis = Basis(Quaternion(Vector3.UP, dir))
	var tw := a.create_tween()
	tw.tween_property(a, "global_position", origin + dir * dist, maxf(0.08, dist / 45.0))
	tw.tween_interval(2.0)
	tw.tween_callback(a.queue_free)

# ------------------------------------------------------------------ save / load (host)

func _store_player(id: int) -> void:
	var info: Dictionary = pinfo[id]
	var pn := player_node(id)
	if id == Game.my_id() and pn:
		info.stats = pn.stats.duplicate()
	saved_players[info.name] = {"background": info.background, "look": info.look, "skills": info.skills,
		"stats": info.stats, "pos": v2a(pn.global_position if pn else info.pos),
		"spawn": v2a(info.spawn), "inv": inventories[inv_key(id)].to_array()}

func make_save() -> Dictionary:
	for id in pinfo:
		_store_player(id)
	var st := {}
	for sid in structures:
		var s: Dictionary = structures[sid]
		st[str(sid)] = {"t": s.t, "p": v2a(s.p), "r": s.r, "state": s.state}
	var storages := {}
	for k in inventories:
		if k.begins_with("s:") or k.begins_with("f:"):
			storages[k] = inventories[k].to_array()
	var rs := {}
	for id in res_hp:
		rs[str(id)] = [res_hp[id], res_timer.get(id, 0.0)]
	return {"seed": tg.seed, "time": time_of_day, "next_sid": next_sid, "structures": st,
		"storages": storages, "resources": rs, "loot": loot_taken.keys(), "players": saved_players,
		"village": village}

func save_now() -> Error:
	if not Game.is_server():
		return ERR_UNAUTHORIZED
	var err := SaveManager.save_world(slot, make_save())
	if err == OK:
		Game.toast("Dünya kaydedildi.")
	else:
		Game.toast("Kayıt hatası: %d", [err])
	return err

func _load_save(d: Dictionary) -> void:
	time_of_day = float(d.get("time", 8.5))
	saved_players = d.get("players", {})
	village.merge(d.get("village", {}), true)
	for k in d.get("storages", {}):
		var inv := Inventory.new(_inv_size(k))
		inv.from_array(d.storages[k])
		inventories[k] = inv
	for id in d.get("resources", {}):
		var e: Array = d.resources[id]
		res_hp[int(id)] = int(e[0])
		if int(e[0]) <= 0:
			res_timer[int(id)] = float(e[1])
	for i in d.get("loot", []):
		set_loot(int(i))
	for sid in d.get("structures", {}):
		var s: Dictionary = d.structures[sid]
		add_structure(int(sid), {"t": s.t, "p": a2v(s.p), "r": float(s.r), "state": s.state})
		if s.t == "campfire" and not inventories.has("f:%s" % sid):
			inventories["f:%s" % sid] = Inventory.new(FIRE_INV)
	next_sid = int(d.get("next_sid", next_sid))

# ------------------------------------------------------------------ nomad camp

## The nomads' camp: carts, stalls, a cauldron over the fire. All ready-made
## Quaternius / Meshy props; nothing here is procedural geometry.
func _build_nomad_camp() -> void:
	var root := Node3D.new()
	root.name = "NomadCamp"
	add_child(root)
	var c := TerrainGen.NOMAD
	var props := [
		["campfire_cauldron", Vector2(0, 2), 0.0, 1.0],
		["Stall_Cart_Empty", Vector2(10, 5), -1.0, 1.0],
		["Stall_Empty", Vector2(-11, 5), -1.0, 1.0],
		["Stall_Empty", Vector2(-4, 13), -1.0, 1.0],
		["Prop_Wagon", Vector2(13, -6), -1.0, 1.0],
		["Prop_Wagon", Vector2(-13, -9), -1.0, 1.0],
		["Banner_1", Vector2(3, -12), -1.0, 1.0],
		["Banner_2", Vector2(-3, -12), -1.0, 1.0],
		["Barrel", Vector2(11, 1), 0.4, 1.0],
		["Barrel_Apples", Vector2(9, 8), 1.1, 1.0],
		["Crate_Wooden", Vector2(-12, 0), 0.3, 1.0],
		["FarmCrate_Apple", Vector2(-10, 9), 0.9, 1.0],
		["Bench", Vector2(3, -1), -1.0, 1.0],
		["Bench", Vector2(-3, 5), -1.0, 1.0],
		["Cage_Small", Vector2(-11, -2), 0.5, 1.0],
		["Pot_1", Vector2(-1, 11), 0.0, 1.4],
		["Vase_2", Vector2(-6, 11), 0.7, 1.3],
		["Vase_4", Vector2(0, 12), 2.0, 1.3],
		["amphorae", Vector2(6, 10), 0.4, 1.0],
		["crates_barrel", Vector2(14, 3), -1.0, 1.0],
		["bed_cot", Vector2(15, -1), -1.0, 1.0],
		["bed_cot", Vector2(-15, 3), -1.0, 1.0],
		["WeaponStand", Vector2(-9, -5), -1.0, 1.0],
	]
	for e in props:
		var id: String = e[0]
		if not AssetLibrary.exists(id) and not AssetLibrary.MODELS.has(id):
			continue
		var at: Vector2 = c + e[1]
		var yaw: float = e[2]
		if yaw < -0.5:
			# Face the fire.
			yaw = atan2(-e[1].x, -e[1].y)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * float(e[3])),
			Vector3(at.x, tg.height_at(at.x, at.y) - 0.03, at.y))
		var n := AssetLibrary.instance(id)
		n.transform = xf
		root.add_child(n)
		if id in ["Banner_1", "Banner_2", "Pot_1", "Vase_2", "Vase_4"]:
			continue
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = AssetLibrary.convex_shape(id, n)
		sb.add_child(cs)
		sb.transform = xf
		root.add_child(sb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 2.2
	light.omni_range = 14.0
	light.position = Vector3(c.x, tg.height_at(c.x, c.y + 2) + 1.2, c.y + 2)
	root.add_child(light)

# ------------------------------------------------------------------ fires, traps (host)

func _tick_fires(dt: float) -> void:
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t != "campfire" or not s.state.get("lit", false):
			continue
		var key := "f:%d" % sid
		if not inventories.has(key):
			inventories[key] = Inventory.new(FIRE_INV)
		var fi: Inventory = inventories[key]
		var st: Dictionary = s.state.duplicate()
		var inv_changed := false
		st.fuel = float(st.get("fuel", 0.0)) - dt
		if st.fuel <= 0.0:
			if fi.remove("wood", 1):
				st.fuel += FUEL_PER_WOOD
				inv_changed = true
			else:
				st.fuel = 0.0
				st.lit = false
				st.cook = 0.0
		if st.lit and fi.count("raw_meat") > 0:
			st.cook = float(st.get("cook", 0.0)) + dt
			if st.cook >= COOK_TIME:
				st.cook = 0.0
				if fi.can_fit("cooked_meat", 1) or fi.count("raw_meat") == 1:
					fi.remove("raw_meat", 1)
					fi.add("cooked_meat", 1)
					inv_changed = true
		else:
			st.cook = 0.0
		if inv_changed:
			_send_inv(key)
		_bcast("set_structure_state", [sid, st])

var _trap_t := {}

func _tick_traps(dt: float) -> void:
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t != "trap" or s.state.get("catch", "") != "":
			continue
		_trap_t[sid] = float(_trap_t.get(sid, 0.0)) + dt
		if _trap_t[sid] < 20.0:
			continue
		_trap_t[sid] = 0.0
		# Game does not walk into a trap with people standing next to it.
		var busy := false
		for pid in pinfo:
			var pn := player_node(pid)
			if pn and pn.global_position.distance_to(s.p) < 10.0:
				busy = true
		var chance := 0.06 if s.p.distance_to(Vector3(TerrainGen.NOMAD.x, s.p.y, TerrainGen.NOMAD.y)) < 60.0 else 0.09
		if not busy and randf() < chance:
			_bcast("set_structure_state", [sid, {"catch": "hare"}])

# ------------------------------------------------------------------ village (host)

## Middle of the player's village: average of houses, else of any structures.
func village_center() -> Variant:
	var sum := Vector3.ZERO
	var n := 0
	for pass_i in 2:
		for sid in structures:
			var t: String = structures[sid].t
			if (pass_i == 0 and t == "house") or (pass_i == 1 and t in ["shelter", "campfire", "storage"]):
				sum += structures[sid].p
				n += 1
		if n > 0:
			return sum / n
	return null

func _village_storage() -> String:
	var c: Variant = village_center()
	if c == null:
		return ""
	var best := ""
	var bd := 60.0
	for sid in structures:
		if structures[sid].t == "storage":
			var d: float = structures[sid].p.distance_to(c)
			if d < bd:
				bd = d
				best = "s:%d" % sid
	return best if inventories.has(best) else ""

func _tick_village() -> void:
	var h := int(time_of_day)
	if h == _last_hour:
		return
	var first := _last_hour < 0
	_last_hour = h
	if first:
		return
	var changed := false
	if h == 0:
		var old_season := Farming.season(int(village.get("day", 1)))
		village.day = int(village.get("day", 1)) + 1
		changed = true
		var ns := Farming.season(int(village.day))
		if ns != old_season:
			_bcast("toast", [["İlkbahar geldi. Ekim zamanı!", "Yaz geldi. Ekinler hızla büyüyor.",
				"Sonbahar geldi. Hasadını kaldır, kış yaklaşıyor.", "Kış geldi. Toprak dinleniyor; ekin büyümez."][ns]])
			var sk := _village_storage()
			var tax := Dynasty.season_tax(self, inventories.get(sk) if sk != "" else null)
			if tax > 0:
				_send_inv(sk)
				_bcast("toast", ["Köylüler mevsim vergisini ödedi: %d gümüş (ortak depoda).", [tax]])
			_bcast("set_season", [ns])
	for fid in Farming.grow(structures, int(village.get("day", 1)), h):
		_bcast("set_structure_state", [fid, structures[fid].state])
	var vs: Dictionary = village.get("villagers", {})
	var store := _village_storage()
	if not vs.is_empty() and store != "":
		if Dynasty.work_hour(self, inventories[store], h):
			_send_inv(store)
	if h == 20 and not vs.is_empty():
		var msg := Dynasty.evening(self, inventories.get(store) if store != "" else null)
		if store != "":
			_send_inv(store)
		changed = true
		if msg != "":
			_bcast("toast", [msg])
	if h == 9 and randf() < 0.55:
		var nid := Dynasty.newcomer(self, _rng)
		if nid != "":
			changed = true
			_bcast("toast", ["Köyüne bir göçmen geldi: %s. Konuşup köye davet edebilirsin.", [village.people[nid].name]])
	if h == 22 and village.get("flags", {}).get("raids", false) and animals.raiders_active() == 0:
		var c: Variant = village_center()
		if c != null and (not village.flags.get("raided", false) or randf() < 0.4):
			_start_raid(c)
			village.flags["raided"] = true
			changed = true
	if changed:
		_bcast("set_village", [village])

## One round of building work on a blueprint (hammer swings).
func _construct(peer: int, sid: int) -> void:
	var s: Dictionary = structures[sid]
	var st: Dictionary = s.state.duplicate()
	var need := int(ItemDB.BUILDABLES[s.t].work)
	var inv: Inventory = inventories[inv_key(peer)]
	var hammer := ""
	for h in ["hammer", "bronze_pick", "stone_pick"]:
		if inv.count(h) > 0:
			hammer = h
			break
	if hammer == "":
		_toast_to(peer, "İnşa etmek için çekiç gerekli (Üretim: 2 odun, 2 taş, 2 lif).")
		return
	var cost := stage_cost(s.t, int(st.build))
	var store_key := _storage_near(s.p, 30.0)
	var store: Inventory = inventories.get(store_key) if store_key != "" else null
	for k in cost:
		var have := inv.count(k) + (store.count(k) if store else 0)
		if have < int(cost[k]):
			_toast_to(peer, "Bu aşama için gerekli: %s", [ItemDB.cost_text(cost)])
			return
	for k in cost:
		var from_me := mini(inv.count(k), int(cost[k]))
		inv.remove(k, from_me)
		if int(cost[k]) > from_me:
			store.remove(k, int(cost[k]) - from_me)
	if inv.wear(hammer, 1):
		_toast_to(peer, "%s kırıldı!", [ItemDB.ITEMS[hammer].name])
	_send_inv(inv_key(peer))
	if store:
		_send_inv(store_key)
	st.build = int(st.build) + 1
	_gain_xp(peer, "building", 4.0)
	_bcast("player_work", [peer, "chop"])
	_bcast("play_sfx_at", ["build", s.p])
	_bcast("set_structure_state", [sid, st])
	if int(st.build) >= need:
		_bcast("toast", ["%s tamamlandı!", [ItemDB.BUILDABLES[s.t].name]])
		Dynasty.auto_assign(village, structures)
		_bcast("set_village", [village])

## Materials one round of work on a blueprint takes (the cost spread over the stages).
func stage_cost(type: String, step: int) -> Dictionary:
	var b: Dictionary = ItemDB.BUILDABLES[type]
	var work := int(b.get("work", 1))
	var out := {}
	for k in b.cost:
		var c := int(b.cost[k])
		var n := int(ceil(float(c) * (step + 1) / work)) - int(ceil(float(c) * step / work))
		if n > 0:
			out[k] = n
	return out

## Nearest storage within r metres (key "s:<sid>") or "".
func _storage_near(p: Vector3, r: float) -> String:
	var best := ""
	var bd := r
	for sid in structures:
		if structures[sid].t == "storage":
			var d: float = structures[sid].p.distance_to(p)
			if d < bd and inventories.has("s:%d" % sid):
				bd = d
				best = "s:%d" % sid
	return best

# ------------------------------------------------------------------ farming (host)

func field_prompt(st: Dictionary) -> String:
	var day := int(village.get("day", 1))
	match Farming.stage(st):
		0:
			if Farming.season(day) == 3:
				return tr("Tarla — Kışın ekin büyümez")
			return tr("Tarla — Buğday ek [E] (%d tohum)") % Farming.SEEDS_TO_SOW
		4:
			return tr("Tarla — Hasat et [E]")
	var pct := int(float(st.get("g", 0.0)) * 100.0)
	if st.get("wet", false):
		return tr("Tarla — Büyüyor %%%d (sulandı)") % pct
	return tr("Tarla — Büyüyor %%%d · Sula [E] (dolu tulum)") % pct

## Sow, water or harvest a field.
func _field_action(peer: int, sid: int) -> void:
	var s: Dictionary = structures[sid]
	var st: Dictionary = s.state.duplicate()
	var inv: Inventory = inventories[inv_key(peer)]
	match Farming.stage(st):
		0:
			if Farming.season(int(village.get("day", 1))) == 3:
				_toast_to(peer, "Kışın ekin büyümez. İlkbaharı bekle.")
				return
			if not inv.remove("grain_seed", Farming.SEEDS_TO_SOW):
				_toast_to(peer, "Ekmek için %d buğday tohumu gerekli. (Tüccar Kubaba'da var.)", [Farming.SEEDS_TO_SOW])
				return
			st = {"crop": "wheat", "g": 0.0, "wet": false}
			_gain_xp(peer, "farming", 4.0)
			_bcast("player_work", [peer, "plant"])
		4:
			var mult := Skills.yield_mult(pinfo[peer].skills, "farming")
			var got := {"grain": int(round(6 * mult)), "grain_seed": 4 + int(mult)}
			for k in got:
				inv.add(k, got[k])
			_gain_to(peer, got)
			_gain_xp(peer, "farming", 8.0)
			st = {"crop": ""}
			_bcast("player_work", [peer, "harvest"])
		_:
			if st.get("wet", false):
				_toast_to(peer, "Tarla bugün sulandı. Büyüyor: %%%d", [int(float(st.g) * 100.0)])
				return
			if not inv.remove("water_skin", 1):
				_toast_to(peer, "Sulamak için dolu bir su tulumu gerekli.")
				return
			inv.add("empty_skin", 1)
			st.wet = true
			_gain_xp(peer, "farming", 2.0)
			_bcast("player_work", [peer, "water"])
	_send_inv(inv_key(peer))
	_bcast("set_structure_state", [sid, st])

## A farmer villager, each working hour: harvests ripe fields into the village
## store, sows bare ones from the store's seeds, waters what grows.
func _farm_work(store: Inventory) -> void:
	var day := int(village.get("day", 1))
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t != "field":
			continue
		var st: Dictionary = s.state.duplicate()
		match Farming.stage(st):
			4:
				store.add("grain", 5)
				store.add("grain_seed", 4)
				st = {"crop": ""}
			0:
				if Farming.season(day) == 3 or not store.remove("grain_seed", Farming.SEEDS_TO_SOW):
					continue
				st = {"crop": "wheat", "g": 0.0, "wet": true}
			_:
				if st.get("wet", false):
					continue
				st.wet = true
		_bcast("set_structure_state", [sid, st])
		return    # one field per hour

## Everyone: a player's work animation (sowing, watering, harvesting).
@rpc("authority", "reliable")
func player_work(peer: int, clip: String) -> void:
	var pn := player_node(peer) as Player
	if pn and pn.visual:
		pn.visual.play_oneshot(clip, 1.4, 1.6)
	Sfx.play_at("gather", pn.global_position if pn else Vector3.ZERO)

func _start_raid(c: Vector3) -> void:
	var n := clampi(2 + Quests.houses(structures) / 2, 2, 5)
	var from := c
	for i in 12:
		var a := randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * 70.0
		if absf(p.x) < TerrainGen.HALF - 70.0 and absf(p.z) < TerrainGen.HALF - 70.0 \
				and tg.river_dist(p.x, p.z) > 16.0:
			from = p
			break
	var target := c
	var store := _village_storage()
	if store != "":
		target = structures[int(store.substr(2))].p
	if animals.start_raid(from, target, n) > 0:
		_raid_n += 1
		_bcast("toast", ["Haydutlar köye saldırıyor! Köyünü savun!"])

## A raider reached the village store: it takes part of a few stacks.
func raid_loot(target: Vector3) -> void:
	var best := ""
	var bd := 8.0
	for sid in structures:
		if structures[sid].t == "storage" and structures[sid].p.distance_to(target) < bd:
			bd = structures[sid].p.distance_to(target)
			best = "s:%d" % sid
	if best == "" or not inventories.has(best):
		return
	var inv: Inventory = inventories[best]
	var full := []
	for i in inv.size:
		if not inv.slots[i].is_empty():
			full.append(i)
	full.shuffle()
	var took := false
	for i in full.slice(0, 2):
		var s: Dictionary = inv.slots[i]
		var take := maxi(1, int(s.n) / 2)
		s.n = int(s.n) - take
		if s.n <= 0:
			inv.slots[i] = {}
		took = true
	if took:
		_send_inv(best)
		_bcast("toast", ["Haydutlar ortak depodan çaldı!"])

func on_kill(attacker: int, type: String) -> void:
	var k: Dictionary = village.get("kills", {})
	k[type] = int(k.get(type, 0)) + 1
	village.kills = k
	if type == "bandit":
		village.rep = int(village.get("rep", 0)) + 2
	if type in ["goblin", "cyclops"]:
		village.rep = int(village.get("rep", 0)) + (1 if type == "goblin" else 4)
	if Animals.TYPES[type].get("boss", false):
		_on_boss_killed(type)
	_bcast("set_village", [village])

## Everyone: the season changed (snow in winter).
@rpc("authority", "reliable")
func set_season(ns: int) -> void:
	Seasons.apply(self, ns)

@rpc("authority", "reliable")
func set_village(v: Dictionary) -> void:
	village = v
	if npcs:
		npcs.sync_people()
	if hud and hud.has_method("on_village_changed"):
		hud.on_village_changed()

func _give_reward(peer: int, r: Dictionary) -> void:
	var inv: Inventory = inventories[inv_key(peer)]
	var items: Dictionary = r.get("items", {})
	for k in items:
		var left := inv.add(k, int(items[k]))
		if left > 0:
			_toast_to(peer, "Çanta dolu: %s yere düştü.", [ItemDB.ITEMS[k].name])
	if not items.is_empty():
		_gain_to(peer, items)
	village.rep = int(village.get("rep", 0)) + int(r.get("rep", 0))
	if r.has("unlock"):
		village.flags[r.unlock] = true
		var names := []
		for b in ItemDB.BUILDABLES:
			if ItemDB.BUILDABLES[b].get("unlock", "") == r.unlock:
				names.append(ItemDB.BUILDABLES[b].name)
		for nm in names:
			_bcast("toast", ["Yeni yapı öğrenildi: %s", [nm]])
	if r.has("villager"):
		village.villagers[r.villager] = true
		_bcast("toast", ["%s köyüne taşındı.", [Quests.PEOPLE[r.villager].name]])
	if r.has("flag"):
		village.flags[r.flag] = true

## Talk actions: "main" (elder's story), "side" (errand), "recruit".
@rpc("any_peer", "reliable")
func request_quest(id: String, action: String) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer) or not Dynasty.is_person(id):
		return
	var pn := player_node(peer)
	var np: Variant = npcs.position_of(id)
	if pn == null or np == null or pn.global_position.distance_to(np) > 8.0:
		return
	var inv: Inventory = inventories[inv_key(peer)]
	match action:
		"main":
			var q := Quests.main_quest(village)
			if Dynasty.person(id).get("role", "") != "elder" or not Quests.ready(q, village, inv, structures):
				return
			inv.remove_all(q.need.get("items", {}))
			village.quest = int(village.get("quest", 0)) + 1
			_give_reward(peer, q.reward)
			_bcast("toast", ["Görev tamamlandı: %s", [q.title]])
		"side":
			if not Quests.SIDE.has(id):
				return
			var q: Dictionary = Quests.SIDE[id]
			if not Quests.ready(q, village, inv, structures):
				return
			inv.remove_all(q.need.get("items", {}))
			village.side[id] = int(village.side.get(id, 0)) + 1
			_give_reward(peer, q.reward)
			_toast_to(peer, "Görev tamamlandı: %s", [q.title])
		"recruit":
			var p: Dictionary = Dynasty.person(id)
			var wanderer: bool = p.get("role", "") == "wanderer"
			if not (p.has("recruit_rep") or wanderer) or village.villagers.has(id) \
					or int(village.rep) < int(p.get("recruit_rep", 0)) or Quests.free_beds(village, structures) <= 0:
				return
			village.villagers[id] = true
			Dynasty.auto_assign(village, structures)
			_bcast("toast", ["%s köyüne taşındı.", [p.name]])
		_:
			return
	_send_inv(inv_key(peer))
	_bcast("set_village", [village])
	_bcast("play_sfx_at", ["build", pn.global_position])

## Village window: move a villager to another workplace (-1 = idle).
@rpc("any_peer", "reliable")
func request_assign(id: String, sid: int) -> void:
	if not Game.is_server() or not village.get("villagers", {}).has(id):
		return
	var work: Dictionary = village.get("work", {})
	if sid < 0:
		work.erase(id)
	elif Dynasty.free_slots(village, structures, sid) > 0 or int(work.get(id, -1)) == sid:
		work[id] = sid
	else:
		return
	village.work = work
	_bcast("set_village", [village])

## Market at Kubaba's stall: sell anything with a price for silver, buy her stock.
@rpc("any_peer", "reliable")
func request_market(item: String, buy: bool, n: int) -> void:
	if not Game.is_server() or not ItemDB.PRICES.has(item) or n <= 0 or n > 100:
		return
	var peer := _sender()
	if not pinfo.has(peer):
		return
	var pn := player_node(peer)
	var np: Variant = npcs.position_of("kubaba")
	if pn == null or np == null or pn.global_position.distance_to(np) > 8.0:
		return
	var inv: Inventory = inventories[inv_key(peer)]
	var bargain := 1.0 + 0.04 * Skills.level(pinfo[peer].skills, "trade")
	if buy:
		if not item in ItemDB.STOCK or int(village.get("rep", 0)) < int(ItemDB.STOCK_REP.get(item, 0)):
			return
		var cost := int(ceil(ItemDB.buy_price(item) * n / bargain))
		if inv.count("silver") < cost:
			_toast_to(peer, "Yeterli gümüşün yok (%d gerekli).", [cost])
			return
		if not inv.can_fit(item, n):
			_toast_to(peer, "Envanter dolu.")
			return
		inv.remove("silver", cost)
		inv.add(item, n)
		_gain_to(peer, {item: n})
	else:
		if not inv.remove(item, n):
			return
		var got := int(floor(ItemDB.price(item) * n * bargain))
		if got > 0:
			inv.add("silver", got)
			_gain_to(peer, {"silver": got})
	_gain_xp(peer, "trade", 1.0 + n * 0.3)
	_send_inv(inv_key(peer))
	_bcast("play_sfx_at", ["craft", pn.global_position + Vector3(0, 1, 0)])

@rpc("any_peer", "reliable")
func request_trade(i: int) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer) or i < 0 or i >= ItemDB.TRADES.size():
		return
	var t: Dictionary = ItemDB.TRADES[i]
	var pn := player_node(peer)
	var np: Variant = npcs.position_of("kubaba")
	if pn == null or np == null or pn.global_position.distance_to(np) > 8.0:
		return
	if int(village.get("rep", 0)) < int(t.get("rep", 0)):
		return
	var inv: Inventory = inventories[inv_key(peer)]
	if not inv.remove_all(t.give):
		return
	for k in t.get:
		inv.add(k, int(t.get[k]))
	_send_inv(inv_key(peer))
	_gain_to(peer, t.get)

# ------------------------------------------------------------------ drag & drop

func _shared_key(k: String) -> bool:
	return (k.begins_with("s:") or k.begins_with("f:")) and inventories.has(k)

## Fires take only fuel and food.
func _accepts(key: String, id: String) -> bool:
	return not key.begins_with("f:") or id in ["wood", "raw_meat", "cooked_meat"]

## Move a stack from one slot to another: into an empty slot, onto the same
## item (merge up to the stack size), or swap the two.
@rpc("any_peer", "reliable")
func request_move(from_key: String, from_i: int, to_key: String, to_i: int) -> void:
	if not Game.is_server():
		return
	var peer := _sender()
	if not pinfo.has(peer):
		return
	var mine := inv_key(peer)
	for k in [from_key, to_key]:
		if k != mine and not _shared_key(k):
			return
	var src: Inventory = inventories.get(from_key)
	var dst: Inventory = inventories.get(to_key)
	if src == null or dst == null or from_i < 0 or to_i < 0 or from_i >= src.size or to_i >= dst.size:
		return
	if from_key == to_key and from_i == to_i:
		return
	var a: Dictionary = src.slots[from_i]
	var b: Dictionary = dst.slots[to_i]
	if a.is_empty() or not _accepts(to_key, a.id):
		return
	if b.is_empty():
		dst.slots[to_i] = a
		src.slots[from_i] = {}
	elif b.id == a.id:
		var room := ItemDB.stack_size(a.id) - int(b.n)
		var put := mini(room, int(a.n))
		b.n = int(b.n) + put
		a.n = int(a.n) - put
		if int(a.n) <= 0:
			src.slots[from_i] = {}
	else:
		if not _accepts(from_key, b.id):
			return
		dst.slots[to_i] = a
		src.slots[from_i] = b
	_send_inv(from_key)
	if to_key != from_key:
		_send_inv(to_key)
