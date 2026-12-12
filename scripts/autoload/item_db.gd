extends Node
## Item, recipe and buildable definitions. Pure data: add content here.

const ITEMS := {
	"wood":       {"name": "Odun",          "stack": 50, "color": Color(0.55, 0.38, 0.22)},
	"stone":      {"name": "Taş",           "stack": 50, "color": Color(0.6, 0.6, 0.58)},
	"fiber":      {"name": "Bitki Lifi",    "stack": 50, "color": Color(0.55, 0.65, 0.3)},
	"berries":    {"name": "Yaban Meyvesi", "stack": 30, "color": Color(0.55, 0.1, 0.25),
		"food": 14.0, "water": 4.0},
	"mushroom":   {"name": "Porçini Mantarı", "stack": 30, "color": Color(0.6, 0.45, 0.3),
		"food": 10.0, "water": 2.0},
	"flatbread":  {"name": "Yufka Ekmeği",  "stack": 20, "color": Color(0.85, 0.7, 0.45),
		"food": 30.0, "water": 0.0},
	"water_skin": {"name": "Su Tulumu (dolu)", "stack": 1, "color": Color(0.4, 0.5, 0.7),
		"food": 0.0, "water": 35.0, "returns": "empty_skin"},
	"empty_skin": {"name": "Su Tulumu (boş)", "stack": 1, "color": Color(0.5, 0.45, 0.4)},
	"stone_axe":  {"name": "Taş Balta",     "stack": 1, "color": Color(0.5, 0.45, 0.4),
		"tool": "axe"},
	"stone_pick": {"name": "Taş Kazma",     "stack": 1, "color": Color(0.45, 0.45, 0.48),
		"tool": "pick"},
	"spear":      {"name": "Mızrak",        "stack": 1, "color": Color(0.5, 0.4, 0.3),
		"weapon": 22.0, "reach": 2.6},
	"knife":      {"name": "Çakmaktaşı Bıçak", "stack": 1, "color": Color(0.4, 0.4, 0.45),
		"weapon": 12.0, "reach": 1.8},
	"raw_meat":   {"name": "Çiğ Et",        "stack": 20, "color": Color(0.75, 0.3, 0.3),
		"food": 6.0, "water": 0.0, "sick": 8.0},
	"cooked_meat": {"name": "Pişmiş Et",    "stack": 20, "color": Color(0.55, 0.3, 0.15),
		"food": 38.0, "water": 0.0},
	"bow":        {"name": "Yay",           "stack": 1, "color": Color(0.55, 0.4, 0.25),
		"ranged": 28.0, "range": 32.0, "ammo": "arrow"},
	"arrow":      {"name": "Ok",            "stack": 40, "color": Color(0.6, 0.5, 0.4)},
	"bronze_axe": {"name": "Tunç Balta",    "stack": 1, "color": Color(0.8, 0.55, 0.25),
		"tool": "axe", "tier": 2, "weapon": 18.0, "reach": 2.0},
	"bronze_pick": {"name": "Tunç Kazma",   "stack": 1, "color": Color(0.8, 0.55, 0.25),
		"tool": "pick", "tier": 2},
	"bronze_sword": {"name": "Tunç Kılıç",  "stack": 1, "color": Color(0.85, 0.6, 0.3),
		"weapon": 34.0, "reach": 2.3},
	"salve":      {"name": "Şifalı Merhem", "stack": 10, "color": Color(0.45, 0.6, 0.35),
		"food": 0.0, "water": 0.0, "heal": 40.0},
	"grain_seed": {"name": "Buğday Tohumu", "stack": 50, "color": Color(0.8, 0.68, 0.4)},
	"grain":      {"name": "Buğday Başağı", "stack": 50, "color": Color(0.9, 0.78, 0.42)},
	"hide":       {"name": "Post",          "stack": 20, "color": Color(0.6, 0.5, 0.35)},
	"wool":       {"name": "Yün",           "stack": 30, "color": Color(0.9, 0.88, 0.8)},
}

## Hand crafting recipes.
const RECIPES := {
	"stone_axe":  {"cost": {"wood": 3, "stone": 2, "fiber": 2}, "out": 1, "skill": "crafting"},
	"stone_pick": {"cost": {"wood": 3, "stone": 3, "fiber": 2}, "out": 1, "skill": "crafting"},
	"empty_skin": {"cost": {"fiber": 6}, "out": 1, "skill": "crafting"},
	"spear":      {"cost": {"wood": 4, "stone": 1, "fiber": 3}, "out": 1, "skill": "crafting"},
	"knife":      {"cost": {"stone": 2, "fiber": 1}, "out": 1, "skill": "crafting"},
	"bow":        {"cost": {"wood": 3, "fiber": 5, "hide": 1}, "out": 1, "skill": "crafting"},
	"arrow":      {"cost": {"wood": 1, "stone": 1, "fiber": 1}, "out": 5, "skill": "crafting"},
	"cooked_meat": {"cost": {"raw_meat": 1, "wood": 1}, "out": 1, "skill": "crafting", "needs": "fire"},
	"salve":      {"cost": {"berries": 3, "mushroom": 1, "fiber": 2}, "out": 1, "skill": "crafting", "needs": "fire"},
	"flatbread":  {"cost": {"grain": 2, "wood": 1}, "out": 2, "skill": "farming", "needs": "fire"},
}

## Placeable structures. "model" is an AssetLibrary id (or a Buildings
## composite). "foot" is the footprint (x, z) in metres used to sit the
## structure on uneven ground. "unlock": needs that flag from the nomads' quests.
const BUILDABLES := {
	"campfire": {"name": "Kamp Ateşi", "cost": {"wood": 5, "stone": 6}, "model": "campfire",
		"radius": 1.0, "foot": Vector2(1.6, 1.6)},
	"shelter":  {"name": "Barınak",    "cost": {"wood": 14, "fiber": 6}, "model": "shelter",
		"radius": 1.8, "foot": Vector2(2.6, 1.6)},
	"storage":  {"name": "Ortak Depo", "cost": {"wood": 10, "fiber": 4}, "model": "storage",
		"radius": 1.2, "foot": Vector2(1.4, 1.0)},
	"field":    {"name": "Tarla",      "cost": {"wood": 4, "fiber": 2}, "model": "field",
		"radius": 2.7, "foot": Vector2(4.2, 4.2)},
	"trap":     {"name": "Kafes Tuzak", "cost": {"wood": 6, "fiber": 6}, "model": "Cage_Small",
		"radius": 0.9, "foot": Vector2(1.0, 1.0), "unlock": "trap"},
	"house":    {"name": "Kerpiç Ev",  "cost": {"wood": 30, "stone": 30, "fiber": 10}, "model": "house",
		"radius": 3.2, "foot": Vector2(4.4, 4.4), "unlock": "house", "work": 6},
	"fence":    {"name": "Ahşap Çit",  "cost": {"wood": 4}, "model": "fence",
		"radius": 0.9, "foot": Vector2(2.0, 0.3), "unlock": "house", "snap": true},
	"wall":     {"name": "Taş Duvar",  "cost": {"stone": 10}, "model": "wall",
		"radius": 0.95, "foot": Vector2(2.0, 0.5), "unlock": "wall", "snap": true},
}

## Things the nomad trader (Kubaba) swaps. give -> get.
const TRADES := [
	{"give": {"hide": 2}, "get": {"arrow": 10}},
	{"give": {"raw_meat": 3}, "get": {"flatbread": 3}},
	{"give": {"wool": 4}, "get": {"empty_skin": 1}},
	{"give": {"berries": 6}, "get": {"grain_seed": 6}},
	{"give": {"grain": 6}, "get": {"arrow": 10}},
	{"give": {"hide": 5, "wool": 4}, "get": {"bronze_axe": 1}, "rep": 20},
	{"give": {"hide": 5, "stone": 15}, "get": {"bronze_pick": 1}, "rep": 20},
	{"give": {"hide": 8, "wool": 6}, "get": {"bronze_sword": 1}, "rep": 40},
]

func item_name(id: String) -> String:
	return tr(ITEMS.get(id, {}).get("name", id))

func stack_size(id: String) -> int:
	return int(ITEMS.get(id, {}).get("stack", 1))

func is_food(id: String) -> bool:
	return ITEMS.get(id, {}).has("food")

## Short description lines for the item detail card (translated).
func describe(id: String) -> Array:
	var d: Dictionary = ITEMS.get(id, {})
	var out := []
	if d.get("food", 0.0) > 0.0:
		out.append(tr("Açlık +%d") % int(d.food))
	if d.get("water", 0.0) > 0.0:
		out.append(tr("Susuzluk +%d") % int(d.water))
	if d.has("heal"):
		out.append(tr("Sağlık +%d") % int(d.heal))
	if d.has("sick"):
		out.append(tr("Mideyi bozar (-%d sağlık)") % int(d.sick))
	var mult := 3 if int(d.get("tier", 1)) >= 2 else 2
	match d.get("tool", ""):
		"axe": out.append(tr("Ağaç keser (%d kat odun)") % mult)
		"pick": out.append(tr("Taş kırar (%d kat taş)") % mult)
	if d.has("weapon"):
		out.append(tr("Hasar %d · Menzil %.1f m") % [int(d.weapon), float(d.reach)])
	if d.has("ranged"):
		out.append(tr("Hasar %d · Menzil %d m · Ok kullanır") % [int(d.ranged), int(d.range)])
	if id == "empty_skin":
		out.append(tr("Nehirde ya da kuyuda doldur."))
	if id in ["hide", "wool"]:
		out.append(tr("Üretim malzemesi."))
	return out

func is_equippable(id: String) -> bool:
	var d: Dictionary = ITEMS.get(id, {})
	return d.has("tool") or d.has("weapon") or d.has("ranged")

func icon(id: String) -> Texture2D:
	var p := "res://assets/ui/items/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null

func cost_text(cost: Dictionary) -> String:
	var parts := []
	for k in cost:
		parts.append("%d %s" % [cost[k], item_name(k)])
	return ", ".join(parts)
