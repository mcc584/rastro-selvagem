extends SceneTree
# uso: -s scripts/dev_planta.gd -- saida bioma planta:altura:dist[:lod] ...
func _init():
	await process_frame
	var rz := OS.get_environment("RES").split("x"); root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(rz[0]), int(rz[1])) if rz.size() == 2 else Vector2i(640, 360)
	await process_frame
	var a := OS.get_cmdline_user_args(); Plants.bioma = a[1]
	var w := WorldEnvironment.new(); var e := Environment.new(); w.environment = e; root.add_child(w)
	e.background_mode = Environment.BG_SKY; var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.ground_bottom_color = Color(.18, .17, .12); ps.ground_horizon_color = Color(.45, .45, .4); sk.sky_material = ps; e.sky = sk
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; e.tonemap_exposure = 1.1
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.shadow_enabled = true; s.light_energy = 1.7; s.light_color = Color(1, .93, .82); s.directional_shadow_max_distance = 80; root.add_child(s)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); g.mesh = pm; var m := StandardMaterial3D.new(); m.albedo_color = Color(.24, .25, .15); m.roughness = 1; g.material_override = m; root.add_child(g)
	root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED; RenderingServer.directional_shadow_atlas_set_size(1024, true)
	var c := Camera3D.new(); root.add_child(c); c.fov = 32; c.near = 0.05; c.make_current()
	var ims: Array[Image] = []; var vs := root.size
	for q in a.slice(2):
		var p := q.split(":"); var h := float(p[1]); var ds := float(p[2]); var lod := int(p[3]) if p.size() > 3 else 0; var o := Node3D.new(); root.add_child(o)
		var ms := Plants.dress(Plants.meshes(p[0])[lod], p[0], -10.0, 9999.0)
		for i in (3 if ds > 4 else 1):
			var mi := MeshInstance3D.new(); mi.mesh = ms; mi.scale = Vector3.ONE * h * [1.0, .85, 1.1][i]; mi.position = Vector3([0.0, -1.0, 1.05][i] * h * .9, 0, [0.0, -.8, -1.1][i] * h); mi.rotation.y = i * 1.9; o.add_child(mi)
		c.look_at_from_position(Vector3(0, maxf(h * .35, 1.0 if h < 3 else 1.7), ds), Vector3(0, h * (.45 if h > .4 else .1), 0))
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		ims.append(root.get_texture().get_image()); o.free(); print(p[0], " ", Time.get_ticks_msec(), " ", root.size)
	var col := 3 if ims.size() > 4 else 2; var out := Image.create(vs.x * col, vs.y * int(ceil(ims.size() / float(col))), false, ims[0].get_format())
	for i in ims.size(): out.blit_rect(ims[i], Rect2i(Vector2i.ZERO, vs), Vector2i(i % col * vs.x, i / col * vs.y))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); out.save_jpg("/tmp/rastro_fotos/%s.jpg" % a[0], 0.9); quit()
