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
		"well":
			return AssetLibrary.instance("well")
		"pen":
			return _pen()
		"wall":
			var root := Node3D.new()
			root.name = "wall"
			var w := AssetLibrary.instance("Wall_UnevenBrick_Straight")
			w.scale = Vector3(1, 0.72, 1)
			w.position.z = 0.11
			root.add_child(w)
			return root
	if SHEDS.has(type):
		return _shed(type)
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

## Workplaces: a 4 x 4 m shed of Village kit walls under a tile roof, open at
## the front (or with a door), furnished with Props kit pieces for its trade.
## [wall piece, front (open / door piece), props [[id, pos, yaw]], logs, forge]
const SHEDS := {
	"woodshed": ["Wall_Plaster_WoodGrid", "", [["Axe_Bronze", Vector3(1.4, 0.06, 1.2), 0.6],
		["Anvil_Log", Vector3(1.0, 0.06, 0.2), 0.0]], true, false],
	"forager_hut": ["Wall_Plaster_Straight", "", [["FarmCrate_Apple", Vector3(-1.0, 0.06, -0.9), 0.2],
		["FarmCrate_Carrot", Vector3(0.2, 0.06, -1.1), -0.1], ["Barrel_Apples", Vector3(1.3, 0.06, -1.1), 0.0],
		["Bag", Vector3(-1.2, 0.06, 0.6), 0.4], ["Bag", Vector3(1.2, 0.06, 0.5), 1.4]], false, false],
	"quarry": ["Wall_UnevenBrick_Straight", "", [["Rock_Medium_1", Vector3(-0.9, 0.0, -0.6), 0.3],
		["Rock_Medium_2", Vector3(0.8, 0.0, -0.8), 1.2], ["Pickaxe_Bronze", Vector3(1.3, 0.06, 1.0), 0.5],
		["Prop_Brick1", Vector3(-1.2, 0.06, 1.0), 0.0], ["Prop_Brick2", Vector3(-0.6, 0.06, 1.3), 0.7]], false, false],
	"hunter_lodge": ["Wall_UnevenBrick_Straight", "Wall_UnevenBrick_Door_Flat", [["WeaponStand", Vector3(1.4, 0.06, 2.7), 3.14],
		["Peg_Rack", Vector3(-1.0, 0.06, 2.6), 3.14], ["Bed_Twin2", Vector3(-1.1, 0.06, -0.9), 1.57],
		["Chest_Wood", Vector3(1.2, 0.06, -1.3), 0.0]], false, false],
	"workshop": ["Wall_Plaster_Straight", "", [["Workbench", Vector3(-0.6, 0.06, -1.2), 0.0],
		["Workbench_Drawers", Vector3(1.2, 0.06, -1.2), 0.0], ["Peg_Rack", Vector3(-1.6, 0.06, 0.2), 1.57],
		["Crate_Wooden", Vector3(1.4, 0.06, 0.8), 0.3], ["Rope_1", Vector3(0.3, 0.06, 0.4), 0.0]], false, false],
	"granary": ["Wall_UnevenBrick_Straight", "Wall_UnevenBrick_Door_Flat", [["FarmCrate_Empty", Vector3(-1.2, 0.06, -1.2), 0.0],
		["Barrel", Vector3(1.3, 0.06, -1.3), 0.0], ["Bag", Vector3(1.2, 0.06, -0.3), 0.6], ["Bag", Vector3(0.8, 0.06, -0.9), 2.0],
		["Crate_Wooden", Vector3(-1.3, 0.06, 0.2), 0.2], ["FarmCrate_Carrot", Vector3(1.4, 0.06, 2.7), 0.0]], false, false],
	"kitchen": ["Wall_UnevenBrick_Straight", "", [["Cauldron", Vector3(-0.8, 0.06, -0.9), 0.0],
		["Table_Large", Vector3(0.9, 0.06, -0.6), 1.57], ["Pot_1", Vector3(0.9, 0.98, -0.6), 0.0],
		["Barrel", Vector3(1.4, 0.06, 1.2), 0.0], ["Shelf_Small_Bottles", Vector3(-1.65, 0.9, 0.5), 1.57]], false, true],
	"tannery": ["Wall_Plaster_WoodGrid", "", [["Peg_Rack", Vector3(-0.8, 0.06, -1.5), 0.0],
		["Peg_Rack", Vector3(0.8, 0.06, -1.5), 0.0], ["Barrel", Vector3(-1.3, 0.06, 0.8), 0.0],
		["Barrel", Vector3(1.3, 0.06, 0.6), 0.0], ["Bucket_Wooden_1", Vector3(0.2, 0.06, 0.4), 0.0]], false, false],
	"smithy": ["Wall_UnevenBrick_Straight", "", [["Anvil", Vector3(0.4, 0.06, 0.3), 0.4],
		["Whetstone", Vector3(1.3, 0.06, -0.9), 0.0], ["Workbench", Vector3(-0.9, 0.06, -1.2), 0.0],
		["Bucket_Metal", Vector3(1.2, 0.06, 1.0), 0.0]], false, true],
}

static func _shed(type: String) -> Node3D:
	var spec: Array = SHEDS[type]
	var wall: String = spec[0]
	var front: String = spec[1]
	var root := Node3D.new()
	root.name = type
	var hw := CELL
	var hd := CELL
	var parts := []
	for i in 2:
		var x := -hw + CELL * 0.5 + i * CELL
		parts.append([wall, Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -hd))])
		if front != "":
			parts.append([front if i == 0 else wall, Transform3D(Basis(), Vector3(x, 0, hd))])
	for j in 2:
		var z := -hd + CELL * 0.5 + j * CELL
		parts.append([wall, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-hw, 0, z))])
		parts.append([wall, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(hw, 0, z))])
	var corner := "Corner_Exterior_Brick" if wall.contains("Brick") else "Corner_Exterior_Wood"
	for c in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]:
		parts.append([corner, Transform3D(Basis(Vector3.UP, atan2(c.x, c.z) + PI * 0.25), c)])
	for i in 2:
		for j in 2:
			parts.append(["Floor_WoodDark" if front != "" else "Floor_UnevenBrick",
				Transform3D(Basis(), Vector3(-hw + CELL * 0.5 + i * CELL, 0.04, -hd + CELL * 0.5 + j * CELL))])
	parts.append([ROOF, Transform3D(Basis(), Vector3(0, WALL_H, 0))])
	parts.append([GABLE, Transform3D(Basis(), Vector3(0, WALL_H, hd))])
	parts.append([GABLE, Transform3D(Basis(Vector3.UP, PI), Vector3(0, WALL_H, -hd))])
	if spec[4]:
		parts.append(["Prop_Chimney2", Transform3D(Basis(), Vector3(-hw + 0.7, WALL_H + 0.6, -hd + 0.7))])
	for pr in spec[2]:
		parts.append([pr[0], Transform3D(Basis(Vector3.UP, pr[2]), pr[1])])
	for p in parts:
		var n := AssetLibrary.instance(p[0])
		if n:
			n.transform = p[1]
			root.add_child(n)
	if spec[3]:
		root.add_child(_log_pile(Vector3(-0.6, 0.06, -1.1)))
	if spec[4]:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.55, 0.25)
		glow.light_energy = 1.6
		glow.omni_range = 5.0
		glow.position = Vector3(-0.8, 0.9, -0.9)
		glow.name = "Forge"
		root.add_child(glow)
	return root

## Stacked firewood (simple low-poly logs).
static func _log_pile(at: Vector3) -> Node3D:
	var pile := Node3D.new()
	pile.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.3, 0.18)
	m.roughness = 1.0
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.78, 0.62, 0.4)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.16
	mesh.height = 1.6
	mesh.radial_segments = 7
	mesh.rings = 1
	mesh.material = m
	var rows := [5, 4, 3, 2]
	for r in rows.size():
		for k in rows[r]:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.rotation = Vector3(0, 0, PI / 2)
			mi.position = Vector3(0, 0.16 + r * 0.28, (k - (rows[r] - 1) * 0.5) * 0.33)
			pile.add_child(mi)
	return pile

## Goat pen: a ring of wooden fence with a gate gap and a few animals.
static func _pen() -> Node3D:
	var root := Node3D.new()
	root.name = "pen"
	var half := 3.0
	for side in 4:
		var b := Basis(Vector3.UP, side * PI / 2)
		for k in 3:
			if side == 0 and k == 1:
				continue     # gate
			var f := AssetLibrary.instance("Prop_WoodenFence_Single")
			f.transform = Transform3D(b, b * Vector3(-2.0 + k * 2.0, 0, half))
			root.add_child(f)
	for i in 3:
		var a := AssetLibrary.instance("Sheep")
		if a:
			a.position = Vector3(-1.2 + i * 1.2, 0, -0.8 + (i % 2) * 1.2)
			a.rotation.y = i * 2.1
			a.scale = Vector3.ONE * 0.8
			a.name = "Goat%d" % i
			root.add_child(a)
			var ap: AnimationPlayer = a.find_child("AnimationPlayer", true, false)
			if ap:
				for an in ap.get_animation_list():
					if an.to_lower().contains("idle"):
						ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
						ap.play(an)
						break
	var trough := AssetLibrary.instance("FarmCrate_Empty")
	if trough:
		trough.position = Vector3(1.8, 0, -2.0)
		root.add_child(trough)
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
		"well":
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.95
			cyl.height = 1.1
			cs.shape = cyl
			cs.position.y = 0.55
			body.add_child(cs)
		"pen":
			for side in 4:
				var b := Basis(Vector3.UP, side * PI / 2)
				if side == 0:
					for x in [-2.0, 2.0]:
						var t := Transform3D(b, b * Vector3(x, 0.5, 3.0))
						_box_xf(body, Vector3(2.0, 1.0, 0.25), t)
				else:
					_box_xf(body, Vector3(6.0, 1.0, 0.25), Transform3D(b, b * Vector3(0, 0.5, 3.0)))
		_:
			if SHEDS.has(type):
				var hw := CELL
				var hd := CELL
				_box(body, Vector3(hw * 2, WALL_H, 0.35), Vector3(0, WALL_H * 0.5, -hd + 0.1))
				_box(body, Vector3(0.35, WALL_H, hd * 2), Vector3(-hw + 0.1, WALL_H * 0.5, 0))
				_box(body, Vector3(0.35, WALL_H, hd * 2), Vector3(hw - 0.1, WALL_H * 0.5, 0))
				_box(body, Vector3(hw * 2, 0.25, hd * 2), Vector3(0, WALL_H, 0))
				if SHEDS[type][1] != "":
					_box(body, Vector3(CELL, WALL_H, 0.35), Vector3(CELL * 0.5, WALL_H * 0.5, hd - 0.1))
					_box(body, Vector3(0.5, WALL_H, 0.35), Vector3(-hw + 0.25, WALL_H * 0.5, hd - 0.1))
					_box(body, Vector3(0.5, WALL_H, 0.35), Vector3(-0.25, WALL_H * 0.5, hd - 0.1))
					_box(body, Vector3(CELL, 0.9, 0.35), Vector3(-CELL * 0.5, WALL_H - 0.45, hd - 0.1))
				return
			_box(body, Vector3(1.3, 0.75, 0.8), Vector3(0, 0.37, 0))

static func _box_xf(body: CollisionObject3D, size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.transform = xf
	body.add_child(cs)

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
