class_name Dynasty
extends RefCounted
## Village life in the spirit of Medieval Dynasty (host side, pure rules).
##
## Workplaces (woodshed, quarry, kitchen...) have worker slots. Villagers are
## assigned to one (village.work: id -> structure id) and every working hour
## (07-19) they make goods into the village storage, or turn goods into better
## ones (planks, leather, bronze, stew). They learn their trade (village.xp)
## and work better with a tool from the storage. Every evening they eat and
## drink; their mood (village.mood, 0-100) rises with food, variety, a well,
## beer and a warm winter (firewood), and decides how hard they work and
## whether they pay the season's tax in silver. Newcomers (village.people)
## turn up at the village when there is a free bed.

## type -> {job, slots, make: [{items, every}], convert: [[recipe, keep]], tool: [ids], farm}
const WORK := {
	"woodshed": {"job": "Oduncu", "slots": 2, "make": [{"items": {"wood": 4}, "every": 1}],
		"tool": ["bronze_axe", "stone_axe"]},
	"quarry": {"job": "Taşçı", "slots": 2, "make": [{"items": {"stone": 3}, "every": 1},
		{"items": {"copper_ore": 1}, "every": 3}], "tool": ["bronze_pick", "stone_pick"]},
	"forager_hut": {"job": "Toplayıcı", "slots": 2, "make": [{"items": {"berries": 2, "fiber": 2}, "every": 1},
		{"items": {"mushroom": 1}, "every": 3}]},
	"hunter_lodge": {"job": "Avcı", "slots": 2, "make": [{"items": {"raw_meat": 2, "hide": 1}, "every": 2}],
		"tool": ["bow"], "ammo": "arrow"},
	"pen": {"job": "Çoban", "slots": 1, "make": [{"items": {"milk": 1}, "every": 1}, {"items": {"wool": 1}, "every": 3}]},
	"granary": {"job": "Çiftçi", "slots": 2, "farm": true},
	"workshop": {"job": "Zanaatkâr", "slots": 1, "convert": [["plank", 30], ["rope", 20], ["arrow", 40],
		["empty_skin", 4]], "tool": ["hammer"]},
	"kitchen": {"job": "Aşçı", "slots": 1, "convert": [["k_stew", 16], ["k_porridge", 16], ["flatbread", 20],
		["cooked_meat", 20], ["cheese", 10], ["k_beer", 16]]},
	"tannery": {"job": "Tabakçı", "slots": 1, "convert": [["leather", 16], ["fur_cloak", 3]]},
	"smithy": {"job": "Tunççu", "slots": 1, "convert": [["bronze", 10]], "tool": ["hammer"]},
}

## Kitchen recipes that use well water instead of a waterskin.
const KITCHEN := {
	"k_stew": {"cost": {"raw_meat": 1, "mushroom": 1}, "out": {"stew": 2}, "well": true},
	"k_porridge": {"cost": {"grain": 2}, "out": {"porridge": 2}, "well": true},
	"k_beer": {"cost": {"grain": 3}, "out": {"beer": 3}, "well": true},
}

## Old nomad jobs -> the workplace they go to.
const PREFER := {"wood": "woodshed", "stone": "quarry", "forage": "forager_hut", "hunt": "hunter_lodge",
	"farm": "granary"}

const NAMES_M := ["Piyama", "Zidanta", "Halpa", "Tudhali", "Kantuzzili", "Ammuna", "Hantili", "Pithana",
	"Anitta", "Zuzu", "Kukkuli", "Mashuili", "Ura", "Walwa", "Kupanta", "Talmi", "Huzzi", "Armatta"]
const NAMES_F := ["Puduhepa", "Asmunikal", "Hepa", "Kali", "Daniya", "Kuwatalla", "Arinna", "Nikalmati",
	"Hasti", "Kattesha", "Zuwalla", "Manna", "Wala", "Ziplanta", "Duddu", "Halma"]
const OUTFITS := ["gatherer", "hunter", "artisan"]

const TAX := 5                    ## silver per villager per season
const WORK_START := 7
const WORK_END := 19

# ------------------------------------------------------------------ people

## Data of a person: the nomads (Quests.PEOPLE) or a newcomer (village.people).
static func person(id: String) -> Dictionary:
	if Quests.PEOPLE.has(id):
		return Quests.PEOPLE[id]
	if Game.world:
		return Game.world.village.get("people", {}).get(id, {})
	return {}

static func is_person(id: String) -> bool:
	return not person(id).is_empty()

static func job_name(v: Dictionary, structures: Dictionary, id: String) -> String:
	var sid := int(v.get("work", {}).get(id, -1))
	if structures.has(sid) and WORK.has(structures[sid].t):
		return WORK[structures[sid].t].job
	return "Boşta"

static func level(v: Dictionary, id: String) -> int:
	var xp := float(v.get("xp", {}).get(id, 0))
	return mini(5, int(sqrt(xp / 12.0)))

static func mood(v: Dictionary) -> int:
	return int(v.get("mood", 60))

static func mood_text(m: int) -> String:
	if m >= 80:
		return "Mutlu"
	if m >= 55:
		return "Memnun"
	if m >= 35:
		return "Huzursuz"
	return "Öfkeli"

# ------------------------------------------------------------------ workplaces

static func is_workplace(type: String) -> bool:
	return WORK.has(type)

## Complete workplaces, oldest first.
static func workplaces(structures: Dictionary) -> Array:
	var out := []
	for sid in structures:
		var s: Dictionary = structures[sid]
		if WORK.has(s.t) and Quests.complete(s):
			out.append(sid)
	out.sort()
	return out

static func workers_at(v: Dictionary, sid: int) -> Array:
	var out := []
	var work: Dictionary = v.get("work", {})
	for id in work:
		if int(work[id]) == sid and v.get("villagers", {}).has(id):
			out.append(id)
	return out

static func free_slots(v: Dictionary, structures: Dictionary, sid: int) -> int:
	if not structures.has(sid) or not WORK.has(structures[sid].t):
		return 0
	return int(WORK[structures[sid].t].slots) - workers_at(v, sid).size()

## Puts unemployed villagers into free slots, their own trade first.
static func auto_assign(v: Dictionary, structures: Dictionary) -> bool:
	var changed := false
	var work: Dictionary = v.get("work", {})
	v["work"] = work
	for id in v.get("villagers", {}):
		var cur := int(work.get(id, -1))
		if structures.has(cur) and WORK.has(structures[cur].t):
			continue
		var pref: String = PREFER.get(person(id).get("job", ""), "")
		var pick := -1
		for sid in workplaces(structures):
			if free_slots(v, structures, sid) <= 0:
				continue
			if structures[sid].t == pref:
				pick = sid
				break
			if pick < 0:
				pick = sid
		if pick >= 0:
			work[id] = pick
			changed = true
	return changed

## Next workplace for the village window's "change job" button (-1 = idle).
static func next_job(v: Dictionary, structures: Dictionary, id: String) -> int:
	var opts := [-1]
	for sid in workplaces(structures):
		opts.append(sid)
	var cur := int(v.get("work", {}).get(id, -1))
	var i := opts.find(cur)
	for k in range(1, opts.size() + 1):
		var cand: int = opts[(i + k) % opts.size()]
		if cand < 0 or free_slots(v, structures, cand) > 0:
			return cand
	return cur

# ------------------------------------------------------------------ hourly work

static func has_well(structures: Dictionary) -> bool:
	return Quests.count_built(structures, "well") > 0

## Work multiplier from the village mood (0 = they refuse to work).
static func mood_mult(v: Dictionary) -> float:
	var m := mood(v)
	if m < 25 or v.get("hungry", false):
		return 0.0
	return 0.7 + float(m) / 200.0

static func _roll(x: float) -> int:
	return int(floor(x + randf() * fmod(x, 1.0) + 0.0001)) if x > 0.0 else 0

## One working hour of every employed villager. Returns true if the store changed.
static func work_hour(w: World, store: Inventory, h: int) -> bool:
	var v: Dictionary = w.village
	var mm := mood_mult(v)
	if mm <= 0.0 or h < WORK_START or h >= WORK_END:
		return false
	var xp: Dictionary = v.get("xp", {})
	v["xp"] = xp
	var did := false
	for id in v.get("villagers", {}):
		var sid := int(v.get("work", {}).get(id, -1))
		if not w.structures.has(sid) or not Quests.complete(w.structures[sid]):
			continue
		var def: Dictionary = WORK.get(w.structures[sid].t, {})
		if def.is_empty():
			continue
		var mult := mm * (1.0 + 0.12 * level(v, id))
		for t in def.get("tool", []):
			if store.count(t) > 0:
				if def.has("ammo") and not store.remove(def.ammo, 1):
					break
				mult *= 1.5
				store.wear(t, 1)
				break
		if def.get("farm", false):
			w._farm_work(store)
		for m in def.get("make", []):
			if h % int(m.every) != 0:
				continue
			for k in m.items:
				var n := _roll(float(m.items[k]) * mult)
				if n > 0:
					store.add(k, n)
		for c in def.get("convert", []):
			if _convert(w, store, c[0], int(c[1]), mult):
				break
		xp[id] = int(xp.get(id, 0)) + 1
		did = true
	return did

## Turns inputs into a product if the store has them and holds less than `keep`.
static func _convert(w: World, store: Inventory, recipe: String, keep: int, mult: float) -> bool:
	var cost: Dictionary
	var out: Dictionary
	if KITCHEN.has(recipe):
		if KITCHEN[recipe].get("well", false) and not has_well(w.structures):
			return false
		cost = KITCHEN[recipe].cost
		out = KITCHEN[recipe].out
	elif ItemDB.RECIPES.has(recipe):
		var rc: Dictionary = ItemDB.RECIPES[recipe]
		cost = rc.cost
		out = {recipe: int(rc.out)}
		if rc.has("returns") or cost.has("water_skin"):
			return false
	else:
		return false
	for k in out:
		if store.count(k) >= keep:
			return false
	if not store.has_all(cost):
		return false
	store.remove_all(cost)
	for k in out:
		store.add(k, maxi(1, _roll(float(out[k]) * maxf(1.0, mult))))
	return true

# ------------------------------------------------------------------ evening, seasons

## 20:00: everyone eats (and drinks if there is no well); the mood moves.
## Returns a toast to send ("" for none).
static func evening(w: World, store: Inventory) -> String:
	var v: Dictionary = w.village
	var vs: Dictionary = v.get("villagers", {})
	if vs.is_empty():
		return ""
	var n := vs.size()
	var m := mood(v)
	var fed := 0
	var kinds := {}
	if store:
		for i in n:
			for f in Quests.FOOD:
				if store.remove(f, 1):
					fed += 1
					kinds[f] = true
					break
		for f in Quests.FOOD:
			if store.count(f) > 0:
				kinds[f] = true
	var msg := ""
	v.hungry = fed < n
	if v.hungry:
		m -= 15
		msg = "Köylüler aç kaldı! Yarın çalışmayacaklar. Ortak depoya yiyecek koy."
	else:
		m += 4
	m += 3 if kinds.size() >= 3 else (-2 if kinds.size() <= 1 else 0)
	if has_well(w.structures):
		m += 2
	elif store and store.remove("water_skin", n):
		store.add("empty_skin", n)
	else:
		m -= 4
	if store and store.remove("beer", maxi(1, n / 2)):
		m += 3
	if Farming.season(int(v.get("day", 1))) == 3:
		var houses := maxi(1, Quests.houses(w.structures))
		if store and store.remove("wood", houses * 3):
			pass
		else:
			m -= 8
			if msg == "":
				msg = "Köylüler üşüyor! Kışın her ev için gece 3 odun gerekir."
	if Quests.free_beds(v, w.structures) < 0:
		m -= 6
	v.mood = clampi(m, 0, 100)
	return msg

## A new season: villagers who are content pay their tax into the storage.
static func season_tax(w: World, store: Inventory) -> int:
	var v: Dictionary = w.village
	var n: int = v.get("villagers", {}).size()
	if n == 0 or store == null or mood(v) < 40:
		return 0
	var silver := n * TAX + (n * 2 if mood(v) >= 80 else 0)
	store.add("silver", silver)
	return silver

## A wanderer shows up at the village when a bed is free. Returns its id or "".
static func newcomer(w: World, rng: RandomNumberGenerator) -> String:
	var v: Dictionary = w.village
	if Quests.houses(w.structures) < 1 or Quests.free_beds(v, w.structures) <= 0:
		return ""
	var people: Dictionary = v.get("people", {})
	for id in people:
		if not v.get("villagers", {}).has(id):
			return ""      # someone is already waiting
	var c: Variant = w.village_center()
	if c == null:
		return ""
	var f := rng.randf() < 0.5
	var names: Array = NAMES_F if f else NAMES_M
	var used := {}
	for id in people:
		used[people[id].name] = true
	var nm: String = names[rng.randi() % names.size()]
	for i in names.size():
		if not used.has(nm):
			break
		nm = names[(names.find(nm) + 1) % names.size()]
	var jobs := PREFER.keys()
	var id := "g%d" % (int(v.get("born", 0)) + 1)
	v.born = int(v.get("born", 0)) + 1
	var cv: Vector3 = c
	var a := rng.randf() * TAU
	people[id] = {"name": nm, "look": "f" if f else "m", "outfit": OUTFITS[rng.randi() % OUTFITS.size()],
		"role": "wanderer", "job": jobs[rng.randi() % jobs.size()],
		"at": [cv.x + cos(a) * 6.0, cv.z + sin(a) * 6.0]}
	v.people = people
	return id
