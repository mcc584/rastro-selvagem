extends "base.gd"
## Quem vai embora some logo da tela dos outros, mesmo quando o pacote da despedida se perde, e não deixa o veículo para trás.
## De um lado está o jogo e do outro uma conexão crua do Godot; no meio, um cano que deixa de passar tudo por um instante.
const MAPAS := ["serra", "pantanal", "savana"]      # cada mapa com as próprias portas: rodam ao mesmo tempo
const LIMITE := 3000                  # ms; sem repetir a despedida, o outro lado só percebe depois de 5 a 30 s
var R: Node
var outro: ENetMultiplayerPeer
var entrou := 0
var saiu := 0
var cano := 24791
var lado := 24790
var alvo := 0
var mudo_ate := 0
var _boca := UDPServer.new()
var _pares := []                      # [de quem entrou, para o alvo]

func ate(c: Callable, s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not c.call() and Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame
	return c.call()

func anda() -> void:
	_boca.poll()
	while _boca.is_connection_available(): var q := PacketPeerUDP.new(); q.connect_to_host("127.0.0.1", alvo); _pares.append([_boca.take_connection(), q])
	for p: Array in _pares:
		for v: Array in [[p[0], p[1]], [p[1], p[0]]]:
			while v[0].get_available_packet_count() > 0:
				var d: PackedByteArray = v[0].get_packet()
				if Time.get_ticks_msec() >= mudo_ate: v[1].put_packet(d)
	if outro and outro.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		outro.poll()
		while outro.get_available_packet_count() > 0: outro.get_packet()

func novo_outro() -> void:
	if outro: outro.close()
	for p: Array in _pares: p[1].close()
	_pares.clear(); entrou = 0; saiu = 0; outro = ENetMultiplayerPeer.new()
	outro.peer_connected.connect(func(_i: int) -> void: entrou = Time.get_ticks_msec())
	outro.peer_disconnected.connect(func(_i: int) -> void: saiu = Time.get_ticks_msec())

func sai(quem: String, perde: int) -> void:
	ok(await ate(func() -> bool: return entrou > 0, 8.0), "%s: conectou" % quem); await create_timer(0.4).timeout
	var t0 := Time.get_ticks_msec(); mudo_ate = t0 + perde; R.sair(); await ate(func() -> bool: return saiu > 0, 12.0)
	print("%s, perdendo %d ms de pacotes: o outro lado percebeu em %d ms" % [quem, perde, saiu - t0 if saiu else -1]); ok(saiu > 0 and saiu - t0 < LIMITE, "%s, perdendo %d ms de pacotes: a saída precisa ser percebida em até %d ms" % [quem, perde, LIMITE])

## A porta da sala é sempre a mesma: se outro teste está com ela, espera. Pergunta antes de tentar, porque cada tentativa perdida vira erro no registro.
func porta_livre() -> bool:
	var u := PacketPeerUDP.new(); var l := u.bind(R.PORTA) == OK; u.close(); return l
func abre_sala() -> void:
	var t0 := Time.get_ticks_msec()
	while not porta_livre() and Time.get_ticks_msec() - t0 < 60000: OS.delay_msec(randi_range(80, 160)); await process_frame
	var e: String = R.hospedar("savana", 1); ok(e == "", "abre a sala %s" % e)

func roda() -> void:
	var m := maxi(MAPAS.find(arg("mapa", "savana")), 0) * 2; cano += m; lado += m; R = root.get_node("Rede"); process_frame.connect(anda); ok(_boca.listen(cano) == OK, "abre o cano")
	for perde: int in [0, 250]:
		novo_outro(); alvo = lado; ok(outro.create_server(lado, 4) == OK, "abre o outro lado"); ok(R.entrar("127.0.0.1:%d" % cano) == "", "entra"); await sai("quem visita sai", perde)
	for perde: int in [0, 250]:
		novo_outro(); alvo = R.PORTA; await abre_sala()
		ok(outro.create_client("127.0.0.1", cano) == OK, "entra na sala"); await sai("o anfitrião fecha", perde)
	novo_outro(); await abre_sala(); var t0 := Time.get_ticks_msec(); R.sair(); var parou := Time.get_ticks_msec() - t0; print("fechar a sala com a procura do roteador no meio: o jogo parou %d ms" % parou); ok(parou < 200, "fechar a sala travou o jogo por %d ms" % parou); var de_novo: String = R.hospedar("savana", 1); ok(de_novo == "", "fechar e abrir a sala na mesma hora %s" % de_novo); R.sair(); outro = null; process_frame.disconnect(anda); _boca.stop()
	# o veículo de quem foi embora
	if not await abre(arg("mapa", "savana")): ok(false, "abre o mapa"); return
	var chao: Transform3D = j.lugares.sites[0].garagem; var base: int = j.veiculos.size()
	j.novo_veiculo(9001, "jipe", 90, chao); j.saiu(90); ok(not j.veiculos.has(9001), "o veículo de quem já tinha ido, sem boneco aqui, some")
	var b: Node3D = load("res://scripts/boneco.gd").new(); j.add_child(b); b.setup(j, 91); j.bonecos[91] = b; j.novo_veiculo(9002, "jipe", 91, chao); j.banco_ok(9002, 0, 91); await fisica(3); j.saiu(91); ok(not j.veiculos.has(9002) and not j.bonecos.has(91), "quem sai dirigindo leva o boneco e o veículo")
	j.novo_veiculo(9003, "jipe", 92, chao); j.veiculos[9003].ocupa[1] = 93; j.saiu(92); ok(j.veiculos.has(9003), "o veículo fica enquanto outro amigo está nele"); j.saiu(93); j.tirar_veiculo(9003); await quadros(3); ok(j.veiculos.size() == base, "não sobra veículo (%d, eram %d)" % [j.veiculos.size(), base])
	# fechar o programa logo depois do aviso perdido: ele só acaba quando o outro lado já sabe
	main.terminar(); ok(await ate(func() -> bool: return main.telas.aberta == "inicio", 20.0), "volta ao menu")
	# anfitrião sozinho: não há quem avisar, e fechar não espera
	await abre_sala(); R.sair(); ok(not R.despedindo(), "o anfitrião sozinho espera à toa para fechar o jogo")
	process_frame.connect(anda); ok(_boca.listen(cano) == OK, "abre o cano de novo"); ok(await ate(func() -> bool: return not R.procurando(), 30.0), "acabou a procura do roteador, que também segura o fechamento")
	novo_outro(); alvo = lado; ok(outro.create_server(lado, 4) == OK, "abre o outro lado"); ok(R.entrar("127.0.0.1:%d" % cano) == "", "entra para fechar o jogo"); ok(await ate(func() -> bool: return entrou > 0, 8.0), "conectou para fechar o jogo"); await create_timer(0.4).timeout
	var t1 := Time.get_ticks_msec(); mudo_ate = t1 + 250; main.sair_de_vez(); await ate(func() -> bool: return not RenderingServer.render_loop_enabled, 12.0); var levou := Time.get_ticks_msec() - t1
	print("fechar o jogo perdendo 250 ms de pacotes levou %d ms; o outro lado percebeu em %d ms" % [levou, saiu - t1 if saiu else -1]); ok(saiu > 0, "o jogo fechou e quem ficou não soube"); ok(levou < 4000, "fechar o jogo levou %d ms" % levou)
