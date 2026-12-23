extends "base.gd"
## Fotografa telas do jogo: --mapa --hora --clima --telas=inicio,mapas,jogo,pausa...
const SAI := "/tmp/rastro_fotos/"
var _t0 := Time.get_ticks_msec(); var _esc := 1.0; var _modo := 0
func hora(s: String) -> void: print("%.1f s  %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, s])
## quadros de preparo em resolução mínima; só os da foto saem inteiros
func miudo(on: bool) -> void:
	if on: _esc = root.scaling_3d_scale; _modo = root.scaling_3d_mode; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = 0.1
	else: root.scaling_3d_mode = _modo; root.scaling_3d_scale = _esc
func tira(n: String) -> void:
	hora("preparo pronto"); if not root.disable_3d and root.scaling_3d_scale < 0.11: await quadros(int(arg("prep", "3"))); miudo(false); hora("quadros inteiros")
	await quadros(int(arg("q", "4"))); hora("foto"); var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); DirAccess.make_dir_recursive_absolute(SAI); im.save_jpg(SAI + n + ".jpg", 0.92); print("foto ", n, " ", im.get_size())
## perfil cheio de coisas, para fotografar as telas com conteúdo
func _rico() -> void:
	var pf: Node = root.get_node("Perfil"); var Ar: GDScript = load("res://scripts/armas.gd"); var Sp: GDScript = load("res://scripts/species.gd"); pf.d = pf.novo(); pf.d.nome = "Lucas"; pf.d.dinheiro = 48250; pf.d.nivel = 14; pf.d.xp = 1500; pf.d.pontos = 2; pf.d.armas = ["cascavel", "serrana", "taquari", "carcara", "cobra"]; pf.d.lunetas = ["luneta_media", "luneta_curta", "luneta_longa"]; pf.d.mont = {"cascavel": "luneta_media", "serrana": "luneta_longa"}; pf.d.equip = ["serrana", "taquari", "carcara", ""]; pf.d.veic = ["quadriciclo"]; pf.d.hab = {"folego": 2, "rastro": 3, "firme": 1}
	for m: String in ["3006_sp", "3006_bond", "243_sp", "12_balote", "fl_media"]: pf.d.mun[m] = 36
	var r := RandomNumberGenerator.new(); r.seed = 9; var ds := [["cervo", "serra"], ["javali", "serra"], ["lebre", "serra"], ["raposa", "serra"], ["jacare", "pantanal"], ["onca", "pantanal"], ["capivara", "pantanal"], ["bufalo", "savana"], ["leao", "savana"], ["impala", "savana"], ["cervo", "serra"], ["urso", "serra"]]
	for q: Array in ds: var f: Dictionary = Sp.cria(q[0], r, r.randf() < 0.8, 0.5); var c: Dictionary = pf.contas(f, [{"o": {"coracao": 1}, "mun": "3006_sp", "dist": 40.0 + r.randf() * 260.0, "quem": 1}], 4.0, 1, 0); pf.registrar(f, c, q[1], "3006_sp", 6.0 + r.randf() * 14.0); pf.expor(pf.d.colheitas[0])
	for b: String in ["serra", "pantanal", "savana"]: pf.mapa(b).postos = ["sede", "posto1", "posto2"]; for sp: String in ["cervo", "javali", "onca", "leao"]: for k in 3: pf.descobrir_zona(b, sp, "%d:come" % k)
## põe um bicho da espécie pedida à frente do caçador, marcado e observado
func _marca(sp: String, d: float) -> void:
	var f: Vector3 = j.eu.frente(); var best: RefCounted = null
	for b: RefCounted in j.fauna.todos: if (sp == "1" or b.f.sp == sp) and not b.sumido and best == null: best = b
	if not best: print("sem ", sp); return
	var p: Vector3 = j.eu.global_position + f * d + f.cross(Vector3.UP) * float(arg("lado", "0")); p.y = j.land.height(p.x, p.z); best.pos = p; best.net_pos = p; best.tem_destino = false; best.yaw = j.eu.yaw + 1.3; j.fauna.mostrar_tudo(j.eu.cam.global_position); await quadros(2)
	j.marcados[best.id] = {"t": 180.0}; j._obs[best.id] = 1.0; j.hud._ficha = best.id; j.hud._ficha_t = 2.6; j.hud._ficha_a = 1.0; j.hud.pontos("Rastro examinado", 44, "pegada"); j.hud._pts_t = 0.6
func roda() -> void:
	var res := arg("res", "960x540").split("x"); root.size = Vector2i(int(res[0]), int(res[1])); root.get_node("Cfg").quality = int(arg("qual", "1")); root.get_node("Cfg").apply(); root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	if arg("ui", "") != "": root.disable_3d = true
	if arg("rico", "") != "": _rico()
	var pre := arg("pre", "f"); var telas: PackedStringArray = arg("telas", "inicio").split(",")
	for t in telas:
		if t in ["inicio", "mapas", "amigos", "creditos"]: main.telas._mostra(t, {}); await quadros(8); await tira(pre + "_" + t)
	if telas[-1] in ["inicio", "mapas", "amigos", "creditos"]: return
	root.disable_3d = true
	if not await abre(arg("mapa", "serra"), float(arg("hora", "8")), arg("clima", "nuvens")): return
	root.disable_3d = arg("ui", "") != ""; hora("mapa aberto"); if not root.disable_3d: miudo(true)
	root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X
	var pos := arg("pos", "")
	if pos != "": var q := pos.split(":"); j.eu.colocar(Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[2]))), Vector3(float(q[0]), j.land.height(float(q[0]), float(q[1])), float(q[1])))); j.eu.pitch = deg_to_rad(float(q[3]) if q.size() > 3 else 0.0); await fisica(4); j._mundo(0.016, j.eu.cam.global_position, true); j.fauna.mostrar_tudo(j.eu.cam.global_position)
	if arg("veic", "") != "":
		var m := arg("veic", ""); root.get_node("Perfil").d.veic = [m]; j.trazer_veiculo(m, j.lugares.sites[0]); var v: RigidBody3D = j.veiculos.values()[0]
		if pos != "": v.colocar(Transform3D(Basis(Vector3.UP, j.eu.yaw), j.eu.global_position))
		await fisica(30); j._pedir_banco(v, 0); await quadros(3); j.eu.orb = Vector2(deg_to_rad(float(arg("ox", "0"))), deg_to_rad(float(arg("oy", "-8"))))
	if arg("arma", "") != "": root.get_node("Perfil").d.armas.append(arg("arma", "")); root.get_node("Perfil").d.equip[0] = arg("arma", ""); j.eu.reequipar()
	if arg("segura", "") != "": Input.action_press(arg("segura", "")); await fisica(50)
	if arg("marca", "") != "": await _marca(arg("marca", ""), float(arg("dm", "90")))
	for t in telas:
		if t in ["inicio", "mapas", "amigos", "creditos"]: continue
		if t == "jogo": await tira(pre + "_jogo"); continue
		var p := t.split("."); if p[0] == "posto": j.telas.sel.posto = p[1] if p.size() > 1 else "loja"; if p.size() > 2: j.telas.sel.loja = p[2]
		if p.size() > 3: j.telas.sel["loja_" + p[2]] = p[3]
		j.telas.abrir(p[0], {"s": j.lugares.sites[0]} if p[0] == "posto" else ({"aba": p[1]} if p[0] == "diario" and p.size() > 1 else {})); await tira(pre + "_" + t.replace(".", "_")); j.telas.fechar(); await quadros(2)
