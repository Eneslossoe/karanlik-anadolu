class_name Animals
extends Node3D
## Wild animals (Quaternius animated animals, CC0). Host simulates and is
## authoritative; clients get compact unreliable snapshots and interpolate.
## Hunting: World.request_attack damages them; a carcass is butchered with
## interact for meat/hide/wool. Boars fight back when hurt.

const TYPES := {
	"mouflon": {"name": "Yaban Koyunu", "model": "Sheep", "hp": 30.0, "speed": 1.2, "run": 5.2,
		"count": 9, "drops": {"raw_meat": 2, "hide": 1, "wool": 2}, "tint": Color(0.78, 0.66, 0.5), "scale": 1.2,
		"biome": "meadow"},
	"boar":    {"name": "Yaban Domuzu", "model": "Pig", "hp": 45.0, "speed": 1.4, "run": 5.6,
		"count": 6, "drops": {"raw_meat": 3, "hide": 1}, "tint": Color(0.36, 0.27, 0.2), "scale": 1.1,
		"biome": "forest", "aggressive": true, "bite": 9.0},
	"aurochs": {"name": "Yaban Sığırı", "model": "Cow", "hp": 90.0, "speed": 1.3, "run": 5.0,
		"count": 3, "drops": {"raw_meat": 6, "hide": 2}, "tint": Color(0.3, 0.22, 0.17),
		"biome": "meadow"},
	"horse":   {"name": "Yaban Atı", "model": "Horse", "hp": 70.0, "speed": 1.6, "run": 8.0,
		"count": 4, "drops": {"raw_meat": 4, "hide": 2}, "tint": Color(0.55, 0.4, 0.26),
		"biome": "meadow"},
	# Night predator: hunts players in the dark, keeps away from campfires.
	"wolf":    {"name": "Kurt", "model": "Wolf", "hp": 50.0, "speed": 1.5, "run": 6.4,
		"count": 6, "drops": {"raw_meat": 2, "hide": 2}, "tint": Color(0.46, 0.45, 0.45), "scale": 1.0,
		"biome": "forest", "aggressive": true, "bite": 11.0, "hunter": true, "msg": "Kurt saldırdı!"},
}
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
			id += 1

func _find_home(biome: String) -> Vector3:
	for k in 60:
		var x := _rng.randf_range(-TerrainGen.HALF + 75, TerrainGen.HALF - 75)
		var z := _rng.randf_range(-TerrainGen.HALF + 75, TerrainGen.HALF - 75)
		var h := tg.height_at(x, z)
		if h < TerrainGen.WATER + 1.0 or h > 30.0 or tg.slope_at(x, z) > 0.35 or tg.in_settlement(x, z, 15.0):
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
	var model := AssetLibrary.instance(d.model)
	if model:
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

func _set_anim(id: int, state: String) -> void:
	var n: Node3D = nodes.get(id)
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

func _physics_process(delta: float) -> void:
	if world == null:
		return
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
				_respawn(id)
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
	if a.hp <= 0.0:
		a.state = "dead"
		a.timer = RESPAWN
		world._bcast_node(self, "animal_dead", [best, a.p, a.yaw])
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
	if not n.has_meta("anim") or not (n.get_meta("anim") as AnimationPlayer).has_animation("death"):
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
	if m:
		m.rotation.z = 0.0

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
