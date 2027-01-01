extends SceneTree
# A segunda metade (dois bandos no mesmo lugar, hora a hora e o ataque que acaba sem caçador) é o bandos.gd, que usa este arquivo.
# teste sem tela: bichos não ficam um dentro do outro (calmo, fugindo, atacando, largando o ataque), nem do mesmo bando nem de bandos vizinhos; quem ataca acerta golpes e, ao largar, sai do lugar; ninguém dá salto e ninguém é empurrado de lado; quem larga o ataque porque o caçador entrou no carro ou caiu não passa por cima dele
# cada corpo é uma cápsula deitada do tamanho do modelo; conta como "dentro" quando os eixos ficam a menos de 90% da soma dos raios
const TETO := {"calmo": 0.3, "fugindo": 0.3, "atacando": 0.3, "largando": 0.3, "sem caçador": 0.3, "em volta do jogador": 2.0, "em volta de quem anda": 2.0, "outro bando": 0.3, "no mesmo lugar": 0.3, "outro bando no mesmo lugar": 0.2}      # % das medidas. "outro bando" junta todas as horas e situações; as quatro primeiras contam só o mesmo bando; em volta do jogador, os dois
const NO_ATAQUE := ["atacando", "largando", "em volta do jogador", "em volta de quem anda"]      # o que só este teste mede; o que só o bandos.gd mede vem a seguir, e o resto os dois
const EM_BANDOS := ["sem caçador", "no mesmo lugar", "outro bando no mesmo lugar"]
const HORAS := [1.0, 5.0, 8.5, 12.0, 16.5, 20.0]      # além das 7h: em cada uma, os dois pares de bandos que mais se aproximam, parados e com um fugindo para cima do outro
const LADO := 2.0      # m/s: passo de lado ou de ré de um animal. A medida é da posição, não de como o código a calcula; o código antigo passava disso em quase toda saída de ataque (2,4 sempre, até 7,6)
const POR_ESPECIE := 2      # de quem só foge, os dois maiores bandos de cada espécie; de quem ataca, todos
const ACABA := {"carro": {"carro": true, "vis": 1.5, "som": 83.0, "cheiro": 0.6, "alto": 1.4}, "queda": {"vivo": false}, "tiro": {"tiro": true}}      # o ataque acaba porque o caçador entrou no carro, caiu ou acertou um tiro em quem atacava, que então foge. No carro ele continua sendo visto e ouvido: valores de cacador.gd, com o jipe ligado e parado
const MOMENTOS := [-1.0, 0.0, 1.3]      # quando: segundos depois da primeira mordida; -1 é antes dela, com o primeiro a 6 m e ainda correndo
const LARGANDO := 120      # quantos, no mínimo, largam assim a menos de 12 m dele: com 40, zero por cima ainda sairia por sorte uma vez em oito
var ok := 0
var ruim := 0
var segunda := false      # bandos.gd: a segunda metade, que roda ao mesmo tempo
var a: Fauna
var l: Land
var cont := {}
var pares := {}      # bandos diferentes, um dentro do outro: quem com quem
var por_hora := {}
var golpes := 0
var saltos := 0
var fora := 0
var largou := 0      # animais que saíram do ataque durante as medidas
var saindo := {}     # quem largou o ataque: [onde estava, segundos]
var presos := 0      # largaram e, 2,5 s depois, não andaram nem 1 m
var soltos := 0
var rapido := 0      # quadros com passo de lado acima do limite
var pior := 0.0
var quem := ""
var acaba := {}      # o que muda no caçador no segundo quadro de "sem caçador"
var por_cima := {}   # quem cobriu o ponto dele depois disso
func ver(c: bool, m: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", m)
func _initialize() -> void: _go.call_deferred()
func corpo(b: Bicho) -> Array:
	var bb: Array = b.meta.bbox; var larg: float = (float(bb[1][0]) - float(bb[0][0])) * b.alt; var z0: float = float(bb[0][2]) * b.alt; var z1: float = float(bb[1][2]) * b.alt; var r := larg * 0.40; var f := b.frente(); var c := Vector3(b.pos.x, 0, b.pos.z)
	return [c + f * (z0 + r), c + f * (z1 - r), r]
func junto(x: Array, y: Array) -> bool:
	var g := Geometry3D.get_closest_points_between_segments(x[0], x[1], y[0], y[1]); return g[0].distance_to(g[1]) < (float(x[2]) + float(y[2])) * 0.9
## O corpo do animal em cima do ponto onde está o caçador.
func cobre(b: Bicho, p: Vector3) -> bool:
	var c := corpo(b); p.y = 0.0; return Geometry3D.get_closest_point_to_segment(p, c[0], c[1]).distance_to(p) < float(c[2])
func conta(nome: String, tem: bool, sp: String) -> void:
	var v: Array = cont.get(nome, [0, 0, {}]); v[0] += 1; v[1] += int(tem); cont[nome] = v
	if tem: v[2][sp] = int(v[2].get(sp, 0)) + 1
func mede(nome: String, seg: float, cam: Vector3) -> void:
	var ant := {}
	for k in int(seg * 60.0):
		if nome == "andando": var u := a._r.seed % 7 + k * 0.006; var p := l.at(a.jogadores[1].pos + Vector3(sin(u), 0, cos(u)) * 2.0 / 60.0); if l.inside(p.x, p.z, 60.0) and l.depth(p.x, p.z) < 0.3: a.jogadores[1].pos = p
		if k == 1 and nome == "sem caçador": a.jogadores[1].merge(acaba, true)
		if k == 1 and nome == "sem caçador" and acaba.has("tiro"): for m: Bicho in a.todos: if m.est == Bicho.ATAQUE: a.fugir(m, a.jogadores[1].pos)
		a.tick(1.0 / 60.0, cam); var vivos: Array[Bicho] = []
		for b in a._na_tela: if not b.morto() and not b.sumido: vivos.append(b)
		if k > 0 and nome == "sem caçador": for b in vivos: if cobre(b, a.jogadores[1].pos): por_cima[b.id] = b.f.sp
		for b in vivos:      # de um quadro para o outro ninguém anda mais do que a própria velocidade deixa
			var v: Array = ant.get(b.id, []); var d := a.perto(b.pos)
			if v.size() and d < 300.0 and Vector2(b.pos.x - v[0].x, b.pos.z - v[0].z).length() > maxf(b.vel, v[1]) / 60.0 * 1.3 + 0.004: saltos += 1
			if v.size() and d < 300.0:      # o que ele andou sem ser para a frente do corpo não é corrida dele
				var f := b.frente(); var x: float = b.pos.x - v[0].x; var z: float = b.pos.z - v[0].z; var s := Vector2(x * f.z - z * f.x, minf(x * f.x + z * f.z, 0.0)).length() * 60.0
				if s > LADO + 0.05: rapido += 1      # 0,05: a posição guarda décimos de milímetro
				if s > pior: pior = s; quem = "%s, estado %d há %.1f s" % [b.f.sp, b.est, b.t_est]
				if v[2] == Bicho.ATAQUE and b.est in [Bicho.FUGA, Bicho.SAINDO]: largou += 1; saindo[b.id] = [b.pos, 0.0]
			if saindo.has(b.id):
				saindo[b.id][1] += 1.0 / 60.0
				if saindo[b.id][1] >= 2.5: soltos += 1; presos += int(b.pos.distance_to(saindo[b.id][0]) < (1.0 if nome != "sem caçador" else minf(1.0, b.vel_de("trot") * 0.7 * 1.25))); saindo.erase(b.id)      # sem caçador ele sai andando: o jacaré, a 0,3 m/s, não faz 1 m nesse tempo nem em linha reta, e para ele vale a metade do que daria
			ant[b.id] = [b.pos, b.vel, b.est]
		if k % 15 != 0: continue
		var c := []; for b in vivos: c.append(corpo(b))
		for i in vivos.size():
			var p := vivos[i]; var mesmo := false; var outro := false
			for o in vivos.size():
				if o == i or p.pos.distance_squared_to(vivos[o].pos) >= 30.0 or not junto(c[i], c[o]): continue
				if vivos[o].bando == p.bando: mesmo = true
				else: outro = true; var n: Array = [p.f.sp, vivos[o].f.sp]; n.sort(); var q := "%s e %s" % n; pares[q] = int(pares.get(q, 0)) + 1
			if nome != "andando": conta(nome, mesmo, p.f.sp)
			if nome == "sem caçador": continue      # aqui só há um bando no mapa
			if nome == "no mesmo lugar": conta("outro bando no mesmo lugar", outro, p.f.sp)
			else: conta("outro bando", outro, p.f.sp)
			fora += int(not l.inside(p.pos.x, p.pos.z, 25.0)); var h: Array = por_hora.get(a.ceu.hora, [0, 0]); h[0] += 1; h[1] += int(outro); por_hora[a.ceu.hora] = h
			if nome != "largando" and p.est in [Bicho.ATAQUE, Bicho.FUGA] and a.perto(p.pos) < 12.0: conta("em volta do jogador" if nome != "andando" else "em volta de quem anda", mesmo or outro, p.f.sp)
## Dá para ir reto de um ponto ao outro, sem paredão no meio: atrás de um de 5 m, na serra, o bando dava a volta e não chegava em 6 s.
func reto(de: Vector3, ate: Vector3) -> bool:
	var n := int(de.distance_to(ate)); var h := l.height(de.x, de.z)
	for z in range(1, n + 1):
		var o := de.lerp(ate, float(z) / n); var g := l.height(o.x, o.z)
		if absf(g - h) > 0.9: return false
		h = g
	return true
## Lugar para o jogador esperar o ataque: seco, perto do bicho e com o caminho aberto; para o jacaré, na beira da água. `longe` é a distância mínima do resto do bando.
func espera(b: Bicho, longe := 0.0) -> Vector3:
	for r: float in ([16.0, 13.0, 19.0] if b.f.sp != "jacare" else [8.0, 6.0, 11.0, 15.0]):
		for k in 16:
			var u := b.yaw + (k + 1) / 2 * (1 if k & 1 else -1) * TAU / 16.0; var p := l.at(b.pos + Vector3(sin(u), 0, cos(u)) * r); var d := l.depth(p.x, p.z); var meio := l.depth((p.x + b.pos.x) * 0.5, (p.z + b.pos.z) * 0.5)
			if l.inside(p.x, p.z, 60.0) and (d > -1.0 and d < 0.5 if b.f.sp == "jacare" else d < 0.2 and meio < 0.3) and reto(b.pos, p) and (longe == 0.0 or a.bandos[b.bando].m.all(func(m: Bicho) -> bool: return m.pos.distance_to(p) > longe)): return p
	return Vector3.INF
## Os dois pares de bandos diferentes que estão mais perto um do outro agora, longe um do outro par.
func vizinhos() -> Array:
	var t := []; var r := []
	for i in a.bandos.size():
		for j in range(i + 1, a.bandos.size()):
			if (a.bandos[i].pos as Vector2).distance_to(a.bandos[j].pos) > 150.0: continue
			var m := INF
			for x: Bicho in a.bandos[i].m: for y: Bicho in a.bandos[j].m: m = minf(m, x.pos.distance_to(y.pos))
			t.append([m, i, j])
	t.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or x[0] == y[0] and x[1] < y[1])
	for x: Array in t: if r.size() < 2 and (r.is_empty() or a.bandos[r[0][0]].m[0].pos.distance_to(a.bandos[x[1]].m[0].pos) > 200.0): r.append([x[1], x[2]])
	return r
func jogador(p: Vector3) -> void: a.jogadores[1] = {"pos": l.at(p), "vis": 0.0, "som": 0.0, "cheiro": 0.0, "alto": 1.7, "vivo": true}
func sorteio(n: int, sem: int) -> void: a._r.seed = hash([sem, n]); seed(sem * 1000 + n)      # cada bando começa com o próprio: mudança no ataque de um não muda o sorteio dos outros
## Passo de lado e quem ficou preso, em tudo o que foi medido desde a última conferência.
func saida(bio: String, onde: String, minimo: int) -> void:
	print("  %s %s, passo de lado: o maior foi %.2f m/s (%s); acima de %.0f m/s em %d quadros; %d animais largaram o ataque; %d de %d ficaram presos" % [bio, onde, pior, quem, LADO, rapido, largou, presos, soltos])
	ver(rapido == 0, "%s: passo de lado de até %.1f m/s (%s), acima de %.0f m/s em %d quadros" % [onde, pior, quem, LADO, rapido]); ver(largou >= minimo, "%s: só %d animais largaram o ataque, o mínimo é %d: a saída quase não foi medida" % [onde, largou, minimo])
	ver(soltos >= minimo and presos <= soltos / 20, "%s: largaram o ataque e não saíram do lugar: %d de %d" % [onde, presos, soltos])
	largou = 0; presos = 0; soltos = 0; rapido = 0; pior = 0.0; quem = ""; saindo.clear()
## Dois bandos calmos com o centro no mesmo ponto, como os que bebem na mesma margem: cada um acha o seu canto. No mapa isso só acontece em algumas horas, e com poucos pares.
func mesmo_lugar(ordem: Array, sem: int) -> void:
	var mansos := ordem.filter(func(i: int) -> bool: return int(a.bandos[i].m[0].e.peri) == 0 and a.bandos[i].m.size() in range(2, 9) and l.depth(a.bandos[i].pos.x, a.bandos[i].pos.y) < -0.3); a.ceu.hora = 12.0
	for k in 5:
		sorteio(3000 + k, sem); a.posicionar(); var x: Dictionary = a.bandos[mansos[k * 2]]; var y: Dictionary = a.bandos[mansos[k * 2 + 1]]; y.pos = x.pos + Vector2(2, 0); y.bebe = x.bebe
		for b: Bicho in y.m: a._ancorar(b, y); b.pos = l.at(b.ancora)
		var c: Vector3 = x.m[0].pos; jogador(c + Vector3(130, 0, 0)); mede("no mesmo lugar", 20.0, c)

## O caçador entra no carro ou cai no meio do ataque. Quem larga recua, tenha mordido ou não: em 5 s, ninguém passa por cima do ponto onde ele está.
func sem_cacador(bio: String, ordem: Array, sem: int) -> void:
	var tudo := a.todos.duplicate(); var vez := 0; a.ceu.hora = 7.0; var n := {}; var mal := {}
	for como: String in ACABA:
		for t: float in MOMENTOS:
			vez += 1
			for bi: int in ordem:
				var b: Bicho = a.bandos[bi].m[0]
				if int(b.e.peri) < 1: continue
				sorteio(2000 + vez * 100 + bi, sem); a.posicionar(); var p := espera(b, 5.0)
				if p == Vector3.INF: continue
				jogador(p); golpes = 0; a.todos.assign(a.bandos[bi].m); for m in a.todos: m.presa = 1; m.golpes = 0; m.t_golpe = 0.0; a._est(m, Bicho.ATAQUE)
				var falta := INF; var k := 0      # segundos até acabar, contados do momento pedido
				while falta > 0.0 and k < 60 * 16:
					a.tick(1.0 / 60.0, b.pos); k += 1
					if falta == INF and (golpes > 0 if t >= 0.0 else a.todos.any(func(m: Bicho) -> bool: return m.pos.distance_to(p) < 6.0)): falta = maxf(t, 0.0)
					elif falta != INF: falta -= 1.0 / 60.0
				var perto := a.todos.filter(func(m: Bicho) -> bool: return m.est == Bicho.ATAQUE and m.pos.distance_to(p) < 12.0); por_cima.clear(); acaba = ACABA[como]
				for m: Bicho in perto: var q := "%s, %s mordido" % [como, "tinha" if m.golpes > 0 else "sem ter"]; n[q] = int(n.get(q, 0)) + 1
				var mordeu := {}; for m: Bicho in perto: mordeu[m.id] = m.golpes > 0
				mede("sem caçador", 5.0, b.pos)
				for i: int in por_cima: var q := "%s, %s" % [como, ("tinha mordido" if mordeu[i] else "sem ter mordido") if mordeu.has(i) else "longe"]; mal[q] = int(mal.get(q, 0)) + 1; mal[por_cima[i]] = int(mal.get(por_cima[i], 0)) + 1
	a.todos.assign(tudo); var de: int = n.values().reduce(func(x: int, y: int) -> int: return x + y, 0); var ruins := 0; for q: String in mal: if "," in q: ruins += mal[q]
	print("  %s sem caçador: %d animais largando a menos de 12 m %s; passaram por cima do ponto dele %d %s" % [bio, de, n, ruins, mal])
	ver(ruins == 0, "o caçador entrou no carro ou caiu, e %d de %d animais passaram por cima dele: %s" % [ruins, de, mal]); ver(de >= LARGANDO, "só %d animais largando perto do caçador, o mínimo é %d" % [de, LARGANDO])
	for q: String in ["carro, tinha mordido", "carro, sem ter mordido", "queda, tinha mordido", "queda, sem ter mordido", "tiro, tinha mordido", "tiro, sem ter mordido"]: ver(int(n.get(q, 0)) >= 20, "poucos animais largando (%s): %d" % [q, n.get(q, 0)])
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
	for bi: int in ordem if not segunda else []:
		var b: Bicho = a.bandos[bi].m[0]; var n: int = a.bandos[bi].m.size()
		var peri := int(b.e.peri) >= 1
		if n < 2 or not peri and int(usados.get(b.f.sp, 0)) >= POR_ESPECIE: continue
		usados[b.f.sp] = int(usados.get(b.f.sp, 0)) + 1; nb += 1; sorteio(bi, sem)
		var lado := b.pos + Vector3(60, 0, 0); jogador(lado)
		mede("calmo", 7.0 if peri else 14.0, lado); var p := espera(b) if peri else Vector3.INF
		if p != Vector3.INF:
			a.jogadores[1].pos = p; golpes = 0; na += 1; saindo.clear()
			for m: Bicho in a.bandos[bi].m: m.presa = 1; m.golpes = 0; m.t_golpe = 0.0; m.est = Bicho.ATAQUE; m.t_est = 0.0
			mede("atacando", maxf(12.0, b.pos.distance_to(p) / (b.vel_de("run") * 0.85) + 1.0) if b.f.sp == "jacare" else (6.0 if int(b.e.peri) == 1 else 9.5), b.pos); tot += golpes      # o jacaré anda a 1 m/s: leva perto de 6 s só para chegar, e 12 s quando começa a 15 m; quem caça morde quatro vezes antes de largar
			if golpes == 0: errou.append("%s de %d" % [b.f.sp, n])
			mede("largando", 3.0, b.pos)
		else: a.fugir(b, lado); mede("fugindo", 8.0, lado)
	usados.clear()      # os dois maiores bandos de cada espécie que ataca, com o jogador andando: é quando mais se atropelam
	for bi: int in ordem if not segunda else []:
		var b: Bicho = a.bandos[bi].m[0]
		if int(b.e.peri) < 1 or a.bandos[bi].m.size() < 2 or int(usados.get(b.f.sp, 0)) >= POR_ESPECIE: continue
		sorteio(500 + bi, sem); a.posicionar(); var p := espera(b)
		if p == Vector3.INF: continue
		usados[b.f.sp] = int(usados.get(b.f.sp, 0)) + 1; jogador(p); for m: Bicho in a.bandos[bi].m: m.presa = 1; m.golpes = 0; m.t_golpe = 0.0; a._est(m, Bicho.ATAQUE)
		mede("andando", 14.0 if b.f.sp == "jacare" else 9.0, b.pos)
	if segunda: mesmo_lugar(ordem, sem)
	for h: float in HORAS if segunda else []:
		sorteio(1000 + int(h * 10.0), sem); c.hora = h; a.posicionar()
		for q: Array in vizinhos():
			var b: Bicho = a.bandos[q[0]].m[0]; var o: Bicho = a.bandos[q[1]].m[0]; var u := (o.pos - b.pos).normalized(); jogador(b.pos + Vector3(60, 0, 0)); mede("calmo", 4.0, b.pos)
			var de := b.pos - u * 40.0; jogador(de); a.fugir(b, de); mede("fugindo", 4.0, b.pos)
	if segunda: saindo.clear(); largou = 0; presos = 0; soltos = 0; sem_cacador(bio, ordem, sem); saida(bio, "sem caçador", LARGANDO)
	else: saida(bio, "no ataque", na)
	for k: String in cont:
		var v: Array = cont[k]; var pc := 100.0 * float(v[1]) / maxf(float(v[0]), 1.0); print("  %s %s: %.2f%% das medidas com um bicho dentro do outro (%d de %d) %s" % [bio, k, pc, v[1], v[0], v[2]])
		ver(pc <= TETO[k], "%s: %.2f%% com um bicho dentro do outro (o limite é %.1f%%)" % [k, pc, TETO[k]])
	var li := ""; for h: float in por_hora: li += "  %.1f h %.2f%%" % [h, 100.0 * por_hora[h][1] / por_hora[h][0]]
	print("  %s outro bando por hora:%s; quem com quem %s" % [bio, li, pares])
	for k: String in TETO: if not k in (NO_ATAQUE if segunda else EM_BANDOS): ver(cont.has(k) and cont[k][0] > 100, "%s: poucas medidas" % k)
	if not segunda: ver(na > 0 and errou.is_empty(), "atacaram e não acertaram: %s" % [errou])
	if not segunda: ver(tot >= na * 2, "poucos golpes: %d de %d bandos" % [tot, na])
	ver(saltos == 0, "andou mais do que a velocidade deixa em %d quadros" % saltos); ver(fora == 0, "saiu do mapa em %d medidas" % fora)
	print("bandos ", nb, " atacaram ", na, " golpes ", tot, " em %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0)); print("%d certos, %d errados" % [ok, ruim]); quit(1 if ruim else 0)
