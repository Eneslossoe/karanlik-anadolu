extends Node
## Entry point: input map, main menu, starting/joining worlds, and headless
## test modes (see tests/README.md):
##   --smoke                 solo host: gather, craft, build, eat, save, reload
##   --mp-host N             host, waits for N clients, verifies sync
##   --mp-client             joins 127.0.0.1, gathers/crafts/builds, verifies

var menu: MainMenu
var world: World
var _test := ""
var _log := []

func _ready() -> void:
	Settings.apply_keys()
	Net.joined.connect(_on_joined)
	Net.failed.connect(func(r): _set_status(r))
	Net.server_lost.connect(func():
		if _test != "":
			_check("server_still_connected", false)
			_finish(_test.to_upper().replace("-", "_"))
			return
		return_to_menu()
		_set_status("Sunucu bağlantısı koptu."))
	Net.failed.connect(func(r):
		if _test == "mp-client":
			_check("join_failed", false, r)
			_finish("MP_CLIENT"))
	var a := Game.user_args()
	if a.has("--smoke"):
		_test = "smoke"
		_run_smoke()
	elif a.has("--mp-host"):
		_test = "mp-host"
		_run_mp_host(int(Game.arg_value("--mp-host", "3")))
	elif a.has("--shots"):
		_test = "shots"
		_run_shots(Game.arg_value("--shots", "user://shots"))
	elif a.has("--menu-shots"):
		_test = "menu-shots"
		_run_menu_shots(Game.arg_value("--menu-shots", "user://shots"))
	elif a.has("--mp-client"):
		_test = "mp-client"
		_run_mp_client()
	elif a.has("--fx-shots"):
		_test = "fx-shots"
		_run_fx_shots(Game.arg_value("--fx-shots", "user://shots"))
	elif a.has("--ui-shots"):
		_test = "ui-shots"
		_run_ui_shots(Game.arg_value("--ui-shots", "user://shots"))
	elif a.has("--village-shots"):
		_test = "village-shots"
		var vs: Node = load("res://scripts/dev/village_shots.gd").new()
		add_child(vs)
		vs.run(self, Game.arg_value("--village-shots", "user://shots"))
	elif a.has("--reel"):
		_test = "reel"
		var rd: Node = load("res://scripts/dev/reel.gd").new()
		add_child(rd)
		rd.run(self)
	elif a.has("--icons"):
		var r := preload("res://scripts/ui/icon_renderer.gd").new()
		add_child(r)
		await r.render_all(Game.arg_value("--icons", "res://assets/ui/items"))
		get_tree().quit()
	else:
		_build_menu()
		if a.has("--host"):
			_start_host(Game.arg_value("--slot", "dunya1"), -1, true)
		elif a.has("--join"):
			_join(Game.arg_value("--join", "127.0.0.1"))

# ------------------------------------------------------------------ menu

func _build_menu() -> void:
	menu = MainMenu.new()
	add_child(menu)
	Sfx.music_menu()
	menu.new_game.connect(func(slot): _start_host(slot))
	menu.continue_game.connect(func(slot): _start_host(slot))
	menu.host_game.connect(func(slot): _start_host(slot, -1, true))
	menu.join_game.connect(_join)

func _set_status(t: String) -> void:
	if menu:
		menu.set_status(tr(t))
	print("[Main] ", t)

func _pname() -> String:
	return Settings.player_name if Settings.player_name != "" else tr("Gezgin")

## `address` is a room code (ABC-DEFG) or an IP.
func _join(address: String) -> void:
	address = address.strip_edges()
	var err := OK
	if address.count(".") == 3:
		err = Net.join(address, _pname(), Settings.background, Settings.look)
	else:
		err = Net.join_code(address, _pname(), Settings.background, Settings.look)
	if err == ERR_INVALID_DATA:
		_set_status("Geçersiz oda kodu.")
	elif err != OK:
		_set_status(tr("Bağlantı hatası: %d") % err)
	else:
		_set_status("Bağlanılıyor...")

# ------------------------------------------------------------------ session

func _start_host(slot: String, test_seed := -1, open := false) -> bool:
	if slot == "":
		slot = "dunya1"
	var err := Net.host(_pname(), Settings.background, Settings.look, open)
	if err != OK:
		_set_status(tr("Sunucu açılamadı (port %d): %d") % [Net.PORT, err])
		return false
	Net.world_name = slot
	Settings.last_slot = slot
	Settings.save_settings()
	var save := SaveManager.load_world(slot)
	var seed := test_seed if test_seed >= 0 else (randi() % 100000 if save.is_empty() else 0)
	_enter_world({"host": true, "slot": slot, "seed": seed, "save": save})
	return true

func _on_joined(welcome: Dictionary) -> void:
	_enter_world({"host": false, "welcome": welcome})

func _enter_world(cfg: Dictionary) -> void:
	Net.stop_scan()
	var loading: CanvasLayer = null
	if _test == "":
		# Building the world blocks for a few seconds: show a loading screen first.
		loading = _loading_screen()
		add_child(loading)
		await get_tree().process_frame
		await get_tree().process_frame
	if menu:
		menu.queue_free()
		menu = null
	Sfx.music_game()
	world = World.new()
	world.setup(cfg)
	add_child(world)
	if loading:
		await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
		var tw := loading.create_tween()
		tw.tween_property(loading.get_child(0), "modulate:a", 0.0, 0.5)
		tw.tween_callback(loading.queue_free)

const TIPS := [
	"Geceleri kurtlar avlanır. Yanan bir kamp ateşinin yanında güvendesin.",
	"Taş balta ağaçlardan iki kat odun almanı sağlar.",
	"Eğilerek (C) hayvanlara daha çok yaklaşabilirsin.",
	"Çiğ et mideni bozar: kamp ateşinin başında pişir.",
	"Barınak kurup etkileşime geçerek doğma noktanı belirle.",
	"Su tulumunu nehirde ya da kuyuda doldurabilirsin.",
	"Envanterde eşyaları sürükleyip kısayol çubuğuna bırakabilirsin.",
	"Batıdaki göçer obasında insanlar seni bekliyor: görevleri köyünü büyütür.",
	"Haydutlar geceleri ortak depoya saldırır. Çit ve duvarla köyünü koru.",
	"Kamp ateşine odun ve çiğ et koy: et kendiliğinden pişer.",
	"Aynı Wi-Fi'daki arkadaşların oda koduyla oyununa katılabilir.",
]

func _loading_screen() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 50
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	if ResourceLoader.exists(MainMenu.BG):
		var img := TextureRect.new()
		img.texture = load(MainMenu.BG)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		img.modulate = Color(0.45, 0.42, 0.38)
		root.add_child(img)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.offset_bottom = -70
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	var t := UiTheme.title("KARANLIK ANADOLU", 54)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var l := Label.new()
	l.text = "Dünya hazırlanıyor..."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var tip := UiTheme.dim(tr("İpucu: ") + tr(TIPS[randi() % TIPS.size()]))
	tip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.custom_minimum_size.x = 900
	v.add_child(tip)
	return layer

func return_to_menu() -> void:
	if world and is_instance_valid(world):
		if Game.is_server() and Net.is_online():
			world.save_now()
		world.queue_free()
		world = null
	Net.leave()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.ui_blocking = false
	if _test == "":
		_build_menu()

# ------------------------------------------------------------------ tests

func _check(name: String, ok: bool, detail := "") -> bool:
	var line := "%s %s %s" % ["PASS" if ok else "FAIL", name, detail]
	_log.append(line)
	print("[TEST] ", line)
	return ok

func _finish(tag: String) -> void:
	var failed := _log.filter(func(l): return l.begins_with("FAIL")).size()
	print("[TEST] %s_RESULT %s (%d checks, %d failed)" % [tag, "PASS" if failed == 0 else "FAIL", _log.size(), failed])
	get_tree().quit(0 if failed == 0 else 1)

## Farming: build a field, sow, water, grow, harvest, bake bread; a farmer
## villager tends a field; nothing grows in winter.
## v0.7 village life: workplaces, villagers at work, converters, mood, tax,
## newcomers, tool wear, stations, winter.
func _dynasty_checks(me: Player, inv: Inventory, near: Vector3) -> void:
	var world: World = me.get_parent().get_parent() as World
	if world == null:
		world = Game.world
	var c := near + Vector3(-14, 0, 6)
	c.y = world.tg.height_at(c.x, c.z)
	me.global_position = c + Vector3(0, 0.5, 4.5)
	await _wait(0.3)
	# Woodshed: blueprint, then built stage by stage.
	world._to_server("request_build", ["woodshed", c, 0.0])
	await _wait(0.3)
	var ws := _first_of("woodshed")
	_check("workplace_blueprint", ws >= 0, world.build_blocker("woodshed", c, 0.0))
	if ws < 0:
		return
	for k in ItemDB.BUILDABLES.woodshed.cost:
		inv.add(k, int(ItemDB.BUILDABLES.woodshed.cost[k]))
	for i in int(ItemDB.BUILDABLES.woodshed.work):
		world._to_server("request_structure", [ws])
		await _wait(0.05)
	_check("workplace_built", Quests.complete(world.structures[ws]), str(world.structures[ws].state))
	# A storage next to it and a villager who goes to work there.
	var sp := c + Vector3(0, 0, -7)
	sp.y = world.tg.height_at(sp.x, sp.z)
	var stsid: int = world.next_sid
	world.next_sid += 1
	world.structures[stsid] = {"t": "storage", "p": sp, "r": 0.0, "state": {}}
	world.inventories["s:%d" % stsid] = Inventory.new(World.STORAGE_INV)
	world.add_structure(stsid, world._structure_wire(stsid))
	var store_key := world._village_storage()
	_check("village_storage", store_key != "", str(world.village_center()))
	if store_key == "":
		return
	var store: Inventory = world.inventories[store_key]
	world.village.villagers["muwa"] = true
	Dynasty.auto_assign(world.village, world.structures)
	_check("villager_assigned", int(world.village.work.get("muwa", -1)) == ws, str(world.village.get("work")))
	world.village.mood = 60
	world.village.hungry = false
	var wood0 := store.count("wood")
	Dynasty.work_hour(world, store, 10)
	_check("villager_works", store.count("wood") > wood0, str(store.count("wood")))
	# Workshop turns wood into planks (converter).
	var wp := c + Vector3(9, 0, 0)
	wp.y = world.tg.height_at(wp.x, wp.z)
	var wsid: int = world.next_sid
	world.next_sid += 1
	world.structures[wsid] = {"t": "workshop", "p": wp, "r": 0.0, "state": {}}
	world.add_structure(wsid, world._structure_wire(wsid))
	world.village.villagers["tawa"] = true
	world._to_server("request_assign", ["tawa", wsid])
	await _wait(0.1)
	store.add("wood", 6)
	Dynasty.work_hour(world, store, 11)
	_check("converter_planks", store.count("plank") >= 2, str(store.to_array()))
	# Station crafting at the workshop.
	me.global_position = wp + Vector3(0, 0.5, 3.0)
	await _wait(0.2)
	inv.add("wood", 3)
	var pl0 := inv.count("plank")
	world._to_server("request_craft", ["plank"])
	await _wait(0.2)
	_check("station_craft", inv.count("plank") == pl0 + 2)
	# Evening meal and mood, then the season's tax.
	store.add("flatbread", 4)
	store.add("berries", 4)
	store.add("cooked_meat", 4)
	Dynasty.evening(world, store)
	_check("villagers_fed", not world.village.hungry and Dynasty.mood(world.village) > 60, str(world.village.mood))
	var s0 := store.count("silver")
	Dynasty.season_tax(world, store)
	_check("season_tax", store.count("silver") > s0)
	# A newcomer arrives (a free bed: one house, two villagers -> add a second house).
	world.village.villagers.erase("tawa")
	var nid := Dynasty.newcomer(world, RandomNumberGenerator.new())
	world.npcs.sync_people()
	_check("newcomer_arrives", nid != "" and world.npcs.npcs.has(nid), str(world.village.get("people")))
	if nid != "":
		me.global_position = world.npcs.position_of(nid) + Vector3(1.5, 0.5, 0)
		await _wait(0.3)
		world._to_server("request_quest", [nid, "recruit"])
		await _wait(0.2)
		_check("newcomer_recruited", world.village.villagers.has(nid))
	# Tools wear out.
	inv.add("stone_axe", 1)
	var tid: int = _nearest_resource(me.global_position, "common")
	if tid >= 0:
		me.global_position = world.resources[tid].p + Vector3(1.5, 0.5, 0)
		await _wait(0.2)
		world._to_server("request_gather", [tid])
		await _wait(0.2)
		var worn := false
		for sl in inv.slots:
			if sl.get("id", "") == "stone_axe" and int(sl.get("d", 999)) < int(ItemDB.ITEMS.stone_axe.dur):
				worn = true
		_check("tool_wears", worn)
	# Winter visuals and cold.
	Seasons.apply(world, 3)
	await _wait(0.3)
	var sn: Seasons = world.get_node_or_null("Seasons")
	_check("winter_snow", sn != null and sn.season == 3)
	Seasons.apply(world, 0)

func _farm_checks(me: Player, inv: Inventory, near: Vector3) -> void:
	var fp := Vector3.ZERO
	for i in 40:
		var q := near + Vector3(-10.0 - (i % 8) * 5.0, 0, -6.0 + (i / 8) * 6.0)
		q.y = world.tg.height_at(q.x, q.z)
		if world.build_blocker("field", q, 0.0) == "":
			fp = q
			break
	if fp == Vector3.ZERO:
		_check("field_built", false, "no spot")
		return
	me.global_position = fp + Vector3(0, 0.5, 3.2)
	inv.add("wood", 4)
	inv.add("fiber", 2)
	await _wait(0.3)
	world._to_server("request_build", ["field", fp, 0.0])
	await _wait(0.3)
	var fid := -1
	for sid in world.structures:
		if world.structures[sid].t == "field":
			fid = sid
	_check("field_built", fid >= 0)
	if fid < 0:
		return
	world.village.day = 1
	inv.add("grain_seed", 3)
	var seeds0 := inv.count("grain_seed")
	world._to_server("request_structure", [fid])
	await _wait(0.2)
	var st: Dictionary = world.structures[fid].state
	_check("field_sown", st.get("crop", "") == "wheat" and inv.count("grain_seed") == seeds0 - 3, str(st))
	inv.add("water_skin", 1)
	world._to_server("request_structure", [fid])
	await _wait(0.2)
	st = world.structures[fid].state
	_check("field_watered", st.get("wet", false) and inv.count("empty_skin") >= 1, str(st))
	for h in 22:
		Farming.grow(world.structures, 1, 8 + h)
	st = world.structures[fid].state
	_check("field_grows", float(st.g) > 0.9 and Farming.stage(st) >= 3, str(st))
	for h in 10:
		Farming.grow(world.structures, 1, 8)
	world.set_structure_state(fid, world.structures[fid].state)
	var node: Node = world.structure_nodes[fid]
	var crop: MultiMeshInstance3D = node.find_child("Crop", true, false)
	_check("field_ripe_visual", Farming.stage(world.structures[fid].state) == 4 and crop.multimesh != null \
		and crop.multimesh.instance_count > 0)
	var grain := inv.count("grain")
	world._to_server("request_structure", [fid])
	await _wait(0.2)
	_check("field_harvest", inv.count("grain") >= grain + 6 and inv.count("grain_seed") >= 4
		and world.structures[fid].state.get("crop", "") == "", "grain=%d seed=%d" % [inv.count("grain"), inv.count("grain_seed")])
	var bread := inv.count("flatbread")
	me.global_position = world.structures[_first_of("campfire")].p + Vector3(0, 0.5, 1.6)
	inv.add("wood", 1)
	await _wait(0.2)
	world._to_server("request_craft", ["flatbread"])
	await _wait(0.2)
	_check("bake_bread", inv.count("flatbread") == bread + 2, str(inv.count("flatbread")))
	# Winter: no growth; the farmer villager sows from the village store.
	world.structures[fid].state = {"crop": "wheat", "g": 0.2, "wet": false}
	Farming.grow(world.structures, 1 + Farming.SEASON_DAYS * 3, 10)
	_check("winter_no_growth", is_equal_approx(float(world.structures[fid].state.g), 0.2))
	world.structures[fid].state = {"crop": ""}
	var store := Inventory.new(8)
	store.add("grain_seed", 5)
	world._farm_work(store)
	_check("farmer_sows", world.structures[fid].state.get("crop", "") == "wheat" and store.count("grain_seed") == 2)

func _first_of(t: String) -> int:
	for sid in world.structures:
		if world.structures[sid].t == t:
			return sid
	return -1

## Melee: parry + riposte, block, dodge, an undefended blow, light combo, heavy.
func _combat_checks(me: Player) -> void:
	var gid := -1
	for id in world.animals.animals:
		if world.animals.animals[id].t == "goblin" and world.animals.animals[id].state != "dead":
			gid = id
			break
	if gid < 0:
		_check("combat_foe", false, "no goblin")
		return
	var g: Dictionary = world.animals.animals[gid]
	var cb: PlayerCombat = me.combat
	var gt: Dictionary = Animals.TYPES.goblin
	var gf: Dictionary = Animals.FIGHT.goblin
	# Parry: block just before the blow lands.
	_place_foe(me, g)
	world.animals._begin_attack(gid, g, gt, gf)
	var w: float = g.atk_t
	await _wait(maxf(w - 0.12, 0.0))
	cb.block_pressed()
	await _wait(0.3)
	_check("combat_parry", g.get("parried_by", -1) == Game.my_id() and g.stag_t > 0.3 and me.stats.health > 99.9,
		"parried_by=%s stag=%.2f hp=%.1f" % [g.get("parried_by", -1), g.get("stag_t", 0.0), me.stats.health])
	cb.block_released()
	var hp0: float = g.hp
	cb.attack_pressed()
	cb.attack_released()
	await _wait(0.4)
	_check("combat_riposte", cb.last_result == "crit" and g.hp < hp0, "%s %.0f->%.0f" % [cb.last_result, hp0, g.hp])
	await _wait(0.6)
	# Block: held guard takes a sliver of the damage and costs stamina.
	_place_foe(me, g)
	cb.block_pressed()
	await _wait(0.6)
	world.animals._begin_attack(gid, g, gt, gf)
	await _wait(g.atk_t + 0.15)
	_check("combat_block", me.stats.health < 100.0 and me.stats.health > 97.0 and me.stats.stamina < 100.0,
		"hp=%.1f st=%.1f" % [me.stats.health, me.stats.stamina])
	cb.block_released()
	await _wait(0.5)
	# Dodge: rolling through the blow (invulnerability frames).
	_place_foe(me, g)
	world.animals._begin_attack(gid, g, gt, gf)
	await _wait(maxf(g.atk_t - 0.15, 0.0))
	cb.dodge()
	await _wait(0.4)
	_check("combat_dodge", me.stats.health > 99.9, "hp=%.1f" % me.stats.health)
	await _wait(0.5)
	# No defence: the full blow and a flinch.
	_place_foe(me, g)
	world.animals._begin_attack(gid, g, gt, gf)
	await _wait(g.atk_t + 0.15)
	_check("combat_hit_taken", me.stats.health < 95.0 and cb.state == "stagger", "hp=%.1f %s" % [me.stats.health, cb.state])
	await _wait(0.6)
	# Light combo: three strikes chained in rhythm.
	_place_foe(me, g)
	var n0 := cb.strikes
	g.no_guard = true   # no random blocks in the test
	for i in 3:
		cb.attack_pressed()
		cb.attack_released()
		await _wait(0.42)
	await _wait(0.4)
	_check("combat_combo", cb.strikes - n0 == 3 and cb.last_hit_id == gid, "strikes=%d hit=%d" % [cb.strikes - n0, cb.last_hit_id])
	# Heavy: hold the attack.
	_place_foe(me, g)
	n0 = cb.strikes
	cb.attack_pressed()
	await _wait(0.9)
	cb.attack_released()
	await _wait(0.3)
	_check("combat_heavy", cb.strikes - n0 == 1 and cb.last_kind == "heavy", "%d %s" % [cb.strikes - n0, cb.last_kind])
	await _wait(0.7)
	g.state = "idle"
	g.atk = ""
	g.erase("no_guard")
	g.hp = gt.hp
	me.stats.health = 100.0

## Puts goblin `g` 1.3 m in front of the player, ready to fight, not swinging on its own.
func _place_foe(me: Player, g: Dictionary) -> void:
	# Anything else hostile nearby is sent off: one duel at a time.
	for id in world.animals.animals:
		var o: Dictionary = world.animals.animals[id]
		if o != g and o.state != "dead" and Animals._flat_dist(o.p, me.global_position) < 40.0:
			o.state = "idle"
			o.timer = 60.0
			o.atk = ""
			o.p = o.home if Animals._flat_dist(o.home, me.global_position) > 40.0 else o.p + Vector3(60, 0, 0)
	me.set_yaw(0.0)
	me.stats.health = 100.0
	me.stats.stamina = 100.0
	g.p = me.global_position + Vector3(0, 0, -1.3)
	g.yaw = 0.0
	g.state = "charge"
	g.target = Game.my_id()
	g.timer = 30.0
	g.cd = 99.0
	g.atk = ""
	g.stag_t = 0.0
	g.hp = 400.0

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _nearest_resource(p: Vector3, type_prefix: String) -> int:
	var best := -1
	var bd := INF
	for i in world.resources.size():
		var r: Dictionary = world.resources[i]
		if r.t.begins_with(type_prefix) and world.resource_alive(i):
			var d: float = r.p.distance_to(p)
			if d < bd:
				bd = d
				best = i
	return best

## Teleports the local player next to a resource and hits it n times.
func _gather(type_prefix: String, n: int) -> void:
	var me: Player = Game.local_player
	for i in n:
		var id := _nearest_resource(me.global_position, type_prefix)
		if id < 0:
			return
		var p: Vector3 = world.resources[id].p
		me.global_position = p + Vector3(1.6, 0.3, 0)
		await _wait(0.25)
		world._to_server("request_gather", [id])
		await _wait(0.15)

func _run_smoke() -> void:
	Settings.player_name = "SmokeHost"
	SaveManager.save_world("smoke_test", {})
	DirAccess.remove_absolute(SaveManager.slot_path("smoke_test"))
	_start_host("smoke_test", 4242)
	await _wait(1.5)
	_check("world_built", world != null and world.tg.heights.size() == TerrainGen.N * TerrainGen.N)
	_check("resources_generated", world.resources.size() > 300, str(world.resources.size()))
	var me: Player = Game.local_player
	_check("player_spawned", me != null and me.is_local)
	await _wait(1.0)
	_check("player_on_ground", me.is_on_floor(), str(me.global_position))
	_check("chunks_streamed", world.chunks.is_loaded(world.chunks.chunk_of(me.global_position)))
	var inv := world.my_inventory()
	await _gather("common", 4)
	await _gather("rock", 4)
	await _gather("fiber", 4)
	_check("gather_wood", inv.count("wood") >= 8, str(inv.count("wood")))
	_check("gather_stone", inv.count("stone") >= 8, str(inv.count("stone")))
	_check("gather_fiber", inv.count("fiber") >= 6, str(inv.count("fiber")))
	await _gather("common", 4)
	await _gather("berry", 2)
	world._to_server("request_craft", ["stone_axe"])
	await _wait(0.2)
	_check("craft_axe", inv.count("stone_axe") == 1)
	var hunger_before: float = me.stats.hunger
	world._to_server("request_use", ["berries"])
	await _wait(0.2)
	_check("eat_berries", me.stats.hunger > hunger_before)
	# Build a campfire on flat ground near the settlement.
	var c := Vector3(TerrainGen.SETTLEMENT.x + 12, 0, TerrainGen.SETTLEMENT.y - 12)
	c.y = world.tg.height_at(c.x, c.z)
	me.global_position = c + Vector3(0, 0.5, 2.5)
	await _wait(0.3)
	var wood_before := inv.count("wood")
	world._to_server("request_build", ["campfire", c, 0.0])
	await _wait(0.3)
	_check("build_campfire", world.structures.size() == 1 and inv.count("wood") == wood_before - 5,
		"structures=%d" % world.structures.size())
	world._to_server("request_build", ["campfire", c, 0.0])
	await _wait(0.2)
	_check("build_overlap_rejected", world.structures.size() == 1)
	_check("fire_regen_zone", world.near_lit_fire(me.global_position))
	# Hunting: put a mouflon in front of the player, kill it, butcher, cook.
	var aid := -1
	for id in world.animals.animals:
		if world.animals.animals[id].t == "mouflon":
			aid = id
			break
	_check("animals_spawned", aid >= 0 and world.animals.animals.size() > 10, str(world.animals.animals.size()))
	if aid >= 0:
		var fwd := Vector3(0, 0, -1)
		var a: Dictionary = world.animals.animals[aid]
		for i in 6:
			if a.state == "dead":
				break
			a.p = me.global_position + fwd * 1.4 + Vector3(0, -0.5, 0)
			a.state = "idle"
			a.timer = 5.0
			world._to_server("request_attack", [me.global_position + Vector3(0, 0.6, 0), fwd, "stone_axe", "heavy", 0, false])
			await _wait(0.15)
		_check("hunt_kill", a.state == "dead")
		world._to_server("request_butcher", [aid])
		await _wait(0.2)
		_check("butcher_meat", inv.count("raw_meat") >= 2 and inv.count("hide") >= 1,
			"meat=%d hide=%d" % [inv.count("raw_meat"), inv.count("hide")])
		world._to_server("request_craft", ["cooked_meat"])
		await _wait(0.2)
		_check("cook_meat_at_fire", inv.count("cooked_meat") == 1)
	# Storage transfer.
	me.global_position = world.settlement.storage_point.origin + Vector3(0, 0.5, 2)
	await _wait(0.2)
	var slot_i := -1
	for i in inv.size:
		if inv.slots[i].get("id", "") == "wood":
			slot_i = i
			break
	world._to_server("request_transfer", [world.inv_key(1), slot_i, "s:0"])
	await _wait(0.2)
	_check("storage_transfer", world.inventories["s:0"].count("wood") > 0)
	# Drag & drop inside the bag: move a stack to an empty slot.
	var from_i := -1
	for i in inv.size:
		if inv.slots[i].get("id", "") == "fiber":
			from_i = i
			break
	world._to_server("request_move", [world.inv_key(1), from_i, world.inv_key(1), inv.size - 1])
	await _wait(0.2)
	_check("drag_move", inv.slots[inv.size - 1].get("id", "") == "fiber" and inv.slots[from_i].is_empty(),
		"from %d: %s" % [from_i, str(inv.to_array())])
	# Campfire inventory: raw meat cooks in the fire.
	var fsid: int = world.structures.keys()[0]
	var fkey := "f:%d" % fsid
	me.global_position = world.structures[fsid].p + Vector3(0, 0.5, 2.5)
	inv.add("raw_meat", 1)
	var mi := -1
	for i in inv.size:
		if inv.slots[i].get("id", "") == "raw_meat":
			mi = i
	world._to_server("request_move", [world.inv_key(1), mi, fkey, 1])
	await _wait(0.2)
	world._tick_fires(World.COOK_TIME + 0.5)
	_check("fire_cooks", world.inventories.has(fkey) and world.inventories[fkey].count("cooked_meat") == 1,
		str(world.inventories.get(fkey, Inventory.new(1)).to_array()))
	# Nomad camp: first quest from the elder, a trade with the trader.
	var ep: Variant = world.npcs.position_of("tarhun")
	_check("nomad_camp_people", ep != null and world.npcs.ids.size() == Quests.PEOPLE.size())
	me.global_position = ep + Vector3(1.5, 0.5, 0)
	await _wait(0.3)
	inv.add("wood", 10)
	inv.add("stone", 6)
	world._to_server("request_quest", ["tarhun", "main"])
	await _wait(0.2)
	_check("quest_turn_in", int(world.village.quest) == 1 and int(world.village.rep) == 10, str(world.village))
	me.global_position = world.npcs.position_of("kubaba") + Vector3(1.5, 0.5, 0)
	await _wait(0.3)
	inv.add("hide", 2)
	var silver0 := inv.count("silver")
	world._to_server("request_market", ["hide", false, 2])
	await _wait(0.2)
	_check("market_sell", inv.count("silver") == silver0 + 8, str(inv.count("silver")))
	var seeds0 := inv.count("grain_seed")
	world._to_server("request_market", ["grain_seed", true, 2])
	await _wait(0.2)
	_check("market_buy", inv.count("grain_seed") == seeds0 + 2 and inv.count("silver") == silver0 + 4,
		str(inv.count("silver")))
	# Locked building is refused until learned; after that a house stands.
	var hp := Vector3(TerrainGen.SETTLEMENT.x + 30, 0, TerrainGen.SETTLEMENT.y - 30)
	hp.y = world.tg.height_at(hp.x, hp.z)
	me.global_position = hp + Vector3(0, 0.5, 4.5)
	await _wait(0.3)
	for k in ItemDB.BUILDABLES.house.cost:
		inv.add(k, int(ItemDB.BUILDABLES.house.cost[k]))
	var n_before := world.structures.size()
	world._to_server("request_build", ["house", hp, 0.0])
	await _wait(0.2)
	_check("house_locked", world.structures.size() == n_before)
	world.village.flags["house"] = true
	world.village.flags["trap"] = true
	var reason := world.build_blocker("house", hp, 0.0)
	world._to_server("request_build", ["house", hp, 0.0])
	await _wait(0.3)
	var hsid := _first_of("house")
	_check("house_blueprint", hsid >= 0 and Quests.houses(world.structures) == 0, reason)
	for h in ["hammer", "stone_pick", "bronze_pick"]:
		inv.remove(h, inv.count(h))
	world._to_server("request_structure", [hsid])
	await _wait(0.1)
	_check("build_needs_hammer", int(world.structures[hsid].state.build) == 0)
	inv.add("hammer", 1)
	for i in int(ItemDB.BUILDABLES.house.work):
		world._to_server("request_structure", [hsid])
		await _wait(0.05)
	_check("build_uses_materials", inv.count("rope") == 0 and inv.count("hammer") == 1, str(inv.to_array()))
	_check("house_built", Quests.houses(world.structures) == 1, str(world.structures.get(hsid, {}).get("state", {})))
	# Trap catches are collected.
	var tp := hp + Vector3(8, 0, 0)
	tp.y = world.tg.height_at(tp.x, tp.z)
	me.global_position = tp + Vector3(0, 0.5, 2.5)
	inv.add("wood", 6)
	inv.add("fiber", 6)
	await _wait(0.3)
	world._to_server("request_build", ["trap", tp, 0.0])
	await _wait(0.3)
	var tsid := -1
	for sid in world.structures:
		if world.structures[sid].t == "trap":
			tsid = sid
	if tsid >= 0:
		world._bcast("set_structure_state", [tsid, {"catch": "hare"}])
		me.global_position = tp + Vector3(0, 0.5, 2.0)
		var meat := inv.count("raw_meat")
		world._to_server("request_structure", [tsid])
		await _wait(0.2)
		_check("trap_collect", inv.count("raw_meat") == meat + 2)
	else:
		_check("trap_collect", false, "trap not built: " + world.build_blocker("trap", tp, 0.0))
	await _farm_checks(me, inv, hp)
	await _dynasty_checks(me, inv, hp)
	await _combat_checks(me)
	# A raid sends bandits at the village.
	world._start_raid(world.village_center())
	await _wait(0.2)
	_check("raid_started", world.animals.raiders_active() > 0, str(world.animals.raiders_active()))
	# Monsters, caves and the story's end.
	var n_gob := 0
	for id in world.animals.animals:
		if world.animals.animals[id].t == "goblin":
			n_gob += 1
	_check("goblins_spawned", n_gob > 0, str(n_gob))
	_check("caves_built", world.caves.mouths.size() == 3 and not world.caves.is_open("kara"))
	world._enter_cave("cin")
	await _wait(0.3)
	_check("cave_enter", Caves.cave_at(me.global_position) == "cin", str(me.global_position))
	world._leave_cave("cin")
	await _wait(0.3)
	_check("cave_leave", Caves.cave_at(me.global_position) == "" and me.global_position.y > -5.0)
	for boss in ["goblin_king", "dev", "tepegoz"]:
		var bid := -1
		for id in world.animals.animals:
			if world.animals.animals[id].t == boss:
				bid = id
		if bid < 0:
			_check("boss_" + boss, false, "missing")
			continue
		var cid: String = Animals.TYPES[boss].cave
		me.teleport(Caves.hall_spawn(cid), 0.0)
		var b: Dictionary = world.animals.animals[bid]
		for i in 4:
			if b.state == "dead":
				break
			b.p = me.global_position + Vector3(0, 0, -1.6)
			world.animals.hit(Game.my_id(), me.global_position + Vector3(0, 0.8, 0), Vector3(0, 0, -1), 2.5, 5000.0)
			await _wait(0.1)
		_check("boss_" + boss, b.state == "dead" and world.village.flags.get(Caves.CAVES[cid].flag, false))
		if boss == "dev":
			_check("final_cave_open", world.caves.is_open("kara"))
	_check("story_ended", world.village.flags.get("ended", false))
	world._leave_cave("kara")
	var n_structures := world.structures.size()
	# Save and reload.
	var err := world.save_now()
	_check("save_written", err == OK and SaveManager.has_slot("smoke_test"))
	var saved_res := world.res_hp.size()
	return_to_menu()
	await _wait(0.5)
	_start_host("smoke_test")
	await _wait(1.5)
	_check("load_structures", world.structures.size() == n_structures)
	_check("load_village", int(world.village.get("quest", 0)) == 1 and world.village.flags.get("house", false))
	_check("load_fire_inventory", world.inventories.has(fkey) and world.inventories[fkey].count("cooked_meat") >= 1)
	_check("load_storage", world.inventories["s:0"].count("wood") > 0)
	_check("load_inventory", world.my_inventory().count("stone_axe") >= 1 and world.my_inventory().count("hammer") == 1)
	_check("load_resources", world.res_hp.size() == saved_res, "%d/%d" % [world.res_hp.size(), saved_res])
	_check("load_seed", world.tg.seed == 4242)
	_finish("SMOKE")

func _run_mp_host(n: int) -> void:
	Settings.player_name = "Host"
	Settings.background = "warrior"
	_start_host("mp_test_%d" % OS.get_process_id(), 777, true)
	var t := 0.0
	while world.ready_peers.size() < n and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("clients_ready", world.ready_peers.size() == n, "%d/%d" % [world.ready_peers.size(), n])
	t = 0.0
	while world.structures.size() < n and t < 40.0:
		await _wait(0.5)
		t += 0.5
	await _wait(1.0)
	_check("player_nodes", world.players_node.get_child_count() == n + 1, str(world.players_node.get_child_count()))
	_check("structures_from_clients", world.structures.size() >= n, str(world.structures.size()))
	for id in world.ready_peers:
		var inv: Inventory = world.inventories[world.inv_key(id)]
		_check("client_%d_crafted" % id, inv.count("stone_axe") == 1)
		var pn := world.player_node(id)
		_check("client_%d_moved" % id, pn.global_position.distance_to(world.pinfo[id].spawn) > 3.0, str(pn.global_position))
	_check("names_unique", world.pinfo.size() == n + 1)
	var err := world.save_now()
	_check("host_save", err == OK)
	DirAccess.remove_absolute(SaveManager.slot_path(world.slot))
	t = 0.0
	while world.ready_peers.size() > 0 and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("clients_left_cleanly", world.ready_peers.is_empty())
	_finish("MP_HOST")

func _run_mp_client() -> void:
	Settings.player_name = "Oyuncu"
	Settings.background = ["hunter", "artisan", "gatherer"][OS.get_process_id() % 3]
	var t := 0.0
	# Find the host the way a player would: LAN discovery, then join by room code.
	Net.start_scan()
	while Net.lan_games.is_empty() and t < 20.0:
		await _wait(0.5)
		t += 0.5
	_check("lan_discovery", not Net.lan_games.is_empty(), str(Net.lan_games))
	var code: String = Net.lan_games[0].code if not Net.lan_games.is_empty() else Net.encode_ip("127.0.0.1")
	Net.stop_scan()
	_check("room_code_roundtrip", Net.decode_code(code) != "" and Net.decode_code("AAA-AAAA") == "", code)
	var err := Net.join_code(code, Settings.player_name, Settings.background, "f" if OS.get_process_id() % 2 else "m")
	_check("join_started", err == OK)
	while (Game.local_player == null) and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("joined_and_spawned", Game.local_player != null)
	if Game.local_player == null:
		_finish("MP_CLIENT")
		return
	await _wait(1.0)
	var me: Player = Game.local_player
	var my := Game.my_id()
	_check("unique_name", me.display_name != "")
	await _gather("common", 2)
	await _gather("berry", 2)
	world._to_server("request_craft", ["stone_axe"])
	await _wait(0.5)
	_check("inventory_synced", world.my_inventory() != null and world.my_inventory().count("stone_axe") == 1)
	# Build somewhere unique around the settlement edge.
	var a := float(my % 1000) / 1000.0 * TAU
	var c := Vector3(TerrainGen.SETTLEMENT.x + cos(a) * 30.0, 0, TerrainGen.SETTLEMENT.y + sin(a) * 30.0)
	for k in 12:
		c.y = world.tg.height_at(c.x, c.z)
		if world.build_blocker("campfire", c) == "":
			break
		c += Vector3(2.5, 0, 1.5)
	# Retry like a player would if the host refused (e.g. our position had not reached it yet).
	for attempt in 4:
		me.global_position = c + Vector3(0, 0.5, 2.0)
		await _wait(1.0)
		world._to_server("request_build", ["campfire", c, 0.0])
		await _wait(1.0)
		var placed := false
		for sid in world.structures:
			if Vector2(world.structures[sid].p.x - c.x, world.structures[sid].p.z - c.z).length() < 0.5:
				placed = true
		if placed:
			break
		print("[MP] build retry ", attempt, " at ", c, ": ", world.build_blocker("campfire", c))
		c += Vector3(3.0, 0, -2.0)
		c.y = world.tg.height_at(c.x, c.z)
	await _wait(4.0)
	_check("sees_all_players", world.players_node.get_child_count() == 4, str(world.players_node.get_child_count()))
	_check("sees_structures", world.structures.size() >= 3, str(world.structures.size()))
	var others_moving := 0
	for p in world.players_node.get_children():
		if p != me and p._has_net:
			others_moving += 1
	_check("remote_states_received", others_moving == 3, str(others_moving))
	await _wait(15.0)
	_finish("MP_CLIENT")

## Renders a few reference screenshots (needs a GPU or software Vulkan).
## In-game UI screenshots (HUD and every window). --touch forces the phone UI.
func _run_ui_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.player_name = "Kamera"
	Settings.show_fps = true
	Settings.force_touch_ui = Game.user_args().has("--touch")
	Settings.set_language("en" if Game.user_args().has("--en") else "tr")
	_start_host("uishots_tmp", 4242)
	await _wait(1.0)
	var me: Player = Game.local_player
	var inv := world.my_inventory()
	var give := {"stone_axe": 1, "spear": 1, "berries": 6, "wood": 12, "stone": 7, "fiber": 9, "raw_meat": 2,
			"water_skin": 1, "bow": 1, "arrow": 14, "hide": 2}
	for k in give:
		inv.add(k, give[k])
	world.inventory_changed.emit(world.inv_key(1))
	var p := Vector3(-40, 0, 62)
	p.y = world.tg.height_at(p.x, p.z) + 0.5
	me.global_position = p
	me._yaw = 2.6
	me._pitch = -0.2
	me._set_view(true)
	world.time_of_day = 9.5
	world.chunks.force_load_around(p)
	me.stats.health = 64.0
	me.stats.hunger = 41.0
	for it in [["wood", 3], ["berries", 2]]:
		Game.item_gained.emit(it[0], it[1])
	Game.toast("Su içtin.")
	await _wait(2.5)
	await _ui_shot(dir, "hud")
	var hud = world.hud
	hud.toggle_inventory()
	hud.selected = 0
	hud._refresh_all()
	await _ui_shot(dir, "inventory")
	hud.inv_tabs.current_tab = 1
	await _ui_shot(dir, "crafting")
	hud.inv_tabs.current_tab = 3
	await _ui_shot(dir, "goals")
	hud.close_panels()
	hud.toggle_build()
	await _ui_shot(dir, "build")
	hud.open_pause()
	await _ui_shot(dir, "pause")
	hud._open(hud.settings_win)
	await _ui_shot(dir, "settings")
	hud.close_panels()
	# Campfire with its own inventory.
	var fp := p + Vector3(-1.5, 0, -2.5)
	fp.y = world.tg.height_at(fp.x, fp.z)
	world._to_server("request_build", ["campfire", fp, 0.0])
	await _wait(0.3)
	var fsid: int = world.structures.keys()[0]
	world.inventories["f:%d" % fsid].add("wood", 3)
	world.inventories["f:%d" % fsid].add("raw_meat", 2)
	world._send_inv("f:%d" % fsid)
	hud.open_fire(fsid)
	await _ui_shot(dir, "fire")
	hud.close_panels()
	# Nomad camp and its people.
	var cc := Vector3(TerrainGen.NOMAD.x, 0, TerrainGen.NOMAD.y)
	var cam_p := cc + Vector3(4, 0, 16)
	cam_p.y = world.tg.height_at(cam_p.x, cam_p.z) + 0.5
	me.global_position = cam_p
	me._yaw = atan2(-(cc.x - cam_p.x), -(cc.z - cam_p.z))
	me._pitch = -0.12
	world.chunks.force_load_around(cam_p)
	world.time_of_day = 17.0
	await _wait(2.5)
	await _ui_shot(dir, "camp")
	me.global_position = world.npcs.position_of("tarhun") + Vector3(0, 0.5, 2.0)
	await _wait(0.5)
	hud.open_npc("tarhun")
	await _ui_shot(dir, "npc_elder")
	hud.open_npc("kubaba")
	await _ui_shot(dir, "npc_trader")
	hud.close_panels()
	# A small village: houses, fence, storage, a villager.
	world.village.flags["house"] = true
	world.village.flags["trap"] = true
	world.village.flags["wall"] = true
	world.village.rep = 35
	world.village.quest = 4
	world.village.villagers["muwa"] = true
	var vc := Vector3(-30, 0, 20)
	for k in {"wood": 200, "stone": 200, "fiber": 60}:
		inv.add(k, {"wood": 200, "stone": 200, "fiber": 60}[k])
	for e in [["house", Vector3(0, 0, 0), 0.0], ["house", Vector3(9, 0, -2), -0.4], ["storage", Vector3(4, 0, 6), 0.0],
			["trap", Vector3(-6, 0, 6), 0.0], ["fence", Vector3(-4, 0, 10), 0.0], ["fence", Vector3(-2, 0, 10), 0.0],
			["fence", Vector3(0, 0, 10), 0.0], ["wall", Vector3(8, 0, 10), 0.0]]:
		var bp: Vector3 = vc + e[1]
		bp.y = world.tg.height_at(bp.x, bp.z)
		me.global_position = bp + Vector3(0, 0.5, 3.0)
		await _wait(0.15)
		world._to_server("request_build", [e[0], bp, e[2]])
		await _wait(0.15)
	var vp := vc + Vector3(2, 0, 22)
	vp.y = world.tg.height_at(vp.x, vp.z) + 0.5
	me.global_position = vp
	me._yaw = atan2(-(vc.x + 3 - vp.x), -(vc.z + 2 - vp.z))
	me._pitch = -0.15
	world.time_of_day = 10.0
	world.chunks.force_load_around(vp)
	await _wait(2.5)
	await _ui_shot(dir, "village")
	hud.toggle_inventory()
	hud.inv_tabs.current_tab = 2
	await _ui_shot(dir, "village_tab")
	hud.close_panels()
	world.time_of_day = 22.0
	await _wait(1.0)
	await _ui_shot(dir, "night")
	Game.player_down.emit("Kurt saldırdı!")
	await _wait(0.2)
	await _ui_shot(dir, "death")
	_finish("UI_SHOTS")

## Dev: frames of a tree falling, a rock breaking, a bronze sword and a raid.
func _run_fx_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.player_name = "Kamera"
	_start_host("fx_tmp", 4242)
	await _wait(1.0)
	var me: Player = Game.local_player
	world.hud.visible = false
	world.time_of_day = 10.0
	for kind in ["common", "rock"]:
		var id := _nearest_resource(Vector3(-40, 0, 60), kind)
		var r: Dictionary = world.resources[id]
		var cam_p: Vector3 = r.p + Vector3(5.5, 0, 6.5)
		cam_p.y = world.tg.height_at(cam_p.x, cam_p.z) + 0.5
		me.global_position = cam_p
		me._yaw = atan2(-(r.p.x - cam_p.x), -(r.p.z - cam_p.z))
		me._pitch = -0.1 if kind == "common" else -0.25
		me._set_view(false)
		world.chunks.force_load_around(cam_p)
		await _wait(2.0)
		var hp := int(world.RES_TYPES[r.t].hp)
		world.set_resource(id, hp - 1)
		await _wait(0.05)
		if not Game.user_args().has("--probe"):
			await _ui_shot(dir, "%s_0_hit" % kind)
		world.set_resource(id, 0)
		if Game.user_args().has("--probe"):
			for k in 8:
				await _wait(0.5)
				var ys := []
				for pc in get_tree().get_nodes_in_group("fx_piece"):
					var gp: Vector3 = pc.global_position
					ys.append("%.2f/%.1f" % [gp.y - world.tg.height_at(gp.x, gp.z), Vector2(gp.x - r.p.x, gp.z - r.p.z).length()])
				print("[FX] t=%.1f pieces %s" % [k * 0.5 + 0.5, ys])
			continue
		for t in [0.5, 1.2, 2.2, 5.0]:
			await _wait(t - (0.0 if t == 0.5 else 0.0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, kind, str(t)])
	if Game.user_args().has("--probe"):
		_finish("FX_PROBE")
		return
	# Bronze sword, third person.
	world.my_inventory().add("bronze_sword", 1)
	me._set_view(true)
	me.equip("bronze_sword")
	await _ui_shot(dir, "sword")
	# Raid: bandits coming at the camera.
	var c := me.global_position + Vector3(0, 0, -25)
	world._start_raid(c)
	await _wait(3.0)
	await _ui_shot(dir, "raid")
	_finish("FX_SHOTS")

func _ui_shot(dir: String, name: String) -> void:
	await _wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("[SHOT] ", name)

func _run_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.player_name = "Kamera"
	_start_host("shots_tmp", 4242)
	var me: Player = Game.local_player
	var views := [
		["01_tpp_settlement", Vector3(-58, 0, 70), 2.6, -0.25, true, 10.0],
		["02_fpp_forest_river", Vector3(10, 0, 40), 1.2, -0.08, false, 9.0],
		["03_rocky_ridge", Vector3(85, 0, -75), 2.2, -0.12, true, 15.0],
		["04_overview", Vector3(-20, 0, 95), 2.4, -0.35, true, 17.5]]
	if Game.arg_value("--only") in ["close", "char", "river", "caves"]:
		views = []
	if Game.arg_value("--only") == "caves":
		for cid in Caves.ORDER:
			var m: Dictionary = world.caves.mouths[cid]
			var yaw: float = m.yaw
			var out := world.caves.mouth_exit(cid) + Vector3(sin(yaw), 0, cos(yaw)) * 6.0
			out.y = world.tg.height_at(out.x, out.z) + 0.4
			world.time_of_day = 17.0
			me.teleport(out, yaw)
			me._pitch = -0.12
			me._set_view(true)
			world.chunks.force_load_around(out)
			await _wait(2.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/cave_%s_mouth.png" % [dir, cid])
			world._enter_cave(cid)
			me._pitch = -0.05
			await _wait(2.5)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/cave_%s_hall.png" % [dir, cid])
			me.teleport(Caves.boss_spot(cid) + Vector3(1.5, 0.3, 7.0), 0.15)
			me._pitch = 0.05
			await _wait(1.5)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/cave_%s_boss.png" % [dir, cid])
			print("[SHOT] cave ", cid, " mouth=", m.p, " in_hall=", Caves.in_hall(cid, me.global_position))
		get_tree().quit()
		return
	if Game.arg_value("--only") == "river":
		# Swimming in the channel, then a bank view along the river.
		for rv in [["river_swim", 140.0, 0.0, -0.2], ["river_bank", 60.0, 11.0, -0.3], ["river_wade", -40.0, 6.5, -0.15]]:
			var rz: float = rv[1]
			var rx := world.tg.river_x(rz) + float(rv[2])
			me.global_position = Vector3(rx, world.tg.height_at(rx, rz) + 0.3, rz)
			me._yaw = PI * 0.92
			me._pitch = rv[3]
			me._set_view(true)
			world.time_of_day = 10.5
			world.chunks.force_load_around(me.global_position)
			await _wait(1.0)
			Input.action_press("move_forward")
			await _wait(1.6)
			Input.action_release("move_forward")
			await _wait(0.4)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, rv[0]])
			print("[SHOT] ", rv[0], " swimming=", me.swimming, " y=", me.global_position.y)
		get_tree().quit()
		return
	for v in views:
		var p: Vector3 = v[1]
		p.y = world.tg.height_at(p.x, p.z) + 0.5
		me.global_position = p
		me._yaw = v[2]
		me._pitch = v[3]
		me._set_view(v[4])
		world.time_of_day = v[5]
		world.chunks.force_load_around(p)
		await _wait(2.5)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [dir, v[0]])
		print("[SHOT] ", v[0])
	# Close-ups: the player character (third person, from the front) and each animal type.
	me._set_view(true)
	world.time_of_day = 10.0
	var seen := {}
	for id in (world.animals.animals if Game.arg_value("--only") != "char" else {}):
		var an: Dictionary = world.animals.animals[id]
		if seen.has(an.t):
			continue
		seen[an.t] = true
		var ap: Vector3 = an.p
		me.arm.spring_length = 1.6
		me.global_position = ap + Vector3(2.6, 0.5, 2.6)
		me._yaw = atan2(2.6, 2.6) + 0.25
		me._pitch = -0.15
		world.chunks.force_load_around(ap)
		await _wait(1.5)
		me.global_position = an.p + Vector3(2.6, 0.5, 2.6)
		await _wait(0.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/animal_%s.png" % [dir, an.t])
		print("[SHOT] animal_", an.t)
	var c := world.settlement.spawn_points[0]
	me.global_position = c + Vector3(0, 0.3, 0)
	me._yaw = PI
	me._pitch = -0.1
	me.arm.spring_length = 2.4
	me.arm.rotation.y = PI  # look at the character from the front
	me.arm.position = Vector3(0, -0.2, 0)
	for item in ["spear", "stone_axe"]:
		world.my_inventory().add(item, 1)
		world.inventory_changed.emit(world.inv_key(1))
		await _wait(1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/character_%s.png" % [dir, item])
		print("[SHOT] character ", item, " held=", me.held)
		me.attack()
		await _wait(0.35)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/character_%s_attack.png" % [dir, item])
		world.my_inventory().remove(item, 1)
	DirAccess.remove_absolute(SaveManager.slot_path("shots_tmp"))
	get_tree().quit()

## Main menu pages, for checking layout and translations.
func _run_menu_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.force_touch_ui = Game.user_args().has("--touch")
	_build_menu()
	for lang in ["tr", "en"]:
		Settings.set_language(lang)
		menu._build()
		for page in ["", "new", "continue", "multi", "settings"]:
			if page != "":
				menu._show(page)
			await _wait(0.6)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/menu_%s_%s.png" % [dir, lang, page if page != "" else "main"])
			print("[SHOT] menu ", lang, " ", page)
	get_tree().quit()
