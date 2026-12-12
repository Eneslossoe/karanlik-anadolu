class_name Npcs
extends Node3D
## People of the nomad camp (Quests.PEOPLE). The host moves them and sends
## compact snapshots; clients interpolate. Recruited people live in the
## players' village: by day they work around it, at night they sleep indoors.

const SYNC_RATE := 0.25
const STATES := ["idle", "walk", "work", "sit", "sleep"]

var world: World
var ids: Array = []          ## index -> person id
var npcs := {}               ## id -> {p, yaw, state, goal, timer, net_p, net_yaw}
var nodes := {}              ## id -> Interactable
var models := {}             ## id -> CharacterModel
var marks := {}              ## id -> Label3D ("!" when they have something for you)
var _sync_t := 0.0
var _vis_t := 0.0
var _rng := RandomNumberGenerator.new()

func setup(w: World) -> void:
	world = w
	name = "Npcs"
	_rng.seed = w.tg.seed + 404

func camp_center() -> Vector3:
	var c := TerrainGen.NOMAD
	return Vector3(c.x, world.tg.height_at(c.x, c.y), c.y)

func home_spot(id: String) -> Vector3:
	if not Quests.PEOPLE.has(id):
		var at: Array = Dynasty.person(id).get("at", [0.0, 0.0])
		return Vector3(float(at[0]), world.tg.height_at(float(at[0]), float(at[1])), float(at[1]))
	var a: Vector2 = Quests.PEOPLE[id].at
	var p := Vector2(TerrainGen.NOMAD.x + a.x, TerrainGen.NOMAD.y + a.y)
	return Vector3(p.x, world.tg.height_at(p.x, p.y), p.y)

func spawn_all() -> void:
	for id in Quests.PEOPLE:
		_add_person(id)
	sync_people()

## Newcomers (village.people) that are not in the world yet.
func sync_people() -> void:
	for id in world.village.get("people", {}):
		if not npcs.has(id):
			_add_person(id)

func _add_person(id: String) -> void:
	ids.append(id)
	var p := home_spot(id)
	npcs[id] = {"p": p, "yaw": _rng.randf() * TAU, "state": "idle", "goal": p, "timer": _rng.randf_range(1, 5),
		"net_p": p, "net_yaw": 0.0}
	_make_node(id)

func _make_node(id: String) -> void:
	var d: Dictionary = Dynasty.person(id)
	var body := Interactable.new()
	body.kind = "npc"
	body.ref = ids.find(id)
	body.collision_layer = 1
	body.collision_mask = 0
	var cm := CharacterModel.new()
	cm.outfit = d.outfit
	cm.look = d.look
	cm.hair_seed = id
	body.add_child(cm)
	models[id] = cm
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	var plate := Label3D.new()
	plate.text = tr(d.name)
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.position.y = 2.15
	plate.font_size = 40
	plate.pixel_size = 0.004
	plate.outline_size = 10
	plate.modulate = Color(1.0, 0.88, 0.62)
	plate.visibility_range_end = 25.0
	body.add_child(plate)
	var mark := Label3D.new()
	mark.text = "!"
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position.y = 2.55
	mark.font_size = 110
	mark.pixel_size = 0.004
	mark.outline_size = 16
	mark.modulate = Color(1.0, 0.78, 0.25)
	mark.no_depth_test = true
	mark.visibility_range_end = 70.0
	mark.visible = false
	body.add_child(mark)
	marks[id] = mark
	add_child(body)
	body.global_position = npcs[id].p
	nodes[id] = body

func person(idx: int) -> String:
	return ids[idx] if idx >= 0 and idx < ids.size() else ""

func position_of(id: String) -> Variant:
	var n: Node3D = nodes.get(id)
	return n.global_position if n and n.visible else null

func in_village(id: String) -> bool:
	return world.village.get("villagers", {}).has(id)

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
	_vis_t -= delta
	if _vis_t <= 0.0:
		_vis_t = 1.0
		_update_marks()

func _area(id: String) -> Array:
	## [centre, radius] of where this person spends the day.
	if in_village(id):
		var sid := int(world.village.get("work", {}).get(id, -1))
		var day: bool = world.time_of_day >= Dynasty.WORK_START and world.time_of_day < Dynasty.WORK_END
		if day and world.structures.has(sid):
			var s: Dictionary = world.structures[sid]
			return [s.p + Basis(Vector3.UP, s.r) * Vector3(0, 0, 3.2), 2.5]
		var c: Variant = world.village_center()
		if c != null:
			return [c, 13.0]
	return [home_spot(id), 3.5 if Dynasty.person(id).get("role", "") != "worker" else 6.0]

func _house_door(id: String) -> Variant:
	var hs := []
	for sid in world.structures:
		if world.structures[sid].t == "house" and Quests.complete(world.structures[sid]):
			hs.append(sid)
	hs.sort()
	var i: int = world.village.get("villagers", {}).keys().find(id) / 2
	if i < 0 or i >= hs.size():
		return null
	var s: Dictionary = world.structures[hs[i]]
	return s.p + Basis(Vector3.UP, s.r) * Vector3(-1.0, 0, 3.0)

func _simulate(delta: float) -> void:
	var night: bool = world.time_of_day < 6.0 or world.time_of_day > 21.0
	for id in ids:
		var n: Dictionary = npcs[id]
		n.timer -= delta
		var speed := 0.0
		var area := _area(id)
		var villager := in_village(id)
		if villager and night:
			var door: Variant = _house_door(id)
			if door != null:
				if n.p.distance_to(door) < 1.2:
					n.state = "sleep"
				else:
					n.state = "walk"
					n.goal = door
		elif n.state == "sleep":
			n.state = "idle"
			n.timer = 1.0
		match n.state:
			"idle", "work", "sit":
				_face_player(n, delta)
				if n.timer <= 0.0:
					var c: Vector3 = area[0]
					var r: float = area[1]
					n.goal = c + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
					n.state = "walk"
					n.timer = 20.0
			"walk":
				speed = 1.5
				if Vector2(n.p.x - n.goal.x, n.p.z - n.goal.z).length() < 0.6 or n.timer <= 0.0:
					var roll := _rng.randf()
					if villager and not night and roll < 0.6:
						n.state = "work"
						n.timer = _rng.randf_range(8, 16)
						var sid := int(world.village.get("work", {}).get(id, -1))
						if world.structures.has(sid):
							var to: Vector3 = world.structures[sid].p - n.p
							n.yaw = atan2(to.x, to.z)
					elif not villager and roll < 0.25:
						n.state = "sit"
						n.timer = _rng.randf_range(10, 20)
					else:
						n.state = "idle"
						n.timer = _rng.randf_range(4, 10)
		if speed > 0.0:
			var to: Vector3 = n.goal - n.p
			to.y = 0
			if to.length() > 0.05:
				n.yaw = lerp_angle(n.yaw, atan2(to.x, to.z), minf(1.0, delta * 5.0))
				var np: Vector3 = n.p + Vector3(sin(n.yaw), 0, cos(n.yaw)) * minf(speed * delta, to.length())
				var h := world.tg.height_at(np.x, np.z)
				if h > TerrainGen.WATER + 0.2:
					np.y = h
					n.p = np
				else:
					n.goal = area[0]
		_apply(id)

## Turn towards a player standing close (feels like they notice you).
func _face_player(n: Dictionary, delta: float) -> void:
	for pid in world.pinfo:
		var pn := world.player_node(pid)
		if pn and pn.global_position.distance_to(n.p) < 3.5:
			var to: Vector3 = pn.global_position - n.p
			n.yaw = lerp_angle(n.yaw, atan2(to.x, to.z), minf(1.0, delta * 4.0))
			return

func _apply(id: String) -> void:
	var n: Dictionary = npcs[id]
	var body: Node3D = nodes[id]
	body.global_position = n.p
	body.rotation.y = n.yaw + PI
	body.visible = n.state != "sleep"
	(body as CollisionObject3D).collision_layer = 0 if n.state == "sleep" else 1
	var cm: CharacterModel = models[id]
	var spd := 1.5 if n.state == "walk" else 0.0
	match n.state:
		"work":
			var wk: Array = WORK_ANIM.get(_workplace_type(id), ["work", ""])
			cm._play(wk[0])
			cm.hold(wk[1])
		"sit":
			cm._play("sit")
		_:
			cm.animate(get_physics_process_delta_time(), spd, true, 0.0)
	if n.state != "work":
		cm.hold("")

## Job-specific work pose and tool for villagers at their workplace.
const WORK_ANIM := {"woodshed": ["chop", "stone_axe"], "quarry": ["chop", "stone_pick"],
	"workshop": ["chop", "hammer"], "smithy": ["chop", "hammer"], "hunter_lodge": ["work", "knife"],
	"tannery": ["work", "knife"], "forager_hut": ["work", ""], "kitchen": ["work", ""],
	"granary": ["work", ""], "pen": ["work", ""]}

func _workplace_type(id: String) -> String:
	if not in_village(id):
		return ""
	var sid := int(world.village.get("work", {}).get(id, -1))
	if not world.structures.has(sid):
		return ""
	var s: Dictionary = world.structures[sid]
	if n_near(id, s.p, 7.0):
		return s.t
	return ""

func n_near(id: String, p: Vector3, r: float) -> bool:
	return Vector2(npcs[id].p.x - p.x, npcs[id].p.z - p.z).length() < r

func _broadcast() -> void:
	var data := PackedFloat32Array()
	for i in ids.size():
		var n: Dictionary = npcs[ids[i]]
		data.append_array([i, n.p.x, n.p.z, n.yaw, STATES.find(n.state)])
	for p in world.ready_peers:
		snapshot.rpc_id(p, data)

@rpc("authority", "unreliable_ordered", "call_remote", 2)
func snapshot(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 4 < data.size():
		var id := person(int(data[i]))
		if id != "":
			var n: Dictionary = npcs[id]
			n.net_p = Vector3(data[i + 1], world.tg.height_at(data[i + 1], data[i + 2]), data[i + 2])
			n.net_yaw = data[i + 3]
			n.state = STATES[clampi(int(data[i + 4]), 0, STATES.size() - 1)]
		i += 5

func _interpolate(delta: float) -> void:
	for id in ids:
		var n: Dictionary = npcs[id]
		if n.p.distance_to(n.net_p) > 12.0:
			n.p = n.net_p
		else:
			n.p = n.p.lerp(n.net_p, clampf(delta * 6.0, 0, 1))
		n.yaw = lerp_angle(n.yaw, n.net_yaw, clampf(delta * 6.0, 0, 1))
		_apply(id)

## "!" over people who have a quest ready for you, a new quest, or a recruit offer.
func _update_marks() -> void:
	var inv: Inventory = world.my_inventory()
	for id in ids:
		marks[id].visible = has_news(id, inv)

func has_news(id: String, inv: Inventory) -> bool:
	var v: Dictionary = world.village
	var d: Dictionary = Dynasty.person(id)
	match d.get("role", ""):
		"wanderer":
			return not in_village(id) and Quests.free_beds(v, world.structures) > 0
		"elder":
			return not Quests.main_quest(v).is_empty()
		"hunter", "potter", "farmer":
			if in_village(id):
				return false
			if (v.get("flags", {}).get("raids", false) or d.role == "farmer") and int(v.get("rep", 0)) >= int(d.recruit_rep) \
					and Quests.free_beds(v, world.structures) > 0:
				return true
			return Quests.SIDE.has(id) and Quests.ready(Quests.SIDE[id], v, inv, world.structures)
	return false
