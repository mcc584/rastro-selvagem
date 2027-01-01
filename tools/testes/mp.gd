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
## O que vem pela rede demora o que a conexão quiser: olha até chegar, no máximo CHEGA segundos, em vez de esperar um tempo fixo e olhar uma vez só.
const CHEGA := 10.0
func chega(c: Callable) -> bool: return await ate(c, CHEGA)
func v3(s: String) -> Vector3: var p := s.split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))
func tx(p: Vector3) -> String: return "%.3f,%.3f,%.3f" % [p.x, p.y, p.z]
func fecha() -> void: j.telas.fechar(); await quadros(4)
## Barracas e torres montadas que este jogo mostra, sem contar as torres do mapa.
func obras() -> Array: return [j.lugares.barracas.size(), j.lugares.torres.filter(func(t: Dictionary) -> bool: return t.obra).size()]
func guardadas() -> int: return pf.mapa(arg("mapa", "pantanal")).obras.size()
## A barraca e a torre que o amigo já tinha no perfil, a 100 m uma da outra, ao lado do último posto: longe de tudo o que ele faz antes de ir até elas.
func antigas() -> Array:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s/mapa.json" % arg("mapa", "pantanal"))).sites[5]; return [{"t": "barraca", "x": s.x - 100.0, "z": s.z, "a": 1.0}, {"t": "torre", "x": s.x - 100.0, "z": s.z + 100.0, "a": 0.0}]
func roda() -> void:
	papel = arg("papel", "host"); D = arg("pasta", D); pf = root.get_node("Perfil"); R = root.get_node("Rede"); root.get_node("Cfg").nome = {"host": "Ana", "a": "Bruno", "b": "Carla"}[papel]; R.falou.connect(func(n: String, m: String) -> void: falas.append(n + "|" + m))
	pf.d = pf.novo(); pf.d.veic = ["quadriciclo", "jipe"]; pf.d.armas = ["cascavel", "serrana"]; pf.d.equip[0] = "serrana"; pf.d.mun["3006_sp"] = 60; pf.d.usa_mun["serrana"] = "3006_sp"; pf.d.carreg["serrana"] = 5; pf.d.dinheiro = 1000; if papel == "a": pf.mapa(arg("mapa", "pantanal")).obras = antigas()
	if papel == "host": await host()
	else: await cliente()
func host() -> void:
	main._comecar({"bioma": arg("mapa", "pantanal"), "hora": 9.0, "clima": "limpo", "semente": 77, "sala": true}); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and R.online and main.telas.aberta == "pausa", 60.0), "sala aberta"); j = main.jogo; await fecha(); marca("sala")
	ok(await ate(func() -> bool: return j.bonecos.size() == 1, 60.0), "amigo entrou"); var ia: int = j.bonecos.keys()[0]; await aguarda("a_pronto"); print("jogadores: ", R.jogadores); ok(R.nome(ia) == "Bruno", "nome do amigo: " + R.nome(ia))
	var pa := v3(await aguarda("a_pos")); await chega(func() -> bool: return j.bonecos[ia].global_position.distance_to(pa) < 0.6); ok(j.bonecos[ia].global_position.distance_to(pa) < 0.6, "posição do amigo (%.2f m de erro)" % j.bonecos[ia].global_position.distance_to(pa)); marca("viu_a")
	# mesmos animais no mesmo lugar
	var l := PackedStringArray(); for b: RefCounted in j.fauna.todos: l.append("%s;%d;%.3f" % [b.f.sp, b.f.seed, b.f.q])
	marca("fauna", "\n".join(l)); var perto: RefCounted = null; var md := INF
	for b: RefCounted in j.fauna.todos: var d: float = b.pos.distance_to(pa); if not b.sumido and not b.morto() and d < md and b.f.sp != "jacare": md = d; perto = b
	marca("bicho", "%d" % perto.id); await aguarda("a_perto"); await seg(0.5); marca("bicho_pos", tx(perto.pos)); await aguarda("a_viu_bicho")
	# conversa e clima
	R.falar("Oi, pessoal"); await seg(0.5); j.mudar_clima("chuva"); j.ceu.hora = 15.0; R.tempo.rpc(j.ceu.hora, j.ceu.clima, j.ceu.vento_dir); marca("clima"); await aguarda("a_clima")
	# o anfitrião dirige e o amigo vai de carona
	j.trazer_veiculo("jipe", j.lugares.sites[0]); await seg(1.0); var v: RigidBody3D = null; for k: int in j.veiculos: if j.veiculos[k].dono == 1: v = j.veiculos[k]
	ok(v != null, "jipe do anfitrião"); j._pedir_banco(v, 0); await seg(0.4); marca("jipe", str(v.id)); await aguarda("a_carona"); ok(v.ocupa.size() == 2, "dois no jipe: %s" % str(v.ocupa)); ok(not j.trazer_veiculo("jipe", j.lugares.sites[0]) and j.veiculos.get(v.id) == v and v.ocupa.size() == 2, "não leva embora o jipe com o amigo dentro"); var p0 := v.global_position; Input.action_press("frente"); await seg(4.0); Input.action_release("frente"); Input.action_press("pular"); await seg(2.0); Input.action_release("pular"); print("jipe andou ", p0.distance_to(v.global_position)); ok(p0.distance_to(v.global_position) > 12.0, "jipe andou"); await seg(0.8); marca("jipe_pos", tx(v.global_position)); await aguarda("a_desceu"); ok(await chega(func() -> bool: return v.ocupa.size() == 1), "amigo desceu"); j.sair_veiculo(); await seg(0.3); ok(j.eu.veic == null, "anfitrião desceu"); marca("h_desceu")
	# o amigo dirige o próprio quadriciclo
	var idq := int(await aguarda("a_quad")); var q: RigidBody3D = j.veiculos.get(idq); ok(q != null and q.dono == ia, "quadriciclo do amigo existe aqui"); var fim := v3(await aguarda("a_quad_pos")); await chega(func() -> bool: return q and q.global_position.distance_to(fim) < 1.0); ok(q and q.global_position.distance_to(fim) < 1.0, "quadriciclo no mesmo lugar (%.2f m)" % (q.global_position.distance_to(fim) if q else -1.0)); marca("h_viu_quad")
	# caça dividida: o anfitrião acerta o primeiro tiro no estômago, o amigo termina
	var al: RefCounted = j.fauna.todos[int(await aguarda("a_alvo"))]; j.fauna.ferir(al, {"orgaos": {"estomago": 1}, "hemo": 0.004, "morte": false}, "3006_sp", 1, j.eu.global_position, 60.0); var d0: int = pf.d.dinheiro; marca("h_feriu"); ok(await ate(func() -> bool: return al.morto(), 40.0), "o tiro do amigo derrubou"); print("danos ", al.danos, " dono ", al.dono == ia); ok(await ate(func() -> bool: return al.sumido, 40.0), "amigo recolheu"); await chega(func() -> bool: return int(pf.d.dinheiro) > d0); var g: int = int(pf.d.dinheiro) - d0; print("anfitrião recebeu ", g); marca("h_ganho", str(g)); ok(g > 0, "quem ajudou também recebe")
	# o anfitrião arma uma barraca, o amigo outra e uma torre, e só depois chega a terceira pessoa
	j.construir("barraca", j.land.at(j.lugares.sites[0].p + Vector3(70, 0, 30)), 0.3); marca("obra"); await aguarda("a_obra"); ok(await chega(func() -> bool: return obras() == [2, 1]), "vejo o que o amigo montou %s" % str(obras()))
	# o que o amigo já tinha guardado aparece quando ele chega perto: a torre, a pé, antes de a terceira pessoa entrar; a barraca, viajando, com ela já aqui
	marca("vai_torre"); await aguarda("a_torre"); ok(await chega(func() -> bool: return obras() == [2, 2]), "o amigo chegou a pé na torre que já tinha e eu a vejo %s" % str(obras())); marca("obras"); ok(await ate(func() -> bool: return j.bonecos.size() == 2, 90.0), "a terceira pessoa entrou"); await aguarda("b_ok"); await fecha(); marca("vai_barraca"); await aguarda("a_barraca"); ok(await chega(func() -> bool: return obras() == [3, 2]), "o amigo viajou até a barraca que já tinha e eu a vejo %s" % str(obras())); await aguarda("b_viu_barraca")
	# o amigo sai e volta com as obras dele já no perfil: ninguém fica com obra repetida nem a menos
	marca("a_sai"); ok(await ate(func() -> bool: return j.bonecos.size() == 1, 20.0), "o amigo saiu"); ok(obras() == [3, 2], "o que é dele continua aqui %s" % str(obras())); marca("a_saiu"); ok(await ate(func() -> bool: return j.bonecos.size() == 2, 60.0), "o amigo voltou"); await aguarda("a_voltou"); await aguarda("b_viu_voltar"); ok(obras() == [3, 2], "com o amigo de volta, as mesmas obras %s" % str(obras())); await fecha()
	# dormir pula a hora para todos
	j.descansar(21.0); await ate(func() -> bool: return j.livre and absf(j.ceu.hora - 21.0) < 0.3, 12.0); marca("dormiu", "%.3f" % j.ceu.hora); await aguarda("a_dormiu"); await aguarda("b_dormiu")
	# um sai, depois a sala fecha
	marca("b_sai"); ok(await ate(func() -> bool: return j.bonecos.size() == 1, 15.0), "quem sai some do mapa (%d)" % j.bonecos.size()); print("falas: ", falas); ok(await chega(func() -> bool: return falas.any(func(s: String) -> bool: return s.contains("Carla"))), "aviso de saída"); await vaivem(); marca("fecha"); await seg(0.5); main.terminar(); await ate(func() -> bool: return main.telas.aberta == "inicio", 20.0); ok(main.telas.aberta == "inicio", "anfitrião volta ao menu"); await seg(4.0)
	# as obras dos amigos não ficam para a próxima caçada
	ok(guardadas() == 1, "o meu perfil guarda só a minha obra (%d)" % guardadas()); main._comecar({"bioma": arg("mapa", "pantanal"), "hora": 9.0, "clima": "limpo", "semente": 77, "sala": false}); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 60.0), "abri o mapa de novo"); j = main.jogo; ok(obras() == [1, 0], "sozinho, só a minha barraca %s" % str(obras()))
## Quem entra e sai sem parar, sempre com outro número, não enche o mapa, não leva embora o que os amigos montaram, antes ou depois, nem impede quem ficou
## de montar.
func vaivem() -> void:
	var t0 := Time.get_ticks_msec(); var h: Vector3 = j.lugares.sites[0].p; var chao := {}      # lugar de cada torre -> o piso que havia ali antes dela
	var em := func(i: int, k: int) -> Vector3: return j.land.at(Vector3(i * 15.0 - 600.0, 0, k * 15.0 - 600.0))
	var tem := func(l: String, p: Vector3) -> bool: return j.lugares[l].any(func(b: Dictionary) -> bool: return Vector2(b.p.x - p.x, b.p.z - p.z).length() < 0.2)
	for i in 40:
		for k in 20:
			var p: Vector3 = em.call(i, k); if k % 4 == 3: chao[p] = j.lugares.piso(p.x, p.z, p.y + 5.3)
			R._monta(9000 + i, "torre" if k % 4 == 3 else "barraca", p, 0.0)
		R._saiu(9000 + i)
	print("40 pessoas montaram 20 obras cada e saíram: ficaram %s, em %d ms" % [str(obras()), Time.get_ticks_msec() - t0])
	R._chegaram[8000] = t0 - 60000; R._monta(8000, "barraca", em.call(42, 0), 0.0); R._saiu(8000); await quadros(3)      # um amigo que estava na sala há um minuto e saiu depois deles
	var o := obras(); ok(o[0] + o[1] <= 1 + 60, "quem entra e sai enche o mapa: %s" % str(o)); var ar := 0
	for p: Vector3 in chao: if not tem.call("torres", p) and absf(j.lugares.piso(p.x, p.z, p.y + 5.3) - chao[p]) > 0.05: ar += 1
	ok(ar == 0, "a torre some e o piso dela fica no ar em %d lugares" % ar)
	for q: Array in [["barracas", h + Vector3(70, 0, 30)], ["barracas", h + Vector3(91, 0, 45)], ["torres", h + Vector3(85, 0, 54)], ["barracas", em.call(42, 0)]]: ok(tem.call(q[0], q[1]), "sumiu obra de quem jogava direito: %s" % str(q))
	for k in 100: R._monta(j.bonecos.keys()[0], "barraca", em.call(k, 80), 0.0)
	ok(obras()[0] == o[0] + 60, "quem ficou na sala ainda monta, até 60 (%d)" % (obras()[0] - o[0]))
func cliente() -> void:
	await aguarda("sala" if papel == "a" else "obras", 120.0)
	if not await entra(): return
	if papel == "a": await amigo()
	else: await atrasada()
func entra() -> bool:
	var porta := int(arg("porta", "24690")); var e: String = R.entrar(("127.0.0.1" if porta == 24690 else "127.0.0.1:%d" % porta) if papel == "a" else R.codigo("127.0.0.1", porta)); ok(e == "", "entrar: " + e); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 60.0), "entrou no mapa"); j = main.jogo
	if not j: return false
	await seg(0.6); ok(j.telas.aberta == "", "sem tela aberta (%s)" % j.telas.aberta); return true
func carros() -> Array: return j.veiculos.values().map(func(q: RigidBody3D) -> int: return q.get_instance_id())
## O veículo número n é outro, que não estava em "antes", e está na garagem do posto s. Trazer um veículo repete o número do que já existia.
func novo(n: int, antes: Array, s: int) -> bool: var q: RigidBody3D = j.veiculos.get(n); return q != null and not q.get_instance_id() in antes and q.global_position.distance_to(j.lugares.sites[s].p) < 40.0
func amigo() -> void:
	var c: Node3D = j.eu; marca("a_pronto"); ok(await chega(func() -> bool: return j.bonecos.size() == 1), "vê o anfitrião"); var s: Transform3D = j.lugares.sites[0].nasce; c.colocar(Transform3D(s.basis, s.origin + s.basis.x * 3.0)); await seg(0.8); marca("a_pos", tx(c.global_position)); await aguarda("viu_a")
	var l := (await aguarda("fauna")).split("\n"); var dif := 0; for i in j.fauna.todos.size(): var b: RefCounted = j.fauna.todos[i]; if l[i] != "%s;%d;%.3f" % [b.f.sp, b.f.seed, b.f.q]: dif += 1
	ok(dif == 0 and l.size() == j.fauna.todos.size(), "mesmos animais (%d diferentes)" % dif)
	var bi: RefCounted = j.fauna.todos[int(await aguarda("bicho"))]; var pr: Vector3 = bi.pos + Vector3(120, 0, 0); c.colocar(Transform3D(Basis.IDENTITY, pr)); await seg(2.5); marca("a_perto"); var bp := v3(await aguarda("bicho_pos")); ok(await chega(func() -> bool: return bi.pos.distance_to(bp) < 3.0), "animal no mesmo lugar (%.2f m)" % bi.pos.distance_to(bp)); marca("a_viu_bicho")
	await aguarda("clima"); ok(await chega(func() -> bool: return j.ceu.clima == "chuva" and absf(j.ceu.hora - 15.0) < 0.2), "clima e hora iguais (%s %.2f)" % [j.ceu.clima, j.ceu.hora]); ok(await chega(func() -> bool: return falas.has("Ana|Oi, pessoal")), "conversa chegou: %s" % str(falas)); var antes := carros(); marca("a_clima")
	var vid := int(await aguarda("jipe")); ok(await chega(func() -> bool: return novo(vid, antes, 0)), "vê o jipe"); var v: RigidBody3D = j.veiculos.get(vid); if not v: return
	c.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * 1.8)); await seg(0.8); j._pedir_banco(v, 1); ok(await chega(func() -> bool: return c.veic == v and c.banco == 1), "sentou na carona"); marca("a_carona"); var pj := v3(await aguarda("jipe_pos")); ok(await chega(func() -> bool: return v.global_position.distance_to(pj) < 1.0), "carona no mesmo lugar (%.2f m)" % v.global_position.distance_to(pj)); ok(c.cam.global_position.distance_to(v.global_position) < 2.5, "câmera no jipe"); j.sair_veiculo(); ok(await chega(func() -> bool: return c.veic == null), "desceu"); marca("a_desceu"); await aguarda("h_desceu")
	# o quadriciclo novo tem o número do que ficou na sede: quando um pacote se perde, a posição dele chega antes e leva o velho para lá, que some em seguida. Espera o novo
	antes = carros(); var meu: int = R.id() * 10 % 2000000000 + 1
	j.trazer_veiculo("quadriciclo", j.lugares.sites[1]); ok(await chega(func() -> bool: return novo(meu, antes, 1)), "meu quadriciclo chegou"); var q: RigidBody3D = j.veiculos.get(meu); if not q: return
	c.colocar(Transform3D(Basis.IDENTITY, q.global_position + q.global_basis.x * -1.3)); await seg(0.8); j._pedir_banco(q, 0); ok(await chega(func() -> bool: return c.veic == q and q.meu), "dirijo meu quadriciclo"); marca("a_quad", str(q.id)); var p0 := q.global_position; Input.action_press("frente"); await seg(3.0); Input.action_release("frente"); Input.action_press("pular"); await seg(2.2); Input.action_release("pular"); ok(p0.distance_to(q.global_position) > 8.0, "andei %.1f m" % p0.distance_to(q.global_position)); marca("a_quad_pos", tx(q.global_position)); await aguarda("h_viu_quad"); j.sair_veiculo(); await seg(0.5)
	var al: RefCounted = null; for b: RefCounted in j.fauna.todos: if b.f.sp in ["pantaneiro", "capivara", "agua", "cervo", "impala"] and not b.morto() and not b.sumido and j.land.depth(b.pos.x, b.pos.z) < 0.1: al = b; break
	c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(70, 0, 0))); await seg(1.5); marca("a_alvo", str(al.id)); await aguarda("h_feriu"); ok(await chega(func() -> bool: return al.ferido()), "vejo o animal ferido"); var d0: int = pf.d.dinheiro
	# tiro certeiro calculado: coração
	var de: Vector3 = al.centro() + Vector3(20, 3, 0); j.bal.disparar(de, (al.centro() - de).normalized(), "3006_sp", R.id(), true); await seg(0.5); if not al.morto(): R.feriu.rpc_id(1, al.id, al.ger, {"orgaos": {"coracao": 1}, "hemo": 0.3, "morte": false}, "3006_sp", 70.0, de)
	ok(await ate(func() -> bool: return al.morto(), 25.0), "caiu para mim também"); c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(1.0, 0, 0))); await seg(0.8); await chega(func() -> bool: return j._ver_acao().get("tipo", "") == "colher"); var ac: Dictionary = j._ver_acao(); ok(ac.get("tipo", "") == "colher", "posso recolher (%s)" % ac.get("tipo", "")); j.usar(); ok(await chega(func() -> bool: return j.telas.aberta == "colheita"), "tela da colheita"); print("eu recebi ", int(pf.d.dinheiro) - d0); ok(int(pf.d.dinheiro) > d0, "recebi pela caça"); await fecha(); await aguarda("h_ganho")
	await aguarda("obra"); ok(await chega(func() -> bool: return obras() == [2, 1]), "vejo a barraca dele e as minhas duas %s" % str(obras())); var o: Vector3 = j.land.at(j.lugares.sites[0].p + Vector3(85, 0, 45)); c.colocar(Transform3D(Basis.IDENTITY, o)); await seg(0.8); j.construir("barraca", o + Vector3(6, 0, 0), 0.7); j.construir("torre", o + Vector3(0, 0, 9), 2.0); marca("a_obra")
	# as que já tinha: corre até a torre, saindo de 68 m, e viaja até a barraca como quem clica nela no mapa
	var tg: Vector3 = j.land.at(j.lugares.sites[5].p + Vector3(-100, 0, 100)); var bg: Dictionary = j.lugares.barracas[0]
	await aguarda("vai_torre"); c.colocar(Transform3D(Basis.looking_at(Vector3.RIGHT), tg + Vector3(-68, 0, 0))); await seg(0.3); for k: String in ["frente", "correr"]: Input.action_press(k)
	ok(await ate(func() -> bool: return c.global_position.distance_to(tg) < 56.0, 12.0), "corri até a torre (faltam %.0f m)" % c.global_position.distance_to(tg)); for k: String in ["frente", "correr"]: Input.action_release(k)
	marca("a_torre"); await aguarda("vai_barraca", 120.0); await ate(func() -> bool: return not j.perigo(), 20.0); j.viajar(bg.nasce, "Barraca"); ok(await ate(func() -> bool: return not j._viagem and c.global_position.distance_to(bg.p) < 6.0, 8.0), "viajei até a barraca (%.0f m dela)" % c.global_position.distance_to(bg.p)); marca("a_barraca")
	# sai e volta. O perfil é lido de novo do disco, como quem fechou o jogo e abriu outra vez
	await aguarda("a_sai", 120.0); main.terminar(); ok(await ate(func() -> bool: return main.telas.aberta == "inicio" and not R.online, 20.0), "saí da sala"); pf.carregar(); ok(guardadas() == 4, "as minhas quatro obras ficaram guardadas (%d)" % guardadas()); await aguarda("a_saiu")
	if not await entra(): return
	j.eu.colocar(Transform3D(Basis.IDENTITY, (bg.p + tg) * 0.5)); await chega(func() -> bool: return j.bonecos.size() == 2 and obras() == [3, 2]); await seg(3.0); ok(obras() == [3, 2], "voltei e vejo as mesmas obras %s" % str(obras())); marca("a_voltou"); var h := float(await aguarda("dormiu", 120.0)); ok(await chega(func() -> bool: return absf(j.ceu.hora - h) < 0.3), "acordei na mesma hora (%.2f e %.2f)" % [j.ceu.hora, h]); marca("a_dormiu")
	await aguarda("fecha", 60.0); ok(await ate(func() -> bool: return main.jogo == null and main.telas.aberta == "mensagem", 25.0), "volto ao menu com aviso (%s)" % main.telas.aberta)
func recolhidos() -> int: return j.fauna.todos.filter(func(b: RefCounted) -> bool: return b.sumido).size()
func atrasada() -> void:
	var t0 := Time.get_ticks_msec(); await ate(func() -> bool: return j.bonecos.size() == 2 and j.veiculos.size() == 3 and obras() == [2, 2] and recolhidos() >= 1, 12.0); print("o mundo de quem chega depois ficou completo em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	ok(j.bonecos.size() == 2, "vê os dois (%d)" % j.bonecos.size()); ok(j.veiculos.size() == 3, "vê os três veículos (%d)" % j.veiculos.size()); ok(obras() == [2, 2], "vê as duas barracas e as duas torres, com a que o amigo já tinha %s" % str(obras())); var su := recolhidos()
	ok(su >= 1, "sabe do animal já recolhido (%d)" % su); marca("b_ok"); await aguarda("a_barraca", 60.0); ok(await chega(func() -> bool: return obras() == [3, 2]), "o amigo viajou até a barraca que já tinha e eu a vejo %s" % str(obras())); marca("b_viu_barraca")
	await aguarda("a_voltou", 90.0); await seg(0.5); ok(guardadas() == 0, "nada disso entra no meu perfil"); ok(await chega(func() -> bool: return obras() == [3, 2]), "o amigo voltou e as obras são as mesmas %s" % str(obras())); marca("b_viu_voltar"); var h := float(await aguarda("dormiu", 60.0)); ok(await chega(func() -> bool: return absf(j.ceu.hora - h) < 0.3), "acordou na mesma hora"); marca("b_dormiu"); await aguarda("b_sai"); main.terminar(); ok(await ate(func() -> bool: return main.telas.aberta == "inicio", 20.0), "sai da sala e volta ao menu"); await ate(func() -> bool: return not R.has_method("despedindo") or not R.despedindo(), 4.0)      # o teste acaba sem passar por sair_de_vez(), que espera por isto
