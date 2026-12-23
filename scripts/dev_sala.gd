extends SceneTree
## Fotografa o interior de uma casa como no jogo. Uso: dev_sala <saida> <casa> x:y:z:yaw:pitch[:fov] ...  (RES=LxA HORA=graus do sol SOLY=azimute)
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var res := OS.get_environment("RES").split("x"); var W := int(res[0]) if res.size() == 2 else 800; var H := int(res[1]) if res.size() == 2 else 450; root.size = Vector2i(W, H); root.msaa_3d = Viewport.MSAA_2X; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	RenderingServer.global_shader_parameter_set("wetness", 0.0)
	var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = float(OS.get_environment("EXP")) if OS.get_environment("EXP") != "" else 1.3; env.ssao_enabled = true; env.ssao_radius = 0.7; env.ssil_enabled = true; env.ssil_radius = 4.0
	var sk := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.25, 0.42, 0.70); ps.sky_horizon_color = Color(0.75, 0.80, 0.82); ps.ground_bottom_color = Color(0.12, 0.14, 0.07); ps.ground_horizon_color = Color(0.25, 0.28, 0.14); sk.sky_material = ps; env.sky = sk
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-(float(OS.get_environment("HORA")) if OS.get_environment("HORA") != "" else 34.0), float(OS.get_environment("SOLY")) if OS.get_environment("SOLY") != "" else 205.0, 0); l.light_energy = 3.0; l.light_color = Color(1.0, 0.90, 0.74); l.shadow_enabled = true; l.directional_shadow_max_distance = 40.0; root.add_child(l)
	var lu: Node3D = (load("res://scripts/lugares.gd") as GDScript).new(); root.add_child(lu); lu._casa(a[1], Vector2.ZERO, 0.0, 0.0); print("montada")
	var ch := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(80, 80); ch.mesh = pl; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.13, 0.15, 0.06); ch.material_override = m; root.add_child(ch)
	for q: Array in lu.get("_luzes"):
		(q[0] as OmniLight3D).light_energy = float(q[2]) * float(q[4]); if q[1]: PropLib.acende(q[1], "luz", 6.0 * float(q[4]))
	var cam := Camera3D.new(); cam.near = 0.03; root.add_child(cam); var imgs: Array[Image] = []; var base := float(PropLib.info(a[1]).get("base", 0.0))
	for i in range(2, a.size()):
		var q := a[i].split(":"); cam.fov = float(q[5]) if q.size() > 5 else 70.0; cam.position = Vector3(float(q[0]), float(q[1]) + base, float(q[2])); cam.rotation = Vector3(deg_to_rad(float(q[4])), deg_to_rad(float(q[3])), 0)
		for k in 12 if i == 2 else 5: await process_frame
		imgs.append(root.get_texture().get_image()); print(a[i])
	var cols := 2 if imgs.size() > 1 else 1; var o := Image.create(W * cols, H * ceili(imgs.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in imgs.size(): imgs[i].convert(Image.FORMAT_RGB8); o.blit_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(i % cols * W, i / cols * H))
	DirAccess.make_dir_recursive_absolute("/tmp/rastro_fotos"); o.save_jpg("/tmp/rastro_fotos/" + a[0] + ".jpg", 0.93); quit()
