class_name Player
extends CharacterBody3D
## Player controller. The owning peer simulates movement and survival stats;
## other peers see an interpolated copy fed by World.player_state().

const WALK := 3.4
const CROUCH := 1.7
const SPRINT := 6.2
const JUMP := 4.6
const GRAVITY := 9.8
const SEND_RATE := 1.0 / 20.0
const TPP_LEN := 3.2

var peer_id := 1
var display_name := ""
var background := "gatherer"
var look := "m"
var held := ""          ## item id shown in the right hand
var equip_pref := ""    ## item chosen from the hotbar ("" = automatic)
var crouching := false
var is_local := false

var stats := {"health": 100.0, "hunger": 80.0, "thirst": 75.0, "stamina": 100.0}
var spawn_point := Vector3.ZERO
var tpp := false

var head: Node3D
var arm: SpringArm3D
var cam: Camera3D
var visual: CharacterModel
var nameplate: Label3D
var combat: PlayerCombat

var _yaw := 0.0
var _pitch := 0.0
var _send_t := 0.0
var _stats_t := 0.0
var _air_vy := 0.0
## Swimming: deep water floats you at the surface instead of walking the bed.
var swimming := false
var _drown_t := 0.0
const SWIM_DEPTH := 0.98     # feet this far below the surface -> swim
const FLOAT_DEPTH := 1.05    # where the feet float (head just above water)
var _action_t := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_anim := Vector4.ZERO
var _has_net := false
var _look_target: Object = null
var _step_d := 0.0
var _was_floor := true

# Build mode.
var build_type := ""
var _ghost: Node3D
var _ghost_rot := 0.0
var _ghost_ok := false
var _ghost_pos := Vector3.ZERO
var _ghost_final_rot := 0.0
var _ghost_shown_ok := -1

func _ready() -> void:
	is_local = peer_id == Game.my_id()
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	visual = CharacterModel.new()
	visual.outfit = background
	visual.look = look
	visual.hair_seed = display_name
	add_child(visual)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	add_child(head)
	if is_local:
		Game.local_player = self
		spawn_point = global_position if spawn_point == Vector3.ZERO else spawn_point
		arm = SpringArm3D.new()
		arm.collision_mask = 1
		arm.margin = 0.2
		arm.add_excluded_object(get_rid())
		head.add_child(arm)
		cam = Camera3D.new()
		cam.fov = 75.0
		cam.near = 0.05
		cam.far = 1500.0
		arm.add_child(cam)
		cam.current = true
		_set_view(false)
		combat = PlayerCombat.new(self)
		add_child(combat)
	else:
		nameplate = Label3D.new()
		nameplate.text = display_name
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate.position.y = 2.15
		nameplate.font_size = 48
		nameplate.pixel_size = 0.004
		nameplate.outline_size = 12
		nameplate.no_depth_test = true
		add_child(nameplate)
		_net_pos = global_position

func _enter_tree() -> void:
	if spawn_point == Vector3.ZERO:
		call_deferred("_init_spawn")

func _init_spawn() -> void:
	if spawn_point == Vector3.ZERO:
		spawn_point = global_position

func _set_view(third: bool) -> void:
	tpp = third
	arm.spring_length = TPP_LEN if tpp else 0.0
	arm.position = Vector3(0.45, 0.15, 0) if tpp else Vector3(0, 0, -0.08)
	visual.set_first_person(not tpp)

# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look(event.relative * Settings.mouse_sensitivity)
	if Game.ui_blocking:
		return
	# Touch screens also emit emulated mouse clicks: the touch layer handles taps.
	if event is InputEventMouseButton and Settings.use_touch_ui():
		return
	if event.is_action_pressed("toggle_camera"):
		_set_view(not tpp)
	elif event.is_action_pressed("interact"):
		if build_type != "":
			confirm_build()
		else:
			interact()
	elif event.is_action_pressed("primary"):
		# Left click: place in build mode, work a resource you look at
		# (tree, rock, bush), otherwise fight.
		if build_type != "":
			confirm_build()
		elif _look_target is Interactable and _look_target.kind == "resource":
			interact()
		else:
			_lmb_attack = true
			combat.attack_pressed()
	elif event.is_action_released("primary") and _lmb_attack:
		_lmb_attack = false
		combat.attack_released()
	elif event.is_action_pressed("rotate_build") and build_type != "":
		_ghost_rot += PI / 8.0
	elif event.is_action_pressed("secondary") and build_type != "":
		cancel_build()
	elif event.is_action_pressed("secondary") or event.is_action_pressed("block"):
		combat.block_pressed()
	elif event.is_action_released("secondary") or event.is_action_released("block"):
		combat.block_released()
	elif event.is_action_pressed("dodge"):
		combat.dodge()
	elif event.is_action_pressed("lock_on") or (event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_MIDDLE):
		combat.toggle_lock()
	elif event.is_action_pressed("crouch"):
		crouching = not crouching
	elif event.is_action_pressed("attack"):
		combat.attack_pressed()
	elif event.is_action_released("attack"):
		combat.attack_released()

var _lmb_attack := false

func set_yaw(y: float) -> void:
	_yaw = y
	rotation.y = y

## Turns body and camera towards `y` by at most `step` radians.
func turn_towards(y: float, step: float) -> void:
	var diff := wrapf(y - _yaw, -PI, PI)
	_yaw += clampf(diff, -step, step)
	rotation.y = _yaw

func add_look(d: Vector2) -> void:
	if Settings.invert_y:
		d.y = -d.y
	_yaw -= d.x
	_pitch = clampf(_pitch - d.y, -1.45, 1.35)

# ------------------------------------------------------------------ simulation

func _physics_process(delta: float) -> void:
	if not is_local:
		_remote_update(delta)
		return
	rotation.y = _yaw
	head.rotation.x = _pitch
	var input := Vector2.ZERO
	if not Game.ui_blocking:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	combat.tick(delta)
	var sprinting: bool = Input.is_action_pressed("sprint") and input.y < -0.2 and stats.stamina > 5.0 \
		and not Game.ui_blocking and combat.move_mult() >= 1.0
	if sprinting:
		crouching = false
	var speed := SPRINT if sprinting else (CROUCH if crouching else WALK)
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	if dir.length() > 1.0:
		dir = dir.normalized()
	var depth := _water_depth()
	swimming = depth > (SWIM_DEPTH - 0.15 if swimming else SWIM_DEPTH)
	if swimming:
		speed = 2.4 if sprinting else 1.7
		crouching = false
	speed *= combat.move_mult()
	var accel := 10.0 if is_on_floor() or swimming else 2.5
	var forced: Variant = combat.forced_velocity()
	if forced != null:
		velocity.x = (forced as Vector3).x
		velocity.z = (forced as Vector3).z
	else:
		velocity.x = lerpf(velocity.x, dir.x * speed, accel * delta)
		velocity.z = lerpf(velocity.z, dir.z * speed, accel * delta)
	if swimming:
		# Buoyancy: ease toward floating depth, bob a little, no fall damage.
		var target := TerrainGen.WATER - FLOAT_DEPTH + sin(Time.get_ticks_msec() * 0.003) * 0.04
		velocity.y = clampf((target - global_position.y) * 4.0, -2.5, 2.0)
		_air_vy = 0.0
		if Input.is_action_pressed("jump") and not Game.ui_blocking:
			velocity.y = 1.2
	elif is_on_floor():
		if _air_vy < -11.0:
			damage((-_air_vy - 11.0) * 8.0, "Düşerek yaralandın.")
		_air_vy = 0.0
		if Input.is_action_just_pressed("jump") and not Game.ui_blocking and stats.stamina > 8.0 \
				and not combat.busy():
			velocity.y = JUMP
			stats.stamina -= 8.0
			Sfx.play("jump", -8.0)
	else:
		velocity.y -= GRAVITY * delta
		_air_vy = minf(_air_vy, velocity.y)
	# Wading slows you down.
	if not swimming and depth > 0.3:
		velocity.x *= 0.6
		velocity.z *= 0.6
	move_and_slide()
	if global_position.y < -30.0:
		_respawn()
	_survival(delta, sprinting and dir.length() > 0.1)
	_action_t = maxf(0.0, _action_t - delta)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	_footsteps(hspeed * delta, true)
	var in_water := swimming
	visual.animate(delta, hspeed, is_on_floor(), _action_t, in_water, crouching, combat.blocking())
	_update_held()
	_update_target()
	if build_type != "":
		_update_ghost()
	_send_t -= delta
	if _send_t <= 0.0 and Game.world:
		_send_t = SEND_RATE
		Game.world.send_my_state(global_position, _yaw, _pitch, Vector4(hspeed,
				(1.0 if is_on_floor() else 0.0) + (2.0 if crouching else 0.0) + (4.0 if in_water else 0.0)
				+ (8.0 if combat.blocking() else 0.0),
				_action_t, HELD_IDS.find(held)))
	_stats_t -= delta
	if _stats_t <= 0.0 and Game.world and not Game.is_server():
		_stats_t = 3.0
		Game.world.report_stats.rpc_id(1, stats)

## How far the feet are below the river surface (0 on land; only the river holds water).
func _water_depth() -> float:
	if Game.world == null or Game.world.tg.river_dist(global_position.x, global_position.z) > 14.0:
		return 0.0
	return maxf(0.0, TerrainGen.WATER - global_position.y)

func _in_river(depth: float) -> bool:
	return _water_depth() > depth

func _survival(delta: float, sprinting: bool) -> void:
	var mult := (1.6 if sprinting else 1.0) * Settings.needs_mult()
	# Cold nights burn food faster away from a fire.
	if Game.world and (Game.world.time_of_day < 5.5 or Game.world.time_of_day > 20.5) \
			and not Game.world.near_lit_fire(global_position):
		mult *= 1.25
	stats.hunger = maxf(0.0, stats.hunger - 0.0417 * mult * delta)
	stats.thirst = maxf(0.0, stats.thirst - 0.0667 * mult * delta)
	if swimming:
		# Swimming tires you; out of stamina you start to drown.
		stats.stamina = maxf(0.0, stats.stamina - (9.0 if sprinting else 4.0) * delta)
		if stats.stamina <= 0.0:
			damage(6.0 * delta, "")
			_drown_t -= delta
			if _drown_t <= 0.0:
				_drown_t = 4.0
				Game.toast("Boğuluyorsun! Kıyıya çık.")
	elif sprinting:
		stats.stamina = maxf(0.0, stats.stamina - 16.0 * delta)
	else:
		stats.stamina = minf(100.0, stats.stamina + 14.0 * delta * (combat.regen_mult() if combat else 1.0))
	if stats.hunger <= 0.0 or stats.thirst <= 0.0:
		damage(0.4 * delta, "")
	elif stats.hunger > 50.0 and stats.thirst > 50.0:
		var regen: float = [0.3, 0.18, 0.1][Settings.difficulty]
		if Game.world and Game.world.near_lit_fire(global_position):
			regen *= 2.0
		stats.health = minf(100.0, stats.health + regen * delta)

var invulnerable := false     ## promo reel / tools only

## `react`: play the flinch here (combat plays its own reactions).
## In a fight (`react` false) the blow speaks for itself: no feed message;
## `msg` is still the cause shown if it kills you.
func damage(amount: float, msg: String, react := true) -> void:
	if invulnerable:
		return
	if msg != "" or not react:
		var inv: Inventory = Game.world.my_inventory() if Game.world else null
		if inv and inv.count("leather_armor") > 0:
			amount *= 1.0 - float(ItemDB.ITEMS.leather_armor.armor)
	stats.health -= amount
	if amount > 15.0:
		shake(minf(amount / 60.0, 0.6))
	if msg != "":
		if react:
			Game.toast(msg)
			visual.play_oneshot("hit")
		Sfx.play("hurt")
	if stats.health <= 0.0:
		_respawn(msg)

func _respawn(cause := "") -> void:
	Game.player_down.emit(cause)
	if combat:
		combat.lock_id = -1
		combat.state = ""
		visual.rotation.y = 0.0
	global_position = spawn_point + Vector3(0, 0.5, 0)
	velocity = Vector3.ZERO
	visual.play_oneshot("getup")
	stats.health = 60.0
	stats.hunger = maxf(stats.hunger, 40.0)
	stats.thirst = maxf(stats.thirst, 40.0)

## Moves the local player (cave entrances). Remote peers follow via state sync.
func teleport(p: Vector3, yaw: float) -> void:
	global_position = p
	velocity = Vector3.ZERO
	_yaw = yaw
	rotation.y = yaw
	_air_vy = 0.0
	swimming = false

func eat(food: float, water: float) -> void:
	stats.hunger = minf(100.0, stats.hunger + food)
	stats.thirst = minf(100.0, stats.thirst + water)

func drink(amount: float) -> void:
	stats.thirst = minf(100.0, stats.thirst + amount)
	Game.toast("Su içtin.")
	Sfx.play("drink")

## Work swing. With a clip name (chop, harvest, plant...) the matching work
## animation plays here and on the other players' screens.
func play_action(clip := "") -> void:
	if clip != "" and combat and visual and not combat.busy():
		combat._anim(clip, 1.5, 0.75)
		return
	_action_t = 0.45

## Footstep sounds by distance travelled; stone in the village and on slopes.
func _footsteps(dist: float, on_floor: bool) -> void:
	if not on_floor:
		_was_floor = false
		return
	if not _was_floor:
		_was_floor = true
		if is_local:
			Sfx.play("land", -10.0)
	_step_d += dist
	var stride := 1.0 if crouching else 1.9
	if _step_d < stride:
		return
	_step_d = 0.0
	var w = Game.world
	if w == null:
		return
	var p := global_position
	var stone: bool = w.tg.in_settlement(p.x, p.z) or w.tg.slope_at(p.x, p.z) > 0.5
	var id := "step_stone" if stone else "step_grass"
	var db := -14.0 if crouching else -8.0
	if is_local:
		Sfx.play(id, db)
	else:
		Sfx.play_at(id, p, db + 4.0)

## Better tools first: the automatic choice takes the first one carried.
const HELD_IDS := ["bronze_axe", "stone_axe", "bronze_pick", "stone_pick", "bronze_sword", "bronze_spear", "spear",
	"knife", "bow", "hammer"]

## Shows the tool that fits what you are looking at (axe for trees, pick for
## rock), otherwise the best weapon you carry.
func _update_held() -> void:
	var inv: Inventory = Game.world.my_inventory() if Game.world else null
	var want := ""
	if inv:
		var tool := ""
		if _look_target is Interactable and _look_target.kind == "resource":
			tool = Game.world.RES_TYPES[Game.world.resources[_look_target.ref].t].get("tool", "")
		elif _look_target is Interactable and _look_target.kind == "structure":
			var st: Dictionary = Game.world.structures.get(_look_target.ref, {})
			if not st.is_empty() and ItemDB.BUILDABLES[st.t].has("work") and not Quests.complete(st):
				tool = "hammer"
		if equip_pref != "" and inv.count(equip_pref) == 0:
			equip_pref = ""
		for id in HELD_IDS:
			if inv.count(id) > 0 and (tool == "" or ItemDB.ITEMS[id].get("tool", "") == tool):
				want = id
				if tool != "" or id in ["bronze_sword", "bronze_spear", "spear", "knife"]:
					break
		# The hotbar choice wins unless a resource needs a different tool.
		if equip_pref != "" and (tool == "" or ItemDB.ITEMS[equip_pref].get("tool", "") == tool \
				or not ItemDB.ITEMS.get(want, {}).has("tool")):
			want = equip_pref
	held = want
	visual.hold(held)

func equip(id: String) -> void:
	equip_pref = id
	_update_held()

## A quick light strike (or a bow shot). Fighting itself lives in PlayerCombat.
func attack() -> void:
	combat.attack_pressed()
	combat.attack_released()

# ------------------------------------------------------------------ interaction

func _ray(dist: float) -> Dictionary:
	var from := cam.global_position
	var to := from - cam.global_basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _update_target() -> void:
	_look_target = null
	var hit := _ray(3.2 + (arm.spring_length if tpp else 0.0))
	if hit.is_empty():
		return
	if hit.position.distance_to(global_position + Vector3(0, 1.0, 0)) > 3.6:
		return
	if hit.collider is Interactable:
		_look_target = hit.collider
	elif Game.world and Game.world.near_water(hit.position):
		_look_target = self  # water

func target_prompt() -> String:
	if build_type != "":
		var b: Dictionary = ItemDB.BUILDABLES[build_type]
		if Settings.use_touch_ui():
			return tr("%s — Yerleştir [Etkileşim]  Döndür [Döndür]\nGerekli: %s") % [tr(b.name), ItemDB.cost_text(b.cost)]
		return tr("%s — Yerleştir [%s/Sol tık]  Döndür [%s]  İptal [Sağ tık]\nGerekli: %s") % [tr(b.name),
			Settings.key_text("interact").split(" ")[0], Settings.key_text("rotate_build").split(" ")[0], ItemDB.cost_text(b.cost)]
	if _look_target == self:
		return tr("Nehir — Su iç / Tulum doldur [E]").replace("[E]", "[%s]" % Settings.key_text("interact").split(" ")[0])
	if _look_target and is_instance_valid(_look_target):
		return _look_target.get_prompt()
	return ""

func interact() -> void:
	if _look_target == self:
		Game.world.drink_water()
	elif _look_target and is_instance_valid(_look_target):
		_look_target.interact()

# ------------------------------------------------------------------ building

func start_build(type: String) -> void:
	cancel_build()
	build_type = type
	_ghost = Buildings.make_model(type)
	get_parent().add_child(_ghost)
	for l in _ghost.find_children("*", "Light3D", true, false):
		l.visible = false
	for gi in _ghost.find_children("*", "GeometryInstance3D", true, false):
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_shown_ok = -1
	_update_ghost()

func cancel_build() -> void:
	build_type = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null

func _update_ghost() -> void:
	var w: World = Game.world
	var fwd := -global_basis.z
	var p := global_position + fwd * 3.2
	var hit := _ray(7.0)
	if not hit.is_empty() and hit.position.distance_to(global_position) < 7.0:
		p = hit.position
	var sn: Array = Buildings.snap(w.structures, build_type, p, _yaw + _ghost_rot)
	p = sn[0]
	_ghost_final_rot = sn[1]
	p.y = Buildings.fit(w.tg, build_type, p, _ghost_final_rot).x
	_ghost_pos = p
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, _ghost_final_rot), p)
	var inv: Inventory = w.my_inventory()
	_ghost_ok = w.build_blocker(build_type, p, _ghost_final_rot) == "" and inv != null \
		and (ItemDB.BUILDABLES[build_type].has("work") or inv.has_all(ItemDB.BUILDABLES[build_type].cost))
	if int(_ghost_ok) == _ghost_shown_ok:
		return
	_ghost_shown_ok = int(_ghost_ok)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if _ghost_ok else Color(1.0, 0.25, 0.2, 0.4)
	for gi in _ghost.find_children("*", "GeometryInstance3D", true, false):
		gi.material_override = m

func confirm_build() -> void:
	if build_type == "":
		return
	var w: World = Game.world
	var reason := w.build_blocker(build_type, _ghost_pos, _ghost_final_rot)
	if reason != "":
		Game.toast(reason)
		return
	if not ItemDB.BUILDABLES[build_type].has("work") and not w.my_inventory().has_all(ItemDB.BUILDABLES[build_type].cost):
		Game.toast("Malzeme yetersiz: %s", [ItemDB.cost_text(ItemDB.BUILDABLES[build_type].cost)])
		return
	w._to_server("request_build", [build_type, _ghost_pos, _ghost_final_rot])
	play_action()
	cancel_build()

# ------------------------------------------------------------------ remote

func net_update(pos: Vector3, yaw: float, _pitch_v: float, anim: Vector4) -> void:
	_net_pos = pos
	_net_yaw = yaw
	_net_anim = anim
	if not _has_net:
		_has_net = true
		global_position = pos
		rotation.y = yaw

## Keeps the camera out of the river: the spring arm can dip under the surface
## when swimming or wading (there is no underwater rendering).
var _shake := 0.0

## Camera shake (boss stomps, big hits). Strength in metres, fades out.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func _process(delta: float) -> void:
	if not is_local or cam == null or Game.world == null:
		return
	if _shake > 0.001 and Settings.current().get("shake", true):
		cam.h_offset = randf_range(-_shake, _shake) * 0.4
		cam.v_offset = randf_range(-_shake, _shake) * 0.4
		_shake = move_toward(_shake, 0.0, delta * 1.2)
	elif cam.h_offset != 0.0 or cam.v_offset != 0.0:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		_shake = 0.0
	var g := cam.global_position
	if Game.world.tg.river_dist(g.x, g.z) < 18.0 and g.y < TerrainGen.WATER + 0.25:
		cam.global_position.y = TerrainGen.WATER + 0.25

func _remote_update(delta: float) -> void:
	if not _has_net:
		return
	var d := global_position.distance_to(_net_pos)
	if d > 8.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, clampf(delta * 12.0, 0.0, 1.0))
	_footsteps(_net_anim.x * delta, int(_net_anim.y) & 1 != 0)
	var flags := int(_net_anim.y)
	visual.animate(delta, _net_anim.x, flags & 1 != 0, _net_anim.z, flags & 4 != 0, flags & 2 != 0, flags & 8 != 0)
	var hi := int(_net_anim.w)
	visual.hold(HELD_IDS[hi] if hi >= 0 and hi < HELD_IDS.size() else "")
