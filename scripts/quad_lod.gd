class_name QuadLod
extends Node3D
## Malha em quadtree com emenda suave entre níveis (CDLOD). Serve para o relevo e para a água.
## Níveis 0..2 existem só dentro do mapa (4 km); 3..8 cobrem 16 km.

const DIM := [64, 32, 16, 32, 16, 8, 4, 2, 1]
const HALF := 8192.0

var mat: ShaderMaterial
var info: PackedFloat32Array          # mín, máx, tem água
var base := 150.0                     # alcance do nível 0 (m)
var water := false
var shadows := true
var _off: PackedInt32Array
var _live := {}
var _free: Array[MeshInstance3D] = []
var _want := {}
var _cam := Vector3(INF, INF, INF)
var _last_base := 0.0
static var _full: ArrayMesh
static var _quarter: ArrayMesh

func setup(m: ShaderMaterial, nodes: PackedFloat32Array, is_water := false) -> void:
	mat = m; info = nodes; water = is_water
	var o := 0; _off = PackedInt32Array()
	for d: int in DIM: _off.append(o); o += d * d * 3
	if _full == null: _full = _grid(32); _quarter = _grid(16)

static func _grid(k: int) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for z in k + 1:
		for x in k + 1: v.append(Vector3(x, 0, z) / k); uv.append(Vector2.ZERO)
	for z in k:
		for x in k:
			var a := z * (k + 1) + x
			ix.append_array([a, a + 1, a + k + 1, a + 1, a + k + 2, a + k + 1])
	# saia nas quatro bordas, para esconder frestas
	for e in 4:
		var s := v.size()
		for i in k + 1:
			var f := i / float(k); var p: Vector3 = [Vector3(f, 0, 0), Vector3(1, 0, f), Vector3(1.0 - f, 0, 1), Vector3(0, 0, 1.0 - f)][e]
			v.append(p); uv.append(Vector2.ZERO); v.append(p); uv.append(Vector2(0, 1))
		for i in k:
			var a := s + i * 2
			ix.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

func _info(l: int, ix: int, iz: int) -> int:
	if l < 3:
		var o: int = [96, 48, 24][l]
		ix -= o; iz -= o
	return _off[l] + (iz * int(DIM[l]) + ix) * 3

func _select(l: int, ix: int, iz: int) -> bool:
	var k := _info(l, ix, iz)
	if water and info[k + 2] < 0.5: return true
	var s := 64.0 * (1 << l); var x0 := ix * s - HALF; var z0 := iz * s - HALF
	var dx := maxf(maxf(x0 - _cam.x, _cam.x - x0 - s), 0.0); var dz := maxf(maxf(z0 - _cam.z, _cam.z - z0 - s), 0.0); var dy := maxf(maxf(info[k] - _cam.y, _cam.y - info[k + 1]), 0.0)
	var d := sqrt(dx * dx + dy * dy + dz * dz)
	if l < 8 and d > base * (1 << l): return false
	var inside := x0 >= -2048.0 and z0 >= -2048.0 and x0 + s <= 2048.0 and z0 + s <= 2048.0
	if l == 0 or (l == 3 and not inside) or d > base * (1 << (l - 1)):
		_want[l | (ix << 4) | (iz << 13)] = k; return true
	for c in 4:
		var cx := ix * 2 + (c & 1); var cz := iz * 2 + (c >> 1)
		if not _select(l - 1, cx, cz): _want[l | (cx << 4) | (cz << 13) | (1 << 22)] = k
	return true

## Refaz a escolha dos nós quando a câmera anda.
func update(cam: Vector3, force := false) -> void:
	if not force and base == _last_base and cam.distance_squared_to(_cam) < 25.0: return
	_cam = cam; _want.clear(); _select(8, 0, 0)
	if base != _last_base:
		mat.set_shader_parameter("alcance", base); _last_base = base
		if not water: RenderingServer.global_shader_parameter_set("relevo_base", base)
	for q: int in _live.keys():
		if not _want.has(q):
			var m: MeshInstance3D = _live[q]; m.visible = false; _free.append(m); _live.erase(q)
	for q: int in _want:
		if _live.has(q): continue
		var m: MeshInstance3D
		if _free.is_empty():
			m = MeshInstance3D.new(); m.material_override = mat; m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and not water else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
		else: m = _free.pop_back()
		var l := q & 15; var part := (q >> 22) & 1; var ix := (q >> 4) & 511; var iz := (q >> 13) & 511
		var s := 64.0 * (1 << (l - part)); var k: int = _want[q]
		m.mesh = _quarter if part else _full
		m.transform = Transform3D(Basis.from_scale(Vector3(s, 1, s)), Vector3(ix * s - HALF, 0, iz * s - HALF))
		m.custom_aabb = AABB(Vector3(0, info[k] - 3.0, 0), Vector3(1, info[k + 1] - info[k] + 6.0, 1))
		m.set_instance_shader_parameter("nivel", float(l)); m.visible = true; _live[q] = m

func count() -> int: return _live.size()
