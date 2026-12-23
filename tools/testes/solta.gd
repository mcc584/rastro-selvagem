extends RefCounted
## Só para as fotos no renderizador por processador: ele decodifica BC7 texel a texel e demora demais. Troca as texturas comprimidas por RGBA na memória.
static var _c := {}
static func tex(t: Texture2D, max_: int) -> Texture2D:
	if t == null or t is ImageTexture: return t
	if not _c.has(t):
		var im := t.get_image()
		if im == null or not im.is_compressed() or im.get_width() > max_: _c[t] = t
		else: im.decompress(); _c[t] = ImageTexture.create_from_image(im)
	return _c[t]
static func mat(m: Material, max_ := 4096) -> void:
	if m == null or _c.has(m): return
	_c[m] = true
	if m is ShaderMaterial and m.shader:
		for u: Dictionary in m.shader.get_shader_uniform_list():
			var v: Variant = m.get_shader_parameter(u.name)
			if v is Texture2D: m.set_shader_parameter(u.name, tex(v, max_))
	elif m is BaseMaterial3D:
		for k in BaseMaterial3D.TEXTURE_MAX: var t: Texture2D = m.get_texture(k); if t: m.set_texture(k, tex(t, max_))
	mat(m.next_pass, max_)
static func malha(q: Mesh, max_ := 4096) -> void: if q: for i in q.get_surface_count(): mat(q.surface_get_material(i), max_)
static func arvore(n: Node, max_ := 4096) -> void:
	if n is GeometryInstance3D:
		mat(n.material_override, max_); mat(n.material_overlay, max_)
		if n is MeshInstance3D:
			malha(n.mesh, max_)
			for i in n.get_surface_override_material_count(): mat(n.get_surface_override_material(i), max_)
		elif n is MultiMeshInstance3D and n.multimesh: malha(n.multimesh.mesh, max_)
	for c in n.get_children(): arvore(c, max_)
