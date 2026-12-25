extends "mp.gd"
## Sala cheia (cheia.sh): anfitrião e sete amigos, jogos de verdade, todos andando e atirando ao mesmo tempo, e um nono que bate na porta dez vezes no meio disso.
## A porta em si, com estranhos, internet ruim e vaga que abre, é com lotada.gd, que é leve.
func roda() -> void:
	papel = arg("papel", "host"); D = arg("pasta", D); pf = root.get_node("Perfil"); R = root.get_node("Rede"); root.get_node("Cfg").nome = papel; R.falou.connect(func(n: String, m: String) -> void: falas.append(n + "|" + m))
	pf.d = pf.novo(); pf.d.armas = ["serrana"]; pf.d.equip[0] = "serrana"; pf.d.mun["3006_sp"] = 60; pf.d.usa_mun["serrana"] = "3006_sp"; pf.d.carreg["serrana"] = 5
	if papel == "nono": await nono(); return
	if papel == "host":
		main._comecar({"bioma": arg("mapa", "savana"), "hora": 9.0, "clima": "limpo", "semente": 77, "sala": true}); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and R.online, 60.0), "a sala não abriu"); j = main.jogo; marca("sala")
		ok(await ate(func() -> bool: return j.bonecos.size() == 7, 110.0), "entraram %d de 7" % j.bonecos.size()); marca("cheia")
	else:
		await aguarda("sala", 60.0); await seg(int(papel.substr(1)) * 2.5); var e: String = R.entrar("127.0.0.1"); ok(e == "", e)      # um de cada vez: abrir oito mapas juntos pesa demais em uma máquina só
		ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 60.0), "não entrou: tela " + main.telas.aberta); j = main.jogo
		if not j: return
		await aguarda("cheia", 110.0)
	await joga()
func joga() -> void:
	ok(await ate(func() -> bool: return j.bonecos.size() == 7, 15.0), "vejo %d de 7 amigos" % j.bonecos.size()); await fecha()
	var k := 0 if papel == "host" else int(papel.substr(1)); var giro := k * TAU / 8.0; var p: Vector3 = j.lugares.sites[0].p + Vector3(120 + sin(giro) * 24.0, 0, 60 + cos(giro) * 24.0); p.y = j.land.height(p.x, p.z)
	var e: CharacterBody3D = j.eu; e.colocar(Transform3D(Basis(Vector3.UP, giro), p)); e.sacar(0); await seg(1.5); var h: Object = R.multiplayer.multiplayer_peer.host if papel == "host" else null
	if h: h.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); h.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	var balas := func() -> int: return pf.d.carreg.serrana + pf.d.mun["3006_sp"]
	var tinha: int = balas.call(); var t0 := Time.get_ticks_msec(); var q := 0; var tiro := t0 + 1000 + k * 330; var veio := {}; var andou := 0.0; var ant := e.global_position; R.falar("oi de " + papel); Input.action_press("frente")
	while Time.get_ticks_msec() - t0 < 20000:
		await process_frame; q += 1; var ag := Time.get_ticks_msec(); e.yaw += 0.012; e.saude = 100.0; andou += ant.distance_to(e.global_position); ant = e.global_position
		if ag > tiro: tiro = ag + 2600; Input.action_press("atirar"); await quadros(2); Input.action_release("atirar")
		if papel != "host": for b: RefCounted in j.fauna.todos: if b.net_t < 0.2: veio[b.id] = true
	Input.action_release("frente"); var dt := (Time.get_ticks_msec() - t0) / 1000.0
	if h: print("anfitrião com sete amigos: manda %.0f kbit/s e recebe %.0f kbit/s" % [h.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) * 0.008 / dt, h.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA) * 0.008 / dt])
	else: ok(veio.size() == j.fauna.todos.size(), "chegou notícia de %d dos %d animais" % [veio.size(), j.fauna.todos.size()])
	var deu: int = tinha - balas.call(); print("%.0f quadros por segundo, %d tiros, andou %.0f m" % [q / dt, deu, andou]); ok(deu > 2 and andou > 10.0, "quase não jogou: %d tiros, %.0f m" % [deu, andou])
	# todos param: cada um tem de estar, na tela dos outros, onde diz que está
	await seg(2.5); marca("pos_" + papel, tx(e.global_position))
	for id: int in j.bonecos: var n: String = R.nome(id); var d: float = j.bonecos[id].global_position.distance_to(v3(await aguarda("pos_" + n, 20.0))); ok(d < 0.6, "%s fora do lugar: %.2f m" % [n, d])
	var oi := falas.filter(func(s: String) -> bool: return "oi de" in s).size(); ok(oi >= 7, "ouvi %d amigos na conversa" % oi); ok(not falas.any(func(s: String) -> bool: return "nono" in s), "li aviso de quem ficou de fora"); marca("ok_" + papel)
	if papel != "host": await aguarda("fim", 80.0); return
	for i in range(1, 8): await aguarda("ok_v%d" % i, 30.0)
	var rec := 0; for i: int in R.recusadas: rec += R.recusadas[i]
	ok(rec == 0, "o anfitrião recusou %d mensagens de quem joga direito" % rec); await aguarda("nono", 40.0); ok(R.jogadores.size() == 8 and j.bonecos.size() == 7, "depois do nono há %d na sala" % R.jogadores.size()); marca("fim")
func nono() -> void:
	await aguarda("cheia", 150.0); await seg(3.0); var m := [""]; var bom := 0; var pior := 0; var n := 0; R.falhou.connect(func(s: String) -> void: m[0] = s)
	while n < 10 and pior < 5000:
		m[0] = ""; n += 1; var t0 := Time.get_ticks_msec(); var e: String = R.entrar("127.0.0.1"); ok(e == "", e); await ate(func() -> bool: return m[0] != "" or main.jogo != null, 12.0); var ms := Time.get_ticks_msec() - t0; pior = maxi(pior, ms); bom += int("sala está cheia" in m[0] and ms <= 2000 and main.jogo == null); await seg(1.0)
	print("o nono bateu %d vezes e leu %d vezes que a sala está cheia, a mais demorada em %d ms: %s" % [n, bom, pior, m[0]]); ok(bom == 10 and main.jogo == null and not R.online, "o nono leu %d de 10 vezes em até 2 s que a sala está cheia" % bom); marca("nono")
