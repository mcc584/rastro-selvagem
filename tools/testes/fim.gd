extends SceneTree
# Fecha o jogo como o jogador fecha: pelo X da janela, no meio do preparo dos gráficos. O processo tem de acabar sozinho.
func _initialize() -> void: _vai.call_deferred()
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(k.length() + 3)
	return d
func _vai() -> void:
	await process_frame; root.size = Vector2i(320, 180); root.get_node("Cfg").quality = int(arg("qual", "0")); root.get_node("Cfg").apply()
	var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	var t0 := Time.get_ticks_msec(); var quando := float(arg("quando", "0")); var mapa := arg("abre", "")
	if mapa != "":
		main._comecar({"bioma": mapa, "hora": 9.0, "clima": "limpo", "semente": 77, "sala": false})
		if arg("meio", "0") == "0":
			root.disable_3d = true; while not (main.jogo and main.jogo.pronto): await process_frame
			var So: GDScript = load("res://tools/testes/solta.gd"); So.arvore(main.jogo); So.mat(main.jogo.land.ground_mat); So.mat(main.jogo.land.water_mat); root.disable_3d = false
			for i in int(arg("n", "2")): await process_frame
			print("mapa desenhado em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	while Time.get_ticks_msec() - t0 < quando * 1000.0: await process_frame
	print("quadros %d, sombreadores pedidos %d" % [Engine.get_process_frames(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)])
	print("fechando em %.1f s, jogo pronto: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, main.jogo != null and main.jogo.pronto]); t0 = Time.get_ticks_msec()
	tree_exiting_msg(t0); root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
func tree_exiting_msg(t0: int) -> void:
	root.tree_exiting.connect(func() -> void: print("saiu da cena %.1f s depois" % ((Time.get_ticks_msec() - t0) / 1000.0)))
