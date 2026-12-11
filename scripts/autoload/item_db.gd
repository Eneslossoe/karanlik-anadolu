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
	"cooked_meat": {"cost": {"raw_meat": 1, "wood": 1}, "out": 1, "skill": "crafting", "needs": "fire"},
}

## Placeable structures. "model" is an AssetLibrary id.
const BUILDABLES := {
	"campfire": {"name": "Kamp Ateşi", "cost": {"wood": 5, "stone": 6}, "model": "campfire",
		"radius": 1.0},
	"shelter":  {"name": "Barınak",    "cost": {"wood": 14, "fiber": 6}, "model": "shelter",
		"radius": 1.8},
	"storage":  {"name": "Ortak Depo", "cost": {"wood": 10, "fiber": 4}, "model": "storage",
		"radius": 1.2},
}

func item_name(id: String) -> String:
	return tr(ITEMS.get(id, {}).get("name", id))

func stack_size(id: String) -> int:
	return int(ITEMS.get(id, {}).get("stack", 1))

func is_food(id: String) -> bool:
	return ITEMS.get(id, {}).has("food")

func cost_text(cost: Dictionary) -> String:
	var parts := []
	for k in cost:
		parts.append("%d %s" % [cost[k], item_name(k)])
	return ", ".join(parts)
