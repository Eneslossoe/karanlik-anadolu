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
		"tool": "axe", "dur": 80},
	"stone_pick": {"name": "Taş Kazma",     "stack": 1, "color": Color(0.45, 0.45, 0.48),
		"tool": "pick", "dur": 80},
	"spear":      {"name": "Mızrak",        "stack": 1, "color": Color(0.5, 0.4, 0.3),
		"weapon": 22.0, "reach": 2.6, "dur": 90},
	"knife":      {"name": "Çakmaktaşı Bıçak", "stack": 1, "color": Color(0.4, 0.4, 0.45),
		"weapon": 12.0, "reach": 1.8, "dur": 70},
	"raw_meat":   {"name": "Çiğ Et",        "stack": 20, "color": Color(0.75, 0.3, 0.3),
		"food": 6.0, "water": 0.0, "sick": 8.0},
	"cooked_meat": {"name": "Pişmiş Et",    "stack": 20, "color": Color(0.55, 0.3, 0.15),
		"food": 38.0, "water": 0.0},
	"bow":        {"name": "Yay",           "stack": 1, "color": Color(0.55, 0.4, 0.25),
		"ranged": 28.0, "range": 32.0, "ammo": "arrow", "dur": 120},
	"arrow":      {"name": "Ok",            "stack": 40, "color": Color(0.6, 0.5, 0.4)},
	"bronze_axe": {"name": "Tunç Balta",    "stack": 1, "color": Color(0.8, 0.55, 0.25),
		"tool": "axe", "tier": 2, "weapon": 18.0, "reach": 2.0, "dur": 220},
	"bronze_pick": {"name": "Tunç Kazma",   "stack": 1, "color": Color(0.8, 0.55, 0.25),
		"tool": "pick", "tier": 2, "dur": 220},
	"bronze_sword": {"name": "Tunç Kılıç",  "stack": 1, "color": Color(0.85, 0.6, 0.3),
		"weapon": 34.0, "reach": 2.3, "dur": 240},
	"salve":      {"name": "Şifalı Merhem", "stack": 10, "color": Color(0.45, 0.6, 0.35),
		"food": 0.0, "water": 0.0, "heal": 40.0},
	"grain_seed": {"name": "Buğday Tohumu", "stack": 50, "color": Color(0.8, 0.68, 0.4)},
	"grain":      {"name": "Buğday Başağı", "stack": 50, "color": Color(0.9, 0.78, 0.42)},
	"hide":       {"name": "Post",          "stack": 20, "color": Color(0.6, 0.5, 0.35)},
	"wool":       {"name": "Yün",           "stack": 30, "color": Color(0.9, 0.88, 0.8)},
	# v0.7: village economy and production chains
	"silver":     {"name": "Gümüş Şekel",   "stack": 999, "color": Color(0.8, 0.82, 0.85)},
	"hammer":     {"name": "Çekiç",         "stack": 1, "color": Color(0.5, 0.42, 0.32),
		"tool": "hammer", "dur": 140},
	"rope":       {"name": "Halat",         "stack": 30, "color": Color(0.7, 0.6, 0.4)},
	"plank":      {"name": "Kalas",         "stack": 40, "color": Color(0.72, 0.55, 0.35)},
	"copper_ore": {"name": "Bakır Cevheri", "stack": 40, "color": Color(0.6, 0.45, 0.35)},
	"tin":        {"name": "Kalay",         "stack": 40, "color": Color(0.75, 0.76, 0.78)},
	"bronze":     {"name": "Tunç Külçe",    "stack": 20, "color": Color(0.82, 0.58, 0.28)},
	"leather":    {"name": "Deri",          "stack": 20, "color": Color(0.55, 0.38, 0.22)},
	"fur_cloak":  {"name": "Kürk Pelerin",  "stack": 1, "color": Color(0.55, 0.45, 0.35), "warm": true},
	"leather_armor": {"name": "Deri Zırh",  "stack": 1, "color": Color(0.5, 0.35, 0.2), "armor": 0.25},
	"bronze_spear": {"name": "Tunç Mızrak", "stack": 1, "color": Color(0.82, 0.6, 0.3),
		"weapon": 30.0, "reach": 2.8, "dur": 240},
	"milk":       {"name": "Keçi Sütü",     "stack": 20, "color": Color(0.95, 0.95, 0.9),
		"food": 8.0, "water": 14.0},
	"cheese":     {"name": "Keçi Peyniri",  "stack": 20, "color": Color(0.95, 0.9, 0.7),
		"food": 28.0, "water": 0.0},
	"stew":       {"name": "Et Çorbası",    "stack": 10, "color": Color(0.6, 0.35, 0.2),
		"food": 48.0, "water": 18.0},
	"porridge":   {"name": "Bulgur Lapası", "stack": 10, "color": Color(0.85, 0.75, 0.5),
		"food": 30.0, "water": 8.0},
	"beer":       {"name": "Arpa Birası",   "stack": 20, "color": Color(0.8, 0.6, 0.2),
		"food": 6.0, "water": 24.0},
}

## What the trader pays for one (sells for twice that). Items without a price
## are not traded.
const PRICES := {
	"wood": 1, "stone": 1, "fiber": 1, "berries": 1, "mushroom": 2, "flatbread": 4, "water_skin": 4,
	"empty_skin": 3, "stone_axe": 6, "stone_pick": 6, "spear": 8, "knife": 5, "raw_meat": 2,
	"cooked_meat": 4, "bow": 12, "arrow": 1, "bronze_axe": 40, "bronze_pick": 40, "bronze_sword": 70,
	"salve": 8, "grain_seed": 1, "grain": 2, "hide": 4, "wool": 3, "hammer": 6, "rope": 3, "plank": 3,
	"copper_ore": 4, "tin": 8, "bronze": 22, "leather": 10, "fur_cloak": 25, "leather_armor": 45,
	"bronze_spear": 55, "milk": 2, "cheese": 7, "stew": 9, "porridge": 5, "beer": 5,
}

## What Kubaba the trader has for sale. "rep": standing needed.
const STOCK := ["grain_seed", "tin", "flatbread", "arrow", "rope", "salve", "empty_skin", "hammer",
	"copper_ore", "leather", "fur_cloak", "bronze_axe", "bronze_pick", "bronze_sword", "leather_armor"]
const STOCK_REP := {"bronze_axe": 20, "bronze_pick": 20, "bronze_sword": 40, "leather_armor": 30}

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
	"hammer":     {"cost": {"wood": 2, "stone": 2, "fiber": 2}, "out": 1, "skill": "crafting"},
	"rope":       {"cost": {"fiber": 4}, "out": 1, "skill": "crafting"},
	"fur_cloak":  {"cost": {"hide": 3, "fiber": 4, "rope": 1}, "out": 1, "skill": "crafting"},
	"stew":       {"cost": {"raw_meat": 1, "mushroom": 1, "water_skin": 1}, "out": 1, "skill": "crafting",
		"needs": "fire", "returns": {"empty_skin": 1}},
	"porridge":   {"cost": {"grain": 2, "water_skin": 1}, "out": 2, "skill": "farming",
		"needs": "fire", "returns": {"empty_skin": 1}},
	"plank":      {"cost": {"wood": 3}, "out": 2, "skill": "crafting", "needs": "workshop"},
	"leather":    {"cost": {"hide": 2}, "out": 1, "skill": "crafting", "needs": "tannery"},
	"leather_armor": {"cost": {"leather": 4, "rope": 2}, "out": 1, "skill": "crafting", "needs": "tannery"},
	"bronze":     {"cost": {"copper_ore": 3, "tin": 1, "wood": 2}, "out": 1, "skill": "crafting", "needs": "smithy"},
	"bronze_axe": {"cost": {"bronze": 2, "plank": 1}, "out": 1, "skill": "crafting", "needs": "smithy"},
	"bronze_pick": {"cost": {"bronze": 2, "plank": 1}, "out": 1, "skill": "crafting", "needs": "smithy"},
	"bronze_sword": {"cost": {"bronze": 3, "leather": 1}, "out": 1, "skill": "crafting", "needs": "smithy"},
	"bronze_spear": {"cost": {"bronze": 2, "plank": 2}, "out": 1, "skill": "crafting", "needs": "smithy"},
	"cheese":     {"cost": {"milk": 3}, "out": 1, "skill": "farming", "needs": "kitchen"},
	"beer":       {"cost": {"grain": 3, "water_skin": 1}, "out": 3, "skill": "farming", "needs": "kitchen",
		"returns": {"empty_skin": 1}},
}

## Station names for recipe "needs" (shown in the crafting list).
const STATIONS := {"fire": "Yanan ateş", "workshop": "Atölye", "tannery": "Tabakhane", "smithy": "Tunç Ocağı",
	"kitchen": "Mutfak"}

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
	"house":    {"name": "Kerpiç Ev",  "cost": {"wood": 30, "stone": 30, "rope": 4}, "model": "house",
		"radius": 3.2, "foot": Vector2(4.4, 4.4), "unlock": "house", "work": 6},
	# Workplaces (Dynasty.WORK says what they make). Blueprints: built with the hammer.
	"woodshed": {"name": "Odunluk", "cost": {"wood": 20, "stone": 6, "rope": 2}, "model": "woodshed",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 4},
	"forager_hut": {"name": "Toplayıcı Kulübesi", "cost": {"wood": 16, "fiber": 10, "rope": 2}, "model": "forager_hut",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 4},
	"quarry":   {"name": "Taşçı Ocağı", "cost": {"wood": 14, "stone": 20, "rope": 2}, "model": "quarry",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 4},
	"hunter_lodge": {"name": "Avcı Kulübesi", "cost": {"wood": 22, "stone": 8, "hide": 2, "rope": 2},
		"model": "hunter_lodge", "radius": 3.2, "foot": Vector2(4.4, 4.4), "unlock": "house", "work": 5},
	"workshop": {"name": "Atölye", "cost": {"wood": 24, "stone": 10, "rope": 3}, "model": "workshop",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 5},
	"well":     {"name": "Kuyu", "cost": {"stone": 24, "wood": 8, "rope": 3}, "model": "well",
		"radius": 1.6, "foot": Vector2(2.2, 2.2), "unlock": "house", "work": 4},
	"granary":  {"name": "Ambar", "cost": {"wood": 26, "stone": 12, "plank": 6, "rope": 2}, "model": "granary",
		"radius": 3.2, "foot": Vector2(4.4, 4.4), "unlock": "house", "work": 6},
	"kitchen":  {"name": "Mutfak", "cost": {"wood": 20, "stone": 24, "plank": 4}, "model": "kitchen",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 5},
	"tannery":  {"name": "Tabakhane", "cost": {"wood": 20, "plank": 6, "hide": 4, "rope": 2}, "model": "tannery",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "house", "work": 5},
	"pen":      {"name": "Keçi Ağılı", "cost": {"wood": 28, "rope": 4}, "model": "pen",
		"radius": 3.6, "foot": Vector2(6.0, 6.0), "unlock": "house", "work": 4},
	"smithy":   {"name": "Tunç Ocağı", "cost": {"stone": 40, "plank": 6, "wood": 16}, "model": "smithy",
		"radius": 3.0, "foot": Vector2(4.2, 4.2), "unlock": "wall", "work": 7},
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
	if id in ["hide", "wool", "rope", "plank", "copper_ore", "tin", "bronze", "leather"]:
		out.append(tr("Üretim malzemesi."))
	if d.has("dur"):
		out.append(tr("Dayanıklılık %d") % int(d.dur))
	if d.get("warm", false):
		out.append(tr("Çantada taşındığında kışın üşümezsin."))
	if d.has("armor"):
		out.append(tr("Çantada taşındığında alınan hasar -%%%d") % int(float(d.armor) * 100.0))
	if PRICES.has(id):
		out.append(tr("Değeri: %d gümüş") % int(PRICES[id]))
	return out

func is_equippable(id: String) -> bool:
	var d: Dictionary = ITEMS.get(id, {})
	return d.has("tool") or d.has("weapon") or d.has("ranged")

func icon(id: String) -> Texture2D:
	var p := "res://assets/ui/items/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null

func is_equip_tool(id: String, tool: String) -> bool:
	return ITEMS.get(id, {}).get("tool", "") == tool

func price(id: String) -> int:
	return int(PRICES.get(id, 0))

func buy_price(id: String) -> int:
	return maxi(1, int(PRICES.get(id, 0)) * 2)

func cost_text(cost: Dictionary) -> String:
	var parts := []
	for k in cost:
		parts.append("%d %s" % [cost[k], item_name(k)])
	return ", ".join(parts)
