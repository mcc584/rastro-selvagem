extends "foto.gd"
## Várias fotos com um carregamento só. --serie="nome;chave=valor;...|nome2;..."
## chaves: pos=x:z:yaw:pitch  casa=k:x:z:yaw:pitch  torre=k:x:z:yaw:pitch  hora  clima  arma  segura=acao  bino=1  marca=sp:dist:lado  veic=modelo:ox:oy  post=0..2  seco=1  fov
func roda() -> void:
	var res := arg("res", "480x270").split("x"); root.size = Vector2i(int(res[0]), int(res[1])); root.get_node("Cfg").quality = int(arg("qual", "2")); root.get_node("Cfg").apply(); root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	if arg("rico", "") != "": _rico()
	root.disable_3d = true
	if not await abre(arg("mapa", "serra"), float(arg("hora", "8")), arg("clima", "nuvens")): return
	root.msaa_3d = int(arg("msaa", "0")) as Viewport.MSAA; root.screen_space_aa = int(arg("aa", "2")) as Viewport.ScreenSpaceAA; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X; hora("mapa aberto")
	if arg("solta", "1") == "1": var t0 := Time.get_ticks_msec(); var So: GDScript = load("res://tools/testes/solta.gd"); So.arvore(j); So.mat(j.land.ground_mat); So.mat(j.land.water_mat); print("texturas soltas em %d ms" % (Time.get_ticks_msec() - t0))
	if arg("sombra", "") != "": RenderingServer.directional_shadow_atlas_set_size(int(arg("sombra", "2048")), true)
	j.ceu.env.volumetric_fog_temporal_reprojection_enabled = arg("tempo", "0") == "1"
	if arg("sonda", "") != "": for r: ReflectionProbe in j.lugares._sondas: r.visible = false
	for l: String in arg("serie", "").split("|", false):
		var c := l.split(";"); var o := {}
		for i in range(1, c.size()): o[c[i].get_slice("=", 0)] = c[i].get_slice("=", 1)
		await _uma(c[0], o)
func num(s: String, i: int, d := 0.0) -> float: var q := s.split(":"); return float(q[i]) if q.size() > i else d
func _uma(nome: String, o: Dictionary) -> void:
	var e: CharacterBody3D = j.eu; root.disable_3d = true
	if j.eu.veic: j.sair_veiculo(); await fisica(3)
	if o.has("hora"): j.ceu.hora = float(o.hora)
	if o.has("clima"): j.ceu.set_clima(o.clima, true); j.ceu.molhado = 1.0 if j.ceu.chuva > 0.05 else 0.0
	if o.has("claro"): j.ceu.claro = float(o.claro)
	if o.has("olho"): j.ceu.olho_max = float(o.olho)
	j.hud.visible = o.get("hud", "1") == "1"
	if o.has("ssao"): j.ceu.env.ssao_enabled = o.ssao == "1"
	if o.has("vol"): j.ceu.env.volumetric_fog_enabled = o.vol == "1"
	if o.has("sonda"): for r: ReflectionProbe in j.lugares._sondas: r.visible = o.sonda == "1"
	if o.has("relva"): j.relva.visible = o.relva == "1"
	if o.has("imp"): for n: Node3D in j.flora._imp: n.visible = o.imp == "1"
	if o.has("impsom"): for n: GeometryInstance3D in j.flora._imp: n.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if o.impsom == "1" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if o.has("bits"): RenderingServer.directional_shadow_atlas_set_size(4096, o.bits == "16")
	if o.has("vies"): j.ceu.sol.shadow_bias = float(o.vies)
	if o.has("nvies"): j.ceu.sol.shadow_normal_bias = float(o.nvies)
	if o.has("ang"): j.ceu.sol.light_angular_distance = float(o.ang)
	if o.has("borra"): j.ceu.sol.shadow_blur = float(o.borra)
	if o.has("panq"): j.ceu.sol.directional_shadow_pancake_size = float(o.panq)
	if o.has("casa"):
		var no: Node3D = j.lugares.sites[int(num(o.casa, 0))].no if int(num(o.casa, 0)) >= 0 else j.lugares.salao.no; var p: Vector3 = no.transform * Vector3(num(o.casa, 1), 0.02, num(o.casa, 2)); e.colocar(Transform3D(no.transform.basis * Basis(Vector3.UP, deg_to_rad(num(o.casa, 3))), p)); e.pitch = deg_to_rad(num(o.casa, 4))
	elif o.has("torre"):
		var t: Dictionary = j.lugares.torres[int(num(o.torre, 0))]; var p: Vector3 = (t.no as Node3D).transform * Vector3(num(o.torre, 1), 0, num(o.torre, 2)); p.y = float(t.y) + 0.02; e.colocar(Transform3D((t.no as Node3D).transform.basis * Basis(Vector3.UP, deg_to_rad(num(o.torre, 3))), p)); e.na_torre = true; e.pitch = deg_to_rad(num(o.torre, 4))
	elif o.has("pos"):
		e.colocar(Transform3D(Basis(Vector3.UP, deg_to_rad(num(o.pos, 2))), Vector3(num(o.pos, 0), j.land.height(num(o.pos, 0), num(o.pos, 1)), num(o.pos, 1)))); e.pitch = deg_to_rad(num(o.pos, 3))
	if o.has("post"): e._postura(int(o.post)); await fisica(40)
	if o.has("arma"):
		var pf: Node = root.get_node("Perfil"); if not o.arma in pf.d.armas: pf.d.armas.append(o.arma)
		pf.d.equip[0] = o.arma; e.reequipar(); await fisica(50)
	await fisica(6); j._mundo(0.016, e.cam.global_position, true); j.fauna.mostrar_tudo(e.cam.global_position)
	if o.has("veic"):
		var m: String = o.veic.get_slice(":", 0); root.get_node("Perfil").d.veic = [m]; j.trazer_veiculo(m, j.lugares.sites[0]); var v: RigidBody3D = j.veiculos.values()[0]; v.colocar(Transform3D(Basis(Vector3.UP, e.yaw), e.global_position)); await fisica(40); j._pedir_banco(v, 0); await quadros(3); e.orb = Vector2(deg_to_rad(num(o.veic, 1)), deg_to_rad(num(o.veic, 2, -8.0)))
	if o.has("segura"): Input.action_press(o.segura); await fisica(50)
	if o.has("bino"): Input.action_press("binoculo"); await quadros(2); Input.action_release("binoculo"); await quadros(75)
	if o.has("bicho"):      # bicho=especie:distancia:lado:giro+outra:...
		var usados := []; var fr: Vector3 = e.frente(); var dir := fr.cross(Vector3.UP)
		for q: String in o.bicho.split("+"):
			var sp := q.get_slice(":", 0); var best: RefCounted = null
			for b: RefCounted in j.fauna.todos: if b.f.sp == sp and not b.sumido and not b.id in usados and (best == null or float(b.f.q) + (2.0 if b.f.macho else 0.0) > float(best.f.q) + (2.0 if best.f.macho else 0.0)): best = b
			if not best: print("sem ", sp); continue
			usados.append(best.id); best.t_pensa = 9999.0; best.vel = 0.0; best.quer_vel = 0.0; best.est = 0; if q.get_slice_count(":") > 4: best.clip = q.get_slice(":", 4)
			best.f.raro = ""; if best.no: best.no.queue_free(); best.no = null
			var p: Vector3 = e.global_position + fr * num(q, 1, 15.0) + dir * num(q, 2); p.y = j.land.height(p.x, p.z); best.pos = p; best.net_pos = p; best.tem_destino = false; best.yaw = e.yaw + deg_to_rad(num(q, 3, 90.0)); print("   ", sp, " ", "macho" if best.f.macho else "fêmea")
		j.fauna.mostrar_tudo(e.cam.global_position); await quadros(3)
	if o.has("fov"): root.get_node("Cfg").fov = float(o.fov)
	if o.has("limpa"): e.sacar(-1); await fisica(50)
	if o.has("msaa"): root.msaa_3d = int(o.msaa) as Viewport.MSAA
	if o.has("foto"): j._entrar_foto(); j.telas.barra_foto(false); await quadros(2)
	if o.has("marca"): await _marca(o.marca.get_slice(":", 0), num(o.marca, 1, 60.0))
	if o.has("dica"): j.hud._dica_t = 0.0; j.hud._dicas_f = [o.dica]; j.livre = true; j.hud._proxima_dica(0.01)
	if o.has("rastro"): j.hud.rastro({"sp": "cervo", "nome": "Cervo-vermelho", "tipo": o.rastro, "idade": "Recente", "nova": true, "yaw": e.yaw + 0.8, "zona": "", "linhas": ["Peso: 185 a 205 kg", "Sexo: macho", "Troféu provável: bronze", "Andando devagar."]})
	if o.has("aviso"): j.hud.aviso("Perícia com fuzis: nível 2", "A mira balança menos e a recarga ficou 4% mais rápida", Color(0.95, 0.75, 0.3)); j.hud.pontos("Rastro examinado", 44, "pegada"); await quadros(12)
	if o.has("malha"): for k: String in j.flora.kinds: var kd: Dictionary = j.flora.kinds[k]; if kd.g == "arvore": (kd.mi as Node3D).visible = o.malha == "1"; for id: int in kd.tiles: if kd.tiles[id]: kd.tiles[id].visible = o.malha == "1"
	print("   tree_near ", j.flora.tree_near, " alc ", j.flora._alc, " foco ", j.flora.focus_near, " fila ", j.flora._queue.size(), " yaw ", rad_to_deg(e.yaw), " pos ", e.global_position)
	j.ceu._acc = 9.0; root.disable_3d = false; hora("cena " + nome); miudo(true); for i in int(arg("prep", "3")): await RenderingServer.frame_post_draw; await process_frame; hora("preparo %d" % i)
	miudo(false); for i in int(arg("q", "2")): await process_frame; await RenderingServer.frame_post_draw; hora("quadro %d" % i)
	print("   olho %.2f exposição %.2f ambiente %.2f sol %.2f mata %.2f" % [j.ceu.olho, j.ceu.env.tonemap_exposure, j.ceu.env.ambient_light_energy, j.ceu.sol.light_energy, j.land.cover(e.global_position.x, e.global_position.z, 6)])
	hora("foto " + nome); var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); DirAccess.make_dir_recursive_absolute(SAI); im.save_jpg(SAI + nome + ".jpg", 0.93)
	if o.has("segura"): Input.action_release(o.segura)
	if o.has("foto"): j.sair_foto()
	if o.has("bino"): e.sem_binoculo()
	await quadros(2)
