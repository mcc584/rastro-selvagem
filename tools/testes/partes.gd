extends "base.gd"
## o jogo acha os dados-N.pck em qualquer jeito comum de extrair os .zip, e recusa parte que falta ou veio pela metade
var R := OS.get_cache_dir().path_join("rastro_partes_%d" % OS.get_process_id())
func poe(c: String, n: int) -> void:
	DirAccess.make_dir_recursive_absolute(R.path_join(c).get_base_dir()); var f := FileAccess.open(R.path_join(c), FileAccess.WRITE); var b := PackedByteArray(); b.resize(n); f.store_buffer(b); f.close()
func limpa(p: String) -> void:
	for a in DirAccess.get_files_at(p): DirAccess.remove_absolute(p.path_join(a))
	for a in DirAccess.get_directories_at(p): limpa(p.path_join(a))
	DirAccess.remove_absolute(p)
func acha(exe: String, nome: String, tam: int) -> Dictionary: return Pa.procura(Pa.pastas(R.path_join(exe)), nome, tam)
var Pa: GDScript
func roda() -> void:
	Pa = load("res://scripts/partes.gd"); var z := "Downloads/RastroSelvagem-%d/RastroSelvagem/dados-%d.pck"
	# cada .zip na pasta que o Windows cria
	for k in [1, 2, 3]: poe(z % [k, k], 100 + k)
	poe("Downloads/Outra coisa/dados-2.pck", 102); poe("Downloads/foto.jpg", 5)
	for k in [1, 2, 3]: var r := acha("Downloads/RastroSelvagem-1/RastroSelvagem", "dados-%d.pck" % k, 100 + k); ok(r.caminho == R.path_join(z % [k, k]), "pastas separadas: parte %d em %s" % [k, r.caminho])
	# tudo junto na mesma pasta, com acento e espaço no caminho
	for k in [1, 2, 3]: poe("Área de Trabalho/Meus Jogos/RastroSelvagem/dados-%d.pck" % k, 100 + k)
	for k in [1, 2, 3]: var r := acha("Área de Trabalho/Meus Jogos/RastroSelvagem", "dados-%d.pck" % k, 100 + k); ok(r.caminho.ends_with("Meus Jogos/RastroSelvagem/dados-%d.pck" % k), "mesma pasta: parte %d em %s" % [k, r.caminho])
	# o .zip baixado duas vezes, com a primeira cópia pela metade
	poe("Baixados/RastroSelvagem-1/RastroSelvagem/dados-1.pck", 101); poe("Baixados/RastroSelvagem-2/RastroSelvagem/dados-2.pck", 40); poe("Baixados/RastroSelvagem-2 (1)/RastroSelvagem/dados-2.pck", 102)
	var d := acha("Baixados/RastroSelvagem-1/RastroSelvagem", "dados-2.pck", 102); ok("RastroSelvagem-2 (1)" in d.caminho, "usa a cópia inteira: " + str(d))
	# falta uma parte; outra está pela metade
	poe("Só um/RastroSelvagem-1/RastroSelvagem/dados-1.pck", 101); poe("Só um/RastroSelvagem-3/RastroSelvagem/dados-3.pck", 7)
	var f := acha("Só um/RastroSelvagem-1/RastroSelvagem", "dados-2.pck", 102); ok(f.caminho == "" and not f.achou, "parte que falta: " + str(f))
	var g := acha("Só um/RastroSelvagem-1/RastroSelvagem", "dados-3.pck", 103); ok(g.caminho == "" and g.achou, "parte pela metade: " + str(g))
	ok(Pa.pastas("C:/").size() == 1 and Pa.pastas("/").size() == 1, "raiz do disco não entra em laço"); ok(Pa.faltam.is_empty(), "no projeto não falta nada")
	var t: Control = Pa.tela(); root.add_child(t); await quadros(3); ok(t.find_children("*", "Button", true, false).size() == 1, "a tela de aviso abre"); t.queue_free(); limpa(R); ok(not DirAccess.dir_exists_absolute(R), "pasta do teste apagada")
