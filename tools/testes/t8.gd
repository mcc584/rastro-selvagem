extends "base.gd"
## perícia por tipo de arma, pontos por animal avistado, capim fora das construções, obras do jogador
func roda() -> void:
	var pf: Node = root.get_node("Perfil"); pf.d = pf.novo(); ok(await abre(arg("mapa", "serra")), "carregar"); var e: CharacterBody3D = j.eu; var lista := []; pf.pontuou.connect(func(m: String, v: int, i: String) -> void: lista.append([m, v, i]))
	ok(pf.pericia("fuzil") == 0 and is_equal_approx(e.rapidez(), 1.0), "começa sem perícia"); pf.ganhar_pericia("ferrolho", 399); ok(pf.pericia("fuzil") == 0, "399 pontos ainda é nível 0"); pf.ganhar_pericia("alavanca", 1); ok(pf.pericia("fuzil") == 1 and e.rapidez() < 0.98, "400 pontos: nível 1 e mão mais rápida"); pf.ganhar_pericia("ferrolho", 999999); ok(pf.pericia("fuzil") == 5, "teto no nível 5"); ok(pf.pericia("arco") == 0 and pf.pericia("espingarda") == 0, "cada tipo conta separado"); ok(lista.size() == 3 and lista[0][2] == "arma", "aviso de perícia no canto")
	var Sp: GDScript = load("res://scripts/species.gd"); var r := RandomNumberGenerator.new(); r.seed = 3; var f: Dictionary = Sp.cria("cervo", r, true, 0.6); var c: Dictionary = pf.contas(f, [{"o": {"coracao": 1}, "mun": "12_balote", "dist": 40.0, "quem": 1}], 4.0, 1, 0); pf.registrar(f, c, "serra", "12_balote", 8.0); ok(pf.pontos_pericia("espingarda") == maxi(int(c.xp) / 2, 8), "abate com a 12 dá perícia de espingarda: %d" % pf.pontos_pericia("espingarda"))
	pf.salvar(); var antes: int = pf.pontos_pericia("fuzil"); pf.carregar(); ok(pf.pontos_pericia("fuzil") == antes, "perícia salva e lida do arquivo")
	# velho perfil sem o campo novo
	pf.d.erase("peri"); ok(pf.pericia("arco") == 0, "perfil antigo não quebra"); pf.ganhar_pericia("arco", 50); ok(pf.pontos_pericia("arco") == 50, "perfil antigo passa a contar")
	# capim sob as construções
	for s: Dictionary in j.lugares.sites:
		var no: Node3D = s.no; var ruim := 0
		for q: Array in [[0.0, 0.0], [1.8, 1.4], [-1.8, 1.4], [1.8, -1.4], [-1.8, -1.4]]: var p: Vector3 = no.transform * Vector3(q[0], 0, q[1]); if j.land.cover(p.x, p.z, 4) < 0.5: ruim += 1
		ok(ruim == 0, "%s: sem capim no assoalho (%d pontos ruins)" % [s.nome, ruim])
	var sl: Node3D = j.lugares.salao.no; var rs := 0
	for q: Array in [[0.0, 0.0], [8.0, 4.5], [-8.0, 4.5], [8.0, -4.5], [-8.0, -4.5]]: var p: Vector3 = sl.transform * Vector3(q[0], 0, q[1]); if j.land.cover(p.x, p.z, 4) < 0.5: rs += 1
	ok(rs == 0, "salão: sem capim no assoalho (%d)" % rs)
	# barraca nova limpa o capim embaixo e o jogador dorme nela
	var o: Vector3 = j.land.at(Vector3(e.global_position.x + 30.0, 0, e.global_position.z + 30.0)); j.lugares.obra("barraca", o, 0.6, false); ok(j.land.cover(o.x, o.z, 4) > 0.5, "barraca: capim removido"); var im: Image = (j.land.tex.chao_b as ImageTexture).get_image(); if im: ok(im.get_width() == 2048, "máscara atualizada na placa de vídeo")
	# bicho avistado dá ponto uma vez só
	lista.clear(); var b: RefCounted = null
	for k: RefCounted in j.fauna.todos: if not k.sumido and b == null: b = k
	var pp := Vector3.ZERO
	for g in 48:
		var ff := Vector3(sin(g * TAU / 48.0), 0, cos(g * TAU / 48.0)); pp = e.global_position + ff * 45.0; pp.y = j.land.height(pp.x, pp.z)
		if j._a_vista(e.cam.global_position, pp + Vector3(0, 0.9, 0)) and j.land.water(pp.x, pp.z) < pp.y: break
	b.pos = pp; b.net_pos = pp; b.tem_destino = false; j.fauna.mostrar_tudo(e.cam.global_position); await quadros(3); e._binoculo(true); await quadros(100); ok(e.bino, "binóculo nos olhos"); var visto := false
	for i in 200:
		var v: Vector3 = b.centro() - e.cam.global_position; e.yaw = atan2(-v.x, -v.z); e.pitch = atan2(v.y, Vector2(v.x, v.z).length()); await process_frame
		if j.marcados.has(b.id): visto = true; break
	var av := lista.filter(func(q: Array) -> bool: return q[0] == "Animal avistado"); print("avistado: ", visto, " avisos ", lista); if visto: ok(av.size() == 1, "um aviso de animal avistado"); j.marcados.erase(b.id); j._obs.clear()
	await quadros(90); ok(visto, "o binóculo marcou o animal")
	# observar sem parar não remarca nem repete o som: a marca só perde tempo, quadro a quadro
	var remarcou := 0; var ant := INF; var vendo := 0
	for i in 240:
		var v: Vector3 = b.centro() - e.cam.global_position; e.yaw = atan2(-v.x, -v.z); e.pitch = atan2(v.y, Vector2(v.x, v.z).length()); await process_frame
		if not j.marcados.has(b.id): ant = INF; continue
		var t: float = j.marcados[b.id].t; vendo += 1
		if t > ant: remarcou += 1
		ant = t
	if visto: ok(vendo > 200 and remarcou == 0, "olhar 4 s seguidos toca a marca uma vez (vendo %d quadros, remarcou %d vezes)" % [vendo, remarcou])
	av = lista.filter(func(q: Array) -> bool: return q[0] == "Animal avistado"); ok(av.size() <= 1, "o mesmo bicho não pontua de novo")
