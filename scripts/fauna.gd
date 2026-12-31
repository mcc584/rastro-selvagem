class_name Fauna
extends Node3D
## Todos os animais do mapa. O anfitrião pensa por eles; os outros jogadores recebem posição e estado.

signal caiu(b: Bicho)                         # morreu
signal ouviu(b: Bicho)                        # um animal chamou perto do jogador local
signal ataque(jogador: int, dano: float, b: Bicho)
signal mudou(b: Bicho)                        # morte, ferimento ou renascimento (para a rede)
const VER := 640.0
const LONGE := 780.0
const BAGOS := 120                            # feridas em um animal a partir das quais outra só soma na última igual
const FERIRAM := 9                            # números de jogador guardados por animal: os oito da sala e o 0, que junta quem já saiu. Com 20 munições, no máximo 120 + 9 x 20 feridas
const CICLO := 0.4                            # segundos: nenhuma espingarda atira duas vezes em menos tempo, nem com todas as habilidades
const AVISO := 0.2                            # segundos entre dois avisos de ferida do mesmo animal
const AVISOS := 250.0                         # avisos de ferida por segundo, somando todos os animais
const NA_RODA := 12.0                         # metros do jogador: daqui para dentro quem ataca, ou acabou de atacar, não passa por dentro de ninguém do bando
const VIZINHO := 70.0                         # metros entre os centros: a partir daqui os animais de dois bandos não chegam a se encostar parados
const NINGUEM := []
const NADA := ["jacare", "capivara", "agua", "pantaneiro", "onca", "alce", "urso", "cervo"]
var land: Land
var flora: Flora
var ceu: Ceu
var semente := 1
var _compasso := Compasso.new()
var chefe := true                             # este computador simula
var todos: Array[Bicho] = []
var bandos: Array = []
var jogadores := {}                           # id -> {pos, vis, som, cheiro, chao, vivo, agua, nivel}
var meu_id := 1
var disparos := {}                            # amigo -> os últimos tiros de chumbo dele, do mais novo ao mais velho: [número, munição, hora em ms]
var rastro: Node = null
var sorte := 0.0
var _na_tela: Array[Bicho] = []
var _k := 0
var _bt := 0.0
var _avisos := {}                             # animal -> [segundos até poder avisar de novo, há ferida que os amigos ainda não sabem]
var _r := RandomNumberGenerator.new()

func setup(l: Land, fl: Flora, c: Ceu, s: int) -> void:
	land = l; flora = fl; ceu = c; semente = s; _r.randomize(); todos.clear(); bandos.clear(); var i := 0; AnimalLib.so(l.meta.herds.map(func(h: Dictionary) -> String: return h.sp))
	for h: Dictionary in l.meta.herds:
		var sp: String = h.sp; var b := {"sp": sp, "n": int(h.n), "descansa": Vector2(h.rest[0], h.rest[1]), "bebe": Vector2(h.drink[0], h.drink[1]), "come": Vector2(h.feed[0], h.feed[1]), "pos": Vector2.ZERO, "alvo": Vector2.ZERO, "ativ": "", "susto": 0.0, "m": [], "rumo": 0.0}; var bi := bandos.size(); bandos.append(b)
		for j in int(h.n):
			var a := Bicho.new(); a.id = i; a.bando = bi; a.lugar = j; i += 1; a.ficha(_ficha(a)); todos.append(a); b.m.append(a)
	posicionar()

func _ficha(a: Bicho) -> Dictionary:
	var b: Dictionary = bandos[a.bando]; var r := RandomNumberGenerator.new(); r.seed = hash([land.bioma, a.id, a.ger, semente]); var n: int = b.n; var mac := r.randf() < 0.62 if n <= 2 else (a.lugar == 0 or r.randf() < (0.30 if b.sp != "leao" else 0.10)); return Species.cria(b.sp, r, mac, sorte)


## Põe cada bando no lugar certo para a hora atual.
func posicionar() -> void:
	for b: Dictionary in bandos:
		b.ativ = Species.atividade(b.sp, ceu.hora); b.pos = b[b.ativ]; b.alvo = b.pos; b.susto = 0.0
		for a: Bicho in b.m: if not a.sumido and not a.morto(): a.tem_destino = false; a.pos = Vector3(INF, 0, INF); a.ancora = a.pos      # quem ainda não foi colocado não ocupa lugar
		for a: Bicho in b.m:
			if a.sumido or a.morto(): continue
			_ancorar(a, b); a.pos = a.ancora; a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = _r.randf() * TAU; a.rumo = a.yaw; a.est = Bicho.CALMO; a.vel = 0.0; a.quer_vel = 0.0; a.alerta = 0.0; a.tem_destino = false; a.t_acao = _r.randf() * 6.0

func _seco(p: Vector2, sp: String) -> bool:
	var d := land.depth(p.x, p.y); return land.inside(p.x, p.y, 40.0) and (d < 0.25 or sp == "jacare" and d < 1.4 and d > -900.0) and land.slope(p.x, p.y) < 0.75

func _ancorar(a: Bicho, b: Dictionary) -> void:
	var raio := (2.5 + 2.1 * sqrt(float(b.n)) * (1.0 + a.alt)) * (1.6 if b.ativ == "come" else 1.0)
	var melhor := -INF; a.ancora = Vector3(b.pos.x, land.height(b.pos.x, b.pos.y), b.pos.y)
	for k in 14:
		var u := _r.randf() * TAU; var q: Vector2 = b.pos + Vector2(cos(u), sin(u)) * raio * sqrt(_r.randf()) * (1.0 + k * 0.25)
		var seco := _seco(q, b.sp)
		if not seco and not land.inside(q.x, q.y, 40.0): continue
		var l := minf(_livre(a, q), 9.0) - (0.0 if seco else (6.0 if b.sp in NADA else 99.0))      # sem chão seco em volta (o bando cruza um lago longe do jogador), espalha ali mesmo: antes caía todo mundo no centro, um dentro do outro
		if l > melhor: melhor = l; a.ancora = Vector3(q.x, land.height(q.x, q.y), q.y)
		if l > 0.4: return

## O bando dele e os que estão no mesmo lugar: dois podem beber ou pastar a três metros um do outro. Para escolher onde parar e, calmo, por onde andar.
func _em_volta(a: Bicho) -> Array:
	var c: Vector2 = bandos[a.bando].pos; var l: Array = bandos[a.bando].m.duplicate()
	for i in bandos.size(): if i != a.bando and c.distance_squared_to(bandos[i].pos) < VIZINHO * VIZINHO: l.append_array(bandos[i].m)
	return l

## Espaço que sobra em volta de um ponto para `a` parar ali virado para qualquer lado. Conta quem está no lugar, o lugar para onde cada um já vai e a âncora dele, que é onde ele fica quando não há jogador por perto.
func _livre(a: Bicho, p: Vector2) -> float:
	var l := INF; var c := maxf(a.nariz, -a.tras) + a.larg
	for m: Bicho in _em_volta(a):
		if m == a or m.sumido: continue
		var q := m.destino if m.tem_destino else m.pos; l = minf(l, minf(Vector2(q.x - p.x, q.z - p.y).length(), Vector2(m.ancora.x - p.x, m.ancora.z - p.y).length()) - c - maxf(m.nariz, -m.tras) - m.larg)
	return l

## Alguém parado encostado: aqui não dá para ficar.
func _apertado(a: Bicho) -> bool:
	var f := Vector2(sin(a.yaw), cos(a.yaw)); var p := Vector2(a.pos.x, a.pos.z); var c := a.nariz - a.tras
	for m: Bicho in _em_volta(a):
		if m == a or m.sumido or m.vel > 0.1: continue
		var q := Vector2(m.pos.x, m.pos.z)
		if q.distance_squared_to(p) > (c + m.nariz - m.tras) * (c + m.nariz - m.tras): continue
		var g := Vector2(sin(m.yaw), cos(m.yaw)); var s := Geometry2D.get_closest_points_between_segments(p + f * a.tras, p + f * a.nariz, q + g * m.tras, q + g * m.nariz)
		if s[0].distance_to(s[1]) < a.larg + m.larg + 0.2: return true
	return false

func perto(p: Vector3) -> float:
	var m := INF
	for j: int in jogadores: m = minf(m, Vector2(jogadores[j].pos.x - p.x, jogadores[j].pos.z - p.z).length())
	return m

# ------------------------------------------------------------------ laço
func tick(dt: float, cam: Vector3) -> void:
	_k += 1; _compasso.aqui += dt
	if chefe: _bandos(dt)
	var n := todos.size()
	for i in n:
		var a := todos[i]
		if a.sumido:
			if chefe and a.renasce > 0.0: a.renasce -= dt; if a.renasce <= 0.0: _renascer(a)
			continue
		if chefe: _pensar(a, dt)
		else: _seguir(a, dt)
	for i: int in _avisos.keys():      # depois de pensar: quem morreu neste quadro já avisou
		var q: Array = _avisos[i]; q[0] = float(q[0]) - dt
		if q[0] > 0.0: continue
		if q[1]: _avisa(todos[i])
		else: _avisos.erase(i)
	# modelos na tela: cria no máximo um por quadro
	var feito := false; _na_tela.clear()
	for a in todos:
		var d2 := Vector2(a.pos.x - cam.x, a.pos.z - cam.z).length_squared()
		if a.no:
			if a.sumido or d2 > LONGE * LONGE: a.some()
			else: a.desenha(dt, land, d2); _na_tela.append(a)
		elif not feito and not a.sumido and d2 < VER * VER: a.aparece(self); feito = true; _na_tela.append(a)

func mostrar_tudo(cam: Vector3) -> void:
	for a in todos:
		if not a.no and not a.sumido and Vector2(a.pos.x - cam.x, a.pos.z - cam.z).length() < VER: a.aparece(self); a.desenha(0.016, land, 0.0)

func _bandos(dt: float) -> void:
	_bt += dt
	if _bt < 1.0: return
	var d := _bt; _bt = 0.0
	for b: Dictionary in bandos:
		b.susto = maxf(b.susto - d, 0.0); var at := Species.atividade(b.sp, ceu.hora)
		if at != b.ativ: b.ativ = at
		if b.susto > 0.0: continue
		var z: Vector2 = b[b.ativ]; var v: Vector2 = z - b.pos; var l := v.length()
		if l > 6.0:
			var p3 := Vector3(b.pos.x, 0, b.pos.y); var longe := perto(p3) > 560.0; var vm: float = 1.0 * float(Species.D[b.sp].h) * (0.95 if not longe else 4.0) + 0.35; var pas := v / l * minf(vm * d, l); var q: Vector2 = b.pos + pas
			if longe or _seco(q, b.sp) or b.sp in NADA: b.pos = q
			else:
				var lado := Vector2(-v.y, v.x) / l; b.pos += (lado if hash(b.sp) & 1 else -lado) * pas.length() + pas * 0.35
			for a: Bicho in b.m: a.ancora += Vector3(b.pos.x - (q.x - pas.x), 0, b.pos.y - (q.y - pas.y))

func _est(a: Bicho, e: int) -> void:
	if a.est == e: return
	a.est = e; a.t_est = 0.0; a.t_acao = 0.0; a.tem_destino = false; a.vaga = INF

func _pensar(a: Bicho, dt: float) -> void:
	a.t_est += dt; a.cansado_cham = maxf(a.cansado_cham - dt, 0.0); a.t_golpe = maxf(a.t_golpe - dt, 0.0)
	if a.est == Bicho.MORTO:
		a.t_morte += dt; a.vel = maxf(a.vel - dt * 6.0, 0.0)
		if a.vel > 0.05: a.pos += a.frente() * a.vel * dt; a.pos.y = land.height(a.pos.x, a.pos.z)
		if a.t_morte > 1500.0 and perto(a.pos) > 300.0: colher(a.id)
		return
	if a.hemo > 0.0:
		a.sangue -= a.hemo * dt; a.hemo = maxf(a.hemo - a.hemo * dt / (55.0 if a.hemo < 0.004 else 900.0), 0.0); a.t_ferido += dt
		if a.sangue <= 0.0: _morrer(a); return
	var d := perto(a.pos); var ativo := d < 720.0
	a.t_pensa -= dt
	if a.t_pensa <= 0.0: a.t_pensa = ((0.18 if d > 15.0 or a.est != Bicho.ATAQUE and not _largou(a) else 0.08) if d < 250.0 else (0.4 if ativo else 2.5)) * _r.randf_range(0.85, 1.15); _decidir(a, a.t_pensa, d); if ativo or a.est != Bicho.CALMO: _desviar(a)
	# movimento
	var ac := a.corre * (1.6 if a.est in [Bicho.FUGA, Bicho.ATAQUE] or a.golpes > 0 and _largou(a, 5.0) else 0.6); var quer := a.quer_vel if a.vies == 0.0 else minf(a.quer_vel, a.passo / sin(clampf(absf(a.vies), 0.01, PI * 0.5)))      # de lado ou de ré ninguém corre: só acelera conforme o passo volta para a frente do corpo
	var df := wrapf(a.rumo - a.yaw, -PI, PI); var viz: Array = NINGUEM
	if d < NA_RODA and (a.est == Bicho.ATAQUE or _largou(a)) and (a.vel > 0.0 or quer > 0.0 or absf(df) > 0.5):
		var freia := a.vel * a.vel / (2.0 * ac); viz = _vizinhos(a, freia)
		if a.vel > a.passo: quer = minf(quer, _ritmo(a, freia, viz))
	a.vel = move_toward(a.vel, quer, ac * dt)
	if a.vel > 0.05 or absf(df) > 0.5 and a.est in [Bicho.ATENTO, Bicho.ATAQUE, Bicho.CHAMADO]:
		var gira := a.giro * dt * (2.0 if a.vel > 2.0 or a.golpes > 0 and _largou(a, 5.0) else 1.0); var y := a.yaw + clampf(df, -gira, gira)
		if viz.is_empty() or _cabe(a, a.pos, y, viz): a.yaw = y
	if a.vel > 0.02:
		if a.vies != a.quer_vies: a.vies = wrapf(rotate_toward(a.vies, a.quer_vies, dt * 3.0), -PI, PI)
		if a.vel > a.passo and a.vies != 0.0: var ate := asin(a.passo / a.vel); a.vies = clampf(a.vies, -ate, ate)      # ainda vem correndo: o passo só abre conforme ele freia
		var w := a.yaw + a.vies; var p := a.pos + Vector3(sin(w), 0, cos(w)) * a.vel * dt
		if viz.size() and not _cabe(a, p, a.yaw, viz): p = _contorna(a, dt, viz)
		if land.inside(p.x, p.z, 30.0): a.pos = p
		else: a.rumo = atan2(-a.pos.x, -a.pos.z); a.pos = a.pos.lerp(Vector3(0, 0, 0), 0.0002)
		a.pos.y = land.height(a.pos.x, a.pos.z)
	_clip(a)

## Na roda em volta do jogador ninguém passa por dentro de ninguém: quem está ao alcance do corpo, mais o que `a` anda até parar.
## Cada um é [cauda, focinho, vão que precisa sobrar, quanto ele anda até parar, velocidade]. O jogador também conta.
func _vizinhos(a: Bicho, freia := 0.0) -> Array:
	var viz := []; var ca := a.meio + 0.1 + freia; var p := Vector2(a.pos.x, a.pos.z); var vao := 0.8 if a.est == Bicho.ATAQUE or a.t_est < (2.5 if a.est == Bicho.FUGA else 5.0) else 0.4      # não achou saída em 2,5 s, ou em 5 quem vai andando: passa espremido
	for m: Bicho in bandos[a.bando].m:
		var q := Vector2(m.pos.x, m.pos.z); var fm := m.vel * m.vel / (3.2 * m.corre); var al := ca + m.meio + fm
		if q.distance_squared_to(p) > al * al or m == a or m.sumido or m.est == Bicho.MORTO: continue
		var g := Vector2(sin(m.yaw), cos(m.yaw)); viz.append([q + g * m.ponta0, q + g * m.ponta1, (a.larg + m.larg) * vao, g * fm, g * m.vel])
	if viz.size() or a.est != Bicho.ATAQUE:      # quem vai embora sozinho também não passa por cima dele, nem com a cauda na virada
		for j: int in jogadores: var q := Vector2(jogadores[j].pos.x, jogadores[j].pos.z); if q.distance_squared_to(p) < ca * ca + 1.0: viz.append([q, q, a.larg + 0.4, Vector2.ZERO, Vector2.ZERO])
	return viz

## Até que velocidade dá para ir sem bater em quem está na frente: se os dois freassem agora, um pararia dentro do outro? Então vai no passo dele.
func _ritmo(a: Bicho, freia: float, viz: Array) -> float:
	var r := INF; var g := Vector2(sin(a.yaw), cos(a.yaw)); var u := Vector2(sin(a.yaw + a.vies), cos(a.yaw + a.vies)); var o := Vector2(a.pos.x, a.pos.z) + u * freia; var c0 := o + g * a.ponta0; var c1 := o + g * a.ponta1
	for m: Array in viz:
		var s := Geometry2D.get_closest_points_between_segments(c0, c1, m[0] + m[3], m[1] + m[3])
		if s[0].distance_to(s[1]) < m[2]: r = minf(r, maxf(a.passo, u.dot(m[4])))
	return r

## A virada ou o passo que entraria em um vizinho não é dado; o que afasta, sim.
func _cabe(a: Bicho, p: Vector3, y: float, viz: Array) -> bool:
	var g := Vector2(sin(y), cos(y)); var o := Vector2(p.x, p.z); var c0 := o + g * a.ponta0; var c1 := o + g * a.ponta1
	for m: Array in viz:
		var s := Geometry2D.get_closest_points_between_segments(c0, c1, m[0], m[1]); var v := s[0].distance_to(s[1])
		if v >= m[2]: continue
		g = Vector2(sin(a.yaw), cos(a.yaw)); o = Vector2(a.pos.x, a.pos.z); s = Geometry2D.get_closest_points_between_segments(o + g * a.ponta0, o + g * a.ponta1, m[0], m[1])
		if v < s[0].distance_to(s[1]) - 0.0005: return false      # meio milímetro: passar rente não é entrar
	return true

## O passo que ia bater em alguém contorna pelo lado, sem passar da velocidade de quem anda de lado; sem lado livre, espera.
func _contorna(a: Bicho, dt: float, viz: Array) -> Vector3:
	for g: float in [0.6, -0.6, 1.2, -1.2]:
		var v := minf(a.vel, a.passo / sin(clampf(absf(wrapf(a.vies + g, -PI, PI)), 0.01, PI * 0.5))); var w := a.yaw + a.vies + g; var p := a.pos + Vector3(sin(w), 0, cos(w)) * v * dt
		if _cabe(a, p, a.yaw, viz): a.vel = v; return p
	a.vel = move_toward(a.vel, 0.0, a.corre * 5.0 * dt); return a.pos      # aos poucos: parado por um ou dois quadros, o gesto não muda

func _clip(a: Bicho) -> void:
	if a.clip == "attack" and a.t_golpe > 0.85: return
	var p := a.passada()
	if p != "": a.clip = "stalk" if a.est == Bicho.ESPREITA and p == "walk" and a.meta.lens.has("stalk") else p
	elif a.clip in ["walk", "trot", "run", "stalk", "attack"]: a.clip = "alert" if a.est == Bicho.ATENTO else "idle"

# ------------------------------------------------------------------ sentidos
func _sentir(a: Bicho, dt: float) -> int:
	## soma o alerta e devolve o jogador mais percebido
	var melhor := 0; var mt := 0.0; var soma := 0.0; var luz := ceu.visao(); var vis_noite: float = 1.0 if a.e.rit != "noite" else 1.35
	for j: int in jogadores:
		var q: Dictionary = jogadores[j]
		if not q.vivo: continue
		var v: Vector3 = q.pos - a.pos; var dist := Vector2(v.x, v.z).length()
		if dist > 420.0: continue
		var t := 0.0; var dir := Vector3(v.x, 0, v.z) / maxf(dist, 0.1)
		# visão
		var alc: float = 135.0 * float(a.e.ve) * float(q.vis) * clampf(luz * vis_noite, 0.15, 1.0) * (0.55 if a.clip in ["graze", "lie"] else 1.0); var c := a.frente().dot(dir); var campo := 1.0 if c > 0.1 else (0.55 if c > -0.55 else 0.06)
		if dist < alc and campo > 0.0:
			var ol := a.olho(); var al: Vector3 = q.pos + Vector3(0, float(q.alto) * 0.85, 0)
			if land.ray(ol, al, 4.0) == INF:
				var mata := 0.0
				for k in 4: var p := a.pos.lerp(q.pos, (k + 0.5) / 4.0); mata += land.cover(p.x, p.z, 6)
				t += (1.0 - dist / alc) * 1.5 * campo * exp(-mata * 0.25 * dist / 38.0)
				if dist < float(a.e.foge) * float(q.vis) * 0.35 and campo > 0.5: t += 2.0
		# audição
		var ra: float = float(q.som) * float(a.e.ou) * lerpf(1.0, 0.55, ceu.chuva)
		if dist < ra: t += (1.0 - dist / ra) * 1.4
		# olfato: vento do jogador para o bicho
		var w := ceu.vento(); var fw := Vector2(w.x, w.y).length(); var rc: float = 175.0 * float(a.e.ch) * float(q.cheiro) * clampf(0.35 + fw * 0.8, 0.2, 1.25) * lerpf(1.0, 0.5, ceu.chuva)
		if dist < rc and fw > 0.02 and -dir.dot(Vector3(w.x, 0, w.y) / fw) > 0.80: t += (1.0 - dist / rc) * 0.75
		if t > mt: mt = t; melhor = j
		soma = maxf(soma, t)
	a.alerta = clampf(a.alerta + (soma * dt if soma > 0.02 else -0.07 * dt), 0.0, 1.6)
	if melhor != 0: a.ameaca = jogadores[melhor].pos
	return melhor

func _decidir(a: Bicho, dt: float, d: float) -> void:
	var j := _sentir(a, dt) if d < 430.0 and a.est != Bicho.ATAQUE else 0; var b: Dictionary = bandos[a.bando]
	match a.est:
		Bicho.CALMO, Bicho.CHAMADO:
			if a.alerta >= 1.0: _reagir(a, j); return
			if a.alerta > 0.38: _est(a, Bicho.ATENTO); a.quer_vel = 0.0; a.clip = "alert"; a.rumo = atan2(a.ameaca.x - a.pos.x, a.ameaca.z - a.pos.z); return
			if a.est == Bicho.CHAMADO: _chamado(a, dt); return
			_rotina(a, b, dt, d)
			if int(a.e.peri) == 2 and j != 0 and a.alerta > 0.2 and _r.randf() < 0.02: _reagir(a, j)
		Bicho.ATENTO:
			a.quer_vel = 0.0; a.clip = "alert"
			if j != 0: a.rumo = atan2(a.ameaca.x - a.pos.x, a.ameaca.z - a.pos.z)
			if a.alerta >= 1.0: _reagir(a, j)
			elif a.alerta < 0.12 or a.t_est > 14.0 and a.alerta < 0.4: _est(a, Bicho.CALMO)
			elif a.t_est > 6.0 and a.alerta > 0.6: a.golpes = 0; _est(a, Bicho.SAINDO)
		Bicho.SAINDO:
			if a.alerta >= 1.0: _reagir(a, j); return
			var f := a.pos - a.ameaca; a.rumo = atan2(f.x, f.z) + sin(a.id * 1.7) * 0.4; a.quer_vel = a.vel_de("trot") * 0.7
			if _de_frente(a): a.quer_vel = minf(a.quer_vel, 2.4)
			if a.t_est > 16.0: a.alerta = 0.1; _est(a, Bicho.CALMO); _novo_centro(b, a.pos)
		Bicho.FUGA:
			var dist := Vector2(a.pos.x - a.ameaca.x, a.pos.z - a.ameaca.z).length(); var fim := float(a.e.foge) * 2.2 + 110.0
			if a.ferido(): fim *= 0.75 if a.sangue > 0.5 * float(a.e.vida) else 0.5
			if a.f.sp in ["jacare", "capivara"] and land.depth(a.pos.x, a.pos.z) > 1.0: fim = 30.0
			var fol := clampf(a.sangue / float(a.e.vida) * 1.25, 0.35, 1.0); a.quer_vel = a.vel_de("run") * fol * (1.0 if dist < fim * 0.7 else 0.5)
			if a.t_est > 0.6 and _r.randf() < dt * 0.25: a.destino = Vector3(_r.randf_range(-0.5, 0.5), 0, 0)
			var f := a.pos - a.ameaca; a.rumo = atan2(f.x, f.z) + (a.destino.x if a.t_est > 0.6 else 0.0)
			if a.f.sp in ["jacare", "capivara"]:
				var z: Vector2 = b.bebe + Vector2(cos(a.lugar * 2.4), sin(a.lugar * 2.4)) * sqrt(a.lugar) * 1.2 * (a.nariz - a.tras); if Vector2(a.pos.x, a.pos.z).distance_to(z) > 6.0 and land.depth(a.pos.x, a.pos.z) < 0.6: a.rumo = atan2(z.x - a.pos.x, z.y - a.pos.z)
			if _de_frente(a): a.quer_vel = minf(a.quer_vel, 2.4)      # acabou de atacar: sai da roda devagar até virar
			if dist > fim and a.t_est > 5.0 or a.t_est > 60.0:
				a.alerta = 0.35 if not a.ferido() else 0.5; _est(a, Bicho.CALMO); a.t_acao = 6.0; a.clip = "alert"; a.quer_vel = 0.0; _novo_centro(b, a.pos)
		Bicho.ESPREITA, Bicho.ATAQUE: _atacar(a, dt)

func _novo_centro(b: Dictionary, p: Vector3) -> void:
	b.pos = _margem(Vector2(p.x, p.z), b.sp); b.susto = 150.0
	for m: Bicho in b.m: if not m.morto() and not m.sumido: _ancorar(m, b)

## A fuga pode acabar dentro do rio, onde o bando não cabe: o centro vai para a margem mais perto.
func _margem(p: Vector2, sp: String) -> Vector2:
	if sp in NADA or _seco(p, sp): return p
	for r: float in [8.0, 16.0, 28.0, 45.0, 70.0, 110.0]:
		for k in 12: var q := p + Vector2(cos(k * TAU / 12.0), sin(k * TAU / 12.0)) * r; if _seco(q, sp): return q
	return p

func _reagir(a: Bicho, j: int) -> void:
	var p := int(a.e.peri); var dist := INF
	if j != 0: dist = a.pos.distance_to(jogadores[j].pos)
	var gana := false
	if j != 0 and not jogadores[j].get("carro", false):
		if p == 2:
			var c: float = {"urso": 0.42, "lobo": 0.50, "onca": 0.45, "leopardo": 0.45, "leao": 0.62, "jacare": 0.85}.get(a.f.sp, 0.4)
			if a.f.sp == "jacare": gana = dist < 15.0 and _r.randf() < c and land.depth(jogadores[j].pos.x, jogadores[j].pos.z) > -1.1
			elif a.f.sp == "lobo": gana = dist < 75.0 and _r.randf() < c and _vivos(a.bando) >= 3
			else: gana = dist < 62.0 and _r.randf() < c
			if a.ferido() and dist < 70.0: gana = _r.randf() < 0.8
		elif p == 1: gana = dist < (13.0 if not a.ferido() else 48.0) and _r.randf() < (0.35 if not a.ferido() else 0.65)
	if gana:
		a.presa = j; a.golpes = 0; _est(a, Bicho.ESPREITA if p == 2 and dist > 26.0 and not a.ferido() and a.meta.lens.has("stalk") else Bicho.ATAQUE)
		if a.f.sp in ["lobo", "leao"]:
			for m: Bicho in bandos[a.bando].m: if m != a and not m.morto() and not m.sumido and m.est != Bicho.ATAQUE and m.pos.distance_to(a.pos) < 70.0 and _r.randf() < 0.6: m.presa = j; m.golpes = 0; _est(m, Bicho.ATAQUE)
	else: fugir(a, a.ameaca)

func _vivos(bi: int) -> int:
	var n := 0
	for m: Bicho in bandos[bi].m: if not m.morto() and not m.sumido: n += 1
	return n

## O bando inteiro corre quando um se assusta.
func fugir(a: Bicho, de: Vector3) -> void:
	for m: Bicho in bandos[a.bando].m:
		if m.morto() or m.sumido or m.est == Bicho.ATAQUE and m != a: continue
		if m == a or m.pos.distance_to(a.pos) < 75.0: m.ameaca = de; m.alerta = 1.2; m.golpes = maxi(m.golpes, 1) if m.est == Bicho.ATAQUE else (m.golpes if _largou(m) else 0); _est(m, Bicho.FUGA); m.destino = Vector3(_r.randf_range(-0.25, 0.25), 0, 0)

func _atacar(a: Bicho, dt: float) -> void:
	var q: Dictionary = jogadores.get(a.presa, {})
	if q.is_empty() or not q.vivo or q.get("carro", false): _larga(a, Bicho.SAINDO, q.get("pos", a.ameaca)); a.alerta = 0.3; return
	var v: Vector3 = q.pos - a.pos; var dist := Vector2(v.x, v.z).length(); var anda := Vector2(q.pos.x - a.ameaca.x, q.pos.z - a.ameaca.z).length() / maxf(dt, 0.01); a.ameaca = q.pos; a.rumo = atan2(v.x, v.z); var agua := land.depth(q.pos.x, q.pos.z)
	if a.est == Bicho.ESPREITA:
		a.quer_vel = a.vel_de("stalk") * 1.3
		if dist < 24.0 or a.t_est > 35.0: _est(a, Bicho.ATAQUE)
		if dist > 110.0: a.alerta = 0.2; _est(a, Bicho.CALMO)
		return
	a.quer_vel = a.vel_de("run") * (0.96 if a.f.sp != "jacare" else 0.85); var alc := 1.25 + a.alt * float(a.meta.bbox[1][2]) * 0.72
	if dist < alc + 0.4: a.quer_vel = minf(a.quer_vel, 1.0)
	if dist < alc and a.t_golpe <= 0.0:
		a.t_golpe = 1.55; a.clip = "attack"; a.golpes += 1; ataque.emit(a.presa, float(a.e.dmg) * _r.randf_range(0.75, 1.1) * (1.0 if a.f.macho else 0.8), a)
	var desiste: bool = a.t_est > 24.0 or a.golpes >= (2 if int(a.e.peri) == 1 else 4) or dist > 130.0 or a.f.sp == "jacare" and agua < -2.5 and dist > 3.0
	if a.f.sp not in NADA and agua > 1.3: desiste = true
	if desiste: _larga(a, Bicho.FUGA, q.pos); a.destino = Vector3(_r.randf_range(-0.25, 0.25), 0, 0); return
	_cercar(a, q.pos, dist, alc, PI if anda < 0.8 or a.t_est < 0.2 else 0.5)      # só dá a volta em jogador parado; de quem anda, o bando vai atrás

## Larga o ataque, correndo (FUGA) ou andando (SAINDO). `golpes` fica acima de zero mesmo sem ter mordido: é o que diz, dali em diante, que ele saiu da roda.
func _larga(a: Bicho, e: int, de: Vector3) -> void:
	a.ameaca = de; a.rumo = atan2(a.pos.x - de.x, a.pos.z - de.z); a.quer_vies = 0.0; a.golpes = maxi(a.golpes, 1); _est(a, e)

## Está indo embora depois de atacar, há menos de `ate` segundos.
func _largou(a: Bicho, ate := INF) -> bool: return a.golpes > 0 and (a.est == Bicho.FUGA or a.est == Bicho.SAINDO) and a.t_est < ate

## Cada atacante tem uma vaga na roda em volta do jogador: vem reto e, se ali já tem alguém, fica com a livre mais perto. Sem vaga, espera atrás. Quem está saindo ainda ocupa a dele.
func _cercar(a: Bicho, p: Vector3, dist: float, alc: float, abre: float) -> void:
	var t := atan2(a.pos.x - p.x, a.pos.z - p.z); var raio := alc - 0.25; var cab := raio - a.nariz; var oc := []; var atras := false
	for m: Bicho in bandos[a.bando].m:
		var sai := _largou(m, 3.0)
		if m == a or m.est != Bicho.ATAQUE and not sai or m.sumido or m.presa != a.presa: continue
		var v := Vector2(m.pos.x - p.x, m.pos.z - p.z); var dm := v.length()
		# quem já está no lugar tem a vez; depois, quem está mais perto
		if sai and dm > dist + 2.0 or not (sai or m.tem_destino and not a.tem_destino or m.tem_destino == a.tem_destino and (dm < dist or dm == dist and m.id < a.id)): continue
		var am := atan2(v.x, v.y); var df := absf(wrapf(t - am, -PI, PI)); var soma := (a.larg + m.larg) * 0.85; var nec := asin(clampf(soma / maxf(cab, 1.0 - 0.28 * (m.nariz + m.larg)), 0.0, 1.0))
		if m.vaga != INF: am = m.vaga
		oc.append([am, nec])
		# o focinho só avança até onde o vão entre os dois corpos deixa; atrás de quem sai, dá lugar para ele recuar
		if not sai:
			if df < PI * 0.5: raio = maxf(raio, a.nariz + minf(soma / maxf(sin(df), 0.01), dm - m.tras + soma + 0.2))
		elif df < 0.5 and dist > dm + 0.3: raio = maxf(raio, a.nariz + dm + maxf(m.nariz, -m.tras) + soma + 0.6); atras = true
	var livre := func(g: float) -> bool: return oc.all(func(x: Array) -> bool: return absf(wrapf(t + g - x[0], -PI, PI)) >= x[1])
	var gira := 0.0
	if not livre.call(0.0):
		gira = wrapf(a.vaga - t, -PI, PI) if a.vaga != INF else INF
		if gira == INF or absf(gira) > abre or not livre.call(gira):      # ainda não escolheu, o jogador andou ou alguém chegou antes
			gira = INF
			for o: Array in oc:
				for s: float in [-1.0, 1.0]: var g := wrapf(o[0] + s * (o[1] + 0.02) - t, -PI, PI); if absf(g) < minf(absf(gira), abre) and livre.call(g): gira = g
	a.vaga = t + gira; gira = clampf(gira, -1.0, 1.0) if gira != INF else 0.0
	var e := dist - raio; a.destino = Vector3(p.x + sin(t + gira) * raio, 0, p.z + cos(t + gira) * raio)
	if gira != 0.0 and not a.f.sp in NADA and land.depth(a.destino.x, a.destino.z) > maxf(0.35, land.depth(a.pos.x, a.pos.z)): gira = 0.0; a.vaga = INF; a.destino = Vector3(p.x + sin(t) * raio, 0, p.z + cos(t) * raio)
	var lado := gira * dist
	if atras and e < 0.0: a.tem_destino = true; lado = clampf(lado, -0.5, 0.5)      # quem sai vem de ré para cima dele: recua junto
	else: a.tem_destino = e < (1.2 if not a.tem_destino else 1.8) and absf(lado) < 2.0
	if not a.tem_destino:
		var w := Vector2(a.destino.x - a.pos.x, a.destino.z - a.pos.z); a.rumo = atan2(w.x, w.y); a.quer_vies = 0.0; a.quer_vel = minf(a.vel_de("run") * (0.96 if a.f.sp != "jacare" else 0.85), sqrt(a.vel_de("run") * 1.8 * w.length()) + 0.5); return
	e = maxf(e, 0.0 if not atras else -1.0); var falta := Vector2(lado, e).length(); a.quer_vies = -atan2(lado, e); a.quer_vel = clampf(falta * 2.0, 0.3, maxf(a.vel_de("walk") * 1.3, 1.0)) if falta > 0.15 else 0.0

# ------------------------------------------------------------------ rotina calma
func _rotina(a: Bicho, b: Dictionary, dt: float, d: float) -> void:
	var v := Vector2(a.ancora.x - a.pos.x, a.ancora.z - a.pos.z); var l := v.length(); var andar := a.vel_de("walk"); a.t_acao -= dt
	if d > 720.0:                 # longe: vai direto para a âncora
		if l > 0.5: a.pos += Vector3(v.x, 0, v.y) / l * minf(l, maxf(4.0, l * 0.12) * dt); a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = atan2(v.x, v.y)
		a.vel = 0.0; a.quer_vel = 0.0; return
	if a.tem_destino:
		var w := Vector2(a.destino.x - a.pos.x, a.destino.z - a.pos.z); a.rumo = atan2(w.x, w.y); a.quer_vel = andar * (0.95 if a.f.sp != "lebre" else 1.6)
		if w.length() < 1.2 + a.alt * 0.5 or a.t_acao < -14.0: a.tem_destino = false; a.quer_vel = 0.0; a.t_acao = 0.0
		return
	if l > 14.0 + a.alt * 6.0: a.rumo = atan2(v.x, v.y); a.quer_vel = andar if l < 45.0 else a.vel_de("trot"); a.t_acao = 0.0; return
	if a.t_acao > 0.0: a.quer_vel = 0.0; return
	if _apertado(a): _passeio(a, b); return
	var u := _r.randf(); a.quer_vel = 0.0
	match str(b.ativ):
		"come":
			if u < 0.52: a.clip = "graze"; a.t_acao = _r.randf_range(7.0, 20.0)
			elif u < 0.66: a.clip = "alert"; a.t_acao = _r.randf_range(3.0, 6.0)
			else: _passeio(a, b)
		"bebe":
			var ag := land.depth(a.pos.x + a.frente().x * a.alt, a.pos.z + a.frente().z * a.alt)
			if u < 0.4 and ag > -0.6: a.clip = "graze"; a.t_acao = _r.randf_range(8.0, 16.0)
			elif u < 0.55: a.clip = "idle"; a.t_acao = _r.randf_range(4.0, 9.0)
			else: a.destino = Vector3(b.bebe.x + _r.randf_range(-7, 7), 0, b.bebe.y + _r.randf_range(-7, 7)); a.tem_destino = (land.depth(a.destino.x, a.destino.z) < 0.3 or a.f.sp in NADA) and _livre(a, Vector2(a.destino.x, a.destino.z)) > 0.2; a.t_acao = 0.0
		_:
			if u < 0.62: a.clip = "lie"; a.t_acao = _r.randf_range(25.0, 60.0)
			elif u < 0.85: a.clip = "idle"; a.t_acao = _r.randf_range(6.0, 14.0)
			else: _passeio(a, b)
	if _r.randf() < 0.045 and ceu.chuva < 0.6 and a.f.sp != "lebre": a.clip = "call"; a.t_acao = float(a.meta.lens.call); _grito(a)

func _passeio(a: Bicho, b: Dictionary) -> void:
	_ancorar(a, b); a.destino = a.ancora; a.tem_destino = true; a.t_acao = 0.0

func _grito(a: Bicho) -> void: ouviu.emit(a)

func _chamado(a: Bicho, dt: float) -> void:
	var v := Vector2(a.destino.x - a.pos.x, a.destino.z - a.pos.z); var l := v.length(); var pred := int(a.e.peri) == 2; a.t_acao -= dt
	if l < (30.0 if not pred else 14.0) or a.t_est > 95.0: a.cansado_cham = 240.0; a.ancora = a.pos; _est(a, Bicho.CALMO); a.clip = "alert"; a.t_acao = 9.0; a.quer_vel = 0.0; return
	if a.t_acao > 0.0: a.quer_vel = 0.0; return
	a.rumo = atan2(v.x, v.y); a.quer_vel = a.vel_de("walk") if l < 90.0 or not pred else a.vel_de("trot")
	if _r.randf() < dt * 0.09: a.t_acao = _r.randf_range(3.0, 7.0); a.clip = "call" if _r.randf() < 0.5 else "alert"; a.quer_vel = 0.0; if a.clip == "call": _grito(a)

## Chamariz: quem responde ao tipo vem ver.
func chamar(tipo: String, p: Vector3, hab := 0.0) -> int:
	var n := 0
	for a in todos:
		if a.sumido or a.morto() or a.est != Bicho.CALMO or a.ferido() or a.cansado_cham > 0.0 or not tipo in a.e.at: continue
		var d := a.pos.distance_to(p); var al := 240.0 * float(a.e.ou) * lerpf(1.0, 0.6, ceu.chuva)
		if d > al: continue
		if _r.randf() < 0.50 + hab - d / al * 0.25: a.destino = p + Vector3(_r.randf_range(-9, 9), 0, _r.randf_range(-9, 9)); _est(a, Bicho.CHAMADO); a.destino = p + Vector3(_r.randf_range(-9, 9), 0, _r.randf_range(-9, 9)); a.t_acao = _r.randf_range(2.0, 7.0); a.clip = "alert"; a.quer_vel = 0.0; n += 1
		else: a.cansado_cham = 45.0
	return n

func barulho(p: Vector3, alcance: float, _quem := 0) -> void:
	for a in todos:
		if a.sumido or a.morto(): continue
		var d := a.pos.distance_to(p); var al := alcance * float(a.e.ou) * lerpf(1.0, 0.65, ceu.chuva)
		if d > al or a.est in [Bicho.ATAQUE]: continue
		if d < al * 0.60:
			a.ameaca = p; if a.est != Bicho.FUGA: fugir(a, p)
		elif a.est != Bicho.FUGA: a.alerta = maxf(a.alerta, 0.75); a.ameaca = p; _est(a, Bicho.ATENTO); a.rumo = atan2(p.x - a.pos.x, p.z - a.pos.z)

## Desvia de água funda, barranco, tronco e dos outros do bando.
func _desviar(a: Bicho) -> void:
	if a.quer_vel < 0.05 or a.est == Bicho.ATAQUE and a.tem_destino: return
	if _de_frente(a): _recuar(a); return
	var al := 3.0 + a.vel * 0.9; var tr: Array = flora.trunks(a.pos, al + 2.0) if perto(a.pos) < 260.0 else []; var melhor := INF; var mr := a.rumo; var pode: bool = a.f.sp in NADA or a.est == Bicho.FUGA and a.alt > 0.6; var fundo := 2.2 if pode else (1.4 if a.est == Bicho.ATAQUE else 0.35)      # no ataque entra atrás do jogador até onde _atacar não desiste
	var p2 := Vector2(a.pos.x, a.pos.z); var ate := minf(al, Vector2(a.destino.x, a.destino.z).distance_to(p2)) if a.tem_destino or a.est == Bicho.ATAQUE else al; var T := ate / maxf(a.quer_vel, 0.2); var perto_dele := 0.0 if a.est == Bicho.ATAQUE else 0.35; var viz := []; var comp := maxf(a.nariz, -a.tras)
	for m: Bicho in _em_volta(a) if a.est == Bicho.CALMO else bandos[a.bando].m:
		if m == a or m.sumido: continue
		var q := Vector2(m.pos.x, m.pos.z); var lim := ate + a.nariz + m.nariz - m.tras + m.vel * T; var d2 := q.distance_squared_to(p2)
		if d2 < lim * lim: var g := Vector2(sin(m.yaw), cos(m.yaw)); lim = comp + maxf(m.nariz, -m.tras) + 0.3; viz.append([q + g * m.tras, q + g * m.nariz, g * m.vel * T, a.larg + m.larg, d2 < lim * lim])
	var virar := 0.25 * absf(wrapf(a.rumo - a.yaw, -PI, PI)) if viz.size() else 0.0
	for g: float in [0.0, 0.42, -0.42, 0.85, -0.85, 1.4, -1.4, 2.1, -2.1]:
		if melhor <= absf(g) * 1.1 + maxf(virar - absf(g) * 0.25, 0.0): break      # as que faltam não têm como sair mais barato
		var r := a.rumo + g; var dv := Vector3(sin(r), 0, cos(r)); var c := absf(g) * 1.1
		for s: float in [0.5, 1.0]:
			var p := a.pos + dv * al * s; var ph := land.height(p.x, p.z); var pf := land.water(p.x, p.z) - ph
			if pf > fundo: c += 6.0 if not pode else 1.2
			var inc := (ph - a.pos.y) / (al * s); c += maxf(absf(inc) - 0.45, 0.0) * 9.0
			if not land.inside(p.x, p.z, 45.0): c += 20.0
		for t: Array in tr:
			var v: Vector3 = t[0] - a.pos; var f := v.x * dv.x + v.z * dv.z
			if f > 0.0 and f < al + 1.0 and absf(v.x * dv.z - v.z * dv.x) < float(t[2]) + 0.35 * a.alt + 0.2: c += 4.0 * (1.0 - f / (al + 2.0)) + 1.0
		# os outros do bando: o caminho visto de quem anda junto com cada um, e o corpo no meio da virada
		if viz.size() and c < melhor:
			var u := Vector2(dv.x, dv.z); var cv := 0.0; var gi := wrapf(r - a.yaw, -PI, PI); var h := a.yaw + clampf(gi, -1.3, 1.3); var uh := Vector2(sin(h), cos(h)); var passo := minf(a.quer_vel, 4.0) * 0.35
			for m: Array in viz:
				var ca: Vector2 = u * a.quer_vel * T - m[2]; var ini := p2 + ca * 0.08; var R: float = m[3] + perto_dele; var s := Geometry2D.get_closest_points_between_segments(ini, p2 + ca + u * a.nariz, m[0], m[1]); var falta := R - s[0].distance_to(s[1])
				if falta > 0.0: cv += 1.0 + 2.0 * (1.0 - clampf(s[0].distance_to(ini) / maxf(ate, 0.5), 0.0, 1.0)) + 2.0 * falta / R
				if m[4]: s = Geometry2D.get_closest_points_between_segments(p2 + u * passo + uh * a.tras, p2 + u * passo + uh * a.nariz, m[0], m[1]); falta = float(m[3]) - s[0].distance_to(s[1]); if falta > 0.0: cv += 1.5 + falta / R
				if cv >= 5.0: break
			c += minf(cv, 5.0) + 0.25 * absf(gi)
		if c < melhor: melhor = c; mr = r
	a.rumo = mr; a.quer_vies = 0.0

## Largou o ataque há pouco e ainda está de frente para o jogador.
func _de_frente(a: Bicho) -> bool:
	return _largou(a, 5.0) and absf(wrapf(a.rumo - a.yaw, -PI, PI)) > 0.7 and Vector2(a.pos.x - a.ameaca.x, a.pos.z - a.ameaca.z).length_squared() < NA_RODA * NA_RODA

## Larga o ataque de ré, por onde o corpo cabe do jeito que está, e vai virando conforme há espaço: não passa por cima do jogador, de quem está em volta nem de tronco.
func _recuar(a: Bicho) -> void:
	var viz := _vizinhos(a); var re := wrapf(a.rumo - a.yaw, -PI, PI); var eixo := wrapf(PI - re, -PI, PI); var melhor := -INF; var vai := re
	var tr := flora.trunks(a.pos, 3.0).map(func(t: Array) -> Array: return [Vector2(t[0].x, t[0].z), Vector2(t[0].x, t[0].z), a.larg * 0.8 + float(t[2]), Vector2.ZERO])
	for g: float in [eixo, 0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.2, -2.2]:      # reto para trás do corpo; depois, para longe do jogador e abrindo
		var w := a.rumo + g; var v := Vector3(sin(w), 0, cos(w)); var c := -absf(g); var p := a.pos + v
		if c <= melhor or absf(g) > 2.3: continue
		c -= maxf(absf(land.height(p.x, p.z) - a.pos.y) - 0.45, 0.0) * 9.0 + (3.0 if land.depth(p.x, p.z) > (0.35 if not a.f.sp in NADA else 2.2) else 0.0)
		if viz.size():
			if not _cabe(a, a.pos + v * 0.25, a.yaw, viz): c -= 6.0
			elif not _cabe(a, a.pos + v * 0.8, a.yaw, viz): c -= 2.0
		if tr.size() and not _cabe(a, a.pos + v * 0.8, a.yaw, tr): c -= 3.0
		if c > melhor: melhor = c; vai = re + g
	a.quer_vies = wrapf(vai, -PI, PI)
	if a.vel < 0.3: a.vies = a.quer_vies

# ------------------------------------------------------------------ tiro e morte
## Primeiro animal no caminho do projétil neste passo: entre todos os desenhados, ou só entre os de `l`, que quem chama já separou com na_caixa().
func raio(a: Vector3, b: Vector3, l: Array[Bicho] = _na_tela) -> Dictionary:
	var m := {}; var dir := b - a; var L := dir.length(); var u := dir / maxf(L, 0.0001)
	for q in l:
		if not q.no: continue
		var ce := q.centro(); var t := clampf((ce - a).dot(u), 0.0, L)
		if (a + u * t).distance_to(ce) > _alcance(q): continue
		var h := q.raio(a, b)
		if not h.is_empty() and (m.is_empty() or h.t < m.t): h.b = q; m = h
	return m

## Até onde o corpo vai, contado de centro(), em qualquer pose.
static func _alcance(q: Bicho) -> float: return 2.3 * q.alt if q.f.sp != "jacare" else 6.0 * q.alt

## Os desenhados que uma reta dentro desta caixa pode tocar, na ordem em que raio() os confere.
func na_caixa(c: AABB) -> Array[Bicho]:
	var l: Array[Bicho] = []
	for q in _na_tela: if q.no and c.grow(_alcance(q)).has_point(q.centro()): l.append(q)
	return l

## Calcula o ferimento. Devolve {prof, orgaos, hemo, morte, forca}. Só contas, sem mudar o animal.
static func ferimento(a: Bicho, h: Dictionary, mun: String, v: float) -> Dictionary:
	var q: Dictionary = Armas.MUN[mun]; var cl := int(a.e.cl); var en := Armas.energia(mun, v); var ereq: float = [0, 90, 250, 900, 1300, 1700, 2200, 2600, 3300, 4200][cl]; var f := clampf(en / ereq, 0.10, 1.7); var prof: float = float(q.pen) * 0.42 * sqrt(en / 3000.0)
	if q.has("flecha"): prof = float(q.pen) * 0.46 * clampf(v / 70.0, 0.3, 1.2); f = clampf(1.15 - 0.05 * maxf(cl - float(q.cl[1]), 0.0) * 4.0, 0.3, 1.15)
	if cl > int(q.cl[1]): prof *= pow(0.78, cl - int(q.cl[1]))
	var ini: float = h.t; var hem := 0.0022 * (0.5 + float(q.exp)) * sqrt(f); var og := {}; var morte := false; var k := (0.55 + 0.65 * float(q.exp)) * clampf(sqrt(f), 0.4, 1.25) * pow(float(q.dia) / 7.8, 0.35)
	for o: Array in h.orgaos:
		if float(o[1]) - ini > prof: continue
		if og.has(o[0]) and o[0] != "pulmao": continue
		og[o[0]] = int(og.get(o[0], 0)) + 1
		match str(o[0]):
			"cerebro": morte = morte or f > 0.18
			"coluna": morte = morte or f > 0.45; hem += 0.02 * k
			"coracao": hem += 0.135 * k
			"pulmao": hem += 0.036 * k
			"figado": hem += 0.016 * k
			"estomago": hem += 0.0065 * k
			"pescoco": hem += 0.036 * k; morte = morte or f > 0.95 and float(q.exp) > 0.4
	return {"prof": minf(prof, float(h.sai) - ini), "orgaos": og, "hemo": hem, "morte": morte, "forca": f, "osso": h.osso}

## O máximo que um projétil dessa munição pode ter feito nesses órgãos: a conta de ferimento() à queima-roupa, com tudo ao alcance. A folga de 3% na velocidade cobre a variação de um
## tiro para outro. É com isto que o anfitrião compara o que um amigo diz ter feito.
static func teto(a: Bicho, orgaos: Dictionary, mun: String) -> Dictionary:
	var l := []; var tem := {}
	for q: Dictionary in a.meta.organs: var n := str(q.n); tem[n] = int(tem.get(n, 0)) + 1; if tem[n] <= int(orgaos.get(n, 0)): l.append([n, 0.0, 0.0])
	return ferimento(a, {"t": 0.0, "sai": 0.0, "osso": "", "orgaos": l}, mun, float(Armas.MUN[mun].v0) * 1.03)

## Conta aos amigos agora. Morte, colheita e renascimento vêm direto aqui; ferida espera a vez em _avisos, junto com as outras do mesmo animal.
func _avisa(a: Bicho) -> void: _avisos[a.id] = [maxf(AVISO, _avisos.size() / AVISOS), false]; mudou.emit(a)

## Guarda uma ferida. Os bagos do mesmo tiro são uma só: a colheita conta feridas, e cada uma vale um tiro. Com `ate` ou mais na lista, qualquer uma soma na
## última do mesmo jogador com a mesma munição. Ficam os órgãos e a maior distância, que é o que a colheita e o sangue no chão usam.
static func _junta(l: Array, w: Dictionary, ate: int) -> void:
	var i := l.size() - 1; var cheia := l.size() >= ate
	while i >= 0 and (l[i].quem != w.quem or l[i].mun != w.mun or not cheia and (l[i].tiro != w.tiro or w.tiro == 0)): i -= 1
	if i < 0: l.append(w); return
	var v: Dictionary = l.pop_at(i); var o: Dictionary = v.o.duplicate(); o.merge(w.o); l.append({"o": o, "mun": w.mun, "dist": maxf(v.dist, w.dist), "quem": w.quem, "tiro": w.tiro})

## Abre lugar para mais um número de jogador. Quem sai e volta ganha outro: sem isto as listas crescem a cada entrada. O que era de quem já saiu passa ao 0,
## com o maior dano entre eles e não a soma, senão dois que saíram tirariam o animal de quem ficou e fez mais que cada um.
func _abre_lugar(a: Bicho) -> void:
	var sai := 0; var m := INF
	for j: int in a.danos: var v := float(a.danos[j]) + (1e6 if jogadores.has(j) else 0.0); if j != 0 and v < m: m = v; sai = j
	a.danos[0] = maxf(a.danos.get(0, 0.0), a.danos[sai]); a.danos.erase(sai); var dele := a.feridas.filter(func(w: Dictionary) -> bool: return w.quem == sai); a.feridas = a.feridas.filter(func(w: Dictionary) -> bool: return w.quem != sai)
	for w: Dictionary in dele: _junta(a.feridas, {"o": w.o, "mun": w.mun, "dist": w.dist, "quem": 0, "tiro": w.tiro}, BAGOS)

## Um amigo atirou chumbo. Cada bago dele que acertar vem depois, em uma mensagem que não diz de qual tiro é: quem descobre é _tiro_de().
func disparou(quem: int, mun: String, n: int) -> void:
	if not Armas.MUN[mun].has("bagos"): return
	var l: Array = disparos.get_or_add(quem, []); l.push_front([n, mun, Time.get_ticks_msec()]); if l.size() > 8: l.pop_back()

## Número do tiro de onde veio a ferida que um amigo mandou; 0 para bala, que já é uma ferida só. As mensagens chegam na ordem em que saíram, então o bago é
## do último tiro. Só de muito longe, quando ele voa por mais tempo que o ciclo da arma, pode ser de um anterior: vale o que chegou mais perto da hora em
## que o bago saiu do cano.
func _tiro_de(quem: int, mun: String, dist: float) -> int:
	var l: Array = disparos.get(quem, []).filter(func(q: Array) -> bool: return q[1] == mun); if l.is_empty(): return 0
	var voo := Balistica.demora(mun, dist); var saiu := Time.get_ticks_msec() - voo * 1000.0; var i := 0
	for k in range(1, mini(l.size(), int(voo / CICLO) + 1)): if absf(l[k][2] - saiu) < absf(l[i][2] - saiu): i = k
	return l[i][0]

## Aplica o ferimento (só no anfitrião). `tiro` é o número do disparo; de um amigo ele não vem.
func ferir(a: Bicho, r: Dictionary, mun: String, quem: int, de: Vector3, dist: float, tiro := 0) -> void:
	if a.morto() or a.sumido: return
	if tiro == 0: tiro = _tiro_de(quem, mun, dist)
	while not a.danos.has(quem) and a.danos.size() >= (FERIRAM if a.danos.has(0) else FERIRAM - 1): _abre_lugar(a)
	_junta(a.feridas, {"o": r.orgaos, "mun": mun, "dist": dist, "quem": quem, "tiro": tiro}, BAGOS); a.hemo += r.hemo; a.danos[quem] = float(a.danos.get(quem, 0.0)) + float(r.hemo) + (1.0 if r.morte else 0.0); a.dono = quem; a.ameaca = de; a.alerta = 1.6
	if a.t_ferido < 0.0: a.t_ferido = 0.0
	if r.morte: _morrer(a)
	else:
		if _avisos.has(a.id): _avisos[a.id][1] = true
		else: _avisos[a.id] = [0.0, true]
		if int(a.e.peri) >= 1 and a.pos.distance_to(de) < 75.0 and a.hemo < 0.09: _reagir(a, quem)
		else: fugir(a, de)
		for m: Bicho in bandos[a.bando].m: if m != a: m.ameaca = de

func _morrer(a: Bicho) -> void:
	var mx := 0.0
	for j: int in a.danos: if a.danos[j] > mx: mx = a.danos[j]; a.dono = j
	a.est = Bicho.MORTO; a.t_morte = 0.0; a.quer_vel = 0.0; a.vel = minf(a.vel, 4.5) * 0.55; a.clip = "dieL" if _r.randf() < 0.5 else "dieR"; caiu.emit(a); _avisa(a)

## Tira a carcaça do mapa e agenda um substituto.
func colher(i: int) -> void:
	var a := todos[i]; a.sumido = true; a.some(); a.renasce = 900.0 + _r.randf() * 700.0; _avisa(a)

func _renascer(a: Bicho) -> void:
	var b: Dictionary = bandos[a.bando]
	if perto(Vector3(b.pos.x, 0, b.pos.y)) < 480.0: a.renasce = 60.0; return
	a.ger += 1; a.ficha(_ficha(a)); _ancorar(a, b); a.pos = a.ancora; a.renasce = 0.0; _avisa(a)

# ------------------------------------------------------------------ rede
func _seguir(a: Bicho, dt: float) -> void:
	a.net_t += dt
	if a.est == Bicho.MORTO: a.t_morte += dt
	if a.net_t > 4.0 and a.est != Bicho.MORTO: return
	var alvo := a.net_pos + Vector3(sin(a.rumo), 0, cos(a.rumo)) * a.quer_vel * minf(a.net_t, 0.5); var dif := alvo - a.pos; dif.y = 0.0
	if dif.length() > 12.0: a.pos = alvo
	else: a.pos += dif * (1.0 - exp(-dt * 7.0))
	a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = lerp_angle(a.yaw, a.rumo, 1.0 - exp(-dt * 8.0)); a.vel = move_toward(a.vel, a.quer_vel, dt * 12.0)

## Retrato dos animais: 10 bytes cada, e a hora no fim. Os de perto vão sempre, os de longe em rodízio; parte < 0 manda todos.
func retrato(p: Vector3, parte: int) -> PackedByteArray:
	var o := PackedByteArray()
	for a in todos:
		if a.sumido: continue
		var d := Vector2(a.pos.x - p.x, a.pos.z - p.z).length()
		if parte >= 0 and (d > 700.0 and (a.id + parte) % 27 != 0 or d > 260.0 and d <= 700.0 and (a.id + parte) % 3 != 0): continue
		var k := o.size(); o.resize(k + 10); o.encode_u8(k, a.id); o.encode_s16(k + 1, int(a.pos.x * 15.9)); o.encode_s16(k + 3, int(a.pos.z * 15.9)); o.encode_u8(k + 5, int(fposmod(a.yaw, TAU) / TAU * 255.0)); o.encode_u8(k + 6, maxi(Bicho.CLIPS.find(a.clip), 0) | (a.est << 4)); o.encode_u8(k + 7, int(clampf(a.vel, 0.0, 25.0) * 10.0)); o.encode_u8(k + 8, int(clampf(a.sangue / float(a.e.vida), 0.0, 1.0) * 255.0)); o.encode_u8(k + 9, a.ger & 255)
	var fim := o.size(); o.resize(fim + 4); o.encode_u32(fim, int(_compasso.aqui * 1000.0)); return o

func aplicar_retrato(o: PackedByteArray) -> void:
	var idade := _compasso.idade(o.decode_u32(o.size() - 4)) if o.size() % 10 == 4 else 0.0
	for k in range(0, o.size() - 9, 10):
		var i := o.decode_u8(k)
		if i >= todos.size(): continue
		var a := todos[i]
		if a.sumido or (a.ger & 255) != o.decode_u8(k + 9): continue
		a.net_pos = Vector3(o.decode_s16(k + 1) / 15.9, 0, o.decode_s16(k + 3) / 15.9); a.rumo = o.decode_u8(k + 5) / 255.0 * TAU; var ce := o.decode_u8(k + 6); a.quer_vel = o.decode_u8(k + 7) * 0.1; a.sangue = o.decode_u8(k + 8) / 255.0 * float(a.e.vida)
		if a.net_t > 3.0 or a.net_pos.distance_to(Vector3(a.pos.x, 0, a.pos.z)) > 40.0: a.pos = a.net_pos; a.yaw = a.rumo
		a.net_t = idade
		if a.est != Bicho.MORTO:
			a.est = ce >> 4; var c: String = Bicho.CLIPS[mini(ce & 15, Bicho.CLIPS.size() - 1)]
			if c == "call" and a.clip != "call": ouviu.emit(a)
			a.clip = c

## Estado completo de um animal (morte, ferida, geração), para eventos confiáveis. As feridas vão em uma só, com todos os órgãos: fora do anfitrião
## elas só dizem a cor do sangue, e quem recebe (a 1.1.1 também) troca a lista inteira por esta. A lista completa vai uma vez, na colheita.
func evento(a: Bicho) -> Array:
	var fe := []; var o := {}
	for w: Dictionary in a.feridas: o.merge(w.o)
	if not a.feridas.is_empty(): var u: Dictionary = a.feridas[-1]; fe = [{"o": o, "mun": u.mun, "dist": u.dist, "quem": u.quem}]
	return [a.id, a.ger, a.est, a.sumido, a.pos, a.yaw, a.hemo, a.t_ferido, a.dono, a.clip, fe, a.danos]

func aplicar_evento(v: Array) -> void:
	var a := todos[int(v[0])]; var antes := a.est
	if a.ger != int(v[1]): a.some(); a.ger = int(v[1]); a.ficha(_ficha(a))
	a.hemo = v[6]; a.t_ferido = v[7]; a.dono = v[8]; a.feridas = v[10]; a.danos = v[11]; a.net_pos = v[4]; a.net_t = 0.0
	if v[3]: a.sumido = true; a.some(); return
	a.sumido = false
	if int(v[2]) == Bicho.MORTO:
		a.est = Bicho.MORTO; a.clip = v[9]; a.rumo = v[5]; a.quer_vel = 0.0; a.pos = v[4] if a.pos.distance_to(v[4]) > 6.0 else a.pos
		if antes != Bicho.MORTO: a.t_morte = 0.0; caiu.emit(a)
	elif antes == Bicho.MORTO: a.est = int(v[2]); a.pos = v[4]
