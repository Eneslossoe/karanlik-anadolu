extends Node
## Host world saves as JSON in user://saves/. Players are keyed by name so a
## returning player gets their inventory, stats and position back.

const DIR := "user://saves"
const VERSION := 1

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)

func slot_path(slot: String) -> String:
	return "%s/%s.json" % [DIR, slot.validate_filename()]

func save_world(slot: String, data: Dictionary) -> Error:
	data["save_version"] = VERSION
	data["saved_at"] = Time.get_datetime_string_from_system()
	var tmp := slot_path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	# Write-then-rename so a crash never leaves a half written save.
	return DirAccess.rename_absolute(tmp, slot_path(slot))

func load_world(slot: String) -> Dictionary:
	if not FileAccess.file_exists(slot_path(slot)):
		return {}
	var txt := FileAccess.get_file_as_string(slot_path(slot))
	var d = JSON.parse_string(txt)
	return d if d is Dictionary else {}

func list_slots() -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(DIR)
	if d:
		for f in d.get_files():
			if f.ends_with(".json"):
				out.append(f.get_basename())
	return out

func has_slot(slot: String) -> bool:
	return FileAccess.file_exists(slot_path(slot))

func delete_slot(slot: String) -> void:
	DirAccess.remove_absolute(slot_path(slot))

## Lightweight summary for the load screen.
func slot_info(slot: String) -> Dictionary:
	var d := load_world(slot)
	if d.is_empty():
		return {}
	return {"slot": slot, "saved_at": str(d.get("saved_at", "")), "seed": int(d.get("seed", 0)),
		"day": int(d.get("day", 1)), "players": d.get("players", {}).size(),
		"mtime": FileAccess.get_modified_time(slot_path(slot))}

## All saves, newest first.
func list_infos() -> Array:
	var out := []
	for s in list_slots():
		var i := slot_info(s)
		if not i.is_empty():
			out.append(i)
	out.sort_custom(func(a, b): return a.mtime > b.mtime)
	return out

## A slot name not yet used, based on `base`.
func free_slot(base: String) -> String:
	base = base.strip_edges().validate_filename()
	if base == "":
		base = "dunya"
	var s := base
	var n := 2
	while has_slot(s):
		s = "%s_%d" % [base, n]
		n += 1
	return s
