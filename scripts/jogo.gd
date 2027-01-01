class_name Jogo
extends Node3D
## Uma caçada: monta o mapa, faz o tempo passar e liga jogador, animais, lugares, veículos e amigos.

signal carregando(t: float, texto: String)
const HORA := 120.0                  # segundos reais por hora de jogo
const CLIMAS := {
	"serra": {"limpo": 30, "nuvens": 30, "nublado": 16, "neblina": 8, "chuva": 12, "temporal": 4},
	"pantanal": {"limpo": 28, "nuvens": 30, "nublado": 12, "neblina": 7, "chuva": 14, "temporal": 9},
	"savana": {"limpo": 42, "nuvens": 34, "nublado": 10, "neblina": 2, "chuva": 7, "temporal": 5},
}
var bioma := "serra"
var semente := 1
var meu_id := 1
var chefe := true
var land: Land
var flora: Flora
var relva: Relva
var ceu: Ceu
var fauna: Fauna
var rastro: Rastro
var fx: Efeitos
var bal: Balistica
var lugares: Lugares
var eu: Cacador
var hud: Hud
var telas: Telas
var bonecos := {}                    # id -> Boneco
var veiculos := {}                   # id -> Veiculo
var pronto := false
var foto := false
var livre: bool: get = _livre
var marcados := {}                   # animal -> {t: segundos que faltam, dist, visto}
var alvo_tiro := {}                  # último animal atingido: {p, t, sp, id, ger}
var _certos := {}                    # meus disparos desta caçada que já contaram em "Tiros certos"
var acao := {}                       # o que dá para fazer agora com E
var clima_t := 300.0
var _acao_t := 0.0
var _obs := {}
var _net := [0.0, 0.0, 0.0, 0.0]
var _parte := 0
var _colhendo := -1
var _foco := false
var _foto_f := 55.0
var _foto_t := 0.0
var _viagem := false
var _escada: Tween                 # subindo ou descendo de uma torre
var _tq := 0.0
var _tex_t := 0.0
var _grito_t := {}

func _livre() -> bool: return anda and not foto
## Pode se mover e dirigir: também com a câmera fotográfica na mão.
var anda: bool: get = _anda
func _anda() -> bool: return pronto and not _viagem and telas.aberta == "" and Engine.get_process_frames() - telas.fechou > 1 and not hud.conversando

# ------------------------------------------------------------------ montagem
func _passo(t: float, s: String) -> void:
	carregando.emit(t, s)
	for i in 2: await get_tree().process_frame

func carregar(b: String, s: int, hora: float, clima: String, h: Hud, t: Telas) -> void:
	bioma = b; semente = s; hud = h; telas = t; chefe = Rede.sou_chefe(); meu_id = Rede.id(); var p := Cfg.preset()
	TexLeve.ligado = true; await _passo(0.02, "Lendo o relevo"); land = Land.new(); land.name = "land"; add_child(land); land.load_data(b)
	await _passo(0.12, "Moldando a terra e a água"); land.build(); land.ground.base = p.relevo; land.sea.base = p.relevo * 0.8; land.ground_mat.set_shader_parameter("rico", p.rico); AnimalLib.pelagem(p.pelo)
	await _passo(0.24, "Plantando a mata"); flora = Flora.new(); flora.name = "flora"; flora.tree_near = p.arvore; flora.density = p.planta; add_child(flora); flora.setup(land); flora.alcance()
	await _passo(0.44, "Semeando a relva"); relva = Relva.new(); relva.name = "relva"; add_child(relva); relva.setup(land, p)
	await _passo(0.52, "Abrindo o céu"); ceu = Ceu.new(); ceu.name = "ceu"; ceu.bioma = b; ceu.land = land; add_child(ceu); ceu.quality(p); ceu.hora = hora; ceu.vento_dir = fposmod(s * 0.37, TAU); ceu.set_clima(clima, true)
	await _passo(0.58, "Erguendo a sede e os postos"); fx = Efeitos.new(); fx.name = "fx"; fx.land = land; fx.ceu = ceu; add_child(fx); lugares = Lugares.new(); lugares.name = "lugares"; add_child(lugares); lugares.setup(land, ceu)
	await _passo(0.72, "Soltando os bichos"); fauna = Fauna.new(); fauna.name = "fauna"; add_child(fauna); fauna.chefe = chefe; fauna.meu_id = meu_id; fauna.sorte = 0.12 * Perfil.hab("sorte") if chefe else Rede.sorte; fauna.setup(land, flora, ceu, s); fauna.caiu.connect(_caiu); fauna.ouviu.connect(_ouviu); fauna.ataque.connect(_ataque); fauna.mudou.connect(_mudou); bal = Balistica.new(); bal.name = "bal"; add_child(bal); bal.setup(land, flora, ceu, fauna, fx); bal.acertou.connect(_acertou); bal.impacto.connect(_impacto)
	await _passo(0.80, "Seguindo os rastros"); rastro = Rastro.new(); rastro.name = "rastro"; add_child(rastro); rastro.setup(land, ceu, fauna); fauna.rastro = rastro; rastro.alcance = 34.0 + 9.0 * Perfil.hab("rastro")
	await _passo(0.86, "Preparando a mochila"); eu = Cacador.new(); eu.name = "eu"; add_child(eu); eu.setup(self); eu.desmaiou.connect(_desmaiou); eu.machucou.connect(func(d: float, de: Vector3) -> void: hud.dano(d, de)); var so: Dictionary = lugares.site_de(str(Perfil.mapa(b).get("ultimo", "sede"))); eu.colocar(so.nasce); ceu.trovao.connect(func(d: float) -> void: Som.trovao(d)); var cam: Vector3 = so.nasce.origin + Vector3(0, 1.66, 0)
	if not Perfil.d.veic.is_empty(): _meu_veiculo(str(Perfil.mapa(b).get("veic", Perfil.d.veic[0])), so)
	await _passo(0.90, "Chegando ao lugar"); eu.cam.global_position = cam; eu.cam.make_current(); _mundo(0.016, cam, true); fauna.jogadores[meu_id] = eu.retrato(); fauna.mostrar_tudo(cam); flora.solids(cam); Contratos.repor(b); fx.aquecer(cam + eu.frente() * 6.0 - Vector3(0, 0.6, 0)); Cfg.changed.connect(_opcoes); Rede.ligar(self); await _passo(0.97, "Aquecendo")
	for i in 4: _mundo(0.016, cam, false); await get_tree().process_frame
	pronto = true; hud.ligar(self); carregando.emit(1.0, "Pronto"); Som.ligar(self)

func _opcoes() -> void:
	if not land: return
	var p := Cfg.preset(); land.ground.base = p.relevo; land.sea.base = p.relevo * 0.8; land.ground_mat.set_shader_parameter("rico", p.rico); AnimalLib.pelagem(p.pelo); flora.tree_near = p.arvore; flora.density = p.planta; flora.alcance(); flora.refocus(Vector3.ZERO, 0.0); relva.setup(land, p); ceu.quality(p)

func _mundo(dt: float, cam: Vector3, tudo: bool) -> void:
	if tudo: ceu._acc = 9.0
	ceu.tick(dt, cam); land.water_mat.set_shader_parameter("tempo", ceu.tempo); land.ground.update(cam, tudo); land.sea.update(cam, tudo); flora.update(cam, tudo); relva.update(cam); RenderingServer.global_shader_parameter_set("player_pos", eu.global_position if not eu.veic else eu.veic.global_position); lugares.tick(dt, cam); _texturas(dt, tudo)

## Diz a TexLeve quantos pixels da tela cobrem um metro de cada modelo grande, cinco vezes por segundo. Conta o modelo 10 m mais perto do que está,
## para a textura inteira chegar antes de fazer falta. Luneta e binóculo aproximam só o que está na mira; nos animais vale sempre o maior zoom que o
## caçador tem na mão, para o bicho já estar inteiro quando a luneta sobe, e com pelo em camadas (que mede a textura) ele é sempre inteiro.
func _texturas(dt: float, agora: bool) -> void:
	_tex_t -= dt
	if _tex_t > 0.0 and not agora: return
	_tex_t = 0.2; var c := get_viewport().get_camera_3d(); if not c: return
	var alt := float(get_window().size.y) * 0.5; var solto := alt / tan(deg_to_rad(Cfg.fov) * 0.5); var mira := alt / tan(deg_to_rad(c.fov) * 0.5); var o := c.global_position; var f := -c.global_basis.z
	var ve := func(p: Vector3, r: float) -> float:
		var d := o.distance_to(p); var na_mira := mira > solto and (d < r or f.angle_to(p - o) < deg_to_rad(c.fov) + atan(r / d)); return (mira if na_mira else solto) / maxf(d - r - 10.0, 0.5)
	for g: Array in lugares.grandes: TexLeve.avisa(g[0], ve.call(g[2], g[3]) * g[4])
	for v: Veiculo in veiculos.values(): TexLeve.avisa(v.modelo, ve.call(v.global_position, 2.0))
	for b: Boneco in bonecos.values(): TexLeve.avisa("cacador", ve.call(b.global_position, 1.0))
	var z := maxf(mira, solto * maxf(8.0, Armas.LUNETAS[eu.luneta].z[-1] if eu.luneta != "" else 1.0))
	for a in fauna.todos:
		if not a.sumido: var d := o.distance_to(a.pos) - a.meio; TexLeve.avisa(a.modelo, INF if d < AnimalLib.PELO_ATE + 2.0 else z * a.alt / (d - 10.0))
	TexLeve.anda(agora)

# ------------------------------------------------------------------ laço
func _process(dt: float) -> void:
	if not pronto: return
	if livre and get_window().has_focus() and Cfg.vigia(dt): aviso("Imagem ajustada", "Qualidade %s com resolução interna em %d%%, para o jogo rodar mais leve. Dá para mudar em Opções." % [Cfg.preset().name, roundi(Cfg.SCALES[Cfg.scale] * 100.0)])
	var cam := eu.cam.global_position; ceu.hora = fposmod(ceu.hora + dt / HORA, 24.0); Perfil.d.stats.tempo = float(Perfil.d.stats.tempo) + dt
	if chefe: _clima(dt)
	ceu.ganho = move_toward(ceu.ganho, 9.0 if eu.noturna() and ceu.dia < 0.5 else 1.0, dt * 40.0); fauna.jogadores[meu_id] = eu.retrato(); _mundo(dt, cam, false); fauna.tick(dt, cam); _luneta(); _observar(dt)
	if foto: _modo_foto(dt)
	_acao_t -= dt
	if _acao_t <= 0.0: _acao_t = 0.12; acao = _ver_acao() if livre and eu.vivo else {}; hud.acao(acao)
	if livre and eu.vivo:
		if Input.is_action_just_pressed("usar"): usar()
		elif Input.is_action_just_pressed("mapa"): telas.abrir("mapa")
		elif Input.is_action_just_pressed("diario"): telas.abrir("diario")
		elif Input.is_action_just_pressed("pausar"): telas.abrir("pausa")
		elif Input.is_action_just_pressed("foto"): _entrar_foto()
		elif Input.is_action_just_pressed("conversar") and Rede.online: hud.abrir_conversa()
	if not alvo_tiro.is_empty(): alvo_tiro.t = float(alvo_tiro.t) - dt; if alvo_tiro.t <= 0.0: alvo_tiro = {}
	_descobrir(dt); _rede(dt)

func _physics_process(_dt: float) -> void:
	if not pronto: return
	flora.solids(eu.global_position)

func _clima(dt: float) -> void:
	ceu.vento_dir = fposmod(ceu.vento_dir + (sin(ceu.tempo * 0.011) + sin(ceu.tempo * 0.0047 + 2.0)) * 0.0035 * dt, TAU); clima_t -= dt
	if clima_t > 0.0: return
	clima_t = randf_range(330.0, 840.0); var w: Dictionary = CLIMAS[bioma].duplicate(); var h := ceu.hora
	if h > 4.0 and h < 8.0: w.neblina = int(w.neblina) * 3
	else: w.neblina = 1
	if ceu.clima in ["nublado", "chuva"]: w.temporal = int(w.temporal) * 3; w.chuva = int(w.chuva) * 2
	elif ceu.clima == "limpo": w.temporal = 0; w.chuva = int(w.chuva) / 2
	var s := 0; for k: String in w: s += int(w[k])
	var r := randi() % maxi(s, 1)
	for k: String in w: r -= int(w[k]); if r < 0: mudar_clima(k); return

func mudar_clima(k: String) -> void: ceu.set_clima(k); if Rede.online and chefe: Rede.tempo.rpc(ceu.hora, ceu.clima, ceu.vento_dir)

func _luneta() -> void:
	var z := eu.zoom() if eu.na_luneta() else (8.0 if eu.bino else 1.0); var on := z > 1.9
	if on:
		_tq -= 1.0
		if not _foco or _tq <= 0.0: _tq = 14.0; flora.refocus(eu.dir_mira(), minf(flora.tree_near * (0.8 + z * 0.25), 300.0)); land.ground.base = float(Cfg.preset().relevo) * clampf(0.7 + z * 0.35, 1.0, 3.0)
	elif _foco: flora.refocus(Vector3.ZERO, 0.0); land.ground.base = Cfg.preset().relevo; _tq = 0.0
	_foco = on

## Animais observados pelo binóculo ou pela luneta ficam marcados.
func _observar(dt: float) -> void:
	for i: int in marcados.keys(): marcados[i].t = float(marcados[i].t) - dt; if marcados[i].t <= 0.0 or fauna.todos[i].sumido: marcados.erase(i)
	if not (eu.bino or eu.na_luneta()): _obs.clear(); return
	var o := eu.cam.global_position; var f := eu.dir_mira(); var lim := deg_to_rad(eu.cam.fov) * 0.10; var best: Bicho = null; var ba := lim
	for a in fauna.todos:
		if a.sumido or not a.no: continue
		var v := a.centro() - o; var d := v.length()
		if d > 620.0: continue
		var an := maxf(v.normalized().angle_to(f) - a.alt * 0.6 / d, 0.0)
		if an < ba: ba = an; best = a
	if not best: _obs.clear(); return
	var i := best.id; _obs[i] = float(_obs.get(i, 0.0)) + dt
	for k: int in _obs.keys(): if k != i: _obs.erase(k)
	if _obs[i] < 0.35: return
	if marcados.has(i):
		if marcados[i].t < 170.0: marcados[i].t = 180.0
		return
	if _obs[i] > 0.36 and fmod(_obs[i], 0.3) > dt * 1.5: return
	if not _a_vista(o, best.centro() + Vector3(0, best.alt * 0.1, 0)): return
	if best.morto(): return
	marcados[i] = {"t": 180.0}; Som.tocar("marca", -12.0); if not _avistados.has(i): _avistados[i] = true; Perfil.ganhar_xp(4, "Animal avistado", "olho")
	var q := Perfil.diario(best.f.sp); if int(q.get("visto", 0)) < 2: q.visto = 2; Perfil.ganhar_xp(15, "Espécie nova no diário", "livro"); aviso("Nova espécie no diário", Species.D[best.f.sp].nome); Conquistas.checar()

var _avistados := {}               # bichos que já deram ponto nesta saída
func _a_vista(a: Vector3, b: Vector3) -> bool: return land.ray(a, b, 3.0) == INF and flora.ray(a, b).is_empty()

func _descobrir(dt: float) -> void:
	_net[3] = float(_net[3]) - dt
	if _net[3] > 0.0: return
	_net[3] = 1.0; var p := eu.global_position; var m := Perfil.mapa(bioma)
	for s: Dictionary in lugares.sites:
		if not s.n in m.postos and (s.p as Vector3).distance_to(p) < 42.0: m.postos.append(s.n); Perfil.sujar(); Som.tocar("descoberta", -3.0); aviso("Posto descoberto: " + str(s.nome), "Agora dá para comprar, descansar e viajar para cá.", Color(1, 0.86, 0.5)); Perfil.ganhar_xp(80, "Posto descoberto", "casa"); Contratos.evento(bioma, "posto", {}); Conquistas.checar()

# ------------------------------------------------------------------ tiros, ferimentos e quedas
func barulho_tiro(p: Vector3, alc: float) -> void: if chefe: fauna.barulho(p, alc, meu_id)

func rede_tiro(o: Vector3, dir: Vector3, mun: String, arma: String, sem: int, forca: float, disp: float, abafa: bool) -> void:
	if Rede.online: Rede.tiro.rpc(o, dir, mun, arma, sem, forca, disp, abafa)

## Tiro de outro jogador: desenha, faz barulho e (no anfitrião) assusta os bichos.
func tiro_de(id: int, o: Vector3, dir: Vector3, mun: String, arma: String, sem: int, forca: float, disp: float, abafa: bool) -> void:
	var n := bal.disparar(o, dir, mun, id, false, disp, sem, forca); var q: Dictionary = Armas.ARMAS[arma]; var p := o
	if bonecos.has(id): p = bonecos[id].boca()
	if q.tipo != "arco": fx.tiro(p, dir, 1.0)
	Som.tiro(arma, abafa, o, false); if chefe: fauna.disparou(id, mun, n); fauna.barulho(o, float(q.som) * (0.5 if abafa else 1.0), id)

func _acertou(q: Dictionary) -> void:
	var b: Bicho = q.b; var r: Dictionary = q.r; alvo_tiro = {"p": q.p, "t": 600.0, "sp": b.f.sp, "id": b.id, "ger": b.ger}; rastro.seguindo = b.id
	if not _certos.has(q.tiro): _certos[q.tiro] = true; Perfil.d.stats.acertos = int(Perfil.d.stats.acertos) + 1      # os bagos chegam aos poucos, misturados com os do disparo seguinte, e um tiro pode ferir dois animais
	var o: Dictionary = r.orgaos; hud.acerto(b, float(q.dist), not o.is_empty()); Som.tocar_em("carne", q.p, 0.0, 180.0)
	if chefe: fauna.ferir(b, r, q.mun, meu_id, eu.global_position, q.dist, q.tiro)
	else: Rede.feriu.rpc_id(1, b.id, b.ger, {"orgaos": o, "hemo": r.hemo, "morte": r.morte}, q.mun, float(q.dist), eu.global_position)

func _impacto(tipo: String, p: Vector3) -> void: Som.impacto(tipo, p, eu.cam.global_position)

func _caiu(b: Bicho) -> void:
	var d := b.pos.distance_to(eu.global_position); Som.tocar_em("queda", b.pos, clampf(linear_to_db(b.alt), -14.0, 4.0), 120.0)
	if b.danos.has(meu_id) and d < 260.0: hud.caiu(b)

func _ouviu(b: Bicho) -> void:
	if b.sumido or not eu: return
	var d := b.pos.distance_to(eu.global_position); var t := Time.get_ticks_msec()
	if d < 480.0 and t - int(_grito_t.get(b.id, -9999)) > 5000: _grito_t[b.id] = t; Som.bicho(b, "chama"); if d < 230.0: hud.ouviu(b)

func _ataque(j: int, dano: float, b: Bicho) -> void:
	if j == meu_id: levou(dano, b.pos, b.f.sp)
	elif Rede.online: Rede.golpe.rpc_id(j, dano, b.pos, b.f.sp)
	Som.bicho(b, "ataca")

func levou(dano: float, p: Vector3, sp: String) -> void:
	if eu.veic or not eu.vivo or p.distance_to(eu.global_position) > 9.0: return
	if eu.na_torre: return
	eu.levar(dano, p, Species.D[sp].nome.to_lower())

func _mudou(b: Bicho) -> void: if Rede.online and chefe: Rede.bicho_evento.rpc(fauna.evento(b))

# ------------------------------------------------------------------ usar (tecla E)
func _ver_acao() -> Dictionary:
	var p := eu.global_position
	if eu.veic: return {"tipo": "sair", "txt": "Sair", "calado": true}
	if eu.preso: return {}
	var f := bal.flecha_perto(p); if not eu.nadando and not f.is_empty(): return {"tipo": "flecha", "txt": "Pegar a flecha", "f": f}
	var o := eu.cam.global_position; var dir := eu.dir_mira(); var best: Bicho = null; var bd := INF
	for a in fauna.todos:
		if not a.morto() or a.sumido: continue
		var d := Vector2(a.pos.x - p.x, a.pos.z - p.z).length() - a.alt * (0.9 if a.f.sp != "jacare" else 3.0)
		if d < 1.7 and d < bd: bd = d; best = a
	if best: return {"tipo": "colher", "txt": "Recolher %s" % Species.nome(best.f).to_lower(), "b": best}
	if eu.nadando: return {}      # dentro da água funda só dá para recolher o animal que morreu nela
	for k: int in veiculos:
		var v: Veiculo = veiculos[k]; var l := v.global_transform.affine_inverse() * (p + Vector3(0, 0.6, 0)); var mx := 1.45 if v.modelo == "quadriciclo" else 1.75; var mz := 1.7 if v.modelo == "quadriciclo" else 2.5
		if v.virado > 1.0:      # tombado de qualquer jeito: vale a distância, não o lado dele
			if v.global_position.distance_to(p) < mz + 0.9: return {"tipo": "desvira", "txt": "Desvirar", "v": v}
			continue
		if absf(l.x) < mx and absf(l.z) < mz and absf(l.y) < 2.4:
			var b := v.banco_livre(l.x < 0.35 or v.modelo == "quadriciclo" or not v.ocupa.has(0) and v.bancos() == 2); if b == -1: b = v.banco_livre()
			if b >= 0: return {"tipo": "entrar", "txt": ("Dirigir o " if b == 0 else "Ir de carona no ") + str(Armas.VEICULOS[v.modelo].nome).to_lower(), "v": v, "b": b}
	var q := lugares.perto(p, o, dir)
	match str(q.get("tipo", "")):
		"uso": return {"tipo": "uso", "txt": {"dormir": "Dormir", "loja": "Abrir a loja", "equipar": "Abrir o baú", "viajar": "Ver o mapa de viagem", "contratos": "Ler os contratos"}[q.u.aba], "u": q.u}
		"posto": return {"tipo": "posto", "txt": "%s: loja e serviços" % q.s.nome, "s": q.s}
		"torre": return {"tipo": "torre", "txt": "Subir na torre", "t": q.t}
		"torre_desce": if dir.y < 0.3: return {"tipo": "desce", "txt": "Descer da torre", "t": q.t}
		"barraca": return {"tipo": "barraca", "txt": "Descansar na barraca", "b2": q.b}
		"trofeu": return {"tipo": "trofeu", "txt": "Ver o troféu", "k": q.k}
	var m := rastro.mirada(p, o, dir)
	if m: return {"tipo": "rastro", "txt": "Examinar" if not m.visto else "Rever", "m": m, "calado": m.visto}
	return {}

func usar() -> void:
	acao = _ver_acao()
	match str(acao.get("tipo", "")):
		"sair": sair_veiculo()
		"flecha": bal.flechas.erase(acao.f); acao.f.no.queue_free(); Perfil.mudar_municao(acao.f.mun, 1); Som.tocar("flecha_poe", -4.0); aviso("Flecha recuperada", "%s: %d" % [Armas.MUN[acao.f.mun].nome, Perfil.municao(acao.f.mun)])
		"colher": _colher(acao.b)
		"desvira":
			if acao.v.meu or not Rede.online: acao.v.desvirar(); Som.tocar("metal", -2.0)
			else: Rede.assumir_veiculo.rpc_id(1, acao.v.id)
		"entrar": _pedir_banco(acao.v, acao.b)
		"uso": abrir_posto(acao.u.s, acao.u.aba, acao.u)
		"posto": abrir_posto(acao.s)
		"torre": _subir(acao.t)
		"desce": _descer(acao.t)
		"barraca": telas.abrir("descanso", {"b": acao.b2})
		"trofeu": telas.abrir("trofeu", {"k": acao.k})
		"rastro": _examinar(acao.m)

func _examinar(m: Rastro.Marca) -> void:
	var novo := not m.visto; var i := rastro.examinar(m, Perfil.hab("rastro")); hud.rastro(i); Som.tocar("examina", -8.0)
	if novo:
		Perfil.d.stats.rastros = int(Perfil.d.stats.rastros) + 1; Perfil.ganhar_xp(5, "Rastro examinado", "pegada"); Contratos.evento(bioma, "rastro", {"sp": m.sp}); Conquistas.checar()
		if m.zona != "" and m.bicho >= 0:
			var k := "%d:%s" % [fauna.todos[m.bicho].bando, m.zona]
			if Perfil.descobrir_zona(bioma, m.sp, k): Perfil.ganhar_xp(25, "Zona descoberta", "mapa"); Som.tocar("descoberta", -8.0); aviso("Zona descoberta", "%s: %s, das %s" % [Species.D[m.sp].nome, {"come": "alimentação", "bebe": "bebedouro", "descansa": "descanso"}[m.zona], horario(m.sp, m.zona)], Color(0.7, 0.9, 1.0))

static func horario(sp: String, at: String) -> String:
	var l: Array = Species.HORAS[Species.D[sp].rit]; var o := []
	for i in l.size():
		if l[i][1] == at:
			var fim: float = l[(i + 1) % l.size()][0]; var ini: float = l[i][0]
			if i == 0 and l[-1][1] == at: continue
			if i == l.size() - 1 and l[0][1] == at: fim = l[1][0]
			o.append("%s às %s" % [hm(ini), hm(fim)])
	return " e ".join(o)

static func hm(h: float) -> String: return "%dh%02d" % [int(h), int(fmod(h, 1.0) * 60.0)] if fmod(h, 1.0) > 0.01 else "%dh" % int(h)

func _colher(b: Bicho) -> void:
	if b.sumido or _colhendo == b.id: return
	Som.tocar("faca", -4.0); _colhendo = b.id
	if chefe: colheita_de(b.id, meu_id)
	else: Rede.pede_colheita.rpc_id(1, b.id, b.ger)

## Só no anfitrião: tira o animal e avisa a todos quem ganha o quê.
func colheita_de(i: int, quem: int) -> void:
	var b := fauna.todos[i]
	if not b.morto() or b.sumido: return
	var fe := b.feridas.map(func(w: Dictionary) -> Dictionary: return {"o": w.o, "mun": w.mun, "dist": w.dist, "quem": w.quem})      # sem o número do tiro, que só vale aqui: a mensagem é a de sempre
	var dados := {"id": i, "f": b.f, "fe": fe, "seg": 0.0 if b.t_ferido < 0.0 else b.t_ferido, "dono": b.dono, "quem": quem, "danos": b.danos.duplicate(), "p": b.pos, "lados": b.clip}
	fauna.colher(i)
	if Rede.online: Rede.colheita.rpc(dados)
	else: colheita(dados)

func colheita(q: Dictionary) -> void:
	_colhendo = -1; var meu: bool = q.danos.has(meu_id); marcados.erase(int(q.id))
	if alvo_tiro.get("id", -1) == int(q.id): alvo_tiro = {}
	if rastro.seguindo == int(q.id): rastro.seguindo = -1
	if not meu and int(q.quem) != meu_id: return
	var c := Perfil.contas(q.f, q.fe, q.seg, meu_id, Perfil.hab("carne")); var parte := 1.0 if int(q.dono) == meu_id else (0.4 if meu else 0.15); c.valor = int(round(float(c.valor) * parte)); c.xp = int(round(float(c.xp) * parte)); c.parte = parte; var arma := ""
	for w: Dictionary in q.fe: if int(w.quem) == meu_id: arma = str(w.mun)
	if parte >= 1.0: Perfil.registrar(q.f, c, bioma, arma, ceu.hora); Contratos.evento(bioma, "caca", {"sp": q.f.sp, "macho": q.f.macho, "med": c.medalha, "dist": c.dist, "tiros": c.tiros, "hora": ceu.hora, "arma": _tipo_da(arma), "peso": q.f.peso})
	else: Perfil.ganhar(int(c.valor), "Ajuda na caçada"); Perfil.ganhar_xp(int(c.xp), "Ajuda na caçada", "jogadores")
	Conquistas.checar(); Som.tocar("medalha" if int(c.medalha) > 0 and parte >= 1.0 else "dinheiro", -3.0)
	if int(q.quem) == meu_id: telas.abrir("colheita", {"q": q, "c": c})
	else: aviso("%s recolhido por %s" % [Species.nome(q.f), Rede.nome(int(q.quem))], "%s e %d de experiência" % [Perfil.reais(c.valor), int(c.xp)])

static func _tipo_da(mun: String) -> String:
	for a: String in Armas.ARMAS: if mun in Armas.ARMAS[a].mun: return Armas.ARMAS[a].tipo
	return ""

# ------------------------------------------------------------------ torre, posto, descanso e viagem
func _subir(t: Dictionary) -> void:
	eu.preso = true; eu.velocity = Vector3.ZERO; var topo: Vector3 = t.topo; var es: Vector3 = t.esc; var es2: Vector3 = t.esc2; es2.y = topo.y; var a := eu.global_position; var y0 := a.y; var tw := create_tween(); _escada = tw; var v: Vector3 = (t.p as Vector3) - es; eu.yaw = lerp_angle(eu.yaw, atan2(-v.x, -v.z), 1.0); tw.tween_property(eu, "global_position", Vector3(es.x, y0, es.z), 0.35)
	for i in 8: tw.tween_callback(func() -> void: Som.tocar("degrau", -8.0, randf_range(0.9, 1.1))); tw.tween_property(eu, "global_position", Vector3(es.x, y0, es.z).lerp(es2, (i + 1) / 8.0), 0.26)
	tw.tween_property(eu, "global_position", topo, 0.4)
	tw.tween_callback(func() -> void:
		eu.preso = false; eu.na_torre = true; eu.no_chao = true; eu.vy = 0.0; var m := Perfil.mapa(bioma); var k := int(t.i)
		if not t.obra and not k in m.torres.map(func(z: Variant) -> int: return int(z)):
			m.torres.append(k); Perfil.sujar(); Perfil.ganhar_xp(60, "Torre mapeada", "torre"); var n := _zonas_da_torre(t.p); Som.tocar("descoberta", -4.0); aviso("Torre mapeada", "%d zonas de caça anotadas no mapa." % n if n else "Daqui dá para ver longe.", Color(1, 0.86, 0.5)); Contratos.evento(bioma, "torre", {}); Conquistas.checar())

func _zonas_da_torre(p: Vector3) -> int:
	var l := []; var n := 0
	for i in fauna.bandos.size(): var b: Dictionary = fauna.bandos[i]; var d := (b.come as Vector2).distance_to(Vector2(p.x, p.z)); if d < 520.0: l.append([d, i])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in l.slice(0, 3): if Perfil.descobrir_zona(bioma, fauna.bandos[q[1]].sp, "%d:come" % int(q[1])): n += 1
	return n

func _descer(t: Dictionary) -> void:
	eu.preso = true; var pe: Vector3 = t.pe; var es: Vector3 = t.esc; es.y = pe.y; var es2: Vector3 = t.esc2; es2.y = (t.topo as Vector3).y; var tw := create_tween(); _escada = tw; tw.tween_property(eu, "global_position", es2, 0.3)
	for i in 6: tw.tween_callback(func() -> void: Som.tocar("degrau", -8.0, randf_range(0.9, 1.1))); tw.tween_property(eu, "global_position", es2.lerp(es, (i + 1) / 6.0), 0.24)
	tw.tween_property(eu, "global_position", pe, 0.25); tw.tween_callback(func() -> void: eu.preso = false; eu.na_torre = false; eu.no_chao = true; eu.vy = 0.0)

## Viajar ou desmaiar no meio da escada: sem isto ela puxa o caçador de volta para a torre.
func _solta_escada() -> void:
	if _escada and _escada.is_valid(): _escada.kill(); eu.preso = false

func abrir_posto(s: Dictionary, aba := "", onde := {}) -> void:
	var m := Perfil.mapa(bioma); m.ultimo = s.n; Perfil.sujar(); if aba != "": telas.sel.posto = aba
	Som.tocar("porta" if aba in ["", "equipar"] else "botao", -6.0); telas.abrir("posto", {"s": s, "onde": onde if aba == "dormir" else s})

func descansar(h: float, onde := {}) -> void:
	if not chefe: aviso("Só o anfitrião muda a hora", "Peça para %s descansar." % Rede.nome(1)); return
	if not eu.vivo or _fera_impede("dormir"): return
	_apagar(func() -> void:
		var d := fposmod(h - ceu.hora, 24.0)
		if d < 0.05: d = 24.0
		_pular_horas(d)
		if Rede.online: Rede.pulou.rpc(d, ceu.hora, ceu.clima)
		if not onde.is_empty(): eu.colocar(onde.nasce))

func _pular_horas(d: float) -> void:
	ceu.hora = fposmod(ceu.hora + d, 24.0); rastro.agora += d; eu.saude = 100.0; eu.folego = 1.0; eu.t_odor = maxf(eu.t_odor - d * HORA, 0.0)
	if chefe:
		if d > 2.0: clima_t = 0.0; _clima(0.1); ceu.set_clima(ceu.clima, true); clima_t = randf_range(330.0, 840.0)
		fauna.posicionar(); for a in fauna.todos: if a.sumido and a.renasce > 0.0: a.renasce = maxf(a.renasce - d * HORA, 0.5)
	var m := Perfil.mapa(bioma); m.hora = ceu.hora; m.clima = ceu.clima; Perfil.sujar(); marcados.clear()

## Escurece a tela, faz a mudança e clareia.
func _apagar(f: Callable) -> void:
	if _viagem: return
	_viagem = true; telas.fechar(); await hud.fade(1.0, 0.35); f.call(); var cam := eu.global_position + Vector3(0, eu.olho, 0); eu.cam.global_position = cam; flora.solids(cam); _mundo(0.016, cam, true); fauna.jogadores[meu_id] = eu.retrato(); fauna.mostrar_tudo(cam)
	for i in 6: await get_tree().process_frame
	await hud.fade(0.0, 0.5); _viagem = false

func viajar(t: Transform3D, nome: String, site := "") -> void:
	if not eu.vivo or _fera_impede("viajar"): return
	_apagar(func() -> void:
		_solta_escada(); if eu.veic: eu.veic.linear_velocity = Vector3.ZERO; eu.veic.vel = 0.0; sair_veiculo()
		eu.colocar(t)
		if site != "": Perfil.mapa(bioma).ultimo = site; Perfil.sujar()
		aviso(nome, "%s, %s" % [hm(snappedf(ceu.hora, 0.25)), str(Ceu.TIPOS[ceu.clima].nome).to_lower()], Color(1, 0.86, 0.5)))

func _fera_impede(oq: String) -> bool:
	if not perigo(): return false
	var t := "Não dá para %s com uma fera atrás de você." % oq; aviso("Perigo por perto", t); telas.nota(t); return true

func perigo() -> bool:
	for a in fauna.todos: if a.est in [Bicho.ATAQUE, Bicho.ESPREITA] and not a.sumido and a.pos.distance_to(eu.global_position) < 90.0: return true
	return false

func _desmaiou(motivo: String) -> void:
	Perfil.d.stats.desmaios = int(Perfil.d.stats.desmaios) + 1; var perde := mini(int(float(Perfil.d.dinheiro) * 0.10), 500); await get_tree().create_timer(1.6).timeout
	while _viagem: await get_tree().process_frame      # a tela ainda está escura por causa de dormir ou viajar: espera a vez, senão ninguém acorda quem desmaiou
	var m := Perfil.mapa(bioma); var s := lugares.mais_perto(eu.global_position, m.postos)
	_apagar(func() -> void:
		Perfil.pagar(perde); _solta_escada(); eu.reviver(s.nasce)      # quem o atacava já largou: Fauna._atacar solta quem caiu, seja quem for
		aviso("Você desmaiou", "Causa: %s. Resgate até %s: %s." % [motivo if motivo != "" else "ferimentos", s.nome, Perfil.reais(perde)], Color(1, 0.5, 0.4)))

func chamar(tipo: String, p: Vector3) -> void:
	if chefe: fauna.chamar(tipo, p, 0.12 * Perfil.hab("imita"))
	else: Rede.chamariz.rpc_id(1, tipo, p, 0.12 * Perfil.hab("imita"))
	if Rede.online: Rede.som_em.rpc("ch_" + tipo, p + Vector3(0, 1.5, 0))

func construir(tipo: String, p: Vector3, y: float) -> void:
	lugares.obra(tipo, p, y, true); Som.tocar("constroi", -3.0); aviso("%s no lugar" % ("Barraca" if tipo == "barraca" else "Torre"), "Aparece no mapa e fica guardada."); if Rede.online: Rede.obra.rpc(tipo, p, y)

func equipou() -> void: if hud: hud.equipou()
func aviso(t: String, x := "", c := Color(1, 1, 1)) -> void: if hud: hud.aviso(t, x, c)

# ------------------------------------------------------------------ veículos
func novo_veiculo(id: int, modelo: String, dono: int, t: Transform3D) -> Veiculo:
	if veiculos.has(id): tirar_veiculo(id)
	var v := Veiculo.new(); v.id = id; v.dono = dono; v.name = "veic%d" % id; add_child(v); v.setup(modelo, land, lugares); v.colocar(t); v.assumir(chefe); veiculos[id] = v; v.bateu.connect(func(f: float) -> void: _bateu(v, f)); Som.veiculo(v); return v

func tirar_veiculo(id: int) -> void:
	if not veiculos.has(id): return
	var v: Veiculo = veiculos[id]
	if eu and eu.veic == v: v.vel = 0.0; sair_veiculo()      # o veículo vai sumir: sai dele mesmo andando
	for q: int in v.ocupa.values(): if bonecos.has(q): bonecos[q].sentar(null, -1)
	veiculos.erase(id); v.queue_free()

func _meu_veiculo(m: String, s: Dictionary) -> void:
	if not m in Perfil.d.veic: return
	trazer_veiculo(m, s)

## Devolve falso se um amigo está usando o veículo.
func trazer_veiculo(m: String, s: Dictionary) -> bool:
	var id := meu_id * 10 % 2000000000 + 1
	if veiculos.has(id):
		for q: int in (veiculos[id] as Veiculo).ocupa.values():
			if q != meu_id: aviso("Veículo em uso", "%s está nele. Espere descer." % Rede.nome(q)); return false
	Perfil.mapa(bioma).veic = m; Perfil.sujar(); var t: Transform3D = s.garagem
	if chefe: veiculo_para(id, m, meu_id, t)
	else: Rede.pede_veiculo.rpc_id(1, id, m, t)
	return true

## Todos pedem o veículo na mesma garagem. Só o anfitrião passa por aqui e escolhe a vaga: a própria garagem ou, se ela estiver ocupada, a mais próxima que serve ao
## lado, afastando-se da porta da casa; depois as fileiras de trás e da frente. Sem nenhuma livre, fica na garagem mesmo.
const VAGA := Vector2(2.9, 5.6)        # de um veículo ao outro: ao lado e atrás
func _vaga(t: Transform3D, id: int) -> Transform3D:
	for z: float in [0.0, 1.0, -1.0]:
		for x in 7:
			var q := Transform3D(t.basis, land.at(t * Vector3(x * VAGA.x, 0.0, z * VAGA.y)))
			if _vaga_livre(q, id): return q
	return t

func _vaga_livre(t: Transform3D, id: int) -> bool:
	var p := t.origin; var aqui := _no_chao(t, Vector2(1.1, 2.2))
	if land.depth(p.x, p.z) > 0.1 or land.normal(p.x, p.z, 1.6).y < 0.9: return false
	for v: Veiculo in veiculos.values(): if v.id != id and not Geometry2D.intersect_polygons(aqui, _no_chao(v.global_transform, Vector2(1.0, 2.1))).is_empty(): return false
	for c: Node3D in [eu] + bonecos.values():
		var l := t.affine_inverse() * c.global_position
		if c.get("veic") == null and absf(l.x) < 1.5 and absf(l.z) < 2.6 and absf(l.y) < 4.0: return false
	for a: Array in flora.trunks(p, 3.5):
		var l := t.affine_inverse() * (a[0] as Vector3)
		if absf(l.x) < 1.2 + float(a[2]) and absf(l.z) < 2.3 + float(a[2]): return false
	var b := BoxShape3D.new(); b.size = Vector3(2.0, 1.2, 4.2); var s := PhysicsShapeQueryParameters3D.new(); s.shape = b; s.collision_mask = 2 | 4; s.transform = Transform3D(Basis(Quaternion(Vector3.UP, land.normal(p.x, p.z, 1.6))) * t.basis, p + Vector3(0, 1.15, 0))
	return get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty()

## O retângulo que um veículo ocupa, visto de cima.
func _no_chao(t: Transform3D, m: Vector2) -> PackedVector2Array:
	var r := PackedVector2Array()
	for q: Vector2 in [Vector2(-m.x, -m.y), Vector2(m.x, -m.y), Vector2(m.x, m.y), Vector2(-m.x, m.y)]: var g := t * Vector3(q.x, 0.0, q.y); r.append(Vector2(g.x, g.z))
	return r

func veiculo_para(id: int, m: String, dono: int, t: Transform3D) -> void:
	t = _vaga(t, id); novo_veiculo(id, m, dono, t); if Rede.online: Rede.veiculo_novo.rpc(id, m, dono, t)

func _pedir_banco(v: Veiculo, b: int) -> void:
	if chefe:
		banco_ok(v.id, b, meu_id); if Rede.online: Rede.banco.rpc(v.id, b, meu_id)
	else: Rede.pede_banco.rpc_id(1, v.id, b)

## Todos recebem: jogador senta (b >= 0) ou sai (b = -1).
func banco_ok(vid: int, b: int, quem: int) -> void:
	if not veiculos.has(vid): return
	var v: Veiculo = veiculos[vid]
	for k: int in v.ocupa.keys(): if v.ocupa[k] == quem: v.ocupa.erase(k)
	if b >= 0: v.ocupa[b] = quem
	var antes := v.motorista; v.motorista = v.ocupa.get(0, 0)
	if v.motorista != 0 and v.motorista != antes: v.assumir(v.motorista == meu_id); Som.em_no("motor_liga", v, 0.0, 90.0)
	if quem == meu_id:
		if b >= 0:
			eu.sentar(v, b); if b == 0: hud.dica("veiculo")
		elif eu.veic: eu.levantar(v.saida(eu.banco))
	elif bonecos.has(quem): bonecos[quem].sentar(v if b >= 0 else null, b)

func sair_veiculo() -> void:
	var v := eu.veic
	if not v: return
	if absf(v.vel) > 6.0 and eu.vivo: aviso("Devagar", "Pare antes de descer."); return
	v.acel = 0.0; v.freia = 0.0; v.vira = 0.0
	if chefe or not Rede.online:
		banco_ok(v.id, -1, meu_id); if Rede.online: Rede.banco.rpc(v.id, -1, meu_id)
	else: Rede.pede_banco.rpc_id(1, v.id, -1); banco_ok(v.id, -1, meu_id)

func _bateu(v: Veiculo, f: float) -> void:
	Som.tocar_em("batida", v.global_position, clampf(linear_to_db(f / 9.0), -18.0, 3.0), 160.0)
	if eu.veic == v and f > 7.5: eu.levar((f - 7.5) * 6.0, v.global_position - v.global_basis.z, "uma batida")

# ------------------------------------------------------------------ modo foto (câmera na mão, em primeira pessoa)
func _entrar_foto() -> void:
	foto = true; hud.visible = false; _foto_f = Cfg.fov; eu.sem_binoculo(); eu.mirando = false; telas.barra_foto(true)
	var a := CameraAttributesPractical.new(); a.dof_blur_far_enabled = true; a.dof_blur_amount = 0.06; eu.cam.attributes = a

func sair_foto() -> void: foto = false; hud.visible = true; eu.cam.attributes = null; telas.barra_foto(false)

func _input(e: InputEvent) -> void:
	if not foto or not pronto: return
	if e is InputEventMouseMotion: eu._virar((e as InputEventMouseMotion).screen_relative * 0.0021)
	elif e.is_action_pressed("arma_mais"): _foto_f = maxf(_foto_f * 0.9, 5.0)
	elif e.is_action_pressed("arma_menos"): _foto_f = minf(_foto_f * 1.1, Cfg.fov)
	elif e.is_action_pressed("pausar") or e.is_action_pressed("foto"): sair_foto(); telas.fechou = Engine.get_process_frames(); get_viewport().set_input_as_handled()
	elif e.is_action_pressed("atirar"): _fotografar()

func _modo_foto(dt: float) -> void:
	_foto_t -= dt; if _foto_t > 0.0: return
	_foto_t = 0.15; var o := eu.cam.global_position; var b := o + eu.dir_mira() * 500.0; var f := land.ray(o, b, 3.0); var d := 500.0 if f == INF else f * 500.0; var h := fauna.raio(o, b); if not h.is_empty(): d = minf(d, h.t)
	var a := eu.cam.attributes as CameraAttributesPractical; if a: a.dof_blur_far_distance = maxf(d * 1.7, 4.0); a.dof_blur_far_transition = maxf(d * 1.6, 3.0)

func _fotografar() -> void:
	telas.barra_foto(false); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); telas.barra_foto(true); Som.tocar("foto", -4.0); var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES); if dir == "": dir = OS.get_user_data_dir()
	dir = dir.path_join("Rastro Selvagem"); DirAccess.make_dir_recursive_absolute(dir); var n := dir.path_join("foto_%s_%03d.png" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), Time.get_ticks_msec() % 1000]); var er := im.save_png(n) if im else ERR_CANT_CREATE; telas.nota("Foto salva em " + n if er == OK else "Não consegui salvar a foto em " + dir); Perfil.d.stats.fotos = int(Perfil.d.stats.fotos) + 1
	for a in fotografados(): Contratos.evento(bioma, "foto", {"sp": a.f.sp}); if not a.f.sp in Perfil.d.get("fotos_sp", []): Perfil.d["fotos_sp"] = Perfil.d.get("fotos_sp", []) + [a.f.sp]; Perfil.ganhar_xp(30, "Foto de bicho novo", "camera")
	Conquistas.checar(); Perfil.sujar()

func fotografados() -> Array:
	var l := []; var vs := get_viewport().get_visible_rect().size
	for a in fauna.todos:
		if a.sumido or not a.no or a.morto(): continue
		var c := a.centro(); var d := c.distance_to(eu.cam.global_position)
		if eu.cam.is_position_behind(c) or d > 420.0: continue
		var s := eu.cam.unproject_position(c); var tam := a.alt / d / tan(deg_to_rad(_foto_f) * 0.5) * 0.5
		if s.x > 0.0 and s.y > 0.0 and s.x < vs.x and s.y < vs.y and tam > 0.05 and _a_vista(eu.cam.global_position, c): l.append(a)
	return l

# ------------------------------------------------------------------ rede
func _rede(dt: float) -> void:
	if not Rede.online: return
	_net[0] = float(_net[0]) + dt; _net[1] = float(_net[1]) + dt; _net[2] = float(_net[2]) + dt
	if _net[0] > 0.066: _net[0] = 0.0; Rede.eu_estou.rpc(Boneco.empacota(eu))
	if _net[2] > 0.066: _net[2] = 0.0; for k: int in veiculos: var v: Veiculo = veiculos[k]; if v.meu and (v.motorista != 0 or v.linear_velocity.length() > 0.05 or randf() < 0.05): Rede.veiculo.rpc(v.estado())
	if chefe and _net[1] > 0.11:
		_net[1] = 0.0; _parte += 1
		for id: int in bonecos: var b: Boneco = bonecos[id]; fauna.jogadores[id] = b.retrato(); Rede.bichos.rpc_id(id, fauna.retrato(b.global_position, _parte))
		if _parte % 40 == 0: Rede.tempo.rpc(ceu.hora, ceu.clima, ceu.vento_dir)

func entrou(id: int) -> void:
	if bonecos.has(id) or id == meu_id: return
	var b := Boneco.new(); b.name = "boneco%d" % id; add_child(b); b.setup(self, id); bonecos[id] = b; aviso("%s entrou na caçada" % Rede.nome(id), "", Color(0.7, 0.9, 1.0))
	if chefe: fauna.jogadores[id] = b.retrato(); Rede.mandar_mundo(id, self)      # os animais já sabem dele: ele pode ferir um neste mesmo quadro, antes da próxima passada de _rede

func saiu(id: int) -> void:
	for k: int in veiculos.keys():      # antes do boneco: quem chegou por último recebe o veículo de quem já tinha ido, mas não o boneco
		var v: Veiculo = veiculos[k]
		for s: int in v.ocupa.keys(): if v.ocupa[s] == id: banco_ok(k, -1, id); if chefe: v.assumir(true)
		if v.dono == id and v.motorista == 0 and v.ocupa.is_empty(): tirar_veiculo(k)
	if bonecos.has(id): bonecos[id].queue_free(); bonecos.erase(id); fauna.jogadores.erase(id)
	fauna.disparos.erase(id)

func encerrar() -> void:
	if not land: return
	var m := Perfil.mapa(bioma)
	if ceu and chefe: m.hora = ceu.hora; m.clima = ceu.clima
	Perfil.sujar(); Perfil.salvar(); Som.desligar(); pronto = false
