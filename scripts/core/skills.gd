class_name Skills
extends RefCounted
## Classless skill progression. Backgrounds only give a starting bonus;
## every player can level every skill.

const SKILLS := {
	"woodcutting": "Odunculuk",
	"mining": "Taşçılık",
	"foraging": "Toplayıcılık",
	"crafting": "Zanaat",
	"building": "Yapı",
	"hunting": "Avcılık",
	"combat": "Dövüş",
	"farming": "Çiftçilik",
	"trade": "Ticaret",
}

const BACKGROUNDS := {
	"hunter":    {"name": "Avcı",       "desc": "İz sürme ve avcılıkta usta.",
		"bonus": {"hunting": 3, "combat": 1}},
	"artisan":   {"name": "Zanaatkâr",  "desc": "Üretim ve tamirde usta.",
		"bonus": {"crafting": 3, "building": 2}},
	"gatherer":  {"name": "Toplayıcı",  "desc": "Bitki ve yiyecek bulmada usta.",
		"bonus": {"foraging": 3, "woodcutting": 1}},
	"warrior":   {"name": "Savaşçı",    "desc": "Dövüş ve savunmada usta.",
		"bonus": {"combat": 3, "mining": 1}},
}

const XP_PER_LEVEL := 25.0
const MAX_LEVEL := 20

static func new_skills(background: String) -> Dictionary:
	var d := {}
	var bonus: Dictionary = BACKGROUNDS.get(background, {}).get("bonus", {})
	for k in SKILLS:
		d[k] = float(bonus.get(k, 0)) * XP_PER_LEVEL
	return d

static func level(skills: Dictionary, skill: String) -> int:
	return mini(MAX_LEVEL, int(float(skills.get(skill, 0.0)) / XP_PER_LEVEL))

## Yield multiplier: +12% per level.
static func yield_mult(skills: Dictionary, skill: String) -> float:
	return 1.0 + 0.12 * level(skills, skill)
