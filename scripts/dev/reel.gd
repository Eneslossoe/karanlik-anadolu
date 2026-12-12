extends Node
## Promo reel director (main.gd --reel). Plays a scripted, captioned tour of
## the game through a cinematic camera. Record it with Godot's movie writer:
##   godot --path . --resolution 720x1280 --fixed-fps 30 --write-movie out.avi -- --reel
## Frames before "[REEL] start" are the loading screen and should be trimmed.

var main: Node
var world: World
var me: Player
var cam: Camera3D
var _cap: VBoxContainer
var _cap_title: Label
var _cap_sub: Label

func run(m: Node) -> void:
	main = m
	Settings.preset = "pc_med"
	Settings.player_name = "Arin"
	main._start_host("reel_tmp", 4242)
	world = main.world
	await _wait(2.0)
	me = Game.local_player
	me.invulnerable = true
	world.hud.visible = false
	var mb := AudioServer.get_bus_index("Music")
	if mb >= 0:
		AudioServer.set_bus_mute(mb, true)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 62.0
	cam.far = 1500.0
	world.add_child(cam)
	_build_captions()
	await _prepare()
	if Game.user_args().has("--duel"):
		await _duel_test()
		get_tree().quit()
		return
	print("[REEL] start frame=", Engine.get_frames_drawn())
	var only: String = Game.arg_value("--reel-shots", "")
	for sh in ["title", "duel", "parry", "bandits", "cyclops_fight", "wolves_night", "farm", "build", "world", "boss_fight", "end"]:
		if only != "" and not sh in only.split(","):
			continue
		print("[REEL] shot ", sh, " frame=", Engine.get_frames_drawn())
		await call("_shot_" + sh)
	print("[REEL] end frame=", Engine.get_frames_drawn())
	DirAccess.remove_absolute(SaveManager.slot_path("reel_tmp"))
	get_tree().quit()

# ------------------------------------------------------------------ helpers

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _h(x: float, z: float) -> float:
	return world.tg.height_at(x, z)

func _gp(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, _h(x, z) + up, z)

func _cam_on() -> void:
	cam.make_current()

## Keeps the camera out of the ground.
func _set_cam(p: Vector3, look: Vector3) -> void:
	var g := _h(p.x, p.z) + 0.7
	if p.y < g and p.x < 1000.0:
		p.y = g
	cam.global_position = p
	cam.look_at(look, Vector3.UP)

## Camera glide from a to b while looking from la to lb (eased). The camera
## takes its first pose at once and holds it for `hold` seconds.
func _move(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, dur: float, hold := 0.0) -> Tween:
	_cam_on()
	var f := func(t: float) -> void:
		var e := t * t * (3.0 - 2.0 * t)
		_set_cam(a.lerp(b, e), la.lerp(lb, e))
	f.call(0.0)
	var tw := create_tween()
	if hold > 0.0:
		tw.tween_interval(hold)
	tw.tween_method(f, 0.0, 1.0, dur)
	return tw

## Camera follows the player: offset (world space) blends from oa to ob.
func _follow(oa: Vector3, ob: Vector3, look_up: float, dur: float, hold := 0.0) -> Tween:
	_cam_on()
	var f := func(t: float) -> void:
		var p := me.global_position
		_set_cam(p + oa.lerp(ob, t), p + Vector3(0, look_up, 0))
	f.call(0.0)
	var tw := create_tween()
	if hold > 0.0:
		tw.tween_method(func(_t: float) -> void: f.call(0.0), 0.0, 1.0, hold)
	tw.tween_method(f, 0.0, 1.0, dur)
	return tw

## Camera circles a point.
func _orbit(c: Vector3, r: float, h: float, a0: float, a1: float, look_up: float, dur: float, hold := 0.0) -> Tween:
	_cam_on()
	var f := func(t: float) -> void:
		var a := lerpf(a0, a1, t)
		_set_cam(c + Vector3(sin(a) * r, h, cos(a) * r), c + Vector3(0, look_up, 0))
	f.call(0.0)
	var tw := create_tween()
	if hold > 0.0:
		tw.tween_interval(hold)
	tw.tween_method(f, 0.0, 1.0, dur)
	return tw

func _done(tw: Tween) -> void:
	if tw.is_valid() and tw.is_running():
		await tw.finished

func _place_player(p: Vector3, yaw: float) -> void:
	me.teleport(p + Vector3(0, 0.3, 0), yaw)
	me._set_view(true)
	world.chunks.force_load_around(p)
	_cam_on()

## Moves the nearest living animals of a type next to p and sets them on the player.
func _summon(type: String, p: Vector3, n: int, charge: bool) -> void:
	var got := 0
	for id in world.animals.animals:
		if got >= n:
			break
		var a: Dictionary = world.animals.animals[id]
		if a.t != type or a.state == "dead":
			continue
		var ang := float(got) / maxf(1.0, float(n)) * PI * 0.9 - PI * 0.45
		var q := p + Vector3(sin(ang) * 7.0, 0, -cos(ang) * 7.0)
		q.y = _h(q.x, q.z) if not a.has("cave") else 0.0
		a.p = q
		a.home = q
		a.yaw = atan2(p.x - q.x, p.z - q.z)
		if charge:
			a.hp = float(world.animals.TYPES[type].hp)
			a.state = "charge"
			a.target = Game.my_id()
			a.timer = 30.0
		else:
			a.state = "idle"
			a.timer = 30.0
		got += 1

func _swing(times: int, gap: float) -> void:
	for i in times:
		me.attack()
		await _wait(gap)

func _build_now(type: String, pos: Vector3, rot: float, blueprint := false) -> int:
	var sid: int = world.next_sid
	world.next_sid += 1
	pos.y = Buildings.fit(world.tg, type, pos, rot).x
	var state := {}
	if type == "campfire":
		state = {"lit": true, "fuel": 999.0, "cook": 0.0}
	elif type == "field":
		state = {"crop": ""}
	if ItemDB.BUILDABLES[type].has("work") and blueprint:
		state["build"] = 0
	world.structures[sid] = {"t": type, "p": pos, "r": rot, "state": state}
	if type == "campfire":
		world.inventories["f:%d" % sid] = Inventory.new(world.FIRE_INV)
	world.add_structure(sid, world._structure_wire(sid))
	world.play_sfx_at("build", pos)
	return sid

# ------------------------------------------------------------------ duel balance run

## --reel --duel: the duel bot fights goblin packs, a bandit gang and a
## tekgöz with a bronze sword; prints how it went.
func _duel_test() -> void:
	me.invulnerable = false
	world.hud.visible = true
	cam.clear_current()
	me.cam.make_current()
	var inv := world.my_inventory()
	world.time_of_day = 11.0
	var bot: Node = load("res://scripts/dev/duel_bot.gd").new(me, world)
	add_child(bot)
	var downs := [0]
	Game.player_down.connect(func(_c): downs[0] += 1)
	for fight in [["spear", "goblin", 3], ["spear", "wolf", 3], ["spear", "cyclops", 1],
			["bronze_sword", "goblin", 4], ["bronze_sword", "cyclops", 1]].slice(0, int(Game.arg_value("--duel-fights", "5"))):
		var wpn: String = fight.pop_front()
		for w in ["spear", "bronze_sword"]:
			inv.remove(w, inv.count(w))
		inv.add(wpn, 1)
		world.inventory_changed.emit(world.inv_key(1))
		me.equip(wpn)
		var c := _village_c + Vector3(0, 0, 0)
		_place_player(c, 0.0)
		me.cam.make_current()
		me.stats.health = 100.0
		me.stats.stamina = 100.0
		await _wait(0.5)
		_summon(fight[0], me.global_position, fight[1], true)
		var ids := []
		for id in world.animals.animals:
			var a: Dictionary = world.animals.animals[id]
			if a.t == fight[0] and a.state == "charge" and a.target == Game.my_id():
				ids.append(id)
		var low := 100.0
		var hp_lost := 0.0
		var last_hp: float = me.stats.health
		var el := 0.0
		var limit := float(Game.arg_value("--duel-time", "70"))
		while el < limit:
			await _wait(0.25)
			el += 0.25
			if me.stats.health < last_hp:
				hp_lost += last_hp - me.stats.health
				bot.stats.hit_taken += 1
			last_hp = me.stats.health
			low = minf(low, me.stats.health)
			var alive := 0
			for id in ids:
				if world.animals.animals[id].state != "dead":
					alive += 1
			if alive == 0:
				break
		var killed := 0
		for id in ids:
			if world.animals.animals[id].state == "dead":
				killed += 1
		print("[DUEL] %s vs %s x%d: killed %d in %.1fs, hp lost %.0f (lowest %.0f), downs %d, %s" % [wpn, fight[0], fight[1],
			killed, el, hp_lost, low, downs[0], str(bot.stats)])
		for id in ids:
			var a: Dictionary = world.animals.animals[id]
			if a.state != "dead":
				a.state = "idle"
				a.atk = ""
		bot.stats = {"parry": 0, "block": 0, "dodge": 0, "hit_taken": 0, "strikes": 0, "kills": 0}
	bot.queue_free()

# ------------------------------------------------------------------ captions

func _build_captions() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_cap = VBoxContainer.new()
	_cap.anchor_left = 0.0
	_cap.anchor_right = 1.0
	_cap.anchor_top = 0.6
	_cap.anchor_bottom = 0.6
	_cap.offset_left = 70
	_cap.offset_right = -70
	_cap.add_theme_constant_override("separation", 6)
	_cap.modulate.a = 0.0
	layer.add_child(_cap)
	_cap_title = UiTheme.title("", 50)
	_cap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cap_title.add_theme_constant_override("outline_size", 26)
	_cap.add_child(_cap_title)
	_cap_sub = Label.new()
	_cap_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cap_sub.add_theme_font_override("font", UiTheme.bold())
	_cap_sub.add_theme_font_size_override("font_size", 70)
	_cap_sub.add_theme_color_override("font_color", Color(0.97, 0.93, 0.85))
	_cap_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_cap_sub.add_theme_constant_override("outline_size", 18)
	_cap.add_child(_cap_sub)

## Shows a caption for `dur` seconds (fades in and out), without waiting.
func _caption(title: String, sub: String, dur: float, big := false) -> void:
	_cap_title.text = title
	_cap_sub.text = sub
	_cap_title.add_theme_font_size_override("font_size", 150 if big else 104)
	_cap.anchor_top = 0.38 if big else 0.62
	_cap.anchor_bottom = _cap.anchor_top
	var tw := _cap.create_tween()
	_cap.modulate.a = 0.0
	tw.tween_property(_cap, "modulate:a", 1.0, 0.35)
	tw.tween_interval(maxf(0.1, dur - 0.8))
	tw.tween_property(_cap, "modulate:a", 0.0, 0.45)

# ------------------------------------------------------------------ shots

var _village_c := Vector3.ZERO

func _prepare() -> void:
	# A flat spot near the ruins for the village shot.
	world.village.flags["house"] = true
	world.village.flags["wall"] = true
	world.village.flags["trap"] = true
	var best := Vector3.ZERO
	var best_s := INF
	for gx in range(-12, 13):
		for gz in range(-12, 13):
			var x := TerrainGen.SETTLEMENT.x + gx * 6.0
			var z := TerrainGen.SETTLEMENT.y + 40.0 + gz * 6.0
			if world.tg.in_settlement(x, z, 6.0) or world.tg.river_dist(x, z) < 25.0:
				continue
			var s := 0.0
			for o in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8), Vector2.ZERO]:
				s += world.tg.slope_at(x + o.x, z + o.y)
			if s < best_s:
				best_s = s
				best = _gp(x, z)
	_village_c = best
	for rid in world.resources.size():
		var rr: Dictionary = world.resources[rid]
		var rpp: Vector3 = rr.p
		if Vector2(rpp.x - best.x, rpp.z - best.z).length() < 20.0:
			world.set_resource(rid, 0)
	world.chunks.force_load_around(best)
	await _wait(3.0)

func _shot_title() -> void:
	world.time_of_day = 6.9
	var z := 80.0
	var rx := world.tg.river_x(z)
	var target := _gp(rx - 40.0, z - 120.0)
	world.chunks.force_load_around(_gp(rx, z))
	me.teleport(_gp(rx + 60, z + 40, 0.3), 0.0)
	var t := _move(_gp(rx + 35, z + 60, 48.0), _gp(rx + 15, z + 10, 34.0), target, target + Vector3(0, 0, -30), 5.0, 0.8)
	await _wait(0.8)
	_caption("KARANLIK ANADOLU", "MÖ 1200 · Hitit'in çöküşünden sonra", 4.8, true)
	await _done(t)

func _shot_world() -> void:
	world.time_of_day = 9.5
	var a := _gp(10, 80, 22.0)
	var b := _gp(10, 35, 17.0)
	world.chunks.force_load_around(b)
	me.teleport(_gp(40, 60, 0.3), 0.0)
	var t := _move(a, b, _gp(-10, 0, 2.0), _gp(-20, -40, 2.0), 4.0, 0.5)
	await _wait(0.5)
	_caption("Açık Dünya", "Orman, nehir, kayalık sırtlar ve yıkık bir yerleşim", 3.8)
	await _done(t)

func _shot_swim() -> void:
	world.time_of_day = 11.0
	var z := 140.0
	var rx := world.tg.river_x(z)
	_place_player(Vector3(rx, _h(rx, z), z), PI * 0.92)
	# Wait off-screen (title-height camera) until the swimmer has floated up.
	_set_cam(Vector3(rx + 8.0, TerrainGen.WATER + 6.0, z + 10.0), Vector3(rx, TerrainGen.WATER, z))
	await _wait(1.6)
	Input.action_press("move_forward")
	var t := _follow(Vector3(2.4, 1.6, 3.0), Vector3(-1.8, 1.3, 3.2), 0.9, 4.0)
	_caption("Nehirde Yüz", "Ama dayanıklılığın biterse boğulursun", 3.8)
	await _done(t)
	Input.action_release("move_forward")

func _shot_gather() -> void:
	world.time_of_day = 10.0
	var id: int = main._nearest_resource(Vector3(-40, 0, 60), "common")
	var r: Dictionary = world.resources[id]
	var rp: Vector3 = r.p
	var stand := rp + Vector3(1.6, 0, 1.6)
	stand.y = _h(stand.x, stand.z)
	_place_player(stand, 0.0)
	world.my_inventory().add("stone_axe", 1)
	me.equip("stone_axe")
	me._yaw = atan2(-(rp.x - stand.x), -(rp.z - stand.z))
	me.rotation.y = me._yaw
	var orbit := _orbit(stand, 4.6, 1.7, 0.6, 1.5, 1.0, 4.4, 0.8)
	await _wait(0.8)
	_caption("Topla · Üret · Hayatta Kal", "Odun, taş, lif · balta, mızrak, yay, tunç silahlar", 4.3)
	var hp := int(world.RES_TYPES[r.t].hp)
	for i in 4:
		me.attack()
		await _wait(0.25)
		world.set_resource(id, maxi(1, hp - i - 1))
		await _wait(0.45)
	world.set_resource(id, 0)
	await _done(orbit)

func _shot_village() -> void:
	world.time_of_day = 15.5
	var c := _village_c
	_place_player(c + Vector3(0, 0, 9.0), 0.0)
	me.equip("")
	var orbit := _orbit(c, 22.0, 11.0, -0.6, 0.5, 1.0, 5.2, 0.6)
	await _wait(0.6)
	_caption("Köyünü Kur", "Kerpiç evler, çitler, taş duvarlar · köylüler senin için çalışır", 5.0)
	var plan := [["campfire", Vector3(0, 0, 4), 0.0], ["house", Vector3(-7, 0, -3), 0.3],
		["house", Vector3(7, 0, -4), -0.3], ["storage", Vector3(0, 0, -1), 0.0],
		["fence", Vector3(-4, 0, 10), 0.0], ["fence", Vector3(-2, 0, 10), 0.0],
		["fence", Vector3(2, 0, 10), 0.0], ["fence", Vector3(4, 0, 10), 0.0],
		["wall", Vector3(-11, 0, 3), PI * 0.5], ["wall", Vector3(11, 0, 3), PI * 0.5]]
	for b in plan:
		var p: Vector3 = c + (b[1] as Vector3)
		if world.build_blocker(b[0], p, b[2]) == "" or b[0] in ["fence", "wall"]:
			_build_now(b[0], p, b[2])
		await _wait(0.42)
	await _done(orbit)

func _shot_nomads() -> void:
	world.time_of_day = 17.0
	var c := _gp(TerrainGen.NOMAD.x, TerrainGen.NOMAD.y)
	_place_player(c + Vector3(6, 0, 10), PI)
	var t := _orbit(c, 16.0, 6.0, 0.9, 1.7, 1.2, 4.0, 0.6)
	await _wait(0.6)
	_caption("Göçer Obası", "Görevler, takas ve hikâyenin başlangıcı", 3.8)
	await _done(t)

func _shot_wolves() -> void:
	world.time_of_day = 21.0
	var p := _gp(-20, 20)
	_place_player(p, 0.0)
	world.my_inventory().add("spear", 1)
	me.equip("spear")
	_summon("wolf", p, 3, true)
	var f := _follow(Vector3(3.0, 1.8, 4.0), Vector3(4.2, 2.2, 1.5), 0.8, 4.0, 0.4)
	await _wait(0.4)
	_caption("Geceleri Kurtlar Avlanır", "Ateşin yanından ayrılma", 3.8)
	await _wait(1.3)
	await _swing(4, 0.6)
	await _done(f)

func _shot_goblins() -> void:
	world.time_of_day = 13.0
	var p := _gp(-90, -60)
	for gid in world.animals.animals:
		if world.animals.animals[gid].t == "goblin":
			p = world.animals.animals[gid].p
			break
	p.y = _h(p.x, p.z)
	_place_player(p + Vector3(0, 0, 9), 0.0)
	world.my_inventory().add("bronze_sword", 1)
	me.equip("bronze_sword")
	_summon("goblin", me.global_position, 3, true)
	var f := _follow(Vector3(-3.5, 2.6, 3.8), Vector3(-2.6, 3.0, 4.2), 0.9, 4.0, 0.4)
	await _wait(0.4)
	_caption("Goblinler Ormanı Sardı", "Yeşil derili cinler karanlıkla geldi", 3.8)
	await _wait(1.0)
	await _swing(5, 0.55)
	await _done(f)

func _clear_spot(q: Vector3, r: float) -> bool:
	for rr in world.resources:
		var rp: Vector3 = rr.p
		if Vector2(rp.x - q.x, rp.z - q.z).length() < r:
			return false
	return true

func _shot_cyclops() -> void:
	world.time_of_day = 16.0
	# Flattest open spot in the rocky hills.
	var p := _gp(85, -75)
	var best_s := INF
	for gx in range(-10, 11):
		for gz in range(-10, 11):
			var x := 85.0 + gx * 7.0
			var z := -75.0 + gz * 7.0
			if world.tg.river_dist(x, z) < 25.0 or not _clear_spot(Vector3(x, 0, z), 12.0):
				continue
			var sl := 0.0
			for o in [Vector2(-10, 0), Vector2(10, 0), Vector2(0, -12), Vector2(0, 12), Vector2.ZERO]:
				sl += world.tg.slope_at(x + o.x, z + o.y)
			if sl < best_s:
				best_s = sl
				p = _gp(x, z)
	var dir := Vector3(0, 0, -1)
	var side := Vector3(1, 0, 0)
	_place_player(p, 0.0)
	var first := true
	for cid in world.animals.animals:
		var a: Dictionary = world.animals.animals[cid]
		if a.t != "cyclops" or a.has("cave"):
			continue
		if first:
			var q := p + dir * 14.0
			q.y = _h(q.x, q.z)
			a.p = q
			a.home = q
			a.yaw = 0.0
			a.state = "charge"
			a.target = Game.my_id()
			a.timer = 30.0
			first = false
		else:
			# Keep the others out of the shot.
			var far := _gp(-300, 300)
			a.p = far
			a.home = far
			a.state = "idle"
			a.timer = 60.0
	_cam_on()
	var f := func(k: float) -> void:
		var pp := me.global_position
		_set_cam(pp - dir * lerpf(4.4, 3.6, k) + side * 1.5 + Vector3(0, 1.7, 0), pp + dir * 5.0 + Vector3(0, 2.0, 0))
	f.call(0.0)
	var t := create_tween()
	t.tween_interval(0.6)
	t.tween_method(f, 0.0, 1.0, 3.8)
	await _wait(0.6)
	_caption("Tekgözler", "Kayalık sırtların devleri", 3.6)
	await _wait(2.0)
	await _swing(2, 0.7)
	await _done(t)

func _shot_cave() -> void:
	world.time_of_day = 17.8
	var m: Dictionary = world.caves.mouths["kara"]
	var mp: Vector3 = m.p
	var yaw: float = m.yaw
	var out := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var a := mp + out * 26.0 + side * 6.0
	a.y = _h(a.x, a.z) + 6.0
	var b := mp + out * 9.0 + side * 1.0
	b.y = _h(b.x, b.z) + 2.4
	_place_player(mp + out * 6.0, yaw + PI)
	var t := _move(a, b, mp + Vector3(0, 3.0, 0), mp + Vector3(0, 2.0, 0), 4.0, 1.0)
	await _wait(1.0)
	_caption("Üç Boss Mağarası", "Goblin Reisi · Dev · ve Kara Mağara", 3.8)
	await _done(t)

func _shot_boss() -> void:
	var cid := "kara"
	var bid := -1
	for id in world.animals.animals:
		if world.animals.animals[id].t == "tepegoz":
			bid = id
	var spawn := Caves.boss_spot(cid) + Vector3(0, 0, 8.0)
	_place_player(spawn, 0.0)
	me.equip("bronze_sword")
	# Fill light so the fight reads on small phone screens.
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.75, 0.55)
	fill.light_energy = 3.5
	fill.omni_range = 16.0
	world.add_child(fill)
	fill.global_position = spawn + Vector3(1.5, 4.0, 3.0)
	if bid >= 0:
		var b: Dictionary = world.animals.animals[bid]
		b.p = Caves.boss_spot(cid)
		b.state = "charge"
		b.target = Game.my_id()
		b.timer = 30.0
		world.animals.boss_roar(bid)
	var f := _follow(Vector3(2.6, 0.9, 4.5), Vector3(-2.0, 1.2, 5.0), 3.0, 5.2, 0.4)
	await _wait(0.4)
	_caption("TEPEGÖZ", "Son boss'u yen, hikâyeyi bitir", 5.0)
	await _wait(1.6)
	await _swing(5, 0.6)
	await _done(f)
	fill.queue_free()

func _shot_end() -> void:
	world.time_of_day = 17.6
	var c := _village_c
	_place_player(c + Vector3(0, 0, 6), PI)
	var t := _move(c + Vector3(-8, 4, 18), c + Vector3(-20, 30, 45), c + Vector3(0, 2, 0), c + Vector3(0, 0, -20), 5.0, 0.6)
	await _wait(0.6)
	_caption("KARANLIK ANADOLU", "1–4 oyuncu co-op · Android ve PC", 4.8, true)
	await _done(t)

# ------------------------------------------------------------------ v0.6 reel: real fights

var _bot: Node
var _pop: Label
var _cam_p := Vector3.ZERO
var _cam_l := Vector3.ZERO

## Big centred combat word ("SAVUŞTURMA!") for the reel, from PlayerCombat.
func _build_pop() -> void:
	if _pop:
		return
	var layer := CanvasLayer.new()
	layer.layer = 61
	add_child(layer)
	_pop = UiTheme.title("", 92)
	_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop.anchor_left = 0.0
	_pop.anchor_right = 1.0
	_pop.anchor_top = 0.3
	_pop.anchor_bottom = 0.3
	_pop.add_theme_constant_override("outline_size", 24)
	_pop.modulate.a = 0.0
	layer.add_child(_pop)
	me.combat.feedback.connect(_on_feedback)

func _on_feedback(text: String, c: Color) -> void:
	if _bot == null:
		return
	_pop.text = text.to_upper()
	_pop.add_theme_color_override("font_color", c.lightened(0.15))
	_pop.pivot_offset = Vector2(_pop.size.x * 0.5, _pop.size.y * 0.5)
	var tw := _pop.create_tween()
	_pop.modulate.a = 1.0
	_pop.scale = Vector2.ONE * 1.5
	tw.tween_property(_pop, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(_pop, "modulate:a", 0.0, 0.3)
	if text == tr("Savuşturma!") or text == tr("Gardını kırdın!"):
		# Slow motion on the big moments.
		Engine.time_scale = 0.3
		get_tree().create_timer(0.45, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

## Sends every hostile within r metres of p far away so a fight stays clean.
func _clear_hostiles(p: Vector3, r: float) -> void:
	for id in world.animals.animals:
		var a: Dictionary = world.animals.animals[id]
		if a.state == "dead" or a.has("cave"):
			continue
		if Animals._flat_dist(a.p, p) < r:
			var far := _gp(-300.0 + randf() * 40.0, 300.0)
			a.p = far
			a.home = far
			a.state = "idle"
			a.timer = 60.0

func _foe_pos(ids: Array) -> Vector3:
	var fid: int = me.combat.focus_id()
	var an: Dictionary = world.animals.animals
	if fid < 0 or not an.has(fid) or an[fid].state == "dead":
		var nd := INF
		for id in ids:
			if an.has(id) and an[id].state != "dead":
				var d := Animals._flat_dist(an[id].p, me.global_position)
				if d < nd:
					nd = d
					fid = id
	if fid >= 0 and an.has(fid):
		return an[fid].p
	return me.global_position - me.global_basis.z * 4.0

## Over-the-shoulder fight camera: behind the player, looking past them at the
## foe, smoothed. `dist`/`h` frame it; `side` puts the player off-centre.
func _track(delta: float, ids: Array, dist: float, h: float, side: float, snap := false) -> void:
	var pp := me.global_position
	var fp := _foe_pos(ids)
	var to := Vector3(fp.x - pp.x, 0, fp.z - pp.z)
	if to.length() < 0.3:
		to = -me.global_basis.z
	to = to.normalized()
	var right := to.cross(Vector3.UP)
	var want := pp - to * dist + right * side + Vector3(0, h, 0)
	var look := pp.lerp(fp, 0.55) + Vector3(0, 1.1, 0)
	if snap:
		_cam_p = want
		_cam_l = look
	var k := 1.0 - exp(-5.0 * delta)
	_cam_p = _cam_p.lerp(want, k)
	_cam_l = _cam_l.lerp(look, k)
	_set_cam(_cam_p, _cam_l)

## A real fight played by the duel bot (the same AI rules as in the game).
func _fight(type: String, n: int, wpn: String, p: Vector3, dur: float, title: String, sub: String,
		dist := 3.7, h := 2.0, side := 1.2, defend := 0.0) -> void:
	_build_pop()
	_clear_hostiles(p, 60.0)
	_place_player(p, 0.0)
	var inv := world.my_inventory()
	if inv.count(wpn) == 0:
		inv.add(wpn, 1)
	me.equip(wpn)
	me.invulnerable = false
	me.stats.health = 100.0
	me.stats.stamina = 100.0
	_summon(type, me.global_position, n, true)
	var ids := []
	for id in world.animals.animals:
		var a: Dictionary = world.animals.animals[id]
		if a.t == type and a.state == "charge" and a.target == Game.my_id():
			ids.append(id)
	print("[REEL] fight %s: %d foes" % [type, ids.size()])
	_bot = load("res://scripts/dev/duel_bot.gd").new(me, world)
	_bot.hold_off = defend
	add_child(_bot)
	_cam_on()
	_track(0.0, ids, dist, h, side, true)
	_caption(title, sub, minf(dur, 4.2))
	var el := 0.0
	var after := -1.0
	while el < dur:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		el += dt
		_track(dt, ids, dist, h, side)
		me.stats.health = maxf(me.stats.health, 60.0)
		me.stats.stamina = maxf(me.stats.stamina, 35.0)
		var alive := 0
		for id in ids:
			if world.animals.animals[id].state != "dead":
				alive += 1
		if alive == 0 and after < 0.0:
			after = el
		if after >= 0.0 and el - after > 1.2:
			break
	_bot.queue_free()
	_bot = null
	Engine.time_scale = 1.0
	me.combat.block_released()
	me.invulnerable = true
	for id in ids:
		var a: Dictionary = world.animals.animals[id]
		if a.state != "dead":
			a.state = "idle"
			a.atk = ""

func _open_spot(c: Vector3, rad: float) -> Vector3:
	var p := _gp(c.x, c.z)
	var best_s := INF
	for gx in range(-8, 9):
		for gz in range(-8, 9):
			var x := c.x + gx * 7.0
			var z := c.z + gz * 7.0
			if world.tg.river_dist(x, z) < 25.0 or world.tg.in_settlement(x, z, 8.0) or not _clear_spot(Vector3(x, 0, z), rad):
				continue
			var sl := 0.0
			for o in [Vector2(-8, 0), Vector2(8, 0), Vector2(0, -10), Vector2(0, 10), Vector2.ZERO]:
				sl += world.tg.slope_at(x + o.x, z + o.y)
			if sl < best_s:
				best_s = sl
				p = _gp(x, z)
	world.chunks.force_load_around(p)
	return p

func _shot_duel() -> void:
	world.time_of_day = 12.5
	var p := _open_spot(Vector3(-60, 0, -40), 9.0)
	await _wait(0.3)
	await _fight("goblin", 3, "bronze_sword", p, 9.0, "Gerçek Zamanlı Dövüş", "Hafif kombo · basılı tut: ağır darbe")

func _shot_parry() -> void:
	world.time_of_day = 15.0
	var p := _open_spot(Vector3(40, 0, 60), 8.0)
	await _wait(0.3)
	await _fight("goblin", 1, "bronze_sword", p, 6.5, "Blokla · Savuştur · Karşı Vur",
		"Doğru anda blok: savuşturma ve ölümcül karşı darbe", 3.4, 1.9, 1.1, 4.5)

func _shot_bandits() -> void:
	world.time_of_day = 17.2
	var p := _open_spot(Vector3(-20, 0, 120), 9.0)
	world.animals.start_raid(p + Vector3(30, 0, 30), p, 2)
	await _wait(0.3)
	await _fight("bandit", 2, "bronze_sword", p, 7.0, "Haydutlar Gard Alır", "Ağır darbe gardı kırar")

func _shot_cyclops_fight() -> void:
	world.time_of_day = 16.0
	var p := _open_spot(Vector3(85, 0, -75), 12.0)
	await _wait(0.3)
	await _fight("cyclops", 1, "bronze_sword", p, 9.0, "Kırmızı Uyarı: Kaçın!",
		"Devlerin ağır darbeleri bloklanmaz — yuvarlan", 5.0, 2.6, 1.6)

func _shot_wolves_night() -> void:
	world.time_of_day = 21.3
	var p := _open_spot(Vector3(-20, 0, 20), 8.0)
	await _wait(0.3)
	await _fight("wolf", 3, "spear", p, 7.0, "Geceleri Kurtlar Avlanır", "Mızrağın menzili sürüyü uzak tutar")

func _shot_farm() -> void:
	world.time_of_day = 9.0
	var c := _village_c + Vector3(14, 0, 6)
	var sid := _build_now("field", c, 0.0)
	var s: Dictionary = world.structures[sid]
	var fp: Vector3 = s.p
	_place_player(fp + Vector3(0, 0, 2.9), 0.0)
	me.equip("")
	me.set_yaw(0.0)
	var orbit := _orbit(fp, 7.0, 3.4, 0.35, 1.25, 0.6, 7.6, 0.3)
	await _wait(0.3)
	_caption("Tarla Sür · Ek · Hasat Et", "Mevsimler döner; kışın toprak dinlenir", 7.2)
	me.visual.play_oneshot("plant", 1.3, 1.2)
	world.set_structure_state(sid, {"crop": "grain", "g": 0.05})
	await _wait(1.3)
	me.visual.play_oneshot("water", 1.3, 1.2)
	world.set_structure_state(sid, {"crop": "grain", "g": 0.1, "wet": true})
	await _wait(1.3)
	for g in [0.35, 0.7, 1.0]:
		world.time_of_day += 3.0
		world.set_structure_state(sid, {"crop": "grain", "g": g, "wet": true})
		await _wait(0.8)
	world.time_of_day = 15.0
	me.visual.play_oneshot("harvest", 1.3, 1.4)
	await _wait(1.0)
	world.set_structure_state(sid, {"crop": ""})
	Game.item_gained.emit("grain", 6)
	await _done(orbit)

func _shot_build() -> void:
	world.time_of_day = 15.5
	var c := _village_c
	var sid := _build_now("house", c + Vector3(-7, 0, -3), 0.3, true)
	var s: Dictionary = world.structures[sid]
	var hp: Vector3 = s.p
	_place_player(hp + Vector3(0.5, 0, 3.6), 0.0)
	me.equip("stone_axe")
	me.set_yaw(atan2(-(hp.x - me.global_position.x), -(hp.z - me.global_position.z)))
	var orbit := _orbit(hp, 10.0, 4.5, -0.9, 0.1, 1.5, 6.4, 0.3)
	await _wait(0.3)
	_caption("Köyünü Taş Taş Kur", "Önce temel, sonra emek · köylüler senin için çalışır", 6.0)
	var need := int(ItemDB.BUILDABLES.house.work)
	for i in need:
		me.visual.play_oneshot("chop", 1.5, 0.75)
		var st: Dictionary = s.state.duplicate()
		st.build = i + 1
		world.play_sfx_at("build", hp)
		world.set_structure_state(sid, st)
		await _wait(0.8)
	await _done(orbit)

func _shot_boss_fight() -> void:
	var cid := "kara"
	var spawn := Caves.boss_spot(cid) + Vector3(0, 0, 8.0)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.75, 0.55)
	fill.light_energy = 3.5
	fill.omni_range = 18.0
	world.add_child(fill)
	fill.global_position = spawn + Vector3(1.5, 4.0, 3.0)
	for id in world.animals.animals:
		var b: Dictionary = world.animals.animals[id]
		if b.t == "tepegoz":
			b.p = Caves.boss_spot(cid)
			world.animals.boss_roar(id)
	await _fight_at_boss(spawn)
	fill.queue_free()

func _fight_at_boss(spawn: Vector3) -> void:
	_build_pop()
	_place_player(spawn, 0.0)
	me.equip("bronze_sword")
	me.invulnerable = false
	var ids := []
	for id in world.animals.animals:
		var b: Dictionary = world.animals.animals[id]
		if b.t == "tepegoz":
			b.state = "charge"
			b.target = Game.my_id()
			b.timer = 30.0
			ids.append(id)
	_bot = load("res://scripts/dev/duel_bot.gd").new(me, world)
	add_child(_bot)
	_cam_on()
	_track(0.0, ids, 4.8, 2.2, 1.5, true)
	_caption("TEPEGÖZ", "Üç boss mağarası · son savaş", 5.0)
	var el := 0.0
	while el < 7.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		el += dt
		_track(dt, ids, 4.8, 2.2, 1.5)
		me.stats.health = maxf(me.stats.health, 60.0)
		me.stats.stamina = maxf(me.stats.stamina, 35.0)
	_bot.queue_free()
	_bot = null
	Engine.time_scale = 1.0
	me.invulnerable = true
