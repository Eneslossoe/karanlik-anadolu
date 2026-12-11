class_name TerrainGen
extends RefCounted
## Deterministic heightfield for the starting region. Every peer builds the same
## terrain from the seed, so only the seed travels over the network.
##
## Layout (metres, origin at map centre):
##   * settlement plateau around SETTLEMENT
##   * rocky limestone ridge around ROCKY
##   * river running north-south, meandering (river_x)
##   * mountains rising at the map edge

const HALF := 384          ## map spans -HALF..HALF on X and Z
const RES := 1.0           ## height sample spacing (m)
const N := HALF * 2 + 1    ## samples per side
const CHUNK := 64          ## chunk size in metres
const WATER := 3.0         ## river surface height
const SETTLEMENT := Vector2(-70, 60)
const SETTLEMENT_H := 9.0
const ROCKY := Vector2(120, -105)
const NOMAD := Vector2(-190, -60)   ## nomad camp (quest givers, villagers to recruit)
const NOMAD_H := 11.0

var seed := 0
var heights := PackedFloat32Array()
var _base := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var forest := FastNoiseLite.new()

func _init(p_seed: int) -> void:
	seed = p_seed
	_base.seed = p_seed
	_base.frequency = 0.0035
	_base.fractal_octaves = 5
	_detail.seed = p_seed + 1
	_detail.frequency = 0.045
	_detail.fractal_octaves = 3
	_ridge.seed = p_seed + 2
	_ridge.frequency = 0.012
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4
	forest.seed = p_seed + 3
	forest.frequency = 0.008

func build() -> void:
	heights.resize(N * N)
	for zi in N:
		var z := float(zi - HALF)
		for xi in N:
			heights[zi * N + xi] = _height_fn(float(xi - HALF), z)

func river_x(z: float) -> float:
	return 70.0 * sin(z * 0.011) + 25.0 * sin(z * 0.027 + 1.3) + 40.0

func river_dist(x: float, z: float) -> float:
	return absf(x - river_x(z))

func _height_fn(x: float, z: float) -> float:
	var h := _base.get_noise_2d(x, z) * 16.0 + 9.0
	h += _detail.get_noise_2d(x, z) * 1.1
	# Rocky ridge.
	var dr := Vector2(x, z).distance_to(ROCKY)
	var w := 1.0 - smoothstep(35.0, 115.0, dr)
	h += (_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 30.0 * w
	# Mountains at the edge keep players inside the region.
	var e := maxf(absf(x), absf(z))
	h += smoothstep(HALF - 60.0, HALF, e) * 45.0
	# No dry hollows below the river level: water only exists in the river.
	h = maxf(h, WATER + 1.3 + _detail.get_noise_2d(x, z) * 0.3)
	# Settlement plateau.
	var ds := Vector2(x, z).distance_to(SETTLEMENT)
	h = lerpf(SETTLEMENT_H + _detail.get_noise_2d(x, z) * 0.25, h, smoothstep(38.0, 70.0, ds))
	# Nomad camp meadow.
	var dn := Vector2(x, z).distance_to(NOMAD)
	h = lerpf(NOMAD_H + _detail.get_noise_2d(x, z) * 0.3, h, smoothstep(26.0, 55.0, dn))
	# River valley and channel.
	var d := river_dist(x, z)
	h = lerpf(WATER + 1.4 + _detail.get_noise_2d(x, z) * 0.4, h, smoothstep(14.0, 48.0, d))
	h = lerpf(WATER - 2.2, h, smoothstep(3.0, 12.0, d))
	return h

## Bilinear height lookup at world position.
func height_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001)
	var fz := clampf(z + HALF, 0.0, N - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var a := heights[z0 * N + x0]
	var b := heights[z0 * N + x0 + 1]
	var c := heights[(z0 + 1) * N + x0]
	var d := heights[(z0 + 1) * N + x0 + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - 1.0, z)
	var hr := height_at(x + 1.0, z)
	var hd := height_at(x, z - 1.0)
	var hu := height_at(x, z + 1.0)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()

func slope_at(x: float, z: float) -> float:
	return 1.0 - normal_at(x, z).y

func is_water(x: float, z: float) -> bool:
	return river_dist(x, z) < 10.0 and height_at(x, z) < WATER + 0.2

func in_nomad_camp(x: float, z: float, margin := 0.0) -> bool:
	return Vector2(x, z).distance_to(NOMAD) < 24.0 + margin

func in_settlement(x: float, z: float, margin := 0.0) -> bool:
	return Vector2(x, z).distance_to(SETTLEMENT) < 48.0 + margin

## Builds a chunk mesh. step=1 is full detail, larger steps make LOD meshes.
## Skirts hide cracks between LOD levels.
func build_chunk_mesh(cx: int, cz: int, step: int) -> ArrayMesh:
	var x0 := cx * CHUNK - HALF
	var z0 := cz * CHUNK - HALF
	var n := CHUNK / step + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	uvs.resize(n * n)
	for j in n:
		for i in n:
			var x := float(x0 + i * step)
			var z := float(z0 + j * step)
			var k := j * n + i
			verts[k] = Vector3(x, height_at(x, z), z)
			norms[k] = normal_at(x, z)
			uvs[k] = Vector2(x, z)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	# Skirt along the 4 edges.
	var edges := [[], [], [], []]
	for i in n:
		edges[0].append(i)
		edges[1].append((n - 1) * n + (n - 1 - i))
		edges[2].append((n - 1 - i) * n)
		edges[3].append(i * n + n - 1)
	for e in edges:
		for t in e.size() - 1:
			var a: int = e[t]
			var b: int = e[t + 1]
			var base := verts.size()
			verts.append(verts[a] - Vector3(0, 2.0, 0))
			verts.append(verts[b] - Vector3(0, 2.0, 0))
			norms.append(norms[a])
			norms.append(norms[b])
			uvs.append(uvs[a])
			uvs.append(uvs[b])
			idx.append_array([a, base, b, b, base, base + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Collision shape covering the whole region.
func build_collision() -> HeightMapShape3D:
	var s := HeightMapShape3D.new()
	s.map_width = N
	s.map_depth = N
	s.map_data = heights
	return s
