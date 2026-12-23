class_name Partes
extends RefCounted
## O jogo pode vir inteiro no .exe ou com os dados em arquivos dados-N.pck. Aqui cada um é achado e aberto antes de qualquer outra coisa,
## mesmo que o jogador tenha extraído cada .zip em uma pasta separada, que é o que o Windows faz por conta própria.

const LISTA := "res://assets/partes.json"
static var faltam: Array[String] = []      # uma frase para cada parte que não abriu

static func abrir() -> void:
	if not OS.has_feature("template"): return
	var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(LISTA))
	if not l is Array: return
	var ps := pastas(OS.get_executable_path().get_base_dir())
	for q: Dictionary in l:
		if FileAccess.file_exists(q.prova): continue      # já veio dentro do .exe
		var r := procura(ps, q.arquivo, int(q.tam))
		if r.caminho != "" and ProjectSettings.load_resource_pack(r.caminho, false) and FileAccess.file_exists(q.prova): continue
		if r.achou: faltam.append("%s está incompleto ou é de outra versão. Baixe %s de novo." % [q.arquivo, q.zip])
		else: faltam.append("%s não foi encontrado. Ele vem dentro de %s." % [q.arquivo, q.zip])

## Pastas onde uma parte pode estar: a do .exe, as duas acima dela e as vizinhas que têm o nome do jogo.
static func pastas(base: String) -> PackedStringArray:
	var l := PackedStringArray([base]); var sobe := base
	for i in 2:
		var cima := sobe.get_base_dir()
		if cima == sobe or cima == "": break
		sobe = cima; l.append(sobe)
		for a in DirAccess.get_directories_at(sobe):
			if not "rastro" in a.to_lower(): continue
			var d := sobe.path_join(a); l.append(d)
			for b in DirAccess.get_directories_at(d): if "rastro" in b.to_lower(): l.append(d.path_join(b))
	return l

## Primeiro arquivo com o nome e o tamanho certos. Um de tamanho errado é download pela metade ou de outra versão.
static func procura(ps: PackedStringArray, nome: String, tam: int) -> Dictionary:
	var achou := false
	for p in ps:
		var c := p.path_join(nome)
		if not FileAccess.file_exists(c): continue
		achou = true; var f := FileAccess.open(c, FileAccess.READ)
		if f and f.get_length() == tam: return {"caminho": c, "achou": true}
	return {"caminho": "", "achou": achou}

## Tela mostrada no lugar do menu quando falta uma parte; só usa o que está dentro do .exe.
static func tela() -> Control:
	var c := UiKit.cheio(Control.new()); c.theme = UiKit.tema()
	var f := ColorRect.new(); f.color = UiKit.TINTA; c.add_child(UiKit.cheio(f))
	var m := CenterContainer.new(); c.add_child(UiKit.cheio(m)); var p := UiKit.painel(); m.add_child(p); var v := UiKit.caixa_v(14); p.add_child(v)
	v.add_child(UiKit.rotulo("Falta uma parte do jogo", 40, UiKit.LARANJA, UiKit.F_B))
	for s in faltam: v.add_child(UiKit.texto(s, 22, UiKit.PAPEL, 860.0))
	v.add_child(UiKit.texto("Baixe os três arquivos .zip, extraia os três e abra o jogo de novo. As partes podem ficar na mesma pasta do RastroSelvagem.exe ou nas pastas que o Windows criou ao extrair.", 20, UiKit.PAPEL, 860.0))
	v.add_child(UiKit.texto("Pasta do jogo: " + OS.get_executable_path().get_base_dir(), 17, UiKit.FRACO, 860.0))
	var b := UiKit.botao("Fechar", func() -> void: (Engine.get_main_loop() as SceneTree).quit(), true); v.add_child(b); b.grab_focus.call_deferred(); return c
