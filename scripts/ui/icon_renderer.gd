extends Node
## Offline tool (main.gd --icons DIR): renders an inventory icon for every
## item and buildable from the game's own low-poly models, so icons match the
## art style. Output: DIR/<id>.png, 128x128 with transparent background.

const W := "res://assets/models/quaternius/weapons/%s.glb"

## id -> [source, rotation (deg), scale]. Source is an AssetLibrary id, a weapon
## file ("w:Name") or a procedural builder ("p:name").
const SPECS := {
	"wood": ["p:logs", Vector3(0, 20, 0), 1.0],
	"stone": ["Rock_Medium_1", Vector3(0, 30, 0), 1.0],
	"fiber": ["p:fiber", Vector3(0, 0, 0), 1.0],
	"berries": ["p:berries", Vector3(0, 0, 0), 1.0],
	"mushroom": ["mushroom", Vector3(0, 30, 0), 1.0],
	"flatbread": ["p:bread", Vector3(0, 0, 0), 0.85],
	"water_skin": ["p:skin_full", Vector3(0, 30, 0), 1.0],
	"empty_skin": ["p:skin_empty", Vector3(0, 30, 0), 1.0],
	"stone_axe": ["w:Axe_Small", Vector3(0, 90, -40), 1.0],
	"stone_pick": ["w:Hammer_Small", Vector3(0, 90, -40), 1.0],
	"spear": ["w:Spear", Vector3(0, 90, -45), 1.0],
	"knife": ["w:Dagger", Vector3(0, 90, -45), 1.0],
	"bow": ["w:Bow_Wooden", Vector3(0, 90, -40), 1.0],
	"arrow": ["p:arrows", Vector3(0, 0, 0), 1.0],
	"raw_meat": ["p:meat_raw", Vector3(0, 0, 0), 1.0],
	"cooked_meat": ["p:meat_cooked", Vector3(0, 0, 0), 1.0],
	"hide": ["p:hide", Vector3(55, 25, 0), 1.0],
	"wool": ["p:wool", Vector3(0, 0, 0), 1.0],
	"salve": ["Pot_1", Vector3(0, 30, 0), 1.0],
	"campfire": ["campfire", Vector3(0, 20, 0), 1.0],
	"shelter": ["shelter", Vector3(0, 30, 0), 1.0],
	"storage": ["storage", Vector3(0, 30, 0), 1.0],
	"bronze_axe": ["wb:Axe_Small", Vector3(0, 90, -40), 1.0],
	"bronze_pick": ["wb:Hammer_Small", Vector3(0, 90, -40), 1.0],
	"bronze_sword": ["wb:Sword", Vector3(0, 90, -45), 1.0],
	"trap": ["Cage_Small", Vector3(0, 30, 0), 1.0],
	"house": ["b:house", Vector3(0, 30, 0), 1.0],
	"fence": ["b:fence", Vector3(0, 30, 0), 1.0],
	"wall": ["b:wall", Vector3(0, 30, 0), 1.0],
	"grain": ["k:crops_wheatStageB", Vector3(0, 30, 0), 1.0],
	"grain_seed": ["Bag", Vector3(0, 30, 0), 1.0],
	"field": ["b:field", Vector3(0, 30, 0), 1.0],
	"silver": ["Coin_Pile", Vector3(0, 30, 0), 0.9],
	"hammer": ["p:hammer", Vector3(0, 0, 0), 1.0],
	"rope": ["Rope_1", Vector3(0, 30, 0), 1.0],
	"plank": ["p:planks", Vector3(0, 25, 0), 1.0],
	"copper_ore": ["p:copper_ore", Vector3(0, 30, 0), 1.0],
	"tin": ["p:tin", Vector3(0, 30, 0), 1.0],
	"bronze": ["p:ingots", Vector3(0, 25, 0), 1.0],
	"leather": ["p:leather", Vector3(0, 0, 0), 1.0],
	"fur_cloak": ["p:cloak", Vector3(0, 20, 0), 1.0],
	"leather_armor": ["p:vest", Vector3(0, 20, 0), 1.0],
	"bronze_spear": ["wb:Spear", Vector3(0, 90, -45), 1.0],
	"milk": ["Bucket_Wooden_1", Vector3(0, 30, 0), 1.0],
	"cheese": ["p:cheese", Vector3(0, 30, 0), 1.0],
	"stew": ["Cauldron", Vector3(0, 30, 0), 1.0],
	"porridge": ["p:bowl", Vector3(0, 30, 0), 1.0],
	"beer": ["Mug", Vector3(0, 30, 0), 1.0],
	"woodshed": ["b:woodshed", Vector3(0, 30, 0), 1.0],
	"forager_hut": ["b:forager_hut", Vector3(0, 30, 0), 1.0],
	"quarry": ["b:quarry", Vector3(0, 30, 0), 1.0],
	"hunter_lodge": ["b:hunter_lodge", Vector3(0, 30, 0), 1.0],
	"workshop": ["b:workshop", Vector3(0, 30, 0), 1.0],
	"well": ["b:well", Vector3(0, 30, 0), 1.0],
	"granary": ["b:granary", Vector3(0, 30, 0), 1.0],
	"kitchen": ["b:kitchen", Vector3(0, 30, 0), 1.0],
	"tannery": ["b:tannery", Vector3(0, 30, 0), 1.0],
	"pen": ["b:pen", Vector3(0, 30, 0), 1.0],
	"smithy": ["b:smithy", Vector3(0, 30, 0), 1.0],
}

var _vp: SubViewport
var _cam: Camera3D

func render_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_vp = SubViewport.new()
	_vp.size = Vector2i(256, 256)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, -30, 0)
	key.light_energy = 1.4
	_vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.45
	_vp.add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 28
	_vp.add_child(_cam)
	for id in SPECS:
		var spec: Array = SPECS[id]
		var holder := Node3D.new()
		_vp.add_child(holder)
		var n := _make(spec[0])
		holder.add_child(n)
		n.rotation_degrees = spec[1]
		var box := _aabb(holder)
		var r := box.size.length() * 0.5
		var c := box.get_center()
		var d: float = r / sin(deg_to_rad(_cam.fov * 0.5)) * 0.92 * float(spec[2])
		var dir_v := Vector3(0.55, 0.62, 1.0).normalized()
		_cam.look_at_from_position(c + dir_v * d, c)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		img.save_png(dir.path_join(id + ".png"))
		print("[ICON] ", id)
		holder.free()

func _aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _make(src: String) -> Node3D:
	if src.begins_with("w:"):
		return load(W % src.substr(2)).instantiate()
	if src.begins_with("wb:"):
		var wb: Node3D = load(W % src.substr(3)).instantiate()
		CharacterModel._bronze(wb)
		return wb
	if src.begins_with("k:"):
		var k: Node3D = load(Farming.DIR + src.substr(2) + ".glb").instantiate()
		for gi in k.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).material_override = Farming.crop_material(true)
		return k
	if src.begins_with("b:"):
		return Buildings.make_model(src.substr(2))
	if src.begins_with("p:"):
		return call("_p_" + src.substr(2))
	var n := AssetLibrary.instance(src)
	# Hide particles / lights of the campfire so the icon stays clean.
	for p in n.find_children("*", "GPUParticles3D", true, false):
		p.visible = false
	return n

# ------------------------------------------------------------------ procedural

func _m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _add(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	root.add_child(mi)

func _cyl(r: float, h: float, seg := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _sph(r: float, seg := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = seg
	s.rings = seg / 2
	return s

func _p_logs() -> Node3D:
	var n := Node3D.new()
	var bark := _m(Color(0.42, 0.27, 0.15))
	var cut := _m(Color(0.86, 0.68, 0.42))
	for p in [Vector3(-0.22, 0, 0), Vector3(0.22, 0, 0), Vector3(0, 0.36, 0)]:
		_add(n, _cyl(0.2, 1.2, 7), bark, p, Vector3(90, 0, 0))
		_add(n, _cyl(0.17, 0.02, 7), cut, p + Vector3(0, 0, 0.6), Vector3(90, 0, 0))
	return n

func _p_fiber() -> Node3D:
	var n := Node3D.new()
	var g := _m(Color(0.55, 0.62, 0.28))
	var tie := _m(Color(0.45, 0.32, 0.18))
	for i in 9:
		var a := i * 0.7
		_add(n, _cyl(0.035, 1.3, 5), g, Vector3(cos(a) * 0.08, 0, sin(a) * 0.08), Vector3(sin(a) * 9, 0, cos(a) * 9))
	_add(n, _cyl(0.16, 0.1, 8), tie, Vector3(0, 0.1, 0))
	n.rotation_degrees = Vector3(0, 0, -50)
	var h := Node3D.new()
	h.add_child(n)
	return h

func _p_berries() -> Node3D:
	var n := Node3D.new()
	var b := _m(Color(0.5, 0.06, 0.2), 0.4)
	var b2 := _m(Color(0.32, 0.05, 0.3), 0.4)
	var leaf := _m(Color(0.3, 0.5, 0.2))
	var pts := [Vector3(0, 0, 0), Vector3(0.22, 0, 0.05), Vector3(-0.2, 0, 0.08), Vector3(0.05, 0, 0.22),
		Vector3(-0.05, 0, -0.2), Vector3(0.16, 0, -0.16), Vector3(0.02, 0.2, 0.02), Vector3(-0.15, 0.17, -0.05)]
	for i in pts.size():
		_add(n, _sph(0.13), b if i % 3 else b2, pts[i])
	_add(n, BoxMesh.new(), leaf, Vector3(-0.1, 0.3, -0.15), Vector3(20, 30, 10), Vector3(0.35, 0.02, 0.18))
	return n

func _p_bread() -> Node3D:
	var n := Node3D.new()
	_add(n, _cyl(0.55, 0.1, 12), _m(Color(0.8, 0.58, 0.32)), Vector3.ZERO)
	var spot := _m(Color(0.62, 0.42, 0.2))
	for p in [Vector3(0.2, 0.045, 0.1), Vector3(-0.15, 0.045, 0.2), Vector3(-0.1, 0.045, -0.22), Vector3(0.25, 0.045, -0.2)]:
		_add(n, _cyl(0.07, 0.01, 6), spot, p)
	n.rotation_degrees = Vector3(35, 0, 0)
	var h := Node3D.new()
	h.add_child(n)
	return h

func _skin(full: bool) -> Node3D:
	var n := Node3D.new()
	var leather := _m(Color(0.55, 0.37, 0.2) if full else Color(0.45, 0.36, 0.28))
	var body := _sph(0.4, 10)
	_add(n, body, leather, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25 if full else 0.8, 0.7 if full else 0.35))
	_add(n, _cyl(0.1, 0.3, 7), leather, Vector3(0, 0.55 if full else 0.4, 0))
	_add(n, _cyl(0.12, 0.06, 7), _m(Color(0.3, 0.2, 0.12)), Vector3(0, 0.68 if full else 0.53, 0))
	if full:
		_add(n, _sph(0.12), _m(Color(0.35, 0.6, 0.95), 0.2), Vector3(0.32, -0.35, 0.3))
	return n

func _p_skin_full() -> Node3D:
	return _skin(true)

func _p_skin_empty() -> Node3D:
	return _skin(false)

func _meat(c: Color) -> Node3D:
	var n := Node3D.new()
	_add(n, _sph(0.42, 10), _m(c, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.55, 0.75))
	var bone := _m(Color(0.93, 0.9, 0.82))
	_add(n, _cyl(0.06, 0.55, 6), bone, Vector3(0.52, 0, 0), Vector3(0, 0, 90))
	_add(n, _sph(0.09), bone, Vector3(0.8, 0.05, 0.06))
	_add(n, _sph(0.09), bone, Vector3(0.8, -0.05, -0.06))
	return n

func _p_meat_raw() -> Node3D:
	return _meat(Color(0.78, 0.25, 0.25))

func _p_meat_cooked() -> Node3D:
	return _meat(Color(0.5, 0.26, 0.1))

func _p_hide() -> Node3D:
	var n := Node3D.new()
	var m := _m(Color(0.58, 0.42, 0.25))
	_add(n, BoxMesh.new(), m, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.04, 0.75))
	for p in [Vector3(0.55, 0, 0.42), Vector3(-0.55, 0, 0.42), Vector3(0.55, 0, -0.42), Vector3(-0.55, 0, -0.42)]:
		_add(n, BoxMesh.new(), m, p * 0.85, Vector3(0, 45, 0), Vector3(0.22, 0.04, 0.22))
	return n

func _p_wool() -> Node3D:
	var n := Node3D.new()
	var w := _m(Color(0.95, 0.93, 0.86))
	for p in [Vector3(0, 0, 0), Vector3(0.25, -0.05, 0.05), Vector3(-0.24, -0.04, 0.06), Vector3(0.05, 0.18, -0.05),
			Vector3(-0.08, -0.02, 0.24), Vector3(0.1, -0.03, -0.24)]:
		_add(n, _sph(0.22, 8), w, p)
	return n

func _p_arrows() -> Node3D:
	var n := Node3D.new()
	for i in 3:
		var a: Node3D = load(W % "Arrow").instantiate()
		a.position = Vector3((i - 1) * 0.12, 0, 0)
		a.rotation_degrees = Vector3(0, 90, -45 + (i - 1) * 8)
		n.add_child(a)
	return n

func _p_hammer() -> Node3D:
	var n := Node3D.new()
	_add(n, _cyl(0.05, 1.1, 6), _m(Color(0.55, 0.38, 0.2)), Vector3(0, 0, 0))
	_add(n, BoxMesh.new(), _m(Color(0.45, 0.43, 0.4), 0.6), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(0.5, 0.2, 0.2))
	n.rotation_degrees = Vector3(0, 0, -40)
	var h := Node3D.new()
	h.add_child(n)
	return h

func _p_planks() -> Node3D:
	var n := Node3D.new()
	var m := _m(Color(0.82, 0.62, 0.38))
	var m2 := _m(Color(0.74, 0.54, 0.32))
	for i in 3:
		_add(n, BoxMesh.new(), m if i % 2 == 0 else m2, Vector3(0, i * 0.11, 0), Vector3(0, (i - 1) * 9, 0), Vector3(1.3, 0.1, 0.3))
	return n

func _ore(rock: Color, fleck: Color) -> Node3D:
	var n := Node3D.new()
	var r := AssetLibrary.instance("Rock_Medium_1")
	n.add_child(r)
	var f := _m(fleck, 0.35)
	f.metallic = 0.7
	for gi in r.find_children("*", "MeshInstance3D", true, false):
		var mi := gi as MeshInstance3D
		mi.material_override = _m(rock)
		if mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		var c := box.get_center()
		var e := box.size * 0.42
		for p in [Vector3(0.6, 0.7, 0.5), Vector3(-0.5, 0.8, 0.3), Vector3(0.1, 0.9, -0.4), Vector3(0.7, 0.3, -0.3), Vector3(-0.2, 0.5, 0.8)]:
			_add(mi, _sph(box.size.x * 0.09, 6), f, c + Vector3(p.x * e.x, p.y * e.y - e.y * 0.3, p.z * e.z))
		break
	return n

func _p_copper_ore() -> Node3D:
	return _ore(Color(0.45, 0.4, 0.36), Color(0.85, 0.45, 0.2))

func _p_tin() -> Node3D:
	return _ore(Color(0.35, 0.36, 0.4), Color(0.82, 0.84, 0.88))

func _p_ingots() -> Node3D:
	var n := Node3D.new()
	var m := _m(Color(0.8, 0.52, 0.24), 0.35)
	m.metallic = 0.8
	for p in [Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), Vector3(0, 0.16, 0)]:
		_add(n, BoxMesh.new(), m, p, Vector3.ZERO, Vector3(0.34, 0.15, 0.8))
	return n

func _p_leather() -> Node3D:
	var n := Node3D.new()
	var m := _m(Color(0.42, 0.24, 0.12), 0.6)
	_add(n, _cyl(0.32, 0.9, 12), m, Vector3.ZERO, Vector3(0, 0, 90))
	_add(n, BoxMesh.new(), m, Vector3(0, -0.28, 0.3), Vector3(-15, 0, 0), Vector3(0.9, 0.03, 0.5))
	var tie := _m(Color(0.25, 0.15, 0.08))
	for x in [-0.25, 0.25]:
		_add(n, _cyl(0.335, 0.06, 12), tie, Vector3(x, 0, 0), Vector3(0, 0, 90))
	return n

func _p_cloak() -> Node3D:
	var n := Node3D.new()
	var fur := _m(Color(0.52, 0.42, 0.32))
	var c := CylinderMesh.new()
	c.top_radius = 0.22
	c.bottom_radius = 0.6
	c.height = 1.1
	c.radial_segments = 10
	_add(n, c, fur, Vector3.ZERO)
	_add(n, _cyl(0.3, 0.18, 10), _m(Color(0.88, 0.84, 0.76)), Vector3(0, 0.55, 0))
	var pin := _m(Color(0.8, 0.52, 0.24), 0.35)
	pin.metallic = 0.8
	_add(n, _sph(0.07, 6), pin, Vector3(0, 0.5, 0.3))
	return n

func _p_vest() -> Node3D:
	var n := Node3D.new()
	var m := _m(Color(0.5, 0.3, 0.16), 0.6)
	var c := CylinderMesh.new()
	c.top_radius = 0.42
	c.bottom_radius = 0.34
	c.height = 0.9
	c.radial_segments = 10
	_add(n, c, m, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.6))
	for x in [-0.42, 0.42]:
		_add(n, _sph(0.17, 8), m, Vector3(x, 0.4, 0))
	var strap := _m(Color(0.28, 0.17, 0.09))
	for y in [-0.15, 0.15]:
		_add(n, _cyl(0.43, 0.06, 10), strap, Vector3(0, y, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.62))
	_add(n, _cyl(0.2, 0.05, 10), _m(Color(0.15, 0.1, 0.06)), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.7))
	return n

func _p_cheese() -> Node3D:
	var n := Node3D.new()
	var rind := _m(Color(0.92, 0.82, 0.48), 0.6)
	_add(n, _cyl(0.5, 0.3, 14), rind, Vector3.ZERO)
	_add(n, _cyl(0.28, 0.24, 3), _m(Color(0.98, 0.93, 0.68), 0.7), Vector3(0.75, -0.03, 0.15), Vector3(0, 30, 0))
	return n

func _p_bowl() -> Node3D:
	var n := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.28
	c.height = 0.32
	c.radial_segments = 14
	_add(n, c, _m(Color(0.55, 0.36, 0.2)), Vector3.ZERO)
	_add(n, _cyl(0.45, 0.04, 14), _m(Color(0.86, 0.74, 0.5)), Vector3(0, 0.15, 0))
	_add(n, _cyl(0.03, 0.8, 5), _m(Color(0.65, 0.46, 0.26)), Vector3(0.2, 0.35, 0), Vector3(0, 0, -35))
	return n
