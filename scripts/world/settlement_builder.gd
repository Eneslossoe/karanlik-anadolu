class_name SettlementBuilder
extends RefCounted
## Builds the abandoned Late Bronze Age settlement: Hittite style houses with
## rubble stone footings and collapsing mudbrick upper walls, a perimeter wall
## with towers, and a small open-air shrine with a stele.
## Walls are PLACEHOLDER geometry (boxes + procedural materials).
## Props (well, crates, amphorae, cauldron, bed, horse) are Meshy models.

var tg: TerrainGen
var root: Node3D
var rng := RandomNumberGenerator.new()
var stone_mat: StandardMaterial3D
var brick_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var plaster_mat: StandardMaterial3D

## Output for the world.
var spawn_points: Array[Vector3] = []
var loot_points: Array[Transform3D] = []
var storage_point: Transform3D
var water_points: Array[Vector3] = []
var bed_point: Transform3D

func _init(p_tg: TerrainGen) -> void:
	tg = p_tg
	rng.seed = tg.seed + 99
	stone_mat = AssetLibrary.mat(Color(0.62, 0.6, 0.55), 0.95, 0.9)
	brick_mat = AssetLibrary.mat(Color(0.66, 0.52, 0.36), 0.98, 0.6)
	wood_mat = AssetLibrary.mat(Color(0.3, 0.21, 0.13), 0.9, 2.0)
	plaster_mat = AssetLibrary.mat(Color(0.74, 0.64, 0.5), 0.98, 0.4)

func build() -> Node3D:
	root = Node3D.new()
	root.name = "Settlement"
	var c := Vector3(TerrainGen.SETTLEMENT.x, 0, TerrainGen.SETTLEMENT.y)
	# Houses in a ring around the plaza, doors facing inward.
	var house_count := 8
	for i in house_count:
		var a := TAU * i / house_count + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(20.0, 27.0)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		var yaw := -a - PI / 2.0
		_house(p, yaw, rng.randf_range(5.5, 8.0), rng.randf_range(4.5, 6.0), i == 0, i)
	_perimeter(c, 41.0)
	_shrine(c + Vector3(-9, 0, -11))
	# Plaza props.
	_prop("well", c + Vector3(3, 0, 2), 0.4, true)
	water_points.append(c + Vector3(3, 0, 2))
	storage_point = Transform3D(Basis(Vector3.UP, 0.8), _ground(c + Vector3(-4, 0, 5)))
	var hearth := _prop("campfire_cauldron", c + Vector3(6, 0, -5), 0.0, true)
	var hl := OmniLight3D.new()
	hl.light_color = Color(1.0, 0.55, 0.25)
	hl.light_energy = 1.4
	hl.omni_range = 7.0
	hl.position.y = 0.6
	hearth.add_child(hl)
	_prop("horse", c + Vector3(30, 0, 36), 2.3, true)
	spawn_points.append(_ground(c + Vector3(2, 0, -2)))
	for i in 3:
		spawn_points.append(_ground(c + Vector3(-2 + i * 2.0, 0, 3)))
	return root

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, tg.height_at(p.x, p.z), p.z)

func _box(size: Vector3, xf: Transform3D, m: Material, collide := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.transform = xf
	root.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.transform = xf
		sb.add_child(cs)
		root.add_child(sb)

## A wall from a to b (ground points), stone footing + ruined mudbrick on top.
func _wall(a: Vector3, b: Vector3, thick: float, stone_h: float, brick_h: float, ruin := true) -> void:
	var len := a.distance_to(b)
	if len < 0.3:
		return
	var dir := (b - a).normalized()
	var basis := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	var seg := 1.6
	var n := maxi(1, int(ceil(len / seg)))
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var pa := a.lerp(b, t0)
		var pb := a.lerp(b, t1)
		var mid := (pa + pb) * 0.5
		var gy := minf(tg.height_at(pa.x, pa.z), tg.height_at(pb.x, pb.z)) - 0.3
		var l := pa.distance_to(pb)
		var sh := stone_h * (rng.randf_range(0.6, 1.0) if ruin else 1.0)
		_box(Vector3(l + 0.02, sh + 0.3, thick), Transform3D(basis, Vector3(mid.x, gy + (sh + 0.3) * 0.5, mid.z)), stone_mat)
		var bh := brick_h
		if ruin:
			bh = brick_h * clampf(rng.randf_range(-0.3, 1.0), 0.0, 1.0)
		if bh > 0.15:
			_box(Vector3(l + 0.02, bh, thick * 0.85), Transform3D(basis, Vector3(mid.x, gy + sh + 0.3 + bh * 0.5, mid.z)), brick_mat)

func _house(p: Vector3, yaw: float, w: float, d: float, intact: bool, idx: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var hw := w * 0.5
	var hd := d * 0.5
	var corners := [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
	var wc := []
	for k in corners:
		wc.append(p + b * k)
	var sh := 0.9
	var bh := 2.0 if intact else 2.2
	# Back and side walls.
	_wall(wc[0], wc[1], 0.6, sh, bh, not intact)
	_wall(wc[1], wc[2], 0.6, sh, bh, not intact)
	_wall(wc[3], wc[0], 0.6, sh, bh, not intact)
	# Front wall with a door gap (front = +Z side facing the plaza).
	var door := 1.2
	var f0: Vector3 = wc[2]
	var f1: Vector3 = wc[3]
	var mid := (f0 + f1) * 0.5
	var fd := (f1 - f0).normalized()
	_wall(f0, mid - fd * door * 0.5, 0.6, sh, bh, not intact)
	_wall(mid + fd * door * 0.5, f1, 0.6, sh, bh, not intact)
	var gy := tg.height_at(p.x, p.z)
	if intact:
		# Roof beams and a partial flat earthen roof.
		for i in 5:
			var x := -hw + 0.6 + i * (w - 1.2) / 4.0
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.1
			cm.height = d + 0.4
			beam.mesh = cm
			beam.material_override = wood_mat
			beam.transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2), p + b * Vector3(x, 0, 0) + Vector3(0, gy + 3.05 - p.y, 0))
			root.add_child(beam)
		_box(Vector3(w * 0.7, 0.25, d + 0.4), Transform3D(b, p + b * Vector3(-w * 0.15, 0, 0) + Vector3(0, gy + 3.25 - p.y, 0)), plaster_mat)
		_box(Vector3(w - 1.0, 0.04, d - 1.0), Transform3D(b, Vector3(p.x, gy + 0.02, p.z)), plaster_mat, false)
		bed_point = Transform3D(b, _ground(p + b * Vector3(-hw + 1.4, 0, -hd + 1.2)))
		_prop_xf("bed_cot", bed_point, false)
		spawn_points.append(_ground(p + b * Vector3(0, 0, 0.8)))
	else:
		# Fallen beams.
		for i in rng.randi_range(1, 3):
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.1
			cm.height = rng.randf_range(2.0, d)
			beam.mesh = cm
			beam.material_override = wood_mat
			var bp := p + b * Vector3(rng.randf_range(-hw + 1, hw - 1), 0, rng.randf_range(-hd + 1, hd - 1))
			beam.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 - 0.12), _ground(bp) + Vector3(0, 0.15, 0))
			root.add_child(beam)
		# Rubble.
		for i in 4:
			var rp := p + b * Vector3(rng.randf_range(-hw, hw), 0, rng.randf_range(-hd, hd))
			var s := rng.randf_range(0.3, 0.7)
			_box(Vector3(s, s * 0.6, s * 0.8), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _ground(rp) + Vector3(0, s * 0.2, 0)), stone_mat, false)
	# Storage jars inside some houses are loot containers.
	if idx % 3 == 1:
		loot_points.append(Transform3D(b, _ground(p + b * Vector3(hw - 1.3, 0, -hd + 0.9))))

func _perimeter(c: Vector3, r: float) -> void:
	var segs := 28
	var gate_a := PI * 0.25  # gate towards the river side
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		if absf(angle_difference(a0 + PI / segs, gate_a)) < 0.2:
			continue
		if rng.randf() < 0.22:
			continue  # collapsed section
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		_wall(p0, p1, 1.6, 1.4, 2.6, true)
		if i % 4 == 0:
			var tp := _ground(p0)
			var th := rng.randf_range(2.5, 4.5)
			_box(Vector3(4.0, 1.6, 4.0), Transform3D(Basis(Vector3.UP, -a0), tp + Vector3(0, 0.5, 0)), stone_mat)
			_box(Vector3(3.6, th, 3.6), Transform3D(Basis(Vector3.UP, -a0), tp + Vector3(0, 1.3 + th * 0.5, 0)), brick_mat)

func _shrine(p: Vector3) -> void:
	var g := _ground(p)
	_box(Vector3(5, 0.5, 5), Transform3D(Basis(), g + Vector3(0, 0.15, 0)), stone_mat)
	_box(Vector3(3.6, 0.3, 3.6), Transform3D(Basis(), g + Vector3(0, 0.55, 0)), stone_mat)
	# Stele (huwasi stone).
	_box(Vector3(0.7, 2.6, 0.35), Transform3D(Basis(Vector3.UP, 0.2), g + Vector3(0, 2.0, 0)), AssetLibrary.mat(Color(0.48, 0.45, 0.42), 0.8, 1.5))
	_prop("amphorae", p + Vector3(1.6, 0, 1.2), 0.5, false, 0.6)

func _prop(id: String, p: Vector3, yaw: float, collide: bool, scale := 1.0) -> Node3D:
	return _prop_xf(id, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), _ground(p)), collide)

func _prop_xf(id: String, xf: Transform3D, collide: bool) -> Node3D:
	var n := AssetLibrary.instance(id)
	n.transform = xf
	root.add_child(n)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = AssetLibrary.convex_shape(id, n)
		sb.add_child(cs)
		sb.transform = xf
		root.add_child(sb)
	return n
