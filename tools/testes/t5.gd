extends "base.gd"
## torre, barraca, dormir, viajar, desmaiar, chamariz, clima, missões, troféu, compras e gravação
var pf: Node
func olha(p: Vector3) -> void:
	var e: Node3D = j.eu; var o: Vector3 = e.cam.global_position; var d := (p - o).normalized(); e.yaw = atan2(-d.x, -d.z); e.pitch = asin(d.y)
func espera(c: Callable, n: int) -> bool:
	while not c.call() and n > 0: await physics_frame; n -= 1
	return c.call()
func toca(a: String) -> void: Input.action_press(a); await quadros(2); Input.action_release(a); await quadros(2)
func igual(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float): return absf(float(a) - float(b)) < 0.0001 * maxf(1.0, absf(float(a)))
	if a is Array and b is Array:
		if a.size() != b.size(): return false
		for i in a.size(): if not igual(a[i], b[i]): return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size(): return false
		for k: Variant in a: if not b.has(str(k)) and not b.has(k) or not igual(a[k], b.get(k, b.get(str(k)))): return false
		return true
	return str(a) == str(b)
func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 8.0, "limpo"), "carregar"); pf = root.get_node("Perfil"); var e: Node3D = j.eu; var bi: String = j.bioma; var Ar: GDScript = load("res://scripts/armas.gd"); var Sp: GDScript = load("res://scripts/species.gd"); var Co: GDScript = load("res://scripts/contratos.gd"); var Cq: GDScript = load("res://scripts/conquistas.gd"); var Ce: GDScript = load("res://scripts/ceu.gd")
	# torres
	for k in mini(3, j.lugares.torres.size()):
		var t: Dictionary = j.lugares.torres[k]; e.colocar(Transform3D(Basis.IDENTITY, t.pe)); await fisica(4); olha(t.p + Vector3(0, 2, 0)); await quadros(2); var a: Dictionary = j._ver_acao(); ok(a.get("tipo", "") == "torre", "torre %d oferece subir (%s)" % [k, a.get("tipo", "")]); j.usar(); ok(await espera(func() -> bool: return e.na_torre, 400), "subiu na torre %d" % k); await fisica(60); var y0: float = e.global_position.y; ok(absf(y0 - t.y) < 0.6, "está na plataforma %d (%.2f de %.2f)" % [k, y0, t.y])
		for an in 4:
			e.yaw = an * PI * 0.5; Input.action_press("frente"); await fisica(70); Input.action_release("frente"); ok(e.global_position.y > float(t.y) - 0.6, "não cai da torre %d andando para %d" % [k, an])
		e.global_position = t.topo; await fisica(4); e.pitch = -0.5; await quadros(2); var b: Dictionary = j._ver_acao(); ok(b.get("tipo", "") == "desce", "torre oferece descer (%s)" % b.get("tipo", "")); j.usar(); ok(await espera(func() -> bool: return not e.na_torre and not e.preso, 400), "desceu"); await fisica(20); ok(absf(e.global_position.y - j.land.height(e.global_position.x, e.global_position.z)) < 0.4, "pés no chão")
	ok(pf.mapa(bi).torres.size() >= 3, "torres mapeadas")
	# barraca e torre próprias
	for it: String in ["barraca", "torre"]:
		pf.d.itens[it] = 1; e.item = it; var c: Vector3 = j.lugares.sites[0].p; var feito := false; var r := RandomNumberGenerator.new(); r.seed = 4
		for i in 300:
			var p := Vector3(c.x + r.randf_range(-300, 300), 0, c.z + r.randf_range(-300, 300))
			if p.distance_to(Vector3(c.x, 0, c.z)) < 70.0 or j.land.depth(p.x, p.z) > -0.2 or j.land.normal(p.x, p.z, 1.6).y < 0.97: continue
			e.colocar(Transform3D(Basis.IDENTITY, p)); await fisica(2); if e.colocando == "": e._usar_item()
			await quadros(2)
			if e.fant_ok: feito = true; break
		ok(feito, "achar lugar para " + it); if not feito: continue
		var n: int = pf.mapa(bi).obras.size(); await toca("atirar"); ok(pf.mapa(bi).obras.size() == n + 1 and pf.qtd(it) == 0, it + " montada"); await fisica(5)
		if it == "barraca":
			var ba: Dictionary = j.lugares.barracas[-1]; e.colocar(ba.nasce); await fisica(5); olha(ba.p + Vector3(0, 0.6, 0)); e.global_position = (ba.p as Vector3).lerp((ba.nasce as Transform3D).origin, 0.8); await quadros(3); var a: Dictionary = j._ver_acao(); ok(a.get("tipo", "") == "barraca", "barraca oferece descansar (%s)" % a.get("tipo", "")); j.usar(); await quadros(3); ok(j.telas.aberta == "descanso", "tela de descanso"); j.telas.fechar(); await quadros(3)
	# dormir e viajar
	j.descansar(20.0); await espera(func() -> bool: return j.livre and absf(j.ceu.hora - 20.0) < 0.5, 400); ok(absf(j.ceu.hora - 20.0) < 0.5, "dormiu até as 20 h (%.2f)" % j.ceu.hora); ok(j.livre, "controle volta depois de dormir")
	for k in j.lugares.sites.size():
		var s: Dictionary = j.lugares.sites[k]; j.viajar(s.nasce, s.nome, s.n); await espera(func() -> bool: return j._viagem, 20); await espera(func() -> bool: return j.livre, 500); await fisica(30); var p: Vector3 = e.global_position; ok(p.distance_to(s.nasce.origin) < 1.5, "viajou até %s (%.1f m)" % [s.nome, p.distance_to(s.nasce.origin)]); ok(absf(p.y - j.lugares.piso(p.x, p.z, p.y)) < 0.3, "de pé em " + s.nome)
		Input.action_press("frente"); await fisica(120); Input.action_release("frente"); ok(e.global_position.distance_to(p) > 2.5, "sai andando de %s (%.1f m)" % [s.nome, e.global_position.distance_to(p)]); e.colocar(Transform3D(Basis.IDENTITY, s.porta)); await fisica(4); var a: Dictionary = j._ver_acao(); ok(a.get("tipo", "") == "posto", "porta de %s abre (%s)" % [s.nome, a.get("tipo", "")])
	# desmaio
	var din: int = pf.d.dinheiro; e.levar(500.0, e.global_position + Vector3(3, 0, 0), "teste"); await fisica(3); ok(not e.vivo, "desmaiou"); ok(await espera(func() -> bool: return e.vivo and j.livre, 900), "acordou no posto"); ok(int(pf.d.dinheiro) == din - mini(int(din * 0.1), 500), "resgate cobrado (%d de %d)" % [din - int(pf.d.dinheiro), din])
	# chamariz e itens
	for c: String in ["ch_bramido", "ch_pio", "ch_grunhido", "ch_presa"]: pf.d.itens[c] = 1; e.cham = c; e.t_cham = 0.0; e._chamar(); await fisica(3); ok(e.t_cham > 5.0, "chamariz " + c)
	pf.d.itens.curativo = 2; e.saude = 30.0; e.item = "curativo"; e._usar_item(); ok(e.saude > 80.0, "curativo cura"); pf.d.itens.odor = 1; e.item = "odor"; e._usar_item(); ok(e.t_odor > 500.0, "neutralizador de cheiro")
	# clima e horas
	for k: String in Ce.TIPOS: j.ceu.set_clima(k, true); await fisica(40); ok(is_finite(j.ceu.chuva), "clima " + k)
	for h in 24: j.ceu.hora = float(h); await quadros(2)
	j.ceu.hora = 9.0; j.ceu.set_clima("limpo", true)
	# binóculo marca os bichos
	pf.d.itens.binoculo = 1; e._binoculo(true); await quadros(100); ok(e.bino, "binóculo"); var alvo: RefCounted = null; for q: RefCounted in j.fauna.todos: if q.no and not q.morto(): alvo = q; break
	if alvo:
		for i in 90: olha(alvo.centro()); await process_frame
		print("marcados: ", j.marcados.size())
	e._binoculo(false)
	# troféus: espécies diferentes na sala
	var rg := RandomNumberGenerator.new(); rg.seed = 3; var nt := 0
	for sp: String in ["cervo", "alce", "javali", "leao", "bufalo", "jacare", "urso", "impala"]:
		var f: Dictionary = Sp.cria(sp, rg, true); var ct: Dictionary = pf.contas(f, [{"o": {"coracao": 1}, "mun": "3006_sp", "dist": 80.0, "quem": 1}], 5.0, 1, 0); ok(int(ct.valor) > 0 and int(ct.xp) > 0, "conta de " + sp); pf.registrar(f, ct, bi, "3006_sp", 9.0); pf.d.dinheiro = 90000
		var reg: Dictionary = pf.d.colheitas[-1] if pf.d.has("colheitas") else {}; if reg.is_empty(): print("chaves do perfil ", pf.d.keys()); break
		if pf.expor(reg): nt += 1
	print("expostos ", nt); j.lugares.arrumar_trofeus(); await fisica(6)
	if nt:
		var sl: Dictionary = j.lugares.salao; e.colocar(Transform3D(Basis.IDENTITY, j.lugares.vaga(0).origin + Vector3(0, 0, 0))); await fisica(3); var kk: int = j.lugares.trofeu_perto(e.global_position); ok(kk >= 0, "acha o troféu"); j.telas.abrir("trofeu", {"k": maxi(kk, 0)}); await quadros(3); ok(j.telas.aberta == "trofeu", "tela do troféu"); j.telas.fechar(); await quadros(2)
	# compras: tudo
	pf.d.dinheiro = 500000; pf.d.nivel = 30; var nc := 0
	for q: Array in [["arma", Ar.ARMAS], ["luneta", Ar.LUNETAS], ["mun", Ar.MUN], ["item", Ar.ITENS], ["veic", Ar.VEICULOS]]:
		for id: String in q[1]:
			var tinha: bool = q[0] in ["arma", "luneta", "veic"] and pf.tem(id) or q[0] == "item" and not q[1][id].has("uso") and pf.tem(id); var er: String = pf.comprar(q[0], id); if not tinha: ok(er == "", "comprar %s: %s" % [id, er]); nc += 1
	print("compras ", nc, " sobrou ", pf.d.dinheiro); ok(int(pf.d.dinheiro) < 500000, "pagou")
	# missões do mapa: cumprir todas
	var feitas := 0
	while feitas < 40:
		var q: Dictionary = Co.atual(bi)
		if q.is_empty(): break
		var antes: String = q.t; var n := 0
		while n < 60 and not Co.atual(bi).is_empty() and Co.atual(bi).t == antes:
			var i := {"sp": (q.get("sp", ["cervo"]) as Array)[0] if q.get("sp") is Array and q.sp.size() else str(q.get("sp", "cervo")), "macho": true, "med": 5, "dist": 260.0, "tiros": 1, "hora": 22.0 if n % 2 else 9.0, "arma": "arco" if n % 3 == 0 else "ferrolho", "peso": 900.0}; Co.evento(bi, str(q.get("q", q.get("tipo", "caca"))), i); n += 1
		if n >= 60: print("missão parada: ", q); ok(false, "missão %s não conclui" % antes); break
		feitas += 1
	print("missões cumpridas: ", feitas, " andamento: ", Co.andamento(bi)); await quadros(4)
	Cq.checar(); await quadros(2); print("conquistas: ", pf.d.get("conquistas", [])); j.telas.abrir("diario", {"aba": "missoes"}); await quadros(3); j.telas.fechar(); await quadros(2)
	# grava e lê de volta
	pf.salvar(); var copia: Dictionary = pf.d.duplicate(true); pf.carregar(); var dif := []
	for k: String in copia: if not igual(copia[k], pf.d.get(k)): dif.append(k)
	ok(dif.is_empty(), "gravação igual (diferente: %s)" % str(dif)); await fisica(10)
	# trocar de mapa na mesma sessão
	for m: String in ["pantanal", "savana", "serra"]:
		if m == bi: continue
		main._tira_jogo(); await quadros(6); ok(await abre(m, 17.0, "chuva"), "abrir " + m); await fisica(60)
	main._tira_jogo(); await quadros(6); print("nós soltos: ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
