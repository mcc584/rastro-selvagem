extends SceneTree
# uso: -s scripts/dev_mapa.gd -- saida bioma hora clima x:z:altura:giro:inclina[:fov] ...   (LIGHT=1 = qualidade baixa)
func _init():
	await process_frame
	var rz := OS.get_environment("RES").split("x"); root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(rz[0]), int(rz[1])) if rz.size() == 2 else Vector2i(640, 360)
	var a := OS.get_cmdline_user_args(); var t0 := Time.get_ticks_msec(); var vs := root.size; var no := OS.get_environment("SEM")
	root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X; RenderingServer.directional_shadow_atlas_set_size(1024 if vs.x < 700 else 2048, true)
	var l := Land.new(); root.add_child(l); l.load_data(a[1]); l.build(); print("relevo ", Time.get_ticks_msec() - t0)
	var c := Ceu.new(); c.bioma = a[1]; c.land = l; root.add_child(c); c.hora = float(a[2]); c.set_clima(a[3], true); c.quality({"sombra": 140.0, "nuvem": 16, "ssao": false, "ssil": false, "volfog": no.contains("V"), "pingos": 4000}); l.ground.base = 90.0
	var f := Flora.new(); f.tree_near = 60.0
	if not no.contains("F"): root.add_child(f); f.setup(l); print("flora ", Time.get_ticks_msec() - t0)
	f.alcance()
	var g := Relva.new(); 
	if not no.contains("G"): root.add_child(g); g.setup(l, {"relva": 48.0, "folhas": 9, "folhas_raio": 11.0, "cartas": 4.0})
	var cam := Camera3D.new(); cam.near = 0.08; cam.far = 14000.0; root.add_child(cam); cam.make_current(); var ims: Array[Image] = []
	for q in a.slice(4):
		var p := q.split(":"); var x := float(p[0]); var z := float(p[1]); var y := maxf(l.height(x, z), l.water(x, z)) + float(p[2]); cam.position = Vector3(x, y, z); cam.rotation = Vector3(deg_to_rad(float(p[4])), deg_to_rad(float(p[3])), 0); cam.fov = float(p[5]) if p.size() > 5 else 62.0
		RenderingServer.global_shader_parameter_set("player_pos", Vector3(x, y - 1.7, z)); l.ground.update(cam.position, true); l.sea.update(cam.position, true)
		RenderingServer.global_shader_parameter_set("relevo_base", 1e9 if no.contains("R") or (p.size() > 6 and p[6] == "r") else l.ground.base)      # compara: árvores sem acompanhar a malha
		if not no.contains("F"): f.update(cam.position, true)
		g.update(cam.position); c.tempo = 40.0; c.tick(0.4, cam.position); l.water_mat.set_shader_parameter("tempo", 31.7)
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		ims.append(root.get_texture().get_image()); DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); ims[-1].save_jpg("/tmp/rastro_fotos/%s_%d.jpg" % [a[0], ims.size()], 0.92); print(q, " ", Time.get_ticks_msec() - t0, " nós ", l.ground.count(), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " chamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var col := 1 if ims.size() == 1 else (2 if ims.size() < 7 else 3); var o := Image.create(vs.x * col, vs.y * int(ceil(ims.size() / float(col))), false, ims[0].get_format())
	for i in ims.size(): o.blit_rect(ims[i], Rect2i(Vector2i.ZERO, vs), Vector2i(i % col * vs.x, i / col * vs.y))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/%s.jpg" % a[0], 0.92); quit()
