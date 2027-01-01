extends Node
## Raiz do jogo: menus, carregamento da caçada e ligação com a rede.
## Argumentos de teste, depois de "--": --janela, --perfil=nome, --mapa=serra, --hora=8.5, --clima=limpo, --sala, --entrar=ip, --nome=X

var hud: Hud
var telas: Telas
var jogo: Jogo
var _ocupado := false
var _saindo := false
var _avisou := -60000              # quando a saída avisou que não guardou; mandar sair de novo em até um minuto fecha assim mesmo
const NAO_GUARDOU := "O progresso não foi guardado"

func _ready() -> void:
	if not Partes.faltam.is_empty(): add_child(Partes.tela()); return
	get_tree().auto_accept_quit = false; hud = Hud.new(); hud.name = "hud"; add_child(hud); telas = Telas.new(); telas.name = "telas"; add_child(telas); telas.comecar.connect(_comecar); telas.terminar.connect(terminar); telas.sair.connect(sair_de_vez)
	Rede.sala_achada.connect(func(s: Dictionary) -> void: _comecar({"bioma": s.bioma, "semente": int(s.semente), "hora": float(s.hora), "clima": str(s.clima), "vento": float(s.get("vento", 0.0)), "sala": false, "visita": true}))
	Rede.falhou.connect(func(m: String) -> void: telas.nota(m)); Rede.caiu.connect(func(m: String) -> void: terminar("A caçada acabou", m))
	Perfil.nao_gravou.connect(func() -> void: if jogo: jogo.aviso(NAO_GUARDOU, "Veja se há espaço livre no disco. O jogo continua tentando.", UiKit.SANGUE))
	telas.abrir("inicio"); Som.musica("menu"); var av := []      # [título, texto]; dois avisos saem na mesma tela
	if Perfil.preso: av.append(["Seu progresso não abriu", "O jogo não conseguiu ler o arquivo do seu progresso. Outro programa pode estar usando esse arquivo:\n%s\n\nNada foi apagado. Feche o jogo, espere um minuto e abra de novo. O que você fizer agora não vai ficar guardado." % Perfil.guardado])
	elif Perfil.guardado != "": av.append(["Voltamos um pouco o seu progresso" if Perfil.voltou else "Começamos um progresso novo", ("O arquivo do seu progresso está danificado, talvez por uma queda de luz. O jogo voltou ao que estava guardado quando você o abriu da última vez." if Perfil.voltou else "O arquivo do seu progresso está danificado e não abriu. Por isso o jogo começou um progresso novo.") + "\n\nO antigo não foi apagado. Ele foi guardado com outro nome:\n%s\n\nEle está nesta pasta:\n%s" % [Perfil.guardado, "%APPDATA%\\Godot\\app_userdata\\Rastro Selvagem" if OS.has_feature("windows") else OS.get_user_data_dir()]])
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":      # sem Vulkan, o Godot troca sozinho para o OpenGL
		av.append(["Placa de vídeo sem Vulkan", "Este jogo precisa de Vulkan, e a sua placa de vídeo, ou o driver dela, não oferece. O mapa não vai aparecer direito. Atualize o driver no site do fabricante da placa (NVIDIA, AMD ou Intel) e abra o jogo de novo."])
	if not av.is_empty(): telas.abrir("mensagem", {"t": av[0][0], "x": "\n\n".join(av.map(func(a: Array) -> String: return a[1]))})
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
	telas.fechar(); _ocupado = false; print("mapa aberto: %s em %.1f s, %d bichos, %d modelos com textura leve, qualidade %s, placa %s" % [c.bioma, (Time.get_ticks_msec() - t0) / 1000.0, jogo.fauna.todos.size(), TexLeve.leves(), Cfg.preset().name, RenderingServer.get_video_adapter_name()])
	if Rede.online and Rede.sou_chefe(): telas.abrir("pausa")

func _tira_jogo() -> void:
	jogo.encerrar(); get_tree().paused = false; hud.desligar(); telas.jogo = null; jogo.queue_free(); jogo = null
	var i := 0
	while i < 3 or (i < 900 and TexLeve.lendo()): i += 1; await get_tree().process_frame
	TexLeve.solta()

func terminar(titulo := "", texto := "") -> void:
	if _ocupado or _saindo: return
	_ocupado = true; telas.carregar(jogo.bioma if jogo else Cfg.last_map); telas.progresso(1.0, "Guardando o progresso")
	if jogo: await _tira_jogo()
	if not Perfil.salvar():
		texto = _por_que_nao() if titulo == "" else "%s\n\n%s. %s" % [texto, NAO_GUARDOU, _por_que_nao()]
		if titulo == "": titulo = NAO_GUARDOU
	Rede.sair(); Rede.jogo = null; Som.musica("menu"); _ocupado = false; telas.fechar()
	if titulo != "": telas.abrir("mensagem", {"t": titulo, "x": texto})
	else: telas.abrir("inicio")

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_CLOSE_REQUEST and telas: sair_de_vez()

func _por_que_nao() -> String:
	if Perfil.preso: return "O arquivo do seu progresso não abriu quando o jogo começou, e o jogo não grava por cima dele. Feche o jogo, espere um minuto e abra de novo."
	return "O jogo não conseguiu gravar no disco. Veja se há espaço livre e se outro programa não está usando a pasta do jogo. Enquanto estiver aberto, o jogo continua tentando."

## Fecha o programa. O progresso é salvo primeiro, então o que vier depois não perde nada.
func sair_de_vez() -> void:
	if _saindo: return
	if not Perfil.salvar() and not _ocupado and Time.get_ticks_msec() - _avisou > 60000:
		_avisou = Time.get_ticks_msec(); telas.abrir("mensagem", {"t": NAO_GUARDOU, "x": _por_que_nao() + "\n\nPara fechar assim mesmo e perder o que mudou, mande sair de novo."}); return
	_saindo = true; if jogo: jogo.encerrar()
	var foi := Perfil.salvar(); Rede.sair(); telas.carregar(jogo.bioma if jogo else Cfg.last_map); telas.progresso(1.0, "Progresso guardado. Fechando" if foi else "Fechando sem guardar o progresso")
	if jogo and not _ocupado: await _tira_jogo()
	var t0 := Time.get_ticks_msec(); while Rede.procurando() and Time.get_ticks_msec() - t0 < 15000: await get_tree().process_frame
	while Rede.despedindo() and Time.get_ticks_msec() - t0 < 2000: await get_tree().process_frame      # se o aviso de saída se perde, os amigos veem a pessoa parada por até 30 s
	await get_tree().process_frame; await get_tree().process_frame; RenderingServer.render_loop_enabled = false      # um quadro a mais ainda pediria sombreadores novos
	if await esvazia_fila(12.0) and not Rede.procurando(): get_tree().quit()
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
