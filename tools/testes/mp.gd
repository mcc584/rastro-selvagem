extends "base.gd"
## multijogador com processos separados. --papel=host|a|b ; sinais entre eles por arquivos em --pasta. --porta: por onde os amigos entram (atraso.py no meio imita a internet)
var D := "/tmp/mpx/"
var pf: Node
var R: Node
var papel := ""
var falas := []
func marca(n: String, v := "1") -> void: var f := FileAccess.open(D + n + ".tmp", FileAccess.WRITE); f.store_string(v); f.close(); DirAccess.rename_absolute(D + n + ".tmp", D + n)
func aguarda(n: String, seg := 40.0) -> String:
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(D + n):
		await process_frame
		if Time.get_ticks_msec() - t0 > seg * 1000.0: ok(false, "%s esperou demais por %s" % [papel, n]); return ""
	return FileAccess.get_file_as_string(D + n)
func seg(t: float) -> void: var t0 := Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < t * 1000.0: await process_frame
func ate(c: Callable, t: float) -> bool:
	var t0 := Time.get_ticks_msec(); while not c.call() and Time.get_ticks_msec() - t0 < t * 1000.0: await process_frame
	return c.call()
func v3(s: String) -> Vector3: var p := s.split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))
func tx(p: Vector3) -> String: return "%.3f,%.3f,%.3f" % [p.x, p.y, p.z]
func fecha() -> void: j.telas.fechar(); await quadros(4)
func roda() -> void:
	papel = arg("papel", "host"); D = arg("pasta", D); pf = root.get_node("Perfil"); R = root.get_node("Rede"); root.get_node("Cfg").nome = {"host": "Ana", "a": "Bruno", "b": "Carla"}[papel]; R.falou.connect(func(n: String, m: String) -> void: falas.append(n + "|" + m))
	pf.d = pf.novo(); pf.d.veic = ["quadriciclo", "jipe"]; pf.d.armas = ["cascavel", "serrana"]; pf.d.equip[0] = "serrana"; pf.d.mun["3006_sp"] = 60; pf.d.usa_mun["serrana"] = "3006_sp"; pf.d.carreg["serrana"] = 5; pf.d.dinheiro = 1000
	if papel == "host": await host()
	else: await cliente()
func host() -> void:
	main._comecar({"bioma": arg("mapa", "pantanal"), "hora": 9.0, "clima": "limpo", "semente": 77, "sala": true}); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and R.online and main.telas.aberta == "pausa", 60.0), "sala aberta"); j = main.jogo; await fecha(); marca("sala")
	ok(await ate(func() -> bool: return j.bonecos.size() == 1, 60.0), "amigo entrou"); var ia: int = j.bonecos.keys()[0]; await aguarda("a_pronto"); print("jogadores: ", R.jogadores); ok(R.nome(ia) == "Bruno", "nome do amigo: " + R.nome(ia))
	var pa := v3(await aguarda("a_pos")); await seg(1.0); ok(j.bonecos[ia].global_position.distance_to(pa) < 0.6, "posição do amigo (%.2f m de erro)" % j.bonecos[ia].global_position.distance_to(pa)); marca("viu_a")
	# mesmos animais no mesmo lugar
	var l := PackedStringArray(); for b: RefCounted in j.fauna.todos: l.append("%s;%d;%.3f" % [b.f.sp, b.f.seed, b.f.q])
	marca("fauna", "\n".join(l)); var perto: RefCounted = null; var md := INF
	for b: RefCounted in j.fauna.todos: var d: float = b.pos.distance_to(pa); if not b.sumido and not b.morto() and d < md and b.f.sp != "jacare": md = d; perto = b
	marca("bicho", "%d" % perto.id); await aguarda("a_perto"); await seg(0.5); marca("bicho_pos", tx(perto.pos)); await aguarda("a_viu_bicho")
	# conversa e clima
	R.falar("Oi, pessoal"); await seg(0.5); j.mudar_clima("chuva"); j.ceu.hora = 15.0; R.tempo.rpc(j.ceu.hora, j.ceu.clima, j.ceu.vento_dir); marca("clima"); await aguarda("a_clima")
	# o anfitrião dirige e o amigo vai de carona
	j.trazer_veiculo("jipe", j.lugares.sites[0]); await seg(1.0); var v: RigidBody3D = null; for k: int in j.veiculos: if j.veiculos[k].dono == 1: v = j.veiculos[k]
	ok(v != null, "jipe do anfitrião"); j._pedir_banco(v, 0); await seg(0.4); marca("jipe", str(v.id)); await aguarda("a_carona"); ok(v.ocupa.size() == 2, "dois no jipe: %s" % str(v.ocupa)); ok(not j.trazer_veiculo("jipe", j.lugares.sites[0]) and j.veiculos.get(v.id) == v and v.ocupa.size() == 2, "não leva embora o jipe com o amigo dentro"); var p0 := v.global_position; Input.action_press("frente"); await seg(4.0); Input.action_release("frente"); Input.action_press("pular"); await seg(2.0); Input.action_release("pular"); print("jipe andou ", p0.distance_to(v.global_position)); ok(p0.distance_to(v.global_position) > 12.0, "jipe andou"); await seg(0.8); marca("jipe_pos", tx(v.global_position)); await aguarda("a_desceu"); ok(v.ocupa.size() == 1, "amigo desceu"); j.sair_veiculo(); await seg(0.3); ok(j.eu.veic == null, "anfitrião desceu"); marca("h_desceu")
	# o amigo dirige o próprio quadriciclo
	var idq := int(await aguarda("a_quad")); var q: RigidBody3D = j.veiculos.get(idq); ok(q != null and q.dono == ia, "quadriciclo do amigo existe aqui"); var fim := v3(await aguarda("a_quad_pos")); await seg(0.7); ok(q and q.global_position.distance_to(fim) < 1.0, "quadriciclo no mesmo lugar (%.2f m)" % (q.global_position.distance_to(fim) if q else -1.0)); marca("h_viu_quad")
	# caça dividida: o anfitrião acerta o primeiro tiro no estômago, o amigo termina
	var al: RefCounted = j.fauna.todos[int(await aguarda("a_alvo"))]; j.fauna.ferir(al, {"orgaos": {"estomago": 1}, "hemo": 0.004, "morte": false}, "3006_sp", 1, j.eu.global_position, 60.0); var d0: int = pf.d.dinheiro; marca("h_feriu"); ok(await ate(func() -> bool: return al.morto(), 40.0), "o tiro do amigo derrubou"); print("danos ", al.danos, " dono ", al.dono == ia); ok(await ate(func() -> bool: return al.sumido, 40.0), "amigo recolheu"); await seg(0.6); var g: int = int(pf.d.dinheiro) - d0; print("anfitrião recebeu ", g); marca("h_ganho", str(g)); ok(g > 0, "quem ajudou também recebe")
	# barraca, e um terceiro que chega atrasado
	j.construir("barraca", j.land.at(j.lugares.sites[0].p + Vector3(70, 0, 30)), 0.3); await seg(0.3); marca("obra", str(j.lugares.barracas.size())); ok(await ate(func() -> bool: return j.bonecos.size() == 2, 90.0), "a terceira pessoa entrou"); await aguarda("b_ok"); await fecha()
	# dormir pula a hora para todos
	j.descansar(21.0); await ate(func() -> bool: return j.livre and absf(j.ceu.hora - 21.0) < 0.3, 12.0); marca("dormiu", "%.3f" % j.ceu.hora); await aguarda("a_dormiu"); await aguarda("b_dormiu")
	# um sai, depois a sala fecha
	marca("b_sai"); ok(await ate(func() -> bool: return j.bonecos.size() == 1, 15.0), "quem sai some do mapa (%d)" % j.bonecos.size()); print("falas: ", falas); ok(falas.any(func(s: String) -> bool: return s.contains("Carla")), "aviso de saída"); marca("fecha"); await seg(0.5); main.terminar(); await ate(func() -> bool: return main.telas.aberta == "inicio", 20.0); ok(main.telas.aberta == "inicio", "anfitrião volta ao menu"); await seg(4.0)
func cliente() -> void:
	await aguarda("sala" if papel == "a" else "obra", 120.0); var porta := int(arg("porta", "24690")); var e: String = R.entrar(("127.0.0.1" if porta == 24690 else "127.0.0.1:%d" % porta) if papel == "a" else R.codigo("127.0.0.1", porta)); ok(e == "", "entrar: " + e); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 60.0), "entrou no mapa"); j = main.jogo
	if not j: return
	await seg(0.6); ok(j.telas.aberta == "", "sem tela aberta (%s)" % j.telas.aberta)
	if papel == "a": await amigo()
	else: await atrasada()
func amigo() -> void:
	var c: Node3D = j.eu; marca("a_pronto"); ok(j.bonecos.size() == 1, "vê o anfitrião"); var s: Transform3D = j.lugares.sites[0].nasce; c.colocar(Transform3D(s.basis, s.origin + s.basis.x * 3.0)); await seg(0.8); marca("a_pos", tx(c.global_position)); await aguarda("viu_a")
	var l := (await aguarda("fauna")).split("\n"); var dif := 0; for i in j.fauna.todos.size(): var b: RefCounted = j.fauna.todos[i]; if l[i] != "%s;%d;%.3f" % [b.f.sp, b.f.seed, b.f.q]: dif += 1
	ok(dif == 0 and l.size() == j.fauna.todos.size(), "mesmos animais (%d diferentes)" % dif)
	var bi: RefCounted = j.fauna.todos[int(await aguarda("bicho"))]; var pr: Vector3 = bi.pos + Vector3(120, 0, 0); c.colocar(Transform3D(Basis.IDENTITY, pr)); await seg(2.5); marca("a_perto"); var bp := v3(await aguarda("bicho_pos")); ok(bi.pos.distance_to(bp) < 3.0, "animal no mesmo lugar (%.2f m)" % bi.pos.distance_to(bp)); marca("a_viu_bicho")
	await aguarda("clima"); await seg(0.8); ok(j.ceu.clima == "chuva" and absf(j.ceu.hora - 15.0) < 0.2, "clima e hora iguais (%s %.2f)" % [j.ceu.clima, j.ceu.hora]); ok(falas.has("Ana|Oi, pessoal"), "conversa chegou: %s" % str(falas)); marca("a_clima")
	var vid := int(await aguarda("jipe")); var v: RigidBody3D = j.veiculos.get(vid); ok(v != null, "vê o jipe"); if not v: return
	c.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * 1.8)); await seg(0.4); j._pedir_banco(v, 1); await seg(0.6); ok(c.veic == v and c.banco == 1, "sentou na carona"); marca("a_carona"); var pj := v3(await aguarda("jipe_pos")); ok(v.global_position.distance_to(pj) < 1.0, "carona no mesmo lugar (%.2f m)" % v.global_position.distance_to(pj)); ok(c.cam.global_position.distance_to(v.global_position) < 2.5, "câmera no jipe"); j.sair_veiculo(); await seg(0.5); ok(c.veic == null, "desceu"); marca("a_desceu"); await aguarda("h_desceu")
	j.trazer_veiculo("quadriciclo", j.lugares.sites[1]); ok(await ate(func() -> bool: return j.veiculos.values().any(func(q: RigidBody3D) -> bool: return q.dono == R.id() and q.global_position.distance_to(j.lugares.sites[1].p) < 40.0), 5.0), "meu quadriciclo chegou"); var q: RigidBody3D = null; for k: int in j.veiculos: if j.veiculos[k].dono == R.id(): q = j.veiculos[k]
	c.colocar(Transform3D(Basis.IDENTITY, q.global_position + q.global_basis.x * -1.3)); await seg(0.4); j._pedir_banco(q, 0); await seg(0.6); ok(c.veic == q and q.meu, "dirijo meu quadriciclo"); marca("a_quad", str(q.id)); var p0 := q.global_position; Input.action_press("frente"); await seg(3.0); Input.action_release("frente"); Input.action_press("pular"); await seg(2.2); Input.action_release("pular"); ok(p0.distance_to(q.global_position) > 8.0, "andei %.1f m" % p0.distance_to(q.global_position)); marca("a_quad_pos", tx(q.global_position)); await aguarda("h_viu_quad"); j.sair_veiculo(); await seg(0.5)
	var al: RefCounted = null; for b: RefCounted in j.fauna.todos: if b.f.sp in ["pantaneiro", "capivara", "agua", "cervo", "impala"] and not b.morto() and not b.sumido and j.land.depth(b.pos.x, b.pos.z) < 0.1: al = b; break
	c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(70, 0, 0))); await seg(1.5); marca("a_alvo", str(al.id)); await aguarda("h_feriu"); await seg(0.7); ok(al.ferido(), "vejo o animal ferido"); var d0: int = pf.d.dinheiro
	# tiro certeiro calculado: coração
	var de: Vector3 = al.centro() + Vector3(20, 3, 0); j.bal.disparar(de, (al.centro() - de).normalized(), "3006_sp", R.id(), true); await seg(0.5); if not al.morto(): R.feriu.rpc_id(1, al.id, al.ger, {"orgaos": {"coracao": 1}, "hemo": 0.3, "morte": false}, "3006_sp", 70.0, de)
	ok(await ate(func() -> bool: return al.morto(), 25.0), "caiu para mim também"); c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(1.0, 0, 0))); await seg(0.5); var ac: Dictionary = j._ver_acao(); ok(ac.get("tipo", "") == "colher", "posso recolher (%s)" % ac.get("tipo", "")); j.usar(); ok(await ate(func() -> bool: return j.telas.aberta == "colheita", 5.0), "tela da colheita"); print("eu recebi ", int(pf.d.dinheiro) - d0); ok(int(pf.d.dinheiro) > d0, "recebi pela caça"); await fecha(); await aguarda("h_ganho")
	await aguarda("obra"); await seg(0.5); ok(j.lugares.barracas.size() == 1, "vejo a barraca"); var h := float(await aguarda("dormiu", 120.0)); await seg(1.5); ok(absf(j.ceu.hora - h) < 0.3, "acordei na mesma hora (%.2f e %.2f)" % [j.ceu.hora, h]); marca("a_dormiu")
	await aguarda("fecha", 60.0); ok(await ate(func() -> bool: return main.jogo == null and main.telas.aberta == "mensagem", 25.0), "volto ao menu com aviso (%s)" % main.telas.aberta)
func atrasada() -> void:
	var t0 := Time.get_ticks_msec(); await ate(func() -> bool: return j.bonecos.size() == 2 and j.veiculos.size() == 3 and j.lugares.barracas.size() == 1, 12.0); print("o mundo de quem chega depois ficou completo em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	ok(j.bonecos.size() == 2, "vê os dois (%d)" % j.bonecos.size()); ok(j.veiculos.size() == 3, "vê os três veículos (%d)" % j.veiculos.size()); ok(j.lugares.barracas.size() == 1, "vê a barraca (%d)" % j.lugares.barracas.size()); var su := 0; for b: RefCounted in j.fauna.todos: if b.sumido: su += 1
	ok(su >= 1, "sabe do animal já recolhido (%d)" % su); marca("b_ok"); var h := float(await aguarda("dormiu", 60.0)); await seg(1.5); ok(absf(j.ceu.hora - h) < 0.3, "acordou na mesma hora"); marca("b_dormiu"); await aguarda("b_sai"); main.terminar(); ok(await ate(func() -> bool: return main.telas.aberta == "inicio", 20.0), "sai da sala e volta ao menu")
