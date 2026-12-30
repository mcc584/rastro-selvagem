class_name Bicho
extends RefCounted
## Um animal: ficha, estado, ferimentos e o modelo na tela.

enum {CALMO, ATENTO, SAINDO, FUGA, ATAQUE, MORTO, CHAMADO, ESPREITA}
const CLIPS := ["idle", "walk", "trot", "run", "alert", "graze", "lie", "call", "attack", "stalk", "swim", "dieL", "dieR"]
const TOM := {"": Color(1, 1, 1, 1), "albino": Color(1, 1, 1, 0.0), "melanico": Color(0.20, 0.18, 0.18, 1), "malhado": Color(1, 1, 1, 0.5), "ruivo": Color(1.45, 0.82, 0.52, 1)}
var id := 0
var ger := 0
var bando := 0
var lugar := 0                    # posição dentro do bando
var f := {}                       # ficha do indivíduo (Species.cria)
var e := {}                       # dados da espécie
var modelo := ""
var alt := 1.0
var meta := {}
var pos := Vector3.ZERO
var yaw := 0.0
var vel := 0.0
var quer_vel := 0.0
var rumo := 0.0
var est := CALMO
var t_est := 0.0
var clip := "idle"
var ancora := Vector3.ZERO
var alerta := 0.0
var ameaca := Vector3.ZERO
var presa := 0                    # jogador perseguido
var t_pensa := 0.0
var t_acao := 0.0
var t_golpe := 0.0
var golpes := 0
var sangue := 1.0
var hemo := 0.0
var feridas: Array = []           # uma por tiro: {o: órgãos, mun, dist, quem, tiro: número do disparo, só no anfitrião}
var t_ferido := -1.0
var dono := 0                     # quem acertou o tiro que matou
var danos := {}                   # jogador -> dano somado
var t_morte := 0.0
var sumido := false               # colhido ou esperando renascer
var renasce := 0.0
var destino := Vector3.ZERO
var tem_destino := false
var cansado_cham := 0.0
var tras := 0.0                   # corpo visto de cima, em metros à frente de pos: anca, peito e meia largura
var nariz := 0.0
var larg := 0.0
var ponta0 := 0.0                 # as pontas do corpo inteiro, rabo e focinho, e o alcance dele virado para qualquer lado: para não entrar em ninguém na roda
var ponta1 := 0.0
var meio := 0.0
var corre := 1.0                  # velocidade de corrida do modelo (m/s)
var giro := 1.3                   # rad/s: bicho pequeno vira mais depressa
var passo := 1.0                  # o mais depressa que ele anda sem ser para a frente, de lado ou de ré (m/s)
var vies := 0.0                   # quanto o passo abre para o lado do corpo (rad)
var quer_vies := 0.0
var vaga := INF                   # direção do lugar dele na roda em volta do jogador, enquanto ataca
var ultimo_rastro := Vector3(INF, 0, 0)
var ultimo_sangue := Vector3(INF, 0, 0)
# na tela
var no: Node3D
var ap: AnimationPlayer
var sk: Skeleton3D
var _tocando := ""
var _inc := 0.0
var _lado := 0.0
var _y := 0.0
var _quad := 0
var net_pos := Vector3.ZERO
var net_t := 0.0
var _mi := {}                     # ossos no quadro atual (inversas), para o tiro
var _mq := -1

func ficha(nova: Dictionary) -> void:
	f = nova; e = Species.D[f.sp]; modelo = Species.model(f.sp, f.macho); alt = Species.altura(f); meta = AnimalLib.data(modelo).meta; if not meta.has("caixas"): meta.caixas = _caixas(meta.bones)
	sangue = float(e.vida); hemo = 0.0; feridas.clear(); danos.clear(); t_ferido = -1.0; dono = 0; est = CALMO; alerta = 0.0; sumido = false; clip = "idle"
	var bb: Array = meta.bbox; larg = (float(bb[1][0]) - float(bb[0][0])) * 0.5 * alt; tras = float(bb[0][2]) * alt + larg; nariz = float(bb[1][2]) * alt - larg; passo = clampf(vel_de("walk") * 1.3, 1.6, 2.0)
	ponta0 = tras - larg * 0.2; ponta1 = nariz + larg * 0.2; meio = maxf(ponta1, -ponta0) + larg; corre = maxf(vel_de("run"), 0.1); giro = lerpf(2.2, 1.3, clampf(alt - 0.5, 0.0, 1.0))

func frente() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func vel_de(c: String) -> float: return float(meta.speeds.get(c, 0.0)) * alt
func morto() -> bool: return est == MORTO
func ferido() -> bool: return t_ferido >= 0.0
func olho() -> Vector3: return Vector3(pos.x, chao_y() + float(meta.eye[1]) * alt, pos.z) + frente() * float(meta.eye[2]) * alt
func chao_y() -> float: return _y if no else pos.y
func centro() -> Vector3: return Vector3(pos.x, chao_y() + alt * (0.72 if f.sp != "jacare" else 0.45), pos.z)

func aparece(pai: Node3D) -> void:
	no = AnimalLib.make(modelo); no.scale = Vector3.ONE * alt; ap = no.find_children("*", "AnimationPlayer", true, false)[0]; sk = no.find_children("*", "Skeleton3D", true, false)[0]; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if float(f.score) > 0.0 and (f.macho or f.sp in ["bufalo", "agua", "jacare"]) or f.sp in ["javali", "facochero"] and f.macho: AnimalLib.add_horns(no, modelo, Species.nivel_chifre(f), 1.12 if f.lenda else 1.0)
	var h := int(f.seed); var v := 0.90 + (h % 97) / 97.0 * 0.20; var q := ((h / 97) % 53) / 53.0; var c: Color = TOM[f.raro] * Color(v * lerpf(0.97, 1.05, q), v, v * lerpf(1.04, 0.95, q), 1.0)
	for m: Node in no.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).set_instance_shader_parameter("tom", c)
	pai.add_child(no); _tocando = ""; _y = pos.y; toca(clip, 0.0); ap.advance(randf() * 3.0)
	if est == MORTO: ap.advance(9.0)

func some() -> void:
	if no: no.queue_free()
	no = null; ap = null; sk = null; _tocando = ""

func toca(c: String, mistura := 0.28) -> void:
	if not meta.lens.has(c): c = "idle" if c != "stalk" else "walk"
	clip = c
	if ap and _tocando != c: ap.play(c, mistura); _tocando = c

## Escolhe o passo certo para a velocidade atual.
func passada() -> String:
	if vel < 0.10 * alt: return ""
	if vel < vel_de("walk") * 1.55: return "walk"
	if vel < vel_de("trot") * 1.60: return "trot"
	return "run"

func desenha(dt: float, land: Land, d2: float) -> void:
	if not no: return
	_quad += 1; var salto := 1 if d2 < 14400.0 else (2 if d2 < 62500.0 else 4)
	if _quad % salto != 0: return
	dt *= salto; var gy := land.height(pos.x, pos.z); var w := land.water(pos.x, pos.z); var fundo := w - gy; var nada := fundo > alt * 0.62 and w > -900.0
	if f.sp == "jacare": nada = fundo > 0.30
	var alvo_y := gy
	if nada: alvo_y = maxf(gy, w - alt * (0.62 if f.sp != "jacare" else 0.40))
	_y = lerpf(_y, alvo_y, 1.0 - exp(-dt * 12.0)) if absf(_y - alvo_y) < 3.0 else alvo_y
	var fr := frente(); var comp := alt * (0.75 if f.sp != "jacare" else 2.0); var a := land.height(pos.x + fr.x * comp, pos.z + fr.z * comp); var b := land.height(pos.x - fr.x * comp, pos.z - fr.z * comp); var ql := land.height(pos.x + fr.z * 0.3, pos.z - fr.x * 0.3) - land.height(pos.x - fr.z * 0.3, pos.z + fr.x * 0.3)
	var inc := 0.0 if nada else clampf(atan2(a - b, comp * 2.0), -0.6, 0.6); var lado := 0.0 if nada or est != MORTO and f.sp != "jacare" else clampf(atan2(ql, 0.6), -0.5, 0.5); var k := 1.0 - exp(-dt * 7.0); _inc = lerpf(_inc, inc, k); _lado = lerpf(_lado, lado, k)
	no.position = Vector3(pos.x, _y - absf(_inc) * alt * 0.05, pos.z); no.basis = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -_inc) * Basis(Vector3.BACK, _lado)).scaled(Vector3.ONE * alt)
	var c := clip
	if nada and est != MORTO and c in ["walk", "trot", "run", "idle"]: c = "swim" if meta.lens.has("swim") else ("trot" if c != "idle" else "walk")
	toca(c, 0.28); var s := 1.0
	if c in ["walk", "trot", "run", "stalk", "swim"]: s = clampf(vel / maxf(vel_de(c), 0.05), 0.25, 1.9)
	ap.advance(dt * s)

## Elipsoides de um osso no espaço do mundo cruzados por a→b. Devolve [t entrada, t saída] ou [].
static func _corta(o: Vector3, d: Vector3, el: Array, k: int) -> Vector2:
	var x := o.x - float(el[0]); var y := o.y - float(el[1]); var z := o.z - float(el[2]); var p: Vector3; var q: Vector3
	if k > 6: p = Vector3((x * el[6] + y * el[7] + z * el[8]) / el[3], (x * el[9] + y * el[10] + z * el[11]) / el[4], (x * el[12] + y * el[13] + z * el[14]) / el[5]); q = Vector3((d.x * el[6] + d.y * el[7] + d.z * el[8]) / el[3], (d.x * el[9] + d.y * el[10] + d.z * el[11]) / el[4], (d.x * el[12] + d.y * el[13] + d.z * el[14]) / el[5])
	else: p = Vector3(x / el[3], y / el[4], z / el[5]); q = Vector3(d.x / el[3], d.y / el[4], d.z / el[5])
	var A := q.dot(q); var B := p.dot(q); var C := p.dot(p) - 1.0; var dl := B * B - A * C
	if dl < 0.0: return Vector2(INF, -INF)
	dl = sqrt(dl); return Vector2((-B - dl) / A, (-B + dl) / A)

## A caixa de cada osso, no espaço dele, em volta de tudo o que _corta() pode dar como tocado ali: [caixa, folga, folga por unidade de distância até a ponta da reta].
## O tamanho sai da inversa da conta de _corta(), e não dos raios: no arquivo os eixos nem sempre são retos entre si, e no jacaré há elipsoide que vai a 1,8 vez o maior raio dele.
## A folga cobre o arredondamento de _corta(), que soma em 32 bits e, de longe, dá como tocado o que passa ao lado: até 0,00085 x distância x tamanho / espessura. Aqui vai 0,001.
static func _caixas(ossos: Dictionary) -> Dictionary:
	var r := {}
	for n: String in ossos:
		var cx := AABB(); var maior := 0.0; var k := 0.0; var longe := 0.0
		for el: Array in ossos[n]:
			var m := Basis(Vector3(el[6], el[7], el[8]) / el[3], Vector3(el[9], el[10], el[11]) / el[4], Vector3(el[12], el[13], el[14]) / el[5]); var i := m.inverse(); var c := Vector3(el[0], el[1], el[2]); var v := Vector3(i.x.length(), i.y.length(), i.z.length()); var h := v[v.max_axis_index()]
			cx = AABB(c - v, v * 2.0) if maior == 0.0 else cx.merge(AABB(c - v, v * 2.0)); maior = maxf(maior, h); k = maxf(k, h * sqrt(m.x.length_squared() + m.y.length_squared() + m.z.length_squared())); longe = maxf(longe, c.length())
		r[n] = [cx, 0.001 * (maior + k * longe), 0.001 * k]
	return r

## Tiro contra o corpo na pose atual. Devolve {t, sai, osso, p, orgaos: [[nome, entra, sai]]} em metros ao longo do segmento, ou {}.
func raio(a: Vector3, b: Vector3) -> Dictionary:
	if not sk: return {}
	var L := a.distance_to(b); var t0 := INF; var t1 := -INF; var osso := ""
	if L < 0.0001: return {}
	var u := b - a; var cx: Dictionary = meta.caixas; var qd := Engine.get_physics_frames() * 100000 + Engine.get_process_frames() % 100000
	if qd != _mq:
		_mq = qd; _mi.clear(); var gt := sk.global_transform
		for n: String in meta.bones:
			var i := sk.find_bone(n)
			if i >= 0: _mi[n] = (gt * sk.get_bone_global_pose(i)).affine_inverse()
	for n: String in _mi:
		var m: Transform3D = _mi[n]; var o := m * a; var d := m.basis * u; var q: Array = cx[n]
		if (q[0] as AABB).grow(q[1] + q[2] * o.length()).intersects_segment(o, o + d) == null: continue      # longe deste osso: os elipsoides dele nem entram na conta
		for el: Array in meta.bones[n]:
			var h := _corta(o, d, el, el.size())
			if h.x < h.y and h.y > 0.0 and h.x < 1.0:
				if h.x < t0: t0 = h.x; osso = n
				t1 = maxf(t1, h.y)
	if t0 == INF or t0 > 1.0: return {}
	var og := []
	for q: Dictionary in meta.organs:      # o órgão conta mesmo quando a reta não toca nenhum elipsoide do osso dele
		if not _mi.has(q.b): continue
		var m: Transform3D = _mi[q.b]; var h := _corta(m * a, m.basis * u, [q.c[0], q.c[1], q.c[2], q.r[0], q.r[1], q.r[2]], 6)
		if h.x < h.y and h.y > 0.0: og.append([str(q.n), h.x * L, h.y * L])
	return {"t": maxf(t0, 0.0) * L, "sai": t1 * L, "osso": osso, "p": a.lerp(b, maxf(t0, 0.0)), "orgaos": og}
