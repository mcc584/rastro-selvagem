extends "base.gd"
## troca de teclas: tela, tecla nova, conflito, botão do mouse, cancelar, voltar ao padrão, gravação
func tecla(c: int, on := true) -> void: var e := InputEventKey.new(); e.physical_keycode = c as Key; e.keycode = c as Key; e.pressed = on; Input.parse_input_event(e); await process_frame; await process_frame
func mouse(c: int, on := true) -> void: var e := InputEventMouseButton.new(); e.button_index = c as MouseButton; e.pressed = on; Input.parse_input_event(e); await process_frame; await process_frame
func roda() -> void:
	var cf: Node = root.get_node("Cfg"); var guarda: Dictionary = cf.teclas.duplicate(); cf.teclas_padrao(); var t: Node = main.telas; await quadros(4)
	t.abrir("opcoes"); await quadros(3); t.abrir("comandos"); await quadros(3); ok(t.aberta == "comandos", "abre a tela de comandos"); ok(cf.tecla("usar") == "E" and cf.tecla("atirar") == "Botão esquerdo", "nomes de fábrica")
	t._espera = "usar"; t.atualizar(); await tecla(KEY_H); await tecla(KEY_H, false); ok(cf.codigo("usar") == KEY_H and cf.tecla("usar") == "H" and t._espera == "" and t.aberta == "comandos", "E passa a ser H")
	Input.action_release("usar"); await tecla(KEY_H); ok(Input.is_action_pressed("usar"), "H aciona o comando"); await tecla(KEY_H, false); await tecla(KEY_E); ok(not Input.is_action_pressed("usar"), "E não aciona mais"); await tecla(KEY_E, false)
	t._espera = "binoculo"; await tecla(KEY_H); await tecla(KEY_H, false); ok(cf.codigo("binoculo") == KEY_H and cf.codigo("usar") == KEY_B, "conflito: os dois trocam de lugar")
	t._espera = "chamar"; await mouse(3); await mouse(3, false); ok(cf.codigo("chamar") == -3 and cf.tecla("chamar") == "Botão do meio", "botão do meio do mouse")
	t._espera = "mapa"; await tecla(KEY_ESCAPE); await tecla(KEY_ESCAPE, false); ok(cf.codigo("mapa") == KEY_M and t.aberta == "comandos", "Esc cancela sem sair da tela"); t._espera = "correr"; await tecla(KEY_CTRL); await tecla(KEY_CTRL, false); ok(cf.codigo("correr") == KEY_CTRL, "Ctrl para correr"); await tecla(KEY_CTRL); ok(Input.is_action_pressed("correr") and not Input.is_action_pressed("agachar"), "Ctrl deixa de agachar"); await tecla(KEY_CTRL, false)
	var pads := 0
	for e: InputEvent in InputMap.action_get_events("usar"): if e is InputEventJoypadButton: pads += 1
	ok(pads == 1, "controle de Xbox continua"); var f := ConfigFile.new(); ok(f.load(cf.arquivo) == OK and int((f.get_value("jogo", "teclas", {}) as Dictionary).get("binoculo", 0)) == KEY_H, "gravou no arquivo")
	ok(load("res://scripts/textos.gd").teclas("%usar%") == "B", "as dicas mostram a tecla nova"); cf.trocar("pausar", KEY_K); ok(cf.codigo("pausar") == KEY_ESCAPE, "o menu fica sempre no Esc")
	cf.teclas_padrao(); ok(cf.codigo("usar") == KEY_E and cf.codigo("binoculo") == KEY_B, "voltar às de fábrica"); await tecla(KEY_CTRL); ok(Input.is_action_pressed("agachar"), "Ctrl volta a agachar"); await tecla(KEY_CTRL, false); await tecla(KEY_ESCAPE); await tecla(KEY_ESCAPE, false); ok(t.aberta == "opcoes", "Esc volta para as opções")
	for k: String in guarda: cf.trocar(k, guarda[k])
