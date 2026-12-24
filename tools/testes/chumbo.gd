extends "intruso.gd"
## chumbo fino em bicho grande: 12 tiros em 6 s a 7 m, do anfitrião e depois do amigo, sem entupir a rede; e a colheita paga o mesmo de sempre.
## Quem entra e sai ganha outro número: 200 números no mesmo animal não podem encher as listas, travar o jogo nem tirar o pagamento de quem ficou.
## Dois jogos de verdade na mesma máquina. Precisa falhar na 1.1.1 e na primeira entrega da T-0010 (sem teto de números). Partida misturada: --outro=pasta faz o amigo rodar o jogo de lá.
const AVISOS := 6                     # por segundo, do mesmo animal
const MAIOR := 16 * 1024              # bytes de um aviso
const GASTO := 100 * 1024             # bytes por segundo, para cada amigo
const ESPERA := 0.3                   # s até o veículo aparecer, e até a morte ser vista
const HEMO := 0.00001
const CASOS := ["200 números", "saiu quem mais feriu", "saíram dois que juntos feriram mais"]
var al: RefCounted
var lugar := Vector3.INF
var avisos := []                      # [hora, bytes, animal]
var am := 0

func roda() -> void:
	pf = root.get_node("Perfil"); R = root.get_node("Rede"); var m := arg("mapa", "savana"); porta = 24780 + maxi(MAPAS.find(m), 0); D = OS.get_temp_dir().path_join("rastro_chumbo_%s/" % m); OS.add_logger(ouve)
	if arg("papel", "") == "amigo": await amigo(); return
	DirAccess.make_dir_recursive_absolute(D); for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + f)
	await anfitriao(m)

func passo() -> void:
	await super()
	if j and is_instance_valid(j) and j.eu: j.eu.saude = 100.0
	if al and lugar.is_finite() and j.chefe: al.pos = lugar; al.yaw = 0.0; al.rumo = 0.0; al.vel = 0.0; al.quer_vel = 0.0; al.est = 0; al.t_pensa = 9.0; al.sangue = float(al.e.vida)      # parado e vivo, aguentando todos os tiros

## Só a caçada paga: sem missão, contrato, conquista nem subida de nível no meio da conta.
func so_caca() -> void:
	var b: String = j.bioma; pf.d.nivel = pf.NIVEL_MAX; pf.d.xp = 0; pf.d.contratos = []; pf.mapa(b).fase = 99; pf.d.conquistas = load("res://scripts/conquistas.gd").L.keys()

func atira() -> void:
	for k in 12:
		var t0 := Time.get_ticks_msec(); var o: Vector3 = j.eu.cam.global_position; var d: Vector3 = (al.centro() - o).normalized(); j.bal.disparar(o, d, "12_chumbo", R.id(), true, 0.0, k + 1, 1.0); j.rede_tiro(o, d, "12_chumbo", "taquari", k + 1, 1.0, 0.0, false)
		while Time.get_ticks_msec() - t0 < 500: await passo()

# ------------------------------------------------------------------ anfitrião
func anfitriao(m: String) -> void:
	if not await abre(m, 9.0): ok(false, "mapa não abriu"); return
	var p := ENetMultiplayerPeer.new(); ok(p.create_server(porta, 7) == OK, "abrir a sala na porta %d" % porta); root.multiplayer.multiplayer_peer = p; R.online = true; R.jogadores = {1: R._eu()}; R.sala = {"bioma": m, "semente": j.semente}; R._chegaram[1] = true; so_caca()
	var pasta := arg("outro", ProjectSettings.globalize_path("res://")); var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", pasta, "-s", pasta.path_join("tools/testes/chumbo.gd"), "--", "--janela", "--teste", "--perfil=ci_chumbo_%s_amigo" % m, "--papel=amigo", "--mapa=" + m])
	if await ate(func() -> bool: return j.bonecos.size() == 1 and FileAccess.file_exists(D + "pronto"), 40.0): await medir(p); await colheitas()
	else: ok(false, "o amigo não entrou")
	marca("acabou"); await ate(func() -> bool: return FileAccess.file_exists(D + "amigo_fim"), 10.0); var f := FileAccess.get_file_as_string(D + "amigo_fim"); print("amigo: ", f); ok(f.contains(" 0 errados"), "o amigo teve erro"); await ate(func() -> bool: return not OS.is_process_running(pid), 6.0)
	if OS.is_process_running(pid): OS.kill(pid)
	sem_erro("anfitrião"); R.sair()

func medir(p: ENetMultiplayerPeer) -> void:
	am = j.bonecos.keys()[0]
	var alvos: Array = j.fauna.todos.filter(func(b: RefCounted) -> bool: return j.land.depth(b.pos.x, b.pos.z) < 0.05 and j.land.slope(b.pos.x, b.pos.z) < 0.25); alvos.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.id < b.id if a.e.cl == b.e.cl else int(a.e.cl) > int(b.e.cl))      # na savana, búfalos
	var onde: Vector3 = alvos[0].pos; for b: RefCounted in j.fauna.bandos[alvos[0].bando].m: b.pos += Vector3(0, 0, 250)
	print("alvo: ", alvos[0].f.sp, " e ", alvos[1].f.sp, ", classe ", alvos[0].e.cl); j.fauna.mudou.connect(func(b: RefCounted) -> void: avisos.append([Time.get_ticks_msec(), var_to_bytes(j.fauna.evento(b)).size(), b.id]))
	j.eu.colocar(Transform3D(Basis.IDENTITY, onde + Vector3(7, 0, 0)))
	for quem: String in ["anfitrião", "amigo"]:
		var eu_atiro := quem == "anfitrião"; var fase := 1 if eu_atiro else 2
		if al: al.pos += Vector3(0, 0, 250)
		al = alvos[fase - 1]; lugar = onde; marca("alvo%d" % fase, "%d,%f,%f,%f" % [al.id, onde.x, onde.y, onde.z]); await aguarda("perto%d" % fase); await ate(func() -> bool: return al.no != null, 5.0); await seg(0.5); var antes: int = al.feridas.size(); var h0: float = al.hemo; avisos.clear(); p.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); var t0 := Time.get_ticks_msec()
		if eu_atiro: await atira(); marca("pede1")
		else: marca("atira2")
		var v := float(await aguarda("veio%d" % fase, 40.0)); await seg(0.5); var fio: int = p.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA); var dur := (Time.get_ticks_msec() - t0) / 1000.0
		var l := avisos.filter(func(q: Array) -> bool: return q[2] == al.id); var pior := 0; var maior := 0; var tot := 0; var bps := 0
		for q: Array in l:
			var n := 0; var by := 0
			for w: Array in l: if w[0] >= q[0] and w[0] < q[0] + 1000: n += 1; by += w[1]
			pior = maxi(pior, n); bps = maxi(bps, by); maior = maxi(maior, q[1]); tot += q[1]
		print("%s atirando: %d avisos, até %d por segundo, o maior com %d bytes, até %.1f KB/s (%.1f KB ao todo); tudo o que saiu pela rede %.1f KB/s em %.1f s; feridas %d -> %d; veículo em %.3f s" % [quem, l.size(), pior, maior, bps / 1024.0, tot / 1024.0, fio / 1024.0 / dur, dur, antes, al.feridas.size(), v])
		ok(al.hemo > h0 and l.size() >= 6, "%s: os tiros não acertaram" % quem); ok(pior <= AVISOS, "%s: %d avisos em um segundo" % [quem, pior]); ok(maior <= MAIOR, "%s: aviso de %d bytes" % [quem, maior]); ok(bps <= GASTO and fio / dur <= GASTO, "%s: %d KB/s de avisos, %d KB/s ao todo" % [quem, bps / 1024, fio / dur / 1024]); ok(v >= 0.0 and v <= ESPERA, "%s: o veículo levou %.2f s" % [quem, v])
		# o último aviso não pode faltar: o amigo termina sabendo o mesmo que o anfitrião
		marca("diz%d" % fase); var d := (await aguarda("disse%d" % fase, 20.0)).split(","); var meu := conta(al)
		ok(d.size() == 4 and absf(float(d[0]) - meu[0]) < meu[0] * 0.02 and absf(float(d[1]) - meu[1]) < 0.0001 and absf(float(d[2]) - meu[2]) < 0.0001 and d[3] == meu[3], "%s: o amigo sabe %s, o anfitrião %s" % [quem, d, meu])

## Sangramento, dano de cada um e o órgão que o sangue no chão mostra.
func conta(b: RefCounted) -> Array: return [b.hemo, float(b.danos.get(1, 0.0)), float(b.danos.get(am if j.chefe else R.id(), 0.0)), j.rastro.melhor_orgao(b)]

# ------------------------------------------------------------------ colheita
## Ferida k de n: a mais longe, a do órgão e a de outra munição vêm no meio, onde somar bagos poderia perder alguma coisa.
func ferida(k: int, n: int) -> Array: return [{"pulmao": 1} if k == int(n * 0.8) else {}, "243_sp" if n >= 6 and k == n / 2 else "12_chumbo", 180.0 if k == int(n * 0.7) else 20.0 + k % 9]
func rodadas() -> Array:
	var l := []; for n: int in [1, 2, 6, 120, 650]: for modo: String in ["anfitrião", "amigo", "os dois"]: if n > 1 or modo != "os dois": l.append([n, modo])
	for caso: String in CASOS: l.append([6, "os dois", caso])
	return l
func nome(q: Array) -> String: return q[1] if q.size() < 3 else "%s, %s" % [q[1], q[2]]
## Quantas são do amigo; ele atira primeiro.
func do_amigo(q: Array) -> int: return 0 if q[1] == "anfitrião" else (q[0] if q[1] == "amigo" else q[0] / 2)

func colheitas() -> void:
	al = null; var livres: Array = j.fauna.todos.filter(func(b: RefCounted) -> bool: return not b.morto() and not b.sumido and not b.ferido()); var i := 0
	for q: Array in rodadas():
		var b: RefCounted = livres[i] if q.size() < 3 else livres.filter(func(x: RefCounted) -> bool: return int(x.e.peri) == 0 and not x.morto() and not x.ferido())[0]; var n: int = q[0]; var a := do_amigo(q); b.pos = lugar; b.vel = 0.0; b.t_pensa = 9.0; b.sangue = float(b.e.vida); so_caca(); var din := int(pf.d.dinheiro); marca("r%d" % i, str(b.id)); await aguarda("f%d" % i)
		if not await ate(func() -> bool: return b.morto() if a == n else float(b.danos.get(am, 0.0)) >= HEMO * a * 0.99, 10.0): ok(false, "os ferimentos do amigo não chegaram"); return
		var de_fora := []; if q.size() > 2: al = b; de_fora = await outros(q[2], b); al = null; b.pos = lugar
		for k in range(a, n): var w := ferida(k, n); j.fauna.ferir(b, {"orgaos": w[0], "hemo": HEMO, "morte": k == n - 1}, w[1], 1, j.eu.global_position, w[2])
		var t := Time.get_unix_time_from_system(); ok(b.morto(), "não morreu"); var guardou: int = b.feridas.size(); marca("m%d" % i)
		if q[1] == "amigo": await aguarda("viu%d" % i); j._colher(b)      # quem não atirou recolhe: assim os dois recebem
		var g := (await aguarda("g%d" % i, 15.0)).split(","); await seg(0.1); j.telas.fechar(); if g.size() != 3: return
		var todas := []; for k in n: var w := ferida(k, n); todas.append({"o": w[0], "mun": w[1], "dist": w[2], "quem": am if k < a else 1})
		todas.append_array(de_fora); var fez := {am: HEMO * a + (1.0 if a == n else 0.0), 1: HEMO * (n - a) + (1.0 if a < n else 0.0)}; for w: Dictionary in de_fora: fez[w.quem] = float(fez.get(w.quem, 0.0)) + w.hemo
		var dono: int = fez.keys().reduce(func(x: int, y: int) -> int: return y if fez[y] > fez[x] else x)
		var ce: Dictionary = pf.contas(b.f, todas, 1.0, 1); var ca: Dictionary = pf.contas(b.f, todas, 1.0, am); var pe := 1.0 if dono == 1 else (0.4 if a < n else 0.15); var pa := 1.0 if dono == am else (0.4 if a > 0 else 0.15)
		var quero := [roundi(ce.valor * pe), roundi(ce.xp * pe), roundi(ca.valor * pa), roundi(ca.xp * pa)]; var veio := [int(pf.d.dinheiro) - din, int(pf.d.xp), int(g[0]), int(g[1])]; var atraso := float(g[2]) - t
		print("%d feridas, %s, %s %d: dinheiro e experiência do anfitrião %d e %d, do amigo %d e %d; guardadas %d; morte vista em %.3f s" % [n, nome(q), b.f.sp, b.id, veio[0], veio[1], veio[2], veio[3], guardou, atraso]); ok(veio == quero, "%d feridas, %s: pagou %s, o certo é %s" % [n, nome(q), veio, quero]); ok(atraso <= ESPERA, "%d feridas, %s: a morte levou %.2f s para aparecer" % [n, nome(q), atraso]); i += 1

## Ferimentos de quem não está mais na sala. Os 200 números vêm sem passar pela rede: o teto vale mesmo que ninguém avise a saída. Nos outros casos, alguém entra, fere e sai.
func outros(caso: String, b: RefCounted) -> Array:
	var l := []; var munas: Array = load("res://scripts/armas.gd").MUN.keys()
	if caso == "200 números":
		var pior := 0; var maior := 0; var recusou := 0; var t0 := Time.get_ticks_msec()
		for i in 200:
			if Time.get_ticks_msec() - t0 > 10000: ok(false, "200 números: em 10 s só couberam %d" % i); break
			var t := Time.get_ticks_usec()
			for m: String in munas: l.append({"o": {}, "mun": m, "dist": 50.0, "quem": 1000000 + i, "hemo": HEMO}); j.fauna.ferir(b, {"orgaos": {}, "hemo": HEMO, "morte": false}, m, 1000000 + i, j.eu.global_position, 50.0)
			var e: Array = j.fauna.evento(b); pior = maxi(pior, Time.get_ticks_usec() - t); maior = maxi(maior, var_to_bytes([e]).size()); recusou += 1 if R._evento(e).is_empty() else 0; if i % 20 == 0: await passo()
		print("200 números com %d munições: %d feridas, %d danos, maior aviso %d bytes, %d avisos recusados, pior número %.1f ms" % [munas.size(), b.feridas.size(), b.danos.size(), maior, recusou, pior / 1000.0])
		ok(b.feridas.size() <= 400 and b.danos.size() <= 64, "200 números: %d feridas e %d danos guardados" % [b.feridas.size(), b.danos.size()]); ok(maior <= MAIOR, "200 números: aviso de %d bytes" % maior); ok(recusou == 0, "200 números: o amigo recusaria %d avisos" % recusou); ok(pior < 50000, "200 números: um número levou %d ms" % (pior / 1000)); ok(b.danos.has(am), "200 números: esqueceu o amigo, que está na sala")
		return l
	for f: Array in ([[0.6, 0.6]] if caso == "saiu quem mais feriu" else [[0.9], [0.9]]):
		var e := ENetMultiplayerPeer.new(); e.create_client("127.0.0.1", porta); var x := Fio.new(self, "passageiro", e); await ate(func() -> bool: return x.ligado(), 5.0); x.manda("_oi", [1, {"nome": "Passageiro"}]); x.manda("_cheguei", []); var i: int = x.m.get_unique_id(); var o := PackedByteArray(); o.resize(32); o.encode_float(0, lugar.x); o.encode_float(4, lugar.y); o.encode_float(8, lugar.z)
		await ate(func() -> bool: x.manda("eu_estou", [o]); return R._onde.has(i), 5.0)
		for h: float in f: l.append({"o": {"figado": 1}, "mun": "44_sp", "dist": 90.0, "quem": i, "hemo": h}); x.manda("feriu", [b.id, b.ger, {"orgaos": {"figado": 1}, "hemo": h, "morte": false}, "44_sp", 90.0, lugar])
		ok(await ate(func() -> bool: return float(b.danos.get(i, 0.0)) > 0.89, 5.0), "%s: a ferida de quem ia sair não chegou" % caso); x.fecha(); ok(await ate(func() -> bool: return not R.jogadores.has(i), 5.0), "%s: ele não saiu" % caso)
	# e a limpeza no meio da conta: gente nova suficiente para juntar os que saíram, cada um com menos que o anfitrião
	for i in 12: l.append({"o": {}, "mun": "12_chumbo", "dist": 5.0, "quem": 2000000 + i, "hemo": 0.95}); j.fauna.ferir(b, {"orgaos": {}, "hemo": 0.95, "morte": false}, "12_chumbo", 2000000 + i, j.eu.global_position, 5.0)
	return l

# ------------------------------------------------------------------ o amigo de verdade
func amigo() -> void:
	root.get_node("Cfg").nome = "Bia"; pf.d = pf.novo(); ok(R.entrar("127.0.0.1:%d" % porta) == "", "entrar"); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 40.0), "amigo no mapa"); j = main.jogo; if not j: return
	await seg(0.5); marca("pronto"); await _amigo(); marca("amigo_fim", "%d certos, %d errados" % [bons, ruins])

func _amigo() -> void:
	for fase: int in [1, 2]:
		var a := (await aguarda("alvo%d" % fase, 40.0)).split(","); if a.size() != 4: return
		al = j.fauna.todos[int(a[0])]; lugar = Vector3(float(a[1]), float(a[2]), float(a[3])); if fase == 1: j.eu.colocar(Transform3D(Basis.IDENTITY, lugar + Vector3(-7, 0, 0)))
		ok(await ate(func() -> bool: return al.no != null and al.pos.distance_to(lugar) < 1.0, 15.0), "vejo o alvo no lugar"); await seg(0.5); marca("perto%d" % fase)
		if fase == 1: await aguarda("pede1", 40.0)
		else: await aguarda("atira2"); await atira()
		marca("veio%d" % fase, str(await pede("jipe" if fase == 1 else "quadriciclo"))); await aguarda("diz%d" % fase); marca("disse%d" % fase, ",".join(conta(al)))
	var i := 0
	for q: Array in rodadas():
		var r := await aguarda("r%d" % i, 20.0); if r == "": return
		var b: RefCounted = j.fauna.todos[int(r)]; var n: int = q[0]; so_caca(); var din := int(pf.d.dinheiro)
		for k in do_amigo(q): var w := ferida(k, n); R.feriu.rpc_id(1, b.id, b.ger, {"orgaos": w[0], "hemo": HEMO, "morte": k == n - 1}, w[1], w[2], j.eu.global_position)
		marca("f%d" % i); ok(await ate(func() -> bool: return b.morto(), 15.0), "vi cair"); var t := Time.get_unix_time_from_system(); await aguarda("m%d" % i); marca("viu%d" % i)
		if q[1] != "amigo": j._colher(b)
		ok(await ate(func() -> bool: return int(pf.d.dinheiro) != din and b.sumido, 10.0), "%d feridas, %s: não recebi" % [n, q[1]]); await seg(0.1); j.telas.fechar(); marca("g%d" % i, "%d,%d,%f" % [int(pf.d.dinheiro) - din, int(pf.d.xp), t]); i += 1
	await aguarda("acabou"); sem_erro("amigo"); ok(int(R.recusadas.get(1, 0)) == 0, "mensagens do anfitrião recusadas: %d" % int(R.recusadas.get(1, 0)))

## Pede um veículo e conta quanto ele demora para aparecer aqui.
func pede(m: String) -> float:
	var n: int = R.id() * 10 % 2000000000 + 1; var t0 := Time.get_ticks_usec(); R.pede_veiculo.rpc_id(1, n, m, j.lugares.sites[0].garagem); return (Time.get_ticks_usec() - t0) / 1e6 if await ate(func() -> bool: return j.veiculos.has(n) and j.veiculos[n].modelo == m, 20.0) else -1.0
