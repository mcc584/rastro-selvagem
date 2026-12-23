extends SceneTree
## Ferramenta de desenvolvimento: fotografa bichos, armas e veículos em fundo transparente para a interface.
## Uso: -s res://scripts/dev_fotos.gd -- [bichos] [itens] [só um nome]
var vp: SubViewport
var cam: Camera3D
var palco: Node3D
func _initialize() -> void: _vai.call_deferred()
func _vai() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args(); var so := ""; for q in a: if not q in ["bichos", "itens"]: so = q
	for d: String in ["bichos", "itens"]: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/" + d))
	vp = SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X; vp.size = Vector2i(1040, 700); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; root.add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.75; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05; env.tonemap_white = 4.0
	var sky := Sky.new(); var ps := ProceduralSkyMaterial.new(); ps.sky_top_color = Color(0.45, 0.52, 0.62); ps.sky_horizon_color = Color(0.95, 0.90, 0.82); ps.ground_bottom_color = Color(0.12, 0.10, 0.08); ps.ground_horizon_color = Color(0.42, 0.37, 0.30); sky.sky_material = ps; env.sky = sky; var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	for q: Array in [[Vector3(-40, -30, 0), 2.1, Color(1.0, 0.95, 0.86), true], [Vector3(-14, 135, 0), 1.3, Color(0.75, 0.86, 1.0), false], [Vector3(-10, 60, 0), 0.5, Color(1.0, 0.86, 0.7), false]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.light_color = q[2]; l.shadow_enabled = q[3]; l.directional_shadow_max_distance = 30.0; l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; vp.add_child(l)
	cam = Camera3D.new(); cam.fov = 20.0; cam.near = 0.02; cam.far = 200.0; vp.add_child(cam); palco = Node3D.new(); vp.add_child(palco); cam.make_current()
	if a.is_empty() or "bichos" in a or so in Species.D:
		for sp: String in Species.D:
			if so != "" and so != sp or so == "" and FileAccess.file_exists("res://assets/ui/bichos/%s.png" % sp): continue
			await _bicho(sp)
		if so in ["", "leoa"] and (so != "" or not FileAccess.file_exists("res://assets/ui/bichos/leoa.png")): await _bicho("leoa")
	if a.is_empty() or "itens" in a or so != "" and not so in Species.D:
		for id: String in Armas.ARMAS: if so in ["", id]: await _peca("itens/" + id, ArmaLib.make(id), 1.35, 0.10, 1.03, 62.0 if id == "carcara" else 0.0)
		for id: String in Armas.LUNETAS: if so in ["", id]: await _peca("itens/" + id, ArmaLib.make(Armas.luneta_modelo(id)), 1.15, 0.16, 1.05)
		for id: String in Armas.MUN: if so in ["", id]: await _peca("itens/" + id, ArmaLib.make(Armas.MUN[id].cap), 1.2 if Armas.MUN[id].cap != "flecha" else PI - 0.44, 0.20 if Armas.MUN[id].cap != "flecha" else 0.10, 1.06 if Armas.MUN[id].cap != "flecha" else 1.24)
		for id: String in Armas.VEICULOS: if so in ["", id]: await _peca("itens/" + id, PropLib.make(id), 2.45, 0.20, 1.0)
		for id: String in ["barraca", "torre"]: if so in ["", id]: await _peca("itens/" + id, PropLib.make(PropLib.montavel(id)), 2.5, 0.16, 1.0)
		if so in ["", "binoculo"]: await _peca("itens/binoculo", ArmaLib.make("binoculo"), 2.5, 0.30, 1.04)
		if so in ["", "telemetro"]: await _peca("itens/telemetro", ArmaLib.make("binoculo"), 0.75, 0.24, 1.04)
	print("fotos prontas"); quit()

func _bicho(sp: String) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5; var f: Dictionary = {}
	for i in 400:      # um macho bonito, sem cor rara
		var g := Species.cria("leao" if sp == "leoa" else sp, r, sp != "leoa"); if str(g.raro) == "" and not g.lenda and (f.is_empty() or float(g.q) > float(f.q)) and float(g.q) < 0.93: f = g
	var b := Bicho.new(); b.ficha(f); b.clip = "alert" if sp in ["cervo", "corca", "alce", "pantaneiro", "impala", "cudo", "leao", "lobo"] else "idle"; var no := Node3D.new(); palco.add_child(no); b.aparece(no)
	if b.ap: b.ap.advance(0.7)
	_rapido(no)
	var p0: Vector2 = Vector2(1.12, 0.06); await _enquadra(no, p0.x, p0.y, 1.03, b.alt if sp != "jacare" else 0.0); await _tira("bichos/" + sp); no.free()

## deita: graus em torno do eixo da vista, para a peça alta aproveitar a largura do quadro.
func _peca(n: String, no: Node3D, giro: float, subir: float, folga: float, deita := 0.0) -> void:
	var pai := Node3D.new(); palco.add_child(pai); pai.add_child(no); no.rotation.x = deg_to_rad(deita); _rapido(no); var t := Vitrine.medida(no).size.length()
	if t < 0.3 or n.begins_with("itens/fl_"): no.scale *= (0.8 if t < 0.3 else 4.0) / t      # munição: o material das armas some a menos de 20 cm da câmera
	await _enquadra(pai, giro, subir, folga, 0.0); await _tira(n); pai.free()

## No renderizador por processador a textura comprimida é muito lenta: SOLTA aponta para um script que a abre na memória.
func _rapido(no: Node) -> void: var s := OS.get_environment("SOLTA"); if s != "": load(s).arvore(no)

## Enquadra pela silhueta de verdade: fotografa, mede os pontos opacos e ajusta.
func _enquadra(no: Node3D, giro: float, subir: float, folga: float, _alt: float) -> void:
	var a := Vitrine.medida(no); var alvo := a.get_center(); var dist := maxf(a.size.length(), 0.02) * 0.5 / sin(deg_to_rad(cam.fov * 0.5)) * 1.25; var v := Vector3(sin(giro) * cos(subir), sin(subir), cos(giro) * cos(subir)); cam.near = dist * 0.05; cam.far = dist * 4.0
	vp.msaa_3d = Viewport.MSAA_DISABLED; vp.size = Vector2i(260, 175)
	for k in 3:
		cam.look_at_from_position(alvo + v * dist, alvo); await _render(); var im := vp.get_texture().get_image(); var u := im.get_used_rect()
		if u.size.x < 4: return
		var c := Vector2(u.position) + Vector2(u.size) * 0.5 - Vector2(vp.size) * 0.5; var h := 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) / vp.size.y; alvo += cam.global_basis.x * c.x * h - cam.global_basis.y * c.y * h; var e := maxf(float(u.size.x) / vp.size.x, float(u.size.y) / vp.size.y) * folga * 1.04; dist *= clampf(e, 0.05, 2.0)
	cam.look_at_from_position(alvo + v * dist, alvo); vp.msaa_3d = Viewport.MSAA_4X; vp.size = Vector2i(1040, 700)

func _render() -> void:
	for i in 2: vp.render_target_update_mode = SubViewport.UPDATE_ONCE; await process_frame; await RenderingServer.frame_post_draw

func _tira(n: String) -> void:
	await _render(); var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(520, 350, Image.INTERPOLATE_LANCZOS); im.save_png(ProjectSettings.globalize_path("res://assets/ui/%s.png" % n)); print(n, " ", im.get_used_rect())
