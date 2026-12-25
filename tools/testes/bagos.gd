extends "t4.gd"
## um disparo de chumbo é um tiro só na colheita, no contrato e no diário, por mais bagos que acerte; dois são dois; o que fere dois animais é um em cada.
## Caçador sozinho, do gatilho ao pagamento. Em rede quem confere é chumbo.gd. Precisa falhar na 1.1.2.
const PEDIDO := 100000                # o que paga o contrato de um só tiro: grande, para aparecer no dinheiro
const CASOS := [["taquari", "12_chumbao", 1], ["taquari", "12_chumbo", 1], ["taquari", "12_chumbao", 2], ["taquari", "12_chumbo", 3], ["prea", "22_cp", 1], ["prea", "22_cp", 2], ["prea", "22_cp", 6]]
var e: Node3D
var chao := Vector3.INF               # lugar plano e sem tronco, onde o animal espera o tiro
var acertos := {}                     # animal -> projéteis que o acertaram
var usados := {}

func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 9.0), "carregar"); pf = root.get_node("Perfil"); e = j.eu; pf.d.nivel = pf.NIVEL_MAX; pf.d.conquistas = load("res://scripts/conquistas.gd").L.keys(); pf.mapa(j.bioma).fase = 99      # só a caçada e o contrato pagam
	for x in range(-1800, 1801, 40):
		for z in range(-1800, 1801, 40): if chao == Vector3.INF and limpo(Vector3(x, 0, z)): chao = j.land.at(Vector3(x, 0, z))
	ok(chao != Vector3.INF, "achar lugar limpo"); if chao == Vector3.INF: return
	j.bal.acertou.connect(func(q: Dictionary) -> void: acertos[q.b.id] = int(acertos.get(q.b.id, 0)) + 1); e.colocar(Transform3D(Basis.IDENTITY, chao + Vector3(8, 0, 0)))
	for q: Array in CASOS: await caso(q[0], q[1], q[2])
	await juntos(); await dois_animais(); ciclo()

func limpo(p: Vector3) -> bool:
	for x: float in [-6.0, 0.0, 8.0]: if not j.land.inside(p.x + x, p.z, 60.0) or j.land.depth(p.x + x, p.z) > -0.3 or j.land.slope(p.x + x, p.z) > 0.05: return false
	return j.flora.trunks(p, 14.0).is_empty()

## O maior animal manso que ainda não foi usado, de lado para o caçador e sem o bando em volta.
func traz(em: Vector3) -> RefCounted:
	var l: Array = j.fauna.todos.filter(func(a: RefCounted) -> bool: return not usados.has(a.id) and int(a.e.peri) == 0 and not a.morto() and not a.sumido); l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.alt > b.alt or a.alt == b.alt and a.id < b.id)
	for a: RefCounted in l:
		usados[a.id] = true; for m: RefCounted in j.fauna.bandos[a.bando].m: if not usados.has(m.id) and m.pos.distance_to(chao) < 200.0: m.pos += Vector3(0, 0, 250)
		poe(a, em); var n := 0
		while not a.no and n < 300: await fisica(1); n += 1
		await fisica(20); return a
	ok(false, "faltou animal"); return null

## Parado no lugar, com sangue para aguentar todos os tiros.
func poe(a: RefCounted, em: Vector3) -> void: a.pos = j.land.at(em); a.yaw = 0.0; a.rumo = 0.0; a.vel = 0.0; a.quer_vel = 0.0; a.est = 0; a.alerta = 0.0; a.t_pensa = 30.0; a.sangue = float(a.e.vida)

## Gatilho de verdade, com a arma pronta, apontada e a mira no meio do corpo.
func dispara(a: RefCounted) -> void:
	var n := 0; Input.action_press("mirar"); while (e.ocupada() or e.mira < 0.98) and n < 600: await fisica(1); n += 1
	for i in 3: poe(a, a.pos); parado(e); olha(a.centro()); await fisica(1)
	Input.action_press("atirar"); await fisica(3); Input.action_release("atirar"); await fisica(12); Input.action_release("mirar")

func caso(arma: String, mun: String, n: int) -> void:
	var a: RefCounted = await traz(chao); if a == null: return
	if not arma in pf.d.armas: pf.d.armas.append(arma)
	pf.d.equip[0] = arma; pf.d.mun[mun] = 60; pf.d.usa_mun[arma] = mun; pf.d.carreg[arma] = int(load("res://scripts/armas.gd").ARMAS[arma].pente); e.reequipar(); e.sacar(0, true); await fisica(3)
	var t0: int = pf.d.stats.tiros; for k in n: await dispara(a)
	ok(int(pf.d.stats.tiros) - t0 == n and int(acertos.get(a.id, 0)) >= (n * 6 if arma == "taquari" else n), "%s: %d disparos e %d acertos" % [mun, int(pf.d.stats.tiros) - t0, acertos.get(a.id, 0)]); await recolhe(a, mun, n)

## Deixa o animal cair das feridas que tem, recolhe e confere: a conta é a mesma de n balas com os mesmos órgãos e a mesma distância.
func recolhe(a: RefCounted, mun: String, n: int) -> void:
	var i := 0; a.sangue = minf(a.sangue, 0.0001)
	while not a.morto() and i < 600: await fisica(1); i += 1
	ok(a.morto(), "%s: não morreu do ferimento" % mun); var din: int = pf.d.dinheiro; var limpos := int(pf.d.stats.get("limpos", 0)); pf.d.contratos = [{"tipo": "caca", "sp": [a.f.sp], "n": 1, "tem": 0, "b": j.bioma, "id": 1, "um": true, "pr": PEDIDO, "xp": 0, "t": "Um só tiro"}]
	j._colher(a); await quadros(3); ok(j.telas.aberta == "colheita", "a colheita abre (%s)" % j.telas.aberta); if j.telas.aberta != "colheita": return
	var c: Dictionary = j.telas.args.c; var o := {}; for w: Dictionary in j.telas.args.q.fe: o.merge(w.o)
	var balas := []; for k in n: balas.append({"o": o, "mun": mun, "dist": c.dist, "quem": j.meu_id})
	var certo: Dictionary = pf.contas(a.f, balas, c.seg, j.meu_id); var so_um: bool = c.linhas.any(func(l: Array) -> bool: return l[0] == "Um só tiro"); var pagou: bool = not pf.d.contratos.any(func(q: Dictionary) -> bool: return q.id == 1)
	print("%s, %d disparo(s), %d acertos em %s: %d tiro(s) na conta, R$ %d e %d de experiência; o certo é R$ %d e %d" % [mun, n, acertos.get(a.id, 0), a.f.sp, c.tiros, c.valor, c.xp, certo.valor, certo.xp])
	ok(j.telas.args.q.fe.all(func(w: Dictionary) -> bool: return w.keys() == ["o", "mun", "dist", "quem"]), "a lista que vai para os amigos mudou: %s" % str(j.telas.args.q.fe.slice(0, 1)))
	ok(c.tiros == n, "%s: %d disparos viraram %d tiros" % [mun, n, c.tiros]); ok(so_um == (n == 1), "%s, %d disparos: linha \"Um só tiro\" %s" % [mun, n, so_um]); ok(c.valor == certo.valor and c.xp == certo.xp, "%s, %d disparos: pagou %d e %d, o certo é %d e %d" % [mun, n, c.valor, c.xp, certo.valor, certo.xp])
	ok(int(pf.d.stats.get("limpos", 0)) - limpos == int(n == 1), "%s, %d disparos: abatidos com um só tiro +%d" % [mun, n, int(pf.d.stats.get("limpos", 0)) - limpos]); ok(pagou == (n == 1) and int(pf.d.dinheiro) - din == c.valor + (PEDIDO if n == 1 else 0), "%s, %d disparos: contrato de um só tiro %s, entraram R$ %d" % [mun, n, "cumprido" if pagou else "em aberto", int(pf.d.dinheiro) - din])
	j.telas.fechar(); await quadros(3)

## Fauna conta com isso para separar os disparos de um amigo: com todas as habilidades, nenhuma arma de chumbo atira de novo antes de CICLO.
func ciclo() -> void:
	var Ar: GDScript = load("res://scripts/armas.gd"); pf.d.hab["rapida"] = pf.HAB.rapida.max; pf.d.peri = {"espingarda": pf.DEGRAUS[-1]}; pf.d.equip[0] = "taquari"; e.reequipar(); e.sacar(0, true)
	for a: String in Ar.ARMAS:
		if Ar.ARMAS[a].mun.any(func(m: String) -> bool: return Ar.MUN[m].has("bagos")): var t: float = Ar.ARMAS[a].ciclo * e.rapidez(); print("%s com todas as habilidades: um disparo a cada %.2f s" % [a, t]); ok(j.fauna.get("CICLO") != null and t >= j.fauna.CICLO, "%s atira a cada %.2f s" % [a, t])

## Dois disparos no mesmo instante: o que separa um do outro é o disparo, e não a hora em que os bagos chegam.
func juntos() -> void:
	var a: RefCounted = await traz(chao); if a == null: return
	var o: Vector3 = e.cam.global_position; for k in 2: j.bal.disparar(o, (a.centro() - o).normalized(), "12_chumbao", j.meu_id, true)
	await fisica(12); ok(int(acertos.get(a.id, 0)) > 9, "dois disparos juntos: %d bagos" % acertos.get(a.id, 0)); await recolhe(a, "12_chumbao", 2)

## Um disparo de chumbo rente à anca do primeiro: parte dos bagos fica nele, o resto pega o que está três metros atrás. Depois, uma bala que atravessa um
## e fere o outro. Cada animal conta um tiro.
func dois_animais() -> void:
	for mun: String in ["12_chumbo", "375_solid"]:
		var a: RefCounted = await traz(chao); var b: RefCounted = await traz(chao + Vector3(-3, 0, 0)); if a == null or b == null: return
		var p: Vector3 = a.centro(); var o := Vector3(chao.x + 8.0, p.y, chao.z)
		if mun == "12_chumbo":
			p.z -= 3.0; while a.raio(o, o + (p - o) * 1.2).is_empty() and p.z < a.pos.z: p.z += 0.02
		poe(b, Vector3(chao.x - 3.0, 0, o.z + (p.z - o.z) * 11.0 / 8.0 - (b.tras + b.nariz) * 0.5)); await fisica(20)
		j.bal.disparar(o, (p - o).normalized(), mun, j.meu_id, true); await fisica(15); var n := 3 if mun == "12_chumbo" else 1
		ok(int(acertos.get(a.id, 0)) >= n and int(acertos.get(b.id, 0)) >= n, "%s em dois animais: %d e %d acertos" % [mun, acertos.get(a.id, 0), acertos.get(b.id, 0)]); await recolhe(a, mun, 1); await recolhe(b, mun, 1)
