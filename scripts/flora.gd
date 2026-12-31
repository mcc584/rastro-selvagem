class_name Flora
extends Node3D
## Vegetação e pedras: malha detalhada perto, malha simples por célula, imagem ao longe. Também dá colisão e consulta.

const CELL := 64.0
const H0 := -2048.0
const NEAR := {"arvore": 30.0, "moita": 22.0, "rasteira": 16.0, "pedra": 38.0}
const TRECHO := 56.0          # chumbo: metros de mata em cada busca; até 40 m do cano basta uma
const MAIOR := 8.0            # nenhuma planta para tiro a mais que isto do pé dela: a maior pedra, na savana, tem 7 m de raio
const DEITADO := 4.0         # tronco caído: até onde ele vai, em vezes a escala, contado do meio; a forma dele está em _deitado()
const COPA := 30.0            # nem a esta altura do chão: o tronco mais alto conta até 20 m, e o resto é folga para barranco

var land: Land
var bin: PackedFloat32Array
var kinds := {}
var tree_near := 90.0
var density := 1.0            # alcance das plantas baixas (0.5 a 1.3)
var focus_dir := Vector3.ZERO # luneta: carrega árvores no cone de visão
var focus_near := 0.0
var sombra_perto := 30.0       # até aqui a malha detalhada faz sombra; depois, a vista pré-desenhada
var _alc := 0.0
var _cam := Vector3(INF, INF, INF)
var _near_cam := {}
var _queue: Array = []
var _order: Array = []
var _turn := 0
var _imp: Array[MultiMeshInstance3D] = []
var _imp_mat: ShaderMaterial
var _solid := {}
var _shapes := {}
var _solid_cell := Vector2i(999, 999)
var _hull := {}

## A faixa de mata em volta de um disparo de chumbo: a lista curta de troncos e pedras que os bagos dele conferem, a mesma para todos. Quem enche é ray_bago().
class Mata extends RefCounted:
	var o: Vector3                       # de onde o tiro saiu
	var u: Vector3                       # para onde foi, no plano do chão, e o lado disso
	var lado: Vector3
	var folga: float                     # meia largura da faixa no cano, em metros, e quanto ela cresce por metro. Só mudam o custo: ray_bago() confere cada bago
	var abre: float
	var de := -MAIOR                     # de onde até onde já foi procurada, em metros à frente do cano
	var ate := -MAIOR
	var l := PackedVector4Array()        # [metros à frente do cano, começo da planta em bin, raio no pé, espécie], do cano para longe
	var grossa := 0.0                    # raio da maior da lista
	var que := ""                        # em que o último bago que bateu bateu: tronco ou pedra

	func _init(boca := Vector3.ZERO, dir := Vector3.FORWARD, angulo := 0.0) -> void:
		o = boca; u = Vector3(dir.x, 0, dir.z).normalized() if absf(dir.y) < 0.999 else Vector3.RIGHT; lado = Vector3(-u.z, 0, u.x); folga = 0.3 + dir.y * dir.y; abre = tan(angulo) / maxf(Vector2(dir.x, dir.z).length(), 0.2)      # a prumo, o chumbo abre todo para os lados

func setup(l: Land) -> void:
	land = l; Plants.bioma = l.bioma; Plants.cache.clear()
	bin = FileAccess.get_file_as_bytes(l.dir + "plantas.bin").to_float32_array()
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(l.dir + "plantas.json"))
	for k: String in js:
		var q: Dictionary = Plants.LOOK[k]; var ms := Plants.meshes(k); var g: String = q.g; var nr: float = NEAR[g]; var tree := g == "arvore"
		var r: float = q.get("r", 0.0)
		var d := {"off": int(js[k].off) / 4, "n": int(js[k].n), "cel": FileAccess.get_file_as_bytes(l.dir + "cel_%s.bin" % k).to_int32_array(), "g": g, "r": r, "near": nr, "raio": q.get("raio", 0.0), "tiro": DEITADO if k == "tronco" else (0.8 if g == "pedra" else q.get("raio", 0.0)), "que": "pedra" if g == "pedra" and k != "tronco" else "tronco",
			"lod0": Plants.dress(ms[0], k, -10.0, nr), "lod1": Plants.dress(ms[1], k, nr, r, tree), "tiles": {}, "t": 1 if tree or r <= 170.0 else 2, "aabb": ms[0].get_aabb()}
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = d.lod0; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "perto_" + k; mi.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 160, 120))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tree or k in ["aguape", "vitoria", "flor_branca", "flor_amarela"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi); d.mm = mm; d.mi = mi; kinds[k] = d; _order.append(k); _near_cam[k] = Vector3(INF, INF, INF)
	_make_impostors()

func _make_impostors() -> void:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/plants/imp_%s.json" % land.bioma))
	_imp_mat = ShaderMaterial.new(); _imp_mat.shader = load("res://shaders/impostor.gdshader"); _imp_mat.set_shader_parameter("cor", load("res://assets/plants/imp_%s_cor.png" % land.bioma)); _imp_mat.set_shader_parameter("cor_s", load("res://assets/plants/imp_%s_cor.png" % land.bioma)); _imp_mat.set_shader_parameter("nor", load("res://assets/plants/imp_%s_nor.png" % land.bioma))
	var w := PackedFloat32Array(); var va := PackedVector3Array(); var vb := PackedVector3Array(); var ct := PackedFloat32Array(); var ks: Array = js.kinds
	for i in 8:
		var q: Dictionary = Plants.LOOK[ks[i]] if i < ks.size() else {}
		w.append(js.w[i] if i < ks.size() else 1.0); va.append(q.get("va", Vector3.ONE)); vb.append(q.get("vb", Vector3.ONE)); ct.append(q.get("corte", 0.0))
	_imp_mat.set_shader_parameter("largura", w); _imp_mat.set_shader_parameter("var_a", va); _imp_mat.set_shader_parameter("var_b", vb); _imp_mat.set_shader_parameter("corte", ct); _imp_mat.set_shader_parameter("linhas", float(ks.size()))
	var qm := ArrayMesh.new(); var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.5, 0, 0), Vector3(.5, 0, 0), Vector3(.5, 1, 0), Vector3(-.5, 1, 0)]); ar[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	ar[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]); ar[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2]); qm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); qm.surface_set_material(0, _imp_mat)
	var b := FileAccess.get_file_as_bytes(land.dir + "arvores.bin"); var c := FileAccess.get_file_as_bytes(land.dir + "arvores_cel.bin").to_int32_array()
	for i in 256:
		var n := c[i + 1] - c[i]
		if n == 0: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = qm; mm.instance_count = n; mm.buffer = b.slice(c[i] * 64, c[i + 1] * 64).to_float32_array()
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var x := H0 + (i % 16) * 256.0; var z := H0 + (i / 16) * 256.0; mi.custom_aabb = AABB(Vector3(x - 15, land.meta.hmin - 5.0, z - 15), Vector3(286, land.meta.hmax - land.meta.hmin + 45.0, 286)); mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi); _imp.append(mi)

func _want(d: Dictionary, cam: Vector3) -> Dictionary:
	var w := {}; var t: int = d.t; var s := CELL * t; var n := 64 / t; var tree: bool = d.g == "arvore"; var r: float = tree_near if tree else d.r * density
	var a := Vector2i(floori((cam.x - r - H0) / s), floori((cam.z - r - H0) / s)); var b := Vector2i(floori((cam.x + r - H0) / s), floori((cam.z + r - H0) / s))
	var far := focus_near if tree and focus_near > r else 0.0
	if far > 0.0: a = Vector2i(floori((cam.x - far - H0) / s), floori((cam.z - far - H0) / s)); b = Vector2i(floori((cam.x + far - H0) / s), floori((cam.z + far - H0) / s))
	for iz in range(maxi(a.y, 0), mini(b.y, n - 1) + 1):
		for ix in range(maxi(a.x, 0), mini(b.x, n - 1) + 1):
			var x0 := H0 + ix * s; var z0 := H0 + iz * s; var dx := maxf(maxf(x0 - cam.x, cam.x - x0 - s), 0.0); var dz := maxf(maxf(z0 - cam.z, cam.z - z0 - s), 0.0); var q := sqrt(dx * dx + dz * dz)
			if q < r + 12.0: w[iz * n + ix] = q
			elif far > 0.0 and q < far:
				var v := Vector2(x0 + s * .5 - cam.x, z0 + s * .5 - cam.z); var f := Vector2(focus_dir.x, focus_dir.z).normalized()
				if v.dot(f) > 0.0 and absf(v.cross(f)) < s * .75 + v.length() * .16: w[iz * n + ix] = q
	return w

func _tile(k: String, d: Dictionary, id: int) -> void:
	var t: int = d.t; var n := 64 / t; var ix := id % n; var iz := id / n; var c: PackedInt32Array = d.cel; var buf := PackedFloat32Array()
	for j in t:
		var a := (iz * t + j) * 64 + ix * t
		buf.append_array(bin.slice(d.off + c[a] * 12, d.off + c[a + t] * 12))
	if buf.is_empty(): d.tiles[id] = null; return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = d.lod1; mm.instance_count = buf.size() / 12; mm.buffer = buf
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if d.g in ["moita", "rasteira"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); d.tiles[id] = mi

func _sombra(d: Dictionary, id: int, q: float) -> void: if d.g == "arvore" and d.tiles[id]: d.tiles[id].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q < sombra_perto + 14.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Diz aos shaders até onde vai a árvore em malha. Com luneta o limite cresce, mas só depois que as peças novas chegaram.
func alcance() -> void:
	sombra_perto = clampf(tree_near * 0.34, 15.0, 46.0); RenderingServer.global_shader_parameter_set("sombra_perto", sombra_perto); _alc = maxf(focus_near, tree_near) if _queue.is_empty() else tree_near; RenderingServer.global_shader_parameter_set("tree_near", _alc)

## Atualiza o que está carregado. all = carrega tudo de uma vez (início ou viagem rápida).
func update(cam: Vector3, all := false) -> void:
	if all or cam.distance_squared_to(_cam) > 144.0:
		_cam = cam; _queue.clear()
		for k: String in kinds:
			var d: Dictionary = kinds[k]; var w := _want(d, cam)
			for id: int in d.tiles.keys():
				if not w.has(id):
					if d.tiles[id]: d.tiles[id].queue_free()
					d.tiles.erase(id)
			for id: int in w:
				if not d.tiles.has(id): _queue.append([w[id], k, id])
				else: _sombra(d, id, w[id])
		_queue.sort_custom(func(x, y): return x[0] > y[0])
	var n := _queue.size() if all else mini(_queue.size(), 5)
	for i in n:
		var q: Array = _queue.pop_back(); var d: Dictionary = kinds[q[1]]
		if not d.tiles.has(q[2]): _tile(q[1], d, q[2]); _sombra(d, q[2], q[0])
	if _alc < focus_near and _queue.is_empty(): alcance()
	var cota := _order.size() if all else 6      # poucos microssegundos cada; seis por quadro acompanham o jipe em velocidade máxima
	for i in _order.size():
		_turn = (_turn + 1) % _order.size(); var k: String = _order[_turn]
		if all or cam.distance_squared_to(_near_cam[k]) > 6.25: _near(k, cam); cota -= 1
		if cota <= 0: break

func refocus(dir: Vector3, near: float) -> void:
	focus_dir = dir; focus_near = near; _cam = Vector3(INF, INF, INF)
	if _alc > maxf(near, tree_near): _alc = tree_near; RenderingServer.global_shader_parameter_set("tree_near", _alc)

func _near(k: String, cam: Vector3) -> void:
	_near_cam[k] = cam; var d: Dictionary = kinds[k]; var r: float = d.near + 4.0; var r2 := r * r; var buf := PackedFloat32Array(); var c: PackedInt32Array = d.cel; var o: int = d.off
	for iz in range(clampi(floori((cam.z - r - H0) / CELL), 0, 63), clampi(floori((cam.z + r - H0) / CELL), 0, 63) + 1):
		for ix in range(clampi(floori((cam.x - r - H0) / CELL), 0, 63), clampi(floori((cam.x + r - H0) / CELL), 0, 63) + 1):
			for i in range(c[iz * 64 + ix], c[iz * 64 + ix + 1]):
				var a := o + i * 12; var dx := bin[a + 3] - cam.x; var dz := bin[a + 11] - cam.z
				if dx * dx + dz * dz < r2: buf.append_array(bin.slice(a, a + 12))
	var mm: MultiMesh = d.mm; mm.instance_count = 0; mm.instance_count = buf.size() / 12
	if buf.size() > 0: mm.buffer = buf
	(d.mi as MultiMeshInstance3D).custom_aabb = AABB(cam - Vector3(r + 12, 80, r + 12), Vector3(r * 2 + 24, 160, r * 2 + 24)); d.mi.visible = buf.size() > 0

# ------------------------------------------------------------------ consulta e colisão
## Chama f(pos, altura, raio, espécie) para cada tronco a até r metros.
func trunks(p: Vector3, r: float) -> Array:
	var out := []
	for k: String in kinds:
		var d: Dictionary = kinds[k]
		if d.raio <= 0.0: continue
		var c: PackedInt32Array = d.cel; var o: int = d.off
		for iz in range(clampi(floori((p.z - r - H0) / CELL), 0, 63), clampi(floori((p.z + r - H0) / CELL), 0, 63) + 1):
			for ix in range(clampi(floori((p.x - r - H0) / CELL), 0, 63), clampi(floori((p.x + r - H0) / CELL), 0, 63) + 1):
				for i in range(c[iz * 64 + ix], c[iz * 64 + ix + 1]):
					var a := o + i * 12; var dx := bin[a + 3] - p.x; var dz := bin[a + 11] - p.z
					if dx * dx + dz * dz < r * r:
						var h := Vector3(bin[a + 1], bin[a + 5], bin[a + 9]).length(); out.append([Vector3(bin[a + 3], bin[a + 7], bin[a + 11]), h, h * float(d.raio), k])
	return out

func _capsule(r: float) -> Shape3D:
	var q := snappedf(maxf(r, 0.06), 0.03)
	if not _shapes.has(q): var s := CylinderShape3D.new(); s.radius = q; s.height = 6.0; _shapes[q] = s
	return _shapes[q]

func _rock(k: String, sc: float) -> Shape3D:
	var q := snappedf(sc, 0.08); var id := k + str(q)
	if not _shapes.has(id):
		if not _hull.has(k):
			var v := {}
			for p: Vector3 in (Plants.meshes(k)[1] as Mesh).get_faces(): v[p.snappedf(0.01)] = true
			_hull[k] = v.keys()
		var pt := PackedVector3Array()
		for p: Vector3 in _hull[k]: pt.append(p * q)
		var s := ConvexPolygonShape3D.new(); s.points = pt; _shapes[id] = s
	return _shapes[id]

## Colisão de troncos e pedras em volta de p (3×3 células).
func solids(p: Vector3) -> void:
	var c := Vector2i(floori((p.x - H0) / CELL), floori((p.z - H0) / CELL))
	if c == _solid_cell: return
	_solid_cell = c
	for q: Vector2i in _solid.keys():
		if maxi(absi(q.x - c.x), absi(q.y - c.y)) > 1: _solid[q].queue_free(); _solid.erase(q)
	for z in range(-1, 2):
		for x in range(-1, 2):
			var q := c + Vector2i(x, z)
			if q.x < 0 or q.y < 0 or q.x > 63 or q.y > 63 or _solid.has(q): continue
			var b := StaticBody3D.new(); b.collision_layer = 2; b.collision_mask = 0; b.position = Vector3(H0 + (q.x + .5) * CELL, 0, H0 + (q.y + .5) * CELL); var ow := b.create_shape_owner(b)
			for k: String in kinds:
				var d: Dictionary = kinds[k]
				if d.raio <= 0.0 and d.g != "pedra": continue
				var ce: PackedInt32Array = d.cel; var o: int = d.off
				for i in range(ce[q.y * 64 + q.x], ce[q.y * 64 + q.x + 1]):
					var a := o + i * 12; var bs := Basis(Vector3(bin[a], bin[a + 4], bin[a + 8]), Vector3(bin[a + 1], bin[a + 5], bin[a + 9]), Vector3(bin[a + 2], bin[a + 6], bin[a + 10])); var sc := bs.y.length(); var po := Vector3(bin[a + 3], bin[a + 7], bin[a + 11]) - b.position
					var ob := b.create_shape_owner(b)
					if d.g == "pedra":
						if k != "tronco" and sc < 0.35: continue
						b.shape_owner_add_shape(ob, _rock(k, sc)); b.shape_owner_set_transform(ob, Transform3D(bs.orthonormalized(), po))
					else: b.shape_owner_add_shape(ob, _capsule(sc * float(d.raio))); b.shape_owner_set_transform(ob, Transform3D(Basis(), po + Vector3(0, 2.6, 0)))
			b.remove_shape_owner(ow); add_child(b); _solid[q] = b

## A forma que para bala e chumbo: o tronco afina e conta até 70% da altura; a pedra é reta e conta até 62%. O raio no pé é `tiro` vezes a altura, e 0 não para nada. O
## tronco caído tem a conta dele, em _deitado(). A planta começa em e de bin; a linha do tiro passa a pe metros do pé dela e y metros acima.
func _bate(kd: Dictionary, e: int, pe: float, y: float) -> bool:
	var h := Vector3(bin[e + 1], bin[e + 5], bin[e + 9]).length(); var r: float = h * kd.tiro
	return y >= -0.5 and (y <= h * 0.62 and pe < r if kd.g == "pedra" else y <= h * 0.7 and pe < r * minf(1.0 - y / h, 1.0))

## Onde a reta a→b entra no tronco caído, de 0 a 1, ou INF: um cilindro de ponta a ponta do modelo, com o raio dele no meio. Quem já começa dentro sai livre.
func _deitado(e: int, a: Vector3, b: Vector3) -> float:
	var ex := Vector3(bin[e], bin[e + 4], bin[e + 8]); var ey := Vector3(bin[e + 1], bin[e + 5], bin[e + 9]); var ez := Vector3(bin[e + 2], bin[e + 6], bin[e + 10])
	var p := Vector3(bin[e + 3], bin[e + 7], bin[e + 11]) - ex * 3.2 + ey * 0.15 - ez * 0.12; var n := ex * 6.4 + ey * 0.03 + ez * 0.24; var c := n.length(); n /= c
	var o := a - p; var d := b - a; var od := o.dot(n); var dd := d.dot(n); var op := o - n * od; var dp := d - n * dd; var r := 0.2 * ey.length()
	var A := dp.length_squared(); var B := op.dot(dp); var C := op.length_squared() - r * r; var t0 := -INF; var t1 := INF
	if A > 1e-9:
		var q := B * B - A * C
		if q < 0.0: return INF
		q = sqrt(q); t0 = (-B - q) / A; t1 = (-B + q) / A
	elif C > 0.0: return INF
	if absf(dd) > 1e-9: t0 = maxf(t0, -od / dd if dd > 0.0 else (c - od) / dd); t1 = minf(t1, (c - od) / dd if dd > 0.0 else -od / dd)
	elif od < 0.0 or od > c: return INF
	return t0 if t0 <= t1 and t0 >= 0.0 and t0 <= 1.0 else INF

## Primeiro tronco ou pedra no caminho a→b; devolve {t, kind} ou {}.
func ray(a: Vector3, b: Vector3) -> Dictionary:
	var d := Vector2(b.x - a.x, b.z - a.z); var l := d.length(); var best := INF; var bk := ""
	if l < 0.01: return {}
	var u := d / l; var seen := {}; var st := 0.0
	while st < l + CELL:
		var s := minf(st, l); var cx := floori((a.x + u.x * s - H0) / CELL); var cz := floori((a.z + u.y * s - H0) / CELL); st += CELL * .5
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				var q := Vector2i(cx + ox, cz + oz)
				if seen.has(q) or q.x < 0 or q.y < 0 or q.x > 63 or q.y > 63: continue
				seen[q] = true; var id := q.y * 64 + q.x
				for k: String in kinds:
					var kd: Dictionary = kinds[k]
					if kd.tiro <= 0.0: continue
					var c: PackedInt32Array = kd.cel; var o: int = kd.off
					for i in range(c[id], c[id + 1]):
						var e := o + i * 12; var rx := bin[e + 3] - a.x; var rz := bin[e + 11] - a.z; var al := rx * u.x + rz * u.y
						if k == "tronco":
							if al > -MAIOR and al < l + MAIOR and absf(rx * u.y - rz * u.x) < MAIOR: var x := _deitado(e, a, b); if x < best: best = x; bk = k
							continue
						if al < 0.0 or al > l: continue
						var pe := absf(rx * u.y - rz * u.x); var t := al / l
						if pe > Vector3(bin[e + 1], bin[e + 5], bin[e + 9]).length() * float(kd.tiro): continue
						if t < best and _bate(kd, e, pe, lerpf(a.y, b.y, t) - bin[e + 7]): best = t; bk = k
		if best < INF and st > best * l + CELL * 2.0: break
	return {} if best == INF else {"t": best, "kind": bk}

## O mesmo que ray, para um bago: confere só as plantas da faixa do disparo dele. O primeiro bago que sai do pedaço já procurado procura o seguinte, para todos.
## Devolve onde ele bate, de 0 a 1 no caminho a→b, ou INF, e deixa em m.que no que bateu: sem montar dicionário, porque são centenas de bagos por quadro.
func ray_bago(m: Mata, a: Vector3, b: Vector3) -> float:
	var r := b - m.o; var sb := r.dot(m.u); var sa := (a - m.o).dot(m.u); var tras := minf(sa, sb); var fora := absf(r.dot(m.lado)); var larga := m.folga + m.abre * absf(sb)
	if sb > m.ate - MAIOR or fora > larga or tras < m.de:
		if minf(a.y, b.y) > maxf(land.height(a.x, a.z), land.height(b.x, b.z)) + COPA: return INF
		if tras < m.de: return _ray_atrasado(m, a, b)
		if fora > larga or sb > m.ate + TRECHO: m.de = tras - TRECHO; m.ate = m.de - MAIOR; m.l.clear()      # o vento o levou para fora, ou ele desce longe: a faixa recomeça aqui
		while fora > m.folga + m.abre * absf(sb): m.folga *= 2.0; m.abre *= 2.0
		while sb > m.ate - MAIOR: _procura(m)
	var q := m.l; var i := q.bsearch(Vector4(tras - m.grossa, 0, 0, 0)); var fim := maxf(sa, sb) + m.grossa
	if i >= q.size() or q[i].x > fim: return INF
	var d := Vector2(b.x - a.x, b.z - a.z); var l := d.length(); var best := INF
	if l < 0.01: return INF
	var u := d / l
	while i < q.size() and q[i].x <= fim:
		var v := q[i]; var e := int(v.y); var rx := bin[e + 3] - a.x; var rz := bin[e + 11] - a.z; var pe := absf(rx * u.y - rz * u.x); i += 1
		if pe > v.z: continue
		var kd: Dictionary = kinds[_order[int(v.w)]]
		if kd.tiro == DEITADO:
			var x := _deitado(e, a, b); if x < best: best = x; m.que = kd.que
			continue
		var al := rx * u.x + rz * u.y; var t := al / l
		if al < 0.0 or al > l or t >= best: continue
		if _bate(kd, e, pe, lerpf(a.y, b.y, t) - bin[e + 7]): best = t; m.que = kd.que
	return best

## Bago que atravessou um animal e ficou muito atrás dos outros, onde a faixa já não vale: confere a mata toda em volta, como a bala.
func _ray_atrasado(m: Mata, a: Vector3, b: Vector3) -> float:
	var x := ray(a, b)
	if x.is_empty(): return INF
	m.que = kinds[x.kind].que; return x.t

## Põe na lista o próximo trecho da faixa.
func _procura(m: Mata) -> void:
	var s0 := m.ate; var s1 := s0 + TRECHO; m.ate = s1; var g := m.folga + m.abre * maxf(absf(s0), absf(s1)) + MAIOR; var p := m.o + m.u * s0; var q := m.o + m.u * s1; var novas := PackedVector4Array()
	for iz in range(clampi(floori((minf(p.z, q.z) - g - H0) / CELL), 0, 63), clampi(floori((maxf(p.z, q.z) + g - H0) / CELL), 0, 63) + 1):
		for ix in range(clampi(floori((minf(p.x, q.x) - g - H0) / CELL), 0, 63), clampi(floori((maxf(p.x, q.x) + g - H0) / CELL), 0, 63) + 1):
			for n in _order.size():
				var kd: Dictionary = kinds[_order[n]]; var k: float = kd.tiro
				if k <= 0.0: continue
				var c: PackedInt32Array = kd.cel; var o: int = kd.off
				for i in range(c[iz * 64 + ix], c[iz * 64 + ix + 1]):
					var e := o + i * 12; var rx := bin[e + 3] - m.o.x; var rz := bin[e + 11] - m.o.z; var s := rx * m.u.x + rz * m.u.z
					if s < s0 or s >= s1: continue
					var pe := absf(rx * m.lado.x + rz * m.lado.z) - m.folga - m.abre * absf(s)
					if pe > MAIOR: continue
					var r := Vector3(bin[e + 1], bin[e + 5], bin[e + 9]).length() * k
					if pe < r: novas.append(Vector4(s, e, r, n)); m.grossa = maxf(m.grossa, r)
	novas.sort(); m.l.append_array(novas)
