extends "base.gd"
## som do motor e dos pneus: contínuo enquanto dirige, sem ligar e desligar, e calado depois de descer; argumento --mapa abre a caçada
func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 9.0), "carregar"); var So: Node = root.get_node("Som"); var e: Node3D = j.eu
	for m: String in ["quadriciclo", "jipe"]:
		root.get_node("Perfil").d.veic = [m]; j.trazer_veiculo(m, j.lugares.sites[0]); await fisica(40); var v: RigidBody3D = null
		for q: RigidBody3D in j.veiculos.values(): if q.modelo == m: v = q
		j._pedir_banco(v, 0); await fisica(20); var d: Dictionary = So._motores.get(v, {}); ok(d.size() == 4, m + ": quatro sons (%d)" % d.size())
		var falhas := {}; var mudo := 0; var rolou := 0
		Input.action_press("frente")
		for i in 300:
			await process_frame
			var algum := false
			for k: String in d:
				var t: bool = d[k].playing
				if not t and d[k].volume_db > -40.0: falhas[k] = int(falhas.get(k, 0)) + 1      # devia estar soando e está parado
				if t and k != "rola": algum = true
				if t and k == "rola": rolou += 1
			if not algum: mudo += 1
		Input.action_release("frente")
		ok(mudo == 0, "%s: motor calado em %d de 300 quadros" % [m, mudo]); ok(falhas.is_empty(), "%s: som não falha enquanto dirige (quadros parados: %s)" % [m, falhas]); ok(rolou > 150, "%s: pneu soa rodando (%d quadros)" % [m, rolou])
		v.linear_velocity = Vector3.ZERO; await fisica(10); j.sair_veiculo(); await fisica(90); var sobra := 0
		for k: String in d: if d[k].playing: sobra += 1
		ok(e.veic == null and (not v.ligado and sobra == 0 or v.ligado), "%s: depois de descer, ligado %s e %d sons" % [m, v.ligado, sobra])
	# o atalho dos testes e o convite pela linha de comando passam pela mesma função
	main._tira_jogo(); await quadros(6); main._argumentos(); ok(main._ocupado, "--mapa abre a caçada sozinho"); var n := 0
	while not (main.jogo and main.jogo.pronto) and n < 6000: await process_frame; n += 1
	ok(main.jogo != null and main.jogo.pronto and main.jogo.bioma == arg("mapa", "serra"), "a caçada pedida abriu"); await quadros(20)
