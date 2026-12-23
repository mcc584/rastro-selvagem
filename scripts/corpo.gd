class_name Corpo
extends Node3D
## Corpo do caçador: roupas e poses calculadas a cada quadro (andar, correr, agachar, deitar, mirar, dirigir, nadar).

const DIR := "res://assets/hunter/"
const CHAPEUS := ["bone", "chapeu", "gorro"]
const CORES := [Color(1, 1, 1), Color(1.25, 0.95, 0.62), Color(0.70, 0.95, 0.72), Color(1.45, 1.40, 1.30), Color(0.62, 0.66, 0.74), Color(1.75, 0.75, 0.40), Color(0.45, 0.42, 0.38), Color(1.15, 0.70, 0.60)]
static var _js: Dictionary = {}
static var _cena: PackedScene
var sk: Skeleton3D
var B: Dictionary[String, int] = {}                      # nome -> índice
var R: Dictionary[String, Vector3] = {}                      # nome -> posição de repouso
var Q: Dictionary[String, Quaternion] = {}                      # rotação global de cada osso na pose atual
var P: Dictionary[String, Vector3] = {}                      # posição global
var pai: Dictionary[String, String] = {}
var ordem: Array[String] = []
var malhas := {}
var so_bracos := false
var arma: Node3D                 # nó da arma nas mãos (filho deste corpo)
var arma_nome := ""
# estado (quem usa preenche)
var vel := Vector3.ZERO          # velocidade local: x lado, z frente negativa
var post := 0.0                  # 0 em pé, 1 agachado, 2 deitado
var mira := 0.0
var inclina := 0.0               # para onde olha, em radianos (cima positivo)
var assento := ""                # "", quad, quad_g, jipe, jipe_p
var nado := 0.0
var volante := 0.0
var fase := 0.0
var alvo_r := Transform3D.IDENTITY   # mãos no espaço da arma
var alvo_l := Transform3D.IDENTITY
var dedos_r := 1.0
var dedos_l := 0.8
var gatilho := 0.0
var ind_r := -1.0                 # indicador direito fechado de propósito (binóculo); -1 = segue o gatilho
var tem_mao_l := true
var giro_corpo := 0.0            # só na tela: ombro esquerdo à frente
var chao := Callable()           # (x,z) -> altura relativa, opcional
var _t := 0.0

static func dados() -> Dictionary:
	if _js.is_empty(): _js = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cacador.json"))
	return _js

func montar(bracos := false) -> void:
	so_bracos = bracos; var js := dados()
	if not _cena: _cena = load(DIR + "cacador.glb")
	var c: Node3D = _cena.instantiate(); add_child(c); sk = c.find_children("*", "Skeleton3D", true, false)[0]
	for o: Dictionary in js.ossos:
		var n: String = o.n; B[n] = sk.find_bone(n); R[n] = Vector3(o.r[0], o.r[1], o.r[2]); pai[n] = "" if o.p < 0 else str(js.ossos[o.p].n); ordem.append(n); Q[n] = Quaternion.IDENTITY; P[n] = R[n]
	for m: Node in c.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D; malhas[str(mi.name)] = mi; mi.material_override = _material("bracos" if mi.name == "bracos" else "cacador")
		if bracos: mi.visible = mi.name == "bracos"; (mi.material_override as ShaderMaterial).set_shader_parameter("perto", 0.10); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 2.0

func _material(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/roupa.gdshader")
	for k: String in ["cor", "nor", "orm"]: m.set_shader_parameter("t_" + k, TexLeve.abre(DIR + n + "_" + k + ".png"))
	return m

## roupa: {chapeu 0..2, lenco bool, mochila bool, jaqueta cor, calca cor}
func vestir(v: Dictionary) -> void:
	for i in CHAPEUS.size(): malhas[CHAPEUS[i]].visible = not so_bracos and int(v.get("chapeu", 0)) == i
	malhas.lenco.visible = not so_bracos and v.get("lenco", true); malhas.mochila.visible = not so_bracos and v.get("mochila", true)
	for m: String in malhas: (malhas[m].material_override as ShaderMaterial).set_shader_parameter("tinta", CORES[int(v.get("cor", 0)) % CORES.size()])

func sombra_so(on: bool) -> void:
	for m: String in malhas: malhas[m].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func por_arma(n: String, luneta: String) -> void:
	if arma: arma.queue_free(); arma = null
	arma_nome = n; ind_r = 0.66 if n == "binoculo" else -1.0
	if n != "": arma = ArmaLib.make(n, luneta); add_child(arma)

static func base(y: Vector3, x: Vector3) -> Basis:
	var b := y.normalized(); var a := (x - b * x.dot(b)).normalized(); return Basis(a, b, a.cross(b))

func _rot(n: String, q: Quaternion) -> void:
	## gira o osso no mundo do corpo, depois do pai
	var p: String = pai[n]; Q[n] = q
	P[n] = P[p] + Q[p] * (R[n] - R[p]) if p != "" else P[n]

func _membro(a: String, b: String, c: String, alvo: Vector3, polo: Vector3) -> void:
	## dois ossos (a: raiz, b: meio) até o alvo de c, com o cotovelo/joelho para o lado de polo
	var l1 := R[a].distance_to(R[b]); var l2 := R[b].distance_to(R[c]); var o: Vector3 = P[a]; var d := alvo - o; var L := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.0015); d = d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + L * L) / (2.0 * L); var h := sqrt(maxf(l1 * l1 - x * x, 0.0)); var pl := polo - d * polo.dot(d); pl = pl.normalized() if pl.length() > 0.001 else Vector3.BACK
	var m := o + d * x + pl * h; var f := o + d * L
	var rd: Vector3 = (R[c] - R[a]).normalized(); var rp: Vector3 = R[b] - R[a]; rp = (rp - rd * rp.dot(rd)).normalized()
	Q[a] = (base(m - o, pl) * base(R[b] - R[a], rp).inverse()).get_rotation_quaternion(); P[b] = m; Q[b] = (base(f - m, pl) * base(R[c] - R[b], rp).inverse()).get_rotation_quaternion(); P[c] = f

func _braco(s: String, mao: Transform3D, polo: Vector3) -> void:
	## mao: origem no meio da palma; -Z = ponta dos dedos; -Y = palma
	var e := _js.eixos as Dictionary; var ex := Vector3(e["eixo" + s][0], e["eixo" + s][1], e["eixo" + s][2]); var pa := Vector3(e["palma" + s][0], e["palma" + s][1], e["palma" + s][2])
	var q := (base(-mao.basis.z, -mao.basis.y) * base(ex, pa).inverse()).get_rotation_quaternion(); var pulso := mao.origin - q * (ex * 0.078 + pa * 0.022)
	_rot("clav" + s, Q.peito); P["braco" + s] = P["clav" + s] + Q["clav" + s] * (R["braco" + s] - R["clav" + s]); var falta := pulso - P["braco" + s]; P["braco" + s] += falta.normalized() * clampf(falta.length() - 0.505, 0.0, 0.16 if so_bracos else 0.07); _membro("braco" + s, "ante" + s, "mao" + s, pulso, polo); Q["mao" + s] = q
	# torção do antebraço acompanha a mão
	var a: Quaternion = Q["ante" + s]; var ax: Vector3 = (P["mao" + s] - P["ante" + s]).normalized(); var df := q * a.inverse(); var t := 2.0 * atan2(Vector3(df.x, df.y, df.z).dot(ax), df.w); t = wrapf(t, -PI, PI); Q["torce" + s] = Quaternion(ax, t * 0.6) * a; P["torce" + s] = P["ante" + s] + a * (R["torce" + s] - R["ante" + s])

func _dedos(s: String, f: float, ind: float, polegar: float) -> void:
	## f: fechamento geral; ind: indicador; polegar
	var e := _js.eixos as Dictionary
	for d in range(1, 6):
		var k := polegar if d == 1 else (ind if d == 2 else f); var v: Array = e["dedo%d%s" % [d, s]]; var ax := Vector3(v[0], v[1], v[2])
		for j in range(1, 4):
			var n := "dedo%d%d%s" % [d, j, s]; var g: float = k * ([0.95, 1.35, 0.95][j - 1] if d > 1 else [0.35, 0.55, 0.70][j - 1]); sk.set_bone_pose_rotation(B[n], Quaternion(ax, g))

func _aplicar() -> void:
	for n in ordem:
		if n.begins_with("dedo"): continue
		var p: String = pai[n]
		if p == "": sk.set_bone_pose_position(B[n], P[n]); sk.set_bone_pose_rotation(B[n], Q[n])
		else: sk.set_bone_pose_rotation(B[n], (Q[p].inverse() * Q[n]).normalized())

## Braços na tela: o corpo fica preso à câmera e as mãos seguem a arma.
func pose_bracos(dt: float) -> void:
	_t += dt; Q.quadril = Quaternion(Vector3.UP, -giro_corpo); P.quadril = R.quadril
	for n: String in ["col1", "col2", "peito", "pescoco", "cabeca", "coxaL", "canelaL", "peL", "dpeL", "coxaR", "canelaR", "peR", "dpeR"]: _rot(n, Q.quadril)
	_maos(); _aplicar()

func _maos() -> void:
	var w := arma.transform if arma else Transform3D(Basis.IDENTITY, Vector3(0.12, 1.2, -0.4)); _braco("R", w * alvo_r, Vector3(0.55, -1.0, 0.35) if not so_bracos else Vector3(0.0, -1.0, -0.15)); _dedos("R", dedos_r, ind_r if ind_r >= 0.0 else lerpf(dedos_r * 0.35, dedos_r * 0.62, gatilho), 0.8 if ind_r < 0.0 else 0.55)
	if tem_mao_l: _braco("L", w * alvo_l, Vector3(-0.50, -1.0, 0.25)); _dedos("L", dedos_l, dedos_l, 0.55)
	else: _braco("L", Transform3D(Basis.from_euler(Vector3(-1.2, 0.2, 0.2)), P.quadril + Q.peito * Vector3(-0.30, -0.10, -0.06)), Vector3(-0.4, -0.2, 1.0)); _dedos("L", 0.35, 0.3, 0.3)

func pose(dt: float) -> void:
	_t += dt; var v2 := Vector2(vel.x, vel.z); var s := v2.length(); var dir := v2 / s if s > 0.05 else Vector2(0, -1); var ag := clampf(post, 0.0, 1.0); var dt_ := clampf(post - 1.0, 0.0, 1.0)
	var fr := 0.52 + 0.30 * pow(maxf(s, 0.0), 0.75); fase = fposmod(fase + dt * (fr if s > 0.08 else 0.0), 1.0); var cor := smoothstep(2.6, 4.6, s); var amp := smoothstep(0.05, 0.6, s); var resp := sin(_t * 1.7) * 0.004
	if assento != "": _pose_assento(); _aplicar(); return
	if nado > 0.5: _pose_nado(); _aplicar(); return
	# quadril
	var alt := lerpf(lerpf(R.quadril.y - 0.018, 0.60, ag), 0.20, dt_); var bal := sin(fase * TAU * 2.0) * (0.018 + 0.030 * cor) * amp * (1.0 - dt_); P.quadril = Vector3(sin(fase * TAU) * 0.018 * amp, alt + bal - 0.02 * cor * amp, R.quadril.z + 0.03 * ag + 0.42 * dt_)
	var fre := -dir.y; var tomba := (0.05 + 0.05 * s / 5.0 * amp + 0.16 * cor) * fre; var giro := sin(fase * TAU) * 0.10 * amp * (1.0 - dt_ * 0.5)
	var deita := Quaternion(Vector3.RIGHT, -PI * 0.5 * 0.96 * dt_); Q.quadril = deita * Quaternion(Vector3.UP, giro) * Quaternion(Vector3.RIGHT, -tomba * 0.5 - 0.30 * ag * (1.0 - dt_)) * Quaternion(Vector3.FORWARD, sin(fase * TAU) * 0.035 * amp)
	# coluna: inclinação da postura e da mira
	var pit := inclina * lerpf(1.0, 0.55, dt_); var cv := (tomba * 0.35 + (0.12 + 0.18 * ag) * (1.0 - mira * 0.4)) * (1.0 - dt_) - pit * lerpf(0.25, 0.9, mira) * (1.0 - dt_); var lev := dt_ * 0.42 + dt_ * pit * 0.6
	var olhar := Quaternion(Vector3.UP, -0.42 * mira * (1.0 - dt_))
	for i in 3: var n: String = ["col1", "col2", "peito"][i]; _rot(n, Q[pai[n]] * Quaternion(Vector3.UP, -giro * 0.75) * Quaternion(Vector3.RIGHT, -cv / 3.0 + lev / 3.0) * Quaternion.IDENTITY.slerp(olhar, 1.0 / 3.0))
	P.peito.y += resp
	var cab := Quaternion(Vector3.RIGHT, pit * 0.92 - 0.06 * mira) * Quaternion(Vector3.FORWARD, 0.16 * mira); _rot("pescoco", Q.peito.slerp(cab, 0.55)); _rot("cabeca", cab)
	# pernas
	for i in 2:
		var sd: String = "LR"[i]; var lado := -1.0 if i == 0 else 1.0; var f := fposmod(fase + 0.5 * i, 1.0); var ap := lerpf(0.62, 0.36, cor); var pas := s / maxf(fr, 0.2) * ap * 0.92; var u: float; var sobe := 0.0; var pe := 0.0
		if f < ap: u = 0.5 - f / ap; pe = lerpf(0.22, -0.30, f / ap) * amp
		else: var k := (f - ap) / (1.0 - ap); u = -0.5 + (k * k * (3.0 - 2.0 * k)); sobe = sin(k * PI) * (0.07 + 0.20 * cor) * amp; pe = lerpf(-0.75, 0.25, k) * amp * (0.55 + 0.45 * cor)
		var bx: float = R["pe" + sd].x * lerpf(0.72, 0.9, ag) - (0.0 if ag < 0.01 else lado * 0.02 * ag); var pz: float = R["pe" + sd].z + (0.10 * ag * (-1.0 if i == 0 else 1.6)) * (1.0 - amp * 0.7) + (0.10 if i == 1 else -0.06) * mira * (1.0 - amp); var alvo := Vector3(bx, R["pe" + sd].y + sobe + maxf(-pe, 0.0) * 0.07, pz) + Vector3(dir.x, 0, dir.y) * u * pas
		if chao.is_valid() and dt_ < 0.5: alvo.y += clampf(chao.call(alvo.x, alvo.z), -0.25, 0.35)
		if dt_ > 0.0:
			var raste := sin(fase * TAU + PI * i) * 0.16 * amp; alvo = alvo.lerp(Vector3(lado * (0.19 + maxf(raste, 0.0) * 0.6), 0.09, P.quadril.z + 0.80 - maxf(raste, 0.0) * 1.3), dt_); pe = lerpf(pe, -1.25, dt_)
		P["coxa" + sd] = P.quadril + Q.quadril * (R["coxa" + sd] - R.quadril); _membro("coxa" + sd, "canela" + sd, "pe" + sd, alvo, Vector3(lado * (0.18 + 0.25 * ag + 1.2 * dt_), 0.0, -1.0 + 0.9 * dt_) + Vector3(0, -0.6, 0) * dt_)
		Q["pe" + sd] = Quaternion(Vector3.UP, -lado * 0.14) * Quaternion(Vector3.RIGHT, pe); P["dpe" + sd] = P["pe" + sd] + Q["pe" + sd] * (R["dpe" + sd] - R["pe" + sd]); Q["dpe" + sd] = Quaternion(Vector3.UP, -lado * 0.14) * Quaternion(Vector3.RIGHT, maxf(pe, -0.1) if dt_ < 0.5 else pe)
	# arma: atravessada no peito, ou no ombro quando mira
	if arma:
		var qp: Quaternion = Q.peito; var osc := Vector3(sin(fase * TAU) * 0.018, absf(sin(fase * TAU)) * 0.018, 0) * amp; var pist := arma_nome == "cobra"; var arc := arma_nome == "carcara"
		var car := Transform3D(Basis(qp) * Basis.from_euler(Vector3(-0.42, 0.95, 0.35) if not pist else Vector3(-0.85, 0.25, 0.0)), P.peito + qp * (Vector3(0.10, -0.16, -0.30) if not pist else Vector3(0.10, -0.20, -0.36)) + osc)
		if arc: car = Transform3D(Basis(qp) * Basis.from_euler(Vector3(-0.5, 0.5, 0.75)), P.peito + qp * Vector3(-0.16, -0.26, -0.34) + osc)
		if dt_ > 0.0: car = car.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.02, 0.15, 0.0)), P.peito + Vector3(0.10, 0.06, -0.52)), dt_)
		var i_ := ArmaLib.info(arma_nome); var olho: Vector3 = P.cabeca + Q.cabeca * (Vector3(0.026, _js.olhos[1], _js.olhos[2]) - R.cabeca); var bm := Basis(Vector3.RIGHT, pit if dt_ > 0.5 else inclina); var tem_l := arma.has_node("luneta"); var my: float = (float(i_.luneta[1]) + 0.031) if tem_l else float(i_.mira[1]); var tr := 0.27 if not pist else 0.62
		if arc: tr = 0.66; my = 0.045
		var bin := arma_nome == "binoculo"; if bin: car = Transform3D(Basis(qp) * Basis.from_euler(Vector3(-0.30, 0.0, 0.0)), P.peito + qp * Vector3(0.0, -0.10, -0.30) + osc); tr = 0.118; my = 0.0
		var ms := Transform3D(bm, olho + bm * Vector3(-0.026 if bin else 0.0, -my, -tr)); arma.transform = car.interpolate_with(ms, smoothstep(0.0, 1.0, mira)); _maos()
	else:
		for i in 2:
			var sd: String = "LR"[i]; var lado := -1.0 if i == 0 else 1.0; var b := sin(fase * TAU + PI * (1 - i)) * amp * (0.30 + 0.45 * cor); var o: Vector3 = P.peito + Q.peito * Vector3(lado * (0.27 + 0.03 * cor), -0.36 + 0.16 * cor, -0.04 - b * 0.62 - 0.10 * cor); if dt_ > 0.0: o = o.lerp(Vector3(lado * 0.24, 0.05, P.peito.z - 0.42 - sin(fase * TAU + PI * i) * 0.16 * amp), dt_)
			var bs := Basis.from_euler(Vector3(-1.25 + b * 0.7 + 0.9 * cor + 1.25 * dt_, lado * 0.15, -lado * (PI * 0.5) * (1.0 - dt_))); _braco(sd, Transform3D(bs, o), Vector3(lado * 0.35, -0.1, 1.0)); _dedos(sd, 0.40 + 0.35 * cor, 0.35 + 0.35 * cor, 0.4)
	_aplicar()

func _sentar(h: Vector3, recosta: float, pes: Array, maos: Array, joelho := 0.12) -> void:
	P.quadril = h; Q.quadril = Quaternion(Vector3.RIGHT, recosta)
	for n: String in ["col1", "col2", "peito"]: _rot(n, Q[pai[n]] * Quaternion(Vector3.RIGHT, -recosta * 0.30))
	var cab := Quaternion(Vector3.UP, -volante * 0.35) * Quaternion(Vector3.RIGHT, inclina * 0.7); _rot("pescoco", Q.peito.slerp(cab, 0.5)); _rot("cabeca", cab)
	for i in 2:
		var sd: String = "LR"[i]; var lado := -1.0 if i == 0 else 1.0; P["coxa" + sd] = P.quadril + Q.quadril * (R["coxa" + sd] - R.quadril); _membro("coxa" + sd, "canela" + sd, "pe" + sd, pes[i], Vector3(lado * joelho * 3.0, 1.0, -0.6)); Q["pe" + sd] = Quaternion(Vector3.UP, -lado * 0.10) * Quaternion(Vector3.RIGHT, -0.05); P["dpe" + sd] = P["pe" + sd] + Q["pe" + sd] * (R["dpe" + sd] - R["pe" + sd]); Q["dpe" + sd] = Q["pe" + sd]
		_braco(sd, maos[i], Vector3(lado * 0.9, -0.8, 0.5)); _dedos(sd, 0.95 if assento in ["quad", "jipe"] else 0.45, 0.85 if assento in ["quad", "jipe"] else 0.4, 0.8)

## Mão fechada em um tubo de raio `ra`: `c` é o centro dele, `fr` o lado para onde vão os dedos, `cima` o lado das costas da mão e `cai` o quanto a mão roda em volta do tubo.
static func _pega(c: Vector3, eixo: Vector3, fr: Vector3, cima: Vector3, ra: float, cai: float) -> Transform3D:
	var t := eixo.normalized(); var f := (fr - t * fr.dot(t)).normalized(); var y := t.cross(f); if y.dot(cima) < 0.0: y = -y
	var f2 := f * cos(cai) - y * sin(cai); var y2 := y * cos(cai) + f * sin(cai); return Transform3D(Basis(y2.cross(-f2), y2, -f2), c + y2 * (ra + 0.012))

func _pose_assento() -> void:
	## posições relativas ao ponto de assento (origem do corpo = assento)
	match assento:
		"quad":
			var d := PropLib.info("quadriciclo"); var a := ArmaLib.vec(d.assentos[0]); var o := ArmaLib.vec(d.guidao); var g := Transform3D(PropLib.giro_direcao("quadriciclo", volante), o - a); var p := ArmaLib.vec(d.manopla) - o; var m: Array = []
			for i in 2: var lado := -1.0 if i == 0 else 1.0; m.append(g * _pega(Vector3(p.x * lado, p.y, p.z), Vector3(lado * 0.855, 0.086, 0.513), Vector3.FORWARD, Vector3.UP, 0.0175, 0.42))
			_sentar(Vector3(0, 0.10, 0.10), -0.22, [Vector3(-0.29, -0.40, -0.26), Vector3(0.29, -0.40, -0.26)], m, 0.34)
		"quad_g": _sentar(Vector3(0, 0.12, 0.08), -0.08, [Vector3(-0.31, -0.40, -0.10), Vector3(0.31, -0.40, -0.10)], [Transform3D(Basis.from_euler(Vector3(-0.5, 0.0, 0.0)), Vector3(-0.26, 0.02, 0.20)), Transform3D(Basis.from_euler(Vector3(-0.5, 0.0, 0.0)), Vector3(0.26, 0.02, 0.20))], 0.36)
		"jipe":
			# o volante corre por entre as mãos quando a curva é fechada
			var d := PropLib.info("jipe"); var c := ArmaLib.vec(d.volante) - ArmaLib.vec(d.assentos[0]); var g := Transform3D(PropLib.giro_direcao("jipe", clampf(volante, -0.5, 0.5)), c); var e := Vector3(0, sin(0.42), cos(0.42)); var cima := Vector3(0, cos(0.42), -sin(0.42)); var m: Array = []
			for i in 2: var lado := -1.0 if i == 0 else 1.0; var ra := Vector3.RIGHT * lado * cos(0.30) + cima * sin(0.30); m.append(g * _pega(ra * 0.185, e.cross(ra), -e, ra, 0.0135, 0.25))
			_sentar(Vector3(0, 0.08, 0.08), 0.20, [Vector3(-0.13, -0.18, -0.68), Vector3(0.15, -0.17, -0.70)], m, 0.10)
		_: _sentar(Vector3(0, 0.08, 0.08), 0.18, [Vector3(-0.13, -0.205, -0.58), Vector3(0.13, -0.205, -0.58)], [Transform3D(Basis.from_euler(Vector3(-0.35, -0.25, 0.0)), Vector3(-0.13, 0.13, -0.30)), Transform3D(Basis.from_euler(Vector3(-0.35, 0.25, 0.0)), Vector3(0.13, 0.13, -0.30))], 0.10)

func _pose_nado() -> void:
	var k := _t * 0.55; P.quadril = Vector3(0, -0.25 + sin(k * TAU) * 0.03, 0.35); Q.quadril = Quaternion(Vector3.RIGHT, -1.05)
	for n: String in ["col1", "col2", "peito"]: _rot(n, Q[pai[n]] * Quaternion(Vector3.RIGHT, 0.10))
	_rot("pescoco", Q.peito * Quaternion(Vector3.RIGHT, 0.4)); _rot("cabeca", Quaternion(Vector3.RIGHT, inclina * 0.5 + 0.1))
	for i in 2:
		var sd: String = "LR"[i]; var lado := -1.0 if i == 0 else 1.0; var c := fposmod(k, 1.0); var ab := sin(c * PI); P["coxa" + sd] = P.quadril + Q.quadril * (R["coxa" + sd] - R.quadril); _membro("coxa" + sd, "canela" + sd, "pe" + sd, P.quadril + Vector3(lado * (0.14 + 0.26 * ab), -0.42 + 0.12 * ab, 0.62 - 0.30 * ab), Vector3(lado, -0.6, -0.6)); Q["pe" + sd] = Quaternion(Vector3.RIGHT, -1.2); P["dpe" + sd] = P["pe" + sd] + Q["pe" + sd] * (R["dpe" + sd] - R["pe" + sd]); Q["dpe" + sd] = Q["pe" + sd]
		_braco(sd, Transform3D(Basis.from_euler(Vector3(0.1, -lado * 0.5 * ab, lado * 0.4)), P.peito + Vector3(lado * (0.16 + 0.34 * ab), 0.02, -0.52 + 0.34 * ab)), Vector3(lado, -0.5, 0.4)); _dedos(sd, 0.15, 0.12, 0.2)
