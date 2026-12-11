class_name Caves
extends Node3D
## Boss caves. Each cave has a mouth in the hills of the map and a hall: an
## enclosed rock chamber built far outside the playable map (x, z > 1000),
## so it needs no terrain and is never seen from the overworld. Entering the
## mouth moves the player into the hall; the light at the hall's far end leads
## back out. Bosses and their guards live in the halls (see Animals.TYPES,
## "cave"). Built from ready-made assets: Meshy boulders, Quaternius rocks,
## torches and props.

const CAVES := {
	"cin":  {"name": "Cin İni", "near": Vector2(-150, -240), "boss": "goblin_king",
		"needs": [], "flag": "seal_goblin", "light": Color(0.55, 1.0, 0.45),
		"text": "Goblinlerin ini. Reisleri Tepegöz'ün ilk mührünü taşıyor."},
	"dev":  {"name": "Dev'in Mağarası", "near": Vector2(175, -200), "boss": "dev",
		"needs": [], "flag": "seal_dev", "light": Color(1.0, 0.55, 0.25),
		"text": "Dev burada uyur. Boynunda ikinci mühür asılı."},
	"kara": {"name": "Kara Mağara", "near": Vector2(30, -316), "boss": "tepegoz",
		"needs": ["seal_goblin", "seal_dev"], "flag": "story_end", "light": Color(0.75, 0.35, 1.0),
		"text": "Tepegöz'ün yuvası. İki mühür olmadan kapı açılmaz."},
}
const ORDER := ["cin", "dev", "kara"]
const HALL_R := 24.0
const FAR := 1000.0          ## anything beyond this on x is inside a hall

var world: World
var tg: TerrainGen
var mouths := {}             ## id -> {p: Vector3, yaw: float}
var _rng := RandomNumberGenerator.new()

func setup(w: World) -> void:
	world = w
	tg = w.tg
	name = "Caves"

static func hall_origin(id: String) -> Vector3:
	return Vector3(1400.0 + ORDER.find(id) * 400.0, 0.0, 1400.0)

## Spot just inside the hall entrance, facing the boss.
static func hall_spawn(id: String) -> Vector3:
	return hall_origin(id) + Vector3(0, 0.3, HALL_R - 8.0)

static func boss_spot(id: String) -> Vector3:
	return hall_origin(id) + Vector3(0, 0, -9.0)

## Cave id the position is in ("" on the overworld).
static func cave_at(p: Vector3) -> String:
	if p.x < FAR:
		return ""
	for id in ORDER:
		var o := hall_origin(id)
		if Vector2(p.x - o.x, p.z - o.z).length() < HALL_R + 30.0:
			return id
	return ""

static func in_hall(id: String, p: Vector3, margin := 1.5) -> bool:
	var o := hall_origin(id)
	return Vector2(p.x - o.x, p.z - o.z).length() < HALL_R - margin

func build() -> void:
	_rng.seed = tg.seed * 17 + 3
	var i := 0
	for id in ORDER:
		_place_mouth(id, i)
		_build_hall(id)
		i += 1

# ------------------------------------------------------------------ mouth

## Finds the steepest hillside near the wanted spot and faces the mouth downhill.
func _place_mouth(id: String, idx: int) -> void:
	var c: Vector2 = CAVES[id].near
	var best := Vector3.ZERO
	var best_s := -1.0
	for k in 220:
		var x := c.x + _rng.randf_range(-45, 45)
		var z := c.y + _rng.randf_range(-45, 45)
		if absf(x) > TerrainGen.HALF - 40 or absf(z) > TerrainGen.HALF - 40:
			continue
		var h := tg.height_at(x, z)
		if h < TerrainGen.WATER + 2.0 or tg.river_dist(x, z) < 20.0 or tg.in_settlement(x, z, 30.0):
			continue
		var s := tg.slope_at(x, z)
		if s > 0.55:
			continue
		if s > best_s:
			best_s = s
			best = Vector3(x, h, z)
	if best_s < 0.0:
		best = Vector3(c.x, tg.height_at(c.x, c.y), c.y)
	var n := tg.normal_at(best.x, best.z)
	var yaw := atan2(n.x, n.z)       # faces downhill
	# Stand the mouth a little out from the slope so the rocks bury into it.
	mouths[id] = {"p": best, "yaw": yaw}
	var root := Node3D.new()
	root.name = "CaveMouth_" + id
	add_child(root)
	root.global_transform = Transform3D(Basis(Vector3.UP, yaw), best)
	# Rock arch (local +Z = out of the hill, toward the player).
	# A rocky outcrop the cave cuts into, so the mouth never stands alone on a meadow.
	_rock(root, "mountain_peak", Vector3(0, -2.5, -9.5), Vector3(26.0, 13.0, 18.0), 0.4)
	_rock(root, "rock_cluster", Vector3(-8.5, -0.8, -3.5), Vector3(7.0, 5.5, 6.0), 1.2)
	_rock(root, "rock_cluster", Vector3(8.8, -0.8, -3.2), Vector3(7.5, 6.0, 6.0), -0.7)
	_rock(root, "boulder", Vector3(-3.1, -0.4, -0.6), Vector3(3.0, 4.6, 3.4), 0.3)
	_rock(root, "boulder", Vector3(3.1, -0.4, -0.6), Vector3(3.0, 4.8, 3.4), -0.4)
	_rock(root, "rock_cluster", Vector3(0, 3.7, -1.1), Vector3(8.4, 2.6, 4.2), 0.1)
	_rock(root, "boulder", Vector3(0, -0.6, -4.2), Vector3(9.5, 9.0, 4.0), 0.0)
	_rock(root, "Rock_Medium_2", Vector3(-4.6, -0.2, 0.9), Vector3(1.6, 1.2, 1.6), 1.0)
	_rock(root, "Rock_Medium_1", Vector3(4.4, -0.2, 1.1), Vector3(1.3, 0.9, 1.4), 2.0)
	# The dark opening.
	var hole := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.4, 3.6)
	hole.mesh = qm
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.0, 0.0, 0.0)
	hole.material_override = hm
	hole.position = Vector3(0, 1.75, -1.6)
	root.add_child(hole)
	var glow := OmniLight3D.new()
	glow.light_color = CAVES[id].light
	glow.light_energy = 0.9
	glow.omni_range = 5.0
	glow.position = Vector3(0, 1.5, -0.8)
	root.add_child(glow)
	for sx in [-1.9, 1.9]:
		_torch(root, Vector3(sx, 0, 0.6), Color(1.0, 0.6, 0.25), false)
	# Entrance trigger.
	var it := Interactable.new()
	it.kind = "cave"
	it.ref = idx
	it.collision_layer = 1
	it.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.2, 3.4, 0.6)
	cs.shape = bs
	it.add_child(cs)
	it.position = Vector3(0, 1.7, -1.3)
	root.add_child(it)
	# Solid rock around the opening.
	var sb := StaticBody3D.new()
	for side in [-1.0, 1.0]:
		var wcs := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(2.6, 4.4, 3.0)
		wcs.shape = wb
		wcs.position = Vector3(side * 3.1, 2.0, -0.6)
		sb.add_child(wcs)
	var bcs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(9.0, 8.0, 3.0)
	bcs.shape = bb
	bcs.position = Vector3(0, 3.0, -3.6)
	sb.add_child(bcs)
	root.add_child(sb)

## Instances an asset and scales it to roughly `size` (metres, its AABB).
func _rock(parent: Node3D, id: String, pos: Vector3, size: Vector3, yaw: float) -> Node3D:
	var n := AssetLibrary.instance(id)
	parent.add_child(n)
	var bb := _aabb(n)
	var s := Vector3(size.x / maxf(bb.size.x, 0.01), size.y / maxf(bb.size.y, 0.01), size.z / maxf(bb.size.z, 0.01))
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(s), pos - Vector3(0, bb.position.y * s.y, 0))
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id in ["boulder", "rock_cluster", "mountain_peak"]:
		_tint(n, ROCK_TINT)
	return n

## The generated rock textures are pale; darken them to the weathered grey-brown of the hills.
const ROCK_TINT := Color(0.52, 0.47, 0.42)

static func _tint(n: Node, col: Color) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src := mi.get_active_material(si)
			if src is BaseMaterial3D:
				var dm: BaseMaterial3D = src.duplicate()
				dm.albedo_color = dm.albedo_color * col
				mi.set_surface_override_material(si, dm)

static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var xf := Transform3D()
		var cur: Node = m
		while cur != n and cur is Node3D:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var bb := xf * m.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

func _torch(parent: Node3D, pos: Vector3, col: Color, shadow: bool) -> void:
	var t := AssetLibrary.instance("Torch_Metal")
	t.position = pos
	t.scale = Vector3.ONE * 1.3
	parent.add_child(t)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 2.2
	l.omni_range = 9.0
	l.shadow_enabled = shadow and not Settings.is_mobile()
	l.position = pos + Vector3(0, 2.1, 0)
	parent.add_child(l)
	var f := GPUParticles3D.new()
	f.amount = 12
	f.lifetime = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, 2.5, 0)
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.3
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	pm.color = Color(1.0, 0.6, 0.2)
	f.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.26)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.vertex_color_use_as_albedo = true
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.material = fm
	f.draw_pass_1 = qm
	f.position = pos + Vector3(0, 1.95, 0)
	parent.add_child(f)

# ------------------------------------------------------------------ hall

func _build_hall(id: String) -> void:
	var o := hall_origin(id)
	var col: Color = CAVES[id].light
	var root := Node3D.new()
	root.name = "CaveHall_" + id
	add_child(root)
	root.position = o
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + tg.seed
	# Black dome: nothing of the sky or the far world shows inside.
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = HALL_R + 14.0
	sm.height = (HALL_R + 14.0) * 2.0
	sm.flip_faces = true
	sm.radial_segments = 24
	sm.rings = 12
	dome.mesh = sm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.01, 0.01, 0.012)
	dome.material_override = dm
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dome)
	# Floor.
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALL_R * 2.6, HALL_R * 2.6)
	pm.subdivide_width = 12
	pm.subdivide_depth = 12
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.34, 0.3, 0.27)
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.08
	nt.noise = fn
	nt.seamless = true
	fmat.albedo_texture = nt
	fmat.uv1_scale = Vector3(6, 6, 6)
	fmat.roughness = 1.0
	floor_mi.material_override = fmat
	root.add_child(floor_mi)
	var sb := StaticBody3D.new()
	sb.name = "HallBody"
	var fcs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(HALL_R * 2.6, 1.0, HALL_R * 2.6)
	fcs.shape = fb
	fcs.position = Vector3(0, -0.5, 0)
	sb.add_child(fcs)
	# Walls: a ring of colliders inside a ring of big rocks.
	var segs := 28
	for k in segs:
		var a := TAU * k / segs
		var wcs := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(2.0 * PI * HALL_R / segs + 0.6, 14.0, 1.0)
		wcs.shape = wb
		wcs.transform = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * (HALL_R + 0.5) + Vector3(0, 7, 0))
		sb.add_child(wcs)
	var roof := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(HALL_R * 2.6, 1.0, HALL_R * 2.6)
	roof.shape = rb
	roof.position = Vector3(0, 13.0, 0)
	sb.add_child(roof)
	root.add_child(sb)
	var rocks := ["boulder", "rock_cluster", "Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]
	for k in 26:
		var a := TAU * k / 26.0 + rng.randf_range(-0.06, 0.06)
		var r := HALL_R + rng.randf_range(2.0, 4.0)
		var h := rng.randf_range(9.0, 15.0)
		_rock(root, rocks[k % rocks.size()], Vector3(sin(a) * r, -0.5, cos(a) * r),
			Vector3(rng.randf_range(7.0, 10.0), h, rng.randf_range(6.0, 8.0)), a + PI)
	# Overhanging rocks above, so the hall reads as a cave from below.
	for k in 9:
		var a := TAU * k / 9.0
		var r := rng.randf_range(6.0, HALL_R - 2.0)
		var top := _rock(root, rocks[k % 2], Vector3(sin(a) * r, 13.5, cos(a) * r),
			Vector3(rng.randf_range(10, 16), 4.0, rng.randf_range(10, 16)), rng.randf() * TAU)
		top.rotation.x = PI   # hang upside down
	# Stalagmites and rubble (no collision for the small ones).
	for k in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10.0, HALL_R - 3.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if p.distance_to(Vector3(0, 0, HALL_R - 5.0)) < 6.0 or p.distance_to(Vector3(0, 0, -9.0)) < 6.0:
			continue
		_rock(root, rocks[2 + k % 3], p, Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(1.2, 3.6), rng.randf_range(0.6, 1.4)), rng.randf() * TAU)
	# Torches around the hall and a fire pit in front of the boss.
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		_torch(root, Vector3(sin(a), 0, cos(a)) * (HALL_R - 1.8), Color(1.0, 0.62, 0.3), k % 3 == 0)
	var mood := OmniLight3D.new()
	mood.light_color = col
	mood.light_energy = 2.5
	mood.omni_range = 18.0
	mood.position = Vector3(0, 7.0, -9.0)
	root.add_child(mood)
	for prop in [["Chest_Wood", Vector3(4.5, 0, -14.0), 0.5], ["Coin_Pile", Vector3(3.2, 0, -15.0), 0.0],
			["Cauldron", Vector3(-5.0, 0, -12.5), 0.0], ["Vase_Rubble_Medium", Vector3(-7.0, 0, -8.0), 1.0],
			["Banner_2", Vector3(-2.5, 0, -18.5), 0.0], ["Banner_2", Vector3(2.5, 0, -18.5), 0.0]]:
		if AssetLibrary.exists(prop[0]):
			var pn := AssetLibrary.instance(prop[0])
			pn.position = prop[1]
			pn.rotation.y = prop[2]
			pn.scale = Vector3.ONE * 1.4
			root.add_child(pn)
	# Way out: a shaft of daylight at the entrance end.
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.6
	cm.height = 12.0
	shaft.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(1.0, 0.95, 0.8, 0.16)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Fade out near the camera so standing in the beam doesn't wash out the view.
	smat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	smat.distance_fade_min_distance = 2.0
	smat.distance_fade_max_distance = 6.0
	shaft.material_override = smat
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = Vector3(0, 6.0, HALL_R - 2.0)
	root.add_child(shaft)
	var day := OmniLight3D.new()
	day.light_color = Color(1.0, 0.95, 0.85)
	day.light_energy = 1.4
	day.omni_range = 7.0
	day.position = Vector3(0, 2.0, HALL_R - 2.0)
	root.add_child(day)
	var it := Interactable.new()
	it.kind = "cave_exit"
	it.ref = ORDER.find(id)
	it.collision_layer = 1
	it.collision_mask = 0
	var ics := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.2
	cyl.height = 3.0
	ics.shape = cyl
	it.add_child(ics)
	it.position = Vector3(0, 1.5, HALL_R - 2.0)
	root.add_child(it)

# ------------------------------------------------------------------ queries

func is_open(id: String) -> bool:
	for f in CAVES[id].needs:
		if not world.village.get("flags", {}).get(f, false):
			return false
	return true

func mouth_exit(id: String) -> Vector3:
	var m: Dictionary = mouths[id]
	var yaw: float = m.yaw
	var p: Vector3 = m.p + Vector3(sin(yaw), 0, cos(yaw)) * 3.5
	p.y = tg.height_at(p.x, p.z) + 0.3
	return p
