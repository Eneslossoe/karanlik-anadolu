class_name Buildings
extends RefCounted
## Models, colliders and ground fitting for player-built structures.
## Composite buildings (house, fence, wall) are assembled from the Quaternius
## Medieval Village MegaKit and Fantasy Props MegaKit (CC0), the same pieces
## the abandoned settlement uses. On sloped ground a structure sits on its
## footprint's highest point and gets a stone plinth down to the lowest one,
## so no side floats and none is buried.

const CELL := 2.0
const WALL_H := 3.12
const MAX_STEP := 1.6          ## largest height difference a footprint may cover
const ROOF := "Roof_RoundTiles_4x4"
const GABLE := "Roof_Front_Brick4"

## Visual model for a buildable type (also used by the build preview and icons).
static func make_model(type: String) -> Node3D:
	match type:
		"house":
			return _house()
		"fence":
			var f := AssetLibrary.instance("Prop_WoodenFence_Single")
			return f
		"field":
			return Farming.make_model()
		"wall":
			var root := Node3D.new()
			root.name = "wall"
			var w := AssetLibrary.instance("Wall_UnevenBrick_Straight")
			w.scale = Vector3(1, 0.72, 1)
			w.position.z = 0.11
			root.add_child(w)
			return root
	return AssetLibrary.instance(ItemDB.BUILDABLES[type].model)

## 2 x 2 cell plastered house with a door, a window and a flat earthen roof.
static func _house() -> Node3D:
	var root := Node3D.new()
	root.name = "house"
	var hw := CELL
	var hd := CELL
	var parts := []
	for i in 2:
		var x := -hw + CELL * 0.5 + i * CELL
		parts.append(["Wall_Plaster_Straight", Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -hd))])
		parts.append(["Wall_Plaster_Door_Flat" if i == 0 else "Wall_Plaster_Window_Thin_Round",
			Transform3D(Basis(), Vector3(x, 0, hd))])
	for j in 2:
		var z := -hd + CELL * 0.5 + j * CELL
		parts.append(["Wall_Plaster_Window_Thin_Round" if j == 1 else "Wall_Plaster_Straight",
			Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-hw, 0, z))])
		parts.append(["Wall_Plaster_Straight", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(hw, 0, z))])
	for corner in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]:
		var a := atan2(corner.x, corner.z)
		parts.append(["Corner_Exterior_Wood", Transform3D(Basis(Vector3.UP, a + PI * 0.25), corner)])
	for i in 2:
		for j in 2:
			var fp := Vector3(-hw + CELL * 0.5 + i * CELL, 0.04, -hd + CELL * 0.5 + j * CELL)
			parts.append(["Floor_WoodDark", Transform3D(Basis(), fp)])
	# Pitched tile roof over the 4 x 4 m box, brick gables front and back.
	parts.append([ROOF, Transform3D(Basis(), Vector3(0, WALL_H, 0))])
	parts.append([GABLE, Transform3D(Basis(), Vector3(0, WALL_H, hd))])
	parts.append([GABLE, Transform3D(Basis(Vector3.UP, PI), Vector3(0, WALL_H, -hd))])
	parts.append(["Prop_Chimney", Transform3D(Basis(), Vector3(hw - 0.7, WALL_H + 0.6, -hd + 0.7))])
	parts.append(["Bed_Twin1", Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-hw + 0.9, 0.06, -hd + 1.1))])
	parts.append(["Barrel", Transform3D(Basis(), Vector3(hw - 0.6, 0.06, -hd + 0.6))])
	for p in parts:
		var n := AssetLibrary.instance(p[0])
		if n:
			n.transform = p[1]
			root.add_child(n)
	return root

## Blueprint look for a building under construction: a pale, see-through
## version that firms up with every round of work; solid when complete.
static func show_progress(node: Node, s: Dictionary) -> void:
	var done := Quests.complete(s)
	var f := 1.0
	if not done:
		f = float(s.state.get("build", 0)) / float(ItemDB.BUILDABLES[s.t].get("work", 1))
	var m: StandardMaterial3D = null
	if not done:
		m = StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.86, 0.74, 0.52, 0.28 + 0.5 * f)
		m.roughness = 1.0
	for gi in node.find_children("*", "GeometryInstance3D", true, false):
		if gi.name.begins_with("Plinth"):
			continue
		(gi as GeometryInstance3D).material_override = m
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if done \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Collision for a structure body (local space of the structure).
static func add_colliders(type: String, body: CollisionObject3D, model: Node3D) -> void:
	match type:
		"house":
			var hw := CELL
			var hd := CELL
			# Back, sides, front with a door gap (door is the left front module).
			_box(body, Vector3(hw * 2, WALL_H, 0.35), Vector3(0, WALL_H * 0.5, -hd + 0.1))
			_box(body, Vector3(0.35, WALL_H, hd * 2), Vector3(-hw + 0.1, WALL_H * 0.5, 0))
			_box(body, Vector3(0.35, WALL_H, hd * 2), Vector3(hw - 0.1, WALL_H * 0.5, 0))
			_box(body, Vector3(CELL, WALL_H, 0.35), Vector3(CELL * 0.5, WALL_H * 0.5, hd - 0.1))
			_box(body, Vector3(0.5, WALL_H, 0.35), Vector3(-hw + 0.25, WALL_H * 0.5, hd - 0.1))
			_box(body, Vector3(0.5, WALL_H, 0.35), Vector3(-0.25, WALL_H * 0.5, hd - 0.1))
			_box(body, Vector3(CELL, 0.9, 0.35), Vector3(-CELL * 0.5, WALL_H - 0.45, hd - 0.1))
			_box(body, Vector3(hw * 2, 0.25, hd * 2), Vector3(0, WALL_H, 0))
		"fence":
			_box(body, Vector3(2.0, 1.0, 0.25), Vector3(0, 0.5, 0))
		"wall":
			_box(body, Vector3(2.0, WALL_H * 0.72, 0.42), Vector3(0, WALL_H * 0.36, 0))
		"campfire":
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.7
			cyl.height = 0.4
			cs.shape = cyl
			cs.position.y = 0.2
			body.add_child(cs)
		"shelter":
			# Stall: the counter and the four posts block, you can stand under the canopy.
			_box(body, Vector3(1.75, 0.95, 0.5), Vector3(0, 0.48, 0.12))
			for x in [-0.85, 0.85]:
				for z in [-0.4, 0.4]:
					_box(body, Vector3(0.14, 2.5, 0.14), Vector3(x, 1.25, z))
			_box(body, Vector3(1.9, 0.25, 1.0), Vector3(0, 2.45, 0))
		"trap":
			_box(body, Vector3(0.85, 0.8, 0.88), Vector3(0, 0.4, 0))
		_:
			_box(body, Vector3(1.3, 0.75, 0.8), Vector3(0, 0.37, 0))

static func _box(body: CollisionObject3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)

## Footprint corner heights -> [base y, lowest ground y]. Base is the highest
## corner so nothing floats; the plinth fills down to the lowest one.
static func fit(tg: TerrainGen, type: String, pos: Vector3, rot: float) -> Vector2:
	var f: Vector2 = ItemDB.BUILDABLES[type].get("foot", Vector2(1.5, 1.5))
	var b := Basis(Vector3.UP, rot)
	var hi := -INF
	var lo := INF
	for c in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Vector3.ZERO]:
		var p: Vector3 = pos + b * Vector3(c.x * f.x, 0, c.z * f.y)
		var h := tg.height_at(p.x, p.z)
		hi = maxf(hi, h)
		lo = minf(lo, h)
	# Small things just sit a little into the ground instead of on a plinth.
	if f.x * f.y < 3.0 or type in ["fence", "wall"]:
		return Vector2(lo + (hi - lo) * 0.35, lo)
	return Vector2(hi, lo)

## Stone plinth under a structure whose footprint is uneven.
static func add_plinth(parent: Node3D, type: String, drop: float) -> void:
	if drop < 0.08:
		return
	var f: Vector2 = ItemDB.BUILDABLES[type].get("foot", Vector2(1.5, 1.5))
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(f.x + 0.2, drop + 0.3, f.y + 0.2)
	mi.mesh = bm
	mi.position.y = -(drop + 0.3) * 0.5 + 0.05
	var m := StandardMaterial3D.new()
	var t := "res://assets/models/quaternius/village/T_UnevenBrick_BaseColor.png"
	if ResourceLoader.exists(t):
		m.albedo_texture = load(t)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	else:
		m.albedo_color = Color(0.55, 0.5, 0.45)
	m.roughness = 0.95
	mi.material_override = m
	mi.name = "Plinth"
	parent.add_child(mi)

## Snap fences / walls to the end of a nearby one so they chain into a line.
static func snap(structures: Dictionary, type: String, pos: Vector3, rot: float) -> Array:
	if not ItemDB.BUILDABLES[type].get("snap", false):
		return [pos, rot]
	var best_d := 1.4
	var out := [pos, rot]
	for sid in structures:
		var s: Dictionary = structures[sid]
		if not ItemDB.BUILDABLES[s.t].get("snap", false):
			continue
		var dir := Basis(Vector3.UP, s.r) * Vector3.RIGHT
		for side in [-1.0, 1.0]:
			var p: Vector3 = s.p + dir * CELL * side
			var d := Vector2(p.x - pos.x, p.z - pos.z).length()
			if d < best_d:
				best_d = d
				out = [Vector3(p.x, pos.y, p.z), s.r]
	return out
