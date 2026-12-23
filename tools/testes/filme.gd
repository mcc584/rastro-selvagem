extends "foto.gd"
## Filma uma caçada inteira com o jogo de verdade: as teclas são apertadas pelo roteiro, a mira segue como um mouse.
## --write-movie grava todos os quadros; "corte nome a b" diz quais entram no filme.
var e: CharacterBody3D
var al: RefCounted
var _v := Vector2.ZERO
var _n := 0
var dt := 1.0 / 24.0
var _pula := 1
func conta() -> int:
	return _n
var _rel := 0
func passa(n: int, alvo := Callable(), forca := 7.0) -> void:
	for i in n:
		if _n % 30 == 0: print("quadro %d: %.2f s por quadro, imagem %s, 3D %.2f modo %d, msaa %d" % [_n, (Time.get_ticks_msec() - _rel) / 30000.0, root.size, root.scaling_3d_scale, root.scaling_3d_mode, root.msaa_3d]); _rel = Time.get_ticks_msec()
		if alvo.is_valid(): _segue(alvo.call(), forca)
		await process_frame
		if _pula > 1:      # prévia: desenha e guarda um quadro a cada _pula
			var ve := _n % _pula == 0 and _n >= int(arg("de", "0")) and _n <= int(arg("ate", "99999")); root.disable_3d = not ve
			if ve: await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_jpg(arg("salva", SAI) + "/q%08d.jpg" % _n, 0.9)
		_n += 1
		if arg("rel", "") != "" and _n % 6 == 0: print("  q%d olho %s bicho %s est %d vel %.1f clip %s sangue %.2f mira %.2f bino %s vista %s tela %s" % [_n, e.cam.global_position.snapped(Vector3.ONE * 0.1), al.pos.snapped(Vector3.ONE * 0.1), al.est, al.vel, al.clip, al.sangue, e.mira, e.bino, j._a_vista(e.cam.global_position, al.centro()), j.telas.aberta])
func _segue(p: Vector3, f: float) -> void:
	var d: Vector3 = (p - e.cam.global_position).normalized(); var q := Vector2(wrapf(atan2(-d.x, -d.z) - e.yaw, -PI, PI), asin(d.y) - e.pitch); _v += (q * f * f - _v * 2.0 * f) * dt; e.yaw += _v.x * dt; e.pitch += _v.y * dt
func tecla(a: String) -> void: Input.action_press(a); await passa(2); Input.action_release(a)
## ponto do corpo cujo tiro atravessa o coração
func coracao() -> Vector3:
	var o: Vector3 = e.cam.global_position; var s := Vector3.ZERO; var n := 0; var f: Vector3 = al.frente()
	for u in 14: for w in 14:
		var p: Vector3 = al.pos + Vector3(0, al.alt * (0.42 + u * 0.035), 0) + f * al.alt * (-0.05 + w * 0.035); var h: Dictionary = al.raio(o, o + (p - o) * 1.3)
		if not h.is_empty() and h.orgaos.any(func(x: Array) -> bool: return x[0] == "coracao"): s += p; n += 1
	return s / n if n else al.centro()
func _mede() -> void:
	var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for q: Array in [[1280, 720, 1.0, "parado"], [1280, 720, 1.0, "andando"], [1600, 900, 0.8, "parado"]]:
		root.size = Vector2i(q[0], q[1]); root.msaa_3d = Viewport.MSAA_DISABLED; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q[2] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = q[2]
		if q[3] == "andando": Input.action_press("frente")
		await quadros(3); var l := []
		for i in 4: var t := Time.get_ticks_msec(); await RenderingServer.frame_post_draw; await process_frame; l.append(Time.get_ticks_msec() - t)
		Input.action_release("frente"); var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_jpg(SAI + "mede_%s_%d.jpg" % [q[3], q[0]], 0.9)
		hora("%dx%d escala %.2f %s: %s ms, imagem %s, desenhos %d, triângulos %d, sombra %d" % [q[0], q[1], q[2], q[3], str(l), im.get_size(), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
func roda() -> void:
	_pula = int(arg("pula", "1")); DirAccess.make_dir_recursive_absolute(arg("salva", SAI)); dt = 1.0 / float(arg("fps", "24")); var C: Node = root.get_node("Cfg"); C.quality = int(arg("qual", "2")); C.dicas = false; C.apply(); var pf: Node = root.get_node("Perfil"); pf.d = pf.novo(); pf.d.nome = "Caçador"; pf.d.dinheiro = 2350; pf.d.nivel = 6; pf.d.armas = ["cascavel", "serrana"]; pf.d.lunetas = ["luneta_media"]; pf.d.mont = {"serrana": "luneta_media"}; pf.d.equip[0] = "serrana"; pf.d.mun["3006_sp"] = 36; pf.d.usa_mun["serrana"] = "3006_sp"; pf.d.carreg["serrana"] = 5; pf.d.itens["binoculo"] = 1
	root.msaa_3d = Viewport.MSAA_DISABLED; root.disable_3d = true; var R := arg("res", "1600x900").split("x"); root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(R[0]), int(R[1]))      # ao gravar, o Godot abre do tamanho da tela inteira
	var P := arg("pos", "-779:-928:136").split(":"); var D := float(arg("dist", "46")); if not await abre(arg("mapa", "serra"), float(arg("hora", "7.6")), arg("clima", "nuvens")): return
	root.msaa_3d = Viewport.MSAA_DISABLED; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	if DisplayServer.get_name() != "headless": var So: GDScript = load("res://tools/testes/solta.gd"); So.arvore(j); So.mat(j.land.ground_mat); So.mat(j.land.water_mat)
	if arg("esc", "") != "": root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = float(arg("esc", "0.75"))
	e = j.eu; var yaw := deg_to_rad(float(P[2])); e.colocar(Transform3D(Basis(Vector3.UP, yaw), Vector3(float(P[0]), 0, float(P[1])))); e.reequipar(); e.z_i = 1; var f: Vector3 = e.frente(); var r := f.cross(Vector3.UP)
	# um macho grande e duas fêmeas pastando
	for b: RefCounted in j.fauna.todos: if b.f.sp == "cervo" and b.f.macho and not b.sumido and (al == null or float(b.f.q) > float(al.f.q)): al = b
	al.f.raro = ""; var junto := [al]
	for b: RefCounted in j.fauna.bandos[al.bando].m: if b != al and not b.sumido and junto.size() < 3: junto.append(b)
	for i in junto.size():
		var b: RefCounted = junto[i]; if b.no: b.no.queue_free(); b.no = null
		var p: Vector3 = e.global_position + f * (D + [0.0, 9.0, 5.0][i]) + r * [0.0, -8.0, 9.0][i]; p.y = j.land.height(p.x, p.z); b.pos = p; b.net_pos = p; b.vel = 0.0; b.quer_vel = 0.0; b.est = 0; b.alerta = 0.0; b.tem_destino = false; b.t_pensa = 9999.0; b.yaw = yaw + deg_to_rad([92.0, 60.0, 130.0][i]); b.rumo = b.yaw; b.clip = "graze"
	seed(int(arg("semente", "4"))); j.fauna._r.seed = int(arg("semente", "4")); await fisica(30); j._mundo(0.016, e.cam.global_position, true); j.fauna.mostrar_tudo(e.cam.global_position); await quadros(3)
	print("alvo ", al.f, " alt ", al.alt); e.yaw = yaw + 0.20; e.pitch = -0.03; j.ceu._acc = 9.0; root.disable_3d = false; if DisplayServer.get_name() != "headless": miudo(true); await quadros(6); miudo(false); if arg("esc", "") != "": root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = float(arg("esc", "0.75"))
	if arg("tempo", "") != "": await _mede(); return
	var F := func(s: float) -> int: return roundi(s / dt)
	var olho := func() -> Vector3: return al.centro() + Vector3(0, 0.3, 0)
	var peito := func() -> Vector3: return coracao()
	var segue := func() -> Vector3: return al.centro() + al.frente() * al.vel * 0.12
	var chao := func() -> Vector3: return al.pos + Vector3(0, 0.35, 0)
	# 1. anda e acha o bando
	j.hud._fila.clear()
	for c: Node in j.hud._avisos.get_children(): c.queue_free()
	var ini := Engine.get_process_frames(); hora("começa"); Input.action_press("frente"); await passa(F.call(2.3), olho, 1.9); Input.action_release("frente"); await passa(F.call(0.3), olho, 3.0)
	# 2. binóculo
	Input.action_press("binoculo"); await passa(2, olho, 5.0); Input.action_release("binoculo"); await passa(F.call(2.5), olho, 6.0); hora("viu"); Input.action_press("binoculo"); await passa(2, olho, 5.0); Input.action_release("binoculo"); await passa(F.call(0.75), olho, 5.0)
	# 3. mira, prende o ar e espera o coração entrar na linha
	Input.action_press("mirar"); await passa(F.call(1.1), peito, 6.0); al.clip = "alert"
	for b: RefCounted in junto: b.clip = "alert"
	Input.action_press("correr"); var esp := 0; var bate := false
	while esp < F.call(3.2):
		await passa(1, peito, 9.0); esp += 1; var o: Vector3 = e.cam.global_position; var h: Dictionary = al.raio(o, o + e.dir_mira() * 120.0); bate = not h.is_empty() and h.orgaos.any(func(x: Array) -> bool: return x[0] == "coracao")
		if esp > F.call(1.2) and bate: break
	print("tiro no quadro ", _n, " coração na linha: ", bate, " a ", snappedf(e.global_position.distance_to(al.pos), 0.1), " m, zoom ", e.zoom()); Input.action_press("atirar"); await passa(2); Input.action_release("atirar"); Input.action_release("correr")
	for b: RefCounted in junto: b.t_pensa = 0.0
	# 4. acompanha a corrida até cair
	var n := 0; var caiu := -1; await passa(F.call(0.25))
	while n < F.call(11.0):
		await passa(1, segue, 5.5); n += 1
		if al.morto() and caiu < 0: caiu = n; print("caiu %.1f s depois do tiro, a %.0f m" % [n * dt, e.global_position.distance_to(al.pos)])
		if caiu >= 0 and n - caiu > F.call(1.9): break
	Input.action_release("mirar"); print("feridas ", al.feridas, " est ", al.est); print("corte a %d %d" % [ini, Engine.get_process_frames()]); hora("fim da corrida")
	# 5. chega perto, a pé, e recolhe
	var v: Vector3 = e.global_position - al.pos; v.y = 0.0; v = v.normalized(); var p2: Vector3 = al.pos + v * 7.6; e.post = 0; e.colocar(Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)), p2)); _v = Vector2.ZERO
	root.disable_3d = false
	if DisplayServer.get_name() != "headless": miudo(true)
	for i in 14: _segue(chao.call(), 9.0); await process_frame
	if DisplayServer.get_name() != "headless": miudo(false); if arg("esc", "") != "": root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = float(arg("esc", "0.75"))
	await process_frame; await process_frame; ini = Engine.get_process_frames(); Input.action_press("frente"); n = 0
	while Vector2(e.global_position.x - al.pos.x, e.global_position.z - al.pos.z).length() > 2.35 and n < F.call(5.0): await passa(1, chao, 4.0); n += 1
	Input.action_release("frente"); await passa(F.call(1.1), chao, 4.0); print("ação ", j._ver_acao().get("txt", "nenhuma")); var d0: int = pf.d.dinheiro; Input.action_press("usar"); await passa(2); Input.action_release("usar"); await passa(F.call(3.3)); print("tela ", j.telas.aberta, " ganhou R$ ", int(pf.d.dinheiro) - d0)
	print("corte b %d %d" % [ini, Engine.get_process_frames()]); hora("acabou")
