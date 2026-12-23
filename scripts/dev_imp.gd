extends SceneTree
# Desenha as 8 vistas de cada árvore (cor, normal, máscara). uso: -s scripts/dev_imp.gd -- pasta kind...
func _init():
	await process_frame
	root.mode = Window.MODE_WINDOWED; root.size = Vector2i(64, 64)
	var a := OS.get_cmdline_user_args(); var o := a[0]
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 1024); vp.transparent_bg = true; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X; root.add_child(vp)
	var r := Node3D.new(); vp.add_child(r); var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.near = 0.05; cam.far = 20.0; r.add_child(cam)
	var sh: Shader = load("res://shaders/assar.gdshader"); var js := {}
	for n in a.slice(1):
		if FileAccess.file_exists("%s/%s.json" % [o, n]): continue
		var m: Mesh = Plants.meshes(n)[0].duplicate(); var l: Dictionary = Plants.LOOK[n]; var ms: Array[ShaderMaterial] = []
		for i in m.get_surface_count():
			var nm := m.surface_get_material(i).resource_name.split("_", true, 1); var q := ShaderMaterial.new(); q.shader = sh; var lf: bool = nm[0] == "Leaf"
			q.set_shader_parameter("tex", _png(("leaf_" if lf else "bark_") + nm[1])); q.set_shader_parameter("folha", lf); q.set_shader_parameter("tint", l.get("tint" if lf else "casca", Color.WHITE)); m.surface_set_material(i, q); ms.append(q)
		var mi := MeshInstance3D.new(); mi.mesh = m; r.add_child(mi); var bb := m.get_aabb(); var w := 0.0
		for v in [bb.position.x, bb.end.x, bb.position.z, bb.end.z]: w = maxf(w, absf(v))
		w = maxf(1.04, w * 2.06); js[n] = snappedf(w, 0.0001); cam.size = w
		for c in 8:
			var az := c * PI / 4.0; var t := Vector3(0, w * 0.5 - 0.02, 0); cam.look_at_from_position(t + Vector3(sin(az), 0, cos(az)) * 6.0, t)
			for mo in 3:
				for q in ms: q.set_shader_parameter("modo", mo)
				await process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.save_png("%s/%s_%d_%d.png" % [o, n, c, mo])
		mi.free(); print(n, " ", w, " ", Time.get_ticks_msec())
		var f := FileAccess.open("%s/%s.json" % [o, n], FileAccess.WRITE); f.store_string(str(w)); f.close()
	quit()

## Lê o PNG original (sem a compressão da placa de vídeo, que o renderizador por processador lê muito devagar).
var _t := {}
func _png(n: String) -> Texture2D:
	if not _t.has(n): var i := Image.load_from_file(ProjectSettings.globalize_path("res://assets/plants/%s.png" % n)); i.generate_mipmaps(); _t[n] = ImageTexture.create_from_image(i)
	return _t[n]
