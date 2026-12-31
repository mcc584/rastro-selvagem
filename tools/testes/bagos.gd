extends "t4.gd"
## um disparo de chumbo é um tiro só na colheita, no contrato e no diário, por mais bagos que acerte; dois são dois; o que fere dois animais é um em cada.
## Em "Tiros certos", no diário, cada disparo que acerta soma um, mesmo quando fere dois.
## E o bago para no tronco e na pedra, como a bala. Caçador sozinho, do gatilho ao pagamento. Em rede quem confere é chumbo.gd. Precisa falhar na 1.1.2.
const PEDIDO := 100000                # o que paga o contrato de um só tiro: grande, para aparecer no dinheiro
const ATRAS := 1.3                    # metros da casca da planta ao animal e ao cano: com um tronco comum, tiro a 5,6 m
const FRENTE := 3.7
const CASOS := [["taquari", "12_chumbao", 1], ["taquari", "12_chumbo", 1], ["taquari", "12_chumbao", 2], ["taquari", "12_chumbo", 3], ["prea", "22_cp", 1], ["prea", "22_cp", 2], ["prea", "22_cp", 6]]
var e: Node3D
var chao := Vector3.INF               # lugar plano e sem tronco, onde o animal espera o tiro
var acertos := {}                     # animal -> projéteis que o acertaram
var usados := {}
var sons := []                        # impactos que fizeram som no último disparo, fora os no corpo do animal
var sinal := {}                       # o último acerto, como a balística o conta
var chegou := {}                      # disparo -> quadros de física em que ele acertou alguém

func roda() -> void:
	ok(await abre(arg("mapa", "serra"), 9.0), "carregar"); pf = root.get_node("Perfil"); e = j.eu; pf.d.nivel = pf.NIVEL_MAX; pf.d.conquistas = load("res://scripts/conquistas.gd").L.keys(); pf.mapa(j.bioma).fase = 99      # só a caçada e o contrato pagam
	for x in range(-1800, 1801, 40):
		for z in range(-1800, 1801, 40): if chao == Vector3.INF and limpo(Vector3(x, 0, z)): chao = j.land.at(Vector3(x, 0, z))
	ok(chao != Vector3.INF, "achar lugar limpo"); if chao == Vector3.INF: return
	j.bal.acertou.connect(func(q: Dictionary) -> void: acertos[q.b.id] = int(acertos.get(q.b.id, 0)) + 1; sinal = q; chegou.get_or_add(q.tiro, {})[Engine.get_physics_frames()] = true); e.colocar(Transform3D(Basis.IDENTITY, chao + Vector3(8, 0, 0)))
	for q: Array in CASOS: await caso(q[0], q[1], q[2])
	await juntos(); await dois_animais(); await barrados(); await caido(); await livres(); await mata_fechada(); ciclo()

## "Tiros certos" do diário.
func certos() -> int: return int(pf.d.stats.acertos)

func limpo(p: Vector3) -> bool:
	for x: float in [-6.0, 0.0, 8.0]: if not j.land.inside(p.x + x, p.z, 60.0) or j.land.depth(p.x + x, p.z) > -0.3 or j.land.slope(p.x + x, p.z) > 0.05: return false
	return j.flora.trunks(p, 14.0).is_empty()

## O maior animal manso que ainda não foi usado, até `porte` de altura, de lado para o caçador e sem o bando em volta.
func traz(em: Vector3, porte := INF) -> RefCounted:
	var l: Array = j.fauna.todos.filter(func(a: RefCounted) -> bool: return a.alt <= porte and not usados.has(a.id) and int(a.e.peri) == 0 and not a.morto() and not a.sumido); l.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.alt > b.alt or a.alt == b.alt and a.id < b.id)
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
	var t0: int = pf.d.stats.tiros; var c0 := certos(); for k in n: await dispara(a)
	ok(certos() - c0 == n, "%s: %d disparos somaram %d tiros certos" % [mun, n, certos() - c0])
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
	var o: Vector3 = e.cam.global_position; var c0 := certos(); for k in 2: j.bal.disparar(o, (a.centro() - o).normalized(), "12_chumbao", j.meu_id, true)
	await fisica(12); ok(certos() - c0 == 2, "dois disparos juntos somaram %d tiros certos" % (certos() - c0)); ok(int(acertos.get(a.id, 0)) > 9, "dois disparos juntos: %d bagos" % acertos.get(a.id, 0)); await recolhe(a, "12_chumbao", 2)

## Um disparo de chumbo rente à anca do primeiro: parte dos bagos fica nele, o resto pega o que está três metros atrás. Depois, uma bala que atravessa um
## e fere o outro. Cada animal conta um tiro.
func dois_animais() -> void:
	for mun: String in ["12_chumbo", "375_solid"]:
		var a: RefCounted = await traz(chao); var b: RefCounted = await traz(chao + Vector3(-3, 0, 0)); if a == null or b == null: return
		var p: Vector3 = a.centro(); var o := Vector3(chao.x + 8.0, p.y, chao.z)
		if mun == "12_chumbo":
			p.z -= 3.0; while a.raio(o, o + (p - o) * 1.2).is_empty() and p.z < a.pos.z: p.z += 0.02
		poe(b, Vector3(chao.x - 3.0, 0, o.z + (p.z - o.z) * 11.0 / 8.0 - (b.tras + b.nariz) * 0.5)); await fisica(20)
		var c0 := certos(); j.bal.disparar(o, (p - o).normalized(), mun, j.meu_id, true); await fisica(15); var n := 3 if mun == "12_chumbo" else 1
		ok(certos() - c0 == 1, "%s que fere dois animais somou %d tiros certos" % [mun, certos() - c0])
		ok(int(acertos.get(a.id, 0)) >= n and int(acertos.get(b.id, 0)) >= n, "%s em dois animais: %d e %d acertos" % [mun, acertos.get(a.id, 0), acertos.get(b.id, 0)]); await recolhe(a, mun, 1); await recolhe(b, mun, 1)

# ------------------------------------------------------------------ planta no caminho
## O mesmo disparo duas vezes no mesmo quadro. O segundo não enxerga planta nenhuma: mostra quem acertaria com o caminho livre. Conferido bago a bago, porque
## parte do tiro pode passar ao lado do tronco: fere quem Flora.ray deixa passar, e só ele. Devolve quantos [feriram, feririam sem planta, desses ela parou].
func gemeos(a: RefCounted, em: Vector3, o: Vector3, p: Vector3, mun: String, sem: int, meu := false) -> Array:
	var b: Node3D = j.bal; while not b.voos.is_empty(): await fisica(1)
	sons.clear(); for k in 2: b.disparar(o, (p - o).normalized(), mun, j.meu_id if meu else 99, meu and k == 0, 0.0, sem)
	var ws: Array = b.voos.duplicate(); var n := ws.size() / 2; var livre := {}; var para := {}; var fim := {}
	var M: Variant = load("res://scripts/flora.gd").get_script_constant_map().get("Mata"); for w: RefCounted in ws.slice(n): w.bago = true; if M: w.mata = M.new(); w.mata.folga = INF; w.mata.ate = INF      # cego: faixa sem fim, já procurada e vazia
	while fim.size() < n:
		var de: Array = ws.slice(n).map(func(w: RefCounted) -> Vector3: return w.p); poe(a, em); await fisica(1)
		for i in n:
			var w: RefCounted = ws[n + i]; if fim.has(i): continue
			var h: Dictionary = a.raio(de[i], w.p) if w.furou.has(a.id) else {}; var r: Dictionary = j.flora.ray(de[i], w.p); if not r.is_empty() and float(r.t) * de[i].distance_to(w.p) < float(h.get("t", INF)): para[i] = true
			if w.furou.has(a.id): livre[i] = true
			if livre.has(i) or not b.voos.has(w) or w.p.distance_to(o) > p.distance_to(o) + 3.0: fim[i] = true
	var v := [0, livre.size(), 0]; var passou := 0; var sumiu := 0
	for i in n: var fere: bool = ws[i].furou.has(a.id); var deve: bool = livre.has(i) and not para.has(i); v[0] += int(fere); v[2] += int(livre.has(i) and para.has(i)); passou += int(fere and not deve); sumiu += int(deve and not fere)
	var s := "%s a %.1f m, semente %d, %s" % [mun, o.distance_to(p), sem, "meu" if meu else "de um amigo"]
	ok(passou == 0, "%s: %d de %d atravessaram a planta e feriram" % [s, passou, n]); ok(sumiu == 0, "%s: %d tinham o caminho livre e não feriram" % [s, sumiu]); ok(sons.size() <= 1, "%s: o disparo fez %d sons de impacto: %s" % [s, sons.size(), sons]); return v

## Tronco de grossura comum, ou pedra, que tape a linha a `alto` metros do chão, com lugar seco e sem barranco para o animal logo atrás e nada mais no caminho,
## nem no de quem atira rente a ela. Devolve [pé, raio, direção do animal para o cano, espécie] ou [].
func obstaculo(pedra: bool, alto: float) -> Array:
	var f: Node3D = j.flora; var la: Node3D = j.land; var cima := Vector3(0, alto, 0)
	for k: String in f.kinds:
		var d: Dictionary = f.kinds[k]; if k == "tronco" or (d.g == "pedra") != pedra or not pedra and float(d.raio) <= 0.0: continue
		for i in int(d.n):
			var q: int = d.off + i * 12; var c := Vector3(f.bin[q + 3], f.bin[q + 7], f.bin[q + 11]); var h := Vector3(f.bin[q + 1], f.bin[q + 5], f.bin[q + 9]).length(); var r: float = h * (0.8 if pedra else float(d.raio))
			if r < 0.25 or r > (4.0 if pedra else 0.6) or pedra and c.y + h * 0.62 < la.height(c.x, c.z) + alto + 0.25 or not la.inside(c.x, c.z, 80.0): continue
			for v in 8:
				var u := Vector3(cos(v * PI / 4.0), 0, sin(v * PI / 4.0)); var em: Vector3 = la.at(c - u * (r + ATRAS)); var l := 2.0 * r + ATRAS + FRENTE; var o: Vector3 = la.at(em + u * l); var x: Vector3 = la.at(em + u.rotated(Vector3.UP, asin((r + 0.25) / (r + ATRAS))) * l)
				if la.slope(em.x, em.z) > 0.2 or [em, o, x].any(func(w: Vector3) -> bool: return la.depth(w.x, w.z) > -0.3 or la.ray(w + cima * 0.6, em + cima * 0.6, 0.5) != INF): continue
				var t: Dictionary = f.ray(o + cima, em + cima); if not t.is_empty() and absf(float(t.t) * o.distance_to(em) - r - FRENTE) < 0.2 and f.ray(x + cima, em + cima).is_empty(): return [c, r, u, k]
	return []

## O que a bala não atravessa, o bago também não, nem o de um amigo: ele só aparece aqui, sem ferir. Rente à planta, parte do tiro para nela e o resto segue.
func barrados() -> void:
	j.bal.impacto.connect(func(t: String, _p: Vector3) -> void: if t != "carne": sons.append(t))
	for pedra: bool in [false, true]:
		var alto := 0.6 if pedra else 0.9; var q := obstaculo(pedra, alto); if q.is_empty(): alto = 0.4; q = obstaculo(pedra, alto)      # no Pantanal nenhuma pedra passa de 1,2 m
		ok(not q.is_empty(), "achar %s com lugar para o animal atrás" % ("pedra" if pedra else "tronco")); if q.is_empty(): continue
		var c: Vector3 = q[0]; var r: float = q[1]; var u: Vector3 = q[2]; var em: Vector3 = j.land.at(c - u * (r + ATRAS)); e.colocar(Transform3D(Basis.IDENTITY, em - u * 7.0))
		var a: RefCounted = await traz(em, alto / 0.72 if pedra else INF); if a == null: return
		sozinho(a, em); await fisica(3); var p := pulmao(a); u = Vector3(c.x - p.x, 0, c.z - p.z).normalized(); var cano := func(g: float) -> Vector3: return j.land.at(em + u.rotated(Vector3.UP, g) * (2.0 * r + ATRAS + FRENTE), p.y - j.land.height(em.x, em.z))
		var g := 0.0; while not j.flora.ray(cano.call(g), p).is_empty() and g < 1.2: g += 0.002
		g += 0.0005      # três milímetros de folga: o desvio do voo encostava a bala na planta uma vez em vinte
		for mun: String in ["12_chumbao", "12_chumbo", "3006_sp"]:
			var meio := [0, 0, 0]; var rente := [0, 0, 0]
			for meu: bool in [false, true]: var v: Array = await gemeos(a, em, cano.call(0.0), p, mun, 5, meu); for i in 3: meio[i] += v[i]
			for sem in 3: var v: Array = await gemeos(a, em, cano.call(g), p, mun, sem + 1); for i in 3: rente[i] += v[i]
			print("%s de %.2f m de raio entre o cano e %s, %s: %d de %d feriram; rente a ela, %d de %d, e %d pararam nela" % [q[3], r, a.f.sp, mun, meio[0], meio[1], rente[0], rente[1], rente[2]])
			ok(meio[1] > 0 and meio[0] == 0, "%s atrás de %s: %d de %d feriram" % [mun, q[3], meio[0], meio[1]]); ok(rente[0] > 0 and (rente[2] > 0 or mun == "3006_sp"), "%s rente a %s: %s" % [mun, q[3], rente])

## O tronco caído também para o tiro baixo, nas patas de quem está atrás dele, e deixa passar o que vai por cima, no corpo.
func caido() -> void:
	var f: Node3D = j.flora; var la: Node3D = j.land; var d: Dictionary = f.kinds.tronco; var meio := Vector3.INF; var ao_longo := Vector3.ZERO; var u := Vector3.ZERO
	for i in int(d.n):
		var q: int = d.off + i * 12; var ex := Vector3(f.bin[q], f.bin[q + 4], f.bin[q + 8]); var ey := Vector3(f.bin[q + 1], f.bin[q + 5], f.bin[q + 9]); var c := Vector3(f.bin[q + 3], f.bin[q + 7], f.bin[q + 11]) + ey * 0.165; ao_longo = Vector3(ex.x, 0, ex.z).normalized(); u = Vector3(-ao_longo.z, 0, ao_longo.x)
		if absf(ex.normalized().y) > 0.04 or not la.inside(c.x, c.z, 80.0) or la.depth(c.x, c.z) > -0.3 or not f.trunks(c, 7.0).filter(func(t: Array) -> bool: return float(t[2]) > 0.0 and t[0].distance_to(c) > 1.0).is_empty(): continue
		if [-1.0, 0.0, 1.0].all(func(s: float) -> bool: return la.ray(c + u * 2.6 + ao_longo * s, c - u * 2.2 + ao_longo * s, 0.2) == INF and absf(la.height(c.x - u.x * 1.4, c.z - u.z * 1.4) - la.height(c.x, c.z)) < 0.12 and [c - u * 2.2, c + u * 2.6].all(func(w: Vector3) -> bool: return f.ray(w + ao_longo * s, c + u * 0.2 * signf((c - w).dot(u)) + ao_longo * s).get("kind", "tronco") == "tronco")): meio = c; break      # e sem pedra no caminho
	ok(meio != Vector3.INF, "achar tronco caído em lugar plano"); if meio == Vector3.INF: return
	var em: Vector3 = la.at(meio - u * 1.4); e.colocar(Transform3D(Basis.IDENTITY, em - u * 7.0)); var a: RefCounted = await traz(em); if a == null: return
	sozinho(a, em); await fisica(3); var pega := func(x: float) -> bool: return not a.raio(meio + u * 2.5 + ao_longo * x, meio - u * 2.5 + ao_longo * x).is_empty()
	var s := 0.0; var largo := 0.0; var x0 := INF      # o meio do trecho mais largo que a reta pega: as patas de perto e as de longe juntas
	for k in range(-160, 161):
		if not pega.call(k * 0.01): x0 = INF; continue
		x0 = minf(x0, k * 0.01)
		if k * 0.01 - x0 > largo: largo = k * 0.01 - x0; s = (k * 0.01 + x0) * 0.5
	ok(largo > 0.0, "nenhuma pata na altura do tronco: %.2f m" % largo); var o: Vector3 = meio + u * 2.5 + ao_longo * s; var p: Vector3 = meio - u * 1.4 + ao_longo * s; var alto: Vector3 = pulmao(a); var de: Vector3 = alto + u * 4.0 + Vector3(0, 0.5, 0)
	for mun: String in ["12_chumbao", "12_chumbo", "3006_sp"]:
		var baixo := [0, 0, 0]; var mira: Array = [-0.06, -0.04, -0.02, 0.0, 0.02, 0.04, 0.06] if mun == "3006_sp" else [0.0]      # a pata é fina e balança: a bala tenta em volta dela
		for x: float in mira: for meu: bool in [false, true]: var v: Array = await gemeos(a, em, o + ao_longo * x, p + ao_longo * x, mun, 5, meu); for i in 3: baixo[i] += v[i]
		var cima: Array = await gemeos(a, em, de, alto, mun, 5)
		print("tronco caído na frente de %s, %s: na altura dele, %d de %d feriram; por cima, %d de %d" % [a.f.sp, mun, baixo[0], baixo[1], cima[0], cima[1]]); ok(baixo[1] > 0 and baixo[0] * 5 <= baixo[1] and (baixo[0] == 0 or mun != "3006_sp"), "%s na altura do tronco caído: %s" % [mun, baixo]); ok(cima[0] > 0 and cima[2] == 0, "%s por cima do tronco caído: %s" % [mun, cima])

## Mais nenhum animal por perto.
func sozinho(a: RefCounted, em: Vector3) -> void: for m: RefCounted in j.fauna.todos: if m != a and m.pos.distance_to(em) < 90.0: m.pos += Vector3(0, 0, 250)

## Sem planta no caminho nada muda: cada bago acerta onde acertaria se não conferisse a mata.
func livres() -> void:
	var c := Vector3.INF
	for x in range(-1800, 1801, 40):
		for z in range(-1800, 1801, 40): if c == Vector3.INF and limpo(Vector3(x, 0, z)) and campo(j.land.at(Vector3(x, 0, z))): c = j.land.at(Vector3(x, 0, z))
	ok(c != Vector3.INF, "achar 40 m de campo aberto"); if c == Vector3.INF: return
	e.colocar(Transform3D(Basis.IDENTITY, c + Vector3(-5, 0, 6))); var a: RefCounted = await traz(c); if a == null: return
	sozinho(a, c)
	for d: float in [8.0, 20.0, 40.0]:
		for mun: String in ["12_chumbao", "12_chumbo"]:
			var t := [0, 0, 0]; for sem in 4: var v: Array = await gemeos(a, c, pulmao(a) + Vector3(d, 0, 0), pulmao(a), mun, sem + 1); for i in 3: t[i] += v[i]
			print("campo aberto, %s a %d m: %d bagos feriram, o mesmo que sem conferir a mata" % [mun, d, t[0]]); ok(t[0] > 0 and t[0] == t[1] and t[2] == 0, "%s a %d m em campo aberto: %s" % [mun, d, t])
	await conta(a); await de_longe(a, c)

## O sinal da balística repetido à mão, sem sorteio: o que conta é o número do disparo, e não o quadro em que cada bago chega nem a ordem deles.
func conta(a: RefCounted) -> void:
	var p := pulmao(a); j.bal.disparar(p + Vector3(8, 0, 0), Vector3.LEFT, "22_cp", j.meu_id, true); await fisica(12); ok(sinal.get("mun") == "22_cp" and sinal.b == a, "o tiro de amostra acerta"); if sinal.get("mun") != "22_cp": return
	for c: Array in [["o mesmo disparo em dois quadros", [[1], [1]], 1], ["dois disparos no mesmo quadro", [[1, 2]], 2], ["dois disparos misturados em dois quadros", [[1, 2], [1, 2]], 2], ["o segundo disparo chega antes do primeiro", [[2], [1], [2]], 2]]:
		var c0 := certos(); var n: int = j.bal.tiros; j.bal.tiros += 2
		for quadro: Array in c[1]:
			for t: int in quadro: var q := sinal.duplicate(); q.tiro = n + t; j.bal.acertou.emit(q)
			await fisica(1)
		ok(certos() - c0 == c[2], "%s: somou %d, o certo é %d" % [c[0], certos() - c0, c[2]])

## Voo de verdade. De 34 a 40 m cabe mais de um quadro de voo: em alguma dessas distâncias parte dos bagos chega em um quadro e parte no seguinte.
func de_longe(a: RefCounted, c: Vector3) -> void:
	var partidos := 0
	for mun: String in ["12_chumbao", "12_chumbo"]:
		var foram := 0; var antes := partidos; var errados := []
		for i in 25:
			var d := 34.0 + i * 0.25; a.clip = "idle"; poe(a, c); await fisica(1); var p := pulmao(a); var o := p + Vector3(d, 0, 0); var c0 := certos()
			var n: int = j.bal.disparar(o, Vector3.LEFT, mun, j.meu_id, true, 0.0, i + 1); await fisica(15); j.bal.voos.clear()
			var q: int = chegou.get(n, {}).size(); foram += int(q > 0); partidos += int(q > 1); if certos() - c0 != int(q > 0): errados.append("%.2f m: +%d" % [d, certos() - c0])
		print("%s de 34 a 40 m: %d de 25 disparos acertaram, %d deles em mais de um quadro" % [mun, foram, partidos - antes]); ok(foram > 0 and errados.is_empty(), "%s de 34 a 40 m: %d de %d disparos não somaram um: %s" % [mun, errados.size(), foram, ", ".join(errados)])
	ok(partidos > 0, "nenhum disparo chegou em mais de um quadro: a varredura não conferiu nada")

func campo(p: Vector3) -> bool:
	for x in range(0, 45, 4): if absf(j.land.height(p.x + x, p.z) - p.y) > 0.5 or j.land.depth(p.x + x, p.z) > -0.3 or not j.flora.trunks(p + Vector3(x, 0, 0), 5.0).is_empty(): return false
	for z in range(-6, 7): if not j.flora.ray(p + Vector3(44, 0.9, z * 0.3), p + Vector3(-3, 0.9, z * 0.3)).is_empty(): return false
	return true

## A busca cobre a maior planta do mapa, e o que ela custa na célula mais fechada: o pior dos dois primeiros quadros de voo, contra os mesmos bagos cegos. O limite é
## folgado porque a bateria roda testes lado a lado: medido na serra, 0,3 ms com 60 bagos e 2 com 480. Se cada bago conferisse a mata em volta, seriam 18 e 150.
func mata_fechada() -> void:
	var f: Node3D = j.flora; var M: Variant = f.get_script().get_script_constant_map().get("Mata"); ok(M != null, "o chumbo não confere a mata"); if not M: return
	var r := 0.0; var alto := 0.0; var cel := 0; var mais := -1
	for id in 4096: var n := 0; for k: String in f.kinds: n += (f.kinds[k].cel[id + 1] - f.kinds[k].cel[id]) * int(f.kinds[k].tiro > 0.0); if n > mais: mais = n; cel = id
	for k: String in f.kinds: var d: Dictionary = f.kinds[k]; if d.tiro > 0.0: for i in int(d.n): var q: int = d.off + i * 12; var h := Vector3(f.bin[q + 1], f.bin[q + 5], f.bin[q + 9]).length(); r = maxf(r, h * d.tiro); alto = maxf(alto, h * (0.62 if d.g == "pedra" else 0.7))
	print("a planta mais larga que para tiro tem %.2f m de raio, e a mais alta conta até %.1f m" % [r, alto]); ok(r < f.MAIOR and alto < f.COPA - 8.0, "a busca do chumbo não cobre uma planta de %.1f m de raio ou %.1f m de altura" % [r, alto])
	var c: Vector3 = j.land.at(Vector3(-2016.0 + cel % 64 * 64.0, 0, -2016.0 + cel / 64 * 64.0)); while not j.bal.voos.is_empty(): await fisica(1)
	j.bal.set_physics_process(false)
	for n: int in [1, 8]:
		var l := [[], []]
		for v in 15:
			for cego in 2:
				for i in n: var u := Vector3.RIGHT.rotated(Vector3.UP, v * 2.4 + i * 0.8); j.bal.disparar(j.land.at(c + u * (i * 3.0), 1.6), u, "12_chumbo", 99, false, 0.0, v * 8 + i + 1)
				if cego: for w: RefCounted in j.bal.voos: w.mata = M.new(); w.mata.folga = INF; w.mata.ate = INF
				var pior := 0; for q in 2: var t := Time.get_ticks_usec(); j.bal._physics_process(1.0 / 60.0); pior = maxi(pior, Time.get_ticks_usec() - t)
				l[cego].append(pior); j.bal.voos.clear()
		l[0].sort(); l[1].sort(); var a: float = l[0][7] / 1000.0; var b: float = l[1][7] / 1000.0; print("%d bagos na mata mais fechada (%d plantas em 64 m): %.2f ms no pior quadro, %.2f ms sem conferir a mata" % [n * 60, mais, a, b]); ok(a - b < 2.0 + n, "conferir a mata custa %.1f ms com %d bagos" % [a - b, n * 60])
	j.bal.set_physics_process(true)
