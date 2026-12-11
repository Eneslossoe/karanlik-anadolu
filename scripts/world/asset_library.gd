class_name AssetLibrary
extends RefCounted
## Single place that maps logical asset ids to real models or placeholders.
## To replace a placeholder: drop a GLB into assets/models/ and add it to MODELS.
## Everything built by a _ph_* function is a PLACEHOLDER (see docs/ASSETS.md).

const MODELS := {
	"boulder": "res://assets/models/meshy/boulder.glb",
	"rock_cluster": "res://assets/models/meshy/rock_cluster.glb",
	"olive_tree": "res://assets/models/meshy/olive_tree.glb",
	"cypress_tree": "res://assets/models/meshy/cypress_tree.glb",
	"well": "res://assets/models/meshy/well.glb",
	"campfire_cauldron": "res://assets/models/meshy/campfire_cauldron.glb",
	"crates_barrel": "res://assets/models/meshy/crates_barrel.glb",
	"amphorae": "res://assets/models/meshy/amphorae.glb",
	"bed_cot": "res://assets/models/meshy/bed_cot.glb",
	"mountain_peak": "res://assets/models/meshy/mountain_peak.glb",
	"horse": "res://assets/models/meshy/horse.glb",
	"storage": "res://assets/models/quaternius/props/Chest_Wood.gltf",
	"shelter": "res://assets/models/quaternius/props/Stall_Empty.gltf",
	# User supplied (Tripo) models.
	"mushroom": "res://assets/models/user/mushroom.glb",
	"ogre": "res://assets/models/user/ogre.glb",
	"cyclops": "res://assets/models/user/cyclops.glb",
	# The same models rigged and animated (Tripo auto-rig + preset motions).
	"cyclops_rig": "res://assets/models/monsters/cyclops.glb",
	"ogre_rig": "res://assets/models/monsters/ogre.glb",
}

const QUATERNIUS := "res://assets/models/quaternius/nature/%s.gltf"
## Searched in order for an asset id: <dir>/<id>.gltf, then .fbx.
const PACK_DIRS := ["res://assets/models/quaternius/nature", "res://assets/models/quaternius/village",
	"res://assets/models/quaternius/props", "res://assets/models/quaternius/ruins",
	"res://assets/models/quaternius/survival", "res://assets/models/quaternius/weapons",
	"res://assets/models/quaternius/animals"]

## Visual variants per resource / decoration type (Quaternius Stylized Nature, CC0).
const VARIANTS := {
	"common_tree": ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"],
	"pine": ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"],
	"twisted_tree": ["TwistedTree_1", "TwistedTree_2", "TwistedTree_3", "TwistedTree_4", "TwistedTree_5"],
	"dead_tree": ["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5"],
	"rock": ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"],
	"pebbles": ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Square_1", "Pebble_Square_3", "Pebble_Square_5"],
	"berry_bush": ["Bush_Common_Flowers"],
	"fiber_plant": ["Plant_1_Big", "Plant_7_Big", "Bush_Common"],
	"mushroom": ["Mushroom_Common", "Mushroom_Laetiporus"],
}
## Uniform scale applied on top of the per-instance random scale.
const TYPE_SCALE := {"twisted_tree": 0.45, "pebbles": 2.6, "mushroom": 0.9, "rock": 1.0,
	"dead_tree": 0.8, "fiber_plant": 0.7}

## Ground decoration drawn with MultiMesh (no collision).
const DECOR := {
	"Grass_Common_Short": {"density": 0.10, "scale": 0.45, "range": 55.0},
	"Grass_Wispy_Short": {"density": 0.05, "scale": 0.5, "range": 55.0},
	"Grass_Common_Tall": {"density": 0.025, "scale": 0.5, "range": 60.0},
	"Clover_1": {"density": 0.02, "scale": 0.5, "range": 45.0},
	"Flower_3_Group": {"density": 0.006, "scale": 0.4, "range": 70.0},
	"Flower_4_Group": {"density": 0.006, "scale": 0.4, "range": 70.0},
	"Fern_1": {"density": 0.006, "scale": 0.7, "range": 70.0, "forest": true},
	"Pebble_Round_3": {"density": 0.004, "scale": 1.0, "range": 40.0},
}

static var _path_cache := {}

static func pack_path(id: String) -> String:
	if _path_cache.has(id):
		return _path_cache[id]
	var found := ""
	for d in PACK_DIRS:
		for ext in [".gltf", ".fbx", ".glb"]:
			if ResourceLoader.exists(d + "/" + id + ext):
				found = d + "/" + id + ext
				break
		if found != "":
			break
	_path_cache[id] = found
	return found

static func exists(id: String) -> bool:
	return MODELS.has(id) or pack_path(id) != ""

static var _mesh_cache := {}

## All meshes of a model with their transform relative to the model root.
## Used for MultiMesh batching of repeated pieces.
static func meshes_of(id: String) -> Array:
	if _mesh_cache.has(id):
		return _mesh_cache[id]
	var out := []
	var n := instance(id)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var cur: Node = mi
		while cur != n and cur is Node3D:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		out.append([mi.mesh, xf])
	n.free()
	_mesh_cache[id] = out
	return out

static func model_for(type: String, variant: int) -> String:
	var v: Array = VARIANTS.get(type, [type])
	return v[variant % v.size()]

static var _cache := {}
static var _shape_cache := {}
static var _noise_tex: NoiseTexture2D

static func instance(id: String) -> Node3D:
	if MODELS.has(id) and ResourceLoader.exists(MODELS[id]):
		if not _cache.has(id):
			_cache[id] = load(MODELS[id])
		var n: Node3D = _cache[id].instantiate()
		n.name = id
		return n
	var qp := pack_path(id)
	if qp != "":
		if not _cache.has(id):
			_cache[id] = load(qp)
		var q: Node3D = _cache[id].instantiate()
		q.name = id
		return q
	match id:
		"berry_bush": return _ph_bush()
		"campfire": return _ph_campfire()
		"shelter": return _ph_shelter()
	push_warning("AssetLibrary: missing asset '%s', using box placeholder" % id)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	return mi

## Convex collision built from the model's meshes (cached per model).
static func convex_shape(id: String, node: Node3D) -> Shape3D:
	if _shape_cache.has(id):
		return _shape_cache[id]
	var pts := PackedVector3Array()
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = mi.mesh
		var xf: Transform3D = node.global_transform.affine_inverse() * mi.global_transform \
			if node.is_inside_tree() else mi.transform
		for s in m.get_surface_count():
			var v: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), maxi(1, v.size() / 400)):
				pts.append(xf * v[i])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	_shape_cache[id] = shape
	return shape

static func noise_tex() -> NoiseTexture2D:
	if _noise_tex == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.02
		n.fractal_octaves = 5
		_noise_tex = NoiseTexture2D.new()
		_noise_tex.noise = n
		_noise_tex.seamless = true
		_noise_tex.width = 256
		_noise_tex.height = 256
		_noise_tex.generate_mipmaps = true
	return _noise_tex

static func mat(color: Color, rough := 0.9, triplanar_scale := 0.5) -> StandardMaterial3D:
	# Stylized: flat colour with a faint large-scale variation.
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = maxf(rough, 0.85)
	m.metallic_specular = 0.2
	return m

static func _mi(mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	return mi

# ---------------------------------------------------------------- placeholders

## PLACEHOLDER: berry bush (cluster of leaf spheres with red berries).
static func _ph_bush() -> Node3D:
	var root := Node3D.new()
	root.name = "berry_bush"
	var leaf := mat(Color(0.22, 0.3, 0.12), 0.95, 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		var s := SphereMesh.new()
		var r := rng.randf_range(0.35, 0.6)
		s.radius = r
		s.height = r * 1.6
		s.radial_segments = 10
		s.rings = 6
		root.add_child(_mi(s, leaf, Vector3(rng.randf_range(-0.5, 0.5), r * 0.7, rng.randf_range(-0.5, 0.5))))
	var berry := mat(Color(0.5, 0.05, 0.15), 0.4)
	var bm := SphereMesh.new()
	bm.radius = 0.05
	bm.height = 0.1
	for i in 14:
		var a := rng.randf() * TAU
		root.add_child(_mi(bm, berry, Vector3(cos(a) * 0.65, rng.randf_range(0.3, 0.9), sin(a) * 0.65)))
	return root

## PLACEHOLDER: stone ring, crossed logs, flames, light.
static func _ph_campfire() -> Node3D:
	var root := Node3D.new()
	root.name = "campfire"
	# Stone ring: Quaternius pebbles.
	for i in 9:
		var a := TAU * i / 9.0
		var peb := instance("Pebble_Round_%d" % (i % 5 + 1))
		peb.position = Vector3(cos(a) * 0.6, 0, sin(a) * 0.6)
		peb.rotation.y = a
		peb.scale = Vector3.ONE * 2.0
		root.add_child(peb)
	var wood := mat(Color(0.32, 0.22, 0.13), 0.95, 3.0)
	var log := CylinderMesh.new()
	log.top_radius = 0.06
	log.bottom_radius = 0.07
	log.height = 0.9
	for i in 4:
		var a := TAU * i / 4.0 + 0.3
		var mi := _mi(log, wood, Vector3(cos(a) * 0.15, 0.22, sin(a) * 0.15))
		mi.rotation = Vector3(0.0, -a, 0.0)
		mi.rotate_object_local(Vector3.FORWARD, 1.15)
		root.add_child(mi)
	var fire := Node3D.new()
	fire.name = "Fire"
	root.add_child(fire)
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.0))
	curve.curve = c
	pm.scale_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	grad.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.45)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	var flame := GradientTexture2D.new()
	var fg := Gradient.new()
	fg.set_color(0, Color(1, 1, 1, 1))
	fg.set_color(1, Color(1, 1, 1, 0))
	flame.gradient = fg
	flame.fill = GradientTexture2D.FILL_RADIAL
	flame.fill_from = Vector2(0.5, 0.5)
	flame.fill_to = Vector2(0.5, 0.0)
	fm.albedo_texture = flame
	q.material = fm
	p.draw_pass_1 = q
	p.position.y = 0.2
	fire.add_child(p)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.shadow_enabled = true
	light.position.y = 0.7
	fire.add_child(light)
	return root

## PLACEHOLDER: lean-to shelter of poles with a thatched (fiber) roof.
static func _ph_shelter() -> Node3D:
	var root := Node3D.new()
	root.name = "shelter"
	var wood := mat(Color(0.36, 0.25, 0.15), 0.95, 3.0)
	var thatch := mat(Color(0.55, 0.47, 0.27), 1.0, 4.0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.08
	pole.height = 2.4
	for x in [-1.4, 1.4]:
		root.add_child(_mi(pole, wood, Vector3(x, 1.2, -1.0)))
	var ridge := CylinderMesh.new()
	ridge.top_radius = 0.07
	ridge.bottom_radius = 0.07
	ridge.height = 3.2
	root.add_child(_mi(ridge, wood, Vector3(0, 2.35, -1.0), Vector3(0, 0, PI / 2)))
	var rafter := CylinderMesh.new()
	rafter.top_radius = 0.05
	rafter.bottom_radius = 0.06
	rafter.height = 2.9
	for i in 6:
		var x := -1.4 + i * 0.56
		root.add_child(_mi(rafter, wood, Vector3(x, 1.18, 0.15), Vector3(-0.9, 0, 0)))
	var roof := BoxMesh.new()
	roof.size = Vector3(3.2, 0.12, 2.9)
	root.add_child(_mi(roof, thatch, Vector3(0, 1.3, 0.2), Vector3(0.67, 0, 0)))
	var bed := BoxMesh.new()
	bed.size = Vector3(2.4, 0.15, 1.4)
	root.add_child(_mi(bed, thatch, Vector3(0, 0.07, 0.3)))
	return root
