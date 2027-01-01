extends "base.gd"
## mensagem ruim pela rede: um estranho que não foi aceito, um aceito que manda lixo e mil mensagens por segundo, e um anfitrião mal-intencionado.
## Três partes na mesma máquina: este processo é o anfitrião de verdade; outro, aberto daqui, é o amigo de verdade; os intrusos são conexões sem jogo.
## Porta e pasta próprias por mapa: roda junto com o teste de rede (mp.gd). Precisa falhar no rede.gd da 1.1.0.
const MAPAS := ["serra", "pantanal", "savana"]
const MENSAGENS := [["_ping", 1, false], ["_pong", 1, false], ["_meu_ping", 1, false], ["_oi", 2, true], ["_recusa", 1, true], ["_sala", 2, true], ["_lista", 1, true], ["_cheguei", 0, true], ["_estou_aqui", 0, true], ["_mundo", 4, true], ["eu_estou", 1, false], ["bichos", 1, false], ["bicho_evento", 1, true], ["tempo", 3, true], ["pulou", 3, true], ["tiro", 8, true], ["feriu", 6, true], ["golpe", 3, true], ["pede_colheita", 2, true], ["colheita", 1, true], ["chamariz", 3, true], ["som_em", 2, true], ["obra", 3, true], ["veiculo", 1, false], ["veiculo_novo", 4, true], ["pede_veiculo", 3, true], ["pede_banco", 2, true], ["banco", 3, true], ["assumir_veiculo", 1, true], ["desvira", 1, true], ["_fala", 1, true], ["fala_sistema", 1, true]]      # todas as de rede.gd: nome, quantos valores, entrega garantida
var RUINS := [null, true, 7, -1, 1 << 62, NAN, INF, -1e308, "", "x".repeat(100), Vector3(NAN, 0, 0), Vector3(INF, INF, INF), Vector3(1e30, 0, 0), Transform3D(Basis(), Vector3(NAN, 0, 0)), Quaternion(0, 0, 0, 0), PackedByteArray(), [], [[]], [null, NAN, "x"], {}, {"sp": 3, "f": [], "nome": [], "roupa": "x"}, {NAN: NAN}]
var pf: Node
var R: Node
var D := ""
var porta := 24770                    # e a seguinte; duas por mapa
var ouve := Ouve.new()
var falas := []
var ritmo := 0

## Conta o que o Godot escreveria no registro: erro de script e erro do motor.
class Ouve extends Logger:
	var n := 0
	var tipos := {}
	func _log_error(f: String, onde: String, linha: int, cod: String, porque: String, _ed: bool, tipo: int, _p: Array[ScriptBacktrace]) -> void:
		if tipo == ERROR_TYPE_WARNING: return
		var s := "%s:%d %s" % [onde.get_file() if tipo == ERROR_TYPE_SCRIPT else f, linha, (porque if porque != "" else cod).left(110)]; n += 1; tipos[s] = int(tipos.get(s, 0)) + 1

## Uma conexão sem jogo: só fala a língua da rede. Serve de intruso e de anfitrião falso.
class Fio extends RefCounted:
	var no: Node
	var m := SceneMultiplayer.new()
	var veio := {}
	func _init(t: SceneTree, nome: String, p: ENetMultiplayerPeer) -> void:
		var r := Node.new(); r.name = nome; t.root.add_child(r); t.set_multiplayer(m, r.get_path()); no = Node.new(); no.name = "Rede"; no.set_script(_papel()); r.add_child(no); m.multiplayer_peer = p; no.set("fio", self)
	static func _papel() -> GDScript:
		var s := GDScript.new(); var c := PackedStringArray(["extends Node", "var fio: RefCounted"])
		for q: Array in MENSAGENS: c.append_array(["@rpc('any_peer', 'call_remote', '%s')" % ("reliable" if q[2] else "unreliable"), "func %s(...x: Array) -> void: fio.veio['%s'] = x" % [q[0], q[0]]])
		s.source_code = "\n".join(c); s.reload(); return s
	func manda(k: String, x: Array, a := 1) -> void: if a in m.get_peers(): no.callv("rpc_id", [a, k] + x)
	func ligado() -> bool: return m.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and (m.is_server() or 1 in m.get_peers())
	func fecha() -> void: m.multiplayer_peer.close(); no.set("fio", null); no.get_parent().queue_free()

func marca(n: String, v := "1") -> void: var f := FileAccess.open(D + n + ".tmp", FileAccess.WRITE); f.store_string(v); f.close(); DirAccess.rename_absolute(D + n + ".tmp", D + n)
func seg(t: float) -> void: var t0 := Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < t * 1000.0: await passo()
## Um quadro em tempo real: a bateria roda o jogo mais depressa que o relógio.
func passo() -> void:
	await process_frame; var f := ritmo - Time.get_ticks_usec(); if f > 0: OS.delay_usec(mini(f, 16000))
	ritmo = maxi(ritmo, Time.get_ticks_usec() - 50000) + 16600
func ate(c: Callable, t: float) -> bool:
	var t0 := Time.get_ticks_msec(); while not c.call() and Time.get_ticks_msec() - t0 < t * 1000.0: await passo()
	return c.call()
func aguarda(n: String, t := 30.0) -> String:
	if not await ate(func() -> bool: return FileAccess.file_exists(D + n), t): ok(false, "esperou demais por " + n); return ""
	return FileAccess.get_file_as_string(D + n)
func sem_erro(onde: String) -> void:
	ok(ouve.n == 0, "%s: %d erros no registro, como %s" % [onde, ouve.n, str(ouve.tipos.keys().slice(0, 4))]); ouve.n = 0; ouve.tipos.clear()
func conecta(nome: String, am: int) -> Fio:
	var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", porta); var f := Fio.new(self, nome, p); await ate(func() -> bool: return f.ligado() and am in f.m.get_peers(), 5.0); return f

func roda() -> void:
	pf = root.get_node("Perfil"); R = root.get_node("Rede"); var m := arg("mapa", "serra"); porta += maxi(MAPAS.find(m), 0) * 2; D = OS.get_temp_dir().path_join("rastro_intruso_%s/" % m); R.falou.connect(func(n: String, t: String) -> void: falas.append([n, t]))
	OS.add_logger(ouve)
	if arg("papel", "") == "amigo": await amigo(); return
	DirAccess.make_dir_recursive_absolute(D); for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + f)
	await anfitriao(m)

# ------------------------------------------------------------------ o anfitrião de verdade, atacado
func anfitriao(m: String) -> void:
	if not await abre(m, 9.0): ok(false, "mapa não abriu"); return
	var p := PortaSala.new(); ok(p.create_server(porta, 7) == OK, "abrir a sala na porta %d" % porta); p.abusou.connect(R._desliga); root.multiplayer.multiplayer_peer = p; R.online = true; R.jogadores = {1: R._eu()}; R.sala = {"bioma": m, "semente": j.semente}; R._chegaram[1] = true
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", ProjectSettings.globalize_path(get_script().resource_path), "--", "--janela", "--teste", "--perfil=ci_intruso_%s_amigo" % m, "--papel=amigo", "--mapa=" + m])
	ok(await ate(func() -> bool: return j.bonecos.size() == 1 and FileAccess.file_exists(D + "pronto"), 40.0), "o amigo entrou"); if j.bonecos.is_empty(): OS.kill(pid); return
	var am: int = j.bonecos.keys()[0]; sem_erro("entrada do amigo")
	await estranho(am); await recem(am); await exagero(am); await sem_sentido(am); await aceito(am); await jogo_direito(am)
	marca("acabou"); ok(await ate(func() -> bool: return FileAccess.file_exists(D + "amigo_fim"), 25.0), "o amigo terminou"); print("amigo: ", FileAccess.get_file_as_string(D + "amigo_fim")); ok(FileAccess.get_file_as_string(D + "amigo_fim").contains(" 0 errados"), "o amigo não teve erro"); await ate(func() -> bool: return not OS.is_process_running(pid), 6.0)
	if OS.is_process_running(pid): OS.kill(pid)
	sem_erro("fim"); R.sair()

## O que um intruso tentaria, com valores que passariam por bons.
func plausivel(i: int, al: RefCounted) -> Array:
	var p: Vector3 = j.eu.global_position; var b := PackedByteArray(); b.resize(32); b.encode_float(0, p.x); b.encode_float(4, p.y); b.encode_float(8, p.z)
	return [["_cheguei", []], ["_estou_aqui", []], ["eu_estou", [b]], ["_fala", ["intruso"]], ["tiro", [p, Vector3.FORWARD, "3006_sp", "serrana", 5, 1.0, 0.0, false]], ["feriu", [al.id, al.ger, {"orgaos": {"cerebro": 1}, "hemo": 1.0, "morte": true}, "3006_sp", 50.0, p]], ["obra", ["barraca", p + Vector3(9, 0, 9), 0.0]], ["som_em", ["ch_pio", p]], ["chamariz", ["pio", p, 0.1]], ["pede_veiculo", [i * 10 % 2000000000 + 1, "jipe", j.lugares.sites[0].garagem]], ["pede_banco", [1, 0]], ["pede_colheita", [al.id, al.ger]], ["_ping", [1]], ["_meu_ping", [5]],
		["colheita", [{"id": 0, "f": al.f, "fe": [], "seg": 1.0, "dono": 1, "quem": 1, "danos": {1: 1.0}, "p": p, "lados": "dieL"}]], ["fala_sistema", ["intruso"]], ["_lista", [{}]], ["_recusa", ["intruso"]], ["golpe", [500.0, p, "lobo"]], ["pulou", [12.0, 3.0, "temporal"]], ["tempo", [3.0, "temporal", 0.0]], ["veiculo_novo", [77, "jipe", 1, j.lugares.sites[0].garagem]], ["desvira", [1]], ["banco", [1, 0, 1]], ["bicho_evento", [[al.id, al.ger, 5, true, p, 0.0, 1.0, 1.0, 1, "dieL", [], {}]]], ["bichos", [PackedByteArray([0, 0, 0, 0, 0, 0, 0xf0, 0, 0, 0])]], ["_sala", [{"bioma": "lua"}, {}]], ["_mundo", [[], [], [], PackedByteArray()]]]

func foto() -> Array: return [j.bonecos.size(), R.jogadores.size(), j.veiculos.keys(), j.lugares.barracas.size(), int(pf.d.dinheiro), j.fauna.todos.filter(func(b: RefCounted) -> bool: return b.morto() or b.sumido or b.ferido()).size(), j.eu.saude, j.ceu.clima, j.bal.voos.size()]
func vivo_perto() -> RefCounted:
	var p: Vector3 = j.eu.global_position; var r: RefCounted = null
	for b: RefCounted in j.fauna.todos: if not b.morto() and not b.sumido and not b.ferido() and (r == null or b.pos.distance_to(p) < r.pos.distance_to(p)): r = b
	return r

## Conectou e não se apresentou: nada do que manda pode mexer na caçada, nem na do anfitrião nem na do amigo.
func estranho(am: int) -> void:
	falas.clear(); var f := await conecta("estranho", am); ok(f.ligado(), "o estranho conectou"); var i: int = f.m.get_unique_id(); var al := vivo_perto(); var antes := foto(); var h: float = j.ceu.hora
	for q: Array in plausivel(i, al): f.manda(q[0], q[1]); f.manda(q[0], q[1], am)
	await seg(1.0); ok(foto() == antes, "estranho mexeu na caçada: %s virou %s" % [antes, foto()]); ok(falas.is_empty(), "estranho falou na conversa: %s" % str(falas).left(120)); ok(absf(j.ceu.hora - h) < 0.1, "estranho mudou a hora"); ok(not j.bonecos.has(i), "estranho virou boneco"); sem_erro("estranho, valores bons")
	for q: Array in MENSAGENS: for v: Variant in RUINS: lixo(f, q, v, am)
	await seg(1.0); ok(j.bonecos.size() == 1 and R.jogadores.size() == 2, "estranho, valores ruins: a sala mudou"); sem_erro("estranho, valores ruins")
	if "_novos" in R: R._novos[i] = int(R._novos.get(i, 0)) - 60000      # não espera os 20 s de verdade
	ok(await ate(func() -> bool: return not i in R.multiplayer.get_peers(), 3.0), "quem conecta e não se apresenta ocupa a vaga para sempre"); f.fecha(); await seg(0.3)

## Quem acaba de entrar já pode ferir. Os animais só ficavam sabendo do amigo novo na passada seguinte de Jogo._rede, até 0,11 s depois: a ferida que chegava antes dava
## erro no registro, o animal bravo não reagia a ela, e quem feriu era tratado como quem já foi embora.
func recem(am: int) -> void:
	var chegou := 0; var reagiu := 0; var feitos := []
	for n in 10:
		var l: Array = j.fauna.todos.filter(func(b: RefCounted) -> bool: return int(b.e.peri) == 1 + n % 2 and b.est == 0 and not b.sumido and not b.ferido()); if l.is_empty(): ok(false, "faltou animal calmo de peri %d" % (1 + n % 2)); break
		var al: RefCounted = l[0]; var f := await conecta("recem", am); var i: int = f.m.get_unique_id(); fere_ao_chegar(f, al, 0.002)
		if await ate(func() -> bool: return al.danos.has(i), 3.0): chegou += 1; reagiu += int(al.est in [3, 4, 7])      # foge, ataca ou espreita, já no quadro em que a ferida chegou
		feitos.append("%s %d" % [al.f.sp, al.est]); f.fecha(); await ate(func() -> bool: return not R.jogadores.has(i), 5.0)
	print("feriram no quadro em que entraram: %d de 10; o animal reagiu na hora em %d (%s)" % [chegou, reagiu, ", ".join(feitos)]); ok(chegou == 10, "só %d de 10 feridas chegaram" % chegou); ok(reagiu == 10, "o animal só reagiu na hora em %d de 10" % reagiu); sem_erro("feriram no quadro em que entraram")
	# de cinco em cinco no mesmo animal, cada um com menos dano que o anterior: é sempre o recém-chegado que está na vez de perder o lugar em Fauna._abre_lugar
	var alvo: RefCounted = j.fauna.todos.filter(func(b: RefCounted) -> bool: return int(b.e.peri) == 0 and b.est == 0 and not b.sumido and not b.ferido())[0]; var perdeu := 0; var tot := 0
	for leva in 4:
		var fs := []; for k in 5: fs.append(await conecta("leva%d" % k, am))
		for f: Fio in fs: tot += 1; fere_ao_chegar(f, alvo, 0.0002 - tot * 0.000005)
		await seg(0.4); perdeu += fs.filter(func(f: Fio) -> bool: return not alvo.danos.has(f.m.get_unique_id())).size()
		for f: Fio in fs: f.fecha()
		await ate(func() -> bool: return R.jogadores.size() == 2, 5.0)
	print("de cinco em cinco: %d de %d que estavam na sala perderam o lugar na lista de quem feriu" % [perdeu, tot]); ok(perdeu == 0, "%d de %d perderam o lugar na lista de quem feriu, estando na sala" % [perdeu, tot]); ok(j.bonecos.size() == 1 and j.bonecos.has(am), "só o amigo continua"); sem_erro("de cinco em cinco")

## Alguém da sala, com o jogo alterado, diz que feriu mais do que a munição pode ou que matou sem acertar onde mata: conta só o que a munição faria. Quem derrubou de verdade fica com o animal.
func exagero(am: int) -> void:
	var al: RefCounted = j.fauna.todos.filter(func(b: RefCounted) -> bool: return int(b.e.cl) >= 4 and int(b.e.peri) == 0 and b.est == 0 and not b.sumido and not b.ferido())[0]
	var f := await conecta("exagera", am); var i: int = f.m.get_unique_id(); var d := await conecta("direita", am); var k: int = d.m.get_unique_id(); fere_ao_chegar(d, al, 0.0)
	var p: Vector3 = al.pos + Vector3(20, 0, 0); var o := PackedByteArray(); o.resize(32); o.encode_float(0, p.x); o.encode_float(4, p.y); o.encode_float(8, p.z); o.encode_u8(22, 2); f.manda("_oi", [1, {"nome": "Exagera"}]); f.manda("_cheguei", []); f.manda("eu_estou", [o])
	for q: Array in [[{}, true], [{"coracao": 1}, true], [{"cerebro": 1, "coluna": 1}, true], [{"pulmao": 9}, false], [{}, false]]: f.manda("feriu", [al.id, al.ger, {"orgaos": q[0], "hemo": 1.0, "morte": q[1]}, "22_cp", 20.0, p])
	ok(await ate(func() -> bool: return al.danos.has(i) and al.danos.has(k), 3.0), "as feridas chegaram"); await seg(0.2); var fez := float(al.danos.get(i, 0.0)); ok(not al.morto(), "uma .22 derrubou %s sem poder" % al.f.sp); ok(fez < 0.6, "cinco tiros de .22 contaram %.2f de dano em %s" % [fez, al.f.sp])
	d.manda("feriu", [al.id, al.ger, {"orgaos": {"cerebro": 1}, "hemo": 0.003, "morte": true}, "3006_sp", 20.0, p]); ok(await ate(func() -> bool: return al.morto(), 3.0), "o tiro certo derruba"); print("exagero em %s: %.3f de dano em cinco tiros de .22; quem derrubou fez %.3f; dono certo %s" % [al.f.sp, fez, al.danos.get(k, 0.0), al.dono == k]); ok(al.dono == k, "o animal ficou com quem exagerou")
	f.fecha(); d.fecha(); await ate(func() -> bool: return R.jogadores.size() == 2, 5.0); sem_erro("exagero")

## Alguém da sala manda bytes que nem chegam a ser uma mensagem do jogo. Uns poucos não desligam ninguém; insistindo, ele sai, e o registro do anfitrião não enche.
func sem_sentido(am: int) -> void:
	for quantos: int in [10, 1000]:
		var f := await conecta("bytes", am); var i: int = f.m.get_unique_id(); f.manda("_oi", [1, {"nome": "Bytes"}]); f.manda("_cheguei", []); await ate(func() -> bool: return R.jogadores.has(i), 3.0)
		var r := RandomNumberGenerator.new(); r.seed = quantos; ouve.n = 0; ouve.tipos.clear(); var p: MultiplayerPeer = f.m.multiplayer_peer; var t0 := Time.get_ticks_msec(); var pior := 0
		for k in quantos:
			if p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: break
			var b := PackedByteArray(); for n in r.randi_range(1, 40): b.append(r.randi() % 256)
			b[0] = [0, 1, 2, 4, 5, 6, 0x40][k % 7]; p.set_target_peer(1); p.transfer_channel = 0; p.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE; p.put_packet(b)
			if k % 50 == 49: var t := Time.get_ticks_usec(); await passo(); pior = maxi(pior, Time.get_ticks_usec() - t)
		await seg(0.8); var saiu: bool = not R.jogadores.has(i); print("%d pacotes sem sentido: %d linhas no registro, %s, pior quadro %d ms, %s" % [quantos, ouve.n, "desligado" if saiu else "continua na sala", pior / 1000, str(ouve.tipos.keys().slice(0, 3)).left(200)])
		ok(saiu == (quantos > 10), "%d pacotes sem sentido: %s" % [quantos, "foi desligado" if saiu else "continua na sala"]); ok(ouve.n <= 60, "%d pacotes sem sentido deixaram %d linhas no registro" % [quantos, ouve.n]); ok(R.jogadores.has(am) and j.bonecos.has(am), "o amigo continua na sala")
		ouve.n = 0; ouve.tipos.clear(); f.fecha(); await ate(func() -> bool: return R.jogadores.size() == 2, 5.0); sem_erro("depois dos pacotes sem sentido")
	# mensagem bem maior que qualquer uma do jogo: nem é lida; insistindo, sai
	var g := await conecta("grande", am); var q: int = g.m.get_unique_id(); g.manda("_oi", [1, {"nome": "Grande"}]); await ate(func() -> bool: return R.jogadores.has(q), 3.0); falas.clear(); g.manda("_fala", ["y".repeat(5000)]); g.manda("_fala", ["curta"]); await seg(0.4)
	ok(falas.size() == 1 and falas[0][1] == "curta" and R.jogadores.has(q), "mensagem grande demais: ouvi %d falas" % falas.size()); for k in 40: g.manda("_fala", ["y".repeat(5000)])
	ok(await ate(func() -> bool: return not R.jogadores.has(q), 2.0), "quem insiste em mensagem grande continua na sala"); g.fecha(); await ate(func() -> bool: return R.jogadores.size() == 2, 5.0); sem_erro("mensagem grande demais")

## Tudo o que alguém manda para entrar e, no mesmo quadro, a ferida.
func fere_ao_chegar(f: Fio, al: RefCounted, hemo: float) -> void:
	var p: Vector3 = al.pos + Vector3(20, 0, 0); var o := PackedByteArray(); o.resize(32); o.encode_float(0, p.x); o.encode_float(4, p.y); o.encode_float(8, p.z); o.encode_u8(22, 2)
	f.manda("_oi", [1, {"nome": "Recém"}]); f.manda("_cheguei", []); f.manda("eu_estou", [o]); f.manda("feriu", [al.id, al.ger, {"orgaos": {}, "hemo": hemo, "morte": false}, "243_sp", 20.0, p])

func lixo(f: Fio, q: Array, v: Variant, am: int) -> void:
	if q[0] == "_oi": return      # é o único jeito certo de se apresentar; tem a parte dele
	var x := []; x.resize(int(q[1])); x.fill(v); f.manda(q[0], x); f.manda(q[0], x, am); f.manda(q[0], x + [v])

## Foi aceito e abusa: valores ruins em cada mensagem, um valor ruim no meio de bons, listas malfeitas, texto enorme e mil por segundo.
func aceito(am: int) -> void:
	var f := await conecta("abusado", am); var i: int = f.m.get_unique_id()
	for v: Variant in RUINS: f.manda("_oi", [v, v]); f.manda("_oi", [1, v] if not v is Dictionary else [v, v])
	await seg(0.6); ok(not R.jogadores.has(i), "apresentação sem sentido foi aceita"); sem_erro("apresentação ruim"); f.fecha(); await seg(0.2)
	f = await conecta("aceito", am); i = f.m.get_unique_id(); f.manda("_oi", [1, {"nome": "N".repeat(700), "roupa": {"chapeu": 99, "cor": NAN, "lenco": []}, "nivel": 1e300, "ping": -4}]); await seg(0.5); ok(R.jogadores.has(i), "quem se apresenta entra"); ok(str(R.jogadores.get(i, {}).get("nome", "")).length() == 18, "nome cortado"); f.manda("_cheguei", []); await seg(0.5); ok(j.bonecos.has(i), "o aceito aparece")
	var bom: Array = plausivel(i, vivo_perto()); f.manda("eu_estou", bom[2][1]); await seg(0.2); var din := int(pf.d.dinheiro); var bar: int = j.lugares.barracas.size(); sem_erro("aceito entrou")
	for q: Array in MENSAGENS: for v: Variant in RUINS: lixo(f, q, v, am)
	for q: Array in bom:
		for k in q[1].size():
			for v: Variant in RUINS: if typeof(v) != typeof(q[1][k]) or q[0] not in ["_fala", "eu_estou", "pede_colheita", "feriu"]: var x: Array = q[1].duplicate(); x[k] = v; f.manda(q[0], x); f.manda(q[0], x, am)
	await seg(1.5); ok(int(pf.d.dinheiro) == din, "dinheiro mudou"); ok(is_finite(j.ceu.hora) and is_finite(j.eu.saude), "hora ou saúde sem valor"); ok(j.eu.global_position.is_finite(), "posição sem valor"); ok(R.jogadores.has(i), "valor ruim uma vez não desliga ninguém"); ok(j.lugares.barracas.size() <= bar + 25, "barracas demais: %d" % j.lugares.barracas.size()); sem_erro("aceito, valores ruins")
	# o veículo nasce na garagem e de pé, seja qual for o giro que vier no pedido
	var g: Transform3D = j.lugares.sites[0].garagem; var nv := i * 10 % 2000000000 + 1
	for b: Basis in [g.basis * Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3(1e20, 0, 0), Vector3(0, 1e-20, 0), Vector3(0, 0, 1)), Basis(Vector3(40, 0, 0), Vector3(0, 0.025, 0), Vector3(0, 0, 1))]:
		f.manda("pede_veiculo", [nv, "jipe", Transform3D(b, g.origin + Vector3(0, 9, 0))]); await seg(1.0); var ve: Node3D = j.veiculos.get(nv); ok(ve == null or ve.global_transform.is_finite() and ve.global_basis.y.y > 0.8 and ve.global_position.distance_to(g.origin) < 20.0, "veículo torto: %s" % (ve.global_transform if ve else null))
	sem_erro("veículo torto")
	# mil por segundo, de cada tipo que ele poderia mandar: o jogo continua andando e, com a insistência, ele é desligado
	var al := vivo_perto(); var cheio: Array = plausivel(i, al); cheio[5][1][2] = {"orgaos": {"coluna": 1}, "hemo": 0.0, "morte": false}; cheio[3][1] = ["g".repeat(900)]; cheio[4][1][2] = "12_chumbo"; cheio[4][1][3] = "taquari"; var t0 := Time.get_ticks_msec(); var pior := 0; var n := 0
	while Time.get_ticks_msec() - t0 < 9000 and R.jogadores.has(i):
		var a := Time.get_ticks_usec()
		for k in 17: for q: int in [3, 4, 5, 6, 7]: f.manda(cheio[q][0], cheio[q][1]); n += 1
		f.manda("obra", cheio[6][1], am); await passo(); pior = maxi(pior, Time.get_ticks_usec() - a)
	print("enxurrada: %d mensagens em %.1f s, pior quadro %d ms" % [n, (Time.get_ticks_msec() - t0) / 1000.0, pior / 1000]); ok(not R.jogadores.has(i), "quem abusa por segundos seguidos é desligado"); ok(pior < 1500000, "o anfitrião travou %d ms" % (pior / 1000)); ok(al.feridas.size() <= 400, "feridas demais: %d" % al.feridas.size()); ok(j.lugares.barracas.size() <= bar + 60, "barracas demais: %d" % j.lugares.barracas.size()); await seg(1.0); ok(j.bonecos.size() == 1 and j.bonecos.has(am), "o amigo continua, o intruso sumiu"); sem_erro("enxurrada"); f.fecha()

## Depois de tudo, o jogo normal com o amigo tem de estar igual: anda, atira, fere, recolhe e divide.
func jogo_direito(am: int) -> void:
	marca("joga"); var pa := (await aguarda("andou", 15.0)).split(","); await seg(0.6); var q := Vector3(float(pa[0]), float(pa[1]), float(pa[2])) if pa.size() == 3 else Vector3.INF; ok(j.bonecos[am].global_position.distance_to(q) < 1.5, "vejo o amigo onde ele está (%.1f m)" % j.bonecos[am].global_position.distance_to(q))
	var al: RefCounted = j.fauna.todos[int(await aguarda("alvo"))]; ok(await ate(func() -> bool: return al.morto(), 12.0), "o tiro do amigo derrubou"); ok(await ate(func() -> bool: return al.sumido, 12.0), "o amigo recolheu"); ok(await ate(func() -> bool: return falas.any(func(s: Array) -> bool: return s[0] == "Bia" and s[1] == "peguei"), 6.0), "a conversa do amigo chegou"); ok(await ate(func() -> bool: return FileAccess.file_exists(D + "dirigiu"), 15.0), "o amigo dirigiu")
	if "recusadas" in R: ok(int(R.recusadas.get(am, 0)) == 0, "o amigo teve %d mensagens recusadas" % int(R.recusadas.get(am, 0)))

# ------------------------------------------------------------------ o amigo de verdade
func amigo() -> void:
	root.get_node("Cfg").nome = "Bia"; pf.d = pf.novo(); pf.d.veic = ["quadriciclo"]; ok(R.entrar("127.0.0.1:%d" % porta) == "", "entrar"); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 40.0), "amigo no mapa"); j = main.jogo; if not j: return
	await seg(0.5); marca("pronto"); falas.clear(); var antes := [j.lugares.barracas.size(), int(pf.d.dinheiro)]; await aguarda("joga", 60.0)
	ok(j.bonecos.size() == 1, "só o anfitrião aparece aqui (%d)" % j.bonecos.size()); ok(int(pf.d.dinheiro) == antes[1], "meu dinheiro mudou sozinho"); ok(not falas.any(func(s: Array) -> bool: return s[1] == "intruso"), "o estranho falou comigo"); ok(j.lugares.barracas.size() < 80, "barracas demais: %d" % j.lugares.barracas.size()); sem_erro("amigo, durante os ataques")
	var c: Node3D = j.eu; Input.action_press("frente"); await seg(1.5); Input.action_release("frente"); await seg(0.5); marca("andou", "%.3f,%.3f,%.3f" % [c.global_position.x, c.global_position.y, c.global_position.z]); await seg(0.8)
	var al: RefCounted = null; for b: RefCounted in j.fauna.todos: if not b.morto() and not b.sumido and not b.ferido() and b.f.sp != "jacare" and j.land.depth(b.pos.x, b.pos.z) < 0.1: al = b; break
	c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(40, 0, 0))); await seg(0.8); marca("alvo", str(al.id)); var de: Vector3 = c.global_position; R.tiro.rpc(de + Vector3(0, 1.6, 0), (al.pos - de).normalized(), "243_sp", "cascavel", 5, 1.0, 0.0, false); R.feriu.rpc_id(1, al.id, al.ger, {"orgaos": {"coracao": 1, "cerebro": 1}, "hemo": 0.3, "morte": true}, "243_sp", 40.0, de)
	ok(await ate(func() -> bool: return al.morto(), 6.0), "vi cair"); c.colocar(Transform3D(Basis.IDENTITY, al.pos + Vector3(1, 0, 0))); await seg(0.6); var d := int(pf.d.dinheiro); j._colher(al); ok(await ate(func() -> bool: return int(pf.d.dinheiro) > d, 6.0), "recebi pela caça"); await seg(0.2); j.telas.fechar(); R.falar("peguei")
	var v: RigidBody3D = null; for k: int in j.veiculos: if j.veiculos[k].dono == R.id(): v = j.veiculos[k]
	ok(v != null, "tenho meu veículo"); if v: c.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * -1.3)); await seg(0.6); j._pedir_banco(v, 0); await seg(0.6); ok(c.veic == v and v.meu, "dirijo"); Input.action_press("frente"); await seg(1.2); Input.action_release("frente"); await seg(0.8); j.sair_veiculo(); await seg(0.4)
	marca("dirigiu"); if "recusadas" in R: ok(int(R.recusadas.get(1, 0)) == 0, "o anfitrião teve %d mensagens recusadas aqui" % int(R.recusadas.get(1, 0)))
	await aguarda("acabou", 40.0); sem_erro("amigo, jogo normal"); await falso(); marca("amigo_fim", "%d certos, %d errados" % [bons, ruins])

# ------------------------------------------------------------------ um anfitrião mal-intencionado
func falso() -> void:
	main.terminar(); await ate(func() -> bool: return main.telas.aberta == "inicio", 15.0); await seg(0.3); ouve.n = 0; ouve.tipos.clear()
	var p := ENetMultiplayerPeer.new(); ok(p.create_server(porta + 1, 7) == OK, "abrir a sala falsa"); var f := Fio.new(self, "falso", p); var notas := []; R.falhou.connect(func(m: String) -> void: notas.append(m)); var achou := []; R.sala_achada.connect(func(s: Dictionary) -> void: achou.append(s))
	# salas que não existem: aviso claro, sem travar no carregamento
	for s: Variant in [{"bioma": "lua", "semente": 1, "hora": 9.0, "clima": "limpo"}, {}, {"bioma": 3}, {"bioma": "../../x", "semente": NAN, "hora": NAN, "clima": []}]:
		notas.clear(); achou.clear(); R.entrar("127.0.0.1:%d" % (porta + 1)); if not await ate(func() -> bool: return R.multiplayer.get_unique_id() in f.m.get_peers(), 4.0): ok(false, "não conectou na sala falsa"); return
		f.manda("_sala", [s, {1: {"nome": "X"}, R.multiplayer.get_unique_id(): {}}], R.multiplayer.get_unique_id()); await ate(func() -> bool: return not notas.is_empty() or not achou.is_empty(), 3.0); await seg(0.4); ok(achou.is_empty() and notas.size() == 1 and not main._ocupado and not R.online, "sala falsa %s: aviso %s, ocupado %s" % [str(s).left(40), notas, main._ocupado]); sem_erro("sala falsa"); if main._ocupado: return
	notas.clear(); R.entrar("127.0.0.1:%d" % (porta + 1)); await ate(func() -> bool: return R.multiplayer.get_unique_id() in f.m.get_peers(), 4.0); f.manda("_recusa", ["z".repeat(200000)], R.multiplayer.get_unique_id()); await seg(0.5); ok(str(notas).length() < 400, "recusa com texto enorme (%d letras)" % str(notas).length()); sem_erro("recusa enorme")
	# sala de verdade com lixo depois
	R.entrar("127.0.0.1:%d" % (porta + 1)); await ate(func() -> bool: return R.multiplayer.get_unique_id() in f.m.get_peers(), 4.0); var eu: int = R.multiplayer.get_unique_id(); f.manda("_sala", [{"bioma": arg("mapa", "serra"), "semente": 77, "hora": NAN, "clima": "nada", "vento": INF, "sorte": NAN}, {1: {"nome": "M".repeat(9000)}, eu: {"nome": []}, "x": 3}], eu); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 40.0), "entrei na sala do mal-intencionado"); j = main.jogo; if not j: return
	f.manda("_cheguei", [], eu); await seg(0.4); var din := int(pf.d.dinheiro); var al: RefCounted = j.fauna.todos[3]; var o: Vector3 = j.eu.global_position; var g: Transform3D = j.lugares.sites[0].garagem
	for q: Array in MENSAGENS:
		for v: Variant in RUINS: var x := []; x.resize(int(q[1])); x.fill(v); f.manda(q[0], x, eu); f.manda(q[0], x + [v], eu)
	await seg(0.6); sem_erro("anfitrião falso, valores ruins")
	f.manda("veiculo_novo", [11, "jipe", 1, g], eu); await seg(0.3)
	var fe := {"o": {"coracao": 1}, "mun": "3006_sp", "dist": 50.0, "quem": eu}; var bons_m := [["bicho_evento", [[al.id, al.ger, 0, false, al.pos, 0.0, 0.1, 1.0, eu, "walk", [fe], {eu: 1.0}]]], ["colheita", [{"id": 3, "f": al.f.duplicate(), "fe": [fe], "seg": 1.0, "dono": eu, "quem": 1, "danos": {eu: 1.0}, "p": al.pos, "lados": "dieL"}]], ["veiculo", [[11, g.origin, Quaternion.IDENTITY, Vector3.ZERO, 0.0, 0.0, 0.0, false, false]]], ["_mundo", [[[al.id, al.ger, 0, false, al.pos, 0.0, 0.1, 1.0, eu, "walk", [fe], {eu: 1.0}]], [[12, "jipe", 1, g, {0: 1}]], [{"t": "barraca", "x": o.x, "z": o.z, "a": 0.0}], PackedByteArray()]]]
	for q: Array in bons_m:
		for alvo: Array in dentro(q[1]): for v: Variant in RUINS: f.manda(q[0], troca(q[1], alvo, v), eu)
	for q: Array in [["golpe", [NAN, o, "lobo"]], ["golpe", [1.0, o, "nada"]], ["tempo", [NAN, "limpo", 0.0]], ["tempo", [9.0, "limpo", NAN]], ["pulou", [NAN, NAN, "limpo"]], ["pulou", [-900.0, 1e300, "x"]], ["banco", [11, 99, eu]], ["banco", [11, -9, eu]], ["banco", [11, 0, 424242]], ["desvira", [999]], ["fala_sistema", ["q".repeat(300000)]], ["_lista", [{1: NAN, eu: [], NAN: {}}]], ["bichos", [PackedByteArray([3, 0, 0, 0, 0, 0, 0xff, 0, 0, 0])]]]: f.manda(q[0], q[1], eu)
	await seg(1.5); sem_erro("anfitrião falso, um valor ruim no meio de bons"); ok(int(pf.d.dinheiro) >= din, "o dinheiro caiu de %d para %d" % [din, int(pf.d.dinheiro)]); ok(is_finite(float(pf.d.dinheiro)) and is_finite(float(pf.d.xp)) and int(pf.d.xp) >= 0, "dinheiro ou experiência sem valor"); ok(is_finite(j.ceu.hora) and is_finite(j.ceu.vento_dir) and is_finite(j.eu.saude), "hora, vento ou saúde sem valor"); ok(falas.all(func(s: Array) -> bool: return str(s[1]).length() <= 140), "texto enorme na conversa"); ok(j.veiculos.size() <= 40, "veículos demais")
	var x0: Vector3 = j.eu.global_position; j.telas.fechar(); if j.eu.veic: j.sair_veiculo()
	Input.action_press("frente"); await seg(1.0); Input.action_release("frente"); ok(j.eu.global_position.is_finite() and j.eu.global_position.distance_to(x0) > 0.5, "ainda ando (%.1f m)" % j.eu.global_position.distance_to(x0))
	for m in 20:
		for k in 60: f.manda("bicho_evento", bons_m[0][1], eu); f.manda("fala_sistema", ["oi"], eu)
		await passo()
	await seg(0.5); sem_erro("anfitrião falso, enxurrada"); f.fecha(); ok(await ate(func() -> bool: return main.telas.aberta == "mensagem" and main.jogo == null, 15.0), "volto ao menu (%s)" % main.telas.aberta); sem_erro("volta ao menu")

## Caminhos até cada valor de dentro de uma mensagem: [0], [0, "f", "peso"]...
static func dentro(v: Variant, c := []) -> Array:
	var l := []; if not c.is_empty(): l.append(c)
	if v is Array: for k in v.size(): l.append_array(dentro(v[k], c + [k]))
	elif v is Dictionary: for k: Variant in v: l.append_array(dentro(v[k], c + [k]))
	return l
static func troca(v: Array, c: Array, novo: Variant) -> Array:
	var r := v.duplicate(true); var q: Variant = r
	for k in c.size() - 1: q = q[c[k]]
	q[c[-1]] = novo; return r
