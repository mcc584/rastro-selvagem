extends "base.gd"
## armas, balística, ferimento, sangue, rastro e colheita
var pf: Node
var caiu := []
func olha(p: Vector3) -> void:
	var e: Node3D = j.eu; var o: Vector3 = e.cam.global_position; var d := (p - o).normalized(); e.yaw = atan2(-d.x, -d.z); e.pitch = asin(d.y)
func parado(e: Node3D) -> void: e.bal = Vector2.ZERO; e.rec = Vector2.ZERO; e._rec_v = Vector2.ZERO; e._treme = 0.0
## Meio dos pulmões na pose em que o bicho está (em pé, pastando ou deitado): é onde o jogador mira.
func pulmao(a: RefCounted) -> Vector3:
	var m := Vector3.ZERO; var n := 0
	for q: Dictionary in a.meta.organs: if str(q.n) == "pulmao": m += a.sk.global_transform * a.sk.get_bone_global_pose(a.sk.find_bone(q.b)) * Vector3(q.c[0], q.c[1], q.c[2]); n += 1
	return m / maxf(n, 1.0)
## Outro bicho entre o caçador e o alvo levaria o tiro no lugar dele.
func na_frente(todos: Array, alvo: RefCounted, q: Vector3) -> bool:
	var v := Vector2(alvo.pos.x - q.x, alvo.pos.z - q.z); var d := v.length(); var u := v / d
	for o: RefCounted in todos:
		var w := Vector2(o.pos.x - q.x, o.pos.z - q.z); var t := w.dot(u)
		if o != alvo and not o.sumido and t > 0.0 and t < d + 0.5 and absf(w.cross(u)) < 2.5: return true
	return false
func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 8.0, "limpo"), "carregar"); pf = root.get_node("Perfil"); var e: Node3D = j.eu; j.fauna.caiu.connect(func(b: RefCounted) -> void: caiu.append(b.id)); var Ar: GDScript = load("res://scripts/armas.gd"); var fx := 0
	# 1. balística: a bala cruza a linha de visada na distância do zero
	for a: String in Ar.ARMAS:
		for m: String in Ar.ARMAS[a].mun:
			var am: float = Ar.alt_mira(a, "luneta_media") if a != "carcara" else 0.045; var z: float = pf.zero(a); var el: float = Ar.angulo_zero(m, z, am); var p := Vector3(0, -am, 0); var v := Vector3(0, sin(el), -cos(el)) * float(Ar.MUN[m].v0); var linha := ""; var t := 0.0
			for alvo: float in [z, 50.0, 100.0, 200.0, 300.0]:
				p = Vector3(0, -am, 0); v = Vector3(0, sin(el), -cos(el)) * float(Ar.MUN[m].v0); t = 0.0; var ant := p
				while -p.z < alvo and t < 6.0: ant = p; var n: Array = Ar.passo(p, v, Vector3.ZERO, float(Ar.MUN[m].cb), 1.0 / 240.0); p = n[0]; v = n[1]; t += 1.0 / 240.0
				var k := (alvo + ant.z) / maxf(ant.z - p.z, 0.001); var y := lerpf(ant.y, p.y, k); linha += " %.0fm:%.1fcm" % [alvo, y * 100.0]
				if alvo == z: ok(absf(y) < 0.015, "%s %s no zero de %.0f m errou %.1f cm" % [a, m, z, y * 100.0])
			if arg("bal", "") != "": print(a, " ", m, linha, " | %.0f m/s" % v.length())
	# 2. cada arma: sacar, recarregar, mirar, atirar até esvaziar
	for a: String in Ar.ARMAS:
		if not a in pf.d.armas: pf.d.armas.append(a)
		for m: String in Ar.ARMAS[a].mun: pf.d.mun[m] = 60
		pf.d.equip[0] = a; pf.d.carreg[a] = 0; e.reequipar(); e.sacar(0, true); await fisica(3); ok(e.arma == a, "sacar %s (veio %s)" % [a, e.arma]); var pente := int(Ar.ARMAS[a].pente); e.recarregar(); var n := 0
		while (pf.carregada(a) < pente or e.ocupada()) and n < 900: await physics_frame; n += 1
		ok(pf.carregada(a) == pente, "%s recarrega (%d de %d em %.1f s)" % [a, pf.carregada(a), pente, n / 60.0]); var rec := n / 60.0
		Input.action_press("mirar"); n = 0
		while e.mira < 0.98 and n < 120: await physics_frame; n += 1
		ok(e.mira > 0.97, a + " mira"); var tm := n / 60.0; var tiros := 0; var t0: int = pf.d.stats.tiros; e.pitch = 0.5; n = 0
		while pf.carregada(a) > 0 and n < 1800:
			Input.action_press("atirar"); await fisica(2 if Ar.ARMAS[a].tipo != "arco" else 58); Input.action_release("atirar"); await fisica(4); n += 6
		tiros = int(pf.d.stats.tiros) - t0; ok(tiros == pente, "%s atirou %d de %d" % [a, tiros, pente]); Input.action_release("mirar"); print("%s: recarga %.1f s, mira em %.2f s, %d tiros em %.1f s" % [a, rec, tm, tiros, n / 60.0]); await fisica(30); ok(j.bal.voos.size() < 200, "voos acumulados")
	await fisica(640); ok(j.bal.voos.is_empty(), "sobraram %d projéteis no ar" % j.bal.voos.size())
	# 3. caçada inteira: um tiro no pulmão, seguir o sangue, achar e recolher
	pf.d.equip[0] = "serrana"; pf.d.lunetas.append("luneta_media"); pf.montar("serrana", "luneta_media"); pf.d.mun["3006_sp"] = 40; pf.d.usa_mun["serrana"] = "3006_sp"; pf.d.carreg["serrana"] = 5; e.reequipar(); e.sacar(0, true); var f: Node = j.fauna; var alvo: RefCounted = null
	var po := Vector3.ZERO
	for b: RefCounted in f.todos:
		if not b.f.sp in ["cervo", "pantaneiro", "cudo"] or b.morto() or b.sumido or j.land.slope(b.pos.x, b.pos.z) > 0.15: continue      # em barranco, a bala no pulmão bate antes no chão
		alvo = b
		for k in 48:
			var an := k * TAU / 24.0; var q := Vector3(alvo.pos.x + cos(an) * (85.0 if k < 24 else 62.0), 0, alvo.pos.z + sin(an) * (85.0 if k < 24 else 62.0)); q.y = j.land.height(q.x, q.z)
			# a linha do tiro, e não só a da vista, precisa estar sem tronco nem pedra, com folga para cada lado, de palmo em palmo: tronco fino cabia entre três linhas; e o chão, abaixo dela até o pulmão de um bicho deitado: uma lombada no meio parava a bala
			var peito: Vector3 = alvo.pos + Vector3(0, alvo.alt * 0.72, 0); var folga := Vector3(-sin(an), 0, cos(an)) * 0.4; var livre := true
			for s in range(-4, 5): if not j.flora.ray(q + Vector3(0, 1.6, 0), peito + folga * s * 0.25).is_empty(): livre = false
			if livre and j.land.ray(q + Vector3(0, 1.45, 0), alvo.pos + Vector3(0, alvo.alt * 0.33, 0), 0.5) == INF and not na_frente(f.todos, alvo, q) and j.land.depth(q.x, q.z) < -0.3 and j._a_vista(q + Vector3(0, 1.6, 0), alvo.pos + Vector3(0, alvo.alt * 0.8, 0)): po = q; break
		if po != Vector3.ZERO: break
	ok(alvo != null, "achar o alvo"); if alvo == null: return
	ok(po != Vector3.ZERO, "lugar com vista"); var d0: int = pf.d.dinheiro; e.colocar(Transform3D(Basis.IDENTITY, po)); e.post = 0; await fisica(20); alvo.est = 0; alvo.alerta = 0.0; alvo.t_pensa = 30.0; alvo.vel = 0.0; alvo.quer_vel = 0.0      # parado: aqui se confere a bala, não a pontaria em alvo andando
	Input.action_press("mirar"); var n := 0
	while e.mira < 0.98 and n < 120: olha(alvo.centro()); await physics_frame; n += 1
	var antes: int = pf.d.stats.tiros; alvo.yaw = atan2(-(alvo.pos.z - po.z), alvo.pos.x - po.x); alvo.rumo = alvo.yaw; alvo.quer_vel = 0.0; alvo.vel = 0.0
	for i in 3: parado(e); olha(pulmao(alvo)); await process_frame
	var oo: Vector3 = e.cam.global_position; var dd: Vector3 = e.dir_mira(); var na_mira: Dictionary = j.fauna.raio(oo, oo + dd * 200.0); print("raio: ", na_mira.get("t", "nada"), " no alvo: ", na_mira.get("b") == alvo, " chão ", j.land.ray(oo, oo + dd * 200.0, 1.0), " tronco ", j.flora.ray(oo, oo + dd * 200.0).get("t", "nada"), " olho ", oo, " alvo ", alvo.pos, " alt ", alvo.alt)
	print("alvo ", alvo.f.sp, " ", alvo.f, " a ", po.distance_to(alvo.pos), " m, zoom ", e.zoom()); Input.action_press("atirar"); await fisica(3); Input.action_release("atirar"); await fisica(25); alvo.t_pensa = 0.0; Input.action_release("mirar"); ok(int(pf.d.stats.tiros) == antes + 1, "saiu o tiro"); print("feridas ", alvo.feridas, " hemo ", alvo.hemo, " est ", alvo.est, " pose ", alvo.clip); ok(alvo.feridas.size() > 0, "acertou o bicho"); if alvo.feridas.is_empty(): return
	# tiro só no músculo não derruba (regra do jogo): atira de novo no peito, como o jogador faria
	for r in 4:
		if alvo.morto() or alvo.hemo > (9.0 if arg("musculo", "0") == "1" and r == 0 else 0.02): break
		e.colocar(Transform3D(Basis.IDENTITY, alvo.pos + Vector3(sin(alvo.yaw + PI * 0.5), 0, cos(alvo.yaw + PI * 0.5)) * 9.0)); alvo.vel = 0.0; alvo.quer_vel = 0.0; Input.action_press("mirar"); n = 0
		alvo.t_pensa = 30.0; await fisica(110); while (e.mira < 0.98 or n < 3) and n < 400: parado(e); olha(pulmao(alvo)); await physics_frame; n += 1
		Input.action_press("atirar"); await fisica(3); Input.action_release("atirar"); alvo.t_pensa = 0.0; await fisica(25); Input.action_release("mirar"); print("tiro ", r + 2, " feridas ", alvo.feridas, " hemo ", alvo.hemo)
	n = 0; var p1: Vector3 = alvo.pos
	while not alvo.morto() and n < 60 * 240: await physics_frame; n += 1
	ok(alvo.morto(), "morreu do ferimento"); print("caiu depois de %.0f s, correu %.0f m" % [n / 60.0, p1.distance_to(alvo.pos)]); var san := []; for m: RefCounted in j.rastro.fila: if m.bicho == alvo.id and m.tipo == 1 and m.ger == alvo.ger: san.append(m)
	print("marcas de sangue: ", san.size()); ok(san.size() >= 2, "deixa rastro de sangue"); await fisica(120)
	if san.size():
		var m: RefCounted = san[0]; e.post = 0; e.colocar(Transform3D(Basis.IDENTITY, m.p + Vector3(1.4, 0, 0))); await fisica(5); olha(m.p); await quadros(3); var a2: Dictionary = j._ver_acao(); ok(a2.get("tipo", "") == "rastro" and a2.m.bicho == alvo.id, "olhar o sangue oferece examinar (%s)" % str(a2.get("tipo", ""))); j.usar(); await quadros(3); ok(j.rastro.seguindo == alvo.id, "passa a seguir o animal"); var info: Dictionary = j.rastro.examinar(m, 3); print("exame: ", info)
	e.post = 0; e.colocar(Transform3D(Basis.IDENTITY, alvo.pos + Vector3(1.2, 0, 0))); await fisica(10); var ac: Dictionary = j._ver_acao(); ok(ac.get("tipo", "") == "colher", "ação de recolher (veio %s)" % str(ac.get("tipo", ""))); j.usar(); await quadros(6); ok(j.telas.aberta == "colheita", "tela da colheita abre (%s)" % j.telas.aberta); print("ganhou R$ ", int(pf.d.dinheiro) - d0, " args ", j.telas.args.get("c")); ok(int(pf.d.dinheiro) > d0, "recebeu dinheiro"); ok(alvo.sumido, "carcaça some"); j.telas.fechar(); await quadros(3)
	# 4. bicho que morre em água funda: quem nada até ele recolhe do mesmo jeito
	var lago := Vector3.INF
	for x in range(-2000, 2001, 20):
		for z in range(-2000, 2001, 20):
			if lago == Vector3.INF and j.land.inside(x, z, 40.0) and j.land.depth(x, z) > 1.9: lago = j.land.at(Vector3(x, 0, z))
	ok(lago != Vector3.INF, "achar água funda"); var af: RefCounted = null
	for b: RefCounted in f.todos: if af == null and b != alvo and b.f.sp in ["cervo", "pantaneiro", "cudo"] and not b.morto() and not b.sumido: af = b
	if af and lago != Vector3.INF:
		af.pos = lago; af.danos[j.meu_id] = 1.0; f._morrer(af); await fisica(30); e.colocar(Transform3D(Basis.IDENTITY, af.pos + Vector3(1.2, 0, 0))); await fisica(30); ok(e.nadando, "em água funda o caçador nada"); d0 = pf.d.dinheiro
		ac = j._ver_acao(); ok(ac.get("tipo", "") == "colher", "nadando, recolhe o bicho que morreu na água (veio %s)" % str(ac.get("tipo", ""))); j.usar(); await quadros(6); ok(j.telas.aberta == "colheita", "a colheita abre na água"); ok(int(pf.d.dinheiro) > d0, "recebeu pelo bicho da água"); ok(af.sumido, "carcaça some da água"); j.telas.fechar(); await quadros(3)
