class_name ArmaLib
extends RefCounted
## Monta os modelos de arma, luneta e munição com seus materiais.

const DIR := "res://assets/weapons/"
static var _mat := {}
static var _js := {}
static var _cena := {}

static func info(n: String) -> Dictionary:
	if not _js.has(n): _js[n] = JSON.parse_string(FileAccess.get_file_as_string(DIR + n + ".json"))
	return _js[n]

static func vec(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

static func material(n: String) -> Material:
	if _mat.has(n): return _mat[n]
	var m := ORMMaterial3D.new(); m.albedo_texture = load(DIR + n + "_cor.png"); m.normal_enabled = true; m.normal_texture = load(DIR + n + "_nor.png"); m.orm_texture = load(DIR + n + "_orm.png"); m.ao_enabled = true; m.ao_light_affect = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; m.distance_fade_min_distance = 0.085; m.distance_fade_max_distance = 0.105; _mat[n] = m; return m

static func glass(ocular: bool) -> Material:
	var k := "vidro_t" if ocular else "vidro_f"
	if _mat.has(k): return _mat[k]
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.012, 0.016, 0.022) if ocular else Color(0.02, 0.012, 0.035); m.metallic = 0.9; m.roughness = 0.04; m.metallic_specular = 1.0; m.rim_enabled = true; m.rim = 0.6; m.rim_tint = 0.2
	if not ocular: m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.02; m.albedo_color = Color(0.10, 0.045, 0.14)
	_mat[k] = m; return m

## Modelo pronto: os nós filhos têm os nomes das peças móveis (ferrolho, gatilho, bomba, alavanca...).
static func make(n: String, luneta := "") -> Node3D:
	if not _cena.has(n): _cena[n] = load(DIR + n + ".glb")
	var r: Node3D = (_cena[n] as PackedScene).instantiate(); r.name = n; var m := material(n)
	for c: Node in r.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s); var nm: String = sm.resource_name if sm else ""
			mi.set_surface_override_material(s, glass(nm == "VidroT") if nm.begins_with("Vidro") else m)
	if luneta != "":
		var l := make(luneta); l.name = "luneta"; var i := info(n); var p := vec(i.luneta); l.position = p + Vector3(0, info(luneta).eixo, 0); r.add_child(l)
	return r

static func part(r: Node3D, n: String) -> Node3D: return r.find_child(n, true, false) as Node3D
