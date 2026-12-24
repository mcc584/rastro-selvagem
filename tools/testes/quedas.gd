extends "base.gd"
## desmaiar, dormir, viajar, subir em torre e perder o veículo, uma coisa no meio da outra: ninguém pode ficar preso
const ATAQUE := 4
const SAINDO := 2
var pf: Node
var e: Node3D
func espera(c: Callable, n: int) -> bool:
	while not c.call() and n > 0: await physics_frame; n -= 1
	return c.call()
func toca(a: String) -> void: Input.action_press(a); await quadros(2); Input.action_release(a); await quadros(2)
## Ninguém ataca por acaso no meio do teste; só a fera que ele mesmo põe.
func calma() -> void: for a: RefCounted in j.fauna.todos: if a.est in [ATAQUE, 7]: a.est = SAINDO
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
