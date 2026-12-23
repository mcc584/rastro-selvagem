extends SceneTree
## Base dos testes: sobe o jogo de verdade e espera carregar.
var main: Node
var j: Node3D
var bons := 0
var ruins := 0
func ok(c: bool, s: String) -> void:
	if c: bons += 1
	else: ruins += 1; print("FALHOU: ", s)
func _initialize() -> void: _vai.call_deferred()
func _vai() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec(); main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await process_frame
	await roda(); print("%d certos, %d errados, %.1f s" % [bons, ruins, (Time.get_ticks_msec() - t0) / 1000.0]); 
	if DisplayServer.get_name() != "headless": OS.kill(OS.get_process_id())      # foto pronta: nada a guardar
	await main.esvazia_fila(20.0); quit(1 if ruins else 0)
func roda() -> void: pass
func quadros(n: int) -> void: for i in n: await process_frame
func fisica(n: int) -> void: for i in n: await physics_frame
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(k.length() + 3)
	return d
func abre(b: String, h := 8.0, c := "limpo") -> bool:
	var t0 := Time.get_ticks_msec(); main._comecar({"bioma": b, "hora": h, "clima": c, "semente": 77, "sala": false})
	while not (main.jogo and main.jogo.pronto) and Time.get_ticks_msec() - t0 < 90000: await process_frame
	j = main.jogo; await quadros(3); print("carregou ", b, " em ", (Time.get_ticks_msec() - t0) / 1000.0, " s"); return j != null and j.pronto
