extends SceneTree
## Uso: dev_arma <saida> arma[+luneta]:azimute:elevacao:dist[:alvo_z[:alvo_y]] ...   (RES=LxA)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var res := OS.get_environment("RES").split("x"); var W := int(res[0]) if res.size() == 2 else 800; var H := int(res[1]) if res.size() == 2 else 400; root.size = Vector2i(W, H); root.msaa_3d = Viewport.MSAA_2X; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.17, 0.19, 0.21); env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.1
	var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.35, 0.45, 0.6); ps.sky_horizon_color = Color(0.85, 0.85, 0.82); ps.ground_bottom_color = Color(0.10, 0.09, 0.07); ps.ground_horizon_color = Color(0.45, 0.42, 0.36); sk.sky_material = ps; env.sky = sk; env.ssao_enabled = true; env.ssao_radius = 0.05
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-48, -35, 0); l.light_energy = 2.4; l.shadow_enabled = true; l.directional_shadow_max_distance = 6.0; root.add_child(l); var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-15, 140, 0); l2.light_energy = 0.7; root.add_child(l2)
	var cam := Camera3D.new(); cam.fov = 28; cam.near = 0.01; root.add_child(cam); var imgs: Array[Image] = []
	for i in range(1, a.size()):
		var q := a[i].split(":"); var nm := q[0].split("+"); var w := ArmaLib.make(nm[0], nm[1] if nm.size() > 1 else ""); root.add_child(w)
		var az := deg_to_rad(float(q[1])); var el := deg_to_rad(float(q[2])); var d := float(q[3]); var t := Vector3(0, float(q[5]) if q.size() > 5 else -0.03, float(q[4]) if q.size() > 4 else -0.2)
		cam.position = t + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d; cam.look_at(t)
		for k in 6: await process_frame
		imgs.append(root.get_texture().get_image()); w.queue_free(); print(a[i])
	var cols := 2 if imgs.size() > 1 else 1; var o := Image.create(W * cols, H * ceili(imgs.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in imgs.size(): imgs[i].convert(Image.FORMAT_RGB8); o.blit_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(i % cols * W, i / cols * H))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/" + a[0] + ".jpg", 0.93); quit()
