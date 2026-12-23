class_name Fauna
extends Node3D
## Todos os animais do mapa. O anfitrião pensa por eles; os outros jogadores recebem posição e estado.

signal caiu(b: Bicho)                         # morreu
signal ouviu(b: Bicho)                        # um animal chamou perto do jogador local
signal ataque(jogador: int, dano: float, b: Bicho)
signal mudou(b: Bicho)                        # morte, ferimento ou renascimento (para a rede)
const VER := 640.0
const LONGE := 780.0
const NADA := ["jacare", "capivara", "agua", "pantaneiro", "onca", "alce", "urso", "cervo"]
var land: Land
var flora: Flora
var ceu: Ceu
var semente := 1
var chefe := true                             # este computador simula
var todos: Array[Bicho] = []
var bandos: Array = []
var jogadores := {}                           # id -> {pos, vis, som, cheiro, chao, vivo, agua, nivel}
var meu_id := 1
var rastro: Node = null
var sorte := 0.0
var _na_tela: Array[Bicho] = []
var _k := 0
var _bt := 0.0
var _r := RandomNumberGenerator.new()

func setup(l: Land, fl: Flora, c: Ceu, s: int) -> void:
	land = l; flora = fl; ceu = c; semente = s; _r.randomize(); todos.clear(); bandos.clear(); var i := 0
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
		for a: Bicho in b.m:
			if a.sumido or a.morto(): continue
			_ancorar(a, b); a.pos = a.ancora; a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = _r.randf() * TAU; a.rumo = a.yaw; a.est = Bicho.CALMO; a.vel = 0.0; a.quer_vel = 0.0; a.alerta = 0.0; a.tem_destino = false; a.t_acao = _r.randf() * 6.0

func _seco(p: Vector2, sp: String) -> bool:
	var d := land.depth(p.x, p.y); return land.inside(p.x, p.y, 40.0) and (d < 0.25 or sp == "jacare" and d < 1.4 and d > -900.0) and land.slope(p.x, p.y) < 0.75

func _ancorar(a: Bicho, b: Dictionary) -> void:
	var raio := (2.5 + 2.1 * sqrt(float(b.n)) * (1.0 + a.alt)) * (1.6 if b.ativ == "come" else 1.0)
	for k in 14:
		var u := _r.randf() * TAU; var q: Vector2 = b.pos + Vector2(cos(u), sin(u)) * raio * sqrt(_r.randf()) * (1.0 + k * 0.25)
		if _seco(q, b.sp): a.ancora = Vector3(q.x, land.height(q.x, q.y), q.y); return
	a.ancora = Vector3(b.pos.x, land.height(b.pos.x, b.pos.y), b.pos.y)

func perto(p: Vector3) -> float:
	var m := INF
	for j: int in jogadores: m = minf(m, Vector2(jogadores[j].pos.x - p.x, jogadores[j].pos.z - p.z).length())
	return m

# ------------------------------------------------------------------ laço
func tick(dt: float, cam: Vector3) -> void:
	_k += 1
	if chefe: _bandos(dt)
	var n := todos.size()
	for i in n:
		var a := todos[i]
		if a.sumido:
			if chefe and a.renasce > 0.0: a.renasce -= dt; if a.renasce <= 0.0: _renascer(a)
			continue
		if chefe: _pensar(a, dt)
		else: _seguir(a, dt)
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
	a.est = e; a.t_est = 0.0; a.t_acao = 0.0; a.tem_destino = false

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
	if a.t_pensa <= 0.0: a.t_pensa = (0.18 if d < 250.0 else (0.4 if ativo else 2.5)) * _r.randf_range(0.85, 1.15); _decidir(a, a.t_pensa, d); if ativo or a.est != Bicho.CALMO: _desviar(a)
	# movimento
	var ac := a.vel_de("run") * (1.6 if a.est in [Bicho.FUGA, Bicho.ATAQUE] else 0.6); a.vel = move_toward(a.vel, a.quer_vel, ac * dt); var gira := lerpf(2.2, 1.3, clampf(a.alt - 0.5, 0.0, 1.0)) * (2.0 if a.vel > 2.0 else 1.0); var df := wrapf(a.rumo - a.yaw, -PI, PI)
	if a.vel > 0.05 or absf(df) > 0.5 and a.est in [Bicho.ATENTO, Bicho.ATAQUE, Bicho.CHAMADO]: a.yaw += clampf(df, -gira * dt, gira * dt)
	if a.vel > 0.02:
		var p := a.pos + a.frente() * a.vel * dt
		if land.inside(p.x, p.z, 30.0): a.pos = p
		else: a.rumo = atan2(-a.pos.x, -a.pos.z); a.pos = a.pos.lerp(Vector3(0, 0, 0), 0.0002)
		a.pos.y = land.height(a.pos.x, a.pos.z)
	_clip(a)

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
	var j := _sentir(a, dt) if d < 430.0 else 0; var b: Dictionary = bandos[a.bando]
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
			elif a.t_est > 6.0 and a.alerta > 0.6: _est(a, Bicho.SAINDO)
		Bicho.SAINDO:
			if a.alerta >= 1.0: _reagir(a, j); return
			var f := a.pos - a.ameaca; a.rumo = atan2(f.x, f.z) + sin(a.id * 1.7) * 0.4; a.quer_vel = a.vel_de("trot") * 0.7
			if a.t_est > 16.0: a.alerta = 0.1; _est(a, Bicho.CALMO); _novo_centro(b, a.pos)
		Bicho.FUGA:
			var dist := Vector2(a.pos.x - a.ameaca.x, a.pos.z - a.ameaca.z).length(); var fim := float(a.e.foge) * 2.2 + 110.0
			if a.ferido(): fim *= 0.75 if a.sangue > 0.5 * float(a.e.vida) else 0.5
			if a.f.sp in ["jacare", "capivara"] and land.depth(a.pos.x, a.pos.z) > 1.0: fim = 30.0
			var fol := clampf(a.sangue / float(a.e.vida) * 1.25, 0.35, 1.0); a.quer_vel = a.vel_de("run") * fol * (1.0 if dist < fim * 0.7 else 0.5)
			if a.t_est > 0.6 and _r.randf() < dt * 0.25: a.destino = Vector3(_r.randf_range(-0.5, 0.5), 0, 0)
			var f := a.pos - a.ameaca; a.rumo = atan2(f.x, f.z) + (a.destino.x if a.t_est > 0.6 else 0.0)
			if a.f.sp in ["jacare", "capivara"]:
				var z: Vector2 = b.bebe; if Vector2(a.pos.x, a.pos.z).distance_to(z) > 6.0 and land.depth(a.pos.x, a.pos.z) < 0.6: a.rumo = atan2(z.x - a.pos.x, z.y - a.pos.z)
			if dist > fim and a.t_est > 5.0 or a.t_est > 60.0:
				a.alerta = 0.35 if not a.ferido() else 0.5; _est(a, Bicho.CALMO); a.t_acao = 6.0; a.clip = "alert"; a.quer_vel = 0.0; _novo_centro(b, a.pos)
		Bicho.ESPREITA, Bicho.ATAQUE: _atacar(a, dt)

func _novo_centro(b: Dictionary, p: Vector3) -> void:
	b.pos = Vector2(p.x, p.z); b.susto = 150.0
	for m: Bicho in b.m: if not m.morto() and not m.sumido: _ancorar(m, b)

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
		if m == a or m.pos.distance_to(a.pos) < 75.0: m.ameaca = de; m.alerta = 1.2; _est(m, Bicho.FUGA); m.destino = Vector3(_r.randf_range(-0.25, 0.25), 0, 0)

func _atacar(a: Bicho, dt: float) -> void:
	var q: Dictionary = jogadores.get(a.presa, {})
	if q.is_empty() or not q.vivo or q.get("carro", false): a.ameaca = a.pos - a.frente(); _est(a, Bicho.SAINDO); a.alerta = 0.3; return
	var v: Vector3 = q.pos - a.pos; var dist := Vector2(v.x, v.z).length(); a.ameaca = q.pos; a.rumo = atan2(v.x, v.z); var agua := land.depth(q.pos.x, q.pos.z)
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
	if desiste: a.ameaca = q.pos; _est(a, Bicho.FUGA)
	if dt < 0.0: pass

# ------------------------------------------------------------------ rotina calma
func _rotina(a: Bicho, b: Dictionary, dt: float, d: float) -> void:
	var v := Vector2(a.ancora.x - a.pos.x, a.ancora.z - a.pos.z); var l := v.length(); var andar := a.vel_de("walk"); a.t_acao -= dt
	if d > 720.0:                 # longe: vai direto para a âncora
		if l > 3.0: a.pos += Vector3(v.x, 0, v.y) / l * minf(l, maxf(4.0, l * 0.12) * dt); a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = atan2(v.x, v.y)
		a.vel = 0.0; a.quer_vel = 0.0; return
	if a.tem_destino:
		var w := Vector2(a.destino.x - a.pos.x, a.destino.z - a.pos.z); a.rumo = atan2(w.x, w.y); a.quer_vel = andar * (0.95 if a.f.sp != "lebre" else 1.6)
		if w.length() < 1.2 + a.alt * 0.5 or a.t_acao < -14.0: a.tem_destino = false; a.quer_vel = 0.0; a.t_acao = 0.0
		return
	if l > 14.0 + a.alt * 6.0: a.rumo = atan2(v.x, v.y); a.quer_vel = andar if l < 45.0 else a.vel_de("trot"); a.t_acao = 0.0; return
	if a.t_acao > 0.0: a.quer_vel = 0.0; return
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
			else: a.destino = Vector3(b.bebe.x + _r.randf_range(-7, 7), 0, b.bebe.y + _r.randf_range(-7, 7)); a.tem_destino = land.depth(a.destino.x, a.destino.z) < 0.3 or a.f.sp in NADA; a.t_acao = 0.0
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

## Desvia de água funda, barranco e tronco.
func _desviar(a: Bicho) -> void:
	if a.quer_vel < 0.05: return
	var al := 3.0 + a.vel * 0.9; var tr: Array = flora.trunks(a.pos, al + 2.0) if perto(a.pos) < 260.0 else []; var melhor := INF; var mr := a.rumo; var pode: bool = a.f.sp in NADA or a.est == Bicho.FUGA and a.alt > 0.6
	for g: float in [0.0, 0.42, -0.42, 0.85, -0.85, 1.4, -1.4, 2.1, -2.1]:
		var r := a.rumo + g; var dv := Vector3(sin(r), 0, cos(r)); var c := absf(g) * 1.1
		for s: float in [0.5, 1.0]:
			var p := a.pos + dv * al * s; var pf := land.depth(p.x, p.z)
			if pf > (0.35 if not pode else 2.2): c += 6.0 if not pode else 1.2
			var inc := (land.height(p.x, p.z) - a.pos.y) / (al * s); c += maxf(absf(inc) - 0.45, 0.0) * 9.0
			if not land.inside(p.x, p.z, 45.0): c += 20.0
		for t: Array in tr:
			var v: Vector3 = t[0] - a.pos; var f := v.x * dv.x + v.z * dv.z
			if f > 0.0 and f < al + 1.0 and absf(v.x * dv.z - v.z * dv.x) < float(t[2]) + 0.35 * a.alt + 0.2: c += 4.0 * (1.0 - f / (al + 2.0)) + 1.0
		if c < melhor: melhor = c; mr = r
	a.rumo = mr

# ------------------------------------------------------------------ tiro e morte
## Primeiro animal no caminho do projétil neste passo.
func raio(a: Vector3, b: Vector3) -> Dictionary:
	var m := {}; var dir := b - a; var L := dir.length(); var u := dir / maxf(L, 0.0001)
	for q in _na_tela:
		if not q.no: continue
		var c := q.centro() - a; var t := clampf(c.dot(u), 0.0, L); var rr := 2.3 * q.alt if q.f.sp != "jacare" else 6.0 * q.alt
		if (a + u * t).distance_to(q.centro()) > rr: continue
		var h := q.raio(a, b)
		if not h.is_empty() and (m.is_empty() or h.t < m.t): h.b = q; m = h
	return m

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

## Aplica o ferimento (só no anfitrião).
func ferir(a: Bicho, r: Dictionary, mun: String, quem: int, de: Vector3, dist: float) -> void:
	if a.morto() or a.sumido: return
	a.feridas.append({"o": r.orgaos, "mun": mun, "dist": dist, "quem": quem}); a.hemo += r.hemo; a.danos[quem] = float(a.danos.get(quem, 0.0)) + float(r.hemo) + (1.0 if r.morte else 0.0); a.dono = quem; a.ameaca = de; a.alerta = 1.6
	if a.t_ferido < 0.0: a.t_ferido = 0.0
	if r.morte: _morrer(a)
	else:
		mudou.emit(a)
		if int(a.e.peri) >= 1 and a.pos.distance_to(de) < 75.0 and a.hemo < 0.09: _reagir(a, quem)
		else: fugir(a, de)
		for m: Bicho in bandos[a.bando].m: if m != a: m.ameaca = de

func _morrer(a: Bicho) -> void:
	var mx := 0.0
	for j: int in a.danos: if a.danos[j] > mx: mx = a.danos[j]; a.dono = j
	a.est = Bicho.MORTO; a.t_morte = 0.0; a.quer_vel = 0.0; a.vel = minf(a.vel, 4.5) * 0.55; a.clip = "dieL" if _r.randf() < 0.5 else "dieR"; caiu.emit(a); mudou.emit(a)

## Tira a carcaça do mapa e agenda um substituto.
func colher(i: int) -> void:
	var a := todos[i]; a.sumido = true; a.some(); a.renasce = 900.0 + _r.randf() * 700.0; mudou.emit(a)

func _renascer(a: Bicho) -> void:
	var b: Dictionary = bandos[a.bando]
	if perto(Vector3(b.pos.x, 0, b.pos.y)) < 480.0: a.renasce = 60.0; return
	a.ger += 1; a.ficha(_ficha(a)); _ancorar(a, b); a.pos = a.ancora; a.renasce = 0.0; mudou.emit(a)

# ------------------------------------------------------------------ rede
func _seguir(a: Bicho, dt: float) -> void:
	a.net_t += dt
	if a.est == Bicho.MORTO: a.t_morte += dt
	if a.net_t > 4.0 and a.est != Bicho.MORTO: return
	var alvo := a.net_pos + Vector3(sin(a.rumo), 0, cos(a.rumo)) * a.quer_vel * minf(a.net_t, 0.5); var dif := alvo - a.pos; dif.y = 0.0
	if dif.length() > 12.0: a.pos = alvo
	else: a.pos += dif * (1.0 - exp(-dt * 7.0))
	a.pos.y = land.height(a.pos.x, a.pos.z); a.yaw = lerp_angle(a.yaw, a.rumo, 1.0 - exp(-dt * 8.0)); a.vel = move_toward(a.vel, a.quer_vel, dt * 12.0)

## Retrato dos animais: 10 bytes cada. Os de perto vão sempre, os de longe em rodízio; parte < 0 manda todos.
func retrato(p: Vector3, parte: int) -> PackedByteArray:
	var o := PackedByteArray()
	for a in todos:
		if a.sumido: continue
		var d := Vector2(a.pos.x - p.x, a.pos.z - p.z).length()
		if parte >= 0 and (d > 700.0 and (a.id + parte) % 27 != 0 or d > 260.0 and d <= 700.0 and (a.id + parte) % 3 != 0): continue
		var k := o.size(); o.resize(k + 10); o.encode_u8(k, a.id); o.encode_s16(k + 1, int(a.pos.x * 15.9)); o.encode_s16(k + 3, int(a.pos.z * 15.9)); o.encode_u8(k + 5, int(fposmod(a.yaw, TAU) / TAU * 255.0)); o.encode_u8(k + 6, maxi(Bicho.CLIPS.find(a.clip), 0) | (a.est << 4)); o.encode_u8(k + 7, int(clampf(a.vel, 0.0, 25.0) * 10.0)); o.encode_u8(k + 8, int(clampf(a.sangue / float(a.e.vida), 0.0, 1.0) * 255.0)); o.encode_u8(k + 9, a.ger & 255)
	return o

func aplicar_retrato(o: PackedByteArray) -> void:
	for k in range(0, o.size() - 9, 10):
		var i := o.decode_u8(k)
		if i >= todos.size(): continue
		var a := todos[i]
		if a.sumido or (a.ger & 255) != o.decode_u8(k + 9): continue
		a.net_pos = Vector3(o.decode_s16(k + 1) / 15.9, 0, o.decode_s16(k + 3) / 15.9); a.rumo = o.decode_u8(k + 5) / 255.0 * TAU; var ce := o.decode_u8(k + 6); a.quer_vel = o.decode_u8(k + 7) * 0.1; a.sangue = o.decode_u8(k + 8) / 255.0 * float(a.e.vida)
		if a.net_t > 3.0 or a.net_pos.distance_to(Vector3(a.pos.x, 0, a.pos.z)) > 40.0: a.pos = a.net_pos; a.yaw = a.rumo
		a.net_t = 0.0
		if a.est != Bicho.MORTO:
			a.est = ce >> 4; var c: String = Bicho.CLIPS[mini(ce & 15, Bicho.CLIPS.size() - 1)]
			if c == "call" and a.clip != "call": ouviu.emit(a)
			a.clip = c

## Estado completo de um animal (morte, ferida, geração), para eventos confiáveis.
func evento(a: Bicho) -> Array: return [a.id, a.ger, a.est, a.sumido, a.pos, a.yaw, a.hemo, a.t_ferido, a.dono, a.clip, a.feridas, a.danos]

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
