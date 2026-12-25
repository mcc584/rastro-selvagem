class_name AnimalLib
## Carrega e monta os modelos dos animais: materiais, pelo em camadas, olhos e chifres.

const D := "res://assets/animals/"
const PELO := preload("res://shaders/pelo.gdshader")
const CAMADAS := preload("res://shaders/pelo_camadas.gdshader")
const OLHO := preload("res://shaders/olho.gdshader")

## Comprimento máximo do pelo (m), número de camadas, íris, pupila (x, y), brilho noturno, couro.
const LOOK := {
	"cervo": [0.055, Color(0.20, 0.09, 0.03), Vector2(0.62, 0.26), 0.7, 0.0],
	"corca": [0.038, Color(0.16, 0.07, 0.03), Vector2(0.62, 0.28), 0.7, 0.0],
	"alce": [0.070, Color(0.14, 0.07, 0.03), Vector2(0.62, 0.26), 0.7, 0.0],
	"pantaneiro": [0.045, Color(0.18, 0.08, 0.03), Vector2(0.62, 0.26), 0.7, 0.0],
	"impala": [0.030, Color(0.15, 0.07, 0.03), Vector2(0.62, 0.28), 0.8, 0.0],
	"cudo": [0.060, Color(0.18, 0.08, 0.03), Vector2(0.62, 0.26), 0.8, 0.0],
	"javali": [0.055, Color(0.15, 0.07, 0.03), Vector2(0.34, 0.34), 0.2, 0.0],
	"facochero": [0.066, Color(0.22, 0.11, 0.05), Vector2(0.34, 0.30), 0.2, 0.5],
	"onca": [0.026, Color(0.62, 0.42, 0.10), Vector2(0.22, 0.22), 1.0, 0.0],
	"leopardo": [0.026, Color(0.60, 0.52, 0.22), Vector2(0.21, 0.21), 1.0, 0.0],
	"leoa": [0.028, Color(0.66, 0.42, 0.12), Vector2(0.21, 0.21), 1.0, 0.0],
	"leao": [0.150, Color(0.66, 0.42, 0.12), Vector2(0.21, 0.21), 1.0, 0.0],
	"lobo": [0.050, Color(0.72, 0.47, 0.13), Vector2(0.20, 0.20), 1.0, 0.0],
	"raposa": [0.032, Color(0.70, 0.40, 0.10), Vector2(0.10, 0.30), 1.0, 0.0],
	"urso": [0.068, Color(0.16, 0.08, 0.03), Vector2(0.26, 0.26), 0.5, 0.0],
	"bufalo": [0.030, Color(0.12, 0.06, 0.03), Vector2(0.58, 0.28), 0.4, 0.8],
	"agua": [0.030, Color(0.12, 0.06, 0.03), Vector2(0.58, 0.28), 0.4, 0.8],
	"capivara": [0.022, Color(0.14, 0.07, 0.03), Vector2(0.36, 0.36), 0.4, 0.0],
	"lebre": [0.011, Color(0.45, 0.26, 0.08), Vector2(0.38, 0.38), 0.4, 0.0],
	"jacare": [0.0, Color(0.55, 0.50, 0.16), Vector2(0.09, 0.42), 1.0, 1.0],
}
const CHIFRE := preload("res://shaders/chifre.gdshader")
const HORNED := ["cervo", "corca", "alce", "pantaneiro", "impala", "cudo", "bufalo", "agua", "javali", "facochero"]

const PELO_ATE := 24.0             # daí em diante o pelo em camadas some (metros; igual a `alcance` em pelo_camadas.gdshader)
static var cache := {}
static var camadas := 16           # do nível gráfico

static func data(n: String) -> Dictionary:
	if cache.has(n): return cache[n]
	var d := {}
	d.meta = JSON.parse_string(FileAccess.get_file_as_string(D + n + ".json"))
	d.scene = load(D + n + ".glb")
	var look: Array = LOOK[n]
	var b := ShaderMaterial.new(); b.shader = PELO; TexLeve.veste(b, n, D, "")
	b.set_shader_parameter("couro", look[4])
	var e := ShaderMaterial.new(); e.shader = OLHO
	e.set_shader_parameter("iris", look[1]); e.set_shader_parameter("pupila", look[2]); e.set_shader_parameter("reflexo", look[3])
	d.body = b; d.eye = e
	if look[0] > 0.0:
		var s := ShaderMaterial.new(); s.shader = CAMADAS; TexLeve.junta(n, s)
		s.set_shader_parameter("comprimento", look[0] / float(Species.D["leao" if n == "leoa" else n].h))
		d.fur = s
		var inst: Node = d.scene.instantiate()
		d.base = _mesh_of(inst).mesh; d.shell = ArrayMesh.new(); _shell(d.shell, d.base, camadas)
		inst.free()
	cache[n] = d
	return d

## Mapa novo: esquece os animais que não vivem nele. A malha do pelo de cada um ocupa uns 6 MB na placa de vídeo.
static func so(especies: Array) -> void:
	for n: String in cache.keys(): if cache[n] is Dictionary and not ("leao" if n == "leoa" else n) in especies: cache.erase(n)

static func _mesh_of(n: Node) -> MeshInstance3D:
	return n.find_children("*", "MeshInstance3D", true, false)[0]

## Troca o número de camadas do pelo, também nos animais que já estão no mapa.
static func pelagem(k: int) -> void:
	if k == camadas: return
	camadas = k
	for n: String in cache: if cache[n] is Dictionary and cache[n].has("shell"): _shell(cache[n].shell, cache[n].base, k)

## Repete a malha do corpo em camadas; a altura de cada camada vai em UV2.
static func _shell(r: ArrayMesh, m: Mesh, k: int) -> void:
	var a := m.surface_get_arrays(0)
	var o := []; o.resize(Mesh.ARRAY_MAX)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var s = a[ch].duplicate()
		for i in k - 1: s.append_array(a[ch])
		o[ch] = s
	var uv2 := PackedVector2Array(); var idx := PackedInt32Array(); var ib: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in k:
		var u := PackedVector2Array(); u.resize(n); u.fill(Vector2((i + 1.0) / k, 0)); uv2.append_array(u)
		var q := ib.duplicate()
		if i > 0:
			for j in q.size(): q[j] += n * i
		idx.append_array(q)
	o[Mesh.ARRAY_TEX_UV2] = uv2; o[Mesh.ARRAY_INDEX] = idx
	r.clear_surfaces(); r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)

## Prende galhada, chifres ou presas. level 0..4 define o porte do troféu.
static func add_horns(r: Node3D, n: String, level: int, size := 1.0) -> void:
	if n != "jacare" and n not in HORNED: return
	var f := D + "chifre_%s_%d.glb" % [n, 0 if n == "jacare" else clampi(level, 0, 4)]
	if not cache.has(f):
		var s: Node = (load(f) as PackedScene).instantiate()
		cache[f] = _mesh_of(s).mesh; s.free()
	var sk: Skeleton3D = r.find_children("*", "Skeleton3D", true, false)[0]
	var ba := BoneAttachment3D.new(); ba.name = "chifres"; ba.bone_name = "head"; sk.add_child(ba)
	var mi := MeshInstance3D.new(); mi.mesh = cache[f]; mi.scale = Vector3.ONE * size
	var m := ShaderMaterial.new(); m.shader = CHIFRE; m.set_shader_parameter("liso", 1.0 if n in ["javali", "facochero", "jacare"] else 0.0)
	mi.material_override = m; ba.add_child(mi)

## Monta um animal. O nó devolvido olha para +Z e tem 1 unidade = altura da cernelha.
static func make(n: String, fur := true) -> Node3D:
	var d := data(n)
	var r: Node3D = d.scene.instantiate()
	var mi := _mesh_of(r)
	mi.set_surface_override_material(0, d.body); mi.set_surface_override_material(1, d.eye)
	mi.name = "corpo"
	var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]
	for c in ap.get_animation_list():
		if c not in ["dieL", "dieR", "attack", "call"]: ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	if fur and d.has("fur"):
		var f := MeshInstance3D.new(); f.name = "pelo"; f.mesh = d.shell; f.skin = mi.skin
		mi.get_parent().add_child(f); f.skeleton = mi.skeleton
		f.material_override = d.fur; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.visibility_range_end = PELO_ATE
	return r
