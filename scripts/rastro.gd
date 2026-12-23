class_name Rastro
extends Node3D
## Marcas que os animais deixam: pegadas, sangue, camas, fezes e pasto. Cada computador guarda as suas.

enum {PEGADA, SANGUE, CAMA, FEZES, PASTO, BEBEU, BOTA, PNEU}
const CEL := 24.0
const MAX := 7000
const VALE := 9.0              # horas de jogo até sumir

class Marca extends RefCounted:
	var p: Vector3
	var yaw := 0.0
	var tipo := 0
	var celula := 0
	var sp := ""
	var bicho := -1
	var ger := 0
	var t := 0.0               # hora absoluta do jogo
	var est := 0
	var orgao := ""
	var visto := false
	var seq := 0
	var zona := ""             # come, bebe, descansa
	var tam := 0.5
	var g := Vector2i.ZERO
	var nova := true

var land: Land
var ceu: Ceu
var fauna: Fauna
var agora := 0.0               # horas de jogo desde o começo
var alcance := 42.0
var seguindo := -1             # animal seguido
var grade := {}
var fila: Array[Marca] = []
var _mm: MultiMesh
var _ml: MultiMesh
var _mi: MultiMeshInstance3D
var _k := 0
var _t := 0.0
var _seq := 0
var _r := RandomNumberGenerator.new()

func setup(l: Land, c: Ceu, f: Fauna) -> void:
	land = l; ceu = c; fauna = f; agora = 100.0 + c.hora; fila.clear(); grade.clear(); seguindo = -1
	if not _mm:
		var q := PlaneMesh.new(); q.size = Vector2.ONE
		for i in 2:
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/rastro.gdshader" if i == 0 else "res://shaders/rastro_luz.gdshader"); m.set_shader_parameter("cor", load("res://assets/tex/rastros.png"))
			if i == 0: m.set_shader_parameter("nor", load("res://assets/tex/rastros_n.png"))
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = 512; mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; mi.custom_aabb = AABB(Vector3(-2100, -300, -2100), Vector3(4200, 1200, 4200)); add_child(mi)
			if i == 0: _mm = mm; _mi = mi
			else: _ml = mm; mi.sorting_offset = 4.0
	_semear()

func _celula(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CEL), floori(p.z / CEL))

func por(tipo: int, p: Vector3, yaw: float, sp: String, b: Bicho, h := -1.0, orgao := "", zona := "") -> Marca:
	if land.depth(p.x, p.z) > 0.05: return null
	var m := Marca.new(); m.tipo = tipo; m.yaw = yaw; m.sp = sp; m.t = agora if h < 0.0 else h; m.orgao = orgao; m.zona = zona; _seq += 1; m.seq = _seq; m.p = Vector3(p.x, land.height(p.x, p.z), p.z)
	var tam := 0.09
	if b: m.bicho = b.id; m.ger = b.ger; m.est = b.est; tam = float(b.e.tam) * (0.75 + 0.25 * b.alt / float(b.e.h))
	match tipo:
		PEGADA: m.celula = {"casco": 0, "pata": 1, "pata_unha": 2}[Species.D[sp].pega] if sp != "jacare" else 3; m.tam = clampf(tam * 5.6, 0.30, 1.05) if sp != "jacare" else 1.35
		SANGUE: m.celula = {"pulmao": 6, "coracao": 5, "figado": 7, "estomago": 7}.get(orgao, 4); m.tam = 0.55 if m.celula == 4 else 0.85
		CAMA: m.celula = 8; m.tam = 0.8 + (b.alt if b else 1.0) * 0.9
		FEZES: m.celula = 9; m.tam = 0.35 + tam * 1.6
		PASTO: m.celula = 10; m.tam = 0.7 + tam * 3.0
		BEBEU: m.celula = {"casco": 0, "pata": 1, "pata_unha": 2}[Species.D[sp].pega]; m.tam = clampf(tam * 5.6, 0.30, 1.05)
		BOTA: m.celula = 11; m.tam = 0.95
		PNEU: m.celula = 12; m.tam = 1.0
	m.g = _celula(m.p)
	if not grade.has(m.g): grade[m.g] = []
	(grade[m.g] as Array).append(m); fila.append(m)
	if fila.size() > MAX: for i in 200: _tirar(fila[i])
	if fila.size() > MAX: fila = fila.slice(200)
	return m

func _tirar(m: Marca) -> void:
	if grade.has(m.g): (grade[m.g] as Array).erase(m); if (grade[m.g] as Array).is_empty(): grade.erase(m.g)

## Rastros que já existiam quando o jogador chegou: caminho entre as zonas de cada bando.
func _semear() -> void:
	_r.seed = hash([land.bioma, fauna.semente, "rastro"])
	for b: Dictionary in fauna.bandos:
		var h := ceu.hora; var at := Species.atividade(b.sp, h); var volta := 0.0
		while volta < 12.0 and Species.atividade(b.sp, fposmod(h - volta, 24.0)) == at: volta += 0.25
		var ant := Species.atividade(b.sp, fposmod(h - volta, 24.0)); var de: Vector2 = b[ant]; var ate: Vector2 = b[at]; var v := ate - de; var l := v.length(); var nb := mini((b.m as Array).size(), 3)
		for i in nb:
			var a: Bicho = b.m[i]; var lado := Vector2(-v.y, v.x) / maxf(l, 1.0) * (i - 1) * 4.5; var s := 0.0; var fase := _r.randf() * TAU
			while s < l and l > 12.0:
				var w := sin(s * 0.021 + fase) * 9.0 + sin(s * 0.06 + fase * 2.0) * 2.5; var q := de + v / l * s + lado + Vector2(-v.y, v.x) / l * w; var dir := v / l + Vector2(-v.y, v.x) / l * (cos(s * 0.021 + fase) * 0.19)
				por(PEGADA, Vector3(q.x, 0, q.y), atan2(dir.x, dir.y), b.sp, a, agora - volta + s / maxf(l, 1.0) * minf(volta, 0.8), "", "")
				if _r.randf() < 0.03: por(FEZES, Vector3(q.x + 0.5, 0, q.y), _r.randf() * TAU, b.sp, a, agora - volta)
				s += 5.0 + a.alt * 2.5
		for z: String in ["descansa", "come", "bebe"]:
			var c: Vector2 = b[z]; var a: Bicho = b.m[0]
			for k in 4:
				var u := _r.randf() * TAU; var p := Vector3(c.x + cos(u) * _r.randf_range(1.0, 9.0), 0, c.y + sin(u) * _r.randf_range(1.0, 9.0)); var m := por({"descansa": CAMA, "come": PASTO, "bebe": BEBEU}[z], p, u, b.sp, a, agora - _r.randf_range(0.2, 3.0), "", z)
				if m: m.est = Bicho.CALMO

func _process(dt: float) -> void:
	if not fauna: return
	agora += dt / 120.0; _k = (_k + 1) % 6; var n := fauna.todos.size()
	for i in range(_k, n, 6): _pisar(fauna.todos[i])
	_t -= dt
	if _t <= 0.0:
		_t = 0.25; var cam := get_viewport().get_camera_3d()
		if cam: _desenhar(cam.global_position)
		for i in mini(12, fila.size()):
			var m := fila[0]
			if agora - m.t < VALE and m.zona == "" or fila.size() < 50: break
			fila.pop_front()
			if m.zona != "": m.t = maxf(m.t, agora - 5.0); fila.append(m)    # zonas ficam para sempre
			else: _tirar(m)

func _pisar(a: Bicho) -> void:
	if a.sumido or a.no == null and a.lugar > 1: return
	var p := a.pos
	if a.est != Bicho.MORTO:
		var passo := (3.4 + a.alt * 1.8 if a.vel < a.vel_de("trot") * 1.3 else 6.0 + a.alt * 2.0) if a.no else 13.0; var d := Vector2(p.x - a.ultimo_rastro.x, p.z - a.ultimo_rastro.z).length()
		if d > passo:
			if d < 60.0: por(PEGADA, p, a.yaw, a.f.sp, a); if _r.randf() < 0.012: por(FEZES, p, _r.randf() * TAU, a.f.sp, a)
			a.ultimo_rastro = p
		if a.clip == "lie" and a.t_acao > 0.0 and a.no and a.ultimo_sangue.y != -7777.0: por(CAMA, p, a.yaw, a.f.sp, a, -1.0, "", "descansa"); a.ultimo_sangue.y = -7777.0
		elif a.clip != "lie" and a.ultimo_sangue.y == -7777.0: a.ultimo_sangue = Vector3(INF, 0, 0)
	if a.ferido() and a.hemo > 0.0004:
		var de := clampf(7.5 - a.hemo * 90.0, 2.2, 7.5); var d := Vector2(p.x - a.ultimo_sangue.x, p.z - a.ultimo_sangue.z).length()
		if not is_finite(d) or d > de: a.ultimo_sangue = p; por(SANGUE, p + Vector3(_r.randf_range(-0.3, 0.3), 0, _r.randf_range(-0.3, 0.3)), _r.randf() * TAU, a.f.sp, a, -1.0, melhor_orgao(a))

static func melhor_orgao(a: Bicho) -> String:
	var m := ""; var ordem := ["", "coluna", "pescoco", "estomago", "figado", "pulmao", "coracao"]
	for q: Dictionary in a.feridas: for o: String in q.o: if ordem.find(o) > ordem.find(m): m = o
	return m

func frescor(m: Marca) -> float: return clampf(1.0 - (agora - m.t) / VALE, 0.0, 1.0)

func _desenhar(cam: Vector3) -> void:
	var c := _celula(cam); var n := int(ceil(alcance / CEL)); var k := 0; var kl := 0
	for z in range(-n, n + 1):
		for x in range(-n, n + 1):
			var g: Array = grade.get(c + Vector2i(x, z), [])
			for m: Marca in g:
				var d := m.p.distance_to(cam)
				if d > alcance or k >= 512: continue
				var f := frescor(m); if m.tipo == BOTA or m.tipo == PNEU: f *= 0.6
				var seg := m.bicho >= 0 and m.bicho == seguindo; var nn := land.normal(m.p.x, m.p.z, 0.6); var b := Basis(Quaternion(Vector3.UP, nn)) * Basis(Vector3.UP, m.yaw + PI); var t := Transform3D(b.scaled_local(Vector3.ONE * m.tam), m.p + nn * 0.02); var cd := Color(m.celula, 0.25 + 0.75 * f, 1.0 if seg else 0.0, 0.0)
				_mm.set_instance_transform(k, t); _mm.set_instance_custom_data(k, cd); k += 1
				if m.tipo <= BEBEU and kl < 512 and (seg or not m.visto and d < 16.0):
					_ml.set_instance_transform(kl, t); _ml.set_instance_custom_data(kl, Color(m.celula, 0.5 if seg else 0.0, 1.0 if seg and not m.visto else (0.45 if seg else 0.35), 1.0 if m.tipo == SANGUE else 0.0)); kl += 1
	_mm.visible_instance_count = k; _ml.visible_instance_count = kl

## Marca mais perto da mira, ao alcance da mão.
func mirada(pe: Vector3, olho: Vector3, dir: Vector3) -> Marca:
	var c := _celula(pe); var best: Marca = null; var bs := 0.62
	for z in range(-1, 2):
		for x in range(-1, 2):
			for m: Marca in grade.get(c + Vector2i(x, z), []):
				if m.tipo > BEBEU: continue
				var d := m.p.distance_to(pe)
				if d > 3.4: continue
				var v := (m.p - olho).normalized(); var s := acos(clampf(v.dot(dir), -1.0, 1.0)) + (0.12 if m.visto else 0.0)
				if s < bs: bs = s; best = m
	return best

static func idade(h: float) -> String:
	if h < 0.17: return "Agora mesmo"
	if h < 0.6: return "Muito recente"
	if h < 1.8: return "Recente"
	if h < 4.5: return "Antiga"
	return "Muito antiga"

static func rumo(yaw: float) -> String:
	return ["sul", "sudeste", "leste", "nordeste", "norte", "noroeste", "oeste", "sudoeste"][posmod(roundi(yaw / (PI / 4.0)), 8)]

## Lê a marca: devolve os textos do painel e avisa se descobriu uma zona.
func examinar(m: Marca, nivel: int) -> Dictionary:
	var e: Dictionary = Species.D[m.sp]; var a: Bicho = fauna.todos[m.bicho] if m.bicho >= 0 and m.bicho < fauna.todos.size() else null; var o := {"sp": m.sp, "nome": e.nome, "tipo": ["Pegadas", "Sangue", "Cama", "Fezes", "Lugar de pasto", "Bebedouro"][m.tipo], "idade": idade(agora - m.t), "nova": not m.visto, "yaw": m.yaw, "zona": "", "linhas": []}
	m.visto = true; seguindo = m.bicho
	if a and a.ger == m.ger:
		var p := float(a.f.peso); var er: float = [0.35, 0.22, 0.12, 0.05][clampi(nivel, 0, 3)]; var ce := p * (1.0 + sin(m.bicho * 7.0) * er * 0.5); o.linhas.append("Peso: %s a %s kg" % [_kg(ce * (1.0 - er)), _kg(ce * (1.0 + er))])
		if nivel >= 1 or m.tipo in [CAMA, FEZES]: o.linhas.append("Sexo: " + ("macho" if a.f.macho else "fêmea"))
		if nivel >= 3 and float(a.f.score) > 0.0: o.linhas.append("Troféu provável: " + Species.MEDAL[Species.medalha(a.f)].to_lower())
	if m.tipo == PEGADA: o.linhas.append("Ia para " + rumo(m.yaw)); o.linhas.append({Bicho.FUGA: "Correndo, assustado", Bicho.SAINDO: "Desconfiado, se afastando", Bicho.CHAMADO: "Atrás de um chamado", Bicho.ATAQUE: "Atacando", Bicho.ESPREITA: "Rondando"}.get(m.est, "Andando tranquilo"))
	if m.tipo == SANGUE: o.linhas.append({"pulmao": "Rosado e com bolhas: pulmão. Não vai longe.", "coracao": "Vermelho vivo e farto: coração ou artéria. Está perto.", "figado": "Escuro e grosso: fígado. Espere um pouco e siga.", "estomago": "Ralo, com restos de capim: barriga. Vai longe.", "pescoco": "Vermelho vivo: pescoço."}.get(m.orgao, "Pouco sangue: pegou só músculo."))
	if m.zona != "": o.zona = m.zona
	return o

static func _kg(v: float) -> String: return "%d" % roundi(v) if v >= 10.0 else ("%.1f" % v).replace(".", ",")
