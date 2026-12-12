class_name PlayerVisual
extends Node3D
## PLACEHOLDER character: procedural low-poly humanoid with tunic colours per
## background and procedural walk / action animation. Replace with a rigged
## model (e.g. Tripo rig + retarget) by implementing animate() and
## set_first_person() on the new scene.

const OUTFITS := {
	"hunter":   [Color(0.33, 0.27, 0.18), Color(0.25, 0.2, 0.14)],
	"artisan":  [Color(0.55, 0.42, 0.28), Color(0.35, 0.28, 0.2)],
	"gatherer": [Color(0.42, 0.45, 0.3), Color(0.3, 0.27, 0.2)],
	"warrior":  [Color(0.5, 0.2, 0.15), Color(0.6, 0.45, 0.25)],
}

var outfit := "gatherer"
var _phase := 0.0
var _parts := {}
var _meshes: Array[GeometryInstance3D] = []

func _ready() -> void:
	var cols: Array = OUTFITS.get(outfit, OUTFITS.gatherer)
	var skin := AssetLibrary.mat(Color(0.72, 0.53, 0.4), 0.7, 3.0)
	var cloth := AssetLibrary.mat(cols[0], 0.95, 4.0)
	var trim := AssetLibrary.mat(cols[1], 0.9, 4.0)
	var leather := AssetLibrary.mat(Color(0.28, 0.2, 0.13), 0.8, 4.0)
	var hair := AssetLibrary.mat(Color(0.12, 0.09, 0.07), 0.9, 4.0)
	# Torso (tunic).
	_add("torso", _cap(0.22, 0.75), cloth, Vector3(0, 1.22, 0))
	_add("skirt", _cyl(0.2, 0.28, 0.45), cloth, Vector3(0, 0.86, 0))
	_add("belt", _cyl(0.215, 0.215, 0.07), trim, Vector3(0, 1.0, 0))
	_add("head", _sph(0.13), skin, Vector3(0, 1.72, 0))
	_add("hair", _sph(0.135), hair, Vector3(0, 1.75, 0.025), Vector3(1.0, 0.85, 1.0))
	for side in [-1, 1]:
		var s := "L" if side < 0 else "R"
		var leg := _pivot("leg" + s, Vector3(0.1 * side, 0.9, 0))
		_add_to(leg, _cap(0.075, 0.48), skin, Vector3(0, -0.24, 0))
		var shin := _pivot_to(leg, "shin" + s, Vector3(0, -0.46, 0))
		_add_to(shin, _cap(0.065, 0.46), leather, Vector3(0, -0.22, 0))
		_add_to(shin, _box(Vector3(0.11, 0.07, 0.24)), leather, Vector3(0, -0.44, -0.05))
		var arm := _pivot("arm" + s, Vector3(0.29 * side, 1.5, 0))
		_add_to(arm, _cap(0.06, 0.34), cloth, Vector3(0, -0.15, 0))
		var fore := _pivot_to(arm, "fore" + s, Vector3(0, -0.3, 0))
		_add_to(fore, _cap(0.05, 0.3), skin, Vector3(0, -0.14, 0))
	if outfit == "warrior":
		_add("helm", _sph(0.15), AssetLibrary.mat(Color(0.6, 0.45, 0.22), 0.35, 3.0), Vector3(0, 1.78, 0), Vector3(1, 0.7, 1))
	elif outfit == "hunter":
		_add("quiver", _cyl(0.06, 0.06, 0.55), leather, Vector3(0.1, 1.3, 0.18), Vector3.ONE, Vector3(0, 0, 0.4))

func set_first_person(fp: bool) -> void:
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

var _flash := 0.0
## Placeholder body: any one-shot clip shows as the overhead strike.
func flash_action(t: float) -> void:
	_flash = t

func animate(delta: float, speed: float, on_floor: bool, action: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if _flash > 0.0:
		action = minf(maxf(action, _flash), 0.45)
	var amt := clampf(speed / 6.0, 0.0, 1.0)
	_phase += delta * (4.0 + speed * 1.6) * (1.0 if amt > 0.05 else 0.0)
	var sw := sin(_phase) * (0.35 + 0.45 * amt) * minf(amt * 4.0, 1.0)
	if not on_floor:
		sw = 0.0
	_parts.legL.rotation.x = sw
	_parts.legR.rotation.x = -sw
	_parts.shinL.rotation.x = maxf(0.0, -sin(_phase - 0.6)) * amt * 1.1
	_parts.shinR.rotation.x = maxf(0.0, sin(_phase - 0.6)) * amt * 1.1
	_parts.armL.rotation.x = -sw * 0.8
	_parts.armR.rotation.x = sw * 0.8
	_parts.foreL.rotation.x = -0.3 - amt * 0.3
	_parts.foreR.rotation.x = -0.3 - amt * 0.3
	if not on_floor:
		_parts.legL.rotation.x = -0.4
		_parts.shinL.rotation.x = 0.8
		_parts.armL.rotation.x = -0.3
		_parts.armR.rotation.x = -0.3
	if action > 0.0:
		# Overhead strike with the right arm.
		var t := 1.0 - action / 0.45
		_parts.armR.rotation.x = lerpf(-2.6, -0.2, smoothstep(0.2, 0.7, t))
		_parts.foreR.rotation.x = -0.4
	position.y = absf(sin(_phase)) * 0.03 * amt

# ------------------------------------------------------------------ builders

func _pivot(n: String, p: Vector3) -> Node3D:
	return _pivot_to(self, n, p)

func _pivot_to(parent: Node3D, n: String, p: Vector3) -> Node3D:
	var pv := Node3D.new()
	pv.name = n
	pv.position = p
	parent.add_child(pv)
	_parts[n] = pv
	return pv

func _add(n: String, mesh: Mesh, m: Material, p: Vector3, s := Vector3.ONE, r := Vector3.ZERO) -> void:
	var mi := _add_to(self, mesh, m, p)
	mi.scale = s
	mi.rotation = r
	_parts[n] = mi

func _add_to(parent: Node3D, mesh: Mesh, m: Material, p: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = p
	parent.add_child(mi)
	_meshes.append(mi)
	return mi

func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 12
	c.rings = 4
	return c

func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	return c

func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	return s

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b
