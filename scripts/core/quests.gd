class_name Quests
extends RefCounted
## The nomad camp's people, their quests and what your village can do.
## Pure data + checks; the host applies them in World (request_quest etc.).
##
## Village state (World.village, host authoritative, saved, sent to everyone):
##   quest: index of the current main quest, rep: standing with the nomads,
##   flags: {unlock or event flag: true}, kills: {animal type: n},
##   villagers: {npc id: true} (moved to your village), side: {npc: times done},
##   day: in-game day counter, hungry: villagers went without food last night.

## People of the nomad camp. "at" is the camp-relative spot they keep to.
const PEOPLE := {
	"tarhun":  {"name": "Obabaşı Tarhun", "look": "m", "outfit": "artisan", "at": Vector2(0, -3),
		"role": "elder"},
	"kubaba":  {"name": "Tüccar Kubaba", "look": "f", "outfit": "artisan", "at": Vector2(7, 3),
		"role": "trader"},
	"pala":    {"name": "Avcı Pala", "look": "m", "outfit": "hunter", "at": Vector2(-8, 2),
		"role": "hunter", "job": "hunt", "recruit_rep": 40},
	"ninatta": {"name": "Çömlekçi Ninatta", "look": "f", "outfit": "gatherer", "at": Vector2(-3, 9),
		"role": "potter", "job": "stone", "recruit_rep": 60},
	"muwa":    {"name": "Oduncu Muwa", "look": "m", "outfit": "gatherer", "at": Vector2(5, -8),
		"role": "worker", "job": "wood"},
	"tawa":    {"name": "Toplayıcı Tawa", "look": "f", "outfit": "hunter", "at": Vector2(-6, -7),
		"role": "worker", "job": "forage"},
	"ziti":    {"name": "Çiftçi Ziti", "look": "f", "outfit": "gatherer", "at": Vector2(9, -5),
		"role": "farmer", "job": "farm", "recruit_rep": 25},
}

## What a villager brings to the village storage per working hour (07-19).
const JOBS := {
	"wood":   {"name": "Odunculuk", "items": {"wood": 4}},
	"stone":  {"name": "Taşçılık", "items": {"stone": 3}},
	"forage": {"name": "Toplayıcılık", "items": {"berries": 2, "fiber": 2}},
	"hunt":   {"name": "Avcılık", "items": {"raw_meat": 1, "hide": 1}, "every": 2},
	## Tends the village fields (World._farm_work): sows, waters, harvests.
	"farm":   {"name": "Çiftçilik", "items": {}},
}
## What villagers eat, best first.
const FOOD := ["stew", "porridge", "cheese", "cooked_meat", "flatbread", "milk", "berries", "mushroom", "raw_meat"]

## Main story, given by the elder in order.
## need: items (handed over), kills (counted since the start), built (standing
## structures of a type), rep. reward: items, rep, unlock (build flag),
## villager (joins your village), flag.
##
## The story (MÖ 1200): the Hittite kingdom has fallen and a darkness lies on
## Anatolia. Tepegöz, the one-eyed giant of the old tales, has woken in the
## Kara Mağara and his kin roam the hills. The goblin chief and the Dev guard
## the two seals that keep his cave shut. Kill Tepegöz and the story ends.
const MAIN := [
	{"title": "Ocağa Katkı", "text": "Yabancı... Hatti'nin büyük kenti yandı, kervanlar kesildi. Geceleri dağlardan Tepegöz'ün sesi geliyor. Önce hayatta kalalım: bize 10 odun ve 6 taş getir.",
		"need": {"items": {"wood": 10, "stone": 6}}, "reward": {"items": {"flatbread": 4}, "rep": 10}},
	{"title": "Et Payı", "text": "Avcılarımız yorgun. 3 pişmiş et getirirsen sana post ve ok veririm.",
		"need": {"items": {"cooked_meat": 3}}, "reward": {"items": {"hide": 2, "arrow": 5}, "rep": 10}},
	{"title": "Kurt Belası", "text": "Geceleri kurtlar sürümüze diş geçiriyor. İki kurt öldür; sana tuzak kurmayı öğreteyim.",
		"need": {"kills": {"wolf": 2}}, "reward": {"rep": 15, "unlock": "trap"}},
	{"title": "Kendi Ocağın", "text": "Bir yere kök salmak istiyorsan önce ateşini ve barınağını kur.",
		"need": {"built": {"campfire": 1, "shelter": 1}}, "reward": {"rep": 10, "unlock": "house"}},
	{"title": "İlk Ev", "text": "Kerpiç ev yapmayı artık biliyorsun. Bir ev kur, Muwa yanına gelsin, sana odun taşısın.",
		"need": {"built": {"house": 1}}, "reward": {"rep": 10, "villager": "muwa", "flag": "raids"}},
	{"title": "Ormandaki Gözler", "text": "Ormanda yeşil derili cinler, goblinler türedi. Karanlıkla birlikte geldiler. Beş tanesini öldür, nereden geldiklerini görelim.",
		"need": {"kills": {"goblin": 5}}, "reward": {"rep": 10, "items": {"arrow": 10, "flatbread": 3}}},
	{"title": "Haydut Baskını", "text": "Köyün büyüdükçe haydutların gözü üstünde olacak. Gece gelirler. Üç haydut yere ser.",
		"need": {"kills": {"bandit": 3}}, "reward": {"rep": 15, "unlock": "wall", "items": {"bronze_axe": 1}}},
	{"title": "Cin İni", "text": "Goblinler kuzeydeki Cin İni'nden çıkıyor. Reisleri Tepegöz'ün ilk mührünü taşıyor. İne gir, Goblin Reisi'ni öldür ve mührü al.",
		"need": {"kills": {"goblin_king": 1}}, "reward": {"rep": 15, "items": {"bronze_sword": 1}}},
	{"title": "Büyüyen Köy", "text": "İki ev ve bir ortak depo kur; Tawa da sizinle yaşasın. Karanlığa karşı tek başına duramazsın.",
		"need": {"built": {"house": 2, "storage": 1}}, "reward": {"rep": 15, "villager": "tawa"}},
	{"title": "Tekgözler", "text": "Kayalık sırtta Tepegöz'ün soyundan tekgözler dolaşıyor. İkisini yere ser; gücünü görmek istiyorum.",
		"need": {"kills": {"cyclops": 2}}, "reward": {"rep": 15, "items": {"cooked_meat": 4, "arrow": 15}}},
	{"title": "Dev'in Mağarası", "text": "İkinci mühür, dağdaki mağarada yatan Dev'in boynunda. Uyandırırsan kaçma şansın olmaz; hazırlıklı git.",
		"need": {"kills": {"dev": 1}}, "reward": {"rep": 20}},
	{"title": "Tepegöz", "text": "İki mühür sende. Kara Mağara'nın kapısı artık açılır. Tepegöz'ün tek gözü onun tek zaafı. Git ve bu karanlığı bitir.",
		"need": {"kills": {"tepegoz": 1}}, "reward": {"rep": 50, "flag": "chief"}},
]

## Repeatable errands. Each turn-in raises your standing.
const SIDE := {
	"pala": {"title": "Post Avı", "text": "Bana 3 post getir, sana 10 ok vereyim.",
		"need": {"items": {"hide": 3}}, "reward": {"items": {"arrow": 10}, "rep": 5}},
	"ninatta": {"title": "Çömlek Kili", "text": "Fırınım için 8 taş ve 4 lif lazım.",
		"need": {"items": {"stone": 8, "fiber": 4}}, "reward": {"items": {"flatbread": 3}, "rep": 5}},
}

static func main_quest(v: Dictionary) -> Dictionary:
	var i := int(v.get("quest", 0))
	return MAIN[i] if i < MAIN.size() else {}

static func count_built(structures: Dictionary, type: String) -> int:
	var n := 0
	for sid in structures:
		if structures[sid].t == type and complete(structures[sid]):
			n += 1
	return n

## Big buildings go up as a blueprint and need work ("build" steps) first.
static func complete(s: Dictionary) -> bool:
	return int(s.get("state", {}).get("build", -1)) < 0 \
		or int(s.state.build) >= int(ItemDB.BUILDABLES[s.t].get("work", 0))

## [have, need] pairs for every requirement line: [[label, have, need], ...].
static func progress(q: Dictionary, v: Dictionary, inv: Inventory, structures: Dictionary) -> Array:
	var out := []
	var need: Dictionary = q.get("need", {})
	for k in need.get("items", {}):
		out.append([ItemDB.item_name(k), inv.count(k) if inv else 0, int(need.items[k])])
	for k in need.get("kills", {}):
		var nm: String = Animals.TYPES[k].name if Animals.TYPES.has(k) else k
		out.append([TranslationServer.translate(nm), int(v.get("kills", {}).get(k, 0)), int(need.kills[k])])
	for k in need.get("built", {}):
		out.append([TranslationServer.translate(ItemDB.BUILDABLES[k].name), count_built(structures, k), int(need.built[k])])
	if need.has("rep"):
		out.append([TranslationServer.translate("İtibar"), int(v.get("rep", 0)), int(need.rep)])
	return out

static func ready(q: Dictionary, v: Dictionary, inv: Inventory, structures: Dictionary) -> bool:
	if q.is_empty():
		return false
	for line in progress(q, v, inv, structures):
		if line[1] < line[2]:
			return false
	return true

static func houses(structures: Dictionary) -> int:
	return count_built(structures, "house")

## Free beds: every house sleeps two villagers.
static func free_beds(v: Dictionary, structures: Dictionary) -> int:
	return houses(structures) * 2 - v.get("villagers", {}).size()

static func unlocked(v: Dictionary, type: String) -> bool:
	var u: String = ItemDB.BUILDABLES[type].get("unlock", "")
	return u == "" or v.get("flags", {}).get(u, false)
