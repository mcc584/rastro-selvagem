extends SceneTree
# teste sem tela: bandos, sentidos, fuga, ataque, ferida, rede e custo por quadro
var ok := 0
var ruim := 0
func ver(c: bool, m: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", m)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var bio := "serra"; for q in OS.get_cmdline_user_args(): if q.begins_with("--mapa="): bio = q.substr(7)
	var l := Land.new(); root.add_child(l); l.load_data(bio)
	var c := Ceu.new(); c.bioma = bio; c.land = l; root.add_child(c); c.hora = 7.0; c.set_clima("limpo", true)
	var f := Flora.new(); root.add_child(f); f.setup(l)
	var a := Fauna.new(); root.add_child(a); a.setup(l, f, c, 1234)
	print(bio, " animais ", a.todos.size(), " bandos ", a.bandos.size())
	for b in a.todos: ver(b.f.sp == "jacare" or l.depth(b.pos.x, b.pos.z) < 2.2 or l.water(b.pos.x, b.pos.z) < -900.0, "nasceu em água funda %s" % b.f.sp); ver(is_finite(b.pos.y), "altura")
	# 1) custo por quadro com jogador no meio de tudo
	var alvo: Bicho = a.todos[0]
	a.jogadores[1] = {"pos": alvo.pos + Vector3(300, 0, 0), "vis": 1.0, "som": 0.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}
	var t0 := Time.get_ticks_usec(); var pior := 0
	for k in 600:
		var t1 := Time.get_ticks_usec(); a.tick(1.0 / 60.0, alvo.pos + Vector3(300, 1.7, 0)); pior = maxi(pior, Time.get_ticks_usec() - t1)
		c.hora += 1.0 / 60.0 / 120.0
	print("tick médio %.2f ms, pior %.1f ms, na tela %d" % [(Time.get_ticks_usec() - t0) / 600000.0, pior / 1000.0, a._na_tela.size()])
	# 2) um dia inteiro acelerado: ninguém se perde
	a.jogadores[1].pos = Vector3(1e6, 0, 0); var h0 := {}
	for b in a.todos: h0[b.id] = b.pos
	var movidos := 0; var mov := {}
	for h in 24 * 120:
		c.hora = fposmod(c.hora + 1.0 / 120.0, 24.0); a.tick(1.0, Vector3(1e6, 0, 0))
		if h % 240 == 0: for b in a.todos: if b.pos.distance_to(h0[b.id]) > 40.0: mov[b.id] = 1
	movidos = mov.size()
	for b in a.todos:
		ver(l.inside(b.pos.x, b.pos.z, 25.0), "saiu do mapa %s %s" % [b.f.sp, b.pos]); ver(b.pos.distance_to(b.ancora) < 160.0, "longe do bando %s %.0f" % [b.f.sp, b.pos.distance_to(b.ancora)])
	ver(movidos > a.todos.size() / 3, "poucos andaram: %d" % movidos); print("andaram em um dia: ", movidos)
	# 3) sentidos e fuga
	a.posicionar(); var nf := 0; var na := 0; var gol := [0]
	a.ataque.connect(func(_j, _d, _b): gol[0] += 1)
	for b in a.todos:
		if b.lugar != 0: continue
		b.est = Bicho.CALMO; b.alerta = 0.0; a.jogadores[1] = {"pos": b.pos + b.frente() * 25.0, "vis": 1.2, "som": 60.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}; a.jogadores[1].pos.y = l.height(a.jogadores[1].pos.x, a.jogadores[1].pos.z); var d0: float = b.pos.distance_to(a.jogadores[1].pos); var foi := false; var atk := false
		for k in 60 * 9:
			a.tick(1.0 / 60.0, b.pos); if b.est == Bicho.FUGA or b.est == Bicho.SAINDO: foi = true
			if b.est == Bicho.ATAQUE or b.est == Bicho.ESPREITA: atk = true
			if foi and k > 200 or atk and k > 400: break
		if foi: nf += 1
		if atk: na += 1
		ver(foi or atk, "não reagiu: %s est %d alerta %.2f d %.0f" % [b.f.sp, b.est, b.alerta, d0])
	print("fugiram ", nf, " atacaram ", na, " golpes ", gol[0])
	# 3b) quem ataca acerta golpes
	var sp_f := {}
	for b in a.todos:
		if int(b.e.peri) < 1 or sp_f.has(b.f.sp) or b.f.sp == "jacare" and l.depth(b.pos.x + 7.0, b.pos.z) < -900.0: continue
		sp_f[b.f.sp] = true; gol[0] = 0; a.posicionar(); b.presa = 1; b.golpes = 0; b.t_golpe = 0.0; b.est = Bicho.ATAQUE; b.t_est = 0.0; a.jogadores[1] = {"pos": b.pos + (Vector3(20, 0, 8) if b.f.sp != "jacare" else Vector3(7, 0, 0)), "vis": 1.2, "som": 60.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}; var tg := 0.0
		for k in 60 * 14:
			a.tick(1.0 / 60.0, b.pos); tg += 1.0 / 60.0
			if gol[0] >= 1: break
		ver(gol[0] >= 1 or l.depth(a.jogadores[1].pos.x, a.jogadores[1].pos.z) > 0.8, "%s atacou e não acertou (est %d, d %.1f, agua %.1f)" % [b.f.sp, b.est, b.pos.distance_to(a.jogadores[1].pos), l.depth(a.jogadores[1].pos.x, a.jogadores[1].pos.z)]); print("  ataque ", b.f.sp, " primeiro golpe em %.1f s" % tg)
	# 4) tiro no corpo de cada espécie, em cada pose. Só ela na lista: outro bicho do bando pode estar na frente, e aí o tiro é dele mesmo
	a.jogadores[1] = {"pos": Vector3(1e5, 0, 0), "vis": 1.0, "som": 0.0, "cheiro": 0.0, "alto": 1.7, "vivo": false}
	var vistos := {}; var tela := a._na_tela.duplicate()
	for b in a.todos:
		if vistos.has(b.f.sp): continue
		vistos[b.f.sp] = true; b.vel = 0.0; b.quer_vel = 0.0; b.aparece(a) if not b.no else null; a._na_tela.clear(); a._na_tela.append(b); var linha := ""
		for pose: String in ["idle", "alert", "graze", "lie", "dieL"]:
			ver(b.meta.lens.has(pose), "%s não tem a pose %s" % [b.f.sp, pose]); b.est = Bicho.MORTO if pose == "dieL" else Bicho.CALMO; b.clip = pose
			for k in 30: b.desenha(0.1, l, 0.0)
			await process_frame
			var lado := Vector3(b.frente().z, 0, -b.frente().x); var tot := {}; var n := 0; var base := 0.30 if pose in ["idle", "alert", "graze"] else 0.05
			for i in 9:
				for j in 7:
					var p: Vector3 = b.no.global_position + b.frente() * (i / 8.0 - 0.35) * b.alt * (1.2 if b.f.sp != "jacare" else 3.0) + Vector3(0, b.alt * (base + j / 6.0 * 0.75), 0); var h := a.raio(p + lado * 20.0, p - lado * 20.0)
					if h.is_empty(): continue
					n += 1
					for o: Array in h.orgaos: tot[o[0]] = int(tot.get(o[0], 0)) + 1
					var q := Fauna.ferimento(b, h, "3006_sp", 800.0); ver(q.hemo > 0.0 and is_finite(q.prof), "ferimento ruim")
			ver(n > 8, "%s %s quase não leva tiro: %d" % [b.f.sp, pose, n]); linha += " %s %d" % [pose, n]
			# mirar no meio de cada pulmão acerta o pulmão, dos dois lados
			for q: Dictionary in b.meta.organs:
				if str(q.n) != "pulmao": continue
				var alvo_p: Vector3 = b.sk.global_transform * b.sk.get_bone_global_pose(b.sk.find_bone(q.b)) * Vector3(q.c[0], q.c[1], q.c[2])
				for s: float in [1.0, -1.0]:
					var h := a.raio(alvo_p + lado * 20.0 * s, alvo_p - lado * 20.0 * s); var tem := false
					for o: Array in h.get("orgaos", []): if o[0] == "pulmao": tem = true
					ver(tem, "%s %s: mirou no pulmão e não acertou %s" % [b.f.sp, pose, h.get("orgaos", [])])
		print("  ", b.f.sp, " acertos de 63:", linha); b.est = Bicho.CALMO; b.clip = "idle"; b.desenha(0.1, l, 0.0)
	a._na_tela.clear(); a._na_tela.append_array(tela)
	# 5) rede: retrato e evento
	var o := a.retrato(alvo.pos, 0); ver(o.size() % 10 == 4 and o.size() > 4, "retrato vazio ou sem a hora (%d bytes)" % o.size()); print("retrato bytes ", o.size()); a.aplicar_retrato(o); var ev: Variant = bytes_to_var(var_to_bytes(a.evento(alvo))); a.aplicar_evento(ev)
	# 6) morte, colheita e renascimento
	a.ferir(alvo, {"orgaos": {"coracao": 1}, "hemo": 0.17, "morte": false}, "3006_sp", 1, alvo.pos + Vector3(100, 0, 0), 100.0); var tm := 0.0
	while not alvo.morto() and tm < 90.0: a.tick(1.0 / 30.0, alvo.pos); tm += 1.0 / 30.0
	ver(alvo.morto() and tm < 25.0, "coração demorou %.1f s" % tm); print("coração: caiu em %.1f s, andou %.0f m" % [tm, 0.0]); a.colher(alvo.id); ver(alvo.sumido, "colher"); alvo.renasce = 0.5
	for k in 200: a.tick(0.1, Vector3(1e6, 0, 0))
	ver(not alvo.sumido and alvo.ger == 1, "não renasceu")
	print("%d certos, %d errados" % [ok, ruim]); quit(1 if ruim else 0)
