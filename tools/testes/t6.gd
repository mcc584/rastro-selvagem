extends "base.gd"
## capotar e desvirar, motor afogado, bater, descer andando, foto, taxidermia, conversa, limites do mapa
var pf: Node
func ate(c: Callable, n: int) -> bool:
	for i in n:
		if c.call(): return true
		await physics_frame
	return c.call()
func toca(a: String) -> void: Input.action_press(a); await quadros(2); Input.action_release(a); await quadros(2)
func carro(m: String) -> RigidBody3D:
	j.trazer_veiculo(m, j.lugares.sites[0]); await fisica(40); return j.veiculos.values()[0]
func roda() -> void:
	pf = root.get_node("Perfil"); pf.d = pf.novo(); pf.d.veic = ["quadriciclo", "jipe"]; pf.d.dinheiro = 9000
	if not await abre(arg("mapa", "serra"), 9.0, "limpo"): return
	var L: Node3D = j.land
	for m: String in ["quadriciclo", "jipe"]:
		var v: RigidBody3D = await carro(m); ok(v.modelo == m, "é o " + m); j._pedir_banco(v, 0); await quadros(4); ok(j.eu.veic == v and v.motorista == j.meu_id, m + ": ao volante")
		# descer andando não deixa
		v.linear_velocity = -v.global_basis.z * 9.0; await fisica(3); j.sair_veiculo(); ok(j.eu.veic == v, m + ": não desce a 9 m/s"); v.linear_velocity = Vector3.ZERO; await fisica(5)
		# capota
		var p0: Vector3 = v.global_position; v.global_transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.97), p0 + Vector3(0, 2.4, 0)); v.angular_velocity = Vector3.ZERO; await fisica(240); print(m, " capotado: up ", v.global_basis.y.y, " alt ", v.global_position.y - L.height(v.global_position.x, v.global_position.z), " virado ", v.virado, " vida ", j.eu.saude)
		ok(v.global_position.is_finite(), m + ": posição finita"); ok(v.global_basis.y.y < 0.45, m + ": ficou capotado (%.2f)" % v.global_basis.y.y); j.sair_veiculo(); await quadros(5); ok(j.eu.veic == null, m + ": desce mesmo capotado")
		var de: float = j.eu.global_position.distance_to(v.global_position); ok(de < 4.0 and absf(j.eu.global_position.y - L.height(j.eu.global_position.x, j.eu.global_position.z)) < 2.2, m + ": desceu do lado (%.1f m, %.2f do chão)" % [de, j.eu.global_position.y - L.height(j.eu.global_position.x, j.eu.global_position.z)])
		# acha a ação de desvirar olhando para ele
		var ac := {}
		for g in 8:
			var a := g * TAU / 8.0; var q: Vector3 = v.global_position + Vector3(cos(a), 0, sin(a)) * 2.3; q.y = L.height(q.x, q.z); j.eu.colocar(Transform3D(Basis.IDENTITY, q)); await fisica(4); var o: Vector3 = v.global_position + Vector3(0, 0.4, 0) - (j.eu.global_position + Vector3(0, j.eu.olho, 0)); j.eu.yaw = atan2(-o.x, -o.z); j.eu.pitch = asin(clampf(o.normalized().y, -1, 1)); await quadros(3); ac = j._ver_acao(); if ac.get("tipo", "") == "desvira": break
		ok(ac.get("tipo", "") == "desvira", m + ": aparece Desvirar (%s)" % ac.get("tipo", "")); j.usar(); await fisica(120); ok(v.global_basis.y.y > 0.8, m + ": voltou às rodas (%.2f)" % v.global_basis.y.y); ok(v.linear_velocity.length() < 0.6, m + ": parado depois")
		# água funda: afoga o motor e religa no seco
		j._pedir_banco(v, 0); await quadros(4); var fundo := Vector3.INF
		for i in 60000:
			var x := randf_range(-1900, 1900); var z := randf_range(-1900, 1900); var dd: float = L.depth(x, z); if dd > 1.9 and dd < 3.0: fundo = Vector3(x, 0, z); break
		ok(fundo != Vector3.INF, "achou água funda"); var seco: Transform3D = v.global_transform; v.colocar(Transform3D(Basis.IDENTITY, fundo)); await fisica(60); ok(v.afogado > 0.0 and not v.ligado, m + ": motor afoga na água funda (%.1f m)" % L.depth(fundo.x, fundo.z)); await fisica(240); ok(v.global_position.y > L.height(v.global_position.x, v.global_position.z) - 0.6 and v.global_position.is_finite(), m + ": não some embaixo do chão"); v.colocar(seco); ok(await ate(func() -> bool: return v.ligado, 420), m + ": religa no seco")
		# batida forte machuca, mas não trava
		j.eu.saude = 100.0; v.linear_velocity = Vector3.ZERO; j._bateu(v, 14.0); await quadros(2); ok(j.eu.saude < 90.0 and j.eu.saude > 20.0, m + ": batida machuca (%.0f)" % j.eu.saude); j.eu.saude = 100.0
		# borda do mapa
		v.colocar(Transform3D(Basis.IDENTITY, Vector3(2025, 0, 0))); v.linear_velocity = Vector3(18, 0, 0); await fisica(300); ok(v.global_position.x < 2047.0 and v.global_position.is_finite(), m + ": a borda segura (%.0f)" % v.global_position.x)
		v.colocar(seco); await fisica(30); v.linear_velocity = Vector3.ZERO; await fisica(10); j.sair_veiculo(); await quadros(4); ok(j.eu.veic == null, m + ": desceu")
	# a pé na borda
	j.eu.colocar(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(2015, 0, 40))); await fisica(5); j.eu.yaw = -PI / 2; Input.action_press("frente"); Input.action_press("correr"); await fisica(500); Input.action_release("frente"); Input.action_release("correr"); print("borda a pé ", j.eu.global_position); ok(j.eu.global_position.x < 2046.0, "a pé a borda segura")
	# foto
	var bi: RefCounted = null
	for b: RefCounted in j.fauna.todos: if not b.sumido and b.f.sp in ["cervo", "impala", "pantaneiro"] and L.depth(b.pos.x, b.pos.z) < 0.0: bi = b; break
	var viu := false
	for g in 16:
		var a := g * TAU / 16.0; var q: Vector3 = bi.pos + Vector3(cos(a), 0, sin(a)) * 30.0; q.y = L.height(q.x, q.z); if L.depth(q.x, q.z) > 0.2: continue
		j.eu.colocar(Transform3D(Basis.IDENTITY, q)); await quadros(6); j._entrar_foto(); await quadros(2); j._foto_f = 14.0; var o: Vector3 = bi.centro() - j.eu.cam.global_position; j.eu.yaw = atan2(-o.x, -o.z); j.eu.pitch = asin(clampf(o.normalized().y, -1, 1)); await quadros(4)
		if j.fotografados().has(bi): viu = true; break
		j.sair_foto()
	ok(viu, "enxerga o animal na foto"); ok(j.foto and not j.hud.visible, "modo foto ligado"); var p: Vector3 = j.eu.global_position; Input.action_press("frente"); await fisica(30); Input.action_release("frente"); ok(p.distance_to(j.eu.global_position) > 0.4, "anda com a câmera na mão (%.2f m)" % p.distance_to(j.eu.global_position)); toca("agachar"); await fisica(20); ok(j.eu.post == 1, "agacha com a câmera"); toca("agachar"); await fisica(20); j.sair_foto(); await quadros(2); ok(not j.foto and j.hud.visible and j.eu.cam.attributes == null, "saiu da foto")
	# taxidermia pela tela da colheita
	var Sp: GDScript = load("res://scripts/species.gd"); var r := RandomNumberGenerator.new(); r.seed = 3; var f: Dictionary = {}
	for i in 900: var g: Dictionary = Sp.cria("cervo", r, true); if f.is_empty() or g.q > f.q: f = g
	pf.d.dinheiro = 9000; j.colheita({"id": 0, "f": f, "fe": [{"o": {"coracao": 1}, "mun": "3006_sp", "dist": 140.0, "quem": j.meu_id}], "seg": 4.0, "danos": {j.meu_id: 1.0}, "dono": j.meu_id, "quem": j.meu_id}); await quadros(4); ok(j.telas.aberta == "colheita", "abre a colheita")
	var bt: Array = []; for b: Node in j.telas.find_children("*", "Button", true, false): if b.is_visible_in_tree(): bt.append([b.text if b.text != "" else str(b.get_meta("t", "")), b])
	print("botões: ", bt.map(func(x: Array) -> String: return x[0])); var nt: int = pf.d.trofeus.size(); var din: int = pf.d.dinheiro
	for b: Array in bt: if str(b[0]).to_lower().contains("empalhar por") or str(b[0]).to_lower().contains("salão") or str(b[0]).to_lower().contains("expor") or str(b[0]).to_lower().contains("empalhar"): b[1].pressed.emit(); break
	await quadros(4); ok(pf.d.trofeus.size() == nt + 1, "troféu foi para o salão"); ok(pf.d.dinheiro < din, "taxidermia custou %d" % (din - int(pf.d.dinheiro))); ok(j.telas.aberta == "", "voltou ao jogo (%s)" % j.telas.aberta)
