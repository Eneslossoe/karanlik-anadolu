class_name Farming
extends RefCounted
## Fields and seasons, in the spirit of Medieval Dynasty: build a field
## (Tarla), sow emmer wheat seeds, water it, wait while it grows (seasons set
## the pace, nothing grows in winter), harvest grain and seeds, bake bread at
## the fire. A farmer villager tends the fields on their own.
## Crop and soil models: Kenney Nature Kit (CC0).

const DIR := "res://assets/models/kenney/crops/"
const SEASON_DAYS := 4
const SEASONS := ["İlkbahar", "Yaz", "Sonbahar", "Kış"]
const GROWTH := [1.25, 1.0, 0.6, 0.0]         ## growth speed per season
const GROW_HOURS := 30.0                     ## game hours from sowing to ripe (spring/summer, dry)
const SEEDS_TO_SOW := 3
const SIZE := 4                              ## field is SIZE x SIZE metres

static func season(day: int) -> int:
	return int(floor(float(maxi(day, 1) - 1) / SEASON_DAYS)) % 4

static func season_name(day: int) -> String:
	return SEASONS[season(day)]

## Day within the season, 1..SEASON_DAYS.
static func season_day(day: int) -> int:
	return (maxi(day, 1) - 1) % SEASON_DAYS + 1

## Growth stage shown: 0 bare soil, 1 sprouts, 2 young, 3 tall, 4 ripe.
static func stage(state: Dictionary) -> int:
	if state.get("crop", "") == "":
		return 0
	var g := float(state.get("g", 0.0))
	if g >= 1.0:
		return 4
	if g >= 0.6:
		return 3
	if g >= 0.25:
		return 2
	return 1

## Host, once per game hour: grow every sown field. Returns the ids whose
## visible stage changed.
static func grow(structures: Dictionary, day: int, hour: int) -> Array:
	var changed := []
	var mult: float = GROWTH[season(day)]
	for sid in structures:
		var s: Dictionary = structures[sid]
		if s.t != "field" or s.state.get("crop", "") == "":
			continue
		var before := stage(s.state)
		var st: Dictionary = s.state
		if float(st.get("g", 0.0)) < 1.0:
			st.g = minf(1.0, float(st.get("g", 0.0)) + mult * (1.6 if st.get("wet", false) else 1.0) / GROW_HOURS)
		if hour == 0:
			st.wet = false
		if stage(st) != before or hour == 0:
			changed.append(sid)
	return changed

# ------------------------------------------------------------------ models

static func make_model() -> Node3D:
	var root := Node3D.new()
	root.name = "field"
	var soil := _mesh("crops_dirtDoubleRow")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.29, 0.19)
	mat.roughness = 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = soil
	mm.instance_count = SIZE * SIZE
	var i := 0
	for x in SIZE:
		for z in SIZE:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x - SIZE * 0.5 + 0.5, 0.04, z - SIZE * 0.5 + 0.5)))
			i += 1
	var mi := MultiMeshInstance3D.new()
	mi.name = "Soil"
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# A low border of stakes and stones (Kenney soil tiles stand on bare ground).
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(0.36, 0.26, 0.18)
	var border := MeshInstance3D.new()
	border.name = "Border"
	var bm := BoxMesh.new()
	bm.size = Vector3(SIZE + 0.3, 0.06, SIZE + 0.3)
	border.mesh = bm
	border.material_override = edge
	border.position.y = 0.0
	root.add_child(border)
	var crop := MultiMeshInstance3D.new()
	crop.name = "Crop"
	root.add_child(crop)
	return root

## Shows the crop for a field state on a node made by make_model().
static func refresh(node: Node, state: Dictionary) -> void:
	var crop: MultiMeshInstance3D = node.find_child("Crop", true, false)
	if crop == null:
		return
	var st := stage(state)
	if crop.get_meta("stage", -1) == st and st != 0:
		return
	crop.set_meta("stage", st)
	if st == 0:
		crop.multimesh = null
		return
	var model: String = ["", "crops_leafsStageA", "crops_wheatStageA", "crops_wheatStageA", "crops_wheatStageB"][st]
	var sc: float = [0.0, 0.7, 1.25, 1.85, 1.85][st]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh(model)
	var per_row := 3 if st >= 2 else 2
	mm.instance_count = SIZE * 2 * SIZE * per_row
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(node.name)
	var i := 0
	for row in SIZE * 2:
		var z := -SIZE * 0.5 + 0.25 + row * 0.5
		for k in SIZE * per_row:
			var x := -SIZE * 0.5 + (k + 0.5) * (float(SIZE) / (SIZE * per_row)) + rng.randf_range(-0.08, 0.08)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc * rng.randf_range(0.85, 1.15))
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, 0.06, z + rng.randf_range(-0.05, 0.05))))
			i += 1
	crop.multimesh = mm
	crop.material_override = crop_material(st >= 4)
	crop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if st < 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static var _mats := {}

## Kenney's wheat is near-white; green while it grows, gold when ripe.
static func crop_material(ripe: bool) -> StandardMaterial3D:
	if not _mats.has(ripe):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.68, 0.3) if ripe else Color(0.42, 0.6, 0.24)
		m.roughness = 0.9
		_mats[ripe] = m
	return _mats[ripe]

static var _meshes := {}

static func _mesh(n: String) -> Mesh:
	if _meshes.has(n):
		return _meshes[n]
	var scene: Node = load(DIR + n + ".glb").instantiate()
	var found: Array = scene.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else BoxMesh.new()
	scene.free()
	_meshes[n] = m
	return m
