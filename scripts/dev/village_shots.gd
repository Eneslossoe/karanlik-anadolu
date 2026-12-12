extends Node
## Dev tool (main.gd --village-shots DIR): builds a whole village with every
## workplace, villagers at work, a blueprint in progress, then saves
## screenshots of the village, its buildings, the village window, the market,
## the build menu and winter. For visual QA of the v0.7 village life.

var main: Node
var world: World
var me: Player
var dir := ""

func run(m: Node, d: String) -> void:
	main = m
	dir = d
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.player_name = "Arin"
	Settings.force_touch_ui = Game.user_args().has("--touch")
	main._start_host("vshots_tmp", 4243)
	world = main.world
	await _wait(1.5)
	me = Game.local_player
	me.invulnerable = true
	world.village.flags["house"] = true
	world.village.flags["wall"] = true
	var c := _flat_spot()
	var plan := [["house", Vector3(-6, 0, -8), 0.0], ["house", Vector3(1, 0, -9), 0.0], ["storage", Vector3(0, 0, 0), 0.0],
		["campfire", Vector3(3, 0, 3), 0.0], ["woodshed", Vector3(-12, 0, 2), PI / 2], ["quarry", Vector3(-12, 0, 9), PI / 2],
		["workshop", Vector3(8, 0, -9), 0.0], ["kitchen", Vector3(13, 0, -2), -PI / 2], ["well", Vector3(5, 0, 6), 0.0],
		["tannery", Vector3(13, 0, 6), -PI / 2], ["smithy", Vector3(-6, 0, 14), PI], ["hunter_lodge", Vector3(2, 0, 15), PI],
		["pen", Vector3(-20, 0, -6), 0.0], ["field", Vector3(-20, 0, 6), 0.0], ["granary", Vector3(9, 0, 15), PI],
		["forager_hut", Vector3(-14, 0, -11), 0.0]]
	var sids := {}
	for b in plan:
		var p: Vector3 = c + (b[1] as Vector3)
		p.y = world.tg.height_at(p.x, p.z)
		sids[b[0]] = _build(b[0], p, b[2], b[0] != "forager_hut")
	var bp: int = sids["forager_hut"]
	world.structures[bp].state.build = 2
	world.set_structure_state(bp, world.structures[bp].state)
	world.set_structure_state(sids["field"], {"crop": "wheat", "g": 0.8, "wet": true})
	for id in ["muwa", "tawa", "ziti", "pala"]:
		world.village.villagers[id] = true
	world.village.rep = 45
	for i in 2:
		var nid := Dynasty.newcomer(world, RandomNumberGenerator.new())
		if nid != "":
			world.village.villagers[nid] = true
	world.village.mood = 72
	Dynasty.auto_assign(world.village, world.structures)
	world.set_village(world.village)
	var store: Inventory = world.inventories[world._village_storage()]
	for k in {"wood": 40, "stone": 30, "flatbread": 12, "cooked_meat": 8, "plank": 9, "rope": 6, "silver": 64, "stone_axe": 1}:
		store.add(k, {"wood": 40, "stone": 30, "flatbread": 12, "cooked_meat": 8, "plank": 9, "rope": 6, "silver": 64, "stone_axe": 1}[k])
	var inv := world.my_inventory()
	for k in ["hammer", "bronze_sword", "hide", "wool", "grain", "silver"]:
		inv.add(k, 1 if k in ["hammer", "bronze_sword"] else 12)
	world.inventory_changed.emit(world.inv_key(1))
	world.time_of_day = 10.0
	world.chunks.force_load_around(c)
	await _wait(3.0)
	var cam := Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	world.hud.visible = false
	cam.make_current()
	_look(cam, c + Vector3(26, 22, 30), c)
	await _shot("v_overview")
	for e in [["woodshed", Vector3(7, 2.2, 5)], ["kitchen", Vector3(-7, 2.2, 6)], ["smithy", Vector3(4, 2.0, -7)],
			["pen", Vector3(0, 4.5, 9)], ["workshop", Vector3(3, 2.0, 7)], ["forager_hut", Vector3(4, 2.4, 7)]]:
		var s: Dictionary = world.structures[sids[e[0]]]
		var off: Vector3 = Basis(Vector3.UP, s.r) * (e[1] as Vector3)
		_look(cam, s.p + off, s.p + Vector3(0, 1.2, 0))
		await _shot("v_" + e[0])
	# Villagers at work in front of their workplaces.
	for id in world.village.villagers:
		var wsid := int(world.village.get("work", {}).get(id, -1))
		if world.structures.has(wsid) and world.npcs.npcs.has(id):
			var ws: Dictionary = world.structures[wsid]
			var n: Dictionary = world.npcs.npcs[id]
			n.p = ws.p + Basis(Vector3.UP, ws.r) * Vector3(0.6, 0, 3.0)
			n.p.y = world.tg.height_at(n.p.x, n.p.z)
			n.state = "work"
			n.timer = 60.0
			n.yaw = ws.r + PI
	await _wait(1.5)
	var wsd: Dictionary = world.structures[sids["woodshed"]]
	_look(cam, wsd.p + Basis(Vector3.UP, wsd.r) * Vector3(4, 2.4, 8), wsd.p + Basis(Vector3.UP, wsd.r) * Vector3(0, 1.0, 2.5))
	await _shot("v_workers")
	# Third-person with the HUD next to the village.
	world.hud.visible = true
	me.teleport(c + Vector3(-2, 0.3, 8), PI)
	me._set_view(true)
	me.cam.make_current()
	await _wait(1.0)
	await _shot("v_hud")
	world.hud.open_village()
	await _wait(0.5)
	await _shot("v_window")
	world.hud.close_panels()
	world.hud.toggle_build()
	await _wait(0.5)
	await _shot("v_build")
	world.hud.close_panels()
	var kp: Variant = world.npcs.position_of("kubaba")
	if kp != null:
		me.teleport(kp + Vector3(1.5, 0.3, 0), 0.0)
		await _wait(0.5)
		world.hud.open_npc("kubaba")
		await _wait(0.5)
		await _shot("v_market")
		world.hud.close_panels()
	# Winter.
	world.set_season(3)
	world.hud.visible = false
	cam.make_current()
	_look(cam, c + Vector3(16, 9, 22), c + Vector3(0, 2, 0))
	await _wait(5.0)
	await _shot("v_winter")
	DirAccess.remove_absolute(SaveManager.slot_path("vshots_tmp"))
	get_tree().quit()

func _build(t: String, p: Vector3, r: float, done: bool) -> int:
	var sid: int = world.next_sid
	world.next_sid += 1
	p.y = Buildings.fit(world.tg, t, p, r).x
	var st := {}
	if t == "campfire":
		st = {"lit": true, "fuel": 999.0, "cook": 0.0}
	elif t == "field":
		st = {"crop": ""}
	if ItemDB.BUILDABLES[t].has("work"):
		st["build"] = int(ItemDB.BUILDABLES[t].work) if done else 0
	world.structures[sid] = {"t": t, "p": p, "r": r, "state": st}
	if t == "storage":
		world.inventories["s:%d" % sid] = Inventory.new(World.STORAGE_INV)
	elif t == "campfire":
		world.inventories["f:%d" % sid] = Inventory.new(World.FIRE_INV)
	world.add_structure(sid, world._structure_wire(sid))
	return sid

func _flat_spot() -> Vector3:
	var best := Vector3.ZERO
	var best_s := INF
	for gx in range(-10, 11):
		for gz in range(-10, 11):
			var x := TerrainGen.SETTLEMENT.x + gx * 6.0
			var z := TerrainGen.SETTLEMENT.y + 45.0 + gz * 6.0
			if world.tg.in_settlement(x, z, 10.0) or world.tg.river_dist(x, z) < 30.0:
				continue
			var s := 0.0
			for o in [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14), Vector2.ZERO]:
				s += world.tg.slope_at(x + o.x, z + o.y)
			if s < best_s:
				best_s = s
				best = Vector3(x, world.tg.height_at(x, z), z)
	for rid in world.resources.size():
		var rp: Vector3 = world.resources[rid].p
		if Vector2(rp.x - best.x, rp.z - best.z).length() < 26.0:
			world.set_resource(rid, 0)
	return best

func _look(cam: Camera3D, from: Vector3, at: Vector3) -> void:
	var g := world.tg.height_at(from.x, from.z) + 0.8
	from.y = maxf(from.y, g)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
	print("[SHOT] ", n)
