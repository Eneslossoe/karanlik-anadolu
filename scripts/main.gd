extends Node
## Entry point: input map, main menu, starting/joining worlds, and headless
## test modes (see tests/README.md):
##   --smoke                 solo host: gather, craft, build, eat, save, reload
##   --mp-host N             host, waits for N clients, verifies sync
##   --mp-client             joins 127.0.0.1, gathers/crafts/builds, verifies

var menu: Control
var status: Label
var world: World
var _test := ""
var _log := []

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E],
	"toggle_camera": [KEY_V], "inventory": [KEY_TAB, KEY_I], "build_menu": [KEY_B],
	"rotate_build": [KEY_R], "quick_save": [KEY_F5],
}

func _ready() -> void:
	_setup_input()
	Net.joined.connect(_on_joined)
	Net.failed.connect(func(r): _set_status(r))
	Net.server_lost.connect(func():
		if _test != "":
			_check("server_still_connected", false)
			_finish(_test.to_upper().replace("-", "_"))
			return
		return_to_menu()
		_set_status("Sunucu bağlantısı koptu."))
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
	elif a.has("--mp-client"):
		_test = "mp-client"
		_run_mp_client()
	else:
		_build_menu()
		if a.has("--host"):
			_start_host(Game.arg_value("--slot", "dunya1"))
		elif a.has("--join"):
			Net.join(Game.arg_value("--join", "127.0.0.1"), Settings.player_name, Settings.background)

func _setup_input() -> void:
	for act in ACTIONS:
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		for k in ACTIONS[act]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(act, e)
	for pair in [["primary", MOUSE_BUTTON_LEFT], ["secondary", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var m := InputEventMouseButton.new()
		m.button_index = pair[1]
		InputMap.action_add_event(pair[0], m)

# ------------------------------------------------------------------ menu

func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.09, 0.07, 0.05)
	menu.add_child(bg)
	var tex := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.35, 0.22, 0.1, 0.6))
	g.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.35)
	gt.fill_to = Vector2(1.0, 1.0)
	tex.texture = gt
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	menu.add_child(tex)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 560
	v.add_theme_constant_override("separation", 10)
	center.add_child(v)
	var fs := 22 if Settings.use_touch_ui() else 18
	var title := Label.new()
	title.text = "KARANLIK ANADOLU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(0.85, 0.65, 0.35))
	v.add_child(title)
	var sub := Label.new()
	sub.text = "MÖ 1200 — Hitit'in çöküşünden sonra"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
	v.add_child(sub)
	v.add_child(HSeparator.new())
	var name_edit := _field(v, "Adın", Settings.player_name if Settings.player_name != "" else "Gezgin", fs)
	var bgo := OptionButton.new()
	var bgs := Skills.BACKGROUNDS.keys()
	for i in bgs.size():
		var d: Dictionary = Skills.BACKGROUNDS[bgs[i]]
		bgo.add_item("%s — %s" % [d.name, d.desc], i)
		if bgs[i] == Settings.background:
			bgo.select(i)
	_row(v, "Geçmiş", bgo, fs)
	var slot_edit := _field(v, "Dünya kaydı", "dunya1", fs)
	var host_b := Button.new()
	host_b.text = "Dünya Kur / Devam Et (Host)"
	v.add_child(host_b)
	var ip_edit := _field(v, "Host IP", Settings.last_ip, fs)
	var join_b := Button.new()
	join_b.text = "Katıl"
	v.add_child(join_b)
	var gfx := OptionButton.new()
	var keys := Settings.PRESETS.keys()
	for i in keys.size():
		gfx.add_item(Settings.PRESETS[keys[i]].label, i)
		if keys[i] == Settings.preset:
			gfx.select(i)
	gfx.item_selected.connect(func(i): Settings.set_preset(keys[i]))
	_row(v, "Grafik", gfx, fs)
	var quit := Button.new()
	quit.text = "Çıkış"
	quit.pressed.connect(func(): get_tree().quit())
	v.add_child(quit)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(status)
	var keys_help := Label.new()
	keys_help.text = "WASD hareket · Shift koş · Boşluk zıpla · E etkileşim · V kamera · Tab envanter · B inşa · F5 kaydet"
	keys_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_help.autowrap_mode = TextServer.AUTOWRAP_WORD
	keys_help.add_theme_color_override("font_color", Color(0.6, 0.56, 0.5))
	v.add_child(keys_help)
	for c in v.get_children():
		if c is Control:
			c.add_theme_font_size_override("font_size", fs if c != title else 54)
	var save_profile := func():
		Settings.player_name = name_edit.text.strip_edges()
		Settings.background = bgs[bgo.selected]
		Settings.last_ip = ip_edit.text.strip_edges()
		Settings.save_settings()
	host_b.pressed.connect(func():
		save_profile.call()
		_start_host(slot_edit.text.strip_edges()))
	join_b.pressed.connect(func():
		save_profile.call()
		_set_status("Bağlanılıyor...")
		var err := Net.join(Settings.last_ip, Settings.player_name, Settings.background)
		if err != OK:
			_set_status("Bağlantı hatası: %d" % err))

func _field(parent: Control, label: String, value: String, fs: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.add_theme_font_size_override("font_size", fs)
	_row(parent, label, e, fs)
	return e

func _row(parent: Control, label: String, ctl: Control, fs: int) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 150
	l.add_theme_font_size_override("font_size", fs)
	h.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctl)
	parent.add_child(h)

func _set_status(t: String) -> void:
	if status:
		status.text = t
	print("[Main] ", t)

# ------------------------------------------------------------------ session

func _start_host(slot: String, test_seed := -1) -> bool:
	if slot == "":
		slot = "dunya1"
	var pname := Settings.player_name if Settings.player_name != "" else "Gezgin"
	var err := Net.host(pname, Settings.background)
	if err != OK:
		_set_status("Sunucu açılamadı (port %d): %d" % [Net.PORT, err])
		return false
	var save := SaveManager.load_world(slot)
	var seed := test_seed if test_seed >= 0 else (randi() % 100000 if save.is_empty() else 0)
	_enter_world({"host": true, "slot": slot, "seed": seed, "save": save})
	return true

func _on_joined(welcome: Dictionary) -> void:
	_enter_world({"host": false, "welcome": welcome})

func _enter_world(cfg: Dictionary) -> void:
	if menu:
		menu.queue_free()
		menu = null
	world = World.new()
	world.setup(cfg)
	add_child(world)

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
	# Save and reload.
	var err := world.save_now()
	_check("save_written", err == OK and SaveManager.has_slot("smoke_test"))
	var saved_res := world.res_hp.size()
	return_to_menu()
	await _wait(0.5)
	_start_host("smoke_test")
	await _wait(1.5)
	_check("load_structures", world.structures.size() == 1)
	_check("load_storage", world.inventories["s:0"].count("wood") > 0)
	_check("load_inventory", world.my_inventory().count("stone_axe") == 1)
	_check("load_resources", world.res_hp.size() == saved_res, "%d/%d" % [world.res_hp.size(), saved_res])
	_check("load_seed", world.tg.seed == 4242)
	_finish("SMOKE")

func _run_mp_host(n: int) -> void:
	Settings.player_name = "Host"
	Settings.background = "warrior"
	_start_host("mp_test_%d" % OS.get_process_id(), 777)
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
	var err := Net.join("127.0.0.1", Settings.player_name, Settings.background)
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
	me.global_position = c + Vector3(0, 0.5, 2.0)
	await _wait(0.5)
	world._to_server("request_build", ["campfire", c, 0.0])
	await _wait(5.0)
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
	DirAccess.remove_absolute(SaveManager.slot_path("shots_tmp"))
	get_tree().quit()
