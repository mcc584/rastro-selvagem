extends "intruso.gd"
## chumbo fino em bicho grande: 12 tiros em 6 s a 7 m, do anfitrião e depois do amigo, sem entupir a rede; e a colheita paga por disparo, não por bago.
## Quem entra e sai ganha outro número: 200 números no mesmo animal não podem encher as listas, travar o jogo nem tirar o pagamento de quem ficou.
## Dois jogos de verdade na mesma máquina. Precisa falhar na 1.1.1, na 1.1.2 (que cobra cada bago como um tiro) e na primeira entrega da T-0010 (sem teto de números).
## Partida misturada: --outro=pasta faz o amigo rodar o jogo de lá. Internet imitada: --via=porta faz o amigo entrar por atraso.py.
const AVISOS := 6                     # por segundo, do mesmo animal
const MAIOR := 16 * 1024              # bytes de um aviso
const GASTO := 100 * 1024             # bytes por segundo, para cada amigo
const ESPERA := 0.3                   # s até o veículo aparecer, e até a morte ser vista
const HEMO := 0.00001
const CASOS := ["200 números", "saiu quem mais feriu", "saíram dois que juntos feriram mais"]
## Disparos de verdade: [quem atira, quantos cada um, com quê, a quantos metros, há outro animal encostado no alvo]. A 110 m o chumbo fino voa mais de meio
## segundo, e o segundo disparo sai antes de o primeiro chegar.
const SALVAS := [["anfitrião", 1, "12_chumbao", 7, false], ["amigo", 1, "12_chumbao", 7, false], ["os dois", 1, "12_chumbo", 7, false], ["amigo", 2, "12_chumbao", 7, false], ["amigo", 3, "12_chumbo", 7, false], ["amigo", 1, "12_chumbo", 40, true], ["amigo", 2, "12_chumbo", 110, false]]
const SEMENTES := [462, 932, 70]      # as que põem mais bagos finos no miolo: de longe, cada disparo precisa acertar
const PENTE := 60                     # bagos em um cartucho de chumbo fino
var al: RefCounted
var al2: RefCounted                   # encostado no focinho do alvo
var lugar := Vector3.INF
var acertos := 0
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
	if al and lugar.is_finite() and j.chefe: segura(al, lugar); if al2: segura(al2, lugar + Vector3(0, 0, al.nariz - al2.tras + 0.4))

## Parado e vivo, aguentando todos os tiros.
func segura(b: RefCounted, p: Vector3) -> void: b.pos = j.land.at(p); b.yaw = 0.0; b.rumo = 0.0; b.vel = 0.0; b.quer_vel = 0.0; b.est = 0; b.t_pensa = 9.0; b.sangue = float(b.e.vida)

## Só a caçada paga: sem missão, contrato, conquista nem subida de nível no meio da conta.
func so_caca() -> void:
	var b: String = j.bioma; pf.d.nivel = pf.NIVEL_MAX; pf.d.xp = 0; pf.d.contratos = []; pf.mapa(b).fase = 99; pf.d.conquistas = load("res://scripts/conquistas.gd").L.keys()

func atira() -> void:
	for k in 12: var o: Vector3 = j.eu.cam.global_position; await dispara(o, (al.centro() - o).normalized(), "12_chumbo", k + 1, 500)

## Um disparo de espingarda e a espera até o próximo, em ms.
func dispara(o: Vector3, d: Vector3, mun: String, semente: int, ms: int) -> void:
	var t0 := Time.get_ticks_msec(); j.bal.disparar(o, d, mun, R.id(), true, 0.0, semente, 1.0); j.rede_tiro(o, d, mun, "taquari", semente, 1.0, 0.0, false)
	while Time.get_ticks_msec() - t0 < ms: await passo()

# ------------------------------------------------------------------ anfitrião
func anfitriao(m: String) -> void:
	if not await abre(m, 9.0): ok(false, "mapa não abriu"); return
	var p := PortaSala.new(); ok(p.create_server(porta, 7) == OK, "abrir a sala na porta %d" % porta); root.multiplayer.multiplayer_peer = p; R.online = true; R.jogadores = {1: R._eu()}; R.sala = {"bioma": m, "semente": j.semente}; R._chegaram[1] = true; so_caca()
	var pasta := arg("outro", ProjectSettings.globalize_path("res://")); var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", pasta, "-s", pasta.path_join("tools/testes/chumbo.gd"), "--", "--janela", "--teste", "--perfil=ci_chumbo_%s_amigo" % m, "--papel=amigo", "--mapa=" + m, "--via=" + arg("via", str(porta))])
	if await ate(func() -> bool: return j.bonecos.size() == 1 and FileAccess.file_exists(D + "pronto"), 40.0): await medir(p); await colheitas(); await salvas()
	else: ok(false, "o amigo não entrou")
	marca("acabou"); await ate(func() -> bool: return FileAccess.file_exists(D + "amigo_fim"), 10.0); var f := FileAccess.get_file_as_string(D + "amigo_fim"); print("amigo: ", f); ok(f.contains(" 0 errados"), "o amigo teve erro"); await ate(func() -> bool: return not OS.is_process_running(pid), 6.0)
	if OS.is_process_running(pid): OS.kill(pid)
	R._saiu(am); var l: Variant = j.fauna.get("disparos"); ok(l == null or l.is_empty(), "o amigo saiu e os tiros dele ficaram guardados: %s" % str(l)); sem_erro("anfitrião"); R.sair()

func medir(p: PortaSala) -> void:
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
		ok(al.hemo > h0 and l.size() >= 6, "%s: os tiros não acertaram" % quem); ok(al.feridas.size() - antes == 12, "%s: 12 disparos viraram %d tiros" % [quem, al.feridas.size() - antes]); ok(pior <= AVISOS, "%s: %d avisos em um segundo" % [quem, pior]); ok(maior <= MAIOR, "%s: aviso de %d bytes" % [quem, maior]); ok(bps <= GASTO and fio / dur <= GASTO, "%s: %d KB/s de avisos, %d KB/s ao todo" % [quem, bps / 1024, fio / dur / 1024]); ok(v >= 0.0 and v <= ESPERA, "%s: o veículo levou %.2f s" % [quem, v])
		# o último aviso não pode faltar: o amigo termina sabendo o mesmo que o anfitrião
		marca("diz%d" % fase); var d := (await aguarda("disse%d" % fase, 20.0)).split(","); var meu := conta(al)
		ok(d.size() == 4 and absf(float(d[0]) - meu[0]) < meu[0] * 0.02 and absf(float(d[1]) - meu[1]) < 0.0001 and absf(float(d[2]) - meu[2]) < 0.0001 and d[3] == meu[3], "%s: o amigo sabe %s, o anfitrião %s" % [quem, d, meu])

## Sangramento, dano de cada um e o órgão que o sangue no chão mostra.
func conta(b: RefCounted) -> Array: return [b.hemo, float(b.danos.get(1, 0.0)), float(b.danos.get(am if j.chefe else R.id(), 0.0)), j.rastro.melhor_orgao(b)]

# ------------------------------------------------------------------ colheita
## A última é a que mata: uma bala na cabeça, porque o anfitrião não aceita morte que a munição não causa.
## Ferida k de n: a mais longe, a do órgão e a de outra munição vêm no meio, onde somar bagos poderia perder alguma coisa. No fim, o disparo de onde ela veio:
## cada PENTE bagos são um cartucho, e cada bala é um disparo. As 650 são todas balas, para encher a lista até o teto. Tudo chega junto, então o bago
## mais longe para em 80 m: de 180 m ele levaria mais de um segundo, e nunca chegaria logo atrás do próprio tiro.
func ferida(k: int, n: int) -> Array: var fim := k == n - 1; var bala := n > 600 or fim or n >= 6 and k == n / 2; return [{"cerebro": 1} if fim else ({"pulmao": 1} if k == int(n * 0.8) else {}), "3006_sp" if fim else ("243_sp" if bala else "12_chumbo"), (180.0 if bala else 80.0) if k == int(n * 0.7) else 20.0 + k % 9, 1000 + k if bala else 1 + k / PENTE]

## A lista que a colheita tem de receber: uma ferida por disparo, com todos os órgãos e a maior distância. As que não dizem o disparo ficam uma a uma.
func por_disparo(l: Array) -> Array:
	var d := {}
	for i in l.size(): var w: Dictionary = l[i]; var v: Dictionary = d.get_or_add([w.quem, w.get("tiro", -i)], {"o": {}, "mun": w.mun, "dist": 0.0, "quem": w.quem}); v.o.merge(w.o); v.dist = maxf(v.dist, w.dist)
	return d.values()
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
		for k in range(a, n): var w := ferida(k, n); j._acertou({"b": b, "r": {"orgaos": w[0], "hemo": HEMO, "morte": k == n - 1}, "mun": w[1], "dist": w[2], "p": b.pos, "tiro": w[3]})
		var t := Time.get_unix_time_from_system(); ok(b.morto(), "não morreu"); var guardou: int = b.feridas.size(); ok(guardou <= 122 or q.size() > 2, "%d feridas, %s: guardou %d" % [n, nome(q), guardou]); marca("m%d" % i)
		if q[1] == "amigo": await aguarda("viu%d" % i); j._colher(b)      # quem não atirou recolhe: assim os dois recebem
		var g := (await aguarda("g%d" % i, 15.0)).split(","); await seg(0.1); j.telas.fechar(); if g.size() != 3: return
		var todas := []; for k in n: var w := ferida(k, n); todas.append({"o": w[0], "mun": w[1], "dist": w[2], "quem": am if k < a else 1, "tiro": w[3]})
		todas.append_array(de_fora); todas = por_disparo(todas); var fez := {am: HEMO * a + (1.0 if a == n else 0.0), 1: HEMO * (n - a) + (1.0 if a < n else 0.0)}; for w: Dictionary in de_fora: fez[w.quem] = float(fez.get(w.quem, 0.0)) + w.hemo
		var dono: int = fez.keys().reduce(func(x: int, y: int) -> int: return y if fez[y] > fez[x] else x)
		var ce: Dictionary = pf.contas(b.f, todas, 1.0, 1); var ca: Dictionary = pf.contas(b.f, todas, 1.0, am); var pe := 1.0 if dono == 1 else (0.4 if a < n else 0.15); var pa := 1.0 if dono == am else (0.4 if a > 0 else 0.15)
		var quero := [roundi(ce.valor * pe), roundi(ce.xp * pe), roundi(ca.valor * pa), roundi(ca.xp * pa)]; var veio := [int(pf.d.dinheiro) - din, int(pf.d.xp), int(g[0]), int(g[1])]; var atraso := float(g[2]) - t
		print("%d feridas, %s, %s %d: dinheiro e experiência do anfitrião %d e %d, do amigo %d e %d; guardadas %d, de %d disparos; morte vista em %.3f s" % [n, nome(q), b.f.sp, b.id, veio[0], veio[1], veio[2], veio[3], guardou, todas.size(), atraso]); ok(veio == quero, "%d feridas, %s: pagou %s, o certo é %s" % [n, nome(q), veio, quero]); ok(atraso <= ESPERA, "%d feridas, %s: a morte levou %.2f s para aparecer" % [n, nome(q), atraso]); i += 1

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
		for h: float in f: l.append({"o": {"figado": 1}, "mun": "44_sp", "dist": 90.0, "quem": i, "hemo": h}); j.fauna.ferir(b, {"orgaos": {"figado": 1}, "hemo": h, "morte": false}, "44_sp", i, lugar, 90.0)      # direto: pela rede, um dano assim é cortado (Fauna.teto)
		ok(await ate(func() -> bool: return float(b.danos.get(i, 0.0)) > 0.89, 5.0), "%s: a ferida de quem ia sair não chegou" % caso); x.fecha(); ok(await ate(func() -> bool: return not R.jogadores.has(i), 5.0), "%s: ele não saiu" % caso)
	# e a limpeza no meio da conta: gente nova suficiente para juntar os que saíram, cada um com menos que o anfitrião
	for i in 12: l.append({"o": {}, "mun": "12_chumbo", "dist": 5.0, "quem": 2000000 + i, "hemo": 0.95}); j.fauna.ferir(b, {"orgaos": {}, "hemo": 0.95, "morte": false}, "12_chumbo", 2000000 + i, j.eu.global_position, 5.0)
	return l

# ------------------------------------------------------------------ disparos de verdade
## O anfitrião põe os animais e confere a lista; quem atirou recolhe e confere a conta.
func salvas() -> void:
	for i in SALVAS.size():
		var q: Array = SALVAS[i]; var l: Array = j.fauna.todos.filter(func(b: RefCounted) -> bool: return not b.morto() and not b.sumido and not b.ferido()); l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.id < b.id if a.e.cl == b.e.cl else int(a.e.cl) > int(b.e.cl))
		var bs: Array = l.slice(0, 2 if q[4] else 1); for b: RefCounted in j.fauna.bandos[bs[0].bando].m: if b.pos.distance_to(lugar) < 200.0: b.pos += Vector3(0, 0, 250)
		al = bs[0]; al2 = bs[-1] if q[4] else null; marca("s%d" % i, ",".join(bs.map(func(b: RefCounted) -> String: return str(b.id)))); await aguarda("s%d_ve" % i)
		if q[0] != "amigo": for k in q[1]: var o: Vector3 = j.eu.cam.global_position; await dispara(o, (al.centro() - o).normalized(), q[2], SEMENTES[k], 420)
		marca("s%d_vez" % i); var deu := await aguarda("s%d_foi" % i); await seg(0.3); al = null; al2 = null; var certo: int = q[1] * (2 if q[0] == "os dois" else 1)
		var s := "%s, %d disparo(s) de %s a %d m" % q.slice(0, 4); print("%s: %s; tiros guardados %s, o certo é %d" % [s, deu, str(bs.map(func(b: RefCounted) -> int: return b.feridas.size())), certo])
		for b: RefCounted in bs: ok(b.feridas.size() == certo, "%s: guardou %d tiros, o certo é %d" % [s, b.feridas.size(), certo]); b.sangue = 0.0001
		if q[0] != "amigo": await aguarda("s%d_viu" % i); await colhe(bs[0], certo, "anfitrião recolhe, %s" % q[0])
		marca("s%d_fim" % i); await aguarda("s%d_ok" % i)

## A conta de quem recolhe: número de tiros e, se o animal é dele, o abate com um só tiro e o contrato.
func colhe(b: RefCounted, certo: int, s: String) -> void:
	so_caca(); pf.d.contratos = [{"tipo": "caca", "sp": [b.f.sp], "n": 1, "tem": 0, "b": j.bioma, "id": 1, "um": true, "pr": 500, "xp": 0, "t": "Um só tiro"}]; var limpos := int(pf.d.stats.get("limpos", 0)); j._colher(b)
	if not await ate(func() -> bool: return j.telas.aberta == "colheita", 10.0): ok(false, s + ": a colheita não abriu"); return
	var c: Dictionary = j.telas.args.c; var um: bool = certo == 1 and c.parte >= 1.0; var fez := int(pf.d.stats.get("limpos", 0)) - limpos; var pagou: bool = not pf.d.contratos.any(func(q: Dictionary) -> bool: return q.id == 1)
	print("%s: %d disparo(s), %d tiro(s) na conta, R$ %d e %d de experiência, contrato de um só tiro %s" % [s, certo, c.tiros, c.valor, c.xp, "cumprido" if pagou else "em aberto"])
	ok(c.tiros == certo, "%s: %d disparo(s) viraram %d tiros" % [s, certo, c.tiros]); ok(fez == int(um) and pagou == um, "%s: abatidos com um só tiro +%d, contrato %s" % [s, fez, "cumprido" if pagou else "em aberto"]); j.telas.fechar(); await seg(0.1)

## Para onde apontar: compensa a queda e o vento.
func aponta(o: Vector3, p: Vector3, mun: String) -> Vector3:
	var Ar: GDScript = load("res://scripts/armas.gd"); var q: Dictionary = Ar.MUN[mun]; var vw: Vector2 = j.ceu.vento(); var d := p - o
	for i in 5:
		var x := o; var v := d.normalized() * float(q.v0)
		while x.distance_to(o) < p.distance_to(o): var n: Array = Ar.passo(x, v, Vector3(vw.x, 0, vw.y) * 9.0, q.cb, 1.0 / 240.0); x = n[0]; v = n[1]
		d += p - x
	return d.normalized()

# ------------------------------------------------------------------ o amigo de verdade
func amigo() -> void:
	root.get_node("Cfg").nome = "Bia"; pf.d = pf.novo(); ok(R.entrar("127.0.0.1:" + arg("via", str(porta))) == "", "entrar"); ok(await ate(func() -> bool: return main.jogo and main.jogo.pronto and not main._ocupado, 40.0), "amigo no mapa"); j = main.jogo; if not j: return
	j.bal.acertou.connect(func(_q: Dictionary) -> void: acertos += 1); await seg(0.5); for m: String in ["jipe", "quadriciclo"]: await pede(m)      # o primeiro de cada modelo é lido do disco, aqui e no anfitrião, e isso não é da rede
	marca("pronto"); await _amigo(); marca("amigo_fim", "%d certos, %d errados" % [bons, ruins])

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
		for k in do_amigo(q):
			var w := ferida(k, n); if n < 600 and k % PENTE == 0: j.rede_tiro(j.eu.cam.global_position, Vector3.DOWN, "12_chumbo", "taquari", 1, 1.0, 0.0, false)
			R.feriu.rpc_id(1, b.id, b.ger, {"orgaos": w[0], "hemo": HEMO, "morte": k == n - 1}, w[1], w[2], j.eu.global_position)
		marca("f%d" % i); ok(await ate(func() -> bool: return b.morto(), 15.0), "vi cair"); var t := Time.get_unix_time_from_system(); await aguarda("m%d" % i); marca("viu%d" % i)
		if q[1] != "amigo": j._colher(b)
		ok(await ate(func() -> bool: return int(pf.d.dinheiro) != din and b.sumido, 10.0), "%d feridas, %s: não recebi" % [n, q[1]]); await seg(0.1); j.telas.fechar(); marca("g%d" % i, "%d,%d,%f" % [int(pf.d.dinheiro) - din, int(pf.d.xp), t]); i += 1
	await _salvas(); await aguarda("acabou"); sem_erro("amigo"); ok(int(R.recusadas.get(1, 0)) == 0, "mensagens do anfitrião recusadas: %d" % int(R.recusadas.get(1, 0)))

func _salvas() -> void:
	for i in SALVAS.size():
		var q: Array = SALVAS[i]; var r := await aguarda("s%d" % i, 40.0); if r == "": return
		var bs := []; for n: String in r.split(","): bs.append(j.fauna.todos[int(n)])
		j.eu.colocar(Transform3D(Basis.IDENTITY, lugar + Vector3(-q[3], 0, 0))); ok(await ate(func() -> bool: return bs.all(func(b: RefCounted) -> bool: return b.no != null and b.pos.distance_to(lugar) < 6.0), 15.0), "não vejo o alvo da salva %d" % i); await seg(0.6); marca("s%d_ve" % i); await aguarda("s%d_vez" % i)
		var p: Vector3 = bs[0].centro(); if q[4]: p = Vector3(p.x, (p.y + bs[1].centro().y) * 0.5, lugar.z + bs[0].nariz + 0.2)      # no vão entre os dois: a 40 m o chumbo abre um metro para cada lado
		var o := Vector3.INF; for h: float in [30.0, 20.0, 12.0, 6.0, 1.66]: var x: Vector3 = j.land.at(lugar + Vector3(-q[3], 0, 0), h); if j.land.ray(x, p) == INF: o = x      # do chão ou, com um morro na frente, de uma torre
		acertos = 0; var antes := 0
		if q[0] != "anfitrião": for k in q[1]: antes = acertos; await dispara(o, aponta(o, p, q[2]), q[2], SEMENTES[k], 420)
		await seg(0.8); marca("s%d_foi" % i, "%d bagos do amigo acertaram, %d antes do último disparo sair" % [acertos, antes])
		for b: RefCounted in bs: ok(await ate(func() -> bool: return b.morto(), 15.0), "não vi cair na salva %d" % i)
		j.eu.colocar(Transform3D(Basis.IDENTITY, lugar + Vector3(-7, 0, 0))); await seg(0.4); marca("s%d_viu" % i)
		if q[0] == "amigo": for b: RefCounted in bs: await colhe(b, q[1], "amigo recolhe")
		await aguarda("s%d_fim" % i); await seg(0.2); j.telas.fechar(); marca("s%d_ok" % i)

## Pede um veículo e conta quanto ele demora para aparecer aqui.
## Um quadro longo desta máquina conta só 34 ms: com ela ocupada, o que se mede é a rede, e não a pressa.
func pede(m: String) -> float:
	var n: int = R.id() * 10 % 2000000000 + 1; var gasto := 0; var t := Time.get_ticks_usec(); var t0 := t; R.pede_veiculo.rpc_id(1, n, m, j.lugares.sites[0].garagem)
	while not (j.veiculos.has(n) and j.veiculos[n].modelo == m):
		if Time.get_ticks_usec() - t0 > 20000000: return -1.0
		await passo(); gasto += mini(Time.get_ticks_usec() - t, 34000); t = Time.get_ticks_usec()
	return gasto / 1e6
