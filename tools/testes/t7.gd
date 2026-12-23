extends "base.gd"
## casas: entrar andando, usar cama, baú, loja, mapa e contratos, sair; torre: subir, entrar na cabine, atirar pelas janelas, descer; binóculo na mão
func anda(alvo: Vector3, seg: float, perto := 0.25) -> float:
	var e: CharacterBody3D = j.eu; Input.action_press("frente"); var parado := 0; var ant := e.global_position
	for i in int(seg * 60):
		var d := alvo - e.global_position; d.y = 0.0
		if d.length() < perto: break
		e.yaw = atan2(-d.x, -d.z); e.pitch = 0.0; await physics_frame
		if e.global_position.distance_to(ant) < 0.002: parado += 1
		else: parado = 0
		if parado > 25: break
		ant = e.global_position
	Input.action_release("frente"); await fisica(8); var r := alvo - e.global_position; r.y = 0.0; return r.length()
func olha(p: Vector3) -> void:
	var e: CharacterBody3D = j.eu; var d: Vector3 = p - (e.global_position + Vector3(0, e.olho, 0)); e.yaw = atan2(-d.x, -d.z); e.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await quadros(4)
func roda() -> void:
	ok(await abre(arg("mapa", "serra")), "carregar"); var lu: Node3D = j.lugares; var e: CharacterBody3D = j.eu; var so := int(arg("so", "-1"))
	print("pontos de uso: ", lu.usos.size()); ok(lu.usos.size() == 6 + 5 * 4, "26 pontos de uso no mapa: %d" % lu.usos.size())
	for k in lu.sites.size():
		if so >= 0 and k != so: continue
		var s: Dictionary = lu.sites[k]; var no: Node3D = s.no; var inf: Dictionary = load("res://scripts/prop_lib.gd").info("sede" if s.n == "sede" else "posto"); var D := float(inf.dim[1]); var L := func(x: float, z: float) -> Vector3: return no.transform * Vector3(x, 0, z)
		e.colocar(s.nasce); await fisica(4); var y0: float = no.position.y; ok(await anda(L.call(0.0, -D * 0.5 - 0.7), 6.0) < 0.3, s.nome + ": chegar à porta"); ok(await anda(L.call(0.0, -D * 0.5 + 0.9), 4.0) < 0.3, s.nome + ": passar pela porta"); ok(lu.dentro(e.global_position) and absf(e.global_position.y - y0) < 0.12, s.nome + ": dentro, no assoalho (%.2f)" % (e.global_position.y - y0))
		for u: Dictionary in lu.usos:
			if u.s != s: continue
			var c: Vector3 = L.call(0.0, -D * 0.5 + 1.1); e.colocar(Transform3D(Basis(Vector3.UP, s.yaw), c)); await fisica(3); var ac := {}
			for tr in 7:      # contorna a mobília como uma pessoa faria: tenta direto e depois por pontos livres
				if tr > 0: var v: Array = [[0.0, 0.0], [-1.3, 0.8], [1.2, 0.3], [-4.4, 1.9], [1.3, 2.4], [0.9, -1.9]][tr - 1]; if absf(v[0]) > float(inf.dim[0]) * 0.45 or absf(v[1]) > D * 0.45: continue
				if tr > 0: var v: Array = [[0.0, 0.0], [-1.3, 0.8], [1.2, 0.3], [-4.4, 1.9], [1.3, 2.4], [0.9, -1.9]][tr - 1]; await anda(L.call(v[0], v[1]), 5.0, 0.3)
				await anda(u.meio, 5.0, 0.5); await olha(u.meio); ac = j._ver_acao()
				if ac.get("tipo", "") == "uso" and ac.u.aba == u.aba: break
			var qd := Vector2(u.meio.x - e.global_position.x, u.meio.z - e.global_position.z).length(); ok(ac.get("tipo", "") == "uso" and ac.u.aba == u.aba, "%s: alcançar %s (ficou a %.2f m, viu %s)" % [s.nome, u.nome, qd, ac.get("txt", "nada")])
			if ac.get("tipo", "") != "uso": continue
			j.usar(); await quadros(3); ok(j.telas.aberta == "posto" and str(j.telas.sel.posto) == str(u.aba), "%s: abre a aba %s" % [u.nome, u.aba]); j.telas.fechar(); await quadros(2)
			if u.aba == "dormir": j.descansar(6.0, u); await quadros(90); ok(absf(fposmod(j.ceu.hora - 6.0, 24.0)) < 0.1, "acordou às 6: %.2f" % j.ceu.hora); ok(lu.dentro(e.global_position) and Vector2(e.global_position.x - u.nasce.origin.x, e.global_position.z - u.nasce.origin.z).length() < 0.6, "acordou ao lado da cama"); await fisica(10); var q0 := e.global_position; e.yaw = s.yaw; Input.action_press("frente"); await fisica(30); Input.action_release("frente"); ok(e.global_position.distance_to(q0) > 0.3, "não acordou preso na mobília: %.2f" % e.global_position.distance_to(q0))
		e.colocar(Transform3D(Basis(Vector3.UP, s.yaw), L.call(0.0, -D * 0.5 + 1.1))); await fisica(3); ok(await anda(L.call(0.0, -D * 0.5 - 3.6), 6.0) < 0.4, s.nome + ": sair pela porta"); await fisica(10)
	if so >= 0: return
	# torres
	for k in 2:
		var t: Dictionary = lu.torres[k]; var no: Node3D = t.no; var L := func(x: float, z: float) -> Vector3: return no.transform * Vector3(x, 0, z)
		e.colocar(Transform3D(Basis(Vector3.UP, 0.0), t.pe)); await fisica(6); var a: Dictionary = j._ver_acao(); ok(a.get("tipo", "") == "torre", "torre %d: subir aparece (%s)" % [k, a.get("txt", "nada")]); j.usar(); await fisica(300); ok(e.na_torre and not e.preso and absf(e.global_position.y - float(t.y)) < 0.1, "torre %d: em cima (%.2f)" % [k, e.global_position.y - float(t.y)])
		ok(await anda(L.call(1.88, 0.02), 3.0) < 0.3, "torre: andar na sacada"); ok(await anda(L.call(0.60, 0.04), 3.0) < 0.35, "torre: passar pela porta"); await anda(L.call(0.25, 0.45), 3.0); ok(lu.dentro(e.global_position) and e.na_torre and absf(e.global_position.y - float(t.y)) < 0.1, "torre: dentro da cabine")
		var sp := j.get_world_3d().direct_space_state; var o: Vector3 = no.transform * Vector3(0.1, float(t.y) - no.position.y + 1.62, 0.1); var livres := 0; var det := []
		for g in 16: var d := (no.global_basis * Vector3(sin(g * TAU / 16.0 + 0.2), -0.16, cos(g * TAU / 16.0 + 0.2))).normalized(); var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 6.0, 4)); livres += 1 if h.is_empty() else 0; det.append("." if h.is_empty() else "x")
		print("torre ", k, " linhas de tiro livres: ", livres, "/16 ", "".join(det)); ok(livres >= 10, "torre: dá para ver e atirar em volta")
		for b: Array in [[-1.6, 0.0], [0.3, 1.7], [0.3, -1.7]]: await anda(L.call(b[0], b[1]), 2.0); ok(absf(e.global_position.y - float(t.y)) < 0.1, "torre: a parede segura")
		await anda(L.call(0.60, 0.04), 3.0); await anda(L.call(1.88, 0.02), 3.0); await anda(L.call(1.88, 0.66), 3.0); await olha(L.call(3.0, 0.7)); a = j._ver_acao(); ok(a.get("tipo", "") == "desce", "torre: descer aparece (%s)" % a.get("txt", "nada")); j.usar(); await fisica(200); ok(not e.na_torre and not e.preso and absf(e.global_position.y - j.land.height(e.global_position.x, e.global_position.z)) < 0.25, "torre: voltou ao chão")
	# binóculo na mão
	var mu: int = int(root.get_node("Perfil").d.carreg.get(e.arma, 0)); Input.action_press("binoculo"); await quadros(2); Input.action_release("binoculo"); var viu := false
	for i in 80: await process_frame; viu = viu or e.vb.visible
	ok(e.bino and e.bin_o > 0.97 and viu, "binóculo: subiu aos olhos"); ok(not e.vm.visible, "binóculo: arma fora da tela"); Input.action_press("mirar"); await quadros(2); Input.action_release("mirar"); await quadros(40); ok(not e.bino and e.bin_fora and e.vb.visible, "binóculo: baixou e continua na mão"); Input.action_press("atirar"); await quadros(2); Input.action_release("atirar"); await quadros(70); ok(not e.bin_fora and not e.vb.visible and e.vm.visible, "binóculo: guardou e a arma voltou"); ok(int(root.get_node("Perfil").d.carreg.get(e.arma, 0)) == mu, "guardar não atira")
