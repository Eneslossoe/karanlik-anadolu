class_name Animals
extends Node3D
## Wild animals (Quaternius animated animals, CC0). Host simulates and is
## authoritative; clients get compact unreliable snapshots and interpolate.
## Hunting: World.request_attack damages them; a carcass is butchered with
## interact for meat/hide/wool. Boars fight back when hurt.

const TYPES := {
	"mouflon": {"name": "Yaban Koyunu", "model": "Sheep", "hp": 30.0, "speed": 1.2, "run": 5.2,
		"count": 15, "drops": {"raw_meat": 2, "hide": 1, "wool": 2}, "tint": Color(0.78, 0.66, 0.5), "scale": 1.2,
		"biome": "meadow"},
	"boar":    {"name": "Yaban Domuzu", "model": "Pig", "hp": 55.0, "speed": 1.4, "run": 5.6,
		"count": 12, "drops": {"raw_meat": 3, "hide": 1}, "tint": Color(0.36, 0.27, 0.2), "scale": 1.1,
		"biome": "forest", "aggressive": true, "bite": 9.0},
	"aurochs": {"name": "Yaban Sığırı", "model": "Cow", "hp": 90.0, "speed": 1.3, "run": 5.0,
		"count": 6, "drops": {"raw_meat": 6, "hide": 2}, "tint": Color(0.3, 0.22, 0.17),
		"biome": "meadow"},
	"horse":   {"name": "Yaban Atı", "model": "Horse", "hp": 70.0, "speed": 1.6, "run": 8.0,
		"count": 8, "drops": {"raw_meat": 4, "hide": 2}, "tint": Color(0.55, 0.4, 0.26),
		"biome": "meadow"},
	# Night predator: hunts players in the dark, keeps away from campfires.
	"wolf":    {"name": "Kurt", "model": "Wolf", "hp": 65.0, "speed": 1.5, "run": 6.4,
		"count": 16, "drops": {"raw_meat": 2, "hide": 2}, "tint": Color(0.46, 0.45, 0.45), "scale": 1.0,
		"biome": "forest", "aggressive": true, "bite": 11.0, "hunter": true, "msg": "Kurt saldırdı!"},
	# Raiders: hidden until World starts a raid on the players' village.
	"bandit":  {"name": "Haydut", "human": true, "hp": 85.0, "speed": 1.7, "run": 5.0,
		"count": 5, "drops": {"flatbread": 1, "arrow": 3, "hide": 1}, "aggressive": true, "bite": 12.0,
		"raider": true, "msg": "Haydut vurdu!", "biome": "meadow"},
	# Goblins: small, fast, in packs in the forests; braver at night.
	"goblin":  {"name": "Goblin", "human": true, "goblin": true, "hp": 60.0, "speed": 1.9, "run": 5.7,
		"count": 18, "drops": {"arrow": 2, "flatbread": 1, "fiber": 2}, "aggressive": true, "bite": 9.0,
		"stalker": 15.0, "msg": "Goblin bıçakladı!", "biome": "forest", "scale": 0.74,
		"skin": Color(0.5, 0.78, 0.36), "weapon": "knife"},
	# Tekgöz: Tepegöz's kin on the rocky ridge. Slow, hits like a falling tree.
	"cyclops": {"name": "Tekgöz", "glb": "cyclops_rig", "hp": 520.0, "speed": 1.1, "run": 4.3,
		"count": 5, "drops": {"raw_meat": 5, "hide": 3}, "aggressive": true, "bite": 24.0, "reach": 2.6,
		"stalker": 14.0, "msg": "Tekgöz ezdi!", "biome": "rocky", "height": 2.5, "hit_r": 1.5, "hit_h": 1.4,
		"box": Vector3(1.4, 2.3, 1.2)},
	# Bosses: one each, in their caves (Caves.CAVES). They never come back.
	"goblin_king": {"name": "Goblin Reisi", "human": true, "goblin": true, "boss": true, "cave": "cin",
		"hp": 700.0, "speed": 2.0, "run": 5.0, "count": 0, "drops": {"bronze_pick": 1, "flatbread": 5, "arrow": 10},
		"aggressive": true, "bite": 17.0, "reach": 2.0, "stalker": 24.0, "msg": "Goblin Reisi vurdu!", "scale": 1.05,
		"skin": Color(0.38, 0.6, 0.28), "weapon": "bronze_sword", "hit_r": 1.2},
	"dev": {"name": "Dev", "glb": "ogre_rig", "boss": true, "cave": "dev", "hp": 1200.0, "speed": 1.2, "run": 4.0,
		"count": 0, "drops": {"raw_meat": 10, "hide": 5}, "aggressive": true, "bite": 30.0, "reach": 3.0,
		"stalker": 24.0, "msg": "Dev ezdi!", "height": 3.4, "stomp": true, "hit_r": 1.8, "hit_h": 1.7,
		"box": Vector3(1.8, 3.2, 1.6)},
	"tepegoz": {"name": "Tepegöz", "glb": "cyclops_rig", "boss": true, "cave": "kara", "hp": 2200.0,
		"speed": 1.3, "run": 4.5, "count": 0, "drops": {}, "aggressive": true, "bite": 40.0, "reach": 4.2,
		"stalker": 26.0, "msg": "Tepegöz ezdi!", "height": 5.2, "stomp": true, "hit_r": 2.6, "hit_h": 3.0,
		"box": Vector3(2.6, 5.0, 2.2), "tint": Color(0.78, 0.72, 0.9)},
}
## Guards around each cave's boss.
const CAVE_GUARDS := {"cin": ["goblin", "goblin", "goblin", "goblin"], "dev": ["cyclops", "goblin", "goblin"],
	"kara": ["cyclops", "cyclops", "goblin", "goblin"]}
const NET_STATES := ["idle", "walk", "flee", "charge", "raid"]
## How each fighter fights: wind-up before the blow (the tell), recovery after
## it (the opening), chance to block a light strike, every n-th blow is an
## unblockable heavy, giants shrug off light hits (poise).
const FIGHT := {
	"boar":        {"windup": 0.55, "recover": 0.75},
	"wolf":        {"windup": 0.48, "recover": 0.6},
	"bandit":      {"windup": 0.62, "recover": 0.7, "block": 0.35, "clips": ["slash_a", "slash_b", "action"]},
	"goblin":      {"windup": 0.52, "recover": 0.6, "block": 0.22, "clips": ["slash_a", "slash_b"]},
	"cyclops":     {"windup": 0.95, "recover": 1.0, "poise": true, "heavy": 3},
	"goblin_king": {"windup": 0.62, "recover": 0.65, "block": 0.5, "heavy": 4, "clips": ["slash_b", "action", "lunge"]},
	"dev":         {"windup": 1.0, "recover": 1.05, "poise": true},
	"tepegoz":     {"windup": 1.0, "recover": 0.95, "poise": true, "heavy": 5},
}
const MAX_ATTACKERS := 2       ## enemies swinging at one player at the same time
const RESPAWN := 240.0
const SYNC_RATE := 0.2
const HERD_R := 26.0

var world: World
var tg: TerrainGen
var animals := {}        ## id -> {t, p (Vector3), yaw, hp, state, home, goal, timer, target, cd}
var nodes := {}          ## id -> Interactable
var _sync_t := 0.0
var _rng := RandomNumberGenerator.new()

func setup(w: World) -> void:
	world = w
	tg = w.tg
	name = "Animals"

## Deterministic placement from the seed so every peer agrees on ids.
func spawn_all() -> void:
	_rng.seed = tg.seed * 31 + 7
	var id := 0
	for t in TYPES:
		var d: Dictionary = TYPES[t]
		var herd_home := Vector3.ZERO
		for i in d.count:
			if i % 3 == 0:
				herd_home = _find_home(d.biome)
			var p := herd_home + Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5))
			p.y = tg.height_at(p.x, p.z)
			animals[id] = {"t": t, "p": p, "yaw": _rng.randf() * TAU, "hp": d.hp, "state": "idle",
				"home": herd_home, "goal": p, "timer": _rng.randf_range(1, 6), "target": 0, "cd": 0.0,
				"net_p": p, "net_yaw": 0.0}
			_make_node(id)
			if d.get("raider", false):
				# Bandits stay out of the world until a raid calls them.
				animals[id].state = "dead"
				animals[id].timer = INF
				animal_gone(id)
			id += 1
	# Cave halls: a boss and its guards each.
	for cid in Caves.ORDER:
		var bt := ""
		for t in TYPES:
			if TYPES[t].get("cave", "") == cid:
				bt = t
		var spots := [[bt, Caves.boss_spot(cid)]]
		var gi := 0
		for g in CAVE_GUARDS.get(cid, []):
			var a := TAU * gi / maxf(1.0, CAVE_GUARDS[cid].size()) + 0.4
			spots.append([g, Caves.boss_spot(cid) + Vector3(sin(a) * 7.0, 0, cos(a) * 5.0 + 4.0)])
			gi += 1
		for sp in spots:
			var p: Vector3 = sp[1]
			animals[id] = {"t": sp[0], "p": p, "yaw": PI, "hp": TYPES[sp[0]].hp, "state": "idle", "home": p,
				"goal": p, "timer": _rng.randf_range(1, 6), "target": 0, "cd": 0.0, "net_p": p, "net_yaw": PI,
				"cave": cid, "swings": 0}
			_make_node(id)
			id += 1

## Host, after the save is loaded: bosses already beaten stay dead.
func apply_story(flags: Dictionary) -> void:
	for id in animals:
		var a: Dictionary = animals[id]
		var d: Dictionary = TYPES[a.t]
		if d.get("boss", false) and flags.get(Caves.CAVES[d.cave].flag, false) and a.state != "dead":
			a.state = "dead"
			a.timer = INF
			animal_dead(id, a.p, a.yaw)
			animal_gone(id)

## Where an animal may stand: ground height, or NAN if it may not go there.
func _ground(a: Dictionary, np: Vector3) -> float:
	if a.has("cave"):
		return 0.0 if Caves.in_hall(a.cave, np, 2.0) else NAN
	var h := tg.height_at(np.x, np.z)
	if h > TerrainGen.WATER - 0.2 and tg.slope_at(np.x, np.z) < 0.6 \
			and absf(np.x) < TerrainGen.HALF - 60 and absf(np.z) < TerrainGen.HALF - 60:
		return h
	return NAN

func _find_home(biome: String) -> Vector3:
	if biome == "rocky":
		for k in 60:
			var x := TerrainGen.ROCKY.x + _rng.randf_range(-70, 70)
			var z := TerrainGen.ROCKY.y + _rng.randf_range(-70, 70)
			if tg.slope_at(x, z) < 0.35 and tg.height_at(x, z) < 48.0 and tg.river_dist(x, z) > 16.0:
				return Vector3(x, tg.height_at(x, z), z)
	for k in 60:
		var x := _rng.randf_range(-TerrainGen.HALF + 75, TerrainGen.HALF - 75)
		var z := _rng.randf_range(-TerrainGen.HALF + 75, TerrainGen.HALF - 75)
		var h := tg.height_at(x, z)
		if h < TerrainGen.WATER + 1.0 or h > 30.0 or tg.slope_at(x, z) > 0.35 or tg.in_settlement(x, z, 15.0) or tg.in_nomad_camp(x, z, 20.0):
			continue
		if absf(x - tg.river_x(z)) < 14.0:
			continue
		var forest := tg.forest.get_noise_2d(x, z)
		if (biome == "forest") == (forest > 0.1) or k > 40:
			return Vector3(x, h, z)
	return Vector3(0, tg.height_at(0, 0), 0)

func _make_node(id: int) -> void:
	var a: Dictionary = animals[id]
	var d: Dictionary = TYPES[a.t]
	var body := Interactable.new()
	body.kind = "animal"
	body.ref = id
	body.collision_layer = 1
	body.collision_mask = 0
	var model: Node3D = null if d.get("human", false) else AssetLibrary.instance(d.get("glb", d.get("model", "")))
	if d.get("human", false):
		var cm := CharacterModel.new()
		cm.outfit = "warrior"
		cm.look = "m"
		cm.hair_seed = "bandit%d" % id
		cm.name = "Model"
		cm.rotation.y = PI   # characters face -Z, animals +Z
		if d.get("goblin", false):
			cm.skin_tint = d.skin
			cm.eye_tint = Color(1.0, 0.85, 0.2)
			cm.scale = Vector3.ONE * float(d.scale)
		body.add_child(cm)
		body.set_meta("cm", cm)
		var weapon: String = d.get("weapon", "spear" if id % 2 == 0 else "knife")
		var goblin: bool = d.get("goblin", false)
		cm.ready.connect(func():
			cm.hold(weapon)
			_darken(cm, Color(0.58, 0.5, 0.32) if goblin else Color(0.5, 0.36, 0.32)))
	elif model and d.has("glb"):
		model.name = "Model"
		# Tripo exports are normalised to ~1 m: scale to the creature's height.
		var bb := Caves._aabb(model)
		model.scale = Vector3.ONE * float(d.get("height", 2.0)) / maxf(bb.size.y, 0.01)
		body.add_child(model)
		if d.has("tint"):
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var m3: MeshInstance3D = mi
				for si in m3.mesh.get_surface_count():
					var mat := m3.mesh.surface_get_material(si)
					if mat is BaseMaterial3D:
						var tm: BaseMaterial3D = mat.duplicate()
						tm.albedo_color = d.tint
						m3.set_surface_override_material(si, tm)
		var aps2 := model.find_children("*", "AnimationPlayer", true, false)
		if not aps2.is_empty():
			body.set_meta("anim", aps2[0])
			for n in aps2[0].get_animation_list():
				aps2[0].get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in ["idle", "walk", "run"] else Animation.LOOP_NONE
	elif model:
		model.name = "Model"
		model.scale = Vector3.ONE * float(d.get("scale", 1.0))
		body.add_child(model)
		var m := StandardMaterial3D.new()
		m.albedo_color = d.tint
		m.roughness = 0.9
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			# Tint the main (first) surface only: keeps eyes, hooves, horns.
			if mi.mesh and mi.mesh.get_surface_count() > 0:
				mi.set_surface_override_material(0, m)
		var aps := model.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			body.set_meta("anim", aps[0])
			for n in aps[0].get_animation_list():
				if n in ["idle", "walk", "walkslow", "walking", "run", "jump"]:
					aps[0].get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var small: bool = a.t in ["mouflon", "boar", "wolf"]
	var len := 1.3 if small else 2.0
	var hgt := 0.9 if small else 1.5
	box.size = Vector3(0.7 if len < 1.5 else 0.9, hgt, len)
	if d.get("human", false):
		box.size = Vector3(0.7, 1.7, 0.7) * float(d.get("scale", 1.0))
	if d.has("box"):
		box.size = d.box
	cs.shape = box
	cs.position.y = box.size.y * 0.5
	body.add_child(cs)
	add_child(body)
	body.global_position = a.p
	body.rotation.y = a.yaw
	nodes[id] = body
	_set_anim(id, "idle")

## Raiders wear dark, dyed clothes so they read as enemies at a glance.
func _darken(cm: CharacterModel, col := Color(0.42, 0.3, 0.3)) -> void:
	for mi in cm.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(si)
			if mat is BaseMaterial3D and not mat.resource_name.contains("Body") and not mat.resource_name.contains("Eye") \
					and not mat.resource_name.contains("Hair") and not mat.resource_name.contains("Superhero"):
				var dm: BaseMaterial3D = mat.duplicate()
				dm.albedo_color = col
				m.set_surface_override_material(si, dm)

## `spd`: how fast it actually moves (-1: guess from the state).
func _set_anim(id: int, state: String, spd := -1.0) -> void:
	var n: Node3D = nodes.get(id)
	if spd < 0.0:
		spd = {"walk": 1.7, "raid": 1.7, "flee": 5.0, "charge": 5.0}.get(state, 0.0)
	if n and n.has_meta("cm"):
		var cm: CharacterModel = n.get_meta("cm")
		if state == "dead":
			if cm._state != "death":
				cm.play_oneshot("death")
			return
		cm.animate(get_physics_process_delta_time(), spd, true, 0.0, false, false,
			state == "charge" and spd < 0.5 and animals.has(id) and FIGHT.get(animals[id].t, {}).has("block"))
		return
	if n == null or not n.has_meta("anim"):
		return
	var ap: AnimationPlayer = n.get_meta("anim")
	if n.get_meta("busy_t", 0.0) > 0.0 and state != "dead":
		# Attack / hit / roar clip still playing.
		n.set_meta("busy_t", n.get_meta("busy_t", 0.0) - get_physics_process_delta_time())
		return
	var want: Array = {"idle": ["idle"], "walk": ["walkslow", "walk", "walking", "jump"],
		"flee": ["run", "walking", "jump"], "charge": ["run", "walking", "jump"],
		"dead": ["death", "idle"]}.get(state, ["idle"])
	if state in ["flee", "charge"] and spd < 0.4:
		want = ["idle"]
	elif state in ["flee", "charge"] and spd < 3.0:
		want = ["walk", "walking", "walkslow", "run"]
	# The rigged giants' run preset hunches them onto all fours: they stride
	# with a quickened walk instead.
	var giant: bool = animals.has(id) and TYPES[animals[id].t].has("glb")
	if giant and state in ["flee", "charge"]:
		want = ["walk"]
	for c in want:
		if ap.has_animation(c):
			# Models without a run clip: play the walk cycle faster.
			ap.speed_scale = 2.0 if c == "walking" and state in ["flee", "charge"] else 1.0
			if giant and c == "walk" and state in ["flee", "charge"] and spd > 3.0:
				ap.speed_scale = 1.7
			if ap.current_animation != c:
				ap.play(c, 0.25)
			if state == "dead" and c == "idle":
				ap.stop()
			return

# ------------------------------------------------------------------ host simulation

var _cull_t := 0.0

## Far animals: no drawing, no skeleton animation (keeps phones cool).
func _cull() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for id in nodes:
		var n: Node3D = nodes[id]
		if animals[id].state == "dead" and animals[id].get("butchered", false):
			continue
		var near := n.global_position.distance_squared_to(cp) < 150.0 * 150.0
		if n.visible != near:
			n.visible = near
			if n.has_meta("anim"):
				(n.get_meta("anim") as AnimationPlayer).active = near
			if n.has_meta("cm") and (n.get_meta("cm") as CharacterModel).anim:
				(n.get_meta("cm") as CharacterModel).anim.active = near

func _physics_process(delta: float) -> void:
	if world == null:
		return
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.5
		_cull()
	if Game.is_server():
		_simulate(delta)
		_sync_t -= delta
		if _sync_t <= 0.0:
			_sync_t = SYNC_RATE
			_broadcast()
	else:
		_interpolate(delta)

func _simulate(delta: float) -> void:
	for id in animals:
		var a: Dictionary = animals[id]
		var d: Dictionary = TYPES[a.t]
		if a.state == "dead":
			a.timer -= delta
			if a.timer <= 0.0:
				if d.get("raider", false):
					a.timer = INF
					if not a.get("butchered", false):
						a.butchered = true
						world._bcast_node(self, "animal_gone", [id])
				else:
					_respawn(id)
			continue
		if a.state == "raid":
			_raid_step(id, a, delta)
			continue
		a.timer -= delta
		a.cd = maxf(0.0, a.cd - delta)
		var speed := 0.0
		match a.state:
			"idle":
				if a.timer <= 0.0:
					var g: Vector3 = a.home + Vector3(_rng.randf_range(-HERD_R, HERD_R), 0, _rng.randf_range(-HERD_R, HERD_R))
					a.goal = g
					a.state = "walk"
					a.timer = 14.0
				_scare_check(id, a)
			"walk":
				speed = d.speed
				if Vector2(a.p.x - a.goal.x, a.p.z - a.goal.z).length() < 1.0 or a.timer <= 0.0:
					a.state = "idle"
					a.timer = _rng.randf_range(3, 10)
				_scare_check(id, a)
			"flee":
				speed = d.run
				var tp := world.player_node(a.target)
				if tp:
					var away: Vector3 = a.p - tp.global_position
					away.y = 0
					a.goal = a.p + away.normalized() * 10.0
				if a.timer <= 0.0:
					a.state = "idle"
					a.timer = 2.0
					a.home = a.p
			"charge":
				speed = d.run
				var tp := world.player_node(a.target)
				if tp == null or a.timer <= 0.0:
					a.state = "flee"
					a.timer = 6.0
				else:
					a.goal = tp.global_position
					if d.get("hunter", false) and world.near_lit_fire(tp.global_position, 7.0):
						# Fire keeps wolves away.
						a.state = "flee"
						a.timer = 8.0
					elif a.has("cave") and not Caves.in_hall(a.cave, tp.global_position, -2.0):
						# Target left the cave: go back to guarding.
						a.state = "walk"
						a.goal = a.home
						a.timer = 20.0
					else:
						speed = _fight(id, a, d, tp, delta)
		if speed > 0.0:
			var to: Vector3 = a.goal - a.p
			to.y = 0
			if to.length() > 0.05:
				var want_yaw := atan2(to.x, to.z)
				a.yaw = lerp_angle(a.yaw, want_yaw, minf(1.0, delta * 4.0))
				var step := Vector3(sin(a.yaw), 0, cos(a.yaw)) * speed * delta
				var np: Vector3 = a.p + step
				# Stay out of deep water, off the map edge and inside cave halls.
				var h := _ground(a, np)
				if not is_nan(h):
					np.y = h
					a.p = np
				else:
					a.goal = a.home
					if a.state == "walk":
						a.state = "idle"
						a.timer = 1.0
		var n: Node3D = nodes[id]
		a.spd = speed if n.global_position.distance_squared_to(a.p) > 0.0001 else 0.0
		n.global_position = a.p
		n.rotation.y = a.yaw
		_set_anim(id, a.state, a.spd)

static func _flat_dist(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()

# ------------------------------------------------------------------ fighting (host)

## One step of a fight with player `tp`. Returns the speed to move at
## (towards a.goal); 0 while winding up, recovering or reeling.
func _fight(id: int, a: Dictionary, d: Dictionary, tp: Node3D, delta: float) -> float:
	var f: Dictionary = FIGHT.get(a.t, {})
	var reach := float(d.get("reach", 1.6))
	var to: Vector3 = tp.global_position - a.p
	to.y = 0.0
	var dist := to.length()
	if dist < 12.0:
		a.timer = maxf(a.timer, 8.0)   # don't give up mid-fight
	if a.get("stag_t", 0.0) > 0.0:
		a.stag_t -= delta
		return 0.0
	match a.get("atk", ""):
		"windup":
			a.atk_t -= delta
			# Tracks the target early in the wind-up, committed at the end.
			if a.atk_t > 0.22:
				_face(a, to, delta * 7.0)
			if a.atk_t <= 0.0:
				_strike(id, a, d, f)
			return 0.0
		"recover":
			a.atk_t -= delta
			if a.atk_t <= 0.0:
				a.atk = ""
				a.cd = _rng.randf_range(0.25, 0.6) if d.get("boss", false) else _rng.randf_range(0.5, 1.4)
			return 0.0
	a.goal = tp.global_position
	if dist < reach + 0.25 and a.cd <= 0.0 and _may_attack(id, a, d):
		_begin_attack(id, a, d, f)
		_face(a, to, 1.0)
		return 0.0
	if dist < reach * 0.7:
		_face(a, to, delta * 6.0)
		return 0.0
	if dist < reach + 3.5 and (a.cd > 0.0 or not _may_attack(id, a, d)):
		# Waiting for an opening: circle the target at a little distance.
		var side := 1.0 if id % 2 == 0 else -1.0
		var r := reach + 1.6
		var ang := atan2(-to.x, -to.z) + side * 0.9
		a.goal = tp.global_position + Vector3(sin(ang), 0, cos(ang)) * r
		if _flat_dist(a.goal, a.p) < 0.4:
			_face(a, to, delta * 6.0)
			return 0.0
		return float(d.speed) * 1.4
	return float(d.run)

func _face(a: Dictionary, to: Vector3, t: float) -> void:
	if Vector2(to.x, to.z).length() > 0.05:
		a.yaw = lerp_angle(a.yaw, atan2(to.x, to.z), clampf(t, 0.0, 1.0))

## Attack tokens: no more than MAX_ATTACKERS swing at one player at a time.
func _may_attack(id: int, a: Dictionary, d: Dictionary) -> bool:
	if d.get("boss", false):
		return true
	var n := 0
	for oid in animals:
		if oid == id:
			continue
		var o: Dictionary = animals[oid]
		if o.state == "charge" and o.get("target", -1) == a.target and o.get("atk", "") != "":
			n += 1
	return n < MAX_ATTACKERS

func _begin_attack(id: int, a: Dictionary, d: Dictionary, f: Dictionary) -> void:
	var enraged: bool = d.get("boss", false) and a.hp < float(d.hp) * 0.35
	a.swings = int(a.get("swings", 0)) + 1
	var kind := "swing"
	if d.get("stomp", false) and a.swings % 3 == 0:
		kind = "stomp"
	elif f.has("heavy") and a.swings % int(f.heavy) == 0:
		kind = "heavy"
	var w: float = float(f.get("windup", 0.6)) * [1.25, 1.0, 0.85][Settings.difficulty]
	if kind != "swing":
		w *= 1.35
	if enraged:
		w *= 0.8
	a.atk = "windup"
	a.atk_t = w
	a.atk_kind = kind
	world._bcast_node(self, "monster_attack", [id, kind, w])

func _strike(id: int, a: Dictionary, d: Dictionary, f: Dictionary) -> void:
	var enraged: bool = d.get("boss", false) and a.hp < float(d.hp) * 0.35
	a.atk = "recover"
	a.atk_t = float(f.get("recover", 0.8)) * (0.7 if enraged else 1.0)
	var reach := float(d.get("reach", 1.6))
	var dmg: float = float(d.bite) * Settings.enemy_mult()
	var msg: String = d.get("msg", "Yaban domuzu saldırdı!")
	var fwd := Vector3(sin(a.yaw), 0, cos(a.yaw))
	a.struck = {}
	if a.atk_kind == "stomp":
		world._bcast_node(self, "monster_stomp", [id])
		for pid in world.pinfo:
			var pn := world.player_node(pid)
			if pn and _flat_dist(pn.global_position, a.p) < reach + 2.8:
				a.struck[pid] = true
				world.strike_player(pid, id, dmg * 0.8, a.p, "stomp", msg)
		return
	if a.atk_kind == "heavy":
		dmg *= 1.5
	# Every player in reach in front of the blow is hit: stepping back or
	# aside during the wind-up makes it miss.
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn == null:
			continue
		var to: Vector3 = pn.global_position - a.p
		to.y = 0.0
		var dist := to.length()
		if dist < reach + 0.55 and (dist < 0.5 or fwd.dot(to / dist) > 0.25):
			a.struck[pid] = true
			world.strike_player(pid, id, dmg, a.p, a.atk_kind, msg)

## Host: player `peer` parried enemy `id`. It reels; the next blow is a riposte.
func parried(peer: int, id: int) -> void:
	if not animals.has(id):
		return
	var a: Dictionary = animals[id]
	if a.state == "dead" or a.get("atk", "") != "recover" or not a.get("struck", {}).has(peer):
		return
	var d: Dictionary = TYPES[a.t]
	var t := 0.9 if d.get("boss", false) else (1.15 if FIGHT.get(a.t, {}).get("poise", false) else 1.5)
	a.atk = ""
	a.stag_t = t
	a.parried_by = peer
	a.cd = 0.3
	world._bcast_node(self, "animal_stagger", [id, t, true])

## Host: a player's melee strike (World.request_attack). Light strikes hit the
## closest enemy in a cone, heavy ones cleave into a second one. Returns {result, id, frac}.
func melee(peer: int, origin: Vector3, dir: Vector3, reach: float, dmg: float, kind: String,
		crouching: bool) -> Dictionary:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var cone := 0.42 if kind == "light" else 0.2
	var cands := []
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			continue
		var td: Dictionary = TYPES[a.t]
		var hr: float = td.get("hit_r", 1.1) * 0.75
		var to: Vector3 = a.p - origin
		to.y = 0.0
		var dist := to.length()
		if dist - hr > reach + 0.35:
			continue
		if dist > 0.6 and flat.dot(to / dist) < cone:
			continue
		cands.append([dist, id])
	if cands.is_empty():
		return {"result": "", "id": -1, "frac": 1.0}
	cands.sort()
	var out := {"result": "", "id": -1, "frac": 1.0}
	for i in mini(cands.size(), 1 if kind == "light" else 2):
		var id: int = cands[i][1]
		var r := _melee_one(peer, id, origin, dmg * (1.0 if i == 0 else 0.6), kind, crouching)
		if i == 0:
			out = {"result": r, "id": id, "frac": hp_frac(id)}
	return out

func _melee_one(peer: int, id: int, origin: Vector3, dmg: float, kind: String, crouching: bool) -> String:
	var a: Dictionary = animals[id]
	var d: Dictionary = TYPES[a.t]
	var f: Dictionary = FIGHT.get(a.t, {})
	var to_att: Vector3 = origin - a.p
	to_att.y = 0.0
	var facing := Vector3(sin(a.yaw), 0, cos(a.yaw)).dot(to_att.normalized()) > 0.35
	var fighting: bool = a.state == "charge"
	var result := "hit"
	if fighting and a.get("stag_t", 0.0) > 0.0 and a.get("parried_by", -1) == peer:
		# Riposte after a parry (heavy blows are strong enough already;
		# giants and bosses take less).
		dmg *= (1.5 if kind == "heavy" else 2.0) * (0.8 if f.get("poise", false) or d.get("boss", false) else 1.0)
		result = "crit"
		a.parried_by = -1
	elif not fighting and a.state != "flee":
		# They never saw it coming.
		dmg *= 3.0 if crouching else 1.4
		result = "sneak" if crouching else "hit"
	elif fighting and facing and a.get("atk", "") == "" and a.get("stag_t", 0.0) <= 0.0 and f.has("block") \
			and not a.get("no_guard", false):
		if kind == "heavy":
			a.stag_t = 1.1
			a.atk = ""
			world._bcast_node(self, "animal_stagger", [id, 1.1, false])
			return "guardbreak"
		if _rng.randf() < float(f.block):
			# Blocked: and they answer at once.
			world._bcast_node(self, "animal_block", [id])
			a.cd = 0.0
			return "blocked"
	_apply_hit(peer, id, dmg)
	if a.state == "dead":
		return result
	# Flinch: light hits interrupt small fighters, heavy hits stagger anyone
	# but bosses. Giants shrug off light hits.
	var poise: bool = f.get("poise", false) or d.get("boss", false)
	var stag := 0.0
	if kind == "heavy":
		stag = 0.0 if d.get("boss", false) else (0.5 if poise else 0.9)
	elif not poise:
		stag = 0.32
	if stag > a.get("stag_t", 0.0):
		a.stag_t = stag
		a.atk = ""
		world._bcast_node(self, "animal_stagger", [id, stag, false])
	if kind == "heavy" and not poise:
		var push: Vector3 = a.p - to_att.normalized() * 0.8
		var h := _ground(a, push)
		if not is_nan(h):
			push.y = h
			a.p = push
	return result

func hp_frac(id: int) -> float:
	if not animals.has(id):
		return 0.0
	var a: Dictionary = animals[id]
	if Game.is_server():
		return clampf(float(a.hp) / float(TYPES[a.t].hp), 0.0, 1.0) if a.state != "dead" else 0.0
	return a.get("hp_frac", 1.0) if a.state != "dead" else 0.0

func set_hp_frac(id: int, f: float) -> void:
	if animals.has(id):
		animals[id].hp_frac = f

func is_night() -> bool:
	return world.time_of_day < 5.5 or world.time_of_day > 20.5

func _scare_check(id: int, a: Dictionary) -> void:
	var d: Dictionary = TYPES[a.t]
	if d.get("hunter", false):
		_hunt_check(a)
		return
	if d.has("stalker"):
		_stalk_check(id, a, d)
		return
	if d.get("aggressive", false):
		return
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn == null:
			continue
		var dist: float = pn.global_position.distance_to(a.p)
		var sneaking: bool = pn.get("crouching") == true
		if dist < (3.5 if sneaking else 9.0):
			a.state = "flee"
			a.target = pid
			a.timer = 5.0
			return

## Goblins, tekgözler and bosses: attack whoever comes close (farther at night).
func _stalk_check(id: int, a: Dictionary, d: Dictionary) -> void:
	var r: float = float(d.stalker) * (1.4 if is_night() and not a.has("cave") else 1.0)
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn == null:
			continue
		if a.has("cave") and not Caves.in_hall(a.cave, pn.global_position, -2.0):
			continue
		var sneaking: bool = pn.get("crouching") == true
		if _flat_dist(pn.global_position, a.p) < (r * 0.55 if sneaking else r):
			a.state = "charge"
			a.target = pid
			a.timer = 30.0 if d.get("boss", false) else 16.0
			if d.get("boss", false) and not a.get("roared", false):
				a.roared = true
				world._bcast_node(self, "boss_roar", [id])
			return

## Wolves: hunt at night (unless the player is by a fire), shy by day.
func _hunt_check(a: Dictionary) -> void:
	var night := is_night()
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn == null:
			continue
		var dist: float = pn.global_position.distance_to(a.p)
		var sneaking: bool = pn.get("crouching") == true
		if night and dist < (8.0 if sneaking else 18.0) and not world.near_lit_fire(pn.global_position, 7.0):
			a.state = "charge"
			a.target = pid
			a.timer = 14.0
			return
		if not night and dist < 12.0:
			a.state = "flee"
			a.target = pid
			a.timer = 6.0
			return

func _respawn(id: int) -> void:
	var a: Dictionary = animals[id]
	if TYPES[a.t].get("boss", false):
		a.timer = INF
		return
	a.hp = TYPES[a.t].hp
	a.p = a.home
	a.p.y = 0.0 if a.has("cave") else tg.height_at(a.p.x, a.p.z)
	a.state = "idle"
	a.timer = 3.0
	world._bcast_node(self, "animal_alive", [id, a.p])

## Host: an arrow (World.request_shoot). Returns true if something was hit.
func hit(attacker: int, origin: Vector3, dir: Vector3, reach: float, dmg: float) -> bool:
	var best := -1
	var bd := INF
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			continue
		var td: Dictionary = TYPES[a.t]
		var hr: float = td.get("hit_r", 1.1)
		var c: Vector3 = a.p + Vector3(0, td.get("hit_h", 0.6), 0)
		var to := c - origin
		var along := to.dot(dir)
		if along < 0.0 or along > reach + 0.8 + (hr - 1.1):
			continue
		var off := (to - dir * along).length()
		if off < hr and along < bd:
			bd = along
			best = id
	if best < 0:
		return false
	var a: Dictionary = animals[best]
	if a.state != "charge" and a.state != "flee":
		dmg *= 1.5    # unaware
	_apply_hit(attacker, best, dmg)
	return true

func _apply_hit(attacker: int, best: int, dmg: float) -> void:
	var a: Dictionary = animals[best]
	a.hp -= dmg
	if TYPES[a.t].get("boss", false):
		world._bcast_node(self, "boss_hp", [best, maxf(a.hp, 0.0)])
	a.target = attacker
	if a.state == "raid":
		a.state = "charge"
		a.timer = 12.0
	if a.hp <= 0.0:
		a.state = "dead"
		a.atk = ""
		a.timer = INF if TYPES[a.t].get("boss", false) else RESPAWN
		world._bcast_node(self, "animal_dead", [best, a.p, a.yaw])
		world.on_kill(attacker, a.t)
		if TYPES[a.t].get("human", false):
			world._toast_to(attacker, "%s yere serildi! Üstünü arayabilirsin.", [TYPES[a.t].name])
		else:
			world._toast_to(attacker, "%s avlandı! Kesmek için etkileşime geç.", [TYPES[a.t].name])
	elif TYPES[a.t].get("aggressive", false):
		a.state = "charge"
		a.timer = 30.0 if TYPES[a.t].get("boss", false) else 14.0
	else:
		a.state = "flee"
		a.timer = 7.0
	world._bcast_node(self, "animal_hurt", [best, hp_frac(best)])

## Host: butcher a carcass. Returns the drops given (empty if not possible).
func butcher(id: int) -> Dictionary:
	if not animals.has(id) or animals[id].state != "dead" or animals[id].get("butchered", false):
		return {}
	animals[id].butchered = true
	world._bcast_node(self, "animal_gone", [id])
	return TYPES[animals[id].t].drops

func prompt(id: int) -> String:
	if not animals.has(id):
		return ""
	var a: Dictionary = animals[id]
	var nm := tr(TYPES[a.t].name)
	if a.state == "dead":
		if TYPES[a.t].get("human", false):
			return tr("%s (yerde) — Üstünü ara [E]") % nm
		return tr("%s (ölü) — Kes [E]") % nm
	var key := Settings.key_text("attack").split(" ")[0]
	if Settings.use_touch_ui():
		key = tr("Saldır")
	return tr("%s — Avla [%s]") % [nm, key]

# ------------------------------------------------------------------ sync

func _broadcast() -> void:
	var data := PackedFloat32Array()
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			continue
		data.append_array([id, a.p.x, a.p.z, a.yaw, ["idle", "walk", "flee", "charge"].find(a.state)])
	for p in world.ready_peers:
		snapshot.rpc_id(p, data)

@rpc("authority", "unreliable_ordered", "call_remote", 2)
func snapshot(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 4 < data.size():
		var id := int(data[i])
		if animals.has(id) and animals[id].state != "dead":
			var a: Dictionary = animals[id]
			a.net_p = Vector3(data[i + 1], tg.height_at(data[i + 1], data[i + 2]), data[i + 2])
			a.net_yaw = data[i + 3]
			a.state = ["idle", "walk", "flee", "charge"][clampi(int(data[i + 4]), 0, 3)]
		i += 5

func _interpolate(delta: float) -> void:
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			continue
		var n: Node3D = nodes[id]
		var before := n.global_position
		if n.global_position.distance_to(a.net_p) > 10.0:
			n.global_position = a.net_p
		else:
			n.global_position = n.global_position.lerp(a.net_p, clampf(delta * 6.0, 0, 1))
		n.rotation.y = lerp_angle(n.rotation.y, a.net_yaw, clampf(delta * 6.0, 0, 1))
		a.p = n.global_position
		var moved := Vector2(a.p.x - before.x, a.p.z - before.z).length() / maxf(delta, 0.001)
		a.spd = lerpf(float(a.get("spd", 0.0)), minf(moved, 9.0), 0.15)
		_set_anim(id, a.state, a.spd)

@rpc("authority", "reliable")
func animal_dead(id: int, p: Vector3, yaw: float) -> void:
	var a: Dictionary = animals[id]
	a.state = "dead"
	a.p = p
	a.butchered = false
	var n: Node3D = nodes[id]
	n.global_position = p
	n.rotation.y = yaw
	_set_anim(id, "dead")
	if n.has_meta("cm"):
		pass
	elif not n.has_meta("anim") or not (n.get_meta("anim") as AnimationPlayer).has_animation("death"):
		n.get_node("Model").rotation.z = PI / 2  # no death clip: lie on the side

@rpc("authority", "reliable")
func animal_hurt(id: int, frac: float) -> void:
	set_hp_frac(id, frac)
	var n: Node3D = nodes.get(id)
	if n:
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * 1.08, 0.06)
		tw.tween_property(n, "scale", Vector3.ONE, 0.1)
	Sfx.play_at("hit_animal", n.global_position if n else Vector3.ZERO)

## Everyone: enemy `id` winds up a blow that lands in `windup` seconds. The
## clip is timed to land with it, and a tell shows over its head: amber for
## a blow you can block or parry, red for one you must dodge.
@rpc("authority", "reliable")
func monster_attack(id: int, kind: String, windup: float) -> void:
	var n: Node3D = nodes.get(id)
	if n == null or not animals.has(id):
		return
	var t: String = animals[id].t
	if n.has_meta("cm"):
		var cm: CharacterModel = n.get_meta("cm")
		var clips: Array = FIGHT.get(t, {}).get("clips", ["action"])
		var clip: String = "action" if kind == "heavy" else clips[int(animals[id].get("swings_seen", 0)) % clips.size()]
		animals[id].swings_seen = int(animals[id].get("swings_seen", 0)) + 1
		cm.play_strike(clip, windup, windup + float(FIGHT.get(t, {}).get("recover", 0.7)) * 0.8)
	elif n.has_meta("anim"):
		var ap: AnimationPlayer = n.get_meta("anim")
		var clip := "roar" if kind == "stomp" and ap.has_animation("roar") else "attack"
		if ap.has_animation(clip):
			var ln := ap.get_animation(clip).length
			ap.play(clip, 0.12)
			ap.speed_scale = clampf(ln * 0.5 / maxf(windup, 0.1), 0.35, 1.6)
			n.set_meta("busy_t", windup + float(FIGHT.get(t, {}).get("recover", 0.8)) * 0.8)
	_tell(n, id, kind, windup)
	var h := float(TYPES[t].get("height", 1.6))
	Sfx.play_at("swing", n.global_position + Vector3(0, h * 0.6, 0), 2.0 if kind == "swing" else 6.0)

func _tell(n: Node3D, id: int, kind: String, windup: float) -> void:
	var l: Label3D = n.get_node_or_null("Tell")
	if l == null:
		l = Label3D.new()
		l.name = "Tell"
		l.text = "!"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0022
		l.font_size = 72
		l.outline_size = 16
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.position.y = float(TYPES[animals[id].t].get("height", 1.6)) * (1.0 / maxf(n.scale.y, 0.01)) + 0.45
		n.add_child(l)
	var c := Color(1.0, 0.62, 0.18) if kind == "swing" else Color(1.0, 0.18, 0.12)
	l.modulate = Color(c, 0.55)
	l.scale = Vector3.ONE * 0.8
	l.visible = true
	if l.has_meta("tw"):
		var old: Tween = l.get_meta("tw")
		if old and old.is_valid():
			old.kill()
	var tw := l.create_tween()
	l.set_meta("tw", tw)
	# The last moments of the wind-up are the parry window: the tell flares.
	tw.tween_interval(maxf(windup - 0.28, 0.0))
	tw.tween_property(l, "modulate", Color(c.lightened(0.35), 1.0), 0.08)
	tw.parallel().tween_property(l, "scale", Vector3.ONE * 1.35, 0.08)
	tw.tween_interval(0.25)
	tw.tween_callback(func(): l.visible = false)

func _hide_tell(n: Node3D) -> void:
	var l: Label3D = n.get_node_or_null("Tell")
	if l:
		if l.has_meta("tw"):
			var old: Tween = l.get_meta("tw")
			if old and old.is_valid():
				old.kill()
		l.visible = false

@rpc("authority", "reliable")
func monster_stomp(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n == null:
		return
	Fx.burst(world, n.global_position + Vector3(0, 0.3, 0), Color(0.55, 0.5, 0.42), 26, 0.22, 5.0)
	Sfx.play_at("mine", n.global_position, 6.0)
	var me: Node3D = Game.local_player
	if me and me.global_position.distance_to(n.global_position) < 14.0 and me.has_method("shake"):
		me.shake(0.5)

## Everyone: enemy `id` reels for `t` seconds (parried, guard broken, flinch).
@rpc("authority", "reliable")
func animal_stagger(id: int, t: float, parry: bool) -> void:
	var n: Node3D = nodes.get(id)
	if n == null:
		return
	_hide_tell(n)
	if animals.has(id):
		animals[id].stag_t = t
	if n.has_meta("cm"):
		var cm: CharacterModel = n.get_meta("cm")
		cm.play_oneshot("guard_break" if t >= 1.0 else "hit", 1.0 if t >= 1.0 else 1.3, t)
	elif n.has_meta("anim"):
		var ap: AnimationPlayer = n.get_meta("anim")
		for c in ["hit", "hurt", "idle"]:
			if ap.has_animation(c):
				ap.play(c, 0.1)
				ap.speed_scale = 1.0
				break
		n.set_meta("busy_t", t)
		var m: Node3D = n.get_node_or_null("Model")
		if m and t >= 0.5:
			var tw := m.create_tween()
			tw.tween_property(m, "rotation:x", -0.18, 0.12)
			tw.tween_property(m, "rotation:x", 0.0, maxf(t - 0.12, 0.1))
	if parry:
		var h := float(TYPES[animals[id].t].get("height", 1.6)) if animals.has(id) else 1.6
		Fx.burst(world, n.global_position + Vector3(0, h * 0.6, 0), Color(1.0, 0.85, 0.4), 20, 0.06, 4.5)

## Everyone: enemy `id` caught a blow on its weapon.
@rpc("authority", "reliable")
func animal_block(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n == null:
		return
	if n.has_meta("cm"):
		(n.get_meta("cm") as CharacterModel).play_oneshot("block_hit", 1.5, 0.35)
	Sfx.play_at("block", n.global_position + Vector3(0, 1.2, 0), 2.0)
	Fx.burst(world, n.global_position + Vector3(0, 1.3, 0), Color(1.0, 0.85, 0.45), 12, 0.05, 3.5)

@rpc("authority", "reliable")
func boss_roar(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n == null or id < 0:
		return
	if n.has_meta("anim"):
		var ap: AnimationPlayer = n.get_meta("anim")
		if ap.has_animation("roar"):
			ap.play("roar", 0.2)
			n.set_meta("busy_t", minf(ap.get_animation("roar").length, 2.0))
	Sfx.play_at("roar", n.global_position, 8.0)
	if world.hud and world.hud.has_method("show_banner"):
		world.hud.show_banner(tr(TYPES[animals[id].t].name), "")

@rpc("authority", "reliable")
func boss_hp(id: int, hp: float) -> void:
	if animals.has(id):
		animals[id].hp = hp

## Local: the boss of the cave the camera is in, for the HUD bar ({} if none).
func boss_view(cid: String) -> Dictionary:
	for id in animals:
		var a: Dictionary = animals[id]
		var d: Dictionary = TYPES[a.t]
		if d.get("cave", "") == cid and d.get("boss", false):
			if a.state == "dead":
				return {}
			return {"name": d.name, "hp": float(a.hp), "max": float(d.hp)}
	return {}

@rpc("authority", "reliable")
func animal_gone(id: int) -> void:
	animals[id].butchered = true
	nodes[id].visible = false
	nodes[id].process_mode = Node.PROCESS_MODE_DISABLED
	nodes[id].collision_layer = 0

@rpc("authority", "reliable")
func animal_alive(id: int, p: Vector3) -> void:
	var a: Dictionary = animals[id]
	a.state = "idle"
	a.p = p
	a.net_p = p
	a.butchered = false
	a.hp = TYPES[a.t].hp
	var n: Node3D = nodes[id]
	n.visible = true
	n.process_mode = Node.PROCESS_MODE_INHERIT
	n.collision_layer = 1
	n.global_position = p
	var m := n.get_node_or_null("Model")
	if m and not n.has_meta("cm"):
		m.rotation.z = 0.0
	if n.has_meta("cm"):
		(n.get_meta("cm") as CharacterModel).clear_oneshot()
		(n.get_meta("cm") as CharacterModel)._state = ""

## Host -> joining client: who is dead / butchered right now.
func state_for_join() -> Dictionary:
	var dead := {}
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			dead[id] = [a.p, a.yaw, a.get("butchered", false)]
	return dead

func apply_join_state(dead: Dictionary) -> void:
	for id in dead:
		animal_dead(int(id), dead[id][0], dead[id][1])
		if dead[id][2]:
			animal_gone(int(id))

# ------------------------------------------------------------------ raids (host)

## Sends up to `n` raiders from `from` towards `target` (the village store).
func start_raid(from: Vector3, target: Vector3, n: int) -> int:
	var sent := 0
	for id in animals:
		var a: Dictionary = animals[id]
		if sent >= n or not TYPES[a.t].get("raider", false) or a.state != "dead" or not a.get("butchered", false):
			continue
		var p := from + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
		p.y = tg.height_at(p.x, p.z)
		world._bcast_node(self, "animal_alive", [id, p])
		a.hp = TYPES[a.t].hp
		a.p = p
		a.home = from
		a.goal = target
		a.state = "raid"
		a.timer = 240.0
		a.butchered = false
		sent += 1
	return sent

func raiders_active() -> int:
	var n := 0
	for id in animals:
		var a: Dictionary = animals[id]
		if TYPES[a.t].get("raider", false) and a.state in ["raid", "charge"]:
			n += 1
	return n

func _raid_step(id: int, a: Dictionary, delta: float) -> void:
	var d: Dictionary = TYPES[a.t]
	a.timer -= delta
	a.cd = maxf(0.0, a.cd - delta)
	# Anyone defending nearby gets attacked first.
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn and pn.global_position.distance_to(a.p) < 22.0:
			a.state = "charge"
			a.target = pid
			a.timer = 20.0
			return
	var to: Vector3 = a.goal - a.p
	to.y = 0
	if to.length() < 2.5 or a.timer <= 0.0:
		if to.length() < 2.5:
			world.raid_loot(a.goal)
		a.state = "flee"
		a.timer = 14.0
		a.goal = a.home
		return
	a.yaw = lerp_angle(a.yaw, atan2(to.x, to.z), minf(1.0, delta * 4.0))
	var np: Vector3 = a.p + Vector3(sin(a.yaw), 0, cos(a.yaw)) * d.speed * 1.6 * delta
	np.y = tg.height_at(np.x, np.z)
	a.p = np
	var n: Node3D = nodes[id]
	n.global_position = a.p
	n.rotation.y = a.yaw
	_set_anim(id, "raid")
