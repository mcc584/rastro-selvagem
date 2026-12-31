extends "intruso.gd"
## Sala cheia: quem bate lê na hora que não cabe mais ninguém e volta ao menu, sem incomodar quem está dentro; quando alguém sai, o próximo entra.
## Este processo é o anfitrião, com a sala aberta por Rede.hospedar. Os sete amigos e os estranhos são conexões sem jogo (Fio, de intruso.gd). Quem bate é
## outro jogo de verdade, parado no menu, direto e por atraso.py, que imita a internet. Precisa falhar no rede.gd da 1.1.2.
## Partida misturada, à mão: --outro=pasta faz rodarem o jogo de lá quem bate e mais um amigo, que entra na sala com mapa e tudo.
const VEZES := 10
const LOGO := 2000                    # ms até ler o recado; pela internet imitada, o dobro
const VOLTA := 21000                  # ms até a vaga de quem não responde servir para outra pessoa
var mapa := ""
var gente := []                       # as conexões de dentro da sala
var maior := 0                        # o máximo de jogadores que a sala já teve
var ordem := 0

func roda() -> void:
	pf = root.get_node("Perfil"); R = root.get_node("Rede"); mapa = arg("mapa", "savana"); D = OS.get_temp_dir().path_join("rastro_lotada_%s/" % mapa); OS.add_logger(ouve); R.falou.connect(func(n: String, t: String) -> void: falas.append([n, t]))
	if arg("papel", "") == "bate": await bate(); return
	if arg("papel", "") == "amigo": await amigo(); return
	DirAccess.make_dir_recursive_absolute(D); for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + f)
	porta = 24800 + 2 * maxi(MAPAS.find(mapa), 0) + 1; var aqui := ProjectSettings.globalize_path("res://"); var meio := OS.create_process("timeout", ["200", "python3", aqui.path_join("tools/testes/atraso.py"), "--ouve", str(porta), "--anfitriao", str(R.PORTA), "--ida-volta", "140", "--varia", "30", "--perde", "2"]); var pids := [outro_jogo("bate")]
	if await abre(mapa, 9.0): await dono(pids)
	else: ok(false, "o mapa não abriu")
	OS.execute("kill", [str(meio)])      # o timeout passa o recado adiante; OS.kill deixaria o atraso.py sozinho
	for p: int in pids: if OS.is_process_running(p): OS.kill(p)

func outro_jogo(papel: String) -> int:
	var pasta := arg("outro", ProjectSettings.globalize_path("res://")); return OS.create_process(OS.get_executable_path(), ["--headless", "--path", pasta, "-s", pasta.path_join("tools/testes/lotada.gd"), "--", "--janela", "--teste", "--perfil=ci_lotada_%s_%s" % [mapa, papel], "--papel=" + papel, "--mapa=" + mapa])

# ------------------------------------------------------------------ conexões sem jogo
## Conecta e, se fala, se apresenta na mesma hora, como o jogo faz. Congelada, não confirma mais nada: é um jogo travado, ou a internet que caiu.
func fio(n: String, fala := true, congela := false) -> Fio:
	var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", R.PORTA); var f := Fio.new(self, n, p); var onde := f.no.get_parent().get_path()
	f.m.connected_to_server.connect(func() -> void:
		if fala: f.manda("_oi", [1, {"nome": n, "roupa": {}, "nivel": 1, "ping": 0}])
		else: p.host.flush()
		if congela: set_multiplayer.call_deferred(null, onde))
	return f
## Fecha o jogo antes de a conexão terminar.
func desiste() -> void: var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", R.PORTA); p.poll(); p.close()
func entrou(f: Fio) -> bool: return f.veio.has("_sala")
func barrado(f: Fio) -> bool: return cheia(str(f.veio.get("_recusa", [""])[0]))
func chega(n: String) -> void:
	var f := fio(n); ok(await ate(entrou.bind(f), 5.0), "%s entrou" % n); for i: int in f.m.get_peers(): f.manda("_cheguei", [], i)
	gente.append(f)
func sai(f: Fio) -> void: var n: int = R.jogadores.size(); f.fecha(); await ate(func() -> bool: return R.jogadores.size() < n, 5.0)
## No anfitrião, só as sete conexões de quem joga, contando as que o motor ainda está desligando.
func so_sete() -> bool: return R.multiplayer.multiplayer_peer.host.get_peers().size() == 7 and R.multiplayer.get_peers().size() == 7
static func cheia(t: String) -> bool: return "sala está cheia" in t and t.length() <= 200

# ------------------------------------------------------------------ o anfitrião
## A porta da sala é sempre a mesma: se outro teste está com ela, espera, como saida.gd.
func porta_livre() -> bool: var u := PacketPeerUDP.new(); var l := u.bind(R.PORTA) == OK; u.close(); return l
func abre_sala() -> void:
	var t0 := Time.get_ticks_msec(); while not porta_livre() and Time.get_ticks_msec() - t0 < 120000: OS.delay_msec(randi_range(80, 160)); await process_frame
	var e: String = R.hospedar(mapa, j.semente); ok(e == "", "abre a sala %s" % e)

## Manda o outro jogo bater n vezes nesta porta. Volta, de cada vez, [ms, o que a pessoa leu]; ele para na primeira que passa de 5 s.
func batidas(onde: int, n: int) -> Array:
	ordem += 1; marca("ordem%d" % ordem, "%d,%d" % [onde, n]); var r: Variant = JSON.parse_string(await aguarda("leu%d" % ordem, 60.0)); return r if r is Array else []
func confere(l: Array, n: int, limite: int, onde: String) -> void:
	var bom := l.filter(func(q: Array) -> bool: return cheia(q[1]) and q[0] <= limite).size(); var pior := 0; for q: Array in l: pior = maxi(pior, int(q[0]))
	print("%s: leram que a sala está cheia em %d de %d batidas, a mais demorada em %d ms: \"%s\"" % [onde, bom, l.size(), pior, l[-1][1] if l else ""]); ok(bom == n, "%s: %d de %d leram que a sala está cheia em até %d ms" % [onde, bom, n, limite])

func dono(pids: Array) -> void:
	await abre_sala(); R.mudou.connect(func() -> void: maior = maxi(maior, R.jogadores.size())); var mista := arg("outro", "") != ""
	if not R.online: return
	if mista: pids.append(outro_jogo("amigo")); ok(await ate(func() -> bool: return j.bonecos.size() == 1, 40.0), "o amigo da outra versão entrou")
	for k in 6 if mista else 7: await chega("Amigo %d" % k)
	await seg(0.4); ok(R.jogadores.size() == 8 and j.bonecos.size() == 7, "sala cheia: %d jogadores, %d no mapa" % [R.jogadores.size(), j.bonecos.size()]); await aguarda("pronto"); if mista: await aguarda("dentro")
	await batem(); marca("chega")
	if mista: var a := await aguarda("amigo_fim"); ok(a.contains(" 0 errados"), "o amigo de dentro teve erro: " + a); await ate(func() -> bool: return R.jogadores.size() == 7, 5.0); await chega("Amigo 6")
	for vez in 2: await dupla(vez)
	await correria()
	for f: Fio in gente: f.veio.clear()
	R.falar("ainda somos oito"); await seg(0.3); ok(gente.all(func(f: Fio) -> bool: return f.veio.get("_fala", [""])[0] == "ainda somos oito"), "alguém de dentro deixou de ouvir o anfitrião"); ok(maior == 8, "a sala chegou a ter %d jogadores" % maior)
	# os sete saem no mesmo instante: ninguém fica na lista e nada é mandado a quem já foi
	var antes: int = ouve.n; var ficam: int = R.jogadores.size() - gente.size(); for f: Fio in gente: f.fecha()
	ok(await ate(func() -> bool: return R.jogadores.size() == ficam, 5.0), "os sete saíram e a lista tem %d" % R.jogadores.size()); await seg(0.3); ok(ouve.n == antes, "os sete saíram juntos: %d erros no registro" % (ouve.n - antes))
	# quem bate com a sala fechando fica sabendo
	R.sair(); var tarde := await batidas(R.PORTA, 1); print("com a sala fechando, a pessoa leu em %d ms: \"%s\"" % (tarde[-1] if tarde else [-1, ""])); ok(tarde and "encerrou" in tarde[-1][1] and "Não deu para entrar" in tarde[-1][1], "quem bate com a sala fechando não fica sabendo")
	ordem += 1; marca("ordem%d" % ordem, "fim"); var fim := await aguarda("bate_fim"); ok(fim.contains(" 0 errados"), "o jogo que bate teve erro: " + fim); sem_erro("fim"); await ate(func() -> bool: return not OS.is_process_running(pids[0]), 6.0)

## Sala cheia: a nona pessoa bate direto e pela internet imitada; depois dez batem juntas; por fim, com a porta tomada por quem não responde. Quem está dentro
## não fica sabendo de nada.
func batem() -> void:
	sem_erro("encher a sala"); falas.clear(); for f: Fio in gente: f.veio.clear()
	confere(await batidas(R.PORTA, VEZES), VEZES, LOGO, "direto"); confere(await batidas(porta, VEZES), VEZES, LOGO * 2, "internet de 140 ms com 2% de perda")
	var t0 := Time.get_ticks_msec(); var l := []; for k in VEZES: l.append(fio("Junto %d" % k))
	await ate(func() -> bool: return l.all(barrado), LOGO * 0.002); print("%d batidas no mesmo instante: %d leram o recado, em %d ms" % [VEZES, l.filter(barrado).size(), Time.get_ticks_msec() - t0]); ok(l.all(barrado), "dez batidas no mesmo instante: %d leram o recado" % l.filter(barrado).size()); for f: Fio in l: f.fecha()
	await ate(so_sete, 4.0); desiste(); desiste(); l = [fio("Travado 1", true, true), fio("Travado 2", true, true), fio("Calado 1", false), fio("Calado 2", false)]; await seg(0.2); t0 = Time.get_ticks_msec(); var leu := []
	while Time.get_ticks_msec() - t0 < VOLTA and not (leu and cheia(leu[-1][1])): leu = await batidas(R.PORTA, 1)
	print("porta tomada por seis que não respondem: a pessoa levou %d ms e leu \"%s\"" % [Time.get_ticks_msec() - t0, leu[-1][1] if leu else ""]); ok(leu and cheia(leu[-1][1]) and Time.get_ticks_msec() - t0 < VOLTA, "quem não responde cala a porta")
	ok(await ate(so_sete, 4.0), "quem foi barrado continua ligado: %d conexões" % R.multiplayer.multiplayer_peer.host.get_peers().size()); confere(await batidas(R.PORTA, 1), 1, LOGO, "depois delas"); for f: Fio in l: f.fecha()
	for f: Fio in gente: ok(f.ligado() and f.m.get_peers().size() == 7 and not ["_lista", "fala_sistema", "_recusa", "_sala"].any(func(k: String) -> bool: return f.veio.has(k)), "%s soube de quem ficou de fora: %s" % [f.no.get_parent().name, f.veio.keys()])
	ok(falas.is_empty() and R.jogadores.size() == 8 and j.bonecos.size() == 7, "a sala do anfitrião mudou: %d jogadores, %d no mapa, avisos %s" % [R.jogadores.size(), j.bonecos.size(), falas]); sem_erro("sala cheia")

## Alguém sai e duas pessoas batem no mesmo instante: uma entra, a outra lê o recado e é desligada.
func dupla(vez: int) -> void:
	await sai(gente.pop_front()); ok(R.jogadores.size() == 7, "a vaga abriu"); var l := [fio("Dupla %d a" % vez), fio("Dupla %d b" % vez)]; await ate(func() -> bool: return l.all(func(f: Fio) -> bool: return entrou(f) or barrado(f)), 5.0)
	var foi := l.filter(entrou); var nao := l.filter(barrado); ok(foi.size() == 1 and nao.size() == 1 and R.jogadores.size() == 8, "duas na última vaga: %d entraram, %d leram o recado, %d na sala" % [foi.size(), nao.size(), R.jogadores.size()])
	ok(await ate(func() -> bool: return nao.all(func(f: Fio) -> bool: return not f.ligado()), 3.0), "quem não coube continua ligado"); for f: Fio in nao: f.fecha()
	gente.append_array(foi)

## Uma vaga abre e seis estranhos correm para a porta sem dizer nada, metade deles travada. O amigo que bate em seguida entra.
func correria() -> void:
	await sai(gente.pop_front()); var l := []; for k in 6: l.append(fio("Estranho %d" % k, false, k % 2 == 0))
	await seg(0.1); var q := await batidas(R.PORTA, 1); print("seis estranhos na porta e uma vaga: o amigo levou %d ms e leu \"%s\"" % (q[-1] if q else [-1, ""])); ok(q and q[-1][1] == "entrou" and R.jogadores.size() == 8, "os estranhos tomaram a vez do amigo"); for f: Fio in l: f.fecha()

# ------------------------------------------------------------------ o jogo que bate
func bate() -> void:
	root.get_node("Cfg").nome = "Nona"; var leu := [""]; R.falhou.connect(func(t: String) -> void: leu[0] = t); R.caiu.connect(func(t: String) -> void: leu[0] = "caiu: " + t); var k := 1
	for c: Dictionary in R.sala_achada.get_connections(): R.sala_achada.disconnect(c.callable)      # quem consegue entrar não precisa abrir o mapa aqui
	R.sala_achada.connect(func(_s: Dictionary) -> void: leu[0] = "entrou"); main.telas.abrir("amigos"); await seg(0.3); marca("pronto")
	while true:
		var o := (await aguarda("ordem%d" % k, 150.0)).split(","); var l := []
		if o.size() < 2: break
		for n in int(o[1]):
			leu[0] = ""; var t0 := Time.get_ticks_msec(); var e: String = R.entrar("127.0.0.1:" + o[0]); ok(e == "", e); await ate(func() -> bool: return leu[0] != "", 12.0); l.append([Time.get_ticks_msec() - t0, leu[0]]); await passo(); await passo()
			if leu[0] != "entrou": ok(not R.online and main.jogo == null and not main._ocupado and (main.telas.aberta == "mensagem" if leu[0].begins_with("caiu") else main.telas.aberta == "amigos" and main.telas._nota.text == leu[0]), "não voltou ao menu com o recado: tela %s, \"%s\"" % [main.telas.aberta, main.telas._nota.text])
			if l[-1][0] > 5000: break
		marca("leu%d" % k, JSON.stringify(l)); k += 1
	R.sair(); await seg(0.3); sem_erro("o jogo que bate"); marca("bate_fim", "%d certos, %d errados" % [bons, ruins])

# ------------------------------------------------------------------ um amigo de verdade, da outra versão, dentro da sala
func amigo() -> void:
	root.get_node("Cfg").nome = "Bia"; ok(R.entrar("127.0.0.1") == "", "entrar"); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 40.0), "amigo no mapa"); j = main.jogo; if not j: return
	ok(await ate(func() -> bool: return j.bonecos.size() == 7, 20.0), "vejo %d de 7 amigos" % j.bonecos.size()); await seg(0.5); falas.clear(); marca("dentro"); var vi := {}
	while not FileAccess.file_exists(D + "chega"): vi["%d amigos no mapa, %d na lista" % [j.bonecos.size(), R.jogadores.size()]] = true; await passo()
	print("o amigo de dentro viu o tempo todo: ", vi.keys(), ", avisos: ", falas); ok(vi.keys() == ["7 amigos no mapa, 8 na lista"] and falas.is_empty(), "o amigo de dentro viu a sala mudar"); sem_erro("o amigo de dentro")
	main.terminar(); await ate(func() -> bool: return main.telas.aberta == "inicio", 15.0); marca("amigo_fim", "%d certos, %d errados" % [bons, ruins])
