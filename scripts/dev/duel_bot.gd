extends Node
## Plays the local player's side of a fight (host only): reads the enemies'
## wind-ups like a player watching their tells, and answers with a parry, a
## dodge or a held block in turn; strikes back in the openings (riposte after
## a parry, combos into recovering enemies, a heavy now and then).
## Used by the promo reel and the --duel balance run.

var me: Player
var world: World
var stats := {"parry": 0, "block": 0, "dodge": 0, "hit_taken": 0, "strikes": 0, "kills": 0}
var _seen := {}
var _style := 0
var _release_at := -1.0
var _t := 0.0
var _next_atk := 0.0
var _heavy_n := 0
## Seconds at the start in which the bot only defends (reel: show a parry).
var hold_off := 0.0

func _init(p: Player, w: World) -> void:
	me = p
	world = w
	name = "DuelBot"
	me.combat.feedback.connect(_on_feedback)
	me.combat.landed.connect(func(r: String, _id: int): stats["r_" + (r if r != "" else "miss")] = stats.get("r_" + (r if r != "" else "miss"), 0) + 1)

func _on_feedback(text: String, _c: Color) -> void:
	if text == tr("Savuşturma!"):
		stats.parry += 1
	elif text == tr("Kaçındın"):
		stats.dodge += 1

func _physics_process(delta: float) -> void:
	_t += delta
	var cb := me.combat
	if _release_at > 0.0 and _t >= _release_at:
		_release_at = -1.0
		cb.block_released()
	var an: Animals = world.animals
	var my := Game.my_id()
	var threat := false
	var nearest := -1
	var nd := INF
	for id in an.animals:
		var a: Dictionary = an.animals[id]
		if a.state != "charge" or a.get("target", -1) != my:
			continue
		var d := Animals._flat_dist(a.p, me.global_position)
		if d < nd:
			nd = d
			nearest = id
		if a.get("atk", "") != "windup":
			continue
		threat = true
		var key := "%d:%d" % [id, int(a.get("swings", 0))]
		if _seen.has(key):
			continue
		var kind: String = a.get("atk_kind", "swing")
		var left: float = a.atk_t
		if kind != "swing":
			if left < 0.2:
				_seen[key] = true
				cb.dodge()
			continue
		match _style % 3:
			0:   # parry: guard at the last moment
				if left < 0.13:
					_seen[key] = true
					_style += 1
					cb.block_released()
					cb.block_pressed()
					_release_at = _t + 0.35
			1:   # dodge through it
				if left < 0.18:
					_seen[key] = true
					_style += 1
					cb.dodge()
			2:   # hold the guard
				if left < 0.45:
					_seen[key] = true
					_style += 1
					stats.block += 1
					cb.block_pressed()
					_release_at = _t + 0.75
	if nearest >= 0 and cb.lock_id < 0:
		cb.lock_id = nearest
	# Strike in the openings.
	if nearest < 0 or cb.state not in ["", "recover"] or _t < _next_atk:
		return
	if _t < hold_off and stats.parry == 0:
		return
	var a: Dictionary = an.animals[nearest]
	var reach := float(ItemDB.ITEMS.get(me.held, {}).get("reach", 1.6))
	if nd - float(Animals.TYPES[a.t].get("hit_r", 1.1)) * 0.75 > reach + 0.2:
		return
	var opening: bool = a.get("stag_t", 0.0) > 0.0 or a.get("atk", "") == "recover"
	if threat and not opening:
		return
	_heavy_n += 1
	if opening and a.get("stag_t", 0.0) > 0.8 and _heavy_n % 3 == 0:
		cb.attack_pressed()     # held: a heavy blow
		get_tree().create_timer(0.3).timeout.connect(cb.attack_released)
		_next_atk = _t + 0.9
	else:
		cb.attack_pressed()
		cb.attack_released()
		_next_atk = _t + 0.4
	stats.strikes += 1
