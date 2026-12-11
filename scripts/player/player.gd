class_name Player
extends CharacterBody3D
## Player controller. The owning peer simulates movement and survival stats;
## other peers see an interpolated copy fed by World.player_state().

const WALK := 3.4
const SPRINT := 6.2
const JUMP := 4.6
const GRAVITY := 9.8
const SEND_RATE := 1.0 / 20.0
const TPP_LEN := 3.2

var peer_id := 1
var display_name := ""
var background := "gatherer"
var is_local := false

var stats := {"health": 100.0, "hunger": 80.0, "thirst": 75.0, "stamina": 100.0}
var spawn_point := Vector3.ZERO
var tpp := false

var head: Node3D
var arm: SpringArm3D
var cam: Camera3D
var visual: CharacterModel
var nameplate: Label3D

var _yaw := 0.0
var _pitch := 0.0
var _send_t := 0.0
var _stats_t := 0.0
var _air_vy := 0.0
var _action_t := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_anim := Vector3.ZERO
var _has_net := false
var _look_target: Object = null

# Build mode.
var build_type := ""
var _ghost: Node3D
var _ghost_rot := 0.0
var _ghost_ok := false
var _ghost_pos := Vector3.ZERO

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
	if event.is_action_pressed("toggle_camera"):
		_set_view(not tpp)
	elif event.is_action_pressed("interact") or (event.is_action_pressed("primary") and build_type == ""):
		if build_type != "":
			confirm_build()
		else:
			interact()
	elif event.is_action_pressed("primary") and build_type != "":
		confirm_build()
	elif event.is_action_pressed("rotate_build") and build_type != "":
		_ghost_rot += PI / 8.0
	elif event.is_action_pressed("secondary") and build_type != "":
		cancel_build()

func add_look(d: Vector2) -> void:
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
	var sprinting: bool = Input.is_action_pressed("sprint") and input.y < -0.2 and stats.stamina > 5.0 \
		and not Game.ui_blocking
	var speed := SPRINT if sprinting else WALK
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	if dir.length() > 1.0:
		dir = dir.normalized()
	var accel := 10.0 if is_on_floor() else 2.5
	velocity.x = lerpf(velocity.x, dir.x * speed, accel * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, accel * delta)
	if is_on_floor():
		if _air_vy < -11.0:
			damage((-_air_vy - 11.0) * 8.0, "Düşerek yaralandın.")
		_air_vy = 0.0
		if Input.is_action_just_pressed("jump") and not Game.ui_blocking and stats.stamina > 8.0:
			velocity.y = JUMP
			stats.stamina -= 8.0
	else:
		velocity.y -= GRAVITY * delta
		_air_vy = minf(_air_vy, velocity.y)
	# Wading slows you down.
	if global_position.y < TerrainGen.WATER - 0.3:
		velocity.x *= 0.6
		velocity.z *= 0.6
	move_and_slide()
	if global_position.y < -30.0:
		_respawn()
	_survival(delta, sprinting and dir.length() > 0.1)
	_action_t = maxf(0.0, _action_t - delta)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	visual.animate(delta, hspeed, is_on_floor(), _action_t)
	_update_target()
	if build_type != "":
		_update_ghost()
	_send_t -= delta
	if _send_t <= 0.0 and Game.world:
		_send_t = SEND_RATE
		Game.world.send_my_state(global_position, _yaw, _pitch, Vector3(hspeed, 1.0 if is_on_floor() else 0.0, _action_t))
	_stats_t -= delta
	if _stats_t <= 0.0 and Game.world and not Game.is_server():
		_stats_t = 3.0
		Game.world.report_stats.rpc_id(1, stats)

func _survival(delta: float, sprinting: bool) -> void:
	var mult := 1.6 if sprinting else 1.0
	stats.hunger = maxf(0.0, stats.hunger - 0.0417 * mult * delta)
	stats.thirst = maxf(0.0, stats.thirst - 0.0667 * mult * delta)
	if sprinting:
		stats.stamina = maxf(0.0, stats.stamina - 16.0 * delta)
	else:
		stats.stamina = minf(100.0, stats.stamina + 12.0 * delta)
	if stats.hunger <= 0.0 or stats.thirst <= 0.0:
		damage(0.4 * delta, "")
	elif stats.hunger > 50.0 and stats.thirst > 50.0:
		var regen := 0.25
		if Game.world and Game.world.near_lit_fire(global_position):
			regen *= 2.0
		stats.health = minf(100.0, stats.health + regen * delta)

func damage(amount: float, msg: String) -> void:
	stats.health -= amount
	if msg != "":
		Game.toast(msg)
		visual.play_oneshot("hit")
	if stats.health <= 0.0:
		_respawn()

func _respawn() -> void:
	Game.toast("Bayıldın... Doğma noktasında uyandın.")
	global_position = spawn_point + Vector3(0, 0.5, 0)
	velocity = Vector3.ZERO
	visual.play_oneshot("getup")
	stats.health = 60.0
	stats.hunger = maxf(stats.hunger, 40.0)
	stats.thirst = maxf(stats.thirst, 40.0)

func eat(food: float, water: float) -> void:
	stats.hunger = minf(100.0, stats.hunger + food)
	stats.thirst = minf(100.0, stats.thirst + water)

func drink(amount: float) -> void:
	stats.thirst = minf(100.0, stats.thirst + amount)
	Game.toast("Su içtin.")

func play_action() -> void:
	_action_t = 0.45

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
		return "%s — Yerleştir [E/Sol tık]  Döndür [R]  İptal [Sağ tık]\nGerekli: %s" % [b.name, ItemDB.cost_text(b.cost)]
	if _look_target == self:
		return "Nehir — Su iç / Tulum doldur [E]"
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
	_ghost = AssetLibrary.instance(ItemDB.BUILDABLES[type].model)
	get_parent().add_child(_ghost)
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
	p.y = w.tg.height_at(p.x, p.z)
	_ghost_pos = p
	_ghost.global_transform = Transform3D(Basis(Vector3.UP, _yaw + _ghost_rot), p)
	var inv: Inventory = w.my_inventory()
	_ghost_ok = w.build_blocker(build_type, p) == "" and inv != null and inv.has_all(ItemDB.BUILDABLES[build_type].cost)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if _ghost_ok else Color(1.0, 0.25, 0.2, 0.4)
	for gi in _ghost.find_children("*", "GeometryInstance3D", true, false):
		gi.material_override = m
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l in _ghost.find_children("*", "Light3D", true, false):
		l.visible = false

func confirm_build() -> void:
	if build_type == "":
		return
	var w: World = Game.world
	var reason := w.build_blocker(build_type, _ghost_pos)
	if reason != "":
		Game.toast(reason)
		return
	if not w.my_inventory().has_all(ItemDB.BUILDABLES[build_type].cost):
		Game.toast("Malzeme yetersiz: %s" % ItemDB.cost_text(ItemDB.BUILDABLES[build_type].cost))
		return
	w._to_server("request_build", [build_type, _ghost_pos, _yaw + _ghost_rot])
	play_action()
	cancel_build()

# ------------------------------------------------------------------ remote

func net_update(pos: Vector3, yaw: float, _pitch_v: float, anim: Vector3) -> void:
	_net_pos = pos
	_net_yaw = yaw
	_net_anim = anim
	if not _has_net:
		_has_net = true
		global_position = pos
		rotation.y = yaw

func _remote_update(delta: float) -> void:
	if not _has_net:
		return
	var d := global_position.distance_to(_net_pos)
	if d > 8.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, clampf(delta * 12.0, 0.0, 1.0))
	visual.animate(delta, _net_anim.x, _net_anim.y > 0.5, _net_anim.z)
