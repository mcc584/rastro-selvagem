extends SceneTree
## Uso: dev_pose <saida> <dist> <alvo_y> <az> pose ...  pose = arma[+luneta]/post/mira/vel/fase/assento/estado/u   (estado/u: animação da arma)
## Com "fps" no lugar de dist: vista em primeira pessoa (post ignorado; mira 0..1)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var res := OS.get_environment("RES").split("x"); var W := int(res[0]) if res.size() == 2 else 400; var H := int(res[1]) if res.size() == 2 else 480; root.size = Vector2i(W, H); root.msaa_3d = Viewport.MSAA_2X
	var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.2
	var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.35, 0.45, 0.6); ps.sky_horizon_color = Color(0.75, 0.78, 0.78); ps.ground_bottom_color = Color(0.20, 0.18, 0.12); ps.ground_horizon_color = Color(0.45, 0.42, 0.32); sk.sky_material = ps; env.sky = sk; env.ssao_enabled = false
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we); var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42, 140, 0); l.light_energy = 2.4; l.shadow_enabled = OS.has_environment("SOMBRA"); l.directional_shadow_max_distance = 15.0; root.add_child(l)
	var ch := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); ch.mesh = pm; var cm := StandardMaterial3D.new(); cm.albedo_color = Color(0.22, 0.21, 0.14); ch.material_override = cm; root.add_child(ch)
	var cam := Camera3D.new(); cam.near = 0.02; root.add_child(cam); var imgs: Array[Image] = []; var fps := a[1] == "fps"
	for k in range(4, a.size()):
		var q := a[k].split("/"); var w := q[0].split("+"); var c := Corpo.new(); root.add_child(c); c.montar(fps); c.vestir({"chapeu": k % 3, "cor": 0}); var m: ArmaMao = null
		if w[0] != "": c.por_arma(w[0], w[1] if w.size() > 1 else ""); m = ArmaMao.new(w[0], c.arma)
		c.post = float(q[1]); c.mira = float(q[2]); c.vel = Vector3(0, 0, -float(q[3])); c.fase = float(q[4]); c.assento = q[5] if q.size() > 5 else ""
		if m:
			if q.size() > 6 and q[6] == "puxa": m.puxa = float(q[7])
			elif q.size() > 6 and q[6] != "": m.comecar(q[6], 1.0); m.tick(float(q[7]))
			m.gat = 0.0; if m.estado == "pronta": m.tick(0.0)
			c.alvo_r = m.r; c.alvo_l = m.l; c.dedos_r = m.dedos_r; c.dedos_l = m.dedos_l
		if fps:
			ch.position.y = 0.0; cam.position = Vector3(0, 1.62, 0); cam.rotation = Vector3.ZERO; cam.fov = 62; var vm := ArmaVm.new(); vm.corpo = c; vm.mao = m; vm.mira = float(q[2]); vm.luneta = w[1] if w.size() > 1 else ""; root.add_child(vm); vm.global_transform = cam.global_transform; c.get_parent().remove_child(c); vm.add_child(c); for z in 30: vm.posicionar(0.016)
		else:
			if c.assento != "": c.position.y = 0.75
			c.pose(0.0); var az := deg_to_rad(float(a[3])); var t := Vector3(0, float(a[2]), 0); cam.fov = 30; cam.position = t + Vector3(sin(az), 0.12, cos(az)) * float(a[1]); cam.look_at(t)
		for z in 4: await process_frame
		imgs.append(root.get_texture().get_image()); c.queue_free(); print(a[k])
	var n := mini(imgs.size(), 5); var o := Image.create(W * n, H * ceili(imgs.size() / float(n)), false, Image.FORMAT_RGB8)
	for i in imgs.size(): imgs[i].convert(Image.FORMAT_RGB8); o.blit_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(i % n * W, i / n * H))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/" + a[0] + ".jpg", 0.92); quit()
