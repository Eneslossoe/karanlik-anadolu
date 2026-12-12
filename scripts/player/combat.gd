class_name PlayerCombat
extends Node
## Melee for the local player, in the spirit of Kingdom Come: Deliverance:
##   tap attack  -> light strike, up to a 3-hit combo (timing matters)
##   hold attack -> heavy strike: slow, costly, breaks guards, cleaves
##   hold block  -> guard: frontal blows cost stamina instead of health
##   block just before a blow lands -> parry ("Savuşturma"): the enemy reels
##                and your next strike is a riposte for big damage
##   dodge       -> roll with invulnerability frames
##   lock-on     -> camera and body follow one enemy
## The host decides what a strike hits (World.request_attack); enemy blows
## reach us through World.on_strike and are resolved here, where the input is.

signal feedback(text: String, color: Color)
signal landed(result: String, id: int)

const PARRY_WIN := 0.24          ## block pressed this long before the blow -> parry
const PARRY_REARM := 0.45        ## block released this recently: no parry (no spamming)
const HEAVY_HOLD := 0.26         ## attack held this long -> heavy strike
const DODGE_TIME := 0.62
const IFRAMES := Vector2(0.03, 0.42)
const LOCK_RANGE := 18.0

## Light combo: clip, windup (s until the blow), recovery after it, damage
## multiplier, stamina, forward step (m/s).
const LIGHT := [
	{"clip": "slash_a", "fist": "punch", "windup": 0.15, "recover": 0.34, "mult": 1.0, "stam": 10.0, "step": 1.6},
	{"clip": "slash_b", "fist": "hook", "windup": 0.18, "recover": 0.36, "mult": 1.15, "stam": 11.0, "step": 1.8},
	{"clip": "lunge", "fist": "punch", "windup": 0.30, "recover": 0.55, "mult": 1.45, "stam": 14.0, "step": 3.6},
]
const HEAVY := {"clip": "action", "fist": "hook", "windup": 0.42, "recover": 0.62, "mult": 2.3, "stam": 24.0, "step": 2.4}

var p: Player
## "" idle, "windup", "recover", "block", "dodge", "stagger", "shoot"
var state := ""
var _t := 0.0
var _atk: Dictionary = {}
var _kind := "light"
var _combo := 0
var _queued := false           ## a light strike asked for during recovery
var _press_t := -1.0           ## attack held since (s), -1 = not held
var _block_held := false
var _block_since := -10.0
var _block_released := -10.0
var _dodge_dir := Vector3.ZERO
var _stam_delay := 0.0
var _weak := false
var lock_id := -1
var last_hit_id := -1
var last_hit_t := 0.0
var _now := 0.0
var _chain_until := -1.0
var strikes := 0               ## strikes thrown (tests)
var last_result := ""
var last_kind := ""       ## a light strike before this continues the combo

func _init(player: Player) -> void:
	p = player
	name = "Combat"

# ------------------------------------------------------------------ input

func attack_pressed() -> void:
	if p.build_type != "":
		return
	if p.held == "bow":
		_shoot()
		return
	_press_t = 0.0

func attack_released() -> void:
	if _press_t < 0.0:
		return
	_press_t = -1.0
	_light()

func block_pressed() -> void:
	_block_held = true
	if state in ["", "recover"] or (state == "windup" and _t > 0.06 and _kind == "light"):
		# A block can cut a light wind-up short (feint), not a heavy one.
		_enter_block()

func block_released() -> void:
	_block_held = false
	if state == "block":
		state = ""
		_block_released = _now

func dodge() -> void:
	if state in ["windup", "dodge", "stagger"] or p.swimming or not p.is_on_floor():
		return
	if p.stats.stamina < 12.0:
		_text("Yorgunsun", Color(0.75, 0.8, 0.9))
		return
	_spend(20.0)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length() < 0.2:
		input = Vector2(0, 1)   # no direction: hop back
	_dodge_dir = (p.global_basis * Vector3(input.x, 0, input.y)).normalized()
	state = "dodge"
	_t = 0.0
	# The roll clip only rolls forward: turn the body into the roll.
	p.visual.rotation.y = atan2(-input.x, -input.y)
	_anim("roll", 1.9, DODGE_TIME + 0.1)
	Sfx.play("gather", -6.0)

func toggle_lock() -> void:
	if lock_id >= 0:
		lock_id = -1
		return
	lock_id = _pick_target(LOCK_RANGE, 0.35)
	if lock_id < 0:
		Game.toast("Yakında hedef yok.")

# ------------------------------------------------------------------ queries

func busy() -> bool:
	return state in ["windup", "recover", "dodge", "stagger"]

func blocking() -> bool:
	return state == "block"

func invulnerable() -> bool:
	return state == "dodge" and _t > IFRAMES.x and _t < IFRAMES.y

## Movement speed multiplier while fighting.
func move_mult() -> float:
	match state:
		"windup": return 0.25
		"recover": return 0.45
		"block": return 0.5
		"stagger": return 0.1
	return 1.0

## Stamina regeneration multiplier (none right after spending, slow in guard).
func regen_mult() -> float:
	if _stam_delay > 0.0:
		return 0.0
	return 0.35 if state == "block" else 1.0

## Velocity this frame that overrides walking (dodge roll, strike step), or null.
func forced_velocity() -> Variant:
	if state == "dodge":
		var k := 1.0 - _t / DODGE_TIME
		return _dodge_dir * lerpf(2.5, 8.0, k)
	if state == "windup" and not _atk.is_empty():
		return -p.global_basis.z * float(_atk.step) * (0.6 if lock_id >= 0 else 1.0)
	return null

# ------------------------------------------------------------------ simulation

func tick(delta: float) -> void:
	_now += delta
	_stam_delay = maxf(0.0, _stam_delay - delta)
	if _press_t >= 0.0:
		_press_t += delta
		if _press_t >= HEAVY_HOLD and state in ["", "block"]:
			_press_t = -1.0
			_start(HEAVY, "heavy")
		elif _press_t >= HEAVY_HOLD and state != "windup":
			_press_t = HEAVY_HOLD   # keep charging until we can swing
	_t += delta
	match state:
		"windup":
			_face_target(delta, 10.0)
			if _t >= float(_atk.windup):
				_strike()
		"recover":
			if _queued and _t >= float(_atk.recover) * 0.45:
				_queued = false
				_light()
			elif _t >= float(_atk.recover):
				state = ""
				_chain_until = _now + 0.3 if _kind == "light" else -1.0
				if _block_held:
					_enter_block()
		"dodge":
			if _t >= DODGE_TIME:
				state = ""
				p.visual.rotation.y = 0.0
				if _block_held:
					_enter_block()
		"stagger":
			if _t >= _atk.get("stun", 0.4):
				state = ""
				_atk = {}
				if _block_held:
					_enter_block()
		"shoot":
			if _t >= 0.75:
				state = ""
		"block":
			_face_target(delta, 6.0)
		"":
			_face_target(delta, 6.0)
	_update_lock()

func _light() -> void:
	if state == "windup" or (state == "recover" and _t < float(_atk.recover) * 0.45):
		_queued = true    # pressed early: chain when the recovery opens
		return
	if state != "" and state != "block" and state != "recover":
		return
	var chained := state == "recover" or (state == "" and _now < _chain_until)
	var i := _combo if chained else 0
	_start(LIGHT[mini(i, LIGHT.size() - 1)], "light")
	_combo = (i + 1) % LIGHT.size()

func _start(atk: Dictionary, kind: String) -> void:
	if p.swimming or p.build_type != "":
		return
	_weak = p.stats.stamina < float(atk.stam) * 0.5
	if _weak:
		_text("Yorgunsun", Color(0.75, 0.8, 0.9))
	_spend(float(atk.stam))
	_atk = atk
	_kind = kind
	state = "windup"
	_t = 0.0
	_queued = false
	if kind == "heavy":
		_combo = 0
	_soft_aim()
	var clip: String = atk.clip if p.held != "" else atk.fist
	var hold := float(atk.windup) + float(atk.recover) * 0.8
	var spd := p.visual.play_strike(clip, float(atk.windup), hold)
	_send_anim(clip, spd, hold)
	Sfx.play("slash" if p.held != "" else "swing", -4.0 if kind == "light" else 0.0)

func _strike() -> void:
	state = "recover"
	_t = 0.0
	strikes += 1
	last_kind = _kind
	if Game.world:
		var combo := (_combo - 1 + LIGHT.size()) % LIGHT.size() if _kind == "light" else 0
		Game.world._to_server("request_attack", [p.global_position + Vector3(0, 1.0, 0), -p.global_basis.z,
			p.held, _kind, combo, _weak])

func _enter_block() -> void:
	state = "block"
	_t = 0.0
	_atk = {}
	_block_since = _now
	p.visual.clear_oneshot()

func _shoot() -> void:
	if state != "":
		return
	state = "shoot"
	_t = 0.0
	p.play_action()
	_soft_aim()
	var origin := p.global_position + Vector3(0, 1.5, 0)
	var aim := p.cam.global_position - p.cam.global_basis.z * 120.0
	if lock_id >= 0 and Game.world.animals.animals.has(lock_id):
		aim = Game.world.animals.animals[lock_id].p + Vector3(0, 0.8, 0)
	else:
		var q := PhysicsRayQueryParameters3D.create(p.cam.global_position, aim)
		q.exclude = [p.get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			aim = hit.position
	Game.world._to_server("request_shoot", [origin, (aim - origin).normalized()])

func _spend(st: float) -> void:
	p.stats.stamina = maxf(0.0, p.stats.stamina - st)
	_stam_delay = 0.9

func stagger(t: float, clip := "hit", speed := 1.0) -> void:
	state = "stagger"
	_t = 0.0
	_atk = {"stun": t}
	_combo = 0
	_queued = false
	_press_t = -1.0
	p.visual.rotation.y = 0.0
	_anim(clip, speed, t)

## Plays a clip on our body and on everyone else's copy of it.
func _anim(clip: String, speed: float, hold := -1.0) -> void:
	p.visual.play_oneshot(clip, speed, hold)
	_send_anim(clip, speed, hold)

func _send_anim(clip: String, speed: float, hold: float) -> void:
	if Game.world:
		Game.world._to_server("request_player_anim", [clip, speed, hold])

# ------------------------------------------------------------------ hits

## The host says our strike connected (or not).
func on_result(result: String, id: int, hp_frac: float) -> void:
	last_result = result
	landed.emit(result, id)
	if id >= 0:
		last_hit_id = id
		last_hit_t = _now
		if Game.world:
			Game.world.animals.set_hp_frac(id, hp_frac)
	match result:
		"hit", "crit", "sneak", "guardbreak":
			p.visual.freeze(0.07 if result == "hit" else 0.12)
			p.shake(0.12 if result == "hit" else 0.28)
			if result == "crit":
				_text("Karşı darbe!", Color(1.0, 0.75, 0.3))
			elif result == "sneak":
				_text("Sinsi saldırı!", Color(0.8, 0.9, 1.0))
			elif result == "guardbreak":
				_text("Gardını kırdın!", Color(1.0, 0.85, 0.4))
		"blocked":
			# Our blow glanced off their guard: we reel for a moment.
			Sfx.play("block", -2.0)
			_text("Bloklandı", Color(0.85, 0.85, 0.85))
			stagger(0.42, "block_hit", 1.6)

## An enemy blow reaches us. kind: "swing", "heavy" (unblockable), "stomp"
## (area, unblockable). Returns what happened.
func receive(enemy_id: int, dmg: float, from: Vector3, kind: String, msg: String) -> String:
	if p.invulnerable:
		return "immune"
	if invulnerable():
		_text("Kaçındın", Color(0.75, 0.9, 1.0))
		return "dodged"
	var to := from - p.global_position
	to.y = 0.0
	var front := to.length() < 0.01 or (-p.global_basis.z).dot(to.normalized()) > 0.3
	var was_blocking := state == "block"
	if state == "block" and front and kind == "swing":
		var parry := _now - _block_since <= PARRY_WIN and _block_since - _block_released > PARRY_REARM
		if parry:
			Sfx.play("parry", 2.0)
			_text("Savuşturma!", Color(1.0, 0.86, 0.35))
			p.stats.stamina = minf(100.0, p.stats.stamina + 12.0)
			p.visual.freeze(0.1)
			p.shake(0.15)
			_anim("block_hit", 1.3, 0.35)
			_spark(from)
			Game.world._to_server("request_parry", [enemy_id])
			if lock_id < 0:
				lock_id = enemy_id
			return "parry"
		p.stats.stamina -= dmg * 1.15
		_stam_delay = 0.9
		Sfx.play("block")
		_spark(from)
		if p.stats.stamina <= 0.0:
			p.stats.stamina = 0.0
			_text("Gardın kırıldı!", Color(1.0, 0.45, 0.35))
			p.damage(dmg * 0.5, msg, false)
			stagger(1.0, "guard_break", 1.0)
			return "guardbroken"
		p.damage(dmg * 0.12, "", false)
		_anim("block_hit", 1.6, 0.3)
		p.velocity -= to.normalized() * 2.0
		return "blocked"
	p.damage(dmg, msg, false)
	if p.stats.health <= 0.0:
		return "hit"
	if kind == "stomp" or dmg >= 26.0:
		stagger(1.15, "knockback", 1.0)
		p.velocity -= to.normalized() * 5.0
	else:
		stagger(0.38, "hit", 1.2)
	if was_blocking and kind != "swing":
		_text("Bu darbe bloklanmaz — kaçın!", Color(1.0, 0.5, 0.4))
	return "hit"

func _spark(from: Vector3) -> void:
	if Game.world:
		var at := p.global_position.lerp(from, 0.35) + Vector3(0, 1.3, 0)
		Fx.burst(Game.world, at, Color(1.0, 0.85, 0.45), 14, 0.05, 4.0)

func _text(t: String, c: Color) -> void:
	feedback.emit(tr(t), c)
	if Game.world and Game.world.hud and Game.world.hud.has_method("combat_text"):
		Game.world.hud.combat_text(tr(t), c)

# ------------------------------------------------------------------ targeting

## Best enemy in front of the camera within `range` (cone: min dot).
func _pick_target(range: float, min_dot: float) -> int:
	if Game.world == null:
		return -1
	var an: Animals = Game.world.animals
	var fwd := -p.cam.global_basis.z if p.cam else -p.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best := -1
	var bs := INF
	for id in an.animals:
		var a: Dictionary = an.animals[id]
		if a.state == "dead" or not an.nodes.has(id) or not (an.nodes[id] as Node3D).visible:
			continue
		var to: Vector3 = a.p - p.global_position
		to.y = 0.0
		var d := to.length()
		if d > range or d < 0.01:
			continue
		var dot := fwd.dot(to / d)
		if dot < min_dot:
			continue
		var hostile := 0.0 if Animals.TYPES[a.t].get("aggressive", false) else 4.0
		var s := d * (2.0 - dot) + hostile
		if s < bs:
			bs = s
			best = id
	return best

## Light magnetism: a strike without lock-on turns towards a close enemy.
func _soft_aim() -> void:
	if lock_id >= 0:
		return
	var id := _pick_target(3.6, 0.45)
	if id >= 0:
		var to: Vector3 = Game.world.animals.animals[id].p - p.global_position
		p.set_yaw(atan2(-to.x, -to.z))

func _face_target(delta: float, rate: float) -> void:
	if lock_id < 0 or Game.world == null or not Game.world.animals.animals.has(lock_id):
		return
	var to: Vector3 = Game.world.animals.animals[lock_id].p - p.global_position
	if Vector2(to.x, to.z).length() < 0.3:
		return
	p.turn_towards(atan2(-to.x, -to.z), rate * delta)

func _update_lock() -> void:
	if lock_id < 0 or Game.world == null:
		return
	var an: Animals = Game.world.animals
	if not an.animals.has(lock_id) or an.animals[lock_id].state == "dead" \
			or an.animals[lock_id].p.distance_to(p.global_position) > LOCK_RANGE + 6.0:
		lock_id = -1

## The enemy the HUD shows a health bar for (locked, else last struck).
func focus_id() -> int:
	if lock_id >= 0:
		return lock_id
	if last_hit_id >= 0 and _now - last_hit_t < 4.0:
		return last_hit_id
	return -1
