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
	"boar":    {"name": "Yaban Domuzu", "model": "Pig", "hp": 45.0, "speed": 1.4, "run": 5.6,
		"count": 12, "drops": {"raw_meat": 3, "hide": 1}, "tint": Color(0.36, 0.27, 0.2), "scale": 1.1,
		"biome": "forest", "aggressive": true, "bite": 9.0},
	"aurochs": {"name": "Yaban Sığırı", "model": "Cow", "hp": 90.0, "speed": 1.3, "run": 5.0,
		"count": 6, "drops": {"raw_meat": 6, "hide": 2}, "tint": Color(0.3, 0.22, 0.17),
		"biome": "meadow"},
	"horse":   {"name": "Yaban Atı", "model": "Horse", "hp": 70.0, "speed": 1.6, "run": 8.0,
		"count": 8, "drops": {"raw_meat": 4, "hide": 2}, "tint": Color(0.55, 0.4, 0.26),
		"biome": "meadow"},
	# Night predator: hunts players in the dark, keeps away from campfires.
	"wolf":    {"name": "Kurt", "model": "Wolf", "hp": 50.0, "speed": 1.5, "run": 6.4,
		"count": 12, "drops": {"raw_meat": 2, "hide": 2}, "tint": Color(0.46, 0.45, 0.45), "scale": 1.0,
		"biome": "forest", "aggressive": true, "bite": 11.0, "hunter": true, "msg": "Kurt saldırdı!"},
	# Raiders: hidden until World starts a raid on the players' village.
	"bandit":  {"name": "Haydut", "human": true, "hp": 60.0, "speed": 1.7, "run": 5.0,
		"count": 5, "drops": {"flatbread": 1, "arrow": 3, "hide": 1}, "aggressive": true, "bite": 12.0,
		"raider": true, "msg": "Haydut vurdu!", "biome": "meadow"},
}
const NET_STATES := ["idle", "walk", "flee", "charge", "raid"]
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

func _find_home(biome: String) -> Vector3:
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
	var model: Node3D = null if d.get("human", false) else AssetLibrary.instance(d.model)
	if d.get("human", false):
		var cm := CharacterModel.new()
		cm.outfit = "warrior"
		cm.look = "m"
		cm.hair_seed = "bandit%d" % id
		cm.name = "Model"
		cm.rotation.y = PI   # characters face -Z, animals +Z
		body.add_child(cm)
		body.set_meta("cm", cm)
		cm.ready.connect(func():
			cm.hold("spear" if id % 2 == 0 else "knife")
			_darken(cm))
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
	cs.shape = box
	cs.position.y = hgt * 0.5
	body.add_child(cs)
	add_child(body)
	body.global_position = a.p
	body.rotation.y = a.yaw
	nodes[id] = body
	_set_anim(id, "idle")

## Raiders wear dark, dyed clothes so they read as enemies at a glance.
func _darken(cm: CharacterModel) -> void:
	for mi in cm.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(si)
			if mat is BaseMaterial3D and not mat.resource_name.contains("Body") and not mat.resource_name.contains("Eye") \
					and not mat.resource_name.contains("Hair") and not mat.resource_name.contains("Superhero"):
				var dm: BaseMaterial3D = mat.duplicate()
				dm.albedo_color = Color(0.42, 0.3, 0.3)
				m.set_surface_override_material(si, dm)

func _set_anim(id: int, state: String) -> void:
	var n: Node3D = nodes.get(id)
	if n and n.has_meta("cm"):
		var cm: CharacterModel = n.get_meta("cm")
		if state == "dead":
			if cm._state != "death":
				cm.play_oneshot("death")
			return
		var spd: float = {"walk": 1.7, "raid": 1.7, "flee": 5.0, "charge": 5.0}.get(state, 0.0)
		cm.animate(get_physics_process_delta_time(), spd, true, 0.45 if n.get_meta("attack_t", 0.0) > 0.0 else 0.0)
		n.set_meta("attack_t", maxf(0.0, n.get_meta("attack_t", 0.0) - get_physics_process_delta_time()))
		return
	if n == null or not n.has_meta("anim"):
		return
	var ap: AnimationPlayer = n.get_meta("anim")
	var want: Array = {"idle": ["idle"], "walk": ["walkslow", "walk", "walking", "jump"],
		"flee": ["run", "walking", "jump"], "charge": ["run", "walking", "jump"],
		"dead": ["death", "idle"]}.get(state, ["idle"])
	for c in want:
		if ap.has_animation(c):
			# Models without a run clip: play the walk cycle faster.
			ap.speed_scale = 2.0 if c == "walking" and state in ["flee", "charge"] else 1.0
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
					elif tp.global_position.distance_to(a.p) < 1.6 and a.cd <= 0.0:
						a.cd = 1.6
						world.damage_player(a.target, d.bite, d.get("msg", "Yaban domuzu saldırdı!"))
		if speed > 0.0:
			var to: Vector3 = a.goal - a.p
			to.y = 0
			if to.length() > 0.05:
				var want_yaw := atan2(to.x, to.z)
				a.yaw = lerp_angle(a.yaw, want_yaw, minf(1.0, delta * 4.0))
				var step := Vector3(sin(a.yaw), 0, cos(a.yaw)) * speed * delta
				var np: Vector3 = a.p + step
				var h := tg.height_at(np.x, np.z)
				# Stay out of deep water and off the map edge.
				if h > TerrainGen.WATER - 0.2 and tg.slope_at(np.x, np.z) < 0.6 \
						and absf(np.x) < TerrainGen.HALF - 60 and absf(np.z) < TerrainGen.HALF - 60:
					np.y = h
					a.p = np
				else:
					a.goal = a.home
					if a.state == "walk":
						a.state = "idle"
						a.timer = 1.0
		var n: Node3D = nodes[id]
		n.global_position = a.p
		n.rotation.y = a.yaw
		_set_anim(id, a.state)

func is_night() -> bool:
	return world.time_of_day < 5.5 or world.time_of_day > 20.5

func _scare_check(id: int, a: Dictionary) -> void:
	var d: Dictionary = TYPES[a.t]
	if d.get("hunter", false):
		_hunt_check(a)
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
	a.hp = TYPES[a.t].hp
	a.p = a.home
	a.p.y = tg.height_at(a.p.x, a.p.z)
	a.state = "idle"
	a.timer = 3.0
	world._bcast_node(self, "animal_alive", [id, a.p])

## Host: called by World.request_attack. Returns true if something was hit.
func hit(attacker: int, origin: Vector3, dir: Vector3, reach: float, dmg: float) -> bool:
	var best := -1
	var bd := INF
	for id in animals:
		var a: Dictionary = animals[id]
		if a.state == "dead":
			continue
		var c: Vector3 = a.p + Vector3(0, 0.6, 0)
		var to := c - origin
		var along := to.dot(dir)
		if along < 0.0 or along > reach + 0.8:
			continue
		var off := (to - dir * along).length()
		if off < 1.1 and along < bd:
			bd = along
			best = id
	if best < 0:
		return false
	var a: Dictionary = animals[best]
	a.hp -= dmg
	a.target = attacker
	if a.state == "raid":
		a.state = "charge"
		a.timer = 12.0
	if a.hp <= 0.0:
		a.state = "dead"
		a.timer = RESPAWN
		world._bcast_node(self, "animal_dead", [best, a.p, a.yaw])
		world.on_kill(attacker, a.t)
		if TYPES[a.t].get("human", false):
			world._toast_to(attacker, "%s yere serildi! Üstünü arayabilirsin.", [TYPES[a.t].name])
		else:
			world._toast_to(attacker, "%s avlandı! Kesmek için etkileşime geç.", [TYPES[a.t].name])
	elif TYPES[a.t].get("aggressive", false):
		a.state = "charge"
		a.timer = 10.0
	else:
		a.state = "flee"
		a.timer = 7.0
	world._bcast_node(self, "animal_hurt", [best])
	return true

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
		if n.global_position.distance_to(a.net_p) > 10.0:
			n.global_position = a.net_p
		else:
			n.global_position = n.global_position.lerp(a.net_p, clampf(delta * 6.0, 0, 1))
		n.rotation.y = lerp_angle(n.rotation.y, a.net_yaw, clampf(delta * 6.0, 0, 1))
		a.p = n.global_position
		_set_anim(id, a.state)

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
func animal_hurt(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n:
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * 1.08, 0.06)
		tw.tween_property(n, "scale", Vector3.ONE, 0.1)
	Sfx.play_at("hit_animal", n.global_position if n else Vector3.ZERO)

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

@rpc("authority", "reliable")
func human_attack(id: int) -> void:
	var n: Node3D = nodes.get(id)
	if n and n.has_meta("cm"):
		n.set_meta("attack_t", 0.5)
		(n.get_meta("cm") as CharacterModel).play_oneshot("action")
		Sfx.play_at("swing", n.global_position + Vector3(0, 1, 0))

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
