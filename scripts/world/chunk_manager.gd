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
var grass_mat: ShaderMaterial
var grass_mesh: ArrayMesh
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
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://assets/shaders/grass.gdshader")
	grass_mesh = _make_grass_mesh()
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
	hi.mesh = tg.build_chunk_mesh(k.x, k.y, 1)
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
func refresh_resource(id: int) -> void:
	var r: Dictionary = world.resources[id]
	var k := chunk_of(r.p)
	var ch: Dictionary = chunks[k]
	if ch.high == null:
		return
	var alive: bool = world.resource_alive(id)
	if alive and not ch.res.has(id):
		ch.res[id] = world.make_resource_node(id)
		add_child(ch.res[id])
	elif not alive and ch.res.has(id):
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
		if r.t == "berry_bush" or r.t == "mushroom":
			continue
		by_model.get_or_add(r.t, []).append(id)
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

func _build_grass(k: Vector2i) -> void:
	var ch: Dictionary = chunks[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, tg.seed))
	var target := int(TerrainGen.CHUNK * TerrainGen.CHUNK * 0.9 * grass_density)
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var x0 := k.x * TerrainGen.CHUNK - TerrainGen.HALF
	var z0 := k.y * TerrainGen.CHUNK - TerrainGen.HALF
	for i in target:
		var x := x0 + rng.randf() * TerrainGen.CHUNK
		var z := z0 + rng.randf() * TerrainGen.CHUNK
		if tg.slope_at(x, z) > 0.2 or tg.river_dist(x, z) < 9.0:
			continue
		var f := tg.forest.get_noise_2d(x * 3.0, z * 3.0)
		if f < -0.35 and rng.randf() < 0.7:
			continue
		if tg.in_settlement(x, z, -14.0) and rng.randf() < 0.8:
			continue
		var y := tg.height_at(x, z)
		var s := rng.randf_range(0.6, 1.4)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), Vector3(x, y - 0.03, z)))
		var dry := clampf(0.5 + f, 0.0, 1.0)
		cols.append(Color(0.55, 0.62, 0.45).lerp(Color(1.0, 0.92, 0.7), dry))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = grass_mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = GRASS_R
	mmi.visibility_range_end_margin = 15.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	ch.grass = mmi

## A grass tuft: 5 tapered blades. UV.y = 0 at root, 1 at tip (used for wind).
func _make_grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for b in 5:
		var a := rng.randf() * TAU
		var off := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var h := rng.randf_range(0.35, 0.6)
		var w := 0.05
		var side := Vector3(cos(a), 0, sin(a)) * w
		var lean := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.05, 0.15)
		var p0 := off - side
		var p1 := off + side
		var p2 := off + lean + Vector3(0, h, 0)
		st.set_uv(Vector2(0, 0)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p1)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(p2)
	st.generate_normals()
	return st.commit()
