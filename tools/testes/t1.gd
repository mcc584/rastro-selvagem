extends "base.gd"
func roda() -> void:
	ok(await abre(arg("mapa", "serra")), "carregar")
	ok(main.telas.aberta == "", "sem tela aberta: " + main.telas.aberta); ok(j.livre, "jogador livre")
	var p0: Vector3 = j.eu.global_position; print("nasceu em ", p0, " chão ", j.land.height(p0.x, p0.z)); await fisica(60); var p1: Vector3 = j.eu.global_position; ok(absf(p1.y - j.lugares.piso(p1.x, p1.z, p1.y)) < 0.1, "pé no chão %f" % (p1.y - j.lugares.piso(p1.x, p1.z, p1.y)))
	Input.action_press("frente"); await fisica(120); Input.action_release("frente"); var p2: Vector3 = j.eu.global_position; print("andou ", p1.distance_to(p2)); ok(p1.distance_to(p2) > 2.5, "andar para a frente")
	Input.action_press("frente"); Input.action_press("correr"); await fisica(120); Input.action_release("frente"); Input.action_release("correr"); print("correu ", p2.distance_to(j.eu.global_position)); ok(p2.distance_to(j.eu.global_position) > 6.0, "correr")
	for t: String in ["pausa", "mapa", "diario", "opcoes", "ajuda", "creditos"]: j.telas.abrir(t); await quadros(3); ok(j.telas.aberta == t, "abrir " + t); j.telas.voltar(); await quadros(3)
	for a: String in ["missoes", "especies", "hab", "cacadas", "conq", "num"]: j.telas.abrir("diario", {"aba": a}); await quadros(2); j.telas.voltar()
	j.abrir_posto(j.lugares.sites[0]); await quadros(2)
	for a: String in ["loja", "equipar", "contratos", "garagem", "dormir", "viajar"]: j.telas.sel.posto = a; j.telas.atualizar(); await quadros(2)
	for a: String in ["arma", "mun", "luneta", "item", "veic"]: j.telas.sel.posto = "loja"; j.telas.sel.loja = a; j.telas.atualizar(); await quadros(2)
	j.telas.voltar(); await quadros(3); ok(j.livre, "livre depois das telas: '%s'" % j.telas.aberta)
