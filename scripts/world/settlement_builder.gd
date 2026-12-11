class_name SettlementBuilder
extends RefCounted
## Abandoned Late Bronze Age settlement assembled from ready-made low-poly kits:
##   * Quaternius Medieval Village MegaKit (CC0): modular stone / plaster walls,
##     corners, doors, windows, floor tiles (used as flat earthen roofs), arch.
##   * Quaternius Fantasy Props MegaKit (CC0): pots, vases, rubble, chest, bed,
##     cauldron, crates, barrels, workbench, stall, wagon.
## Layout follows Anatolian village plans: rectangular flat-roofed houses around
## a plaza, a ring wall with towers, an open-air shrine. Repeated pieces are drawn
## with one MultiMesh per piece type (few draw calls, mobile friendly).

const CELL := 2.0            ## modular wall width (m)
const WALL_H := 3.12

var tg: TerrainGen
var root: Node3D
var rng := RandomNumberGenerator.new()
var _batch := {}             ## piece id -> Array[Transform3D]

## Output for the world.
var spawn_points: Array[Vector3] = []
var loot_points: Array[Transform3D] = []
var storage_point: Transform3D
var water_points: Array[Vector3] = []
var bed_point: Transform3D

func _init(p_tg: TerrainGen) -> void:
	tg = p_tg
	rng.seed = tg.seed + 99

func build() -> Node3D:
	root = Node3D.new()
	root.name = "Settlement"
	var c := Vector3(TerrainGen.SETTLEMENT.x, 0, TerrainGen.SETTLEMENT.y)
	var count := 8
	for i in count:
		var a := TAU * i / count + rng.randf_range(-0.12, 0.12)
		var r := rng.randf_range(21.0, 27.0)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		var yaw := -a - PI / 2.0  # door (+Z) faces the plaza
		var cw := rng.randi_range(2, 3)
		var cd := rng.randi_range(2, 3)
		_house(p, yaw, cw, cd, i == 0 or i == 4, i)
	_ring_wall(c, 41.0)
	_shrine(c + Vector3(-9, 0, -11))
	_plaza(c)
	_flush()
	return root

# ------------------------------------------------------------------ helpers

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, tg.height_at(p.x, p.z), p.z)

func _piece(id: String, xf: Transform3D) -> void:
	_batch.get_or_add(id, []).append(xf)

## One MultiMesh per piece mesh.
func _flush() -> void:
	for id in _batch:
		for entry in AssetLibrary.meshes_of(id):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = entry[0]
			var xfs: Array = _batch[id]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i] * entry[1])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "MM_" + id
			mmi.multimesh = mm
			root.add_child(mmi)
	_batch.clear()

func _box_collider(size: Vector3, xf: Transform3D) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.transform = xf
	sb.add_child(cs)
	root.add_child(sb)

## A wall module at local cell position, collider included.
func _wall(id: String, xf: Transform3D, collide := true) -> void:
	_piece(id, xf)
	if collide:
		_box_collider(Vector3(CELL, WALL_H, 0.4), xf * Transform3D(Basis(), Vector3(0, WALL_H * 0.5, -0.11)))

## Individually placed prop with a convex collider.
func _prop(id: String, p: Vector3, yaw: float, collide := true, scale := 1.0) -> Node3D:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), _ground(p))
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

# ------------------------------------------------------------------ houses

func _house(p: Vector3, yaw: float, cw: int, cd: int, intact: bool, idx: int) -> void:
	var gy := tg.height_at(p.x, p.z) - 0.05
	var base := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gy, p.z))
	var hw := cw * CELL * 0.5
	var hd := cd * CELL * 0.5
	var mat := "Plaster" if intact or idx % 3 == 2 else "UnevenBrick"
	var keep := 1.0 if intact else 0.55
	var door_i := cw / 2
	# Back (-Z), front (+Z) along X; sides along Z. Each wall's +Z faces outward.
	for i in cw:
		var x := -hw + CELL * 0.5 + i * CELL
		if rng.randf() < keep:
			_wall(_wall_id(mat, false), base * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -hd)))
		if i == door_i:
			_wall("Wall_%s_Door_Flat" % mat, base * Transform3D(Basis(), Vector3(x, 0, hd)), false)
			_box_collider(Vector3(0.5, WALL_H, 0.4), base * Transform3D(Basis(), Vector3(x - 0.75, WALL_H * 0.5, hd - 0.11)))
			_box_collider(Vector3(0.5, WALL_H, 0.4), base * Transform3D(Basis(), Vector3(x + 0.75, WALL_H * 0.5, hd - 0.11)))
		elif rng.randf() < keep:
			_wall(_wall_id(mat, true), base * Transform3D(Basis(), Vector3(x, 0, hd)))
	for j in cd:
		var z := -hd + CELL * 0.5 + j * CELL
		if rng.randf() < keep:
			_wall(_wall_id(mat, j == cd / 2), base * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-hw, 0, z)))
		if rng.randf() < keep:
			_wall(_wall_id(mat, false), base * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(hw, 0, z)))
	for corner in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]:
		if intact or rng.randf() < 0.7:
			var a := atan2(corner.x, corner.z)
			_piece("Corner_Exterior_Brick", base * Transform3D(Basis(Vector3.UP, a + PI * 0.25), corner))
	# Floor tiles; intact houses get a flat roof of the same tiles.
	for i in cw:
		for j in cd:
			var fp := Vector3(-hw + CELL * 0.5 + i * CELL, 0.06, -hd + CELL * 0.5 + j * CELL)
			if intact or rng.randf() < 0.6:
				_piece("Floor_UnevenBrick", base * Transform3D(Basis(), fp))
			if intact:
				_piece("Floor_WoodDark", base * Transform3D(Basis(Vector3.RIGHT, PI), fp + Vector3(0, WALL_H - 0.12, 0)))
				_piece("Floor_UnevenBrick", base * Transform3D(Basis(), fp + Vector3(0, WALL_H - 0.04, 0)))
	if intact:
		_box_collider(Vector3(cw * CELL, 0.2, cd * CELL), base * Transform3D(Basis(), Vector3(0, WALL_H, 0)))
	else:
		# Rubble from the collapsed upper walls and roof.
		for k in rng.randi_range(6, 12):
			var rp := Vector3(rng.randf_range(-hw - 1.0, hw + 1.0), 0, rng.randf_range(-hd - 1.0, hd + 1.0))
			var id: String = ["Prop_Brick1", "Prop_Brick2", "Prop_Brick3", "Prop_Brick4"][k % 4]
			var w := base * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), rp)
			w.origin.y = tg.height_at(w.origin.x, w.origin.z) + 0.05
			_piece(id, w)
		var vr := base * Vector3(rng.randf_range(-hw + 0.8, hw - 0.8), 0, rng.randf_range(-hd + 0.8, hd - 0.8))
		_piece("Vase_Rubble_Medium", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _ground(vr)))
	if idx == 0:
		bed_point = Transform3D(Basis(Vector3.UP, yaw), _ground(base * Vector3(-hw + 1.2, 0, -hd + 1.5)))
		_prop("Bed_Twin1", bed_point.origin, yaw, false)
		spawn_points.append(_ground(base * Vector3(0, 0, hd - 1.2)))
	if idx % 3 == 1:
		loot_points.append(Transform3D(Basis(Vector3.UP, yaw), _ground(base * Vector3(hw - 1.0, 0, -hd + 1.0))))

func _wall_id(mat: String, window: bool) -> String:
	if window and rng.randf() < 0.6:
		return "Wall_%s_Window_Thin_Round" % mat
	return "Wall_%s_Straight" % mat

# ------------------------------------------------------------------ ring wall, shrine, plaza

func _ring_wall(c: Vector3, r: float) -> void:
	var n := int(TAU * r / CELL)
	var gate_a := PI * 0.25
	var collapsed := 0
	for i in n:
		var a := TAU * (i + 0.5) / n
		if absf(angle_difference(a, gate_a)) < 0.09:
			continue
		if collapsed > 0:
			collapsed -= 1
			continue
		if rng.randf() < 0.04:
			collapsed = rng.randi_range(1, 4)  # a breach several modules wide
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = tg.height_at(p.x, p.z) - 0.25
		var yaw := -a + PI / 2.0
		# Module length (+X) runs along the tangent, +Z faces away from the centre.
		var xf := Transform3D(Basis(Vector3.UP, yaw), p)
		_wall("Wall_UnevenBrick_Straight", xf)
		if i % 16 == 0:
			_tower(p, yaw)
	# Gate arch.
	var gp := c + Vector3(cos(gate_a) * r, 0, sin(gate_a) * r)
	gp.y = tg.height_at(gp.x, gp.z) - 0.05
	_piece("Wall_Arch", Transform3D(Basis(Vector3.UP, -gate_a + PI / 2.0), gp))

func _tower(p: Vector3, yaw: float) -> void:
	var b := Transform3D(Basis(Vector3.UP, yaw), p)
	var levels := rng.randi_range(1, 2)
	for lv in levels:
		var y := lv * WALL_H
		for side in 4:
			var a := side * PI / 2.0
			var off := Basis(Vector3.UP, a) * Vector3(0, 0, CELL * 0.5)
			_wall("Wall_UnevenBrick_Straight", b * Transform3D(Basis(Vector3.UP, a), off + Vector3(0, y, 0)), lv == 0)
	_piece("Floor_UnevenBrick", b * Transform3D(Basis(), Vector3(0, levels * WALL_H - 0.04, 0)))

func _shrine(p: Vector3) -> void:
	var g := _ground(p)
	for i in 3:
		for j in 3:
			_piece("Floor_UnevenBrick", Transform3D(Basis(), g + Vector3((i - 1) * CELL, 0.08, (j - 1) * CELL)))
	_wall("Wall_Arch", Transform3D(Basis(Vector3.UP, 0.3), g + Vector3(0, 0.05, -1.5)), false)
	_prop("Vase_4", p + Vector3(1.6, 0, 1.0), 0.4, false)
	_prop("Vase_2", p + Vector3(-1.4, 0, 1.3), 1.1, false)
	_prop("Pot_1", p + Vector3(1.0, 0, 1.8), 2.0, false)

func _plaza(c: Vector3) -> void:
	_prop("well", c + Vector3(3, 0, 2), 0.4, true)  # user Meshy model (no well in the kits)
	water_points.append(c + Vector3(3, 0, 2))
	storage_point = Transform3D(Basis(Vector3.UP, 0.8), _ground(c + Vector3(-4, 0, 5)))
	var hearth := _prop("Cauldron", c + Vector3(6, 0, -5), 0.0, true)
	for k in 8:
		var a := TAU * k / 8.0
		_piece("Pebble_Round_%d" % (k % 5 + 1), Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 2.2),
			_ground(c + Vector3(6 + cos(a) * 0.85, 0, -5 + sin(a) * 0.85))))
	var hl := OmniLight3D.new()
	hl.light_color = Color(1.0, 0.55, 0.25)
	hl.light_energy = 1.4
	hl.omni_range = 7.0
	hl.position.y = 0.6
	hearth.add_child(hl)
	_prop("Workbench", c + Vector3(-8, 0, -4), 1.2)
	_prop("Stall_Empty", c + Vector3(10, 0, 6), -0.6)
	_prop("Prop_Wagon", c + Vector3(-14, 0, 14), 2.2)
	_prop("Barrel", c + Vector3(-5.6, 0, 6.4), 0.0)
	_prop("Crate_Wooden", c + Vector3(-6.2, 0, 4.6), 0.5)
	_prop("Anvil_Log", c + Vector3(-9.5, 0, -2.0), 0.9)
	for k in 6:
		var a := 0.5 + k * 0.16
		var fp := c + Vector3(cos(a) * 15.0, 0, sin(a) * 15.0)
		_piece("Prop_WoodenFence_Single", Transform3D(Basis(Vector3.UP, -a + PI / 2.0), _ground(fp)))
	spawn_points.append(_ground(c + Vector3(2, 0, -2)))
	for i in 3:
		spawn_points.append(_ground(c + Vector3(-2 + i * 2.0, 0, 3)))
