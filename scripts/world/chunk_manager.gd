class_name ChunkManager
extends Node3D
## Regional streaming + LOD.
##  * Low LOD terrain mesh for every chunk (built once).
##  * High LOD terrain, interactive resource nodes and grass only for chunks
##    near the local player; freed again when the player moves away.
##  * Distant trees/rocks are drawn as cheap MultiMesh copies per chunk.

const LOAD_R := 110.0      ## chunk centre distance to load detail
const UNLOAD_R := 150.0
const GRASS_R := 75.0
const COUNT := TerrainGen.HALF * 2 / TerrainGen.CHUNK  ## chunks per side

var world: Node
var tg: TerrainGen
var terrain_mat: ShaderMaterial
var chunks := {}            ## Vector2i -> {"low", "high", "far", "res": {}, "grass", "resources": []}
var _timer := 0.0
var view_dist := 450.0
var grass_density := 1.0
var _far_meshes := {}       ## model id -> [Mesh, Transform3D]

func setup(p_world: Node, p_tg: TerrainGen) -> void:
	world = p_world
	tg = p_tg
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://assets/shaders/terrain.gdshader")
	var nt := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.frequency = 0.01
	n.fractal_octaves = 5
	nt.noise = n
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	terrain_mat.set_shader_parameter("noise_tex", nt)
	terrain_mat.set_shader_parameter("detail_tex", AssetLibrary.noise_tex())
	terrain_mat.set_shader_parameter("water_level", TerrainGen.WATER)
	terrain_mat.set_shader_parameter("settlement", TerrainGen.SETTLEMENT)
	for cz in COUNT:
		for cx in COUNT:
			var key := Vector2i(cx, cz)
			var low := MeshInstance3D.new()
			low.mesh = tg.build_chunk_mesh(cx, cz, 8)
			low.material_override = terrain_mat
			low.name = "T%d_%d" % [cx, cz]
			add_child(low)
			chunks[key] = {"low": low, "high": null, "far": null, "grass": null,
				"res": {}, "resources": []}
	apply_settings()

func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + TerrainGen.HALF) / TerrainGen.CHUNK), 0, COUNT - 1),
		clampi(int((p.z + TerrainGen.HALF) / TerrainGen.CHUNK), 0, COUNT - 1))

func chunk_center(k: Vector2i) -> Vector3:
	var x := k.x * TerrainGen.CHUNK - TerrainGen.HALF + TerrainGen.CHUNK * 0.5
	var z := k.y * TerrainGen.CHUNK - TerrainGen.HALF + TerrainGen.CHUNK * 0.5
	return Vector3(x, tg.height_at(x, z), z)

func register_resource(id: int, p: Vector3) -> void:
	chunks[chunk_of(p)].resources.append(id)

func build_far() -> void:
	for k in chunks:
		_build_far(k)

func apply_settings() -> void:
	var c: Dictionary = Settings.current()
	view_dist = c.view_dist
	grass_density = c.grass
	for k in chunks:
		var ch: Dictionary = chunks[k]
		ch.low.visibility_range_end = view_dist + 200.0
		if ch.far:
			for mmi in ch.far.get_children():
				mmi.visibility_range_end = view_dist
	# Force grass rebuild with the new density.
	for k in chunks:
		if chunks[k].grass:
			chunks[k].grass.queue_free()
			chunks[k].grass = null

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.4
	var focus: Variant = _focus()
	if focus == null:
		return
	for k in chunks:
		var ch: Dictionary = chunks[k]
		var c := chunk_center(k)
		var d := Vector2(c.x, c.z).distance_to(Vector2(focus.x, focus.z))
		if d < LOAD_R and ch.high == null:
			_load(k)
		elif d > UNLOAD_R and ch.high != null:
			_unload(k)
		if ch.high != null:
			if d < GRASS_R and ch.grass == null and grass_density > 0.0:
				_build_grass(k)
			elif d > GRASS_R + 20.0 and ch.grass != null:
				ch.grass.queue_free()
				ch.grass = null

func _focus() -> Variant:
	if Game.local_player and is_instance_valid(Game.local_player):
		return Game.local_player.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else null

## Loads everything around a position immediately (used on spawn).
func force_load_around(p: Vector3) -> void:
	for k in chunks:
		var c := chunk_center(k)
		if Vector2(c.x, c.z).distance_to(Vector2(p.x, p.z)) < LOAD_R and chunks[k].high == null:
			_load(k)

func is_loaded(k: Vector2i) -> bool:
	return chunks[k].high != null

func _load(k: Vector2i) -> void:
	var ch: Dictionary = chunks[k]
	var hi := MeshInstance3D.new()
	hi.mesh = tg.build_chunk_mesh(k.x, k.y, 2)
	hi.material_override = terrain_mat
	add_child(hi)
	ch.high = hi
	ch.low.visible = false
	if ch.far:
		ch.far.visible = false
	for id in ch.resources:
		refresh_resource(id)

func _unload(k: Vector2i) -> void:
	var ch: Dictionary = chunks[k]
	ch.high.queue_free()
	ch.high = null
	ch.low.visible = true
	if ch.far:
		ch.far.visible = true
	for id in ch.res.keys():
		ch.res[id].queue_free()
	ch.res.clear()
	if ch.grass:
		ch.grass.queue_free()
		ch.grass = null

## Creates/removes the interactive node for a resource after a state change.
func resource_node(id: int) -> Node3D:
	var ch: Dictionary = chunks[chunk_of(world.resources[id].p)]
	return ch.res.get(id)

func refresh_resource(id: int) -> void:
	var r: Dictionary = world.resources[id]
	var fx: bool = world.take_resource_fx(id)
	var k := chunk_of(r.p)
	var ch: Dictionary = chunks[k]
	if ch.high == null:
		return
	var alive: bool = world.resource_alive(id)
	if alive and not ch.res.has(id):
		ch.res[id] = world.make_resource_node(id)
		add_child(ch.res[id])
	elif not alive and ch.res.has(id):
		if fx:
			Fx.destroy(ch.res[id], r.t)
		else:
			ch.res[id].queue_free()
		ch.res.erase(id)

func _far_mesh(model: String) -> Array:
	if not _far_meshes.has(model):
		var n := AssetLibrary.instance(model)
		var mis := n.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			_far_meshes[model] = [null, Transform3D()]
		else:
			var mi: MeshInstance3D = mis[0]
			var xf := Transform3D()
			var cur: Node = mi
			while cur != n and cur is Node3D:
				xf = (cur as Node3D).transform * xf
				cur = cur.get_parent()
			_far_meshes[model] = [mi.mesh, xf]
		n.free()
	return _far_meshes[model]

func _build_far(k: Vector2i) -> void:
	var ch: Dictionary = chunks[k]
	var by_model := {}
	for id in ch.resources:
		var r: Dictionary = world.resources[id]
		if r.t in ["berry_bush", "mushroom", "pebbles", "fiber_plant"]:
			continue
		by_model.get_or_add(world.resource_model(id), []).append(id)
	if by_model.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Far%d_%d" % [k.x, k.y]
	for model in by_model:
		var fm := _far_mesh(model)
		if fm[0] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = fm[0]
		mm.instance_count = by_model[model].size()
		var i := 0
		for id in by_model[model]:
			var r: Dictionary = world.resources[id]
			mm.set_instance_transform(i, world.resource_transform(id) * fm[1])
			i += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view_dist
		holder.add_child(mmi)
	add_child(holder)
	ch.far = holder
	holder.visible = ch.high == null

## Ground decoration (Quaternius grass, flowers, ferns, pebbles) as one
## MultiMesh per decoration type per chunk, each with its own cull distance.
func _build_grass(k: Vector2i) -> void:
	var ch: Dictionary = chunks[k]
	var holder := Node3D.new()
	holder.name = "Decor%d_%d" % [k.x, k.y]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, tg.seed))
	var x0 := k.x * TerrainGen.CHUNK - TerrainGen.HALF
	var z0 := k.y * TerrainGen.CHUNK - TerrainGen.HALF
	for id in AssetLibrary.DECOR:
		var d: Dictionary = AssetLibrary.DECOR[id]
		var fm := _far_mesh(id)
		if fm[0] == null:
			continue
		var target := int(TerrainGen.CHUNK * TerrainGen.CHUNK * d.density * grass_density)
		var xfs: Array[Transform3D] = []
		for i in target:
			var x := x0 + rng.randf() * TerrainGen.CHUNK
			var z := z0 + rng.randf() * TerrainGen.CHUNK
			if tg.slope_at(x, z) > 0.28 or tg.river_dist(x, z) < 8.0:
				continue
			var f := tg.forest.get_noise_2d(x, z)
			if d.get("forest", false) and f < 0.1:
				continue
			if f < -0.35 and rng.randf() < 0.6:
				continue
			if tg.in_settlement(x, z, -12.0) and rng.randf() < 0.85:
				continue
			var s: float = d.scale * rng.randf_range(0.75, 1.3)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			xfs.append(Transform3D(b, Vector3(x, tg.height_at(x, z) - 0.04, z)) * fm[1])
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = fm[0]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = d.range
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mmi)
	_build_river_decor(holder, rng, x0, z0)
	add_child(holder)
	ch.grass = holder

## River bed and banks: stones and pebbles under the water, reed-like tall grass
## along the waterline, bushes on the banks (Quaternius Stylized Nature, CC0).
const RIVER_DECOR := [
	# models, density per m2, river distance band, scale range, sink, visible range, only below height
	[["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_4", "Pebble_Square_2", "Pebble_Square_4", "Pebble_Square_6"],
		0.22, Vector2(0.0, 10.0), Vector2(2.2, 4.8), 0.04, 60.0, 99.0],
	[["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], 0.012, Vector2(0.0, 11.5), Vector2(0.25, 0.7), 0.2, 110.0, 99.0],
	[["RockPath_Round_Wide", "RockPath_Square_Wide", "RockPath_Round_Thin"], 0.02, Vector2(2.0, 9.0), Vector2(1.0, 1.8), 0.03, 70.0, 99.0],
	[["Grass_Wispy_Tall", "Grass_Common_Tall"], 0.5, Vector2(7.0, 12.5), Vector2(0.9, 1.5), 0.05, 75.0, TerrainGen.WATER + 0.9],
	[["Plant_7_Big", "Plant_1_Big", "Bush_Common"], 0.025, Vector2(10.0, 16.0), Vector2(0.5, 0.9), 0.05, 90.0, 99.0],
]

func _build_river_decor(holder: Node3D, rng: RandomNumberGenerator, x0: float, z0: float) -> void:
	var c := float(TerrainGen.CHUNK)
	if tg.river_dist(x0 + c * 0.5, z0 + c * 0.5) > c * 0.5 + 60.0:
		return
	for spec in RIVER_DECOR:
		var models: Array = spec[0]
		var band: Vector2 = spec[2]
		var sc: Vector2 = spec[3]
		var by_model := {}
		var tries := int(c * c * float(spec[1]) * maxf(grass_density, 0.5))
		for i in tries:
			var x := x0 + rng.randf() * c
			var z := z0 + rng.randf() * c
			var d := tg.river_dist(x, z)
			if d < band.x or d > band.y:
				continue
			var h := tg.height_at(x, z)
			if h > float(spec[6]):
				continue
			var m: String = models[rng.randi() % models.size()]
			var s := rng.randf_range(sc.x, sc.y)
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
			b = b.scaled(Vector3.ONE * s)
			by_model.get_or_add(m, []).append(Transform3D(b, Vector3(x, h - float(spec[4]) * s, z)))
		for m in by_model:
			var fm := _far_mesh(m)
			if fm[0] == null:
				continue
			var xfs: Array = by_model[m]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = fm[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * (fm[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = float(spec[5])
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			holder.add_child(mmi)
