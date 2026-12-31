extends SceneTree
# teste sem tela: bandos, sentidos, fuga, ataque, ferida, rede e custo por quadro
var ok := 0
var ruim := 0
func ver(c: bool, m: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", m)

# ------------------------------------------------------------------ o atalho do tiro
## A conta de Bicho.raio antes da T-0037, com todos os elipsoides de todos os ossos. É a referência: não acompanha mudança no jogo. `mi` vem de inversas().
func inteira(q: Bicho, mi: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	var L := a.distance_to(b); var t0 := INF; var t1 := -INF; var osso := ""; var inv := {}
	if L < 0.0001: return {}
	for n: String in mi:
		var m: Transform3D = mi[n]; var o := m * a; var d := m.basis * (b - a); inv[n] = [o, d]
		for el: Array in q.meta.bones[n]:
			var h := corta(o, d, el, el.size())
			if h.x < h.y and h.y > 0.0 and h.x < 1.0:
				if h.x < t0: t0 = h.x; osso = n
				t1 = maxf(t1, h.y)
	if t0 == INF or t0 > 1.0: return {}
	var og := []
	for w: Dictionary in q.meta.organs:
		if not inv.has(w.b): continue
		var h := corta(inv[w.b][0], inv[w.b][1], [w.c[0], w.c[1], w.c[2], w.r[0], w.r[1], w.r[2]], 6)
		if h.x < h.y and h.y > 0.0: og.append([str(w.n), h.x * L, h.y * L])
	return {"t": maxf(t0, 0.0) * L, "sai": t1 * L, "osso": osso, "p": a.lerp(b, maxf(t0, 0.0)), "orgaos": og}

func corta(o: Vector3, d: Vector3, el: Array, k: int) -> Vector2:
	var x := o.x - float(el[0]); var y := o.y - float(el[1]); var z := o.z - float(el[2]); var p: Vector3; var q: Vector3
	if k > 6: p = Vector3((x * el[6] + y * el[7] + z * el[8]) / el[3], (x * el[9] + y * el[10] + z * el[11]) / el[4], (x * el[12] + y * el[13] + z * el[14]) / el[5]); q = Vector3((d.x * el[6] + d.y * el[7] + d.z * el[8]) / el[3], (d.x * el[9] + d.y * el[10] + d.z * el[11]) / el[4], (d.x * el[12] + d.y * el[13] + d.z * el[14]) / el[5])
	else: p = Vector3(x / el[3], y / el[4], z / el[5]); q = Vector3(d.x / el[3], d.y / el[4], d.z / el[5])
	var A := q.dot(q); var B := p.dot(q); var C := p.dot(p) - 1.0; var dl := B * B - A * C
	if dl < 0.0: return Vector2(INF, -INF)
	dl = sqrt(dl); return Vector2((-B - dl) / A, (-B + dl) / A)

func inversas(q: Bicho) -> Dictionary:
	var mi := {}; var gt := q.sk.global_transform
	for n: String in q.meta.bones: mi[n] = (gt * q.sk.get_bone_global_pose(q.sk.find_bone(n))).affine_inverse()
	return mi

## Uma reta tirada de um elipsoide qualquer do corpo. 0 e 1 passam rente à superfície dele, no comprimento do voo de um quadro; 2 e 3, ao lado; 4 começa dentro; 5 acaba na superfície;
## 6 vem de 60 a 1.200 m, onde o arredondamento da conta pesa mais que o corpo; 7 passa solta por perto. Metade encosta nas pontas do elipsoide, que são as que encostam na caixa do osso.
func reta(q: Bicho, mi: Dictionary, r: RandomNumberGenerator, tipo: int) -> Array:
	var u := func() -> Vector3: return Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
	var n: String = mi.keys()[r.randi() % mi.size()]; var el: Array = q.meta.bones[n][r.randi() % q.meta.bones[n].size()]; var g: Transform3D = mi[n].affine_inverse(); var c := g * Vector3(el[0], el[1], el[2])
	var m := Basis(Vector3(el[6], el[7], el[8]) / el[3], Vector3(el[9], el[10], el[11]) / el[4], Vector3(el[12], el[13], el[14]) / el[5]); var i := m.inverse(); var s: Vector3 = u.call() if r.randf() < 0.5 else i[r.randi() % 3].normalized() * signf(r.randf() - 0.5)
	var p := c + g.basis * (s * i); var fora := (g.basis * (m * s)).normalized(); var v := fora.cross(u.call()).normalized(); p += fora * q.alt * pow(10.0, r.randf_range(-6.0, -1.5)) * signf(r.randf() - 0.5)
	match tipo:
		2, 3: p += fora * q.alt * r.randf_range(0.0, 0.4)
		4: return [c, c + u.call() * r.randf_range(0.01, 6.0)]
		5: return [p + (fora + v * r.randf_range(-3.0, 3.0)).normalized() * r.randf_range(0.05, 9.0), p]
		6: var d := r.randf_range(60.0, 1200.0); p += fora * d * r.randf_range(-0.002, 0.002); return [p - v * d, p + v * r.randf_range(0.0, 100.0)]
		7: v = Vector3(r.randfn(), r.randfn() * 0.1, r.randfn()).normalized(); p = q.centro() + u.call() * Fauna._alcance(q) * r.randf(); return [p - v * r.randf_range(0.0, 7.0), p + v * r.randf_range(0.0, 7.0)]
	return [p - v * r.randf_range(0.1, 7.0), p + v * r.randf_range(0.0, 7.0)]

## Bicho.raio e a conta inteira nas mesmas retas, na pose de agora, uma e outra por vez. Soma em `t`: retas, diferentes, acertaram, erraram, começaram dentro, e os microssegundos de cada conta.
func confere(q: Bicho, r: RandomNumberGenerator, n: int, t: Array) -> void:
	var mi := inversas(q); q.raio(q.pos, q.pos + Vector3.UP)
	for k in n:
		var w := reta(q, mi, r, k % 8); var t0 := Time.get_ticks_usec(); var x := inteira(q, mi, w[0], w[1]); var t1 := Time.get_ticks_usec(); var y := q.raio(w[0], w[1]); var t2 := Time.get_ticks_usec()
		t[0] += 1; t[2 if x else 3] += 1; t[4] += int(x and x.t == 0.0); t[5] += t1 - t0; t[6] += t2 - t1
		if var_to_bytes(x) != var_to_bytes(y): t[1] += 1; if t[1] < 4: print("DIFERE em %s, %s, tipo %d, de %s a %s: %s, e a conta inteira dá %s" % [q.modelo, q.clip, k % 8, w[0], w[1], y, x])

func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var bio := "serra"; for q in OS.get_cmdline_user_args(): if q.begins_with("--mapa="): bio = q.substr(7)
	var l := Land.new(); root.add_child(l); l.load_data(bio)
	var c := Ceu.new(); c.bioma = bio; c.land = l; root.add_child(c); c.hora = 7.0; c.set_clima("limpo", true)
	var f := Flora.new(); root.add_child(f); f.setup(l)
	var a := Fauna.new(); root.add_child(a); a.setup(l, f, c, 1234)
	print(bio, " animais ", a.todos.size(), " bandos ", a.bandos.size())
	for b in a.todos: ver(b.f.sp == "jacare" or l.depth(b.pos.x, b.pos.z) < 2.2 or l.water(b.pos.x, b.pos.z) < -900.0, "nasceu em água funda %s" % b.f.sp); ver(is_finite(b.pos.y), "altura")
	# 1) custo por quadro com jogador no meio de tudo
	var alvo: Bicho = a.todos[0]
	a.jogadores[1] = {"pos": alvo.pos + Vector3(300, 0, 0), "vis": 1.0, "som": 0.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}
	var t0 := Time.get_ticks_usec(); var pior := 0
	for k in 600:
		var t1 := Time.get_ticks_usec(); a.tick(1.0 / 60.0, alvo.pos + Vector3(300, 1.7, 0)); pior = maxi(pior, Time.get_ticks_usec() - t1)
		c.hora += 1.0 / 60.0 / 120.0
	print("tick médio %.2f ms, pior %.1f ms, na tela %d" % [(Time.get_ticks_usec() - t0) / 600000.0, pior / 1000.0, a._na_tela.size()])
	# 2) um dia inteiro acelerado: ninguém se perde
	a.jogadores[1].pos = Vector3(1e6, 0, 0); var h0 := {}
	for b in a.todos: h0[b.id] = b.pos
	var movidos := 0; var mov := {}
	for h in 24 * 120:
		c.hora = fposmod(c.hora + 1.0 / 120.0, 24.0); a.tick(1.0, Vector3(1e6, 0, 0))
		if h % 240 == 0: for b in a.todos: if b.pos.distance_to(h0[b.id]) > 40.0: mov[b.id] = 1
	movidos = mov.size()
	for b in a.todos:
		ver(l.inside(b.pos.x, b.pos.z, 25.0), "saiu do mapa %s %s" % [b.f.sp, b.pos]); ver(b.pos.distance_to(b.ancora) < 160.0, "longe do bando %s %.0f" % [b.f.sp, b.pos.distance_to(b.ancora)])
	ver(movidos > a.todos.size() / 3, "poucos andaram: %d" % movidos); print("andaram em um dia: ", movidos)
	# 3) sentidos e fuga
	a.posicionar(); var nf := 0; var na := 0; var gol := [0]
	a.ataque.connect(func(_j, _d, _b): gol[0] += 1)
	for b in a.todos:
		if b.lugar != 0: continue
		b.est = Bicho.CALMO; b.alerta = 0.0; a.jogadores[1] = {"pos": b.pos + b.frente() * 25.0, "vis": 1.2, "som": 60.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}; a.jogadores[1].pos.y = l.height(a.jogadores[1].pos.x, a.jogadores[1].pos.z); var d0: float = b.pos.distance_to(a.jogadores[1].pos); var foi := false; var atk := false
		for k in 60 * 9:
			a.tick(1.0 / 60.0, b.pos); if b.est == Bicho.FUGA or b.est == Bicho.SAINDO: foi = true
			if b.est == Bicho.ATAQUE or b.est == Bicho.ESPREITA: atk = true
			if foi and k > 200 or atk and k > 400: break
		if foi: nf += 1
		if atk: na += 1
		ver(foi or atk, "não reagiu: %s est %d alerta %.2f d %.0f" % [b.f.sp, b.est, b.alerta, d0])
	print("fugiram ", nf, " atacaram ", na, " golpes ", gol[0])
	# 3c) caçador parado com água pela perna, até onde o animal ainda não desiste (1,3 m): quem não nada também entra e acerta
	var margem := []; var sor := RandomNumberGenerator.new(); sor.seed = 41
	for faixa: Array in [[0.45, 0.6], [0.95, 1.2]]:
		var achou := 0
		for t in 200000:
			if achou >= 3: break
			var m := Vector3(sor.randf_range(-1900, 1900), 0, sor.randf_range(-1900, 1900)); var fundo := l.depth(m.x, m.z)
			if fundo < faixa[0] or fundo > faixa[1]: continue
			for k in 8: var s := m + Vector3(cos(k * PI / 4), 0, sin(k * PI / 4)) * 16.0; if l.inside(s.x, s.z, 60.0) and l.depth(s.x, s.z) < -0.2 and absf(l.height(s.x, s.z) - l.height(m.x, m.z)) < 2.5: margem.append([l.at(m), l.at(s)]); achou += 1; break
	var tudo := a.todos.duplicate(); var molhado := {}; var seco := 0; var fez := 0
	for b: Bicho in tudo:
		if int(b.e.peri) < 1 or b.f.sp in Fauna.NADA or molhado.has(b.f.sp): continue
		molhado[b.f.sp] = true
		for q: Array in margem:
			a.todos.assign([b]); gol[0] = 0; b.pos = q[1]; b.vel = 0.0; b.golpes = 0; b.t_golpe = 0.0; b.presa = 1; b.yaw = atan2(q[0].x - q[1].x, q[0].z - q[1].z); b.rumo = b.yaw; b.est = Bicho.CALMO; a._est(b, Bicho.ATAQUE); a.jogadores[1] = {"pos": q[0], "vis": 1.2, "som": 60.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}; fez += 1
			for k in 60 * 14: a.tick(1.0 / 60.0, b.pos); if gol[0] > 0 or b.est != Bicho.ATAQUE: break
			if gol[0] == 0: seco += 1; print("  %s não chegou no caçador com %.2f m de água (parou a %.1f m)" % [b.f.sp, l.depth(q[0].x, q[0].z), b.pos.distance_to(q[0])])
	a.todos.assign(tudo); a.posicionar(); print("na água: %d de %d ataques acertaram, %s" % [fez - seco, fez, molhado.keys()]); ver(margem.size() == 6 and fez >= 6 and seco == 0, "caçador na água: %d de %d ataques sem golpe, em %d lugares" % [seco, fez, margem.size()])
	# 3b) quem ataca acerta golpes
	var sp_f := {}
	for b in a.todos:
		if int(b.e.peri) < 1 or sp_f.has(b.f.sp) or b.f.sp == "jacare" and l.depth(b.pos.x + 7.0, b.pos.z) < -900.0: continue
		sp_f[b.f.sp] = true; gol[0] = 0; a.posicionar(); b.presa = 1; b.golpes = 0; b.t_golpe = 0.0; b.est = Bicho.ATAQUE; b.t_est = 0.0; a.jogadores[1] = {"pos": b.pos + (Vector3(20, 0, 8) if b.f.sp != "jacare" else Vector3(7, 0, 0)), "vis": 1.2, "som": 60.0, "cheiro": 1.0, "alto": 1.7, "vivo": true}; var tg := 0.0
		for k in 60 * 14:
			a.tick(1.0 / 60.0, b.pos); tg += 1.0 / 60.0
			if gol[0] >= 1: break
		ver(gol[0] >= 1 or l.depth(a.jogadores[1].pos.x, a.jogadores[1].pos.z) > 0.8, "%s atacou e não acertou (est %d, d %.1f, agua %.1f)" % [b.f.sp, b.est, b.pos.distance_to(a.jogadores[1].pos), l.depth(a.jogadores[1].pos.x, a.jogadores[1].pos.z)]); print("  ataque ", b.f.sp, " primeiro golpe em %.1f s" % tg)
	# 4) tiro no corpo de cada espécie, em cada pose. Só ela na lista: outro bicho do bando pode estar na frente, e aí o tiro é dele mesmo
	a.jogadores[1] = {"pos": Vector3(1e5, 0, 0), "vis": 1.0, "som": 0.0, "cheiro": 0.0, "alto": 1.7, "vivo": false}
	var vistos := {}; var tela := a._na_tela.duplicate()
	for b in a.todos:
		if vistos.has(b.f.sp): continue
		vistos[b.f.sp] = true; b.vel = 0.0; b.quer_vel = 0.0; b.aparece(a) if not b.no else null; a._na_tela.clear(); a._na_tela.append(b); var linha := ""
		for pose: String in ["idle", "alert", "graze", "lie", "dieL"]:
			ver(b.meta.lens.has(pose), "%s não tem a pose %s" % [b.f.sp, pose]); b.est = Bicho.MORTO if pose == "dieL" else Bicho.CALMO; b.clip = pose
			for k in 30: b.desenha(0.1, l, 0.0)
			await process_frame
			var lado := Vector3(b.frente().z, 0, -b.frente().x); var tot := {}; var n := 0; var base := 0.30 if pose in ["idle", "alert", "graze"] else 0.05
			for i in 9:
				for j in 7:
					var p: Vector3 = b.no.global_position + b.frente() * (i / 8.0 - 0.35) * b.alt * (1.2 if b.f.sp != "jacare" else 3.0) + Vector3(0, b.alt * (base + j / 6.0 * 0.75), 0); var h := a.raio(p + lado * 20.0, p - lado * 20.0)
					if h.is_empty(): continue
					n += 1
					for o: Array in h.orgaos: tot[o[0]] = int(tot.get(o[0], 0)) + 1
					var q := Fauna.ferimento(b, h, "3006_sp", 800.0); ver(q.hemo > 0.0 and is_finite(q.prof), "ferimento ruim")
			ver(n > 8, "%s %s quase não leva tiro: %d" % [b.f.sp, pose, n]); linha += " %s %d" % [pose, n]
			# mirar no meio de cada pulmão acerta o pulmão, dos dois lados
			for q: Dictionary in b.meta.organs:
				if str(q.n) != "pulmao": continue
				var alvo_p: Vector3 = b.sk.global_transform * b.sk.get_bone_global_pose(b.sk.find_bone(q.b)) * Vector3(q.c[0], q.c[1], q.c[2])
				for s: float in [1.0, -1.0]:
					var h := a.raio(alvo_p + lado * 20.0 * s, alvo_p - lado * 20.0 * s); var tem := false
					for o: Array in h.get("orgaos", []): if o[0] == "pulmao": tem = true
					ver(tem, "%s %s: mirou no pulmão e não acertou %s" % [b.f.sp, pose, h.get("orgaos", [])])
		print("  ", b.f.sp, " acertos de 63:", linha); b.est = Bicho.CALMO; b.clip = "idle"; b.desenha(0.1, l, 0.0)
	a._na_tela.clear(); a._na_tela.append_array(tela)
	# 4b) Bicho.raio pula o osso que a reta não alcança: tem de dar o mesmo osso, entrada, saída, ponto e órgãos da conta inteira, bit por bit. Por modelo, porque a leoa tem o corpo dela
	var r := RandomNumberGenerator.new(); r.seed = 37; vistos.clear(); var velho := 0; var novo := 0
	for b in a.todos:
		if vistos.has(b.modelo): continue
		vistos[b.modelo] = true; b.aparece(a) if not b.no else null; var t := [0, 0, 0, 0, 0, 0, 0]
		for pose: String in ["idle", "alert", "graze", "lie", "dieL"]:
			b.est = Bicho.MORTO if pose == "dieL" else Bicho.CALMO; b.clip = pose
			for k in 30: b.desenha(0.1, l, 0.0)
			await process_frame
			confere(b, r, 220, t)
		b.est = Bicho.CALMO; b.clip = "idle"; b.desenha(0.1, l, 0.0); velho += t[5]; novo += t[6]
		print("  %s: %d retas, %d diferentes da conta inteira; %d acertam, %d erram, %d começam dentro; %.0f%% do tempo dela" % [b.modelo, t[0], t[1], t[2], t[3], t[4], 100.0 * t[6] / t[5]])
		ver(t[1] == 0, "%s: %d de %d retas não deram o mesmo que a conta inteira" % [b.modelo, t[1], t[0]]); ver(t[0] >= 1000 and mini(t[2], t[3]) > 200 and t[4] > 50, "%s: as retas não conferiram o bastante: %s" % [b.modelo, t])
	print("tiro no corpo: %.0f%% do tempo da conta inteira" % (100.0 * novo / velho)); ver(novo < velho * 0.4, "o atalho do tiro não poupa: %d de %d us" % [novo, velho])
	# 4c) o anfitrião corta o que a munição não pode ter feito (Fauna.teto): nenhum tiro de verdade pode passar disso, com a variação de velocidade de cada disparo
	var tiros := 0; var passou := 0; var matou := 0; vistos.clear()
	for b in a.todos:
		if vistos.has(b.modelo) or not b.no: continue
		vistos[b.modelo] = true; var mi := inversas(b)
		for m: String in Armas.MUN:
			for k in 60:
				var w := reta(b, mi, r, 7 if k % 3 else 0); var h := b.raio(w[0], w[0] + (w[1] - w[0]) * 3.0); if h.is_empty(): continue
				var q := Fauna.ferimento(b, h, m, float(Armas.MUN[m].v0) * r.randf_range(0.5, 1.02)); var t := Fauna.teto(b, q.orgaos, m); tiros += 1; matou += int(q.morte); passou += int(q.hemo > t.hemo or q.morte and not t.morte)
	print("teto do dano: %d tiros, %d mortais, %d acima do teto" % [tiros, matou, passou]); ver(tiros > 2000 and matou > 20 and passou == 0, "tiros de verdade acima do teto: %d de %d, %d mortais" % [passou, tiros, matou])
	# 5) rede: retrato e evento
	var o := a.retrato(alvo.pos, 0); ver(o.size() % 10 == 4 and o.size() > 4, "retrato vazio ou sem a hora (%d bytes)" % o.size()); print("retrato bytes ", o.size()); a.aplicar_retrato(o); var ev: Variant = bytes_to_var(var_to_bytes(a.evento(alvo))); a.aplicar_evento(ev)
	# 6) morte, colheita e renascimento
	a.ferir(alvo, {"orgaos": {"coracao": 1}, "hemo": 0.17, "morte": false}, "3006_sp", 1, alvo.pos + Vector3(100, 0, 0), 100.0); var tm := 0.0
	while not alvo.morto() and tm < 90.0: a.tick(1.0 / 30.0, alvo.pos); tm += 1.0 / 30.0
	ver(alvo.morto() and tm < 25.0, "coração demorou %.1f s" % tm); print("coração: caiu em %.1f s, andou %.0f m" % [tm, 0.0]); a.colher(alvo.id); ver(alvo.sumido, "colher"); alvo.renasce = 0.5
	for k in 200: a.tick(0.1, Vector3(1e6, 0, 0))
	ver(not alvo.sumido and alvo.ger == 1, "não renasceu")
	print("%d certos, %d errados" % [ok, ruim]); quit(1 if ruim else 0)
