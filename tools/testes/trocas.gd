extends "foto.gd"
## Filma as trocas de arma, câmera, veículo e tela em tamanho pequeno, um arquivo por quadro, para pisca.py procurar quadros que piscam.
## Sem janela, mede a câmera, o zoom, a arma e o binóculo em todos os quadros e acusa saltos de um quadro só.
## --pasta=/tmp/rastro_troca  --res=640x360  --qual=1  --partes=armas,luneta,telas,torre,casa,veiculo,viagem,colheita
var e: CharacterBody3D
var _n := 0
var _pasta := ""
func passa(k: int) -> void:
	for i in k * int(arg("vezes", "1")):      # a 60 quadros por segundo, --vezes=2 mantém as durações
		if DisplayServer.get_name() == "headless": await process_frame; _mede_quadro(); _n += 1; continue
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png(_pasta + "/q%08d.png" % _n); _n += 1
var _fase := ""
var _med: Array[PackedFloat32Array] = []
var _fases: PackedStringArray = []
const CANAL := ["câmera x", "câmera y", "câmera z", "giro", "inclinação", "tombo", "zoom", "arma x", "arma y", "arma z", "binóculo x", "binóculo y", "binóculo z"]
const LIMITE := [0.06, 0.06, 0.06, 3.0, 3.0, 2.0, 3.0, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05]
func fase(s: String) -> void: print("fase %d %s" % [_n, s]); _fase = s
## Sem imagem: guarda onde estão a câmera, o zoom, a arma e o binóculo em cada quadro, do jeito que seriam desenhados.
func _mede_quadro() -> void:
	var c: Camera3D = root.get_camera_3d(); var base: Vector3 = e.veic.global_position if e.veic else e.global_position; var d := c.global_position - base; var r := c.global_rotation; var inv := c.global_transform.affine_inverse()
	var v := PackedFloat32Array([d.x, d.y, d.z, rad_to_deg(r.y), rad_to_deg(r.x), rad_to_deg(r.z), c.fov, NAN, NAN, NAN, NAN, NAN, NAN])
	if e.vm.visible: var p: Vector3 = inv * e.vm.corpo.arma.global_position; v[7] = p.x; v[8] = p.y; v[9] = p.z
	if e.vb.visible: var p: Vector3 = inv * e.vb.corpo.arma.global_position; v[10] = p.x; v[11] = p.y; v[12] = p.z
	_med.append(v); _fases.append(_fase)
## Pico de um quadro: o valor salta e volta. É o que o olho vê como pisca.
func _picos() -> int:
	var t := 0
	for k in CANAL.size():
		for i in range(1, _med.size() - 1):
			var a := _med[i - 1][k]; var b := _med[i][k]; var c := _med[i + 1][k]
			if k < 3 or k >= 7:      # peça que some ou aparece por um quadro só
				if is_nan(a) and not is_nan(b) and is_nan(c) or not is_nan(a) and is_nan(b) and not is_nan(c): t += 1; print("PICO quadro %d (%s): %s aparece ou some por um quadro" % [i, _fases[i], CANAL[k]]); continue
			if is_nan(a) or is_nan(b) or is_nan(c): continue
			var x := b - a; var y := c - b
			if k in [3, 5]: x = wrapf(x, -180.0, 180.0); y = wrapf(y, -180.0, 180.0)
			if x * y < 0.0 and minf(absf(x), absf(y)) > LIMITE[k]: t += 1; print("PICO quadro %d (%s): %s %.3f, %.3f, %.3f" % [i, _fases[i], CANAL[k], a, b, c])
	return t
func tecla(a: String, k: int) -> void:
	fase(a); Input.action_press(a); await passa(2); Input.action_release(a); await passa(k)
func acao(s: String, k: int) -> void:
	fase(s + ": " + str(j._ver_acao().get("txt", "nada"))); j.usar(); await passa(k)
func firma(n := 40) -> void:
	RenderingServer.render_loop_enabled = false; await fisica(n); j._mundo(0.016, e.cam.global_position, true); RenderingServer.render_loop_enabled = true; await quadros(3)
func _armas() -> void:
	await firma(); fase("parado"); await passa(6); await tecla("arma2", 24); await tecla("arma1", 24); await tecla("atirar", 40); await tecla("recarregar", 90); await tecla("agachar", 14); await tecla("deitar", 20); await tecla("agachar", 16); await tecla("agachar", 14); await tecla("pular", 26); await tecla("guardar", 24); await tecla("arma1", 26)
	await tecla("lanterna", 4); await tecla("lanterna", 4); fase("corre"); Input.action_press("frente"); Input.action_press("correr"); await passa(30); Input.action_release("correr"); await passa(12); Input.action_release("frente"); await passa(8)
func _lunetas() -> void:
	e.pitch = 0.0; await firma(); fase("mira"); Input.action_press("mirar"); await passa(26); await tecla("arma_mais", 5); await tecla("arma_menos", 5); fase("abaixa"); Input.action_release("mirar"); await passa(16); await tecla("binoculo", 34); await tecla("mirar", 16); await tecla("mirar", 16); await tecla("binoculo", 30)
func _menus() -> void:
	await firma()
	for t: String in ["mapa", "diario", "pausar"]: await tecla(t, 7); fase("fecha " + t); j.telas.fechar(); await passa(7)
	fase("loja"); j.telas.abrir("posto", {"s": j.lugares.sites[0]}); await passa(8); fase("fecha loja"); j.telas.fechar(); await passa(8)
func _sobe() -> void:
	var t: Dictionary = j.lugares.torres[0]; e.colocar(Transform3D(Basis(Vector3.UP, 0.0), t.pe)); await firma(); await acao("torre", 170); fase("anda na torre"); Input.action_press("frente"); await passa(12); Input.action_release("frente"); await tecla("binoculo", 24); await tecla("binoculo", 24)
	e.global_position = t.topo; await fisica(4); e.pitch = -0.5; await quadros(3); await acao("desce", 170); e.pitch = 0.0
func _casa() -> void:
	var s: Dictionary = j.lugares.sites[0]; var no: Node3D = s.no; var D := float(load("res://scripts/prop_lib.gd").info("sede").dim[1]); var L := func(x: float, z: float) -> Vector3: return no.transform * Vector3(x, 0, z)
	e.colocar(Transform3D(Basis(Vector3.UP, s.yaw + PI), L.call(0.0, -D * 0.5 - 2.2))); e.pitch = 0.0; await firma(); fase("entra na casa"); Input.action_press("frente"); await passa(45); Input.action_release("frente"); await passa(6); fase("gira"); 
	for i in 24: e.yaw += TAU / 24.0; await passa(1)
	for u: Dictionary in j.lugares.usos:
		if u.s == s and u.aba == "dormir": fase("dorme"); j.descansar(6.0, u); await passa(70); break
func _dirige() -> void:
	var v: RigidBody3D = null
	for m: String in ["quadriciclo", "jipe"]:
		root.get_node("Perfil").d.veic = [m]; j.trazer_veiculo(m, j.lugares.sites[0]); await firma(60)
		for q: RigidBody3D in j.veiculos.values(): if q.modelo == m: v = q
		e.colocar(Transform3D(Basis(Vector3.UP, v.global_rotation.y), v.global_transform * Vector3(-2.0, 0.0, 0.3))); var d: Vector3 = v.global_position - e.global_position; e.yaw = atan2(-d.x, -d.z); e.pitch = -0.2; await firma(12)
		fase(m); j._pedir_banco(v, 0); await passa(20); print("ao volante: ", e.veic != null); fase("acelera"); Input.action_press("frente"); await passa(40); Input.action_release("frente"); await tecla("lanterna", 4); await tecla("binoculo", 6); await tecla("binoculo", 6); fase("freia"); Input.action_press("pular"); await passa(20); Input.action_release("pular"); await tecla("usar", 24)
func _viaja() -> void:
	await firma(); var s: Dictionary = j.lugares.sites[1]; fase("viaja"); j.viajar(s.nasce, s.nome, s.n); await passa(90)
func _colhe() -> void:
	var b: RefCounted = null
	for q: RefCounted in j.fauna.todos: if not q.sumido and not q.morto() and float(q.f.peso) > 40.0 and float(q.f.peso) < 300.0: b = q
	var f: Vector3 = e.frente(); var p: Vector3 = e.global_position + f * 12.0; p.y = j.land.height(p.x, p.z); b.pos = p; b.net_pos = p; b.yaw = e.yaw + 1.5; b.tem_destino = false; b.t_pensa = 30.0; j.fauna.mostrar_tudo(e.cam.global_position); await firma(6)
	var o: Vector3 = e.cam.global_position; var c: Vector3 = b.centro(); var d := (c - o).normalized(); e.yaw = atan2(-d.x, -d.z); e.pitch = asin(d.y); await quadros(3); fase("tiro perto"); j.bal.disparar(o, d, "3006_sp", j.meu_id, true, 0.0, false, 1.0); b.t_pensa = 0.0; await passa(80); print("estado do bicho ", b.est, " feridas ", b.feridas.size())
	if not b.morto(): b.sangue = 0.0; await passa(30)
	e.colocar(Transform3D(Basis(Vector3.UP, e.yaw), b.pos + Vector3(1.6, 0, 0))); d = (b.pos + Vector3(0, 0.3, 0) - (e.global_position + Vector3(0, 1.6, 0))).normalized(); e.yaw = atan2(-d.x, -d.z); e.pitch = asin(d.y); await firma(12); await acao("colhe", 50); fase("fecha colheita"); j.telas.fechar(); await passa(10)
func roda() -> void:
	_pasta = arg("pasta", "/tmp/rastro_troca"); DirAccess.make_dir_recursive_absolute(_pasta); var R := arg("res", "640x360").split("x"); var C: Node = root.get_node("Cfg"); C.quality = int(arg("qual", "1")); C.dicas = false; C.apply(); _rico(); root.disable_3d = true
	if not await abre(arg("mapa", "serra"), float(arg("hora", "10")), arg("clima", "limpo")): return
	root.mode = Window.MODE_WINDOWED; root.size = Vector2i(int(R[0]), int(R[1])); root.msaa_3d = Viewport.MSAA_DISABLED; root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X; root.disable_3d = false; e = j.eu; e.reequipar(); e.colocar(j.lugares.sites[0].nasce); j.hud._fila.clear()
	var partes := {"armas": _armas, "luneta": _lunetas, "telas": _menus, "torre": _sobe, "casa": _casa, "veiculo": _dirige, "viagem": _viaja, "colheita": _colhe}
	for k: String in arg("partes", ",".join(partes.keys())).split(","): hora(k); var c: Callable = partes[k]; await c.call()
	print("quadros %d" % _n); ok(_n > 0, "filmou"); if DisplayServer.get_name() == "headless": var t := _picos(); ok(t == 0, "sem pisca de um quadro (%d)" % t)
