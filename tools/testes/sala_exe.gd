extends "base.gd"
## Entra na sala aberta pelo programa de Windows (windows.sh) e confere o que chega dele: quem está lá, os animais, a hora e uma fuga.
func roda() -> void:
	var r: Node = root.get_node("Rede"); var t0 := Time.get_ticks_msec(); var e: String = r.entrar("127.0.0.1"); ok(e == "", "entrar: " + e)
	while not (main.jogo and main.jogo.pronto and not main._ocupado) and Time.get_ticks_msec() - t0 < 40000: await process_frame
	j = main.jogo; ok(j != null and j.pronto and r.online, "não entrei na sala do programa de Windows")
	if not (j and j.pronto): return
	print("entrei em %.1f s: mapa %s" % [(Time.get_ticks_msec() - t0) / 1000.0, r.sala.bioma]); await create_timer(3.0).timeout
	ok(r.jogadores.size() == 3, "esperava 3 na sala, há %d" % r.jogadores.size()); ok(j.bonecos.size() == 2, "esperava ver 2 amigos, vejo %d" % j.bonecos.size())
	for id: int in j.bonecos: var p: Vector3 = j.bonecos[id].global_position; ok(p.is_finite() and p.length() > 1.0, "amigo %d sem lugar no mapa" % id)
	var h: float = j.ceu.hora; var t1 := Time.get_ticks_msec(); var veio := {}
	while Time.get_ticks_msec() - t1 < 5000:
		await process_frame
		for b: RefCounted in j.fauna.todos: if b.net_t < 0.2: veio[b.id] = true
	ok(veio.size() == j.fauna.todos.size(), "chegou notícia de %d dos %d animais" % [veio.size(), j.fauna.todos.size()]); ok(j.ceu.hora > h, "a hora parou")
	# quem decide a fuga é o programa de Windows; jacaré e capivara ficam de fora porque só andam até a água
	var alvo: RefCounted = null
	for b: RefCounted in j.fauna.todos: if alvo == null and not b.sumido and int(b.e.peri) == 0 and not b.f.sp in ["capivara", "jacare"] and j.land.depth(b.pos.x, b.pos.z) < 0.0 and j.land.depth(b.pos.x + 14.0, b.pos.z) < 0.0 and b.pos.distance_to(j.eu.global_position) > 300.0: alvo = b
	ok(alvo != null, "nenhum animal em terra seca para espantar")
	if alvo == null: return
	var de: Vector3 = alvo.net_pos; var perto := Vector3(de.x + 14.0, 0, de.z); perto.y = j.land.height(perto.x, perto.z); j.eu.colocar(Transform3D(Basis.IDENTITY, perto)); t1 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 20000 and alvo.net_pos.distance_to(de) < 20.0: await process_frame
	ok(alvo.net_pos.distance_to(de) >= 20.0, "%s não fugiu de mim: está a %.0f m de onde pastava" % [alvo.f.sp, alvo.net_pos.distance_to(de)]); print("%s fugiu 20 m em %.1f s" % [alvo.f.sp, (Time.get_ticks_msec() - t1) / 1000.0])
	main.terminar(); await create_timer(1.0).timeout; ok(not r.online and main.telas.aberta == "inicio", "não voltei ao menu")
