extends Node
## Raiz do jogo: menus, carregamento da caçada e ligação com a rede.
## Argumentos de teste, depois de "--": --janela, --perfil=nome, --mapa=serra, --hora=8.5, --clima=limpo, --sala, --entrar=ip, --nome=X

var hud: Hud
var telas: Telas
var jogo: Jogo
var _ocupado := false
var _saindo := false

func _ready() -> void:
	if not Partes.faltam.is_empty(): add_child(Partes.tela()); return
	get_tree().auto_accept_quit = false; hud = Hud.new(); hud.name = "hud"; add_child(hud); telas = Telas.new(); telas.name = "telas"; add_child(telas); telas.comecar.connect(_comecar); telas.terminar.connect(terminar); telas.sair.connect(sair_de_vez)
	Rede.sala_achada.connect(func(s: Dictionary) -> void: _comecar({"bioma": s.bioma, "semente": int(s.semente), "hora": float(s.hora), "clima": str(s.clima), "vento": float(s.get("vento", 0.0)), "sala": false, "visita": true}))
	Rede.falhou.connect(func(m: String) -> void: telas.nota(m)); Rede.caiu.connect(func(m: String) -> void: terminar("A caçada acabou", m))
	telas.abrir("inicio"); Som.musica("menu")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":      # sem Vulkan, o Godot troca sozinho para o OpenGL
		telas.abrir("mensagem", {"t": "Placa de vídeo sem Vulkan", "x": "Este jogo precisa de Vulkan, e a sua placa de vídeo, ou o driver dela, não oferece. O mapa não vai aparecer direito. Atualize o driver no site do fabricante da placa (NVIDIA, AMD ou Intel) e abra o jogo de novo."})
	if get_tree().current_scene == self: _argumentos.call_deferred()      # um teste que monta esta cena dá as ordens por conta própria

func _argumentos() -> void:
	var a := {}; for s in OS.get_cmdline_user_args(): if s.begins_with("--"): a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1) if s.contains("=") else ""
	if a.has("nome"): Cfg.nome = str(a.nome).left(18)
	if a.has("qualidade"): Cfg.quality = clampi(int(a.qualidade), 0, 3); Cfg.apply()
	if a.has("entrar"):
		var e := Rede.entrar(a.entrar); if e != "": telas.nota(e)
	elif a.has("mapa") and Textos.MAPAS.has(a.mapa): var m := Perfil.mapa(a.mapa); _comecar({"bioma": a.mapa, "hora": float(a.get("hora", m.hora)), "clima": str(a.get("clima", m.clima)), "sala": a.has("sala")})

func _comecar(c: Dictionary) -> void:
	if _ocupado or _saindo: return
	var t0 := Time.get_ticks_msec(); _ocupado = true; if jogo: await _tira_jogo()
	var visita: bool = c.get("visita", false)
	if not visita: Rede.sair(); Cfg.last_map = c.bioma; Cfg.save()
	telas.carregar(c.bioma); Som.musica(""); await get_tree().process_frame; await get_tree().process_frame
	var clima := str(c.get("clima", "")); if not Ceu.TIPOS.has(clima): clima = ["limpo", "nuvens", "nuvens", "nublado"][randi() % 4]
	jogo = Jogo.new(); jogo.name = "jogo"; add_child(jogo); jogo.carregando.connect(telas.progresso); telas.jogo = jogo
	await jogo.carregar(c.bioma, int(c.get("semente", randi() % 1000000)), float(c.hora), clima, hud, telas)
	if visita and not Rede.online: _ocupado = false; terminar("Conexão perdida", "O anfitrião saiu enquanto o mapa carregava."); return
	if c.has("vento"): jogo.ceu.vento_dir = c.vento
	if c.get("sala", false): var e := Rede.hospedar(c.bioma, jogo.semente); if e != "": hud.aviso("Sala não abriu", e, UiKit.SANGUE)
	telas.fechar(); _ocupado = false; print("mapa aberto: %s em %.1f s, %d bichos, qualidade %s, placa %s" % [c.bioma, (Time.get_ticks_msec() - t0) / 1000.0, jogo.fauna.todos.size(), Cfg.preset().name, RenderingServer.get_video_adapter_name()])
	if Rede.online and Rede.sou_chefe(): telas.abrir("pausa")

func _tira_jogo() -> void:
	jogo.encerrar(); get_tree().paused = false; hud.desligar(); telas.jogo = null; jogo.queue_free(); jogo = null
	for i in 3: await get_tree().process_frame

func terminar(titulo := "", texto := "") -> void:
	if _ocupado or _saindo: return
	_ocupado = true; telas.carregar(jogo.bioma if jogo else Cfg.last_map); telas.progresso(1.0, "Guardando o progresso")
	if jogo: await _tira_jogo()
	Rede.sair(); Rede.jogo = null; Som.musica("menu"); _ocupado = false; telas.fechar()
	if titulo != "": telas.abrir("mensagem", {"t": titulo, "x": texto})
	else: telas.abrir("inicio")

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_CLOSE_REQUEST and telas: sair_de_vez()

## Fecha o programa. O progresso é salvo primeiro, então o que vier depois não perde nada.
func sair_de_vez() -> void:
	if _saindo: return
	_saindo = true; if jogo: jogo.encerrar()
	Perfil.salvar(); Rede.sair(); telas.carregar(jogo.bioma if jogo else Cfg.last_map); telas.progresso(1.0, "Progresso guardado. Fechando")
	if jogo and not _ocupado: await _tira_jogo()
	await get_tree().process_frame; await get_tree().process_frame; RenderingServer.render_loop_enabled = false      # um quadro a mais ainda pediria sombreadores novos
	if await esvazia_fila(12.0): get_tree().quit()
	else: OS.kill(OS.get_process_id())

## Espera o motor terminar as tarefas de baixa prioridade (preparo de sombreadores). O Godot 4.6 trava para sempre ao fechar se ainda
## houver alguma na fila: só um dos trabalhadores acorda quando ela esvazia. A fila anda em ordem, então uma tarefa vazia posta no fim
## dela só termina depois de todas as outras.
func esvazia_fila(limite: float) -> bool:
	var fim := Time.get_ticks_msec() + int(limite * 1000.0)
	for volta in 2:
		var t := WorkerThreadPool.add_task(func() -> void: pass, false)
		while not WorkerThreadPool.is_task_completed(t):
			if Time.get_ticks_msec() > fim: return false
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(t)
	return true
