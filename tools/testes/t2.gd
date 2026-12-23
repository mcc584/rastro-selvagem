extends "base.gd"
## veículos: entrar, dirigir em cada bioma, frear, sair; primeira pessoa sempre
func roda() -> void:
	ok(await abre(arg("mapa", "serra")), "carregar"); var s: Dictionary = j.lugares.sites[0]; var pf: Node = root.get_node("Perfil"); pf.d.veic = ["quadriciclo", "jipe"]
	for m: String in ["quadriciclo", "jipe"]:
		j.trazer_veiculo(m, s); await fisica(90); ok(j.veiculos.size() == 1, "um veículo por jogador"); var v: RigidBody3D = j.veiculos.values()[0]; var p0 := v.global_position; var g: float = j.land.height(p0.x, p0.z); print(m, " parado: altura ", p0.y - g, " inclinado ", rad_to_deg(v.global_basis.y.angle_to(Vector3.UP)), " vel ", v.linear_velocity.length()); ok(absf(p0.y - g) < 1.2 and v.linear_velocity.length() < 0.3, m + " assenta no chão")
		j.eu.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * -1.2)); await fisica(3); j._pedir_banco(v, 0); await quadros(3); ok(j.eu.veic == v and v.motorista == 1 and v.meu, "sentar no " + m)
		Input.action_press("frente"); var mx := 0.0; var ruim := 0.0
		for i in 360: await physics_frame; mx = maxf(mx, v.vel); ruim = maxf(ruim, rad_to_deg(v.global_basis.y.angle_to(Vector3.UP)))
		var d := p0.distance_to(v.global_position); print("  6 s acelerando: andou ", d, " m, máxima ", mx * 3.6, " km/h, inclinou ", ruim, " marcha ", v.marcha, " rpm ", v.rpm); ok(d > 25.0, m + " anda")
		await process_frame; var cam: Vector3 = j.eu.cam.global_position; ok(cam.distance_to(v.global_position) < 2.2, "câmera dentro do veículo: %f" % cam.distance_to(v.global_position)); ok((-j.eu.cam.global_basis.z).dot(-v.global_basis.z) > 0.9, "olhando para a frente")
		Input.action_press("esquerda"); await fisica(60); Input.action_release("esquerda"); print("  virou: rolagem ", rad_to_deg(v.global_basis.y.angle_to(Vector3.UP)), " vel ", v.vel * 3.6); Input.action_release("frente")
		Input.action_press("tras"); var n := 0
		while absf(v.vel) > 0.5 and n < 400: await physics_frame; n += 1
		Input.action_release("tras"); print("  parou em ", n / 60.0, " s"); ok(n < 330, m + " freia"); Input.action_press("pular"); await fisica(40); Input.action_release("pular"); j.sair_veiculo(); await quadros(3); ok(j.eu.veic == null and v.motorista == 0, "sair do " + m); var e: Vector3 = j.eu.global_position; ok(absf(e.y - j.lugares.piso(e.x, e.z, e.y)) < 0.3 and e.distance_to(v.global_position) < 4.0, "ficou de pé ao lado"); await fisica(30)
