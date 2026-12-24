extends SceneTree
# teste sem tela: bichos do mesmo bando não ficam um dentro do outro (calmo, fugindo, atacando); quem ataca acerta golpes, ninguém dá salto e ninguém é empurrado de lado
# cada corpo é uma cápsula deitada do tamanho do modelo; conta como "dentro" quando os eixos ficam a menos de 90% da soma dos raios
const TETO := {"calmo": 0.3, "fugindo": 0.3, "atacando": 1.0, "em volta do jogador": 10.0}      # % das medidas; o código antigo passava dos quatro nos três mapas
const LADO := 2.0      # m/s: passo de lado ou de ré de um animal. A medida é da posição, não de como o código a calcula; o código antigo passava disso em quase toda saída de ataque (2,4 sempre, até 7,6)
const POR_ESPECIE := 2      # de quem só foge, os dois maiores bandos de cada espécie; de quem ataca, todos
var ok := 0
var ruim := 0
var a: Fauna
var l: Land
var cont := {}
var golpes := 0
var saltos := 0
var fora := 0
var largou := 0      # animais que saíram do ataque durante as medidas
var rapido := 0      # quadros com passo de lado acima do limite
var pior := 0.0
var quem := ""
func ver(c: bool, m: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", m)
func _initialize() -> void: _go.call_deferred()
func corpo(b: Bicho) -> Array:
	var bb: Array = b.meta.bbox; var larg: float = (float(bb[1][0]) - float(bb[0][0])) * b.alt; var z0: float = float(bb[0][2]) * b.alt; var z1: float = float(bb[1][2]) * b.alt; var r := larg * 0.40; var f := b.frente(); var c := Vector3(b.pos.x, 0, b.pos.z)
	return [c + f * (z0 + r), c + f * (z1 - r), r]
func junto(x: Array, y: Array) -> bool:
	var g := Geometry3D.get_closest_points_between_segments(x[0], x[1], y[0], y[1]); return g[0].distance_to(g[1]) < (float(x[2]) + float(y[2])) * 0.9
func conta(nome: String, tem: bool, sp: String) -> void:
	var v: Array = cont.get(nome, [0, 0, {}]); v[0] += 1; v[1] += int(tem); cont[nome] = v
	if tem: v[2][sp] = int(v[2].get(sp, 0)) + 1
func mede(nome: String, seg: float, cam: Vector3) -> void:
	var ant := {}
	for k in int(seg * 60.0):
		a.tick(1.0 / 60.0, cam); var vivos: Array[Bicho] = []
		for b in a._na_tela: if not b.morto() and not b.sumido: vivos.append(b)
		for b in vivos:      # de um quadro para o outro ninguém anda mais do que a própria velocidade deixa
			var v: Array = ant.get(b.id, []); var d := a.perto(b.pos)
			if v.size() and d < 300.0 and Vector2(b.pos.x - v[0].x, b.pos.z - v[0].z).length() > maxf(b.vel, v[1]) / 60.0 * 1.3 + 0.004: saltos += 1
			if v.size() and d < 300.0:      # o que ele andou sem ser para a frente do corpo não é corrida dele
				var f := b.frente(); var x: float = b.pos.x - v[0].x; var z: float = b.pos.z - v[0].z; var s := Vector2(x * f.z - z * f.x, minf(x * f.x + z * f.z, 0.0)).length() * 60.0
				if s > LADO + 0.05: rapido += 1      # 0,05: a posição guarda décimos de milímetro
				if s > pior: pior = s; quem = "%s, estado %d há %.1f s" % [b.f.sp, b.est, b.t_est]
				largou += int(v[2] == Bicho.ATAQUE and b.est in [Bicho.FUGA, Bicho.SAINDO])
			ant[b.id] = [b.pos, b.vel, b.est]
		if k % 15 != 0: continue
		var c := []; for b in vivos: c.append(corpo(b))
		for i in vivos.size():
			var p := vivos[i]; var tem := false
			for o in vivos.size(): if o != i and p.pos.distance_squared_to(vivos[o].pos) < 30.0 and junto(c[i], c[o]): tem = true; break
			conta(nome, tem, p.f.sp); fora += int(not l.inside(p.pos.x, p.pos.z, 25.0))
			if p.est in [Bicho.ATAQUE, Bicho.FUGA] and a.perto(p.pos) < 12.0: conta("em volta do jogador", tem, p.f.sp)
## Lugar para o jogador esperar o ataque: seco e perto do bicho; para o jacaré, na beira da água.
func espera(b: Bicho) -> Vector3:
	for r: float in ([16.0, 13.0, 19.0] if b.f.sp != "jacare" else [8.0, 6.0, 11.0, 15.0]):
		for k in 16:
			var u := b.yaw + (k + 1) / 2 * (1 if k & 1 else -1) * TAU / 16.0; var p := l.at(b.pos + Vector3(sin(u), 0, cos(u)) * r); var d := l.depth(p.x, p.z); var meio := l.depth((p.x + b.pos.x) * 0.5, (p.z + b.pos.z) * 0.5)
			if l.inside(p.x, p.z, 60.0) and (d > -1.0 and d < 0.5 if b.f.sp == "jacare" else d < 0.2 and meio < 0.3): return p
	return Vector3.INF
func _go() -> void:
	var bio := "savana"; var sem := 7      # --sem=N: outro sorteio
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--mapa="): bio = q.substr(7)
		if q.begins_with("--sem="): sem = int(q.substr(6))
	seed(sem); l = Land.new(); root.add_child(l); l.load_data(bio); var t0 := Time.get_ticks_msec()
	var c := Ceu.new(); c.bioma = bio; c.land = l; root.add_child(c); c.hora = 7.0; c.set_clima("limpo", true)
	var f := Flora.new(); root.add_child(f); f.setup(l)
	a = Fauna.new(); root.add_child(a); a.setup(l, f, c, 1234); a._r.seed = sem; a.posicionar(); a.ataque.connect(func(_j: int, _d: float, _b: Bicho) -> void: golpes += 1)
	var ordem := range(a.bandos.size()); ordem.sort_custom(func(x: int, y: int) -> bool: var nx: int = a.bandos[x].m.size(); var ny: int = a.bandos[y].m.size(); return nx > ny or nx == ny and x < y)
	var usados := {}; var nb := 0; var na := 0; var errou := []; var tot := 0
	for bi: int in ordem:
		var b: Bicho = a.bandos[bi].m[0]; var n: int = a.bandos[bi].m.size()
		var peri := int(b.e.peri) >= 1
		if n < 2 or not peri and int(usados.get(b.f.sp, 0)) >= POR_ESPECIE: continue
		usados[b.f.sp] = int(usados.get(b.f.sp, 0)) + 1; nb += 1
		var lado := b.pos + Vector3(60, 0, 0); a.jogadores[1] = {"pos": lado, "vis": 0.0, "som": 0.0, "cheiro": 0.0, "alto": 1.7, "vivo": true}
		mede("calmo", 7.0 if peri else 14.0, lado); var p := espera(b) if peri else Vector3.INF
		if p != Vector3.INF:
			a.jogadores[1].pos = p; golpes = 0; na += 1
			for m: Bicho in a.bandos[bi].m: m.presa = 1; m.golpes = 0; m.t_golpe = 0.0; m.est = Bicho.ATAQUE; m.t_est = 0.0
			mede("atacando", 12.0 if b.f.sp == "jacare" else (6.0 if int(b.e.peri) == 1 else 9.5), b.pos); tot += golpes      # o jacaré anda a 1 m/s: leva perto de 6 s só para chegar; quem caça morde quatro vezes antes de largar
			if golpes == 0: errou.append("%s de %d" % [b.f.sp, n])
		else: a.fugir(b, lado); mede("fugindo", 8.0, lado)
	for k: String in cont:
		var v: Array = cont[k]; var pc := 100.0 * float(v[1]) / maxf(float(v[0]), 1.0); print("  %s %s: %.2f%% das medidas com um bicho dentro do outro (%d de %d) %s" % [bio, k, pc, v[1], v[0], v[2]])
		ver(pc <= TETO[k], "%s: %.2f%% com um bicho dentro do outro (o limite é %.1f%%)" % [k, pc, TETO[k]])
	for k: String in TETO: ver(cont.has(k) and cont[k][0] > 100, "%s: poucas medidas" % k)
	ver(na > 0 and errou.is_empty(), "atacaram e não acertaram: %s" % [errou]); ver(tot >= na * 2, "poucos golpes: %d de %d bandos" % [tot, na])
	ver(saltos == 0, "andou mais do que a velocidade deixa em %d quadros" % saltos); ver(fora == 0, "saiu do mapa em %d medidas" % fora)
	print("  %s passo de lado: o maior foi %.2f m/s (%s); acima de %.0f m/s em %d quadros; %d animais largaram o ataque" % [bio, pior, quem, LADO, rapido, largou])
	ver(rapido == 0, "passo de lado de até %.1f m/s (%s), acima de %.0f m/s em %d quadros" % [pior, quem, LADO, rapido]); ver(largou >= na, "só %d animais largaram o ataque em %d bandos: o passo de lado da saída quase não foi medido" % [largou, na])
	print("bandos ", nb, " atacaram ", na, " golpes ", tot, " em %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0)); print("%d certos, %d errados" % [ok, ruim]); quit(1 if ruim else 0)
