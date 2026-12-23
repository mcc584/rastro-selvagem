extends "base.gd"
## custo por quadro da lógica (sem placa de vídeo): média, 99% e pior quadro, parado, correndo, no jipe e junto do rebanho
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
	j.ceu.set_clima("temporal", true); await mede("no temporal"); j.ceu.set_clima("limpo", true)
	j.trazer_veiculo("jipe", j.lugares.sites[0]); var v: RigidBody3D = j.veiculos.values()[0]; e.colocar(Transform3D(Basis.IDENTITY, v.global_position + v.global_basis.x * -1.6)); await fisica(30); j._pedir_banco(v, 0); await quadros(5); Input.action_press("frente"); await mede("de jipe", 420); Input.action_release("frente")
