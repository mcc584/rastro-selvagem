extends SceneTree
# uso: -s scripts/dev_bicho.gd -- saida especie:clipe:t:azimute:elevacao:dist[:alvo_y:alvo_z] ...
func _init():
	await process_frame
	var rz := OS.get_environment("RES").split("x"); root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(rz[0]), int(rz[1])) if rz.size() == 2 else Vector2i(640, 360)
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w := WorldEnvironment.new(); var e := Environment.new(); w.environment = e; root.add_child(w)
	e.background_mode = Environment.BG_SKY; var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.ground_bottom_color = Color(.18, .17, .12); ps.ground_horizon_color = Color(.45, .45, .4); sk.sky_material = ps; e.sky = sk
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ambient_light_sky_contribution = 1.0; e.ssao_enabled = true; e.tonemap_exposure = 1.1
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.shadow_enabled = true; s.light_energy = 1.7; s.light_color = Color(1, .93, .82); s.directional_shadow_max_distance = 20; root.add_child(s)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var m := StandardMaterial3D.new(); m.albedo_color = Color(.24, .25, .15); m.roughness = 1; g.material_override = m; root.add_child(g)
	root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED; RenderingServer.directional_shadow_atlas_set_size(1024, true)
	var c := Camera3D.new(); root.add_child(c); c.fov = 30; c.near = 0.05; c.make_current()
	var vs := root.size; var ims: Array[Image] = []; var cur := ""; var n: Node3D
	for q in a.slice(1):
		var p := q.split(":"); var h: float = Species.D[p[0]].h
		if p[0] != cur:
			if n: n.free()
			n = AnimalLib.make(p[0]); n.scale = Vector3.ONE * h; AnimalLib.add_horns(n, p[0], 3); root.add_child(n); cur = p[0]
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(p[1]); ap.seek(float(p[2]) * ap.current_animation_length, true); ap.pause()
		var az := deg_to_rad(float(p[3])); var el := deg_to_rad(float(p[4])); var t := Vector3(0, float(p[6]) if p.size() > 6 else 0.65, float(p[7]) if p.size() > 7 else 0.1) * h
		c.look_at_from_position(t + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * float(p[5]) * h, t)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		ims.append(root.get_texture().get_image())
	var col := 2 if ims.size() < 7 else 3; var o := Image.create(vs.x * col, vs.y * int(ceil(ims.size() / float(col))), false, ims[0].get_format())
	for i in ims.size(): o.blit_rect(ims[i], Rect2i(Vector2i.ZERO, vs), Vector2i(i % col * vs.x, i / col * vs.y))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/%s.jpg" % a[0], 0.9); quit()
