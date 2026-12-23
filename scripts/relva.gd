class_name Relva
extends Node3D
## Relva desenhada pela placa de vídeo: peças iguais que acompanham a câmera; o shader consulta o mapa.

const TALHE := {"serra": 0.42, "pantanal": 0.56, "savana": 0.72}
const FAIXAS := {"serra": ["faixa_verde", "faixa_outono"], "pantanal": ["faixa_verde", "faixa_seca"], "savana": ["faixa_seca", "faixa_outono"]}
const MATO := {"serra": [0.50, Vector3(0.92, 1.06, 0.70)], "pantanal": [0.66, Vector3(0.80, 1.12, 0.55)], "savana": [0.50, Vector3(1.04, 1.00, 0.74)]}      # altura e tom das plantas baixas da mata
const LUMA := {"faixa_mata": 0.098, "faixa_verde": 0.125, "faixa_seca": 0.203, "faixa_outono": 0.181}      # brilho médio de cada textura, para acertar com a cor do chão
var land: Land
var cover: PackedByteArray
var rings: Array = []

func setup(l: Land, p: Dictionary) -> void:
	land = l; cover = FileAccess.get_file_as_bytes(l.dir + "relva.bin"); _mata()
	for c in get_children(): c.queue_free()
	rings.clear()
	if p.relva <= 0.0: return
	var sk: Dictionary = Land.SKIN[l.bioma]; var th: float = TALHE[l.bioma]
	if p.folhas > 0: _ring(8.0, p.folhas_raio, p.folhas, _tuft(), {"carta": false, "raio": p.folhas_raio, "talhe": th * 0.86}, sk)
	var fx: Array = FAIXAS[l.bioma]; var perto := clampf(p.relva * 0.40, 14.0, 30.0); var q := {"carta": true, "tex": load("res://assets/plants/leaf_%s.png" % fx[0]), "tex2": load("res://assets/plants/leaf_%s.png" % fx[1]), "luma_": Vector2(LUMA[fx[0]], LUMA[fx[1]]), "tex3": load("res://assets/plants/leaf_faixa_mata.png"), "luma3": LUMA.faixa_mata, "talhe3": MATO[l.bioma][0], "cor3": MATO[l.bioma][1]}
	_ring(8.0, perto, p.cartas * 2.1, _card(3, 2, 0.50), q.merged({"larg": 0.525, "raio": perto, "talhe": th * 1.20}), sk)
	_ring(16.0, p.relva, p.cartas * 0.85, _card(2, 1, 0.92), q.merged({"larg": 0.966, "raio0": perto, "raio": p.relva, "talhe": th * 1.26}), sk)

## As peças com chão de mata também são desenhadas, mesmo sem capim.
func _mata() -> void:
	for i in cover.size():
		if cover[i] > 8: continue
		for e in 4:
			var k := (((i / 256) * 8 + 2 + (e / 2) * 4) * 2048 + (i % 256) * 8 + 2 + (e % 2) * 4) * 4
			if land.ca[k] > 60 and land.cb[k + 2] > 90: cover[i] = 9; break

func _tuft() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 7; var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for b in 5:
		var a := r.randf() * TAU; var c := Vector3(cos(b * 1.3) * 0.11 * r.randf(), 0, sin(b * 1.3) * 0.11 * r.randf()); var s := Vector3(cos(a), 0, sin(a)); var f := Vector3(-s.z, 0, s.x); var h := r.randf_range(0.65, 1.0); var w := r.randf_range(0.0045, 0.0075); var cv := r.randf_range(0.04, 0.16); var o := v.size()
		for i in 3:
			var t := i / 3.0; var p := c + f * cv * t * t + Vector3(0, h * t, 0); var ww := w * (1.0 - t * 0.55)
			v.append(p - s * ww); v.append(p + s * ww); u.append(Vector2(0, t)); u.append(Vector2(1, t)); n.append(f); n.append(f)
		v.append(c + f * cv + Vector3(0, h, 0)); u.append(Vector2(0.5, 1)); n.append(f)
		for i in 2: ix.append_array([o + i * 2, o + i * 2 + 2, o + i * 2 + 1, o + i * 2 + 1, o + i * 2 + 2, o + i * 2 + 3])
		ix.append_array([o + 4, o + 6, o + 5])
	return _mesh(v, n, u, ix)

## Folhas em cruz com a faixa de capim: perto são três planos que se dobram ao vento; longe, dois planos largos.
func _card(planos: int, partes: int, meia: float) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for q in planos:
		var a := q * PI / planos; var s: Vector3 = Vector3(cos(a), 0, sin(a)) * float([1.0, 0.86, 1.1][q]); var f := Vector3(-s.z, 0, s.x).normalized(); var o := v.size()
		for i in partes + 1:
			var t := i / float(partes)
			for e in 2: v.append(s * (meia if e else -meia) + Vector3(0, t, 0)); u.append(Vector2(e * minf(meia * 1.05, 1.0), 1.0 - t)); n.append(f)
		for i in partes: ix.append_array([o + i * 2, o + i * 2 + 2, o + i * 2 + 1, o + i * 2 + 1, o + i * 2 + 2, o + i * 2 + 3])
	return _mesh(v, n, u, ix)

func _mesh(v: PackedVector3Array, n: PackedVector3Array, u: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

func _ring(size: float, radius: float, per_m2: float, mesh: ArrayMesh, par: Dictionary, sk: Dictionary) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/relva.gdshader")
	for k: String in ["alt", "chao_a", "chao_b", "normal", "correnteza"]: m.set_shader_parameter(k, land.tex[k])
	m.set_shader_parameter("nivel_", land.tex.nivel); m.set_shader_parameter("c_relva_a", sk.relva_a); m.set_shader_parameter("c_relva_b", sk.relva_b)
	for k: String in par: m.set_shader_parameter(k, par[k])
	mesh.surface_set_material(0, m); var r := RandomNumberGenerator.new(); r.seed = int(size * 31); var n := int(size * size * per_m2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; var g := int(ceil(sqrt(n)))
	for i in n:
		var a := r.randf() * TAU; var s := r.randf_range(0.8, 1.2); mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s, 1, s)), Vector3((i % g + r.randf()) / g * size, 0, (i / g + r.randf()) / g * size)))
	var k := int(ceil(radius / size)) * 2 + 1; var pool: Array[MultiMeshInstance3D] = []
	for i in k * k:
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; mi.visible = false; add_child(mi); pool.append(mi)
	rings.append({"size": size, "k": k, "pool": pool, "c": Vector2i(99999, 0), "r": radius})

func update(cam: Vector3) -> void:
	for q: Dictionary in rings:
		var s: float = q.size; var c := Vector2i(floori(cam.x / s), floori(cam.z / s))
		if c == q.c: continue
		q.c = c; var k: int = q.k; var h := k / 2
		for iz in range(-h, h + 1):
			for ix in range(-h, h + 1):
				var g := c + Vector2i(ix, iz); var mi: MultiMeshInstance3D = q.pool[posmod(g.y, k) * k + posmod(g.x, k)]
				if mi.has_meta("g") and mi.get_meta("g") == g: continue
				mi.set_meta("g", g); var x := g.x * s; var z := g.y * s; var a := clampi(int((x + 2048.0) / 16.0), 0, 255); var b := clampi(int((z + 2048.0) / 16.0), 0, 255)
				mi.visible = land.inside(x + s * .5, z + s * .5, 8.0) and cover[b * 256 + a] > 8
				if not mi.visible: continue
				var lo := 1e9; var hi := -1e9
				for e in 9: var y := land.height(x + (e % 3) * s * .5, z + (e / 3) * s * .5); lo = minf(lo, y); hi = maxf(hi, y)
				var rot := (g.x * 7 + g.y * 13) & 3; var bs := Basis(Vector3.UP, rot * PI * 0.5); var of: Vector3 = Vector3(x + s * .5, 0, z + s * .5) - bs * Vector3(s * .5, 0, s * .5)
				mi.transform = Transform3D(bs, of); mi.custom_aabb = AABB(Vector3(-1, lo - 3.0, -1), Vector3(s + 2, hi - lo + 6.5, s + 2))
