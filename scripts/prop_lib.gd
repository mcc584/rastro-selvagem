class_name PropLib
extends RefCounted
## Monta veículos e construções com seus materiais.

const DIR := "res://assets/props/"
const LISO := ["quadriciclo", "jipe"]
static var _mat := {}
static var _js := {}
static var _cena := {}

static func info(n: String) -> Dictionary:
	if not _js.has(n): _js[n] = JSON.parse_string(FileAccess.get_file_as_string(DIR + n + ".json"))
	return _js[n]

static func esquece() -> void: _mat.clear()

## Quanto o guidão ou o volante vira. As mãos do motorista usam a mesma conta (ver Corpo).
static func giro_direcao(m: String, v: float) -> Basis: return Basis(Vector3(0, 0.93, 0.36).normalized(), -v * 0.55) if m == "quadriciclo" else Basis(Vector3(0, sin(0.42), cos(0.42)), -v * 2.0)

static func material(n: String) -> ShaderMaterial:
	if _mat.has(n): return _mat[n]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/construcao.gdshader")
	for k: String in ["cor", "nor", "orm"]: m.set_shader_parameter("t_" + k, TexLeve.abre(DIR + n + "_" + k + ".png"))
	m.set_shader_parameter("t_det", load("res://assets/tex/terra_n.png")); m.set_shader_parameter("detalhe", 0.10 if n in LISO else 0.75); m.set_shader_parameter("escala", 2.6 if n in LISO else 1.3); _mat[n] = m; return m

static func vidro() -> StandardMaterial3D:
	if _mat.has("vidro"): return _mat.vidro
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.35, 0.42, 0.42, 0.16); m.roughness = 0.05; m.metallic_specular = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _mat.vidro = m; return m

## Parede, teto e assoalho de tábuas que se repetem.
static func tabua(n: String) -> ShaderMaterial:
	if _mat.has("t_" + n): return _mat["t_" + n]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/tabua.gdshader")
	for k: String in ["c", "n", "o"]: m.set_shader_parameter("t_" + k, load("res://assets/tex/%s_%s.png" % [n, k]))
	_mat["t_" + n] = m; return m

## Nome do modelo de um item montável: a torre comprada é a simples; a fechada é só a dos mapas.
static func montavel(id: String) -> String: return "palanque" if id == "torre" else id

static func tem(n: String) -> bool: return ResourceLoader.exists(DIR + n + ".glb")

static func make(n: String) -> Node3D:
	if not _cena.has(n): _cena[n] = load(DIR + n + ".glb")
	var r: Node3D = (_cena[n] as PackedScene).instantiate(); r.name = n; r.set_meta("prop", n); var m := material(n)
	for c: Node in r.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if str(mi.name).begins_with("vidro"): mi.material_override = vidro(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif str(mi.name) in ["pinho", "assoalho"]: mi.material_override = tabua(mi.name)
		else: mi.material_override = m
	return r

static func part(r: Node3D, n: String) -> Node3D: return r.find_child(n, true, false) as Node3D

## Peça que acende (farol, lampião): material próprio com brilho.
static func acende(r: Node3D, n: String, on: float) -> void:
	var p := part(r, n) as MeshInstance3D
	if not p: return
	var m := p.material_override as ShaderMaterial
	if not p.has_meta("so_dela"): m = m.duplicate(); p.material_override = m; p.set_meta("so_dela", true)
	m.set_shader_parameter("brilho", on)

## Colisão exata das paredes e pisos, para o jogador andar dentro.
static func colisao(n: String) -> ConcavePolygonShape3D:
	var k := "col_" + n
	if not _cena.has(k):
		var f := PackedVector3Array(); var r := make(n)
		for c: Node in r.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D; var t := Transform3D.IDENTITY; var p: Node = mi
			while p and p != r: t = (p as Node3D).transform * t; p = p.get_parent()
			for v: Vector3 in mi.mesh.get_faces(): f.append(t * v)
		r.free(); var s := ConcavePolygonShape3D.new(); s.set_faces(f); s.backface_collision = true; _cena[k] = s
	return _cena[k]
