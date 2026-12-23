extends SceneTree
## Uso: dev_corpo <saida> vista ...   vista = azimute:elevacao:dist:alvo_y[:x[:z[:ocultos separados por +]]]
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var res := OS.get_environment("RES").split("x"); var W := int(res[0]) if res.size() == 2 else 400; var H := int(res[1]) if res.size() == 2 else 600; root.size = Vector2i(W, H); root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.20, 0.23, 0.25); env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.25
	var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.35, 0.45, 0.6); ps.sky_horizon_color = Color(0.85, 0.85, 0.82); ps.ground_bottom_color = Color(0.12, 0.10, 0.08); ps.ground_horizon_color = Color(0.45, 0.42, 0.36); sk.sky_material = ps; env.sky = sk; env.ssao_enabled = true; env.ssao_radius = 0.2
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we); var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-38, float(OS.get_environment("LUZ")) if OS.has_environment("LUZ") else 150.0, 0); l.light_energy = 2.6; l.shadow_enabled = true; l.directional_shadow_max_distance = 12.0; root.add_child(l)
	var cam := Camera3D.new(); cam.fov = 30; cam.near = 0.01; root.add_child(cam); var imgs: Array[Image] = []
	var c: Node3D = (load("res://assets/hunter/cacador.glb") as PackedScene).instantiate(); root.add_child(c); var ms := {}
	for n in ["corpo", "bracos"]:
		var p := "res://assets/hunter/%s" % ("bracos" if n == "bracos" and ResourceLoader.exists("res://assets/hunter/bracos_cor.png") else "cacador"); var m := ORMMaterial3D.new(); m.albedo_texture = load(p + "_cor.png"); m.normal_enabled = true; m.normal_texture = load(p + "_nor.png"); m.orm_texture = load(p + "_orm.png"); m.ao_enabled = true; ms[n] = m
	for q: Node in c.find_children("*", "MeshInstance3D", true, false): (q as MeshInstance3D).material_override = ms["bracos" if q.name == "bracos" else "corpo"]
	for i in range(1, a.size()):
		var q := a[i].split(":"); var az := deg_to_rad(float(q[0])); var el := deg_to_rad(float(q[1])); var d := float(q[2]); var t := Vector3(float(q[4]) if q.size() > 4 else 0.0, float(q[3]), float(q[5]) if q.size() > 5 else 0.0)
		for m: Node in c.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).visible = not (str(m.name) in (q[6] if q.size() > 6 else "gorro+chapeu").split("+"))
		cam.position = t + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d; cam.look_at(t)
		for k in 6: await process_frame
		imgs.append(root.get_texture().get_image()); print(a[i])
	var o := Image.create(W * imgs.size(), H, false, Image.FORMAT_RGB8)
	for i in imgs.size(): imgs[i].convert(Image.FORMAT_RGB8); o.blit_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(i * W, 0))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/" + a[0] + ".jpg", 0.92); quit()
