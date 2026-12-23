extends SceneTree
## Junta arquivos em um .pck. Uso: godot --headless --path . -s tools/partes.gd -- saida.pck lista.txt     (cada linha: destino<TAB>origem)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var p := PCKPacker.new(); var e := p.pck_start(a[0]); var n := 0
	for l in FileAccess.get_file_as_string(a[1]).split("\n", false):
		var c := l.split("\t"); var r := p.add_file("res://" + c[0], c[1]); n += 1
		if r != OK: e = r; print("não entrou: ", l)
	var f := p.flush(); print("%s: %d arquivos, erro %d" % [a[0].get_file(), n, maxi(e, f)]); quit(0 if e == OK and f == OK else 1)
