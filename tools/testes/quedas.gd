extends "base.gd"
## desmaiar, dormir, viajar, subir em torre e perder o veículo, uma coisa no meio da outra: ninguém pode ficar preso
const ATAQUE := 4
const SAINDO := 2
const ESPREITA := 7
var pf: Node
var e: Node3D
func espera(c: Callable, n: int) -> bool:
	while not c.call() and n > 0: await physics_frame; n -= 1
	return c.call()
func toca(a: String) -> void: Input.action_press(a); await quadros(2); Input.action_release(a); await quadros(2)
## Ninguém ataca por acaso no meio do teste; só a fera que ele mesmo põe.
func calma() -> void: for a: RefCounted in j.fauna.todos: if a.est in [ATAQUE, ESPREITA]: a.est = SAINDO
func cai() -> void: calma(); e.levar(500.0, e.global_position + Vector3(3, 0, 0), "teste")
func perto_do_posto() -> float:
	var m := INF; for s: Dictionary in j.lugares.sites: m = minf(m, e.global_position.distance_to(s.nasce.origin))
	return m

## Até 15 s depois, quem joga está acordado, com o controle na mão, andando, e o menu abre.
func inteiro(nome: String) -> void:
	var foi := await espera(func() -> bool: return e.vivo and j.livre, 900); ok(foi, "%s: recupera o controle (vivo %s, livre %s, tela escura %s)" % [nome, e.vivo, j.livre, j._viagem])
	if not foi: e.reviver(j.lugares.sites[0].nasce)      # solta à força para os outros casos ainda valerem
	await fisica(30); calma(); var v: Variant = e.veic; ok(not str(v).contains("Freed") and (v == null or j.veiculos.values().has(v)), nome + ": não fica em veículo que não existe (%s)" % str(v)); ok(e.veic != null or not e._forma.disabled, nome + ": o corpo volta a esbarrar nas coisas"); ok(not e.preso, nome + ": não fica preso na escada")
	ok(e.cam.global_position.distance_to(e.global_position) < 2.5, nome + ": a câmera está no caçador (%.1f m)" % e.cam.global_position.distance_to(e.global_position))
	var p := e.global_position; var andou := 0.0; for k in 4: if andou < 2.5: e.yaw += PI * 0.5; p = e.global_position; Input.action_press("frente"); await fisica(120); Input.action_release("frente"); andou = e.global_position.distance_to(p)
	ok(andou > 2.5, nome + ": anda (%.1f m)" % andou); await fisica(10); calma(); await toca("pausar"); ok(j.telas.aberta == "pausa", nome + ": o menu abre (%s)" % j.telas.aberta); j.telas.fechar(); await quadros(4)

func ao_volante(m: String, vel: float) -> RigidBody3D:
	for k: int in j.veiculos.keys(): j.tirar_veiculo(k)
	j.trazer_veiculo(m, j.lugares.sites[0]); await fisica(40); var v: RigidBody3D = j.veiculos.values()[0]; j._pedir_banco(v, 0); await quadros(4); v.linear_velocity = -v.global_basis.z * vel; await fisica(3); ok(e.veic == v and absf(v.vel) > 6.0, "%s em movimento (%.1f m/s)" % [m, v.vel]); return v

func roda() -> void:
	pf = root.get_node("Perfil"); pf.d = pf.novo(); pf.d.veic = ["quadriciclo", "jipe"]
	if not await abre(arg("mapa", "serra"), 9.0, "limpo"): ok(false, "carregar"); return
	e = j.eu; var s: Dictionary = j.lugares.sites[0]; var casa: Transform3D = s.nasce; pf.d.saude = 100.0
	# desmaia e, antes de acordar, manda dormir ou viajar
	for q: int in [12, 60, 84]:
		e.colocar(casa); await fisica(5); cai(); await fisica(q); calma(); j.descansar(6.0 + q * 0.1); await inteiro("dormir %.1f s depois de desmaiar" % (q / 60.0))
		e.colocar(casa); await fisica(5); cai(); await fisica(q); calma(); j.viajar(casa, s.nome, s.n); await inteiro("viajar %.1f s depois de desmaiar" % (q / 60.0))
	# desmaia com a tela já escura, e ela ainda está escura na hora de acordar (computador lento)
	e.colocar(casa); await fisica(5); cai(); await fisica(86); j._apagar(func() -> void: pass); await inteiro("tela escura na hora de acordar")
	e.colocar(casa); await fisica(5); calma(); j.descansar(18.0); await fisica(8); cai(); await inteiro("desmaiar dormindo")
	# desmaia ao volante, e perde o veículo com ele andando
	for m: String in ["quadriciclo", "jipe"]:
		var v := await ao_volante(m, 11.0); cai(); await inteiro(m + ": desmaiar ao volante"); ok(e.veic == null and v.motorista == 0, m + ": o volante fica livre")
		v = await ao_volante(m, 11.0); j.novo_veiculo(v.id, v.modelo, v.dono, s.garagem); await fisica(5); ok(e.veic == null, m + ": sai do veículo que foi trocado"); await inteiro(m + ": veículo trocado andando"); ok(j.veiculos.size() == 1, m + ": continua um só")
		v = await ao_volante(m, 11.0); j.tirar_veiculo(v.id); await fisica(5); await inteiro(m + ": veículo tirado andando")
	# o veículo tem outra pessoa dentro
	for k: int in j.veiculos.keys(): j.tirar_veiculo(k)
	j.trazer_veiculo("jipe", s); await fisica(20); var cheio: RigidBody3D = j.veiculos.values()[0]; cheio.ocupa[1] = 987654; j.trazer_veiculo("jipe", s); await fisica(4); ok(is_instance_valid(cheio) and not cheio.is_queued_for_deletion() and j.veiculos.values().has(cheio), "não tira o veículo de quem está dentro")
	if is_instance_valid(cheio): cheio.ocupa.erase(1); j.trazer_veiculo("jipe", s); await fisica(4); ok(j.veiculos.size() == 1 and not j.veiculos.values().has(cheio), "vazio, o veículo vem")
	# no meio da escada: viajar pelo mapa e desmaiar
	var t: Dictionary = j.lugares.torres[0]
	for desce: bool in [false, true]:
		var nome := "descendo" if desce else "subindo"; e.colocar(Transform3D(Basis.IDENTITY, t.pe)); await fisica(5); calma()
		if desce: e.global_position = t.topo; j._descer(t)
		else: j._subir(t)
		await fisica(25); await toca("mapa"); ok(j.telas.aberta == "mapa", nome + " a torre: o mapa abre"); calma(); j.viajar(casa, s.nome, s.n); await espera(func() -> bool: return j.livre, 300); await fisica(200)
		ok(e.global_position.distance_to(casa.origin) < 3.0, "%s a torre, viajar: fica no destino (a %.0f m dele)" % [nome, e.global_position.distance_to(casa.origin)]); await inteiro(nome + " a torre, viajar")
		e.colocar(Transform3D(Basis.IDENTITY, t.pe)); await fisica(5); calma()
		if desce: e.global_position = t.topo; j._descer(t)
		else: j._subir(t)
		await fisica(12); cai(); await espera(func() -> bool: return e.vivo and j.livre, 600); await fisica(200); ok(perto_do_posto() < 3.0, "%s a torre, desmaiar: acorda no posto (a %.0f m)" % [nome, perto_do_posto()]); await inteiro(nome + " a torre, desmaiar")
	# com uma fera atacando perto, não se dorme nem se viaja
	e.colocar(casa); await fisica(5); calma(); var f: RefCounted = null; for a: RefCounted in j.fauna.todos: if not a.sumido and not a.morto() and f == null: f = a
	var h: float = j.ceu.hora; var onde: Vector3 = f.pos; f.pos = e.global_position + Vector3(40, 0, 0); f.est = ATAQUE; ok(j.perigo(), "a fera está perto"); j.descansar(fposmod(h + 9.0, 24.0)); await quadros(2); ok(not j._viagem and absf(j.ceu.hora - h) < 0.2, "não dorme com uma fera atacando (%.1f h)" % j.ceu.hora)
	f.pos = e.global_position + Vector3(40, 0, 0); f.est = ATAQUE; j.viajar(j.lugares.sites[1].nasce, "x"); await quadros(2); ok(not j._viagem, "não viaja com uma fera atacando"); f.pos = onde; f.est = SAINDO; await espera(func() -> bool: return j.livre, 300)
	calma(); j.descansar(6.0); await espera(func() -> bool: return j.livre and absf(j.ceu.hora - 6.0) < 0.2, 400); ok(absf(j.ceu.hora - 6.0) < 0.2, "sem perigo, dorme (%.2f h)" % j.ceu.hora); await inteiro("dormir normal")
	await com_amigo(casa)

## Seco e dentro do mapa, a `d` metros dali.
func em_volta(p: Vector3, d: float) -> Vector3:
	for k in 16: var q: Vector3 = j.land.at(p + Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0)) * d); if j.land.inside(q.x, q.z, 60.0) and j.land.depth(q.x, q.z) < 0.0: return q
	return Vector3.INF

## O anfitrião desmaia com duas feras atrás dele, uma no ataque e outra à espreita: as duas largam sozinhas antes de ele acordar. Outras duas fazem o mesmo
## com um amigo longe dali e nem percebem. O amigo é imitado: só a posição dele, como o anfitrião a recebe, sem rede.
func com_amigo(casa: Transform3D) -> void:
	e.colocar(casa); await fisica(5); calma(); var amigo: Vector3 = j.lugares.sites[1].nasce.origin; j.fauna.jogadores[2] = {"pos": amigo, "vis": 0.0, "som": 0.0, "cheiro": 0.0, "alto": 1.66, "vivo": true, "carro": false}
	var l := []; for a: RefCounted in j.fauna.todos: if l.size() < 4 and int(a.e.peri) == 2 and a.f.sp != "jacare" and not a.morto() and not a.sumido and not l.any(func(b: RefCounted) -> bool: return b.bando == a.bando): l.append(a)
	var papel := [[j.meu_id, ATAQUE, 40.0], [j.meu_id, ESPREITA, 60.0], [2, ATAQUE, 100.0], [2, ESPREITA, 60.0]]; ok(l.size() == 4 and amigo.distance_to(casa.origin) > 300.0, "quatro feras (%d) e o amigo longe (%.0f m)" % [l.size(), amigo.distance_to(casa.origin)]); if l.size() < 4: return
	for i in 4: var a: RefCounted = l[i]; var q: Array = papel[i]; a.pos = em_volta(casa.origin if q[0] == j.meu_id else amigo, q[2]); a.presa = q[0]; a.golpes = 0; a.t_pensa = 0.0; j.fauna._est(a, q[1])
	var firme := func(i: int) -> bool: return l[i].presa == papel[i][0] and (l[i].est == papel[i][1] or l[i].est == ATAQUE)
	await fisica(30); for i in 4: ok(firme.call(i), "%s vai atrás do jogador %d (estado %d)" % [l[i].f.sp, papel[i][0], l[i].est])
	e.levar(500.0, l[0].pos, "teste"); var n := 0; var ate := [0, 0, 0, 0]; var acordou := 0
	while n < 900 and (acordou == 0 or n < acordou + 60):
		await fisica(1); n += 1; if e.vivo and acordou == 0: acordou = n
		for i in 4: if firme.call(i) and ate[i] == n - 1: ate[i] = n
	print("o anfitrião acorda %.1f s depois; quem o atacava largou em %.2f s e quem o espreitava em %.2f; os do amigo seguem por %.1f e %.1f s, de %.1f" % [acordou / 60.0, ate[0] / 60.0, ate[1] / 60.0, ate[2] / 60.0, ate[3] / 60.0, n / 60.0])
	ok(acordou > 0, "com um amigo na sala: o anfitrião acorda")
	for i in 2: ok(ate[i] < acordou - 1, "%s: larga o anfitrião antes de ele acordar (%s, %.2f s de %.2f)" % [l[i].f.sp, "ataque" if papel[i][1] == ATAQUE else "espreita", ate[i] / 60.0, acordou / 60.0])
	for i in [2, 3]: ok(ate[i] == n, "%s: continua atrás do amigo quando o anfitrião desmaia (%s, %.2f s de %.2f, estado %d)" % [l[i].f.sp, "ataque" if papel[i][1] == ATAQUE else "espreita", ate[i] / 60.0, n / 60.0, l[i].est])
	j.fauna.jogadores.erase(2); calma()
