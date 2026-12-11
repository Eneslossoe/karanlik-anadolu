class_name Fx
extends RefCounted
## Small one-off world effects for gathering: hit shake + chips, trees that
## topple and fade, rocks that split into tumbling pieces. Purely visual, run
## on every peer from World.set_resource.

const CHIP_COLORS := {
	"wood": Color(0.55, 0.38, 0.2), "stone": Color(0.62, 0.6, 0.55), "plant": Color(0.35, 0.55, 0.2),
}

static func _kind(type: String) -> String:
	if type.ends_with("_tree") or type == "pine":
		return "tree"
	if type == "rock" or type == "pebbles":
		return "stone"
	return "plant"

static func _chip_color(type: String) -> Color:
	match _kind(type):
		"tree":
			return CHIP_COLORS.wood
		"stone":
			return CHIP_COLORS.stone
	return CHIP_COLORS.plant

## Shake the model a little and throw a few chips.
static func hit(node: Node3D, type: String) -> void:
	if not is_instance_valid(node) or node.get_child_count() == 0:
		return
	var model := node.get_child(0) as Node3D
	if model == null:
		return
	var k := _kind(type)
	var amp := 0.035 if k == "tree" else 0.06
	var tw := node.create_tween()
	model.rotation = Vector3.ZERO
	tw.tween_property(model, "rotation", Vector3(amp, 0, -amp), 0.05)
	tw.tween_property(model, "rotation", Vector3(-amp * 0.6, 0, amp * 0.6), 0.07)
	tw.tween_property(model, "rotation", Vector3.ZERO, 0.1)
	var h := 1.1 if k == "tree" else 0.5
	burst(node.get_parent(), node.global_position + Vector3(0, h, 0), _chip_color(type), 10, 0.09)

## Resource ran out: take over the node (already detached from its chunk).
static func destroy(node: Node3D, type: String) -> void:
	if not is_instance_valid(node):
		return
	for c in node.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
	match _kind(type):
		"tree":
			_fell(node, type)
		"stone":
			if type == "rock":
				_shatter(node)
			else:
				_pop(node, type)
		_:
			_pop(node, type)

static func _fell(node: Node3D, type: String) -> void:
	var start := node.basis
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	var p: Node3D = Game.local_player
	if p and is_instance_valid(p):
		dir = node.global_position - p.global_position
		dir.y = 0
		dir = dir.rotated(Vector3.UP, randf_range(-0.5, 0.5))
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	var axis := Vector3.UP.cross(dir.normalized()).normalized()
	var tw := node.create_tween()
	tw.tween_method(func(a: float) -> void:
		if is_instance_valid(node):
			node.basis = Basis(axis, a) * start, 0.0, PI * 0.47, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var top := node.global_position + dir.normalized() * 3.0 + Vector3(0, 0.3, 0)
		burst(node.get_parent(), top, Color(0.6, 0.55, 0.45), 26, 0.16, 2.6)
		burst(node.get_parent(), top, CHIP_COLORS.plant, 14, 0.1, 2.0))
	# Small bounce when it lands.
	tw.tween_method(func(a: float) -> void:
		if is_instance_valid(node):
			node.basis = Basis(axis, a) * start, PI * 0.47, PI * 0.43, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a: float) -> void:
		if is_instance_valid(node):
			node.basis = Basis(axis, a) * start, PI * 0.43, PI * 0.48, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_interval(2.5)
	_fade_out(node, tw, 3.5, 0.8)

static func _shatter(node: Node3D) -> void:
	var parent := node.get_parent()
	var base := node.global_transform
	var size := base.basis.get_scale().x
	var model := node.get_child(0) as Node3D
	if model:
		model.visible = false
	burst(parent, base.origin + Vector3(0, 0.6 * size, 0), CHIP_COLORS.stone, 30, 0.14, 3.2)
	burst(parent, base.origin + Vector3(0, 0.4 * size, 0), Color(0.75, 0.72, 0.66, 0.7), 18, 0.35, 1.5)
	var pieces := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "Pebble_Square_3", "Pebble_Square_5"]
	var n := 6
	for i in n:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 4.0
		rb.continuous_cd = true
		rb.linear_damp = 0.6
		rb.angular_damp = 1.5
		rb.add_to_group("fx_piece")
		var s := size * randf_range(0.34, 0.5)
		var id: String = pieces[i % pieces.size()]
		var m := AssetLibrary.instance(id)
		if id.begins_with("Pebble"):
			s *= 2.6
		m.scale = Vector3.ONE * s
		rb.add_child(m)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var e := maxf(0.22, 0.75 * s)
		bx.size = Vector3(e, e * 0.7, e)
		cs.shape = bx
		cs.position.y = e * 0.35
		rb.add_child(cs)
		var pm := PhysicsMaterial.new()
		pm.friction = 1.0
		pm.rough = true
		pm.bounce = 0.15
		rb.physics_material_override = pm
		var a := TAU * i / n + randf_range(-0.3, 0.3)
		var off := Vector3(cos(a), 0, sin(a)) * 0.45 * size
		parent.add_child(rb)
		rb.global_position = base.origin + off + Vector3(0, 0.35 * size + randf() * 0.3, 0)
		rb.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		rb.linear_velocity = off.normalized() * randf_range(1.5, 3.2) + Vector3(0, randf_range(2.0, 3.5), 0)
		rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		var tw := rb.create_tween()
		tw.tween_interval(randf_range(4.0, 5.5))
		tw.tween_callback(func() -> void:
			if is_instance_valid(rb):
				rb.freeze = true)
		_fade_out(rb, tw, 2.5, 0.4)
	node.queue_free()

static func _pop(node: Node3D, type: String) -> void:
	burst(node.get_parent(), node.global_position + Vector3(0, 0.4, 0), _chip_color(type), 12, 0.08)
	var tw := node.create_tween()
	tw.tween_property(node, "scale", node.scale * 1.12, 0.08)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(node.queue_free)

## Fade every mesh of `node` and let it sink a little, then free it.
static func _fade_out(node: Node3D, tw: Tween, time: float, sink: float) -> void:
	var meshes := node.find_children("*", "GeometryInstance3D", true, false)
	# Lambdas capture locals by value: keep the start height in a shared dict.
	var st := {"y0": 0.0}
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			st.y0 = node.global_position.y)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(node):
			return
		for m in meshes:
			if is_instance_valid(m):
				(m as GeometryInstance3D).transparency = t
				(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if t > 0.6 \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var gp := node.global_position
		gp.y = float(st.y0) - sink * t
		node.global_position = gp, 0.0, 1.0, time)
	tw.tween_callback(node.queue_free)

## One-shot burst of small cubes (chips, dust, leaves).
static func burst(parent: Node, at: Vector3, color: Color, amount := 12, size := 0.1, speed := 2.2) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 1.1
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
