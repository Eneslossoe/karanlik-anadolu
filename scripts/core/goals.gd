class_name Goals
extends RefCounted
## Survival guide: an ordered list of goals that teach the game loop.
## Progress is per world and per machine (user://goals.cfg). A goal counts as
## done once its condition was met; it never un-completes.

signal completed(title: String)

## [id, title, condition]. Conditions: {"item": id, "n": count} (owned now or
## gained in total), {"items": {id: n}} (owned now), {"build": type} (placed),
## {"built": type} (construction finished), {"villagers": n}, {"working": n}.
const LIST := [
	["wood", "Odun topla", {"item": "wood", "n": 5}],
	["stone", "Taş topla", {"item": "stone", "n": 5}],
	["axe", "Taş balta yap", {"item": "stone_axe", "n": 1}],
	["hammer", "Çekiç yap (inşaat aleti)", {"item": "hammer", "n": 1}],
	["fire", "Kamp ateşi kur", {"build": "campfire"}],
	["camp", "Göçer obasını bul (pusulada sarı işaret)", {"near": "camp"}],
	["skin", "Su tulumu yap ve doldur", {"item": "water_skin", "n": 1}],
	["spear", "Mızrak yap", {"item": "spear", "n": 1}],
	["hunt", "Bir hayvan avla ve kes", {"item": "raw_meat", "n": 1}],
	["cook", "Ateşte et pişir", {"item": "cooked_meat", "n": 1}],
	["shelter", "Barınak kur (doğma noktası)", {"build": "shelter"}],
	["bow", "Yay ve 5 ok yap", {"items": {"bow": 1, "arrow": 5}}],
	["storage", "Ortak depo kur", {"build": "storage"}],
	["house", "Kerpiç ev inşa et (temeli at, çekiçle vur)", {"built": "house"}],
	["woodshed", "Odunluk inşa et", {"built": "woodshed"}],
	["villager", "Bir köylüyü köyüne davet et", {"villagers": 1}],
	["assign", "Köylüye iş ver (Envanter › Köy)", {"working": 1}],
	["silver", "Tüccara mal sat: 20 gümüş kazan", {"item": "silver", "n": 20}],
	["well", "Kuyu kaz", {"built": "well"}],
	["kitchen", "Mutfak kur, köylüler sıcak yemek yesin", {"built": "kitchen"}],
	["pop", "Köy nüfusunu 6'ya çıkar", {"villagers": 6}],
	["smithy", "Tunç ocağı kur, tunç dök", {"built": "smithy"}],
]
const PATH := "user://goals.cfg"

var done := {}
var gained := {}
var _section := ""

func _init(world_name: String) -> void:
	_section = world_name if world_name != "" else "remote"
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		done = cf.get_value(_section, "done", {})
		gained = cf.get_value(_section, "gained", {})

func on_gain(id: String, n: int) -> void:
	gained[id] = int(gained.get(id, 0)) + n

func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value(_section, "done", done)
	cf.set_value(_section, "gained", gained)
	cf.save(PATH)

## Re-evaluates all goals; emits `completed` for newly finished ones.
func update(inv: Inventory, world: Node, silent := false) -> void:
	var changed := false
	for g in LIST:
		if done.has(g[0]):
			continue
		var pr := progress(g, inv, world)
		if pr.x >= pr.y:
			done[g[0]] = true
			changed = true
			if not silent:
				completed.emit(tr(g[1]))
	if changed:
		save()

## Returns (have, need) for a goal.
func progress(g: Array, inv: Inventory, world: Node) -> Vector2i:
	if done.has(g[0]):
		return Vector2i(1, 1)
	var c: Dictionary = g[2]
	if c.has("item"):
		var have := maxi(inv.count(c.item) if inv else 0, int(gained.get(c.item, 0)))
		return Vector2i(mini(have, int(c.n)), int(c.n))
	if c.has("items"):
		var have := 0
		var need := 0
		for k in c.items:
			need += int(c.items[k])
			have += mini(inv.count(k) if inv else 0, int(c.items[k]))
		return Vector2i(have, need)
	if c.has("near"):
		var p: Node3D = Game.local_player
		var at := Vector2(p.global_position.x, p.global_position.z) if p and is_instance_valid(p) else Vector2(1e9, 0)
		return Vector2i(1 if at.distance_to(TerrainGen.NOMAD) < 30.0 else 0, 1)
	if c.has("built"):
		for sid in world.structures:
			if world.structures[sid].t == c.built and Quests.complete(world.structures[sid]):
				return Vector2i(1, 1)
		return Vector2i(0, 1)
	if c.has("villagers"):
		var nv: int = world.village.get("villagers", {}).size()
		return Vector2i(mini(nv, int(c.villagers)), int(c.villagers))
	if c.has("working"):
		var nw := 0
		for id in world.village.get("work", {}):
			if world.structures.has(int(world.village.work[id])):
				nw += 1
		return Vector2i(mini(nw, int(c.working)), int(c.working))
	if c.has("build"):
		for sid in world.structures:
			if world.structures[sid].t == c.build:
				return Vector2i(1, 1)
		return Vector2i(0, 1)
	return Vector2i(0, 1)

func current() -> Array:
	for g in LIST:
		if not done.has(g[0]):
			return g
	return []
