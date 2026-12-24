extends "base.gd"
## progresso guardado: perfil bom volta igual, arquivo danificado, gravação que falha, disco cheio e valor impossível em cada chave
const ESPERA := 170                # quadros: um pouco mais que os 2,5 s entre uma gravação e outra
const RUINS := [null, "xyz", "", [], [null, "xyz", -1, 1e308, [], {}], {}, {"xyz": null, "sp": 3}, -1, 1e308, -1e308, 0.37, true, false]
const FALTA := "(sem a chave)"
var pf: Node
var arq := ""                      # user://ci_perfil_<mapa>.json; os outros arquivos deste teste começam com o mesmo nome
var ouve := Ouve.new()
var Ar: GDScript
var Sp: GDScript
var Co: GDScript
var Ce: GDScript
var meta := {}                     # mapa -> mapa.json, com os postos e as torres de verdade

## Conta os erros de script; o Godot só escreve na saída e segue em frente.
class Ouve extends Logger:
	var n := 0
	var ult := ""
	func _log_error(_f: String, onde: String, linha: int, cod: String, porque: String, _ed: bool, tipo: int, _p: Array[ScriptBacktrace]) -> void:
		if tipo == ERROR_TYPE_SCRIPT: n += 1; ult = "%s:%d %s" % [onde.get_file(), linha, porque if porque != "" else cod]

func roda() -> void:
	pf = root.get_node("Perfil"); arq = pf.arquivo; Ar = load("res://scripts/armas.gd"); Sp = load("res://scripts/species.gd"); Co = load("res://scripts/contratos.gd"); Ce = load("res://scripts/ceu.gd")
	if not arq.get_file().begins_with("ci_perfil"): ok(false, "este teste só mexe em perfil ci_perfil..., e o jogo abriu " + arq); return
	for b: String in Co.HIST: meta[b] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s/mapa.json" % b))
	OS.add_logger(ouve); limpa()
	if "--disco" in OS.get_cmdline_user_args(): await disco(); return
	bom(); danificado(); await aviso(); await abertura(); await falha(); await troca(); disco_a_parte(); impossivel(); await telas_do_menu(); await no_mapa(); limpa()

# ------------------------------------------------------------------ arquivos
func poe(f: String, b: PackedByteArray) -> void: var a := FileAccess.open(f, FileAccess.WRITE); a.store_buffer(b); a.close()
func txt(d: Dictionary) -> PackedByteArray: return JSON.stringify(d).to_utf8_buffer()
func com(dinheiro: int) -> PackedByteArray: var d: Dictionary = pf.novo(); d.dinheiro = dinheiro; d.nivel = 9; return txt(d)
func le(f: String) -> Dictionary:
	var c := JSON.new(); return c.data if FileAccess.file_exists(f) and c.parse(FileAccess.get_file_as_string(f)) == OK and c.data is Dictionary else {}
func din(f: String) -> int: return int(le(f).get("dinheiro", -1))
func tira(f: String) -> void:
	for q in DirAccess.get_files_at(f) if DirAccess.dir_exists_absolute(f) else []: DirAccess.remove_absolute(f.path_join(q))
	if FileAccess.file_exists(f) or DirAccess.dir_exists_absolute(f): DirAccess.remove_absolute(f)
## Pasta com um arquivo dentro: nem abre para gravar, nem sai do caminho quando outro arquivo quer o nome dela.
func trava(f: String) -> void: tira(f); DirAccess.make_dir_absolute(f); poe(f + "/x", [1])
func limpa() -> void:
	var b := arq.get_file().get_basename(); for f in Array(DirAccess.get_files_at("user://")) + Array(DirAccess.get_directories_at("user://")): if f.begins_with(b): tira("user://" + f)
func ab() -> String: return arq.get_basename() + "_abertura.json"
## O que há na pasta com o nome deste perfil, fora os quatro arquivos de sempre.
func guardados() -> Dictionary:
	var o := {}; var n := arq.get_file(); for f in DirAccess.get_files_at("user://"): if f.begins_with(n.get_basename()) and not f in [n, n + ".bak", n + ".tmp", ab().get_file()]: o[f] = FileAccess.get_file_as_bytes("user://" + f)
	return o

# ------------------------------------------------------------------ perfil bom
## Caminhos em que dois perfis diferem. Número inteiro ou com vírgula dá no mesmo: o JSON não separa os dois.
func difere(a: Variant, b: Variant, c := "") -> Array:
	if (a is int or a is float) and (b is int or b is float): return [] if absf(float(a) - float(b)) <= 1e-9 * maxf(1.0, absf(float(a))) else [c]
	if typeof(a) != typeof(b): return [c]
	var o := []
	if a is Array:
		if a.size() != b.size(): return ["%s (%d itens, agora %d)" % [c, a.size(), b.size()]]
		for i in a.size(): o += difere(a[i], b[i], "%s[%d]" % [c, i])
	elif a is Dictionary:
		for k: Variant in a: o += difere(a[k], b[k], "%s.%s" % [c, k]) if b.has(k) else ["%s.%s sumiu" % [c, k]]
		for k: Variant in b: if not a.has(k): o.append("%s.%s apareceu" % [c, k])
	elif a != b: o.append(c)
	return o

## Perfil de quem já jogou tudo, montado pelas funções do próprio jogo.
func cheio() -> Dictionary:
	pf.d = pf.novo(); var d: Dictionary = pf.d; d.dinheiro = 9000000; d.nivel = 40; d.pontos = 40; d.xp = 1234; var r := RandomNumberGenerator.new(); r.seed = 5
	for q: Array in [["arma", Ar.ARMAS], ["luneta", Ar.LUNETAS], ["mun", Ar.MUN], ["item", Ar.ITENS], ["veic", Ar.VEICULOS]]: for id: String in q[1]: pf.comprar(q[0], id)
	for k: String in pf.HAB: for i in int(pf.HAB[k].max): pf.subir_hab(k)
	var lu: Array = Ar.LUNETAS.keys(); for i in lu.size(): pf.montar(["cascavel", "serrana", "trovao", "manada"][i], lu[i])
	var i := 0; for a: String in Ar.ARMAS: d.carreg[a] = int(Ar.ARMAS[a].pente) - i % 2; d.usa_mun[a] = Ar.ARMAS[a].mun[-1]; d.zero[a] = Ar.ZEROS[i % Ar.ZEROS.size()]; i += 1
	d.equip = ["trovao", "taquari", "", "carcara"]; d.roupa = {"chapeu": 2, "lenco": false, "mochila": false, "cor": 7}
	for k in 130:
		var f: Dictionary = Sp.cria(Sp.D.keys()[k % Sp.D.size()], r, r.randf() < 0.7); f.raro = Sp.RAROS.keys()[k % 5]; f.lenda = k % 17 == 0; var m: String = Ar.MUN.keys()[k % Ar.MUN.size()]
		var c: Dictionary = pf.contas(f, [{"o": {"coracao": 1}, "mun": m, "dist": r.randf_range(8, 420), "quem": 1}], 5.0, 1, 0); pf.registrar(f, c, Co.HIST.keys()[k % 3], m, r.randf_range(0, 24)); if k % 10 == 3: pf.expor(d.colheitas[0].duplicate())
	for t: String in ["ferrolho", "bomba", "revolver", "arco"]: pf.ganhar_pericia(t, 1234)
	for k: String in d.stats: d.stats[k] = r.randf_range(1, 90000) if d.stats[k] is float else r.randi_range(1, 90000)
	for b: String in Co.HIST:
		var m: Dictionary = pf.mapa(b); m.postos = meta[b].sites.map(func(s: Dictionary) -> String: return s.n); m.torres = range(meta[b].towers.size()); m.hora = r.randf_range(0, 24); m.clima = Ce.TIPOS.keys()[r.randi() % Ce.TIPOS.size()]; m.fase = r.randi_range(0, Co.HIST[b].size()); m.ultimo = m.postos[-1]; m.veic = "jipe"; m.pino = [r.randf_range(-2048, 2048), r.randf_range(-2048, 2048)]; d.hist[b] = r.randi_range(0, 2)
		for k in meta[b].herds.size(): for at: String in ["come", "bebe", "descansa"]: pf.descobrir_zona(b, meta[b].herds[k].sp, "%d:%s" % [k, at])
		for t: String in ["barraca", "torre", "barraca"]: m.obras.append({"t": t, "x": r.randf_range(-1500, 1500), "z": r.randf_range(-1500, 1500), "a": r.randf_range(-40, 40)})
		for k in 3: d.contratos.append(Co.sortear(b, r))
	d.conquistas = load("res://scripts/conquistas.gd").L.keys(); d["dicas"] = ["mira", "vento", "mapa"]; d["fotos_sp"] = Sp.D.keys(); return d.duplicate(true)

func bom() -> void:
	var c := cheio(); poe(arq, txt(c)); pf.carregar(); var dif := difere(c, pf.d); ok(dif.is_empty(), "perfil completo volta igual (%d diferenças: %s)" % [dif.size(), dif.slice(0, 6)]); print("perfil completo: %d chaves, %d bytes, %d armas, %d munições, %d veículos, %d espécies no diário, %d caçadas, %d troféus, %d contratos, %d mapas" % [c.size(), txt(c).size(), c.armas.size(), c.mun.size(), c.veic.size(), c.diario.size(), c.colheitas.size(), c.trofeus.size(), c.contratos.size(), c.mapas.size()])
	pf.sujar(); pf.salvar(); pf.carregar(); dif = difere(c, pf.d); ok(dif.is_empty(), "e continua igual depois de gravado de novo (%s)" % str(dif.slice(0, 6))); ok(defeitos(pf.d).is_empty(), "o perfil completo não tem nada fora do lugar (%s)" % str(defeitos(pf.d)))
	var t0 := Time.get_ticks_usec(); for i in 20: pf.sujar(); pf.salvar()
	print("gravar o perfil completo leva %.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
	for k: String in Ce.TIPOS: for b: String in Co.HIST: c.mapas[b].clima = k; poe(arq, txt(c)); pf.carregar(); ok(pf.mapa(b).clima == k, "o clima %s volta igual" % k)
	c = pf.novo(); poe(arq, txt(c)); pf.carregar(); dif = difere(c, pf.d); ok(dif.is_empty(), "perfil novo volta igual (%s)" % str(dif))

# ------------------------------------------------------------------ arquivo danificado
func danos() -> Array:
	var t := com(777); var z := PackedByteArray(); z.resize(t.size()); var r := RandomNumberGenerator.new(); r.seed = 9; var lixo := PackedByteArray(); for i in 900: lixo.append(r.randi() & 255)
	return [["cortado no meio", t.slice(0, t.size() / 2)], ["sem a última letra", t.slice(0, -1)], ["vazio", PackedByteArray()], ["só com zeros", z], ["com lixo", lixo], ["com uma lista", "[1, 2, 3]".to_utf8_buffer()], ["com um texto", "\"oi\"".to_utf8_buffer()], ["com um número", "12".to_utf8_buffer()], ["com nulo", "null".to_utf8_buffer()], ["com um objeto vazio", "{}".to_utf8_buffer()]]

func danificado() -> void:
	for q: Array in danos():
		limpa(); poe(arq, q[1]); poe(arq + ".bak", com(4321)); pf.carregar(); ok(int(pf.d.dinheiro) == 4321 and int(pf.d.nivel) == 9, "principal %s: carrega a cópia .bak" % q[0]); ok(not pf.get("guardado"), "principal %s: a cópia salvou o dia, não há o que avisar" % q[0])
		pf.ganhar(1); pf.salvar(); ok(din(arq) == 4322, "principal %s: a gravação seguinte conserta o principal" % q[0]); ok(din(arq + ".bak") >= 4321, "principal %s: a gravação seguinte não estraga a cópia .bak, a única boa" % q[0])
		# os dois ruins: começa de novo, mas o que havia continua na pasta com outro nome
		var b := com(888).slice(0, 200); limpa(); poe(arq, q[1]); poe(arq + ".bak", b); pf.carregar(); ok(int(pf.d.dinheiro) == 500 and int(pf.d.nivel) == 1, "os dois ruins, principal %s: abre com progresso novo" % q[0])
		for i in 3: pf.ganhar(1); pf.salvar()
		var g := guardados(); ok(q[1] in g.values() and b in g.values(), "os dois ruins, principal %s: três gravações depois, os arquivos danificados continuam na pasta" % q[0])
		for n: String in g: ok(n.is_valid_filename() and n.ends_with(".json") and n in str(pf.get("guardado")), "o nome %s serve no Windows e é dito a quem joga" % n)
		pf.carregar(); ok(int(pf.d.dinheiro) == 503 and not pf.get("guardado"), "na vez seguinte abre o progresso novo, sem repetir o aviso (dinheiro %s)" % str(pf.d.dinheiro))
	# duas vezes no mesmo segundo: um arquivo guardado não pode cair em cima do outro
	limpa(); for i in 3: poe(arq, [i]); poe(arq + ".bak", [i, i]); pf.carregar()
	ok(guardados().size() == 6, "três danos seguidos guardam seis arquivos (%d)" % guardados().size())
	# só a cópia existe e está ruim; nada existe
	limpa(); poe(arq + ".bak", [7]); pf.carregar(); ok(str(pf.get("guardado")).contains(".json") and PackedByteArray([7]) in guardados().values(), "só a cópia existe e está ruim: também guarda e avisa")
	limpa(); pf.carregar(); ok(int(pf.d.dinheiro) == 500 and not pf.get("guardado") and guardados().is_empty(), "sem arquivo nenhum é a primeira vez: nada a avisar")

func escrito(n: Node) -> String: return "\n".join(n.find_children("*", "Label", true, false).map(func(c: Label) -> String: return c.text))
func outro_menu() -> void:
	main.queue_free(); await quadros(3); main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await quadros(3)

## O jogo aberto de novo com os dois arquivos ruins, até o aviso e o botão que leva ao menu.
func aviso() -> void:
	limpa(); poe(arq, com(1).slice(0, 90)); poe(arq + ".bak", []); pf.carregar(); await outro_menu(); var s := escrito(main.telas); ok(main.telas.aberta == "mensagem", "o jogo abre em um aviso (abriu em %s)" % main.telas.aberta)
	ok(guardados().size() == 2, "guardou os dois arquivos"); for n: String in guardados(): ok(n in s, "o aviso diz o nome " + n)
	ok("progresso novo" in s, "o aviso diz que começou um progresso novo"); print("aviso na tela:\n", s)
	var bt: Array = main.telas.corpo.find_children("*", "Button", true, false); ok(bt.size() == 1, "o aviso tem um botão (%d)" % bt.size()); if bt.size() == 1: (bt[0] as Button).pressed.emit()
	await quadros(2); ok(main.telas.aberta == "inicio" and main.telas.corpo.find_children("*", "Button", true, false).size() > 5, "o botão leva ao menu inicial")
	limpa(); poe(arq, com(4321)); pf.carregar(); await outro_menu(); ok(main.telas.aberta == "inicio", "com perfil bom o jogo abre direto no menu (%s)" % main.telas.aberta)

## A queda de luz estraga o principal e o .bak de uma vez: volta o que havia quando o jogo abriu.
func abertura() -> void:
	limpa(); poe(arq, com(4321)); pf.carregar(); ok(din(ab()) == 4321, "ao abrir, o jogo faz a cópia da abertura (%d)" % din(ab()))
	for i in 3: pf.ganhar(1000); pf.salvar()
	ok(din(ab()) == 4321 and din(arq) == 7321, "gravar no meio do jogo não mexe na cópia da abertura (%d)" % din(ab()))
	limpa(); poe(arq, com(5).slice(0, 90)); poe(arq + ".bak", com(4321)); pf.carregar(); ok(din(ab()) == 4321, "aberto pelo .bak, a cópia da abertura é a do .bak (%d)" % din(ab()))
	for q: Array in danos():
		limpa(); poe(ab(), com(4321)); poe(arq, q[1]); poe(arq + ".bak", q[1]); pf.carregar()
		ok(int(pf.d.dinheiro) == 4321 and int(pf.d.nivel) == 9 and pf.voltou and pf.guardado != "", "principal e .bak %s: volta o progresso da abertura (%s)" % [q[0], str(pf.d.dinheiro)])
		ok(guardados().size() == 2 and din(ab()) == 4321, "principal e .bak %s: os dois ficam guardados e a cópia da abertura continua lá (%d)" % [q[0], guardados().size()])
		pf.ganhar(1); pf.salvar(); pf.carregar(); ok(int(pf.d.dinheiro) == 4322 and not pf.voltou and pf.guardado == "" and din(ab()) == 4322, "principal e .bak %s: na vez seguinte abre normalmente (%s)" % [q[0], str(pf.d.dinheiro)])
		limpa(); poe(ab(), q[1]); poe(arq, com(4321)); pf.carregar(); ok(int(pf.d.dinheiro) == 4321 and din(ab()) == 4321, "cópia da abertura %s: não atrapalha e é refeita" % q[0])
		limpa(); poe(ab(), q[1]); poe(arq, [7]); pf.carregar(); ok(int(pf.d.dinheiro) == 500 and not pf.voltou and pf.guardado != "", "tudo ruim, abertura %s: começa de novo" % q[0])
	limpa(); poe(ab(), com(4321)); pf.carregar(); ok(int(pf.d.dinheiro) == 500 and not pf.voltou and pf.guardado == "", "quem apagou o progresso começa do zero (%s)" % str(pf.d.dinheiro))
	limpa(); poe(arq, com(4321)); trava(ab()); pf.carregar(); ok(int(pf.d.dinheiro) == 4321, "cópia da abertura que não pode ser gravada: o jogo abre igual"); pf.ganhar(1); pf.salvar(); ok(din(arq) == 4322, "e grava igual")
	limpa(); poe(ab(), com(4321)); poe(arq, com(1).slice(0, 90)); pf.carregar(); await outro_menu(); var s := escrito(main.telas); print("aviso na tela:\n", s)
	ok(main.telas.aberta == "mensagem" and "Voltamos um pouco" in s and "quando você o abriu da última vez" in s, "o menu diz que o progresso voltou um pouco (%s)" % main.telas.aberta); for n: String in guardados(): ok(n in s, "e diz onde ficou o arquivo antigo, " + n)
	limpa(); poe(arq, com(4321)); pf.carregar(); await outro_menu(); ok(main.telas.aberta == "inicio", "com perfil bom o jogo abre direto no menu")

# ------------------------------------------------------------------ gravação que falha
func falha() -> void:
	limpa(); poe(arq, com(4321)); pf.carregar(); trava(arq + ".tmp"); ok(FileAccess.open(arq + ".tmp", FileAccess.WRITE) == null, "o arquivo de gravação não abre mesmo")
	for i in 3: pf.ganhar(1000); await quadros(ESPERA); ok(din(arq) == 4321, "arquivo que não abre, falha %d: o progresso anterior continua no disco (%d)" % [i + 1, din(arq)])
	tira(arq + ".tmp"); await quadros(ESPERA); ok(din(arq) == 7321, "arquivo que não abre: a mudança é gravada sozinha quando o disco volta (%d de 7321)" % din(arq))
	trava(arq + ".tmp"); pf.ganhar(1000); await quadros(ESPERA); tira(arq + ".tmp"); pf._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST); ok(din(arq) == 8321, "arquivo que não abre: o Perfil tenta de novo quando a janela fecha (%d de 8321)" % din(arq))

## A troca do arquivo antigo pelo novo para no meio. No Windows o Godot apaga o destino antes de mover, então o principal pode sumir.
func troca() -> void:
	limpa(); poe(arq + ".bak", com(4321)); poe(arq + ".tmp", com(5321)); pf.carregar(); ok(int(pf.d.dinheiro) == 5321, "parou entre as duas trocas: abre o mais novo, que ficou no .tmp (%s)" % str(pf.d.dinheiro))
	for i in 2: pf.ganhar(1000); pf.salvar(); ok(din(arq) == int(pf.d.dinheiro) and din(arq + ".bak") >= 4321 and not FileAccess.file_exists(arq + ".tmp"), "e depois grava normalmente (%d, cópia %d)" % [din(arq), din(arq + ".bak")])
	limpa(); poe(arq, com(4321).slice(0, 50)); poe(arq + ".tmp", com(5321)); pf.carregar(); ok(int(pf.d.dinheiro) == 5321 and guardados().is_empty(), "principal ruim e .tmp inteiro: abre o .tmp (%s)" % str(pf.d.dinheiro))
	limpa(); poe(arq, com(4321)); poe(arq + ".tmp", com(5321).slice(0, 300)); pf.carregar(); ok(int(pf.d.dinheiro) == 4321, "parou no meio da gravação: abre o principal"); pf.ganhar(1); pf.salvar(); ok(din(arq) == 4322 and din(arq + ".bak") == 4321, "e depois grava normalmente")
	# o principal não sai do lugar
	limpa(); poe(arq + ".bak", com(4321)); trava(arq); pf.carregar(); for i in 2: pf.ganhar(1000); pf.salvar()
	ok(maxi(din(arq + ".bak"), din(arq + ".tmp")) >= 4321, "principal preso: sobra uma cópia legível"); tira(arq); await quadros(ESPERA); ok(din(arq) == 6321, "principal preso: o progresso é gravado quando ele solta (%d de 6321)" % din(arq))
	limpa(); poe(arq + ".bak", com(4321)); trava(arq); pf.carregar(); pf.ganhar(1000); pf.salvar(); tira(arq); pf.carregar(); ok(int(pf.d.dinheiro) == 5321, "principal preso até o fim: na vez seguinte o progresso mais novo está lá (%s de 5321)" % str(pf.d.dinheiro))
	# a cópia não sai do lugar
	limpa(); poe(arq, com(4321)); trava(arq + ".bak"); pf.carregar(); pf.ganhar(1000); pf.salvar(); pf.carregar(); ok(int(pf.d.dinheiro) == 5321, "cópia presa: na vez seguinte o progresso novo está lá (%s de 5321)" % str(pf.d.dinheiro)); tira(arq + ".bak"); pf.ganhar(1000); pf.salvar(); ok(din(arq) == 6321, "cópia presa: depois que ela solta, grava normalmente (%d de 6321)" % din(arq))

# ------------------------------------------------------------------ disco cheio de verdade
## Outro jogo, com a pasta do usuário em um disco de 512 KB só dele. Um arquivo dessa pasta fica preso: dá para ler, mas não para mudar o nome.
func disco_a_parte() -> void:
	var p := OS.get_user_data_dir() + "/" + arq.get_file().get_basename() + "_disco"; DirAccess.make_dir_absolute(p)
	poe(arq + ".sh", ("mount -t tmpfs -o size=512k tmpfs \"$1\" && mkdir -p \"$1/godot/app_userdata/$4\" && cd \"$1/godot/app_userdata/$4\" && printf '{\"dinheiro\": 99, \"ni' > ruim && : > ci_perfil_preso.json && mount --bind ruim ci_perfil_preso.json || exit 1\n"
		+ "XDG_DATA_HOME=\"$1\" exec \"$2\" --headless --fixed-fps 60 --path \"$3\" -s tools/testes/perfil.gd -- --janela --teste --perfil=ci_perfil_disco --disco\n").to_utf8_buffer())
	var s := ""; var conta: RegExMatch = null
	for c: Array in [["unshare", "-rm"], ["sudo", "-n", "unshare", "-m"]]:      # o Ubuntu 24 e o GitHub só deixam o segundo jeito, que precisa de sudo sem senha
		var o := []; OS.execute(c[0], c.slice(1) + ["bash", ProjectSettings.globalize_path(arq + ".sh"), p, OS.get_executable_path(), ProjectSettings.globalize_path("res://"), OS.get_user_data_dir().get_file()], o, true); s += "" if o.is_empty() else str(o[0]); conta = RegEx.create_from_string("(\\d+) certos, (\\d+) errados").search(s)
		if conta: break
	tira(p); tira(arq + ".sh")
	if not conta and ("not permitted" in s or "password is required" in s): print("disco cheio: NÃO CONFERIDO, este sistema não deixa simular: ", s.strip_edges().right(300)); return
	ok(conta != null and int(conta.get_string(1)) > 0, "o disco cheio foi simulado (%s)" % ("sim" if conta else s.right(400)))
	for l in s.split("\n"): if l.begins_with("FALHOU: "): ok(false, "disco cheio: " + l.trim_prefix("FALHOU: "))
	ok(not "SCRIPT ERROR" in s, "disco cheio: nenhum erro de script"); if conta: bons += int(conta.get_string(1)); print("disco cheio: ", conta.get_string())

func enche(n: int) -> bool:
	var z := PackedByteArray(); z.resize(1 << 20); poe("user://enche%d" % n, z); poe("user://prova", z.slice(0, 5000)); var foi := FileAccess.get_file_as_bytes("user://prova").size(); tira("user://prova"); return foi < 5000

func disco() -> void:
	ok(OS.get_user_data_dir().contains("_disco/"), "a pasta do usuário é a do disco pequeno"); pf.d = cheio(); pf.d.dinheiro = 4321; for i in 2: pf.sujar(); pf.salvar()
	ok(din(arq) == 4321 and din(arq + ".bak") == 4321, "antes de encher, grava normalmente"); pf.carregar(); ok(din(ab()) == 4321, "antes de encher, faz a cópia da abertura"); var av := [0]; pf.nao_gravou.connect(func() -> void: av[0] += 1)
	for i in 3:
		ok(enche(i), "falha %d: o disco está cheio mesmo, 5000 bytes não cabem" % (i + 1)); pf.ganhar(1000); await quadros(ESPERA); ok(not int(pf.d.dinheiro) in [din(arq), din(arq + ".bak")], "falha %d: a gravação não coube mesmo" % (i + 1))
		ok(maxi(din(arq), din(arq + ".bak")) >= 4321, "falha %d: sobra uma cópia legível com o progresso anterior (principal %d, cópia %d)" % [i + 1, din(arq), din(arq + ".bak")])
	ok(av[0] == 1, "disco cheio: avisa uma vez só (%d)" % av[0]); main.sair_de_vez(); await quadros(3); ok(not main._saindo and main.telas.aberta == "mensagem" and "não foi guardado" in escrito(main.telas), "disco cheio: ao sair, avisa em vez de dizer que guardou (%s)" % main.telas.aberta); await outro_menu()
	var vivo: Dictionary = pf.d; pf.carregar(); ok(din(ab()) == 4321 and not FileAccess.file_exists(ab() + ".tmp"), "disco cheio: abrir o jogo não estraga a cópia da abertura (%d)" % din(ab())); pf.d = vivo; pf.sujar()
	for i in 3: tira("user://enche%d" % i)
	await quadros(ESPERA); ok(din(arq) == 7321, "disco esvaziado: a mudança é gravada sozinha (%d de 7321)" % din(arq)); var antes: Dictionary = pf.d.duplicate(true); pf.carregar(); ok(difere(antes, pf.d).is_empty(), "disco esvaziado: abrindo de novo está tudo lá")
	# arquivo danificado que não dá nem para mudar de nome
	arq = "user://ci_perfil_preso.json"; pf.arquivo = arq; var b := FileAccess.get_file_as_bytes(arq); pf.carregar(); ok(int(pf.d.dinheiro) == 500 and b.size() == 20, "arquivo preso e danificado: o jogo abre"); for i in 3: pf.ganhar(1); pf.salvar()
	ok(FileAccess.get_file_as_bytes(arq) == b, "arquivo preso: continua como estava"); ok(pf.get("preso") == true, "arquivo preso: quem joga é avisado"); await outro_menu(); var s := escrito(main.telas); ok(main.telas.aberta == "mensagem" and "ci_perfil_preso.json" in s and "abra de novo" in s, "arquivo preso: o aviso diz qual é e o que fazer (%s)" % main.telas.aberta)

# ------------------------------------------------------------------ valores impossíveis
func curta(s: String) -> String: return RegEx.create_from_string("\\d{40,}(\\.\\d+)?").sub(s, "1e308", true).left(260)
func num(v: Variant, de: float, ate: float) -> bool: return (v is int or v is float) and is_finite(v) and v >= de and v <= ate
func inteiro(v: Variant, de: float, ate: float) -> bool: return num(v, de, ate) and float(v) == floorf(float(v))
func nomes(v: Variant, conhece: Variant) -> bool: return v is Array and (v as Array).all(func(x: Variant) -> bool: return x is String and x in conhece and (v as Array).count(x) == 1)

## O que o jogo precisa encontrar no perfil para nenhuma tela nem mapa parar. Escrito a partir de quem lê, não de quem conserta.
func defeitos(d: Dictionary) -> Array:
	var e := []; var MIL := 1e12; var ve := func(c: bool, s: String) -> void: if not c: e.append(s)
	for k: String in ["dinheiro", "xp", "pontos"]: ve.call(inteiro(d.get(k), 0, MIL), k)
	ve.call(inteiro(d.get("nivel"), 1, 40), "nivel"); ve.call(nomes(d.get("armas"), Ar.ARMAS) and "cascavel" in d.armas, "armas"); ve.call(nomes(d.get("lunetas"), Ar.LUNETAS), "lunetas"); ve.call(nomes(d.get("veic"), Ar.VEICULOS), "veic")
	ve.call(d.equip is Array and d.equip.size() == 4 and d.equip.all(func(x: Variant) -> bool: return x is String and (x == "" or x in d.armas)) and d.equip.slice(0, 3).any(func(x: Variant) -> bool: return x is String and x != ""), "equip")
	var tab := func(k: String, conhece: Variant, serve: Callable) -> void:
		if not d.get(k) is Dictionary: e.append(k); return
		for q: Variant in d[k]: if not (q in conhece and serve.call(q, d[k][q])): e.append("%s.%s = %s" % [k, q, d[k][q]])
	var conta := func(_k: String, v: Variant) -> bool: return inteiro(v, 0, MIL)
	tab.call("mun", Ar.MUN, conta); tab.call("itens", Ar.ITENS, conta); tab.call("peri", pf.PERICIAS, conta); tab.call("hist", Co.HIST, conta); tab.call("hab", pf.HAB, func(k: String, v: Variant) -> bool: return inteiro(v, 0, pf.HAB[k].max)); tab.call("carreg", Ar.ARMAS, func(k: String, v: Variant) -> bool: return inteiro(v, 0, Ar.ARMAS[k].pente))
	tab.call("zero", Ar.ARMAS, func(_k: String, v: Variant) -> bool: return num(v, 1, 1000) and int(v) in Ar.ZEROS); tab.call("usa_mun", Ar.ARMAS, func(k: String, v: Variant) -> bool: return v is String and v in Ar.ARMAS[k].mun); tab.call("mont", Ar.ARMAS, func(k: String, v: Variant) -> bool: return v is String and (v == "" or v in d.lunetas and Ar.aceita_luneta(k)))
	ve.call(d.roupa is Dictionary and inteiro(d.roupa.get("chapeu"), 0, 2) and inteiro(d.roupa.get("cor"), 0, 7) and d.roupa.get("lenco") is bool and d.roupa.get("mochila") is bool, "roupa")
	for k: String in ["tiros", "acertos", "abates", "maior", "andou", "tempo", "ganhou", "feras", "desmaios", "rastros", "fotos"]: ve.call(d.stats.has(k), "stats sem " + k)
	for k: Variant in d.stats: ve.call(num(d.stats[k], 0, MIL), "stats.%s = %s" % [k, d.stats[k]])
	for k: String in ["conquistas", "dicas"]: if d.has(k): ve.call(d[k] is Array and d[k].all(func(x: Variant) -> bool: return x is String), k)
	if d.has("fotos_sp"): ve.call(nomes(d.fotos_sp, Sp.D), "fotos_sp")
	if not d.get("diario") is Dictionary: e.append("diario")
	else:
		for sp: Variant in d.diario:
			var q: Variant = d.diario[sp]; if not (sp in Sp.D and q is Dictionary): e.append("diario.%s" % sp); continue
			for k: String in ["abates", "melhor", "peso", "dist", "raros"]: ve.call(num(q.get(k), 0, MIL), "diario.%s.%s" % [sp, k])
			ve.call(num(q.get("visto", 0), 0, MIL) and q.get("med") is Array and q.med.size() == 6 and q.med.all(func(x: Variant) -> bool: return inteiro(x, 0, MIL)), "diario.%s.med ou visto" % sp)
	for k: Array in [["colheitas", 120], ["trofeus", 13]]:
		if not d.get(k[0]) is Array or d[k[0]].size() > k[1]: e.append(k[0]); continue
		for r: Variant in d[k[0]]:
			if not (r is Dictionary and r.get("sp") in Sp.D): e.append(k[0] + ": registro sem espécie"); continue
			ve.call(r.get("macho") is bool and r.get("lenda") is bool and r.get("raro") in Sp.RAROS and r.get("bioma") in Co.HIST and r.get("arma") is String and inteiro(r.get("med"), 0, 5) and num(r.get("q"), 0, 1) and num(r.get("peso"), 0, 1e5) and num(r.get("score"), 0, 1e5) and num(r.get("dist"), 0, 1e5) and num(r.get("hora"), 0, 24) and num(r.get("valor"), 0, MIL) and num(r.get("seed"), 0, 1e10), "%s: %s" % [k[0], r])
	if not d.get("contratos") is Array: e.append("contratos")
	else:
		for q: Variant in d.contratos:
			if not q is Dictionary: e.append("contratos: " + str(q)); continue
			ve.call(q.get("tipo") in ["caca", "rastro", "foto"] and nomes(q.get("sp"), Sp.D) and q.get("b") in Co.HIST and q.get("t") is String and num(q.get("n"), 1, 1000) and num(q.get("tem"), 0, 1000) and num(q.get("pr"), 0, 1e7) and num(q.get("xp"), 0, 1e7) and num(q.get("dist", 0), 0, 1e5) and num(q.get("peso", 0), 0, 1e5) and num(q.get("med", 0), 0, 5) and q.get("arma", "arco") in ["revolver", "arco", "bomba", "alavanca"], "contratos: " + str(q))
	if not d.get("mapas") is Dictionary: e.append("mapas"); return e
	for b: Variant in d.mapas:
		var m: Variant = d.mapas[b]; if not (b in Co.HIST and m is Dictionary): e.append("mapas.%s" % b); continue
		var si: Array = meta[b].sites.map(func(s: Dictionary) -> String: return s.n); ve.call(nomes(m.get("postos"), si) and "sede" in m.postos, "mapas.postos"); ve.call(m.get("torres") is Array and m.torres.all(func(x: Variant) -> bool: return inteiro(x, 0, 999)), "mapas.torres"); ve.call(num(m.get("hora"), 0, 24), "mapas.hora"); ve.call(m.get("clima") in Ce.TIPOS, "mapas.clima"); ve.call(inteiro(m.get("fase"), 0, MIL), "mapas.fase"); ve.call(m.get("ultimo", "sede") in si, "mapas.ultimo"); ve.call(m.get("veic", "jipe") in Ar.VEICULOS, "mapas.veic")
		var pn: Variant = m.get("pino", [0, 0]); ve.call(pn is Array and pn.size() == 2 and num(pn[0], -1e5, 1e5) and num(pn[1], -1e5, 1e5), "mapas.pino")
		ve.call(m.get("obras") is Array and m.obras.all(func(o: Variant) -> bool: return o is Dictionary and o.get("t") in ["barraca", "torre"] and num(o.get("x"), -2048, 2048) and num(o.get("z"), -2048, 2048) and num(o.get("a"), -1e6, 1e6)), "mapas.obras")
		ve.call(m.get("zonas") is Dictionary and m.zonas.keys().all(func(sp: Variant) -> bool: return sp in Sp.D and m.zonas[sp] is Array and m.zonas[sp].all(func(z: Variant) -> bool: return z is String and z.get_slice(":", 0).is_valid_int() and int(z) >= 0 and z.get_slice(":", 1) in ["come", "bebe", "descansa"])), "mapas.zonas")
	return e

## Perfil completo, mas curto: um ou dois de cada coisa, para mexer em cada chave sem demorar.
func curto() -> Dictionary:
	var d := cheio(); var b := arg("mapa", "serra"); var r := RandomNumberGenerator.new(); r.seed = 3; d.contratos = []; var falta := ["um", "dist", "med", "arma", "peso", "rastro", "foto"]
	for i in 400:
		var q: Dictionary = Co.sortear(b, r); for k: String in falta: if q.has(k) or q.tipo == k: d.contratos.append(q); falta.erase(k); break
	ok(falta.is_empty(), "achar um contrato de cada tipo (faltou %s)" % str(falta)); d.mapas = {b: d.mapas[b]}; var m: Dictionary = d.mapas[b]; m.obras = m.obras.slice(0, 2); m.torres = m.torres.slice(0, 2); m.postos = m.postos.slice(0, 2); m.ultimo = "posto1"
	for k: String in ["colheitas", "trofeus", "conquistas", "dicas", "fotos_sp"]: d[k] = d[k].slice(0, 2)
	for q: Dictionary in [d.mun, d.itens, d.hab, d.zero, d.carreg, d.usa_mun, d.diario, m.zonas]: for k: String in q.keys().slice(2): q.erase(k)
	for k: String in m.zonas: m.zonas[k] = m.zonas[k].slice(0, 2)
	return d

func caminhos(v: Variant, c: Array, o: Array) -> void:
	if not c.is_empty(): o.append(c)
	if v is Dictionary: for k: Variant in v: caminhos(v[k], c + [k], o)
	if v is Array: for i in v.size(): caminhos(v[i], c + [i], o)
func pega(v: Variant, c: Array) -> Variant:
	for k: Variant in c: v = v[k]
	return v
## Troca, acrescenta ou tira o que há em um caminho.
func muda(d: Dictionary, c: Array, v: Variant) -> void:
	var p: Variant = pega(d, c.slice(0, -1)); var some: bool = v is String and v == FALTA
	if some and p is Dictionary: p.erase(c[-1])
	elif some: p.resize(int(c[-1]))
	elif p is Array and int(c[-1]) == p.size(): p.append(v)
	else: p[c[-1]] = v

func impossivel() -> void:
	var base := curto(); var lista := []; caminhos(base, [], lista); var novos := []; ok(defeitos(base).is_empty(), "o perfil de partida está bom (%s)" % str(defeitos(base)))
	for c: Array in [[]] + lista: var v: Variant = pega(base, c); if v is Dictionary: novos.append(c + ["xyz"])
	for c: Array in lista: var v: Variant = pega(base, c); if v is Array: novos.append(c + [v.size()])
	var ruim := {}; var total := {}; var casos := 0; var t0 := Time.get_ticks_msec()
	for c: Array in lista + novos:
		var onde := ".".join(c.slice(0, 1 if c[0] != "mapas" else 3).map(func(x: Variant) -> String: return "<mapa>" if x in Co.HIST else str(x)))
		for v: Variant in RUINS + [FALTA]:
			var d := base.duplicate(true); muda(d, c, v); limpa(); poe(arq, txt(d)); var n := ouve.n; pf.carregar(); casos += 1; total[onde] = int(total.get(onde, 0)) + 1; var e := defeitos(pf.d); if e.is_empty() and ouve.n == n: continue
			if not ruim.has(onde): ruim[onde] = [0, "%s = %s: %s" % [".".join(c.map(func(x: Variant) -> String: return str(x))), JSON.stringify(v), ouve.ult if ouve.n > n else str(e[0])]]
			ruim[onde][0] += 1
	# infinito, só em alguns lugares porque o Godot reclama na saída a cada um que lê
	for c: Array in [["dinheiro"], ["stats", "andou"], ["colheitas", 0, "peso"], ["mapas", arg("mapa", "serra"), "hora"], ["mapas", arg("mapa", "serra"), "obras", 0, "x"]]: var d := base.duplicate(true); muda(d, c, INF); poe(arq, txt(d)); pf.carregar(); ok(defeitos(pf.d).is_empty(), "infinito em %s: %s" % [".".join(c.map(func(x: Variant) -> String: return str(x))), curta(str(defeitos(pf.d)))])
	print("valores impossíveis: %d casos em %d lugares, %.1f s" % [casos, lista.size() + novos.size(), (Time.get_ticks_msec() - t0) / 1000.0]); for k: String in total: ok(not ruim.has(k), "" if not ruim.has(k) else "chave %s: %d de %d valores impossíveis quebram; o primeiro: %s" % [k, ruim[k][0], total[k], curta(ruim[k][1])])

# ------------------------------------------------------------------ telas e mapa com o perfil ruim
## Abre cada tela e anota as que deram erro de script ou vieram vazias.
func olha_telas(l: Array, ruim: Dictionary, qual: String) -> void:
	for q: Array in l:
		var n := ouve.n; if q[0] == "posto": main.telas.sel.posto = q[2]; main.telas.sel.loja = q[3]
		main.telas.abrir(q[0], q[1].duplicate()); await process_frame; if ouve.n == n and main.telas.corpo.get_child_count() > 0: continue
		var k: String = q[0] + (" " + str(q[1].aba) if q[1].has("aba") else "") + (" " + str(q[2]) if q.size() > 2 else ""); if not ruim.has(k): ruim[k] = [0, "%s: %s" % [qual, ouve.ult if ouve.n > n else "tela vazia"]]
		ruim[k][0] += 1
const DIARIO := [["diario", {"aba": "missoes"}], ["diario", {"aba": "especies"}], ["diario", {"aba": "hab"}], ["diario", {"aba": "cacadas"}], ["diario", {"aba": "conq"}], ["diario", {"aba": "num"}]]
func diz(ruim: Dictionary, l: Array, onde: String) -> void:
	ok(ruim.is_empty(), "%s: %d de %d telas quebram" % [onde, ruim.size(), l.size()]); for k: String in ruim: ok(false, "%s: tela %s quebra em %d perfis; o primeiro, %s" % [onde, k, ruim[k][0], curta(ruim[k][1])])

## O mesmo valor ruim em todas as chaves de um nível de uma vez; depois misturas sorteadas.
func perfis_ruins() -> Array:
	var base := curto(); var lista := []; caminhos(base, [], lista); lista.reverse(); var o := []; var r := RandomNumberGenerator.new(); r.seed = hash(arg("mapa", "serra"))
	for v: Variant in RUINS: for nivel: int in [1, 2, 3, 9]:
		var d := base.duplicate(true); for c: Array in lista: if c.size() == nivel or nivel == 9 and not pega(base, c) is Dictionary and not pega(base, c) is Array: muda(d, c, v)
		o.append(["%s no nível %d" % [JSON.stringify(v), nivel], d])
	for i in 24:
		var d := base.duplicate(true); for c: Array in lista: if r.randf() < 0.3: muda(d, c, RUINS[r.randi() % RUINS.size()])
		o.append(["mistura %d" % i, d])
	return o

func telas_do_menu() -> void:
	var ruim := {}; var l := [["inicio", {}], ["mapas", {}]] + DIARIO; var ps := perfis_ruins(); Cfg_mapa(arg("mapa", "serra"))
	for p: Array in ps: limpa(); poe(arq, txt(p[1])); pf.carregar(); await olha_telas(l, ruim, p[0])
	diz(ruim, l, "menu com %d perfis ruins" % ps.size()); main.telas.abrir("inicio"); await quadros(2)
func Cfg_mapa(b: String) -> void: root.get_node("Cfg").last_map = b

## Joga do jeito que o botão "Continuar" joga, com o perfil ruim.
func no_mapa() -> void:
	var b := arg("mapa", "serra"); var base := curto(); var ps := perfis_ruins().slice(-2); base.mapas[b].obras.append_array(RUINS); base.trofeus.append_array(RUINS); base.contratos.append_array(RUINS); base.veic.append_array(RUINS); base.mapas[b].veic = "xyz"; base.mapas[b].ultimo = 5; base.mapas[b].hora = "xyz"; base.mapas[b].clima = "xyz"; base.mapas[b].fase = -1; base.mapas[b].pino = [null, "xyz"]; ps.push_front(["mapa todo errado", base])
	for p: Array in ps:
		limpa(); poe(arq, txt(p[1])); pf.carregar(); main.telas.fechar(); main.telas.abrir("inicio"); await quadros(2); var n := ouve.n; var c: Array = main.telas.corpo.find_children("*", "Button", true, false); ok(c.size() > 5, "%s: o menu tem os botões (%d)" % [p[0], c.size()]); if c.is_empty(): return
		(c[0] as Button).pressed.emit(); var t0 := Time.get_ticks_msec()
		while not (main.jogo and main.jogo.pronto and not main._ocupado) and Time.get_ticks_msec() - t0 < 60000: await process_frame
		j = main.jogo; ok(j != null and j.pronto and not main._ocupado, "%s: o botão de continuar abre o mapa (%s)" % [p[0], ouve.ult if ouve.n > n else "sem erro"]); if not j or not j.pronto or main._ocupado: return
		await fisica(60); ok(ouve.n == n, "%s: abrir o mapa e andar não dá erro (%s)" % [p[0], ouve.ult]); var s: Dictionary = j.lugares.sites[0]; var l := [["pausa", {}], ["mapa", {}]] + DIARIO; for a: String in ["equipar", "contratos", "garagem", "dormir", "viajar"]: l.append(["posto", {"s": s, "onde": s}, a, "arma"])
		for a: String in ["arma", "mun", "luneta", "item", "veic"]: l.append(["posto", {"s": s, "onde": s}, "loja", a])
		for k in pf.d.trofeus.size(): l.append(["trofeu", {"k": k}])
		var ruim := {}; await olha_telas(l, ruim, p[0]); diz(ruim, l, "no mapa, " + str(p[0])); print("%s: %d obras, %d troféus, %d telas" % [p[0], pf.mapa(b).obras.size(), pf.d.trofeus.size(), l.size()]); main.telas.fechar(); await fisica(20)
		var cheia: bool = p[0] == ps.back()[0]; if cheia: await sem_gravar(p[0])
		await main.terminar(); await quadros(4); ok(main.telas.aberta == ("mensagem" if cheia else "inicio"), "%s: volta ao menu (%s)" % [p[0], main.telas.aberta])
		if cheia: ok("não foi guardado" in escrito(main.telas), "%s: o menu diz que o progresso não foi guardado" % p[0]); tira(arq + ".tmp"); main.telas.voltar(); ok(main.telas.aberta == "inicio", "%s: do aviso volta ao menu" % p[0])
		pf.salvar(); var x := difere(pf.d, le(arq)); ok(x.is_empty(), "%s: o que ficou é gravado (%s)" % [p[0], str(x.slice(0, 4))])

## No meio da caçada a gravação falha: o painel avisa uma vez, e mandar sair mostra o aviso em vez de fechar. O arquivo continua preso.
func sem_gravar(nome: String) -> void:
	trava(arq + ".tmp"); var av := [0]; var conta := func() -> void: av[0] += 1
	pf.nao_gravou.connect(conta); pf.sujar(); for i in 3: await quadros(ESPERA)
	pf.nao_gravou.disconnect(conta); ok(av[0] == 1, "%s: sem gravar, o painel avisa uma vez (%d)" % [nome, av[0]])
	main.sair_de_vez(); await quadros(3); ok(not main._saindo and main.telas.aberta == "mensagem" and "não foi guardado" in escrito(main.telas), "%s: sair da caçada sem ter gravado avisa e não fecha (%s)" % [nome, main.telas.aberta])
	var bt: Array = main.telas.corpo.find_children("*", "Button", true, false); ok(bt.size() == 1, "%s: o aviso tem um botão" % nome); if bt.size() == 1: (bt[0] as Button).pressed.emit()
	await quadros(2); ok(main.telas.aberta == "" and main.jogo and main.jogo.pronto, "%s: o botão do aviso volta para a caçada (%s)" % [nome, main.telas.aberta])
