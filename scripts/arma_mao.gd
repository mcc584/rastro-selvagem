class_name ArmaMao
extends RefCounted
## Movimento das peças da arma e das mãos: atirar, abrir, recarregar, mirar e puxar o arco.

## A palma fica em -Y e os dedos em -Z: a direita encosta na arma virada para a esquerda, e a esquerda para a direita.
const PALMA_D := -PI * 0.5
const PALMA_E := PI * 0.5

signal som(nome: String)
signal capsula()
var id := ""
var no: Node3D
var i := {}
var d := {}
var tipo := ""
var estado := "pronta"            # pronta, tiro, ciclo, carga, saque
var t := 0.0
var dur := 1.0
var _p := {}                      # peça -> transform de repouso
var _feito := {}
var r := Transform3D.IDENTITY
var l := Transform3D.IDENTITY
var dedos_r := 0.95
var dedos_l := 0.80
var tem_l := true
var gat := 0.0
var puxa := 0.0                   # arco: 0 solto, 1 puxado
var giro := Vector3.ZERO          # inclinação extra da arma ao recarregar
var desce := Vector3.ZERO
var tambor := 0.0
var flecha: Node3D
var corda: MeshInstance3D
var _corda: ImmediateMesh

func _init(nome: String, n: Node3D) -> void:
	id = nome; no = n; i = ArmaLib.info(nome); d = Armas.ARMAS.get(nome, {}); tipo = d.get("tipo", "bino")
	for k: String in ["ferrolho", "gatilho", "bomba", "alavanca", "cao", "tambor", "carregador", "lam_c", "lam_b", "rol_c", "rol_b"]:
		var q := ArmaLib.part(no, k)
		if q: _p[k] = [q, q.transform]
	if tipo == "arco":
		flecha = ArmaLib.make("flecha"); no.add_child(flecha); corda = MeshInstance3D.new(); _corda = ImmediateMesh.new(); corda.mesh = _corda; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.03, 0.03, 0.03); m.roughness = 0.6; corda.material_override = m; no.add_child(corda)
	tick(0.0)

func v(k: String) -> Vector3: return ArmaLib.vec(i[k])

func ocupada() -> bool: return estado != "pronta"

func comecar(e: String, segundos: float) -> void: estado = e; t = 0.0; dur = maxf(segundos, 0.05); _feito.clear()

func _uma(k: String, quando: float, u: float) -> bool:
	if u < quando or _feito.has(k): return false
	_feito[k] = true; return true

static func f(a: float, b: float, u: float) -> float: return smoothstep(a, b, u)
static func vai(a: float, b: float, c: float, e: float, u: float) -> float: return smoothstep(a, b, u) * (1.0 - smoothstep(c, e, u))

func _peca(k: String, m: Transform3D) -> void:
	if _p.has(k): (_p[k][0] as Node3D).transform = (_p[k][1] as Transform3D) * m

func mao_d() -> Transform3D:
	if tipo == "bino": return Transform3D(Basis.from_euler(Vector3(0.95, -0.10, 0.0)) * Basis(Vector3.BACK, PALMA_D - 0.30), v("mao_d") + Vector3(0.028, -0.012, 0.004))
	if tipo == "revolver": return Transform3D(Basis.from_euler(Vector3(-0.20, 0.14, 0.0)) * Basis(Vector3.BACK, PALMA_D), v("mao_d") + Vector3(0.021, 0.006, 0.012))
	if tipo == "alavanca": return Transform3D(Basis.from_euler(Vector3(-0.55, 0.20, 0.0)) * Basis(Vector3.BACK, PALMA_D), v("mao_d") + Vector3(0.024, 0.004, 0.010))
	return Transform3D(Basis.from_euler(Vector3(-0.62, 0.18, 0.0)) * Basis(Vector3.BACK, PALMA_D), v("mao_d") + Vector3(0.024, 0.006, 0.004))

func mao_e() -> Transform3D:
	if tipo == "bino": return Transform3D(Basis.from_euler(Vector3(0.95, 0.10, 0.0)) * Basis(Vector3.BACK, PALMA_E + 0.30), v("mao_e") + Vector3(-0.028, -0.012, 0.004))
	if tipo == "revolver": return Transform3D(Basis.from_euler(Vector3(-0.25, -0.35, 0.0)) * Basis(Vector3.BACK, PI * 0.42), v("mao_d") + Vector3(-0.030, 0.002, -0.004))
	if tipo == "arco": return Transform3D(Basis.from_euler(Vector3(-0.15, -0.35, 0.0)) * Basis(Vector3.BACK, PALMA_E), v("mao_e") + Vector3(-0.026, 0.0, 0.006))
	return Transform3D(Basis.from_euler(Vector3(0.10, -0.75, 0.0)) * Basis(Vector3.BACK, PI), v("mao_e") + Vector3(-0.006, -0.016, 0.0))

## Avança a animação. Devolve true quando a ação termina.
func tick(dt: float) -> bool:
	var u := 1.0; var fim := false
	if estado != "pronta": t += dt; u = clampf(t / dur, 0.0, 1.0); fim = t >= dur
	r = mao_d(); l = mao_e(); giro = Vector3.ZERO; desce = Vector3.ZERO; dedos_r = 0.95; dedos_l = 0.80; tem_l = true
	_peca("gatilho", Transform3D(Basis(Vector3.RIGHT, -0.32 * gat), Vector3.ZERO))
	match tipo:
		"ferrolho": _ferrolho(u)
		"bomba": _bomba(u)
		"alavanca": _alavanca(u)
		"revolver": _revolver(u)
		"arco": _arco(u, dt)
		"bino": dedos_r = 0.72; dedos_l = 0.72
	if fim: estado = "pronta"
	return fim

func _mao_em(p: Vector3, eu: Vector3, k: float) -> void: r = r.interpolate_with(Transform3D(Basis.from_euler(eu) * Basis(Vector3.BACK, PALMA_D), p), k)

func _aberto(gir: float, rec: float) -> void:
	_peca("ferrolho", Transform3D(Basis(Vector3.BACK, deg_to_rad(float(i.gira)) * gir), Vector3(0, 0, float(i.curso) * rec)))

func _pega_ferrolho(gir: float, rec: float, k: float) -> void:
	var p := Basis(Vector3.BACK, deg_to_rad(float(i.gira)) * gir) * v("ferrolho") + Vector3(0, 0, float(i.curso) * rec); _mao_em(p + Vector3(0.026, -0.004, 0.022), Vector3(-0.15, 0.75, 0.25 + 0.5 * gir), k); dedos_r = lerpf(0.95, 0.70, k)

func _ferrolho(u: float) -> void:
	if estado == "ciclo":
		var g := vai(0.20, 0.32, 0.74, 0.85, u); var c := vai(0.33, 0.50, 0.55, 0.72, u); var k := vai(0.0, 0.18, 0.86, 1.0, u); _aberto(g, c); _pega_ferrolho(g, c, k); giro = Vector3(0.10, -0.05, -0.22) * k; desce = Vector3(0.0, -0.025, 0.01) * k
		if _uma("abre", 0.22, u): som.emit("ferrolho_abre")
		if _uma("cap", 0.47, u): capsula.emit()
		if _uma("fecha", 0.70, u): som.emit("ferrolho_fecha")
	elif estado == "carga":
		if d.get("mag", false):      # carregador destacável
			var k := vai(0.02, 0.22, 0.80, 0.98, u); giro = Vector3(0.18, 0.12, 0.30) * k; desce = Vector3(-0.02, 0.01, 0.03) * k; var c := vai(0.18, 0.34, 0.52, 0.70, u); _peca("carregador", Transform3D(Basis.IDENTITY, Vector3(0, -0.34 * c, 0.05 * c))); l = l.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.3, -0.4, 0.0)) * Basis(Vector3.BACK, PI), v("carregador") + Vector3(-0.01, -0.045 - 0.34 * c, 0.05 * c)), k); dedos_l = 0.75
			if _uma("tira", 0.18, u): som.emit("pente_tira")
			if _uma("poe", 0.66, u): som.emit("pente_poe")
		else:                         # cartucho a cartucho: aberto o tempo todo
			giro = Vector3(0.12, 0.05, 0.34); desce = Vector3(-0.015, 0.0, 0.02); _aberto(1.0, 1.0); var z := sin(u * PI); var p := v("ejeta").lerp(Vector3(0.16, -0.30, 0.16), z); _mao_em(p + Vector3(0.0, 0.055 * (1.0 - z), 0.02), Vector3(-0.95, 0.20, 0.0), 1.0); dedos_r = 0.62
			if _uma("poe", 0.90, u): som.emit("cartucho")
	elif estado == "abre":
		var g := f(0.25, 0.55, u); var c := f(0.55, 0.95, u); _aberto(g, c); _pega_ferrolho(g, c, f(0.0, 0.25, u)); giro = Vector3(0.12, 0.05, 0.34) * f(0.1, 0.9, u); desce = Vector3(-0.015, 0.0, 0.02) * f(0.1, 0.9, u)
		if _uma("abre", 0.4, u): som.emit("ferrolho_abre")
	elif estado == "fecha":
		var g := 1.0 - f(0.55, 0.75, u); var c := 1.0 - f(0.22, 0.52, u); _aberto(g, c); _pega_ferrolho(g, c, 1.0 - f(0.78, 1.0, u)); giro = Vector3(0.12, 0.05, 0.34) * (1.0 - f(0.5, 1.0, u)); desce = Vector3(-0.015, 0.0, 0.02) * (1.0 - f(0.5, 1.0, u))
		if _uma("fecha", 0.5, u): som.emit("ferrolho_fecha")
	else: _aberto(0.0, 0.0)

func _bomba(u: float) -> void:
	if estado == "ciclo":
		var c := vai(0.10, 0.40, 0.48, 0.80, u) * float(i.curso); _peca("bomba", Transform3D(Basis.IDENTITY, Vector3(0, 0, c))); _peca("ferrolho", Transform3D(Basis.IDENTITY, Vector3(0, 0, c))); l.origin.z += c; giro = Vector3(0.05, 0, -0.06) * vai(0.0, 0.3, 0.6, 1.0, u)
		if _uma("abre", 0.18, u): som.emit("bomba_abre")
		if _uma("cap", 0.38, u): capsula.emit()
		if _uma("fecha", 0.66, u): som.emit("bomba_fecha")
	elif estado == "carga":
		var z := 1.0 - vai(0.35, 0.70, 0.90, 1.0, u); giro = Vector3(0.10, 0.16, 0.55); desce = Vector3(-0.02, 0.03, 0.03); l = Transform3D(Basis.from_euler(Vector3(0.45, -0.5, 0.0)) * Basis(Vector3.BACK, PI), (v("carregador") + Vector3(-0.01, -0.050, 0.015)).lerp(Vector3(-0.16, -0.36, 0.10), z)); dedos_l = 0.65
		if _uma("poe", 0.72, u): som.emit("cartucho")
	else: _peca("bomba", Transform3D.IDENTITY); _peca("ferrolho", Transform3D.IDENTITY)

func _alavanca(u: float) -> void:
	if estado == "ciclo":
		var c := vai(0.08, 0.42, 0.50, 0.86, u); var a := Basis(Vector3.RIGHT, 1.02 * c); _peca("alavanca", Transform3D(a, Vector3.ZERO)); _peca("ferrolho", Transform3D(Basis.IDENTITY, Vector3(0, 0, float(i.curso) * c))); _peca("cao", Transform3D(Basis(Vector3.RIGHT, 0.75 * f(0.2, 0.42, u)), Vector3.ZERO)); var pv: Vector3 = (_p["alavanca"][0] as Node3D).position; r = Transform3D(a * r.basis, pv + a * (r.origin - pv)); giro = Vector3(0.14, 0, -0.10) * vai(0.0, 0.3, 0.6, 1.0, u)
		if _uma("abre", 0.15, u): som.emit("alavanca_abre")
		if _uma("cap", 0.40, u): capsula.emit()
		if _uma("fecha", 0.74, u): som.emit("alavanca_fecha")
	elif estado == "carga":
		var z := 1.0 - vai(0.35, 0.70, 0.90, 1.0, u); giro = Vector3(0.12, 0.05, 0.42); desce = Vector3(-0.02, 0.0, 0.03); _mao_em((v("carregador") + Vector3(0.040, -0.010, 0.045)).lerp(Vector3(0.17, -0.30, 0.16), z), Vector3(-0.35, 0.65, 0.0), 1.0); dedos_r = 0.6
		if _uma("poe", 0.72, u): som.emit("cartucho")
	else: _peca("alavanca", Transform3D.IDENTITY); _peca("ferrolho", Transform3D.IDENTITY); _peca("cao", Transform3D(Basis(Vector3.RIGHT, 0.75 if estado == "pronta" else 0.0), Vector3.ZERO))

func _revolver(u: float) -> void:
	if estado == "ciclo":
		_peca("cao", Transform3D(Basis(Vector3.RIGHT, 0.85 * vai(0.25, 0.75, 1.5, 2.0, u)), Vector3.ZERO)); _peca("tambor", Transform3D(Basis(Vector3.BACK, tambor + PI / 3.0 * f(0.3, 0.75, u)), Vector3.ZERO))
		if _uma("clic", 0.6, u): som.emit("cao"); 
		if u >= 1.0: tambor = fposmod(tambor + PI / 3.0, TAU)
	elif estado in ["carga", "abre", "fecha"]:
		var a := 1.0 if estado == "carga" else (f(0.15, 0.8, u) if estado == "abre" else 1.0 - f(0.2, 0.85, u)); _peca("tambor", Transform3D(Basis(Vector3.BACK, 0.55 * a) * Basis(Vector3.BACK, tambor), Vector3(-0.040, -0.006, 0) * a)); giro = Vector3(0.75, 0.22, 0.35) * a; desce = Vector3(-0.05, 0.02, 0.04) * a
		if estado == "carga":
			var z := 1.0 - vai(0.35, 0.70, 0.90, 1.0, u); l = Transform3D(Basis.from_euler(Vector3(-1.2, -0.3, 0.0)) * Basis(Vector3.BACK, PALMA_E), Vector3(-0.045, 0.02, 0.055).lerp(Vector3(-0.16, -0.26, 0.10), z)); dedos_l = 0.6
			if _uma("poe", 0.72, u): som.emit("cartucho")
		elif _uma("tam", 0.4, u): som.emit("tambor")
	else: _peca("tambor", Transform3D(Basis(Vector3.BACK, tambor), Vector3.ZERO)); _peca("cao", Transform3D(Basis(Vector3.RIGHT, 0.85 if estado == "pronta" else 0.0), Vector3.ZERO))

func _arco(u: float, _dt: float) -> void:
	var k := puxa; var rep: float = i.repouso; var cur: float = i.curso; var solta := estado == "ciclo"; var z := rep + (cur - 0.02) * k
	if solta: z = rep + sin(u * 60.0) * 0.012 * (1.0 - u)
	_peca("lam_c", Transform3D(Basis(Vector3.RIGHT, 0.24 * k), Vector3.ZERO)); _peca("lam_b", Transform3D(Basis(Vector3.RIGHT, -0.24 * k), Vector3.ZERO))
	var c := v("ferrolho"); var cc := ArmaLib.vec(i.cordas[0]); var cb := ArmaLib.vec(i.cordas[1]); var pc := Vector3(0, 0.29, -0.026); var pb := Vector3(0, -0.29, -0.026); var ro := Basis(Vector3.RIGHT, 0.24 * k)
	cc = pc + ro * (cc - pc); cb = pb + ro.inverse() * (cb - pb)
	for q: Array in [["rol_c", pc, ro, 1.0], ["rol_b", pb, ro.inverse(), -1.0]]:
		if _p.has(q[0]): var b0: Transform3D = _p[q[0]][1]; (_p[q[0]][0] as Node3D).transform = Transform3D((q[2] as Basis) * Basis(Vector3.RIGHT, 2.6 * k * float(q[3])), (q[1] as Vector3) + (q[2] as Basis) * (b0.origin - (q[1] as Vector3)))
	var nock := Vector3(0, 0, z); _corda.clear_surfaces(); _corda.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in [[cc, nock], [nock, cb], [cc + Vector3(0.006, 0, -0.03), cb + Vector3(0.006, 0, -0.03)], [cc + Vector3(-0.006, 0, -0.03), cb + Vector3(-0.006, 0, -0.03)]]:
		var a: Vector3 = s[0]; var b: Vector3 = s[1]; var y := (b - a).normalized(); var x := y.cross(Vector3.BACK).normalized() * 0.0011; var w := y.cross(x).normalized() * 0.0011
		for e in 3:
			var p0 := x * cos(e * TAU / 3) + w * sin(e * TAU / 3); var p1 := x * cos((e + 1) * TAU / 3) + w * sin((e + 1) * TAU / 3)
			for q: Vector3 in [a + p0, b + p0, b + p1, a + p0, b + p1, a + p1]: _corda.surface_set_normal((p0 + p1).normalized()); _corda.surface_add_vertex(q)
	_corda.surface_end()
	if flecha: flecha.visible = estado != "ciclo" and not (estado == "carga" and u < 0.45); flecha.position = Vector3(0, 0, z - 0.385)
	var m := Transform3D(Basis.from_euler(Vector3(0.0, 0.10, 0.0)) * Basis(Vector3.BACK, PALMA_D), Vector3(0.030, -0.006, z + 0.030)); dedos_r = 0.85
	if estado == "carga": var y := vai(0.0, 0.25, 0.55, 0.9, u); m.origin = m.origin.lerp(Vector3(0.22, 0.05, 0.42), y)
	elif k < 0.02 and not solta: m.origin += Vector3(0.0, -0.01, 0.0)
	r = m; dedos_l = 0.85
	if estado == "carga" and _uma("poe", 0.8, u): som.emit("flecha_poe")
	if c == Vector3.ZERO: pass
	giro = Vector3(0, 0, -0.10) * (1.0 - k)
