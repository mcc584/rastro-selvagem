extends "base.gd"
## piloto automático pelas estradas do mapa com os dois veículos
func roda() -> void:
	ok(await abre(arg("mapa", "serra")), "carregar"); var pf: Node = root.get_node("Perfil"); pf.d.veic = ["quadriciclo", "jipe"]; var ri := int(arg("de", "0"))
	for m: String in (["jipe", "jipe", "quadriciclo"] if arg("so", "") == "" else [arg("so", "")]):
		var est: Array = j.land.meta.roads[int(arg("rua", str(ri))) % j.land.meta.roads.size()]; ri += 1; j.trazer_veiculo(m, j.lugares.sites[0]); var v: RigidBody3D = j.veiculos.values()[0]; var k := 14; var a := Vector2(est[k][0], est[k][1]); var b := Vector2(est[k + 4][0], est[k + 4][1]); var d := (b - a).normalized(); v.colocar(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), j.land.at(Vector3(a.x, 0, a.y)))); await fisica(20); j._pedir_banco(v, 0); await quadros(2)
		var t := 0.0; var preso := 0.0; var presos := 0; var virou := 0; var mx := 0.0; var soma := 0.0; var ar := 0; var n := 0; var com := 0.0; var pa := v.global_position
		while k < est.size() - 6 and t < float(arg("seg", "90")):
			await physics_frame; t += 1.0 / 60.0; n += 1; var p := Vector2(v.global_position.x, v.global_position.z); com += pa.distance_to(v.global_position); pa = v.global_position
			while k < est.size() - 2 and p.distance_to(Vector2(est[k][0], est[k][1])) < 7.0 + absf(v.vel) * 0.7: k += 1
			var al := Vector2(est[k][0], est[k][1]) - p; var f := Vector2(-v.global_basis.z.x, -v.global_basis.z.z); var an := f.angle_to(al); var q := mini(k + 8, est.size() - 1); var cur := absf(al.angle_to(Vector2(est[q][0], est[q][1]) - Vector2(est[k][0], est[k][1]))); var alvo := lerpf(15.0, 5.0, clampf(cur * 1.4 + absf(an), 0.0, 1.0))
			_tecla("frente", "tras", 1.0 if v.vel < alvo else (-1.0 if v.vel > alvo + 2.5 else 0.0)); _tecla("direita", "esquerda", clampf(an * 2.4, -1.0, 1.0)); mx = maxf(mx, v.vel); soma += v.vel
			if v.rodas.all(func(r: Dictionary) -> bool: return not r.chao): ar += 1
			if v.global_basis.y.y < 0.3: virou += 1; v.desvirar(); await fisica(60)
			if absf(v.vel) < 0.4: preso += 1.0 / 60.0
			else: preso = 0.0
			if preso > 2.5: presos += 1; print("  preso em ", v.global_position, " idx ", k, " inclinação ", rad_to_deg(v.global_basis.y.angle_to(Vector3.UP))); preso = 0.0; k = mini(k + 6, est.size() - 1); var e := Vector2(est[k][0], est[k][1]); v.colocar(Transform3D(v.global_basis, j.land.at(Vector3(e.x, 0, e.y)))); await fisica(10)
		_tecla("frente", "tras", 0.0); _tecla("direita", "esquerda", 0.0); print("%s: %.0f m em %.0f s, média %.0f km/h, máxima %.0f, no ar %.1f%%, preso %d, capotou %d, fim %d/%d" % [m, com, t, soma / n * 3.6, mx * 3.6, 100.0 * ar / n, presos, virou, k, est.size()]); ok(presos == 0, m + " não prende"); ok(virou == 0, m + " não capota"); j.sair_veiculo(); v.linear_velocity = Vector3.ZERO; j.sair_veiculo(); await fisica(5)
func _tecla(a: String, b: String, v: float) -> void:
	if v > 0.05: Input.action_press(a, v); Input.action_release(b)
	elif v < -0.05: Input.action_press(b, -v); Input.action_release(a)
	else: Input.action_release(a); Input.action_release(b)
