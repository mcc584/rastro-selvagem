class_name Plants
## Malhas e materiais da vegetação e das pedras.

const D := "res://assets/plants/"
const FOLHA := preload("res://shaders/folha.gdshader")
const CASCA := preload("res://shaders/casca.gdshader")
const ROCHA := preload("res://shaders/rocha.gdshader")
const _A := Vector3(0.78, 0.88, 0.74)
const _B := Vector3(1.16, 1.06, 0.82)

## g: arvore | moita | rasteira | pedra. tint folha, casca; va/vb variação por instância; r alcance (m); raio do tronco (fração da altura).
const LOOK := {
	"abeto_a": {"g": "arvore", "tint": Color(1.0, 1.02, 0.95), "va": Vector3(0.72, 0.82, 0.80), "vb": Vector3(1.10, 1.08, 0.86), "raio": 0.012},
	"abeto_b": {"g": "arvore", "tint": Color(1.0, 1.02, 0.95), "va": Vector3(0.72, 0.82, 0.80), "vb": Vector3(1.10, 1.08, 0.86), "raio": 0.012},
	"muda": {"g": "moita", "tint": Color(1.0, 1.05, 0.92), "va": Vector3(0.80, 0.90, 0.80), "vb": Vector3(1.2, 1.15, 0.85), "r": 90.0},
	"pinheiro_a": {"g": "arvore", "va": Vector3(0.74, 0.82, 0.76), "vb": Vector3(1.08, 1.02, 0.80), "raio": 0.015},
	"pinheiro_b": {"g": "arvore", "va": Vector3(0.74, 0.82, 0.76), "vb": Vector3(1.08, 1.02, 0.80), "raio": 0.015},
	"alamo_a": {"g": "arvore", "va": Vector3(0.72, 0.94, 0.55), "vb": Vector3(1.10, 0.98, 0.72), "raio": 0.014, "atras": 0.8},
	"alamo_b": {"g": "arvore", "va": Vector3(0.80, 0.96, 0.60), "vb": Vector3(1.12, 0.90, 0.60), "raio": 0.014, "atras": 0.8},
	"carvalho": {"g": "arvore", "va": Vector3(0.85, 0.92, 0.74), "vb": Vector3(1.75, 1.05, 0.52), "corte": 0.68, "raio": 0.022, "musgo": 0.5},
	"seco": {"g": "arvore", "casca": Color(0.98, 1.06, 1.12), "raio": 0.018},
	"mata1": {"g": "arvore", "va": Vector3(0.70, 0.86, 0.62), "vb": Vector3(1.05, 1.02, 0.72), "raio": 0.019, "musgo": 0.4},
	"mata2": {"g": "arvore", "va": Vector3(0.82, 0.92, 0.72), "vb": Vector3(1.30, 1.16, 0.80), "raio": 0.018},
	"mata3": {"g": "arvore", "va": Vector3(0.58, 0.76, 0.56), "vb": Vector3(0.92, 0.95, 0.62), "raio": 0.018, "musgo": 0.4},
	"ipe_rosa": {"g": "arvore", "va": Vector3(0.90, 0.84, 0.92), "vb": Vector3(1.06, 1.0, 1.04), "raio": 0.016},
	"ipe_amarelo": {"g": "arvore", "va": Vector3(0.95, 0.90, 0.80), "vb": Vector3(1.05, 1.02, 1.0), "raio": 0.016},
	"acuri": {"g": "arvore", "va": Vector3(0.75, 0.88, 0.70), "vb": Vector3(1.10, 1.05, 0.78), "raio": 0.042},
	"caranda": {"g": "arvore", "va": Vector3(0.85, 0.95, 0.88), "vb": Vector3(1.15, 1.10, 0.90), "raio": 0.013},
	"coqueiro": {"g": "arvore", "va": Vector3(0.90, 0.98, 0.76), "vb": Vector3(1.20, 1.10, 0.74), "raio": 0.018},
	"acacia_a": {"g": "arvore", "va": Vector3(0.80, 0.86, 0.70), "vb": Vector3(1.12, 1.02, 0.72), "raio": 0.021},
	"acacia_b": {"g": "arvore", "va": Vector3(0.80, 0.86, 0.70), "vb": Vector3(1.12, 1.02, 0.72), "raio": 0.021},
	"marula": {"g": "arvore", "va": Vector3(0.90, 0.95, 0.68), "vb": Vector3(1.35, 1.12, 0.70), "raio": 0.022},
	"baoba": {"g": "arvore", "casca": Color(1.25, 1.14, 1.05), "va": Vector3(0.90, 0.95, 0.70), "vb": Vector3(1.2, 1.05, 0.70), "raio": 0.135},
	"espinheiro": {"g": "arvore", "va": Vector3(0.86, 0.90, 0.72), "vb": Vector3(1.25, 1.08, 0.72), "raio": 0.02},
	"arbusto_seco": {"g": "moita", "tint": Color(0.78, 0.92, 1.25), "va": Vector3(0.62, 0.60, 0.62), "vb": Vector3(0.90, 0.86, 0.74), "r": 130.0},
	"arbusto_a": {"g": "moita", "va": Vector3(0.90, 0.95, 0.70), "vb": Vector3(1.75, 0.85, 0.55), "corte": 0.62, "r": 130.0},
	"arbusto_b": {"g": "moita", "va": Vector3(1.0, 0.95, 0.70), "vb": Vector3(1.95, 0.95, 0.42), "corte": 0.45, "r": 130.0},
	"arbusto_c": {"g": "moita", "va": Vector3(0.70, 0.86, 0.62), "vb": Vector3(1.05, 1.02, 0.72), "r": 130.0},
	"arbusto_d": {"g": "moita", "va": Vector3(0.90, 1.0, 0.72), "vb": Vector3(1.30, 1.16, 0.76), "r": 130.0},
	"samambaia": {"g": "rasteira", "va": Vector3(0.80, 0.92, 0.70), "vb": Vector3(1.45, 1.08, 0.60), "r": 70.0},
	"pacova": {"g": "rasteira", "va": Vector3(0.75, 0.88, 0.70), "vb": Vector3(1.10, 1.06, 0.76), "r": 100.0},
	"taboa": {"g": "rasteira", "va": Vector3(0.86, 0.92, 0.76), "vb": Vector3(1.16, 1.06, 0.80), "r": 150.0},
	"flor_branca": {"g": "rasteira", "r": 55.0}, "flor_amarela": {"g": "rasteira", "r": 55.0},
	"aguape": {"g": "rasteira", "r": 110.0, "sway": 0.3}, "vitoria": {"g": "rasteira", "r": 220.0, "sway": 0.0},
	"tronco": {"g": "pedra", "r": 150.0, "musgo": 0.55, "sway": 0.0, "casca": Color(1.35, 1.25, 1.12)},
	"rocha_a": {"g": "pedra", "r": 420.0}, "rocha_b": {"g": "pedra", "r": 420.0}, "rocha_c": {"g": "pedra", "r": 420.0},
	"cupinzeiro": {"g": "pedra", "r": 420.0},
}
static var cache := {}
static var bioma := "serra"

static func tex(n: String) -> Texture2D: return load(D + n + ".png")

## Devolve [malha detalhada, malha simples] com materiais já colocados.
static func meshes(n: String) -> Array:
	if cache.has(n): return cache[n]
	var s: Node = (load(D + n + ".glb") as PackedScene).instantiate(); var r := []
	for k in ["Tree", "Low"]: r.append((s.get_node(k) as MeshInstance3D).mesh.duplicate())
	s.free(); cache[n] = r; return r

static func material(surf: String, n: String) -> ShaderMaterial:
	var l: Dictionary = LOOK[n]; var m := ShaderMaterial.new(); var p := surf.split("_", true, 1)
	if p[0] == "Leaf":
		m.shader = FOLHA; m.set_shader_parameter("tex", tex("leaf_" + p[1])); m.set_shader_parameter("tex_s", tex("leaf_" + p[1])); m.set_shader_parameter("tint", l.get("tint", Color.WHITE)); m.set_shader_parameter("var_a", l.get("va", _A)); m.set_shader_parameter("var_b", l.get("vb", _B))
		m.set_shader_parameter("var_corte", l.get("corte", 0.0)); m.set_shader_parameter("sway", l.get("sway", 1.0)); m.set_shader_parameter("luz_atras", l.get("atras", 0.5)); m.set_shader_parameter("empurra", 1.1 if l.g == "rasteira" else 0.0)
	elif p[0] == "Bark":
		m.shader = CASCA; m.set_shader_parameter("tex", tex("bark_" + p[1])); m.set_shader_parameter("nrm", tex("bark_" + p[1] + "_n")); m.set_shader_parameter("tint", l.get("casca", Color.WHITE)); m.set_shader_parameter("musgo", l.get("musgo", 0.0)); m.set_shader_parameter("sway", l.get("sway", 1.0))
	else:
		m.shader = ROCHA; var g := "terra" if p[1] == "cupim" else "rocha"
		m.set_shader_parameter("alb", load("res://assets/tex/%s_a.png" % g)); m.set_shader_parameter("nrm", load("res://assets/tex/%s_n.png" % g))
		if p[1] == "cupim": m.set_shader_parameter("tint", Color(1.05, 0.80, 0.62)); m.set_shader_parameter("cobre", 0.0); m.set_shader_parameter("escala", 0.7)
		else:
			m.set_shader_parameter("tint", {"serra": Color(0.95, 0.96, 1.0), "pantanal": Color(0.85, 0.82, 0.76), "savana": Color(1.12, 0.92, 0.74)}[bioma])
			m.set_shader_parameter("topo", {"serra": Color(0.30, 0.36, 0.16), "pantanal": Color(0.30, 0.34, 0.16), "savana": Color(0.62, 0.50, 0.32)}[bioma]); m.set_shader_parameter("cobre", {"serra": 0.75, "pantanal": 0.7, "savana": 0.25}[bioma])
	return m

## Aplica os materiais numa malha. perto/longe em metros; impostor = some na distância global tree_near.
static func dress(mesh: Mesh, n: String, perto: float, longe: float, impostor := false) -> Mesh:
	var m: Mesh = mesh.duplicate()
	for i in m.get_surface_count():
		var q := material(m.surface_get_material(i).resource_name, n)
		q.set_shader_parameter("perto", perto); q.set_shader_parameter("longe", longe); q.set_shader_parameter("ate_impostor", impostor)
		m.surface_set_material(i, q)
	return m
