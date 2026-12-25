extends "base.gd"
## custo por quadro da lógica (sem placa de vídeo): média, 99% e pior quadro, parado, correndo, no jipe e junto do rebanho. E o chumbo no meio do bando: cada bago confere só os animais
## que o disparo alcança, e tem de achar os mesmos que achava conferindo todos os desenhados
var feitos := 0                       # disparos de chumbo
var pulou := 0                        # quadros em que algum bago não procurou animal
var dois := 0                         # bagos que atravessaram um animal e feriram outro

## No lugar da Fauna, para a balística: refaz cada busca entre todos os desenhados. O animal, o ponto e os órgãos têm de ser os mesmos.
class Espia extends Fauna:
	var buscas := 0; var dif := 0; var conf := 0; var todos_ali := 0; var feriu := {}
	func raio(a: Vector3, b: Vector3, l: Array[Bicho] = _na_tela) -> Dictionary:
		var x := super(a, b, l); var y := super(a, b); buscas += 1; conf += l.size(); todos_ali += _na_tela.size()
		if x != y: dif += 1; if dif < 4: print("DIFERE de %s a %s: %s entre %d animais, %s entre %d" % [a, b, [x.b.f.sp, x.t] if x else [], l.size(), [y.b.f.sp, y.t] if y else [], _na_tela.size()])
		if y: for k: String in ["jacare" if y.b.f.sp == "jacare" else "outro", "correndo" if y.b.vel > 3.0 else "devagar"]: feriu[k] = int(feriu.get(k, 0)) + 1
		return x

func mede(n: String, q := 600) -> void:
	var l := PackedFloat64Array(); var a := Time.get_ticks_usec()
	for i in q: await process_frame; var b := Time.get_ticks_usec(); l.append((b - a) / 1000.0); a = b
	var s := 0.0; for x in l: s += x
	var o := l.duplicate(); o.sort(); print("%-24s média %.2f ms   99%% %.2f ms   pior %.2f ms" % [n, s / q, o[int(q * 0.99)], o[q - 1]]); ok(s / q < 8.0, n + ": lógica abaixo de 8 ms")
func roda() -> void:
	var pf: Node = root.get_node("Perfil"); pf.d = pf.novo(); pf.d.veic = ["jipe"]
	if not await abre(arg("mapa", "serra"), 8.0, "limpo"): return
	var e: CharacterBody3D = j.eu; await quadros(60); await mede("parado na sede"); Input.action_press("frente"); Input.action_press("correr"); await mede("correndo"); Input.action_release("correr"); Input.action_release("frente")
	var c := {}; for b: RefCounted in j.fauna.todos: var k := Vector2i(int(b.pos.x / 80.0), int(b.pos.z / 80.0)); c[k] = c.get(k, 0) + 1
	var m := 0; var kk := Vector2i.ZERO
	for k: Vector2i in c: if c[k] > m: m = c[k]; kk = k
	var alvo: RefCounted = null
	for b: RefCounted in j.fauna.todos: if alvo == null and Vector2i(int(b.pos.x / 80.0), int(b.pos.z / 80.0)) == kk: alvo = b
	e.colocar(Transform3D(Basis.IDENTITY, j.land.at(alvo.pos + Vector3(30, 0, 30)))); await quadros(10); await mede("perto de %d bichos" % m)
	j.ceu.set_clima("temporal", true); await mede("no temporal"); await chumbo(); j.ceu.set_clima("limpo", true)
	j.trazer_veiculo("jipe", j.lugares.sites[0]); var v: RigidBody3D = j.veiculos.values()[0]; e.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * -1.6)); await fisica(30); j._pedir_banco(v, 0); await quadros(5); Input.action_press("frente"); await mede("de jipe", 420); Input.action_release("frente")

## 130 disparos ou mais, no vento do temporal e com o bando correndo; depois dois animais em fila, e jacarés onde houver. Um terço em passo lento, em que o bago anda três vezes mais por quadro.
func chumbo() -> void:
	var f: Fauna = j.fauna; var es := Espia.new(); es._na_tela = f._na_tela; var b: Node3D = load("res://scripts/balistica.gd").new(); j.add_child(b); b.set_physics_process(false); b.setup(j.land, j.flora, j.ceu, es, null); var r := RandomNumberGenerator.new(); r.seed = 35      # à parte: ninguém se fere
	for v in 20: await salva(b, es, alvos(r, false, 5), v)
	var mi: Array = f.todos.filter(func(a: Bicho) -> bool: return a.f.sp != "jacare" and not a.morto() and not a.sumido); mi.sort_custom(func(x: Bicho, y: Bicho) -> bool: return x.alt < y.alt)
	for v in 6:      # em fila, os menores do mapa: neles o chumbo grosso atravessa, perde velocidade, muda de rumo e segue para o de trás
		var a: Bicho = mi[v * 2]; var c: Bicho = mi[v * 2 + 1]; var p: Vector3 = alvos(r, false, 1)[0][3].pos; var u := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU); var tiros := []
		for i in 5: tiros.append([j.land.at(p + u * 6.0, a.alt), j.land.at(p, a.alt * (0.3 + i * 0.15)), "12_chumbao"])
		for i in 20: parado(a, p); parado(c, p - u * 1.5); await fisica(1)      # até os dois aparecerem
		await salva(b, es, tiros, v)
	var em_fila := dois; var ja: Array = f.todos.filter(func(a: Bicho) -> bool: return a.f.sp == "jacare" and not a.morto() and not a.sumido)
	if ja.size(): j.eu.colocar(Transform3D(Basis.IDENTITY, j.land.at(ja[0].pos + Vector3(60, 0, 0)))); await quadros(3); f.mostrar_tudo(j.eu.cam.global_position); await quadros(3); for v in 3: await salva(b, es, alvos(r, true, 5), v)
	for a: Bicho in ja.filter(func(a: Bicho) -> bool: return a.no != null).slice(0, 5): await salva(b, es, await pontas(a), 0)
	print("chumbo no bando: %d disparos, %d buscas de bago, %d diferentes de Fauna.raio entre todos; acharam %s; %d atravessaram um animal e feriram outro; cada bago conferiu em média %.1f de %.1f desenhados" % [feitos, es.buscas, es.dif, es.feriu, em_fila, float(es.conf) / es.buscas, float(es.todos_ali) / es.buscas])
	ok(es.dif == 0, "%d de %d buscas não acharam o mesmo animal no mesmo ponto" % [es.dif, es.buscas]); ok(pulou == 0, "em %d quadros algum bago não procurou animal" % pulou); ok(feitos >= 130 and int(es.feriu.get("correndo", 0)) > 50 and em_fila > 0 and (ja.is_empty() or int(es.feriu.get("jacare", 0)) > 50), "o teste acertou pouco: %s, %d em fila" % [es.feriu, em_fila]); ok(es.conf * 2 < es.todos_ali, "cada bago conferiu %d de %d animais" % [es.conf / es.buscas, es.todos_ali / es.buscas]); b.queue_free(); es.free()

## n tiros de 6 a 40 m, de qualquer lado, em animais desenhados que correm do caçador, mirados do rabo ao focinho: [boca, mira, munição, animal].
func alvos(r: RandomNumberGenerator, jacare: bool, n: int) -> Array:
	var f: Fauna = j.fauna; var l := f._na_tela.filter(func(a: Bicho) -> bool: return (a.f.sp == "jacare") == jacare and not a.morto() and not a.sumido); var v := []
	for i in n:
		var a: Bicho = l[r.randi() % l.size()]; var d := r.randf_range(6.0, 40.0); var o: Vector3 = a.pos + Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * d; o.y = maxf(j.land.height(o.x, o.z), j.land.water(o.x, o.z)) + 1.6
		f.fugir(a, o); v.append([o, a.centro() + a.frente() * (a.vel * d / 350.0 + r.randf_range(a.ponta0, a.ponta1)), ["12_chumbo", "12_chumbao"][i % 2], a])
	return v

## Jacaré de lado para o tiro, e a mira na ponta do rabo e na do focinho. O chumbo passa longe do meio do corpo, em caixa estreita: quem medisse mal o alcance dele o deixaria de fora.
func pontas(a: Bicho) -> Array:
	parado(a, a.pos); a.yaw = 0.0; a.rumo = 0.0; await fisica(8); var v := []
	for u: Vector3 in [Vector3(5, 0.4, 0), Vector3(-5, 0.4, 0)]:
		for s: float in [-1.0, 1.0]:
			var p := a.centro() + Vector3(0, 0, s * 5.0); while a.raio(p + u, p - u * 0.2).is_empty() and (p.z - a.pos.z) * s > 0.0: p.z -= s * 0.02
			v.append([p + u, p, "12_chumbao", a])
	return v

func parado(a: Bicho, em: Vector3) -> void: a.pos = j.land.at(em); a.vel = 0.0; a.quer_vel = 0.0; a.est = Bicho.CALMO; a.alerta = 0.0; a.tem_destino = false; a.t_pensa = 30.0

## Solta os disparos juntos e segue cada bago por 30 quadros, com os animais andando entre um quadro e outro.
func salva(b: Node3D, es: Espia, l: Array, v: int) -> void:
	for q: Array in l: feitos += 1; b.disparar(q[0], (q[1] - q[0]).normalized(), q[2], 1, true, 0.0, feitos)
	var ws: Array = b.voos.duplicate(); var n := 0
	while not b.voos.is_empty() and n < 30: await fisica(1); var antes := es.buscas; var voam: int = b.voos.size(); b._physics_process(1.0 / 20.0 if v % 3 == 2 else 1.0 / 60.0); pulou += int(es.buscas - antes != voam); n += 1
	b.voos.clear(); for w: RefCounted in ws: dois += int(w.furou.size() > 1)
